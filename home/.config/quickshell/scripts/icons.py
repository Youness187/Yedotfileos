#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   I C O N S                                                              │
# │   icon themes · discovery, indexing, search and external apply           │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""Icon theme discovery, lookup indexing, search, and GTK apply backend.

Scans XDG icon directories for valid icon themes, ranks SVG/PNG icon assets
across the theme's inheritance chain (cached in XDG_CACHE_HOME), searches icons
for per-app overrides, and updates GTK settings.ini / gsettings so external
apps match the shell.
"""

import configparser
import json
import os
import re
import shutil
import subprocess
import sys

XDG_CONFIG_HOME = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
XDG_DATA_HOME = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
XDG_CACHE_HOME = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
CACHE_DIR = os.path.join(XDG_CACHE_HOME, "yedotfileos")
CACHE_VERSION = 1

ICON_SEARCH_DIRS = (
    os.path.join(XDG_DATA_HOME, "icons"),
    "/usr/local/share/icons",
    "/usr/share/icons",
)

SKIP_THEMES = {"default", "hicolor", "locolor"}
INDEX_CONTEXTS = ("apps", "places", "categories", "devices", "status")
MAX_INHERIT_DEPTH = 4

PREVIEW_GROUPS = (
    ("firefox", "web-browser", "internet-web-browser", "org.mozilla.firefox",
     "chromium", "google-chrome", "applications-internet"),
    ("utilities-terminal", "kitty", "org.gnome.Terminal", "terminal", "konsole"),
    ("system-file-manager", "org.gnome.Nautilus", "folder", "folder-home", "user-home"),
    ("preferences-system", "preferences-desktop", "system-settings",
     "org.gnome.Settings", "applications-system"),
)

PREVIEW_DIR_PREFS = (
    "scalable/apps", "64x64/apps", "48x48/apps", "128x128/apps", "32x32/apps",
    "apps/scalable", "apps/64", "apps/48", "apps/128", "apps/32",
    "scalable/places", "64x64/places", "48x48/places", "places/scalable", "places/48",
    "scalable/categories", "48x48/categories", "categories/scalable", "categories/48",
)

SIZE_RE = re.compile(r"(\d+)x\1(?:@(\d+)x)?")
PNG_SIZE_RANK = {128: 6, 64: 5, 48: 4, 32: 3, 256: 2, 24: 1, 16: 0}
SVG_SIZE_RANK = {64: 5, 48: 4, 128: 3, 32: 2}
SAFE_ID_RE = re.compile(r"[^A-Za-z0-9._-]+")


def find_theme_dirs(theme_id):
    """Return existing directories for `theme_id` in XDG priority order."""
    if not theme_id or "/" in theme_id or theme_id.startswith("."):
        return []
    found = []
    for base in ICON_SEARCH_DIRS:
        candidate = os.path.join(base, theme_id)
        if os.path.isdir(candidate):
            found.append(candidate)
    return found


def parse_index_theme(theme_dir):
    """Parse an icon theme's index.theme metadata, or return None."""
    index_path = os.path.join(theme_dir, "index.theme")
    if not os.path.isfile(index_path):
        return None
    parser = configparser.RawConfigParser(strict=False)
    parser.optionxform = str
    try:
        parser.read(index_path, encoding="utf-8")
    except (OSError, UnicodeDecodeError, configparser.Error):
        return None
    if not parser.has_section("Icon Theme"):
        return None
    section = parser["Icon Theme"]
    raw_dirs = section.get("Directories", "")
    directories = [d.strip() for d in raw_dirs.split(",") if d.strip()]
    if not directories:
        return None
    # Skip cursor-only themes (all entries are cursors or cursor-related).
    non_cursor = [d for d in directories if "cursor" not in d.lower()]
    if not non_cursor:
        return None
    inherits_raw = section.get("Inherits", "")
    inherits = [t.strip() for t in inherits_raw.split(",") if t.strip()]
    name = section.get("Name", "").strip() or os.path.basename(theme_dir)
    comment = section.get("Comment", "").strip()
    return {
        "name": name,
        "comment": comment,
        "inherits": inherits,
        "directories": directories,
        "parser": parser,
    }


def directory_rank(rel_dir, is_svg, meta_section=None):
    """Higher score means better icon asset quality for UI scaling."""
    lower = rel_dir.lower()
    if is_svg:
        if "scalable" in lower:
            return (1, 10)
        match = SIZE_RE.search(lower)
        if match:
            size = int(match.group(1))
            return (1, SVG_SIZE_RANK.get(size, 1))
        if meta_section is not None and (
            meta_section.get("Type", "").lower() == "scalable"
        ):
            return (1, 9)
        return (1, 1)

    match = SIZE_RE.search(lower)
    if match:
        size = int(match.group(1))
        return (0, PNG_SIZE_RANK.get(size, 0))
    return (0, 0)


