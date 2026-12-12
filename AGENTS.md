# AGENTS.md

## 共通

- 思考は `英語` で、結果は `日本語` で出力してください。
- 日本語は `natural-japanese` のskillsを活用してください。
- コードにはHow、テストコードにはWhat、コミットログにはWhy、コードコメントにはWhy notを書いてください。

## ドキュメント参照ポリシー

- 技術的決定・変更を行う際は、ローカルの `docs/adr/` に新しいADRファイルを作成して記録してください。`docs/adr/` はgitの管理対象外です。実装が完了したら内容を `docs/design/` 配下へ記録し、ADRを削除してください。棄却・代替済みのADRは移行せず削除してください。

## プロジェクト概要

- SwiftUIによるmacOSデスクトップアプリケーション。
- フォルダ内の画像を一括で最適化する。最適化とは、超解像技術でアップスケールし、エンコードして圧縮すること。
- フォルダを選択 -> アップスケール種別を選択 -> エンコード種別(av1, jpeg-xl)を選択して一括並列変換。

## ドキュメント

- 具体的な `クラス名` や `関数名` を記述しない。 `URL` `パス` は記述しないと場所が不明になるので記述する。
- 他社・他サイトのものを使っている場合、一般的な参照元の情報を記述する（効果音ラボ等）。
- 編集後は `rumdl` でフォーマットする。

## ビルド・テスト・検証方法

- ソースの変更後はlintを実行してコーディング規約を守っていない部分を修正する。
- lint後にフォーマッターでフォーマットする。
- フォーマット後はビルドしてコンパイルエラーが無いことを確認する。
- コードの変更後は必ず上記を実行して確認する。
- 検証のためにアプリを起動した場合、検証終了後は必ずアプリを終了する。
- UIの確認は画面キャプチャやカーソル操作ではなくスナップショット撮影（SnapshotTests）で行い、ユーザーの画面を奪わない。手順は [スナップショット撮影](./docs/design/feature/snapshot-verification.md) を参照。
- markdownを修正した場合は `rumdl` でフォーマットしてlintチェックし、エラーが有れば修正する。
- PRを作成する前に [コードレビュー](./docs/design/code-review.md) する。レビュー対象はSwift関連のみで `.md` 等のドキュメントは不要。

## メンテナンス

- Xcodeのバージョンは `.xcode-version` で管理する。CIはこのファイルを参照してXcodeを選択する。
  - CIのランナーに対応するXcodeバージョンは、[actions/runner-images](https://github.com/actions/runner-images)
    のREADMEに記載の各macOSイメージのReadme（例: `macos-latest` → `images/macos/macos-26-arm64-Readme.md`）の
    「Xcode」テーブルで調査する。イメージ上の最新版が `.xcode-version` より新しければ更新する。
    preview版を含む専用イメージ（`xcode-27` 等）は `macos-latest` が参照しないため対象外とする。
- 依存はSwift Package Manager（Xcodeの `packageProductDependencies`）で管理する。
- Swiftバージョンは `project.pbxproj` の `SWIFT_VERSION`、デプロイメントターゲットは `MACOSX_DEPLOYMENT_TARGET`（現行: macOS 26.0）で維持する。
- Swift/Xcodeはホストコンピューターにインストール済みであることを前提とする。

## コーディング規約

- コミットメッセージは [Conventional Commits](https://www.conventionalcommits.org/ja/v1.0.0/) に準拠し、日本語で記述。Pull Requestのタイトルも同様。
- mainブランチへの直接pushは禁止。必ずfeatureブランチからPRを作成。

## 禁止事項

- .envファイルの内容をコミット・表示しないこと。
- 既存のテストを削除しないこと。
- こちらからの指示が無い場合はgitの操作は行わないこと。
