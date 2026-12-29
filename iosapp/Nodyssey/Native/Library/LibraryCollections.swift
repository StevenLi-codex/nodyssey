import SwiftUI
import NodysseyNativeCore

private struct LibraryPostPlaceholders: View {
    var grouped = false
    var body: some View {
        if grouped {
            NativeSkeletonBar(width: 60, height: 13)
                .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group)
                .padding(.top, NativeUI.Gap.item)
                .nativeCardListRow()
        }
        ForEach(0..<5, id: \.self) { _ in
            NativeCard { LibraryPostRow(row: NativePostSkeleton.sample, showsReadTime: grouped) }
                .redacted(reason: .placeholder).grayscale(1).accessibilityHidden(true)
                .nativeCardListRow()
        }
    }
}

struct LibraryBookmarksScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var snapshot = NativeStore()
    @StateObject private var offline = NativeStore()
    @StateObject private var action = LibraryAction()
    @StateObject private var refreshRead = LibraryRefreshReadState()
    @State private var refreshSucceeded = false
    @State private var selection = LibrarySelection()
    @State private var query = ""
    @State private var filter = "all"
    @State private var sort = "site"
    @State private var selecting = false
    @State private var confirmDelete = false
    @State private var truncated = false
    @State private var estimate: Int64?
    @State private var failures: [Int64: NativeFailure] = [:]
    @State private var watchAttempt = 0
    @State private var initialRefreshPending = true
    private var awaitingSnapshot: Bool {
        rows.isEmpty && snapshot.failure == nil && (snapshot.showsInitialPlaceholder || initialRefreshPending)
    }

    private var rows: [JSONValue] { snapshot.value.array ?? [] }
    private var visible: [JSONValue] { LibraryRows.visible(rows, offline: offline.value, query: query, filter: filter, sort: sort) }
    private var available: Bool { offline.value["isAvailable"]?.bool == true }
    private var selectedIDs: [Int64] { selection.selected.sorted() }
    private var filterTitle: String {
        filter == "downloaded" ? libraryL("downloaded") : filter == "new" ? libraryL("newReplies") : libraryL("all")
    }
    private var sortTitle: String {
        sort == "replies" ? libraryL("replies") : sort == "pending" ? libraryL("pendingFirst") : libraryL("siteOrder")
    }

    var body: some View {
        List {
            if awaitingSnapshot {
                LibraryPostPlaceholders()
            } else if let failure = snapshot.failure {
                NativeFailureView(failure: failure) { watchAttempt += 1 }
            }
            nativeCommandStatus(busy: action.busy && !awaitingSnapshot && !refreshRead.isLoading, failure: action.failure, notice: action.notice)
            if truncated {
                Text(libraryL("truncated")).font(.footnote).foregroundStyle(.secondary)
                    .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group)
                    .nativeCardListRow()
            }
            if selecting || !selection.undoIDs.isEmpty {
                NativeCard(verticalPadding: NativeUI.Gap.item) {
                    VStack(alignment: .leading, spacing: NativeUI.Gap.item) {
                        if selecting {
                            HStack {
                                Text("\(libraryL("selected")): \(selection.selected.count)").font(.subheadline.weight(.semibold))
                                Spacer(minLength: 0)
                                Button(libraryL("selectVisible")) { selection.selectVisible(visible.compactMap { $0["postId"]?.int }) }
                                    .font(.footnote)
                            }
                            HStack(spacing: NativeUI.Gap.group) {
                                Button(libraryL("delete"), role: .destructive) { confirmDelete = true }.disabled(selectedIDs.isEmpty || action.busy)
                                if available {
                                    Button(libraryL("estimate")) {
                                        let ids = selectedIDs
                                        action.run {
                                            let result = try await app.request("offline.estimate", ["postIds": .array(ids.map(JSONValue.integer))])
                                            estimate = result["bytes"]?.int
                                        }
                                    }.disabled(selectedIDs.isEmpty || action.busy)
                                    Button(libraryL("downloadSelected")) { download(selectedIDs) }.disabled(selectedIDs.isEmpty || action.busy)
                                }
                                Spacer(minLength: 0)
                            }.font(.footnote)
                            if available {
                                Text(estimate.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? libraryL("estimateUnknown"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if !selection.undoIDs.isEmpty {
                            Button(libraryL("undo")) { changeCollection(selection.undoIDs.sorted(), collected: true) }.disabled(action.busy)
                                .font(.footnote.weight(.semibold))
                        }
                    }
                }.nativeCardListRow()
            }
            if !failures.isEmpty {
                ForEach(failures.keys.sorted(), id: \.self) { id in
                    NativeCard {
                        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
                            Text(libraryL("partialFailures")).font(.subheadline.weight(.semibold))
                            Text("#\(id)").font(.caption).foregroundStyle(.secondary)
                            if let failure = failures[id] { NativeFailureView(failure: failure) }
                        }
                    }.nativeCardListRow()
                }
            }
            if !awaitingSnapshot && visible.isEmpty && snapshot.value.array != nil && snapshot.failure == nil {
                NativeEmptyView(libraryL(!query.isEmpty ? "emptySearch" : filter != "all" ? "emptyFilter" : "empty"))
            }
            ForEach(visible.compactMap(LibraryIdentifiedRow.init)) { item in
                bookmarkRow(item)
            }
        }
        .nativeCardListStyle()
        .nativeHomeBar {
            NativeSearchBar(text: $query, prompt: libraryL("search")) {
                NativeChromeMenu(title: filterTitle) {
                    Button { filter = "all" } label: {
                        if filter == "all" { Label("\(libraryL("all")) · \(rows.count)", systemImage: "checkmark") }
                        else { Text("\(libraryL("all")) · \(rows.count)") }
                    }
                    if available {
                        Button { filter = "downloaded" } label: {
                            if filter == "downloaded" { Label("\(libraryL("downloaded")) · \(filterCount("downloaded"))", systemImage: "checkmark") }
                            else { Text("\(libraryL("downloaded")) · \(filterCount("downloaded"))") }
                        }
                        Button { filter = "new" } label: {
                            if filter == "new" { Label("\(libraryL("newReplies")) · \(filterCount("new"))", systemImage: "checkmark") }
                            else { Text("\(libraryL("newReplies")) · \(filterCount("new"))") }
                        }
                    }
                }
                NativeChromeMenu(title: sortTitle) {
                    Button { sort = "site" } label: {
                        if sort == "site" { Label(libraryL("siteOrder"), systemImage: "checkmark") }
                        else { Text(libraryL("siteOrder")) }
                    }
                    Button { sort = "replies" } label: {
                        if sort == "replies" { Label(libraryL("replies"), systemImage: "checkmark") }
                        else { Text(libraryL("replies")) }
                    }
                    Button { sort = "pending" } label: {
                        if sort == "pending" { Label(libraryL("pendingFirst"), systemImage: "checkmark") }
                        else { Text(libraryL("pendingFirst")) }
                    }
                }
            }
            .padding(.vertical, NativeUI.Gap.tight)
        }
        .nativePageCanvas()
        .navigationTitle(libraryL("bookmarks"))
        .nativeHomeChrome()
        .nativeRefreshable(generation: app.generation, failure: { snapshot.failure != nil }, completion: { refreshSucceeded }) {
            refreshSucceeded = false
            refreshSucceeded = await refresh()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(selecting ? libraryL("done") : libraryL("select")) {
                        selecting.toggle(); if !selecting { selection.selected.removeAll() }
                    }
                    if available { Button(libraryL("offlineManage")) { app.open("OfflineManagement") } }
                    Button(libraryL("refresh")) { action.run { await refresh() } }.disabled(action.busy || refreshRead.isLoading)
                } label: { Image(systemName: "ellipsis").accessibilityLabel(Text(libraryL("manage"))) }
            }
        }
        .confirmationDialog(libraryL("deleteConfirm"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(libraryL("delete"), role: .destructive) { changeCollection(selectedIDs, collected: false) }
        }
        .task(id: "\(app.generation)-\(watchAttempt)") {
            let generation = app.generation
            selection = LibrarySelection(); failures = [:]; truncated = false
            initialRefreshPending = true
            // Explicit disk snapshot first; observing the same SSOT then triggers remote refresh.
            await snapshot.load(app, "bookmarks.snapshot")
            do {
                var first = true
                for try await value in app.transport.observe("bookmarks.snapshot", [:]) {
                    try Task.checkCancellation()
                    guard generation == app.generation else { return }
                    snapshot.value = value
                    if value == .null { selection = LibrarySelection(); failures = [:] }
                    if first {
                        first = false
                        if action.busy { initialRefreshPending = false }
                        action.run { await refresh() }
                    }
                }
            } catch is CancellationError { }
            catch let error as NativeFailure { if !Task.isCancelled, generation == app.generation { snapshot.failure = error } }
            catch { if !Task.isCancelled, generation == app.generation { snapshot.failure = NativeFailure(code: "INTERNAL", message: "") } }
        }
        .task(id: app.generation) { await offline.observe(app, "offline.observe") }
        .onChange(of: selection.selected) { _, _ in estimate = nil }
        .onChange(of: available) { _, value in if !value { filter = "all" } }
        .onDisappear { refreshRead.cancel(); action.cancel() }
    }

    private func toggle(_ id: Int64) {
        if selection.selected.contains(id) { selection.selected.remove(id) }
        else { selection.selected.insert(id) }
    }
    private func bookmarkRow(_ item: LibraryIdentifiedRow) -> some View {
        NativeCard {
            bookmarkContent(item)
        }
        .onLongPressGesture { selecting = true; toggle(item.id) }
        .swipeActions {
            Button(libraryL("delete"), role: .destructive) {
                selection.selected = [item.id]; confirmDelete = true
            }
            if available { Button(libraryL("download")) { download([item.id]) }.tint(NativeUI.accent) }
        }
        .nativeCardListRow()
    }
    @ViewBuilder private func bookmarkContent(_ item: LibraryIdentifiedRow) -> some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.item) {
            Button {
                if selecting { toggle(item.id); return }
                guard let arguments = LibraryRows.threadArguments(item.value) else { return }
                app.open("PostDetail", arguments)
            } label: {
                HStack(alignment: .top, spacing: NativeUI.Gap.item) {
                    if selecting {
                        Image(systemName: selection.selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selection.selected.contains(item.id) ? NativeUI.accent : NativeUI.secondary)
                            .font(.title3)
                            .accessibilityHidden(true)
                    }
                    LibraryPostRow(row: item.value)
                }
            }.buttonStyle(.plain)
            if let state = LibraryRows.state(item.id, offline: offline.value) {
                offlineState(state, id: item.id)
            }
            if let failure = failures[item.id] { NativeFailureView(failure: failure) }
        }
    }
    private func filterCount(_ value: String) -> Int {
        LibraryRows.visible(rows, offline: offline.value, query: "", filter: value, sort: "site").count
    }

    @ViewBuilder private func offlineState(_ state: JSONValue, id: Int64) -> some View {
        let name = state["state"]?.string ?? "NotDownloaded"
        Text(libraryL("offline." + name)).font(.caption)
        if name == "Downloading" {
            if case .number(let progress) = state["progress"] { ProgressView(value: progress) }
            else if let progress = state["progress"]?.int { ProgressView(value: Double(progress)) }
            else { ProgressView() }
            Button(libraryL("cancel")) { action.run { offline.value = try await app.request("offline.cancel", ["postId": .integer(id)]) } }
        }
        if let bytes = state["bytes"]?.int { Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)).font(.caption) }
        if let behind = state["behindReplies"]?.int { Text("\(libraryL("newReplies")): \(behind)").font(.caption) }
        if let reason = state["reason"]?.string { Text(libraryL("offline." + reason)).font(.caption).foregroundStyle(.secondary) }
    }

    private func download(_ ids: [Int64]) {
        guard !ids.isEmpty else { return }
        action.run { offline.value = try await app.request("offline.download", ["postIds": .array(ids.map(JSONValue.integer))]) }
    }
    @discardableResult private func refresh() async -> Bool {
        let generation = app.generation
        defer { if generation == app.generation && !Task.isCancelled { initialRefreshPending = false } }
        return await refreshRead.run(key: String(generation), current: { app.generation == generation }, request: {
            try await app.request("bookmarks.refresh")
        }, publish: { result in
            truncated = result["truncated"]?.bool == true
            snapshot.value = result["items"] ?? .null
            snapshot.failure = nil
        }, fail: { snapshot.failure = $0 })
    }
    private func changeCollection(_ ids: [Int64], collected: Bool) {
        action.run {
            _ = try await LibraryOperations.collect(ids, collected: collected, progress: { result in
                failures = result.failures
                if collected { selection.undoIDs.subtract(result.succeeded) }
                else { selection.completeRemoval(succeeded: result.succeeded, failed: Set(result.failures.keys)) }
            }, request: app.request)
            // Read the authoritative persisted collection even when some mutations failed.
            snapshot.value = try await app.request("bookmarks.snapshot")
        }
    }
}

