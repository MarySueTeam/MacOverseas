import AppKit
import ApplicationServices
import Foundation

enum AITargetID: String, CaseIterable, Equatable, Hashable {
    // Desktop AI apps (detected dynamically & deduplicated by canonical .app path)
    case antigravity
    case chatgptDesktop
    case claudeDesktop
    case cursor
    case t3Code
    case deepseekDesktop
    case kimiDesktop
    case minimaxDesktop
    case doubaoDesktop
    case yuanbaoDesktop
    case qwenDesktop
    case chatglmDesktop
    case codexDesktop
    case windsurf
    case trae
    case cherryStudio
    case chatbox
    case customDesktop

    // Web AI platforms (always available)
    case geminiWeb
    case deepseekWeb
    case chatgptWeb
    case claudeWeb
    case kimiWeb
    case minimaxWeb
    case doubaoWeb
    case yuanbaoWeb
    case qwenWeb
    case chatglmWeb
    case grokWeb
    case perplexityWeb

    var isDesktop: Bool {
        switch self {
        case .antigravity, .chatgptDesktop, .claudeDesktop, .cursor, .t3Code,
             .deepseekDesktop, .kimiDesktop, .minimaxDesktop, .doubaoDesktop,
             .yuanbaoDesktop, .qwenDesktop, .chatglmDesktop, .codexDesktop,
             .windsurf, .trae, .cherryStudio, .chatbox, .customDesktop:
            return true
        case .geminiWeb, .deepseekWeb, .chatgptWeb, .claudeWeb, .kimiWeb, .minimaxWeb,
             .doubaoWeb, .yuanbaoWeb, .qwenWeb, .chatglmWeb, .grokWeb, .perplexityWeb:
            return false
        }
    }
}

struct ResolvedAITarget: Equatable {
    let id: AITargetID
    let displayName: String
    let shortLabel: String
    let isDesktop: Bool
    let appURL: URL?
    let registeredSchemes: Set<String>
    let webBaseURL: URL?
    let supportsAutoPrefill: Bool
    let canReadLocalFile: Bool
    let symbolName: String

    var menuTitle: String {
        if supportsAutoPrefill {
            return L("\(displayName) · 自动填入", ja: "\(displayName) · 自動入力", en: "\(displayName) · Auto-fill")
        }
        return L("\(displayName) · 打开后 ⌘V", ja: "\(displayName) · 起動後に ⌘V", en: "\(displayName) · ⌘V after launch")
    }

    var buttonToolTip: String {
        if supportsAutoPrefill {
            return L("打开 \(displayName) 并自动填入指令（完整指令也会同步复制到剪贴板）", ja: "\(displayName) を開いてプロンプトを自動入力（全文もクリップボードへコピー済み）", en: "Open \(displayName) and auto-fill the prompt (full text is also copied to clipboard)")
        }
        return L("打开 \(displayName)（指令已复制到剪贴板，打开后直接按 ⌘V 粘贴）", ja: "\(displayName) を開く（クリップボードへコピー済み・起動後に ⌘V で貼り付け）", en: "Open \(displayName) (prompt copied to clipboard — press ⌘V to paste)")
    }
}

struct DesktopAppCandidate {
    let id: AITargetID
    let displayName: String
    let shortLabel: String
    let fixedPaths: [String]
    let bundleIDs: [String]
    let prefillScheme: String?
    let canReadLocalFile: Bool
    let symbolName: String
}

