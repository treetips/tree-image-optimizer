import AppKit
import Combine
import OSLog
import SwiftUI

private let appearanceLogger = Logger(
    subsystem: "com.treeimageoptimizer.TreeImageOptimizer",
    category: "appearance"
)

/// 背景画像切替のクロスフェード時間（秒）。
private let wallpaperCrossfadeSeconds: Double = 0.5

/// 最上段タブ＋コンテンツ。設定とAboutはダイアログで開く。
/// 背景に設定画面で選んだ壁紙（不透明度・背景色付き）を表示し、選択言語を適用する。
/// 更新結果のダイアログは常時表示のここで出す（メニュー操作時も前面に表示するため）。
struct RootView: View {
    @State private var navigation: MainNavigation
    @Bindable var settingsDialog: SettingsDialogState
    @State private var settings: SettingsViewModel
    @State private var updateCheck: UpdateCheckController
    @State private var toolsUpdate: ToolsUpdateController
    @State private var convertJobStore: ConvertJobStore
    @State private var easyConvertJobStore: EasyConvertJobStore
    @State private var bootstrap: ToolBootstrapModel
    // クロスフェード中に前面の下へ置いておく直前の壁紙。フェード完了後に解放する。
    @State private var outgoingWallpaper: OutgoingWallpaper?
    // 直前に背景画像の切替が起きた時刻。フェードの中断判定に使う。
    @State private var lastWallpaperChangeDate = Date.distantPast

