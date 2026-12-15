import SwiftUI
import NodysseyNativeCore

struct AccountPreferencesScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var store = NativeStore()
    @StateObject private var action = AccountAction()
    @State private var pending: AccountPendingWrite?
    var body: some View {
        Form {
            if app.isSignedIn {
                NativeStoreStatus(style: .account, store: store) { reload() }
                if let holiday = store.value.nativeBool("holidayTheme") {
                    Section("account_group_preference") {
                        Toggle("account_holiday_theme", isOn: Binding(get: { holiday }, set: {
                            pending = AccountPendingWrite("account.holidayTheme", ["enabled": .bool($0)])
                        })).disabled(action.blocked)
                        Text("account_holiday_theme_hint").font(.caption)
                    }
                }
                if store.value["hiddenBoards"]?.array != nil {
                    Section("account_group_homepage") {
                        board("trade", "account_board_trade")
                        board("life", "account_board_life")
                        board("photo-share", "account_board_photo")
                        Text("account_home_boards_hint").font(.caption)
                    }
                }
                Text("account_preferences_omitted_note").font(.caption)
                AccountActionStatus(action: action)
            } else { AccountRequireSignIn() }
        }
        .disabled(action.state.phase == .writing || action.state.phase == .reading)
        .navigationTitle("account_preferences_title")
        .task(id: app.generation) { action.cancel(); pending = nil; await store.load(app, "account.preferences") }
        .confirmationDialog("account_action_save", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
            Button("account_action_save") {
                guard let write = pending else { return }; pending = nil
                action.perform(app, operation: write.operation, arguments: write.arguments, read: {
                    store.value = try await app.request("account.preferences")
                })
            }
        }
        .onDisappear { action.cancel() }
    }
    private func board(_ slug: String, _ title: String) -> some View {
        Toggle(LocalizedStringKey(title), isOn: Binding(get: {
            !store.value.nativeArray("hiddenBoards").contains(.string(slug))
        }, set: { pending = AccountPendingWrite("account.homeBoard", ["slug": .string(slug), "hidden": .bool(!$0)]) })).disabled(action.blocked)
    }
    private func reload() { Task { await store.load(app, "account.preferences") } }
}

