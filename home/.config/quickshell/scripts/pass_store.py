#!/usr/bin/env python3
# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   P A S S   S T O R E                                                    │
# │   pass (passwordstore.org) backend · list, copy, otp, create, remove     │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""JSON backend for managing passwords via `pass` (passwordstore.org).

Actions (each prints one JSON line on stdout):
  status
  list
  copy <name>
  copy-user <name>
  copy-otp <name>
  fields <name>
  generate <name> [--length N] [--no-symbols] [--user U] [--url URL] [--force]
  insert <name> [--user U] [--url URL] [--force]    (reads password from stdin)
  remove <name>
  autotype <name> [--mode pass|both]

Secrets are always passed over stdin, never in argv, and clipboard writes
suppress Yedotfileos's clipboard watcher while scheduling a hash-checked clear.
"""

import base64
import hashlib
import hmac
import json
import os
import re
import secrets
import shutil
import string
import struct
import subprocess
import sys
import time
import urllib.parse
from pathlib import Path

USER_KEYS = {"user", "username", "login", "email", "account"}
URL_KEYS = {"url", "uri", "website", "host", "site"}
FIELD_RE = re.compile(r"^([A-Za-z][A-Za-z0-9 _-]{0,31})\s*[:=]\s*(.*)$")
SAFE_SYMBOLS = "!@#$%^&*()-_=+[]{}.,:?"


def emit(payload):
    print(json.dumps(payload, ensure_ascii=False))


def store_dir():
    raw = os.environ.get("PASSWORD_STORE_DIR") or "~/.password-store"
    return Path(raw).expanduser()


def clip_timeout():
    raw = os.environ.get("PASSWORD_STORE_CLIP_TIME", "45")
    try:
        return max(5, min(600, int(raw)))
    except ValueError:
        return 45


def suppress_path():
    runtime = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
    return Path(runtime) / "yedotfileos-clipboard-suppress"


def valid_name(name):
    if not name or "\x00" in name or "\n" in name or "\r" in name:
        return False
    if name.startswith("/") or name.endswith("/"):
        return False
    parts = name.split("/")
    for part in parts:
        if not part or part in (".", "..") or part.startswith("."):
            return False
    return True


def has_otp_ext():
    if not shutil.which("pass"):
        return False
    ext_dirs = [
        Path(os.environ.get("PASSWORD_STORE_EXTENSIONS_DIR") or "/nonexistent"),
        store_dir() / ".extensions",
        Path("/usr/lib/password-store/extensions"),
        Path("/usr/libexec/password-store/extensions"),
        Path("/usr/lib64/password-store/extensions"),
    ]
    for folder in ext_dirs:
        if (folder / "otp.bash").is_file():
            return True
    return False


def store_status():
    root = store_dir()
    available = shutil.which("pass") is not None
    initialized = (root / ".gpg-id").is_file()
    has_autotype = bool(shutil.which("ydotool") or shutil.which("wtype"))
    return {
        "available": available,
        "initialized": initialized,
        "dir": str(root),
        "hasOtp": has_otp_ext(),
        "hasAutotype": has_autotype,
        "hasGit": (root / ".git").is_dir(),
    }


def list_entries():
    info = store_status()
    root = store_dir()
    entries = []
    if info["initialized"] and root.is_dir():
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = sorted(
                d for d in dirnames if not d.startswith(".")
            )
            rel_dir = Path(dirpath).relative_to(root)
            for fname in sorted(filenames):
                if fname.startswith(".") or not fname.endswith(".gpg"):
                    continue
                full = Path(dirpath) / fname
                rel = (rel_dir / fname[:-4]).as_posix()
                if rel.startswith("./"):
                    rel = rel[2:]
                folder, _, label = rel.rpartition("/")
                try:
                    modified = int(full.stat().st_mtime * 1000)
                except OSError:
                    modified = 0
                entries.append({
                    "name": rel,
                    "folder": folder,
                    "label": label or rel,
                    "modified": modified,
                })
    entries.sort(key=lambda item: item["name"].lower())
    info["entries"] = entries
    return info


def suppress_watcher(seconds=3.0):
    path = suppress_path()
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        flags = os.O_WRONLY | os.O_CREAT | os.O_TRUNC
        fd = os.open(str(path), flags, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(f"{time.time() + seconds:.3f}\n")
    except OSError:
        pass


def schedule_clear(secret_bytes, delay):
    digest = hashlib.sha256(secret_bytes).hexdigest()
    try:
        subprocess.Popen(
            [sys.executable, os.path.abspath(__file__), "_clear",
             str(delay), digest],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except OSError:
        pass


def clear_if_matching(delay, digest):
    try:
        wait = max(1.0, float(delay))
    except ValueError:
        return
    time.sleep(wait)
    if not shutil.which("wl-paste") or not shutil.which("wl-copy"):
        return
    try:
        res = subprocess.run(
            ["wl-paste", "--no-newline"],
            capture_output=True,
            timeout=5,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return
    if res.returncode != 0:
        return
    if hashlib.sha256(res.stdout).hexdigest() == digest:
        try:
            subprocess.run(
                ["wl-copy", "--clear"],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=5,
                check=False,
            )
        except (OSError, subprocess.SubprocessError):
            pass


def copy_secret(text, clear_after=True, sensitive=True):
    if not shutil.which("wl-copy"):
        return "wl-copy is not installed"
    payload = text.encode("utf-8")
    suppress_watcher(3.0)
    cmd = ["wl-copy", "--trim-newline"]
    if sensitive:
        cmd.append("--sensitive")
    try:
        res = subprocess.run(
            cmd,
            input=payload,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=5,
            check=False,
        )
        if res.returncode != 0 and sensitive:
            res = subprocess.run(
                ["wl-copy", "--trim-newline"],
                input=payload,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=5,
                check=False,
            )
    except (OSError, subprocess.SubprocessError) as err:
        return str(err)
    if res.returncode != 0:
        return "wl-copy failed"
    if clear_after:
        schedule_clear(payload, clip_timeout())
    return None


def pass_show(name):
    if not valid_name(name):
        return None, f"Invalid entry name: {name}"
    if not shutil.which("pass"):
        return None, "pass is not installed"
    try:
        res = subprocess.run(
            ["pass", "show", "--", name],
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
    except (OSError, subprocess.SubprocessError) as err:
        return None, str(err)
    if res.returncode != 0:
        msg = (res.stderr or res.stdout).strip().splitlines()
        return None, msg[-1] if msg else f"Could not read {name}"
    return res.stdout, None


def parse_entry(content):
    lines = content.splitlines()
    password = lines[0] if lines else ""
    username = ""
    url = ""
    otp_uri = ""
    extra_keys = []
    for raw in lines[1:]:
        line = raw.strip()
        if not line:
            continue
        if line.lower().startswith("otpauth://"):
            otp_uri = line
            continue
        match = FIELD_RE.match(line)
        if not match:
            continue
        key = match.group(1).strip().lower()
        value = match.group(2).strip()
        if key in USER_KEYS and not username:
            username = value
        elif key in URL_KEYS and not url:
            url = value
        elif key == "otpauth" and value.lower().startswith("otpauth://"):
            otp_uri = value
        else:
            extra_keys.append(match.group(1).strip())
    return {
        "password": password,
        "username": username,
        "url": url,
        "otp_uri": otp_uri,
        "extra_keys": extra_keys,
    }


def compute_totp(uri, now=None):
    parsed = urllib.parse.urlparse(uri)
    if parsed.scheme != "otpauth" or parsed.netloc.lower() != "totp":
        raise ValueError("Unsupported otpauth URI (expected totp)")
    params = urllib.parse.parse_qs(parsed.query)
    raw_secret = (params.get("secret", [""])[0]).replace(" ", "").upper()
    if not raw_secret:
        raise ValueError("Missing secret in otpauth URI")
    padding = (-len(raw_secret)) % 8
    key = base64.b32decode(raw_secret + ("=" * padding), casefold=True)
    digits = int(params.get("digits", ["6"])[0])
    period = max(1, int(params.get("period", ["30"])[0]))
    algo_name = params.get("algorithm", ["SHA1"])[0].upper()
    algos = {
        "SHA1": hashlib.sha1,
        "SHA256": hashlib.sha256,
        "SHA512": hashlib.sha512,
    }
    digestmod = algos.get(algo_name)
    if digestmod is None:
        raise ValueError(f"Unsupported TOTP algorithm: {algo_name}")
    ts = int(time.time() if now is None else now)
    counter = ts // period
    remaining = period - (ts % period)
    msg = struct.pack(">Q", counter)
    mac = hmac.new(key, msg, digestmod).digest()
    offset = mac[-1] & 0x0F
    code_int = struct.unpack(">I", mac[offset:offset + 4])[0] & 0x7FFFFFFF
    code = str(code_int % (10 ** digits)).zfill(digits)
    return code, remaining


def action_copy(name):
    content, err = pass_show(name)
    if err:
        return {"error": err}
    parsed = parse_entry(content)
    if not parsed["password"]:
        return {"error": f"No password line in {name}"}
    copy_err = copy_secret(parsed["password"], clear_after=True, sensitive=True)
    if copy_err:
        return {"error": copy_err}
    return {"ok": True, "name": name, "field": "password",
            "clearIn": clip_timeout()}


def action_copy_user(name):
    content, err = pass_show(name)
    if err:
        return {"error": err}
    parsed = parse_entry(content)
    if not parsed["username"]:
        return {"error": f"No username field in {name}"}
    copy_err = copy_secret(
        parsed["username"], clear_after=False, sensitive=True
    )
    if copy_err:
        return {"error": copy_err}
    return {"ok": True, "name": name, "field": "username",
            "preview": parsed["username"]}


def action_copy_otp(name):
    if not valid_name(name):
        return {"error": f"Invalid entry name: {name}"}
    if not shutil.which("pass"):
        return {"error": "pass is not installed"}
    if has_otp_ext():
        try:
            res = subprocess.run(
                ["pass", "otp", "--", name],
                capture_output=True,
                text=True,
                timeout=60,
                check=False,
            )
            if res.returncode == 0 and res.stdout.strip():
                code = res.stdout.strip().splitlines()[0].strip()
                copy_err = copy_secret(code, clear_after=True, sensitive=True)
                if copy_err:
                    return {"error": copy_err}
                return {"ok": True, "name": name, "field": "otp",
                        "expiresIn": 30 - (int(time.time()) % 30)}
        except (OSError, subprocess.SubprocessError):
            pass

    content, err = pass_show(name)
    if err:
        return {"error": err}
    parsed = parse_entry(content)
    if not parsed["otp_uri"]:
        return {"error": f"No otpauth://totp URI in {name}"}
    try:
        code, remaining = compute_totp(parsed["otp_uri"])
    except (ValueError, base64.binascii.Error) as totp_err:
        return {"error": str(totp_err)}
    copy_err = copy_secret(code, clear_after=True, sensitive=True)
    if copy_err:
        return {"error": copy_err}
    return {"ok": True, "name": name, "field": "otp",
            "expiresIn": remaining}


def action_fields(name):
    content, err = pass_show(name)
    if err:
        return {"error": err}
    parsed = parse_entry(content)
    return {
        "ok": True,
        "name": name,
        "username": parsed["username"],
        "url": parsed["url"],
        "hasOtp": bool(parsed["otp_uri"]),
        "extraKeys": parsed["extra_keys"],
    }


def generate_password(length, use_symbols=True):
    length = max(8, min(128, int(length)))
    lowers = string.ascii_lowercase
    uppers = string.ascii_uppercase
    digits = string.digits
    classes = [lowers, uppers, digits]
    alphabet = lowers + uppers + digits
    if use_symbols:
        classes.append(SAFE_SYMBOLS)
        alphabet += SAFE_SYMBOLS
    chars = [secrets.choice(group) for group in classes]
    chars.extend(secrets.choice(alphabet) for _ in range(length - len(chars)))
    secrets.SystemRandom().shuffle(chars)
    return "".join(chars)


def build_payload(password, user="", url=""):
    lines = [password]
    if user.strip():
        lines.append(f"user: {user.strip()}")
    if url.strip():
        lines.append(f"url: {url.strip()}")
    return "\n".join(lines) + "\n"


def run_insert(name, payload, force=False):
    if not valid_name(name):
        return f"Invalid entry name: {name}"
    if not shutil.which("pass"):
        return "pass is not installed"
    target = store_dir() / f"{name}.gpg"
    if target.exists() and not force:
        return f"Entry already exists: {name}"
    cmd = ["pass", "insert", "-m"]
    if force:
        cmd.append("-f")
    cmd += ["--", name]
    try:
        res = subprocess.run(
            cmd,
            input=payload,
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
    except (OSError, subprocess.SubprocessError) as err:
        return str(err)
    if res.returncode != 0:
        msg = (res.stderr or res.stdout).strip().splitlines()
        return msg[-1] if msg else f"Could not save {name}"
    return None


def parse_flags(args):
    opts = {"length": 24, "symbols": True, "user": "", "url": "",
            "force": False, "mode": "pass"}
    i = 0
    while i < len(args):
        flag = args[i]
        if flag == "--no-symbols":
            opts["symbols"] = False
        elif flag == "--force":
            opts["force"] = True
        elif flag == "--length" and i + 1 < len(args):
            i += 1
            try:
                opts["length"] = max(8, min(128, int(args[i])))
            except ValueError:
                pass
        elif flag == "--user" and i + 1 < len(args):
            i += 1
            opts["user"] = args[i]
        elif flag == "--url" and i + 1 < len(args):
            i += 1
            opts["url"] = args[i]
        elif flag == "--mode" and i + 1 < len(args):
            i += 1
            if args[i] in ("pass", "both"):
                opts["mode"] = args[i]
        i += 1
    return opts


def action_generate(name, args):
    opts = parse_flags(args)
    password = generate_password(opts["length"], opts["symbols"])
    payload = build_payload(password, opts["user"], opts["url"])
    err = run_insert(name, payload, opts["force"])
    if err:
        return {"error": err}
    copy_err = copy_secret(password, clear_after=True, sensitive=True)
    if copy_err:
        return {"ok": True, "name": name, "generated": True,
                "warning": copy_err}
    return {"ok": True, "name": name, "generated": True,
            "clearIn": clip_timeout()}


def action_insert(name, args):
    opts = parse_flags(args)
    raw = sys.stdin.readline()
    password = raw.rstrip("\r\n")
    if not password:
        return {"error": "Password cannot be empty"}
    payload = build_payload(password, opts["user"], opts["url"])
    err = run_insert(name, payload, opts["force"])
    if err:
        return {"error": err}
    copy_err = copy_secret(password, clear_after=True, sensitive=True)
    if copy_err:
        return {"ok": True, "name": name, "inserted": True,
                "warning": copy_err}
    return {"ok": True, "name": name, "inserted": True,
            "clearIn": clip_timeout()}


def action_remove(name):
    if not valid_name(name):
        return {"error": f"Invalid entry name: {name}"}
    if not shutil.which("pass"):
        return {"error": "pass is not installed"}
    try:
        res = subprocess.run(
            ["pass", "rm", "-f", "--", name],
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
    except (OSError, subprocess.SubprocessError) as err:
        return {"error": str(err)}
    if res.returncode != 0:
        msg = (res.stderr or res.stdout).strip().splitlines()
        return {"error": msg[-1] if msg else f"Could not remove {name}"}
    return {"ok": True, "name": name, "removed": True}


def action_autotype(name, args):
    opts = parse_flags(args)
    content, err = pass_show(name)
    if err:
        return {"error": err}
    parsed = parse_entry(content)
    if not parsed["password"]:
        return {"error": f"No password line in {name}"}
    if opts["mode"] == "both" and parsed["username"]:
        text = f"{parsed['username']}\t{parsed['password']}"
    else:
        text = parsed["password"]
    if shutil.which("ydotool"):
        cmd = ["ydotool", "type", "--file", "-"]
    elif shutil.which("wtype"):
        cmd = ["wtype", "-"]
    else:
        return {"error": "Neither ydotool nor wtype is installed"}
    try:
        res = subprocess.run(
            cmd,
            input=text,
            text=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            timeout=15,
            check=False,
        )
    except (OSError, subprocess.SubprocessError) as run_err:
        return {"error": str(run_err)}
    if res.returncode != 0:
        return {"error": res.stderr.strip() or "Auto-type failed"}
    return {"ok": True, "name": name, "typed": opts["mode"]}


def main():
    args = sys.argv[1:]
    action = args[0] if args else "status"
    rest = args[1:]

    if action == "_clear" and len(rest) >= 2:
        clear_if_matching(rest[0], rest[1])
        return
    if action == "status":
        emit(store_status())
    elif action == "list":
        emit(list_entries())
    elif action == "copy" and rest:
        emit(action_copy(rest[0]))
    elif action == "copy-user" and rest:
        emit(action_copy_user(rest[0]))
    elif action == "copy-otp" and rest:
        emit(action_copy_otp(rest[0]))
    elif action == "fields" and rest:
        emit(action_fields(rest[0]))
    elif action == "generate" and rest:
        emit(action_generate(rest[0], rest[1:]))
    elif action == "insert" and rest:
        emit(action_insert(rest[0], rest[1:]))
    elif action == "remove" and rest:
        emit(action_remove(rest[0]))
    elif action == "autotype" and rest:
        emit(action_autotype(rest[0], rest[1:]))
    else:
        emit({"error": f"Usage or unknown action: {action}"})
        sys.exit(2)


if __name__ == "__main__":
    main()
