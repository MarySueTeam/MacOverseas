// QwenBridgeServer.swift
// Native macOS Network.framework TLS HTTP/1.1 server, Qwen request orchestrator,
// and /etc/hosts-bypassing transparent upstream passthrough for MacOverseas QwenBridge.

import Darwin
import Foundation
import Network
import Security

// MARK: - HTTP/1.1 Request & Response Primitives

struct QwenHTTPRequest {
    let method: String
    let path: String
    let httpVersion: String
    let headers: [String: String] // lowercased keys
    let rawHeaders: [(String, String)]
    let body: Data

    var host: String {
        let raw = headers["host"] ?? ""
        if raw.hasPrefix("["), let end = raw.firstIndex(of: "]") {
            return String(raw[raw.index(after: raw.startIndex)..<end]).lowercased()
        }
        return (raw.split(separator: ":", maxSplits: 1).first.map(String.init) ?? raw)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }
}

struct QwenHTTPResponse {
    let statusCode: Int
    let reason: String
    let headers: [(String, String)]
    let body: Data

    func serialize() -> Data {
        var out = "HTTP/1.1 \(statusCode) \(reason)\r\n"
        var hasContentLength = false
        var hasConnection = false
        for (k, v) in headers {
            if k.lowercased() == "content-length" { hasContentLength = true }
            if k.lowercased() == "connection" { hasConnection = true }
            out += "\(k): \(v)\r\n"
        }
        if !hasContentLength {
            out += "Content-Length: \(body.count)\r\n"
        }
        if !hasConnection {
            out += "Connection: close\r\n"
        }
        out += "\r\n"
        var data = Data(out.utf8)
        data.append(body)
        return data
    }

    static func sse(_ sseText: String) -> QwenHTTPResponse {
        QwenHTTPResponse(
            statusCode: 200,
            reason: "OK",
            headers: [
                ("Content-Type", "text/event-stream; charset=utf-8"),
                ("Cache-Control", "no-cache"),
            ],
            body: Data(sseText.utf8)
        )
    }

    static func json(_ object: Any, statusCode: Int = 200, reason: String = "OK") -> QwenHTTPResponse {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes])) ?? Data("{}".utf8)
        return QwenHTTPResponse(
            statusCode: statusCode,
            reason: reason,
            headers: [("Content-Type", "application/json; charset=utf-8")],
            body: data
        )
    }

    static func plain(_ text: String, statusCode: Int, reason: String) -> QwenHTTPResponse {
        QwenHTTPResponse(
            statusCode: statusCode,
            reason: reason,
            headers: [("Content-Type", "text/plain; charset=utf-8")],
            body: Data(text.utf8)
        )
    }

    static func html(_ htmlText: String, statusCode: Int = 200, reason: String = "OK", extraHeaders: [(String, String)] = []) -> QwenHTTPResponse {
        var hdrs: [(String, String)] = [
            ("Content-Type", "text/html; charset=utf-8"),
            ("Cache-Control", "no-store"),
            ("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'"),
        ]
        hdrs.append(contentsOf: extraHeaders)
        return QwenHTTPResponse(statusCode: statusCode, reason: reason, headers: hdrs, body: Data(htmlText.utf8))
    }

    static func redirect(_ location: String, extraHeaders: [(String, String)] = []) -> QwenHTTPResponse {
        let safeLocation = location.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        var hdrs: [(String, String)] = [
            ("Location", safeLocation),
            ("Cache-Control", "no-store"),
        ]
        hdrs.append(contentsOf: extraHeaders)
        return QwenHTTPResponse(statusCode: 302, reason: "Found", headers: hdrs, body: Data())
    }
}

enum QwenHTTPParser {
    static let maxHeaderBytes = 64 * 1024
    static let maxBodyBytes = 16 * 1024 * 1024

    enum ParseState {
        case incomplete
        case complete(QwenHTTPRequest)
        case invalid(String)
    }

    static func tryParse(_ buffer: Data) -> ParseState {
        let sep = Data("\r\n\r\n".utf8)
        guard let headerEnd = buffer.range(of: sep) else {
            return buffer.count > maxHeaderBytes ? .invalid("Header too large") : .incomplete
        }
        let headerData = buffer[..<headerEnd.lowerBound]
        guard let headerStr = String(data: headerData, encoding: .utf8) else {
            return .invalid("Non-UTF8 HTTP header")
        }
        let lines = headerStr.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return .invalid("Empty request line") }
        let parts = requestLine.split(separator: " ", maxSplits: 2)
        guard parts.count >= 2 else { return .invalid("Malformed request line") }
        let method = String(parts[0])
        let path = String(parts[1])
        let version = parts.count >= 3 ? String(parts[2]) : "HTTP/1.1"

        var headers: [String: String] = [:]
        var rawHeaders: [(String, String)] = []
        for line in lines.dropFirst() where !line.isEmpty {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            let lower = name.lowercased()
            if lower == "cookie", let existing = headers[lower], !existing.isEmpty {
                headers[lower] = "\(existing); \(value)"
            } else {
                headers[lower] = value
            }
            rawHeaders.append((name, value))
        }

        let bodyStart = headerEnd.upperBound
        let availableBodyBytes = buffer.endIndex - bodyStart
        if let te = headers["transfer-encoding"]?.lowercased(), te.contains("chunked") {
            if availableBodyBytes > maxBodyBytes * 2 {
                return .invalid("Chunked body too large")
            }
            let bodySlice = Data(buffer[bodyStart...])
            switch decodeChunkedBody(bodySlice) {
            case .incomplete:
                return availableBodyBytes > maxBodyBytes ? .invalid("Chunked body too large") : .incomplete
            case .invalid(let msg):
                return .invalid(msg)
            case .complete(let decoded):
                return .complete(QwenHTTPRequest(method: method, path: path, httpVersion: version, headers: headers, rawHeaders: rawHeaders, body: decoded))
            }
        }

        let contentLength: Int
        if let clRaw = headers["content-length"] {
            let trimmedCL = clRaw.trimmingCharacters(in: .whitespaces)
            guard !trimmedCL.isEmpty, trimmedCL.allSatisfy({ $0.isASCII && $0.isNumber }), let parsedCL = Int(trimmedCL) else {
                return .invalid("Invalid Content-Length")
            }
            contentLength = parsedCL
        } else {
            contentLength = 0
        }
        if contentLength < 0 || contentLength > maxBodyBytes {
            return .invalid("Invalid Content-Length")
        }
        if availableBodyBytes < contentLength {
            return .incomplete
        }
        let body = contentLength == 0 ? Data() : Data(buffer[bodyStart..<(bodyStart + contentLength)])
        return .complete(QwenHTTPRequest(method: method, path: path, httpVersion: version, headers: headers, rawHeaders: rawHeaders, body: body))
    }

    private enum ChunkState {
        case incomplete
        case complete(Data)
        case invalid(String)
    }

    private static func decodeChunkedBody(_ data: Data) -> ChunkState {
        var out = Data()
        var cursor = data.startIndex
        let crlf = Data("\r\n".utf8)
        while true {
            guard let lineEnd = data.range(of: crlf, in: cursor..<data.endIndex) else { return .incomplete }
            guard let sizeLine = String(data: data[cursor..<lineEnd.lowerBound], encoding: .utf8) else { return .invalid("Bad chunk size") }
            let hexPart = sizeLine.split(separator: ";", maxSplits: 1).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
            guard let chunkLen = Int(hexPart, radix: 16), chunkLen >= 0 else { return .invalid("Non-hex chunk size") }
            cursor = lineEnd.upperBound
            if chunkLen == 0 {
                // Ensure trailing CRLF (or trailers + CRLF) arrived.
                if cursor + 2 <= data.endIndex {
                    return .complete(out)
                }
                return .incomplete
            }
            if out.count + chunkLen > maxBodyBytes { return .invalid("Decoded chunked body too large") }
            guard cursor + chunkLen + 2 <= data.endIndex else { return .incomplete }
            out.append(data[cursor..<(cursor + chunkLen)])
            cursor += chunkLen + 2
        }
    }
}

// MARK: - Direct UDP DNS Resolver & Transparent TLS Passthrough (Bypasses /etc/hosts!)

enum QwenDirectPassthrough {
    private static let dnsCacheLock = NSLock()
    private static var dnsCache: [String: (ip: String, expiresAt: TimeInterval)] = [:]

    static func isFakeIP(_ ip: String) -> Bool {
        ip.hasPrefix("198.18.") || ip.hasPrefix("198.19.")
    }

    /// Resolves an IPv4 A record directly via UDP DNS (RFC 1035), bypassing `/etc/hosts` so passthrough
    /// requests to `oauth2-open.qianwen.com` / `prod-yabuli.qianwen.com` never loop back to 127.0.0.1.
    static func resolveIPv4BypassingHosts(_ host: String, skipFakeIP: Bool = false) -> String? {
        let now = Date().timeIntervalSince1970
        let cacheKey = skipFakeIP ? "\(host)|nofake" : host
        dnsCacheLock.lock()
        if let cached = dnsCache[cacheKey], cached.expiresAt > now {
            dnsCacheLock.unlock()
            return cached.ip
        }
        dnsCacheLock.unlock()

        var servers = skipFakeIP ? [] : systemDNSServers()
        for fallback in ["223.5.5.5", "119.29.29.29", "1.1.1.1"] where !servers.contains(fallback) {
            servers.append(fallback)
        }
        for server in servers {
            if let ip = queryDNSServer(server, host: host), !ip.hasPrefix("127."), ip != "0.0.0.0" {
                if skipFakeIP && isFakeIP(ip) { continue }
                dnsCacheLock.lock()
                dnsCache[cacheKey] = (ip, now + 180)
                dnsCacheLock.unlock()
                return ip
            }
        }
        return nil
    }

