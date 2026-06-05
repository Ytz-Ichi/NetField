# NetField 要件定義書

> 個人用 iOS ネットワーク計測・可視化アプリ / SwiftUI / iOS 17+
> 本書は実装担当 LLM が「迷わず初期実装に着手できる」ことを目的とした詳細要件書である。
> まだコードは書かない。本書はそのための仕様書である。

---

## 0. 本書の読み方（実装 LLM 向けサマリ）

- ターゲットは **iOS 17 以降 / SwiftUI / Swift Concurrency**。
- App Store 公開はしない。**Apple Developer Program で自分の iPhone に入れて使う個人アプリ**。
- iOS の **公開 API で取得できない情報は実装しない**。取れないものを無理に取らない。
- **nil・権限拒否・シミュレータ・取得不可は「クラッシュしない通常系」**として扱う（→ 第 9 章「グレースフルデグラデーション」が最重要）。
- 5G は **断言しない**。`CTRadioAccessTechnologyNR` ですら "5G NR / possibly SA" 止まり。**"5G SA" という確定表示は禁止**。
- 迷ったら「取得不可（Unavailable）として穏当に表示」を選ぶ。クラッシュ・例外より Unavailable 表示が常に正しい。

---

## 1. プロジェクト概要

### 1.1 アプリ名

**NetField**

### 1.2 目的

Android の analiti / Network Cell Info のようなネットワーク確認アプリを参考にしつつ、**iOS の公開 API 制約に合わせた**ネットワーク計測・可視化アプリを作る。現在の接続状態・セルラー無線方式・回線速度・遅延・LAN 上の応答ホストを、ユーザー自身が手元の iPhone で確認・記録・エクスポートできることを狙う。

### 1.3 ターゲット環境

| 項目 | 値 |
| --- | --- |
| 配布形態 | 個人用（Developer Program で実機インストール、App Store 非公開） |
| 最低 OS | iOS 17.0 |
| 言語 | Swift（最新安定版） |
| UI | SwiftUI（`TabView` ベース） |
| 非同期 | Swift Concurrency（`async/await` / `actor` / `TaskGroup`） |
| 永続化 | SwiftData（iOS 17+ の `@Model`） |
| 状態管理 | `@Observable` マクロ（Observation フレームワーク） |
| 共有 | `ShareLink`（SwiftUI 標準） |

### 1.4 使用フレームワーク（用途を厳密に固定する）

| フレームワーク | 用途 | 注意 |
| --- | --- | --- |
| **Network.framework** | `NWPathMonitor` による接続状態監視、`NWConnection` による LAN スキャンの TCP 接続 | 中核。権限不要（LAN スキャンの初回アクセスでのみローカルネットワーク許諾） |
| **CoreTelephony** | `CTTelephonyNetworkInfo` による無線方式・サービス識別子・（best-effort で）キャリア情報 | `CTCarrier` 系は iOS 16+ で非推奨。詳細は 5.2 / 第 9 章 |
| **NetworkExtension** | **`NEHotspotNetwork.fetchCurrent(completionHandler:)` のみ**（現在接続中 Wi-Fi の SSID/BSSID 取得） | **パケットトンネル / VPN プロバイダ / `NEHotspotHelper` は使わない**。それらは Apple 個別承認エンタイトルメントが必要で、個人プロビジョニングでは壁に当たる |
| Foundation（URLSession） | スピードテストのダウンロード、Latency 計測（`URLSessionTaskMetrics`） | 公開 API のみ |
| SystemConfiguration（任意・代替） | `CNCopyCurrentNetworkInfo`（Wi-Fi 情報の代替経路） | `NEHotspotNetwork.fetchCurrent` を主、これを代替として扱う |
| SwiftData | 計測履歴の永続化 | |

> **重要（NetworkExtension のスコープ固定）**: NetField で NetworkExtension に触れるのは Wi-Fi 情報取得の 1 点のみ。VPN / パケットトンネル / Hotspot Helper の足場（App Extension ターゲット等）を一切作らないこと。

### 1.5 アーキテクチャ方針

- **MVVM**。View は SwiftUI、状態は `@Observable` な ViewModel（または直接 Service）。
- **Service 層は計測・OS API アクセスを担う**。可能な範囲で `actor` 化し、スレッド安全と並行性を担保する。
- View ↔ ViewModel ↔ Service の単方向データフロー。Service が値型の Snapshot/Result を返し、ViewModel が UI 状態に変換する。
- すべての OS API 呼び出しは **「成功 / 取得不可 / 権限待ち / 計測中」** の状態を持つ（第 9 章）。

### 1.6 推奨ディレクトリ構成

```
NetField/
├── App/
│   └── NetFieldApp.swift            // @main, SwiftData ModelContainer 構築, TabView ルート
├── Models/
│   ├── ConnectivitySnapshot.swift   // Dashboard 用の値型
│   ├── CellularInfo.swift           // Cellular サービス集合の値型
│   ├── SpeedTestResult.swift
│   ├── LatencyResult.swift
│   ├── LANHost.swift
│   ├── MeasurementRecord.swift      // @Model（SwiftData 永続化）
│   └── Enums.swift                  // InterfaceKind, RadioAccessTech, LoadState など
├── Services/
│   ├── PathMonitorService.swift
│   ├── CellularInfoService.swift
│   ├── WiFiInfoService.swift
│   ├── SpeedTestService.swift
│   ├── LatencyService.swift
│   ├── LANScanService.swift
│   └── ExportService.swift
├── ViewModels/
│   └── (画面ごとに @Observable)
├── Views/
│   ├── DashboardView.swift
│   ├── CellularView.swift
│   ├── SpeedView.swift
│   ├── LatencyView.swift
│   ├── LANView.swift
│   ├── HistoryView.swift
│   ├── SettingsView.swift
│   └── Components/                  // 共通カード, StatusBadge, LoadStateView 等
├── Utilities/
│   ├── InterfaceAddress.swift       // getifaddrs ラッパ（ローカル IP / VPN 判定）
│   └── Formatters.swift             // Mbps, ms, バイト, 日時整形
└── Resources/
    └── Info.plist
```

