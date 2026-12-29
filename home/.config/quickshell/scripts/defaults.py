#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   D E F A U L T S                                                        │
# │   default applications · xdg mime handlers, terminal and launchers       │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""Discover, inspect, update, and launch default desktop applications.

Reads desktop entries in XDG + Flatpak precedence order, manages MIME type
associations in ~/.config/mimeapps.list without clobbering unrelated sections
or comments, stores non-MIME defaults (like the terminal) in
$XDG_STATE_HOME/quickshell/default-apps.json, and launches the active app.
"""

import configparser
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

XDG_CONFIG_HOME = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
XDG_STATE_HOME = os.environ.get("XDG_STATE_HOME") or os.path.expanduser(
    "~/.local/state"
)
XDG_DATA_HOME = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
XDG_DATA_DIRS = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
FLATPAK_DIRS = (
    os.path.expanduser("~/.local/share/flatpak/exports/share"),
    "/var/lib/flatpak/exports/share",
)

MIMEAPPS_PATH = os.path.join(XDG_CONFIG_HOME, "mimeapps.list")
STATE_DIR = os.path.join(XDG_STATE_HOME, "quickshell")
STATE_PATH = os.path.join(STATE_DIR, "default-apps.json")

FIELD_CODE_RE = re.compile(r"(?<!%)%[fFuUdDnNickvm]")
SECTION_RE = re.compile(r"^\s*\[([^\]]+)\]\s*$")

ROLES = (
    {
        "id": "browser",
        "label": "Web Browser",
        "icon": "󰖟",
        "description": "Links, web searches and SUPER + B",
        "group": "core",
        "mimes": (
            "x-scheme-handler/http",
            "x-scheme-handler/https",
            "text/html",
            "application/xhtml+xml",
        ),
        "categories": ("WebBrowser",),
        "fallback": "firefox.desktop",
        "launch_fallback": ("xdg-open", "about:blank"),
    },
    {
        "id": "files",
        "label": "File Manager",
        "icon": "󰉋",
        "description": "Folders, downloads and SUPER + E",
        "group": "core",
        "mimes": ("inode/directory",),
        "categories": ("FileManager",),
        "fallback": "org.gnome.Nautilus.desktop",
        "launch_fallback": ("nautilus", "--new-window"),
    },
    {
        "id": "terminal",
        "label": "Terminal",
        "icon": "󰞷",
        "description": "Shell sessions and SUPER + Return",
        "group": "core",
        "mimes": (),
        "categories": ("TerminalEmulator",),
        "fallback": "kitty.desktop",
        "launch_fallback": ("kitty",),
    },
    {
        "id": "editor",
        "label": "Text & Code Editor",
        "icon": "󰨞",
        "description": "Plain text, config and source files",
        "group": "core",
        "mimes": (
            "text/plain",
            "text/markdown",
            "application/json",
            "text/x-python",
            "text/x-shellscript",
        ),
        "categories": ("TextEditor", "IDE"),
        "fallback": "",
        "launch_fallback": (),
    },
    {
        "id": "image",
        "label": "Image Viewer",
        "icon": "󰋩",
        "description": "PNG, JPEG, WebP, GIF and SVG images",
        "group": "media",
        "mimes": (
            "image/png",
            "image/jpeg",
            "image/webp",
            "image/gif",
            "image/svg+xml",
            "image/bmp",
            "image/avif",
        ),
        "categories": ("Viewer", "Photography"),
        "fallback": "",
        "launch_fallback": (),
    },
    {
        "id": "video",
        "label": "Video Player",
        "icon": "󰕧",
        "description": "MP4, MKV, WebM and movie files",
        "group": "media",
        "mimes": (
            "video/mp4",
            "video/x-matroska",
            "video/webm",
            "video/quicktime",
            "video/x-msvideo",
        ),
        "categories": ("Video", "AudioVideo"),
        "fallback": "",
        "launch_fallback": (),
    },
    {
        "id": "audio",
        "label": "Audio Player",
        "icon": "󰎆",
        "description": "MP3, FLAC, OGG and WAV audio files",
        "group": "media",
        "mimes": (
            "audio/mpeg",
            "audio/flac",
            "audio/ogg",
            "audio/wav",
            "audio/mp4",
            "audio/x-opus+ogg",
        ),
        "categories": ("Audio", "Music"),
        "fallback": "",
        "launch_fallback": (),
    },
    {
        "id": "pdf",
        "label": "PDF Viewer",
        "icon": "󰈦",
        "description": "PDF documents and manuals",
        "group": "media",
        "mimes": ("application/pdf",),
        "categories": (),
        "fallback": "",
        "launch_fallback": (),
    },
    {
        "id": "mail",
        "label": "Mail Client",
        "icon": "󰇮",
        "description": "mailto: links and email",
        "group": "media",
        "mimes": ("x-scheme-handler/mailto",),
        "categories": ("Email",),
        "fallback": "",
        "launch_fallback": (),
    },
)

ROLES_BY_ID = {role["id"]: role for role in ROLES}


def application_dirs():
    seen = set()
    dirs = []
    raw_roots = [XDG_DATA_HOME, *XDG_DATA_DIRS.split(":"), *FLATPAK_DIRS]
    for root in raw_roots:
        if not root:
            continue
        candidate = os.path.join(root, "applications")
        norm = os.path.realpath(candidate) if os.path.exists(candidate) else candidate
        if norm in seen:
            continue
        seen.add(norm)
        dirs.append(candidate)
    return dirs


def clean_exec(raw_exec):
    if not raw_exec:
        return ""
    stripped = FIELD_CODE_RE.sub("", raw_exec).replace("%%", "%")
    return " ".join(stripped.split())


def try_exec_ok(value):
    value = (value or "").strip()
    if not value:
        return True
    if os.path.isabs(value):
        return os.path.isfile(value) and os.access(value, os.X_OK)
    return shutil.which(value) is not None


def split_semicolon(value):
    return [part.strip() for part in (value or "").split(";") if part.strip()]


def read_entry(path, desktop_id):
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        parser.read(path, encoding="utf-8")
        section = parser["Desktop Entry"]
    except (configparser.Error, KeyError, UnicodeDecodeError, OSError):
        return None

    if section.get("Type") != "Application":
        return None
    if section.getboolean("NoDisplay", fallback=False):
        return None
    if section.getboolean("Hidden", fallback=False):
        return None
    if not try_exec_ok(section.get("TryExec", "")):
        return None

    name = section.get("Name", "").strip()
    if not name:
        return None

    subtitle = (
        section.get("Comment", "").strip()
        or section.get("GenericName", "").strip()
        or "Application"
    )
    return {
        "id": desktop_id,
        "name": name,
        "subtitle": subtitle,
        "icon": section.get("Icon", "").strip(),
        "exec": clean_exec(section.get("Exec", "").strip()),
        "terminal": section.getboolean("Terminal", fallback=False),
        "categories": split_semicolon(section.get("Categories", "")),
        "mimeTypes": split_semicolon(section.get("MimeType", "")),
    }


def list_applications():
    apps = {}
    for directory in application_dirs():
        if not os.path.isdir(directory):
            continue
        try:
            for dirpath, dirnames, filenames in os.walk(directory):
                dirnames.sort()
                rel_dir = os.path.relpath(dirpath, directory)
                prefix = "" if rel_dir == "." else rel_dir.replace(os.sep, "-") + "-"
                for filename in sorted(filenames):
                    if not filename.endswith(".desktop"):
                        continue
                    desktop_id = prefix + filename
                    if desktop_id in apps:
                        continue
                    full_path = os.path.join(dirpath, filename)
                    entry = read_entry(full_path, desktop_id)
                    if entry:
                        apps[desktop_id] = entry
        except OSError:
            continue
    return apps


def load_state():
    try:
        with open(STATE_PATH, "r", encoding="utf-8") as handle:
            data = json.load(handle)
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def atomic_write(path, content):
    directory = os.path.dirname(path) or "."
    os.makedirs(directory, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".tmp-", dir=directory)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
        os.replace(tmp_path, path)
    except Exception:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise


def save_state(role_id, desktop_id):
    state = load_state()
    state[role_id] = desktop_id
    atomic_write(STATE_PATH, json.dumps(state, indent=2) + "\n")


def read_mimeapps_defaults():
    defaults = {}
    if not os.path.isfile(MIMEAPPS_PATH):
        return defaults
    try:
        with open(MIMEAPPS_PATH, "r", encoding="utf-8") as handle:
            lines = handle.readlines()
    except OSError:
        return defaults

    in_defaults = False
    for raw in lines:
        stripped = raw.strip()
        if not stripped or stripped.startswith("#") or stripped.startswith(";"):
            continue
        match = SECTION_RE.match(raw)
        if match:
            in_defaults = match.group(1).strip() == "Default Applications"
            continue
        if in_defaults and "=" in raw:
            key, val = raw.split("=", 1)
            entries = split_semicolon(val)
            if entries:
                defaults[key.strip()] = entries[0]
    return defaults


def update_mimeapps(mimes, desktop_id):
    if not mimes:
        return
    if os.path.isfile(MIMEAPPS_PATH):
        with open(MIMEAPPS_PATH, "r", encoding="utf-8") as handle:
            lines = handle.read().splitlines()
    else:
        lines = []

    target_set = set(mimes)
    written = set()
    output = []
    in_defaults = False
    saw_defaults = False

    def flush_missing():
        for mime in mimes:
            if mime not in written:
                output.append(f"{mime}={desktop_id}")
                written.add(mime)

    for line in lines:
        match = SECTION_RE.match(line)
        if match:
            if in_defaults:
                flush_missing()
            section_name = match.group(1).strip()
            in_defaults = section_name == "Default Applications"
            if in_defaults:
                saw_defaults = True
            output.append(line)
            continue
        if in_defaults and "=" in line and not line.lstrip().startswith(("#", ";")):
            key = line.split("=", 1)[0].strip()
            if key in target_set:
                if key not in written:
                    output.append(f"{key}={desktop_id}")
                    written.add(key)
                continue
        output.append(line)

    if in_defaults:
        flush_missing()
    elif not saw_defaults:
        if output and output[-1].strip() != "":
            output.append("")
        output.append("[Default Applications]")
        flush_missing()

    atomic_write(MIMEAPPS_PATH, "\n".join(output) + "\n")


def run_query(cmd):
    if not shutil.which(cmd[0]):
        return ""
    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=2,
            check=False,
        )
        if result.returncode == 0:
            return result.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    return ""


def candidates_for(role, apps, current_id):
    role_cats = set(role["categories"])
    role_mimes = set(role["mimes"])
    picked = []
    for app in apps.values():
        app_cats = set(app["categories"])
        app_mimes = set(app["mimeTypes"])
        is_match = (
            bool(role_cats & app_cats)
            or bool(role_mimes & app_mimes)
            or app["id"] == current_id
        )
        if is_match:
            picked.append(app)
    picked.sort(key=lambda item: item["name"].lower())
    return picked


def resolve_current(role, apps, mime_defaults, state):
    role_id = role["id"]
    if role_id == "browser":
        for mime in ("x-scheme-handler/https", "x-scheme-handler/http", "text/html"):
            if mime in mime_defaults:
                return mime_defaults[mime]
        queried = run_query(["xdg-settings", "get", "default-web-browser"])
        if queried:
            return queried
        saved = state.get("browser", "")
        if saved:
            return saved
    elif role["mimes"]:
        for mime in role["mimes"]:
            if mime in mime_defaults:
                return mime_defaults[mime]
        queried = run_query(["xdg-mime", "query", "default", role["mimes"][0]])
        if queried:
            return queried
        saved = state.get(role_id, "")
        if saved:
            return saved
    else:
        saved = state.get(role_id, "")
        if saved:
            return saved

    fallback = role.get("fallback", "")
    if fallback and fallback in apps:
        return fallback
    if role_id == "terminal":
        for app in sorted(apps.values(), key=lambda item: item["name"].lower()):
            if "TerminalEmulator" in app["categories"]:
                return app["id"]
    return fallback if not apps else ""


def cmd_list():
    apps = list_applications()
    mime_defaults = read_mimeapps_defaults()
    state = load_state()
    roles_out = []
    for role in ROLES:
        current_id = resolve_current(role, apps, mime_defaults, state)
        current_app = apps.get(current_id)
        candidates = candidates_for(role, apps, current_id)
        roles_out.append(
            {
                "id": role["id"],
                "label": role["label"],
                "icon": role["icon"],
                "description": role["description"],
                "group": role["group"],
                "mimes": list(role["mimes"]),
                "currentId": current_id,
                "currentApp": current_app,
                "candidates": candidates,
            }
        )
    all_apps = sorted(apps.values(), key=lambda item: item["name"].lower())
    print(
        json.dumps(
            {
                "roles": roles_out,
                "allApps": all_apps,
                "mimeappsPath": MIMEAPPS_PATH,
            }
        )
    )


def cmd_set(role_id, desktop_id):
    role = ROLES_BY_ID.get(role_id)
    if not role:
        print(json.dumps({"ok": False, "error": f"Unknown role: {role_id}"}))
        return 1
    apps = list_applications()
    desktop_id = (desktop_id or "").strip()
    if not desktop_id:
        print(json.dumps({"ok": False, "error": "Empty desktop entry id"}))
        return 1
    if desktop_id not in apps:
        print(
            json.dumps(
                {"ok": False, "error": f"Application not found: {desktop_id}"}
            )
        )
        return 1

    if role["mimes"]:
        update_mimeapps(role["mimes"], desktop_id)
    if role_id == "browser" and shutil.which("xdg-settings"):
        try:
            subprocess.run(
                ["xdg-settings", "set", "default-web-browser", desktop_id],
                capture_output=True,
                text=True,
                timeout=3,
                check=False,
            )
        except (OSError, subprocess.SubprocessError):
            pass
    save_state(role_id, desktop_id)
    print(
        json.dumps(
            {
                "ok": True,
                "role": role_id,
                "label": role["label"],
                "desktopId": desktop_id,
                "app": apps[desktop_id],
            }
        )
    )
    return 0


def spawn_detached(argv):
    subprocess.Popen(
        argv,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def cmd_launch(role_id):
    role = ROLES_BY_ID.get(role_id)
    if not role:
        print(json.dumps({"ok": False, "error": f"Unknown role: {role_id}"}))
        return 1

    apps = list_applications()
    mime_defaults = read_mimeapps_defaults()
    state = load_state()
    desktop_id = resolve_current(role, apps, mime_defaults, state)
    app = apps.get(desktop_id)

    if desktop_id and shutil.which("gtk-launch"):
        try:
            res = subprocess.run(
                ["gtk-launch", desktop_id],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=3,
                start_new_session=True,
                check=False,
            )
            if res.returncode == 0:
                print(
                    json.dumps(
                        {"ok": True, "role": role_id, "desktopId": desktop_id}
                    )
                )
                return 0
        except (OSError, subprocess.SubprocessError):
            pass

    if app and app.get("exec"):
        try:
            parts = shlex.split(app["exec"])
            if parts:
                if app.get("terminal"):
                    term = shutil.which("kitty") or "xterm"
                    spawn_detached([term, *parts])
                else:
                    spawn_detached(parts)
                print(
                    json.dumps(
                        {"ok": True, "role": role_id, "desktopId": desktop_id}
                    )
                )
                return 0
        except (OSError, ValueError):
            pass

    fallback_cmd = role.get("launch_fallback") or ()
    if fallback_cmd and shutil.which(fallback_cmd[0]):
        try:
            spawn_detached(list(fallback_cmd))
            print(
                json.dumps(
                    {
                        "ok": True,
                        "role": role_id,
                        "desktopId": desktop_id,
                        "fallback": fallback_cmd[0],
                    }
                )
            )
            return 0
        except OSError:
            pass

    print(
        json.dumps(
            {
                "ok": False,
                "error": f"No launcher available for {role_id} ({desktop_id})",
            }
        )
    )
    return 1


def main(argv):
    if len(argv) < 2 or argv[1] == "list":
        cmd_list()
        return 0
    action = argv[1]
    if action == "set" and len(argv) >= 4:
        return cmd_set(argv[2], argv[3])
    if action == "launch" and len(argv) >= 3:
        return cmd_launch(argv[2])
    sys.stderr.write(
        "Usage: defaults.py [list] | set <role> <desktop_id> | launch <role>\n"
    )
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