    private static func systemDNSServers() -> [String] {
        guard let content = try? String(contentsOfFile: "/etc/resolv.conf", encoding: .utf8) else { return [] }
        var list: [String] = []
        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("nameserver ") else { continue }
            let ip = line.dropFirst("nameserver ".count).trimmingCharacters(in: .whitespaces)
            // Skip loopback stub resolvers that might mirror /etc/hosts.
            if !ip.isEmpty && !ip.contains(":") && !ip.hasPrefix("127.") && !list.contains(ip) {
                list.append(ip)
            }
        }
        return list
    }

    /// RFC 1035 compliant DNS name skipper supporting pure labels, pure pointers (`0xC0`),
    /// and hybrid label+pointer sequences (common in CDN CNAME chains).
    private static func skipDNSName(_ resp: [UInt8], length n: Int, start: Int) -> Int? {
        var pos = start
        var steps = 0
        while pos < n {
            steps += 1
            if steps > 128 { return nil }
            let len = resp[pos]
            if len == 0 {
                return pos + 1
            }
            if (len & 0xC0) == 0xC0 {
                guard pos + 2 <= n else { return nil }
                return pos + 2
            }
            if (len & 0xC0) != 0 {
                return nil
            }
            pos += Int(len) + 1
        }
        return nil
    }

    /// Parses the first IPv4 A record from an RFC 1035 DNS UDP response, validating txid, QR=1, RCODE=0,
    /// and properly handling compressed/hybrid names.
    static func parseDNSARecord(from resp: [UInt8], length n: Int, expectedTxID: UInt16) -> String? {
        guard n >= 12, n <= resp.count else { return nil }
        let respTxID = (UInt16(resp[0]) << 8) | UInt16(resp[1])
        guard respTxID == expectedTxID else { return nil }
        let isResponse = (resp[2] & 0x80) != 0
        let rcode = resp[3] & 0x0F
        guard isResponse, rcode == 0 else { return nil }

        let qdCount = (Int(resp[4]) << 8) | Int(resp[5])
        let anCount = (Int(resp[6]) << 8) | Int(resp[7])
        guard anCount > 0 else { return nil }

        var pos = 12
        for _ in 0..<qdCount {
            guard let next = skipDNSName(resp, length: n, start: pos), next + 4 <= n else { return nil }
            pos = next + 4 // QTYPE + QCLASS
        }

        for _ in 0..<anCount {
            guard let afterName = skipDNSName(resp, length: n, start: pos), afterName + 10 <= n else { break }
            pos = afterName
            let rtype = (Int(resp[pos]) << 8) | Int(resp[pos + 1])
            let rdlen = (Int(resp[pos + 8]) << 8) | Int(resp[pos + 9])
            pos += 10
            guard pos + rdlen <= n else { break }
            if rtype == 1 && rdlen == 4 {
                return "\(resp[pos]).\(resp[pos + 1]).\(resp[pos + 2]).\(resp[pos + 3])"
            }
            pos += rdlen
        }
        return nil
    }

    private static func queryDNSServer(_ serverIP: String, host: String) -> String? {
        var packet = Data()
        let txid = UInt16.random(in: 1...65534)
        packet.append(UInt8(txid >> 8)); packet.append(UInt8(txid & 0xff))
        packet.append(contentsOf: [0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]) // RD=1, QDCOUNT=1
        for label in host.split(separator: ".") {
            let bytes = Array(label.utf8)
            guard bytes.count > 0 && bytes.count <= 63 else { return nil }
            packet.append(UInt8(bytes.count))
            packet.append(contentsOf: bytes)
        }
        packet.append(0x00)
        packet.append(contentsOf: [0x00, 0x01, 0x00, 0x01]) // QTYPE=A, QCLASS=IN

        let fd = socket(AF_INET, SOCK_DGRAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        var tv = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = CFSwapInt16HostToBig(53)
        guard inet_pton(AF_INET, serverIP, &addr.sin_addr) == 1 else { return nil }

        let sent = packet.withUnsafeBytes { rawBuf -> Int in
            withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    sendto(fd, rawBuf.baseAddress, packet.count, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
        guard sent == packet.count else { return nil }

        var resp = [UInt8](repeating: 0, count: 1024)
        var fromAddr = sockaddr_in()
        var fromLen = socklen_t(MemoryLayout<sockaddr_in>.size)
        let n = withUnsafeMutablePointer(to: &fromAddr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                recvfrom(fd, &resp, resp.count, 0, sa, &fromLen)
            }
        }
        guard n >= 12,
              fromAddr.sin_addr.s_addr == addr.sin_addr.s_addr,
              fromAddr.sin_port == addr.sin_port else { return nil }
        return parseDNSARecord(from: resp, length: n, expectedTxID: txid)
    }

    /// Serializes an incoming HTTP/1.1 request for transparent upstream relay without duplicating
    /// `Content-Length` / `Host` or forwarding hop-by-hop headers (Alibaba SLB rejects duplicate
    /// `Content-Length` with HTTP 400 per RFC 7230 §3.3.2, breaking Qwen OAuth token exchange).
    static func buildUpstreamRequest(_ request: QwenHTTPRequest, host: String) -> Data {
        let upperMethod = request.method.uppercased()
        let strippedHeaders: Set<String> = [
            "connection",
            "proxy-connection",
            "keep-alive",
            "transfer-encoding",
            "content-length",
            "host",
            "te",
            "trailer",
            "upgrade",
            "expect",
        ]
        var reqStr = "\(request.method) \(request.path) HTTP/1.1\r\n"
        reqStr += "Host: \(host)\r\n"
        for (k, v) in request.rawHeaders {
            if strippedHeaders.contains(k.lowercased()) { continue }
            reqStr += "\(k): \(v)\r\n"
        }
        if !request.body.isEmpty || upperMethod == "POST" || upperMethod == "PUT" || upperMethod == "PATCH" {
            reqStr += "Content-Length: \(request.body.count)\r\n"
        }
        reqStr += "Connection: close\r\n\r\n"
        var wireReq = Data(reqStr.utf8)
        wireReq.append(request.body)
        return wireReq
    }

    /// Upgrades `Location: http://<host>/...` redirects on `3xx` passthrough responses to `https://`
    /// strictly inside the HTTP header block (leaving body bytes untouched). Prevents Safari and
    /// non-HTTPS-First browsers from following Alibaba SLB's `http://oauth2-open.qianwen.com/...`
    /// redirect onto closed local port 80 during Qwen OAuth sign-in.
    static func rewriteRedirectLocationToHTTPS(_ rawResponse: Data, host: String) -> Data {
        let sep = Data("\r\n\r\n".utf8)
        guard let split = rawResponse.range(of: sep),
              let headerText = String(data: rawResponse[..<split.lowerBound], encoding: .utf8) else {
            return rawResponse
        }
        var lines = headerText.components(separatedBy: "\r\n")
        guard let statusLine = lines.first else { return rawResponse }
        let parts = statusLine.split(separator: " ")
        guard parts.count >= 2, let code = Int(parts[1]), (300..<400).contains(code) else {
            return rawResponse
        }
        let targetPrefix = "http://\(host.lowercased())"
        var changed = false
        for i in 1..<lines.count {
            let line = lines[i]
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces)
            guard name.lowercased() == "location" else { continue }
            let rawVal = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            let lowerVal = rawVal.lowercased()
            if lowerVal == targetPrefix || lowerVal.hasPrefix(targetPrefix + "/") || lowerVal.hasPrefix(targetPrefix + "?") {
                let upgraded = "https://" + rawVal.dropFirst("http://".count)
                lines[i] = "\(name): \(upgraded)"
                changed = true
            }
        }
        guard changed else { return rawResponse }
        var out = Data(lines.joined(separator: "\r\n").utf8)
        out.append(sep)
        out.append(rawResponse[split.upperBound...])
        return out
    }

    private static let maxPassthroughResponseBytes = 16 * 1024 * 1024

    private static func exchangeRawTLS(ip: String, host: String, wireReq: Data, timeout: TimeInterval) -> Data {
        let tlsOpts = NWProtocolTLS.Options()
        sec_protocol_options_set_tls_server_name(tlsOpts.securityProtocolOptions, host)
        let params = NWParameters(tls: tlsOpts)
        let conn = NWConnection(host: NWEndpoint.Host(ip), port: 443, using: params)
        let q = DispatchQueue(label: "MacOverseas.QwenBridge.Passthrough")
        let sem = DispatchSemaphore(value: 0)
        var rawResp = Data()
        var finished = false
        var completedCleanly = false
        let stateLock = NSLock()

        func finish(clean: Bool) {
            stateLock.lock()
            let was = finished
            if !was {
                finished = true
                completedCleanly = clean
            }
            stateLock.unlock()
            if !was {
                conn.cancel()
                sem.signal()
            }
        }

        func readLoop() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, err in
                var overflow = false
                stateLock.lock()
                if !finished, let data, !data.isEmpty {
                    if rawResp.count + data.count > maxPassthroughResponseBytes {
                        overflow = true
                    } else {
                        rawResp.append(data)
                    }
                }
                stateLock.unlock()
                if overflow {
                    finish(clean: false)
                } else if isComplete {
                    finish(clean: err == nil)
                } else if err != nil {
                    finish(clean: false)
                } else {
                    readLoop()
                }
            }
        }

        conn.stateUpdateHandler = { state in
            switch state {
            case .ready:
                conn.send(content: wireReq, completion: .contentProcessed { err in
                    if err != nil { finish(clean: false) } else { readLoop() }
                })
            case .failed, .cancelled:
                finish(clean: false)
            default:
                break
            }
        }
        conn.start(queue: q)
        if sem.wait(timeout: .now() + timeout) == .timedOut {
            finish(clean: false)
        }
        stateLock.lock()
        let result = completedCleanly ? rawResp : Data()
        stateLock.unlock()
        return result
    }

    /// Relays an unhandled HTTP/1.1 request to the real upstream TLS host (resolved bypassing `/etc/hosts`)
    /// so Qwen OAuth sign-in, token refreshes, and disabled features continue working seamlessly.
    static func forwardRaw(_ request: QwenHTTPRequest, timeout: TimeInterval = 30) -> Data {
        let host = request.host
        guard QwenBridgeConstants.allowedHosts.contains(host),
              let ip = resolveIPv4BypassingHosts(host) else {
            return QwenHTTPResponse.plain("Upstream resolution failed for \(host)", statusCode: 502, reason: "Bad Gateway").serialize()
        }

        let wireReq = buildUpstreamRequest(request, host: host)
        // If local DNS returned a Clash Fake-IP (198.18.0.0/15) while TUN is off, fail fast, retry via public DNS,
        // and replace the dead Fake-IP cache entry so subsequent OAuth assets don't stall 8s each.
        var rawResp = exchangeRawTLS(ip: ip, host: host, wireReq: wireReq, timeout: isFakeIP(ip) ? min(timeout, 8) : timeout)
        if rawResp.isEmpty && isFakeIP(ip),
           let directIP = resolveIPv4BypassingHosts(host, skipFakeIP: true),
           directIP != ip {
            rawResp = exchangeRawTLS(ip: directIP, host: host, wireReq: wireReq, timeout: timeout)
            if !rawResp.isEmpty {
                dnsCacheLock.lock()
                dnsCache[host] = (directIP, Date().timeIntervalSince1970 + 180)
                dnsCacheLock.unlock()
            }
        }
        if rawResp.isEmpty {
            return QwenHTTPResponse.plain("Upstream passthrough returned empty response", statusCode: 502, reason: "Bad Gateway").serialize()
        }
        return rewriteRedirectLocationToHTTPS(rawResp, host: host)
    }
}

