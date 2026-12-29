import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "iosapp/Nodyssey/Native/Content/ContentNotifications.swift"
STRINGS = ROOT / "iosapp/Nodyssey/Native/Content/Resources/Content.xcstrings"


class ContentInboxSearchSourceTest(unittest.TestCase):
    """Static acceptance guards for the unified inbox search owned by UI-10 09-B."""

    def setUp(self):
        self.source = SOURCE.read_text()

    def test_search_is_inline_and_has_no_recipient_sheet(self):
        self.assertIn("ContentInboxSearch", self.source)
        self.assertNotIn("ContentNewConversation", self.source)
        self.assertNotIn(".sheet(isPresented: $compose)", self.source)
        self.assertIn("nativeInboxSearchable(app.isSignedIn && selection == \"MESSAGES\"", self.source)
        self.assertIn("content.inboxSearchPrompt", self.source)

    def test_debounce_and_stale_response_fence_are_declared(self):
        component = self.source[self.source.index("final class ContentInboxSearch"):]
        self.assertRegex(component, r"delay:\s*UInt64\s*=\s*300_000_000")
        self.assertIn("token == self.ticket", component)
        self.assertIn("generation == app.generation", component)
        self.assertIn("Task.checkCancellation()", component)
        self.assertIn("\"search.users\"", component)
        self.assertRegex(component, r"func update\(_ text: String")
        self.assertRegex(component, r"func invalidate\(\)")

    def test_conversation_filter_precedes_grouped_member_results(self):
        messages = self.source[self.source.index("if selection == \"MESSAGES\""):self.source.index("if interactions.showsInitialPlaceholder")]
        self.assertIn("filteredConversations(system: true)", messages)
        self.assertIn("filteredConversations(system: false)", messages)
        self.assertIn("ContentIdentityRow.rows(inboxSearch.members", messages)
        self.assertLess(messages.index("ForEach(filteredConversations(system: false))"), messages.index("ForEach(memberRows)"))
        self.assertIn("content.users", messages)

    def test_member_result_opens_a_thread_directly(self):
        member = self.source[self.source.index("private func memberButton"):self.source.index("private func conversationButton")]
        self.assertIn("app.open(\"MessageThread\"", member)
        self.assertIn("row.value.nativeString(\"name\")", member)
        self.assertNotIn("dismiss()", member)

    def test_localization_has_all_owned_locales(self):
        strings = json.loads(STRINGS.read_text())["strings"]
        for key in ("content.inboxSearchPrompt",):
            self.assertIn(key, strings)
            localizations = strings[key]["localizations"]
            for locale in ("en", "zh-Hans", "zh-Hant"):
                value = localizations[locale]["stringUnit"]["value"]
                self.assertTrue(value.strip(), f"{key}/{locale} must not be empty")
            self.assertNotEqual(localizations["zh-Hans"]["stringUnit"]["value"], localizations["en"]["stringUnit"]["value"])
            self.assertNotEqual(localizations["zh-Hant"]["stringUnit"]["value"], localizations["zh-Hans"]["stringUnit"]["value"])


if __name__ == "__main__":
    unittest.main()
