> [!IMPORTANT]
> **Qwen ブリッジ（Siri で任意のモデルを使用）は現在パブリックベータ版です。** 不具合の報告は [Issue](https://github.com/yushu-ing/MacOverseas/issues) へ、コード修正の [PR](https://github.com/yushu-ing/MacOverseas/pulls) も歓迎します。スパム・低品質な PR はブロックします。

<div align="center">

<img src="assets/icon.png" alt="MacOverseas アプリアイコン" width="96" />

# MacOverseas（Mac解锁助手）

<p>
  <a href="README.md">简体中文</a> · <b>日本語</b> · <a href="README.en.md">English</a>
</p>

**Mac 向けのネイティブ Apple クロスリージョン診断＆海外機能アンロックランチャー。**  
<sub>Native macOS unlock tool to diagnose &amp; **unlock** Apple Intelligence, ChatGPT Extension, Siri Any-Model Bridge, Apple News, Global Maps &amp; iCloud+ Private Relay.</sub>

起動時はパスワード不要の読み取り専用診断 · クロスリージョン位置・地域コード解除エンジン内蔵 · ネイティブ Liquid Glass UI · 简体中文 / 日本語 / English 対応  
Apple シリコン（M シリーズ）＆ Intel Mac 両対応 · macOS 13 以降対応（macOS 26 以降は Liquid Glass を自動有効化）  
<sub>※ <b>Siri AI / Apple Intelligence</b>、<b>ChatGPT 拡張機能</b>および <b>Siri で任意モデル</b>は Apple のハードウェア要件により <b>Apple シリコン（M シリーズ）限定</b>です。Intel Mac では有効化できず、Apple News・海外版マップ等の SIP 不要なその他 5 機能のみ対応します。</sub>

<p>
  <img src="https://img.shields.io/badge/macOS-13%2B%20%7C%20Liquid%20Glass%2026%2B-111827?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Arch-Apple%20Silicon%20%26%20Intel-2563EB?style=flat-square" alt="Universal 2" />
  <img src="https://img.shields.io/badge/Version-v1.3.1-EA580C?style=flat-square" alt="Version v1.3.1" />
  <img src="https://img.shields.io/badge/Languages-%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87%20%7C%20%E6%97%A5%E6%9C%AC%E8%AA%9E%20%7C%20English-7C3AED?style=flat-square" alt="Languages 简体中文 | 日本語 | English" />
  <img src="https://img.shields.io/badge/License-GPL--3.0%20%2F%20Apache--2.0-16A34A?style=flat-square" alt="License GPL-3.0 / Apache-2.0" />
</p>

<p>
  <a href="https://github.com/yushu-ing/MacOverseas/releases/download/v1.3.1/MacOverseas-1.3.1-macOS-Universal.dmg"><img src="assets/btn-download-ja.png" alt="最新リリース v1.3.1 をダウンロード (Universal 2 DMG)" width="368" /></a>
</p>

<br />

[📦 全リリース / ZIP](https://github.com/yushu-ing/MacOverseas/releases) · [💬 フィードバック](#フィードバックお問い合わせ) · [✨ 8 つの対応シナリオ](#対応する-8-つの海外機能シナリオ) · [🚀 使い方](#使い方) · [🛡 権限とプライバシー](#権限の範囲リスクおよびプライバシー開示)

<p>
  <a href="https://yushu.ing"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/yushu.svg#dark" /><img
    src="assets/studio/yushu.svg" width="24%" height="76" alt="宇数工作室 · 公式サイト yushu.ing" /></picture></a><a href="assets/qr-wechat.png"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/wechat.svg#dark" /><img
    src="assets/studio/wechat.svg" width="19%" height="76" alt="WeChat · 小宇黑科技の QR コード" /></picture></a><a href="https://space.bilibili.com/82363089"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/bilibili.svg#dark" /><img
    src="assets/studio/bilibili.svg" width="19%" height="76" alt="Bilibili · 小宇Boi" /></picture></a><a href="https://x.com/xiaoyuboi"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/x.svg#dark" /><img
    src="assets/studio/x.svg" width="19%" height="76" alt="X · @xiaoyuboi" /></picture></a><a href="https://github.com/yushu-ing/.github/blob/main/profile/QQ.md"><picture><source
    media="(prefers-color-scheme: dark)" srcset="assets/studio/qq.svg#dark" /><img
    src="assets/studio/qq.svg" width="19%" height="76" alt="QQ · 番号をコピー、またはチャンネルに参加" /></picture></a>
</p>

<img src="assets/preview-home-ja.png" alt="MacOverseas メイン画面：すべて準備完了・ツールバー中/日切替と 8 つの海外 Apple 機能" width="760" />

</div>

## フィードバック・お問い合わせ

不具合の報告、誤検知のフィードバック、機能要望は **GitHub Issue**（再現手順や匿名化診断レポートの添付に最適）または **X（`@xiaoyuboi`）**、QQ チャンネル、WeChat 公式アカウントからお気軽にご連絡ください：

<table>
  <tr>
    <td align="center" width="33%">
      <img src="assets/qr-wechat.png" alt="WeChat 公式アカウント QR" width="148" /><br />
      <b>WeChat 公式アカウント</b><br />
      <sub>スキャンしてフォロー・メッセージ相談</sub>
    </td>
    <td align="center" width="33%">
      <img src="assets/qr-qq-channel.png" alt="QQ チャンネル QR：小宇黑科技" width="148" /><br />
      <b>QQ チャンネル</b><br />
      <sub>小宇黑科技 · ID <code>XiaoyuBoi001</code></sub>
    </td>
    <td align="center" width="34%">
      <b>オンライン窓口（推奨）</b><br /><br />
      <a href="https://github.com/yushu-ing/MacOverseas/issues"><img src="https://img.shields.io/badge/GitHub-Issue%20%E3%82%92%E6%8A%95%E7%A8%BF-2563EB?style=for-the-badge&logo=github&logoColor=white" alt="GitHub Issue を投稿" /></a><br /><br />
      <a href="https://x.com/xiaoyuboi"><img src="https://img.shields.io/badge/Follow-@xiaoyuboi-111827?style=for-the-badge&logo=x&logoColor=white" alt="X @xiaoyuboi" /></a><br /><br />
      <sub>バグ報告・要望追跡・最新情報</sub>
    </td>
  </tr>
</table>

> [!IMPORTANT]
> **初回起動時に「壊れているため開けません」または「開発元を検証できません」と表示された場合**  
> 本アプリは無料オープンソースで、Ad-hoc ローカル署名を採用しています（有料の Apple 公証未取得のため Gatekeeper にブロックされます）。**macOS 15 以降は右クリック「開く」だけでは解除できない**ため、以下のいずれかを初回のみ実行してください：
> - **方法 1（ターミナル 1 行・最速）**：アプリを「アプリケーション」フォルダへドラッグ後、以下を**そのままコピー＆ペースト**して実行（日本語 macOS の Finder 上では `MacOverseas` と表示されますが、実ファイル名に簡体字「解锁」を含むため手入力ではなくコピペ推奨）：
>   ```sh
>   xattr -dr com.apple.quarantine /Applications/Mac解锁助手.app
>   ```
> - **方法 2（システム設定）**：一度ダブルクリックして「完了」を押し、**システム設定 → プライバシーとセキュリティ** の最下部にある **「このまま開く」**（または **「許可」**）をクリックしてパスワード承認します。
> - **上書きアップデート時の注意**：旧版 `Mac外区伴侣.app` からの更新時は旧アプリを削除しても設定・バックアップは自動引き継ぎされます。デスクトップ AI 向け「自動 ⌘V 貼り付け」をお使いの場合、新バージョンへ更新後に **プライバシーとセキュリティ → アクセシビリティ** でチェックを外して再度オンにしてください。

---

## 画面プレビュー

<table>
  <tr>
    <td align="center" width="33%">
      <img src="assets/preview-purity.png" alt="ネットワーク清浄度 6 軸診断と 13% 停止対策" width="100%" /><br />
      <sub><b>ネットワーク清浄度 6 軸診断（⌘K）</b><br />出口一致 · リーク検知 · 13% 停止対策</sub>
    </td>
    <td align="center" width="33%">
      <img src="assets/preview-rollback.png" alt="安全な復元と macOS アップデート準備" width="100%" /><br />
      <sub><b>安全な復元・OS 更新準備（⌘0）</b><br />位置/国コード復元 · 地域コード拡張の削除</sub>
    </td>
    <td align="center" width="33%">
      <img src="assets/preview-macgps.png" alt="ツールバーの MacGPS 連携カード" width="100%" /><br />
      <sub><b>MacGPS 連携（⌘L）</b><br />地図で自由選択 · 同一バックアップを共有</sub>
    </td>
  </tr>
</table>

---

## 対応する 8 つの海外機能シナリオ

Apple News や海外版マップのために誤って SIP を無効化したり、Siri を壊しやすい旧式の `wloc` MITM 証明書に悩まされる必要はもうありません：

| シナリオ | システム要件 | 主な仕組み | SIP 無効化は？ |
|---|---|---|---|
| **Siri AI / Apple Intelligence** | **Apple シリコン限定（Intel 不可）** + **macOS 15.1+**（日本語 / 中国語は **15.4+**） | 中国本土版 `CH/A` は内蔵 `enableMacosAI` で `LL/A` 偽装 + 内蔵海外位置ロック + 海外 Apple Account + プロキシ TUN/PCC | 中国本土版のみ一部調整（海外版は不要） |
| **Siri ChatGPT 拡張機能** | **Apple シリコン限定（Intel 不可）** + **macOS 15.2+** | Apple Intelligence 前提 + OpenAI 対応地域ノード（香港・中国本土を回避）+ プロセス TUN 経由 | 同上 |
| **Siri で任意モデル** | **Apple シリコン限定** + **macOS 27.3+ 中国本土 Qwen トラック** | SIP 不要のローカルブリッジで macOS 27.3+ 中国版 Qwen 拡張を **Claude / DeepSeek / GPT / Gemini / 任意の OpenAI・Anthropic 互換モデル**へリアルタイム SSE 接続。**サインイン 2 モード対応**：中国の `+86` 電話番号不要の「ワンクリックローカル認証」と公式 Qwen 透過ログインの両方に対応（中国地域トラックが必要なため海外機能とのトレードオフあり・詳細は下の FAQ 参照） | **SIP 無効化不要** |
| **Apple News & News+** | macOS 13+ | 内蔵エンジンで米国位置＆地域へワンクリック切替（日本語/中国語 UI 維持）+ US/GB/CA/AU 出口検証 | **SIP 無効化不要** |
| **海外版 Apple マップ & 3D** | macOS 13+ | 内蔵エンジンでサンフランシスコへ切替し海外サーバー・3D 建築・Look Around・海外乗換を有効化（高徳ロゴ除去） | **SIP 無効化不要** |
| **Spotlight 検索 & 海外天気** | macOS 13+ | システム地域と `countryd` を海外へ切替 + `*.smoot.apple.com` を海外プロキシ経由 | **SIP 無効化不要** |
| **iCloud+ プライベートリレー** | macOS 13+ | 非中国本土（非 GCBD）の海外 iCloud+ メインアカウント + `mask.icloud.com` / `*.apple-dns.net` 通過 | **SIP 無効化不要** |
| **TV+ / ブック / Podcast / Music** | macOS 13+ | 「メディアと購入」のみ海外 Apple Account へ切替（メイン iCloud は維持・90 日制限に注意） | **SIP 無効化不要** |

- **ヘッダー操作 — `安全な復元（⌘0）`**：macOS / Beta 更新前に位置設定・国コード・マップキャッシュ・Qwen ブリッジ・地域コード拡張をワンクリック復元（SIP 不要）。

> [!TIP]
> **[MacGPS（Mac 位置情報ツール）](https://github.com/chuupiAye/macgps) との相互連携**：日常の海外機能診断とワンクリック有効化は **MacOverseas** で完結。地図上で自由に座標を指定したい場合や、中国本土・香港/マカオ/台湾の GCJ-02 補正、高徳 / Apple / Google マップ共有リンクの解析が必要なときは、ツールバーの **「MacGPS 位置」**（`⌘L`）からいつでも連携できます。両アプリは `/var/db/mac-location-preferences-probe/` の同一オリジナルバックアップを共有します。

---

## 使い方

1. 上部の青いボタンから最新版の `MacOverseas-1.3.1-macOS-Universal.dmg` をダウンロード（または **[Releases](https://github.com/yushu-ing/MacOverseas/releases)** から `.zip` と SHA-256 チェックサムを取得）し、**`Mac解锁助手.app`** を「アプリケーション」へドラッグします。
2. 上部の Gatekeeper 案内に従って起動すると、**パスワード不要で自動的に読み取り専用診断を実行**し、端末の地域コード（中国本土版 `CH/A` / 偽装済み / 海外版）、OS 要件、ネットワーク清浄度、8 機能の準備状況を一目で表示します。
3. **言語切り替え（日本語 / English / 简体中文）**：macOS のシステム言語へ自動追従します（非中国語・非日本語環境では English を既定表示）。ツールバー右上の言語カプセル（**`日本語` / `EN` / `中文`**）を**左クリックするだけ**で再起動不要で即座に切り替えられます（右クリック、または **「その他 (`…`)」／メニューバー「操作」** から「システムに従う」へ戻すことも可能です）。
4. **Apple News / 海外版マップ / Spotlight & 天気のみを有効化**：**SIP 無効化不要**。該当タイルをクリックしてワンクリック海外位置設定を実行するだけです。
5. **中国本土版 `CH/A` で Apple Intelligence / ChatGPT 拡張を有効化（Apple シリコン M シリーズ限定・Intel 不可）**：「Apple Intelligence」タイルを開き、内蔵の 3 ステップリカバリガイドでサードパーティ製カーネル拡張のみを許可（`csrutil enable --without kext`・SIP 全無効化ではない）してからアプリ内の **「地域コード解除をインストール」** を実行します。プロキシ設定が分かりにくい場合は、いつでも `⇧⌘P` の **「AI におまかせ」** で匿名化診断を PC 上の AI アシスタントへ渡して自動化できます。

---

## 主な特長

- **読み取り専用診断 + 6 軸ネットワーク清浄度 + 13% 停止対策**：Apple シリコン（Rosetta 含む）・macOS バージョン＆Beta・ハードウェア地域コード 3 状態・`eligibilityd`（`GREYMATTER` / `AMERICIUM`、macOS 15.4+ 日本語・中国語対応）・`countryd` ロック・旧 `wloc` HTTPS MITM 傍受を自動検出。ツールバーの **「清浄度」** バッジ（`⌘K`）で `0〜100` 点スコアを算出し、`updates.cdn-apple.com` が低速プロキシ経由になってモデル取得が 13% で止まる問題を検知、`DOMAIN-SUFFIX,cdn-apple.com,DIRECT` ルールをワンクリックコピーできます。
- **日本語 / English / 简体中文 ネイティブ UI ＆ 多言語 AI 連携（`⇧⌘P`）**：システム言語への自動追従に加え、ツールバーの独立言語カプセル（`日本語` / `EN` / `中文`）からワンクリックで即時切替（右クリックまたは「その他 (`…`)」でシステム言語連動メニュー表示）。ホームは 8 つのネイティブ大アイコンタイルで構成され、完了済みステップを自動折りたたみして次の行動に集中できます。Antigravity、ChatGPT、Claude、T3 Code、Cursor、DeepSeek、Kimi、MiniMax などのローカル AI や Web AI を自動認識し、各言語の匿名化プロンプトを自動入力（または任意で自動 ⌘V、**自動送信は一切しません**）。
- **高セキュリティな特権実行エンジン**：内蔵ロケーションヘルパーと `enableMacosAI` 関連 7 ファイルはビルド時に SHA-256 ダイジェストを固定し、特権昇格の前後で二重検証＆シンボリックリンク拒否を実施。起動ロードスクリプトは root 専用の `/Library/Application Support/MacOverseas/` へ配置し、`/usr/local/bin` 経由の権限昇格リスクを排除しています。

---

## よくある質問（FAQ）

<details>
<summary>クリックして展開：よくあるトラブル・技術解説（中国電話番号なしでの Qwen 認証 / 海外版 ChatGPT 直接置換の技術課題とコントリビューター募集 / Apple News の Feed Unavailable / ChatGPT サインイン失敗 / 日本版 Mac の安全性と常駐 / 「詳細…」が表示されない / 旧ロック uchg 解除失敗 / 外付け起動ディスク / シリアル・保証 / タイムゾーン / OS 更新）</summary>

- **中国の `+86` 電話番号がなくても「Siri で任意モデル」を使えますか？海外版 Mac での暫定手順は？**  
  - **2 モード対応サインイン**：SIP 不要の Qwen ブリッジ起動中にシステム設定で「Qwen にサインイン」を押すと、ローカル選択画面が表示されます。**中国の電話番号がない方（海外ユーザー含む）**は **「電話番号不要・ワンクリックローカル認証」** を選ぶだけでローカル完結（Alibaba への送信ゼロ）で認証完了します。**中国の電話番号をお持ちの方**は下の **「公式 Qwen でサインイン」** から従来の透過ログインも利用できます。
  - **海外版 Mac（`J/A`・`LL/A` 等）での SIP 不要な暫定手順（macOS 27.3+）**：macOS 27.3 の `OSEligibility`（`ChinaPolicy`）仕様上、`countryd` を `CN` にロックし「メディアと購入」の請求地域を `CN`（またはサインアウト状態）にして再起動すると Qwen トラックへ移行でき（英語システム `en-US` 等は公式ホワイトリスト対応）、上記の電話番号不要ローカル認証で任意モデルを利用可能です。**注意点**：中国トラック滞在中は Apple News・海外版マップ・純正 ChatGPT が利用できなくなり、海外 App Store へ再ログインすると海外トラックへ戻ります。
- **なぜ海外版 Mac の純正 ChatGPT 拡張を SIP 無効化なしで直接 Claude / DeepSeek に置き換えられないのですか？（「SIP＋AMFI 両無効化」研究メモ＆開発者募集）**  
  - **技術的原因**：macOS 27.3 の `Anvil.framework` と Apple 署名済み `NSPConfiguration` を読み取り専用で解析した結果、中国版 Qwen（`prod-yabuli.qianwen.com`）は `set_usesNWLoader(false)` の通常 HTTPS 通信であるため SIP 不要でブリッジ可能ですが、海外版 ChatGPT 拡張は `set_usesNWLoader(true)` を強制し、`api.chatgpt.com` / `auth.openai.com` / `api.openai.com` を **Cloudflare の OHTTP エンドツーエンド暗号化ゲートウェイ（`oai-gateway.cloudflare.com`）** へ固定ルーティングしています。通信がプロセスを出る前に HPKE 暗号化されて `apple-relay` 経由となるため、`/etc/hosts` やローカル CA では傍受できず、`Anvil` 内部の `Overrides` も `isInternalInstall`（Apple 社内ビルド専用）でロックされています。
  - **「SIP + AMFI 両無効化」アプローチと本アプリに実装しない理由**：現時点で海外純正 ChatGPT 拡張自体を直接書き換える既知の手法は、リカバリモードで **SIP 無効化（`csrutil disable`）と AMFI 無効化（`nvram boot-args="amfi_get_out_of_my_way=1"`）の両方**を行い、`BlackPowderInferenceExtension` へランタイム注入して OHTTP 回避・URL 書き換えを行う方式のみです。しかし AMFI を無効化するとデバイス完全性検証（`deviceIsInsecure`）に失敗して **Apple Intelligence の Private Cloud Compute（PCC）が動作不能になり、OS 全体の安全性も大きく損なわれる**ため、MacOverseas では意図的に実装・推奨していません。
  - **世界中の開発者・研究者の皆様へ**：macOS 27.3 の `GenerativePartnerService` はすでにマルチプロバイダー構成（`ExternalProviderService`）へ移行しつつあります。AMFI や PCC を壊さずに海外版 Siri のモデルを自由に切り替えられるクリーンな解法を一緒に見つけたい方は、ぜひ **[GitHub Issues](https://github.com/yushu-ing/MacOverseas/issues)** や PR で知見を共有・共同開発していただけると嬉しいです！

- **Apple News アプリは開けるのに「Feed Unavailable（There may be a problem with the server or network）」と表示される場合は？**  
  「現在の地域では利用できません」が出ずにアプリが開く時点で地域解除自体は成功しており、記事フィード取得用の CloudKit ゲートウェイ（`com.apple.news.public`）や一部 News API が振り分けルールから漏れているケースが大半です。次の順で確認してください：① 一時的にプロキシを **「Global ＋ US / GB / CA / AU ノード」** へ切り替え、**`⌘Q` で News を完全終了して開き直し**、ルール漏れかノード側かを切り分ける；② ルールモード（Clash / Surge / Shadowrocket / OpenWrt PassWall 等）で **`DOMAIN,gateway.icloud.com`**（単一ドメイン完全一致のため `*.icloud.com.cn` や iCloud 写真／Drive 大容量通信には影響しません）・**`ls.apple.com`**・**`news-edge.apple.com`**・**`news-todayconfig-edge.apple.com`**・**`news-client.apple.com`**・**`news-client-search.apple.com`**・**`news-events.apple.com`**・**`news-sports-events.apple.com`**・**`news-assets.apple.com`**・**`news.apple.com`**・**`apple.news`** をすべての `Apple DIRECT` / `geosite:apple-cn` / `GEOIP,CN` より先頭へ配置；③ iCloud が中国区（`iCloud=CN`）で App Store のみ米国アカウントの場合は **Today** と **News+** を分けて確認（有料の **News+** は US/GB/CA/AU サブスクが必要。**システム設定 → Apple Account → iCloud** で News 同期をオフにすると CN CloudKit 干渉を避けられます）；④ 改善しない場合は News 終了後に `~/Library/Containers/com.apple.news/Data/Library/Caches/` を削除するか、より清浄度の高い米国ノードへ変更してください。
- **システム設定の「ChatGPT 拡張」でブラウザログイン成功後に「サインインできません（アカウントへのサインイン時に問題が発生しました）」と出る場合は？**  
  ブラウザはシステム HTTP プロキシ経由で通っても、システム設定へ戻った後の OAuth トークン交換はバックグラウンドの拡張プロセスが行うため、通常のシステムプロキシを経由しません。次の順でお試しください：① プロキシで低リスクな **米国／日本／シンガポール** ノードを選び、一時的に **「Global ＋ TUN／拡張モード」** にする（香港・中国本土は不可）；② 一時的にデフォルトブラウザを **Safari** にし、**iCloud プライベートリレー**や旧 Apple MITM をオフにする；③ **`⌘Q` でシステム設定を完全終了**して開き直し再度サインイン（失敗が続く場合はツールバーの **「清浄度（`⌘K`）」** で出口一致・リスクスコアを確認。連携完了後はルールモードに戻せます）；④ アカウント連携なしでも「ChatGPT を使用」オンの匿名モード自体はそのまま利用可能です。
- **日本版などの非中国本土 Mac でもカーネル拡張（kext）の導入・SIP 緩和・管理者権限での常駐は発生しますか？**  
  **一切発生しません。** 起動およびすべての診断は完全な読み取り専用・パスワード不要で、バックグラウンド常駐プロセスも登録しません。`RegionSpoof.kext` と `csrutil enable --without kext` は **中国本土版（`CH/A`）で Apple Intelligence 制限を解除するときだけ** 明示的なユーザー操作とパスワード承認で導入されます。日本版 Mac では SIP や kext に一切触れず、Apple News／Spotlight 用の地域切替もパスワード不要で完結します。日本版 Mac で米国 Apple News 等のクロスリージョン機能が不要であれば導入自体が不要です。Ad-hoc 署名が気になる場合は公開ソースをご確認のうえ `bash build.sh` でローカルビルドも可能です。
- **「プライバシーとセキュリティ」に「一部のシステムソフトウェアを使用するには注意が必要です → 詳細…」や「許可」が表示されない場合は？**  
  macOS 15 以降では従来の単一「許可」ボタンではなく **「一部のシステムソフトウェアを使用するには注意が必要です → 詳細…」** と表示されます。見当たらない場合は次を確認してください：① 先にアプリ内で **「地域コード解除をインストール」** を実行していること（`kmutil load` 実行前は表示されません）；② すでに「システム設定」を開いていた場合は **`⌘Q` で完全終了して開き直す**こと；③ リカバリモードの順序が逆でないこと（先に「起動セキュリティユーティリティ」でサードパーティ製カーネル拡張を許可し、**その後**にターミナルで `csrutil enable --without kext` を実行して再起動）；④ すでに一度許可済みなら行は消えるため、そのまま Mac を再起動してください（初回 AuxKC 構築時は自動で 2 回再起動する場合があります）。
- **「ロック解除して資格を更新」で `解除 uchg 锁失败` やターミナルで `Operation not permitted` が出る場合は？**  
  旧式の `eligibility.plist` 改変スクリプトを使った Mac では、`/private/var/db/eligibilityd/*` や `/private/var/db/os_eligibility/eligibility.plist` に `uchg` ロックが残ることがあります。推奨の `csrutil enable --without kext` では macOS の **SIP ファイルシステム保護が有効のまま**のため、通常起動時の `chflags nouchg` がシステムポリシーで拒否される場合があります（`Operation not permitted`）。次の順で解除してください：① **システム設定 → プライバシーとセキュリティ → フルディスクアクセス** で「ターミナル」を許可し、アプリからコピーした `sudo chflags nouchg ...` を実行；② それでも `Operation not permitted` が出る場合は **リカバリモード → ユーティリティ → ターミナル** で一時的に `csrutil disable` を実行し、通常起動後に `sudo chflags nouchg /private/var/db/eligibilityd/* /private/var/db/os_eligibility/eligibility.plist` で解除してから、リカバリモードで `csrutil enable --without kext` に戻して再診断してください。
- **外付け SSD から起動した Mac で Apple Intelligence を有効化できますか？**  
  Apple の公式仕様により、外付け起動ディスクでは Apple Intelligence および Siri ChatGPT 拡張がブロックされます（`EXTERNAL_BOOT_DRIVE`・純正海外版 Mac でも同様で kext とは無関係）。Mac の**内蔵ディスク**から起動してお試しください。なお Apple News・海外版マップ・Spotlight などの SIP 不要な機能は外付け起動ディスクでも利用可能です。
- **シリアル番号の変更や保証への影響、Mac 上の iOS アプリとの競合はありますか？**  
  **シリアル番号は一切変更しません**。すべてソフトウェア層の設定で **「安全な復元（`⌘0`）」** から元に戻せるため、ハードウェア保証への影響はありません。Apple News・海外版マップ・Spotlight/天気・プライベートリレー・TV+・Siri で任意モデルなど **SIP 不要な機能は iOS/iPadOS アプリにも影響しません**。中国本土版 `CH/A` で Apple Intelligence を解除する場合のみ `csrutil enable --without kext`＋低セキュリティが必要となり、有効中は Mac 上で iOS/iPadOS アプリが起動不可になります（いつでもアンインストール後にリカバリモードで完全セキュリティ＋`csrutil enable` へ戻せます）。
- **海外ロケーション適用で他アプリやタイムゾーンに影響しますか？**  
  本アプリは `locationd` のシミュレーション座標と `countryd` の国コードのみを変更し、**タイムゾーン自体は書き換えません**。ただし **システム設定 → 一般 → 日付と時刻 → 現在の位置情報を使って時間帯を自動的に設定** がオンの場合は模擬座標に追従して米国時間へ切り替わることがあるため、オフにして手動固定することをおすすめします。CoreLocation を参照するアプリ（天気の現在地・Web 位置情報など）のみ模擬位置が反映され、不要時は **「安全な復元（`⌘0`）」** でいつでも戻せます。
- **macOS アップデートでリセットされますか？自動アップデートを切るべきですか？**  
  セキュリティアップデートを長期的に無効化する必要はありません。通常のマイナー更新は多くの場合そのまま維持されますが、大型 OS 更新や Beta 更新の前には **「安全な復元（`⌘0`）」** で位置・国コードを戻し、更新後に再適用／再更新すると安全です。

</details>

---

## 権限の範囲・リスクおよびプライバシー開示

<details>
<summary>クリックして展開：管理者権限の変更箇所、副作用、外部通信と匿名化ルール</summary>

### 1. 管理者権限を要求する操作と変更パス

- **通常の起動とすべての診断**：完全な読み取り専用であり、**管理者パスワードは不要**です。
- **ユーザーが明示的にボタンを押して承認したときのみ**、システムのパスワードダイアログが表示されます：
  - **海外位置の適用 / ワンクリック復元**：`/var/db/locationd` の位置設定と `/private/var/db/com.apple.countryd/countryCodeCache.plist` を変更します（初回変更前に `/var/db/mac-location-preferences-probe/` へ自動バックアップされます。手動削除しないでください）。
  - **Siri で任意モデル（macOS 27.3+ Qwen ブリッジ・明示的に有効化した場合のみ）**：SHA-256 検証済みの `/Library/Application Support/MacOverseas/QwenBridge/`、`/Library/LaunchDaemons/com.chuupiaye.macoverseas.qwenbridge.plist`、システムキーチェーンの端末固有 CA（`nameConstraints = critical` で **Qwen 3 ドメインのみに厳格限定**し、リーフ証明書発行後に `ca.key` を即時破棄）、および `/etc/hosts` 内の専用 `# MacOverseas-QwenBridge-BEGIN/END` ブロックを配置／削除します。API キーはユーザー専用の `0600` キャッシュ `~/Library/Application Support/MacOverseas/qwenbridge-client.json` に保存され、アンインストール時に完全削除されます（**SIP 無効化不要**）。
  - **地域コード解除の導入 / 更新 / アンインストール**：`/Library/Extensions/RegionSpoof.kext`、`/Library/Application Support/MacOverseas/region-kext-load.sh`、`/Library/LaunchDaemons/com.local.regionkext.plist` を配置または削除します。
  - **旧 Apple CDN 一時 hosts の復元**：`/etc/hosts` に残っている旧バージョン由来のマーク付き行のみを削除します（v1.1.0 以降は `/etc/hosts` へ新規書き込みしません）。

### 2. リスクと副作用について

- 中国本土版 `CH/A` で Apple Intelligence を有効化するには、リカバリモードで「低セキュリティ → サードパーティ製カーネル機能拡張を許可」と `csrutil enable --without kext` の実行が必要です。有効中は **Mac 上で iPhone / iPad 用 iOS アプリを実行できなくなります**。最高セキュリティへ戻す場合は、「安全な復元」（`⌘0`）で拡張をアンインストール後、リカバリモードの「起動セキュリティユーティリティ」で「完全なセキュリティ」へ戻し `csrutil enable` を実行してください。
- Apple News、海外版マップ、Spotlight・天気、プライベートリレー、TV+・メディアおよび Siri で任意モデルのみの有効化では **SIP 無効化不要であり、上記副作用は一切ありません**。
- オンラインサービスの地域別提供条件は Apple の利用規約やサーバー側ポリシーの変更に影響を受ける可能性があります。システム設定変更や macOS / Beta アップデート前には **Time Machine バックアップ** を推奨します。本ソフトウェアは個人学習およびクロスリージョン開発検証を目的としています。

### 3. 外部通信とプライバシーについて

- 本アプリは分析 SDK や広告 SDK を一切含まず、個人情報を収集・送信しません。
- 診断時には以下の公開エンドポイントへ必要な読み取り専用リクエストのみを送信します：`api.github.com` / `github.com`（到達性・Star 数確認）、Apple 公開プローブ（`ls.apple.com`、`guzzoni.apple.com`、`gs-loc.apple.com`、`apple-relay.*`、`mask-api.icloud.com`、`updates.cdn-apple.com`）、`cp4.cloudflare.com`（Fake-IP 判定用の DNS 解決のみ）、`chatgpt.com/cdn-cgi/trace`、および清浄度評価用の `my.ippure.com`（到達不可時は `ipinfo.io` へ自動フォールバック）。
- ユーザーが **「Siri で任意モデル（Qwen ブリッジ）」** を明示的に設定・有効化した場合のみ、ローカルデーモンと設定モーダルが指定の LLM API エンドポイント（OpenAI / Anthropic / Gemini / xAI / DeepSeek またはカスタム URL）へモデル一覧取得・接続テスト・会話転送を行い、公式 Qwen `+86` 透過サインイン時のみシステム DNS または公開 DNS（`223.5.5.5` / `119.29.29.29` / `1.1.1.1`）で `/etc/hosts` を回避します（「電話番号不要のローカル認証」では認証データをアリババ側へ一切送信しません）。API キーは端末内 `0600` でのみ保存され、診断レポートやログへは一切出力されません。
- グローバル IP の完全な値はメモリ上で出口比較した直後に `a.b.*.*` へマスクして破棄され、画面表示・診断レポート・AI プロンプトのいずれにも実 IP・正確な緯度経度・パスワード・API キー・購読 URL は含まれません（出口が `CN` またはプロキシなしのローカル直結回線の場合は都市・ISP・ASN も自動的に非表示にします）。
- 「AI におまかせ」利用時は、匿名化済みプロンプトを本ユーザーのみ読み取り可能な `~/Library/Caches/MacOverseas/ai-handoff-latest.md`（権限 `0600`）へ保存します。Web 版 AI（ChatGPT / Claude / Grok / Perplexity 等）を明示的にクリックした場合のみ、匿名化済みプロンプトが URL パラメータ経由で渡されます。

</details>

---

## ソースからのビルド

<details>
<summary>クリックして展開：ローカルビルド、単体テスト、Universal 2 パッケージングと SHA-256 検証（macOS 13+）</summary>

macOS と Xcode Command Line Tools が必要です。リポジトリルートで以下を実行してください：

```sh
bash build.sh                 # 全単体テストを実行し Universal 2（arm64 + x86_64）App をビルド
bash Tools/package.sh         # Universal 2 DMG・ZIP および SHA-256 チェックサムを生成
```

ビルド後、`dist/Mac解锁助手.app` を `/Applications` へコピーすれば、最新 `main` の日本語 UI をすぐにご利用いただけます。

リリース配布物の整合性は以下のコマンドで検証できます：

```sh
shasum -a 256 MacOverseas-1.3.1-macOS-Universal.dmg
```

</details>

---

## 謝辞とライセンス

- 位置情報・国コード制御および安全復元エンジン：**[chuupiAye/macgps](https://github.com/chuupiAye/macgps)**（MIT License）
- 中国本土モデル向け Apple Intelligence 地域コード解除コンポーネント（`RegionSpoof.kext`、`install.sh`）：**[SkyBlue997/enableMacosAI](https://github.com/SkyBlue997/enableMacosAI)**（Apache License 2.0・完全なライセンスおよび改変通知は `Vendor/enableMacosAI/LICENSE`、`Vendor/enableMacosAI/NOTICE.txt` および App Bundle 内に同梱）
- macOS 27.3+ Qwen 拡張 SSE ワイヤープロトコル互換性参考：**[SirilLM/siri-llm](https://github.com/SirilLM/siri-llm)**（MIT License・完全な帰属表示は `Helper/NOTICE-QwenBridge.txt` および App Bundle 内に同梱）

第三者によるクローズドソースでの再配布・転売や商用プロキシ／中継サービスの無断組み込みを防ぐため、本リポジトリのオリジナルコードは **[GNU General Public License v3.0 (GPL-3.0)](LICENSE)** の下で公開されています（旧版 `v1.2.3` 以前は従来の MIT のまま維持；改変・再配布時は GPL-3.0 でのソース公開と著作権表示の保持が必要です）。同梱のサードパーティコンポーネント `enableMacosAI` には元の [Apache-2.0 License](Vendor/enableMacosAI/LICENSE) が適用されます。
