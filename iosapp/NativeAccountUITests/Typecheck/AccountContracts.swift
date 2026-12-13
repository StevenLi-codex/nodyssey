// Signature-only adapters. This check verifies SwiftUI expressions, NOT iOS/Kotlin linkage.
import SwiftUI
import NodysseyNativeCore
import UIKit

struct NativeDestination { var route: String; var arguments: [String: JSONValue] }
@MainActor final class NativeAppModel: ObservableObject {
    @Published var generation = 0
    @Published var session: JSONValue = .null
    var activeSite: NativeSite? { fatalError() }
    var transport: any NativeTransport { fatalError() }
    var siteOrigin: String? { fatalError() }
    var siteName: String? { fatalError() }
    var isSignedIn: Bool { fatalError() }
    var ownsAuthenticationPresentation: Bool { fatalError() }
    func request(_ operation: String, _ arguments: [String: JSONValue] = [:]) async throws -> JSONValue { fatalError() }
    func open(_ route: String, _ arguments: [String: JSONValue] = [:]) { fatalError() }
    func openLink(_ url: String) { fatalError() }
    func showSignIn() { fatalError() }
    func registerRetainedOwner(_ owner: AnyObject, invalidate: @escaping () -> Void, mutation: ((String) -> Void)? = nil) { fatalError() }
}
@MainActor final class NativeStore: ObservableObject {
    var hasValue: Bool { fatalError("Signature only") }
    @Published var value: JSONValue = .null
    @Published var failure: NativeFailure?
    @Published var isLoading = false
    var isRefreshing: Bool { false }
    func loadIfStale(_ app: NativeAppModel, _ operation: String, _ arguments: [String: JSONValue] = [:], maximumAge: TimeInterval = 60) async { fatalError() }
    func load(_ app: NativeAppModel, _ operation: String, _ arguments: [String: JSONValue] = [:]) async { fatalError() }
    func observe(_ app: NativeAppModel, _ operation: String, _ arguments: [String: JSONValue] = [:]) async { fatalError() }
    func invalidate() { fatalError() }
}
extension JSONValue {
    func nativeString(_ key: String) -> String? { self[key]?.string }
    func nativeInt(_ key: String) -> Int64? { self[key]?.int }
    func nativeBool(_ key: String) -> Bool? { self[key]?.bool }
    func nativeArray(_ key: String) -> [JSONValue] { self[key]?.array ?? [] }
    func nativeEncoded() throws -> Data { try JSONEncoder().encode(self) }
}
struct NativeBusyView: View { var body: some View { EmptyView() } }
struct NativeEmptyView: View { init(_ title: String) {}; var body: some View { EmptyView() } }
struct NativeFailureView: View {
    let failure: NativeFailure
    var retry: (() -> Void)? = nil
    var body: some View { EmptyView() }
}
struct NativeRemoteImage: View { let url: String; var aspectFit = true; var onOpen: (() -> Void)? = nil; var body: some View { EmptyView() } }
struct NativeTurnstile: View {
    var darkTheme = false
    var resetSignal = 0
    let onToken: (String) -> Void
    let onExpired: () -> Void
    let onUnavailable: () -> Void
    var body: some View { EmptyView() }
}
enum NativeBrowserGoal { case login, oneTapLogin, challenge, manage, telegramBind }
struct NativeBrowser: View {
    let url: String
    var title = ""
    var goal: NativeBrowserGoal = .login
    var onFinished: () -> Void = {}
    var body: some View { EmptyView() }
}
extension Image { init(uiImage: UIImage) { self.init(systemName: "photo") } }
enum AccountKeyboardType { case numberPad }
enum AccountAutocapitalization { case never }
extension View {
    func keyboardType(_ type: AccountKeyboardType) -> some View { self }
    func textInputAutocapitalization(_ type: AccountAutocapitalization) -> some View { self }
}
