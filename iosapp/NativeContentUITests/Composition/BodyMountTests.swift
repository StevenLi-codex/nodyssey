import AppKit
import SwiftUI
import Testing
import NodysseyNativeCore
@testable import NativeContentState

/// A long post body must not build every block before its first frame; it must still end up
/// with the complete body once the deferred steps run.
@Suite(.serialized) @MainActor
struct BodyMountTests {
    @Test func longBodyMountsLeadingWindowThenTheRest() async throws {
        let total = 40
        let json = "[" + (0..<total).map { #"{"type":"code","code":"b\#($0)","language":null}"# }.joined(separator: ",") + "]"
        let value = try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
        let app = NativeAppModel()
        app.settings = .object(["reportFormat": .string("SOURCE")])
        let host = NSHostingView(rootView: ContentRichBody(value: value, postID: 42, jump: { _ in }).environmentObject(app))
        host.frame = NSRect(x: 0, y: 0, width: 600, height: 1200)
        host.layoutSubtreeIfNeeded()
        _ = host.fittingSize
        #expect(app.sourceLeaves.count == NativeRichBodyMountPlan.initialBlocks,
            "The first layout pass must mount only the leading block window")
        for _ in 0..<40 {
            host.layoutSubtreeIfNeeded()
            _ = host.fittingSize
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(app.sourceLeaves.count == total, "Every block must eventually be mounted")
        #expect(Set(app.sourceLeaves.values.map { $0.code.code }).count == total)
    }

    @Test func shortBodyMountsInTheFirstPass() async throws {
        let json = #"[{"type":"code","code":"only","language":null},{"type":"code","code":"second","language":null}]"#
        let value = try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
        let app = NativeAppModel()
        app.settings = .object(["reportFormat": .string("SOURCE")])
        let host = NSHostingView(rootView: ContentRichBody(value: value, postID: 42, jump: { _ in }).environmentObject(app))
        host.frame = NSRect(x: 0, y: 0, width: 600, height: 800)
        host.layoutSubtreeIfNeeded()
        _ = host.fittingSize
        #expect(Set(app.sourceLeaves.values.map { $0.code.code }) == ["only", "second"],
            "Short bodies keep mounting eagerly")
    }
}
