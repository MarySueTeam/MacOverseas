import Darwin
import Foundation
import Security

let appVersionString = "1.3.2"
let appAgent = "MacOverseas/1.3.2 (macOS companion guide)"

// MARK: - Live Background Network Prober (Non-blocking, Serialized DNS, Dual-Verified MITM)

private final class AppleTLSMITMInspector: NSObject, URLSessionDelegate, URLSessionTaskDelegate {
    private let lock = NSLock()
    private var inspectedIssuer: String?
    private var detectedNonApple = false
    private var taskTimings: [Int: (handshakeMs: Int?, totalMs: Int?)] = [:]

    func result() -> (detected: Bool, issuer: String?) {
        lock.lock()
        defer { lock.unlock() }
        return (detectedNonApple, inspectedIssuer)
    }

    func timings(forTaskID id: Int) -> (handshakeMs: Int?, totalMs: Int?) {
        lock.lock()
        defer { lock.unlock() }
        return taskTimings[id] ?? (nil, nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        let totalMs = Int((metrics.taskInterval.duration * 1000.0).rounded())
        var handshakeMs: Int?
        if let tx = metrics.transactionMetrics.last {
            if let start = tx.connectStartDate, let end = tx.secureConnectionEndDate ?? tx.connectEndDate {
                let delta = end.timeIntervalSince(start)
                if delta >= 0 {
                    handshakeMs = Int((delta * 1000.0).rounded())
                }
            } else if let start = tx.domainLookupStartDate, let end = tx.responseStartDate {
                let delta = end.timeIntervalSince(start)
                if delta >= 0 {
                    handshakeMs = Int((delta * 1000.0).rounded())
                }
            }
        }
        lock.lock()
        taskTimings[task.taskIdentifier] = (handshakeMs, totalMs)
        lock.unlock()
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        let host = challenge.protectionSpace.host.lowercased()
        if host.hasSuffix(".apple.com") || host.hasSuffix(".icloud.com") {
            let trusted = SecTrustEvaluateWithError(trust, nil)
            if let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], !chain.isEmpty {
                let summaries = chain.compactMap { SecCertificateCopySubjectSummary($0) as String? }
                let inspection = CompanionParsers.inspectAppleTLSChain(summaries: summaries, trusted: trusted)
                lock.lock()
                if inspection.detected {
                    detectedNonApple = true
                    inspectedIssuer = inspection.issuer ?? inspectedIssuer
                } else if inspectedIssuer == nil {
                    inspectedIssuer = inspection.issuer
                }
                lock.unlock()
            }
        }
        completionHandler(.performDefaultHandling, nil)
    }
}

enum LiveNetworkProber {
    private static let dnsQueue = DispatchQueue(label: "com.chuupiaye.macoverseas.dns")
    private static let stateLock = NSLock()
    private static var fakeIPInFlight = false
    private static var lastFakeIP = false
    private static var lastCDNFakeIP = false

    static func detectFakeIPAsync(completion: @escaping (Bool, Bool) -> Void) {
        stateLock.lock()
        if fakeIPInFlight {
            let cached = lastFakeIP
            let cachedCDN = lastCDNFakeIP
            stateLock.unlock()
            completion(cached, cachedCDN)
            return
        }
        fakeIPInFlight = true
        stateLock.unlock()

        dnsQueue.async {
            func resolvesToFakeIP(_ host: String) -> Bool {
                var hints = addrinfo()
                hints.ai_family = AF_INET
                hints.ai_socktype = SOCK_STREAM
                var res: UnsafeMutablePointer<addrinfo>?
                guard getaddrinfo(host, nil, &hints, &res) == 0, let first = res else { return false }
                defer { freeaddrinfo(res) }
                var cur: UnsafeMutablePointer<addrinfo>? = first
                while let p = cur {
                    if let sa = p.pointee.ai_addr {
                        var addr = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                        var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        if inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil,
                           CompanionParsers.isFakeIPv4(String(cString: buf)) {
                            return true
                        }
                    }
                    cur = p.pointee.ai_next
                }
                return false
            }

            let hosts = ["guzzoni.apple.com", "cp4.cloudflare.com", "apple-relay.cloudflare.com"]
            var detected = false
            for host in hosts where !detected {
                if resolvesToFakeIP(host) { detected = true }
            }
            let cdnFakeIP = resolvesToFakeIP("updates.cdn-apple.com")
            stateLock.lock()
            lastFakeIP = detected
            lastCDNFakeIP = cdnFakeIP
            fakeIPInFlight = false
            stateLock.unlock()
            completion(detected, cdnFakeIP)
        }
    }

