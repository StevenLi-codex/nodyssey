import SwiftUI
import NodysseyNativeCore

@MainActor
enum NativeAccountScreens {
    static func make(destination: NativeDestination) -> AnyView? {
        switch destination.route {
        case "Profile": return AnyView(AccountProfileScreen())
        case "SignIn": return AnyView(AccountSignInScreen())
        case "AccountSettings": return AnyView(AccountSettingsScreen())
        case "AccountProfileFields": return AnyView(AccountProfileFieldsScreen())
        case "AccountSecurity": return AnyView(AccountSecurityScreen())
        case "AccountContact": return AnyView(AccountContactScreen())
        case "AccountBlockList": return AnyView(AccountBlockScreen(titles: destination.arguments["titles"]?.bool == true))
        case "AccountPreferences": return AnyView(AccountPreferencesScreen())
        case "UserSpace":
            guard let uid = destination.arguments["uid"]?.int, uid > 0 else { return AnyView(AccountInvalidRoute()) }
            return AnyView(AccountSpaceScreen(uid: uid, requestedCollections: destination.arguments["openCollections"]?.bool == true))
        case "Follow": return AnyView(AccountFollowScreen(followers: destination.arguments["showFollowers"]?.bool == true))
        case "MyTopics": return AnyView(AccountOwnPostsScreen(comments: false))
        case "MyComments": return AnyView(AccountOwnPostsScreen(comments: true))
        default: return nil
        }
    }
}

struct AccountInvalidRoute: View {
    var body: some View { NativeFailureView(failure: NativeFailure(code: "INVALID_ARGUMENT", message: "")) }
}

@MainActor
extension AccountAction {
    func perform(_ app: NativeAppModel, operation: String, arguments: [String: JSONValue],
                 read: @escaping () async throws -> Void, received: @escaping (JSONValue) -> Void = { _ in }) {
        perform(operation: operation, arguments: arguments, request: { try await app.request($0, $1) },
                currentGeneration: { app.generation }, read: read, received: received)
    }
}

struct AccountActionStatus: View {
    @ObservedObject var action: AccountAction
    var body: some View {
        if action.state.phase == .writing || action.state.phase == .reading || action.isRefreshing { ProgressView() }
        if action.state.phase == .verified { Text("account_action_saved").foregroundStyle(.secondary) }
        if action.state.phase == .savedNeedsRefresh { Text("native.account.saved_refresh", tableName: "Account") }
        if action.state.phase == .uncertain { Text("native.account.uncertain", tableName: "Account") }
        if action.state.phase == .reconciled { Text("native.account.reconciled", tableName: "Account") }
        if action.state.phase == .rejected { Text("native.account.correct_input", tableName: "Account") }
        if let failure = action.failure { NativeFailureView(failure: failure) }
        // Recovery is read-only and must not depend on generic error retry policy.
        if action.canRefresh {
            Button { action.refreshOnly() } label: { Text("native.account.reconcile", tableName: "Account") }
                .accessibilityIdentifier("native.account.reconcile")
        }
    }
}

struct AccountRequireSignIn: View {
    @EnvironmentObject private var app: NativeAppModel
    var body: some View {
        Text("profile_signed_out_body")
        Button { app.showSignIn() } label: {
            Text("action_sign_in").frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
        }.nativePrimaryAction()
    }
}

struct AccountProfileHeader: View {
    @Environment(\.locale) private var locale
    let profile: JSONValue
    var showBalances = true
    var body: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.row) {
            HStack(alignment: .center, spacing: NativeUI.Gap.group) {
                ZStack {
                    Circle().fill(.secondary.opacity(0.10))
                    if let url = profile.nativeString("avatarUrl"), !url.isEmpty { NativeRemoteImage(url: url) }
                    else { Image(systemName: "person.fill").foregroundStyle(.secondary) }
                }.frame(width: 48, height: 48).clipShape(Circle()).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
                    Text(profile.nativeString("name") ?? "").font(.title3.weight(.semibold)).foregroundStyle(.primary)
                    if let uid = profile.nativeInt("uid") {
                        Text("UID \(String(uid))").font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    if let rank = profile.nativeInt("rank") {
                        HStack(spacing: NativeUI.Gap.tight) { Text("profile_level"); Text(String(rank)) }
                            .font(.caption.weight(.medium)).foregroundStyle(.tint)
                    }
                }
                Spacer(minLength: 0)
            }
            if let bio = profile.nativeString("bio"), !bio.isEmpty {
                Text(bio).font(.subheadline).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }
            if let raw = profile.nativeString("createdAt"), let date = AccountProfileDate.formatted(raw, locale: locale) {
                Text(String(format: String(localized: "native.account.joined", table: "Account"), locale: locale, date))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if showBalances && (profile.nativeInt("chickenCount") != nil || profile.nativeInt("starCount") != nil) {
                HStack(spacing: NativeUI.Gap.stat) {
                    if let count = profile.nativeInt("chickenCount") { AccountProfileStat(title: "profile_chicken", value: count) }
                    if let count = profile.nativeInt("starCount") { AccountProfileStat(title: "profile_stars", value: count) }
                }
            }
        }.padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AccountProfileStat: View {
    let title: LocalizedStringKey
    let value: Int64
    var body: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
            Text(String(value)).font(.headline).monospacedDigit().foregroundStyle(.primary)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }.accessibilityElement(children: .combine)
    }
}

