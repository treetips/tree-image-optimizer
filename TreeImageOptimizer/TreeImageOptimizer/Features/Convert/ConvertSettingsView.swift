import SwiftUI

/// 一括変換の最適化設定。
/// モードタブを設定カードのガラス面の先頭に置き、直下の「拡大」「圧縮」が
/// そのモードの対象であることを示す。
/// モードの特徴はモード名を見出しにした開閉パネルで示し、縦の長さを抑える。
struct ConvertSettingsView: View {
    @Bindable var viewModel: ConvertViewModel
    @Environment(\.locale) private var locale
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled

    private var lang: String { locale.language.languageCode?.identifier ?? "" }
    private func t(_ key: LocalizedStringResource) -> String { L10n.string(key, language: lang) }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    ConvertModeTabBar(mode: $viewModel.mode, localize: t)
                    HelpPopover(text: t(.cHelpMode))
                }

                ModeDescriptionCallout(
                    mode: viewModel.mode, isExpanded: $viewModel.modeNoteExpanded, localize: t)

                upscaleSection
                compressSection
            }
        } label: {
            Text(t(.cGroupSettings)).appFont(.headline)
        }
    }

    private var upscaleSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t(.cGroupUpscale)).appFont(.headline)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text(t(.cLabelEngine)).appFont(.headline)
                    HStack {
                        Picker(t(.cLabelEngine), selection: $viewModel.engine) {
                            ForEach(UpscaleEngine.allCases) { engine in
                                Text(engine.displayName).appFont(.body).tag(engine)
                            }
                        }
                        .labelsHidden()
                        .nativeGlassDropdown(liquidGlassEnabled)
                        Spacer()
                        HelpPopover(text: t(.cHelpEngine))
                    }
                }
                if viewModel.mode == .fixed || viewModel.engine == .upscayl {
                    GridRow {
                        Text(t(.cLabelModel)).appFont(.headline)
                        HStack {
                            Picker(
                                t(.cLabelModel),
                                selection: Binding(
                                    get: { viewModel.settings.selectedModelID },
                                    set: { viewModel.selectModel(id: $0) }
                                )
                            ) {
                                ForEach(viewModel.settings.modelOptions) { option in
                                    Text(option.label).appFont(.body).tag(option.id)
                                }
                            }
                            .labelsHidden()
                            .nativeGlassDropdown(liquidGlassEnabled)
                            Spacer()
                            HelpPopover(
                                text: viewModel.engine == .realCUGAN
                                    ? t(.cHelpRealcuganModel) : t(.cHelpModel))
                        }
                    }
                }
                if viewModel.mode == .fixed {
                    GridRow {
                        Text(t(.cLabelScale)).appFont(.headline)
                        HStack {
                            Slider(value: $viewModel.scale, in: viewModel.settings.scaleRange, step: 1)
                                .tint(SliderLoadLevel.scaleLevel(for: viewModel.scale).tint)
                            Text("\(Int(viewModel.scale))").appFont(.body).frame(width: 30)
                            Spacer()
                            HelpPopover(text: t(.cHelpScale))
                        }
                    }
                } else {
                    GridRow {
                        Text(t(.cLabelTargetSize)).appFont(.headline)
                        HStack {
                            Picker(t(.cLabelTargetSize), selection: $viewModel.targetSize) {
                                ForEach(TargetSize.allCases) { size in
                                    Text(size.label).appFont(.body).tag(size)
                                }
                            }
                            .labelsHidden()
                            .nativeGlassDropdown(liquidGlassEnabled)
                            Spacer()
                            HelpPopover(text: t(.cHelpTargetSize))
                        }
                    }
                    if viewModel.engine == .realCUGAN {
                        GridRow {
                            Text("").appFont(.headline)
                            Text(t(.cAutoRealcuganModel))
                                .appFont(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if viewModel.engine == .realCUGAN && !viewModel.settings.realCuganAvailable {
                    GridRow {
                        Text("").appFont(.headline)
                        Text(t(.cRealcuganUnavailable))
                            .appFont(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    private var compressSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t(.cGroupCompress)).appFont(.headline)
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    Text(t(.cLabelFormat)).appFont(.headline)
                    HStack {
                        Picker(t(.cLabelFormat), selection: $viewModel.format) {
                            Text("JPEG").appFont(.body).tag(OutputFormat.jpeg)
                            Text("PNG").appFont(.body).tag(OutputFormat.png)
                            Text("JPEG XL").appFont(.body).tag(OutputFormat.jpegXL)
                            Text("AV1").appFont(.body).tag(OutputFormat.av1)
                            Text("WebP").appFont(.body).tag(OutputFormat.webp)
                        }
                        .labelsHidden()
                        .nativeGlassDropdown(liquidGlassEnabled)
                        Spacer()
                        HelpPopover(text: t(.cHelpFormat))
                    }
                }
                if viewModel.mode == .fixed {
                    GridRow {
                        Text(t(.cLabelOptimizeType)).appFont(.headline)
                        HStack {
                            Picker(t(.cLabelOptimizeType), selection: $viewModel.optimizeType) {
                                Text(t(.cOptimizeAnime)).appFont(.body).tag(OptimizeType.anime)
                                Text(t(.cOptimizePhoto)).appFont(.body).tag(OptimizeType.photo)
                                Text(t(.cOptimizeSpeed)).appFont(.body).tag(OptimizeType.speed)
                                Text(t(.cOptimizeQuality)).appFont(.body).tag(OptimizeType.quality)
                            }
                            .labelsHidden()
                            .nativeGlassDropdown(liquidGlassEnabled)
                            Spacer()
                            HelpPopover(text: t(.cHelpOptimizeType))
                        }
                    }
                    GridRow {
                        Text(t(.cLabelQuality)).appFont(.headline)
                        HStack {
                            Slider(value: $viewModel.quality, in: 1...100, step: 1)
                                .tint(SliderLoadLevel.qualityLevel(for: viewModel.quality).tint)
                            Text("\(Int(viewModel.quality))").appFont(.body).frame(width: 40)
                            Spacer()
                            HelpPopover(text: t(.cHelpFormat))
                        }
                    }
                } else {
                    GridRow {
                        Text(t(.cLabelContentType)).appFont(.headline)
                        HStack {
                            Picker(t(.cLabelContentType), selection: $viewModel.contentType) {
                                ForEach(ContentType.allCases) { contentType in
                                    Text(t(contentType.l10nResource)).appFont(.body).tag(contentType)
                                }
                            }
                            .labelsHidden()
                            .nativeGlassDropdown(liquidGlassEnabled)
                            Spacer()
                            HelpPopover(text: t(.cHelpContentType))
                        }
                    }
                    GridRow {
                        Text(t(.cLabelQualityPreset)).appFont(.headline)
                        HStack {
                            Picker(t(.cLabelQualityPreset), selection: $viewModel.qualityPreset) {
                                ForEach(QualityPreset.allCases) { preset in
                                    Text(t(preset.l10nResource)).appFont(.body).tag(preset)
                                }
                            }
                            .labelsHidden()
                            .nativeGlassDropdown(liquidGlassEnabled)
                            Spacer()
                            HelpPopover(text: t(.cHelpQualityPreset))
                        }
                    }
                }
            }
        }
    }
}

/// 固定最適化 / 自動最適化を切り替えるタブ。
/// 上段タブと同じくアクティビティモニタのセグメントコントロールに寄せ、
/// カプセル型の帯（トラック）にまとめ、選択中だけを中立色のピルで示す。
/// Why not アクセント色の塗りピルにするか: 標準のセグメントよりもボタンらしく見え、
/// 上段タブと選択状態の見た目が揃わなくなるため。
/// 設定カードのガラスの上にガラスを重ねると濁るため、帯の面は薄い塗りだけにする。
private struct ConvertModeTabBar: View {
    @Binding var mode: ConvertMode
    let localize: (LocalizedStringResource) -> String

    @State private var hoveredMode: ConvertMode?
    @Namespace private var selectedPill
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 2) {
            ForEach(ConvertMode.allCases) { item in
                tabButton(item)
            }
        }
        .padding(3)
        .background {
            Capsule().fill(Color.primary.opacity(0.08))
        }
        .animation(.snappy(duration: 0.2), value: mode)
    }

    /// 選択中ピルの中立色。上段タブと同じく、ダークではトラックより明るいグレー、
    /// ライトでは白いピルとし、どちらも標準セグメントの見た目に合わせる。
    private var selectedPillFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.20) : Color.white.opacity(0.85)
    }

    private func tabButton(_ item: ConvertMode) -> some View {
        let selected = mode == item
        let hovering = hoveredMode == item
        return Button {
            mode = item
        } label: {
            HStack(spacing: 6) {
                Image(systemName: item.symbolName)
                Text(localize(item.l10nResource)).appFont(.body)
            }
            .fontWeight(selected ? .semibold : .regular)
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .padding(.horizontal, 18)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity)
            .background {
                if selected {
                    Capsule()
                        .fill(selectedPillFill)
                        .shadow(color: Color.black.opacity(0.18), radius: 2, y: 1)
                        .matchedGeometryEffect(id: "selectedModePill", in: selectedPill)
                } else if hovering {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering in
            if isHovering {
                hoveredMode = item
            } else if hoveredMode == item {
                hoveredMode = nil
            }
        }
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// 選択中モードの概要と得意・不得意を、GitHub Alerts風のコールアウトで示す。
/// コールアウト自体を見出しにして、モード名をクリックすると開閉できるようにする。
/// 「モードの特徴」という別ボタンは置かず、モード名と本文を同じパネルにまとめる。
private struct ModeDescriptionCallout: View {
    let mode: ConvertMode
    @Binding var isExpanded: Bool
    let localize: (LocalizedStringResource) -> String

    private var tint: Color {
        switch mode {
        case .fixed: return .blue
        case .auto: return .green
        }
    }

    var body: some View {
        CollapsibleCallout(
            tint: tint, icon: mode.symbolName, title: localize(mode.l10nResource),
            isExpanded: $isExpanded,
            expandedStateLabel: localize(.cCalloutExpanded),
            collapsedStateLabel: localize(.cCalloutCollapsed)
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text(localize(mode.summaryResource))
                    .appFont(.callout)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                detailRow(
                    icon: "checkmark.circle.fill", color: .green,
                    text: "\(localize(.cModeGood)): \(localize(mode.strengthResource))")
                detailRow(
                    icon: "exclamationmark.triangle.fill", color: .orange,
                    text: "\(localize(.cModeBad)): \(localize(mode.weaknessResource))")
            }
        }
    }

    private func detailRow(icon: String, color: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 14)
            Text(text)
                .appFont(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
