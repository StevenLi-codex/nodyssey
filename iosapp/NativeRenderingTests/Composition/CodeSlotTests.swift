import AppKit
import SwiftUI
import Testing
@testable import NativeRendering

/// Mount the actual production SwiftUI tree: missing propagation through any recursive
/// container loses a code slot here. No source-string or parallel tree-walker assertions.
@Suite(.serialized) @MainActor
struct CodeSlotTests {
    @Test func nestedCodeUsesOwnerSlotWithoutChangingPayloadOrActions() async throws {
        let nodes = try JSONDecoder().decode([NativeRichNode].self, from: Data(Self.fixture.utf8))
        let plan = NativeRichTabMountPlan()
        var rendered: [String: NativeCode] = [:]
        var events: [String] = []
        let actions = NativeRichTextActions(
            onImage: { url, alt in events.append("image:\(url):\(alt ?? "")") },
            onVote: { events.append("vote:\($0)") },
            onLink: { events.append("link:\($0)") },
            onQuoteReference: { events.append("quote:\($0):\($1):\($2)") },
            onCode: { code, action in events.append("code:\(code.code):\(action)") },
            codeContent: { code, inherited in
                rendered[code.code] = code
                // The nested source/report controls must retain the owner's original actions.
                if code.code == "list" {
                    inherited.onImage?("/image.png", "alt")
                    inherited.onVote?(9_007_199_254_740_993)
                    inherited.onLink?("/post-1-1#3")
                    inherited.onQuoteReference?("name", "#3", "/post-1-1")
                    inherited.onCode?(code, .source)
                }
                return AnyView(Text(code.code))
            }
        )
        let host = NSHostingView(rootView: NativeRichTextView(nodes: nodes, actions: actions).environment(\.nativeRichTabPlan, plan))
        host.frame = NSRect(x: 0, y: 0, width: 600, height: 1200)
        func settle() async throws {
            for _ in 0..<8 {
                host.layoutSubtreeIfNeeded()
                _ = host.fittingSize
                try await Task.sleep(for: .milliseconds(10))
            }
        }
        try await settle()
        // The second tab is built only when it is first activated.
        #expect(Set(rendered.keys) == ["root", "quote", "fold", "tabA"])
        #expect(plan.activate(1, count: 2))
        try await settle()
        #expect(Set(rendered.keys) == ["root", "quote", "fold", "tabA", "tabB", "list"])
        #expect(rendered["list"]?.language == "ansi")
        #expect(rendered["list"]?.columns == 83)
        #expect(rendered["list"]?.spans.first?.bold == true)
        #expect(rendered["list"]?.spans.first?.start == 0)
        #expect(rendered["list"]?.spans.first?.end == 4)
        #expect(events.contains("image:/image.png:alt"))
        #expect(events.contains("vote:9007199254740993"))
        #expect(events.contains("link:/post-1-1#3"))
        #expect(events.contains("quote:name:#3:/post-1-1"))
        #expect(events.contains("code:list:source"))
    }

    private static let fixture = #"""
    [
      {"type":"code","code":"root","language":null},
      {"type":"quote","children":[{"type":"code","code":"quote","language":null}]},
      {"type":"fold","title":"Report","open":true,"children":[
        {"type":"code","code":"fold","language":null},
        {"type":"tabs","tabs":[
          {"title":"A","children":[{"type":"code","code":"tabA","language":null}]},
          {"title":"B","children":[{"type":"code","code":"tabB","language":null},
            {"type":"list","ordered":true,"items":[[
              {"type":"code","code":"list","language":"ansi","columns":83,
               "spans":[{"start":0,"end":4,"bold":true}]}
            ]]}
          ]}
        ]}
      ]}
    ]
    """#
}

/// Tabs build an inactive tab only when it is first activated, and keep it mounted afterwards.
/// The assertions drive the same activation entry point the tab buttons call and observe real
/// SwiftUI `onAppear`/`onDisappear`; they do not press system controls (no headless AX tree).
@Suite(.serialized) @MainActor
struct TabMountTests {
    @Test func inactiveTabIsBuiltOnFirstActivationThenRetained() async throws {
        let tabs = try JSONDecoder().decode([NativeRichTab].self, from: Data(#"""
        [{"title":"A","children":[{"type":"code","code":"tabA","language":null}]},
         {"title":"B","children":[{"type":"fold","title":"Nested","open":true,"children":[
            {"type":"code","code":"tabB","language":null}]}]}]
        """#.utf8))
        var live: Set<String> = []
        let actions = NativeRichTextActions(codeContent: { code, _ in
            AnyView(Text(code.code).onAppear { live.insert(code.code) }.onDisappear { live.remove(code.code) })
        })
        let plan = NativeRichTabMountPlan()
        let host = NSHostingView(rootView: NativeRichTextView(nodes: [.tabs(tabs)], actions: actions)
            .environment(\.nativeRichTabPlan, plan))
        host.frame = NSRect(x: 0, y: 0, width: 600, height: 600)
        func settle() async throws {
            for _ in 0..<8 {
                host.layoutSubtreeIfNeeded()
                _ = host.fittingSize
                try await Task.sleep(for: .milliseconds(10))
            }
        }
        try await settle()
        #expect(live == ["tabA"], "An inactive tab must not build its subtree before first activation")
        #expect(plan.activate(1, count: tabs.count))
        try await settle()
        #expect(live.contains("tabB"), "First activation must build the tab's nested content")
        // Leaving a built tab hides it but must not tear it down: nested fold state lives there.
        #expect(plan.activate(0, count: tabs.count))
        try await settle()
        #expect(live.contains("tabB"), "Switching away must not unmount the previously active tab")
        #expect(live.contains("tabA"), "Switching back must not unmount the other built tab")
        #expect(plan.activate(1, count: tabs.count))
        try await settle()
        #expect(live.contains("tabB"), "Returning to a tab must not rebuild it from scratch")
    }
}
