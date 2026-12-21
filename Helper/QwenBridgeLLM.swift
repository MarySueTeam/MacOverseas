// QwenBridgeLLM.swift
// Multi-provider LLM chat, vision, web search, and image generation/editing client
// for MacOverseas QwenBridge (OpenAI, Anthropic, Gemini, Grok, DeepSeek, Custom).

import Darwin
import Foundation
import SystemConfiguration

/// Thread-safe cooperative cancellation token allowing NWConnection disconnects to cancel in-flight upstream LLM tasks.
final class QwenStreamCancellation {
    private let lock = NSLock()
    private var cancelled = false
    private var handlers: [() -> Void] = []

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func register(_ handler: @escaping () -> Void) {
        lock.lock()
        if cancelled {
            lock.unlock()
            handler()
            return
        }
        handlers.append(handler)
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        if cancelled {
            lock.unlock()
            return
        }
        cancelled = true
        let list = handlers
        handlers.removeAll()
        lock.unlock()
        for fn in list { fn() }
    }
}

struct QwenToolCall: Equatable {
    let name: String
    let arguments: [String: Any]

    static func == (lhs: QwenToolCall, rhs: QwenToolCall) -> Bool {
        lhs.name == rhs.name
            && (lhs.arguments["prompt"] as? String) == (rhs.arguments["prompt"] as? String)
            && (lhs.arguments["caption"] as? String) == (rhs.arguments["caption"] as? String)
            && (lhs.arguments["use_input_images"] as? Bool) == (rhs.arguments["use_input_images"] as? Bool)
    }
}

struct QwenLLMReply {
    let text: String
    let toolCalls: [QwenToolCall]
    let citations: [QwenURLCitation]
}

struct QwenUpstreamError: LocalizedError {
    let statusCode: Int?
    let message: String
    let isTransientTransport: Bool
    var errorDescription: String? { message }

    init(statusCode: Int?, message: String, isTransientTransport: Bool = false) {
        self.statusCode = statusCode
        self.message = message
        self.isTransientTransport = isTransientTransport
    }

    var isTransientRetryable: Bool {
        if let s = statusCode {
            return QwenBridgeLLMClient.isTransientRetryableStatus(s)
        }
        if isTransientTransport { return true }
        let lower = message.lowercased()
        return lower.contains("connection reset")
            || lower.contains("eof")
            || lower.contains("network connection was lost")
            || lower.contains("broken pipe")
            || message.contains("网络连接已中断")
            || message.contains("连接已重置")
    }

    var isToolsRejected: Bool {
        guard let s = statusCode, [400, 404, 422].contains(s) else { return false }
        let lower = message.lowercased()
        return lower.contains("tool") || lower.contains("function") || lower.contains("web_search")
            || lower.contains("web search") || lower.contains("google_search") || message.contains("工具")
    }

    var isImageRejected: Bool {
        guard let s = statusCode, [400, 415, 422].contains(s) else { return false }
        let lower = message.lowercased()
        return lower.contains("image") || lower.contains("vision") || lower.contains("multimodal")
            || lower.contains("input_image") || lower.contains("inline_data") || message.contains("图")
    }

    var isStreamRejected: Bool {
        guard let s = statusCode, [400, 404, 422].contains(s) else { return false }
        let lower = message.lowercased()
        return lower.contains("stream") || lower.contains("sse")
    }
}

enum QwenBridgeLLMClient {
    static let userAgent = "MacOverseas-QwenBridge/1.0"

    private static let poolLock = NSLock()
    private static var pooledEntry: (proxySig: String, session: URLSession)?

    private static func currentSystemProxies() -> ([AnyHashable: Any]?, String) {
        guard let proxies = SCDynamicStoreCopyProxies(nil) as? [AnyHashable: Any], !proxies.isEmpty else {
            return (nil, "")
        }
        let sig = proxies
            .map { "\($0.key)=\($0.value)" }
            .sorted()
            .joined(separator: ";")
        return (proxies, sig)
    }

    /// Returns a proxy-aware pooled ephemeral URLSession that reuses TLS/HTTP2 connections across turns
    /// and cleanly invalidates prior sessions only when macOS system proxy settings change.
    static func pooledSession() -> URLSession {
        let (proxies, sig) = currentSystemProxies()
        poolLock.lock()
        defer { poolLock.unlock() }
        if let entry = pooledEntry, entry.proxySig == sig {
            return entry.session
        }
        let old = pooledEntry?.session
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 90
        cfg.timeoutIntervalForResource = 180
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.httpCookieStorage = nil
        if let proxies { cfg.connectionProxyDictionary = proxies }
        let fresh = URLSession(configuration: cfg)
        pooledEntry = (sig, fresh)
        old?.finishTasksAndInvalidate()
        return fresh
    }

    static func makeSession(timeout: TimeInterval, delegate: URLSessionDelegate? = nil) -> URLSession {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = timeout
        cfg.timeoutIntervalForResource = timeout
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.httpCookieStorage = nil
        let (proxies, _) = currentSystemProxies()
        if let proxies { cfg.connectionProxyDictionary = proxies }
        return URLSession(configuration: cfg, delegate: delegate, delegateQueue: nil)
    }

    // MARK: - Build Chat Request

    private static func isDeepSeekReasonerModel(_ model: String) -> Bool {
        let lower = model.lowercased()
        return lower.contains("reasoner") || lower.contains("deepseek-r1") || lower.contains("r1-") || lower.contains("thinking")
    }

    private static func usesOpenAIMaxCompletionTokens(_ model: String) -> Bool {
        let lower = model.lowercased()
        return lower.hasPrefix("o1") || lower.hasPrefix("o3") || lower.hasPrefix("o4") || lower.hasPrefix("gpt-5")
    }

    private static func hasExplicitImageIntent(in messages: [QwenMessage]) -> Bool {
        guard let lastUser = messages.last(where: { $0.role == "user" }) else { return false }
        let text = lastUser.parts.compactMap(\.textValue).joined(separator: " ").lowercased()
        guard !text.isEmpty else { return false }
        let triggers = [
            "画一", "画张", "画幅", "帮我画", "给我画", "生成图", "生成一张", "配图", "改图", "修图", "插画", "海报",
            "draw ", "paint ", "generate an image", "create an image", "make an image", "render an image", "edit this image",
            "描いて", "画像を生成", "イラスト", "絵を描",
        ]
        return triggers.contains { text.contains($0) }
    }

    /// Strips `.imageRef` placeholders, drops empty messages, and coalesces adjacent same-role turns
    /// so Anthropic Messages and Google Gemini APIs never fail with HTTP 400 on empty parts or consecutive roles.
    static func normalizedMessagesForProvider(_ messages: [QwenMessage]) -> [QwenMessage] {
        var out: [QwenMessage] = []
        for m in messages {
            let kept: [QwenMessagePart] = m.parts.compactMap { part in
                switch part {
                case .text(let t):
                    return t.isEmpty ? nil : .text(t)
                case .image(let mime, let b64):
                    return b64.isEmpty ? nil : .image(mime: mime, base64: b64)
                case .imageRef:
                    return nil
                }
            }
            guard !kept.isEmpty else { continue }
            if let last = out.last, last.role == m.role {
                out[out.count - 1].parts.append(contentsOf: kept)
            } else {
                out.append(QwenMessage(role: m.role, parts: kept))
            }
        }
        return out
    }

