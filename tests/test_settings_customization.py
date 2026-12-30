"""Structural tests for bar, island, control center, and monitor customization."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
QS = ROOT / "home" / ".config" / "quickshell"

NEW_NUMERIC_KEYS = (
    "barRadius",
    "islandWidth",
    "islandHeight",
    "islandPadding",
    "islandRadius",
    "islandPanelScale",
    "islandPanelPadding",
    "islandPanelRadius",
    "centreCellWidth",
    "centreCellHeight",
    "centreSpacing",
    "centrePadding",
    "centreOpacity",
    "centreRadius",
)
NEW_KEYS = ("islandPosition",) + NEW_NUMERIC_KEYS

MONITOR_BAR_HELPERS = (
    "barStyleForScreen",
    "barHiddenForScreen",
    "barNotchedForScreen",
    "barHeightForScreen",
    "barMarginForScreen",
    "barSideMarginForScreen",
    "barRadiusForScreen",
    "screenCornerRadiusForScreen",
)


def read_qml(rel_path: str) -> str:
    return (QS / rel_path).read_text(encoding="utf-8")


def store_properties(text: str) -> set[str]:
    match = re.search(
        r"component\s+Store\s*:\s*JsonAdapter\s*\{(.*)", text, re.DOTALL
    )
    assert match is not None, "Could not locate component Store: JsonAdapter"
    return set(
        re.findall(r"^\s*property\s+\w+\s+(\w+)\s*:", match.group(1), re.MULTILINE)
    )


class SettingsCustomizationTest(unittest.TestCase):
    def test_new_settings_have_store_alias_and_bounds(self):
        text = read_qml("services/SettingsService.qml")
        props = store_properties(text)
        aliases = set(
            re.findall(r"property\s+alias\s+(\w+)\s*:\s*config\.\1\b", text)
        )
        bounds_match = re.search(
            r"readonly\s+property\s+var\s+numericBounds\s*:\s*\(\{(.*?)\}\)",
            text,
            re.DOTALL,
        )
        self.assertIsNotNone(bounds_match)
        bounds_keys = set(
            re.findall(r"^\s*(\w+)\s*:", bounds_match.group(1), re.MULTILINE)
        )

        for key in NEW_KEYS:
            with self.subTest(key=key):
                self.assertIn(key, props)
                self.assertIn(key, aliases)
        for key in NEW_NUMERIC_KEYS:
            with self.subTest(bounds=key):
                self.assertIn(key, bounds_keys)

    def test_section_reset_keys_match_store(self):
        store = store_properties(read_qml("services/SettingsService.qml"))
        panel = read_qml("settings/SettingsPanel.qml")
        match = re.search(
            r"readonly\s+property\s+var\s+sectionResetKeys\s*:\s*\(\{(.*?)\}\)",
            panel,
            re.DOTALL,
        )
        self.assertIsNotNone(match)
        keys = re.findall(r'"(\w+)"', match.group(1))
        self.assertTrue(keys)
        for key in keys:
            with self.subTest(reset_key=key):
                self.assertIn(key, store)
        for key in NEW_KEYS:
            with self.subTest(reset_includes=key):
                self.assertIn(key, keys)

    def test_monitor_service_helpers_and_no_theme_cycle(self):
        text = read_qml("services/MonitorService.qml")
        self.assertNotIn('import "../theme"', text)
        for helper in MONITOR_BAR_HELPERS:
            with self.subTest(helper=helper):
                self.assertIn(f"function {helper}(", text)

    def test_bar_island_and_controls_wire_new_settings(self):
        bar = read_qml("bar/Bar.qml")
        reserve = read_qml("bar/BarReserve.qml")
        corners = read_qml("ScreenCorners.qml")
        island = read_qml("bar/widgets/DynamicIsland.qml")
        controls = read_qml("services/ControlsService.qml")

        self.assertNotIn("SettingsService.notched", bar)
        self.assertEqual(island.count("SettingsService.notched"), 1)
        self.assertIn("property bool notched: SettingsService.notched", island)

        for snippet in (
            "MonitorService.barHeightForScreen",
            "MonitorService.barMarginForScreen",
            "MonitorService.barSideMarginForScreen",
            "MonitorService.barRadiusForScreen",
            "MonitorService.screenCornerRadiusForScreen",
            "MonitorService.barStyleForScreen",
            "MonitorService.barHiddenForScreen",
            "MonitorService.barNotchedForScreen",
            "SettingsService.islandPosition",
        ):
            with self.subTest(bar=snippet):
                self.assertIn(snippet, bar)

        self.assertIn("MonitorService.barHeightForScreen", reserve)
        self.assertIn("MonitorService.barMarginForScreen", reserve)
        self.assertIn("MonitorService.barHiddenForScreen", reserve)
        self.assertIn("SettingsService.islandHeight", reserve)

        self.assertIn("MonitorService.screenCornerRadiusForScreen", corners)
        self.assertIn("MonitorService.barStyleForScreen", corners)
        self.assertIn("MonitorService.barHiddenForScreen", corners)

        for snippet in (
            "SettingsService.islandHeight",
            "SettingsService.islandRadius",
            "SettingsService.islandPanelRadius",
            "SettingsService.centreRadius",
            "Theme.islandPanelScale",
            "Theme.centrePadding",
            "Theme.centreGround",
        ):
            with self.subTest(island=snippet):
                self.assertIn(snippet, island)

        self.assertIn("Theme.centrePadding", controls)
        self.assertIn("Theme.centreGutter", controls)

    def test_settings_sections_expose_controls(self):
        controls_ui = read_qml("settings/ControlsSection.qml")
        island_ui = read_qml("settings/IslandSection.qml")
        bar_ui = read_qml("settings/BarSection.qml")
        monitors_ui = read_qml("settings/MonitorsSection.qml")

        for key in (
            "centreCellWidth",
            "centreCellHeight",
            "centreSpacing",
            "centrePadding",
            "centreOpacity",
            "centreRadius",
        ):
            self.assertIn(f'"{key}"', controls_ui)

        for key in (
            "islandPosition",
            "islandWidth",
            "islandHeight",
            "islandPadding",
            "islandRadius",
            "islandPanelScale",
            "islandPanelPadding",
            "islandPanelRadius",
        ):
            self.assertIn(f'"{key}"', island_ui)

        self.assertIn('"barRadius"', bar_ui)
        for key in (
            "barHeight:",
            "barMargin:",
            "barSideMargin:",
            "barRadius:",
            "screenCornerRadius:",
        ):
            self.assertIn(key, monitors_ui)


if __name__ == "__main__":
    unittest.main()
