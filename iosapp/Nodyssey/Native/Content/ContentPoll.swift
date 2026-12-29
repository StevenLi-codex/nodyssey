import SwiftUI
import NodysseyNativeCore

struct ContentPollView: View {
    @EnvironmentObject private var app: NativeAppModel
    let voteID: Int64
    /// Inline poll cards retain their existing dialogs/sheets. Only the rich-text marker pushes this page.
    var inNavigation = false
    @StateObject private var store = NativeStore()
    @StateObject private var profile = NativeStore()
    @StateObject private var command = ContentCommand()
    @State private var selection = ContentPollSelection()
    @State private var retry = 0
    @State private var pending: ContentPollAction?
    @State private var voters: ContentPollItem?
    @State private var route: ContentPollRoute?
    @State private var review: ContentPollReview?
    @State private var deleted = false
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
            .navigationDestination(isPresented: routed) { destination }
    }
    private var routed: Binding<Bool> {
        Binding(get: { route != nil }, set: { if !$0 { route = nil; review = nil } })
    }
    @ViewBuilder private var destination: some View {
        if let route {
            switch route {
            case .voters(let itemID):
                ContentPollVoters(itemID: itemID, pushed: true)
            case .review(let id):
                if let review, review.id == id { reviewPage(review) } else { EmptyView() }
            }
        }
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
                                    if inNavigation { route = .voters(item.id) }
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
            selection = ContentPollSelection(); deleted = false
            await store.load(app, "vote.get", ["voteId": .integer(voteID)])
            if store.failure == nil, !Task.isCancelled { command.failure = nil }
        }
        .task(id: app.generation) {
            if app.isSignedIn { await profile.load(app, "profile.self") } else { profile.invalidate() }
        }
        .onChange(of: store.value) { _ in selection.reconcile(allowed: Set(items.map(\.id)), alreadyVoted: hasVoted, locked: locked) }
        .onChange(of: app.generation) { _ in pending = nil; voters = nil; route = nil; review = nil; command.cancel() }
        .onDisappear { command.cancel() }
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
        let title = store.value.nativeString("title") ?? ""
        let value = ContentPollReview(id: UUID(), voteID: voteID, operation: operation, title: title,
                                      choices: choices, locked: locked, generation: app.generation)
        review = value
        route = .review(value.id)
    }
    private func canConfirm(_ value: ContentPollReview) -> Bool {
        guard canMutate, app.isSignedIn, value.voteID == voteID, value.generation == app.generation,
              route == .review(value.id), review?.id == value.id else { return false }
        switch value.operation {
        case .submit:
            let current = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.value.nativeString("text") ?? "") })
            return !locked && !hasVoted && selection.ids.sorted() == value.choices.map(\.id).sorted()
                && value.choices.allSatisfy { current[$0.id] == $0.text }
        case .lock:
            return isOwner && locked == value.locked
        case .delete:
            return isOwner
        }
    }
    private func confirm(_ value: ContentPollReview) {
        guard canConfirm(value) else { return }
        mutate(value.operation.rawValue, itemIDs: value.choices.map(\.id),
               lockValue: !value.locked, reviewID: value.id)
    }
    private func reviewPage(_ value: ContentPollReview) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NativeUI.Gap.group) {
                Text(CT(value.operation.label(locked: value.locked))).font(.headline)
                Text(value.title)
                if value.operation == .submit {
                    ForEach(value.choices) { choice in
                        Label(choice.text, systemImage: "checkmark.circle.fill")
                    }
                }
                Text(CT("irreversible")).font(.footnote).foregroundStyle(.secondary)
                nativeCommandStatus(busy: command.busy, failure: command.failure)
                Button(CT(value.operation.label(locked: value.locked)), role: value.operation == .delete ? .destructive : nil) {
                    confirm(value)
                }.frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(!canConfirm(value) || command.busy)
                Button(CT("cancel"), role: .cancel) { route = nil; review = nil }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .disabled(command.busy)
            }.padding()
        }
        .navigationBarBackButtonHidden(command.busy)
    }
    private func mutate(_ operation: String, itemIDs: [Int64]? = nil, lockValue: Bool? = nil, reviewID: UUID? = nil) {
        guard app.isSignedIn else { app.showSignIn(); return }
        if let reviewID {
            guard route == .review(reviewID), review?.id == reviewID, review?.voteID == voteID,
                  review?.generation == app.generation else { return }
        }
        let generation = app.generation
        var args: [String: JSONValue] = ["voteId": .integer(voteID)]
        if operation == "vote.submit" { args["itemIds"] = .array((itemIDs ?? selection.ids.sorted()).map(JSONValue.integer)) }
        if operation == "vote.lock" { args["locked"] = .bool(lockValue ?? !locked) }
        let arguments = args
        command.run(app) {
            _ = try await app.request(operation, arguments)
            try Task.checkCancellation()
            guard app.generation == generation else { return }
            if let reviewID {
                guard route == .review(reviewID), review?.id == reviewID, review?.generation == generation else { return }
            }
            if operation == "vote.delete" { deleted = true; store.invalidate() }
            else {
                selection = ContentPollSelection()
                // A failed authoritative re-read is displayed separately, never converted into a failed vote/retry.
                await store.load(app, "vote.get", ["voteId": .integer(voteID)])
                guard !Task.isCancelled, app.generation == generation else { return }
                if let reviewID {
                    guard route == .review(reviewID), review?.id == reviewID, review?.generation == generation else { return }
                }
            }
            if reviewID != nil { route = nil; review = nil }
        }
    }
}

private enum ContentPollRoute: Equatable {
    case voters(Int64)
    case review(UUID)
}

private struct ContentPollReviewItem: Identifiable {
    let id: Int64
    let text: String
}

private struct ContentPollReview: Identifiable {
    let id: UUID
    let voteID: Int64
    let operation: ContentPollAction
    let title: String
    let choices: [ContentPollReviewItem]
    let locked: Bool
    let generation: Int
}

private struct ContentPollItem: Identifiable { let id: Int64 }
private struct ContentPollVoters: View {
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
