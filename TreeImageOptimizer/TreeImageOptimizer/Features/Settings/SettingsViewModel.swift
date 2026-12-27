import AVFoundation
import AppKit
import Foundation

/// 設定画面の状態と保存。`settings.json` への永続化・一覧取得を配線する。
@Observable
@MainActor
final class SettingsViewModel {
    var showOsNotification: Bool = false {
        didSet { save() }
    }
    var playSound: Bool = false {
        didSet { save() }
    }
    var successSound: String = "decision49.mp3" {
        didSet { save() }
    }
    var errorSound: String = "beep1.mp3" {
        didSet { save() }
    }
    /// 成功時サウンドをランダム再生するか (checkbox label: ランダム)。
    var successSoundRandom: Bool = false {
        didSet { save() }
    }
    /// 失敗時サウンドをランダム再生するか (checkbox label: ランダム)。
    var errorSoundRandom: Bool = false {
        didSet { save() }
    }
    var successSounds: [SoundOption] = []
    var errorSounds: [SoundOption] = []
    /// 成功時サウンドフォルダの絶対パス。入力途中の値では再読み込みせず、保存だけを行う。
    var successSoundFolderPath: String = "" {
        didSet { save() }
    }
    /// 失敗時サウンドフォルダの絶対パス。入力途中の値では再読み込みせず、保存だけを行う。
    var errorSoundFolderPath: String = "" {
        didSet { save() }
    }
    var language: String = "" {
        didSet { save() }
    }
    var appearance: String = AppearanceMode.auto.rawValue {
        didSet { save() }
    }
    var fontSize: String = FontSizeOption.standard.rawValue {
        didSet { save() }
    }
    var wallpaper: String = WallpaperSelection.noneName {
        didSet { save() }
    }
    /// 背景画像フォルダの絶対パス。入力途中の値では一覧を再読み込みせず、保存だけを行う。
    /// 再読み込みは確定時（applyWallpaperFolderPath）と更新ボタン・画面表示時のみに限定する。
    /// Why not didSetで再読み込みするか: テキストフィールドから1文字ずつ書き換えると
    /// 存在しない途中パスで選択中の壁紙が背景無しへリセット・保存されてしまうため。
    var wallpaperFolderPath: String = WallpaperService.defaultFolderPath {
        didSet { save() }
    }
    var wallpaperRandom: Bool = false {
        didSet {
            save()
            updateWallpaperShuffleTimer()
        }
    }
    var wallpaperShuffleInterval: Int = 1 {
        didSet {
            save()
            updateWallpaperShuffleTimer()
        }
    }
    // 別名 (互換用)。いずれも `wallpaperRandom` / `wallpaperShuffleInterval` の読み書きに委譲する。
    var wallpaperShuffle: Bool {
        get { wallpaperRandom }
        set { wallpaperRandom = newValue }
    }
    var randomWallpaper: Bool {
        get { wallpaperRandom }
        set { wallpaperRandom = newValue }
    }
    var shuffleWallpaper: Bool {
        get { wallpaperRandom }
        set { wallpaperRandom = newValue }
    }
    var shuffleEnabled: Bool {
        get { wallpaperRandom }
        set { wallpaperRandom = newValue }
    }
    var wallpaperShuffleEnabled: Bool {
        get { wallpaperRandom }
        set { wallpaperRandom = newValue }
    }
    var isRandom: Bool {
        get { wallpaperRandom }
        set { wallpaperRandom = newValue }
    }
    var isShuffle: Bool {
        get { wallpaperRandom }
        set { wallpaperRandom = newValue }
    }
    var wallpaperShuffleMinutes: Int {
        get { wallpaperShuffleInterval }
        set { wallpaperShuffleInterval = newValue }
    }
    var wallpaperRandomInterval: Int {
        get { wallpaperShuffleInterval }
        set { wallpaperShuffleInterval = newValue }
    }
    var shuffleInterval: Int {
        get { wallpaperShuffleInterval }
        set { wallpaperShuffleInterval = newValue }
    }
    var shuffleMinutes: Int {
        get { wallpaperShuffleInterval }
        set { wallpaperShuffleInterval = newValue }
    }
    var wallpaperShuffleTime: Int {
        get { wallpaperShuffleInterval }
        set { wallpaperShuffleInterval = newValue }
    }
    var wallpaperShuffleIntervalMinutes: Int {
        get { wallpaperShuffleInterval }
        set { wallpaperShuffleInterval = newValue }
    }

