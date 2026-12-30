#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   D E F A U L T S                                                        │
# │   default applications · xdg mime, kde, dbus filemanager1 and portals    │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""Discover, sync, launch, and serve default desktop applications.

- Syncs MIME associations across ~/.config/mimeapps.list (and
  hyprland-mimeapps.list if present), xdg-mime, gio mime, xdg-settings, and
  ~/.config/kdeglobals ([General] BrowserApplication=).
- Installs a user D-Bus override for org.freedesktop.FileManager1 so browser
  "Show in folder" / ShowItems / ShowFolders opens the chosen file manager
  instead of hardcoded Nautilus.
- Manages org.freedesktop.impl.portal.FileChooser in
  ~/.config/xdg-desktop-portal/hyprland-portals.conf so browser file upload
  and save dialogs use the chosen portal backend.
"""

import configparser
import importlib.util
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import unquote, urlparse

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
HYPR_MIMEAPPS_PATH = os.path.join(XDG_CONFIG_HOME, "hyprland-mimeapps.list")
KDEGLOBALS_PATH = os.path.join(XDG_CONFIG_HOME, "kdeglobals")
DBUS_SERVICE_PATH = os.path.join(
    XDG_DATA_HOME, "dbus-1", "services", "org.freedesktop.FileManager1.service"
)
PORTAL_DIRS = tuple(
    os.path.join(root, "xdg-desktop-portal", "portals")
    for root in dict.fromkeys((XDG_DATA_HOME, *XDG_DATA_DIRS.split(":")))
    if root
)
SYS_PORTAL_CONF = "/usr/share/xdg-desktop-portal/hyprland-portals.conf"
USER_PORTAL_CONF = os.path.join(
    XDG_CONFIG_HOME, "xdg-desktop-portal", "hyprland-portals.conf"
)

STATE_DIR = os.path.join(XDG_STATE_HOME, "quickshell")
STATE_PATH = os.path.join(STATE_DIR, "default-apps.json")

FIELD_CODE_RE = re.compile(r"(?<!%)%[fFuUdDnNickvm]")
SECTION_RE = re.compile(r"^\s*\[([^\]]+)\]\s*$")

BROWSER_MIMES = (
    "x-scheme-handler/http",
    "x-scheme-handler/https",
    "x-scheme-handler/about",
    "x-scheme-handler/unknown",
    "text/html",
    "application/xhtml+xml",
    "application/x-extension-htm",
    "application/x-extension-html",
    "application/x-extension-shtml",
    "application/x-extension-xhtml",
    "application/x-extension-xht",
)

ROLES = (
    {
        "id": "browser",
        "label": "Web Browser",
        "icon": "󰖟",
        "description": "Links, web searches and SUPER + B",
        "group": "core",
        "mimes": BROWSER_MIMES,
        "categories": ("WebBrowser",),
        "category_only": False,
        "fallback": "firefox.desktop",
        "launch_fallback": ("xdg-open", "about:blank"),
    },
    {
        "id": "files",
        "label": "File Manager",
        "icon": "󰉋",
        "description": "Folders, browser Show in Folder and SUPER + E",
        "group": "core",
        "mimes": ("inode/directory",),
        "categories": ("FileManager",),
        "category_only": True,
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
        "category_only": False,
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
        "category_only": False,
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
        "category_only": False,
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
        "category_only": False,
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
        "category_only": False,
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
        "category_only": False,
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
        "category_only": False,
        "fallback": "",
        "launch_fallback": (),
    },
)

ROLES_BY_ID = {role["id"]: role for role in ROLES}

PORTAL_META = {
    "gtk": (
        "GTK File Chooser",
        "Classic GTK open/save dialog used across Wayland browsers",
        "󰉋",
    ),
    "gnome": (
        "GNOME / Nautilus Dialog",
        "Modern libadwaita picker backed by GNOME Files",
        "󰀻",
    ),
    "kde": (
        "KDE / Dolphin Dialog",
        "Native KDE Plasma / Dolphin open and save dialog",
        "󰖯",
    ),
    "lxqt": (
        "LXQt / PCManFM-Qt Dialog",
        "Lightweight Qt dialog powered by PCManFM-Qt",
        "󰉋",
    ),
    "termfilechooser": (
        "Terminal Chooser (yazi/lf)",
        "Opens a terminal file manager for uploads and saves",
        "󰞷",
    ),
}

FILEMANAGER1_XML = """
<node>
  <interface name="org.freedesktop.FileManager1">
    <method name="ShowFolders">
      <arg type="as" name="URIs" direction="in"/>
      <arg type="s" name="StartupId" direction="in"/>
    </method>
    <method name="ShowItems">
      <arg type="as" name="URIs" direction="in"/>
      <arg type="s" name="StartupId" direction="in"/>
    </method>
    <method name="ShowItemProperties">
      <arg type="as" name="URIs" direction="in"/>
      <arg type="s" name="StartupId" direction="in"/>
    </method>
  </interface>
