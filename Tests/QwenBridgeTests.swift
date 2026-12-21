import Foundation
import Network
import Security

var qwenPassed = 0
func qExpect(_ cond: Bool, _ msg: String, file: StaticString = #file, line: UInt = #line) {
    if !cond {
        fputs("FAIL [\(file):\(line)]: \(msg)\n", stderr)
        exit(1)
    }
}

func qTest(_ name: String, _ body: () throws -> Void) {
    do {
        try body()
        qwenPassed += 1
        print("PASS [QwenBridge]: \(name)")
    } catch {
        fputs("FAIL [QwenBridge] \(name): \(error)\n", stderr)
        exit(1)
    }
}

// Valid 1x1 red PNG (67 bytes) for binary image inspection & end-to-end hosting tests.
let samplePNG1x1 = Data(base64Encoded:
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
)!

func loadCertificate(fromPEMPath path: String) -> SecCertificate? {
    guard let pem = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
    let lines = pem.components(separatedBy: .newlines).filter { !$0.hasPrefix("-----") && !$0.isEmpty }
    guard let der = Data(base64Encoded: lines.joined()) else { return nil }
    return SecCertificateCreateWithData(nil, der as CFData)
}

func evaluateTLSChain(leaf: SecCertificate, ca: SecCertificate, host: String) -> Bool {
    let policy = SecPolicyCreateSSL(true, host as CFString)
    var trust: SecTrust?
    let status = SecTrustCreateWithCertificates([leaf] as CFArray, policy, &trust)
    guard status == errSecSuccess, let trust else { return false }
    SecTrustSetAnchorCertificates(trust, [ca] as CFArray)
    SecTrustSetAnchorCertificatesOnly(trust, true)
    var err: CFError?
    return SecTrustEvaluateWithError(trust, &err)
}

func runLiveTLSRequest(
    port: UInt16,
    sniHost: String,
    caCert: SecCertificate,
    rawHTTPRequest: String
) throws -> (statusCode: Int, headers: [String: String], body: Data) {
    let tlsOpts = NWProtocolTLS.Options()
    let secOpts = tlsOpts.securityProtocolOptions
    sec_protocol_options_set_tls_server_name(secOpts, sniHost)
    sec_protocol_options_add_tls_application_protocol(secOpts, "http/1.1")
    sec_protocol_options_set_verify_block(secOpts, { _, trust, complete in
        let secTrust = sec_trust_copy_ref(trust).takeRetainedValue()
        SecTrustSetAnchorCertificates(secTrust, [caCert] as CFArray)
        SecTrustSetAnchorCertificatesOnly(secTrust, true)
        SecTrustSetPolicies(secTrust, SecPolicyCreateSSL(true, sniHost as CFString))
        var err: CFError?
        let ok = SecTrustEvaluateWithError(secTrust, &err)
        complete(ok)
    }, DispatchQueue.global(qos: .userInitiated))

    let params = NWParameters(tls: tlsOpts)
    let conn = NWConnection(
        host: NWEndpoint.Host("127.0.0.1"),
        port: NWEndpoint.Port(rawValue: port)!,
        using: params
    )
    let q = DispatchQueue(label: "MacOverseas.QwenBridgeTest.Client.\(UUID().uuidString)")
    let sem = DispatchSemaphore(value: 0)
    var responseBytes = Data()
    var failure: Error?
    var finished = false
    let lock = NSLock()

    func done(_ err: Error? = nil) {
        lock.lock()
        if finished { lock.unlock(); return }
        finished = true
        failure = err
        lock.unlock()
        conn.cancel()
        sem.signal()
    }

    func receiveLoop() {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, err in
            if let data, !data.isEmpty {
                responseBytes.append(data)
            }
            if isComplete || err != nil {
                done(responseBytes.isEmpty ? err : nil)
            } else {
                receiveLoop()
            }
        }
    }

    conn.stateUpdateHandler = { state in
        switch state {
        case .ready:
            conn.send(content: Data(rawHTTPRequest.utf8), completion: .contentProcessed { err in
                if let err { done(err); return }
                receiveLoop()
            })
        case .failed(let err):
            done(err)
        default:
            break
        }
    }
    conn.start(queue: q)
    if sem.wait(timeout: .now() + 8) == .timedOut {
        done(QwenBridgeCertError.commandFailed("Live TLS test timed out"))
    }
    if let failure { throw failure }

    let sep = Data("\r\n\r\n".utf8)
    guard let range = responseBytes.range(of: sep),
          let headStr = String(data: responseBytes[..<range.lowerBound], encoding: .utf8) else {
        throw QwenBridgeCertError.invalidMaterial("Malformed HTTP response from loopback TLS server")
    }
    let lines = headStr.components(separatedBy: "\r\n")
    let statusParts = (lines.first ?? "").split(separator: " ")
    let statusCode = statusParts.count >= 2 ? (Int(statusParts[1]) ?? 0) : 0
    var headers: [String: String] = [:]
    for line in lines.dropFirst() {
        if let idx = line.firstIndex(of: ":") {
            let k = String(line[..<idx]).trimmingCharacters(in: .whitespaces).lowercased()
            let v = String(line[line.index(after: idx)...]).trimmingCharacters(in: .whitespaces)
            headers[k] = v
        }
    }
    let body = Data(responseBytes[range.upperBound...])
    return (statusCode, headers, body)
}

@main
enum QwenBridgeTestRunner {
    static func main() throws {
        // MARK: - 1. Cryptographically Name-Constrained Per-Machine CA & Shred Verification

        let tmpCertDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MacOverseasQwenCertTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpCertDir) }

        var generatedMaterial: QwenBridgeCertMaterial!
        var loadedIdentity: SecIdentity!
        var loadedCACert: SecCertificate!

qTest("1. Constrained RSA-2048 CA shreds ca.key and enforces X.509 nameConstraints for 3 Qwen hosts only") {
    generatedMaterial = try QwenBridgeCertTool.generateConstrainedCertificates(in: tmpCertDir.path)
    let fm = FileManager.default
    qExpect(fm.fileExists(atPath: generatedMaterial.caCertPath), "ca.crt must exist")
    qExpect(fm.fileExists(atPath: generatedMaterial.leafP12Path), "leaf.p12 must exist")
    qExpect(generatedMaterial.caSHA1Hex.count == 40, "CA SHA-1 hex must be 40 chars")
    for sensitive in ["ca.key", "leaf.key", "leaf.crt", "leaf.csr", "ca.cnf", "csr.cnf", "ext.cnf", "ca.srl"] {
        let p = tmpCertDir.appendingPathComponent(sensitive).path
        qExpect(!fm.fileExists(atPath: p), "sensitive temp file must be shredded: \(sensitive)")
    }

    // Verify critical X.509 Name Constraints in ca.crt via openssl x509 -text
    let proc = Process()
    let pipe = Pipe()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
    proc.arguments = ["x509", "-in", generatedMaterial.caCertPath, "-noout", "-text"]
    proc.standardOutput = pipe
    try proc.run()
    let certText = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    proc.waitUntilExit()
    qExpect(certText.contains("X509v3 Name Constraints: critical"), "CA must carry critical Name Constraints")
    for host in QwenBridgeConstants.allowedHosts {
        qExpect(certText.contains("DNS:\(host)"), "CA permitted constraints must include \(host)")
    }
    qExpect(!certText.contains("apple.com"), "CA must never list apple.com")

    // Load PKCS#12 identity in memory (kSecImportToMemoryOnly on macOS 15+) and verify:
    // (a) SecKeyCreateSignature succeeds (regression guard against -25308 Keychain ACL errors after upgrade),
    // (b) leaf cert is NOT written into user/system keychains,
    // (c) SecTrust evaluates true ONLY for the 3 Qwen hosts.
    loadedIdentity = try QwenBridgeCertTool.loadSecIdentity(
        p12Path: generatedMaterial.leafP12Path,
        passphrase: generatedMaterial.p12Passphrase
    )
    var leafCertOpt: SecCertificate?
    qExpect(SecIdentityCopyCertificate(loadedIdentity, &leafCertOpt) == errSecSuccess, "SecIdentityCopyCertificate must succeed")
    let leafCert = leafCertOpt!
    let leafSHA1 = QwenBridgeTrustTool.sha1Hex(of: leafCert)
    qExpect(leafSHA1.count == 40, "leaf SHA-1 must be 40 hex chars")

    var privKeyOpt: SecKey?
    qExpect(SecIdentityCopyPrivateKey(loadedIdentity, &privKeyOpt) == errSecSuccess && privKeyOpt != nil, "SecIdentityCopyPrivateKey must succeed")
    var signErr: Unmanaged<CFError>?
    let sampleSig = SecKeyCreateSignature(
        privKeyOpt!,
        .rsaSignatureMessagePKCS1v15SHA256,
        Data("macoverseas-tls-handshake-signing-check".utf8) as CFData,
        &signErr
    )
    qExpect(sampleSig != nil && signErr == nil, "In-memory leaf private key must sign cleanly without -25308 errSecInteractionNotAllowed (err=\(String(describing: signErr?.takeRetainedValue())))")

    if #available(macOS 15.0, *) {
        var kcItems: CFTypeRef?
        let kcStatus = SecItemCopyMatching([
            kSecClass as String: kSecClassCertificate,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnRef as String: true,
        ] as CFDictionary, &kcItems)
        if kcStatus == errSecSuccess, let certs = kcItems as? [SecCertificate] {
            let leaked = certs.contains { QwenBridgeTrustTool.sha1Hex(of: $0) == leafSHA1 }
            qExpect(!leaked, "kSecImportToMemoryOnly must NOT persist generated leaf cert into Keychain (leaked SHA1=\(leafSHA1))")
        }
    }

    loadedCACert = loadCertificate(fromPEMPath: generatedMaterial.caCertPath)!

    // Verify extractMacOverseasLeafCertSHA1s targets ONLY MacOverseas-issued leaf certs (ignores CA cert & unrelated CAs)
    let leafPEM = "-----BEGIN CERTIFICATE-----\n" + (SecCertificateCopyData(leafCert) as Data).base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed]) + "\n-----END CERTIFICATE-----\n"
    let caPEM = try String(contentsOfFile: generatedMaterial.caCertPath, encoding: .utf8)
    let foreignCertPath = tmpCertDir.appendingPathComponent("foreign.crt").path
    let foreignKeyPath = tmpCertDir.appendingPathComponent("foreign.key").path
    let foreignProc = Process()
    foreignProc.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
    foreignProc.arguments = [
        "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-sha256", "-days", "1",
        "-subj", "/CN=prod-yabuli.qianwen.com/O=Unrelated Third Party CA",
        "-keyout", foreignKeyPath, "-out", foreignCertPath,
    ]
    foreignProc.standardOutput = Pipe()
    foreignProc.standardError = Pipe()
    try foreignProc.run()
    foreignProc.waitUntilExit()
    qExpect(foreignProc.terminationStatus == 0, "foreign self-signed test cert generation must succeed")
    let foreignPEM = try String(contentsOfFile: foreignCertPath, encoding: .utf8)
    let combinedFindOutput = """
    SHA-1 hash: \(generatedMaterial.caSHA1Hex)
    \(caPEM)
    SHA-1 hash: \(leafSHA1)
    \(leafPEM)
    SHA-1 hash: 0000000000000000000000000000000000000000
    \(foreignPEM)
    """
    let matchedLeafSHA1s = QwenBridgeCertTool.extractMacOverseasLeafCertSHA1s(fromSecurityFindOutput: combinedFindOutput)
    qExpect(matchedLeafSHA1s == [leafSHA1], "extractMacOverseasLeafCertSHA1s must return ONLY our MacOverseas leaf cert SHA-1 (got \(matchedLeafSHA1s), expected [\(leafSHA1)])")

    for host in QwenBridgeConstants.allowedHosts {
        qExpect(evaluateTLSChain(leaf: leafCert, ca: loadedCACert, host: host), "SecTrust must accept \(host)")
    }
    for forbidden in ["apple.com", "gspe1-ssl.ls.apple.com", "icloud.com", "google.com"] {
        qExpect(!evaluateTLSChain(leaf: leafCert, ca: loadedCACert, host: forbidden), "SecTrust must reject \(forbidden)")
    }
}

// MARK: - 2. /private/etc/hosts Marker Block Idempotency & Clean Removal

qTest("2. QwenBridgeHostsBlock apply/idempotency/remove preserves unrelated hosts & Apple CDN entries") {
    let original = """
    127.0.0.1 localhost
    ::1 localhost
    1.2.3.4 updates-http.cdn-apple.com # macoverseas-apple-cdn-speedup
    """
    qExpect(!QwenBridgeHostsBlock.containsBlock(in: original), "original has no block")
    let applied = QwenBridgeHostsBlock.applyBlock(to: original)
    qExpect(QwenBridgeHostsBlock.containsBlock(in: applied), "applied must contain marker block")
    for host in QwenBridgeConstants.allowedHosts {
        qExpect(applied.contains("127.0.0.1 \(host)"), "must map IPv4 for \(host)")
        qExpect(applied.contains("::1 \(host)"), "must map IPv6 for \(host)")
    }
    qExpect(applied.contains("# macoverseas-apple-cdn-speedup"), "must preserve unrelated CDN entry")

    let reapplied = QwenBridgeHostsBlock.applyBlock(to: applied)
    qExpect(reapplied == applied, "applyBlock must be strictly idempotent")

    let removed = QwenBridgeHostsBlock.removeBlock(from: reapplied)
    qExpect(!QwenBridgeHostsBlock.containsBlock(in: removed), "removed must strip marker block")
    qExpect(!removed.contains("prod-yabuli.qianwen.com"), "removed must strip Qwen hosts")
    qExpect(removed.contains("127.0.0.1 localhost") && removed.contains("# macoverseas-apple-cdn-speedup"), "removed must preserve original entries")
}

