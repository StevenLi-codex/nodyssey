import Foundation
import Testing
import NodysseyNativeCore
@testable import NativeFoundation

@MainActor private final class SearchProbe {
    var streams: [@Sendable (String) -> Void] = []
    var replies: [@Sendable (String) -> Void] = []
    var calls: [[String: JSONValue]] = []
    lazy var app = NativeAppModel(transport: CallbackNativeTransport(request: { [weak self] op, json, reply in
        #expect(op == "paging.refresh")
        self?.calls.append((try? JSONDecoder().decode(JSONValue.self, from: Data(json.utf8)).object) ?? [:])
        self?.replies.append(reply)
        return NativeCancellation {}
    }, observe: { [weak self] op, _, reply in
        #expect(op == "search.feed")
        self?.streams.append(reply)
        return NativeCancellation {}
    }))
    let store = NativeStore()
    func attach(_ query: String, _ pager: String) -> Bool {
        store.observeRetained(app, "search.feed", ["query": .string(query), "pagerId": .string(pager)])
    }
    var receipts = true
    func emit(_ index: Int, _ pager: String, _ state: String, _ ids: [Int64], token: JSONValue = .null) throws {
        let snapshot: JSONValue = .object(["pagerId": .string(pager), "page": .integer(1),
            "remoteRefreshComplete": .bool(false), "refreshReceiptVersion": receipts ? .integer(1) : .null,
            state == "Error" ? "refreshFailure" : "refreshReceipt": token,
            "items": .array(ids.map(JSONValue.integer)), "refresh": .object(["status": .string(state),
                "error": state == "Error" ? .object(["code": .string("NETWORK")]) : .null])])
        let data = try JSONEncoder().encode(JSONValue.object(["ok": .bool(true), "data": snapshot]))
        streams[index](String(decoding: data, as: UTF8.self))
    }
    func ack(_ index: Int) { replies[index](#"{"ok":true,"data":null}"#) }
    func pull(_ pager: String) async -> Bool {
        await store.refreshRetained(app, "paging.refresh", ["pagerId": .string(pager)], mode: .paging)
    }
}

@Suite @MainActor struct SearchRefreshTests {
    @Test(arguments: [true, false]) func changedEqualEmptyFailureAndRecoveryWithoutWatchdog(receipts: Bool) async throws {
        let p = SearchProbe()
        p.receipts = receipts
        defer { p.store.cancel() }
        #expect(p.attach("swift", "s"))
        try await eventually { p.streams.count == 1 }
        try p.emit(0, "s", "NotLoading", [1])
        try await eventually { p.store.hasValue }
        let results: [[Int64]] = [[2], [2], [], [], [], [3]]
        for (i, ids) in results.enumerated() {
            var result: Bool?
            let task = Task { result = await p.pull("s") }
            try await eventually { p.replies.count == i + 1 }
            let token = p.calls[i]["refreshToken"] ?? .null
            #expect(p.calls[i]["pagerId"] == .string("s"))
            #expect((token.string != nil) == receipts)
            if receipts { #expect(!p.calls.prefix(i).contains { $0["refreshToken"] == token }) }
            if i % 2 == 0 { p.ack(i) }
            let previous: [Int64] = i == 0 ? [1] : results[i - 1]
            try p.emit(0, "s", "NotLoading", previous)
            for _ in 0..<10 { await Task.yield() }
            #expect(result == nil)
            if !receipts || i == 0 {
                try p.emit(0, "s", "Loading", previous)
                try await eventually { p.store.value["refresh"]?["status"] == .string("Loading") }
            }
            if receipts {
                try p.emit(0, "s", "NotLoading", previous, token: .string("stale"))
                try await eventually { p.store.value["refreshReceipt"] == .string("stale") }
                #expect(result == nil)
            }
            try p.emit(0, "s", i == 4 ? "Error" : "NotLoading", ids, token: token)
            try await eventually { p.store.value["items"] == .array(ids.map(JSONValue.integer)) }
            if i % 2 != 0 { #expect(result == nil); p.ack(i) }
            try await eventually { result != nil }
            await task.value
            #expect(result == (i != 4))
            if i == 4 {
                #expect(p.store.value["refresh"]?["error"]?["code"] == .string("NETWORK"))
                #expect(p.store.failure == nil, "The pager already offers retry; do not offer a second TTL-bound restart")
            }
            #expect(p.store.failure?.code != "REFRESH_TIMEOUT")
        }
        #expect(p.calls.count == 6 && p.streams.count == 1)
    }

    @Test func tabReturnJoinsThenQueryABARejectsOldStreamAndAck() async throws {
        let p = SearchProbe()
        defer { p.store.cancel() }
        #expect(p.attach("A", "a1"))
        try await eventually { p.streams.count == 1 }
        try p.emit(0, "a1", "NotLoading", [1])
        try await eventually { p.store.hasValue }
        let leaving = Task { await p.pull("a1") }
        try await eventually { p.replies.count == 1 }
        leaving.cancel()
        #expect(!(await leaving.value))
        #expect(!p.attach("A", "appearance"))
        var joined: Bool?
        let returning = Task { joined = await p.pull("a1") }
        try p.emit(0, "a1", "Loading", [1])
        try await eventually { p.store.value["refresh"]?["status"] == .string("Loading") }
        p.ack(0)
        try p.emit(0, "a1", "NotLoading", [1], token: try #require(p.calls[0]["refreshToken"]))
        try await eventually { joined == true }
        await returning.value
        #expect(p.calls.count == 1 && p.streams.count == 1)
        let old = Task { await p.pull("a1") }
        try await eventually { p.replies.count == 2 }
        #expect(p.attach("B", "b"))
        try await eventually { p.streams.count == 2 }
        #expect(!(await old.value))
        #expect(p.attach("A", "a2"))
        try await eventually { p.streams.count == 3 }
        try p.emit(2, "a2", "NotLoading", [2])
        try await eventually { p.store.hasValue }
        var current: Bool?
        let latest = Task { current = await p.pull("a2") }
        try await eventually { p.replies.count == 3 }
        p.ack(1); p.ack(2)
        try p.emit(0, "a1", "Loading", [1]); try p.emit(0, "a1", "NotLoading", [1], token: try #require(p.calls[1]["refreshToken"]))
        try p.emit(1, "b", "Error", [])
        try p.emit(2, "a2", "NotLoading", [3])
        try await eventually { p.store.value["items"] == .array([.integer(3)]) }
        #expect(current == nil && p.store.failure == nil)
        try p.emit(2, "a2", "Loading", [3]); try p.emit(2, "a2", "NotLoading", [4], token: try #require(p.calls[2]["refreshToken"]))
        try await eventually { current == true }
        await latest.value
        #expect(p.calls.map { $0["pagerId"]?.string } == ["a1", "a1", "a2"])
    }
}
