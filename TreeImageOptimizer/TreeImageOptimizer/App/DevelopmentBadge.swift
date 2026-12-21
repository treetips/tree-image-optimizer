import SwiftUI

/// 開発ビルドと配布版を見分けられるように、デバッグビルドではツールバー中央に表示するバッジ。
/// ツールバーには言語環境が届かないため、表示言語を渡して明示的に解決する。
struct DevelopmentBadge: View {
    let language: String
    @ViewBuilder
    var body: some View {
        #if DEBUG
            Text(L10n.string(.開発モード, language: language))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, 14)
                .padding(.vertical, 3)
                .background(Color.orange)
                .clipShape(Capsule())
        #endif
    }
}
