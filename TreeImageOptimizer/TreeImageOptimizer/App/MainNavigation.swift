import Foundation

/// 最上段タブの選択状態。App層で生成し、RootViewで共用する。
@Observable
@MainActor
final class MainNavigation {
    var selection: MainTab = .convert
}
