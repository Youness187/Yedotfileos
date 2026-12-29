#!/usr/bin/env python3
# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   P A C K A G E S                                                        │
# │   package queries · pacman/AUR or dnf/rpm, read only                     │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""Read the package database and search the repositories (and AUR on Arch).

    installed        every installed package, with its description, install
                     reason and whether it is foreign, plus the AUR helper
    updates          available updates from dnf or pacman/checkupdates (+ AUR)
    search TERM      packages whose name contains TERM, from the sync
                     databases (and the AUR on Arch), ranked exact, prefix,
                     substring

Read-only: installing and upgrading run in a terminal, where the package
manager can ask for a password and confirmation. On Arch, the AUR is searched
over its RPC; offline, the AUR part is null and the repositories still answer.
On Fedora, `rpm` and `dnf` answer directly.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import threading
import urllib.parse
import urllib.request

AUR_RPC = "https://aur.archlinux.org/rpc/v5"
AUR_TIMEOUT = 8

# Maximum rows returned by a search.
LISTED = 160

# Supported AUR helpers, in order of preference. `setup` builds yay-bin when
# neither is installed.
HELPERS = ("yay", "paru")

ENV = dict(os.environ, LANG="C", LC_ALL="C")


def run(command):
    try:
        return subprocess.run(command, capture_output=True, text=True,
                              timeout=60, env=ENV)
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"{command[0]} failed: {error}", file=sys.stderr)
        return None


def manager():
    if shutil.which("pacman"):
        return "pacman"
    if shutil.which("dnf") and shutil.which("rpm"):
        return "dnf"
    return ""


def helper():
    return next((name for name in HELPERS if shutil.which(name)), "")


def format_bytes(size_text):
    try:
        value = float(size_text)
    except ValueError:
        return ""
    for unit in ("B", "KiB", "MiB", "GiB"):
        if value < 1024 or unit == "GiB":
            return f"{value:.2f} {unit}"
        value /= 1024
    return ""


def rpm_installed_names():
    result = run(["rpm", "-qa", "--qf", "%{NAME}\n"])
    if result is None or result.returncode != 0:
        return set()
    return set(result.stdout.split())


def rpm_installed_versions():
    result = run(["rpm", "-qa", "--qf", "%{NAME}\t%{VERSION}-%{RELEASE}\n"])
    if result is None or result.returncode != 0:
        return {}
    versions = {}
    for line in result.stdout.splitlines():
        name, sep, version = line.partition("\t")
        if sep and name and name not in versions:
            versions[name] = version.strip()
    return versions


def updates_dnf():
    # dnf check-upgrade exits 100 when updates exist, 0 when up to date,
    # and anything else on error.
    result = run(["dnf", "check-upgrade", "-q"])
    if result is None or result.returncode not in (0, 100):
        print(json.dumps({"available": False, "manager": "dnf", "updates": []}))
        return

    if result.returncode == 0:
        print(json.dumps({
            "available": True,
            "manager": "dnf",
            "helper": "",
            "updates": [],
        }))
        return

    current = rpm_installed_versions()
    updates = []
    seen = set()
    for raw in result.stdout.splitlines():
        line = raw.strip()
        if not line:
            continue
        lower = line.lower()
        if lower.startswith("obsoleting packages") or lower.startswith("security:"):
            break
        parts = line.split()
        if len(parts) < 3:
            continue
        pkg_arch, new_version, repo = parts[0], parts[1], parts[2]
        name = pkg_arch.rsplit(".", 1)[0] if "." in pkg_arch else pkg_arch
        if name in seen:
            continue
        seen.add(name)
        updates.append({
            "name": name,
            "from": current.get(name, ""),
            "to": new_version,
            "source": repo,
            "description": "",
            "installed": True,
        })

    updates.sort(key=lambda row: row["name"].lower())
    print(json.dumps({
        "available": True,
        "manager": "dnf",
        "helper": "",
        "updates": updates,
    }))


def parse_arrow_updates(stdout, source):
    rows = []
    for raw in stdout.splitlines():
        line = raw.strip()
        if not line or "->" not in line:
            continue
        parts = line.split()
        # Expected: <name> <old> -> <new>
        if len(parts) >= 4 and parts[2] == "->":
            rows.append({
                "name": parts[0],
                "from": parts[1],
                "to": parts[3],
                "source": source,
                "description": "",
                "installed": True,
            })
    return rows


