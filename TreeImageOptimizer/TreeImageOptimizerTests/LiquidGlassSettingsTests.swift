import Foundation
import SwiftUI
import Testing

@testable import TreeImageOptimizer

@Suite("LiquidGlassSettings")
@MainActor
struct LiquidGlassSettingsTests {
    private func makeStore() throws -> SettingsStore {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return SettingsStore(fileURL: dir.appendingPathComponent("settings.json", isDirectory: false))
    }

    private func makeViewModel(store: SettingsStore) -> SettingsViewModel {
        SettingsViewModel(
            store: store,
            soundService: SoundService(userBaseURL: store.fileURL.deletingLastPathComponent())
        )
    }

    @Test("既定値では Liquid Glass が有効で厚み・ティントが初期値になる")
    func defaultsAreEnabled() {
        let defaults = ScreenSettings.defaults()
        #expect(defaults.glassEnabled)
        #expect(defaults.glassStyleIndex == 1)
        #expect(defaults.glassTintOpacity == 0.14)
        #expect(!defaults.glassUseSeparateDarkTint)
        #expect(defaults.glassLightTintOpacity == 0.10)
    }

    @Test("キー欠落時は既定値へ補われ、範囲外の値はクランプされる")
    func resolvesAndClampsStoredValues() throws {
        let store = try makeStore()
        try """
        {"settings":{"glassEnabled":false,"glassStyleIndex":99,"glassTintOpacity":2.5,"glassLightTintOpacity":-1}}
        """.write(to: store.fileURL, atomically: true, encoding: .utf8)

        let loaded = try store.load(maxParallel: 8)
        #expect(!loaded.settings.glassEnabled)
        #expect(loaded.settings.glassStyleIndex == 3)
        #expect(loaded.settings.glassTintOpacity == 0.6)
        #expect(loaded.settings.glassLightTintOpacity == 0.0)
        #expect(loaded.settings.glassUseSeparateDarkTint == false)
    }

    @Test("非有限の文字列ティントは既定値へ戻り、設定を保存できる")
    func resolvesNonFiniteStringTintToDefaults() throws {
        let store = try makeStore()
        try """
        {"settings":{"glassTintOpacity":"nan","glassLightTintOpacity":"inf"}}
        """.write(to: store.fileURL, atomically: true, encoding: .utf8)

        let loaded = try store.load(maxParallel: 8)
        #expect(loaded.settings.glassTintOpacity == 0.14)
        #expect(loaded.settings.glassLightTintOpacity == 0.10)
        let reloaded = try store.load(maxParallel: 8)
        #expect(reloaded.settings.glassTintOpacity == 0.14)
    }

    @Test("ViewModelの変更が保存され再読み込みで復元され、リセットで既定値へ戻る")
    func viewModelPersistsAndResets() throws {
        let store = try makeStore()
        let viewModel = makeViewModel(store: store)
        viewModel.glassEnabled = false
        viewModel.glassStyleIndex = 3
        viewModel.glassTintOpacity = 0.45
        viewModel.glassUseSeparateDarkTint = true
        viewModel.glassLightTintOpacity = 0.2

        // 範囲外のプリセット番号は ViewModel 側で既定値（1）へ戻される。
        viewModel.glassStyleIndex = -4
        #expect(viewModel.glassStyleIndex == 1)
        viewModel.glassStyleIndex = 3
        viewModel.glassTintOpacity = 9.0
        #expect(viewModel.glassTintOpacity == 0.6)
        viewModel.glassTintOpacity = 0.45

        let reloaded = makeViewModel(store: store)
        #expect(!reloaded.glassEnabled)
        #expect(reloaded.glassStyleIndex == 3)
        #expect(reloaded.glassTintOpacity == 0.45)
        #expect(reloaded.glassUseSeparateDarkTint)
        #expect(reloaded.glassLightTintOpacity == 0.2)

        reloaded.resetLiquidGlassSettings()
        #expect(reloaded.liquidGlassConfiguration == LiquidGlassConfiguration())
        let persisted = try store.load(maxParallel: 8)
        #expect(persisted.settings.glassEnabled)
        #expect(persisted.settings.glassStyleIndex == 1)
        #expect(persisted.settings.glassTintOpacity == 0.14)
    }

    @Test("スタイルと外観に応じてティント不透明度が解決される")
    func resolvesTintOpacity() {
        let config = LiquidGlassConfiguration(
            glassStyleIndex: 2,
            glassTintOpacity: 0.30,
            glassUseSeparateDarkTint: true,
            glassLightTintOpacity: 0.10
        )
        // thick は +0.10 のオフセット。
        #expect(LiquidGlassStyleResolver.tintOpacity(configuration: config, colorScheme: .dark) == 0.4)
        #expect(LiquidGlassStyleResolver.tintOpacity(configuration: config, colorScheme: .light) == 0.2)
    }
}
