// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   D E F A U L T S   S E R V I C E                                        │
// │   default applications · xdg mime handlers and role launchers            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Manages default applications (browser, file manager, terminal, editor,
// media and document handlers) via `scripts/defaults.py`. Intentionally does
// not import `Theme` to avoid singleton cycles.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/defaults.py")

    property var roles: []
    property var allApps: []
    property string mimeappsPath: "~/.config/mimeapps.list"
    property var fileChooser: ({
        current: "",
        portals: [],
        configPath: "~/.config/xdg-desktop-portal/hyprland-portals.conf"
    })
    property var diagnostics: ({})
    property bool loading: false
    property bool busy: false
    property string lastError: ""
    property string lastSuccess: ""

    function parseJson(text: string): var {
        if (!text || text.trim() === "")
            return null
        try {
            return JSON.parse(text)
        } catch (error) {
            console.warn("Cannot parse defaults.py output:", error)
            return null
        }
    }

    function roleOf(roleId: string): var {
        return root.roles.find(role => role.id === roleId) ?? null
    }

    function refresh(): void {
        if (root.listProcess.running)
            return
        root.loading = true
        root.listProcess.command = ["python3", root.script, "list"]
        root.listProcess.running = true
    }

    function setDefault(roleId: string, desktopId: string): void {
        if (!roleId || !desktopId || root.setProcess.running)
            return
        root.busy = true
        root.lastError = ""
        root.setProcess.command = ["python3", root.script, "set", roleId, desktopId]
        root.setProcess.running = true
    }

    function setFileChooser(portalId: string): void {
        if (!portalId || root.setProcess.running)
            return
        root.busy = true
        root.lastError = ""
        root.setProcess.command = ["python3", root.script, "set-portal", portalId]
        root.setProcess.running = true
    }

    function launch(roleId: string): void {
        if (!roleId)
            return
        Quickshell.execDetached(["python3", root.script, "launch", roleId])
    }

    Component.onCompleted: root.refresh()

    readonly property Process listProcess: Process {
        onExited: root.loading = false
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = root.parseJson(text)
                if (!parsed || typeof parsed !== "object")
                    return
                if (Array.isArray(parsed.roles))
                    root.roles = parsed.roles
                if (Array.isArray(parsed.allApps))
                    root.allApps = parsed.allApps
                if (typeof parsed.mimeappsPath === "string" && parsed.mimeappsPath !== "")
                    root.mimeappsPath = parsed.mimeappsPath
                if (parsed.fileChooser && typeof parsed.fileChooser === "object")
                    root.fileChooser = parsed.fileChooser
                if (parsed.diagnostics && typeof parsed.diagnostics === "object")
                    root.diagnostics = parsed.diagnostics
            }
        }
    }

    readonly property Process setProcess: Process {
        onExited: {
            root.busy = false
            root.refresh()
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = root.parseJson(text)
                if (!parsed)
                    return
                if (parsed.ok) {
                    root.lastError = ""
                    if (parsed.kind === "portal") {
                        const portalLabel = parsed.label || parsed.portal || ""
                        root.lastSuccess = `File chooser backend: ${portalLabel}`
                        OsdService.requested("󰄬", `File upload dialog: ${portalLabel}`, -1)
                    } else {
                        const roleLabel = parsed.label || parsed.role || ""
                        const appName = parsed.app?.name || parsed.desktopId || ""
                        root.lastSuccess = `Default ${roleLabel}: ${appName}`
                        OsdService.requested("󰄬", `Default ${roleLabel}: ${appName}`, -1)
                    }
                } else {
                    root.lastSuccess = ""
                    root.lastError = parsed.error || "Could not update default app"
                    OsdService.requested("󰀦", root.lastError, -1)
                }
            }
        }
    }
}
