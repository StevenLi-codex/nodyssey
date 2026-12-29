import Foundation
import Testing
import NodysseyNativeCore
@testable import NativeContentState

@MainActor final class ScriptedInboxContext: ContentCommandContext {
    var generation = 0
    var calls: [String] = []
    var respond: @MainActor (String) async throws -> JSONValue = { _ in .array([]) }
    func request(_ operation: String, _ arguments: [String: JSONValue]) async throws -> JSONValue {
        #expect(operation == "search.users")
        calls.append(arguments["query"]?.string ?? "")
        return try await respond(arguments["query"]?.string ?? "")
    }
}

@Suite(.serialized) @MainActor
struct ContentInboxSearchTests {
    @Test func debounceSearchesOnlyTheLatestQuery() async throws {
        let app = ScriptedInboxContext()
        let search = ContentInboxSearch(delay: 30_000_000)
        search.update("a", app: app)
        search.update("ab", app: app)
        search.update("abc", app: app)
        #expect(app.calls.isEmpty, "No member request may be sent before the debounce interval")
        try await Task.sleep(nanoseconds: 150_000_000)
        #expect(app.calls == ["abc"])
        #expect(search.isSearching == false)
    }

    @Test func lateOldMemberResponseCannotReplaceNewerQuery() async throws {
        let app = ScriptedInboxContext()
        let search = ContentInboxSearch(delay: 0)
        var old: CheckedContinuation<JSONValue, Never>?
        var fresh: CheckedContinuation<JSONValue, Never>?
        app.respond = { query in
            if query == "old" { return await withCheckedContinuation { old = $0 } }
            return await withCheckedContinuation { fresh = $0 }
        }
        search.update("old", app: app)
        while old == nil { await Task.yield() }
        search.update("new", app: app)
        while fresh == nil { await Task.yield() }
        fresh?.resume(returning: .array([.object(["uid": .integer(2), "name": .string("new")])]))
        try await Task.sleep(nanoseconds: 10_000_000)
        #expect(search.members.first?.nativeString("name") == "new")
        old?.resume(returning: .array([.object(["uid": .integer(1), "name": .string("old")])]))
        try await Task.sleep(nanoseconds: 10_000_000)
        #expect(search.members.first?.nativeString("name") == "new")
        #expect(search.members.count == 1)
    }

    @Test func lateFailureAndGenerationChangeCannotPublish() async throws {
        let app = ScriptedInboxContext()
        let search = ContentInboxSearch(delay: 0)
        var pending: CheckedContinuation<JSONValue, any Error>?
        app.respond = { _ in try await withCheckedThrowingContinuation { pending = $0 } }
        search.update("query", app: app)
        while pending == nil { await Task.yield() }
        app.generation += 1
        pending?.resume(throwing: NativeFailure(code: "OLD", message: "old"))
        try await Task.sleep(nanoseconds: 10_000_000)
        #expect(search.failure == nil)
        #expect(search.members.isEmpty)
        #expect(search.isSearching == false)
    }

    @Test func clearingOrInvalidatingClearsVisibleMembers() async throws {
        let app = ScriptedInboxContext()
        let search = ContentInboxSearch(delay: 0)
        app.respond = { _ in .array([.object(["uid": .integer(7), "name": .string("seven")])]) }
        search.update("seven", app: app)
        try await Task.sleep(nanoseconds: 10_000_000)
        #expect(search.members.count == 1)
        search.update("   ", app: app)
        #expect(search.members.isEmpty)
        #expect(app.calls.count == 1)
        search.update("seven", app: app)
        try await Task.sleep(nanoseconds: 10_000_000)
        search.invalidate()
        #expect(search.members.isEmpty)
        #expect(search.failure == nil)
        #expect(search.isSearching == false)
    }
}