---

## 2. 非目標 / 非対応項目

### 2.1 非目標（やらないこと）

- App Store 公開・審査対応。
- 複数ユーザー / アカウント / クラウド同期。
- バックグラウンド常時計測・通知・常駐モニタリング（MVP では前面・ユーザー操作起点のみ）。
- VPN プロバイダ機能、パケットトンネル、トラフィック制御。
- 他者端末・他者ネットワークの調査（自分の端末・自分が接続している LAN のみ）。

### 2.2 技術的に非対応（iOS 公開 API で取得不可 — 実装しない）

以下は **公開 API では取得できない**（私的フレームワークや無線ベースバンド直アクセスが必要で、個人プロビジョニング・公開 API の範囲外）。実装担当はこれらを探し回らないこと。UI 上にも出さない。

| 非対応項目 | 理由（なぜ実装しないか） |
| --- | --- |
| バンド番号（Band） | 公開 API なし。ベースバンド情報は非公開 |
| NR-ARFCN / EARFCN（チャネル番号） | 公開 API なし |
| PCI（Physical Cell ID） | 公開 API なし |
| RSRP / RSRQ / SINR / RSSI（電波強度・品質） | 公開 API なし（iOS はセルラー信号強度を公開していない） |
| Cell ID / TAC / LAC（セル識別） | 公開 API なし |
| 周辺 Wi-Fi スキャン（近隣 AP の一覧） | 公開 API なし。取得できるのは「現在接続中」の 1 件のみ |
| 5G SA の確定判定 | API が SA/NSA を確定区別しない。`NR` でも "possibly SA" まで |

### 2.3 MVP では後回し（将来検討）

- Upload 速度測定（Download を先に実装。Upload は後回し可）。
- ICMP Ping（raw socket が必要。MVP 必須にしない）。
- バックグラウンド計測・自動定期計測。
- グラフ・時系列可視化（履歴は一覧表示で足りる）。

---

## 3. 共通仕様

### 3.1 画面構成（TabView）

ルートは `TabView`。タブは以下 7 つ。

1. **Dashboard**（接続状態の総覧）
2. **Cellular**（セルラー詳細）
3. **Speed**（速度測定）
4. **Latency**（遅延測定）
5. **LAN**（ローカルネットワークスキャン）
6. **History**（履歴）
7. **Settings**（設定・権限ガイド・エクスポート入口）

### 3.2 共通 UI コンポーネント

- **情報カード（Card）**: ラベル + 値 + 補助テキスト。値が取得不可なら "Unavailable"、権限待ちなら誘導文。
- **StatusBadge**: Online/Offline、接続種別などを色付きバッジで表示。
- **LoadStateView**: `LoadState`（後述）を受け取り、`.loading` はスピナー、`.unavailable` は説明文、`.failed` は再試行ボタンを出す共通ビュー。
- **MeasureButton**: 計測系（Speed / Latency / LAN）の開始・キャンセルボタン。実行中はキャンセル可能。

### 3.3 値の状態モデル `LoadState`

すべての取得値は次のいずれかの状態を取り得る（第 9 章と対応）。

```
enum LoadState<Value> {
    case idle              // 未計測（ユーザー操作待ち）
    case loading           // 計測 / 取得中
    case success(Value)    // 取得成功
    case unavailable(reason: String)  // API が nil / シミュレータ / 非対応
    case permissionNeeded(action: String)  // 権限拒否・未許可。誘導文を持つ
    case failed(message: String)       // 計測失敗（タイムアウト等）。再試行可
}
```

UI は必ずこの状態を網羅し、**どの状態でもクラッシュしない**こと。

---

## 4. 画面ごとの詳細仕様

> 各画面の「データ源（API）」「表示項目」「状態・例外時挙動」を明記する。実装はこの表をそのまま UI に落とせる粒度で書いている。

### 4.1 Dashboard（接続状態の総覧）

**目的**: 今この瞬間のネットワーク状態を一画面で把握する。`NWPathMonitor` を常時購読し、変化に追従する。

**データ源**: `PathMonitorService`（`NWPathMonitor`）+ `WiFiInfoService` + `CellularInfoService`（無線方式のみ）。

**表示項目**:

| 表示 | データ源 | 備考 |
| --- | --- | --- |
| Online / Offline | `NWPath.status == .satisfied` | `.unsatisfied` / `.requiresConnection` は Offline 扱い |
| 接続種別（Wi-Fi / Cellular / Wired / Other） | `path.usesInterfaceType(.wifi/.cellular/.wiredEthernet/.other)` | 複数該当時は優先度 Wi-Fi > Wired > Cellular > Other で主種別、補助で全該当を表示可 |
| VPNっぽい状態 | `getifaddrs` の I/F 名ヒューリスティック（`utun*` / `ipsec*` / `ppp*` / `tap*` / `tun*`） | **「VPN（推定）」と明示**。確定判定でないことを UI で示す |
| Low Data Mode | `path.isConstrained` | true = Low Data Mode ON |
| Expensive network | `path.isExpensive` | true = 従量・高コスト回線（セルラー/ホットスポット等） |
| IPv4 対応 | `path.supportsIPv4` | |
| IPv6 対応 | `path.supportsIPv6` | |
| DNS 対応 | `path.supportsDNS` | |
| Cellular 無線方式 | `CTTelephonyNetworkInfo.serviceCurrentRadioAccessTechnology`（データ系サービス） | 5.3 の変換表で表示。Wi-Fi 接続時は "—" |
| Wi-Fi SSID | `NEHotspotNetwork.fetchCurrent` | 権限・エンタイトルメント要。取れなければ Unavailable（9 章） |
| Wi-Fi BSSID | 同上 | 同上 |

