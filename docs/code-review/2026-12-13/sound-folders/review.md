# コードレビュー結果

- 日時: 2026-12-13 のレビュー（open-code-review、deepseek-v4.1-flash）
- 対象: feature/sound-folders の未コミット差分

## 指摘と採否

### 列挙時にキーを事前取得していない（performance・low）

- 採用。includingPropertiesForKeys へ .isRegularFileKey を戻した。

### SettingsStore のコメントが旧既定パス（documentation・low）

- 採用。コメントを ~/Music/success・~/Music/error に合わせた。

### 既定フォルダ変更で既存ユーザーの配置サウンドが鳴らなくなる（bug・medium）

- 採用。旧フォルダ（設定ディレクトリ配下の sounds）に実体がある場合はそちらを既定とし、無ければミュージックフォルダを既定とする互換判定を追加した。

### 初回起動時に既定値のフルパスがそのまま入りPickerが空表示になる（bug・medium、2件同旨）

- 採用。読み込み時はファイル名へ正規化したうえで、フォルダが読めた場合は一覧で補正し、読めない場合は同梱名への寄せに留めて選択を保持する形にした。

### 再起動失敗時に閉じたカードが戻らない（bug・medium）

- 採用。再起動失敗で再起動待ちへ戻す箇所で readyCardDismissed を戻すようにした。

### Esc監視がアラート表示中も横取りする／モニタの二重登録（bug・medium）

- 採用。登録前に既存モニタを解除し、アラート表示中はEscを素通しするようにした。
