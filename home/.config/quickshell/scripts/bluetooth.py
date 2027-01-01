#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   B L U E T O O T H                                                      │
# │   adapter state, scanning and pairing, through bluetoothctl and rfkill   │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""Bluetooth adapter control, scanning, pairing and device listing.

Used as a fallback and recovery path alongside Quickshell.Bluetooth: rfkill
unblocking, bounded scans, and bluetoothctl device operations when BlueZ's
QML object tree is empty or blocked.
"""

import glob
import json
import os
import re
import select
import shutil
import subprocess
import sys
import time

ANSI_RE = re.compile(r"\x1b\[[0-9;]*[a-zA-Z]")
PROMPT_RE = re.compile(r"^(?:\[[^\]]+\][>#]\s*)+")
MAC_RE = re.compile(r"^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){5}$")
DEVICE_LINE_RE = re.compile(
    r"^Device\s+([0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5})(?:\s+(.*))?$"
)
CONTROLLER_LINE_RE = re.compile(
    r"^Controller\s+([0-9A-Fa-f]{2}(?::[0-9A-Fa-f]{2}){5})\b"
)
PARENS_INT_RE = re.compile(r"\((-?\d+)\)")
HEX_INT_RE = re.compile(r"0x([0-9A-Fa-f]+)")
PLAIN_INT_RE = re.compile(r"(-?\d+)")


def strip_ansi(text):
    """Remove ANSI escape sequences and carriage returns from CLI output."""
    if not text:
        return ""
    return ANSI_RE.sub("", text).replace("\r", "")


def valid_mac(mac):
    """Return True when `mac` is a colon-separated 6-octet MAC address."""
    return bool(mac and MAC_RE.match(mac))


def run_cmd(cmd, timeout=10):
    """Run a command with a safe timeout without raising on OS errors."""
    if not cmd or not shutil.which(cmd[0]):
        return None, f"{cmd[0] if cmd else 'command'} is not available"
    try:
        result = subprocess.run(
            cmd, capture_output=True, text=True, timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        return None, f"{cmd[0]} timed out"
    except (OSError, subprocess.SubprocessError) as error:
        return None, str(error)
    return result, None


def extract_error(result, fallback):
    """Pick the most useful line from a failed command's output."""
    if result is None:
        return fallback
    combined = strip_ansi(
        "\n".join(part for part in (result.stderr, result.stdout) if part)
    )
    lines = [line.strip() for line in combined.splitlines() if line.strip()]
    return lines[-1] if lines else fallback


def parse_rfkill_json(text):
    """Parse `rfkill -J list bluetooth` into (has_bt, soft_blocked, hard_blocked)."""
    data = json.loads(text)
    entries = []
    if isinstance(data, dict):
        for value in data.values():
            if isinstance(value, list):
                entries.extend(value)
    elif isinstance(data, list):
        entries = data

    bt_entries = [
        entry for entry in entries
        if isinstance(entry, dict)
        and str(entry.get("type", "")).strip().lower() == "bluetooth"
    ]
    if not bt_entries:
        return False, False, False

    soft = any(
        str(entry.get("soft", "")).strip().lower() in ("blocked", "yes", "1", "true")
        for entry in bt_entries
    )
    hard = any(
        str(entry.get("hard", "")).strip().lower() in ("blocked", "yes", "1", "true")
        for entry in bt_entries
    )
    return True, soft, hard


def parse_rfkill_text(text):
    """Parse `rfkill list bluetooth` into (has_bt, soft_blocked, hard_blocked)."""
    cleaned = strip_ansi(text)
    has_bt = False
    soft = False
    hard = False
    in_bt_block = False

    for raw_line in cleaned.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if not raw_line.startswith((" ", "\t")) and ":" in line:
            in_bt_block = "bluetooth" in line.lower()
            if in_bt_block:
                has_bt = True
            continue
        if not in_bt_block:
            continue
        lower = line.lower()
        if lower.startswith("soft blocked:"):
            if lower.split(":", 1)[1].strip() in ("yes", "blocked"):
                soft = True
        elif lower.startswith("hard blocked:"):
            if lower.split(":", 1)[1].strip() in ("yes", "blocked"):
                hard = True

    return has_bt, soft, hard


