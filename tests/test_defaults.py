#!/usr/bin/env python3
"""Isolated tests for home/.config/quickshell/scripts/defaults.py."""

import json
import os
import pathlib
import stat
import subprocess
import sys
import tempfile
import unittest


REPO = pathlib.Path(__file__).resolve().parents[1]
SCRIPT = REPO / "home" / ".config" / "quickshell" / "scripts" / "defaults.py"


def _write_exec(path, body):
    path.write_text(body, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


class DefaultsScriptTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="yedotfileos-defaults-")
        root = pathlib.Path(self.tmp.name)
        self.home = root / "home"
        self.config = root / "config"
        self.state = root / "state"
        self.data = root / "data"
        self.sys_data = root / "sys-data"
        self.bin_dir = root / "bin"
        for folder in (
            self.home,
            self.config,
            self.state,
            self.data / "applications",
            self.sys_data / "xdg-desktop-portal" / "portals",
            self.bin_dir,
        ):
            folder.mkdir(parents=True, exist_ok=True)

        (self.data / "applications" / "demo-browser.desktop").write_text(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=Demo Browser\n"
            "Exec=true %u\n"
            "Categories=Network;WebBrowser;\n"
            "MimeType=x-scheme-handler/http;x-scheme-handler/https;text/html;\n",
            encoding="utf-8",
        )
        (self.data / "applications" / "demo-files.desktop").write_text(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=Demo Files\n"
            "Exec=true %u\n"
            "Categories=System;FileManager;\n"
            "MimeType=inode/directory;\n",
            encoding="utf-8",
        )
        (self.sys_data / "xdg-desktop-portal" / "portals" / "demo.portal").write_text(
            "[portal]\n"
            "DBusName=org.freedesktop.impl.portal.desktop.demo\n"
            "Interfaces=org.freedesktop.impl.portal.FileChooser;\n",
            encoding="utf-8",
        )

        # Stub desktop utilities so tests never touch the host session.
        _write_exec(
            self.bin_dir / "xdg-mime",
            "#!/usr/bin/env python3\n"
            "import os, sys\n"
            "cfg = os.environ['XDG_CONFIG_HOME']\n"
            "path = os.path.join(cfg, 'mimeapps.list')\n"
            "if len(sys.argv) >= 4 and sys.argv[1] == 'query':\n"
            "    mime = sys.argv[3]\n"
            "    if os.path.isfile(path):\n"
            "        for line in open(path, encoding='utf-8'):\n"
            "            if line.startswith(mime + '='):\n"
            "                print(line.split('=', 1)[1].strip().split(';')[0])\n"
            "                sys.exit(0)\n"
            "sys.exit(0)\n",
        )
        _write_exec(
            self.bin_dir / "xdg-settings",
            "#!/usr/bin/env python3\n"
            "import os, sys\n"
            "cfg = os.environ['XDG_CONFIG_HOME']\n"
            "marker = os.path.join(cfg, 'default-browser.txt')\n"
            "if len(sys.argv) >= 4 and sys.argv[1] == 'set':\n"
            "    open(marker, 'w', encoding='utf-8').write(sys.argv[3])\n"
            "elif len(sys.argv) >= 3 and sys.argv[1] == 'get':\n"
            "    if os.path.isfile(marker):\n"
            "        print(open(marker, encoding='utf-8').read().strip())\n"
            "sys.exit(0)\n",
        )
        for stub in ("gio", "systemctl", "busctl", "nautilus"):
            _write_exec(self.bin_dir / stub, "#!/bin/sh\nexit 0\n")

        self.env = dict(os.environ)
        self.env.update(
            {
                "HOME": str(self.home),
                "XDG_CONFIG_HOME": str(self.config),
                "XDG_STATE_HOME": str(self.state),
                "XDG_DATA_HOME": str(self.data),
                "XDG_DATA_DIRS": str(self.sys_data),
                "GTK_USE_PORTAL": "1",
                "PATH": f"{self.bin_dir}:/usr/bin:/bin",
            }
        )

    def tearDown(self):
        self.tmp.cleanup()

    def run_cli(self, *args):
        proc = subprocess.run(
            [sys.executable, str(SCRIPT), *args],
            env=self.env,
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, f"stderr={proc.stderr} out={proc.stdout}")
        return json.loads(proc.stdout)

    def test_list_returns_roles_and_portal(self):
        payload = self.run_cli("list")
        role_ids = {role["id"] for role in payload["roles"]}
        self.assertIn("browser", role_ids)
        self.assertIn("files", role_ids)
        portal_ids = {p["id"] for p in payload["fileChooser"]["portals"]}
        self.assertIn("demo", portal_ids)

    def test_set_browser_files_and_portal_then_verify(self):
        res_browser = self.run_cli("set", "browser", "demo-browser.desktop")
        self.assertTrue(res_browser["ok"])
        self.assertEqual(res_browser["desktopId"], "demo-browser.desktop")

        res_files = self.run_cli("set", "files", "demo-files.desktop")
        self.assertTrue(res_files["ok"])
        self.assertEqual(res_files["desktopId"], "demo-files.desktop")

        res_portal = self.run_cli("set-portal", "demo")
        self.assertTrue(res_portal["ok"])
        self.assertEqual(res_portal["portal"], "demo")

        portal_conf = self.config / "xdg-desktop-portal" / "hyprland-portals.conf"
        self.assertTrue(portal_conf.is_file())
        self.assertIn(
            "org.freedesktop.impl.portal.FileChooser=demo",
            portal_conf.read_text(encoding="utf-8"),
        )

        verified = self.run_cli("verify")
        self.assertTrue(verified["ok"])
        by_id = {c["id"]: c for c in verified["checks"]}
        self.assertTrue(by_id["browser_https"]["ok"])
        self.assertTrue(by_id["browser_xdg"]["ok"])
        self.assertTrue(by_id["files_mime"]["ok"])
        self.assertTrue(by_id["portal_env"]["ok"])
        self.assertIn("files_dbus", by_id)


if __name__ == "__main__":
    unittest.main()
