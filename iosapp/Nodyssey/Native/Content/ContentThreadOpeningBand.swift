import SwiftUI

/// Theme tint is composited over an opaque surface, never applied to body text.
/// Hairlines keep the hierarchy legible when transparency or contrast is restricted.
struct ContentThreadOpeningBand: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var prominent = false

    private var tintOpacity: Double {
        if reduceTransparency || contrast == .increased { return prominent ? 0.10 : 0.04 }
        return prominent ? (scheme == .dark ? 0.14 : 0.085) : (scheme == .dark ? 0.07 : 0.035)
    }

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, NativeUI.Gap.group).padding(.vertical, prominent ? NativeUI.Gap.group : NativeUI.Gap.row)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                NativeUI.reading.overlay { Rectangle().fill(.tint).opacity(tintOpacity) }
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(.primary.opacity(contrast == .increased ? 0.25 : 0.07)).frame(height: NativeUI.hairline)
                    .allowsHitTesting(false)
            }
    }
}
