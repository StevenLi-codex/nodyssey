import SwiftUI
import NodysseyNativeCore

struct NativeRootView: View {
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var restart = 0
    @State private var homeTabInteraction = NativeHomeTabInteraction()

    var body: some View {
        VStack(spacing: 0) {
            // site.get precedes settings.observe. Don't mount retained pages
            // with the fallback palette while the first settings read is pending.
            if app.isReady || (app.activeSite != nil && app.settings.object != nil) {
                if let failure = app.lifecycleFailure {
                    NativeFailureView(failure: failure, retry: { restart += 1 })
                }
                if let failure = app.linkFailure {
                    NativeFailureView(failure: failure)
                    Button("action_close") { app.linkFailure = nil }
                }
                if app.settings.nativeBool("onboardingSeen") == false {
                    stack(.home) { NativeWelcomeView() }.id(app.generation)
                } else {
                    tabs.id(app.generation)
                }
            } else if let failure = app.lifecycleFailure {
                NativeFailureView(failure: failure, retry: { restart += 1 })
            } else {
                NativeBusyView()
            }
        }
        .nativePageCanvas()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("native.root")
        .modifier(NativeSettingsAppearance(settings: app.settings))
        .environment(\.nativeCardMotionDisabled, app.settings.nativeBool("einkMode") == true)
        .sheet(item: Binding(get: { app.sheet }, set: { value in
            if value == nil { Task { await app.dismissSheet() } }
        })) { destination in
            stack(.sheet, rootID: destination.id) { NativeScreen(destination: destination) }
            .nativePageCanvas()
            .environmentObject(app)
            .interactiveDismissDisabled(app.sheetRequiresDeparture || app.departureRunning)
            .modifier(NativeSettingsAppearance(settings: app.settings))
            .environment(\.nativeCardMotionDisabled, app.settings.nativeBool("einkMode") == true)
        }
        .task(id: restart) { await app.start() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await app.foreground() } }
        }
        .onOpenURL { app.openLink($0.absoluteString) }
    }

    @ViewBuilder private func stack<Root: View>(_ stack: NativeAppModel.Stack, rootID: UUID? = nil,
                                               @ViewBuilder root: () -> Root) -> some View {
        let active: Bool = switch stack {
        case .home: app.selectedTab == .home && app.sheet == nil
        case .notifications: app.selectedTab == .notifications && app.sheet == nil
        case .profile: app.selectedTab == .profile && app.sheet == nil
        case .sheet: app.sheet?.id == rootID
        }
        // Let the mounted page consume the bottom container safe area once.
        // A clipped outer host plus a child hosting controller can reserve it twice.
        let scrollEdges: Edge.Set = if stack == .home, app.homePath.isEmpty, app.sheet == nil {
            [.top, .bottom]
        } else if stack != .sheet, app.path(for: stack).last?.hidesTabBar == true {
            [.bottom]
        } else { [] }
        NativeOwnedNavigation(app: app, stack: stack, rootID: rootID, path: app.path(for: stack),
                              isActive: active, root: AnyView(root()))
            .ignoresSafeArea(.container, edges: scrollEdges)
            .nativePageCanvas()
            // Toolbar preferences stop at a hosting boundary. Keep TabView's
            // own bar and project the existing detail hide/show rule onto it.
            .toolbar(stack != .sheet && app.path(for: stack).last?.hidesTabBar == true ? .hidden : .visible, for: .tabBar)
    }

    private var tabs: some View {
        TabView(selection: $app.selectedTab) {
            stack(.home) {
                NativeScreen(destination: NativeDestination("PostList"))
                    #if os(iOS)
                    .background {
                        NativeTabTapObserver(isHomeRoot: { app.homePath.isEmpty && app.sheet == nil }, selected: { wasHome, isHome, wasRoot in
                            if homeTabInteraction.tap(at: ProcessInfo.processInfo.systemUptime, wasHome: wasHome, isHome: isHome,
                                                      isRoot: wasRoot && app.homePath.isEmpty && app.sheet == nil, atTop: false) {
                                app.homeScrollToTop.send()
                            }
                        }).allowsHitTesting(false)
                    }
                    #endif
            }
            .tabItem { Label("tab_home", systemImage: "house").accessibilityIdentifier("native.tab.home") }
            .tag(NativeTab.home)
            stack(.notifications) {
                NativeScreen(destination: NativeDestination("Notifications"))
            }
            .tabItem { Label("tab_notifications", systemImage: "bell").accessibilityIdentifier("native.tab.notifications") }
            .tag(NativeTab.notifications)
            stack(.profile) {
                NativeScreen(destination: NativeDestination("Profile"))
            }
            .tabItem { Label("tab_profile", systemImage: "person.crop.circle").accessibilityIdentifier("native.tab.profile") }
            .tag(NativeTab.profile)
        }
        .nativePageCanvas()
        .onChange(of: app.selectedTab) { _ in homeTabInteraction.reset() }
        .onChange(of: app.homePath) { _ in homeTabInteraction.reset() }
        .onChange(of: app.sheet) { _ in homeTabInteraction.reset() }
        .onChange(of: app.generation) { _ in homeTabInteraction.reset() }
        // System TabView and each page's root chrome still own their bars.
    }
}