**状態・例外時挙動**:
- 監視開始は `onAppear`、停止は `onDisappear`（または App ライフサイクルで集中管理）。
- VPN 推定は「ヒューリスティックである」旨を `info` アイコン等で補足。
- Wi-Fi SSID/BSSID が取得不可でも他のカードは正常表示。Wi-Fi カードだけ Unavailable / 権限誘導にする。
- 「現在の状態を履歴に保存」ボタンを置き、`MeasurementRecord` に Dashboard スナップショットを保存可能にする（任意）。

---

### 4.2 Cellular（セルラー詳細）

**目的**: SIM / eSIM ごとのサービスと無線方式を表示する。**デュアル SIM / eSIM を前提に「サービスの集合」として扱う**。

**データ源**: `CellularInfoService`（`CTTelephonyNetworkInfo`）。

**取得ロジック**:
- `serviceCurrentRadioAccessTechnology: [String: String]?` の **キー**が各サービス識別子（service ID）。値が無線方式定数。
- `dataServiceIdentifier: String?` が「現在データ通信に使われているサービス」。一致するサービスに "Data" バッジを付ける。
- キャリア情報（`serviceSubscriberCellularProviders: [String: CTCarrier]?`）は **iOS 16+ で非推奨・実質取得不可**（5.2 / 9 章）。best-effort で取得を試み、得られなければ Unavailable。

**表示項目（サービス 1 件ごとにカード）**:

| 表示 | データ源 | 備考 |
| --- | --- | --- |
| サービス識別子 | `serviceCurrentRadioAccessTechnology` のキー | 例: `0000000100000001`。生文字列でよい |
| データサービスか | `dataServiceIdentifier` と一致するか | 一致時 "Data" バッジ |
| 現在の無線方式 | 値（`CTRadioAccessTechnology*`） | 5.3 変換表で表示 |
| LTE / 5G NSA / 5G NR 判定 | 同上 | "LTE" / "5G NSA" / "5G NR / possibly SA" |
| キャリア名 | `CTCarrier.carrierName`（best-effort） | iOS 16+ で "--" / nil → Unavailable |
| MCC | `CTCarrier.mobileCountryCode`（best-effort） | iOS 16+ で nil → Unavailable |
| MNC | `CTCarrier.mobileNetworkCode`（best-effort） | 同上 |
| ISO Country Code | `CTCarrier.isoCountryCode`（best-effort） | 同上 |

**状態・例外時挙動**:
- セルラー非搭載 / Wi-Fi のみ / シミュレータ → サービス 0 件 → 画面全体を `unavailable("セルラーサービスが見つかりません")`。
- 無線方式の変化に追従するため `CTTelephonyNetworkInfo.serviceCurrentRadioAccessTechnologyDidUpdateNotifier`（コールバック）で更新（任意。なければ画面表示時取得＋手動更新）。
- キャリア系がすべて Unavailable でも、**無線方式（RAT）と service ID は表示できる**（ここが iOS 17 の現実的な主役）。

---

### 4.3 Speed（速度測定 / Download）

**目的**: HTTP/HTTPS ベースでダウンロード速度を測定し Mbps で表示。履歴に保存。Upload は後回し。

**データ源**: `SpeedTestService`（`URLSession` のストリーミングダウンロード）。

**計測方法（仕様を固定する）**:
- 既定ダウンロード元 URL を Settings で設定可能にする（既定値を 1 つ持つ）。推奨は大容量を返せる計測用エンドポイント（例: Cloudflare の `https://speed.cloudflare.com/__down?bytes=NNN` 等のバイト数指定可能なもの。**URL とバイト数は定数化し、コメントで「ユーザーが差し替え可能」と明記**）。
- `URLSessionDataDelegate` で受信バイトを逐次集計し、**経過時間に対する累積バイト**から平均 Mbps を算出。
- **Mbps = 受信バイト数 × 8 ÷ 経過秒 ÷ 1_000_000**。
- 最初の約 1 秒は**ウォームアップとして破棄**し、定常状態のスループットを採用する（実装簡略化のため「全体平均」でも可だが、その場合はその旨をコメントに残す）。
- 進捗（現在の瞬間速度・経過秒・受信量）をリアルタイム表示。

**安全装置（必須）**:
- **ハード上限を 2 軸で持つ**: 最大受信バイト数（例: 100 MB）**かつ**最大計測秒数（例: 15 秒）。どちらか先に到達したら停止。
- **キャンセル可能**（`Task` キャンセル / `URLSessionTask.cancel()`）。
- **セルラー時はデータ消費警告**を表示してから実行（`path.isExpensive` を見て注意文）。
- 結果は **概算であり厳密な回線速度の保証ではない**旨を明記。

**表示項目**: 測定中の瞬間 Mbps、平均 Mbps（最終結果）、受信バイト、経過秒、使用回線種別（測定時の interface）。

**状態・例外時挙動**:
- Offline / タイムアウト / サーバエラー → `failed`、再試行ボタン。
- 完了時は `MeasurementRecord`（種別 `.speed`）として自動保存。

---

### 4.4 Latency（遅延測定）

**目的**: 対象 URL への接続段階ごとの所要時間を計測する。**ICMP Ping は MVP 必須にしない**。

**データ源**: `LatencyService`（`URLSession` + `URLSessionTaskMetrics` / `URLSessionTaskTransactionMetrics`）。

**計測方法（公開 API で正攻法）**:
対象 URL（既定値を持ち、Settings で変更可）へ軽量 GET（または HEAD）を投げ、`URLSessionTaskDelegate` の `urlSession(_:task:didFinishCollecting:)` で `URLSessionTaskTransactionMetrics` を取得し、各 Date 差から算出する。

| 表示項目 | 計算 |
| --- | --- |
| DNS lookup 時間 | `domainLookupEndDate − domainLookupStartDate` |
| TCP connect 時間 | `connectEndDate − connectStartDate`（HTTPS の場合 TLS を含むため、純 TCP は `secureConnectionStartDate − connectStartDate`、TLS は `secureConnectionEndDate − secureConnectionStartDate` として併記可） |
| HTTP first response | `responseStartDate − requestStartDate`（最初のレスポンス到達まで） |
| HTTP total time | `responseEndDate − fetchStartDate`（取得完了まで） |