struct AccountProfileStatus: View {
    @ObservedObject var profile: AccountSelfProfileState
    var body: some View {
        if profile.isLoading && profile.value == .null { ProgressView("loading_indicator_label") }
        if let failure = profile.failure { NativeFailureView(failure: failure) }
        if profile.failure != nil || (profile.value == .null && !profile.isLoading) {
            Text("native.account.profile_unavailable", tableName: "Account")
            Button { Task { await profile.refresh() } } label: { Text("native.account.reconcile", tableName: "Account") }
        }
    }
}

struct AccountProfileScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var profile = AccountSelfProfileState()
    @State private var refreshSucceeded = false
    var body: some View {
        // Own the card gaps on iOS 16 too; grouped List inserts platform section
        // margins and listSectionSpacing is only available starting with iOS 17.
        ScrollView {
            VStack(alignment: .leading, spacing: NativeUI.Gap.group) {
                if app.isSignedIn {
                    VStack(alignment: .leading, spacing: NativeUI.Gap.group) {
                        if let uid = profile.value.nativeInt("uid") {
                            Button { app.open("UserSpace", ["uid": .integer(uid), "isSelf": .bool(true)]) } label: {
                                HStack {
                                    AccountProfileIdentity(profile: profile.value)
                                    if profile.isLoading { ProgressView().controlSize(.small).accessibilityLabel(Text("loading_indicator_label")) }
                                    else { Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary) }
                                }
                            }.buttonStyle(.plain).accessibilityHint(Text("profile_space"))
                        } else if profile.value != .null {
                            AccountProfileIdentity(profile: profile.value)
                        }
                        AccountProfileStatus(profile: profile)
                        AccountProfileBalances(profile: profile.value)
                    }.modifier(AccountProfileGroupRow())
                    AccountProfileAttendance().modifier(AccountProfileGroupRow())
                    AccountProfileDirectory(entries: [
                        .init("profile_tile_topics", "text.bubble", "MyTopics"),
                        .init("profile_tile_comments", "bubble.left.and.bubble.right", "MyComments"),
                        .init("profile_tile_collections", "bookmark", "Bookmarks"),
                        .init("profile_tile_history", "clock", "ReadHistory"),
                        .init("profile_tile_following", "person.badge.plus", "Follow", ["showFollowers": .bool(false)]),
                        .init("profile_tile_followers", "person.2", "Follow", ["showFollowers": .bool(true)])
                    ]).modifier(AccountProfileGroupRow())
                    AccountProfileDirectory(entries: [
                        .init("profile_tile_award", "book", "Award"),
                        .init("profile_tile_lucky", "dice", "Lucky"),
                        .init("profile_tile_ruling", "checkmark.shield", "Ruling"),
                    ] + webEntries + [
                        .init("profile_tile_block", "hand.raised", "AccountBlockList", ["titles": .bool(false)]),
                        .init("profile_tile_invite", "ticket", "Invite"),
                        .init("profile_tile_about_community", "info.circle", "AboutCommunity")
                    ]).modifier(AccountProfileGroupRow())
                    AccountProfileDirectory(entries: [
                        .init("profile_tile_account", "person.crop.circle", "AccountSettings"),
                        .init("profile_tile_notifications", "bell", "NotificationSettings"),
                        .init("profile_tile_theme", "paintpalette", "ThemeSettings"),
                        .init("profile_tile_about", "info.circle", "AboutApp")
                    ]).modifier(AccountProfileGroupRow())
                } else {
                    AccountProfileWelcome().modifier(AccountProfileGroupRow())
                    VStack(alignment: .leading, spacing: NativeUI.Gap.item) {
                        AccountProfileBenefit(symbol: "square.and.pencil", title: "profile_guest_benefit_post", subtitle: "profile_guest_benefit_post_hint")
                        AccountProfileBenefit(symbol: "envelope", title: "profile_guest_benefit_messages", subtitle: "profile_guest_benefit_messages_hint")
                        AccountProfileBenefit(symbol: "calendar", title: "profile_guest_benefit_attendance", subtitle: "profile_guest_benefit_attendance_hint")
                    }.modifier(AccountProfileGroupRow())
                    VStack(spacing: NativeUI.Gap.item) {
                        Button { app.showSignIn() } label: {
                            Text("action_sign_in").frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                        }.nativePrimaryAction()
                            .accessibilityIdentifier("native.profile.signin")
                        Text("profile_sign_in_hint").font(.caption).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity).padding(.vertical, 8)
                        .modifier(AccountProfileGroupRow())
                }
                if !app.isSignedIn { VStack(alignment: .leading, spacing: NativeUI.Gap.item) {
                    Text("profile_guest_section").font(.caption).foregroundStyle(.secondary)
                    AccountProfileDirectory(entries: [
                        .init("profile_tile_award", "book", "Award"),
                        .init("profile_tile_ruling", "checkmark.shield", "Ruling"),
                        .init("profile_tile_lucky", "dice", "Lucky")
                    ] + Array(webEntries.prefix(1)) + [
                        .init("profile_tools", "wrench.and.screwdriver", "CommunityTools")
                    ])
                }.modifier(AccountProfileGroupRow()) }
            }
            .padding(.horizontal, NativeUI.Gap.section).padding(.vertical, NativeUI.Gap.group)
        }
        .nativePageCanvas()
        .navigationTitle("")
        .nativeClearNavigationBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { app.open("Settings") } label: { Label("settings_title", systemImage: "gearshape") }
                    .accessibilityIdentifier("native.profile.settings")
            }
        }
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: app.generation) {
            app.registerRetainedOwner(profile, invalidate: { [weak profile] in profile?.invalidate() },
                                      mutation: { [weak profile] in profile?.markStale(after: $0) })
            if app.isSignedIn { await profile.run(using: app.transport, currentGeneration: { app.generation }) }
            else { profile.invalidate() }
        }
        .nativeRefreshable(generation: app.generation, failure: { profile.failure != nil }, completion: { refreshSucceeded }) {
            refreshSucceeded = false
            refreshSucceeded = await profile.refresh()
        }
    }
    private var webEntries: [AccountProfileDirectory.Entry] {
        guard let origin = app.siteOrigin else { return [] }
        return [
            .init("profile_tile_providers", "building.2", "Web", ["url": .string(origin + "/providers"), "goal": .string("EXTERNAL"), "title": .string(String(localized: "profile_tile_providers"))]),
            .init("profile_tile_friends", "link", "Web", ["url": .string(origin + "/friends"), "goal": .string("EXTERNAL"), "title": .string(String(localized: "profile_tile_friends"))])
        ]
    }
}

