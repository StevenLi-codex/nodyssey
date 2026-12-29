import SwiftUI
import NodysseyNativeCore

/// Preview never silently casts votes. The marker expands a real, read-only server snapshot.
struct EditorRichPreview: View {
    @EnvironmentObject private var app: NativeAppModel
    let nodes: [NativeRichNode]
    @State private var vote: EditorPreviewVote?
    var body: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.group) {
            NativeRichTextView(nodes: nodes, actions: editorRichActions(app, onVote: { vote = EditorPreviewVote(id: $0) }))
            if let vote {
                Divider()
                EditorPollSnapshot(id: vote.id, onClose: {
                    if self.vote?.id == vote.id { self.vote = nil }
                }).id(vote.id)
            }
        }
        .onChange(of: app.generation) { _ in vote = nil }
    }
}
private struct EditorPreviewVote: Identifiable { let id: Int64 }
private struct EditorPollSnapshot: View {
    @EnvironmentObject private var app: NativeAppModel
    let id: Int64
    let onClose: () -> Void
    @StateObject private var store = NativeStore()
    @State private var retry = 0
    var body: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.group) {
            HStack {
                Text(EL("vote")).font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Button(EL("close"), action: onClose)
            }
            if store.isLoading { ProgressView() }
            if let failure = store.failure { NativeFailureView(failure: failure, retry: { retry += 1 }) }
            if let title = store.value["title"]?.string { Text(title).font(.headline) }
            ForEach(Array((store.value["items"]?.array ?? []).enumerated()), id: \.offset) { _, item in
                HStack {
                    Text(item["text"]?.string ?? "")
                    Spacer()
                    if let count = item["count"]?.int { Text(String(count)) }
                    if item["voted"]?.bool == true { Image(systemName: "checkmark") }
                }
            }
        }
        .task(id: "\(id):\(app.generation):\(retry)") { await store.load(app, "vote.get", ["voteId": .integer(id)]) }
    }
}
