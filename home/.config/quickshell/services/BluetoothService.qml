// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   B L U E T O O T H   S E R V I C E                                      │
// │   adapter state and what is connected to it                              │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

import "../theme"

// Hybrid Bluetooth adapter and device state: uses Quickshell.Bluetooth (BlueZ
// D-Bus) when an adapter object is present, and falls back to
// `scripts/bluetooth.py` (bluetoothctl + rfkill) for discovery, rfkill
// unblocking, power verification, and environments where the QML tree is empty.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/bluetooth.py")

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
        ?? (Bluetooth.adapters && Bluetooth.adapters.values && Bluetooth.adapters.values.length > 0
            ? Bluetooth.adapters.values[0] : null)
    readonly property bool nativeReady: root.adapter !== null

    // State probed from scripts/bluetooth.py status.
    property bool backendAvailable: false
    property bool hasHardware: false
    property bool backendSoftBlocked: false
    property bool backendHardBlocked: false
    property bool backendPowered: false
    property bool backendDiscovering: false
    property bool backendDiscoverable: false
    property string backendAdapterName: ""
    property var backendDevices: []
    property bool probed: false

    readonly property bool available: root.nativeReady || root.backendAvailable || root.hasHardware
    readonly property bool softBlocked: root.backendSoftBlocked
        || (root.nativeReady && !root.backendHardBlocked
            && root.adapter.state === BluetoothAdapterState.Blocked)
    readonly property bool hardBlocked: root.backendHardBlocked
    readonly property bool enabled: root.nativeReady ? root.adapter.enabled : root.backendPowered
    readonly property bool discoverable: root.nativeReady
        ? (root.adapter.discoverable === true) : root.backendDiscoverable
    readonly property bool discovering: (root.nativeReady && root.adapter.discovering)
        || root.scanProcess.running || root.backendDiscovering
    readonly property bool usingFallback: !root.nativeReady && (root.backendAvailable || root.hasHardware)
    readonly property string adapterName: root.nativeReady
        ? (root.adapter.name || root.backendAdapterName || "Bluetooth")
        : (root.backendAdapterName || "Bluetooth")

    // Transient UI and workflow state.
    property bool panelOpen: false
    property string busyAddress: ""
    property string busyAction: ""
    property string lastError: ""
    property bool powerPending: false
    property bool discoverAfterPower: false
    property string pendingConnectAddress: ""

    property bool targetPower: false
    property int pairWatchTicks: 0
    property int busyClearTicks: 0

    // Everything BlueZ currently knows about, preferring native objects when
    // present (or falling back to bluetoothctl output when native is empty).
    readonly property var allDevices: {
        if (root.nativeReady && root.adapter.devices
                && (root.adapter.devices.values.length > 0 || root.backendDevices.length === 0))
            return root.adapter.devices.values
        return root.backendDevices
    }

    readonly property var connectedDevices: root.allDevices.filter(device => device.connected)

    // A single device is named; several are counted.
    readonly property string summary: {
        if (!root.available)
            return Tr.t("Unavailable")
        if (root.hardBlocked)
            return Tr.t("Hardware switch off")
        if (root.softBlocked && !root.enabled)
            return Tr.t("Blocked")
        if (root.powerPending)
            return Tr.t("Turning on…")
        if (!root.enabled)
            return Tr.t("Off")
        const connected = root.connectedDevices
        if (connected.length === 0)
            return Tr.t("No devices")
        if (connected.length === 1)
            return connected[0].name
        return Tr.t("%1 devices").arg(connected.length)
    }

    readonly property string icon: {
        if (!root.available || root.hardBlocked || (root.softBlocked && !root.enabled) || !root.enabled)
            return "󰂲"
        return root.connectedDevices.length > 0 ? "󰂱" : "󰂯"
    }

    // `name` is BlueZ's Alias, which falls back to the MAC address when the
    // device never advertised a name; `deviceName` is empty in that case.
    function isNamed(device: var): bool {
        return device ? ((device.deviceName ?? "") + "").length > 0 : false
    }

    // Named, paired, connected or pairing devices. Paired devices stay listed
    // whatever BlueZ has cached for their name.
    readonly property var devices: {
        const listed = root.allDevices.filter(device => root.isNamed(device)
            || device.paired || device.connected || device.pairing)
        // Connected first, then paired, then whatever else is in range.
        return listed.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            return (a.name ?? "").localeCompare(b.name ?? "")
        })
    }

    // Everything else, shown in a collapsed second list.
    readonly property var unnamedDevices: {
        const rest = root.allDevices.filter(device => !(root.isNamed(device)
            || device.paired || device.connected || device.pairing))
        return rest.sort((a, b) => (a.address ?? "").localeCompare(b.address ?? ""))
    }

    readonly property int unnamedCount: root.unnamedDevices.length

    function deviceIcon(device: var): string {
        if (!device)
            return "󰂯"
        switch (device.icon ?? "") {
        case "audio-headset":
        case "audio-headphones": return "󰋋"
        case "audio-card":
        case "audio-speakers": return "󰓃"
        case "input-mouse": return "󰍽"
        case "input-keyboard": return "󰌌"
        case "input-gaming": return "󰊴"
        case "input-tablet": return "󰏪"
        case "phone": return "󰄜"
        case "computer": return "󰟀"
        case "camera-photo": return "󰄀"
        case "watch": return "󰔛"
        }
        const label = ((device.name ?? "") + " " + (device.deviceName ?? "")).trim()
        if (/head|bud|pod|ear|audio/i.test(label)) return "󰋋"
        if (/speaker|soundbar/i.test(label)) return "󰓃"
        if (/mouse/i.test(label)) return "󰍽"
        if (/keyboard|keychron/i.test(label)) return "󰌌"
        if (/gamepad|controller|xbox|dualsense|joy-con/i.test(label)) return "󰊴"
        if (/phone|iphone|pixel|galaxy/i.test(label)) return "󰄜"
        return "󰂯"
    }

    function reportError(message: string): void {
        const text = (message ?? "").trim()
        if (text === "")
            return
        root.lastError = text
        OsdService.requested("󰀦", text, -1)
    }

    function clearError(): void {
        root.lastError = ""
    }

    function parseJson(text: string): var {
        if (!text || text.trim() === "")
            return null
        try {
            return JSON.parse(text)
        } catch (error) {
            console.warn("Cannot parse bluetooth.py output:", error)
            return null
        }
    }

    function applyStatus(data: var): void {
        if (!data || typeof data !== "object")
            return
        if (data.available !== undefined)
            root.backendAvailable = data.available === true
        if (data.hasHardware !== undefined)
            root.hasHardware = data.hasHardware === true
        if (data.softBlocked !== undefined)
            root.backendSoftBlocked = data.softBlocked === true
        if (data.hardBlocked !== undefined)
            root.backendHardBlocked = data.hardBlocked === true
        if (data.powered !== undefined)
            root.backendPowered = data.powered === true
        if (data.discovering !== undefined)
            root.backendDiscovering = data.discovering === true
        if (data.discoverable !== undefined)
            root.backendDiscoverable = data.discoverable === true
        if (data.adapterName !== undefined)
            root.backendAdapterName = (data.adapterName ?? "") + ""
        if (Array.isArray(data.devices))
            root.backendDevices = data.devices
        root.probed = true
    }

    function findDevice(address: string): var {
        if (!address)
            return null
        const target = address.toUpperCase()
        return root.allDevices.find(device => ((device.address ?? "") + "").toUpperCase() === target) ?? null
    }

    function runPowerCommand(on: bool): void {
        if (root.powerProcess.running)
            return
        root.powerProcess.command = [root.script, "power", on ? "on" : "off"]
        root.powerProcess.running = true
    }

    function runDeviceAction(action: string, address: string, extra = []): void {
        if (!address || root.actionProcess.running)
            return
        root.busyAddress = address
        root.busyAction = action
        root.actionProcess.command = [root.script, action, address].concat(extra)
        root.actionProcess.running = true
    }

    onEnabledChanged: {
        if (root.enabled) {
            if (root.powerPending)
                root.powerPending = false
            root.powerVerifyTimer.stop()
            if (root.discoverAfterPower) {
                root.discoverAfterPower = false
                root.powerSettleTimer.restart()
            }
        } else if (!root.targetPower) {
            root.powerVerifyTimer.stop()
        }
    }

    Component.onCompleted: root.refresh()

    readonly property Timer pollTimer: Timer {
        interval: (root.panelOpen || root.busyAddress !== "") ? 3500 : 12000
        repeat: true
        running: root.panelOpen || root.busyAddress !== "" || root.usingFallback
        onTriggered: root.refresh()
    }

    readonly property Timer powerVerifyTimer: Timer {
        interval: 1200
        repeat: false
        onTriggered: {
            if (root.enabled !== root.targetPower) {
                root.runPowerCommand(root.targetPower)
            } else {
                root.powerPending = false
                if (root.targetPower && root.discoverAfterPower) {
                    root.discoverAfterPower = false
                    root.powerSettleTimer.restart()
                }
            }
        }
    }

    readonly property Timer powerSettleTimer: Timer {
        interval: 700
        repeat: false
        onTriggered: {
            if (root.enabled && root.panelOpen)
                root.setDiscovering(true)
        }
    }

    readonly property Timer pairWatchTimer: Timer {
        interval: 600
        repeat: true
        onTriggered: {
            const addr = root.pendingConnectAddress
            if (addr === "") {
                stop()
                return
            }
            root.pairWatchTicks += 1
            const device = root.findDevice(addr)
            if (device && device.paired) {
                stop()
                root.pendingConnectAddress = ""
                root.pairWatchTicks = 0
                if (typeof device.pair === "function" && !device.connected) {
                    root.busyAction = "connect"
                    device.connected = true
                    root.busyClearTicks = 0
                    root.busyClearTimer.restart()
                } else {
                    root.busyAddress = ""
                    root.busyAction = ""
                }
                return
            }
            if (!device || root.pairWatchTicks >= 25) {
                stop()
                root.pendingConnectAddress = ""
                root.pairWatchTicks = 0
                if (root.busyAddress === addr) {
                    root.busyAddress = ""
                    root.busyAction = ""
                }
                root.reportError(Tr.t("Pairing timed out"))
            }
        }
    }

    readonly property Timer busyClearTimer: Timer {
        interval: 800
        repeat: true
        onTriggered: {
            root.busyClearTicks += 1
            const device = root.findDevice(root.busyAddress)
            const stillTransitioning = device
                && typeof device.pair === "function"
                && (device.state === BluetoothDeviceState.Connecting
                    || device.state === BluetoothDeviceState.Disconnecting)
            if (!stillTransitioning || root.busyClearTicks >= 15) {
                stop()
                root.busyClearTicks = 0
                if (root.pendingConnectAddress === "") {
                    root.busyAddress = ""
                    root.busyAction = ""
                }
            }
        }
    }

    readonly property Process statusProcess: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.parseJson(text)
                if (data)
                    root.applyStatus(data)
                else
                    root.probed = true
            }
        }
    }

    readonly property Process powerProcess: Process {
        onExited: root.refresh()
        stdout: StdioCollector {
            onStreamFinished: {
                root.powerPending = false
                const data = root.parseJson(text)
                if (!data) {
                    root.reportError(Tr.t("Failed to change Bluetooth power"))
                    return
                }
                if (data.softBlocked !== undefined)
                    root.backendSoftBlocked = data.softBlocked === true
                if (data.hardBlocked !== undefined)
                    root.backendHardBlocked = data.hardBlocked === true
                if (data.powered !== undefined)
                    root.backendPowered = data.powered === true
                if (data.ok === false) {
                    root.discoverAfterPower = false
                    root.reportError(data.error || Tr.t("Failed to change Bluetooth power"))
                } else if (root.targetPower && root.discoverAfterPower) {
                    root.discoverAfterPower = false
                    root.powerSettleTimer.restart()
                }
            }
        }
    }

    readonly property Process discoverableProcess: Process {
        onExited: root.refresh()
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.parseJson(text)
                if (!data) {
                    root.reportError(Tr.t("Failed to update discoverable mode"))
                    return
                }
                if (data.discoverable !== undefined)
                    root.backendDiscoverable = data.discoverable === true
                if (data.ok === false)
                    root.reportError(data.error || Tr.t("Failed to update discoverable mode"))
            }
        }
    }

    readonly property Process scanProcess: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.parseJson(text)
                if (!data)
                    return
                root.applyStatus(data)
                if (data.ok === false && data.error)
                    root.reportError(data.error)
            }
        }
    }

    readonly property Process actionProcess: Process {
        onExited: {
            root.busyAddress = ""
            root.busyAction = ""
            root.refresh()
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.parseJson(text)
                if (!data) {
                    root.reportError(Tr.t("Bluetooth action failed"))
                    return
                }
                if (data.ok === false)
                    root.reportError(data.error || Tr.t("Bluetooth action failed"))
            }
        }
    }

    function refresh(): void {
        if (root.statusProcess.running)
            return
        root.statusProcess.command = [root.script, "status"]
        root.statusProcess.running = true
    }

    function setPower(on: bool): void {
        root.clearError()
        root.targetPower = on
        root.powerPending = on
        root.discoverAfterPower = on && root.panelOpen
        if (on && root.enabled) {
            root.powerPending = false
            if (root.discoverAfterPower) {
                root.discoverAfterPower = false
                root.powerSettleTimer.restart()
            }
            return
        }
        if ((on && root.softBlocked) || !root.nativeReady) {
            root.runPowerCommand(on)
            return
        }
        root.adapter.enabled = on
        root.powerVerifyTimer.restart()
    }

    function unblockAndEnable(): void {
        root.clearError()
        root.targetPower = true
        root.powerPending = true
        root.discoverAfterPower = root.panelOpen
        root.runPowerCommand(true)
    }

    function toggle(): void {
        root.setPower(!root.enabled)
    }

    function setDiscoverable(on: bool): void {
        if (!root.available || !root.enabled)
            return
        root.clearError()
        if (root.nativeReady) {
            if (on)
                root.adapter.pairable = true
            root.adapter.discoverable = on
            return
        }
        if (root.discoverableProcess.running)
            return
        root.discoverableProcess.command = [root.script, "discoverable", on ? "on" : "off"]
        root.discoverableProcess.running = true
    }

    function setDiscovering(on: bool): void {
        if (!root.available || (on && !root.enabled))
            return
        if (root.nativeReady) {
            root.adapter.discovering = on
            return
        }
        if (on)
            root.scan()
    }

    function scan(): void {
        if (!root.available || !root.enabled)
            return
        root.clearError()
        if (root.nativeReady)
            root.adapter.discovering = true
        if (!root.scanProcess.running) {
            root.scanProcess.command = [root.script, "scan", "8"]
            root.scanProcess.running = true
        }
    }

    // A device not paired yet is paired, and trusted so it reconnects by
    // itself; a paired one is connected, a connected one disconnected.
    function connectDevice(device: var): void {
        if (!device)
            return
        root.clearError()
        const addr = (device.address ?? "") + ""
        if (addr === "")
            return
        if (typeof device.pair === "function") {
            if (!device.paired) {
                root.busyAddress = addr
                root.busyAction = "pair"
                root.pendingConnectAddress = addr
                root.pairWatchTicks = 0
                device.trusted = true
                device.pair()
                root.pairWatchTimer.restart()
            } else if (device.connected) {
                root.disconnectDevice(device)
            } else {
                root.busyAddress = addr
                root.busyAction = "connect"
                device.connected = true
                root.busyClearTicks = 0
                root.busyClearTimer.restart()
            }
            return
        }
        if (!device.paired)
            root.runDeviceAction("pair", addr)
        else if (device.connected)
            root.runDeviceAction("disconnect", addr)
        else
            root.runDeviceAction("connect", addr)
    }

    function disconnectDevice(device: var): void {
        if (!device)
            return
        root.clearError()
        const addr = (device.address ?? "") + ""
        if (typeof device.disconnect === "function") {
            root.busyAddress = addr
            root.busyAction = "disconnect"
            device.connected = false
            root.busyClearTicks = 0
            root.busyClearTimer.restart()
            return
        }
        root.runDeviceAction("disconnect", addr)
    }

    function trustDevice(device: var): void {
        if (!device)
            return
        root.clearError()
        const nextTrust = !device.trusted
        if (typeof device.pair === "function") {
            device.trusted = nextTrust
            return
        }
        root.runDeviceAction("trust", (device.address ?? "") + "", [nextTrust ? "on" : "off"])
    }

    // Unpairs the device: it is forgotten until paired again.
    function forgetDevice(device: var): void {
        if (!device)
            return
        root.clearError()
        if (typeof device.forget === "function") {
            device.forget()
            return
        }
        root.runDeviceAction("forget", (device.address ?? "") + "")
    }
}
