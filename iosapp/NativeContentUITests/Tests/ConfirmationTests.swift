import Testing
@testable import NativeContentState

@Test func pollConfirmationMatchesMutationAndCurrentLock() {
    #expect(ContentPollAction.submit.label(locked: false) == "vote")
    #expect(ContentPollAction.lock.label(locked: false) == "lockPoll")
    #expect(ContentPollAction.lock.label(locked: true) == "unlockPoll")
    #expect(ContentPollAction.delete.label(locked: true) == "deletePoll")
    #expect(ContentPollAction.delete.rawValue == "vote.delete")
    #expect(ContentPollAction.lock.rawValue == "vote.lock")
    #expect(ContentPollAction.submit.rawValue == "vote.submit")
}
