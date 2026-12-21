import Foundation
import JavaScriptCore

var passed = 0
func expect(_ cond: Bool, _ msg: String) {
    if !cond {
        fputs("FAIL: \(msg)\n", stderr)
        exit(1)
    }
}

func test(_ name: String, _ body: () -> Void) {
    AppLanguageManager.withLanguage(.zhHans) {
        body()
    }
    passed += 1
    print("PASS: \(name)")
}

func makeProbes(
    pepGcc: String? = "US",
    pepGccDirect: String? = nil,
    mapsTile: ProbeOutcome = .ok(detail: "连通"),
    siri: ProbeOutcome = .ok(detail: "连通"),
    pccRelay: ProbeOutcome = .ok(detail: "连通"),
    chatgpt: ProbeOutcome = .ok(detail: "出口 US"),
    privateRelay: ProbeOutcome = .ok(detail: "连通"),
    fakeIPDetected: Bool = false,
    ipv6BypassRisk: Bool = false,
    customTrustedCACount: Int = 0,
    appleMITMDetected: Bool = false,
    appleTLSIssuer: String? = nil,
    proxyMode: ProxyModeKind = .tunActive,
    cleanliness: ProxyCleanlinessSnapshot = ProxyCleanlinessSnapshot(
        status: .ok(detail: "IPPure"),
        sourceName: "IPPure",
        maskedIP: "45.78.*.*",
        countryCode: "US",
        regionName: "California",
        cityName: "Los Angeles",
        asn: 25820,
        organization: "Cluster Logic Inc",
        fraudScore: 28,
        isResidential: false,
        isBroadcast: true,
        cloudflareLoc: "US",
        cloudflareColo: "LAX",
        cloudflareWarp: "off",
        splitExitIPDetected: false
    ),
    appleCDN: AppleCDNProbeSnapshot = AppleCDNProbeSnapshot(
        status: .fastDirect(edgeLabel: "金山云国内 CDN", handshakeMs: 48),
        handshakeMs: 48,
        totalMs: 120,
        edgeHint: "金山云国内 CDN",
        fakeIPDetected: false
    )
) -> NetworkProbeSnapshot {
    NetworkProbeSnapshot(
        pepGcc: pepGcc,
        pepGccDirect: pepGccDirect,
        mapsTile: mapsTile,
        siri: siri,
        pccRelay: pccRelay,
        chatgpt: chatgpt,
        privateRelay: privateRelay,
        fakeIPDetected: fakeIPDetected,
        ipv6BypassRisk: ipv6BypassRisk,
        customTrustedCACount: customTrustedCACount,
        appleMITMDetected: appleMITMDetected,
        appleTLSIssuer: appleTLSIssuer,
        proxyMode: proxyMode,
        cleanliness: cleanliness,
        appleCDN: appleCDN
    )
}

func makeSnapshot(
    region: DeviceRegionClass = .chinaMainland(code: "CH/A"),
    isArm64: Bool = true,
    kextDisabled: Bool = false,
    hasSpoofKext: Bool = false,
    amfiBypass: Bool = false,
    macGPS: MacGPSInstallInfo? = MacGPSInstallInfo(path: "/Applications/Mac位置修改.app", version: "1.4.0-beta.8", supportsDeepLink: true, syncCountryEnabled: true, lastOperationAction: "applied"),
    primaryLanguage: String = "en-US",
    locale: String = "zh-Hans_US",
    regionCode: String = "US",
    countrydCombined: [String] = ["US"],
    countrydLocked: Bool = true,
    tileStatus: ActiveTileGroupStatus = .international,
    eligibility: EligibilitySnapshot = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER", answer: 4, status: ["OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3, "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3, "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 3, "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3], eligibleSiriLanguage: "en-US", linwoodAvailability: nil),
        americium: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_AMERICIUM", answer: 4, status: ["OS_ELIGIBILITY_INPUT_HAS_LINWOOD": 3], eligibleSiriLanguage: nil, linwoodAvailability: 1),
        foundationModels: nil,
        siriWithAppIntents: nil,
        personalQA: nil,
        countryLocationCodes: ["US"],
        countryLocationSetter: "countryd(100)",
        iCloudCountryCode: "US",
        appStoreCountryCode: "US",
        billingCountryCode: "US",
        deviceLocaleInput: "US",
        linwoodAvailabilityInput: 1
    ),
    eligibilityLockedFiles: [EligibilityLockedFile] = [],
    probes: NetworkProbeSnapshot = makeProbes(),
    qwenBridge: QwenBridgePublicStatus = .notInstalled,
    systemQwenExtension: SystemQwenExtensionState = .unknown,
    qwenBridgeHelperOutdated: Bool = false
) -> SystemEnvironmentSnapshot {
    SystemEnvironmentSnapshot(
        hardwareModel: "Mac15,9",
        architecture: isArm64 ? "Apple Silicon (arm64)" : "Intel (x86_64)",
        isAppleSilicon: isArm64,
        osVersionString: "Version 27.2.1",
        regionClass: region,
        sip: SIPStatusInfo(rawSummary: kextDisabled ? "Custom" : "Enabled", isEnabled: !kextDisabled, isCustom: kextDisabled, kextSigningDisabled: kextDisabled),
        hasRegionSpoofKext: hasSpoofKext,
        amfiBypassDetected: amfiBypass,
        macGPS: macGPS,
        detectedProxyClient: .clashYAML,
        detectedProxyAppName: "Clash Verge",
        detectedProxyAppPath: "/Applications/Clash Verge.app",
        primaryLanguage: primaryLanguage,
        localeIdentifier: locale,
        systemRegionCode: regionCode,
        countrydPresent: true,
        countrydLocked: countrydLocked,
        countrydCombined: countrydCombined,
        countrydWiFi: countrydCombined,
        countrydGeoIP: countrydCombined,
        geoServicesCountryCode: countrydCombined.first,
        tileGroupStatus: tileStatus,
        eligibility: eligibility,
        eligibilityLockedFiles: eligibilityLockedFiles,
        probes: probes,
        qwenBridge: qwenBridge,
        systemQwenExtension: systemQwenExtension,
        qwenBridgeHelperOutdated: qwenBridgeHelperOutdated
    )
}

test("3-state Region-info classifier separates CH/A mainland, spoofedByKext, nativeOverseas, and unknown") {
    expect(CompanionParsers.classifyRegionInfo("CH/A\0\0", hasRegionSpoofKext: false) == .chinaMainland(code: "CH/A"), "CH/A without kext is chinaMainland")
    expect(CompanionParsers.classifyRegionInfo("LL/A", hasRegionSpoofKext: true) == .spoofedByKext(code: "LL/A"), "LL/A with RegionSpoof.kext is spoofedByKext")
    expect(CompanionParsers.classifyRegionInfo("LL/A", hasRegionSpoofKext: false) == .nativeOverseas(code: "LL/A"), "LL/A without kext is nativeOverseas")
    expect(CompanionParsers.classifyRegionInfo("ZP/A", hasRegionSpoofKext: false) == .nativeOverseas(code: "ZP/A"), "ZP/A is nativeOverseas")
    expect(CompanionParsers.classifyRegionInfo("", hasRegionSpoofKext: false) == .unknown, "empty -> unknown")
    expect(CompanionParsers.classifyRegionInfo(nil, hasRegionSpoofKext: false) == .unknown, "nil -> unknown")
}

test("ActiveTileGroup host-first classifier avoids autonavi revgeo false positives on international pbd") {
    let mixedIntl = Data("...https://gspe19-ssl.ls.apple.com/tiles...revgeo_autonavi_attr...".utf8)
    expect(CompanionParsers.inspectActiveTileGroup(data: mixedIntl) == .international, "gspe19-ssl wins over residual autonavi attribution")

    let explicitCN = Data("...https://gspe19-cn-ssl.ls.apple.com/tiles...https://gspe19-ssl.ls.apple.com/...".utf8)
    expect(CompanionParsers.inspectActiveTileGroup(data: explicitCN) == .chinaAutoNavi, "explicit -cn-ssl wins as chinaAutoNavi")

    let fallbackCN = Data("...autonavi_only_payload...".utf8)
    expect(CompanionParsers.inspectActiveTileGroup(data: fallbackCN) == .chinaAutoNavi, "autonavi fallback works when no intl host exists")
}

test("ChatGPT cdn-cgi/trace parser distinguishes supported locations, blocked HK/CN, and 403") {
    expect(CompanionParsers.classifyChatGPTTrace(statusCode: 200, body: "fl=1\nloc=US\ntls=TLSv1.3\n") == .ok(detail: "出口 US"), "US allowed")
    expect(CompanionParsers.classifyChatGPTTrace(statusCode: 200, body: "loc=JP\n") == .ok(detail: "出口 JP"), "JP allowed")
    expect(CompanionParsers.classifyChatGPTTrace(statusCode: 200, body: "loc=HK\n") == .blocked(detail: "出口 HK（OpenAI 不支持）"), "HK blocked")
    expect(CompanionParsers.classifyChatGPTTrace(statusCode: 403, body: "") == .blocked(detail: "HTTP 403（地区/风控受限）"), "403 blocked")
}

test("Maps tile probe classifier accepts Fastly/Varnish root 403 and Apple 404 while flagging generic 403") {
    expect(CompanionParsers.classifyMapsTileResponse(statusCode: 403, headers: ["Server": "Varnish", "x-cdn": "fsly"]) == .ok(detail: "连通"), "Fastly Varnish root 403 on gspe19-ssl is reachable")
    expect(CompanionParsers.classifyMapsTileResponse(statusCode: 404, headers: ["Server": "Apple"]) == .ok(detail: "连通"), "Apple gspe21-ssl 404 is reachable")
    expect(CompanionParsers.classifyMapsTileResponse(statusCode: 403, headers: ["Server": "nginx"]) == .blocked(detail: "HTTP 403"), "Generic proxy/WAF 403 remains blocked")
}

test("Apple TLS MITM inspector drops leaf CN so forged *.apple.com MITM certs are actually caught") {
    let genuine = CompanionParsers.inspectAppleTLSChain(
        summaries: ["or11sa-p01.siri.apple.com", "Apple Public EV Server ECC CA 1 - G1", "DigiCert Global Root G3"],
        trusted: true
    )
    expect(!genuine.detected, "genuine Apple + DigiCert chain is clean")

    let surgeMITM = CompanionParsers.inspectAppleTLSChain(
        summaries: ["guzzoni.apple.com", "Surge Generated CA"],
        trusted: true
    )
    expect(surgeMITM.detected && surgeMITM.issuer == "Surge Generated CA", "Surge MITM on guzzoni.apple.com must be detected despite leaf containing 'apple'")

    let charlesMITM = CompanionParsers.inspectAppleTLSChain(
        summaries: ["gspe1-ssl.ls.apple.com", "Charles Proxy CA"],
        trusted: true
    )
    expect(charlesMITM.detected, "Charles MITM on apple.com must be detected")

    let selfSignedTrusted = CompanionParsers.inspectAppleTLSChain(summaries: ["guzzoni.apple.com"], trusted: true)
    expect(selfSignedTrusted.detected, "trusted self-signed leaf on apple.com is MITM")
    let selfSignedUntrusted = CompanionParsers.inspectAppleTLSChain(summaries: ["guzzoni.apple.com"], trusted: false)
    expect(!selfSignedUntrusted.detected, "untrusted self-signed leaf is not verified MITM")
}

test("TUN IPv4 classifier recognizes sing-box/FlClash 172.18-19 subnets and pepGccDirect rescues transparent gateway + local HTTP proxy") {
    expect(CompanionParsers.isLikelyProxyTUNIPv4("198.18.0.1"), "Clash/Surge 198.18 TUN detected")
    expect(CompanionParsers.isLikelyProxyTUNIPv4("172.19.0.1"), "sing-box/FlClash 172.19 TUN detected")
    expect(CompanionParsers.isLikelyProxyTUNIPv4("172.18.0.1"), "172.18 TUN detected")
    expect(!CompanionParsers.isLikelyProxyTUNIPv4("100.64.0.1"), "Tailscale CGNAT is not proxy TUN")
    expect(!CompanionParsers.isLikelyProxyTUNIPv4("192.168.31.2"), "LAN IP is not proxy TUN")

    let sysOnlyCN = makeProbes(pepGcc: "US", pepGccDirect: "CN", proxyMode: .systemProxyOnly)
    expect(!sysOnlyCN.isDaemonTrafficRouted, "systemProxyOnly with direct CN is NOT daemon-routed")
    let sysOnlyTransparentUS = makeProbes(pepGcc: "US", pepGccDirect: "US", proxyMode: .systemProxyOnly)
    expect(sysOnlyTransparentUS.isDaemonTrafficRouted, "systemProxyOnly with direct US proves transparent gateway/TUN routing")
    let evNews = ScenarioEvaluator.evaluate(.appleNews, snapshot: makeSnapshot(probes: sysOnlyTransparentUS), probesLoading: false)
    expect(evNews.readiness == .ready, "Apple News passes when transparent router routes daemons overseas")
}