#if os(iOS)
import UIKit

/// SwiftUI's selection binding is not a repeated-tap API. Apple's public
/// didSelect callback is (including reselecting the same controller). Observe
/// it without replacing the system TabView, touching bar views or vetoing taps.
private struct NativeTabTapObserver: UIViewControllerRepresentable {
    let isHomeRoot: () -> Bool
    let selected: (Bool, Bool, Bool) -> Void

    func makeUIViewController(context: Context) -> Observer {
        let observer = Observer()
        observer.isHomeRoot = isHomeRoot
        observer.selected = selected
        return observer
    }
    func updateUIViewController(_ observer: Observer, context: Context) {
        observer.isHomeRoot = isHomeRoot
        observer.selected = selected
        observer.install()
    }
    static func dismantleUIViewController(_ observer: Observer, coordinator: ()) { observer.detach() }

    final class Observer: UIViewController {
        var isHomeRoot: () -> Bool = { false }
        var selected: (Bool, Bool, Bool) -> Void = { _, _, _ in }
        private let proxy = DelegateProxy()
        override func loadView() { view = UIView(); view.isUserInteractionEnabled = false }
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            // The containing hosting controller may acquire its parent later in
            // this same mount. No polling and no screen-coordinate hit testing.
            DispatchQueue.main.async { [weak self] in self?.install() }
        }
        override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); install() }
        override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); install() }
        func install() {
            var child: UIViewController = self
            while let parent = child.parent {
                if let tabs = parent as? UITabBarController {
                    if proxy.tabs !== tabs { detach() }
                    proxy.tabs = tabs
                    proxy.home = child
                    if tabs.selectedViewController === child {
                        proxy.homeTab = tabs.selectedTab
                    }
                    proxy.isHomeRoot = { [weak self] in self?.isHomeRoot() ?? false }
                    proxy.selected = { [weak self] in self?.selected($0, $1, $2) }
                    if tabs.delegate !== proxy {
                        proxy.original = tabs.delegate
                        tabs.delegate = proxy
                    }
                    return
                }
                child = parent
            }
        }
        func detach() {
            if let tabs = proxy.tabs, tabs.delegate === proxy { tabs.delegate = proxy.original }
            proxy.tabs = nil; proxy.home = nil; proxy.original = nil
            proxy.homeTab = nil
        }
    }

    final class DelegateProxy: NSObject, UITabBarControllerDelegate {
        weak var tabs: UITabBarController?
        weak var home: UIViewController?
        weak var homeTab: UITab?
        // NSObject forwarding is nonisolated; UIKit owns all delegate access on
        // the main thread. Store the weak reference without crossing Any through
        // assumeIsolated's Sendable return requirement.
        nonisolated(unsafe) weak var original: (any UITabBarControllerDelegate)?
        var isHomeRoot: () -> Bool = { false }
        var selected: (Bool, Bool, Bool) -> Void = { _, _, _ in }
        private var before: (wasHome: Bool, wasRoot: Bool)?

        // SwiftUI uses UITab on iOS 18+: forwarding these selectors directly to
        // SwiftUI bypassed our legacy UIViewController callbacks entirely.
        func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
            before = (homeTab != nil && tabBarController.selectedTab === homeTab, isHomeRoot())
            let allowed = original?.tabBarController?(tabBarController, shouldSelectTab: tab) ?? true
            if !allowed { before = nil }
            return allowed
        }
        func tabBarController(_ tabBarController: UITabBarController, didSelectTab tab: UITab, previousTab: UITab?) {
            // previousTab is authoritative even when shouldSelect is omitted for
            // reselect; capture root before forwarding a possible pop-to-root.
            let captured = before ?? (homeTab != nil && previousTab === homeTab, isHomeRoot())
            before = nil
            original?.tabBarController?(tabBarController, didSelectTab: tab, previousTab: previousTab)
            selected(captured.wasHome, homeTab != nil && tab === homeTab, captured.wasRoot)
        }

        func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
            // Capture before forwarding: SwiftUI's delegate may mutate selection
            // or navigation synchronously. Its admission decision stays intact.
            before = (tabBarController.selectedViewController === home, isHomeRoot())
            let allowed = original?.tabBarController?(tabBarController, shouldSelect: viewController) ?? true
            if !allowed { before = nil }
            return allowed
        }
        func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
            let captured = before
            before = nil
            original?.tabBarController?(tabBarController, didSelect: viewController)
            guard let captured else { return }
            selected(captured.wasHome, viewController === home, captured.wasRoot)
        }
        // Forward every other optional delegate selector (custom transitions,
        // orientation, customization, newer UIKit methods) to the existing owner.
        nonisolated override func responds(to selector: Selector!) -> Bool {
            super.responds(to: selector) || (original?.responds(to: selector) ?? false)
        }
        nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
            if let original, original.responds(to: selector) { return original }
            return super.forwardingTarget(for: selector)
        }
    }
}
#endif