    static func buildChatRequest(
        config: QwenBridgeConfig,
        systemPrompt: String,
        messages: [QwenMessage],
        includeImageTool: Bool,
        includeWebSearch: Bool,
        maxTokens: Int? = nil,
        stream: Bool = false
    ) throws -> URLRequest {
        let baseURL = config.normalizedBaseURL()
        guard !baseURL.isEmpty else {
            throw QwenUpstreamError(statusCode: nil, message: "接口地址无效，请检查服务商地址配置。")
        }
        let model = config.effectiveModel
        guard !model.isEmpty else {
            throw QwenUpstreamError(statusCode: nil, message: "未填写模型名称。")
        }
        let apiKey = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanMessages = normalizedMessagesForProvider(messages)
        let effectiveMessages = cleanMessages.isEmpty ? messages : cleanMessages

        let urlStr: String
        var headers: [String: String] = [
            "Content-Type": "application/json",
            "Accept": stream ? "text/event-stream, application/json" : "application/json",
            "User-Agent": userAgent,
        ]
        var body: [String: Any]

        switch config.apiFormat {
        case .anthropic:
            urlStr = appendPath(baseURL, "/messages")
            if !apiKey.isEmpty {
                headers["x-api-key"] = apiKey
                if config.provider == .custom {
                    headers["Authorization"] = "Bearer \(apiKey)"
                }
            }
            headers["anthropic-version"] = "2023-06-01"
            let anthropicMsgs: [[String: Any]] = effectiveMessages.compactMap { m in
                let blocks: [[String: Any]] = m.parts.compactMap { part in
                    switch part {
                    case .text(let t): return ["type": "text", "text": t]
                    case .image(let mime, let b64):
                        return ["type": "image", "source": ["type": "base64", "media_type": mime, "data": b64]]
                    case .imageRef: return nil
                    }
                }
                guard !blocks.isEmpty else { return nil }
                return ["role": m.role, "content": blocks]
            }
            body = [
                "model": model,
                "max_tokens": maxTokens ?? 8192,
                "system": systemPrompt,
                "messages": anthropicMsgs,
            ]
            if stream { body["stream"] = true }
            var tools: [[String: Any]] = []
            if includeImageTool {
                tools.append([
                    "name": "generate_image",
                    "description": imageToolDescription,
                    "input_schema": imageToolParameters,
                ])
            }
            if includeWebSearch {
                tools.append([
                    "type": "web_search_20250305",
                    "name": "web_search",
                    "max_uses": 5,
                ])
            }
            if !tools.isEmpty { body["tools"] = tools }

        case .gemini:
            let cleanRoot = baseURL.replacingOccurrences(of: #"/openai$"#, with: "", options: .regularExpression)
            let cleanModel = model.replacingOccurrences(of: #"^models/"#, with: "", options: .regularExpression)
            let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanModel
            urlStr = stream
                ? "\(cleanRoot)/models/\(encodedModel):streamGenerateContent?alt=sse"
                : "\(cleanRoot)/models/\(encodedModel):generateContent"
            if !apiKey.isEmpty {
                headers["x-goog-api-key"] = apiKey
            }
            let contents: [[String: Any]] = effectiveMessages.compactMap { m in
                let parts: [[String: Any]] = m.parts.compactMap { part in
                    switch part {
                    case .text(let t): return ["text": t]
                    case .image(let mime, let b64): return ["inlineData": ["mimeType": mime, "data": b64]]
                    case .imageRef: return nil
                    }
                }
                guard !parts.isEmpty else { return nil }
                return ["role": m.role == "assistant" ? "model" : "user", "parts": parts]
            }
            body = [
                "systemInstruction": ["parts": [["text": systemPrompt]]],
                "contents": contents,
            ]
            if let maxTokens {
                body["generationConfig"] = ["maxOutputTokens": maxTokens]
            }
            // Gemini native API cannot mix google_search and functionDeclarations in a single request:
            // prioritize google_search when web search is enabled unless the user explicitly asks to draw/edit an image.
            let preferImageToolOnGemini = includeImageTool && (!includeWebSearch || hasExplicitImageIntent(in: effectiveMessages))
            if preferImageToolOnGemini {
                body["tools"] = [[
                    "functionDeclarations": [[
                        "name": "generate_image",
                        "description": imageToolDescription,
                        "parameters": geminiSchema(imageToolParameters),
                    ]],
                ]]
            } else if includeWebSearch {
                body["tools"] = [["google_search": [String: Any]()]]
            }

        case .openaiResponses:
            urlStr = appendPath(baseURL, "/responses")
            if !apiKey.isEmpty {
                headers["Authorization"] = "Bearer \(apiKey)"
            }
            let inputItems: [[String: Any]] = effectiveMessages.compactMap { m in
                let contentParts: [[String: Any]] = m.parts.compactMap { part in
                    switch part {
                    case .text(let t):
                        return ["type": m.role == "assistant" ? "output_text" : "input_text", "text": t]
                    case .image(let mime, let b64):
                        return ["type": "input_image", "image_url": "data:\(mime);base64,\(b64)"]
                    case .imageRef: return nil
                    }
                }
                guard !contentParts.isEmpty else { return nil }
                return ["role": m.role, "content": contentParts]
            }
            body = [
                "model": model,
                "instructions": systemPrompt,
                "input": inputItems,
                "store": false,
                "stream": stream,
            ]
            if let maxTokens { body["max_output_tokens"] = maxTokens }
            if config.provider == .grok && model.lowercased().hasPrefix("grok-4.") {
                body["reasoning"] = ["effort": "low"]
            }
            var tools: [[String: Any]] = []
            if includeImageTool {
                tools.append([
                    "type": "function",
                    "name": "generate_image",
                    "description": imageToolDescription,
                    "parameters": imageToolParameters,
                ])
            }
            if includeWebSearch {
                tools.append(["type": "web_search"])
            }
            if !tools.isEmpty { body["tools"] = tools }

        case .openaiChat:
            urlStr = appendPath(baseURL, "/chat/completions")
            if !apiKey.isEmpty {
                headers["Authorization"] = "Bearer \(apiKey)"
            }
            var chatMsgs: [[String: Any]] = [["role": "system", "content": systemPrompt]]
            for m in effectiveMessages {
                let filtered = m.parts.filter {
                    if case .imageRef = $0 { return false }
                    return true
                }
                guard !filtered.isEmpty else { continue }
                let allText = filtered.allSatisfy { $0.textValue != nil }
                if allText {
                    let joined = filtered.compactMap(\.textValue).joined(separator: "\n")
                    chatMsgs.append(["role": m.role, "content": joined])
                } else {
                    let arr: [[String: Any]] = filtered.compactMap { part in
                        switch part {
                        case .text(let t): return ["type": "text", "text": t]
                        case .image(let mime, let b64):
                            return ["type": "image_url", "image_url": ["url": "data:\(mime);base64,\(b64)"]]
                        case .imageRef: return nil
                        }
                    }
                    chatMsgs.append(["role": m.role, "content": arr])
                }
            }
            body = [
                "model": model,
                "messages": chatMsgs,
                "stream": stream,
            ]
            if let maxTokens {
                if usesOpenAIMaxCompletionTokens(model) {
                    body["max_completion_tokens"] = maxTokens
                } else {
                    body["max_tokens"] = maxTokens
                }
            }
            if config.provider == .deepseek && !isDeepSeekReasonerModel(model) {
                body["thinking"] = ["type": "disabled"]
            }
            var tools: [[String: Any]] = []
            if includeImageTool {
                tools.append([
                    "type": "function",
                    "function": [
                        "name": "generate_image",
                        "description": imageToolDescription,
                        "parameters": imageToolParameters,
                    ],
                ])
            }
            if includeWebSearch && config.provider == .deepseek && model.lowercased().hasPrefix("deepseek-flash") && !includeImageTool {
                tools.append(["type": "deepseek_web_search"])
                tools.append(["type": "deepseek_read_url"])
            }
            if !tools.isEmpty { body["tools"] = tools }
        }

        guard let url = URL(string: urlStr) else {
            throw QwenUpstreamError(statusCode: nil, message: "接口 URL 格式错误：\(urlStr)")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        return req
    }

    // MARK: - Parse Multi-Format LLM Response

    static func parseChatResponse(statusCode: Int, data: Data) throws -> QwenLLMReply {
        let rawText = String(decoding: data, as: UTF8.self)
        guard (200..<300).contains(statusCode) else {
            throw QwenUpstreamError(statusCode: statusCode, message: formatHTTPError(prefix: "上游返回", statusCode: statusCode, body: rawText))
        }
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        // Some OpenAI Chat or Responses relays ignore stream:false and return SSE anyway.
        if trimmed.hasPrefix("data:") || trimmed.hasPrefix("event:") {
            var pieces: [String] = []
            var citations: [QwenURLCitation] = []
            var seenURLs = Set<String>()
            var completedReply: QwenLLMReply?
            var openAIToolCalls: [Int: (name: String, args: String)] = [:]
            var pendingEventName = ""
            for rawLine in trimmed.components(separatedBy: .newlines) {
                let line = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
                if line.isEmpty {
                    pendingEventName = ""
                    continue
                }
                if line.hasPrefix("event:") {
                    pendingEventName = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces).lowercased()
                    continue
                }
                guard line.hasPrefix("data:") else { continue }
                let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                if payload.isEmpty || payload == "[DONE]" { continue }
                if let d = payload.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                    let eventType = obj["type"] as? String ?? ""
                    if eventType == "error" || pendingEventName == "error" {
                        let msg = extractUpstreamErrorObject(obj["error"])
                            ?? extractUpstreamErrorObject(obj["message"])
                            ?? "上游返回错误事件"
                        throw QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(msg)")
                    }
                    if eventType == "response.failed" {
                        let resp = obj["response"] as? [String: Any]
                        let msg = extractUpstreamErrorObject(resp?["error"])
                            ?? extractUpstreamErrorObject(obj["error"])
                            ?? "上游响应失败"
                        throw QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(msg)")
                    }
                    if eventType == "response.completed", let resp = obj["response"] as? [String: Any] {
                        if let errText = extractUpstreamErrorObject(resp["error"]) {
                            throw QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(errText)")
                        }
                        let parsed = extractReplyFromJSON(resp)
                        if !parsed.text.isEmpty || !parsed.toolCalls.isEmpty {
                            completedReply = parsed
                        }
                        continue
                    }
                    if eventType == "response.output_text.delta", let delta = obj["delta"] as? String, !delta.isEmpty {
                        pieces.append(delta)
                        continue
                    }
                    if eventType == "content_block_delta",
                       let delta = obj["delta"] as? [String: Any],
                       (delta["type"] as? String) == "text_delta",
                       let text = delta["text"] as? String, !text.isEmpty {
                        pieces.append(text)
                        continue
                    }
                    if let errText = extractUpstreamErrorObject(obj["error"]) {
                        throw QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(errText)")
                    }
                    if let choices = obj["choices"] as? [[String: Any]], let first = choices.first,
                       let delta = first["delta"] as? [String: Any],
                       let calls = delta["tool_calls"] as? [[String: Any]] {
                        for call in calls {
                            let fn = call["function"] as? [String: Any]
                            let fnName = (fn?["name"] as? String) ?? ""
                            let idx = (call["index"] as? Int) ?? (fnName.isEmpty ? (openAIToolCalls.keys.max() ?? 0) : openAIToolCalls.count)
                            var cur = openAIToolCalls[idx] ?? ("", "")
                            if !fnName.isEmpty { cur.name = fnName }
                            if let a = fn?["arguments"] as? String, !a.isEmpty { cur.args += a }
                            openAIToolCalls[idx] = cur
                        }
                    }
                    let parsed = extractReplyFromJSON(obj)
                    if !parsed.text.isEmpty { pieces.append(parsed.text) }
                    for c in parsed.citations where !seenURLs.contains(c.url) {
                        seenURLs.insert(c.url)
                        citations.append(QwenURLCitation(url: c.url, title: c.title, index: citations.count))
                    }
                }
            }
            if let done = completedReply {
                return QwenLLMReply(
                    text: QwenProtocol.stripLeadingThinking(done.text),
                    toolCalls: done.toolCalls,
                    citations: done.citations
                )
            }
            let tools: [QwenToolCall] = openAIToolCalls
                .sorted(by: { $0.key < $1.key })
                .compactMap { (_, v) in
                    v.name.isEmpty ? nil : QwenToolCall(name: v.name, arguments: parseJSONArguments(v.args))
                }
            let text = QwenProtocol.stripLeadingThinking(pieces.joined())
            return QwenLLMReply(text: text, toolCalls: tools, citations: citations)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw QwenUpstreamError(statusCode: statusCode, message: "上游返回非 JSON 内容：\(extractErrorMessage(trimmed))")
        }
        if let errText = extractUpstreamErrorObject(json["error"]) {
            throw QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(errText)")
        }
        if let status = json["status"] as? String, status == "failed" {
            let reason = extractUpstreamErrorObject(json["incomplete_details"]) ?? "上游返回 status=failed"
            throw QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(reason)")
        }
        let reply = extractReplyFromJSON(json)
        return QwenLLMReply(
            text: QwenProtocol.stripLeadingThinking(reply.text),
            toolCalls: reply.toolCalls,
            citations: reply.citations
        )
    }

    private static func extractReplyFromJSON(_ json: [String: Any]) -> QwenLLMReply {
        var textParts: [String] = []
        var toolCalls: [QwenToolCall] = []
        var citations: [QwenURLCitation] = []
        var seenURLs = Set<String>()

        func addCitation(url rawURL: String?, title rawTitle: String?) {
            guard citations.count < 8,
                  let url = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines),
                  (url.hasPrefix("http://") || url.hasPrefix("https://")),
                  !seenURLs.contains(url) else { return }
            seenURLs.insert(url)
            let title = (rawTitle ?? "").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            citations.append(QwenURLCitation(url: url, title: title.isEmpty ? url : title, index: citations.count))
        }

        // 1. OpenAI Responses API (`output: [...]`)
        if let output = json["output"] as? [[String: Any]] {
            for item in output {
                let type = item["type"] as? String ?? ""
                if type == "message", let content = item["content"] as? [[String: Any]] {
                    for part in content {
                        if let t = part["text"] as? String, !t.isEmpty { textParts.append(t) }
                        if let anns = part["annotations"] as? [[String: Any]] {
                            for ann in anns {
                                let cite = (ann["url_citation"] as? [String: Any]) ?? ann
                                addCitation(url: cite["url"] as? String, title: cite["title"] as? String)
                            }
                        }
                    }
                } else if type == "function_call", let name = item["name"] as? String {
                    let args = parseJSONArguments(item["arguments"])
                    toolCalls.append(QwenToolCall(name: name, arguments: args))
                }
            }
            if textParts.isEmpty, let direct = json["output_text"] as? String, !direct.isEmpty {
                textParts.append(direct)
            }
            return QwenLLMReply(text: textParts.joined(separator: "\n"), toolCalls: toolCalls, citations: citations)
        }

        // 2. OpenAI Chat Completions (`choices: [...]`)
        if let choices = json["choices"] as? [[String: Any]], let first = choices.first {
            let msg = (first["message"] as? [String: Any]) ?? (first["delta"] as? [String: Any]) ?? [:]
            if let s = msg["content"] as? String, !s.isEmpty {
                textParts.append(s)
            } else if let arr = msg["content"] as? [[String: Any]] {
                for p in arr {
                    if let s = p["text"] as? String, !s.isEmpty { textParts.append(s) }
                }
            }
            if let calls = msg["tool_calls"] as? [[String: Any]] {
                for call in calls {
                    if let fn = call["function"] as? [String: Any], let name = fn["name"] as? String {
                        toolCalls.append(QwenToolCall(name: name, arguments: parseJSONArguments(fn["arguments"])))
                    }
                }
            }
            if let anns = msg["annotations"] as? [[String: Any]] {
                for ann in anns {
                    let cite = (ann["url_citation"] as? [String: Any]) ?? ann
                    addCitation(url: cite["url"] as? String, title: cite["title"] as? String)
                }
            }
            return QwenLLMReply(text: textParts.joined(), toolCalls: toolCalls, citations: citations)
        }

        // 3. Anthropic Messages (`content: [...]`)
        if let content = json["content"] as? [[String: Any]] {
            for block in content {
                let type = block["type"] as? String ?? ""
                if type == "text", let t = block["text"] as? String, !t.isEmpty {
                    textParts.append(t)
                    if let cites = block["citations"] as? [[String: Any]] {
                        for c in cites { addCitation(url: c["url"] as? String, title: c["title"] as? String) }
                    }
                } else if type == "tool_use", let name = block["name"] as? String {
                    let input = (block["input"] as? [String: Any]) ?? [:]
                    toolCalls.append(QwenToolCall(name: name, arguments: input))
                }
            }
            return QwenLLMReply(text: textParts.joined(separator: "\n"), toolCalls: toolCalls, citations: citations)
        }

        // 4. Google Gemini (`candidates: [...]`)
        if let candidates = json["candidates"] as? [[String: Any]], let first = candidates.first {
            let parts = ((first["content"] as? [String: Any])?["parts"] as? [[String: Any]]) ?? []
            for p in parts {
                if (p["thought"] as? Bool) == true { continue }
                if let t = p["text"] as? String, !t.isEmpty { textParts.append(t) }
                if let fc = p["functionCall"] as? [String: Any], let name = fc["name"] as? String {
                    toolCalls.append(QwenToolCall(name: name, arguments: (fc["args"] as? [String: Any]) ?? [:]))
                }
            }
            if let grounding = first["groundingMetadata"] as? [String: Any],
               let chunks = grounding["groundingChunks"] as? [[String: Any]] {
                for ch in chunks {
                    if let web = ch["web"] as? [String: Any] {
                        addCitation(url: web["uri"] as? String, title: web["title"] as? String)
                    }
                }
            }
            return QwenLLMReply(text: textParts.joined(separator: "\n"), toolCalls: toolCalls, citations: citations)
        }

        return QwenLLMReply(text: "", toolCalls: [], citations: [])
    }