def theme_chain(theme_id):
    """Breadth-first inheritance chain starting at `theme_id`, ending with hicolor."""
    ordered = []
    seen = set()
    queue = [(theme_id, 0)]
    while queue:
        current, depth = queue.pop(0)
        if not current or current in seen:
            continue
        seen.add(current)
        ordered.append(current)
        if depth >= MAX_INHERIT_DEPTH:
            continue
        for theme_dir in find_theme_dirs(current):
            meta = parse_index_theme(theme_dir)
            if meta:
                for parent in meta["inherits"]:
                    if parent not in seen:
                        queue.append((parent, depth + 1))
                break
    if "hicolor" not in seen:
        ordered.append("hicolor")
    return ordered


def chain_fingerprint(chain):
    """Lightweight mtime fingerprint for invalidating cached theme indices."""
    items = []
    for current in chain:
        for theme_dir in find_theme_dirs(current):
            try:
                dir_mtime = os.stat(theme_dir).st_mtime_ns
            except OSError:
                continue
            index_path = os.path.join(theme_dir, "index.theme")
            try:
                idx_mtime = os.stat(index_path).st_mtime_ns
            except OSError:
                idx_mtime = 0
            items.append([theme_dir, dir_mtime, idx_mtime])
    return {"chain": chain, "dirs": items}


def cache_path_for(theme_id):
    safe = SAFE_ID_RE.sub("_", theme_id)
    return os.path.join(CACHE_DIR, f"icon-index-{safe}.json")


def load_cached_index(theme_id, fingerprint):
    path = cache_path_for(theme_id)
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, ValueError):
        return None
    if (
        isinstance(data, dict)
        and data.get("version") == CACHE_VERSION
        and data.get("fingerprint") == fingerprint
        and isinstance(data.get("index"), dict)
    ):
        return data["index"]
    return None


def save_cached_index(theme_id, fingerprint, mapping):
    path = cache_path_for(theme_id)
    tmp_path = path + ".tmp"
    try:
        os.makedirs(CACHE_DIR, exist_ok=True)
        with open(tmp_path, "w", encoding="utf-8") as handle:
            json.dump(
                {
                    "version": CACHE_VERSION,
                    "fingerprint": fingerprint,
                    "index": mapping,
                },
                handle,
            )
        os.replace(tmp_path, path)
    except OSError:
        try:
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
        except OSError:
            pass


def index_theme(theme_id, max_depth=MAX_INHERIT_DEPTH):
    """Build `{stem: abs_path}` across `theme_id` and its inheritance chain."""
    if not theme_id:
        return {}
    chain = theme_chain(theme_id)
    if max_depth is not None:
        chain = chain[: max(1, max_depth + 2)]

    fingerprint = chain_fingerprint(chain)
    cached = load_cached_index(theme_id, fingerprint)
    if cached is not None:
        return cached

    best = {}  # stem -> (priority_tuple, path)
    for theme_pos, current in enumerate(chain):
        for theme_dir in find_theme_dirs(current):
            meta = parse_index_theme(theme_dir)
            if not meta:
                continue
            parser = meta["parser"]
            extra = parser["Icon Theme"].get("ScaledDirectories", "")
            all_dirs = list(meta["directories"]) + [
                d.strip() for d in extra.split(",") if d.strip()
            ]
            for rel_dir in all_dirs:
                lower = rel_dir.lower()
                if "cursor" in lower or "symbolic" in lower:
                    continue
                sec = parser[rel_dir] if parser.has_section(rel_dir) else None
                context = sec.get("Context", "").lower() if sec else ""
                in_context = any(part in lower for part in INDEX_CONTEXTS)
                if not in_context and context not in (
                    "applications", "places", "categories", "devices", "status",
                ):
                    continue
                full_dir = os.path.join(theme_dir, rel_dir)
                try:
                    with os.scandir(full_dir) as entries:
                        svg_rank = (-theme_pos, *directory_rank(rel_dir, True, sec))
                        png_rank = (-theme_pos, *directory_rank(rel_dir, False, sec))
                        for entry in entries:
                            filename = entry.name
                            if filename.endswith(".svg"):
                                stem = filename[:-4]
                                rank = svg_rank
                            elif filename.endswith(".png"):
                                stem = filename[:-4]
                                rank = png_rank
                            else:
                                continue
                            prev = best.get(stem)
                            if prev is None or rank > prev[0]:
                                best[stem] = (rank, entry.path)
                            low_stem = stem.lower()
                            if low_stem != stem:
                                prev_low = best.get(low_stem)
                                if prev_low is None or rank > prev_low[0]:
                                    best[low_stem] = (rank, entry.path)
                except OSError:
                    continue

    mapping = {stem: pair[1] for stem, pair in best.items()}
    save_cached_index(theme_id, fingerprint, mapping)
    return mapping


def preview_icons_for(theme_id):
    """Directly probe up to 4 sample icon files without scanning whole dirs."""
    chain = theme_chain(theme_id)
    probe_dirs = []
    for current in chain:
        for theme_dir in find_theme_dirs(current):
            for rel in PREVIEW_DIR_PREFS:
                candidate = os.path.join(theme_dir, rel)
                if os.path.isdir(candidate):
                    probe_dirs.append(candidate)

    previews = []
    seen_paths = set()
    for group in PREVIEW_GROUPS:
        chosen = ""
        for probe_dir in probe_dirs:
            for name in group:
                for ext in (".svg", ".png"):
                    path = os.path.join(probe_dir, name + ext)
                    if os.path.isfile(path):
                        chosen = path
                        break
                if chosen:
                    break
            if chosen:
                break
        if chosen and chosen not in seen_paths:
            seen_paths.add(chosen)
            previews.append(chosen)
    return previews


