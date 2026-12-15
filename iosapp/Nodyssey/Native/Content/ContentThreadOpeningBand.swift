import SwiftUI

/// The opening card owns the only reading surface; spacing separates its sections.
struct ContentThreadOpeningBand: ViewModifier {
    var prominent = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, NativeUI.Gap.group)
            .padding(.top, prominent ? NativeUI.Gap.group : NativeUI.Gap.row)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
