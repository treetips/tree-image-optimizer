import SwiftUI

/// 設定ダイアログ左メニューのセクション。
/// Aboutは設定グループと性質が違うため、最下段に固定して区別する。
enum SettingsDialogSection: String, CaseIterable, Identifiable {
    case basic
    case action
    case about

    var id: String { rawValue }

    /// 上部に並べる設定グループ（Aboutを除く）。
    static var settingSections: [SettingsDialogSection] { [.basic, .action] }
}

/// 設定ダイアログの表示状態。App層で生成し、タイトルバーとメニューコマンドから共用する。
@Observable
@MainActor
final class SettingsDialogState {
    var isPresented = false
    var section: SettingsDialogSection = .basic
    /// 独立ウィンドウの開閉ハンドラ。App層で注入する。
    var openWindow: ((SettingsDialogSection) -> Void)?
    var closeWindow: (() -> Void)?

    func open(_ section: SettingsDialogSection) {
        self.section = section
        isPresented = true
        openWindow?(section)
    }

    func close() {
        isPresented = false
        closeWindow?()
    }
}

/// 設定ダイアログ。左の垂直メニューと右のコンテンツで構成する。
struct SettingsDialogView: View {
    @Bindable var state: SettingsDialogState
    let settings: SettingsViewModel
    let controller: UpdateCheckController
    let toolsUpdate: ToolsUpdateController
    let updatesEnabled: Bool
    /// 独立ウィンドウで左サイドバー上部に置くツールバー。信号ボタンと同じ行になる。
    var sidebarHeader: AnyView?

    @Environment(\.locale) private var locale
    private var lang: String { locale.language.languageCode?.identifier ?? "" }
    private func t(_ key: LocalizedStringResource) -> String { L10n.string(key, language: lang) }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if let sidebarHeader {
                    sidebarHeader
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(SettingsDialogSection.settingSections) { section in
                        menuButton(section)
                    }
                    Spacer(minLength: 0)
                    Divider().opacity(0.6)
                    menuButton(.about)
                }
                .frame(width: 208)
                .padding(12)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .frame(width: 232)
            // Why not マテリアル塗りにしないか: ダイアログ外枠のガラスを隠し、背景の透け感が消えるため。
            .background(Color.primary.opacity(0.03))

            Divider().opacity(0.6)

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // ダイアログ単体で描画するスナップショット時も内側カードが非ガラスになるよう、ここで指定する。
        .environment(\.isGlassDialogContent, true)
        // 最小サイズを確保しつつ独立ウィンドウのリサイズに追従させる。
        // 右コンテンツのスクロールは SettingsView / AboutView 側の ScrollView が担う。
        .frame(minWidth: 760, minHeight: 540)
    }

    @ViewBuilder
    private var content: some View {
        switch state.section {
        case .basic:
            SettingsView(viewModel: settings, group: .basic)
        case .action:
            SettingsView(viewModel: settings, group: .action)
        case .about:
            AboutView(
                controller: controller,
                toolsUpdate: toolsUpdate,
                updatesEnabled: updatesEnabled
            )
        }
    }

    private func menuButton(_ section: SettingsDialogSection) -> some View {
        let selected = state.section == section
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                state.section = section
            }
        } label: {
            Label {
                Text(title(for: section))
                    .appFont(.body)
                    .fontWeight(selected ? .semibold : .regular)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } icon: {
                Image(systemName: systemImage(for: section))
            }
            .foregroundStyle(selected ? Color.white : Color.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            // 選択状態はタブと揃えてテーマカラーのベタ塗りにする（白太字は上記で付与）。
            // 流光は変換実行ボタン側に残し、ダイアログ側には使わない。
            .background {
                if selected {
                    Capsule().fill(Color.accentColor)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func title(for section: SettingsDialogSection) -> String {
        switch section {
        case .basic: return t(.sGroupBasic)
        case .action: return t(.sGroupAction)
        case .about: return t(.navAbout)
        }
    }

    private func systemImage(for section: SettingsDialogSection) -> String {
        switch section {
        case .basic: return "slider.horizontal.3"
        case .action: return "bell.badge"
        case .about: return "info.circle"
        }
    }
}