**状態・例外時挙動**:
- メトリクスの一部 Date が nil のことがある（キャッシュ・再利用接続・プロキシ等）。**nil の項目は "—"**、計算は Optional チェーンで安全に行いクラッシュさせない。
- 複数回（例: 3 回）試行し平均を出すのは任意（MVP は単発でも可）。
- 完了時は `MeasurementRecord`（種別 `.latency`）として保存。

---

### 4.5 LAN（ローカルネットワークスキャン）

**目的**: 自端末のローカル IP を起点に、`/24` のプライベート範囲へ TCP 接続を試み、応答ホストを一覧する。**ユーザー操作時のみ実行**。

**データ源**: `LANScanService`（`getifaddrs` + `NWConnection`）。

**処理フロー**:
1. `getifaddrs` で **en0（Wi-Fi）の IPv4 アドレスとネットマスク**を取得。ローカル IP とサブネットを確定。
2. サブネットが `/24`（ネットマスク 255.255.255.0）想定で `x.y.z.1`〜`x.y.z.254` を対象化（`/24` 以外のときは安全に「対応範囲外」表示でよい）。
3. 各ホストへ **代表ポートへの TCP 接続**を試行（`NWConnection`、`.tcp`）。代表ポート例: `80, 443, 22, 445, 139, 8080, 62078`（62078 は iOS lockdown）。
4. **Swift Concurrency の `TaskGroup` で並行数を制限**（例: 同時 32〜64）。各接続は**短いタイムアウト**（例: 1 秒）。
5. `.ready` まで到達したホスト（＝応答あり）を収集。任意で逆引き（ホスト名）を試みる。
6. 結果を IP 昇順で一覧表示。

**表示項目**: IP アドレス、応答したポート、（取得できれば）ホスト名、自端末か否か。スキャン進捗（走査済み / 全件）。

**権限**:
- iOS 14+ の **ローカルネットワークプライバシー**プロンプトが初回ローカル通信時に出る。`NSLocalNetworkUsageDescription` 必須（第 8 章）。
- 拒否時は `permissionNeeded`（設定アプリへの誘導文）を表示し、スキャンは実行しない。

**状態・例外時挙動**:
- Wi-Fi 未接続 / en0 に IPv4 なし → `unavailable("Wi-Fi に接続してから実行してください")`。
- スキャン中はキャンセル可能。途中までの結果は保持。
- 大量接続でクラッシュ・ハングしないよう並行数とタイムアウトを厳守。
- 完了時は `MeasurementRecord`（種別 `.lanScan`、応答ホスト数等）として保存可能。

---

### 4.6 History（履歴）

**目的**: 各計測（Speed / Latency / LAN / Dashboard スナップショット）の結果を時系列で一覧・詳細表示・削除する。

**データ源**: SwiftData（`MeasurementRecord`）。

**表示項目（一覧）**: 測定日時、計測種別、計測時のネットワーク種別、Cellular 判定（あれば）、主要結果サマリ（例: Speed なら Mbps、Latency なら total ms、LAN なら応答 host 数）。

**機能**:
- 行タップで詳細表示。
- スワイプ削除 / 全削除。
- 並び替え（日時降順を既定）。
- フィルタ（種別）。任意。
- 各レコードから Export 画面 / `ShareLink` へ。

**状態・例外時挙動**: 0 件のときは空状態表示。SwiftData フェッチ失敗時も空表示でクラッシュしない。

---

### 4.7 Settings（設定）

**目的**: 計測パラメータ設定、権限状態の可視化と誘導、エクスポート入口、アプリ情報。

**項目**:
- **計測設定**: Speed のダウンロード元 URL・上限バイト/秒、Latency の対象 URL、LAN スキャンの代表ポート・タイムアウト・並行数（既定値を持ち、上級者向けに編集可）。
- **権限ステータス**: 位置情報（Wi-Fi 情報のため）、ローカルネットワーク（LAN のため）の現在状態を表示し、必要なら `UIApplication.openSettingsURLString` で設定アプリへ誘導。
- **Export**: 全履歴 / 選択履歴を JSON / CSV で出力（第 4.8）。
- **アプリ情報**: バージョン、ビルド、使用 API の注意書き（「キャリア情報や電波強度は iOS 公開 API の制約で取得できない」旨の説明）。

---

### 4.8 Export（エクスポート・全画面横断機能）

**目的**: 計測履歴を JSON / CSV で出力し、Share Sheet で共有する。

**データ源**: `ExportService` + SwiftData。

**仕様**:
- **JSON**: `MeasurementRecord` を `Codable` でシリアライズ（配列）。
- **CSV**: ヘッダ行 + 1 レコード 1 行。カンマ・改行・引用符を含む値は適切にエスケープ（RFC 4180 準拠の最小実装）。
- 出力は一時ファイル（`FileManager.temporaryDirectory`）に書き出し、**`ShareLink`**（または `UIActivityViewController`）で共有。
- 文字コードは UTF-8。

**状態・例外時挙動**: 0 件・書き込み失敗時はエラー表示。共有キャンセルは正常終了。

---

## 5. 主要モデル案

> 値型（struct / enum）を基本とし、永続化レコードのみ SwiftData `@Model`。型・プロパティ名は実装の出発点（自由に調整可だが意味は保持）。

### 5.1 接続状態 / 列挙

```
enum InterfaceKind { case wifi, cellular, wired, other, none }

struct ConnectivitySnapshot {
    var isOnline: Bool
    var primaryInterface: InterfaceKind
    var activeInterfaces: [InterfaceKind]
    var isVPNLikely: Bool        // ヒューリスティック（推定）
    var isLowDataMode: Bool      // path.isConstrained
    var isExpensive: Bool        // path.isExpensive
    var supportsIPv4: Bool
    var supportsIPv6: Bool
    var supportsDNS: Bool
    var localIPv4: String?       // getifaddrs（任意）
    var capturedAt: Date
}
```

### 5.2 セルラー