// MARK: - Dual-Mode Local OAuth (No-Phone Instant Sign-In + Official Qwen Passthrough)

final class QwenLocalOAuthStore {
    private let lock = NSLock()
    private var issuedCodes: [String: TimeInterval] = [:]
    private let ttlSeconds: TimeInterval = 600
    private let maxEntries = 64

    func issueCode(now: TimeInterval = Date().timeIntervalSince1970) -> String {
        let code = QwenBridgeConstants.oauthLocalCodePrefix + QwenLocalOAuth.randomHex(byteCount: 16)
        lock.lock()
        pruneLocked(now: now)
        if issuedCodes.count >= maxEntries, let oldest = issuedCodes.min(by: { $0.value < $1.value })?.key {
            issuedCodes.removeValue(forKey: oldest)
        }
        issuedCodes[code] = now + ttlSeconds
        lock.unlock()
        return code
    }

    func consumeCode(_ code: String, now: TimeInterval = Date().timeIntervalSince1970) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        pruneLocked(now: now)
        guard let exp = issuedCodes.removeValue(forKey: code) else { return false }
        return exp >= now
    }

    private func pruneLocked(now: TimeInterval) {
        issuedCodes = issuedCodes.filter { $0.value >= now }
    }
}

enum QwenLocalOAuth {
    private static let queryAllowed: CharacterSet = {
        CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
    }()

