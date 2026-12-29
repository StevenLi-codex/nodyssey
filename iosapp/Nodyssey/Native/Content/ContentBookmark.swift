import Foundation
import Combine
import NodysseyNativeCore

/// A bookmark belongs to one signed-in account and site, not just a post ID.
struct ContentBookmarkScope: Hashable {
    let generation: Int
    let identityEpoch: String?
    let site: String?

    init(generation: Int, identityEpoch: String?, site: String?) {
        self.generation = generation
        self.identityEpoch = identityEpoch
        self.site = site
    }

    @MainActor init(app: NativeAppModel) {
        self.init(generation: app.generation,
                  identityEpoch: app.session.nativeString("identityEpoch"),
                  site: app.site.nativeString("current"))
    }
}

struct ContentBookmarkKey: Hashable {
    let postID: Int64
    let scope: ContentBookmarkScope
}

struct ContentBookmarkSnapshot: Equatable {
    let postID: Int64
    let scope: ContentBookmarkScope
    let collected: Bool
    let count: Int64?
}

/// One in-process projection shared by the feed preview menu and thread detail.
/// Kotlin/DataStore remains the source of truth: only a validated thread readback
/// updates this cache, and every value is fenced by the full session scope.
@MainActor final class ContentBookmarkCenter: ObservableObject {
    static let shared = ContentBookmarkCenter()
    @Published private var entries: [ContentBookmarkKey: ContentBookmarkSnapshot] = [:]

    func snapshot(postID: Int64, scope: ContentBookmarkScope) -> ContentBookmarkSnapshot? {
        entries[ContentBookmarkKey(postID: postID, scope: scope)]
    }

    /// Ingest a `thread.get` / `thread.preview` / observed thread value.
    func observe(_ value: JSONValue, postID: Int64, scope: ContentBookmarkScope) {
        guard value.nativeInt("postId") == postID,
              let collected = value.nativeBool("collected") else { return }
        let key = ContentBookmarkKey(postID: postID, scope: scope)
        let next = ContentBookmarkSnapshot(postID: postID, scope: scope,
                                           collected: collected,
                                           count: value.nativeInt("collectionCount"))
        guard entries[key] != next else { return }
        var updated = entries
        // Bound stale session rows without letting a late old-scope reply evict
        // entries belonging to the current session.
        if updated.count >= 512, updated[key] == nil { updated.removeAll() }
        updated[key] = next
        entries = updated
    }

    /// Called on generation changes; newer-scope observations are never removed.
    func discard(generationsBelow generation: Int) {
        let remaining = entries.filter { $0.key.scope.generation >= generation }
        guard remaining.count != entries.count else { return }
        entries = remaining
    }
}

/// The feed menu and thread detail use this exact collect-then-readback sequence.
/// A successful write alone is not published; the site-backed thread row is.
enum ContentBookmarkMutation {
    typealias Request = @MainActor (String, [String: JSONValue]) async throws -> JSONValue

    static func set(postID: Int64, collected: Bool, request: @escaping Request) async throws -> JSONValue {
        _ = try await request("thread.collect", ["postId": .integer(postID), "collected": .bool(collected)])
        let value = try await request("thread.get", ["postId": .integer(postID)])
        guard value.nativeInt("postId") == postID, value.nativeBool("collected") != nil else {
            throw NativeFailure(code: "INVALID_DATA", message: "Bookmark readback does not match this post.")
        }
        return value
    }
}
