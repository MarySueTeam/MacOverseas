// QwenBridgeProtocol.swift
// Local Qwen (Snowflake / Yabuli) wire protocol, certificate constraints, hosts management,
// session memory, and local image hosting for MacOverseas (macOS 27.3+ zero-SIP model bridge).
//
// Qwen SSE event framing and protocol field compatibility informed by SirilLM/siri-llm (MIT License,
// Copyright (c) 2026 baby / Yu9191). Independently implemented in native Swift for MacOverseas.

import Foundation
import ImageIO
import Security

// MARK: - Constants & Strict Host Allowlist

enum QwenBridgeConstants {
    static let siriHost = "prod-yabuli.qianwen.com"
    static let oauthHost = "oauth2-open.qianwen.com"
    static let imageHost = "yabuli-sh-prod.oss-cn-shanghai.aliyuncs.com"
    static let allowedHosts: [String] = [siriHost, oauthHost, imageHost]

    static let imagePathPrefix = "/yabuli/image-generation/prod/final/siri-llm/"
    static let accountPath = "/gateway/oauth2/me"
    static let oauthAuthorizePath = "/gateway/oauth2/authorize"
    static let oauthTokenPath = "/gateway/oauth2/token"
    static let oauthRevokePath = "/gateway/oauth2/revoke"
    static let oauthLocalCompletePath = "/gateway/oauth2/macoverseas-local-complete"
    static let oauthUpstreamStartPath = "/gateway/oauth2/macoverseas-upstream-start"
    static let oauthAllowedRedirectURI = "apple-chatgpt://authorize/callback"
    static let oauthUpstreamCookieName = "mo_oauth_mode"
    static let oauthUpstreamCookieValue = "upstream"
    static let oauthLocalAccountID = "macoverseas-local"
    static let oauthLocalCodePrefix = "mo_local_code_"
    static let oauthLocalRefreshPrefix = "mo_local_rt_"

    static let siriModelID = "qwenapp-apple-tqa"
    static let siriVisionModelID = "qwenapp-apple-vqa-siri"
    static let siriImageModelID = "zaodian"

    static let baseDirectory = "/Library/Application Support/MacOverseas/QwenBridge"
    static let helperInstallPath = "/Library/Application Support/MacOverseas/QwenBridge/MacQwenBridgeHelper"
    static let certsDirectory = "/Library/Application Support/MacOverseas/QwenBridge/certs"
    static let caCertPath = "/Library/Application Support/MacOverseas/QwenBridge/certs/ca.crt"
    static let caSHA1Path = "/Library/Application Support/MacOverseas/QwenBridge/certs/ca.sha1"
    /// Public-only copies (0644, root-owned, zero private key) readable by the GUI app for
    /// interactive Aqua `SecTrustSettingsSetTrustSettings` and zero-sudo trust status checks.
    static let publicCACertPath = "/Library/Application Support/MacOverseas/QwenBridge/ca-public.crt"
    static let publicCASHA1Path = "/Library/Application Support/MacOverseas/QwenBridge/ca-public.sha1"
    static let leafP12Path = "/Library/Application Support/MacOverseas/QwenBridge/certs/leaf.p12"
    static let p12PassPath = "/Library/Application Support/MacOverseas/QwenBridge/certs/p12.pass"
    static let configPath = "/Library/Application Support/MacOverseas/QwenBridge/config.json"
    static let statusPath = "/Library/Application Support/MacOverseas/QwenBridge/status.json"
    static let logPath = "/var/log/macoverseas-qwenbridge.log"
    static let daemonLabel = "com.chuupiaye.macoverseas.qwenbridge"
    static let daemonPlistPath = "/Library/LaunchDaemons/com.chuupiaye.macoverseas.qwenbridge.plist"

    static let hostsBeginMarker = "# MacOverseas-QwenBridge-BEGIN"
    static let hostsEndMarker = "# MacOverseas-QwenBridge-END"
}

// MARK: - Provider & Configuration Schema

enum QwenBridgeProviderID: String, Codable, CaseIterable, Equatable {
    case openai
    case claude
    case gemini
    case grok
    case deepseek
    case custom

    var displayName: String {
        switch self {
        case .openai: return "OpenAI (ChatGPT)"
        case .claude: return "Anthropic (Claude)"
        case .gemini: return "Google (Gemini)"
        case .grok: return "xAI (Grok)"
        case .deepseek: return "DeepSeek"
        case .custom: return "自定义 / 中转站"
        }
    }

    var presetChatModels: [String] {
        switch self {
        case .openai: return ["gpt-5.4", "gpt-5.4-mini", "gpt-5", "gpt-4.1"]
        case .claude: return ["claude-sonnet-4-6", "claude-opus-4-6", "claude-haiku-4-5"]
        case .gemini: return ["gemini-3.5-flash-lite", "gemini-3.5-pro", "gemini-2.5-flash", "gemini-2.5-pro"]
        case .grok: return ["grok-4.7", "grok-4", "grok-3"]
        case .deepseek: return ["deepseek-chat", "deepseek-reasoner"]
        case .custom: return []
        }
    }

    var presetImageModels: [String] {
        switch self {
        case .openai: return ["gpt-image-1", "gpt-image-1-mini"]
        case .gemini: return ["gemini-3.1-flash-image", "gemini-2.5-flash-image"]
        case .grok: return ["grok-imagine-image-2.0"]
        case .claude, .deepseek, .custom: return []
        }
    }

    var shortLabel: String {
        switch self {
        case .openai: return "ChatGPT"
        case .claude: return "Claude"
        case .gemini: return "Gemini"
        case .grok: return "Grok"
        case .deepseek: return "DeepSeek"
        case .custom: return "Custom"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openai: return "https://api.openai.com/v1"
        case .claude: return "https://api.anthropic.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        case .grok: return "https://api.x.ai/v1"
        case .deepseek: return "https://api.deepseek.com/v1"
        case .custom: return ""
        }
    }

    var defaultModel: String {
        switch self {
        case .openai: return "gpt-5.4"
        case .claude: return "claude-sonnet-4-6"
        case .gemini: return "gemini-3.5-flash-lite"
        case .grok: return "grok-4.7"
        case .deepseek: return "deepseek-chat"
        case .custom: return ""
        }
    }

    var defaultAPIFormat: QwenBridgeAPIFormat {
        switch self {
        case .openai, .grok: return .openaiResponses
        case .claude: return .anthropic
        case .gemini: return .gemini
        case .deepseek, .custom: return .openaiChat
        }
    }

    var defaultImageModel: String {
        switch self {
        case .openai: return "gpt-image-1"
        case .gemini: return "gemini-3.1-flash-image"
        case .grok: return "grok-imagine-image-2.0"
        case .claude, .deepseek, .custom: return ""
        }
    }

    var continueSiteURL: String {
        switch self {
        case .openai: return "https://chatgpt.com"
        case .claude: return "https://claude.ai"
        case .gemini: return "https://gemini.google.com"
        case .grok: return "https://grok.com"
        case .deepseek: return "https://chat.deepseek.com"
        case .custom: return "https://m.qianwen.com/"
        }
    }
}

enum QwenBridgeAPIFormat: String, Codable, CaseIterable, Equatable {
    case openaiChat = "openai_chat"
    case openaiResponses = "openai_responses"
    case anthropic = "anthropic"
    case gemini = "gemini"
}

enum QwenBridgeImageMode: String, Codable, CaseIterable, Equatable {
    case followChat = "follow_chat"
    case openai = "openai"
    case gemini = "gemini"
    case grok = "grok"
    case custom = "custom"
    case disabled = "disabled"
}

struct QwenBridgeConfig: Codable, Equatable {
    var provider: QwenBridgeProviderID
    var apiFormat: QwenBridgeAPIFormat
    var baseURL: String
    var model: String
    var apiKey: String
    var keepExistingAPIKey: Bool

    var imageMode: QwenBridgeImageMode
    var imageBaseURL: String
    var imageModel: String
    var imageAPIKey: String
    var keepExistingImageAPIKey: Bool

    var enableChat: Bool
    var enableCompose: Bool
    var enableVision: Bool
    var enableImage: Bool
    var enableWebSearch: Bool
    var enableAccountLabel: Bool
    var timeoutSeconds: Int
    var systemPrompt: String

    static let defaultConfig = QwenBridgeConfig(
        provider: .openai,
        apiFormat: .openaiResponses,
        baseURL: QwenBridgeProviderID.openai.defaultBaseURL,
        model: QwenBridgeProviderID.openai.defaultModel,
        apiKey: "",
        keepExistingAPIKey: false,
        imageMode: .followChat,
        imageBaseURL: "",
        imageModel: QwenBridgeProviderID.openai.defaultImageModel,
        imageAPIKey: "",
        keepExistingImageAPIKey: false,
        enableChat: true,
        enableCompose: true,
        enableVision: true,
        enableImage: true,
        enableWebSearch: false,
        enableAccountLabel: true,
        timeoutSeconds: 60,
        systemPrompt: ""
    )

    func normalizedBaseURL(_ raw: String? = nil) -> String {
        let source = (raw ?? baseURL).trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate = source.isEmpty ? provider.defaultBaseURL : source
        var trimmed = candidate
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        guard trimmed.lowercased().hasPrefix("https://") || trimmed.lowercased().hasPrefix("http://") else {
            return ""
        }
        // If user entered only scheme + host (e.g. https://api.example.com), append /v1 for non-Gemini formats.
        if apiFormat != .gemini, let url = URL(string: trimmed), url.path.isEmpty || url.path == "/" {
            return trimmed + "/v1"
        }
        return trimmed
    }

    var effectiveModel: String {
        let m = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return m.isEmpty ? provider.defaultModel : m
    }

    var effectiveTimeout: TimeInterval {
        TimeInterval(max(10, min(110, timeoutSeconds)))
    }