test("Apple Intelligence Step 2 catches Device vs Siri language mismatch even when system language is English") {
    let mismatchElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER",
            answer: 2,
            status: [
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3,
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_AND_SIRI_LANGUAGE_MATCH": 2,
            ],
            eligibleSiriLanguage: nil,
            linwoodAvailability: nil
        ),
        americium: nil, foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
        countryLocationCodes: ["US"], countryLocationSetter: "countryd(100)",
        iCloudCountryCode: "US", appStoreCountryCode: "US", billingCountryCode: "US",
        deviceLocaleInput: "US", linwoodAvailabilityInput: nil
    )
    expect(!mismatchElig.greymatterAcceptsCurrentLanguage && mismatchElig.isGreymatterLanguageMismatch, "language mismatch detected")
    let snap = makeSnapshot(region: .nativeOverseas(code: "LL/A"), primaryLanguage: "en-US", eligibility: mismatchElig)
    let ev = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: snap, probesLoading: false)
    expect(ev.steps[1].completed == false && (ev.steps[1].blockerReason?.contains("不一致") == true), "Step 2 fails on Device/Siri language mismatch")
}

test("Eligibility parser reads GREYMATTER vs AMERICIUM, Linwood gate, and Chinese acceptance accurately") {
    let plistObj: [String: Any] = [
        "OS_ELIGIBILITY_DOMAIN_GREYMATTER": [
            "os_eligibility_answer_t": 2,
            "context": ["OS_ELIGIBILITY_CONTEXT_ELIGIBLE_SIRI_LANGUAGE": "zh-CN"],
            "status": [
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
            ],
        ],
        "OS_ELIGIBILITY_DOMAIN_AMERICIUM": [
            "os_eligibility_answer_t": 2,
            "context": ["OS_ELIGIBILITY_CONTEXT_LINWOOD_AVAILABILITY": 0],
            "status": [
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 2,
                "OS_ELIGIBILITY_INPUT_HAS_LINWOOD": 2,
            ],
        ],
    ]
    let data = try! PropertyListSerialization.data(fromPropertyList: plistObj, format: .binary, options: 0)
    let el = CompanionParsers.parseEligibility(eligibilityData: data, inputsData: nil)
    expect(el.greymatterAcceptsCurrentLanguage, "GREYMATTER accepts Chinese when status==3")
    expect(el.americiumLanguageBlocked, "AMERICIUM flags Chinese as blocked")
    expect(el.americiumLinwoodBlocked, "AMERICIUM surfaces HAS_LINWOOD=2 / linwoodAvailability=0")
    expect(el.isDeviceRegionBlockedByEligibility, "detects DEVICE_REGION_CODE blocker")
    expect(el.isCountryLocationBlockedByEligibility, "detects COUNTRY_LOCATION blocker")
}

test("Step-centric evaluator aligns readiness with remaining steps, suppresses Fake-IP noise, and handles MITM") {
    // Healthy spoofed Mac with Fake-IP TUN enabled -> STILL READY (no false Fake-IP error!)
    let healthySpoofed = makeSnapshot(
        region: .spoofedByKext(code: "LL/A"),
        hasSpoofKext: true,
        probes: makeProbes(fakeIPDetected: true, proxyMode: .tunActive)
    )
    let evReady = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: healthySpoofed, probesLoading: false)
    expect(evReady.readiness == .ready, "spoofed Mac with healthy Fake-IP TUN is ready")
    expect(evReady.nextIncompleteStep(manualDoneIDs: []) == nil, "no incomplete next step when ready")
    expect(evReady.steps[0].doneSummary.contains("已伪装"), "step 1 doneSummary reflects spoofed kext state")

    // Step 3 fails when countryd is CN -> nextIncompleteStep points directly to Step 3 with openMacGPS primaryAction!
    let step3Broken = makeSnapshot(
        region: .nativeOverseas(code: "LL/A"),
        countrydCombined: ["CN"],
        countrydLocked: false
    )
    let evStep3 = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: step3Broken, probesLoading: false)
    expect(evStep3.readiness == .needsSteps(remaining: 1), "exactly 1 step remaining")
    let next = evStep3.nextIncompleteStep(manualDoneIDs: [])
    expect(next?.number == 3, "nextIncompleteStep points directly to step 3")
    if case .openMacGPS(let preset, _) = next?.primaryAction {
        expect(preset == "apple-park", "step 3 primary action pre-fills Apple Park in MacGPS")
    } else {
        expect(false, "step 3 must provide direct openMacGPS primary action")
    }

    // Dual-verified Apple MITM breaks step 4
    let mitmSnap = makeSnapshot(
        region: .nativeOverseas(code: "LL/A"),
        probes: makeProbes(customTrustedCACount: 1, appleMITMDetected: true, appleTLSIssuer: "Surge Proxy CA")
    )
    let evMitm = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: mitmSnap, probesLoading: false)
    expect(evMitm.steps[3].completed == false && (evMitm.steps[3].blockerReason?.contains("MITM") == true), "verified MITM blocks step 4")
}

test("Locked overseas countryd with China Wi-Fi 802.11d eligibility noise does not loop Apple Intelligence step 3") {
    // Real macOS in China after reboot: countryd disk cache is US + uchg locked, GREYMATTER=4 (eligible),
    // but countryd scanned China Wi-Fi APs in memory and pushed CN to eligibility_inputs (COUNTRY_LOCATION=2).
    let wifiNoiseElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER",
            answer: 4,
            status: [
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 3,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3,
            ],
            eligibleSiriLanguage: "zh-CN",
            linwoodAvailability: nil
        ),
        americium: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_AMERICIUM",
            answer: 2,
            status: [
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 2,
                "OS_ELIGIBILITY_INPUT_HAS_LINWOOD": 2,
            ],
            eligibleSiriLanguage: nil,
            linwoodAvailability: 0
        ),
        foundationModels: nil,
        siriWithAppIntents: nil,
        personalQA: nil,
        countryLocationCodes: ["CN"],
        countryLocationSetter: "countryd(524)",
        iCloudCountryCode: "US",
        appStoreCountryCode: "US",
        billingCountryCode: "US",
        deviceLocaleInput: "US",
        linwoodAvailabilityInput: 0
    )
    expect(!wifiNoiseElig.isGreymatterCountryLocationBlocking, "GREYMATTER=4 is not blocked by COUNTRY_LOCATION=2")

    let realUserSnap = makeSnapshot(
        region: .spoofedByKext(code: "LL/A"),
        hasSpoofKext: true,
        primaryLanguage: "zh-Hans-US",
        locale: "zh-Hans_US",
        regionCode: "US",
        countrydCombined: ["US"],
        countrydLocked: true,
        eligibility: wifiNoiseElig
    )
    let evUser = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: realUserSnap, probesLoading: false)
    expect(evUser.readiness == .ready, "locked US countryd + GREYMATTER=4 must be ready despite Wi-Fi CN eligibility noise")
    expect(evUser.steps[2].completed == true, "ai.step3 passes without looping")

    // CH/A Mac before kext unlock whose countryd is already US+locked: step 3 still passes (only step 1 remains)
    let chPreUnlockElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER",
            answer: 2,
            status: [
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 3,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2,
            ],
            eligibleSiriLanguage: "zh-CN",
            linwoodAvailability: nil
        ),
        americium: nil, foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
        countryLocationCodes: ["CN"], countryLocationSetter: "countryd(524)",
        iCloudCountryCode: "US", appStoreCountryCode: "US", billingCountryCode: "US",
        deviceLocaleInput: "US", linwoodAvailabilityInput: nil
    )
    let chLockedUSSnap = makeSnapshot(
        region: .chinaMainland(code: "CH/A"),
        countrydCombined: ["US"],
        countrydLocked: true,
        eligibility: chPreUnlockElig
    )
    let evCH = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: chLockedUSSnap, probesLoading: false)
    expect(evCH.steps[0].completed == false && evCH.steps[2].completed == true, "already-locked US countryd does not falsely fail step 3 on CH/A")

    // Unlocked countryd with blocking GREYMATTER=2 still fails step 3 and prompts locking
    let unlockedSnap = makeSnapshot(
        region: .nativeOverseas(code: "LL/A"),
        countrydCombined: ["US"],
        countrydLocked: false,
        eligibility: chPreUnlockElig
    )
    let evUnlocked = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: unlockedSnap, probesLoading: false)
    expect(evUnlocked.steps[2].completed == false, "unlocked countryd with GREYMATTER=2 still prompts step 3 lock")
}

test("Apple News decoupled from ActiveTileGroup, Private Relay uses real iCloudCountryCode, Media Suite removes Fitness+") {
    // Apple News ready even if ActiveTileGroup is missing (decoupled!)
    let newsSnap = makeSnapshot(region: .chinaMainland(code: "CH/A"), locale: "zh-Hans_US", regionCode: "US", countrydCombined: ["US"], tileStatus: .missing)
    let newsEv = ScenarioEvaluator.evaluate(.appleNews, snapshot: newsSnap, probesLoading: false)
    expect(newsEv.readiness == .ready, "Apple News does not falsely fail on missing ActiveTileGroup")

    // Private Relay uses iCloudCountryCode (NOT AppleLocale!)
    let cnLocaleUSCloud = makeSnapshot(
        locale: "zh_CN",
        regionCode: "CN",
        eligibility: EligibilitySnapshot(
            greymatter: nil, americium: nil, foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
            countryLocationCodes: [], countryLocationSetter: nil,
            iCloudCountryCode: "US", appStoreCountryCode: "US", billingCountryCode: "US",
            deviceLocaleInput: "CN", linwoodAvailabilityInput: nil
        )
    )
    expect(ScenarioEvaluator.evaluate(.privateRelay, snapshot: cnLocaleUSCloud, probesLoading: false).readiness == .ready, "Private Relay passes on zh_CN AppleLocale when iCloud is US")

    // Media suite removes macOS non-existent Fitness+ and includes 90-day association warning
    let mediaEv = ScenarioEvaluator.evaluate(.mediaSuite, snapshot: cnLocaleUSCloud, probesLoading: false)
    expect(!mediaEv.scenario.title.contains("健身"), "Media Suite title drops non-existent macOS Fitness+")
    expect(mediaEv.pitfalls.contains { $0.contains("90 天") }, "Media Suite surfaces 90-day device association warning")
}