def rfkill_probe():
    """Query rfkill for Bluetooth entries and block states."""
    result, _ = run_cmd(["rfkill", "-J", "list", "bluetooth"], timeout=5)
    if result is not None and result.returncode == 0:
        try:
            return parse_rfkill_json(strip_ansi(result.stdout))
        except (ValueError, TypeError):
            pass

    result, _ = run_cmd(["rfkill", "list", "bluetooth"], timeout=5)
    if result is not None and result.returncode == 0:
        return parse_rfkill_text(result.stdout)

    return False, False, False


def rfkill_state():
    """Return (soft_blocked, hard_blocked) for Bluetooth adapters."""
    _, soft, hard = rfkill_probe()
    return soft, hard


def has_hardware():
    """Return True if a Bluetooth HCI device exists in sysfs or rfkill."""
    if glob.glob("/sys/class/bluetooth/hci*"):
        return True
    has_bt, _, _ = rfkill_probe()
    return has_bt


def parse_bool(value):
    return value.strip().lower() in ("yes", "true", "on", "1")


def parse_adapter(text):
    """Parse `bluetoothctl show` output into adapter state fields."""
    info = {
        "hasAdapter": False,
        "adapterAddress": "",
        "adapterName": "",
        "powered": False,
        "discovering": False,
        "discoverable": False,
        "pairable": False,
    }
    alias = ""
    name = ""
    for raw_line in strip_ansi(text).splitlines():
        line = raw_line.strip()
        if not line:
            continue
        match = CONTROLLER_LINE_RE.match(line)
        if match:
            info["hasAdapter"] = True
            info["adapterAddress"] = match.group(1).upper()
            continue
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        key = key.strip()
        value = value.strip()
        if key == "Alias":
            alias = value
        elif key == "Name":
            name = value
        elif key == "Powered":
            info["powered"] = parse_bool(value)
        elif key == "Discovering":
            info["discovering"] = parse_bool(value)
        elif key == "Discoverable":
            info["discoverable"] = parse_bool(value)
        elif key == "Pairable":
            info["pairable"] = parse_bool(value)

    info["adapterName"] = alias or name
    return info


def is_mac_name(value, address):
    """Return True when a device Name merely repeats its MAC address."""
    cleaned = (value or "").strip().lower()
    if not cleaned:
        return True
    addr = (address or "").strip().lower()
    return cleaned == addr or cleaned == addr.replace(":", "-")


def parse_devices_list(text):
    """Parse `bluetoothctl devices` lines into (MAC, label) pairs."""
    devices = []
    for raw_line in strip_ansi(text).splitlines():
        match = DEVICE_LINE_RE.match(raw_line.strip())
        if match:
            devices.append((match.group(1).upper(), (match.group(2) or "").strip()))
    return devices


def parse_battery(value):
    """Parse `Battery Percentage: 0x55 (85)` into (available, 0.0..1.0)."""
    parens = PARENS_INT_RE.search(value)
    if parens:
        pct = int(parens.group(1))
    else:
        hex_match = HEX_INT_RE.search(value)
        if hex_match:
            pct = int(hex_match.group(1), 16)
        else:
            plain = PLAIN_INT_RE.search(value)
            if not plain:
                return False, 0.0
            pct = int(plain.group(1))
    pct = max(0, min(100, pct))
    return True, round(pct / 100.0, 4)


def parse_rssi(value):
    """Parse `RSSI: 0xffffffc4 (-60)` or `RSSI: -60` into an int or None."""
    parens = PARENS_INT_RE.search(value)
    if parens:
        return int(parens.group(1))
    plain = PLAIN_INT_RE.search(value)
    return int(plain.group(1)) if plain else None


