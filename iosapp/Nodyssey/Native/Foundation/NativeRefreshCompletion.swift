import Foundation
import NodysseyNativeCore

/// Command receipts do not establish completion of a retained list observation.
enum NativeRefreshCompletionMode: Equatable {
    case paging
    case revision
}

/// Each caller can stop waiting without cancelling shared work. A completion
/// belongs to this instance, so late cancellation cannot reach the next flight.
@MainActor final class NativeRefreshWaiters {
    private var result: Bool?
    private var waiters: [UUID: CheckedContinuation<Bool, Never>] = [:]

    func wait(registered: () -> Void = {}) async -> Bool {
        let id = UUID()
        let value = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled { continuation.resume(returning: false) }
                else if let result { continuation.resume(returning: result) }
                else { waiters[id] = continuation; registered() }
            }
        } onCancel: {
            Task { @MainActor in self.waiters.removeValue(forKey: id)?.resume(returning: false) }
        }
        return value && !Task.isCancelled
    }

    func resolve(_ success: Bool) {
        guard result == nil else { return }
        result = success
        let pending = waiters.values
        waiters.removeAll()
        for continuation in pending { continuation.resume(returning: success) }
    }

    deinit {
        for continuation in waiters.values { continuation.resume(returning: false) }
    }
}

@MainActor final class NativeRefreshCompletion {
    let operation: String
    let arguments: [String: JSONValue]
    let mode: NativeRefreshCompletionMode
    let revision: UInt64
    let pager: String?
    let receiptToken: String?
    var sawLoading = false
    var acceptedTerminal = false
    var acknowledged = false
    let waiters = NativeRefreshWaiters()

    init(operation: String, arguments: [String: JSONValue], mode: NativeRefreshCompletionMode,
         revision: UInt64, pager: String?, receiptToken: String? = nil) {
        self.operation = operation
        self.arguments = arguments
        self.mode = mode
        self.revision = revision
        self.pager = pager
        self.receiptToken = receiptToken
    }
}