struct LibraryIdentifiedRow: Identifiable {
    let id: Int64
    let value: JSONValue
    init?(_ value: JSONValue) {
        guard let id = value["postId"]?.int, id > 0 else { return nil }
        self.id = id; self.value = value
    }
}

struct LibraryOfflineManagementScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var snapshot = NativeStore()
    @StateObject private var offline = NativeStore()
    @StateObject private var capabilities = NativeStore()
    @StateObject private var action = LibraryAction()
    @State private var confirmClear = false
    private var rows: [JSONValue] { snapshot.value.array ?? [] }
    private var available: Bool { offline.value["isAvailable"]?.bool == true }

    var body: some View {
        List {
            nativeCommandStatus(busy: action.busy, failure: action.failure, notice: action.notice)
            offlineSection
        }
        .nativePageCanvas()
        .navigationTitle(libraryL("offline"))
        .task(id: app.generation) {
            await snapshot.load(app, "bookmarks.snapshot")
            await capabilities.load(app, "settings.capabilities")
        }
        .task(id: app.generation) { await offline.observe(app, "offline.observe") }
        .confirmationDialog(libraryL("clearOfflineConfirm"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(libraryL("clear"), role: .destructive) {
                action.run { offline.value = try await app.request("offline.clear") }
            }
        }
        .onDisappear { action.cancel() }
    }

    private var offlineSection: some View {
        Section(libraryL("offline")) {
            if let failure = offline.failure { NativeFailureView(failure: failure) }
            if offline.showsInitialPlaceholder {
                ForEach(0..<7, id: \.self) { _ in
                    HStack { NativeSkeletonBar(width: 100); Spacer(); NativeSkeletonBar(width: 50) }
                }
            }
            if available {
                ForEach(["posts", "textBytes", "imageBytes", "freeBytes", "totalBytes"], id: \.self) { key in
                    LibraryField(label: key, value: offline.value["usage"]?[key])
                }
                ForEach(["wifiOnly", "autoSyncReplies"], id: \.self) { key in
                    Toggle(libraryL(key), isOn: Binding(get: { offline.value["settings"]?[key]?.bool == true }, set: { value in
                        action.run { offline.value = try await app.request("offline.settings", [key: .bool(value)]) }
                    })).disabled(action.busy)
                }
                if capabilities.value["offlineImageReading"]?.bool == true {
                    Toggle(libraryL("includeImages"), isOn: Binding(get: { offline.value["settings"]?["includeImages"]?.bool == true }, set: { value in
                        action.run { offline.value = try await app.request("offline.settings", ["includeImages": .bool(value)]) }
                    })).disabled(action.busy)
                } else { Text(libraryL("offlineImagesUnavailable")).font(.footnote) }
                Picker(libraryL("retentionDays"), selection: Binding(get: { offline.value["settings"]?["retentionDays"]?.int ?? 0 }, set: { value in
                    action.run { offline.value = try await app.request("offline.settings", ["retentionDays": .integer(value)]) }
                })) {
                    ForEach([Int64(7), 30, 90, 0], id: \.self) { day in Text(day == 0 ? libraryL("forever") : String(day)).tag(day) }
                }.disabled(action.busy)
                Button(libraryL("downloadPending")) {
                    download(rows.compactMap { row in
                        guard let id = row["postId"]?.int else { return nil }
                        let state = LibraryRows.state(id, offline: offline.value)?["state"]?.string ?? "NotDownloaded"
                        return ["NotDownloaded", "Failed"].contains(state) ? id : nil
                    })
                }.disabled(action.busy)
                Button(libraryL("clearOffline"), role: .destructive) { confirmClear = true }.disabled(action.busy)
            } else if offline.value != .null && offline.failure == nil { Text(libraryL("offlineUnavailable")) }
        }
    }

    private func download(_ ids: [Int64]) {
        guard !ids.isEmpty else { return }
        action.run { offline.value = try await app.request("offline.download", ["postIds": .array(ids.map(JSONValue.integer))]) }
    }
}

