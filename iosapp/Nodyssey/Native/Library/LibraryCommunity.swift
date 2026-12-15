import SwiftUI
import NodysseyNativeCore

struct LibraryCommunityMenu: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var site = NativeStore()
    @State private var attempt = 0
    var body: some View {
        List {
            NativeStoreStatus(style: .plain, store: site) { attempt += 1 }
            Section(libraryL("browse")) {
                entry("Award", "award")
                webEntry("providers", path: "/providers")
                webEntry("friends", path: "/friends")
            }
            Section(libraryL("play")) {
                entry("Lucky", "lucky")
                entry("Invite", "invite")
            }
            Section(libraryL("watch")) {
                entry("Ruling", "ruling")
                entry("ReportCompare", "reports")
                entry("TrackedThreads", "tracked")
            }
            Section { entry("AboutCommunity", "aboutCommunity") }
        }.navigationTitle(libraryL("tools"))
            .task(id: "\(app.generation)-\(attempt)") { await site.load(app, "site.get") }
    }
    private func entry(_ route: String, _ key: String) -> some View {
        Button { app.open(route) } label: { directoryLabel(key) }
    }
    private func webEntry(_ key: String, path: String) -> some View {
        Button {
            if let url = LibraryRows.communityURL(site.value, path: path) { app.openLink(url) }
        } label: { directoryLabel(key) }
        .disabled(LibraryRows.communityURL(site.value, path: path) == nil)
    }
    private func directoryLabel(_ key: String) -> some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
            Text(libraryL(key)).foregroundStyle(.primary)
            Text(libraryL(key + "Hint")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct LibraryCommunityPage: View {
    @EnvironmentObject private var app: NativeAppModel
    let ruling: Bool
    @StateObject private var store = NativeStore()
    @State private var page: Int64 = 1
    @State private var attempt = 0
    @State private var query = ""
    private var items: [JSONValue] { store.value["items"]?.array ?? [] }
    private var filtered: [JSONValue] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return items }
        return items.filter { row in
            let keys = ruling ? ["reason", "targetName", "moderatorName"] : ["title", "authorName", "categoryTitle"]
            return keys.contains { row[$0]?.string?.localizedCaseInsensitiveContains(needle) == true }
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            NativeSearchBar(text: $query, prompt: libraryL("search"))
                .padding(.vertical, NativeUI.Gap.tight)
            List {
                NativeStoreStatus(style: .content, store: store) { attempt += 1 }
                if filtered.isEmpty && !store.isLoading && store.failure == nil {
                    NativeEmptyView(libraryL(query.isEmpty ? "empty" : "emptySearch"))
                }
                if ruling {
                    ForEach(Array(filtered.enumerated()), id: \.offset) { _, row in
                        NativeCard { LibraryRulingRow(row: row) }.nativeCardListRow()
                    }
                } else {
                    ForEach(filtered.compactMap(LibraryIdentifiedRow.init)) { item in
                        Button {
                            guard let arguments = LibraryRows.threadArguments(item.value) else { return }
                            app.open("PostDetail", arguments)
                        } label: {
                            NativeCard { LibraryPostRow(row: item.value) }
                        }.buttonStyle(NativeCardPressStyle())
                        .nativeCardListRow()
                    }
                }
                if hasNext || page > 1 {
                    NativeCard(verticalPadding: NativeUI.Gap.tight) {
                        LibraryPageControls(page: page, total: store.value["totalPages"]?.int, hasNext: hasNext, busy: store.isLoading) { page = $0 }
                    }.nativeCardListRow()
                }
            }
            .nativeCardListStyle()
        }
        .nativePageCanvas()
        .navigationTitle(libraryL(ruling ? "ruling" : "award"))
        .nativeHomeChrome()
        .task(id: "\(app.generation)-\(page)-\(attempt)") { await load() }
        .nativeRefreshable(generation: app.generation, failure: { store.failure != nil }) { await load() }
    }
    private var hasNext: Bool { store.value["hasNextPage"]?.bool ?? (store.value["totalPages"]?.int.map { page < $0 } ?? false) }
    private func load() async { await store.load(app, ruling ? "community.ruling" : "community.award", ["page": .integer(page)]) }
}

