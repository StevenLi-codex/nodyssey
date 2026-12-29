import SwiftUI
import NodysseyNativeCore

struct EditorMessageThread: View {
    @EnvironmentObject private var app: NativeAppModel
    let uid: Int64
    @ObservedObject var model: EditorViewModel
    @StateObject private var store = NativeStore()
    @State private var retry = 0
    @State private var reading = false
    @Environment(\.colorScheme) private var colorScheme
    private var messages: [JSONValue] { store.value["messages"]?.array ?? [] }
    private var peerName: String { store.value["userName"]?.string ?? String(uid) }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let failure = store.failure { NativeFailureView(failure: failure, retry: { retry += 1 }) }
            Group {
                if store.showsInitialPlaceholder {
                    EditorMessageSkeleton()
                } else if store.hasValue, store.failure == nil, store.value["messages"]?.array?.isEmpty == true {
                    NativeEmptyView("messages_empty")
                } else {
                    EditorMessageHistory(scope: .init(generation: app.generation, uid: uid),
                                         messages: messages, peer: peerName, quote: model.quote)
                        .id(EditorMessageFollowState.Scope(generation: app.generation, uid: uid))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ChatPalette.canvas(colorScheme))
        }
        .task(id: "\(app.generation):\(uid):\(retry)") { await store.observe(app, "messages.thread", ["uid": .integer(uid)]) }
    }

    /// Peer identity and the two thread actions read as one conversation header
    /// instead of a row of equal-weight text buttons.
    private var header: some View {
        HStack(spacing: NativeUI.Gap.row) {
            Button { app.open("UserSpace", ["uid": .integer(uid)]) } label: {
                HStack(spacing: NativeUI.Gap.item) {
                    ChatAvatar(name: peerName, size: 26)
                    Text(peerName).font(.subheadline.weight(.semibold)).lineLimit(1)
                }
            }.buttonStyle(.plain)
            Spacer(minLength: 0)
            Button {
                Task {
                    do { _ = try await app.request("messages.refresh"); retry += 1 }
                    catch { model.report(error) }
                }
            } label: {
                Image(systemName: "arrow.clockwise").frame(minWidth: 44, minHeight: 44)
            }.accessibilityLabel(Text(EL("refresh")))
            Button {
                guard let ids = store.value["unreadIds"]?.array, !ids.isEmpty else { return }
                reading = true
                Task {
                    defer { reading = false }
                    do {
                        _ = try await app.request("messages.read", ["messageIds": .array(ids)])
                        // Mutation invalidates observer. Re-read exact authoritative thread too.
                        let value = try await app.request("messages.thread", ["uid": .integer(uid)])
                        store.value = value
                    } catch { model.report(error) }
                }
            } label: {
                Image(systemName: "checkmark.circle").frame(minWidth: 44, minHeight: 44)
            }
            .disabled(reading || (store.value["unreadIds"]?.array ?? []).isEmpty)
            .accessibilityLabel(Text(EL("markRead")))
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

private struct EditorMessageGeometry: Equatable, Sendable {
    let observation: UUID
    let sample: EditorMessageFollowState.Sample
}

/// One row's presentation, derived once so grouping cannot disagree with the bubble.
private struct EditorMessageItem: Identifiable {
    let value: JSONValue
    let mine: Bool
    /// Last bubble of one sender's run: carries the tail, incoming avatar and time.
    let runEnd: Bool
    let startsRun: Bool
    let dayLabel: Date?
    let clock: Date?
    var id: String? { value["id"]?.string }
}

// MessageBubble layout and tint: iNod, MIT © 2026 chentyke.
private enum ChatPalette {
    static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(.sRGB, white: 0.07) : Color(.sRGB, red: 0.949, green: 0.949, blue: 0.973)
    }
    static func incoming(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(.sRGB, white: 0.14) : .white
    }
    static func dayPill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(.sRGB, white: 0.16) : Color(.sRGB, red: 0.894, green: 0.910, blue: 0.945)
    }
}

