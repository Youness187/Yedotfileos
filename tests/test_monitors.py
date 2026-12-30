#!/usr/bin/env python3
"""Tests for home/.config/quickshell/scripts/monitors.py."""

import importlib.util
import pathlib
import unittest


REPO = pathlib.Path(__file__).resolve().parents[1]
SCRIPT = REPO / "home" / ".config" / "quickshell" / "scripts" / "monitors.py"


def load_monitors():
    spec = importlib.util.spec_from_file_location("monitors_mod", SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class MonitorsScriptTest(unittest.TestCase):
    def setUp(self):
        self.mod = load_monitors()

    def test_described_vrr_capable_handling(self):
        base = {
            "name": "DP-1",
            "description": "Demo Display",
            "width": 2560,
            "height": 1440,
            "refreshRate": 144.0,
            "scale": 1.2500001,
            "mirrorOf": "2",
            "availableModes": ["2560x1440@144.00Hz", "2560x1440@144.00Hz"],
        }
        names = {"2": "HDMI-A-1"}

        no_vrr = dict(base, hardwareDetails={"vrrCapable": False})
        out_false = self.mod.described(no_vrr, names)
        self.assertFalse(out_false["vrrCapable"])
        self.assertEqual(out_false["scale"], 1.25)
        self.assertEqual(out_false["mirror"], "HDMI-A-1")
        self.assertEqual(len(out_false["modes"]), 1)

        with_vrr = dict(base, hardwareDetails={"vrrCapable": True})
        self.assertTrue(self.mod.described(with_vrr, names)["vrrCapable"])

        # Missing or malformed hardwareDetails defaults to True.
        self.assertTrue(self.mod.described(dict(base), names)["vrrCapable"])
        self.assertTrue(
            self.mod.described(dict(base, hardwareDetails=None), names)["vrrCapable"]
        )

    def test_rule_chunk_valid_and_invalid(self):
        valid = self.mod.rule_chunk(
            {
                "output": "desc:Demo Display",
                "mode": "2560x1440@144.00",
                "position": "0x0",
                "scale": "auto",
                "vrr": 1,
                "bitdepth": 10,
                "disabled": False,
            }
        )
        self.assertEqual(
            valid,
            'hl.monitor({ output = "desc:Demo Display", disabled = false, '
            'mode = "2560x1440@144.00", position = "0x0", scale = "auto", '
            "vrr = 1, bitdepth = 10 })",
        )

        # Reject missing output, unknown fields, injection chars, bool-as-int.
        self.assertIsNone(self.mod.rule_chunk({"mode": "preferred"}))
        self.assertIsNone(self.mod.rule_chunk({"output": "DP-1", "bogus": 1}))
        self.assertIsNone(self.mod.rule_chunk({"output": 'DP-1"; os.execute("id")'}))
        self.assertIsNone(self.mod.rule_chunk({"output": "DP-1", "vrr": True}))
        self.assertIsNone(self.mod.rule_chunk({"output": "DP-1", "vrr": 9}))


if __name__ == "__main__":
    unittest.main()
