# セキュリティ診断

GitHub Actions の `.github/workflows/security.yml` で診断します。すべてのジョブは `ubuntu-latest` ランナーで実行し、Xcode ビルドには依存しません。いずれのツールも検出時に失敗するブロッキング条件です。

## 実施場所とタイミング

- 実施場所は GitHub Actions の `.github/workflows/security.yml` です。
- 実行の契機は`main` への push、pull request、週次（月曜 06:30 UTC）、手動実行です。

## 診断ツール

### Gitleaks

- 目的はリポジトリ履歴に混入したシークレットを検出することです。
- 対象は全履歴です。チェックアウト時に `fetch-depth: 0` で全履歴を取得します。
- 失敗条件は、リークが検出されたときです。
- 使用する Action は `gitleaks/gitleaks-action@v3` です。

### Semgrep

- 目的はセキュリティ監査とシークレット検出です。
- 対象はリポジトリ全体です。
- 設定は`p/security-audit` と `p/secrets` を指定し、`--error` で実行します。版は 1.190.0 に固定しています。
- 失敗条件は、検出があるときです。

### Trivy

- 目的は脆弱性、シークレット、設定ミスの検出です。
- 対象はファイルシステム全体です。`vuln`、`secret`、`misconfig` を検査します。
- 失敗条件は、CRITICAL または HIGH が検出されたときです。修正不能な脆弱性は除外します。
- 版は`aquasecurity/trivy-action@v0.36.0` を使用し、Trivy は v0.77.0 に固定しています。

### MobSFScan

- 目的はSwift ソースに iOS 向けルールを適用することです。Semgrep を主とし、こちらは補助ツールとして位置づけます。
- 対象は `TreeImageOptimizer/TreeImageOptimizer` 配下の Swift ソースです。
- 失敗条件は、警告以上が検出されたときです。
- 版は 1.2.0 です。現行の Swift 記法の一部はパーサが読み取れないため、網羅性は限定的です。

## 導入していないツールと理由

- ZAP は導入していません。サーバーを提供しない macOS GUI アプリであり、DAST の対象 URL が存在しないためです。
- osv-scanner は導入していません。外部の SwiftPM 依存がなく、`Package.resolved` が存在しないため、現状では常時失敗します。外部依存を追加して `Package.resolved` が生成された時点で、`google/osv-scanner-action` の reusable workflow（v2.8.0）を追加する予定です。

## シークレット検出の設定

- このプロジェクトには `.gitleaks.toml` はありません。
- Gitleaks はデフォルトルールのみで実行します。

## 導入時の検証

- ローカル検証ではgitleaks で全履歴 100 コミット、リークなしでした。semgrep は 0 件、trivy は 0 件、mobsfscan は警告以上 0 件でした。
- actionlint とシェルチェックも通過しました。
- GitHub Actions での初回実行はまだ検証していません。
