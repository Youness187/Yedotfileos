#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   A P P L I C A T I O N S                                                │
# │   desktop entry index for the launcher                                   │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""List the desktop entries the launcher can start.

Directories are scanned in XDG precedence order (plus Flatpak export paths)
and the first entry wins, so a user override in ~/.local/share/applications
shadows the system copy. Subdirectories use freedesktop dashed desktop IDs.
"""

import configparser
import json
import os
import re
import shutil
import sys

XDG_DATA_HOME = os.environ.get("XDG_DATA_HOME") or os.path.expanduser(
    "~/.local/share"
)
XDG_DATA_DIRS = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
FLATPAK_DIRS = [
    os.path.expanduser("~/.local/share/flatpak/exports/share"),
    "/var/lib/flatpak/exports/share",
]
FIELD_CODE_RE = re.compile(r"(?<!%)%[fFuUdDnNickvm]")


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

    keywords = " ".join([
        name,
        section.get("Keywords", ""),
        section.get("GenericName", ""),
    ])
    subtitle = (
        section.get("Comment", "").strip()
        or section.get("GenericName", "Application")
    )
    return {
        "kind": "app",
        "id": desktop_id,
        "path": path,
        "name": name,
        "subtitle": subtitle,
        "keywords": keywords.lower(),
        # The desktop entry's own icon name, resolved against the icon theme by
        # the shell. Empty is fine: the launcher falls back to a glyph.
        "icon": section.get("Icon", "").strip(),
        "exec": clean_exec(section.get("Exec", "").strip()),
        "terminal": section.getboolean("Terminal", fallback=False),
        # The only field linking an entry to an open window, which the dock
        # uses to match running apps. Most entries omit it, so it is just
        # the first guess.
        "wmclass": section.get("StartupWMClass", "").strip(),
        # Freedesktop categories, which screen time groups by.
        "categories": [
            part for part in section.get("Categories", "").split(";") if part
        ],
    }


def list_applications():
    applications = {}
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
                    if desktop_id in applications:
                        continue
                    full_path = os.path.join(dirpath, filename)
                    app = read_entry(full_path, desktop_id)
                    if app:
                        applications[desktop_id] = app
        except OSError as error:
            sys.stderr.write(f"Cannot read {directory}: {error}\n")
    return sorted(applications.values(), key=lambda app: app["name"].lower())


if __name__ == "__main__":
    print(json.dumps(list_applications()))