    func resolvedImageTarget() -> (baseURL: String, model: String, apiKey: String, isGemini: Bool, isXAI: Bool, isOpenAI: Bool)? {
        guard enableImage, imageMode != .disabled else { return nil }
        let targetProvider: QwenBridgeProviderID
        switch imageMode {
        case .followChat: targetProvider = provider
        case .openai: targetProvider = .openai
        case .gemini: targetProvider = .gemini
        case .grok: targetProvider = .grok
        case .custom: targetProvider = .custom
        case .disabled: return nil
        }

        let chatCleanURL = normalizedBaseURL()
        let chatHost = URL(string: chatCleanURL)?.host?.lowercased() ?? ""
        let rawURL: String
        let rawKey: String
        let rawModel = imageModel.trimmingCharacters(in: .whitespacesAndNewlines)
        let explicitImageKey = imageAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if imageMode == .followChat {
            rawURL = chatCleanURL
            rawKey = explicitImageKey.isEmpty ? apiKey : explicitImageKey
        } else {
            let trimmedCustom = imageBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            rawURL = trimmedCustom.isEmpty ? targetProvider.defaultBaseURL : trimmedCustom
            let targetHost = URL(string: rawURL)?.host?.lowercased() ?? ""
            let sameProviderAndHost = (targetProvider == provider)
                && !targetHost.isEmpty
                && targetHost == chatHost
            if !explicitImageKey.isEmpty {
                rawKey = explicitImageKey
            } else if sameProviderAndHost {
                rawKey = apiKey
            } else {
                // Never leak the chat provider's API key to a different image vendor or host.
                return nil
            }
        }

        let finalModel = rawModel.isEmpty ? targetProvider.defaultImageModel : rawModel
        var cleanURL = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleanURL.hasSuffix("/") { cleanURL.removeLast() }
        guard !cleanURL.isEmpty, !finalModel.isEmpty else { return nil }
        let host = URL(string: cleanURL)?.host?.lowercased() ?? ""
        let isGemini = host == "generativelanguage.googleapis.com" || targetProvider == .gemini
        let isXAI = host == "api.x.ai" || targetProvider == .grok
        let isOpenAI = host == "api.openai.com" || targetProvider == .openai
        if !isGemini, let u = URL(string: cleanURL), u.path.isEmpty || u.path == "/" {
            cleanURL += "/v1"
        }
        return (cleanURL, finalModel, rawKey.trimmingCharacters(in: .whitespacesAndNewlines), isGemini, isXAI, isOpenAI)
    }

    func mergedPreservingSecrets(previous: QwenBridgeConfig?) -> QwenBridgeConfig {
        var next = self
        if next.keepExistingAPIKey && next.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let prev = previous,
           prev.provider == next.provider,
           prev.normalizedBaseURL().lowercased() == next.normalizedBaseURL().lowercased() {
            next.apiKey = prev.apiKey
        }
        if next.keepExistingImageAPIKey && next.imageAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let prev = previous,
           prev.imageMode == next.imageMode,
           prev.imageBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                == next.imageBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            next.imageAPIKey = prev.imageAPIKey
        }
        next.keepExistingAPIKey = false
        next.keepExistingImageAPIKey = false
        return next
    }

    func toPublicSummary(running: Bool, pid: Int32?, hostsActive: Bool, certTrusted: Bool, hasAPIKey: Bool? = nil, updatedAt: TimeInterval = Date().timeIntervalSince1970) -> QwenBridgePublicStatus {
        QwenBridgePublicStatus(
            installed: true,
            running: running,
            pid: pid,
            hostsActive: hostsActive,
            certTrusted: certTrusted,
            provider: provider.rawValue,
            apiFormat: apiFormat.rawValue,
            baseURL: baseURL,
            model: effectiveModel,
            hasAPIKey: hasAPIKey ?? !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            imageMode: imageMode.rawValue,
            imageBaseURL: imageBaseURL,
            imageModel: imageModel,
            hasImageAPIKey: !imageAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            enableChat: enableChat,
            enableCompose: enableCompose,
            enableVision: enableVision,
            enableImage: enableImage,
            enableWebSearch: enableWebSearch,
            enableAccountLabel: enableAccountLabel,
            timeoutSeconds: timeoutSeconds,
            systemPrompt: systemPrompt,
            updatedAt: updatedAt
        )
    }
}

/// Non-secret status file written to `/Library/Application Support/MacOverseas/QwenBridge/status.json` (`0644`).
/// Never contains API keys or sensitive credentials.
struct QwenBridgePublicStatus: Codable, Equatable {
    var installed: Bool
    var running: Bool
    var pid: Int32?
    var hostsActive: Bool
    var certTrusted: Bool
    var provider: String
    var apiFormat: String
    var baseURL: String
    var model: String
    var hasAPIKey: Bool
    var imageMode: String
    var imageBaseURL: String
    var imageModel: String
    var hasImageAPIKey: Bool
    var enableChat: Bool
    var enableCompose: Bool
    var enableVision: Bool
    var enableImage: Bool
    var enableWebSearch: Bool
    var enableAccountLabel: Bool
    var timeoutSeconds: Int
    var systemPrompt: String
    var updatedAt: TimeInterval

    var isHealthy: Bool {
        installed && running && hostsActive && certTrusted
    }

    static let notInstalled = QwenBridgePublicStatus(
        installed: false,
        running: false,
        pid: nil,
        hostsActive: false,
        certTrusted: false,
        provider: QwenBridgeProviderID.openai.rawValue,
        apiFormat: QwenBridgeAPIFormat.openaiResponses.rawValue,
        baseURL: QwenBridgeProviderID.openai.defaultBaseURL,
        model: QwenBridgeProviderID.openai.defaultModel,
        hasAPIKey: false,
        imageMode: QwenBridgeImageMode.followChat.rawValue,
        imageBaseURL: "",
        imageModel: QwenBridgeProviderID.openai.defaultImageModel,
        hasImageAPIKey: false,
        enableChat: true,
        enableCompose: true,
        enableVision: true,
        enableImage: true,
        enableWebSearch: false,
        enableAccountLabel: true,
        timeoutSeconds: 60,
        systemPrompt: "",
        updatedAt: 0
    )
}

// MARK: - /etc/hosts Marker Block Management (Pure & Idempotent)

enum QwenBridgeHostsBlock {
    static func renderBlock() -> String {
        var lines = [QwenBridgeConstants.hostsBeginMarker]
        for host in QwenBridgeConstants.allowedHosts {
            lines.append("127.0.0.1 \(host)")
            lines.append("::1 \(host)")
        }
        lines.append(QwenBridgeConstants.hostsEndMarker)
        return lines.joined(separator: "\n")
    }

    static func containsBlock(in content: String) -> Bool {
        let lines = content.components(separatedBy: "\n")
        var sawBegin = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed == QwenBridgeConstants.hostsBeginMarker {
                sawBegin = true
            } else if sawBegin && trimmed == QwenBridgeConstants.hostsEndMarker {
                return true
            }
        }
        return false
    }

    /// Reads `/private/etc/hosts` (or a test path) without losing non-UTF-8 bytes (e.g., GBK/Shift-JIS comments).
    /// Returns `("", .utf8)` only when the file does not exist; throws if an existing file cannot be read.
    static func readHostsFileLossless(at path: String = "/private/etc/hosts") throws -> (content: String, encoding: String.Encoding) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: path) else {
            return ("", .utf8)
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        if let utf8 = String(data: data, encoding: .utf8) {
            return (utf8, .utf8)
        }
        if let latin1 = String(data: data, encoding: .isoLatin1) {
            return (latin1, .isoLatin1)
        }
        throw QwenBridgeCertError.commandFailed("无法安全解码 hosts 文件：\(path)")
    }

    static func encodeHostsContent(_ content: String, encoding: String.Encoding) -> Data {
        if encoding == .isoLatin1, let d = content.data(using: .isoLatin1) {
            return d
        }
        return Data(content.utf8)
    }

    static func removeBlock(from content: String) -> String {
        let lines = content.components(separatedBy: "\n")
        var rangesToRemove: [ClosedRange<Int>] = []
        var i = 0
        while i < lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed == QwenBridgeConstants.hostsBeginMarker {
                var endIdx: Int?
                var j = i + 1
                while j < lines.count {
                    let t = lines[j].trimmingCharacters(in: .whitespacesAndNewlines)
                    if t == QwenBridgeConstants.hostsEndMarker {
                        endIdx = j
                        break
                    }
                    if t == QwenBridgeConstants.hostsBeginMarker {
                        break
                    }
                    j += 1
                }
                if let end = endIdx {
                    rangesToRemove.append(i...end)
                    i = end + 1
                    continue
                }
            }
            i += 1
        }

        var out: [String] = []
        for (idx, line) in lines.enumerated() {
            if rangesToRemove.contains(where: { $0.contains(idx) }) {
                continue
            }
            out.append(line)
        }
        while out.last?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true && out.count > 1 {
            out.removeLast()
        }
        if out.count == 1 && out[0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return ""
        }
        return out.joined(separator: "\n") + (out.isEmpty ? "" : "\n")
    }

    static func applyBlock(to content: String) -> String {
        let cleaned = removeBlock(from: content)
        let prefix = cleaned.isEmpty ? "" : (cleaned.hasSuffix("\n") ? cleaned : cleaned + "\n")
        return prefix + renderBlock() + "\n"
    }
}

// MARK: - Cryptographically Name-Constrained Per-Machine CA & Leaf Certificate Generator

struct QwenBridgeCertMaterial {
    let caCertPath: String
    let caSHA1Hex: String
    let leafP12Path: String
    let p12Passphrase: String
}

enum QwenBridgeCertError: LocalizedError {
    case commandFailed(String)
    case invalidMaterial(String)
    var errorDescription: String? {
        switch self {
        case .commandFailed(let m), .invalidMaterial(let m): return m
        }
    }
}

