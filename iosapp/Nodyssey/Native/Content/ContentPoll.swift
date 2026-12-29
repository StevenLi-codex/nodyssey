import SwiftUI
import NodysseyNativeCore

struct ContentPollScope: Hashable {
    let generation: Int
    let identityEpoch: String?
    let site: String?

    @MainActor init(app: NativeAppModel) {
        self.init(generation: app.generation,
                  identityEpoch: app.session.nativeString("identityEpoch"),
                  site: app.site.nativeString("current"))
    }

    init(generation: Int, identityEpoch: String?, site: String?) {
        self.generation = generation; self.identityEpoch = identityEpoch; self.site = site
    }
}

struct ContentPollUpdateKey: Hashable {
    let voteID: Int64
    let scope: ContentPollScope
}

/// The review page is a separate route; this in-process log lets the retained poll
/// page refresh after returning without trusting a stale local mutation result.
@MainActor final class ContentPollUpdateCenter: ObservableObject {
    static let shared = ContentPollUpdateCenter()
    @Published private(set) var ticket = 0
    private var revisions: [ContentPollUpdateKey: Int] = [:]
    private var deleted: Set<ContentPollUpdateKey> = []

    func report(voteID: Int64, deleted isDeleted: Bool, scope: ContentPollScope) {
        let key = ContentPollUpdateKey(voteID: voteID, scope: scope)
        if revisions.count >= 256, revisions[key] == nil { revisions.removeAll(); deleted.removeAll() }
        revisions[key] = ticket + 1
        if isDeleted { deleted.insert(key) } else { deleted.remove(key) }
        ticket += 1
    }

    func revision(for voteID: Int64, scope: ContentPollScope) -> Int {
        revisions[ContentPollUpdateKey(voteID: voteID, scope: scope)] ?? 0
    }

    func isDeleted(voteID: Int64, scope: ContentPollScope) -> Bool {
        deleted.contains(ContentPollUpdateKey(voteID: voteID, scope: scope))
    }

    func discard(generationsBelow generation: Int) {
        revisions = revisions.filter { $0.key.scope.generation >= generation }
        deleted = deleted.filter { $0.scope.generation >= generation }
    }
}

