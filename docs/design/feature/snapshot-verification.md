# スナップショット撮影

## 目的

- エージェントがUIを確認する際にカーソル操作や画面キャプチャを使い、ユーザーの作業中の画面と競合しないようにするための検証方法です。

## 撮影方法

- SnapshotTests（TreeImageOptimizerTests）が ImageRenderer で対象ビューを描画し、.build/snapshots へPNGを出力します。
- 実行コマンド:

  xcodebuild -project TreeImageOptimizer/TreeImageOptimizer.xcodeproj -scheme TreeImageOptimizer -configuration Debug -derivedDataPath .build/derivedData test -only-testing:TreeImageOptimizerTests/SnapshotTests
- 生成物は .build/snapshots 配下のPNGで、ファイルを読んで確認します。カーソル移動も画面全体のキャプチャも行いません。

## 制限

- ScrollView の中身は ImageRenderer では描画されないため、SettingsView と AboutView は ScrollView の中身を content として切り出して撮影します。
- テキストフィールドやリンク等のAppKitコントロールは ImageRenderer では空欄表示になります。配置と大きさの確認までを目的とし、入力値の表示確認には使えません。
- ウィンドウ全体の撮影（ScreenCaptureKitやビットマップキャッシュ）は、画面収録権限が必要なこととSwiftUIのレイヤ描画が取得できないことから採用しませんでした。
