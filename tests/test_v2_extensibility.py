"""Tests for release metadata and custom launcher providers."""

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
        self.assertEqual(version, "3.0.0")
        changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
        self.assertIn("## [v3.0.0]", changelog)
        self.assertIn("## [v2.0.0]", changelog)
        readme = (ROOT / "README.md").read_text(encoding="utf-8")
        self.assertIn("# Yedotfileos v3.0.0", readme)
        self.assertIn("Version 3.0.0", readme)
        self.assertIn("Currently at v3.0.0", readme)
        system = (
            ROOT / "home" / ".config" / "quickshell" / "settings" / "SystemSection.qml"
        ).read_text(encoding="utf-8")
        self.assertIn("Version 3 & Updates", system)
        self.assertIn("Yedotfileos v3.0.0", system)
        for relative in (
            "home/.config/quickshell/settings/AppearanceSection.qml",
            "home/.config/quickshell/settings/StudioHomeSection.qml",
        ):
            source = (ROOT / relative).read_text(encoding="utf-8")
            self.assertIn("v3.0.0", source)

    def test_support_matrix_matches_documented_minimums(self):
        matrix = (ROOT / "docs" / "support-matrix.md").read_text(encoding="utf-8")
        readme = (ROOT / "README.md").read_text(encoding="utf-8")
        self.assertIn("| Hyprland | 0.56 or newer |", matrix)
        self.assertIn("| Quickshell | 0.3 or newer |", matrix)
        self.assertIn("Hyprland 0.56+", readme)
        self.assertIn("Quickshell 0.3+", readme)
        self.assertIn("do not boot a compositor", matrix)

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

            validated = json.loads(
                subprocess.check_output(
                    [sys.executable, str(PROVIDERS_SCRIPT), "validate"],
                    text=True,
                    env=env,
                )
            )
            self.assertTrue(validated["ok"])
            self.assertEqual(validated["providers"][0]["file"], "bookmarks.json")

    def test_provider_validator_reports_errors_without_running_scripts(self):
        with tempfile.TemporaryDirectory(prefix="yedot-prov-") as tmp:
            env = dict(os.environ, XDG_CONFIG_HOME=tmp)
            directory = Path(tmp) / "yedotfileos" / "providers"
            directory.mkdir(parents=True)
            (directory / "broken.json").write_text(
                '{"schemaVersion": 9, "items": [{"name": "Bad", "exec": "x", "url": "y"}]}\n',
                encoding="utf-8",
            )
            script = directory / "should-not-run.py"
            marker = Path(tmp) / "script-ran"
            script.write_text(
                f"#!/bin/sh\ntouch '{marker}'\nexit 0\n", encoding="utf-8"
            )
            script.chmod(0o755)

            proc = subprocess.run(
                [sys.executable, str(PROVIDERS_SCRIPT), "validate"],
                text=True,
                capture_output=True,
                env=env,
                check=False,
            )
            self.assertEqual(proc.returncode, 1)
            payload = json.loads(proc.stdout)
            self.assertFalse(payload["ok"])
            errors = payload["providers"][0]["errors"]
            self.assertTrue(any("schemaVersion" in error for error in errors))
            self.assertTrue(any("exactly one" in error for error in errors))
            self.assertFalse(marker.exists())


if __name__ == "__main__":
    unittest.main()
