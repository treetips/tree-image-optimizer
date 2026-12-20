import Foundation
import Testing

@testable import TreeImageOptimizer

@Suite("L10n")
struct L10nTests {
    @Test("日本語解決")
    func japanese() {
        #expect(L10n.string(.navConvert, language: "ja") == "一括画像変換")
        #expect(L10n.string(.menuCheckForUpdates, language: "ja-JP") == "更新を確認")
        #expect(L10n.string(.aClose, language: "ja") == "閉じる")
        #expect(L10n.string(.navUpdateAvailable, language: "ja") == "アップデートがあります")
        #expect(L10n.string(.navAppAndToolsUpdateAvailable, language: "ja") == "アプリとツールの更新があります")
        #expect(L10n.string(.navAppUpdateAvailable, language: "ja") == "アプリの更新があります")
        #expect(L10n.string(.navToolsUpdateAvailable, language: "ja") == "ツールの更新があります")
        #expect(L10n.string(.navDownload, language: "ja") == "ダウンロード")
        #expect(L10n.string(.navDownloading, language: "ja") == "ダウンロード中...")
        #expect(L10n.string(.navUpdateReady, language: "ja") == "アップデート完了")
        #expect(L10n.string(.navRestart, language: "ja") == "アプリ再起動する")
        #expect(L10n.string(.aRestartFailed, language: "ja") == "アプリの再起動に失敗しました")
        #expect(L10n.string(.aRestarting, language: "ja") == "再起動中...")
        #expect(L10n.string(.aRestartReadyMsg, language: "ja") == "再起動するとアップデートが反映されます。")
        #expect(L10n.string(.navUpdateNone, language: "ja") == "アップデートは有りません")
        #expect(L10n.string(.navInstalling, language: "ja") == "インストール中")
        #expect(L10n.string(.navPreparingUpdate, language: "ja") == "アップデートを準備中")
        #expect(L10n.string(.navInstallFailed, language: "ja") == "インストールに失敗")
        #expect(L10n.string(.navRetry, language: "ja") == "再実行")
    }

    @Test("英語解決")
    func english() {
        #expect(L10n.string(.navConvert, language: "en") == "Convert")
        #expect(L10n.string(.menuCheckForUpdates, language: "en-US") == "Check for Update")
        #expect(L10n.string(.aClose, language: "en") == "Close")
        #expect(L10n.string(.navAppAndToolsUpdateAvailable, language: "en") == "App and tool updates available")
        #expect(L10n.string(.navAppUpdateAvailable, language: "en") == "App update available")
        #expect(L10n.string(.navToolsUpdateAvailable, language: "en") == "Tool update available")
        #expect(L10n.string(.navDownload, language: "en") == "Download")
        #expect(L10n.string(.navDownloading, language: "en") == "Downloading...")
        #expect(L10n.string(.navUpdateReady, language: "en") == "Update ready")
        #expect(L10n.string(.navRestart, language: "en") == "Restart app")
        #expect(L10n.string(.aRestartFailed, language: "en") == "Failed to restart the app")
        #expect(L10n.string(.aRestarting, language: "en") == "Restarting...")
        #expect(
            L10n.string(.aRestartReadyMsg, language: "en")
                == "The update will be applied when you restart the app.")
        #expect(L10n.string(.navUpdateNone, language: "en") == "No update available")
        #expect(L10n.string(.navInstalling, language: "en") == "Installing")
        #expect(L10n.string(.navPreparingUpdate, language: "en") == "Preparing update")
        #expect(L10n.string(.navInstallFailed, language: "en") == "Installation failed")
        #expect(L10n.string(.navRetry, language: "en") == "Retry")
    }

    @Test("Aboutのアップデート表示")
    func aboutUpdateLabels() {
        #expect(L10n.string(.aGroupUpdates, language: "ja") == "アップデート")
        #expect(L10n.string(.aUpdateApp, language: "ja") == "アプリ更新")
        #expect(L10n.string(.aUpdateLibraries, language: "ja") == "ライブラリ更新")
        #expect(
            L10n.string(.aUpdateAppAvailable("0.3.5"), language: "ja")
                == "アプリを v0.3.5 にアップデートできます。")
        #expect(L10n.string(.aUpdateAppLatest, language: "ja") == "アプリは最新です。")
        #expect(L10n.string(.aUpdateLibrariesLatest, language: "ja") == "ライブラリは最新です。")
        #expect(L10n.string(.aGroupUpdates, language: "en") == "Updates")
        #expect(L10n.string(.aUpdateApp, language: "en") == "App update")
        #expect(L10n.string(.aUpdateLibraries, language: "en") == "Library updates")
        #expect(
            L10n.string(.aUpdateAppAvailable("0.3.5"), language: "en")
                == "The app can be updated to v0.3.5.")
    }

    @Test("自動最適化のラベル")
    func autoOptimizationLabels() {
        #expect(L10n.string(.cModeFixed, language: "ja") == "固定最適化")
        #expect(L10n.string(.cModeAuto, language: "ja") == "自動最適化")
        #expect(L10n.string(.cPresetBest, language: "ja") == "画質最優先")
        #expect(L10n.string(.cLabelTargetSize, language: "en") == "Target size")
    }

    @Test("書式付き文字列")
    func formatted() {
        let japanese = L10n.string(.cDoneMixed(3, 1), language: "ja")
        #expect(japanese == "変換完了：成功3件・失敗1件")
        let english = L10n.string(.cDoneMixed(3, 1), language: "en")
        #expect(english == "Conversion complete: 3 succeeded, 1 failed")
    }

    @Test("ダウンロード進捗の書式")
    func downloadProgressFormatted() {
        let japanese = L10n.string(.navDownloadingPercent(42), language: "ja")
        #expect(japanese == "ダウンロード中... 42%")
        let english = L10n.string(.navDownloadingPercent(42), language: "en")
        #expect(english == "Downloading... 42%")
    }
}