    init(
        navigation: MainNavigation = MainNavigation(),
        settingsDialog: SettingsDialogState = SettingsDialogState(),
        settings: SettingsViewModel = SettingsViewModel(),
        updateCheck: UpdateCheckController = UpdateCheckController(),
        toolsUpdate: ToolsUpdateController = ToolsUpdateController(),
        bootstrap: ToolBootstrapModel = ToolBootstrapModel(),
        convertJobStore: ConvertJobStore = ConvertJobStore(),
        easyConvertJobStore: EasyConvertJobStore = EasyConvertJobStore()
    ) {
        _navigation = State(initialValue: navigation)
        self.settingsDialog = settingsDialog
        _settings = State(initialValue: settings)
        _updateCheck = State(initialValue: updateCheck)
        _toolsUpdate = State(initialValue: toolsUpdate)
        _bootstrap = State(initialValue: bootstrap)
        _convertJobStore = State(initialValue: convertJobStore)
        _easyConvertJobStore = State(initialValue: easyConvertJobStore)
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topTabBar
                ZStack {
                    if !settings.glassEnabled {
                        contentBackdrop
                    }
                    detailContent
                        .padding(.top, 8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .background {
                if settings.glassEnabled {
                    // バーと本体を別々のガラス面にすると継ぎ目に線が出るため、1枚のガラス面で敷き通す。
                    ZStack {
                        if wallpaperURL != nil {
                            backgroundImage.opacity(0.25)
                        }
                        ConfigurableGlassBackground(
                            configuration: settings.liquidGlassConfiguration,
                            shape: Rectangle(),
                            minimumBlackTint: 0.20
                        )
                    }
                    .allowsHitTesting(false)
                    .ignoresSafeArea(edges: .top)
                }
            }
            .environment(\.locale, settings.effectiveLocale)
            .preferredColorScheme(appearanceScheme)
            .environment(\.sizeCategory, AppTheme.sizeCategory(for: settings.fontSize))
            .environment(\.appFontScale, AppTheme.fontScale(for: settings.fontSize))
            .onAppear {
                logAppearance(context: "appear")
                // 起動時にサイレント確認し、ヘッダーの更新カードに反映する。
                updateCheck.refreshAvailability()
                // 初回はtools展開が必要なため、揃うまで操作をブロックする。
                bootstrap.start()
                // 共有Modelが別ウィンドウですでに準備を済ませている場合も確認する。
                if bootstrap.isReady { toolsUpdate.refreshAvailability() }
            }
            .onChange(of: bootstrap.isReady) { _, isReady in
                // 不足準備と日常の更新確認が同時に動かないよう、準備完了後に確認する。
                if isReady {
                    toolsUpdate.refreshAvailability()
                }
            }
            .disabled(!bootstrap.isReady)
            #if DEBUG
                // 開発ビルドと配布版を見分けられるようにバッジを表示する。
                // ツールバーに置くとタブのラベルが省略されるため、アプリ下部に浮かせる。
                // 変換画面の下部フッター（高さ約52pt）と重ならないよう、その上にずらす。
                DevelopmentBadge(language: settings.language)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 16)
                    .padding(.bottom, 60)
                    .allowsHitTesting(false)
            #endif
            if !bootstrap.isReady {
                bootstrapOverlay
            }
        }
        .ignoresSafeArea(edges: [.top])
        .environment(\.liquidGlassEnabled, settings.glassEnabled)
        .background {
            GlassWindowConfigurator(
                glassEnabled: settings.glassEnabled,
                fallbackColor: NSColor(backgroundColor)
            )
        }
        .onChange(of: settings.appearance) {
            logAppearance(context: "change")
        }
        .onChange(of: settings.fontSize) {
            logFontSize()
        }
        .onReceive(
            DistributedNotificationCenter.default().publisher(
                for: Notification.Name("AppleInterfaceThemeChangedNotification")
            )
        ) { _ in
            // 自動モード時はmacOS設定の変更に追従して背景色を更新する。
            settings.refreshAutoBackgroundColor()
        }
        // 設定ウィンドウ表示中は同じアラートを設定ウィンドウ側で出すため、こちらは抑止する。
        .alert(
            Text(L10n.string(.aLatest, language: settings.language))
                .font(AppTheme.font(.headline, scale: fontScale)),
            isPresented: Binding(
                get: { !settingsDialog.isPresented && updateCheck.latestDialog },
                set: { updateCheck.latestDialog = $0 }
            )
        ) {
            Button {
            } label: {
                Text(L10n.string(.aOk, language: settings.language))
                    .font(AppTheme.font(.body, scale: fontScale))
            }
        } message: {
            Text(L10n.string(.aLatestMsg, language: settings.language))
                .font(AppTheme.font(.body, scale: fontScale))
        }
        .alert(
            Text(L10n.string(.aCheckFailed, language: settings.language))
                .font(AppTheme.font(.headline, scale: fontScale)),
            isPresented: Binding(
                get: { !settingsDialog.isPresented && updateCheck.errorDialog != nil },
                set: { if !$0 { updateCheck.errorDialog = nil } }
            )
        ) {
            Button {
            } label: {
                Text(L10n.string(.aOk, language: settings.language))
                    .font(AppTheme.font(.body, scale: fontScale))
            }
        } message: {
            Text(updateCheck.errorDialog ?? "")
                .font(AppTheme.font(.body, scale: fontScale))
        }
        .alert(
            Text(L10n.string(.aRestartFailed, language: settings.language))
                .font(AppTheme.font(.headline, scale: fontScale)),
            isPresented: Binding(
                get: { !settingsDialog.isPresented && updateCheck.restartErrorDialog != nil },
                set: { if !$0 { updateCheck.restartErrorDialog = nil } }
            )
        ) {
            Button {
            } label: {
                Text(L10n.string(.aOk, language: settings.language))
                    .font(AppTheme.font(.body, scale: fontScale))
            }
        } message: {
            Text(updateCheck.restartErrorDialog ?? "")
                .font(AppTheme.font(.body, scale: fontScale))
        }
        // ツール更新の失敗ダイアログ。失敗理由を提示する。
        .alert(
            Text(L10n.string(.navInstallFailed, language: settings.language))
                .font(AppTheme.font(.headline, scale: fontScale)),
            isPresented: Binding(
                get: { !settingsDialog.isPresented && toolsUpdate.errorDialog != nil },
                set: { if !$0 { toolsUpdate.errorDialog = nil } }
            )
        ) {
            Button {
            } label: {
                Text(L10n.string(.aOk, language: settings.language))
                    .font(AppTheme.font(.body, scale: fontScale))
            }
        } message: {
            Text(toolsUpdate.errorDialog ?? "")
                .font(AppTheme.font(.body, scale: fontScale))
        }
    }

