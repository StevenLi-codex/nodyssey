import SwiftUI
import NodysseyNativeCore
import NodysseyShell

struct AccountSignInScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var auth = AccountAuthSubmission()
    @State private var task: Task<Void, Never>?
    @State private var oneTapAvailable = false
    @State private var platformRequest: NativeRequest?

    // Section order inspired by iNod SignInView (MIT, © 2026 chentyke).
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NativeUI.Gap.section) {
                if auth.form.challenge == nil {
                    Text("sign_in_subtitle").font(.subheadline).foregroundStyle(NativeUI.secondary)
                    panel {
                        HStack(spacing: NativeUI.Gap.group) {
                            Image(systemName: "person").foregroundStyle(.secondary).accessibilityHidden(true)
                            TextField("sign_in_account", text: $auth.form.account)
                                .textContentType(.username).textInputAutocapitalization(.never).autocorrectionDisabled()
                                .accessibilityIdentifier("native.signin.account").disabled(auth.form.busy)
                        }.frame(minHeight: 44)
                        Divider()
                        HStack(spacing: NativeUI.Gap.group) {
                            Image(systemName: "lock").foregroundStyle(.secondary).accessibilityHidden(true)
                            SecureField("sign_in_password", text: $auth.form.password).textContentType(.password)
                                .accessibilityIdentifier("native.signin.password").disabled(auth.form.busy)
                        }.frame(minHeight: 44)
                    }
                    VStack(alignment: .leading, spacing: NativeUI.Gap.compact) {
                        Label("sign_in_verify_brand", systemImage: "checkmark.shield")
                            .font(.footnote).foregroundStyle(.secondary)
                        NativeTurnstile(darkTheme: colorScheme == .dark, resetSignal: auth.resetSignal,
                            onToken: { auth.form.token = $0 }, onExpired: { auth.form.token = "" },
                            onUnavailable: { auth.form.token = ""; auth.failure = NativeFailure(code: "CHALLENGE", message: "") })
                            .frame(minHeight: 85)
                            .background(NativeUI.surface(colorScheme), in: RoundedRectangle(cornerRadius: NativeUI.Radius.panel))
                    }
                } else {
                    panel {
                        Text("sign_in_2fa_title").font(.headline)
                        Text(auth.form.account).foregroundStyle(.secondary)
                        Divider()
                        TextField("account_two_factor_totp", text: $auth.form.code)
                            .textContentType(.oneTimeCode).keyboardType(.numberPad).disabled(auth.form.busy)
                            .frame(minHeight: 44)
                    }
                }
                if let failure = auth.failure { NativeFailureView(failure: failure) }
                Button(action: submit) {
                    HStack(spacing: NativeUI.Gap.item) {
                        if auth.form.busy { ProgressView() }
                        if auth.form.challenge == nil { Text("sign_in_submit") }
                        else { Text("sign_in_2fa_submit") }
                    }.frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                }
                .nativePrimaryAction()
                .accessibilityIdentifier("native.signin.submit").disabled(!auth.form.canSubmit)
                if auth.form.challenge != nil {
                    Button { cancelAuth() } label: {
                        Text("action_cancel").frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                }
                panel {
                    Button { openBrowser(.login) } label: {
                        Label("sign_in_use_web", systemImage: "safari")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    if oneTapAvailable {
                        Divider()
                        Button { openBrowser(.oneTapLogin) } label: {
                            Text("native.account.one_tap", tableName: "Account")
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                    }
                }.disabled(auth.form.busy)
                Button { app.open("Privacy") } label: {
                    Text("sign_in_terms").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }.disabled(auth.form.busy)
            }.padding(NativeUI.Gap.section)
        }
        .scrollDismissesKeyboard(.interactively)
        .nativePageCanvas()
        .navigationTitle("action_sign_in")
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action_cancel") { cancelAuth(); dismiss() }.accessibilityIdentifier("native.signin.cancel") } }
        .onAppear {
            platformRequest = NativePlatform.shared.ready { context, _ in oneTapAvailable = context?.oneTapSignInPath != nil }
        }
        .onChange(of: app.generation) { _, _ in
            // Native submit and browser startup rotate the private epoch before
            // completion. Their public lease owns cancellation/drain across it.
            guard !app.ownsAuthenticationPresentation else { return }
            cancelAuth(); if app.isSignedIn { dismiss() }
        }
        .onDisappear { platformRequest?.cancel(); cancelAuth() }
    }
    private func panel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.tight, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, NativeUI.Gap.section)
            .padding(.vertical, NativeUI.Gap.item)
            .background { NativeGlassSurface(role: .profile) }
    }

    private func submit() {
        auth.submit(app: app, onSigned: { dismiss() })
    }
    private func cancelAuth() {
        task?.cancel(); task = nil
        auth.cancel(app: app)
    }
    private func openBrowser(_ goal: NativeBrowserGoal) {
        task?.cancel()
        let cleanup = auth.cancel(app: app)
        let routeGoal: String
        switch goal {
        case .login: routeGoal = "SIGN_IN"
        case .oneTapLogin: routeGoal = "ONE_TAP_SIGN_IN"
        case .challenge: routeGoal = "CHALLENGE"
        case .manage: routeGoal = "MANAGE"
        case .telegramBind: routeGoal = "TELEGRAM_BIND"
        }
        let title = String(localized: "action_sign_in")
        task = Task {
            await cleanup?.value
            guard !Task.isCancelled else { return }
            // Push the browser onto the sign-in sheet's existing navigation stack.
            // The form remains mounted underneath, and only one browser session can run.
            app.open("Web", ["url": .string(""), "goal": .string(routeGoal), "title": .string(title)])
        }
    }
}

struct AccountBrowserChoice: Identifiable {
    let id = UUID()
    var url = ""
    let goal: NativeBrowserGoal
}
