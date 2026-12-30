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

// Application launcher. The first character picks the mode: arithmetic and
// conversions, open windows, a countdown, the clipboard history, emoji, files,
// pass passwords, or the shell's own actions.
ColumnLayout {
    id: root

    // The query lives in the service: with `launcherFits` on, the panel's
    // height depends on it, and the island needs that before the panel exists.
    readonly property var results: LauncherService.results
    readonly property var mode: LauncherService.modeFor(LauncherService.query)

    readonly property bool emojiMode: root.mode.id === "emoji"
    readonly property bool appGrid: LauncherService.appGrid
    readonly property bool grid: root.emojiMode || root.appGrid
    readonly property var view: root.emojiMode ? emojiGrid : (root.appGrid ? appGridView : resultList)

    // Inline password creation state for `pass` mode.
    readonly property bool passCreating: LauncherService.passCreating
    property string passCreateMode: "generate"
    property int passGenLength: 24
    property bool passGenSymbols: true
    property bool passShowManual: false
    property string confirmDeletePass: ""

    // Loaded here rather than from the search, which runs inside a binding.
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

    // Created on open, so this is where the field takes focus; otherwise the
    // window is focusable but nothing inside receives keys.
    //
    // The window list and the application index are refreshed here too. The
    // index is otherwise built once, when `LauncherService` is first touched,
    // and would miss anything installed since.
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

    // Cleared on the way out, not on the way in: the island is sized from the
    // query a frame before this panel is built, so clearing it on open would
    // size the island for the last search and then resize it.
    Component.onDestruction: {
        LauncherService.passCreating = false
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
        LauncherService.passCreating = true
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
        LauncherService.passCreating = false
        passManualField.text = ""
        if (refocus)
            Qt.callLater(() => {
                if (searchField)
                    searchField.forceActiveFocus()
            })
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

    // The list wraps around at both ends. Grids stop at their edges, since a
    // line wrapped to the other end would land in a different column.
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

    function movePage(direction: int): void {
        const count = root.results.length
        if (count === 0)
            return
        root.confirmDeletePass = ""
        if (root.emojiMode) {
            const step = Math.max(1, LauncherService.maxResults) * LauncherService.emojiColumns
            const next = Math.max(0, Math.min(count - 1, emojiGrid.currentIndex + direction * step))
            emojiGrid.currentIndex = next
            emojiGrid.positionViewAtIndex(next, GridView.Contain)
            return
        }
        if (root.appGrid) {
            const step = Math.max(2, Math.ceil(LauncherService.maxResults / 2)) * LauncherService.appColumns
            const next = Math.max(0, Math.min(count - 1, appGridView.currentIndex + direction * step))
            appGridView.currentIndex = next
            appGridView.positionViewAtIndex(next, GridView.Contain)
            return
        }
        const step = Math.max(1, LauncherService.maxResults)
        const next = Math.max(0, Math.min(count - 1, resultList.currentIndex + direction * step))
        resultList.currentIndex = next
        resultList.positionViewAtIndex(next, ListView.Contain)
    }

    function kindColour(kind: string): color {
        switch (kind) {
        case "calculation": return Theme.green
        case "action":
        case "session": return Theme.yellow
        case "timer":
        case "window":
        case "file": return Theme.blue
        case "pass":
        case "pass-create":
        case "pass-init": return Theme.green
        case "pass-info": return Theme.textMuted
        default: return Theme.accent
        }
    }

    function fileGlyph(name: string): string {
        const lower = String(name ?? "").toLowerCase()
        if (/\.(png|jpe?g|webp|gif|svg|bmp|avif)$/.test(lower)) return "󰋩"
        if (/\.(mp4|mkv|webm|mov|avi)$/.test(lower)) return "󰕧"
        if (/\.(mp3|flac|wav|ogg|opus|m4a)$/.test(lower)) return "󰎆"
        if (/\.(pdf)$/.test(lower)) return "󰈦"
        if (/\.(zip|tar|gz|xz|zst|7z|rar)$/.test(lower)) return "󰗄"
        if (/\.(qml|js|ts|py|rs|go|c|cpp|h|lua|sh|json|toml|ya?ml)$/.test(lower)) return "󰈮"
        if (/\.(md|txt|log|rst)$/.test(lower)) return "󰈙"
        return "󰈞"
    }

    function isInfoRow(entry: var): bool {
        if (!entry)
            return false
        if (entry.kind === "pass-info")
            return true
        return entry.kind === "calculation"
            && (entry.copyable === false || entry.id === "calc-info")
    }

    // Some kinds stay inside the launcher or hand over to the island: panels
    // and settings go up to the island, modes switch the field, pass-create
    // opens the inline form, and info rows are non-actionable. Everything else
    // the service runs, and the launcher closes.
    function run(entry: var): void {
        if (!entry || root.isInfoRow(entry))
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

    // Modifier-aware Enter / click: Alt+Enter copies text clipboard entries as
    // plain text; Shift/Ctrl+Enter opens copied images in imv; Shift+Enter
    // opens a file's folder or copies a pass username.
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
        if (root.mode.id === "clipboard" && entry && entry.kind === "clip")
            ClipboardService.pin(entry.id)
    }

    // Clipboard entries are forgotten immediately; pass entries arm for 3 s
    // so a stray Shift+Delete does not remove a secret.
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
    //
    // Text on the panel's own ground with a rule underneath, not a bordered
    // box: the field always has focus, so a focus ring would never turn off.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.fieldHeight
        spacing: LauncherService.gap

        // The current mode's glyph rather than a magnifier.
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
                if (root.passCreating) {
                    root.submitPassCreate()
                } else {
                    const idx = root.view.currentIndex >= 0 ? root.view.currentIndex : 0
                    root.confirm(root.results[idx], event.modifiers)
                }
            }
            Keys.onEnterPressed: event => {
                if (root.passCreating) {
                    root.submitPassCreate()
                } else {
                    const idx = root.view.currentIndex >= 0 ? root.view.currentIndex : 0
                    root.confirm(root.results[idx], event.modifiers)
                }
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
            // In grids the arrows move along a line; in the list they edit the
            // search text.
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
            // Tab steps through the emoji groups; elsewhere it cycles modes.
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
            // Shift+Delete forgets a clipboard entry or arms pass deletion;
            // plain Delete edits the text.
            Keys.onDeletePressed: event => {
                if (event.modifiers & Qt.ShiftModifier) {
                    root.secondaryDeleteSelected()
                    event.accepted = true
                } else {
                    event.accepted = false
                }
            }
            // Escape closes the inline password form, then clears a non-empty
            // query; from an empty field it bubbles to the island to close.
            Keys.onEscapePressed: event => {
                if (root.passCreating) {
                    root.closePassCreate(true)
                    event.accepted = true
                } else if (LauncherService.query !== "") {
                    LauncherService.query = ""
                    searchField.forceActiveFocus()
                    event.accepted = true
                } else {
                    event.accepted = false
                }
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_PageUp && !root.passCreating) {
                    root.movePage(-1)
                    event.accepted = true
                } else if (event.key === Qt.Key_PageDown && !root.passCreating) {
                    root.movePage(1)
                    event.accepted = true
                } else if (root.mode.id === "clipboard"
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

            // The query can be set from outside (a key that opens the launcher
            // in a mode). Typing breaks the `text` binding, so it is resynced
            // here, or the field would show a stale query.
            Connections {
                target: LauncherService

                function onQueryChanged(): void {
                    if (searchField.text !== LauncherService.query)
                        searchField.text = LauncherService.query
                    resultList.currentIndex = 0
                    appGridView.currentIndex = 0
                    emojiGrid.currentIndex = 0
                }
            }

            // Only while the field is empty; it would draw over a typed sigil.
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Tr.t("Search…")
                visible: searchField.text === ""
                color: Theme.textMuted
                font: searchField.font
            }
        }

        // New password entry action in pass mode.
        PillButton {
            visible: root.mode.id === "pass" && PassService.available
                && PassService.initialized && !root.passCreating
            text: Tr.t("New")
            icon: "󰐕"
            implicitHeight: 26
            onClicked: root.openPassCreate(LauncherService.termFor(LauncherService.query))
        }

        // Clear clipboard history (Shift+click also clears pinned items).
        Rectangle {
            visible: root.mode.id === "clipboard" && ClipboardService.count > 0
            implicitWidth: clearLabel.implicitWidth + 14
            implicitHeight: 24
            radius: Theme.radiusSmall
            color: clearClipMouse.containsMouse
                ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }

            Text {
                id: clearLabel
                anchors.centerIn: parent
                text: Tr.t("Clear")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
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

        // The skin tone every emoji that takes one is shown and copied in.
        // Its mark is the tone itself, on a raised hand; a click steps it.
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

    // ── GROUPS ──────────────────────────────────────────────────────────────
    //
    // The emoji mode's nine groups and the recent picks, each marked by an
    // emoji and nothing else. Tab steps through them.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: LauncherService.stripHeight
        visible: LauncherService.showsStrip && !root.passCreating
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

    // ── INLINE PASS CREATE ──────────────────────────────────────────────────

    ColumnLayout {
        id: passDrawer

        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.passCreating
        spacing: 12

        Keys.onEscapePressed: event => {
            root.closePassCreate(true)
            event.accepted = true
        }

        Text {
            text: Tr.t("New password entry")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Font.Medium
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
                border.width: 1

                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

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
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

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

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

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
            border.width: 1

            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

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

    // Explicit empty state. In a sigil mode, usually only the sigil has been
    // typed so far.
    Text {
        Layout.fillWidth: true
        visible: !root.passCreating && root.results.length === 0 && LauncherService.query !== ""
        wrapMode: Text.WordWrap
        text: LauncherService.emptyText(root.mode.id, LauncherService.query)
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.textMuted
    }

    // ── EMOJI ───────────────────────────────────────────────────────────────
    //
    // The glyphs alone, as many to a line as fit; the name is only searched.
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
            id: appTile

            required property var modelData
            required property int index

            width: GridView.view.cellWidth
            height: GridView.view.cellHeight

            readonly property bool selected: GridView.view.currentIndex === appTile.index
            readonly property bool isApp: appTile.modelData.kind === "app"
            readonly property bool isPinned: appTile.isApp
                && LauncherService.favourites.indexOf(appTile.modelData.id) >= 0

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: Theme.radiusSmall
                color: appTile.selected ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.isInfoRow(appTile.modelData)
                        ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onPositionChanged: appTile.GridView.view.currentIndex = appTile.index
                    onClicked: mouse => root.confirm(appTile.modelData, mouse.modifiers)
                }

                Text {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 7
                    visible: appTile.isPinned
                    text: "󱂩"
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    color: Theme.textMuted
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 14
                    spacing: 7

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 36
                        height: 36

                        readonly property string iconSource: appTile.isApp && appTile.modelData.icon
                            ? Theme.appIconFor(appTile.modelData.icon, appTile.modelData.id) : ""

                        Image {
                            id: gridIcon
                            anchors.fill: parent
                            source: parent.iconSource
                            visible: parent.iconSource !== "" && status === Image.Ready
                            sourceSize.width: 72
                            sourceSize.height: 72
                            asynchronous: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: !gridIcon.visible
                            radius: width / 2
                            color: Theme.surfaceHoverIn(QsWindow.window)

                            Text {
                                anchors.centerIn: parent
                                text: appTile.isApp ? IconService.glyph("mode.apps", "󰀻")
                                    : (appTile.modelData.icon ?? "")
                                font.family: Theme.fontMono
                                font.pixelSize: 16
                                color: root.isInfoRow(appTile.modelData)
                                    ? Theme.textMuted : root.kindColour(appTile.modelData.kind)
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: appTile.modelData.name
                        font.family: appTile.modelData.kind === "calculation"
                            ? Theme.fontMono : Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: appTile.modelData.kind === "calculation"
                            ? Font.DemiBold : Font.Normal
                        color: root.isInfoRow(appTile.modelData)
                            ? Theme.textMuted : Theme.text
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

                // Back to the top once the rows have landed, not when the list
                // changes: a row inserted above the selection would shift it.
                // Something is always selected, so Enter always runs a result.
                onValuesChanged: {
                    resultList.currentIndex = 0
                    resultList.positionViewAtBeginning()
                }
            }
            boundsBehavior: Flickable.StopAtBounds
            // The delegate paints the selection itself; no separate highlight.
            currentIndex: 0

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index

                // Pointer and keyboard share one selection, so Enter always runs
                // what is lit.
                readonly property bool selected: ListView.view.currentIndex === row.index
                readonly property bool isApp: row.modelData.kind === "app"
                readonly property bool isPinned: row.isApp
                    && LauncherService.favourites.indexOf(row.modelData.id) >= 0
                readonly property bool isDeleteArmed: row.modelData.kind === "pass"
                    && root.confirmDeletePass === (row.modelData.passName ?? row.modelData.id)
                readonly property bool infoOnly: root.isInfoRow(row.modelData)

                width: ListView.view.width
                height: LauncherService.rowHeight
                radius: Theme.radiusSmall
                color: row.selected ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                // Declared before RowLayout so trailing action buttons sit
                // above it and receive clicks instead of being swallowed.
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: row.infoOnly ? Qt.ArrowCursor : Qt.PointingHandCursor
                    // On movement, not hover: a row appearing under a resting
                    // pointer would otherwise steal the selection on open.
                    onPositionChanged: row.ListView.view.currentIndex = row.index
                    onClicked: mouse => root.confirm(row.modelData, mouse.modifiers)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 12
                    spacing: 12

                    // Applications get their themed icon; other kinds get a glyph
                    // in a tinted disc.
                    Item {
                        id: badge

                        readonly property bool isApp: row.isApp
                        readonly property string iconSource: badge.isApp && row.modelData.icon
                            ? Theme.appIconFor(row.modelData.icon, row.modelData.id) : ""

                        // Copied images show a thumbnail: two screenshots often
                        // share a name and a size.
                        readonly property string picture: row.modelData.picture ?? ""

                        // An emoji is its own mark, drawn in colour.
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

                        // ClippingRectangle rather than `clip`, which is
                        // rectangular and would square off the corners.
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
                                text: badge.isApp ? IconService.glyph("mode.apps", "󰀻")
                                    : (row.modelData.kind === "file"
                                        ? root.fileGlyph(row.modelData.name)
                                        : (row.modelData.icon ?? ""))
                                font.family: Theme.fontMono
                                font.pixelSize: 14
                                color: row.infoOnly ? Theme.textMuted : root.kindColour(row.modelData.kind)
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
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
                            color: row.infoOnly ? Theme.textMuted : Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.isDeleteArmed
                                ? Tr.t("Click delete again or press Shift+Del to confirm")
                                : (row.modelData.subtitle ?? "")
                            visible: text !== ""
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            color: row.isDeleteArmed ? Theme.red : Theme.textMuted
                        }
                    }

                    // Marks apps kept on the dock, and toggles pinning on click.
                    IconButton {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: 24
                        implicitHeight: 24
                        visible: row.isApp && (row.isPinned || row.selected || rowMouse.containsMouse)
                        icon: "󱂩"
                        iconSize: 12
                        iconColor: Theme.textMuted
                        opacity: row.isPinned ? 1.0 : 0.65
                        onClicked: root.toggleDockPin(row.modelData)
                    }

                    // Pin and delete actions on clipboard rows.
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        visible: row.modelData.kind === "clip"
                        spacing: 2

                        IconButton {
                            implicitWidth: 24
                            implicitHeight: 24
                            visible: row.modelData.pinned === true
                                || row.selected || rowMouse.containsMouse
                            icon: "󰐃"
                            iconSize: 12
                            iconColor: row.modelData.pinned === true
                                ? Theme.accent : Theme.textMuted
                            onClicked: ClipboardService.pin(row.modelData.id)
                        }

                        IconButton {
                            implicitWidth: 24
                            implicitHeight: 24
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
                            implicitWidth: 24
                            implicitHeight: 24
                            icon: "󰀄"
                            iconSize: 12
                            iconColor: Theme.textMuted
                            onClicked: {
                                PassService.copyUsername(row.modelData.passName ?? row.modelData.id)
                                root.closed()
                            }
                        }

                        IconButton {
                            implicitWidth: 24
                            implicitHeight: 24
                            icon: "󰢁"
                            iconSize: 12
                            iconColor: Theme.textMuted
                            onClicked: {
                                PassService.copyOtp(row.modelData.passName ?? row.modelData.id)
                                root.closed()
                            }
                        }

                        IconButton {
                            implicitWidth: 24
                            implicitHeight: 24
                            icon: "󰏫"
                            iconSize: 12
                            iconColor: Theme.textMuted
                            onClicked: {
                                PassService.editInTerminal(row.modelData.passName ?? row.modelData.id)
                                root.closed()
                            }
                        }

                        IconButton {
                            implicitWidth: 24
                            implicitHeight: 24
                            icon: "󰆴"
                            iconSize: 12
                            active: row.isDeleteArmed
                            iconColor: row.isDeleteArmed ? Theme.accentText : Theme.textMuted
                            onClicked: root.requestDeletePass(row.modelData.passName ?? row.modelData.id)
                        }
                    }

                    // A mode row shows its sigil as a keycap, so it also teaches
                    // the shortcut. The box gives every character the same size
                    // and centre; bare, `'` is a thin stroke at the top of its
                    // line.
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

        // The phone book's A–Z, with the letter of the lit row large in
        // the accent. A press jumps to the first application under it.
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
}
