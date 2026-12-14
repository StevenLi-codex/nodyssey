import SwiftUI
import NodysseyNativeCore
#if canImport(UIKit)
import UIKit
#endif

/// The thread owns the draft. Only auxiliary panels are presented; the input stays
/// mounted in the thread's single bottom inset through blur and preview transitions.
struct EditorThreadReplyPresentation: ViewModifier {
    @ObservedObject var owner: EditorReplyLifetime
    let covered: Bool
    let onPublished: (JSONValue) -> Void
    var onOpen: () -> Void = {}
    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !covered {
                    if let model = owner.model {
                        EditorInlineReply(model: model, owner: owner, onPublished: onPublished)
                    } else {
                        Button(action: onOpen) {
                            EditorReplyBar(empty: true, loading: false) {
                                EditorReplyIcon("plus.circle")
                                EditorReplyIcon("face.smiling")
                            } field: {
                                Color.clear.frame(height: 44)
                            } send: {
                                // Match the plain button's disabled dimming without nesting buttons.
                                EditorReplyIcon("arrow.up.circle.fill").disabled(true).opacity(0.5)
                            }
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(EL("reply"))
                    }
                }
            }
            #if os(iOS)
            .fullScreenCover(isPresented: previewVisible, onDismiss: finishPreview) { preview }
            #else
            .sheet(isPresented: previewVisible, onDismiss: finishPreview) { preview }
            #endif
            .onChange(of: covered) { value in
                if value {
                    owner.model?.setReplyInputMode(.hidden)
                    if let model = owner.model { Task { do { try await model.flush() } catch { model.report(error) } } }
                }
            }
    }
    private var previewVisible: Binding<Bool> {
        Binding(get: { owner.previewVisible && !covered }, set: { if !$0 && !covered { finishPreview() } })
    }
    @ViewBuilder private var preview: some View {
        if let model = owner.model { EditorReplyPreview(model: model, close: finishPreview) }
    }
    private func finishPreview() {
        if !covered { owner.previewVisible = false; owner.model?.previewing = false; owner.model?.preview = nil }
    }
}

private struct EditorReplyPreview: View {
    @ObservedObject var model: EditorViewModel
    let close: () -> Void
    var body: some View {
        NavigationStack {
            ScrollView {
                if let nodes = model.preview { EditorRichPreview(nodes: nodes).padding() }
                else if let failure = model.failure { NativeFailureView(failure: failure) }
                else { ProgressView().padding() }
            }
            .navigationTitle(EL("preview"))
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(EL("edit"), action: close).frame(minWidth: 44, minHeight: 44) } }
        }
    }
}

