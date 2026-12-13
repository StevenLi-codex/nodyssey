import Foundation
import NodysseyNativeCore

enum ContentFeedPull: String {
    case home, board, search

    init(operation: String, home: Bool) {
        self = operation == "search.feed" ? .search : (home ? .home : .board)
    }

    var suppressesHints: Bool { self == .home }

    func scope(_ args: [String: JSONValue]) -> String {
        let parts = [rawValue, args["categorySlug"]?.string ?? "", args["sort"]?.string ?? "", args["query"]?.string ?? ""]
        return String(decoding: (try? JSONEncoder().encode(parts)) ?? Data(), as: UTF8.self)
    }

    func replaces(_ snapshot: JSONValue) -> Bool {
        switch self {
        case .board: return true
        case .home: return (try? ContentFeedTopRefresh.plan(snapshot, atTop: true)) == .replace
        // Search always starts at one. Reopening can hit TTL; let NativeStore
        // negotiate per-command receipts on the live presenter instead.
        case .search: return false
        }
    }
}

/// Page identity belongs to the pager, not its viewport or earliest cached row.
enum ContentFeedTopRefresh {
    enum Plan: Equatable {
        case refresh(scroll: Int64?)
        case replace
    }
    static func plan(_ snapshot: JSONValue, atTop: Bool) throws -> Plan {
        let window = try ContentPagingWindow(snapshot)
        guard snapshot["page"]?.int == 1,
              snapshot["refresh"]?["status"]?.string != "Error" else { return .replace }
        // A page-one pager can have evicted its first source page. Refresh still
        // starts at one; do not replace it (initialize may otherwise duplicate IO).
        let first = window.rows.first.flatMap { $0.page == 1 ? $0.id : nil }
        return .refresh(scroll: atTop ? nil : first)
    }
}

/// Registered before starting observation; never adds a second refresh request.
@MainActor final class ContentFeedTopRefreshFlight {
    @MainActor private struct Flight {
        let id: UUID
        let owner: ContentFeedTicket
        let pager: String
        let waiters = NativeRefreshWaiters()
    }
    private var flight: Flight?
    private var watchdog: Task<Void, Never>?
    var pending: Bool { flight != nil }

    func wait(owner: ContentFeedTicket, pager: String, timeout: TimeInterval = 30,
              start: () -> Void) async -> Bool {
        guard !Task.isCancelled else { return false }
        if let flight, flight.owner != owner || flight.pager != pager { return false }
        let current = flight ?? Flight(id: UUID(), owner: owner, pager: pager)
        flight = current
        let result = await current.waiters.wait {
            guard flight?.id == current.id, watchdog == nil else { return }
            watchdog = Task { [weak self] in
                do { try await Task.sleep(nanoseconds: UInt64(max(0.001, min(timeout, 86_400)) * 1_000_000_000)) }
                catch { return }
                guard self?.flight?.id == current.id else { return }
                self?.cancel()
            }
            start()
        }
        // A task cancelled before registration may leave a reservation that
        // never started. Do not disturb an already-started peer or a successor.
        if flight?.id == current.id, watchdog == nil { cancel() }
        return result && !Task.isCancelled
    }

    func update(_ snapshot: JSONValue, current: ContentFeedTicket, failed: Bool = false) {
        guard let flight else { return }
        guard current == flight.owner, !failed else { cancel(); return }
        guard snapshot["pagerId"]?.string == flight.pager, snapshot["page"]?.int == 1 else { return }
        switch snapshot["refresh"]?["status"]?.string {
        case "Error": cancel()
        case "NotLoading":
            // Cached source terminals are not evidence of this forced remote read.
            guard snapshot["remoteRefreshComplete"]?.bool == true else { return }
            guard let window = try? ContentPagingWindow(snapshot), window.rows.isEmpty || window.rows.first?.page == 1 else { return }
            resolve(true)
        default: break
        }
    }
    func cancel() { resolve(false) }
    private func resolve(_ result: Bool) {
        guard let flight else { return }
        self.flight = nil
        watchdog?.cancel(); watchdog = nil
        flight.waiters.resolve(result)
    }
}
