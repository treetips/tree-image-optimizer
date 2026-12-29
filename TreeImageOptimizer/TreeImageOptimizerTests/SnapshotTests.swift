import AppKit
import Foundation
import SwiftUI
import Testing

@testable import TreeImageOptimizer

/// ヘッドレスなスナップショット撮影。
/// カーソル操作や画面キャプチャを使わず、ImageRendererで描画してPNGを .build/snapshots へ出す。
/// 生成物の確認はファイルを読んで行う（ユーザーの画面を奪わない）。
@Suite("Snapshots")
@MainActor
struct SnapshotTests {
    private var outputDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(".build/snapshots", isDirectory: true)
    }

    private func tempPaths() -> AppPaths {
        AppPaths(
            baseURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true))
    }

    private func render<V: View>(name: String, size: CGSize, @ViewBuilder content: () -> V) throws {
        let view = content()
            .frame(width: size.width, height: size.height)
            .background(Color.black)
            .environment(\.colorScheme, .dark)
            .environment(\.locale, Locale(identifier: "ja_JP"))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.nsImage,
            let tiff = image.tiffRepresentation,
            let rep = NSBitmapImageRep(data: tiff),
            let png = rep.representation(using: .png, properties: [:])
        else {
            Issue.record("snapshot render failed: \(name)")
            return
        }
        let dir = outputDirectory
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        try png.write(to: url, options: .atomic)
        #expect(png.count > 1000)
    }

    @Test("更新カード（再起動待ち）")
    func updateReadyCard() throws {
        let controller = UpdateCheckController()
        let info = UpdateInfo(version: "0.2.0", build: 2, url: "https://example.com/a.zip", sha256: "x")
        controller.card = .readyToRestart(URL(fileURLWithPath: "/tmp/TreeImageOptimizer.app"), info)
        try render(name: "update-ready-card.png", size: CGSize(width: 560, height: 140)) {
            UpdateCardsToolbar(
                updateCheck: controller,
                toolsUpdate: ToolsUpdateController(),
                toolsReady: true,
                updatesEnabled: true,
                language: "ja",
                fontScale: 1,
                colorScheme: .dark
            )
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @Test("変換実行ボタン（流光）")
    func flowingCTAButton() throws {
        try render(name: "cta-flowing.png", size: CGSize(width: 700, height: 140)) {
            ZStack {
                GlassCTAButton(title: "変換実行", systemImage: "play.fill", flowingLight: true) {}
                    .padding(24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @Test("最適化モードタブ")
    func convertModeTabs() throws {
        let viewModel = ConvertViewModel(paths: tempPaths())
        try render(name: "convert-mode-tabs.png", size: CGSize(width: 900, height: 560)) {
            ConvertSettingsView(viewModel: viewModel)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @Test("上段タブ（トラック・選択ピル）")
    func headerTabTrack() throws {
        let items = [
            HeaderTabTrack.Item(
                id: .convert, title: "一括画像変換", systemImage: "photo.badge.arrow.down",
                isRunning: true, progress: 42, progressText: "42%"),
            HeaderTabTrack.Item(
                id: .easyConvert, title: "かんたん画像変換", systemImage: "wand.and.stars",
                isRunning: false, progress: nil, progressText: nil)
        ]
        try render(name: "header-tab-track.png", size: CGSize(width: 900, height: 260)) {
            VStack(alignment: .leading, spacing: 16) {
                HeaderTabTrack(
                    selection: .constant(.convert), items: items, glassEnabled: true, fontScale: 1)
                HeaderTabTrack(
                    selection: .constant(.easyConvert), items: items, glassEnabled: true, fontScale: 1)
                HeaderTabTrack(
                    selection: .constant(.easyConvert), items: items, glassEnabled: false, fontScale: 1)
                HeaderTabTrack(
                    selection: .constant(.convert), items: items, glassEnabled: false, fontScale: 1)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @Test("設定内容（基本設定・ScrollViewなし)")
    func settingsBasicContent() throws {
        let paths = tempPaths()
        let settings = SettingsViewModel(
            store: SettingsStore(paths: paths),
            soundService: SoundService(paths: paths),
            wallpaperService: WallpaperService()
        )
        try render(name: "settings-basic-content.png", size: CGSize(width: 760, height: 620)) {
            SettingsView(viewModel: settings, group: .basic).content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @Test("設定ダイアログ内の設定内容（非ガラスの内側カード)")
    func settingsGlassDialogInnerContent() throws {
        let paths = tempPaths()
        let settings = SettingsViewModel(
            store: SettingsStore(paths: paths),
            soundService: SoundService(paths: paths),
            wallpaperService: WallpaperService()
        )
        try render(name: "settings-glass-dialog-inner-content.png", size: CGSize(width: 760, height: 620)) {
            SettingsView(viewModel: settings, group: .basic).content
                .environment(\.isGlassDialogContent, true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color(nsColor: .windowBackgroundColor))
        }
    }

    @Test("設定内容（About・ScrollViewなし)")
    func settingsAboutContent() throws {
        let paths = tempPaths()
        let settings = SettingsViewModel(
            store: SettingsStore(paths: paths),
            soundService: SoundService(paths: paths),
            wallpaperService: WallpaperService()
        )
        try render(name: "settings-about-content.png", size: CGSize(width: 760, height: 920)) {
            AboutView(controller: UpdateCheckController(), toolsUpdate: ToolsUpdateController())
                .content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        _ = settings
    }

    @Test("設定内容（変換終了時のアクション・サウンドフォルダ)")
    func settingsActionContent() throws {
        let paths = tempPaths()
        let settings = SettingsViewModel(
            store: SettingsStore(paths: paths),
            soundService: SoundService(paths: paths),
            wallpaperService: WallpaperService()
        )
        try render(name: "settings-action-content.png", size: CGSize(width: 760, height: 640)) {
            SettingsView(viewModel: settings, group: .action).content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @Test("設定ダイアログ（基本設定）")
    func settingsDialogBasic() throws {
        let paths = tempPaths()
        let settings = SettingsViewModel(
            store: SettingsStore(paths: paths),
            soundService: SoundService(paths: paths),
            wallpaperService: WallpaperService()
        )
        let state = SettingsDialogState()
        state.section = .basic
        try render(name: "settings-dialog-basic.png", size: CGSize(width: 760, height: 540)) {
            SettingsDialogView(
                state: state,
                settings: settings,
                controller: UpdateCheckController(),
                toolsUpdate: ToolsUpdateController(),
                updatesEnabled: true
            )
        }
    }

    @Test("設定ウィンドウのツールバー")
    func settingsWindowToolbar() throws {
        try render(name: "settings-window-toolbar.png", size: CGSize(width: 760, height: 80)) {
            VStack(spacing: 0) {
                SettingsWindowToolbar(title: "設定", showsDragArea: false)
                Divider()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    @Test("開発モードバッジ")
    func developmentBadge() throws {
        try render(name: "dev-badge.png", size: CGSize(width: 400, height: 160)) {
            DevelopmentBadge(language: "ja")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(24)
        }
    }

    @Test("設定ダイアログ（About）")
    func settingsDialogAbout() throws {
        let paths = tempPaths()
        let settings = SettingsViewModel(
            store: SettingsStore(paths: paths),
            soundService: SoundService(paths: paths),
            wallpaperService: WallpaperService()
        )
        let state = SettingsDialogState()
        state.section = .about
        try render(name: "settings-dialog-about.png", size: CGSize(width: 760, height: 540)) {
            SettingsDialogView(
                state: state,
                settings: settings,
                controller: UpdateCheckController(),
                toolsUpdate: ToolsUpdateController(),
                updatesEnabled: true
            )
        }
    }
}
