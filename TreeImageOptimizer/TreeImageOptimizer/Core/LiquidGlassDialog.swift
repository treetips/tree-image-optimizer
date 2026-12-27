import AppKit
import SwiftUI

private struct GlassDialogInnerCardKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// ガラス製ダイアログの内側かどうか。内側のカードはガラス上のガラスを避けて薄い塗りに切り替える。
    var isGlassDialogContent: Bool {
        get { self[GlassDialogInnerCardKey.self] }
        set { self[GlassDialogInnerCardKey.self] = newValue }
    }
}

/// ガラス枠の内側に置く非ガラスのカード背景の形状。
func glassDialogInnerCardShape() -> RoundedRectangle {
    RoundedRectangle(cornerRadius: 12, style: .continuous)
}

extension View {
    /// ガラス製ダイアログ内のカードを、薄い塗りとヘアライン枠で表現する。
    func glassDialogInnerCard() -> some View {
        background {
            glassDialogInnerCardShape()
                .fill(Color.primary.opacity(0.04))
        }
        .overlay {
            glassDialogInnerCardShape()
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.35), lineWidth: 1)
        }
    }
}

/// macOS 26 未満のガラス下地（behindWindow ブレンドの Material）。
/// Why not .popover 等のマテリアルにしないか: 専用ウィンドウ以外では behindWindow が不透明に戻ることがあるため。
private struct GlassDialogFallbackBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .hudWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct LiquidGlassOverlayCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tintOpacity: Double
    var configuration: LiquidGlassConfiguration?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        // Why not シート用のウィンドウプローブを併用しないか: ウィンドウ内オーバーレイでは
        // メインウィンドウ本体の不透明度・背景層の透明化・非表示化を行うと画面全体の描画が壊れるため。
        return
            content
            .clipShape(shape)
            .background {
                if let configuration {
                    ConfigurableGlassBackground(configuration: configuration, shape: shape)
                } else if #available(macOS 26, *) {
                    // Why not 白や無色のティントにしないか: 明るい背景が透けたときに文字のコントラストが落ちるため。
                    Color.clear.glassEffect(
                        Glass.regular.tint(Color.black.opacity(tintOpacity)),
                        in: shape
                    )
                } else {
                    GlassDialogFallbackBackdrop()
                        .clipShape(shape)
                }
            }
    }
}

extension View {
    /// メインウィンドウ内のオーバーレイカードを Liquid Glass にする外枠。ウィンドウ設定は一切変更しない。
    /// 外周に余白や別枠線を付けず、ダイアログ本体の背景として適用する。
    func liquidGlassOverlayCard(
        cornerRadius: CGFloat = 10,
        tintOpacity: Double = 0.15,
        configuration: LiquidGlassConfiguration? = nil
    ) -> some View {
        modifier(
            LiquidGlassOverlayCardModifier(
                cornerRadius: cornerRadius, tintOpacity: tintOpacity, configuration: configuration))
    }
}