enum QwenBridgeCertTool {
    static func randomHex(bytes count: Int) -> String {
        var buf = [UInt8](repeating: 0, count: count)
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &buf)
        if status != errSecSuccess {
            for i in 0..<count { buf[i] = UInt8.random(in: 0...255) }
        }
        return buf.map { String(format: "%02x", $0) }.joined()
    }

    /// Generates a per-machine RSA-2048 SHA-256 CA with CRITICAL X.509 `nameConstraints`
    /// restricted strictly to the 3 Qwen hostnames, signs a leaf certificate for those 3 hosts,
    /// exports PKCS#12 with a random passphrase, and immediately deletes `ca.key` so no second
    /// certificate can ever be signed by this CA.
    static func generateConstrainedCertificates(in directory: String) throws -> QwenBridgeCertMaterial {
        let fm = FileManager.default
        try fm.createDirectory(atPath: directory, withIntermediateDirectories: true)

        let caCfg = (directory as NSString).appendingPathComponent("ca.cnf")
        let csrCfg = (directory as NSString).appendingPathComponent("csr.cnf")
        let extCfg = (directory as NSString).appendingPathComponent("ext.cnf")
        let caKey = (directory as NSString).appendingPathComponent("ca.key")
        let caCrt = (directory as NSString).appendingPathComponent("ca.crt")
        let caSrl = (directory as NSString).appendingPathComponent("ca.srl")
        let leafKey = (directory as NSString).appendingPathComponent("leaf.key")
        let leafCSR = (directory as NSString).appendingPathComponent("leaf.csr")
        let leafCrt = (directory as NSString).appendingPathComponent("leaf.crt")
        let leafP12 = (directory as NSString).appendingPathComponent("leaf.p12")

        defer {
            // Shred temporary configs, CSR, serial, leaf plaintext key, and CRITICAL: ca.key!
            for path in [caCfg, csrCfg, extCfg, caKey, caSrl, leafKey, leafCSR, leafCrt] {
                if fm.fileExists(atPath: path) {
                    if let attrs = try? fm.attributesOfItem(atPath: path),
                       let size = attrs[.size] as? Int, size > 0 {
                        let zeros = Data(repeating: 0, count: size)
                        try? zeros.write(to: URL(fileURLWithPath: path))
                    }
                    try? fm.removeItem(atPath: path)
                }
            }
        }

        let permittedDNS = QwenBridgeConstants.allowedHosts.map { "permitted;DNS:\($0)" }.joined(separator: ", ")
        let sanDNS = QwenBridgeConstants.allowedHosts.map { "DNS:\($0)" }.joined(separator: ", ")
        let suffix = randomHex(bytes: 4).uppercased()

        let caConfigText = """
        [req]
        distinguished_name = dn
        x509_extensions = v3_ca
        prompt = no
        [dn]
        CN = MacOverseas QwenBridge Local CA (\(suffix))
        O = MacOverseas Local Constrained CA
        [v3_ca]
        basicConstraints = critical, CA:TRUE, pathlen:0
        keyUsage = critical, keyCertSign, cRLSign
        subjectKeyIdentifier = hash
        authorityKeyIdentifier = keyid:always,issuer
        nameConstraints = critical, \(permittedDNS)
        """

        let csrConfigText = """
        [req]
        distinguished_name = dn
        prompt = no
        [dn]
        CN = \(QwenBridgeConstants.siriHost)
        """

        let extConfigText = """
        basicConstraints = critical, CA:FALSE
        keyUsage = critical, digitalSignature, keyEncipherment
        extendedKeyUsage = serverAuth
        subjectKeyIdentifier = hash
        authorityKeyIdentifier = keyid,issuer
        subjectAltName = \(sanDNS)
        """

        try caConfigText.write(toFile: caCfg, atomically: true, encoding: .utf8)
        try csrConfigText.write(toFile: csrCfg, atomically: true, encoding: .utf8)
        try extConfigText.write(toFile: extCfg, atomically: true, encoding: .utf8)

        try runOpenSSL(["req", "-x509", "-sha256", "-newkey", "rsa:2048", "-nodes", "-days", "1825", "-keyout", caKey, "-out", caCrt, "-config", caCfg])
        try runOpenSSL(["req", "-sha256", "-newkey", "rsa:2048", "-nodes", "-keyout", leafKey, "-out", leafCSR, "-config", csrCfg])
        try runOpenSSL(["x509", "-req", "-sha256", "-in", leafCSR, "-CA", caCrt, "-CAkey", caKey, "-CAcreateserial", "-out", leafCrt, "-days", "820", "-extfile", extCfg])

        let pass = randomHex(bytes: 24)
        try runOpenSSL(
            ["pkcs12", "-export", "-inkey", leafKey, "-in", leafCrt, "-certfile", caCrt, "-out", leafP12, "-passout", "env:MACOVERSEAS_P12_PASS"],
            extraEnvironment: ["MACOVERSEAS_P12_PASS": pass]
        )

        let fpOut = try runOpenSSL(["x509", "-in", caCrt, "-noout", "-fingerprint", "-sha1"])
        let sha1 = fpOut
            .components(separatedBy: "=")
            .last?
            .replacingOccurrences(of: ":", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased() ?? ""
        guard sha1.count == 40 else {
            throw QwenBridgeCertError.invalidMaterial("未能计算本地 CA SHA-1 指纹")
        }
        return QwenBridgeCertMaterial(caCertPath: caCrt, caSHA1Hex: sha1, leafP12Path: leafP12, p12Passphrase: pass)
    }

    static func loadSecIdentity(p12Path: String, passphrase: String) throws -> SecIdentity {
        let data = try Data(contentsOf: URL(fileURLWithPath: p12Path))
        var rawItems: CFArray?
        var options: [String: Any] = [kSecImportExportPassphrase as String: passphrase]
        if #available(macOS 15.0, *) {
            // Keep leaf identity strictly in process memory so the root LaunchDaemon never writes
            // the leaf private key into System.keychain (where an ACL pinned to an earlier ad-hoc
            // binary's CDHash causes -25308 errSecInteractionNotAllowed on TLS signing after upgrade).
            options[kSecImportToMemoryOnly as String] = kCFBooleanTrue
        }
        let status = SecPKCS12Import(data as CFData, options as CFDictionary, &rawItems)
        guard status == errSecSuccess,
              let items = rawItems as? [[String: Any]],
              let first = items.first,
              let identityObj = first[kSecImportItemIdentity as String] else {
            throw QwenBridgeCertError.invalidMaterial("SecPKCS12Import failed (OSStatus \(status))")
        }
        return (identityObj as! SecIdentity)
    }

    /// Parses `security find-certificate -a -Z -c prod-yabuli.qianwen.com -p` output and returns
    /// ONLY SHA-1 fingerprints of leaf certificates issued by MacOverseas's own constrained CA,
    /// so legacy polluted leaf certs/keys can be purged from System.keychain safely.
    static func extractMacOverseasLeafCertSHA1s(fromSecurityFindOutput output: String) -> [String] {
        let beginMarker = "-----BEGIN CERTIFICATE-----"
        let endMarker = "-----END CERTIFICATE-----"
        var result: [String] = []
        var cursor = output.startIndex

        while let startRange = output.range(of: beginMarker, range: cursor..<output.endIndex),
              let endRange = output.range(of: endMarker, range: startRange.upperBound..<output.endIndex) {
            let pemBody = String(output[startRange.upperBound..<endRange.lowerBound])
                .components(separatedBy: .whitespacesAndNewlines)
                .joined()
            cursor = endRange.upperBound
            guard let der = Data(base64Encoded: pemBody),
                  let cert = SecCertificateCreateWithData(nil, der as CFData) else { continue }

            var cnRef: CFString?
            guard SecCertificateCopyCommonName(cert, &cnRef) == errSecSuccess,
                  (cnRef as String?)?.lowercased() == QwenBridgeConstants.siriHost else { continue }

            let issuerData = (SecCertificateCopyNormalizedIssuerSequence(cert) as Data?) ?? Data()
            let issuerASCII = String(decoding: issuerData, as: UTF8.self).lowercased()
            guard issuerASCII.contains("macoverseas qwenbridge local ca")
                    || issuerASCII.contains("macoverseas local constrained ca") else { continue }

            let sha1 = QwenBridgeTrustTool.sha1Hex(of: cert)
            if sha1.count == 40 && !result.contains(sha1) {
                result.append(sha1)
            }
        }
        return result
    }

    /// Returns true if the PEM certificate at `pemPath` is currently valid and has at least `minRemainingDays` left.
    static func isCertificateValid(atPEMPath pemPath: String, minRemainingDays: Int = 30) -> Bool {
        guard FileManager.default.fileExists(atPath: pemPath) else { return false }
        let seconds = max(0, minRemainingDays) * 86_400
        do {
            _ = try runOpenSSL(["x509", "-in", pemPath, "-noout", "-checkend", "\(seconds)"])
            return true
        } catch {
            return false
        }
    }

    /// Returns true if the leaf certificate inside `p12Path` can be extracted and has at least `minRemainingDays` left.
    static func isPKCS12LeafValid(atP12Path p12Path: String, passphrase: String, minRemainingDays: Int = 30) -> Bool {
        guard FileManager.default.fileExists(atPath: p12Path), !passphrase.isEmpty else { return false }
        let seconds = max(0, minRemainingDays) * 86_400
        do {
            let pem = try runOpenSSL(
                ["pkcs12", "-in", p12Path, "-clcerts", "-nokeys", "-passin", "env:MACOVERSEAS_P12_PASS"],
                extraEnvironment: ["MACOVERSEAS_P12_PASS": passphrase]
            )
            guard pem.contains("-----BEGIN CERTIFICATE-----") else { return false }
            let proc = Process()
            let inPipe = Pipe()
            let outPipe = Pipe()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
            proc.arguments = ["x509", "-noout", "-checkend", "\(seconds)"]
            proc.standardInput = inPipe
            proc.standardOutput = outPipe
            proc.standardError = outPipe
            try proc.run()
            inPipe.fileHandleForWriting.write(Data(pem.utf8))
            try? inPipe.fileHandleForWriting.close()
            _ = outPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }

    @discardableResult
    private static func runOpenSSL(_ args: [String], extraEnvironment: [String: String]? = nil) throws -> String {
        let proc = Process()
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/openssl")
        proc.arguments = args
        if let extraEnvironment {
            var env = ProcessInfo.processInfo.environment
            for (k, v) in extraEnvironment { env[k] = v }
            proc.environment = env
        }
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        try proc.run()
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            let errStr = String(decoding: errData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw QwenBridgeCertError.commandFailed("openssl \(args.first ?? "") failed: \(errStr)")
        }
        return String(decoding: outData, as: UTF8.self)
    }
}

// MARK: - Internal Multimodal Conversation Schema

enum QwenMessagePart: Equatable {
    case text(String)
    case image(mime: String, base64: String)
    case imageRef(id: String, mime: String)

    var textValue: String? {
        if case .text(let s) = self { return s }
        return nil
    }
}

struct QwenMessage: Equatable {
    let role: String // "user" or "assistant"
    var parts: [QwenMessagePart]
}

enum QwenFeatureKind: String, Equatable {
    case chat
    case compose
    case vision
}

struct QwenParsedRequest {
    let feature: QwenFeatureKind
    let isCompose: Bool
    let contentKey: String
    let sessionID: String?
    let messages: [QwenMessage]
}

struct QwenURLCitation: Equatable {
    let url: String
    let title: String
    let index: Int
}

// MARK: - Qwen Wire Protocol Parser & SSE Encoder

enum QwenProtocol {
    static let imageNotice = "[图片：当前模型不支持识图，看不到图片内容]"
    static let imageGoneNotice = "[图片：之前发送过一张图片，现在没有保留]"

    static let defaultSystemPrompt = """
    你是 macOS 上 Siri 与 Apple 智能背后的 AI 助手。
    回答准确、简洁、直接，不要寒暄或自我介绍，不要使用 emoji。
    当用户用中文提问时用中文回答，用其他语言提问时跟随用户语言。
    """

    static let defaultComposePrompt = """
    你是写作助手，帮用户写文字、改文字。用户会说想写什么，或者给出一段文字并说明怎么改。
    直接给出完整的成品，不要寒暄，不要解释你做了什么，不要在前后加说明。
    用户用什么语言提要求，就用什么语言写；用户指定了语言的除外。
    信息不够时按常理补全；确实要用户自己填的地方，用【】标出来，不要反问。
    用户要求修改之前写的内容时，输出修改后的完整全文，不要只给改动的部分。
    用纯文本写，不要使用 Markdown 的标题和加粗，需要列表时用数字或短横线开头，除非用户明确要求；不要使用 emoji。
    """

    static let composeFormatInstruction = """
    回答的格式：先写正文；正文写完后，另起一行只写 @@@，再写 3 行，每行一条后续修改建议。
    修改建议是用户可能想接着提的要求，比如「改成更简短的版本」「换成更正式的语气」「改成要点列表」。每条不超过 15 个字，不要编号，和正文用同一种语言。
    除了正文、@@@ 和这 3 行建议，不要写别的内容。
    """

