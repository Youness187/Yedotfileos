#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   L A U N C H E R   P R O V I D E R S                                    │
# │   custom JSON and script launcher items                                  │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""Scan custom launcher providers from $XDG_CONFIG_HOME/yedotfileos/providers.

Supports static ``*.json`` provider files and optional executable ``*.sh`` or
``*.py`` scripts invoked with ``--list`` (1.5s timeout).

JSON providers may declare ``schemaVersion: 1``. ``validate`` checks JSON
providers without running user scripts.
"""

import json
import os
import subprocess
import sys

SCRIPT_EXTENSIONS = (".sh", ".py")
SCRIPT_TIMEOUT_SECONDS = 1.5

SAMPLE_BOOKMARKS = {
    "schemaVersion": 1,
    "name": "Bookmarks",
    "icon": "󰃀",
    "items": [
        {
            "name": "Arch Wiki",
            "subtitle": "Documentation and troubleshooting",
            "icon": "󰣇",
            "keywords": ["arch", "wiki", "docs", "linux"],
            "url": "https://wiki.archlinux.org/",
        },
        {
            "name": "Hyprland Wiki",
            "subtitle": "Compositor configuration guide",
            "icon": "󰖯",
            "keywords": ["hyprland", "wiki", "wayland", "docs"],
            "url": "https://wiki.hypr.land/",
        },
        {
            "name": "Quickshell Docs",
            "subtitle": "QML shell framework reference",
            "icon": "󰘧",
            "keywords": ["quickshell", "qml", "docs"],
            "url": "https://quickshell.outfoxxed.me/docs/",
        },
        {
            "name": "Reload Quickshell",
            "subtitle": "Copy the shell reload command",
            "icon": "󰅍",
            "keywords": ["reload", "restart", "quickshell", "copy"],
            "copy": "qs kill; qs &",
        },
    ],
}


def validate_json_document(doc):
    """Return validation errors for a static provider document."""
    errors = []
    if not isinstance(doc, dict):
        return ["provider must be a JSON object"]
    version = doc.get("schemaVersion", 1)
    if type(version) is not int or version != 1:
        errors.append("schemaVersion must be 1")
    if "name" in doc and not isinstance(doc["name"], str):
        errors.append("name must be a string")
    if "icon" in doc and not isinstance(doc["icon"], str):
        errors.append("icon must be a string")
    raw_items = doc.get("items")
    if not isinstance(raw_items, list) or not raw_items:
        errors.append("items must be a non-empty array")
        return errors
    for index, item in enumerate(raw_items):
        prefix = f"items[{index}]"
        if not isinstance(item, dict):
            errors.append(f"{prefix} must be an object")
            continue
        if not isinstance(item.get("name"), str) or not item["name"].strip():
            errors.append(f"{prefix}.name must be a non-empty string")
        actions = [key for key in ("exec", "url", "copy") if item.get(key)]
        if len(actions) != 1:
            errors.append(f"{prefix} must define exactly one of exec, url, or copy")
        for key in ("exec", "url", "copy", "subtitle", "icon"):
            if key in item and not isinstance(item[key], str):
                errors.append(f"{prefix}.{key} must be a string")
        if "keywords" in item and not isinstance(item["keywords"], (str, list)):
            errors.append(f"{prefix}.keywords must be a string or array")
        elif isinstance(item.get("keywords"), list) and not all(
            isinstance(word, str) for word in item["keywords"]
        ):
            errors.append(f"{prefix}.keywords entries must be strings")
    return errors


def cmd_validate():
    directory = providers_dir()
    results = []
    if not os.path.isdir(directory):
        return {"ok": True, "directory": directory, "providers": []}
    for filename in sorted(os.listdir(directory)):
        if filename.startswith(".") or not filename.lower().endswith(".json"):
            continue
        path = os.path.join(directory, filename)
        if not os.path.isfile(path):
            continue
        try:
            with open(path, encoding="utf-8") as handle:
                doc = json.load(handle)
            errors = validate_json_document(doc)
        except (OSError, UnicodeError) as exc:
            errors = [f"cannot read file: {exc}"]
        except json.JSONDecodeError as exc:
            errors = [f"invalid JSON at line {exc.lineno}, column {exc.colno}"]
        results.append({"file": filename, "ok": not errors, "errors": errors})
    return {
        "ok": all(provider["ok"] for provider in results),
        "directory": directory,
        "providers": results,
    }


def providers_dir():
    config_home = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
    return os.path.join(config_home, "yedotfileos", "providers")


def normalize_keywords(value):
    if isinstance(value, list):
        return " ".join(
            str(entry).strip().lower() for entry in value if str(entry).strip()
        )
    if isinstance(value, str):
        return value.strip().lower()
    return ""


def normalize_items(raw_items, provider_id, provider_name, provider_icon):
    if not isinstance(raw_items, list):
        return []
    items = []
    for idx, entry in enumerate(raw_items):
        if not isinstance(entry, dict):
            continue
        name = str(entry.get("name") or "").strip()
        if not name:
            continue
        exec_cmd = str(entry.get("exec") or "").strip()
        url = str(entry.get("url") or "").strip()
        copy_text = str(entry.get("copy") or "")
        if not exec_cmd and not url and not copy_text:
            continue
        subtitle = str(entry.get("subtitle") or "").strip()
        icon = str(entry.get("icon") or provider_icon or "󰃀").strip()
        keywords = normalize_keywords(entry.get("keywords"))
        items.append(
            {
                "id": f"{provider_id}:{idx}",
                "providerId": provider_id,
                "providerName": provider_name,
                "name": name,
                "subtitle": subtitle,
                "icon": icon,
                "keywords": keywords,
                "exec": exec_cmd,
                "url": url,
                "copy": copy_text,
            }
        )
    return items


def load_json_provider(path, provider_id):
    try:
        with open(path, encoding="utf-8") as handle:
            doc = json.load(handle)
    except (OSError, ValueError):
        return None, []
    if not isinstance(doc, dict):
        return None, []
    name = str(doc.get("name") or provider_id).strip() or provider_id
    icon = str(doc.get("icon") or "󰃀").strip()
    items = normalize_items(doc.get("items"), provider_id, name, icon)
    return {"id": provider_id, "name": name, "kind": "json", "count": len(items)}, items


def load_script_provider(path, provider_id):
    try:
        proc = subprocess.run(
            [path, "--list"],
            capture_output=True,
            text=True,
            timeout=SCRIPT_TIMEOUT_SECONDS,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None, []
    if proc.returncode != 0 or not proc.stdout.strip():
        return None, []
    try:
        doc = json.loads(proc.stdout)
    except ValueError:
        return None, []
    if isinstance(doc, dict):
        name = str(doc.get("name") or provider_id).strip() or provider_id
        icon = str(doc.get("icon") or "󰆍").strip()
        raw_items = doc.get("items")
    elif isinstance(doc, list):
        name = provider_id
        icon = "󰆍"
        raw_items = doc
    else:
        return None, []
    items = normalize_items(raw_items, provider_id, name, icon)
    info = {"id": provider_id, "name": name, "kind": "script", "count": len(items)}
    return info, items


def cmd_list():
    directory = providers_dir()
    providers = []
    all_items = []
    if not os.path.isdir(directory):
        return {
            "ok": True,
            "directory": directory,
            "providers": providers,
            "items": all_items,
        }
    try:
        names = sorted(os.listdir(directory))
    except OSError:
        return {
            "ok": True,
            "directory": directory,
            "providers": providers,
            "items": all_items,
        }
    for filename in names:
        if filename.startswith("."):
            continue
        path = os.path.join(directory, filename)
        if not os.path.isfile(path):
            continue
        stem, ext = os.path.splitext(filename)
        ext_lower = ext.lower()
        info = None
        items = []
        if ext_lower == ".json":
            info, items = load_json_provider(path, stem)
        elif ext_lower in SCRIPT_EXTENSIONS and os.access(path, os.X_OK):
            info, items = load_script_provider(path, stem)
        else:
            continue
        if info is not None:
            providers.append(info)
            all_items.extend(items)
    return {
        "ok": True,
        "directory": directory,
        "providers": providers,
        "items": all_items,
    }


def cmd_init_example():
    directory = providers_dir()
    path = os.path.join(directory, "bookmarks.json")
    try:
        os.makedirs(directory, exist_ok=True)
        if os.path.exists(path):
            return {"ok": True, "path": path, "created": False}
        with open(path, "w", encoding="utf-8") as handle:
            json.dump(SAMPLE_BOOKMARKS, handle, indent=2)
            handle.write("\n")
        return {"ok": True, "path": path, "created": True}
    except OSError as exc:
        return {"ok": False, "path": path, "created": False, "error": str(exc)}


def main(argv):
    action = argv[1] if len(argv) > 1 else ""
    if action == "list":
        result = cmd_list()
        print(json.dumps(result))
        return 0
    if action == "init-example":
        result = cmd_init_example()
        print(json.dumps(result))
        return 0 if result.get("ok") else 1
    if action == "validate":
        result = cmd_validate()
        print(json.dumps(result))
        return 0 if result["ok"] else 1
    msg = {"ok": False, "error": "Usage: launcher_providers.py <list|validate|init-example>"}
    print(json.dumps(msg))
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
