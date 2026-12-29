// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   L O C K   S E R V I C E                                                │
// │   native ext-session-lock state and PAM authentication                   │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

import "../theme"

// Owns the session lock state and PAM conversation for LockScreen.
Singleton {
    id: root

    property bool locked: false
    property bool secure: false
    property bool authenticating: false
    property bool failed: false
    property string message: ""
    property string typed: ""
    property bool capsLock: false
    property bool shellQuiet: true

    signal unlocked()

    function lock(): void {
        if (root.locked)
            return
        root.message = ""
        root.failed = false
        root.typed = ""
        root.authenticating = false
        root.begin()
        root.refreshCaps()
        root.locked = true
    }

    function begin(): void {
        if (pam.active)
            pam.abort()
        root.authenticating = false
        pam.start()
    }

    function submit(password: string): void {
        if (password === "" || root.authenticating)
            return
        root.failed = false
        root.message = ""
        if (!pam.responseRequired) {
            root.begin()
            root.message = Tr.t("Not ready — press Enter again")
            return
        }
        root.authenticating = true
        root.typed = ""
        pam.respond(password)
    }

    function rouse(): void {
        root.refreshCaps()
    }

    function refreshCaps(): void {
        capsDelay.restart()
    }

    readonly property Timer capsDelay: Timer {
        interval: 40
        onTriggered: {
            if (!capsReader.running)
                capsReader.running = true
        }
    }

    readonly property Process capsReader: Process {
        id: capsReader
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const keyboards = JSON.parse(text).keyboards ?? []
                    const main = keyboards.find(keyboard => keyboard.main) ?? keyboards[0]
                    root.capsLock = main?.capsLock === true
                } catch (error) {
                    console.warn("Lock: cannot read keyboards:", error)
                }
            }
        }
    }

    readonly property PamContext pam: PamContext {
        id: pam
        config: "login"

        onCompleted: result => {
            root.authenticating = false
            if (result === PamResult.Success) {
                root.failed = false
                root.message = ""
                root.typed = ""
                root.locked = false
                root.unlocked()
                return
            }
            root.failed = true
            root.message = result === PamResult.MaxTries
                ? Tr.t("Too many attempts")
                : Tr.t("Wrong password")
            root.begin()
        }

        onError: error => {
            root.authenticating = false
            root.failed = true
            root.message = Tr.t("Authentication is unavailable")
            console.warn("PAM error while unlocking:", error)
        }
    }
}
