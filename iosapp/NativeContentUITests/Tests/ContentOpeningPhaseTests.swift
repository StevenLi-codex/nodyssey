import Testing
@testable import NativeContentState

@Test func openingWaitsForBothCacheAndRequest() {
    for observed in [false, true] {
        for pending in [false, true] {
            let phase = ContentOpeningPhase(hasThread: false, observed: observed, pending: pending, failed: false)
            #expect(phase == (observed && !pending ? .empty : .loading))
        }
    }
}

@Test func openingFailureReplacesOnlyMissingContent() {
    for pending in [false, true] {
        #expect(ContentOpeningPhase(hasThread: false, observed: false, pending: pending, failed: true) == .failed)
        #expect(ContentOpeningPhase(hasThread: true, observed: true, pending: pending, failed: true) == .content)
    }
}
