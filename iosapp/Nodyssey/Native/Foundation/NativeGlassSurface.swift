import SwiftUI

/// Feed cards and chrome share an edge without changing the controls' layout.
enum NativeFeedLayout {
    static let horizontalInset = NativeUI.Gap.section

    // Use the platform's adaptive label color, not hierarchical/vibrant text
    // or the user's accent, for actionable text over the glass background.
    static var controlForeground: Color {
        #if os(iOS) && canImport(UIKit)
        Color(uiColor: .label)
        #elseif canImport(AppKit)
        Color(nsColor: .labelColor)
        #else
        Color.primary
        #endif
    }
}

/// Decorative chrome only: keep controls and their state outside this view.
struct NativeGlassSurface: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    enum Role { case profile, homeSearch, overlay, reply }

    var opaque = false
    let role: Role

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    private var cornerRadius: CGFloat {
        switch role {
        case .profile: return NativeUI.Radius.card
        case .overlay: return NativeUI.Radius.panel
        case .homeSearch, .reply: return NativeUI.Radius.chrome
        }
    }

    var body: some View {
        surface.allowsHitTesting(false).accessibilityHidden(true)
    }

    @ViewBuilder private var surface: some View {
        if opaque || reduceTransparency || contrast == .increased {
            if role == .profile {
                NativeUI.reading.overlay { shape.fill(.tint).opacity(0.04) }.clipShape(shape)
                    .overlay { shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.25 : 0.08), lineWidth: NativeUI.hairline) }
            } else {
                shape.fill(NativeUI.surface(scheme))
                    .overlay { shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.3 : 0.12), lineWidth: NativeUI.hairline) }
            }
        } else {
            #if os(iOS) && compiler(>=6.2)
            if role == .homeSearch {
                // Clear glass has no public blur/brightness tuning. This role
                // stays over the opaque neutral feed canvas (never moving rows),
                // with adaptive label foregrounds and no added tint or rim.
                Color.clear.glassEffect(.clear, in: shape)
            } else {
                Color.clear
                    .overlay { shape.fill(.tint).opacity(0.035) }
                    .glassEffect(.regular, in: shape)
            }
            #else
            if role == .homeSearch {
                shape.fill(.ultraThinMaterial)
            } else {
                shape.fill(.regularMaterial)
                    .overlay { shape.fill(.tint).opacity(0.035) }
                    .overlay { shape.strokeBorder(.primary.opacity(0.08), lineWidth: NativeUI.hairline) }
            }
            #endif
        }
    }
}
