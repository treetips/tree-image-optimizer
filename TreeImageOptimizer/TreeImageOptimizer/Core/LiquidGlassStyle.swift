import AppKit
import SwiftUI

/// Liquid Glass の設定値をまとめた値型。
/// タブバー・ツールバー・ダイアログ外枠で同じ解決ロジックを使い回すために集約する。
nonisolated struct LiquidGlassConfiguration: Equatable, Sendable {
    var glassEnabled: Bool = true
    var glassStyleIndex: Int = 1
    var glassTintOpacity: Double = 0.14
    var glassUseSeparateDarkTint: Bool = false
    var glassLightTintOpacity: Double = 0.10

    init(
        glassEnabled: Bool = true,
        glassStyleIndex: Int = 1,
        glassTintOpacity: Double = 0.14,
        glassUseSeparateDarkTint: Bool = false,
        glassLightTintOpacity: Double = 0.10
    ) {
        self.glassEnabled = glassEnabled
        self.glassStyleIndex = Self.clampedStyleIndex(glassStyleIndex)
        self.glassTintOpacity = Self.clampedTintOpacity(glassTintOpacity, fallback: 0.14)
        self.glassUseSeparateDarkTint = glassUseSeparateDarkTint
        self.glassLightTintOpacity = Self.clampedTintOpacity(glassLightTintOpacity, fallback: 0.10)
    }

    init(settings: ScreenSettings) {
        self.init(
            glassEnabled: settings.glassEnabled,
            glassStyleIndex: settings.glassStyleIndex,
            glassTintOpacity: settings.glassTintOpacity,
            glassUseSeparateDarkTint: settings.glassUseSeparateDarkTint,
            glassLightTintOpacity: settings.glassLightTintOpacity
        )
    }

    nonisolated static func clampedStyleIndex(_ value: Int) -> Int {
        (0...3).contains(value) ? value : 1
    }

    nonisolated static func clampedTintOpacity(_ value: Double, fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, 0.0), 0.6)
    }
}

private struct LiquidGlassEnabledKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// Liquid Glass を有効にするか。RootView から現在の設定値を流し込む。
    var liquidGlassEnabled: Bool {
        get { self[LiquidGlassEnabledKey.self] }
        set { self[LiquidGlassEnabledKey.self] = newValue }
    }
}

/// ガラスの厚みプリセット。インデックスは `settings.json` の保存値と対応する。
/// SwiftUI の公開プリセットが `.regular` / `.clear` のみのため、
/// ティントの強さとの組み合わせで見かけの厚みを段階的に変える。
nonisolated enum LiquidGlassStyle: Int, CaseIterable {
    case thin = 0
    case regular = 1
    case thick = 2
    case clear = 3

    var material: Glass {
        switch self {
        case .thin, .thick, .regular: return .regular
        case .clear: return .clear
        }
    }

    var tintOffset: Double {
        switch self {
        case .clear: return -0.15
        case .thin: return -0.08
        case .regular: return 0.0
        case .thick: return 0.10
        }
    }
}

/// 設定値から実際に使うガラスの材質・ティント色を解決する。
nonisolated enum LiquidGlassStyleResolver {
    static func tintOpacity(configuration: LiquidGlassConfiguration, colorScheme: ColorScheme) -> Double {
        let base =
            configuration.glassUseSeparateDarkTint
            ? (colorScheme == .dark ? configuration.glassTintOpacity : configuration.glassLightTintOpacity)
            : configuration.glassTintOpacity
        let style = LiquidGlassStyle(rawValue: configuration.glassStyleIndex) ?? .regular
        return min(max(base + style.tintOffset, 0.0), 0.6)
    }

    static func glass(
        configuration: LiquidGlassConfiguration,
        colorScheme: ColorScheme,
        minimumBlackTint: Double = 0
    ) -> Glass {
        let style = LiquidGlassStyle(rawValue: configuration.glassStyleIndex) ?? .regular
        // 下限はプリセットのオフセットを足す前のベース値に掛け、厚みプリセットの差を潰さない。
        let baseOpacity = max(
            minimumBlackTint,
            tintOpacity(configuration: configuration, colorScheme: colorScheme) - style.tintOffset
        )
        let opacity = min(max(baseOpacity + style.tintOffset, 0.0), 0.6)
        // Why not 白いティントにしないか: 明るい壁紙が透けたときに文字のコントラストが落ちるため。
        return style.material.tint(Color.black.opacity(opacity))
    }
}

