# 画面構成

## ガイドライン

以下に準拠します。

- [ヒューマンインターフェイスガイドライン](https://developer.apple.com/jp/design/human-interface-guidelines)
- [Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/liquid-glass)

## カード

- 全画面のカードは共通のLiquid Glassカードで囲みます。濃さ（tintの不透明度）と角丸は共通の定義で一元管理し、場所ごとに値を変えません。調整するときはその定義だけを変更します。
- カードの初期値は透明（tintなし）です。青など色が必要な場所は呼び出し側でtintを上書きします。
- 見出しはガラス枠の外・上に置きます。枠の中に含めると透けで文字が読みにくくなるためです。