private struct EditorMessageSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { viewport in
            VStack(spacing: NativeUI.Gap.group) {
                ForEach(0..<4) { index in
                    let mine = index % 2 == 1
                    HStack(alignment: .bottom, spacing: NativeUI.Gap.item) {
                        if mine { Spacer(minLength: 0) }
                        else { NativeSkeletonBar(width: 28, height: 28).clipShape(Circle()) }
                        NativeSkeletonBar(width: min(260, viewport.size.width * (mine ? 0.36 : 0.52)))
                            .padding(NativeUI.Gap.group)
                            .background(ChatPalette.incoming(colorScheme), in: ChatBubbleShape(mine: mine))
                        if !mine { Spacer(minLength: 0) }
                    }
                }
            }
            .padding(.horizontal, NativeUI.Gap.section)
            .padding(.vertical, 10)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

private struct EditorMessageHistory: View {
    @Environment(\.colorScheme) private var colorScheme
    let scope: EditorMessageFollowState.Scope
    let messages: [JSONValue]
    let peer: String
    let quote: (String) -> Void
    @StateObject private var follow = EditorMessageFollowObservation()
    #if os(iOS)
    @State private var position = ScrollPosition()
    #endif
    private var observation: UUID { follow.observation }
    private var lastID: String? { messages.last?["id"]?.string }

    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone

    private var items: [EditorMessageItem] {
        var local = calendar
        local.timeZone = timeZone
        let times = messages.map { MessageTime(milliseconds: $0["sentAtMillis"]?.int, text: $0["sentAtText"]?.string, calendar: local) }
        return messages.indices.map { index in
            let value = messages[index]
            let mine = value["isMine"]?.bool == true
            let day = times[index]?.day
            func belongsToRun(_ neighbor: Int) -> Bool {
                guard messages.indices.contains(neighbor) else { return false }
                let other = messages[neighbor]
                return (other["isMine"]?.bool == true) == mine &&
                    times[neighbor]?.day == day
            }
            let previousDay = index > 0 ? times[index - 1]?.day : nil
            return EditorMessageItem(value: value, mine: mine, runEnd: !belongsToRun(index + 1),
                                     startsRun: !belongsToRun(index - 1),
                                     dayLabel: day != previousDay ? day : nil, clock: times[index]?.date)
        }
    }

    var body: some View {
        GeometryReader { viewport in
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: NativeUI.Gap.micro) {
                        ForEach(items) { item in
                            if let day = item.dayLabel {
                                Text(day, style: .date)
                                    .font(.system(size: NativeUI.TypeSize.day, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, NativeUI.Gap.group).padding(.vertical, NativeUI.Gap.tight)
                                    .background(ChatPalette.dayPill(colorScheme), in: Capsule())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                            }
                            if let id = item.id {
                                EditorMessageBubble(value: item.value, mine: item.mine, runEnd: item.runEnd,
                                                    clock: item.clock, peer: peer, maxWidth: min(500, viewport.size.width * 0.74),
                                                    quote: quote)
                                    .padding(.top, item.startsRun && item.dayLabel == nil ? NativeUI.Gap.group : NativeUI.Gap.tight)
                                    .id(id)
                            }
                        }
                    }
                    .padding(.horizontal, NativeUI.Gap.section)
                    .padding(.vertical, 10)
                }
                #if os(iOS)
                .scrollPosition($position)
                .onScrollGeometryChange(for: EditorMessageGeometry.self) { [scope, lastID, observation] geometry in
                    EditorMessageGeometry(observation: observation, sample: .init(scope: scope, lastID: lastID,
                        top: -geometry.visibleRect.minY, height: geometry.contentSize.height, viewport: geometry.visibleRect.height))
                } action: { _, value in
                    if value.sample.scope == scope, follow.update(value.sample, observation: value.observation) {
                        position.scrollTo(edge: .bottom)
                    }
                }
                #endif
                .overlay(alignment: .bottomTrailing) {
                    if follow.presentation != .following, let id = lastID {
                        Button(action: follow.makeReturnAction(
                            targetID: id,
                            scope: scope,
                            observation: observation,
                            scrollTo: { proxy.scrollTo($0, anchor: .bottom) }
                        )) {
                            Label(PCL(follow.presentation == .newMessages ? "newMessagesReturnToLatest" : "returnToLatestMessages"),
                                  systemImage: follow.presentation == .newMessages ? "arrow.down.to.line.circle.fill" : "arrow.down.to.line")
                        }
                        .buttonStyle(.borderedProminent)
                        .padding()
                    }
                }
            }
        }
        .onAppear { follow.activate() }
        .onDisappear { follow.revoke() }
    }
}

/// The sender-side bottom corner is tight, so a run of messages reads as one
/// column without a separate tail view that would clip rich content.
private struct ChatBubbleShape: Shape {
    let mine: Bool
    /// Telegram keeps a run of messages reading as one column and only the last
    /// bubble takes the sender-side tail.
    var tail: Bool = true

