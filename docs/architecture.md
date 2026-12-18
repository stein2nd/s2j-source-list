# S2J Source List - アーキテクチャー

## 1. 目的 `{@architecture:s1}`

本ドキュメントは、Swift Package「S2J Source List」のコード構造と各ファイルの責務を明文化します。新機能の追加や変更時に「どこに何を書くか」の判断に利用してください。

## 2. 設計方針 `{@architecture:s2}`

* **レイヤー分離**: Core (モデル・サービス・選択管理) と UI (Views、Platform) を分離し、ビジネスロジックは Swift で実装し SwiftUI と疎結合にする (Observable / Combine ベース)。
* **共有ロジック**: `#if canImport(SwiftUI)` および `#if os(macOS)` / `#if os(iOS)` でプラットフォームを分岐。ViewModel 相当のロジックは Core に集約し共通化する。
* **プラットフォーム固有**: macOS は `AppKitBridge` で AppKit カラー取得。iPadOS は `iPadOptimizations` でレイアウト定数を提供し、リストスタイルは `SidebarView` 内で `.listStyle(.insetGrouped)` を指定する。
* **カスタマイズ**: `SidebarView` のイニシャライザ引数や ViewModifier で拡張可能にする。

## 3. ディレクトリ・ファイルと責務 `{@architecture:s3}`

