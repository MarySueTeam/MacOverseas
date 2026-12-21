import Foundation

enum LaunchpadTileID: Hashable, CaseIterable {
    case appleIntelligence
    case chatgptExtension
    case qwenBridge
    case appleNews
    case intlMaps
    case spotlightWeather
    case privateRelay
    case mediaSuite

    var scenario: ScenarioID? {
        switch self {
        case .appleIntelligence: return .appleIntelligence
        case .chatgptExtension: return .chatgptExtension
        case .qwenBridge: return nil
        case .appleNews: return .appleNews
        case .intlMaps: return .intlMaps
        case .spotlightWeather: return .spotlightWeather
        case .privateRelay: return .privateRelay
        case .mediaSuite: return .mediaSuite
        }
    }

    var tileCaption: String {
        if let scenario { return scenario.tileCaption }
        return L("Siri 使用任何模型", ja: "Siri で任意モデル", en: "Any AI for Siri")
    }
}

extension ScenarioID {
    /// The 7 unlockable scenarios displayed in the home 4x2 Launchpad grid (alongside the dedicated
    /// `qwenBridge` tile; `devAndSafety` is presented as a standalone header action button).
    static let launchpadTiles: [ScenarioID] = LaunchpadTileID.allCases.compactMap(\.scenario)

    var tileCaption: String {
        switch self {
        case .appleIntelligence: return L("Apple 智能", ja: "Apple Intelligence", en: "Apple Intelligence")
        case .chatgptExtension: return L("ChatGPT 扩展", ja: "ChatGPT 拡張", en: "ChatGPT Extension")
        case .appleNews: return "Apple News"
        case .intlMaps: return L("国际版地图", ja: "海外版マップ", en: "Global Maps")
        case .spotlightWeather: return L("聚焦与天气", ja: "Spotlight・天気", en: "Spotlight & Weather")
        case .privateRelay: return L("私密代理", ja: "プライベートリレー", en: "Private Relay")
        case .mediaSuite: return L("TV+ 与媒体", ja: "TV+・メディア", en: "TV+ & Media")
        case .devAndSafety: return L("安全回退", ja: "安全な復元", en: "Restore")
        }
    }
}

enum LaunchTileStatus: Equatable {
    case checking
    case available
    case remaining(Int)
    case overseasRemaining(Int)
    case confirm
    case unsupported
    case recovery
    case bridgeCovered
    case bridgeRunning
    case bridgeNeedsUpgrade
    case bridgeNeedsQwen
    case bridgeStopped
    case bridgeReady
    case bridgeOSOnly
    case bridgeNotNeeded

    var label: String {
        switch self {
        case .checking: return L("检测中", ja: "診断中", en: "Checking")
        case .available: return L("已可用", ja: "利用可能", en: "Ready")
        case .remaining(let n): return L("差 \(n) 步", ja: "残り \(n) 件", en: n == 1 ? "1 step left" : "\(n) steps left")
        case .overseasRemaining(let n): return L("海外差 \(n) 步", ja: "海外 残\(n)件", en: "Global · \(n) left")
        case .confirm: return L("待确认", ja: "要確認", en: "Confirm")
        case .unsupported: return L("暂不支持", ja: "非対応", en: "Unsupported")
        case .recovery: return L("一键还原", ja: "ワンクリック復元", en: "Restore")
        case .bridgeCovered: return L("桥接无需", ja: "解除不要", en: "Not Needed")
        case .bridgeRunning: return L("运行中", ja: "稼働中", en: "Running")
        case .bridgeNeedsUpgrade: return L("需更新组件", ja: "更新あり", en: "Update Needed")
        case .bridgeNeedsQwen: return L("待开千问", ja: "Qwen 未有効", en: "Enable Qwen")
        case .bridgeStopped: return L("未运行", ja: "停止中", en: "Stopped")
        case .bridgeReady: return L("免 SIP 可用", ja: "SIP 不要", en: "No-SIP Ready")
        case .bridgeOSOnly: return L("27.3 专有", ja: "27.3 専用", en: "27.3+ Only")
        case .bridgeNotNeeded: return L("外区无需", ja: "海外枠不要", en: "Not Needed")
        }
    }
}

struct ScenarioLaunchTarget: Equatable {
    enum Action: Equatable {
        case application(path: String, bundleID: String?)
        case url(String)
    }

    let buttonTitle: String
    let action: Action
}

struct LaunchNextAction: Equatable {
    enum Destination: Equatable {
        case builtInLocation(preset: BuiltInLocationPreset, switchRegionToUS: Bool)
        case builtInSwitchRegionToUS
        case builtInResetMapsCache
        case builtInRegionSpoofInstall
        case builtInRegionSpoofRefresh
        case builtInRegionSpoofUnlockAndRefresh
        case builtInRecoveryGuide
        case copyBootArgsCleanup
        case settings(url: String)
        case networkApp
    }

    let summary: String
    let buttonLabel: String
    let destination: Destination
    let canRefreshPCC: Bool
    let canCopyProxyAI: Bool
}

struct LaunchpadState {
    let snapshot: SystemEnvironmentSnapshot
    let evaluations: [ScenarioID: ScenarioEvaluation]
    var manualConfirmed: Set<String>

    init(snapshot: SystemEnvironmentSnapshot, manualConfirmed: Set<String>) {
        self.snapshot = snapshot
        self.manualConfirmed = manualConfirmed
        let all = ScenarioEvaluator.evaluateAll(snapshot: snapshot, probesLoading: false)
        self.evaluations = Dictionary(uniqueKeysWithValues: all.map { ($0.scenario, $0) })
    }

    func totalSteps(for scenario: ScenarioID) -> Int {
        evaluations[scenario]?.steps.count ?? 0
    }

    func remainingSteps(for scenario: ScenarioID) -> [ScenarioStep] {
        evaluations[scenario]?.steps.filter { !$0.isEffectivelyDone(manualDoneIDs: manualConfirmed) } ?? []
    }

    func completedCount(for scenario: ScenarioID) -> Int {
        totalSteps(for: scenario) - remainingSteps(for: scenario).count
    }

    func status(for scenario: ScenarioID) -> LaunchTileStatus {
        if scenario == .devAndSafety { return .recovery }
        if scenario == .appleIntelligence && (!snapshot.isAppleSilicon || !snapshot.supportsAppleIntelligenceOS || snapshot.eligibility.isExternalBootDriveBlocked) {
            return .unsupported
        }
        if scenario == .chatgptExtension && (!snapshot.isAppleSilicon || !snapshot.supportsChatGPTExtensionOS || snapshot.eligibility.isExternalBootDriveBlocked) {
            return .unsupported
        }
        if scenario == .appleIntelligence
            && snapshot.isOnQwenTrackOS
            && snapshot.isChinaAITrackBlockingChatGPT
            && !snapshot.hasRegionSpoofKext
            && snapshot.qwenBridge.isHealthy {
            return .bridgeCovered
        }
        let todo = remainingSteps(for: scenario)
        if todo.isEmpty { return .available }
        if todo.allSatisfy(\.isManualCheckable) { return .confirm }
        if scenario == .appleIntelligence && shouldOfferAIRouteGuide {
            return .overseasRemaining(todo.count)
        }
        return .remaining(todo.count)
    }

    /// True for macOS 27.3+ China Qwen-track Apple Silicon Macs that haven't committed to either route yet
    /// (neither zero-SIP QwenBridge nor RegionSpoof kext installed), where a concise 2-route comparison helps beginners.
    var shouldOfferAIRouteGuide: Bool {
        snapshot.isAppleSilicon
            && snapshot.isOnQwenTrackOS
            && snapshot.isChinaAITrackBlockingChatGPT
            && !snapshot.qwenBridge.installed
            && !snapshot.hasRegionSpoofKext
    }

    func status(forTile tile: LaunchpadTileID) -> LaunchTileStatus {
        if let scenario = tile.scenario {
            return status(for: scenario)
        }
        let qb = snapshot.qwenBridge
        if qb.running {
            if !qb.certTrusted || !qb.hostsActive { return .bridgeStopped }
            if snapshot.qwenBridgeHelperOutdated { return .bridgeNeedsUpgrade }
            if snapshot.systemQwenExtension == .disabled { return .bridgeNeedsQwen }
            return .bridgeRunning
        }
        if qb.installed {
            return snapshot.qwenBridgeHelperOutdated ? .bridgeNeedsUpgrade : .bridgeStopped
        }
        if snapshot.isEligibleForQwenBridgeUI { return .bridgeReady }
        if !snapshot.isAppleSilicon || !snapshot.isOnQwenTrackOS {
            return .bridgeOSOnly
        }
        return .bridgeNotNeeded
    }

