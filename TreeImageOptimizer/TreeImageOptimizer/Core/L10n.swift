import Foundation

/// 明示的な言語指定で文字列を解決する。
/// SwiftUIの `.environment(\.locale)` が届かない箇所（メニュー・通知・
/// ダイアログ文言・モデル表示）でも設定言語に従わせるために使う。
/// 文言はString Catalogの生成シンボルで受け取り、BCP 47（"ja-JP"/"en-US"/""）と
/// 言語コード（"ja"/"en"）の両方を受け付ける。
nonisolated enum L10n {
    static func string(_ resource: LocalizedStringResource, language: String) -> String {
        var resource = resource
        let lower = language.lowercased()
        if lower.hasPrefix("ja") {
            resource.locale = Locale(identifier: "ja")
        } else if lower.hasPrefix("en") {
            resource.locale = Locale(identifier: "en")
        } else if let preferred = Bundle.main.preferredLocalizations.first {
            // Why not 未対応言語を開発言語へ任せるか: 空（自動）や未対応言語では、
            // OSの優先言語に合うバンドルの対応ロケールへ解決する。
            resource.locale = Locale(identifier: preferred)
        }
        return String(localized: resource)
    }
}