```
Sources/S2JSourceList/
├── Core/
│   ├── Models/
│   │   └── SourceItem.swift        # データモデル (title, icon, badge, children, isEditable, metadata)
│   ├── Selection/
│   │   └── SelectionManager.swift  # 選択状態管理 (単一/複数選択、選択履歴、プログラム的選択)
│   └── Services/
│       └── SourceListService.swift # データ供給、rootItems、rename/expand/collapse、moveItem、itemsMoved
├── UI/
│   ├── Views/
│   │   ├── SidebarView.swift       # メインのサイドバーコンポーネント、検索・展開・コンテキストメニュー
│   │   ├── SourceRowView.swift     # 行のレンダラー、カスタムコンテンツ対応
│   │   └── InlineEditorView.swift  # インライン編集ビュー (リネーム)
│   └── Platform/
│       ├── macOS/
│       │   └── AppKitBridge.swift  # AppKit カラー取得、NSOutlineView 挙動の参考
│       └── iPadOS/
│           └── iPadOptimizations.swift # iPadOS 向け最適化
├── Utils/
│   ├── SourceListDragDrop.swift    # D&D 用 UUID 文字列ペイロード (s2j-source-item:)
│   ├── SourceListOutline.swift     # 表示アウトライン (`visibleItems` / `selectableItemIds` / `filterItems`)
│   ├── SourceListKeyboardNavigation.swift # 矢印キー用の次 ID・展開判定・コンテキスト行
│   ├── IconProvider.swift          # アイコン提供ユーティリティ
│   └── Bundle+Module.swift         # Bundle.module の代替実装 (Xcode プロジェクト用)
├── S2JSourceList.docc/              # DocC カタログ (ランディング + Getting Started)
├── Preview Content/                # `SourceListPreviewData`、コンポーネント用 `#Preview`
└── Resources/                      # Localizable.strings (Base, en, ja)
```

| ファイル | 責務 | 関連 spec |
| --- | --- | --- |
| `SourceItem.swift` | 表示アイテムのデータモデル。`Identifiable`, `Equatable`。title、icon、badge、children、isEditable、metadata。 | — |
| `SelectionManager.swift` | 選択状態の管理。単一/複数選択モード、selectedItemIds、selectionHistory、selectItem / deselectItem / toggleSelection。 | [selection_spec.md](./selection_spec.md) |
| `SourceListService.swift` | データ供給。`rootItems`、CRUD、展開、`moveItem` / `isDescendant`。Publisher: `itemsChanged`、`itemRenamed`、`itemDeleted`、**`itemsMoved`**。 | [drag_drop_spec.md](./drag_drop_spec.md) |
| `SourceListDragDrop.swift` | D&D のドラッグペイロード生成・パース (モジュール内部)。 | [drag_drop_spec.md](./drag_drop_spec.md) |
| `SidebarView.swift` | メイン UI。検索、階層、コンテキストメニュー、選択・編集、矢印キー。`allowsDragAndDrop` 時は `SourceListRowDragDropModifier`。 | [selection_spec.md](./selection_spec.md), [search_spec.md](./search_spec.md), [drag_drop_spec.md](./drag_drop_spec.md), [accessibility_spec.md](./accessibility_spec.md) |
| `SourceListOutline.swift` | 展開状態にもとづく平坦な表示順、検索フィルター (`filterItems`)。キーボードナビ用。 | [search_spec.md](./search_spec.md), [accessibility_spec.md](./accessibility_spec.md) |
| `SourceListKeyboardNavigation.swift` | 選択可能 ID 列上の前後移動、グループ展開判定、キーボードのコンテキスト行。 | [accessibility_spec.md](./accessibility_spec.md) |
| `SourceRowView.swift` | 行描画。アイコン・バッジ・`customContent`、`@ScaledMetric`、VoiceOver ラベル/ヒント/識別子。 | [accessibility_spec.md](./accessibility_spec.md) |
| `InlineEditorView.swift` | 行内編集 UI。TextField によるリネーム、コミット/キャンセル。 | [selection_spec.md](./selection_spec.md) |
| `AppKitBridge.swift` | macOS 専用。AppKit のカラー取得、必要に応じて NSOutlineView の挙動を参考にした微調整。 | — |
| `iPadOptimizations.swift` | iPadOS 専用。行高・インデント・アイコンサイズ等のデフォルト定数。 | — |
| `IconProvider.swift` | SF Symbol / アセットからのアイコン提供。 | — |
| `Bundle+Module.swift` | SwiftPM の `Bundle.module` が使えない Xcode プロジェクト向けの代替実装。 | — |

## 4. 層境界とデータフロー `{@architecture:s4}`

* **SourceItem ツリー** → `SourceListService.rootItems` が保持。
* **SidebarView** は `SourceListService` と `SelectionManager` を `@ObservedObject` で参照。
* **選択変更** → `SelectionManager.selectionChanged` (PassthroughSubject) でホストに通知。
* **編集・削除** → `SourceListService` の `renameItem` 等を経由し、必要に応じて Publisher で通知。
* **ドラッグ & ドロップ** → `SidebarView.handleDrop` が `SourceListService.moveItem` を呼び出し、`itemsMoved` でホストに通知。詳細は [drag_drop_spec.md](./drag_drop_spec.md)。
* **検索** → `SidebarView` の `searchText` → `SourceListOutline.filterItems` → `filteredItems` として表示 ([search_spec.md](./search_spec.md))。

## 5. プラットフォーム分岐のルール `{@architecture:s5}`

* **macOS のみ**: `AppKitBridge`、`SidebarListStyle()`、`Color(NSColor.xxx)`。
* **iPadOS のみ**: `iPadOptimizations` (定数)、`SidebarView` の `.listStyle(.insetGrouped)`。複数選択は macOS と同様 `allowsMultipleSelection` + `toggleSelection` (編集モード UI は未実装)。
* **共通**: `SourceItem`、`SourceListService`、`SelectionManager`、`SidebarView` 本体、`SourceRowView`、`InlineEditorView`、検索ロジック。

## 6. リポジトリ直下の補助ターゲット (XcodeGen) `{@architecture:s6}`

Swift Package 本体 (`Sources/`) に加え、Xcode プロジェクト向けに次を配置しています。

| パス | 役割 |
| --- | --- |
| `project.yml` | XcodeGen 定義。`S2JSourceList-macOS` / `S2JSourceList-iOS` フレームワーク、ユニットテスト、**SampleApp** スキーム。`defaultConfig: Release` と `configs` (Debug / Release)。テストターゲットは SPM `swift-snapshot-testing` (`SnapshotTesting`) にリンク。最小 OS は macOS **14.6** / iOS **17.6** (`settings.base` 構成)。 |
| `SampleApp.swift` | macOS の最小デモアプリ (`NavigationSplitView` + `SidebarView`)。手動での動作確認および Periphery 用ビルドに使用。 |
| `.periphery.yml` | 未使用コード検出。**SampleApp** スキームを対象 (`lint:periphery`)。 |
| `Tests/S2JSourceListTests/` | UT、UI フロー、スナップショット。SPM (`Package.swift`) と XcodeGen (`project.yml`) の両方で `SnapshotTesting` にリンク。画像比較は macOS CI のみ。 |
| `scripts/build-docc.sh` | DocC HTML 生成 ([devx_spec.md](./devx_spec.md))。 |
| `scripts/lint-docs.sh` | `lint:docs` — textlint (`S2JSourceList.docc` 含む) + (Swift あり) `build-docc.sh`。CI `docs-lint` は Ubuntu で DocC 省略 ([SPEC_CICD.md](./SPEC_CICD.md) §1.3 / §3.8)。 |
| `scripts/build-release.sh` | Release の `S2JSourceList.framework` を `build/DerivedData` に出力 (`npm run build:release`)。[SPEC_CICD.md](./SPEC_CICD.md) §3.8.1。 |
| `scripts/swift-deps.sh` | SPM 依存の確認・更新 (`npm run swift:ncu` 等)。`check`/`update` は Git tag の `v` 有無両対応。`branch:` 依存は revision 追従のみ。本リポは `swift-snapshot-testing` の `from:` のみ。詳細は [SPEC_CICD.md](./SPEC_CICD.md) §3.8.2。 |
| `scripts/lint-periphery.sh` | Xcode toolchain 固定の Periphery (`lint:periphery`)。 |
| `scripts/sync-package-version.mjs` / `release-milestones.sh` ほか | タグリリース前の version 同期、マイルストーン ([SPEC_CICD.md](./SPEC_CICD.md) §3.8.3)。 |

**署名方針 (シミュレーター運用)**: 配布は SPM が正本。`project.yml` に `DEVELOPMENT_TEAM` は書かない。フレームワークとユニットテストは `CODE_SIGN_STYLE: Manual` + `CODE_SIGNING_ALLOWED: NO` + `CODE_SIGN_IDENTITY: ""` でビルド時署名を無効化。iOS ターゲットは `supportedDestinations: [iOS]` と `SDKROOT` / `SUPPORTED_PLATFORMS` を明示し、Xcode の Signing タブが **iOS** 行で表示されるようにする (`CODE_SIGNING_ALLOWED` のみだと macOS ホスト向け表示に紛れることがある)。**Don't Code Sign** 自体は正常。ホストアプリへの組込み時の署名は利用側アプリの責務 ([s2j-about-window](https://github.com/stein2nd/s2j-about-window) の `docs/architecture.md` と同型)。

Swift 静的解析 (`npm run lint:swift`、CI `swift-quality.yml`)、SPM 依存 (`npm run swift:ncu*`)、Release Framework (`npm run build:release`)、カバレッジ (`npm run test:coverage`)、DocC (`npm run docs:docc`) は [SPEC_CICD.md](./SPEC_CICD.md)・[ui_test_spec.md](./ui_test_spec.md)・[devx_spec.md](./devx_spec.md) を参照してください。

## 7. 関連ドキュメント `{@architecture:s7}`

* 仕様の入口: [specs.md](./specs.md)
* プロジェクト概要: [overview.md](./overview.md)
* 実装状況 (要約): [status.md](./status.md)
* 要件、実装状況、Backlog (詳細): [SPEC.md](./SPEC.md)
* 選択・編集ルール: [selection_spec.md](./selection_spec.md)
* 検索ルール: [search_spec.md](./search_spec.md)
* ドラッグ & ドロップ: [drag_drop_spec.md](./drag_drop_spec.md)
* UI / スナップショット・テスト: [ui_test_spec.md](./ui_test_spec.md)
* DocC / Preview: [devx_spec.md](./devx_spec.md)