def parse_device_info(
    mac, text, fallback_label="", paired_hint=False, connected_hint=False
):
    """Parse `bluetoothctl info <mac>` into a QML-compatible device dict."""
    address = mac.upper()
    alias = ""
    raw_name = ""
    icon = ""
    connected = bool(connected_hint)
    paired = bool(paired_hint)
    trusted = False
    blocked = False
    battery_available = False
    battery = 0.0
    rssi = None

    for raw_line in strip_ansi(text).splitlines():
        line = raw_line.strip()
        if not line:
            continue
        match = DEVICE_LINE_RE.match(line)
        if match:
            address = match.group(1).upper()
            continue
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        key = key.strip()
        value = value.strip()
        if key == "Alias":
            alias = value
        elif key == "Name":
            raw_name = value
        elif key == "Icon":
            icon = value
        elif key == "Connected":
            connected = connected or parse_bool(value)
        elif key == "Paired":
            paired = paired or parse_bool(value)
        elif key == "Trusted":
            trusted = parse_bool(value)
        elif key == "Blocked":
            blocked = parse_bool(value)
        elif key == "Battery Percentage":
            battery_available, battery = parse_battery(value)
        elif key == "RSSI":
            rssi = parse_rssi(value)

    device_name = raw_name if raw_name and not is_mac_name(raw_name, address) else ""
    display_name = alias or raw_name or fallback_label or address
    return {
        "address": address,
        "alias": alias,
        "name": display_name,
        "deviceName": device_name,
        "icon": icon,
        "connected": connected,
        "paired": paired,
        "trusted": trusted,
        "blocked": blocked,
        "pairing": False,
        "batteryAvailable": battery_available,
        "battery": battery,
        "rssi": rssi,
    }


def query_adapter():
    result, _ = run_cmd(["bluetoothctl", "show"], timeout=8)
    if result is None:
        return parse_adapter("")
    if result.returncode != 0 and "Controller " not in strip_ansi(result.stdout):
        return parse_adapter("")
    return parse_adapter(result.stdout)


def list_devices():
    """Merge all, paired and connected device lists and enrich via `info`."""
    labels = {}
    order = []

    def record(entries):
        macs = set()
        for mac, label in entries:
            if mac not in labels:
                order.append(mac)
                labels[mac] = label
            elif not labels[mac] and label:
                labels[mac] = label
            macs.add(mac)
        return macs

    all_res, _ = run_cmd(["bluetoothctl", "devices"], timeout=8)
    if all_res is not None and all_res.returncode == 0:
        record(parse_devices_list(all_res.stdout))

    paired_res, _ = run_cmd(["bluetoothctl", "devices", "Paired"], timeout=8)
    if paired_res is None or paired_res.returncode != 0:
        paired_res, _ = run_cmd(["bluetoothctl", "paired-devices"], timeout=8)
    paired_macs = (
        record(parse_devices_list(paired_res.stdout))
        if paired_res is not None and paired_res.returncode == 0
        else set()
    )

    conn_res, _ = run_cmd(["bluetoothctl", "devices", "Connected"], timeout=8)
    connected_macs = (
        record(parse_devices_list(conn_res.stdout))
        if conn_res is not None and conn_res.returncode == 0
        else set()
    )

    devices = []
    for mac in order:
        info_res, _ = run_cmd(["bluetoothctl", "info", mac], timeout=5)
        info_text = (
            info_res.stdout
            if info_res is not None and info_res.returncode == 0
            else ""
        )
        devices.append(
            parse_device_info(
                mac,
                info_text,
                fallback_label=labels.get(mac, ""),
                paired_hint=mac in paired_macs,
                connected_hint=mac in connected_macs,
            )
        )
    return devices


def get_status():
    soft_blocked, hard_blocked = rfkill_state()
    hw = has_hardware()
    adapter = query_adapter()
    available = adapter["hasAdapter"] or hw
    devices = list_devices() if adapter["hasAdapter"] else []
    return {
        "available": available,
        "hasHardware": hw,
        "softBlocked": soft_blocked,
        "hardBlocked": hard_blocked,
        "adapterName": adapter["adapterName"],
        "adapterAddress": adapter["adapterAddress"],
        "powered": adapter["powered"],
        "discovering": adapter["discovering"],
        "discoverable": adapter["discoverable"],
        "pairable": adapter["pairable"],
        "devices": devices,
    }