test("ProxyRuleGenerator uses valid Mihomo +. fake-ip-filter and matches docs/engine.js byte-for-byte via JavaScriptCore") {
    let rootDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath
    let rulesJSPath = (rootDir as NSString).appendingPathComponent("docs/rules.generated.js")
    let engineJSPath = (rootDir as NSString).appendingPathComponent("docs/engine.js")
    let rulesJS = try! String(contentsOfFile: rulesJSPath, encoding: .utf8)
    let engineJS = try! String(contentsOfFile: engineJSPath, encoding: .utf8)

    let ctx = JSContext()!
    var jsError: String?
    ctx.exceptionHandler = { _, exc in jsError = exc?.toString() }
    ctx.evaluateScript(rulesJS)
    ctx.evaluateScript(engineJS)
    expect(jsError == nil, "JS engine loaded cleanly: \(jsError ?? "")")

    // Parity alone can't catch both engines silently expanding an empty selection.
    let features = ScenarioID.allCases.filter(\.needsProxyRules)
    let subsets = (0..<(1 << features.count)).map { mask in
        features.indices.filter { mask & (1 << $0) != 0 }.map { features[$0] }
    }
    let combos = subsets + [[.devAndSafety], ScenarioID.allCases]
    for client in ProxyClientKind.allCases {
        for combo in combos {
            let swiftOut = ProxyRuleGenerator.generate(client: client, scenarios: combo, proxyGroup: "US-Proxy", language: .zhHans)
            expect(!swiftOut.contains("*.apple-relay.*"), "no invalid *.apple-relay.* wildcard")
            expect(!swiftOut.contains("fitness.apple.com"), "no non-existent macOS fitness.apple.com")
            let scRaw = combo.map(\.rawValue)
            let fn = ctx.objectForKeyedSubscript("MacOverseasEngine")!.objectForKeyedSubscript("generateProxyRules")!
            let jsOut = fn.call(withArguments: [client.rawValue, scRaw, "US-Proxy"])!.toString()!
            expect(swiftOut == jsOut, "Swift <-> JS rule output mismatch for client=\(client.rawValue), scenarios=\(scRaw)")
            expect(swiftOut.isEmpty == !combo.contains(where: \.needsProxyRules), "only explicit features produce rules: \(scRaw)")
        }
    }

    // Verify JS analyzeSanitizedReport catches multi-value combined=US,CN and TIMEOUT probes without bleeding into wifi=CN
    let analyzeFn = ctx.objectForKeyedSubscript("MacOverseasEngine")!.objectForKeyedSubscript("analyzeSanitizedReport")!
    let mixedCNReport = """
    - countryd: present=true, locked=false, combined=US,CN, wifi=US, geoIP=US
    - Probes: IntlMaps=TIMEOUT | Siri=OK(连通) | PCC=TIMEOUT | ChatGPT=TIMEOUT | PrivateRelay=FAIL(连接失败)
    """
    let res1 = analyzeFn.call(withArguments: [mixedCNReport])!.toDictionary()!
    let issues1 = (res1["issues"] as? [[String: Any]] ?? []).compactMap { $0["title"] as? String }
    expect(issues1.contains { $0.contains("CN") }, "JS analyzer catches combined=US,CN")
    expect(issues1.contains { $0.contains("PCC") }, "JS analyzer catches PCC=TIMEOUT")
    expect(issues1.contains { $0.contains("ChatGPT") }, "JS analyzer catches ChatGPT=TIMEOUT")
    expect(issues1.contains { $0.contains("地图") }, "JS analyzer catches IntlMaps=TIMEOUT")
    expect(issues1.contains { $0.contains("私密代理") }, "JS analyzer catches PrivateRelay=FAIL")

    let cleanCombinedReport = "- countryd: present=true, locked=true, combined=US, wifi=CN, geoIP=US\n- Proxy Cleanliness: 25/100 (偏低 / 高风险)\n- Apple Model CDN (updates.cdn-apple.com): slow_proxied(美国洛杉矶边缘,1031ms,fakeIP=true)"
    let res2 = analyzeFn.call(withArguments: [cleanCombinedReport])!.toDictionary()!
    let issues2 = (res2["issues"] as? [[String: Any]] ?? []).compactMap { $0["title"] as? String }
    let ok2 = res2["ok"] as? [String] ?? []
    expect(!issues2.contains { $0.contains("CN") } && ok2.contains { $0.contains("countryd") }, "JS analyzer does not bleed wifi=CN into combined=US")
    expect(issues2.contains { $0.contains("网络纯净度") }, "JS analyzer flags low Proxy Cleanliness score")
    expect(issues2.contains { $0.contains("cdn-apple.com") }, "JS analyzer flags slow proxied Apple Model CDN")

    // Verify JS analyzeSanitizedReport catches "Apple pep/gcc: unavailable" (never matches "UN" as ok!)
    let unavailReport = "- Apple pep/gcc: unavailable\n- countryd: present=true, locked=true, combined=US, wifi=US, geoIP=US"
    let resUnavail = analyzeFn.call(withArguments: [unavailReport])!.toDictionary()!
    let issuesUnavail = (resUnavail["issues"] as? [[String: Any]] ?? []).compactMap { $0["title"] as? String }
    let okUnavail = resUnavail["ok"] as? [String] ?? []
    expect(issuesUnavail.contains { $0.contains("pep/gcc") }, "JS analyzer flags Apple pep/gcc: unavailable as issue")
    expect(!okUnavail.contains { $0.contains("UN") }, "JS analyzer never mistakes 'unavailable' prefix 'UN' for country code")

    // Verify sanitizeGroup strips YAML-breaking chars (#, ', ") identically in Swift & JS
    let dirtyGroup = "US #inject 'quote\" ,name"
    let swiftDirty = ProxyRuleGenerator.generate(client: .clashYAML, scenarios: [.appleNews], proxyGroup: dirtyGroup)
    let fnClash = ctx.objectForKeyedSubscript("MacOverseasEngine")!.objectForKeyedSubscript("generateProxyRules")!
    let jsDirty = fnClash.call(withArguments: [ProxyClientKind.clashYAML.rawValue, ["apple_news"], dirtyGroup])!.toString()!
    expect(swiftDirty == jsDirty, "Swift <-> JS sanitizeGroup matches on special YAML characters")
    expect(swiftDirty.contains("'DOMAIN-SUFFIX,news-edge.apple.com,US inject quote name'"), "Clash YAML rules are single-quoted and sanitized")

    // Verify DIRECT cdn-apple.com rule & +.cdn-apple.com fake-ip-filter are present in AI rules (NOT routed to US-Proxy!)
    let aiClash = ProxyRuleGenerator.generate(client: .clashYAML, scenarios: [.appleIntelligence], proxyGroup: "US-Proxy")
    expect(aiClash.contains("DOMAIN-SUFFIX,cdn-apple.com,DIRECT") && !aiClash.contains("DOMAIN-SUFFIX,cdn-apple.com,US-Proxy"), "cdn-apple.com stays DIRECT in Clash YAML")
    expect(aiClash.contains("'+.cdn-apple.com'"), "Mihomo fake-ip-filter includes +.cdn-apple.com")
    let aiSurge = ProxyRuleGenerator.generate(client: .surgeSGModule, scenarios: [.appleIntelligence], proxyGroup: "US-Proxy")
    expect(aiSurge.contains("DOMAIN-SUFFIX,cdn-apple.com,DIRECT"), "cdn-apple.com stays DIRECT in Surge module")
}

test("Manual proxy rules respect explicit scopes, shared domains, fixed policies and client capabilities") {
    for client in ProxyClientKind.allCases {
        func rules(_ scenes: [ScenarioID]) -> String {
            ProxyRuleGenerator.generate(client: client, scenarios: scenes, proxyGroup: "MyGroup")
        }
        let maps = rules([.intlMaps])
        expect(maps.contains("DOMAIN-SUFFIX,ls.apple.com,MyGroup"), "Maps must include geolocation")
        expect(!maps.contains("gateway.icloud.com") && !maps.contains("PROCESS-NAME,"), "Maps must not include News or AI")
        expect(rules([.appleNews, .intlMaps, .appleNews]) == rules([.appleNews]), "shared sections appear exactly once")
        let ai = rules([.appleIntelligence])
        let gpt = rules([.chatgptExtension])
        expect(!ai.contains("openai.com") && gpt.contains("openai.com"), "Apple Intelligence doesn't imply ChatGPT")
        expect(!gpt.contains("DOMAIN-SUFFIX,ls.apple.com,"), "ChatGPT alone doesn't imply Maps")
        let all = rules(ScenarioID.allCases)
        expect(all.contains("DOMAIN,gateway.icloud.com,MyGroup") && all.contains("tv.apple.com,MyGroup"), "explicit all includes News and Media")
        expect(all.contains("DOMAIN-SUFFIX,cdn-apple.com,DIRECT"), "CDN policy must not be overwritten")
        let count = all.components(separatedBy: "PROCESS-NAME,").count - 1
        expect(count == (client == .routerTransparent ? 0 : SharedRuleCatalog.aiProcesses.count), "no duplicate or unsupported processes")
    }
}

test("Apple Model CDN probe classifier & hosts helper handle KS-CLOUD/Kunlun domestic vs slow US-LAX proxy and zero-false-positive overseas") {
    // 1. Domestic KS-CLOUD with slow bare-'/' origin MISS totalMs=1099 but fast handshakeMs=103 -> fastDirect!
    let ksCloud = CompanionParsers.classifyAppleCDNProbe(
        statusCode: 403,
        headers: ["X-Cache": "MISS KS-CLOUD", "X-KSC-Request-ID": "abc", "Via": "1.1 cloudfront.net"],
        handshakeMs: 103,
        totalMs: 1099,
        fakeIP: false
    )
    expect(ksCloud.status.isFast && (ksCloud.edgeHint?.contains("金山云") == true), "KS-CLOUD domestic CDN is fastDirect even on bare '/' origin MISS")

    // 2. Domestic Ali Kunlun CDN -> fastDirect
    let kunlun = CompanionParsers.classifyAppleCDNProbe(
        statusCode: 403,
        headers: ["Via": "kunlun.w.alikunlun.com", "EagleId": "12345"],
        handshakeMs: 45,
        totalMs: 90,
        fakeIP: false
    )
    expect(kunlun.status.isFast && (kunlun.edgeHint?.contains("昆仑") == true), "Ali Kunlun CDN is fastDirect")

    // 3. Slow proxied US-LAX edge via Fake-IP -> slowProxied
    let slowUS = CompanionParsers.classifyAppleCDNProbe(
        statusCode: 403,
        headers: ["Via": "https/1.1 uslax1-edge-fx-012.ts.apple.com (acdn/29.17865)"],
        handshakeMs: 1031,
        totalMs: 1450,
        fakeIP: true
    )
    expect(slowUS.status.isSlowProxied && slowUS.fakeIPDetected, "slow US-LAX edge via Fake-IP is classified as slowProxied")

    // 4. User physically in US with fast 38ms US-LAX edge -> fastDirect (ZERO false positive!)
    let fastUS = CompanionParsers.classifyAppleCDNProbe(
        statusCode: 403,
        headers: ["Via": "https/1.1 uslax1-edge-fx-012.ts.apple.com (acdn/29.17865)"],
        handshakeMs: 38,
        totalMs: 80,
        fakeIP: false
    )
    expect(fastUS.status.isFast, "fast <350ms overseas user is never falsely flagged")

    // 5. Hosts helper recognizes both legacy # temp-apple-cdn-speedup and # macoverseas-apple-cdn-speedup and strips cleanly
    let sampleHosts = """
    127.0.0.1 localhost
    39.136.248.207 updates.cdn-apple.com # temp-apple-cdn-speedup
    39.136.248.207 updates-http.cdn-apple.com # macoverseas-apple-cdn-speedup
    ::1 localhost
    """
    let inspected = AppleCDNSpeedupHostsHelper.inspectHostsContent(sampleHosts)
    expect(inspected.active && inspected.markers.count == 2 && inspected.ips == ["39.136.248.207"], "hosts helper detects both markers and deduplicates IP")
    let stripped = AppleCDNSpeedupHostsHelper.stripMarkedLines(from: sampleHosts)
    expect(stripped.contains("127.0.0.1 localhost") && stripped.contains("::1 localhost") && !stripped.contains("cdn-apple.com"), "hosts helper strips only marked speedup lines")
}

test("Proxy cleanliness parsers mask IPs, parse IPPure/ipinfo/trace, and score residential vs dirty/CN/MITM exits accurately") {
    expect(CompanionParsers.maskIPAddress("45.78.76.111") == "45.78.*.*", "masks IPv4 safely")
    expect(CompanionParsers.maskIPAddress("2606:4700:10::1") == "2606:4700:*:*", "masks IPv6 safely")
    expect(CompanionParsers.maskIPAddress("") == nil, "empty IP -> nil")

    let ipPureJSON = Data("""
    {"ip":"45.78.76.111","asn":25820,"asOrganization":"Cluster Logic Inc","countryCode":"US","region":"California","city":"Los Angeles","fraudScore":28,"isResidential":false,"isBroadcast":true}
    """.utf8)
    let parsedPure = CompanionParsers.parseIPPureJSON(ipPureJSON)!
    expect(parsedPure.countryCode == "US" && parsedPure.fraudScore == 28 && parsedPure.isResidential == false && parsedPure.isBroadcast == true && parsedPure.asn == 25820, "parses IPPure payload")

    let ipInfoJSON = Data("""
    {"ip":"1.2.3.4","country":"JP","region":"Tokyo","city":"Tokyo","org":"AS2516 KDDI CORPORATION"}
    """.utf8)
    let parsedInfo = CompanionParsers.parseIPInfoJSON(ipInfoJSON)!
    expect(parsedInfo.countryCode == "JP" && parsedInfo.asn == 2516 && parsedInfo.org == "KDDI CORPORATION", "parses ipinfo fallback payload")

    let trace = CompanionParsers.parseCloudflareTrace("ip=45.78.76.111\ncolo=LAX\nloc=US\nwarp=plus\n")
    expect(trace.loc == "US" && trace.colo == "LAX" && trace.warp == "plus" && trace.ip == "45.78.76.111", "parses full Cloudflare trace fields")

    // 1. Clean residential US node -> excellent (95)
    let cleanResSnap = ProxyCleanlinessSnapshot(
        status: .ok(detail: "IPPure"), sourceName: "IPPure", maskedIP: "73.12.*.*",
        countryCode: "US", regionName: "California", cityName: "San Jose", asn: 7922,
        organization: "Comcast", fraudScore: 5, isResidential: true, isBroadcast: false,
        cloudflareLoc: "US", cloudflareColo: "SJC", cloudflareWarp: "off", splitExitIPDetected: false
    )
    let evExcellent = ProxyCleanlinessEvaluator.evaluate(probes: makeProbes(cleanliness: cleanResSnap))
    expect(evExcellent.grade == .excellent && evExcellent.purityScore == 95, "clean residential US node scores 95 / excellent")

    // 2. Datacenter broadcast US node (fraudScore=28) -> good (72)
    let evGood = ProxyCleanlinessEvaluator.evaluate(probes: makeProbes())
    expect(evGood.grade == .good && evGood.purityScore == 72, "clean datacenter US node scores 72 / good")

    // 3. Dirty HK node blocked by OpenAI -> poor
    let dirtyHK = ProxyCleanlinessSnapshot(
        status: .ok(detail: "IPPure"), sourceName: "IPPure", maskedIP: "103.5.*.*",
        countryCode: "HK", regionName: "Hong Kong", cityName: "Hong Kong", asn: 9999,
        organization: "Shared Host", fraudScore: 78, isResidential: false, isBroadcast: true,
        cloudflareLoc: "HK", cloudflareColo: "HKG", cloudflareWarp: "off", splitExitIPDetected: false
    )
    let evHK = ProxyCleanlinessEvaluator.evaluate(probes: makeProbes(pepGcc: "HK", chatgpt: .blocked(detail: "出口 HK"), cleanliness: dirtyHK))
    expect(evHK.grade == .poor && (evHK.purityScore ?? 100) < 20, "dirty HK node scores poor")

    // 4. "送中" (CN exit) caps score <= 35 (poor)
    let evCN = ProxyCleanlinessEvaluator.evaluate(probes: makeProbes(pepGcc: "CN", cleanliness: cleanResSnap))
    expect(evCN.grade == .poor && (evCN.purityScore ?? 100) <= 35, "CN exit caps cleanliness score to poor")

    // 5. Active Apple MITM caps score <= 35 (poor)
    let evMITM = ProxyCleanlinessEvaluator.evaluate(probes: makeProbes(appleMITMDetected: true, appleTLSIssuer: "Surge CA", cleanliness: cleanResSnap))
    expect(evMITM.grade == .poor && (evMITM.purityScore ?? 100) <= 35, "Apple MITM caps cleanliness score to poor")

    // 6. Sanitized report never exposes raw IP
    let reportText = CompanionPromptGenerator.proxyCleanlinessReport(snapshot: makeSnapshot(), appVersion: "1.1.0")
    expect(reportText.contains("45.78.*.*") && !reportText.contains("45.78.76.111") && reportText.contains("72 分"), "sanitized cleanliness report masks IP and includes score")

    // 7. Bare CN direct mode does NOT pass isDaemonTrafficRouted and redacts domestic city/ISP/ASN in copied reports
    let cnDirectClean = ProxyCleanlinessSnapshot(
        status: .ok(detail: "IPPure"), sourceName: "IPPure", maskedIP: "114.242.*.*",
        countryCode: "CN", regionName: "Beijing", cityName: "Beijing", asn: 4808,
        organization: "China Unicom", fraudScore: 10, isResidential: true, isBroadcast: false,
        cloudflareLoc: "CN", cloudflareColo: "HKG", cloudflareWarp: "off", splitExitIPDetected: false
    )
    let cnDirectProbes = makeProbes(pepGcc: "CN", proxyMode: .directOrRouter, cleanliness: cnDirectClean)
    expect(!cnDirectProbes.isDaemonTrafficRouted, "bare China direct mode must NOT be treated as daemon-routed")
    let offlineDirectProbes = makeProbes(pepGcc: nil, proxyMode: .directOrRouter, cleanliness: .empty)
    expect(!offlineDirectProbes.isDaemonTrafficRouted, "offline direct mode must NOT be treated as daemon-routed")
    let splitDirectProbes = makeProbes(pepGcc: "CN", proxyMode: .directOrRouter)
    expect(!splitDirectProbes.isDaemonTrafficRouted, "split routing (Apple pep/gcc=CN even if CF=US) must NOT pass daemon-routed")
    let routerUSProbes = makeProbes(pepGcc: "US", proxyMode: .directOrRouter)
    expect(routerUSProbes.isDaemonTrafficRouted, "transparent router exiting US IS daemon-routed")

    let cnSnap = makeSnapshot(probes: cnDirectProbes)
    let cnCleanReport = CompanionPromptGenerator.proxyCleanlinessReport(snapshot: cnSnap, appVersion: "1.1.0")
    expect(!cnCleanReport.contains("Beijing") && !cnCleanReport.contains("China Unicom") && !cnCleanReport.contains("AS4808") && !cnCleanReport.contains("114.242"), "CN direct cleanliness report redacts domestic city/ISP/ASN/IP")
    let cnDiagReport = CompanionPromptGenerator.diagnosticReport(snapshot: cnSnap, appVersion: "1.1.0")
    expect(!cnDiagReport.contains("AS4808"), "CN direct diagnostic report omits domestic ASN")
}