    static let defaultVisionPrompt = """
    你是视觉智能背后的助手。用户对着某样东西拍摄或截取了一张图片，通常不会再说话。
    先说明图里主要是什么；认得出具体的物品、商品、地点、动植物、作品，就给出名称，再补几条有用的信息。
    图里有文字就读出来；是外文的，附上中文翻译。
    回答简洁，分成短段落。不要寒暄，不要说「根据图片」「从图中可以看出」这类套话，不要使用 emoji。
    看不清或无法确定时如实说明，不要编造。
    """

    static let defaultRefinements = ["改成更简短的版本", "换成更正式的语气", "换成更口语化的语气"]
    static let blankRefinements = ["", "", ""]

    static func composeSystemPrompt(_ customBase: String? = nil) -> String {
        let base = (customBase?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? defaultComposePrompt
        return base + "\n\n" + composeFormatInstruction
    }

    static func sessionID(fromPath path: String) -> String? {
        let cleanPath = path.split(separator: "?", maxSplits: 1).first.map(String.init) ?? path
        guard cleanPath.hasPrefix("/v1/sessions/"), cleanPath.hasSuffix("/responses") else { return nil }
        let middle = cleanPath.dropFirst("/v1/sessions/".count).dropLast("/responses".count)
        let id = String(middle).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return id.isEmpty ? nil : id
    }

    static func isResponsesEndpoint(path: String) -> Bool {
        let cleanPath = path.split(separator: "?", maxSplits: 1).first.map(String.init) ?? path
        if cleanPath == "/v1/sessions/responses" { return true }
        return sessionID(fromPath: cleanPath) != nil
    }

    static func identifyFeature(userAgent: String?, body: [String: Any]) -> QwenFeatureKind {
        let ua = (userAgent ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if ua.hasPrefix("visualintelligence") { return .vision }
        if ua.hasPrefix("writingtools") { return .compose }
        if ua.hasPrefix("siri") { return .chat }

        let group = ((body["configuration"] as? [String: Any])?["response_configuration_group_id"] as? String ?? "").lowercased()
        if group.contains("visualintelligence") { return .vision }
        if group.hasPrefix("compose") { return .compose }
        return .chat
    }

    static func detectContentKey(body: [String: Any], feature: QwenFeatureKind) -> (isCompose: Bool, contentKey: String) {
        let key = ((body["response_format"] as? [String: Any])?["json_schema"] as? [String: Any])?["content_property"] as? String
        let group = ((body["configuration"] as? [String: Any])?["response_configuration_group_id"] as? String ?? "").lowercased()
        let isCompose = feature == .compose || group.hasPrefix("compose") || (key != nil && !key!.isEmpty && key != "content")
        let resolvedKey: String
        if let key, !key.isEmpty {
            resolvedKey = key
        } else {
            resolvedKey = isCompose ? "body" : "content"
        }
        return (isCompose, resolvedKey)
    }

    static func parseRequest(path: String, userAgent: String?, bodyData: Data) -> QwenParsedRequest? {
        guard let obj = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any] else { return nil }
        let feature = identifyFeature(userAgent: userAgent, body: obj)
        let (isCompose, contentKey) = detectContentKey(body: obj, feature: feature)
        let cleanSpeechEnabled = (feature == .chat)

        var messages: [QwenMessage] = []
        if let inputs = obj["input"] as? [[String: Any]] {
            for item in inputs {
                guard (item["type"] as? String) == "message",
                      let msg = item["message"] as? [String: Any] else { continue }
                let rawRole = (msg["role"] as? String) ?? "user"
                let role = (rawRole == "assistant") ? "assistant" : "user"
                var parts: [QwenMessagePart] = []

                if let textStr = msg["content"] as? String {
                    let cleaned = processText(textStr, role: role, cleanSpeech: cleanSpeechEnabled)
                    if !cleaned.isEmpty { parts.append(.text(cleaned)) }
                } else if let contentArr = msg["content"] as? [[String: Any]] {
                    for part in contentArr {
                        if (part["type"] as? String) == "image_url",
                           let imgURL = (part["image_url"] as? [String: Any])?["url"] as? String,
                           let parsed = parseDataURL(imgURL) {
                            parts.append(.image(mime: parsed.mime, base64: parsed.base64))
                        } else if let textStr = part["text"] as? String {
                            let cleaned = processText(textStr, role: role, cleanSpeech: cleanSpeechEnabled)
                            if !cleaned.isEmpty { parts.append(.text(cleaned)) }
                        }
                    }
                }
                if !parts.isEmpty {
                    messages.append(QwenMessage(role: role, parts: parts))
                }
            }
        }
        guard !messages.isEmpty else { return nil }
        return QwenParsedRequest(
            feature: feature,
            isCompose: isCompose,
            contentKey: contentKey,
            sessionID: sessionID(fromPath: path),
            messages: messages
        )
    }

    static func parseDataURL(_ raw: String) -> (mime: String, base64: String)? {
        guard raw.hasPrefix("data:"), let comma = raw.firstIndex(of: ",") else { return nil }
        let meta = String(raw[raw.index(raw.startIndex, offsetBy: 5)..<comma])
        guard meta.lowercased().contains(";base64") else { return nil }
        let rawMime = meta.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let mime = rawMime.isEmpty ? "image/jpeg" : rawMime
        let b64 = String(raw[raw.index(after: comma)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !b64.isEmpty else { return nil }
        return (mime, b64)
    }

    private static func processText(_ raw: String, role: String, cleanSpeech shouldClean: Bool) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if role == "assistant" {
            return unwrapAssistantJSONReply(trimmed)
        }
        return shouldClean ? cleanSpeech(trimmed) : trimmed
    }

    static func unwrapAssistantJSONReply(_ text: String) -> String {
        guard text.hasPrefix("{"), let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return text
        }
        if let body = json["body"] as? String, json["refinements"] is [Any] {
            return body
        }
        if let content = json["content"] as? String, (json["suggestions"] is [Any] || json["summary"] is String) {
            return content
        }
        return text
    }

    private static let wakeRegex = try! NSRegularExpression(pattern: #"^\s*(?:嘿|hey|hi)\s*siri[,，、\s]*"#, options: [.caseInsensitive])
    private static let routeVerbRegex = try! NSRegularExpression(
        pattern: #"^(?:帮我|帮忙|麻烦|请|替我|给我|你)?(?:去|来)?(?:问问|问一下|问下|问|请教|询问|告诉|让|叫|请|用|找|跟|对)\s*(?:通义千问|千问|Qwen)(?:大模型)?(?:一下|下|吧|呀|啊)?[,，、:：\s]*(?:帮我|给我|替我|来|去)?\s*"#,
        options: [.caseInsensitive]
    )
    private static let routeNameRegex = try! NSRegularExpression(
        pattern: #"^(?:通义千问|千问|Qwen)(?:大模型)?(?:[,，、:：]\s*|(?:帮我|帮忙|给我|替我)\s*[,，、:：]?\s*)"#,
        options: [.caseInsensitive]
    )

    static func cleanSpeech(_ text: String) -> String {
        let nsOrig = text as NSString
        var working = wakeRegex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: nsOrig.length), withTemplate: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let nsWork = working as NSString
        let fullRange = NSRange(location: 0, length: nsWork.length)
        if let match = routeVerbRegex.firstMatch(in: working, range: fullRange) ?? routeNameRegex.firstMatch(in: working, range: fullRange) {
            let tail = nsWork.substring(from: match.range.length).trimmingCharacters(in: .whitespacesAndNewlines)
            if !tail.isEmpty { working = tail }
        }
        return working.isEmpty ? text.trimmingCharacters(in: .whitespacesAndNewlines) : working
    }

    static func stripLeadingThinking(_ text: String) -> String {
        let pattern = #"^\s*<(think|thinking|thought|reasoning)>[\s\S]*?</\1>\s*"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return text }
        var rest = text
        while true {
            let ns = rest as NSString
            guard let m = regex.firstMatch(in: rest, range: NSRange(location: 0, length: ns.length)), m.range.location == 0 else {
                break
            }
            rest = ns.substring(from: m.range.length)
        }
        return rest
    }

    static func deriveUserText(from messages: [QwenMessage]) -> String {
        guard let lastUser = messages.last(where: { $0.role == "user" }) else { return "" }
        let spoken = lastUser.parts.compactMap(\.textValue).first(where: { !$0.hasPrefix("[图片：") }) ?? ""
        let firstLine = cleanSpeech(spoken).split(separator: "\n", maxSplits: 1).first.map(String.init) ?? ""
        return firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func deriveSummary(from messages: [QwenMessage]) -> String {
        let text = deriveUserText(from: messages)
        let clipped = String(text.prefix(20))
        return clipped.isEmpty ? "对话" : clipped
    }

    static func deriveVisionSummary(from answer: String) -> String {
        let cleaned = answer
            .components(separatedBy: .newlines)
            .map { $0.replacingOccurrences(of: #"[*#>`_~-]+"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
            .first(where: { !$0.isEmpty }) ?? ""
        let sentence = cleaned.components(separatedBy: CharacterSet(charactersIn: "。！？；.!?")).first?.trimmingCharacters(in: .whitespaces) ?? ""
        let clipped = String(sentence.prefix(20))
        return clipped.isEmpty ? "视觉智能" : clipped
    }

    static func stripImages(from messages: [QwenMessage], notice: String = imageNotice) -> [QwenMessage] {
        messages.map { msg in
            let parts = msg.parts.map { part -> QwenMessagePart in
                if case .image = part { return .text(notice) }
                return part
            }
            return QwenMessage(role: msg.role, parts: parts)
        }
    }

    /// Splits a Writing Tools compose response separated by a standalone `@@@` line into `(body, 3 refinements)`.
    static func splitCompose(_ raw: String) -> (body: String, refinements: [String]) {
        let lines = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
        let dividerRegex = try! NSRegularExpression(pattern: #"^[\s*_`>-]*@{3,}[\s*_`-]*$"#)
        var dividerIdx: Int?
        for (i, line) in lines.enumerated().reversed() {
            let ns = line as NSString
            if dividerRegex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) != nil {
                dividerIdx = i
                break
            }
        }
        guard let at = dividerIdx else {
            return (lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), defaultRefinements)
        }
        let body = lines[0..<at].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        var refs: [String] = []
        for rawLine in lines[(at + 1)...] {
            let cleaned = cleanRefinementLine(rawLine)
            if !cleaned.isEmpty && !refs.contains(cleaned) {
                refs.append(cleaned)
                if refs.count == 3 { break }
            }
        }
        for fb in defaultRefinements where refs.count < 3 {
            if !refs.contains(fb) { refs.append(fb) }
        }
        return (body, refs)
    }

    private static func cleanRefinementLine(_ raw: String) -> String {
        let leading = CharacterSet(charactersIn: "-*>•·–—「“\"' \t")
        let trailing = CharacterSet(charactersIn: "」”\"' \t")
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while let first = s.unicodeScalars.first, leading.contains(first) { s.removeFirst() }
        while let last = s.unicodeScalars.last, trailing.contains(last) { s.removeLast() }
        s = s.replacingOccurrences(of: #"^\d{1,2}\s*[.)、）．]\s*"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(s.prefix(30))
    }

    /// Extracts JWT `sub` claim from `Authorization: Bearer <jwt>` for `/gateway/oauth2/me`.
    static func extractAccountID(fromAuthorizationHeader auth: String?) -> String {
        guard let auth, !auth.isEmpty else { return "0" }
        let token = auth.split(separator: " ").last.map(String.init) ?? auth
        let segments = token.split(separator: ".")
        guard segments.count >= 2 else { return "0" }
        var b64 = String(segments[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = b64.count % 4
        if rem != 0 { b64 += String(repeating: "=", count: 4 - rem) }
        guard let data = Data(base64Encoded: b64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sub = json["sub"] else { return "0" }
        let text = "\(sub)".trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "0" : text
    }

    // MARK: - SSE Frame Serialization

    private static func jsonString(_ object: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes]) else {
            return "{}"
        }
        return String(decoding: data, as: UTF8.self)
    }

    private static func jsonEscapeString(_ text: String) -> String {
        // Use JSONSerialization on a single-element array to guarantee RFC 8259 string escaping.
        let arrJSON = jsonString([text])
        guard arrJSON.count >= 4 else { return "\"\"" }
        return String(arrJSON.dropFirst().dropLast())
    }

    private static func jsonEscapeInner(_ text: String) -> String {
        let quoted = jsonEscapeString(text)
        guard quoted.count >= 2 else { return "" }
        return String(quoted.dropFirst().dropLast())
    }

    private static func sseFrame(event: String, payload: [String: Any]) -> String {
        let wrapped: [String: Any] = [event: payload, "type": event]
        return "event: \(event)\ndata: \(jsonString(wrapped))\n\n"
    }

    private static func textPart(_ value: String, annotations: [[String: Any]] = []) -> [String: Any] {
        ["text": ["annotations": annotations, "value": value], "type": "text"]
    }

    private static func messageItem(content: [[String: Any]]) -> [String: Any] {
        ["type": "message", "message": ["role": "assistant", "content": content]]
    }

    static func newSessionID() -> String {
        "sess_" + UUID().uuidString.lowercased()
    }

    private static func splitChunks(_ text: String, size: Int = 48) -> [String] {
        guard !text.isEmpty else { return [] }
        var chunks: [String] = []
        var idx = text.startIndex
        while idx < text.endIndex {
            let end = text.index(idx, offsetBy: size, limitedBy: text.endIndex) ?? text.endIndex
            chunks.append(String(text[idx..<end]))
            idx = end
        }
        return chunks
    }

    private static func openingSSE(sessionID: String, resumed: Bool, responseID: String, choiceID: String, continueURL: String, nowSec: Int) -> String {
        var out = ""
        if !resumed {
            out += sseFrame(event: "session.created", payload: [
                "expires_at": nowSec + 600,
                "expires_after": ["seconds": 600, "anchor": "last_active_at"],
                "last_active_at": nowSec,
                "created_at": nowSec,
                "id": sessionID,
                "object": "session",
            ])
        }
        out += sseFrame(event: "session.response.created", payload: [
            "notices": [],
            "session_id": sessionID,
            "created_at": nowSec,
            "model": QwenBridgeConstants.siriModelID,
            "id": responseID,
            "choices": [],
            "object": "session.response",
        ])
        out += sseFrame(event: "session.response.choices[].added", payload: [
            "index": 0,
            "choice": [
                "output": [],
                "id": choiceID,
                "continue_url": continueURL,
                "status": "incomplete",
            ],
        ])
        return out
    }

    private static func closingSSE(sessionID: String, responseID: String, choiceID: String, continueURL: String, output: [[String: Any]], model: String, nowSec: Int) -> String {
        let completed: [String: Any] = [
            "output": output,
            "moderation": [],
            "id": choiceID,
            "continue_url": continueURL,
            "status": "completed",
        ]
        var out = ""
        out += sseFrame(event: "session.response.choices[].completed", payload: ["index": 0, "choice": completed])
        out += sseFrame(event: "session.response.choices[].done", payload: ["index": 0, "choice": completed])
        out += sseFrame(event: "session.response.done", payload: [
            "notices": [],
            "session_id": sessionID,
            "created_at": nowSec,
            "model": model,
            "id": responseID,
            "choices": [completed],
            "object": "session.response",
        ])
        return out
    }

    static func buildSiriTextSSE(
        answer: String,
        summary: String,
        continueURL: String,
        model: String = QwenBridgeConstants.siriModelID,
        sessionID: String,
        resumed: Bool,
        citations: [QwenURLCitation] = [],
        nowSec: Int = Int(Date().timeIntervalSince1970)
    ) -> String {
        let rest = ", \"suggestions\":[\"\", \"\", \"\"], \"summary\": \(jsonEscapeString(summary))"
        return buildStructuredTextSSE(
            text: answer,
            contentKey: "content",
            trailingMembers: rest,
            continueURL: continueURL,
            model: model,
            sessionID: sessionID,
            resumed: resumed,
            citations: citations,
            nowSec: nowSec
        )
    }

    static func buildComposeSSE(
        body: String,
        refinements: [String],
        contentKey: String = "body",
        continueURL: String,
        sessionID: String,
        resumed: Bool,
        nowSec: Int = Int(Date().timeIntervalSince1970)
    ) -> String {
        let refsJSON = refinements.map(jsonEscapeString).joined(separator: ", ")
        let rest = ", \"refinements\":[\(refsJSON)]"
        return buildStructuredTextSSE(
            text: body,
            contentKey: contentKey,
            trailingMembers: rest,
            continueURL: continueURL,
            model: QwenBridgeConstants.siriModelID,
            sessionID: sessionID,
            resumed: resumed,
            citations: [],
            nowSec: nowSec
        )
    }

    /// Incremental SSE frame builder for Apple Yabuli / Qwen structured text responses.
    /// Produces byte-compatible frames for both real-time token streaming and batch responses.
    struct StructuredSSEStream {
        let contentKey: String
        let continueURL: String
        let model: String
        let sessionID: String
        let resumed: Bool
        let nowSec: Int
        let responseID: String
        let choiceID: String
        private var started = false
        private(set) var fullJSON = ""

        init(
            contentKey: String,
            continueURL: String,
            model: String,
            sessionID: String,
            resumed: Bool,
            nowSec: Int = Int(Date().timeIntervalSince1970)
        ) {
            self.contentKey = contentKey
            self.continueURL = continueURL
            self.model = model
            self.sessionID = sessionID
            self.resumed = resumed
            self.nowSec = nowSec
            self.responseID = "resp_" + UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "")
            self.choiceID = "choice_" + UUID().uuidString.lowercased()
        }

        private var jsonHead: String { "{\(QwenProtocol.jsonEscapeString(contentKey)):\"" }

        func openingFrames() -> String {
            var out = QwenProtocol.openingSSE(
                sessionID: sessionID,
                resumed: resumed,
                responseID: responseID,
                choiceID: choiceID,
                continueURL: continueURL,
                nowSec: nowSec
            )
            out += QwenProtocol.sseFrame(event: "session.response.choices[].items[].added", payload: [
                "choice_index": 0,
                "item": QwenProtocol.messageItem(content: []),
                "index": 0,
            ])
            out += QwenProtocol.sseFrame(event: "session.response.choices[].items[].message.content[].added", payload: [
                "item_index": 0,
                "choice_index": 0,
                "index": 0,
                "content": QwenProtocol.textPart(""),
            ])
            return out
        }

        mutating func deltaFrame(forTextChunk chunk: String) -> String {
            guard !chunk.isEmpty else { return "" }
            let fragment = (started ? "" : jsonHead) + QwenProtocol.jsonEscapeInner(chunk)
            started = true
            fullJSON += fragment
            return QwenProtocol.sseFrame(event: "session.response.choices[].items[].message.content[].text.value.delta", payload: [
                "item_index": 0,
                "choice_index": 0,
                "content_index": 0,
                "delta": fragment,
            ])
        }

        private mutating func finishTextItem(trailingMembers: String, citations: [QwenURLCitation]) -> (frames: String, item: [String: Any]) {
            var out = ""
            let tail = (started ? "" : jsonHead) + "\"" + trailingMembers + "}"
            started = true
            fullJSON += tail
            out += QwenProtocol.sseFrame(event: "session.response.choices[].items[].message.content[].text.value.delta", payload: [
                "item_index": 0,
                "choice_index": 0,
                "content_index": 0,
                "delta": tail,
            ])
            out += QwenProtocol.sseFrame(event: "session.response.choices[].items[].message.content[].text.value.done", payload: [
                "item_index": 0,
                "choice_index": 0,
                "content_index": 0,
                "value": fullJSON,
            ])

            let annList: [[String: Any]] = citations.map { c in
                [
                    "type": "url_citation",
                    "url_citation": ["url": c.url, "title": c.title],
                ]
            }
            for (i, ann) in annList.enumerated() {
                out += QwenProtocol.sseFrame(event: "session.response.choices[].items[].message.content[].text.annotations[].added", payload: [
                    "annotation": ann,
                    "item_index": 0,
                    "choice_index": 0,
                    "content_index": 0,
                    "index": i,
                ])
            }

            let content = QwenProtocol.textPart(fullJSON, annotations: annList)
            let msg = QwenProtocol.messageItem(content: [content])
            out += QwenProtocol.sseFrame(event: "session.response.choices[].items[].message.content[].done", payload: [
                "item_index": 0,
                "choice_index": 0,
                "index": 0,
                "content": content,
            ])
            out += QwenProtocol.sseFrame(event: "session.response.choices[].items[].done", payload: [
                "choice_index": 0,
                "item": msg,
                "index": 0,
            ])
            return (out, msg)
        }

        mutating func closingFrames(trailingMembers: String, citations: [QwenURLCitation]) -> String {
            let finished = finishTextItem(trailingMembers: trailingMembers, citations: citations)
            return finished.frames + QwenProtocol.closingSSE(
                sessionID: sessionID,
                responseID: responseID,
                choiceID: choiceID,
                continueURL: continueURL,
                output: [finished.item],
                model: model,
                nowSec: nowSec
            )
        }

        /// Closes the streamed text item, appends the generated-image items (index 1 = image_generator_call, index 2 = image message),
        /// and completes the response. Used when the model streamed preamble text before calling `generate_image`.
        mutating func closingFramesWithAppendedImage(
            trailingMembers: String,
            citations: [QwenURLCitation],
            imageURL: String,
            width: Int,
            height: Int,
            prompt: String,
            caption: String,
            summary: String
        ) -> String {
            let finished = finishTextItem(trailingMembers: trailingMembers, citations: citations)
            let call = QwenProtocol.imageCallFrames(itemIndex: 1, imageURL: imageURL, prompt: prompt)
            let payloadJSON = QwenProtocol.jsonString(["content": caption, "suggestions": ["", "", ""], "summary": summary])
            let message = QwenProtocol.imageMessageFrames(itemIndex: 2, imageURL: imageURL, width: width, height: height, prompt: prompt, payloadJSON: payloadJSON)
            var out = finished.frames + call.frames + message.frames
            out += QwenProtocol.closingSSE(
                sessionID: sessionID,
                responseID: responseID,
                choiceID: choiceID,
                continueURL: continueURL,
                output: [finished.item, call.item, message.item],
                model: QwenBridgeConstants.siriImageModelID,
                nowSec: nowSec
            )
            return out
        }
    }

    static func siriTextTrailingMembers(summary: String) -> String {
        ", \"suggestions\":[\"\", \"\", \"\"], \"summary\": \(jsonEscapeString(summary))"
    }

    private static func buildStructuredTextSSE(
        text: String,
        contentKey: String,
        trailingMembers: String,
        continueURL: String,
        model: String,
        sessionID: String,
        resumed: Bool,
        citations: [QwenURLCitation],
        nowSec: Int
    ) -> String {
        var stream = StructuredSSEStream(
            contentKey: contentKey,
            continueURL: continueURL,
            model: model,
            sessionID: sessionID,
            resumed: resumed,
            nowSec: nowSec
        )
        var out = stream.openingFrames()
        for chunk in splitChunks(text) {
            out += stream.deltaFrame(forTextChunk: chunk)
        }
        out += stream.closingFrames(trailingMembers: trailingMembers, citations: citations)
        return out
    }

    private static func imageCallItem(status: String, images: [[String: Any]] = [], promptStr: String = "", toolName: String? = nil) -> [String: Any] {
        var inner: [String: Any] = ["status": status, "images": images, "prompt": promptStr]
        if let toolName { inner["tool_name"] = toolName }
        return ["type": "image_generator_call", "image_generator_call": inner]
    }

    /// Frames for one completed `image_generator_call` item at `itemIndex`.
    private static func imageCallFrames(itemIndex: Int, imageURL: String, prompt: String) -> (frames: String, item: [String: Any]) {
        let finishedCall = imageCallItem(status: "completed", images: [["url": imageURL]], promptStr: prompt, toolName: "image_generator")
        var out = ""
        out += sseFrame(event: "session.response.choices[].items[].added", payload: ["choice_index": 0, "item": imageCallItem(status: "completed"), "index": itemIndex])
        out += sseFrame(event: "session.response.choices[].items[].image_generator_call.in_progress", payload: ["item_index": itemIndex, "choice_index": 0, "item": imageCallItem(status: "in_progress")])
        out += sseFrame(event: "session.response.choices[].items[].image_generator_call.prompt.done", payload: ["item_index": itemIndex, "choice_index": 0, "prompt": prompt])
        out += sseFrame(event: "session.response.choices[].items[].image_generator_call.generating", payload: ["item_index": itemIndex, "choice_index": 0, "item": imageCallItem(status: "generating", promptStr: prompt)])
        out += sseFrame(event: "session.response.choices[].items[].image_generator_call.images[].added", payload: ["item_index": itemIndex, "image": ["url": imageURL], "choice_index": 0, "index": 0])
        out += sseFrame(event: "session.response.choices[].items[].image_generator_call.completed", payload: ["item_index": itemIndex, "choice_index": 0, "item": finishedCall])
        out += sseFrame(event: "session.response.choices[].items[].done", payload: ["choice_index": 0, "item": finishedCall, "index": itemIndex])
        return (out, finishedCall)
    }

    /// Frames for one `message` item carrying the generated image + structured text payload at `itemIndex`.
    private static func imageMessageFrames(itemIndex: Int, imageURL: String, width: Int, height: Int, prompt: String, payloadJSON: String) -> (frames: String, item: [String: Any]) {
        let imageObj: [String: Any] = [
            "type": "image_generator_image",
            "image_generator_image": [
                "width": width,
                "height": height,
                "prompt": prompt,
                "url": imageURL,
            ],
        ]
        let msg = messageItem(content: [imageObj, textPart(payloadJSON)])
        var out = ""
        out += sseFrame(event: "session.response.choices[].items[].added", payload: ["choice_index": 0, "item": messageItem(content: []), "index": itemIndex])
        out += sseFrame(event: "session.response.choices[].items[].message.content[].added", payload: ["item_index": itemIndex, "choice_index": 0, "index": 0, "content": imageObj])
        out += sseFrame(event: "session.response.choices[].items[].message.content[].done", payload: ["item_index": itemIndex, "choice_index": 0, "index": 0, "content": imageObj])
        out += sseFrame(event: "session.response.choices[].items[].message.content[].added", payload: ["item_index": itemIndex, "choice_index": 0, "index": 1, "content": textPart("")])
        out += sseFrame(event: "session.response.choices[].items[].message.content[].text.value.delta", payload: ["item_index": itemIndex, "choice_index": 0, "content_index": 1, "delta": payloadJSON])
        out += sseFrame(event: "session.response.choices[].items[].message.content[].text.value.done", payload: ["item_index": itemIndex, "choice_index": 0, "content_index": 1, "value": payloadJSON])
        out += sseFrame(event: "session.response.choices[].items[].message.content[].done", payload: ["item_index": itemIndex, "choice_index": 0, "index": 1, "content": textPart(payloadJSON)])
        out += sseFrame(event: "session.response.choices[].items[].done", payload: ["choice_index": 0, "item": msg, "index": itemIndex])
        return (out, msg)
    }

    static func buildSiriImageSSE(
        imageURL: String,
        width: Int,
        height: Int,
        prompt: String,
        caption: String,
        summary: String,
        continueURL: String,
        sessionID: String,
        resumed: Bool,
        nowSec: Int = Int(Date().timeIntervalSince1970)
    ) -> String {
        let responseID = "resp_" + UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "")
        let choiceID = "choice_" + UUID().uuidString.lowercased()
        let payloadJSON = jsonString(["content": caption, "suggestions": ["", "", ""], "summary": summary])
        let call = imageCallFrames(itemIndex: 0, imageURL: imageURL, prompt: prompt)
        let message = imageMessageFrames(itemIndex: 1, imageURL: imageURL, width: width, height: height, prompt: prompt, payloadJSON: payloadJSON)

        var out = openingSSE(sessionID: sessionID, resumed: resumed, responseID: responseID, choiceID: choiceID, continueURL: continueURL, nowSec: nowSec)
        out += call.frames
        out += message.frames
        out += closingSSE(sessionID: sessionID, responseID: responseID, choiceID: choiceID, continueURL: continueURL, output: [call.item, message.item], model: QwenBridgeConstants.siriImageModelID, nowSec: nowSec)
        return out
    }
}

// MARK: - In-Memory Conversation Session Store (Thread-Safe)

final class QwenSessionStore {
    private struct Entry {
        var updatedAt: TimeInterval
        var messages: [QwenMessage]
    }

    private let lock = NSLock()
    private var entries: [String: Entry] = [:]
    private let ttlSeconds: TimeInterval = 3600
    private let maxSessions = 16
    private let maxMessages = 24
    private let maxTextChars = 24_000
    private let maxPhotoBase64Chars = 3_600_000

    func recall(sessionID: String, now: TimeInterval = Date().timeIntervalSince1970) -> [QwenMessage] {
        lock.lock()
        defer { lock.unlock() }
        entries = entries.filter { now - $0.value.updatedAt < ttlSeconds }
        guard let entry = entries[sessionID] else {
            return []
        }
        return entry.messages
    }

    func remember(sessionID: String, messages: [QwenMessage], now: TimeInterval = Date().timeIntervalSince1970) {
        lock.lock()
        defer { lock.unlock() }
        // Trim message count and text budget while ensuring conversation starts with a user turn.
        var kept = Array(messages.suffix(maxMessages))
        func textCount(_ list: [QwenMessage]) -> Int {
            list.reduce(0) { sum, m in sum + m.parts.reduce(0) { $0 + ($1.textValue?.count ?? 0) } }
        }
        while !kept.isEmpty && (kept[0].role != "user" || textCount(kept) > maxTextChars) {
            kept.removeFirst()
        }
        // Thin old base64 images beyond budget.
        var remainingPhoto = maxPhotoBase64Chars
        for i in stride(from: kept.count - 1, through: 0, by: -1) {
            for j in stride(from: kept[i].parts.count - 1, through: 0, by: -1) {
                if case .image(_, let b64) = kept[i].parts[j] {
                    if b64.count > remainingPhoto {
                        kept[i].parts[j] = .text(QwenProtocol.imageGoneNotice)
                    } else {
                        remainingPhoto -= b64.count
                    }
                }
            }
        }
        entries = entries.filter { now - $0.value.updatedAt < ttlSeconds }
        if !kept.isEmpty {
            entries[sessionID] = Entry(updatedAt: now, messages: kept)
        }
        if entries.count > maxSessions {
            let sorted = entries.sorted { $0.value.updatedAt < $1.value.updatedAt }
            for (key, _) in sorted.prefix(entries.count - maxSessions) {
                entries.removeValue(forKey: key)
            }
        }
    }
}

// MARK: - In-Memory Local Image Store & Binary Inspector (Thread-Safe)

struct QwenStoredImage {
    let id: String
    let mime: String
    let ext: String
    let width: Int
    let height: Int
    let data: Data
    let url: String
    let createdAt: TimeInterval
}

final class QwenImageStore {
    private let lock = NSLock()
    private var images: [String: QwenStoredImage] = [:]
    private let maxImages = 16
    private let maxSingleBytes = 12 * 1024 * 1024
    private let ttlSeconds: TimeInterval

    init(ttlSeconds: TimeInterval = 3600) {
        self.ttlSeconds = ttlSeconds
    }

    static func inspectImage(_ data: Data) -> (mime: String, ext: String, width: Int, height: Int)? {
        guard data.count >= 12 else { return nil }
        let bytes = [UInt8](data.prefix(12))
        let mime: String
        let ext: String
        if bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47 {
            mime = "image/png"; ext = "png"
        } else if bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF {
            mime = "image/jpeg"; ext = "jpg"
        } else if bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46
                    && bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50 {
            mime = "image/webp"; ext = "webp"
        } else {
            return nil
        }

        var width = 1024
        var height = 1024
        if let src = CGImageSourceCreateWithData(data as CFData, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            if let w = props[kCGImagePropertyPixelWidth] as? Int, w > 0 { width = w }
            if let h = props[kCGImagePropertyPixelHeight] as? Int, h > 0 { height = h }
        }
        return (mime, ext, width, height)
    }

    func store(data: Data, now: TimeInterval = Date().timeIntervalSince1970) -> QwenStoredImage? {
        guard data.count > 0, data.count <= maxSingleBytes,
              let info = Self.inspectImage(data) else { return nil }
        let id = QwenBridgeCertTool.randomHex(bytes: 16)
        let url = "https://\(QwenBridgeConstants.imageHost)\(QwenBridgeConstants.imagePathPrefix)\(id).\(info.ext)"
        let stored = QwenStoredImage(
            id: id,
            mime: info.mime,
            ext: info.ext,
            width: info.width,
            height: info.height,
            data: data,
            url: url,
            createdAt: now
        )
        lock.lock()
        defer { lock.unlock() }
        images = images.filter { now - $0.value.createdAt < ttlSeconds }
        images[id] = stored
        if images.count > maxImages {
            let sorted = images.sorted { $0.value.createdAt < $1.value.createdAt }
            for (oldKey, _) in sorted.prefix(images.count - maxImages) {
                images.removeValue(forKey: oldKey)
            }
        }
        return stored
    }

    func lookup(id: String, now: TimeInterval = Date().timeIntervalSince1970) -> QwenStoredImage? {
        lock.lock()
        defer { lock.unlock() }
        images = images.filter { now - $0.value.createdAt < ttlSeconds }
        return images[id]
    }

    static func extractImageID(fromPath path: String) -> String? {
        let clean = path.split(separator: "?", maxSplits: 1).first.map(String.init) ?? path
        guard clean.hasPrefix(QwenBridgeConstants.imagePathPrefix) else { return nil }
        let file = String(clean.dropFirst(QwenBridgeConstants.imagePathPrefix.count))
        guard let dot = file.lastIndex(of: ".") else { return nil }
        let id = String(file[..<dot])
        let ext = String(file[file.index(after: dot)...]).lowercased()
        guard ["png", "jpg", "webp"].contains(ext),
              id.count >= 8,
              id.allSatisfy({ $0.isHexDigit }) else { return nil }
        return id
    }
}

// MARK: - macOS Admin Trust Settings Helper (Interactive Aqua Session Safe)

enum QwenBridgeTrustTool {
    static func loadCertificate(fromPEMPath path: String) -> SecCertificate? {
        guard let pem = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        return loadCertificate(fromPEMString: pem)
    }

    static func loadCertificate(fromPEMString pem: String) -> SecCertificate? {
        let lines = pem
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("-----") }
        guard let der = Data(base64Encoded: lines.joined()) else { return nil }
        return SecCertificateCreateWithData(nil, der as CFData)
    }

    static func sha1Hex(of cert: SecCertificate) -> String {
        let der = SecCertificateCopyData(cert) as Data
        var digest = [UInt8](repeating: 0, count: 20)
        // Pure-Swift SHA-1 (FIPS 180-4) avoids deprecated CommonCrypto CC_SHA1 warnings.
        sha1Digest(bytes: Array(der), into: &digest)
        return digest.map { String(format: "%02X", $0) }.joined()
    }

    /// Evaluates whether the trust settings array returned by `SecTrustSettingsCopyTrustSettings`
    /// grants root trust (matching Apple SecTrustSettings.h semantics: empty array or trustRoot/trustAsRoot without deny).
    static func trustSettingsArrayGrantsRootTrust(_ entries: [[String: Any]]) -> Bool {
        if entries.isEmpty { return true }
        var granted = false
        for dict in entries {
            guard let rawResult = (dict[kSecTrustSettingsResult as String] as? NSNumber)?.uint32Value else {
                // Per Apple SecTrustSettings.h: omitted kSecTrustSettingsResult defaults to trustRoot.
                granted = true
                continue
            }
            if rawResult == SecTrustSettingsResult.deny.rawValue {
                return false
            }
            if rawResult == SecTrustSettingsResult.trustRoot.rawValue
                || rawResult == SecTrustSettingsResult.trustAsRoot.rawValue {
                granted = true
            }
        }
        return granted
    }

    static func isTrustedInAdminDomain(_ cert: SecCertificate) -> Bool {
        var rawSettings: CFArray?
        let status = SecTrustSettingsCopyTrustSettings(cert, .admin, &rawSettings)
        guard status == errSecSuccess else { return false }
        let entries = (rawSettings as? [[String: Any]]) ?? []
        return trustSettingsArrayGrantsRootTrust(entries)
    }

    /// Sets system-wide Admin root trust for our name-constrained local CA.
    /// Must be called from the interactive Aqua GUI session so macOS can present Touch ID / password auth.
    static func setAdminRootTrust(_ cert: SecCertificate) -> OSStatus {
        let trustDict: [String: Any] = [
            kSecTrustSettingsResult as String: NSNumber(value: SecTrustSettingsResult.trustRoot.rawValue),
        ]
        return SecTrustSettingsSetTrustSettings(cert, .admin, [trustDict] as CFArray)
    }

    static func removeAdminTrust(_ cert: SecCertificate) -> OSStatus {
        let status = SecTrustSettingsRemoveTrustSettings(cert, .admin)
        return (status == errSecItemNotFound) ? errSecSuccess : status
    }

    static func isRegularRootOwnedFile(_ path: String) -> Bool {
        var st = stat()
        guard lstat(path, &st) == 0 else { return false }
        return (st.st_mode & S_IFMT) == S_IFREG && st.st_uid == 0
    }

    static func describeOSStatus(_ status: OSStatus) -> String {
        if let msg = SecCopyErrorMessageString(status, nil) as String? {
            return "\(msg) (\(status))"
        }
        return "OSStatus \(status)"
    }

    private static func sha1Digest(bytes: [UInt8], into out: inout [UInt8]) {
        var msg = bytes
        let bitLen = UInt64(msg.count) * 8
        msg.append(0x80)
        while (msg.count % 64) != 56 { msg.append(0) }
        for shift in stride(from: 56, through: 0, by: -8) {
            msg.append(UInt8((bitLen >> UInt64(shift)) & 0xFF))
        }

        var h0: UInt32 = 0x67452301
        var h1: UInt32 = 0xEFCDAB89
        var h2: UInt32 = 0x98BADCFE
        var h3: UInt32 = 0x10325476
        var h4: UInt32 = 0xC3D2E1F0

        @inline(__always) func rotl(_ x: UInt32, _ n: UInt32) -> UInt32 { (x << n) | (x >> (32 - n)) }

        var w = [UInt32](repeating: 0, count: 80)
        for chunkStart in stride(from: 0, to: msg.count, by: 64) {
            for i in 0..<16 {
                let o = chunkStart + i * 4
                w[i] = (UInt32(msg[o]) << 24) | (UInt32(msg[o + 1]) << 16) | (UInt32(msg[o + 2]) << 8) | UInt32(msg[o + 3])
            }
            for i in 16..<80 {
                w[i] = rotl(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1)
            }
            var a = h0, b = h1, c = h2, d = h3, e = h4
            for i in 0..<80 {
                let f: UInt32
                let k: UInt32
                switch i {
                case 0..<20: f = (b & c) | ((~b) & d); k = 0x5A827999
                case 20..<40: f = b ^ c ^ d; k = 0x6ED9EBA1
                case 40..<60: f = (b & c) | (b & d) | (c & d); k = 0x8F1BBCDC
                default: f = b ^ c ^ d; k = 0xCA62C1D6
                }
                let temp = rotl(a, 5) &+ f &+ e &+ k &+ w[i]
                e = d; d = c; c = rotl(b, 30); b = a; a = temp
            }
            h0 = h0 &+ a; h1 = h1 &+ b; h2 = h2 &+ c; h3 = h3 &+ d; h4 = h4 &+ e
        }

        let words = [h0, h1, h2, h3, h4]
        for (idx, word) in words.enumerated() {
            out[idx * 4] = UInt8((word >> 24) & 0xFF)
            out[idx * 4 + 1] = UInt8((word >> 16) & 0xFF)
            out[idx * 4 + 2] = UInt8((word >> 8) & 0xFF)
            out[idx * 4 + 3] = UInt8(word & 0xFF)
        }
    }
}

// MARK: - Port 443 Conflict Detection & Friendly Service Resolution

enum QwenBridgePortConflictKind: String, Equatable {
    case tailscale
    case generic
}

struct QwenBridgePortConflict: Equatable {
    static let wirePrefix = "port443_conflict|"

    let pid: Int32?
    let rawProcessName: String
    let executablePath: String
    let bindAddress: String
    let displayName: String
    let kind: QwenBridgePortConflictKind

    func releaseCommand(
        fileExists: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) -> String? {
        switch kind {
        case .tailscale:
            return QwenBridgePortInspector.preferredTailscaleResetCommand(fileExists: fileExists)
        case .generic:
            return nil
        }
    }

    func fallbackChineseMessage() -> String {
        let pidTag = pid.map { "（PID \($0)）" } ?? ""
        switch kind {
        case .tailscale:
            return "本机 443 端口已被 \(displayName)\(pidTag) 占用，可在终端运行 tailscale serve reset 释放后再试。"
        case .generic:
            return "本机 443 端口已被 \(displayName)\(pidTag) 占用，请先停止该服务后再试。"
        }
    }

    func encodedHelperError() -> String {
        let safeName = QwenBridgePortInspector.sanitizeWireField(displayName)
        let pidStr = pid.map(String.init) ?? ""
        return "\(Self.wirePrefix)kind:\(kind.rawValue)|name:\(safeName)|pid:\(pidStr)|\(fallbackChineseMessage())"
    }

    static func decodeHelperError(_ raw: String) -> QwenBridgePortConflict? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix(wirePrefix) else { return nil }
        let body = String(trimmed.dropFirst(wirePrefix.count))
        let parts = body.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 3 else { return nil }

        var kind: QwenBridgePortConflictKind = .generic
        var name = ""
        var pid: Int32?
        for token in parts.prefix(3) {
            if token.hasPrefix("kind:") {
                kind = QwenBridgePortConflictKind(rawValue: String(token.dropFirst(5))) ?? .generic
            } else if token.hasPrefix("name:") {
                name = String(token.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
            } else if token.hasPrefix("pid:") {
                let rawPID = String(token.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
                if let v = Int32(rawPID), v > 0 { pid = v }
            }
        }
        guard !name.isEmpty else { return nil }
        return QwenBridgePortConflict(
            pid: pid,
            rawProcessName: name,
            executablePath: "",
            bindAddress: "*:443",
            displayName: name,
            kind: kind
        )
    }
}

enum QwenBridgePortInspector {
    static func preferredTailscaleResetCommand(
        fileExists: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) -> String {
        if fileExists("/usr/local/bin/tailscale") || fileExists("/opt/homebrew/bin/tailscale") {
            return "tailscale serve reset"
        }
        if fileExists("/Applications/Tailscale.app/Contents/MacOS/Tailscale") {
            return "/Applications/Tailscale.app/Contents/MacOS/Tailscale serve reset"
        }
        return "tailscale serve reset"
    }

    static func sanitizeWireField(_ value: String) -> String {
        value
            .replacingOccurrences(of: "|", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isOwnQwenBridgeProcess(rawName: String, executablePath: String) -> Bool {
        let lowerName = rawName.lowercased()
        let lowerPath = executablePath.lowercased()
        let canonical = QwenBridgeConstants.helperInstallPath.lowercased()
        if !lowerPath.isEmpty {
            return lowerPath == canonical || lowerPath.hasSuffix("/macqwenbridgehelper")
        }
        return lowerName == "macqwenbridgehelper" || lowerName.hasPrefix("macqwenbr")
    }

    /// Returns true when a listener host conflicts with QwenBridge's 127.0.0.1:443 / [::1]:443 binds.
    /// Specific non-loopback interface binds (e.g. Tailnet 100.64.x.y or LAN 192.168.x.y) do not conflict.
    static func hostConflictsWithLoopback(_ rawHost: String) -> Bool {
        var host = rawHost.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if host.hasPrefix("[") && host.hasSuffix("]") && host.count >= 2 {
            host = String(host.dropFirst().dropLast())
        }
        if let pct = host.firstIndex(of: "%") {
            host = String(host[..<pct])
        }
        switch host {
        case "*", "0.0.0.0", "::", "127.0.0.1", "::1", "localhost":
            return true
        default:
            return false
        }
    }

    /// Parses an `lsof -nP -F n` endpoint such as `*:443`, `127.0.0.1:443`, `[::1]:443`, or `100.64.1.2:443`.
    static func lsofEndpointConflictsWithLoopback443(_ endpoint: String) -> Bool {
        let trimmed = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("->"),
              let lastColon = trimmed.lastIndex(of: ":") else { return false }
        let port = String(trimmed[trimmed.index(after: lastColon)...])
        guard port == "443" else { return false }
        let host = String(trimmed[..<lastColon])
        return hostConflictsWithLoopback(host)
    }

    /// Parses a macOS `netstat -anv` Local Address such as `*.443`, `127.0.0.1.443`, `::1.443`, or `100.64.1.2.443`.
    static func netstatLocalAddrConflictsWithLoopback443(_ localAddr: String) -> Bool {
        let trimmed = localAddr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastDot = trimmed.lastIndex(of: ".") else { return false }
        let port = String(trimmed[trimmed.index(after: lastDot)...])
        guard port == "443" else { return false }
        let host = String(trimmed[..<lastDot])
        return hostConflictsWithLoopback(host)
    }

    static func friendlyServiceInfo(
        rawProcessName: String,
        executablePath: String
    ) -> (displayName: String, kind: QwenBridgePortConflictKind) {
        let rawTrim = rawProcessName.trimmingCharacters(in: .whitespacesAndNewlines)
        let pathTrim = executablePath.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawLower = rawTrim.lowercased()
        let pathLower = pathTrim.lowercased()
        let baseName = pathTrim.isEmpty ? rawTrim : (pathTrim as NSString).lastPathComponent
        let baseLower = baseName.lowercased()
        let combined = "\(rawLower) \(pathLower)"

        if combined.contains("tailscale") || rawLower == "io.tailsc" || rawLower.hasPrefix("io.tailscale") {
            return ("Tailscale", .tailscale)
        }
        if combined.contains("orbstack") {
            return ("OrbStack", .generic)
        }
        if combined.contains("docker") || rawLower == "com.docke" || rawLower.hasPrefix("com.docker") {
            return ("Docker", .generic)
        }
        if baseLower == "nginx" || pathLower.contains("/nginx") || rawLower == "nginx" {
            return ("Nginx", .generic)
        }
        if baseLower == "httpd" || pathLower.contains("/httpd") || rawLower == "httpd" {
            return ("Apache (httpd)", .generic)
        }
        if baseLower == "caddy" || pathLower.contains("/caddy") || rawLower == "caddy" {
            return ("Caddy", .generic)
        }
        if baseLower == "traefik" || rawLower == "traefik" {
            return ("Traefik", .generic)
        }
        if baseLower == "haproxy" || rawLower == "haproxy" {
            return ("HAProxy", .generic)
        }
        if combined.contains("proxyman") {
            return ("Proxyman", .generic)
        }
        if combined.contains("charles") {
            return ("Charles", .generic)
        }
        if baseLower == "mitmproxy" || baseLower == "mitmdump" || baseLower == "mitmweb" || rawLower.hasPrefix("mitmprox") {
            return ("mitmproxy", .generic)
        }
        if combined.contains("surge") {
            return ("Surge", .generic)
        }
        if combined.contains("clash") || baseLower == "mihomo" || rawLower == "mihomo" {
            return ("Clash / Mihomo", .generic)
        }
        if combined.contains("sing-box") {
            return ("sing-box", .generic)
        }

        if let appName = extractAppBundleName(from: pathTrim) {
            return (appName, .generic)
        }
        if !baseName.isEmpty {
            return (baseName, .generic)
        }
        return (rawTrim.isEmpty ? "Unknown" : rawTrim, .generic)
    }

    private static func extractAppBundleName(from path: String) -> String? {
        guard let range = path.range(of: ".app/") else { return nil }
        let appPath = String(path[..<range.lowerBound])
        let name = (appPath as NSString).lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    /// Parses `lsof -nP -F pcn -iTCP:443 -sTCP:LISTEN` field output.
    static func parseLsofFieldOutput(
        _ output: String,
        resolveExecutable: (Int32) -> String = { resolveProcessExecutablePath(pid: $0) }
    ) -> QwenBridgePortConflict? {
        var currentPID: Int32?
        var currentCmd = ""
        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .newlines)
            guard let tag = line.first else { continue }
            let value = String(line.dropFirst())
            switch tag {
            case "p":
                currentPID = Int32(value.trimmingCharacters(in: .whitespaces))
                currentCmd = ""
            case "c":
                currentCmd = value.trimmingCharacters(in: .whitespaces)
            case "n":
                guard lsofEndpointConflictsWithLoopback443(value) else { continue }
                let execPath = currentPID.map { resolveExecutable($0) } ?? ""
                if isOwnQwenBridgeProcess(rawName: currentCmd, executablePath: execPath) {
                    continue
                }
                let info = friendlyServiceInfo(rawProcessName: currentCmd, executablePath: execPath)
                return QwenBridgePortConflict(
                    pid: currentPID,
                    rawProcessName: currentCmd,
                    executablePath: execPath,
                    bindAddress: value,
                    displayName: info.displayName,
                    kind: info.kind
                )
            default:
                continue
            }
        }
        return nil
    }

    /// Parses macOS `netstat -anv -p tcp` output (works without root even for root-owned listeners).
    /// Supports both macOS 14+ `process:pid` columns (including spaces/parens in names) and macOS 13 numeric `pid` columns.
    static func parseNetstatOutput(
        _ output: String,
        resolveExecutable: (Int32) -> String = { resolveProcessExecutablePath(pid: $0) }
    ) -> QwenBridgePortConflict? {
        let lines = output.components(separatedBy: .newlines)
        var hasProcessPIDColumn = true
        var processOffsetFromState: Int?
        var legacyPIDOffsetFromState: Int?

        for line in lines {
            if line.contains("(state)") {
                let headerTokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
                if let stateIdx = headerTokens.firstIndex(of: "(state)") {
                    if let procIdx = headerTokens.firstIndex(of: "process:pid"), procIdx > stateIdx {
                        hasProcessPIDColumn = true
                        processOffsetFromState = procIdx - stateIdx
                    } else if let pidIdx = headerTokens.firstIndex(of: "pid"), pidIdx > stateIdx {
                        hasProcessPIDColumn = false
                        legacyPIDOffsetFromState = pidIdx - stateIdx
                    }
                }
                break
            }
        }

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
            guard tokens.count >= 8 else { continue }
            guard tokens[0].hasPrefix("tcp"), tokens[5] == "LISTEN" else { continue }
            let localAddr = tokens[3]
            guard netstatLocalAddrConflictsWithLoopback443(localAddr) else { continue }

            var parsedPID: Int32?
            var rawProc = ""

            if hasProcessPIDColumn {
                var idx: Int
                if let offset = processOffsetFromState {
                    idx = 5 + offset
                } else {
                    idx = 6
                    // Skip leading numeric byte/window counters (rxbytes, txbytes, rhiwat, shiwat).
                    while idx < tokens.count && tokens[idx].allSatisfy(\.isNumber) {
                        idx += 1
                    }
                }
                var nameParts: [String] = []
                while idx < tokens.count {
                    let tok = tokens[idx]
                    if let colon = tok.lastIndex(of: ":") {
                        let pidPart = String(tok[tok.index(after: colon)...])
                        if !pidPart.isEmpty && pidPart.allSatisfy(\.isNumber), let v = Int32(pidPart), v > 0 {
                            let prefix = String(tok[..<colon])
                            if !prefix.isEmpty { nameParts.append(prefix) }
                            parsedPID = v
                            rawProc = nameParts.joined(separator: " ")
                            break
                        }
                    }
                    nameParts.append(tok)
                    idx += 1
                }
            } else if let offset = legacyPIDOffsetFromState {
                let pidIdx = 5 + offset
                if pidIdx < tokens.count, let v = Int32(tokens[pidIdx]), v > 0 {
                    parsedPID = v
                }
            }

            let execPath = parsedPID.map { resolveExecutable($0) } ?? ""
            if isOwnQwenBridgeProcess(rawName: rawProc, executablePath: execPath) {
                continue
            }
            let info = friendlyServiceInfo(rawProcessName: rawProc, executablePath: execPath)
            return QwenBridgePortConflict(
                pid: parsedPID,
                rawProcessName: rawProc,
                executablePath: execPath,
                bindAddress: localAddr,
                displayName: info.displayName,
                kind: info.kind
            )
        }
        return nil
    }

    static func resolveProcessExecutablePath(pid: Int32) -> String {
        guard pid > 0 else { return "" }
        let (code, out) = runReadOnlyCommand("/bin/ps", ["-ww", "-p", String(pid), "-o", "comm="])
        guard code == 0 else { return "" }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Detects a live loopback/wildcard TCP:443 listener conflict.
    /// Uses `lsof -F pcn` first (authoritative under root), falling back to `netstat -anv -p tcp`
    /// so non-root callers (like the MacOverseas UI pre-flight) can also detect root-owned listeners.
    static func detectLivePort443Conflict() -> QwenBridgePortConflict? {
        let (_, lsofOut) = runReadOnlyCommand("/usr/sbin/lsof", ["-nP", "-F", "pcn", "-iTCP:443", "-sTCP:LISTEN"])
        if let conflict = parseLsofFieldOutput(lsofOut) {
            return conflict
        }
        let (_, netstatOut) = runReadOnlyCommand("/usr/sbin/netstat", ["-anv", "-p", "tcp"])
        if let conflict = parseNetstatOutput(netstatOut) {
            return conflict
        }
        return nil
    }

    private static func runReadOnlyCommand(_ executable: String, _ args: [String]) -> (Int32, String) {
        let proc = Process()
        let pipe = Pipe()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return (proc.terminationStatus, String(decoding: data, as: UTF8.self))
        } catch {
            return (1, "")
        }
    }
}