    func unsupportedReason(for scenario: ScenarioID) -> String {
        if !snapshot.isAppleSilicon {
            return L(
                "当前为 Intel 芯片 Mac，硬件不支持端侧 Apple 智能（Apple News、国际版地图等仍可在本软件内免 SIP 一键解锁）。",
                ja: "Intel Mac のためオンデバイス Apple Intelligence には非対応です（Apple News・海外版マップ等は SIP 無効化なしでそのまま利用できます）。",
                en: "Intel Macs don't support on-device Apple Intelligence. Apple News, Global Maps, and other features can still be unlocked here without disabling SIP."
            )
        }
        if snapshot.eligibility.isExternalBootDriveBlocked {
            return L(
                "检测到当前 macOS 从外置硬盘启动（EXTERNAL_BOOT_DRIVE）。Apple 官方策略明确禁止外接启动盘开启 Apple 智能与 Siri ChatGPT 扩展（即便原生美版 Mac 也会被拦截，与区码 kext 无关）；如需开启，请从 Mac 内置硬盘启动系统（Apple News、国际版地图等仍可免 SIP 正常解锁）。",
                ja: "現在 macOS が外付けディスクから起動しています（EXTERNAL_BOOT_DRIVE）。Apple の公式仕様により外付け起動ディスクでは Apple Intelligence および Siri ChatGPT 拡張を利用できません（純正米国版 Mac でも同様・kext とは無関係）。Mac の内蔵ディスクから起動してください（Apple News・海外版マップ等は SIP 無効化なしでそのまま利用できます）。",
                en: "macOS is booted from an external drive (EXTERNAL_BOOT_DRIVE). Apple blocks Apple Intelligence and Siri ChatGPT Extension on external boot drives, even on US models (unrelated to the kext). Boot from the internal drive to enable them. Apple News, Global Maps, and other features still work without disabling SIP."
            )
        }
        let minOS = (scenario == .chatgptExtension) ? "macOS 15.2" : "macOS 15.1"
        return L(
            "当前系统为 macOS \(snapshot.osMajorVersion).\(snapshot.osMinorVersion)，低于 \(minOS) 最低门槛。系统本身暂不支持该功能，请勿为它降低系统安全性；建议升级系统后再解锁（Apple News 与国际版地图仍可免 SIP 正常解锁）。",
            ja: "現在の macOS \(snapshot.osMajorVersion).\(snapshot.osMinorVersion) は最低要件の \(minOS) 未満です。セキュリティを下げず、OS アップデート後に設定してください（Apple News・海外版マップ等は SIP 無効化なしで利用可能です）。",
            en: "macOS \(snapshot.osMajorVersion).\(snapshot.osMinorVersion) is below the \(minOS) requirement. Don't lower system security for this—update macOS first. Apple News and Global Maps can still be unlocked without disabling SIP."
        )
    }

    var pendingScenarios: [ScenarioID] {
        ScenarioID.launchpadTiles.filter {
            switch status(for: $0) {
            case .remaining, .overseasRemaining, .confirm: return true
            default: return false
            }
        }
    }

    var compactStatusChipText: String {
        let region = snapshot.regionClass.shortBadge
        let exitText = snapshot.probes.pepGcc.map { L("出口 \($0)", ja: "出口 \($0)", en: "Exit \($0)") } ?? L("出口待检", ja: "出口未診断", en: "Checking Exit")
        let betaTag = snapshot.isBetaOS ? " · Beta" : ""
        return "\(region) · \(exitText)\(betaTag)"
    }

    func availableLaunchTarget(
        for scenario: ScenarioID,
        chatGPTAppExists: Bool = FileManager.default.fileExists(atPath: "/Applications/ChatGPT.app")
    ) -> ScenarioLaunchTarget? {
        switch scenario {
        case .appleNews:
            return ScenarioLaunchTarget(
                buttonTitle: L("打开 Apple News", ja: "Apple News を開く", en: "Open Apple News"),
                action: .application(path: "/System/Applications/News.app", bundleID: "com.apple.news")
            )
        case .intlMaps:
            return ScenarioLaunchTarget(
                buttonTitle: L("打开苹果地图", ja: "マップを開く", en: "Open Maps"),
                action: .application(path: "/System/Applications/Maps.app", bundleID: "com.apple.Maps")
            )
        case .spotlightWeather:
            return ScenarioLaunchTarget(
                buttonTitle: L("打开天气", ja: "天気を開く", en: "Open Weather"),
                action: .application(path: "/System/Applications/Weather.app", bundleID: "com.apple.weather")
            )
        case .mediaSuite:
            return ScenarioLaunchTarget(
                buttonTitle: L("打开 Apple TV", ja: "Apple TV を開く", en: "Open Apple TV"),
                action: .application(path: "/System/Applications/TV.app", bundleID: "com.apple.TV")
            )
        case .appleIntelligence:
            return ScenarioLaunchTarget(
                buttonTitle: L("打开 Siri", ja: "Siri を開く", en: "Open Siri"),
                action: .application(path: "/System/Applications/Siri.app", bundleID: "com.apple.siri.launcher")
            )
        case .chatgptExtension:
            if chatGPTAppExists && !snapshot.qwenBridge.isHealthy {
                return ScenarioLaunchTarget(
                    buttonTitle: L("打开 ChatGPT", ja: "ChatGPT を開く", en: "Open ChatGPT"),
                    action: .application(path: "/Applications/ChatGPT.app", bundleID: "com.openai.chat")
                )
            }
            return ScenarioLaunchTarget(
                buttonTitle: L("打开 Siri", ja: "Siri を開く", en: "Open Siri"),
                action: .application(path: "/System/Applications/Siri.app", bundleID: "com.apple.siri.launcher")
            )
        case .privateRelay:
            return ScenarioLaunchTarget(
                buttonTitle: L("打开 iCloud 设置", ja: "iCloud 設定を開く", en: "Open iCloud Settings"),
                action: .url("x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings")
            )
        case .devAndSafety:
            return nil
        }
    }

    func availableNote(for scenario: ScenarioID) -> String {
        let betaNote = snapshot.isBetaOS
            ? L("（当前为测试版系统，每次 Beta 升级前建议先在「安全回退」还原定位，升级后如区码掉线再点一次刷新即可。）", ja: "（Beta 版 macOS です。Beta 更新前に「安全な復元」で位置を戻し、更新後に必要なら再更新してください。）", en: " (You're on a macOS beta. Restore location in Restore before beta updates, and refresh afterward if region spoofing resets.)")
            : ""
        if scenario == .appleNews {
            return L(
                "各项条件都已满足，点下方按钮直接打开即可（若聚焦搜不到属正常，从这里一键启动）。\(betaNote)",
                ja: "すべての条件を満たしています。下のボタンから直接起動できます（Spotlight に出ない場合もここから開けます）。\(betaNote)",
                en: "All requirements are met—open Apple News directly below (handy if Spotlight hasn't indexed it yet).\(betaNote)"
            )
        }
        if scenario == .appleIntelligence && snapshot.eligibility.americiumLinwoodBlocked {
            return L(
                "基础 Apple 智能已可用（写作工具 / 图乐园 / 照片消除）。新版 LLM Siri 灰度门由苹果服务端逐步开放。\(betaNote)",
                ja: "基本の Apple Intelligence（作文ツール／Image Playground／写真クリーンアップ）が利用可能です。新版 LLM Siri は Apple 側で順次開放されます。\(betaNote)",
                en: "Core Apple Intelligence features are ready (Writing Tools, Image Playground, Clean Up). The new LLM Siri rollout is gated server-side by Apple.\(betaNote)"
            )
        }
        return L(
            "各项条件都已满足，直接打开就能用，无需重复配置。\(betaNote)",
            ja: "すべての条件を満たしています。そのまま利用できます（再設定不要）。\(betaNote)",
            en: "All requirements are met—ready to use with no extra setup.\(betaNote)"
        )
    }