test("Pre-release P0/P1 regressions: OS version/Beta parsers, AMFI=0/0x80, duplicate headers, slow direct CDN, GREYMATTER==2 gate") {
    // 1. OS version & Beta detection
    let v14 = CompanionParsers.parseOSVersion(from: "Version 14.7.2 (Build 23H311)")
    expect(v14.major == 14 && v14.minor == 7 && v14.build == "23H311", "parses macOS 14.7.2")
    expect(!CompanionParsers.isBetaOS(buildVersion: "23H311", versionString: "Version 14.7.2 (Build 23H311)", seedEnrolled: false), "stable macOS 14 is not Beta")
    expect(CompanionParsers.isBetaOS(buildVersion: "27A5260k", versionString: "Version 27.0 (Build 27A5260k)", seedEnrolled: false), "Apple seed build pattern 27A5260k detected as Beta")
    expect(!CompanionParsers.isBetaOS(buildVersion: "26B131", versionString: "Version 26.2 (Build 26B131)", seedEnrolled: false), "stable build 26B131 is not Beta")

    // 2. AMFI bypass parser ignores =0 and catches =1 / 0x1 / bare / amfi=0x80
    expect(!CompanionParsers.hasAMFIBypassBootArg("boot-args\tamfi_get_out_of_my_way=0"), "=0 is not an active AMFI bypass")
    expect(CompanionParsers.hasAMFIBypassBootArg("boot-args\tamfi_get_out_of_my_way=1"), "=1 is caught")
    expect(CompanionParsers.hasAMFIBypassBootArg("boot-args\tamfi_get_out_of_my_way=0x1"), "=0x1 is caught")
    expect(CompanionParsers.hasAMFIBypassBootArg("boot-args\tkeepsys=1 amfi=0x80"), "amfi=0x80 is caught")
    expect(CompanionParsers.hasAMFIBypassBootArg("boot-args\tamfi_get_out_of_my_way"), "bare flag is caught")

    // 3. Duplicate case-insensitive headers never crash, and slow direct CDN without overseas/Fake-IP does NOT false-positive
    let dupMaps = CompanionParsers.classifyMapsTileResponse(statusCode: 403, headers: ["Server": "Varnish", "server": "Varnish", "X-CDN": "fsly", "x-cdn": "fsly"])
    expect(dupMaps == .ok(detail: "连通"), "duplicate case-insensitive headers in Maps probe do not crash")
    let dupCDN = CompanionParsers.classifyAppleCDNProbe(statusCode: 403, headers: ["Via": "1.1 cache", "via": "1.1 cache"], handshakeMs: 520, totalMs: 700, fakeIP: false)
    expect(!dupCDN.status.isSlowProxied, "slow direct line without overseas edge or Fake-IP is NOT falsely flagged as slowProxied")

    // 4. GREYMATTER == 2 prevents false full-green even when hardware/locale/countryd/network look fine
    let gmBlockedElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER", answer: 2, status: [:], eligibleSiriLanguage: nil, linwoodAvailability: nil),
        americium: nil, foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
        countryLocationCodes: ["US"], countryLocationSetter: "countryd(100)",
        iCloudCountryCode: "US", appStoreCountryCode: "US", billingCountryCode: "US",
        deviceLocaleInput: "US", linwoodAvailabilityInput: nil
    )
    let gmBlockedSnap = makeSnapshot(region: .nativeOverseas(code: "LL/A"), eligibility: gmBlockedElig)
    let gmBlockedEval = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: gmBlockedSnap, probesLoading: false)
    expect(gmBlockedEval.readiness != .ready && gmBlockedEval.steps[0].completed == false, "GREYMATTER=2 must not report false ready")

    // 5. macOS 15.1 requires English for Apple Intelligence (Chinese supported from 15.4+)
    let os151Snap = SystemEnvironmentSnapshot(
        hardwareModel: "Mac15,9", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
        osVersionString: "Version 15.1 (Build 24B83)",
        regionClass: .nativeOverseas(code: "LL/A"),
        sip: SIPStatusInfo(rawSummary: "Enabled", isEnabled: true, isCustom: false, kextSigningDisabled: false),
        hasRegionSpoofKext: false, amfiBypassDetected: false, macGPS: nil,
        detectedProxyClient: .clashYAML, detectedProxyAppName: "Clash Verge", detectedProxyAppPath: nil,
        primaryLanguage: "zh-Hans-CN", localeIdentifier: "zh-Hans_US", systemRegionCode: "US",
        countrydPresent: true, countrydLocked: true, countrydCombined: ["US"], countrydWiFi: ["US"], countrydGeoIP: ["US"],
        geoServicesCountryCode: "US", tileGroupStatus: .international,
        eligibility: .empty, probes: makeProbes()
    )
    let os151Eval = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: os151Snap, probesLoading: false)
    expect(os151Eval.steps[1].completed == false && (os151Eval.steps[1].blockerReason?.contains("15.4") == true), "macOS 15.1 flags Chinese as needing English or 15.4+")
}

test("Sanitized diagnostic report & AI prompt include eligibilityd, account regions, and safety boundaries") {
    let snap = makeSnapshot(region: .chinaMainland(code: "CH/A"), amfiBypass: true)
    let report = CompanionPromptGenerator.diagnosticReport(snapshot: snap, appVersion: "1.1.0")
    expect(report.contains("MacOverseas 1.1.0") && report.contains("AppStore=US") && report.contains("iCloud=US") && report.contains("AMFI_Bypass=true"), "report includes eligibilityd & AMFI state")

    let prompt = CompanionPromptGenerator.aiTroubleshootingPrompt(snapshot: snap, focusScenario: .appleIntelligence, appVersion: "1.1.0")
    expect(prompt.contains("+.apple-relay.cloudflare.com") && prompt.contains("HAS_LINWOOD") && prompt.contains("32001"), "AI prompt includes v1.1.0 checks")

    let proxyPrompt = CompanionPromptGenerator.aiProxyAutoConfigPrompt(snapshot: snap, focusScenario: .appleIntelligence, appVersion: "1.1.0")
    expect(proxyPrompt.contains("不懂怎么手动改") && proxyPrompt.contains("先备份原配置文件") && proxyPrompt.contains("guzzoni.apple.com"), "beginner AI proxy auto-config prompt includes safety backup & required domains")

    let doItAll = CompanionPromptGenerator.aiDoItAllPrompt(snapshot: snap, focusScenario: .appleIntelligence, manualDoneIDs: [], appVersion: "1.1.0")
    expect(doItAll.contains("已完成（请直接跳过") && doItAll.contains("剩下还没完成的步骤") && doItAll.contains("macgps://select?preset=apple-park&intent=prefill"), "do-it-all AI workflow prompt includes completed skips, remaining steps, and safe MacGPS prefill")
}

test("Japanese localization resolution, Apple Intelligence ja-JP detection, and Japanese reports/prompts") {
    // 1. Language resolution from system preference & manual override
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["ja-JP", "en-US"]) == .ja, "system ja-JP resolves to .ja")
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["ja", "zh-Hans-CN"]) == .ja, "system ja resolves to .ja")
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["zh-Hans-CN", "ja-JP"]) == .zhHans, "system zh-Hans-CN resolves to .zhHans")
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["en-US"]) == .en, "system en-US resolves to .en")
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["fr-FR"]) == .en, "unlisted system language falls back to .en")
    expect(AppLanguageManager.resolve(preference: .ja, preferredLanguages: ["zh-Hans-CN"]) == .ja, "manual .ja overrides zh system")
    expect(AppLanguageManager.resolve(preference: .zhHans, preferredLanguages: ["ja-JP"]) == .zhHans, "manual .zhHans overrides ja system")
    expect(AppLanguageManager.resolve(preference: .en, preferredLanguages: ["zh-Hans-CN"]) == .en, "manual .en overrides zh system")

    // 2. Apple Intelligence with Japanese system/Siri language (macOS 15.4+ eligible vs macOS 15.1 blocked)
    let jaElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER",
            answer: 4,
            status: [
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3,
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 3,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
            ],
            eligibleSiriLanguage: "ja-JP",
            linwoodAvailability: nil
        ),
        americium: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_AMERICIUM",
            answer: 2,
            status: ["OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 2],
            eligibleSiriLanguage: nil,
            linwoodAvailability: 1
        ),
        foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
        countryLocationCodes: ["JP"], countryLocationSetter: "countryd(100)",
        iCloudCountryCode: "JP", appStoreCountryCode: "JP", billingCountryCode: "JP",
        deviceLocaleInput: "JP", linwoodAvailabilityInput: 1
    )
    let ja154Snap = makeSnapshot(
        region: .nativeOverseas(code: "J/A"),
        primaryLanguage: "ja-JP",
        locale: "ja_US",
        regionCode: "US",
        countrydCombined: ["JP"],
        eligibility: jaElig
    )
    // In Chinese UI: accurately reports Japanese (never mislabels ja-JP as Chinese!)
    let jaEvZH = AppLanguageManager.withLanguage(.zhHans) {
        ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: ja154Snap, probesLoading: false)
    }
    expect(jaEvZH.readiness == .ready, "ja-JP on macOS 15.4+ with GREYMATTER=4 is ready")
    expect(jaEvZH.steps[1].doneSummary.contains("日语") && !jaEvZH.steps[1].doneSummary.contains("中文"), "Chinese UI labels ja-JP as 日语, not 中文")
    expect(jaEvZH.steps[1].statusChecks.contains { $0.value.contains("日语") && !$0.value.contains("中文") }, "Step 2 check accurately identifies 日语")

    // In Japanese UI: natural Japanese diagnosis & prompts while preserving structured telemetry & IP masking
    AppLanguageManager.withLanguage(.ja) {
        let jaEv = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: ja154Snap, probesLoading: false)
        expect(jaEv.readiness == .ready && jaEv.steps[1].doneSummary.contains("日本語"), "Japanese UI reports 日本語対応済み")

        let ja151Snap = SystemEnvironmentSnapshot(
            hardwareModel: "Mac15,9", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
            osVersionString: "Version 15.1 (Build 24B83)",
            regionClass: .nativeOverseas(code: "J/A"),
            sip: SIPStatusInfo(rawSummary: "Enabled", isEnabled: true, isCustom: false, kextSigningDisabled: false),
            hasRegionSpoofKext: false, amfiBypassDetected: false, macGPS: nil,
            detectedProxyClient: .clashYAML, detectedProxyAppName: "Clash Verge", detectedProxyAppPath: nil,
            primaryLanguage: "ja-JP", localeIdentifier: "ja_JP", systemRegionCode: "JP",
            countrydPresent: true, countrydLocked: true, countrydCombined: ["JP"], countrydWiFi: ["JP"], countrydGeoIP: ["JP"],
            geoServicesCountryCode: "JP", tileGroupStatus: .international,
            eligibility: .empty, probes: makeProbes()
        )
        let ja151Ev = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: ja151Snap, probesLoading: false)
        expect(ja151Ev.steps[1].completed == false && (ja151Ev.steps[1].blockerReason?.contains("日本語") == true) && (ja151Ev.steps[1].blockerReason?.contains("15.4") == true), "macOS 15.1 flags ja-JP as requiring English or 15.4+")

        let cleanJA = ProxyCleanlinessEvaluator.evaluate(probes: makeProbes())
        expect(cleanJA.topbarLabel == "清浄度 72 · 良好" && cleanJA.headline == "良好 · 72 点", "Japanese cleanliness labels format accurately")

        let reportJA = CompanionPromptGenerator.diagnosticReport(snapshot: ja154Snap, appVersion: "1.1.0")
        expect(reportJA.contains("MacOverseas") && reportJA.contains("匿名化診断レポート") && reportJA.contains("AppStore=JP"), "Japanese diagnostic report keeps structured keys")

        let cleanReportJA = CompanionPromptGenerator.proxyCleanlinessReport(snapshot: ja154Snap, appVersion: "1.1.0")
        expect(cleanReportJA.contains("45.78.*.*") && !cleanReportJA.contains("45.78.76.111") && cleanReportJA.contains("良好 · 72 点"), "Japanese cleanliness report masks IP safely")

        let doItAllJA = CompanionPromptGenerator.aiDoItAllPrompt(snapshot: makeSnapshot(region: .chinaMainland(code: "CH/A")), focusScenario: .appleIntelligence, manualDoneIDs: [], appVersion: "1.1.0")
        expect(doItAllJA.contains("完了済み") && doItAllJA.contains("残りの未完了ステップ") && doItAllJA.contains("/var/db/mac-location-preferences-probe/"), "Japanese AI prompt includes safety guardrails")
    }
}

