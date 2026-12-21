import CommonCrypto
import Darwin
import Foundation
import IOKit
import Security
import SystemConfiguration

// MARK: - Core Enums & Models

enum DeviceRegionClass: Equatable {
    case chinaMainland(code: String)
    case spoofedByKext(code: String)
    case nativeOverseas(code: String)
    case unknown

    var displayLabel: String {
        switch self {
        case .chinaMainland(let code): return L("国行机型（\(code)）", ja: "中国本土モデル（\(code)）", en: "China Mainland (\(code))")
        case .spoofedByKext(let code): return L("已通过 kext 伪装（\(code)）", ja: "kext で偽装済み（\(code)）", en: "Spoofed via kext (\(code))")
        case .nativeOverseas(let code): return L("原生外版（\(code)）", ja: "非中国本土モデル（\(code)）", en: "Non-China Model (\(code))")
        case .unknown: return L("未能读取销售区码", ja: "販売地域コードを取得できません", en: "Unable to read region code")
        }
    }

    var shortBadge: String {
        switch self {
        case .chinaMainland(let code): return L("国行 \(code)", ja: "中国版 \(code)", en: "China \(code)")
        case .spoofedByKext(let code): return L("已伪装 \(code)", ja: "偽装済 \(code)", en: "Spoofed \(code)")
        case .nativeOverseas(let code): return L("外版 \(code)", ja: "グローバル \(code)", en: "Global \(code)")
        case .unknown: return L("未知区码", ja: "地域不明", en: "Unknown Region")
        }
    }

    var isChinaMainland: Bool {
        if case .chinaMainland = self { return true }
        return false
    }

    var isHardwareRegionReady: Bool {
        switch self {
        case .spoofedByKext, .nativeOverseas: return true
        case .chinaMainland, .unknown: return false
        }
    }
}

struct SIPStatusInfo: Equatable {
    let rawSummary: String
    let isEnabled: Bool
    let isCustom: Bool
    let kextSigningDisabled: Bool
}

enum ProxyModeKind: Equatable {
    case systemProxyOnly
    case tunActive
    case tunAndSystemProxy
    case directOrRouter

    var label: String {
        switch self {
        case .systemProxyOnly: return L("仅系统 HTTP/SOCKS 代理（未开 TUN）", ja: "システム HTTP/SOCKS プロキシのみ（TUN オフ）", en: "System HTTP/SOCKS Proxy Only (TUN Off)")
        case .tunActive: return L("已开启 TUN / 增强模式", ja: "TUN / 拡張モード有効", en: "TUN / Enhanced Mode Active")
        case .tunAndSystemProxy: return L("已开 TUN + 系统代理双开", ja: "TUN + システムプロキシ併用", en: "TUN + System Proxy Both Active")
        case .directOrRouter: return L("直连或旁路由透明网关", ja: "直接接続または透過ゲートウェイ", en: "Direct or Transparent Gateway")
        }
    }

    var shortLabel: String {
        switch self {
        case .systemProxyOnly: return L("仅系统代理", ja: "システムプロキシのみ", en: "System Proxy Only")
        case .tunActive: return L("TUN 正常", ja: "TUN 有効", en: "TUN Active")
        case .tunAndSystemProxy: return L("TUN + 系统代理双开", ja: "TUN + プロキシ併用", en: "TUN + System Proxy")
        case .directOrRouter: return L("直连 / 旁路由", ja: "直結 / ルーター", en: "Direct / Router")
        }
    }
}

enum ActiveTileGroupStatus: Equatable {
    case missing
    case chinaAutoNavi
    case international
    case unknown(sizeBytes: Int)

    var label: String {
        switch self {
        case .missing: return L("未生成瓦片配置", ja: "マップ設定未生成", en: "Tile Config Not Generated")
        case .chinaAutoNavi: return L("高德国内服", ja: "中国本土マップ（AutoNavi）", en: "China Maps (AutoNavi)")
        case .international: return L("国际服正常", ja: "海外版マップ正常", en: "International Maps OK")
        case .unknown(let sz): return L("已生成（\(sz)B）", ja: "生成済み（\(sz)B）", en: "Generated (\(sz)B)")
        }
    }
}

enum ProxyClientKind: String, CaseIterable, Equatable {
    case clashYAML = "clash_yaml"
    case clashScript = "clash_script"
    case surgeSGModule = "surge_sgmodule"
    case routerTransparent = "router"

    var shortName: String {
        switch self {
        case .clashYAML: return L("Clash 系列", ja: "Clash 系", en: "Clash Family")
        case .clashScript: return L("Clash 脚本(进阶)", ja: "Clash スクリプト（上級）", en: "Clash Script (Adv.)")
        case .surgeSGModule: return L("Surge / 小火箭", ja: "Surge / Shadowrocket", en: "Surge / Shadowrocket")
        case .routerTransparent: return L("软路由 / 旁路由", ja: "ソフトルーター / 透過GW", en: "Soft Router / Gateway")
        }
    }

    var fullName: String {
        switch self {
        case .clashYAML: return "Clash Verge / FlClash / Mihomo"
        case .clashScript: return L("Clash Verge Rev（自动脚本，适合进阶用户）", ja: "Clash Verge Rev（自動スクリプト・上級者向け）", en: "Clash Verge Rev (Auto Script, Advanced)")
        case .surgeSGModule: return "Surge Mac / Shadowrocket"
        case .routerTransparent: return L("软路由 / 旁路由透明网关", ja: "ソフトルーター / 透過ゲートウェイ", en: "Soft Router / Transparent Gateway")
        }
    }

    var whereToUseHint: String {
        switch self {
        case .clashYAML:
            return L(
                "不会用可直接点「让 AI 帮我改好」，或先切「全局模式」+ 开「TUN 模式」。手动改：打开 Clash Verge Rev / Mihomo Party → 订阅 → 编辑「全局扩展覆写配置」→ 务必把代码里的 PROXY 改成你订阅里真实存在的分组名（如「节点选择」），否则配置会加载失败；FlClash / ClashX 请仅复制规则行，sing-box / Hiddify / v2rayN 请直接让 AI 帮你改。",
                ja: "設定に自信がない場合は「AI にプロキシ設定を任せる」を使うか、まず「Global」+「TUN モード」を有効にしてください。手動編集：Clash Verge Rev / Mihomo Party → サブスクリプション → グローバル拡張上書き設定（Merge）を開き、コード内の PROXY を実際の海外グループ名に必ず置き換えてください（存在しない名前だと読み込みに失敗します）。FlClash / ClashX はルール行のみをコピーし、sing-box / Hiddify / v2rayN は AI への依頼をおすすめします。",
                en: "Not sure how to edit rules? Click \"Let AI Configure Proxy\" or switch to Global + TUN Mode first. Manual setup: open Clash Verge Rev / Mihomo Party → Profiles → Global Extend Config (Merge) → replace PROXY with an actual overseas proxy group from your profile (otherwise loading fails). For FlClash / ClashX, copy rule lines only; for sing-box / Hiddify / v2rayN, let AI configure it."
            )
        case .clashScript:
            return L(
                "进阶用法（仅限 Clash Verge Rev）：左侧「订阅」→ 编辑「全局扩展脚本」→ 把 PROXY 替换为真实海外分组名后粘贴保存；看不懂代码请直接点「让 AI 帮我改好」。",
                ja: "上級者向け（Clash Verge Rev 専用）：左メニュー「サブスクリプション」→「グローバル拡張スクリプト」を開き、PROXY を実際の海外グループ名に置き換えて貼り付け・保存してください。コード編集に不安がある場合は「AI にプロキシ設定を任せる」をご利用ください。",
                en: "Advanced (Clash Verge Rev only): open Profiles → Global Extend Script, replace PROXY with your real overseas group name, then paste and save. If unsure, click \"Let AI Configure Proxy\"."
            )
        case .surgeSGModule:
            return L(
                "Surge 用户请先点顶部菜单栏图标 → 只勾选「增强模式」、取消勾选「设为系统代理」。下方规则可直接另存为独立 .sgmodule 模块启用；若手动粘贴到已有配置，请只复制 [Rule] 下面各行（不要出现两个 [Rule] 标题）。",
                ja: "Surge をご利用の場合はメニューバーアイコンから「Enhanced Mode（拡張モード）」のみを有効にし、「Set as System Proxy」をオフにしてください。以下のルールは独立した .sgmodule ファイルとして保存して有効化できます。既存設定へ手動貼り付けする場合は [Rule] 以下の行のみコピーしてください（[Rule] セクションを重複させないでください）。",
                en: "In Surge, open the menu bar icon, enable Enhanced Mode only, and disable Set as System Proxy. Save the rules below as a standalone .sgmodule to enable; if pasting manually, copy only the lines under [Rule] (avoid duplicate [Rule] headers)."
            )
        case .routerTransparent:
            return L(
                "通用规则清单：请将下面规则放到 OpenClash / PassWall / sing-box / Hiddify 规则最前面，并把 PROXY 替换为你的真实海外节点分组名，确认放行 UDP 443；不会改可直接点「让 AI 帮我改好」。",
                ja: "汎用ルール一覧：以下のルールを OpenClash / PassWall / sing-box / Hiddify のルール先頭へ配置し、PROXY を実際の海外ノードグループ名に置き換え、UDP 443 が通過することを確認してください。手動設定が難しい場合は「AI にプロキシ設定を任せる」をご利用ください。",
                en: "Universal rule list: place these rules at the top of OpenClash / PassWall / sing-box / Hiddify, replace PROXY with your real overseas group name, and allow UDP 443. Or click \"Let AI Configure Proxy\"."
            )
        }
    }
}

enum ProbeOutcome: Equatable {
    case pending
    case ok(detail: String)
    case blocked(detail: String)
    case timeout
    case failed(detail: String)

    var isOK: Bool {
        if case .ok = self { return true }
        return false
    }

    var isFailure: Bool {
        switch self {
        case .blocked, .timeout, .failed: return true
        case .pending, .ok: return false
        }
    }

    private static func localizeDetail(_ raw: String) -> String {
        switch raw {
        case "连通", "接続OK", "Reachable":
            return L("连通", ja: "接続OK", en: "Reachable")
        case "可达":
            return L("可达", ja: "接続OK", en: "Reachable")
        case "连接失败", "接続失敗", "Connection failed":
            return L("连接失败", ja: "接続失敗", en: "Connection failed")
        case "无响应", "応答なし", "No response":
            return L("无响应", ja: "応答なし", en: "No response")
        case "超时", "タイムアウト", "Timed out":
            return L("超时", ja: "タイムアウト", en: "Timed out")
        case "HTTP 403（地区/风控受限）", "HTTP 403（地域・リスク制限）", "HTTP 403 (Region/Risk blocked)":
            return L("HTTP 403（地区/风控受限）", ja: "HTTP 403（地域・リスク制限）", en: "HTTP 403 (Region/Risk blocked)")
        default:
            if raw.hasPrefix("出口 ") && raw.hasSuffix("（OpenAI 不支持）") {
                let cc = raw.dropFirst("出口 ".count).dropLast("（OpenAI 不支持）".count)
                return L("出口 \(cc)（OpenAI 不支持）", ja: "出口 \(cc)（OpenAI 非対応）", en: "Exit \(cc) (Unsupported by OpenAI)")
            }
            if raw.hasPrefix("出口 ") && raw.hasSuffix("（OpenAI 非対応）") {
                let cc = raw.dropFirst("出口 ".count).dropLast("（OpenAI 非対応）".count)
                return L("出口 \(cc)（OpenAI 不支持）", ja: "出口 \(cc)（OpenAI 非対応）", en: "Exit \(cc) (Unsupported by OpenAI)")
            }
            if raw.hasPrefix("Exit ") && raw.hasSuffix(" (Unsupported by OpenAI)") {
                let cc = raw.dropFirst("Exit ".count).dropLast(" (Unsupported by OpenAI)".count)
                return L("出口 \(cc)（OpenAI 不支持）", ja: "出口 \(cc)（OpenAI 非対応）", en: "Exit \(cc) (Unsupported by OpenAI)")
            }
            if raw.hasPrefix("出口 ") {
                let cc = raw.dropFirst("出口 ".count)
                return L("出口 \(cc)", ja: "出口 \(cc)", en: "Exit \(cc)")
            }
            if raw.hasPrefix("Exit ") {
                let cc = raw.dropFirst("Exit ".count)
                return L("出口 \(cc)", ja: "出口 \(cc)", en: "Exit \(cc)")
            }
            return raw
        }
    }

    var shortText: String {
        switch self {
        case .pending: return L("检测中", ja: "診断中", en: "Checking")
        case .ok(let d): return d.isEmpty ? L("连通", ja: "接続OK", en: "Reachable") : Self.localizeDetail(d)
        case .blocked(let d): return d.isEmpty ? L("地区受限", ja: "地域制限", en: "Region Blocked") : Self.localizeDetail(d)
        case .timeout: return L("超时", ja: "タイムアウト", en: "Timed out")
        case .failed(let d): return d.isEmpty ? L("失败", ja: "失敗", en: "Failed") : Self.localizeDetail(d)
        }
    }

    var reportCode: String {
        switch self {
        case .pending: return "pending"
        case .ok(let d): return d.isEmpty ? "OK" : "OK(\(Self.localizeDetail(d)))"
        case .blocked(let d): return d.isEmpty ? "BLOCKED" : "BLOCKED(\(Self.localizeDetail(d)))"
        case .timeout: return "TIMEOUT"
        case .failed(let d): return d.isEmpty ? "FAIL" : "FAIL(\(Self.localizeDetail(d)))"
        }
    }
}

struct MacGPSInstallInfo: Equatable {
    let path: String
    let version: String?
    let supportsDeepLink: Bool
    let syncCountryEnabled: Bool?
    let lastOperationAction: String?

    var displayLabel: String {
        if let v = version, !v.isEmpty {
            return L("已安装 v\(v)", ja: "インストール済み v\(v)", en: "Installed v\(v)")
        }
        return L("已安装", ja: "インストール済み", en: "Installed")
    }
}

struct EligibilityDomainInfo: Equatable {
    let domain: String
    let answer: Int // 4 = eligible, 2 = ineligible, 1 = unknown
    let status: [String: Int] // 3 = ok, 2 = failing/blocking, 1 = unset
    let eligibleSiriLanguage: String?
    let linwoodAvailability: Int?

    var isEligible: Bool { answer == 4 }

    var failingInputs: [String] {
        status.filter { $0.value == 2 }.map(\.key).sorted()
    }
}

struct EligibilityLockedFile: Equatable {
    let path: String
    let flags: String

    var isSystemImmutable: Bool {
        flags.contains("schg")
    }

    var shortDisplay: String {
        "\(path) (\(flags))"
    }
}

enum EligibilityUnlockCommandBuilder {
    static let allowlistedPaths: [String] = [
        "/private/var/db/eligibilityd/eligibility.plist",
        "/private/var/db/eligibilityd/eligibility_inputs.plist",
        "/private/var/db/eligibilityd/datastore.data",
        "/private/var/db/eligibilityd/datastore.data-shm",
        "/private/var/db/eligibilityd/datastore.data-wal",
        "/private/var/db/os_eligibility/eligibility.plist",
    ]

    static func shellCommand(for paths: [String], includeSystemFlag: Bool = false) -> String {
        let valid = paths.filter { allowlistedPaths.contains($0) }
        let targets = valid.isEmpty ? ["/private/var/db/eligibilityd/eligibility.plist", "/private/var/db/os_eligibility/eligibility.plist"] : valid
        let quoted = targets.map { "'\($0)'" }.joined(separator: " ")
        if includeSystemFlag {
            return "sudo chflags nouchg,noschg \(quoted)"
        }
        return "sudo chflags nouchg \(quoted)"
    }
}

struct EligibilitySnapshot: Equatable {
    let greymatter: EligibilityDomainInfo?
    let americium: EligibilityDomainInfo?
    let foundationModels: EligibilityDomainInfo?
    let siriWithAppIntents: EligibilityDomainInfo?
    let personalQA: EligibilityDomainInfo?
    let bembidion: EligibilityDomainInfo?
    let aiLabeling: EligibilityDomainInfo?
    let gmsOptedInRegion: String?
    let countryLocationCodes: [String]
    let countryLocationSetter: String?
    let iCloudCountryCode: String?
    let appStoreCountryCode: String?
    let billingCountryCode: String?
    let deviceLocaleInput: String?
    let linwoodAvailabilityInput: Int?

    init(
        greymatter: EligibilityDomainInfo?,
        americium: EligibilityDomainInfo?,
        foundationModels: EligibilityDomainInfo?,
        siriWithAppIntents: EligibilityDomainInfo?,
        personalQA: EligibilityDomainInfo?,
        bembidion: EligibilityDomainInfo? = nil,
        aiLabeling: EligibilityDomainInfo? = nil,
        gmsOptedInRegion: String? = nil,
        countryLocationCodes: [String],
        countryLocationSetter: String?,
        iCloudCountryCode: String?,
        appStoreCountryCode: String?,
        billingCountryCode: String?,
        deviceLocaleInput: String?,
        linwoodAvailabilityInput: Int?
    ) {
        self.greymatter = greymatter
        self.americium = americium
        self.foundationModels = foundationModels
        self.siriWithAppIntents = siriWithAppIntents
        self.personalQA = personalQA
        self.bembidion = bembidion
        self.aiLabeling = aiLabeling
        self.gmsOptedInRegion = gmsOptedInRegion
        self.countryLocationCodes = countryLocationCodes
        self.countryLocationSetter = countryLocationSetter
        self.iCloudCountryCode = iCloudCountryCode
        self.appStoreCountryCode = appStoreCountryCode
        self.billingCountryCode = billingCountryCode
        self.deviceLocaleInput = deviceLocaleInput
        self.linwoodAvailabilityInput = linwoodAvailabilityInput
    }

    static let empty = EligibilitySnapshot(
        greymatter: nil,
        americium: nil,
        foundationModels: nil,
        siriWithAppIntents: nil,
        personalQA: nil,
        bembidion: nil,
        aiLabeling: nil,
        gmsOptedInRegion: nil,
        countryLocationCodes: [],
        countryLocationSetter: nil,
        iCloudCountryCode: nil,
        appStoreCountryCode: nil,
        billingCountryCode: nil,
        deviceLocaleInput: nil,
        linwoodAvailabilityInput: nil
    )

    var hasAnyData: Bool {
        greymatter != nil
            || americium != nil
            || bembidion != nil
            || aiLabeling != nil
            || gmsOptedInRegion != nil
            || iCloudCountryCode != nil
            || appStoreCountryCode != nil
            || !countryLocationCodes.isEmpty
    }

    /// True when `eligibilityd` evaluates Apple's `ChinaPolicy` as active:
    /// When `BEMBIDION` or `AI_LABELING` is present (macOS 27.3+), defer strictly to those authoritative domains;
    /// otherwise fall back to `FOUNDATION_MODELS == 2` matching Apple's exact `ChinaPolicy` (`DEVICE_REGION_CODE == 2 || (COUNTRY_BILLING == 2 && COUNTRY_LOCATION == 2)`).
    var isChinaPolicyActiveByEligibility: Bool {
        if bembidion != nil || aiLabeling != nil {
            return bembidion?.isEligible == true || aiLabeling?.isEligible == true
        }
        if let fm = foundationModels, fm.answer == 2 {
            let devCN = fm.status["OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE"] == 2
            let billingAndLocCN = fm.status["OS_ELIGIBILITY_INPUT_COUNTRY_BILLING"] == 2
                && fm.status["OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION"] == 2
            if devCN || billingAndLocCN {
                return true
            }
        }
        return false
    }

    /// True when `com.apple.gms.availability.pendingOrOptedInRegion` caches Mainland China (Qwen track) instead of `RoW`.
    var isGmsOptedInChinaRegion: Bool {
        guard let raw = gmsOptedInRegion?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return false
        }
        let norm = raw.uppercased()
        return norm == "CN"
            || norm == "CH"
            || norm == "CHINA"
            || norm == "CN_MAINLAND"
            || norm == "MAINLAND_CHINA"
            || norm == "MAINLANDCHINA"
            || norm.hasPrefix("CN_")
            || norm.hasPrefix("CN-")
    }

    /// True when either `eligibilityd` or local `gms.availability` places Apple Intelligence on the Mainland China (Qwen) track.
    var isChinaAITrackActive: Bool {
        isChinaPolicyActiveByEligibility || isGmsOptedInChinaRegion
    }

    /// True when `eligibilityd` has already flipped off `ChinaPolicy`, but local `gms.availability` still caches China (waiting on daemon refresh / reboot).
    var hasStaleChinaGmsCacheAfterEligibilityCleared: Bool {
        !isChinaPolicyActiveByEligibility && isGmsOptedInChinaRegion
    }

    var effectiveLinwoodAvailability: Int? {
        americium?.linwoodAvailability ?? linwoodAvailabilityInput
    }

    var greymatterAcceptsCurrentLanguage: Bool {
        guard let gm = greymatter else { return false }
        if gm.status["OS_ELIGIBILITY_INPUT_DEVICE_AND_SIRI_LANGUAGE_MATCH"] == 2 { return false }
        return gm.status["OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE"] == 3
            && gm.status["OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE"] == 3
    }

    var isGreymatterLanguageMismatch: Bool {
        guard let gm = greymatter, !gm.isEligible else { return false }
        return gm.status["OS_ELIGIBILITY_INPUT_DEVICE_AND_SIRI_LANGUAGE_MATCH"] == 2
    }

    var isGreymatterDeviceLanguageBlocked: Bool {
        guard let gm = greymatter, !gm.isEligible else { return false }
        return gm.status["OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE"] == 2
    }

    var isGreymatterSiriLanguageBlocked: Bool {
        guard let gm = greymatter, !gm.isEligible else { return false }
        return gm.status["OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE"] == 2
    }

    var americiumLanguageBlocked: Bool {
        guard let am = americium else { return false }
        return am.status["OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE"] == 2
            || am.status["OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE"] == 2
    }

    var americiumLinwoodBlocked: Bool {
        if let am = americium, am.status["OS_ELIGIBILITY_INPUT_HAS_LINWOOD"] == 2 { return true }
        if let avail = effectiveLinwoodAvailability, avail == 0 { return true }
        return false
    }

    var isDeviceRegionBlockedByEligibility: Bool {
        // On macOS 27.3+, GREYMATTER removed DEVICE_REGION_CODE; check global domains (2 = blocked)
        // and BEMBIDION (ChinaPolicy domain, where 3 = CH matched).
        let globalDomains = [greymatter, americium, foundationModels, siriWithAppIntents, personalQA].compactMap { $0 }
        if globalDomains.contains(where: { $0.status["OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE"] == 2 }) {
            return true
        }
        return bembidion?.status["OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE"] == 3
    }

    var isExternalBootDriveBlocked: Bool {
        if let gm = greymatter, gm.status["OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE"] == 2 { return true }
        if let am = americium, am.status["OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE"] == 2 { return true }
        return false
    }

    /// True when `eligibilityd` records `CN` / status=2 for `OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION`.
    /// Note: On macOS in China, `countryd` still scans physical Wi-Fi 802.11d beacons (`CN`) in memory after
    /// reboot and writes `CN` into `eligibility_inputs.plist` even when `countryCodeCache.plist` is `US` and
    /// locked (`uchg`). Apple's `GREYMATTER` domain still evaluates `answer == 4` (eligible) once hardware
    /// region and billing region pass, matching `enableMacosAI/install.sh` which ignores `COUNTRY_LOCATION`.
    var isCountryLocationBlockedByEligibility: Bool {
        if let gm = greymatter, gm.status["OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION"] == 2 { return true }
        if let am = americium, am.status["OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION"] == 2 { return true }
        return countryLocationCodes.contains("CN")
    }

    /// True only when `COUNTRY_LOCATION` is actually blocking Apple Intelligence core (`GREYMATTER` not eligible).
    var isGreymatterCountryLocationBlocking: Bool {
        if let gm = greymatter, gm.isEligible { return false }
        return isCountryLocationBlockedByEligibility
    }

    var effectiveAppStoreRegion: String? {
        let code = (appStoreCountryCode ?? billingCountryCode)?.uppercased()
        return (code?.isEmpty == false) ? code : nil
    }

    var effectiveICloudRegion: String? {
        let code = iCloudCountryCode?.uppercased()
        return (code?.isEmpty == false) ? code : nil
    }
}

enum ScenarioID: String, CaseIterable, Equatable {
    case appleIntelligence = "apple_intelligence"
    case chatgptExtension = "chatgpt_extension"
    case appleNews = "apple_news"
    case intlMaps = "intl_maps"
    case spotlightWeather = "spotlight_weather"
    case privateRelay = "private_relay"
    case mediaSuite = "media_suite"
    case devAndSafety = "dev_and_safety"

    var title: String {
        switch self {
        case .appleIntelligence: return L("Siri AI / Apple 智能", ja: "Siri AI / Apple Intelligence", en: "Siri AI / Apple Intelligence")
        case .chatgptExtension: return L("Siri ChatGPT 扩展", ja: "Siri ChatGPT 拡張機能", en: "Siri ChatGPT Extension")
        case .appleNews: return "Apple News & News+"
        case .intlMaps: return L("国际版苹果地图 & 3D", ja: "海外版 Apple マップ & 3D", en: "International Apple Maps & 3D")
        case .spotlightWeather: return L("聚焦搜索与国际天气", ja: "Spotlight 検索 & 海外天気", en: "Spotlight & Global Weather")
        case .privateRelay: return L("iCloud+ 私密代理", ja: "iCloud+ プライベートリレー", en: "iCloud+ Private Relay")
        case .mediaSuite: return L("TV+ / 图书 / 播客 / 音乐", ja: "TV+ / ブック / Podcast / Music", en: "TV+ / Books / Podcasts / Music")
        case .devAndSafety: return L("开发调试与安全回退", ja: "開発デバッグ & 安全な復元", en: "Dev Debug & Safe Restore")
        }
    }

    var subtitle: String {
        switch self {
        case .appleIntelligence: return L("写作工具、图乐园、照片消除扩图与新版 Siri", ja: "作文ツール、Image Playground、写真クリーンアップ、新版 Siri", en: "Writing Tools, Image Playground, Clean Up, and new Siri")
        case .chatgptExtension: return L("让 Siri 转交 OpenAI 处理联网查询与深度写作", ja: "Siri から OpenAI へ連携して高度な検索・文章作成を実行", en: "Route complex Siri queries and writing tasks through OpenAI")
        case .appleNews: return L("美/英/加/澳区新闻聚合，可保留中文系统界面", ja: "US/GB/CA/AU 向けニュース機能（表示言語はそのまま維持）", en: "Apple News for US/GB/CA/AU while keeping your interface language")
        case .intlMaps: return L("去除高德标志，解锁 3D 城市、街景与海外公交", ja: "高徳ロゴを外し、3D 都市・Look Around・海外乗換案内を有効化", en: "Remove AutoNavi branding and unlock 3D cities, Look Around, and global transit")
        case .spotlightWeather: return L("海外 Spotlight 知识卡片与国际气象雷达", ja: "海外版 Spotlight ナレッジカードと国際天気データ", en: "International Spotlight knowledge cards and global weather radar")
        case .privateRelay: return L("外区 iCloud+ 启用 Safari 双跳隐私中继", ja: "海外 iCloud+ で Safari の二重暗号化リレーを有効化", en: "Enable Safari dual-hop Private Relay with a non-China iCloud+ account")
        case .mediaSuite: return L("Apple TV+、外区图书商店、播客榜单与 Apple Music", ja: "Apple TV+、海外ブックストア、Podcast チャート、Apple Music", en: "Apple TV+, overseas Book Store, Podcasts charts, and Apple Music")
        case .devAndSafety: return L("CoreLocation 调试、兼容性与系统升级前一键还原", ja: "CoreLocation 検証と macOS アップデート前のワンクリック復元", en: "CoreLocation debugging, compatibility checks, and one-click restore before macOS updates")
        }
    }

    var sfSymbol: String {
        switch self {
        case .appleIntelligence: return "sparkles"
        case .chatgptExtension: return "bubble.left.and.text.bubble.right.fill"
        case .appleNews: return "newspaper.fill"
        case .intlMaps: return "map.fill"
        case .spotlightWeather: return "cloud.sun.fill"
        case .privateRelay: return "shield.lefthalf.filled"
        case .mediaSuite: return "play.tv.fill"
        case .devAndSafety: return "wrench.and.screwdriver.fill"
        }
    }

    var sipRequirementLabel: String {
        switch self {
        case .appleIntelligence, .chatgptExtension: return L("仅国行 CH/A 需调 SIP", ja: "中国本土版 CH/A のみ SIP 調整が必要", en: "SIP change needed only for China CH/A")
        case .appleNews, .intlMaps, .spotlightWeather, .privateRelay, .mediaSuite, .devAndSafety:
            return L("无需关闭 SIP", ja: "SIP 無効化不要", en: "No SIP changes needed")
        }
    }

    var needsProxyRules: Bool {
        self != .devAndSafety
    }
}

enum CheckItemStatus: Equatable {
    case pass
    case warning
    case fail
    case pending
    case info
}

struct ScenarioCheckItem: Equatable {
    let title: String
    let value: String
    let status: CheckItemStatus
    let hint: String?
}

enum StepAction: Equatable {
    case openMacGPS(preset: String?, label: String)
    case openURL(label: String, urlString: String)
    case openSystemSettings(label: String, urlString: String)
    case copyCommand(label: String, command: String, toast: String)
    case revealProxyRules(label: String, scenarios: [ScenarioID])
    case copyProxyRules(label: String, scenarios: [ScenarioID])
    case refreshPCCDaemons
    case copyAIProxyFix(label: String, scenario: ScenarioID)
    case copyAIPrompt(label: String, scenario: ScenarioID)
    case recheckNow(label: String)
}

struct ScenarioStep: Equatable {
    let id: String
    let number: Int
    let title: String
    let doneSummary: String
    let blockerReason: String?
    let instructions: [String]
    let statusChecks: [ScenarioCheckItem]
    let completed: Bool? // true = auto-verified done; false = incomplete; nil = manual confirmation
    let primaryAction: StepAction?
    let secondaryActions: [StepAction]
    let relatedProxySection: Bool

    var isManualCheckable: Bool { completed == nil }

    func isEffectivelyDone(manualDoneIDs: Set<String>) -> Bool {
        if let completed { return completed }
        return manualDoneIDs.contains(id)
    }
}

enum ScenarioReadiness: Equatable {
    case ready
    case needsSteps(remaining: Int)
    case infoOnly

    var badgeText: String {
        switch self {
        case .ready: return L("已就绪", ja: "準備完了", en: "Ready")
        case .needsSteps(let n): return L("差 \(n) 步", ja: "残り \(n) ステップ", en: "\(n) Left")
        case .infoOnly: return L("指南", ja: "ガイド", en: "Guide")
        }
    }
}

struct ScenarioEvaluation: Equatable {
    let scenario: ScenarioID
    let readiness: ScenarioReadiness
    let summary: String
    let checks: [ScenarioCheckItem]
    let steps: [ScenarioStep]
    let pitfalls: [String]

    func nextIncompleteStep(manualDoneIDs: Set<String>) -> ScenarioStep? {
        steps.first { !$0.isEffectivelyDone(manualDoneIDs: manualDoneIDs) }
    }

    func remainingStepCount(manualDoneIDs: Set<String>) -> Int {
        steps.filter { !$0.isEffectivelyDone(manualDoneIDs: manualDoneIDs) }.count
    }

    func effectiveReadiness(manualDoneIDs: Set<String>) -> ScenarioReadiness {
        if readiness == .infoOnly { return .infoOnly }
        let rem = remainingStepCount(manualDoneIDs: manualDoneIDs)
        return rem == 0 ? .ready : .needsSteps(remaining: rem)
    }
}

// MARK: - Apple Model CDN Probe & Local Speedup State

enum AppleCDNRouteStatus: Equatable {
    case pending
    case fastDirect(edgeLabel: String, handshakeMs: Int)
    case slowProxied(edgeLabel: String, handshakeMs: Int, fakeIP: Bool)
    case failed(detail: String)

    var isSlowProxied: Bool {
        if case .slowProxied = self { return true }
        return false
    }

    var isFast: Bool {
        if case .fastDirect = self { return true }
        return false
    }

    private static let bilingualEdgePairs: [(zh: String, ja: String, en: String)] = [
        ("金山云国内 CDN", "中国国内 CDN（KS-Cloud）", "China CDN (KS-Cloud)"),
        ("阿里昆仑国内 CDN", "中国国内 CDN（Ali Kunlun）", "China CDN (Ali Kunlun)"),
        ("网宿国内 CDN", "中国国内 CDN（Wangsu）", "China CDN (Wangsu)"),
        ("国内高速 CDN", "国内高速 CDN", "Fast China CDN"),
        ("Apple 国内边缘", "Apple 中国エッジ", "Apple China Edge"),
        ("美国洛杉矶边缘", "米国ロサンゼルスエッジ", "US Los Angeles Edge"),
        ("美国圣何塞边缘", "米国サンノゼエッジ", "US San Jose Edge"),
        ("美国边缘", "米国エッジ", "US Edge"),
        ("美国纽约边缘", "米国ニューヨークエッジ", "US New York Edge"),
        ("美国芝加哥边缘", "米国シカゴエッジ", "US Chicago Edge"),
        ("美国达拉斯边缘", "米国ダラスエッジ", "US Dallas Edge"),
        ("美国西雅图边缘", "米国シアトルエッジ", "US Seattle Edge"),
        ("美国迈阿密边缘", "米国マイアミエッジ", "US Miami Edge"),
        ("美国亚特兰大边缘", "米国アトランタエッジ", "US Atlanta Edge"),
        ("美国华盛顿边缘", "米国ワシントンエッジ", "US Washington Edge"),
        ("英国伦敦边缘", "英国ロンドンエッジ", "UK London Edge"),
        ("德国法兰克福边缘", "ドイツ・フランクフルトエッジ", "Germany Frankfurt Edge"),
        ("荷兰阿姆斯特丹边缘", "オランダ・アムステルダムエッジ", "Netherlands Amsterdam Edge"),
        ("法国巴黎边缘", "フランス・パリエッジ", "France Paris Edge"),
        ("日本东京边缘", "日本・東京エッジ", "Japan Tokyo Edge"),
        ("日本大阪边缘", "日本・大阪エッジ", "Japan Osaka Edge"),
        ("新加坡边缘", "シンガポールエッジ", "Singapore Edge"),
        ("Fake-IP 代理节点", "Fake-IP プロキシノード", "Fake-IP Proxy Node"),
        ("高速直连 CDN", "高速直結 CDN", "Fast Direct CDN"),
        ("连接失败", "接続失敗", "Connection failed"),
        ("超时", "タイムアウト", "Timed out"),
    ]

    static func localizeEdgeLabel(_ raw: String) -> String {
        if let pair = bilingualEdgePairs.first(where: { $0.zh == raw || $0.ja == raw || $0.en == raw }) {
            return L(pair.zh, ja: pair.ja, en: pair.en)
        }
        return raw
    }

    var shortText: String {
        switch self {
        case .pending: return L("检测中", ja: "診断中", en: "Checking")
        case .fastDirect(let edge, let ms):
            let loc = Self.localizeEdgeLabel(edge)
            return ms > 0 ? "\(loc) · \(ms)ms" : loc
        case .slowProxied(let edge, let ms, _):
            let loc = Self.localizeEdgeLabel(edge)
            return L("误走慢速代理（\(loc) · \(ms)ms）", ja: "低速プロキシ経由（\(loc) · \(ms)ms）", en: "Slow Proxy (\(loc) · \(ms)ms)")
        case .failed(let detail):
            return detail.isEmpty ? L("检测失败", ja: "診断失敗", en: "Check Failed") : Self.localizeEdgeLabel(detail)
        }
    }

    var reportCode: String {
        switch self {
        case .pending: return "pending"
        case .fastDirect(let edge, let ms): return "fast_direct(\(Self.localizeEdgeLabel(edge)),\(ms)ms)"
        case .slowProxied(let edge, let ms, let fakeIP): return "slow_proxied(\(Self.localizeEdgeLabel(edge)),\(ms)ms,fakeIP=\(fakeIP))"
        case .failed(let detail): return "FAIL(\(Self.localizeEdgeLabel(detail)))"
        }
    }
}

struct AppleCDNProbeSnapshot: Equatable {
    let status: AppleCDNRouteStatus
    let handshakeMs: Int?
    let totalMs: Int?
    let edgeHint: String?
    let fakeIPDetected: Bool

    static let empty = AppleCDNProbeSnapshot(
        status: .pending,
        handshakeMs: nil,
        totalMs: nil,
        edgeHint: nil,
        fakeIPDetected: false
    )
}

struct AppleCDNSpeedupState: Equatable {
    let activeUAFDownloadCount: Int
    let hostsSpeedupActive: Bool
    let hostsSpeedupMarkers: [String]

    static let empty = AppleCDNSpeedupState(
        activeUAFDownloadCount: 0,
        hostsSpeedupActive: false,
        hostsSpeedupMarkers: []
    )
}

enum AppleCDNSpeedupHostsHelper {
    static let appMarker = "# macoverseas-apple-cdn-speedup"
    static let legacyTempMarker = "# temp-apple-cdn-speedup"
    static let recognizedMarkers = [appMarker, legacyTempMarker]

    static func inspectHostsContent(_ content: String) -> (active: Bool, markers: [String], ips: [String]) {
        var foundMarkers: [String] = []
        var ips: [String] = []
        for rawLine in content.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            guard let matched = recognizedMarkers.first(where: { line.contains($0) }) else { continue }
            if !foundMarkers.contains(matched) { foundMarkers.append(matched) }
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if let firstToken = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" }).first {
                let ip = String(firstToken)
                if isIPv4(ip) && !ips.contains(ip) {
                    ips.append(ip)
                }
            }
        }
        return (!foundMarkers.isEmpty, foundMarkers, ips)
    }

    static func stripMarkedLines(from content: String) -> String {
        let hadTrailingNewline = content.hasSuffix("\n")
        let kept = content
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map(String.init)
            .filter { line in !recognizedMarkers.contains(where: { line.contains($0) }) }
        var out = kept.joined(separator: "\n")
        if hadTrailingNewline && !out.hasSuffix("\n") {
            out.append("\n")
        }
        return out
    }

    static func isIPv4(_ s: String) -> Bool {
        let parts = s.split(separator: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { Int($0).map { (0...255).contains($0) } ?? false }
    }
}

// MARK: - Proxy Cleanliness / Purity Models & Live Snapshot

enum ProxyCleanlinessGrade: Equatable {
    case pending
    case excellent   // 80..100
    case good        // 60..79
    case fair        // 40..59
    case poor        // 0..39
    case unavailable

    var label: String {
        switch self {
        case .pending: return L("检测中", ja: "診断中", en: "Checking")
        case .excellent: return L("极纯净", ja: "非常に良好", en: "Very Pure")
        case .good: return L("较纯净", ja: "良好", en: "Good")
        case .fair: return L("一般", ja: "普通", en: "Fair")
        case .poor: return L("偏低 / 高风险", ja: "低品質 / 高リスク", en: "Low / High Risk")
        case .unavailable: return L("检测失败", ja: "診断失敗", en: "Check Failed")
        }
    }

    var shortLabel: String {
        switch self {
        case .pending: return L("检测中", ja: "診断中", en: "Checking")
        case .excellent: return L("极纯净", ja: "優秀", en: "Pure")
        case .good: return L("较纯净", ja: "良好", en: "Good")
        case .fair: return L("一般", ja: "普通", en: "Fair")
        case .poor: return L("高风险", ja: "危険", en: "Risk")
        case .unavailable: return L("待重测", ja: "要再診断", en: "Retry")
        }
    }

    var symbolName: String {
        switch self {
        case .pending: return "ellipsis.circle"
        case .excellent: return "checkmark.shield.fill"
        case .good: return "checkmark.shield"
        case .fair: return "exclamationmark.shield.fill"
        case .poor: return "xmark.shield.fill"
        case .unavailable: return "shield.slash"
        }
    }
}

struct ProxyCleanlinessSnapshot: Equatable {
    let status: ProbeOutcome
    let sourceName: String?
    /// Masked exit IP only (e.g. "45.78.*.*"). Raw full IP is NEVER retained so reports cannot leak it.
    let maskedIP: String?
    let countryCode: String?
    let regionName: String?
    let cityName: String?
    let asn: Int?
    let organization: String?
    /// Risk / fraud score 0..100 from IPPure (lower is cleaner); nil if fallback source was used.
    let fraudScore: Int?
    let isResidential: Bool?
    let isBroadcast: Bool?
    let cloudflareLoc: String?
    let cloudflareColo: String?
    let cloudflareWarp: String?
    let splitExitIPDetected: Bool

    static let empty = ProxyCleanlinessSnapshot(
        status: .pending,
        sourceName: nil,
        maskedIP: nil,
        countryCode: nil,
        regionName: nil,
        cityName: nil,
        asn: nil,
        organization: nil,
        fraudScore: nil,
        isResidential: nil,
        isBroadcast: nil,
        cloudflareLoc: nil,
        cloudflareColo: nil,
        cloudflareWarp: nil,
        splitExitIPDetected: false
    )

    var ipTypeLabel: String {
        guard let isResidential else { return L("未知", ja: "不明", en: "Unknown") }
        return isResidential ? L("住宅宽带 IP", ja: "住宅回線 IP", en: "Residential IP") : L("机房 / 商业 IP", ja: "データセンター IP", en: "Datacenter IP")
    }

    var ipOriginLabel: String {
        guard let isBroadcast else { return L("未知", ja: "不明", en: "Unknown") }
        return isBroadcast ? L("广播 IP", ja: "ブロードキャスト IP", en: "Broadcast IP") : L("原生 IP", ja: "ネイティブ IP", en: "Native IP")
    }

    var locationSummary: String {
        let parts = [countryCode, cityName ?? regionName].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? L("未知地区", ja: "地域不明", en: "Unknown Region") : parts.joined(separator: " · ")
    }

    var asnSummary: String {
        let asnText = asn.map { "AS\($0)" }
        let orgText = (organization?.isEmpty == false) ? organization : nil
        return [asnText, orgText].compactMap { $0 }.joined(separator: " ")
    }
}

struct ProxyCleanlinessMetric: Equatable {
    let title: String
    let value: String
    let status: CheckItemStatus
}

struct ProxyCleanlinessReport: Equatable {
    let grade: ProxyCleanlinessGrade
    let purityScore: Int?
    let headline: String
    let subtitle: String
    let advice: String
    let metrics: [ProxyCleanlinessMetric]
    let topbarLabel: String
    let issues: [String]
}

enum ProxyCleanlinessEvaluator {
    /// Returns true when the exit IP likely belongs to the user's real local/home broadband rather than
    /// a remote proxy node (CN exit, or direct non-TUN connection matching physical Wi-Fi country /
    /// residential home ISP / no detected proxy client). In all such cases city, ISP, ASN, and IP must be redacted.
    static func shouldRedactLocalExitDetails(
        probes: NetworkProbeSnapshot,
        countrydWiFi: [String] = [],
        detectedProxyAppName: String? = nil
    ) -> Bool {
        let exitCC = (probes.cleanliness.countryCode ?? probes.pepGcc ?? "").uppercased()
        if exitCC == "CN" || probes.pepGcc?.uppercased() == "CN" {
            return true
        }
        let upperWiFi = countrydWiFi.map { $0.uppercased() }
        // Direct bypass to user's own residential home ISP even while a system/split proxy is configured.
        if probes.proxyMode != .directOrRouter {
            if probes.cleanliness.isResidential == true && !exitCC.isEmpty && upperWiFi.contains(exitCC) {
                return true
            }
            return false
        }
        if probes.cleanliness.isResidential == true { return true }
        if !exitCC.isEmpty && upperWiFi.contains(exitCC) { return true }
        // For directOrRouter when IPPure fell back to ipinfo (isResidential == nil), redact unless physical Wi-Fi is CN
        // and exit is overseas (which proves a CN transparent proxy router rather than overseas home broadband).
        let isCNTransparentRouter = upperWiFi.contains("CN") && !exitCC.isEmpty && exitCC != "CN"
        if probes.cleanliness.isResidential == nil && !isCNTransparentRouter {
            return true
        }
        return false
    }

    static func evaluate(
        probes: NetworkProbeSnapshot,
        countrydWiFi: [String] = [],
        detectedProxyAppName: String? = nil
    ) -> ProxyCleanlinessReport {
        let c = probes.cleanliness
        if case .pending = c.status {
            return ProxyCleanlinessReport(
                grade: .pending,
                purityScore: nil,
                headline: L("正在检测网络纯净度…", ja: "ネットワーク清浄度を診断中…", en: "Checking network purity…"),
                subtitle: L("并行探测 IP 纯净度、住宅/原生属性、多出口一致性与防泄漏状态", ja: "IP 清浄度・住宅/ネイティブ判定・出口一致・リーク防止を並列診断中", en: "Probing IP purity, residential/native type, exit consistency, and leak protection"),
                advice: L("请稍等 2～3 秒，检测完成后将展示完整评分与优化建议。", ja: "2〜3秒ほどお待ちください。完了後にスコアと改善アドバイスを表示します。", en: "Please wait 2–3 seconds for the full score and recommendations."),
                metrics: [],
                topbarLabel: L("网络体检中…", ja: "回線診断中…", en: "Checking Net…"),
                issues: []
            )
        }

        let hasAnyExitSignal = c.countryCode != nil || probes.pepGcc != nil || c.cloudflareLoc != nil
        if !c.status.isOK && !hasAnyExitSignal {
            return ProxyCleanlinessReport(
                grade: .unavailable,
                purityScore: nil,
                headline: L("未能完成网络纯净度检测", ja: "ネットワーク清浄度を診断できませんでした", en: "Network Purity Check Failed"),
                subtitle: L("IP 纯净度探针\(c.status.shortText)，请确认当前网络与代理节点连通", ja: "IP 清浄度プローブ：\(c.status.shortText)。現在の回線とプロキシ接続を確認してください", en: "IP purity probe: \(c.status.shortText). Check your network and proxy connection."),
                advice: L("请检查代理软件是否已连接可用海外节点，然后点击下方「重新体检」。", ja: "プロキシアプリが利用可能な海外ノードへ接続しているか確認し、下の「再診断」を押してください。", en: "Ensure your proxy is connected to an available overseas node, then click Re-check below."),
                metrics: [
                    ProxyCleanlinessMetric(title: L("纯净度接口", ja: "清浄度 API", en: "Purity API"), value: c.status.shortText, status: .fail),
                    ProxyCleanlinessMetric(title: L("Apple 出口", ja: "Apple 出口", en: "Apple Exit"), value: probes.pepGcc ?? L("不可达", ja: "接続不可", en: "Unreachable"), status: .fail),
                    ProxyCleanlinessMetric(title: L("代理接管", ja: "プロキシ制御", en: "Proxy Routing"), value: probes.proxyMode.shortLabel, status: probes.isDaemonTrafficRouted ? .pass : .fail),
                    ProxyCleanlinessMetric(title: "Apple MITM", value: probes.appleMITMDetected ? L("检出拦截", ja: "傍受を検出", en: "Intercepted") : L("无拦截", ja: "問題なし", en: "Clean"), status: probes.appleMITMDetected ? .fail : .pass),
                ],
                topbarLabel: L("网络待体检", ja: "回線未診断", en: "Not Checked"),
                issues: [L("纯净度接口不可达（\(c.status.shortText)）", ja: "清浄度 API に到達できません（\(c.status.shortText)）", en: "Purity API unreachable (\(c.status.shortText))")]
            )
        }

        // 1. Base score from IPPure fraudScore (0..100 -> purity 100..0), or conservative fallback estimate.
        var score: Int
        if let fraud = c.fraudScore {
            score = max(0, min(100, 100 - fraud))
        } else {
            let cc = (c.countryCode ?? probes.pepGcc ?? c.cloudflareLoc ?? "").uppercased()
            if cc == "CN" { score = 15 }
            else if CompanionParsers.openAIUnsupportedLocations.contains(cc) { score = 50 }
            else { score = 75 }
        }

        var issues: [String] = []
        var caps: [Int] = []

        // 2. Exit consistency & "送中" (CN) / OpenAI unsupported check
        let observedCountries = [c.countryCode, probes.pepGcc, c.cloudflareLoc]
            .compactMap { $0?.uppercased() }
            .filter { !$0.isEmpty }
        let uniqueCountries = Set(observedCountries)
        let hasChinaExit = uniqueCountries.contains("CN")
        let hasUnsupportedAIExit = uniqueCountries.contains(where: { CompanionParsers.openAIUnsupportedLocations.contains($0) })
        let countriesDiffer = uniqueCountries.count > 1

        if hasChinaExit {
            score -= 40
            caps.append(35)
            issues.append(L("检测到出口为 CN（疑似送中或规则漏分流）", ja: "出口国が CN です（中国本土ルートまたは振り分け漏れ）", en: "Exit country is CN (routed to Mainland China or missing proxy rule)"))
        } else if hasUnsupportedAIExit || !probes.chatgpt.isOK {
            if case .blocked = probes.chatgpt {
                score -= 15
                issues.append(L("OpenAI / ChatGPT 出口受限（\(probes.chatgpt.shortText)）", ja: "OpenAI / ChatGPT の出口が制限されています（\(probes.chatgpt.shortText)）", en: "OpenAI / ChatGPT exit restricted (\(probes.chatgpt.shortText))"))
            } else if hasUnsupportedAIExit {
                score -= 12
                issues.append(L("节点位于 OpenAI 不支持地区（\(uniqueCountries.sorted().joined(separator: "/"))）", ja: "ノードが OpenAI 非対応地域です（\(uniqueCountries.sorted().joined(separator: "/"))）", en: "Node is in an OpenAI-unsupported region (\(uniqueCountries.sorted().joined(separator: "/")))"))
            }
        }

        if countriesDiffer && !hasChinaExit {
            let penalty = hasUnsupportedAIExit ? 10 : 5
            score -= penalty
            issues.append(L("多平台出口地区不一致（IP=\(c.countryCode ?? "?") / Apple=\(probes.pepGcc ?? "?") / CF=\(c.cloudflareLoc ?? "?")）", ja: "出口地域が一致しません（IP=\(c.countryCode ?? "?") / Apple=\(probes.pepGcc ?? "?") / CF=\(c.cloudflareLoc ?? "?")）", en: "Exit region mismatch (IP=\(c.countryCode ?? "?") / Apple=\(probes.pepGcc ?? "?") / CF=\(c.cloudflareLoc ?? "?"))"))
        }

        // 3. Local security & leak signals
        if probes.appleMITMDetected {
            score -= 35
            caps.append(35)
            issues.append(L("检测到 Apple 域名 HTTPS MITM 解密拦截（会破坏 PCC/Siri）", ja: "Apple ドメインへの HTTPS MITM 復号を検出（PCC/Siri が動作不可になります）", en: "Apple HTTPS MITM decryption detected (breaks PCC & Siri)"))
        }
        if !probes.isDaemonTrafficRouted {
            score -= 15
            if probes.proxyMode == .directOrRouter {
                issues.append(L("当前未检测到海外代理或旁路由接管，系统后台直连国内（请开启代理 TUN / 增强模式）", ja: "海外プロキシまたは透過ルーターを検出できず、システム通信が直接接続されています（TUN / 拡張モードを有効にしてください）", en: "No overseas proxy or transparent router detected; system daemons connect directly (enable TUN / Enhanced Mode)"))
            } else {
                issues.append(L("仅开系统代理未开 TUN，系统后台流量可能直连国内", ja: "システムプロキシのみで TUN がオフのため、システムデーモンが直接接続される可能性があります", en: "System proxy only without TUN; system daemons may connect directly"))
            }
        }
        if probes.ipv6BypassRisk {
            score -= 10
            issues.append(L("检测到物理网卡存在公网 IPv6 但 TUN 未接管，存在 IPv6 泄漏风险", ja: "物理インターフェースにグローバル IPv6 があり TUN 未経由のため、IPv6 リークの恐れがあります", en: "Global IPv6 on physical interface not routed through TUN (IPv6 leak risk)"))
        }
        let warpOn = (c.cloudflareWarp?.lowercased() == "on" || c.cloudflareWarp?.lowercased() == "plus")
        if warpOn {
            score -= 5
            issues.append(L("出口套用 Cloudflare WARP（共享出口易触发额外人机验证）", ja: "出口に Cloudflare WARP が使用されています（共有出口のため認証画面が増えることがあります）", en: "Exit uses Cloudflare WARP (shared exit may trigger extra CAPTCHAs)"))
        }

        for cap in caps {
            score = min(score, cap)
        }
        score = max(0, min(100, score))

        let grade: ProxyCleanlinessGrade
        switch score {
        case 80...100: grade = .excellent
        case 60...79: grade = .good
        case 40...59: grade = .fair
        default: grade = .poor
        }

        // 4. Build 6 compact scannable metrics
        let scoreDetail: String = {
            if let fraud = c.fraudScore {
                return L("\(score)/100（风险分 \(fraud)）", ja: "\(score)/100（リスク \(fraud)）", en: "\(score)/100 (Risk \(fraud))")
            }
            return L("\(score)/100（基础估分）", ja: "\(score)/100（簡易推定）", en: "\(score)/100 (Estimated)")
        }()
        let scoreStatus: CheckItemStatus = score >= 60 ? .pass : (score >= 40 ? .warning : .fail)

        let ipTypeStatus: CheckItemStatus = (c.isResidential == true) ? .pass : (c.isResidential == false ? .info : .info)
        let ipOriginStatus: CheckItemStatus = (c.isBroadcast == false) ? .pass : .info

        let exitValue: String
        let exitStatus: CheckItemStatus
        if hasChinaExit {
            exitValue = L("疑似送中（\(uniqueCountries.sorted().joined(separator: "/"))）", ja: "CN ルート検出（\(uniqueCountries.sorted().joined(separator: "/"))）", en: "CN Route (\(uniqueCountries.sorted().joined(separator: "/")))")
            exitStatus = .fail
        } else if countriesDiffer {
            let p1 = c.countryCode.map { "IP:\($0)" }
            let p2 = probes.pepGcc.map { "Apple:\($0)" }
            let p3 = c.cloudflareLoc.map { "AI:\($0)" }
            exitValue = [p1, p2, p3].compactMap { $0 }.joined(separator: " ")
            exitStatus = .warning
        } else if let only = uniqueCountries.first {
            exitValue = c.splitExitIPDetected
                ? L("同国分流（\(only)）", ja: "同国内分散（\(only)）", en: "Same Country Split (\(only))")
                : L("完全一致（\(only)）", ja: "完全一致（\(only)）", en: "Consistent (\(only))")
            exitStatus = CompanionParsers.openAIUnsupportedLocations.contains(only) ? .warning : .pass
        } else {
            exitValue = L("未知", ja: "不明", en: "Unknown")
            exitStatus = .info
        }

        let tunnelValue: String
        let tunnelStatus: CheckItemStatus
        if !probes.isDaemonTrafficRouted {
            tunnelValue = probes.proxyMode == .directOrRouter
                ? L("直连国内（未开代理）", ja: "直接接続（プロキシ未検出）", en: "Direct (No Proxy)")
                : L("仅系统代理（未开 TUN）", ja: "システムプロキシのみ（TUN オフ）", en: "System Proxy Only (No TUN)")
            tunnelStatus = .fail
        } else if probes.ipv6BypassRisk {
            tunnelValue = L("IPv6 旁路泄漏风险", ja: "IPv6 バイパスリークの恐れ", en: "IPv6 Bypass Leak Risk")
            tunnelStatus = .warning
        } else if warpOn {
            tunnelValue = L("已接管 · 套用 WARP", ja: "経由済み · WARP 併用", en: "Routed · WARP Active")
            tunnelStatus = .warning
        } else {
            tunnelValue = L("\(probes.proxyMode.shortLabel) · 无泄漏", ja: "\(probes.proxyMode.shortLabel) · リークなし", en: "\(probes.proxyMode.shortLabel) · No Leak")
            tunnelStatus = .pass
        }

        let aiSecValue: String
        let aiSecStatus: CheckItemStatus
        if probes.appleMITMDetected {
            aiSecValue = L("检出 Apple MITM 拦截", ja: "Apple MITM 傍受を検出", en: "Apple MITM Detected")
            aiSecStatus = .fail
        } else if !probes.chatgpt.isOK {
            aiSecValue = L("无 MITM · ChatGPT \(probes.chatgpt.shortText)", ja: "MITM なし · ChatGPT \(probes.chatgpt.shortText)", en: "No MITM · ChatGPT \(probes.chatgpt.shortText)")
            aiSecStatus = .warning
        } else if !probes.pccRelay.isOK || !probes.siri.isOK {
            aiSecValue = L("无 MITM · Siri/PCC 异常", ja: "MITM なし · Siri/PCC 異常", en: "No MITM · Siri/PCC Issue")
            aiSecStatus = .warning
        } else {
            aiSecValue = L("无 MITM · AI/PCC 连通", ja: "MITM なし · AI/PCC 正常", en: "No MITM · AI/PCC OK")
            aiSecStatus = .pass
        }

        let metrics: [ProxyCleanlinessMetric] = [
            ProxyCleanlinessMetric(title: L("纯净度评分", ja: "清浄度スコア", en: "Purity Score"), value: scoreDetail, status: scoreStatus),
            ProxyCleanlinessMetric(title: L("IP 类型", ja: "IP 種別", en: "IP Type"), value: c.ipTypeLabel, status: ipTypeStatus),
            ProxyCleanlinessMetric(title: L("原生 / 广播", ja: "ネイティブ / ブロードキャスト", en: "Native / Broadcast"), value: c.ipOriginLabel, status: ipOriginStatus),
            ProxyCleanlinessMetric(title: L("多出口一致性", ja: "出口地域の一致", en: "Exit Consistency"), value: exitValue, status: exitStatus),
            ProxyCleanlinessMetric(title: L("隧道与防泄漏", ja: "トンネル・リーク防止", en: "Tunnel & Leak Check"), value: tunnelValue, status: tunnelStatus),
            ProxyCleanlinessMetric(title: L("加密与 AI 连通", ja: "暗号化・AI 接続", en: "TLS & AI Access"), value: aiSecValue, status: aiSecStatus),
        ]

        // 5. Subtitle & actionable advice (redact real home city/ISP/ASN on CN exit OR local direct broadband)
        let redactHomeExit = shouldRedactLocalExitDetails(
            probes: probes,
            countrydWiFi: countrydWiFi,
            detectedProxyAppName: detectedProxyAppName
        )
        let subtitle: String
        if c.countryCode?.uppercased() == "CN" {
            subtitle = L("CN（国内直连，已自动隐藏城市、运营商与 IP）", ja: "CN（中国本土直接接続・プライバシー保護のため都市/ISP/IP を自動マスク済み）", en: "CN (Direct connection; city, ISP, and IP masked for privacy)")
        } else if redactHomeExit {
            let cc = (c.countryCode ?? probes.pepGcc ?? "").uppercased()
            let ccLabel = cc.isEmpty ? L("本地直连", ja: "ローカル直結", en: "Local Direct") : cc
            subtitle = L(
                "\(ccLabel)（本地直连，已自动隐藏城市、运营商、ASN 与 IP）",
                ja: "\(ccLabel)（直接接続・プライバシー保護のため都市/ISP/ASN/IP を自動マスク済み）",
                en: "\(ccLabel) (Local direct connection; city, ISP, ASN, and IP masked for privacy)"
            )
        } else {
            var subParts: [String] = [c.locationSummary]
            if !c.asnSummary.isEmpty { subParts.append(c.asnSummary) }
            if let masked = c.maskedIP { subParts.append(masked) }
            subtitle = subParts.joined(separator: " · ")
        }

        let advice: String
        if probes.appleMITMDetected {
            advice = L(
                "优先关闭代理里旧版 wloc 残留的 Apple HTTPS MITM 解密，否则 Siri / PCC 必然报错。",
                ja: "プロキシに残っている旧 wloc 由来の Apple HTTPS MITM 復号を最優先でオフにしてください。有効なままだと Siri / PCC が確実に失敗します。",
                en: "Disable leftover wloc Apple HTTPS MITM decryption in your proxy first, or Siri and PCC will fail."
            )
        } else if hasChinaExit {
            advice = L(
                "当前出口被识别为中国大陆（CN），请把节点切换到美国 / 日本 / 新加坡，并检查规则是否把 Apple 或测速域名误设为直连。",
                ja: "現在の出口が中国本土（CN）と判定されています。米国・日本・シンガポール等のノードへ切り替え、Apple 関連ドメインが誤って DIRECT になっていないか確認してください。",
                en: "Your exit is detected as Mainland China (CN). Switch to a US, Japan, or Singapore node and verify Apple domains are not set to DIRECT."
            )
        } else if !probes.isDaemonTrafficRouted {
            advice = probes.proxyMode == .directOrRouter
                ? L(
                    "当前未检测到海外代理或旁路由，请开启代理软件的 TUN / 增强模式并切换到美/日/新节点。",
                    ja: "海外プロキシまたは透過ルーターを検出できません。プロキシアプリの TUN / 拡張モードを有効にし、米国・日本・シンガポール等のノードへ切り替えてください。",
                    en: "No overseas proxy or transparent router detected. Enable TUN / Enhanced Mode and select a US, Japan, or Singapore node."
                )
                : L(
                    "当前仅开启 HTTP 系统代理，地图后台与 Siri/PCC 会绕过代理直连国内；请开启代理软件的 TUN / 增强模式。",
                    ja: "現在は HTTP システムプロキシのみ有効なため、マップや Siri/PCC のデーモンが迂回してしまいます。プロキシアプリの TUN / 拡張モードを有効にしてください。",
                    en: "Only HTTP system proxy is active, so Maps and Siri/PCC daemons bypass it. Enable TUN / Enhanced Mode in your proxy."
                )
        } else if score < 40 {
            advice = L(
                "当前节点风险分偏高（共享/滥用 IP 或地区受限），易导致 ChatGPT 报不可用或频繁人机验证，建议换低风险美/日/新节点。",
                ja: "現在のノードはリスクスコアが高いか地域制限を受けています。ChatGPT エラーや認証画面が頻発しやすいため、低リスクの米国・日本・シンガポールノードへの変更をおすすめします。",
                en: "This node has a high risk score or regional restrictions, which often causes ChatGPT errors or CAPTCHAs. Switch to a cleaner US, Japan, or Singapore node."
            )
        } else if score < 60 {
            advice = L(
                "节点基本可用但纯净度一般（\(issues.first ?? "共享机房风控略高")）；如遇 AI 服务报错或频繁弹窗验证，建议切换更干净的节点。",
                ja: "基本利用は可能ですが清浄度は標準レベルです（\(issues.first ?? "共有サーバー判定がやや高め")）。AI エラーや認証が増える場合は、よりクリーンなノードへ切り替えてください。",
                en: "Usable, but IP purity is fair (\(issues.first ?? "elevated shared datacenter risk")). Switch to a cleaner node if AI services fail or show frequent CAPTCHAs."
            )
        } else if c.isResidential == false || c.isBroadcast == true {
            advice = L(
                "当前节点干净可用，Apple 智能 / ChatGPT / News 均可稳定运行；属机房或广播 IP，若少数网站弹验证可改选原生住宅节点。",
                ja: "現在のノードは良好で、Apple Intelligence / ChatGPT / News とも安定動作します。データセンター／ブロードキャスト IP のため、一部サイトで認証が出る場合はネイティブ住宅回線をお試しください。",
                en: "This node is clean and works reliably for Apple Intelligence, ChatGPT, and Apple News. Because it is a datacenter or broadcast IP, switch to a native residential node if sites prompt for verification."
            )
        } else {
            advice = L(
                "当前节点非常干净（低风险原生/住宅质量且出口一致、无泄漏），可放心稳定使用全套外区与 AI 服务。",
                ja: "現在のノードは非常に良好です（低リスクのネイティブ／住宅品質・出口一致・リークなし）。海外向け Apple サービスと AI 機能を安心して利用できます。",
                en: "This node is very clean (low-risk native/residential quality, consistent exit, no leaks) and ready for all overseas Apple and AI services."
            )
        }

        let topbarLabel = L("纯净度 \(score) · \(grade.shortLabel)", ja: "清浄度 \(score) · \(grade.shortLabel)", en: "Purity \(score) · \(grade.shortLabel)")
        return ProxyCleanlinessReport(
            grade: grade,
            purityScore: score,
            headline: L("\(grade.label) · \(score) 分", ja: "\(grade.label) · \(score) 点", en: "\(grade.label) · \(score) pts"),
            subtitle: subtitle,
            advice: advice,
            metrics: metrics,
            topbarLabel: topbarLabel,
            issues: issues
        )
    }
}

struct NetworkProbeSnapshot: Equatable {
    let pepGcc: String?
    let pepGccDirect: String? // Only probed when proxyMode == .systemProxyOnly
    let mapsTile: ProbeOutcome
    let siri: ProbeOutcome
    let pccRelay: ProbeOutcome
    let chatgpt: ProbeOutcome
    let privateRelay: ProbeOutcome
    let fakeIPDetected: Bool
    let ipv6BypassRisk: Bool
    let customTrustedCACount: Int
    let appleMITMDetected: Bool
    let appleTLSIssuer: String?
    let proxyMode: ProxyModeKind
    let cleanliness: ProxyCleanlinessSnapshot
    let appleCDN: AppleCDNProbeSnapshot

    init(
        pepGcc: String?,
        pepGccDirect: String?,
        mapsTile: ProbeOutcome,
        siri: ProbeOutcome,
        pccRelay: ProbeOutcome,
        chatgpt: ProbeOutcome,
        privateRelay: ProbeOutcome,
        fakeIPDetected: Bool,
        ipv6BypassRisk: Bool,
        customTrustedCACount: Int,
        appleMITMDetected: Bool,
        appleTLSIssuer: String?,
        proxyMode: ProxyModeKind,
        cleanliness: ProxyCleanlinessSnapshot = .empty,
        appleCDN: AppleCDNProbeSnapshot = .empty
    ) {
        self.pepGcc = pepGcc
        self.pepGccDirect = pepGccDirect
        self.mapsTile = mapsTile
        self.siri = siri
        self.pccRelay = pccRelay
        self.chatgpt = chatgpt
        self.privateRelay = privateRelay
        self.fakeIPDetected = fakeIPDetected
        self.ipv6BypassRisk = ipv6BypassRisk
        self.customTrustedCACount = customTrustedCACount
        self.appleMITMDetected = appleMITMDetected
        self.appleTLSIssuer = appleTLSIssuer
        self.proxyMode = proxyMode
        self.cleanliness = cleanliness
        self.appleCDN = appleCDN
    }

    // Convenience accessors
    var mapsTileReachable: Bool? { outcomeBool(mapsTile) }
    var siriReachable: Bool? { outcomeBool(siri) }
    var pccRelayReachable: Bool? { outcomeBool(pccRelay) }
    var chatgptReachable: Bool? { outcomeBool(chatgpt) }
    var privateRelayReachable: Bool? { outcomeBool(privateRelay) }

    /// True when system daemons (geod / Siri / PCC / News) are routed outside CN:
    /// - TUN / Enhanced mode routes system daemons directly;
    /// - System-proxy-only passes only when a direct (non-HTTP-proxy) pep/gcc probe exits overseas (e.g. transparent router);
    /// - Direct / router mode passes ONLY when pep/gcc or Cloudflare trace confirms an overseas exit (never on bare CN direct).
    var isDaemonTrafficRouted: Bool {
        switch proxyMode {
        case .tunActive, .tunAndSystemProxy:
            return true
        case .systemProxyOnly:
            if let direct = pepGccDirect, !direct.isEmpty, direct != "CN" { return true }
            return false
        case .directOrRouter:
            if pepGcc == "CN" { return false }
            if let pep = pepGcc, !pep.isEmpty { return true }
            if let cf = cleanliness.cloudflareLoc, !cf.isEmpty, cf != "CN" { return true }
            return false
        }
    }

    private func outcomeBool(_ o: ProbeOutcome) -> Bool? {
        switch o {
        case .pending: return nil
        case .ok: return true
        case .blocked, .timeout, .failed: return false
        }
    }

    static let empty = NetworkProbeSnapshot(
        pepGcc: nil,
        pepGccDirect: nil,
        mapsTile: .pending,
        siri: .pending,
        pccRelay: .pending,
        chatgpt: .pending,
        privateRelay: .pending,
        fakeIPDetected: false,
        ipv6BypassRisk: false,
        customTrustedCACount: 0,
        appleMITMDetected: false,
        appleTLSIssuer: nil,
        proxyMode: .directOrRouter
    )
}

enum SystemQwenExtensionState: String, Equatable {
    /// System Settings → Apple Intelligence & Siri → 扩展 → 千问 is confirmed ON.
    case enabled
    /// Confirmed OFF (or stale unavailable ChatGPT selection while Qwen has never been enabled).
    case disabled
    /// Pre-27.3 macOS or preference domains absent/unreadable.
    case unknown
}

struct SystemEnvironmentSnapshot: Equatable {
    let hardwareModel: String
    let architecture: String
    let isAppleSilicon: Bool
    let osVersionString: String
    let osMajorVersion: Int
    let osMinorVersion: Int
    let osBuildVersion: String
    let isBetaOS: Bool
    let regionClass: DeviceRegionClass
    let sip: SIPStatusInfo
    let hasRegionSpoofKext: Bool
    let amfiBypassDetected: Bool
    let macGPS: MacGPSInstallInfo?
    let detectedProxyClient: ProxyClientKind?
    let detectedProxyAppName: String?
    let detectedProxyAppPath: String?
    let primaryLanguage: String
    let localeIdentifier: String
    let systemRegionCode: String
    let countrydPresent: Bool
    let countrydLocked: Bool
    let countrydCombined: [String]
    let countrydWiFi: [String]
    let countrydGeoIP: [String]
    let geoServicesCountryCode: String?
    let tileGroupStatus: ActiveTileGroupStatus
    let eligibility: EligibilitySnapshot
    let eligibilityLockedFiles: [EligibilityLockedFile]
    let probes: NetworkProbeSnapshot
    let appleCDNSpeedup: AppleCDNSpeedupState
    let qwenBridge: QwenBridgePublicStatus
    let systemQwenExtension: SystemQwenExtensionState
    let qwenBridgeHelperOutdated: Bool

    var supportsAppleIntelligenceOS: Bool {
        osMajorVersion > 15 || (osMajorVersion == 15 && osMinorVersion >= 1)
    }

    var supportsChatGPTExtensionOS: Bool {
        osMajorVersion > 15 || (osMajorVersion == 15 && osMinorVersion >= 2)
    }

    var supportsChineseAppleIntelligenceOS: Bool {
        osMajorVersion > 15 || (osMajorVersion == 15 && osMinorVersion >= 4)
    }

    /// macOS 15.4+ added Apple Intelligence support for Simplified Chinese, Japanese, Korean, French, German, etc.
    var supportsExtendedAppleIntelligenceLanguagesOS: Bool {
        supportsChineseAppleIntelligenceOS
    }

    /// macOS 27.3+ shipped Mainland China Apple Intelligence with Qwen (Snowflake) as the China-track partner.
    var supportsChinaAITrackOS: Bool {
        osMajorVersion > 27 || (osMajorVersion == 27 && osMinorVersion >= 3)
    }

    /// Matches the account+location branch of Apple's `ChinaPolicy` (`COUNTRY_BILLING == CN && COUNTRY_LOCATION == CN`).
    var isChinaBillingAndLocationTrack: Bool {
        eligibility.effectiveAppStoreRegion == "CN"
            && (countrydCombined.contains("CN") || eligibility.countryLocationCodes.contains("CN"))
    }

    /// True when the OS actually ships macOS 27.3+'s China Qwen extension track (never triggered by macOS 26.x FOUNDATION_MODELS alone).
    var isOnQwenTrackOS: Bool {
        supportsChinaAITrackOS
            || eligibility.bembidion != nil
            || eligibility.aiLabeling != nil
            || eligibility.isGmsOptedInChinaRegion
    }

    /// True when hardware (`CH/A`), account+location (`CN`+`CN`), or live `eligibilityd`/`gms` state locks Apple Intelligence
    /// onto the Mainland China track instead of global (`RoW` / ChatGPT).
    var isChinaAITrackBlockingChatGPT: Bool {
        eligibility.isChinaAITrackActive
            || regionClass.isChinaMainland
            || isChinaBillingAndLocationTrack
    }

    /// True when this Mac actually runs the macOS 27.3+ China Qwen AI track where zero-SIP QwenBridge applies
    /// (or QwenBridge is already installed). Non-27.3 Macs (macOS 15 / 26 / 27.2), Intel Macs, and overseas
    /// RoW Macs stay completely clean without QwenBridge UI.
    var isEligibleForQwenBridgeUI: Bool {
        if qwenBridge.installed { return true }
        guard isAppleSilicon else { return false }
        return isOnQwenTrackOS && isChinaAITrackBlockingChatGPT
    }

    var aiRegionTrackReportCode: String {
        if isChinaAITrackBlockingChatGPT {
            if !isOnQwenTrackOS {
                return "CN"
            }
            return eligibility.hasStaleChinaGmsCacheAfterEligibilityCleared ? "CN_STALE_GMS(Qwen)" : "CN(Qwen)"
        }
        if let gms = eligibility.gmsOptedInRegion, !gms.isEmpty {
            return gms
        }
        if let bm = eligibility.bembidion, !bm.isEligible {
            return "RoW"
        }
        return "unknown"
    }

    init(
        hardwareModel: String,
        architecture: String,
        isAppleSilicon: Bool,
        osVersionString: String,
        osMajorVersion: Int? = nil,
        osMinorVersion: Int? = nil,
        osBuildVersion: String? = nil,
        isBetaOS: Bool? = nil,
        regionClass: DeviceRegionClass,
        sip: SIPStatusInfo,
        hasRegionSpoofKext: Bool,
        amfiBypassDetected: Bool,
        macGPS: MacGPSInstallInfo?,
        detectedProxyClient: ProxyClientKind?,
        detectedProxyAppName: String?,
        detectedProxyAppPath: String?,
        primaryLanguage: String,
        localeIdentifier: String,
        systemRegionCode: String,
        countrydPresent: Bool,
        countrydLocked: Bool,
        countrydCombined: [String],
        countrydWiFi: [String],
        countrydGeoIP: [String],
        geoServicesCountryCode: String?,
        tileGroupStatus: ActiveTileGroupStatus,
        eligibility: EligibilitySnapshot,
        eligibilityLockedFiles: [EligibilityLockedFile] = [],
        probes: NetworkProbeSnapshot,
        appleCDNSpeedup: AppleCDNSpeedupState = .empty,
        qwenBridge: QwenBridgePublicStatus = .notInstalled,
        systemQwenExtension: SystemQwenExtensionState = .unknown,
        qwenBridgeHelperOutdated: Bool = false
    ) {
        let parsedVer = CompanionParsers.parseOSVersion(from: osVersionString)
        let resolvedBuild = osBuildVersion ?? parsedVer.build
        self.hardwareModel = hardwareModel
        self.architecture = architecture
        self.isAppleSilicon = isAppleSilicon
        self.osVersionString = osVersionString
        self.osMajorVersion = osMajorVersion ?? parsedVer.major
        self.osMinorVersion = osMinorVersion ?? parsedVer.minor
        self.osBuildVersion = resolvedBuild
        self.isBetaOS = isBetaOS ?? CompanionParsers.isBetaOS(buildVersion: resolvedBuild, versionString: osVersionString, seedEnrolled: false)
        self.regionClass = regionClass
        self.sip = sip
        self.hasRegionSpoofKext = hasRegionSpoofKext
        self.amfiBypassDetected = amfiBypassDetected
        self.macGPS = macGPS
        self.detectedProxyClient = detectedProxyClient
        self.detectedProxyAppName = detectedProxyAppName
        self.detectedProxyAppPath = detectedProxyAppPath
        self.primaryLanguage = primaryLanguage
        self.localeIdentifier = localeIdentifier
        self.systemRegionCode = systemRegionCode
        self.countrydPresent = countrydPresent
        self.countrydLocked = countrydLocked
        self.countrydCombined = countrydCombined
        self.countrydWiFi = countrydWiFi
        self.countrydGeoIP = countrydGeoIP
        self.geoServicesCountryCode = geoServicesCountryCode
        self.tileGroupStatus = tileGroupStatus
        self.eligibility = eligibility
        self.eligibilityLockedFiles = eligibilityLockedFiles
        self.probes = probes
        self.appleCDNSpeedup = appleCDNSpeedup
        self.qwenBridge = qwenBridge
        self.systemQwenExtension = systemQwenExtension
        self.qwenBridgeHelperOutdated = qwenBridgeHelperOutdated
    }

    var macGPSInstalledPath: String? { macGPS?.path }

    /// True when the Mac appears to be physically outside Mainland China on a non-CN network
    /// (e.g. local Japan/US/EU user), so zero-sudo region switches should never escalate to GPS spoofing.
    var isLikelyNonChinaLocalEnvironment: Bool {
        !countrydCombined.contains("CN")
            && !countrydWiFi.contains("CN")
            && !eligibility.isCountryLocationBlockedByEligibility
            && probes.pepGcc != nil
            && probes.pepGcc != "CN"
    }
}

enum CompanionParsers {
    /// Zero-sudo detection of whether macOS 27.3+ System Settings → Apple Intelligence & Siri →
    /// 扩展 → 千问（「使用千问」）has been enabled.
    /// Reads `com.apple.siri.generativeassistantsettings` (`isEnabled`) and
    /// `com.apple.generativepartnerservicesettings` (`selectedLLMId`, `AllLLMUISettings`).
    static func parseSystemQwenExtensionState(
        assistantSettings: [String: Any]?,
        partnerSettings: [String: Any]?
    ) -> SystemQwenExtensionState {
        guard assistantSettings != nil || partnerSettings != nil else { return .unknown }
        let assistantEnabled: Bool? = {
            if let b = assistantSettings?["isEnabled"] as? Bool { return b }
            if let n = assistantSettings?["isEnabled"] as? NSNumber { return n.boolValue }
            return nil
        }()
        let selectedLLM = (partnerSettings?["selectedLLMId"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let allSettings = partnerSettings?["AllLLMUISettings"] as? [String: Any]
        let snowflake = allSettings?["com.apple.external.snowflake"] as? [String: Any]
        let snowflakeCount: Int? = {
            if let i = snowflake?["enablementCount"] as? Int { return i }
            if let n = snowflake?["enablementCount"] as? NSNumber { return n.intValue }
            return nil
        }()
        let snowflakeUnavailable: Bool = {
            if let b = snowflake?["unavailable"] as? Bool { return b }
            if let n = snowflake?["unavailable"] as? NSNumber { return n.boolValue }
            return false
        }()
        let chatgpt = allSettings?["com.apple.openai.chatgpt"] as? [String: Any]
        let chatgptUnavailable: Bool = {
            if let b = chatgpt?["unavailable"] as? Bool { return b }
            if let n = chatgpt?["unavailable"] as? NSNumber { return n.boolValue }
            return false
        }()

        if let enabled = assistantEnabled {
            if !enabled {
                return .disabled
            }
            if selectedLLM == "com.apple.external.snowflake" {
                return snowflakeUnavailable ? .disabled : .enabled
            }
            if selectedLLM == "com.apple.openai.chatgpt", chatgptUnavailable, (snowflakeCount ?? 0) == 0 {
                return .disabled
            }
            return .enabled
        }

        if selectedLLM == "com.apple.external.snowflake" && !snowflakeUnavailable && (snowflakeCount ?? 0) > 0 {
            return .enabled
        }
        if snowflake != nil && (snowflakeCount ?? 0) == 0 {
            return .disabled
        }
        return .unknown
    }

    static let newsSupportedRegions: Set<String> = ["US", "GB", "CA", "AU"]
    static let openAIUnsupportedLocations: Set<String> = ["CN", "HK", "MO", "RU", "BY", "KP", "IR", "SY", "CU"]

    static func parseOSVersion(from versionString: String) -> (major: Int, minor: Int, build: String) {
        var major = 15
        var minor = 4
        if let m = versionString.range(of: #"\b(\d+)\.(\d+)"#, options: .regularExpression) {
            let parts = versionString[m].split(separator: ".")
            if parts.count >= 2, let maj = Int(parts[0]), let min = Int(parts[1]) {
                major = maj
                minor = min
            }
        }
        var build = ""
        if let bm = versionString.range(of: #"Build\s+([0-9A-Za-z]+)"#, options: .regularExpression) {
            build = versionString[bm].replacingOccurrences(of: "Build", with: "").trimmingCharacters(in: .whitespaces)
        }
        return (major, minor, build)
    }

    /// Detects macOS Developer / Public Beta builds using Apple's seed build pattern (e.g. 27A5260k, 26A5316e),
    /// explicit "beta" labels, or active SeedEnrollment.
    static func isBetaOS(buildVersion: String, versionString: String, seedEnrolled: Bool) -> Bool {
        if versionString.localizedCaseInsensitiveContains("beta") { return true }
        let trimmed = buildVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.range(of: #"^\d+[A-Z]5\d{2,}[a-z]$"#, options: .regularExpression) != nil {
            return true
        }
        return seedEnrolled
    }

    /// Detects explicit AMFI bypass boot-args while ignoring explicit "=0" disable values,
    /// and catches the equivalent "amfi=0x80" flag.
    static func hasAMFIBypassBootArg(_ rawBootArgs: String) -> Bool {
        if rawBootArgs.range(of: #"(^|\s)amfi_get_out_of_my_way(=0x[0-9a-fA-F]*[1-9a-fA-F][0-9a-fA-F]*|=[1-9][0-9]*)?(\s|$)"#, options: .regularExpression) != nil {
            return true
        }
        if rawBootArgs.range(of: #"(^|\s)amfi=0x80(\s|$)"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return true
        }
        return false
    }

    static func classifyRegionInfo(_ rawCode: String?, hasRegionSpoofKext: Bool = false) -> DeviceRegionClass {
        let cleaned = (rawCode ?? "")
            .replacingOccurrences(of: "\0", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        if cleaned == "CH/A" || cleaned == "CH" || cleaned.hasPrefix("CH/") {
            return .chinaMainland(code: cleaned)
        }
        if hasRegionSpoofKext {
            return .spoofedByKext(code: cleaned.isEmpty ? "LL/A" : cleaned)
        }
        guard !cleaned.isEmpty else { return .unknown }
        return .nativeOverseas(code: cleaned)
    }

    static func parseCSRUtilOutput(_ output: String) -> SIPStatusInfo {
        let lower = output.lowercased()
        let firstLine = output
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown"
        let isCustom = lower.contains("custom configuration")
        let isDisabled = lower.contains("status: disabled")
        let isEnabled = lower.contains("status: enabled")
        let kextDisabled = isDisabled || lower.contains("kext signing: disabled")
        return SIPStatusInfo(
            rawSummary: firstLine,
            isEnabled: isEnabled,
            isCustom: isCustom,
            kextSigningDisabled: kextDisabled
        )
    }

    static func classifyProxyMode(
        httpEnabled: Bool,
        httpsEnabled: Bool,
        socksEnabled: Bool,
        pacEnabled: Bool,
        activeIPv4UtunCount: Int
    ) -> ProxyModeKind {
        let hasSystemProxy = httpEnabled || httpsEnabled || socksEnabled || pacEnabled
        if activeIPv4UtunCount > 0 {
            return hasSystemProxy ? .tunAndSystemProxy : .tunActive
        }
        if hasSystemProxy { return .systemProxyOnly }
        return .directOrRouter
    }

    static func isFakeIPv4(_ address: String) -> Bool {
        let parts = address.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".")
        guard parts.count == 4,
              let a = Int(parts[0]), let b = Int(parts[1]),
              let c = Int(parts[2]), let d = Int(parts[3]),
              (0...255).contains(c), (0...255).contains(d) else { return false }
        return a == 198 && (b == 18 || b == 19)
    }

    /// Recognizes IPv4 addresses commonly assigned to local proxy TUN utun interfaces:
    /// - 198.18.0.0/15 (Clash Verge / Mihomo / Surge / Stash / Shadowrocket)
    /// - 172.18.0.0/15 (sing-box / SFM / FlClash / Hiddify default 172.19.0.1/30)
    static func isLikelyProxyTUNIPv4(_ address: String) -> Bool {
        if isFakeIPv4(address) { return true }
        let parts = address.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".")
        guard parts.count == 4,
              let a = Int(parts[0]), let b = Int(parts[1]),
              let c = Int(parts[2]), let d = Int(parts[3]),
              (0...255).contains(c), (0...255).contains(d) else { return false }
        return a == 172 && (b == 18 || b == 19)
    }

    /// Inspects a TLS certificate chain for `.apple.com` / `.icloud.com` hosts.
    /// IMPORTANT: Drops `summaries[0]` (the leaf cert, whose CN always contains `.apple.com` even when forged by MITM!)
    /// and inspects ONLY issuer/root CA entries.
    static func inspectAppleTLSChain(summaries: [String], trusted: Bool) -> (detected: Bool, issuer: String?) {
        guard !summaries.isEmpty else { return (false, nil) }
        let issuers = Array(summaries.dropFirst())
        let issuerSummary = issuers.first ?? summaries.first ?? ""
        let knownGenuineCAs = [
            "apple", "digicert", "entrust", "globalsign", "sectigo",
            "usertrust", "aaa certificate", "comodo", "geotrust",
            "baltimore", "isrg", "let's encrypt", "cloudflare", "fastly",
        ]
        if issuers.isEmpty {
            // Self-signed leaf with no issuer chain on an Apple domain: only flag as MITM if system trusted it.
            return (trusted, issuerSummary.isEmpty ? L("自签名证书", ja: "自己署名証明書", en: "Self-signed certificate") : issuerSummary)
        }
        let issuerLower = issuers.joined(separator: " | ").lowercased()
        let looksGenuine = knownGenuineCAs.contains { issuerLower.contains($0) }
        if !looksGenuine {
            return (true, issuerSummary.isEmpty ? L("非 Apple 根证书", ja: "非 Apple ルート証明書", en: "Non-Apple root CA") : issuerSummary)
        }
        return (false, issuerSummary)
    }

    static func extractRegionCode(from localeIdentifier: String) -> String {
        let loc = Locale(identifier: localeIdentifier)
        if #available(macOS 13.0, *) {
            return loc.region?.identifier.uppercased() ?? ""
        } else {
            return (loc.regionCode ?? "").uppercased()
        }
    }

    /// Host-first ActiveTileGroup.pbd classification (fixes P0-1):
    /// Real macOS international ActiveTileGroup.pbd contains 40+ gspe*-ssl.ls.apple.com hosts AND a residual
    /// revgeo "autonavi" attribution string. Explicit -cn-ssl hosts take precedence, then intl hosts, then autonavi fallback.
    static func inspectActiveTileGroup(data: Data?) -> ActiveTileGroupStatus {
        guard let data, !data.isEmpty else { return .missing }
        let hasCNHost = data.range(of: Data("gspe19-cn-ssl".utf8)) != nil
            || data.range(of: Data("gspe21-cn-ssl".utf8)) != nil
            || data.range(of: Data("gspe35-cn-ssl".utf8)) != nil
        if hasCNHost { return .chinaAutoNavi }
        let hasIntlHost = data.range(of: Data("gspe19-ssl.ls.apple.com".utf8)) != nil
            || data.range(of: Data("gspe21-ssl.ls.apple.com".utf8)) != nil
            || data.range(of: Data("gspe35-ssl.ls.apple.com".utf8)) != nil
            || data.range(of: Data("gspe79-ssl.ls.apple.com".utf8)) != nil
        if hasIntlHost { return .international }
        if data.range(of: Data("autonavi".utf8)) != nil { return .chinaAutoNavi }
        return .unknown(sizeBytes: data.count)
    }

    static func maskIPAddress(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let v4 = trimmed.split(separator: ".")
        if v4.count == 4, v4.allSatisfy({ Int($0).map { (0...255).contains($0) } ?? false }) {
            return "\(v4[0]).\(v4[1]).*.*"
        }
        if trimmed.contains(":") {
            let v6 = trimmed.split(separator: ":", omittingEmptySubsequences: false)
            if v6.count >= 3 {
                return "\(v6[0]):\(v6[1]):*:*"
            }
        }
        return nil
    }

    static func parseCloudflareTrace(_ body: String) -> (loc: String?, colo: String?, warp: String?, ip: String?) {
        var loc: String?
        var colo: String?
        var warp: String?
        var ip: String?
        for rawLine in body.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("loc=") {
                let code = String(line.dropFirst(4)).uppercased()
                if code.count == 2 && code.unicodeScalars.allSatisfy({ $0.value >= 65 && $0.value <= 90 }) {
                    loc = code
                }
            } else if line.hasPrefix("colo=") {
                let val = String(line.dropFirst(5)).uppercased()
                if !val.isEmpty { colo = val }
            } else if line.hasPrefix("warp=") {
                let val = String(line.dropFirst(5)).lowercased()
                if !val.isEmpty { warp = val }
            } else if line.hasPrefix("ip=") {
                let val = String(line.dropFirst(3)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !val.isEmpty { ip = val }
            }
        }
        return (loc, colo, warp, ip)
    }

    static func parseCloudflareTraceLocation(_ body: String) -> String? {
        parseCloudflareTrace(body).loc
    }

    static func parseIPPureJSON(_ data: Data) -> (
        rawIP: String?,
        countryCode: String?,
        region: String?,
        city: String?,
        asn: Int?,
        org: String?,
        fraudScore: Int?,
        isResidential: Bool?,
        isBroadcast: Bool?
    )? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let rawIP = (obj["ip"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let ccRaw = (obj["countryCode"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cc = (ccRaw?.count == 2) ? ccRaw : nil
        let region = (obj["region"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let city = (obj["city"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let asn = (obj["asn"] as? Int) ?? (obj["asn"] as? String).flatMap(Int.init)
        let org = (obj["asOrganization"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fraudScore: Int? = {
            if let i = obj["fraudScore"] as? Int { return max(0, min(100, i)) }
            if let d = obj["fraudScore"] as? Double { return max(0, min(100, Int(d.rounded()))) }
            return nil
        }()
        let isResidential = obj["isResidential"] as? Bool
        let isBroadcast = obj["isBroadcast"] as? Bool
        guard rawIP != nil || cc != nil || fraudScore != nil else { return nil }
        return (rawIP, cc, region, city, asn, org, fraudScore, isResidential, isBroadcast)
    }

    static func parseIPInfoJSON(_ data: Data) -> (
        rawIP: String?,
        countryCode: String?,
        region: String?,
        city: String?,
        asn: Int?,
        org: String?
    )? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let rawIP = (obj["ip"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let ccRaw = (obj["country"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cc = (ccRaw?.count == 2) ? ccRaw : nil
        let region = (obj["region"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let city = (obj["city"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        var asn: Int?
        var org: String?
        if let rawOrg = (obj["org"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !rawOrg.isEmpty {
            if rawOrg.uppercased().hasPrefix("AS") {
                let parts = rawOrg.split(separator: " ", maxSplits: 1).map(String.init)
                asn = Int(parts[0].dropFirst(2))
                org = parts.count > 1 ? parts[1] : rawOrg
            } else {
                org = rawOrg
            }
        }
        guard rawIP != nil || cc != nil else { return nil }
        return (rawIP, cc, region, city, asn, org)
    }

    /// Classifies `HEAD https://updates.cdn-apple.com/` into domestic fast direct vs slow overseas proxy.
    /// Uses TCP+TLS handshake latency (preferred over total HTTP RTT, because bare "/" often triggers a
    /// cache MISS back to S3 origin even on a fast 45-100ms domestic KS-CLOUD / Kunlun edge) plus CDN headers.
    static func classifyAppleCDNProbe(
        statusCode: Int?,
        headers: [String: String],
        handshakeMs: Int?,
        totalMs: Int?,
        fakeIP: Bool,
        errorDetail: String? = nil,
        allowSlowProxyHeuristic: Bool = true
    ) -> AppleCDNProbeSnapshot {
        guard statusCode != nil else {
            return AppleCDNProbeSnapshot(
                status: .failed(detail: errorDetail ?? L("连接失败", ja: "接続失敗", en: "Connection failed")),
                handshakeMs: handshakeMs,
                totalMs: totalMs,
                edgeHint: nil,
                fakeIPDetected: fakeIP
            )
        }

        let lowered = Dictionary(
            headers.map { ($0.key.lowercased(), $0.value.lowercased()) },
            uniquingKeysWith: { first, _ in first }
        )
        let allHeaderBlob = lowered.map { "\($0.key):\($0.value)" }.joined(separator: " | ")
        let effectiveMs = handshakeMs ?? totalMs ?? 0

        // 1. Domestic China CDN signatures take top priority (immune to bare "/" S3 origin MISS RTT!)
        let domesticMatch: String? = {
            if allHeaderBlob.contains("ks-cloud") || lowered["x-ksc-request-id"] != nil {
                return L("金山云国内 CDN", ja: "中国国内 CDN（KS-Cloud）", en: "China CDN (KS-Cloud)")
            }
            if allHeaderBlob.contains("kunlun") || allHeaderBlob.contains("alikunlun") || allHeaderBlob.contains("alicdn") || lowered["eagleid"] != nil || allHeaderBlob.contains("x-swift-") {
                return L("阿里昆仑国内 CDN", ja: "中国国内 CDN（Ali Kunlun）", en: "China CDN (Ali Kunlun)")
            }
            if allHeaderBlob.contains("qtlcdn") || allHeaderBlob.contains("chinanetcenter") || allHeaderBlob.contains("wswebpic") || allHeaderBlob.contains("wscdns") || allHeaderBlob.contains("lxdns") {
                return L("网宿国内 CDN", ja: "中国国内 CDN（Wangsu）", en: "China CDN (Wangsu)")
            }
            if allHeaderBlob.contains("cdngslb") || allHeaderBlob.contains("myqcloud") {
                return L("国内高速 CDN", ja: "国内高速 CDN", en: "Fast China CDN")
            }
            if ["cnsha", "cnbjs", "cncan", "cnszx", "cnpvg"].contains(where: { allHeaderBlob.contains($0) }) {
                return L("Apple 国内边缘", ja: "Apple 中国エッジ", en: "Apple China Edge")
            }
            return nil
        }()
        if let domesticEdge = domesticMatch {
            return AppleCDNProbeSnapshot(
                status: .fastDirect(edgeLabel: domesticEdge, handshakeMs: effectiveMs),
                handshakeMs: handshakeMs,
                totalMs: totalMs,
                edgeHint: domesticEdge,
                fakeIPDetected: fakeIP
            )
        }

        // 2. Overseas Apple edge / slow proxy signatures (e.g. uslax1-edge-fx-*.ts.apple.com)
        let overseasPrefixes: [(prefix: String, label: String)] = [
            ("uslax", L("美国洛杉矶边缘", ja: "米国ロサンゼルスエッジ", en: "US Los Angeles Edge")),
            ("ussjc", L("美国圣何塞边缘", ja: "米国サンノゼエッジ", en: "US San Jose Edge")),
            ("usmsc", L("美国边缘", ja: "米国エッジ", en: "US Edge")),
            ("usnyc", L("美国纽约边缘", ja: "米国ニューヨークエッジ", en: "US New York Edge")),
            ("usord", L("美国芝加哥边缘", ja: "米国シカゴエッジ", en: "US Chicago Edge")),
            ("usdfw", L("美国达拉斯边缘", ja: "米国ダラスエッジ", en: "US Dallas Edge")),
            ("ussea", L("美国西雅图边缘", ja: "米国シアトルエッジ", en: "US Seattle Edge")),
            ("usmia", L("美国迈阿密边缘", ja: "米国マイアミエッジ", en: "US Miami Edge")),
            ("usatl", L("美国亚特兰大边缘", ja: "米国アトランタエッジ", en: "US Atlanta Edge")),
            ("uswas", L("美国华盛顿边缘", ja: "米国ワシントンエッジ", en: "US Washington Edge")),
            ("eulon", L("英国伦敦边缘", ja: "英国ロンドンエッジ", en: "UK London Edge")),
            ("eufra", L("德国法兰克福边缘", ja: "ドイツ・フランクフルトエッジ", en: "Germany Frankfurt Edge")),
            ("euams", L("荷兰阿姆斯特丹边缘", ja: "オランダ・アムステルダムエッジ", en: "Netherlands Amsterdam Edge")),
            ("eupar", L("法国巴黎边缘", ja: "フランス・パリエッジ", en: "France Paris Edge")),
            ("jpnrt", L("日本东京边缘", ja: "日本・東京エッジ", en: "Japan Tokyo Edge")),
            ("jposa", L("日本大阪边缘", ja: "日本・大阪エッジ", en: "Japan Osaka Edge")),
            ("sgsin", L("新加坡边缘", ja: "シンガポールエッジ", en: "Singapore Edge")),
        ]
        let overseasEdge = overseasPrefixes.first(where: { allHeaderBlob.contains($0.prefix) })?.label
        let isSlow = effectiveMs >= 350

        // Never false-positive if user is physically overseas on direct broadband/hotel Wi-Fi,
        // on an ultra-fast <350ms line, or on a slow direct line without overseas-edge / Fake-IP evidence!
        if allowSlowProxyHeuristic && ((overseasEdge != nil && isSlow) || (fakeIP && isSlow)) {
            let edge = overseasEdge ?? L("Fake-IP 代理节点", ja: "Fake-IP プロキシノード", en: "Fake-IP Proxy Node")
            return AppleCDNProbeSnapshot(
                status: .slowProxied(edgeLabel: edge, handshakeMs: effectiveMs, fakeIP: fakeIP),
                handshakeMs: handshakeMs,
                totalMs: totalMs,
                edgeHint: edge,
                fakeIPDetected: fakeIP
            )
        }

        let fastEdge = overseasEdge ?? L("高速直连 CDN", ja: "高速直結 CDN", en: "Fast Direct CDN")
        return AppleCDNProbeSnapshot(
            status: .fastDirect(edgeLabel: fastEdge, handshakeMs: effectiveMs),
            handshakeMs: handshakeMs,
            totalMs: totalMs,
            edgeHint: fastEdge,
            fakeIPDetected: fakeIP
        )
    }

    static func classifyMapsTileResponse(statusCode: Int, headers: [String: String]) -> ProbeOutcome {
        if statusCode == 403 {
            let lowered = Dictionary(
                headers.map { ($0.key.lowercased(), $0.value.lowercased()) },
                uniquingKeysWith: { first, _ in first }
            )
            let server = lowered["server"] ?? ""
            let via = lowered["via"] ?? ""
            let xcdn = lowered["x-cdn"] ?? ""
            let isAppleOrFastlyCDN = server.contains("varnish")
                || server.contains("apple")
                || !xcdn.isEmpty
                || via.contains("varnish")
                || via.contains("apple")
            // gspe19-ssl.ls.apple.com on Fastly/Varnish normally returns HTTP 403 for bare root "/".
            if isAppleOrFastlyCDN {
                return .ok(detail: L("连通", ja: "接続OK", en: "Reachable"))
            }
            return .blocked(detail: "HTTP 403")
        }
        if (200...402).contains(statusCode) || statusCode == 404 {
            return .ok(detail: L("连通", ja: "接続OK", en: "Reachable"))
        }
        if [407, 429, 451].contains(statusCode) {
            return .blocked(detail: "HTTP \(statusCode)")
        }
        return .failed(detail: "HTTP \(statusCode)")
    }

    static func classifyChatGPTTrace(statusCode: Int, body: String) -> ProbeOutcome {
        if statusCode == 403 {
            return .blocked(detail: L("HTTP 403（地区/风控受限）", ja: "HTTP 403（地域・リスク制限）", en: "HTTP 403 (Region/Risk blocked)"))
        }
        if let loc = parseCloudflareTraceLocation(body) {
            if openAIUnsupportedLocations.contains(loc) {
                return .blocked(detail: L("出口 \(loc)（OpenAI 不支持）", ja: "出口 \(loc)（OpenAI 非対応）", en: "Exit \(loc) (Unsupported by OpenAI)"))
            }
            return .ok(detail: L("出口 \(loc)", ja: "出口 \(loc)", en: "Exit \(loc)"))
        }
        if (200...299).contains(statusCode) {
            return .ok(detail: L("可达", ja: "接続OK", en: "Reachable"))
        }
        return .failed(detail: "HTTP \(statusCode)")
    }

    private static func extractUID(_ value: Any?) -> Int? {
        guard let value else { return nil }
        if let dict = value as? [String: Any], let n = dict["CF$UID"] as? Int { return n }
        let s = String(describing: value)
        guard let range = s.range(of: #"value\s*=\s*(\d+)"#, options: .regularExpression) else { return nil }
        return Int(s[range].filter { $0.isASCII && $0.isNumber })
    }

    static func parseCountrydData(_ data: Data) -> (combined: [String], wifi: [String], geoIP: [String])? {
        guard let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let root = obj as? [String: Any],
              let objects = root["$objects"] as? [Any],
              let top = root["$top"] as? [String: Any],
              let rootIdx = extractUID(top["root"]),
              rootIdx >= 0, rootIdx < objects.count,
              let topDict = objects[rootIdx] as? [String: Any] else { return nil }
        func readList(_ key: String) -> [String] {
            guard let arrIdx = extractUID(topDict[key]), arrIdx > 0, arrIdx < objects.count,
                  let arrDict = objects[arrIdx] as? [String: Any],
                  let nsObjs = arrDict["NS.objects"] as? [Any] else { return [] }
            return nsObjs.compactMap { elem -> String? in
                guard let estIdx = extractUID(elem), estIdx > 0, estIdx < objects.count,
                      let est = objects[estIdx] as? [String: Any],
                      let ccIdx = extractUID(est["CountryCode"]), ccIdx > 0, ccIdx < objects.count,
                      let cc = objects[ccIdx] as? String else { return nil }
                return cc
            }
        }
        return (
            combined: readList("CombinedEstimate"),
            wifi: readList("LocalCountryEstimatesWiFiAPs"),
            geoIP: readList("LocalCountryEstimatesGeoIP")
        )
    }

    static func parseGeoServicesDirectStore(_ data: Data) -> String? {
        guard let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let root = obj as? [String: Any],
              let sourced = root["DeviceCountryCodeSourced"] as? [String: Any],
              let cc = sourced["cc"] as? String else { return nil }
        return cc
    }

    /// Parses /private/var/db/eligibilityd/eligibility.plist and eligibility_inputs.plist purely via PropertyListSerialization (zero sudo, zero private ObjC classes).
    static func parseEligibility(eligibilityData: Data?, inputsData: Data?, gmsOptedInRegion: String? = nil) -> EligibilitySnapshot {
        var domains: [String: EligibilityDomainInfo] = [:]
        if let eligibilityData,
           let obj = try? PropertyListSerialization.propertyList(from: eligibilityData, options: [], format: nil),
           let root = obj as? [String: Any] {
            for (domainKey, rawVal) in root {
                guard let dict = rawVal as? [String: Any],
                      let answer = dict["os_eligibility_answer_t"] as? Int else { continue }
                let status = dict["status"] as? [String: Int] ?? [:]
                let ctx = dict["context"] as? [String: Any]
                let siriLang = ctx?["OS_ELIGIBILITY_CONTEXT_ELIGIBLE_SIRI_LANGUAGE"] as? String
                let linwood = ctx?["OS_ELIGIBILITY_CONTEXT_LINWOOD_AVAILABILITY"] as? Int
                domains[domainKey] = EligibilityDomainInfo(
                    domain: domainKey,
                    answer: answer,
                    status: status,
                    eligibleSiriLanguage: siriLang,
                    linwoodAvailability: linwood
                )
            }
        }

        var locationCodes: [String] = []
        var locationSetter: String?
        var iCloudCC: String?
        var appStoreCC: String?
        var billingCC: String?
        var deviceLocale: String?
        var linwoodInput: Int?

        if let inputsData,
           let obj = try? PropertyListSerialization.propertyList(from: inputsData, options: [], format: nil),
           let root = obj as? [String: Any],
           let objects = root["$objects"] as? [Any],
           let top = root["$top"] as? [String: Any],
           let rootIdx = extractUID(top["root"]),
           rootIdx >= 0, rootIdx < objects.count,
           let rootDict = objects[rootIdx] as? [String: Any],
           let nsKeys = rootDict["NS.keys"] as? [Any],
           let nsVals = rootDict["NS.objects"] as? [Any],
           nsKeys.count == nsVals.count {

            func resolve(_ raw: Any?) -> Any? {
                guard let raw else { return nil }
                if let idx = extractUID(raw), idx >= 0, idx < objects.count {
                    let v = objects[idx]
                    if let s = v as? String, s == "$null" { return nil }
                    return v
                }
                if let s = raw as? String, s == "$null" { return nil }
                return raw
            }

            func resolveString(_ raw: Any?) -> String? {
                resolve(raw) as? String
            }

            func resolveStringArray(_ raw: Any?) -> [String] {
                guard let arrDict = resolve(raw) as? [String: Any],
                      let elems = arrDict["NS.objects"] as? [Any] else { return [] }
                return elems.compactMap { resolveString($0) }
            }

            for i in 0..<nsKeys.count {
                guard let key = resolveString(nsKeys[i]),
                      let valDict = resolve(nsVals[i]) as? [String: Any] else { continue }
                switch key {
                case "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION":
                    locationCodes = resolveStringArray(valDict["countryCodes"])
                    // Note Apple's literal typo "settingProccessName" in eligibilityd!
                    locationSetter = resolveString(valDict["settingProccessName"])
                        ?? resolveString(valDict["settingProcessName"])
                case "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING":
                    iCloudCC = resolveString(valDict["iCloudCountryCode"])
                    appStoreCC = resolveString(valDict["appStoreCountryCode"])
                    billingCC = resolveString(valDict["countryCode"])
                case "OS_ELIGIBILITY_INPUT_DEVICE_LOCALE":
                    deviceLocale = resolveString(valDict["deviceLocale"])
                case "OS_ELIGIBILITY_INPUT_HAS_LINWOOD":
                    linwoodInput = valDict["linwoodAvailability"] as? Int
                default:
                    break
                }
            }
        }

        let cleanedGmsRegion = gmsOptedInRegion?.trimmingCharacters(in: .whitespacesAndNewlines)
        return EligibilitySnapshot(
            greymatter: domains["OS_ELIGIBILITY_DOMAIN_GREYMATTER"],
            americium: domains["OS_ELIGIBILITY_DOMAIN_AMERICIUM"],
            foundationModels: domains["OS_ELIGIBILITY_DOMAIN_FOUNDATION_MODELS"],
            siriWithAppIntents: domains["OS_ELIGIBILITY_DOMAIN_SIRI_WITH_APP_INTENTS"],
            personalQA: domains["OS_ELIGIBILITY_DOMAIN_PERSONAL_QA"],
            bembidion: domains["OS_ELIGIBILITY_DOMAIN_BEMBIDION"],
            aiLabeling: domains["OS_ELIGIBILITY_DOMAIN_AI_LABELING"],
            gmsOptedInRegion: (cleanedGmsRegion?.isEmpty == false) ? cleanedGmsRegion : nil,
            countryLocationCodes: locationCodes,
            countryLocationSetter: locationSetter,
            iCloudCountryCode: iCloudCC,
            appStoreCountryCode: appStoreCC,
            billingCountryCode: billingCC,
            deviceLocaleInput: deviceLocale,
            linwoodAvailabilityInput: linwoodInput
        )
    }

    static func classifyEligibilitySummary(_ el: EligibilitySnapshot) -> String {
        guard el.hasAnyData else { return L("未能读取 eligibilityd（旧版 macOS 或尚未生成）", ja: "eligibilityd を読み取れません（旧 macOS または未生成）", en: "Unable to read eligibilityd (older macOS or not generated yet)") }
        var parts: [String] = []
        if el.isChinaAITrackActive {
            parts.append(L("AI 区域轨: 中国大陆（千问）", ja: "AI リージョン枠: 中国本土（Qwen）", en: "AI Track: China Mainland (Qwen)"))
        } else if let gms = el.gmsOptedInRegion, !gms.isEmpty {
            parts.append(L("AI 区域轨: \(gms)（海外）", ja: "AI リージョン枠: \(gms)（海外）", en: "AI Track: \(gms) (Overseas)"))
        }
        if let gm = el.greymatter {
            let blockers = gm.failingInputs.map(humanizeEligibilityInput)
            if gm.isEligible {
                parts.append(L("Apple 智能核心(GREYMATTER): 已符合资格", ja: "Apple Intelligence コア(GREYMATTER): 条件を満たしています", en: "Apple Intelligence Core (GREYMATTER): Eligible"))
            } else {
                parts.append(L("Apple 智能核心(GREYMATTER): 拦截项=\(blockers.isEmpty ? "answer=\(gm.answer)" : blockers.joined(separator: " / "))", ja: "Apple Intelligence コア(GREYMATTER): ブロック要因=\(blockers.isEmpty ? "answer=\(gm.answer)" : blockers.joined(separator: " / "))", en: "Apple Intelligence Core (GREYMATTER): Blocked by \(blockers.isEmpty ? "answer=\(gm.answer)" : blockers.joined(separator: " / "))"))
            }
        }
        if let am = el.americium {
            let blockers = am.failingInputs.map(humanizeEligibilityInput)
            if am.isEligible {
                parts.append(L("新版 Siri(AMERICIUM): 已符合资格", ja: "新版 Siri(AMERICIUM): 条件を満たしています", en: "New Siri (AMERICIUM): Eligible"))
            } else {
                parts.append(L("新版 Siri(AMERICIUM): 拦截项=\(blockers.isEmpty ? "answer=\(am.answer)" : blockers.joined(separator: " / "))", ja: "新版 Siri(AMERICIUM): ブロック要因=\(blockers.isEmpty ? "answer=\(am.answer)" : blockers.joined(separator: " / "))", en: "New Siri (AMERICIUM): Blocked by \(blockers.isEmpty ? "answer=\(am.answer)" : blockers.joined(separator: " / "))"))
            }
        }
        return parts.joined(separator: "；")
    }

    static func humanizeEligibilityInput(_ raw: String) -> String {
        switch raw {
        case "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": return L("国行硬件区码", ja: "中国本土ハードウェア地域コード", en: "China Hardware Region Code")
        case "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": return L("定位地区(CN)", ja: "位置情報地域(CN)", en: "Location Region (CN)")
        case "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": return L("账号账单区", ja: "アカウント請求国", en: "Account Billing Region")
        case "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": return L("系统语言", ja: "システム言語", en: "System Language")
        case "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": return L("Siri 语言", ja: "Siri 言語", en: "Siri Language")
        case "OS_ELIGIBILITY_INPUT_HAS_LINWOOD": return L("Apple 新 Siri 灰度门(Linwood=0)", ja: "Apple 新 Siri 段階開放ゲート(Linwood=0)", en: "Apple New Siri Rollout Gate (Linwood=0)")
        case "OS_ELIGIBILITY_INPUT_DEVICE_AND_SIRI_LANGUAGE_MATCH": return L("系统与 Siri 语言不一致", ja: "システム言語と Siri 言語が不一致", en: "System & Siri Language Mismatch")
        case "OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE": return L("外置硬盘启动（Apple 官方不支持外接启动盘开启 Apple 智能）", ja: "外付け起動ディスク（Apple 公式仕様により外付け SSD 起動では Apple Intelligence 非対応）", en: "External Boot Drive (Apple Intelligence requires internal startup disk)")
        default: return raw.replacingOccurrences(of: "OS_ELIGIBILITY_INPUT_", with: "")
        }
    }
}

// MARK: - Read-Only Local Environment Reader (Zero sudo)

enum LocalSystemInspector {
    static let macGPSBundleID = "local.movepin.desktop"
    static let macGPSHomeURL = "https://github.com/chuupiAye/macgps"
    static let macGPSReleaseURL = "https://github.com/chuupiAye/macgps/releases"
    static let enableMacosAIURL = "https://github.com/SkyBlue997/enableMacosAI"
    static let projectHomeURL = "https://github.com/yushu-ing/MacOverseas"
    static let projectIssuesURL = "https://github.com/yushu-ing/MacOverseas/issues"
    static let projectNewIssueURL = "https://github.com/yushu-ing/MacOverseas/issues/new"
    static let projectStarAPIURL = "https://api.github.com/repos/yushu-ing/MacOverseas"
    static let webGuideURL = "https://yushu-ing.github.io/MacOverseas/"
    static let webGuideURLJa = "https://github.com/yushu-ing/MacOverseas/blob/main/README.ja.md"
    static let webGuideURLEn = "https://github.com/yushu-ing/MacOverseas/blob/main/README.en.md"
    static var localizedWebGuideURL: String {
        switch AppLanguageManager.current {
        case .zhHans: return webGuideURL
        case .ja: return webGuideURLJa
        case .en: return webGuideURLEn
        }
    }
    static let feedbackQQChannelName = "小宇黑科技"
    static let feedbackQQChannelID = "XiaoyuBoi001"
    static let feedbackXProfileURL = "https://x.com/xiaoyuboi"
    static let feedbackXHandle = "@xiaoyuboi"

    static func readSnapshot(probes: NetworkProbeSnapshot) -> SystemEnvironmentSnapshot {
        let model = readIOPlatformString(key: "model") ?? "Mac"
        let regionInfo = readIOPlatformString(key: "region-info")
        let hasSpoofKext = FileManager.default.fileExists(atPath: "/Library/Extensions/RegionSpoof.kext")
        let regionClass = CompanionParsers.classifyRegionInfo(regionInfo, hasRegionSpoofKext: hasSpoofKext)

        let isArm64 = detectAppleSiliconHardware()
        let arch = isArm64 ? "Apple Silicon (arm64)" : "Intel (x86_64)"

        let osVer = ProcessInfo.processInfo.operatingSystemVersion
        let osStr = ProcessInfo.processInfo.operatingSystemVersionString
        let buildVer = readSystemBuildVersion() ?? CompanionParsers.parseOSVersion(from: osStr).build
        let seedEnrolled = readSeedEnrolled()
        let isBeta = CompanionParsers.isBetaOS(buildVersion: buildVer, versionString: osStr, seedEnrolled: seedEnrolled)

        let sipOutput = runReadOnlyCommand("/usr/bin/csrutil", args: ["status"]) ?? ""
        let sip = CompanionParsers.parseCSRUtilOutput(sipOutput)

        let bootArgs = runReadOnlyCommand("/usr/sbin/nvram", args: ["boot-args"]) ?? ""
        let amfiBypass = CompanionParsers.hasAMFIBypassBootArg(bootArgs)

        let macGPSInfo = findMacGPSInstallInfo()
        let detectedProxy = detectInstalledProxyClient()

        CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        let cfLocale = CFPreferencesCopyValue("AppleLocale" as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? String
        let cfLangs = CFPreferencesCopyValue("AppleLanguages" as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String]
        let globalDomain = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)
        let globalLocale = (cfLocale?.isEmpty == false ? cfLocale : nil) ?? (globalDomain?["AppleLocale"] as? String)
        let localeID = (globalLocale?.isEmpty == false ? globalLocale! : Locale.current.identifier)
        let regionCode = CompanionParsers.extractRegionCode(from: localeID)
        let primaryLang = cfLangs?.first ?? (globalDomain?["AppleLanguages"] as? [String])?.first ?? Locale.preferredLanguages.first ?? ""

        let countrydPath = "/private/var/db/com.apple.countryd/countryCodeCache.plist"
        var st = stat()
        let present = lstat(countrydPath, &st) == 0 && (st.st_mode & S_IFMT) == S_IFREG
        let locked = present && (st.st_flags & UInt32(UF_IMMUTABLE | SF_IMMUTABLE)) != 0
        var combined: [String] = []
        var wifi: [String] = []
        var geoIP: [String] = []
        if present, let data = try? Data(contentsOf: URL(fileURLWithPath: countrydPath)),
           let parsed = CompanionParsers.parseCountrydData(data) {
            combined = parsed.combined
            wifi = parsed.wifi
            geoIP = parsed.geoIP
        }

        let geoBase = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Caches/GeoServices")
        let geoCC = (try? Data(contentsOf: URL(fileURLWithPath: (geoBase as NSString).appendingPathComponent("DirectReadConfigStore.plist"))))
            .flatMap(CompanionParsers.parseGeoServicesDirectStore)
        let tileStatus = CompanionParsers.inspectActiveTileGroup(
            data: try? Data(contentsOf: URL(fileURLWithPath: (geoBase as NSString).appendingPathComponent("ActiveTileGroup.pbd")))
        )

        let eligData = (try? Data(contentsOf: URL(fileURLWithPath: "/private/var/db/eligibilityd/eligibility.plist")))
            ?? (try? Data(contentsOf: URL(fileURLWithPath: "/private/var/db/os_eligibility/eligibility.plist")))
        let inputsData = (try? Data(contentsOf: URL(fileURLWithPath: "/private/var/db/eligibilityd/eligibility_inputs.plist")))
            ?? (try? Data(contentsOf: URL(fileURLWithPath: "/private/var/db/os_eligibility/eligibility_inputs.plist")))
        let gmsOptedInRegion = UserDefaults(suiteName: "com.apple.gms.availability")?
            .string(forKey: "com.apple.gms.availability.pendingOrOptedInRegion")
        let eligibility = CompanionParsers.parseEligibility(
            eligibilityData: eligData,
            inputsData: inputsData,
            gmsOptedInRegion: gmsOptedInRegion
        )
        let eligibilityLockedFiles = inspectEligibilityLockedFiles()
        let cdnSpeedup = readAppleCDNSpeedupState()
        let qwenBridge = readQwenBridgeStatus()
        let systemQwenExtension = readSystemQwenExtensionState()
        let qwenBridgeHelperOutdated = qwenBridge.installed
            && isInstalledQwenBridgeHelperOutdated(
                installedPath: QwenBridgeConstants.helperInstallPath,
                expectedSHA256: expectedQwenBridgeHelperSHA256Provider?()
            )

        return SystemEnvironmentSnapshot(
            hardwareModel: model,
            architecture: arch,
            isAppleSilicon: isArm64,
            osVersionString: osStr,
            osMajorVersion: osVer.majorVersion,
            osMinorVersion: osVer.minorVersion,
            osBuildVersion: buildVer,
            isBetaOS: isBeta,
            regionClass: regionClass,
            sip: sip,
            hasRegionSpoofKext: hasSpoofKext,
            amfiBypassDetected: amfiBypass,
            macGPS: macGPSInfo,
            detectedProxyClient: detectedProxy?.kind,
            detectedProxyAppName: detectedProxy?.appName,
            detectedProxyAppPath: detectedProxy?.appPath,
            primaryLanguage: primaryLang,
            localeIdentifier: localeID,
            systemRegionCode: regionCode,
            countrydPresent: present,
            countrydLocked: locked,
            countrydCombined: combined,
            countrydWiFi: wifi,
            countrydGeoIP: geoIP,
            geoServicesCountryCode: geoCC,
            tileGroupStatus: tileStatus,
            eligibility: eligibility,
            eligibilityLockedFiles: eligibilityLockedFiles,
            probes: probes,
            appleCDNSpeedup: cdnSpeedup,
            qwenBridge: qwenBridge,
            systemQwenExtension: systemQwenExtension,
            qwenBridgeHelperOutdated: qwenBridgeHelperOutdated
        )
    }

    /// Wired by the app target to `expectedQwenBridgeHelperSHA256` from build-time `PinnedAssets.swift`
    /// so zero-sudo diagnostics can detect when an upgraded app carries a newer helper binary.
    static var expectedQwenBridgeHelperSHA256Provider: (() -> String?)?

    static func isInstalledQwenBridgeHelperOutdated(installedPath: String, expectedSHA256: String?) -> Bool {
        guard let expected = expectedSHA256?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              expected.count == 64 else {
            return false
        }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: installedPath)), !data.isEmpty else {
            return true
        }
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        data.withUnsafeBytes { buf in
            _ = CC_SHA256(buf.baseAddress, CC_LONG(data.count), &digest)
        }
        let actual = digest.map { String(format: "%02x", $0) }.joined()
        return actual != expected
    }

    static func readSystemQwenExtensionState() -> SystemQwenExtensionState {
        let assistantSettings = UserDefaults.standard.persistentDomain(forName: "com.apple.siri.generativeassistantsettings")
        let partnerSettings = UserDefaults.standard.persistentDomain(forName: "com.apple.generativepartnerservicesettings")
        return CompanionParsers.parseSystemQwenExtensionState(
            assistantSettings: assistantSettings,
            partnerSettings: partnerSettings
        )
    }

    static func readQwenBridgeStatus() -> QwenBridgePublicStatus {
        let fm = FileManager.default
        let hostsText = (try? QwenBridgeHostsBlock.readHostsFileLossless(at: "/private/etc/hosts").content) ?? ""
        let hostsActive = QwenBridgeHostsBlock.containsBlock(in: hostsText)
        let installed = fm.fileExists(atPath: QwenBridgeConstants.helperInstallPath)
            || fm.fileExists(atPath: QwenBridgeConstants.daemonPlistPath)
            || hostsActive

        var status: QwenBridgePublicStatus
        if let data = try? Data(contentsOf: URL(fileURLWithPath: QwenBridgeConstants.statusPath)),
           let decoded = try? JSONDecoder().decode(QwenBridgePublicStatus.self, from: data) {
            status = decoded
        } else {
            status = .notInstalled
        }

        status.installed = installed
        status.hostsActive = hostsActive

        if installed {
            let pidStr = (runReadOnlyCommand("/usr/bin/pgrep", args: ["-u", "0", "-fx", "\(QwenBridgeConstants.helperInstallPath) serve"]) ?? "")
                .components(separatedBy: .newlines)
                .first?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if let pid = Int32(pidStr), pid > 0 {
                status.running = true
                status.pid = pid
            } else {
                status.running = false
                status.pid = nil
            }
            let sha1Raw = (try? String(contentsOfFile: QwenBridgeConstants.publicCASHA1Path, encoding: .utf8))
                ?? (try? String(contentsOfFile: QwenBridgeConstants.caSHA1Path, encoding: .utf8))
            if let sha1 = sha1Raw?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
               sha1.count == 40 {
                let secOut = runReadOnlyCommand("/usr/bin/security", args: ["find-certificate", "-a", "-Z", "-c", "MacOverseas QwenBridge Local CA", "/Library/Keychains/System.keychain"]) ?? ""
                let inSystemKeychain = secOut.uppercased().contains(sha1)
                if inSystemKeychain,
                   let cert = QwenBridgeTrustTool.loadCertificate(fromPEMPath: QwenBridgeConstants.publicCACertPath) {
                    status.certTrusted = QwenBridgeTrustTool.sha1Hex(of: cert) == sha1
                        && QwenBridgeTrustTool.isTrustedInAdminDomain(cert)
                        && QwenBridgeCertTool.isCertificateValid(atPEMPath: QwenBridgeConstants.publicCACertPath, minRemainingDays: 1)
                } else {
                    status.certTrusted = false
                }
            } else {
                status.certTrusted = false
            }
        } else {
            status.running = false
            status.pid = nil
            status.certTrusted = false
        }
        return status
    }

    static func inspectEligibilityLockedFiles(
        paths: [String] = EligibilityUnlockCommandBuilder.allowlistedPaths
    ) -> [EligibilityLockedFile] {
        var found: [EligibilityLockedFile] = []
        for path in paths {
            var st = stat()
            guard lstat(path, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG else { continue }
            var names: [String] = []
            if (st.st_flags & UInt32(UF_IMMUTABLE)) != 0 { names.append("uchg") }
            if (st.st_flags & UInt32(SF_IMMUTABLE)) != 0 { names.append("schg") }
            if !names.isEmpty {
                found.append(EligibilityLockedFile(path: path, flags: names.joined(separator: ",")))
            }
        }
        return found
    }

    static func readAppleCDNSpeedupState() -> AppleCDNSpeedupState {
        let dlDir = "/System/Library/AssetsV2/downloadDir"
        let activeCount: Int = {
            guard let entries = try? FileManager.default.contentsOfDirectory(atPath: dlDir) else { return 0 }
            return entries.filter { $0.hasPrefix("com_apple_MobileAsset_UAF_") }.count
        }()
        let hostsText = (try? QwenBridgeHostsBlock.readHostsFileLossless(at: "/etc/hosts").content) ?? ""
        let parsed = AppleCDNSpeedupHostsHelper.inspectHostsContent(hostsText)
        return AppleCDNSpeedupState(
            activeUAFDownloadCount: activeCount,
            hostsSpeedupActive: parsed.active,
            hostsSpeedupMarkers: parsed.markers
        )
    }

    static func findMacGPSInstallInfo() -> MacGPSInstallInfo? {
        var candidates: [URL] = []
        // Prefer standard Applications paths first, then LaunchServices registered copies
        let fixedPaths = [
            "/Applications/Mac位置修改.app",
            "/Applications/MacGPS.app",
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/Mac位置修改.app"),
            (NSHomeDirectory() as NSString).appendingPathComponent("Applications/MacGPS.app"),
        ]
        for p in fixedPaths where FileManager.default.fileExists(atPath: p) {
            candidates.append(URL(fileURLWithPath: p))
        }
        if let lsURLs = LSCopyApplicationURLsForBundleIdentifier(macGPSBundleID as CFString, nil)?.takeRetainedValue() as? [URL] {
            for u in lsURLs where FileManager.default.fileExists(atPath: u.path) {
                if !candidates.contains(where: { $0.standardizedFileURL.path == u.standardizedFileURL.path }) {
                    candidates.append(u)
                }
            }
        }
        guard !candidates.isEmpty else { return nil }

        // Pick the highest build number / version (preferring copies in /Applications when equal)
        struct Scored {
            let url: URL
            let version: String?
            let buildNum: Int
            let supportsDeepLink: Bool
            let inApps: Bool
        }
        let scored: [Scored] = candidates.compactMap { url in
            let infoURL = url.appendingPathComponent("Contents/Info.plist")
            guard let data = try? Data(contentsOf: infoURL),
                  let dict = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any] else {
                return Scored(url: url, version: nil, buildNum: 0, supportsDeepLink: false, inApps: url.path.hasPrefix("/Applications/"))
            }
            let ver = dict["CFBundleShortVersionString"] as? String
            let build = Int((dict["CFBundleVersion"] as? String) ?? "0") ?? 0
            let urlTypes = dict["CFBundleURLTypes"] as? [[String: Any]] ?? []
            let hasScheme = urlTypes.contains { entry in
                let schemes = entry["CFBundleURLSchemes"] as? [String] ?? []
                return schemes.contains { $0.lowercased() == "macgps" }
            }
            return Scored(url: url, version: ver, buildNum: build, supportsDeepLink: hasScheme, inApps: url.path.hasPrefix("/Applications/"))
        }
        guard let best = scored.sorted(by: { a, b in
            if a.buildNum != b.buildNum { return a.buildNum > b.buildNum }
            if a.supportsDeepLink != b.supportsDeepLink { return a.supportsDeepLink }
            return a.inApps && !b.inApps
        }).first else { return nil }

        // Read MacGPS CFPreferences safely (never touches ~/Library/Containers to avoid TCC prompts)
        let syncVal = CFPreferencesCopyAppValue("syncCountryCodeBetaV2" as CFString, macGPSBundleID as CFString) as? Bool
        let lastOpDict = CFPreferencesCopyAppValue("lastOperation" as CFString, macGPSBundleID as CFString) as? [String: Any]
        let lastAction = lastOpDict?["action"] as? String

        return MacGPSInstallInfo(
            path: best.url.path,
            version: best.version,
            supportsDeepLink: best.supportsDeepLink,
            syncCountryEnabled: syncVal,
            lastOperationAction: lastAction
        )
    }

    static func detectInstalledProxyClient() -> (kind: ProxyClientKind, appName: String, appPath: String)? {
        let homeApps = (NSHomeDirectory() as NSString).appendingPathComponent("Applications")
        let candidates: [(bundleName: String, procHints: [String], kind: ProxyClientKind, displayName: String)] = [
            ("Clash Verge.app", ["clash-verge", "Clash Verge"], .clashYAML, "Clash Verge"),
            ("FlClash.app", ["FlClash"], .clashYAML, "FlClash"),
            ("Clash Party.app", ["Clash Party", "Mihomo Party"], .clashYAML, "Clash Party"),
            ("Mihomo Party.app", ["Mihomo Party"], .clashYAML, "Mihomo Party"),
            ("ClashX Pro.app", ["ClashX Pro"], .clashYAML, "ClashX Pro"),
            ("ClashX.app", ["ClashX"], .clashYAML, "ClashX"),
            ("Surge.app", ["Surge"], .surgeSGModule, "Surge"),
            ("Stash.app", ["Stash"], .surgeSGModule, "Stash"),
            ("Shadowrocket.app", ["Shadowrocket"], .surgeSGModule, "Shadowrocket"),
            ("SFM.app", ["SFM", "sing-box"], .routerTransparent, "sing-box (SFM)"),
            ("Hiddify.app", ["Hiddify"], .routerTransparent, "Hiddify"),
            ("v2rayN.app", ["v2rayN"], .routerTransparent, "v2rayN"),
        ]

        var installed: [(kind: ProxyClientKind, appName: String, appPath: String, procHints: [String])] = []
        let fm = FileManager.default
        for item in candidates {
            for base in ["/Applications", homeApps] {
                let fullPath = (base as NSString).appendingPathComponent(item.bundleName)
                if fm.fileExists(atPath: fullPath) {
                    installed.append((item.kind, item.displayName, fullPath, item.procHints))
                    break
                }
            }
        }
        guard !installed.isEmpty else { return nil }

        // Prefer a currently running proxy client when multiple are installed.
        if installed.count > 1, let psOut = runReadOnlyCommand("/bin/ps", args: ["-ax", "-o", "comm="]) {
            let lowerPS = psOut.lowercased()
            for item in installed {
                if item.procHints.contains(where: { lowerPS.contains($0.lowercased()) }) {
                    return (item.kind, item.appName, item.appPath)
                }
            }
        }
        let first = installed[0]
        return (first.kind, first.appName, first.appPath)
    }

    static func countCustomTrustedCAs() -> Int {
        var total = 0
        for domain in [SecTrustSettingsDomain.user, SecTrustSettingsDomain.admin] {
            var certsRef: CFArray?
            if SecTrustSettingsCopyCertificates(domain, &certsRef) == errSecSuccess,
               let certs = certsRef as? [SecCertificate] {
                total += certs.count
            }
        }
        return total
    }

    static func detectIPv6BypassRisk(proxyMode: ProxyModeKind) -> Bool {
        var hasGlobalIPv6 = false
        var hasIPv6Utun = false
        var addrs: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&addrs) == 0, let first = addrs {
            defer { freeifaddrs(addrs) }
            var cursor: UnsafeMutablePointer<ifaddrs>? = first
            while let ptr = cursor {
                let ifa = ptr.pointee
                let flags = Int32(ifa.ifa_flags)
                let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
                if isUp, let namePtr = ifa.ifa_name, let sa = ifa.ifa_addr, sa.pointee.sa_family == UInt8(AF_INET6) {
                    let name = String(cString: namePtr)
                    var addr = sa.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { $0.pointee.sin6_addr }
                    var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
                    if inet_ntop(AF_INET6, &addr, &buf, socklen_t(INET6_ADDRSTRLEN)) != nil {
                        let ip = String(cString: buf).lowercased()
                        if !ip.hasPrefix("fe80:") && ip != "::1" {
                            if name.hasPrefix("utun") {
                                // Mihomo / sing-box TUN commonly uses ULA addresses (e.g. fdfe:dcba:9876::1).
                                // Any non-link-local IPv6 on utun indicates active IPv6 TUN routing.
                                hasIPv6Utun = true
                            } else if name.hasPrefix("en") && !ip.hasPrefix("fc") && !ip.hasPrefix("fd") {
                                hasGlobalIPv6 = true
                            }
                        }
                    }
                }
                cursor = ifa.ifa_next
            }
        }
        if proxyMode == .directOrRouter { return false }
        return hasGlobalIPv6 && !hasIPv6Utun
    }

    static func detectProxyMode() -> ProxyModeKind {
        var httpOn = false
        var httpsOn = false
        var socksOn = false
        var pacOn = false
        if let dict = SCDynamicStoreCopyProxies(nil) as? [String: Any] {
            httpOn = (dict[kSCPropNetProxiesHTTPEnable as String] as? Int ?? 0) != 0
            httpsOn = (dict[kSCPropNetProxiesHTTPSEnable as String] as? Int ?? 0) != 0
            socksOn = (dict[kSCPropNetProxiesSOCKSEnable as String] as? Int ?? 0) != 0
            pacOn = (dict[kSCPropNetProxiesProxyAutoConfigEnable as String] as? Int ?? 0) != 0
        }

        var proxyUtunCount = 0
        var primaryIfName: String?
        if let store = SCDynamicStoreCreate(nil, "MacOverseas" as CFString, nil, nil),
           let ipv4Dict = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
           let primary = ipv4Dict["PrimaryInterface"] as? String {
            primaryIfName = primary
            if primary.hasPrefix("utun") { proxyUtunCount += 1 }
        }
        var addrs: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&addrs) == 0, let first = addrs {
            defer { freeifaddrs(addrs) }
            var cursor: UnsafeMutablePointer<ifaddrs>? = first
            while let ptr = cursor {
                let ifa = ptr.pointee
                let flags = Int32(ifa.ifa_flags)
                let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0
                if isUp, let namePtr = ifa.ifa_name, let sa = ifa.ifa_addr, sa.pointee.sa_family == UInt8(AF_INET) {
                    let name = String(cString: namePtr)
                    if name.hasPrefix("utun") && name != primaryIfName {
                        var addr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                        var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        if inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil {
                            let ipStr = String(cString: buf)
                            if CompanionParsers.isLikelyProxyTUNIPv4(ipStr) {
                                proxyUtunCount += 1
                            }
                        }
                    }
                }
                cursor = ifa.ifa_next
            }
        }
        return CompanionParsers.classifyProxyMode(
            httpEnabled: httpOn,
            httpsEnabled: httpsOn,
            socksEnabled: socksOn,
            pacEnabled: pacOn,
            activeIPv4UtunCount: proxyUtunCount
        )
    }

    private static func detectAppleSiliconHardware() -> Bool {
        var arm64Capable: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("hw.optional.arm64", &arm64Capable, &size, nil, 0) == 0 && arm64Capable == 1 {
            return true
        }
        var translated: Int32 = 0
        size = MemoryLayout<Int32>.size
        if sysctlbyname("sysctl.proc_translated", &translated, &size, nil, 0) == 0 && translated == 1 {
            return true
        }
        #if arch(arm64)
        return true
        #else
        return false
        #endif
    }

    private static func readSystemBuildVersion() -> String? {
        let path = "/System/Library/CoreServices/SystemVersion.plist"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let build = dict["ProductBuildVersion"] as? String,
              !build.isEmpty else {
            return nil
        }
        return build
    }

    private static func readSeedEnrolled() -> Bool {
        let path = "/Users/Shared/.SeedEnrollment.plist"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let prog = dict["SeedProgram"] as? String else {
            return false
        }
        return !prog.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func readIOPlatformString(key: String) -> String? {
        let matching = IOServiceMatching("IOPlatformExpertDevice")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard let prop = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return nil
        }
        if let str = prop as? String {
            return str.replacingOccurrences(of: "\0", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let data = prop as? Data {
            let trimmed = data.prefix(while: { $0 != 0 })
            return String(decoding: trimmed, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    private static func runReadOnlyCommand(_ path: String, args: [String], timeoutSeconds: TimeInterval = 6.0) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args
        let out = Pipe()
        proc.standardOutput = out
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            let watchdog = DispatchWorkItem {
                if proc.isRunning { proc.terminate() }
            }
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeoutSeconds, execute: watchdog)
            // Read before waitUntilExit to avoid deadlocking if output exceeds pipe buffer size.
            let data = out.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            watchdog.cancel()
            return String(decoding: data, as: UTF8.self)
        } catch {
            return nil
        }
    }
}

// MARK: - Tailored Proxy Rule Generator (Backed by SharedRuleCatalog / rules.json)

enum ProxyRuleGenerator {
    struct Preview {
        let text: String
        let domainCount: Int
        let processCount: Int
    }

    static func sanitizeGroup(_ raw: String) -> String {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\"", with: "")
        return cleaned.isEmpty ? "PROXY" : cleaned
    }

    private static func localizedSectionTitle(_ sec: RuleSectionSpec, language: AppLanguage) -> String {
        switch language {
        case .zhHans:
            return sec.title
        case .ja:
            return sec.titleJa
        case .en:
            return sec.titleEn
        }
    }

    static func generate(
        client: ProxyClientKind,
        scenarios: [ScenarioID],
        proxyGroup: String = "PROXY",
        language: AppLanguage = AppLanguageManager.current
    ) -> String {
        preview(client: client, scenarios: scenarios, proxyGroup: proxyGroup, language: language).text
    }

    static func preview(
        client: ProxyClientKind,
        scenarios: [ScenarioID],
        proxyGroup: String = "PROXY",
        language: AppLanguage = AppLanguageManager.current
    ) -> Preview {
        let active = Set(scenarios)
        let group = sanitizeGroup(proxyGroup)
        let matched = SharedRuleCatalog.sections.filter { !$0.scenarios.isDisjoint(with: active) }
        guard !matched.isEmpty else { return Preview(text: "", domainCount: 0, processCount: 0) }
        let needsAIProcs = client != .routerTransparent && (active.contains(.appleIntelligence) || active.contains(.chatgptExtension))

        var out: [String] = []
        switch client {
        case .clashYAML:
            switch language {
            case .ja:
                out.append("# MacOverseas · Clash Verge Rev / Mihomo 上書きルール（「グローバル拡張上書き設定 / Merge」へそのまま貼り付け可能）")
                out.append("# 1. 重要：以下の \(group) を購読設定に実在する海外グループ名へ必ず置き換えてください（存在しない名前だと読み込みに失敗します）")
                out.append("# 2. prepend-rules はすべての DIRECT / Apple-CN / 17.0.0.0/8 / GEOIP,CN より先頭へ挿入されます。TUN + udp: true を有効にし、Apple MITM はオフにしてください")
            case .en:
                out.append("# MacOverseas · Clash Verge Rev / Mihomo Override Rules (paste into Global Extend Config / Merge)")
                out.append("# 1. Important: replace \(group) below with an existing overseas proxy group from your profile (otherwise loading fails)")
                out.append("# 2. prepend-rules run before DIRECT / Apple-CN / 17.0.0.0/8 / GEOIP,CN. Enable TUN + udp: true and disable Apple MITM")
            case .zhHans:
                out.append("# Mac解锁助手 · Clash Verge Rev / Mihomo 覆写规则（可直接粘贴到「全局扩展覆写配置 / Merge」）")
                out.append("# 1. 重要：请务必把下面所有 \(group) 替换为你订阅中真实存在的海外策略组名（不存在会导致配置加载失败）")
                out.append("# 2. prepend-rules 会自动插在所有 DIRECT / Apple-CN / 17.0.0.0/8 / GEOIP,CN 之前；开启 TUN + udp: true，关闭 Apple MITM")
            }
            out.append("prepend-rules:")
            for sec in matched {
                out.append("  # \(localizedSectionTitle(sec, language: language))")
                for r in sec.rules {
                    out.append("  - '\(r.type),\(r.value),\(r.policy ?? group)'")
                }
            }
            if needsAIProcs {
                switch language {
                case .ja:
                    out.append("  # システム AI デーモン（17.0.0.0/8 直結回避）")
                case .en:
                    out.append("  # System AI daemons (avoid direct 17.0.0.0/8)")
                case .zhHans:
                    out.append("  # 系统 AI 守护进程（防直连 17.0.0.0/8）")
                }
                for p in SharedRuleCatalog.aiProcesses {
                    out.append("  - 'PROCESS-NAME,\(p),\(group)'")
                }
                out.append("")
                switch language {
                case .ja:
                    out.append("# fake-ip 有効時に Siri/PCC がタイムアウトする場合は下の dns.fake-ip-filter のコメントを外してください（Mihomo は '+.' 形式）：")
                case .en:
                    out.append("# If Siri/PCC times out under fake-ip, uncomment dns.fake-ip-filter below (Mihomo uses '+.' prefix):")
                case .zhHans:
                    out.append("# 如开启 fake-ip 且 Siri/PCC 超时，可取消下方 dns.fake-ip-filter 注释（Mihomo 使用 '+.' 前缀）：")
                }
                out.append("# dns:")
                out.append("#   fake-ip-filter:")
                for f in SharedRuleCatalog.mihomoFakeIPFilter {
                    out.append("#     - '\(f)'")
                }
            }

        case .clashScript:
            var ruleStrings: [String] = []
            for sec in matched {
                for r in sec.rules {
                    ruleStrings.append("\(r.type),\(r.value),\(r.policy ?? group)")
                }
            }
            if needsAIProcs {
                for p in SharedRuleCatalog.aiProcesses {
                    ruleStrings.append("PROCESS-NAME,\(p),\(group)")
                }
            }
            switch language {
            case .ja:
                out.append("// MacOverseas · Clash Verge Rev グローバル拡張スクリプト（「グローバル拡張スクリプト」へ貼り付け）")
            case .en:
                out.append("// MacOverseas · Clash Verge Rev Global Extend Script (paste into Global Extend Script)")
            case .zhHans:
                out.append("// Mac解锁助手 · Clash Verge Rev 全局扩展脚本（直接粘贴到「全局扩展脚本」）")
            }
            out.append("function main(config) {")
            out.append("  const extraRules = [")
            for line in ruleStrings {
                out.append("    \(jsonQuoted(line)),")
            }
            out.append("  ];")
            out.append("  config.rules = [...extraRules, ...(config.rules || [])];")
            if needsAIProcs {
                let filterJSON = "[" + SharedRuleCatalog.mihomoFakeIPFilter.map(jsonQuoted).joined(separator: ",") + "]"
                switch language {
                case .ja:
                    out.append("  // fake-ip 下で Siri / PCC がタイムアウトする場合は下のコメントを外して実 DNS を許可：")
                case .en:
                    out.append("  // If Siri / PCC times out under fake-ip, uncomment below to allow real DNS resolution:")
                case .zhHans:
                    out.append("  // 如 Siri / PCC 在 fake-ip 下超时，取消下方注释以放行真实 DNS 解析：")
                }
                out.append("  // config.dns = config.dns || {};")
                out.append("  // const extraFilter = \(filterJSON);")
                out.append("  // config.dns['fake-ip-filter'] = [...new Set([...(config.dns['fake-ip-filter'] || []), ...extraFilter])];")
            }
            out.append("  return config;")
            out.append("}")

        case .surgeSGModule:
            switch language {
            case .ja:
                out.append("#!name=MacOverseas（Apple 海外機能向け先頭ルーティング）")
                out.append("#!desc=Surge for Mac / Shadowrocket 用モジュール。Surge は「Enhanced Mode」のみ有効にし、「Set as System Proxy」と Apple MITM をオフにしてください。")
            case .en:
                out.append("#!name=MacOverseas (Priority Apple Overseas Routing)")
                out.append("#!desc=Module for Surge for Mac / Shadowrocket. In Surge, enable Enhanced Mode only, disable Set as System Proxy, and disable Apple MITM.")
            case .zhHans:
                out.append("#!name=Mac解锁助手（Apple 外区生态置顶分流）")
                out.append("#!desc=适用于 Surge for Mac / Shadowrocket 模块。Surge 请只开「增强模式」，关闭「设为系统代理」，并确保关闭 Apple MITM。")
            }
            out.append("")
            out.append("[Rule]")
            for sec in matched {
                out.append("# \(localizedSectionTitle(sec, language: language))")
                for r in sec.rules {
                    out.append("\(r.type),\(r.value),\(r.policy ?? group)")
                }
            }
            if needsAIProcs {
                switch language {
                case .ja:
                    out.append("# システム AI デーモン（17.0.0.0/8 直結回避）")
                case .en:
                    out.append("# System AI daemons (avoid direct 17.0.0.0/8)")
                case .zhHans:
                    out.append("# 系统 AI 守护进程（防直连 17.0.0.0/8）")
                }
                for p in SharedRuleCatalog.aiProcesses {
                    out.append("PROCESS-NAME,\(p),\(group)")
                }
            }

        case .routerTransparent:
            switch language {
            case .ja:
                out.append("# MacOverseas · ソフトルーター / 透過ゲートウェイ用ルール（OpenClash / ShellCrash / PassWall）")
                out.append("# すべての DIRECT / Apple-CN ルールより先頭に配置し、UDP 443（QUIC / OHTTP）が通過することを確認してください")
            case .en:
                out.append("# MacOverseas · Soft Router / Transparent Gateway Rules (OpenClash / ShellCrash / PassWall)")
                out.append("# Place before all DIRECT and Apple-CN rules; ensure UDP 443 (QUIC / OHTTP) is allowed")
            case .zhHans:
                out.append("# Mac解锁助手 · 软路由 / 旁路由透明网关规则片段（OpenClash / ShellCrash / PassWall）")
                out.append("# 放到所有直连与 Apple-CN 规则之前，确认旁路由已放行 UDP 443（QUIC / OHTTP）")
            }
            for sec in matched {
                out.append("# \(localizedSectionTitle(sec, language: language))")
                for r in sec.rules {
                    out.append("\(r.type),\(r.value),\(r.policy ?? group)")
                }
            }
        }
        return Preview(
            text: out.joined(separator: "\n"),
            domainCount: matched.reduce(0) { $0 + $1.rules.count },
            processCount: needsAIProcs ? SharedRuleCatalog.aiProcesses.count : 0
        )
    }

    private static func jsonQuoted(_ s: String) -> String {
        let escaped = s
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}

// MARK: - 8-Scenario Step-Centric Live Evaluator

enum ScenarioEvaluator {
    static func evaluateAll(snapshot: SystemEnvironmentSnapshot, probesLoading: Bool) -> [ScenarioEvaluation] {
        ScenarioID.allCases.map { evaluate($0, snapshot: snapshot, probesLoading: probesLoading) }
    }

    static func evaluate(_ scenario: ScenarioID, snapshot: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        switch scenario {
        case .appleIntelligence: return evaluateAppleIntelligence(snapshot, probesLoading: probesLoading)
        case .chatgptExtension: return evaluateChatGPTExtension(snapshot, probesLoading: probesLoading)
        case .appleNews: return evaluateAppleNews(snapshot, probesLoading: probesLoading)
        case .intlMaps: return evaluateIntlMaps(snapshot, probesLoading: probesLoading)
        case .spotlightWeather: return evaluateSpotlightWeather(snapshot, probesLoading: probesLoading)
        case .privateRelay: return evaluatePrivateRelay(snapshot, probesLoading: probesLoading)
        case .mediaSuite: return evaluateMediaSuite(snapshot, probesLoading: probesLoading)
        case .devAndSafety: return evaluateDevAndSafety(snapshot, probesLoading: probesLoading)
        }
    }

    private static func readinessFromSteps(_ steps: [ScenarioStep]) -> ScenarioReadiness {
        let remaining = steps.filter { $0.completed != true }.count
        return remaining == 0 ? .ready : .needsSteps(remaining: remaining)
    }

    // 1. Siri AI / Apple Intelligence
    private static func evaluateAppleIntelligence(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let hardwareOK = s.isAppleSilicon
        let osOK = s.supportsAppleIntelligenceOS
        let regionOK = s.regionClass.isHardwareRegionReady && !s.eligibility.isDeviceRegionBlockedByEligibility
        let eligLocksClear = s.eligibilityLockedFiles.isEmpty
        let externalBootBlocked = s.eligibility.isExternalBootDriveBlocked
        let chinaTrackActive = s.eligibility.isChinaAITrackActive
        let gmReadyOrAbsent = (s.eligibility.greymatter?.isEligible ?? true) && !chinaTrackActive
        let step1OK = hardwareOK && osOK && regionOK && eligLocksClear && !externalBootBlocked && !s.amfiBypassDetected

        // Step 2: Outer App Store/Billing account + language
        // Live eligibility.plist truth: GREYMATTER (Apple Intelligence core) accepts Chinese, Japanese, etc. on macOS 15.4+ (status==3),
        // while macOS 15.1-15.3 requires English (US); both require Device language and Siri language to match!
        // Only AMERICIUM (new LLM Siri) strictly requires English + Apple's HAS_LINWOOD rollout gate.
        let primaryLower = s.primaryLanguage.lowercased()
        let isEnglish = primaryLower.hasPrefix("en")
        let isJapanese = primaryLower.hasPrefix("ja")
        let isChinese = primaryLower.hasPrefix("zh")
        let currentLangLabel: String = isJapanese
            ? L("日语", ja: "日本語", en: "Japanese")
            : (isChinese ? L("中文", ja: "中国語", en: "Chinese") : (s.primaryLanguage.isEmpty ? L("当前语言", ja: "現在の言語", en: "current language") : s.primaryLanguage))
        let billingRegion = s.eligibility.effectiveAppStoreRegion
        let billingOK = billingRegion.map { $0 != "CN" } ?? true
        let langMismatch = s.eligibility.isGreymatterLanguageMismatch
        let deviceLangBlocked = s.eligibility.isGreymatterDeviceLanguageBlocked
        let siriLangBlocked = s.eligibility.isGreymatterSiriLanguageBlocked
        let langSupportedByOS = (isEnglish && !deviceLangBlocked) || (s.supportsExtendedAppleIntelligenceLanguagesOS && s.eligibility.greymatterAcceptsCurrentLanguage)
        let gmLangOK = !langMismatch && !deviceLangBlocked && !siriLangBlocked && langSupportedByOS
        let step2OK = billingOK && gmLangOK

        // Step 3: Location & countryd (NEVER false-positive on ActiveTileGroup.pbd or Wi-Fi 802.11d memory noise!)
        // Once countryCodeCache.plist is overseas and locked (uchg), OR Apple's own GREYMATTER already reports
        // eligible (answer=4), Step 3 must pass without looping. If countryd plist exists but could not be parsed,
        // pass automatically when confirmed outside CN (e.g. local Japan Mac) or GREYMATTER == 4 instead of prompting sudo.
        let countrydCacheOverseas = !s.countrydCombined.contains("CN") && !s.countrydCombined.isEmpty
        let countrydOK: Bool?
        if s.countrydPresent {
            if s.countrydCombined.isEmpty {
                countrydOK = ((s.eligibility.greymatter?.isEligible == true && !chinaTrackActive) || (s.isLikelyNonChinaLocalEnvironment && !s.regionClass.isChinaMainland)) ? true : nil
            } else {
                countrydOK = countrydCacheOverseas && (s.countrydLocked || !s.eligibility.isGreymatterCountryLocationBlocking)
            }
        } else {
            countrydOK = !s.eligibility.isGreymatterCountryLocationBlocking
        }

        // Step 4: Proxy TUN + Siri & PCC reachability + No MITM
        let tunOK = s.probes.isDaemonTrafficRouted
        let pccOK = s.probes.siri.isOK && s.probes.pccRelay.isOK
        let mitmClean = !s.probes.appleMITMDetected
        let step4OK = !probesLoading && tunOK && pccOK && mitmClean

        // Enforce final global-track & GREYMATTER == 4 check (on macOS 27.3+, China Qwen track can report GREYMATTER == 4).
        let chinaTrackBlockedAfterHardware = !s.regionClass.isChinaMainland && billingOK && chinaTrackActive
        let step1EffectiveOK = step1OK && !chinaTrackBlockedAfterHardware && (gmReadyOrAbsent || !(step2OK && countrydOK == true && step4OK))

        // Step 1 checks
        var step1Checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("芯片与系统版本", ja: "チップ・macOS バージョン", en: "Chip & macOS Version"),
                value: "\(s.architecture) · macOS \(s.osMajorVersion).\(s.osMinorVersion)\(s.isBetaOS ? L("（测试版）", ja: "（Beta）", en: " (Beta)") : "")",
                status: (hardwareOK && osOK) ? .pass : .fail,
                hint: !hardwareOK
                    ? L("Apple 智能需要 Apple Silicon（M1 及以上）。", ja: "Apple Intelligence には Apple シリコン（M1 以降）が必要です。", en: "Apple Intelligence requires Apple silicon (M1 or later).")
                    : (osOK ? nil : L("Apple 智能最低要求 macOS 15.1+，旧系统请先升级，切勿盲目降低安全性。", ja: "Apple Intelligence には macOS 15.1 以降が必要です。旧 OS のままセキュリティを下げず、先にアップデートしてください。", en: "Apple Intelligence requires macOS 15.1 or later. Update macOS first instead of lowering security."))
            ),
            ScenarioCheckItem(
                title: L("硬件销售区码", ja: "ハードウェア販売地域コード", en: "Hardware Region Code"),
                value: s.regionClass.displayLabel,
                status: regionOK ? .pass : .fail,
                hint: regionOK ? nil : L("国行 CH/A 被系统资格门拦截（DEVICE_REGION_CODE），需通过内置区码解锁伪装为 LL/A。", ja: "中国本土版 CH/A はシステム資格チェック（DEVICE_REGION_CODE）で制限されるため、内蔵コンポーネントで LL/A へ偽装する必要があります。", en: "China Mainland CH/A is blocked by DEVICE_REGION_CODE and needs the built-in region spoof to LL/A.")
            ),
        ]
        if externalBootBlocked {
            step1Checks.append(ScenarioCheckItem(
                title: L("启动磁盘位置", ja: "起動ディスク", en: "Startup Disk"),
                value: L("外置硬盘启动（EXTERNAL_BOOT_DRIVE）", ja: "外付けディスクから起動中（EXTERNAL_BOOT_DRIVE）", en: "External Boot Drive (EXTERNAL_BOOT_DRIVE)"),
                status: .fail,
                hint: L("Apple 官方策略禁止从外置硬盘启动的 macOS 开启 Apple 智能（即便原生美版 Mac 也会被拦截，与区码 kext 无关）；请从 Mac 内置硬盘启动系统后再解锁。", ja: "Apple の公式制限により、外付け SSD から起動した macOS では Apple Intelligence を有効化できません（純正米国版 Mac でも同様・kext とは無関係）。内蔵 SSD から起動してお試しください。", en: "Apple prohibits Apple Intelligence on macOS booted from an external drive (even on US Macs, unrelated to kext). Boot from the internal disk first.")
            ))
        }
        if s.amfiBypassDetected {
            step1Checks.append(ScenarioCheckItem(
                title: L("AMFI 启动参数", ja: "AMFI 起動引数", en: "AMFI Boot Args"),
                value: L("含 amfi_get_out_of_my_way=1（破坏 PCC）", ja: "amfi_get_out_of_my_way=1 を検出（PCC が動作不可）", en: "Contains amfi_get_out_of_my_way=1 (breaks PCC)"),
                status: .fail,
                hint: L("必须移除该 boot-args，否则端侧 AI 可用但云端 Siri 必报错。", ja: "この boot-args を削除しないと、オンデバイス AI は動いてもクラウド Siri（PCC）が必ず失敗します。", en: "Remove this boot-arg or cloud Siri (PCC) will fail even if on-device AI works.")
            ))
        }
        if !s.eligibilityLockedFiles.isEmpty {
            let hasSystemLock = s.eligibilityLockedFiles.contains(where: \.isSystemImmutable)
            let lockNames = s.eligibilityLockedFiles.map { URL(fileURLWithPath: $0.path).lastPathComponent + "(\($0.flags))" }.joined(separator: ", ")
            step1Checks.append(ScenarioCheckItem(
                title: L("旧方案资格文件锁", ja: "旧方式の資格ファイルロック", en: "Legacy Eligibility File Lock"),
                value: L("检测到 \(s.eligibilityLockedFiles.count) 处只读锁：\(lockNames)", ja: "\(s.eligibilityLockedFiles.count) 件のロックを検出：\(lockNames)", en: "Detected \(s.eligibilityLockedFiles.count) read-only lock(s): \(lockNames)"),
                status: .fail,
                hint: hasSystemLock
                    ? L("检测到系统级 schg 锁，需在关闭 SIP 或恢复模式下用 chflags noschg 解除后，eligibilityd 才能重新写入资格。", ja: "システム保護ロック（schg）が検出されました。SIP 無効状態またはリカバリモードで chflags noschg を実行して解除する必要があります。", en: "System immutable lock (schg) detected. Clear it with chflags noschg with SIP disabled or in Recovery Mode so eligibilityd can update.")
                    : L("旧版改 eligibility.plist 教程遗留的 uchg 锁会阻止 eligibilityd 写入更新，点击「一键解锁旧锁并刷新资格」即可解除。", ja: "旧手順で eligibility.plist に残った uchg ロックが eligibilityd の更新を妨げています。「ロック解除して資格を更新」で解除できます。", en: "A leftover uchg lock on eligibility.plist prevents eligibilityd from updating. Click \"Unlock & Refresh Eligibility\" to clear it.")
            ))
        }
        if chinaTrackActive {
            step1Checks.append(ScenarioCheckItem(
                title: L("AI 区域轨道（27.3+）", ja: "AI リージョン枠（27.3+）", en: "AI Region Track (27.3+)"),
                value: L("中国大陆轨（默认千问 / Qwen）", ja: "中国本土枠（既定 Qwen）", en: "China Mainland Track (Default Qwen)"),
                status: .fail,
                hint: L("脱离国行区码与国区账单后，刷新 AI 资格并重启 1 次 Mac，系统会自动重置为海外完整版与 ChatGPT。", ja: "中国本土コードと中国請求設定を解除し、AI 資格を更新して Mac を 1 回再起動すると海外版・ChatGPT へ切り替わります。", en: "After removing the China region code and CN billing region, refresh AI eligibility and restart your Mac once to switch to Global Apple Intelligence & ChatGPT.")
            ))
        }
        if s.regionClass.isChinaMainland {
            step1Checks.append(ScenarioCheckItem(
                title: L("SIP / kext 策略", ja: "SIP / kext ポリシー", en: "SIP / kext Policy"),
                value: s.sip.kextSigningDisabled ? L("已允许第三方 kext", ja: "サードパーティ kext 許可済み", en: "Third-Party kexts Allowed") : L("尚未放行 kext", ja: "kext 未許可", en: "kext Not Allowed Yet"),
                status: s.sip.kextSigningDisabled ? .pass : .warning,
                hint: s.sip.kextSigningDisabled ? nil : L("需在恢复模式先「降低安全性 → 允许第三方内核扩展」，再执行 csrutil enable --without kext。", ja: "リカバリモードで「低セキュリティ → サードパーティ製カーネル機能拡張を許可」を選び、csrutil enable --without kext を実行してください。", en: "In Recovery Mode, choose Reduced Security → Allow user management of kernel extensions, then run csrutil enable --without kext.")
            ))
        }

        // Step 2 checks
        var step2Checks: [ScenarioCheckItem] = []
        if let br = billingRegion {
            step2Checks.append(ScenarioCheckItem(
                title: L("外区账户地区（App Store / 账单）", ja: "海外アカウント地域（App Store / 請求国）", en: "Overseas Account Region (App Store / Billing)"),
                value: br,
                status: br != "CN" ? .pass : .fail,
                hint: br != "CN" ? nil : L("请将「媒体与购买项目」切换为美区等支持区 Apple ID。", ja: "「メディアと購入」を米国・日本などの海外 Apple Account へ切り替えてください。", en: "Switch Media & Purchases to a supported overseas Apple Account (e.g., US or Japan).")
            ))
        }
        let langValue: String
        let langStatus: CheckItemStatus
        let langHint: String?
        if langMismatch {
            langValue = L("\(s.primaryLanguage.isEmpty ? "未知" : s.primaryLanguage)（与 Siri 语言不一致）", ja: "\(s.primaryLanguage.isEmpty ? "不明" : s.primaryLanguage)（Siri 言語と不一致）", en: "\(s.primaryLanguage.isEmpty ? "Unknown" : s.primaryLanguage) (Siri language mismatch)")
            langStatus = .fail
            langHint = L("系统语言与 Siri 语言不一致，请在「系统设置 → Apple 智能与 Siri」将 Siri 语言改为与系统一致。", ja: "システム言語と Siri 言語が一致していません。「システム設定 → Apple Intelligence と Siri」で同じ言語に揃えてください。", en: "System language and Siri language do not match. Match them in System Settings → Apple Intelligence & Siri.")
        } else if deviceLangBlocked || siriLangBlocked {
            langValue = L("\(s.primaryLanguage.isEmpty ? "未知" : s.primaryLanguage)（当前语言未获支持）", ja: "\(s.primaryLanguage.isEmpty ? "不明" : s.primaryLanguage)（現在の言語は非対応）", en: "\(s.primaryLanguage.isEmpty ? "Unknown" : s.primaryLanguage) (Unsupported language)")
            langStatus = .fail
            langHint = L("当前系统或 Siri 语言不受当前 macOS 版本的 Apple 智能支持，请在「系统设置 → Apple 智能与 Siri」切换为支持语言（如 English US，macOS 15.4+ 支持简体中文与日语）。", ja: "現在のシステム言語または Siri 言語はこの macOS の Apple Intelligence に非対応です。「システム設定 → Apple Intelligence と Siri」で対応言語（English US、macOS 15.4 以降は日本語・中国語）へ切り替えてください。", en: "Your system or Siri language is not supported by Apple Intelligence on this macOS version. Switch to a supported language in System Settings → Apple Intelligence & Siri (e.g., English US; macOS 15.4+ also supports Chinese and Japanese).")
        } else if isEnglish {
            langValue = L("\(s.primaryLanguage)（全功能支持）", ja: "\(s.primaryLanguage)（全機能対応）", en: "\(s.primaryLanguage) (Full support)")
            langStatus = .pass
            langHint = nil
        } else if s.eligibility.greymatterAcceptsCurrentLanguage {
            let siriLang = s.eligibility.greymatter?.eligibleSiriLanguage ?? s.primaryLanguage
            langValue = L("\(s.primaryLanguage)（Apple 智能核心已放行\(currentLangLabel) \(siriLang)）", ja: "\(s.primaryLanguage)（Apple Intelligence コアが\(currentLangLabel) \(siriLang) を許可済み）", en: "\(s.primaryLanguage) (Apple Intelligence core allows \(currentLangLabel) \(siriLang))")
            langStatus = .pass
            langHint = s.eligibility.americiumLanguageBlocked
                ? L("基础写作工具/图乐园支持\(currentLangLabel)；仅新版 LLM Siri 仍需 English (US)。", ja: "作文ツール／Image Playground は\(currentLangLabel)に対応しています。新版 LLM Siri のみ English (US) が必要です。", en: "Writing Tools and Image Playground support \(currentLangLabel); only the new LLM Siri requires English (US).")
                : nil
        } else {
            langValue = s.primaryLanguage.isEmpty ? L("未知", ja: "不明", en: "Unknown") : s.primaryLanguage
            langStatus = .warning
            langHint = L("请将系统语言与 Siri 语言设为支持语言（macOS 15.4+ 支持中文/日语，新版 Siri 建议 English US）。", ja: "システム言語と Siri 言語を対応言語に設定してください（macOS 15.4 以降は日本語・中国語対応、新版 Siri は English US 推奨）。", en: "Set both system and Siri language to a supported language (macOS 15.4+ supports Chinese/Japanese; English US recommended for new Siri).")
        }
        step2Checks.append(ScenarioCheckItem(title: L("系统与 Siri 语言", ja: "システム・Siri 言語", en: "System & Siri Language"), value: langValue, status: langStatus, hint: langHint))
        if s.eligibility.americiumLinwoodBlocked {
            step2Checks.append(ScenarioCheckItem(
                title: L("新版 LLM Siri 灰度门（HAS_LINWOOD）", ja: "新版 LLM Siri 段階開放ゲート（HAS_LINWOOD）", en: "New LLM Siri Rollout Gate (HAS_LINWOOD)"),
                value: L("Apple 服务端暂未对当前环境开放（linwoodAvailability=0）", ja: "Apple サーバー側で未開放（linwoodAvailability=0）", en: "Not yet enabled by Apple servers (linwoodAvailability=0)"),
                status: .info,
                hint: L("属于 Apple 官方灰度节奏，不影响基础 Apple 智能（写作工具 / 图乐园 / 照片消除）。", ja: "Apple 側の段階提供によるもので、基本の Apple Intelligence（作文ツール・Image Playground・写真クリーンアップ）には影響しません。", en: "Controlled by Apple's server rollout; does not affect core Apple Intelligence (Writing Tools, Image Playground, Clean Up).")
            ))
        }

        // Step 3 checks
        let countrydDesc: String
        if s.countrydCombined.isEmpty {
            countrydDesc = s.countrydPresent ? L("空", ja: "空", en: "Empty") : L("未生成", ja: "未生成", en: "Not generated")
        } else {
            countrydDesc = "\(s.countrydCombined.joined(separator: ","))（\(s.countrydLocked ? L("已锁定", ja: "ロック済み", en: "Locked") : L("未锁定", ja: "未ロック", en: "Unlocked"))）"
        }
        let setterNote = s.eligibility.countryLocationSetter.map { L("写入进程：\($0)", ja: "書込元：\($0)", en: "Setter: \($0)") }
        let wifiNoiseHint: String? = (countrydOK == true && s.eligibility.isCountryLocationBlockedByEligibility)
            ? L(
                "磁盘国家码已锁定海外（Apple 智能核心已放行）；重启后 countryd 在内存扫到周边国内 Wi-Fi 广播仍会向 eligibility_inputs 上报 CN，属正常现象、不影响使用，无需反复重设定位。",
                ja: "ディスク上の国コードは海外にロック済み（Apple Intelligence コア許可済み）です。再起動後に周囲の中国 Wi-Fi 802.11d 信号で一時的に CN が記録されても正常動作に影響はないため、再設定不要です。",
                en: "On-disk country code is locked overseas (Apple Intelligence core allowed). After reboot, countryd may still report CN to eligibility_inputs from nearby Wi-Fi signals — this is normal and does not require re-locking."
            )
            : nil
        let step3Checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("countryd 综合国家码", ja: "countryd 統合国コード", en: "countryd Combined Country Code"),
                value: countrydDesc,
                status: countrydOK == true ? .pass : (countrydOK == nil ? .warning : .fail),
                hint: countrydOK == true
                    ? wifiNoiseHint
                    : (countrydOK == nil
                        ? L("未能读取 countryCodeCache.plist，请手动确认或点软件内一键切美区定位。", ja: "countryCodeCache.plist を読み取れません。手動確認するかアプリ内で海外位置を設定してください。", en: "Unable to read countryCodeCache.plist. Verify manually or use one-click US location setup in the app.")
                        : (setterNote.map { L("当前仍被识别为 CN（\($0)），周边国内 Wi-Fi 广播易触发地区限制。", ja: "現在 CN と認識されています（\($0)）。周囲の中国 Wi-Fi 信号で地域制限が発動しやすくなります。", en: "Still detected as CN (\($0)); nearby China Wi-Fi signals can trigger regional locks.") } ?? L("当前国家码含 CN，易触发地区限制。", ja: "国コードに CN が含まれており、地域制限の対象になります。", en: "Country code contains CN, which can trigger regional restrictions.")))
            ),
            ScenarioCheckItem(
                title: L("配套工具 MacGPS", ja: "連携ツール MacGPS", en: "Companion Tool MacGPS"),
                value: s.macGPS?.displayLabel ?? L("未检测到", ja: "未検出", en: "Not detected"),
                status: s.macGPS != nil ? .pass : .info,
                hint: nil
            ),
        ]

        // Step 4 checks
        var step4Checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("代理接管模式", ja: "プロキシ制御モード", en: "Proxy Routing Mode"),
                value: s.probes.proxyMode.shortLabel + (s.detectedProxyAppName.map { " · \($0)" } ?? ""),
                status: tunOK ? .pass : .fail,
                hint: tunOK ? nil : L("系统代理无法接管 Siri/PCC 守护进程，请打开代理软件的 TUN / 增强模式。", ja: "システムプロキシだけでは Siri/PCC デーモンを制御できません。プロキシの TUN / 拡張モードを有効にしてください。", en: "System proxy cannot route Siri/PCC daemons. Enable TUN / Enhanced Mode in your proxy.")
            ),
            ScenarioCheckItem(
                title: L("Siri 与 PCC 私有云中继", ja: "Siri・PCC プライベートクラウド", en: "Siri & PCC Private Cloud"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : "Siri=\(s.probes.siri.shortText) · PCC=\(s.probes.pccRelay.shortText)",
                status: probesLoading ? .pending : (pccOK ? .pass : .fail),
                hint: pccOK || probesLoading ? nil : L("需置顶 Siri/PCC 域名与进程规则，并开启节点 UDP 转发。", ja: "Siri/PCC ドメインとプロセスをルール先頭に配置し、ノードの UDP 転送を有効にしてください。", en: "Prioritize Siri/PCC domain and process rules at the top and enable UDP forwarding.")
            ),
        ]
        if s.probes.appleMITMDetected {
            step4Checks.append(ScenarioCheckItem(
                title: L("Apple 域名 HTTPS MITM 拦截", ja: "Apple ドメイン HTTPS MITM 傍受", en: "Apple HTTPS MITM Intercept"),
                value: L("已检出拦截（签发者：\(s.probes.appleTLSIssuer ?? "自定义根证书")）", ja: "傍受を検出（発行元：\(s.probes.appleTLSIssuer ?? "カスタムルート証明書")）", en: "Intercept detected (Issuer: \(s.probes.appleTLSIssuer ?? "Custom Root CA"))"),
                status: .fail,
                hint: L("旧版 wloc 残留的 Apple MITM 会破坏 PCC 证书固定，必须彻底关闭！", ja: "旧 wloc の Apple MITM が残っていると PCC の証明書ピン留めが破綻します。必ず完全にオフにしてください！", en: "Leftover wloc Apple MITM breaks PCC certificate pinning and must be disabled completely.")
            ))
        }
        if s.probes.fakeIPDetected && !probesLoading && !pccOK {
            step4Checks.append(ScenarioCheckItem(
                title: L("Fake-IP 与 PCC 冲突提示", ja: "Fake-IP と PCC の競合", en: "Fake-IP & PCC Conflict"),
                value: L("198.18.x.x 且 PCC 探测失败", ja: "198.18.x.x で PCC 接続に失敗", en: "198.18.x.x detected and PCC probe failed"),
                status: .warning,
                hint: L("可在 Mihomo 的 dns.fake-ip-filter 追加 '+.apple-relay.*' 等真实域名（见下方规则）。", ja: "Mihomo の dns.fake-ip-filter に '+.apple-relay.*' 等のドメインを追加してください。", en: "Add '+.apple-relay.*' and related domains to Mihomo dns.fake-ip-filter (see rules below).")
            ))
        }
        if s.probes.ipv6BypassRisk {
            step4Checks.append(ScenarioCheckItem(
                title: L("IPv6 旁路提示", ja: "IPv6 バイパス注意", en: "IPv6 Bypass Notice"),
                value: L("检测到物理网卡存在公网 IPv6 但 TUN 未接管", ja: "物理インターフェースにグローバル IPv6 があり TUN 未経由", en: "Global IPv6 on physical interface not routed through TUN"),
                status: .info,
                hint: L("如偶发分流失效，可在代理中开启 IPv6 或在系统网络中将 IPv6 设为「仅限本地链路」。", ja: "振り分けが不安定な場合は、プロキシで IPv6 を有効にするかネットワーク設定で IPv6 を「リンクローカルのみ」にしてください。", en: "If routing fails intermittently, enable IPv6 in your proxy or set IPv6 to Link-Local Only in Network Settings.")
            ))
        }

        let step1Blocker: String? = {
            if !hardwareOK { return L("当前为 Intel 机型，Apple 智能仅支持 Apple Silicon（M1+）", ja: "Intel Mac のため、Apple Intelligence は Apple シリコン（M1 以降）専用です", en: "This is an Intel Mac; Apple Intelligence requires Apple silicon (M1 or later)") }
            if !osOK { return L("当前系统为 macOS \(s.osMajorVersion).\(s.osMinorVersion)，低于 Apple 智能最低要求（macOS 15.1+）", ja: "現在の macOS \(s.osMajorVersion).\(s.osMinorVersion) は Apple Intelligence の最低要件（macOS 15.1 以降）を満たしていません", en: "Current macOS \(s.osMajorVersion).\(s.osMinorVersion) is below the Apple Intelligence minimum (macOS 15.1+)") }
            if externalBootBlocked { return L("当前 macOS 从外置硬盘启动（EXTERNAL_BOOT_DRIVE），Apple 官方不支持外接启动盘开启 Apple 智能（与 kext 无关），请从内置硬盘启动系统", ja: "現在 macOS が外付けディスクから起動しています（EXTERNAL_BOOT_DRIVE）。Apple 公式制限により外付け起動ディスクでは Apple Intelligence を有効化できません（kext とは無関係）。内蔵ディスクから起動してください", en: "macOS is booted from an external drive (EXTERNAL_BOOT_DRIVE). Apple prohibits Apple Intelligence on external startup disks (unrelated to kext); boot from the internal disk") }
            if s.amfiBypassDetected { return L("启动参数含 AMFI 绕过项，会直接破坏云端 PCC", ja: "起動引数に AMFI 回避フラグが含まれており、クラウド PCC が動作しません", en: "Boot args include an AMFI bypass flag, which breaks cloud PCC") }
            if !eligLocksClear {
                let hasSchg = s.eligibilityLockedFiles.contains(where: \.isSystemImmutable)
                return hasSchg
                    ? L("旧方案给 eligibility 资格文件加了 schg 系统锁，导致 eligibilityd 无法写入更新；请先解除锁定再刷新", ja: "旧方式により eligibility ファイルへ schg ロックが設定されており更新できません。ロックを解除してから再更新してください", en: "Legacy tool set a system immutable (schg) lock on eligibility files; clear it before refreshing eligibility")
                    : L("旧方案给 eligibility.plist 加了 uchg 只读锁，导致资格无法刷新；点击一键解锁旧锁并刷新即可", ja: "旧方式の uchg ロックが eligibility.plist に残っているため更新できません。ワンクリックでロック解除＆更新してください", en: "Legacy uchg read-only lock on eligibility.plist blocks updates; click \"Unlock & Refresh Eligibility\"")
            }
            if !regionOK { return L("国行 CH/A 设备被系统资格门拦截，需通过内置组件伪装区码", ja: "中国本土版 CH/A はシステム制限の対象のため、内蔵コンポーネントで地域コードを偽装する必要があります", en: "China Mainland CH/A hardware is blocked by system eligibility and needs built-in region spoofing") }
            if chinaTrackBlockedAfterHardware {
                return s.eligibility.hasStaleChinaGmsCacheAfterEligibilityCleared
                    ? L("资格已脱离中国轨，但扩展缓存仍停留在千问；刷新服务并重启 1 次 Mac 即可切回海外完整版与 ChatGPT", ja: "資格は海外枠へ移行済みですがキャッシュが Qwen のままです。サービス更新後に Mac を 1 回再起動すると海外版・ChatGPT へ切り替わります", en: "Eligibility left the China track, but extension cache is still on Qwen; refresh services and restart your Mac once for Global & ChatGPT")
                    : L("当前滞留在国行千问轨（ChinaPolicy），刷新 AI 资格并重启 1 次 Mac 即可切回海外完整版与 ChatGPT", ja: "現在中国本土枠（Qwen）に留まっています。AI 資格を更新し Mac を 1 回再起動すると海外版・ChatGPT へ切り替わります", en: "Still on China Qwen track (ChinaPolicy); refresh AI eligibility and restart your Mac once to switch to Global & ChatGPT")
            }
            if !gmReadyOrAbsent, let gm = s.eligibility.greymatter {
                return L("eligibilityd 资格尚未就绪（GREYMATTER answer=\(gm.answer)），请刷新 AI 资格或重启 Mac", ja: "eligibilityd の資格が未完了です（GREYMATTER answer=\(gm.answer)）。資格を更新するか Mac を再起動してください", en: "eligibilityd not ready yet (GREYMATTER answer=\(gm.answer)); refresh AI eligibility or restart your Mac")
            }
            return nil
        }()
        let step1DoneText: String = {
            switch s.regionClass {
            case .spoofedByKext(let c): return L("已伪装 \(c)（无需重装）", ja: "\(c) 偽装済み（再インストール不要）", en: "Spoofed \(c) (No reinstall needed)")
            case .nativeOverseas(let c): return L("原生外版 \(c)（免关 SIP）", ja: "非中国本土版 \(c)（SIP 無効化不要）", en: "Non-China \(c) (No SIP change)")
            default: return L("硬件区码已通过", ja: "ハードウェア地域コード確認済み", en: "Hardware region passed")
            }
        }()

        let step2Blocker: String? = {
            if !billingOK { return L("当前 App Store 账号为国区（CN），需切换外区 Apple ID", ja: "現在の App Store アカウントが中国本土（CN）です。海外 Apple Account へ切り替えてください", en: "App Store account is China Mainland (CN); switch to an overseas Apple Account") }
            if langMismatch { return L("系统语言与 Siri 语言不一致，请在 Siri 设置中改为相同语言", ja: "システム言語と Siri 言語が一致していません。Siri 設定で同じ言語に揃えてください", en: "System language and Siri language do not match; align them in Siri Settings") }
            if deviceLangBlocked || siriLangBlocked { return L("当前系统或 Siri 语言不受当前 macOS 版本支持，请在设置中切换为 English (US) 或升级至 macOS 15.4+", ja: "現在のシステム／Siri 言語はこの macOS では非対応です。English (US) へ切り替えるか macOS 15.4 以降へ更新してください", en: "System or Siri language is unsupported on this macOS version; switch to English (US) or upgrade to macOS 15.4+") }
            if !s.supportsExtendedAppleIntelligenceLanguagesOS && !isEnglish {
                return L("macOS \(s.osMajorVersion).\(s.osMinorVersion) 暂不支持\(currentLangLabel) Apple 智能，请将语言设为 English (US) 或升级至 macOS 15.4+", ja: "macOS \(s.osMajorVersion).\(s.osMinorVersion) は\(currentLangLabel)の Apple Intelligence に未対応です。English (US) に設定するか macOS 15.4 以降へアップデートしてください", en: "macOS \(s.osMajorVersion).\(s.osMinorVersion) does not yet support \(currentLangLabel) for Apple Intelligence; set English (US) or upgrade to macOS 15.4+")
            }
            if !gmLangOK { return L("系统与 Siri 语言未设为支持语言", ja: "システム言語と Siri 言語が対応言語に設定されていません", en: "System and Siri languages are not set to a supported language") }
            return nil
        }()
        let step2DoneText = (billingRegion.map { L("账号 \($0) · ", ja: "アカウント \($0) · ", en: "Account \($0) · ") } ?? "")
            + (isEnglish ? "English" : L("\(currentLangLabel)已获核心支持", ja: "\(currentLangLabel)コア対応済み", en: "\(currentLangLabel) core supported"))

        let step3Blocker: String? = {
            if countrydOK == true { return nil }
            if countrydOK == nil { return L("未能读取 countryCodeCache.plist，请手动确认或点软件内一键切美区定位", ja: "countryCodeCache.plist を読み取れません。手動確認またはアプリ内で海外位置を設定してください", en: "Unable to read countryCodeCache.plist; verify manually or use one-click US location setup") }
            return s.eligibility.countryLocationSetter.map { L("系统定位国家码为 CN（\($0) 写入），请在软件内一键锁定海外定位", ja: "システムの位置国コードが CN です（\($0)）。アプリ内で海外位置をロックしてください", en: "System location country code is CN (written by \($0)); lock overseas location in the app") }
                ?? L("countryd 含 CN，周边 Wi-Fi 广播触发地区限制", ja: "countryd に CN が含まれており、周囲の Wi-Fi 信号で地域制限が発生しています", en: "countryd contains CN; nearby Wi-Fi signals trigger regional restrictions")
        }()
        let step3DoneText = "countryd \(s.countrydCombined.isEmpty ? L("正常", ja: "正常", en: "OK") : s.countrydCombined.joined(separator: ","))" + (s.countrydLocked ? L("（已锁）", ja: "（ロック済）", en: " (Locked)") : "")

        let step4Blocker: String? = {
            if probesLoading { return L("正在探测 Siri 与 PCC 网络连通性…", ja: "Siri と PCC の接続を診断中…", en: "Probing Siri and PCC connectivity…") }
            if !mitmClean { return L("检测到 Apple 域名 HTTPS MITM 解密，会直接阻断 PCC", ja: "Apple ドメインの HTTPS MITM 復号を検出しました。PCC がブロックされます", en: "Apple HTTPS MITM decryption detected, which blocks PCC") }
            if !tunOK {
                return s.probes.proxyMode == .systemProxyOnly
                    ? L("当前仅开系统代理，未启用代理软件 TUN / 增强模式", ja: "システムプロキシのみ有効で、TUN / 拡張モードがオフです", en: "System proxy only; enable TUN / Enhanced Mode in your proxy")
                    : L("当前未检测到海外代理出口，请开启代理软件 TUN / 增强模式并切海外节点", ja: "海外プロキシ出口を検出できません。TUN / 拡張モードを有効にし海外ノードへ切り替えてください", en: "No overseas proxy exit detected; enable TUN / Enhanced Mode and pick an overseas node")
            }
            if !pccOK { return L("Siri 或 Apple 私有云中继（apple-relay）不可达", ja: "Siri または Apple プライベートクラウド中継（apple-relay）へ到達できません", en: "Siri or Apple Private Cloud Compute (apple-relay) is unreachable") }
            return nil
        }()
        let step4DoneText = L("\(s.probes.proxyMode.shortLabel) · Siri/PCC 连通", ja: "\(s.probes.proxyMode.shortLabel) · Siri/PCC 接続OK", en: "\(s.probes.proxyMode.shortLabel) · Siri/PCC OK")

        let steps: [ScenarioStep] = [
            ScenarioStep(
                id: "ai.step1",
                number: 1,
                title: s.regionClass.isChinaMainland
                    ? L("解除国行 CH/A 硬件区码限制（内置 RegionSpoof）", ja: "中国本土版 CH/A のハードウェア地域制限を解除（内蔵 RegionSpoof）", en: "Remove China CH/A Hardware Region Limit (Built-in RegionSpoof)")
                    : L("设备硬件区码与 AMFI 资格检查", ja: "デバイス地域コード・AMFI 資格チェック", en: "Hardware Region Code & AMFI Eligibility Check"),
                doneSummary: step1DoneText,
                blockerReason: step1Blocker,
                instructions: s.amfiBypassDetected
                    ? [
                        L("先移除 nvram boot-args 中的 AMFI 绕过参数（保留其他启动参数，否则云端 Siri 必报错）", ja: "nvram boot-args から AMFI 回避引数を削除してください（他の引数は保持。残っているとクラウド Siri が必ず失敗します）", en: "Remove the AMFI bypass flag from nvram boot-args first (keep other args, or cloud Siri will fail)"),
                        L("重启 Mac 后再点「重新检测」", ja: "Mac を再起動してから「再診断」を押してください", en: "Restart your Mac, then click Re-check")
                    ]
                    : [
                        L("先用时间机器备份重要数据；关机长按电源键进入恢复模式", ja: "事前に Time Machine でバックアップし、電源ボタン長押しでリカバリモードへ入ります", en: "Back up important data with Time Machine, then shut down and hold Power to enter Recovery Mode"),
                        L("启动安全性实用工具选「降低安全性 → 允许第三方内核扩展」，再在同一次恢复模式终端执行 csrutil enable --without kext", ja: "起動セキュリティユーティリティで「低セキュリティ → サードパーティ製カーネル機能拡張を許可」を選び、同じリカバリ内のターミナルで csrutil enable --without kext を実行します", en: "In Startup Security Utility, choose Reduced Security → Allow user management of kernel extensions, then run csrutil enable --without kext in Recovery Terminal"),
                        L("重启回桌面后直接在本软件点「一键安装国行区码解锁」，系统设置允许后重启", ja: "デスクトップへ戻ったら本アプリで「地域コード解除をインストール」を押し、システム設定で許可後に再起動します", en: "Boot back to desktop, click \"Install Region Unlock\" in this app, allow it in System Settings, and restart")
                    ],
                statusChecks: step1Checks,
                completed: step1EffectiveOK,
                primaryAction: s.amfiBypassDetected
                    ? .copyCommand(label: L("复制查看 boot-args 命令", ja: "boot-args 確認コマンドをコピー", en: "Copy Check boot-args Command"), command: "nvram boot-args", toast: L("已复制查看 boot-args 命令", ja: "boot-args 確認コマンドをコピーしました", en: "Copied check boot-args command"))
                    : .openURL(label: L("打开 enableMacosAI 项目页", ja: "enableMacosAI プロジェクトを開く", en: "Open enableMacosAI Project"), urlString: LocalSystemInspector.enableMacosAIURL),
                secondaryActions: [
                    .recheckNow(label: L("我改好了，重新检测", ja: "設定完了・再診断", en: "Done, Re-check")),
                ],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "ai.step2",
                number: 2,
                title: L("切换外区 Apple ID 与核对系统 / Siri 语言", ja: "海外 Apple Account 切替・システム / Siri 言語の確認", en: "Switch Overseas Apple Account & Check System / Siri Language"),
                doneSummary: step2DoneText,
                blockerReason: step2Blocker,
                instructions: [
                    L("「系统设置 → 你的名字 → 媒体与购买项目」登出并改登美区等外区 Apple ID（不影响主 iCloud 照片）", ja: "「システム設定 → Apple Account → メディアと購入」からサインアウトし、米国・日本等の海外 Apple Account でサインインします（メインの iCloud 写真には影響しません）", en: "Go to System Settings → Your Name → Media & Purchases, sign out, and sign in with a US or overseas Apple Account (does not affect main iCloud Photos)"),
                    L("核对系统语言与 Siri 语言一致；macOS 15.4+ 基础 Apple 智能已支持中文与日语，如需新版 LLM Siri 或 15.1–15.3 系统请设为 English (US)", ja: "システム言語と Siri 言語を揃えてください。macOS 15.4 以降は日本語・中国語に対応しています（新版 LLM Siri または 15.1–15.3 は English (US) が必要です）", en: "Match System and Siri languages; macOS 15.4+ supports Chinese and Japanese for core Apple Intelligence (use English US for new LLM Siri or macOS 15.1–15.3)")
                ],
                statusChecks: step2Checks,
                completed: step2OK,
                primaryAction: .openSystemSettings(label: L("打开 Apple 智能与 Siri 设置", ja: "Apple Intelligence と Siri 設定を開く", en: "Open Apple Intelligence & Siri Settings"), urlString: "x-apple.systempreferences:com.apple.Siri-Settings.extension"),
                secondaryActions: [
                    .openSystemSettings(label: L("打开语言与地区设置", ja: "言語と地域の設定を開く", en: "Open Language & Region Settings"), urlString: "x-apple.systempreferences:com.apple.Localization-Settings.extension"),
                    .recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check")),
                ],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "ai.step3",
                number: 3,
                title: L("一键切海外定位并锁定 countryd（替代旧版 wloc）", ja: "海外位置へ切替・countryd をロック（旧 wloc 代替）", en: "One-Click Overseas Location & Lock countryd (Replaces Legacy wloc)"),
                doneSummary: step3DoneText,
                blockerReason: step3Blocker,
                instructions: [
                    L("直接在 Mac解锁助手点「一键切美区海外定位」（内置定位引擎，无需额外下载或配置 MITM）", ja: "アプリ内の「海外位置をワンクリック設定」を実行します（内蔵エンジンで完結、MITM 設定不要）", en: "Click \"Set US Overseas Location\" directly in MacOverseas (built-in location engine, no extra downloads or MITM required)"),
                    L("授权写入并自动锁定 countryd 后重启 Mac，即可抵御周边国内 Wi-Fi 广播干扰", ja: "管理者承認後に countryd を自動ロックし Mac を再起動すると、周囲の中国 Wi-Fi 信号の干渉を防げます", en: "Authorize to write and lock countryd, then restart your Mac to block nearby China Wi-Fi interference")
                ],
                statusChecks: step3Checks,
                completed: countrydOK,
                primaryAction: .openMacGPS(preset: "apple-park", label: L("一键切美区海外定位", ja: "米国ロケーションを設定", en: "Set US Overseas Location")),
                secondaryActions: [
                    .recheckNow(label: L("我已重启，重新检测", ja: "再起動済み・再診断", en: "Restarted, Re-check")),
                ],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "ai.step4",
                number: 4,
                title: L("打开代理「TUN / 增强模式」并让 Siri 走海外节点", ja: "プロキシの「TUN / 拡張モード」をオンにして海外ノードへ接続", en: "Enable Proxy TUN / Enhanced Mode & Route Siri Overseas"),
                doneSummary: step4DoneText,
                blockerReason: step4Blocker,
                instructions: [
                    L("打开你的代理软件，把「TUN 模式 / 增强模式」开关打开，选一个美国 / 日本等海外节点（Surge 顺便关掉「设为系统代理」；若以前用过 wloc 请关掉 Apple MITM）", ja: "プロキシアプリで「TUN / 拡張モード」を有効にし、米国・日本等の海外ノードを選択します（Surge はシステムプロキシをオフ、旧 wloc の Apple MITM も必ずオフ）", en: "Turn on TUN / Enhanced Mode in your proxy and pick a US/Japan/overseas node (in Surge, disable Set as System Proxy; also turn off any legacy wloc Apple MITM)"),
                    L("如果开了 TUN 仍不通：最简单是先切「全局（Global）」模式验证；想在规则模式也生效但看不懂配置文件，直接点下方「让 AI 帮我自动配好代理」", ja: "TUN でも接続できない場合はまず「Global」で確認してください。ルールモード設定が難しい場合は下の「AI にプロキシ設定を任せる」を使えます", en: "If TUN still cannot connect, test in Global mode first. For rule mode without manual config editing, click \"Let AI Configure Proxy\" below")
                ],
                statusChecks: step4Checks,
                completed: step4OK,
                primaryAction: tunOK
                    ? .copyAIProxyFix(label: L("不会配？让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を自動調整してもらう", en: "Need Help? Let AI Configure Proxy"), scenario: .appleIntelligence)
                    : .recheckNow(label: L("我已打开 TUN，重新检测", ja: "TUN をオンにした・再診断", en: "TUN Enabled, Re-check")),
                secondaryActions: [
                    tunOK ? .recheckNow(label: L("重新检测网络", ja: "ネットワーク再診断", en: "Re-check Network")) : .copyAIProxyFix(label: L("让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を任せる", en: "Let AI Configure Proxy"), scenario: .appleIntelligence),
                    .refreshPCCDaemons,
                    .revealProxyRules(label: L("手动查看规则（进阶）", ja: "ルールを手動表示（上級）", en: "View Rules Manually (Adv.)"), scenarios: [.appleIntelligence, .intlMaps]),
                ],
                relatedProxySection: true
            ),
        ]

        let allChecks = step1Checks + step2Checks + step3Checks + step4Checks
        let summary: String = {
            if step1EffectiveOK && step2OK && countrydOK == true && step4OK {
                return s.eligibility.americiumLinwoodBlocked
                    ? L("本机基础 Apple 智能环境已全部就绪！（注：新版 LLM Siri 灰度门由 Apple 服务端控制，当前暂未开放。）", ja: "基本の Apple Intelligence 環境はすべて準備完了です！（※新版 LLM Siri は Apple サーバー側の段階開放待ちです）", en: "Core Apple Intelligence environment is ready! (Note: the new LLM Siri rollout gate is controlled by Apple servers and not yet open.)")
                    : L("全部 4 步核心条件均已就绪，可直接在系统设置中启用 Apple 智能与 Siri。", ja: "4つの必須条件がすべて整っています。システム設定から Apple Intelligence と Siri を有効にできます。", en: "All 4 core requirements are ready. You can enable Apple Intelligence & Siri in System Settings.")
            }
            if !regionOK && s.regionClass.isChinaMainland {
                return L("国行 CH/A 设备按下方顺序完成未就绪步骤即可，已完成项已自动折叠。", ja: "中国本土版 CH/A は下の未完了ステップを順に進めてください。完了項目は自動で折りたたまれます。", en: "For China CH/A devices, follow the remaining steps below in order; completed items are collapsed.")
            }
            return L("已完成步骤已自动折叠，按上方「下一步」逐项点按钮解决即可。", ja: "完了済みステップは自動で折りたたまれます。次のステップから順に進めてください。", en: "Completed steps are collapsed. Follow the next pending step below.")
        }()

        return ScenarioEvaluation(
            scenario: .appleIntelligence,
            readiness: readinessFromSteps(steps),
            summary: summary,
            checks: allChecks,
            steps: steps,
            pitfalls: [
                L("国行启用第三方 kext 后，启动策略变为 Permissive，Mac 将无法打开 iPhone/iPad 版 iOS App。", ja: "中国本土版でサードパーティ kext を有効にするとセキュリティが「低」になり、Mac 上で iPhone/iPad アプリを起動できなくなります。", en: "Allowing third-party kexts on China CH/A sets Permissive Security, which disables running iPhone/iPad apps on Mac."),
                L("云端 Siri 报错时切勿疯狂连点重试！触发 Apple 后端 32001 (RATE_LIMITED) 限流后需停手等待数小时。", ja: "クラウド Siri でエラーが出ても連続リトライしないでください。Apple 側の 32001 (RATE_LIMITED) 制限にかかると数時間の待機が必要です。", en: "Do not spam retries if cloud Siri errors! Triggering Apple error 32001 (RATE_LIMITED) requires waiting several hours."),
                L("若曾照旧视频配过 wloc，务必彻底关掉对 Apple 域名的 HTTPS MITM 解密，否则 PCC 证书固定必失败。", ja: "過去に wloc 手順を設定していた場合、Apple ドメインへの HTTPS MITM 復号を完全にオフにしないと PCC の証明書検証が失敗します。", en: "If you previously followed legacy wloc guides, completely disable Apple HTTPS MITM decryption or PCC certificate pinning will fail."),
                L("若同时使用国行 iPhone，伪装区码后「iPhone 镜像」可能受区码不一致影响。", ja: "中国本土版 iPhone と併用している場合、地域コード偽装後に「iPhone ミラーリング」が地域不一致の影響を受けることがあります。", en: "If paired with a China Mainland iPhone, spoofing the Mac region code may affect iPhone Mirroring."),
            ]
        )
    }

    // 2. Siri ChatGPT Extension
    private static func evaluateChatGPTExtension(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let chinaTrackBlocked = s.isChinaAITrackBlockingChatGPT
        let onQwenOS = s.isOnQwenTrackOS
        let qwenBridgeHealthy = s.qwenBridge.installed && s.qwenBridge.running && s.qwenBridge.hostsActive && s.qwenBridge.certTrusted
        let gptOK = s.probes.chatgpt.isOK
        let siriOK = s.probes.siri.isOK
        let tunOK = s.probes.isDaemonTrafficRouted
        let step1OK = (chinaTrackBlocked && qwenBridgeHealthy) || (!probesLoading && gptOK && tunOK && siriOK)

        var checks0: [ScenarioCheckItem] = []
        if chinaTrackBlocked {
            if qwenBridgeHealthy {
                checks0.append(ScenarioCheckItem(
                    title: L("免关 SIP 千问桥接（27.3+）", ja: "SIP 不要 Qwen ブリッジ（27.3+）", en: "Zero-SIP Qwen Bridge (27.3+)"),
                    value: L("运行中 · \(s.qwenBridge.provider.uppercased()) / \(s.qwenBridge.model)", ja: "稼働中 · \(s.qwenBridge.provider.uppercased()) / \(s.qwenBridge.model)", en: "Running · \(s.qwenBridge.provider.uppercased()) / \(s.qwenBridge.model)"),
                    status: .pass,
                    hint: L("Siri 对话、写作工具、视觉智能与画图已定向转发至你的大模型（CA 仅限千问 3 域名）。", ja: "Siri・作文・視覚・画像生成を設定モデルへ転送中（CA は Qwen 3 ドメイン限定）。", en: "Siri, Writing Tools, Visual Intelligence, and image generation are routed to your custom model (CA scoped strictly to 3 Qwen domains).")
                ))
            } else {
                let trackValue: String = {
                    if s.regionClass.isChinaMainland {
                        return onQwenOS
                            ? L("国行 \(s.regionClass.shortBadge)（27.3 扩展栏锁死千问）", ja: "中国本土版 \(s.regionClass.shortBadge)（27.3 は Qwen 固定）", en: "China \(s.regionClass.shortBadge) (27.3 locks extension slot to Qwen)")
                            : L("国行 \(s.regionClass.shortBadge)（需先解锁硬件区码）", ja: "中国本土版 \(s.regionClass.shortBadge)（先に地域コード解除が必要）", en: "China \(s.regionClass.shortBadge) (hardware region unlock required)")
                    }
                    if s.eligibility.effectiveAppStoreRegion == "CN" {
                        return onQwenOS
                            ? L("国区账单 CN（命中中国千问轨）", ja: "中国請求アカウント CN（Qwen 枠）", en: "China Billing CN (hits China Qwen track)")
                            : L("国区账单 CN（需切外区 Apple ID）", ja: "中国請求アカウント CN（海外 Apple Account が必要）", en: "China Billing CN (switch to overseas Apple Account)")
                    }
                    if onQwenOS && s.eligibility.hasStaleChinaGmsCacheAfterEligibilityCleared {
                        return L("资格已脱离，扩展缓存仍为千问（需刷新并重启）", ja: "資格解除済み・Qwen キャッシュ残留（更新＋再起動）", en: "Eligibility cleared, Qwen cache remains (refresh & restart)")
                    }
                    return onQwenOS
                        ? L("中国大陆轨（千问 / Qwen）", ja: "中国本土枠（Qwen）", en: "China Mainland Track (Qwen)")
                        : L("中国大陆地区限制（需切海外地区与定位）", ja: "中国本土地域制限（海外設定・位置切替が必要）", en: "China Mainland region restriction (switch region & location)")
                }()
                let trackHint: String = {
                    if !onQwenOS {
                        return s.regionClass.isChinaMainland
                            ? L("先使用内置 RegionSpoof 解锁国行区码并重启，即可在系统设置中开启 ChatGPT 扩展。", ja: "内蔵 RegionSpoof で地域コードを解除して再起動すると、システム設定で ChatGPT 拡張を有効にできます。", en: "Unlock the China hardware region with built-in RegionSpoof and restart to enable the ChatGPT extension in System Settings.")
                            : L("切换到外区 Apple ID 与海外定位并重启 1 次 Mac，即可启用 ChatGPT 扩展。", ja: "海外 Apple Account と海外位置へ切り替えて Mac を 1 回再起動すると ChatGPT 拡張を利用できます。", en: "Switch to an overseas Apple Account and overseas location, then restart your Mac once to enable the ChatGPT extension.")
                    }
                    return s.regionClass.isChinaMainland
                        ? L("可走「内置 RegionSpoof 切海外真 ChatGPT 轨」，也可点底部「免关 SIP 千问借壳」直接把千问换成 GPT / Claude / Gemini。", ja: "内蔵 RegionSpoof で海外 ChatGPT 枠へ切替えるか、下部の「SIP 不要 Qwen ブリッジ」で GPT / Claude / Gemini へ直接転送できます。", en: "Use built-in RegionSpoof to switch to the overseas ChatGPT track, or use Zero-SIP Qwen Bridge below to route Qwen directly to GPT / Claude / Gemini.")
                        : L("脱离中国账单/定位并刷新资格后重启 1 次 Mac，27.3 会自动重置扩展把千问切换为 ChatGPT。", ja: "中国の請求地域・位置を解除して資格を更新し Mac を 1 回再起動すると、27.3 が自動で Qwen から ChatGPT へ切り替えます。", en: "After clearing China billing/location and refreshing eligibility, restart your Mac once so macOS 27.3 resets the extension from Qwen to ChatGPT.")
                }()
                checks0.append(ScenarioCheckItem(
                    title: onQwenOS
                        ? L("AI 区域轨道（千问 → ChatGPT）", ja: "AI リージョン枠（Qwen → ChatGPT）", en: "AI Region Track (Qwen → ChatGPT)")
                        : L("AI 硬件区码与地区资格", ja: "AI 地域コード・資格", en: "AI Region & Eligibility"),
                    value: trackValue,
                    status: .fail,
                    hint: trackHint
                ))
            }
        }

        let checks1: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("OpenAI 地区与连通性（chatgpt.com）", ja: "OpenAI 地域・接続性（chatgpt.com）", en: "OpenAI Region & Connectivity (chatgpt.com)"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : s.probes.chatgpt.shortText,
                status: probesLoading ? .pending : (gptOK ? .pass : .fail),
                hint: gptOK || probesLoading ? nil : L("OpenAI 独立校验出口 IP，请切至美/日/新等支持节点（避开香港与大陆）。", ja: "OpenAI は独自に出口 IP を判定します。米国・日本・シンガポール等の対応ノードへ切り替えてください（香港・中国本土は不可）。", en: "OpenAI checks exit IP independently. Switch to a US, Japan, or Singapore node (avoid Hong Kong and Mainland China).")
            ),
            ScenarioCheckItem(
                title: L("代理模式与 Siri 后端", ja: "プロキシモード・Siri 接続", en: "Proxy Mode & Siri Backend"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : "\(s.probes.proxyMode.shortLabel) · Siri=\(s.probes.siri.shortText)",
                status: probesLoading ? .pending : ((tunOK && siriOK) ? .pass : .fail),
                hint: (tunOK && siriOK) || probesLoading ? nil : L("SiriPreferenceExtension 进程不走普通 HTTP 代理，必须开 TUN 并放行进程规则。", ja: "SiriPreferenceExtension は通常の HTTP プロキシを通らないため、TUN 有効化とプロセスルールが必要です。", en: "SiriPreferenceExtension bypasses regular HTTP proxies; TUN mode and process rules are required.")
            ),
        ]

        let step0Blocker: String? = {
            guard chinaTrackBlocked else { return nil }
            if !s.eligibilityLockedFiles.isEmpty {
                return onQwenOS
                    ? L("旧方案资格文件被只读锁定，无法脱离千问轨；先一键解锁并刷新资格", ja: "旧方式の資格ファイルロックにより Qwen 枠から抜けられません。先にロック解除＆更新してください", en: "Legacy read-only lock on eligibility files prevents leaving the Qwen track; unlock and refresh eligibility first")
                    : L("旧方案资格文件被只读锁定，先一键解锁并刷新资格", ja: "旧方式の資格ファイルロックが残っています。先にロック解除＆更新してください", en: "Legacy read-only lock on eligibility files; unlock and refresh eligibility first")
            }
            if s.regionClass.isChinaMainland {
                return onQwenOS
                    ? L("国行 CH/A 命中中国千问轨，先安装内置 RegionSpoof 伪装区码并重启切回海外轨", ja: "中国本土版 CH/A は Qwen 枠に固定されます。内蔵 RegionSpoof で地域コードを偽装して海外枠へ切り替えてください", en: "China CH/A hits the China Qwen track; install built-in RegionSpoof and restart to switch overseas")
                    : L("国行 CH/A 受硬件区码限制，先安装内置 RegionSpoof 伪装区码并重启", ja: "中国本土版 CH/A はハードウェア地域コード制限があります。内蔵 RegionSpoof を導入し再起動してください", en: "China CH/A is hardware-region gated; install built-in RegionSpoof and restart")
            }
            if s.eligibility.effectiveAppStoreRegion == "CN" {
                return onQwenOS
                    ? L("当前「媒体与购买项目」为国区 CN，会命中千问轨；先切外区 Apple ID（免关 SIP）", ja: "「メディアと購入」が中国（CN）のため Qwen 枠になります。海外 Apple Account へ切り替えてください（SIP 不要）", en: "Media & Purchases is set to China (CN), which triggers the Qwen track; switch to an overseas Apple Account (no SIP change)")
                    : L("当前「媒体与购买项目」为国区 CN，先切外区 Apple ID（免关 SIP）", ja: "「メディアと購入」が中国（CN）です。海外 Apple Account へ切り替えてください（SIP 不要）", en: "Media & Purchases is set to China (CN); switch to an overseas Apple Account (no SIP change)")
            }
            if s.hasRegionSpoofKext && s.eligibility.isChinaPolicyActiveByEligibility {
                return onQwenOS
                    ? L("升级 27.3 后资格仍滞留在千问轨，刷新 AI 资格并重启 1 次 Mac 即可自动切回 ChatGPT", ja: "macOS 27.3 更新後に資格が Qwen 枠のまま残っています。AI 資格を更新して Mac を 1 回再起動すると ChatGPT へ戻ります", en: "Eligibility is still cached on the Qwen track after updating to 27.3; refresh AI eligibility and restart your Mac once for ChatGPT")
                    : L("区码扩展已安装，刷新 AI 资格并重启 1 次 Mac 即可生效", ja: "地域コード拡張は導入済みです。AI 資格を更新して Mac を 1 回再起動してください", en: "RegionSpoof is installed; refresh AI eligibility and restart your Mac once to apply")
            }
            if s.countrydCombined.contains("CN") {
                return onQwenOS
                    ? L("定位国家码仍为 CN，锁定海外定位并重启 1 次 Mac 即可脱离千问轨", ja: "位置国コードが CN のままです。海外位置をロックして Mac を 1 回再起動してください", en: "Location country code is still CN; lock an overseas location and restart your Mac once to leave the Qwen track")
                    : L("定位国家码仍为 CN，锁定海外定位并重启 1 次 Mac", ja: "位置国コードが CN のままです。海外位置をロックして Mac を 1 回再起動してください", en: "Location country code is still CN; lock an overseas location and restart your Mac once")
            }
            return onQwenOS
                ? L("系统扩展缓存仍停留在千问（CN），刷新服务并重启 1 次 Mac 即可重置为 ChatGPT", ja: "拡張キャッシュが Qwen（CN）のままです。サービスを更新し Mac を 1 回再起動すると ChatGPT へ切り替わります", en: "Extension cache is still on Qwen (CN); refresh services and restart your Mac once to reset to ChatGPT")
                : L("刷新服务并重启 1 次 Mac 后再检查系统设置中的 ChatGPT 扩展", ja: "サービスを更新し Mac を 1 回再起動してからシステム設定で ChatGPT 拡張を確認してください", en: "Refresh services and restart your Mac once, then check the ChatGPT extension in System Settings")
        }()

        let step1Blocker: String? = {
            if probesLoading { return L("正在探测 OpenAI 出口地区与 Siri 连通性…", ja: "OpenAI の出口地域と Siri 接続を診断中…", en: "Probing OpenAI exit region and Siri connectivity…") }
            if !tunOK { return L("当前仅开系统代理，SiriPreferenceExtension 进程无法被接管", ja: "システムプロキシのみのため SiriPreferenceExtension を制御できません", en: "System proxy only; SiriPreferenceExtension cannot be routed without TUN") }
            if !gptOK { return L("OpenAI 接口状态异常（\(s.probes.chatgpt.shortText)），请更换美/日/新节点并置顶规则", ja: "OpenAI 接続が異常です（\(s.probes.chatgpt.shortText)）。米国・日本・シンガポール等のノードへ変更してください", en: "OpenAI endpoint issue (\(s.probes.chatgpt.shortText)); switch to a US/Japan/Singapore node and prioritize rules") }
            if !siriOK { return L("Siri 后端（guzzoni.apple.com）不可达", ja: "Siri サーバー（guzzoni.apple.com）へ到達できません", en: "Siri backend (guzzoni.apple.com) is unreachable") }
            return nil
        }()

        var steps: [ScenarioStep] = []
        if chinaTrackBlocked {
            steps.append(
                ScenarioStep(
                    id: "gpt.step0",
                    number: 1,
                    title: qwenBridgeHealthy
                        ? L("免关 SIP 千问桥接已接管大模型", ja: "SIP 不要 Qwen ブリッジが稼働中", en: "Zero-SIP Qwen Bridge Routing Custom Model")
                        : L("脱离中国千问轨，切回海外 ChatGPT 轨道", ja: "中国 Qwen 枠を解除し海外 ChatGPT 枠へ切替", en: "Leave China Qwen Track & Switch to Overseas ChatGPT"),
                    doneSummary: qwenBridgeHealthy
                        ? L("免关 SIP 桥接运行中 · \(s.qwenBridge.model)", ja: "SIP 不要ブリッジ稼働中 · \(s.qwenBridge.model)", en: "Zero-SIP Bridge Active · \(s.qwenBridge.model)")
                        : L("已处于海外轨道（RoW）", ja: "海外枠（RoW）確認済み", en: "On Overseas Track (RoW)"),
                    blockerReason: qwenBridgeHealthy ? nil : step0Blocker,
                    instructions: s.regionClass.isChinaMainland
                        ? [
                            L("路线 1（海外真轨）：装内置 RegionSpoof 改 LL/A + 外区账单与定位 + 重启，切回原生 ChatGPT 扩展", ja: "方法 1（海外枠）：内蔵 RegionSpoof で LL/A 化＋海外アカウント／位置＋再起動で純正 ChatGPT へ", en: "Option 1 (Native Overseas): install built-in RegionSpoof (LL/A) + overseas billing/location + restart for native ChatGPT"),
                            L("路线 2（免关 SIP 借壳）：点下方「免关 SIP 千问借壳」，填入自己的 GPT / Claude / Gemini API Key 即可直接替换千问", ja: "方法 2（SIP 不要）：下部の「Qwen ブリッジ」から自身の GPT / Claude / Gemini API Key を設定して直接転送", en: "Option 2 (Zero-SIP Bridge): open Zero-SIP Qwen Bridge below and enter your GPT / Claude / Gemini API key to replace Qwen directly")
                        ]
                        : [
                            L("确认「媒体与购买项目」为外区 Apple ID 且定位锁定海外（外版机全程免关 SIP）", ja: "「メディアと購入」を海外 Apple Account にし海外位置をロックします（海外モデルは SIP 不要）", en: "Ensure Media & Purchases uses an overseas Apple Account and location is locked overseas (no SIP change on non-China Macs)"),
                            L("刷新 AI 资格/服务并重启 1 次 Mac，系统会自动重置扩展把千问切换为 ChatGPT", ja: "AI 資格／サービスを更新して Mac を 1 回再起動すると、自動で Qwen から ChatGPT へリセットされます", en: "Refresh AI eligibility/services and restart your Mac once; macOS will reset the extension from Qwen to ChatGPT")
                        ],
                    statusChecks: checks0,
                    completed: qwenBridgeHealthy,
                    primaryAction: .openSystemSettings(label: L("打开 Apple 智能与 Siri 设置", ja: "Apple Intelligence と Siri 設定を開く", en: "Open Apple Intelligence & Siri Settings"), urlString: "x-apple.systempreferences:com.apple.Siri-Settings.extension"),
                    secondaryActions: [.refreshPCCDaemons, .recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check"))],
                    relatedProxySection: false
                )
            )
        }
        let netStepNumber = chinaTrackBlocked ? 2 : 1
        let toggleStepNumber = chinaTrackBlocked ? 3 : 2
        steps.append(contentsOf: [
            ScenarioStep(
                id: "gpt.step1",
                number: netStepNumber,
                title: L("打开代理「TUN 模式」并切换到美 / 日 / 新节点（避开香港）", ja: "プロキシの「TUN モード」をオンにして米国・日本・シンガポールノードへ切替", en: "Enable Proxy TUN Mode & Pick a US / Japan / Singapore Node (Avoid HK)"),
                doneSummary: "OpenAI \(s.probes.chatgpt.shortText) · \(s.probes.proxyMode.shortLabel)",
                blockerReason: step1Blocker,
                instructions: [
                    L("在代理软件开启「TUN / 增强模式」，节点选美国 / 日本 / 新加坡（OpenAI 不支持香港与大陆）", ja: "プロキシアプリで「TUN / 拡張モード」をオンにし、米国・日本・シンガポール等を選択します（香港・中国本土は OpenAI 非対応）", en: "Enable TUN / Enhanced Mode in your proxy and choose a US, Japan, or Singapore node (OpenAI does not support Hong Kong or Mainland China)"),
                    L("如果规则模式下仍受限：最省事是先切「全局（Global）」测试，或点下方「让 AI 帮我自动改好代理」把 ChatGPT 规则加上", ja: "ルールモードで制限される場合はまず「Global」でテストするか、下の「AI にプロキシ設定を任せる」で ChatGPT ルールを追加してください", en: "If still blocked in rule mode, test in Global mode first or click \"Let AI Configure Proxy\" below to add ChatGPT rules")
                ],
                statusChecks: checks1,
                completed: step1OK,
                primaryAction: tunOK
                    ? .copyAIProxyFix(label: L("不会配？让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を自動調整してもらう", en: "Need Help? Let AI Configure Proxy"), scenario: .chatgptExtension)
                    : .recheckNow(label: L("我已开 TUN 并换节点，重新检测", ja: "TUN・ノード切替済み・再診断", en: "TUN & Node Ready, Re-check")),
                secondaryActions: [
                    tunOK ? .recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check")) : .copyAIProxyFix(label: L("让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を任せる", en: "Let AI Configure Proxy"), scenario: .chatgptExtension),
                    .revealProxyRules(label: L("手动查看规则（进阶）", ja: "ルールを手動表示（上級）", en: "View Rules Manually (Adv.)"), scenarios: [.chatgptExtension, .appleIntelligence]),
                ],
                relatedProxySection: true
            ),
            ScenarioStep(
                id: "gpt.step2",
                number: toggleStepNumber,
                title: (chinaTrackBlocked && qwenBridgeHealthy)
                    ? L("在系统设置中开启「使用千问」并登录（桥接生效必开）", ja: "システム設定で「Qwen を使用」をオンにしてサインイン（必須）", en: "Turn On \"Use Qwen\" & Sign In in System Settings (Required for Bridge)")
                    : L("在系统设置中开启（或重开一次）「使用 ChatGPT」", ja: "システム設定で「ChatGPT を使用」をオン（または再オン）にする", en: "Turn On (or Toggle) \"Use ChatGPT\" in System Settings"),
                doneSummary: (chinaTrackBlocked && qwenBridgeHealthy)
                    ? L("系统设置已开启「使用千问」", ja: "システム設定で「Qwen を使用」が有効", en: "\"Use Qwen\" enabled in System Settings")
                    : L("已手动确认开启", ja: "手動確認済み", en: "Manually confirmed"),
                blockerReason: (chinaTrackBlocked && qwenBridgeHealthy)
                    ? L("本地桥接已在运行，但系统设置尚未开启「使用千问」；不开启时直接问 Siri 会卡在「正在处理…」", ja: "ブリッジは稼働中ですがシステム設定の「Qwen を使用」がオフのため、Siri が処理中で止まります", en: "Local bridge is running, but \"Use Qwen\" is off in System Settings — Siri will hang on \"Working…\" until enabled")
                    : L("打开系统设置启用 ChatGPT 扩展；若曾报 unavailable，临时全局关开一次开关即可", ja: "システム設定で ChatGPT 拡張を有効にしてください（unavailable と出た場合は一時的に Global でオフ→オン）", en: "Enable the ChatGPT extension in System Settings; if it shows unavailable, toggle it off and on under Global mode"),
                instructions: (chinaTrackBlocked && qwenBridgeHealthy)
                    ? [
                        L("打开「系统设置 → Apple 智能与 Siri → 扩展 → 千问」，开启「使用千问」并完成登录", ja: "「システム設定 → Apple Intelligence と Siri → 拡張機能 → Qwen」で「Qwen を使用」をオンにしてサインインします", en: "Open System Settings → Apple Intelligence & Siri → Extensions → Qwen, turn on \"Use Qwen\" and sign in"),
                        L("登录页支持「免手机号一键本地授权」或「官方千问手机号透传」；开启后 Siri 与写作工具自动调用你的模型", ja: "サインイン画面で「電話番号不要のローカル認証」または「公式 Qwen 透過ログイン」を選択可能；有効化後は設定モデルへ転送されます", en: "Choose Instant Local Sign-In (no CN phone needed) or Official Qwen passthrough on the sign-in sheet; Siri and Writing Tools then route to your model")
                    ]
                    : [
                        L("打开「系统设置 → Apple 智能与 Siri → ChatGPT」，开启「使用 ChatGPT」", ja: "「システム設定 → Apple Intelligence と Siri → ChatGPT」を開き、「ChatGPT を使用」をオンにします", en: "Open System Settings → Apple Intelligence & Siri → ChatGPT and turn on \"Use ChatGPT\""),
                        L("若提示 ChatGPT is unavailable：代理临时切全局（Global）+ TUN，关闭再重开开关刷新鉴权，生效后切回规则模式", ja: "「ChatGPT is unavailable」と出る場合は一時的に Global + TUN にしてスイッチをオフ→オンで認証を更新し、完了後にルールモードへ戻します", en: "If you see \"ChatGPT is unavailable\": temporarily switch proxy to Global + TUN, toggle ChatGPT off and back on to refresh auth, then return to rule mode")
                    ],
                statusChecks: (chinaTrackBlocked && qwenBridgeHealthy)
                    ? [
                        ScenarioCheckItem(
                            title: L("系统设置「使用千问」开关", ja: "システム設定「Qwen を使用」", en: "System Settings \"Use Qwen\" Switch"),
                            value: s.systemQwenExtension == .enabled
                                ? L("已开启", ja: "オン", en: "On")
                                : (s.systemQwenExtension == .disabled ? L("未开启（必开）", ja: "オフ（必須）", en: "Off (Required)") : L("待确认", ja: "要確認", en: "Needs Confirmation")),
                            status: s.systemQwenExtension == .enabled ? .pass : (s.systemQwenExtension == .disabled ? .fail : .warning),
                            hint: s.systemQwenExtension == .enabled
                                ? nil
                                : L("桥接只接管千问流量，必须先在系统设置里打开并登录千问扩展，Siri 才会把问题发往桥接。", ja: "ブリッジは Qwen 経由の通信を転送するため、先にシステム設定で Qwen を有効化・サインインしてください。", en: "The bridge intercepts Qwen extension traffic only; enable and sign in to Qwen in System Settings first so Siri sends requests through it.")
                        )
                    ]
                    : [],
                completed: (chinaTrackBlocked && qwenBridgeHealthy)
                    ? (s.systemQwenExtension == .enabled ? true : (s.systemQwenExtension == .disabled ? false : nil))
                    : nil,
                primaryAction: .openSystemSettings(
                    label: (chinaTrackBlocked && qwenBridgeHealthy)
                        ? L("打开 Siri 设置去开千问", ja: "Siri 設定で Qwen を開く", en: "Open Siri Settings for Qwen")
                        : L("打开 Siri 与 ChatGPT 设置", ja: "Siri と ChatGPT の設定を開く", en: "Open Siri & ChatGPT Settings"),
                    urlString: "x-apple.systempreferences:com.apple.Siri-Settings.extension"
                ),
                secondaryActions: [.refreshPCCDaemons],
                relatedProxySection: false
            ),
        ])

        return ScenarioEvaluation(
            scenario: .chatgptExtension,
            readiness: readinessFromSteps(steps),
            summary: chinaTrackBlocked
                ? (qwenBridgeHealthy
                    ? L("免关 SIP 千问桥接运行中（\(s.qwenBridge.model)），Siri 对话、写作工具、视觉智能与画图已定向转发至你的大模型。", ja: "SIP 不要の Qwen ブリッジが稼働中（\(s.qwenBridge.model)）。Siri・作文・視覚・画像生成が設定モデルへ転送されます。", en: "Zero-SIP Qwen Bridge is active (\(s.qwenBridge.model)), routing Siri, Writing Tools, Visual Intelligence, and image generation to your custom model.")
                    : L("当前命中中国大陆轨（27.3 扩展栏默认显示千问），可切海外轨用原生 ChatGPT，或免关 SIP 启用内置千问桥接换任意大模型。", ja: "現在中国本土枠（27.3 は既定で Qwen 表示）です。海外枠へ切替えるか、SIP 不要の Qwen ブリッジで任意モデルへ転送できます。", en: "Currently on the China Mainland track (27.3 shows Qwen by default). Switch to the overseas track for native ChatGPT, or use Zero-SIP Qwen Bridge to connect any model."))
                : L("ChatGPT 扩展由 OpenAI 独立判区，只要 OpenAI 域名与 SiriPreferenceExtension 同时走 TUN 下的支持节点即可。", ja: "ChatGPT 拡張は OpenAI 側で独自に地域判定されます。OpenAI ドメインと SiriPreferenceExtension の両方を TUN 経由の対応ノードに通せば利用できます。", en: "OpenAI checks region independently for ChatGPT Extension; route both OpenAI domains and SiriPreferenceExtension through a supported node over TUN."),
            checks: checks0 + checks1,
            steps: steps,
            pitfalls: [
                L("macOS 27.3 中千问与 ChatGPT 属互斥区域轨；刚切离中国轨后需重启 1 次 Mac，系统才会自动把扩展从千问重置为 ChatGPT。", ja: "macOS 27.3 では Qwen と ChatGPT は排他的な地域枠です。中国枠を解除したら Mac を 1 回再起動すると自動で ChatGPT へ切り替わります。", en: "In macOS 27.3, Qwen and ChatGPT are mutually exclusive regional tracks. Restart your Mac once after leaving the China track to reset the extension to ChatGPT."),
                L("即使图乐园与照片 AI 正常，只要 SiriPreferenceExtension 漏分流或走香港节点，就会报 ChatGPT unavailable。", ja: "Image Playground や写真 AI が動作しても、SiriPreferenceExtension の振り分け漏れや香港ノード経由があると ChatGPT unavailable になります。", en: "Even when Image Playground and Photos AI work, ChatGPT reports unavailable if SiriPreferenceExtension bypasses proxy rules or exits via Hong Kong."),
                L("写作工具在完全空白内容上直接调用 ChatGPT 是系统已知 Bug，先输入几个字再调用即可。", ja: "作文ツールで空欄のまま ChatGPT を呼び出すと失敗するのは macOS の既知の不具合です。数文字入力してから呼び出してください。", en: "Invoking ChatGPT in Writing Tools on completely blank text is a known macOS bug — type a few characters first."),
            ]
        )
    }

    // 3. Apple News & News+ (decoupled from ActiveTileGroup.pbd!)
    private static func evaluateAppleNews(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let localeOK = CompanionParsers.newsSupportedRegions.contains(s.systemRegionCode)
        let countrydOK = !s.countrydCombined.contains("CN") && (!s.countrydCombined.isEmpty || !s.countrydPresent)
        let pepOK = s.probes.pepGcc.map { CompanionParsers.newsSupportedRegions.contains($0.uppercased()) } ?? false
        let tunOK = s.probes.isDaemonTrafficRouted
        let step1OK = localeOK && countrydOK
        let step2OK = !probesLoading && pepOK && tunOK

        let storeCC = s.eligibility.effectiveAppStoreRegion
        var checks1: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("系统地区（AppleLocale）", ja: "システム地域（AppleLocale）", en: "System Region (AppleLocale)"),
                value: "\(s.localeIdentifier)（\(s.systemRegionCode.isEmpty ? L("未知", ja: "不明", en: "Unknown") : s.systemRegionCode)）",
                status: localeOK ? .pass : .fail,
                hint: localeOK ? nil : L("Apple News 仅对 US / GB / CA / AU 开放；可在软件内免密码切美区并保留原语言界面。", ja: "Apple News はシステム地域 US / GB / CA / AU が必要です。アプリ内で表示言語を維持したままパスワード不要で米国地域へ切り替えられます。", en: "Apple News requires system region US, GB, CA, or AU. You can switch to US without a password in this app while keeping your interface language.")
            ),
            ScenarioCheckItem(
                title: L("countryd 国家码", ja: "countryd 国コード", en: "countryd Country Code"),
                value: s.countrydCombined.isEmpty ? L("未读取", ja: "未取得", en: "Unread") : "\(s.countrydCombined.joined(separator: ","))（\(s.countrydLocked ? L("已锁", ja: "ロック済", en: "Locked") : L("未锁", ja: "未ロック", en: "Unlocked"))）",
                status: countrydOK ? .pass : .fail,
                hint: countrydOK ? nil : L("周边 Wi-Fi 广播 CN 会导致 News 提示当前地区不可用，用 MacGPS 锁定海外即可根治。", ja: "周囲の Wi-Fi の CN 信号により Apple News が地域外扱いになります。海外位置ロックで根本解決できます。", en: "Nearby China Wi-Fi signals broadcasting CN cause News to say unavailable in your region. Locking overseas location fixes this permanently.")
            ),
        ]
        if let storeCC, !storeCC.isEmpty, !CompanionParsers.newsSupportedRegions.contains(storeCC.uppercased()) {
            checks1.append(ScenarioCheckItem(
                title: L("Apple News+ 订阅账号地区", ja: "Apple News+ サブスクリプション地域", en: "Apple News+ Account Region"),
                value: L("\(storeCC)（免费版可用 · 订阅 News+ 需 US/GB/CA/AU 账号）", ja: "\(storeCC)（無料記事は利用可 · News+ 購読は US/GB/CA/AU アカウントが必要）", en: "\(storeCC) (Free edition works · News+ requires US/GB/CA/AU account)"),
                status: .info,
                hint: L("切换系统地区即可免费阅读 Apple News；如需付费订阅 Apple News+，媒体与购买项目需使用美/英/加/澳 Apple ID。", ja: "システム地域を US へ切り替えるだけで無料の Apple News を読めます。有料の Apple News+ を契約する場合のみ US/GB/CA/AU の Apple Account が必要です。", en: "Changing system region unlocks free Apple News; a US/GB/CA/AU Apple Account in Media & Purchases is only needed for paid Apple News+.")
            ))
        }
        let checks2: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("Apple 出口国家（pep/gcc）", ja: "Apple 出口国（pep/gcc）", en: "Apple Exit Country (pep/gcc)"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : (s.probes.pepGcc ?? L("检测失败", ja: "診断失敗", en: "Check Failed")),
                status: probesLoading ? .pending : (pepOK ? .pass : .fail),
                hint: pepOK || probesLoading ? nil : L("需在代理中把 ls.apple.com、gateway.icloud.com 与 news-*.apple.com 指向美/英/加/澳节点。", ja: "プロキシで ls.apple.com・gateway.icloud.com・news-*.apple.com を US / GB / CA / AU ノードへ設定してください。", en: "Route ls.apple.com, gateway.icloud.com, and news-*.apple.com to a US, GB, CA, or AU node.")
            ),
            ScenarioCheckItem(
                title: L("代理接管模式", ja: "プロキシ制御モード", en: "Proxy Routing Mode"),
                value: s.probes.proxyMode.shortLabel,
                status: tunOK ? .pass : .fail,
                hint: tunOK ? nil : L("未开 TUN 时 News 图片资源易加载空白。", ja: "TUN がオフだと News の画像が白紙になりやすくなります。", en: "Without TUN mode, Apple News images often load blank.")
            ),
        ]

        let step1Blocker: String? = {
            if !localeOK && !countrydOK { return L("系统地区为 \(s.systemRegionCode) 且 countryd 含 CN，用 MacGPS 一步改好并保留中文界面", ja: "システム地域が \(s.systemRegionCode) かつ countryd に CN が含まれます。アプリ内で表示言語を維持したまま一括設定できます", en: "System region is \(s.systemRegionCode) and countryd includes CN; fix both in one step while keeping your UI language") }
            if !localeOK { return L("系统地区（\(s.systemRegionCode)）不在 US/GB/CA/AU 支持范围", ja: "システム地域（\(s.systemRegionCode)）が US/GB/CA/AU の対象外です", en: "System region (\(s.systemRegionCode)) is outside US/GB/CA/AU") }
            if !countrydOK { return L("countryd 含 CN，易导致 News 报「当前地区无法使用」", ja: "countryd に CN が含まれており、Apple News が地域非対応になります", en: "countryd includes CN, causing Apple News to report unavailable in your region") }
            return nil
        }()
        let step2Blocker: String? = {
            if probesLoading { return L("正在探测 Apple 出口国家（pep/gcc）…", ja: "Apple 出口国（pep/gcc）を診断中…", en: "Probing Apple exit country (pep/gcc)…") }
            if !tunOK { return L("未开启代理 TUN 模式，News 图片易加载失败", ja: "プロキシの TUN モードがオフのため News の画像読み込みに失敗しやすくなります", en: "Proxy TUN mode is off; Apple News images may fail to load") }
            if !pepOK { return L("Apple 出口检测为 \(s.probes.pepGcc ?? "失败")，需把 Apple News 与 ls.apple.com 指向美/英/加/澳节点", ja: "Apple 出口が \(s.probes.pepGcc ?? "失敗") です。Apple News と ls.apple.com を US/GB/CA/AU ノードへ向けてください", en: "Apple exit is \(s.probes.pepGcc ?? "Failed"); route Apple News and ls.apple.com to a US/GB/CA/AU node") }
            return nil
        }()

        let steps: [ScenarioStep] = [
            ScenarioStep(
                id: "news.step1",
                number: 1,
                title: L("用 MacGPS 锁定美区定位并切换系统地区（保留中文、免关 SIP）", ja: "海外位置ロック＆システム地域を US へ切替（表示言語維持・SIP 不要）", en: "Lock US Location & Switch System Region via MacGPS (Keep Language, No SIP)"),
                doneSummary: L("地区 \(s.systemRegionCode) · countryd \(s.countrydCombined.joined(separator: ","))", ja: "地域 \(s.systemRegionCode) · countryd \(s.countrydCombined.joined(separator: ","))", en: "Region \(s.systemRegionCode) · countryd \(s.countrydCombined.joined(separator: ","))"),
                blockerReason: step1Blocker,
                instructions: [
                    L("点击下方按钮打开 MacGPS（已自动预选 Apple Park 美区，全程无需关 SIP 或改英文）", ja: "アプリ内のワンクリック設定で Apple Park（US）を設定します（SIP 無効化や英語化は不要）", en: "Click below to open MacGPS (preselected to Apple Park US; no SIP change or English switch required)"),
                    L("保持「海外地区同步」开启 → 点「应用位置」→ 勾选「同时将系统地区改为 US（保留中文界面）」并重启 Mac", ja: "位置情報と countryd をロックし、システム地域を US へ切り替えたあと Mac を再起動します", en: "Keep Overseas Region Sync on → click Apply Location → check Switch System Region to US (keep UI language) and restart your Mac")
                ],
                statusChecks: checks1,
                completed: step1OK,
                primaryAction: .openMacGPS(preset: "apple-park", label: s.macGPS != nil ? L("打开 MacGPS（预选美区）", ja: "MacGPS を開く（米国プリセット）", en: "Open MacGPS (US Preset)") : L("下载安装 MacGPS", ja: "MacGPS をダウンロード", en: "Download MacGPS")),
                secondaryActions: [.recheckNow(label: L("我已重启，重新检测", ja: "再起動済み・再診断", en: "Restarted, Re-check"))],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "news.step2",
                number: 2,
                title: L("打开代理「TUN 模式」并切到美 / 英 / 加 / 澳节点", ja: "プロキシの「TUN モード」をオンにして US / GB / CA / AU ノードへ切替", en: "Enable Proxy TUN Mode & Switch to US / GB / CA / AU Node"),
                doneSummary: L("出口 \(s.probes.pepGcc ?? "海外") · \(s.probes.proxyMode.shortLabel)", ja: "出口 \(s.probes.pepGcc ?? "海外") · \(s.probes.proxyMode.shortLabel)", en: "Exit \(s.probes.pepGcc ?? "Overseas") · \(s.probes.proxyMode.shortLabel)"),
                blockerReason: step2Blocker,
                instructions: [
                    L("在代理软件打开「TUN / 增强模式」，选美国 / 英国 / 加拿大 / 澳大利亚节点（不开 TUN 时图片常加载空白）", ja: "プロキシで「TUN / 拡張モード」をオンにし、US / GB / CA / AU ノードを選択します（TUN オフ時は画像が読み込まれにくい）", en: "Enable TUN / Enhanced Mode in your proxy and pick a US, GB, CA, or AU node (images often load blank without TUN)"),
                    L("如果规则模式下出口仍显示 CN：先切「全局（Global）」立刻就能看；不想一直开全局，点下方「让 AI 帮我自动改好代理」", ja: "ルールモードで出口が CN のままなら一時的に Global で確認するか、下の「AI にプロキシ設定を任せる」をご利用ください", en: "If rule mode still exits as CN, test in Global mode first or click \"Let AI Configure Proxy\" below")
                ],
                statusChecks: checks2,
                completed: step2OK,
                primaryAction: tunOK
                    ? .copyAIProxyFix(label: L("不会配？让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を自動調整してもらう", en: "Need Help? Let AI Configure Proxy"), scenario: .appleNews)
                    : .recheckNow(label: L("我已开 TUN，重新检测", ja: "TUN をオンにした・再診断", en: "TUN Enabled, Re-check")),
                secondaryActions: [
                    tunOK ? .recheckNow(label: L("重新检测网络", ja: "ネットワーク再診断", en: "Re-check Network")) : .copyAIProxyFix(label: L("让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を任せる", en: "Let AI Configure Proxy"), scenario: .appleNews),
                    .revealProxyRules(label: L("手动查看规则（进阶）", ja: "ルールを手動表示（上級）", en: "View Rules Manually (Adv.)"), scenarios: [.appleNews, .intlMaps]),
                ],
                relatedProxySection: true
            ),
        ]

        return ScenarioEvaluation(
            scenario: .appleNews,
            readiness: readinessFromSteps(steps),
            summary: L("解锁 Apple News 无需关 SIP、无需改英文！核心只需 MacGPS 锁海外 + 系统地区 US/GB/CA/AU + 代理放行。", ja: "Apple News の有効化は SIP 無効化も英語化も不要です。海外位置ロック＋地域 US/GB/CA/AU＋プロキシ設定だけで利用できます。", en: "Unlocking Apple News needs no SIP changes and no language switch — just overseas location lock, US/GB/CA/AU region, and proxy routing."),
            checks: checks1 + checks2,
            steps: steps,
            pitfalls: [
                L("如果打开 News 提示「当前地区无法使用」，90% 是周围国内 Wi-Fi 广播把 countryd 冲回 CN；用 MacGPS 锁定 countryd 并重启即可根治。", ja: "News で「現在の地域では利用できません」と出る場合、ほとんどが周囲の中国 Wi-Fi 信号による countryd の CN 上書きです。海外ロック＋再起動で解決します。", en: "If News says unavailable in your region, 90% of the time nearby China Wi-Fi reset countryd to CN; lock countryd overseas and restart to fix it."),
                L("若报 Feed Unavailable 或图片空白，检查代理是否把 gateway.icloud.com 与 news-*.apple.com 置顶走美区并开启 TUN。", ja: "Feed Unavailable や画像白紙が出る場合は、gateway.icloud.com と news-*.apple.com を先頭で US 経由にし TUN を有効化してください。", en: "If Feed Unavailable or blank images appear, pin gateway.icloud.com and news-*.apple.com to a US node and enable TUN."),
            ]
        )
    }

    // 4. International Apple Maps & 3D
    private static func evaluateIntlMaps(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let mapsNetOK = s.probes.mapsTile.isOK
        let pepOK = (s.probes.pepGcc != nil && s.probes.pepGcc != "CN")
        let countrydOK = !s.countrydCombined.contains("CN") && (!s.countrydCombined.isEmpty || !s.countrydPresent)
        let tileNotCN = s.tileGroupStatus != .chinaAutoNavi
        let tunOK = s.probes.isDaemonTrafficRouted

        let step1OK = !probesLoading && mapsNetOK && pepOK && tunOK
        let step2OK = countrydOK && tileNotCN

        let checks1: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("国际版地图服务器（gspe21 / gspe19-ssl）", ja: "海外版マップサーバー（gspe21 / gspe19-ssl）", en: "International Maps Servers (gspe21 / gspe19-ssl)"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : s.probes.mapsTile.shortText,
                status: probesLoading ? .pending : (mapsNetOK ? .pass : .fail),
                hint: mapsNetOK || probesLoading ? nil : L("连不上国际地图服务器时锁海外会出现黑格，请先让 *.ls.apple.com 走海外代理。", ja: "海外マップサーバーへ到達できない状態で海外ロックすると黒タイルになります。先に *.ls.apple.com を海外プロキシへ通してください。", en: "Locking overseas while international Maps servers are unreachable causes black tiles. Route *.ls.apple.com through an overseas proxy first.")
            ),
            ScenarioCheckItem(
                title: L("代理 TUN 与出口（pep/gcc）", ja: "プロキシ TUN・出口（pep/gcc）", en: "Proxy TUN & Exit (pep/gcc)"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : L("\(s.probes.proxyMode.shortLabel) · 出口=\(s.probes.pepGcc ?? "失败")", ja: "\(s.probes.proxyMode.shortLabel) · 出口=\(s.probes.pepGcc ?? "失敗")", en: "\(s.probes.proxyMode.shortLabel) · Exit=\(s.probes.pepGcc ?? "Failed")"),
                status: probesLoading ? .pending : ((tunOK && pepOK) ? .pass : .fail),
                hint: (tunOK && pepOK) || probesLoading ? nil : L("地图后台 geod 不走普通系统代理，必须开 TUN 并将 ls.apple.com 指向海外。", ja: "マップのバックグラウンド geod は通常のシステムプロキシを通らないため、TUN 有効化と ls.apple.com の海外ルーティングが必須です。", en: "Maps daemon geod bypasses regular system proxy; TUN mode and overseas routing for ls.apple.com are required.")
            ),
        ]
        let checks2: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("countryd 锁定状态", ja: "countryd ロック状態", en: "countryd Lock Status"),
                value: s.countrydCombined.isEmpty ? L("未读取", ja: "未取得", en: "Unread") : "\(s.countrydCombined.joined(separator: ","))（\(s.countrydLocked ? L("已锁", ja: "ロック済", en: "Locked") : L("未锁", ja: "未ロック", en: "Unlocked"))）",
                status: countrydOK ? .pass : .fail,
                hint: countrydOK ? nil : L("打开 MacGPS 选海外城市并保持「海外地区同步」开启。", ja: "アプリ内で海外ロケーションを設定し、countryd をロックしてください。", en: "Choose an overseas city in MacGPS with Overseas Region Sync enabled.")
            ),
            ScenarioCheckItem(
                title: L("地图瓦片来源（ActiveTileGroup.pbd）", ja: "マップタイルソース（ActiveTileGroup.pbd）", en: "Map Tile Source (ActiveTileGroup.pbd)"),
                value: s.tileGroupStatus.label,
                status: s.tileGroupStatus == .international ? .pass : (s.tileGroupStatus == .chinaAutoNavi ? .fail : .info),
                hint: s.tileGroupStatus == .chinaAutoNavi ? L("仍残留高德国内服缓存，在 MacGPS 诊断页点「重置地图缓存」即可刷新。", ja: "中国国内マップ（AutoNavi）のキャッシュが残っています。「マップキャッシュをリセット」で更新してください。", en: "China AutoNavi cache still remains; click \"Reset Maps Cache\" in MacGPS Diagnostics to refresh.") : nil
            ),
        ]

        let step1Blocker: String? = {
            if probesLoading { return L("正在探测国际地图服务器与代理出口…", ja: "海外マップサーバーと出口を診断中…", en: "Probing international Maps servers and proxy exit…") }
            if !tunOK { return L("未开启代理 TUN 模式，地图后台进程 geod 无法连国际服（容易黑格）", ja: "プロキシの TUN モードがオフのため、geod が海外サーバーへ接続できず黒タイルになりやすくなります", en: "Proxy TUN mode is off; Maps daemon geod cannot reach international servers (causes black tiles)") }
            if !pepOK || !mapsNetOK { return L("ls.apple.com 出口或国际地图服务器不可达，请先置顶地图代理规则", ja: "ls.apple.com の出口または海外マップサーバーへ到達できません。マップ用プロキシルールを先頭に追加してください", en: "ls.apple.com exit or international Maps servers unreachable; prioritize Maps proxy rules first") }
            return nil
        }()
        let step2Blocker: String? = {
            if !countrydOK { return L("countryd 仍含 CN，苹果地图会被切回高德国内服", ja: "countryd に CN が残っているため、Apple マップが中国本土版へ戻されます", en: "countryd still contains CN, causing Apple Maps to fall back to China AutoNavi") }
            if !tileNotCN { return L("ActiveTileGroup 仍为高德国内服缓存，请在 MacGPS 重置地图缓存", ja: "ActiveTileGroup に中国本土マップのキャッシュが残っています。マップキャッシュをリセットしてください", en: "ActiveTileGroup still caches China AutoNavi tiles; reset Maps cache in MacGPS") }
            return nil
        }()

        let steps: [ScenarioStep] = [
            ScenarioStep(
                id: "maps.step1",
                number: 1,
                title: L("打开代理「TUN 模式」并切到海外节点（防地图黑格）", ja: "プロキシの「TUN モード」をオンにして海外ノードへ切替（黒タイル防止）", en: "Enable Proxy TUN Mode & Pick an Overseas Node (Prevent Black Tiles)"),
                doneSummary: L("国际服连通 · 出口 \(s.probes.pepGcc ?? "海外")", ja: "海外サーバー接続OK · 出口 \(s.probes.pepGcc ?? "海外")", en: "Intl Maps OK · Exit \(s.probes.pepGcc ?? "Overseas")"),
                blockerReason: step1Blocker,
                instructions: [
                    L("在代理软件打开「TUN / 增强模式」并选海外节点（不开 TUN 时苹果地图容易出现黑色网格）", ja: "プロキシで「TUN / 拡張モード」をオンにして海外ノードを選びます（TUN オフ時は黒タイルが発生しやすくなります）", en: "Enable TUN / Enhanced Mode in your proxy and pick an overseas node (Apple Maps often shows black tiles without TUN)"),
                    L("若规则模式下出口仍是 CN：可先切「全局（Global）」测试，或点下方「让 AI 帮我自动改好代理」把苹果地图域名加到规则里", ja: "ルールモードで出口が CN のままなら Global で確認するか、下の「AI にプロキシ設定を任せる」でマップ用ルールを追加してください", en: "If rule mode still exits as CN, test in Global mode or click \"Let AI Configure Proxy\" below to add Maps domains")
                ],
                statusChecks: checks1,
                completed: step1OK,
                primaryAction: tunOK
                    ? .copyAIProxyFix(label: L("不会配？让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を自動調整してもらう", en: "Need Help? Let AI Configure Proxy"), scenario: .intlMaps)
                    : .recheckNow(label: L("我已开 TUN，重新检测", ja: "TUN をオンにした・再診断", en: "TUN Enabled, Re-check")),
                secondaryActions: [
                    tunOK ? .recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check")) : .copyAIProxyFix(label: L("让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を任せる", en: "Let AI Configure Proxy"), scenario: .intlMaps),
                    .revealProxyRules(label: L("手动查看规则（进阶）", ja: "ルールを手動表示（上級）", en: "View Rules Manually (Adv.)"), scenarios: [.intlMaps]),
                ],
                relatedProxySection: true
            ),
            ScenarioStep(
                id: "maps.step2",
                number: 2,
                title: L("用 MacGPS 定位海外并刷新地图缓存（免关 SIP）", ja: "海外位置を設定してマップキャッシュを更新（SIP 無効化不要）", en: "Set Overseas Location & Refresh Maps Cache via MacGPS (No SIP)"),
                doneSummary: "\(s.tileGroupStatus.label) · countryd \(s.countrydCombined.joined(separator: ","))",
                blockerReason: step2Blocker,
                instructions: [
                    L("打开 MacGPS 选旧金山 / 东京 / 伦敦，保持「海外地区同步」开启并点击「应用位置」", ja: "内蔵エンジン（または MacGPS）でサンフランシスコ／東京／ロンドンを設定し、countryd をロックします", en: "Open MacGPS, choose San Francisco / Tokyo / London with Overseas Region Sync on, and click Apply Location"),
                    L("重启 Mac 后打开本机苹果「地图」，左下角「法律」跳转 gspe21-ssl 且无高德标即成功", ja: "Mac を再起動して Apple「マップ」を開き、高徳ロゴが消えて 3D 表示・Look Around が使えれば完了です", en: "Restart your Mac and open Apple Maps; if Legal points to gspe21-ssl with no AutoNavi logo, it is active")
                ],
                statusChecks: checks2,
                completed: step2OK,
                primaryAction: .openMacGPS(preset: "san-francisco", label: s.macGPS != nil ? L("打开 MacGPS（预选旧金山）", ja: "MacGPS を開く（サンフランシスコ）", en: "Open MacGPS (San Francisco)") : L("下载安装 MacGPS", ja: "MacGPS をダウンロード", en: "Download MacGPS")),
                secondaryActions: [.recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check"))],
                relatedProxySection: false
            ),
        ]

        return ScenarioEvaluation(
            scenario: .intlMaps,
            readiness: readinessFromSteps(steps),
            summary: L("去掉高德标，解锁 Apple Maps 国际服（3D 精细城市建筑、Look Around 街景与海外公交），全程无需关 SIP。", ja: "高徳ロゴを外し、海外版 Apple マップ（高精細 3D 都市・Look Around・海外乗換案内）を SIP 無効化なしで有効にします。", en: "Remove AutoNavi branding and unlock international Apple Maps (detailed 3D cities, Look Around, global transit) without disabling SIP."),
            checks: checks1 + checks2,
            steps: steps,
            pitfalls: [
                L("如果地图出现黑格且比例尺在 0-100ft 反复跳动，一定是 geod 没走 TUN 模式！开 TUN 后在 MacGPS 点「重置地图缓存」即可秒好。", ja: "マップが黒タイルになり縮尺が小刻みに揺れる場合、geod が TUN を通っていません。TUN をオンにしてマップキャッシュをリセットしてください。", en: "If Maps shows black tiles with the scale bar flickering 0–100ft, geod is bypassing TUN. Turn on TUN and click Reset Maps Cache."),
                L("Look Around 街景仅覆盖海外支持城市（旧金山、纽约、东京、伦敦、台北等），大陆境内无街景。", ja: "Look Around はサンフランシスコ・ニューヨーク・東京・ロンドン・台北など対応エリア限定です（中国本土は対象外）。", en: "Look Around street view is only available in supported overseas cities (San Francisco, New York, Tokyo, London, Taipei, etc.)."),
            ]
        )
    }

    // 5. Spotlight & International Weather
    private static func evaluateSpotlightWeather(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let regionOK = s.systemRegionCode != "CN" && !s.systemRegionCode.isEmpty
        let countrydOK = !s.countrydCombined.contains("CN") && (!s.countrydCombined.isEmpty || !s.countrydPresent)
        let tunOK = s.probes.isDaemonTrafficRouted
        let netOK = !probesLoading && tunOK && s.probes.siri.isOK

        let checks1: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("系统地区与 countryd", ja: "システム地域・countryd", en: "System Region & countryd"),
                value: L("地区=\(s.systemRegionCode) · countryd=\(s.countrydCombined.isEmpty ? "无" : s.countrydCombined.joined(separator: ","))", ja: "地域=\(s.systemRegionCode) · countryd=\(s.countrydCombined.isEmpty ? "なし" : s.countrydCombined.joined(separator: ","))", en: "Region=\(s.systemRegionCode) · countryd=\(s.countrydCombined.isEmpty ? "None" : s.countrydCombined.joined(separator: ","))"),
                status: (regionOK && countrydOK) ? .pass : .fail,
                hint: (regionOK && countrydOK) ? nil : L("将地区与 countryd 切至海外即可恢复国际天气源与 Spotlight 知识建议。", ja: "地域と countryd を海外へ切り替えると、海外版天気ソースと Spotlight 候補が復活します。", en: "Switch system region and countryd overseas to restore international weather sources and Spotlight knowledge suggestions.")
            ),
        ]
        let checks2: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("代理 TUN 与搜索连通性", ja: "プロキシ TUN・検索接続", en: "Proxy TUN & Search Connectivity"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : L("\(s.probes.proxyMode.shortLabel) · 搜索/Siri=\(s.probes.siri.shortText)", ja: "\(s.probes.proxyMode.shortLabel) · 検索/Siri=\(s.probes.siri.shortText)", en: "\(s.probes.proxyMode.shortLabel) · Search/Siri=\(s.probes.siri.shortText)"),
                status: probesLoading ? .pending : (netOK ? .pass : .fail),
                hint: netOK || probesLoading ? nil : L("需开启 TUN 并放行 *.smoot.apple.com。", ja: "TUN を有効にし、*.smoot.apple.com を海外プロキシへ通してください。", en: "Enable TUN mode and route *.smoot.apple.com overseas.")
            ),
        ]

        let steps: [ScenarioStep] = [
            ScenarioStep(
                id: "spot.step1",
                number: 1,
                title: L("通过 MacGPS 将系统地区与 countryd 切至海外", ja: "システム地域と countryd を海外へ切替", en: "Switch System Region & countryd Overseas via MacGPS"),
                doneSummary: L("地区 \(s.systemRegionCode) · countryd 正常", ja: "地域 \(s.systemRegionCode) · countryd 正常", en: "Region \(s.systemRegionCode) · countryd OK"),
                blockerReason: (regionOK && countrydOK) ? nil : L("系统地区或 countryd 仍为 CN", ja: "システム地域または countryd が CN のままです", en: "System region or countryd is still CN"),
                instructions: [
                    L("打开 MacGPS 选海外城市并保持「海外地区同步」开启，应用时切换系统地区（可保留中文界面）", ja: "内蔵エンジン（または MacGPS）で海外ロケーションとシステム地域を切替・ロックします（表示言語は維持）", en: "Open MacGPS, pick an overseas city with Overseas Region Sync on, and switch system region while keeping your UI language"),
                    L("重启后按 ⌘+空格 搜英文词条或打开天气 App 验收", ja: "再起動後、⌘+Space の Spotlight 検索や「天気」アプリで確認してください", en: "Restart, then press ⌘+Space to test Spotlight suggestions or open the Weather app")
                ],
                statusChecks: checks1,
                completed: regionOK && countrydOK,
                primaryAction: .openMacGPS(preset: "apple-park", label: s.macGPS != nil ? L("打开 MacGPS（预选美区）", ja: "MacGPS を開く（米国プリセット）", en: "Open MacGPS (US Preset)") : L("下载安装 MacGPS", ja: "MacGPS をダウンロード", en: "Download MacGPS")),
                secondaryActions: [.recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check"))],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "spot.step2",
                number: 2,
                title: L("打开代理「TUN 模式」并让聚焦搜索走海外", ja: "プロキシの「TUN モード」をオンにして Spotlight 検索を海外経由にする", en: "Enable Proxy TUN Mode & Route Spotlight Overseas"),
                doneSummary: L("\(s.probes.proxyMode.shortLabel) · 连通正常", ja: "\(s.probes.proxyMode.shortLabel) · 接続OK", en: "\(s.probes.proxyMode.shortLabel) · Reachable"),
                blockerReason: netOK ? nil : (probesLoading ? L("正在探测连通性…", ja: "接続を診断中…", en: "Probing connectivity…") : L("请打开代理 TUN 模式并让搜索建议走海外", ja: "プロキシの TUN モードを有効にし、検索候補を海外経由にしてください", en: "Enable proxy TUN mode and route Spotlight suggestions overseas")),
                instructions: [
                    L("打开代理软件的「TUN / 增强模式」并选海外节点", ja: "プロキシアプリで「TUN / 拡張モード」をオンにし、海外ノードを選びます", en: "Enable TUN / Enhanced Mode in your proxy and pick an overseas node"),
                    L("若规则模式下聚焦搜索仍不出现海外百科卡片，点下方「让 AI 帮我自动改好代理」即可", ja: "ルールモードで海外ナレッジカードが出ない場合は、下の「AI にプロキシ設定を任せる」をご利用ください", en: "If Spotlight knowledge cards still do not appear in rule mode, click \"Let AI Configure Proxy\" below")
                ],
                statusChecks: checks2,
                completed: netOK,
                primaryAction: tunOK
                    ? .copyAIProxyFix(label: L("让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を自動調整してもらう", en: "Let AI Configure Proxy"), scenario: .spotlightWeather)
                    : .recheckNow(label: L("我已开 TUN，重新检测", ja: "TUN をオンにした・再診断", en: "TUN Enabled, Re-check")),
                secondaryActions: [
                    tunOK ? .recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check")) : .copyAIProxyFix(label: L("让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を任せる", en: "Let AI Configure Proxy"), scenario: .spotlightWeather),
                    .revealProxyRules(label: L("手动查看规则（进阶）", ja: "ルールを手動表示（上級）", en: "View Rules Manually (Adv.)"), scenarios: [.spotlightWeather]),
                ],
                relatedProxySection: true
            ),
        ]

        return ScenarioEvaluation(
            scenario: .spotlightWeather,
            readiness: readinessFromSteps(steps),
            summary: L("解除国内 Spotlight 联网建议阉割，恢复海外知识卡片与国际天气数据源，无需关 SIP。", ja: "中国本土での Spotlight 候補制限を解除し、海外ナレッジカードと国際天気データを SIP 無効化なしで復元します。", en: "Restore overseas Spotlight knowledge cards and international weather data without disabling SIP."),
            checks: checks1 + checks2,
            steps: steps,
            pitfalls: [
                L("如果代理规则把 *.smoot.apple.com 设为直连，Spotlight 联网建议容易超时或回退。", ja: "*.smoot.apple.com が DIRECT になっていると、Spotlight のオンライン候補がタイムアウトまたは中国版へ戻ります。", en: "If *.smoot.apple.com is set to DIRECT in your proxy, Spotlight suggestions may time out or fall back."),
            ]
        )
    }

    // 6. iCloud+ Private Relay (decoupled from AppleLocale; uses real iCloudCountryCode from eligibility_inputs!)
    private static func evaluatePrivateRelay(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let relayOK = s.probes.privateRelay.isOK
        let iCloudCC = s.eligibility.effectiveICloudRegion
        let iCloudOK: Bool? = iCloudCC.map { $0 != "CN" }

        let checks1: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("主 iCloud 账户地区", ja: "メイン iCloud アカウント地域", en: "Primary iCloud Account Region"),
                value: iCloudCC.map { $0 == "CN" ? L("CN（云上贵州，不支持）", ja: "CN（GCBD・非対応）", en: "CN (GCBD, unsupported)") : L("\($0)（非云上贵州）", ja: "\($0)（対応地域）", en: "\($0) (Supported region)") } ?? L("未能自动读取（请手动确认）", ja: "自動取得不可（手動確認してください）", en: "Unable to read automatically (verify manually)"),
                status: iCloudOK == true ? .pass : (iCloudOK == false ? .fail : .info),
                hint: iCloudOK == true ? nil : L("私密代理只看主 iCloud 账户是否为非云上贵州的外区 iCloud+，与系统地区或定位无关。", ja: "プライベートリレーはメインの iCloud+ アカウント地域（非 CN）のみで決まり、システム地域や位置情報とは無関係です。", en: "Private Relay depends solely on using a non-China iCloud+ primary account, independent of system region or location.")
            ),
        ]
        let checks2: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("Private Relay 中继（mask-api.icloud.com）", ja: "プライベートリレー中継（mask-api.icloud.com）", en: "Private Relay Endpoint (mask-api.icloud.com)"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : s.probes.privateRelay.shortText,
                status: probesLoading ? .pending : (relayOK ? .pass : .fail),
                hint: relayOK || probesLoading ? nil : L("需在代理规则放行 mask-api.icloud.com、mask.icloud.com 及 *.apple-dns.net。", ja: "プロキシルールで mask-api.icloud.com・mask.icloud.com・*.apple-dns.net を海外経由にしてください。", en: "Allow mask-api.icloud.com, mask.icloud.com, and *.apple-dns.net through your proxy rules.")
            ),
        ]

        let steps: [ScenarioStep] = [
            ScenarioStep(
                id: "relay.step1",
                number: 1,
                title: L("使用非云上贵州（外区）iCloud+ 账户并开启私密代理", ja: "海外 iCloud+ アカウントでプライベートリレーをオンにする", en: "Use a Non-China iCloud+ Account & Turn On Private Relay"),
                doneSummary: iCloudCC.map { L("主 iCloud：\($0)", ja: "メイン iCloud：\($0)", en: "Primary iCloud: \($0)") } ?? L("已手动确认", ja: "手動確認済み", en: "Manually confirmed"),
                blockerReason: iCloudOK == false
                    ? L("当前主 iCloud 为云上贵州（CN），无法开启私密代理", ja: "メイン iCloud が中国本土（CN）のため、プライベートリレーを有効にできません", en: "Primary iCloud is China Mainland (CN / GCBD) and does not support Private Relay")
                    : (iCloudOK == nil ? L("请在系统设置确认主 iCloud 为外区 iCloud+", ja: "システム設定でメイン iCloud が海外 iCloud+ か確認してください", en: "Verify in System Settings that your primary iCloud is an overseas iCloud+ account") : nil),
                instructions: [
                    L("打开「系统设置 → Apple 账户 → iCloud → 私密代理」确认已开启", ja: "「システム設定 → Apple Account → iCloud → プライベートリレー」がオンになっているか確認します", en: "Open System Settings → Apple Account → iCloud → Private Relay and confirm it is turned on"),
                    L("注意：国区云上贵州账号会直接隐藏或置灰该开关，仅改 MacGPS 定位无法突破", ja: "注意：中国本土（GCBD）アカウントでは項目が非表示／グレーアウトになり、位置変更だけでは有効化できません", en: "Note: China Mainland (GCBD) accounts hide or grey out this toggle; changing location alone will not enable it")
                ],
                statusChecks: checks1,
                completed: iCloudOK,
                primaryAction: .openSystemSettings(label: L("打开 Apple 账户设置", ja: "Apple Account 設定を開く", en: "Open Apple Account Settings"), urlString: "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings"),
                secondaryActions: [.recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check"))],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "relay.step2",
                number: 2,
                title: L("确保代理允许私密代理中继（mask.icloud.com）连通", ja: "プロキシでプライベートリレー中継（mask.icloud.com）を通過させる", en: "Allow Private Relay Domains (mask.icloud.com) in Proxy"),
                doneSummary: L("mask.icloud.com 连通正常", ja: "mask.icloud.com 接続OK", en: "mask.icloud.com reachable"),
                blockerReason: (!probesLoading && !relayOK)
                    ? L("mask.icloud.com 当前不可达，可能被代理规则拦截或直连失败", ja: "mask.icloud.com に到達できません。プロキシルールで遮断されている可能性があります", en: "mask.icloud.com is currently unreachable; it may be blocked by proxy rules or direct routing")
                    : (probesLoading ? L("正在探测中继连通性…", ja: "リレー接続を診断中…", en: "Probing relay connectivity…") : nil),
                instructions: [
                    L("先确认海外代理节点正常连通；若仍不通，点下方「让 AI 帮我自动改好代理」帮你在规则里放行即可", ja: "海外ノードの接続を確認し、解消しない場合は下の「AI にプロキシ設定を任せる」でリレードメインを通過させてください", en: "Ensure your overseas proxy node is connected; if still unreachable, click \"Let AI Configure Proxy\" below")
                ],
                statusChecks: checks2,
                completed: !probesLoading && relayOK,
                primaryAction: .copyAIProxyFix(label: L("不会配？让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を自動調整してもらう", en: "Need Help? Let AI Configure Proxy"), scenario: .privateRelay),
                secondaryActions: [
                    .recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check")),
                    .revealProxyRules(label: L("手动查看规则（进阶）", ja: "ルールを手動表示（上級）", en: "View Rules Manually (Adv.)"), scenarios: [.privateRelay]),
                ],
                relatedProxySection: true
            ),
        ]

        return ScenarioEvaluation(
            scenario: .privateRelay,
            readiness: readinessFromSteps(steps),
            summary: L("iCloud+ 私密代理取决于非云上贵州的外区 iCloud+ 账号与代理放行，与系统地区（AppleLocale）无关。", ja: "iCloud+ プライベートリレーは海外 iCloud+ アカウントとプロキシ許可のみで動作し、システム地域（AppleLocale）には依存しません。", en: "iCloud+ Private Relay requires a non-China iCloud+ account and proxy access, independent of system region (AppleLocale)."),
            checks: checks1 + checks2,
            steps: steps,
            pitfalls: [
                L("国区云上贵州账号不支持 Private Relay，必须主 iCloud 为外区且订阅 iCloud+。", ja: "中国本土（GCBD）アカウントはプライベートリレー非対応です。メイン iCloud が海外アカウントかつ iCloud+ 契約である必要があります。", en: "China Mainland (GCBD) accounts do not support Private Relay; your primary iCloud account must be overseas with iCloud+."),
                L("若日常代理已接管全部海外流量，Safari 本身已走代理，Private Relay 按需开启即可。", ja: "普段からプロキシ経由で海外通信している場合、Safari もプロキシを通るためプライベートリレーは必要に応じてオンにしてください。", en: "If your proxy already routes Safari traffic overseas, enabling Private Relay is optional."),
            ]
        )
    }

    // 7. Apple TV+ / Books / Podcasts / Music (Fitness+ removed — not on macOS; 90-day limit noted!)
    private static func evaluateMediaSuite(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let pepOK = s.probes.pepGcc != nil && s.probes.pepGcc != "CN"
        let storeCC = s.eligibility.effectiveAppStoreRegion
        let storeOK: Bool? = storeCC.map { $0 != "CN" }

        let checks1: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("媒体与购买项目地区（App Store）", ja: "メディアと購入の地域（App Store）", en: "Media & Purchases Region (App Store)"),
                value: storeCC.map { $0 == "CN" ? L("CN（国区）", ja: "CN（中国本土）", en: "CN (China Mainland)") : L("\($0)（外区）", ja: "\($0)（中国本土以外）", en: "\($0) (Overseas)") } ?? L("未能自动读取（请手动确认）", ja: "自動取得不可（手動確認してください）", en: "Unable to read automatically (verify manually)"),
                status: storeOK == true ? .pass : (storeOK == false ? .fail : .info),
                hint: storeOK == true ? nil : L("只需切换「媒体与购买项目」为外区 Apple ID，无需退出主 iCloud。", ja: "「メディアと購入」のみ海外 Apple Account へ切り替えれば十分で、メイン iCloud からサインアウトする必要はありません。", en: "Switch only Media & Purchases to an overseas Apple Account — no need to sign out of main iCloud.")
            ),
        ]
        let checks2: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("外区代理出口（pep/gcc）", ja: "海外プロキシ出口（pep/gcc）", en: "Overseas Proxy Exit (pep/gcc)"),
                value: probesLoading ? L("探测中…", ja: "診断中…", en: "Probing…") : (s.probes.pepGcc ?? L("不可用", ja: "利用不可", en: "Unavailable")),
                status: probesLoading ? .pending : (pepOK ? .pass : .fail),
                hint: pepOK || probesLoading ? nil : L("Apple TV+、外区图书商店与播客榜单需要对应外区代理出口。", ja: "Apple TV+、海外ブックストア、Podcast チャートには対応地域の出口が必要です。", en: "Apple TV+, overseas Book Store, and Podcasts charts require a matching overseas proxy exit.")
            ),
        ]

        let steps: [ScenarioStep] = [
            ScenarioStep(
                id: "media.step1",
                number: 1,
                title: L("切换「媒体与购买项目」为外区 Apple ID（无需退主 iCloud）", ja: "「メディアと購入」を海外 Apple Account へ切替（メイン iCloud は維持）", en: "Switch Media & Purchases to an Overseas Apple Account (Keep Main iCloud)"),
                doneSummary: storeCC.map { "App Store：\($0)" } ?? L("已手动确认", ja: "手動確認済み", en: "Manually confirmed"),
                blockerReason: storeOK == false
                    ? L("当前 App Store 为国区（CN），需切换外区媒体账号", ja: "現在の App Store が中国本土（CN）です。海外メディアアカウントへ切り替えてください", en: "App Store is currently China Mainland (CN); switch to an overseas media account")
                    : (storeOK == nil ? L("请在账户设置中确认「媒体与购买项目」已登录外区 ID", ja: "アカウント設定で「メディアと購入」が海外 ID か確認してください", en: "Verify in Account Settings that Media & Purchases is signed in with an overseas Apple Account") : nil),
                instructions: [
                    L("打开「系统设置 → 你的名字 → 媒体与购买项目」登出后改登美/日/港区 Apple ID", ja: "「システム設定 → Apple Account → メディアと購入」からサインアウトし、日本・米国・香港などの海外 Apple Account でサインインします", en: "Open System Settings → Your Name → Media & Purchases, sign out, and sign in with a US/JP/HK Apple Account"),
                    L("不会影响原有 iCloud 照片与备忘录；解锁 Apple TV+、外区图书商店、播客榜单与 Apple Music", ja: "元の iCloud 写真やメモには影響せず、Apple TV+・海外ブック・Podcast・Apple Music が利用可能になります", en: "Does not affect your iCloud Photos or Notes; unlocks Apple TV+, overseas Book Store, Podcasts charts, and Apple Music")
                ],
                statusChecks: checks1,
                completed: storeOK,
                primaryAction: .openSystemSettings(label: L("打开账户与媒体设置", ja: "アカウント・メディア設定を開く", en: "Open Account & Media Settings"), urlString: "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings"),
                secondaryActions: [.recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check"))],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "media.step2",
                number: 2,
                title: L("确保代理切到对应外区节点", ja: "プロキシを対応地域の海外ノードへ切替", en: "Switch Proxy to a Matching Overseas Node"),
                doneSummary: L("出口 \(s.probes.pepGcc ?? "海外") 正常", ja: "出口 \(s.probes.pepGcc ?? "海外") 正常", en: "Exit \(s.probes.pepGcc ?? "Overseas") OK"),
                blockerReason: (!probesLoading && !pepOK)
                    ? L("当前网络出口为 \(s.probes.pepGcc ?? "失败")，请切换到美 / 日 / 港等对应节点", ja: "現在の出口は \(s.probes.pepGcc ?? "失敗") です。日本・米国・香港など対応ノードへ切り替えてください", en: "Current exit is \(s.probes.pepGcc ?? "Failed"); switch to a matching US/JP/HK node")
                    : (probesLoading ? L("正在探测网络出口…", ja: "出口を診断中…", en: "Probing network exit…") : nil),
                instructions: [
                    L("在代理软件切换到你外区 Apple ID 对应的地区节点（如美区选美国节点），或临时切「全局」测试", ja: "プロキシで海外 Apple Account と同じ地域のノード（日本アカウントなら日本ノード等）を選ぶか、一時的に Global で確認します", en: "Select a proxy node matching your overseas Apple Account region (e.g., US node for US account), or test in Global mode"),
                    L("想在规则模式下自动分流 TV+ / 图书 / 播客，直接点下方「让 AI 帮我自动改好代理」", ja: "ルールモードで TV+ / ブック / Podcast を自動振り分けしたい場合は、下の「AI にプロキシ設定を任せる」をご利用ください", en: "To auto-route TV+ / Books / Podcasts in rule mode, click \"Let AI Configure Proxy\" below")
                ],
                statusChecks: checks2,
                completed: !probesLoading && pepOK,
                primaryAction: .copyAIProxyFix(label: L("不会配？让 AI 帮我自动改好代理", ja: "AI にプロキシ設定を自動調整してもらう", en: "Need Help? Let AI Configure Proxy"), scenario: .mediaSuite),
                secondaryActions: [
                    .recheckNow(label: L("重新检测", ja: "再診断", en: "Re-check")),
                    .revealProxyRules(label: L("手动查看规则（进阶）", ja: "ルールを手動表示（上級）", en: "View Rules Manually (Adv.)"), scenarios: [.mediaSuite]),
                ],
                relatedProxySection: true
            ),
        ]

        return ScenarioEvaluation(
            scenario: .mediaSuite,
            readiness: readinessFromSteps(steps),
            summary: L("Apple TV+、外区图书、播客与 Apple Music 只看「媒体与购买项目」外区 ID + 代理，无需改系统底层或关 SIP。", ja: "Apple TV+、海外ブック、Podcast、Apple Music は「メディアと購入」の海外 ID とプロキシのみで完結し、SIP 無効化やシステム変更は不要です。", en: "Apple TV+, overseas Books, Podcasts, and Apple Music only need an overseas Media & Purchases account and proxy — no SIP or system changes."),
            checks: checks1 + checks2,
            steps: steps,
            pitfalls: [
                L("【90 天设备关联限制】同一台 Mac 切换不同 Apple ID 的 Apple Music 订阅或已购项目下载后，可能触发 Apple 90 天关联冷却期，勿频繁在多个账号间反复切听 Apple Music。", ja: "【90 日間のデバイス関連付け制限】同じ Mac で別 Apple Account の Apple Music や購入済み項目を切り替えると 90 日間変更できなくなる場合があります。頻繁な切り替えはお控えください。", en: "[90-Day Device Association] Switching Apple Music or purchased downloads between different Apple Accounts on the same Mac can trigger a 90-day cooldown. Avoid frequent switching."),
                L("切换「媒体与购买项目」前，本地已下载的 Apple Music 离线曲库会被清空重新同步。", ja: "「メディアと購入」を切り替えると、ローカルにダウンロード済みの Apple Music 楽曲は一度クリアされ再同期されます。", en: "Switching Media & Purchases clears locally downloaded Apple Music tracks and resyncs your library."),
                L("macOS 上没有独立的 Apple Fitness+ 应用（Fitness+ 仅限 iPhone / iPad / Apple TV）。", ja: "macOS には独立した Apple Fitness+ アプリはありません（Fitness+ は iPhone / iPad / Apple TV のみ）。", en: "There is no standalone Apple Fitness+ app on macOS (available on iPhone, iPad, and Apple TV only)."),
            ]
        )
    }

    // 8. Developer Debugging & Safe Rollback
    private static func evaluateDevAndSafety(_ s: SystemEnvironmentSnapshot, probesLoading: Bool) -> ScenarioEvaluation {
        let checks: [ScenarioCheckItem] = [
            ScenarioCheckItem(
                title: L("MacGPS 状态", ja: "MacGPS 状態", en: "MacGPS Status"),
                value: s.macGPS.map { "\($0.displayLabel)（\($0.path)）" } ?? L("未检测到安装", ja: "未インストール", en: "Not Installed"),
                status: s.macGPS != nil ? .pass : .info,
                hint: nil
            ),
            ScenarioCheckItem(
                title: L("countryd 锁定状态（升级系统前必查）", ja: "countryd ロック状態（OS アップデート前必須確認）", en: "countryd Lock Status (Check Before OS Update)"),
                value: s.countrydLocked ? L("已锁定 (uchg) · 系统大版本更新前建议先恢复", ja: "ロック済み (uchg) ・大型 OS 更新前に復元推奨", en: "Locked (uchg) · Restore before major macOS updates") : L("未锁定（可放心系统升级）", ja: "未ロック（安心して OS 更新可能）", en: "Unlocked (Safe to update macOS)"),
                status: s.countrydLocked ? .warning : .pass,
                hint: s.countrydLocked ? L("准备升级 macOS 大版本前，先在 MacGPS 点一次「恢复定位」自动解锁并还原备份。", ja: "macOS をアップデートする前に、一度「位置・国コードを復元」を実行してロック解除＆バックアップ復元してください。", en: "Before installing a major macOS update, click Restore Location in MacGPS to unlock and restore backups.") : nil
            ),
            ScenarioCheckItem(
                title: L("RegionSpoof.kext 状态", ja: "RegionSpoof.kext 状態", en: "RegionSpoof.kext Status"),
                value: s.hasRegionSpoofKext ? L("已安装（卸载运行 sudo ./install.sh uninstall）", ja: "インストール済み（アンインストール可能）", en: "Installed (uninstall with sudo ./install.sh uninstall)") : L("未安装", ja: "未インストール", en: "Not Installed"),
                status: .info,
                hint: nil
            ),
        ]
        let steps: [ScenarioStep] = [
            ScenarioStep(
                id: "dev.step1",
                number: 1,
                title: L("开发调试与多地区验收（精准大陆多边形纠偏）", ja: "開発デバッグ・多地域検証（GCJ-02 精密補正対応）", en: "Dev Debugging & Multi-Region Testing (Accurate GCJ-02 Polygon Offset)"),
                doneSummary: s.macGPS?.displayLabel ?? L("已就绪", ja: "準備完了", en: "Ready"),
                blockerReason: s.macGPS == nil ? L("尚未安装 MacGPS，点击下方按钮下载", ja: "MacGPS が未インストールです。下のボタンからダウンロードできます", en: "MacGPS is not installed; click below to download") : nil,
                instructions: [
                    L("MacGPS 内置中国大陆 / 港澳台精准多边形边界，深圳/珠海自动 GCJ-02 纠偏，港澳台与海外零误偏", ja: "MacGPS は中国本土／香港・マカオ・台湾の精密境界ポリゴンを内蔵し、GCJ-02 座標補正を自動処理します", en: "MacGPS includes accurate Mainland China / HK / MO / TW boundary polygons with automatic GCJ-02 offset in Mainland China and zero offset outside"),
                    L("支持解析高德 / Apple / Google 分享链接，并可收藏常用坐标随时切换", ja: "高徳／Apple／Google マップの共有リンク解析やお気に入り座標の即時切替に対応しています", en: "Supports parsing AutoNavi, Apple Maps, and Google Maps share links plus favorite coordinate presets")
                ],
                statusChecks: [checks[0]],
                completed: s.macGPS != nil,
                primaryAction: .openMacGPS(preset: nil, label: s.macGPS != nil ? L("打开 MacGPS", ja: "MacGPS を開く", en: "Open MacGPS") : L("下载 MacGPS", ja: "MacGPS をダウンロード", en: "Download MacGPS")),
                secondaryActions: [],
                relatedProxySection: false
            ),
            ScenarioStep(
                id: "dev.step2",
                number: 2,
                title: L("系统升级前一键安全回退", ja: "macOS アップデート前のワンクリック安全復元", en: "One-Click Safe Restore Before macOS Updates"),
                doneSummary: L("countryd 未锁定，可安心升级", ja: "countryd 未ロック・安心して更新可能", en: "countryd is unlocked — safe to update"),
                blockerReason: s.countrydLocked ? L("当前 countryd 已锁定（uchg），升级 macOS 大版本前请先恢复", ja: "現在 countryd がロック済み（uchg）です。macOS 更新前に復元してください", en: "countryd is locked (uchg); restore before major macOS updates") : nil,
                instructions: [
                    L("在 MacGPS 点「恢复定位」→ 自动还原 locationd、解锁 countryd、恢复 AppleLocale 并清缓存 → 重启 Mac", ja: "ワンクリック復元を実行すると locationd・countryd ロック・AppleLocale・マップキャッシュを自動復元します → 再起動", en: "Click Restore Location in MacGPS to restore locationd, unlock countryd, reset AppleLocale, and clear Maps cache, then restart"),
                    L("若装过 enableMacosAI，卸载执行 sudo ./install.sh uninstall 后在恢复模式重新开启 SIP", ja: "enableMacosAI を導入済みの場合はアプリ内からアンインストールし、必要ならリカバリモードで SIP を有効に戻します", en: "If enableMacosAI was installed, run sudo ./install.sh uninstall and re-enable SIP in Recovery Mode if desired")
                ],
                statusChecks: [checks[1], checks[2]],
                completed: !s.countrydLocked,
                primaryAction: .openMacGPS(preset: nil, label: L("打开 MacGPS 恢复定位", ja: "MacGPS で位置を復元", en: "Restore Location in MacGPS")),
                secondaryActions: [
                    .copyCommand(
                        label: L("复制只读体检命令", ja: "読み取り専用診断コマンドをコピー", en: "Copy Read-Only Check Command"),
                        command: "ioreg -ard1 -c IOPlatformExpertDevice | plutil -p - | grep region-info; csrutil status; ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist; curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc; echo",
                        toast: L("已复制终端只读体检命令", ja: "診断コマンドをコピーしました", en: "Copied read-only terminal check command")
                    ),
                    .copyAIPrompt(label: L("复制全栈 AI 排障提示词", ja: "AI 診断プロンプトをコピー", en: "Copy Full AI Troubleshooting Prompt"), scenario: .devAndSafety),
                ],
                relatedProxySection: false
            ),
        ]
        return ScenarioEvaluation(
            scenario: .devAndSafety,
            readiness: .infoOnly,
            summary: L("汇总 MacGPS 调试、系统大版本升级前一键回退及只读排查命令。", ja: "MacGPS 連携デバッグ、macOS 更新前のワンクリック安全復元、読み取り専用診断コマンドをまとめています。", en: "MacGPS debugging tools, one-click safe restore before macOS updates, and read-only diagnostic commands."),
            checks: checks,
            steps: steps,
            pitfalls: [
                L("严禁手动删除 /var/db/mac-location-preferences-probe/——那是 MacGPS 还原原始配置的唯一备份。", ja: "/var/db/mac-location-preferences-probe/ は手動削除しないでください。元の設定へ戻すための唯一のバックアップです。", en: "Never manually delete /var/db/mac-location-preferences-probe/ — it holds the only original backup used to restore system settings."),
                L("验证模拟定位以本机苹果「地图」蓝点为准；iPhone 查找显示「在你身边 (With You)」是蓝牙近场感应，并非失效。", ja: "位置変更の確認は Mac の Apple「マップ」の青い点で行ってください。iPhone「探す」の「手元にあります」表示は Bluetooth 近接検知によるもので正常です。", en: "Verify simulated location using the blue dot in Mac Apple Maps; \"With You\" in iPhone Find My is normal Bluetooth proximity detection."),
            ]
        )
    }
}

// MARK: - Sanitized Report & AI Agent Troubleshooting Prompt

enum CompanionPromptGenerator {
    static func diagnosticReport(snapshot s: SystemEnvironmentSnapshot, appVersion: String) -> String {
        let p = s.probes
        let comb = s.countrydCombined.isEmpty ? "none" : s.countrydCombined.joined(separator: ",")
        let wifi = s.countrydWiFi.isEmpty ? "none" : s.countrydWiFi.joined(separator: ",")
        let geoip = s.countrydGeoIP.isEmpty ? "none" : s.countrydGeoIP.joined(separator: ",")
        let directNote = p.pepGccDirect.map { " | Direct=\($0)" } ?? ""
        let mitmText = p.appleMITMDetected ? "detected(\(p.appleTLSIssuer ?? "custom"))" : "clean(customCAs=\(p.customTrustedCACount))"
        let eligLine = CompanionParsers.classifyEligibilitySummary(s.eligibility)
        let linwoodVal = s.eligibility.effectiveLinwoodAvailability.map(String.init) ?? "unknown"
        let setter = s.eligibility.countryLocationSetter ?? "unknown"
        let storeCC = s.eligibility.effectiveAppStoreRegion ?? "unknown"
        let iCloudCC = s.eligibility.effectiveICloudRegion ?? "unknown"
        let cleanReport = ProxyCleanlinessEvaluator.evaluate(
            probes: p,
            countrydWiFi: s.countrydWiFi,
            detectedProxyAppName: s.detectedProxyAppName
        )
        let redactExit = ProxyCleanlinessEvaluator.shouldRedactLocalExitDetails(
            probes: p,
            countrydWiFi: s.countrydWiFi,
            detectedProxyAppName: s.detectedProxyAppName
        )
        let cleanSummary: String = {
            if let sc = cleanReport.purityScore {
                let fraudPart = p.cleanliness.fraudScore.map { " | FraudScore=\($0)" } ?? ""
                let asnPart = (!redactExit ? p.cleanliness.asn.map { " | ASN=AS\($0)" } : nil) ?? ""
                let srcPart = p.cleanliness.sourceName.map { " | Source=\($0)" } ?? ""
                return "\(sc)/100 (\(cleanReport.grade.label))\(fraudPart) | Type=\(p.cleanliness.ipTypeLabel) | Origin=\(p.cleanliness.ipOriginLabel) | Exit=\(p.cleanliness.countryCode ?? "?")(Apple=\(p.pepGcc ?? "?"), CF=\(p.cleanliness.cloudflareLoc ?? "?"))\(asnPart)\(srcPart)"
            }
            return cleanReport.grade.label
        }()
        let cdnSummary = "\(p.appleCDN.status.reportCode) | ActiveUAFDownloads=\(s.appleCDNSpeedup.activeUAFDownloadCount) | TempSpeedup=\(s.appleCDNSpeedup.hostsSpeedupActive)"
        let betaTag = s.isBetaOS ? " | Beta=yes" : ""
        let bembidionVal = s.eligibility.bembidion.map { String($0.answer) } ?? "none"
        let gmsRegionVal = s.eligibility.gmsOptedInRegion ?? "none"
        let qwenBridgeSummary = s.qwenBridge.installed
            ? "installed=yes | running=\(s.qwenBridge.running) | hosts=\(s.qwenBridge.hostsActive) | cert=\(s.qwenBridge.certTrusted) | provider=\(s.qwenBridge.provider) | model=\(s.qwenBridge.model) | SystemQwen=\(s.systemQwenExtension.rawValue)\(s.qwenBridgeHelperOutdated ? " | HelperOutdated=true" : "")"
            : "not_installed | SystemQwen=\(s.systemQwenExtension.rawValue)"
        let header = L(
            "Mac解锁助手（MacOverseas \(appVersion)）脱敏体检报告（不含个人坐标、IP、密码或订阅链接）",
            ja: "MacOverseas（Mac解锁助手 \(appVersion)）匿名化診断レポート（座標・実IP・パスワード・購読URLは含まれません）",
            en: "MacOverseas (\(appVersion)) Sanitized Diagnostic Report (no coordinates, full IP, passwords, or subscription URLs)"
        )
        return """
        \(header)
        - Hardware: \(s.hardwareModel) | \(s.architecture) | \(s.regionClass.displayLabel)
        - macOS: \(s.osVersionString)\(betaTag)
        - SIP: \(s.sip.rawSummary) | kextSigningDisabled=\(s.sip.kextSigningDisabled) | RegionSpoof.kext=\(s.hasRegionSpoofKext) | AMFI_Bypass=\(s.amfiBypassDetected)
        - MacGPS: \(s.macGPS?.displayLabel ?? "not_detected") | DeepLink=\(s.macGPS?.supportsDeepLink == true ? "yes" : "no")
        - Language & Locale: PrimaryLanguage=\(s.primaryLanguage) | AppleLocale=\(s.localeIdentifier) (region=\(s.systemRegionCode))
        - Account Regions (eligibility_inputs): AppStore=\(storeCC) | iCloud=\(iCloudCC) | LocationSetter=\(setter) | linwoodAvailability=\(linwoodVal)
        - Eligibility: \(eligLine) | AITrack=\(s.aiRegionTrackReportCode) (BEMBIDION=\(bembidionVal), GMSRegion=\(gmsRegionVal))
        - QwenBridge (Zero-SIP): \(qwenBridgeSummary)
        - EligibilityLocks: \(s.eligibilityLockedFiles.isEmpty ? "none" : s.eligibilityLockedFiles.map(\.shortDisplay).joined(separator: ", "))
        - Proxy: \(p.proxyMode.label) | Client=\(s.detectedProxyAppName ?? "unknown") | Fake-IP=\(p.fakeIPDetected ? "yes" : "no") | IPv6Leak=\(p.ipv6BypassRisk) | MITM=\(mitmText)
        - Proxy Cleanliness: \(cleanSummary)
        - Apple Model CDN (updates.cdn-apple.com): \(cdnSummary)
        - Apple pep/gcc: \(p.pepGcc ?? "unavailable")\(directNote)
        - Probes: IntlMaps=\(p.mapsTile.reportCode) | Siri=\(p.siri.reportCode) | PCC=\(p.pccRelay.reportCode) | ChatGPT=\(p.chatgpt.reportCode) | PrivateRelay=\(p.privateRelay.reportCode)
        - countryd: present=\(s.countrydPresent), locked=\(s.countrydLocked), combined=\(comb), wifi=\(wifi), geoIP=\(geoip)
        - GeoServices: tileGroup=\(s.tileGroupStatus.label), DirectStore=\(s.geoServicesCountryCode ?? "cleared")
        """
    }

    static func proxyCleanlinessReport(snapshot s: SystemEnvironmentSnapshot, appVersion: String) -> String {
        let p = s.probes
        let c = p.cleanliness
        let eval = ProxyCleanlinessEvaluator.evaluate(
            probes: p,
            countrydWiFi: s.countrydWiFi,
            detectedProxyAppName: s.detectedProxyAppName
        )
        let metricLines = eval.metrics.map { "- \($0.title)：\($0.value)" }.joined(separator: "\n")
        let cdnLine = L(
            "- Apple 模型下载 CDN（updates.cdn-apple.com）：\(p.appleCDN.status.shortText)\(s.appleCDNSpeedup.hostsSpeedupActive ? "（本机临时提速生效中）" : "")",
            ja: "- Apple モデル配信 CDN（updates.cdn-apple.com）：\(p.appleCDN.status.shortText)\(s.appleCDNSpeedup.hostsSpeedupActive ? "（一時 hosts 高速化が有効）" : "")",
            en: "- Apple Model CDN (updates.cdn-apple.com): \(p.appleCDN.status.shortText)\(s.appleCDNSpeedup.hostsSpeedupActive ? " (temporary local hosts speedup active)" : "")"
        )
        let issueLines = eval.issues.isEmpty
            ? L("- 未发现明显风控或泄漏问题", ja: "- 目立ったリスクやリークは検出されませんでした", en: "- No obvious risk or leak issues detected")
            : eval.issues.map { "- \($0)" }.joined(separator: "\n")
        return L(
            """
            Mac解锁助手（MacOverseas \(appVersion)）网络纯净度脱敏体检报告（不含完整 IP、坐标或订阅链接）
            - 综合结论：\(eval.headline)
            - 出口概览：\(eval.subtitle)（数据来源：\(c.sourceName ?? "基础探针")）
            \(metricLines)
            \(cdnLine)

            检测到的关注项：
            \(issueLines)

            建议：
            \(eval.advice)
            """,
            ja: """
            MacOverseas（Mac解锁助手 \(appVersion)）ネットワーク清浄度 匿名化診断レポート（実IP・座標・購読URLは含まれません）
            - 総合評価：\(eval.headline)
            - 出口概要：\(eval.subtitle)（データ元：\(c.sourceName ?? "基本プローブ")）
            \(metricLines)
            \(cdnLine)

            検出された注意点：
            \(issueLines)

            アドバイス：
            \(eval.advice)
            """,
            en: """
            MacOverseas (\(appVersion)) Sanitized Network Purity Report (no full IP, coordinates, or subscription URLs)
            - Summary: \(eval.headline)
            - Exit Overview: \(eval.subtitle) (Source: \(c.sourceName ?? "Basic probe"))
            \(metricLines)
            \(cdnLine)

            Detected Items:
            \(issueLines)

            Recommendation:
            \(eval.advice)
            """
        )
    }

    static func aiCleanlinessOptimizePrompt(snapshot s: SystemEnvironmentSnapshot, appVersion: String) -> String {
        let cleanText = proxyCleanlinessReport(snapshot: s, appVersion: appVersion)
        let clientHint = s.detectedProxyAppName ?? L(
            "请帮我识别本机代理软件（Clash Verge / FlClash / Surge / Shadowrocket / 软路由）",
            ja: "この Mac で動作しているプロキシアプリ（Clash Verge / FlClash / Surge / Shadowrocket / ルーター）を確認してください",
            en: "Please identify my active proxy client (Clash Verge / FlClash / Surge / Shadowrocket / router)"
        )
        let cdnSlowExtra = s.probes.appleCDN.status.isSlowProxied
            ? L(
                "\n4. **Apple 模型下载 CDN 防卡 13%（高优）**：本机实测 `updates.cdn-apple.com` 当前为「\(s.probes.appleCDN.status.shortText)」，请务必在代理规则最顶部置顶 `DOMAIN-SUFFIX,cdn-apple.com,DIRECT`，并在 Mihomo `dns.fake-ip-filter` 追加 `+.cdn-apple.com`（只让静态下载 CDN 直连国内满速，Apple 智能资格、Siri、PCC 与 ChatGPT 仍保持走海外代理）。",
                ja: "\n4. **Apple モデル配信 CDN の 13% 停止対策（優先）**：実測で `updates.cdn-apple.com` が「\(s.probes.appleCDN.status.shortText)」となっています。プロキシルール最上部に `DOMAIN-SUFFIX,cdn-apple.com,DIRECT` を配置し、Mihomo の `dns.fake-ip-filter` に `+.cdn-apple.com` を追加してください（静的モデル配信のみ直結にし、Apple Intelligence 資格・Siri・PCC・ChatGPT は海外プロキシのまま維持）。",
                en: "\n4. **Apple Model CDN 13% Stall Fix (High Priority)**: `updates.cdn-apple.com` currently tests as \"\(s.probes.appleCDN.status.shortText)\". Place `DOMAIN-SUFFIX,cdn-apple.com,DIRECT` at the very top of your proxy rules and add `+.cdn-apple.com` to Mihomo `dns.fake-ip-filter` (keep static CDN downloads DIRECT at full speed while keeping Apple Intelligence eligibility, Siri, PCC, and ChatGPT on the overseas proxy)."
            )
            : ""
        return L(
            """
            我刚用「Mac解锁助手」测了当前网络出口的纯净度，想请你帮我排查并优化代理规则或线路选择，让 Apple 智能 / ChatGPT / Apple News / 外区服务更稳、更纯净（少弹人机验证、防送中、防 IPv6 泄漏）。

            ## 1. 当前网络纯净度脱敏体检（不含完整 IP 与订阅链接）
            \(cleanText)

            ## 2. 本机代理环境
            - 识别到的客户端：\(clientHint)
            - 代理模式：\(s.probes.proxyMode.label) | Fake-IP=\(s.probes.fakeIPDetected ? "yes" : "no") | IPv6Leak=\(s.probes.ipv6BypassRisk) | Apple MITM=\(s.probes.appleMITMDetected)
            - Apple 模型下载 CDN：\(s.probes.appleCDN.status.shortText)

            ## 3. 请帮我做这几件事
            1. 先用只读方式核查我当前代理配置与策略组（改任何配置前必须先备份并征得我同意）；
            2. 针对上面的问题（例如：出口送中/漂移、OpenAI 不支持香港出口、仅开系统代理未开 TUN、IPv6 泄漏、旧版 wloc Apple MITM 残留等）给出最直接的修复或帮我改好分流规则；
            3. 如果只是节点本身机房风控分高（fraudScore 高 / 广播 IP / 套 WARP），请用大白话告诉我换哪类节点（美/日/新低风险原生或家宽节点）以及如何单独把 AI 策略组分流到最干净的节点。\(cdnSlowExtra)
            """,
            ja: """
            「MacOverseas」で現在のネットワーク出口の清浄度を診断しました。Apple Intelligence / ChatGPT / Apple News などの海外向け Apple サービスをより安定・快適に使うため、プロキシルールとノード選定の最適化を手伝ってください（認証画面の削減、CN ルート回避、IPv6 リーク防止）。

            ## 1. 現在のネットワーク清浄度 匿名化診断（実IP・購読URLなし）
            \(cleanText)

            ## 2. この Mac のプロキシ環境
            - 検出されたクライアント：\(clientHint)
            - プロキシモード：\(s.probes.proxyMode.label) | Fake-IP=\(s.probes.fakeIPDetected ? "yes" : "no") | IPv6Leak=\(s.probes.ipv6BypassRisk) | Apple MITM=\(s.probes.appleMITMDetected)
            - Apple モデル配信 CDN：\(s.probes.appleCDN.status.shortText)

            ## 3. お願いしたいこと
            1. まず読み取り専用で現在のプロキシ設定とグループ名を確認してください（設定変更前は必ずバックアップを取り、私の確認を得てください）；
            2. 上記の課題（CN への流出・出口不一致・OpenAI 非対応の香港出口・TUN オフ・IPv6 リーク・旧 wloc の Apple MITM 残留など）に対して、最も直接的な修正手順またはルール編集を行ってください；
            3. ノード自体のリスクスコアが高い場合（高 fraudScore・ブロードキャスト IP・WARP 併用など）は、どの種類のノード（米国・日本・シンガポールの低リスクネイティブ／住宅回線）へ切り替えるべきか分かりやすく教えてください。\(cdnSlowExtra)
            """,
            en: """
            I just ran a network purity check in MacOverseas and need help diagnosing and optimizing my proxy rules or node selection so Apple Intelligence, ChatGPT, Apple News, and overseas Apple services run reliably (fewer CAPTCHAs, no CN fallback, no IPv6 leaks).

            ## 1. Current Sanitized Network Purity Report (no full IP or subscription URLs)
            \(cleanText)

            ## 2. Local Proxy Environment
            - Detected Client: \(clientHint)
            - Proxy Mode: \(s.probes.proxyMode.label) | Fake-IP=\(s.probes.fakeIPDetected ? "yes" : "no") | IPv6Leak=\(s.probes.ipv6BypassRisk) | Apple MITM=\(s.probes.appleMITMDetected)
            - Apple Model CDN: \(s.probes.appleCDN.status.shortText)

            ## 3. How to Help
            1. Inspect my current proxy configuration and group names read-only first (always back up and ask my permission before changing any file);
            2. Address the detected issues above (e.g., CN exit/drift, Hong Kong exit unsupported by OpenAI, system proxy without TUN, IPv6 leak, or leftover wloc Apple MITM) with direct fixes or rule updates;
            3. If the node itself has a high risk score (high fraudScore, broadcast IP, or WARP), explain in plain language what kind of node to switch to (low-risk native/residential US, Japan, or Singapore node) and how to route the AI group to the cleanest node.\(cdnSlowExtra)
            """
        )
    }

    static func aiTroubleshootingPrompt(
        snapshot s: SystemEnvironmentSnapshot,
        focusScenario: ScenarioID,
        appVersion: String
    ) -> String {
        let report = diagnosticReport(snapshot: s, appVersion: appVersion)
        let eval = ScenarioEvaluator.evaluate(focusScenario, snapshot: s, probesLoading: false)
        let pendingSteps = eval.steps
            .filter { $0.completed != true }
            .map { step in
                let reason = step.blockerReason ?? L("待确认", ja: "要確認", en: "Needs Confirmation")
                return L("- 第 \(step.number) 步（\(step.title)）：\(reason)", ja: "- ステップ \(step.number)（\(step.title)）：\(reason)", en: "- Step \(step.number) (\(step.title)): \(reason)")
            }
        let issuesText = pendingSteps.isEmpty
            ? L("- 当前自动体检未发现明显红灯，可能卡在代理分流细节、账号地区或服务端状态。", ja: "- 自動診断では明確なエラーは見つかりませんでした。プロキシの細かな振り分け、アカウント地域、またはサーバー側状態の可能性があります。", en: "- No automated blockers found; the issue may be in proxy routing details, account region, or server-side rollout.")
            : pendingSteps.joined(separator: "\n")

        return L(
            """
            我正在这台 Mac 上使用「Mac解锁助手（MacOverseas \(appVersion)）」配合 MacGPS 解锁海外设备功能，当前想解决的场景是：**\(focusScenario.title)**（\(focusScenario.subtitle)）。请你作为运行在我这台 Mac 上的 AI 排障专家，先通过只读命令核查真实环境，再帮我定位根因并给出/执行安全修复方案。

            ## 1. 当前未完成步骤
            \(issuesText)

            ## 2. 本机实时脱敏体检报告（不含精确经纬度、IP、密码或订阅链接）
            \(report)

            ## 3. 请按以下安全步骤排查
            1. **先执行只读检查**（先核查再动配置）：
               - `curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`
               - `scutil --proxy && scutil <<< "show State:/Network/Global/IPv4"`
               - `ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist`
               - `nvram boot-args 2>/dev/null || true`
               - 检查本机运行的代理客户端（Clash Verge / Mihomo / Surge / Shadowrocket / Stash 等）真实规则：
                 - 是否开启 TUN/增强模式与节点 UDP 转发（**Surge 用户只开增强模式，关闭「设为系统代理」**）；
                 - 是否彻底关闭了旧版 `wloc` 教程残留的对 Apple 域名的 HTTPS MITM 解密；
                 - 是否将 `*.ls.apple.com`、`guzzoni.apple.com`、`smoot.apple.com`、`apple-relay.*`、`cp4.cloudflare.com`、`mask.icloud.com`、`openai.com`、`chatgpt.com`、`oaiusercontent.com` 及 `assistantd`/`Siri`/`SiriPreferenceExtension`/`BlackPowderInferenceExtension`/`generativeexperiencesd` 进程放在所有 Apple 直连与 `GEOIP,CN` 之前；
                 - 若在 Mihomo 使用 `fake-ip-filter`，请用 `+.` 前缀（如 `'+.apple-relay.cloudflare.com'`），勿用无效的 `'*.apple-relay.*'`。
               - 若涉及 `eligibilityd`：`GREYMATTER`（Apple 智能核心）与 `AMERICIUM`（新版 LLM Siri）分开判定，注意区分 `HAS_LINWOOD=2`（Apple 服务端灰度门）与本地配置问题。
            2. **安全红线**：
               - 严禁删除 `/var/db/mac-location-preferences-probe/` 下的 MacGPS 原始备份；
               - 修改任何代理配置或执行 `sudo` 前必须先备份并征得我确认；
               - 遇 `32001 / RATE_LIMITED` 切勿连点重试，请停止操作等待冷却。
            3. **请输出**：
               - 用大白话告诉我最可能的 1～2 个根因与具体修复步骤（或经我同意后直接帮我改好代理规则）；
               - 附一段**已脱敏的「发回给工具开发者的环境汇总」**（不含订阅链接、节点域名、密码、坐标或真实 IP）。
            """,
            ja: """
            この Mac で「MacOverseas（Mac解锁助手 \(appVersion)）」を使って海外向け Apple 機能を有効化しています。現在解決したいシナリオは **\(focusScenario.title)**（\(focusScenario.subtitle)）です。この Mac 上の AI トラブルシューターとして、まず読み取り専用コマンドで実環境を確認し、原因を特定して安全な修復手順を提案・実行してください。

            ## 1. 未完了ステップ
            \(issuesText)

            ## 2. この Mac の匿名化診断レポート（座標・実IP・パスワード・購読URLなし）
            \(report)

            ## 3. 安全な調査手順
            1. **まず読み取り専用チェックを実行**（変更前に必ず確認）：
               - `curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`
               - `scutil --proxy && scutil <<< "show State:/Network/Global/IPv4"`
               - `ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist`
               - `nvram boot-args 2>/dev/null || true`
               - 動作中のプロキシ（Clash Verge / Mihomo / Surge / Shadowrocket / Stash 等）の実ルールを確認：
                 - TUN／拡張モードとノード UDP 転送が有効か（**Surge は拡張モードのみ有効にし、システムプロキシはオフ**）；
                 - 旧 `wloc` 手順の Apple ドメイン HTTPS MITM 復号が完全にオフになっているか；
                 - `*.ls.apple.com`、`guzzoni.apple.com`、`smoot.apple.com`、`apple-relay.*`、`cp4.cloudflare.com`、`mask.icloud.com`、`openai.com`、`chatgpt.com`、`oaiusercontent.com` および `assistantd`/`Siri`/`SiriPreferenceExtension`/`BlackPowderInferenceExtension`/`generativeexperiencesd` が Apple 直結や `GEOIP,CN` より先頭にあるか；
                 - Mihomo の `fake-ip-filter` は `+.` プレフィックスを使用（例：`'+.apple-relay.cloudflare.com'`）。無効な `'*.apple-relay.*'` は使わないこと。
               - `eligibilityd` 関連は `GREYMATTER`（Apple Intelligence コア）と `AMERICIUM`（新版 LLM Siri）を分けて判定し、`HAS_LINWOOD=2`（Apple サーバー段階開放待ち）とローカル設定を区別してください。
            2. **安全ルール**：
               - `/var/db/mac-location-preferences-probe/` のオリジナルバックアップは絶対に削除しないこと；
               - プロキシ設定変更や `sudo` 実行前は必ずバックアップを取り、私の承認を得ること；
               - `32001 / RATE_LIMITED` が出たら連打せず待機すること。
            3. **出力してほしい内容**：
               - 最も可能性の高い原因 1〜2 個と具体的な修復手順を分かりやすく日本語で説明してください（同意後にルール修正も可）；
               - 開発者へ報告しやすい**匿名化サマリー**（購読URL・ノード名・パスワード・座標・実IPなし）も添えてください。
            """,
            en: """
            I am using MacOverseas (\(appVersion)) with MacGPS on this Mac to unlock overseas Apple features. The scenario I want to resolve is: **\(focusScenario.title)** (\(focusScenario.subtitle)). Acting as an AI troubleshooter on this Mac, please run read-only checks first, identify the root cause, and propose/apply safe fixes.

            ## 1. Pending Steps
            \(issuesText)

            ## 2. Live Sanitized Diagnostic Report (no exact coordinates, full IP, passwords, or subscription URLs)
            \(report)

            ## 3. Safe Troubleshooting Steps
            1. **Run read-only checks first** (verify before changing anything):
               - `curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`
               - `scutil --proxy && scutil <<< "show State:/Network/Global/IPv4"`
               - `ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist`
               - `nvram boot-args 2>/dev/null || true`
               - Inspect the active proxy client (Clash Verge / Mihomo / Surge / Shadowrocket / Stash, etc.):
                 - Confirm TUN / Enhanced Mode and UDP forwarding are enabled (**in Surge, enable Enhanced Mode only and disable Set as System Proxy**);
                 - Confirm any legacy `wloc` Apple HTTPS MITM decryption is completely disabled;
                 - Confirm `*.ls.apple.com`, `guzzoni.apple.com`, `smoot.apple.com`, `apple-relay.*`, `cp4.cloudflare.com`, `mask.icloud.com`, `openai.com`, `chatgpt.com`, `oaiusercontent.com`, and `assistantd`/`Siri`/`SiriPreferenceExtension`/`BlackPowderInferenceExtension`/`generativeexperiencesd` appear before all Apple DIRECT and `GEOIP,CN` rules;
                 - For Mihomo `fake-ip-filter`, use `+.` prefixes (e.g., `'+.apple-relay.cloudflare.com'`), never invalid `'*.apple-relay.*'`.
               - For `eligibilityd`: distinguish `GREYMATTER` (Apple Intelligence core) from `AMERICIUM` (new LLM Siri), and separate `HAS_LINWOOD=2` (Apple server rollout gate) from local config issues.
            2. **Safety Guardrails**:
               - Never delete the original MacGPS backup under `/var/db/mac-location-preferences-probe/`;
               - Always back up and get my confirmation before editing proxy configs or running `sudo`;
               - If `32001 / RATE_LIMITED` occurs, stop retrying and wait for cooldown.
            3. **Output**:
               - Explain the 1–2 most likely root causes and concrete fixes in plain English (or update proxy rules after my approval);
               - Include a **sanitized summary** safe to share with developers (no subscription URLs, node hostnames, passwords, coordinates, or real IP).
            """
        )
    }

    /// Beginner-friendly prompt specifically for asking a local AI Agent to auto-configure Clash / FlClash / Surge rules
    /// so normal users never have to understand YAML, prepend-rules, or proxy group names!
    static func aiProxyAutoConfigPrompt(
        snapshot s: SystemEnvironmentSnapshot,
        focusScenario: ScenarioID,
        appVersion: String
    ) -> String {
        let active: Set<ScenarioID> = focusScenario == .appleIntelligence
            ? [.appleIntelligence, .intlMaps]
            : (focusScenario == .chatgptExtension ? [.chatgptExtension, .appleIntelligence] : [focusScenario])
        let matched = SharedRuleCatalog.sections.filter { !$0.scenarios.isDisjoint(with: active) }
        let groupPlaceholder = L("<我的海外分组>", ja: "<海外プロキシグループ名>", en: "<MY_OVERSEAS_GROUP>")
        let directDomains = matched.flatMap { sec in
            sec.rules.filter { $0.policy == "DIRECT" }.map { "  - \($0.type),\($0.value),DIRECT" }
        }
        let proxyDomains = matched.flatMap { sec in
            sec.rules.filter { $0.policy == nil }.map { "  - \($0.type),\($0.value),\(groupPlaceholder)" }
        }
        let domainList = (directDomains + proxyDomains).joined(separator: "\n")
        let directNote = directDomains.isEmpty
            ? ""
            : L(
                "\n   - 注意：`DOMAIN-SUFFIX,cdn-apple.com,DIRECT` 必须保持 `DIRECT` 直连国内满速下载大模型（防 Apple 智能卡 13%），并在 Clash/Mihomo `dns.fake-ip-filter` 追加 `'+.cdn-apple.com'`；千万不要把 `cdn-apple.com` 走海外代理！",
                ja: "\n   - 注意：`DOMAIN-SUFFIX,cdn-apple.com,DIRECT` はモデルダウンロードの 13% 停止を防ぐため必ず `DIRECT` のまま維持し、Clash/Mihomo の `dns.fake-ip-filter` に `'+.cdn-apple.com'` を追加してください。`cdn-apple.com` を海外プロキシへ流さないでください。",
                en: "\n   - Important: keep `DOMAIN-SUFFIX,cdn-apple.com,DIRECT` as `DIRECT` for full-speed model downloads (prevents Apple Intelligence 13% stall) and add `'+.cdn-apple.com'` to Clash/Mihomo `dns.fake-ip-filter`. Do NOT proxy `cdn-apple.com`!"
            )
        let needsProcs = active.contains(.appleIntelligence) || active.contains(.chatgptExtension)
        let procBlock = needsProcs
            ? L("\n- 还需要走海外代理的系统进程：\n", ja: "\n- 海外プロキシへ通す必要があるシステムプロセス：\n", en: "\n- System processes that must route through the overseas proxy:\n") + SharedRuleCatalog.aiProcesses.map { "  - PROCESS-NAME,\($0),\(groupPlaceholder)" }.joined(separator: "\n")
            : ""
        let clientHint = s.detectedProxyAppName ?? L(
            "未自动识别（请帮我检查 Clash Verge / FlClash / Mihomo Party / Surge / Shadowrocket / Stash 等）",
            ja: "自動検出なし（Clash Verge / FlClash / Mihomo Party / Surge / Shadowrocket / Stash 等を確認してください）",
            en: "Not auto-detected (check Clash Verge / FlClash / Mihomo Party / Surge / Shadowrocket / Stash, etc.)"
        )

        return L(
            """
            我不懂怎么手动改代理软件的规则配置（看不懂 Clash 覆写 / YAML / 策略组这些术语），请你帮我直接在这台 Mac 上把「**\(focusScenario.title)**」所需的代理分流配好！

            ## 当前本机网络状态（由 Mac解锁助手 \(appVersion) 只读采集，已脱敏）
            - 识别到的代理客户端：\(clientHint)
            - 当前代理模式：\(s.probes.proxyMode.label)
            - Apple 出口（pep/gcc）：\(s.probes.pepGcc ?? "检测失败")
            - Apple 模型下载 CDN（updates.cdn-apple.com）：\(s.probes.appleCDN.status.shortText)
            - Apple MITM 检测：\(s.probes.appleMITMDetected ? "检出拦截（\(s.probes.appleTLSIssuer ?? "自定义证书")）" : "未检出")
            - 探针状态：地图=\(s.probes.mapsTile.shortText) | Siri=\(s.probes.siri.shortText) | PCC=\(s.probes.pccRelay.shortText) | ChatGPT=\(s.probes.chatgpt.shortText)

            ## 请你按下面 4 步帮我安全搞定（不用让我自己写代码）
            1. **先只读查找我电脑上正在运行的代理软件与真实配置文件**：
               - 找出我真实在用的**海外代理分组名称**（比如「节点选择」「美国节点」「PROXY」等，千万别硬写一个不存在的分组名导致报错）；
               - 检查是否已打开 **TUN / 增强模式**（如果是 Surge，提醒我只开增强模式、关闭「设为系统代理」）；
               - 检查有没有旧版 `wloc` 残留的对 Apple 域名的 HTTPS MITM 解密，有的话帮我关掉。
            2. **修改前必须先备份原配置文件**，并用一句话告诉我你打算改哪个文件、加什么规则，等我点头再写。
            3. **需要置顶到所有 Apple-CN / DIRECT / 17.0.0.0/8 / GEOIP,CN 之前的规则**（把 `<我的海外分组>` 换成第 1 步查到的真实分组名；标 `DIRECT` 的静态 CDN 规则保持 `DIRECT`）：
            \(domainList)\(procBlock)\(directNote)
               - 如果是 Clash / Mihomo 且开了 fake-ip 导致 Siri/PCC 超时或模型下载慢，可在 `dns.fake-ip-filter` 追加 `+.cdn-apple.com`、`+.apple-relay.cloudflare.com`、`+.apple-relay.fastly-edge.com`、`+.apple-relay.apple.com`、`+.mask.icloud.com`、`cp4.cloudflare.com`、`guzzoni.apple.com`（注意 Mihomo 用 `+.` 前缀，不要用 `*.apple-relay.*`）。
            4. **改完后帮我重新验证**：运行 `curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc` 等只读检查，告诉我结果，并教我下一步怎么回「Mac解锁助手」点重新检测。
            """,
            ja: """
            プロキシアプリの手動ルール編集（Clash 上書き設定 / YAML / グループ名など）がよく分からないため、この Mac で「**\(focusScenario.title)**」に必要なプロキシ振り分け設定を安全に整えてください！

            ## 現在のネットワーク状態（MacOverseas \(appVersion) 読み取り専用・匿名化済み）
            - 検出されたプロキシクライアント：\(clientHint)
            - 現在のプロキシモード：\(s.probes.proxyMode.label)
            - Apple 出口（pep/gcc）：\(s.probes.pepGcc ?? "診断失敗")
            - Apple モデル配信 CDN（updates.cdn-apple.com）：\(s.probes.appleCDN.status.shortText)
            - Apple MITM 検出：\(s.probes.appleMITMDetected ? "傍受を検出（\(s.probes.appleTLSIssuer ?? "カスタム証明書")）" : "なし")
            - プローブ状態：マップ=\(s.probes.mapsTile.shortText) | Siri=\(s.probes.siri.shortText) | PCC=\(s.probes.pccRelay.shortText) | ChatGPT=\(s.probes.chatgpt.shortText)

            ## 次の 4 ステップで安全に進めてください
            1. **まず読み取り専用で実行中のプロキシと実設定ファイルを探索**：
               - 実際に存在する**海外プロキシグループ名**を確認してください（存在しないグループ名を書くと読み込みエラーになります）；
               - **TUN / 拡張モード**がオンか確認してください（Surge の場合は拡張モードのみ有効、システムプロキシはオフ）；
               - 旧 `wloc` の Apple ドメイン HTTPS MITM 復号が残っていればオフにしてください。
            2. **変更前に必ず元ファイルをバックアップ**し、変更対象と内容を一言で説明して私の承認を得てから書き換えてください。
            3. **すべての Apple-CN / DIRECT / 17.0.0.0/8 / GEOIP,CN より先頭へ追加するルール**（`<海外プロキシグループ名>` は手順 1 の実グループ名へ置換、`DIRECT` 指定の CDN ルールは `DIRECT` を維持）：
            \(domainList)\(procBlock)\(directNote)
               - Clash / Mihomo で fake-ip を使用していて Siri/PCC がタイムアウトしたりモデル取得が遅い場合は、`dns.fake-ip-filter` に `+.cdn-apple.com`、`+.apple-relay.cloudflare.com`、`+.apple-relay.fastly-edge.com`、`+.apple-relay.apple.com`、`+.mask.icloud.com`、`cp4.cloudflare.com`、`guzzoni.apple.com` を追加してください（Mihomo は `+.` プレフィックスを使用し、`*.apple-relay.*` は使わないこと）。
            4. **変更後に検証**：`curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc` 等の読み取り専用チェックを実行し、結果を伝えて「MacOverseas」で再診断する手順を案内してください。
            """,
            en: """
            I am not familiar with manually editing proxy rule configs (Clash merge/YAML/proxy groups), so please configure the proxy routing needed for **\(focusScenario.title)** on this Mac!

            ## Current Network State (collected read-only & sanitized by MacOverseas \(appVersion))
            - Detected Proxy Client: \(clientHint)
            - Proxy Mode: \(s.probes.proxyMode.label)
            - Apple Exit (pep/gcc): \(s.probes.pepGcc ?? "Check failed")
            - Apple Model CDN (updates.cdn-apple.com): \(s.probes.appleCDN.status.shortText)
            - Apple MITM Check: \(s.probes.appleMITMDetected ? "Intercept detected (\(s.probes.appleTLSIssuer ?? "Custom CA"))" : "None")
            - Probes: Maps=\(s.probes.mapsTile.shortText) | Siri=\(s.probes.siri.shortText) | PCC=\(s.probes.pccRelay.shortText) | ChatGPT=\(s.probes.chatgpt.shortText)

            ## Please Complete Safely in 4 Steps
            1. **Find my active proxy client and real config file read-only**:
               - Identify my real **overseas proxy group name** (never hardcode a non-existent group name that breaks config loading);
               - Check that **TUN / Enhanced Mode** is enabled (for Surge, remind me to enable Enhanced Mode only and disable Set as System Proxy);
               - Check for and disable any legacy `wloc` Apple HTTPS MITM decryption.
            2. **Back up the original config file first**, explain in one sentence which file and rules you will edit, and wait for my confirmation before writing.
            3. **Prioritize these rules before all Apple-CN / DIRECT / 17.0.0.0/8 / GEOIP,CN rules** (replace `<MY_OVERSEAS_GROUP>` with the real group name from Step 1; keep static CDN rules marked `DIRECT` as `DIRECT`):
            \(domainList)\(procBlock)\(directNote)
               - If Clash / Mihomo with fake-ip causes Siri/PCC timeouts or slow model downloads, add `+.cdn-apple.com`, `+.apple-relay.cloudflare.com`, `+.apple-relay.fastly-edge.com`, `+.apple-relay.apple.com`, `+.mask.icloud.com`, `cp4.cloudflare.com`, and `guzzoni.apple.com` to `dns.fake-ip-filter` (use `+.` prefix, not `*.apple-relay.*`).
            4. **Verify after editing**: run read-only checks such as `curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`, share the result, and tell me when to switch back to MacOverseas and click Re-check.
            """
        )
    }

    /// One-click "Hand the ENTIRE remaining workflow to my computer's AI Agent" prompt!
    /// Explicitly lists completed steps (skip!) and remaining steps (with live causes), separates AI-executable
    /// vs human-only actions, and enforces strict backup & confirmation guardrails.
    static func aiDoItAllPrompt(
        snapshot s: SystemEnvironmentSnapshot,
        focusScenario: ScenarioID,
        manualDoneIDs: Set<String> = [],
        appVersion: String
    ) -> String {
        let eval = ScenarioEvaluator.evaluate(focusScenario, snapshot: s, probesLoading: false)
        let doneSteps = eval.steps.filter { $0.isEffectivelyDone(manualDoneIDs: manualDoneIDs) }
        let todoSteps = eval.steps.filter { !$0.isEffectivelyDone(manualDoneIDs: manualDoneIDs) }

        let doneBlock: String = doneSteps.isEmpty
            ? L("- 暂无已完成步骤", ja: "- 完了済みのステップはまだありません", en: "- No completed steps yet")
            : doneSteps.map {
                L(
                    "- 第 \($0.number) 步（\($0.title)）：已完成（\($0.doneSummary)），**请跳过不要重复折腾**",
                    ja: "- ステップ \($0.number)（\($0.title)）：完了済み（\($0.doneSummary)）のため **スキップしてください**",
                    en: "- Step \($0.number) (\($0.title)): Done (\($0.doneSummary)) — **skip and do not repeat**"
                )
            }.joined(separator: "\n")

        let todoBlock: String = todoSteps.isEmpty
            ? L("- 所有自动检测项均已通过！如果实际使用仍异常，请直接帮我排查代理分流、账号地区或服务端限流问题。", ja: "- 自動診断はすべてパスしています！実際の利用時に問題が出る場合は、プロキシ振り分け・アカウント地域・サーバー制限を調査してください。", en: "- All automated checks passed! If it still does not work, check proxy routing details, account region, or server rate limits.")
            : todoSteps.map { step in
                let reason = step.blockerReason ?? L("待确认完成", ja: "要確認", en: "Needs Confirmation")
                let how = step.instructions.joined(separator: "；")
                return L(
                    "- 第 \(step.number) 步 · \(step.title)\n  - 当前卡点：\(reason)\n  - 目标做法：\(how)",
                    ja: "- ステップ \(step.number) · \(step.title)\n  - 現在の課題：\(reason)\n  - 対応方針：\(how)",
                    en: "- Step \(step.number) · \(step.title)\n  - Blocker: \(reason)\n  - Action: \(how)"
                )
            }.joined(separator: "\n")

        let activeRuleScenarios: Set<ScenarioID> = focusScenario == .appleIntelligence
            ? [.appleIntelligence, .intlMaps]
            : (focusScenario == .chatgptExtension ? [.chatgptExtension, .appleIntelligence] : [focusScenario])
        let matchedSections = SharedRuleCatalog.sections.filter { !$0.scenarios.isDisjoint(with: activeRuleScenarios) }
        let neededProxyDomains = matchedSections.flatMap { sec in
            sec.rules.filter { $0.policy == nil }.map { "\($0.type),\($0.value)" }
        }
        let neededDirectDomains = matchedSections.flatMap { sec in
            sec.rules.filter { $0.policy == "DIRECT" }.map { "\($0.type),\($0.value),DIRECT" }
        }
        let directRuleClause = neededDirectDomains.isEmpty
            ? ""
            : L(
                "；同时将静态模型下载 CDN（\(neededDirectDomains.joined(separator: "、"))）置顶设为 **DIRECT 直连国内满速**（Mihomo `fake-ip-filter` 加 `+.cdn-apple.com`），不要把 `cdn-apple.com` 走代理以防 Apple 智能下载卡 13%",
                ja: "。同時に静的モデル配信 CDN（\(neededDirectDomains.joined(separator: "、"))）は最上部で **DIRECT** のまま維持し（Mihomo `fake-ip-filter` に `+.cdn-apple.com` 追加）、13% 停止を防ぐため `cdn-apple.com` をプロキシ経由にしないこと",
                en: "; also keep static model CDN rules (\(neededDirectDomains.joined(separator: ", "))) at the top as **DIRECT** (and add `+.cdn-apple.com` to Mihomo `fake-ip-filter`) so Apple Intelligence downloads do not stall at 13%"
            )
        let needsProcs = activeRuleScenarios.contains(.appleIntelligence) || activeRuleScenarios.contains(.chatgptExtension)
        let builtInHint: String = {
            var parts = [
                L(
                    "Mac解锁助手已内置定位/国家码引擎（与 MacGPS 备份互通，无需额外下载）及国行 enableMacosAI 解锁（Apache-2.0）",
                    ja: "MacOverseas は位置・国コード制御エンジン（MacGPS とバックアップ共通）と中国本土版向け enableMacosAI（Apache-2.0）を内蔵しています",
                    en: "MacOverseas includes a built-in location/countryd engine (shares backup with MacGPS, no extra download needed) and China CH/A enableMacosAI unlock (Apache-2.0)"
                )
            ]
            if let gps = s.macGPS {
                if gps.supportsDeepLink {
                    parts.append(L(
                        "本机亦装有 \(gps.displayLabel)（如需自由选点可 `open \"macgps://select?preset=apple-park&intent=prefill&source=mac-overseas\"` 预填坐标）",
                        ja: "この Mac には \(gps.displayLabel) も導入済みです（自由に地点選択したい場合は `open \"macgps://select?preset=apple-park&intent=prefill&source=mac-overseas\"` が利用可能）",
                        en: "\(gps.displayLabel) is also installed (for custom map selection, run `open \"macgps://select?preset=apple-park&intent=prefill&source=mac-overseas\"`)"
                    ))
                } else {
                    parts.append(L("本机亦装有 \(gps.displayLabel)", ja: "この Mac には \(gps.displayLabel) も導入済みです", en: "\(gps.displayLabel) is also installed"))
                }
            }
            return parts.joined(separator: "；")
        }()

        let report = diagnosticReport(snapshot: s, appVersion: appVersion)
        let offerBridgeConfirm = (focusScenario == .appleIntelligence || focusScenario == .chatgptExtension)
            && s.isAppleSilicon
            && s.isOnQwenTrackOS
            && s.isChinaAITrackBlockingChatGPT
            && !s.qwenBridge.installed
            && !s.hasRegionSpoofKext
        let sipNote = focusScenario.sipRequirementLabel
            + (offerBridgeConfirm
                ? L(
                    "；【27.3+ 国行动手前先问清楚】若只需给 Siri 换任意大模型，请直接引导用户在软件首页点「Siri 使用任何模型」启用免 SIP 千问桥接，不要带用户进恢复模式或改 SIP",
                    ja: "（27.3+ 中国本土版：Siri モデル切替だけが目的ならリカバリや SIP 変更は不要。ホームの「Siri で任意モデル」を案内してください）",
                    en: " (macOS 27.3+ China: confirm first—if the user only wants Any AI for Siri, direct them to the Zero-SIP \"Any AI for Siri\" bridge tile instead of Recovery Mode / SIP changes)"
                )
                : "")

        return L(
            """
            我想在这台 Mac 上把「**\(focusScenario.title)**」（\(focusScenario.subtitle)）整个流程一次搞定，但我不想自己研究各种术语和配置。请你作为运行在我这台 Mac 上的 AI 助手，**全程接管并一步步带我把剩下的步骤全部做完**！

            ## 1. 当前进度（由 Mac解锁助手 \(appVersion) 实时只读检测）
            - SIP 要求：**\(sipNote)**（不需要关 SIP 的场景千万别让我去关 SIP！）
            - 工具内置能力：\(builtInHint)

            ### 已完成（请直接跳过，不要重复修改）
            \(doneBlock)

            ### 剩下还没完成的步骤（请你按顺序一项项帮我搞定）
            \(todoBlock)

            ## 2. 本机完整脱敏现状（不含坐标、IP、密码或订阅链接）
            \(report)

            ## 3. 请这样帮我完成（零门槛交互模式）
            1. **能你直接代劳的，你来做（改前先征求我同意并备份）**：
               - 先跑只读命令核实真实现状（如 `curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`、`scutil --proxy`、`ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist`）；
               - 涉及代理规则：自己查我电脑上的 Clash Verge / FlClash / Mihomo Party / Surge / Shadowrocket 真实配置文件和真实的节点分组名，**先备份原文件**，经我同意后直接把需要走海外代理的域名（\(neededProxyDomains.joined(separator: "、"))\(needsProcs ? " 及 assistantd/Siri/SiriPreferenceExtension 等 AI 进程" : "")）置顶\(directRuleClause)，并确认已开启 TUN/增强模式（Surge 只开增强模式、关闭系统代理）、关闭旧版 `wloc` 残留的 Apple MITM；若 Clash 开 fake-ip 需加 `fake-ip-filter`，请用 `+.` 前缀；
               - 涉及系统设置或 MacGPS：可以直接帮我 `open` 打开对应设置面板或预填好 MacGPS 坐标，然后用一句大白话告诉我点哪个按钮。
            2. **必须我本人点的（如输入管理员密码、登录外区 Apple ID、进恢复模式、重启 Mac）**：
               - 请用最简短的 1、2、3 步大白话告诉我点哪里，等我回复「好了」再继续下一步！
            3. **安全红线**：
               - 严禁删除 `/var/db/mac-location-preferences-probe/` 下的 MacGPS 原始备份；
               - 任何修改配置或 `sudo` 操作前，必须先备份并向我确认；
               - 如遇 Siri / PCC 报 `32001 / RATE_LIMITED` 限流，务必让我停手等待冷却，不要反复重试；
               - 全部完成后，帮我跑一遍只读验收，并提醒我切回「Mac解锁助手」点刷新确认全部变绿！
            """,
            ja: """
            この Mac で「**\(focusScenario.title)**」（\(focusScenario.subtitle)）を最後までまとめて設定したいのですが、専門用語や設定ファイルの手動編集は避けたいです。この Mac 上の AI アシスタントとして、**残りの手順を一つずつ分かりやすくリードして完了させてください！**

            ## 1. 現在の進捗（MacOverseas \(appVersion) 読み取り専用診断）
            - SIP 要件：**\(sipNote)**（SIP 無効化不要のシナリオでは絶対に SIP を無効化しないでください！）
            - 内蔵機能：\(builtInHint)

            ### 完了済み（そのままスキップしてください）
            \(doneBlock)

            ### 残りの未完了ステップ（順番に対応してください）
            \(todoBlock)

            ## 2. この Mac の匿名化診断レポート（座標・実IP・パスワード・購読URLなし）
            \(report)

            ## 3. 対応ルール（初心者向けガイドモード）
            1. **AI が代行できる作業（変更前に必ずバックアップ＋承認確認）**：
               - まず読み取り専用コマンドで実環境を確認（`curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`、`scutil --proxy`、`ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist` など）；
               - プロキシ設定：Clash Verge / FlClash / Mihomo Party / Surge / Shadowrocket の実設定とグループ名を調べ、**元ファイルをバックアップ後**、同意を得て海外経由ドメイン（\(neededProxyDomains.joined(separator: "、"))\(needsProcs ? " および assistantd/Siri/SiriPreferenceExtension 等の AI プロセス" : "")）を先頭に配置\(directRuleClause)。TUN／拡張モード有効化（Surge は拡張モードのみ、システムプロキシはオフ）と旧 `wloc` の Apple MITM 無効化を確認し、Clash fake-ip 利用時は `+.` プレフィックスで `fake-ip-filter` を追加；
               - システム設定や MacGPS：`open` で該当画面を開き、どのボタンを押せばいいか一言で案内してください。
            2. **手動操作が必要な場面（管理者パスワード入力・海外 Apple Account ログイン・リカバリモード・再起動など）**：
               - 1・2・3 の短い日本語手順で案内し、私が「できた」と返信してから次へ進んでください！
            3. **安全ルール**：
               - `/var/db/mac-location-preferences-probe/` のオリジナルバックアップは絶対に削除しないこと；
               - 設定変更や `sudo` 実行前は必ずバックアップと確認を取ること；
               - Siri / PCC で `32001 / RATE_LIMITED` が出たら連打せず待機させること；
               - すべて完了したら読み取り専用チェックを行い、「MacOverseas」で再診断して緑になることを確認させてください！
            """,
            en: """
            I want to finish setting up **\(focusScenario.title)** (\(focusScenario.subtitle)) on this Mac without dealing with technical jargon or manual config edits. Acting as my AI assistant on this Mac, please **guide me step by step until every remaining step is complete**!

            ## 1. Current Progress (live read-only check by MacOverseas \(appVersion))
            - SIP Requirement: **\(sipNote)** (Never ask me to disable SIP when not required!)
            - Built-in Capabilities: \(builtInHint)

            ### Completed (Skip — Do Not Repeat)
            \(doneBlock)

            ### Remaining Steps (Complete in Order)
            \(todoBlock)

            ## 2. Sanitized Diagnostic Snapshot (no coordinates, full IP, passwords, or subscription URLs)
            \(report)

            ## 3. How to Help (Beginner-Friendly Mode)
            1. **Handle what you can directly (back up & confirm before editing)**:
               - Run read-only checks first (`curl -sS --max-time 6 https://gspe1-ssl.ls.apple.com/pep/gcc`, `scutil --proxy`, `ls -lO /private/var/db/com.apple.countryd/countryCodeCache.plist`);
               - For proxy rules: locate the real config and overseas group name in Clash Verge / FlClash / Mihomo Party / Surge / Shadowrocket, **back up first**, and after my approval prioritize the overseas domains (\(neededProxyDomains.joined(separator: ", "))\(needsProcs ? " and AI daemons like assistantd/Siri/SiriPreferenceExtension" : ""))\(directRuleClause). Ensure TUN / Enhanced Mode is on (in Surge, Enhanced Mode only, System Proxy off), legacy `wloc` Apple MITM is off, and Clash fake-ip uses `+.` prefixes in `fake-ip-filter`;
               - For System Settings or MacGPS: use `open` to launch the right pane or prefill coordinates, then tell me in one simple sentence what to click.
            2. **Steps I must do myself (admin password, Apple Account sign-in, Recovery Mode, reboot)**:
               - Give me short 1-2-3 plain-English steps and wait until I say "done" before moving on!
            3. **Safety Guardrails**:
               - Never delete the original backup under `/var/db/mac-location-preferences-probe/`;
               - Always back up and ask before changing configs or running `sudo`;
               - If Siri / PCC hits `32001 / RATE_LIMITED`, stop and wait for cooldown rather than retrying;
               - When finished, run a read-only check and remind me to refresh MacOverseas to confirm everything is green!
            """
        )
    }
}
