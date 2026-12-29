import Testing
@testable import AccountBehavior

@Test func blockConfirmationNamesEachOperationAndOnlyMarksRemovalOrDisabling() {
    for (operation, key, destructive) in [
        ("social.block", "account_block_title", false),
        ("social.unblock", "account_block_unblock", true),
        ("keywords.add", "block_add_rule", false),
        ("keywords.remove", "block_remove_rule", true)
    ] {
        let confirmation = AccountPendingWrite(operation, [:]).blockConfirmation
        #expect(confirmation.key == key)
        #expect(confirmation.destructive == destructive)
    }
    for enabled in [true, false] {
        let confirmation = AccountPendingWrite("settings.set", ["value": .bool(enabled)]).blockConfirmation
        #expect(confirmation.key == (enabled ? "account_block_show_temporarily" : "block_stop_showing"))
        #expect(confirmation.destructive == !enabled)
    }
}