    static func randomHex(byteCount: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: max(1, byteCount))
        if SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess {
            return bytes.map { String(format: "%02x", $0) }.joined()
        }
        return (UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "").lowercased().prefix(byteCount * 2).description
    }

    static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func makeJWT(payload: [String: Any]) -> String {
        let headerData = (try? JSONSerialization.data(withJSONObject: ["alg": "HS256", "typ": "JWT"], options: [.sortedKeys])) ?? Data(#"{"alg":"HS256","typ":"JWT"}"#.utf8)
        let payloadData = (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data("{}".utf8)
        var sigBytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, sigBytes.count, &sigBytes)
        return "\(base64URLEncode(headerData)).\(base64URLEncode(payloadData)).\(base64URLEncode(Data(sigBytes)))"
    }

    static func makeTokenResponse(label: String, clientID: String? = nil, now: TimeInterval = Date().timeIntervalSince1970) -> [String: Any] {
        let iat = Int(now)
        let ttl = 2_592_000 // 30 days (auto-refreshes locally forever)
        let exp = iat + ttl
        let audience = (clientID?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? "yabuli-xf32fdm9485"
        let accessToken = makeJWT(payload: [
            "sub": QwenBridgeConstants.oauthLocalAccountID,
            "iss": QwenBridgeConstants.oauthLocalAccountID,
            "iat": iat,
            "exp": exp,
        ])
        let idToken = makeJWT(payload: [
            "sub": QwenBridgeConstants.oauthLocalAccountID,
            "iss": "https://\(QwenBridgeConstants.oauthHost)/gateway",
            "aud": audience,
            "name": label,
            "iat": iat,
            "exp": exp,
        ])
        let refreshToken = QwenBridgeConstants.oauthLocalRefreshPrefix + randomHex(byteCount: 16)
        return [
            "access_token": accessToken,
            "refresh_token": refreshToken,
            "id_token": idToken,
            "scope": "profile openid",
            "expires_in": ttl,
            "token_type": "Bearer",
        ]
    }

    static func isLocalToken(_ rawTokenOrHeader: String?) -> Bool {
        guard let raw = rawTokenOrHeader?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return false
        }
        let token = raw.split(separator: " ").last.map(String.init) ?? raw
        if token.hasPrefix(QwenBridgeConstants.oauthLocalRefreshPrefix)
            && token.count >= QwenBridgeConstants.oauthLocalRefreshPrefix.count + 16 {
            return true
        }
        let segments = token.split(separator: ".")
        guard segments.count >= 2 else { return false }
        var b64 = String(segments[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = b64.count % 4
        if rem != 0 { b64 += String(repeating: "=", count: 4 - rem) }
        guard let data = Data(base64Encoded: b64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return false
        }
        let iss = (json["iss"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let sub = (json["sub"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return iss == QwenBridgeConstants.oauthLocalAccountID || sub == QwenBridgeConstants.oauthLocalAccountID
    }

    static func encodeQueryValue(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: queryAllowed) ?? ""
    }

    static func parseQueryString(_ raw: String) -> [String: String] {
        var out: [String: String] = [:]
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return out }
        for pair in trimmed.split(separator: "&", omittingEmptySubsequences: true) {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let rawKey = String(parts[0]).replacingOccurrences(of: "+", with: " ")
            let rawVal = parts.count > 1 ? String(parts[1]).replacingOccurrences(of: "+", with: " ") : ""
            let key = rawKey.removingPercentEncoding ?? rawKey
            let val = rawVal.removingPercentEncoding ?? rawVal
            if !key.isEmpty { out[key] = val }
        }
        return out
    }

    static func parseFormOrJSON(_ body: Data) -> [String: String] {
        if let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
            var out: [String: String] = [:]
            for (k, v) in json {
                if let s = v as? String { out[k] = s }
            }
            if !out.isEmpty { return out }
        }
        let str = String(decoding: body, as: UTF8.self)
        return parseQueryString(str)
    }

    static func hasUpstreamCookie(_ cookieHeader: String?) -> Bool {
        guard let cookieHeader, !cookieHeader.isEmpty else { return false }
        for item in cookieHeader.split(separator: ";") {
            let pair = item.split(separator: "=", maxSplits: 1)
            guard pair.count == 2 else { continue }
            let name = pair[0].trimmingCharacters(in: .whitespaces)
            let val = pair[1].trimmingCharacters(in: .whitespaces)
            if name == QwenBridgeConstants.oauthUpstreamCookieName && val == QwenBridgeConstants.oauthUpstreamCookieValue {
                return true
            }
        }
        return false
    }

    static func stripInternalCookie(from req: QwenHTTPRequest) -> QwenHTTPRequest {
        guard let rawCookie = req.headers["cookie"], !rawCookie.isEmpty else { return req }
        let keptParts = rawCookie
            .split(separator: ";")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { part in
                let name = part.split(separator: "=", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces) ?? ""
                return !part.isEmpty && name != QwenBridgeConstants.oauthUpstreamCookieName
            }
        let cleanedCookie = keptParts.joined(separator: "; ")
        var newHeaders = req.headers
        if cleanedCookie.isEmpty {
            newHeaders.removeValue(forKey: "cookie")
        } else {
            newHeaders["cookie"] = cleanedCookie
        }
        var newRaw: [(String, String)] = []
        var replaced = false
        for (k, v) in req.rawHeaders {
            if k.lowercased() == "cookie" {
                if !cleanedCookie.isEmpty && !replaced {
                    newRaw.append((k, cleanedCookie))
                    replaced = true
                }
            } else {
                newRaw.append((k, v))
            }
        }
        return QwenHTTPRequest(
            method: req.method,
            path: req.path,
            httpVersion: req.httpVersion,
            headers: newHeaders,
            rawHeaders: newRaw,
            body: req.body
        )
    }

    static func htmlEscape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    static func renderChooserHTML(
        modelLabel: String,
        state: String?,
        redirectURI: String,
        rawQuery: String,
        acceptLanguage: String?
    ) -> String {
        let lang = (acceptLanguage ?? "").lowercased()
        let isZh = lang.hasPrefix("zh") || lang.contains("zh-")
        let isJa = !isZh && (lang.hasPrefix("ja") || lang.contains("ja-"))

        let title: String
        let subtitle: String
        let primaryBtn: String
        let primaryHint: String
        let secondaryBtn: String
        let secondaryHint: String
        let footerNote: String

        if isZh {
            title = "选择千问桥接登录方式"
            subtitle = "Mac解锁助手（MacOverseas）本地桥接正在运行，Siri 实际会转发到你配置的自定义模型。"
            primaryBtn = "免手机号 · 一键本地快捷授权（推荐）"
            primaryHint = "无需注册千问、无需中国大陆 +86 手机号，纯本机完成授权，零数据发往阿里。"
            secondaryBtn = "有中国手机号？改用官方千问登录"
            secondaryHint = "透明透传至阿里官方千问登录页（适用于已有千问账号或需官方登录的用户）。"
            footerNote = "随时可在系统设置退出登录切换方式，或在 Mac解锁助手「安全回退」一键清理。"
        } else if isJa {
            title = "Qwen ブリッジのサインイン方法を選択"
            subtitle = "MacOverseas ローカルブリッジ稼働中。Siri の質問は設定したカスタムモデルへ転送されます。"
            primaryBtn = "電話番号不要・ワンクリックローカル認証（推奨）"
            primaryHint = "中国の +86 電話番号や Qwen アカウント不要で即座に認証完了（ローカル完結）。"
            secondaryBtn = "中国の電話番号をお持ちの方：公式 Qwen でサインイン"
            secondaryHint = "Alibaba 公式の Qwen ログイン画面へそのまま透過接続します。"
            footerNote = "システム設定からいつでもサインアウトして切替可能です。"
        } else {
            title = "Choose Sign-In Mode for Siri Bridge"
            subtitle = "MacOverseas local bridge is active — Siri requests will route directly to your custom model."
            primaryBtn = "Instant Local Sign-In (No +86 Phone Needed)"
            primaryHint = "No Qwen account or China phone number required. Completes locally with zero traffic to Alibaba."
            secondaryBtn = "Have a China (+86) Phone? Use Official Qwen Sign-In"
            secondaryHint = "Transparently passes through to Alibaba's official Qwen login page."
            footerNote = "You can sign out in System Settings anytime to switch modes, or remove via Restore in MacOverseas."
        }

        var localParams = "redirect_uri=\(encodeQueryValue(redirectURI))"
        if let state, !state.isEmpty {
            localParams += "&state=\(encodeQueryValue(state))"
        }
        let localHref = "\(QwenBridgeConstants.oauthLocalCompletePath)?\(localParams)"
        let safeRawQuery = rawQuery.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        let upstreamHref = safeRawQuery.isEmpty
            ? QwenBridgeConstants.oauthUpstreamStartPath
            : "\(QwenBridgeConstants.oauthUpstreamStartPath)?\(safeRawQuery)"

        let escModel = htmlEscape(modelLabel)
        return """
        <!doctype html>
        <html lang="\(isZh ? "zh-CN" : (isJa ? "ja" : "en"))">
        <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width,initial-scale=1" />
        <title>\(htmlEscape(title)) · MacOverseas</title>
        <style>
          :root { color-scheme: light dark; --bg: #f5f5f7; --card: #ffffff; --text: #1d1d1f; --sub: #6e6e73; --border: rgba(0,0,0,0.09); --accent: #0071e3; --accent-hover: #0077ed; --sec-bg: rgba(0,0,0,0.045); --sec-hover: rgba(0,0,0,0.08); }
          @media (prefers-color-scheme: dark) {
            :root { --bg: #161618; --card: #222226; --text: #f5f5f7; --sub: #a1a1a6; --border: rgba(255,255,255,0.12); --accent: #0a84ff; --accent-hover: #2997ff; --sec-bg: rgba(255,255,255,0.08); --sec-hover: rgba(255,255,255,0.13); }
          }
          * { box-sizing: border-box; }
          body { margin: 0; min-height: 100vh; display: flex; align-items: center; justify-content: center; padding: 24px 16px; background: var(--bg); color: var(--text); font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", sans-serif; -webkit-font-smoothing: antialiased; }
          .card { width: 100%; max-width: 432px; background: var(--card); border: 1px solid var(--border); border-radius: 18px; padding: 26px 24px 22px; box-shadow: 0 12px 32px rgba(0,0,0,0.08); }
          .pill { display: inline-flex; align-items: center; gap: 6px; padding: 4px 10px; border-radius: 999px; font-size: 12px; font-weight: 600; background: var(--sec-bg); color: var(--text); margin-bottom: 14px; }
          .dot { width: 7px; height: 7px; border-radius: 50%; background: #30d158; }
          h1 { margin: 0 0 8px; font-size: 19px; font-weight: 700; line-height: 1.3; }
          .sub { margin: 0 0 20px; font-size: 13px; line-height: 1.5; color: var(--sub); }
          .btn { display: block; width: 100%; text-align: center; text-decoration: none; border-radius: 11px; padding: 12px 14px; font-size: 14px; font-weight: 600; transition: background 0.15s ease; }
          .btn.primary { background: var(--accent); color: #ffffff; }
          .btn.primary:hover { background: var(--accent-hover); }
          .btn.secondary { background: var(--sec-bg); color: var(--text); border: 1px solid var(--border); margin-top: 14px; }
          .btn.secondary:hover { background: var(--sec-hover); }
          .hint { margin: 7px 2px 0; font-size: 12px; line-height: 1.45; color: var(--sub); }
          .foot { margin-top: 18px; padding-top: 14px; border-top: 1px solid var(--border); font-size: 11.5px; line-height: 1.45; color: var(--sub); text-align: center; }
        </style>
        </head>
        <body>
          <main class="card">
            <div class="pill"><span class="dot"></span>MacOverseas · \(escModel)</div>
            <h1>\(htmlEscape(title))</h1>
            <p class="sub">\(htmlEscape(subtitle))</p>
            <a class="btn primary" href="\(htmlEscape(localHref))">\(htmlEscape(primaryBtn))</a>
            <p class="hint">\(htmlEscape(primaryHint))</p>
            <a class="btn secondary" href="\(htmlEscape(upstreamHref))">\(htmlEscape(secondaryBtn))</a>
            <p class="hint">\(htmlEscape(secondaryHint))</p>
            <p class="foot">\(htmlEscape(footerNote))</p>
          </main>
        </body>
        </html>
        """
    }
}

// MARK: - Qwen Bridge Request Orchestrator (Injectable for Deterministic Unit Tests)

final class QwenBridgeOrchestrator {
    typealias ChatExecutor = (QwenBridgeConfig, String, [QwenMessage], Bool, Bool) throws -> QwenLLMReply
    typealias StreamingChatExecutor = (QwenBridgeConfig, String, [QwenMessage], Bool, Bool, @escaping (String) -> Void) throws -> QwenLLMReply
    typealias ImageExecutor = (QwenBridgeConfig, String, [(mime: String, base64: String)]) throws -> Data
    typealias PassthroughExecutor = (QwenHTTPRequest) -> Data

    private let configLock = NSLock()
    private var config: QwenBridgeConfig
    let sessions: QwenSessionStore
    let images: QwenImageStore
    let localOAuth: QwenLocalOAuthStore
    private let chatExecutor: ChatExecutor
    private let streamingChatExecutor: StreamingChatExecutor?
    private let usesDefaultStreamingExec: Bool
    private let imageExecutor: ImageExecutor
    private let passthroughExecutor: PassthroughExecutor

    init(
        config: QwenBridgeConfig,
        sessions: QwenSessionStore = QwenSessionStore(),
        images: QwenImageStore = QwenImageStore(),
        localOAuth: QwenLocalOAuthStore = QwenLocalOAuthStore(),
        chatExecutor: ChatExecutor? = nil,
        streamingChatExecutor: StreamingChatExecutor? = nil,
        imageExecutor: @escaping ImageExecutor = { cfg, prompt, refs in
            try QwenBridgeLLMClient.generateImageBytes(config: cfg, prompt: prompt, referenceImages: refs)
        },
        passthroughExecutor: @escaping PassthroughExecutor = { req in
            QwenDirectPassthrough.forwardRaw(req)
        }
    ) {
        self.config = config
        self.sessions = sessions
        self.images = images
        self.localOAuth = localOAuth
        let usesDefaultChat = (chatExecutor == nil)
        self.chatExecutor = chatExecutor ?? { cfg, sys, msgs, imgTool, webSearch in
            try QwenBridgeLLMClient.callChat(config: cfg, systemPrompt: sys, messages: msgs, allowImageTool: imgTool, allowWebSearch: webSearch)
        }
        if let streamingChatExecutor {
            self.streamingChatExecutor = streamingChatExecutor
            self.usesDefaultStreamingExec = false
        } else if usesDefaultChat {
            self.streamingChatExecutor = { cfg, sys, msgs, imgTool, webSearch, onDelta in
                try QwenBridgeLLMClient.callChatStreaming(
                    config: cfg,
                    systemPrompt: sys,
                    messages: msgs,
                    allowImageTool: imgTool,
                    allowWebSearch: webSearch,
                    onTextDelta: onDelta
                )
            }
            self.usesDefaultStreamingExec = true
        } else {
            // Custom non-streaming chatExecutor injected in unit tests -> keep deterministic batch path
            self.streamingChatExecutor = nil
            self.usesDefaultStreamingExec = false
        }
        self.imageExecutor = imageExecutor
        self.passthroughExecutor = passthroughExecutor
    }

    func updateConfig(_ newConfig: QwenBridgeConfig) {
        configLock.lock()
        config = newConfig
        configLock.unlock()
    }

    func currentConfig() -> QwenBridgeConfig {
        configLock.lock()
        defer { configLock.unlock() }
        return config
    }

    /// Blocks browser `no-cors` / cross-origin CSRF POST requests against localhost:443 API endpoints.
    static func isForbiddenBrowserOriginRequest(_ req: QwenHTTPRequest, requireJSON: Bool) -> Bool {
        if let origin = req.headers["origin"]?.trimmingCharacters(in: .whitespacesAndNewlines), !origin.isEmpty {
            return true
        }
        if let secFetch = req.headers["sec-fetch-site"]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !secFetch.isEmpty, secFetch != "none" {
            return true
        }
        if requireJSON, let rawCT = req.headers["content-type"]?.trimmingCharacters(in: .whitespacesAndNewlines), !rawCT.isEmpty {
            let ct = rawCT.lowercased()
            if !ct.contains("application/json") {
                return true
            }
        }
        return false
    }

    /// Deduplicates overlapping history if macOS sends full multi-turn `input[]` alongside session memory.
    static func mergeSessionMessages(prior: [QwenMessage], incoming: [QwenMessage]) -> [QwenMessage] {
        guard !prior.isEmpty else { return incoming }
        guard !incoming.isEmpty else { return prior }
        let maxOverlap = min(prior.count, incoming.count)
        for overlap in stride(from: maxOverlap, through: 1, by: -1) {
            if Array(prior.suffix(overlap)) == Array(incoming.prefix(overlap)) {
                return prior + Array(incoming.dropFirst(overlap))
            }
        }
        return prior + incoming
    }

    private func localDisabledFeatureSSE(_ feature: QwenFeatureKind, parsed: QwenParsedRequest?, continueURL: String) -> Data {
        let name: String
        switch feature {
        case .chat: name = "Siri 对话与追问"
        case .compose: name = "写作工具「撰写」"
        case .vision: name = "视觉智能识图"
        }
        let msg = "你在 Mac解锁助手中关闭了「\(name)」（当前使用免手机号本地授权，未向阿里千问转发任何数据）。如需使用，请在 Mac解锁助手 → Siri 使用任何模型中重新勾选。"
        let sessionID = parsed?.sessionID ?? QwenProtocol.newSessionID()
        let resumed = parsed?.sessionID != nil
        if let parsed {
            return errorSSE(msg, parsed: parsed, sessionID: sessionID, resumed: resumed, continueURL: continueURL).serialize()
        }
        return QwenHTTPResponse.sse(QwenProtocol.buildSiriTextSSE(
            answer: msg,
            summary: "功能已关闭",
            continueURL: continueURL,
            sessionID: sessionID,
            resumed: resumed
        )).serialize()
    }

    func handle(_ req: QwenHTTPRequest) -> Data {
        let cfg = currentConfig()
        let host = req.host
        let method = req.method.uppercased()

        // 1. Local generated image hosting (`yabuli-sh-prod.oss-cn-shanghai.aliyuncs.com/.../siri-llm/<id>.<ext>`)
        if host == QwenBridgeConstants.imageHost && method == "GET",
           let imageID = QwenImageStore.extractImageID(fromPath: req.path) {
            guard let stored = images.lookup(id: imageID) else {
                return QwenHTTPResponse.plain("Not Found", statusCode: 404, reason: "Not Found").serialize()
            }
            return QwenHTTPResponse(
                statusCode: 200,
                reason: "OK",
                headers: [
                    ("Content-Type", stored.mime),
                    ("Cache-Control", "public, max-age=86400"),
                ],
                body: stored.data
            ).serialize()
        }

        // 2. Dual-mode OAuth + account display name (`oauth2-open.qianwen.com/gateway/oauth2/*`)
        if host == QwenBridgeConstants.oauthHost {
            if let oauthReply = handleOAuthRequest(req, method: method, config: cfg) {
                return oauthReply
            }
        }

        // 3. Siri / Writing Tools / Visual Intelligence (`/v1/sessions/responses` or `/v1/sessions/<id>/responses`)
        if host == QwenBridgeConstants.siriHost && method == "POST" && QwenProtocol.isResponsesEndpoint(path: req.path) {
            if Self.isForbiddenBrowserOriginRequest(req, requireJSON: true) {
                return QwenHTTPResponse.plain("Forbidden cross-origin or non-JSON request", statusCode: 403, reason: "Forbidden").serialize()
            }
            let isLocalAuth = QwenLocalOAuth.isLocalToken(req.headers["authorization"])
            guard let parsed = QwenProtocol.parseRequest(path: req.path, userAgent: req.headers["user-agent"], bodyData: req.body) else {
                if isLocalAuth {
                    return QwenHTTPResponse.plain("Invalid local bridge request", statusCode: 400, reason: "Bad Request").serialize()
                }
                return passthroughExecutor(req)
            }
            switch parsed.feature {
            case .chat where !cfg.enableChat:
                return isLocalAuth ? localDisabledFeatureSSE(.chat, parsed: parsed, continueURL: cfg.provider.continueSiteURL) : passthroughExecutor(req)
            case .compose where !cfg.enableCompose:
                return isLocalAuth ? localDisabledFeatureSSE(.compose, parsed: parsed, continueURL: cfg.provider.continueSiteURL) : passthroughExecutor(req)
            case .vision where !cfg.enableVision:
                return isLocalAuth ? localDisabledFeatureSSE(.vision, parsed: parsed, continueURL: cfg.provider.continueSiteURL) : passthroughExecutor(req)
            default: break
            }
            return handleAIRequest(parsed, config: cfg).serialize()
        }

        // 4. Everything else (OAuth login, token refresh, real Qwen OSS images, etc.) -> transparent passthrough
        if host == QwenBridgeConstants.siriHost && QwenLocalOAuth.isLocalToken(req.headers["authorization"]) {
            return QwenHTTPResponse.plain("Not Found (local OAuth never forwards to upstream Qwen)", statusCode: 404, reason: "Not Found").serialize()
        }
        return passthroughExecutor(req)
    }

    private func handleOAuthRequest(_ req: QwenHTTPRequest, method: String, config cfg: QwenBridgeConfig) -> Data? {
        let splitPath = req.path.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let cleanPath = splitPath.first.map(String.init) ?? req.path
        let rawQuery = splitPath.count > 1 ? String(splitPath[1]) : ""
        let modelLabel = cfg.effectiveModel.isEmpty
            ? cfg.provider.shortLabel
            : "\(cfg.provider.shortLabel) · \(cfg.effectiveModel)"

        // (a) Account display name (`/gateway/oauth2/me`) — always serve locally for local tokens even if label override is off
        if method == "GET" && cleanPath == QwenBridgeConstants.accountPath {
            let auth = req.headers["authorization"]
            let isLocal = QwenLocalOAuth.isLocalToken(auth)
            if cfg.enableAccountLabel || isLocal {
                let extracted = QwenProtocol.extractAccountID(fromAuthorizationHeader: auth)
                let id = (extracted == "0" && isLocal) ? QwenBridgeConstants.oauthLocalAccountID : extracted
                return QwenHTTPResponse.json(["id": id, "name": modelLabel]).serialize()
            }
            return nil
        }

        // (b) Dual-mode sign-in chooser (`/gateway/oauth2/authorize`):
        // - If user chose Official Qwen (+86 phone), cookie routes directly to upstream Alibaba OAuth.
        // - Otherwise, for Apple's exact `apple-chatgpt://authorize/callback`, show instant local sign-in + official option.
        if method == "GET" && cleanPath == QwenBridgeConstants.oauthAuthorizePath {
            if QwenLocalOAuth.hasUpstreamCookie(req.headers["cookie"]) {
                return passthroughExecutor(QwenLocalOAuth.stripInternalCookie(from: req))
            }
            let query = QwenLocalOAuth.parseQueryString(rawQuery)
            guard let redirectURI = query["redirect_uri"], redirectURI == QwenBridgeConstants.oauthAllowedRedirectURI else {
                return nil
            }
            let html = QwenLocalOAuth.renderChooserHTML(
                modelLabel: modelLabel,
                state: query["state"],
                redirectURI: redirectURI,
                rawQuery: rawQuery,
                acceptLanguage: req.headers["accept-language"]
            )
            return QwenHTTPResponse.html(html).serialize()
        }

        // (c) Instant no-phone local sign-in completion -> 302 to Apple's custom scheme callback
        if method == "GET" && cleanPath == QwenBridgeConstants.oauthLocalCompletePath {
            let query = QwenLocalOAuth.parseQueryString(rawQuery)
            guard let redirectURI = query["redirect_uri"], redirectURI == QwenBridgeConstants.oauthAllowedRedirectURI else {
                return QwenHTTPResponse.plain("Invalid redirect_uri", statusCode: 400, reason: "Bad Request").serialize()
            }
            let code = localOAuth.issueCode()
            var callback = "\(redirectURI)?code=\(QwenLocalOAuth.encodeQueryValue(code))"
            if let state = query["state"], !state.isEmpty {
                callback += "&state=\(QwenLocalOAuth.encodeQueryValue(state))"
            }
            return QwenHTTPResponse.redirect(callback).serialize()
        }

        // (d) Switch to official Qwen (+86 phone) login via short-lived HttpOnly cookie
        if method == "GET" && cleanPath == QwenBridgeConstants.oauthUpstreamStartPath {
            let safeQuery = rawQuery.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
            let target = safeQuery.isEmpty
                ? QwenBridgeConstants.oauthAuthorizePath
                : "\(QwenBridgeConstants.oauthAuthorizePath)?\(safeQuery)"
            let cookie = "\(QwenBridgeConstants.oauthUpstreamCookieName)=\(QwenBridgeConstants.oauthUpstreamCookieValue); Path=/gateway/oauth2; Max-Age=600; HttpOnly; Secure; SameSite=Lax"
            return QwenHTTPResponse.redirect(target, extraHeaders: [("Set-Cookie", cookie)]).serialize()
        }

        // (e) Local OAuth token exchange & infinite local refresh (`/gateway/oauth2/token`)
        if method == "POST" && cleanPath == QwenBridgeConstants.oauthTokenPath {
            if Self.isForbiddenBrowserOriginRequest(req, requireJSON: false) {
                return QwenHTTPResponse.plain("Forbidden cross-origin token request", statusCode: 403, reason: "Forbidden").serialize()
            }
            let params = QwenLocalOAuth.parseFormOrJSON(req.body)
            let grantType = params["grant_type"] ?? ""
            let clientID = params["client_id"]
            if grantType == "authorization_code",
               let code = params["code"],
               code.hasPrefix(QwenBridgeConstants.oauthLocalCodePrefix) {
                guard localOAuth.consumeCode(code) else {
                    return QwenHTTPResponse.json(
                        ["error": "invalid_grant", "error_description": "Local authorization code expired or already used"],
                        statusCode: 400,
                        reason: "Bad Request"
                    ).serialize()
                }
                return QwenHTTPResponse.json(QwenLocalOAuth.makeTokenResponse(label: modelLabel, clientID: clientID)).serialize()
            }
            if grantType == "refresh_token",
               let rt = params["refresh_token"],
               QwenLocalOAuth.isLocalToken(rt) {
                return QwenHTTPResponse.json(QwenLocalOAuth.makeTokenResponse(label: modelLabel, clientID: clientID)).serialize()
            }
            return nil
        }

        // (f) Local OAuth sign-out revoke (`/gateway/oauth2/revoke`)
        if method == "POST" && cleanPath == QwenBridgeConstants.oauthRevokePath {
            if Self.isForbiddenBrowserOriginRequest(req, requireJSON: false) {
                return QwenHTTPResponse.plain("Forbidden cross-origin revoke request", statusCode: 403, reason: "Forbidden").serialize()
            }
            let params = QwenLocalOAuth.parseFormOrJSON(req.body)
            if let token = params["token"], QwenLocalOAuth.isLocalToken(token) {
                let hint = params["token_type_hint"]
                    ?? (token.hasPrefix(QwenBridgeConstants.oauthLocalRefreshPrefix) ? "refresh_token" : "access_token")
                return QwenHTTPResponse.json([
                    "token_type_hint": hint,
                    "token": token,
                    "message": "ok",
                ]).serialize()
            }
            return nil
        }

        return nil
    }

    /// Streams Siri Chat & Visual Intelligence SSE deltas in real time to `writeChunk` as upstream tokens arrive,
    /// falling back seamlessly to batch responses for Compose, image generation tool calls, and non-SSE upstreams.
    func handleStreaming(_ req: QwenHTTPRequest, cancellation: QwenStreamCancellation? = nil, writeChunk: @escaping (Data) -> Void) {
        guard let streamExec = streamingChatExecutor else {
            writeChunk(handle(req))
            return
        }
        let cfg = currentConfig()
        let host = req.host
        let method = req.method.uppercased()
        guard host == QwenBridgeConstants.siriHost,
              method == "POST",
              QwenProtocol.isResponsesEndpoint(path: req.path) else {
            writeChunk(handle(req))
            return
        }
        if Self.isForbiddenBrowserOriginRequest(req, requireJSON: true) {
            writeChunk(QwenHTTPResponse.plain("Forbidden cross-origin or non-JSON request", statusCode: 403, reason: "Forbidden").serialize())
            return
        }
        let isLocalAuth = QwenLocalOAuth.isLocalToken(req.headers["authorization"])
        guard let parsed = QwenProtocol.parseRequest(path: req.path, userAgent: req.headers["user-agent"], bodyData: req.body),
              (parsed.feature == .chat || parsed.feature == .vision) else {
            writeChunk(handle(req))
            return
        }
        switch parsed.feature {
        case .chat where !cfg.enableChat:
            writeChunk(isLocalAuth ? localDisabledFeatureSSE(.chat, parsed: parsed, continueURL: cfg.provider.continueSiteURL) : passthroughExecutor(req))
            return
        case .vision where !cfg.enableVision:
            writeChunk(isLocalAuth ? localDisabledFeatureSSE(.vision, parsed: parsed, continueURL: cfg.provider.continueSiteURL) : passthroughExecutor(req))
            return
        default: break
        }
        if cfg.normalizedBaseURL().isEmpty || cfg.effectiveModel.isEmpty {
            writeChunk(handleAIRequest(parsed, config: cfg).serialize())
            return
        }

        let resumed = parsed.sessionID != nil
        let sessionID = parsed.sessionID ?? QwenProtocol.newSessionID()
        let prior = parsed.sessionID.map { sessions.recall(sessionID: $0) } ?? []
        let fullMessages = Self.mergeSessionMessages(prior: prior, incoming: parsed.messages)
        let continueURL = cfg.provider.continueSiteURL
        let modelID = (parsed.feature == .vision) ? QwenBridgeConstants.siriVisionModelID : QwenBridgeConstants.siriModelID
        let canDraw = (parsed.feature == .chat) && (cfg.resolvedImageTarget() != nil)
        let system: String = {
            if parsed.feature == .vision { return QwenProtocol.defaultVisionPrompt }
            return cfg.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? QwenProtocol.defaultSystemPrompt
                : cfg.systemPrompt
        }()

        let httpStreamHeader = Data("HTTP/1.1 200 OK\r\nContent-Type: text/event-stream; charset=utf-8\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n".utf8)
        var sseStream = QwenProtocol.StructuredSSEStream(
            contentKey: "content",
            continueURL: continueURL,
            model: modelID,
            sessionID: sessionID,
            resumed: resumed
        )
        let streamLock = NSLock()
        var startedStreaming = false
        var streamClosed = false
        var streamedText = ""

        let onDelta: (String) -> Void = { delta in
            guard !delta.isEmpty else { return }
            streamLock.lock()
            guard !streamClosed, cancellation?.isCancelled != true else {
                streamLock.unlock()
                return
            }
            var frameBytes = Data()
            if !startedStreaming {
                startedStreaming = true
                frameBytes.append(httpStreamHeader)
                frameBytes.append(Data(sseStream.openingFrames().utf8))
            }
            streamedText += delta
            frameBytes.append(Data(sseStream.deltaFrame(forTextChunk: delta).utf8))
            streamLock.unlock()
            writeChunk(frameBytes)
        }

        func executeStreamingWithVisionFallback() throws -> QwenLLMReply {
            do {
                if let cancellation, usesDefaultStreamingExec {
                    return try QwenBridgeLLMClient.callChatStreaming(
                        config: cfg,
                        systemPrompt: system,
                        messages: fullMessages,
                        allowImageTool: canDraw,
                        allowWebSearch: cfg.enableWebSearch,
                        cancellation: cancellation,
                        onTextDelta: onDelta
                    )
                }
                return try streamExec(cfg, system, fullMessages, canDraw, cfg.enableWebSearch, onDelta)
            } catch let err as QwenUpstreamError where err.isImageRejected {
                streamLock.lock()
                let alreadyStarted = startedStreaming
                streamLock.unlock()
                if alreadyStarted { throw err }
                let stripped = QwenProtocol.stripImages(from: fullMessages)
                if let cancellation, usesDefaultStreamingExec {
                    return try QwenBridgeLLMClient.callChatStreaming(
                        config: cfg,
                        systemPrompt: system,
                        messages: stripped,
                        allowImageTool: canDraw,
                        allowWebSearch: cfg.enableWebSearch,
                        cancellation: cancellation,
                        onTextDelta: onDelta
                    )
                }
                return try streamExec(cfg, system, stripped, canDraw, cfg.enableWebSearch, onDelta)
            }
        }

        do {
            let reply = try executeStreamingWithVisionFallback()
            streamLock.lock()
            streamClosed = true
            let didStream = startedStreaming
            let capturedStreamed = streamedText
            streamLock.unlock()

            if cancellation?.isCancelled == true { return }

            if didStream {
                let finalMemoryText = capturedStreamed.trimmingCharacters(in: .whitespacesAndNewlines)
                let summary = (parsed.feature == .vision)
                    ? QwenProtocol.deriveVisionSummary(from: finalMemoryText)
                    : QwenProtocol.deriveSummary(from: fullMessages)
                if canDraw, let drawCall = reply.toolCalls.first(where: { $0.name == "generate_image" }) {
                    do {
                        let prepared = try generateImageForToolCall(
                            drawCall,
                            replyText: reply.text,
                            fullMessages: fullMessages,
                            config: cfg
                        )
                        let appendedCaption: String = {
                            guard let explicit = prepared.explicitCaption, explicit != finalMemoryText else { return "" }
                            return explicit
                        }()
                        let memoryText: String = {
                            if !finalMemoryText.isEmpty && !appendedCaption.isEmpty {
                                return "\(finalMemoryText)\n\(appendedCaption)"
                            }
                            return finalMemoryText.isEmpty ? prepared.caption : finalMemoryText
                        }()
                        sessions.remember(
                            sessionID: sessionID,
                            messages: fullMessages + [QwenMessage(role: "assistant", parts: [.text(memoryText), .imageRef(id: prepared.stored.id, mime: prepared.stored.mime)])]
                        )
                        streamLock.lock()
                        let tail = sseStream.closingFramesWithAppendedImage(
                            trailingMembers: QwenProtocol.siriTextTrailingMembers(summary: summary),
                            citations: reply.citations,
                            imageURL: prepared.stored.url,
                            width: prepared.stored.width,
                            height: prepared.stored.height,
                            prompt: prepared.prompt,
                            caption: appendedCaption,
                            summary: summary
                        )
                        streamLock.unlock()
                        writeChunk(Data(tail.utf8))
                        return
                    } catch {
                        streamLock.lock()
                        let suffix = sseStream.deltaFrame(forTextChunk: "\n\n画图失败：\(error.localizedDescription)")
                            + sseStream.closingFrames(trailingMembers: QwenProtocol.siriTextTrailingMembers(summary: "画图失败"), citations: reply.citations)
                        streamLock.unlock()
                        writeChunk(Data(suffix.utf8))
                        return
                    }
                }
                if !finalMemoryText.isEmpty {
                    sessions.remember(sessionID: sessionID, messages: fullMessages + [QwenMessage(role: "assistant", parts: [.text(finalMemoryText)])])
                }
                streamLock.lock()
                let tail = sseStream.closingFrames(
                    trailingMembers: QwenProtocol.siriTextTrailingMembers(summary: summary),
                    citations: reply.citations
                )
                streamLock.unlock()
                writeChunk(Data(tail.utf8))
                return
            }

            // Nothing streamed yet (e.g. generate_image tool call, JSON-wrapped answer, or non-SSE upstream)
            if canDraw, let drawCall = reply.toolCalls.first(where: { $0.name == "generate_image" }) {
                let resp = handleImageToolCall(
                    drawCall,
                    replyText: reply.text,
                    fullMessages: fullMessages,
                    config: cfg,
                    sessionID: sessionID,
                    resumed: resumed,
                    continueURL: continueURL
                )
                writeChunk(resp.serialize())
                return
            }

            let unwrapped = QwenProtocol.unwrapAssistantJSONReply(reply.text).trimmingCharacters(in: .whitespacesAndNewlines)
            let fallbackEmpty = (parsed.feature == .vision) ? "未能识别图片内容，请重试。" : "模型返回内容为空，请重试。"
            let finalText = unwrapped.isEmpty ? fallbackEmpty : unwrapped
            sessions.remember(sessionID: sessionID, messages: fullMessages + [QwenMessage(role: "assistant", parts: [.text(finalText)])])
            let summary = (parsed.feature == .vision)
                ? QwenProtocol.deriveVisionSummary(from: finalText)
                : QwenProtocol.deriveSummary(from: fullMessages)
            let sse = QwenProtocol.buildSiriTextSSE(
                answer: finalText,
                summary: summary,
                continueURL: continueURL,
                model: modelID,
                sessionID: sessionID,
                resumed: resumed,
                citations: reply.citations
            )
            writeChunk(QwenHTTPResponse.sse(sse).serialize())
        } catch {
            streamLock.lock()
            streamClosed = true
            let didStream = startedStreaming
            let suffixIfStreamed: String? = didStream
                ? (sseStream.deltaFrame(forTextChunk: "\n\n（中断：\(error.localizedDescription)）")
                    + sseStream.closingFrames(trailingMembers: QwenProtocol.siriTextTrailingMembers(summary: "提示"), citations: []))
                : nil
            streamLock.unlock()
            if cancellation?.isCancelled == true { return }
            let msg = "大模型调用失败（\(cfg.provider.shortLabel) · \(cfg.effectiveModel)）：\n\(error.localizedDescription)"
            if let suffix = suffixIfStreamed {
                writeChunk(Data(suffix.utf8))
            } else {
                writeChunk(errorSSE(msg, parsed: parsed, sessionID: sessionID, resumed: resumed, continueURL: continueURL).serialize())
            }
        }
    }

    private func handleAIRequest(_ parsed: QwenParsedRequest, config cfg: QwenBridgeConfig) -> QwenHTTPResponse {
        let resumed = parsed.sessionID != nil
        let sessionID = parsed.sessionID ?? QwenProtocol.newSessionID()
        let prior = parsed.sessionID.map { sessions.recall(sessionID: $0) } ?? []
        let fullMessages = Self.mergeSessionMessages(prior: prior, incoming: parsed.messages)
        let continueURL = cfg.provider.continueSiteURL

        // Validate key / URL / model cleanly inside SSE so Siri gives actionable guidance.
        if cfg.normalizedBaseURL().isEmpty || cfg.effectiveModel.isEmpty {
            let msg = "Mac解锁助手千问桥接尚未配置完整（请检查服务商地址与模型名称）。"
            return errorSSE(msg, parsed: parsed, sessionID: sessionID, resumed: resumed, continueURL: continueURL)
        }

        do {
            switch parsed.feature {
            case .compose:
                let system = QwenProtocol.composeSystemPrompt(cfg.systemPrompt.isEmpty ? nil : cfg.systemPrompt)
                let reply = try callChatWithVisionFallback(config: cfg, system: system, messages: fullMessages, allowImageTool: false, allowWebSearch: false)
                let (body, refs) = QwenProtocol.splitCompose(reply.text)
                let finalBody = body.isEmpty ? reply.text : body
                if !finalBody.isEmpty {
                    sessions.remember(sessionID: sessionID, messages: fullMessages + [QwenMessage(role: "assistant", parts: [.text(finalBody)])])
                }
                let sse = QwenProtocol.buildComposeSSE(
                    body: finalBody.isEmpty ? "模型返回内容为空，请重试。" : finalBody,
                    refinements: finalBody.isEmpty ? QwenProtocol.blankRefinements : refs,
                    contentKey: parsed.contentKey,
                    continueURL: continueURL,
                    sessionID: sessionID,
                    resumed: resumed
                )
                return .sse(sse)

            case .vision:
                let reply = try callChatWithVisionFallback(config: cfg, system: QwenProtocol.defaultVisionPrompt, messages: fullMessages, allowImageTool: false, allowWebSearch: cfg.enableWebSearch)
                let answer = reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
                let finalText = answer.isEmpty ? "未能识别图片内容，请重试。" : answer
                sessions.remember(sessionID: sessionID, messages: fullMessages + [QwenMessage(role: "assistant", parts: [.text(finalText)])])
                let sse = QwenProtocol.buildSiriTextSSE(
                    answer: finalText,
                    summary: QwenProtocol.deriveVisionSummary(from: finalText),
                    continueURL: continueURL,
                    model: QwenBridgeConstants.siriVisionModelID,
                    sessionID: sessionID,
                    resumed: resumed,
                    citations: reply.citations
                )
                return .sse(sse)

            case .chat:
                let system = cfg.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? QwenProtocol.defaultSystemPrompt
                    : cfg.systemPrompt
                let canDraw = cfg.resolvedImageTarget() != nil
                let reply = try callChatWithVisionFallback(
                    config: cfg,
                    system: system,
                    messages: fullMessages,
                    allowImageTool: canDraw,
                    allowWebSearch: cfg.enableWebSearch
                )

                if canDraw, let drawCall = reply.toolCalls.first(where: { $0.name == "generate_image" }) {
                    return handleImageToolCall(
                        drawCall,
                        replyText: reply.text,
                        fullMessages: fullMessages,
                        config: cfg,
                        sessionID: sessionID,
                        resumed: resumed,
                        continueURL: continueURL
                    )
                }

                let answer = reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
                let finalText = answer.isEmpty ? "模型返回内容为空，请重试。" : answer
                sessions.remember(sessionID: sessionID, messages: fullMessages + [QwenMessage(role: "assistant", parts: [.text(finalText)])])
                let sse = QwenProtocol.buildSiriTextSSE(
                    answer: finalText,
                    summary: QwenProtocol.deriveSummary(from: fullMessages),
                    continueURL: continueURL,
                    model: QwenBridgeConstants.siriModelID,
                    sessionID: sessionID,
                    resumed: resumed,
                    citations: reply.citations
                )
                return .sse(sse)
            }
        } catch {
            let reason = error.localizedDescription
            let msg = "大模型调用失败（\(cfg.provider.shortLabel) · \(cfg.effectiveModel)）：\n\(reason)"
            return errorSSE(msg, parsed: parsed, sessionID: sessionID, resumed: resumed, continueURL: continueURL)
        }
    }

    private func callChatWithVisionFallback(
        config cfg: QwenBridgeConfig,
        system: String,
        messages: [QwenMessage],
        allowImageTool: Bool,
        allowWebSearch: Bool
    ) throws -> QwenLLMReply {
        do {
            return try chatExecutor(cfg, system, messages, allowImageTool, allowWebSearch)
        } catch let err as QwenUpstreamError where err.isImageRejected {
            let stripped = QwenProtocol.stripImages(from: messages)
            return try chatExecutor(cfg, system, stripped, allowImageTool, allowWebSearch)
        }
    }

    private enum QwenImageToolError: LocalizedError {
        case unsupportedImage

        var errorDescription: String? {
            "返回的图片格式不受支持或体积超过限制（仅支持 PNG / JPEG / WebP）。"
        }
    }

    private func generateImageForToolCall(
        _ call: QwenToolCall,
        replyText: String,
        fullMessages: [QwenMessage],
        config cfg: QwenBridgeConfig
    ) throws -> (prompt: String, explicitCaption: String?, caption: String, stored: QwenStoredImage) {
        let prompt = ((call.arguments["prompt"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? QwenProtocol.deriveUserText(from: fullMessages)
        let explicitCaption = ((call.arguments["caption"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
        let trimmedReply = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        let caption = explicitCaption ?? (trimmedReply.isEmpty ? prompt : trimmedReply)
        let useRefs = (call.arguments["use_input_images"] as? Bool) ?? false
        let refImages = useRefs ? collectReferenceImages(from: fullMessages) : []
        let rawBytes = try imageExecutor(cfg, prompt, refImages)
        guard let stored = images.store(data: rawBytes) else {
            throw QwenImageToolError.unsupportedImage
        }
        return (prompt, explicitCaption, caption, stored)
    }

    private func handleImageToolCall(
        _ call: QwenToolCall,
        replyText: String,
        fullMessages: [QwenMessage],
        config cfg: QwenBridgeConfig,
        sessionID: String,
        resumed: Bool,
        continueURL: String
    ) -> QwenHTTPResponse {
        do {
            let prepared = try generateImageForToolCall(call, replyText: replyText, fullMessages: fullMessages, config: cfg)
            let assistantParts: [QwenMessagePart] = [.text(prepared.caption), .imageRef(id: prepared.stored.id, mime: prepared.stored.mime)]
            sessions.remember(sessionID: sessionID, messages: fullMessages + [QwenMessage(role: "assistant", parts: assistantParts)])
            let sse = QwenProtocol.buildSiriImageSSE(
                imageURL: prepared.stored.url,
                width: prepared.stored.width,
                height: prepared.stored.height,
                prompt: prepared.prompt,
                caption: prepared.caption,
                summary: QwenProtocol.deriveSummary(from: fullMessages),
                continueURL: continueURL,
                sessionID: sessionID,
                resumed: resumed
            )
            return .sse(sse)
        } catch QwenImageToolError.unsupportedImage {
            let errSSE = QwenProtocol.buildSiriTextSSE(
                answer: "画图失败：返回的图片格式不受支持或体积超过限制（仅支持 PNG / JPEG / WebP）。",
                summary: "画图失败",
                continueURL: continueURL,
                sessionID: sessionID,
                resumed: resumed
            )
            return .sse(errSSE)
        } catch {
            let errSSE = QwenProtocol.buildSiriTextSSE(
                answer: "画图失败：\n\(error.localizedDescription)",
                summary: "画图失败",
                continueURL: continueURL,
                sessionID: sessionID,
                resumed: resumed
            )
            return .sse(errSSE)
        }
    }

    private func collectReferenceImages(from messages: [QwenMessage]) -> [(mime: String, base64: String)] {
        for msg in messages.reversed() {
            var found: [(String, String)] = []
            for part in msg.parts {
                if found.count >= 4 { break }
                switch part {
                case .image(let mime, let b64):
                    found.append((mime, b64))
                case .imageRef(let id, let mime):
                    if let stored = images.lookup(id: id) {
                        found.append((stored.mime.isEmpty ? mime : stored.mime, stored.data.base64EncodedString()))
                    }
                case .text:
                    break
                }
            }
            if !found.isEmpty { return found }
        }
        return []
    }

    private func errorSSE(_ text: String, parsed: QwenParsedRequest, sessionID: String, resumed: Bool, continueURL: String) -> QwenHTTPResponse {
        if parsed.isCompose {
            return .sse(QwenProtocol.buildComposeSSE(
                body: text,
                refinements: QwenProtocol.blankRefinements,
                contentKey: parsed.contentKey,
                continueURL: continueURL,
                sessionID: sessionID,
                resumed: resumed
            ))
        }
        return .sse(QwenProtocol.buildSiriTextSSE(
            answer: text,
            summary: "提示",
            continueURL: continueURL,
            sessionID: sessionID,
            resumed: resumed
        ))
    }
}

// MARK: - Native Network.framework TLS Listener

final class QwenBridgeTLSServer {
    private let identity: SecIdentity
    private let orchestrator: QwenBridgeOrchestrator
    private let ioQueue = DispatchQueue(label: "MacOverseas.QwenBridge.TLS.IO")
    private let workQueue = DispatchQueue(label: "MacOverseas.QwenBridge.TLS.Work", attributes: .concurrent)
    private let workLimiter = DispatchSemaphore(value: 16)
    private let requestReadTimeoutSeconds: TimeInterval = 15
    private var listeners: [NWListener] = []
    private(set) var boundPort: UInt16 = 0

    init(identity: SecIdentity, orchestrator: QwenBridgeOrchestrator) {
        self.identity = identity
        self.orchestrator = orchestrator
    }

    func start(port: UInt16, bindIPv6: Bool = false) throws {
        let v4 = try makeListener(host: "127.0.0.1", port: port)
        boundPort = try startListenerAndWaitReady(v4)
        listeners.append(v4)
        if bindIPv6 && boundPort > 0 {
            do {
                let v6 = try makeListener(host: "::1", port: boundPort)
                _ = try startListenerAndWaitReady(v6)
                listeners.append(v6)
            } catch {
                fputs("[QwenBridge] IPv6 [::1]:\(boundPort) bind skipped: \(error.localizedDescription)\n", stderr)
            }
        }
    }

    func stop() {
        for l in listeners { l.cancel() }
        listeners.removeAll()
    }

    private func makeListener(host: String, port: UInt16) throws -> NWListener {
        let tlsOpts = NWProtocolTLS.Options()
        guard let secID = sec_identity_create(identity) else {
            throw QwenBridgeCertError.invalidMaterial("sec_identity_create failed")
        }
        sec_protocol_options_set_local_identity(tlsOpts.securityProtocolOptions, secID)
        sec_protocol_options_set_min_tls_protocol_version(tlsOpts.securityProtocolOptions, .TLSv12)
        sec_protocol_options_add_tls_application_protocol(tlsOpts.securityProtocolOptions, "http/1.1")

        let params = NWParameters(tls: tlsOpts)
        params.allowLocalEndpointReuse = true
        let endpointPort: NWEndpoint.Port = (port == 0) ? .any : (NWEndpoint.Port(rawValue: port) ?? .any)
        params.requiredLocalEndpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: endpointPort)
        let listener = try NWListener(using: params)
        listener.newConnectionHandler = { [weak self] conn in
            self?.handleConnection(conn)
        }
        return listener
    }

    private func startListenerAndWaitReady(_ listener: NWListener) throws -> UInt16 {
        let sem = DispatchSemaphore(value: 0)
        var startError: Error?
        var resolvedPort: UInt16 = 0
        var signaled = false
        let lock = NSLock()

        listener.stateUpdateHandler = { state in
            lock.lock()
            let already = signaled
            switch state {
            case .ready:
                resolvedPort = listener.port?.rawValue ?? 0
                signaled = true
                lock.unlock()
                if !already { sem.signal() }
            case .failed(let err):
                startError = err
                signaled = true
                lock.unlock()
                if !already { sem.signal() }
            default:
                lock.unlock()
            }
        }
        listener.start(queue: ioQueue)
        if sem.wait(timeout: .now() + 5) == .timedOut {
            listener.cancel()
            throw QwenBridgeCertError.commandFailed("TLS listener timed out starting")
        }
        if let startError {
            listener.cancel()
            throw startError
        }
        return resolvedPort
    }

    private func handleConnection(_ conn: NWConnection) {
        let cancellation = QwenStreamCancellation()
        let readTimer = DispatchSource.makeTimerSource(queue: ioQueue)
        var timerActive = true
        func stopReadTimer() {
            if timerActive {
                timerActive = false
                readTimer.cancel()
            }
        }
        readTimer.schedule(deadline: .now() + requestReadTimeoutSeconds)
        readTimer.setEventHandler {
            timerActive = false
            cancellation.cancel()
            conn.cancel()
        }
        readTimer.resume()

        conn.stateUpdateHandler = { state in
            switch state {
            case .failed, .cancelled:
                stopReadTimer()
                cancellation.cancel()
            default:
                break
            }
        }
        conn.start(queue: ioQueue)
        var buffer = Data()

        func readMore() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, err in
                guard let self else {
                    stopReadTimer()
                    cancellation.cancel()
                    conn.cancel()
                    return
                }
                if let data, !data.isEmpty {
                    buffer.append(data)
                }
                switch QwenHTTPParser.tryParse(buffer) {
                case .complete(let request):
                    stopReadTimer()
                    self.workQueue.async {
                        self.workLimiter.wait()
                        defer { self.workLimiter.signal() }
                        if cancellation.isCancelled { return }
                        let sendGroup = DispatchGroup()
                        let sendQueue = DispatchQueue(label: "MacOverseas.QwenBridge.TLS.Send")
                        let sendLock = NSLock()
                        var sendClosed = false
                        self.orchestrator.handleStreaming(request, cancellation: cancellation) { chunk in
                            guard !chunk.isEmpty else { return }
                            sendLock.lock()
                            guard !sendClosed, !cancellation.isCancelled else {
                                sendLock.unlock()
                                return
                            }
                            sendGroup.enter()
                            sendLock.unlock()
                            sendQueue.async {
                                conn.send(content: chunk, completion: .contentProcessed { sendErr in
                                    if sendErr != nil { cancellation.cancel() }
                                    sendGroup.leave()
                                })
                            }
                        }
                        sendLock.lock()
                        sendClosed = true
                        sendLock.unlock()
                        sendGroup.notify(queue: sendQueue) {
                            conn.send(content: nil, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in
                                conn.cancel()
                            })
                        }
                    }
                case .invalid(let msg):
                    stopReadTimer()
                    let bad = QwenHTTPResponse.plain(msg, statusCode: 400, reason: "Bad Request").serialize()
                    conn.send(content: bad, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in
                        conn.cancel()
                    })
                case .incomplete:
                    if isComplete || err != nil {
                        stopReadTimer()
                        cancellation.cancel()
                        conn.cancel()
                    } else {
                        readMore()
                    }
                }
            }
        }

        readMore()
    }
}