    /// ツール展開中の全画面オーバーレイ。揃うまで操作をブロックする。
    @ViewBuilder
    private var bootstrapOverlay: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                switch bootstrap.phase {
                case .checking:
                    ProgressView()
                    Text(L10n.string(.bootPreparing, language: settings.language))
                        .font(AppTheme.font(.body, scale: fontScale))
                case .installing(let fraction, let name):
                    ProgressView(value: fraction, total: 1.0)
                        .frame(maxWidth: 300)
                    Text("\(L10n.string(.bootPreparing, language: settings.language)) \(name)")
                        .font(AppTheme.font(.body, scale: fontScale))
                case .failed(let reason):
                    Text(L10n.string(.bootFailed, language: settings.language))
                        .font(AppTheme.font(.headline, scale: fontScale))
                    Text(reason)
                        .font(AppTheme.font(.footnote, scale: fontScale))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    // Why not ログをアプリ内で表示するか: 失敗原因は外部コマンドや
                    // ファイル操作にも及び、まず現物のログを開ける方が調査が速い。
                    Text(
                        L10n.string(.bootLogHint(bootstrap.logDirectoryURL.path), language: settings.language)
                    )
                    .font(AppTheme.font(.footnote, scale: fontScale))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    Button {
                        bootstrap.retry()
                    } label: {
                        Text(L10n.string(.bootRetry, language: settings.language))
                            .font(AppTheme.font(.body, scale: fontScale))
                    }
                    .buttonStyle(.borderedProminent)
                    Button {
                        NSWorkspace.shared.open(bootstrap.logDirectoryURL)
                    } label: {
                        Text(L10n.string(.bootOpenLogs, language: settings.language))
                            .font(AppTheme.font(.body, scale: fontScale))
                    }
                case .ready:
                    EmptyView()
                }
            }
            .padding()
        }
    }

    /// 設定の外観モードを配色に反映する。
    /// モディファイアの付け外しではなく値の変更で切り替える。
    /// 付け外しだとライト→自動のような遷移で配色が張り付くため。
    /// 自動はシステム設定を読み取って明示値に解決する。
    private var appearanceScheme: ColorScheme {
        switch settings.appearance {
        case AppearanceMode.light.rawValue: return .light
        case AppearanceMode.dark.rawValue: return .dark
        default: return systemScheme
        }
    }

    private var systemScheme: ColorScheme {
        SettingsViewModel.systemIsDark() ? .dark : .light
    }

    private var fontScale: CGFloat {
        AppTheme.fontScale(for: settings.fontSize)
    }

    /// 上段タブの一括変換ラベル右に表示する進捗%。
    private var convertProgressLabel: String {
        "\(Int(convertJobStore.progressPercent))%"
    }

    /// 実行中のタブはアイコンをローディング表示に切り替える。
    private func isItemRunning(_ item: MainTab) -> Bool {
        switch item {
        case .convert: return convertJobStore.isRunning
        case .easyConvert: return easyConvertJobStore.isRunning
        }
    }

    /// 診断用に文字の大きさ解決結果を記録する。
    private func logFontSize() {
        let message =
            "fontsize: setting=\(settings.fontSize), "
            + "sizeCategory=\(String(describing: AppTheme.sizeCategory(for: settings.fontSize)))"
        appearanceLogger.info("\(message, privacy: .public)")
    }

    /// 診断用に外観解決結果を記録する。ヘッドレスでも `log` コマンドで確認できる。
    private func logAppearance(context: String) {
        let systemStyle = SettingsViewModel.systemAppearanceName() ?? "(light)"
        let message =
            "appearance[\(context)]: setting=\(settings.appearance), "
            + "scheme=\(String(describing: appearanceScheme)), "
            + "bg=\(settings.effectiveWallpaperBackgroundColorHex), " + "system=\(systemStyle)"
        appearanceLogger.info("\(message, privacy: .public)")
    }

    private var backgroundColor: Color {
        parseHex(settings.effectiveWallpaperBackgroundColorHex) ?? .white
    }

    /// 表示対象の壁紙URL。「背景無し」選択時はnil。
    private var wallpaperURL: URL? {
        settings.wallpaperFileURL()
    }

    /// 直近の切替から、フェードと裏面解放が静まるまでの期間内かどうか。
    /// 期間内の追加切替はフェードを打ち切り即時切替にする。
    private var isWallpaperFadeSuppressed: Bool {
        lastWallpaperChangeDate.addingTimeInterval(wallpaperCrossfadeSeconds * 2) > Date.now
    }

    @ViewBuilder
    private var backgroundImage: some View {
        ZStack {
            // 直前の壁紙。不透明のまま背面に置き、新壁紙をその上へフェードインさせる。
            // 旧画像だけをフェードアウトさせると中間点で新旧が半透明になり、
            // 背景色が透けて一瞬濁って見えるため、不透明の裏面で隙間を埋める。
            if let outgoing = outgoingWallpaper {
                wallpaperLayer(outgoing.image)
                    .opacity(settings.wallpaperOpacity)
                    .transition(.opacity)
                    .task(id: outgoing.url) {
                        // フェード完了後に背面レイヤを解放する。解放もフェードさせることで、
                        // 不透明度が1未満のときに透明度が一度跳ねるのを防ぐ。
                        do {
                            try await Task.sleep(for: .milliseconds(Int(wallpaperCrossfadeSeconds * 1000)))
                        } catch {
                            // 解放待ちの間に次の切り替えが始まった場合は何もしない。
                            return
                        }
                        withAnimation(.easeInOut(duration: wallpaperCrossfadeSeconds)) {
                            outgoingWallpaper = nil
                        }
                    }
            }
            if let url = wallpaperURL, let image = NSImage(contentsOf: url) {
                wallpaperLayer(image)
                    .opacity(settings.wallpaperOpacity)
                    .id(url)
                    .transition(.opacity)
            }
        }
        .animation(
            isWallpaperFadeSuppressed ? nil : .easeInOut(duration: wallpaperCrossfadeSeconds), value: wallpaperURL
        )
        .onChange(of: wallpaperURL) { oldURL, newURL in
            guard let oldURL, let newURL, oldURL != newURL else { return }
            let changeDate = Date.now
            defer { lastWallpaperChangeDate = changeDate }
            // フェード中の追加切替では裏面を張り替えない。
            // 裏面と進行中のフェードアウト残骸の内容が食い違い画像がガタつくため。
            // .animation 側がこの時刻でフェードを無効化し、即時切替になる。
            guard !isWallpaperFadeSuppressed else { return }
            // 「背景無し」への切り替えは新壁紙が無いため背面レイヤを張らず、
            // 旧壁紙のフェードアウトでそのまま背景色へ戻す。
            guard let outgoingImage = NSImage(contentsOf: oldURL) else { return }
            outgoingWallpaper = OutgoingWallpaper(url: oldURL, image: outgoingImage)
        }
    }

    /// 壁紙1枚のレイヤ。縦にピッタリ合わせ、アスペクト比は維持する。
    private func wallpaperLayer(_ image: NSImage) -> some View {
        GeometryReader { geometry in
            let aspect = image.size.width / max(image.size.height, 1)
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(
                    width: geometry.size.height * aspect,
                    height: geometry.size.height
                )
                .clipped()
                .position(
                    x: geometry.frame(in: .local).midX,
                    y: geometry.frame(in: .local).midY
                )
        }
    }

}