</node>
"""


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


def read_ini_section(path, section_name):
    values = {}
    if not os.path.isfile(path):
        return values
    try:
        with open(path, "r", encoding="utf-8") as handle:
            lines = handle.readlines()
    except OSError:
        return values

    in_section = False
    for raw in lines:
        stripped = raw.strip()
        if not stripped or stripped.startswith("#") or stripped.startswith(";"):
            continue
        match = SECTION_RE.match(raw)
        if match:
            in_section = match.group(1).strip() == section_name
            continue
        if in_section and "=" in raw:
            key, val = raw.split("=", 1)
            values[key.strip()] = val.strip()
    return values


def update_ini_section(path, section_name, updates, seed_defaults=None):
    """Merge key/value updates into one INI section while preserving comments."""
    if os.path.isfile(path):
        with open(path, "r", encoding="utf-8") as handle:
            lines = handle.read().splitlines()
    else:
        lines = []

    target_keys = set(updates.keys())
    written = set()
    output = []
    in_section = False
    saw_section = False

    def flush_missing():
        if seed_defaults:
            for key, val in seed_defaults.items():
                if key not in written and key not in target_keys:
                    output.append(f"{key}={val}")
                    written.add(key)
        for key, val in updates.items():
            if key not in written:
                output.append(f"{key}={val}")
                written.add(key)

    for line in lines:
        match = SECTION_RE.match(line)
        if match:
            if in_section:
                flush_missing()
            current_name = match.group(1).strip()
            in_section = current_name == section_name
            if in_section:
                saw_section = True
            output.append(line)
            continue
        if in_section and "=" in line and not line.lstrip().startswith(("#", ";")):
            key = line.split("=", 1)[0].strip()
            if key in target_keys:
                if key not in written:
                    output.append(f"{key}={updates[key]}")
                    written.add(key)
                continue
            written.add(key)
        output.append(line)

    if in_section:
        flush_missing()
    elif not saw_section:
        if output and output[-1].strip() != "":
            output.append("")
        output.append(f"[{section_name}]")
        flush_missing()

    atomic_write(path, "\n".join(output) + "\n")


def read_mimeapps_defaults():
    raw_map = read_ini_section(MIMEAPPS_PATH, "Default Applications")
    out = {}
    for key, val in raw_map.items():
        entries = split_semicolon(val)
        if entries:
            out[key] = entries[0]
    return out


def update_mimeapps(mimes, desktop_id):
    if not mimes:
        return
    updates = {mime: desktop_id for mime in mimes}
    update_ini_section(MIMEAPPS_PATH, "Default Applications", updates)
    if os.path.isfile(HYPR_MIMEAPPS_PATH):
        update_ini_section(HYPR_MIMEAPPS_PATH, "Default Applications", updates)


def update_kdeglobals_browser(desktop_id):
    update_ini_section(KDEGLOBALS_PATH, "General", {"BrowserApplication": desktop_id})


def write_dbus_filemanager_service():
    script_path = os.path.abspath(__file__)
    py_bin = sys.executable or shutil.which("python3") or "/usr/bin/python3"
    content = (
        "[D-BUS Service]\n"
        "Name=org.freedesktop.FileManager1\n"
        f"Exec={shlex.quote(py_bin)} {shlex.quote(script_path)} dbus-filemanager\n"
    )
    atomic_write(DBUS_SERVICE_PATH, content)


def run_best_effort(cmd, timeout=3):
    if not shutil.which(cmd[0]):
        return ""
    try:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        if result.returncode == 0:
            return result.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    return ""


def run_query(cmd):
    return run_best_effort(cmd, timeout=2)


def installed_file_choosers():
    found = {}
    for portal_dir in PORTAL_DIRS:
        if not os.path.isdir(portal_dir):
            continue
        try:
            filenames = sorted(os.listdir(portal_dir))
        except OSError:
            continue
        for filename in filenames:
            if not filename.endswith(".portal"):
                continue
            portal_id = filename[:-7]
            if portal_id in found:
                continue
            full_path = os.path.join(portal_dir, filename)
            props = read_ini_section(full_path, "portal")
            interfaces = split_semicolon(props.get("Interfaces", ""))
            if "org.freedesktop.impl.portal.FileChooser" not in interfaces:
                continue
            meta = PORTAL_META.get(
                portal_id,
                (
                    f"{portal_id.upper()} File Chooser",
                    f"Portal backend {portal_id}.portal",
                    "󰉋",
                ),
            )
            found[portal_id] = {
                "id": portal_id,
                "label": meta[0],
                "description": meta[1],
                "icon": meta[2],
            }
    return list(found.values())


def current_portal_default_chain():
    user_pref = read_ini_section(USER_PORTAL_CONF, "preferred")
    if user_pref.get("default"):
        return user_pref["default"]
    sys_pref = read_ini_section(SYS_PORTAL_CONF, "preferred")
    return sys_pref.get("default") or "hyprland;gtk"


def list_file_choosers():
    portals = installed_file_choosers()
    portal_ids = {p["id"] for p in portals}
    user_pref = read_ini_section(USER_PORTAL_CONF, "preferred")
    current = ""
    explicit = split_semicolon(
        user_pref.get("org.freedesktop.impl.portal.FileChooser", "")
    )
    if explicit:
        current = explicit[0]
    else:
        for candidate in split_semicolon(current_portal_default_chain()):
            if candidate in portal_ids:
                current = candidate
                break
    return {
        "current": current,
        "portals": portals,
        "configPath": USER_PORTAL_CONF,
    }


def apply_file_chooser(portal_id, restart=True):
    portals = installed_file_choosers()
    by_id = {p["id"]: p for p in portals}
    if portal_id not in by_id:
        return None
    update_ini_section(
        USER_PORTAL_CONF,
        "preferred",
        {"org.freedesktop.impl.portal.FileChooser": portal_id},
        seed_defaults={"default": current_portal_default_chain()},
    )
    if restart:
        run_best_effort(["systemctl", "--user", "restart", "xdg-desktop-portal"], 4)
    return by_id[portal_id]


def auto_pair_portal(desktop_id):
    low = (desktop_id or "").lower()
    available = {p["id"] for p in installed_file_choosers()}
    if "dolphin" in low and "kde" in available:
        return "kde"
    if "nautilus" in low:
        if "gnome" in available:
            return "gnome"
        if "gtk" in available:
            return "gtk"
    if "pcmanfm-qt" in low and "lxqt" in available:
        return "lxqt"
    if any(name in low for name in ("yazi", "lf", "ranger")):
        if "termfilechooser" in available:
            return "termfilechooser"
    return ""


def candidates_for(role, apps, current_id):
    role_cats = set(role["categories"])
    role_mimes = set(role["mimes"])
    cat_only = role.get("category_only", False)
    picked = []
    for app in apps.values():
        app_cats = set(app["categories"])
        app_mimes = set(app["mimeTypes"])
        if cat_only:
            is_match = bool(role_cats & app_cats) or app["id"] == current_id
        else:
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


def uri_to_path(uri):
    raw = str(uri or "").strip()
    if not raw:
        return ""
    if raw.startswith("file://"):
        parsed = urlparse(raw)
        return unquote(parsed.path or "")
    return raw


def unique_parent_dirs(paths):
    seen = set()
    dirs = []
    for path in paths:
        target = path if os.path.isdir(path) else (os.path.dirname(path) or "/")
        if target not in seen:
            seen.add(target)
            dirs.append(target)
    return dirs


def build_file_manager_argv(app, paths, select_items=False):
    """Build argv for opening folders or selecting items in any file manager."""
    cleaned = [p for p in paths if p]
    if not cleaned:
        cleaned = [os.path.expanduser("~")]
    app_id = (app or {}).get("id", "").lower()
    raw_exec = (app or {}).get("exec", "")
    parts = shlex.split(raw_exec) if raw_exec else []
    bin_name = os.path.basename(parts[0]).lower() if parts else ""
    is_terminal = bool((app or {}).get("terminal", False))

    if select_items:
        if "dolphin" in app_id or bin_name == "dolphin":
            return ["dolphin", "--select", *cleaned]
        if "nautilus" in app_id or bin_name == "nautilus":
            return ["nautilus", "--select", *cleaned]
        if "nemo" in app_id or bin_name == "nemo":
            return ["nemo", *cleaned]
        targets = unique_parent_dirs(cleaned)
        if "thunar" in app_id or bin_name == "thunar":
            return ["thunar", *targets]
    else:
        targets = cleaned

    if parts:
        if is_terminal:
            term = shutil.which("kitty") or "xterm"
            return [term, *parts, *targets]
        return [*parts, *targets]
    if app_id:
        return ["gtk-launch", app_id]
    return ["xdg-open", targets[0]]


def diagnostics(choosers=None):
    if choosers is None:
        choosers = list_file_choosers()
    return {
        "fileManager1Service": os.path.isfile(DBUS_SERVICE_PATH),
        "pygobjectAvailable": importlib.util.find_spec("gi") is not None,
        "gtkUsePortalEnv": os.environ.get("GTK_USE_PORTAL") == "1",
        "portalCount": len(choosers["portals"]),
        "tools": {
            "xdgMime": bool(shutil.which("xdg-mime")),
            "gio": bool(shutil.which("gio")),
            "xdgSettings": bool(shutil.which("xdg-settings")),
        },
    }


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
    choosers = list_file_choosers()
    print(
        json.dumps(
            {
                "roles": roles_out,
                "allApps": all_apps,
                "mimeappsPath": MIMEAPPS_PATH,
                "fileChooser": choosers,
                "diagnostics": diagnostics(choosers),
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
        run_best_effort(["xdg-mime", "default", desktop_id, *role["mimes"]])
        for mime in role["mimes"]:
            run_best_effort(["gio", "mime", mime, desktop_id], timeout=2)

    paired_portal = ""
    if role_id == "browser":
        run_best_effort(["xdg-settings", "set", "default-web-browser", desktop_id])
        update_kdeglobals_browser(desktop_id)
    elif role_id == "files":
        write_dbus_filemanager_service()
        if desktop_id != "org.gnome.Nautilus.desktop":
            run_best_effort(["nautilus", "-q"], timeout=2)
        run_best_effort(
            [
                "busctl",
                "--user",
                "call",
                "org.freedesktop.DBus",
                "/org/freedesktop/DBus",
                "org.freedesktop.DBus",
                "ReloadConfig",
            ],
            timeout=2,
        )
        paired_portal = auto_pair_portal(desktop_id)
        if paired_portal:
            apply_file_chooser(paired_portal, restart=True)

    save_state(role_id, desktop_id)
    payload = {
        "ok": True,
        "role": role_id,
        "label": role["label"],
        "desktopId": desktop_id,
        "app": apps[desktop_id],
    }
    if paired_portal:
        payload["portal"] = paired_portal
    print(json.dumps(payload))
    return 0


def cmd_set_portal(portal_id):
    target = (portal_id or "").strip().lower()
    if not target:
        print(json.dumps({"ok": False, "error": "Empty portal id"}))
        return 1
    applied = apply_file_chooser(target, restart=True)
    if not applied:
        print(json.dumps({"ok": False, "error": f"Portal not installed: {target}"}))
        return 1
    print(
        json.dumps(
            {
                "ok": True,
                "kind": "portal",
                "portal": target,
                "label": applied["label"],
                "configPath": USER_PORTAL_CONF,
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


def open_paths_in_file_manager(uris, select_items=False):
    apps = list_applications()
    mime_defaults = read_mimeapps_defaults()
    state = load_state()
    role = ROLES_BY_ID["files"]
    desktop_id = resolve_current(role, apps, mime_defaults, state)
    app = apps.get(desktop_id)
    paths = [uri_to_path(uri) for uri in uris if uri]
    argv = build_file_manager_argv(app, paths, select_items=select_items)
    if argv:
        spawn_detached(argv)


def cmd_dbus_filemanager():
    import gi

    gi.require_version("Gio", "2.0")
    from gi.repository import Gio, GLib

    loop = GLib.MainLoop()
    idle_source = {"id": 0}

    def quit_idle():
        idle_source["id"] = 0
        loop.quit()
        return False

    def reset_idle():
        if idle_source["id"]:
            GLib.source_remove(idle_source["id"])
        idle_source["id"] = GLib.timeout_add_seconds(60, quit_idle)

    def on_method_call(
        _connection, _sender, _path, _interface, method_name, parameters, invocation
    ):
        reset_idle()
        try:
            uris, _startup_id = parameters.unpack()
            if method_name == "ShowItems":
                open_paths_in_file_manager(uris, select_items=True)
            elif method_name in ("ShowFolders", "ShowItemProperties"):
                open_paths_in_file_manager(uris, select_items=False)
            invocation.return_value(None)
        except Exception as error:
            invocation.return_dbus_error(
                "org.freedesktop.DBus.Error.Failed", str(error)
            )

    node_info = Gio.DBusNodeInfo.new_for_xml(FILEMANAGER1_XML)
    iface_info = node_info.lookup_interface("org.freedesktop.FileManager1")

    def on_bus_acquired(connection, _name):
        connection.register_object(
            "/org/freedesktop/FileManager1",
            iface_info,
            on_method_call,
            None,
            None,
        )
        reset_idle()

    def on_name_lost(_connection, _name):
        loop.quit()

    owner_id = Gio.bus_own_name(
        Gio.BusType.SESSION,
        "org.freedesktop.FileManager1",
        Gio.BusNameOwnerFlags.ALLOW_REPLACEMENT | Gio.BusNameOwnerFlags.REPLACE,
        on_bus_acquired,
        None,
        on_name_lost,
    )
    try:
        loop.run()
    finally:
        Gio.bus_unown_name(owner_id)
    return 0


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


def cmd_verify():
    apps = list_applications()
    mime_defaults = read_mimeapps_defaults()
    state = load_state()
    expected_browser = resolve_current(
        ROLES_BY_ID["browser"], apps, mime_defaults, state
    )
    expected_files = resolve_current(ROLES_BY_ID["files"], apps, mime_defaults, state)
    checks = []

    has_xdg_mime = bool(shutil.which("xdg-mime"))
    has_xdg_settings = bool(shutil.which("xdg-settings"))

    # 1. browser_https
    actual_https = (
        run_query(["xdg-mime", "query", "default", "x-scheme-handler/https"])
        if has_xdg_mime
        else ""
    )
    ok_https = bool(expected_browser) and actual_https == expected_browser
    if not has_xdg_mime:
        detail_https = "xdg-mime is not installed"
    elif not expected_browser:
        detail_https = "No browser configured"
    elif ok_https:
        detail_https = "Matches configured browser"
    else:
        detail_https = f"Expected {expected_browser}, got {actual_https or 'unset'}"
    checks.append(
        {
            "id": "browser_https",
            "label": "Browser HTTPS handler",
            "ok": ok_https,
            "actual": actual_https or "unset",
            "expected": expected_browser or "configured browser",
            "detail": detail_https,
        }
    )

    # 2. browser_xdg
    actual_xdg_browser = (
        run_query(["xdg-settings", "get", "default-web-browser"])
        if has_xdg_settings
        else ""
    )
    ok_xdg_browser = bool(expected_browser) and actual_xdg_browser == expected_browser
    if not has_xdg_settings:
        detail_xdg_browser = "xdg-settings is not installed"
    elif not expected_browser:
        detail_xdg_browser = "No browser configured"
    elif ok_xdg_browser:
        detail_xdg_browser = "Matches configured browser"
    else:
        detail_xdg_browser = (
            f"Expected {expected_browser}, got {actual_xdg_browser or 'unset'}"
        )
    checks.append(
        {
            "id": "browser_xdg",
            "label": "xdg-settings web browser",
            "ok": ok_xdg_browser,
            "actual": actual_xdg_browser or "unset",
            "expected": expected_browser or "configured browser",
            "detail": detail_xdg_browser,
        }
    )

    # 3. files_mime
    actual_files = (
        run_query(["xdg-mime", "query", "default", "inode/directory"])
        if has_xdg_mime
        else ""
    )
    ok_files = bool(expected_files) and actual_files == expected_files
    if not has_xdg_mime:
        detail_files = "xdg-mime is not installed"
    elif not expected_files:
        detail_files = "No file manager configured"
    elif ok_files:
        detail_files = "Matches configured file manager"
    else:
        detail_files = f"Expected {expected_files}, got {actual_files or 'unset'}"
    checks.append(
        {
            "id": "files_mime",
            "label": "File manager MIME handler",
            "ok": ok_files,
            "actual": actual_files or "unset",
            "expected": expected_files or "configured file manager",
            "detail": detail_files,
        }
    )

    # 4. files_dbus
    service_exists = os.path.isfile(DBUS_SERVICE_PATH)
    dbus_exec = (
        read_ini_section(DBUS_SERVICE_PATH, "D-BUS Service").get("Exec", "")
        if service_exists
        else ""
    )
    try:
        exec_parts = shlex.split(dbus_exec) if dbus_exec else []
    except ValueError:
        exec_parts = []
    exec_bin_ok = bool(exec_parts) and try_exec_ok(exec_parts[0])
    exec_script_ok = len(exec_parts) >= 2 and os.path.isfile(exec_parts[1])
    exec_ok = exec_bin_ok and exec_script_ok
    has_gi = importlib.util.find_spec("gi") is not None
    ok_dbus = service_exists and exec_ok and has_gi
    if ok_dbus:
        actual_dbus = "installed · gi ready"
        detail_dbus = "FileManager1 override, script and PyGObject are ready"
    else:
        problems = []
        if not service_exists:
            problems.append("service file missing")
        elif not exec_ok:
            problems.append("Exec script missing")
        if not has_gi:
            problems.append("PyGObject (gi) missing")
        actual_dbus = ", ".join(problems)
        detail_dbus = "; ".join(problems).capitalize()
    checks.append(
        {
            "id": "files_dbus",
            "label": "FileManager1 D-Bus bridge",
            "ok": ok_dbus,
            "actual": actual_dbus,
            "expected": "service file, Exec script and gi",
            "detail": detail_dbus,
        }
    )

    # 5. portal_env
    gtk_portal = os.environ.get("GTK_USE_PORTAL", "")
    portals = installed_file_choosers()
    portal_ids = [p["id"] for p in portals]
    portal_count = len(portal_ids)
    ok_portal = gtk_portal == "1" and portal_count > 0
    actual_portal = f"GTK_USE_PORTAL={gtk_portal or 'unset'}, {portal_count} portal(s)"
    if ok_portal:
        detail_portal = f"Backends: {', '.join(portal_ids)}"
    else:
        issues = []
        if gtk_portal != "1":
            issues.append("GTK_USE_PORTAL=1 is not active")
        if portal_count == 0:
            issues.append("no FileChooser portal backend installed")
        detail_portal = "; ".join(issues).capitalize()
    checks.append(
        {
            "id": "portal_env",
            "label": "Portal file chooser",
            "ok": ok_portal,
            "actual": actual_portal,
            "expected": "GTK_USE_PORTAL=1, >=1 FileChooser portal",
            "detail": detail_portal,
        }
    )

    all_passed = all(check["ok"] for check in checks)
    print(json.dumps({"ok": True, "allPassed": all_passed, "checks": checks}))
    return 0


def main(argv):
    if len(argv) < 2 or argv[1] == "list":
        cmd_list()
        return 0
    action = argv[1]
    if action == "verify":
        return cmd_verify()
    if action == "set" and len(argv) >= 4:
        return cmd_set(argv[2], argv[3])
    if action == "set-portal" and len(argv) >= 3:
        return cmd_set_portal(argv[2])
    if action == "launch" and len(argv) >= 3:
        return cmd_launch(argv[2])
    if action == "dbus-filemanager":
        return cmd_dbus_filemanager()
    sys.stderr.write(
        "Usage: defaults.py [list] | verify | set <role> <desktop_id> "
        "| set-portal <portal_id> | launch <role> | dbus-filemanager\n"
    )
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
