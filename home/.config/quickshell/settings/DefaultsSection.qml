// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   D E F A U L T S   S E C T I O N                                        │
// │   settings · default browser, file manager, terminal and media apps      │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../theme"
import "../services"
import "../components"

// Manage XDG MIME default handlers and role launchers (SUPER + B / E / Return).
SettingsSection {
    id: root

    // Bound by `SettingsPanel`'s page Loader.
    property string tab: ""

    property string expandedRole: ""
    property string searchText: ""
    property bool showAllApps: false
    property bool showAdvancedPortal: false

    readonly property var coreRoles:
        DefaultsService.roles.filter(role => role.group === "core")
    readonly property var mediaRoles:
        DefaultsService.roles.filter(role => role.group === "media")
    readonly property var portalList:
        DefaultsService.fileChooser.portals ?? []
    readonly property string currentPortalId:
        DefaultsService.fileChooser.current ?? ""
    readonly property string activePortalSummary: {
        if (root.currentPortalId === "")
            return Tr.t("None detected")
        const found = root.portalList.find(p => p.id === root.currentPortalId)
        const name = found?.label
            ? String(found.label).replace(/ File Chooser$/, "")
            : root.currentPortalId.toUpperCase()
        return `${name} · Linux xdg-desktop-portal`
    }
    readonly property string missingPortalHint: {
        const ids = root.portalList.map(p => p.id)
        const missing = []
        if (ids.indexOf("kde") < 0)
            missing.push("xdg-desktop-portal-kde")
        if (ids.indexOf("termfilechooser") < 0)
            missing.push("xdg-desktop-portal-termfilechooser")
        if (missing.length === 0)
            return ""
        return Tr.t("Optional backends not installed: %1.").arg(missing.join(" · "))
    }
    readonly property string dbusBridgeStatus: {
        const diag = DefaultsService.diagnostics ?? ({})
        const installed = diag.fileManager1Service === true
        const hasGi = diag.pygobjectAvailable === true
        if (installed && hasGi)
            return Tr.t("Ready (FileManager1 override and PyGObject available)")
        if (installed && !hasGi)
            return Tr.t("Override installed, but python3-gobject is missing")
        if (!installed && hasGi)
            return Tr.t("Not configured yet — pick a File Manager above to install")
        return Tr.t("Not configured (PyGObject missing)")
    }

    function toggleRole(roleId: string): void {
        if (root.expandedRole === roleId) {
            root.expandedRole = ""
            root.searchText = ""
            root.showAllApps = false
            return
        }
        root.expandedRole = roleId
        root.searchText = ""
        root.showAllApps = false
    }

    function appsFor(role: var): var {
        if (!role)
            return []
        const base = root.showAllApps
            ? (DefaultsService.allApps ?? [])
            : (role.candidates ?? [])
        const q = root.searchText.trim().toLowerCase()
        if (q === "")
            return base
        return base.filter(app =>
            (app.name ?? "").toLowerCase().includes(q)
            || (app.id ?? "").toLowerCase().includes(q)
            || (app.subtitle ?? "").toLowerCase().includes(q))
    }

    Component.onCompleted: DefaultsService.refresh()

    // ── CORE APPS ───────────────────────────────────────────────────────────

    SettingGroup {
        title: Tr.t("Core apps")
        note: Tr.t("Primary browser, file manager, terminal and editor used by shortcuts and XDG links.")

        Repeater {
            model: root.coreRoles

            delegate: RoleRow {
                required property var modelData
                roleData: modelData
            }
        }
    }

    // ── MEDIA & DOCUMENTS ───────────────────────────────────────────────────

    SettingGroup {
        title: Tr.t("Media & documents")
        note: Tr.t("Default handlers written to mimeapps.list for images, video, audio, PDFs and email.")

        Repeater {
            model: root.mediaRoles

            delegate: RoleRow {
                required property var modelData
                roleData: modelData
            }
        }
    }

    // ── ADVANCED COMPATIBILITY (XDG-DESKTOP-PORTAL) ─────────────────────────

    SettingGroup {
        title: Tr.t("Advanced compatibility")
        note: Tr.t("Browser upload & save dialogs use an xdg-desktop-portal backend, not your standalone file manager app directly; opening a folder from a browser uses your File Manager above via D-Bus.")

        SettingRow {
            label: Tr.t("File chooser backend (upload & save dialogs)")
            reading: root.activePortalSummary

            PillButton {
                text: root.showAdvancedPortal ? Tr.t("Hide") : Tr.t("Show")
                active: root.showAdvancedPortal
                implicitHeight: 28
                onClicked: root.showAdvancedPortal = !root.showAdvancedPortal
            }
        }

        SettingBlock {
            visible: root.showAdvancedPortal

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: Tr.t("Browser upload & save dialogs use an xdg-desktop-portal backend, not your standalone file manager app directly; opening a folder from a browser uses your File Manager above via D-Bus.")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                color: Theme.textMuted
            }

            Flow {
                id: portalFlow

                Layout.fillWidth: true
                visible: root.portalList.length > 0
                spacing: 10

                readonly property int columns: portalFlow.width >= 540 ? 3 : 2
                readonly property int tileWidth: Math.max(
                    180,
                    Math.floor((portalFlow.width - (portalFlow.columns - 1) * portalFlow.spacing)
                        / portalFlow.columns))

                Repeater {
                    model: root.portalList

                    delegate: Rectangle {
                        id: portalCard

                        required property var modelData
                        readonly property bool active:
                            root.currentPortalId === (portalCard.modelData.id ?? "")

                        width: portalFlow.tileWidth
                        implicitHeight: portalCol.implicitHeight + 20
                        radius: Theme.isT3Code ? 6 : Theme.radiusMedium
                        color: portalCard.active
                            ? (Theme.isOled ? "#000000"
                                : (Theme.isMaterial3 ? Theme.m3SecondaryContainer : Theme.accentWash))
                            : (portalMouse.containsMouse
                                ? Theme.surfaceHoverIn(QsWindow.window) : Theme.island)
                        border.color: portalCard.active || portalMouse.containsMouse
                            ? Theme.accent : Theme.borderIn(QsWindow.window)
                        border.width: portalCard.active ? 1.5 : 1

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                        MouseArea {
                            id: portalMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !DefaultsService.busy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DefaultsService.setFileChooser(portalCard.modelData.id ?? "")
                        }

                        RowLayout {
                            id: portalCol

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 11
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                Layout.alignment: Qt.AlignVCenter
                                radius: Theme.isT3Code ? 6 : Theme.radiusSmall
                                color: portalCard.active ? Theme.accent : Theme.surfaceHoverIn(QsWindow.window)

                                Text {
                                    anchors.centerIn: parent
                                    text: portalCard.modelData.icon ?? "󰉋"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 15
                                    color: portalCard.active ? Theme.accentText : Theme.accent
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: Tr.t(portalCard.modelData.label ?? "")
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                    color: portalCard.active ? Theme.accent : Theme.text
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: Tr.t(portalCard.modelData.description ?? "")
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.portalList.length === 0
                wrapMode: Text.WordWrap
                text: Tr.t("No xdg-desktop-portal FileChooser backends were detected.")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
            }

            Text {
                Layout.fillWidth: true
                visible: root.missingPortalHint !== ""
                wrapMode: Text.WordWrap
                text: root.missingPortalHint
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                color: Theme.textMuted
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WrapAnywhere
                text: `${Tr.t("Portal config file")}: ${DefaultsService.fileChooser.configPath ?? ""}`
                font.family: Theme.fontMono
                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                color: Theme.textMuted
            }
        }
    }

    // ── ASSOCIATIONS ────────────────────────────────────────────────────────

    SettingGroup {
        title: Tr.t("Associations")
        note: Tr.t("Syncs mimeapps.list, xdg-mime, gio mime, kdeglobals, D-Bus FileManager1 and xdg-desktop-portal.")

        SettingRow {
            label: Tr.t("MIME config file")
            reading: DefaultsService.mimeappsPath

            RowLayout {
                spacing: 6

                PillButton {
                    text: DefaultsService.verifying ? Tr.t("Verifying…") : Tr.t("Verify defaults")
                    icon: "󰄬"
                    enabled: !DefaultsService.verifying
                    implicitHeight: 30
                    onClicked: DefaultsService.verify()
                }

                PillButton {
                    text: DefaultsService.loading ? Tr.t("Refreshing…") : Tr.t("Refresh")
                    icon: "󰑐"
                    enabled: !DefaultsService.loading
                    implicitHeight: 30
                    onClicked: DefaultsService.refresh()
                }
            }
        }

        SettingBlock {
            id: verifyBlock

            visible: DefaultsService.verification !== null
                && Array.isArray(DefaultsService.verification.checks)

            readonly property var checks: DefaultsService.verification?.checks ?? []
            readonly property int failedCount: verifyBlock.checks.filter(check => !check.ok).length

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: verifyBlock.failedCount === 0 ? "󰄬" : "󰀦"
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    color: verifyBlock.failedCount === 0 ? Theme.green : Theme.yellow
                }

                Text {
                    Layout.fillWidth: true
                    text: verifyBlock.failedCount === 0
                        ? Tr.t("All default checks passed")
                        : Tr.t("%1 default check(s) need attention").arg(verifyBlock.failedCount)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.DemiBold
                    color: verifyBlock.failedCount === 0 ? Theme.green : Theme.yellow
                }
            }

            Repeater {
                model: DefaultsService.verification?.checks ?? []

                delegate: Rectangle {
                    id: verifyRow

                    required property var modelData
                    readonly property bool passed: verifyRow.modelData.ok === true

                    Layout.fillWidth: true
                    implicitHeight: verifyRowCol.implicitHeight + 14
                    radius: Theme.radiusSmall
                    color: Theme.isOled ? "#000000" : Theme.island
                    border.color: verifyRow.passed
                        ? Qt.alpha(Theme.green, 0.35)
                        : Qt.alpha(Theme.yellow, 0.45)
                    border.width: 1

                    RowLayout {
                        id: verifyRowCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            Layout.alignment: Qt.AlignTop
                            radius: 11
                            color: verifyRow.passed
                                ? Qt.alpha(Theme.green, 0.16)
                                : Qt.alpha(Theme.yellow, 0.18)

                            Text {
                                anchors.centerIn: parent
                                text: verifyRow.passed ? "󰄬" : "󰀦"
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                color: verifyRow.passed ? Theme.green : Theme.yellow
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    Layout.fillWidth: true
                                    text: Tr.t(verifyRow.modelData.label ?? "")
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.Medium
                                    color: Theme.text
                                }

                                Rectangle {
                                    implicitWidth: statusBadgeText.implicitWidth + 10
                                    implicitHeight: 16
                                    radius: Theme.radiusPill
                                    color: verifyRow.passed
                                        ? Qt.alpha(Theme.green, 0.16)
                                        : Qt.alpha(Theme.yellow, 0.18)

                                    Text {
                                        id: statusBadgeText
                                        anchors.centerIn: parent
                                        text: verifyRow.passed ? Tr.t("OK") : Tr.t("CHECK")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                        color: verifyRow.passed ? Theme.green : Theme.yellow
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                text: verifyRow.modelData.detail ?? ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                color: Theme.textMuted
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: !verifyRow.passed
                                wrapMode: Text.WrapAnywhere
                                text: `${Tr.t("Actual")}: ${verifyRow.modelData.actual ?? ""}  ·  ${Tr.t("Expected")}: ${verifyRow.modelData.expected ?? ""}`
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                                color: Theme.yellow
                            }
                        }
                    }
                }
            }
        }

        SettingRow {
            label: Tr.t("FileManager1 D-Bus bridge")
            reading: root.dbusBridgeStatus
        }

        SettingRow {
            visible: DefaultsService.diagnostics.gtkUsePortalEnv === false
            label: Tr.t("Session portal env")
            reading: Tr.t("GTK_USE_PORTAL=1 is not active in this session; GTK apps may use built-in dialogs")
        }

        SettingRow {
            visible: DefaultsService.lastSuccess !== ""
            label: Tr.t("Last updated")
            reading: DefaultsService.lastSuccess
        }

        SettingRow {
            visible: DefaultsService.lastError !== ""
            label: Tr.t("Last error")
            alarm: true
            reading: DefaultsService.lastError
        }
    }

    // ── ROLE ROW COMPONENT ──────────────────────────────────────────────────

    component RoleRow: Item {
        id: rowRoot

        property var roleData: ({})

        readonly property bool isOpen: root.expandedRole === (rowRoot.roleData.id ?? "")
        readonly property var currentApp: rowRoot.roleData.currentApp ?? null
        readonly property string currentId: rowRoot.roleData.currentId ?? ""
        readonly property string iconSource: rowRoot.currentApp
            ? Theme.appIconFor(rowRoot.currentApp.icon ?? "", rowRoot.currentApp.id ?? "")
            : ""
        readonly property var filtered: rowRoot.isOpen ? root.appsFor(rowRoot.roleData) : []

        Layout.fillWidth: true
        implicitHeight: rowCol.implicitHeight

        SettingDivider {}

        ColumnLayout {
            id: rowCol

            width: parent.width
            spacing: 0

            // Header row.
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                spacing: 12

                // Active app icon or fallback role glyph badge.
                Rectangle {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignVCenter
                    radius: Theme.isT3Code ? 6 : Theme.radiusSmall
                    color: Theme.isOled ? "#000000"
                        : (Theme.isMaterial3 ? Theme.m3SecondaryContainer : Theme.island)
                    border.color: Theme.isOled ? Theme.islandBorder : Theme.borderIn(QsWindow.window)
                    border.width: Theme.isMaterial3 ? 0 : 1

                    Image {
                        id: appImg
                        anchors.fill: parent
                        anchors.margins: 5
                        source: rowRoot.iconSource
                        visible: rowRoot.iconSource !== "" && status === Image.Ready
                        sourceSize.width: 64
                        sourceSize.height: 64
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !appImg.visible
                        text: rowRoot.roleData.icon ?? "󰣆"
                        font.family: Theme.fontMono
                        font.pixelSize: Math.round(16 * Theme.iconScale)
                        color: Theme.accent
                    }
                }

                // Role label + description + active app subtitle.
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: Tr.t(rowRoot.roleData.label ?? "")
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeRegular
                        font.weight: Font.DemiBold
                        color: Theme.text
                    }

                    Text {
                        Layout.fillWidth: true
                        text: rowRoot.currentApp
                            ? `${rowRoot.currentApp.name}  ·  ${rowRoot.currentId}`
                            : (rowRoot.currentId !== ""
                                ? rowRoot.currentId
                                : Tr.t(rowRoot.roleData.description ?? ""))
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        color: Theme.textMuted
                    }
                }

                IconButton {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 30
                    implicitHeight: 30
                    icon: "󰏌"
                    iconSize: 13
                    onClicked: DefaultsService.launch(rowRoot.roleData.id ?? "")
                }

                PillButton {
                    Layout.alignment: Qt.AlignVCenter
                    text: rowRoot.isOpen ? Tr.t("Close") : Tr.t("Change")
                    icon: rowRoot.isOpen ? "󰅖" : "󰏫"
                    active: rowRoot.isOpen
                    enabled: !DefaultsService.busy
                    implicitHeight: 28
                    onClicked: root.toggleRole(rowRoot.roleData.id ?? "")
                }
            }

            // Inline expandable picker panel.
            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: 14
                Layout.rightMargin: 14
                Layout.bottomMargin: 14
                visible: rowRoot.isOpen
                implicitHeight: pickerCol.implicitHeight + 24
                radius: Theme.radiusMedium
                color: Theme.isOled ? "#000000"
                    : (Theme.isMaterial3 ? Theme.m3SurfaceContainerHigh : Theme.island)
                border.color: Theme.isOled ? Theme.islandBorder : Theme.borderIn(QsWindow.window)
                border.width: 1

                ColumnLayout {
                    id: pickerCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 10

                    // Search bar + All apps toggle + count pill.
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: Theme.isMaterial3 ? Theme.radiusPill : Theme.radiusSmall
                            color: Theme.isOled ? "#000000" : Theme.surfaceIn(QsWindow.window)
                            border.color: pickerSearch.activeFocus
                                ? Theme.accent : Theme.borderIn(QsWindow.window)
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                spacing: 8

                                Text {
                                    text: "󰍉"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    color: Theme.textMuted
                                }

                                TextInput {
                                    id: pickerSearch
                                    Layout.fillWidth: true
                                    text: root.searchText
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.text
                                    clip: true
                                    selectByMouse: true
                                    selectionColor: Theme.accent
                                    selectedTextColor: Theme.accentText
                                    onTextEdited: root.searchText = text

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: pickerSearch.text === ""
                                        text: Tr.t("Search installed apps…")
                                        font: pickerSearch.font
                                        color: Theme.textMuted
                                    }
                                }
                            }
                        }

                        PillButton {
                            text: Tr.t("All apps")
                            active: root.showAllApps
                            implicitHeight: 28
                            onClicked: root.showAllApps = !root.showAllApps
                        }

                        Rectangle {
                            implicitWidth: countTxt.implicitWidth + 14
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: Theme.surfaceHoverIn(QsWindow.window)

                            Text {
                                id: countTxt
                                anchors.centerIn: parent
                                text: `${rowRoot.filtered.length}`
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeLabel
                                color: Theme.textMuted
                            }
                        }
                    }

                    // Friendly empty state.
                    Text {
                        Layout.fillWidth: true
                        visible: rowRoot.filtered.length === 0
                        wrapMode: Text.WordWrap
                        text: root.showAllApps
                            ? Tr.t("No installed apps match your search.")
                            : Tr.t("No matching apps in this category. Click \"All apps\" to browse every installed app.")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                    }

                    // Responsive 2-column grid of selectable app tiles.
                    Flow {
                        id: appFlow

                        Layout.fillWidth: true
                        visible: rowRoot.filtered.length > 0
                        spacing: 8

                        readonly property int columns: appFlow.width >= 480 ? 2 : 1
                        readonly property int tileWidth: Math.max(
                            180,
                            Math.floor((appFlow.width - (appFlow.columns - 1) * appFlow.spacing)
                                / appFlow.columns))

                        Repeater {
                            model: rowRoot.filtered

                            delegate: Rectangle {
                                id: appTile

                                required property var modelData
                                readonly property bool selected:
                                    appTile.modelData.id === rowRoot.currentId
                                readonly property string tileIcon:
                                    Theme.appIconFor(appTile.modelData.icon ?? "", appTile.modelData.id ?? "")

                                width: appFlow.tileWidth
                                height: 52
                                radius: Theme.isT3Code ? 6 : Theme.radiusSmall
                                color: appTile.selected
                                    ? (Theme.isOled ? "#000000"
                                        : (Theme.isMaterial3 ? Theme.m3SecondaryContainer : Theme.accentWash))
                                    : (tileMouse.containsMouse
                                        ? Theme.surfaceHoverIn(QsWindow.window)
                                        : Theme.surfaceIn(QsWindow.window))
                                border.color: appTile.selected || tileMouse.containsMouse
                                    ? Theme.accent : Theme.borderIn(QsWindow.window)
                                border.width: appTile.selected ? 1.5 : 1

                                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                                // Full-tile click area declared BEFORE child items.
                                MouseArea {
                                    id: tileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        DefaultsService.setDefault(
                                            rowRoot.roleData.id ?? "",
                                            appTile.modelData.id ?? "")
                                        root.expandedRole = ""
                                        root.searchText = ""
                                        root.showAllApps = false
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Item {
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        Layout.alignment: Qt.AlignVCenter

                                        Image {
                                            id: tileImg
                                            anchors.fill: parent
                                            source: appTile.tileIcon
                                            visible: appTile.tileIcon !== "" && status === Image.Ready
                                            sourceSize.width: 56
                                            sourceSize.height: 56
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !tileImg.visible
                                            text: rowRoot.roleData.icon ?? "󰣆"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 14
                                            color: Theme.accent
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: appTile.modelData.name ?? ""
                                            elide: Text.ElideRight
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.weight: appTile.selected ? Font.DemiBold : Font.Medium
                                            color: appTile.selected ? Theme.accent : Theme.text
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: appTile.modelData.id ?? ""
                                            elide: Text.ElideRight
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                                            color: Theme.textMuted
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 20
                                        Layout.preferredHeight: 20
                                        Layout.alignment: Qt.AlignVCenter
                                        visible: appTile.selected
                                        radius: 10
                                        color: Theme.accent

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰄬"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 11
                                            color: Theme.accentText
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