extension RootView {
    /// 上段タブへ渡す表示内容。実行中のタブは進捗の種類に応じてバーと進捗率を持つ。
    private var headerTabItems: [HeaderTabTrack.Item] {
        MainTab.allCases.map { item in
            let convertRunning = item == .convert && convertJobStore.isRunning
            return HeaderTabTrack.Item(
                id: item,
                title: item.title(language: settings.language),
                systemImage: item.systemImage,
                isRunning: isItemRunning(item),
                progress: convertRunning ? convertJobStore.progressPercent : nil,
                progressText: convertRunning ? convertProgressLabel : nil
            )
        }
    }

    /// 最上段タブ。変換系画面だけを並べ、実行中はアイコンと進捗で状態を示す。
    private var topTabBar: some View {
        HStack(spacing: 4) {
            // 赤黄緑のトラフィックライト領域を空け、タブを同じ行に並べる（外側paddingと合わせ84pt）。
            Color.clear.frame(width: 72, height: 1)
            HeaderTabTrack(
                selection: Binding(
                    get: { navigation.selection },
                    set: { navigation.selection = $0 }
                ),
                items: headerTabItems,
                glassEnabled: settings.glassEnabled,
                fontScale: fontScale
            )
            // ボタン類の間の余白だけをドラッグ領域にし、チップやピルのクリックを奪わない。
            // Why not 理想幅のままに任せるか: ドラッグ領域が幅を取る前にタブが圧縮されて
            // ラベルが省略されるため、理想幅0・最低優先度にして最初に縮むようにする。
            WindowDragRepresentable()
                .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, maxHeight: 24)
                .layoutPriority(-1)
            UpdateCardsToolbar(
                updateCheck: updateCheck,
                toolsUpdate: toolsUpdate,
                toolsReady: bootstrap.isReady,
                updatesEnabled: !convertJobStore.isRunning && !easyConvertJobStore.isRunning,
                language: settings.language,
                fontScale: fontScale,
                colorScheme: appearanceScheme
            )
            // ネイティブ .toolbar に入れると標準のツールバー枠に吸収されてガラスが消えるため、
            // コンテンツ側に置いてOS標準のガラスで直接描画する。
            ToolbarIconGroup(
                glassEnabled: settings.glassEnabled,
                isDisabled: !bootstrap.isReady,
                items: [
                    ToolbarIconGroup.Item(
                        systemImage: "gearshape",
                        help: L10n.string(.navSettings, language: settings.language)
                    ) {
                        settingsDialog.open(.basic)
                    },
                    ToolbarIconGroup.Item(
                        systemImage: "info.circle",
                        help: L10n.string(.navAbout, language: settings.language)
                    ) {
                        settingsDialog.open(.about)
                    }
                ]
            )
        }
        .frame(height: 36)
        .padding(.horizontal, 12)
        .background {
            if settings.glassEnabled {
                // ガラス面は外側 VStack に1枚だけ敷いてあるためここは透明にして継ぎ目を出さない。
                // ドラッグは余白に置いた AppKit ビューが受けるため、背景はクリックを受けない。
                Color.clear
                    .allowsHitTesting(false)
            } else {
                backgroundColor
            }
        }
        .overlay(alignment: .bottom) {
            if !settings.glassEnabled {
                Divider()
            }
        }
    }

    /// ガラス無効時のメインコンテンツ背面。従来の背景色と壁紙画像を敷く。
    private var contentBackdrop: some View {
        ZStack {
            backgroundColor
            backgroundImage
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch navigation.selection {
        case .convert:
            // ツール更新中は tools/<name> が一時的に置換されるため、
            // 変換を抑止する（toolsReady を false にする）。
            ConvertView(
                jobStore: convertJobStore,
                toolsReady: bootstrap.isReady && !toolsUpdate.isInstalling)
        case .easyConvert:
            EasyConvertView(
                jobStore: easyConvertJobStore,
                toolsReady: bootstrap.isReady && !toolsUpdate.isInstalling)
        }
    }

    fileprivate func parseHex(_ hex: String) -> Color? {
        var normalizedHex = hex.trimmingCharacters(in: .whitespaces)
        if normalizedHex.hasPrefix("#") { normalizedHex.removeFirst() }
        if normalizedHex.count == 6 { normalizedHex = "FF" + normalizedHex }
        guard normalizedHex.count == 8, let value = UInt64(normalizedHex, radix: 16) else { return nil }
        let alpha = Double((value >> 24) & 0xFF) / 255
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        return Color(red: red, green: green, blue: blue, opacity: alpha)
    }
}

