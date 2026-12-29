// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   P A S S   S E R V I C E                                                │
// │   pass password manager · list, search, copy, otp, create, remove        │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../theme"

// Wrapper around `scripts/pass_store.py` for managing `pass` entries without
// ever placing plaintext passwords in process argv or clipboard history.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/pass_store.py")

    property bool available: false
    property bool initialized: false
    property bool hasOtp: false
    property bool hasAutotype: false
    property string storeDir: ""
    property var entries: []
    property bool loading: false
    property bool busy: false
    property string busyEntry: ""
    property string lastError: ""

    // Held only for the instant between spawning `insert` and writing stdin.
    property string pendingPassword: ""
    property string pendingAction: ""

    function refresh(): void {
        if (root.listProcess.running)
            return
        root.loading = true
        root.listProcess.running = true
    }

    readonly property Process listProcess: Process {
        command: [root.script, "list"]
        onExited: root.loading = false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    root.available = data.available === true
                    root.initialized = data.initialized === true
                    root.hasOtp = data.hasOtp === true
                    root.hasAutotype = data.hasAutotype === true
                    root.storeDir = data.dir ?? ""
                    root.entries = Array.isArray(data.entries) ? data.entries : []
                    root.lastError = ""
                } catch (error) {
                    console.warn("Cannot parse pass store list:", error)
                }
            }
        }
    }

    function search(term: string, limit: int): var {
        const cap = limit > 0 ? limit : 60
        const needle = (term ?? "").trim().toLowerCase()
        if (needle === "")
            return root.entries.slice(0, cap)

        const lead = []
        const rest = []
        for (const entry of root.entries) {
            const label = String(entry.label ?? "").toLowerCase()
            const name = String(entry.name ?? "").toLowerCase()
            const folder = String(entry.folder ?? "").toLowerCase()
            if (label.startsWith(needle) || name.startsWith(needle))
                lead.push(entry)
            else if (name.includes(needle) || folder.includes(needle))
                rest.push(entry)
        }
        return lead.concat(rest).slice(0, cap)
    }

    function runAction(kind: string, name: string, argv: var): void {
        if (root.actionProcess.running)
            return
        root.busy = true
        root.busyEntry = name
        root.pendingAction = kind
        root.actionProcess.command = [root.script].concat(argv)
        root.actionProcess.running = true
    }

    readonly property Process actionProcess: Process {
        stdinEnabled: false
        onStarted: {
            if (root.pendingAction === "insert" && root.pendingPassword !== "") {
                root.actionProcess.write(root.pendingPassword + "\n")
                root.pendingPassword = ""
                root.actionProcess.stdinEnabled = false
            }
        }
        onExited: {
            root.busy = false
            root.busyEntry = ""
            root.pendingPassword = ""
            root.actionProcess.stdinEnabled = false
        }
        stdout: StdioCollector {
            onStreamFinished: {
                let data = null
                try {
                    data = JSON.parse(text)
                } catch (error) {
                    root.lastError = Tr.t("Unexpected pass response")
                    OsdService.requested("󰀦", root.lastError, -1)
                    return
                }
                if (data.error) {
                    root.lastError = String(data.error)
                    OsdService.requested("󰀦", root.lastError, -1)
                    return
                }
                root.lastError = ""
                const kind = root.pendingAction
                if (kind === "copy") {
                    const secs = data.clearIn ?? 45
                    OsdService.requested("󰌋",
                        Tr.t("Password copied · clears in %1s").arg(secs), -1)
                } else if (kind === "copy-user") {
                    OsdService.requested("󰀄", Tr.t("Username copied"), -1)
                } else if (kind === "copy-otp") {
                    const left = data.expiresIn ?? 0
                    OsdService.requested("󰢁",
                        left > 0
                            ? Tr.t("OTP copied (%1s left)").arg(left)
                            : Tr.t("OTP copied"), -1)
                } else if (kind === "autotype") {
                    OsdService.requested("󰌌", Tr.t("Typed password"), -1)
                } else if (kind === "generate" || kind === "insert") {
                    OsdService.requested("󰌋",
                        Tr.t("Created %1 & copied").arg(data.name ?? ""), -1)
                    root.refresh()
                } else if (kind === "remove") {
                    OsdService.requested("󰆴",
                        Tr.t("Deleted %1").arg(data.name ?? ""), -1)
                    root.refresh()
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "")
                    console.warn("pass:", text.trim())
            }
        }
    }

    function copyPassword(name: string): void {
        if (!name)
            return
        root.runAction("copy", name, ["copy", name])
    }

    function copyUsername(name: string): void {
        if (!name)
            return
        root.runAction("copy-user", name, ["copy-user", name])
    }

    function copyOtp(name: string): void {
        if (!name)
            return
        root.runAction("copy-otp", name, ["copy-otp", name])
    }

    function autotype(name: string, mode = "pass"): void {
        if (!name)
            return
        root.runAction("autotype", name, ["autotype", name, "--mode", mode])
    }

    function generate(name: string, length = 24, symbols = true,
                      username = "", url = "", force = false): void {
        if (!name)
            return
        const argv = ["generate", name, "--length", String(length)]
        if (!symbols)
            argv.push("--no-symbols")
        if (username.trim() !== "")
            argv.push("--user", username.trim())
        if (url.trim() !== "")
            argv.push("--url", url.trim())
        if (force)
            argv.push("--force")
        root.runAction("generate", name, argv)
    }

    function insert(name: string, password: string, username = "",
                    url = "", force = false): void {
        if (!name || !password || root.actionProcess.running)
            return
        const argv = ["insert", name]
        if (username.trim() !== "")
            argv.push("--user", username.trim())
        if (url.trim() !== "")
            argv.push("--url", url.trim())
        if (force)
            argv.push("--force")
        root.pendingPassword = password
        root.actionProcess.stdinEnabled = true
        root.runAction("insert", name, argv)
    }

    function remove(name: string): void {
        if (!name)
            return
        root.runAction("remove", name, ["remove", name])
    }

    readonly property Process terminalProcess: Process {
        onExited: root.refresh()
    }

    function editInTerminal(name: string): void {
        if (!name || root.terminalProcess.running)
            return
        root.terminalProcess.command = [
            "kitty", "--class", "yedotfileos-packages",
            "--title", `pass edit ${name}`,
            "pass", "edit", "--", name
        ]
        root.terminalProcess.running = true
    }

    function initInTerminal(): void {
        if (root.terminalProcess.running)
            return
        root.terminalProcess.command = [
            "kitty", "--class", "yedotfileos-packages",
            "--title", "pass init",
            "sh", "-c",
            'gpg --list-secret-keys --keyid-format LONG; '
            + 'printf "\\nRun: pass init <KEY-ID>\\n"; '
            + 'exec "${SHELL:-bash}"'
        ]
        root.terminalProcess.running = true
    }
}