    private static func classifySimpleProbe(resp: URLResponse?, err: Error?) -> ProbeOutcome {
        if let nsErr = err as NSError? {
            if nsErr.domain == NSURLErrorDomain && (nsErr.code == NSURLErrorTimedOut || nsErr.code == NSURLErrorCancelled) {
                return .timeout
            }
            return .failed(detail: L("连接失败", ja: "接続失敗", en: "Connection failed"))
        }
        if let http = resp as? HTTPURLResponse {
            switch http.statusCode {
            case 200...402, 404:
                return .ok(detail: L("连通", ja: "接続OK", en: "Reachable"))
            case 403, 407, 429, 451:
                return .blocked(detail: "HTTP \(http.statusCode)")
            default:
                return .failed(detail: "HTTP \(http.statusCode)")
            }
        }
        return .failed(detail: L("无响应", ja: "応答なし", en: "No response"))
    }

    private static func classifyMapsProbe(resp: URLResponse?, err: Error?) -> ProbeOutcome {
        if let nsErr = err as NSError? {
            if nsErr.domain == NSURLErrorDomain && (nsErr.code == NSURLErrorTimedOut || nsErr.code == NSURLErrorCancelled) {
                return .timeout
            }
            return .failed(detail: L("连接失败", ja: "接続失敗", en: "Connection failed"))
        }
        if let http = resp as? HTTPURLResponse {
            var headers: [String: String] = [:]
            for (k, v) in http.allHeaderFields {
                if let ks = k as? String {
                    headers[ks] = String(describing: v)
                }
            }
            return CompanionParsers.classifyMapsTileResponse(statusCode: http.statusCode, headers: headers)
        }
        return .failed(detail: L("无响应", ja: "応答なし", en: "No response"))
    }

    static func runAllProbes(timeout: TimeInterval = 6.5, completion: @escaping (NetworkProbeSnapshot) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let proxyMode = LocalSystemInspector.detectProxyMode()
            let customCAs = LocalSystemInspector.countCustomTrustedCAs()
            let ipv6Risk = LocalSystemInspector.detectIPv6BypassRisk(proxyMode: proxyMode)

            let mitmDelegate = AppleTLSMITMInspector()
            let cfg = URLSessionConfiguration.ephemeral
            cfg.urlCache = nil
            cfg.httpCookieStorage = nil
            cfg.urlCredentialStorage = nil
            cfg.timeoutIntervalForRequest = timeout
            let session = URLSession(configuration: cfg, delegate: mitmDelegate, delegateQueue: nil)

            let directSession: URLSession? = {
                guard proxyMode == .systemProxyOnly else { return nil }
                let dcfg = URLSessionConfiguration.ephemeral
                dcfg.urlCache = nil
                dcfg.httpCookieStorage = nil
                dcfg.urlCredentialStorage = nil
                dcfg.timeoutIntervalForRequest = timeout
                dcfg.connectionProxyDictionary = [:]
                return URLSession(configuration: dcfg)
            }()

            let group = DispatchGroup()
            let lock = NSLock()
            var pepCode: String?
            var pepDirectCode: String?
            var maps19Outcome: ProbeOutcome = .timeout
            var maps21Outcome: ProbeOutcome = .timeout
            var siriOutcome: ProbeOutcome = .timeout
            var pccCFOutcome: ProbeOutcome = .timeout
            var pccFastlyOutcome: ProbeOutcome = .timeout
            var chatgptOutcome: ProbeOutcome = .timeout
            var relayOutcome: ProbeOutcome = .timeout
            var cfLoc: String?
            var cfColo: String?
            var cfWarp: String?
            var cfRawIP: String?
            var cleanOutcome: ProbeOutcome = .timeout
            var cleanSource: String?
            var cleanRawIP: String?
            var cleanCC: String?
            var cleanRegion: String?
            var cleanCity: String?
            var cleanASN: Int?
            var cleanOrg: String?
            var cleanFraud: Int?
            var cleanResidential: Bool?
            var cleanBroadcast: Bool?
            var fakeIP = false
            var cdnFakeIP = false
            var cdnStatusCode: Int?
            var cdnHeaders: [String: String] = [:]
            var cdnErrorDetail: String? = L("超时", ja: "タイムアウト", en: "Timed out")
            var cdnTaskID: Int = -1
            var cdnWallMs: Int?
            var finished = false
            var tasks: [URLSessionDataTask] = []

            func req(_ url: String, method: String) -> URLRequest {
                var r = URLRequest(url: URL(string: url)!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
                r.httpMethod = method
                r.setValue(appAgent, forHTTPHeaderField: "User-Agent")
                return r
            }

            group.enter()
            detectFakeIPAsync { v, cdnV in
                lock.lock()
                fakeIP = v
                cdnFakeIP = cdnV
                lock.unlock()
                group.leave()
            }

            group.enter()
            let t1 = session.dataTask(with: req("https://gspe1-ssl.ls.apple.com/pep/gcc", method: "GET")) { data, resp, err in
                if err == nil, let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode), let data {
                    let raw = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                    if raw.count == 2 && raw.unicodeScalars.allSatisfy({ $0.value >= 65 && $0.value <= 90 }) {
                        lock.lock(); pepCode = raw; lock.unlock()
                    }
                }
                group.leave()
            }
            var allTasks: [URLSessionDataTask] = [t1]

            if let directSession {
                group.enter()
                let td = directSession.dataTask(with: req("https://gspe1-ssl.ls.apple.com/pep/gcc", method: "GET")) { data, resp, err in
                    if err == nil, let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode), let data {
                        let raw = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                        if raw.count == 2 && raw.unicodeScalars.allSatisfy({ $0.value >= 65 && $0.value <= 90 }) {
                            lock.lock(); pepDirectCode = raw; lock.unlock()
                        }
                    }
                    group.leave()
                }
                allTasks.append(td)
            }