def cmd_power(state):
    if state not in ("on", "off"):
        return {
            "ok": False,
            "powered": False,
            "softBlocked": False,
            "hardBlocked": False,
            "error": "Usage: bluetooth.py power on|off",
        }
    if state == "on":
        run_cmd(["rfkill", "unblock", "bluetooth"], timeout=5)
    result, err = run_cmd(["bluetoothctl", "power", state], timeout=10)
    soft_blocked, hard_blocked = rfkill_state()
    adapter = query_adapter()
    powered = adapter["powered"]
    if result is None:
        error = "Hardware switch is off" if (state == "on" and hard_blocked) else err
        return {"ok": False, "powered": powered, "softBlocked": soft_blocked,
                "hardBlocked": hard_blocked, "error": error}
    if result.returncode != 0:
        fallback = (
            "Hardware switch is off"
            if (state == "on" and hard_blocked)
            else f"Failed to turn Bluetooth {state}"
        )
        return {"ok": False, "powered": powered, "softBlocked": soft_blocked,
                "hardBlocked": hard_blocked, "error": extract_error(result, fallback)}
    if state == "on" and hard_blocked and not powered:
        return {"ok": False, "powered": powered, "softBlocked": soft_blocked,
                "hardBlocked": hard_blocked, "error": "Hardware switch is off"}
    return {"ok": True, "powered": powered, "softBlocked": soft_blocked,
            "hardBlocked": hard_blocked, "error": ""}


def cmd_discoverable(state):
    if state not in ("on", "off"):
        return {"ok": False, "discoverable": False,
                "error": "Usage: bluetooth.py discoverable on|off"}
    if state == "on":
        run_cmd(["bluetoothctl", "pairable", "on"], timeout=10)
    result, err = run_cmd(["bluetoothctl", "discoverable", state], timeout=10)
    adapter = query_adapter()
    discoverable = adapter["discoverable"]
    if result is None:
        return {"ok": False, "discoverable": discoverable, "error": err}
    if result.returncode != 0:
        return {"ok": False, "discoverable": discoverable,
                "error": extract_error(result, f"Failed to set discoverable {state}")}
    return {"ok": True, "discoverable": discoverable, "error": ""}


def cmd_scan(seconds_arg=None):
    seconds = 8
    if seconds_arg is not None:
        try:
            seconds = int(seconds_arg)
        except ValueError:
            status = get_status()
            status["ok"] = False
            status["error"] = f"Invalid scan duration: {seconds_arg}"
            return status
    seconds = max(3, min(20, seconds))
    result, err = run_cmd(
        ["bluetoothctl", "--timeout", str(seconds), "scan", "on"],
        timeout=seconds + 10,
    )
    status = get_status()
    if result is None:
        status["ok"] = False
        status["error"] = err
    elif result.returncode != 0:
        status["ok"] = False
        status["error"] = extract_error(result, "Bluetooth scan failed")
    else:
        status["ok"] = True
    return status


def query_device_info(mac):
    """Query `bluetoothctl info <mac>` and return a device dict or None."""
    result, _ = run_cmd(["bluetoothctl", "info", mac], timeout=5)
    if result is None or result.returncode != 0:
        return None
    output = strip_ansi(result.stdout)
    if "not available" in output.lower():
        return None
    return parse_device_info(mac, output)


def clean_interactive_line(line):
    """Strip ANSI escapes and leading bluetoothctl prompt prefixes."""
    cleaned = ANSI_RE.sub("", line).strip()
    return PROMPT_RE.sub("", cleaned).strip()


