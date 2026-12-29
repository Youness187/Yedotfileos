// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   I C O N S   S E C T I O N                                              │
// │   icons · icon packs, shell glyphs and per-app overrides                 │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell

import "../theme"
import "../services"
import "../components"

// Three parts: application icon pack + scale, shell glyph style + per-slot
// glyph overrides, and per-app icon overrides.
SettingsSection {
    id: root

    property string tab: ""

    property string selectedSlot: ""
    property string editingAppId: ""
    property string appSearch: ""

    readonly property var slotGroups: ["Launcher", "Bar & Controls", "Session Menu", "Settings"]

    readonly property int customGlyphCount:
        Object.keys(SettingsService.customIcons ?? ({})).length

    readonly property int appOverrideCount:
        Object.keys(SettingsService.appIconOverrides ?? ({})).length

    readonly property var filteredApps: {
        const term = root.appSearch.trim().toLowerCase()
        const all = LauncherService.applications ?? []
        if (term === "")
            return all.slice(0, 24)
        return all.filter(app =>
            (app.name ?? "").toLowerCase().includes(term)
            || (app.id ?? "").toLowerCase().includes(term)
            || (app.icon ?? "").toLowerCase().includes(term))
    }

    function slotsIn(groupName: string): var {
        return IconService.editableSlots.filter(slot => slot.group === groupName)
    }

    function localPath(url: var): string {
        const text = String(url)
        return text.startsWith("file://") ? decodeURIComponent(text.slice(7)) : text
    }

    function hasAppOverride(app: var): bool {
        const map = SettingsService.appIconOverrides ?? ({})
        return Boolean((app.id && map[app.id]) || (app.icon && map[app.icon]))
    }

    // ── ICON PACK ───────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "pack"

        SettingGroup {
            title: Tr.t("Application icon pack")
            note: Tr.t("Applies to launcher, dock, workspace icons, and newly opened GTK/Qt apps.")

            SettingRow {
                label: Tr.t("Active icon pack")
                reading: IconService.indexing
                    ? Tr.t("Indexing icons…")
                    : (SettingsService.iconTheme !== ""
                        ? SettingsService.iconTheme
                        : Tr.t("Auto (Shell default)"))

                PillButton {
                    text: IconService.loadingThemes ? Tr.t("Scanning…") : Tr.t("Refresh")
                    icon: "󰑐"
                    enabled: !IconService.loadingThemes
                    implicitHeight: 30
                    onClicked: IconService.reloadThemes()
                }
            }

            SettingBlock {
                Flow {
                    id: themeFlow
                    Layout.fillWidth: true
                    spacing: 10

                    // Auto (shell default) tile.
                    Rectangle {
                        id: autoTile
                        readonly property bool active: SettingsService.iconTheme === ""

                        width: Math.max(190, Math.floor((themeFlow.width - 20) / 3))
                        height: 82
                        radius: Theme.radiusMedium
                        color: autoTile.active || autoMouse.containsMouse
                            ? Theme.surfaceHoverIn(QsWindow.window) : Theme.island
                        border.color: autoTile.active ? Theme.accent
                            : (autoMouse.containsMouse ? Theme.accent : Theme.borderIn(QsWindow.window))
                        border.width: autoTile.active ? 2 : Theme.borderWidth

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                        MouseArea {
                            id: autoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SettingsService.set("iconTheme", "")
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: Theme.radiusSmall
                                    color: Qt.alpha(Theme.accent, 0.16)
                                    border.color: Qt.alpha(Theme.accent, 0.35)
                                    border.width: Theme.borderWidth

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰀻"
                                        font.family: Theme.fontMono
                                        font.pixelSize: 13
                                        color: Theme.accent
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: Tr.t("Auto")
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: autoTile.active ? Font.DemiBold : Font.Medium
                                    font.letterSpacing: Theme.letterTracking
                                    color: autoTile.active ? Theme.accent : Theme.text
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: Tr.t("Use Quickshell's default icon theme")
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                color: Theme.textMuted
                            }
                        }
                    }

                    Repeater {
                        model: IconService.themes

                        Rectangle {
                            id: themeTile

                            required property var modelData
                            readonly property bool active:
                                SettingsService.iconTheme === themeTile.modelData.id

                            width: Math.max(190, Math.floor((themeFlow.width - 20) / 3))
                            height: 82
                            radius: Theme.radiusMedium
                            color: themeTile.active || themeMouse.containsMouse
                                ? Theme.surfaceHoverIn(QsWindow.window) : Theme.island
                            border.color: themeTile.active ? Theme.accent
                                : (themeMouse.containsMouse ? Theme.accent : Theme.borderIn(QsWindow.window))
                            border.width: themeTile.active ? 2 : Theme.borderWidth

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                            MouseArea {
                                id: themeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SettingsService.set("iconTheme", themeTile.modelData.id)
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: (themeTile.modelData.previews ?? []).slice(0, 4)

                                        Image {
                                            required property string modelData
                                            Layout.preferredWidth: 22
                                            Layout.preferredHeight: 22
                                            source: IconService.toUrl(modelData)
                                            sourceSize.width: 44
                                            sourceSize.height: 44
                                            asynchronous: true
                                        }
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: themeTile.modelData.name
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: themeTile.active ? Font.DemiBold : Font.Medium
                                        font.letterSpacing: Theme.letterTracking
                                        color: themeTile.active ? Theme.accent : Theme.text
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: themeTile.modelData.comment || themeTile.modelData.id
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeLabel
                                        color: Theme.textMuted
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Scale")
            note: Tr.t("Adjusts glyph size across launcher, menus, quick tiles and buttons.")

            SettingSlider {
                label: Tr.t("Icon size")
                value: SettingsService.iconScale
                from: 85
                to: 130
                stepSize: 5
                unit: "%"
                reading: `${SettingsService.iconScale}%`
                onMoved: value => SettingsService.set(
                    "iconScale", Math.round(value / 5) * 5)
            }
        }
    }

    // ── SHELL GLYPHS ────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "glyphs"

        SettingGroup {
            title: Tr.t("Glyph style")
            note: Tr.t("Switch symbol sets across the bar, launcher, session menu and settings.")

            SettingBlock {
                Flow {
                    id: packFlow
                    Layout.fillWidth: true
                    spacing: 10

                    Repeater {
                        model: SettingsService.glyphPacks

                        Rectangle {
                            id: packTile

                            required property var modelData
                            readonly property bool active:
                                SettingsService.glyphPack === packTile.modelData.id

                            width: Math.max(150, Math.floor((packFlow.width - 30) / 4))
                            height: 68
                            radius: Theme.radiusMedium
                            color: packTile.active || packMouse.containsMouse
                                ? Theme.surfaceHoverIn(QsWindow.window) : Theme.island
                            border.color: packTile.active ? Theme.accent
                                : (packMouse.containsMouse ? Theme.accent : Theme.borderIn(QsWindow.window))
                            border.width: packTile.active ? 2 : Theme.borderWidth

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                            MouseArea {
                                id: packMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SettingsService.set("glyphPack", packTile.modelData.id)
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 6

                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 8

                                    Repeater {
                                        model: IconService.packPreview(packTile.modelData.id)

                                        Text {
                                            required property string modelData
                                            text: modelData
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.round(14 * Theme.iconScale)
                                            color: packTile.active ? Theme.accent : Theme.text
                                        }
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Tr.t(packTile.modelData.label)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: packTile.active ? Font.DemiBold : Font.Normal
                                    font.letterSpacing: Theme.letterTracking
                                    color: packTile.active ? Theme.accent : Theme.textMuted
                                }
                            }
                        }
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Customise shell icons")
            note: Tr.t("Click any slot to pick a symbol from the palette or paste your own glyph.")

            SettingRow {
                label: Tr.t("Overrides")
                reading: root.customGlyphCount > 0
                    ? Tr.t("%1 custom glyphs").arg(root.customGlyphCount)
                    : Tr.t("Using selected glyph pack")

                PillButton {
                    text: Tr.t("Reset all")
                    icon: "󰜉"
                    enabled: root.customGlyphCount > 0
                    implicitHeight: 28
                    onClicked: {
                        IconService.resetAllGlyphs()
                        root.selectedSlot = ""
                    }
                }
            }

            // Inline glyph picker drawer when a slot is selected.
            SettingBlock {
                visible: root.selectedSlot !== ""

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: {
                                const hit = IconService.editableSlots.find(s => s.id === root.selectedSlot)
                                return hit ? Tr.t("Pick glyph for %1").arg(hit.label) : root.selectedSlot
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.DemiBold
                            font.letterSpacing: Theme.letterTracking
                            color: Theme.text
                        }

                        Rectangle {
                            implicitWidth: 68
                            implicitHeight: 28
                            radius: Theme.radiusSmall
                            color: Theme.island
                            border.color: customGlyphInput.activeFocus
                                ? Theme.accent : Theme.borderIn(QsWindow.window)
                            border.width: Theme.borderWidth

                            TextInput {
                                id: customGlyphInput
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Theme.fontMono
                                font.pixelSize: 15
                                color: Theme.text
                                selectByMouse: true
                                onAccepted: {
                                    IconService.setCustomGlyph(root.selectedSlot, customGlyphInput.text)
                                }
                            }
                        }

                        PillButton {
                            text: Tr.t("Apply")
                            active: true
                            implicitHeight: 28
                            onClicked: IconService.setCustomGlyph(root.selectedSlot, customGlyphInput.text)
                        }

                        PillButton {
                            text: Tr.t("Reset")
                            enabled: IconService.hasCustomGlyph(root.selectedSlot)
                            implicitHeight: 28
                            onClicked: {
                                IconService.resetCustomGlyph(root.selectedSlot)
                                customGlyphInput.text = ""
                            }
                        }

                        IconButton {
                            implicitWidth: 28
                            implicitHeight: 28
                            icon: "󰅖"
                            iconSize: 12
                            onClicked: root.selectedSlot = ""
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: IconService.glyphPalette

                            Rectangle {
                                id: glyphCell
                                required property string modelData
                                readonly property bool current:
                                    IconService.glyph(root.selectedSlot, "") === glyphCell.modelData

                                width: 32
                                height: 32
                                radius: Theme.radiusSmall
                                color: glyphCell.current
                                    ? Theme.accent
                                    : (glyphMouse.containsMouse
                                        ? Theme.surfaceHoverIn(QsWindow.window) : Theme.island)
                                border.color: glyphCell.current
                                    ? Theme.accent
                                    : (glyphMouse.containsMouse
                                        ? Theme.accent : Theme.borderIn(QsWindow.window))
                                border.width: Theme.borderWidth

                                MouseArea {
                                    id: glyphMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        IconService.setCustomGlyph(root.selectedSlot, glyphCell.modelData)
                                        customGlyphInput.text = glyphCell.modelData
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: glyphCell.modelData
                                    font.family: Theme.fontMono
                                    font.pixelSize: 15
                                    color: glyphCell.current ? Theme.accentText : Theme.text
                                }
                            }
                        }
                    }
                }
            }

            Repeater {
                model: root.slotGroups

                SettingBlock {
                    id: slotGroupBlock
                    required property string modelData

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: Tr.t(slotGroupBlock.modelData)
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.8 + Theme.letterTracking
                            font.capitalization: Font.AllUppercase
                            color: Theme.textMuted
                        }

                        Flow {
                            id: slotFlow
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: root.slotsIn(slotGroupBlock.modelData)

                                Rectangle {
                                    id: slotTile
                                    required property var modelData
                                    readonly property bool selected:
                                        root.selectedSlot === slotTile.modelData.id
                                    readonly property bool custom:
                                        IconService.hasCustomGlyph(slotTile.modelData.id)

                                    width: Math.max(128, Math.floor((slotFlow.width - 24) / 4))
                                    height: 44
                                    radius: Theme.radiusSmall
                                    color: slotTile.selected || slotMouse.containsMouse
                                        ? Theme.surfaceHoverIn(QsWindow.window) : Theme.island
                                    border.color: slotTile.selected || slotTile.custom
                                        ? Theme.accent : Theme.borderIn(QsWindow.window)
                                    border.width: slotTile.selected ? 2 : Theme.borderWidth

                                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                                    MouseArea {
                                        id: slotMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.selectedSlot === slotTile.modelData.id) {
                                                root.selectedSlot = ""
                                            } else {
                                                root.selectedSlot = slotTile.modelData.id
                                                customGlyphInput.text = IconService.glyph(
                                                    slotTile.modelData.id, slotTile.modelData.fallback)
                                            }
                                        }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8

                                        Text {
                                            text: IconService.glyph(
                                                slotTile.modelData.id, slotTile.modelData.fallback)
                                            font.family: Theme.fontMono
                                            font.pixelSize: Math.round(15 * Theme.iconScale)
                                            color: slotTile.custom ? Theme.accent : Theme.text
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: Tr.t(slotTile.modelData.label)
                                            elide: Text.ElideRight
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.letterSpacing: Theme.letterTracking * 0.5
                                            color: slotTile.selected ? Theme.accent : Theme.text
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

    // ── APP ICONS ───────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "apps"

        SettingGroup {
            title: Tr.t("Per-app icons")
            note: Tr.t("Assign a custom image file or icon name to any installed application.")

            SettingRow {
                label: Tr.t("Filter applications")
                reading: root.appOverrideCount > 0
                    ? Tr.t("%1 custom overrides").arg(root.appOverrideCount)
                    : Tr.t("Showing %1 apps").arg(root.filteredApps.length)

                RowLayout {
                    spacing: 8

                    Rectangle {
                        implicitWidth: 200
                        implicitHeight: 28
                        radius: Theme.radiusSmall
                        color: Theme.island
                        border.color: appFilterField.activeFocus
                            ? Theme.accent : Theme.borderIn(QsWindow.window)
                        border.width: Theme.borderWidth

                        TextInput {
                            id: appFilterField
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.text
                            selectByMouse: true
                            clip: true
                            onTextEdited: root.appSearch = text

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: appFilterField.text === ""
                                text: Tr.t("Search apps…")
                                font: appFilterField.font
                                color: Theme.textMuted
                            }
                        }
                    }

                    PillButton {
                        text: Tr.t("Reset all")
                        icon: "󰜉"
                        enabled: root.appOverrideCount > 0
                        implicitHeight: 28
                        onClicked: {
                            IconService.resetAllAppOverrides()
                            root.editingAppId = ""
                        }
                    }
                }
            }

            Repeater {
                model: root.filteredApps

                SettingBlock {
                    id: appRowBlock
                    required property var modelData
                    readonly property bool overridden: root.hasAppOverride(appRowBlock.modelData)
                    readonly property bool editing: root.editingAppId === appRowBlock.modelData.id

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Image {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                source: Theme.appIconFor(
                                    appRowBlock.modelData.icon ?? "", appRowBlock.modelData.id ?? "")
                                sourceSize.width: 56
                                sourceSize.height: 56
                                asynchronous: true
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                RowLayout {
                                    spacing: 6

                                    Text {
                                        text: appRowBlock.modelData.name ?? appRowBlock.modelData.id
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.Medium
                                        font.letterSpacing: Theme.letterTracking * 0.5
                                        color: Theme.text
                                    }

                                    Rectangle {
                                        visible: appRowBlock.overridden
                                        implicitWidth: customLabel.implicitWidth + 10
                                        implicitHeight: 16
                                        radius: Theme.radiusPill
                                        color: Qt.alpha(Theme.accent, 0.16)
                                        border.color: Qt.alpha(Theme.accent, 0.4)
                                        border.width: 1

                                        Text {
                                            id: customLabel
                                            anchors.centerIn: parent
                                            text: Tr.t("Custom")
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.DemiBold
                                            color: Theme.accent
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: appRowBlock.modelData.id ?? ""
                                    elide: Text.ElideRight
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeLabel
                                    color: Theme.textMuted
                                }
                            }

                            PillButton {
                                text: Tr.t("Reset")
                                visible: appRowBlock.overridden
                                implicitHeight: 26
                                onClicked: {
                                    IconService.clearAppIconOverride(appRowBlock.modelData.id)
                                    if (appRowBlock.modelData.icon)
                                        IconService.clearAppIconOverride(appRowBlock.modelData.icon)
                                }
                            }

                            PillButton {
                                text: appRowBlock.editing ? Tr.t("Done") : Tr.t("Change")
                                active: appRowBlock.editing
                                implicitHeight: 26
                                onClicked: {
                                    if (appRowBlock.editing) {
                                        root.editingAppId = ""
                                    } else {
                                        root.editingAppId = appRowBlock.modelData.id
                                        const map = SettingsService.appIconOverrides ?? ({})
                                        appIconInput.text = map[appRowBlock.modelData.id] ?? ""
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            visible: appRowBlock.editing
                            spacing: 8

                            PillButton {
                                text: Tr.t("Browse image…")
                                icon: "󰈞"
                                implicitHeight: 28
                                onClicked: {
                                    appFileDialog.targetAppId = appRowBlock.modelData.id
                                    appFileDialog.open()
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: Theme.radiusSmall
                                color: Theme.island
                                border.color: appIconInput.activeFocus
                                    ? Theme.accent : Theme.borderIn(QsWindow.window)
                                border.width: Theme.borderWidth

                                TextInput {
                                    id: appIconInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.text
                                    selectByMouse: true
                                    clip: true
                                    onAccepted: IconService.setAppIconOverride(
                                        appRowBlock.modelData.id, appIconInput.text)

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: appIconInput.text === ""
                                        text: Tr.t("Icon name (e.g. firefox) or path")
                                        font: appIconInput.font
                                        color: Theme.textMuted
                                    }
                                }
                            }

                            PillButton {
                                text: Tr.t("Apply")
                                active: true
                                implicitHeight: 28
                                onClicked: IconService.setAppIconOverride(
                                    appRowBlock.modelData.id, appIconInput.text)
                            }
                        }
                    }
                }
            }
        }
    }

    FileDialog {
        id: appFileDialog

        property string targetAppId: ""

        title: Tr.t("Choose an application icon")
        nameFilters: [Tr.t("Images (*.svg *.png *.webp *.jpg)")]
        onAccepted: {
            if (appFileDialog.targetAppId !== "")
                IconService.setAppIconOverride(
                    appFileDialog.targetAppId, root.localPath(appFileDialog.selectedFile))
        }
    }
}