            // Also probe gs-loc.apple.com specifically so legacy wloc HTTPS MITM is caught by AppleTLSMITMInspector.
            group.enter()
            let tLoc = session.dataTask(with: req("https://gs-loc.apple.com/", method: "HEAD")) { _, _, _ in
                group.leave()
            }
            allTasks.append(tLoc)

            group.enter()
            let t2 = session.dataTask(with: req("https://gspe19-ssl.ls.apple.com/", method: "HEAD")) { _, resp, err in
                let outcome = classifyMapsProbe(resp: resp, err: err)
                lock.lock(); maps19Outcome = outcome; lock.unlock()
                group.leave()
            }
            allTasks.append(t2)

            group.enter()
            let t2b = session.dataTask(with: req("https://gspe21-ssl.ls.apple.com/", method: "HEAD")) { _, resp, err in
                let outcome = classifyMapsProbe(resp: resp, err: err)
                lock.lock(); maps21Outcome = outcome; lock.unlock()
                group.leave()
            }
            allTasks.append(t2b)

            group.enter()
            let t3 = session.dataTask(with: req("https://guzzoni.apple.com/", method: "HEAD")) { _, resp, err in
                let outcome = classifySimpleProbe(resp: resp, err: err)
                lock.lock(); siriOutcome = outcome; lock.unlock()
                group.leave()
            }
            allTasks.append(t3)

            group.enter()
            let t4 = session.dataTask(with: req("https://apple-relay.cloudflare.com/", method: "HEAD")) { _, resp, err in
                let outcome = classifySimpleProbe(resp: resp, err: err)
                lock.lock(); pccCFOutcome = outcome; lock.unlock()
                group.leave()
            }
            allTasks.append(t4)

            group.enter()
            let t5 = session.dataTask(with: req("https://apple-relay.fastly-edge.com/", method: "HEAD")) { _, resp, err in
                let outcome = classifySimpleProbe(resp: resp, err: err)
                lock.lock(); pccFastlyOutcome = outcome; lock.unlock()
                group.leave()
            }
            allTasks.append(t5)

            group.enter()
            let t6 = session.dataTask(with: req("https://chatgpt.com/cdn-cgi/trace", method: "GET")) { data, resp, err in
                let outcome: ProbeOutcome
                var trace: (loc: String?, colo: String?, warp: String?, ip: String?) = (nil, nil, nil, nil)
                if let nsErr = err as NSError? {
                    let timedOut = nsErr.domain == NSURLErrorDomain && (nsErr.code == NSURLErrorTimedOut || nsErr.code == NSURLErrorCancelled)
                    outcome = timedOut ? .timeout : .failed(detail: L("连接失败", ja: "接続失敗", en: "Connection failed"))
                } else if let http = resp as? HTTPURLResponse {
                    let body = data.map { String(decoding: $0, as: UTF8.self) } ?? ""
                    trace = CompanionParsers.parseCloudflareTrace(body)
                    outcome = CompanionParsers.classifyChatGPTTrace(statusCode: http.statusCode, body: body)
                } else {
                    outcome = .failed(detail: L("无响应", ja: "応答なし", en: "No response"))
                }
                lock.lock()
                chatgptOutcome = outcome
                cfLoc = trace.loc
                cfColo = trace.colo
                cfWarp = trace.warp
                cfRawIP = trace.ip
                lock.unlock()
                group.leave()
            }
            allTasks.append(t6)