def list_themes():
    """Return sorted list of valid installed icon themes with sample previews."""
    discovered = {}
    for base in ICON_SEARCH_DIRS:
        if not os.path.isdir(base):
            continue
        try:
            names = sorted(os.listdir(base))
        except OSError:
            continue
        for entry in names:
            if entry in SKIP_THEMES or entry.startswith(".") or entry in discovered:
                continue
            theme_dir = os.path.join(base, entry)
            if not os.path.isdir(theme_dir):
                continue
            meta = parse_index_theme(theme_dir)
            if not meta:
                continue
            discovered[entry] = {
                "id": entry,
                "name": meta["name"],
                "comment": meta["comment"],
                "inherits": meta["inherits"],
                "previews": preview_icons_for(entry),
            }

    return sorted(
        discovered.values(),
        key=lambda item: (
            0 if item["id"] == "yedotfileos" else 1,
            item["name"].lower(),
        ),
    )


def default_external_theme():
    """Pick the default icon theme when resetting `iconTheme` to Auto."""
    if find_theme_dirs("yedotfileos"):
        return "yedotfileos"
    if find_theme_dirs("Papirus-Dark"):
        return "Papirus-Dark"
    return "breeze"


def update_gtk_settings_ini(gtk_dir, target):
    """Update gtk-icon-theme-name in `<gtk_dir>/settings.ini`, preserving keys."""
    if os.path.islink(gtk_dir):
        return
    try:
        os.makedirs(gtk_dir, exist_ok=True)
    except OSError:
        return
    path = os.path.join(gtk_dir, "settings.ini")
    parser = configparser.RawConfigParser(strict=False)
    parser.optionxform = str
    if os.path.isfile(path):
        try:
            parser.read(path, encoding="utf-8")
        except (OSError, UnicodeDecodeError, configparser.Error):
            return
    if not parser.has_section("Settings"):
        parser.add_section("Settings")
    parser.set("Settings", "gtk-icon-theme-name", target)
    temp_path = path + ".yedotfileos"
    try:
        with open(temp_path, "w", encoding="utf-8") as handle:
            parser.write(handle, space_around_delimiters=False)
        os.replace(temp_path, path)
    except OSError:
        try:
            if os.path.exists(temp_path):
                os.remove(temp_path)
        except OSError:
            pass


def apply_theme(theme_id):
    """Apply `theme_id` (or Auto when empty) to GTK settings.ini and gsettings."""
    raw = (theme_id or "").strip()
    target = default_external_theme() if raw in ("", "auto") else raw
    if not find_theme_dirs(target):
        return {
            "ok": False,
            "theme": target,
            "error": f"Icon theme not found: {target}",
        }

    if shutil.which("gsettings"):
        try:
            subprocess.run(
                [
                    "gsettings", "set",
                    "org.gnome.desktop.interface", "icon-theme", target,
                ],
                capture_output=True, text=True, timeout=5,
            )
        except (OSError, subprocess.SubprocessError):
            pass

    for subdir in ("gtk-3.0", "gtk-4.0"):
        update_gtk_settings_ini(os.path.join(XDG_CONFIG_HOME, subdir), target)

    return {"ok": True, "theme": target}


def search_icons(theme_id, query, limit=40):
    """Search indexed icons matching `query` case-insensitively."""
    chosen = (theme_id or "").strip() or (
        "Papirus-Dark" if find_theme_dirs("Papirus-Dark") else default_external_theme()
    )
    needle = (query or "").strip().lower()
    mapping = index_theme(chosen)
    matches = []
    seen_paths = set()
    for stem in sorted(mapping.keys()):
        if needle and needle not in stem.lower():
            continue
        path = mapping[stem]
        if path in seen_paths:
            continue
        seen_paths.add(path)
        matches.append({"name": stem, "path": path})
        if len(matches) >= limit:
            break
    return matches


def main():
    if len(sys.argv) < 2:
        sys.stderr.write(
            "Usage: icons.py list-themes | index <theme> | apply <theme> "
            "| search <theme> <query>\n"
        )
        sys.exit(1)

    action = sys.argv[1]
    if action == "list-themes":
        print(json.dumps(list_themes()))
    elif action == "index":
        theme_id = sys.argv[2] if len(sys.argv) >= 3 else ""
        print(json.dumps(index_theme(theme_id)))
    elif action == "apply":
        theme_id = sys.argv[2] if len(sys.argv) >= 3 else ""
        print(json.dumps(apply_theme(theme_id)))
    elif action == "search":
        theme_id = sys.argv[2] if len(sys.argv) >= 3 else ""
        query = sys.argv[3] if len(sys.argv) >= 4 else ""
        print(json.dumps(search_icons(theme_id, query)))
    else:
        sys.stderr.write(f"Unknown action: {action}\n")
        sys.exit(1)


if __name__ == "__main__":
    main()