```
struct CellularInfo {
    var services: [CellularService]   // service ID ごと
    var dataServiceID: String?        // dataServiceIdentifier
}

struct CellularService: Identifiable {
    var id: String                    // service identifier（RAT 辞書のキー）
    var radioTechRaw: String?         // CTRadioAccessTechnology* の生値
    var radioTech: RadioAccessTech    // 変換後（5.3）
    var isDataService: Bool           // dataServiceID と一致

    // 以下 best-effort（iOS 16+ は大半が nil → Unavailable）
    var carrierName: String?
    var mcc: String?
    var mnc: String?
    var isoCountryCode: String?
}
```

### 5.3 無線方式の変換 `RadioAccessTech`（**仕様確定 — この表を厳守**）

```
enum RadioAccessTech {
    case twoG          // 表示: "2G"
    case threeG        // 表示: "3G"
    case lte           // 表示: "LTE"
    case fiveGNSA      // 表示: "5G NSA"
    case fiveGNR       // 表示: "5G NR / possibly SA"
    case unknown(String?)  // 表示: 生値 or "Unknown"
}
```

| `CTRadioAccessTechnology*` 定数 | 変換 | 表示文字列 |
| --- | --- | --- |
| `GPRS` / `Edge` / `CDMA1x` | `.twoG` | "2G" |
| `WCDMA` / `HSDPA` / `HSUPA` / `CDMAEVDORev0` / `CDMAEVDORevA` / `CDMAEVDORevB` / `eHRPD` | `.threeG` | "3G" |
| `LTE` | `.lte` | "LTE" |
| **`NRNSA`** | `.fiveGNSA` | **"5G NSA"** |
| **`NR`** | `.fiveGNR` | **"5G NR / possibly SA"** |
| 上記以外 / nil | `.unknown` | 生値（あれば）または "Unknown" |

> **絶対ルール**: どの分岐でも **"5G SA" という確定文字列を出さない**。`NR` は SA の可能性を含むが API で確定できないため "possibly SA" 止まり。

### 5.4 Wi-Fi

```
struct WiFiInfo {
    var ssid: String?    // 取得不可なら nil → Unavailable
    var bssid: String?   // 同上
}
```

### 5.5 計測結果

```
struct SpeedTestResult {
    var downloadMbps: Double
    var bytesReceived: Int64
    var elapsedSeconds: Double
    var interface: InterfaceKind
    var measuredAt: Date
}

struct LatencyResult {
    var dnsMillis: Double?
    var tcpConnectMillis: Double?
    var tlsMillis: Double?            // 任意（HTTPS 時）
    var firstResponseMillis: Double?
    var totalMillis: Double?
    var targetURL: String
    var measuredAt: Date
}

struct LANHost: Identifiable {
    var id: String          // IP 文字列
    var ipAddress: String
    var openPorts: [Int]
    var hostName: String?
    var isSelf: Bool
}
```

### 5.6 永続化レコード（SwiftData）

```
enum MeasurementKind: String, Codable { case dashboard, speed, latency, lanScan }

@Model
final class MeasurementRecord {
    var id: UUID
    var kind: MeasurementKind           // String raw で保存
    var measuredAt: Date
    var interfaceKind: String           // ネットワーク種別
    var cellularSummary: String?        // 例: "LTE" / "5G NSA"（あれば）

    // 種別ごとの結果は JSON 文字列 or 個別カラムで保持（実装判断）
    var payloadJSON: String             // 各 Result を Codable→JSON 化して格納
    var note: String?

    init(...) { ... }
}
```

> SwiftData の `@Model` は enum を直接持てる範囲が限られるため、`kind` は raw String、種別固有の結果は `payloadJSON`（Codable→JSON）で保持する設計を推奨。Export 時はこれをそのまま使える。

---

## 6. Service クラス案

> すべて **Swift Concurrency** ベース。OS API へ触れる部分は `actor` 化を推奨（並行アクセスの安全性）。各メソッドは **失敗・nil・権限拒否を例外でなく状態（`LoadState` / Optional / 専用 enum）で返す**。

### 6.1 `PathMonitorService`（接続状態監視）

- 役割: `NWPathMonitor` を保持し、`NWPath` の変化を `AsyncStream<ConnectivitySnapshot>`（または `@Observable` の公開プロパティ）で配信。
- 主 API: 監視開始 `start()`、停止 `stop()`、現在値 `current`。
- 変換: `NWPath` → `ConnectivitySnapshot`（status / usesInterfaceType / isExpensive / isConstrained / supportsIPv4/6/DNS）。
- VPN 推定: `InterfaceAddress`（getifaddrs）と連携して `isVPNLikely` を算出。
- 注意: モニタ用の専用 `DispatchQueue` を持つ。メインスレッドで UI 反映。

### 6.2 `CellularInfoService`（セルラー）

- 役割: `CTTelephonyNetworkInfo` をラップ。`CellularInfo` を返す。
- 主 API: `currentCellularInfo() -> CellularInfo`、無線方式更新コールバックの購読（任意）。
- 取得: `serviceCurrentRadioAccessTechnology`（必須・有効）、`dataServiceIdentifier`、`serviceSubscriberCellularProviders`（best-effort）。
- 変換: RAT 生値 → `RadioAccessTech`（5.3 表）。
- 例外: 何も取れなければ `services: []`。nil 安全。

### 6.3 `WiFiInfoService`（Wi-Fi SSID/BSSID）

- 役割: `NEHotspotNetwork.fetchCurrent(completionHandler:)`（主）/ `CNCopyCurrentNetworkInfo`（代替）で `WiFiInfo` を取得。
- 主 API: `async func currentWiFiInfo() -> WiFiResult`（`success` / `permissionNeeded` / `unavailable`）。
- 前提: Access WiFi Information エンタイトルメント + 位置情報（When In Use）許可。シミュレータ・未許可・非 Wi-Fi 時は nil → 状態で返す。
- 位置情報の許可状態を確認し、未許可なら `permissionNeeded` を返す（位置許諾の取得導線も用意）。

### 6.4 `SpeedTestService`（速度測定）

