import SwiftUI

enum NativeUI {
    static func canvas(_ scheme: ColorScheme) -> Color { Color(.sRGB, white: scheme == .dark ? 0.035 : 0.95, opacity: 1) }
    static func surface(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(.sRGB, white: 0.085, opacity: 1) : .white }
    static var reading: NativePageSurface { NativePageSurface() }
    static let secondary = Color.secondary, accent = Color.accentColor
    static let hairline: CGFloat = 0.5
    enum Radius {
        static let thumbnail: CGFloat = 8, tile: CGFloat = 10, block: CGFloat = 12
        static let panel: CGFloat = 16, card: CGFloat = 18, chrome: CGFloat = 22
    }
    enum Gap {
        static let micro: CGFloat = 2, tight: CGFloat = 4, compact: CGFloat = 6, item: CGFloat = 8
        static let row: CGFloat = 10, group: CGFloat = 12, section: CGFloat = 16
    }
    enum TypeSize {
        static let clock: CGFloat = 10, day: CGFloat = 12, sendIcon: CGFloat = 32
    }
}

/// One neutral palette for routed pages and the canvas below native navigation.
/// Reading cards stay opaque; system bars keep their own material and scroll edges.
struct NativePageSurface: View {
    @Environment(\.colorScheme) private var scheme
    var canvas = false

    var body: some View {
        canvas ? NativeUI.canvas(scheme) : NativeUI.surface(scheme)
    }
}

extension View {
    /// Extend only the canvas, never the scroll content or its keyboard safe area.
    /// A custom View background otherwise ends at the TabView/NavigationStack inset,
    /// exposing a different system canvas beside the floating native tab material.
    func nativePageCanvas() -> some View {
        background {
            NativePageSurface(canvas: true)
                .ignoresSafeArea(.container)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// Keep page content visible behind the navigation island.
    func nativeClearNavigationBar() -> some View {
        #if os(iOS)
        toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}