struct LibraryHistoryScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var store = NativeStore()
    @StateObject private var settings = NativeStore()
    @StateObject private var action = LibraryAction()
    @State private var undo = LibraryHistoryUndo()
    @State private var removing: Int64?
    @State private var clear = false
    @State private var attempt = 0
    @State private var managing = false
    @State private var query = ""
    @State private var refreshSucceeded = false
    private var groups: [(Int, [JSONValue])] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let rows = (store.value.array ?? []).filter { row in
            needle.isEmpty || ["title", "authorName"].contains { row[$0]?.string?.localizedCaseInsensitiveContains(needle) == true }
        }
        let grouped = Dictionary(grouping: rows) { LibraryRows.historyBucket($0) }
        return grouped.keys.sorted().map { ($0, (grouped[$0] ?? []).sorted { ($0["lastReadAtMillis"]?.int ?? 0) > ($1["lastReadAtMillis"]?.int ?? 0) }) }
    }
    var body: some View {
        List {
            if store.showsInitialPlaceholder {
                LibraryPostPlaceholders(grouped: true)
            } else if let failure = store.failure {
                NativeFailureView(failure: failure) { attempt += 1 }
            }
            nativeCommandStatus(busy: action.busy, failure: action.failure, notice: action.notice)
            if undo.latest != nil {
                NativeCard(verticalPadding: NativeUI.Gap.tight) {
                    Button(libraryL("undo")) {
                        action.run {
                            store.value = try await undo.restore(request: app.request)
                        }
                    }.disabled(action.busy)
                }.nativeCardListRow()
            }
            if groups.isEmpty && store.value.array != nil && store.failure == nil {
                NativeEmptyView(libraryL(query.isEmpty ? "empty" : "emptySearch"))
            }
            ForEach(groups, id: \.0) { day, entries in
                Text(libraryL(["today", "yesterday", "week", "earlier"][day]))
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group)
                    .padding(.top, NativeUI.Gap.item)
                    .nativeCardListRow()
                ForEach(entries.compactMap(LibraryIdentifiedRow.init)) { item in
                    Button {
                        guard let arguments = LibraryRows.threadArguments(item.value) else { return }
                        app.open("PostDetail", arguments)
                    } label: {
                        NativeCard { LibraryPostRow(row: item.value, showsReadTime: true) }
                    }.buttonStyle(NativeCardPressStyle())
                    .swipeActions {
                        Button(libraryL("delete"), role: .destructive) { removing = item.id }
                    }
                    .nativeCardListRow()
                }
            }
        }
        .nativeCardListStyle()
        .nativeHomeBar {
            NativeSearchBar(text: $query, prompt: libraryL("search"))
                .padding(.vertical, NativeUI.Gap.tight)
        }
        .nativePageCanvas()
        .navigationTitle(libraryL("history"))
        .nativeHomeChrome()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(libraryL("retention")) { managing = true }
                    Button(libraryL("clearHistory"), role: .destructive) { clear = true }.disabled(action.busy)
                } label: { Image(systemName: "ellipsis").accessibilityLabel(Text(libraryL("manage"))) }
            }
        }
        .sheet(isPresented: $managing) {
            NavigationStack { NativeCardForm {
            Section {
                if let failure = settings.failure { NativeFailureView(failure: failure) }
                LabeledContent(libraryL("historyLimit")) {
                    if settings.showsInitialPlaceholder {
                        NativeSkeletonBar(width: 64)
                    } else if settings.value != .null {
                        Picker(libraryL("historyLimit"), selection: Binding(get: { settings.value["readHistoryLimit"]?.int ?? 300 }, set: { value in
                            action.run { settings.value = try await app.request("settings.set", ["key": .string("readHistoryLimit"), "value": .integer(value)]) }
                        })) {
                            ForEach(historyLimits, id: \.self) { value in Text(value == Int64(Int32.max) ? libraryL("forever") : String(value)).tag(value) }
                        }.labelsHidden()
                    }
                }.disabled(action.busy || settings.value == .null)
            }
            nativeCommandStatus(busy: action.busy, failure: action.failure, notice: action.notice)
            }.navigationTitle(libraryL("retention"))
                .toolbar { Button(libraryL("done")) { managing = false }.disabled(action.busy) }
            }.interactiveDismissDisabled(action.busy)
        }
        .task(id: "\(app.generation)-\(attempt)") { undo.reset(); await store.observe(app, "history.list") }
        .task(id: app.generation) { await settings.load(app, "settings.get") }
        .nativeRefreshable(generation: app.generation, failure: { store.failure != nil }, completion: { refreshSucceeded }) {
            refreshSucceeded = false
            refreshSucceeded = await libraryRead(store, app, "history.list")
        }
        .confirmationDialog(libraryL("deleteConfirm"), isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
            Button(libraryL("delete"), role: .destructive) {
                guard let id = removing else { return }; removing = nil
                action.run {
                    let result = try await app.request("history.remove", ["postId": .integer(id), "confirmed": .bool(true)])
                    try undo.record(result)
                    store.value = try await app.request("history.list")
                }
            }
        }
        .confirmationDialog(libraryL("clearHistoryConfirm"), isPresented: $clear, titleVisibility: .visible) {
            Button(libraryL("clear"), role: .destructive) {
                action.run {
                    _ = try await app.request("history.clear", ["confirmed": .bool(true)])
                    undo.reset(); store.value = try await app.request("history.list")
                }
            }
        }
        .onChange(of: store.value) { _, value in if value == .null { undo.reset() } }
        .onDisappear { action.cancel() }
    }
    private var historyLimits: [Int64] { Array(Set([Int64(100), 300, 1000, Int64(Int32.max)] + [settings.value["readHistoryLimit"]?.int].compactMap { $0 })).sorted() }
}

