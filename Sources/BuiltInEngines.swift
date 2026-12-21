import CryptoKit
import Foundation

struct BuiltInError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

// MARK: - Built-In Locale Switcher & GeoServices Cache Cleaner (Zero sudo)

enum BuiltInLocaleHelper {
    private static let backupKey = "originalAppleLocaleBackup"
    private static let absentSentinel = "__MACOVERSEAS_LOCALE_ABSENT__"

    static func targetLocale(currentLocale: String, targetRegion: String) -> String {
        let region = targetRegion.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard region.count == 2 else { return currentLocale }
        let atParts = currentLocale.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false)
        let base = atParts.first.map(String.init) ?? currentLocale
        // Strip ICU region-override modifiers (`rg=jpzzzz`, `sd=jp13`) that take precedence over
        // the base `_US` region subtag in Foundation's `Locale.region` on macOS 14+, while keeping
        // harmless user preferences such as `calendar=japanese`, `numbers=latn`, or `hours=h24`.
        let suffix: String = {
            guard atParts.count > 1 else { return "" }
            let kept = atParts[1]
                .split(separator: ";")
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { item in
                    guard !item.isEmpty else { return false }
                    let key = item.split(separator: "=", maxSplits: 1).first?.lowercased() ?? ""
                    return key != "rg" && key != "sd"
                }
            return kept.isEmpty ? "" : "@" + kept.joined(separator: ";")
        }()
        // Preserve script subtags like "zh_Hans_CN" -> "zh_Hans_US" and "zh-Hans_CN" -> "zh-Hans_US"
        // by stripping only the trailing region subtag after the last "_" (2 ASCII letters or 3 digits).
        let langPart: String
        if let lastUnderscore = base.lastIndex(of: "_") {
            let prefix = String(base[..<lastUnderscore])
            let tail = String(base[base.index(after: lastUnderscore)...])
            let isRegionTail = (tail.count == 2 && tail.unicodeScalars.allSatisfy { ($0.value >= 65 && $0.value <= 90) || ($0.value >= 97 && $0.value <= 122) })
                || (tail.count == 3 && tail.unicodeScalars.allSatisfy { $0.value >= 48 && $0.value <= 57 })
            if !prefix.isEmpty && isRegionTail {
                langPart = prefix
            } else {
                langPart = base.isEmpty ? "zh-Hans" : base
            }
        } else {
            langPart = base.isEmpty ? "zh-Hans" : base
        }
        return "\(langPart)_\(region)\(suffix)"
    }

    private static func explicitGlobalAppleLocale() -> String? {
        guard let global = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleLocale"] as? String,
              !global.isEmpty else {
            return nil
        }
        return global
    }

    static func hasBackedUpLocale(defaults: UserDefaults = .standard) -> Bool {
        guard let saved = defaults.string(forKey: backupKey) else { return false }
        return !saved.isEmpty
    }

    static func backedUpLocaleDisplay(defaults: UserDefaults = .standard) -> String? {
        guard let saved = defaults.string(forKey: backupKey), !saved.isEmpty else { return nil }
        return saved == absentSentinel ? L("系统默认", ja: "システム既定", en: "System Default") : saved
    }

    static func switchRegion(to regionCode: String, defaults: UserDefaults = .standard) -> (previous: String, updated: String, verified: Bool) {
        let region = regionCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let explicit = explicitGlobalAppleLocale()
        let current = explicit ?? Locale.current.identifier
        if defaults.string(forKey: backupKey)?.isEmpty != false {
            defaults.set(explicit ?? absentSentinel, forKey: backupKey)
        }
        let target = targetLocale(currentLocale: current, targetRegion: region)
        CFPreferencesSetValue("AppleLocale" as CFString, target as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        let readBack = explicitGlobalAppleLocale() ?? target
        let verified = CompanionParsers.extractRegionCode(from: readBack) == region
        return (current, readBack, verified)
    }

    @discardableResult
    static func restoreIfBackedUp(defaults: UserDefaults = .standard) -> String? {
        guard let saved = defaults.string(forKey: backupKey), !saved.isEmpty else { return nil }
        if saved == absentSentinel {
            CFPreferencesSetValue("AppleLocale" as CFString, nil, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        } else {
            CFPreferencesSetValue("AppleLocale" as CFString, saved as CFString, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        defaults.removeObject(forKey: backupKey)
        return saved == absentSentinel ? L("系统默认", ja: "システム既定", en: "System Default") : saved
    }

    /// Clears user-level GeoServices caches & restarts Maps/geod (zero sudo).
    static func resetGeoServicesCaches() {
        for procName in ["Maps", "geod"] {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
            p.arguments = [procName]
            p.standardOutput = Pipe()
            p.standardError = Pipe()
            try? p.run()
            p.waitUntilExit()
        }
        let fm = FileManager.default
        let cacheDir = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Caches/GeoServices")
        if let entries = try? fm.contentsOfDirectory(atPath: cacheDir) {
            for name in entries {
                let full = (cacheDir as NSString).appendingPathComponent(name)
                try? fm.removeItem(atPath: full)
            }
        }
    }
}

// MARK: - Built-In Privileged Location & Country Engine (Shares MacGPS Backup Schema)

enum BuiltInLocationPreset: String, Equatable {
    case applePark = "apple-park"
    case sanFrancisco = "san-francisco"
    case tokyo = "tokyo"
    case london = "london"

    var coordinates: (lat: Double, lon: Double) {
        switch self {
        case .applePark: return (37.335556, -122.009167)
        case .sanFrancisco: return (37.774929, -122.419416)
        case .tokyo: return (35.681236, 139.767125)
        case .london: return (51.507351, -0.127758)
        }
    }

    var countryCode: String {
        switch self {
        case .applePark, .sanFrancisco: return "US"
        case .tokyo: return "JP"
        case .london: return "GB"
        }
    }

    var displayName: String {
        switch self {
        case .applePark: return L("美国 · Apple Park", ja: "米国・Apple Park", en: "US · Apple Park")
        case .sanFrancisco: return L("美国 · 旧金山", ja: "米国・サンフランシスコ", en: "US · San Francisco")
        case .tokyo: return L("日本 · 东京", ja: "日本・東京", en: "Japan · Tokyo")
        case .london: return L("英国 · 伦敦", ja: "英国・ロンドン", en: "UK · London")
        }
    }
}

enum BuiltInLocationOutcome: Equatable {
    case applied(detail: String)
    case restored(detail: String)
    case partialWarning(title: String, detail: String)
    case cancelled
    case failed(String)
}

enum BuiltInLocationRunner {
    private static let stageAndRun = #"""
    set -eu
    umask 077
    source=$1; hash=$2; length=$3; parent=$4; shift 4
    dir=$(/usr/bin/mktemp -d "$parent/MacLocation.XXXXXXXX")
    target="$dir/helper"
    trap '/bin/rm -f "$target"; /bin/rmdir "$dir"' EXIT
    /usr/bin/head -c "$((length + 1))" "$source" > "$target"
    actual=$(/usr/bin/shasum -a 256 < "$target")
    if [ "${actual%% *}" != "$hash" ]; then
      echo '内置定位组件完整性校验失败；未执行任何修改。' >&2
      exit 1
    fi
    /bin/chmod 500 "$target"
    if ! /usr/bin/codesign --verify --strict --all-architectures "$target"; then
      echo '内置定位组件签名无效；未执行任何修改。' >&2
      exit 1
    fi
    "$target" "$@"
    """#

    static let authorizationScript = #"""
    on run argv
        set promptText to item 1 of argv
        set cmd to "/usr/bin/env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME=/var/root LC_ALL=C /bin/sh -c"
        repeat with i from 2 to count of argv
            set cmd to cmd & " " & quoted form of (item i of argv)
        end repeat
        return do shell script cmd with prompt promptText with administrator privileges
    end run
    """#

    static func cleanOSAScriptError(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = text.range(of: #"^\d+:\d+:\s*execution error:\s*"#, options: .regularExpression) {
            text.removeSubrange(range)
        }
        if let range = text.range(of: #"\s*\(-?\d+\)$"#, options: .regularExpression) {
            text.removeSubrange(range)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isUserCancelled(_ raw: String) -> Bool {
        raw.contains("-128")
            || raw.localizedCaseInsensitiveContains("User canceled")
            || raw.contains("用户已取消")
            || raw.contains("ユーザーによってキャンセルされました")
    }

    static func sha256Hex(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func parseApplyOutput(
        _ output: String,
        preset: BuiltInLocationPreset,
        localeNote: String
    ) -> BuiltInLocationOutcome {
        let tokens = output
            .split(separator: "|")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        if let ccErr = tokens.first(where: { $0.hasPrefix("country_error:") }) {
            let errText = String(ccErr.dropFirst("country_error:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            return .partialWarning(
                title: L("定位已写入，但国家码锁定失败", ja: "位置は適用済みですが国コードのロックに失敗しました", en: "Location Applied, Country Code Lock Failed"),
                detail: L("已定位至\(preset.displayName)\(localeNote)，但 countryd 国家码未能锁定：\(errText)。", ja: "\(preset.displayName) へ設定しました\(localeNote)が、countryd 国コードのロックに失敗しました：\(errText)。", en: "Location set to \(preset.displayName)\(localeNote), but locking the countryd country code failed: \(errText).")
            )
        }
        if tokens.contains(where: { $0.hasPrefix("country_applied:") }) {
            return .applied(detail: L("已定位至\(preset.displayName)并已锁定国家码 \(preset.countryCode)\(localeNote)。请重启 Mac 生效！", ja: "\(preset.displayName) へ設定し、国コード \(preset.countryCode) をロックしました\(localeNote)。Mac を再起動して反映してください！", en: "Location set to \(preset.displayName) with country code \(preset.countryCode) locked\(localeNote). Restart your Mac to apply."))
        }
        if tokens.contains("country_skipped_missing") {
            return .partialWarning(
                title: L("定位已应用（countryd 缓存暂未生成）", ja: "位置を適用しました（countryd キャッシュ未生成）", en: "Location Applied (countryd Cache Not Ready)"),
                detail: L("已定位至\(preset.displayName)\(localeNote)；系统尚未生成 countryCodeCache.plist，重启后如仍受国内 Wi-Fi 干扰请再点一次锁定。", ja: "\(preset.displayName) へ設定しました\(localeNote)。countryCodeCache.plist がまだ生成されていないため、再起動後に Wi-Fi の影響を受ける場合はもう一度ロックしてください。", en: "Location set to \(preset.displayName)\(localeNote). macOS hasn't created countryCodeCache.plist yet; if nearby Wi-Fi interferes after restart, lock it again.")
            )
        }
        return .applied(detail: L("已定位至\(preset.displayName)\(localeNote)。请重启 Mac 生效！", ja: "\(preset.displayName) へ設定しました\(localeNote)。Mac を再起動して反映してください！", en: "Location set to \(preset.displayName)\(localeNote). Restart your Mac to apply."))
    }

    static func parseRestoreOutput(_ output: String, localeNote: String) -> BuiltInLocationOutcome {
        let tokens = output
            .split(separator: "|")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let locErr = tokens.first(where: { $0.hasPrefix("location_error:") })
            .map { String($0.dropFirst("location_error:".count)).trimmingCharacters(in: .whitespacesAndNewlines) }
        let ccErr = tokens.first(where: { $0.hasPrefix("country_error:") })
            .map { String($0.dropFirst("country_error:".count)).trimmingCharacters(in: .whitespacesAndNewlines) }
        let ccRestored = tokens.contains("country_restored")
        let locRestored = tokens.contains("restored")
        let locNothing = tokens.contains("nothing")

        if let locErr {
            let suffix = ccRestored
                ? L("国家码锁定已解除，但系统定位未能还原：\(locErr)", ja: "国コードのロックは解除されましたが、位置情報の復元に失敗しました：\(locErr)", en: "Country code lock was removed, but system location could not be restored: \(locErr)")
                : L("系统定位未能还原：\(locErr)", ja: "位置情報の復元に失敗しました：\(locErr)", en: "Could not restore system location: \(locErr)")
            return .partialWarning(title: L("部分恢复失败（请勿直接升级系统）", ja: "一部の復元に失敗（OS 更新前に確認してください）", en: "Partial Restore Failed (Check Before macOS Update)"), detail: suffix)
        }
        if let ccErr {
            let prefix = locRestored ? L("模拟定位已还原\(localeNote)，但", ja: "位置設定は復元されました\(localeNote)が、", en: "Simulated location restored\(localeNote), but ") : L("未能解除", ja: "解除できませんでした：", en: "")
            return .partialWarning(
                title: L("国家码解锁失败（升级系统前请处理）", ja: "国コードのロック解除に失敗（OS 更新前に解消してください）", en: "Country Code Unlock Failed (Fix Before macOS Update)"),
                detail: L("\(prefix) countryd 国家码恢复失败：\(ccErr)", ja: "\(prefix)countryd 国コードの復元に失敗しました：\(ccErr)", en: "\(prefix)countryd country code could not be restored: \(ccErr)")
            )
        }
        if locNothing && !ccRestored && localeNote.isEmpty {
            return .restored(detail: L("未检测到本工具写入的模拟定位或国家码锁定备份，无需还原（如曾由其他工具锁定，请用原工具恢复）。", ja: "本ツールによる位置設定や国コードロックのバックアップは検出されませんでした（他ツールでロックした場合は元のツールで復元してください）。", en: "No location or country code backup created by MacOverseas was found (if locked by another tool, restore using that tool)."))
        }
        return .restored(detail: L("已还原定位配置与国家码锁定\(localeNote)并清理地图缓存。重启 Mac 后完全恢复默认。", ja: "位置設定・国コードロックを復元し\(localeNote)、マップキャッシュを削除しました。Mac を再起動すると完全に初期状態へ戻ります。", en: "Location settings and country code lock restored\(localeNote), and Maps cache cleared. Restart your Mac to fully restore defaults."))
    }

    static func apply(preset: BuiltInLocationPreset, switchRegionToUS: Bool, defaults: UserDefaults = .standard) -> BuiltInLocationOutcome {
        do {
            let (lat, lon) = preset.coordinates
            let (code, output) = try executeHelper(args: ["apply", String(lat), String(lon), "--country", preset.countryCode])
            if code != 0 {
                if isUserCancelled(output) { return .cancelled }
                return .failed(cleanOSAScriptError(output))
            }
            BuiltInLocaleHelper.resetGeoServicesCaches()
            var localeNote = ""
            if switchRegionToUS {
                let res = BuiltInLocaleHelper.switchRegion(to: "US", defaults: defaults)
                localeNote = res.verified
                    ? L("，系统地区已切换为 \(res.updated)（保留原语言）", ja: "。システム地域を \(res.updated) へ切替済み（表示言語は維持）", en: ", system region switched to \(res.updated) (language preserved)")
                    : L("，但系统地区校验未生效（当前仍为 \(res.updated)，请在系统设置手动切为美国）", ja: "（ただしシステム地域の反映確認に失敗：\(res.updated)。システム設定から米国へ手動切替してください）", en: " (system region check failed: still \(res.updated); switch to United States in System Settings)")
            }
            return parseApplyOutput(output, preset: preset, localeNote: localeNote)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    static func restore(defaults: UserDefaults = .standard) -> BuiltInLocationOutcome {
        do {
            let (code, output) = try executeHelper(args: ["restore"])
            if code != 0 {
                if isUserCancelled(output) { return .cancelled }
                return .failed(cleanOSAScriptError(output))
            }
            let hasLocationError = output.contains("location_error:")
            let restoredLocale = hasLocationError ? nil : BuiltInLocaleHelper.restoreIfBackedUp(defaults: defaults)
            BuiltInLocaleHelper.resetGeoServicesCaches()
            let localeNote = restoredLocale.map { L("，系统地区已还原（\($0)）", ja: "・システム地域も復元済み（\($0)）", en: ", system region restored (\($0))") } ?? ""
            return parseRestoreOutput(output, localeNote: localeNote)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private static func executeHelper(args: [String]) throws -> (Int32, String) {
        let helperURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/MacLocationHelper")
        guard let handle = try? FileHandle(forReadingFrom: helperURL) else {
            throw BuiltInError(L("应用缺少内置定位组件，请重新获取完整应用。", ja: "内蔵ロケーションコンポーネントが見つかりません。アプリを再ダウンロードしてください。", en: "Built-in location component is missing. Please re-download MacOverseas."))
        }
        defer { try? handle.close() }
        let bytes = try handle.read(upToCount: expectedLocationHelperSize + 1) ?? Data()
        guard bytes.count == expectedLocationHelperSize,
              sha256Hex(of: bytes) == expectedLocationHelperSHA256 else {
            throw BuiltInError(L("内置定位组件完整性校验失败，未执行任何修改。", ja: "内蔵ロケーションコンポーネントの整合性検証に失敗したため中止しました。", en: "Built-in location component integrity check failed. No changes were made."))
        }
        let tempCopy = FileManager.default.temporaryDirectory.appendingPathComponent("MacOverseasLoc-" + UUID().uuidString)
        try bytes.write(to: tempCopy, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: tempCopy) }

        let promptText = (args.first == "restore")
            ? L("Mac解锁助手需要管理员权限以安全还原系统定位与国家码锁定备份。", ja: "MacOverseas はシステムの位置設定と国コードロックのバックアップを安全に復元するため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to safely restore your system location and country code backup.")
            : L("Mac解锁助手需要管理员权限以写入海外定位并锁定国家码缓存（已自动备份原配置）。", ja: "MacOverseas は海外位置情報の適用と国コードキャッシュのロックを行うため管理者権限を必要とします（元の設定は自動バックアップされます）。", en: "MacOverseas needs administrator privileges to apply an overseas location and lock the country code cache (original settings are backed up automatically).")
        let proc = Process()
        let pipe = Pipe()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = [
            "-e", authorizationScript, "--", promptText, stageAndRun, "MacOverseasLoc",
            tempCopy.path, expectedLocationHelperSHA256, String(expectedLocationHelperSize), "/private/var/db",
        ] + args
        proc.standardOutput = pipe
        proc.standardError = pipe
        try proc.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        return (proc.terminationStatus, String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

// MARK: - Built-In RegionSpoof (enableMacosAI, Apache-2.0) Engine

enum RegionSpoofCommand: String, Equatable {
    case install
    case refresh
    case unlockAndRefresh
    case uninstall
    case status
    case pcc

    var scriptArguments: [String] {
        switch self {
        case .install: return []
        case .refresh: return ["refresh"]
        case .unlockAndRefresh: return ["unlock-refresh"]
        case .uninstall: return ["uninstall"]
        case .status: return ["status"]
        case .pcc: return ["pcc"]
        }
    }
}

enum RegionSpoofOutcome: Equatable {
    case succeeded(summary: String, log: String)
    case needsPrivacyApproval(summary: String, log: String)
    case needsRecoveryMode(summary: String, log: String)
    case needsReboot(summary: String, log: String)
    case needsEligibilityUnlock(summary: String, lockedFiles: [String], hasSystemImmutable: Bool, log: String)
    case cancelled
    case failed(message: String, log: String)
}

enum RegionSpoofParser {
    static func stripANSI(_ raw: String) -> String {
        raw.replacingOccurrences(of: #"\u{001B}\[[0-9;]*[A-Za-z]"#, with: "", options: .regularExpression)
    }

    static func extractLockedEligibilityFiles(from log: String) -> (paths: [String], hasSystemImmutable: Bool) {
        var paths: [String] = []
        var hasSchg = false
        for rawLine in log.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            // Skip attempt-announcement lines so partial unlock failures only report files still locked.
            if line.contains("解除旧方案只读锁") || line.contains("检测到系统不可变锁") {
                continue
            }
            guard let range = line.range(of: #"/private/var/db/(?:eligibilityd|os_eligibility)/[^\s(:]+"#, options: .regularExpression) else {
                continue
            }
            let path = String(line[range])
            if line.contains("uchg") || line.contains("schg") {
                if !paths.contains(path) {
                    paths.append(path)
                }
                if line.contains("schg") {
                    hasSchg = true
                }
            }
        }
        return (paths, hasSchg)
    }

    static func classify(command: RegionSpoofCommand, exitCode: Int32, rawOutput: String) -> RegionSpoofOutcome {
        if exitCode != 0 && BuiltInLocationRunner.isUserCancelled(rawOutput) {
            return .cancelled
        }
        let log = stripANSI(rawOutput).trimmingCharacters(in: .whitespacesAndNewlines)

        if command == .uninstall {
            if exitCode == 0 || log.contains("已移除 kext") {
                return .needsReboot(
                    summary: L(
                        "已卸载国行区码伪装扩展（RegionSpoof）。重启 Mac 后即恢复原厂出厂区码；如需恢复最高系统安全性，可在恢复模式「启动安全性实用工具」切回「完整安全性」并运行 csrutil enable。",
                        ja: "地域コード偽装拡張（RegionSpoof）をアンインストールしました。Mac の再起動後に工場出荷時の地域コードへ戻ります。最高セキュリティへ戻す場合はリカバリモードの「起動セキュリティユーティリティ」で「完全なセキュリティ」へ戻し csrutil enable を実行してください。",
                        en: "RegionSpoof has been uninstalled. Restart your Mac to restore the factory region code. To restore maximum security, switch back to Full Security in Startup Security Utility in Recovery Mode and run csrutil enable."
                    ),
                    log: log
                )
            }
            return .failed(message: BuiltInLocationRunner.cleanOSAScriptError(log), log: log)
        }

        if log.contains("FAILED: eligibility files are locked")
            || log.contains("资格文件被 uchg/schg 锁定")
            || log.contains("无法解除 schg 锁")
            || log.contains("解除 uchg 锁失败")
            || log.contains("仍有资格文件处于锁定状态")
        {
            let extracted = extractLockedEligibilityFiles(from: log)
            let lockedCount = max(1, extracted.paths.count)
            let filesListText: String = {
                if extracted.paths.isEmpty {
                    return "/private/var/db/eligibilityd/eligibility.plist"
                }
                if extracted.paths.count <= 2 {
                    return extracted.paths.joined(separator: "\n")
                }
                return extracted.paths.prefix(2).joined(separator: "\n")
                    + L(
                        "\n等共 \(extracted.paths.count) 处官方资格文件",
                        ja: "\nほか計 \(extracted.paths.count) 件の公式資格ファイル",
                        en: "\n(\(extracted.paths.count) official eligibility files total)"
                    )
            }()
            let hasSys = extracted.hasSystemImmutable || log.contains("无法解除 schg 锁")
            let unlockAttemptFailed = command == .unlockAndRefresh || log.contains("解除 uchg 锁失败")
            let summary: String
            if hasSys {
                summary = L(
                    "检测到旧教程给 Apple 智能资格文件加了系统级不可变锁（schg），导致 eligibilityd 无法写入新资格：\n\n\(filesListText)\n\n请先关闭 SIP 或在恢复模式解锁后重试，可点击下方复制解锁命令。",
                    ja: "旧手順により Apple Intelligence 資格ファイルへシステム保護ロック（schg）が設定されており、eligibilityd が更新できません：\n\n\(filesListText)\n\nSIP 無効状態またはリカバリモードでロックを解除してから再試行してください。",
                    en: "An older workaround set a system immutable lock (schg) on Apple Intelligence eligibility files, preventing eligibilityd from updating:\n\n\(filesListText)\n\nDisable SIP or unlock these files in Recovery Mode, then try again. Copy the unlock command below if needed."
                )
            } else if unlockAttemptFailed {
                summary = L(
                    "检测到 \(lockedCount) 处旧方案资格文件只读锁（uchg），但被 macOS 系统策略（SIP 文件保护或磁盘权限）拦截未能直接解除。请点下方复制命令，给终端开「完全磁盘访问权限」后执行；若仍报 Operation not permitted，需在恢复模式解除后再刷新。",
                    ja: "旧方式の資格ファイルロック（uchg・\(lockedCount) 件）の自動解除が macOS の保護ポリシー（SIP ファイル保護／ディスク権限）で拒否されました。下のコマンドをコピーし、ターミナルにフルディスクアクセスを許可して実行するか、リカバリモードで解除してから再診断してください。",
                    en: "Detected \(lockedCount) legacy eligibility lock(s) (uchg), but macOS policy (SIP filesystem protection or disk access) blocked auto-unlock. Copy the command below and run it in Terminal with Full Disk Access, or unlock in Recovery Mode and recheck."
                )
            } else {
                summary = L(
                    "检测到旧方案曾给 Apple 智能资格文件加过只读锁（uchg），导致 eligibilityd 无法写入刷新：\n\n\(filesListText)\n\n可直接点击下方「一键解锁并刷新资格」（仅对上述官方资格路径执行 chflags nouchg）后继续。",
                    ja: "旧方式により Apple Intelligence 資格ファイルに読み取り専用ロック（uchg）が残っており、更新に失敗しました：\n\n\(filesListText)\n\n下の「ロック解除して更新」から対象ファイルのみ chflags nouchg で解除して続行できます。",
                    en: "An older workaround left a read-only lock (uchg) on Apple Intelligence eligibility files, blocking eligibilityd from refreshing:\n\n\(filesListText)\n\nClick \"Unlock & Refresh Eligibility\" below (runs chflags nouchg only on the paths above) to continue."
                )
            }
            return .needsEligibilityUnlock(
                summary: summary,
                lockedFiles: extracted.paths,
                hasSystemImmutable: hasSys,
                log: log
            )
        }

        if log.contains("OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE") {
            return .failed(
                message: L(
                    "区码伪装已生效，但检测到当前 macOS 从外置硬盘启动（EXTERNAL_BOOT_DRIVE）。Apple 官方禁止外接启动盘开启 Apple 智能（与 kext 无关），请从 Mac 内置硬盘启动系统后再解锁。",
                    ja: "地域コード偽装は有効ですが、外付けディスクからの起動（EXTERNAL_BOOT_DRIVE）を検出しました。Apple 公式仕様により外付け起動ディスクでは Apple Intelligence を有効化できないため、内蔵ディスクから起動してお試しください。",
                    en: "Region spoofing is active, but macOS is booted from an external drive (EXTERNAL_BOOT_DRIVE). Apple blocks Apple Intelligence on external boot drives (unrelated to the kext). Boot from the internal drive and try again."
                ),
                log: log
            )
        }

        let isBootPolicyBlocked = log.contains("本地启动策略未允许第三方 kext")
            || log.contains("第三方 kext 未允许")
            || log.contains("auxiliary extensions not allowed")
        let isSIPBlocked = log.contains("当前 SIP 配置仍强制 kext 签名")
        if isBootPolicyBlocked || isSIPBlocked {
            let summary: String
            if isBootPolicyBlocked {
                summary = L(
                    "启动策略仍禁止第三方内核扩展（3rd Party Kexts: Disabled）。仅执行 csrutil 不够：请进恢复模式先在「启动安全性实用工具」选「降低安全性」并勾选允许第三方内核扩展，再在同一恢复模式终端执行 csrutil enable --without kext（顺序不能反）后重启。",
                    ja: "起動セキュリティでサードパーティ製拡張が未許可です（3rd Party Kexts: Disabled）。csrutil だけでは不十分です：リカバリの「起動セキュリティユーティリティ」で低セキュリティ＋拡張許可を選んでから、同じリカバリのターミナルで csrutil enable --without kext を実行し再起動してください。",
                    en: "Boot policy still blocks third-party kexts (3rd Party Kexts: Disabled). Running csrutil alone isn't enough: in Recovery Mode, enable Reduced Security + third-party kernel extensions in Startup Security Utility first, then run csrutil enable --without kext in the same session and restart."
                )
            } else {
                summary = L(
                    "当前 SIP 仍强制校验 kext 签名（修改启动安全性会重置 SIP）。请进恢复模式确认已勾选允许第三方内核扩展，再在终端执行 csrutil enable --without kext 并重启后安装。",
                    ja: "現在の SIP は kext 署名チェックが有効のままです（起動セキュリティ変更で SIP がリセットされます）。リカバリで拡張許可を確認後、ターミナルで csrutil enable --without kext を実行して再起動してください。",
                    en: "SIP still enforces kext signing (changing Startup Security resets SIP). In Recovery Mode, confirm third-party kernel extensions are allowed, then run csrutil enable --without kext in Terminal and restart."
                )
            }
            return .needsRecoveryMode(
                summary: summary,
                log: log
            )
        }

        if log.contains("需要你先手动批准一次")
            || log.contains("com.local.RegionSpoof 被阻止")
            || log.contains("重新点一次 [允许")
        {
            return .needsPrivacyApproval(
                summary: L(
                    "驱动文件已安装！现在请打开「系统设置 → 隐私与安全性」拉到最底部点「允许」，再重启 Mac 即可生效。",
                    ja: "ドライバを配置しました！「システム設定 → プライバシーとセキュリティ」の最下部で「許可」をクリックし、Mac を再起動してください。",
                    en: "Extension installed. Open System Settings > Privacy & Security, scroll to the bottom, click Allow, then restart your Mac."
                ),
                log: log
            )
        }

        if log.contains("requires a reboot") || log.contains("请【重启一次】") || log.contains("需要重启后才会加载") {
            return .needsReboot(
                summary: L(
                    "国行区码解锁已就绪！请重启 Mac（首次加载扩展可能自动重启两次），重启后回来点「重新检测」即可。",
                    ja: "地域コード解除の準備が完了しました！Mac を再起動してください（初回ロード時は自動で 2 回再起動することがあります）。起動後に「再診断」を押してください。",
                    en: "Region unlock is ready. Restart your Mac (the first load may reboot twice automatically), then come back and click Recheck."
                ),
                log: log
            )
        }

        if exitCode == 0 && (log.contains("Apple 智能已开启") || log.contains("GREYMATTER=4") || log.contains("region-info = LL/A")) {
            return .succeeded(
                summary: L(
                    "国行区码伪装（LL/A）已生效！现在可以刷新启动台继续核对后续步骤。",
                    ja: "地域コード偽装（LL/A）が有効になりました！ホーム画面を更新して次のステップを確認できます。",
                    en: "Region spoofing (LL/A) is active. Refresh Launchpad to check the remaining steps."
                ),
                log: log
            )
        }

        if exitCode == 0 {
            return .needsReboot(
                summary: L(
                    "操作已执行完成。若「隐私与安全性」出现允许提示请点允许，并重启 Mac 使驱动生效。",
                    ja: "処理が完了しました。「プライバシーとセキュリティ」に許可ボタンが出ている場合は許可し、Mac を再起動してください。",
                    en: "Done. If an Allow prompt appears in Privacy & Security, approve it and restart your Mac to load the extension."
                ),
                log: log
            )
        }

        let cleaned = BuiltInLocationRunner.cleanOSAScriptError(log)
        let firstUseful = cleaned.split(whereSeparator: \.isNewline).last.map(String.init) ?? cleaned
        return .failed(message: firstUseful.isEmpty ? L("安装脚本执行失败（退出码 \(exitCode)）", ja: "インストールスクリプトの実行に失敗しました（終了コード \(exitCode)）", en: "Install script failed (exit code \(exitCode))") : firstUseful, log: log)
    }
}

enum BuiltInRegionSpoofRunner {
    static let bundledRelativeDir = "Contents/Resources/enableMacosAI"

    private static let stageAndRunScript = #"""
    set -eu
    umask 077
    src_dir=$1; h_install=$2; h_loader=$3; h_plist=$4; h_pcc=$5; h_kext_bin=$6; h_kext_plist=$7; h_kext_res=$8; shift 8
    dir=$(/usr/bin/mktemp -d "/private/var/db/MacOverseasAI.XXXXXXXX")
    trap '/bin/rm -rf "$dir"' EXIT
    /bin/mkdir -p "$dir/RegionSpoof.kext/Contents/MacOS" "$dir/RegionSpoof.kext/Contents/_CodeSignature"

    # Copy ONLY the 7 allowlisted regular files by raw bytes into root-owned 0700 staging
    # (never cp -R from user-writable temp, eliminating symlink / TOCTOU / extra-file races).
    copy_and_verify() {
      rel=$1; expected=$2
      src="$src_dir/$rel"
      dst="$dir/$rel"
      if [ -L "$src" ] || [ ! -f "$src" ]; then
        echo "拒绝非普通文件或符号链接：$rel" >&2
        exit 1
      fi
      /bin/cat "$src" > "$dst"
      if [ -L "$dst" ] || [ ! -f "$dst" ]; then
        echo "暂存目标异常：$rel" >&2
        exit 1
      fi
      actual=$(/usr/bin/shasum -a 256 < "$dst")
      if [ "${actual%% *}" != "$expected" ]; then
        echo "内置 enableMacosAI 文件完整性校验失败：$rel" >&2
        exit 1
      fi
    }

    copy_and_verify "install.sh" "$h_install"
    copy_and_verify "region-kext-load.sh" "$h_loader"
    copy_and_verify "com.local.regionkext.plist" "$h_plist"
    copy_and_verify "pcc-diagnose.sh" "$h_pcc"
    copy_and_verify "RegionSpoof.kext/Contents/MacOS/RegionSpoof" "$h_kext_bin"
    copy_and_verify "RegionSpoof.kext/Contents/Info.plist" "$h_kext_plist"
    copy_and_verify "RegionSpoof.kext/Contents/_CodeSignature/CodeResources" "$h_kext_res"

    # Confirm zero symlinks or unexpected files exist anywhere in staging tree
    if [ -n "$(/usr/bin/find "$dir" \( -type l -o \( ! -type f ! -type d \) \))" ]; then
      echo "暂存目录检测到非法文件类型，已中止。" >&2
      exit 1
    fi
    if [ "$(/usr/bin/find "$dir" -type f | /usr/bin/wc -l | /usr/bin/tr -d ' ')" != "7" ]; then
      echo "暂存目录文件数量与清单不一致，已中止。" >&2
      exit 1
    fi

    /usr/bin/xattr -dr com.apple.quarantine "$dir" 2>/dev/null || true
    /bin/chmod 755 "$dir/install.sh" "$dir/region-kext-load.sh" "$dir/pcc-diagnose.sh"
    /bin/bash "$dir/install.sh" "$@"
    """#

    static func verifyBundledFiles(in baseDir: URL) throws {
        let checks: [(rel: String, expected: String)] = [
            ("install.sh", expectedEnableAIInstallSHSHA256),
            ("region-kext-load.sh", expectedEnableAILoaderSHSHA256),
            ("com.local.regionkext.plist", expectedEnableAIPlistSHA256),
            ("pcc-diagnose.sh", expectedEnableAIPCCSHSHA256),
            ("RegionSpoof.kext/Contents/MacOS/RegionSpoof", expectedEnableAIKextBinSHA256),
            ("RegionSpoof.kext/Contents/Info.plist", expectedEnableAIKextPlistSHA256),
            ("RegionSpoof.kext/Contents/_CodeSignature/CodeResources", expectedEnableAIKextCodeResSHA256),
        ]
        for item in checks {
            let fileURL = baseDir.appendingPathComponent(item.rel)
            let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            if (attrs?[.type] as? FileAttributeType) == .typeSymbolicLink {
                throw BuiltInError(L("内置组件检测到非法符号链接（\(item.rel)），已中止操作。", ja: "内蔵コンポーネントに不正なシンボリックリンク（\(item.rel)）を検出したため中止しました。", en: "Unexpected symbolic link in built-in component (\(item.rel)). Operation aborted."))
            }
            guard let data = try? Data(contentsOf: fileURL) else {
                throw BuiltInError(L("应用缺少内置国行解锁组件（\(item.rel)），请重新获取完整应用。", ja: "内蔵コンポーネント（\(item.rel)）が見つかりません。アプリを再ダウンロードしてください。", en: "Built-in region unlock component is missing (\(item.rel)). Please re-download MacOverseas."))
            }
            let actual = BuiltInLocationRunner.sha256Hex(of: data)
            guard actual == item.expected else {
                throw BuiltInError(L("内置国行解锁组件校验不匹配（\(item.rel)），已中止操作以保护系统安全。", ja: "内蔵コンポーネント（\(item.rel)）の整合性検証が一致しないため安全のため中止しました。", en: "Integrity mismatch in built-in component (\(item.rel)). Operation aborted for safety."))
            }
        }
    }

    static func run(_ command: RegionSpoofCommand) -> RegionSpoofOutcome {
        do {
            let bundleDir = Bundle.main.bundleURL.appendingPathComponent(bundledRelativeDir)
            try verifyBundledFiles(in: bundleDir)

            let tempStage = FileManager.default.temporaryDirectory.appendingPathComponent("MacOverseasAI-" + UUID().uuidString)
            try FileManager.default.copyItem(at: bundleDir, to: tempStage)
            defer { try? FileManager.default.removeItem(at: tempStage) }

            let promptText: String
            switch command {
            case .uninstall:
                promptText = L("Mac解锁助手需要管理员权限以卸载国行区码伪装扩展（RegionSpoof）。", ja: "MacOverseas は地域コード偽装拡張（RegionSpoof）をアンインストールするため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to uninstall the region spoof extension (RegionSpoof).")
            case .refresh:
                promptText = L("Mac解锁助手需要管理员权限以刷新本机 Apple 智能资格缓存。", ja: "MacOverseas は Apple Intelligence 資格キャッシュを更新するため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to refresh the local Apple Intelligence eligibility cache.")
            case .unlockAndRefresh:
                promptText = L("Mac解锁助手需要管理员权限以解除旧方案遗留的 eligibility.plist 只读锁（chflags nouchg）并刷新 Apple 智能资格缓存。", ja: "MacOverseas は旧方式の eligibility.plist ロック（chflags nouchg）を解除して Apple Intelligence 資格キャッシュを更新するため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to remove the legacy eligibility.plist read-only lock (chflags nouchg) and refresh the Apple Intelligence eligibility cache.")
            default:
                promptText = L("Mac解锁助手需要管理员权限以安装并加载内置国行区码解锁组件（RegionSpoof）。", ja: "MacOverseas は地域コード解除コンポーネント（RegionSpoof）をインストールするため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to install and load the built-in RegionSpoof extension.")
            }

            let proc = Process()
            let pipe = Pipe()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            proc.arguments = [
                "-e", BuiltInLocationRunner.authorizationScript, "--", promptText, stageAndRunScript, "MacOverseasAI",
                tempStage.path,
                expectedEnableAIInstallSHSHA256,
                expectedEnableAILoaderSHSHA256,
                expectedEnableAIPlistSHA256,
                expectedEnableAIPCCSHSHA256,
                expectedEnableAIKextBinSHA256,
                expectedEnableAIKextPlistSHA256,
                expectedEnableAIKextCodeResSHA256,
            ] + command.scriptArguments
            proc.standardOutput = pipe
            proc.standardError = pipe
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            let raw = String(decoding: data, as: UTF8.self)
            return RegionSpoofParser.classify(command: command, exitCode: proc.terminationStatus, rawOutput: raw)
        } catch {
            return .failed(message: error.localizedDescription, log: error.localizedDescription)
        }
    }
}

// MARK: - Built-In Legacy Apple Model CDN Speedup Restore Engine

enum AppleCDNSpeedupOutcome: Equatable {
    case restored(detail: String)
    case cancelled
    case failed(String)
}

enum BuiltInAppleCDNSpeedupRunner {
    private static let restoreScript = #"""
    set -eu
    umask 022

    if [ ! -f /etc/hosts ]; then
      echo 'cdn_speedup_nothing'
      exit 0
    fi

    MATCHED=$(/usr/bin/grep -c -E '# (macoverseas|temp)-apple-cdn-speedup' /etc/hosts 2>/dev/null || true)
    if [ "${MATCHED:-0}" -eq 0 ]; then
      echo 'cdn_speedup_nothing'
      exit 0
    fi

    for old_ip in $(/usr/bin/awk '/# (macoverseas|temp)-apple-cdn-speedup/{print $1}' /etc/hosts 2>/dev/null | /usr/bin/sort -u); do
      case "$old_ip" in
        [0-9]*.[0-9]*.[0-9]*.[0-9]*)
          /sbin/route -n delete -host "$old_ip" >/dev/null 2>&1 || true ;;
      esac
    done

    TMP_HOSTS=$(/usr/bin/mktemp /etc/hosts.macoverseas.XXXXXXXX)
    trap '/bin/rm -f "$TMP_HOSTS" 2>/dev/null || true' EXIT
    grep_rc=0
    /usr/bin/grep -v -E '# (macoverseas|temp)-apple-cdn-speedup' /etc/hosts > "$TMP_HOSTS" || grep_rc=$?
    if [ "$grep_rc" -gt 1 ]; then
      echo "读取或过滤 /etc/hosts 失败（exit $grep_rc），已中止以避免损坏 hosts。" >&2
      exit "$grep_rc"
    fi
    if [ ! -s "$TMP_HOSTS" ] && [ -s /etc/hosts ]; then
      # If every single line was a speedup marker that's still valid only when MATCHED equals total lines
      total_lines=$(/usr/bin/wc -l < /etc/hosts | /usr/bin/tr -d ' ')
      if [ "$MATCHED" -lt "$total_lines" ]; then
        echo "过滤后临时 hosts 意外为空，已中止以避免清空 /etc/hosts。" >&2
        exit 1
      fi
    fi
    /bin/chmod 644 "$TMP_HOSTS"
    /usr/sbin/chown 0:0 "$TMP_HOSTS"
    /bin/mv -f "$TMP_HOSTS" /etc/hosts
    trap - EXIT

    /usr/bin/dscacheutil -flushcache >/dev/null 2>&1 || true
    /usr/bin/killall -HUP mDNSResponder >/dev/null 2>&1 || true
    printf 'cdn_speedup_restored|%s\n' "$MATCHED"
    """#

    static func parseRestoreOutcome(exitCode: Int32, rawOutput: String) -> AppleCDNSpeedupOutcome {
        if exitCode != 0 {
            if BuiltInLocationRunner.isUserCancelled(rawOutput) { return .cancelled }
            return .failed(BuiltInLocationRunner.cleanOSAScriptError(rawOutput))
        }
        let cleaned = rawOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleaned.split(separator: "|").map(String.init)
        if parts.first == "cdn_speedup_nothing" {
            return .restored(detail: L("未检测到临时 Apple CDN 加速条目，/etc/hosts 已是干净状态。", ja: "/etc/hosts に一時的な Apple CDN 高速化エントリは見つかりませんでした（クリーンな状態です）。", en: "No temporary Apple CDN speedup entries found. /etc/hosts is already clean."))
        }
        return .restored(detail: L("已移除 /etc/hosts 中的 Apple CDN 临时加速条目、清理对应静态路由并刷新 DNS 缓存。", ja: "/etc/hosts から Apple CDN 一時エントリを削除し、関連静的ルートと DNS キャッシュをクリアしました。", en: "Removed temporary Apple CDN entries from /etc/hosts, cleared static routes, and flushed the DNS cache."))
    }

    static func restore() -> AppleCDNSpeedupOutcome {
        do {
            let promptText = L("Mac解锁助手需要管理员权限以还原 /etc/hosts 中的 Apple CDN 临时加速条目与静态路由。", ja: "MacOverseas は /etc/hosts の Apple CDN 一時エントリと静的ルートを復元するため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to remove temporary Apple CDN entries from /etc/hosts and clear static routes.")
            let proc = Process()
            let pipe = Pipe()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            proc.arguments = ["-e", BuiltInLocationRunner.authorizationScript, "--", promptText, restoreScript, "MacOverseasCDNRestore"]
            proc.standardOutput = pipe
            proc.standardError = pipe
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            let raw = String(decoding: data, as: UTF8.self)
            return parseRestoreOutcome(exitCode: proc.terminationStatus, rawOutput: raw)
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

// MARK: - Built-In Zero-SIP Qwen Bridge Runner (SHA-256 Pinned Helper + X.509 Name-Constrained CA)

enum BuiltInQwenBridgeOutcome: Equatable {
    case installed(detail: String)
    case updated(detail: String)
    case uninstalled(detail: String)
    case portConflict(detail: String, copyCommand: String?)
    case cancelled
    case failed(String)
}

enum QwenBridgeClientKeyStore {
    /// Overridable in unit tests so tests never touch the user's real Application Support directory.
    static var testStorageURL: URL?

    private struct Payload: Codable {
        var bySlot: [String: String]
    }

    static var storageURL: URL {
        if let testStorageURL { return testStorageURL }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return appSupport
            .appendingPathComponent("MacOverseas", isDirectory: true)
            .appendingPathComponent("qwenbridge-client.json")
    }

    private static func normalizedSlotURL(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
    }

    private static func readPayload() -> Payload {
        guard let data = try? Data(contentsOf: storageURL),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            return Payload(bySlot: [:])
        }
        return payload
    }

    private static func writePayload(_ payload: Payload) {
        let url = storageURL
        let dir = url.deletingLastPathComponent()
        let fm = FileManager.default
        try? fm.createDirectory(atPath: dir.path, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        _ = chmod(dir.path, 0o700)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        let tmp = dir.appendingPathComponent(".qwenbridge-client-\(UUID().uuidString).tmp")
        let fd = open(tmp.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { return }
        var ok = false
        data.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { ok = true; return }
            var written = 0
            while written < rawBuf.count {
                let n = Darwin.write(fd, base.advanced(by: written), rawBuf.count - written)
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
        if !ok || rename(tmp.path, url.path) != 0 {
            _ = unlink(tmp.path)
        } else {
            _ = chmod(url.path, 0o600)
        }
    }

    static func save(apiKey: String, provider: QwenBridgeProviderID, baseURL: String) {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var payload = readPayload()
        let normURL = normalizedSlotURL(baseURL)
        if !normURL.isEmpty {
            payload.bySlot["\(provider.rawValue)|\(normURL)"] = trimmed
        }
        // Never write a generic "custom" fallback slot so Relay A's API key can never autofill or leak into Relay B.
        if provider != .custom {
            payload.bySlot[provider.rawValue] = trimmed
        }
        writePayload(payload)
    }

    static func load(provider: QwenBridgeProviderID, baseURL: String) -> String? {
        let payload = readPayload()
        let normURL = normalizedSlotURL(baseURL)
        if !normURL.isEmpty, let exact = payload.bySlot["\(provider.rawValue)|\(normURL)"], !exact.isEmpty {
            return exact
        }
        if provider == .custom {
            return nil
        }
        if let byProvider = payload.bySlot[provider.rawValue], !byProvider.isEmpty {
            return byProvider
        }
        return nil
    }

    static func clearAll() {
        try? FileManager.default.removeItem(at: storageURL)
    }
}

enum BuiltInQwenBridgeRunner {
    private static let stageAndRun = #"""
    set -eu
    umask 077
    source=$1; hash=$2; length=$3; parent=$4; shift 4
    dir=$(/usr/bin/mktemp -d "$parent/MacQwenBridge.XXXXXXXX")
    target="$dir/helper"
    trap '/bin/rm -f "$target"; /bin/rmdir "$dir"' EXIT
    /usr/bin/head -c "$((length + 1))" "$source" > "$target"
    actual=$(/usr/bin/shasum -a 256 < "$target")
    if [ "${actual%% *}" != "$hash" ]; then
      echo '内置千问桥接组件完整性校验失败；未执行任何修改。' >&2
      exit 1
    fi
    /bin/chmod 500 "$target"
    if ! /usr/bin/codesign --verify --strict --all-architectures "$target"; then
      echo '内置千问桥接组件签名无效；未执行任何修改。' >&2
      exit 1
    fi
    "$target" "$@"
    """#

    static func formatPortConflict(
        _ conflict: QwenBridgePortConflict,
        fileExists: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) -> BuiltInQwenBridgeOutcome {
        let pidTag = conflict.pid.map { "（PID \($0)）" } ?? ""
        let enPidTag = conflict.pid.map { " (PID \($0))" } ?? ""
        let detail: String
        switch conflict.kind {
        case .tailscale:
            detail = L(
                "本机 443 端口已被 \(conflict.displayName)\(pidTag) 占用，可在终端运行 tailscale serve reset 释放后再试。",
                ja: "ローカル 443 ポートは \(conflict.displayName)\(pidTag) が使用中です。tailscale serve reset で解放してから再試行してください。",
                en: "Local port 443 is in use by \(conflict.displayName)\(enPidTag). Run tailscale serve reset in Terminal and try again."
            )
        case .generic:
            detail = L(
                "本机 443 端口已被 \(conflict.displayName)\(pidTag) 占用，请先停止该服务后再试。",
                ja: "ローカル 443 ポートは \(conflict.displayName)\(pidTag) が使用中です。停止してから再試行してください。",
                en: "Local port 443 is in use by \(conflict.displayName)\(enPidTag). Stop that service and try again."
            )
        }
        return .portConflict(detail: detail, copyCommand: conflict.releaseCommand(fileExists: fileExists))
    }

    static func parseOutput(command: String, exitCode: Int32, rawOutput: String) -> BuiltInQwenBridgeOutcome {
        if exitCode != 0 {
            if BuiltInLocationRunner.isUserCancelled(rawOutput) { return .cancelled }
            var err = BuiltInLocationRunner.cleanOSAScriptError(rawOutput)
            if err.hasPrefix("error:") { err = String(err.dropFirst("error:".count)).trimmingCharacters(in: .whitespacesAndNewlines) }
            if let conflict = QwenBridgePortConflict.decodeHelperError(err) {
                return formatPortConflict(conflict)
            }
            return .failed(err.isEmpty ? L("千问桥接操作失败（exit \(exitCode)）。", ja: "Qwen ブリッジ操作に失敗しました（exit \(exitCode)）。", en: "Qwen Bridge operation failed (exit \(exitCode)).") : err)
        }
        let tokens = rawOutput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "|")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        let model = tokens.first(where: { $0.hasPrefix("model:") }).map { String($0.dropFirst("model:".count)) } ?? ""
        if command == "uninstall" || tokens.first == "uninstalled" {
            return .uninstalled(detail: L(
                "已停用千问桥接、移除系统钥匙串中的本地限定 CA、还原 /etc/hosts 并刷新 DNS 缓存。",
                ja: "Qwen ブリッジを停止し、ローカル限定 CA・/etc/hosts・DNS キャッシュを完全に復元しました。",
                en: "Qwen Bridge stopped. Removed the scoped local CA from System Keychain, restored /etc/hosts, and flushed the DNS cache."
            ))
        }
        if command == "update-config" || tokens.first == "updated" {
            return .updated(detail: L(
                "已更新千问桥接配置（当前模型：\(model.isEmpty ? "已更新" : model)），Siri 与写作工具即刻生效。",
                ja: "Qwen ブリッジ設定を更新しました（モデル：\(model.isEmpty ? "更新済み" : model)）。Siri と作文ツールへ即座に反映されます。",
                en: "Qwen Bridge updated (model: \(model.isEmpty ? "updated" : model)). Changes apply immediately to Siri and Writing Tools."
            ))
        }
        return .installed(detail: L(
            "免关 SIP 千问桥接已启动（当前模型：\(model.isEmpty ? "已就绪" : model)）！已签发仅限千问 3 域名的本地 CA 并托管 443 转发；首次使用请在「系统设置 → Apple 智能与 Siri → 扩展 → 千问」开启「使用千问」并登录。",
            ja: "SIP 不要 Qwen ブリッジを起動しました（モデル：\(model.isEmpty ? "準備完了" : model)）。初回は「システム設定 → Apple Intelligence と Siri → 拡張機能 → Qwen」で「Qwen を使用」をオンにしてサインインしてください。",
            en: "No-SIP Qwen Bridge is running (model: \(model.isEmpty ? "ready" : model)). A local CA scoped to 3 Qwen domains and local port 443 forwarding are active. For first-time setup, open System Settings > Apple Intelligence & Siri > Extensions > Qwen, turn on Use Qwen, and sign in."
        ))
    }

    static func install(config: QwenBridgeConfig) -> BuiltInQwenBridgeOutcome {
        if let conflict = QwenBridgePortInspector.detectLivePort443Conflict() {
            return formatPortConflict(conflict)
        }
        return runWithConfig(subcommand: "install", config: config)
    }

    static func updateConfig(config: QwenBridgeConfig) -> BuiltInQwenBridgeOutcome {
        runWithConfig(subcommand: "update-config", config: config)
    }

    static func uninstall() -> BuiltInQwenBridgeOutcome {
        do {
            // Remove Admin Trust Settings in our interactive Aqua session BEFORE headless root cleanup.
            let trustRemoval = removeLocalCATrustInAquaIfNeeded()
            if case .cancelled = trustRemoval {
                return .cancelled
            }
            let promptText = L(
                "Mac解锁助手需要管理员权限以停用千问桥接、撤销系统钥匙串中的本地限定 CA 并清理 /etc/hosts。",
                ja: "MacOverseas は Qwen ブリッジの停止、ローカル限定 CA の削除、/etc/hosts の復元のために管理者権限を必要とします。",
                en: "MacOverseas needs administrator privileges to stop Qwen Bridge, remove the scoped local CA from System Keychain, and clean up /etc/hosts."
            )
            var helperArgs = ["uninstall"]
            // Only skip root-side trust removal when Aqua explicitly verified or removed Admin trust.
            if case .handledInAqua = trustRemoval {
                helperArgs.append("--skip-trust-remove")
            }
            let (code, output) = try executeHelper(promptText: promptText, args: helperArgs)
            let outcome = parseOutput(command: "uninstall", exitCode: code, rawOutput: output)
            if case .uninstalled = outcome {
                QwenBridgeClientKeyStore.clearAll()
            }
            return outcome
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    static func testConnection(config: QwenBridgeConfig) -> (ok: Bool, summary: String) {
        QwenBridgeLLMClient.testConnection(config: config, language: AppLanguageManager.current.rawValue)
    }

    /// Runs a zero-sudo end-to-end probe against the live local 443 QwenBridge daemon
    /// (`https://prod-yabuli.qianwen.com/v1/sessions/responses`), verifying system CA trust,
    /// TLS handshake, saved root `0600` API Key, and upstream model reply in one shot.
    static func testLocalBridgeEndToEnd(modelLabel: String, timeout: TimeInterval = 25) -> (ok: Bool, summary: String) {
        guard let url = URL(string: "https://\(QwenBridgeConstants.siriHost)/v1/sessions/responses") else {
            return (false, L("本地桥接测试地址无效。", ja: "ローカルブリッジのテスト URL が無効です。", en: "Invalid local bridge test URL."))
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = timeout
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Siri/27.3 MacOverseasProbe", forHTTPHeaderField: "User-Agent")
        let bodyObj: [String: Any] = [
            "input": [[
                "type": "message",
                "message": [
                    "role": "user",
                    "content": [["type": "text", "text": "Reply with OK only."]],
                ],
            ]],
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: bodyObj)

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = timeout
        cfg.timeoutIntervalForResource = timeout
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.connectionProxyDictionary = [:] // Always hit local /etc/hosts -> 127.0.0.1:443 directly
        let session = URLSession(configuration: cfg)
        defer { session.finishTasksAndInvalidate() }

        let sem = DispatchSemaphore(value: 0)
        var statusCode = 0
        var respData = Data()
        var respError: Error?
        let task = session.dataTask(with: req) { data, resp, err in
            if let err { respError = err }
            if let http = resp as? HTTPURLResponse { statusCode = http.statusCode }
            if let data { respData = data }
            sem.signal()
        }
        task.resume()
        if sem.wait(timeout: .now() + timeout + 2) == .timedOut {
            task.cancel()
            return (false, L("本机 443 桥接响应超时，请检查代理节点或模型服务。", ja: "ローカル 443 ブリッジがタイムアウトしました。", en: "Local port 443 bridge timed out. Check your proxy node or model service."))
        }
        if let respError {
            return (false, L(
                "本机 443 桥接握手失败（\(respError.localizedDescription)），请点下方「保存并热更新」或检查 CA 信任。",
                ja: "ローカル 443 ブリッジの接続に失敗しました（\(respError.localizedDescription)）。",
                en: "Local port 443 bridge handshake failed (\(respError.localizedDescription)). Click Save & Reload below or verify CA trust."
            ))
        }
        let sse = String(decoding: respData, as: UTF8.self)
        guard statusCode == 200, sse.contains("session.created") else {
            return (false, L(
                "本机 443 桥接返回异常（HTTP \(statusCode)），请点下方「保存并热更新」恢复。",
                ja: "ローカル 443 ブリッジから異常応答（HTTP \(statusCode)）がありました。",
                en: "Unexpected response from local port 443 bridge (HTTP \(statusCode)). Click Save & Reload below to recover."
            ))
        }
        if sse.contains("大模型调用失败")
            || sse.contains("尚未配置完整")
            || sse.contains("模型返回内容为空")
            || sse.contains("（中断：")
            || sse.contains("功能已关闭") {
            let errDetail = extractLocalBridgeErrorFromSSE(sse)
            return (false, errDetail)
        }
        let label = modelLabel.isEmpty ? "已配置模型" : modelLabel
        let jaLabel = modelLabel.isEmpty ? "設定済みモデル" : modelLabel
        let enLabel = modelLabel.isEmpty ? "configured model" : modelLabel
        return (true, L(
            "全链路已通（CA 信任 + 443 守护进程 + 已存 Key + \(label) 正常响应）",
            ja: "全経路テスト成功（CA 信頼 + 443 サービス + 保存済み Key + \(jaLabel) 応答 OK）",
            en: "End-to-end check passed (CA trusted + port 443 daemon + saved key + \(enLabel) responded)"
        ))
    }

    static func extractLocalBridgeErrorFromSSE(_ sse: String) -> String {
        for line in sse.components(separatedBy: "\n") where line.hasPrefix("data: ") && line.contains("text.value.done") {
            let payloadStr = String(line.dropFirst(6))
            if let d = payloadStr.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
               let valueStr = (obj["session.response.choices[].items[].message.content[].text.value.done"] as? [String: Any])?["value"] as? String,
               let vd = valueStr.data(using: .utf8),
               let inner = try? JSONSerialization.jsonObject(with: vd) as? [String: Any],
               let content = inner["content"] as? String, !content.isEmpty {
                return content.replacingOccurrences(of: "\n", with: " ")
            }
        }
        return L("本机桥接调用上游模型失败，请检查 API Key、接口地址或模型名称。", ja: "ローカルブリッジからモデル呼び出しに失敗しました。API Key・URL・モデル名を確認してください。", en: "Local bridge failed to reach the upstream model. Check your API key, base URL, and model name.")
    }

    static func fetchAvailableModels(config: QwenBridgeConfig) -> (ok: Bool, chatModels: [String], imageModels: [String], summary: String) {
        QwenBridgeLLMClient.fetchAvailableModels(config: config, language: AppLanguageManager.current.rawValue)
    }

    private static func applyLocalCATrustInAquaIfNeeded(rawHelperOutput: String) -> BuiltInQwenBridgeOutcome? {
        let tokens = rawHelperOutput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "|")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        guard tokens.contains("need_trust:1") else { return nil }

        let certPath = QwenBridgeConstants.publicCACertPath
        let sha1Path = QwenBridgeConstants.publicCASHA1Path
        guard QwenBridgeTrustTool.isRegularRootOwnedFile(certPath),
              QwenBridgeTrustTool.isRegularRootOwnedFile(sha1Path),
              let expectedSHA1 = try? String(contentsOfFile: sha1Path, encoding: .utf8)
                  .trimmingCharacters(in: .whitespacesAndNewlines)
                  .uppercased(),
              expectedSHA1.count == 40,
              let cert = QwenBridgeTrustTool.loadCertificate(fromPEMPath: certPath),
              QwenBridgeTrustTool.sha1Hex(of: cert) == expectedSHA1 else {
            return .failed(L(
                "本地限定 CA 完整性校验失败，未能写入系统信任，请点击「停用并彻底清理」后重试。",
                ja: "ローカル限定 CA の整合性検証に失敗しました。「停止・完全削除」後に再試行してください。",
                en: "Scoped local CA integrity check failed, so system trust was not applied. Click Disable & Clean Up, then try again."
            ))
        }

        if QwenBridgeTrustTool.isTrustedInAdminDomain(cert) {
            return nil
        }

        let status = QwenBridgeTrustTool.setAdminRootTrust(cert)
        if status == errSecSuccess {
            return nil
        }
        if status == errSecUserCanceled || status == -60006 {
            return .failed(L(
                "桥接守护进程已安装，但未授予本机限定 CA 信任；再次点击「重新启用桥接」完成指纹/密码确认，或点「停用并彻底清理」还原。",
                ja: "サービスは導入されましたが CA の信頼設定がキャンセルされました。「ブリッジを再起動」で許可するか「停止・完全削除」してください。",
                en: "Bridge daemon installed, but local CA trust was not granted. Click Re-enable Bridge to approve with Touch ID or password, or click Disable & Clean Up to revert."
            ))
        }
        if status == -60008 {
            return .failed(L(
                "当前非交互式桌面会话，macOS 拒绝修改系统证书信任；请在本机图形界面直接打开应用后重试。",
                ja: "非対話セッションのため macOS が証明書信頼の変更を拒否しました。デスクトップから直接アプリを開いて再試行してください。",
                en: "macOS blocked system certificate trust changes in a non-interactive session. Open MacOverseas directly on your desktop and try again."
            ))
        }
        return .failed(L(
            "写入系统级 CA 信任失败：\(QwenBridgeTrustTool.describeOSStatus(status))",
            ja: "システム CA 信頼の設定に失敗しました：\(QwenBridgeTrustTool.describeOSStatus(status))",
            en: "Failed to apply system CA trust: \(QwenBridgeTrustTool.describeOSStatus(status))"
        ))
    }

    private enum AquaTrustRemovalResult {
        case handledInAqua
        case fallbackToHelper
        case cancelled
    }

    private static func removeLocalCATrustInAquaIfNeeded() -> AquaTrustRemovalResult {
        let certPath = QwenBridgeConstants.publicCACertPath
        guard QwenBridgeTrustTool.isRegularRootOwnedFile(certPath),
              let cert = QwenBridgeTrustTool.loadCertificate(fromPEMPath: certPath) else {
            return .fallbackToHelper
        }
        if !QwenBridgeTrustTool.isTrustedInAdminDomain(cert) {
            return .handledInAqua
        }
        let status = QwenBridgeTrustTool.removeAdminTrust(cert)
        if status == errSecSuccess { return .handledInAqua }
        if status == errSecUserCanceled || status == -60006 { return .cancelled }
        return .fallbackToHelper
    }

    private static func runWithConfig(subcommand: String, config: QwenBridgeConfig) -> BuiltInQwenBridgeOutcome {
        do {
            let cfgData = try JSONEncoder().encode(config)
            let tempCfg = FileManager.default.temporaryDirectory
                .appendingPathComponent("MacOverseasQwenCfg-" + UUID().uuidString + ".json")
            let fd = open(tempCfg.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
            guard fd >= 0 else {
                throw BuiltInError(L("创建临时配置文件失败。", ja: "一時設定ファイルの作成に失敗しました。", en: "Failed to create temporary configuration file."))
            }
            defer { try? FileManager.default.removeItem(at: tempCfg) }
            var writeOK = false
            cfgData.withUnsafeBytes { rawBuf in
                guard let base = rawBuf.baseAddress else { writeOK = true; return }
                var written = 0
                while written < rawBuf.count {
                    let n = Darwin.write(fd, base.advanced(by: written), rawBuf.count - written)
                    if n < 0 {
                        if errno == EINTR { continue }
                        return
                    }
                    written += n
                }
                writeOK = true
            }
            _ = fchmod(fd, 0o600)
            _ = fsync(fd)
            _ = close(fd)
            guard writeOK else {
                throw BuiltInError(L("写入临时配置文件失败。", ja: "一時設定ファイルの書き込みに失敗しました。", en: "Failed to write temporary configuration file."))
            }

            let promptText = (subcommand == "update-config")
                ? L("Mac解锁助手需要管理员权限以更新加密保存的千问桥接模型配置并热重载服务。", ja: "MacOverseas は Qwen ブリッジの設定を更新しサービスをリロードするため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to update the encrypted Qwen Bridge config and reload the service.")
                : L("Mac解锁助手需要管理员权限以安装免关 SIP 千问桥接（生成仅限千问 3 域名的本地 CA、写入 3 条 hosts 并启动 443 本地转发）。", ja: "MacOverseas は SIP 不要 Qwen ブリッジ（Qwen 3 ドメイン限定 CA・hosts 3件・443 ローカル転送）を導入するため管理者権限を必要とします。", en: "MacOverseas needs administrator privileges to install the no-SIP Qwen Bridge (creates a local CA for 3 Qwen domains, adds 3 hosts entries, and starts local port 443 forwarding).")
            let (code, output) = try executeHelper(promptText: promptText, args: [subcommand, "--config", tempCfg.path, "--defer-trust"])
            let outcome = parseOutput(command: subcommand, exitCode: code, rawOutput: output)
            if code == 0, let trustFailure = applyLocalCATrustInAquaIfNeeded(rawHelperOutput: output) {
                return trustFailure
            }
            return outcome
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private static func executeHelper(promptText: String, args: [String]) throws -> (Int32, String) {
        let helperURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/MacQwenBridgeHelper")
        guard let handle = try? FileHandle(forReadingFrom: helperURL) else {
            throw BuiltInError(L("应用缺少内置千问桥接组件，请重新获取完整应用。", ja: "内蔵 Qwen ブリッジコンポーネントが見つかりません。アプリを再ダウンロードしてください。", en: "Built-in Qwen Bridge component is missing. Please re-download MacOverseas."))
        }
        defer { try? handle.close() }
        let bytes = try handle.read(upToCount: expectedQwenBridgeHelperSize + 1) ?? Data()
        guard bytes.count == expectedQwenBridgeHelperSize,
              BuiltInLocationRunner.sha256Hex(of: bytes) == expectedQwenBridgeHelperSHA256 else {
            throw BuiltInError(L("内置千问桥接组件完整性校验失败，未执行任何修改。", ja: "内蔵 Qwen ブリッジコンポーネントの整合性検証に失敗したため中止しました。", en: "Built-in Qwen Bridge component integrity check failed. No changes were made."))
        }
        let tempCopy = FileManager.default.temporaryDirectory.appendingPathComponent("MacOverseasQwen-" + UUID().uuidString)
        try bytes.write(to: tempCopy, options: .withoutOverwriting)
        defer { try? FileManager.default.removeItem(at: tempCopy) }

        let proc = Process()
        let pipe = Pipe()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = [
            "-e", BuiltInLocationRunner.authorizationScript, "--", promptText, stageAndRun, "MacOverseasQwenBridge",
            tempCopy.path, expectedQwenBridgeHelperSHA256, String(expectedQwenBridgeHelperSize), "/private/var/db",
        ] + args
        proc.standardOutput = pipe
        proc.standardError = pipe
        try proc.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        return (proc.terminationStatus, String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
