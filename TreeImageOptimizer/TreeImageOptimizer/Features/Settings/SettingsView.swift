import AppKit
import OSLog
import SwiftUI

private let bgHexLogger = Logger(
    subsystem: "com.treeimageoptimizer.TreeImageOptimizer",
    category: "bghex"
)

/// 設定グループ。ダイアログの左メニューの単位と対応する。
enum SettingsGroup {
    case basic
    case action
}

/// 設定画面。group を指定した場合はそのグループのカードだけを表示する。
struct SettingsView: View {
    @State private var viewModel: SettingsViewModel
    private let group: SettingsGroup?

    init(viewModel: SettingsViewModel = SettingsViewModel(), group: SettingsGroup? = nil) {
        _viewModel = State(initialValue: viewModel)
        self.group = group
    }

    @Environment(\.locale) private var locale
    private var lang: String { locale.language.languageCode?.identifier ?? "" }
    private func t(_ key: LocalizedStringResource) -> String { L10n.string(key, language: lang) }

    @State private var bgHexDraft = ""
    // 背景画像フォルダの入力ドラフト。確定（フォルダ選択・Enter）まで ViewModel へ反映しない。
    @State private var wallpaperFolderDraft = ""
    // サウンドフォルダの入力ドラフト。確定（フォルダ選択・Enter）まで ViewModel へ反映しない。
    @State private var successFolderDraft = ""
    @State private var errorFolderDraft = ""
    @State private var bgHexInvalid = false
    @State private var bgHexFieldID = UUID()

    private var backgroundColorBinding: Binding<Color> {
        Binding(
            get: { parseHex(viewModel.effectiveWallpaperBackgroundColorHex) ?? .white },
            set: {
                viewModel.wallpaperBackgroundColorHex = hexString($0)
                bgHexDraft = viewModel.wallpaperBackgroundColorHex
                bgHexInvalid = false
            }
        )
    }

    /// Enter確定時にドラフトを検証・反映する。
    /// 正常値なら反映して通常枠に戻し、不正値なら赤枠＋変更前の値に復元する。
    /// 無効な入力は保存されないため、ViewModel側が変更前の値を保持している。
    private func commitBgHex() {
        let input = bgHexDraft
        let valid = viewModel.commitBackgroundHex(input)
        if valid {
            bgHexInvalid = false
        } else {
            bgHexInvalid = true
            bgHexDraft = viewModel.wallpaperBackgroundColorHex
            // 編集中のフィールドはプログラム側の変更を反映しないため、
            // IDを付け替えて再生成し、復元値を確実に表示する。
            bgHexFieldID = UUID()
        }
        let stored = viewModel.wallpaperBackgroundColorHex
        bgHexLogger.info(
            "bghex commit: input=\(input, privacy: .public) valid=\(valid) stored=\(stored, privacy: .public)"
        )
    }

    /// 背景画像フォルダ選択ダイアログを開く。選んだフォルダは設定へ保存され、一覧も再読み込みされる。
    private func selectWallpaperFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = viewModel.wallpaperFolderURL
        if panel.runModal() == .OK, let url = panel.url {
            viewModel.applyWallpaperFolderPath(url.path)
            wallpaperFolderDraft = url.path
        }
    }

    /// 成功時・失敗時サウンドフォルダの選択ダイアログ。選んだフォルダは保存され、一覧も再読み込みされる。
    private func selectSoundFolder(success: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = success ? viewModel.successSoundFolderURL : viewModel.errorSoundFolderURL
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if success {
            viewModel.applySuccessSoundFolderPath(url.path)
            successFolderDraft = url.path
        } else {
            viewModel.applyErrorSoundFolderPath(url.path)
            errorFolderDraft = url.path
        }
    }

    var body: some View {
        ScrollView {
            content
        }
    }
}

