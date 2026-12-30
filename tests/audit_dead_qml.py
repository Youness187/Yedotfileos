#!/usr/bin/env python3
"""Audit qmldir entries, SettingsService Store/alias parity, and orphan QML."""

import pathlib
import re
import sys


REPO = pathlib.Path(__file__).resolve().parents[1]
QS_ROOT = REPO / "home" / ".config" / "quickshell"
QMLDIR = QS_ROOT / "qmldir"
SETTINGS_SERVICE = QS_ROOT / "services" / "SettingsService.qml"

# Intentionally internal Store properties without a public alias.
INTERNAL_STORE_KEYS = {"islandActivitiesSeen"}


def check_qmldir():
    errors = []
    registered = set()
    if not QMLDIR.is_file():
        return ["missing home/.config/quickshell/qmldir"], registered
    for lineno, raw in enumerate(QMLDIR.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        for token in line.split():
            if token.endswith(".qml"):
                registered.add(token)
                if not (QS_ROOT / token).is_file():
                    errors.append(f"qmldir:{lineno}: missing file {token}")
    return errors, registered


def check_settings_parity():
    errors = []
    if not SETTINGS_SERVICE.is_file():
        return ["missing services/SettingsService.qml"]
    text = SETTINGS_SERVICE.read_text(encoding="utf-8")
    match = re.search(r"component\s+Store\s*:\s*JsonAdapter\s*\{(.*)", text, re.S)
    if not match:
        return ["SettingsService.qml: could not locate component Store: JsonAdapter"]
    store_body = match.group(1)
    store_props = re.findall(r"^\s*property\s+\w+\s+(\w+)\s*:", store_body, re.M)
    aliases = set(
        re.findall(r"property\s+alias\s+(\w+)\s*:\s*config\.\1\b", text)
    )
    for prop in store_props:
        if prop in INTERNAL_STORE_KEYS:
            continue
        if prop not in aliases:
            errors.append(
                f"SettingsService.qml: Store property '{prop}' has no matching alias"
            )
    return errors


def find_orphans(registered):
    qml_files = sorted(QS_ROOT.rglob("*.qml"))
    texts = {
        str(path.relative_to(QS_ROOT)): path.read_text(encoding="utf-8")
        for path in qml_files
    }
    orphans = []
    for path in qml_files:
        rel = str(path.relative_to(QS_ROOT))
        if rel == "shell.qml" or rel in registered:
            continue
        pattern = re.compile(r"\b" + re.escape(path.stem) + r"\b")
        referenced = any(
            other != rel and pattern.search(body) for other, body in texts.items()
        )
        if not referenced:
            orphans.append(rel)
    return orphans


def main():
    qmldir_errors, registered = check_qmldir()
    parity_errors = check_settings_parity()
    orphans = find_orphans(registered)

    if orphans:
        print("Orphaned QML files (informational):")
        for rel in orphans:
            print(f"  - {rel}")

    errors = qmldir_errors + parity_errors
    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    print(
        f"ok: {len(registered)} qmldir entries verified, "
        "SettingsService Store/alias parity clean"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
