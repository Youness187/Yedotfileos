// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   A P P E A R A N C E   S E C T I O N                                    │
// │   appearance · palette, windows, fonts and motion                        │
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

// The wallpaper and its palette, the terminal, type and the shell's motion.
// What Hyprland does to windows is `WindowsSection`.
SettingsSection {
    id: root

    // The visible part; set by `SettingsPanel`.
    property string tab: ""

    signal openSection(string sectionId)
    signal panelRequested(string panel)

    Component.onCompleted: FontService.load()

    // ── THEME PACK IMPORT / EXPORT ──────────────────────────────────────────

    property string pendingPackPayload: ""
    property bool packExportHandled: false
    property bool packImportHandled: false

    readonly property url documents:
        StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
    readonly property bool packBusy: packWriter.running || packReader.running
    readonly property var savedThemePacks:
        Array.from(SettingsService.themePacks ?? [])

    readonly property string writePackPy:
        "import json, os, sys, tempfile\n"
        + "path = sys.argv[1]\n"
        + "tmp = ''\n"
        + "try:\n"
        + "    raw = sys.stdin.readline()\n"
        + "    if not raw:\n"
        + "        raise ValueError('No theme pack payload received')\n"
        + "    data = json.loads(raw)\n"
        + "    parent = os.path.dirname(os.path.abspath(path))\n"
        + "    os.makedirs(parent, exist_ok=True)\n"
        + "    fd, tmp = tempfile.mkstemp(prefix='.yedotfileos-pack-', suffix='.json', dir=parent)\n"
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

    readonly property string readPackPy:
        "import json, sys\n"
        + "try:\n"
        + "    with open(sys.argv[1], encoding='utf-8') as handle:\n"
        + "        doc = json.load(handle)\n"
        + "    print(json.dumps({'ok': True, 'doc': doc}))\n"
        + "except Exception as exc:\n"
        + "    print(json.dumps({'ok': False, 'error': str(exc)}))\n"

    function localPath(url: var): string {
        const text = String(url)
        return text.startsWith("file://") ? decodeURIComponent(text.slice(7)) : text
    }

    function startPackExport(path: string): void {
        if (path === "" || packWriter.running)
            return
        const file = /\.json$/i.test(path) ? path : `${path}.json`
        const name = packNameInput.text.trim()
        root.packExportHandled = false
        root.pendingPackPayload = JSON.stringify(
            ThemeService.exportThemePack(name, "", ""))
        packWriter.stdinEnabled = true
        packWriter.command = ["python3", "-c", root.writePackPy, file]
        packWriter.running = true
    }

    function startPackImport(path: string): void {
        if (path === "" || packReader.running)
            return
        root.packImportHandled = false
        packReader.command = ["python3", "-c", root.readPackPy, path]
        packReader.running = true
    }

    Process {
        id: packWriter
        stdinEnabled: false
        onStarted: {
            if (root.pendingPackPayload !== "") {
                packWriter.write(root.pendingPackPayload + "\n")
                root.pendingPackPayload = ""
                packWriter.stdinEnabled = false
            }
        }
        stdout: StdioCollector {
            id: packWriterOut
            onStreamFinished: {
                root.packExportHandled = true
                let data = null
                try {
                    data = JSON.parse(packWriterOut.text.trim())
                } catch (error) {
                    OsdService.requested("󰀦", Tr.t("Could not export theme pack"), -1)
                    return
                }
                if (data && data.ok) {
                    OsdService.requested("󰈝", Tr.t("Theme pack exported"), -1)
                } else {
                    const msg = data && data.error
                        ? String(data.error) : Tr.t("Could not export theme pack")
                    OsdService.requested("󰀦", msg, -1)
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.pendingPackPayload = ""
            packWriter.stdinEnabled = false
            if (!root.packExportHandled && exitCode !== 0)
                OsdService.requested("󰀦", Tr.t("Could not export theme pack"), -1)
        }
    }

    Process {
        id: packReader
        stdout: StdioCollector {
            id: packReaderOut
            onStreamFinished: {
                root.packImportHandled = true
                let data = null
                try {
                    data = JSON.parse(packReaderOut.text.trim())
                } catch (error) {
                    OsdService.requested("󰀦", Tr.t("Could not read theme pack"), -1)
                    return
                }
                if (!data || !data.ok) {
                    const msg = data && data.error
                        ? String(data.error) : Tr.t("Could not read theme pack")
                    OsdService.requested("󰀦", msg, -1)
                    return
                }
                const res = ThemeService.importThemePack(data.doc, true)
                if (!res || !res.ok) {
                    const err = res && res.error
                        ? String(res.error) : Tr.t("Invalid theme pack")
                    OsdService.requested("󰀦", err, -1)
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (!root.packImportHandled && exitCode !== 0)
                OsdService.requested("󰀦", Tr.t("Could not read theme pack"), -1)
        }
    }

    FileDialog {
        id: packExportDialog
        title: Tr.t("Export theme pack")
        fileMode: FileDialog.SaveFile
        currentFolder: root.documents
        defaultSuffix: "json"
        nameFilters: [Tr.t("Theme packs (*.json)")]
        onAccepted: root.startPackExport(root.localPath(packExportDialog.selectedFile))
    }

    FileDialog {
        id: packImportDialog
        title: Tr.t("Import theme pack")
        fileMode: FileDialog.OpenFile
        currentFolder: root.documents
        nameFilters: [Tr.t("Theme packs (*.json)")]
        onAccepted: root.startPackImport(root.localPath(packImportDialog.selectedFile))
    }

    // ── GALLERY INTERACTIVE STATE ───────────────────────────────────────────

    property string gallerySegment: "two"
    property bool galleryToggleOn: true
    property bool galleryToggleOff: false
    property real gallerySlider: 65
    property bool galleryTileActive: true
    property string galleryText: "yedotfileos v3.0.0"
    property bool galleryIconActive: false

    readonly property var accentChips: [
        { hex: "",        label: Tr.t("Follow palette") },
        { hex: "#0a84ff", label: "#0a84ff" },
        { hex: "#6366f1", label: "#6366f1" },
        { hex: "#a855f7", label: "#a855f7" },
        { hex: "#ec4899", label: "#ec4899" },
        { hex: "#f43f5e", label: "#f43f5e" },
        { hex: "#f97316", label: "#f97316" },
        { hex: "#eab308", label: "#eab308" },
        { hex: "#22c55e", label: "#22c55e" },
        { hex: "#14b8a6", label: "#14b8a6" },
        { hex: "#38bdf8", label: "#38bdf8" },
        { hex: "#ffffff", label: "#ffffff" }
    ]

    readonly property string accentInputText: accentInput.text.trim()
    readonly property var accentInputParsed: {
        const raw = root.accentInputText
        return Theme.accentHexFor(raw.startsWith("#") ? raw : (raw.length === 6 ? `#${raw}` : raw))
    }
    readonly property bool accentInputInvalid: root.accentInputText !== "" && root.accentInputParsed === null
    readonly property color accentPreviewColor: root.accentInputParsed
        ? root.accentInputParsed.accent : Theme.paletteAccent

    function applyAccentDraft(): void {
        const raw = accentInput.text.trim()
        if (raw === "") {
            SettingsService.set("customAccent", "")
            return
        }
        const normalized = raw.startsWith("#") ? raw : (raw.length === 6 ? `#${raw}` : raw)
        const parsed = Theme.accentHexFor(normalized)
        if (parsed) {
            accentInput.text = parsed.accent
            SettingsService.set("customAccent", parsed.accent)
        }
    }

    Connections {
        target: SettingsService
        function onCustomAccentChanged(): void {
            if (!accentInput.activeFocus
                    || accentInput.text.trim().toLowerCase() !== SettingsService.customAccent.toLowerCase())
                accentInput.text = SettingsService.customAccent
        }
    }

    // The names `theme_manager.py` takes in `themeTargets`.
    readonly property var themeApplications: [
        { id: "terminal", label: "kitty" }, { id: "greeting", label: Tr.t("Terminal greeting") },
        { id: "btop", label: "btop" }, { id: "cava", label: "cava" },
        { id: "yazi", label: "yazi" }, { id: "nvim", label: "Neovim" },
        { id: "imv", label: "imv" }, { id: "gtk", label: "GTK" },
        { id: "qt", label: Tr.t("Qt and KDE") }, { id: "nautilus", label: "Nautilus" }
    ]

    function themeTargetOn(id: string): bool {
        const targets = SettingsService.themeTargets
        return SettingsService.shapeOf(targets) !== "list" || targets.indexOf(id) >= 0
    }

    // Null stays for "all", so a program added later is on by default.
    function setThemeTarget(id: string, on: bool): void {
        const kept = root.themeApplications.map(app => app.id)
            .filter(name => name === id ? on : root.themeTargetOn(name))
        SettingsService.set("themeTargets", kept.length === root.themeApplications.length ? null : kept)
    }

    // ── WALLPAPER ───────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "wallpaper"

        SettingGroup {
            title: Tr.t("Theme")
            note: Tr.t("The palette follows the wallpaper, or pick a curated palette below.")
            hint: Tr.t("Open launches the island's appearance panel, where wallpapers and palettes are chosen together.")

            SettingRow {
                label: Tr.t("Theme and wallpaper")
                reading: Tr.t(Theme.activeName)

                PillButton {
                    text: Tr.t("Open")
                    icon: "󰏘"
                    active: true
                    implicitWidth: 92
                    implicitHeight: 30
                    onClicked: root.panelRequested("appearance")
                }
            }

            SettingBlock {
                Flow {
                    id: paletteFlow
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: ThemeService.availableThemes

                        Rectangle {
                            id: paletteTile

                            required property var modelData
                            readonly property bool active:
                                ThemeService.activeId === paletteTile.modelData.id

                            width: Math.max(150, Math.floor((paletteFlow.width - 24) / 4))
                            height: 54
                            radius: Theme.radiusSmall
                            color: paletteTile.active
                                ? Theme.surfaceHoverIn(QsWindow.window)
                                : (paletteMouse.containsMouse
                                    ? Theme.surfaceHoverIn(QsWindow.window)
                                    : Theme.island)
                            border.color: paletteTile.active ? Theme.accent
                                : (paletteMouse.containsMouse
                                    ? Theme.accent : Theme.borderIn(QsWindow.window))
                            border.width: paletteTile.active ? 2 : Theme.borderWidth

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                ColorSwatch {
                                    swatchSize: 10
                                    swatchRadius: 2
                                    colors: paletteTile.modelData.adaptive
                                        ? ThemeService.adaptiveSwatches
                                        : (paletteTile.modelData.swatches ?? [])
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: Tr.t(paletteTile.modelData.name)
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: paletteTile.active ? Font.DemiBold : Font.Normal
                                        font.letterSpacing: Theme.letterTracking * 0.5
                                        color: paletteTile.active ? Theme.accent : Theme.text
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: (paletteTile.modelData.badge ?? "") !== ""
                                        text: Tr.t(paletteTile.modelData.badge ?? "")
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 9
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            MouseArea {
                                id: paletteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ThemeService.setTheme(paletteTile.modelData.id)
                            }
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Custom accent colour")
            note: Tr.t("Override the active palette's accent across the shell and terminal.")
            hint: Tr.t("Pick a swatch or enter a 6-digit hex colour (#RRGGBB). Reset follows the active palette again.")

            SettingBlock {
                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: root.accentChips

                        Rectangle {
                            id: accentChip

                            required property var modelData
                            readonly property bool isFollow: accentChip.modelData.hex === ""
                            readonly property bool selected:
                                SettingsService.customAccent.toLowerCase() === accentChip.modelData.hex

                            width: accentChip.isFollow ? followLabel.implicitWidth + 38 : 28
                            height: 28
                            radius: Theme.radiusPill
                            color: accentChip.isFollow
                                ? (accentChip.selected
                                    ? Theme.surfaceHoverIn(QsWindow.window) : Theme.island)
                                : accentChip.modelData.hex
                            border.color: accentChip.selected ? Theme.accent
                                : (accentChipMouse.containsMouse
                                    ? Theme.text : Theme.borderIn(QsWindow.window))
                            border.width: accentChip.selected ? 2 : 1

                            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                            Row {
                                visible: accentChip.isFollow
                                anchors.centerIn: parent
                                spacing: 6

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 12
                                    height: 12
                                    radius: 6
                                    color: Theme.paletteAccent
                                    border.color: Theme.hairline
                                    border.width: 1
                                }

                                Text {
                                    id: followLabel
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: accentChip.modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: accentChip.selected ? Font.DemiBold : Font.Normal
                                    color: accentChip.selected ? Theme.accent : Theme.text
                                }
                            }

                            MouseArea {
                                id: accentChipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.set("customAccent", accentChip.modelData.hex)
                                    accentInput.text = accentChip.modelData.hex
                                }
                            }
                        }
                    }
                }
            }

            SettingRow {
                label: Tr.t("Hex override")
                alarm: root.accentInputInvalid
                reading: root.accentInputInvalid
                    ? Tr.t("Use #RRGGBB format")
                    : (SettingsService.customAccent !== ""
                        ? SettingsService.customAccent.toUpperCase()
                        : Tr.t("Following palette"))

                RowLayout {
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        radius: 11
                        color: root.accentPreviewColor
                        border.color: Theme.borderIn(QsWindow.window)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                    }

                    Rectangle {
                        implicitWidth: 96
                        implicitHeight: 28
                        radius: Theme.radiusSmall
                        color: Theme.island
                        border.color: root.accentInputInvalid ? Theme.indicatorBad
                            : (accentInput.activeFocus ? Theme.accent : Theme.borderIn(QsWindow.window))
                        border.width: 1

                        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                        TextInput {
                            id: accentInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.text
                            selectByMouse: true
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            clip: true
                            text: SettingsService.customAccent

                            onTextEdited: {
                                const parsed = Theme.accentHexFor(accentInput.text.trim())
                                if (parsed)
                                    SettingsService.set("customAccent", parsed.accent)
                            }

                            onAccepted: root.applyAccentDraft()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: accentInput.text === ""
                                text: "#0a84ff"
                                font: accentInput.font
                                color: Theme.textMuted
                            }
                        }
                    }

                    PillButton {
                        text: Tr.t("Apply")
                        implicitHeight: 28
                        enabled: root.accentInputParsed !== null
                            && root.accentInputParsed.accent !== SettingsService.customAccent.toLowerCase()
                        onClicked: root.applyAccentDraft()
                    }

                    PillButton {
                        text: Tr.t("Reset")
                        icon: "󰜉"
                        implicitHeight: 28
                        enabled: SettingsService.customAccent !== ""
                        onClicked: {
                            accentInput.text = ""
                            SettingsService.set("customAccent", "")
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Auto-rotate")
            note: Tr.t("Cycles through your wallpapers on a schedule.")

            SettingRow {
                label: Tr.t("Interval")

                SegmentedControl {
                    options: [
                        { id: "0",    label: Tr.t("Off") },
                        { id: "15",   label: "15m" },
                        { id: "30",   label: "30m" },
                        { id: "60",   label: "1h" },
                        { id: "180",  label: "3h" },
                        { id: "1440", label: Tr.t("Daily") }
                    ]
                    current: String(SettingsService.wallpaperRotateMinutes || 0)
                    onSelected: id => SettingsService.set("wallpaperRotateMinutes", Number(id))
                }
            }

            SettingRow {
                label: Tr.t("Favourites only")
                locked: SettingsService.wallpaperRotateMinutes === 0
                reason: Tr.t("Turn on auto-rotate first")

                ToggleSwitch {
                    checked: SettingsService.wallpaperRotateFavourites
                    onToggled: checked => SettingsService.set("wallpaperRotateFavourites", checked)
                }
            }

            SettingRow {
                label: Tr.t("Collection")
                reading: Tr.t("%1 wallpapers · %2 favourites")
                    .arg(WallpaperService.wallpapers.length)
                    .arg(WallpaperService.favourites.length)

                PillButton {
                    text: WallpaperService.scanning ? Tr.t("Scanning…") : Tr.t("Rescan")
                    icon: "󰑐"
                    enabled: !WallpaperService.scanning
                    implicitHeight: 30
                    onClicked: WallpaperService.scan()
                }
            }

            SettingRow {
                label: Tr.t("Advance now")
                reading: Tr.t("Pick another wallpaper immediately")

                PillButton {
                    text: Tr.t("Next now")
                    icon: "󰒝"
                    enabled: WallpaperService.wallpapers.length > 1
                    implicitHeight: 30
                    onClicked: WallpaperService.rotateNow()
                }
            }
        }

        // Portable theme pack bundles (.json).
        SettingGroup {
            title: Tr.t("Theme packs")
            note: Tr.t("Export your active design system, palette and layout as a shareable v2 JSON pack, or import one.")
            hint: Tr.t("Imported packs are validated before saving and applied right away. Saved packs remain available to reapply or remove.")

            SettingRow {
                label: Tr.t("Pack name")
                reading: Tr.t("Optional name used when exporting")

                RowLayout {
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 170
                        Layout.preferredHeight: 30
                        radius: Theme.radiusSmall
                        color: Theme.island
                        border.color: packNameInput.activeFocus
                            ? Theme.accent : Theme.borderIn(QsWindow.window)
                        border.width: 1

                        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                        TextInput {
                            id: packNameInput
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.text
                            selectByMouse: true
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            clip: true

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: packNameInput.text === ""
                                text: Tr.t(Theme.activeName)
                                font: packNameInput.font
                                color: Theme.textMuted
                            }
                        }
                    }

                    PillButton {
                        text: Tr.t("Export pack…")
                        icon: "󰈝"
                        enabled: !root.packBusy
                        implicitHeight: 30
                        onClicked: packExportDialog.open()
                    }

                    PillButton {
                        text: Tr.t("Import pack…")
                        icon: "󰋺"
                        active: true
                        enabled: !root.packBusy
                        implicitHeight: 30
                        onClicked: packImportDialog.open()
                    }
                }
            }

            SettingRow {
                visible: root.savedThemePacks.length === 0
                label: Tr.t("No saved packs")
                reading: Tr.t("Import a .json theme pack to keep it here")
            }

            Repeater {
                model: root.savedThemePacks

                SettingRow {
                    id: packRow

                    required property var modelData

                    label: String(packRow.modelData.name || packRow.modelData.id)
                    reading: [
                        packRow.modelData.author || "",
                        packRow.modelData.designSystem || "",
                        packRow.modelData.palette || "",
                        packRow.modelData.shellMood || ""
                    ].filter(part => part !== "").join(" · ")

                    RowLayout {
                        spacing: 6

                        PillButton {
                            text: Tr.t("Apply")
                            active: true
                            implicitHeight: 26
                            onClicked: ThemeService.applyThemePack(String(packRow.modelData.id))
                        }

                        PillButton {
                            text: Tr.t("Remove")
                            icon: "󰅖"
                            implicitHeight: 26
                            onClicked: ThemeService.removeThemePack(String(packRow.modelData.id))
                        }
                    }
                }
            }
        }

        // Each tile loops its awww transition in miniature.
        SettingGroup {
            title: Tr.t("Transition")
            note: Tr.t("How the next wallpaper arrives over the last one.")
            hint: Tr.t("Random picks one of the effects above each time a wallpaper is applied.")

            SettingTiles {
                label: Tr.t("Effect")

                Repeater {
                    model: WallpaperService.transitions

                    PreviewTile {
                        id: transitionTile

                        required property var modelData

                        stageHeight: 52
                        caption: Tr.t(transitionTile.modelData.label)
                        selected: SettingsService.wallpaperTransition === transitionTile.modelData.id
                        onPicked: SettingsService.set("wallpaperTransition", transitionTile.modelData.id)

                        WallpaperTransitionPreview {
                            anchors.centerIn: parent
                            effect: transitionTile.modelData.id
                        }
                    }
                }
            }
        }

        // What `theme_manager.py` writes when the palette changes. Left on,
        // each program gets a theme file in its own config folder.
        SettingGroup {
            title: Tr.t("Applications")
            note: Tr.t("The programs the palette is written to.")
            hint: Tr.t("Each program on this list gets a theme file in its own config folder when the palette changes. Turn one off to leave its files alone.")

            Repeater {
                model: root.themeApplications

                SettingRow {
                    id: applicationRow

                    required property var modelData

                    label: applicationRow.modelData.label

                    ToggleSwitch {
                        checked: root.themeTargetOn(applicationRow.modelData.id)
                        onToggled: checked => root.setThemeTarget(applicationRow.modelData.id, checked)
                    }
                }
            }
        }
    }

    function moodBase(id: string): color {
        if (id === "aurora") return Qt.tint("#0a0d16", Qt.alpha(Theme.accent, 0.14))
        if (id === "frosted") return "#111622"
        if (id === "obsidian") return "#050507"
        return "#0b0d13"
    }

    function moodSurface(id: string): color {
        if (id === "aurora") return Qt.tint("#131826", Qt.alpha(Theme.accent, 0.12))
        if (id === "frosted") return "#1d2434"
        if (id === "obsidian") return "#111115"
        return "#161b28"
    }

    function moodRim(id: string): color {
        if (id === "aurora") return Qt.alpha(Theme.accent, 0.45)
        if (id === "frosted") return Qt.rgba(1, 1, 1, 0.28)
        if (id === "obsidian") return "#282933"
        return Qt.rgba(1, 1, 1, 0.16)
    }

    // ── UI & BORDERS ────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "style"

        SettingGroup {
            title: Tr.t("Design language")
            note: Tr.t("Full OS design languages — geometry, controls, palette and optional layout — are chosen in Studio.")

            SettingRow {
                label: {
                    const current = ThemeService.designSystemOf(SettingsService.designSystem)
                    return current ? Tr.t(current.name) : Tr.t("Spatial OS")
                }
                reading: {
                    const current = ThemeService.designSystemOf(SettingsService.designSystem)
                    const badge = current ? Tr.t(current.badge) : Tr.t("Studio")
                    return `${badge} · ${Tr.t("Managed in Studio")}`
                }

                RowLayout {
                    spacing: 8

                    PillButton {
                        text: Tr.t("Apply layout")
                        icon: "󰕰"
                        implicitHeight: 28
                        onClicked: ThemeService.applyDesignSystem(SettingsService.designSystem, true)
                    }

                    PillButton {
                        text: Tr.t("Change in Studio")
                        icon: "󰋜"
                        active: true
                        implicitHeight: 28
                        onClicked: root.openSection("home")
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Surface atmosphere")
            note: Tr.t("Tunes ambient surface tone, specular edge intensity and elevation feel without changing your design language or palette.")
            hint: SettingsService.gameMode
                ? Tr.t("Game mode forces Obsidian atmosphere while active. Turn off game mode in the Session menu to switch.")
                : ""

            SettingBlock {
                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    columnSpacing: 10
                    rowSpacing: 10
                    opacity: SettingsService.gameMode ? 0.55 : 1

                    Repeater {
                        model: SettingsService.shellMoods

                        delegate: Rectangle {
                            id: moodCard

                            required property var modelData
                            readonly property bool active:
                                SettingsService.shellMood === moodCard.modelData.id

                            Layout.fillWidth: true
                            implicitHeight: moodCol.implicitHeight + 20
                            radius: Theme.radiusMedium
                            color: moodCard.active
                                ? Theme.surfaceElevated : Theme.island
                            border.color: moodCard.active
                                ? Theme.accent
                                : (moodMouse.containsMouse && !SettingsService.gameMode
                                    ? Qt.alpha(Theme.accent, 0.55) : Theme.borderIn(QsWindow.window))
                            border.width: moodCard.active ? 2 : Theme.borderWidth

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: moodCard.border.width
                                radius: Math.max(0, moodCard.radius - moodCard.border.width)
                                visible: moodCard.active

                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Theme.accentWash }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            MouseArea {
                                id: moodMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !SettingsService.gameMode
                                cursorShape: SettingsService.gameMode
                                    ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: SettingsService.set("shellMood", moodCard.modelData.id)
                            }

                            ColumnLayout {
                                id: moodCol

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 10
                                spacing: 8

                                // Miniature preview swatch representing this mood's surface feel.
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 46
                                    radius: Theme.radiusSmall
                                    color: root.moodBase(moodCard.modelData.id)
                                    border.color: root.moodRim(moodCard.modelData.id)
                                    border.width: 1

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.topMargin: 1
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        height: 1
                                        color: moodCard.modelData.id === "frosted"
                                            ? Qt.rgba(1, 1, 1, 0.34)
                                            : (moodCard.modelData.id === "aurora"
                                                ? Qt.alpha(Theme.accent, 0.45)
                                                : (moodCard.modelData.id === "obsidian"
                                                    ? Qt.rgba(1, 1, 1, 0.09)
                                                    : Qt.rgba(1, 1, 1, 0.18)))
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 7
                                        height: 20
                                        radius: 5
                                        color: root.moodSurface(moodCard.modelData.id)
                                        border.color: root.moodRim(moodCard.modelData.id)
                                        border.width: 1

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.leftMargin: 7
                                            width: 18
                                            height: 5
                                            radius: 2.5
                                            color: Theme.accent
                                        }

                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.rightMargin: 7
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: moodCard.active
                                                ? Theme.accent : Qt.rgba(1, 1, 1, 0.25)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        Layout.fillWidth: true
                                        text: Tr.t(moodCard.modelData.label)
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.DemiBold
                                        color: moodCard.active ? Theme.accent : Theme.text
                                    }

                                    Rectangle {
                                        visible: moodCard.active
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        radius: 8
                                        color: Theme.accent

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰄬"
                                            font.family: Theme.fontMono
                                            font.pixelSize: 9
                                            color: Theme.accentText
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: Tr.t(moodCard.modelData.note)
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    lineHeight: 1.2
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Preview")
            note: Tr.t("Live sample reflecting corners, borders, spacing density and letter tracking.")

            SettingBlock {
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: previewCol.implicitHeight + Theme.padMedium * 2
                    radius: Theme.radiusLarge
                    color: Theme.island
                    border.color: Theme.borderIn(QsWindow.window)
                    border.width: Theme.borderWidth

                    ColumnLayout {
                        id: previewCol
                        anchors.fill: parent
                        anchors.margins: Theme.padMedium
                        spacing: Math.round(8 * Theme.density)

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(48 * Theme.density)
                            radius: Theme.radiusMedium
                            color: Theme.surfaceHoverIn(QsWindow.window)
                            border.color: Theme.borderStyle === "accent"
                                ? Qt.alpha(Theme.accent, 0.55) : Theme.borderIn(QsWindow.window)
                            border.width: Theme.borderWidth

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 3
                                height: parent.height - 16
                                radius: 2
                                color: Theme.accent
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 12
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    radius: Theme.radiusSmall
                                    color: Qt.alpha(Theme.accent, 0.16)
                                    border.color: Qt.alpha(Theme.accent, 0.4)
                                    border.width: Theme.borderWidth

                                    Text {
                                        anchors.centerIn: parent
                                        text: IconService.glyph("nav.appearance", "󰏘")
                                        font.family: Theme.fontMono
                                        font.pixelSize: Math.round(14 * Theme.iconScale)
                                        color: Theme.accent
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Theme.textGap

                                    Text {
                                        text: Tr.t("Cohesive surface")
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeRegular
                                        font.weight: Font.DemiBold
                                        font.letterSpacing: Theme.letterTracking
                                        color: Theme.text
                                    }

                                    Text {
                                        text: Tr.t("%1 · %2 borders · %3 px tracking")
                                            .arg(SettingsService.uiDensity)
                                            .arg(SettingsService.uiBorderStyle)
                                            .arg((Theme.letterTracking).toFixed(1))
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeLabel
                                        font.letterSpacing: Theme.letterTracking * 0.5
                                        color: Theme.textMuted
                                    }
                                }

                                PillButton {
                                    text: Tr.t("Accent")
                                    active: true
                                    implicitHeight: 26
                                }
                            }
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Borders")
            note: Tr.t("Controls outline weight and tint across cards, menus, rows and inputs.")

            SettingRow {
                label: Tr.t("Border width")
                locked: SettingsService.gameMode
                reason: Tr.t("Turn off game mode first")

                SegmentedControl {
                    options: [
                        { id: "0", label: Tr.t("None") },
                        { id: "1", label: Tr.t("Hairline") },
                        { id: "2", label: Tr.t("Crisp") }
                    ]
                    current: String(SettingsService.uiBorderWidth ?? 1)
                    onSelected: id => SettingsService.set("uiBorderWidth", Number(id))
                }
            }

            SettingRow {
                label: Tr.t("Border style")
                locked: SettingsService.gameMode
                reason: Tr.t("Turn off game mode first")

                SegmentedControl {
                    options: SettingsService.uiBorderStyles.map(entry => ({
                        id: entry.id,
                        label: Tr.t(entry.label)
                    }))
                    current: SettingsService.uiBorderStyle
                    onSelected: id => SettingsService.set("uiBorderStyle", id)
                }
            }
        }

        SettingGroup {
            title: Tr.t("Corners")
            note: Tr.t("Corner roundness for capsules, cards, widgets and the dock.")

            SettingRow {
                label: Tr.t("Shell roundness")

                SegmentedControl {
                    options: SettingsService.uiRadii.map(entry => ({
                        id: entry.id,
                        label: Tr.t(entry.label)
                    }))
                    current: SettingsService.uiRadius
                    onSelected: id => SettingsService.set("uiRadius", id)
                }
            }
        }

        SettingGroup {
            title: Tr.t("Spacing & typography")
            note: Tr.t("Adjusts breathing room inside cards and letter spacing across labels.")

            SettingRow {
                label: Tr.t("UI density")

                SegmentedControl {
                    options: SettingsService.uiDensities.map(entry => ({
                        id: entry.id,
                        label: Tr.t(entry.label)
                    }))
                    current: SettingsService.uiDensity
                    onSelected: id => SettingsService.set("uiDensity", id)
                }
            }

            SettingSlider {
                label: Tr.t("Letter spacing")
                value: SettingsService.textTracking
                from: 0
                to: 10
                stepSize: 1
                reading: `${(SettingsService.textTracking / 10).toFixed(1)} px`
                onMoved: value => SettingsService.set("textTracking", Math.round(value))
            }
        }
    }

    // ── TERMINAL ────────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "terminal"

        SettingGroup {
            title: Tr.t("Look")
            note: Tr.t("What kitty's window is made of.")
            hint: Tr.t("Classic is solid black, Glass the accent-tinted ground over a blur of the wallpaper, and Liquid a clear frosted pane. Its typeface is the monospace one, under Type.")

            GroundRow {
                key: "terminalGround"
            }
        }

        // The tiles play the generated greeting scenes in the current palette.
        SettingGroup {
            title: Tr.t("Greeting")
            note: Tr.t("The animation shown beside fastfetch when you run fa.")
            hint: Tr.t("Four pixel-art scenes, redrawn in the current palette whenever it changes. Random picks a new one on every run, and fa with a scene name (fa koi) plays that one.")

            SettingTiles {
                label: Tr.t("Scene")

                Repeater {
                    model: ThemeService.greetings

                    PreviewTile {
                        id: greetingTile

                        required property var modelData

                        stageHeight: 124
                        caption: Tr.t(greetingTile.modelData.label)
                        selected: SettingsService.greeting === greetingTile.modelData.id
                        onPicked: SettingsService.set("greeting", greetingTile.modelData.id)

                        GreetingPreview {
                            anchors.centerIn: parent
                            scene: greetingTile.modelData.id
                            version: ThemeService.greetingStamp
                        }
                    }
                }
            }
        }
    }

    // ── TYPE ────────────────────────────────────────────────────────────────
    //
    // Families come from fontconfig: Qt silently substitutes a family that is
    // not installed, so a typed name could look applied when it is not.

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "type"

        SettingGroup {
            title: Tr.t("Scale")
            note: Tr.t("Adjusts interface text size across the shell.")

            SettingSlider {
                label: Tr.t("Text size")
                value: SettingsService.uiScale
                from: 85
                to: 130
                stepSize: 5
                unit: "%"
                reading: `${SettingsService.uiScale}%`
                onMoved: value => SettingsService.set(
                    "uiScale", Math.round(value / 5) * 5)
            }
        }

        SettingGroup {
            title: Tr.t("Interface")
            note: Tr.t("Everything Quickshell draws.")

            SettingBlock {
                padding: 6

                FontPicker {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    families: FontService.sans
                    current: SettingsService.fontFamily
                    sample: Tr.t("The quick brown fox 0123")
                    onPicked: family => SettingsService.set("fontFamily", family)
                }
            }
        }

        SettingGroup {
            title: Tr.t("Monospace")
            note: Tr.t("The bar's glyphs and readings, and the terminal.")
            hint: Tr.t("kitty is given the same family, so the terminal and the shell always match. It must be a Nerd Font, or the bar's icons show as empty boxes.")

            SettingBlock {
                padding: 6

                FontPicker {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    families: FontService.mono
                    current: SettingsService.fontMono
                    sample: "il1 O0 {} => 0123"
                    warning: Tr.t("Icons need a Nerd Font patched family.")
                    onPicked: family => SettingsService.set("fontMono", family)
                }
            }
        }
    }

    // ── MOTION ──────────────────────────────────────────────────────────────
    //
    // The shell's own pace; the windows' animation is Hyprland's, on the
    // Windows page, and neither can use the other's curves.

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "motion"

        SettingGroup {
            title: Tr.t("The shell")
            note: Tr.t("The island, its panels, the chips — everything Qt draws.")

            // Named only when no preset matches, since the chosen tile
            // already says which it is.
            SettingTiles {
                label: Tr.t("Pace")
                reading: Theme.motionPresets.some(
                    row => row.scale === SettingsService.motionScale
                        && row.curve === SettingsService.motionCurve) ? "" : Tr.t("Custom")

                Repeater {
                    model: Theme.motionPresets

                    PreviewTile {
                        id: shellTile

                        required property var modelData

                        stageHeight: 52
                        caption: Tr.t(shellTile.modelData.label)
                        selected: SettingsService.motionScale === shellTile.modelData.scale
                            && SettingsService.motionCurve === shellTile.modelData.curve
                        onPicked: {
                            SettingsService.set("motionScale", shellTile.modelData.scale)
                            SettingsService.set("motionCurve", shellTile.modelData.curve)
                        }

                        IslandMotionPreview {
                            anchors.centerIn: parent
                            preset: shellTile.modelData
                        }
                    }
                }
            }

            SettingSlider {
                label: Tr.t("Animation speed")
                value: SettingsService.motionScale
                from: 0
                to: 200
                stepSize: 10
                unit: "%"
                reading: SettingsService.motionScale === 0
                    ? Tr.t("Off") : `${SettingsService.motionScale}%`
                locked: SettingsService.gameMode
                reason: Tr.t("Turn off game mode first")
                onMoved: value => SettingsService.set(
                    "motionScale", Math.round(value / 10) * 10)
            }

            SettingRow {
                label: Tr.t("Easing curve")
                locked: SettingsService.gameMode
                reason: Tr.t("Turn off game mode first")

                SegmentedControl {
                    options: Theme.easingCurves.map(entry => ({
                        id: entry.id,
                        label: Tr.t(entry.label)
                    }))
                    current: SettingsService.motionCurve
                    onSelected: id => SettingsService.set("motionCurve", id)
                }
            }
        }
    }

    // ── COMPONENT GALLERY ───────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "gallery"

        SettingGroup {
            title: Tr.t("Active tokens")
            note: Tr.t("Live design system identity and geometry tokens driving every component below.")

            SettingRow {
                label: Tr.t("Design system")
                reading: Tr.t(Theme.activeName)

                Text {
                    text: Theme.designSystem
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.DemiBold
                    color: Theme.accent
                }
            }

            SettingBlock {
                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: [
                            { key: "radiusSmall",       val: `${Theme.activeTokens.radiusSmall} px` },
                            { key: "radiusMedium",      val: `${Theme.activeTokens.radiusMedium} px` },
                            { key: "radiusLarge",       val: `${Theme.activeTokens.radiusLarge} px` },
                            { key: "tileInactiveRadius", val: `${Theme.activeTokens.tileInactiveRadius} px` },
                            { key: "solidFillActive",   val: String(Boolean(Theme.activeTokens.solidFillActive)) },
                            { key: "useSpecularChrome", val: String(Boolean(Theme.activeTokens.useSpecularChrome)) },
                            { key: "useAmbientGlow",    val: String(Boolean(Theme.activeTokens.useAmbientGlow)) }
                        ]

                        Rectangle {
                            id: tokenTile

                            required property var modelData

                            Layout.fillWidth: true
                            implicitHeight: tokenCol.implicitHeight + 14
                            radius: Theme.radiusSmall
                            color: Theme.island
                            border.color: Theme.borderIn(QsWindow.window)
                            border.width: 1

                            ColumnLayout {
                                id: tokenCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: tokenTile.modelData.key
                                    elide: Text.ElideRight
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                    color: Theme.textMuted
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: tokenTile.modelData.val
                                    elide: Text.ElideRight
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                            }
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Component gallery")
            note: Tr.t("Interactive specimens of core yedotfileos v3.0.0 primitives in the active theme.")

            SettingRow {
                label: Tr.t("PillButton")
                reading: Tr.t("Default · active · disabled")

                RowLayout {
                    spacing: 8

                    PillButton {
                        text: Tr.t("Default")
                        icon: "󰏘"
                    }

                    PillButton {
                        text: Tr.t("Active")
                        icon: "󰄬"
                        active: true
                    }

                    PillButton {
                        text: Tr.t("Disabled")
                        enabled: false
                    }
                }
            }

            SettingRow {
                label: Tr.t("SegmentedControl")
                reading: Tr.t("Selected: %1").arg(root.gallerySegment)

                SegmentedControl {
                    options: [
                        { id: "one", label: Tr.t("One") },
                        { id: "two", label: Tr.t("Two") },
                        { id: "three", label: Tr.t("Three") }
                    ]
                    current: root.gallerySegment
                    onSelected: id => root.gallerySegment = id
                }
            }

            SettingRow {
                label: Tr.t("ToggleSwitch")
                reading: Tr.t("On and off states")

                RowLayout {
                    spacing: 12

                    ToggleSwitch {
                        checked: root.galleryToggleOn
                        onToggled: checked => root.galleryToggleOn = checked
                    }

                    ToggleSwitch {
                        checked: root.galleryToggleOff
                        onToggled: checked => root.galleryToggleOff = checked
                    }
                }
            }

            SettingSlider {
                label: Tr.t("SettingSlider")
                value: root.gallerySlider
                from: 0
                to: 100
                unit: "%"
                onMoved: value => root.gallerySlider = value
            }

            SettingRow {
                label: Tr.t("IconButton & Swatch")
                reading: Tr.t("Square actions and 2×2 palette preview")

                RowLayout {
                    spacing: 12

                    IconButton {
                        icon: "󰏘"
                        onClicked: root.galleryIconActive = !root.galleryIconActive
                    }

                    IconButton {
                        icon: "󰄬"
                        active: !root.galleryIconActive
                        onClicked: root.galleryIconActive = !root.galleryIconActive
                    }

                    ColorSwatch {
                        swatchSize: 11
                        swatchRadius: 3
                        colors: [Theme.background, Theme.surface, Theme.accent, Theme.text]
                    }

                    RingIndicator {
                        implicitWidth: 32
                        implicitHeight: 32
                        progress: root.gallerySlider / 100
                        thickness: 3

                        Text {
                            anchors.centerIn: parent
                            text: `${Math.round(root.gallerySlider)}`
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }
                    }
                }
            }

            SettingBlock {
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 10
                    rowSpacing: 10

                    QuickTile {
                        Layout.fillWidth: true
                        implicitHeight: 62
                        icon: "󰖩"
                        label: Tr.t("Active tile")
                        detail: root.galleryTileActive ? Tr.t("Connected") : Tr.t("Paused")
                        active: root.galleryTileActive
                        onToggled: root.galleryTileActive = !root.galleryTileActive
                    }

                    QuickTile {
                        Layout.fillWidth: true
                        implicitHeight: 62
                        icon: "󰂯"
                        label: Tr.t("Inactive tile")
                        detail: Tr.t("Tap to toggle")
                        active: !root.galleryTileActive
                        onToggled: root.galleryTileActive = !root.galleryTileActive
                    }

                    QuickTile {
                        Layout.fillWidth: true
                        implicitHeight: 62
                        icon: "󰀦"
                        label: Tr.t("Unavailable")
                        detail: Tr.t("Offline")
                        unavailableReason: Tr.t("Hardware absent")
                        available: false
                    }
                }
            }

            SettingRow {
                label: Tr.t("Text input")
                reading: Tr.t("%1 chars").arg(root.galleryText.length)

                Rectangle {
                    Layout.preferredWidth: 220
                    Layout.preferredHeight: 30
                    radius: Theme.radiusSmall
                    color: Theme.island
                    border.color: galleryInput.activeFocus
                        ? Theme.accent : Theme.borderIn(QsWindow.window)
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    TextInput {
                        id: galleryInput
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 9
                        verticalAlignment: TextInput.AlignVCenter
                        text: root.galleryText
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.text
                        selectByMouse: true
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true
                        onTextEdited: root.galleryText = galleryInput.text
                    }
                }
            }

            SettingRow {
                label: Tr.t("Status pills")
                reading: Tr.t("Fixed semantic status indicators")

                RowLayout {
                    spacing: 8

                    Repeater {
                        model: [
                            { label: Tr.t("Ready"),   tone: Theme.indicatorGood },
                            { label: Tr.t("Warning"), tone: Theme.indicatorWarn },
                            { label: Tr.t("Missing"), tone: Theme.indicatorBad }
                        ]

                        Rectangle {
                            id: statusPill

                            required property var modelData

                            implicitWidth: pillRow.implicitWidth + 14
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: Qt.alpha(statusPill.modelData.tone, 0.14)
                            border.color: Qt.alpha(statusPill.modelData.tone, 0.45)
                            border.width: 1

                            Row {
                                id: pillRow
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: statusPill.modelData.tone
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: statusPill.modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                    font.weight: Font.DemiBold
                                    color: statusPill.modelData.tone
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
