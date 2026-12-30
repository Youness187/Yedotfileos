// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   I D L E   S E R V I C E                                                │
// │   idle actions · lock, screen off and suspend timeouts                   │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

import "../theme"

// Idle lock, screen off and suspend, in place of hypridle.
//
// Quickshell's `IdleMonitor` speaks `ext-idle-notify` directly, so timeouts
// follow the settings live with no daemon to restart. A timeout of zero means
// never. `respectInhibitors` lets video players hold all three off.
Singleton {
    id: root

    // Minutes; `IdleMonitor` takes seconds.
    readonly property int lockAfter: SettingsService.idleLock
    readonly property int screenAfter: SettingsService.idleScreen
    readonly property int suspendAfter: SettingsService.idleSuspend

    // Keeps the screen on: while set, none of the three acts. Not stored, so
    // a new session starts as the settings say.
    property bool keepAwake: false

    // External blocking inhibitors read on demand via `systemd-inhibit`.
    property var externalInhibitors: []

    readonly property var activeReasons: {
        const reasons = []
        if (root.keepAwake)
            reasons.push(Tr.t("Keep awake toggle"))
        if (RecorderService.recording)
            reasons.push(Tr.t("Screen recording"))
        for (const entry of root.externalInhibitors)
            reasons.push(entry)
        return reasons
    }

    readonly property bool inhibited: root.activeReasons.length > 0

    readonly property Process inhibitorProbe: Process {
        command: ["systemd-inhibit", "--list", "--mode=block", "--no-legend"]
        stdout: StdioCollector {
            onStreamFinished: root.ingestInhibitors(text)
        }
        onExited: exitCode => {
            if (exitCode !== 0)
                root.externalInhibitors = []
        }
    }

    function refreshInhibitors(): void {
        if (!root.inhibitorProbe.running)
            root.inhibitorProbe.running = true
    }

    function ingestInhibitors(raw: string): void {
        const found = []
        const pattern = /^(.+?)\s+(\d+)\s+(\S+)\s+(\d+)\s+(\S+)\s+((?:shutdown|sleep|idle|handle-[a-z-]+)(?::(?:shutdown|sleep|idle|handle-[a-z-]+))*)\s+(.+?)\s+(block(?:-weak)?|delay)$/
        for (const line of String(raw ?? "").split("\n")) {
            const trimmed = line.trim()
            if (trimmed === "")
                continue
            const match = trimmed.match(pattern)
            if (!match)
                continue
            const who = match[1].trim()
            const what = match[6].trim()
            const why = match[7].trim()
            const scopes = what.split(":")
            if (scopes.indexOf("idle") < 0 && scopes.indexOf("sleep") < 0)
                continue
            const label = (why !== "" && why !== "-") ? `${who} — ${why}` : `${who} (${what})`
            if (found.indexOf(label) < 0)
                found.push(label)
        }
        root.externalInhibitors = found
    }

    // A screen already turned off by idle comes back on when keeping awake
    // starts: nothing but this and SUPER + SHIFT + D wakes it.
    onKeepAwakeChanged: {
        if (root.keepAwake)
            root.screen(true)
    }

    readonly property IdleMonitor lockWatch: IdleMonitor {
        enabled: root.lockAfter > 0 && !root.keepAwake && !RecorderService.recording
        timeout: root.lockAfter * 60
        respectInhibitors: true

        // `lock()` is a no-op when already locked.
        onIsIdleChanged: {
            if (lockWatch.isIdle)
                LockService.lock()
        }
    }

    readonly property IdleMonitor screenWatch: IdleMonitor {
        enabled: root.screenAfter > 0 && !root.keepAwake && !RecorderService.recording
        timeout: root.screenAfter * 60
        respectInhibitors: true
        onIsIdleChanged: root.screen(!screenWatch.isIdle)
    }

    readonly property IdleMonitor sleepWatch: IdleMonitor {
        enabled: root.suspendAfter > 0 && !root.keepAwake && !RecorderService.recording
        timeout: root.suspendAfter * 60
        respectInhibitors: true

        // The session action locks and waits for the compositor to confirm
        // before suspending.
        onIsIdleChanged: {
            if (sleepWatch.isIdle)
                SessionService.run("suspend")
        }
    }

    // The dpms dispatcher toggles and ignores the state it is given, so this
    // sends a Lua chunk that reads the monitor and toggles only on mismatch,
    // making both directions idempotent.
    //
    // Waking matters: `key_press_enables_dpms` and `mouse_move_enables_dpms`
    // are off, so only this and `SUPER + SHIFT + D` turn the panel back on.
    // Only the first monitor is handled.
    function screen(on: bool): void {
        const disagrees = on ? "not m.dpms_status" : "m.dpms_status"
        Hyprland.dispatch(`function() local m = hl.get_monitors()[1]`
            + ` if m and ${disagrees} then hl.dispatch(hl.dsp.dpms()) end end`)
    }
}