/// 上段タブ群。アクティビティモニタのセグメントコントロールと同じく、
/// カプセル型の帯（トラック）にまとめ、選択中のタブだけを中立色のピルで示す。
/// 非選択タブには常時の背景を付けず、ホバー時だけ薄い背景を出す。
/// Why not アクセント色の塗りピルにするか: 標準のセグメントよりもボタンらしく見え、
/// 切り替え可能な選択肢だと伝わりにくいため。
/// タブごとに独立したガラス面や枠を与えると、設定アイコンなどと同じ「押せるボタン」に見えて
/// 切り替え可能な選択肢だと伝わらないため、面は帯全体で1枚だけにする。
struct HeaderTabTrack: View {
    struct Item: Identifiable, Equatable {
        let id: MainTab
        let title: String
        let systemImage: String
        let isRunning: Bool
        /// 実行中の確定進捗（0〜100）。`nil` の実行中は不確定バーを出す。
        let progress: Double?
        /// 実行中にラベル右へ出す進捗率。`nil` なら出さない。
        let progressText: String?
    }

    @Binding var selection: MainTab
    let items: [Item]
    let glassEnabled: Bool
    let fontScale: CGFloat

    @State private var hoveredID: MainTab?
    @Namespace private var selectedPill
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                if items.count == 1 {
                    // Why not ボタンにするか: 切り替え先が1つしかないと押しても何も変わらず、死んだボタンになるため。
                    tabLabel(item, selected: true, hovering: false)
                } else {
                    tabButton(item)
                }
            }
        }
        .padding(3)
        .background { trackBackground }
        .animation(.snappy(duration: 0.2), value: selection)
    }

    @ViewBuilder
    private var trackBackground: some View {
        if glassEnabled {
            Color.clear.glassEffect(.regular, in: Capsule())
        } else {
            // Why not controlBackgroundColor か: ライトモードでは白くて白ピルが埋もれるため、
            // 標準セグメントと同じく薄いグレーでトラックを沈めてピルを浮かせる。
            Capsule().fill(Color.primary.opacity(0.08))
        }
    }

    /// 選択中ピルの中立色。ダークではトラックより明るいグレー、
    /// ライトでは白いピルとし、どちらも標準セグメントの見た目に合わせる。
    private var selectedPillFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.20) : Color.white.opacity(0.85)
    }

    private func tabButton(_ item: Item) -> some View {
        let selected = selection == item.id
        let hovering = hoveredID == item.id
        return Button {
            selection = item.id
        } label: {
            tabLabel(item, selected: selected, hovering: hovering)
        }
        .buttonStyle(.plain)
        .onHover { isHovering in
            if isHovering {
                hoveredID = item.id
            } else if hoveredID == item.id {
                hoveredID = nil
            }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func tabLabel(_ item: Item, selected: Bool, hovering: Bool) -> some View {
        let tint: Color = selected ? .primary : .accentColor
        return HStack(spacing: 6) {
            if item.isRunning {
                TabLoadingIcon(tint: tint)
            } else {
                Image(systemName: item.systemImage)
            }
            Text(item.title)
                .font(AppTheme.font(.body, scale: fontScale))
            if let progressText = item.progressText {
                Text(progressText)
                    .font(AppTheme.font(.caption, scale: fontScale))
                    .foregroundStyle(tint)
            }
        }
        .fontWeight(selected ? .semibold : .regular)
        .foregroundStyle(selected ? Color.primary : Color.secondary)
        .padding(.horizontal, 18)
        .padding(.vertical, 5)
        .background {
            if selected {
                Capsule()
                    .fill(selectedPillFill)
                    .shadow(color: Color.black.opacity(0.18), radius: 2, y: 1)
                    .matchedGeometryEffect(id: "selectedTabPill", in: selectedPill)
            } else if hovering {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                if item.isRunning {
                    if let progress = item.progress {
                        DeterminateLinearBar(progress: progress, tint: tint)
                    } else {
                        IndeterminateLinearBar(tint: tint)
                    }
                }
            }
        }
        .contentShape(Capsule())
    }
}

/// タブバー右端のアイコンボタン群。アクティビティモニタのツールバーと同じく、
/// 複数のアイコンを1つのカプセル枠にくっつけて並べ、間に細い区切りを入れる。
/// Why not アイコンごとに独立したガラス面にするか: ばらばらのボタンに見え、
/// ツールバーの一群としてまとまりにくいため。
/// 面は群全体で1枚だけにし、個々のボタンはホバー・押下時だけ薄い背景を出す。
struct ToolbarIconGroup: View {
    struct Item {
        let systemImage: String
        let help: String
        let action: () -> Void
    }

    let glassEnabled: Bool
    let isDisabled: Bool
    let items: [Item]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                if index > 0 {
                    Rectangle()
                        .fill(Color.primary.opacity(0.14))
                        .frame(width: 1, height: 16)
                }
                ToolbarIconGroupButton(item: items[index], isDisabled: isDisabled)
            }
        }
        .padding(.horizontal, 3)
        .padding(.vertical, 3)
        .background { groupBackground }
    }

    @ViewBuilder
    private var groupBackground: some View {
        if glassEnabled {
            Color.clear.glassEffect(.regular, in: Capsule())
        } else {
            Capsule().fill(Color.primary.opacity(0.08))
        }
    }
}