def updates_pacman():
    hlp = helper()
    has_check = bool(shutil.which("checkupdates"))
    if not has_check and not hlp:
        print(json.dumps({
            "available": False,
            "manager": "pacman",
            "helper": "",
            "updates": [],
        }))
        return

    updates = []
    seen = set()
    repo_ok = False

    if has_check:
        # checkupdates exits 2 when there are no updates, 0 when updates exist.
        result = run(["checkupdates"])
        if result is not None and result.returncode in (0, 2):
            repo_ok = True
            if result.returncode == 0:
                for row in parse_arrow_updates(result.stdout, "repo"):
                    if row["name"] not in seen:
                        seen.add(row["name"])
                        updates.append(row)

    aur_ok = False
    if hlp:
        result = run([hlp, "-Qua"])
        # yay/paru exit 1 when there are no AUR updates, 0 when updates exist.
        if result is not None and result.returncode in (0, 1):
            aur_ok = True
            if result.returncode == 0:
                for row in parse_arrow_updates(result.stdout, "aur"):
                    if row["name"] not in seen:
                        seen.add(row["name"])
                        updates.append(row)

    updates.sort(key=lambda row: row["name"].lower())
    print(json.dumps({
        "available": repo_ok or aur_ok,
        "manager": "pacman",
        "helper": hlp,
        "updates": updates,
    }))


def dnf_userinstalled():
    result = run(["dnf", "repoquery", "--userinstalled", "--qf", "%{name}\n"])
    if result is None or result.returncode != 0:
        return None
    return set(result.stdout.split())


def installed_dnf():
    result = run(["rpm", "-qa", "--qf", "%{NAME}\t%{VERSION}-%{RELEASE}\t%{SIZE}\t%{SUMMARY}\n"])
    if result is None or result.returncode != 0:
        print(json.dumps({"available": False}))
        return

    explicit_set = dnf_userinstalled()
    seen = {}
    for line in result.stdout.splitlines():
        parts = line.split("\t", 3)
        if len(parts) < 4 or not parts[0]:
            continue
        name, version, size, summary = parts
        if name in seen:
            continue
        seen[name] = {
            "name": name,
            "version": version,
            "description": summary.strip(),
            "size": format_bytes(size),
            "explicit": True if explicit_set is None else (name in explicit_set),
            "aur": False,
        }

    packages = sorted(seen.values(), key=lambda row: row["name"].lower())
    print(json.dumps({
        "available": True,
        "manager": "dnf",
        "helper": "",
        "packages": packages,
    }))


def search_dnf(term):
    term = term.strip().lower()
    if len(term) < 2:
        print(json.dumps({"term": term, "manager": "dnf", "results": [], "aur": "short"}))
        return

    mine = rpm_installed_names()
    found = {}

    # dnf4 uses %{repoid}; dnf5 uses %{reponame}. Try dnf5 format first, then dnf4.
    for repo_tag in ("%{reponame}", "%{repoid}"):
        result = run([
            "dnf", "repoquery", "--available", "--latest-limit", "1",
            "--qf", f"%{{name}}\t%{{version}}-%{{release}}\t{repo_tag}\t%{{summary}}\n",
            f"*{term}*",
        ])
        if result is None or result.returncode != 0:
            continue
        if repo_tag in result.stdout:
            continue
        for line in result.stdout.splitlines():
            parts = line.split("\t", 3)
            if len(parts) < 4 or not parts[0]:
                continue
            name, version, repo, summary = parts
            if term not in name.lower():
                continue
            if name not in found or (name in mine and not found[name]["installed"]):
                found[name] = {
                    "name": name,
                    "version": version,
                    "source": repo.strip(),
                    "installed": name in mine,
                    "description": summary.strip(),
                }
        break

    rows = sorted(found.values(), key=lambda row: (rank(row["name"].lower(), term), row["name"].lower()))
    print(json.dumps({
        "term": term,
        "manager": "dnf",
        "results": rows[:LISTED],
        "total": len(rows),
        "repos": len(rows),
        "aurCount": 0,
        "aur": "none",
    }))


def foreign():
    """Names installed from outside the sync databases — the AUR, mostly."""
    result = run(["pacman", "-Qqm"])
    if result is None or result.returncode not in (0, 1):
        return set()
    return set(result.stdout.split())


# ── INSTALLED ───────────────────────────────────────────────────────────────


def installed():
    result = run(["pacman", "-Qi"])
    if result is None or result.returncode != 0:
        print(json.dumps({"available": False}))
        return

    aur = foreign()
    packages = []
    entry = {}
    field = ""
    for line in result.stdout.splitlines() + [""]:
        if not line.strip():
            if entry.get("Name"):
                packages.append({
                    "name": entry["Name"],
                    "version": entry.get("Version", ""),
                    "description": entry.get("Description", ""),
                    "size": entry.get("Installed Size", ""),
                    "explicit": entry.get("Install Reason", "").startswith("Explicitly"),
                    "aur": entry["Name"] in aur,
                })
            entry = {}
            field = ""
            continue
        if line.startswith(" ") and field:
            # A value that wraps continues on an indented line.
            entry[field] = f"{entry[field]} {line.strip()}"
            continue
        key, _, value = line.partition(":")
        field = key.strip()
        entry[field] = value.strip()

    print(json.dumps({
        "available": True,
        "manager": "pacman",
        "helper": helper(),
        "packages": packages,
    }))


