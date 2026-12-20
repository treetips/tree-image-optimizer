import AVFoundation
import Foundation

/// サウンドの一覧取得と再生。Flutter版 SoundService に対応する。
/// ユーザーサウンドは設定したフォルダから読み、同梱サンプルはフォールバックに使う。
nonisolated final class SoundService: Sendable {
    let bundledBaseURL: URL?
    let userBaseURL: URL
    /// 旧既定フォルダ（設定ディレクトリ配下の sounds）。既存ユーザーの配置を壊さないための互換用。
    let legacyUserBaseURL: URL
    private let respectsLegacyDefault: Bool

    init(bundledBaseURL: URL? = nil, userBaseURL: URL? = nil, paths: AppPaths = AppPaths()) {
        self.bundledBaseURL = bundledBaseURL
        self.legacyUserBaseURL = paths.userSoundsURL
        self.respectsLegacyDefault = userBaseURL == nil
        if let userBaseURL {
            self.userBaseURL = userBaseURL
        } else {
            // 既定の基準はOSのミュージックフォルダ（旧フォルダへの互換は defaultUserFolder で判定する）。
            self.userBaseURL =
                FileManager.default.urls(for: .musicDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Music", isDirectory: true)
        }
    }

    /// 既定のユーザーサウンドフォルダ（保存値が空の場合に使う）。
    /// 旧フォルダ（設定ディレクトリ配下）に実体がある既存ユーザーはそちらを既定とし、
    /// それ以外はOSのミュージックフォルダ配下を既定とする。
    func defaultUserFolder(success: Bool) -> URL {
        let folderName = success ? "success" : "error"
        if respectsLegacyDefault {
            let legacy = legacyUserBaseURL.appendingPathComponent(folderName, isDirectory: true)
            if FileManager.default.fileExists(atPath: legacy.path) {
                return legacy
            }
        }
        return userBaseURL.appendingPathComponent(folderName, isDirectory: true)
    }

    /// 保存パスから実効フォルダを解決する。空文字は既定フォルダを表す。
    func userFolder(path: String, success: Bool) -> URL {
        path.isEmpty ? defaultUserFolder(success: success) : URL(fileURLWithPath: path, isDirectory: true)
    }

    /// 種別ごとの同梱サンプル既定名。
    func defaultSampleName(success: Bool) -> String {
        success ? "decision49.mp3" : "beep1.mp3"
    }

    /// 同梱サウンドの基準ディレクトリ候補。
    func bundledBaseCandidates() -> [URL] {
        if let bundledBaseURL { return [bundledBaseURL] }
        var candidates: [URL] = []
        // アプリバンドル同梱のassetsを最優先にする。
        if let resources = Bundle.main.resourceURL {
            candidates.append(resources.appendingPathComponent("assets/sounds", isDirectory: true))
        }
        let fm = FileManager.default
        let dev = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
            .appendingPathComponent("assets/sounds", isDirectory: true)
        return candidates + [dev]
    }

    /// 成功・失敗それぞれの選択肢を返す。上部に同梱、その後にユーザー配置。
    func listSounds(success: Bool, userFolderURL: URL) -> [SoundOption] {
        listBundled(folder: success ? "success" : "error") + (listUser(in: userFolderURL) ?? [])
    }

    func listBundled(folder: String) -> [SoundOption] {
        for base in bundledBaseCandidates() {
            let dir = base.appendingPathComponent(folder, isDirectory: true)
            let files = listSoundFiles(in: dir)
            if !files.isEmpty {
                return files.map {
                    SoundOption(name: $0.lastPathComponent, isBundled: true)
                }.sorted { $0.name < $1.name }
            }
        }
        return []
    }

    /// 指定フォルダのユーザーサウンド一覧。列挙に失敗した場合は nil を返す。
    /// 呼び出し側は nil のときに現在の選択を保持すること。空フォルダは空配列として区別する。
    func listUser(in folderURL: URL) -> [SoundOption]? {
        listSoundFiles(in: folderURL, optional: true)?.map {
            SoundOption(name: $0.lastPathComponent, isBundled: false)
        }.sorted { $0.name < $1.name }
    }

    /// 選択中のサウンドが一覧に無い場合は先頭で補正する。
    func resolveSelected(_ current: String, options: [SoundOption]) -> String {
        if options.isEmpty { return current }
        if options.contains(where: { $0.name == current }) { return current }
        return options[0].name
    }

    /// 変換終了時に再生するサウンドを決定する。
    /// ランダム有効時はユーザーフォルダのファイルのみから抽選し、無い場合はサンプルへ寄せる。
    /// ランダム無効時は選択中のユーザーファイルが存在すればそれを、無ければサンプルを返す。
    func resolvePlaybackOption(
        success: Bool, name: String, random: Bool, userFolderURL: URL
    ) -> SoundOption? {
        let userFiles = listUser(in: userFolderURL) ?? []
        if random, let chosen = userFiles.randomElement() {
            return chosen
        }
        if !random, let user = userFiles.first(where: { $0.name == name }) {
            return user
        }
        return sampleOption(success: success, preferredName: name)
    }

    /// 同梱サンプルの解決。希望名が同梱にある場合はそれを、無ければ既定サンプルを返す。
    private func sampleOption(success: Bool, preferredName: String) -> SoundOption? {
        let bundled = listBundled(folder: success ? "success" : "error")
        if let preferred = bundled.first(where: { $0.name == preferredName }) {
            return preferred
        }
        if let fallback = bundled.first(where: { $0.name == defaultSampleName(success: success) }) {
            return fallback
        }
        return bundled.first
    }

    /// 再生。AVAudioPlayerを保持して再生終了まで破棄しない呼び出し元で使う。
    func makePlayer(for option: SoundOption, userFolderURL: URL? = nil) -> AVAudioPlayer? {
        let url: URL
        if option.isBundled {
            guard let found = findBundled(name: option.name) else { return nil }
            url = found
        } else {
            let candidates: [URL]
            if let userFolderURL {
                candidates = [userFolderURL.appendingPathComponent(option.name, isDirectory: false)]
            } else {
                candidates = ["success", "error"].map {
                    defaultUserFolder(success: $0 == "success")
                        .appendingPathComponent(option.name, isDirectory: false)
                }
            }
            guard let found = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) else {
                return nil
            }
            url = found
        }
        return try? AVAudioPlayer(contentsOf: url)
    }

    private func findBundled(name: String) -> URL? {
        for base in bundledBaseCandidates() {
            for folder in ["success", "error"] {
                let url = base.appendingPathComponent(folder, isDirectory: true).appendingPathComponent(
                    name, isDirectory: false)
                if FileManager.default.fileExists(atPath: url.path) { return url }
            }
        }
        return nil
    }

    private func listSoundFiles(in dir: URL) -> [URL] {
        listSoundFiles(in: dir, optional: false) ?? []
    }

    private func listSoundFiles(in dir: URL, optional: Bool) -> [URL]? {
        guard
            let contents = try? FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.isRegularFileKey])
        else {
            return optional ? nil : []
        }
        let exts = ["mp3", "wav", "flac", "aac", "ogg"]
        // 拡張子で先に絞ってから実ファイル確認をする。件数の多いフォルダでも列挙を軽くするため。
        return contents.filter { url in
            guard exts.contains(url.pathExtension.lowercased()) else { return false }
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey])
            return values?.isRegularFile == true
        }
    }
}