struct LibraryRulingRow: View {
    @EnvironmentObject private var app: NativeAppModel
    let row: JSONValue
    var body: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.compact) {
            if let uid = row["targetUid"]?.int {
                Button(row["targetName"]?.string ?? String(uid)) {
                    app.open("UserSpace", ["uid": .integer(uid)])
                }
                .font(.body.weight(.semibold))
            } else { Text(row["targetName"]?.string ?? libraryL("unknown")).font(.body.weight(.semibold)) }
            if let reason = row["reason"]?.string {
                Text(reason).font(.subheadline).foregroundStyle(.primary).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array((row["actions"]?.array ?? []).enumerated()), id: \.offset) { _, action in
                HStack(alignment: .top) {
                    Text(libraryL("ruling." + (action["type"]?.string ?? "unknown")))
                    Spacer(minLength: 0)
                    Text(actionDetail(action)).foregroundStyle(.secondary)
                }.font(.caption)
            }
            HStack(spacing: NativeUI.Gap.compact) {
                if let name = row["moderatorName"]?.string { Text(name) }
                if let date = row["createdAtMillis"]?.int {
                    Text(Date(timeIntervalSince1970: Double(date) / 1000), style: .date)
                }
                Spacer(minLength: 0)
                if let id = row["postId"]?.int {
                    Button(libraryL("openThread")) {
                        var args: [String: JSONValue] = ["postId": .integer(id)]
                        if let floor = row["floor"], floor != .null { args["floor"] = floor }
                        app.open("PostDetail", args)
                    }.font(.caption.weight(.semibold)).foregroundStyle(.tint)
                }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
    }
    private func actionDetail(_ value: JSONValue) -> String {
        switch value["type"]?.string {
        case "Coin", "Stardust": return libraryScalar(value["diff"])
        case "Title": return libraryScalar(value["title"])
        case "Move": return libraryScalar(value["boardSlug"])
        case "ReadRank": return libraryScalar(value["rank"])
        case "Lock": return value["locked"]?.bool.map { libraryL($0 ? "locked" : "unlocked") } ?? libraryL("unknown")
        case "Award": return value["award"]?.bool.map { libraryL($0 ? "awarded" : "unawarded") } ?? libraryL("unknown")
        case "Hide": return "\(libraryScalar(value["hidden"])) · \(libraryL("wholeUser")): \(libraryScalar(value["wholeUser"]))"
        case "Pin": return value["pinned"]?.bool.map { libraryL($0 ? "pinned" : "unpinned") } ?? libraryL("unknown")
        case "Suspend": return value["days"] == .null ? libraryL("unsuspend") : "\(libraryScalar(value["days"])) \(libraryL("days"))"
        default: return libraryL("unknown")
        }
    }
}

struct LibraryLuckyScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var action = LibraryAction()
    @State private var post = ""
    @State private var prizes = "1"
    @State private var floor = "1"
    @State private var date = Date()
    @State private var dedupe = true
    @State private var generated: String?
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                nativeCommandStatus(busy: action.busy, failure: action.failure, notice: action.notice)
                    .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group)
                NativeSectionTitle(verbatim: libraryL("luckyHint"))
                NativeCard(spacing: NativeUI.Gap.item) {
                    field(libraryL("postID"), text: $post)
                    Divider().opacity(0.45)
                    HStack {
                        Text(libraryL("drawAt")).font(.subheadline)
                        Spacer(minLength: 0)
                        DatePicker(libraryL("drawAt"), selection: $date, displayedComponents: [.date, .hourAndMinute])
                            .labelsHidden()
                    }
                    Divider().opacity(0.45)
                    field(libraryL("prizes"), text: $prizes)
                    Divider().opacity(0.45)
                    field(libraryL("startFloor"), text: $floor)
                    Divider().opacity(0.45)
                    Toggle(libraryL("dedupe"), isOn: $dedupe)
                    Button {
                        action.run {
                            guard let id = Int64(post), id > 0, let count = Int64(prizes), count > 0, let start = Int64(floor), start >= 0 else { throw NativeFailure(code: "INVALID_ARGUMENT", message: "") }
                            let result = try await app.request("community.lucky", ["postId": .integer(id), "drawAtMillis": .integer(Int64(date.timeIntervalSince1970 * 1000)), "prizeCount": .integer(count), "startFloor": .integer(start), "dedupeFloors": .bool(dedupe)])
                            guard let url = result["url"]?.string else { throw NativeFailure(code: "INVALID_DATA", message: "") }
                            generated = url
                        }
                    } label: {
                        Text(libraryL("generate")).frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                    }.nativePrimaryAction().disabled(action.busy)
                }
                if let generated {
                    NativeCard(spacing: NativeUI.Gap.item) {
                        Text(generated).font(.subheadline).textSelection(.enabled)
                        HStack(spacing: NativeUI.Gap.section) {
                            ShareLink(item: generated)
                            Button(libraryL("open")) { app.openLink(generated) }
                        }
                    }
                }
            }
            .padding(.vertical, NativeUI.Gap.item)
        }
        .background(NativePageSurface(canvas: true))
        .nativePageCanvas()
        .navigationTitle(libraryL("lucky"))
        .nativeHomeChrome()
        .onChange(of: post) { _ in generated = nil }
        .onChange(of: prizes) { _ in generated = nil }
        .onChange(of: floor) { _ in generated = nil }
        .onChange(of: date) { _ in generated = nil }
        .onChange(of: dedupe) { _ in generated = nil }
        .onDisappear { action.cancel() }
    }
    private func field(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            TextField(label, text: text)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
        }
    }
}