    var wallpapers: [WallpaperOption] = []
    var wallpaperOpacity: Double = 1.0 {
        didSet { save() }
    }
    var wallpaperBackgroundColorHex: String = "#1E1E1E" {
        didSet { save() }
    }
    var glassEnabled: Bool = true {
        didSet { save() }
    }
    var glassStyleIndex: Int = 1 {
        didSet {
            let clamped = LiquidGlassConfiguration.clampedStyleIndex(glassStyleIndex)
            if clamped != glassStyleIndex { glassStyleIndex = clamped }
            save()
        }
    }
    var glassTintOpacity: Double = 0.14 {
        didSet {
            let clamped = LiquidGlassConfiguration.clampedTintOpacity(glassTintOpacity, fallback: 0.14)
            if clamped != glassTintOpacity { glassTintOpacity = clamped }
            save()
        }
    }
    var glassUseSeparateDarkTint: Bool = false {
        didSet { save() }
    }
    var glassLightTintOpacity: Double = 0.10 {
        didSet {
            let clamped = LiquidGlassConfiguration.clampedTintOpacity(glassLightTintOpacity, fallback: 0.10)
            if clamped != glassLightTintOpacity { glassLightTintOpacity = clamped }
            save()
        }
    }

    /// 外観モード別の背景色初期値。macOS標準のウインドウ背景色とする。
    /// ライト=#FFFFFF、ダーク=#1E1E1E、自動=システムに従う。
    nonisolated static func defaultWallpaperBackgroundColorHex(for appearance: String) -> String {
        switch appearance {
        case AppearanceMode.light.rawValue:
            return "#FFFFFF"
        case AppearanceMode.dark.rawValue:
            return "#1E1E1E"
        default:
            return systemWallpaperBackgroundColorHex()
        }
    }

    /// 自動用の初期値。システム設定に従う。
    /// `NSApp.effectiveAppearance` はアプリ側の上書きを反映してしまうため、
    /// システム設定そのもの（`AppleInterfaceStyle`）で判定する。
    nonisolated static func systemWallpaperBackgroundColorHex() -> String {
        systemIsDark() ? "#1E1E1E" : "#FFFFFF"
    }

    /// システム設定の外観名。View側の配色解決・診断ログ用。
    nonisolated static func systemAppearanceName() -> String? {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle")
    }

    /// システム設定がダークモードかどうか。
    nonisolated static func systemIsDark() -> Bool {
        (systemAppearanceName() ?? "").lowercased() == "dark"
    }

    private let store: SettingsStore
    private let soundService: SoundService
    private let wallpaperService: WallpaperService
    private let notificationService: NotificationService
    private var audioPlayer: AVAudioPlayer?
    private var wallpaperShuffleTimer: Timer?

    init(
        store: SettingsStore? = nil, soundService: SoundService? = nil, wallpaperService: WallpaperService? = nil,
        notificationService: NotificationService? = nil
    ) {
        let paths = AppPaths()
        self.store = store ?? SettingsStore(paths: paths)
        self.soundService = soundService ?? SoundService(paths: paths)
        self.wallpaperService = wallpaperService ?? WallpaperService()
        self.notificationService = notificationService ?? NotificationService()
        load()
    }

    /// 起動時に完了通知の許可を求める。拒否時は通知なしになる。
    nonisolated func requestNotificationAuthorization() {
        let service = notificationService
        Task {
            _ = await service.requestAuthorization()
        }
    }

