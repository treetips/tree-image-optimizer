import SwiftUI

/// 流光デザインの背景。虹色の光が縁を巡り、外側へ柔らかく滲む。
/// 背景として重ねるだけなので、対象要素のレイアウトは一切変えない。
/// 詳細な仕様はグローバルスキル flowing-light-design を参照。
struct FlowingLightBackground<S: InsettableShape>: View {
    var shape: S
    /// 黒地を描かず、滲みと縁の光だけを描く。既存の地へ縁だけ重ねたい場合に使う。
    var borderOnly: Bool = false
    @State private var rotating = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Google / Gemini 風のスペクトラム。端と端を青で揃え、回転しても継ぎ目が目立たないようにする。
    private var spectrum: [Color] {
        [
            Color(red: 0.26, green: 0.52, blue: 0.96),
            Color(red: 0.20, green: 0.80, blue: 0.85),
            Color(red: 0.35, green: 0.85, blue: 0.45),
            Color(red: 0.98, green: 0.85, blue: 0.35),
            Color(red: 0.98, green: 0.60, blue: 0.35),
            Color(red: 0.95, green: 0.45, blue: 0.60),
            Color(red: 0.65, green: 0.45, blue: 0.95),
            Color(red: 0.26, green: 0.52, blue: 0.96)
        ]
    }

    private var startAngle: Angle {
        .degrees(rotating || reduceMotion ? 360 : 0)
    }

    var body: some View {
        ZStack {
            // 外側の滲み。縁の光をぼかして周囲へ広げる。
            shape.strokeBorder(gradient, lineWidth: 3)
                .blur(radius: 6)
                .opacity(0.85)
            if !borderOnly {
                // 黒い地。文字とアイコンは白で置く前提。
                shape.fill(Color.black.opacity(0.88))
                shape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.14), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            // 縁の光。角度グラデーションを回転させ、虹色が縁を巡る。
            shape.strokeBorder(gradient, lineWidth: 2)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 7).repeatForever(autoreverses: false)) {
                rotating = true
            }
        }
    }

    private var gradient: AngularGradient {
        AngularGradient(
            gradient: Gradient(colors: spectrum),
            center: .center,
            startAngle: startAngle,
            endAngle: startAngle + .degrees(360)
        )
    }
}