enum AIAssistantCatalog {
    static var desktopCandidates: [DesktopAppCandidate] {
        [
        DesktopAppCandidate(
            id: .antigravity,
            displayName: L("反重力 (Antigravity)", ja: "Antigravity", en: "Antigravity"),
            shortLabel: L("反重力", ja: "Antigravity", en: "Antigravity"),
            fixedPaths: ["/Applications/Antigravity.app", "~/Applications/Antigravity.app"],
            bundleIDs: ["com.google.antigravity"],
            prefillScheme: "antigravity",
            canReadLocalFile: true,
            symbolName: "sparkles"
        ),
        DesktopAppCandidate(
            id: .chatgptDesktop,
            displayName: "ChatGPT",
            shortLabel: "ChatGPT",
            fixedPaths: ["/Applications/ChatGPT.app", "~/Applications/ChatGPT.app"],
            // OpenAI unified ChatGPT & Codex macOS desktop under com.openai.codex;
            // its codex:// handler does not reliably prefill new prompts, so use clipboard / opt-in auto-paste.
            bundleIDs: ["com.openai.chat", "com.openai.codex"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "bubble.left.and.text.bubble.right"
        ),
        DesktopAppCandidate(
            id: .claudeDesktop,
            displayName: "Claude",
            shortLabel: "Claude",
            fixedPaths: ["/Applications/Claude.app", "~/Applications/Claude.app"],
            bundleIDs: ["com.anthropic.claudefordesktop"],
            prefillScheme: "claude",
            canReadLocalFile: false,
            symbolName: "sun.max"
        ),
        DesktopAppCandidate(
            id: .cursor,
            displayName: "Cursor",
            shortLabel: "Cursor",
            fixedPaths: ["/Applications/Cursor.app", "~/Applications/Cursor.app"],
            bundleIDs: ["com.todesktop.230313mzl4w4u92"],
            prefillScheme: "cursor",
            canReadLocalFile: true,
            symbolName: "cursorarrow.rays"
        ),
        DesktopAppCandidate(
            id: .t3Code,
            displayName: "T3 Code",
            shortLabel: "T3 Code",
            fixedPaths: [
                "/Applications/T3 Code.app",
                "/Applications/T3 Code (Beta).app",
                "~/Applications/T3 Code.app",
                "~/Applications/T3 Code (Beta).app",
            ],
            bundleIDs: ["com.t3tools.t3code"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "terminal"
        ),
        DesktopAppCandidate(
            id: .deepseekDesktop,
            displayName: L("DeepSeek 桌面版", ja: "DeepSeek デスクトップ", en: "DeepSeek Desktop"),
            shortLabel: "DeepSeek",
            fixedPaths: [
                "/Applications/DeepSeek.app",
                "/Applications/DeepSeek Harness.app",
                "~/Applications/DeepSeek.app",
            ],
            bundleIDs: ["com.deepseek.chat", "com.deepseek.dsh"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "sparkle.magnifyingglass"
        ),
        DesktopAppCandidate(
            id: .kimiDesktop,
            displayName: L("Kimi 桌面版", ja: "Kimi デスクトップ", en: "Kimi Desktop"),
            shortLabel: "Kimi",
            fixedPaths: [
                "/Applications/Kimi.app",
                "/Applications/Kimi Code.app",
                "~/Applications/Kimi.app",
            ],
            bundleIDs: ["com.moonshot.kimi", "com.kimi.code.desktop"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "moon.stars"
        ),
        DesktopAppCandidate(
            id: .minimaxDesktop,
            displayName: L("MiniMax 桌面版", ja: "MiniMax デスクトップ", en: "MiniMax Desktop"),
            shortLabel: "MiniMax",
            fixedPaths: [
                "/Applications/MiniMax.app",
                "/Applications/MiniMax Code.app",
                "/Applications/MiniMax Agent.app",
                "~/Applications/MiniMax.app",
            ],
            bundleIDs: ["com.minimax.agent.cn", "com.minimax.chat", "com.minimax.code"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "waveform"
        ),
        DesktopAppCandidate(
            id: .doubaoDesktop,
            displayName: L("豆包桌面版", ja: "Doubao デスクトップ", en: "Doubao Desktop"),
            shortLabel: L("豆包", ja: "Doubao", en: "Doubao"),
            fixedPaths: [
                "/Applications/Doubao.app",
                "/Applications/豆包.app",
                "/Applications/DoubaoWork.app",
                "~/Applications/Doubao.app",
            ],
            bundleIDs: ["com.bytedance.doubao", "com.work.pc.doubao"],
            prefillScheme: nil,
            canReadLocalFile: false,
            symbolName: "message"
        ),
        DesktopAppCandidate(
            id: .yuanbaoDesktop,
            displayName: L("腾讯元宝", ja: "Tencent Yuanbao", en: "Tencent Yuanbao"),
            shortLabel: L("腾讯元宝", ja: "Yuanbao", en: "Yuanbao"),
            fixedPaths: [
                "/Applications/元宝.app",
                "/Applications/腾讯元宝.app",
                "/Applications/Yuanbao.app",
                "~/Applications/元宝.app",
            ],
            bundleIDs: ["com.tencent.yuanbao", "com.tencent.hunyuan"],
            prefillScheme: nil,
            canReadLocalFile: false,
            symbolName: "bubble.left"
        ),
        DesktopAppCandidate(
            id: .qwenDesktop,
            displayName: L("通义千问", ja: "Qwen", en: "Qwen"),
            shortLabel: L("通义千问", ja: "Qwen", en: "Qwen"),
            fixedPaths: [
                "/Applications/通义.app",
                "/Applications/通义千问.app",
                "/Applications/Qwen.app",
                "/Applications/Qwen Chat.app",
                "~/Applications/Qwen.app",
            ],
            bundleIDs: ["com.alibaba.tongyi", "com.aliyun.tongyi", "ai.qwen.chat"],
            prefillScheme: nil,
            canReadLocalFile: false,
            symbolName: "bubble.left"
        ),
        DesktopAppCandidate(
            id: .chatglmDesktop,
            displayName: L("智谱清言", ja: "ChatGLM", en: "ChatGLM"),
            shortLabel: L("智谱清言", ja: "ChatGLM", en: "ChatGLM"),
            fixedPaths: [
                "/Applications/智谱清言.app",
                "/Applications/ChatGLM.app",
                "~/Applications/ChatGLM.app",
            ],
            bundleIDs: ["com.zhipu.chatglm"],
            prefillScheme: nil,
            canReadLocalFile: false,
            symbolName: "bubble.left"
        ),
        DesktopAppCandidate(
            id: .codexDesktop,
            displayName: "Codex",
            shortLabel: "Codex",
            fixedPaths: ["/Applications/Codex.app", "~/Applications/Codex.app"],
            bundleIDs: ["com.openai.codex"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "chevron.left.forwardslash.chevron.right"
        ),
        DesktopAppCandidate(
            id: .windsurf,
            displayName: "Windsurf",
            shortLabel: "Windsurf",
            fixedPaths: ["/Applications/Windsurf.app", "~/Applications/Windsurf.app"],
            bundleIDs: ["com.exafunction.windsurf"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "wind"
        ),
        DesktopAppCandidate(
            id: .trae,
            displayName: "Trae",
            shortLabel: "Trae",
            fixedPaths: ["/Applications/Trae.app", "~/Applications/Trae.app"],
            bundleIDs: ["com.trae.app", "com.bytedance.trae"],
            prefillScheme: nil,
            canReadLocalFile: true,
            symbolName: "cube"
        ),
        DesktopAppCandidate(
            id: .cherryStudio,
            displayName: "Cherry Studio",
            shortLabel: "Cherry Studio",
            fixedPaths: ["/Applications/Cherry Studio.app", "~/Applications/Cherry Studio.app"],
            bundleIDs: ["com.kangfenmao.CherryStudio"],
            prefillScheme: nil,
            canReadLocalFile: false,
            symbolName: "bubble.left"
        ),
        DesktopAppCandidate(
            id: .chatbox,
            displayName: "Chatbox",
            shortLabel: "Chatbox",
            fixedPaths: ["/Applications/Chatbox.app", "~/Applications/Chatbox.app"],
            bundleIDs: ["xyz.chatboxapp.app"],
            prefillScheme: nil,
            canReadLocalFile: false,
            symbolName: "bubble.left"
        ),
        ]
    }

    static var webTargets: [ResolvedAITarget] {
        let all: [ResolvedAITarget] = [
        ResolvedAITarget(
            id: .geminiWeb,
            displayName: L("Gemini 网页版", ja: "Gemini Web", en: "Gemini Web"),
            shortLabel: "Gemini",
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://gemini.google.com/app"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "sparkles"
        ),
        ResolvedAITarget(
            id: .deepseekWeb,
            displayName: L("DeepSeek 网页版", ja: "DeepSeek Web", en: "DeepSeek Web"),
            shortLabel: "DeepSeek",
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://chat.deepseek.com/"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .chatgptWeb,
            displayName: L("ChatGPT 网页版", ja: "ChatGPT Web", en: "ChatGPT Web"),
            shortLabel: L("ChatGPT 网页", ja: "ChatGPT Web", en: "ChatGPT Web"),
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://chatgpt.com/"),
            supportsAutoPrefill: true,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .claudeWeb,
            displayName: L("Claude 网页版", ja: "Claude Web", en: "Claude Web"),
            shortLabel: L("Claude 网页", ja: "Claude Web", en: "Claude Web"),
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://claude.ai/new"),
            supportsAutoPrefill: true,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .kimiWeb,
            displayName: L("Kimi 网页版", ja: "Kimi Web", en: "Kimi Web"),
            shortLabel: "Kimi",
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://www.kimi.com/"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .minimaxWeb,
            displayName: L("MiniMax 网页版", ja: "MiniMax Web", en: "MiniMax Web"),
            shortLabel: "MiniMax",
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://chat.minimax.io/"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .doubaoWeb,
            displayName: L("豆包 网页版", ja: "Doubao Web", en: "Doubao Web"),
            shortLabel: L("豆包", ja: "Doubao", en: "Doubao"),
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://www.doubao.com/chat/"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .yuanbaoWeb,
            displayName: L("腾讯元宝 网页版", ja: "Yuanbao Web", en: "Yuanbao Web"),
            shortLabel: L("腾讯元宝", ja: "Yuanbao", en: "Yuanbao"),
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://yuanbao.tencent.com/"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .qwenWeb,
            displayName: L("通义千问 网页版", ja: "Qwen Web", en: "Qwen Web"),
            shortLabel: L("通义千问", ja: "Qwen", en: "Qwen"),
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://chat.qwen.ai/"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .chatglmWeb,
            displayName: L("智谱清言 网页版", ja: "ChatGLM Web", en: "ChatGLM Web"),
            shortLabel: L("智谱清言", ja: "ChatGLM", en: "ChatGLM"),
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://chatglm.cn/"),
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .grokWeb,
            displayName: L("Grok 网页版", ja: "Grok Web", en: "Grok Web"),
            shortLabel: "Grok",
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://grok.com/"),
            supportsAutoPrefill: true,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ResolvedAITarget(
            id: .perplexityWeb,
            displayName: "Perplexity",
            shortLabel: "Perplexity",
            isDesktop: false,
            appURL: nil,
            registeredSchemes: [],
            webBaseURL: URL(string: "https://www.perplexity.ai/search"),
            supportsAutoPrefill: true,
            canReadLocalFile: false,
            symbolName: "globe"
        ),
        ]
        guard AppLanguageManager.current != .zhHans else { return all }
        let globalOrder: [AITargetID] = [
            .chatgptWeb, .claudeWeb, .geminiWeb, .grokWeb, .perplexityWeb,
            .deepseekWeb, .qwenWeb, .kimiWeb, .minimaxWeb, .doubaoWeb, .yuanbaoWeb, .chatglmWeb,
        ]
        let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        return globalOrder.compactMap { byID[$0] }
    }

    static func customDesktopTarget(appPath: String?) -> ResolvedAITarget? {
        guard let appPath, !appPath.isEmpty, FileManager.default.fileExists(atPath: appPath) else {
            return nil
        }
        let url = URL(fileURLWithPath: appPath)
        let name = url.deletingPathExtension().lastPathComponent
        return ResolvedAITarget(
            id: .customDesktop,
            displayName: name,
            shortLabel: name,
            isDesktop: true,
            appURL: url,
            registeredSchemes: readRegisteredURLSchemes(appURL: url),
            webBaseURL: nil,
            supportsAutoPrefill: false,
            canReadLocalFile: false,
            symbolName: "app"
        )
    }

    static func discoverDesktopTargets(
        fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) },
        bundleLocator: (String) -> URL? = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) },
        schemesReader: (URL) -> Set<String> = readRegisteredURLSchemes(appURL:)
    ) -> [ResolvedAITarget] {
        var seenCanonicalPaths = Set<String>()
        var results: [ResolvedAITarget] = []

        for candidate in desktopCandidates {
            var matchedURL: URL?
            for rawPath in candidate.fixedPaths {
                let expanded = (rawPath as NSString).expandingTildeInPath
                if fileExists(expanded) {
                    matchedURL = URL(fileURLWithPath: expanded)
                    break
                }
            }
            if matchedURL == nil {
                for bid in candidate.bundleIDs {
                    if let url = bundleLocator(bid), fileExists(url.path) {
                        matchedURL = url
                        break
                    }
                }
            }
            guard let url = matchedURL else { continue }
            let canonical = url.resolvingSymlinksInPath().standardizedFileURL.path
            // Prevent duplicate entries when two candidates map to the same .app
            // (e.g. ChatGPT.app carrying bundle ID com.openai.codex).
            guard !seenCanonicalPaths.contains(canonical) else { continue }
            seenCanonicalPaths.insert(canonical)

            let schemes = schemesReader(url)
            let canPrefill = candidate.prefillScheme.map { schemes.contains($0.lowercased()) } ?? false
            results.append(
                ResolvedAITarget(
                    id: candidate.id,
                    displayName: candidate.displayName,
                    shortLabel: candidate.shortLabel,
                    isDesktop: true,
                    appURL: url,
                    registeredSchemes: schemes,
                    webBaseURL: nil,
                    supportsAutoPrefill: canPrefill,
                    canReadLocalFile: candidate.canReadLocalFile,
                    symbolName: candidate.symbolName
                )
            )
        }
        return results
    }

    static func resolveTarget(
        id: AITargetID,
        desktopTargets: [ResolvedAITarget]? = nil
    ) -> ResolvedAITarget? {
        if id.isDesktop {
            let list = desktopTargets ?? discoverDesktopTargets()
            return list.first(where: { $0.id == id })
        }
        return webTargets.first(where: { $0.id == id })
    }

    static func readRegisteredURLSchemes(appURL: URL) -> Set<String> {
        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plistURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let urlTypes = plist["CFBundleURLTypes"] as? [[String: Any]] else {
            return []
        }
        var out = Set<String>()
        for entry in urlTypes {
            if let schemes = entry["CFBundleURLSchemes"] as? [String] {
                for s in schemes {
                    let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if !trimmed.isEmpty { out.insert(trimmed) }
                }
            }
        }
        return out
    }
}

enum AIHandoffPayloadBuilder {
    /// Universal safe cap for encoded URLs across macOS LaunchServices, Electron deep links,
    /// Cursor (~8 KB limit), and web CDNs / proxies (avoiding 414 URI Too Long).
    static let maxEncodedURLLength = 6000

    private static let rfc3986Unreserved: CharacterSet = {
        var set = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return set
    }()

    /// Strictly encodes query values including &, +, =, #, spaces, newlines, and UTF-8 bytes.
    static func encodeQueryValue(_ raw: String) -> String {
        raw.addingPercentEncoding(withAllowedCharacters: rfc3986Unreserved) ?? ""
    }

    /// Saves the full sanitized prompt locally (0600, atomic POSIX creation) so local AI agents can read the complete text
    /// even when a batch prompt exceeds safe OS deep-link URL length.
    @discardableResult
    static func writePromptCache(_ fullPrompt: String) -> String? {
        let base = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Caches/MacOverseas")
        let fm = FileManager.default
        do {
            try fm.createDirectory(atPath: base, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            _ = chmod(base, 0o700)
            let filePath = (base as NSString).appendingPathComponent("ai-handoff-latest.md")
            let tmpPath = (base as NSString).appendingPathComponent(".ai-handoff-\(UUID().uuidString).tmp")
            let data = Data(fullPrompt.utf8)
            let fd = open(tmpPath, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
            guard fd >= 0 else { return nil }
            var ok = false
            data.withUnsafeBytes { rawBuf in
                guard let basePtr = rawBuf.baseAddress else { ok = true; return }
                var written = 0
                while written < rawBuf.count {
                    let n = Darwin.write(fd, basePtr.advanced(by: written), rawBuf.count - written)
                    if n < 0 {
                        if errno == EINTR { continue }
                        return
                    }
                    written += n
                }
                ok = true
            }
            _ = fchmod(fd, 0o600)
            _ = fsync(fd)
            _ = close(fd)
            guard ok, rename(tmpPath, filePath) == 0 else {
                _ = unlink(tmpPath)
                return nil
            }
            _ = chmod(filePath, 0o600)
            return filePath
        } catch {
            return nil
        }
    }

    /// Replaces the user's expanded `/Users/<username>` prefix with `~` before embedding local cache paths
    /// in AI handoff deep links, preventing local macOS username disclosure to cloud backends.
    static func redactedDisplayPath(_ rawPath: String) -> String {
        let home = NSHomeDirectory()
        if rawPath == home { return "~" }
        let prefix = home.hasSuffix("/") ? home : (home + "/")
        if rawPath.hasPrefix(prefix) {
            return "~/" + rawPath.dropFirst(prefix.count)
        }
        return rawPath
    }

    static func buildLaunchURL(
        for target: ResolvedAITarget,
        fullPrompt: String,
        compactPrompt: String,
        cachedPromptPath: String?
    ) -> URL? {
        guard let prefix = prefillURLPrefix(for: target) else {
            return target.webBaseURL
        }

        let budget = max(800, maxEncodedURLLength - prefix.count)
        let fullEncoded = encodeQueryValue(fullPrompt)
        if fullEncoded.count <= budget {
            return URL(string: prefix + fullEncoded)
        }

        // Full prompt exceeds safe URL length:
        // - Local agents that can read files receive a short high-signal prompt pointing to the saved file
        //   (plus clipboard backup).
        // - Cloud / web chats receive the compact self-contained prompt trimmed strictly to fit the URL budget.
        let fallbackText: String
        if target.canReadLocalFile, let rawPath = cachedPromptPath, !rawPath.isEmpty {
            let path = redactedDisplayPath(rawPath)
            fallbackText = L(
                """
                请帮我在这台 Mac 上完成「Mac解锁助手」检测出的全部待办。完整脱敏体检报告与规则清单已保存在：
                \(path)
                （同时已复制到剪贴板）

                请你先只读读取上面这个文件，核实本机现状后再一步步带我完成：
                \(compactPrompt)
                """,
                ja: """
                この Mac で「MacOverseas」が検出した残りの手順をすべて完了させてください。完全版の匿名化診断レポートとルール一覧は次のファイルに保存されています：
                \(path)
                （クリップボードにもコピー済みです）

                まず上記のファイルを読み取り専用で確認し、現状を確認してから一つずつ案内してください：
                \(compactPrompt)
                """,
                en: """
                Please help me finish all pending items detected by MacOverseas on this Mac. The full sanitized diagnostic report and proxy rules are saved at:
                \(path)
                (Also copied to the clipboard.)

                Please read that file first (read-only), verify the current state, and guide me step by step:
                \(compactPrompt)
                """
            )
        } else {
            fallbackText = compactPrompt + L(
                "\n\n（注：剪贴板中已保存完整详细版与域名列表，如有需要我会 ⌘V 补充）",
                ja: "\n\n（注：詳細レポートとドメイン一覧の全文はクリップボードに保存済みです。必要なら ⌘V で補足します）",
                en: "\n\n(Note: the full report and domain list are in my clipboard — I can paste them with ⌘V if needed.)"
            )
        }

        let trimmed = trimToEncodedBudget(fallbackText, maxEncodedLength: budget)
        return URL(string: prefix + encodeQueryValue(trimmed))
    }

    private static func prefillURLPrefix(for target: ResolvedAITarget) -> String? {
        guard target.supportsAutoPrefill else { return nil }
        switch target.id {
        case .antigravity:
            return "antigravity://chat?prompt="
        case .claudeDesktop:
            return "claude://claude.ai/new?q="
        case .cursor:
            return "cursor://anysphere.cursor-deeplink/prompt?text="
        case .chatgptWeb:
            return "https://chatgpt.com/?q="
        case .claudeWeb:
            return "https://claude.ai/new?q="
        case .grokWeb:
            return "https://grok.com/?q="
        case .perplexityWeb:
            return "https://www.perplexity.ai/search?q="
        default:
            return nil
        }
    }

    static func trimToEncodedBudget(_ text: String, maxEncodedLength: Int) -> String {
        if encodeQueryValue(text).count <= maxEncodedLength { return text }
        let suffix = L("\n…（完整内容已复制在剪贴板）", ja: "\n…（全文はクリップボードにコピー済み）", en: "\n… (full text copied to clipboard)")
        let suffixLen = encodeQueryValue(suffix).count
        let targetLen = max(120, maxEncodedLength - suffixLen)
        var out = ""
        var used = 0
        for ch in text {
            let piece = encodeQueryValue(String(ch))
            if used + piece.count > targetLen { break }
            out.append(ch)
            used += piece.count
        }
        return out + suffix
    }
}

/// Optional standard macOS Accessibility helper for apps (like T3 Code, ChatGPT desktop, Gemini web)
/// that do not expose a native URL scheme to prefill prompts. Never sends Return/Enter — only ⌘V.
enum AutoPasteHelper {
    static var isAccessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    @discardableResult
    static func requestAccessibilityPrompt() -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func scheduleVerifiedPaste(
        expectedAppURL: URL?,
        delaySeconds: TimeInterval,
        retriesRemaining: Int = 8,
        onComplete: @escaping (Bool) -> Void
    ) {
        guard isAccessibilityGranted else {
            onComplete(false)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delaySeconds) {
            if let expected = expectedAppURL {
                let targetPath = expected.resolvingSymlinksInPath().standardizedFileURL.path
                let frontPath = NSWorkspace.shared.frontmostApplication?.bundleURL?
                    .resolvingSymlinksInPath().standardizedFileURL.path
                if frontPath != targetPath {
                    if retriesRemaining > 0 {
                        scheduleVerifiedPaste(
                            expectedAppURL: expected,
                            delaySeconds: 0.45,
                            retriesRemaining: retriesRemaining - 1,
                            onComplete: onComplete
                        )
                    } else {
                        onComplete(false)
                    }
                    return
                }
            }
            let sent = postCommandV()
            onComplete(sent)
        }
    }

    private static func postCommandV() -> Bool {
        guard let src = CGEventSource(stateID: .hidSystemState),
              let keyDown = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: false) else {
            return false
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cgSessionEventTap)
        keyUp.post(tap: .cgSessionEventTap)
        return true
    }
}

/// Non-activating system-level floating Liquid Glass HUD pill that stays visible above the target AI app
/// for 3.6 seconds so users always see crystal-clear confirmation without stealing keyboard focus.
final class FloatingPasteHUD {
    static let shared = FloatingPasteHUD()
    private var panel: NSPanel?
    private var dismissWork: DispatchWorkItem?
    private var generation = 0

    func show(message: String, symbol: String = "doc.on.clipboard.fill", tint: NSColor = .systemBlue) {
        #if LAUNCHPAD_TEST
        return
        #else
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.generation += 1
            let gen = self.generation
            self.dismissWork?.cancel()
            let font = NSFont.systemFont(ofSize: 13, weight: .medium)
            let textWidth = ceil((message as NSString).size(withAttributes: [.font: font]).width)
            let width = min(560, max(240, textWidth + 56))
            let height: CGFloat = 40

            let screen = NSScreen.main ?? NSScreen.screens.first
            let frame: NSRect
            if let vf = screen?.visibleFrame {
                frame = NSRect(x: vf.midX - width / 2, y: vf.maxY - height - 28, width: width, height: height)
            } else {
                frame = NSRect(x: 320, y: 720, width: width, height: height)
            }

            let hudPanel: NSPanel
            if let existing = self.panel {
                hudPanel = existing
            } else {
                hudPanel = NSPanel(
                    contentRect: frame,
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered,
                    defer: false
                )
                hudPanel.isFloatingPanel = true
                hudPanel.level = .statusBar
                hudPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
                hudPanel.ignoresMouseEvents = true
                hudPanel.isOpaque = false
                hudPanel.backgroundColor = .clear
                hudPanel.hasShadow = true
                hudPanel.animationBehavior = .none
                self.panel = hudPanel
            }

            let container = GlassSurfaceView(cornerRadius: height / 2, fallbackMaterial: .hudWindow)
            container.translatesAutoresizingMaskIntoConstraints = true
            container.frame = NSRect(origin: .zero, size: frame.size)

            let inner = FlippedView(frame: NSRect(origin: .zero, size: frame.size))
            let iconView = NSImageView(frame: NSRect(x: 16, y: 11, width: 18, height: 18))
            iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 13.5, weight: .semibold))
            iconView.contentTintColor = tint
            inner.addSubview(iconView)

            let label = NSTextField(labelWithString: message)
            label.font = font
            label.textColor = .labelColor
            label.lineBreakMode = .byTruncatingTail
            label.frame = NSRect(x: 40, y: 10, width: width - 54, height: 20)
            inner.addSubview(label)

            container.contentContainer.addSubview(inner)
            let replacing = hudPanel.isVisible
            hudPanel.contentView = container
            if !replacing {
                hudPanel.alphaValue = GlassMotion.enabled ? 0 : 1
                hudPanel.setFrame(GlassMotion.enabled ? frame.offsetBy(dx: 0, dy: 8) : frame, display: false)
            }
            hudPanel.orderFrontRegardless()
            if GlassMotion.enabled {
                if replacing { GlassMotion.enter(inner, scale: 1, drop: 3) }
                GlassMotion.animate(0.21) {
                    hudPanel.animator().setFrame(frame, display: true)
                    hudPanel.animator().alphaValue = 1
                }
            } else {
                hudPanel.setFrame(frame, display: true)
                hudPanel.alphaValue = 1
            }

            let work = DispatchWorkItem { [weak self, weak hudPanel] in
                guard let self, self.generation == gen, let hudPanel else { return }
                let finish = {
                    guard self.generation == gen else { return }
                    hudPanel.orderOut(nil)
                    if self.panel === hudPanel { self.panel = nil }
                }
                guard GlassMotion.enabled else { finish(); return }
                GlassMotion.animate(0.18, curve: .easeIn, changes: {
                    hudPanel.animator().setFrame(frame.offsetBy(dx: 0, dy: 5), display: true)
                    hudPanel.animator().alphaValue = 0
                }, completion: finish)
            }
            self.dismissWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6, execute: work)
        }
        #endif
    }
}
