// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   N E T W O R K   S E R V I C E                                          │
// │   what we are connected to, and the wifi radio                           │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

import "../theme"

// Connection state read from NetworkManager through Quickshell's own module,
// so the tile can name the network instead of only saying "on".
//
// The radio switch still goes through nmcli: the module exposes the devices
// but not a writable toggle for the radio itself.
Singleton {
    id: root

    readonly property var devices: Networking.devices.values

    readonly property NetworkDevice wifiDevice:
        root.devices.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevices:
        root.devices.filter(device => device.type === DeviceType.Wired)
    readonly property NetworkDevice wiredDevice:
        root.wiredDevices.find(device => device.connected)
            ?? root.wiredDevices.find(device => device.hasLink)
            ?? root.wiredDevices[0]
            ?? null

    readonly property bool wifiEnabled: root.radioOn
    readonly property bool wifiConnected: root.wifiDevice !== null && root.wifiDevice.connected
    readonly property bool wiredConnected: root.wiredDevice !== null && root.wiredDevice.connected

    readonly property bool online: Networking.connectivity === NetworkConnectivity.Full

    // The name of whatever is actually carrying traffic. A cable outranks
    // wifi, which is the order NetworkManager routes them in anyway.
    readonly property string connectionName: {
        if (root.wiredConnected)
            return Tr.t("Wired")
        if (root.wifiConnected && root.wifiDevice.networks) {
            const active = root.wifiDevice.networks.values.find(network => network.connected)
            if (active)
                return active.name
        }
        if (!root.radioOn)
            return Tr.t("Off")
        return root.wifiDevice ? Tr.t("Not connected") : Tr.t("Unavailable")
    }

    // Signal of the connected Wi-Fi network, 0–1. Zero on a cable or offline.
    readonly property real strength: {
        if (!root.wifiConnected || !root.wifiDevice.networks)
            return 0
        const active = root.wifiDevice.networks.values.find(network => network.connected)
        if (!active)
            return 0
        const raw = active.signalStrength ?? 0
        return raw > 1 ? raw / 100 : raw
    }

    // Link type and state, shown under `connectionName`, so it never repeats
    // it. Shared by the bar detail and the desktop widget.
    readonly property string stateLine: {
        if (root.wiredConnected)
            return root.online ? Tr.t("Ethernet · online") : Tr.t("Ethernet · no internet")
        if (root.wifiConnected)
            return root.online ? Tr.t("Wi-Fi · online") : Tr.t("Wi-Fi · no internet")
        if (!root.wifiEnabled)
            return Tr.t("Wi-Fi radio off")
        return root.online ? Tr.t("Online") : Tr.t("Nothing reaches the internet")
    }

    readonly property string icon: {
        const slot = root.wiredConnected ? "mod.network.wired"
            : (!root.radioOn ? "mod.network.off"
                : (root.wifiConnected ? "mod.network.wifi" : "mod.network.searching"))
        const fallback = root.wiredConnected ? "󰌗"
            : (!root.radioOn ? "󰤮" : (root.wifiConnected ? "󰤨" : "󰤯"))
        // A generic Network override still applies to every link state; with
        // no override, the selected glyph pack supplies the state-specific icon.
        if (IconService.hasCustomGlyph("mod.network"))
            return IconService.glyph("mod.network", fallback)
        return IconService.glyph(slot, fallback)
    }

    property bool radioOn: false
    property string lastError: ""

    // `-t -f`: nmcli's table output is localised ("activado") and its column
    // order is unreliable.
    readonly property Process radioQuery: Process {
        command: ["nmcli", "-t", "-f", "WIFI", "radio", "all"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.radioOn = text.trim() === "enabled"
        }
    }

    readonly property Process radioToggle: Process {
        stderr: StdioCollector { id: radioToggleStderr }
        onExited: exitCode => {
            if (exitCode !== 0) {
                const detail = radioToggleStderr.text.trim()
                root.lastError = detail !== ""
                    ? detail
                    : Tr.t("Wi-Fi toggle failed — check NetworkManager")
                OsdService.requested("󰀦", Tr.t("Wi-Fi toggle failed — check NetworkManager"), -1)
            } else {
                root.lastError = ""
            }
            root.radioQuery.running = true
            // The card has nothing to report for a moment after power-up.
            root.settleTimer.restart()
        }
    }

    // Rescan whenever the radio comes up, whoever turned it on.
    onRadioOnChanged: {
        if (root.radioOn)
            root.settleTimer.restart()
        else
            root.networks = []
    }

    readonly property Timer settleTimer: Timer {
        interval: 1200
        onTriggered: root.scan(false)
    }

    function refresh(): void {
        root.radioQuery.running = true
    }

    function toggleWifi(): void {
        root.setWifi(!root.radioOn)
    }

    // ── SCANNING AND CONNECTING ─────────────────────────────────────────────

    property var networks: []
    property var vpns: []
    property bool scanning: false
    property string busySsid: ""
    property string busyWired: ""
    property string busyVpn: ""

    readonly property string script: Quickshell.shellPath("scripts/network.py")

    function formatSpeed(mbps: int): string {
        if (mbps <= 0)
            return ""
        if (mbps >= 1000) {
            const gbps = mbps / 1000
            return `${Number.isInteger(gbps) ? gbps : gbps.toFixed(1)} Gbps`
        }
        return `${mbps} Mbps`
    }

    function wiredBusy(device: var): bool {
        if (!device)
            return false
        return root.busyWired === device.name
            || device.state === ConnectionState.Connecting
            || device.state === ConnectionState.Disconnecting
    }

    function wiredSubtitle(device: var): string {
        if (!device)
            return ""
        if (root.busyWired === device.name)
            return Tr.t("Working…")
        if (device.state === ConnectionState.Connecting)
            return Tr.t("Connecting…")
        if (device.state === ConnectionState.Disconnecting)
            return Tr.t("Disconnecting…")
        if (device.connected) {
            const parts = [Tr.t("Connected"), device.name, root.formatSpeed(device.linkSpeed ?? 0)]
            return parts.filter(part => part !== "").join(" · ")
        }
        const state = device.hasLink ? Tr.t("Cable plugged in") : Tr.t("Unplugged")
        return [state, device.name].filter(part => part !== "").join(" · ")
    }

    function strengthIcon(signal: int): string {
        if (signal >= 75) return "󰤨"
        if (signal >= 50) return "󰤥"
        if (signal >= 25) return "󰤢"
        return "󰤟"
    }

    readonly property Process listProcess: Process {
        onExited: root.scanning = false
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return
                try {
                    root.networks = JSON.parse(text)
                } catch (error) {
                    console.warn("Cannot parse the network list:", error)
                }
            }
        }
    }

    readonly property Process connectProcess: Process {
        onExited: {
            root.busySsid = ""
            root.refresh()
            root.scan(false)
        }
    }

    readonly property Process wiredProcess: Process {
        onExited: {
            root.busyWired = ""
            root.refresh()
        }
    }

    function connectWired(iface: string): void {
        if (!iface)
            return
        root.busyWired = iface
        root.wiredProcess.command = ["nmcli", "device", "connect", iface]
        root.wiredProcess.running = true
    }

    function disconnectWired(iface: string): void {
        if (!iface)
            return
        root.busyWired = iface
        root.wiredProcess.command = ["nmcli", "device", "disconnect", iface]
        root.wiredProcess.running = true
    }

    // `rescan` makes the card sweep the band (seconds); `list` returns what it
    // already knows.
    function scan(rescan = false): void {
        // Not gated on radioOn, which may not have been read yet. With the
        // radio off nmcli just returns an empty list.
        root.scanning = true
        root.listProcess.command = [root.script, rescan ? "rescan" : "list"]
        root.listProcess.running = true
    }

    function connect(ssid: string, password = ""): void {
        root.busySsid = ssid
        root.connectProcess.command = password === ""
            ? [root.script, "connect", ssid]
            : [root.script, "connect", ssid, password]
        root.connectProcess.running = true
    }

    function disconnect(ssid: string): void {
        root.busySsid = ssid
        root.connectProcess.command = [root.script, "disconnect", ssid]
        root.connectProcess.running = true
    }

    function forget(ssid: string): void {
        root.busySsid = ssid
        root.connectProcess.command = [root.script, "forget", ssid]
        root.connectProcess.running = true
    }

    function setWifi(on: bool): void {
        root.lastError = ""
        root.radioToggle.command = [
            "sh", "-c",
            'command -v nmcli >/dev/null 2>&1 || { echo "nmcli not found" >&2; exit 127; }; '
            + 'exec nmcli radio wifi "$1"',
            "sh", on ? "on" : "off"
        ]
        root.radioToggle.running = true
    }

    // ── VPN AND IP ──────────────────────────────────────────────────────────

    readonly property Process vpnListProcess: Process {
        command: [root.script, "vpns"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return
                try {
                    const list = JSON.parse(text)
                    if (Array.isArray(list))
                        root.vpns = list
                } catch (error) {
                    console.warn("Cannot parse VPN list:", error)
                }
            }
        }
    }

    readonly property Process vpnActionProcess: Process {
        onExited: {
            root.busyVpn = ""
            root.refreshVpns()
            root.refresh()
        }
    }

    function refreshVpns(): void {
        if (!root.vpnListProcess.running)
            root.vpnListProcess.running = true
    }

    function toggleVpn(vpn: var): void {
        if (!vpn || !vpn.name || root.busyVpn !== "")
            return
        root.busyVpn = vpn.name
        root.vpnActionProcess.command = [root.script, vpn.active ? "vpn-down" : "vpn-up", vpn.name]
        root.vpnActionProcess.running = true
    }

    function copyIp(): void {
        const address = StatsService.networkAddress
        if (!address)
            return
        Quickshell.execDetached(["wl-copy", "--", address])
        OsdService.requested("󰆏", Tr.t("Copied %1").arg(address), -1)
    }
}