- 役割: `URLSession` のストリーミング Download でスループット計測。
- 主 API: `func start(config:) -> AsyncStream<SpeedProgress>` と最終 `SpeedTestResult`。`cancel()`。
- 実装: `URLSessionDataDelegate` で逐次バイト集計、Mbps 算出、ウォームアップ破棄。
- 安全: 最大バイト / 最大秒の二重上限、キャンセル、`isExpensive` 警告。
- 失敗・タイムアウトは `failed` 状態として返す。

### 6.5 `LatencyService`（遅延測定）

- 役割: 対象 URL へ GET/HEAD し `URLSessionTaskTransactionMetrics` から段階別所要時間を算出。
- 主 API: `async func measure(url:) -> LatencyResult`。
- 実装: `URLSessionTaskDelegate.didFinishCollecting` でメトリクス取得。Date 差を Optional 安全に計算。
- 例外: メトリクス nil 項目は結果も nil（"—" 表示）。

### 6.6 `LANScanService`（LAN スキャン）

- 役割: ローカル `/24` を `NWConnection` の TCP 接続で走査し応答ホストを返す。
- 主 API: `func scan(config:) -> AsyncStream<LANHost>`（逐次配信）/ 最終一覧。`cancel()`。
- 実装: `getifaddrs` で en0 IPv4＋netmask→範囲決定、`TaskGroup` で並行数制限、各接続に短タイムアウト。
- 権限: ローカルネットワーク許諾。拒否は `permissionNeeded`。
- 安全: 並行数・タイムアウト厳守、キャンセル対応。ユーザー操作起点のみ。

### 6.7 `ExportService`（エクスポート）

- 役割: `[MeasurementRecord]` → JSON / CSV 文字列・一時ファイル化。
- 主 API: `func makeJSON(records:) throws -> URL`、`func makeCSV(records:) throws -> URL`。
- CSV は RFC 4180 最小エスケープ。UTF-8。`ShareLink` に渡す URL を返す。

### 6.8 `InterfaceAddress`（ユーティリティ）

- 役割: `getifaddrs` ラッパ。ローカル IPv4 / ネットマスク取得、VPN 系 I/F 名（`utun*`/`ipsec*`/`ppp*`/`tap*`/`tun*`）の有無判定。
- 注意: `getifaddrs`/`freeifaddrs` のメモリ解放を必ず行う。失敗時は nil。

---

## 7. シミュレータ / 実機マトリクス

> 「シミュレータで nil なのは正常」。実装・テスト時の事故防止のため、各機能の動作条件を明記する。

| 機能 | シミュレータ | 実機 | 備考 |
| --- | --- | --- | --- |
| Dashboard（NWPathMonitor 全般） | ◯（Mac の回線を反映） | ◯ | Low Data/Expensive はホスト依存 |
| VPN 推定（getifaddrs） | △ | ◯ | ホスト環境依存 |
| Cellular（RAT / service ID） | ✕（セルラー無し） | ◯ | 要 SIM/eSIM |
| キャリア名 / MCC/MNC/ISO | ✕ | △（iOS 16+ は実機でも基本 Unavailable） | 9 章参照 |
| Wi-Fi SSID/BSSID | ✕（常に nil） | ◯（エンタイトルメント＋位置許可時） | |
| Speed / Latency | ◯ | ◯ | 回線品質は環境依存 |
| LAN スキャン | △（ホスト LAN を見る） | ◯ | ローカルネットワーク許諾要 |

凡例: ◯ = 動作 / △ = 条件付き・限定的 / ✕ = 取得不可。

---

## 8. Info.plist / 権限（エンタイトルメントと使用許可文を分離）

### 8.1 App Capabilities（エンタイトルメント）

Xcode の Signing & Capabilities で付与。**いずれも有料 Developer Program で利用可。Apple 個別承認が要るエンタイトルメントは使わない**。

| ケーパビリティ | 目的 | 備考 |
| --- | --- | --- |
| **Access WiFi Information**（`com.apple.developer.networking.wifi-info`） | Wi-Fi SSID/BSSID 取得 | これが無いと SSID/BSSID は常に nil |

> 付けない（＝個人プロビジョニングで壁になる、または不要）: Network Extensions（Packet Tunnel / Hotspot Helper）、Personal VPN、Hotspot Configuration。NetField はこれらを使わない。

### 8.2 Info.plist 使用許可文（Usage Description）

| キー | 目的 | 文言（例 / 日本語） |
| --- | --- | --- |
| `NSLocationWhenInUseUsageDescription` | Wi-Fi の SSID/BSSID 取得には位置情報許可が必要（iOS の仕様） | 「接続中の Wi-Fi 情報（SSID/BSSID）を表示するために位置情報を使用します。」 |
| `NSLocalNetworkUsageDescription` | LAN スキャンでローカルネットワークへアクセスするため | 「同じネットワーク上の機器を検出するためにローカルネットワークへアクセスします。」 |

> 補足:
> - 位置情報は **When In Use** のみで足りる（Always 不要）。Wi-Fi 情報のためだけに使い、測位・追跡はしない。
> - `NSBonjourServices` は Bonjour 名前解決を使う場合のみ必要。MVP の TCP ポートスキャンには必須ではない（使うなら追記）。
> - ローカルネットワーク許諾プロンプトは**初回のローカル通信時に自動表示**される（明示 API は無い）。

### 8.3 権限フロー設計

- 起動直後に権限をまとめて要求しない。**機能を使う直前に文脈付きで要求**（位置情報は Dashboard/Wi-Fi カード表示時、ローカルネットワークは LAN スキャン実行時）。
- 拒否時は `permissionNeeded` 状態 + 設定アプリ誘導（`UIApplication.openSettingsURLString`）。**拒否でクラッシュしない**。

---

## 9. グレースフルデグラデーション（最重要・第一級仕様）

> 「nil・権限拒否でクラッシュしない設計」を散発的な注意でなく**横断仕様**として定義する。全画面・全 Service・受け入れ基準がこれに従う。

### 9.1 標準状態（再掲・全機能共通）