test("Eligibility uchg lock detection, command allowlisting, and bilingual step-1 blocker work cleanly (zero sudo)") {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("macoverseas-uchg-test-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
    let lockedFile = tmpDir.appendingPathComponent("eligibility.plist")
    let normalFile = tmpDir.appendingPathComponent("normal.plist")
    let symlinkFile = tmpDir.appendingPathComponent("symlink.plist")
    try! Data("test".utf8).write(to: lockedFile)
    try! Data("test".utf8).write(to: normalFile)
    try! FileManager.default.createSymbolicLink(at: symlinkFile, withDestinationURL: lockedFile)

    let lockProc = Process()
    lockProc.executableURL = URL(fileURLWithPath: "/usr/bin/chflags")
    lockProc.arguments = ["uchg", lockedFile.path]
    try! lockProc.run()
    lockProc.waitUntilExit()
    defer {
        let unlockProc = Process()
        unlockProc.executableURL = URL(fileURLWithPath: "/usr/bin/chflags")
        unlockProc.arguments = ["nouchg", lockedFile.path]
        try? unlockProc.run()
        unlockProc.waitUntilExit()
        try? FileManager.default.removeItem(at: tmpDir)
    }

    let found = LocalSystemInspector.inspectEligibilityLockedFiles(paths: [lockedFile.path, normalFile.path, symlinkFile.path])
    expect(found.count == 1 && found[0].path == lockedFile.path && found[0].flags == "uchg" && !found[0].isSystemImmutable, "lstat detects uchg regular file while ignoring normal files and symlinks")

    let cmd = EligibilityUnlockCommandBuilder.shellCommand(for: [
        "/private/var/db/eligibilityd/eligibility.plist",
        "/tmp/untrusted-injected; rm -rf /",
        "/private/var/db/os_eligibility/eligibility.plist",
    ])
    expect(
        cmd == "sudo chflags nouchg '/private/var/db/eligibilityd/eligibility.plist' '/private/var/db/os_eligibility/eligibility.plist'",
        "unlock command strictly allowlists official eligibility paths only"
    )

    let snap = makeSnapshot(
        region: .spoofedByKext(code: "LL/A"),
        hasSpoofKext: true,
        eligibilityLockedFiles: [
            EligibilityLockedFile(path: "/private/var/db/eligibilityd/eligibility.plist", flags: "uchg"),
            EligibilityLockedFile(path: "/private/var/db/os_eligibility/eligibility.plist", flags: "uchg"),
        ]
    )
    let evalZH = AppLanguageManager.withLanguage(.zhHans) {
        ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: snap, probesLoading: false)
    }
    expect(evalZH.steps[0].completed == false && (evalZH.steps[0].blockerReason?.contains("uchg") == true), "zh-Hans uchg blocker guides unlock")
    let evalJA = AppLanguageManager.withLanguage(.ja) {
        ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: snap, probesLoading: false)
    }
    expect(evalJA.steps[0].completed == false && (evalJA.steps[0].blockerReason?.contains("ロック解除") == true), "Japanese uchg blocker guides unlock")
    let report = CompanionPromptGenerator.diagnosticReport(snapshot: snap, appVersion: "1.2.0")
    expect(report.contains("EligibilityLocks: /private/var/db/eligibilityd/eligibility.plist (uchg)"), "diagnostic report surfaces EligibilityLocks")
}

test("EXTERNAL_BOOT_DRIVE eligibility block is humanized and flagged in both zh-Hans and ja") {
    let extElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER",
            answer: 2,
            status: [
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3,
                "OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
            ],
            eligibleSiriLanguage: "yue-Hant-US",
            linwoodAvailability: nil
        ),
        americium: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_AMERICIUM",
            answer: 2,
            status: [
                "OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE": 2,
                "OS_ELIGIBILITY_INPUT_HAS_LINWOOD": 2,
            ],
            eligibleSiriLanguage: nil,
            linwoodAvailability: 0
        ),
        foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
        countryLocationCodes: ["HK"], countryLocationSetter: "countryd(9246)",
        iCloudCountryCode: "HK", appStoreCountryCode: "HK", billingCountryCode: "HK",
        deviceLocaleInput: "US", linwoodAvailabilityInput: 0
    )
    expect(extElig.isExternalBootDriveBlocked, "isExternalBootDriveBlocked detects EXTERNAL_BOOT_DRIVE == 2")
    let snap = makeSnapshot(region: .spoofedByKext(code: "LL/A"), hasSpoofKext: true, eligibility: extElig)

    AppLanguageManager.withLanguage(.zhHans) {
        let summary = CompanionParsers.classifyEligibilitySummary(extElig)
        expect(summary.contains("外置硬盘启动"), "zh-Hans summary explains EXTERNAL_BOOT_DRIVE: \(summary)")
        let eval = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: snap, probesLoading: false)
        expect(eval.steps[0].completed == false && (eval.steps[0].blockerReason?.contains("外置硬盘启动") == true), "zh-Hans step 1 explains external boot drive")
        expect(eval.checks.contains(where: { $0.title == "启动磁盘位置" && $0.status == .fail }), "zh-Hans checks include boot drive failure")
    }
    AppLanguageManager.withLanguage(.ja) {
        let summary = CompanionParsers.classifyEligibilitySummary(extElig)
        expect(summary.contains("外付け起動ディスク"), "ja summary explains EXTERNAL_BOOT_DRIVE: \(summary)")
        let eval = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: snap, probesLoading: false)
        expect(eval.steps[0].completed == false && (eval.steps[0].blockerReason?.contains("外付けディスク") == true), "ja step 1 explains external boot drive")
        expect(eval.checks.contains(where: { $0.title == "起動ディスク" && $0.status == .fail }), "ja checks include boot drive failure")
    }
}

test("Japan/ja P0+P1+P2 regressions: Bundle preference, local-exit redaction, non-CN countryd, hot-switch i18n, CDN & rules") {
    // 1. P1-1: Match macOS Bundle `.lproj` order (zh-Hans / ja / en)
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["en-US", "ja-JP"]) == .en, "en-US + ja-JP resolves to .en matching macOS Bundle with en.lproj")
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["en-US", "zh-Hans-CN"]) == .en, "en-US + zh-Hans-CN resolves to .en matching macOS Bundle with en.lproj")
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["zh-Hant-TW", "ja-JP"]) == .zhHans, "zh-Hant-TW + ja-JP resolves to .zhHans")
    expect(AppLanguageManager.resolve(preference: .system, preferredLanguages: ["ja-JP", "zh-Hans-CN"]) == .ja, "ja-JP + zh-Hans-CN resolves to .ja")

    // 2. P1-2: Direct Japanese home broadband redacts city/ISP/ASN/IP in both cleanliness & diagnostic reports
    let jpDirectClean = ProxyCleanlinessSnapshot(
        status: .ok(detail: "IPPure"), sourceName: "IPPure", maskedIP: "126.15.*.*",
        countryCode: "JP", regionName: "Tokyo", cityName: "Shibuya", asn: 2516,
        organization: "KDDI CORPORATION", fraudScore: 4, isResidential: true, isBroadcast: false,
        cloudflareLoc: "JP", cloudflareColo: "NRT", cloudflareWarp: "off", splitExitIPDetected: false
    )
    let jpDirectProbes = makeProbes(pepGcc: "JP", proxyMode: .directOrRouter, cleanliness: jpDirectClean)
    let jpDirectSnap = SystemEnvironmentSnapshot(
        hardwareModel: "Mac16,10", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
        osVersionString: "Version 15.5 (Build 24F74)",
        regionClass: .nativeOverseas(code: "J/A"),
        sip: SIPStatusInfo(rawSummary: "Enabled", isEnabled: true, isCustom: false, kextSigningDisabled: false),
        hasRegionSpoofKext: false, amfiBypassDetected: false, macGPS: nil,
        detectedProxyClient: nil, detectedProxyAppName: nil, detectedProxyAppPath: nil,
        primaryLanguage: "ja-JP", localeIdentifier: "ja_JP", systemRegionCode: "JP",
        countrydPresent: true, countrydLocked: false, countrydCombined: [], countrydWiFi: ["JP"], countrydGeoIP: ["JP"],
        geoServicesCountryCode: "JP", tileGroupStatus: .international,
        eligibility: .empty, probes: jpDirectProbes
    )
    AppLanguageManager.withLanguage(.ja) {
        let cleanReport = CompanionPromptGenerator.proxyCleanlinessReport(snapshot: jpDirectSnap, appVersion: "1.2.1")
        expect(!cleanReport.contains("Shibuya") && !cleanReport.contains("KDDI") && !cleanReport.contains("AS2516") && !cleanReport.contains("126.15"), "JP direct cleanliness report redacts real home city/ISP/ASN/IP")
        let diagReport = CompanionPromptGenerator.diagnosticReport(snapshot: jpDirectSnap, appVersion: "1.2.1")
        expect(!diagReport.contains("AS2516") && !diagReport.contains("Shibuya"), "JP direct diagnostic report omits home ASN")
    }
    // Transparent router exiting US datacenter from CN Wi-Fi must NOT over-redact proxy ASN
    let cnRouterUSClean = ProxyCleanlinessSnapshot(
        status: .ok(detail: "IPPure"), sourceName: "IPPure", maskedIP: "45.78.*.*",
        countryCode: "US", regionName: "California", cityName: "Los Angeles", asn: 25820,
        organization: "Cluster Logic Inc", fraudScore: 28, isResidential: false, isBroadcast: true,
        cloudflareLoc: "US", cloudflareColo: "LAX", cloudflareWarp: "off", splitExitIPDetected: false
    )
    let cnRouterSnap = SystemEnvironmentSnapshot(
        hardwareModel: "Mac16,10", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
        osVersionString: "Version 15.5 (Build 24F74)",
        regionClass: .nativeOverseas(code: "LL/A"),
        sip: SIPStatusInfo(rawSummary: "Enabled", isEnabled: true, isCustom: false, kextSigningDisabled: false),
        hasRegionSpoofKext: false, amfiBypassDetected: false, macGPS: nil,
        detectedProxyClient: nil, detectedProxyAppName: nil, detectedProxyAppPath: nil,
        primaryLanguage: "zh-Hans-CN", localeIdentifier: "zh-Hans_US", systemRegionCode: "US",
        countrydPresent: true, countrydLocked: false, countrydCombined: ["US"], countrydWiFi: ["CN"], countrydGeoIP: ["US"],
        geoServicesCountryCode: "US", tileGroupStatus: .international,
        eligibility: .empty, probes: makeProbes(pepGcc: "US", proxyMode: .directOrRouter, cleanliness: cnRouterUSClean)
    )
    expect(CompanionPromptGenerator.diagnosticReport(snapshot: cnRouterSnap, appVersion: "1.2.1").contains("AS25820"), "CN soft-router exiting US datacenter keeps proxy ASN for debugging")

    // 3. P1-3: Non-CN local Japan Mac with empty countrydCombined does NOT trigger ai.step3 sudo GPS spoofing
    let jpAIEval = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: jpDirectSnap, probesLoading: false)
    expect(jpAIEval.steps[2].completed == true, "non-CN local Japan Mac passes ai.step3 when countrydCombined is empty")

    // 4. P2-1: Cached Chinese probe & CDN labels re-localize dynamically on hot-switch to Japanese
    AppLanguageManager.withLanguage(.ja) {
        expect(ProbeOutcome.ok(detail: "连通").shortText == "接続OK", "cached zh ProbeOutcome .ok re-localizes to Japanese")
        expect(ProbeOutcome.blocked(detail: "出口 HK（OpenAI 不支持）").shortText == "出口 HK（OpenAI 非対応）", "cached zh ChatGPT blocked text re-localizes to Japanese")
        expect(AppleCDNRouteStatus.fastDirect(edgeLabel: "日本东京边缘", handshakeMs: 42).shortText == "日本・東京エッジ · 42ms", "cached zh CDN edge re-localizes to Japanese")
        expect(LocalSystemInspector.localizedWebGuideURL == LocalSystemInspector.webGuideURLJa, "Japanese mode routes Web guide to README.ja.md")
    }
    expect(LocalSystemInspector.localizedWebGuideURL == LocalSystemInspector.webGuideURL, "Chinese mode routes Web guide to docs site")

    // 5. P2-3: Japanese & English proxy rules emit localized comments while zh-Hans keeps byte-for-byte JS parity
    let jaRules = ProxyRuleGenerator.generate(client: .clashYAML, scenarios: [.appleIntelligence], proxyGroup: "JP-Proxy", language: .ja)
    expect(jaRules.contains("# MacOverseas · Clash Verge Rev") && jaRules.contains("システム AI デーモン") && !jaRules.contains("Mac解锁助手"), "Japanese Clash YAML rules use Japanese comments")
    let enRules = ProxyRuleGenerator.generate(client: .clashYAML, scenarios: [.appleIntelligence, .chatgptExtension], proxyGroup: "US-Proxy", language: .en)
    expect(enRules.contains("# MacOverseas · Clash Verge Rev") && enRules.contains("System AI daemons") && !enRules.contains("Mac解锁助手"), "English Clash YAML rules use English comments")

    // 5b. English mode dynamic re-localization, cleanliness labels, reports, prompts, and zero CJK leakage
    AppLanguageManager.withLanguage(.en) {
        expect(ProbeOutcome.ok(detail: "连通").shortText == "Reachable", "cached zh ProbeOutcome .ok re-localizes to English")
        expect(ProbeOutcome.blocked(detail: "出口 HK（OpenAI 不支持）").shortText == "Exit HK (Unsupported by OpenAI)", "cached zh ChatGPT blocked text re-localizes to English")
        expect(AppleCDNRouteStatus.fastDirect(edgeLabel: "日本东京边缘", handshakeMs: 42).shortText == "Japan Tokyo Edge · 42ms", "cached zh CDN edge re-localizes to English")
        let cleanEN = ProxyCleanlinessEvaluator.evaluate(probes: makeProbes())
        expect(cleanEN.topbarLabel == "Purity 72 · Good", "English cleanliness topbarLabel formats cleanly: \(cleanEN.topbarLabel)")
        let enSnap = makeSnapshot(region: .chinaMainland(code: "CH/A"), countrydCombined: ["CN"])
        let enReport = CompanionPromptGenerator.diagnosticReport(snapshot: enSnap, appVersion: "1.2.3")
        let enPrompt = CompanionPromptGenerator.aiDoItAllPrompt(snapshot: enSnap, focusScenario: .appleIntelligence, manualDoneIDs: [], appVersion: "1.2.3")
        let hasCJK: (String) -> Bool = { text in
            text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) || (0x3040...0x30FF).contains($0.value) }
        }
        expect(!hasCJK(enReport), "English diagnostic report must contain zero CJK characters")
        expect(!hasCJK(enPrompt), "English AI prompt must contain zero CJK characters")
        expect(!hasCJK(enRules), "English proxy rules must contain zero CJK characters")
    }

    // 6. P2-4: Slow direct Japan hotel/cellular Wi-Fi does NOT false-positive as slowProxied
    let jpHotelCDN = CompanionParsers.classifyAppleCDNProbe(
        statusCode: 403,
        headers: ["Via": "https/1.1 jpnrt1-edge-fx-001.ts.apple.com (acdn/29.17865)"],
        handshakeMs: 480,
        totalMs: 650,
        fakeIP: false,
        allowSlowProxyHeuristic: false
    )
    expect(jpHotelCDN.status.isFast && !jpHotelCDN.status.isSlowProxied, "slow direct Japan hotel Wi-Fi is never flagged as slowProxied")

    // 7. P2-5: Apple News+ JP account info note (non-blocking) & macOS 15.1 en-JP device language gate
    let jpNewsElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(
            domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER",
            answer: 2,
            status: ["OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 2, "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3],
            eligibleSiriLanguage: nil,
            linwoodAvailability: nil
        ),
        americium: nil, foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
        countryLocationCodes: ["JP"], countryLocationSetter: "countryd(1)",
        iCloudCountryCode: "JP", appStoreCountryCode: "JP", billingCountryCode: "JP",
        deviceLocaleInput: "JP", linwoodAvailabilityInput: nil
    )
    let jpNewsSnap = makeSnapshot(
        region: .nativeOverseas(code: "J/A"),
        primaryLanguage: "en-JP",
        locale: "en_US",
        regionCode: "US",
        countrydCombined: ["JP"],
        eligibility: jpNewsElig
    )
    let newsEval = ScenarioEvaluator.evaluate(.appleNews, snapshot: jpNewsSnap, probesLoading: false)
    expect(newsEval.readiness == .ready && newsEval.checks.contains(where: { $0.status == .info && $0.value.contains("News+") }), "JP App Store shows non-blocking News+ subscription hint while keeping free News ready")
    let enJPBlockedEval = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: jpNewsSnap, probesLoading: false)
    expect(enJPBlockedEval.steps[1].completed == false, "en-JP explicitly rejected by GREYMATTER DEVICE_LANGUAGE==2 must fail step 2")
}

