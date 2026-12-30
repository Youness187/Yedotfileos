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
    property var summary: ({ ok: 0, warn: 0, missing: 0, total: 0 })
    property string distro: ""
    property bool loading: false
    property bool loaded: false
    property string lastChecked: ""
    property string lastError: ""

    function refresh(): void {}
    function copyFix(command: string): void {}
}