def run_bluetoothctl_action(action, mac, timeout=20):
    """Run `pair` or `connect` in an agent-backed bluetoothctl session.

    Returns (ok, error, timed_out). Using interactive mode with
    `--agent NoInputNoOutput` ensures BlueZ has a registered Just-Works agent
    and enables pairable mode even when no desktop agent daemon is running.
    """
    if not shutil.which("bluetoothctl"):
        return False, "bluetoothctl is not available", False

    try:
        proc = subprocess.Popen(
            ["bluetoothctl", "--agent", "NoInputNoOutput"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
    except OSError as error:
        return False, str(error), False

    fd = proc.stdout.fileno()
    deadline = time.monotonic() + timeout
    agent_deadline = time.monotonic() + 1.5
    command_sent = False
    answered_tail = False
    pending = ""
    startup_lines = []
    action_lines = []
    unsupported_agent_flag = False
    ok = False
    error_msg = ""
    timed_out = False

    def send_command():
        nonlocal command_sent
        if command_sent or proc.stdin is None:
            return
        command_sent = True
        try:
            proc.stdin.write(f"default-agent\n{action} {mac}\n".encode())
            proc.stdin.flush()
        except OSError:
            pass

    def evaluate_line(line):
        nonlocal ok, error_msg
        lower = line.lower()
        if action == "pair":
            if (
                "pairing successful" in lower
                or "already paired" in lower
                or "alreadyexists" in lower
            ):
                ok = True
                return True
            if (
                "failed to pair" in lower
                or "not available" in lower
                or "no default controller" in lower
                or "invalid argument" in lower
            ):
                error_msg = line
                return True
        elif action == "connect":
            if "connection successful" in lower or "already connected" in lower:
                ok = True
                return True
            if (
                "failed to connect" in lower
                or "not available" in lower
                or "no default controller" in lower
                or "invalid argument" in lower
            ):
                error_msg = line
                return True
        return False

    try:
        done = False
        while not done:
            now = time.monotonic()
            remaining = deadline - now
            if remaining <= 0:
                timed_out = True
                error_msg = f"bluetoothctl {action} timed out"
                break

            wait = min(0.2, remaining)
            if not command_sent and now >= agent_deadline:
                send_command()

            ready, _, _ = select.select([fd], [], [], wait)
            if not ready:
                if not command_sent and time.monotonic() >= agent_deadline:
                    send_command()
                if proc.poll() is not None:
                    break
                continue

            try:
                chunk = os.read(fd, 4096)
            except OSError:
                break
            if not chunk:
                break

            text = chunk.decode("utf-8", errors="replace").replace("\r", "\n")
            pending += text
            lines = pending.split("\n")
            pending = lines.pop()

            for raw_line in lines:
                answered_tail = False
                line = clean_interactive_line(raw_line)
                if not line:
                    continue
                lower = line.lower()
                if "unrecognized option" in lower or "invalid option" in lower:
                    unsupported_agent_flag = True
                if not command_sent:
                    startup_lines.append(line)
                    if (
                        "agent registered" in lower
                        or "agent is already registered" in lower
                        or "failed to register agent" in lower
                    ):
                        send_command()
                    continue

                action_lines.append(line)
                if evaluate_line(line):
                    done = True
                    break

            if done:
                break

            tail = clean_interactive_line(pending)
            if command_sent and tail and not answered_tail:
                tail_lower = tail.lower()
                if "(yes/no)" in tail_lower or "[yes/no]" in tail_lower:
                    answered_tail = True
                    try:
                        proc.stdin.write(b"yes\n")
                        proc.stdin.flush()
                    except OSError:
                        pass
                elif evaluate_line(tail):
                    action_lines.append(tail)
                    break

        if not done and pending:
            tail = clean_interactive_line(pending)
            if tail:
                if "unrecognized option" in tail.lower() or "invalid option" in tail.lower():
                    unsupported_agent_flag = True
                if command_sent:
                    action_lines.append(tail)
                    evaluate_line(tail)
                else:
                    startup_lines.append(tail)
    finally:
        if proc.stdin is not None:
            try:
                if proc.poll() is None:
                    proc.stdin.write(b"quit\n")
                    proc.stdin.flush()
            except OSError:
                pass
            try:
                proc.stdin.close()
            except OSError:
                pass
        if proc.poll() is None:
            try:
                proc.wait(timeout=1.0)
            except subprocess.TimeoutExpired:
                proc.terminate()
                try:
                    proc.wait(timeout=1.0)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=1.0)
        if proc.stdout is not None:
            try:
                proc.stdout.close()
            except OSError:
                pass

    if unsupported_agent_flag:
        result, err = run_cmd(["bluetoothctl", action, mac], timeout=timeout)
        if result is None:
            return False, err, bool(err and "timed out" in err.lower())
        output = strip_ansi(f"{result.stdout}\n{result.stderr}").lower()
        if result.returncode == 0 or (
            action == "pair"
            and ("already paired" in output or "alreadyexists" in output)
        ):
            return True, "", False
        return (
            False,
            extract_error(result, f"Failed to {action} {mac}"),
            False,
        )

    if ok:
        return True, "", False
    if not error_msg:
        fallback_lines = action_lines or startup_lines
        error_msg = (
            fallback_lines[-1] if fallback_lines else f"Failed to {action} {mac}"
        )
    return False, error_msg, timed_out


def cmd_connect(mac):
    if not valid_mac(mac):
        return {
            "ok": False,
            "connected": False,
            "error": f"Invalid Bluetooth address: {mac}",
        }
    mac = mac.upper()
    info = query_device_info(mac)
    if info and info["connected"]:
        return {"ok": True, "connected": True, "error": ""}

    ok, err, _ = run_bluetoothctl_action("connect", mac, timeout=20)
    info = query_device_info(mac)
    if ok or (info and info["connected"]):
        return {"ok": True, "connected": True, "error": ""}
    return {
        "ok": False,
        "connected": False,
        "error": err or f"Failed to connect to {mac}",
    }


def cmd_disconnect(mac):
    if not valid_mac(mac):
        return {
            "ok": False,
            "connected": False,
            "error": f"Invalid Bluetooth address: {mac}",
        }
    mac = mac.upper()
    result, err = run_cmd(["bluetoothctl", "disconnect", mac], timeout=15)
    if result is None:
        return {"ok": False, "connected": False, "error": err}
    if result.returncode != 0:
        return {"ok": False, "connected": False,
                "error": extract_error(result, f"Failed to disconnect {mac}")}
    return {"ok": True, "connected": False, "error": ""}


def cmd_pair(mac):
    if not valid_mac(mac):
        return {"ok": False, "paired": False, "connected": False,
                "error": f"Invalid Bluetooth address: {mac}"}
    mac = mac.upper()
    info = query_device_info(mac)
    if info and info["connected"]:
        return {"ok": True, "paired": info["paired"], "connected": True, "error": ""}

    run_cmd(["bluetoothctl", "trust", mac], timeout=10)

    if info and info["paired"]:
        conn_ok, conn_err, _ = run_bluetoothctl_action("connect", mac, timeout=20)
        info = query_device_info(mac)
        if conn_ok or (info and info["connected"]):
            return {"ok": True, "paired": True, "connected": True, "error": ""}
        return {
            "ok": False,
            "paired": True,
            "connected": False,
            "error": conn_err or f"Failed to connect to {mac}",
        }

    pair_ok, pair_err, pair_timed_out = run_bluetoothctl_action(
        "pair", mac, timeout=18
    )
    pair_err_lower = (pair_err or "").lower()
    if pair_timed_out or "inprogress" in pair_err_lower:
        run_cmd(["bluetoothctl", "cancel-pairing", mac], timeout=5)

    info = query_device_info(mac)
    paired = pair_ok or bool(info and info["paired"])
    if info and info["connected"]:
        return {"ok": True, "paired": paired, "connected": True, "error": ""}

    if paired:
        conn_ok, conn_err, _ = run_bluetoothctl_action("connect", mac, timeout=20)
        info = query_device_info(mac)
        if conn_ok or (info and info["connected"]):
            return {"ok": True, "paired": True, "connected": True, "error": ""}
        return {
            "ok": False,
            "paired": True,
            "connected": False,
            "error": conn_err or f"Paired, but failed to connect to {mac}",
        }

    unrecoverable = (
        "is not available" in pair_err_lower
        or "not available" in pair_err_lower
        or "no default controller" in pair_err_lower
    )
    if unrecoverable:
        return {
            "ok": False,
            "paired": False,
            "connected": False,
            "error": pair_err or f"Failed to pair with {mac}",
        }

    # Some devices (e.g. headsets or non-bonded peripherals) accept a direct
    # `bluetoothctl connect` even when explicit `pair` fails or times out.
    conn_ok, conn_err, _ = run_bluetoothctl_action("connect", mac, timeout=20)
    info = query_device_info(mac)
    if conn_ok or (info and info["connected"]):
        return {
            "ok": True,
            "paired": bool(info and info["paired"]),
            "connected": True,
            "error": "",
        }

    error_msg = conn_err if pair_timed_out and conn_err else (
        pair_err or conn_err or f"Failed to pair with {mac}"
    )
    return {
        "ok": False,
        "paired": bool(info and info["paired"]),
        "connected": False,
        "error": error_msg,
    }


def cmd_trust(mac, state="on"):
    if not valid_mac(mac):
        return {
            "ok": False,
            "trusted": False,
            "error": f"Invalid Bluetooth address: {mac}",
        }
    if state not in ("on", "off"):
        return {"ok": False, "trusted": False,
                "error": "Usage: bluetooth.py trust <mac> [on|off]"}
    mac = mac.upper()
    verb = "trust" if state == "on" else "untrust"
    result, err = run_cmd(["bluetoothctl", verb, mac], timeout=10)
    if result is None:
        return {"ok": False, "trusted": False, "error": err}
    if result.returncode != 0:
        return {"ok": False, "trusted": False,
                "error": extract_error(result, f"Failed to {verb} {mac}")}
    return {"ok": True, "trusted": state == "on", "error": ""}


def cmd_forget(mac):
    if not valid_mac(mac):
        return {"ok": False, "error": f"Invalid Bluetooth address: {mac}"}
    mac = mac.upper()
    run_cmd(["bluetoothctl", "disconnect", mac], timeout=10)
    result, err = run_cmd(["bluetoothctl", "remove", mac], timeout=10)
    if result is None:
        return {"ok": False, "error": err}
    if result.returncode != 0:
        return {"ok": False, "error": extract_error(result, f"Failed to remove {mac}")}
    return {"ok": True, "error": ""}


def main(argv=None):
    args = sys.argv[1:] if argv is None else argv
    if not args:
        print(json.dumps({
            "ok": False,
            "error": (
                "Usage: bluetooth.py status | power on|off | discoverable on|off"
                " | scan [seconds] | connect <mac> | disconnect <mac>"
                " | pair <mac> | trust <mac> [on|off] | forget <mac>"
            ),
        }))
        return 0

    action = args[0]
    try:
        if action == "status":
            payload = get_status()
        elif action == "power":
            payload = cmd_power(args[1] if len(args) >= 2 else "")
        elif action == "discoverable":
            payload = cmd_discoverable(args[1] if len(args) >= 2 else "")
        elif action == "scan":
            payload = cmd_scan(args[1] if len(args) >= 2 else None)
        elif action == "connect":
            payload = cmd_connect(args[1] if len(args) >= 2 else "")
        elif action == "disconnect":
            payload = cmd_disconnect(args[1] if len(args) >= 2 else "")
        elif action == "pair":
            payload = cmd_pair(args[1] if len(args) >= 2 else "")
        elif action == "trust":
            payload = cmd_trust(
                args[1] if len(args) >= 2 else "",
                args[2] if len(args) >= 3 else "on",
            )
        elif action == "forget":
            payload = cmd_forget(args[1] if len(args) >= 2 else "")
        else:
            payload = {"ok": False, "error": f"Unknown action: {action}"}
    except Exception as error:  # pragma: no cover - last-resort guard
        payload = {"ok": False, "error": str(error)}

    print(json.dumps(payload))
    return 0


if __name__ == "__main__":
    sys.exit(main())
