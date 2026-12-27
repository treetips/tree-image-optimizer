import SwiftUI

/// アプリのエントリポイント。
@main
struct TreeImageOptimizerApp: App {
    @State private var updateCheck = UpdateCheckController()
    @State private var toolsUpdate = ToolsUpdateController()
    @State private var bootstrap = ToolBootstrapModel()
    @State private var settings = SettingsViewModel()
    @State private var navigation = MainNavigation()
    @State private var settingsDialog = SettingsDialogState()
    @State private var convertJobStore = ConvertJobStore()
    @State private var easyConvertJobStore = EasyConvertJobStore()

    init() {
        // 起動直後のツール展開や変換コマンドの失敗を追えるよう、最初にファイルログを開く。
        let paths = AppPaths()
        AppLogger.shared.configure(directoryURL: paths.logsURL)
        AppLogger.shared.info(
            "app launch: version=\(AppInfo.bundleVersion) base=\(paths.projectDirectoryURL.path)"
        )
        // 完了通知を使えるよう起動時に許可を求める。拒否時は通知なしになる。
        settings.requestNotificationAuthorization()
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                navigation: navigation, settingsDialog: settingsDialog, settings: settings, updateCheck: updateCheck,
                toolsUpdate: toolsUpdate, bootstrap: bootstrap,
                convertJobStore: convertJobStore, easyConvertJobStore: easyConvertJobStore
            )
            .frame(minWidth: 800, minHeight: 600)
        }
        .defaultSize(width: 900, height: 900)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(L10n.string(.menuCheckForUpdates, language: settings.language)) {
                    updateCheck.checkForUpdate(language: settings.language)
                }
                .disabled(!updateCheck.canCheckForUpdates || toolsUpdate.isInstalling)
                Button(L10n.string(.menuSettings, language: settings.language)) {
                    settingsDialog.open(.basic)
                }
                .keyboardShortcut(",")
                Divider()
            }
        }
    }
}
