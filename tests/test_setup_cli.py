#!/usr/bin/env python3
"""Isolated CLI tests for ./setup and home/.local/bin/yedotfileos-shell."""

import json
import os
import pathlib
import signal
import stat
import subprocess
import tarfile
import tempfile
import time
import unittest


REPO = pathlib.Path(__file__).resolve().parents[1]
SETUP = REPO / "setup"
SHELL_WRAPPER = REPO / "home" / ".local" / "bin" / "yedotfileos-shell"


class SetupCliTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="yedotfileos-setup-")
        root = pathlib.Path(self.tmp.name)
        self.home = root / "home"
        self.state = root / "state"
        self.config = root / "config"
        self.data = root / "data"
        self.qs_state = self.state / "quickshell"
        self.yd_state = self.state / "yedotfileos"
        self.hypr_custom = self.config / "hypr" / "custom"
        for folder in (
            self.home,
            self.qs_state,
            self.yd_state,
            self.hypr_custom,
            self.data,
        ):
            folder.mkdir(parents=True, exist_ok=True)

        (self.qs_state / "settings.json").write_text(
            '{"schemaVersion": 2, "uiScale": 110}\n', encoding="utf-8"
        )
        (self.qs_state / "notes.json").write_text('["keep me"]\n', encoding="utf-8")
        (self.hypr_custom / "keybinds.lua").write_text("-- custom\n", encoding="utf-8")

        self.env = dict(os.environ)
        self.env.update(
            {
                "HOME": str(self.home),
                "XDG_STATE_HOME": str(self.state),
                "XDG_CONFIG_HOME": str(self.config),
                "XDG_DATA_HOME": str(self.data),
                "NO_COLOR": "1",
            }
        )

    def tearDown(self):
        self.tmp.cleanup()

    def run_setup(self, *args):
        return subprocess.run(
            ["bash", str(SETUP), *args],
            cwd=str(REPO),
            env=self.env,
            capture_output=True,
            text=True,
            timeout=15,
            check=False,
        )

    def test_recover_dry_run_and_real_move(self):
        settings = self.qs_state / "settings.json"
        notes = self.qs_state / "notes.json"

        dry = self.run_setup("recover", "--dry-run")
        self.assertEqual(dry.returncode, 0, dry.stderr)
        self.assertIn("would move", dry.stdout)
        self.assertTrue(settings.is_file())

        real = self.run_setup("recover")
        self.assertEqual(real.returncode, 0, real.stderr)
        self.assertFalse(settings.exists())
        self.assertTrue(notes.is_file())
        moved = list(self.qs_state.glob("settings.json.recovery-*"))
        self.assertEqual(len(moved), 1)

    def test_export_only_settings_and_import_preview_and_roundtrip(self):
        archive = self.home / "settings-only.tar.gz"
        exp = self.run_setup("export", "--only-settings", str(archive))
        self.assertEqual(exp.returncode, 0, exp.stderr)
        self.assertTrue(archive.is_file())

        with tarfile.open(archive, "r:gz") as tf:
            names = sorted(m.name for m in tf.getmembers() if m.isfile())
        self.assertEqual(names, ["quickshell/settings.json"])

        # Existing file -> [overwrite] preview without touching modified file.
        settings = self.qs_state / "settings.json"
        settings.write_text('{"uiScale": 95}\n', encoding="utf-8")
        preview_overwrite = self.run_setup("import", "--dry-run", str(archive))
        self.assertEqual(preview_overwrite.returncode, 0, preview_overwrite.stderr)
        self.assertIn("[overwrite]", preview_overwrite.stdout)
        self.assertIn("quickshell/settings.json", preview_overwrite.stdout)
        self.assertEqual(settings.read_text(encoding="utf-8"), '{"uiScale": 95}\n')

        # Missing file -> [new] preview.
        settings.unlink()
        preview_new = self.run_setup("import", "--dry-run", str(archive))
        self.assertEqual(preview_new.returncode, 0, preview_new.stderr)
        self.assertIn("[new]", preview_new.stdout)
        self.assertFalse(settings.exists())

        # Round-trip restore recovers original content.
        restored = self.run_setup("import", str(archive))
        self.assertEqual(restored.returncode, 0, restored.stderr)
        self.assertEqual(
            json.loads(settings.read_text(encoding="utf-8"))["uiScale"], 110
        )

    def test_rollback_dry_run_with_and_without_snapshot(self):
        empty = self.run_setup("rollback", "--dry-run")
        self.assertEqual(empty.returncode, 0, empty.stderr)
        self.assertIn("no pre-update snapshot", empty.stdout)

        snapshot = self.yd_state / "pre-update-20261230-120000.tar.gz"
        exp = self.run_setup("export", "--only-settings", str(snapshot))
        self.assertEqual(exp.returncode, 0, exp.stderr)
        (self.yd_state / "last-good-commit").write_text(
            "deadbeefcafebabe\n", encoding="utf-8"
        )

        rb = self.run_setup("rollback", "--dry-run")
        self.assertEqual(rb.returncode, 0, rb.stderr)
        self.assertIn("pre-update-20261230-120000.tar.gz", rb.stdout)
        self.assertIn("[overwrite]", rb.stdout)
        self.assertIn("deadbeefcafebabe", rb.stdout)

    def test_shell_watchdog_status(self):
        (self.qs_state / "crash.log").write_text("1000 exit=1\n", encoding="utf-8")
        proc = subprocess.run(
            ["bash", str(SHELL_WRAPPER), "--status"],
            env=self.env,
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        status = json.loads(proc.stdout)
        self.assertIn("running", status)
        self.assertIn("pid", status)
        self.assertEqual(status["recentCrashes"], 0)
        self.assertEqual(status["totalCrashes"], 1)


    def _make_fake_shell_env(self):
        bin_dir = pathlib.Path(self.tmp.name) / "fake-bin"
        bin_dir.mkdir(exist_ok=True)
        pid_file = self.qs_state / "fake-qs.pids"
        pid_file.write_text("", encoding="utf-8")

        def write_exec(name, content):
            path = bin_dir / name
            path.write_text(content, encoding="utf-8")
            path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
            return path

        qs_bin = write_exec(
            "qs",
            "#!/usr/bin/env bash\n"
            'echo "$$" >> "$FAKE_QS_PIDS"\n'
            "exec sleep 60\n",
        )
        write_exec(
            "pgrep",
            "#!/usr/bin/env python3\n"
            "import os, pathlib, sys\n"
            "args = sys.argv[1:]\n"
            'if "-x" not in args:\n'
            "    sys.exit(1)\n"
            'name = args[args.index("-x") + 1]\n'
            'if name != "qs":\n'
            "    sys.exit(1)\n"
            'pid_file = pathlib.Path(os.environ["FAKE_QS_PIDS"])\n'
            "alive = []\n"
            "for line in pid_file.read_text(encoding='utf-8').splitlines():\n"
            "    if not line.strip().isdigit():\n"
            "        continue\n"
            "    pid = int(line.strip())\n"
            "    try:\n"
            '        stat_text = pathlib.Path(f"/proc/{pid}/stat").read_text(encoding="utf-8")\n'
            '        state = stat_text.rsplit(") ", 1)[1].split()[0]\n'
            '        if state != "Z":\n'
            "            alive.append(str(pid))\n"
            "    except OSError:\n"
            "        pass\n"
            "if alive:\n"
            '    print("\\n".join(alive))\n'
            "    sys.exit(0)\n"
            "sys.exit(1)\n",
        )
        write_exec(
            "pkill",
            "#!/usr/bin/env python3\n"
            "import os, pathlib, signal, sys\n"
            "args = sys.argv[1:]\n"
            "sig = signal.SIGTERM\n"
            'if args and args[0].startswith("-") and args[0] != "-x":\n'
            '    flag = args.pop(0).lstrip("-")\n'
            '    if flag in ("9", "KILL"):\n'
            "        sig = signal.SIGKILL\n"
            '    elif flag in ("15", "TERM"):\n'
            "        sig = signal.SIGTERM\n"
            'if "-x" not in args:\n'
            "    sys.exit(1)\n"
            'name = args[args.index("-x") + 1]\n'
            'if name != "qs":\n'
            "    sys.exit(1)\n"
            'pid_file = pathlib.Path(os.environ["FAKE_QS_PIDS"])\n'
            "killed = False\n"
            "for line in pid_file.read_text(encoding='utf-8').splitlines():\n"
            "    if not line.strip().isdigit():\n"
            "        continue\n"
            "    pid = int(line.strip())\n"
            "    try:\n"
            '        stat_text = pathlib.Path(f"/proc/{pid}/stat").read_text(encoding="utf-8")\n'
            '        state = stat_text.rsplit(") ", 1)[1].split()[0]\n'
            '        if state != "Z":\n'
            "            os.kill(pid, sig)\n"
            "            killed = True\n"
            "    except OSError:\n"
            "        pass\n"
            "sys.exit(0 if killed else 1)\n",
        )

        env = dict(self.env)
        env["PATH"] = f"{bin_dir}:{env.get('PATH', '')}"
        env["FAKE_QS_PIDS"] = str(pid_file)
        return env, pid_file, qs_bin

    @staticmethod
    def _live_pids(pid_file):
        alive = []
        for line in pid_file.read_text(encoding="utf-8").splitlines():
            if not line.strip().isdigit():
                continue
            pid = int(line.strip())
            try:
                stat_text = pathlib.Path(f"/proc/{pid}/stat").read_text(
                    encoding="utf-8"
                )
                state = stat_text.rsplit(") ", 1)[1].split()[0]
                if state != "Z":
                    alive.append(pid)
            except OSError:
                pass
        return alive

    def _wait_for_live_count(self, pid_file, count, timeout=5.0, exclude=None):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            alive = self._live_pids(pid_file)
            if len(alive) == count and (exclude is None or alive[0] != exclude):
                return alive
            time.sleep(0.05)
        self.fail(
            f"Timed out waiting for {count} stub qs pid(s), got {self._live_pids(pid_file)}"
        )

    def _stop_procs(self, procs, pid_file):
        for proc in procs:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=3)
        for pid in self._live_pids(pid_file):
            try:
                os.kill(pid, signal.SIGKILL)
            except OSError:
                pass

    def test_shell_watchdog_restart_single_instance_and_no_crash_log(self):
        env, pid_file, _ = self._make_fake_shell_env()
        procs = []
        try:
            watchdog = subprocess.Popen(
                ["bash", str(SHELL_WRAPPER)],
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            procs.append(watchdog)

            first = self._wait_for_live_count(pid_file, 1)[0]

            for _ in range(2):
                res = subprocess.run(
                    ["bash", str(SHELL_WRAPPER), "--restart"],
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=10,
                    check=False,
                )
                self.assertEqual(res.returncode, 0, res.stderr)

            after = self._wait_for_live_count(pid_file, 1, exclude=first)
            self.assertEqual(len(after), 1)
            self.assertNotEqual(after[0], first)

            # A second watchdog exits immediately without spawning a duplicate.
            dup = subprocess.run(
                ["bash", str(SHELL_WRAPPER)],
                env=env,
                capture_output=True,
                text=True,
                timeout=5,
                check=False,
            )
            self.assertEqual(dup.returncode, 0, dup.stderr)
            time.sleep(0.5)
            self.assertEqual(self._live_pids(pid_file), after)
            self.assertFalse((self.qs_state / "crash.log").exists())
        finally:
            self._stop_procs(procs, pid_file)

    def test_shell_watchdog_skips_duplicate_when_external_qs_running(self):
        env, pid_file, qs_bin = self._make_fake_shell_env()
        procs = []
        try:
            ext_qs = subprocess.Popen(
                [str(qs_bin)],
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            procs.append(ext_qs)
            initial = self._wait_for_live_count(pid_file, 1)

            watchdog = subprocess.Popen(
                ["bash", str(SHELL_WRAPPER)],
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            procs.append(watchdog)

            time.sleep(1.2)
            self.assertEqual(self._live_pids(pid_file), initial)
        finally:
            self._stop_procs(procs, pid_file)


if __name__ == "__main__":
    unittest.main()