// MARK: - 3. Qwen Wire Protocol Helpers, Session Store & Image Store

qTest("3. QwenProtocol cleans speech, unwraps JSON replies, strips <think>, splits Compose @@@ & parses JWT sub") {
    qExpect(QwenProtocol.cleanSpeech("嘿 Siri，帮我问一下千问今天上海天气怎么样") == "今天上海天气怎么样", "zh wake + route strip")
    qExpect(QwenProtocol.cleanSpeech("Hey Siri, 问千问 Swift 是什么") == "Swift 是什么", "en wake + zh route strip")
    qExpect(QwenProtocol.cleanSpeech("千问，帮我写一段简介") == "帮我写一段简介", "name prefix strip")

    qExpect(QwenProtocol.unwrapAssistantJSONReply(#"{"body":"正文内容","refinements":["A","B","C"]}"#) == "正文内容", "unwrap compose JSON")
    qExpect(QwenProtocol.unwrapAssistantJSONReply(#"{"content":"你好","suggestions":["","",""],"summary":"问候"}"#) == "你好", "unwrap chat JSON")
    qExpect(QwenProtocol.stripLeadingThinking("<think>先推理一下</think>\n最终答案") == "最终答案", "strip <think>")
    qExpect(QwenProtocol.stripLeadingThinking("<reasoning>step 1</reasoning>结果") == "结果", "strip <reasoning>")

    let (body, refs) = QwenProtocol.splitCompose("第一段正文\n第二段正文\n@@@\n1. 更正式一些\n- 更简短\n* 补充例子")
    qExpect(body == "第一段正文\n第二段正文", "compose body mismatch: \(body)")
    qExpect(refs == ["更正式一些", "更简短", "补充例子"], "compose refinements mismatch: \(refs)")

    let (_, paddedRefs) = QwenProtocol.splitCompose("只有正文\n@@@\n1. 润色一下")
    qExpect(paddedRefs.count == 3 && paddedRefs[0] == "润色一下", "compose should pad to 3 refinements")

    // JWT header.payload.sig where payload = {"sub":"987654321","iss":"qianwen"}
    let payloadB64 = Data(#"{"sub":"987654321","iss":"qianwen"}"#.utf8)
        .base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    qExpect(QwenProtocol.extractAccountID(fromAuthorizationHeader: "Bearer eyJhbGciOiJub25lIn0.\(payloadB64).sig") == "987654321", "JWT sub extraction")
    qExpect(QwenProtocol.extractAccountID(fromAuthorizationHeader: "invalid") == "0", "fallback account ID")

    let imgInfo = QwenImageStore.inspectImage(samplePNG1x1)
    qExpect(imgInfo?.mime == "image/png" && imgInfo?.ext == "png" && imgInfo?.width == 1 && imgInfo?.height == 1, "PNG 1x1 inspection")
    qExpect(QwenImageStore.inspectImage(Data("not-an-image-at-all".utf8)) == nil, "reject non-image bytes")

    // Session store trims leading assistant message & preserves user-led history
    let store = QwenSessionStore()
    store.remember(sessionID: "s1", messages: [
        QwenMessage(role: "assistant", parts: [.text("orphan")]),
        QwenMessage(role: "user", parts: [.text("hi")]),
        QwenMessage(role: "assistant", parts: [.text("hello")]),
    ])
    let recalled = store.recall(sessionID: "s1")
    qExpect(recalled.count == 2 && recalled[0].role == "user", "session must start with user role")
}

// MARK: - 4. Multi-Provider LLM Request Builders & Response Parsers

qTest("4. QwenBridgeLLMClient builds & parses all 4 wire formats (Responses, Chat, Anthropic, Gemini) + Image APIs") {
    let msgs = [QwenMessage(role: "user", parts: [.text("画一只猫")])]

    // (a) OpenAI Responses
    var cfg = QwenBridgeConfig.defaultConfig
    cfg.provider = .openai
    cfg.apiFormat = .openaiResponses
    cfg.apiKey = "sk-test-openai"
    cfg.model = "gpt-5.4"
    let respReq = try QwenBridgeLLMClient.buildChatRequest(config: cfg, systemPrompt: "sys", messages: msgs, includeImageTool: true, includeWebSearch: true)
    qExpect(respReq.url?.absoluteString == "https://api.openai.com/v1/responses", "OpenAI Responses URL")
    qExpect(respReq.value(forHTTPHeaderField: "Authorization") == "Bearer sk-test-openai", "OpenAI Bearer header")
    let respParsed = try QwenBridgeLLMClient.parseChatResponse(
        statusCode: 200,
        data: Data(#"{"output":[{"type":"function_call","name":"generate_image","arguments":"{\"prompt\":\"a cute cat\",\"caption\":\"给你画好了\"}"},{"type":"message","content":[{"type":"output_text","text":"好的","annotations":[{"type":"url_citation","url":"https://openai.com","title":"OpenAI"}]}]}]}"#.utf8)
    )
    qExpect(respParsed.toolCalls.first?.name == "generate_image" && (respParsed.toolCalls.first?.arguments["prompt"] as? String) == "a cute cat", "Responses tool call parse")
    qExpect(respParsed.citations.first?.url == "https://openai.com", "Responses citation parse")

    // (b) OpenAI Chat Completions
    cfg.provider = .deepseek
    cfg.apiFormat = .openaiChat
    cfg.baseURL = "https://api.deepseek.com/v1"
    cfg.model = "deepseek-chat"
    let chatReq = try QwenBridgeLLMClient.buildChatRequest(config: cfg, systemPrompt: "sys", messages: msgs, includeImageTool: true, includeWebSearch: false)
    qExpect(chatReq.url?.absoluteString == "https://api.deepseek.com/v1/chat/completions", "OpenAI Chat URL")
    let chatParsed = try QwenBridgeLLMClient.parseChatResponse(
        statusCode: 200,
        data: Data(#"{"choices":[{"message":{"content":"<think>thinking</think>最终回复"}}]}"#.utf8)
    )
    qExpect(chatParsed.text == "最终回复", "Chat completions <think> strip")

    // (c) Anthropic Messages
    cfg.provider = .claude
    cfg.apiFormat = .anthropic
    cfg.baseURL = "https://api.anthropic.com/v1"
    cfg.model = "claude-sonnet-4-6"
    cfg.apiKey = "sk-ant-test"
    let claudeReq = try QwenBridgeLLMClient.buildChatRequest(config: cfg, systemPrompt: "sys", messages: msgs, includeImageTool: true, includeWebSearch: true)
    qExpect(claudeReq.url?.absoluteString == "https://api.anthropic.com/v1/messages", "Anthropic URL")
    qExpect(claudeReq.value(forHTTPHeaderField: "x-api-key") == "sk-ant-test" && claudeReq.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01", "Anthropic headers")
    let claudeParsed = try QwenBridgeLLMClient.parseChatResponse(
        statusCode: 200,
        data: Data(#"{"content":[{"type":"text","text":"Claude 回复"},{"type":"tool_use","name":"generate_image","input":{"prompt":"cat"}}]}"#.utf8)
    )
    qExpect(claudeParsed.text == "Claude 回复" && claudeParsed.toolCalls.first?.name == "generate_image", "Anthropic parse")

    // (d) Google Gemini
    cfg.provider = .gemini
    cfg.apiFormat = .gemini
    cfg.baseURL = "https://generativelanguage.googleapis.com/v1beta"
    cfg.model = "gemini-3.5-flash-lite"
    cfg.apiKey = "AIzaTest"
    let gemReq = try QwenBridgeLLMClient.buildChatRequest(config: cfg, systemPrompt: "sys", messages: msgs, includeImageTool: true, includeWebSearch: true)
    qExpect(gemReq.url?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent", "Gemini URL")
    qExpect(gemReq.value(forHTTPHeaderField: "x-goog-api-key") == "AIzaTest", "Gemini API key header")
    let gemParsed = try QwenBridgeLLMClient.parseChatResponse(
        statusCode: 200,
        data: Data(#"{"candidates":[{"content":{"parts":[{"text":"hidden thought","thought":true},{"text":"Gemini 回复"}]},"groundingMetadata":{"groundingChunks":[{"web":{"uri":"https://ai.google.dev","title":"Google AI"}}]}}]}"#.utf8)
    )
    qExpect(gemParsed.text == "Gemini 回复" && gemParsed.citations.first?.url == "https://ai.google.dev", "Gemini thought skip & citation parse")

    // (e) Image generation & editing requests
    let oaiImgGen = try QwenBridgeLLMClient.buildImageRequest(
        target: ("https://api.openai.com/v1", "gpt-image-1", "sk-1", false, false, true),
        prompt: "sunset",
        referenceImages: []
    )
    qExpect(oaiImgGen.url?.absoluteString == "https://api.openai.com/v1/images/generations", "OpenAI image gen URL")
    let oaiImgEdit = try QwenBridgeLLMClient.buildImageRequest(
        target: ("https://api.openai.com/v1", "gpt-image-1", "sk-1", false, false, true),
        prompt: "add sunglasses",
        referenceImages: [("image/png", samplePNG1x1.base64EncodedString())]
    )
    qExpect(oaiImgEdit.url?.absoluteString == "https://api.openai.com/v1/images/edits", "OpenAI image edit URL")
    let gemImgParsed = try QwenBridgeLLMClient.parseImageResponse(
        statusCode: 200,
        data: Data(#"{"error":null,"candidates":[{"content":{"parts":[{"inlineData":{"mimeType":"image/png","data":"\#(samplePNG1x1.base64EncodedString())"}}]}}]}"#.utf8)
    )
    qExpect(gemImgParsed.base64 == samplePNG1x1.base64EncodedString(), "Gemini image response parse (including error:null)")

    // (f) Real OpenAI Responses JSON with "error": null (NSNull regression) + Responses SSE + real error handling
    let respNullErr = try QwenBridgeLLMClient.parseChatResponse(
        statusCode: 200,
        data: Data(#"{"id":"resp_123","object":"response","status":"completed","error":null,"incomplete_details":null,"output":[{"type":"reasoning","id":"rs_1","summary":[]},{"type":"message","content":[{"type":"output_text","text":"OK"}]}]}"#.utf8)
    )
    qExpect(respNullErr.text == "OK", "OpenAI Responses response with error:null must succeed, not throw <null>")

    let respSSE = """
    event: response.output_text.delta
    data: {"type":"response.output_text.delta","delta":"O"}

    event: response.output_text.delta
    data: {"type":"response.output_text.delta","delta":"K"}

    event: response.completed
    data: {"type":"response.completed","response":{"status":"completed","error":null,"output":[{"type":"message","content":[{"type":"output_text","text":"OK"}]}]}}

    """
    let respSSEParsed = try QwenBridgeLLMClient.parseChatResponse(statusCode: 200, data: Data(respSSE.utf8))
    qExpect(respSSEParsed.text == "OK", "OpenAI Responses SSE must parse completed response without duplicating deltas")

    var caughtRealError = false
    do {
        _ = try QwenBridgeLLMClient.parseChatResponse(
            statusCode: 200,
            data: Data(#"{"error":{"message":"invalid model name"}}"#.utf8)
        )
    } catch {
        caughtRealError = error.localizedDescription.contains("invalid model name")
    }
    qExpect(caughtRealError, "non-null error object must still throw clean error message")

    // (g) Model auto-discovery (/models) across OpenAI/Relay, Anthropic, and Gemini
    var relayCfg = QwenBridgeConfig.defaultConfig
    relayCfg.provider = .custom
    relayCfg.apiFormat = .openaiResponses
    relayCfg.baseURL = "https://api.example-relay.test"
    relayCfg.apiKey = "sk-relay-test"
    let relayModelsReq = try QwenBridgeLLMClient.buildModelsRequest(config: relayCfg)
    qExpect(relayModelsReq.url?.absoluteString == "https://api.example-relay.test/v1/models", "Relay bare host must normalize to /v1/models")
    qExpect(relayModelsReq.value(forHTTPHeaderField: "Authorization") == "Bearer sk-relay-test", "Relay models request must include Bearer auth")

    let relayModelsParsed = try QwenBridgeLLMClient.parseModelsResponse(
        statusCode: 200,
        data: Data(#"{"object":"list","error":null,"data":[{"id":"gpt-6.1-terra"},{"id":"gpt-5.4"},{"id":"gpt-image-1"},{"id":"text-embedding-3-large"},{"id":"whisper-1"},{"id":"dall-e-3"}]}"#.utf8),
        apiFormat: .openaiResponses
    )
    qExpect(relayModelsParsed.chatModels == ["gpt-5.4", "gpt-6.1-terra"], "chatModels must exclude embeddings/whisper/image models")
    qExpect(relayModelsParsed.imageModels == ["dall-e-3", "gpt-image-1"], "imageModels must capture image generators")

    var gemModelCfg = QwenBridgeConfig.defaultConfig
    gemModelCfg.provider = .gemini
    gemModelCfg.apiFormat = .gemini
    gemModelCfg.baseURL = "https://generativelanguage.googleapis.com/v1beta"
    gemModelCfg.apiKey = "AIzaModels"
    let gemModelsReq = try QwenBridgeLLMClient.buildModelsRequest(config: gemModelCfg)
    qExpect(gemModelsReq.url?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/models" && gemModelsReq.value(forHTTPHeaderField: "x-goog-api-key") == "AIzaModels", "Gemini models request URL & header")
    let gemModelsParsed = try QwenBridgeLLMClient.parseModelsResponse(
        statusCode: 200,
        data: Data(#"{"models":[{"name":"models/gemini-3.5-flash-lite","supportedGenerationMethods":["generateContent"]},{"name":"models/gemini-3.1-flash-image","supportedGenerationMethods":["generateContent"]},{"name":"models/text-embedding-004","supportedGenerationMethods":["embedContent"]}]}"#.utf8),
        apiFormat: .gemini
    )
    qExpect(gemModelsParsed.chatModels == ["gemini-3.5-flash-lite"] && gemModelsParsed.imageModels == ["gemini-3.1-flash-image"], "Gemini models parser must strip models/ prefix and filter generateContent")
}

// MARK: - 5. Live Loopback TLS End-to-End Server Test (Chat, Follow-Up, Compose, Vision, Image Hosting, Account, Passthrough)

qTest("5. Live loopback TLS 1.2+ server handles Siri chat, chunked follow-up, Compose, Vision, Image gen+GET, Account & Passthrough") {
    var cfg = QwenBridgeConfig.defaultConfig
    cfg.provider = .openai
    cfg.model = "gpt-5.4"
    cfg.apiKey = "sk-live-test"
    cfg.imageMode = .followChat
    cfg.imageModel = "gpt-image-1"
    cfg.enableWebSearch = true

    var observedFollowUpMessageCount = 0
    var passthroughCalledPath = ""

    let orchestrator = QwenBridgeOrchestrator(
        config: cfg,
        chatExecutor: { _, _, messages, allowImg, _ in
            let lastText = messages.last?.parts.compactMap(\.textValue).joined(separator: " ") ?? ""
            if lastText.contains("追问") {
                observedFollowUpMessageCount = messages.count
                return QwenLLMReply(text: "这是基于上下文的追问回答", toolCalls: [], citations: [])
            }
            if lastText.contains("写一封请假条") {
                return QwenLLMReply(text: "老板您好，明天请假一天。\n@@@\n1. 更正式\n2. 更简洁\n3. 补充交接安排", toolCalls: [], citations: [])
            }
            if messages.last?.parts.contains(where: { if case .image = $0 { return true }; return false }) == true {
                return QwenLLMReply(text: "图片里是一个纯红像素点。", toolCalls: [], citations: [])
            }
            if allowImg && lastText.contains("画一只橘猫") {
                return QwenLLMReply(
                    text: "",
                    toolCalls: [QwenToolCall(name: "generate_image", arguments: ["prompt": "orange cat", "caption": "已为你画好橘猫"])],
                    citations: []
                )
            }
            return QwenLLMReply(
                text: "首轮来自 ChatGPT 的回答",
                toolCalls: [],
                citations: [QwenURLCitation(url: "https://openai.com/news", title: "OpenAI News", index: 1)]
            )
        },
        imageExecutor: { _, _, _ in
            return samplePNG1x1
        },
        passthroughExecutor: { req in
            passthroughCalledPath = req.path
            return QwenHTTPResponse.plain("PASSTHROUGH_OK:\(req.host)\(req.path)", statusCode: 200, reason: "OK").serialize()
        }
    )

    let server = QwenBridgeTLSServer(identity: loadedIdentity, orchestrator: orchestrator)
    try server.start(port: 0, bindIPv6: false)
    defer { server.stop() }
    let port = server.boundPort
    qExpect(port > 0, "ephemeral TLS port must be bound")

    // (a) Siri Chat turn 1 (real Apple/Qwen Yabuli `input[].message` wire schema)
    let chatBody = #"{"input":[{"type":"message","message":{"role":"user","content":[{"type":"text","text":"嘿 Siri，问千问今天怎么样"}]}}]}"#
    let chatReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nUser-Agent: Siri/27.3\r\nContent-Length: \(chatBody.utf8.count)\r\n\r\n\(chatBody)"
    let chatRes = try runLiveTLSRequest(port: port, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: chatReq)
    let chatSSE = String(decoding: chatRes.body, as: UTF8.self)
    qExpect(chatRes.statusCode == 200 && (chatRes.headers["content-type"]?.contains("text/event-stream") == true), "Siri chat must return 200 SSE (got status=\(chatRes.statusCode), ct=\(chatRes.headers["content-type"] ?? "nil"))")
    qExpect(chatSSE.contains("event: session.created") && chatSSE.contains("首轮来自 ChatGPT 的回答") && chatSSE.contains("https://openai.com/news"), "Siri chat SSE payload & citation")

    // Extract session.id cleanly from `session.created` SSE data payload (key-order independent)
    let createdDataLine = chatSSE.components(separatedBy: "\n").first(where: { $0.hasPrefix("data: ") && $0.contains("\"session.created\"") })
    qExpect(createdDataLine != nil, "must emit session.created data line in SSE")
    let createdJSON = try JSONSerialization.jsonObject(with: Data(createdDataLine!.dropFirst(6).utf8)) as? [String: Any]
    let sessionID = (createdJSON?["session.created"] as? [String: Any])?["id"] as? String ?? ""
    qExpect(!sessionID.isEmpty, "must emit session.id in SSE")

    // (b) Follow-up turn 2 using Transfer-Encoding: chunked
    let followBody = #"{"input":[{"type":"message","message":{"role":"user","content":"继续追问一下"}}]}"#
    let hexLen = String(followBody.utf8.count, radix: 16)
    let chunkedReq = "POST /v1/sessions/\(sessionID)/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nTransfer-Encoding: chunked\r\n\r\n\(hexLen)\r\n\(followBody)\r\n0\r\n\r\n"
    let followRes = try runLiveTLSRequest(port: port, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: chunkedReq)
    let followSSE = String(decoding: followRes.body, as: UTF8.self)
    qExpect(followRes.statusCode == 200 && followSSE.contains("基于上下文的追问回答"), "chunked follow-up SSE must succeed")
    qExpect(observedFollowUpMessageCount == 3, "follow-up must recall 2 prior turns + 1 new user turn (got \(observedFollowUpMessageCount))")

    // (c) Writing Tools Compose
    let composeBody = #"{"input":[{"type":"message","message":{"role":"user","content":"写一封请假条"}}],"response_format":{"type":"json_schema","json_schema":{"content_property":"body"}}}"#
    let composeReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nUser-Agent: WritingTools/27.3\r\nContent-Length: \(composeBody.utf8.count)\r\n\r\n\(composeBody)"
    let composeRes = try runLiveTLSRequest(port: port, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: composeReq)
    let composeSSE = String(decoding: composeRes.body, as: UTF8.self)
    qExpect(composeRes.statusCode == 200 && composeSSE.contains("明天请假一天") && composeSSE.contains("补充交接安排"), "Writing Tools compose SSE")

    // (d) Visual Intelligence
    let visBody = #"{"input":[{"type":"message","message":{"role":"user","content":[{"type":"image_url","image_url":{"url":"data:image/png;base64,\#(samplePNG1x1.base64EncodedString())"}},{"type":"text","text":"这是什么"}]}}]}"#
    let visReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nUser-Agent: VisualIntelligence/27.3\r\nContent-Length: \(visBody.utf8.count)\r\n\r\n\(visBody)"
    let visRes = try runLiveTLSRequest(port: port, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: visReq)
    let visSSE = String(decoding: visRes.body, as: UTF8.self)
    qExpect(visRes.statusCode == 200 && visSSE.contains("qwenapp-apple-vqa-siri") && visSSE.contains("纯红像素点"), "Visual Intelligence SSE")

    // (e) Image Generation + Local Image Hosting GET
    let imgPromptBody = #"{"input":[{"type":"message","message":{"role":"user","content":"帮我画一只橘猫"}}]}"#
    let imgReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nContent-Length: \(imgPromptBody.utf8.count)\r\n\r\n\(imgPromptBody)"
    let imgRes = try runLiveTLSRequest(port: port, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: imgReq)
    let imgSSE = String(decoding: imgRes.body, as: UTF8.self)
    qExpect(imgRes.statusCode == 200 && imgSSE.contains("image_generator_image") && imgSSE.contains("已为你画好橘猫"), "Image gen SSE")
    let imgURLRegex = try NSRegularExpression(pattern: #"https://yabuli-sh-prod\.oss-cn-shanghai\.aliyuncs\.com(/yabuli/image-generation/prod/final/siri-llm/[0-9a-f]+\.png)"#)
    let nsImgSSE = imgSSE as NSString
    let imgMatch = imgURLRegex.firstMatch(in: imgSSE, range: NSRange(location: 0, length: nsImgSSE.length))
    qExpect(imgMatch != nil, "Image gen SSE must emit local OSS image URL")
    let hostedPath = nsImgSSE.substring(with: imgMatch!.range(at: 1))

    let getImgReq = "GET \(hostedPath) HTTP/1.1\r\nHost: yabuli-sh-prod.oss-cn-shanghai.aliyuncs.com\r\n\r\n"
    let getImgRes = try runLiveTLSRequest(port: port, sniHost: "yabuli-sh-prod.oss-cn-shanghai.aliyuncs.com", caCert: loadedCACert, rawHTTPRequest: getImgReq)
    qExpect(getImgRes.statusCode == 200 && getImgRes.headers["content-type"] == "image/png" && getImgRes.body == samplePNG1x1, "Local hosted image GET must return exact PNG bytes")

    // (f) Account Display Label (/gateway/oauth2/me)
    let subPayload = Data(#"{"sub":"424242"}"#.utf8).base64EncodedString().replacingOccurrences(of: "=", with: "")
    let meReq = "GET /gateway/oauth2/me HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nAuthorization: Bearer hdr.\(subPayload).sig\r\n\r\n"
    let meRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: meReq)
    let meBody = String(decoding: meRes.body, as: UTF8.self)
    qExpect(meRes.statusCode == 200 && meBody.contains("\"id\":\"424242\"") && meBody.contains("ChatGPT · gpt-5.4"), "Account endpoint JSON: \(meBody)")

    // (g) Transparent Passthrough for non-intercepted OAuth path
    let passReq = "GET /gateway/oauth/authorize?client_id=apple HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\n\r\n"
    let passRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: passReq)
    let passBody = String(decoding: passRes.body, as: UTF8.self)
    qExpect(passRes.statusCode == 200 && passthroughCalledPath == "/gateway/oauth/authorize?client_id=apple" && passBody.contains("PASSTHROUGH_OK"), "OAuth authorize must route to passthrough")

    // (h) Upstream passthrough wire serializer must never duplicate Content-Length/Host or forward hop-by-hop headers (Qwen OAuth POST 400 regression)
    let oauthFormBody = Data("grant_type=authorization_code&code=abc123&redirect_uri=apple://cb".utf8)
    let oauthPostReq = QwenHTTPRequest(
        method: "POST",
        path: "/oauth2/token",
        httpVersion: "HTTP/1.1",
        headers: [
            "host": "oauth2-open.qianwen.com:443",
            "content-type": "application/x-www-form-urlencoded",
            "content-length": "\(oauthFormBody.count)",
            "connection": "keep-alive",
            "keep-alive": "timeout=5",
            "expect": "100-continue",
            "user-agent": "Anvil/27.3",
        ],
        rawHeaders: [
            ("Host", "oauth2-open.qianwen.com:443"),
            ("Content-Type", "application/x-www-form-urlencoded"),
            ("Content-Length", "\(oauthFormBody.count)"),
            ("Connection", "keep-alive"),
            ("Keep-Alive", "timeout=5"),
            ("Expect", "100-continue"),
            ("User-Agent", "Anvil/27.3"),
        ],
        body: oauthFormBody
    )
    let oauthWireData = QwenDirectPassthrough.buildUpstreamRequest(oauthPostReq, host: "oauth2-open.qianwen.com")
    let oauthWireStr = String(decoding: oauthWireData, as: UTF8.self)
    let oauthParts = oauthWireStr.components(separatedBy: "\r\n\r\n")
    qExpect(oauthParts.count == 2 && oauthParts[1] == String(decoding: oauthFormBody, as: UTF8.self), "Passthrough POST must preserve exact OAuth form body")
    let oauthHeaderLines = oauthParts[0].components(separatedBy: "\r\n")
    qExpect(oauthHeaderLines.first == "POST /oauth2/token HTTP/1.1", "Passthrough request line mismatch")
    let clLines = oauthHeaderLines.filter { $0.lowercased().hasPrefix("content-length:") }
    qExpect(clLines.count == 1 && clLines[0] == "Content-Length: \(oauthFormBody.count)", "Passthrough POST must emit exactly one Content-Length header (got \(clLines))")
    let hostLines = oauthHeaderLines.filter { $0.lowercased().hasPrefix("host:") }
    qExpect(hostLines.count == 1 && hostLines[0] == "Host: oauth2-open.qianwen.com", "Passthrough POST must emit canonical single Host header (got \(hostLines))")
    qExpect(!oauthParts[0].lowercased().contains("expect:") && !oauthParts[0].lowercased().contains("keep-alive:"), "Passthrough must strip hop-by-hop Expect/Keep-Alive headers")
    qExpect(oauthHeaderLines.contains("Content-Type: application/x-www-form-urlencoded") && oauthHeaderLines.contains("User-Agent: Anvil/27.3") && oauthHeaderLines.contains("Connection: close"), "Passthrough must keep content headers and set Connection: close")

    let getOnlyReq = QwenHTTPRequest(
        method: "GET",
        path: "/gateway/oauth/authorize",
        httpVersion: "HTTP/1.1",
        headers: ["host": "oauth2-open.qianwen.com"],
        rawHeaders: [("Host", "oauth2-open.qianwen.com"), ("Transfer-Encoding", "chunked")],
        body: Data()
    )
    let getWireStr = String(decoding: QwenDirectPassthrough.buildUpstreamRequest(getOnlyReq, host: "oauth2-open.qianwen.com"), as: UTF8.self)
    qExpect(!getWireStr.lowercased().contains("content-length:") && !getWireStr.lowercased().contains("transfer-encoding:"), "Passthrough GET with empty body must omit Content-Length and strip Transfer-Encoding")
}

qTest("Port 443 inspector parses lsof/netstat accurately, ignores non-loopback & self, and maps friendly service names") {
    // 1. lsof -F pcn: ignores non-loopback specific IPs and own MacQwenBridgeHelper, catches wildcard Tailscale
    let lsofSample = """
    p101
    cMacQwenBridgeHel
    f4
    n127.0.0.1:443
    f5
    n[::1]:443
    p202
    cnginx
    f6
    n100.64.12.34:443
    f7
    n192.168.31.100:443
    f8
    n[fd7a:115c:a1e0::1]:443
    p815
    cio.tailsc
    f12
    n*:443
    """
    let lsofConflict = QwenBridgePortInspector.parseLsofFieldOutput(lsofSample) { pid in
        switch pid {
        case 101: return "/Library/Application Support/MacOverseas/QwenBridge/MacQwenBridgeHelper"
        case 815: return "/Library/SystemExtensions/UUID/io.tailscale.ipn.macsys.network-extension.systemextension/Contents/MacOS/io.tailscale.ipn.macsys.network-extension"
        default: return ""
        }
    }
    qExpect(lsofConflict?.pid == 815, "must skip self & non-loopback listeners and report Tailscale PID 815")
    qExpect(lsofConflict?.displayName == "Tailscale" && lsofConflict?.kind == .tailscale, "must map io.tailsc to Tailscale")
    qExpect(
        lsofConflict?.releaseCommand(fileExists: { $0 == "/usr/local/bin/tailscale" }) == "tailscale serve reset",
        "must prefer short tailscale CLI command when installed"
    )
    qExpect(
        lsofConflict?.releaseCommand(fileExists: { $0 == "/Applications/Tailscale.app/Contents/MacOS/Tailscale" }) == "/Applications/Tailscale.app/Contents/MacOS/Tailscale serve reset",
        "must fall back to Tailscale.app binary when CLI symlink absent"
    )

    // 2. lsof -F pcn: non-loopback only -> nil
    let lsofNonLoopback = """
    p303
    cnginx
    f6
    n100.64.12.34:443
    f7
    n[fd7a:115c:a1e0::1]:443
    """
    qExpect(QwenBridgePortInspector.parseLsofFieldOutput(lsofNonLoopback) { _ in "/opt/homebrew/bin/nginx" } == nil, "specific non-loopback 443 binds must not false-trigger")

    // 3. lsof -F pcn: .app bundle extraction for unknown app on [::1]:443
    let lsofCustomApp = """
    p555
    cproxy-dae
    f9
    n[::1]:443
    """
    let customConflict = QwenBridgePortInspector.parseLsofFieldOutput(lsofCustomApp) { _ in
        "/Applications/My Cool Proxy.app/Contents/MacOS/proxy-daemon"
    }
    qExpect(customConflict?.displayName == "My Cool Proxy" && customConflict?.kind == .generic && customConflict?.releaseCommand() == nil, "unknown .app process must extract app bundle name")

    // 4. netstat -anv -p tcp (macOS 14+/26+/27+ process:pid column, root-visible without sudo)
    let netstatModern = """
    Active Internet connections (including servers)
    Proto Recv-Q Send-Q  Local Address          Foreign Address        (state)          rxbytes      txbytes  rhiwat  shiwat          process:pid    state  options
    tcp4       0      0  192.168.31.100.51454   198.18.6.91.443        ESTABLISHED        11860         5313  131072  131376      Lark Helper:923    00102 00000008
    tcp4       0      0  *.4430                 *.*                    LISTEN                 0            0  131072  131072            caddy:701    00180 00000006
    tcp4       0      0  100.64.1.9.443         *.*                    LISTEN                 0            0  131072  131072            nginx:702    00180 00000006
    tcp4       0      0  127.0.0.1.443          *.*                    LISTEN                 0            0  131072  131072 MacQwenBridgeHel:703    00180 00000006
    tcp4       0      0  *.443                  *.*                    LISTEN                 0            0  131072  131072 io.tailscale.ipn:815    00180 00000006
    """
    let nsTailscale = QwenBridgePortInspector.parseNetstatOutput(netstatModern) { pid in
        pid == 703 ? "/Library/Application Support/MacOverseas/QwenBridge/MacQwenBridgeHelper" : ""
    }
    qExpect(nsTailscale?.pid == 815 && nsTailscale?.displayName == "Tailscale" && nsTailscale?.kind == .tailscale, "netstat modern format must catch Tailscale *.443 while skipping self/ESTABLISHED/4430/100.64.1.9")

    // 5. netstat -anv -p tcp with process name starting with digits and containing spaces/parens
    let netstatSpaces = """
    Proto Recv-Q Send-Q  Local Address          Foreign Address        (state)          rxbytes      txbytes  rhiwat  shiwat          process:pid    state  options
    tcp6       0      0  ::1.443                *.*                    LISTEN                 0            0  131072  131376 360 Local (Beta):4242   00100 00000106
    """
    let nsSpaces = QwenBridgePortInspector.parseNetstatOutput(netstatSpaces) { _ in "" }
    qExpect(nsSpaces?.pid == 4242 && nsSpaces?.displayName == "360 Local (Beta)", "netstat must preserve process names with leading digits, spaces, and parentheses")

    // 6. netstat -anv -p tcp (macOS 13 legacy numeric pid column)
    let netstatLegacy = """
    Proto Recv-Q Send-Q  Local Address          Foreign Address        (state)     rhiwat  shiwat    pid   epid  state
    tcp4       0      0  127.0.0.1.443          *.*                    LISTEN      131072  131072   2048      0  00100
    """
    let nsLegacy = QwenBridgePortInspector.parseNetstatOutput(netstatLegacy) { pid in
        pid == 2048 ? "/usr/sbin/httpd" : ""
    }
    qExpect(nsLegacy?.pid == 2048 && nsLegacy?.displayName == "Apache (httpd)" && nsLegacy?.kind == .generic, "netstat legacy macOS 13 format must parse pid column and resolve httpd")

    // 7. Wire encode/decode round-trip & sanitization
    let wire = lsofConflict!.encodedHelperError()
    qExpect(wire.hasPrefix(QwenBridgePortConflict.wirePrefix) && wire.contains("Tailscale") && wire.contains("815"), "encoded wire error must include metadata and readable fallback")
    let decoded = QwenBridgePortConflict.decodeHelperError(wire)
    qExpect(decoded?.kind == .tailscale && decoded?.displayName == "Tailscale" && decoded?.pid == 815, "decoded wire error must round-trip cleanly")
    let dirty = QwenBridgePortConflict(pid: 99, rawProcessName: "a|b\nc", executablePath: "", bindAddress: "*:443", displayName: "Foo|Bar\nBaz", kind: .generic)
    let dirtyDecoded = QwenBridgePortConflict.decodeHelperError(dirty.encodedHelperError())
    qExpect(dirtyDecoded?.displayName == "Foo Bar Baz" && dirtyDecoded?.pid == 99, "wire field sanitizer must strip pipes and newlines")

    // 8. QwenBridgeTrustTool SHA-1 fingerprint & Admin trust settings semantics
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qwen-trust-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }
    let mat = try QwenBridgeCertTool.generateConstrainedCertificates(in: tmpDir.path)
    let loadedCA = QwenBridgeTrustTool.loadCertificate(fromPEMPath: mat.caCertPath)
    qExpect(loadedCA != nil && QwenBridgeTrustTool.sha1Hex(of: loadedCA!) == mat.caSHA1Hex, "pure-Swift SHA-1 fingerprint must match openssl x509 -fingerprint -sha1")
    qExpect(QwenBridgeTrustTool.trustSettingsArrayGrantsRootTrust([]), "empty trust settings array grants root trust per Apple SecTrustSettings.h")
    qExpect(QwenBridgeTrustTool.trustSettingsArrayGrantsRootTrust([[kSecTrustSettingsResult as String: NSNumber(value: SecTrustSettingsResult.trustRoot.rawValue)]]), "explicit trustRoot grants root trust")
    qExpect(QwenBridgeTrustTool.trustSettingsArrayGrantsRootTrust([[:]]), "dictionary without explicit result defaults to trustRoot")
    qExpect(!QwenBridgeTrustTool.trustSettingsArrayGrantsRootTrust([[kSecTrustSettingsResult as String: NSNumber(value: SecTrustSettingsResult.deny.rawValue)]]), "explicit deny must NOT grant root trust")
}

// MARK: - 7. Real-Time Streaming SSE, LiveTextFilter, Tool-Call Deferral & OAuth 302 HTTP->HTTPS Upgrade

qTest("7. Real-time streaming SSE, LiveTextFilter <think> stripping, tool-call deferral & OAuth 302 HTTPS rewrite") {
    // (a) LiveTextFilter strips chunk-split <think>...</think>, preserves trailing spaces, and holds JSON wrapper
    var filter = QwenBridgeLLMClient.LiveTextFilter()
    qExpect(filter.push("  <thi") == "", "partial <think> prefix must buffer")
    qExpect(filter.push("nk>secret reasoning</thi") == "", "inside <think> must be suppressed")
    qExpect(filter.push("nk>\nHello ") == "Hello ", "after </think>, normal text must flush preserving trailing space")
    qExpect(filter.push("world!") == "world!", "subsequent passthrough chunks must emit immediately")

    var jsonFilter = QwenBridgeLLMClient.LiveTextFilter()
    qExpect(jsonFilter.push("{\"content\":\"wrapped\"}") == "", "JSON-wrapped reply must hold during streaming for clean unwrapping")

    // (b) buildChatRequest(..., stream: true) sets streaming params across all 4 wire formats
    var sCfg = QwenBridgeConfig.defaultConfig
    sCfg.apiKey = "sk-stream"
    let sMsgs = [QwenMessage(role: "user", parts: [.text("hi")])]
    for fmt in QwenBridgeAPIFormat.allCases {
        sCfg.apiFormat = fmt
        switch fmt {
        case .openaiResponses, .openaiChat:
            sCfg.provider = .openai; sCfg.baseURL = "https://api.openai.com/v1"; sCfg.model = "gpt-5.4"
        case .anthropic:
            sCfg.provider = .claude; sCfg.baseURL = "https://api.anthropic.com/v1"; sCfg.model = "claude-sonnet-4-6"
        case .gemini:
            sCfg.provider = .gemini; sCfg.baseURL = "https://generativelanguage.googleapis.com/v1beta"; sCfg.model = "gemini-3.5-flash-lite"
        }
        let req = try QwenBridgeLLMClient.buildChatRequest(config: sCfg, systemPrompt: "sys", messages: sMsgs, includeImageTool: false, includeWebSearch: false, stream: true)
        qExpect((req.value(forHTTPHeaderField: "Accept") ?? "").contains("text/event-stream"), "stream request must accept text/event-stream for \(fmt.rawValue)")
        if fmt == .gemini {
            qExpect(req.url?.absoluteString.contains(":streamGenerateContent?alt=sse") == true, "Gemini stream URL must use streamGenerateContent?alt=sse")
        } else {
            let bodyJSON = (try? JSONSerialization.jsonObject(with: req.httpBody ?? Data()) as? [String: Any]) ?? [:]
            qExpect((bodyJSON["stream"] as? Bool) == true, "\(fmt.rawValue) stream request body must set stream=true")
        }
    }

    // (c) OAuth 302 Location: http://oauth2-open.qianwen.com/... is upgraded to https:// (Safari port-80 guard)
    let raw302 = Data("HTTP/1.1 302 Found\r\nContent-Length: 4\r\nlocation: http://oauth2-open.qianwen.com/gateway/oauth/login?a=1\r\n\r\nBODY".utf8)
    let rewritten = QwenDirectPassthrough.rewriteRedirectLocationToHTTPS(raw302, host: "oauth2-open.qianwen.com")
    let rewrittenStr = String(decoding: rewritten, as: UTF8.self)
    qExpect(rewrittenStr.contains("location: https://oauth2-open.qianwen.com/gateway/oauth/login?a=1"), "302 Location to same host over http:// must upgrade to https://")
    qExpect(rewrittenStr.hasSuffix("\r\n\r\nBODY"), "302 rewrite must preserve exact response body bytes")

    let otherHost302 = Data("HTTP/1.1 302 Found\r\nLocation: http://example.com/login\r\n\r\n".utf8)
    qExpect(QwenDirectPassthrough.rewriteRedirectLocationToHTTPS(otherHost302, host: "oauth2-open.qianwen.com") == otherHost302, "302 to unrelated host must remain untouched")

    let ok200 = Data("HTTP/1.1 200 OK\r\nLocation: http://oauth2-open.qianwen.com/x\r\n\r\n".utf8)
    qExpect(QwenDirectPassthrough.rewriteRedirectLocationToHTTPS(ok200, host: "oauth2-open.qianwen.com") == ok200, "non-3xx responses must remain untouched")

    // (d) Live loopback TLS streaming server emits incremental text deltas AND defers cleanly for generate_image tool call
    var liveCfg = QwenBridgeConfig.defaultConfig
    liveCfg.provider = .openai
    liveCfg.model = "gpt-5.4"
    liveCfg.apiKey = "sk-live-stream"
    liveCfg.imageMode = .followChat
    liveCfg.imageModel = "gpt-image-1"

    let streamOrchestrator = QwenBridgeOrchestrator(
        config: liveCfg,
        streamingChatExecutor: { _, _, messages, allowImg, _, onDelta in
            let lastText = messages.last?.parts.compactMap(\.textValue).joined(separator: " ") ?? ""
            if allowImg && lastText.contains("先聊无副标出图") {
                onDelta("马上为你画一张。")
                return QwenLLMReply(
                    text: "马上为你画一张。",
                    toolCalls: [QwenToolCall(name: "generate_image", arguments: ["prompt": "mountain sunrise"])],
                    citations: []
                )
            }
            if allowImg && lastText.contains("先聊画图失败") {
                onDelta("好的，开始画图。")
                return QwenLLMReply(
                    text: "好的，开始画图。",
                    toolCalls: [QwenToolCall(name: "generate_image", arguments: ["prompt": "FAIL_IMAGE"])],
                    citations: []
                )
            }
            if allowImg && lastText.contains("先聊再出图") {
                onDelta("好的，")
                onDelta("这就为你出图。")
                return QwenLLMReply(
                    text: "好的，这就为你出图。",
                    toolCalls: [QwenToolCall(name: "generate_image", arguments: ["prompt": "blue sky", "caption": "已画好蓝天"])],
                    citations: []
                )
            }
            if allowImg && lastText.contains("画图") {
                return QwenLLMReply(
                    text: "",
                    toolCalls: [QwenToolCall(name: "generate_image", arguments: ["prompt": "blue sky", "caption": "已画好蓝天"])],
                    citations: []
                )
            }
            onDelta("你好")
            onDelta("，流式")
            onDelta("世界！")
            return QwenLLMReply(
                text: "你好，流式世界！",
                toolCalls: [],
                citations: [QwenURLCitation(url: "https://example.com", title: "Example", index: 0)]
            )
        },
        imageExecutor: { _, prompt, _ in
            if prompt == "FAIL_IMAGE" {
                throw QwenUpstreamError(statusCode: 503, message: "绘图配额不足")
            }
            return samplePNG1x1
        }
    )
    let streamServer = QwenBridgeTLSServer(identity: loadedIdentity, orchestrator: streamOrchestrator)
    try streamServer.start(port: 0, bindIPv6: false)
    defer { streamServer.stop() }

    let sBody = #"{"input":[{"type":"message","message":{"role":"user","content":"测试流式输出"}}]}"#
    let sReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nContent-Length: \(sBody.utf8.count)\r\n\r\n\(sBody)"
    let sRes = try runLiveTLSRequest(port: streamServer.boundPort, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: sReq)
    let sSSE = String(decoding: sRes.body, as: UTF8.self)
    qExpect(sRes.statusCode == 200 && sSSE.contains("event: session.created") && sSSE.contains("你好") && sSSE.contains("，流式") && sSSE.contains("世界！") && sSSE.contains("https://example.com"), "live streaming SSE must emit all incremental deltas & citations")

    let dBody = #"{"input":[{"type":"message","message":{"role":"user","content":"帮我画图"}}]}"#
    let dReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nContent-Length: \(dBody.utf8.count)\r\n\r\n\(dBody)"
    let dRes = try runLiveTLSRequest(port: streamServer.boundPort, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: dReq)
    let dSSE = String(decoding: dRes.body, as: UTF8.self)
    qExpect(dRes.statusCode == 200 && dSSE.contains("image_generator_image") && dSSE.contains("已画好蓝天"), "streaming orchestrator must still handle generate_image tool calls cleanly when 0 text deltas flushed")

    // (e) Preamble text streamed before generate_image must not drop the tool call: text item + appended image items in one response
    let pBody = #"{"input":[{"type":"message","message":{"role":"user","content":"先聊再出图：蓝天"}}]}"#
    let pReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nContent-Length: \(pBody.utf8.count)\r\n\r\n\(pBody)"
    let pRes = try runLiveTLSRequest(port: streamServer.boundPort, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: pReq)
    let pSSE = String(decoding: pRes.body, as: UTF8.self)
    qExpect(pRes.statusCode == 200 && pSSE.contains("这就为你出图") && pSSE.contains("image_generator_call") && pSSE.contains("image_generator_image") && pSSE.contains("已画好蓝天"), "preamble text before generate_image must keep both streamed text and appended image items (got \(pSSE.prefix(200)))")
    let pURLRegex = try NSRegularExpression(pattern: #"https://yabuli-sh-prod\.oss-cn-shanghai\.aliyuncs\.com(/yabuli/image-generation/prod/final/siri-llm/[0-9a-f]+\.png)"#)
    let nsPSSE = pSSE as NSString
    let pMatch = pURLRegex.firstMatch(in: pSSE, range: NSRange(location: 0, length: nsPSSE.length))
    qExpect(pMatch != nil, "appended image items must expose the hosted image URL")
    if let pMatch {
        let pHostedPath = nsPSSE.substring(with: pMatch.range(at: 1))
        let pGetReq = "GET \(pHostedPath) HTTP/1.1\r\nHost: yabuli-sh-prod.oss-cn-shanghai.aliyuncs.com\r\n\r\n"
        let pGetRes = try runLiveTLSRequest(port: streamServer.boundPort, sniHost: "yabuli-sh-prod.oss-cn-shanghai.aliyuncs.com", caCert: loadedCACert, rawHTTPRequest: pGetReq)
        qExpect(pGetRes.statusCode == 200 && pGetRes.body == samplePNG1x1, "appended image must be hosted and retrievable")
    }
    var doneOutputCount = -1
    if let doneLine = pSSE.components(separatedBy: "\n").first(where: { $0.hasPrefix("data: ") && $0.contains("\"session.response.done\"") }),
       let payload = try? JSONSerialization.jsonObject(with: Data(doneLine.dropFirst(6).utf8)) as? [String: Any],
       let done = payload["session.response.done"] as? [String: Any],
       let choices = done["choices"] as? [[String: Any]],
       let output = choices.first?["output"] as? [[String: Any]] {
        doneOutputCount = output.count
        qExpect(output.count == 3 && (output[1]["type"] as? String) == "image_generator_call" && (output[2]["type"] as? String) == "message", "completed response must keep the streamed text item and append image call/message items")
    }
    qExpect(doneOutputCount == 3, "session.response.done must include all 3 items (got \(doneOutputCount))")

    // (f) Preamble streamed before generate_image WITHOUT explicit caption must NOT duplicate preamble in item 2
    let p2Body = #"{"input":[{"type":"message","message":{"role":"user","content":"先聊无副标出图：日出"}}]}"#
    let p2Req = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nContent-Length: \(p2Body.utf8.count)\r\n\r\n\(p2Body)"
    let p2Res = try runLiveTLSRequest(port: streamServer.boundPort, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: p2Req)
    let p2SSE = String(decoding: p2Res.body, as: UTF8.self)
    qExpect(p2Res.statusCode == 200 && p2SSE.contains("马上为你画一张。") && p2SSE.contains("image_generator_image"), "omitted caption after preamble must still emit preamble and image")
    var p2Item2Content: String?
    if let doneLine = p2SSE.components(separatedBy: "\n").first(where: { $0.hasPrefix("data: ") && $0.contains("\"session.response.done\"") }),
       let payload = try? JSONSerialization.jsonObject(with: Data(doneLine.dropFirst(6).utf8)) as? [String: Any],
       let done = payload["session.response.done"] as? [String: Any],
       let choices = done["choices"] as? [[String: Any]],
       let output = choices.first?["output"] as? [[String: Any]],
       output.count == 3,
       let msg2 = output[2]["message"] as? [String: Any],
       let contents = msg2["content"] as? [[String: Any]],
       contents.count >= 2,
       let textObj = contents[1]["text"] as? [String: Any],
       let jsonStr = textObj["value"] as? String,
       let inner = try? JSONSerialization.jsonObject(with: Data(jsonStr.utf8)) as? [String: Any] {
        p2Item2Content = inner["content"] as? String
    }
    qExpect(p2Item2Content == "", "item 2 content must stay empty when generate_image omits caption to avoid duplicating streamed preamble (got \(String(describing: p2Item2Content)))")

    // (g) Image generation error after streamed preamble must append error cleanly and close 1-item response
    let pErrBody = #"{"input":[{"type":"message","message":{"role":"user","content":"先聊画图失败"}}]}"#
    let pErrReq = "POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nContent-Length: \(pErrBody.utf8.count)\r\n\r\n\(pErrBody)"
    let pErrRes = try runLiveTLSRequest(port: streamServer.boundPort, sniHost: "prod-yabuli.qianwen.com", caCert: loadedCACert, rawHTTPRequest: pErrReq)
    let pErrSSE = String(decoding: pErrRes.body, as: UTF8.self)
    qExpect(pErrRes.statusCode == 200 && pErrSSE.contains("好的，开始画图。") && pErrSSE.contains("画图失败：绘图配额不足") && pErrSSE.contains("session.response.done"), "image error after streamed preamble must append error and close SSE cleanly")
}

// MARK: - 8. Cloudflare RFC 7807 / HTML Error Formatting & Transient 502/503/504 Auto-Retry

qTest("8. RFC 7807 Cloudflare 502 / HTML error extraction & live loopback transient 502 auto-retry (streaming & batch)") {
    // (a) Cloudflare RFC 7807 502 JSON must strip docs URL and format concisely
    let cf502JSON = #"{"type":"https://developers.cloudflare.com/support/troubleshooting/http-status-codes/cloudflare-5xx-errors/error-502/","title":"Error 502: Bad gateway","status":502,"detail":"The origin web server reported a bad gateway error."}"#
    let cf502Msg = QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: 502, body: cf502JSON)
    qExpect(cf502Msg.contains("HTTP 502") && cf502Msg.contains("中转站或源站暂时不可用"), "CF 502 must include actionable gateway hint: \(cf502Msg)")
    qExpect(cf502Msg.contains("The origin web server reported a bad gateway error."), "CF 502 must preserve RFC 7807 detail: \(cf502Msg)")
    qExpect(!cf502Msg.contains("https://") && !cf502Msg.contains("cloudflare.com") && !cf502Msg.contains("{\"type\""), "CF 502 must never leak raw JSON or docs URL: \(cf502Msg)")

    // (b) RFC 7807 without detail & with meaningful non-status title, plus FastAPI detail[] & relay msg
    let cfTitleOnly = QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: 502, body: #"{"type":"https://cf.test/502","title":"Error 502: Bad gateway","status":502}"#)
    qExpect(cfTitleOnly == "上游返回 HTTP 502（中转站或源站暂时不可用，请稍后重试）", "Generic title-only 502 should collapse cleanly without duplication: \(cfTitleOnly)")

    let customProblem = QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: 402, body: #"{"title":"Quota Exceeded","detail":"Monthly budget reached."}"#)
    qExpect(customProblem == "上游返回 HTTP 402：Quota Exceeded — Monthly budget reached.", "Custom RFC 7807 title+detail mismatch: \(customProblem)")

    let fastAPIArr = QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: 422, body: #"{"detail":[{"loc":["body","model"],"msg":"field required"}]}"#)
    qExpect(fastAPIArr == "上游返回 HTTP 422：field required", "FastAPI detail[] extraction mismatch: \(fastAPIArr)")

    let relayMsg = QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: 500, body: #"{"msg":"渠道暂时不可用"}"#)
    qExpect(relayMsg == "上游返回 HTTP 500：渠道暂时不可用", "Relay msg extraction mismatch: \(relayMsg)")

    // (c) HTML 502 / 403 error pages must never dump raw HTML tags into Siri
    let nginx502HTML = "<!DOCTYPE html><html><head><title>502 Bad Gateway</title></head><body><center><h1>502 Bad Gateway</h1></center></body></html>"
    let nginx502Msg = QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: 502, body: nginx502HTML)
    qExpect(nginx502Msg == "上游返回 HTTP 502（中转站或源站暂时不可用，请稍后重试）", "Nginx HTML 502 must collapse cleanly: \(nginx502Msg)")

    let cf403HTML = "<!DOCTYPE html><html><head><title>Access denied &amp; blocked</title></head><body>Blocked</body></html>"
    let cf403Msg = QwenBridgeLLMClient.formatHTTPError(prefix: "上游返回", statusCode: 403, body: cf403HTML)
    qExpect(cf403Msg == "上游返回 HTTP 403：Access denied & blocked", "HTML 403 title + entity decode mismatch: \(cf403Msg)")

    // (d) Locale-independent transient transport error classification
    qExpect(QwenBridgeLLMClient.isTransientTransportError(URLError(.networkConnectionLost)), "NSURLErrorNetworkConnectionLost must be retryable")
    qExpect(QwenBridgeLLMClient.isTransientTransportError(NSError(domain: NSPOSIXErrorDomain, code: Int(POSIXErrorCode.ECONNRESET.rawValue))), "POSIX ECONNRESET must be retryable")
    qExpect(!QwenBridgeLLMClient.isTransientTransportError(URLError(.badURL)), "URLError.badURL must NOT be retryable")

    // (e) Live loopback plain HTTP server verifying automatic 1-time 502 retry for BOTH streaming & batch paths
    final class LoopbackMockHTTPServer {
        private let listener: NWListener
        private let queue = DispatchQueue(label: "MacOverseas.MockUpstream.\(UUID().uuidString)")
        private let lock = NSLock()
        private var responses: [Data]
        private(set) var hitCount = 0
        private(set) var port: UInt16 = 0

        init(responses: [Data]) throws {
            self.responses = responses
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            params.requiredLocalEndpoint = NWEndpoint.hostPort(host: NWEndpoint.Host("127.0.0.1"), port: .any)
            let createdListener = try NWListener(using: params)
            self.listener = createdListener

            let readySem = DispatchSemaphore(value: 0)
            var resolvedPort: UInt16 = 0
            var startErr: Error?
            var signaled = false
            let stateLock = NSLock()
            createdListener.stateUpdateHandler = { state in
                stateLock.lock()
                let already = signaled
                switch state {
                case .ready:
                    resolvedPort = createdListener.port?.rawValue ?? 0
                    signaled = true
                    stateLock.unlock()
                    if !already { readySem.signal() }
                case .failed(let err):
                    startErr = err
                    signaled = true
                    stateLock.unlock()
                    if !already { readySem.signal() }
                default:
                    stateLock.unlock()
                }
            }
            createdListener.newConnectionHandler = { [weak self] conn in
                self?.serve(conn)
            }
            createdListener.start(queue: queue)
            if readySem.wait(timeout: .now() + 5) == .timedOut {
                createdListener.cancel()
                throw QwenBridgeCertError.commandFailed("Mock HTTP listener timed out")
            }
            if let startErr {
                createdListener.cancel()
                throw startErr
            }
            self.port = resolvedPort
        }

        private func serve(_ conn: NWConnection) {
            conn.start(queue: queue)
            var buf = Data()
            func readLoop() {
                conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, err in
                    guard let self else { conn.cancel(); return }
                    if let data, !data.isEmpty { buf.append(data) }
                    switch QwenHTTPParser.tryParse(buf) {
                    case .complete:
                        self.lock.lock()
                        self.hitCount += 1
                        let reply = self.responses.isEmpty
                            ? QwenHTTPResponse.plain("No mock response left", statusCode: 500, reason: "Internal Server Error").serialize()
                            : self.responses.removeFirst()
                        self.lock.unlock()
                        conn.send(content: reply, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in
                            conn.cancel()
                        })
                    case .invalid:
                        conn.cancel()
                    case .incomplete:
                        if isComplete || err != nil { conn.cancel() } else { readLoop() }
                    }
                }
            }
            readLoop()
        }

        func stop() { listener.cancel() }
    }

    let mock502 = QwenHTTPResponse(
        statusCode: 502,
        reason: "Bad Gateway",
        headers: [("Content-Type", "application/problem+json")],
        body: Data(cf502JSON.utf8)
    ).serialize()
    let mockSSE200 = QwenHTTPResponse.sse("data: {\"choices\":[{\"delta\":{\"content\":\"重试成功\"}}]}\n\ndata: [DONE]\n\n").serialize()
    let mockJSON200 = QwenHTTPResponse.json(["choices": [["message": ["content": "OK"]]]]).serialize()
    let mock401 = QwenHTTPResponse(
        statusCode: 401,
        reason: "Unauthorized",
        headers: [("Content-Type", "application/json")],
        body: Data(#"{"code":"API_KEY_REQUIRED","message":"API key is required"}"#.utf8)
    ).serialize()

    // (e1) callChatStreaming recovers transparently from transient 502 -> 200 SSE
    let sRecover = try LoopbackMockHTTPServer(responses: [mock502, mockSSE200])
    defer { sRecover.stop() }
    var mockCfg = QwenBridgeConfig.defaultConfig
    mockCfg.provider = .custom
    mockCfg.apiFormat = .openaiChat
    mockCfg.baseURL = "http://127.0.0.1:\(sRecover.port)/v1"
    mockCfg.model = "gpt-6.1-terra"
    mockCfg.apiKey = "sk-mock"
    mockCfg.timeoutSeconds = 15
    var deltas: [String] = []
    let recoveredReply = try QwenBridgeLLMClient.callChatStreaming(
        config: mockCfg,
        systemPrompt: "sys",
        messages: [QwenMessage(role: "user", parts: [.text("hi")])],
        allowImageTool: false,
        allowWebSearch: false,
        retryDelay: 0.05
    ) { deltas.append($0) }
    qExpect(sRecover.hitCount == 2 && recoveredReply.text == "重试成功" && deltas == ["重试成功"], "callChatStreaming must retry transient 502 once and stream recovered answer (hits=\(sRecover.hitCount), text=\(recoveredReply.text))")

    // (e2) callChatStreaming fails cleanly after 1 retry on persistent 502 (no raw JSON / no CF docs URL)
    let sPersist = try LoopbackMockHTTPServer(responses: [mock502, mock502])
    defer { sPersist.stop() }
    mockCfg.baseURL = "http://127.0.0.1:\(sPersist.port)/v1"
    var persistErrText = ""
    do {
        _ = try QwenBridgeLLMClient.callChatStreaming(
            config: mockCfg,
            systemPrompt: "sys",
            messages: [QwenMessage(role: "user", parts: [.text("hi")])],
            allowImageTool: false,
            allowWebSearch: false,
            retryDelay: 0.05
        ) { _ in }
    } catch {
        persistErrText = error.localizedDescription
    }
    qExpect(sPersist.hitCount == 2, "Persistent 502 must try exactly twice (hits=\(sPersist.hitCount))")
    qExpect(persistErrText.contains("HTTP 502") && persistErrText.contains("中转站或源站暂时不可用") && !persistErrText.contains("https://"), "Persistent 502 error must be clean and URL-free: \(persistErrText)")

    // (e3) callChat (batch executeWithRetry) also retries 502 once and recovers
    let sBatch = try LoopbackMockHTTPServer(responses: [mock502, mockJSON200])
    defer { sBatch.stop() }
    mockCfg.baseURL = "http://127.0.0.1:\(sBatch.port)/v1"
    let batchReply = try QwenBridgeLLMClient.callChat(
        config: mockCfg,
        systemPrompt: "sys",
        messages: [QwenMessage(role: "user", parts: [.text("hi")])],
        allowImageTool: false,
        allowWebSearch: false,
        retryDelay: 0.05
    )
    qExpect(sBatch.hitCount == 2 && batchReply.text == "OK", "callChat batch executeWithRetry must retry 502 once and succeed (hits=\(sBatch.hitCount), text=\(batchReply.text))")

    // (e4) Non-retryable 401 fails immediately without pointless retry
    let s401 = try LoopbackMockHTTPServer(responses: [mock401, mockSSE200])
    defer { s401.stop() }
    mockCfg.baseURL = "http://127.0.0.1:\(s401.port)/v1"
    var authErrText = ""
    do {
        _ = try QwenBridgeLLMClient.callChatStreaming(
            config: mockCfg,
            systemPrompt: "sys",
            messages: [QwenMessage(role: "user", parts: [.text("hi")])],
            allowImageTool: false,
            allowWebSearch: false,
            retryDelay: 0.05
        ) { _ in }
    } catch {
        authErrText = error.localizedDescription
    }
    qExpect(s401.hitCount == 1 && authErrText == "上游返回 HTTP 401：API key is required", "401 must NOT retry and must preserve message (hits=\(s401.hitCount), err=\(authErrText))")
}

// MARK: - 9. Dual-Mode Qwen OAuth (No-Phone Instant Local Sign-In + Official +86 Passthrough)

qTest("9. Dual-mode Qwen OAuth supports instant no-phone local sign-in, security checks, and official +86 passthrough") {
    var passthroughCount = 0
    var lastPassthroughCookie: String?
    var lastPassthroughPath: String?

    var oauthCfg = QwenBridgeConfig.defaultConfig
    oauthCfg.provider = .claude
    oauthCfg.model = "claude-sonnet-4-6<xss>"
    oauthCfg.apiKey = "sk-test"
    oauthCfg.enableAccountLabel = false // Verify local token /me still stays local even when label override is off!

    let orch = QwenBridgeOrchestrator(
        config: oauthCfg,
        passthroughExecutor: { req in
            passthroughCount += 1
            lastPassthroughCookie = req.headers["cookie"]
            lastPassthroughPath = req.path
            return QwenHTTPResponse.plain("UPSTREAM_ALIBABA_OK", statusCode: 200, reason: "OK").serialize()
        }
    )

    let server = QwenBridgeTLSServer(identity: loadedIdentity, orchestrator: orch)
    try server.start(port: 0, bindIPv6: false)
    defer { server.stop() }
    let port = server.boundPort
    qExpect(port > 0, "ephemeral TLS port must be bound")

    let encodedRedirect = QwenLocalOAuth.encodeQueryValue(QwenBridgeConstants.oauthAllowedRedirectURI)
    let authPath = "/gateway/oauth2/authorize?client_id=yabuli-xf32fdm9485&response_type=code&redirect_uri=\(encodedRedirect)&scope=profile%20openid&state=st_abc_123&code_challenge=chal&code_challenge_method=S256"

    // (a) Authorize serves bilingual/English chooser HTML with strict CSP and escaped model label
    let authReqEN = "GET \(authPath) HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nAccept-Language: en-US,en;q=0.9\r\n\r\n"
    let authResEN = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: authReqEN)
    let authBodyEN = String(decoding: authResEN.body, as: UTF8.self)
    qExpect(authResEN.statusCode == 200, "Chooser must return 200")
    qExpect((authResEN.headers["content-type"] ?? "").contains("text/html"), "Chooser must be HTML")
    qExpect((authResEN.headers["content-security-policy"] ?? "").contains("default-src 'none'"), "Chooser must set strict CSP")
    qExpect(authBodyEN.contains("Instant Local Sign-In"), "EN chooser must show local sign-in CTA")
    qExpect(authBodyEN.contains(QwenBridgeConstants.oauthLocalCompletePath), "Chooser must link to local complete path")
    qExpect(authBodyEN.contains(QwenBridgeConstants.oauthUpstreamStartPath), "Chooser must link to official upstream start path")
    qExpect(authBodyEN.contains("claude-sonnet-4-6&lt;xss&gt;") && !authBodyEN.contains("<xss>"), "Model label must be HTML-escaped")
    qExpect(passthroughCount == 0, "Chooser must NOT hit Alibaba upstream")

    // (a2) Chinese Accept-Language renders Chinese copy
    let authReqZH = "GET \(authPath) HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nAccept-Language: zh-Hans-CN,zh;q=0.9\r\n\r\n"
    let authResZH = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: authReqZH)
    qExpect(String(decoding: authResZH.body, as: UTF8.self).contains("免手机号 · 一键本地快捷授权"), "ZH chooser must show Chinese local sign-in CTA")

    // (b) Open-redirect guard: untrusted redirect_uri on local-complete must return 400
    let badCompleteReq = "GET /gateway/oauth2/macoverseas-local-complete?redirect_uri=https%3A%2F%2Fevil.example%2Fcb&state=s1 HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\n\r\n"
    let badCompleteRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: badCompleteReq)
    qExpect(badCompleteRes.statusCode == 400, "Untrusted redirect_uri must be rejected with 400")

    // (c) Instant local complete redirects cleanly to apple-chatgpt://authorize/callback?code=...&state=...
    let completeReq = "GET /gateway/oauth2/macoverseas-local-complete?redirect_uri=\(encodedRedirect)&state=st_abc_123 HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\n\r\n"
    let completeRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: completeReq)
    let loc = completeRes.headers["location"] ?? ""
    qExpect(completeRes.statusCode == 302 && loc.hasPrefix("apple-chatgpt://authorize/callback?code=mo_local_code_"), "Local complete must 302 to Apple callback with local code: \(loc)")
    qExpect(loc.contains("&state=st_abc_123"), "Callback must preserve state: \(loc)")
    let cbQuery = QwenLocalOAuth.parseQueryString(loc.split(separator: "?", maxSplits: 1).last.map(String.init) ?? "")
    let issuedCode = cbQuery["code"] ?? ""
    qExpect(issuedCode.hasPrefix(QwenBridgeConstants.oauthLocalCodePrefix), "Issued code prefix mismatch")

    // (d) Token exchange with issued local code returns Anvil-compatible AuthorizationTokensResponse JSON
    let tokenBodyStr = "grant_type=authorization_code&code=\(issuedCode)&redirect_uri=\(encodedRedirect)&client_id=yabuli-xf32fdm9485&code_verifier=abc"
    let tokenReq = "POST /gateway/oauth2/token HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: \(tokenBodyStr.utf8.count)\r\n\r\n\(tokenBodyStr)"
    let tokenRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: tokenReq)
    qExpect(tokenRes.statusCode == 200, "Local token exchange must return 200")
    let tokenJSON = (try JSONSerialization.jsonObject(with: tokenRes.body) as? [String: Any]) ?? [:]
    let accessToken = tokenJSON["access_token"] as? String ?? ""
    let refreshToken = tokenJSON["refresh_token"] as? String ?? ""
    let idToken = tokenJSON["id_token"] as? String ?? ""
    qExpect(QwenLocalOAuth.isLocalToken(accessToken) && QwenLocalOAuth.isLocalToken(refreshToken) && !idToken.isEmpty, "Token response must contain local JWT access_token, local refresh_token, and id_token")
    qExpect((tokenJSON["token_type"] as? String) == "Bearer" && (tokenJSON["expires_in"] as? Int ?? 0) > 86400, "Token metadata must match Anvil Codable fields")

    // (e) Replaying the same local authorization code fails with 400 (single-use, never hits Alibaba)
    let replayRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: tokenReq)
    qExpect(replayRes.statusCode == 400 && passthroughCount == 0, "Replayed local code must fail with 400 locally without passthrough")

    // (f) Local refresh_token succeeds statelessly (even across Helper restarts)
    let refreshBodyStr = "grant_type=refresh_token&refresh_token=\(refreshToken)&client_id=yabuli-xf32fdm9485"
    let refreshReq = "POST /gateway/oauth2/token HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: \(refreshBodyStr.utf8.count)\r\n\r\n\(refreshBodyStr)"
    let refreshRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: refreshReq)
    let refreshJSON = (try JSONSerialization.jsonObject(with: refreshRes.body) as? [String: Any]) ?? [:]
    qExpect(refreshRes.statusCode == 200 && QwenLocalOAuth.isLocalToken(refreshJSON["access_token"] as? String), "Local refresh must succeed statelessly")

    // (g) /gateway/oauth2/me with local token stays local even when enableAccountLabel == false
    let meLocalReq = "GET /gateway/oauth2/me HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nAuthorization: Bearer \(accessToken)\r\n\r\n"
    let meLocalRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: meLocalReq)
    let meLocalBody = String(decoding: meLocalRes.body, as: UTF8.self)
    qExpect(meLocalRes.statusCode == 200 && meLocalBody.contains("\"id\":\"macoverseas-local\"") && passthroughCount == 0, "Local /me must return macoverseas-local without hitting Alibaba: \(meLocalBody)")

    // (h) /gateway/oauth2/revoke with local token succeeds cleanly locally
    let revokeBodyStr = "token=\(refreshToken)&token_type_hint=refresh_token"
    let revokeReq = "POST /gateway/oauth2/revoke HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: \(revokeBodyStr.utf8.count)\r\n\r\n\(revokeBodyStr)"
    let revokeRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: revokeReq)
    let revokeJSON = (try JSONSerialization.jsonObject(with: revokeRes.body) as? [String: Any]) ?? [:]
    qExpect(revokeRes.statusCode == 200 && (revokeJSON["message"] as? String) == "ok" && (revokeJSON["token_type_hint"] as? String) == "refresh_token" && passthroughCount == 0, "Local revoke must succeed locally")

    // (i) Official Qwen (+86 phone) switch sets HttpOnly cookie and strips it on passthrough
    let upStartReq = "GET /gateway/oauth2/macoverseas-upstream-start?client_id=yabuli-xf32fdm9485&state=st2 HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\n\r\n"
    let upStartRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: upStartReq)
    qExpect(upStartRes.statusCode == 302 && upStartRes.headers["location"] == "/gateway/oauth2/authorize?client_id=yabuli-xf32fdm9485&state=st2", "Upstream start must redirect back to /gateway/oauth2/authorize")
    qExpect((upStartRes.headers["set-cookie"] ?? "").contains("mo_oauth_mode=upstream") && (upStartRes.headers["set-cookie"] ?? "").contains("HttpOnly"), "Upstream start must set HttpOnly mo_oauth_mode cookie")

    let upAuthReq = "GET \(authPath) HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nCookie: sid=real123; mo_oauth_mode=upstream\r\n\r\n"
    let upAuthRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: upAuthReq)
    qExpect(upAuthRes.statusCode == 200 && String(decoding: upAuthRes.body, as: UTF8.self) == "UPSTREAM_ALIBABA_OK", "Authorize with upstream cookie must pass through to Alibaba")
    qExpect(passthroughCount == 1 && lastPassthroughCookie == "sid=real123" && lastPassthroughPath == authPath, "Internal cookie must be stripped before forwarding to Alibaba (cookie=\(lastPassthroughCookie ?? "nil"))")

    // (j) Real Alibaba token exchange & revoke pass through untouched
    let realTokenBody = "grant_type=authorization_code&code=real_alibaba_code_999&redirect_uri=\(encodedRedirect)"
    let realTokenReq = "POST /gateway/oauth2/token HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: \(realTokenBody.utf8.count)\r\n\r\n\(realTokenBody)"
    let realTokenRes = try runLiveTLSRequest(port: port, sniHost: "oauth2-open.qianwen.com", caCert: loadedCACert, rawHTTPRequest: realTokenReq)
    qExpect(realTokenRes.statusCode == 200 && String(decoding: realTokenRes.body, as: UTF8.self) == "UPSTREAM_ALIBABA_OK" && passthroughCount == 2, "Real Qwen OAuth code must pass through to Alibaba")
}

// MARK: - 10. Production Hardening P0 & P1 Regressions (Hosts, Key Isolation, CSRF, SSRF, Local OAuth, DNS, LLM)

qTest("10. Production hardening: lossless hosts, cross-vendor key isolation, CSRF guard, local-OAuth zero-leak, SSRF, DNS & LLM compat") {
    // (a) P0-1: Non-UTF-8 hosts file (GBK comment) is preserved byte-for-byte without wiping localhost; CRLF & orphan BEGIN are safe
    let hostsDir = FileManager.default.temporaryDirectory.appendingPathComponent("qwen-hosts-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: hostsDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: hostsDir) }
    let gbkHostsPath = hostsDir.appendingPathComponent("hosts").path
    var rawGBKBytes = Data("127.0.0.1 localhost\n# ".utf8)
    rawGBKBytes.append(contentsOf: [0xB2, 0xE2, 0xCA, 0xD4]) // GBK "测试" (invalid UTF-8)
    rawGBKBytes.append(Data("\n::1 localhost\n".utf8))
    try rawGBKBytes.write(to: URL(fileURLWithPath: gbkHostsPath))
    let (decodedHosts, enc) = try QwenBridgeHostsBlock.readHostsFileLossless(at: gbkHostsPath)
    qExpect(enc == .isoLatin1 && decodedHosts.contains("127.0.0.1 localhost"), "Non-UTF-8 hosts must fall back losslessly to ISO-Latin-1 instead of returning empty")
    let appliedHosts = QwenBridgeHostsBlock.applyBlock(to: decodedHosts)
    let appliedBytes = QwenBridgeHostsBlock.encodeHostsContent(appliedHosts, encoding: enc)
    try appliedBytes.write(to: URL(fileURLWithPath: gbkHostsPath))
    let (reRead, enc2) = try QwenBridgeHostsBlock.readHostsFileLossless(at: gbkHostsPath)
    qExpect(QwenBridgeHostsBlock.containsBlock(in: reRead), "Applied hosts block must be detected in non-UTF-8 hosts")
    let restoredHosts = QwenBridgeHostsBlock.removeBlock(from: reRead)
    let restoredBytes = QwenBridgeHostsBlock.encodeHostsContent(restoredHosts, encoding: enc2)
    qExpect(restoredBytes == rawGBKBytes, "Non-UTF-8 hosts bytes must round-trip losslessly after apply + remove")

    let crlfHosts = "127.0.0.1 localhost\r\n\(QwenBridgeConstants.hostsBeginMarker)\r\n127.0.0.1 prod-yabuli.qianwen.com\r\n\(QwenBridgeConstants.hostsEndMarker)\r\n10.0.0.2 nas.local\r\n"
    qExpect(QwenBridgeHostsBlock.containsBlock(in: crlfHosts), "CRLF hosts block must be detected")
    let crlfRemoved = QwenBridgeHostsBlock.removeBlock(from: crlfHosts)
    qExpect(!crlfRemoved.contains("prod-yabuli") && crlfRemoved.contains("10.0.0.2 nas.local"), "CRLF removeBlock must cleanly remove markers and preserve trailing entries")

    let orphanHosts = "127.0.0.1 localhost\n\(QwenBridgeConstants.hostsBeginMarker)\n10.0.0.9 must-keep.local\n"
    let orphanCleaned = QwenBridgeHostsBlock.removeBlock(from: orphanHosts)
    qExpect(orphanCleaned.contains("10.0.0.9 must-keep.local"), "Orphan BEGIN without matching END must NOT delete trailing user hosts entries")

    // (b) P0-2: Cross-vendor image key isolation & mergedPreservingSecrets provider/URL guard
    var claudeCfg = QwenBridgeConfig.defaultConfig
    claudeCfg.provider = .claude
    claudeCfg.apiFormat = .anthropic
    claudeCfg.baseURL = QwenBridgeProviderID.claude.defaultBaseURL
    claudeCfg.apiKey = "sk-ant-secret"
    claudeCfg.enableImage = true
    claudeCfg.imageMode = .openai
    claudeCfg.imageAPIKey = ""
    qExpect(claudeCfg.resolvedImageTarget() == nil, "Cross-vendor OpenAI image target with empty imageAPIKey must NEVER reuse Anthropic chat key")
    claudeCfg.imageAPIKey = "sk-openai-separate"
    let validCross = claudeCfg.resolvedImageTarget()
    qExpect(validCross?.apiKey == "sk-openai-separate" && validCross?.isOpenAI == true, "Cross-vendor image target must use its own separate imageAPIKey")

    var prevOpenAI = QwenBridgeConfig.defaultConfig
    prevOpenAI.provider = .openai
    prevOpenAI.baseURL = QwenBridgeProviderID.openai.defaultBaseURL
    prevOpenAI.apiKey = "sk-openai-old"
    var switchedAnthropic = QwenBridgeConfig.defaultConfig
    switchedAnthropic.provider = .claude
    switchedAnthropic.baseURL = QwenBridgeProviderID.claude.defaultBaseURL
    switchedAnthropic.apiKey = ""
    switchedAnthropic.keepExistingAPIKey = true
    let mergedSwitched = switchedAnthropic.mergedPreservingSecrets(previous: prevOpenAI)
    qExpect(mergedSwitched.apiKey.isEmpty, "mergedPreservingSecrets must NEVER copy OpenAI key when switching to Anthropic")

    var prevRelayA = QwenBridgeConfig.defaultConfig
    prevRelayA.provider = .custom
    prevRelayA.baseURL = "https://relay-a.example/v1"
    prevRelayA.apiKey = "sk-relay-a"
    var nextRelayB = prevRelayA
    nextRelayB.baseURL = "https://relay-b.example/v1"
    nextRelayB.apiKey = ""
    nextRelayB.keepExistingAPIKey = true
    qExpect(nextRelayB.mergedPreservingSecrets(previous: prevRelayA).apiKey.isEmpty, "mergedPreservingSecrets must NEVER copy Relay A key to Relay B")

    // (c) P0-3 & P1-1: Browser no-cors CSRF guard + Local OAuth disabled-feature zero-Alibaba-leak
    var upstreamCalls = 0
    var passthroughCalls = 0
    var guardCfg = QwenBridgeConfig.defaultConfig
    guardCfg.provider = .openai
    guardCfg.apiKey = "sk-paid"
    guardCfg.enableChat = false
    guardCfg.enableCompose = false
    guardCfg.enableVision = false
    let guardOrch = QwenBridgeOrchestrator(
        config: guardCfg,
        chatExecutor: { _, _, _, _, _ in
            upstreamCalls += 1
            return QwenLLMReply(text: "PAID_OK", toolCalls: [], citations: [])
        },
        passthroughExecutor: { _ in
            passthroughCalls += 1
            return QwenHTTPResponse.plain("ALIBABA_HIT", statusCode: 200, reason: "OK").serialize()
        }
    )
    let siriPayload = Data(#"{"input":[{"type":"message","message":{"role":"user","content":[{"type":"text","text":"hello"}]}}]}"#.utf8)
    let csrfOriginReq = QwenHTTPRequest(
        method: "POST", path: "/v1/sessions/responses", httpVersion: "HTTP/1.1",
        headers: ["host": QwenBridgeConstants.siriHost, "content-type": "application/json", "origin": "https://evil.example"],
        rawHeaders: [], body: siriPayload
    )
    qExpect(String(decoding: guardOrch.handle(csrfOriginReq), as: UTF8.self).hasPrefix("HTTP/1.1 403"), "Requests with Origin header must be blocked with 403")

    let noCorsTextReq = QwenHTTPRequest(
        method: "POST", path: "/v1/sessions/responses", httpVersion: "HTTP/1.1",
        headers: ["host": QwenBridgeConstants.siriHost, "content-type": "text/plain"],
        rawHeaders: [], body: siriPayload
    )
    qExpect(String(decoding: guardOrch.handle(noCorsTextReq), as: UTF8.self).hasPrefix("HTTP/1.1 403"), "no-cors text/plain POST to /v1/sessions/responses must be blocked with 403")

    let csrfTokenReq = QwenHTTPRequest(
        method: "POST", path: "/gateway/oauth2/token", httpVersion: "HTTP/1.1",
        headers: ["host": QwenBridgeConstants.oauthHost, "sec-fetch-site": "cross-site"],
        rawHeaders: [], body: Data("grant_type=refresh_token&refresh_token=mo_local_rt_1234567890abcdef".utf8)
    )
    qExpect(String(decoding: guardOrch.handle(csrfTokenReq), as: UTF8.self).hasPrefix("HTTP/1.1 403"), "Cross-site token POST must be blocked with 403")

    // Local OAuth token with disabled chat/compose/vision must NEVER hit passthroughExecutor (Alibaba)
    let localTok = (QwenLocalOAuth.makeTokenResponse(label: "Test")["access_token"] as? String) ?? ""
    let disabledChatReq = QwenHTTPRequest(
        method: "POST", path: "/v1/sessions/responses", httpVersion: "HTTP/1.1",
        headers: ["host": QwenBridgeConstants.siriHost, "content-type": "application/json", "authorization": "Bearer \(localTok)", "user-agent": "Siri/27.3"],
        rawHeaders: [], body: siriPayload
    )
    let disabledChatResp = String(decoding: guardOrch.handle(disabledChatReq), as: UTF8.self)
    qExpect(disabledChatResp.contains("text/event-stream") && disabledChatResp.contains("未向阿里千问转发任何数据"), "Disabled feature under local OAuth must return local SSE notice")
    qExpect(upstreamCalls == 0 && passthroughCalls == 0, "Neither paid LLM nor Alibaba passthrough may fire on CSRF or disabled local-OAuth requests")

    // (d) P1-3: Image download SSRF URL validator
    for badURL in [
        "http://example.com/img.png",
        "file:///etc/passwd",
        "https://127.0.0.1/img.png",
        "https://localhost/img.png",
        "https://169.254.169.254/latest/meta-data",
        "https://10.0.0.5/img.png",
        "https://192.168.1.1/img.png",
        "https://[::1]/img.png",
        "https://prod-yabuli.qianwen.com/v1/sessions/responses",
    ] {
        var blocked = false
        do { try QwenBridgeLLMClient.validateExternalImageURL(URL(string: badURL)!) } catch { blocked = true }
        qExpect(blocked, "SSRF validator must reject \(badURL)")
    }
    try QwenBridgeLLMClient.validateExternalImageURL(URL(string: "https://oaidalleapiprodscus.blob.core.windows.net/test.png")!)

    // (e) P1-2: ImageStore TTL expiry, HTTP parser strict Content-Length & multi-Cookie merge, parseDataURL empty mime
    let ttlStore = QwenImageStore(ttlSeconds: 60)
    let tinyPNG = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D])
    let storedImg = ttlStore.store(data: tinyPNG, now: 1000)
    qExpect(storedImg != nil && ttlStore.lookup(id: storedImg!.id, now: 1030) != nil, "Stored image must exist before TTL")
    qExpect(ttlStore.lookup(id: storedImg!.id, now: 1065) == nil, "Stored image must expire after TTL")

    let badCLBuf = Data("POST /v1/sessions/responses HTTP/1.1\r\nHost: prod-yabuli.qianwen.com\r\nContent-Length: notanumber\r\n\r\n".utf8)
    if case .invalid = QwenHTTPParser.tryParse(badCLBuf) {} else {
        qExpect(false, "Non-numeric Content-Length must fail with .invalid")
    }
    let multiCookieBuf = Data("GET /gateway/oauth2/authorize HTTP/1.1\r\nHost: oauth2-open.qianwen.com\r\nCookie: a=1\r\nCookie: mo_oauth_mode=upstream\r\n\r\n".utf8)
    if case .complete(let parsedMC) = QwenHTTPParser.tryParse(multiCookieBuf) {
        qExpect(QwenLocalOAuth.hasUpstreamCookie(parsedMC.headers["cookie"]) && (parsedMC.headers["cookie"]?.contains("a=1") == true), "Multiple Cookie headers must be merged with '; '")
    } else {
        qExpect(false, "Multi-cookie request must parse cleanly")
    }
    let emptyMime = QwenProtocol.parseDataURL("data:;base64,AAAA")
    qExpect(emptyMime?.mime == "image/jpeg" && emptyMime?.base64 == "AAAA", "parseDataURL with empty mime must default to image/jpeg")

    // (f) P1-5: RFC 1035 DNS parser handles hybrid label + 0xC0 compression pointer (Alibaba CDN CNAME chain) & validates txid/QR/RCODE
    let txid: UInt16 = 0x1234
    var dnsPkt: [UInt8] = [
        0x12, 0x34, // txid
        0x81, 0x80, // QR=1, RD=1, RA=1, RCODE=0
        0x00, 0x01, // QDCOUNT=1
        0x00, 0x02, // ANCOUNT=2 (1 CNAME + 1 A with hybrid label+pointer)
        0x00, 0x00, 0x00, 0x00,
    ]
    // Question: oauth2.qianwen.com (offset 12)
    dnsPkt += [6] + Array("oauth2".utf8) + [7] + Array("qianwen".utf8) + [3] + Array("com".utf8) + [0]
    dnsPkt += [0x00, 0x01, 0x00, 0x01]
    // Answer 1 (CNAME): pointer 0xC0 0x0C, TYPE=5, CLASS=1, TTL=60, RDLEN=2, RDATA=0xC0 0x0C
    dnsPkt += [0xC0, 0x0C, 0x00, 0x05, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3C, 0x00, 0x02, 0xC0, 0x0C]
    // Answer 2 (A): hybrid name "cdn" + pointer 0xC0 0x13 ("qianwen.com"), TYPE=1, CLASS=1, TTL=60, RDLEN=4, IP=47.96.12.34
    dnsPkt += [3] + Array("cdn".utf8) + [0xC0, 0x13, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3C, 0x00, 0x04, 47, 96, 12, 34]
    qExpect(QwenDirectPassthrough.parseDNSARecord(from: dnsPkt, length: dnsPkt.count, expectedTxID: txid) == "47.96.12.34", "RFC 1035 parser must decode A record after hybrid label+0xC0 pointer")
    qExpect(QwenDirectPassthrough.parseDNSARecord(from: dnsPkt, length: dnsPkt.count, expectedTxID: 0x9999) == nil, "DNS parser must reject mismatched txid")

    // (g) P1-6: LLM compatibility (LiveTextFilter <thinking>/<thought>, DeepSeek reasoner, OpenAI max_completion_tokens, Gemini web search priority, Anthropic coalescing, session history dedup)
    var thinkFilter = QwenBridgeLLMClient.LiveTextFilter()
    qExpect(thinkFilter.push("<think") == "" && thinkFilter.push("ing>secret plan</thin") == "" && thinkFilter.push("king> Real answer") == "Real answer", "LiveTextFilter must strip split <thinking> tags")
    var thoughtFilter = QwenBridgeLLMClient.LiveTextFilter()
    qExpect(thoughtFilter.push("<thought>hidden</thought>\nVisible") == "Visible", "LiveTextFilter must strip <thought> tags")

    var dsReasoner = QwenBridgeConfig.defaultConfig
    dsReasoner.provider = .deepseek
    dsReasoner.apiFormat = .openaiChat
    dsReasoner.baseURL = QwenBridgeProviderID.deepseek.defaultBaseURL
    dsReasoner.model = "deepseek-reasoner"
    dsReasoner.apiKey = "sk-ds"
    let dsReq = try QwenBridgeLLMClient.buildChatRequest(config: dsReasoner, systemPrompt: "sys", messages: [QwenMessage(role: "user", parts: [.text("hi")])], includeImageTool: false, includeWebSearch: false)
    let dsBody = (try JSONSerialization.jsonObject(with: dsReq.httpBody!) as? [String: Any]) ?? [:]
    qExpect(dsBody["thinking"] == nil, "deepseek-reasoner must NOT inject thinking:disabled")

    var o3Chat = QwenBridgeConfig.defaultConfig
    o3Chat.provider = .openai
    o3Chat.apiFormat = .openaiChat
    o3Chat.baseURL = QwenBridgeProviderID.openai.defaultBaseURL
    o3Chat.model = "o3-mini"
    o3Chat.apiKey = "sk-o3"
    let o3Req = try QwenBridgeLLMClient.buildChatRequest(config: o3Chat, systemPrompt: "sys", messages: [QwenMessage(role: "user", parts: [.text("hi")])], includeImageTool: false, includeWebSearch: false, maxTokens: 512)
    let o3Body = (try JSONSerialization.jsonObject(with: o3Req.httpBody!) as? [String: Any]) ?? [:]
    qExpect((o3Body["max_completion_tokens"] as? Int) == 512 && o3Body["max_tokens"] == nil, "o3/gpt-5 openaiChat must use max_completion_tokens")

    var gemCfg = QwenBridgeConfig.defaultConfig
    gemCfg.provider = .gemini
    gemCfg.apiFormat = .gemini
    gemCfg.baseURL = QwenBridgeProviderID.gemini.defaultBaseURL
    gemCfg.model = "gemini-3-flash-preview"
    gemCfg.apiKey = "AIza-test"
    let gemWebReq = try QwenBridgeLLMClient.buildChatRequest(config: gemCfg, systemPrompt: "sys", messages: [QwenMessage(role: "user", parts: [.text("今天东京天气")])], includeImageTool: true, includeWebSearch: true)
    let gemWebStr = String(decoding: gemWebReq.httpBody!, as: UTF8.self)
    qExpect(gemWebStr.contains("google_search"), "Gemini with web search + image enabled must preserve google_search for normal queries")
    let gemDrawReq = try QwenBridgeLLMClient.buildChatRequest(config: gemCfg, systemPrompt: "sys", messages: [QwenMessage(role: "user", parts: [.text("帮我画一只猫")])], includeImageTool: true, includeWebSearch: true)
    let gemDrawStr = String(decoding: gemDrawReq.httpBody!, as: UTF8.self)
    qExpect(gemDrawStr.contains("generate_image"), "Gemini with explicit drawing intent must emit generate_image tool")

    let rawMsgs = [
        QwenMessage(role: "user", parts: [.text("a")]),
        QwenMessage(role: "user", parts: [.text("b")]),
        QwenMessage(role: "assistant", parts: [.imageRef(id: "x", mime: "image/png")]),
        QwenMessage(role: "user", parts: [.text("c")]),
    ]
    let normMsgs = QwenBridgeLLMClient.normalizedMessagesForProvider(rawMsgs)
    qExpect(normMsgs.count == 1 && normMsgs[0].role == "user" && normMsgs[0].parts.count == 3, "Empty imageRef turns must be stripped and adjacent same-role turns coalesced")

    let prior = [QwenMessage(role: "user", parts: [.text("q1")]), QwenMessage(role: "assistant", parts: [.text("a1")])]
    let fullTurn = prior + [QwenMessage(role: "user", parts: [.text("q2")])]
    qExpect(QwenBridgeOrchestrator.mergeSessionMessages(prior: prior, incoming: fullTurn).count == 3, "mergeSessionMessages must deduplicate overlapping multi-turn history")

    // (h) Cert validity check: CA > 1800d and leaf valid >= 30d
    let certDir = hostsDir.appendingPathComponent("certs").path
    let mat = try QwenBridgeCertTool.generateConstrainedCertificates(in: certDir)
    qExpect(QwenBridgeCertTool.isCertificateValid(atPEMPath: mat.caCertPath, minRemainingDays: 1800), "CA certificate must be valid for > 1800 days (strictly longer than 820d leaf)")
    qExpect(QwenBridgeCertTool.isPKCS12LeafValid(atP12Path: mat.leafP12Path, passphrase: mat.p12Passphrase, minRemainingDays: 800), "Leaf certificate inside PKCS#12 must be valid for >= 800 days")
}

        print("ALL \(qwenPassed) QWENBRIDGE UNIT & LIVE LOOPBACK TLS TESTS PASSED.")
    }
}
