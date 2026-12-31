#!/usr/bin/env python3
"""Tests for home/.config/hypr/modules/windowrules.lua."""

import pathlib
import re
import shutil
import subprocess
import unittest


REPO = pathlib.Path(__file__).resolve().parents[1]
WINDOWRULES = REPO / "home" / ".config" / "hypr" / "modules" / "windowrules.lua"


def extract_rule_block(text, name):
    pattern = re.compile(
        r"hl\.window_rule\(\{(?:[^{}]|\{[^{}]*\})*"
        + re.escape(f'"{name}"')
        + r"(?:[^{}]|\{[^{}]*\})*\}\)",
        re.DOTALL,
    )
    match = pattern.search(text)
    return match.group(0) if match else None


class WindowRulesTest(unittest.TestCase):
    def setUp(self):
        self.text = WINDOWRULES.read_text(encoding="utf-8")

    def test_lua_syntax_valid(self):
        luac = shutil.which("luac")
        if not luac:
            self.skipTest("luac is not installed")
        result = subprocess.run(
            [luac, "-p", str(WINDOWRULES)],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, msg=result.stderr or result.stdout)

    def test_openwhispr_overlay_rule_present_and_scoped(self):
        block = extract_rule_block(self.text, "openwhispr-overlays")
        self.assertIsNotNone(block, "openwhispr-overlays window rule missing")

        # Matches OpenWhispr floating overlays while excluding Control Panel.
        class_match = re.search(r'class\s*=\s*"([^"]+)"', block)
        self.assertIsNotNone(class_match)
        class_re = re.compile(class_match.group(1))
        self.assertRegex("open-whispr", class_re)
        self.assertRegex("OpenWhispr", class_re)

        self.assertRegex(block, r"float\s*=\s*true")
        self.assertRegex(block, r'title\s*=\s*"negative:\^\(Control Panel\)\$"')

        # Disables compositor decorations and glass on transparent overlays.
        expected = [
            r"no_blur\s*=\s*true",
            r"no_shadow\s*=\s*true",
            r"no_glow\s*=\s*true",
            r"no_dim\s*=\s*true",
            r"no_anim\s*=\s*true",
            r"border_size\s*=\s*0",
            r"rounding\s*=\s*0",
            r'tag\s*=\s*"\+hyprglass_disabled"',
        ]
        for pattern in expected:
            self.assertRegex(block, pattern)


if __name__ == "__main__":
    unittest.main()
