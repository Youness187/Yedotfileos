"""Tests for v2.0.0 release metadata and custom launcher providers."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROVIDERS_SCRIPT = (
    ROOT / "home" / ".config" / "quickshell" / "scripts" / "launcher_providers.py"
)


class TestV2Extensibility(unittest.TestCase):
    def test_version_and_changelog(self):
        version = (ROOT / "VERSION").read_text(encoding="utf-8").strip()
        self.assertEqual(version, "2.0.0")
        changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
        self.assertIn("2.0.0", changelog)

    def test_launcher_providers_init_and_list(self):
        with tempfile.TemporaryDirectory(prefix="yedot-prov-") as tmp:
            env = dict(os.environ, XDG_CONFIG_HOME=tmp)
            init_one = json.loads(
                subprocess.check_output(
                    [sys.executable, str(PROVIDERS_SCRIPT), "init-example"],
                    text=True,
                    env=env,
                )
            )
            self.assertTrue(init_one["ok"])
            self.assertTrue(init_one["created"])

            init_two = json.loads(
                subprocess.check_output(
                    [sys.executable, str(PROVIDERS_SCRIPT), "init-example"],
                    text=True,
                    env=env,
                )
            )
            self.assertTrue(init_two["ok"])
            self.assertFalse(init_two["created"])

            listed = json.loads(
                subprocess.check_output(
                    [sys.executable, str(PROVIDERS_SCRIPT), "list"],
                    text=True,
                    env=env,
                )
            )
            self.assertTrue(listed["ok"])
            self.assertEqual(len(listed["providers"]), 1)
            self.assertEqual(listed["providers"][0]["id"], "bookmarks")
            self.assertGreaterEqual(len(listed["items"]), 1)


if __name__ == "__main__":
    unittest.main()
