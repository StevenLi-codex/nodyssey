import SwiftUI
import NodysseyNativeCore

@MainActor enum NativeContentScreens {
    static func make(destination: NativeDestination) -> AnyView? {
        switch destination.route {
        case "PostList": return AnyView(ContentPostList())
        case "Search": return AnyView(ContentSearch(initialQuery: destination.arguments["query"]?.string))
        case "Notifications": return AnyView(ContentNotifications(initialGroup: destination.arguments["group"]?.string))
        case "PostDetail":
            guard let id = destination.arguments["postId"]?.int, id > 0 else {
                return AnyView(NativeFailureView(failure: NativeFailure(code: "INVALID_ARGUMENT", message: "Invalid post identity")))
            }
            return AnyView(ContentPostDetail(postID: id, initialFloor: destination.arguments["floor"]?.string, initialPage: destination.arguments["page"]?.int, preview: destination.arguments["preview"]))
        case "Poll":
            guard let id = destination.arguments["voteId"]?.int, id > 0 else {
                return AnyView(NativeFailureView(failure: NativeFailure(code: "INVALID_ARGUMENT", message: "Invalid poll identity")))
            }
            return AnyView(ScrollView { ContentPollView(voteID: id, inNavigation: true).padding() }
                .navigationTitle(CT("vote")))
        case "PollVoters":
            guard let itemID = destination.arguments["itemId"]?.int, itemID > 0 else {
                return AnyView(NativeFailureView(failure: NativeFailure(code: "INVALID_ARGUMENT", message: "Invalid poll item")))
            }
            return AnyView(ContentPollVoters(itemID: itemID, pushed: true))
        case "PollReview":
            guard let review = ContentPollReviewSnapshot(arguments: destination.arguments) else {
                return AnyView(NativeFailureView(failure: NativeFailure(code: "INVALID_ARGUMENT", message: "Invalid poll review")))
            }
            return AnyView(ContentPollReviewScreen(review: review))
        default: return nil
        }
    }
}

extension NativeAppModel: ContentCommandContext {}