/// 群内のアイコンボタン1つ。ホバーと押下でだけ薄い背景を出してフィードバックする。
private struct ToolbarIconGroupButton: View {
    let item: ToolbarIconGroup.Item
    let isDisabled: Bool

    @State private var hovering = false

    var body: some View {
        // .buttonStyle(.glass) では合成マウスイベントが効かないケースがあるため、
        // .plain + 群のガラス面の内側でクリック領域を確保する。
        Button(action: item.action) {
            Image(systemName: item.systemImage)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 36, height: 28)
                .background {
                    if hovering {
                        Capsule().fill(Color.primary.opacity(0.08))
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(ToolbarIconGroupButtonStyle())
        .disabled(isDisabled)
        .help(item.help)
        .accessibilityLabel(item.help)
        .onHover { hovering = $0 }
    }
}

/// 押下時だけ薄い背景を出すボタンスタイル。ホバー背景はラベル側で出す。
private struct ToolbarIconGroupButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                if configuration.isPressed {
                    Capsule().fill(Color.primary.opacity(0.12))
                }
            }
    }
}

/// クロスフェード中に背面へ残しておく直前の壁紙。
private struct OutgoingWallpaper {
    let url: URL
    let image: NSImage
}

/// 実行中メニュー用のローディングアイコン。テーマカラーで回転表示する。
/// `ProgressView` のスピナーはmacOSで着色が効かないため、SF Symbolsで自前表示する。
private struct TabLoadingIcon: View {
    /// アイコンの色。ベタ塗りの選択タブ上では白、それ以外ではテーマカラーを渡す。
    var tint: Color = .accentColor
    @State private var spinning = false