    // MARK: - Execute Chat Call With Tool Fallback & Retry

    static func callChat(
        config: QwenBridgeConfig,
        systemPrompt: String,
        messages: [QwenMessage],
        allowImageTool: Bool,
        allowWebSearch: Bool,
        maxTokens: Int? = nil,
        retryDelay: TimeInterval = 0.8
    ) throws -> QwenLLMReply {
        let nowNote = formattedCurrentTimeNote()
        let fullSystem = systemPrompt + "\n\n" + nowNote

        // Graceful fallback ladder: (img + web) -> (img only) -> (plain chat).
        var attempts: [(img: Bool, web: Bool)] = [(allowImageTool, allowWebSearch)]
        if allowImageTool && allowWebSearch { attempts.append((true, false)) }
        if allowImageTool || allowWebSearch { attempts.append((false, false)) }

        var lastError: Error?
        for (idx, step) in attempts.enumerated() {
            do {
                let req = try buildChatRequest(
                    config: config,
                    systemPrompt: fullSystem,
                    messages: messages,
                    includeImageTool: step.img,
                    includeWebSearch: step.web,
                    maxTokens: maxTokens
                )
                let (status, data) = try executeWithRetry(request: req, timeout: config.effectiveTimeout, retryDelay: retryDelay)
                return try parseChatResponse(statusCode: status, data: data)
            } catch let err as QwenUpstreamError {
                lastError = err
                if idx < attempts.count - 1 && err.isToolsRejected { continue }
                throw err
            } catch {
                throw error
            }
        }
        throw lastError ?? QwenUpstreamError(statusCode: nil, message: "模型请求失败")
    }

    // MARK: - Real-Time Streaming Chat Client (4 Wire Formats + Safe Fallback)

    /// Filters leading `<think>`/`<thinking>`/`<thought>`/`<reasoning>` blocks and JSON-wrapped replies
    /// on the fly while streaming normal answer chunks immediately with near-zero latency.
    struct LiveTextFilter {
        private static let thinkingTags: [(open: String, close: String)] = [
            ("<think>", "</think>"),
            ("<thinking>", "</thinking>"),
            ("<thought>", "</thought>"),
            ("<reasoning>", "</reasoning>"),
        ]

        private enum State {
            case leading
            case insideTag(closing: String)
            case passThrough
            case holdJSON
        }

        private var state: State = .leading
        private var buffer = ""

