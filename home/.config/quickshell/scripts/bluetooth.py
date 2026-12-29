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
import re
import shutil
import subprocess
import sys

ANSI_RE = re.compile(r"\x1b\[[0-9;]*[a-zA-Z]")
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


def cmd_connect(mac):
    if not valid_mac(mac):
        return {
            "ok": False,
            "connected": False,
            "error": f"Invalid Bluetooth address: {mac}",
        }
    mac = mac.upper()
    result, err = run_cmd(["bluetoothctl", "connect", mac], timeout=20)
    if result is None:
        return {"ok": False, "connected": False, "error": err}
    if result.returncode != 0:
        return {"ok": False, "connected": False,
                "error": extract_error(result, f"Failed to connect to {mac}")}
    return {"ok": True, "connected": True, "error": ""}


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
    run_cmd(["bluetoothctl", "trust", mac], timeout=10)
    pair_res, err = run_cmd(["bluetoothctl", "pair", mac], timeout=25)
    if pair_res is None:
        return {"ok": False, "paired": False, "connected": False, "error": err}
    pair_output = strip_ansi(f"{pair_res.stdout}\n{pair_res.stderr}").lower()
    already_paired = "already paired" in pair_output or "alreadyexists" in pair_output
    if pair_res.returncode != 0 and not already_paired:
        return {"ok": False, "paired": False, "connected": False,
                "error": extract_error(pair_res, f"Failed to pair with {mac}")}

    conn_res, conn_err = run_cmd(["bluetoothctl", "connect", mac], timeout=20)
    if conn_res is None:
        return {"ok": False, "paired": True, "connected": False, "error": conn_err}
    if conn_res.returncode != 0:
        return {
            "ok": False,
            "paired": True,
            "connected": False,
            "error": extract_error(
                conn_res, f"Paired, but failed to connect to {mac}"
            ),
        }
    return {"ok": True, "paired": True, "connected": True, "error": ""}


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