`LoadState`（3.3）の 6 状態（idle / loading / success / unavailable / permissionNeeded / failed）をすべての取得値が取り得る。UI は 6 状態を網羅し、未定義状態を作らない。

### 9.2 取得不可（Unavailable）になりやすい代表ケース

| 値 | Unavailable になる典型条件 |
| --- | --- |
| キャリア名 / MCC / MNC / ISO Country Code | **iOS 16+ では非推奨 API がプレースホルダ（"--"）/ nil を返す**。実機でも基本 Unavailable と想定 |
| Wi-Fi SSID / BSSID | エンタイトルメント未付与 / 位置情報未許可 / 非 Wi-Fi / シミュレータ |
| Cellular 各種 | セルラー非搭載 / Wi-Fi のみ / シミュレータ |
| Latency 各段階 | メトリクス Date が nil（接続再利用・キャッシュ等） |
| LAN | Wi-Fi 未接続 / `/24` 以外 / ローカルネットワーク拒否 |

### 9.3 設計ルール

1. OS API の戻りは**必ず Optional として扱い**、force unwrap（`!`）を計測・OS アクセス経路で使わない。
2. 取得不可は**正常系**。ログにエラーを吐いてもユーザーには穏当な "Unavailable / 取得できません" を出す。
3. 権限拒否は `permissionNeeded` で**誘導文＋設定導線**。再要求で粘らない。
4. 計測失敗（タイムアウト等）は `failed` で**再試行ボタン**。
5. 1 つのカードの取得不可が**他のカードの表示を巻き込まない**（部分的縮退）。
6. `getifaddrs` 等 C API は**確保したメモリを必ず解放**。スキャンは**並行数・タイムアウト上限を厳守**（リソース枯渇防止）。

---

## 10. MVP 実装順（権限・リスクの低い順に積み上げる）

> 「権限不要 → 権限あり / 副作用あり」の順。各ステップは前ステップに依存。各完了時に第 11 章の対応基準で検証する。

1. **プロジェクト雛形**: SwiftUI App、`TabView`（7 タブの空画面）、ディレクトリ構成、`LoadState` / 共通コンポーネント（Card / StatusBadge / LoadStateView）。
2. **Dashboard 基盤（権限不要）**: `PathMonitorService`（`NWPathMonitor`）で Online/Offline・接続種別・Low Data Mode（`isConstrained`）・Expensive（`isExpensive`）・IPv4/IPv6/DNS（`supportsIPv4/6/DNS`）を表示。**最初に動く価値の中心**。
3. **VPN 推定 + ローカル IP**: `InterfaceAddress`（getifaddrs）で `isVPNLikely` とローカル IPv4 を Dashboard に追加。
4. **Cellular（権限不要）**: `CellularInfoService` で service ID / RAT（5.3 変換）/ dataServiceIdentifier。キャリア系は best-effort（Unavailable 前提）。Dashboard の無線方式表示もここに接続。
5. **永続化基盤**: SwiftData `MeasurementRecord` + `ModelContainer`、History 一覧（空状態含む）。
6. **Latency**: `LatencyService`（`URLSessionTaskMetrics`）。結果を History 保存。
7. **Speed（Download）**: `SpeedTestService`（上限・キャンセル・セルラー警告）。結果を History 保存。
8. **Export**: `ExportService`（JSON/CSV）+ `ShareLink`。Settings / History から起動。
9. **Wi-Fi 情報（権限あり）**: Access WiFi Information エンタイトルメント + 位置情報許可、`WiFiInfoService` で SSID/BSSID。Dashboard の Wi-Fi カード。
10. **LAN スキャン（権限あり・副作用大）**: `LANScanService`（ローカルネットワーク許諾、並行数/タイムアウト制限、キャンセル）。結果を History 保存。
11. **Settings 仕上げ**: 計測パラメータ編集、権限ステータス表示と設定アプリ誘導、アプリ情報・注意書き。
12. **全体の縮退テスト**: 各権限を拒否した状態・機内モード・Wi-Fi のみ・シミュレータでクラッシュしないことを通し確認（第 11 章）。

---

## 11. 受け入れ基準

> **重要**: キャリア名・MCC・MNC・ISO Country Code に「実値が出ること」を合格条件にしない（iOS 17 では出ないのが正常）。それらは「Unavailable を含むいずれかの状態で**クラッシュせず**表示される」ことが合格。

### 11.1 横断（全機能）

- [ ] いずれの画面・状態でもアプリがクラッシュしない（force unwrap 由来の落下が無い）。
- [ ] すべての取得値が `LoadState` の 6 状態で表現され、未定義表示が無い。
- [ ] 1 カードの取得不可が他カードを巻き込まない（部分縮退する）。

### 11.2 Dashboard

- [ ] 機内モード ON → Offline 表示。OFF → Online に追従。
- [ ] Wi-Fi 接続時に "Wi-Fi"、セルラー接続時に "Cellular" が主種別表示。
- [ ] Low Data Mode（設定で ON）→ 表示が ON に変わる。
- [ ] Expensive / IPv4 / IPv6 / DNS 各フラグが `NWPath` の値と一致。
- [ ] VPN 接続時に「VPN（推定）」が立つ（ヒューリスティックである旨の注記あり）。

### 11.3 Cellular

- [ ] セルラー接続時、service ID と RAT が 1 件以上表示される。
- [ ] RAT 表示が 5.3 変換表どおり（`NRNSA`→"5G NSA"、`NR`→"5G NR / possibly SA"）。
- [ ] **どこにも "5G SA" の確定表示が出ない**。
- [ ] dataServiceIdentifier に一致するサービスに "Data" バッジが付く。
- [ ] キャリア名/MCC/MNC/ISO が nil/"--" のとき Unavailable 表示で**クラッシュしない**。
- [ ] セルラー非搭載/シミュレータでサービス 0 件 → 画面が Unavailable で安定。

### 11.4 Speed