struct ContentPollView: View {
    @EnvironmentObject private var app: NativeAppModel
    let voteID: Int64
    /// Inline poll cards retain their existing dialogs/sheets. Only the rich-text marker pushes this page.
    var inNavigation = false
    @StateObject private var store = NativeStore()
    @StateObject private var profile = NativeStore()
    @StateObject private var command = ContentCommand()
    @ObservedObject private var updates = ContentPollUpdateCenter.shared
    @State private var selection = ContentPollSelection()
    @State private var retry = 0
    @State private var pending: ContentPollAction?
    @State private var voters: ContentPollItem?
    @State private var deleted = false
    @State private var observedRevision = 0
    private var items: [ContentIdentityRow] { ContentIdentityRow.rows(store.value.nativeArray("items"), key: "itemId") }
    private var hasVoted: Bool { items.contains { $0.value.nativeBool("voted") == true } }
    private var canMutate: Bool { !command.busy && command.failure == nil && !store.isLoading && store.failure == nil && store.value != .null }
    private var locked: Bool { store.value.nativeBool("locked") == true }
    private var isOwner: Bool {
        guard let owner = store.value.nativeInt("ownerUid"), let uid = profile.value.nativeInt("uid") else { return false }
        return app.isSignedIn && owner == uid
    }
    var body: some View {
        if inNavigation { navigationScreen } else { inlineScreen }
    }
    private var inlineScreen: some View {
        pollPanel
            .confirmationDialog(Text(verbatim: "\(store.value.nativeString("title") ?? "") #\(voteID)"),
                                isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
                if let operation = pending {
                    Button(CT(operation.label(locked: locked)), role: operation == .delete ? .destructive : nil) {
                        pending = nil; mutate(operation.rawValue)
                    }
                }
                Button(String(localized: "content.cancel", table: "Content"), role: .cancel) { pending = nil }
            } message: { Text(String(localized: "content.irreversible", table: "Content")) }
            .sheet(item: $voters) { item in NavigationStack { ContentPollVoters(itemID: item.id) } }
    }
    private var navigationScreen: some View {
        pollPanel
    }
    private var pollPanel: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.group) {
            if deleted { Text(String(localized: "content.pollDeleted", table: "Content")) }
            else {
                NativeStoreStatus(style: .content, store: store) { retry += 1 }
                nativeCommandStatus(busy: command.busy, failure: command.failure)
                if store.value != .null {
                    Text(store.value.nativeString("title") ?? "").font(.headline)
                    HStack {
                        Text(store.value.nativeBool("multiple") == true ? String(localized: "content.multiple", table: "Content") : String(localized: "content.single", table: "Content"))
                        Text(store.value.nativeBool("isPublic") == true ? String(localized: "content.publicPoll", table: "Content") : String(localized: "content.privatePoll", table: "Content"))
                        if locked { Label(String(localized: "content.locked", table: "Content"), systemImage: "lock") }
                    }.font(.caption).foregroundStyle(.secondary)
                    ForEach(items) { item in
                        HStack {
                            Button {
                                guard app.isSignedIn else { app.showSignIn(); return }
                                selection.toggle(item.id, multiple: store.value.nativeBool("multiple") == true)
                            } label: {
                                HStack {
                                    Label(item.value.nativeString("text") ?? "", systemImage: selection.ids.contains(item.id) || item.value.nativeBool("voted") == true ? "checkmark.circle.fill" : "circle")
                                    Spacer()
                                    if let count = item.value.nativeInt("count") {
                                        Text("\(count)").foregroundStyle(.primary)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                            }.disabled(locked || hasVoted || !canMutate)
                            if store.value.nativeBool("isPublic") == true {
                                Button {
                                    if inNavigation { app.open("PollVoters", ["itemId": .integer(item.id)]) }
                                    else { voters = ContentPollItem(id: item.id) }
                                } label: { Image(systemName: "person.2") }
                                    .accessibilityLabel(Text(String(localized: "content.voters", table: "Content")))
                            }
                        }
                    }
                    if !hasVoted, !locked {
                        Button(String(localized: "content.vote", table: "Content")) {
                            guard app.isSignedIn else { app.showSignIn(); return }
                            if inNavigation { beginReview(.submit) } else { pending = .submit }
                        }.disabled(selection.ids.isEmpty || !canMutate)
                    }
                    if isOwner {
                        HStack {
                            Button(locked ? String(localized: "content.unlockPoll", table: "Content") : String(localized: "content.lockPoll", table: "Content")) {
                                if inNavigation { beginReview(.lock) } else { pending = .lock }
                            }
                            Button(String(localized: "content.deletePoll", table: "Content"), role: .destructive) {
                                if inNavigation { beginReview(.delete) } else { pending = .delete }
                            }
                        }.disabled(!canMutate)
                    }
                    Button(String(localized: "content.refresh", table: "Content")) { retry += 1 }.disabled(command.busy)
                }
            }
        }
        .task(id: "\(app.generation)|\(retry)") {
            selection = ContentPollSelection()
            let scope = updateScope
            if updates.isDeleted(voteID: voteID, scope: scope) {
                observedRevision = updates.revision(for: voteID, scope: scope)
                deleted = true
                store.invalidate()
            } else {
                deleted = false
                await store.load(app, "vote.get", ["voteId": .integer(voteID)])
                if store.failure == nil, !Task.isCancelled { command.failure = nil }
            }
        }
        .task(id: app.generation) {
            if app.isSignedIn { await profile.load(app, "profile.self") } else { profile.invalidate() }
        }
        .onChange(of: store.value) { _, _ in selection.reconcile(allowed: Set(items.map(\.id)), alreadyVoted: hasVoted, locked: locked) }
        .onChange(of: app.generation) { _, generation in
            pending = nil; voters = nil; command.cancel()
            updates.discard(generationsBelow: generation)
            observedRevision = 0
        }
        .onChange(of: updateRevision) { _, _ in applyUpdates(reload: true) }
        .onAppear { applyUpdates(reload: false) }
        .onDisappear { command.cancel() }
    }
    private var updateScope: ContentPollScope { ContentPollScope(app: app) }
    private var updateRevision: Int { updates.revision(for: voteID, scope: updateScope) }
    private func applyUpdates(reload: Bool) {
        let scope = updateScope
        let revision = updates.revision(for: voteID, scope: scope)
        let changed = revision != observedRevision
        observedRevision = revision
        if updates.isDeleted(voteID: voteID, scope: scope) {
            deleted = true
            store.invalidate()
            selection = ContentPollSelection()
            command.failure = nil
        } else if reload, changed, revision > 0 {
            retry += 1
        }
    }
    private func beginReview(_ operation: ContentPollAction) {
        guard inNavigation, canMutate else { return }
        let choices: [ContentPollReviewItem]
        switch operation {
        case .submit:
            guard !locked, !hasVoted else { return }
            choices = items.filter { selection.ids.contains($0.id) }.map {
                ContentPollReviewItem(id: $0.id, text: $0.value.nativeString("text") ?? "")
            }
            guard !choices.isEmpty else { return }
        case .lock, .delete:
            guard isOwner else { return }
            choices = []
        }
        let snapshot = ContentPollReviewSnapshot(
            voteID: voteID, operation: operation,
            title: store.value.nativeString("title") ?? "",
            choices: choices, locked: locked, generation: app.generation)
        app.open("PollReview", snapshot.arguments)
    }
    private func mutate(_ operation: String) {
        guard app.isSignedIn else { app.showSignIn(); return }
        let generation = app.generation
        var args: [String: JSONValue] = ["voteId": .integer(voteID)]
        if operation == "vote.submit" { args["itemIds"] = .array(selection.ids.sorted().map(JSONValue.integer)) }
        if operation == "vote.lock" { args["locked"] = .bool(!locked) }
        let arguments = args
        command.run(app) {
            _ = try await app.request(operation, arguments)
            try Task.checkCancellation()
            guard app.generation == generation else { return }
            if operation == "vote.delete" { deleted = true; store.invalidate() }
            else {
                selection = ContentPollSelection()
                // A failed authoritative re-read is displayed separately, never converted into a failed vote/retry.
                await store.load(app, "vote.get", ["voteId": .integer(voteID)])
                guard !Task.isCancelled, app.generation == generation else { return }
            }
        }
    }
}