# ── SEARCH ──────────────────────────────────────────────────────────────────


def rank(name, term):
    """0 exact, 1 prefix, 2 anywhere in the name."""
    if name == term:
        return 0
    return 1 if name.startswith(term) else 2


def repositories(term, into):
    # `pacman -Ss` takes a regular expression and also matches descriptions,
    # so the term is escaped and the results are filtered by name here.
    result = run(["pacman", "-Ss", "--", re.escape(term)])
    found = []
    if result is not None and result.returncode == 0:
        head = None
        for line in result.stdout.splitlines():
            if not line.startswith(" "):
                # extra/firefox 142.0-1 (group) [installed: 141.0-1]
                parts = line.split(" ")
                repo, _, name = parts[0].partition("/")
                head = {
                    "name": name,
                    "version": parts[1] if len(parts) > 1 else "",
                    "source": repo,
                    "installed": "[installed" in line,
                    "description": "",
                }
                found.append(head)
            elif head is not None:
                head["description"] = line.strip()
    into["repos"] = [row for row in found if term in row["name"].lower()]


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "yedotfileos"})
    with urllib.request.urlopen(request, timeout=AUR_TIMEOUT) as response:
        return json.load(response)


def aur(term, into):
    quoted = urllib.parse.quote(term, safe="")
    try:
        answer = fetch(f"{AUR_RPC}/search/{quoted}?by=name")
        prefix = False
        if answer.get("type") == "error":
            # Too many results: ask for the names that START with it, which
            # the RPC answers in order, and then for their details.
            names = fetch(f"{AUR_RPC}/suggest/{quoted}")
            prefix = True
            if not names:
                into["aur"] = []
                into["aurNote"] = "prefix"
                return
            query = urllib.parse.urlencode([("arg[]", name) for name in names])
            answer = fetch(f"{AUR_RPC}/info?{query}")
    except (OSError, ValueError) as error:
        print(f"The AUR did not answer: {error}", file=sys.stderr)
        into["aur"] = None
        return

    mine = foreign()
    into["aur"] = [{
        "name": row.get("Name", ""),
        "version": row.get("Version", ""),
        "source": "aur",
        "installed": row.get("Name", "") in mine,
        "description": row.get("Description") or "",
        "votes": row.get("NumVotes", 0),
        "popularity": row.get("Popularity", 0),
        "outOfDate": row.get("OutOfDate") is not None,
    } for row in answer.get("results", [])]
    into["aurNote"] = "prefix" if prefix else ""


def search(term):
    term = term.strip().lower()
    if len(term) < 2:
        # The RPC rejects single-character terms.
        print(json.dumps({"term": term, "results": [], "aur": "short"}))
        return

    found = {}
    threads = [threading.Thread(target=repositories, args=(term, found)),
               threading.Thread(target=aur, args=(term, found))]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()

    repos = found.get("repos", [])
    remote = found.get("aur")
    # A name in both is the repository's: that is the one pacman installs.
    taken = {row["name"] for row in repos}
    remote_rows = [row for row in (remote or []) if row["name"] not in taken]

    # Match quality first, whichever the source, so `hyprland` ranks above
    # repository packages that merely contain it. Within a tier the
    # repositories lead, and AUR results follow by popularity.
    rows = sorted(repos + remote_rows, key=lambda row: (
        rank(row["name"], term),
        row["source"] == "aur",
        -row.get("popularity", 0),
        row["name"],
    ))

    print(json.dumps({
        "term": term,
        "manager": "pacman",
        "results": rows[:LISTED],
        "total": len(rows),
        "repos": len(repos),
        "aurCount": len(remote_rows),
        "aur": "offline" if remote is None else (found.get("aurNote") or "ok"),
    }))


def main():
    verb = sys.argv[1] if len(sys.argv) > 1 else ""
    mgr = manager()
    if verb == "installed":
        if mgr == "dnf":
            installed_dnf()
        elif mgr == "pacman":
            installed()
        else:
            print(json.dumps({"available": False}))
    elif verb == "updates":
        if mgr == "dnf":
            updates_dnf()
        elif mgr == "pacman":
            updates_pacman()
        else:
            print(json.dumps({"available": False, "updates": []}))
    elif verb == "search" and len(sys.argv) > 2:
        term = " ".join(sys.argv[2:])
        if mgr == "dnf":
            search_dnf(term)
        elif mgr == "pacman":
            search(term)
        else:
            print(json.dumps({"term": term.strip().lower(), "results": [], "aur": "none"}))
    else:
        print("usage: packages.py installed | updates | search TERM", file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
