# S2J Source List - CI/CD 仕様

## はじめに `{@spec-cicd:s-h001}`

* 本ドキュメントでは、Swift Package「S2J Source List」の CI/CD 仕様を定義します。
* 本プロジェクトの CI/CD 設計は、以下の共通 SPEC に準拠します。
    * [Swift/SwiftUI プロジェクト向け共通仕様｜CI/CD workflow](https://github.com/stein2nd/xcode-common-specs/blob/main/docs/COMMON_SPEC_CICD.md)
* 以下は、本プロジェクト固有の CI/CD 仕様をまとめたものです。
* 詳細な実装状況については、[SPEC.md](SPEC.md) を参照してください。

## 1. 概要 `{@spec-cicd:s1}`

本プロジェクトでは、GitHub Actions を使用して CI/CD パイプラインを構築しています。

### 1.1. 実装状況 `{@spec-cicd:s1-1}`

**実装状況**: ✅ **完全実装済み・テスト成功** - CI/CD ワークフローとローカルテスト・スクリプトの実装完了、GitHub Actions「Swift Test」および「Docs Linter」ワークフローが正常に動作し、直近の実行で成功を確認済み

### 1.2. 基本方針 `{@spec-cicd:s1-2}`

* Swift Package のビルド成果物 (バイナリ / XCFramework) は Git 管理対象外とします。
* Universal Binary 化は SwiftPM のビルド・フェーズで自動処理されます。
* リリース用ビルドは GitHub Actions の CI ワークフローで生成し、Artifacts として管理します。
* CI/CD 環境 (GitHub Actions など) では bash が標準シェルとして使用されます。

### 1.3. ワークフロー構成 `{@spec-cicd:s1-3}`

S2J ライブラリ共通の **4ワークフロー** 構成 ([S2J About Window](https://github.com/stein2nd/s2j-about-window) / [S2J Cozy Brew](https://github.com/stein2nd/s2j-cozy-brew) と同型。ライブラリでは `swift-quality` に **`version-check` は載せない**)。

| ファイル | ジョブ | トリガー | 役割 |
| --- | --- | --- | --- |
| `docs-lint.yml` | `lint-docs` | push / PR (Markdown 等パス) | `npm run lint:docs` |
| `swift-quality.yml` | `lint-swift` | push / PR (`main` / `develop`) | `npm run lint:swift` |
| `swift-test.yml` | `test-macos`、`test-ios` | push / PR (`main` / `develop`) | テスト・カバレッジ、Release ビルド (§1.4) |
| `record-ui-snapshots.yml` | `record-macos` | `workflow_dispatch` のみ | 参照 PNG 記録 (§1.5) |

* **Docs Lint**: `ubuntu-24.04` (`actions/checkout@v6` / Node.js v24)。`lint-docs.sh` は textlint のみ (DocC 生成はスキップ。§3.8)
* **Swift Quality**: `macos-latest`、`lint:swift` (xcodegen → SwiftLint → SwiftFormat → **DocC** → Periphery)
* **Swift Test**: 各ジョブ `macos-26`、Swift v6.3+ / Xcode v26.5系を優先選択

### 1.4. `swift-test.yml` ジョブ構成 `{@spec-cicd:s1-4}`

**2ジョブ** ([s2j-about-window](https://github.com/stein2nd/s2j-about-window) と同型)。1回の workflow あたり `macos-26` を **最大2本** 並列要求し、3本目の独立ジョブは置きません。`concurrency` で同一 ref の重複実行をキャンセルします。

* **`test-macos`**: macOS 向けテスト、Codecov 送信、`swift build -c release` と Artifacts
* **`test-ios`**: iPadOS テストのみ (XcodeGen / `S2JSourceList-iOS`、最小 iOS **v17.6**)。`Package.swift` の最小 macOS **v14.6** / iOS **v17.6**

**静的解析**は別ワークフロー `swift-quality` (`lint-swift`) で担保します。

### 1.5. `record-ui-snapshots.yml` `{@spec-cicd:s1-5}`

* **ジョブ `record-macos`**: `macos-26` 上で `SourceListSnapshotTests` の参照 PNG を記録し、artifact **`ui-snapshot-references`** で `__Snapshots__/` を出力 ([ui_test_spec.md](./ui_test_spec.md))。コミットは開発者が Mac 上で実施。
* **`record-ios`**: なし (参照 OS は macos-26正本、iOS はスナップ実行時 XCTSkip)。

### 1.6. ジョブ統合の背景 (build-release → test-macos) `{@spec-cicd:s1-6}`

v2.0.6リリース時点まで、Swift Test は **3ジョブ**構成でした。

1. `test-macos` と `test-ios` を **並列**実行
2. 両方が成功したあと、3本目の `build-release` が `macos-26` ランナー上で `swift build -c release` を実行

2026-11の v2.0.6向け CI では、`test-macos` / `test-ios` はいずれも成功した一方、**3本目の `build-release` だけがホストランナーを割り当てられず**、約15分待機の末キャンセルされ、ワークフロー全体が failed になりました。ログ上は次のような **GitHub Actions インフラ側** の事象でした (アプリケーションコードやテスト失敗ではありません)。

* `Internal server error` (Correlation ID 付き)
* `The job was not acquired by Runner of type hosted even after multiple attempts`
* Annotation: `Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times.`

`macos-26` は需要が高く、1ワークフローあたり **同時に3本の macOS ジョブ** を要求すると、テスト完了後の追加ジョブでキュー待ちや割り当て失敗が起きやすい、という判断です。

**対応 (v2.0.7):** リリース・ビルドとアーティファクトのアップロードを、すでに `macos-26` 上で Xcode / Swift ツールチェーンが整っている **`test-macos` の末尾ステップ** に移し、1回の workflow あたりの macOS ジョブ数を **3→2** に削減しました。

**トレードオフ (統合期間):** `test-macos` に統合していた間は、**macOS テストが成功した時点** でリリース・ビルドが走り、iOS テストの成否とは連動しませんでした。

**経過 (v2.0.13〜2.0.25):** ランナー待ち回避のため一時的に `test-ios` を `needs: test-macos` で直列化し、リリース・ビルドを `test-ios` 末尾に移していました。

**現行:** [s2j-about-window](https://github.com/stein2nd/s2j-about-window) と同様、`test-macos` / `test-ios` を **並列**、`swift build -c release` と Artifacts は **`test-macos` のみ** (iOS ジョブはテストのみ)。

**付記:** macOS arm64ランナーの capacity Annotation は、ジョブが success であれば **告知** として扱い、リポジトリ側で解消する設定はありません。

**Actions ランタイム (v2.0.7以降の follow-up):** Node.js v20非推奨 Annotation 回避のため、`actions/checkout` / `actions/upload-artifact` / `codecov/codecov-action` を **Node.js v24対応の v6** に更新しています (Codecov 入力は `file` から `files` に変更)。

## 2. ジョブ詳細仕様 `{@spec-cicd:s2}`

### 2.1. test-macos ジョブ `{@spec-cicd:s2-1}`

#### 2.1.1. 概要 `{@spec-cicd:s2-1-1}`

* **目的**: macOS 向けユニットテストとカバレッジを収集します。
* **実行環境**: `macos-26`
* **依存関係**: なし (`test-ios` と並列)

#### 2.1.2. 実行ステップ `{@spec-cicd:s2-1-2}`

* **Checkout**
    * `actions/checkout@v6` (Node.js v24ランタイム) を使用してリポジトリをチェック・アウトします。
* **Setup Xcode**
    * `maxim-lobanov/setup-xcode@v1` を使用して Xcode をセットアップします。
    * **Xcode バージョン**: `26.5` (`swift-tools-version: 6.3` に必要な Swift v6.3+)
* **Force-select Xcode app**
    * ランナー上に存在する Xcode アプリを優先順位 (26.5→26.4.1→26.4→26.3等) で `xcode-select` します。
* **Verify Swift toolchain**
    * Swift v6.2系のみの環境では失敗させ、6.3+ を要求します。
* **Run tests on macOS**
    * `swift test --enable-code-coverage` を実行して、macOS 向けのユニットテストを実行します。
    * `SourceListSnapshotTests` は `GITHUB_ACTIONS` 上の macOS のみ実行 ([ui_test_spec.md](./ui_test_spec.md) §5)。
    * `scripts/export-coverage-xml.sh` で Codecov 用 `.build/coverage/coverage.lcov` を生成 (`llvm-cov export -format=lcov`、テストバイナリは `s2j-source-listPackageTests` にフォールバック可)。
    * `MIN_COVERAGE=70 ./scripts/check-coverage.sh` で lcov から `Sources/S2JSourceList` 行カバレッジを検証します。
* **Upload coverage to Codecov**
    * `codecov/codecov-action@v6` を使用して、テスト・カバレッジを Codecov にアップロードします。
    * **設定**:
        * `files`: `.build/coverage/coverage.lcov`
        * `flags`: `macos`
        * `name`: `macos-coverage`
* **Build release configuration**
    * `swift build -c release` を実行します (独立 `build-release` ジョブは廃止)。
* **Upload build artifacts**
    * `actions/upload-artifact@v6`、アーティファクト名 `s2j-source-list-build` (`.build/release/`)

#### 2.1.3. 期待される結果 `{@spec-cicd:s2-1-3}`

* すべての macOS 向けテスト (UT / UI フロー / `SourceListSnapshotTests`) が成功すること。
* `Sources/S2JSourceList` の行カバレッジが **70%** 以上であること (`check-coverage.sh`)。
* テスト・カバレッジが Codecov に正常にアップロードされること (`.build/coverage/coverage.lcov`)。
* リリース・ビルドが成功し、Artifacts が保存されること。

### 2.2. test-ios ジョブ `{@spec-cicd:s2-2}`

#### 2.2.1. 概要 `{@spec-cicd:s2-2-1}`

* **目的**: iOS/iPadOS 向けユニットテストとカバレッジ収集 (ベストエフォート)。
* **実行環境**: `macos-26`
* **タイムアウト**: `60分` (シミュレーター + iOS テスト)
* **依存関係**: なし (`test-macos` と並列)
* **環境変数**:
    * `LOG_DIR`: `/tmp/gha-ios-logs` (出力ログ保存先)

#### 2.2.2. 実行ステップ `{@spec-cicd:s2-2-2}`

* **Checkout**
    * `actions/checkout@v6` (Node.js v24ランタイム) を使用してリポジトリをチェック・アウトします。
* **Xcode バージョンの選択 (フォールバック付き)**
    * 優先順位に従って、利用可能な Xcode バージョンを選択します。
    * **優先順位**: Xcode v26.5→ v26.1→ v26.0.1→ v16.4.0
    * **実装**: `maxim-lobanov/setup-xcode@v1` を使用し、各バージョンに対して `continue-on-error: true` を設定してフォールバックを実現します。
    * **注意**: 各セットアップ・ステップは失敗を許可し、利用可能な最初のバージョンを使用します。
* **ログディレクトリの作成**
    * `$LOG_DIR` ディレクトリを作成します。
* **環境検出: Xcode / SDKs / Simulators (ログ保存)**
    * Xcode バージョン、利用可能な SDK、シミュレーター・ランタイム、デバイス情報を検出し、ログに保存します。
    * **検出内容**:
        * `xcodebuild -version`
        * `/Applications` ディレクトリの内容
        * `xcodebuild -showsdks`
        * `xcrun simctl list runtimes`
        * `xcrun simctl list devices available`
    * **出力変数**:
        * `xcode_version`: 検出された Xcode バージョン
        * `has_ios_26_1`: iOS v26.1ランタイムが利用可能かどうか
        * `has_ios_26_0`: iOS v26.0ランタイムが利用可能かどうか
        * `has_ios_18_5`: iOS v18.5ランタイムが利用可能かどうか
* **Xcode アプリの強制選択 (優先順位付き)**
    * 優先順位に従って、利用可能な Xcode アプリを強制選択します。
    * **優先順位**:
        * `/Applications/Xcode_26.5.app/Contents/Developer`
        * `/Applications/Xcode_26.5.0.app/Contents/Developer`
        * `/Applications/Xcode_26.1.app/Contents/Developer`
        * `/Applications/Xcode_26.1.0.app/Contents/Developer`
        * `/Applications/Xcode.app/Contents/Developer` (26.5またはその他の可能性)
        * `/Applications/Xcode_26.0.app/Contents/Developer`
        * `/Applications/Xcode_16.4.0.app/Contents/Developer`
    * **実装**: `sudo xcode-select -s` を使用して Xcode を選択します。
    * **フォールバック**: 優先パスが見つからない場合は、`setup-xcode` の選択に依存します。
* **Xcode とランタイムの再検出 (選択後)**
    * Xcode 選択後の状態を再検出し、ログに保存します。
    * **検出内容**:
        * `xcodebuild -version`
        * `xcodebuild -showsdks`
        * `xcrun simctl list runtimes`
        * `xcrun simctl list devices available`
* **Swift Package の検証**
    * `swift package describe --type json` でパッケージ情報を確認します。
    * `swift package resolve` で依存関係を解決します。
* **XcodeGen のインストール**
    * `brew install xcodegen` で XcodeGen をインストールします。
* **Xcode プロジェクトの生成**
    * `project.yml` が存在する場合、`xcodegen generate` で Xcode プロジェクトを生成します。
    * `project.yml` は `S2JSourceListTests-iOS` に SPM `swift-snapshot-testing` (`SnapshotTesting`) をリンクします ([ui_test_spec.md](./ui_test_spec.md))。
    * `SourceListSnapshotTests` は iOS 上では実行時 XCTSkip ですが、**ビルドは必須**です (Swift v6向け iOS 分岐のコンパイルを含む)。
    * **検証**: 生成されたスキーム・ファイル (`S2JSourceList-iOS.xcscheme`) の存在と内容を確認します。
* **シミュレーター・ランタイムとデバイスの選択 (フォールバック付き)**
    * 優先順位に従って、利用可能な iOS シミュレーター・ランタイムとデバイスを選択します。
    * **ランタイム優先順位**: iOS v26.1→ v26.0→ v18.5→ 最初に利用可能な iOS ランタイム
    * **デバイス選択**:
        * まず、選択されたランタイムに対応するデバイスを検索します。
        * 見つからない場合は、優先デバイス名 (`iPhone 17`、`iPhone 16e`、`iPhone 16`、`iPad Air`、`iPad Pro`、`iPad (A16)`) から選択します。
        * それでも見つからない場合は、最初に利用可能な iPhone または iPad を選択します。
    * **出力変数**:
        * `udid`: 選択されたデバイスの UDID
        * `name`: 選択されたデバイスの名前
        * `runtime`: 選択されたランタイム
        * `device_line`: 選択されたデバイスの行
* **シミュレーターの起動 (ポーリング付き)**
    * 選択されたシミュレーターを起動します。
    * **実装**:
        * `xcrun simctl boot` でシミュレーターを起動します。
        * `open -a Simulator` で Simulator アプリを開きます。
        * 最大60回 (約2分) ポーリングして、シミュレーターが起動するまで待機します。
    * **出力変数**:
        * `booted_udid`: 起動されたシミュレーターの UDID
* **デバッグ: デスティネーションとビルド設定の表示**
    * `xcodebuild -showdestinations` で利用可能なデスティネーションを確認します。
    * `xcodebuild -showBuildSettings` でビルド設定を確認します。
    * ログに保存します。
* **ランタイムバージョンの抽出と SDK の自動検出**
    * シミュレーターのランタイム・バージョンを抽出します (例: `iOS 26.0` → `26.0`)。
    * `xcodebuild -showsdks` で利用可能な iOS Simulator SDK を確認します。
    * ランタイム・バージョンと一致する SDK を自動検出します (例: `iphonesimulator26.0` for iOS v26.0)。
    * 完全一致が見つからない場合は、メジャー・バージョンで一致する SDK を検索します。
    * それでも見つからない場合は、任意の `iphonesimulator` SDK を使用します。
* **デスティネーションの構築**
    * `xcodebuild -showdestinations` の出力から、UDID に一致するデスティネーションを検索します。
    * 見つからない場合は、デスティネーションを手動で構築します。
    * **重要**: OS バージョンを指定せず、UDID のみを使用します (`platform=iOS Simulator,id=<UDID>`)。
        * これにより、xcodebuild が自動的に適切な SDK/ランタイムをマッチングします。
        * SDK とランタイムのバージョン不一致の問題を回避します。
* **ビルドとテスト実行 (マルチ・ストラテジー)**
    * 複数のアプローチでテストを実行します。
    * **ストラテジー A**: `xcodebuild test-without-building` (SDK 指定なし、xcodebuild が自動選択)
        * 成功した場合は終了します。
        * 失敗した場合は、ストラテジー A-2に進みます。
    * **ストラテジー A-2**: `xcodebuild test-without-building` (検出された SDK を明示的に指定)
        * 成功した場合は終了します。
        * 失敗した場合は、ストラテジー B に進みます。
    * **ストラテジー B**: `xcodebuild test` (SDK 指定なし、xcodebuild が自動選択)
        * 成功した場合は終了します。
        * 失敗した場合は、ストラテジー B-2に進みます。
    * **ストラテジー B-2**: `xcodebuild test` (検出された SDK を明示的に指定)
        * 成功した場合は終了します。
    * **共通設定**:
        * `-project S2JSourceList.xcodeproj`
        * `-scheme S2JSourceList-iOS`
        * `-destination`: 選択されたデバイス (UDID のみ、OS バージョンは指定しない)
        * `-enableCodeCoverage YES`
        * `-resultBundlePath`: `$LOG_DIR/result.xcresult`
    * **結果バンドルの処理**:
        * テスト実行後、結果バンドルが存在する場合、以下の情報を抽出します。
            * `xcrun xcresulttool get --path "$RESULT_BUNDLE" --format json`: JSON 形式の結果
            * `xcrun xccov view --report "$RESULT_BUNDLE"`: カバレッジ・レポート
* **診断情報のアップロード (アーティファクト)**
    * `actions/upload-artifact@v6` を使用して、診断情報をアーティファクトとしてアップロードします。
    * **アーティファクト名**: `ios-test-diagnostics`
    * **パス**: `$LOG_DIR` (すべてのログファイルを含む)
    * **条件**: `if: ${{ always() }}` (テストが失敗しても実行)
* **カバレッジのアップロード (Codecov) (ベスト・エフォート)**
    * `codecov/codecov-action@v6` を使用して、テスト・カバレッジを Codecov にアップロードします。
    * **設定**:
        * `files`: `.build/coverage/coverage.lcov`
        * `flags`: `ios`
        * `name`: `ios-coverage`
        * `fail_ci_if_error`: `false` (失敗しても CI を継続)
    * **条件**: `if: ${{ always() }}` (テストが失敗しても実行)

#### 2.2.3. 期待される結果 `{@spec-cicd:s2-2-3}`

* すべての iOS/iPadOS 向けユニットテストが成功すること。
* テストカバレッジが Codecov に正常にアップロードされること (失敗しても CI は継続)。
* 診断情報がアーティファクトとして保存されること。

#### 2.2.4. 堅牢性の特徴 `{@spec-cicd:s2-2-4}`

* **Xcode バージョンのフォールバック**: 複数の Xcode バージョンを試行し、利用可能な最初のバージョンを使用します。
* **シミュレーター・ランタイムのフォールバック**: 複数の iOS ランタイムを試行し、利用可能な最初のランタイムを使用します。
* **デバイス選択のフォールバック**: 複数のデバイス名を試行し、利用可能な最初のデバイスを使用します。
* **SDK とランタイムの自動マッチング**: ランタイム・バージョンと一致する SDK を自動検出し、SDK とランタイムのバージョン不一致の問題を回避します。
* **デスティネーション構築の改善**: OS バージョンを指定せず、UDID のみを使用することで、xcodebuild が自動的に適切な SDK/ランタイムをマッチングします。
* **テスト実行のマルチ・ストラテジー**: 複数のアプローチでテストを実行し、いずれかが成功すれば CI を継続します。SDK を指定せずに実行を優先し、xcodebuild の自動選択を活用します。
* **詳細なログ記録**: すべてのステップでログを記録し、アーティファクトとして保存します。
* **診断情報の常時アップロード**: テストが失敗しても診断情報をアップロードし、問題の特定を容易にします。

### 2.3. リリース・ビルド (`test-macos` ジョブ内) `{@spec-cicd:s2-3}`

独立ジョブ `build-release` は **廃止**しています。macOS テストと Codecov のあと、**`test-macos`** で次を実行します。

* **Build release configuration**: `swift build -c release`
* **Upload build artifacts**: `s2j-source-list-build` (`.build/release/`)

**前提**: macOS ユニットテストが成功していること (iOS ジョブの成否とは非連動)。

## 3. ローカルテスト・スクリプト `{@spec-cicd:s3}`

### 3.1. 概要 `{@spec-cicd:s3-1}`

**実装状況**: ✅ **完全実装済み** - `scripts/test-local.sh` の統合版の実装完了

* **スクリプト**: `scripts/test-local.sh`
* **目的**: コミット前に CI/CD と同じテストをローカルで実行します。
* **汎用性**: 他の Swift Package Manager プロジェクトでも使用可能
* **互換性**: CI/CD 環境 (bash) とローカル環境 (zsh) の両方で動作します。

### 3.2. 実行方法 `{@spec-cicd:s3-2}`

* **直接実行**: `./scripts/test-local.sh [オプション]` (macOS では zsh から実行可能)
* **npm スクリプトから実行**: `npm run test:local -- [オプション]`

### 3.3. 設定の優先順位 `{@spec-cicd:s3-3}`

1. コマンドライン引数
2. 自動検出 (Package.swift から)
3. 環境変数
4. デフォルト値

### 3.4. 自動検出の機能 `{@spec-cicd:s3-4}`

* `Package.swift` からパッケージ名とライブラリ名を自動検出
* Xcode プロジェクト名の自動検出 (`.xcodeproj` ディレクトリまたは `project.yml` から)
* iOS シミュレーター・デバイスの自動検出

### 3.5. コマンドライン引数によるカスタマイズ `{@spec-cicd:s3-5}`

* `-s, --scheme-name <name>`: Xcode スキーム名
* `-d, --ios-device <device>`: iOS/iPadOS シミュレーター・デバイス名
* `-v, --ios-version <version>`: iOS/iPadOS 最小バージョン
* `--skip-ios`: iOS/iPadOS テストをスキップ
* `--enable-xcode-project`: Xcode プロジェクト生成とテストを有効化
* `--xcode-project-name <name>`: Xcode プロジェクト名
* `--xcodegen-auto-install`: `xcodegen` を自動インストール
* `-h, --help`: ヘルプを表示

### 3.6. 環境変数によるカスタマイズ `{@spec-cicd:s3-6}`

引数と自動検出が優先されます。

* `SCHEME_NAME`: Xcode スキーム名 (デフォルト: Package.swift から自動検出)
* `IOS_DEVICE`: iOS シミュレーター・デバイス名 (デフォルト: "iPad Pro")
* `IOS_VERSION`: iOS 最小バージョン (デフォルト: "17.6")
* `SKIP_IOS_TESTS`: iOS テストをスキップする場合は "true"
* `ENABLE_XCODE_PROJECT`: Xcode プロジェクト生成とテストを有効化 (デフォルト: `project.yml` が存在する場合に自動有効化)
* `XCODE_PROJECT_NAME`: Xcode プロジェクト名 (デフォルト: 自動検出)
* `XCODEGEN_AUTO_INSTALL`: `xcodegen` を自動インストールする場合は "true" (デフォルト: "false")

### 3.7. 実行内容 `{@spec-cicd:s3-7}`

#### 3.7.1. Swift Package テスト (macOS) `{@spec-cicd:s3-7-1}`

* `swift test --enable-code-coverage` を実行

#### 3.7.2. Xcode プロジェクトの生成とテスト (オプション) `{@spec-cicd:s3-7-2}`

`project.yml` が存在する場合に実行されます。

* `xcodegen generate` で Xcode プロジェクトを生成
* **プラットフォーム専用スキームの自動選択**:
    * macOS テスト実行時: `S2JSourceList-macOS` スキームが存在する場合は自動選択 (macOS ターゲットのみをビルド・テスト)
    * iOS テスト実行時: `S2JSourceList-iOS` スキームが存在する場合は自動選択 (iOS ターゲットのみをビルド・テスト)
    * 専用スキームが存在しない場合は、統合スキーム (`S2JSourceList`) を使用
* `xcodebuild test -project <project> -scheme <scheme> -destination 'platform=macOS'` でテスト実行

#### 3.7.3. iOS/iPadOS シミュレーターの確認とテスト (オプション) `{@spec-cicd:s3-7-3}`

* 利用可能なシミュレーターを確認
* **デバイス ID の取得**: UUID 形式 (8-4-4-4-12) で正しく抽出
* **シミュレーターの起動**: すでに起動済みの場合はスキップ、未起動の場合は自動起動
* iOS/iPadOS 向けビルドの確認 (`swift build -Xswiftc -sdk ... -Xswiftc -target ...`)
* Swift Package として `xcodebuild test` を試行
* Xcode プロジェクトが存在する場合は、Xcode プロジェクトとしても `xcodebuild test` を試行 (プラットフォーム専用スキームを自動選択)

#### 3.7.4. エラー・ハンドリング `{@spec-cicd:s3-7-4}`

* **詳細なエラー・メッセージとデバッグ情報の表示**: 各ステップで適切なログとエラーメッセージを出力

### 3.8. Swift 静的解析 (`swift-quality` / ローカル) `{@spec-cicd:s3-8}`

**CI**: `swift-quality.yml` の `lint-swift` が `npm run lint:swift` を実行 (push / PR)。**ローカル** も同コマンドをコミット前に推奨。テスト実行は `swift-test.yml`。

| スクリプト | 内容 |
| --- | --- |
| `npm run lint:swift` | `xcode:generate` → SwiftLint → SwiftFormat (lint) → `docs:docc` → Periphery (`--strict`) |
| `npm run xcode:generate` | `xcodegen generate` |
| `npm run lint:swiftlint` | `Sources` / `Tests` / `Package.swift` |
| `npm run lint:swiftformat` | `.swiftformat` に従うフォーマット検査 |
| `npm run lint:periphery` | [`scripts/lint-periphery.sh`](../scripts/lint-periphery.sh) → `periphery scan --strict` (Xcode toolchain 固定。`.periphery.yml` の **SampleApp** スキーム) |
| `npm run format:swift` | SwiftFormat で自動整形 |
| `npm run lint:build` / `analyze:swift` | `S2JSourceList-macOS` スキームのビルド / 静的解析 (Xcode デフォルト DerivedData、`CODE_SIGNING_ALLOWED=NO`) |
| `npm run build:release` | `scripts/build-release.sh` — 同スキームを **Release** で `build/DerivedData` に出力 |
| `npm run build:release:clean` | 上記の前に `build/DerivedData` を削除 |
| `npm run version:sync` / `version:check` | [`sync-package-version.mjs`](../scripts/sync-package-version.mjs) — `package.json` `version` ↔ `project.yml` |
| `npm run release:*` / `swift:pin-diff` | [`release-milestones.sh`](../scripts/release-milestones.sh) / [`spm-pin-diff.sh`](../scripts/spm-pin-diff.sh) |
| `npm run release:refresh-xcodeproj` / `release:check-commit-paths` | ビルド後の `xcodegen` 正規化とタグ前の `project.yml` / `Package.resolved` / CHANGELOG 差分確認 (`.xcodeproj` は Git 追跡外) |
| `npm run test:coverage` | `scripts/check-coverage.sh` — 行カバレッジ70% ゲート ([ui_test_spec.md](./ui_test_spec.md)) |
| `npm run docs:docc` | `scripts/build-docc.sh` — DocC HTML ([devx_spec.md](./devx_spec.md)) |
| `npm run lint:docs` | [`scripts/lint-docs.sh`](../scripts/lint-docs.sh) — textlint (README / CHANGELOG / `docs/` / `S2JSourceList.docc`)。Swift あり環境では続けて `docs:docc` で `.build/docs/S2JSourceList/` を生成検証。Ubuntu の `docs-lint.yml` は DocC をスキップ |
| `docs:heading-tags` | 見出しタグ (`specs.md` 規約) |
| `npm run swift:ncu` / `swift:ncu:update` / `swift:install` | SPM 依存の確認・更新 (`scripts/swift-deps.sh`。§3.8.2) |

設定ファイル: `.swiftlint.yml`、`.swiftformat`、`.swift-version`、`.periphery.yml`。

**Periphery と swiftly (ローカル):** コンパイラの正本は **Xcode**。`lint:periphery` は `scripts/lint-periphery.sh` で toolchain / IndexStore を固定 (swiftly の PATH 衝突を回避。CI `swift-quality.yml` と同型)。シェルは `.zprofile` → `.zshrc` でそろえ、`.zshrc` 末尾で Xcode toolchain を PATH 先頭に (詳細は [S2J Cozy Brew `dependency_updates.md`](https://github.com/stein2nd/s2j-cozy-brew/blob/main/docs/dependency_updates.md) Periphery 節)。**リポ内の `swiftly use` は `.swift-version` を書き換える**ので注意。

`project.yml` の `options.defaultConfig: Release` により、`-configuration` 未指定の `xcodebuild` (`lint:build` / `analyze:swift` 等) は **Release** を選びます。DerivedData は Xcode デフォルトです。リポジトリ直下 `build/DerivedData` に Framework を固定出力するのは §3.8.1の `build:release` です。

#### 3.8.1. ローカル Release ビルド (XcodeGen Framework) `{@spec-cicd:s3-8-1}`

SPM の `swift build -c release` (`.build/release/`) に加え、XcodeGen 経由の Release Framework をリポジトリ直下 `build/DerivedData` に固定します。タグ前・ホスト ([S2J Cozy Brew](https://github.com/stein2nd/s2j-cozy-brew) 等) 取り込み前の検証、Acknowledgements 用 checkouts をそろえる運用向けです (詳細は `scripts/build-release.sh` 先頭コメント)。

成果物: `build/DerivedData/Build/Products/Release/S2JSourceList.framework`。`DERIVED_DATA` で導出先を上書きできます。

ビルド成功後は [`refresh-committed-xcodeproj.sh`](../scripts/refresh-committed-xcodeproj.sh) を呼び、`project.yml` から `.xcodeproj` を再生成します (本リポは `*.xcodeproj` を Git 追跡しないが、ローカル正規化と SPM 更新後の手順とそろえる)。

#### 3.8.2. SPM 依存 (`swift-deps.sh`) `{@spec-cicd:s3-8-2}`

[Cozy Brew dependency_updates](https://github.com/stein2nd/s2j-cozy-brew/blob/main/docs/dependency_updates.md) § SPM と同型。実装正本は [`scripts/swift-deps.sh`](../scripts/swift-deps.sh)。

| サブコマンド | npm | 役割 |
| --- | --- | --- |
| `check` | `swift:ncu` | `git ls-remote` で最新 tag / `branch: "main"` の先端と `Package.swift`・`Package.resolved` を比較。更新候補があれば終了コード **1** |
| `update` | `swift:ncu:update` | `from:` だけを最新 tag に書き換え (下記) → `install` |
| `install` | `swift:install` | reset (任意) → `Package.resolved` 削除 → `swift package update` → Xcode 側にコピー |

* **本リポ:** テスト用 `swift-snapshot-testing` の `from:` のみが `update` の書き換え対象
* **`check` の tag 解釈:** `git ls-remote --tags` の `X.Y.Z` / **`vX.Y.Z` の両方**を SemVer として扱い最大を選ぶ (S2J リポは Git tag を `v` 付きに統一、§3.8.3の GitHub Release 表記と同じ前提)
* **`update` の `from:`:** 上記で得た最新 tag の **先頭 `v` を除いた**文字列を `Package.swift` に書く (SPM の `from:` 慣例)
* **`branch:` 依存** (ホストが S2J ライブラリを `branch: "main"` で取る場合など): `check` は pin の revision と `refs/heads/main` を比較。参考として **`latest tag:` 行を常に表示** (`✓` / `↑` どちらでも。Git tag は `vX.Y.Z` / `X.Y.Z` 両対応)。`update` は manifest を変更しない (`branch` 追従のまま `install` のみ)。出力例は [Cozy Brew dependency_updates §swift:ncu 表示例](https://github.com/stein2nd/s2j-cozy-brew/blob/main/docs/dependency_updates.md#swiftncu-の表示例-branch-main)
* `swift:install` / `update`: `project.yml` の `name` から Xcode 側 `Package.resolved` をコピー (`.xcodeproj` 未生成時はスキップ)
* **ツールチェーン:** `xcode-select` 利用可能時は `env -u TOOLCHAINS xcrun swift` (swift.org 単体 toolchain と Xcode SDK の不整合回避)
* **reset:** `.build` 使用中は事前スキップ。`swift package reset` 失敗時も `Package.resolved` 削除 + `swift package update` で続行 (`SWIFT_DEPS_RESET_STATUS` が `ok` 以外なら完了メッセージで再実行を促す)
* `SWIFT_DEPS_SKIP_RESET` / `SWIFT_DEPS_VERBOSE`: 正本は上記 Cozy Brew § SPM
* **外部 `.package` なしリポ** (S2J 横展開、[s2j-maintenance-store](https://github.com/stein2nd/s2j-maintenance-store) 等): `Package.swift` に `.package(` がない場合、`swift:ncu` (`check`) は `Package.resolved` がなくても終了コード **0**。`swift:install` は `Package.resolved` を生成せず正常終了。挙動の正本は [Cozy Brew dependency_updates](https://github.com/stein2nd/s2j-cozy-brew/blob/main/docs/dependency_updates.md) の check / install 節
* `swift:update` / `swift:resolve` / `swift:show-deps`: `swift package` の薄いラッパー。`swift:pin-diff` は `Package.resolved` の pin 差分表示 (Cursor 補助)

#### 3.8.3. リリース・バージョン同期 (ライブラリ) `{@spec-cicd:s3-8-3}`

[S2J Cozy Brew](https://github.com/stein2nd/s2j-cozy-brew) / [About Window](https://github.com/stein2nd/s2j-about-window) 横展開。**本リポは SPM ライブラリ** のため `ack.config.json` はなく、`release-milestones.sh` の Ack / `upload-github-release` はスキップまたは未使用。配布成果物は §3.8.1の Release **Framework**。

| npm | 実体 | 用途 |
| --- | --- | --- |
| `version:check` / `version:sync` / `version:bump-build` | [`sync-package-version.mjs`](../scripts/sync-package-version.mjs) | `package.json` `version` → `project.yml` 各ターゲットの `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` (`version:sync` 後に `xcodegen`)。**`package-lock.json` ルートのバージョン** も [`sync-package-lock-version.mjs`](../scripts/sync-package-lock-version.mjs) で追随 |
| `release:after-spm-update` | [`release-milestones.sh`](../scripts/release-milestones.sh) | `swift:ncu` → `xcode:generate` → `lint:build` → `refresh-committed-xcodeproj` |
| `release:before-release-build` | 同上 | `version:check` → `swift:ncu` (Release ビルド前) |
| `release:build-distribution` / `release:after-release-build` | 同上 | `build:release` 後、コミット候補表示 (`check-release-working-tree --suggest`) |
| `release:before-tag-push` | 同上 | `version:check` → `swift:ncu` → `lint:docs` → 追跡パスがクリーン (`--require-clean`) |
| `release:refresh-xcodeproj` | [`refresh-committed-xcodeproj.sh`](../scripts/refresh-committed-xcodeproj.sh) | `project.yml` から XcodeGen 再生成 |
| `release:check-commit-paths` | [`check-release-working-tree.sh`](../scripts/check-release-working-tree.sh) | タグ前の差分確認 (`--suggest` / `--require-clean`) |
| `swift:pin-diff` | [`spm-pin-diff.sh`](../scripts/spm-pin-diff.sh) | `Package.resolved` の差分要約 |

**タグ前にコミットする追跡パス** ( [`release-commit-lib.sh`](../scripts/release-commit-lib.sh) ): 典型的に `project.yml`、`package.json`、`CHANGELOG.md`、`Package.resolved` (および README / DocC の SPM `from:` など)。`.xcodeproj` は `.gitignore` のため対象外。

**GitHub Release 表記:** タグは `vX.Y.Z`。`gh release create` の `--title` も **`vX.Y.Z`** とし、[About Window](https://github.com/stein2nd/s2j-about-window/releases) など他 S2J リポの Releases 一覧とそろえる (`--title "2.0.31"` のように v なしにしない)。`release:before-tag-push` 成功時のヒントも同形式 (`release-milestones.sh`)。

### 3.9. CI/CD との整合性 `{@spec-cicd:s3-9}`

* **macOS テスト**: `swift test --enable-code-coverage` を実行 (CI/CD と同じ)
* **iOS テスト**: Xcode プロジェクトの生成、シミュレーターの起動、`xcodebuild test` の実行 (CI/CD と同じ)

## 4. テスト・カバレッジ `{@spec-cicd:s4}`

### 4.1. カバレッジ収集 `{@spec-cicd:s4-1}`

* **macOS**: `swift test --enable-code-coverage` でカバレッジを収集します。
* **iOS**: `xcodebuild test -enableCodeCoverage YES` でカバレッジを収集します。

### 4.1.1. 補助スクリプト `{@spec-cicd:s4-1-1}`

| スクリプト | 役割 |
| --- | --- |
| `scripts/export-coverage-xml.sh` | `llvm-cov export -format=lcov` で `.build/coverage/coverage.lcov` を生成 (Codecov 用) |
| `scripts/check-coverage.sh` | `swift test --enable-code-coverage` 後に lcov を集計し、`MIN_COVERAGE` (デフォルト70) 以上か検証 |
| `scripts/build-docc.sh` | シンボルグラフ生成 + `docc convert` → `.build/docs/S2JSourceList/` (`docs:docc`、`lint:swift` 内) |
| `scripts/lint-docs.sh` | `npm run lint:docs`: textlint + (Swift あり) `build-docc.sh` (§3.8、`docs-lint.yml` は Ubuntu で DocC 省略) |
| `scripts/build-release.sh` | `npm run build:release` / `build:release:clean`: Release Framework を `build/DerivedData` にビルド (§3.8.1) |
| `scripts/swift-deps.sh` | `npm run swift:ncu` / `swift:ncu:update` / `swift:install`: SPM 依存 (§3.8.2) |
| `scripts/lint-periphery.sh` | `npm run lint:periphery` (§3.8) |
| `scripts/sync-package-version.mjs` | `version:check` / `version:sync` / `version:bump-build` (§3.8.3) |
| `scripts/release-milestones.sh` | `npm run release:*` マイルストーン (§3.8.3) |
| `scripts/refresh-committed-xcodeproj.sh` | `release:refresh-xcodeproj`、§3.8.1ビルド後 (§3.8.3) |
| `scripts/check-release-working-tree.sh` | `release:check-commit-paths` (§3.8.3) |
| `scripts/spm-pin-diff.sh` | `npm run swift:pin-diff` (§3.8.2) |
| `scripts/release-commit-lib.sh` | 上記 release 系の共通関数 (`source` 専用。実装正本は [S2J Cozy Brew `release-commit-lib.sh`](https://github.com/stein2nd/s2j-cozy-brew/blob/main/scripts/release-commit-lib.sh)) |

* **npm**: `npm run test:coverage` → `check-coverage.sh` (テスト実行込み)。`npm run docs:docc` → `build-docc.sh`。
* **正本**: カバレッジは [ui_test_spec.md](./ui_test_spec.md)、DocC / Preview は [devx_spec.md](./devx_spec.md)。

### 4.2. カバレッジ・アップロード `{@spec-cicd:s4-2}`

* **サービス**: Codecov
* **macOS カバレッジ**: `flags: macos`、`name: macos-coverage`
* **iOS カバレッジ**: `flags: ios`、`name: ios-coverage`、`fail_ci_if_error: false`

## 5. ビルド成果物 `{@spec-cicd:s5}`

### 5.1. リリース・ビルド `{@spec-cicd:s5-1}`

* **生成ジョブ**: `test-macos` (末尾ステップ)
* **パス**: `.build/release/`
* **形式**: Universal Binary (Swift Package Manager が自動生成)
* **アーティファクト名**: `s2j-source-list-build`

### 5.2. 診断情報 `{@spec-cicd:s5-2}`

* **パス**: `/tmp/gha-ios-logs` (iOS テスト・ジョブのみ)
* **アーティファクト名**: `ios-test-diagnostics`
* **内容**:
    * Xcode バージョン情報
    * SDK 情報
    * シミュレーター・ランタイム情報
    * デバイス情報
    * テスト実行ログ
    * 結果バンドル (`result.xcresult`)

## 6. エラー・ハンドリング `{@spec-cicd:s6}`

### 6.1. テスト失敗時の動作 `{@spec-cicd:s6-1}`

* **macOS テスト**: テストが失敗した場合、ジョブは失敗します。
* **iOS テスト**: テストが失敗した場合、診断情報がアーティファクトとして保存され、CI は失敗します。
* **カバレッジ・アップロード**: iOS テストのカバレッジ・アップロードが失敗した場合でも、CI は継続します (`fail_ci_if_error: false`)。

### 6.2. ビルド失敗時の動作 `{@spec-cicd:s6-2}`

* **リリース・ビルド (`test-macos` 内)**: ビルドが失敗した場合、`test-macos` ジョブは失敗します。

## 7. 実装状況 `{@spec-cicd:s7}`

### 7.1. 完全実装済み機能 `{@spec-cicd:s7-1}`

以下の機能は完全に実装され、テストも完了しています。

* **GitHub Actions ワークフロー**:
    * `swift-test.yml`: Swift Package のテスト (macOS / iOS) とカバレッジ収集、行カバレッジ70% ゲート、macOS リリース・ビルド Artifacts (✅ UT / UI フロー / SnapshotTesting を含む)
    * `swift-quality.yml`: `lint-swift` (✅)
    * `record-ui-snapshots.yml`: `record-macos`、`workflow_dispatch`、`upload-artifact@v6` (✅ UI 参照 PNG 正本)
    * `test-macos` ジョブ: macOS 向けテスト、カバレッジ収集、リリース・ビルドと Artifacts (✅テスト成功)
    * `test-ios` ジョブ: iOS/iPadOS 向けテスト実行とカバレッジ収集 (✅テスト成功、`test-macos` と並列)
        * ランタイム・バージョンの抽出と SDK の自動検出の機能 (✅実装完了)
        * デスティネーション構築の改善 (OS バージョンを指定せず、UDID のみを使用) (✅実装完了)
        * テスト実行の優先順位の最適化 (SDK を指定せずに実行を優先) (✅実装完了)
        * 診断情報の常時アップロード (`if: always()` を追加) (✅実装完了)
    * GitHub Actions 本体: `checkout` / `upload-artifact` / `codecov-action` を **v6 (Node.js v24)** に更新 (✅直近の実行で成功)
    * `docs-lint.yml`: Docs Linter による Markdown 表記揺れ検出 (`ubuntu-24.04` / `setup-node@v5` / Node.js v24) (✅直近の実行で成功)
* **ローカルテスト・スクリプト**:
    * `scripts/test-local.sh`: コミット前に CI/CD と同じテストをローカルで実行 (✅100% 実装完了)
    * 汎用的で、他の Swift Package Manager プロジェクトでも使用可能
    * プラットフォーム専用スキームの自動選択の機能
    * シミュレーター管理の改善 (デバイス ID の取得、起動状態の確認)

### 7.2. 実装完了率 `{@spec-cicd:s7-2}`

**CI/CD**: 100% 実装完了・テスト成功

* GitHub Actions ワークフローとローカルテスト・スクリプトの実装完了
* GitHub Actions「Swift Test」「Docs Linter」ワークフローが正常に動作し、直近実行で成功

## 8. 今後の改善予定 `{@spec-cicd:s8}`

### 8.1. 短期での改善予定 (1-3ヵ月) `{@spec-cicd:s8-1}`

* **iOS カバレッジゲート**: macOS と同様に `check-coverage.sh` を iOS ジョブに適用するか検討します。

### 8.2. 中期での改善予定 (3-6ヵ月) `{@spec-cicd:s8-2}`

* **キャッシュの活用**: Swift Package の依存関係をキャッシュし、ビルド時間を短縮します。
* **`test-ios` 実行時間の短縮**: シミュレーター boot / `xcodebuild` まわりの所要時間 (おおよそ8〜10分) の削減を検討します。

---

## Appendix A: ワークフロー設定の詳細 `{@spec-cicd:s-appendix-a}`

### A.1. トリガー設定 `{@spec-cicd:s-a}`

```yaml
on:
  push:
    branches: [ main, develop ]
  pull_request:
    branches: [ main, develop ]
```

### A.2. ジョブ依存関係と concurrency `{@spec-cicd:s-a-concurrency}`

`test-macos` と `test-ios` は **並列** (相互に `needs` なし)。同一 ref の重複 workflow は `concurrency` でキャンセルします。

```yaml
concurrency:
  group: swift-test-${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  test-macos:
    runs-on: macos-26
  test-ios:
    runs-on: macos-26
```

### A.3. 環境変数 `{@spec-cicd:s-a-2}`

```yaml
test-ios:
  env:
    LOG_DIR: /tmp/gha-ios-logs
```

---

## Appendix B: 参考資料 `{@spec-cicd:s-appendix-b}`

* [GitHub Actions ドキュメント](https://docs.github.com/ja/actions)
* [Swift Package Manager ドキュメント](https://www.swift.org/package-manager/)
* [XcodeGen ドキュメント](https://github.com/yonaskolb/XcodeGen)
* [Codecov ドキュメント](https://docs.codecov.com/)