    private func load() {
        guard let file = try? store.load(maxParallel: HardwareInfo.performanceCoreCount()) else { return }
        let settings = file.settings
        showOsNotification = settings.showOsNotification
        playSound = settings.playSound
        language = settings.language
        appearance = settings.appearance
        fontSize = settings.fontSize
        wallpaperOpacity = settings.wallpaperOpacity
        wallpaperBackgroundColorHex = settings.wallpaperBackgroundColor
        successSoundFolderPath =
            settings.successSoundFolderPath.isEmpty
            ? soundService.defaultUserFolder(success: true).path : settings.successSoundFolderPath
        errorSoundFolderPath =
            settings.errorSoundFolderPath.isEmpty
            ? soundService.defaultUserFolder(success: false).path : settings.errorSoundFolderPath
        let successReadable = reloadSuccessSounds()
        successSound = resolveLoadedSound(
            stored: settings.successSound, options: successSounds, folderReadable: successReadable)
        let errorReadable = reloadErrorSounds()
        errorSound = resolveLoadedSound(
            stored: settings.errorSound, options: errorSounds, folderReadable: errorReadable)
        successSoundRandom = settings.successSoundRandom
        errorSoundRandom = settings.errorSoundRandom
        // フォルダを先に確定させてから一覧を作る（先頭は背景無し）。
        // 保存値が空ならOSの写真フォルダを初期値として確定する。
        wallpaperFolderPath =
            settings.wallpaperFolderPath.isEmpty ? WallpaperService.defaultFolderPath : settings.wallpaperFolderPath
        reloadWallpapers()
        wallpaper = wallpaperService.resolveSelected(settings.wallpaper, options: wallpapers)
        // シャッフル設定を復元する。wallpapers設定後に代入し、タイマーが候補を参照できるようにする。
        wallpaperRandom = settings.wallpaperRandom
        wallpaperShuffleInterval = settings.wallpaperShuffleInterval
        glassEnabled = settings.glassEnabled
        glassStyleIndex = settings.glassStyleIndex
        glassTintOpacity = settings.glassTintOpacity
        glassUseSeparateDarkTint = settings.glassUseSeparateDarkTint
        glassLightTintOpacity = settings.glassLightTintOpacity
        // 保存値が一覧に無い場合の解決で「背景無し」が選ばれることはないため、
        // 不正値はサービス側フォールバックに任せる。
    }

    private func save() {
        guard let file = try? store.load(maxParallel: HardwareInfo.performanceCoreCount()) else { return }
        var updated = file
        updated.settings.showOsNotification = showOsNotification
        updated.settings.playSound = playSound
        updated.settings.successSound = successSound
        updated.settings.errorSound = errorSound
        updated.settings.successSoundFolderPath = successSoundFolderPath
        updated.settings.errorSoundFolderPath = errorSoundFolderPath
        updated.settings.successSoundRandom = successSoundRandom
        updated.settings.errorSoundRandom = errorSoundRandom
        updated.settings.language = language
        updated.settings.appearance = appearance
        updated.settings.fontSize = fontSize
        updated.settings.wallpaper = wallpaper
        updated.settings.wallpaperFolderPath = wallpaperFolderPath
        updated.settings.wallpaperOpacity = wallpaperOpacity
        updated.settings.wallpaperBackgroundColor = wallpaperBackgroundColorHex
        updated.settings.wallpaperRandom = wallpaperRandom
        updated.settings.wallpaperShuffle = wallpaperRandom
        updated.settings.wallpaperShuffleEnabled = wallpaperRandom
        updated.settings.randomWallpaper = wallpaperRandom
        updated.settings.shuffleWallpaper = wallpaperRandom
        updated.settings.shuffleEnabled = wallpaperRandom
        updated.settings.isRandom = wallpaperRandom
        updated.settings.isShuffle = wallpaperRandom
        updated.settings.wallpaperShuffleInterval = wallpaperShuffleInterval
        updated.settings.wallpaperShuffleMinutes = wallpaperShuffleInterval
        updated.settings.wallpaperRandomInterval = wallpaperShuffleInterval
        updated.settings.shuffleInterval = wallpaperShuffleInterval
        updated.settings.shuffleMinutes = wallpaperShuffleInterval
        updated.settings.wallpaperShuffleTime = wallpaperShuffleInterval
        updated.settings.wallpaperShuffleIntervalMinutes = wallpaperShuffleInterval
        updated.settings.glassEnabled = glassEnabled
        updated.settings.glassStyleIndex = glassStyleIndex
        updated.settings.glassTintOpacity = glassTintOpacity
        updated.settings.glassUseSeparateDarkTint = glassUseSeparateDarkTint
        updated.settings.glassLightTintOpacity = glassLightTintOpacity
        try? store.save(updated)
    }

