// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   H E A L T H   S E R V I C E                                            │
// │   feature health · dependency readiness and setup diagnostics            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Runs `scripts/health.py` on demand to report core and optional desktop
// dependencies. Intentionally does not import `Theme` to avoid cycles.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/health.py")

    property var checks: []
    property var capabilities: ({})
    property var summary: ({ ok: 0, warn: 0, missing: 0, total: 0 })
    property string distro: ""
    property bool loading: false
    property bool bundling: false
    property bool loaded: false
    property string lastChecked: ""
    property string lastError: ""

    property bool _outputHandled: false
    property bool _bundleHandled: false

    function refresh(): void {
        if (root.probe.running)
            return
        root.loading = true
        root.lastError = ""
        root._outputHandled = false
        root.probe.command = ["python3", root.script]
        root.probe.running = true
    }

    function copyFix(command: string): void {
        const text = String(command ?? "").trim()
        if (text === "")
            return
        Quickshell.execDetached(["wl-copy", "--", text])
        OsdService.requested("󰅍", "Copied command to clipboard", -1)
    }

    function copyDiagnostics(): void {
        if (root.bundleProcess.running)
            return
        root.bundling = true
        root._bundleHandled = false
        root.bundleProcess.command = ["python3", root.script, "bundle"]
        root.bundleProcess.running = true
    }

    function _handleBundleOutput(raw: string): void {
        root._bundleHandled = true
        const trimmed = String(raw ?? "").trim()
        if (trimmed === "") {
            const err = bundleStderr.text.trim()
            OsdService.requested(
                "󰀦",
                err !== "" ? err : "Diagnostics bundle returned empty output",
                -1
            )
            return
        }
        let parsed = null
        try {
            parsed = JSON.parse(trimmed)
        } catch (error) {
            OsdService.requested("󰀦", "Diagnostics bundle returned invalid JSON", -1)
            return
        }
        if (!parsed || parsed.ok !== true || typeof parsed.markdown !== "string") {
            const msg = parsed && parsed.error
                ? String(parsed.error)
                : "Could not generate diagnostics report"
            OsdService.requested("󰀦", msg, -1)
            return
        }
        Quickshell.execDetached(["wl-copy", "--", parsed.markdown])
        OsdService.requested("󰅍", "Copied redacted diagnostics report", -1)
    }

    function _handleOutput(raw: string): void {
        root._outputHandled = true
        const trimmed = String(raw ?? "").trim()
        if (trimmed === "") {
            const err = probeStderr.text.trim()
            root.lastError = err !== "" ? err : "Health probe returned empty output"
            return
        }
        let data = null
        try {
            data = JSON.parse(trimmed)
        } catch (error) {
            root.lastError = "Health probe returned invalid JSON"
            return
        }
        if (!data || typeof data !== "object" || data.ok !== true || !Array.isArray(data.checks)) {
            root.lastError = data && data.error
                ? String(data.error)
                : "Health probe returned unexpected output"
            return
        }
        root.checks = data.checks
        root.capabilities = data.capabilities && typeof data.capabilities === "object"
            ? data.capabilities : ({})
        const counts = data.summary
        root.summary = counts && typeof counts === "object"
            ? {
                ok: Number(counts.ok ?? 0),
                warn: Number(counts.warn ?? 0),
                missing: Number(counts.missing ?? 0),
                total: Number(counts.total ?? data.checks.length)
            }
            : { ok: 0, warn: 0, missing: 0, total: data.checks.length }
        root.distro = typeof data.distro === "string" ? data.distro : ""
        root.lastChecked = typeof data.checkedAt === "string" ? data.checkedAt : ""
        root.lastError = ""
        root.loaded = true
    }

    readonly property Process probe: Process {
        stdout: StdioCollector {
            id: probeStdout
            onStreamFinished: root._handleOutput(probeStdout.text)
        }
        stderr: StdioCollector {
            id: probeStderr
        }
        onExited: (exitCode, exitStatus) => {
            root.loading = false
            if (exitCode !== 0 && root.lastError === "") {
                const detail = probeStderr.text.trim()
                root.lastError = detail !== ""
                    ? detail
                    : `Health probe failed (exit ${exitCode})`
            } else if (!root._outputHandled && root.lastError === "") {
                root.lastError = "Health probe finished without output"
            }
        }
    }

    readonly property Process bundleProcess: Process {
        stdout: StdioCollector {
            id: bundleStdout
            onStreamFinished: root._handleBundleOutput(bundleStdout.text)
        }
        stderr: StdioCollector {
            id: bundleStderr
        }
        onExited: (exitCode, exitStatus) => {
            root.bundling = false
            if (!root._bundleHandled) {
                const detail = bundleStderr.text.trim()
                OsdService.requested(
                    "󰀦",
                    detail !== ""
                        ? detail
                        : `Diagnostics bundle failed (exit ${exitCode})`,
                    -1
                )
            }
        }
    }
}
