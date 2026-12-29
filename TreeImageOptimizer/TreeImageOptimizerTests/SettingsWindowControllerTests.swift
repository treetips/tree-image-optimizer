import AppKit
import SwiftUI
import Testing

@testable import TreeImageOptimizer

/// 設定ウィンドウの単一インスタンス制御・状態同期・Esc終了を確認する。
@Suite("SettingsWindowController")
@MainActor
struct SettingsWindowControllerTests {
    @Test("同じ設定ウィンドウを再利用し、閉じると表示状態が閉じる")
    func reusesWindowAndSyncsState() {
        let controller = SettingsWindowController()
        let state = SettingsDialogState()
        controller.bind(state: state) { AnyView(Text("Settings")) }
        let identifier = NSUserInterfaceItemIdentifier("settings-window-test-\(UUID().uuidString)")

        state.open(.about)
        let opened = NSApp.windows.first { $0 is SettingsWindow && $0.isVisible }
        #expect(opened != nil, "設定ウィンドウが開くこと")
        #expect(state.section == .about)
        #expect(state.isPresented)
        opened?.identifier = identifier

        // 別のセクションで再度開いても新しいウィンドウは作らず、選択セクションだけ更新する。
        state.open(.basic)
        let matches = NSApp.windows.filter { $0.identifier == identifier && $0.isVisible }
        #expect(matches.count == 1, "設定ウィンドウを重複して開かないこと")
        #expect(state.section == .basic)

        // Esc 相当の cancelOperation で閉じ、保持と状態が解除されることを確認する。
        (matches.first as? SettingsWindow)?.cancelOperation(nil)
        #expect(!state.isPresented, "Escで閉じると状態も閉じること")
        #expect(NSApp.windows.filter { $0.identifier == identifier && $0.isVisible }.isEmpty)

        // 閉じた後に再度開くと、新しいウィンドウが作られること。
        state.open(.action)
        let reopened = NSApp.windows.first { $0 is SettingsWindow && $0.isVisible }
        #expect(reopened != nil, "閉じた後に再度開けること")
        #expect(state.section == .action)
        reopened?.orderOut(nil)
        reopened?.close()
        opened?.orderOut(nil)
        opened?.close()
    }
}
