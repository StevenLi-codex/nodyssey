import unittest
from pathlib import Path

NATIVE = Path(__file__).resolve().parents[1] / 'Nodyssey/Native'


class TabAndTheme(unittest.TestCase):
    def test_retained_pages_extend_to_bottom(self):
        root = (NATIVE / 'Foundation/NativeRootView.swift').read_text()
        edges = root.split('let scrollEdges: Edge.Set = ')[1].split('NativeOwnedNavigation(')[0]
        self.assertIn('else if stack != .sheet {', edges)
        self.assertNotIn('hidesTabBar', edges)
        self.assertIn('.ignoresSafeArea(.container, edges: scrollEdges)', root)

    def test_photo_updates_draft_only(self):
        screen = (NATIVE / 'Settings/SettingsThemeScreen.swift').read_text()
        task = screen.split('.task(id: photo)')[1].split('.onDisappear')[0]
        self.assertIn('hex =', task)
        self.assertNotIn('action.setting(', task)
        self.assertIn('UIImage(cgImage: image)', task)
        self.assertNotIn('sampling(', task)
        self.assertIn('context.draw(image,', task)

    def test_style_applies_to_every_preset(self):
        appearance = (NATIVE / 'Foundation/NativeSettingsAppearance.swift').read_text()
        self.assertIn('if eink || settings.nativeString("paletteStyle") == "MONOCHROME"', appearance)

    def test_library_download_uses_theme_accent(self):
        source = (NATIVE / 'Library/LibraryCollections.swift').read_text()
        self.assertNotIn('.tint(.blue)', source)
        self.assertIn('Button(libraryL("download")) { download([item.id]) }.tint(NativeUI.accent)', source)

    def test_zoom_transition_reference(self):
        nav = (NATIVE / 'Foundation/NativeOwnedNavigation.swift').read_text()
        zoom = (NATIVE / 'Foundation/NativePostTransition.swift').read_text()
        self.assertIn('iNod', nav)
        self.assertIn('MIT', nav)
        self.assertIn('projectZoom', nav)
        self.assertIn('applyZoom', nav)
        self.assertIn('dampingRatio', zoom)
        self.assertIn('cornerRadius', zoom)