            group.enter()
            var ipPureReq = req("https://my.ippure.com/v1/info", method: "GET")
            ipPureReq.timeoutInterval = min(4.2, timeout)
            ipPureReq.setValue("application/json", forHTTPHeaderField: "Accept")
            let t8 = session.dataTask(with: ipPureReq) { data, resp, err in
                if err == nil,
                   let http = resp as? HTTPURLResponse,
                   (200...299).contains(http.statusCode),
                   let data,
                   let parsed = CompanionParsers.parseIPPureJSON(data) {
                    lock.lock()
                    cleanOutcome = .ok(detail: "IPPure")
                    cleanSource = "IPPure"
                    cleanRawIP = parsed.rawIP
                    cleanCC = parsed.countryCode
                    cleanRegion = parsed.region
                    cleanCity = parsed.city
                    cleanASN = parsed.asn
                    cleanOrg = parsed.org
                    cleanFraud = parsed.fraudScore
                    cleanResidential = parsed.isResidential
                    cleanBroadcast = parsed.isBroadcast
                    lock.unlock()
                    group.leave()
                    return
                }
                // Fallback to ipinfo.io when IPPure is unreachable or rate-limited (guarded against watchdog race)
                var fbReq = req("https://ipinfo.io/json", method: "GET")
                fbReq.timeoutInterval = min(2.5, timeout)
                fbReq.setValue("application/json", forHTTPHeaderField: "Accept")
                lock.lock()
                if finished {
                    lock.unlock()
                    group.leave()
                    return
                }
                let tfb = session.dataTask(with: fbReq) { fbData, fbResp, fbErr in
                    if fbErr == nil,
                       let http = fbResp as? HTTPURLResponse,
                       (200...299).contains(http.statusCode),
                       let fbData,
                       let parsed = CompanionParsers.parseIPInfoJSON(fbData) {
                        lock.lock()
                        cleanOutcome = .ok(detail: "ipinfo")
                        cleanSource = "ipinfo"
                        cleanRawIP = parsed.rawIP
                        cleanCC = parsed.countryCode
                        cleanRegion = parsed.region
                        cleanCity = parsed.city
                        cleanASN = parsed.asn
                        cleanOrg = parsed.org
                        lock.unlock()
                    } else {
                        let out: ProbeOutcome
                        if let nsErr = (fbErr ?? err) as NSError?,
                           nsErr.domain == NSURLErrorDomain,
                           (nsErr.code == NSURLErrorTimedOut || nsErr.code == NSURLErrorCancelled) {
                            out = .timeout
                        } else if let http = (fbResp ?? resp) as? HTTPURLResponse {
                            out = .failed(detail: "HTTP \(http.statusCode)")
                        } else {
                            out = .failed(detail: L("连接失败", ja: "接続失敗", en: "Connection failed"))
                        }
                        lock.lock(); cleanOutcome = out; lock.unlock()
                    }
                    group.leave()
                }
                tasks.append(tfb)
                lock.unlock()
                tfb.resume()
            }
            allTasks.append(t8)

            group.enter()
            // mask.icloud.com / mask-h2.icloud.com are MASQUE ingress proxies that reject plain HTTPS
            // ClientHellos with TLS Alert 40 (handshake_failure) even on clean US networks.
            // Probe mask-api.icloud.com (standard HTTPS Private Relay API endpoint) instead.
            let t7 = session.dataTask(with: req("https://mask-api.icloud.com/", method: "HEAD")) { _, resp, err in
                let outcome = classifySimpleProbe(resp: resp, err: err)
                lock.lock(); relayOutcome = outcome; lock.unlock()
                group.leave()
            }
            allTasks.append(t7)