struct AccountBlockScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var users = NativeStore()
    @StateObject private var keywords = NativeStore()
    @StateObject private var settings = NativeStore()
    @StateObject private var action = AccountAction()
    @State private var titles: Bool
    @StateObject private var draft = AccountKeywordDraft()
    @State private var name = ""
    @State private var query = ""
    @State private var pending: AccountPendingWrite?
    init(titles: Bool) { _titles = State(initialValue: titles) }
    private var kind: String { draft.kind }
    var body: some View {
        VStack(spacing: 0) {
            NativeSearchBar(text: $query, prompt: String(localized: "block_search_hint"))
                .padding(.vertical, NativeUI.Gap.tight)
            blockTabs
            ScrollView {
                VStack(spacing: 0) {
                    if let show = settings.value.nativeBool("showBlockedContent") {
                        NativeCard {
                            Toggle("account_block_show_temporarily", isOn: Binding(get: { show }, set: {
                                pending = AccountPendingWrite("settings.set", ["key": .string("showBlockedContent"), "value": .bool($0)])
                            })).disabled(action.blocked)
                        }
                    }
                    if titles {
                        NativeCard(spacing: NativeUI.Gap.item) {
                            Toggle("keywords_regex_toggle", isOn: $draft.regex)
                            TextField(LocalizedStringKey(draft.regex ? "keywords_regex_placeholder" : "keywords_add_placeholder"), text: $draft.text)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .textFieldStyle(.roundedBorder)
                            Button {
                                pending = draft.add()
                            } label: {
                                Text("keywords_add_action").frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                            }.nativePrimaryAction()
                                .disabled(action.blocked || draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            NativeStoreStatus(style: .plain, store: keywords) { reloadKeywords() }
                            let rules = (keywords.value.array ?? []).compactMap(\.string).filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
                            if rules.isEmpty && !keywords.isLoading && keywords.failure == nil {
                                NativeEmptyView(query.isEmpty ? String(localized: "native.account.empty_rules", table: "Account") : String(localized: "native.account.no_matches", table: "Account"))
                            }
                            ForEach(rules, id: \.self) { rule in
                                Divider().opacity(0.45)
                                HStack {
                                    Text(rule).font(.subheadline).textSelection(.enabled)
                                    Spacer(minLength: 0)
                                    Button("action_delete", role: .destructive) {
                                        pending = AccountPendingWrite("keywords.remove", ["kind": .string(kind), "text": .string(rule)])
                                    }.disabled(action.blocked)
                                }
                            }
                        }
                        NativeCard {
                            Text("block_titles_footer").font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else if app.isSignedIn {
                        NativeCard(spacing: NativeUI.Gap.item) {
                            TextField("account_block_add_placeholder", text: $name)
                                .textInputAutocapitalization(.never)
                                .textFieldStyle(.roundedBorder)
                            Button {
                                pending = AccountPendingWrite("social.block", ["name": .string(name), "confirmed": .bool(true)])
                            } label: {
                                Text("account_block_add_action").frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                            }.nativePrimaryAction()
                                .disabled(action.blocked || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        NativeCard(spacing: NativeUI.Gap.item) {
                            NativeStoreStatus(style: .plain, store: users) { Task { await users.load(app, "account.blockedUsers") } }
                            let rows = AccountUserRow.rows(users.value, query: query)
                            if rows.isEmpty && !users.isLoading && users.failure == nil {
                                NativeEmptyView(query.isEmpty ? String(localized: "native.account.empty_blocked", table: "Account") : String(localized: "native.account.no_matches", table: "Account"))
                            }
                            ForEach(rows) { user in
                                Divider().opacity(0.45)
                                HStack(spacing: NativeUI.Gap.group) {
                                    ZStack {
                                        Circle().fill(.secondary.opacity(0.10))
                                        if let avatar = user.avatar { NativeRemoteImage(url: avatar) }
                                        else { Image(systemName: "person.fill").foregroundStyle(.secondary) }
                                    }.frame(width: 36, height: 36).clipShape(Circle()).accessibilityHidden(true)
                                    Button(user.name) { app.open("UserSpace", ["uid": .integer(user.id)]) }
                                        .font(.body.weight(.semibold))
                                    Spacer(minLength: 0)
                                    Button("account_block_unblock", role: .destructive) {
                                        pending = AccountPendingWrite("social.unblock", ["uid": .integer(user.id), "confirmed": .bool(true)])
                                    }.disabled(action.blocked)
                                }
                            }
                        }
                        NativeCard {
                            Text("account_block_footer").font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        NativeCard { AccountRequireSignIn() }
                    }
                    NativeCard { AccountActionStatus(action: action) }
                }
                .padding(.vertical, NativeUI.Gap.item)
            }
        }
        .background(NativePageSurface(canvas: true))
        .nativePageCanvas()
        .disabled(action.state.phase == .writing || action.state.phase == .reading)
        .navigationTitle("block_title")
        .nativeHomeChrome()
        .task(id: app.generation) {
            action.cancel(); pending = nil; name = ""; draft.text = ""
            await settings.load(app, "settings.get")
            if app.isSignedIn { await users.load(app, "account.blockedUsers") }
        }
        .task(id: kind + String(app.generation)) { await keywords.load(app, "keywords.get", ["kind": .string(kind)]) }
        .confirmationDialog("account_action_save", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
            Button("action_done", role: .destructive) {
                guard let write = pending else { return }; pending = nil
                if write.operation.hasPrefix("keywords.") {
                    draft.perform(write, action: action, request: { try await app.request($0, $1) },
                                  currentGeneration: { app.generation }, publish: { keywords.value = $0 })
                    return
                }
                action.perform(app, operation: write.operation, arguments: write.arguments, read: {
                    if write.operation.hasPrefix("social.") { users.value = try await app.request("account.blockedUsers"); name = "" }
                    else { settings.value = try await app.request("settings.get") }
                })
            }
        }
        .onDisappear { action.cancel() }
    }
    private var blockTabs: some View {
        HStack(spacing: NativeUI.Gap.section) {
            blockTab("block_tab_users", value: false)
            blockTab("block_tab_titles", value: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group)
        .background(NativePageSurface(canvas: true))
    }
    private func blockTab(_ title: LocalizedStringKey, value: Bool) -> some View {
        Button { titles = value } label: {
            Text(title)
                .font(.subheadline.weight(titles == value ? .semibold : .regular))
                .foregroundStyle(titles == value ? NativeFeedLayout.controlForeground : NativeUI.secondary)
                .frame(minWidth: 44, minHeight: 44)
                .overlay(alignment: .bottom) {
                    if titles == value { Capsule().fill(.tint).frame(width: 22, height: 3) }
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(titles == value ? [.isSelected] : [])
    }
    private func reloadKeywords() { Task { await keywords.load(app, "keywords.get", ["kind": .string(kind)]) } }
}

struct AccountUserRow: Identifiable {
    let id: Int64
    let name: String
    let avatar: String?
    static func rows(_ value: JSONValue, query: String) -> [AccountUserRow] {
        var seen = Set<Int64>()
        return (value.array ?? []).compactMap { value in
            guard let uid = value.nativeInt("uid"), uid > 0, let name = value.nativeString("name"),
                  seen.insert(uid).inserted, query.isEmpty || name.localizedCaseInsensitiveContains(query) else { return nil }
            return AccountUserRow(id: uid, name: name, avatar: value.nativeString("avatarUrl"))
        }
    }
}
