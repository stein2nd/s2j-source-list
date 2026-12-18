# S2J Source List — 実装状況

| 項目 | 内容 |
| --- | --- |
| 最終更新 | 2026-12-18 |
| リリース (npm / タグ) | **2.0.32** (npm) / 最新公開タグ **v2.0.31** |
| 最小 OS | macOS **14.6** / iPadOS **17.6** ([overview.md](./overview.md)) |

---

## 概要 `{@status:s-h001}`

本ドキュメントは **現時点の実装スナップショット** を一ヵ所で確認するための索引です。完了率の算出根拠、カテゴリー表の全文、Backlog の詳細は持ちません。

## 目的 `{@status:s-h002}`

* カテゴリー別の完了率と **今フォーカスすべき未了** を短時間で把握する。
* [SPEC.md](./SPEC.md) §11・§12を開く前の入口にする。

## 非目標 `{@status:s-h003}`

* 機能仕様・ドメインルールの正文 (→ 各 spec、[SPEC.md](./SPEC.md))。
* リリース履歴の全文 (→ [CHANGELOG.md](../CHANGELOG.md))。
* CI ステップの手順全文 (→ [SPEC_CICD.md](./SPEC_CICD.md))。

## 正本との関係 `{@status:s-h004}`

| トピック | 正本 |
| --- | --- |
| 完了率・カテゴリー表・品質評価 | [SPEC.md §11](./SPEC.md) (`{@spec:s11}`) |
| Backlog、ロードマップ | [SPEC.md §12](./SPEC.md) (`{@spec:s12}`) |
| 選択・編集 | [selection_spec.md](./selection_spec.md) |
| 検索 | [search_spec.md](./search_spec.md) |
| ドラッグ & ドロップ | [drag_drop_spec.md](./drag_drop_spec.md) |
| アクセシビリティ | [accessibility_spec.md](./accessibility_spec.md) |
| CI / ローカルテスト | [SPEC_CICD.md](./SPEC_CICD.md) |
| コード構成 | [architecture.md](./architecture.md) |

**運用:** マイルストーン完了や完了率の再計算のたびに本ファイルの **最終更新** と下表を更新し、詳細は [SPEC.md §11](./SPEC.md) と同期する。