struct LibraryTrackedScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var store = NativeStore()
    @StateObject private var action = LibraryAction()
    @State private var removing: Int64?
    @State private var attempt = 0
    var body: some View {
        List {
            if store.showsInitialPlaceholder {
                LibraryPostPlaceholders()
            } else if let failure = store.failure {
                NativeFailureView(failure: failure) { attempt += 1 }
            }
            nativeCommandStatus(busy: action.busy, failure: action.failure, notice: action.notice)
            if store.value.array?.isEmpty == true && store.failure == nil { NativeEmptyView(libraryL("empty")) }
            ForEach((store.value.array ?? []).compactMap(LibraryIdentifiedRow.init)) { item in
                Button {
                    guard let arguments = LibraryRows.threadArguments(item.value) else { return }
                    app.open("PostDetail", arguments)
                } label: {
                    NativeCard { LibraryPostRow(row: item.value, countKey: "lastKnownCount") }
                }.buttonStyle(NativeCardPressStyle())
                .swipeActions {
                    Button(libraryL("untrack"), role: .destructive) { removing = item.id }
                }
                .nativeCardListRow()
            }
        }
        .nativeCardListStyle()
        .navigationTitle(libraryL("tracked"))
        .nativeHomeChrome()
        .task(id: "\(app.generation)-\(attempt)") { await store.observe(app, "tracked.observe") }
        .confirmationDialog(libraryL("untrack"), isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button(libraryL("untrack"), role: .destructive) {
                guard let id = removing else { return }; removing = nil
                action.run { store.value = try await app.request("tracked.remove", ["postId": .integer(id)]) }
            }
        }
        .onDisappear { action.cancel() }
    }
}
