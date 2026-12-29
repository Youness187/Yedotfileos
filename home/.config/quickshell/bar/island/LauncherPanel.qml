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

// Application launcher. Clickable mode strip or sigil picks the mode: apps,
// math, clipboard history, pass password manager, files, windows, timer,
// emoji, or shell actions.
ColumnLayout {
    id: root

    // The query lives in the service: with `launcherFits` on, the panel's
    // height depends on it, and the island needs that before the panel exists.
    readonly property var results: LauncherService.results
    readonly property var mode: LauncherService.modeFor(LauncherService.query)

    // Emoji are a grid of glyphs; every other mode is a list of rows.
    readonly property bool grid: root.mode.id === "emoji"
    readonly property var view: root.grid ? emojiGrid : resultList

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
    // `>` lists panels as rows; picking one hands the island over.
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

    // The list wraps around at both ends. The grid stops at its edges, since
    // a line wrapped to the other end would land in a different column.
    function move(delta: int): void {
        const count = root.results.length
        if (count === 0)
            return
        root.confirmDeletePass = ""
        if (root.grid) {
            const next = emojiGrid.currentIndex + delta
            if (next < 0 || next >= count)
                return
            emojiGrid.currentIndex = next
            emojiGrid.positionViewAtIndex(next, GridView.Contain)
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

    // Shift/Ctrl+Enter opens copied image in imv; Alt+Enter copies text clip
    // as plain text; Shift+Enter on a file opens its parent folder; Shift+Enter
    // on a pass entry copies its username.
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

    function pinSelected(): void {
        if (root.mode.id !== "clipboard")
            return
        const entry = root.results[root.view.currentIndex]
        if (entry && entry.kind === "clip")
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

    // ── FIELD ───────────────────────────────────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.fieldHeight
        spacing: LauncherService.gap

        Text {
            text: root.mode.icon
            font.family: Theme.fontMono
            font.pixelSize: 17
            color: Theme.accent

            Behavior on text { enabled: false }
        }

        TextInput {
            id: searchField

            Layout.fillWidth: true
            text: LauncherService.query
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeLarge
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
                if (!root.passCreating)
                    root.move(root.grid ? -LauncherService.emojiColumns : -1)
            }
            Keys.onDownPressed: {
                if (!root.passCreating)
                    root.move(root.grid ? LauncherService.emojiColumns : 1)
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
                if (root.mode.id === "emoji" && !(event.modifiers & Qt.ControlModifier))
                    EmojiService.stepGroup(1)
                else
                    LauncherService.stepMode(1)
                event.accepted = true
            }
            Keys.onBacktabPressed: event => {
                if (root.mode.id === "emoji" && !(event.modifiers & Qt.ControlModifier))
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

        // + New button in pass mode.
        PillButton {
            visible: root.mode.id === "pass" && PassService.available
                && PassService.initialized && !root.passCreating
            text: Tr.t("New")
            icon: "󰐕"
            implicitHeight: 24
            onClicked: root.openPassCreate(LauncherService.termFor(LauncherService.query))
        }

        // Click clears unpinned clipboard entries; Shift+click wipes all.
        Rectangle {
            visible: root.mode.id === "clipboard" && ClipboardService.count > 0
            implicitWidth: clearLabel.implicitWidth + 16
            implicitHeight: 24
            radius: Theme.radiusPill
            color: clearClipMouse.containsMouse
                ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"
            border.color: clearClipMouse.containsMouse
                ? Theme.accent : Theme.borderIn(QsWindow.window)
            border.width: 1

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

            Text {
                id: clearLabel
                anchors.centerIn: parent
                text: Tr.t("Clear")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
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
            visible: root.mode.id === "emoji"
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

    // ── MODE STRIP ──────────────────────────────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.modeBarHeight
        spacing: 4

        Repeater {
            model: LauncherService.modeBarItems

            delegate: Rectangle {
                id: modePill

                required property var modelData
                readonly property bool chosen: root.mode.id === modePill.modelData.id

                Layout.preferredHeight: LauncherService.modeBarHeight
                Layout.preferredWidth: modeContent.implicitWidth + 14
                radius: Theme.radiusPill
                color: modePill.chosen
                    ? Theme.accent
                    : (modeMouse.containsMouse
                        ? Theme.surfaceHoverIn(QsWindow.window) : "transparent")
                border.color: modePill.chosen
                    ? Theme.accent : Theme.borderIn(QsWindow.window)
                border.width: 1

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                Row {
                    id: modeContent
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modePill.modelData.icon
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                        color: modePill.chosen ? Theme.accentText : Theme.textMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modePill.modelData.shortLabel
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        font.weight: modePill.chosen ? Font.DemiBold : Font.Normal
                        color: modePill.chosen ? Theme.accentText : Theme.textMuted
                    }
                }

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
            color: Theme.text
        }

        // Entry path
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
                border.width: 1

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

        // Username & URL side-by-side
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
                    border.width: 1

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
                    border.width: 1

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

        // Generate vs Manual selector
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

        // Manual password input
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            visible: root.passCreateMode === "manual"
            radius: Theme.radiusSmall
            color: Theme.surfaceIn(QsWindow.window)
            border.color: passManualField.activeFocus
                ? Theme.accent : Theme.borderIn(QsWindow.window)
            border.width: 1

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
        color: Theme.textMuted
    }

    // ── EMOJI GRID ──────────────────────────────────────────────────────────

    GridView {
        id: emojiGrid

        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !root.passCreating && root.grid
        clip: true
        cellWidth: LauncherService.emojiCell
        cellHeight: LauncherService.emojiCell
        model: ScriptModel {
            values: root.grid ? root.results : []

            onValuesChanged: {
                emojiGrid.currentIndex = 0
                emojiGrid.positionViewAtBeginning()
            }
        }
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: 0

        delegate: Rectangle {
            id: cell

            required property var modelData
            required property int index

            readonly property bool selected: GridView.view.currentIndex === cell.index

            width: LauncherService.emojiCell
            height: LauncherService.emojiCell
            radius: Theme.radiusSmall
            color: cell.selected ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }

            Text {
                anchors.centerIn: parent
                text: cell.modelData.glyph ?? ""
                font.family: Theme.fontFamily
                font.pixelSize: 28
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: cell.GridView.view.currentIndex = cell.index
                onClicked: root.run(cell.modelData)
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
                readonly property bool isDeleteArmed: row.modelData.kind === "pass"
                    && root.confirmDeletePass === (row.modelData.passName ?? row.modelData.id)

                width: ListView.view.width
                height: LauncherService.rowHeight
                radius: Theme.radiusSmall
                color: row.selected ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }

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
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 12

                    Item {
                        id: badge

                        readonly property bool isApp: row.modelData.kind === "app"
                        readonly property string iconSource: badge.isApp && row.modelData.icon
                            ? Theme.appIcon(row.modelData.icon) : ""
                        readonly property string picture: row.modelData.picture ?? ""
                        readonly property string glyph: row.modelData.glyph ?? ""

                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        Layout.alignment: Qt.AlignVCenter

                        Image {
                            id: appIcon
                            anchors.fill: parent
                            source: badge.iconSource
                            visible: badge.iconSource !== "" && status === Image.Ready
                            sourceSize.width: 52
                            sourceSize.height: 52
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
                                sourceSize.width: 52
                                sourceSize.height: 52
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
                            radius: width / 2
                            color: Theme.surfaceHoverIn(QsWindow.window)

                            Text {
                                anchors.centerIn: parent
                                text: badge.isApp ? "󰀻" : row.modelData.icon
                                font.family: Theme.fontMono
                                font.pixelSize: 14
                                color: root.kindColour(row.modelData.kind)
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            elide: Text.ElideRight
                            font.family: row.modelData.kind === "calculation"
                                ? Theme.fontMono : Theme.fontFamily
                            font.pixelSize: Theme.fontSizeRegular
                            font.weight: row.modelData.kind === "calculation"
                                ? Font.DemiBold : Font.Normal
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
                            color: row.isDeleteArmed ? Theme.red : Theme.textMuted
                        }
                    }

                    // Marks apps kept on the dock.
                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        visible: row.modelData.kind === "app"
                            && LauncherService.favourites.indexOf(row.modelData.id) >= 0
                        text: "󱂩"
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        color: Theme.textMuted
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
                        border.width: 1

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

    Text {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.hintBarHeight
        visible: !root.passCreating && LauncherService.showsHintBar
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.mode.id === "pass"
            ? Tr.t("Enter copy  ·  Shift+Enter user  ·  Ctrl+O OTP  ·  Ctrl+E edit  ·  Ctrl+N new  ·  Shift+Del delete")
            : Tr.t("Enter copy  ·  Alt+Enter plain text  ·  Ctrl+P pin  ·  Shift+Del delete  ·  Shift+Clear wipe all")
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeLabel
        color: Theme.textMuted
    }
}
