> [!IMPORTANT]
> **The Qwen Bridge (Any AI for Siri) is still in public beta.** Please report bugs via [Issues](https://github.com/yushu-ing/MacOverseas/issues); code fixes are welcome as [PRs](https://github.com/yushu-ing/MacOverseas/pulls). Spam or low-effort PRs will be blocked.

<div align="center">

<img src="assets/icon.png" alt="MacOverseas (Mac解锁助手) — macOS Apple Ecosystem Unlock App Icon" width="96" />

# MacOverseas

<p>
  <a href="README.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <b>English</b>
</p>

**Native macOS cross-region Apple ecosystem diagnostics & unlock launchpad.**

Read-only & password-free on launch · Built-in location & region engine · Native Liquid Glass UI · 简体中文 / 日本語 / English  
Universal 2 (Apple Silicon & Intel) · Requires macOS 13+ (Liquid Glass enabled automatically on macOS 26+)  
<sub>※ <b>Apple Intelligence / Siri AI</b>, <b>ChatGPT Extension</b>, and <b>Any AI for Siri</b> require <b>Apple Silicon (M-series)</b> due to Apple's hardware restrictions. Intel Macs support the other 5 SIP-free cross-region features plus one-click Restore.</sub>

<p>
  <img src="https://img.shields.io/badge/macOS-13%2B%20%7C%20Liquid%20Glass%2026%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Arch-Apple%20Silicon%20%26%20Intel-2563EB?style=flat-square" alt="Universal 2" />
  <img src="https://img.shields.io/badge/Version-v1.3.1-EA580C?style=flat-square" alt="Version v1.3.1" />
  <img src="https://img.shields.io/badge/Languages-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87%20%7C%20%E6%97%A5%E6%9C%AC%E8%AA%9E%20%7C%20English-7C3AED?style=flat-square" alt="Languages 简体中文 | 日本語 | English" />
  <img src="https://img.shields.io/badge/License-GPL--3.0%20%2F%20Apache--2.0-16A34A?style=flat-square" alt="License GPL-3.0 / Apache-2.0" />
</p>

<p>
  <a href="https://github.com/yushu-ing/MacOverseas/releases/download/v1.3.1/MacOverseas-1.3.1-macOS-Universal.dmg"><img src="assets/btn-download-en.png" alt="Download Latest Release v1.3.1 (Universal 2 DMG)" width="368" /></a>
</p>

[📦 All Releases / ZIP](https://github.com/yushu-ing/MacOverseas/releases) · [🌍 Who Is It For?](#who-is-macoverseas-for) · [✨ 8 Scenarios](#8-launchpad-scenarios--one-click-restore) · [🚀 Quick Start](#quick-start) · [🛡 Permissions & Privacy](#permissions-risks-and-privacy) · [💬 Feedback](#feedback-and-community)

<p>
  <a href="https://yushu.ing"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/yushu.svg#dark" /><img
    src="assets/studio/yushu.svg" width="24%" height="76" alt="Yushu Studio · yushu.ing" /></picture></a><a href="assets/qr-wechat.png"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/wechat.svg#dark" /><img
    src="assets/studio/wechat.svg" width="19%" height="76" alt="WeChat · QR Code" /></picture></a><a href="https://space.bilibili.com/82363089"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/bilibili.svg#dark" /><img
    src="assets/studio/bilibili.svg" width="19%" height="76" alt="Bilibili · @xiaoyuboi" /></picture></a><a href="https://x.com/xiaoyuboi"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/x.svg#dark" /><img
    src="assets/studio/x.svg" width="19%" height="76" alt="X · @xiaoyuboi" /></picture></a><a href="https://github.com/yushu-ing/.github/blob/main/profile/QQ.md"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/qq.svg#dark" /><img
    src="assets/studio/qq.svg" width="19%" height="76" alt="QQ · Channel & Contact" /></picture></a>
</p>

<img src="assets/preview-home-en.png" alt="MacOverseas English Launchpad: 8 cross-region Apple features, Any AI for Siri, toolbar EN switch, Restore and Fix with AI" width="760" />

</div>

## Who Is MacOverseas For?

1. **Mac users outside the US / UK / CA / AU** *(Europe/EU, Japan, South Korea, Hong Kong, Taiwan, Singapore, New Zealand, and worldwide)*  
   Apple News & News+ are restricted to just 4 countries (**US, UK, Canada, Australia**). MacOverseas unlocks **Apple News** and other region-gated Apple services in one click **while keeping your native macOS UI language — with ZERO SIP changes and ZERO kernel extensions**.
2. **China Mainland (`CH/A`) Macs & travelers / expats in China**  
   Instant read-only diagnostics for hardware region codes, `countryd` Wi-Fi location locks, 6-axis proxy purity, 13% Apple Intelligence model-download stall rescue, Global Apple Maps (removing the AutoNavi/Amap lock & restoring 3D / Look Around), **Any AI for Siri** (zero-SIP Qwen-track bridge on macOS 27.3+), and guided Apple Intelligence / ChatGPT Extension unlocking (Apple Silicon only; optional `csrutil enable --without kext` + `RegionSpoof.kext` **ONLY** for `CH/A` hardware).
3. **Security & Trust Boundaries Up Front**  
   - **100% read-only & password-free on launch** — no background daemon on startup, no telemetry, no analytics or ad SDKs.
   - **Non-China Macs NEVER modify SIP or install any kext** — only China Mainland (`CH/A`) Macs explicitly clicking the Apple Intelligence hardware unlock touch `RegionSpoof.kext`.
   - **One-click Restore (`⌘0`)** — backs up original location and `countryd` settings automatically before the first change so you can cleanly revert anytime (and prep for macOS updates).

> [!IMPORTANT]
> **macOS says the app "is damaged" or "cannot verify the developer" on first launch?**  
> MacOverseas is free, open-source, and signed locally with an Ad-hoc signature (no paid Apple Developer notarization), so Gatekeeper blocks first launch. **Starting with macOS 15, right-click → Open alone no longer bypasses this.** Use either method once:
> - **Option 1 (Terminal, fastest):** Drag the app into `Applications`, then copy and run this exact command (Finder displays `MacOverseas` in English macOS, while the underlying `.app` folder name is `Mac解锁助手.app`):
>   ```sh
>   xattr -dr com.apple.quarantine /Applications/Mac解锁助手.app
>   ```
> - **Option 2 (System Settings):** Double-click once and click **Done**, then open **System Settings → Privacy & Security**, scroll to the bottom, click **Open Anyway**, and authenticate.
> - **Upgrading from older `Mac外区伴侣.app`:** Simply replace the old app — existing settings and system backups carry over automatically. If you enabled desktop AI auto-paste (`⌘V`), toggle `MacOverseas` off and back on under **Privacy & Security → Accessibility**.

---

## Interface Preview

<table>
  <tr>
    <td align="center" width="33%">
      <img src="assets/preview-purity.png" alt="6-axis network purity diagnostics and Apple CDN 13% stall fix" width="100%" /><br />
      <sub><b>6-Axis Network Purity (⌘K)</b><br />Egress consistency · Leak check · 13% stall fix</sub>
    </td>
    <td align="center" width="33%">
      <img src="assets/preview-rollback.png" alt="Safe Restore and macOS update preparation" width="100%" /><br />
      <sub><b>Safe Restore &amp; Update Prep (⌘0)</b><br />Restore location/country code · Remove kext</sub>
    </td>
    <td align="center" width="33%">
      <img src="assets/preview-macgps.png" alt="MacGPS toolbar integration card" width="100%" /><br />
      <sub><b>MacGPS Integration (⌘L)</b><br />Free map pinning · Shared restore backup</sub>
    </td>
  </tr>
</table>

---

## 8 Launchpad Scenarios + One-Click Restore

Stop disabling SIP just to open Apple News or Global Maps, and stop breaking Siri with fragile legacy `wloc` MITM certificates:

| Scenario | System Requirements | How It Works | Disable SIP? |
|---|---|---|---|
| **Apple Intelligence** | **Apple Silicon only (no Intel)** + **macOS 15.1+** (Chinese / Japanese UI **15.4+**) | For `CH/A` Macs: built-in `enableMacosAI` (`LL/A` spoof) + overseas location lock + overseas Apple Account + TUN/PCC proxy | Only `CH/A` (`--without kext`); **No on overseas Macs** |
| **ChatGPT Extension** | **Apple Silicon only (no Intel)** + **macOS 15.2+** | Requires Apple Intelligence + OpenAI-supported egress node (avoid HK/CN) + TUN routing | Same as above |
| **Any AI for Siri** | **Apple Silicon** + **macOS 27.3+ China region (Qwen track)** | Zero-SIP local bridge turning macOS 27.3+'s China Qwen Siri extension into **Claude / DeepSeek / GPT / Gemini / any custom OpenAI or Anthropic model** with real-time SSE streaming. **Dual sign-in modes:** 1-click **Instant Local Sign-In** (no China `+86` phone or Qwen account needed) or transparent passthrough for official Qwen `+86` login. **Trade-off:** requires the China region track (pauses Apple News, Global Maps & native ChatGPT — see FAQ below for overseas workaround & open research call) | **No SIP changes** |
| **Apple News & News+** | macOS 13+ | Built-in US region & location switch (keeps your native UI language) + US/GB/CA/AU egress check | **No SIP changes** |
| **Global Maps & 3D** | macOS 13+ | Built-in overseas location lock unlocking Global Apple Maps, 3D buildings, Look Around & transit (removes AutoNavi lock) | **No SIP changes** |
| **Spotlight & Weather** | macOS 13+ | Overseas system region & `countryd` + proxy routing for `*.smoot.apple.com` | **No SIP changes** |
| **iCloud+ Private Relay** | macOS 13+ | Non-GCBD overseas iCloud+ primary account + proxy rules for `mask.icloud.com` / `*.apple-dns.net` | **No SIP changes** |
| **TV+ & Media** | macOS 13+ | Switch only **Media & Purchases** to an overseas Apple Account (keep main iCloud; mind Apple's 90-day cooldown) | **No SIP changes** |

- **Header Action — `Restore` (`⌘0`)**: One-click rollback of location/`countryd`, map caches, Qwen Bridge, and optional `RegionSpoof.kext` before macOS / Beta upgrades (**No SIP changes**).
- **Header Action — `Fix with AI` (`⇧⌘P`)**: Packages your redacted environment snapshot & pending steps into a prompt for your installed desktop or web AI assistant (never auto-sends).

> [!TIP]
> **Works seamlessly with [MacGPS](https://github.com/chuupiAye/macgps):** Use **MacOverseas** for daily cross-region diagnostics and one-click unlocks; click **`MacGPS`** (`⌘L`) in the toolbar whenever you need interactive map pinning, GCJ-02 correction, or Apple/Google/Amap link parsing. Both apps share the exact same original restore backup at `/var/db/mac-location-preferences-probe/`.

---

## Quick Start

1. Download the latest `MacOverseas-1.3.1-macOS-Universal.dmg` using the button above (or grab the `.zip` + SHA-256 checksums on **[Releases](https://github.com/yushu-ing/MacOverseas/releases)**) and drag the app into `Applications`.
2. Approve first launch using the Gatekeeper steps above. MacOverseas immediately runs a **password-free, read-only check** showing your hardware region (`CH/A` / spoofed / overseas), macOS compatibility, 6-axis network purity, and status of all 8 tiles.
3. **Switching Languages:** MacOverseas automatically follows your macOS language (defaulting to **English** for all non-Chinese/Japanese locales). Click the **`EN` / `中文` / `日本語`** globe pill in the topbar to hot-switch languages without restarting, or right-click / open **`…`** to return to **Follow System**.
4. **Unlocking Apple News / Global Maps / Spotlight & Weather (Zero SIP):** Just click the tile and follow the one-click region/location prompt — no SIP changes, no kexts, and your macOS UI stays in your language.
5. **China `CH/A` Apple Intelligence & ChatGPT Extension (Apple Silicon only):** Open the **Apple Intelligence** tile for the guided 3-step Recovery Mode flow (`csrutil enable --without kext` — narrow kext exception only, not full SIP disable), then click **Install Region Unlock**. Need proxy rule help? Press `⇧⌘P` (**Fix with AI**) to hand a redacted diagnostic prompt to ChatGPT, Claude, Gemini, Cursor, or any local AI.

---

## Key Highlights

- **Read-Only Diagnostics + 6-Axis Purity + 13% Stall Rescue:** Detects Apple Silicon (including under Rosetta), macOS version/Beta, 3-state hardware region code, `eligibilityd` (`GREYMATTER` / `AMERICIUM` / `BEMBIDION`), `countryd` locks, and legacy `wloc` HTTPS MITM interception. Click **`Purity`** (`⌘K`) for a `0–100` egress score and one-click `DOMAIN-SUFFIX,cdn-apple.com,DIRECT` rule to stop Apple Intelligence model downloads from stalling at 13%.
- **Native Trilingual UI (`English` / `简体中文` / `日本語`) + Global AI Handoff (`⇧⌘P`):** Automatically orders ChatGPT, Claude, Gemini, Grok, and Perplexity first in English/Japanese modes, writes redacted handoff prompts locally (`0600`), and supports deep links or optional `⌘V` paste (**never auto-sends**).
- **Hardened Execution Boundary:** All bundled location, Qwen Bridge, and `enableMacosAI` binaries/scripts have build-time pinned SHA-256 digests verified before and after privilege elevation, reject symlinks and unexpected files, and install China kext boot loaders under root-owned `/Library/Application Support/MacOverseas/` (never writable `/usr/local/bin`).

---

## Frequently Asked Questions (FAQ)

<details>
<summary>Click to expand: Troubleshooting, research notes & safety FAQ (No-CN-phone sign-in / Why native ChatGPT can't be swapped zero-SIP yet & call for contributors / Apple News "Feed Unavailable" / ChatGPT sign-in / Overseas & Japan Mac safety / "Details…" missing / Legacy uchg unlock failure / External SSD / Warranty / Timezone / macOS updates)</summary>

- **Can I use "Any AI for Siri" without a China Mainland (`+86`) phone number? And how can overseas Macs try it right now?**  
  - **Dual-Mode Sign-In (No `+86` Phone Needed):** When MacOverseas's zero-SIP Qwen Bridge is running and you click **Sign In** under System Settings → Qwen, a local chooser opens automatically:
    1. **Instant Local Sign-In (No `+86` Phone Needed):** Completes OAuth 100% locally in one click — no Qwen account, no China phone number, and zero traffic sent to Alibaba.
    2. **Official Qwen Sign-In (`+86` Phone):** For users who already have a China phone number / Qwen account and prefer transparent passthrough to Alibaba's official login.
  - **Temporary Zero-SIP Workaround for Overseas Macs (`LL/A`, `J/A`, EU, etc. on macOS 27.3+):** Per macOS 27.3's `OSEligibility` (`ChinaPolicy`), a non-China Mac enters the Qwen track **without disabling SIP** when both `countryd` location is locked to `CN` and **Media & Purchases** billing is set to `CN` (or signed out), followed by a reboot — and Apple's `ChinaAILanguages` allowlist natively permits English macOS (`en-US`, `en-GB`, `en-AU`, `en-CA`, etc.). Pair that with **Instant Local Sign-In** above to route Siri to Claude/DeepSeek/Gemini/GPT. **Honest trade-off:** while on the China track, Apple News, Global Apple Maps, and native ChatGPT are unavailable, and signing back into a non-CN App Store flips eligibility back to the global track.
- **Why can't overseas Macs swap the native ChatGPT Extension directly without disabling SIP? ("SIP + AMFI Disabled" research note & Call for Contributors!)**  
  - **Root technical blocker:** Read-only inspection of macOS 27.3's `Anvil.framework` and Apple's signed `NSPConfiguration` shows why Qwen and ChatGPT behave differently: Qwen (`prod-yabuli.qianwen.com`) sets `set_usesNWLoader(false)` over standard HTTPS, enabling zero-SIP local bridging. In contrast, the global ChatGPT extension (`com.apple.openai.chatgpt`) hardcodes `set_usesNWLoader(true)` and Apple's signed `NSPConfiguration` pins `api.chatgpt.com`, `auth.openai.com`, and `api.openai.com` to **Cloudflare's OHTTP encrypted gateway (`oai-gateway.cloudflare.com`)** via `apple-relay` — HPKE-encrypting payloads before leaving `BlackPowderInferenceExtension` so `/etc/hosts` and local CAs cannot intercept them, while `Anvil`'s built-in `Overrides` are gated behind `isInternalInstall` (Apple internal builds only).
  - **The "Both Disabled" (`SIP + AMFI`) research path — and why we do NOT ship it:** Currently, the only known way to directly redirect the native global ChatGPT extension itself is to disable **both SIP (`csrutil disable`) AND AMFI (`nvram boot-args="amfi_get_out_of_my_way=1"`)** in Recovery Mode and inject/hook `BlackPowderInferenceExtension` at runtime to bypass OHTTP or override the base URL. However, disabling AMFI fails Apple's device attestation (`deviceIsInsecure`), **breaks Apple Intelligence Private Cloud Compute (PCC)**, and significantly weakens macOS security — so **MacOverseas intentionally does NOT automate or recommend this route**.
  - **Help us crack this cleanly!** Apple has already refactored `GenerativePartnerService` in macOS 27.3 into a multi-provider `ExternalProviderService` architecture. If you are a macOS / security / reverse-engineering researcher with ideas for a **SIP-safe, PCC-safe** way to bring custom LLMs to the global Siri track, we'd love to build this together — please join the discussion via **[GitHub Issues](https://github.com/yushu-ing/MacOverseas/issues)** or open a PR!

- **Apple News opens, but shows "Feed Unavailable (There may be a problem with the server or network)"?**  
  Opening without "not supported in your current region" confirms the region unlock succeeded; `Feed Unavailable` usually means split-routing missed the CloudKit gateway (`com.apple.news.public`) or a News API endpoint. Check in order: (1) temporarily switch your proxy to **Global** with a **US / GB / CA / AU** node and quit/reopen News (`⌘Q`) to separate rule issues from node issues; (2) in rule mode (Clash / Surge / Shadowrocket / OpenWrt PassWall), pin **`DOMAIN,gateway.icloud.com`** (exact host only — never touches `*.icloud.com.cn` or heavy iCloud Drive/Photos blobs), **`ls.apple.com`**, **`news-edge.apple.com`**, **`news-todayconfig-edge.apple.com`**, **`news-client.apple.com`**, **`news-client-search.apple.com`**, **`news-events.apple.com`**, **`news-sports-events.apple.com`**, **`news-assets.apple.com`**, **`news.apple.com`**, and **`apple.news`** above all `Apple DIRECT` / `geosite:apple-cn` / `GEOIP,CN` rules; (3) if using a China iCloud (`iCloud=CN`) with a US App Store account, test both **Today** and **News+** (paid **News+** requires an active US/GB/CA/AU subscription, and toggling off News under **System Settings → Apple Account → iCloud** avoids CN CloudKit sync conflicts); (4) if it persists, quit News, clear `~/Library/Containers/com.apple.news/Data/Library/Caches/`, or try a cleaner residential/native US node.
- **ChatGPT Extension opens the browser and signs in, but System Settings says "Unable to sign in: There was a problem signing in to your account"?**  
  Your browser uses the system HTTP proxy so web login succeeds, whereas System Settings completes the OAuth callback via a background extension daemon that ignores ordinary HTTP proxy settings. Try in order: (1) pick a clean **US / JP / SG** node and temporarily enable **Global + TUN / Enhanced Mode**; (2) temporarily set **Safari** as default browser and turn off **iCloud Private Relay** and any legacy Apple MITM; (3) completely quit System Settings (`⌘Q`), reopen, and sign in again (if still rate-limited, check **`Purity` (`⌘K`)** and switch to a cleaner node; switch back to Rule mode once linked); (4) if you don't need an account, anonymous "Use ChatGPT" mode works without signing in.
- **On an overseas / Japan / EU / US Mac, does installing MacOverseas change SIP, install a kext, or run a root background daemon?**  
  **No.** Launch and all diagnostics are 100% read-only, zero-`sudo`, and register zero background daemons. `RegionSpoof.kext` and `csrutil enable --without kext` are **strictly limited to China Mainland (`CH/A`) Macs** when explicitly clicking the Apple Intelligence unlock — non-China Macs never touch SIP or install any kext (even switching Apple News / Spotlight system region is password-free). You can also inspect the full open-source code and build locally with `bash build.sh`.
- **I don't see "Some system software requires your attention → Details…" or an "Allow" button in Privacy & Security?**  
  On macOS 15+, Apple replaced the old single "Allow" button with **Some system software requires your attention → Details…**. Check: (1) you must click **Install Region Unlock** inside MacOverseas first (`kmutil load` triggers the row); (2) quit System Settings completely (`⌘Q`) and reopen it; (3) make sure the two Recovery Mode steps were done in order (first set **Reduced Security → Allow user management of kernel extensions** in Startup Security Utility, **then** run `csrutil enable --without kext` in Terminal, then reboot); (4) if already approved once, the row disappears — just reboot (the first AuxKC build may auto-reboot twice).
- **"Unlock & Refresh Eligibility" fails to clear legacy `uchg` locks or Terminal reports `Operation not permitted`?**  
  Older scripts that patched `eligibility.plist` often left `uchg` immutable flags on `/private/var/db/eligibilityd/*` and `/private/var/db/os_eligibility/eligibility.plist`. Under the recommended `csrutil enable --without kext` setup, macOS **SIP Filesystem Protections stay enabled**, so the kernel may reject `chflags nouchg` from normal desktop mode (`Operation not permitted` even with admin rights). Unlock in two steps: (1) grant **Full Disk Access** to Terminal in **System Settings → Privacy & Security → Full Disk Access** and run the `sudo chflags nouchg ...` command copied from the app; (2) if `Operation not permitted` persists, boot into **Recovery Mode → Utilities → Terminal**, temporarily run `csrutil disable`, reboot to desktop to run `sudo chflags nouchg /private/var/db/eligibilityd/* /private/var/db/os_eligibility/eligibility.plist` (or unlock offline with Data volume mounted in Recovery), then restore `csrutil enable --without kext` in Recovery and click **Recheck**.
- **Why can't Macs booted from an external SSD enable Apple Intelligence?**  
  Apple's system policy (`EXTERNAL_BOOT_DRIVE`) blocks Apple Intelligence and the ChatGPT Extension on external boot drives even on native US Macs (unrelated to `RegionSpoof.kext`). Boot from the Mac's **internal drive** for Apple Intelligence. All SIP-free features (Apple News, Global Maps, Spotlight & Weather, etc.) still work from external drives.
- **Does it alter my hardware serial number, void warranty, or break iOS apps on Mac?**  
  **Never touches your serial number.** Everything is pure software configuration and reversible via **`Restore` (`⌘0`)**, with zero impact on hardware warranty. All SIP-free features (Apple News, Global Maps, Spotlight & Weather, Private Relay, TV+, Any AI for Siri) have **zero impact on running iPhone/iPad apps on Mac**. Only `CH/A` Apple Intelligence unlock uses `csrutil enable --without kext` + Reduced Security (which pauses iOS/iPadOS apps while enabled; uninstall via `Restore` and switch back to Full Security + `csrutil enable` anytime).
- **Will locking overseas location affect my timezone or other apps?**  
  MacOverseas writes simulated `locationd` coordinates and locks `countryd`, and **does not directly change your timezone**. However, if **System Settings → General → Date & Time → Set time zone automatically using your current location** is on, macOS may follow the simulated location — turn that toggle off to keep your local timezone fixed. Only CoreLocation-based apps read the simulated location; revert anytime via **`Restore` (`⌘0`)**.
- **Will macOS updates break it? Should I disable automatic updates?**  
  No need to disable security updates long-term. Minor updates usually stay intact; before a major macOS or Beta upgrade, click **`Restore` (`⌘0`)** to cleanly revert location/`countryd` (and kext if installed), then re-apply after updating.
- **Why does Siri show the glowing border animation, or why do Apple Intelligence models stall at 13%?**  
  The edge-glow animation is the new Apple Intelligence Siri UI; enable the ChatGPT extension in **System Settings → Apple Intelligence & Siri** with a non-HK/CN OpenAI node to route complex queries. If model downloads stall at 13%, open **`Purity` (`⌘K`)** and copy the `DOMAIN-SUFFIX,cdn-apple.com,DIRECT` rule so static model assets download at full speed.

</details>

---

## Permissions, Risks, and Privacy

<details>
<summary>Click to expand: Admin paths modified, side effects, network endpoints, and redaction rules</summary>

### 1. When Is Admin Password Requested & What Paths Are Modified?

- **Launch & all diagnostics:** 100% read-only — **no admin password requested**.
- **Only when you explicitly click and confirm:**
  - **Apply Overseas Location / One-Click Restore:** Modifies `/var/db/locationd` and `/private/var/db/com.apple.countryd/countryCodeCache.plist` (automatically backed up to `/var/db/mac-location-preferences-probe/` before the first edit — do not delete).
  - **Any AI for Siri (macOS 27.3+ China Qwen track only, when explicitly enabled):** Installs or removes the SHA-256-verified local bridge helper under `/Library/Application Support/MacOverseas/QwenBridge/`, `/Library/LaunchDaemons/com.chuupiaye.macoverseas.qwenbridge.plist`, a per-machine local CA in System Keychain with critical X.509 `nameConstraints` (**strictly limited to 3 Qwen hostnames**; `ca.key` is zero-shredded immediately), and a dedicated `# MacOverseas-QwenBridge-BEGIN/END` block in `/etc/hosts`, plus a user-only `0600` local API key cache at `~/Library/Application Support/MacOverseas/qwenbridge-client.json` (all removed cleanly on uninstall — **no SIP changes**).
  - **China `CH/A` Region Unlock Install / Refresh / Uninstall:** Writes or removes `/Library/Extensions/RegionSpoof.kext`, `/Library/Application Support/MacOverseas/region-kext-load.sh`, and `/Library/LaunchDaemons/com.local.regionkext.plist`.
  - **Legacy Apple CDN `/etc/hosts` Cleanup:** Only removes marked entries written by older versions (v1.1.0+ never writes CDN entries to `/etc/hosts`).

### 2. Risks & Side Effects

- China Mainland (`CH/A`) Apple Intelligence unlocking requires **Reduced Security → Allow user management of kernel extensions** and `csrutil enable --without kext` in Recovery Mode. While enabled, **iOS / iPadOS apps cannot launch on Mac**. To restore stock security, uninstall via **`Restore` (`⌘0`)**, then switch back to **Full Security** in Startup Security Utility and run `csrutil enable`.
- Unlocking **Apple News, Global Maps, Spotlight & Weather, Private Relay, TV+ & Media, and Any AI for Siri** requires **no SIP changes and has none of the side effects above**.
- Cross-region access to online services may be affected by Apple's Terms of Service, regional policies, or server-side changes. Always keep a **Time Machine backup** before changing system settings or upgrading macOS / Betas. Provided for personal learning and cross-region development/testing.

### 3. Network Requests & Privacy

- Zero telemetry, zero analytics SDKs, zero ads; no personal information is collected or uploaded.
- During read-only diagnostics, MacOverseas sends read-only requests solely to: `api.github.com` / `github.com` (reachability & star count), public Apple probe hosts (`ls.apple.com`, `guzzoni.apple.com`, `gs-loc.apple.com`, `apple-relay.*`, `mask-api.icloud.com`, `updates.cdn-apple.com`), `cp4.cloudflare.com` (DNS-only Fake-IP check), `chatgpt.com/cdn-cgi/trace`, and `my.ippure.com` (falls back to `ipinfo.io` if unreachable) to compute egress purity.
- Only when you explicitly configure or enable **Any AI for Siri (Qwen Bridge)** do the configuration modal and local daemon connect to your chosen LLM API endpoint (OpenAI, Anthropic, Gemini, xAI, DeepSeek, or custom URL) for model discovery, connectivity tests, and chat/image forwarding, and perform direct UDP DNS lookups (system DNS or `223.5.5.5` / `119.29.29.29` / `1.1.1.1`) bypassing `/etc/hosts` when using transparent official Qwen `+86` OAuth passthrough (choosing **Instant Local Sign-In** sends zero auth data to Alibaba). API keys are stored strictly locally with `0600` permissions and are never written to diagnostic reports or logs.
- Full public IPs are compared strictly in memory, immediately masked to `a.b.*.*`, and discarded. Neither the UI, exported diagnostic reports, nor AI prompts ever contain full IPs, raw coordinates, passwords, API keys, or proxy subscription URLs (ASN/ISP/city are also hidden for `CN` or direct local broadband egress).
- **`Fix with AI` (`⇧⌘P`)** writes the redacted prompt locally to `~/Library/Caches/MacOverseas/ai-handoff-latest.md` with strict `0600` permissions (current user only). Only if you explicitly click a web AI target (ChatGPT / Claude / Gemini / Grok / Perplexity) is the redacted prompt passed via URL parameter.

</details>

---

## Build from Source

<details>
<summary>Click to expand: Local build, unit tests, Universal 2 packaging, and SHA-256 verification (macOS 13+)</summary>

Requires macOS 13+ and Xcode Command Line Tools. From the repository root:

```sh
bash build.sh                 # Runs all unit tests and builds a Universal 2 (arm64 + x86_64) .app
bash Tools/package.sh         # Builds Universal 2 DMG, ZIP, and SHA-256 checksums
```

After building, copy `dist/Mac解锁助手.app` into `/Applications` to run the latest `main` build directly (Finder displays `MacOverseas` when macOS is set to English).

To verify a downloaded Release artifact:

```sh
shasum -a 256 MacOverseas-1.3.1-macOS-Universal.dmg
```

</details>

---

## Feedback and Community

Found a bug, false positive, or compatibility issue? **GitHub Issues** (ideal for attaching reproduction steps and redacted diagnostic reports) and **X (`@xiaoyuboi`)** are the fastest channels for global users. Chinese-speaking users can also reach the author via QQ Channel or WeChat:

<table>
  <tr>
    <td align="center" width="34%">
      <b>Global Channels (Recommended)</b><br /><br />
      <a href="https://github.com/yushu-ing/MacOverseas/issues"><img src="https://img.shields.io/badge/GitHub-Open%20an%20Issue-2563EB?style=for-the-badge&logo=github&logoColor=white" alt="Open a GitHub Issue" /></a><br /><br />
      <a href="https://x.com/xiaoyuboi"><img src="https://img.shields.io/badge/Follow-@xiaoyuboi-111827?style=for-the-badge&logo=x&logoColor=white" alt="X @xiaoyuboi" /></a><br /><br />
      <sub>Bug reports · Diagnostics · Release updates</sub>
    </td>
    <td align="center" width="33%">
      <img src="assets/qr-qq-channel.png" alt="QQ Channel QR: XiaoyuBoi001" width="148" /><br />
      <b>QQ Channel (CN)</b><br />
      <sub>ID: <code>XiaoyuBoi001</code></sub>
    </td>
    <td align="center" width="33%">
      <img src="assets/qr-wechat.png" alt="WeChat Official Account QR" width="148" /><br />
      <b>WeChat Official Account (CN)</b><br />
      <sub>Tutorials &amp; updates</sub>
    </td>
  </tr>
</table>

---

## Credits & License

- Location, `countryd`, and safe rollback engine: **[chuupiAye/macgps](https://github.com/chuupiAye/macgps)** (MIT License)
- Bundled China Mainland (`CH/A`) Apple Intelligence region unlock component (`RegionSpoof.kext`, `install.sh`): **[SkyBlue997/enableMacosAI](https://github.com/SkyBlue997/enableMacosAI)** (Apache License 2.0 — full license and modification notices are included in `Vendor/enableMacosAI/LICENSE`, `Vendor/enableMacosAI/NOTICE.txt`, and inside the App Bundle)
- macOS 27.3+ Qwen extension SSE wire-protocol compatibility reference: **[SirilLM/siri-llm](https://github.com/SirilLM/siri-llm)** (MIT License — full attribution notice included in `Helper/NOTICE-QwenBridge.txt` and inside the App Bundle)

To prevent closed-source repackaging, resale, or bundling commercial proxies/relays, original code in this repository is licensed under the **[GNU General Public License v3.0 (GPL-3.0)](LICENSE)** (historical releases `v1.2.3` and earlier remain under MIT; any modified or redistributed derivatives must also be open-sourced under GPL-3.0 with attribution). The bundled third-party component `enableMacosAI` remains under its original [Apache-2.0 License](Vendor/enableMacosAI/LICENSE).