struct AccountSettingsScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var profile = NativeStore()
    @StateObject private var action = AccountAction()
    @State private var signOut = false
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if app.isSignedIn {
                    NativeCard(spacing: NativeUI.Gap.item) {
                        AccountProfileHeader(profile: profile.value)
                        NativeStoreStatus(style: .plain, store: profile) { reload() }
                    }
                    NativeCard(verticalPadding: NativeUI.Gap.tight) {
                        VStack(spacing: 0) {
                            settingsRow("account_profile_title", "AccountProfileFields")
                            Divider().opacity(0.45)
                            settingsRow("account_security_title", "AccountSecurity")
                            Divider().opacity(0.45)
                            settingsRow("account_contact_title", "AccountContact")
                            Divider().opacity(0.45)
                            settingsRow("account_block_title", "AccountBlockList")
                            Divider().opacity(0.45)
                            settingsRow("account_preferences_title", "AccountPreferences")
                        }
                    }
                    NativeCard {
                        Button("action_sign_out", role: .destructive) { signOut = true }.disabled(action.blocked)
                    }
                    NativeCard { AccountActionStatus(action: action) }
                } else {
                    NativeCard { AccountRequireSignIn() }
                }
            }
            .padding(.vertical, NativeUI.Gap.item)
        }
        .background(NativePageSurface(canvas: true))
        .nativePageCanvas()
        .disabled(action.state.phase == .writing || action.state.phase == .reading)
        .navigationTitle("account_title")
        .nativeHomeChrome()
        .task(id: app.generation) { action.cancel(); await profile.load(app, "profile.self", ["refresh": .bool(true)]) }
        .nativeRefreshable(generation: app.generation, failure: { profile.failure != nil }) { await profile.load(app, "profile.self", ["refresh": .bool(true)]) }
        .confirmationDialog("action_sign_out", isPresented: $signOut, titleVisibility: .visible) {
            Button("action_sign_out", role: .destructive) {
                action.perform(app, operation: "session.signOut", arguments: ["confirmed": .bool(true)], read: {
                    _ = try await app.request("session.snapshot")
                })
            }
        }
        .onDisappear { action.cancel() }
    }
    private func reload() { Task { await profile.load(app, "profile.self", ["refresh": .bool(true)]) } }
    private func settingsRow(_ title: String, _ route: String) -> some View {
        Button { app.open(route) } label: {
            nativeRowLabel(Text(LocalizedStringKey(title))).font(.subheadline.weight(.medium))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
