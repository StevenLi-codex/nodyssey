import Testing
import NodysseyNativeCore
@testable import NativeContentState

@Test func pullIntentSeparatesSearchFromForcedBoardAndHomeReplacement() {
    let search = ContentFeedPull(operation: "search.feed", home: false)
    #expect(search == .search)
    #expect(!search.replaces(.null))
    #expect(!search.suppressesHints)
    let board = ContentFeedPull(operation: "feed", home: false)
    #expect(board == .board)
    #expect(board.replaces(.null))
    #expect(!board.suppressesHints)
    let home = ContentFeedPull(operation: "feed", home: true)
    #expect(home == .home)
    #expect(home.suppressesHints)
    let snapshot: JSONValue = .object(["pagerId": .string("p"), "page": .integer(1), "items": .array([]),
                                       "placeholdersBefore": .integer(0), "placeholdersAfter": .integer(0), "itemCount": .integer(0)])
    #expect(!home.replaces(snapshot))
    #expect(board.replaces(snapshot))
    var later = snapshot.object!
    later["page"] = .integer(7)
    #expect(home.replaces(.object(later)))
    #expect(!search.replaces(.object(later)))
}

@Test func searchRefreshScopeIncludesSubmittedQueryButNotTransientPage() {
    let search = ContentFeedPull.search
    let args: [String: JSONValue] = ["categorySlug": .string("tech"), "query": .string("a|b"), "sort": .string("POST_TIME")]
    var next = args
    next["query"] = .string("b")
    #expect(search.scope(args) != search.scope(next))
    #expect(search.scope(args) != ContentFeedPull.board.scope(args))
    next = args
    next["page"] = .integer(2)
    #expect(search.scope(args) == search.scope(next))
}