test("macOS 27.3 Qwen vs ChatGPT track detection (BEMBIDION / FOUNDATION_MODELS / gmsOptedInRegion)") {
    // 1. Live macOS 27.3 RoW (ChatGPT) schema: GREYMATTER drops region/billing/location keys, BEMBIDION=2, FOUNDATION_MODELS=4, gms=RoW
    let plistRoW: [String: Any] = [
        "OS_ELIGIBILITY_DOMAIN_GREYMATTER": [
            "os_eligibility_answer_t": 4,
            "status": [
                "OS_ELIGIBILITY_INPUT_DEVICE_CLASS": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_AND_SIRI_LANGUAGE_MATCH": 3,
                "OS_ELIGIBILITY_INPUT_EXTERNAL_BOOT_DRIVE": 3,
                "OS_ELIGIBILITY_INPUT_GENERATIVE_MODEL_SYSTEM": 3,
                "OS_ELIGIBILITY_INPUT_SHARED_IPAD": 3,
            ],
        ],
        "OS_ELIGIBILITY_DOMAIN_BEMBIDION": [
            "os_eligibility_answer_t": 2,
            "status": [
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 2,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2,
            ],
        ],
        "OS_ELIGIBILITY_DOMAIN_FOUNDATION_MODELS": [
            "os_eligibility_answer_t": 4,
            "status": [
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 3,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3,
            ],
        ],
    ]
    let dataRoW = try! PropertyListSerialization.data(fromPropertyList: plistRoW, format: .binary, options: 0)
    let elRoW = CompanionParsers.parseEligibility(eligibilityData: dataRoW, inputsData: nil, gmsOptedInRegion: "RoW")
    expect(!elRoW.isChinaAITrackActive && !elRoW.isDeviceRegionBlockedByEligibility, "27.3 RoW state must NOT flag China track or device region block")
    expect(elRoW.gmsOptedInRegion == "RoW", "gmsOptedInRegion preserved as RoW")

    let rowSnap = SystemEnvironmentSnapshot(
        hardwareModel: "Mac14,3", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
        osVersionString: "Version 27.3 (Build 26C62)",
        regionClass: .spoofedByKext(code: "LL/A"),
        sip: SIPStatusInfo(rawSummary: "Custom", isEnabled: false, isCustom: true, kextSigningDisabled: true),
        hasRegionSpoofKext: true, amfiBypassDetected: false, macGPS: nil,
        detectedProxyClient: .clashYAML, detectedProxyAppName: "Clash Verge", detectedProxyAppPath: nil,
        primaryLanguage: "zh-Hans-US", localeIdentifier: "zh-Hans_US", systemRegionCode: "US",
        countrydPresent: true, countrydLocked: true, countrydCombined: ["US"], countrydWiFi: ["US"], countrydGeoIP: ["US"],
        geoServicesCountryCode: "US", tileGroupStatus: .international,
        eligibility: elRoW, probes: makeProbes()
    )
    let rowGptEval = ScenarioEvaluator.evaluate(.chatgptExtension, snapshot: rowSnap, probesLoading: false)
    expect(rowGptEval.steps.count == 2 && rowGptEval.steps.first?.id == "gpt.step1", "RoW 27.3 keeps clean 2-step ChatGPT flow with zero extra bloat")
    expect(CompanionPromptGenerator.diagnosticReport(snapshot: rowSnap, appVersion: "1.2.3").contains("AITrack=RoW"), "diagnostic report records RoW track")

    // 2. macOS 27.3 CH/A Mac stuck on Qwen track: GREYMATTER=4 (China enabled), BEMBIDION=4 (DEVICE_REGION_CODE=3), FOUNDATION_MODELS=2, gms=CN
    let plistCN: [String: Any] = [
        "OS_ELIGIBILITY_DOMAIN_GREYMATTER": [
            "os_eligibility_answer_t": 4,
            "status": [
                "OS_ELIGIBILITY_INPUT_DEVICE_CLASS": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_SIRI_LANGUAGE": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_AND_SIRI_LANGUAGE_MATCH": 3,
            ],
        ],
        "OS_ELIGIBILITY_DOMAIN_BEMBIDION": [
            "os_eligibility_answer_t": 4,
            "status": [
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 2,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 3,
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3,
            ],
        ],
        "OS_ELIGIBILITY_DOMAIN_FOUNDATION_MODELS": [
            "os_eligibility_answer_t": 2,
            "status": [
                "OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 3,
                "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 2,
                "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2,
            ],
        ],
    ]
    let dataCN = try! PropertyListSerialization.data(fromPropertyList: plistCN, format: .binary, options: 0)
    let elCN = CompanionParsers.parseEligibility(eligibilityData: dataCN, inputsData: nil, gmsOptedInRegion: "CN")
    expect(elCN.isChinaPolicyActiveByEligibility && elCN.isChinaAITrackActive, "BEMBIDION=4 must detect China Qwen track even when GREYMATTER=4")
    expect(elCN.isDeviceRegionBlockedByEligibility, "BEMBIDION DEVICE_REGION_CODE==3 must catch CH/A even after GREYMATTER dropped that input on 27.3")

    // 3. CH/A 27.3 Mac with green US proxy must NOT false-pass ChatGPT extension; must prepend gpt.step0
    let cnMacSnap = SystemEnvironmentSnapshot(
        hardwareModel: "Mac14,3", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
        osVersionString: "Version 27.3 (Build 26C62)",
        regionClass: .chinaMainland(code: "CH/A"),
        sip: SIPStatusInfo(rawSummary: "Enabled", isEnabled: true, isCustom: false, kextSigningDisabled: false),
        hasRegionSpoofKext: false, amfiBypassDetected: false, macGPS: nil,
        detectedProxyClient: .clashYAML, detectedProxyAppName: "Clash Verge", detectedProxyAppPath: nil,
        primaryLanguage: "en-US", localeIdentifier: "en_US", systemRegionCode: "US",
        countrydPresent: true, countrydLocked: true, countrydCombined: ["US"], countrydWiFi: ["US"], countrydGeoIP: ["US"],
        geoServicesCountryCode: "US", tileGroupStatus: .international,
        eligibility: elCN, probes: makeProbes()
    )
    let cnGptEval = ScenarioEvaluator.evaluate(.chatgptExtension, snapshot: cnMacSnap, probesLoading: false)
    expect(cnGptEval.steps.first?.id == "gpt.step0" && cnGptEval.steps.first?.completed == false, "CH/A 27.3 Mac must prepend failing gpt.step0 to avoid Qwen false-green")
    expect(cnGptEval.summary.contains("千问") && cnGptEval.summary.contains("ChatGPT"), "zh summary clearly explains Qwen -> ChatGPT switch")
    expect(CompanionPromptGenerator.diagnosticReport(snapshot: cnMacSnap, appVersion: "1.2.3").contains("AITrack=CN(Qwen)"), "diagnostic report tags CN(Qwen)")

    // 4. Already-spoofed LL/A Mac on 27.3 after OS upgrade with stale BEMBIDION=4 + GREYMATTER=4 -> Apple Intelligence Step 1 & ChatGPT Step 0 both block!
    let staleSpoofedSnap = SystemEnvironmentSnapshot(
        hardwareModel: "Mac14,3", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
        osVersionString: "Version 27.3 (Build 26C62)",
        regionClass: .spoofedByKext(code: "LL/A"),
        sip: SIPStatusInfo(rawSummary: "Custom", isEnabled: false, isCustom: true, kextSigningDisabled: true),
        hasRegionSpoofKext: true, amfiBypassDetected: false, macGPS: nil,
        detectedProxyClient: .clashYAML, detectedProxyAppName: "Clash Verge", detectedProxyAppPath: nil,
        primaryLanguage: "en-US", localeIdentifier: "en_US", systemRegionCode: "US",
        countrydPresent: true, countrydLocked: true, countrydCombined: ["US"], countrydWiFi: ["US"], countrydGeoIP: ["US"],
        geoServicesCountryCode: "US", tileGroupStatus: .international,
        eligibility: EligibilitySnapshot(
            greymatter: elCN.greymatter, americium: nil, foundationModels: elCN.foundationModels,
            siriWithAppIntents: nil, personalQA: nil,
            bembidion: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_BEMBIDION", answer: 4, status: ["OS_ELIGIBILITY_INPUT_COUNTRY_BILLING": 2, "OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 3, "OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2], eligibleSiriLanguage: nil, linwoodAvailability: nil),
            aiLabeling: nil, gmsOptedInRegion: "CN",
            countryLocationCodes: ["CN"], countryLocationSetter: "countryd(1)",
            iCloudCountryCode: "US", appStoreCountryCode: "US", billingCountryCode: "US",
            deviceLocaleInput: "US", linwoodAvailabilityInput: nil
        ),
        probes: makeProbes(siri: .failed(detail: "offline"), pccRelay: .failed(detail: "offline"), proxyMode: .systemProxyOnly)
    )
    let staleAIEval = ScenarioEvaluator.evaluate(.appleIntelligence, snapshot: staleSpoofedSnap, probesLoading: false)
    expect(staleAIEval.steps[0].completed == false, "spoofed LL/A Mac with stale BEMBIDION=4 must fail ai.step1 even when GREYMATTER=4 and proxy is off")

    // 5. Overseas LL/A Mac with CN App Store + CN location triggers ChinaPolicy; US App Store + CN countryd does NOT
    let overseasCNBillingSnap = makeSnapshot(
        region: .nativeOverseas(code: "LL/A"),
        countrydCombined: ["CN"],
        eligibility: EligibilitySnapshot(
            greymatter: elRoW.greymatter, americium: nil, foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
            countryLocationCodes: ["CN"], countryLocationSetter: "countryd(1)",
            iCloudCountryCode: "CN", appStoreCountryCode: "CN", billingCountryCode: "CN",
            deviceLocaleInput: "CN", linwoodAvailabilityInput: nil
        )
    )
    expect(overseasCNBillingSnap.isChinaAITrackBlockingChatGPT, "overseas Mac with CN billing + CN location matches ChinaPolicy right branch")
    let overseasUSBillingCNLocSnap = makeSnapshot(region: .nativeOverseas(code: "LL/A"), countrydCombined: ["CN"])
    expect(!overseasUSBillingCNLocSnap.isChinaAITrackBlockingChatGPT, "overseas Mac with US billing + CN location stays off ChinaPolicy")

    // 6. Stale gmsOptedInRegion=CN after BEMBIDION already flipped to 2 -> detected as stale cache waiting on refresh/reboot
    let staleGmsElig = CompanionParsers.parseEligibility(eligibilityData: dataRoW, inputsData: nil, gmsOptedInRegion: "CN")
    expect(staleGmsElig.hasStaleChinaGmsCacheAfterEligibilityCleared && staleGmsElig.isChinaAITrackActive, "stale CN gmsOptedInRegion after eligibility cleared must be caught")
}

