// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S Y S T E M   S E C T I O N                                            │
// │   system · profiles, machine info and reset                              │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtCore
import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

import "../theme"
import "../services"
import "../components"

// Three parts: profiles with full backup & recovery, on-demand feature health
// diagnostics, and this machine: language, shell controls, hardware and colophon.
SettingsSection {
    id: root

    property string tab: "profiles"
    property bool confirmingReset: false
    property string pendingBackupPayload: ""
    property bool exportHandled: false
    property bool importHandled: false

    readonly property url documents:
        StandardPaths.writableLocation(StandardPaths.DocumentsLocation)

    readonly property var coreChecks:
        (HealthService.checks ?? []).filter(item => item.category === "core")
    readonly property var optionalChecks:
        (HealthService.checks ?? []).filter(item => item.category === "optional")

    readonly property bool backupBusy: backupWriter.running || backupReader.running

    readonly property string writeBackupPy:
        "import json, os, sys, tempfile\n"
        + "path = sys.argv[1]\n"
        + "tmp = ''\n"
        + "try:\n"
        + "    raw = sys.stdin.readline()\n"
        + "    if not raw:\n"
        + "        raise ValueError('No backup payload received')\n"
        + "    data = json.loads(raw)\n"
        + "    parent = os.path.dirname(os.path.abspath(path))\n"
        + "    os.makedirs(parent, exist_ok=True)\n"
        + "    fd, tmp = tempfile.mkstemp(prefix='.yedotfileos-backup-', suffix='.json', dir=parent)\n"
        + "    with os.fdopen(fd, 'w', encoding='utf-8') as handle:\n"
        + "        json.dump(data, handle, indent=2)\n"
        + "        handle.write('\\n')\n"
        + "    os.replace(tmp, path)\n"
        + "    tmp = ''\n"
        + "    print(json.dumps({'ok': True}))\n"
        + "except Exception as exc:\n"
        + "    if tmp and os.path.exists(tmp):\n"
        + "        try:\n"
        + "            os.unlink(tmp)\n"
        + "        except OSError:\n"
        + "            pass\n"
        + "    print(json.dumps({'ok': False, 'error': str(exc)}))\n"

    readonly property string readBackupPy:
        "import json, sys\n"
        + "try:\n"
        + "    with open(sys.argv[1], encoding='utf-8') as handle:\n"
        + "        doc = json.load(handle)\n"
        + "    print(json.dumps({'ok': True, 'doc': doc}))\n"
        + "except Exception as exc:\n"
        + "    print(json.dumps({'ok': False, 'error': str(exc)}))\n"

    signal panelRequested(string panel)

    Component.onCompleted: {
        if (root.tab === "health" && !HealthService.loaded)
            HealthService.refresh()
    }

    onTabChanged: {
        root.confirmingReset = false
        if (root.tab === "health" && !HealthService.loaded)
            HealthService.refresh()
    }

    function localPath(url: var): string {
        const text = String(url)
        return text.startsWith("file://") ? decodeURIComponent(text.slice(7)) : text
    }

    function startExport(path: string): void {
        if (path === "" || backupWriter.running)
            return
        const file = /\.json$/i.test(path) ? path : `${path}.json`
        root.exportHandled = false
        root.pendingBackupPayload = JSON.stringify(SettingsService.exportSnapshot())
        backupWriter.stdinEnabled = true
        backupWriter.command = ["python3", "-c", root.writeBackupPy, file]
        backupWriter.running = true
    }

    function startImport(path: string): void {
        if (path === "" || backupReader.running)
            return
        root.importHandled = false
        backupReader.command = ["python3", "-c", root.readBackupPy, path]
        backupReader.running = true
    }

    function formatChecked(iso: string): string {
        if (!iso)
            return ""
        const parsed = new Date(iso)
        if (isNaN(parsed.getTime()))
            return iso
        return parsed.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit", second: "2-digit" })
    }

    function spell(seconds: int): string {
        const days = Math.floor(seconds / 86400)
        const hours = Math.floor((seconds % 86400) / 3600)
        const minutes = Math.floor((seconds % 3600) / 60)
        if (days > 0)
            return `${days}d ${hours}h`
        if (hours > 0)
            return `${hours}h ${minutes}m`
        return `${minutes}m`
    }

    // ── BACKUP / RESTORE PROCESSES & DIALOGS ────────────────────────────────

    Process {
        id: backupWriter
        stdinEnabled: false
        onStarted: {
            if (root.pendingBackupPayload !== "") {
                backupWriter.write(root.pendingBackupPayload + "\n")
                root.pendingBackupPayload = ""
                backupWriter.stdinEnabled = false
            }
        }
        stdout: StdioCollector {
            id: backupWriterOut
            onStreamFinished: {
                root.exportHandled = true
                const raw = backupWriterOut.text.trim()
                let data = null
                try {
                    data = JSON.parse(raw)
                } catch (error) {
                    OsdService.requested("󰀦", Tr.t("Could not export backup"), -1)
                    return
                }
                if (data && data.ok) {
                    OsdService.requested("󰈝", Tr.t("Settings backup exported"), -1)
                } else {
                    const msg = data && data.error ? String(data.error) : Tr.t("Could not export backup")
                    OsdService.requested("󰀦", msg, -1)
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.pendingBackupPayload = ""
            backupWriter.stdinEnabled = false
            if (!root.exportHandled && exitCode !== 0)
                OsdService.requested("󰀦", Tr.t("Could not export backup"), -1)
        }
    }

    Process {
        id: backupReader
        stdout: StdioCollector {
            id: backupReaderOut
            onStreamFinished: {
                root.importHandled = true
                const raw = backupReaderOut.text.trim()
                let data = null
                try {
                    data = JSON.parse(raw)
                } catch (error) {
                    OsdService.requested("󰀦", Tr.t("Could not read backup file"), -1)
                    return
                }
                if (!data || !data.ok) {
                    const msg = data && data.error ? String(data.error) : Tr.t("Could not read backup file")
                    OsdService.requested("󰀦", msg, -1)
                    return
                }
                const res = SettingsService.importSnapshot(data.doc)
                if (res && res.ok) {
                    CompositorService.reassert()
                    const label = res.count === 1
                        ? Tr.t("Restored 1 setting")
                        : Tr.t("Restored %1 settings").arg(res.count)
                    OsdService.requested("󰋺", label, -1)
                } else {
                    const err = res && res.error ? String(res.error) : Tr.t("Could not restore backup")
                    OsdService.requested("󰀦", err, -1)
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (!root.importHandled && exitCode !== 0)
                OsdService.requested("󰀦", Tr.t("Could not read backup file"), -1)
        }
    }

    FileDialog {
        id: backupExportDialog
        title: Tr.t("Export settings backup")
        fileMode: FileDialog.SaveFile
        currentFolder: root.documents
        defaultSuffix: "json"
        nameFilters: [Tr.t("Settings backups (*.json)")]
        onAccepted: root.startExport(root.localPath(backupExportDialog.selectedFile))
    }

    FileDialog {
        id: backupImportDialog
        title: Tr.t("Restore settings backup")
        fileMode: FileDialog.OpenFile
        currentFolder: root.documents
        nameFilters: [Tr.t("Settings backups (*.json)")]
        onAccepted: root.startImport(root.localPath(backupImportDialog.selectedFile))
    }

    // ── PROFILES & RECOVERY ─────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.tab === "profiles"
        spacing: root.spacing

        ProfilesPart {}

        SettingGroup {
            title: Tr.t("Backup & Recovery")
            note: Tr.t("Export or restore every setting, reset this profile, or recover from a terminal.")
            hint: Tr.t("Full backups include both profile and machine settings in one JSON file. Reset returns only the active profile to defaults while keeping screens, name, picture and language. Terminal recovery moves settings.json aside without touching notes, tasks, profiles or ~/.config/hypr/custom.")

            SettingRow {
                label: Tr.t("Where the settings live")

                Text {
                    text: "~/.local/state/quickshell"
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                }
            }

            SettingRow {
                label: Tr.t("Full settings backup (.json)")
                reading: Tr.t("Save every profile and machine setting to a single JSON file")

                PillButton {
                    text: Tr.t("Export backup…")
                    icon: "󰈝"
                    enabled: !root.backupBusy
                    implicitHeight: 30
                    onClicked: backupExportDialog.open()
                }
            }

            SettingRow {
                label: Tr.t("Restore settings backup (.json)")
                reading: Tr.t("Apply a saved snapshot and reassert compositor options")

                PillButton {
                    text: Tr.t("Import backup…")
                    icon: "󰋺"
                    enabled: !root.backupBusy
                    implicitHeight: 30
                    onClicked: backupImportDialog.open()
                }
            }

            SettingRow {
                label: Tr.t("Reset active profile")
                alarm: root.confirmingReset
                reading: root.confirmingReset
                    ? Tr.t("This cannot be undone")
                    : Tr.t("Back to the defaults")

                RowLayout {
                    spacing: 8

                    PillButton {
                        visible: !root.confirmingReset
                        text: Tr.t("Reset")
                        icon: "󰜉"
                        implicitWidth: 92
                        implicitHeight: 30
                        onClicked: root.confirmingReset = true
                    }

                    PillButton {
                        visible: root.confirmingReset
                        text: Tr.t("Cancel")
                        implicitHeight: 30
                        onClicked: root.confirmingReset = false
                    }

                    PillButton {
                        visible: root.confirmingReset
                        text: Tr.t("Confirm reset")
                        icon: "󰜉"
                        active: true
                        implicitHeight: 30
                        onClicked: {
                            root.confirmingReset = false
                            SettingsService.reset()
                            CompositorService.restoreDefaults()
                            OsdService.requested("󰜉", Tr.t("Active profile reset to defaults"), -1)
                        }
                    }
                }
            }

            SettingRow {
                label: Tr.t("Emergency recovery (terminal)")
                reading: Tr.t("Moves settings.json aside safely without touching personal data")

                RowLayout {
                    spacing: 8

                    Rectangle {
                        radius: Theme.radiusSmall
                        color: Theme.surfaceIn(QsWindow.window)
                        border.color: Theme.borderIn(QsWindow.window)
                        border.width: Theme.borderWidth
                        implicitHeight: 28
                        implicitWidth: recoverCmdText.implicitWidth + 16

                        Text {
                            id: recoverCmdText
                            anchors.centerIn: parent
                            text: "./setup recover"
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.text
                        }
                    }

                    PillButton {
                        text: Tr.t("Copy")
                        icon: "󰅍"
                        implicitHeight: 30
                        onClicked: HealthService.copyFix("./setup recover")
                    }
                }
            }
        }
    }

    // ── HEALTH ──────────────────────────────────────────────────────────────

    component HealthCheckRow: Item {
        id: checkRow

        required property var item

        readonly property string statusValue: String(checkRow.item.status ?? "missing")
        readonly property color badgeColor: checkRow.statusValue === "ok"
            ? Theme.green
            : (checkRow.statusValue === "warn" ? Theme.yellow : Theme.red)
        readonly property string badgeLabel: checkRow.statusValue === "ok"
            ? Tr.t("Ready")
            : (checkRow.statusValue === "warn" ? Tr.t("Warning") : Tr.t("Missing"))
        readonly property bool showFix: checkRow.statusValue !== "ok"
            && String(checkRow.item.fixHint ?? "") !== ""

        Layout.fillWidth: true
        implicitHeight: rowColumn.implicitHeight + Math.round(22 * Theme.density)

        SettingDivider {}

        ColumnLayout {
            id: rowColumn

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Theme.padMedium
            anchors.rightMargin: Theme.padMedium
            anchors.topMargin: Math.round(11 * Theme.density)
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: 4
                    color: checkRow.badgeColor
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: checkRow.item.label ?? ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            font.letterSpacing: Theme.letterTracking
                            color: Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: checkRow.item.summary ?? ""
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.textMuted
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: String(checkRow.item.detail ?? "") !== ""
                        text: checkRow.item.detail ?? ""
                        wrapMode: Text.WordWrap
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        lineHeight: 1.25
                        color: Theme.textMuted
                        opacity: 0.85
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    radius: Theme.radiusPill
                    color: Qt.rgba(checkRow.badgeColor.r, checkRow.badgeColor.g,
                                   checkRow.badgeColor.b, 0.14)
                    border.color: Qt.rgba(checkRow.badgeColor.r, checkRow.badgeColor.g,
                                          checkRow.badgeColor.b, 0.35)
                    border.width: 1
                    implicitHeight: 22
                    implicitWidth: badgeText.implicitWidth + 16

                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: checkRow.badgeLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        font.weight: Font.Medium
                        color: checkRow.badgeColor
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 18
                visible: checkRow.showFix
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    radius: Theme.radiusSmall
                    color: Theme.surfaceIn(QsWindow.window)
                    border.color: Theme.borderIn(QsWindow.window)
                    border.width: Theme.borderWidth
                    implicitHeight: fixText.implicitHeight + 10

                    Text {
                        id: fixText
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        text: checkRow.item.fixHint ?? ""
                        elide: Text.ElideRight
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeLabel
                        color: Theme.text
                    }
                }

                PillButton {
                    text: Tr.t("Copy fix")
                    icon: "󰅍"
                    implicitHeight: 26
                    horizontalPadding: 10
                    onClicked: HealthService.copyFix(checkRow.item.fixHint)
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.tab === "health"
        spacing: root.spacing

        SettingGroup {
            title: Tr.t("Health")
            note: Tr.t("On-demand checks for compositor, portals, audio, network, and optional tools.")
            hint: Tr.t("Runs scripts/health.py only when you open this tab or press Re-check. Nothing polls in the background.")

            SettingBlock {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            Layout.fillWidth: true
                            text: HealthService.loaded
                                ? Tr.t("%1 ready · %2 warnings · %3 missing")
                                    .arg(HealthService.summary.ok ?? 0)
                                    .arg(HealthService.summary.warn ?? 0)
                                    .arg(HealthService.summary.missing ?? 0)
                                : (HealthService.loading
                                    ? Tr.t("Checking dependencies…")
                                    : Tr.t("Not checked yet"))
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: HealthService.lastChecked !== ""
                                ? Tr.t("Last checked at %1").arg(root.formatChecked(HealthService.lastChecked))
                                : Tr.t("On-demand probe · no background polling")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.textMuted
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: HealthService.loaded
                            text: {
                                const capability = HealthService.capabilities || {}
                                const device = capability.batteryDetected
                                    ? Tr.t("Laptop") : Tr.t("Desktop or battery not detected")
                                const displays = capability.monitorCount === null
                                    || capability.monitorCount === undefined
                                    ? Tr.t("display count unavailable")
                                    : Tr.t("%1 display(s)").arg(capability.monitorCount)
                                const gpus = Array.isArray(capability.gpuVendors)
                                    && capability.gpuVendors.length > 0
                                    ? capability.gpuVendors.join(" + ")
                                    : Tr.t("GPU unknown")
                                return `${device} · ${displays} · ${gpus}`
                            }
                            wrapMode: Text.Wrap
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.textMuted
                        }
                    }

                    Rectangle {
                        visible: HealthService.distro !== ""
                        radius: Theme.radiusPill
                        color: Theme.surfaceIn(QsWindow.window)
                        border.color: Theme.borderIn(QsWindow.window)
                        border.width: Theme.borderWidth
                        implicitHeight: 24
                        implicitWidth: distroLabel.implicitWidth + 16

                        Text {
                            id: distroLabel
                            anchors.centerIn: parent
                            text: HealthService.distro.toUpperCase()
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.textMuted
                        }
                    }

                    PillButton {
                        text: HealthService.loading ? Tr.t("Checking…") : Tr.t("Re-check")
                        icon: "󰑐"
                        enabled: !HealthService.loading
                        implicitHeight: 30
                        onClicked: HealthService.refresh()
                    }

                    PillButton {
                        text: HealthService.bundling ? Tr.t("Copying…") : Tr.t("Copy diagnostics")
                        icon: "󰅍"
                        enabled: !HealthService.bundling
                        implicitHeight: 30
                        onClicked: HealthService.copyDiagnostics()
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: HealthService.lastError !== ""
            radius: Theme.radiusLarge
            color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.12)
            border.color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.45)
            border.width: 1
            implicitHeight: errorRow.implicitHeight + 20

            RowLayout {
                id: errorRow
                anchors.fill: parent
                anchors.margins: 10
                anchors.leftMargin: Theme.padMedium
                anchors.rightMargin: Theme.padMedium
                spacing: 10

                Text {
                    text: "󰀦"
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    color: Theme.red
                }

                Text {
                    Layout.fillWidth: true
                    text: HealthService.lastError
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.text
                }
            }
        }

        SettingGroup {
            title: Tr.t("Core desktop")
            visible: root.coreChecks.length > 0

            Repeater {
                model: root.coreChecks

                delegate: HealthCheckRow {
                    required property var modelData
                    item: modelData
                }
            }
        }

        SettingGroup {
            title: Tr.t("Optional features")
            visible: root.optionalChecks.length > 0

            Repeater {
                model: root.optionalChecks

                delegate: HealthCheckRow {
                    required property var modelData
                    item: modelData
                }
            }
        }

        SettingGroup {
            visible: !HealthService.loaded && HealthService.loading && HealthService.checks.length === 0

            SettingBlock {
                Text {
                    Layout.fillWidth: true
                    text: Tr.t("Running system checks…")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }
            }
        }
    }

    // ── THIS MACHINE ────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.tab === "machine"
        spacing: root.spacing

        // Strings missing from `Tr.qml` fall back to English.
        SettingGroup {
            title: Tr.t("This window")
            note: Tr.t("The language of this window.")
            hint: Tr.t("The whole shell is translated, and anything without a translation appears in English. The login screen and the files the shell writes, such as generated themes, are always in English.")

            SettingRow {
                label: Tr.t("Language")

                SegmentedControl {
                    options: Tr.languages
                    current: SettingsService.language
                    onSelected: id => SettingsService.set("language", id)
                }
            }
        }

        SettingGroup {
            title: Tr.t("Shell")
            note: Tr.t("Reload the shell or jump straight to a panel.")

            SettingRow {
                label: Tr.t("Reload Quickshell")
                reading: Tr.t("Apply shell file changes without logging out")

                PillButton {
                    text: Tr.t("Reload")
                    icon: "󰑐"
                    implicitHeight: 30
                    onClicked: {
                        OsdService.requested("󰑐", Tr.t("Reloading Quickshell…"), -1)
                        Quickshell.reload(false)
                    }
                }
            }

            SettingRow {
                label: Tr.t("Quick setup checklist")
                reading: SettingsService.onboardingDismissed
                    ? Tr.t("Dismissed on Studio")
                    : Tr.t("Visible on Studio")

                PillButton {
                    text: Tr.t("Show again")
                    icon: "󰄬"
                    enabled: SettingsService.onboardingDismissed
                    implicitHeight: 30
                    onClicked: {
                        SettingsService.set("onboardingDismissed", false)
                        OsdService.requested("󰄬", Tr.t("Quick setup restored on Studio"), -1)
                    }
                }
            }

            SettingRow {
                label: Tr.t("Quick panels")

                RowLayout {
                    spacing: 8

                    PillButton {
                        text: Tr.t("Bluetooth")
                        icon: "󰂯"
                        implicitHeight: 30
                        onClicked: root.panelRequested("bluetooth")
                    }

                    PillButton {
                        text: Tr.t("Appearance")
                        icon: "󰏘"
                        implicitHeight: 30
                        onClicked: root.panelRequested("appearance")
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Version 2 & Updates")
            note: Tr.t("Release version, update channel, and rollback.")
            hint: Tr.t("./setup update snapshots shell state and saves the last good commit before pulling, so ./setup rollback can restore it.")

            SettingRow {
                label: Tr.t("Release")

                Text {
                    text: "Yedotfileos v2.0.0"
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLabel
                    font.weight: Font.Medium
                    color: Theme.text
                }
            }

            SettingRow {
                label: Tr.t("Update channel")
                reading: Tr.t("Track main for latest commits or stable for tagged releases")

                SegmentedControl {
                    options: [
                        { id: "main", label: "main" },
                        { id: "stable", label: "stable" }
                    ]
                    current: SettingsService.updateChannel
                    onSelected: id => SettingsService.set("updateChannel", id)
                }
            }

            SettingRow {
                label: Tr.t("Update & rollback")
                reading: Tr.t("Snapshots state automatically before pulling updates")

                RowLayout {
                    spacing: 8

                    PillButton {
                        text: Tr.t("Run update")
                        icon: "󰚰"
                        implicitHeight: 30
                        onClicked: Quickshell.execDetached([
                            "kitty", "--hold", "sh", "-c",
                            'repo="$(sed -n 3p "${XDG_STATE_HOME:-$HOME/.local/state}/yedotfileos/version" 2>/dev/null)"; [ -d "$repo" ] || repo="$HOME/yedotfileos"; [ -d "$repo" ] || repo="$HOME/impasto"; cd "$repo" && ./setup update'
                        ])
                    }

                    PillButton {
                        text: Tr.t("Copy rollback cmd")
                        icon: "󰅍"
                        implicitHeight: 30
                        onClicked: HealthService.copyFix("./setup rollback")
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("This machine")

            SettingBlock {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Figure {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        label: Tr.t("PROCESSOR")
                        value: StatsService.cpuModel || "—"
                        note: `${StatsService.cores.length} ${Tr.t("threads")}`
                    }

                    Figure {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        label: Tr.t("MEMORY")
                        value: StatsService.memoryTotal > 0
                            ? `${(StatsService.memoryTotal / 1024 / 1024 / 1024).toFixed(1)} GiB`
                            : "—"
                        note: `${Math.round(StatsService.memoryFraction * 100)}${Tr.t("% in use")}`
                    }

                    Figure {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        label: Tr.t("UPTIME")
                        value: StatsService.uptime > 0 ? root.spell(StatsService.uptime) : "—"
                        note: Tr.t("since boot")
                    }
                }
            }
        }

        // Colophon: the palette board over the name in the signature face.
        Item {
            Layout.fillWidth: true
            Layout.topMargin: 12
            Layout.bottomMargin: 8
            implicitHeight: colophon.implicitHeight

            Column {
                id: colophon

                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2

                PaletteBoard {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 76
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: 6
                    text: "yedotfileos"
                    font.family: Theme.fontSignature
                    font.pixelSize: 30
                    color: Theme.text
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Tr.t("A Hyprland shell, and the desk around it")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: 4
                    text: "github.com/andreumassanet/impasto"
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLabel
                    color: repoMouse.containsMouse ? Theme.accent : Theme.textMuted
                    opacity: repoMouse.containsMouse ? 1 : 0.6

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                    MouseArea {
                        id: repoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Qt.openUrlExternally(
                            "https://github.com/andreumassanet/impasto")
                    }
                }
            }
        }
    }
}