extension SettingsView {
    /// ScrollViewの中身。スナップショット撮影でScrollViewを介さず直接描画できるよう切り出す。
    var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            if group != .basic {
                GlassCard {

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                        GridRow {
                            Toggle(isOn: $viewModel.showOsNotification) {
                                Text(t(.sShowNotification)).appFont(.body)
                            }
                            .help(t(.sHelpShowNotification))
                            .gridCellColumns(2)
                        }
                        GridRow {
                            Toggle(isOn: $viewModel.playSound) {
                                Text(t(.sPlaySound)).appFont(.body)
                            }
                            .help(t(.sHelpPlaySound))
                            .gridCellColumns(2)
                        }
                        GridRow {
                            Text(t(.sSuccessSoundFolder)).appFont(.body)
                            HStack {
                                TextField(t(.sSuccessSoundFolder), text: $successFolderDraft)
                                    .appFont(.body)
                                    .textFieldStyle(.roundedBorder)
                                    .onSubmit {
                                        viewModel.applySuccessSoundFolderPath(successFolderDraft)
                                    }
                                Button {
                                    selectSoundFolder(success: true)
                                } label: {
                                    Text(t(.cFolderButton)).appFont(.body)
                                }
                                .nativeGlassButton(viewModel.glassEnabled)
                                Button {
                                    viewModel.reloadSuccessSounds()
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                }
                                .help(t(.sRefreshWallpapers))
                                .nativeGlassButton(viewModel.glassEnabled)
                                Spacer()
                                HelpPopover(text: t(.sSuccessSoundFolderHelp))
                            }
                        }
                        .onAppear {
                            successFolderDraft = viewModel.successSoundFolderPath
                            viewModel.reloadSuccessSounds()
                        }
                        GridRow {
                            Text(t(.sSuccessSound)).appFont(.body)
                            HStack {
                                Picker(t(.sSuccessSound), selection: $viewModel.successSound) {
                                    ForEach(viewModel.successSounds) { option in
                                        Text(option.label(language: lang)).appFont(.body).tag(option.name)
                                    }
                                }
                                .labelsHidden()
                                .disabled(viewModel.successSoundRandom)
                                Toggle(isOn: $viewModel.successSoundRandom) {
                                    Text(randomLabel).appFont(.body)
                                }
                                Button {
                                    viewModel.playSuccessSound()
                                } label: {
                                    Image(systemName: "play.fill")
                                }
                                .help(t(.sHelpPlayThis))
                                .nativeGlassButton(viewModel.glassEnabled)
                                .disabled(viewModel.successSoundRandom)
                                Spacer()
                                HelpPopover(text: t(.sHelpSuccessSound))
                            }
                        }
                        GridRow {
                            Text(t(.sErrorSoundFolder)).appFont(.body)
                            HStack {
                                TextField(t(.sErrorSoundFolder), text: $errorFolderDraft)
                                    .appFont(.body)
                                    .textFieldStyle(.roundedBorder)
                                    .onSubmit {
                                        viewModel.applyErrorSoundFolderPath(errorFolderDraft)
                                    }
                                Button {
                                    selectSoundFolder(success: false)
                                } label: {
                                    Text(t(.cFolderButton)).appFont(.body)
                                }
                                .nativeGlassButton(viewModel.glassEnabled)
                                Button {
                                    viewModel.reloadErrorSounds()
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                }
                                .help(t(.sRefreshWallpapers))
                                .nativeGlassButton(viewModel.glassEnabled)
                                Spacer()
                                HelpPopover(text: t(.sErrorSoundFolderHelp))
                            }
                        }
                        .onAppear {
                            errorFolderDraft = viewModel.errorSoundFolderPath
                            viewModel.reloadErrorSounds()
                        }
                        GridRow {
                            Text(t(.sErrorSound)).appFont(.body)
                            HStack {
                                Picker(t(.sErrorSound), selection: $viewModel.errorSound) {
                                    ForEach(viewModel.errorSounds) { option in
                                        Text(option.label(language: lang)).appFont(.body).tag(option.name)
                                    }
                                }
                                .labelsHidden()
                                .disabled(viewModel.errorSoundRandom)
                                Toggle(isOn: $viewModel.errorSoundRandom) {
                                    Text(randomLabel).appFont(.body)
                                }
                                Button {
                                    viewModel.playErrorSound()
                                } label: {
                                    Image(systemName: "play.fill")
                                }
                                .help(t(.sHelpPlayThis))
                                .nativeGlassButton(viewModel.glassEnabled)
                                .disabled(viewModel.errorSoundRandom)
                                Spacer()
                                HelpPopover(text: t(.sHelpErrorSound))
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } label: {
                    Text(t(.sGroupAction)).appFont(.headline)
                }
                .frame(maxWidth: .infinity)
            }

            if group != .action {
                GlassCard {

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                        GridRow {
                            Text(t(.sAppearance)).appFont(.headline)
                            HStack {
                                ForEach(AppearanceMode.allCases) { mode in
                                    let selected = viewModel.appearance == mode.rawValue
                                    Button {
                                        viewModel.setAppearance(mode.rawValue)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                            Image(systemName: appearanceIcon(mode))
                                            Text(appearanceText(mode)).appFont(.body)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(selected ? Color.accentColor.opacity(0.12) : Color.clear)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(
                                                    selected ? Color.accentColor : Color.secondary.opacity(0.4),
                                                    lineWidth: selected ? 2 : 1
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer()
                            }
                        }
                        GridRow {
                            Text(t(.sLanguage)).appFont(.headline)
                            HStack {
                                Picker(t(.sLanguage), selection: $viewModel.language) {
                                    Text(t(.sLangAuto)).appFont(.body).tag("")
                                    Text(t(.sLangJa)).appFont(.body).tag("ja-JP")
                                    Text(t(.sLangEn)).appFont(.body).tag("en-US")
                                }
                                .labelsHidden()
                                .nativeGlassDropdown(viewModel.glassEnabled)
                                Spacer()
                                HelpPopover(text: t(.sHelpLanguage))
                            }
                        }
                        GridRow {
                            Text(t(.sFontSize)).appFont(.headline)
                            HStack {
                                ForEach(FontSizeOption.allCases) { option in
                                    let selected = viewModel.fontSize == option.rawValue
                                    Button {
                                        viewModel.fontSize = option.rawValue
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                            Image(systemName: fontSizeIcon(option))
                                            Text(fontSizeText(option)).appFont(.body)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(selected ? Color.accentColor.opacity(0.12) : Color.clear)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(
                                                    selected ? Color.accentColor : Color.secondary.opacity(0.4),
                                                    lineWidth: selected ? 2 : 1
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer()
                            }
                        }
                        GridRow {
                            Text(t(.sWallpaperFolder)).appFont(.headline)
                            HStack {
                                TextField(t(.sWallpaperFolder), text: $wallpaperFolderDraft)
                                    .appFont(.body)
                                    .textFieldStyle(.roundedBorder)
                                    .onSubmit {
                                        viewModel.applyWallpaperFolderPath(wallpaperFolderDraft)
                                    }
                                Button {
                                    selectWallpaperFolder()
                                } label: {
                                    Text(t(.cFolderButton)).appFont(.body)
                                }
                                .nativeGlassButton(viewModel.glassEnabled)
                                Button {
                                    viewModel.reloadWallpapers()
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                }
                                .help(t(.sRefreshWallpapers))
                                .nativeGlassButton(viewModel.glassEnabled)
                                Spacer()
                                HelpPopover(text: t(.sWallpaperFolderHelp))
                            }
                        }
                        .onAppear {
                            // フォルダへ外部から追加されたファイルを、画面を開いた時点で一覧へ反映する。
                            wallpaperFolderDraft = viewModel.wallpaperFolderPath
                            viewModel.reloadWallpapers()
                        }
                        GridRow {
                            Text(t(.sWallpaper)).appFont(.headline)
                            HStack {
                                Picker(t(.sWallpaper), selection: $viewModel.wallpaper) {
                                    ForEach(viewModel.wallpapers) { option in
                                        Text(wallpaperLabel(for: option)).appFont(.body).tag(option.name)
                                    }
                                }
                                .labelsHidden()
                                .disabled(viewModel.wallpaperRandom)
                                Spacer()
                                HelpPopover(text: t(.sHelpWallpaper))
                            }
                        }
                        GridRow {
                            Text(shuffleLabel).appFont(.headline)
                            HStack {
                                Picker("", selection: $viewModel.wallpaperShuffleInterval) {
                                    ForEach(shuffleIntervalOptions, id: \.self) { minutes in
                                        Text(shuffleIntervalLabel(minutes)).appFont(.body).tag(minutes)
                                    }
                                }
                                .labelsHidden()
                                .disabled(!viewModel.wallpaperRandom)
                                Toggle(isOn: $viewModel.wallpaperRandom) {
                                    Text(randomLabel).appFont(.body)
                                }
                                Spacer()
                            }
                        }
                        GridRow {
                            Text(t(.sOpacity)).appFont(.headline)
                            HStack {
                                Slider(value: $viewModel.wallpaperOpacity, in: 0...1)
                                    .frame(maxWidth: .infinity)
                                Text(String(format: "%.1f", viewModel.wallpaperOpacity)).appFont(.body)
                                    .frame(width: 32)
                                Spacer()
                                HelpPopover(text: t(.sHelpOpacity))
                            }
                        }
                        GridRow {
                            Text(t(.sBgcolor)).appFont(.headline)
                            HStack {
                                // 自動モードではシステム値を使うため編集不可にする。
                                // タイトルはGridのラベル欄に表示するため、空にして重複を防ぐ。
                                ColorPicker("", selection: backgroundColorBinding)
                                    .labelsHidden()
                                    .disabled(viewModel.appearance == AppearanceMode.auto.rawValue)
                                    .accessibilityLabel(t(.sBgcolor))
                                TextField("#FFFFFF", text: $bgHexDraft, onCommit: commitBgHex)
                                    .appFont(.body)
                                    .id(bgHexFieldID)
                                    .frame(maxWidth: 110)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(
                                                bgHexInvalid ? Color.red : Color.clear,
                                                lineWidth: 2
                                            )
                                    )
                                Button {
                                    viewModel.resetWallpaperBackgroundColor()
                                    bgHexDraft = viewModel.wallpaperBackgroundColorHex
                                    bgHexInvalid = false
                                } label: {
                                    Text(t(.sReset)).appFont(.body)
                                }
                                .help(t(.sResetHelp))
                                .disabled(viewModel.appearance == AppearanceMode.auto.rawValue)
                                .nativeGlassButton(viewModel.glassEnabled)
                                Spacer()
                                HelpPopover(text: t(.sHelpBgcolor))
                            }
                        }
                        .onAppear {
                            bgHexDraft = viewModel.wallpaperBackgroundColorHex
                        }
                    }
                    .padding(.vertical, 4)
                } label: {
                    Text(t(.sGroupBasic)).appFont(.headline)
                }
                .frame(maxWidth: .infinity)

                liquidGlassCard
            }
        }
        .padding()
    }

    /// Liquid Glass の有効化・厚み・ティント・ライトダーク別設定・リセットのカード。
    private var liquidGlassCard: some View {
        GlassCard {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text(t(.sGlassEnabled)).appFont(.headline)
                    HStack {
                        Toggle(t(.sGlassEnabled), isOn: $viewModel.glassEnabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                        Spacer()
                    }
                }
                Group {
                    GridRow {
                        Text(t(.sGlassStyle)).appFont(.headline)
                        HStack {
                            Picker(t(.sGlassStyle), selection: $viewModel.glassStyleIndex) {
                                Text(t(.sGlassStyleThin)).tag(0)
                                Text(t(.sGlassStyleRegular)).tag(1)
                                Text(t(.sGlassStyleThick)).tag(2)
                                Text(t(.sGlassStyleClear)).tag(3)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 340)
                            Spacer()
                        }
                    }
                    GridRow {
                        Text(t(.sGlassTint)).appFont(.headline)
                        HStack {
                            Slider(value: $viewModel.glassTintOpacity, in: 0.0...0.6, step: 0.01)
                                .frame(maxWidth: .infinity)
                            Text(tintPercentText(viewModel.glassTintOpacity)).appFont(.body)
                                .monospacedDigit()
                                .frame(width: 44, alignment: .trailing)
                            HelpPopover(text: t(.sGlassTintHelp))
                            Spacer()
                        }
                    }
                    GridRow {
                        Text(t(.sGlassSeparateTint)).appFont(.headline)
                        HStack {
                            Toggle(t(.sGlassSeparateTint), isOn: $viewModel.glassUseSeparateDarkTint)
                                .labelsHidden()
                                .toggleStyle(.switch)
                            Spacer()
                        }
                    }
                    if viewModel.glassUseSeparateDarkTint {
                        GridRow {
                            Text(t(.sGlassLightTint)).appFont(.headline)
                            HStack {
                                Slider(value: $viewModel.glassLightTintOpacity, in: 0.0...0.6, step: 0.01)
                                    .frame(maxWidth: .infinity)
                                Text(tintPercentText(viewModel.glassLightTintOpacity)).appFont(.body)
                                    .monospacedDigit()
                                    .frame(width: 44, alignment: .trailing)
                                Spacer()
                            }
                        }
                    }
                }
                .disabled(!viewModel.glassEnabled)
                GridRow {
                    Text("")
                    HStack {
                        Spacer()
                        Button(t(.sGlassReset)) {
                            viewModel.resetLiquidGlassSettings()
                        }
                        .nativeGlassButton(viewModel.glassEnabled)
                    }
                }
            }
            .padding(.vertical, 4)
        } label: {
            Text(t(.sGlassGroup)).appFont(.headline)
        }
        .frame(maxWidth: .infinity)
    }

    private func tintPercentText(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    private func wallpaperLabel(for option: WallpaperOption) -> String {
        if option.name == WallpaperSelection.noneName {
            return t(.sNone)
        }
        return option.label(language: lang)
    }

    private func appearanceText(_ mode: AppearanceMode) -> String {
        switch mode {
        case .auto: return t(.sAppearanceAuto)
        case .light: return t(.sAppearanceLight)
        case .dark: return t(.sAppearanceDark)
        }
    }

    private func appearanceIcon(_ mode: AppearanceMode) -> String {
        switch mode {
        case .auto: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon.fill"
        }
    }

    private func fontSizeText(_ option: FontSizeOption) -> String {
        switch option {
        case .small: return t(.sFontSizeSmall)
        case .standard: return t(.sFontSizeStandard)
        case .large: return t(.sFontSizeLarge)
        }
    }

    private func fontSizeIcon(_ option: FontSizeOption) -> String {
        switch option {
        case .small: return "textformat.size.smaller"
        case .standard: return "textformat.size"
        case .large: return "textformat.size.larger"
        }
    }

    private var shuffleIntervalOptions: [Int] {
        [1, 5, 15, 30, 60, 240, 720, 1440]
    }

    private func shuffleIntervalLabel(_ minutes: Int) -> String {
        if lang.hasPrefix("ja") {
            if minutes == 1440 { return "1日ごと" }
            if minutes >= 60 { return "\(minutes / 60)時間ごと" }
            return "\(minutes)分ごと"
        } else {
            if minutes == 1440 { return "Every day" }
            if minutes == 60 { return "Every hour" }
            if minutes >= 60 { return "Every \(minutes / 60) hours" }
            if minutes == 1 { return "Every minute" }
            return "Every \(minutes) minutes"
        }
    }

    private var randomLabel: String {
        lang.hasPrefix("ja") ? "ランダム" : "Random"
    }

    private var shuffleLabel: String {
        lang.hasPrefix("ja") ? "背景画像のシャッフル" : "Wallpaper Shuffle"
    }

    private func parseHex(_ hex: String) -> Color? {
        var text = hex.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 6 { text = "FF" + text }
        guard text.count == 8, let value = UInt64(text, radix: 16) else { return nil }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    private func hexString(_ color: Color) -> String {
        let resolved = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return String(format: "#%02X%02X%02X", Int(red * 255), Int(green * 255), Int(blue * 255))
    }
}
