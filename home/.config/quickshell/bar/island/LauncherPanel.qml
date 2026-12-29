// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   L A U N C H E R   P A N E L                                            │
// │   launcher · apps, math, clipboard, files, pass, emoji, windows          │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import "../../theme"
import "../../services"
import "../../components"

// Application launcher. Clickable mode strip or sigil picks the mode: apps
// (list or 4-column grid), math, clipboard history, pass password manager,
// files, windows, timer, emoji, or shell actions.
ColumnLayout {
    id: root

    readonly property var results: LauncherService.results
    readonly property var mode: LauncherService.modeFor(LauncherService.query)

    readonly property bool emojiMode: root.mode.id === "emoji"
    readonly property bool appGrid: LauncherService.appGrid
    readonly property bool grid: root.emojiMode || root.appGrid
    readonly property var view: root.emojiMode ? emojiGrid : (root.appGrid ? appGridView : resultList)

    // Inline password creation state for `pass` mode.
    property bool passCreating: false
    property string passCreateMode: "generate"
    property int passGenLength: 24
    property bool passGenSymbols: true
    property bool passShowManual: false
    property string confirmDeletePass: ""

    onModeChanged: {
        if (root.mode.id === "emoji")
            EmojiService.load()
        if (root.mode.id === "pass")
            PassService.refresh()
        else
            root.closePassCreate(false)
        root.confirmDeletePass = ""
    }

    signal closed()
    signal panelRequested(string panel)
    signal settingsRequested()

    spacing: LauncherService.gap

    Component.onCompleted: {
        searchField.forceActiveFocus()
        Qt.callLater(() => {
            if (searchField)
                searchField.forceActiveFocus()
        })
        HyprlandService.loadClients()
        LauncherService.refresh()
        EmojiService.fresh = false
        if (root.mode.id === "emoji")
            EmojiService.load()
        if (root.mode.id === "pass")
            PassService.refresh()
    }

    Component.onDestruction: {
        LauncherService.query = ""
        EmojiService.group = ""
    }

    readonly property Timer deleteArmTimer: Timer {
        interval: 3000
        onTriggered: root.confirmDeletePass = ""
    }

    function openPassCreate(prefill: string): void {
        passPathField.text = prefill ?? ""
        passUserField.text = ""
        passUrlField.text = ""
        passManualField.text = ""
        root.passShowManual = false
        root.passCreating = true
        Qt.callLater(() => {
            if (passPathField.text === "")
                passPathField.forceActiveFocus()
            else if (root.passCreateMode === "manual")
                passManualField.forceActiveFocus()
            else
                passUserField.forceActiveFocus()
        })
    }

    function closePassCreate(refocus: bool): void {
        root.passCreating = false
        passManualField.text = ""
        if (refocus)
            Qt.callLater(() => searchField.forceActiveFocus())
    }

    function submitPassCreate(): void {
        const name = passPathField.text.trim()
        if (!LauncherService.validPassPath(name)) {
            OsdService.requested("󰀦", Tr.t("Invalid pass path (e.g. email/github)"), -1)
            return
        }
        if (root.passCreateMode === "generate") {
            PassService.generate(name, root.passGenLength, root.passGenSymbols,
                passUserField.text, passUrlField.text, false)
        } else {
            if (passManualField.text === "") {
                OsdService.requested("󰀦", Tr.t("Enter a password first"), -1)
                return
            }
            PassService.insert(name, passManualField.text,
                passUserField.text, passUrlField.text, false)
        }
        root.closePassCreate(true)
    }

    function requestDeletePass(passName: string): void {
        if (!passName)
            return
        if (root.confirmDeletePass === passName) {
            root.confirmDeletePass = ""
            root.deleteArmTimer.stop()
            PassService.remove(passName)
            return
        }
        root.confirmDeletePass = passName
        root.deleteArmTimer.restart()
    }

    function move(delta: int): void {
        const count = root.results.length
        if (count === 0)
            return
        root.confirmDeletePass = ""
        if (root.emojiMode) {
            const next = emojiGrid.currentIndex + delta
            if (next < 0 || next >= count)
                return
            emojiGrid.currentIndex = next
            emojiGrid.positionViewAtIndex(next, GridView.Contain)
            return
        }
        if (root.appGrid) {
            const next = appGridView.currentIndex + delta
            if (next < 0 || next >= count)
                return
            appGridView.currentIndex = next
            appGridView.positionViewAtIndex(next, GridView.Contain)
            return
        }
        resultList.currentIndex = (resultList.currentIndex + delta + count) % count
        resultList.positionViewAtIndex(resultList.currentIndex, ListView.Contain)
    }

    function kindColour(kind: string): color {
        switch (kind) {
        case "calculation": return Theme.green
        case "action": return Theme.yellow
        case "session": return Theme.yellow
        case "timer": return Theme.blue
        case "window": return Theme.blue
        case "file": return Theme.blue
        case "pass":
        case "pass-create":
        case "pass-init": return Theme.green
        case "pass-info": return Theme.textMuted
        default: return Theme.accent
        }
    }

    function hintForMode(): string {
        switch (root.mode.id) {
        case "pass":
            return Tr.t("Enter copy  ·  Shift+Enter user  ·  Ctrl+O OTP  ·  Ctrl+E edit  ·  Ctrl+N new  ·  Shift+Del delete")
        case "clipboard":
            return Tr.t("Enter copy  ·  Alt+Enter plain  ·  Ctrl+P pin  ·  Shift+Del delete  ·  Shift+Clear wipe all")
        case "calculate":
            return Tr.t("Enter copy result  ·  Supports +, −, *, /, ^, %, sqrt(), 0xff  ·  Tab switch mode")
        case "files":
            return Tr.t("Enter open file  ·  Shift+Enter open folder  ·  Tab switch mode")
        case "windows":
            return Tr.t("Enter focus window  ·  Tab switch mode  ·  Esc close")
        case "timer":
            return Tr.t("Enter start countdown (25m, 90s, 1h30m)  ·  Tab switch mode")
        case "emoji":
            return Tr.t("Enter copy  ·  Arrows navigate  ·  Tab group  ·  Ctrl+Tab mode")
        case "desk":
            return Tr.t("Enter open panel or run action  ·  Tab switch mode")
        default:
            return Tr.t("Enter launch  ·  Ctrl+D pin to dock  ·  Tab mode  ·  Esc close")
        }
    }

    function countLabel(): string {
        const n = root.results.length
        if (n === 0)
            return ""
        if (root.mode.id === "apps")
            return `${n} ${Tr.t(n === 1 ? "app" : "apps")}`
        return `${n} ${Tr.t(n === 1 ? "result" : "results")}`
    }

    function run(entry: var): void {
        if (!entry || entry.kind === "pass-info")
            return
        if (entry.kind === "panel") {
            if (entry.panel === "")
                root.settingsRequested()
            else
                root.panelRequested(entry.panel)
            return
        }
        if (entry.kind === "mode") {
            LauncherService.query = entry.sigil
            searchField.forceActiveFocus()
            return
        }
        if (entry.kind === "pass-create") {
            root.openPassCreate(entry.passName ?? entry.id)
            return
        }
        LauncherService.activate(entry)
        root.closed()
    }

    function confirm(entry: var, modifiers: int): void {
        if (!entry)
            return
        if (entry.kind === "clip" && entry.kindClip === "text"
                && (modifiers & Qt.AltModifier)) {
            ClipboardService.copyPlain(entry.id)
            OsdService.requested("󰅍", Tr.t("Copied as plain text"), -1)
            root.closed()
            return
        }
        if (entry.kind === "clip" && entry.file
                && (modifiers & (Qt.ShiftModifier | Qt.ControlModifier))) {
            Quickshell.execDetached(["imv", entry.file])
            root.closed()
            return
        }
        if (entry.kind === "file" && (modifiers & Qt.ShiftModifier)) {
            Quickshell.execDetached(["xdg-open", entry.dir])
            root.closed()
            return
        }
        if (entry.kind === "pass" && (modifiers & Qt.ShiftModifier)) {
            PassService.copyUsername(entry.passName ?? entry.id)
            root.closed()
            return
        }
        root.run(entry)
    }

    function toggleDockPin(entry: var): void {
        if (!entry || entry.kind !== "app")
            return
        const pinned = LauncherService.togglePin(entry.id)
        OsdService.requested("󱂩",
            pinned ? Tr.t("Pinned %1 to dock").arg(entry.name)
                   : Tr.t("Unpinned %1 from dock").arg(entry.name), -1)
    }

    function pinSelected(): void {
        const entry = root.results[root.view.currentIndex]
        if (!entry)
            return
        if (root.mode.id === "clipboard" && entry.kind === "clip")
            ClipboardService.pin(entry.id)
    }

    function secondaryDeleteSelected(): void {
        const entry = root.results[root.view.currentIndex]
        if (!entry)
            return
        if (root.mode.id === "clipboard" && entry.kind === "clip")
            ClipboardService.forget(entry.id)
        else if (root.mode.id === "pass" && entry.kind === "pass")
            root.requestDeletePass(entry.passName ?? entry.id)
    }

    function handlePassShortcut(event: var): bool {
        if (root.mode.id !== "pass" || !(event.modifiers & Qt.ControlModifier))
            return false
        if (event.key === Qt.Key_N && PassService.available && PassService.initialized) {
            root.openPassCreate(LauncherService.termFor(LauncherService.query))
            return true
        }
        const entry = root.results[root.view.currentIndex]
        if (!entry || entry.kind !== "pass")
            return false
        if (event.key === Qt.Key_O) {
            PassService.copyOtp(entry.passName ?? entry.id)
            root.closed()
            return true
        }
        if (event.key === Qt.Key_E) {
            PassService.editInTerminal(entry.passName ?? entry.id)
            root.closed()
            return true
        }
        return false
    }

    // ── SEARCH FIELD ────────────────────────────────────────────────────────

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.fieldHeight
        radius: Theme.radiusMedium
        color: Theme.surfaceIn(QsWindow.window)
        border.color: searchField.activeFocus
            ? Theme.accent : Theme.borderIn(QsWindow.window)
        border.width: searchField.activeFocus
            ? Math.max(1, Theme.borderWidth) : Theme.borderWidth

        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 8
            spacing: 10

            Text {
                text: root.mode.icon
                font.family: Theme.fontMono
                font.pixelSize: Math.round(17 * Theme.iconScale)
                color: Theme.accent

                Behavior on text { enabled: false }
            }

            TextInput {
                id: searchField

                Layout.fillWidth: true
                text: LauncherService.query
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLarge
                font.letterSpacing: Theme.letterTracking * 0.5
                color: Theme.text
                clip: true
                selectByMouse: true
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText

                onTextEdited: LauncherService.query = text
                Keys.onReturnPressed: event => {
                    if (root.passCreating)
                        root.submitPassCreate()
                    else
                        root.confirm(root.results[root.view.currentIndex], event.modifiers)
                }
                Keys.onEnterPressed: event => {
                    if (root.passCreating)
                        root.submitPassCreate()
                    else
                        root.confirm(root.results[root.view.currentIndex], event.modifiers)
                }
                Keys.onUpPressed: {
                    if (root.passCreating)
                        return
                    if (root.emojiMode)
                        root.move(-LauncherService.emojiColumns)
                    else if (root.appGrid)
                        root.move(-LauncherService.appColumns)
                    else
                        root.move(-1)
                }
                Keys.onDownPressed: {
                    if (root.passCreating)
                        return
                    if (root.emojiMode)
                        root.move(LauncherService.emojiColumns)
                    else if (root.appGrid)
                        root.move(LauncherService.appColumns)
                    else
                        root.move(1)
                }
                Keys.onLeftPressed: event => {
                    event.accepted = root.grid && !root.passCreating
                    if (root.grid && !root.passCreating)
                        root.move(-1)
                }
                Keys.onRightPressed: event => {
                    event.accepted = root.grid && !root.passCreating
                    if (root.grid && !root.passCreating)
                        root.move(1)
                }
                Keys.onTabPressed: event => {
                    if (root.emojiMode && !(event.modifiers & Qt.ControlModifier))
                        EmojiService.stepGroup(1)
                    else
                        LauncherService.stepMode(1)
                    event.accepted = true
                }
                Keys.onBacktabPressed: event => {
                    if (root.emojiMode && !(event.modifiers & Qt.ControlModifier))
                        EmojiService.stepGroup(-1)
                    else
                        LauncherService.stepMode(-1)
                    event.accepted = true
                }
                Keys.onDeletePressed: event => {
                    if (event.modifiers & Qt.ShiftModifier) {
                        root.secondaryDeleteSelected()
                        event.accepted = true
                    } else {
                        event.accepted = false
                    }
                }
                Keys.onEscapePressed: event => {
                    if (root.passCreating) {
                        root.closePassCreate(true)
                        event.accepted = true
                    } else {
                        event.accepted = false
                    }
                }
                Keys.onPressed: event => {
                    if (root.mode.id === "clipboard"
                            && (event.modifiers & Qt.ControlModifier)
                            && event.key === Qt.Key_P) {
                        root.pinSelected()
                        event.accepted = true
                    } else if (root.mode.id === "apps"
                            && (event.modifiers & Qt.ControlModifier)
                            && event.key === Qt.Key_D) {
                        root.toggleDockPin(root.results[root.view.currentIndex])
                        event.accepted = true
                    } else if (root.handlePassShortcut(event)) {
                        event.accepted = true
                    } else {
                        event.accepted = false
                    }
                }

                Connections {
                    target: LauncherService

                    function onQueryChanged(): void {
                        if (searchField.text !== LauncherService.query)
                            searchField.text = LauncherService.query
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.t("Search…")
                    visible: searchField.text === ""
                    color: Theme.textMuted
                    font: searchField.font
                }
            }

            // Clear button when query is non-empty.
            IconButton {
                visible: searchField.text !== "" && !root.passCreating
                implicitWidth: 24
                implicitHeight: 24
                icon: "󰅖"
                iconSize: 12
                iconColor: Theme.textMuted
                onClicked: {
                    LauncherService.query = ""
                    searchField.forceActiveFocus()
                }
            }

            // Result count badge.
            Rectangle {
                visible: !root.passCreating && root.results.length > 0 && !root.emojiMode
                implicitWidth: countText.implicitWidth + 14
                implicitHeight: 22
                radius: Theme.radiusPill
                color: Theme.surfaceHoverIn(QsWindow.window)
                border.color: Theme.borderIn(QsWindow.window)
                border.width: Theme.borderWidth

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: root.countLabel()
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                }
            }

            // List / Grid view toggle in Apps mode.
            IconButton {
                visible: root.mode.id === "apps" && !root.passCreating
                implicitWidth: 28
                implicitHeight: 28
                icon: root.appGrid ? "󰍜" : "󰀻"
                iconSize: 13
                onClicked: {
                    SettingsService.set("launcherLayout", root.appGrid ? "list" : "grid")
                    searchField.forceActiveFocus()
                }
            }

            // + New button in pass mode.
            PillButton {
                visible: root.mode.id === "pass" && PassService.available
                    && PassService.initialized && !root.passCreating
                text: Tr.t("New")
                icon: "󰐕"
                implicitHeight: 24
                onClicked: root.openPassCreate(LauncherService.termFor(LauncherService.query))
            }

            // Clear clipboard button.
            Rectangle {
                visible: root.mode.id === "clipboard" && ClipboardService.count > 0
                implicitWidth: clearLabel.implicitWidth + 16
                implicitHeight: 24
                radius: Theme.radiusPill
                color: clearClipMouse.containsMouse
                    ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
                border.color: clearClipMouse.containsMouse
                    ? Theme.accent : Theme.borderIn(QsWindow.window)
                border.width: Theme.borderWidth

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                Text {
                    id: clearLabel
                    anchors.centerIn: parent
                    text: Tr.t("Clear")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    font.letterSpacing: Theme.letterTracking * 0.5
                    color: clearClipMouse.containsMouse ? Theme.text : Theme.textMuted
                }

                MouseArea {
                    id: clearClipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        ClipboardService.wipe((mouse.modifiers & Qt.ShiftModifier) !== 0)
                        searchField.forceActiveFocus()
                    }
                }
            }

            // Emoji skin tone picker.
            Text {
                visible: root.emojiMode
                text: EmojiService.toneMarks[EmojiService.tone]
                font.family: Theme.fontFamily
                font.pixelSize: 18

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: EmojiService.stepTone()
                }
            }
        }
    }

    // ── MODE STRIP ──────────────────────────────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.modeBarHeight
        spacing: 5

        Repeater {
            model: LauncherService.modeBarItems

            delegate: Rectangle {
                id: modePill

                required property var modelData
                readonly property bool chosen: root.mode.id === modePill.modelData.id
                readonly property bool showPrefix: (modePill.modelData.prefix ?? "") !== ""
                    && (modeMouse.containsMouse && !modePill.chosen)

                Layout.preferredHeight: LauncherService.modeBarHeight
                Layout.preferredWidth: modeContent.implicitWidth + 16
                radius: Theme.radiusPill
                color: modePill.chosen
                    ? Theme.accent
                    : (modeMouse.containsMouse
                        ? Theme.surfaceHoverIn(QsWindow.window) : "transparent")
                border.color: modePill.chosen
                    ? Theme.accent : Theme.borderIn(QsWindow.window)
                border.width: modePill.chosen ? Math.max(1, Theme.borderWidth) : Theme.borderWidth

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                MouseArea {
                    id: modeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        LauncherService.query = modePill.modelData.prefix
                        root.closePassCreate(true)
                    }
                }

                Row {
                    id: modeContent
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modePill.modelData.icon
                        font.family: Theme.fontMono
                        font.pixelSize: Math.round(Theme.fontSizeSmall * Theme.iconScale)
                        color: modePill.chosen ? Theme.accentText : Theme.textMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modePill.modelData.shortLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        font.weight: modePill.chosen ? Font.DemiBold : Font.Normal
                        font.letterSpacing: Theme.letterTracking * 0.5
                        color: modePill.chosen ? Theme.accentText : Theme.textMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: modePill.showPrefix
                        text: modePill.modelData.prefix
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeLabel
                        color: Theme.accent
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }
    }

    // ── EMOJI GROUPS ────────────────────────────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.stripHeight
        visible: LauncherService.showsStrip
        spacing: 2

        Repeater {
            model: EmojiService.groups

            delegate: Rectangle {
                id: chip

                required property var modelData
                readonly property bool chosen: EmojiService.group === chip.modelData.id

                Layout.preferredWidth: LauncherService.stripHeight + 2
                Layout.preferredHeight: LauncherService.stripHeight
                radius: Theme.radiusSmall
                color: chip.chosen || chipMouse.containsMouse
                    ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                Text {
                    anchors.centerIn: parent
                    text: chip.modelData.mark
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    opacity: chip.chosen ? 1 : 0.6
                }

                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        EmojiService.group = chip.modelData.id
                        searchField.forceActiveFocus()
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.borderIn(QsWindow.window)
    }

    // ── PASS CREATE DRAWER ──────────────────────────────────────────────────

    ColumnLayout {
        id: passDrawer

        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.passCreating
        spacing: 10

        Keys.onEscapePressed: event => {
            root.closePassCreate(true)
            event.accepted = true
        }

        Text {
            text: Tr.t("New password entry")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Font.DemiBold
            font.letterSpacing: Theme.letterTracking
            color: Theme.text
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                text: Tr.t("Entry path")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                color: Theme.textMuted
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: Theme.radiusSmall
                color: Theme.surfaceIn(QsWindow.window)
                border.color: passPathField.activeFocus
                    ? Theme.accent : Theme.borderIn(QsWindow.window)
                border.width: Theme.borderWidth

                TextInput {
                    id: passPathField
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeRegular
                    color: Theme.text
                    selectByMouse: true
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    clip: true
                    onAccepted: root.submitPassCreate()
                    Keys.onEscapePressed: event => {
                        root.closePassCreate(true)
                        event.accepted = true
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: passPathField.text === ""
                        text: "email/github"
                        font: passPathField.font
                        color: Theme.textMuted
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    text: Tr.t("Username (optional)")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: Theme.radiusSmall
                    color: Theme.surfaceIn(QsWindow.window)
                    border.color: passUserField.activeFocus
                        ? Theme.accent : Theme.borderIn(QsWindow.window)
                    border.width: Theme.borderWidth

                    TextInput {
                        id: passUserField
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeRegular
                        color: Theme.text
                        selectByMouse: true
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true
                        onAccepted: root.submitPassCreate()
                        Keys.onEscapePressed: event => {
                            root.closePassCreate(true)
                            event.accepted = true
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passUserField.text === ""
                            text: "you@example.com"
                            font: passUserField.font
                            color: Theme.textMuted
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    text: Tr.t("URL (optional)")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: Theme.radiusSmall
                    color: Theme.surfaceIn(QsWindow.window)
                    border.color: passUrlField.activeFocus
                        ? Theme.accent : Theme.borderIn(QsWindow.window)
                    border.width: Theme.borderWidth

                    TextInput {
                        id: passUrlField
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeRegular
                        color: Theme.text
                        selectByMouse: true
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true
                        onAccepted: root.submitPassCreate()
                        Keys.onEscapePressed: event => {
                            root.closePassCreate(true)
                            event.accepted = true
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passUrlField.text === ""
                            text: "https://github.com"
                            font: passUrlField.font
                            color: Theme.textMuted
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            SegmentedControl {
                current: root.passCreateMode
                options: [
                    { id: "generate", label: Tr.t("Generate") },
                    { id: "manual", label: Tr.t("Manual") }
                ]
                onSelected: id => {
                    root.passCreateMode = id
                    if (id === "manual")
                        Qt.callLater(() => passManualField.forceActiveFocus())
                }
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                visible: root.passCreateMode === "generate"
                spacing: 6

                Repeater {
                    model: [16, 24, 32]

                    PillButton {
                        required property int modelData
                        text: `${modelData}`
                        active: root.passGenLength === modelData
                        implicitHeight: 26
                        onClicked: root.passGenLength = modelData
                    }
                }

                PillButton {
                    text: Tr.t("Symbols")
                    active: root.passGenSymbols
                    implicitHeight: 26
                    onClicked: root.passGenSymbols = !root.passGenSymbols
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            visible: root.passCreateMode === "manual"
            radius: Theme.radiusSmall
            color: Theme.surfaceIn(QsWindow.window)
            border.color: passManualField.activeFocus
                ? Theme.accent : Theme.borderIn(QsWindow.window)
            border.width: Theme.borderWidth

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 4
                spacing: 6

                TextInput {
                    id: passManualField
                    Layout.fillWidth: true
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: root.passShowManual ? TextInput.Normal : TextInput.Password
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeRegular
                    color: Theme.text
                    selectByMouse: true
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    clip: true
                    onAccepted: root.submitPassCreate()
                    Keys.onEscapePressed: event => {
                        root.closePassCreate(true)
                        event.accepted = true
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: passManualField.text === ""
                        text: Tr.t("Password…")
                        font: passManualField.font
                        color: Theme.textMuted
                    }
                }

                IconButton {
                    implicitWidth: 26
                    implicitHeight: 26
                    icon: root.passShowManual ? "󰈉" : "󰈈"
                    iconSize: 13
                    onClicked: root.passShowManual = !root.passShowManual
                }
            }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item { Layout.fillWidth: true }

            PillButton {
                text: Tr.t("Cancel")
                implicitHeight: 30
                onClicked: root.closePassCreate(true)
            }

            PillButton {
                text: Tr.t("Create & Copy")
                icon: "󰌋"
                active: true
                enabled: !PassService.busy
                implicitHeight: 30
                onClicked: root.submitPassCreate()
            }
        }
    }

    // ── EMPTY STATE ─────────────────────────────────────────────────────────

    Text {
        Layout.fillWidth: true
        visible: !root.passCreating && root.results.length === 0
            && LauncherService.query !== ""
        text: LauncherService.emptyText(root.mode.id, LauncherService.query)
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.letterSpacing: Theme.letterTracking * 0.5
        color: Theme.textMuted
    }

    // ── EMOJI GRID ──────────────────────────────────────────────────────────

    GridView {
        id: emojiGrid

        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !root.passCreating && root.emojiMode
        clip: true
        cellWidth: LauncherService.emojiCell
        cellHeight: LauncherService.emojiCell
        model: ScriptModel {
            values: root.emojiMode ? root.results : []

            onValuesChanged: {
                emojiGrid.currentIndex = 0
                emojiGrid.positionViewAtBeginning()
            }
        }
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: 0

        delegate: Rectangle {
            id: emojiCell

            required property var modelData
            required property int index

            readonly property bool selected: GridView.view.currentIndex === emojiCell.index

            width: LauncherService.emojiCell
            height: LauncherService.emojiCell
            radius: Theme.radiusSmall
            color: emojiCell.selected ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
            border.color: emojiCell.selected ? Qt.alpha(Theme.accent, 0.45) : "transparent"
            border.width: Theme.borderWidth

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }

            Text {
                anchors.centerIn: parent
                text: emojiCell.modelData.glyph ?? ""
                font.family: Theme.fontFamily
                font.pixelSize: 28
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: emojiCell.GridView.view.currentIndex = emojiCell.index
                onClicked: root.run(emojiCell.modelData)
            }
        }
    }

    // ── APPS GRID ───────────────────────────────────────────────────────────

    GridView {
        id: appGridView

        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !root.passCreating && root.appGrid
        clip: true
        cellWidth: Math.floor(width / LauncherService.appColumns)
        cellHeight: LauncherService.appCellHeight
        model: ScriptModel {
            values: root.appGrid ? root.results : []

            onValuesChanged: {
                appGridView.currentIndex = 0
                appGridView.positionViewAtBeginning()
            }
        }
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: 0

        delegate: Item {
            id: appTileWrap

            required property var modelData
            required property int index

            width: GridView.view.cellWidth
            height: GridView.view.cellHeight

            readonly property bool selected: GridView.view.currentIndex === appTileWrap.index
            readonly property bool isApp: appTileWrap.modelData.kind === "app"
            readonly property bool isPinned: appTileWrap.isApp
                && LauncherService.favourites.indexOf(appTileWrap.modelData.id) >= 0

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: Theme.radiusMedium
                color: appTileWrap.selected
                    ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
                border.color: appTileWrap.selected
                    ? Qt.alpha(Theme.accent, 0.5)
                    : (gridMouse.containsMouse ? Theme.borderIn(QsWindow.window) : "transparent")
                border.width: Math.max(1, Theme.borderWidth)

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                MouseArea {
                    id: gridMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: appTileWrap.GridView.view.currentIndex = appTileWrap.index
                    onClicked: mouse => root.confirm(appTileWrap.modelData, mouse.modifiers)
                }

                // Dock pin indicator dot.
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 8
                    width: 6
                    height: 6
                    radius: 3
                    visible: appTileWrap.isPinned
                    color: Theme.accent
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 14
                    spacing: 8

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40
                        height: 40

                        readonly property string iconSource: appTileWrap.isApp && appTileWrap.modelData.icon
                            ? Theme.appIconFor(appTileWrap.modelData.icon, appTileWrap.modelData.id) : ""

                        Image {
                            id: gridIcon
                            anchors.fill: parent
                            source: parent.iconSource
                            visible: parent.iconSource !== "" && status === Image.Ready
                            sourceSize.width: 80
                            sourceSize.height: 80
                            asynchronous: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: !gridIcon.visible
                            radius: Theme.radiusMedium
                            color: Theme.surfaceIn(QsWindow.window)
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: Theme.borderWidth

                            Text {
                                anchors.centerIn: parent
                                text: appTileWrap.isApp ? IconService.glyph("mode.apps", "󰀻")
                                    : (appTileWrap.modelData.icon ?? "")
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(18 * Theme.iconScale)
                                color: root.kindColour(appTileWrap.modelData.kind)
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: appTileWrap.modelData.name
                        font.family: appTileWrap.modelData.kind === "calculation"
                            ? Theme.fontMono : Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: appTileWrap.selected ? Font.DemiBold : Font.Normal
                        font.letterSpacing: Theme.letterTracking * 0.5
                        color: appTileWrap.selected ? Theme.text : Theme.textMuted
                    }
                }
            }
        }
    }

    // ── RESULT LIST ─────────────────────────────────────────────────────────

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !root.passCreating && !root.grid

        ListView {
            id: resultList

            anchors.fill: parent
            anchors.rightMargin: letterStrip.visible ? letterStrip.width + 6 : 0
            clip: true
            spacing: LauncherService.rowSpacing
            model: ScriptModel {
                values: root.grid ? [] : root.results

                onValuesChanged: {
                    resultList.currentIndex = 0
                    resultList.positionViewAtBeginning()
                }
            }
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: 0

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index

                readonly property bool selected: ListView.view.currentIndex === row.index
                readonly property bool isApp: row.modelData.kind === "app"
                readonly property bool isPinned: row.isApp
                    && LauncherService.favourites.indexOf(row.modelData.id) >= 0
                readonly property bool isDeleteArmed: row.modelData.kind === "pass"
                    && root.confirmDeletePass === (row.modelData.passName ?? row.modelData.id)

                width: ListView.view.width
                height: LauncherService.rowHeight
                radius: Theme.radiusSmall
                color: row.selected ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
                border.color: row.selected ? Qt.alpha(Theme.accent, 0.45) : "transparent"
                border.width: Math.max(1, Theme.borderWidth)

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                // Left accent selection rail.
                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: parent.height - 16
                    radius: 2
                    visible: row.selected
                    color: Theme.accent
                }

                // Declared BEFORE RowLayout so child IconButtons sit above it
                // and receive clicks instead of being swallowed.
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: row.modelData.kind === "pass-info"
                        ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onPositionChanged: row.ListView.view.currentIndex = row.index
                    onClicked: mouse => root.confirm(row.modelData, mouse.modifiers)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 12

                    Item {
                        id: badge

                        readonly property bool isApp: row.isApp
                        readonly property string iconSource: badge.isApp && row.modelData.icon
                            ? Theme.appIconFor(row.modelData.icon, row.modelData.id) : ""
                        readonly property string picture: row.modelData.picture ?? ""
                        readonly property string glyph: row.modelData.glyph ?? ""

                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        Layout.alignment: Qt.AlignVCenter

                        Image {
                            id: appIcon
                            anchors.fill: parent
                            source: badge.iconSource
                            visible: badge.iconSource !== "" && status === Image.Ready
                            sourceSize.width: 60
                            sourceSize.height: 60
                            asynchronous: true
                        }

                        ClippingRectangle {
                            anchors.fill: parent
                            visible: badge.picture !== "" && thumbnail.status === Image.Ready
                            radius: width * Theme.pictureCorner
                            color: Theme.surfaceHoverIn(QsWindow.window)

                            Image {
                                id: thumbnail

                                anchors.fill: parent
                                source: badge.picture
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 60
                                sourceSize.height: 60
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: badge.glyph !== ""
                            text: badge.glyph
                            font.family: Theme.fontFamily
                            font.pixelSize: 22
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: !appIcon.visible && badge.picture === "" && badge.glyph === ""
                            radius: Theme.radiusSmall
                            color: Theme.surfaceIn(QsWindow.window)
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: Theme.borderWidth

                            Text {
                                anchors.centerIn: parent
                                text: badge.isApp ? IconService.glyph("mode.apps", "󰀻")
                                    : row.modelData.icon
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(14 * Theme.iconScale)
                                color: root.kindColour(row.modelData.kind)
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.textGap

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            elide: Text.ElideRight
                            font.family: row.modelData.kind === "calculation"
                                ? Theme.fontMono : Theme.fontFamily
                            font.pixelSize: Theme.fontSizeRegular
                            font.weight: row.modelData.kind === "calculation" || row.selected
                                ? Font.DemiBold : Font.Normal
                            font.letterSpacing: Theme.letterTracking * 0.5
                            color: Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.isDeleteArmed
                                ? Tr.t("Click delete again or press Shift+Del to confirm")
                                : row.modelData.subtitle
                            visible: text !== ""
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            font.letterSpacing: Theme.letterTracking * 0.5
                            color: row.isDeleteArmed ? Theme.red : Theme.textMuted
                        }
                    }

                    // Pin / unpin button for apps.
                    IconButton {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: 26
                        implicitHeight: 26
                        visible: row.isApp && (row.isPinned || row.selected || rowMouse.containsMouse)
                        icon: "󱂩"
                        iconSize: 12
                        iconColor: row.isPinned ? Theme.accent : Theme.textMuted
                        onClicked: root.toggleDockPin(row.modelData)
                    }

                    // Pin and delete actions on clipboard rows.
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        visible: row.modelData.kind === "clip"
                        spacing: 2

                        IconButton {
                            implicitWidth: 26
                            implicitHeight: 26
                            visible: row.modelData.pinned === true
                                || row.selected || rowMouse.containsMouse
                            icon: "󰐃"
                            iconSize: 12
                            iconColor: row.modelData.pinned === true
                                ? Theme.accent : Theme.textMuted
                            onClicked: ClipboardService.pin(row.modelData.id)
                        }

                        IconButton {
                            implicitWidth: 26
                            implicitHeight: 26
                            visible: row.selected || rowMouse.containsMouse
                            icon: "󰅖"
                            iconSize: 11
                            iconColor: Theme.textMuted
                            onClicked: ClipboardService.forget(row.modelData.id)
                        }
                    }

                    // User, OTP, edit and delete actions on pass rows.
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        visible: row.modelData.kind === "pass"
                            && (row.selected || rowMouse.containsMouse || row.isDeleteArmed)
                        spacing: 2

                        IconButton {
                            implicitWidth: 26
                            implicitHeight: 26
                            icon: "󰀄"
                            iconSize: 12
                            iconColor: Theme.textMuted
                            onClicked: {
                                PassService.copyUsername(row.modelData.passName ?? row.modelData.id)
                                root.closed()
                            }
                        }

                        IconButton {
                            implicitWidth: 26
                            implicitHeight: 26
                            icon: "󰢁"
                            iconSize: 12
                            iconColor: Theme.textMuted
                            onClicked: {
                                PassService.copyOtp(row.modelData.passName ?? row.modelData.id)
                                root.closed()
                            }
                        }

                        IconButton {
                            implicitWidth: 26
                            implicitHeight: 26
                            icon: "󰏫"
                            iconSize: 12
                            iconColor: Theme.textMuted
                            onClicked: {
                                PassService.editInTerminal(row.modelData.passName ?? row.modelData.id)
                                root.closed()
                            }
                        }

                        IconButton {
                            implicitWidth: 26
                            implicitHeight: 26
                            icon: "󰆴"
                            iconSize: 12
                            active: row.isDeleteArmed
                            iconColor: row.isDeleteArmed ? Theme.accentText : Theme.textMuted
                            onClicked: root.requestDeletePass(row.modelData.passName ?? row.modelData.id)
                        }
                    }

                    // A mode row shows its sigil as a keycap.
                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 20
                        visible: (row.modelData.sigil ?? "") !== ""
                        radius: Theme.radiusSmall - 2
                        color: Theme.island
                        border.color: Theme.borderIn(QsWindow.window)
                        border.width: Theme.borderWidth

                        Text {
                            anchors.centerIn: parent
                            text: row.modelData.sigil ?? ""
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.DemiBold
                            color: Theme.accent
                        }
                    }
                }
            }
        }

        // The phone book's A–Z index strip.
        Column {
            id: letterStrip

            readonly property string current: resultList.currentIndex >= 0
                && resultList.currentIndex < root.results.length
                ? LauncherService.letterOf(root.results[resultList.currentIndex].name) : ""
            readonly property real cell: LauncherService.letters.length > 0
                ? Math.min(Theme.fontSizeRegular + 4, height / LauncherService.letters.length) : 0

            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Theme.fontSizeRegular + 6
            visible: LauncherService.indexed && root.mode.id === "apps"

            Repeater {
                model: LauncherService.letters

                Text {
                    id: letter

                    required property var modelData
                    readonly property bool lit: letterStrip.current === letter.modelData.letter

                    width: letterStrip.width
                    height: letterStrip.cell
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: letter.modelData.letter
                    font.family: Theme.fontFamily
                    font.pixelSize: letter.lit ? Theme.fontSizeRegular + 2 : Theme.fontSizeLabel
                    font.weight: letter.lit ? Font.Bold : Font.Medium
                    color: letter.lit ? Theme.accent
                        : press.containsMouse ? Theme.text : Theme.textMuted

                    Behavior on font.pixelSize { NumberAnimation { duration: Theme.durationFast } }

                    MouseArea {
                        id: press

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            resultList.currentIndex = letter.modelData.index
                            resultList.positionViewAtIndex(letter.modelData.index, ListView.Beginning)
                        }
                    }
                }
            }
        }
    }

    // ── HINT BAR ────────────────────────────────────────────────────────────

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        visible: !root.passCreating && LauncherService.showsHintBar
        color: Theme.borderIn(QsWindow.window)
    }

    Text {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.hintBarHeight - 4
        visible: !root.passCreating && LauncherService.showsHintBar
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.hintForMode()
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeLabel
        font.letterSpacing: Theme.letterTracking * 0.5
        color: Theme.textMuted
    }
}
