import Testing
@testable import NativeRendering

/// The tab container builds a non-selected tab only on first activation, then keeps it
/// mounted so its nested folds and scroll state survive later switches.
@Suite struct RichTabMountTests {
    @Test @MainActor func firstActivationBuildsOnlyThatTabAndRetainsEveryBuiltTab() {
        let plan = NativeRichTabMountPlan()
        #expect(plan.built == [0])
        #expect(plan.selected == 0)
        #expect(plan.activate(1, count: 3))
        #expect(plan.built == [0, 1])
        #expect(plan.selected == 1)
        // Returning to an already-built tab must not drop the tab it came from.
        #expect(plan.activate(0, count: 3))
        #expect(plan.built == [0, 1])
        #expect(plan.selected == 0)
        #expect(plan.activate(2, count: 3))
        #expect(plan.built == [0, 1, 2])
    }

    @Test @MainActor func repeatedSelectionIsNotAChange() {
        let plan = NativeRichTabMountPlan()
        #expect(plan.activate(0, count: 2) == false, "Reselecting the current tab must not revoke selection or rebuild")
        #expect(plan.built == [0])
        #expect(plan.activate(5, count: 2) == false, "An out-of-range activation must be ignored")
        #expect(plan.built == [0])
    }

    @Test @MainActor func invalidationClampsSelectionAndForgetsRemovedTabs() {
        let plan = NativeRichTabMountPlan()
        _ = plan.activate(1, count: 2)
        #expect(plan.reconcile(count: 2) == false, "A still-valid selection survives reconciliation")
        #expect(plan.built == [0, 1])
        #expect(plan.reconcile(count: 1), "Losing the selected tab must reset the selection")
        #expect(plan.selected == 0)
        #expect(plan.built == [0], "A tab that no longer exists must not stay mounted")
    }

    @Test @MainActor func emptyTabListHasNothingBuilt() {
        let plan = NativeRichTabMountPlan()
        _ = plan.reconcile(count: 0)
        #expect(plan.built.isEmpty)
        #expect(plan.activate(0, count: 0) == false)
        #expect(plan.built.isEmpty)
    }
}

/// A post body mounts a leading block window before its first frame and appends the rest in
/// bounded steps, so the first frame never decodes/lays out every block of a long post.
@Suite struct RichBodyMountTests {
    @Test func shortBodyMountsWholeWithoutDeferral() {
        #expect(NativeRichBodyMountPlan.defers(total: 0) == false)
        #expect(NativeRichBodyMountPlan.defers(total: 5) == false)
        #expect(NativeRichBodyMountPlan.defers(total: NativeRichBodyMountPlan.initialBlocks) == false)
        #expect(NativeRichBodyMountPlan.initial(total: 5) == 5)
    }

    @Test func longBodyStartsWithLeadingWindowAndAdvancesToTotal() {
        let total = 366
        #expect(NativeRichBodyMountPlan.defers(total: total))
        var mounted = NativeRichBodyMountPlan.initial(total: total)
        #expect(mounted == NativeRichBodyMountPlan.initialBlocks)
        var steps = 0
        while mounted < total {
            let next = NativeRichBodyMountPlan.next(after: mounted, total: total)
            #expect(next > mounted, "Each step must mount at least one more block")
            #expect(next - mounted <= NativeRichBodyMountPlan.batchBlocks)
            mounted = next
            steps += 1
        }
        #expect(steps > 1)
        #expect(NativeRichBodyMountPlan.next(after: total, total: total) == total, "Never mount past the end")
    }
}
