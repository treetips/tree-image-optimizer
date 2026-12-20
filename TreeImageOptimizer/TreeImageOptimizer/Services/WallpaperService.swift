import Foundation

/// 壁紙選択の特別な値。
nonisolated enum WallpaperSelection {
    /// プルダウン先頭の「背景無し」。画像を表示しない。
    static let noneName = "背景無し"
}

/// 背景画像フォルダの一覧取得と選択解決。
/// 同梱サンプルは使わないため、対象は設定したフォルダ内のファイルだけにする。
nonisolated struct WallpaperService: Sendable {
    /// 対応拡張子。変換済み圧縮形式(jxl/avif/webp)もそのまま背景画像に使える。
    /// ImageIOがネイティブでデコードするため。
    static let supportedExtensions = ["jpg", "jpeg", "png", "jxl", "avif", "webp"]

    /// OSの写真フォルダ（macOSではピクチャ）の絶対パス。フォルダ設定の初期値。
    static var defaultFolderPath: String {
        if let url = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first {
            return url.path
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures", isDirectory: true).path
    }

    /// フォルダ内の画像ファイル名を昇順で返す。列挙に失敗した場合は nil を返す。
    /// 呼び出し側は nil のときに現在の選択を保持すること。空フォルダは空配列として区別する。
    func listWallpapers(in folderURL: URL) -> [WallpaperOption]? {
        listWallpaperFiles(in: folderURL)?.map { WallpaperOption(name: $0.lastPathComponent) }
            .sorted { $0.name < $1.name }
    }

    /// 選択中の壁紙が一覧に無い場合は「背景無し」へ戻す。
    /// 「背景無し」はファイル存在確認なしでそのまま通す。
    func resolveSelected(_ current: String, options: [WallpaperOption]) -> String {
        if current == WallpaperSelection.noneName { return current }
        // 一覧そのものが無い場合は選択を保持する（列挙失敗と選択消失を区別するため）。
        guard !options.isEmpty else { return current }
        if options.contains(where: { $0.name == current }) { return current }
        return WallpaperSelection.noneName
    }

    /// 表示用URLを解決する。
    func fileURL(for name: String, in folderURL: URL) -> URL? {
        let url = folderURL.appendingPathComponent(name, isDirectory: false)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private func listWallpaperFiles(in dir: URL) -> [URL]? {
        guard
            let contents = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [])
        else {
            return nil
        }
        // 拡張子で先に絞ってから実ファイル確認をする。件数の多いフォルダでも列挙を軽くするため。
        return contents.filter { url in
            guard Self.supportedExtensions.contains(url.pathExtension.lowercased()) else { return false }
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
            return values?.isRegularFile == true
        }
    }
}
