"""Checks the four selectable design systems and OLED contrast tokens."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
QS = ROOT / "home" / ".config" / "quickshell"


def read_qml(path):
    return (QS / path).read_text(encoding="utf-8")


def luminance(hex_color):
    channels = [int(hex_color[index : index + 2], 16) / 255 for index in (1, 3, 5)]
    linear = [
        channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4
        for channel in channels
    ]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(first, second):
    high, low = sorted((luminance(first), luminance(second)), reverse=True)
    return (high + 0.05) / (low + 0.05)


def palette_colors(palette_id):
    source = read_qml("theme/Palettes.qml")
    match = re.search(
        rf'id:\s*"{re.escape(palette_id)}".*?colors:\s*\{{([^}}]+)\}}',
        source,
        re.DOTALL,
    )
    if not match:
        raise AssertionError(f"Missing palette {palette_id}")
    return dict(re.findall(r'(\w+):\s*"(#[0-9a-fA-F]{6})"', match.group(1)))


class DesignSystemsTest(unittest.TestCase):
    def test_exactly_four_systems_and_legacy_aliases(self):
        settings = read_qml("services/SettingsService.qml")
        systems = settings.split("readonly property var designSystems: [", 1)[1]
        systems = systems.split("readonly property var legacyDesignSystemAliases", 1)[0]
        ids = re.findall(r'\bid:\s*"([a-z0-9_]+)"', systems)
        self.assertEqual(ids, ["material3", "t3code", "oled", "spatial"])
        self.assertEqual(systems.count("\n        },\n        {"), 3)
        for old, new in (("macos", "spatial"), ("windows11", "t3code"), ("minimal", "oled")):
            self.assertIn(f'{old}: "{new}"', settings)
        self.assertIn("config.designSystem = root.canonicalDesignSystem", settings)
        self.assertIn("canonicalDesignSystem(pack.designSystem)", settings)
        self.assertIn("if (config.schemaVersion < 3)", settings)

        service = read_qml("services/ThemeService.qml")
        self.assertIn("SettingsService.legacyDesignSystemAliases, rawDesignSystem", service)
        self.assertIn("const designSystem = SettingsService.canonicalDesignSystem", service)

    def test_theme_tokens_only_describe_four_systems(self):
        theme = read_qml("theme/Theme.qml")
        tokens = theme.split("readonly property var systemTokens:", 1)[1]
        tokens = tokens.split("readonly property var activeTokens:", 1)[0]
        ids = re.findall(r"^\s{8}(material3|t3code|oled|spatial):\s*\{", tokens, re.MULTILINE)
        self.assertEqual(set(ids), {"material3", "t3code", "oled", "spatial"})
        self.assertNotIn("isMacOS", theme)
        self.assertNotIn("isWindows11", theme)
        self.assertNotIn("isMinimal", theme)
        self.assertIn('surfaceBorder: "#5a5a64"', tokens)
        self.assertIn('root.isOled ? "#5a5a64"', theme)
        self.assertIn('if (root.isOled)\n            return "#5a5a64"', theme)

    def test_oled_palettes_have_accessible_text_and_control_contrast(self):
        for palette_id in ("oled_pure", "oled_mono"):
            colors = palette_colors(palette_id)
            background = colors["background"]
            with self.subTest(palette=palette_id):
                self.assertEqual(background, "#000000")
                self.assertGreaterEqual(contrast(colors["text"], background), 7.0)
                self.assertGreaterEqual(contrast(colors["textMuted"], background), 4.5)
                self.assertGreaterEqual(contrast(colors["border"], background), 3.0)
                self.assertGreaterEqual(contrast(colors["accent"], background), 4.5)
                self.assertGreaterEqual(contrast(colors["accentText"], colors["accent"]), 4.5)

    def test_oled_minimal_uses_black_mono_compact_defaults(self):
        settings = read_qml("services/SettingsService.qml")
        entry = re.search(r'\{\s*id:\s*"oled"(.*?)\n\s*\},', settings, re.DOTALL)
        self.assertIsNotNone(entry)
        for setting in (
            'name: "OLED Minimal"',
            'palette: "oled_mono"',
            'uiRadius: "sharp"',
            'uiDensity: "compact"',
            'dockEnabled: false',
        ):
            self.assertIn(setting, entry.group(1))

        theme = read_qml("theme/Theme.qml")
        for token in (
            'root.background = "#000000"',
            'root.surface = "#000000"',
            'root.text = "#ffffff"',
            'root.paletteMuted = "#b4b4bd"',
        ):
            self.assertIn(token, theme)
        service = read_qml("services/ThemeService.qml")
        self.assertIn("function onDesignSystemChanged()", service)

        theme = read_qml("theme/Theme.qml")
        self.assertIn("root.relativeLuminance(root.accent) < 0.175", theme)
        self.assertIn('root.accent = "#38bdf8"', theme)
        self.assertIn('root.accentText = "#000000"', theme)
        self.assertGreaterEqual(contrast("#38bdf8", "#000000"), 4.5)
        self.assertGreaterEqual(contrast("#000000", "#38bdf8"), 4.5)

    def test_studio_theme_card_radius_expression_is_closed(self):
        studio = read_qml("settings/StudioHomeSection.qml")
        radius = re.search(
            r"readonly property int sysRadius:(.*?)\n\s*width: systemFlow\.tileWidth",
            studio,
            re.DOTALL,
        )
        self.assertIsNotNone(radius)
        self.assertEqual(radius.group(1).count("("), radius.group(1).count(")"))

    def test_network_icon_uses_state_glyphs_and_selected_pack(self):
        network = read_qml("services/NetworkService.qml")
        icons = read_qml("services/IconService.qml")
        for slot in (
            "mod.network.wired",
            "mod.network.wifi",
            "mod.network.off",
            "mod.network.searching",
        ):
            self.assertIn(f'"{slot}"', network)
            self.assertEqual(icons.count(f'"{slot}":'), 5)
        self.assertIn('IconService.glyph("mod.network", fallback)', network)
        self.assertIn('id: "mod.network.wired", label: "Wired network"', icons)
        self.assertIn('pack["mod.network.wired"] ?? pack["mod.network"]', icons)
        self.assertIn("papirus-icon-theme", (ROOT / "packages" / "pacman.txt").read_text())
        self.assertIn("adwaita-icon-theme", (ROOT / "packages" / "pacman.txt").read_text())
        self.assertIn("papirus-icon-theme", (ROOT / "packages" / "dnf.txt").read_text())
        self.assertIn("adwaita-icon-theme", (ROOT / "packages" / "dnf.txt").read_text())


if __name__ == "__main__":
    unittest.main()