// Proportions inspired by iNod ThreadActionBar (MIT, Copyright (c) 2026 chentyke).
// Keep keyboard travel in the system inset transaction, independent of draft loading.
private struct EditorReplyBar<Actions: View, Field: View, Send: View>: View {
    @EnvironmentObject private var app: NativeAppModel
    let empty: Bool
    let loading: Bool
    @ViewBuilder let actions: () -> Actions
    @ViewBuilder let field: () -> Field
    @ViewBuilder let send: () -> Send

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            actions()
            field().frame(maxWidth: .infinity, minHeight: 44)
                .overlay(alignment: .leading) {
                    if empty {
                        Text(EL("reply")).font(.body).foregroundStyle(.secondary).lineLimit(1)
                            .padding(.leading, 9).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
            if loading { ProgressView().frame(width: 44, height: 44) }
            else { send() }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
        .background { NativeGlassSurface(opaque: app.settings.nativeBool("einkMode") == true, role: .reply) }
        .padding(.horizontal, 12).padding(.vertical, 4)
    }
}

private struct EditorReplyIcon: View {
    @Environment(\.isEnabled) private var enabled
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View {
        Image(systemName: name).font(.title2)
            .foregroundStyle(enabled ? Color.accentColor : Color.secondary)
            .frame(width: 44, height: 44).contentShape(Rectangle())
    }
}

private struct EditorInlineReply: View {
    @EnvironmentObject private var app: NativeAppModel
    @ObservedObject var model: EditorViewModel
    @ObservedObject var owner: EditorReplyLifetime
    let onPublished: (JSONValue) -> Void
    @State private var panel: EditorPanel?
    @State private var photos = false
    @State private var tools = false
    @State private var expanded = false
    private var session: EditorSession { model.session }
    private var canPublish: Bool {
        model.ready && !session.busy && !session.accepted && session.pendingRestore == nil && model.attachments.isEmpty && !session.body.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    var body: some View {
        VStack(spacing: 0) {

            if session.replyContext["replyToFloor"]?.int != nil {
                HStack(spacing: NativeUI.Gap.item) {
                    VStack(alignment: .leading, spacing: NativeUI.Gap.micro) {
                        Text("@" + (session.replyContext["replyToAuthor"]?.string ?? "")).font(.caption.weight(.medium))
                        Text(session.replyContext["replyToText"]?.string ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    Button { model.clearReplyTarget() } label: { Image(systemName: "xmark.circle").frame(minWidth: 44, minHeight: 44) }
                        .accessibilityLabel(EL("removeQuote"))
                }.padding(.horizontal, 16)
            }
            if session.pendingRestore != nil {
                HStack {
                    Text(EL("draftFound")).font(.caption)
                    Button(EL("restore")) { model.focus.handoff { if let draft = session.pendingRestore { session.restore(draft) } } }
                    Button(EL("keepCurrent")) { model.focus.handoff { session.keepCurrent() } }
                }.frame(minHeight: 44).padding(.horizontal, 16)
            }
            if !model.ready {
                if let failure = model.failure {
                    NativeFailureView(failure: failure, retry: {
                        if case .reply(let postID) = session.mode { Task { await owner.open(postID: postID, transport: app.transport, generation: app.generation) } }
                    })
                }
            }
            EditorReplyBar(empty: session.body.text.isEmpty, loading: !model.ready && model.failure == nil) {
                Menu {
                    Button(EL("IMAGE")) { model.setReplyInputMode(.hidden); photos = true }
                    Button(EL("preview")) { model.setReplyInputMode(.hidden); owner.previewVisible = true; Task { await model.showPreview() } }
                        .disabled(!model.ready || session.busy)
                    Button(EL(expanded ? "collapse" : "expand")) { expanded.toggle() }
                    Button(EL("toolbar")) { tools.toggle() }
                    Button(EL("close")) { close() }
                } label: { EditorReplyIcon("plus.circle") }
                .menuIndicator(.hidden)
                .accessibilityLabel(EL("IMAGE"))
                Button { model.toggleReplyInput() } label: { EditorReplyIcon(model.replyInputMode == .emoji ? "keyboard" : "face.smiling") }
                    .accessibilityLabel(EL(model.replyInputMode == .emoji ? "keyboard" : "EMOJI"))
            } field: {
                MarkedTextEditor(buffer: Binding(get: { session.body }, set: session.changeBody), focus: model.focus,
                                 accessibilityLabel: EL("body"), autofocus: model.ready && owner.initialFocusAllowed,
                                 maximumVisibleLines: expanded ? 8 : 4,
                                 replyInputContent: replyInputContent,
                                 onReplyInputMode: { [weak model] mode in model?.observedReplyInputMode(mode) })
                    .fixedSize(horizontal: false, vertical: true)
                    .simultaneousGesture(TapGesture().onEnded { model.setReplyInputMode(.keyboard); owner.visible = true })
            } send: {
                Button {
                    model.focus.handoff { Task { if let result = await owner.publish() { onPublished(result) } } }
                } label: {
                    if session.busy { ProgressView().frame(width: 44, height: 44) }
                    else { EditorReplyIcon("arrow.up.circle.fill") }
                }
                    .accessibilityLabel(EL("publishReply")).disabled(!canPublish)
            }
            if tools {
                EditorToolbar(model: model, onPanel: { selected in
                    if selected == .stickers { model.toggleReplyInput() }
                    else { model.setReplyInputMode(.hidden); panel = selected }
                }, onPhotos: { model.setReplyInputMode(.hidden); photos = true }, compact: true)
            }
            attachments
            if let failure = model.failure, model.ready { NativeFailureView(failure: failure) }
        }
        .background {
            if tools || !model.attachments.isEmpty || session.pendingRestore != nil ||
                session.replyContext["replyToFloor"]?.int != nil || model.failure != nil {
                Rectangle().fill(.background)
            }
        }
        .disabled(owner.closing || app.departureRunning || session.busy)
        .sheet(item: $panel) { panel in NavigationStack { EditorPanelView(panel: panel, model: model) } }
        .sheet(isPresented: $photos) { EditorPhotoPicker(model: model) }
        .onDisappear { model.setReplyInputMode(.hidden) }
    }
    private var replyInputContent: AnyView {
        let app = app
        return AnyView(NativeStickerPicker(onSelect: { [weak model] text in
            model?.insert(text, preservingInput: true)
        }, compactKeyboard: true, onManage: { [weak model] in
            model?.setReplyInputMode(.hidden)
            app.open("StickerManage")
        }).environmentObject(app))
    }
    private func close() {
        if model.replyInputMode == .emoji { model.setReplyInputMode(.hidden); return }
        model.setReplyInputMode(.hidden); Task { await owner.hide() }
    }
    @ViewBuilder private var attachments: some View {
        if !model.attachments.isEmpty {
            ScrollView(.horizontal) {
                HStack {
                    ForEach(model.attachments) { item in
                        VStack(alignment: .leading) {
                            Text(item.name).font(.caption).lineLimit(1)
                            editorAttachmentActions(item, model: model)
                        }.frame(maxWidth: 180).buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}