- [ ] Download が Mbps で表示される。
- [ ] 最大バイト**または**最大秒で必ず停止する。
- [ ] 実行中にキャンセルでき、即座に停止する。
- [ ] セルラー（isExpensive）時にデータ消費警告が出る。
- [ ] 結果が History に保存される。Offline 時は failed + 再試行。

### 11.5 Latency

- [ ] DNS / TCP connect / first response / total が ms で表示（取れない段階は "—"）。
- [ ] メトリクス nil 項目があってもクラッシュしない。
- [ ] 結果が History に保存される。

### 11.6 LAN

- [ ] ユーザー操作（ボタン）でのみスキャンが始まる。
- [ ] 自端末のローカル IP / サブネットが表示される。
- [ ] `/24` 範囲を走査し、応答ホストが一覧表示される。
- [ ] ローカルネットワーク許諾を拒否 → permissionNeeded（設定誘導）でクラッシュしない。
- [ ] スキャン中にキャンセルでき、途中結果が残る。
- [ ] Wi-Fi 未接続時は Unavailable で安定。

### 11.7 History / Export

- [ ] 各計測が日時・種別・ネットワーク種別・サマリ付きで一覧表示される。
- [ ] 行削除・全削除ができ、0 件で空状態表示。
- [ ] JSON / CSV を出力でき、Share Sheet で共有できる（UTF-8、CSV エスケープ正しい）。

### 11.8 権限・縮退（明示的な拒否パステスト）

- [ ] 位置情報拒否 → Wi-Fi カードが誘導表示、SSID/BSSID は出さない、**クラッシュしない**。
- [ ] ローカルネットワーク拒否 → LAN が誘導表示、**クラッシュしない**。
- [ ] エンタイトルメント未付与でも Wi-Fi 以外の機能は正常。
- [ ] シミュレータ実行（セルラー/Wi-Fi 情報 nil）で全画面クラッシュしない。

---

## 12. 実装担当 LLM に渡すときの注意点

1. **「取れない情報は取らない」を徹底**: 第 2.2 の非対応項目（Band / NR-ARFCN / PCI / RSRP / SINR / Cell ID / 周辺 Wi-Fi スキャン / 5G SA 確定）は**公開 API に存在しない**。実装中にこれらを探して私的 API・私的フレームワークへ手を出さないこと。見つからないのが正常。
2. **CTCarrier は iOS 16+ で実質死んでいる**: `carrierName` は "--"、MCC/MNC/ISO は nil を返すのが iOS 17 の現実。これを「バグ」と思って粘らない。best-effort で取得し Unavailable にフォールバックする。**主役は RAT（無線方式）と service ID**。
3. **NetworkExtension は Wi-Fi 情報の 1 点のみ**: `NEHotspotNetwork.fetchCurrent` だけ。VPN/パケットトンネル/Hotspot Helper の App Extension ターゲットを**作らない**（個人プロビジョニングで承認が下りない・要件外）。
4. **5G 表記の絶対ルール**: 5.3 の変換表を厳守。`NR` でも "5G NR / possibly SA"。**"5G SA" を確定文字列として出さない**。
5. **nil 安全・状態駆動**: 計測・OS アクセス経路で force unwrap を使わない。すべて `LoadState` / Optional / 専用結果 enum で「成功/取得不可/権限待ち/失敗」を表す（第 9 章）。
6. **シミュレータと実機の差を前提に**: セルラー・Wi-Fi 情報・ローカルネットワークはシミュレータで nil/制限。第 7 章マトリクスを参照し、「シミュレータで nil＝正常」を実装・テスト前提にする。
7. **権限は文脈直前要求**: 起動時一括要求しない。位置情報は Wi-Fi 情報利用直前、ローカルネットワークは LAN スキャン実行時。拒否は誘導表示で穏当に。
8. **副作用のある計測の安全装置を省略しない**: Speed は二重上限（バイト/秒）＋キャンセル＋セルラー警告。LAN は並行数制限＋短タイムアウト＋ユーザー操作起点＋キャンセル。`getifaddrs` のメモリ解放を必ず行う。
9. **実装順は権限・リスクの低い順**（第 10 章）。まず権限不要の Dashboard / Cellular を動かし、最後に Wi-Fi 情報・LAN スキャンを足す。各段階で第 11 章の対応基準を満たしてから次へ。
10. **受け入れ基準を「取得不可でも合格」で書いてある**点に注意（第 11 章冒頭）。実値が出ないことを失敗扱いにしない。
11. **型・プロパティ名は出発点**: 第 5 章のモデル・第 6 章の Service は意味を保てば名称調整可。ただし RAT 変換表（5.3）と非対応項目（2.2）と権限（第 8 章）は**仕様として固定**。

---

## 付録 A. 参照する主な公開 API（早見）

| 領域 | API / プロパティ |
| --- | --- |
| 接続監視 | `NWPathMonitor`, `NWPath.status`, `.usesInterfaceType(_:)`, `.isExpensive`, `.isConstrained`, `.supportsIPv4/IPv6/DNS` |
| セルラー | `CTTelephonyNetworkInfo.serviceCurrentRadioAccessTechnology`, `.dataServiceIdentifier`, `.serviceSubscriberCellularProviders`(非推奨), `CTRadioAccessTechnology*` 定数 |
| Wi-Fi 情報 | `NEHotspotNetwork.fetchCurrent(completionHandler:)`, `CNCopyCurrentNetworkInfo`（代替） |
| Latency | `URLSessionTaskMetrics`, `URLSessionTaskTransactionMetrics`（`domainLookup*` / `connect*` / `secureConnection*` / `requestStart` / `responseStart` / `responseEnd` / `fetchStart`） |
| Speed | `URLSession` + `URLSessionDataDelegate` |
| LAN | `getifaddrs`/`freeifaddrs`, `NWConnection`（TCP）, `TaskGroup` |
| 永続化 / 共有 | SwiftData `@Model` / `ModelContainer`, `ShareLink` |
| ローカル IP / VPN 推定 | `getifaddrs`（I/F 名: `en0` / `utun*` / `ipsec*` / `ppp*`） |