/// Liquid Glass を使わない場合の下地。ウィンドウ内の壁紙をぼかして透かす。
struct GlassFallbackBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .withinWindow
        view.material = .windowBackground
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// 設定に従った Liquid Glass の背景。無効時は Material の下地に落とす。
struct ConfigurableGlassBackground<S: Shape>: View {
    let configuration: LiquidGlassConfiguration
    let shape: S
    var minimumBlackTint: Double = 0

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if configuration.glassEnabled {
            Color.clear.glassEffect(
                LiquidGlassStyleResolver.glass(
                    configuration: configuration,
                    colorScheme: colorScheme,
                    minimumBlackTint: minimumBlackTint
                ),
                in: shape
            )
        } else {
            GlassFallbackBackdrop()
                .clipShape(shape)
        }
    }
}

/// タブの背景。OS標準の Liquid Glass または従来のベタ塗りを適用する。
struct TabChipGlassModifier: ViewModifier {
    var isActive: Bool
    var nativeGlass: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if nativeGlass {
            let glass: Glass =
                isActive
                ? Glass.regular.tint(Color.accentColor.opacity(0.22)).interactive()
                : Glass.regular.interactive()
            // Why not GlassEffectContainer に入れないか: 隣接するタブ同士のガラスが1つに結合して形が崩れるため。
            content.glassEffect(glass, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else {
            content
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isActive ? Color.accentColor : Color(nsColor: .controlBackgroundColor))
                )
        }
    }
}

extension View {
    /// ボタンをOS標準の Liquid Glass スタイルにする。無効時は通常のボタンスタイルへ戻す。
    @ViewBuilder
    func nativeGlassButton(_ enabled: Bool, borderlessFallback: Bool = false) -> some View {
        if enabled {
            self.buttonStyle(LiquidGlassButtonStyle())
        } else if borderlessFallback {
            self.buttonStyle(.borderless)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    /// プルダウン等のネイティブコントロールへ Liquid Glass の外枠を付ける。
    /// コントロール自体の標準ガラスと重なる二重ガラスを許容して統一感を出す。
    @ViewBuilder
    func nativeGlassDropdown(_ enabled: Bool) -> some View {
        if enabled {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else {
            self
        }
    }
}

/// ツールバーの余白をウィンドウのドラッグ領域にする表現。
/// SwiftUI の WindowDragGesture はタイトルバー非表示のウィンドウで移動が始まらないため、
/// AppKit の performDrag に任せる。
struct WindowDragRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragView {
        WindowDragView()
    }

    func updateNSView(_ nsView: WindowDragView, context: Context) {}
}

/// ツールバーの余白をウィンドウのドラッグ領域にするビュー。
final class WindowDragView: NSView {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

/// メインウィンドウの背景とタイトルバーをガラス用に透過する。
/// ガラス無効時は不透明ウィンドウと従来の背景色へ戻し、従来の見た目を維持する。
struct GlassWindowConfigurator: NSViewRepresentable {
    let glassEnabled: Bool
    let fallbackColor: NSColor

    func makeNSView(context: Context) -> NSView {
        let view = ConfiguratorProbeView(frame: .zero)
        DispatchQueue.main.async { [weak view] in
            guard let window = view?.window else { return }
            Self.apply(to: window, glassEnabled: glassEnabled, fallbackColor: fallbackColor)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { [weak nsView] in
            guard let window = nsView?.window else { return }
            Self.apply(to: window, glassEnabled: glassEnabled, fallbackColor: fallbackColor)
        }
    }

    private static func apply(to window: NSWindow, glassEnabled: Bool, fallbackColor: NSColor) {
        // シート等の補助ウィンドウに適用するとレイアウトが崩れるためメインウィンドウのみ対象にする。
        guard !window.isSheet, !(window is NSPanel) else { return }
        if !window.styleMask.contains(.fullSizeContentView) {
            window.styleMask.insert(.fullSizeContentView)
        }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.isOpaque = !glassEnabled
        window.backgroundColor = glassEnabled ? .clear : fallbackColor
        window.contentView?.wantsLayer = true
        window.contentView?.layer?.backgroundColor =
            (glassEnabled ? NSColor.clear : fallbackColor).cgColor
        // Why not isMovableByWindowBackground に true を入れないか: SwiftUIのホストビュー上の mouseDown が
        // ウィンドウ移動ループへ吸われ、ガラスボタンやタブの click が確立しなくなるため。
        window.isMovableByWindowBackground = false
    }
}

/// ウィンドウ設定の適用にだけ使い、マウスイベントは絶対に受け取らないプローブビュー。
private final class ConfiguratorProbeView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// `.plain` の確実なクリック判定の内側にガラス面を持たせるボタンスタイル。
/// `.buttonStyle(.glass)` と違い、ガラス枠の内側全体が Button のヒット領域になる。
struct LiquidGlassButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .glassEffect(
                .regular.interactive(),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            // カスタムスタイルは無効時の減光が自動で付かないため、押下時と合わせて明示する。
            .opacity(!isEnabled ? 0.45 : (configuration.isPressed ? 0.75 : 1))
    }
}