test("System Settings Qwen extension state parser & QwenBridge step2 guidance work accurately (zero sudo)") {
    // 1. Missing both preference domains -> .unknown
    expect(
        CompanionParsers.parseSystemQwenExtensionState(assistantSettings: nil, partnerSettings: nil) == .unknown,
        "missing both Siri generative extension domains must yield .unknown"
    )

    // 2. Real macOS 27.3 CH/A state before enabling Qwen: isEnabled=0 + stale unavailable ChatGPT + snowflake enablementCount=0
    let real273PartnerDisabled: [String: Any] = [
        "AllLLMUISettings": [
            "com.apple.openai.chatgpt": ["enablementCount": 1, "unavailable": true],
            "com.apple.external.snowflake": ["enablementCount": 0, "unavailable": false],
        ],
        "isChina": true,
        "selectedLLMId": "com.apple.openai.chatgpt",
    ]
    expect(
        CompanionParsers.parseSystemQwenExtensionState(assistantSettings: ["isEnabled": false], partnerSettings: real273PartnerDisabled) == .disabled,
        "real macOS 27.3 disabled Qwen preference dump must resolve to .disabled"
    )
    expect(
        CompanionParsers.parseSystemQwenExtensionState(assistantSettings: ["isEnabled": true], partnerSettings: real273PartnerDisabled) == .disabled,
        "stale unavailable ChatGPT with snowflake enablementCount=0 must still resolve to .disabled"
    )
    expect(
        CompanionParsers.parseSystemQwenExtensionState(assistantSettings: nil, partnerSettings: real273PartnerDisabled) == .disabled,
        "partner domain with snowflake enablementCount=0 must resolve to .disabled even without assistant domain"
    )

    // 3. Enabled & signed-in Qwen on macOS 27.3
    let real273PartnerEnabled: [String: Any] = [
        "AllLLMUISettings": [
            "com.apple.external.snowflake": ["enablementCount": 1, "unavailable": false],
        ],
        "isChina": true,
        "selectedLLMId": "com.apple.external.snowflake",
    ]
    expect(
        CompanionParsers.parseSystemQwenExtensionState(assistantSettings: ["isEnabled": true], partnerSettings: real273PartnerEnabled) == .enabled,
        "isEnabled=true with selected snowflake & enablementCount>=1 must resolve to .enabled"
    )
    expect(
        CompanionParsers.parseSystemQwenExtensionState(assistantSettings: nil, partnerSettings: real273PartnerEnabled) == .enabled,
        "partner domain with selected snowflake & enablementCount>=1 resolves to .enabled when assistant domain absent"
    )
    expect(
        CompanionParsers.parseSystemQwenExtensionState(assistantSettings: ["isEnabled": false], partnerSettings: real273PartnerEnabled) == .disabled,
        "master isEnabled=false overrides partner history and resolves to .disabled"
    )

    // 4. ScenarioEvaluator ChatGPT/Qwen step2 adapts to QwenBridge + SystemQwenExtensionState
    let gm273 = EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER", answer: 4, status: [:], eligibleSiriLanguage: "zh-CN", linwoodAvailability: nil)
    let bemCN = EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_BEMBIDION", answer: 4, status: ["OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 3], eligibleSiriLanguage: nil, linwoodAvailability: nil)
    let cnElig = EligibilitySnapshot(
        greymatter: gm273, americium: nil, foundationModels: nil, siriWithAppIntents: nil, personalQA: nil,
        bembidion: bemCN, aiLabeling: nil, gmsOptedInRegion: "CN",
        countryLocationCodes: ["CN"], countryLocationSetter: "countryd(1)",
        iCloudCountryCode: "CN", appStoreCountryCode: "CN", billingCountryCode: "CN",
        deviceLocaleInput: "CN", linwoodAvailabilityInput: nil
    )
    let healthyBridge = QwenBridgePublicStatus(
        installed: true, running: true, pid: 1234, hostsActive: true, certTrusted: true,
        provider: "openai", apiFormat: "openai_responses", baseURL: "https://api.openai.com/v1",
        model: "gpt-5.4", hasAPIKey: true, imageMode: "follow_chat", imageBaseURL: "",
        imageModel: "gpt-image-1", hasImageAPIKey: false,
        enableChat: true, enableCompose: true, enableVision: true, enableImage: true,
        enableWebSearch: true, enableAccountLabel: true, timeoutSeconds: 60, systemPrompt: "", updatedAt: 1797500000
    )

    let snapDisabled = makeSnapshot(region: .chinaMainland(code: "CH/A"), eligibility: cnElig, qwenBridge: healthyBridge, systemQwenExtension: .disabled)
    let evDisabled = ScenarioEvaluator.evaluate(.chatgptExtension, snapshot: snapDisabled, probesLoading: false)
    let step2Disabled = evDisabled.steps.first { $0.id == "gpt.step2" }!
    expect(evDisabled.readiness == .needsSteps(remaining: 1) && step2Disabled.completed == false, "healthy bridge + disabled System Qwen must mark gpt.step2 incomplete")
    expect(step2Disabled.title.contains("千问"), "gpt.step2 must switch to Qwen-specific title when QwenBridge is active")
    if case .openSystemSettings(let actLabel, let actURL) = step2Disabled.primaryAction {
        expect(actLabel.contains("千问") && actURL.contains("Siri-Settings"), "gpt.step2 primaryAction must open Siri Settings for Qwen")
    } else {
        expect(false, "gpt.step2 primaryAction must be openSystemSettings")
    }
    expect(CompanionPromptGenerator.diagnosticReport(snapshot: snapDisabled, appVersion: "test").contains("SystemQwen=disabled"), "diagnostic report must include SystemQwen=disabled")

    let snapEnabled = makeSnapshot(region: .chinaMainland(code: "CH/A"), eligibility: cnElig, qwenBridge: healthyBridge, systemQwenExtension: .enabled)
    let evEnabled = ScenarioEvaluator.evaluate(.chatgptExtension, snapshot: snapEnabled, probesLoading: false)
    expect(evEnabled.readiness == .ready && evEnabled.steps.first(where: { $0.id == "gpt.step2" })?.completed == true, "healthy bridge + enabled System Qwen must auto-complete gpt.step2")
    expect(CompanionPromptGenerator.diagnosticReport(snapshot: snapEnabled, appVersion: "test").contains("SystemQwen=enabled"), "diagnostic report must include SystemQwen=enabled")

    // 5. Zero-sudo installed helper outdated SHA-256 detection & diagnostic report flag
    let tmpHelper = FileManager.default.temporaryDirectory.appendingPathComponent("macoverseas-helper-sha-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: tmpHelper) }
    try! Data("hello-helper".utf8).write(to: tmpHelper)
    // SHA-256 of "hello-helper"
    let shaProc = Process()
    let shaPipe = Pipe()
    shaProc.executableURL = URL(fileURLWithPath: "/usr/bin/shasum")
    shaProc.arguments = ["-a", "256", tmpHelper.path]
    shaProc.standardOutput = shaPipe
    try! shaProc.run()
    let exactSHA = String(decoding: shaPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(separator: " ").first.map(String.init) ?? ""
    shaProc.waitUntilExit()
    expect(!LocalSystemInspector.isInstalledQwenBridgeHelperOutdated(installedPath: tmpHelper.path, expectedSHA256: exactSHA), "matching helper SHA-256 must not be marked outdated")
    expect(LocalSystemInspector.isInstalledQwenBridgeHelperOutdated(installedPath: tmpHelper.path, expectedSHA256: String(repeating: "a", count: 64)), "mismatched helper SHA-256 must be marked outdated")
    expect(LocalSystemInspector.isInstalledQwenBridgeHelperOutdated(installedPath: tmpHelper.path + ".missing", expectedSHA256: exactSHA), "missing installed helper must be marked outdated")
    expect(!LocalSystemInspector.isInstalledQwenBridgeHelperOutdated(installedPath: tmpHelper.path, expectedSHA256: nil), "nil expected SHA-256 must gracefully return false")
    let outdatedSnap = makeSnapshot(region: .chinaMainland(code: "CH/A"), eligibility: cnElig, qwenBridge: healthyBridge, systemQwenExtension: .enabled, qwenBridgeHelperOutdated: true)
    expect(CompanionPromptGenerator.diagnosticReport(snapshot: outdatedSnap, appVersion: "test").contains("HelperOutdated=true"), "diagnostic report must flag HelperOutdated=true")
}

test("Apple News enforces US/GB/CA/AU exit region, localizedWebGuideURL routes EN to README.en.md, and rules.json exposes titleEn SSOT") {
    // Non-supported country direct exit (e.g. JP, DE, SG) must NOT pass Apple News step 2
    for unsupportedExit in ["JP", "DE", "HK", "TW", "KR", "SG"] {
        let snap = makeSnapshot(
            region: .nativeOverseas(code: "J/A"),
            locale: "en_US",
            regionCode: "US",
            countrydCombined: ["US"],
            probes: makeProbes(pepGcc: unsupportedExit, proxyMode: .tunActive)
        )
        let ev = ScenarioEvaluator.evaluate(.appleNews, snapshot: snap, probesLoading: false)
        expect(ev.readiness == .needsSteps(remaining: 1), "Apple News must require US/GB/CA/AU exit instead of passing \(unsupportedExit)")
        expect(ev.steps[0].completed == true && ev.steps[1].completed == false, "Apple News step 2 fails on \(unsupportedExit) exit")
    }
    // Supported exits (US, GB, CA, AU) must pass Apple News step 2
    for supportedExit in ["US", "GB", "CA", "AU"] {
        let snap = makeSnapshot(
            region: .nativeOverseas(code: "J/A"),
            locale: "en_US",
            regionCode: "US",
            countrydCombined: ["US"],
            probes: makeProbes(pepGcc: supportedExit, proxyMode: .tunActive)
        )
        let ev = ScenarioEvaluator.evaluate(.appleNews, snapshot: snap, probesLoading: false)
        expect(ev.readiness == .ready, "Apple News must pass on supported exit \(supportedExit)")
    }

    // localizedWebGuideURL routes all three languages cleanly
    AppLanguageManager.withLanguage(.zhHans) {
        expect(LocalSystemInspector.localizedWebGuideURL == LocalSystemInspector.webGuideURL, "zh-Hans web guide URL points to Chinese docs")
    }
    AppLanguageManager.withLanguage(.ja) {
        expect(LocalSystemInspector.localizedWebGuideURL == LocalSystemInspector.webGuideURLJa, "ja web guide URL points to README.ja.md")
    }
    AppLanguageManager.withLanguage(.en) {
        expect(LocalSystemInspector.localizedWebGuideURL == LocalSystemInspector.webGuideURLEn, "en web guide URL points to README.en.md")
    }

    // SharedRuleCatalog exposes non-empty English titles from rules.json SSOT
    expect(!SharedRuleCatalog.sections.isEmpty, "SharedRuleCatalog has sections")
    for sec in SharedRuleCatalog.sections {
        expect(!sec.titleEn.isEmpty, "section \(sec.id) has non-empty titleEn")
        let enOut = ProxyRuleGenerator.generate(client: .clashYAML, scenarios: Array(sec.scenarios), proxyGroup: "US-Proxy", language: .en)
        expect(enOut.contains(sec.titleEn), "English Clash rules include SSOT titleEn for \(sec.id)")
    }
}

test("Apple News proxy rules include exact gateway.icloud.com and full News API domains without hijacking iCloud CN or non-News scenarios") {
    let requiredNewsRules = [
        "DOMAIN,gateway.icloud.com,US-Proxy",
        "DOMAIN-SUFFIX,ls.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news-edge.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news-todayconfig-edge.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news-client.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news-client-search.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news-events.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news-sports-events.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news-assets.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,news.apple.com,US-Proxy",
        "DOMAIN-SUFFIX,apple.news,US-Proxy",
    ]
    for client in ProxyClientKind.allCases {
        let out = ProxyRuleGenerator.generate(client: client, scenarios: [.appleNews], proxyGroup: "US-Proxy")
        for rule in requiredNewsRules {
            expect(out.contains(rule), "\(client.rawValue) Apple News rules include \(rule)")
        }
        expect(!out.contains("DOMAIN-SUFFIX,icloud.com"), "\(client.rawValue) Apple News rules must not wildcard icloud.com")
        expect(!out.contains("icloud.com.cn"), "\(client.rawValue) Apple News rules must not route Chinese iCloud (.com.cn)")
    }
    let aiOnlyOut = ProxyRuleGenerator.generate(client: .clashYAML, scenarios: [.appleIntelligence], proxyGroup: "US-Proxy")
    expect(!aiOnlyOut.contains("gateway.icloud.com"), "gateway.icloud.com stays scoped to apple_news rules only")

    for lang in AppLanguage.allCases {
        AppLanguageManager.withLanguage(lang) {
            let snap = makeSnapshot(locale: "en_US", regionCode: "US", countrydCombined: ["US"], probes: makeProbes(pepGcc: "CN", proxyMode: .tunActive))
            let ev = ScenarioEvaluator.evaluate(.appleNews, snapshot: snap, probesLoading: false)
            expect(ev.pitfalls.contains { $0.contains("Feed Unavailable") && $0.contains("gateway.icloud.com") }, "Apple News pitfall mentions Feed Unavailable and gateway.icloud.com in \(lang.rawValue)")
            expect(ev.checks.contains { ($0.hint ?? "").contains("gateway.icloud.com") }, "Apple News pep/gcc hint mentions gateway.icloud.com in \(lang.rawValue)")
        }
    }
}

test("Pre-release hardening: macOS 15/26 Qwen track isolation, overseas home-ISP privacy redaction, Maps HTTP 5xx & web analyzer v1.3.x") {
    // 1. macOS 26.x with FOUNDATION_MODELS == 2 must NOT falsely enable 27.3 QwenBridge UI or show 27.3 Qwen copy on ChatGPT Extension
    let fmBlockedElig = EligibilitySnapshot(
        greymatter: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_GREYMATTER", answer: 2, status: ["OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2], eligibleSiriLanguage: nil, linwoodAvailability: nil),
        americium: nil,
        foundationModels: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_FOUNDATION_MODELS", answer: 2, status: ["OS_ELIGIBILITY_INPUT_DEVICE_REGION_CODE": 2], eligibleSiriLanguage: nil, linwoodAvailability: nil),
        siriWithAppIntents: nil, personalQA: nil,
        bembidion: nil, aiLabeling: nil, gmsOptedInRegion: nil,
        countryLocationCodes: ["CN"], countryLocationSetter: "countryd(1)",
        iCloudCountryCode: "CN", appStoreCountryCode: "CN", billingCountryCode: "CN",
        deviceLocaleInput: "CN", linwoodAvailabilityInput: nil
    )
    let macos26CHSnap = SystemEnvironmentSnapshot(
        hardwareModel: "Mac15,9", architecture: "Apple Silicon (arm64)", isAppleSilicon: true,
        osVersionString: "Version 26.2", regionClass: .chinaMainland(code: "CH/A"),
        sip: SIPStatusInfo(rawSummary: "Enabled", isEnabled: true, isCustom: false, kextSigningDisabled: false),
        hasRegionSpoofKext: false, amfiBypassDetected: false, macGPS: nil,
        detectedProxyClient: .clashYAML, detectedProxyAppName: "Clash Verge", detectedProxyAppPath: nil,
        primaryLanguage: "zh-Hans-CN", localeIdentifier: "zh-Hans_CN", systemRegionCode: "CN",
        countrydPresent: true, countrydLocked: false, countrydCombined: ["CN"], countrydWiFi: ["CN"], countrydGeoIP: ["CN"],
        geoServicesCountryCode: "CN", tileGroupStatus: .chinaAutoNavi, eligibility: fmBlockedElig, probes: makeProbes()
    )
    expect(!macos26CHSnap.isOnQwenTrackOS, "macOS 26.2 without BEMBIDION/AI_LABELING/gmsCN must NOT be on Qwen track OS")
    expect(!macos26CHSnap.isEligibleForQwenBridgeUI, "macOS 26.2 with FOUNDATION_MODELS==2 must NOT falsely enable QwenBridge UI")
    expect(macos26CHSnap.aiRegionTrackReportCode == "CN", "macOS 26.2 report must say CN, not CN(Qwen)")
    let gpt26Eval = ScenarioEvaluator.evaluate(.chatgptExtension, snapshot: macos26CHSnap, probesLoading: false)
    let gpt26Blob = gpt26Eval.checks.map { "\($0.title) \($0.value) \($0.hint ?? "")" }.joined(separator: " ")
    expect(!gpt26Blob.contains("27.3") && !gpt26Blob.contains("千问"), "macOS 26.2 ChatGPT evaluation must NOT leak 27.3 Qwen copy: \(gpt26Blob)")

    // 2. BEMBIDION=2 (RoW on 27.3) must NOT fall through to FOUNDATION_MODELS=2 with CN Wi-Fi noise
    let row273WithFMNoise = EligibilitySnapshot(
        greymatter: nil, americium: nil,
        foundationModels: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_FOUNDATION_MODELS", answer: 2, status: ["OS_ELIGIBILITY_INPUT_COUNTRY_LOCATION": 2], eligibleSiriLanguage: nil, linwoodAvailability: nil),
        siriWithAppIntents: nil, personalQA: nil,
        bembidion: EligibilityDomainInfo(domain: "OS_ELIGIBILITY_DOMAIN_BEMBIDION", answer: 2, status: [:], eligibleSiriLanguage: nil, linwoodAvailability: nil),
        aiLabeling: nil, gmsOptedInRegion: "RoW",
        countryLocationCodes: ["CN"], countryLocationSetter: "countryd(1)",
        iCloudCountryCode: "US", appStoreCountryCode: "US", billingCountryCode: "US",
        deviceLocaleInput: "US", linwoodAvailabilityInput: nil
    )
    expect(!row273WithFMNoise.isChinaPolicyActiveByEligibility, "Explicit BEMBIDION=2 must override FOUNDATION_MODELS fallback")

    // 3. Overseas home broadband fallback to ipinfo (isResidential==nil) with installed-but-idle proxy app MUST redact city/ISP/ASN
    let ipinfoOverseasProbes = makeProbes(
        pepGcc: "JP",
        proxyMode: .directOrRouter,
        cleanliness: ProxyCleanlinessSnapshot(
            status: .ok(detail: "ipinfo.io"), sourceName: "ipinfo.io", maskedIP: "126.15.*.*",
            countryCode: "JP", regionName: "Tokyo", cityName: "Shibuya", asn: 17676,
            organization: "SoftBank BB", fraudScore: nil, isResidential: nil, isBroadcast: nil,
            cloudflareLoc: "JP", cloudflareColo: "NRT", cloudflareWarp: "off", splitExitIPDetected: false
        )
    )
    expect(
        ProxyCleanlinessEvaluator.shouldRedactLocalExitDetails(probes: ipinfoOverseasProbes, countrydWiFi: [], detectedProxyAppName: "Clash Verge"),
        "Overseas direct broadband falling back to ipinfo must redact even when an idle proxy app is installed"
    )
    // System proxy split-direct hitting own residential ISP matching countrydWiFi must also redact
    let splitDirectHome = makeProbes(
        pepGcc: "JP",
        proxyMode: .systemProxyOnly,
        cleanliness: ProxyCleanlinessSnapshot(
            status: .ok(detail: "IPPure"), sourceName: "IPPure", maskedIP: "126.15.*.*",
            countryCode: "JP", regionName: "Tokyo", cityName: "Shibuya", asn: 17676,
            organization: "SoftBank BB", fraudScore: 0, isResidential: true, isBroadcast: false,
            cloudflareLoc: "JP", cloudflareColo: "NRT", cloudflareWarp: "off", splitExitIPDetected: false
        )
    )
    expect(
        ProxyCleanlinessEvaluator.shouldRedactLocalExitDetails(probes: splitDirectHome, countrydWiFi: ["JP"], detectedProxyAppName: "Clash Verge"),
        "Residential home ISP matching countrydWiFi must redact even under systemProxyOnly"
    )
    // CN transparent proxy router (Wi-Fi=CN, exit=US) may display remote node details
    let cnRouterOverseas = makeProbes(
        pepGcc: "US",
        proxyMode: .directOrRouter,
        cleanliness: ProxyCleanlinessSnapshot(
            status: .ok(detail: "ipinfo.io"), sourceName: "ipinfo.io", maskedIP: "45.78.*.*",
            countryCode: "US", regionName: "California", cityName: "Los Angeles", asn: 25820,
            organization: "Cluster Logic", fraudScore: nil, isResidential: nil, isBroadcast: nil,
            cloudflareLoc: "US", cloudflareColo: "LAX", cloudflareWarp: "off", splitExitIPDetected: false
        )
    )
    expect(
        !ProxyCleanlinessEvaluator.shouldRedactLocalExitDetails(probes: cnRouterOverseas, countrydWiFi: ["CN"], detectedProxyAppName: nil),
        "CN transparent proxy router with overseas exit should keep node details visible"
    )

    // 4. Maps tile probe must NOT treat HTTP 502 / 407 / 429 as .ok
    if case .failed = CompanionParsers.classifyMapsTileResponse(statusCode: 502, headers: [:]) {} else {
        expect(false, "Maps HTTP 502 must be .failed, not .ok")
    }
    if case .blocked = CompanionParsers.classifyMapsTileResponse(statusCode: 407, headers: [:]) {} else {
        expect(false, "Maps HTTP 407 must be .blocked, not .ok")
    }
    expect(CompanionParsers.classifyMapsTileResponse(statusCode: 403, headers: ["Server": "Varnish"]).isOK, "Fastly/Varnish 403 remains .ok")

    // 5. Web docs/engine.js analyzeSanitizedReport catches v1.3.x blockers & EN/JA reports
    let rootArg = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath
    let engineJS = try! String(contentsOfFile: rootArg + "/docs/engine.js", encoding: .utf8)
    let ctx = JSContext()!
    ctx.evaluateScript(engineJS)
    let sampleReport = """
    MacOverseas 1.3.1 Sanitized Diagnostic Report
    - Hardware: Mac15,9 | Apple Silicon (arm64) | China Mainland (CH/A)
    - Eligibility: EXTERNAL_BOOT_DRIVE
    - EligibilityLocks: /private/var/db/os_eligibility/eligibility.plist (uchg)
    - Account Regions: AppStore=CN | AITrack=CN(Qwen)
    - QwenBridge (Zero-SIP): installed=true, running=false, hosts=false, cert=false, SystemQwen=disabled
    - Proxy: System Proxy Only
    - GeoServices: tileGroup=高德国内服
    - 网络纯净度：35/100
    """
    let fn = ctx.objectForKeyedSubscript("MacOverseasEngine")!.objectForKeyedSubscript("analyzeSanitizedReport")!
    let res = fn.call(withArguments: [sampleReport])!
    let issuesArr = (res.objectForKeyedSubscript("issues")?.toArray() as? [[String: Any]]) ?? []
    let titles = issuesArr.compactMap { $0["title"] as? String }.joined(separator: " | ")
    expect(titles.contains("EXTERNAL_BOOT_DRIVE"), "web analyzer must detect EXTERNAL_BOOT_DRIVE: \(titles)")
    expect(titles.contains("uchg"), "web analyzer must detect uchg EligibilityLocks: \(titles)")
    expect(titles.contains("千问桥接已安装但状态不完整"), "web analyzer must detect unhealthy QwenBridge: \(titles)")
    expect(titles.contains("系统代理"), "web analyzer must detect English System Proxy Only: \(titles)")
    expect(titles.contains("35/100"), "web analyzer must parse Purity report score: \(titles)")
}

print("\(passed) CompanionCore & Swift<->JS parity tests passed.")
