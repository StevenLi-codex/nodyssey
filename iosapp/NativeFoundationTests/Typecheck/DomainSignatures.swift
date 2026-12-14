// Compile-only signatures. Not shipped, not runtime behavior, not iOS linkage proof.
import SwiftUI
#if os(macOS)
// macOS has no tab bar placement. Keep the iOS call site type-checked.
enum NativeTabPlacement { case tabBar }
extension View {
    func toolbar(_ visibility: Visibility, for placement: NativeTabPlacement) -> Never {
        fatalError("signature only")
    }
}
// The UIKit navigation host is compiled in the app target only.
struct NativeOwnedNavigation: View {
    let app: NativeAppModel
    let stack: NativeAppModel.Stack
    let rootID: UUID?
    let path: [NativeDestination]
    let isActive: Bool
    let root: AnyView
    var body: Never { fatalError("signature only") }
}
#endif
@MainActor enum NativeContentScreens { static func make(destination: NativeDestination) -> AnyView? { fatalError("signature only") } }
#if !FOUNDATION_EDITOR_UI_CHECK
@MainActor enum NativeEditorScreens { static func make(destination: NativeDestination) -> AnyView? { fatalError("signature only") } }
#endif
@MainActor enum NativeAccountScreens { static func make(destination: NativeDestination) -> AnyView? { fatalError("signature only") } }
@MainActor enum NativeLibraryScreens { static func make(destination: NativeDestination) -> AnyView? { fatalError("signature only") } }
@MainActor enum NativeSettingsScreens { static func make(destination: NativeDestination) -> AnyView? { fatalError("signature only") } }
@MainActor enum NativeMediaScreens { static func make(destination: NativeDestination) -> AnyView? { fatalError("signature only") } }
struct NativeExternalBrowser: View {
    let url: URL
    var body: some View { EmptyView() }
}