struct ContentAvatar: View {
    let value: JSONValue
    var size: CGFloat = 40
    var body: some View {
        ZStack {
            Circle().fill(.secondary.opacity(0.10))
            if let url = value.nativeString("avatarUrl"), !url.isEmpty {
                NativeRemoteImage(url: url, aspectFit: true)
            } else {
                Image(systemName: "person.fill").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size).clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Measure the real rows, without navigation, remote avatars or prefetch tasks.
struct NativePostSkeleton: View {
    var search = false
    static let sample: JSONValue = .object([
        "title": .string("——————————————"), "authorName": .string("————"),
        "categoryTitle": .string("———"), "lastActiveText": .string("————"),
        "commentCount": .integer(12), "viewCount": .integer(100),
        "floor": .integer(1), "createdAtText": .string("————"),
        "excerpt": .string("——————————"), "lastReadAtMillis": .integer(0)
    ])
    var body: some View {
        Group {
            if search { ContentSearchPostRow(value: Self.sample, query: "") }
            else { ContentPostRow(value: Self.sample) }
        }
        .redacted(reason: .placeholder).grayscale(1)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ContentPostRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let value: JSONValue
    var openPost: (() -> Void)? = nil
    var openPostAt: ((NativePostTransitionSource) -> Void)? = nil
    var openAuthor: ((Int64) -> Void)? = nil
    var previewItem: ContentPostPreviewItem? = nil
    @State private var cardFrame: CGRect = .zero
    var body: some View {
        let summary = value["summary"] ?? value
        let source = cardFrame.width > 0 && cardFrame.height > 0
            ? NativePostTransitionSource(frame: cardFrame, cornerRadius: NativeUI.Radius.card) : nil
        postAction(source: source) {
            card(summary)
                .background {
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { cardFrame = proxy.frame(in: .global) }
                            .onChange(of: proxy.frame(in: .global)) { _, frame in cardFrame = frame }
                    }
                }
                .padding(.horizontal, NativeFeedLayout.horizontalInset).padding(.vertical, NativeUI.Gap.tight)
                // The shape belongs to the action's label, including its padding.
                .contentShape(Rectangle())
        }
        .overlay(alignment: .topLeading) {
            if summary.nativeBool("isPinned") != true,
               let uid = summary.nativeInt("authorUid"), uid > 0, let openAuthor {
                // Sibling of the post Button, not a Button nested in its label.
                // Match the header's layout so long names cannot cover the board/badges.
                HStack(spacing: NativeUI.Gap.compact) {
                    Button { openAuthor(uid) } label: {
                        author(summary).padding(.top, NativeUI.Gap.item).padding(.bottom, NativeUI.Gap.tight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("native.account.quick_card.title", tableName: "Account"))
                    board(summary).hidden()
                    Spacer(minLength: 0)
                    ContentPostBadges(summary: summary).hidden()
                }
                .font(.caption).foregroundStyle(.secondary)
                .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group).padding(.top, NativeUI.Gap.tight)
            }
        }
    }
    private func card(_ summary: JSONValue) -> some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.compact) {
            if summary.nativeBool("isPinned") == true {
                HStack(spacing: NativeUI.Gap.item) {
                    Image(systemName: "pin.fill").foregroundStyle(.secondary)
                        .accessibilityLabel(Text(String(localized: "content.pinned", table: "Content")))
                    Text(summary.nativeString("title") ?? "")
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").accessibilityHidden(true)
                }.font(.subheadline).frame(minHeight: 44)
            } else {
                HStack(spacing: NativeUI.Gap.compact) {
                    if let uid = summary.nativeInt("authorUid"), uid > 0, openAuthor != nil {
                        author(summary, placeholder: true).hidden()
                    } else { author(summary) }
                    board(summary)
                    Spacer(minLength: 0)
                    ContentPostBadges(summary: summary)
                }.font(.caption).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: NativeUI.Gap.compact) {
                    Text(summary.nativeString("title") ?? "")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(value.nativeBool("isRead") == true ? .secondary : .primary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: NativeUI.Gap.row) { replies(summary); lastReply(summary); Spacer(minLength: 0); views(summary) }
                        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
                            HStack(spacing: NativeUI.Gap.row) { replies(summary); views(summary) }
                            lastReply(summary)
                        }
                    }.font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        }
        .padding(.horizontal, NativeUI.Gap.group).padding(.vertical, summary.nativeBool("isPinned") == true ? 0 : NativeUI.Gap.item)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background { NativeCardSurface().allowsHitTesting(false) }
    }
    @ViewBuilder private func postAction<Label: View>(source: NativePostTransitionSource?,
                                                       @ViewBuilder label: () -> Label) -> some View {
        if let openPost {
            Button {
                if let source, let openPostAt { openPostAt(source) } else { openPost() }
            } label: {
                label().overlay {
                    if let previewItem {
                        ContentPostPreviewInteraction(item: previewItem)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }.buttonStyle(NativeCardPressStyle())
        }
        else { label() }
    }
    private func author(_ summary: JSONValue, placeholder: Bool = false) -> some View {
        HStack(spacing: NativeUI.Gap.tight) {
            if placeholder { Color.clear.frame(width: 20, height: 20) }
            else { ContentAvatar(value: summary, size: 20) }
            Text(summary.nativeString("authorName") ?? "").fontWeight(.semibold)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
        }
    }
    @ViewBuilder private func lastReply(_ summary: JSONValue) -> some View {
        if let time = summary.nativeString("lastActiveText") {
            // This is the last reply's time, not the author's posting time.
            HStack(spacing: NativeUI.Gap.tight) {
                if let name = summary.nativeString("lastCommenterName") { Text(name) }
                Text(time)
            }
        }
    }
    @ViewBuilder private func board(_ summary: JSONValue) -> some View {
        if let category = summary.nativeString("categoryTitle"), !category.isEmpty {
            Text(category).fontWeight(.medium).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder private func replies(_ summary: JSONValue) -> some View {
        if let comments = summary.nativeInt("commentCount") { Label("\(comments)", systemImage: "bubble.right") }
        if let count = value.nativeInt("newCommentCount"), count > 0 { Text("+\(count)").foregroundStyle(.tint) }
    }
    @ViewBuilder private func views(_ summary: JSONValue) -> some View {
        if let views = summary.nativeInt("viewCount") { Label("\(views)", systemImage: "eye") }
    }
}

struct ContentPostBadges: View {
    let summary: JSONValue
    var body: some View {
        if summary.nativeBool("isPinned") == true {
            Image(systemName: "pin.fill").foregroundStyle(.secondary).accessibilityLabel(Text("post_badge_pinned"))
        }
        if summary.nativeBool("isAwarded") == true {
            Image(systemName: "rosette").foregroundStyle(.secondary).accessibilityLabel(Text("post_badge_awarded"))
        }
        if summary.nativeBool("isLocked") == true {
            Image(systemName: "lock.fill").accessibilityLabel(Text(String(localized: "content.locked", table: "Content")))
        }
        if let level = summary.nativeInt("lockLevel"), level > 0 { Label("\(level)", systemImage: "lock.shield") }
    }
}

/// Search is intentionally avatar-free and highlights the submitted literal, not the edit buffer.
struct ContentSearchPostRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let value: JSONValue
    let query: String
    var body: some View {
        let summary = value["summary"] ?? value
        VStack(alignment: .leading, spacing: NativeUI.Gap.compact) {
            Text(contentHighlighted(summary.nativeString("title") ?? "", query: query))
                .font(.body.weight(.semibold))
                .foregroundStyle(value.nativeBool("isRead") == true ? .secondary : .primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: NativeUI.Gap.item) { metadata(summary) }
                VStack(alignment: .leading, spacing: NativeUI.Gap.tight) { metadata(summary) }
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(.horizontal, NativeUI.Gap.section).padding(.vertical, NativeUI.Gap.row)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(NativeUI.reading).contentShape(Rectangle())
    }
    @ViewBuilder private func metadata(_ summary: JSONValue) -> some View {
        if let board = summary.nativeString("categoryTitle") { Text(board).foregroundStyle(.secondary) }
        Text(summary.nativeString("authorName") ?? "")
        if let time = summary.nativeString("lastActiveText") { Text(time) }
        ContentPostBadges(summary: summary)
        if let count = summary.nativeInt("commentCount") { Label("\(count)", systemImage: "bubble.right") }
        if let count = value.nativeInt("newCommentCount"), count > 0 { Text("+\(count)").foregroundStyle(.tint) }
    }
}

func contentHighlighted(_ text: String, query: String) -> AttributedString {
    var result = AttributedString(text)
    let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !needle.isEmpty else { return result }
    var cursor = text.startIndex
    while cursor < text.endIndex, let range = text.range(of: needle, options: .caseInsensitive, range: cursor..<text.endIndex) {
        if let lower = AttributedString.Index(range.lowerBound, within: result),
           let upper = AttributedString.Index(range.upperBound, within: result) {
            result[lower..<upper].backgroundColor = NativeUI.accent.opacity(0.18)
        }
        cursor = range.upperBound
    }
    return result
}

struct ContentSearchUserRow: View {
    let value: JSONValue
    let query: String
    var body: some View {
        HStack(alignment: .top, spacing: NativeUI.Gap.row) {
            ContentAvatar(value: value, size: 44)
            VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
                HStack {
                    Text(contentHighlighted(value.nativeString("name") ?? "", query: query)).font(.subheadline.weight(.semibold))
                    if let level = value.nativeInt("level") { Text(String(format: NSLocalizedString("credit_level", comment: "").replacingOccurrences(of: "%1$d", with: "%1$lld"), level)).font(.caption) }
                }
                Text(details).font(.caption).foregroundStyle(.secondary).lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).foregroundStyle(.primary)
    }
    private var details: String {
        var parts: [String] = []
        if let uid = value.nativeInt("uid") { parts.append("UID \(uid)") }
        for (field, key) in [("topicCount", "search_user_topics"), ("commentCount", "search_user_comments")] {
            if let count = value.nativeInt(field) { parts.append(String(format: NSLocalizedString(key, comment: "").replacingOccurrences(of: "%1$d", with: "%1$lld"), count)) }
        }
        if let bio = value.nativeString("bio"), !bio.isEmpty { parts.append(bio) }
        else if let joined = value.nativeString("joinedText") { parts.append(String(format: NSLocalizedString("search_user_joined", comment: ""), joined)) }
        return parts.joined(separator: " · ")
    }
}
