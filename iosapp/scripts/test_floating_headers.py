from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1] / 'Nodyssey' / 'Native'


class FloatingHeaders(unittest.TestCase):
    def test_search_belongs_to_scroll_bar(self):
        hits = 0
        for path in ROOT.rglob('*.swift'):
            source = path.read_text()
            for match in re.finditer(r'NativeSearchBar\(text:', source):
                hits += 1
                with self.subTest(file=path.name, offset=match.start()):
                    prefix = source[:match.start()].rstrip()
                    self.assertTrue(prefix.endswith('.nativeHomeBar {'))
                    bar = source[match.start():].split('\n        }', 1)[0]
                    self.assertNotIn('NativePageSurface', bar)
        self.assertGreaterEqual(hits, 6)
        chrome = (ROOT / 'Foundation/NativePageChrome.swift').read_text()
        self.assertIn('safeAreaBar(edge: .top, spacing: 0)', chrome)
        for path in (ROOT / 'Account').glob('*.swift'):
            for tabs in re.findall(r'private var (?:follow|block)Tabs: some View \{(.*?)\n    }', path.read_text(), re.S):
                self.assertNotIn('NativePageSurface', tabs)

    def test_secret_picker_has_own_line(self):
        field = (ROOT / 'Media/NativeMediaScreens.swift').read_text().split('private struct MediaSecretField: View')[1].split('\n}')[0]
        self.assertRegex(field, r'VStack\(alignment: .leading, spacing: [^)]+\) \{\s+Text\(MediaL.text\(title\)\)\s+Picker')
        self.assertIn('.fixedSize(horizontal: false, vertical: true)', field)


if __name__ == '__main__':
    unittest.main()