private struct NativeWelcomeView: View {
    @EnvironmentObject private var app: NativeAppModel
    @State private var busy = false
    @State private var failure: NativeFailure?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NativeUI.Gap.section) {
                Spacer(minLength: 48)
                VStack(alignment: .leading, spacing: NativeUI.Gap.item) {
                    Text("onboarding_welcome_title")
                        .font(.title.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                    Text("native_foundation_welcome", tableName: "Foundation")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                NativeCard(spacing: 0) {
                    Button { app.open("Help") } label: {
                        welcomeRow("native_foundation_help", "questionmark.circle")
                    }.buttonStyle(.plain)
                    Divider().opacity(0.45)
                    Button { app.open("Privacy") } label: {
                        welcomeRow("native_foundation_privacy", "hand.raised")
                    }.buttonStyle(.plain)
                }
                if let failure { NativeFailureView(failure: failure) }
                Button {
                    busy = true
                    Task {
                        defer { busy = false }
                        do {
                            let settings = try await app.request("settings.set", ["key": .string("onboardingSeen"), "value": .bool(true)])
                            guard settings.nativeBool("onboardingSeen") == true else {
                                throw NativeFailure(code: "INVALID_DATA", message: "Onboarding was not persisted")
                            }
                            app.settings = settings
                            app.resetNavigation()
                        } catch {
                            guard !Task.isCancelled, !(error is CancellationError) else { return }
                            failure = nativeSafeFailure(error)
                        }
                    }
                } label: {
                    HStack(spacing: NativeUI.Gap.item) {
                        if busy { ProgressView().controlSize(.small) }
                        Text("onboarding_done")
                    }.frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                }
                .nativePrimaryAction()
                .disabled(busy)
                .accessibilityIdentifier("native.onboarding.continue")
            }
            .padding(NativeFeedLayout.horizontalInset)
            .padding(.bottom, NativeUI.Gap.section)
        }
        .background(NativePageSurface(canvas: true))
        .nativePageCanvas()
    }

    private func welcomeRow(_ key: String, _ symbol: String) -> some View {
        HStack(spacing: NativeUI.Gap.item) {
            Image(systemName: symbol).font(.body).foregroundStyle(.tint)
                .frame(width: 24).accessibilityHidden(true)
            Text(LocalizedStringKey(key), tableName: "Foundation").foregroundStyle(.primary)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}