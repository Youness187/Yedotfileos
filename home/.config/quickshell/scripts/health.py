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
import getpass
import importlib.util
import ipaddress
import json
import os
import platform
import re
import shutil
import socket
import subprocess
import sys


XDG_CONFIG_HOME = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
XDG_STATE_HOME = os.environ.get("XDG_STATE_HOME") or os.path.expanduser(
    "~/.local/state"
)
XDG_DATA_HOME = os.environ.get("XDG_DATA_HOME") or os.path.expanduser(
    "~/.local/share"
)
XDG_DATA_DIRS = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"

SECRET_RE = re.compile(
    r"""(?i)\b(token|password|secret|apikey|api_key|bearer)"""
    r"""([=:\s]+)(["']?)([^\s&,"';]+)\3"""
)
IPV4_RE = re.compile(r"\b(?:\d{1,3}\.){3}\d{1,3}\b")
IPV6_RE = re.compile(
    r"(?<![A-Za-z0-9:])(?:[0-9a-fA-F]{0,4}:){2,7}[0-9a-fA-F]{0,4}"
    r"(?:%[A-Za-z0-9._-]+)?(?![A-Za-z0-9:])"
)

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


def gather_checks(distro):
    return [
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


def _replace_ipv4(match):
    raw = match.group(0)
    parts = raw.split(".")
    if all(0 <= int(part) <= 255 for part in parts):
        return "<ip>"
    return raw


def _replace_ipv6(match):
    raw = match.group(0)
    candidate = raw.split("%", 1)[0]
    if ":" not in candidate or candidate == ":":
        return raw
    try:
        ipaddress.IPv6Address(candidate)
    except ValueError:
        return raw
    return "<ip6>"


def _word_pattern(value):
    return re.compile(
        r"(?<![A-Za-z0-9_])" + re.escape(value) + r"(?![A-Za-z0-9_])",
        re.IGNORECASE,
    )


def redact_text(text):
    """Strip personal paths, user/host names, IPs, and secret tokens."""
    if not text:
        return text
    out = str(text)
    out = SECRET_RE.sub(r"\1\2\3<redacted>\3", out)

    homes = []
    for candidate in (os.environ.get("HOME", ""), os.path.expanduser("~")):
        cleaned = candidate.rstrip("/")
        if cleaned and cleaned != "/" and cleaned not in homes:
            homes.append(cleaned)
    for home in sorted(homes, key=len, reverse=True):
        out = out.replace(home, "~")

    hosts = []
    for getter in (socket.gethostname, socket.getfqdn):
        try:
            host = (getter() or "").strip()
        except OSError:
            host = ""
        if host and len(host) >= 2 and host.lower() != "localhost":
            if host not in hosts:
                hosts.append(host)
    for host in sorted(hosts, key=len, reverse=True):
        out = _word_pattern(host).sub("<host>", out)

    users = []
    env_user = (os.environ.get("USER") or "").strip()
    if env_user:
        users.append(env_user)
    try:
        pw_user = (getpass.getuser() or "").strip()
        if pw_user and pw_user not in users:
            users.append(pw_user)
    except (KeyError, OSError):
        pass
    for user in sorted(users, key=len, reverse=True):
        if len(user) >= 2:
            out = _word_pattern(user).sub("<user>", out)

    out = IPV4_RE.sub(_replace_ipv4, out)
    out = IPV6_RE.sub(_replace_ipv6, out)
    return out


def redact_obj(value):
    if isinstance(value, str):
        return redact_text(value)
    if isinstance(value, list):
        return [redact_obj(item) for item in value]
    if isinstance(value, dict):
        return {key: redact_obj(val) for key, val in value.items()}
    return value


def read_text_file(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            return handle.read()
    except OSError:
        return ""


def read_version():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    repo_root = os.path.abspath(os.path.join(script_dir, "..", "..", "..", ".."))
    repo_ver = read_text_file(os.path.join(repo_root, "VERSION")).strip()
    if repo_ver:
        return repo_ver
    state_ver_path = os.path.join(XDG_STATE_HOME, "yedotfileos", "version")
    lines = read_text_file(state_ver_path).splitlines()
    if lines and lines[0].strip():
        return lines[0].strip()
    return "unknown"


def read_os_name():
    text = read_text_file("/etc/os-release")
    pretty = ""
    name = ""
    for raw in text.splitlines():
        line = raw.strip()
        if line.startswith("PRETTY_NAME="):
            pretty = line.split("=", 1)[1].strip().strip('"').strip("'")
        elif line.startswith("NAME="):
            name = line.split("=", 1)[1].strip().strip('"').strip("'")
    return pretty or name or "unknown"


def read_tool_version(cmd):
    res = run_cmd(cmd, timeout=2)
    if res and res[0] == 0 and res[1]:
        return res[1].splitlines()[0].strip()
    return "unavailable"


def detect_capabilities():
    """Describe available hardware without assuming it is a laptop or desktop."""
    power_root = "/sys/class/power_supply"
    battery = False
    try:
        for entry in os.listdir(power_root):
            props = read_text_file(os.path.join(power_root, entry, "type")).strip()
            if props.lower() == "battery":
                battery = True
                break
    except OSError:
        pass

    monitors = None
    res = run_cmd(["hyprctl", "-j", "monitors"])
    if res and res[0] == 0:
        try:
            payload = json.loads(res[1])
            if isinstance(payload, list):
                monitors = len(payload)
        except (TypeError, ValueError):
            pass

    vendors = set()
    drm_root = "/sys/class/drm"
    try:
        for entry in os.listdir(drm_root):
            if not re.fullmatch(r"card\d+", entry):
                continue
            vendor = read_text_file(
                os.path.join(drm_root, entry, "device", "vendor")
            ).strip().lower()
            if vendor:
                vendor_names = {
                    "0x1002": "AMD",
                    "0x10de": "NVIDIA",
                    "0x8086": "Intel",
                }
                vendors.add(vendor_names.get(vendor, "Other"))
    except OSError:
        pass

    return {
        "formFactor": "laptop" if battery else "desktop-or-unknown",
        "batteryDetected": battery,
        "monitorCount": monitors,
        "gpuVendors": sorted(vendors),
    }


def read_defaults_verify():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    defaults_script = os.path.join(script_dir, "defaults.py")
    if not os.path.isfile(defaults_script):
        return {"ok": False, "error": "defaults.py not found"}
    res = run_cmd([sys.executable, defaults_script, "verify"], timeout=4)
    if res is None:
        return {"ok": False, "error": "defaults.py verify timed out or unavailable"}
    if res[1]:
        try:
            return json.loads(res[1])
        except ValueError:
            return {"ok": False, "error": "invalid JSON", "raw": res[1][:400]}
    return {"ok": False, "error": res[2] or f"exit {res[0]}"}


def read_crash_tail(limit=20):
    crash_log = os.path.join(XDG_STATE_HOME, "quickshell", "crash.log")
    text = read_text_file(crash_log)
    if not text:
        return []
    lines = text.splitlines()
    return lines[-limit:]


def format_bundle_markdown(data):
    lines = [
        f"# Yedotfileos Diagnostics ({data['version']})",
        "",
        f"- **Generated:** {data['generatedAt']}",
        f"- **OS:** {data['osName']}",
        f"- **Kernel:** {data['kernel']}",
        f"- **Distro family:** {data['distro']}",
        f"- **Hyprland:** {data['hyprlandVersion']}",
        f"- **Quickshell:** {data['quickshellVersion']}",
        f"- **Hardware:** {format_capabilities(data.get('capabilities', {}))}",
        "",
        "## Health checks",
        "",
        "| Check | Status | Summary |",
        "| --- | --- | --- |",
    ]
    for item in data["checks"]:
        status = item.get("status", "unknown")
        label = item.get("label", item.get("id", ""))
        summary = item.get("summary", "")
        lines.append(f"| {label} | {status} | {summary} |")

    lines.extend(["", "## Portal config", ""])
    portals_conf = data.get("portalsConf", "").strip()
    if portals_conf:
        lines.extend(["```ini", portals_conf, "```"])
    else:
        lines.append("_hyprland-portals.conf not present_")

    lines.extend(["", "## Default apps verification", ""])
    defaults = data.get("defaultsVerify", {})
    if isinstance(defaults, dict) and isinstance(defaults.get("checks"), list):
        for check in defaults["checks"]:
            mark = "ok" if check.get("ok") else "warn"
            label = check.get("label", check.get("id", ""))
            detail = check.get("detail", "")
            lines.append(f"- [{mark}] **{label}**: {detail}")
    else:
        lines.append(f"```json\n{json.dumps(defaults, indent=2)}\n```")

    crash_tail = data.get("crashLogTail", [])
    lines.extend(["", "## Crash log (last 20 lines)", ""])
    if crash_tail:
        lines.extend(["```text", *crash_tail, "```"])
    else:
        lines.append("_no crash entries_")

    return redact_text("\n".join(lines) + "\n")


def format_capabilities(capabilities):
    if not isinstance(capabilities, dict):
        return "unavailable"
    device = (
        "battery detected"
        if capabilities.get("batteryDetected")
        else "no battery detected"
    )
    monitors = capabilities.get("monitorCount")
    display_text = (
        f"{monitors} display(s)"
        if isinstance(monitors, int)
        else "display count unavailable"
    )
    vendors = capabilities.get("gpuVendors")
    gpu_text = (
        ", ".join(vendors)
        if isinstance(vendors, list) and vendors
        else "GPU unknown"
    )
    return f"{device}; {display_text}; {gpu_text}"


def build_bundle():
    distro = detect_distro()
    checks = gather_checks(distro)
    counts = {"ok": 0, "warn": 0, "missing": 0, "total": len(checks)}
    for item in checks:
        counts[item["status"]] += 1

    portals_path = os.path.join(
        XDG_CONFIG_HOME, "xdg-desktop-portal", "hyprland-portals.conf"
    )
    version = redact_text(read_version())
    generated_at = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    raw_data = {
        "version": version,
        "generatedAt": generated_at,
        "distro": distro,
        "osName": read_os_name(),
        "kernel": platform.platform(),
        "hyprlandVersion": read_tool_version(["hyprctl", "version"]),
        "quickshellVersion": read_tool_version(["qs", "--version"]),
        "capabilities": detect_capabilities(),
        "summary": counts,
        "checks": checks,
        "portalsConf": read_text_file(portals_path),
        "defaultsVerify": read_defaults_verify(),
        "crashLogTail": read_crash_tail(20),
    }
    redacted_data = redact_obj(raw_data)
    markdown = format_bundle_markdown(redacted_data)
    return {
        "ok": True,
        "version": redacted_data["version"],
        "generatedAt": redacted_data["generatedAt"],
        "markdown": markdown,
        "data": redacted_data,
    }


def main(argv=None):
    args = sys.argv[1:] if argv is None else list(argv)
    if args and args[0] in ("bundle", "--bundle"):
        print(json.dumps(build_bundle()))
        return 0
    distro = detect_distro()
    checks = gather_checks(distro)
    counts = {"ok": 0, "warn": 0, "missing": 0, "total": len(checks)}
    for item in checks:
        counts[item["status"]] += 1
    payload = {
        "ok": True,
        "distro": distro,
        "capabilities": detect_capabilities(),
        "checkedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "summary": counts,
        "checks": checks,
    }
    print(json.dumps(payload))
    return 0


if __name__ == "__main__":
    sys.exit(main())