            group.enter()
            let cdnStart = Date()
            let t9 = session.dataTask(with: req("https://updates.cdn-apple.com/", method: "HEAD")) { _, resp, err in
                let wallMs = Int((Date().timeIntervalSince(cdnStart) * 1000.0).rounded())
                var sc: Int?
                var hdrs: [String: String] = [:]
                var errStr: String?
                if let nsErr = err as NSError? {
                    let timedOut = nsErr.domain == NSURLErrorDomain && (nsErr.code == NSURLErrorTimedOut || nsErr.code == NSURLErrorCancelled)
                    errStr = timedOut ? L("超时", ja: "タイムアウト", en: "Timed out") : L("连接失败", ja: "接続失敗", en: "Connection failed")
                } else if let http = resp as? HTTPURLResponse {
                    sc = http.statusCode
                    for (k, v) in http.allHeaderFields {
                        if let ks = k as? String { hdrs[ks] = String(describing: v) }
                    }
                } else {
                    errStr = L("无响应", ja: "応答なし", en: "No response")
                }
                lock.lock()
                cdnStatusCode = sc
                cdnHeaders = hdrs
                cdnErrorDetail = errStr
                cdnWallMs = wallMs
                lock.unlock()
                group.leave()
            }
            cdnTaskID = t9.taskIdentifier
            allTasks.append(t9)

            lock.lock(); tasks = allTasks; lock.unlock()
            allTasks.forEach { $0.resume() }

            let finishOnce: (Bool) -> Void = { timedOut in
                lock.lock()
                if finished { lock.unlock(); return }
                finished = true
                let mapsCombined: ProbeOutcome = maps21Outcome.isOK ? maps21Outcome : (maps19Outcome.isOK ? maps19Outcome : maps21Outcome)
                let pccCombined: ProbeOutcome = pccCFOutcome.isOK ? pccCFOutcome : (pccFastlyOutcome.isOK ? pccFastlyOutcome : pccCFOutcome)
                let mitmRes = mitmDelegate.result()
                let verifiedMITM = mitmRes.detected
                let splitExit = (cleanRawIP != nil && cfRawIP != nil && cleanRawIP != cfRawIP)
                let maskedExitIP = CompanionParsers.maskIPAddress(cleanRawIP ?? cfRawIP)
                let cleanlinessSnap = ProxyCleanlinessSnapshot(
                    status: cleanOutcome,
                    sourceName: cleanSource,
                    maskedIP: maskedExitIP,
                    countryCode: cleanCC,
                    regionName: cleanRegion,
                    cityName: cleanCity,
                    asn: cleanASN,
                    organization: cleanOrg,
                    fraudScore: cleanFraud,
                    isResidential: cleanResidential,
                    isBroadcast: cleanBroadcast,
                    cloudflareLoc: cfLoc,
                    cloudflareColo: cfColo,
                    cloudflareWarp: cfWarp,
                    splitExitIPDetected: splitExit
                )
                let cdnMetrics = mitmDelegate.timings(forTaskID: cdnTaskID)
                let appleCDNSnap = CompanionParsers.classifyAppleCDNProbe(
                    statusCode: cdnStatusCode,
                    headers: cdnHeaders,
                    handshakeMs: cdnMetrics.handshakeMs,
                    totalMs: cdnMetrics.totalMs ?? cdnWallMs,
                    fakeIP: cdnFakeIP,
                    errorDetail: cdnErrorDetail,
                    allowSlowProxyHeuristic: proxyMode != .directOrRouter || cdnFakeIP
                )
                let snap = NetworkProbeSnapshot(
                    pepGcc: pepCode,
                    pepGccDirect: pepDirectCode,
                    mapsTile: mapsCombined,
                    siri: siriOutcome,
                    pccRelay: pccCombined,
                    chatgpt: chatgptOutcome,
                    privateRelay: relayOutcome,
                    fakeIPDetected: fakeIP,
                    ipv6BypassRisk: ipv6Risk,
                    customTrustedCACount: customCAs,
                    appleMITMDetected: verifiedMITM,
                    appleTLSIssuer: mitmRes.issuer,
                    proxyMode: proxyMode,
                    cleanliness: cleanlinessSnap,
                    appleCDN: appleCDNSnap
                )
                lock.unlock()
                if timedOut {
                    session.invalidateAndCancel()
                    directSession?.invalidateAndCancel()
                } else {
                    session.finishTasksAndInvalidate()
                    directSession?.finishTasksAndInvalidate()
                }
                DispatchQueue.main.async { completion(snap) }
            }

            group.notify(queue: .global(qos: .userInitiated)) {
                finishOnce(false)
            }
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeout + 0.5) {
                finishOnce(true)
                lock.lock(); let pending = tasks; lock.unlock()
                pending.forEach { $0.cancel() }
            }
        }
    }
}
