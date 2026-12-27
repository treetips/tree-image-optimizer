import AppKit
import OSLog
import SwiftUI

/// かんたん画像変換画面。ドロップした画像を即座に変換する。
/// 実行状態は共有の `EasyConvertJobStore` を参照するため、タブ切替で
/// Viewが再生成されても進捗・結果が維持される。
struct EasyConvertView: View {
    @State private var viewModel: EasyConvertViewModel
    private let jobStore: EasyConvertJobStore
    private let toolsReady: Bool
    @State private var isDropTargeted = false
    @Environment(\.locale) private var locale
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled

    init(jobStore: EasyConvertJobStore, toolsReady: Bool = true) {
        self.jobStore = jobStore
        self.toolsReady = toolsReady
        let viewModel = EasyConvertViewModel(jobStore: jobStore)
        viewModel.toolsReady = toolsReady
        _viewModel = State(initialValue: viewModel)
    }

    private var lang: String { locale.language.languageCode?.identifier ?? "" }
    private func t(_ key: LocalizedStringResource) -> String { L10n.string(key, language: lang) }

    private func selectOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            viewModel.outputFolderPath = url.path
        }
    }

    /// ドロップエリアのクリックでファイル選択ダイアログを開く。
    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            viewModel.acceptFileURLs(panel.urls)
        }
    }

    /// 直近の変換結果に応じたエリアの枠色。成功=緑、失敗=赤、未実行=グレー。
    private var dropBorderColor: Color {
        if isDropTargeted { return .accentColor }
        switch jobStore.lastRunSucceeded {
        case true: return .green
        case false: return .red
        case nil: return .secondary.opacity(0.4)
        }
    }

    /// 入力エリアの有効条件。実行中と出力フォルダの検証エラー時は受け付けない。
    /// 終了すれば `isRunning` が戻り自動的に有効になる。
    private var inputEnabled: Bool {
        toolsReady && !jobStore.isRunning && !viewModel.outputFolderHasError
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 一括画面と上部余白を合わせるためのスペーサー。
                Color.clear
                    .frame(height: 1)
                GlassCard {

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
                        if viewModel.engine == .realCUGAN && !viewModel.settings.realCuganAvailable {
                            GridRow {
                                Text("")
                                Text(t(.cRealcuganUnavailable))
                                    .appFont(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } label: {
                    Text(t(.cGroupUpscale)).appFont(.headline)
                }

                GlassCard {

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
                    }
                    .padding(.vertical, 4)
                } label: {
                    Text(t(.cGroupCompress)).appFont(.headline)
                }

                GlassCard {

                    HStack {
                        Text(t(.cLabelOutputFolder)).appFont(.headline)
                        Button {
                            selectOutputFolder()
                        } label: {
                            Text(t(.cFolderButton)).appFont(.body)
                        }
                        .nativeGlassButton(liquidGlassEnabled)
                        TextField(t(.cLabelOutputFolder), text: $viewModel.outputFolderPath)
                            .appFont(.body)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(
                                        viewModel.outputFolderHasError ? Color.red : Color.clear,
                                        lineWidth: 2
                                    )
                            )
                        HelpPopover(text: t(.cHelpOutputFolder))
                    }
                    .padding(.vertical, 4)
                } label: {
                    Text(t(.cGroupOutput)).appFont(.headline)
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        FileDropView(
                            isEnabled: inputEnabled,
                            onDropURLs: { viewModel.acceptFileURLs($0) },
                            onHighlightChanged: { isDropTargeted = $0 },
                            content: {
                                VStack(spacing: 8) {
                                    if jobStore.isRunning {
                                        ProgressView(value: jobStore.progressPercent, total: 100)
                                        Text("\(Int(jobStore.progressPercent))%")
                                            .appFont(.headline)
                                    } else {
                                        Text(t(.eDropHint))
                                            .appFont(.body)
                                            .multilineTextAlignment(.center)
                                            .foregroundStyle(.secondary)
                                        if toolsReady, !viewModel.canRun {
                                            Text(t(.eNeedOutputFolder))
                                                .appFont(.body)
                                                .multilineTextAlignment(.center)
                                                .foregroundStyle(.orange)
                                        }
                                    }
                                    if !jobStore.resultMessage.isEmpty {
                                        Text(jobStore.resultMessage)
                                            .appFont(.body)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 120)
                                .padding(.vertical, 4)
                            }
                        )
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(
                                    dropBorderColor,
                                    lineWidth: isDropTargeted || jobStore.lastRunSucceeded != nil ? 2 : 1
                                )
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if inputEnabled {
                                pickFiles()
                            }
                        }
                        .onHover { hovering in
                            if hovering {
                                NSCursor.pointingHand.push()
                            } else {
                                NSCursor.pop()
                            }
                        }
                        .disabled(!inputEnabled)
                        // 対応している入力形式を、ドロップエリアの直下で示す。
                        SupportedFormatsCallout(localize: t, extensions: TargetFiles.supportedExtensions)
                    }
                } label: {
                    Text(t(.cGroupInput)).appFont(.headline)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 0)
        }
        .onChange(of: toolsReady) { _, ready in
            // Why not: ViewModelの初期化はツール展開の完了前に走るため、
            // 完了後の再読込を欠かすと配置済みでも未配置表示のままになる。
            viewModel.toolsReady = ready
            if ready { viewModel.reloadTools() }
        }
    }
}

/// ドロップ受け付けのAppKitラッパー。ペーストボードからファイルURLを直接読む。
/// `isEnabled` がfalseの間はAppKitレベルでも受け付けない。
/// SwiftUIの `.disabled` だけでは `NSView` のドラッグ受け付けまで止まらないため。
struct FileDropView<Content: View>: NSViewRepresentable {
    var isEnabled: Bool = true
    var onDropURLs: ([URL]) -> Void
    var onHighlightChanged: (Bool) -> Void
    @ViewBuilder var content: () -> Content

    func makeNSView(context: Context) -> FileDropNSView {
        let view = FileDropNSView()
        view.isEnabled = isEnabled
        view.onDropURLs = onDropURLs
        view.onHighlightChanged = onHighlightChanged
        let hosting = NSHostingView(rootView: content())
        hosting.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: view.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        return view
    }

    func updateNSView(_ nsView: FileDropNSView, context: Context) {
        nsView.isEnabled = isEnabled
        nsView.onDropURLs = onDropURLs
        nsView.onHighlightChanged = onHighlightChanged
        if let hosting = nsView.subviews.first as? NSHostingView<Content> {
            hosting.rootView = content()
        }
    }
}

final class FileDropNSView: NSView {
    var isEnabled: Bool = true
    var onDropURLs: ([URL]) -> Void = { _ in }
    var onHighlightChanged: (Bool) -> Void = { _ in }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard isEnabled else { return [] }
        guard let types = sender.draggingPasteboard.types, types.contains(.fileURL) else { return [] }
        easyLogger.info("drag entered")
        onHighlightChanged(true)
        return .copy
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        onHighlightChanged(false)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard isEnabled else { return false }
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL] ?? []
        easyLogger.info("drop performed: urls=\(urls.count, privacy: .public)")
        onHighlightChanged(false)
        onDropURLs(urls)
        return true
    }
}
