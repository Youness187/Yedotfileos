#!/usr/bin/env python3
"""Tests for home/.config/quickshell/scripts/health.py."""

import importlib.util
import json
import os
import pathlib
import socket
import subprocess
import sys
import tempfile
import unittest


REPO = pathlib.Path(__file__).resolve().parents[1]
SCRIPT = REPO / "home" / ".config" / "quickshell" / "scripts" / "health.py"


def load_health():
    spec = importlib.util.spec_from_file_location("health_mod", SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class HealthScriptTest(unittest.TestCase):
    def test_health_json_shape(self):
        proc = subprocess.run(
            [sys.executable, str(SCRIPT)],
            capture_output=True,
            text=True,
            timeout=15,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertTrue(data["ok"])
        self.assertIn(data["distro"], ("fedora", "arch", "other"))
        self.assertIsInstance(data["checks"], list)
        self.assertEqual(len(data["checks"]), 14)
        self.assertEqual(data["summary"]["total"], 14)
        capabilities = data["capabilities"]
        self.assertIn(capabilities["formFactor"], ("laptop", "desktop-or-unknown"))
        self.assertIsInstance(capabilities["batteryDetected"], bool)
        self.assertTrue(
            capabilities["monitorCount"] is None
            or isinstance(capabilities["monitorCount"], int)
        )
        self.assertIsInstance(capabilities["gpuVendors"], list)
        for item in data["checks"]:
            for key in ("id", "category", "label", "status", "summary"):
                self.assertIn(key, item)

    def test_redact_text_strips_sensitive_values(self):
        mod = load_health()
        home = os.path.expanduser("~")
        user = os.environ.get("USER") or "alice"
        host = socket.gethostname()
        sample = (
            f"path={home}/secret/file user={user} host={host} "
            "ip=192.168.1.42 ipv6=2001:db8::1 api_key=supersecret123"
        )
        redacted = mod.redact_text(sample)
        self.assertNotIn(home, redacted)
        if len(user) >= 2:
            self.assertNotIn(f"user={user}", redacted)
            self.assertIn("user=<user>", redacted)
        if host and len(host) >= 2 and host.lower() != "localhost":
            self.assertNotIn(host, redacted)
            self.assertIn("<host>", redacted)
        self.assertNotIn("192.168.1.42", redacted)
        self.assertIn("<ip>", redacted)
        self.assertNotIn("2001:db8::1", redacted)
        self.assertIn("<ip6>", redacted)
        self.assertNotIn("supersecret123", redacted)
        self.assertIn("api_key=<redacted>", redacted)

    def test_bundle_redacts_crash_log_and_returns_markdown(self):
        with tempfile.TemporaryDirectory(prefix="yedotfileos-health-") as tmp:
            root = pathlib.Path(tmp)
            state_home = root / "state"
            config_home = root / "config"
            qs_state = state_home / "quickshell"
            qs_state.mkdir(parents=True)
            config_home.mkdir(parents=True)

            home = os.environ.get("HOME") or os.path.expanduser("~")
            user = os.environ.get("USER") or "testuser"
            host = socket.gethostname()
            (qs_state / "crash.log").write_text(
                f"1700000000 exit=1 home={home}/x user={user} host={host} "
                "addr=192.168.1.42 api_key=supersecret123\n",
                encoding="utf-8",
            )

            env = dict(os.environ)
            env["XDG_STATE_HOME"] = str(state_home)
            env["XDG_CONFIG_HOME"] = str(config_home)
            env["USER"] = user

            proc = subprocess.run(
                [sys.executable, str(SCRIPT), "bundle"],
                env=env,
                capture_output=True,
                text=True,
                timeout=20,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            payload = json.loads(proc.stdout)
            self.assertTrue(payload["ok"])
            self.assertIn("version", payload)
            self.assertIn("generatedAt", payload)
            self.assertIsInstance(payload["markdown"], str)
            self.assertIsInstance(payload["data"], dict)

            combined = payload["markdown"] + json.dumps(payload["data"])
            self.assertNotIn(home, combined)
            if len(user) >= 2:
                self.assertNotIn(f"user={user}", combined)
            if host and len(host) >= 2 and host.lower() != "localhost":
                self.assertNotIn(host, combined)
            self.assertNotIn("192.168.1.42", combined)
            self.assertNotIn("supersecret123", combined)
            self.assertIn("<ip>", combined)
            self.assertIn("<redacted>", combined)


if __name__ == "__main__":
    unittest.main()