    func nextAction(for step: ScenarioStep) -> LaunchNextAction {
        let accountURL = "x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings"
        let siriURL = "x-apple.systempreferences:com.apple.Siri-Settings.extension"

        switch step.id {
        case "ai.step1":
            if snapshot.eligibility.isExternalBootDriveBlocked {
                return LaunchNextAction(
                    summary: L("当前 macOS 从外置硬盘启动（EXTERNAL_BOOT_DRIVE），Apple 官方不支持外接启动盘开启 Apple 智能（与 kext 无关，刷新资格不会生效）；请从内置硬盘启动系统后再解锁。", ja: "外付けディスク起動（EXTERNAL_BOOT_DRIVE）のため Apple Intelligence は Apple 側仕様で無効化されます（kext とは無関係）。内蔵ディスクから起動してください。", en: "macOS is booted from an external drive (EXTERNAL_BOOT_DRIVE). Apple blocks Apple Intelligence on external boot drives (unrelated to the kext; refreshing won't help). Boot from the internal drive first."),
                    buttonLabel: L("打开 Apple 智能与 Siri 设置", ja: "Apple Intelligence と Siri 設定を開く", en: "Open Apple Intelligence & Siri"),
                    destination: .settings(url: siriURL),
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if snapshot.amfiBypassDetected {
                if snapshot.regionClass.isChinaMainland || snapshot.hasRegionSpoofKext {
                    return LaunchNextAction(
                        summary: L("检测到启动参数含 amfi_get_out_of_my_way，会拦住云端 Siri；软件内一键清理并安装驱动即可。", ja: "起動引数に amfi_get_out_of_my_way がありクラウド Siri が遮断されます。アプリ内で削除＆インストールできます。", en: "Detected amfi_get_out_of_my_way in boot-args, which blocks cloud Siri. Clean it up and install the extension in one click."),
                        buttonLabel: L("一键清理并安装解锁", ja: "削除してワンクリック導入", en: "Clean Up & Install Unlock"),
                        destination: .builtInRegionSpoofInstall,
                        canRefreshPCC: false,
                        canCopyProxyAI: false
                    )
                }
                return LaunchNextAction(
                    summary: L("外版机型无需安装 kext！但启动参数含 amfi_get_out_of_my_way 会拦住云端 Siri，复制清理命令在终端移除并重启即可。", ja: "海外モデルは kext 不要ですが、amfi_get_out_of_my_way がクラウド Siri を遮断します。下のコマンドで削除し再起動してください。", en: "Overseas Macs don't need a kext, but amfi_get_out_of_my_way in boot-args blocks cloud Siri. Copy the command, run it in Terminal, and restart."),
                    buttonLabel: L("复制清理 boot-args 命令", ja: "boot-args 削除コマンドをコピー", en: "Copy boot-args Cleanup Command"),
                    destination: .copyBootArgsCleanup,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if !snapshot.eligibilityLockedFiles.isEmpty {
                let hasSchg = snapshot.eligibilityLockedFiles.contains(where: \.isSystemImmutable)
                return LaunchNextAction(
                    summary: hasSchg
                        ? L("检测到旧方案给 eligibility 资格文件加了 schg 系统锁，会导致资格刷新失败；可先尝试解锁或复制终端命令排查。", ja: "旧方式による schg ロックが eligibility ファイルに残っています。ロック解除またはターミナルコマンドで対処してください。", en: "A legacy workaround set an schg system lock on eligibility files, blocking refresh. Try unlocking or copy the Terminal command.")
                        : L("检测到旧方案给 eligibility.plist 加过 uchg 只读锁，会阻止系统刷新 Apple 智能资格；可一键解除旧锁并重新刷新。", ja: "旧方式の uchg ロックが eligibility.plist に残っており資格更新が失敗します。ワンクリックでロック解除して更新できます。", en: "A legacy workaround left a uchg read-only lock on eligibility.plist, preventing Apple Intelligence eligibility from refreshing. Unlock and refresh in one click."),
                    buttonLabel: L("一键解锁旧锁并刷新资格", ja: "ロック解除して資格を更新", en: "Unlock & Refresh Eligibility"),
                    destination: .builtInRegionSpoofUnlockAndRefresh,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if snapshot.hasRegionSpoofKext && snapshot.regionClass.isHardwareRegionReady {
                if snapshot.eligibility.hasStaleChinaGmsCacheAfterEligibilityCleared {
                    return LaunchNextAction(
                        summary: L("资格已脱离中国轨，但本地扩展缓存仍为千问；点下方刷新服务并重启 1 次 Mac 即可重置为海外版与 ChatGPT。", ja: "資格は海外枠へ移行済みですが Qwen キャッシュが残っています。サービスを更新して Mac を 1 回再起動すると海外版・ChatGPT へ戻ります。", en: "Eligibility is off the China track, but the local extension cache still shows Qwen. Refresh services below and restart your Mac once to switch back to ChatGPT."),
                        buttonLabel: L("打开 Apple 智能与 Siri 设置", ja: "Apple Intelligence と Siri 設定を開く", en: "Open Apple Intelligence & Siri"),
                        destination: .settings(url: siriURL),
                        canRefreshPCC: true,
                        canCopyProxyAI: false
                    )
                }
                return LaunchNextAction(
                    summary: snapshot.eligibility.isChinaPolicyActiveByEligibility
                        ? L("区码已为海外，但资格仍停留在国行千问轨；刷新 AI 资格并重启 1 次 Mac 即可切回海外完整版与 ChatGPT。", ja: "地域コードは海外化済みですが資格が中国 Qwen 枠のままです。AI 資格を更新して Mac を 1 回再起動すると海外版・ChatGPT へ切り替わります。", en: "Region code is overseas, but eligibility is still stuck on the China Qwen track. Refresh AI eligibility and restart your Mac once to switch back to full overseas features and ChatGPT.")
                        : L("区码伪装扩展已安装，刷新一次 Apple 智能资格缓存即可生效。", ja: "地域コード偽装拡張は導入済みです。Apple Intelligence 資格キャッシュを更新すると反映されます。", en: "RegionSpoof is installed. Refresh the Apple Intelligence eligibility cache once to apply."),
                    buttonLabel: L("一键刷新 AI 资格", ja: "AI 資格をワンクリック更新", en: "Refresh AI Eligibility"),
                    destination: .builtInRegionSpoofRefresh,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if snapshot.regionClass.isChinaMainland {
                if snapshot.sip.kextSigningDisabled {
                    return LaunchNextAction(
                        summary: L("恢复模式已放行！直接在软件内一键安装内置国行区码解锁（RegionSpoof），无需跳 GitHub 或敲终端。", ja: "リカバリ設定は完了しています！内蔵の地域コード解除（RegionSpoof）をそのままワンクリックで導入できます。", en: "Recovery Mode is ready. Install the built-in RegionSpoof unlock right here—no GitHub downloads or Terminal needed."),
                        buttonLabel: L("一键安装国行区码解锁", ja: "地域コード解除をインストール", en: "Install Region Unlock"),
                        destination: .builtInRegionSpoofInstall,
                        canRefreshPCC: false,
                        canCopyProxyAI: false
                    )
                }
                return LaunchNextAction(
                    summary: L("国行可改区码！只需先在开机恢复模式放行 1 次第三方扩展，重启回来即可在本软件内一键安装。", ja: "中国本土版でも解除可能です！まずリカバリモードで 1 回だけ拡張を許可し、再起動後にアプリ内でワンクリック導入します。", en: "Mainland China Macs can be unlocked. Allow third-party extensions once in Recovery Mode, restart, then install in one click here."),
                    buttonLabel: L("查看 3 步恢复模式引导", ja: "リカバリ 3 ステップガイドを見る", en: "View 3-Step Recovery Guide"),
                    destination: .builtInRecoveryGuide,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if case .nativeOverseas = snapshot.regionClass {
                return LaunchNextAction(
                    summary: snapshot.eligibility.isChinaAITrackActive
                        ? L("你的外版机型无需装 kext 或关 SIP；确认外区账单与海外定位后刷新服务并重启 1 次 Mac，系统会自动从千问切回海外完整版。", ja: "海外モデルのため kext や SIP 無効化は不要です。海外アカウントと海外位置を確認のうえサービス更新＋再起動すると Qwen から海外版へ戻ります。", en: "Overseas Macs don't need a kext or SIP changes. Verify your non-China billing region and overseas location, refresh services, and restart once to switch from Qwen back to the global edition.")
                        : L("你的原生外版设备无需装 kext 或关 SIP；如仍被系统资格缓存误拦，重启一次或在系统设置重新开关 Apple 智能即可刷新。", ja: "純正海外モデルのため kext や SIP 無効化は不要です。キャッシュで弾かれる場合は再起動または設定で Apple Intelligence をオン／オフしてください。", en: "Native overseas Macs don't need a kext or SIP changes. If blocked by stale eligibility cache, restart once or toggle Apple Intelligence off and on in System Settings."),
                    buttonLabel: L("打开 Apple 智能与 Siri 设置", ja: "Apple Intelligence と Siri 設定を開く", en: "Open Apple Intelligence & Siri"),
                    destination: .settings(url: siriURL),
                    canRefreshPCC: snapshot.eligibility.isChinaAITrackActive,
                    canCopyProxyAI: false
                )
            }
            return LaunchNextAction(
                summary: L("未能自动读取硬件区码，请先核对机型销售区码再决定是否需要国行区码解锁。", ja: "ハードウェア地域コードを自動取得できませんでした。モデル地域を確認してください。", en: "Couldn't read the hardware region code automatically. Check your Mac's model region to see whether RegionSpoof is needed."),
                buttonLabel: L("打开 Apple 智能与 Siri 设置", ja: "Apple Intelligence と Siri 設定を開く", en: "Open Apple Intelligence & Siri"),
                destination: .settings(url: siriURL),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        case "ai.step2":
            if snapshot.eligibility.effectiveAppStoreRegion == "CN" {
                return LaunchNextAction(
                    summary: L("在「媒体与购买项目」切到外区 Apple ID（不影响主 iCloud 照片）。", ja: "「メディアと購入」を海外 Apple Account へ切り替えます（メインの iCloud 写真には影響しません）。", en: "Sign in to a non-China Apple Account under Media & Purchases (your main iCloud Photos won't be affected)."),
                    buttonLabel: L("打开账户设置", ja: "アカウント設定を開く", en: "Open Account Settings"),
                    destination: .settings(url: accountURL),
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            return LaunchNextAction(
                summary: L("核对系统语言与 Siri 语言一致（macOS 15.4+ 基础 Apple 智能已支持中文与日语）。", ja: "システム言語と Siri 言語が一致しているか確認してください（macOS 15.4 以降は日本語・中国語対応）。", en: "Make sure your system and Siri languages match (macOS 15.4+ supports Chinese and Japanese for core Apple Intelligence)."),
                buttonLabel: L("打开 Siri 设置", ja: "Siri 設定を開く", en: "Open Siri Settings"),
                destination: .settings(url: siriURL),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        case "ai.step3":
            return LaunchNextAction(
                summary: L("直接在本软件内一键定位到美国并锁定国家码（抵御国内 Wi-Fi 干扰），无需再装别的软件。", ja: "アプリ内で米国ロケーションへ切り替え、国コードを自動ロックします（周囲の中国 Wi-Fi 干渉を防止）。", en: "Set your location to the US and lock the country code right here (prevents nearby China Wi-Fi interference)—no extra app needed."),
                buttonLabel: L("一键切美区海外定位", ja: "米国ロケーションを設定", en: "Set US Location"),
                destination: .builtInLocation(preset: .applePark, switchRegionToUS: false),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        case "gpt.step0":
            let onQwenOS = snapshot.isOnQwenTrackOS
            if !snapshot.eligibilityLockedFiles.isEmpty {
                let hasSchg = snapshot.eligibilityLockedFiles.contains(where: \.isSystemImmutable)
                return LaunchNextAction(
                    summary: hasSchg
                        ? (onQwenOS
                            ? L("检测到资格文件带 schg 系统锁，无法脱离千问轨；先解锁并刷新资格。", ja: "資格ファイルの schg ロックにより Qwen 枠を解除できません。先にロック解除＆更新してください。", en: "Eligibility files have an schg system lock, keeping Siri on the Qwen track. Unlock and refresh eligibility first.")
                            : L("检测到资格文件带 schg 系统锁，先解锁并刷新资格。", ja: "資格ファイルに schg ロックが残っています。先にロック解除＆更新してください。", en: "Eligibility files have an schg system lock. Unlock and refresh eligibility first."))
                        : (onQwenOS
                            ? L("检测到旧方案给 eligibility.plist 加过 uchg 只读锁，先一键解锁并刷新资格才能脱离千问轨。", ja: "旧方式の uchg ロックが残っているため Qwen 枠から抜けられません。ワンクリックでロック解除＆更新できます。", en: "A legacy uchg read-only lock on eligibility.plist prevents leaving the Qwen track. Unlock and refresh eligibility in one click.")
                            : L("检测到旧方案给 eligibility.plist 加过 uchg 只读锁，先一键解锁并刷新资格。", ja: "旧方式の uchg ロックが eligibility.plist に残っています。ワンクリックでロック解除＆更新できます。", en: "A legacy uchg read-only lock remains on eligibility.plist. Unlock and refresh eligibility in one click.")),
                    buttonLabel: L("一键解锁旧锁并刷新资格", ja: "ロック解除して資格を更新", en: "Unlock & Refresh Eligibility"),
                    destination: .builtInRegionSpoofUnlockAndRefresh,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if snapshot.regionClass.isChinaMainland {
                if snapshot.sip.kextSigningDisabled {
                    return LaunchNextAction(
                        summary: onQwenOS
                            ? L("国行 CH/A 在 27.3 默认锁死千问（仅换账号或挂代理切不掉）；恢复模式已放行，一键安装内置区码解锁并重启即可切回 ChatGPT。", ja: "中国本土版 CH/A は 27.3 で既定が Qwen に固定されます。リカバリ許可済みのため、内蔵地域コード解除を導入し再起動すると ChatGPT へ切り替わります。", en: "Mainland China (CH/A) Macs lock Siri to Qwen on 27.3 (changing account or proxy alone won't switch it). Recovery Mode is ready—install the built-in region unlock and restart to restore ChatGPT.")
                            : L("恢复模式已放行，一键安装内置国行区码解锁并重启即可解锁 Apple 智能与 ChatGPT 扩展。", ja: "リカバリ設定は完了しています。内蔵の地域コード解除を導入して再起動すると ChatGPT 拡張を有効にできます。", en: "Recovery Mode is ready. Install the built-in region unlock and restart to enable Apple Intelligence and the ChatGPT extension."),
                        buttonLabel: L("一键安装国行区码解锁", ja: "地域コード解除をインストール", en: "Install Region Unlock"),
                        destination: .builtInRegionSpoofInstall,
                        canRefreshPCC: false,
                        canCopyProxyAI: false
                    )
                }
                return LaunchNextAction(
                    summary: onQwenOS
                        ? L("国行 CH/A 在 27.3 默认锁死千问；先在恢复模式放行 1 次第三方扩展，回来一键安装区码解锁即可切回 ChatGPT。", ja: "中国本土版 CH/A は 27.3 で既定が Qwen に固定されます。リカバリで 1 回だけ拡張を許可し、再起動後に内蔵解除を導入すると ChatGPT へ戻せます。", en: "Mainland China (CH/A) Macs lock Siri to Qwen on 27.3. Allow third-party extensions once in Recovery Mode, then install the region unlock here to switch back to ChatGPT.")
                        : L("国行 CH/A 需先解锁硬件区码；在恢复模式放行 1 次第三方扩展，回来一键安装即可启用 ChatGPT 扩展。", ja: "中国本土版 CH/A はハードウェア地域コード解除が必要です。リカバリで 1 回拡張を許可し、再起動後に内蔵解除を導入してください。", en: "Mainland China (CH/A) Macs require a region unlock. Allow third-party extensions once in Recovery Mode, then install the region unlock here."),
                    buttonLabel: L("查看 3 步恢复模式引导", ja: "リカバリ 3 ステップガイドを見る", en: "View 3-Step Recovery Guide"),
                    destination: .builtInRecoveryGuide,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if snapshot.eligibility.effectiveAppStoreRegion == "CN" {
                return LaunchNextAction(
                    summary: onQwenOS
                        ? L("当前「媒体与购买项目」为国区 CN，会命中千问轨；切外区 Apple ID 后重启 1 次即可（不影响主 iCloud，外版免关 SIP）。", ja: "「メディアと購入」が中国（CN）のため Qwen 枠になります。海外 Apple Account へ切り替えて再起動してください（メイン iCloud 維持・SIP 不要）。", en: "Media & Purchases is set to China (CN), which triggers the Qwen track. Switch to a non-China Apple Account and restart once (main iCloud unchanged, no SIP changes needed on overseas Macs).")
                        : L("当前「媒体与购买项目」为国区 CN；切外区 Apple ID 后重启 1 次即可（不影响主 iCloud，免关 SIP）。", ja: "「メディアと購入」が中国（CN）です。海外 Apple Account へ切り替えて再起動してください（メイン iCloud 維持・SIP 不要）。", en: "Media & Purchases is set to China (CN). Switch to a non-China Apple Account and restart once (main iCloud unchanged, no SIP changes needed)."),
                    buttonLabel: L("打开账户设置", ja: "アカウント設定を開く", en: "Open Account Settings"),
                    destination: .settings(url: accountURL),
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if snapshot.hasRegionSpoofKext && snapshot.regionClass.isHardwareRegionReady && snapshot.eligibility.isChinaPolicyActiveByEligibility {
                return LaunchNextAction(
                    summary: onQwenOS
                        ? L("区码已为海外，但资格仍滞留在千问轨；一键刷新 AI 资格并重启 1 次 Mac，系统会自动把千问重置为 ChatGPT。", ja: "地域コードは海外化済みですが資格が Qwen 枠のままです。AI 資格を更新して Mac を 1 回再起動すると自動で ChatGPT へ戻ります。", en: "Region code is overseas, but eligibility is still on the Qwen track. Refresh AI eligibility and restart once so macOS resets Qwen back to ChatGPT.")
                        : L("区码伪装扩展已安装，一键刷新 AI 资格并重启 1 次 Mac 即可生效。", ja: "地域コード偽装拡張は導入済みです。AI 資格を更新して Mac を 1 回再起動してください。", en: "RegionSpoof is installed. Refresh AI eligibility and restart your Mac once to apply."),
                    buttonLabel: L("一键刷新 AI 资格", ja: "AI 資格をワンクリック更新", en: "Refresh AI Eligibility"),
                    destination: .builtInRegionSpoofRefresh,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            if snapshot.countrydCombined.contains("CN") {
                return LaunchNextAction(
                    summary: onQwenOS
                        ? L("当前定位国家码含 CN，易触发中国千问轨；一键锁定美区海外定位并重启 1 次 Mac 即可切回 ChatGPT（免关 SIP）。", ja: "位置国コードに CN が残っています。米国ロケーションをロックして Mac を 1 回再起動すると Qwen 枠を解除できます（SIP 不要）。", en: "Your location country code includes CN, which can trigger the China Qwen track. Lock a US location and restart once to restore ChatGPT (no SIP changes needed).")
                        : L("当前定位国家码含 CN；一键锁定美区海外定位并重启 1 次 Mac（免关 SIP）。", ja: "位置国コードに CN が残っています。米国ロケーションをロックして Mac を 1 回再起動してください（SIP 不要）。", en: "Your location country code includes CN. Lock a US location and restart your Mac once (no SIP changes needed)."),
                    buttonLabel: L("一键切美区海外定位", ja: "米国ロケーションを設定", en: "Set US Location"),
                    destination: .builtInLocation(preset: .applePark, switchRegionToUS: false),
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            return LaunchNextAction(
                summary: onQwenOS
                    ? L("条件已脱离中国轨，刷新服务并重启 1 次 Mac 后重进系统设置，扩展栏会自动从千问重置为 ChatGPT。", ja: "条件は海外枠へ移行済みです。サービスを更新し Mac を 1 回再起動して設定を開き直すと、自動で Qwen から ChatGPT へ切り替わります。", en: "Your Mac is off the China track. Refresh services, restart once, and reopen System Settings—Extensions will reset from Qwen back to ChatGPT.")
                    : L("刷新服务并重启 1 次 Mac 后重进系统设置，检查并开启 ChatGPT 扩展。", ja: "サービスを更新し Mac を 1 回再起動して設定を開き直し、ChatGPT 拡張を確認してください。", en: "Refresh services, restart once, and reopen System Settings to enable the ChatGPT extension."),
                buttonLabel: L("打开 Siri 与 ChatGPT 设置", ja: "Siri・ChatGPT 設定を開く", en: "Open Siri & ChatGPT Settings"),
                destination: .settings(url: siriURL),
                canRefreshPCC: true,
                canCopyProxyAI: false
            )

        case "gpt.step2":
            if snapshot.isChinaAITrackBlockingChatGPT && snapshot.qwenBridge.isHealthy {
                return LaunchNextAction(
                    summary: L("本地桥接已在运行，打开「系统设置 → Apple 智能与 Siri → 扩展 → 千问」，开启「使用千问」并登录即可生效。", ja: "ローカルブリッジは稼働中です。「システム設定 → Apple Intelligence と Siri → 拡張機能 → Qwen」で「Qwen を使用」をオンにしてサインインしてください。", en: "Local bridge is running. Open System Settings > Apple Intelligence & Siri > Extensions > Qwen, turn on Use Qwen, and sign in."),
                    buttonLabel: L("打开 Siri 设置去开千问", ja: "Siri 設定で Qwen を開く", en: "Open Siri Settings for Qwen"),
                    destination: .settings(url: siriURL),
                    canRefreshPCC: true,
                    canCopyProxyAI: false
                )
            }
            return LaunchNextAction(
                summary: L("打开系统设置启用「使用 ChatGPT」（如报不可用，临时全局关开一次开关即可）。", ja: "システム設定で「ChatGPT を使用」をオンにします（利用不可と出たら一時的に Global でオフ→オン）。", en: "Open System Settings and enable Use ChatGPT (if it says unavailable, briefly switch your proxy to Global and toggle it off and on)."),
                buttonLabel: L("打开 Siri 与 ChatGPT 设置", ja: "Siri・ChatGPT 設定を開く", en: "Open Siri & ChatGPT Settings"),
                destination: .settings(url: siriURL),
                canRefreshPCC: true,
                canCopyProxyAI: false
            )

        case "news.step1":
            if !snapshot.countrydCombined.contains("CN"),
               (!snapshot.countrydCombined.isEmpty || snapshot.isLikelyNonChinaLocalEnvironment),
               !CompanionParsers.newsSupportedRegions.contains(snapshot.systemRegionCode) {
                return LaunchNextAction(
                    summary: L("海外定位已就绪！免密码、免关 SIP，点下方一键将系统地区切为美国（保留原界面语言）。", ja: "位置設定は問題ありません！パスワード・SIP 不要で、表示言語を保ったままシステム地域を US へ切り替えます。", en: "Overseas location is ready. Switch the system region to US in one click without a password or SIP changes (display language preserved)."),
                    buttonLabel: L("一键切美区地区（保原语言）", ja: "地域を US に切替（言語維持）", en: "Switch Region to US (Keep Language)"),
                    destination: .builtInSwitchRegionToUS,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            return LaunchNextAction(
                summary: L("免关 SIP！直接在本软件内一键定位美区并将系统地区切为 US（保留原界面语言），完事重启即可。", ja: "SIP 不要！米国位置ロックと地域 US 切替を一括実行します（表示言語はそのまま維持）。完了後再起動してください。", en: "No SIP changes needed. Set a US location and switch the system region to US in one click (display language preserved), then restart."),
                buttonLabel: L("一键切美区定位（保原语言）", ja: "米国位置＋地域 US に切替", en: "Set US Location & Region"),
                destination: .builtInLocation(preset: .applePark, switchRegionToUS: true),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        case "maps.step2":
            if snapshot.tileGroupStatus == .chinaAutoNavi && !snapshot.countrydCombined.contains("CN") {
                return LaunchNextAction(
                    summary: L("海外定位已就绪，仅残留旧的高德地图缓存；点下方免密码一键清理缓存后重开地图即可。", ja: "海外位置は設定済みで、古い中国マップのキャッシュのみ残っています。パスワード不要でキャッシュをリセットできます。", en: "Overseas location is ready—only stale China Maps cache remains. Reset the cache without a password and reopen Maps."),
                    buttonLabel: L("一键重置地图缓存", ja: "マップキャッシュをリセット", en: "Reset Maps Cache"),
                    destination: .builtInResetMapsCache,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            return LaunchNextAction(
                summary: L("免关 SIP！直接在本软件内一键定位到旧金山并锁定国家码，重启后去掉高德标解锁 3D 街景。", ja: "SIP 不要！サンフランシスコへ位置設定・国コードロックを行い、再起動後に 3D・Look Around を有効化します。", en: "No SIP changes needed. Set your location to San Francisco and lock the country code, then restart to unlock 3D maps and Look Around."),
                buttonLabel: L("一键切旧金山解锁地图", ja: "サンフランシスコ設定で解除", en: "Set San Francisco Location"),
                destination: .builtInLocation(preset: .sanFrancisco, switchRegionToUS: false),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        case "spot.step1":
            if !snapshot.countrydCombined.contains("CN"),
               (!snapshot.countrydCombined.isEmpty || snapshot.isLikelyNonChinaLocalEnvironment),
               (snapshot.systemRegionCode == "CN" || snapshot.systemRegionCode.isEmpty) {
                return LaunchNextAction(
                    summary: L("海外定位已就绪！免密码一键将系统地区切为美国（保留原界面语言），即可恢复海外搜索与天气。", ja: "位置設定は問題ありません！パスワード不要でシステム地域を US へ切り替え（表示言語維持）、海外検索と天気を復元します。", en: "Overseas location is ready. Switch the system region to US without a password (display language preserved) to restore global Spotlight and Weather."),
                    buttonLabel: L("一键切美区地区（保原语言）", ja: "地域を US に切替（言語維持）", en: "Switch Region to US (Keep Language)"),
                    destination: .builtInSwitchRegionToUS,
                    canRefreshPCC: false,
                    canCopyProxyAI: false
                )
            }
            return LaunchNextAction(
                summary: L("免关 SIP！直接在本软件内一键切到美区定位并同步地区（保留中文），重启恢复海外搜索与天气。", ja: "SIP 不要！米国位置ロックと地域切替（表示言語維持）を一括適用し、再起動後に海外検索・天気を復元します。", en: "No SIP changes needed. Set a US location and region (display language preserved), then restart to restore global Spotlight and Weather."),
                buttonLabel: L("一键切美区海外定位", ja: "米国位置＋地域 US に切替", en: "Set US Location & Region"),
                destination: .builtInLocation(preset: .applePark, switchRegionToUS: true),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        case "relay.step1":
            return LaunchNextAction(
                summary: L("主 iCloud 需为非云上贵州的外区 iCloud+ 账号，并在设置中打开「私密代理」。", ja: "メイン iCloud を海外 iCloud+ アカウントにし、設定で「プライベートリレー」をオンにしてください。", en: "Your primary iCloud account must be a non-mainland China iCloud+ account with Private Relay turned on in Settings."),
                buttonLabel: L("打开 Apple 账户设置", ja: "Apple Account 設定を開く", en: "Open Apple Account Settings"),
                destination: .settings(url: accountURL),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        case "media.step1":
            return LaunchNextAction(
                summary: L("在「媒体与购买项目」登录外区 Apple ID（无需退主 iCloud，注意勿频繁切 Apple Music 防 90 天限制）。", ja: "「メディアと購入」に海外 Apple Account でサインイン（メイン iCloud 維持・Apple Music の 90 日制限に注意）。", en: "Sign in to a non-China Apple Account under Media & Purchases (no need to sign out of primary iCloud; avoid frequent Apple Music switches due to the 90-day lock)."),
                buttonLabel: L("打开账户与媒体设置", ja: "アカウント・メディア設定を開く", en: "Open Account & Media Settings"),
                destination: .settings(url: accountURL),
                canRefreshPCC: false,
                canCopyProxyAI: false
            )

        default:
            let appLabel = snapshot.detectedProxyAppName.map { L("打开 \($0)", ja: "\($0) を開く", en: "Open \($0)") } ?? L("打开网络设置", ja: "ネットワーク設定を開く", en: "Open Network Settings")
            let summary: String
            if snapshot.probes.appleMITMDetected && step.id == "ai.step4" {
                summary = L("检测到代理正在解密 Apple 连接（旧版 wloc 残留），请先关闭 Apple MITM 再试。", ja: "プロキシが Apple 通信を復号しています（旧 wloc 残留）。先に Apple MITM をオフにしてください。", en: "Your proxy is decrypting Apple traffic (legacy wloc leftover). Turn off Apple MITM first and retry.")
            } else if snapshot.probes.proxyMode == .systemProxyOnly {
                summary = L("打开代理软件的「TUN / 增强模式」并选海外节点（Surge 顺便关掉「设为系统代理」）。", ja: "プロキシで「TUN / 拡張モード」をオンにして海外ノードを選択してください（Surge はシステムプロキシをオフ）。", en: "Enable TUN / Enhanced Mode in your proxy app and pick an overseas node (in Surge, also turn off Set as System Proxy).")
            } else if step.id == "gpt.step1" {
                summary = L("打开代理「TUN 模式」并切到美国 / 日本 / 新加坡节点（OpenAI 不支持香港出口）。", ja: "プロキシの「TUN モード」をオンにし、米国・日本・シンガポール等を選択してください（香港は OpenAI 非対応）。", en: "Enable TUN Mode in your proxy and switch to a US, Japan, or Singapore node (OpenAI doesn't support Hong Kong exits).")
            } else {
                summary = L("确保代理已开「TUN 模式」并选海外节点；规则模式不通可先切「全局」或点下方交给 AI 配好。", ja: "プロキシの「TUN モード」と海外ノードを確認してください。ルールモードで通らない場合は Global または下の AI 自動設定をお試しください。", en: "Make sure TUN Mode and an overseas node are active. If Rule mode fails, try Global or let AI configure it below.")
            }
            return LaunchNextAction(
                summary: summary,
                buttonLabel: appLabel,
                destination: .networkApp,
                canRefreshPCC: step.id == "ai.step4",
                canCopyProxyAI: true
            )
        }
    }

    var sanitizedReport: String {
        CompanionPromptGenerator.diagnosticReport(snapshot: snapshot, appVersion: appVersionString)
    }

    var cleanlinessReport: ProxyCleanlinessReport {
        ProxyCleanlinessEvaluator.evaluate(
            probes: snapshot.probes,
            countrydWiFi: snapshot.countrydWiFi,
            detectedProxyAppName: snapshot.detectedProxyAppName
        )
    }

    var sanitizedCleanlinessReport: String {
        CompanionPromptGenerator.proxyCleanlinessReport(snapshot: snapshot, appVersion: appVersionString)
    }

    var cleanlinessAIPrompt: String {
        CompanionPromptGenerator.aiCleanlinessOptimizePrompt(snapshot: snapshot, appVersion: appVersionString)
    }

    var shouldShowAppleCDNNotice: Bool {
        snapshot.probes.appleCDN.status.isSlowProxied
            || snapshot.appleCDNSpeedup.activeUAFDownloadCount > 0
            || snapshot.appleCDNSpeedup.hostsSpeedupActive
    }

    var appleCDNDirectRuleSnippet: String {
        L(
            """
            # Mac解锁助手 · Apple 模型 / 更新 CDN 直连国内满速规则（防 Apple 智能卡 13%）
            # 仅放行静态模型下载 CDN 直连国内，Apple 智能资格 / Siri / PCC / ChatGPT 仍走外区代理
            DOMAIN-SUFFIX,cdn-apple.com,DIRECT

            # 如使用 Clash Verge / Mihomo / OpenClash 且开启 fake-ip，请在 dns.fake-ip-filter 追加：
            # - '+.cdn-apple.com'
            """,
            ja: """
            # MacOverseas · Apple モデル / アップデート CDN 直結ルール（13% 停止対策）
            # 静的モデル配信 CDN のみ直結にし、Apple Intelligence 資格 / Siri / PCC / ChatGPT は海外プロキシを維持
            DOMAIN-SUFFIX,cdn-apple.com,DIRECT

            # Clash Verge / Mihomo / OpenClash で fake-ip を利用している場合は dns.fake-ip-filter に追加：
            # - '+.cdn-apple.com'
            """,
            en: """
            # MacOverseas · Direct rule for Apple model / update CDN (prevents Apple Intelligence stuck at 13%)
            # Only routes static model download CDN direct; keeps Apple Intelligence eligibility, Siri, PCC, and ChatGPT on overseas proxy
            DOMAIN-SUFFIX,cdn-apple.com,DIRECT

            # If using Clash Verge / Mihomo / OpenClash with fake-ip, also add to dns.fake-ip-filter:
            # - '+.cdn-apple.com'
            """
        )
    }

    // Manual export follows unfinished network steps only. AI handoff adds its own prerequisites.
    var pendingProxyScenarios: [ScenarioID] {
        pendingScenarios.filter { remainingSteps(for: $0).contains(where: \.relatedProxySection) }
    }

    private var relatedProxyScenarios: [ScenarioID] {
        var set = Set(pendingProxyScenarios)
        if set.contains(.chatgptExtension) { set.insert(.appleIntelligence) }
        if set.contains(.appleIntelligence) {
            set.insert(.intlMaps)
            if snapshot.supportsChatGPTExtensionOS && !snapshot.isEligibleForQwenBridgeUI {
                set.insert(.chatgptExtension)
            }
        }
        return ScenarioID.allCases.filter { set.contains($0) }
    }

    func buildAIHandoff(for target: ScenarioID?) -> String? {
        if let target {
            guard !remainingSteps(for: target).isEmpty else { return nil }
            return CompanionPromptGenerator.aiDoItAllPrompt(
                snapshot: snapshot,
                focusScenario: target,
                manualDoneIDs: manualConfirmed,
                appVersion: appVersionString
            )
        }
        let scenes = pendingScenarios
        guard !scenes.isEmpty else { return nil }
        if scenes.count == 1, let only = scenes.first {
            return CompanionPromptGenerator.aiDoItAllPrompt(
                snapshot: snapshot,
                focusScenario: only,
                manualDoneIDs: manualConfirmed,
                appVersion: appVersionString
            )
        }

        let listSep = AppLanguageManager.current == .en ? ", " : "、"
        let sceneNames = scenes.map(\.tileCaption).joined(separator: listSep)
        let taskBlocks = scenes.map { scene -> String in
            let stepsText = remainingSteps(for: scene).map { step -> String in
                let act = nextAction(for: step)
                let why = step.blockerReason ?? L("待确认", ja: "要確認", en: "Needs confirmation")
                var line = L(
                    "  - 第 \(step.number) 步（\(step.title)）：\(why)\n    做法：\(act.summary)",
                    ja: "  - ステップ \(step.number)（\(step.title)）：\(why)\n    手順：\(act.summary)",
                    en: "  - Step \(step.number) (\(step.title)): \(why)\n    Action: \(act.summary)"
                )
                switch act.destination {
                case .builtInLocation(let preset, let sw):
                    line += L(
                        "\n    提示：Mac解锁助手已内置定位引擎，点「\(act.buttonLabel)」即可完成（\(preset.displayName)\(sw ? " + 切 US 地区保中文" : "")）",
                        ja: "\n    ヒント：MacOverseas 内蔵ロケーションエンジンで「\(act.buttonLabel)」を押すだけで完了します（\(preset.displayName)\(sw ? " + 地域 US 切替・言語維持" : "")）",
                        en: "\n    Tip: MacOverseas includes a built-in location engine—click \"\(act.buttonLabel)\" (\(preset.displayName)\(sw ? " + switch region to US, keep language" : ""))"
                    )
                case .builtInSwitchRegionToUS:
                    line += L(
                        "\n    提示：海外定位已就绪，在 Mac解锁助手点「\(act.buttonLabel)」即可免密码切换 AppleLocale 为 US（保留中文界面）",
                        ja: "\n    ヒント：海外位置は設定済みです。MacOverseas で「\(act.buttonLabel)」を押すとパスワード不要で AppleLocale を US へ切り替えられます（表示言語維持）",
                        en: "\n    Tip: Overseas location is ready—click \"\(act.buttonLabel)\" in MacOverseas to switch AppleLocale to US without a password (display language preserved)"
                    )
                case .builtInRegionSpoofInstall, .builtInRecoveryGuide, .builtInRegionSpoofRefresh, .builtInRegionSpoofUnlockAndRefresh:
                    line += L(
                        "\n    提示：Mac解锁助手已内置 enableMacosAI（Apache-2.0），恢复模式放行后可直接在软件内一键安装",
                        ja: "\n    ヒント：MacOverseas は enableMacosAI（Apache-2.0）を内蔵しており、リカバリモード設定後にアプリ内からワンクリック導入できます",
                        en: "\n    Tip: MacOverseas bundles enableMacosAI (Apache-2.0); install it in one click after allowing extensions in Recovery Mode"
                    )
                case .copyBootArgsCleanup:
                    line += L(
                        "\n    提示：外版机型无需安装 kext，只需检查 `nvram boot-args` 移除 `amfi_get_out_of_my_way` 后重启",
                        ja: "\n    ヒント：海外モデルに kext は不要です。`nvram boot-args` から `amfi_get_out_of_my_way` を削除して再起動してください",
                        en: "\n    Tip: Overseas Macs don't need a kext—remove `amfi_get_out_of_my_way` from `nvram boot-args` and restart"
                    )
                case .settings(let url):
                    line += L("\n    系统设置：`open \"\(url)\"`", ja: "\n    システム設定：`open \"\(url)\"`", en: "\n    System Settings: `open \"\(url)\"`")
                case .builtInResetMapsCache, .networkApp:
                    break
                }
                return line
            }.joined(separator: "\n")
            return "- **\(scene.tileCaption)**\n\(stepsText)"
        }.joined(separator: "\n")

        let needsRegionSpoof = scenes.contains { scene in
            remainingSteps(for: scene).contains { $0.id == "ai.step1" } && snapshot.regionClass.isChinaMainland
        }
        let routeChoicePrefix = (needsRegionSpoof && shouldOfferAIRouteGuide)
            ? L(
                "【动手前先二选一确认】当前为 macOS 27.3+ 国行千问轨：如果用户只需给 Siri 换任意大模型（Claude / GPT / DeepSeek 等），**切勿带用户进恢复模式或改 SIP**，直接让用户在 Mac解锁助手首页点「Siri 使用任何模型」启用免 SIP 千问桥接即可（保留 iOS App）；仅当用户明确要全套海外版（含海外 Apple 智能 / 原生 ChatGPT / Apple News / 国际地图）时才继续下面恢复模式流程。",
                ja: "【実行前にまずルート確認】macOS 27.3+ 中国本土枠です。Siri のモデル切替（Claude / GPT / DeepSeek 等）だけが目的の場合、**リカバリや SIP 変更は不要**です（ホームの「Siri で任意モデル」から SIP 不要ブリッジを使用）。海外フル解除を希望する場合のみ以下の手順へ進んでください。",
                en: "[Confirm Route First] This is a macOS 27.3+ China Qwen-track Mac. If the user only wants Any AI for Siri (Claude / GPT / DeepSeek, etc.), **do NOT enter Recovery Mode or touch SIP**—direct them to the \"Any AI for Siri\" Zero-SIP Qwen Bridge tile instead (keeps iOS apps). Proceed with Recovery Mode below only if they explicitly want the full overseas unlock."
            ) + " "
            : ""
        let sipPolicy = needsRegionSpoof
            ? routeChoicePrefix + L(
                "涉及国行 CH/A 解锁 Apple 智能：Mac解锁助手已内置 `enableMacosAI`（`RegionSpoof.kext`，Apache-2.0）；只需带我在恢复模式放行第三方内核扩展 + `csrutil enable --without kext`，重启回桌面后直接在软件里点「一键安装国行区码解锁」即可（提前告知副作用：无法运行 iOS App，可随时在安全回退一键卸载）。",
                ja: "中国本土版 CH/A の Apple Intelligence 解除を含みます：MacOverseas に `enableMacosAI`（`RegionSpoof.kext`, Apache-2.0）が内蔵されています。リカバリモードでサードパーティ製カーネル拡張許可＋`csrutil enable --without kext` を行い、再起動後にアプリ内でワンクリック導入してください（副作用：iOS アプリが動作不可になりますが、いつでも復元可能です）。",
                en: "Includes Mainland China (CH/A) Apple Intelligence unlock: MacOverseas bundles `enableMacosAI` (`RegionSpoof.kext`, Apache-2.0). Guide me to allow third-party kernel extensions and run `csrutil enable --without kext` in Recovery Mode, then click \"Install Region Unlock\" in the app after rebooting (note: iOS apps won't run while active; removable anytime via Restore)."
            )
            : L(
                "本次待办全部属于免 SIP 场景：**全程不要关闭 SIP 或降低系统安全性！**",
                ja: "今回の対象はすべて SIP 無効化不要のシナリオです：**SIP を無効化したりセキュリティを下げたりしないでください！**",
                en: "All pending items work without disabling SIP: **do NOT disable SIP or lower system security!**"
            )

        let proxyScopes = relatedProxyScenarios
        let proxyDomainsNote: String
        if proxyScopes.isEmpty {
            proxyDomainsNote = ""
        } else {
            let active = Set(proxyScopes)
            let matchedSections = SharedRuleCatalog.sections.filter { !$0.scenarios.isDisjoint(with: active) }
            let proxyDomains = matchedSections.flatMap { sec in
                sec.rules.filter { $0.policy == nil }.map { "\($0.type),\($0.value)" }
            }
            let directDomains = matchedSections.flatMap { sec in
                sec.rules.filter { $0.policy == "DIRECT" }.map { "\($0.type),\($0.value),DIRECT" }
            }
            let directClause = directDomains.isEmpty
                ? ""
                : L(
                    "；同时将静态模型下载 CDN（\(directDomains.joined(separator: "、"))）置顶设为 **DIRECT 直连国内满速**（Mihomo `fake-ip-filter` 追加 `+.cdn-apple.com`），不要把 `cdn-apple.com` 走海外代理以防 Apple 智能下载卡 13%",
                    ja: "。同時に静的モデル配信 CDN（\(directDomains.joined(separator: "、"))）は最上部で **DIRECT** 維持（Mihomo `fake-ip-filter` に `+.cdn-apple.com` 追加）し、13% 停止防止のため `cdn-apple.com` をプロキシ経由にしないこと",
                    en: "; also pin the static model CDN (\(directDomains.joined(separator: ", "))) at the top as **DIRECT** (add `+.cdn-apple.com` to Mihomo `fake-ip-filter`) so Apple Intelligence downloads don't stall at 13%"
                )
            let needsProcs = active.contains(.appleIntelligence) || active.contains(.chatgptExtension)
            proxyDomainsNote = L(
                "\n- **代理分流合并一次改完**：自动查找我电脑上运行的 Clash Verge / FlClash / Surge / Shadowrocket 真实配置与真实节点分组名，**先备份原文件**，经我同意后把走海外代理的域名（\(proxyDomains.joined(separator: "、"))\(needsProcs ? " 及 assistantd/Siri/SiriPreferenceExtension 等 AI 进程" : "")）置顶\(directClause)，确认已开启 TUN/增强模式（Surge 只开增强模式、关闭系统代理），彻底关闭旧版 `wloc` 残留的 Apple MITM；Mihomo `fake-ip-filter` 请用 `+.` 前缀。",
                ja: "\n- **プロキシ設定を一括最適化**：動作中の Clash Verge / FlClash / Surge / Shadowrocket の実設定とグループ名を調べ、**元ファイルをバックアップ後**、承認を得て海外経由ドメイン（\(proxyDomains.joined(separator: "、"))\(needsProcs ? " および assistantd/Siri/SiriPreferenceExtension 等の AI プロセス" : "")）を先頭へ配置\(directClause)。TUN／拡張モード（Surge はシステムプロキシをオフ）と旧 `wloc` Apple MITM の無効化を確認し、Mihomo `fake-ip-filter` には `+.` プレフィックスを使ってください。",
                en: "\n- **Optimize proxy rules in one pass**: Locate my active Clash Verge / FlClash / Surge / Shadowrocket config and real proxy group names, **back up the original file first**, and after my approval pin the overseas domains (\(proxyDomains.joined(separator: ", "))\(needsProcs ? " plus AI processes such as assistantd/Siri/SiriPreferenceExtension" : "")) at the top\(directClause). Verify TUN / Enhanced Mode is on (in Surge, turn off System Proxy), disable any legacy `wloc` Apple MITM, and use the `+.` prefix in Mihomo `fake-ip-filter`."
            )
        }

        return L(
            """
            我想在这台 Mac 上把「**\(sceneNames)**」这 \(scenes.count) 项外区功能一次全部搞定，不想自己折腾术语和配置文件。请你作为运行在我这台 Mac 上的 AI 助手，**合并重复操作（一次定位、一次改代理即可同时解锁多项）**，一步步带我办完！

            ## 1. 待办清单（已完成的请直接跳过，不要重复折腾）
            \(taskBlocks)

            ## 2. 本机实时脱敏现状（不含坐标、IP、密码、本地路径或订阅链接）
            \(sanitizedReport)

            ## 3. 请按零门槛方式帮我完成
            - **先只读核查**：核实 `pep/gcc`、`scutil --proxy`、`countryd` 等真实现状再动手。
            - **SIP 策略**：\(sipPolicy)\(proxyDomainsNote)
            - **人机分工**：能你代劳的先备份并征得我同意再改；必须我本人点的（在软件内点一键按钮、输管理员密码、登录外区 ID、进恢复模式、重启 Mac），每次用 1-2 句大白话告诉我点哪里，等我回复「好了」再做下一步。
            - **安全红线**：严禁删除 `/var/db/mac-location-preferences-probe/` 下的原始备份；遇 Siri/PCC `32001` 限流立刻停手等待冷却；全部搞定后帮我只读验收并提醒我回到「Mac解锁助手」点刷新确认变绿！
            """,
            ja: """
            この Mac で「**\(sceneNames)**」の \(scenes.count) 項目をまとめて有効化したいのですが、専門用語や手動設定は避けたいです。この Mac 上の AI アシスタントとして、**重複作業をまとめて（1回の位置設定・1回のプロキシ編集で同時対応）**、一つずつ分かりやすく案内してください！

            ## 1. 未完了リスト（完了項目はスキップしてください）
            \(taskBlocks)

            ## 2. この Mac の匿名化診断レポート（座標・実IP・パスワード・購読URLなし）
            \(sanitizedReport)

            ## 3. 進行ルール
            - **まず読み取り専用確認**：`pep/gcc`、`scutil --proxy`、`countryd` の実状態を確認してから作業開始。
            - **SIP 方針**：\(sipPolicy)\(proxyDomainsNote)
            - **役割分担**：AI で自動化できる部分はバックアップ＋承認後に実施し、手動操作が必要な場面（ボタン押下・管理者パスワード・海外 Apple Account・リカバリ・再起動）は短い日本語 1〜2 文で案内し、私が「できた」と返してから次へ進んでください。
            - **安全ルール**：`/var/db/mac-location-preferences-probe/` のオリジナルバックアップは絶対削除しないこと。Siri/PCC の `32001` 制限時は待機すること。完了後は読み取り専用検証を行い、「MacOverseas」の再診断で緑になることを確認させてください！
            """,
            en: """
            I want to set up **\(sceneNames)** (\(scenes.count) features) on this Mac in one go without wrestling with jargon or config files. As the AI assistant running on this Mac, **combine overlapping steps (one location update and one proxy edit to cover everything)** and walk me through it step by step!

            ## 1. Pending Checklist (skip anything already completed)
            \(taskBlocks)

            ## 2. Live Sanitized Diagnostics (no coordinates, real IP, passwords, local paths, or subscription URLs)
            \(sanitizedReport)

            ## 3. How to Help
            - **Read-only check first**: Verify real `pep/gcc`, `scutil --proxy`, and `countryd` state before making changes.
            - **SIP policy**: \(sipPolicy)\(proxyDomainsNote)
            - **Division of work**: Back up files and ask my approval before editing anything you can automate; for manual actions (clicking app buttons, entering admin password, signing into a non-China Apple Account, Recovery Mode, restarting), give me 1–2 plain sentences at a time and wait until I reply "done".
            - **Safety rules**: Never delete the original backup under `/var/db/mac-location-preferences-probe/`. If Siri/PCC hits `32001` rate limiting, stop and wait for cooldown. When finished, run a read-only check and remind me to click Refresh in MacOverseas to confirm everything is green!
            """
        )
    }

    /// Concise URL-safe prompt preserving every pending blocker and core telemetry for deep-link prefill.
    func buildCompactAIHandoff(for target: ScenarioID?) -> String {
        let scenes: [ScenarioID]
        if let target {
            scenes = [target]
        } else {
            scenes = pendingScenarios
        }
        let listSep = AppLanguageManager.current == .en ? ", " : "、"
        let names = scenes.map(\.tileCaption).joined(separator: listSep)
        let todoLines = scenes.flatMap { scene -> [String] in
            let steps = remainingSteps(for: scene)
            if steps.isEmpty {
                return [L("- \(scene.tileCaption)：自动体检全绿，但实际使用异常，请帮忙深查", ja: "- \(scene.tileCaption)：自動診断は正常ですが実利用時に異常が出るため調査をお願いします", en: "- \(scene.tileCaption): Diagnostics look green, but it isn't working in practice—please investigate")]
            }
            return steps.map { step in
                let why = step.blockerReason ?? L("待确认", ja: "要確認", en: "Needs confirmation")
                return L("- \(scene.tileCaption) 第\(step.number)步(\(step.title))：\(why)", ja: "- \(scene.tileCaption) ステップ\(step.number)(\(step.title))：\(why)", en: "- \(scene.tileCaption) Step \(step.number) (\(step.title)): \(why)")
            }
        }.joined(separator: "\n")

        let s = snapshot
        let p = s.probes
        let comb = s.countrydCombined.isEmpty ? "none" : s.countrydCombined.joined(separator: ",")
        let bridgeReminder = (shouldOfferAIRouteGuide && scenes.contains { $0 == .appleIntelligence || $0 == .chatgptExtension })
            ? L(
                "27.3+ 国行若只需 Siri 换任意模型，先引导用软件内「Siri 使用任何模型」免 SIP 桥接，切勿带我关 SIP；",
                ja: "27.3+ 中国本土版で Siri モデル切替だけが目的なら SIP 不要ブリッジを案内し、SIP 変更はしないでください。",
                en: "On macOS 27.3+ China, confirm first: if I only want Any AI for Siri, use the in-app Zero-SIP bridge instead of disabling SIP. "
            )
            : ""
        return L(
            """
            帮我在这台 Mac 上搞定「\(names)」（跳过已完成项，改前先备份并征得我同意，严禁删 /var/db/mac-location-preferences-probe/）：
            \(todoLines)

            本机脱敏现状：
            - 机型/区码：\(s.hardwareModel) | \(s.regionClass.shortBadge) | SIP kext放行=\(s.sip.kextSigningDisabled) | RegionSpoof=\(s.hasRegionSpoofKext) | AMFI绕过=\(s.amfiBypassDetected)
            - 网络：\(p.proxyMode.shortLabel) | 客户端=\(s.detectedProxyAppName ?? "未知") | pep/gcc=\(p.pepGcc ?? "fail") | MITM=\(p.appleMITMDetected) | Siri=\(p.siri.reportCode) | PCC=\(p.pccRelay.reportCode) | ChatGPT=\(p.chatgpt.reportCode) | 模型CDN=\(p.appleCDN.status.shortText)
            - 地区/定位：AppleLocale=\(s.localeIdentifier) | countryd=\(comb)(\(s.countrydLocked ? "锁" : "未锁")) | 地图源=\(s.tileGroupStatus.label)
            - 说明：\(bridgeReminder)Mac解锁助手已内置定位引擎与国行 enableMacosAI 解锁；如需改代理请先查真实配置与分组名再置顶规则，每步用大白话告诉我点哪里。
            """,
            ja: """
            この Mac で「\(names)」を設定したいです（完了項目はスキップ、変更前にバックアップと承認必須、/var/db/mac-location-preferences-probe/ は削除厳禁）：
            \(todoLines)

            匿名化診断サマリー：
            - 機種/地域：\(s.hardwareModel) | \(s.regionClass.shortBadge) | SIP kext許可=\(s.sip.kextSigningDisabled) | RegionSpoof=\(s.hasRegionSpoofKext) | AMFI回避=\(s.amfiBypassDetected)
            - 回線：\(p.proxyMode.shortLabel) | クライアント=\(s.detectedProxyAppName ?? "不明") | pep/gcc=\(p.pepGcc ?? "fail") | MITM=\(p.appleMITMDetected) | Siri=\(p.siri.reportCode) | PCC=\(p.pccRelay.reportCode) | ChatGPT=\(p.chatgpt.reportCode) | CDN=\(p.appleCDN.status.shortText)
            - 地域/位置：AppleLocale=\(s.localeIdentifier) | countryd=\(comb)(\(s.countrydLocked ? "ロック済" : "未ロック")) | マップ=\(s.tileGroupStatus.label)
            - 補足：\(bridgeReminder)MacOverseas は位置エンジンと enableMacosAI を内蔵しています。プロキシ編集時は実設定とグループ名を確認し、手順は短い日本語で案内してください。
            """,
            en: """
            Help me set up "\(names)" on this Mac (skip completed items, back up and ask approval before changes, never delete /var/db/mac-location-preferences-probe/):
            \(todoLines)

            Sanitized summary:
            - Model/Region: \(s.hardwareModel) | \(s.regionClass.shortBadge) | SIP kextAllowed=\(s.sip.kextSigningDisabled) | RegionSpoof=\(s.hasRegionSpoofKext) | AMFIBypass=\(s.amfiBypassDetected)
            - Network: \(p.proxyMode.shortLabel) | Client=\(s.detectedProxyAppName ?? "unknown") | pep/gcc=\(p.pepGcc ?? "fail") | MITM=\(p.appleMITMDetected) | Siri=\(p.siri.reportCode) | PCC=\(p.pccRelay.reportCode) | ChatGPT=\(p.chatgpt.reportCode) | CDN=\(p.appleCDN.status.shortText)
            - Locale/Location: \(s.localeIdentifier) | countryd=\(comb)(\(s.countrydLocked ? "locked" : "unlocked")) | Maps=\(s.tileGroupStatus.label)
            - Note: \(bridgeReminder)MacOverseas bundles a built-in location engine and enableMacosAI. Check actual proxy configs and group names before pinning rules, and guide me in plain English one step at a time.
            """
        )
    }
}

// MARK: - Organic Star Guidance State Machine

enum StarPromptContext: Equatable {
    case aiUnlocked
    case allUnlocked
    case manualSupport
}

enum GitHubConnectivityStatus: Equatable {
    case checking
    case reachable(latencyMs: Int, stars: Int?)
    case unreachable(detail: String)

    func badgeText(cachedStars: Int?) -> String {
        let stars = { () -> Int? in
            if case .reachable(_, let s) = self, let s, s > 0 { return s }
            return (cachedStars ?? 0) > 0 ? cachedStars : nil
        }()
        let starSuffix = stars.map { " · \($0) Stars" } ?? ""
        switch self {
        case .checking:
            return L("正在检测 GitHub 连通性…", ja: "GitHub 接続を確認中…", en: "Checking GitHub connectivity…")
        case .reachable(let ms, _):
            return L("GitHub 连通正常（\(ms)ms）· yushu-ing/MacOverseas\(starSuffix)", ja: "GitHub 接続OK（\(ms)ms）· yushu-ing/MacOverseas\(starSuffix)", en: "GitHub Reachable (\(ms)ms) · yushu-ing/MacOverseas\(starSuffix)")
        case .unreachable:
            return L("暂无法连上 GitHub · 请先开启海外代理", ja: "GitHub へ接続できません · 海外プロキシをオンにしてください", en: "Can't reach GitHub · Enable overseas proxy")
        }
    }
}

struct StarPromptFlags: Equatable {
    var hasStarred: Bool
    var seenAIPending: Bool
    var seenAnyPending: Bool
    var promptedAIUnlocked: Bool
    var promptedAllUnlocked: Bool

    static let empty = StarPromptFlags(
        hasStarred: false,
        seenAIPending: false,
        seenAnyPending: false,
        promptedAIUnlocked: false,
        promptedAllUnlocked: false
    )
}

enum StarPromptCoordinator {
    /// Evaluates one-time unlock celebration Star prompts while persisting cross-reboot pending state.
    /// Guarantees:
    /// 1. Silent forever once user has starred.
    /// 2. Each milestone fires at most once per machine.
    /// 3. Never double-prompts if AI unlock and all-unlocked happen on the same transition.
    /// 4. Only celebrates genuine pending -> available transitions (in-session or across Mac reboot).
    static func evaluateUnlockMilestone(
        previous: LaunchpadState?,
        current: LaunchpadState,
        flags: StarPromptFlags
    ) -> (prompt: StarPromptContext?, updatedFlags: StarPromptFlags) {
        var next = flags
        let aiStatus = current.status(for: .appleIntelligence)
        let aiNowReady = (aiStatus == .available)
        let aiNowPending: Bool
        switch aiStatus {
        case .remaining, .overseasRemaining, .confirm: aiNowPending = true
        default: aiNowPending = false
        }
        let allNowReady = current.pendingScenarios.isEmpty
        let anyNowPending = !allNowReady

        let aiWasPending: Bool = {
            if flags.seenAIPending { return true }
            guard let prev = previous else { return false }
            switch prev.status(for: .appleIntelligence) {
            case .remaining, .overseasRemaining, .confirm: return true
            default: return false
            }
        }()
        let anyWasPending: Bool = {
            if flags.seenAnyPending { return true }
            guard let prev = previous else { return false }
            return !prev.pendingScenarios.isEmpty
        }()

        if aiNowPending { next.seenAIPending = true }
        if anyNowPending { next.seenAnyPending = true }

        guard !flags.hasStarred else { return (nil, next) }

        if allNowReady && anyWasPending && !flags.promptedAllUnlocked {
            next.promptedAllUnlocked = true
            if aiNowReady { next.promptedAIUnlocked = true }
            return (.allUnlocked, next)
        }

        if aiNowReady && aiWasPending && !flags.promptedAIUnlocked {
            next.promptedAIUnlocked = true
            return (.aiUnlocked, next)
        }

        return (nil, next)
    }
}
