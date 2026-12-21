// QwenBridgeMain.swift
// Privileged Universal 2 helper & LaunchDaemon CLI for MacOverseas QwenBridge.
// Subcommands:
//   install --config <path>         Install constrained CA, /etc/hosts block, config (0600), and LaunchDaemon
//   update-config --config <path>   Update config (0600) & SIGHUP running daemon without regenerating CA
//   uninstall                       Stop LaunchDaemon, clean /etc/hosts, revoke CA, remove installed files
//   status                          Print JSON status summary
//   serve                           Run HTTPS TLS listener on 127.0.0.1:443 & [::1]:443

import Darwin
import Foundation

private var activeServer: QwenBridgeTLSServer?
private var activeOrchestrator: QwenBridgeOrchestrator?
private var activeSignalSources: [DispatchSourceSignal] = []

@main
struct MacQwenBridgeHelperCLI {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let cmd = args.first else {
            fputs("Usage: MacQwenBridgeHelper <install|update-config|uninstall|status|serve>\n", stderr)
            exit(2)
        }
        do {
            switch cmd {
            case "install":
                let subArgs = Array(args.dropFirst())
                let cfgPath = try parseConfigPath(from: subArgs)
                let deferTrust = subArgs.contains("--defer-trust")
                try runInstall(configInputPath: cfgPath, deferTrust: deferTrust)
            case "update-config":
                let subArgs = Array(args.dropFirst())
                let cfgPath = try parseConfigPath(from: subArgs)
                let deferTrust = subArgs.contains("--defer-trust")
                try runUpdateConfig(configInputPath: cfgPath, deferTrust: deferTrust)
            case "uninstall":
                let skipTrustRemove = args.dropFirst().contains("--skip-trust-remove")
                try runUninstall(skipTrustRemove: skipTrustRemove)
            case "status":
                try runStatus()
            case "serve":
                try runServe()
            default:
                fputs("Unknown subcommand: \(cmd)\n", stderr)
                exit(2)
            }
        } catch {
            fputs("error:\(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func parseConfigPath(from args: [String]) throws -> String {
        guard args.count >= 2, args[0] == "--config", !args[1].isEmpty else {
            throw QwenBridgeCertError.invalidMaterial("缺少 --config <path> 参数")
        }
        return args[1]
    }

    private static func requireRoot() throws {
        guard geteuid() == 0 else {
            throw QwenBridgeCertError.commandFailed("此操作需要管理员（root）权限。")
        }
    }

    private static func verifyParentDirectoriesSecure() throws {
        let fm = FileManager.default
        for dir in ["/Library", "/Library/Application Support", "/Library/Application Support/MacOverseas"] {
            var st = stat()
            if lstat(dir, &st) == 0 {
                guard (st.st_mode & S_IFMT) == S_IFDIR else {
                    throw QwenBridgeCertError.commandFailed("拒绝操作非目录或符号链接路径：\(dir)")
                }
                guard st.st_uid == 0 else {
                    throw QwenBridgeCertError.commandFailed("目录 \(dir) 属主非 root（uid=\(st.st_uid)），已中止以防提权风险。")
                }
            } else if dir == "/Library/Application Support/MacOverseas" {
                try fm.createDirectory(atPath: dir, withIntermediateDirectories: false)
                chown(dir, 0, 0)
                chmod(dir, 0o755)
            }
        }
    }

    private static func ensureNoSymlink(_ path: String) throws {
        var st = stat()
        if lstat(path, &st) == 0, (st.st_mode & S_IFMT) == S_IFLNK {
            throw QwenBridgeCertError.commandFailed("拒绝写入符号链接：\(path)")
        }
    }

    private static func checkPort443Conflict() throws {
        if let conflict = QwenBridgePortInspector.detectLivePort443Conflict() {
            throw QwenBridgeCertError.commandFailed(conflict.encodedHelperError())
        }
    }

    private static func loadIncomingConfig(_ path: String) throws -> QwenBridgeConfig {
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        return try JSONDecoder().decode(QwenBridgeConfig.self, from: data)
    }

    private static func loadInstalledConfig() -> QwenBridgeConfig? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: QwenBridgeConstants.configPath)) else { return nil }
        return try? JSONDecoder().decode(QwenBridgeConfig.self, from: data)
    }

    private static func writeAtomic(_ data: Data, to path: String, mode: mode_t) throws {
        try ensureNoSymlink(path)
        let dir = (path as NSString).deletingLastPathComponent
        let tmp = (dir as NSString).appendingPathComponent(".tmp-\(UUID().uuidString)")
        let fd = open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, mode)
        guard fd >= 0 else {
            throw QwenBridgeCertError.commandFailed("创建临时文件失败（errno=\(errno)）：\(path)")
        }
        var fdOpen = true
        var writeSucceeded = false
        defer {
            if fdOpen {
                _ = close(fd)
            }
            if !writeSucceeded {
                unlink(tmp)
            }
        }
        try data.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return }
            var written = 0
            while written < rawBuf.count {
                let n = Darwin.write(fd, base.advanced(by: written), rawBuf.count - written)
                if n < 0 {
                    if errno == EINTR { continue }
                    throw QwenBridgeCertError.commandFailed("写入文件失败（errno=\(errno)）：\(path)")
                }
                written += n
            }
        }
        _ = fchown(fd, 0, 0)
        _ = fchmod(fd, mode)
        if fsync(fd) != 0 {
            throw QwenBridgeCertError.commandFailed("同步文件落盘失败（errno=\(errno)）：\(path)")
        }
        fdOpen = false
        if close(fd) != 0 {
            throw QwenBridgeCertError.commandFailed("关闭文件失败（errno=\(errno)）：\(path)")
        }
        if rename(tmp, path) != 0 {
            throw QwenBridgeCertError.commandFailed("原子替换文件失败（errno=\(errno)）：\(path)")
        }
        writeSucceeded = true
        let dirFD = open(dir, O_RDONLY)
        if dirFD >= 0 {
            _ = fsync(dirFD)
            _ = close(dirFD)
        }
    }

    private static func withHostsFileLock<T>(_ body: () throws -> T) throws -> T {
        let lockDir = "/Library/Application Support/MacOverseas"
        try? FileManager.default.createDirectory(atPath: lockDir, withIntermediateDirectories: true)
        let lockPath = (lockDir as NSString).appendingPathComponent(".hosts.lock")
        let fd = open(lockPath, O_CREAT | O_RDWR | O_NOFOLLOW, 0o600)
        guard fd >= 0 else {
            return try body()
        }
        defer {
            _ = flock(fd, LOCK_UN)
            _ = close(fd)
        }
        _ = flock(fd, LOCK_EX)
        return try body()
    }

    private static func writeStatusOnly(_ config: QwenBridgeConfig, running: Bool, pid: Int32?, hostsActive: Bool, certTrusted: Bool) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let status = config.toPublicSummary(running: running, pid: pid, hostsActive: hostsActive, certTrusted: certTrusted)
        let statusData = try encoder.encode(status)
        try writeAtomic(statusData, to: QwenBridgeConstants.statusPath, mode: 0o644)
    }

    private static func writeConfigAndStatus(_ config: QwenBridgeConfig, running: Bool, pid: Int32?, hostsActive: Bool, certTrusted: Bool) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let cfgData = try encoder.encode(config)
        try writeAtomic(cfgData, to: QwenBridgeConstants.configPath, mode: 0o600)
        try writeStatusOnly(config, running: running, pid: pid, hostsActive: hostsActive, certTrusted: certTrusted)
    }

    private static func flushDNSCache() {
        _ = runShell("/usr/bin/dscacheutil", ["-flushcache"])
        _ = runShell("/usr/bin/killall", ["-HUP", "mDNSResponder"])
    }

    private static func daemonPID() -> Int32? {
        let (lc, lout) = runShell("/bin/launchctl", ["print", "system/\(QwenBridgeConstants.daemonLabel)"])
        if lc == 0 {
            for line in lout.components(separatedBy: .newlines) {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("pid = ") {
                    let numStr = String(t.dropFirst("pid = ".count)).trimmingCharacters(in: .whitespaces)
                    if let pid = Int32(numStr), pid > 0, kill(pid, 0) == 0 {
                        return pid
                    }
                }
            }
        }
        let (code, out) = runShell("/usr/bin/pgrep", ["-u", "0", "-fx", "\(QwenBridgeConstants.helperInstallPath) serve"])
        guard code == 0 else { return nil }
        for line in out.components(separatedBy: .newlines) {
            if let pid = Int32(line.trimmingCharacters(in: .whitespacesAndNewlines)), pid > 0 {
                return pid
            }
        }
        return nil
    }

    private static func waitForDaemonExit(maxSeconds: Double = 3.5) {
        let deadline = Date().addingTimeInterval(maxSeconds)
        var sentTerm = false
        while Date() < deadline {
            guard let pid = daemonPID() else { return }
            if !sentTerm && deadline.timeIntervalSinceNow < maxSeconds - 1.5 {
                kill(pid, SIGTERM)
                sentTerm = true
            }
            usleep(100_000)
        }
        if let pid = daemonPID() {
            kill(pid, SIGKILL)
            usleep(150_000)
        }
    }

    private static func isExistingCertMaterialHealthy() -> Bool {
        let fm = FileManager.default
        let existingSHA1 = (try? String(contentsOfFile: QwenBridgeConstants.caSHA1Path, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased() ?? ""
        guard fm.fileExists(atPath: QwenBridgeConstants.caCertPath),
              fm.fileExists(atPath: QwenBridgeConstants.leafP12Path),
              fm.fileExists(atPath: QwenBridgeConstants.p12PassPath),
              existingSHA1.count == 40,
              isCertInSystemKeychain(sha1: existingSHA1) else {
            return false
        }
        guard QwenBridgeCertTool.isCertificateValid(atPEMPath: QwenBridgeConstants.caCertPath, minRemainingDays: 30) else {
            return false
        }
        let pass = (try? String(contentsOfFile: QwenBridgeConstants.p12PassPath, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return QwenBridgeCertTool.isPKCS12LeafValid(atP12Path: QwenBridgeConstants.leafP12Path, passphrase: pass, minRemainingDays: 30)
    }

    private static func truncateLogIfNeeded() {
        let path = QwenBridgeConstants.logPath
        let maxBytes: UInt64 = 5 * 1024 * 1024
        let keepBytes = 256 * 1024
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
              let size = attrs[.size] as? UInt64,
              size > maxBytes,
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else {
            return
        }
        let tail = Data(data.suffix(keepBytes))
        try? writeAtomic(tail, to: path, mode: 0o644)
    }

    private static func isCertInSystemKeychain(sha1: String) -> Bool {
        guard sha1.count == 40 else { return false }
        let (code, out) = runShell("/usr/bin/security", ["find-certificate", "-a", "-Z", "-c", "MacOverseas QwenBridge Local CA", "/Library/Keychains/System.keychain"])
        return code == 0 && out.uppercased().contains(sha1.uppercased())
    }

    private static func isCertTrustedInSystemKeychain() -> Bool {
        guard let sha1 = try? String(contentsOfFile: QwenBridgeConstants.caSHA1Path, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased(),
              sha1.count == 40 else { return false }
        guard isCertInSystemKeychain(sha1: sha1) else { return false }
        guard let cert = QwenBridgeTrustTool.loadCertificate(fromPEMPath: QwenBridgeConstants.caCertPath) else { return false }
        return QwenBridgeTrustTool.isTrustedInAdminDomain(cert)
    }

    private static func mirrorPublicCertFiles() throws {
        let caData = try Data(contentsOf: URL(fileURLWithPath: QwenBridgeConstants.caCertPath))
        let sha1Data = try Data(contentsOf: URL(fileURLWithPath: QwenBridgeConstants.caSHA1Path))
        try writeAtomic(caData, to: QwenBridgeConstants.publicCACertPath, mode: 0o644)
        try writeAtomic(sha1Data, to: QwenBridgeConstants.publicCASHA1Path, mode: 0o644)
    }

    private static func hostsBlockActive() -> Bool {
        guard let (content, _) = try? QwenBridgeHostsBlock.readHostsFileLossless(at: "/private/etc/hosts") else { return false }
        return QwenBridgeHostsBlock.containsBlock(in: content)
    }

    // MARK: - install

    private static func runInstall(configInputPath: String, deferTrust: Bool) throws {
        try requireRoot()
        try verifyParentDirectoriesSecure()
        try checkPort443Conflict()

        let incoming = try loadIncomingConfig(configInputPath)
        let merged = incoming.mergedPreservingSecrets(previous: loadInstalledConfig())
        guard !merged.normalizedBaseURL().isEmpty, !merged.effectiveModel.isEmpty else {
            throw QwenBridgeCertError.invalidMaterial("服务商地址或模型名称为空。")
        }

        let fm = FileManager.default
        try ensureNoSymlink(QwenBridgeConstants.baseDirectory)
        try fm.createDirectory(atPath: QwenBridgeConstants.baseDirectory, withIntermediateDirectories: true)
        chown(QwenBridgeConstants.baseDirectory, 0, 0)
        chmod(QwenBridgeConstants.baseDirectory, 0o755)

        try ensureNoSymlink(QwenBridgeConstants.certsDirectory)
        try fm.createDirectory(atPath: QwenBridgeConstants.certsDirectory, withIntermediateDirectories: true)
        chown(QwenBridgeConstants.certsDirectory, 0, 0)
        chmod(QwenBridgeConstants.certsDirectory, 0o700)

        // Stop existing daemon cleanly and wait for port 443 release before replacing binary/certs.
        _ = runShell("/bin/launchctl", ["bootout", "system/\(QwenBridgeConstants.daemonLabel)"])
        waitForDaemonExit()

        // Install our verified binary into root-owned directory.
        let selfPath = CommandLine.arguments[0]
        let selfData = try Data(contentsOf: URL(fileURLWithPath: selfPath))
        try writeAtomic(selfData, to: QwenBridgeConstants.helperInstallPath, mode: 0o755)
        _ = runShell("/usr/bin/xattr", ["-dr", "com.apple.quarantine", QwenBridgeConstants.helperInstallPath])

        // Reuse existing per-machine constrained CA + leaf cert only if intact, present in System.keychain, and >= 30 days valid.
        let hasExistingCertMaterial = isExistingCertMaterialHealthy()

        if !hasExistingCertMaterial {
            revokeExistingCAIfPresent(skipTrustRemove: deferTrust)
            let mat = try QwenBridgeCertTool.generateConstrainedCertificates(in: QwenBridgeConstants.certsDirectory)
            chown(mat.caCertPath, 0, 0); chmod(mat.caCertPath, 0o644)
            chown(mat.leafP12Path, 0, 0); chmod(mat.leafP12Path, 0o600)
            try writeAtomic(Data(mat.p12Passphrase.utf8), to: QwenBridgeConstants.p12PassPath, mode: 0o600)
            try writeAtomic(Data(mat.caSHA1Hex.utf8), to: QwenBridgeConstants.caSHA1Path, mode: 0o644)
            try mirrorPublicCertFiles()

            if deferTrust {
                // Add cert to System.keychain headlessly as root; the GUI app applies Admin Trust Settings
                // in its interactive Aqua session via SecTrustSettingsSetTrustSettings (avoids osascript -60008).
                if !isCertInSystemKeychain(sha1: mat.caSHA1Hex) {
                    let (ac, aout) = runShell("/usr/bin/security", [
                        "add-certificates", "-k", "/Library/Keychains/System.keychain", mat.caCertPath,
                    ])
                    guard ac == 0 else {
                        throw QwenBridgeCertError.commandFailed("写入系统钥匙串证书失败：\(aout)")
                    }
                }
            } else {
                let (tc, tout) = runShell("/usr/bin/security", [
                    "add-trusted-cert", "-d", "-r", "trustRoot",
                    "-k", "/Library/Keychains/System.keychain",
                    mat.caCertPath,
                ])
                guard tc == 0 else {
                    throw QwenBridgeCertError.commandFailed("写入系统级 CA 信任失败：\(tout)")
                }
            }
        } else {
            try mirrorPublicCertFiles()
            if !deferTrust && !isCertTrustedInSystemKeychain() {
                let (tc, tout) = runShell("/usr/bin/security", [
                    "add-trusted-cert", "-d", "-r", "trustRoot",
                    "-k", "/Library/Keychains/System.keychain",
                    QwenBridgeConstants.caCertPath,
                ])
                guard tc == 0 else {
                    throw QwenBridgeCertError.commandFailed("写入系统级 CA 信任失败：\(tout)")
                }
            }
        }

        // Clean up any legacy leaf cert/key imported into System.keychain by older builds (before
        // kSecImportToMemoryOnly) so System.keychain stays spotless and never holds stale ACL keys.
        cleanupLegacyLeafIdentityFromSystemKeychain()

        // Write config (0600) & initial status (0644).
        let alreadyTrusted = isCertTrustedInSystemKeychain()
        try writeConfigAndStatus(merged, running: false, pid: nil, hostsActive: false, certTrusted: alreadyTrusted)

        // Apply /private/etc/hosts marker block atomically under lock without losing non-UTF-8 lines.
        try withHostsFileLock {
            let (origHosts, enc) = try QwenBridgeHostsBlock.readHostsFileLossless(at: "/private/etc/hosts")
            let updatedHosts = QwenBridgeHostsBlock.applyBlock(to: origHosts)
            try writeAtomic(QwenBridgeHostsBlock.encodeHostsContent(updatedHosts, encoding: enc), to: "/private/etc/hosts", mode: 0o644)
        }
        flushDNSCache()

        // Install & bootstrap LaunchDaemon.
        let plistDict: [String: Any] = [
            "Label": QwenBridgeConstants.daemonLabel,
            "ProgramArguments": [QwenBridgeConstants.helperInstallPath, "serve"],
            "RunAtLoad": true,
            "KeepAlive": true,
            "StandardOutPath": QwenBridgeConstants.logPath,
            "StandardErrorPath": QwenBridgeConstants.logPath,
        ]
        let plistData = try PropertyListSerialization.data(fromPropertyList: plistDict, format: .xml, options: 0)
        try writeAtomic(plistData, to: QwenBridgeConstants.daemonPlistPath, mode: 0o644)

        let (bc, bout) = runShell("/bin/launchctl", ["bootstrap", "system", QwenBridgeConstants.daemonPlistPath])
        if bc != 0 {
            let (pc, _) = runShell("/bin/launchctl", ["print", "system/\(QwenBridgeConstants.daemonLabel)"])
            if pc != 0 {
                throw QwenBridgeCertError.commandFailed("启动千问桥接守护进程失败：\(bout)")
            }
        }

        // Wait up to 4 seconds for daemon PID to appear.
        var pid: Int32?
        for _ in 0..<20 {
            if let p = daemonPID() { pid = p; break }
            usleep(200_000)
        }
        let trusted = isCertTrustedInSystemKeychain()
        let hostsOK = hostsBlockActive()
        try writeConfigAndStatus(merged, running: pid != nil, pid: pid, hostsActive: hostsOK, certTrusted: trusted)
        guard let pid else {
            throw QwenBridgeCertError.commandFailed("守护进程未能在 443 端口启动，请检查日志 \(QwenBridgeConstants.logPath)。")
        }
        let needTrustFlag = (deferTrust && !trusted) ? 1 : 0
        print("installed|pid:\(pid)|model:\(merged.effectiveModel)|need_trust:\(needTrustFlag)")
    }

    // MARK: - update-config

    private static func isInstalledBinaryUpToDate() -> Bool {
        guard let currentData = try? Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[0])),
              let installedData = try? Data(contentsOf: URL(fileURLWithPath: QwenBridgeConstants.helperInstallPath)) else {
            return false
        }
        return currentData == installedData
    }

    private static func runUpdateConfig(configInputPath: String, deferTrust: Bool) throws {
        try requireRoot()
        let incoming = try loadIncomingConfig(configInputPath)
        let merged = incoming.mergedPreservingSecrets(previous: loadInstalledConfig())
        guard !merged.normalizedBaseURL().isEmpty, !merged.effectiveModel.isEmpty else {
            throw QwenBridgeCertError.invalidMaterial("服务商地址或模型名称为空。")
        }

        // Only take the zero-downtime SIGHUP fast-path when binary, hosts block, public CA mirror,
        // and certificate validity are all healthy; otherwise run full self-healing install.
        let canHotReload = daemonPID() != nil
            && isInstalledBinaryUpToDate()
            && hostsBlockActive()
            && FileManager.default.fileExists(atPath: QwenBridgeConstants.publicCACertPath)
            && isExistingCertMaterialHealthy()
        if canHotReload, let pid = daemonPID() {
            let trusted = isCertTrustedInSystemKeychain()
            try writeConfigAndStatus(merged, running: true, pid: pid, hostsActive: true, certTrusted: trusted)
            kill(pid, SIGHUP)
            let needTrustFlag = (deferTrust && !trusted) ? 1 : 0
            print("updated|pid:\(pid)|model:\(merged.effectiveModel)|need_trust:\(needTrustFlag)")
        } else {
            try runInstall(configInputPath: configInputPath, deferTrust: deferTrust)
        }
    }

    // MARK: - uninstall

    private static func cleanupLegacyLeafIdentityFromSystemKeychain() {
        let (code, out) = runShell("/usr/bin/security", [
            "find-certificate", "-a", "-Z", "-c", QwenBridgeConstants.siriHost, "-p",
            "/Library/Keychains/System.keychain",
        ])
        guard code == 0 else { return }
        let sha1s = QwenBridgeCertTool.extractMacOverseasLeafCertSHA1s(fromSecurityFindOutput: out)
        for sha1 in sha1s {
            let (idCode, _) = runShell("/usr/bin/security", [
                "delete-identity", "-Z", sha1, "/Library/Keychains/System.keychain",
            ])
            if idCode != 0 {
                _ = runShell("/usr/bin/security", [
                    "delete-certificate", "-Z", sha1, "/Library/Keychains/System.keychain",
                ])
            }
        }
    }

    private static func revokeExistingCAIfPresent(skipTrustRemove: Bool) {
        let fm = FileManager.default
        if !skipTrustRemove && fm.fileExists(atPath: QwenBridgeConstants.caCertPath) {
            _ = runShell("/usr/bin/security", ["remove-trusted-cert", "-d", QwenBridgeConstants.caCertPath])
        }
        var sha1s = Set<String>()
        if let sha1 = try? String(contentsOfFile: QwenBridgeConstants.caSHA1Path, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased(),
           sha1.count == 40 {
            sha1s.insert(sha1)
        }
        // Sweep any orphaned MacOverseas QwenBridge Local CA certificates in System.keychain even if ca.sha1 was deleted.
        let (fc, fout) = runShell("/usr/bin/security", [
            "find-certificate", "-a", "-Z", "-c", "MacOverseas QwenBridge Local CA",
            "/Library/Keychains/System.keychain",
        ])
        if fc == 0 {
            for line in fout.components(separatedBy: .newlines) {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("SHA-1 hash:") {
                    let h = t.dropFirst("SHA-1 hash:".count).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                    if h.count == 40 { sha1s.insert(h) }
                }
            }
        }
        for sha1 in sha1s {
            _ = runShell("/usr/bin/security", ["delete-certificate", "-Z", sha1, "/Library/Keychains/System.keychain"])
        }
    }

    private static func runUninstall(skipTrustRemove: Bool) throws {
        try requireRoot()
        _ = runShell("/bin/launchctl", ["bootout", "system/\(QwenBridgeConstants.daemonLabel)"])
        waitForDaemonExit()

        let fm = FileManager.default
        if fm.fileExists(atPath: QwenBridgeConstants.daemonPlistPath) {
            try? fm.removeItem(atPath: QwenBridgeConstants.daemonPlistPath)
        }

        // Remove our dedicated /private/etc/hosts marker block losslessly under lock.
        try withHostsFileLock {
            let (origHosts, enc) = try QwenBridgeHostsBlock.readHostsFileLossless(at: "/private/etc/hosts")
            if QwenBridgeHostsBlock.containsBlock(in: origHosts) {
                let cleaned = QwenBridgeHostsBlock.removeBlock(from: origHosts)
                try writeAtomic(QwenBridgeHostsBlock.encodeHostsContent(cleaned, encoding: enc), to: "/private/etc/hosts", mode: 0o644)
            }
        }
        flushDNSCache()

        // Revoke and delete ONLY our exact constrained CA and any legacy leaf identity from System.keychain.
        cleanupLegacyLeafIdentityFromSystemKeychain()
        revokeExistingCAIfPresent(skipTrustRemove: skipTrustRemove)

        if fm.fileExists(atPath: QwenBridgeConstants.logPath) {
            try? fm.removeItem(atPath: QwenBridgeConstants.logPath)
        }
        if fm.fileExists(atPath: QwenBridgeConstants.baseDirectory) {
            try? fm.removeItem(atPath: QwenBridgeConstants.baseDirectory)
        }
        print("uninstalled")
    }

    // MARK: - status

    private static func runStatus() throws {
        let fm = FileManager.default
        let installed = fm.fileExists(atPath: QwenBridgeConstants.helperInstallPath)
            || fm.fileExists(atPath: QwenBridgeConstants.daemonPlistPath)
            || hostsBlockActive()
        let pid = daemonPID()
        let summary: QwenBridgePublicStatus
        if let cfg = loadInstalledConfig() {
            summary = cfg.toPublicSummary(
                running: pid != nil,
                pid: pid,
                hostsActive: hostsBlockActive(),
                certTrusted: isCertTrustedInSystemKeychain()
            )
        } else {
            var empty = QwenBridgePublicStatus.notInstalled
            empty.installed = installed
            empty.running = pid != nil
            empty.pid = pid
            empty.hostsActive = hostsBlockActive()
            empty.certTrusted = isCertTrustedInSystemKeychain()
            summary = empty
        }
        let data = try JSONEncoder().encode(summary)
        print(String(decoding: data, as: UTF8.self))
    }

    // MARK: - serve

    private static func runServe() throws {
        try requireRoot()
        truncateLogIfNeeded()
        let config = loadInstalledConfig() ?? .defaultConfig
        let pass = try String(contentsOfFile: QwenBridgeConstants.p12PassPath, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let identity = try QwenBridgeCertTool.loadSecIdentity(p12Path: QwenBridgeConstants.leafP12Path, passphrase: pass)
        let orchestrator = QwenBridgeOrchestrator(config: config)
        let server = QwenBridgeTLSServer(identity: identity, orchestrator: orchestrator)
        try server.start(port: 443, bindIPv6: true)

        activeOrchestrator = orchestrator
        activeServer = server

        // Update status.json only (never rewrite config.json from the daemon to avoid clobbering updates or leaking secrets).
        try? writeStatusOnly(config, running: true, pid: getpid(), hostsActive: hostsBlockActive(), certTrusted: isCertTrustedInSystemKeychain())

        // Install SIGHUP handler for zero-downtime config hot-reload.
        signal(SIGHUP, SIG_IGN)
        let hupSource = DispatchSource.makeSignalSource(signal: SIGHUP, queue: .main)
        hupSource.setEventHandler {
            if let fresh = loadInstalledConfig() {
                activeOrchestrator?.updateConfig(fresh)
                try? writeStatusOnly(fresh, running: true, pid: getpid(), hostsActive: hostsBlockActive(), certTrusted: isCertTrustedInSystemKeychain())
                fputs("[QwenBridge] Reloaded config: \(fresh.provider.rawValue)/\(fresh.effectiveModel)\n", stderr)
            }
        }
        hupSource.resume()

        // Install SIGTERM handler for clean shutdown.
        signal(SIGTERM, SIG_IGN)
        let termSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        termSource.setEventHandler {
            activeServer?.stop()
            exit(0)
        }
        termSource.resume()
        activeSignalSources = [hupSource, termSource]

        fputs("[QwenBridge] Listening on 127.0.0.1:443 & [::1]:443 (pid=\(getpid()), provider=\(config.provider.rawValue), model=\(config.effectiveModel))\n", stderr)
        dispatchMain()
    }

    @discardableResult
    private static func runShell(_ executable: String, _ args: [String]) -> (Int32, String) {
        let proc = Process()
        let pipe = Pipe()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return (proc.terminationStatus, String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
        } catch {
            return (1, error.localizedDescription)
        }
    }
}