        mutating func push(_ chunk: String) -> String {
            guard !chunk.isEmpty else { return "" }
            switch state {
            case .passThrough:
                return chunk
            case .holdJSON:
                return ""
            case .insideTag(let closing):
                buffer += chunk
                if let endRange = buffer.range(of: closing, options: .caseInsensitive) {
                    let after = String(buffer[endRange.upperBound...].drop(while: \.isWhitespace))
                    buffer = ""
                    state = .leading
                    return after.isEmpty ? "" : push(after)
                }
                // Keep only a short suffix window to match split closing tags in O(1) memory/time.
                let keepLen = closing.count
                if buffer.count > keepLen * 2 {
                    buffer = String(buffer.suffix(keepLen))
                }
                return ""
            case .leading:
                buffer += chunk
                let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return "" }
                let lower = trimmed.lowercased()
                for tag in Self.thinkingTags {
                    if lower.hasPrefix(tag.open) {
                        state = .insideTag(closing: tag.close)
                        let rest = String(trimmed.dropFirst(tag.open.count))
                        buffer = ""
                        return rest.isEmpty ? "" : push(rest)
                    }
                }
                if Self.thinkingTags.contains(where: { $0.open.hasPrefix(lower) }) {
                    return ""
                }
                if trimmed.hasPrefix("{") {
                    state = .holdJSON
                    buffer = ""
                    return ""
                }
                state = .passThrough
                let out = String(buffer.drop(while: \.isWhitespace))
                buffer = ""
                return out
            }
        }
    }

    private final class StreamingSSEDelegate: NSObject, URLSessionDataDelegate {
        let onTextDelta: (String) -> Void
        let sem = DispatchSemaphore(value: 0)

        private let lock = NSLock()
        private var closed = false
        private(set) var statusCode = 0
        private(set) var isSSEContentType = false
        private(set) var rawBuffer = Data()
        private let maxRawBufferBytes = 4 * 1024 * 1024
        private var lineBuffer = Data()
        private var pendingEventName = ""
        private var textFilter = LiveTextFilter()

        private var pieces: [String] = []
        private var completedReply: QwenLLMReply?
        private var upstreamError: QwenUpstreamError?
        private var transportError: Error?
        private var sawAnySSELine = false
        private var emittedAnyDelta = false

        // Incremental tool call accumulators across OpenAI Chat / Responses / Anthropic / Gemini
        private var openAIToolCalls: [Int: (name: String, args: String)] = [:]
        private var anthropicToolBlocks: [Int: (name: String, args: String)] = [:]
        private var responsesToolItems: [String: (name: String, args: String)] = [:]
        private var immediateToolCalls: [QwenToolCall] = []
        private var citations: [QwenURLCitation] = []
        private var seenURLs = Set<String>()

        init(onTextDelta: @escaping (String) -> Void) {
            self.onTextDelta = onTextDelta
        }

        var didEmit: Bool {
            lock.lock()
            defer { lock.unlock() }
            return emittedAnyDelta
        }

        func close() {
            lock.lock()
            closed = true
            lock.unlock()
        }

        private func addCitation(url rawURL: String?, title rawTitle: String?) {
            guard citations.count < 8,
                  let url = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines),
                  (url.hasPrefix("http://") || url.hasPrefix("https://")),
                  !seenURLs.contains(url) else { return }
            seenURLs.insert(url)
            let title = (rawTitle ?? "").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            citations.append(QwenURLCitation(url: url, title: title.isEmpty ? url : title, index: citations.count))
        }

        private func emitLiveText(_ rawText: String) {
            guard !closed, !rawText.isEmpty else { return }
            pieces.append(rawText)
            let safeChunk = textFilter.push(rawText)
            if !safeChunk.isEmpty {
                emittedAnyDelta = true
                onTextDelta(safeChunk)
            }
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            lock.lock()
            if closed {
                lock.unlock()
                completionHandler(.cancel)
                return
            }
            if let http = response as? HTTPURLResponse {
                statusCode = http.statusCode
                let ct = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
                isSSEContentType = ct.contains("text/event-stream")
            }
            lock.unlock()
            completionHandler(.allow)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            lock.lock()
            defer { lock.unlock() }
            guard !closed else { return }
            if (200..<300).contains(statusCode) {
                if !sawAnySSELine && rawBuffer.count < maxRawBufferBytes {
                    let remaining = maxRawBufferBytes - rawBuffer.count
                    rawBuffer.append(data.prefix(remaining))
                }
                lineBuffer.append(data)
                while let nl = lineBuffer.firstIndex(of: 0x0A) {
                    let lineData = lineBuffer[..<nl]
                    lineBuffer.removeSubrange(...nl)
                    let line = String(decoding: lineData, as: UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
                    processLine(line)
                    if closed { return }
                }
            } else if rawBuffer.count < 65536 {
                let remaining = 65536 - rawBuffer.count
                rawBuffer.append(data.prefix(remaining))
            }
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            lock.lock()
            if !closed && !lineBuffer.isEmpty && (200..<300).contains(statusCode) {
                let tail = String(decoding: lineBuffer, as: UTF8.self).trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
                lineBuffer.removeAll()
                processLine(tail)
            }
            if let error { transportError = error }
            lock.unlock()
            sem.signal()
        }

        private func processLine(_ line: String) {
            if line.isEmpty {
                pendingEventName = ""
                return
            }
            if line.hasPrefix("event:") {
                pendingEventName = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces).lowercased()
                return
            }
            guard line.hasPrefix("data:") else { return }
            if !sawAnySSELine {
                sawAnySSELine = true
                rawBuffer.removeAll(keepingCapacity: false)
            }
            let payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            guard !payload.isEmpty && payload != "[DONE]" else { return }
            guard let d = payload.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return }

            let eventType = obj["type"] as? String ?? ""

            // 1. Error events across providers
            if eventType == "error" || pendingEventName == "error" {
                let msg = QwenBridgeLLMClient.extractUpstreamErrorObject(obj["error"])
                    ?? QwenBridgeLLMClient.extractUpstreamErrorObject(obj["message"])
                    ?? "上游返回错误事件"
                upstreamError = QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(msg)")
                return
            }
            if eventType == "response.failed" || eventType == "response.incomplete" {
                let resp = obj["response"] as? [String: Any]
                if eventType == "response.incomplete", let resp {
                    let parsed = QwenBridgeLLMClient.extractReplyFromJSON(resp)
                    if !parsed.text.isEmpty || !parsed.toolCalls.isEmpty || !parsed.citations.isEmpty {
                        completedReply = parsed
                        return
                    }
                }
                let msg = QwenBridgeLLMClient.extractUpstreamErrorObject(resp?["error"])
                    ?? QwenBridgeLLMClient.extractUpstreamErrorObject(obj["error"])
                    ?? "上游响应失败"
                upstreamError = QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(msg)")
                return
            }
            if let errText = QwenBridgeLLMClient.extractUpstreamErrorObject(obj["error"]) {
                upstreamError = QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(errText)")
                return
            }

            // 2. OpenAI Responses API streaming events
            if eventType == "response.output_text.delta", let delta = obj["delta"] as? String {
                emitLiveText(delta)
                return
            }
            if eventType == "response.output_text.annotation.added", let ann = obj["annotation"] as? [String: Any] {
                let cite = (ann["url_citation"] as? [String: Any]) ?? ann
                addCitation(url: cite["url"] as? String, title: cite["title"] as? String)
                return
            }
            if eventType == "response.output_item.added",
               let item = obj["item"] as? [String: Any],
               (item["type"] as? String) == "function_call",
               let itemID = item["id"] as? String,
               let name = item["name"] as? String {
                responsesToolItems[itemID] = (name, (item["arguments"] as? String) ?? "")
                return
            }
            if eventType == "response.function_call_arguments.delta",
               let itemID = obj["item_id"] as? String,
               let delta = obj["delta"] as? String,
               var cur = responsesToolItems[itemID] {
                cur.args += delta
                responsesToolItems[itemID] = cur
                return
            }
            if eventType == "response.function_call_arguments.done",
               let itemID = obj["item_id"] as? String,
               let finalArgs = obj["arguments"] as? String,
               var cur = responsesToolItems[itemID] {
                cur.args = finalArgs
                responsesToolItems[itemID] = cur
                return
            }
            if eventType == "response.output_item.done",
               let item = obj["item"] as? [String: Any],
               (item["type"] as? String) == "function_call",
               let itemID = item["id"] as? String,
               let name = item["name"] as? String {
                let args = (item["arguments"] as? String) ?? responsesToolItems[itemID]?.args ?? ""
                responsesToolItems[itemID] = (name, args)
                return
            }
            if eventType == "response.completed", let resp = obj["response"] as? [String: Any] {
                if let errText = QwenBridgeLLMClient.extractUpstreamErrorObject(resp["error"]) {
                    upstreamError = QwenUpstreamError(statusCode: statusCode, message: "上游报错：\(errText)")
                    return
                }
                let parsed = QwenBridgeLLMClient.extractReplyFromJSON(resp)
                if !parsed.text.isEmpty || !parsed.toolCalls.isEmpty || !parsed.citations.isEmpty {
                    completedReply = parsed
                }
                return
            }

            // 3. Anthropic Messages API streaming events
            if eventType == "content_block_start",
               let idx = obj["index"] as? Int,
               let block = obj["content_block"] as? [String: Any],
               (block["type"] as? String) == "tool_use",
               let name = block["name"] as? String {
                anthropicToolBlocks[idx] = (name, "")
                return
            }
            if eventType == "content_block_delta", let delta = obj["delta"] as? [String: Any] {
                let dType = delta["type"] as? String ?? ""
                if dType == "text_delta", let text = delta["text"] as? String {
                    emitLiveText(text)
                } else if dType == "input_json_delta",
                          let idx = obj["index"] as? Int,
                          let partial = delta["partial_json"] as? String,
                          var cur = anthropicToolBlocks[idx] {
                    cur.args += partial
                    anthropicToolBlocks[idx] = cur
                } else if dType == "citations_delta", let cite = delta["citation"] as? [String: Any] {
                    addCitation(url: cite["url"] as? String, title: cite["title"] as? String)
                }
                return
            }

            // 4. OpenAI Chat Completions streaming chunks (`choices[0].delta`)
            if let choices = obj["choices"] as? [[String: Any]], let first = choices.first {
                let delta = (first["delta"] as? [String: Any]) ?? (first["message"] as? [String: Any]) ?? [:]
                if let s = delta["content"] as? String, !s.isEmpty {
                    emitLiveText(s)
                } else if let arr = delta["content"] as? [[String: Any]] {
                    for p in arr {
                        if let s = p["text"] as? String, !s.isEmpty { emitLiveText(s) }
                    }
                }
                if let calls = delta["tool_calls"] as? [[String: Any]] {
                    for call in calls {
                        let fn = call["function"] as? [String: Any]
                        let fnName = (fn?["name"] as? String) ?? ""
                        let idx: Int
                        if let explicit = call["index"] as? Int {
                            idx = explicit
                        } else if fnName.isEmpty, let latest = openAIToolCalls.keys.max() {
                            idx = latest
                        } else {
                            idx = openAIToolCalls.count
                        }
                        var cur = openAIToolCalls[idx] ?? ("", "")
                        if !fnName.isEmpty { cur.name = fnName }
                        if let a = fn?["arguments"] as? String, !a.isEmpty { cur.args += a }
                        openAIToolCalls[idx] = cur
                    }
                }
                if let anns = delta["annotations"] as? [[String: Any]] {
                    for ann in anns {
                        let cite = (ann["url_citation"] as? [String: Any]) ?? ann
                        addCitation(url: cite["url"] as? String, title: cite["title"] as? String)
                    }
                }
                return
            }

            // 5. Google Gemini SSE (`candidates[0].content.parts`)
            if let candidates = obj["candidates"] as? [[String: Any]], let first = candidates.first {
                let parts = ((first["content"] as? [String: Any])?["parts"] as? [[String: Any]]) ?? []
                for p in parts {
                    if (p["thought"] as? Bool) == true { continue }
                    if let t = p["text"] as? String, !t.isEmpty { emitLiveText(t) }
                    if let fc = p["functionCall"] as? [String: Any], let name = fc["name"] as? String {
                        immediateToolCalls.append(QwenToolCall(name: name, arguments: (fc["args"] as? [String: Any]) ?? [:]))
                    }
                }
                if let grounding = first["groundingMetadata"] as? [String: Any],
                   let chunks = grounding["groundingChunks"] as? [[String: Any]] {
                    for ch in chunks {
                        if let web = ch["web"] as? [String: Any] {
                            addCitation(url: web["uri"] as? String, title: web["title"] as? String)
                        }
                    }
                }
            }
        }

        func finalizeReply() throws -> QwenLLMReply {
            lock.lock()
            defer { lock.unlock() }
            if let transportError {
                throw QwenUpstreamError(
                    statusCode: nil,
                    message: "无法连接模型服务：\(transportError.localizedDescription)",
                    isTransientTransport: QwenBridgeLLMClient.isTransientTransportError(transportError)
                )
            }
            guard (200..<300).contains(statusCode) else {
                let rawText = String(decoding: rawBuffer, as: UTF8.self)
                throw QwenUpstreamError(
                    statusCode: statusCode,
                    message: QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: statusCode, body: rawText)
                )
            }
            if let upstreamError { throw upstreamError }
            // Upstream ignored `stream: true` and returned normal JSON -> parse seamlessly!
            if !sawAnySSELine {
                return try QwenBridgeLLMClient.parseChatResponse(statusCode: statusCode, data: rawBuffer)
            }
            if let done = completedReply {
                return QwenLLMReply(
                    text: QwenProtocol.stripLeadingThinking(done.text),
                    toolCalls: done.toolCalls,
                    citations: done.citations.isEmpty ? citations : done.citations
                )
            }
            var tools = immediateToolCalls
            for (_, v) in openAIToolCalls.sorted(by: { $0.key < $1.key }) where !v.name.isEmpty {
                tools.append(QwenToolCall(name: v.name, arguments: QwenBridgeLLMClient.parseJSONArguments(v.args)))
            }
            for (_, v) in anthropicToolBlocks.sorted(by: { $0.key < $1.key }) where !v.name.isEmpty {
                tools.append(QwenToolCall(name: v.name, arguments: QwenBridgeLLMClient.parseJSONArguments(v.args)))
            }
            for (_, v) in responsesToolItems where !v.name.isEmpty {
                tools.append(QwenToolCall(name: v.name, arguments: QwenBridgeLLMClient.parseJSONArguments(v.args)))
            }
            let text = QwenProtocol.stripLeadingThinking(pieces.joined())
            return QwenLLMReply(text: text, toolCalls: tools, citations: citations)
        }
    }

    static func callChatStreaming(
        config: QwenBridgeConfig,
        systemPrompt: String,
        messages: [QwenMessage],
        allowImageTool: Bool,
        allowWebSearch: Bool,
        maxTokens: Int? = nil,
        retryDelay: TimeInterval = 0.8,
        cancellation: QwenStreamCancellation? = nil,
        onTextDelta: @escaping (String) -> Void
    ) throws -> QwenLLMReply {
        let nowNote = formattedCurrentTimeNote()
        let fullSystem = systemPrompt + "\n\n" + nowNote

        var attempts: [(img: Bool, web: Bool)] = [(allowImageTool, allowWebSearch)]
        if allowImageTool && allowWebSearch { attempts.append((true, false)) }
        if allowImageTool || allowWebSearch { attempts.append((false, false)) }

        let timeout = config.effectiveTimeout
        let retryBudget = min(timeout * 0.6, 20.0)

        var lastError: Error?
        for (idx, step) in attempts.enumerated() {
            if cancellation?.isCancelled == true {
                throw QwenUpstreamError(statusCode: nil, message: "客户端已取消请求。")
            }
            let req = try buildChatRequest(
                config: config,
                systemPrompt: fullSystem,
                messages: messages,
                includeImageTool: step.img,
                includeWebSearch: step.web,
                maxTokens: maxTokens,
                stream: true
            )

            for retry in 0...1 {
                let attemptStart = Date()
                let delegate = StreamingSSEDelegate { delta in
                    onTextDelta(delta)
                }
                do {
                    let session = makeSession(timeout: timeout, delegate: delegate)
                    defer { session.finishTasksAndInvalidate() }
                    let task = session.dataTask(with: req)
                    cancellation?.register {
                        delegate.close()
                        task.cancel()
                    }
                    if cancellation?.isCancelled == true {
                        delegate.close()
                        task.cancel()
                        throw QwenUpstreamError(statusCode: nil, message: "客户端已取消请求。")
                    }
                    task.resume()
                    if delegate.sem.wait(timeout: .now() + timeout + 2) == .timedOut {
                        delegate.close()
                        task.cancel()
                        throw QwenUpstreamError(statusCode: nil, message: "请求超时（\(Int(timeout)) 秒），请检查代理节点或 API 地址。")
                    }
                    if cancellation?.isCancelled == true {
                        delegate.close()
                        throw QwenUpstreamError(statusCode: nil, message: "客户端已取消请求。")
                    }
                    return try delegate.finalizeReply()
                } catch let err as QwenUpstreamError {
                    let didEmit = delegate.didEmit
                    lastError = err
                    if cancellation?.isCancelled == true { throw err }
                    if !didEmit && retry == 0 && err.isTransientRetryable && Date().timeIntervalSince(attemptStart) < retryBudget {
                        if retryDelay > 0 { Thread.sleep(forTimeInterval: retryDelay) }
                        continue
                    }
                    if !didEmit && err.isStreamRejected {
                        return try callChat(
                            config: config,
                            systemPrompt: systemPrompt,
                            messages: messages,
                            allowImageTool: step.img,
                            allowWebSearch: step.web,
                            maxTokens: maxTokens,
                            retryDelay: retryDelay
                        )
                    }
                    if !didEmit && idx < attempts.count - 1 && err.isToolsRejected {
                        break
                    }
                    throw err
                } catch {
                    throw error
                }
            }
        }
        throw lastError ?? QwenUpstreamError(statusCode: nil, message: "模型请求失败")
    }

    // MARK: - Image Generation & Image Editing

    static func buildImageRequest(
        target: (baseURL: String, model: String, apiKey: String, isGemini: Bool, isXAI: Bool, isOpenAI: Bool),
        prompt: String,
        referenceImages: [(mime: String, base64: String)]
    ) throws -> URLRequest {
        var headers: [String: String] = [
            "Content-Type": "application/json",
            "Accept": "application/json",
            "User-Agent": userAgent,
        ]
        let urlStr: String
        let body: [String: Any]

        if target.isGemini {
            let cleanRoot = target.baseURL.replacingOccurrences(of: #"/openai$"#, with: "", options: .regularExpression)
            let cleanModel = target.model.replacingOccurrences(of: #"^models/"#, with: "", options: .regularExpression)
            let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanModel
            urlStr = "\(cleanRoot)/models/\(encodedModel):generateContent"
            if !target.apiKey.isEmpty { headers["x-goog-api-key"] = target.apiKey }
            var parts: [[String: Any]] = referenceImages.map { ["inlineData": ["mimeType": $0.mime, "data": $0.base64]] }
            parts.append(["text": prompt])
            body = [
                "contents": [["role": "user", "parts": parts]],
                "generationConfig": ["responseModalities": ["IMAGE"]],
            ]
        } else {
            if !target.apiKey.isEmpty { headers["Authorization"] = "Bearer \(target.apiKey)" }
            if !referenceImages.isEmpty && (target.isOpenAI || target.isXAI) {
                urlStr = appendPath(target.baseURL, "/images/edits")
                var obj: [String: Any] = ["model": target.model, "prompt": prompt]
                if target.isOpenAI {
                    obj["images"] = referenceImages.map { ["image_url": "data:\($0.mime);base64,\($0.base64)"] }
                    if target.model.lowercased().hasPrefix("gpt-image") { obj["output_format"] = "jpeg" }
                } else {
                    if referenceImages.count == 1 {
                        obj["image"] = ["url": "data:\(referenceImages[0].mime);base64,\(referenceImages[0].base64)", "type": "image_url"]
                    } else {
                        obj["images"] = referenceImages.map { ["url": "data:\($0.mime);base64,\($0.base64)", "type": "image_url"] }
                    }
                }
                body = obj
            } else {
                urlStr = appendPath(target.baseURL, "/images/generations")
                var obj: [String: Any] = ["model": target.model, "prompt": prompt]
                if target.model.lowercased().hasPrefix("gpt-image") { obj["output_format"] = "jpeg" }
                body = obj
            }
        }

        guard let url = URL(string: urlStr) else {
            throw QwenUpstreamError(statusCode: nil, message: "绘图地址格式错误：\(urlStr)")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        return req
    }

    static func parseImageResponse(statusCode: Int, data: Data) throws -> (base64: String?, url: String?) {
        let raw = String(decoding: data, as: UTF8.self)
        guard (200..<300).contains(statusCode) else {
            throw QwenUpstreamError(statusCode: statusCode, message: formatHTTPError(prefix: "绘图接口返回", statusCode: statusCode, body: raw))
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw QwenUpstreamError(statusCode: statusCode, message: "绘图接口返回非 JSON 数据")
        }
        if let msg = extractUpstreamErrorObject(json["error"]) {
            throw QwenUpstreamError(statusCode: statusCode, message: "绘图报错：\(msg)")
        }
        // Gemini native response
        if let candidates = json["candidates"] as? [[String: Any]], let first = candidates.first,
           let parts = (first["content"] as? [String: Any])?["parts"] as? [[String: Any]] {
            for p in parts {
                if (p["thought"] as? Bool) == true { continue }
                let blob = (p["inlineData"] as? [String: Any]) ?? (p["inline_data"] as? [String: Any])
                if let b64 = blob?["data"] as? String, !b64.isEmpty {
                    return (b64, nil)
                }
            }
            throw QwenUpstreamError(statusCode: statusCode, message: "绘图模型未返回图片内容")
        }
        // OpenAI / xAI / compatible (`data[]` or `images[]`)
        let list = (json["data"] as? [[String: Any]]) ?? (json["images"] as? [[String: Any]])
        if let first = list?.first {
            if let b64 = (first["b64_json"] as? String) ?? (first["b64"] as? String), !b64.isEmpty {
                return (b64, nil)
            }
            if let url = first["url"] as? String, !url.isEmpty {
                return (nil, url)
            }
        }
        throw QwenUpstreamError(statusCode: statusCode, message: "绘图接口未返回可用图片")
    }

    private static func isBlockedPrivateOrLoopbackIP(_ host: String) -> Bool {
        var clean = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if clean.hasPrefix("[") && clean.hasSuffix("]") && clean.count >= 2 {
            clean = String(clean.dropFirst().dropLast())
        }
        if let pct = clean.firstIndex(of: "%") {
            clean = String(clean[..<pct])
        }
        var addr4 = in_addr()
        if inet_pton(AF_INET, clean, &addr4) == 1 {
            let ip = UInt32(bigEndian: addr4.s_addr)
            let a = (ip >> 24) & 0xFF
            let b = (ip >> 16) & 0xFF
            if a == 0 || a == 10 || a == 127 || a >= 224 { return true }
            if a == 169 && b == 254 { return true }
            if a == 172 && (16...31).contains(b) { return true }
            if a == 192 && b == 168 { return true }
            if a == 100 && (64...127).contains(b) { return true }
            return false
        }
        var addr6 = in6_addr()
        if inet_pton(AF_INET6, clean, &addr6) == 1 {
            let bytes: [UInt8] = withUnsafeBytes(of: &addr6) { Array($0) }
            guard bytes.count == 16 else { return true }
            let allZero = bytes.allSatisfy { $0 == 0 }
            let isLoopback = bytes[0..<15].allSatisfy { $0 == 0 } && bytes[15] == 1
            if allZero || isLoopback { return true }
            if (bytes[0] & 0xFE) == 0xFC { return true } // fc00::/7 ULA
            if bytes[0] == 0xFE && (bytes[1] & 0xC0) == 0x80 { return true } // fe80::/10 link-local
            if bytes[0] == 0xFF { return true } // multicast
            // IPv4-mapped IPv6 (::ffff:a.b.c.d)
            if bytes[0..<10].allSatisfy({ $0 == 0 }) && bytes[10] == 0xFF && bytes[11] == 0xFF {
                let mapped = "\(bytes[12]).\(bytes[13]).\(bytes[14]).\(bytes[15])"
                return isBlockedPrivateOrLoopbackIP(mapped)
            }
            return false
        }
        return false
    }

    /// Validates an upstream-supplied image download URL against SSRF (strictly HTTPS, non-loopback,
    /// non-private/link-local, non-self-looping Qwen hosts).
    static func validateExternalImageURL(_ url: URL) throws {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" else {
            throw QwenUpstreamError(statusCode: nil, message: "拒绝下载非 HTTPS 图片链接（安全拦截）")
        }
        guard let host = url.host?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !host.isEmpty else {
            throw QwenUpstreamError(statusCode: nil, message: "拒绝下载缺少主机名的图片链接")
        }
        if host == "localhost"
            || host.hasSuffix(".localhost")
            || host.hasSuffix(".local")
            || host.hasSuffix(".internal")
            || QwenBridgeConstants.allowedHosts.contains(host)
            || isBlockedPrivateOrLoopbackIP(host) {
            throw QwenUpstreamError(statusCode: nil, message: "拒绝访问本机或内网图片链接（SSRF 拦截）")
        }
    }

    private static func verifyResolvedHostIsPublic(_ host: String) throws {
        var hints = addrinfo()
        hints.ai_socktype = SOCK_STREAM
        var res: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &res) == 0, let first = res else { return }
        defer { freeaddrinfo(first) }
        var cur: UnsafeMutablePointer<addrinfo>? = first
        while let info = cur {
            if let sa = info.pointee.ai_addr {
                var hostBuf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(sa, info.pointee.ai_addrlen, &hostBuf, socklen_t(hostBuf.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: hostBuf)
                    // Allow Clash Fake-IP (198.18.0.0/15) for proxied public hosts, but block loopback/LAN/link-local.
                    if isBlockedPrivateOrLoopbackIP(ip) {
                        throw QwenUpstreamError(statusCode: nil, message: "图片链接解析至本机或内网地址（SSRF 拦截）")
                    }
                }
            }
            cur = info.pointee.ai_next
        }
    }

    private final class BoundedImageDownloadDelegate: NSObject, URLSessionDataDelegate, URLSessionTaskDelegate {
        let maxBytes: Int
        let sem = DispatchSemaphore(value: 0)
        private let lock = NSLock()
        private(set) var statusCode = 0
        private(set) var buffer = Data()
        private(set) var error: Error?

        init(maxBytes: Int = 12 * 1024 * 1024) {
            self.maxBytes = maxBytes
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            guard let target = request.url else {
                completionHandler(nil)
                return
            }
            do {
                try QwenBridgeLLMClient.validateExternalImageURL(target)
                if let h = target.host { try QwenBridgeLLMClient.verifyResolvedHostIsPublic(h) }
                completionHandler(request)
            } catch let err {
                lock.lock()
                error = err
                lock.unlock()
                completionHandler(nil)
            }
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            lock.lock()
            if let http = response as? HTTPURLResponse {
                statusCode = http.statusCode
            }
            let expected = response.expectedContentLength
            if expected > Int64(maxBytes) {
                error = QwenUpstreamError(statusCode: statusCode, message: "生成图片体积超过 12 MB 上限")
                lock.unlock()
                completionHandler(.cancel)
                return
            }
            lock.unlock()
            completionHandler(.allow)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            lock.lock()
            if buffer.count + data.count > maxBytes {
                error = QwenUpstreamError(statusCode: statusCode, message: "生成图片体积超过 12 MB 上限")
                lock.unlock()
                dataTask.cancel()
                return
            }
            buffer.append(data)
            lock.unlock()
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError err: Error?) {
            lock.lock()
            if error == nil, let err {
                error = QwenUpstreamError(statusCode: nil, message: "下载生成图片失败：\(err.localizedDescription)")
            }
            lock.unlock()
            sem.signal()
        }
    }

    private static func downloadValidatedExternalImage(url: URL, timeout: TimeInterval) throws -> Data {
        try validateExternalImageURL(url)
        if let h = url.host {
            try verifyResolvedHostIsPublic(h)
        }
        var dlReq = URLRequest(url: url)
        dlReq.httpMethod = "GET"
        dlReq.setValue("image/*", forHTTPHeaderField: "Accept")
        dlReq.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let delegate = BoundedImageDownloadDelegate(maxBytes: 12 * 1024 * 1024)
        let session = makeSession(timeout: timeout, delegate: delegate)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: dlReq)
        task.resume()
        if delegate.sem.wait(timeout: .now() + timeout + 2) == .timedOut {
            task.cancel()
            throw QwenUpstreamError(statusCode: nil, message: "下载生成图片超时")
        }
        if let err = delegate.error { throw err }
        guard (200..<300).contains(delegate.statusCode), !delegate.buffer.isEmpty else {
            throw QwenUpstreamError(statusCode: delegate.statusCode, message: "下载生成图片失败（HTTP \(delegate.statusCode)）")
        }
        return delegate.buffer
    }

    static func generateImageBytes(
        config: QwenBridgeConfig,
        prompt: String,
        referenceImages: [(mime: String, base64: String)]
    ) throws -> Data {
        guard let target = config.resolvedImageTarget() else {
            throw QwenUpstreamError(statusCode: nil, message: "未配置绘图模型或缺少对应服务商的独立 API Key，请在设置中检查。")
        }
        let req = try buildImageRequest(target: target, prompt: prompt, referenceImages: referenceImages)
        let (status, data) = try executeWithRetry(request: req, timeout: config.effectiveTimeout)
        let parsed = try parseImageResponse(statusCode: status, data: data)
        if let b64 = parsed.base64 {
            let clean = b64.replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression)
            guard let imgData = Data(base64Encoded: clean), !imgData.isEmpty else {
                throw QwenUpstreamError(statusCode: nil, message: "图片 Base64 解码失败")
            }
            return imgData
        }
        if let urlStr = parsed.url, let url = URL(string: urlStr) {
            return try downloadValidatedExternalImage(url: url, timeout: max(15, config.effectiveTimeout / 2))
        }
        throw QwenUpstreamError(statusCode: nil, message: "绘图结果为空")
    }

    // MARK: - Live Pre-Flight Connectivity Test & Model Auto-Discovery (Zero sudo)

    static func buildModelsRequest(config: QwenBridgeConfig) throws -> URLRequest {
        let baseURL = config.normalizedBaseURL()
        guard !baseURL.isEmpty else {
            throw QwenUpstreamError(statusCode: nil, message: "接口地址无效，请检查服务商地址配置。")
        }
        let apiKey = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        var headers: [String: String] = [
            "Accept": "application/json",
            "User-Agent": userAgent,
        ]
        let urlStr: String
        switch config.apiFormat {
        case .gemini:
            let cleanRoot = baseURL.replacingOccurrences(of: #"/openai$"#, with: "", options: .regularExpression)
            urlStr = appendPath(cleanRoot, "/models")
            if !apiKey.isEmpty { headers["x-goog-api-key"] = apiKey }
        case .anthropic:
            urlStr = appendPath(baseURL, "/models")
            if !apiKey.isEmpty {
                headers["x-api-key"] = apiKey
                if config.provider == .custom {
                    headers["Authorization"] = "Bearer \(apiKey)"
                }
            }
            headers["anthropic-version"] = "2023-06-01"
        case .openaiResponses, .openaiChat:
            urlStr = appendPath(baseURL, "/models")
            if !apiKey.isEmpty { headers["Authorization"] = "Bearer \(apiKey)" }
        }
        guard let url = URL(string: urlStr) else {
            throw QwenUpstreamError(statusCode: nil, message: "接口 URL 格式错误：\(urlStr)")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        return req
    }

    static func isImageModelID(_ modelID: String) -> Bool {
        let lower = modelID.lowercased()
        return lower.hasPrefix("gpt-image")
            || lower.hasPrefix("dall-e")
            || lower.hasPrefix("imagen")
            || lower.hasPrefix("grok-imagine")
            || lower.hasPrefix("flux")
            || lower.contains("flash-image")
            || lower.contains("-image-")
            || lower.hasSuffix("-image")
            || lower.contains("image-preview")
            || lower.contains("stable-diffusion")
            || lower.contains("sdxl")
    }

    static func isNonChatUtilityModelID(_ modelID: String) -> Bool {
        let lower = modelID.lowercased()
        let blocked = [
            "embedding", "embed-", "whisper", "tts-", "moderation",
            "babbage-", "davinci-", "transcribe", "realtime", "sora",
            "aqa", "audio-preview", "rerank",
        ]
        return blocked.contains { lower.contains($0) }
    }

    static func parseModelsResponse(
        statusCode: Int,
        data: Data,
        apiFormat: QwenBridgeAPIFormat
    ) throws -> (chatModels: [String], imageModels: [String]) {
        let raw = String(decoding: data, as: UTF8.self)
        guard (200..<300).contains(statusCode) else {
            throw QwenUpstreamError(statusCode: statusCode, message: formatHTTPError(prefix: "拉取模型返回", statusCode: statusCode, body: raw))
        }
        let parsedObj = try? JSONSerialization.jsonObject(with: data)
        var rawIDs: [String] = []

        if let json = parsedObj as? [String: Any] {
            if let errText = extractUpstreamErrorObject(json["error"]) {
                throw QwenUpstreamError(statusCode: statusCode, message: "拉取模型报错：\(errText)")
            }
            if let list = json["data"] as? [[String: Any]] {
                for item in list {
                    if let id = item["id"] as? String, !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        rawIDs.append(id.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                }
            } else if let list = json["models"] as? [[String: Any]] {
                for item in list {
                    let rawName = (item["name"] as? String) ?? (item["id"] as? String) ?? ""
                    let clean = rawName
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .replacingOccurrences(of: #"^models/"#, with: "", options: .regularExpression)
                    guard !clean.isEmpty else { continue }
                    if apiFormat == .gemini, let methods = item["supportedGenerationMethods"] as? [String], !methods.isEmpty {
                        let supportsGen = methods.contains { m in
                            let l = m.lowercased()
                            return l.contains("generatecontent") || l.contains("predict")
                        }
                        if !supportsGen { continue }
                    }
                    rawIDs.append(clean)
                }
            } else if let arr = json["data"] as? [String] {
                rawIDs.append(contentsOf: arr.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
            }
        } else if let arr = parsedObj as? [String] {
            rawIDs.append(contentsOf: arr.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })
        } else {
            throw QwenUpstreamError(statusCode: statusCode, message: "拉取模型返回非 JSON 数据")
        }

        var seen = Set<String>()
        var chatModels: [String] = []
        var imageModels: [String] = []
        for id in rawIDs where !seen.contains(id) {
            seen.insert(id)
            if isImageModelID(id) {
                imageModels.append(id)
            } else if !isNonChatUtilityModelID(id) {
                chatModels.append(id)
            }
        }
        chatModels.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        imageModels.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        return (chatModels, imageModels)
    }

    private static func localizedText(_ zh: String, ja: String, en: String, lang: String) -> String {
        switch lang {
        case "ja": return ja
        case "en": return en
        default: return zh
        }
    }

    private static func localizedErrorSummary(_ error: Error, lang: String) -> String {
        if lang == "zh-Hans" { return error.localizedDescription }
        if let up = error as? QwenUpstreamError {
            if let code = up.statusCode {
                switch code {
                case 401, 403:
                    return localizedText(up.message, ja: "認証エラー（HTTP \(code)）：API Key または権限を確認してください。", en: "Authentication error (HTTP \(code)): check your API Key and permissions.", lang: lang)
                case 404:
                    return localizedText(up.message, ja: "エンドポイントまたはモデルが見つかりません（HTTP 404）。URL と形式を確認してください。", en: "Endpoint or model not found (HTTP 404): verify the API URL, format, and model name.", lang: lang)
                case 429:
                    return localizedText(up.message, ja: "レート制限またはクォータ超過（HTTP 429）。しばらく待ってから再試行してください。", en: "Rate limited or quota exceeded (HTTP 429). Retry shortly or check account balance.", lang: lang)
                case 502, 503, 504, 520, 521, 522, 523, 524:
                    return localizedText(up.message, ja: "上流ゲートウェイが一時的に利用できません（HTTP \(code)）。しばらくして再試行してください。", en: "Upstream gateway temporarily unavailable (HTTP \(code)). Please retry shortly.", lang: lang)
                default:
                    return localizedText(up.message, ja: "上流エラー（HTTP \(code)）", en: "Upstream error (HTTP \(code))", lang: lang)
                }
            }
            if up.message.contains("超时") {
                return localizedText(up.message, ja: "リクエストがタイムアウトしました。プロキシや API URL を確認してください。", en: "Request timed out. Check your proxy node or API URL.", lang: lang)
            }
            if up.message.contains("无法连接") {
                return localizedText(up.message, ja: "モデルサービスに接続できません。ネットワークやプロキシを確認してください。", en: "Could not reach the model endpoint. Check your network or proxy.", lang: lang)
            }
            if up.message.contains("接口地址无效") || up.message.contains("URL") {
                return localizedText(up.message, ja: "API URL が無効です。エンドポイント設定を確認してください。", en: "Invalid API URL. Check your endpoint configuration.", lang: lang)
            }
        }
        return error.localizedDescription
    }

    static func fetchAvailableModels(config: QwenBridgeConfig, language: String = "zh-Hans") -> (ok: Bool, chatModels: [String], imageModels: [String], summary: String) {
        do {
            let req = try buildModelsRequest(config: config)
            let (status, data) = try executeWithRetry(request: req, timeout: 12)
            let result = try parseModelsResponse(statusCode: status, data: data, apiFormat: config.apiFormat)
            let total = result.chatModels.count + result.imageModels.count
            if total == 0 {
                return (false, [], [], localizedText(
                    "该接口未返回可用模型列表，可手动输入模型名。",
                    ja: "利用可能なモデル一覧が返りませんでした。モデル名を手動で入力してください。",
                    en: "Endpoint returned no available models. Enter a model name manually.",
                    lang: language
                ))
            }
            let summary = localizedText(
                "已检测到 \(result.chatModels.count) 个对话模型" + (result.imageModels.isEmpty ? "" : "、\(result.imageModels.count) 个绘图模型"),
                ja: "会話モデル \(result.chatModels.count) 件" + (result.imageModels.isEmpty ? "" : "・画像モデル \(result.imageModels.count) 件") + "を検出",
                en: "Found \(result.chatModels.count) chat model(s)" + (result.imageModels.isEmpty ? "" : " and \(result.imageModels.count) image model(s)"),
                lang: language
            )
            return (true, result.chatModels, result.imageModels, summary)
        } catch {
            return (false, [], [], localizedErrorSummary(error, lang: language))
        }
    }

    static func testConnection(config: QwenBridgeConfig, language: String = "zh-Hans") -> (ok: Bool, summary: String) {
        let testMsg = [QwenMessage(role: "user", parts: [.text("Reply with OK only.")])]
        var probeCfg = config
        probeCfg.timeoutSeconds = min(config.timeoutSeconds, 25)
        do {
            // Omit tight maxTokens cap so reasoning models (o3/gpt-5/gemini-2.5-pro/deepseek-reasoner)
            // don't exhaust their token budget on hidden reasoning and return empty text.
            let reply = try callChat(
                config: probeCfg,
                systemPrompt: "Reply concisely with OK.",
                messages: testMsg,
                allowImageTool: false,
                allowWebSearch: false,
                maxTokens: nil
            )
            let preview = String(reply.text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
            if preview.isEmpty {
                return (false, localizedText(
                    "接口返回 HTTP 200 但未解析到模型回复，请检查协议格式（Responses / Chat）或接口地址。",
                    ja: "HTTP 200 は返りましたが応答本文を解析できませんでした。API 形式（Responses / Chat）や URL を確認してください。",
                    en: "Received HTTP 200 but could not parse a model reply. Check API format (Responses / Chat) or endpoint URL.",
                    lang: language
                ))
            }
            return (true, localizedText(
                "\(config.provider.shortLabel) · \(config.effectiveModel) 连通成功（回复：\(preview)）",
                ja: "\(config.provider.shortLabel) · \(config.effectiveModel) 接続成功（応答：\(preview)）",
                en: "\(config.provider.shortLabel) · \(config.effectiveModel) connected (reply: \(preview))",
                lang: language
            ))
        } catch {
            return (false, localizedErrorSummary(error, lang: language))
        }
    }

    // MARK: - HTTP Transport & Helpers

    static func isTransientRetryableStatus(_ statusCode: Int) -> Bool {
        [502, 503, 504, 520, 521, 522, 523].contains(statusCode)
    }

    static func isTransientTransportError(_ error: Error) -> Bool {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            switch ns.code {
            case NSURLErrorNetworkConnectionLost, NSURLErrorCannotConnectToHost:
                return true
            default:
                break
            }
        }
        if ns.domain == NSPOSIXErrorDomain
            && (ns.code == Int(POSIXErrorCode.ECONNRESET.rawValue) || ns.code == Int(POSIXErrorCode.EPIPE.rawValue)) {
            return true
        }
        let desc = ns.localizedDescription
        let lower = desc.lowercased()
        return lower.contains("connection reset")
            || lower.contains("eof")
            || lower.contains("network connection was lost")
            || lower.contains("broken pipe")
            || desc.contains("网络连接已中断")
            || desc.contains("连接已重置")
    }

    private static func executeWithRetry(request: URLRequest, timeout: TimeInterval, retryDelay: TimeInterval = 0.8) throws -> (Int, Data) {
        let session = pooledSession()
        var timedRequest = request
        timedRequest.timeoutInterval = timeout

        func once() throws -> (Int, Data) {
            let sem = DispatchSemaphore(value: 0)
            var resultStatus = 0
            var resultData = Data()
            var resultError: Error?
            let task = session.dataTask(with: timedRequest) { data, resp, err in
                if let err { resultError = err }
                if let http = resp as? HTTPURLResponse { resultStatus = http.statusCode }
                if let data { resultData = data }
                sem.signal()
            }
            task.resume()
            if sem.wait(timeout: .now() + timeout + 2) == .timedOut {
                task.cancel()
                throw QwenUpstreamError(statusCode: nil, message: "请求超时（\(Int(timeout)) 秒），请检查代理节点或 API 地址。")
            }
            if let resultError {
                throw QwenUpstreamError(
                    statusCode: nil,
                    message: "无法连接模型服务：\(resultError.localizedDescription)",
                    isTransientTransport: isTransientTransportError(resultError)
                )
            }
            return (resultStatus, resultData)
        }

        let startedAt = Date()
        let retryBudget = min(timeout * 0.6, 20.0)
        do {
            let (status, data) = try once()
            if isTransientRetryableStatus(status), Date().timeIntervalSince(startedAt) < retryBudget {
                if retryDelay > 0 { Thread.sleep(forTimeInterval: retryDelay) }
                return try once()
            }
            return (status, data)
        } catch let err as QwenUpstreamError {
            if err.isTransientRetryable, Date().timeIntervalSince(startedAt) < retryBudget {
                if retryDelay > 0 { Thread.sleep(forTimeInterval: min(retryDelay, 0.5)) }
                return try once()
            }
            throw err
        }
    }

    private static func appendPath(_ base: String, _ suffix: String) -> String {
        var b = base
        while b.hasSuffix("/") { b.removeLast() }
        if b.lowercased().hasSuffix(suffix.lowercased()) { return b }
        return b + suffix
    }

    private static func parseJSONArguments(_ raw: Any?) -> [String: Any] {
        if let dict = raw as? [String: Any] { return dict }
        if let str = raw as? String, let data = str.data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return dict
        }
        return [:]
    }

    /// Extracts a non-null upstream error string from a JSON `"error"` field.
    /// OpenAI Responses API and many relays include `"error": null` on every successful 200 response,
    /// which `JSONSerialization` decodes as `NSNull()` and must NOT be treated as an error.
    private static func extractUpstreamErrorObject(_ raw: Any?) -> String? {
        guard let raw, !(raw is NSNull) else { return nil }
        if let b = raw as? Bool { return b ? "unknown error" : nil }
        if let s = raw as? String {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : String(trimmed.prefix(220))
        }
        if let dict = raw as? [String: Any] {
            if dict.isEmpty { return nil }
            if let msg = dict["message"] as? String {
                let trimmed = msg.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return String(trimmed.prefix(220)) }
            }
            if let nested = extractUpstreamErrorObject(dict["error"]) { return nested }
            if let code = dict["code"] as? String, !code.isEmpty { return String(code.prefix(220)) }
            if let data = try? JSONSerialization.data(withJSONObject: dict),
               let s = String(data: data, encoding: .utf8), !s.isEmpty {
                return String(s.prefix(220))
            }
            return nil
        }
        return String("\(raw)".prefix(220))
    }

    static func formatHTTPError(prefix: String, statusCode: Int, body: String) -> String {
        let extracted = extractErrorMessage(body)
        if let hint = gatewayHint(for: statusCode) {
            if isGenericGatewayMessage(extracted, statusCode: statusCode) {
                return "\(prefix) HTTP \(statusCode)（\(hint)）"
            }
            return "\(prefix) HTTP \(statusCode)（\(hint)）：\(extracted)"
        }
        return "\(prefix) HTTP \(statusCode)：\(extracted)"
    }

    private static func gatewayHint(for statusCode: Int) -> String? {
        switch statusCode {
        case 502: return "中转站或源站暂时不可用，请稍后重试"
        case 503: return "上游服务暂时过载或维护，请稍后重试"
        case 504, 524: return "上游源站响应超时，请稍后重试"
        case 520, 521, 522, 523: return "上游源站连接异常，请稍后重试"
        default: return nil
        }
    }

    private static func isGenericGatewayMessage(_ extracted: String, statusCode: Int) -> Bool {
        let normalized = extracted
            .lowercased()
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".:-")))
        let generic: Set<String> = [
            "无响应正文",
            "bad gateway",
            "service unavailable",
            "service temporarily unavailable",
            "gateway timeout",
            "gateway time-out",
            "\(statusCode) bad gateway",
            "\(statusCode) service unavailable",
            "\(statusCode) service temporarily unavailable",
            "\(statusCode) gateway timeout",
            "\(statusCode) gateway time-out",
            "error \(statusCode): bad gateway",
            "error \(statusCode): service unavailable",
            "error \(statusCode): gateway timeout",
            "error \(statusCode): gateway time-out",
            "\(statusCode): bad gateway",
            "\(statusCode): service unavailable",
            "\(statusCode): gateway timeout",
        ]
        return generic.contains(normalized)
    }

    private static func isStatusOnlyTitle(_ title: String) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.range(of: #"^(?i)error\s+\d{3}\b"#, options: .regularExpression) != nil {
            return true
        }
        if trimmed.range(of: #"^\d{3}\s*[:\-]?\s*[A-Za-z][A-Za-z\s\-]{2,40}$"#, options: .regularExpression) != nil {
            return true
        }
        return false
    }

    private static func extractDetailField(_ raw: Any?) -> String? {
        guard let raw, !(raw is NSNull) else { return nil }
        if let s = raw as? String {
            let t = s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? nil : t
        }
        if let dict = raw as? [String: Any] {
            return extractUpstreamErrorObject(dict)
        }
        if let arr = raw as? [Any] {
            for item in arr {
                if let s = item as? String {
                    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !t.isEmpty { return t }
                } else if let dict = item as? [String: Any] {
                    for k in ["msg", "message", "detail"] {
                        if let s = (dict[k] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                            return s
                        }
                    }
                }
            }
        }
        return nil
    }

    private static func decodeBasicHTMLEntities(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }

    private static func extractHTMLTitleOrText(_ trimmed: String) -> String? {
        guard trimmed.hasPrefix("<") else { return nil }
        let lower = trimmed.lowercased()
        let looksHTML = lower.contains("<!doctype") || lower.contains("<html")
            || lower.contains("<head") || lower.contains("<body") || lower.contains("<title")
        guard looksHTML else { return nil }

        let ns = trimmed as NSString
        let fullRange = NSRange(location: 0, length: ns.length)
        for tag in ["title", "h1"] {
            if let regex = try? NSRegularExpression(pattern: "<\(tag)[^>]*>([\\s\\S]*?)</\(tag)>", options: [.caseInsensitive]),
               let match = regex.firstMatch(in: trimmed, range: fullRange),
               match.numberOfRanges > 1 {
                let rawInner = ns.substring(with: match.range(at: 1))
                let stripped = decodeBasicHTMLEntities(
                    rawInner.replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
                )
                    .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !stripped.isEmpty {
                    return String(stripped.prefix(180))
                }
            }
        }

        let noScripts = trimmed
            .replacingOccurrences(of: #"(?is)<script\b[^>]*>[\s\S]*?</script>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?is)<style\b[^>]*>[\s\S]*?</style>"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
        let plain = decodeBasicHTMLEntities(noScripts)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.isEmpty ? "无响应正文" : String(plain.prefix(180))
    }

    static func extractErrorMessage(_ body: String) -> String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if let data = trimmed.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let msg = extractUpstreamErrorObject(json["error"]) {
                return String(msg.prefix(200))
            }
            for key in ["message", "msg"] {
                if let msg = (json[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !msg.isEmpty {
                    return String(msg.prefix(200))
                }
            }
            let detailText = extractDetailField(json["detail"])
            let titleText = (json["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if let detail = detailText, !detail.isEmpty {
                if !titleText.isEmpty,
                   !detail.lowercased().contains(titleText.lowercased()),
                   !isStatusOnlyTitle(titleText) {
                    return String("\(titleText) — \(detail)".prefix(200))
                }
                return String(detail.prefix(200))
            }
            if !titleText.isEmpty {
                return String(titleText.prefix(200))
            }
        }
        if let htmlSummary = extractHTMLTitleOrText(trimmed) {
            return htmlSummary
        }
        let clean = trimmed.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
        return clean.isEmpty ? "无响应正文" : String(clean.prefix(180))
    }

    private static func formattedCurrentTimeNote() -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "yyyy-MM-dd HH:mm (EEEE)"
        return "当前时间：\(fmt.string(from: Date()))"
    }

    private static let imageToolDescription = "根据用户的要求生成新图片，或基于对话里用户发来的照片或之前生成的图片进行修改、重绘、换背景、转风格。只在用户明确要求画图、生成图片、修图、改图、换一张图时调用。"

    private static let imageToolParameters: [String: Any] = [
        "type": "object",
        "properties": [
            "prompt": ["type": "string", "description": "给绘图模型的详细英文描述：主体、风格、构图、光线、色调；改图时明确写出保留和修改的部分。"],
            "caption": ["type": "string", "description": "用用户的语言写一两句话，说明画了或改了什么。"],
            "use_input_images": ["type": "boolean", "description": "是否基于对话里最近的照片或之前生成的图片修改；改图设 true，画全新图设 false。"],
        ],
        "required": ["prompt", "caption"],
    ]

    private static func geminiSchema(_ raw: Any) -> Any {
        if let dict = raw as? [String: Any] {
            var out: [String: Any] = [:]
            for (k, v) in dict {
                if k == "type", let s = v as? String {
                    out[k] = s.uppercased()
                } else {
                    out[k] = geminiSchema(v)
                }
            }
            return out
        }
        if let arr = raw as? [Any] {
            return arr.map(geminiSchema)
        }
        return raw
    }
}