struct LibraryInviteScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var store = NativeStore()
    @State private var confirm = false
    @State private var attempt = 0
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                NativeCard(spacing: NativeUI.Gap.item) {
                    NativeStoreStatus(style: .plain, store: store) { attempt += 1 }
                    LibraryField(label: "chickenCount", value: store.value["chickenCount"])
                    Text(libraryL("inviteHint")).font(.footnote).foregroundStyle(.secondary)
                    if store.value["purchaseRequiresWeb"]?.bool == true, store.value["url"]?.string != nil {
                        Button {
                            if app.isSignedIn { confirm = true } else { app.showSignIn() }
                        } label: {
                            Text(libraryL("purchaseInvite")).frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                        }.nativePrimaryAction()
                    }
                }
            }.padding(.vertical, NativeUI.Gap.item)
        }
        .background(NativePageSurface(canvas: true))
        .nativePageCanvas()
        .navigationTitle(libraryL("invite"))
        .nativeHomeChrome()
        .task(id: "\(app.generation)-\(attempt)") { await store.load(app, "community.invite") }
        .nativeRefreshable(generation: app.generation, failure: { store.failure != nil }) { await store.load(app, "community.invite") }
        .confirmationDialog(libraryL("inviteConfirm"), isPresented: $confirm, titleVisibility: .visible) {
            Button(libraryL("continue")) {
                if let url = store.value["url"]?.string { app.open("Web", ["url": .string(url), "goal": .string("MANAGE"), "title": .string(libraryL("invite"))]) }
            }
        }
    }
}

struct LibraryAboutScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.openURL) private var openURL
    @StateObject private var site = NativeStore()
    @StateObject private var stats = NativeStore()
    @State private var attempt = 0
    // Original community catalogue: AboutCommunityScreen.kt / CommunityLinks (5151561/nodyssey).
    private let links = [
        ("telegramChannel", "https://t.me/nodeseekc"), ("telegramGroup", "https://t.me/nodeseekg"),
        ("email", "mailto:Lloyd@nodeseek.com"), ("DeepFlood", "https://www.deepflood.com"),
        ("LowEndTalk", "https://lowendtalk.com"), ("LowEndSpirit", "https://lowendspirit.com"),
        ("HostLoc", "https://hostloc.com"), ("ServerHunter", "https://www.serverhunter.com")
    ]
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                NativeSectionTitle(verbatim: currentSite?["displayName"]?.string ?? libraryL("aboutCommunity"))
                NativeCard(spacing: NativeUI.Gap.item) {
                    NativeStoreStatus(style: .plain, store: site)
                    Text(libraryL("communityIntro")).font(.subheadline).foregroundStyle(.secondary)
                    if let url = LibraryRows.communityURL(site.value, path: "/about") {
                        Button(libraryL("aboutCommunity")) { app.openLink(url) }.font(.subheadline.weight(.semibold))
                    }
                    NativeStoreStatus(style: .plain, store: stats) { attempt += 1 }
                    LibraryField(label: "memberCount", value: stats.value["memberCount"])
                    Button(libraryL("refresh")) { attempt += 1 }.font(.subheadline.weight(.semibold))
                }
                NativeSectionTitle(verbatim: "NodeSeek")
                NativeCard(spacing: NativeUI.Gap.item) {
                    Button(libraryL("privacy")) { app.open("Privacy") }
                        .font(.subheadline.weight(.semibold))
                    if let url = LibraryRows.communityURL(site.value, path: "/rss.xml") {
                        Text(url).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                        ShareLink(item: url) { Text(libraryL("rss")) }
                    }
                    ForEach(links, id: \.1) { label, url in
                        Button(libraryL(label)) {
                            if url.hasPrefix("mailto:"), let address = URL(string: url) { openURL(address) }
                            else { app.openLink(url) }
                        }.font(.subheadline)
                    }
                }
                NativeSectionTitle(Text("library.attribution", tableName: "Library"))
                NativeCard(spacing: NativeUI.Gap.item) {
                    Text("Nodyssey · 5151561 · GPL-3.0").font(.subheadline)
                    Button(libraryL("originalProject")) { app.openLink("https://github.com/5151561/nodyssey") }
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.bottom, NativeUI.Gap.section)
            }
            .padding(.vertical, NativeUI.Gap.item)
        }
        .background(NativePageSurface(canvas: true))
        .nativePageCanvas()
        .navigationTitle(libraryL("aboutCommunity"))
        .nativeHomeChrome()
        .task(id: app.generation) { await site.load(app, "site.get") }
        .task(id: "\(app.generation)-\(attempt)") { await stats.load(app, "community.memberCount") }
        .nativeRefreshable(generation: app.generation, failure: { stats.failure != nil }) { await stats.load(app, "community.memberCount") }
    }
    private var currentSite: JSONValue? {
        site.value["sites"]?.array?.first { $0["id"] == site.value["current"] }
    }
}
