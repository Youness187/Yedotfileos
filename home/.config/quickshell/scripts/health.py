#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   H E A L T H                                                            │
# │   feature health · distro-aware dependency and session diagnostics       │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""On-demand desktop health probe emitting a single JSON report on stdout.

Pure Python 3 stdlib with 2-second subprocess timeouts; safe to run in
headless or sandbox environments without Wayland, D-Bus, or systemd.
"""

from datetime import datetime, timezone
import configparser
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys


XDG_CONFIG_HOME = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
XDG_DATA_HOME = os.environ.get("XDG_DATA_HOME") or os.path.expanduser(
    "~/.local/share"
)
XDG_DATA_DIRS = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"

FEDORA_IDS = {
    "fedora",
    "nobara",
    "rhel",
    "centos",
    "bazzite",
    "ultramarine",
    "almalinux",
    "rocky",
}
ARCH_IDS = {
    "arch",
    "cachyos",
    "endeavouros",
    "manjaro",
    "garuda",
    "arcolinux",
}


def run_cmd(cmd, timeout=2):
    """Run a command with a strict timeout; return (rc, out, err) or None."""
    if not cmd or not shutil.which(cmd[0]):
        return None
    try:
        proc = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, (proc.stdout or "").strip(), (proc.stderr or "").strip()
    except (OSError, subprocess.SubprocessError):
        return None


def detect_distro():
    """Return distro family: 'fedora', 'arch', or 'other'."""
    os_release = "/etc/os-release"
    if not os.path.isfile(os_release):
        return "other"
    values = {}
    try:
        with open(os_release, encoding="utf-8") as handle:
            for raw in handle:
                line = raw.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                key, val = line.split("=", 1)
                values[key.strip()] = val.strip().strip('"').strip("'").lower()
    except OSError:
        return "other"
    tokens = []
    if values.get("ID"):
        tokens.append(values["ID"])
    if values.get("ID_LIKE"):
        tokens.extend(values["ID_LIKE"].split())
    for token in tokens:
        if token in FEDORA_IDS:
            return "fedora"
        if token in ARCH_IDS:
            return "arch"
    return "other"


def pkg_hint(distro, fedora_pkgs, arch_pkgs):
    if distro == "fedora":
        return f"sudo dnf install {' '.join(fedora_pkgs)}"
    if distro == "arch":
        return f"sudo pacman -S {' '.join(arch_pkgs)}"
    return f"Install: {', '.join(fedora_pkgs)}"


def make_check(cid, category, label, status, summary, detail="", fix_hint=""):
    return {
        "id": cid,
        "category": category,
        "label": label,
        "status": status,
        "summary": summary,
        "detail": detail,
        "fixHint": fix_hint,
    }


def tilde(path):
    home = os.path.expanduser("~")
    if path == home:
        return "~"
    if path.startswith(home + os.sep):
        return "~" + path[len(home):]
    return path


def read_ini_section(path, section):
    parser = configparser.ConfigParser(interpolation=None)
    parser.optionxform = str
    try:
        with open(path, encoding="utf-8") as handle:
            parser.read_file(handle)
    except (OSError, configparser.Error):
        return {}
    if not parser.has_section(section):
        return {}
    return dict(parser.items(section))


def parse_version(text):
    match = re.search(r"\b\d+\.\d+(?:\.\d+)?\b", text or "")
    return match.group(0) if match else ""


def is_running(name):
    res = run_cmd(["pgrep", "-x", name])
    return bool(res and res[0] == 0)


def check_hyprland(distro):
    hyprctl = shutil.which("hyprctl")
    if not hyprctl:
        return make_check(
            "hyprland",
            "core",
            "Hyprland",
            "missing",
            "hyprctl not found",
            "The Hyprland compositor binary/control tool is not on PATH.",
            pkg_hint(distro, ["hyprland"], ["hyprland"]),
        )
    res = run_cmd(["hyprctl", "version"])
    ver = parse_version(res[1]) if res and res[0] == 0 else ""
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    if not sig:
        summary = f"Installed ({ver})" if ver else "Installed (no active session)"
        return make_check(
            "hyprland",
            "core",
            "Hyprland",
            "warn",
            summary,
            "HYPRLAND_INSTANCE_SIGNATURE is unset (not inside a Hyprland session).",
            "",
        )
    summary = f"Running ({ver})" if ver else "Running"
    return make_check(
        "hyprland",
        "core",
        "Hyprland",
        "ok",
        summary,
        "hyprctl is available and HYPRLAND_INSTANCE_SIGNATURE is active.",
    )


def check_quickshell(distro):
    qs = shutil.which("qs")
    if not qs:
        return make_check(
            "quickshell",
            "core",
            "Quickshell",
            "missing",
            "qs not found",
            "The Quickshell runtime (qs) is required for the bar, island, and panels.",
            pkg_hint(distro, ["quickshell"], ["quickshell"]),
        )
    res = run_cmd(["qs", "--version"])
    ver = ""
    if res and res[0] == 0 and res[1]:
        ver = res[1].splitlines()[0].strip()
    summary = ver if ver else "Installed"
    return make_check(
        "quickshell",
        "core",
        "Quickshell",
        "ok",
        summary,
        f"Binary found at {qs}.",
    )


def portal_dirs():
    candidates = ["/usr/share/xdg-desktop-portal/portals"]
    for root in (XDG_DATA_HOME, *XDG_DATA_DIRS.split(":")):
        if root:
            candidates.append(os.path.join(root, "xdg-desktop-portal", "portals"))
    return list(dict.fromkeys(candidates))


def check_portals(distro):
    backends = []
    for folder in portal_dirs():
        if not os.path.isdir(folder):
            continue
        try:
            names = sorted(os.listdir(folder))
        except OSError:
            continue
        for name in names:
            if not name.endswith(".portal"):
                continue
            portal_id = name[:-7]
            if portal_id in backends:
                continue
            props = read_ini_section(os.path.join(folder, name), "portal")
            ifaces = [
                part.strip()
                for part in props.get("Interfaces", "").split(";")
                if part.strip()
            ]
            if "org.freedesktop.impl.portal.FileChooser" in ifaces:
                backends.append(portal_id)

    conf_path = os.path.join(
        XDG_CONFIG_HOME, "xdg-desktop-portal", "hyprland-portals.conf"
    )
    pref = read_ini_section(conf_path, "preferred")
    chosen = pref.get("org.freedesktop.impl.portal.FileChooser", "").strip()
    gtk_portal = os.environ.get("GTK_USE_PORTAL", "")

    svc_state = "unknown"
    res = run_cmd(["systemctl", "--user", "is-active", "xdg-desktop-portal"])
    if res is not None:
        out = (res[1] or res[2]).strip()
        if res[0] == 0 and out:
            svc_state = out
        elif out in {"inactive", "failed", "deactivating", "activating"}:
            svc_state = out
        else:
            svc_state = "unreachable"

    details = []
    if backends:
        details.append(f"FileChooser backends: {', '.join(backends)}")
    else:
        details.append("No FileChooser .portal backends found")
    if chosen:
        details.append(f"hyprland-portals.conf selects {chosen}")
    elif os.path.isfile(conf_path):
        details.append("hyprland-portals.conf present (no FileChooser override)")
    else:
        details.append("~/.config/xdg-desktop-portal/hyprland-portals.conf missing")
    details.append(f"GTK_USE_PORTAL={gtk_portal or 'unset'}")
    if svc_state in {"active", "inactive", "failed", "activating", "deactivating"}:
        details.append(f"xdg-desktop-portal service: {svc_state}")
    elif svc_state == "unreachable":
        details.append("user systemd unreachable")

    if not backends:
        return make_check(
            "portals",
            "core",
            "Desktop portals",
            "missing",
            "No FileChooser portal backend",
            "; ".join(details) + ".",
            pkg_hint(
                distro,
                ["xdg-desktop-portal", "xdg-desktop-portal-gtk"],
                ["xdg-desktop-portal", "xdg-desktop-portal-gtk"],
            ),
        )

    issues = []
    fix_hint = ""
    if svc_state in {"inactive", "failed"}:
        issues.append(f"service {svc_state}")
        fix_hint = "systemctl --user restart xdg-desktop-portal"
    if gtk_portal != "1":
        issues.append("GTK_USE_PORTAL unset")
        if not fix_hint:
            fix_hint = "export GTK_USE_PORTAL=1"

    if issues:
        return make_check(
            "portals",
            "core",
            "Desktop portals",
            "warn",
            ", ".join(issues),
            "; ".join(details) + ". Set hl.env('GTK_USE_PORTAL', '1') in env.lua.",
            fix_hint,
        )

    return make_check(
        "portals",
        "core",
        "Desktop portals",
        "ok",
        f"{len(backends)} FileChooser backend(s) ready",
        "; ".join(details) + ".",
    )


def check_filemanager_dbus(distro):
    svc_path = os.path.join(
        XDG_DATA_HOME, "dbus-1", "services", "org.freedesktop.FileManager1.service"
    )
    has_svc = os.path.isfile(svc_path)
    has_gi = importlib.util.find_spec("gi") is not None

    if has_svc and has_gi:
        return make_check(
            "filemanager_dbus",
            "core",
            "FileManager1 D-Bus",
            "ok",
            "Override and PyGObject ready",
            f"Found {tilde(svc_path)} and Python 'gi' module.",
        )

    if not has_gi and not has_svc:
        return make_check(
            "filemanager_dbus",
            "core",
            "FileManager1 D-Bus",
            "missing",
            "Service override and Python gi missing",
            "Browser 'Show in folder' needs org.freedesktop.FileManager1 "
            "and python-gobject.",
            pkg_hint(distro, ["python3-gobject"], ["python-gobject"]),
        )

    if not has_gi:
        return make_check(
            "filemanager_dbus",
            "core",
            "FileManager1 D-Bus",
            "warn",
            "Python gi module missing",
            f"Found {tilde(svc_path)}, but PyGObject ('gi') is not installed.",
            pkg_hint(distro, ["python3-gobject"], ["python-gobject"]),
        )

    return make_check(
        "filemanager_dbus",
        "core",
        "FileManager1 D-Bus",
        "warn",
        "D-Bus override not configured",
        f"Python 'gi' is available, but {tilde(svc_path)} is absent. "
        "Pick a file manager in Settings -> Default Apps to generate it.",
        "",
    )


def check_audio(distro):
    if not shutil.which("wpctl"):
        return make_check(
            "audio",
            "core",
            "Audio (PipeWire)",
            "missing",
            "wpctl not found",
            "WirePlumber/PipeWire CLI (wpctl) is missing.",
            pkg_hint(distro, ["wireplumber", "pipewire"], ["wireplumber", "pipewire"]),
        )
    res = run_cmd(["wpctl", "status"])
    if res and res[0] == 0:
        return make_check(
            "audio",
            "core",
            "Audio (PipeWire)",
            "ok",
            "wpctl connected",
            "WirePlumber and PipeWire answered wpctl status.",
        )
    return make_check(
        "audio",
        "core",
        "Audio (PipeWire)",
        "warn",
        "wpctl installed (daemon unreachable)",
        "Could not query PipeWire/WirePlumber in this environment.",
        "systemctl --user start wireplumber",
    )


def check_network(distro):
    if not shutil.which("nmcli"):
        return make_check(
            "network",
            "core",
            "Network (NetworkManager)",
            "missing",
            "nmcli not found",
            "NetworkManager CLI (nmcli) is missing.",
            pkg_hint(distro, ["NetworkManager"], ["networkmanager"]),
        )
    res = run_cmd(["nmcli", "-t", "-f", "STATE", "general"])
    if res and res[0] == 0:
        state = res[1].splitlines()[0].strip() if res[1] else "running"
        return make_check(
            "network",
            "core",
            "Network (NetworkManager)",
            "ok",
            f"Ready ({state})",
            "NetworkManager answered nmcli.",
        )
    return make_check(
        "network",
        "core",
        "Network (NetworkManager)",
        "warn",
        "nmcli installed (service unreachable)",
        "Could not reach NetworkManager daemon in this environment.",
        "sudo systemctl enable --now NetworkManager",
    )


def check_clipboard(distro):
    has_copy = bool(shutil.which("wl-copy"))
    has_paste = bool(shutil.which("wl-paste"))
    hint = pkg_hint(distro, ["wl-clipboard"], ["wl-clipboard"])
    if has_copy and has_paste:
        return make_check(
            "clipboard",
            "core",
            "Clipboard",
            "ok",
            "wl-copy and wl-paste ready",
            "Wayland clipboard utilities are installed.",
        )
    if has_copy or has_paste:
        missing = "wl-paste" if has_copy else "wl-copy"
        return make_check(
            "clipboard",
            "core",
            "Clipboard",
            "warn",
            f"{missing} missing",
            "Both wl-copy and wl-paste are required for clipboard history.",
            hint,
        )
    return make_check(
        "clipboard",
        "core",
        "Clipboard",
        "missing",
        "wl-clipboard missing",
        "Neither wl-copy nor wl-paste is installed.",
        hint,
    )


def check_wallpaper(distro):
    has_cli = bool(shutil.which("awww"))
    has_daemon = bool(shutil.which("awww-daemon"))
    hint = pkg_hint(distro, ["awww"], ["awww"])
    copr = " (Fedora COPR: scottames/awww)." if distro == "fedora" else "."
    if has_cli and has_daemon:
        running = is_running("awww-daemon")
        detail = (
            "awww and awww-daemon installed; daemon is running."
            if running
            else "awww and awww-daemon installed; daemon is not running now."
        )
        return make_check(
            "wallpaper",
            "core",
            "Wallpaper daemon",
            "ok",
            "awww ready" if running else "Installed",
            detail,
        )
    if has_cli or has_daemon:
        missing = "awww-daemon" if has_cli else "awww"
        return make_check(
            "wallpaper",
            "core",
            "Wallpaper daemon",
            "warn",
            f"{missing} missing",
            f"Incomplete awww installation{copr}",
            hint,
        )
    return make_check(
        "wallpaper",
        "core",
        "Wallpaper daemon",
        "missing",
        "awww not found",
        f"Wallpaper transitions and palette extraction use awww{copr}",
        hint,
    )


def check_nerdfont(distro):
    if not shutil.which("fc-list"):
        return make_check(
            "nerdfont",
            "core",
            "Nerd Font glyphs",
            "missing",
            "fc-list not found",
            "fontconfig is missing; cannot verify Nerd Font installation.",
            "./setup fonts",
        )
    res = run_cmd(["fc-list", ":", "family"])
    if not res or res[0] != 0:
        return make_check(
            "nerdfont",
            "core",
            "Nerd Font glyphs",
            "warn",
            "fc-list failed",
            "Could not query fontconfig cache.",
            "./setup fonts",
        )
    families = [line.strip() for line in res[1].splitlines() if line.strip()]
    lower_map = [(fam.lower(), fam) for fam in families]
    for key, fam in lower_map:
        if "jetbrainsmono nerd font" in key:
            return make_check(
                "nerdfont",
                "core",
                "Nerd Font glyphs",
                "ok",
                "JetBrainsMono Nerd Font",
                f"Detected {fam} via fc-list.",
            )
    for key, fam in lower_map:
        if "symbols nerd font" in key or "nerd font" in key:
            return make_check(
                "nerdfont",
                "core",
                "Nerd Font glyphs",
                "ok",
                "Nerd Font installed",
                f"Detected {fam} (JetBrainsMono Nerd Font recommended).",
            )
    return make_check(
        "nerdfont",
        "core",
        "Nerd Font glyphs",
        "missing",
        "No Nerd Font detected",
        "Bar, launcher, and settings icons need JetBrainsMono Nerd Font.",
        "./setup fonts",
    )


def check_bluetooth(distro):
    if not shutil.which("bluetoothctl"):
        return make_check(
            "bluetooth",
            "optional",
            "Bluetooth",
            "missing",
            "bluez not installed",
            "bluetoothctl is missing; Bluetooth panel controls stay unavailable.",
            pkg_hint(distro, ["bluez"], ["bluez", "bluez-utils"]),
        )

    soft_blocked = False
    hard_blocked = False
    rfkill_res = run_cmd(["rfkill", "list", "bluetooth"])
    if rfkill_res and rfkill_res[0] == 0:
        text = rfkill_res[1].lower()
        hard_blocked = "hard blocked: yes" in text
        soft_blocked = "soft blocked: yes" in text

    if hard_blocked:
        return make_check(
            "bluetooth",
            "optional",
            "Bluetooth",
            "warn",
            "Hard blocked",
            "Bluetooth radio is blocked by a hardware switch or firmware.",
            "",
        )
    if soft_blocked:
        return make_check(
            "bluetooth",
            "optional",
            "Bluetooth",
            "warn",
            "Soft blocked",
            "Bluetooth radio is disabled by rfkill.",
            "rfkill unblock bluetooth",
        )

    bt_res = run_cmd(["bluetoothctl", "show"])
    if bt_res and bt_res[0] == 0:
        powered = "Powered: yes" in bt_res[1]
        return make_check(
            "bluetooth",
            "optional",
            "Bluetooth",
            "ok",
            "Ready (powered on)" if powered else "Ready (powered off)",
            "BlueZ controller responded to bluetoothctl.",
        )

    return make_check(
        "bluetooth",
        "optional",
        "Bluetooth",
        "warn",
        "Controller unavailable",
        "bluetoothctl is installed, but bluetoothd or an adapter did not answer.",
        "sudo systemctl enable --now bluetooth",
    )


def check_capture(distro):
    required = ["grim", "slurp", "satty"]
    present = [tool for tool in required if shutil.which(tool)]
    missing = [tool for tool in required if tool not in present]

    extras = []
    if shutil.which("tesseract"):
        extras.append("tesseract")
    recorders = [r for r in ("wl-screenrec", "wf-recorder") if shutil.which(r)]
    extras.extend(recorders)
    extra_text = (
        f"Extras available: {', '.join(extras)}."
        if extras
        else "Optional extras absent: tesseract, wl-screenrec/wf-recorder."
    )

    if not missing:
        return make_check(
            "capture",
            "optional",
            "Capture & annotation",
            "ok",
            "grim, slurp, satty ready",
            extra_text,
        )
    if not present:
        return make_check(
            "capture",
            "optional",
            "Capture & annotation",
            "missing",
            "Capture tools missing",
            f"Missing grim, slurp, and satty. {extra_text}",
            pkg_hint(distro, missing, missing),
        )
    return make_check(
        "capture",
        "optional",
        "Capture & annotation",
        "warn",
        f"Missing {', '.join(missing)}",
        f"Found {', '.join(present)}. {extra_text}",
        pkg_hint(distro, missing, missing),
    )


def check_brightness(distro):
    has_bl = bool(shutil.which("brightnessctl"))
    has_ddc = bool(shutil.which("ddcutil"))
    if not has_bl and not has_ddc:
        return make_check(
            "brightness",
            "optional",
            "Brightness control",
            "missing",
            "No brightness backend",
            "Install brightnessctl (laptop panels) and/or ddcutil (external monitors).",
            pkg_hint(
                distro,
                ["brightnessctl", "ddcutil"],
                ["brightnessctl", "ddcutil"],
            ),
        )
    found = []
    details = []
    if has_bl:
        found.append("brightnessctl")
        details.append("brightnessctl installed for internal backlights")
    if has_ddc:
        found.append("ddcutil")
        if os.path.isdir("/sys/module/i2c_dev"):
            details.append("ddcutil installed and i2c_dev kernel module loaded")
        else:
            details.append("ddcutil installed (i2c_dev kernel module not loaded)")
    return make_check(
        "brightness",
        "optional",
        "Brightness control",
        "ok",
        " + ".join(found),
        "; ".join(details) + ".",
    )


def check_nightlight(distro):
    if not shutil.which("hyprsunset"):
        return make_check(
            "nightlight",
            "optional",
            "Night light",
            "missing",
            "hyprsunset not found",
            "Warm colour temperature shifting requires hyprsunset.",
            pkg_hint(distro, ["hyprsunset"], ["hyprsunset"]),
        )
    active = is_running("hyprsunset")
    return make_check(
        "nightlight",
        "optional",
        "Night light",
        "ok",
        "Active" if active else "Installed",
        "hyprsunset is running." if active else "hyprsunset is ready when enabled.",
    )


def check_pass(distro):
    has_pass = bool(shutil.which("pass"))
    has_gpg = bool(shutil.which("gpg"))
    store_raw = os.environ.get("PASSWORD_STORE_DIR") or "~/.password-store"
    store_path = os.path.expanduser(store_raw)
    initialized = os.path.isfile(os.path.join(store_path, ".gpg-id"))

    if not has_pass:
        return make_check(
            "pass",
            "optional",
            "Password store (pass)",
            "missing",
            "pass not installed",
            "Launcher password mode (*) requires pass and GnuPG.",
            pkg_hint(distro, ["pass", "gnupg2"], ["pass", "gnupg"]),
        )
    if not has_gpg:
        return make_check(
            "pass",
            "optional",
            "Password store (pass)",
            "warn",
            "gpg not installed",
            "pass is installed, but GnuPG (gpg) is missing.",
            pkg_hint(distro, ["gnupg2"], ["gnupg"]),
        )
    if not initialized:
        return make_check(
            "pass",
            "optional",
            "Password store (pass)",
            "warn",
            "Installed (not initialized)",
            f"No .gpg-id found in {tilde(store_path)}.",
            "pass init <gpg-key-id>",
        )
    return make_check(
        "pass",
        "optional",
        "Password store (pass)",
        "ok",
        "Initialized",
        f"Password store ready at {tilde(store_path)}.",
    )


def main():
    distro = detect_distro()
    checks = [
        check_hyprland(distro),
        check_quickshell(distro),
        check_portals(distro),
        check_filemanager_dbus(distro),
        check_audio(distro),
        check_network(distro),
        check_clipboard(distro),
        check_wallpaper(distro),
        check_nerdfont(distro),
        check_bluetooth(distro),
        check_capture(distro),
        check_brightness(distro),
        check_nightlight(distro),
        check_pass(distro),
    ]
    counts = {"ok": 0, "warn": 0, "missing": 0, "total": len(checks)}
    for item in checks:
        counts[item["status"]] += 1
    payload = {
        "ok": True,
        "distro": distro,
        "checkedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "summary": counts,
        "checks": checks,
    }
    print(json.dumps(payload))
    return 0


if __name__ == "__main__":
    sys.exit(main())
