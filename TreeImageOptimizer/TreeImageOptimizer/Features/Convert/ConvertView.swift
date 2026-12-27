import AppKit
import SwiftUI

/// 一括画像変換画面。
/// 実行状態は共有の `ConvertJobStore` を参照するため、タブ切替で
/// Viewが再生成されても進捗・結果が維持される。
struct ConvertView: View {
    @State private var viewModel: ConvertViewModel
    private let jobStore: ConvertJobStore
    private let toolsReady: Bool
    @Environment(\.locale) private var locale
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled

    init(jobStore: ConvertJobStore, toolsReady: Bool = true) {
        self.jobStore = jobStore
        self.toolsReady = toolsReady
        let viewModel = ConvertViewModel(jobStore: jobStore)
        viewModel.toolsReady = toolsReady
        _viewModel = State(initialValue: viewModel)
    }

    private var lang: String { locale.language.languageCode?.identifier ?? "" }
    private func t(_ key: LocalizedStringResource) -> String { L10n.string(key, language: lang) }

    private func selectFolder(isInput: Bool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            if isInput {
                viewModel.inputFolderPath = url.path
            } else {
                viewModel.outputFolderPath = url.path
            }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Color.clear.frame(height: 1).id("convertTop")
                    ConvertInputCard(viewModel: viewModel, localize: t) {
                        selectFolder(isInput: true)
                    }

                    ConvertSettingsView(viewModel: viewModel)

                    GlassCard {

                        HStack {
                            Text(t(.cLabelParallel)).appFont(.headline)
                            Slider(value: $viewModel.parallelCount, in: 1...viewModel.settings.maxParallel, step: 1)
                                .tint(
                                    SliderLoadLevel.parallelLevel(
                                        parallel: viewModel.parallelCount,
                                        maxParallel: viewModel.settings.maxParallel
                                    ).tint
                                )
                            Text("\(Int(viewModel.parallelCount))").appFont(.body).frame(width: 30)
                            HelpPopover(text: t(.cHelpParallel))
                        }
                        .padding(.vertical, 4)
                    } label: {
                        Text(t(.cGroupProcess)).appFont(.headline)
                    }

                    GlassCard {

                        HStack {
                            Text(t(.cLabelOutputFolder)).appFont(.headline)
                            Button {
                                selectFolder(isInput: false)
                            } label: {
                                Text(t(.cFolderButton)).appFont(.body)
                            }
                            .nativeGlassButton(liquidGlassEnabled)
                            TextField(t(.cLabelOutputFolder), text: $viewModel.outputFolderPath)
                                .appFont(.body)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6).stroke(
                                        viewModel.outputFolderHasError ? Color.red : Color.clear,
                                        lineWidth: 2))
                            HelpPopover(text: t(.cHelpOutputFolder))
                        }
                        .padding(.vertical, 4)
                    } label: {
                        Text(t(.cGroupOutput)).appFont(.headline)
                    }

                    GlassCTAButton(
                        title: jobStore.isRunning ? t(.cRunning) : t(.cRun),
                        disabled: !viewModel.canRun,
                        systemImage: "play.fill",
                        flowingLight: true
                    ) {
                        viewModel.runConversion()
                        // 実行結果が見えるよう画面最下部へ自動スクロールする。
                        Task {
                            try? await Task.sleep(nanoseconds: 500_000_000)
                            withAnimation {
                                proxy.scrollTo("convertBottom", anchor: .bottom)
                            }
                        }
                    }

                    if jobStore.isRunning {
                        ConvertRunControlsView(jobStore: jobStore, lang: lang)
                    }

                    ConvertResultSummary(jobStore: jobStore, lang: lang)

                    GlassCard {

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Toggle(isOn: $viewModel.showWaiting) {
                                    Text(t(.statusWaitingIcon)).appFont(.body)
                                }
                                Toggle(isOn: $viewModel.showRunning) {
                                    Text(t(.statusRunningIcon)).appFont(.body)
                                }
                                Toggle(isOn: $viewModel.showSuccess) {
                                    Text(t(.statusSuccessIcon)).appFont(.body)
                                }
                                Toggle(isOn: $viewModel.showFailure) {
                                    Text(t(.statusFailureIcon)).appFont(.body)
                                }
                                Toggle(isOn: $viewModel.showCancelled) {
                                    Text(t(.statusCancelledIcon)).appFont(.body)
                                }
                            }
                            .toggleStyle(.checkbox)
                            HStack {
                                ProgressView(value: jobStore.progressPercent, total: 100)
                                Text("\(Int(jobStore.progressPercent))%")
                                    .frame(width: 64, alignment: .trailing)
                                    .appFont(.headline)
                            }
                            Table(viewModel.filteredRows(for: jobStore.rows)) {
                                TableColumn(t(.cColFileName)) { row in
                                    Text(row.fileName).appFont(.body)
                                }
                                TableColumn(t(.cColBefore)) { row in
                                    FileLinkCell(path: row.sourcePath, missingMessage: t(.cMissingFile))
                                }
                                .width(min: 30, ideal: 40, max: 50)
                                TableColumn(t(.cColUpscale)) { row in
                                    Text(row.upscale.label(language: lang)).appFont(.body)
                                }
                                .width(min: 40, ideal: 62, max: 90)
                                TableColumn(t(.cColCompress)) { row in
                                    Text(row.compress.label(language: lang)).appFont(.body)
                                }
                                .width(min: 40, ideal: 52, max: 90)
                                TableColumn(t(.cColOutput)) { row in
                                    Text(row.output.label(language: lang)).appFont(.body)
                                }
                                .width(min: 40, ideal: 52, max: 90)
                                TableColumn(t(.cColAfter)) { row in
                                    FileLinkCell(path: row.outputPath, missingMessage: t(.cMissingFile))
                                }
                                .width(min: 30, ideal: 40, max: 50)
                                TableColumn(t(.cColPreview)) { row in
                                    ConvertPreviewCell(
                                        beforePath: row.sourcePath, afterPath: row.outputPath,
                                        title: t(.cPreviewTitle), beforeLabel: t(.cColBefore),
                                        afterLabel: t(.cColAfter), missingMessage: t(.cMissingFile),
                                        isEnabled: row.output == .success)
                                }
                                .width(min: 30, ideal: 40, max: 50)
                            }
                            // Why not minHeight か: 行高の更新に合わせて Table の高さが
                            // 変わると、外側の ScrollView と制約の再計算が連鎖して
                            // 「Update Constraints in Window」のループで落ちるため、
                            // 結果表の高さを固定する。
                            .frame(height: 360)
                        }
                        .padding(.vertical, 4)
                    } label: {
                        Text(t(.cGroupResult)).appFont(.headline)
                    }
                    Color.clear.frame(height: 1).id("convertBottom")
                }
                .padding(.horizontal)
                .padding(.bottom, 0)
            }
            .safeAreaInset(edge: .bottom) {
                // Apple Musicのダイナミックタブバーのように、
                // フッターとトップへ戻るボタンを独立した2つのガラスでフローティング表示する。
                HStack(alignment: .bottom, spacing: 12) {
                    HStack(spacing: 16) {
                        FooterStat(icon: "photo.stack", text: "\(t(.cFooterTarget)): \(jobStore.rows.count)")
                        FooterStat(
                            icon: "checkmark.circle", iconColor: .green,
                            text: "\(t(.cFooterSuccess)): \(jobStore.successCount)")
                        FooterStat(
                            icon: "xmark.circle", iconColor: .red,
                            text: "\(t(.cFooterFailure)): \(jobStore.failureCount)")
                        FooterStat(icon: "clock", text: t(.cElapsed(Float(jobStore.elapsedMinutes))))
                        // キャンセル待ちは完了件数が増えないため、残り時間を出さない。
                        let eta =
                            jobStore.isRunning && !jobStore.isCancelling
                            ? jobStore.estimatedRemainingMinutes : nil
                        if let eta {
                            FooterStat(icon: "hourglass", text: t(.cRemaining(Float(eta))))
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .glassEffect(
                        .regular.tint(Color.accentColor.opacity(GlassStyle.footerTintOpacity)).interactive(),
                        in: RoundedRectangle(cornerRadius: GlassStyle.footerCornerRadius)
                    )
                    Button {
                        withAnimation {
                            proxy.scrollTo("convertTop", anchor: .top)
                        }
                    } label: {
                        Image(systemName: "arrow.up")
                            .appFont(.title3)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(
                        .regular.tint(Color.accentColor.opacity(GlassStyle.footerTintOpacity)).interactive(),
                        in: .circle
                    )
                    .help(t(.cBackToTop))
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
        }
        .onChange(of: toolsReady) { _, ready in
            // Why not: ViewModelの初期化はツール展開の完了前に走るため、
            // 完了後の再読込を欠かすと配置済みでも未配置表示のままになる。
            viewModel.toolsReady = ready
            if ready { viewModel.reloadTools() }
        }
    }
}

/// 実行中だけ表示する一時停止・キャンセルの操作。
/// 一時停止は区切りで効くため、押した直後も実行中のバッチは終わるまで進む。
private struct ConvertRunControlsView: View {
    var jobStore: ConvertJobStore
    var lang: String
    /// キャンセル確認ダイアログの表示状態。止める操作は取り消せないため必ず確認する。
    @State private var showsCancelConfirmation = false

    private func t(_ key: LocalizedStringResource) -> String { L10n.string(key, language: lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                GlassCTAButton(
                    title: jobStore.isPaused ? t(.cResume) : t(.cPause),
                    disabled: jobStore.isCancelling,
                    tint: .yellow,
                    systemImage: jobStore.isPaused ? "play.fill" : "pause.fill"
                ) {
                    if jobStore.isPaused {
                        jobStore.resume()
                    } else {
                        jobStore.pause()
                    }
                }
                GlassCTAButton(
                    title: t(.cCancel), disabled: jobStore.isCancelling, tint: .red,
                    systemImage: "xmark"
                ) {
                    showsCancelConfirmation = true
                }
            }
            if jobStore.isCancelling || jobStore.isPaused {
                Text(jobStore.isCancelling ? t(.cCancelling) : t(.cPaused))
                    .appFont(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .alert(t(.cCancelConfirmTitle), isPresented: $showsCancelConfirmation) {
            Button(t(.cCancelConfirmAction), role: .destructive) {
                jobStore.cancel()
            }
            Button(t(.aCancel), role: .cancel) {}
        } message: {
            Text(t(.cCancelConfirmMessage))
        }
    }
}

/// 実行結果メッセージと、失敗のみ再実行のボタン。
/// `ConvertView` 本体の行数制限（type_body_length）を守るため分離する。
private struct ConvertResultSummary: View {
    var jobStore: ConvertJobStore
    var lang: String

    private func t(_ key: LocalizedStringResource) -> String { L10n.string(key, language: lang) }

    var body: some View {
        // 実行が終わると操作ボタンごと消えるため、結果（成功・混在・キャンセル）は
        // この位置に残す。Why not 通知だけに任せるか: 通知を切っている設定でも
        // キャンセル後に何が起きたか分からなくなるため。
        if !jobStore.isRunning, !jobStore.resultMessage.isEmpty {
            Text(jobStore.resultMessage)
                .appFont(.body)
                .foregroundStyle(.secondary)
        }
        // 実行中でなく失敗行があるときのみ表示する。
        if jobStore.canRetryFailed {
            GlassCTAButton(
                title: t(.cRetryFailed), disabled: false, systemImage: "arrow.clockwise"
            ) {
                jobStore.retryFailed()
            }
        }
    }
}

/// 入力カード（対象フォルダ・対象ファイル・対応フォーマット）。
/// `ConvertView` 本体の行数制限（type_body_length）を守るため分離する。
private struct ConvertInputCard: View {
    @Bindable var viewModel: ConvertViewModel
    let localize: (LocalizedStringResource) -> String
    let selectInputFolder: () -> Void
    @Environment(\.liquidGlassEnabled) private var liquidGlassEnabled

    private func t(_ key: LocalizedStringResource) -> String { localize(key) }

    var body: some View {
        GlassCard {

            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    GridRow {
                        Text(t(.cLabelTargetFolder)).appFont(.headline)
                        HStack {
                            Button {
                                selectInputFolder()
                            } label: {
                                Text(t(.cFolderButton)).appFont(.body)
                            }
                            .nativeGlassButton(liquidGlassEnabled)
                            TextField(t(.cLabelTargetFolder), text: $viewModel.inputFolderPath)
                                .appFont(.body)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(
                                            viewModel.inputFolderHasError ? Color.red : Color.clear,
                                            lineWidth: 2
                                        )
                                )
                            HelpPopover(text: t(.cHelpTargetFolder))
                        }
                    }
                    GridRow {
                        Text(t(.cLabelTargetFiles)).appFont(.headline)
                        HStack {
                            Picker(t(.cLabelTargetFiles), selection: $viewModel.targetFilter) {
                                Text(t(.cFilterOneDay)).appFont(.body).tag(TargetFilter.oneDay)
                                Text(t(.cFilterThreeDays)).appFont(.body).tag(TargetFilter.threeDays)
                                Text(t(.cFilterSevenDays)).appFont(.body).tag(TargetFilter.sevenDays)
                                Text(t(.cFilterThirtyDays)).appFont(.body).tag(TargetFilter.thirtyDays)
                                Text(t(.cFilterAll)).appFont(.body).tag(TargetFilter.all)
                            }
                            .labelsHidden()
                            .nativeGlassDropdown(liquidGlassEnabled)
                            Spacer()
                            HelpPopover(text: t(.cHelpTargetFiles))
                        }
                    }
                }
                // 対応している入力形式を、対象ファイルの絞り込み直下で示す。
                SupportedFormatsCallout(
                    localize: localize, extensions: TargetFiles.supportedExtensions,
                    expanded: $viewModel.formatsExpanded)
            }
            .padding(.vertical, 4)
        } label: {
            Text(t(.cGroupInput)).appFont(.headline)
        }
    }
}