**完了条件列:** 100% 到達用チェックリスト。`[x]` = 満たし済み、`[ ]` = 未。各§のアンカーが正本。実装％は当該§の `[x]` 数 ÷ 全項目数 ([§ゲート外](#status-gates) を除く)。

## 機能一覧 `{@status:s-features}`

| 機能名 | 実装済み/未実装 | 実装％ | 完了条件 (100%) |
| --- | --- | --- | --- |
| 仕様 (`docs/`) | 確定 | 100 | [§仕様・ドキュメント](#status-spec-docs) (5/5) |
| コア Source List (Must) | 実装済み | 100 | [§コア](#status-core) (11/11) |
| プラットフォーム・ローカライズ | 実装済み | 100 | [§プラットフォーム](#status-platform) (4/4) |
| CI、ユニットテスト | 実装済み | 100 | [§CI・品質](#status-quality-unit) (10/10) |
| ドラッグ & ドロップ | 実装済み | 100 | [§D&D](#status-dnd) (3/3) |
| テスト拡張 (UI / Snapshot) | 実装済み | 100 | [§テスト拡張](#status-quality-ui) (5/5) |
| ドキュメント・開発体験 | 実装済み | 100 | [§ドキュメント](#status-devx) (4/4) |
| アクセシビリティ拡張 | 実装済み | 100 | [§アクセシビリティ](#status-a11y) (3/3) |

**Must 範囲 (上表の先頭4行):** **100%** — SPM ライブラリとしてホストに組込み可能な水準。

**全体 (D&D、拡張テスト等を含む):** チェックリスト **45項目中45項目** = **100%** (下記と [SPEC.md §11.4](./SPEC.md) に対応)。

## 100% 完了条件チェックリスト `{@status:s100}`

[s2j-about-window `docs/status.md`](https://github.com/stein2nd/s2j-about-window/blob/main/docs/status.md) 同型。検証は `npm run test:local` / CI を正本とする ([SPEC_CICD.md](./SPEC_CICD.md))。

### 仕様・ドキュメント `{@status:s-status-spec-docs}`

* [x] [specs.md](./specs.md) 索引とクイック参照
* [x] [status.md](./status.md) による実装状況の入口
* [x] ドメイン spec (`selection_spec` / `search_spec` / `drag_drop_spec` / `accessibility_spec` / `ui_test_spec` / `devx_spec`) と [SPEC.md](./SPEC.md) の整合
* [x] GitHub Actions 四ワークフロー (`docs-lint` / `swift-quality` / `swift-test` / `record-ui-snapshots`) — [SPEC_CICD.md §1.3](./SPEC_CICD.md)
* [x] 見出しタグ規約と `npm run docs:heading-tags`

### コア Source List (Must) `{@status:s-status-core}`

正本: [SPEC.md §4.6](./SPEC.md)、[architecture.md](./architecture.md)

* [x] `SourceItem` / `SourceListService` / `SelectionManager`
* [x] 階層表示・展開/折り畳み (`SidebarView` + `DisclosureGroup`)
* [x] 単一/複数選択 (タップ、`allowsMultipleSelection` + `toggleSelection`)
* [x] `SidebarView` は `selectionMode` を書き換えない・行選択は `Task { @MainActor … }` ([selection_spec §2.5](./selection_spec.md))
* [x] 検索フィルター ([search_spec](./search_spec.md))
* [x] インラインリネーム (`InlineEditorView`)
* [x] コンテキストメニュー (デフォルト + `contextMenuBuilder`)
* [x] カスタム行 (`customContent`)、アイコン・バッジ (`SourceRowView` / `IconProvider`)
* [x] `Package.swift` — 最小 OS **14.6** / **17.6** ([overview.md](./overview.md))
* [x] 公開 API、使用例 ([README.md](../README.md))

### プラットフォーム・ローカライズ `{@status:s-status-platform}`

* [x] macOS `.listStyle(.sidebar)` と `AppKitBridge`
* [x] iPadOS `.listStyle(.insetGrouped)` と `iPadOptimizations` (定数)
* [x] `en` / `ja` / `Base` の `Localizable.strings`
* [x] `SampleApp` (macOS) と XcodeGen `project.yml` (Periphery スキーム、`lint-periphery.sh`、`defaultConfig: Release`)

### CI、ユニットテスト `{@status:s-ci-status-quality-unit}`

正本: [SPEC_CICD.md](./SPEC_CICD.md)

* [x] Workflow `Swift Test` (`test-macos` / `test-ios` 並列、`test-macos` 末尾で release ビルド)
* [x] Workflow `Swift Quality` (`swift-quality.yml` / `lint-swift` → `lint:swift` に DocC 含む)
* [x] `./scripts/test-local.sh` / `npm run test:local`
* [x] `SourceItemTests` / `SelectionManagerTests` / `SourceListServiceTests`
* [x] `npm run lint:docs` (`lint-docs.sh` — DocC カタログ textlint。Ubuntu CI は textlint のみ)
* [x] `npm run lint:swift` (SwiftLint / SwiftFormat / DocC / `lint-periphery.sh`)
* [x] タグ前ゲート `release:before-tag-push` ほか `release:*` / `version:*` ([SPEC_CICD.md §3.8.3](./SPEC_CICD.md))
* [x] `npm run swift:ncu*` / `swift:pin-diff` (`swift-deps.sh` — `v` 付き Git tag 対応。§3.8.2)
* [x] `npm run build:release` / `scripts/build-release.sh` — Release Framework → `build/DerivedData` (§3.8.1)
* [x] Codecov 送信 (macOS / iOS、`fail_ci_if_error: false` は iOS 側)

### ドラッグ & ドロップ `{@status:s-status-dnd}`

正本: [drag_drop_spec.md](./drag_drop_spec.md)

* [x] `allowsDragAndDrop` パラメータとアクセシビリティ識別子
* [x] `.draggable` / `.dropDestination` によるツリー内移動 ([drag_drop_spec](./drag_drop_spec.md) §5)
* [x] ドロップ完了時の `SourceListService` 更新とホスト向け通知 API (`itemsMoved`)

### テスト拡張 (UI / Snapshot) `{@status:s-status-quality-ui}`

正本: [ui_test_spec.md](./ui_test_spec.md)、[SPEC_CICD.md](./SPEC_CICD.md) (カバレッジ)

* [x] コアロジックのユニットテスト (上記§と重複可)
* [x] 主要操作の UI テスト (macOS / iPadOS): `SourceListUserFlowTests` / [ui_test_spec.md](./ui_test_spec.md)
* [x] `SourceListSnapshotTests` による SwiftUI レンダリング検証 (`NSHostingController`、CI `macos-26` 正本 PNG。比較ライブラリは `SnapshotTesting`)
* [x] UI 参照 PNG 運用: ジョブ **`record-macos`** (`workflow_dispatch`) (artifact `ui-snapshot-references`)、`GITHUB_ACTIONS` のみ比較、iOS は XCTSkip (ビルドは Swift v6向け iOS 分岐をコンパイル)、`project.yml` に `SnapshotTesting` ([ui_test_spec.md](./ui_test_spec.md) §5)
* [x] テスト・カバレッジ **70%** 以上: `check-coverage.sh` (lcov 集計) / `npm run test:coverage` ([SPEC_CICD.md](./SPEC_CICD.md))

### ドキュメント・開発体験 `{@status:s-status-devx}`

正本: [devx_spec.md](./devx_spec.md)

* [x] README (導入、API 要約、品質チェック npm)
* [x] 主要 API のコードコメント
* [x] DocC 形式の API Reference (`S2JSourceList.docc`、`docs:docc`、`lint:docs` / `lint:swift` で生成検証)
* [x] Xcode Preview 用 `Preview Content` (`Sources/.../Preview Content/`)

### アクセシビリティ拡張 `{@status:s-status-a11y}`

正本: [accessibility_spec.md](./accessibility_spec.md)

* [x] VoiceOver (`accessibilityLabel` / `accessibilityValue` / `accessibilityHint`)
* [x] キーボードナビゲーション (矢印キーで選択移動・グループ展開/折りたたみ)
* [x] Dynamic Type (テキストスタイル + `@ScaledMetric` によるアイコン・インデント)

## ゲート外・任意 `{@status:s-status-gates}`

**100% 分母外** (未完了でも `Must` 100% は維持)。

| # | 内容 | 備考 |
| --- | --- | --- |
| G1 | Command+クリック / Shift 範囲選択 | [selection_spec §2.3](./selection_spec.md) 将来検討 |
| G2 | iPad 編集モード (Edit mode) による複数選択 UI | 現状はタップトグルのみ |
| G3 | `Assets.xcassets` | SF Symbols 中心で当面不要の可能性 |
| G4 | Xcode Archive / Notarize の配布自動化 | §3.8.3のタグ前 npm ゲート、`build:release` は実装済み。Notarize 等は未 |
| G5 | GitHub Actions `workflow_dispatch` 手動起動 | runner 枯渇時の運用改善 ([SPEC_CICD.md §8](./SPEC_CICD.md)) |

**補足:** 上表 [スナップショット](#status-s-h005) の要約は [SPEC.md §11.4](./SPEC.md) のカテゴリー加重。本チェックリストは上記§の機械的な `[x]` 比率 (**45/45**) を正本とします。

---

## スナップショット (カテゴリー別) `{@status:s-h005}`

[SPEC.md §11.4](./SPEC.md) と同期した要約 (2026-12-18時点)。完了条件の機械集計は [§100% チェックリスト](#status-s100) を参照。

| カテゴリー | 完了率 | 状態 |
| --- | --- | --- |
| コア機能 (階層・選択・検索・編集等) | 100% | D&D 含むコア Must |
| UI コンポーネント | 100% | `SidebarView` ほか |
| データモデル・サービス | 100% | `SourceItem` / `SourceListService` / `SelectionManager` |
| リソース (Localizable) | 50% | `Assets.xcassets` 未 |
| テスト (UT / UI / Snapshot) | 100% | UT + フロー UT + Snapshot + 行カバレッジ70% ゲート |
| CI/CD | 85% | 4ワークフロー、ローカル npm ゲート、手動タグリリース運用。Archive / Notarize 自動化は未 ([SPEC.md §11.4](./SPEC.md)) |
| ドキュメント | 100% | README + `docs/` + DocC + Preview + `lint-docs` |
| アクセシビリティ | 100% | VoiceOver / キーボード / Dynamic Type |
| **全体 (概算)** | **100%** | チェックリスト全項目完了 |

## 機能スナップショット `{@status:s-h006}`

| 領域 | 状態 | メモ |
| --- | --- | --- |
| 階層表示・展開/折り畳み | ✅ | `DisclosureGroup` |
| 単一/複数選択 (タップ) | ✅ | `SelectionManager` + 行タップ ([selection_spec](./selection_spec.md) §2.5) |
| Command+Shift / iPad 編集モード複数選択 | ❌ | 将来検討 |
| 検索フィルター | ✅ | [search_spec](./search_spec.md) |
| インラインリネーム | ✅ | `InlineEditorView` |
| コンテキストメニュー | ✅ | デフォルト + ビルダ |
| ドラッグ & ドロップ | ✅ | `allowsDragAndDrop` + `moveItem` / `itemsMoved` |
| SampleApp (macOS) | ✅ | Periphery (`lint-periphery.sh`) |
| GitHub Actions `Swift Test` | ✅ | `test-macos` と `test-ios` 並列 (§1.4) |
| 見出しタグ (`{@doc:slug}`) | ✅ | [specs.md §見出しタグ](./specs.md) |
| タグリリース (手動) | ✅ | `npm run release:*` / `version:sync`、GitHub Release `v` 付き title (§3.8.3) |

---

## 直近マイルストーン `{@status:s-h007}`

| 版 | 内容 |
| --- | --- |
| 2.0.22 | スナップショット `macos-26` 正本、`project.yml` + SnapshotTesting、lcov カバレッジ |
| 2.0.28 | `build-release.sh` / `npm run build:release`、`project.yml` Release デフォルト |
| 2.0.29 | `swift-quality.yml` 分離、`swift-deps.sh` / `swift:ncu*` |
| 2.0.30 | `lint-periphery.sh`、依存なしリポ向け `swift-deps` 特例 |
| 2.0.31 | リリース npm (`release:*` / `version:*`)、`lint-docs.sh`・`lint:swift` 内 DocC |
| 2.0.32 | `swift-deps` の `v` 付き tag 対応、仕様同期、GitHub Release 表記統一 (CHANGELOG 参照) |

---

## 進行中・短期 Backlog `{@status:s-backlog}`

[SPEC.md §12.1](./SPEC.md) より (優先度高い順)。

| 項目 | 状態 | メモ |
| --- | --- | --- |
| ドラッグ & ドロップ本実装 | 済 | [drag_drop_spec](./drag_drop_spec.md) |
| UI / Snapshot テスト | 済 | [ui_test_spec.md](./ui_test_spec.md) |
| Preview Content | 済 | [devx_spec.md](./devx_spec.md) |
| DocC API Reference | 済 | `S2JSourceList.docc` / `docs:docc` / 品質ゲート |
| テスト・カバレッジ70% 目標 | 済 | macOS CI で `check-coverage.sh` |
| SPM ライブラリ向けタグ前 npm 運用 | 済 | [SPEC_CICD.md §3.8.3](./SPEC_CICD.md) |
| Archive / Notarize 自動化 | 未 | [SPEC.md §12.2](./SPEC.md) |

---

## 検証・運用 `{@status:s-h008}`

| 手段 | コマンド / 場所 |
| --- | --- |
| ローカル (macOS + 任意 iOS) | `npm run test:local` / `./scripts/test-local.sh` |
| 行カバレッジ70% ゲート | `npm run test:coverage` / `./scripts/check-coverage.sh` |
| CI | `Lint Docs` / `Swift Quality` / `Swift Test` / `record-ui-snapshots` (手動) |
| Swift 品質 | `npm run lint:swift` (SwiftLint → SwiftFormat → DocC → Periphery) |
| SPM 依存 | `npm run swift:ncu` / `swift:ncu:update` / `swift:install` / `swift:pin-diff` (§3.8.2) |
| Release Framework (XcodeGen) | `npm run build:release` / `./scripts/build-release.sh` (§3.8.1) |
| タグリリース運用 | `release:after-spm-update` → commit → `release:before-tag-push` → tag `vX.Y.Z` (§3.8.3) |
| ドキュメント | `npm run lint:docs` (`lint-docs.sh`。macOS で DocC 生成検証) |
| DocC (HTML) | `npm run docs:docc` / `lint:swift` 内 / `./scripts/build-docc.sh` |

## 関連 `{@status:s-h009}`

* 仕様の入口: [specs.md](./specs.md)
* 要件ハブ: [SPEC.md](./SPEC.md)