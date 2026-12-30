// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S U N S E T   S E R V I C E                                            │
// │   night light · runs hyprsunset while enabled                            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../theme"

// Night light through hyprsunset, which sets the gamma ramp. Unlike a screen
// shader, that stays out of screenshots and survives `hyprctl reload`.
//
// The same process darkens the picture past the backlight's floor
// (`BrightnessService.dim`), as a gamma below 100 %, so it runs while either
// is wanted, at the identity when only the dim is. The compositor restores
// the ramp when the client disconnects. Changes go through `hyprctl
// hyprsunset` rather than a restart, which would flash daylight, coalesced
// to 120 ms while a slider is dragged.
Singleton {
    id: root

    // 6500 K is a no-op in hyprsunset, so the cool end stops short of it.
    readonly property int warmest: 2500
    readonly property int coolest: 6000

    readonly property string icon: root.on ? "󰃜" : "󰃝"

    readonly property int temperature: SettingsService.nightTemperature

    // hyprsunset is optional; checked once so the tile can say it is missing.
    property bool available: false

    readonly property bool on: SettingsService.nightLight && root.filter.running

    readonly property int gamma: Math.round(100 * (1 - BrightnessService.dim))

    readonly property string detail: {
        if (!root.available)
            return Tr.t("Needs hyprsunset")
        return root.on ? `${root.temperature} K` : Tr.t("Daylight")
    }

    // Warmths to pick with one press, on the night light's page.
    readonly property var presets: [
        { label: "Candle",  kelvin: 2500 },
        { label: "Warm",    kelvin: 3500 },
        { label: "Soft",    kelvin: 4500 },
        { label: "Neutral", kelvin: 5500 }
    ]

    // Evening schedule presets.
    readonly property var schedulePresets: [
        { id: "19:00-07:00", label: "19:00–07:00", start: "19:00", end: "07:00" },
        { id: "20:00-07:00", label: "20:00–07:00", start: "20:00", end: "07:00" },
        { id: "21:00-06:00", label: "21:00–06:00", start: "21:00", end: "06:00" },
        { id: "22:00-07:00", label: "22:00–07:00", start: "22:00", end: "07:00" }
    ]

    function parseMinutes(hhmm: string): int {
        const match = /^(\d{1,2}):(\d{2})$/.exec((hhmm ?? "").trim())
        if (!match)
            return -1
        const hours = Number(match[1])
        const minutes = Number(match[2])
        if (hours < 0 || hours > 23 || minutes < 0 || minutes > 59)
            return -1
        return hours * 60 + minutes
    }

    function inScheduleWindow(nowDate: var): bool {
        const start = root.parseMinutes(SettingsService.nightLightStart)
        const end = root.parseMinutes(SettingsService.nightLightEnd)
        if (start < 0 || end < 0 || start === end)
            return false
        const current = nowDate.getHours() * 60 + nowDate.getMinutes()
        if (start < end)
            return current >= start && current < end
        return current >= start || current < end
    }

    property bool schedulePrimed: false
    property bool lastInWindow: false

    function checkSchedule(force = false): void {
        if (!SettingsService.nightLightSchedule || !root.available)
            return
        const inside = root.inScheduleWindow(new Date())
        if (force || !root.schedulePrimed || inside !== root.lastInWindow) {
            root.schedulePrimed = true
            root.lastInWindow = inside
            if (SettingsService.nightLight !== inside)
                SettingsService.set("nightLight", inside)
        }
    }

    function setScheduleEnabled(enabled: bool): void {
        SettingsService.set("nightLightSchedule", enabled)
        if (enabled) {
            root.schedulePrimed = false
            root.checkSchedule(true)
        } else {
            root.schedulePrimed = false
        }
    }

    function setScheduleWindow(start: string, end: string): void {
        SettingsService.set("nightLightStart", start)
        SettingsService.set("nightLightEnd", end)
        if (SettingsService.nightLightSchedule)
            root.checkSchedule(true)
    }

    readonly property Timer scheduleTimer: Timer {
        interval: 60000
        repeat: true
        running: SettingsService.nightLightSchedule && root.available
        onTriggered: root.checkSchedule(false)
    }

    onAvailableChanged: {
        if (root.available && SettingsService.nightLightSchedule)
            root.checkSchedule(false)
    }

    function setTemperature(kelvin: int): void {
        SettingsService.set("nightTemperature", Math.round(kelvin / 100) * 100)
    }

    // The night light's page, declared since the island takes its size
    // before the panel exists: heading, warmth, presets, and schedule.
    readonly property int panelWidth: 440
    readonly property int panelHeight: 2 * Theme.panelPadding + Theme.detailHeader
        + Theme.detailSection(1) + Theme.detailSection(root.presets.length)
        + Theme.detailSection(1 + root.schedulePresets.length)

    readonly property Process probe: Process {
        command: ["sh", "-c", "command -v hyprsunset"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.available = text.trim() !== ""
        }
    }

    // Bound to the setting, which also restores it at login. `shell.qml`
    // touches this singleton at startup so that happens before anything
    // opens the control centre.
    readonly property Process filter: Process {
        command: ["hyprsunset",
            ...(SettingsService.nightLight ? ["--temperature", String(root.temperature)] : ["--identity"]),
            "--gamma", String(root.gamma)]
        running: root.available && (SettingsService.nightLight || root.gamma < 100)

        // Exited on its own, usually because another client already holds
        // the gamma ramp. Turn the setting off to match, and say so.
        onExited: {
            if (!SettingsService.nightLight)
                return
            SettingsService.set("nightLight", false)
            OsdService.requested(root.icon, Tr.t("Night light stopped"), -1)
        }
    }

    // Started with whatever is wanted then; later changes are pushed.
    readonly property var wanted: [SettingsService.nightLight, root.temperature, root.gamma]
    onWantedChanged: {
        if (root.filter.running)
            root.retune.restart()
    }

    readonly property Timer retune: Timer {
        interval: 120
        onTriggered: {
            Quickshell.execDetached(SettingsService.nightLight
                ? ["hyprctl", "hyprsunset", "temperature", String(root.temperature)]
                : ["hyprctl", "hyprsunset", "identity"])
            Quickshell.execDetached(["hyprctl", "hyprsunset", "gamma", String(root.gamma)])
        }
    }

    function toggle(): void {
        if (!root.available) {
            OsdService.requested("󰀦", Tr.t("Night light needs hyprsunset"), -1)
            return
        }
        SettingsService.set("nightLight", !SettingsService.nightLight)
    }
}
