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

    // Mode strip expansion when `SettingsService.launcherAllModes` is off.
    property bool stripExpanded: false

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

    readonly property var selectedEntry: root.results.length > 0
        && root.view.currentIndex >= 0
        && root.view.currentIndex < root.results.length
        ? root.results[root.view.currentIndex] : null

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

    function fileExtension(name: string): string {
        const text = String(name ?? "")
        const dot = text.lastIndexOf(".")
        if (dot <= 0 || dot === text.length - 1)
            return ""
        return text.slice(dot + 1).toUpperCase()
    }

    function commandPreview(entry: var): string {
        if (!entry)
            return ""
        if (entry.id === "open" || entry.id === "web")
            return entry.argv && entry.argv.length > 1 ? String(entry.argv[1]) : (entry.subtitle ?? "")
        if (entry.id === "run" || entry.id === "terminal")
            return entry.argv && entry.argv.length > 0
                ? String(entry.argv[entry.argv.length - 1]) : (entry.subtitle ?? "")
        return entry.argv ? entry.argv.join(" ") : (entry.subtitle ?? "")
    }

    function calcBaseText(value: var, radix: int, prefix: string): string {
        if (typeof value !== "number" || !Number.isSafeInteger(value))
            return ""
        const abs = Math.abs(value)
        if (radix === 2 && abs > 0xffffffff)
            return ""
        if (radix === 16 && abs > 0xffffffffffff)
            return ""
        return `${value < 0 ? "-" : ""}${prefix}${abs.toString(radix)}`
    }

    function timerFinishText(ms: real): string {
        if (!ms || ms <= 0)
            return ""
        const end = new Date(Date.now() + ms)
        return Qt.formatTime(end, SettingsService.clockFormat)
    }

    function hintForMode(): string {
        switch (root.mode.id) {
        case "pass":
            return Tr.t("Enter copy  ·  Shift+Enter user  ·  Ctrl+O OTP  ·  Ctrl+E edit  ·  Ctrl+N new  ·  Ctrl+P preview")
        case "clipboard":
            return Tr.t("Enter copy  ·  Alt+Enter plain  ·  Ctrl+P pin  ·  Shift+Del delete  ·  Shift+Clear wipe all")
        case "calculate":
            return Tr.t("Enter copy result  ·  Supports +, −, *, /, ^, %, sqrt(), 0xff  ·  Ctrl+P preview")
        case "files":
            return Tr.t("Enter open file  ·  Shift+Enter open folder  ·  Ctrl+P preview  ·  Tab mode")
        case "windows":
            return Tr.t("Enter focus window  ·  Ctrl+P preview  ·  Tab switch mode  ·  Esc close")
        case "timer":
            return Tr.t("Enter start countdown (25m, 90s, 1h30m)  ·  Ctrl+P preview  ·  Tab mode")
        case "emoji":
            return Tr.t("Enter copy  ·  Arrows navigate  ·  Tab group  ·  Ctrl+P preview  ·  Ctrl+Tab mode")
        case "desk":
            return Tr.t("Enter open panel or run action  ·  Ctrl+P preview  ·  Tab switch mode")
        default:
            return Tr.t("Enter launch  ·  Ctrl+D pin  ·  Ctrl+P preview  ·  Tab mode  ·  Esc close")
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
        if (entry.kind === "calculation"
                && (entry.copyable === false || entry.id === "calc-info"))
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

    // ── HERO SEARCH FIELD ───────────────────────────────────────────────────

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: LauncherService.fieldHeight
        Layout.minimumHeight: LauncherService.fieldHeight
        Layout.maximumHeight: LauncherService.fieldHeight

        // Soft focus accent halo around the hero search bar.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: (Theme.isMaterial3 ? Theme.radiusPill : Theme.radiusMedium) + 2
            color: "transparent"
            border.color: Theme.accentGlow
            border.width: 2
            visible: Theme.useAmbientGlow
            opacity: searchField.activeFocus ? 0.85 : 0

            Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
        }

        Rectangle {
            id: searchBox

            anchors.fill: parent
            radius: Theme.isMaterial3 ? Theme.radiusPill : Theme.radiusMedium
            color: Theme.isMaterial3 ? Theme.m3SurfaceContainerHigh : Theme.surfaceIn(QsWindow.window)
            border.color: searchField.activeFocus
                ? Theme.accent : Theme.borderIn(QsWindow.window)
            border.width: searchField.activeFocus
                ? Math.max(1, Theme.borderWidth) : Theme.borderWidth

            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: searchBox.border.width
                visible: Theme.useSpecularChrome
                radius: Math.max(0, searchBox.radius - searchBox.border.width)

                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.surfaceGradientTop }
                    GradientStop { position: 1.0; color: Theme.surfaceGradientBottom }
                }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: searchBox.border.width
                anchors.leftMargin: Math.max(10, Math.min(searchBox.radius * 0.75, 24))
                anchors.rightMargin: Math.max(10, Math.min(searchBox.radius * 0.75, 24))
                height: 1
                visible: Theme.useSpecularChrome
                color: Theme.specularLine
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 8
                spacing: 10

                // Crisp mode badge chip.
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    visible: !SettingsService.launcherCompact || root.mode.id !== "apps"
                    implicitHeight: SettingsService.launcherCompact ? 22 : 28
                    implicitWidth: modeBadgeRow.implicitWidth + (root.mode.id === "apps" ? 14 : 18)
                    radius: Theme.radiusSmall
                    color: SettingsService.launcherCompact
                        ? Theme.surfaceHoverIn(QsWindow.window) : Theme.accentWash
                    border.color: SettingsService.launcherCompact
                        ? Theme.borderIn(QsWindow.window) : Qt.alpha(Theme.accent, 0.35)
                    border.width: SettingsService.launcherCompact ? 0 : 1

                    Row {
                        id: modeBadgeRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.mode.icon
                            font.family: Theme.fontMono
                            font.pixelSize: Math.round(15 * Theme.iconScale)
                            color: SettingsService.launcherCompact ? Theme.textMuted : Theme.accent

                            Behavior on text { enabled: false }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.mode.id !== "apps"
                            text: root.mode.shortLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            font.weight: Font.DemiBold
                            color: SettingsService.launcherCompact ? Theme.textMuted : Theme.accent
                        }
                    }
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
                            LauncherService.stepMode(1, root.stripExpanded)
                        event.accepted = true
                    }
                    Keys.onBacktabPressed: event => {
                        if (root.emojiMode && !(event.modifiers & Qt.ControlModifier))
                            EmojiService.stepGroup(-1)
                        else
                            LauncherService.stepMode(-1, root.stripExpanded)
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
                        } else if (LauncherService.query !== "") {
                            LauncherService.query = ""
                            searchField.forceActiveFocus()
                            event.accepted = true
                        } else if (root.stripExpanded) {
                            root.stripExpanded = false
                            searchField.forceActiveFocus()
                            event.accepted = true
                        } else {
                            root.closed()
                            event.accepted = true
                        }
                    }
                    Keys.onPressed: event => {
                        if ((event.modifiers & Qt.ControlModifier)
                                && event.key === Qt.Key_P) {
                            if (root.mode.id === "clipboard")
                                root.pinSelected()
                            else
                                SettingsService.set("launcherPreview", !SettingsService.launcherPreview)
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
                            resultList.currentIndex = 0
                            appGridView.currentIndex = 0
                            emojiGrid.currentIndex = 0
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.mode.id === "apps"
                            ? (SettingsService.launcherCompact
                                ? Tr.t("Search apps, math, web, YouTube…")
                                : Tr.t("Search apps, math, files, or commands…"))
                            : root.mode.hint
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
                    visible: !SettingsService.launcherCompact && !root.passCreating && root.results.length > 0 && !root.emojiMode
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
                    visible: !SettingsService.launcherCompact && root.mode.id === "apps" && !root.passCreating
                    implicitWidth: 28
                    implicitHeight: 28
                    icon: root.appGrid ? "󰍜" : "󰀻"
                    iconSize: 13
                    onClicked: {
                        SettingsService.set("launcherLayout", root.appGrid ? "list" : "grid")
                        searchField.forceActiveFocus()
                    }
                }

                // Preview / Live Inspector toggle.
                IconButton {
                    visible: !SettingsService.launcherCompact && !root.passCreating
                    implicitWidth: 28
                    implicitHeight: 28
                    icon: SettingsService.launcherPreview ? "󰈈" : "󰈉"
                    iconSize: 13
                    iconColor: SettingsService.launcherPreview ? Theme.accent : Theme.textMuted
                    active: SettingsService.launcherPreview
                    onClicked: {
                        SettingsService.set("launcherPreview", !SettingsService.launcherPreview)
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
    }

    // ── MODE STRIP ──────────────────────────────────────────────────────────

    RowLayout {
        visible: !SettingsService.launcherCompact
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: LauncherService.modeBarHeight
        Layout.minimumHeight: LauncherService.modeBarHeight
        Layout.maximumHeight: LauncherService.modeBarHeight
        spacing: 5

        Repeater {
            model: LauncherService.visibleModeItems(root.stripExpanded)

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

        Rectangle {
            id: moreModesPill

            visible: !SettingsService.launcherAllModes
            Layout.preferredHeight: LauncherService.modeBarHeight
            Layout.maximumHeight: LauncherService.modeBarHeight
            Layout.preferredWidth: moreModesLabel.implicitWidth + 16
            radius: Theme.radiusPill
            color: root.stripExpanded
                ? Theme.accentWash
                : (moreModesMouse.containsMouse
                    ? Theme.surfaceHoverIn(QsWindow.window) : "transparent")
            border.color: root.stripExpanded || moreModesMouse.containsMouse
                ? Qt.alpha(Theme.accent, 0.55) : Theme.borderIn(QsWindow.window)
            border.width: Theme.borderWidth

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

            MouseArea {
                id: moreModesMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.stripExpanded = !root.stripExpanded
                    searchField.forceActiveFocus()
                }
            }

            Text {
                id: moreModesLabel
                anchors.centerIn: parent
                text: root.stripExpanded ? Tr.t("Less ▴") : Tr.t("More ▾")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: root.stripExpanded ? Font.DemiBold : Font.Normal
                font.letterSpacing: Theme.letterTracking * 0.5
                color: root.stripExpanded || moreModesMouse.containsMouse
                    ? Theme.accent : Theme.textMuted
            }
        }

        Item { Layout.fillWidth: true }
    }

    // ── EMOJI GROUPS ────────────────────────────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: LauncherService.stripHeight
        Layout.minimumHeight: LauncherService.stripHeight
        Layout.maximumHeight: LauncherService.stripHeight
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
        Layout.fillHeight: false
        Layout.preferredHeight: 1
        Layout.minimumHeight: 1
        Layout.maximumHeight: 1
        visible: !SettingsService.launcherCompact
        color: Theme.borderIn(QsWindow.window)
    }

    // ── QUICK-LAUNCH APP SHELF (EMPTY QUERY) ────────────────────────────────

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: LauncherService.shelfHeight
        Layout.minimumHeight: LauncherService.shelfHeight
        Layout.maximumHeight: LauncherService.shelfHeight
        visible: !SettingsService.launcherCompact && !root.passCreating && LauncherService.showsShelf

        ColumnLayout {
            anchors.fill: parent
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 14
                Layout.maximumHeight: 14
                spacing: 8

                Text {
                    text: Tr.t("QUICK LAUNCH")
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.0
                    color: Theme.textMuted
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: Tr.t("Top %1").arg(LauncherService.quickApps.length)
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                    color: Theme.textMuted
                    opacity: 0.75
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 58
                Layout.minimumHeight: 58
                Layout.maximumHeight: 58
                spacing: 8

                Repeater {
                    model: LauncherService.quickApps

                    delegate: Rectangle {
                        id: shelfTile

                        required property var modelData
                        readonly property bool isPinned:
                            LauncherService.favourites.indexOf(shelfTile.modelData.id) >= 0

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.isMaterial3 ? Theme.radiusMedium : Theme.radiusSmall + 2
                        color: shelfMouse.containsMouse
                            ? (Theme.isMaterial3 ? Theme.m3SecondaryContainer : Theme.surfaceHoverIn(QsWindow.window))
                            : (Theme.isMaterial3 ? Theme.m3SurfaceContainer : Theme.surfaceIn(QsWindow.window))
                        border.color: shelfMouse.containsMouse
                            ? Qt.alpha(Theme.accent, 0.55) : Theme.borderIn(QsWindow.window)
                        border.width: Theme.borderWidth

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: shelfTile.border.width
                            visible: Theme.useSpecularChrome
                            radius: Math.max(0, shelfTile.radius - shelfTile.border.width)

                            gradient: Gradient {
                                GradientStop {
                                    position: 0.0
                                    color: shelfMouse.containsMouse ? Theme.accentWash : Theme.cardWashTop
                                }
                                GradientStop { position: 1.0; color: Theme.cardWashBottom }
                            }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.topMargin: shelfTile.border.width
                            anchors.leftMargin: Math.max(8, Math.min(shelfTile.radius * 0.7, 16))
                            anchors.rightMargin: Math.max(8, Math.min(shelfTile.radius * 0.7, 16))
                            height: 1
                            visible: Theme.useSpecularChrome
                            color: shelfMouse.containsMouse ? Qt.alpha(Theme.accent, 0.45) : Theme.specularLine
                        }

                        MouseArea {
                            id: shelfMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.run(shelfTile.modelData)
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 5
                            width: 5
                            height: 5
                            radius: 2.5
                            visible: shelfTile.isPinned
                            color: Theme.accent
                        }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 8
                            spacing: 3

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 26
                                height: 26

                                readonly property string iconSource: shelfTile.modelData.icon
                                    ? Theme.appIconFor(shelfTile.modelData.icon, shelfTile.modelData.id) : ""

                                Image {
                                    id: shelfIcon
                                    anchors.fill: parent
                                    source: parent.iconSource
                                    visible: parent.iconSource !== "" && status === Image.Ready
                                    sourceSize.width: 56
                                    sourceSize.height: 56
                                    asynchronous: true
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    visible: !shelfIcon.visible
                                    radius: Theme.radiusSmall
                                    color: Theme.accentWash
                                    border.color: Qt.alpha(Theme.accent, 0.3)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: IconService.glyph("mode.apps", "󰀻")
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.round(13 * Theme.iconScale)
                                        color: Theme.accent
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                text: shelfTile.modelData.name
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.max(9, Theme.fontSizeLabel)
                                color: shelfMouse.containsMouse ? Theme.text : Theme.textMuted
                            }
                        }
                    }
                }
            }
        }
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

    // ── SPLIT-PANE RESULTS + LIVE INSPECTOR ─────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 220
        visible: !root.passCreating
        spacing: LauncherService.paneSpacing

        // Left pane: empty state, emoji grid, app grid, or result list.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 260

            // Empty state.
            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 8
                visible: root.results.length === 0 && LauncherService.query !== ""
                wrapMode: Text.WordWrap
                text: LauncherService.emptyText(root.mode.id, LauncherService.query)
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.letterSpacing: Theme.letterTracking * 0.5
                color: Theme.textMuted
            }

            // Emoji grid.
            GridView {
                id: emojiGrid

                anchors.fill: parent
                visible: root.emojiMode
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

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: emojiCell.GridView.view.currentIndex = emojiCell.index
                        onClicked: root.run(emojiCell.modelData)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: emojiCell.modelData.glyph ?? ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 28
                    }
                }
            }

            // Apps 4-column grid.
            GridView {
                id: appGridView

                anchors.fill: parent
                visible: root.appGrid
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

            // Result list.
            Item {
                anchors.fill: parent
                visible: !root.grid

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
                        border.color: row.selected && !SettingsService.launcherCompact
                            ? Qt.alpha(Theme.accent, 0.32) : "transparent"
                        border.width: SettingsService.launcherCompact ? 0 : Math.max(1, Theme.borderWidth)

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
                            visible: row.selected && !SettingsService.launcherCompact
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
                            anchors.leftMargin: SettingsService.launcherCompact ? 8 : 14
                            anchors.rightMargin: SettingsService.launcherCompact ? 8 : 12
                            spacing: SettingsService.launcherCompact ? 10 : 12

                            Item {
                                id: badge

                                readonly property bool isApp: row.isApp
                                readonly property string iconSource: badge.isApp && row.modelData.icon
                                    ? Theme.appIconFor(row.modelData.icon, row.modelData.id) : ""
                                readonly property string picture: row.modelData.picture ?? ""
                                readonly property string glyph: row.modelData.glyph ?? ""

                                Layout.preferredWidth: SettingsService.launcherCompact ? 26 : 30
                                Layout.preferredHeight: SettingsService.launcherCompact ? 26 : 30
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
                                Layout.alignment: Qt.AlignVCenter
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
                                    visible: text !== "" && (!SettingsService.launcherCompact || !row.isApp)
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
        }

        // Right pane: Live Inspector Card.
        Rectangle {
            id: inspectorCard

            readonly property var entry: root.selectedEntry
            readonly property string kind: inspectorCard.entry?.kind ?? ""
            readonly property bool isApp: inspectorCard.kind === "app"
            readonly property bool isCalc: inspectorCard.kind === "calculation"
            readonly property bool isClip: inspectorCard.kind === "clip"
            readonly property bool isPass: inspectorCard.kind === "pass"
                || inspectorCard.kind === "pass-create"
                || inspectorCard.kind === "pass-init"
                || inspectorCard.kind === "pass-info"
            readonly property bool isFile: inspectorCard.kind === "file"
            readonly property bool isWindow: inspectorCard.kind === "window"
            readonly property bool isTimer: inspectorCard.kind === "timer"
            readonly property bool isEmoji: inspectorCard.kind === "emoji"
            readonly property bool isCommand: inspectorCard.kind === "command"
            readonly property bool isDeskItem: inspectorCard.kind === "panel"
                || inspectorCard.kind === "mode"
                || inspectorCard.kind === "action"
                || inspectorCard.kind === "session"

            readonly property string appIconSource: {
                const e = inspectorCard.entry
                if (!e)
                    return ""
                if (inspectorCard.isApp && e.icon)
                    return Theme.appIconFor(e.icon, e.id ?? "")
                if (inspectorCard.isWindow && e.windowClass)
                    return Theme.appIconFor(e.windowClass, e.windowClass)
                return ""
            }

            readonly property string calcHex: inspectorCard.isCalc
                ? root.calcBaseText(inspectorCard.entry?.numericValue, 16, "0x") : ""
            readonly property string calcBin: inspectorCard.isCalc
                ? root.calcBaseText(inspectorCard.entry?.numericValue, 2, "0b") : ""
            readonly property string calcOct: inspectorCard.isCalc
                ? root.calcBaseText(inspectorCard.entry?.numericValue, 8, "0o") : ""

            Layout.fillWidth: false
            Layout.preferredWidth: LauncherService.inspectorWidth
            Layout.minimumWidth: LauncherService.inspectorWidth
            Layout.maximumWidth: LauncherService.inspectorWidth
            Layout.fillHeight: true
            clip: true
            visible: SettingsService.launcherPreview
            radius: Theme.radiusLarge
            color: Theme.isMaterial3 ? Theme.m3SurfaceContainer : Theme.surfaceIn(QsWindow.window)
            border.color: Theme.borderIn(QsWindow.window)
            border.width: Theme.borderWidth

            Rectangle {
                anchors.fill: parent
                anchors.margins: inspectorCard.border.width
                visible: Theme.useSpecularChrome
                radius: Math.max(0, inspectorCard.radius - inspectorCard.border.width)

                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.cardWashTop }
                    GradientStop { position: 1.0; color: Theme.cardWashBottom }
                }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: inspectorCard.border.width
                anchors.leftMargin: Math.max(10, Math.min(inspectorCard.radius * 0.75, 22))
                anchors.rightMargin: Math.max(10, Math.min(inspectorCard.radius * 0.75, 22))
                height: 1
                visible: Theme.useSpecularChrome
                color: Theme.specularLine
            }

            Flickable {
                id: inspectorScroll

                anchors.fill: parent
                anchors.margins: 14
                clip: true
                contentWidth: width
                contentHeight: inspectorCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: inspectorCol

                    width: inspectorScroll.width
                    spacing: 10

                    // Empty / no selection state.
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 36
                        visible: !inspectorCard.entry
                        spacing: 10

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 52
                            Layout.preferredHeight: 52
                            radius: Theme.radiusLarge
                            color: Theme.accentWash
                            border.color: Qt.alpha(Theme.accent, 0.35)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.mode.icon
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(22 * Theme.iconScale)
                                color: Theme.accent
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: root.mode.label
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: root.mode.hint
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }
                    }

                    // ── APP INSPECTOR ───────────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isApp
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 52
                                Layout.preferredHeight: 52
                                radius: Theme.radiusMedium
                                color: Theme.surfaceElevated
                                border.color: Qt.alpha(Theme.accent, 0.35)
                                border.width: 1

                                Image {
                                    id: inspAppIcon
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    source: inspectorCard.appIconSource
                                    visible: inspectorCard.appIconSource !== "" && status === Image.Ready
                                    sourceSize.width: 96
                                    sourceSize.height: 96
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !inspAppIcon.visible
                                    text: IconService.glyph("mode.apps", "󰀻")
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.round(22 * Theme.iconScale)
                                    color: Theme.accent
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Text {
                                    Layout.fillWidth: true
                                    text: inspectorCard.entry?.name ?? ""
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.DemiBold
                                    color: Theme.text
                                }

                                InspectorBadge {
                                    text: {
                                        const cats = inspectorCard.entry?.categories
                                        return cats && cats.length > 0 ? cats[0] : Tr.t("Application")
                                    }
                                    tinted: true
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: (inspectorCard.entry?.subtitle ?? "") !== ""
                            text: inspectorCard.entry?.subtitle ?? ""
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            lineHeight: 1.25
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            InspectorBadge {
                                visible: (inspectorCard.entry?.id ?? "") !== ""
                                    && LauncherService.favourites.indexOf(inspectorCard.entry.id) >= 0
                                text: Tr.t("Pinned to dock")
                                tinted: true
                            }

                            InspectorBadge {
                                visible: inspectorCard.entry?.terminal === true
                                text: Tr.t("Terminal")
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: appIdLabel.implicitHeight + 14
                            radius: Theme.radiusSmall
                            color: Theme.island
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: 1

                            Text {
                                id: appIdLabel
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 8
                                text: inspectorCard.entry?.id ?? ""
                                elide: Text.ElideMiddle
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                color: Theme.textMuted
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow { keys: "Enter"; label: Tr.t("Launch app") }
                        InspectorKeyRow {
                            keys: "Ctrl+D"
                            label: (inspectorCard.entry?.id ?? "") !== ""
                                    && LauncherService.favourites.indexOf(inspectorCard.entry.id) >= 0
                                ? Tr.t("Unpin from dock") : Tr.t("Pin to dock")
                        }
                    }

                    // ── CALCULATION INSPECTOR ───────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isCalc
                        spacing: 10

                        InspectorBadge { text: Tr.t("CALCULATOR"); tinted: true }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: calcValCol.implicitHeight + 22
                            radius: Theme.radiusMedium
                            color: Theme.island
                            border.color: Qt.alpha(Theme.green, 0.45)
                            border.width: 1

                            ColumnLayout {
                                id: calcValCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 12
                                spacing: 4

                                Text {
                                    Layout.fillWidth: true
                                    text: inspectorCard.entry?.name ?? ""
                                    wrapMode: Text.WrapAnywhere
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.round(24 * Theme.uiScale)
                                    font.weight: Font.Bold
                                    color: Theme.green
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: inspectorCard.entry?.expression ?? ""
                                    wrapMode: Text.WrapAnywhere
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.textMuted
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: inspectorCard.calcHex !== "" || inspectorCard.calcBin !== ""
                            spacing: 6

                            InspectorBaseRow {
                                visible: inspectorCard.calcHex !== ""
                                tag: "HEX"
                                value: inspectorCard.calcHex
                            }

                            InspectorBaseRow {
                                visible: inspectorCard.calcBin !== ""
                                tag: "BIN"
                                value: inspectorCard.calcBin
                            }

                            InspectorBaseRow {
                                visible: inspectorCard.calcOct !== ""
                                tag: "OCT"
                                value: inspectorCard.calcOct
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow { keys: "Enter"; label: Tr.t("Copy result") }
                    }

                    // ── CLIPBOARD INSPECTOR ─────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isClip
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            InspectorBadge { text: Tr.t("CLIPBOARD"); tinted: true }
                            InspectorBadge {
                                visible: inspectorCard.entry?.pinned === true
                                text: Tr.t("PINNED")
                                tinted: true
                            }
                        }

                        ClippingRectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 118
                            visible: (inspectorCard.entry?.picture ?? "") !== ""
                            radius: Theme.radiusMedium
                            color: Theme.island

                            Image {
                                anchors.fill: parent
                                source: inspectorCard.entry?.picture ?? ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            visible: (inspectorCard.entry?.picture ?? "") === ""
                            implicitHeight: Math.min(126, clipPreviewText.implicitHeight + 20)
                            radius: Theme.radiusMedium
                            color: Theme.island
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: 1
                            clip: true

                            Text {
                                id: clipPreviewText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                text: inspectorCard.entry?.preview || inspectorCard.entry?.name || ""
                                wrapMode: Text.WordWrap
                                elide: Text.ElideRight
                                maximumLineCount: 6
                                lineHeight: 1.28
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.text
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            InspectorBadge {
                                text: ClipboardService.weigh(inspectorCard.entry?.bytes ?? 0)
                            }
                            InspectorBadge {
                                text: ClipboardService.since(inspectorCard.entry?.copied ?? 0)
                            }
                            InspectorBadge {
                                visible: (inspectorCard.entry?.picture ?? "") === ""
                                text: Tr.t("%1 chars").arg(
                                    (inspectorCard.entry?.preview || inspectorCard.entry?.name || "").length)
                            }
                            InspectorBadge {
                                visible: (inspectorCard.entry?.mime ?? "") !== ""
                                text: inspectorCard.entry?.mime ?? ""
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow { keys: "Enter"; label: Tr.t("Copy to clipboard") }
                        InspectorKeyRow {
                            visible: inspectorCard.entry?.kindClip === "text"
                            keys: "Alt+Enter"
                            label: Tr.t("Copy plain text")
                        }
                        InspectorKeyRow {
                            visible: (inspectorCard.entry?.file ?? "") !== ""
                            keys: "Shift+Enter"
                            label: Tr.t("Open image in imv")
                        }
                        InspectorKeyRow { keys: "Ctrl+P"; label: Tr.t("Pin / unpin entry") }
                        InspectorKeyRow { keys: "Shift+Del"; label: Tr.t("Delete entry") }
                    }

                    // ── PASS INSPECTOR (NO PLAINTEXT EVER SHOWN) ────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isPass
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 46
                                Layout.preferredHeight: 46
                                radius: Theme.radiusMedium
                                color: Qt.alpha(Theme.green, 0.14)
                                border.color: Qt.alpha(Theme.green, 0.35)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: inspectorCard.entry?.icon ?? "󰌋"
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.round(20 * Theme.iconScale)
                                    color: Theme.green
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Text {
                                    Layout.fillWidth: true
                                    text: inspectorCard.entry?.name ?? ""
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.DemiBold
                                    color: Theme.text
                                }

                                InspectorBadge {
                                    text: inspectorCard.kind === "pass"
                                        ? Tr.t("GPG Encrypted") : Tr.t("Password Store")
                                    tinted: true
                                }
                            }
                        }

                        // Masked secret placeholder — never exposes plaintext.
                        Rectangle {
                            Layout.fillWidth: true
                            visible: inspectorCard.kind === "pass"
                            implicitHeight: maskedCol.implicitHeight + 18
                            radius: Theme.radiusMedium
                            color: Theme.island
                            border.color: Qt.alpha(Theme.green, 0.35)
                            border.width: 1

                            ColumnLayout {
                                id: maskedCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 10
                                spacing: 4

                                Text {
                                    text: "••••••••••••"
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: Theme.green
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: inspectorCard.entry?.passName ?? inspectorCard.entry?.id ?? ""
                                    elide: Text.ElideMiddle
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                    color: Theme.textMuted
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: inspectorCard.kind !== "pass"
                            text: inspectorCard.entry?.subtitle ?? ""
                            wrapMode: Text.WordWrap
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }

                        Flow {
                            Layout.fillWidth: true
                            visible: inspectorCard.kind === "pass"
                            spacing: 6

                            InspectorBadge {
                                visible: PassService.hasOtp
                                text: "OTP"
                                tinted: true
                            }
                            InspectorBadge {
                                visible: PassService.hasAutotype
                                text: "Autotype"
                            }
                            InspectorBadge {
                                text: Tr.t("Hidden")
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            visible: inspectorCard.kind === "pass"
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow {
                            visible: inspectorCard.kind === "pass"
                            keys: "Enter"
                            label: Tr.t("Copy password (45s)")
                        }
                        InspectorKeyRow {
                            visible: inspectorCard.kind === "pass"
                            keys: "Shift+Enter"
                            label: Tr.t("Copy username")
                        }
                        InspectorKeyRow {
                            visible: inspectorCard.kind === "pass" && PassService.hasOtp
                            keys: "Ctrl+O"
                            label: Tr.t("Copy OTP code")
                        }
                        InspectorKeyRow {
                            visible: inspectorCard.kind === "pass"
                            keys: "Ctrl+E"
                            label: Tr.t("Edit in terminal")
                        }
                    }

                    // ── FILE INSPECTOR ──────────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isFile
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 50
                            Layout.preferredHeight: 50
                            radius: Theme.radiusMedium
                            color: Qt.alpha(Theme.blue, 0.14)
                            border.color: Qt.alpha(Theme.blue, 0.35)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.fileGlyph(inspectorCard.entry?.name ?? "")
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(22 * Theme.iconScale)
                                color: Theme.blue
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: inspectorCard.entry?.name ?? ""
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            InspectorBadge {
                                text: Tr.t("FILE")
                                tinted: true
                            }
                            InspectorBadge {
                                visible: root.fileExtension(inspectorCard.entry?.name ?? "") !== ""
                                text: root.fileExtension(inspectorCard.entry?.name ?? "")
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: filePathText.implicitHeight + 16
                            radius: Theme.radiusSmall
                            color: Theme.island
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: 1

                            Text {
                                id: filePathText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 8
                                text: inspectorCard.entry?.subtitle ?? ""
                                wrapMode: Text.WrapAnywhere
                                maximumLineCount: 3
                                elide: Text.ElideLeft
                                font.family: Theme.fontMono
                                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                color: Theme.textMuted
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow { keys: "Enter"; label: Tr.t("Open file") }
                        InspectorKeyRow { keys: "Shift+Enter"; label: Tr.t("Open folder") }
                    }

                    // ── WINDOW INSPECTOR ────────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isWindow
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 50
                            Layout.preferredHeight: 50
                            radius: Theme.radiusMedium
                            color: Qt.alpha(Theme.blue, 0.14)
                            border.color: Qt.alpha(Theme.blue, 0.35)
                            border.width: 1

                            Image {
                                id: inspWinIcon
                                anchors.fill: parent
                                anchors.margins: 6
                                source: inspectorCard.appIconSource
                                visible: inspectorCard.appIconSource !== "" && status === Image.Ready
                                sourceSize.width: 80
                                sourceSize.height: 80
                                asynchronous: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !inspWinIcon.visible
                                text: "󰖯"
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(22 * Theme.iconScale)
                                color: Theme.blue
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: inspectorCard.entry?.name ?? ""
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            InspectorBadge {
                                visible: (inspectorCard.entry?.workspaceId ?? 0) > 0
                                text: Tr.t("Workspace %1").arg(inspectorCard.entry?.workspaceId ?? 0)
                                tinted: true
                            }
                            InspectorBadge {
                                visible: (inspectorCard.entry?.windowClass ?? "") !== ""
                                text: inspectorCard.entry?.windowClass ?? ""
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow { keys: "Enter"; label: Tr.t("Focus window") }
                    }

                    // ── TIMER INSPECTOR ─────────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isTimer
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 52
                            Layout.preferredHeight: 52
                            radius: Theme.radiusMedium
                            color: Qt.alpha(Theme.blue, 0.14)
                            border.color: Qt.alpha(Theme.blue, 0.35)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰔟"
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(24 * Theme.iconScale)
                                color: Theme.blue
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: LauncherService.spell(inspectorCard.entry?.milliseconds ?? 0)
                            font.family: Theme.fontMono
                            font.pixelSize: Math.round(26 * Theme.uiScale)
                            font.weight: Font.Bold
                            color: Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: inspectorCard.entry?.subtitle ?? ""
                            wrapMode: Text.WordWrap
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }

                        InspectorBadge {
                            visible: (inspectorCard.entry?.milliseconds ?? 0) > 0
                            text: Tr.t("Ends at %1").arg(
                                root.timerFinishText(inspectorCard.entry?.milliseconds ?? 0))
                            tinted: true
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow { keys: "Enter"; label: Tr.t("Start countdown") }
                    }

                    // ── EMOJI INSPECTOR ─────────────────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isEmoji
                        spacing: 10

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 96
                            Layout.preferredHeight: 96
                            radius: Theme.radiusLarge
                            color: Theme.island
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: inspectorCard.entry?.glyph ?? ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 56
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: inspectorCard.entry?.name ?? ""
                            wrapMode: Text.WordWrap
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }

                        Flow {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            InspectorBadge {
                                visible: (inspectorCard.entry?.item?.group ?? "") !== ""
                                text: inspectorCard.entry?.item?.group ?? ""
                                tinted: true
                            }
                            InspectorBadge {
                                text: EmojiService.toneMarks[EmojiService.tone]
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow { keys: "Enter"; label: Tr.t("Copy emoji") }
                    }

                    // ── DESK / PANEL / MODE / ACTION / SESSION INSPECTOR ────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isDeskItem
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 48
                                Layout.preferredHeight: 48
                                radius: Theme.radiusMedium
                                color: Qt.alpha(root.kindColour(inspectorCard.kind), 0.16)
                                border.color: Qt.alpha(root.kindColour(inspectorCard.kind), 0.4)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: inspectorCard.entry?.icon ?? ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.round(20 * Theme.iconScale)
                                    color: root.kindColour(inspectorCard.kind)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Text {
                                    Layout.fillWidth: true
                                    text: inspectorCard.entry?.name ?? ""
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.DemiBold
                                    color: Theme.text
                                }

                                InspectorBadge {
                                    text: inspectorCard.kind.toUpperCase()
                                    tinted: true
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: inspectorCard.entry?.subtitle ?? ""
                            wrapMode: Text.WordWrap
                            lineHeight: 1.25
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }

                        InspectorBadge {
                            visible: (inspectorCard.entry?.sigil ?? "") !== ""
                            text: Tr.t("Sigil %1").arg(inspectorCard.entry?.sigil ?? "")
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow {
                            keys: "Enter"
                            label: inspectorCard.kind === "panel"
                                ? Tr.t("Open panel")
                                : (inspectorCard.kind === "mode"
                                    ? Tr.t("Switch mode") : Tr.t("Run action"))
                        }
                    }

                    // ── COMMAND / WEB / FALLBACK INSPECTOR ──────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: inspectorCard.isCommand
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 46
                                Layout.preferredHeight: 46
                                radius: Theme.radiusMedium
                                color: Theme.accentWash
                                border.color: Qt.alpha(Theme.accent, 0.35)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: inspectorCard.entry?.icon ?? "󰆍"
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.round(19 * Theme.iconScale)
                                    color: Theme.accent
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                InspectorBadge {
                                    text: inspectorCard.entry?.id === "web"
                                        ? Tr.t("WEB SEARCH")
                                        : (inspectorCard.entry?.id === "open"
                                            ? Tr.t("OPEN URL") : Tr.t("SHELL COMMAND"))
                                    tinted: true
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: inspectorCard.entry?.subtitle ?? ""
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.textMuted
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: cmdText.implicitHeight + 18
                            radius: Theme.radiusSmall
                            color: Theme.island
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: 1

                            Text {
                                id: cmdText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 9
                                text: root.commandPreview(inspectorCard.entry)
                                wrapMode: Text.WrapAnywhere
                                maximumLineCount: 4
                                elide: Text.ElideRight
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.text
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.borderIn(QsWindow.window)
                        }

                        InspectorKeyRow {
                            keys: "Enter"
                            label: inspectorCard.entry?.id === "web"
                                ? Tr.t("Search in browser")
                                : (inspectorCard.entry?.id === "open"
                                    ? Tr.t("Open address") : Tr.t("Execute command"))
                        }
                    }
                }
            }
        }
    }

    // ── HINT BAR ────────────────────────────────────────────────────────────

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: 1
        Layout.minimumHeight: 1
        Layout.maximumHeight: 1
        visible: !root.passCreating && LauncherService.showsHintBar
        color: Theme.borderIn(QsWindow.window)
    }

    Text {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: LauncherService.hintBarHeight - 4
        Layout.minimumHeight: LauncherService.hintBarHeight - 4
        Layout.maximumHeight: LauncherService.hintBarHeight - 4
        visible: !root.passCreating && LauncherService.showsHintBar
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.hintForMode()
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeLabel
        font.letterSpacing: Theme.letterTracking * 0.5
        color: Theme.textMuted
    }

    // ── LOCAL INSPECTOR HELPERS ─────────────────────────────────────────────

    component InspectorBadge: Rectangle {
        id: badgeRoot

        property string text: ""
        property bool tinted: false

        implicitWidth: badgeText.implicitWidth + 14
        implicitHeight: 20
        radius: Theme.radiusPill
        color: badgeRoot.tinted ? Theme.accentWash : Theme.surfaceHoverIn(QsWindow.window)
        border.color: badgeRoot.tinted
            ? Qt.alpha(Theme.accent, 0.35) : Theme.borderIn(QsWindow.window)
        border.width: 1

        Text {
            id: badgeText
            anchors.centerIn: parent
            text: badgeRoot.text
            font.family: Theme.fontMono
            font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
            font.weight: badgeRoot.tinted ? Font.DemiBold : Font.Normal
            color: badgeRoot.tinted ? Theme.accent : Theme.textMuted
        }
    }

    component InspectorBaseRow: Rectangle {
        id: baseRow

        property string tag: ""
        property string value: ""

        Layout.fillWidth: true
        implicitHeight: Math.max(28, baseValText.implicitHeight + 12)
        radius: Theme.radiusSmall
        color: Theme.island
        border.color: Theme.borderIn(QsWindow.window)
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8

            Text {
                text: baseRow.tag
                font.family: Theme.fontMono
                font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                font.weight: Font.DemiBold
                color: Theme.accent
            }

            Text {
                id: baseValText
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: baseRow.value
                wrapMode: Text.WrapAnywhere
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeLabel
                color: Theme.text
            }
        }
    }

    component InspectorKeyRow: RowLayout {
        id: keyRow

        property string keys: ""
        property string label: ""

        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: keyCapText.implicitWidth + 12
            implicitHeight: 20
            radius: Theme.radiusSmall - 2
            color: Theme.island
            border.color: Theme.borderIn(QsWindow.window)
            border.width: 1

            Text {
                id: keyCapText
                anchors.centerIn: parent
                text: keyRow.keys
                font.family: Theme.fontMono
                font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                color: Theme.text
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: keyRow.label
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeLabel
            color: Theme.textMuted
        }
    }
}