    var body: some View {
        Image(systemName: "arrow.triangle.2.circlepath")
            .foregroundStyle(tint)
            .rotationEffect(.degrees(spinning ? 360 : 0))
            .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: spinning)
            .onAppear { spinning = true }
    }
}

/// 進捗連動の細いリニアバー。標準の `ProgressView` より細くするため自前表示する。
/// `tint` はアクセント色の上に重ねる更新カードなど、背景に合わせた色が必要な場合に上書きする。
private struct DeterminateLinearBar: View {
    var progress: Double
    var tint: Color = .accentColor

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(tint.opacity(0.25))
                    .frame(height: 3)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(tint)
                    .frame(width: barWidth(total: geometry.size.width), height: 3)
            }
        }
        .frame(height: 3)
    }

    private func barWidth(total: CGFloat) -> CGFloat {
        total * min(max(progress, 0), 100) / 100
    }
}

/// MUIのLinear indeterminate風のバー。標準SwiftUIのみで実装する。
/// 進捗%がない場合（かんたん変換の1ファイル処理など）に使う。
private struct IndeterminateLinearBar: View {
    @State private var move = false
    var tint: Color = .accentColor

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let barWidth = max(width * 0.35, 24)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(tint.opacity(0.25))
                    .frame(height: 3)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(tint)
                    .frame(width: barWidth, height: 3)
                    .offset(x: move ? width - barWidth : 0)
                    .animation(
                        .easeInOut(duration: 1).repeatForever(autoreverses: true),
                        value: move
                    )
                    .onAppear { move = true }
            }
        }
        .frame(height: 3)
    }
}

extension MainTab {
    fileprivate func title(language: String) -> String {
        switch self {
        case .convert: return L10n.string(.navConvert, language: language)
        case .easyConvert: return L10n.string(.navEasyConvert, language: language)
        }
    }

    fileprivate var systemImage: String {
        switch self {
        case .convert: return "photo.badge.arrow.down"
        case .easyConvert: return "wand.and.stars"
        }
    }
}