    func path(in rect: CGRect) -> Path {
        let big = min(18, rect.height / 2)
        let small = tail ? min(6, rect.height / 2) : big
        let topLeft = big, topRight = big
        let bottomRight = mine ? small : big
        let bottomLeft = mine ? big : small
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + topLeft, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - topRight, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX - topRight, y: rect.minY + topRight), radius: topRight,
                    startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRight))
        path.addArc(center: CGPoint(x: rect.maxX - bottomRight, y: rect.maxY - bottomRight), radius: bottomRight,
                    startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX + bottomLeft, y: rect.maxY))
        path.addArc(center: CGPoint(x: rect.minX + bottomLeft, y: rect.maxY - bottomLeft), radius: bottomLeft,
                    startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + topLeft))
        path.addArc(center: CGPoint(x: rect.minX + topLeft, y: rect.minY + topLeft), radius: topLeft,
                    startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.closeSubpath()
        return path
    }
}

struct ChatAvatar: View {
    let name: String
    var size: CGFloat = 28

    private var initial: String { name.first.map { String($0).uppercased() } ?? "?" }

    var body: some View {
        Circle()
            .fill(NativeUI.accent.opacity(0.18))
            // Scale the monogram with its avatar, independent of body text.
            .overlay(Text(initial).font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(NativeUI.accent))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

private struct EditorMessageBubble: View {
    @EnvironmentObject private var app: NativeAppModel
    let value: JSONValue
    let mine: Bool
    let runEnd: Bool
    let clock: Date?
    let peer: String
    let maxWidth: CGFloat
    let quote: (String) -> Void
    @State private var nodes: [NativeRichNode]?
    @State private var failure: NativeFailure?
    @State private var retry = 0

    private var text: String { value["content"]?.string ?? "" }
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .bottom, spacing: NativeUI.Gap.item) {
            // Telegram only shows a face beside the last bubble of a run; an
            // empty slot keeps the column aligned for the rest.
            if mine {
                Spacer(minLength: 0)
            } else {
                if runEnd { ChatAvatar(name: peer, size: 28) } else { Color.clear.frame(width: 28, height: 1) }
            }
            VStack(alignment: mine ? .trailing : .leading, spacing: NativeUI.Gap.micro) {
                bubble
                    .frame(maxWidth: maxWidth, alignment: mine ? .trailing : .leading)
            }
            if !mine { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
        .task(id: "\(app.generation):\(retry):\(text)") {
            nodes = nil; failure = nil
            guard value["isMarkdown"]?.bool == true, let raw = value["content"]?.string else { return }
            do {
                let json = try await app.request("editor.preview", ["body": .string(raw)])
                let parsed = try JSONDecoder().decode([NativeRichNode].self, from: JSONEncoder().encode(json))
                try Task.checkCancellation()
                nodes = parsed
            } catch is CancellationError { }
            catch { failure = error as? NativeFailure ?? NativeFailure(code: "INVALID_DATA", message: "Message could not be decoded") }
        }
    }

    private var bubble: some View {
        VStack(alignment: .trailing, spacing: NativeUI.Gap.tight) {
            content
            if runEnd, let clock {
                HStack(spacing: NativeUI.Gap.tight) {
                    Text(clock, style: .time)
                    if mine { Image(systemName: "checkmark") }
                }
                .font(.system(size: NativeUI.TypeSize.clock))
                .foregroundStyle(NativeUI.secondary)
            }
        }
        .padding(.horizontal, NativeUI.Gap.group)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background {
            ChatBubbleShape(mine: mine, tail: runEnd)
                .fill(ChatPalette.incoming(colorScheme))
                .overlay {
                    if mine { ChatBubbleShape(mine: true, tail: runEnd).fill(NativeUI.accent.opacity(colorScheme == .dark ? 0.32 : 0.20)) }
                }
        }
        .contentShape(ChatBubbleShape(mine: mine, tail: runEnd))
        .contextMenu { Button(EL("quote")) { quote(text) } }
    }

    @ViewBuilder private var content: some View {
        if value["isMarkdown"]?.bool == true {
            if let nodes { EditorRichPreview(nodes: nodes) }
            else if failure != nil { Text(text).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) }
            else { NativeSkeletonBar(width: min(160, maxWidth * 0.6)) }
        } else {
            Text(text)
                .foregroundStyle(.primary)
                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
    }
}