struct ContentPollReviewItem: Identifiable {
    let id: Int64
    let text: String
}

struct ContentPollReviewSnapshot: Identifiable {
    let id: UUID
    let voteID: Int64
    let operation: ContentPollAction
    let title: String
    let choices: [ContentPollReviewItem]
    let locked: Bool
    let generation: Int

    init(id: UUID = UUID(), voteID: Int64, operation: ContentPollAction, title: String,
         choices: [ContentPollReviewItem], locked: Bool, generation: Int) {
        self.id = id; self.voteID = voteID; self.operation = operation; self.title = title
        self.choices = choices; self.locked = locked; self.generation = generation
    }

    init?(arguments: [String: JSONValue]) {
        guard let voteID = arguments["voteId"]?.int, voteID > 0,
              let raw = arguments["operation"]?.string, let operation = ContentPollAction(rawValue: raw),
              let title = arguments["title"]?.string,
              let locked = arguments["locked"]?.bool,
              let generation = arguments["generation"]?.int,
              let idString = arguments["reviewId"]?.string, let id = UUID(uuidString: idString),
              let rawChoices = arguments["choices"]?.array else { return nil }
        var choices: [ContentPollReviewItem] = []
        for item in rawChoices {
            guard let itemID = item["id"]?.int, let text = item["text"]?.string else { return nil }
            choices.append(ContentPollReviewItem(id: itemID, text: text))
        }
        self.init(id: id, voteID: voteID, operation: operation, title: title,
                  choices: choices, locked: locked, generation: Int(generation))
    }

    var arguments: [String: JSONValue] {
        [
            "reviewId": .string(id.uuidString),
            "voteId": .integer(voteID),
            "operation": .string(operation.rawValue),
            "title": .string(title),
            "locked": .bool(locked),
            "generation": .integer(Int64(generation)),
            "choices": .array(choices.map {
                .object(["id": .integer($0.id), "text": .string($0.text)])
            })
        ]
    }
}