    /// 現在設定されている背景画像フォルダ。空文字のときはOSの写真フォルダを使う。
    var wallpaperFolderURL: URL {
        let path = wallpaperFolderPath.isEmpty ? WallpaperService.defaultFolderPath : wallpaperFolderPath
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    /// 背景画像フォルダを確定して一覧を再読み込みする。フォルダ選択とパス確定時に呼ぶ。
    func applyWallpaperFolderPath(_ path: String) {
        wallpaperFolderPath = path
        reloadWallpapers()
    }

    /// 背景画像フォルダを再列挙する。フォルダ変更確定時と更新ボタン、画面表示時から呼ぶ。
    /// 追加されたファイルは次回選択可能になり、消えた選択中ファイルは背景無しへ戻る。
    /// 列挙に失敗した場合は現在の選択を保持する（未マウント等の一時的な失敗で選択を失わないため）。
    func reloadWallpapers() {
        guard let files = wallpaperService.listWallpapers(in: wallpaperFolderURL) else {
            if wallpapers.isEmpty {
                wallpapers = [WallpaperOption(name: WallpaperSelection.noneName)]
            }
            return
        }
        wallpapers = [WallpaperOption(name: WallpaperSelection.noneName)] + files
        wallpaper = wallpaperService.resolveSelected(wallpaper, options: wallpapers)
    }

    /// 表示用の壁紙URLを解決する。「背景無し」選択時はnilを返す。
    func wallpaperFileURL() -> URL? {
        if wallpaper == WallpaperSelection.noneName { return nil }
        return wallpaperService.fileURL(for: wallpaper, in: wallpaperFolderURL)
    }

    /// ランダム設定に応じてシャッフルタイマーを起動/停止する。
    private func updateWallpaperShuffleTimer() {
        wallpaperShuffleTimer?.invalidate()
        wallpaperShuffleTimer = nil
        guard wallpaperRandom else { return }
        let seconds = Double(wallpaperShuffleInterval) * 60.0
        guard seconds > 0 else { return }
        wallpaperShuffleTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.performWallpaperShuffle()
            }
        }
    }

    /// 背景画像フォルダの壁紙の中からランダムに1枚を選択する。
    private func performWallpaperShuffle() {
        let candidates = wallpapers.filter { $0.name != WallpaperSelection.noneName }
        guard let chosen = candidates.randomElement() else { return }
        wallpaper = chosen.name
    }

    isolated deinit {
        wallpaperShuffleTimer?.invalidate()
    }

    /// 現在の実効サウンドフォルダ（成功・失敗）。
    var successSoundFolderURL: URL {
        soundService.userFolder(path: successSoundFolderPath, success: true)
    }

    var errorSoundFolderURL: URL {
        soundService.userFolder(path: errorSoundFolderPath, success: false)
    }

    /// 成功時サウンドフォルダを確定して一覧を再読み込みする。
    func applySuccessSoundFolderPath(_ path: String) {
        successSoundFolderPath = path
        _ = reloadSuccessSounds()
    }

    /// 失敗時サウンドフォルダを確定して一覧を再読み込みする。
    func applyErrorSoundFolderPath(_ path: String) {
        errorSoundFolderPath = path
        _ = reloadErrorSounds()
    }

    /// 成功時サウンド一覧を再読み込みする。列挙に失敗した場合は現在の選択を保持して false を返す。
    @discardableResult
    func reloadSuccessSounds() -> Bool {
        guard let userFiles = soundService.listUser(in: successSoundFolderURL) else {
            if successSounds.isEmpty {
                successSounds = soundService.listBundled(folder: "success")
            }
            return false
        }
        successSounds = soundService.listBundled(folder: "success") + userFiles
        successSound = soundService.resolveSelected(successSound, options: successSounds)
        return true
    }

    /// 失敗時サウンド一覧を再読み込みする。列挙に失敗した場合は現在の選択を保持して false を返す。
    @discardableResult
    func reloadErrorSounds() -> Bool {
        guard let userFiles = soundService.listUser(in: errorSoundFolderURL) else {
            if errorSounds.isEmpty {
                errorSounds = soundService.listBundled(folder: "error")
            }
            return false
        }
        errorSounds = soundService.listBundled(folder: "error") + userFiles
        errorSound = soundService.resolveSelected(errorSound, options: errorSounds)
        return true
    }

    private func play(name: String, success: Bool) {
        let folderURL = success ? successSoundFolderURL : errorSoundFolderURL
        guard
            let option = soundService.resolvePlaybackOption(
                success: success, name: name, random: false, userFolderURL: folderURL),
            let player = soundService.makePlayer(for: option, userFolderURL: folderURL)
        else { return }
        audioPlayer = player
        player.play()
    }
}