struct ContentPollReviewScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.nativeDestinationID) private var destinationID
    let review: ContentPollReviewSnapshot
    @StateObject private var store = NativeStore()
    @StateObject private var profile = NativeStore()
    @StateObject private var command = ContentCommand()
    @State private var retry = 0
    @State private var departureToken: UUID?
    @State private var completed = false

    private var items: [ContentIdentityRow] { ContentIdentityRow.rows(store.value.nativeArray("items"), key: "itemId") }
    private var hasVoted: Bool { items.contains { $0.value.nativeBool("voted") == true } }
    private var locked: Bool { store.value.nativeBool("locked") == true }
    private var canMutate: Bool { !command.busy && command.failure == nil && !store.isLoading && store.failure == nil && store.value != .null }
    private var isOwner: Bool {
        guard let owner = store.value.nativeInt("ownerUid"), let uid = profile.value.nativeInt("uid") else { return false }
        return app.isSignedIn && owner == uid
    }
    private var canConfirm: Bool {
        guard canMutate, app.isSignedIn, review.generation == app.generation else { return false }
        switch review.operation {
        case .submit:
            let current = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.value.nativeString("text") ?? "") })
            return !locked && !hasVoted && !review.choices.isEmpty
                && Set(review.choices.map(\.id)).count == review.choices.count
                && review.choices.allSatisfy { current[$0.id] == $0.text }
        case .lock:
            return isOwner && locked == review.locked
        case .delete:
            return isOwner
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NativeUI.Gap.group) {
                Text(CT(review.operation.label(locked: review.locked))).font(.headline)
                Text(review.title)
                if review.operation == .submit {
                    ForEach(review.choices) { choice in
                        Label(choice.text, systemImage: "checkmark.circle.fill")
                    }
                }
                Text(CT("irreversible")).font(.footnote).foregroundStyle(.secondary)
                NativeStoreStatus(style: .content, store: store) { retry += 1 }
                if let failure = profile.failure { NativeFailureView(failure: failure) }
                nativeCommandStatus(busy: command.busy, failure: command.failure)
                Button(CT(review.operation.label(locked: review.locked)), role: review.operation == .delete ? .destructive : nil) {
                    confirm()
                }.frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(!canConfirm || command.busy)
                Button(CT("cancel"), role: .cancel) {
                    if let destinationID { Task { await app.dismissDestination(destinationID) } }
                }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(command.busy)
            }.padding()
        }
        .navigationTitle(CT(review.operation.label(locked: review.locked)))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: "\(app.generation)|\(retry)") {
            if departureToken == nil, let destinationID {
                departureToken = app.registerDismissal(destinationID: destinationID, close: {
                    completed || !command.busy
                }, revoke: {
                    command.cancel(); store.invalidate(); profile.invalidate()
                }, validate: {
                    completed || !command.busy
                })
            }
            await store.load(app, "vote.get", ["voteId": .integer(review.voteID)])
            if app.isSignedIn { await profile.load(app, "profile.self") } else { profile.invalidate() }
        }
        .onChange(of: app.generation) { _, _ in
            command.cancel()
            if !completed, let destinationID { Task { await app.dismissDestination(destinationID) } }
        }
        .onDisappear { if !completed { command.cancel() } }
    }

    private func confirm() {
        guard canConfirm else { return }
        let generation = app.generation
        let scope = ContentPollScope(app: app)
        var arguments: [String: JSONValue] = ["voteId": .integer(review.voteID)]
        if review.operation == .submit {
            arguments["itemIds"] = .array(review.choices.map(\.id).sorted().map(JSONValue.integer))
        }
        if review.operation == .lock { arguments["locked"] = .bool(!review.locked) }
        command.run(app) {
            _ = try await app.request(review.operation.rawValue, arguments)
            try Task.checkCancellation()
            guard app.generation == generation, review.generation == generation else { return }
            if review.operation != .delete {
                // A failed authoritative re-read is displayed separately, never converted into a failed vote/retry.
                await store.load(app, "vote.get", ["voteId": .integer(review.voteID)])
                guard !Task.isCancelled, app.generation == generation else { return }
            }
            guard ContentPollScope(app: app) == scope else { return }
            ContentPollUpdateCenter.shared.report(voteID: review.voteID,
                                                  deleted: review.operation == .delete, scope: scope)
            completed = true
            if let destinationID { await app.dismissDestination(destinationID) }
        }
    }
}

private struct ContentPollItem: Identifiable { let id: Int64 }
struct ContentPollVoters: View {
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.dismiss) private var dismiss
    let itemID: Int64
    var pushed = false
    @StateObject private var store = NativeStore()
    @State private var page: Int64 = 1
    @State private var retry = 0
    @State private var generation: Int?
    private var ids: [Int64] { store.value.array?.compactMap(\.int) ?? [] }
    var body: some View {
        List {
            NativeStoreStatus(style: .content, store: store) { retry += 1 }
            ForEach(Array(Set(ids)).sorted(), id: \.self) { id in
                Button("\(id)") {
                    if !pushed { dismiss() }
                    app.open("UserSpace", ["uid": .integer(id)])
                }
            }
            nativeEmptyArray(store, String(localized: "content.empty", table: "Content"))
            HStack {
                Button(String(localized: "content.previous", table: "Content")) { page -= 1 }.disabled(page <= 1 || store.isLoading)
                Text("\(page)")
                Button(String(localized: "content.next", table: "Content")) { page += 1 }.disabled(ids.isEmpty || store.isLoading || store.failure != nil)
            }
        }
        .navigationTitle(Text(String(localized: "content.voters", table: "Content")))
        .toolbar {
            if !pushed {
                Button(String(localized: "content.close", table: "Content")) { dismiss() }
            }
        }
        .task(id: "\(app.generation)|\(page)|\(retry)") {
            if let generation, generation != app.generation {
                dismiss()
                return
            }
            generation = app.generation
            await store.load(app, "vote.voters", ["itemId": .integer(itemID), "page": .integer(page)])
        }
    }
}