extension SettingsViewModel {
    /// 読み込み時の選択名を解決する。
    /// 旧形式のフルパス既定値はファイル名へ正規化し、フォルダが読めた場合は一覧で補正する。
    /// 読めない場合は、ファイル名が同梱一覧にあればそれへ寄せ、無ければ選択を保持する
    /// （一時的に読めなかっただけでユーザーの選択を上書きしないため）。
    private func resolveLoadedSound(stored: String, options: [SoundOption], folderReadable: Bool) -> String {
        let name = (stored as NSString).lastPathComponent
        if folderReadable {
            return soundService.resolveSelected(name, options: options)
        }
        return name
    }
    /// 外観モードが自動の場合、システム設定に合わせて背景色を更新する。
    /// macOSの設定変更に追従するために呼ぶ。
    func refreshAutoBackgroundColor() {
        guard appearance == AppearanceMode.auto.rawValue else { return }
        wallpaperBackgroundColorHex = Self.systemWallpaperBackgroundColorHex()
    }

    /// 外観モードを変更する。ユーザー設定の背景色をリセットし、
    /// モード別の背景色初期値を設定する。
    func setAppearance(_ value: String) {
        appearance = value
        wallpaperBackgroundColorHex = Self.defaultWallpaperBackgroundColorHex(for: value)
    }

    /// 実表示に使う背景色。自動モードでは保存値ではなく常にシステム値を使う。
    /// 保存値が古いダーク値のままライト環境で表示される不整合を防ぐ。
    var effectiveWallpaperBackgroundColorHex: String {
        if appearance == AppearanceMode.auto.rawValue {
            return Self.systemWallpaperBackgroundColorHex()
        }
        return wallpaperBackgroundColorHex
    }

    /// 背景色を初期値に戻す。
    func resetWallpaperBackgroundColor() {
        wallpaperBackgroundColorHex = Self.defaultWallpaperBackgroundColorHex(for: appearance)
    }

    /// 表示言語から適用するロケール。空文字は環境に従う。
    var effectiveLocale: Locale {
        switch language {
        case "ja-JP": return Locale(identifier: "ja_JP")
        case "en-US": return Locale(identifier: "en_US")
        default: return Locale.autoupdatingCurrent
        }
    }

    /// 現在の Liquid Glass 設定値を値型にまとめたもの。
    var liquidGlassConfiguration: LiquidGlassConfiguration {
        LiquidGlassConfiguration(
            glassEnabled: glassEnabled,
            glassStyleIndex: glassStyleIndex,
            glassTintOpacity: glassTintOpacity,
            glassUseSeparateDarkTint: glassUseSeparateDarkTint,
            glassLightTintOpacity: glassLightTintOpacity
        )
    }

    /// Liquid Glass 関連の設定だけを既定値へ戻す。
    func resetLiquidGlassSettings() {
        glassEnabled = true
        glassStyleIndex = 1
        glassTintOpacity = 0.14
        glassUseSeparateDarkTint = false
        glassLightTintOpacity = 0.10
    }
    /// Hex入力を検証し、正常値なら反映してtrueを返す。不正値なら保存せずfalseを返す。
    func commitBackgroundHex(_ draft: String) -> Bool {
        guard SettingsStore.isValidColor(draft) else { return false }
        wallpaperBackgroundColorHex = draft
        return true
    }

    func playSuccessSound() {
        play(name: successSound, success: true)
    }

    func playErrorSound() {
        play(name: errorSound, success: false)
    }

}
