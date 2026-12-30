// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   M O N I T O R S   S E C T I O N                                        │
// │   displays · arrangement, the screen and the lid                         │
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

// `MonitorService` keeps one arrangement per set of connected screens in the
// shell's settings and applies it with `hyprctl eval`; `monitors.lua` is the
// fallback and is never written.
//
// One group for the selected screen rather than one per screen. Changes apply
// on release with no confirmation; Forget hands the set back to Hyprland's
// `auto` placement. Rows for a disabled screen are locked, not hidden.
SettingsSection {
    id: root

    // The visible part; set by `SettingsPanel`.
    property string tab: ""

    Component.onCompleted: MonitorService.load()

    readonly property var monitors: MonitorService.monitors

    // Selection is the description, not an index: an index into a list that a
    // hotplug reorders points at a different screen afterwards.
    property string chosen: ""

    // Defaults to the primary screen rather than the first one enumerated.
    readonly property var current: {
        const found = root.monitors.find(m => m.description === root.chosen)
        if (found)
            return found
        const primary = root.monitors.find(
            m => m.name === MonitorService.effectivePrimaryName)
        return primary ?? root.monitors[0] ?? null
    }

    readonly property bool currentOff: root.current?.disabled ?? false

    // Merges fields into the selected screen's stored rule.
    function change(fields: var): void {
        if (root.current)
            MonitorService.remember(root.current.description, fields)
    }

    readonly property var screenOptions: root.monitors.map(m => ({
        id: m.description, label: m.name
    }))

    // Refresh rates available at the current resolution.
    readonly property var currentRefreshes: {
        const screen = root.current
        if (!screen)
            return []
        const group = (screen.resolutions ?? []).find(
            r => r.width === screen.width && r.height === screen.height)
        return group ? group.refreshes : []
    }

    // One screen plugged in, lit or not: nothing to arrange or choose between.
    readonly property bool single: root.monitors.length < 2

    readonly property bool lastLit:
        root.monitors.filter(m => !m.disabled).length <= 1
        && !root.currentOff

    readonly property bool mirrored: MonitorService.mirroring

    // Hyprland `transform` 0–3; the flipped transforms (4–7) are left out.
    readonly property var rotations: [
        { id: 0, label: Tr.t("None") },
        { id: 1, label: "90°" },
        { id: 2, label: "180°" },
        { id: 3, label: "270°" }
    ]

    readonly property var currentLayout: root.current
        ? MonitorService.layoutForDescription(root.current.description) : ({})
    readonly property bool hasLayoutOverrides: Object.keys(root.currentLayout).length > 0
    readonly property bool currentBarHidden:
        SettingsService.barHidden || root.currentLayout.barHidden === true
    readonly property string currentBarMode: root.currentLayout.barHidden === true
        ? "hidden" : (root.currentLayout.barStyle || "global")
    readonly property int currentBarHeightOverride:
        typeof root.currentLayout.barHeight === "number" ? Math.round(root.currentLayout.barHeight) : 0
    readonly property int currentBarMarginOverride:
        typeof root.currentLayout.barMargin === "number" ? Math.round(root.currentLayout.barMargin) : -1
    readonly property int currentBarSideMarginOverride:
        typeof root.currentLayout.barSideMargin === "number" ? Math.round(root.currentLayout.barSideMargin) : -1
    readonly property int currentBarRadiusOverride:
        typeof root.currentLayout.barRadius === "number" ? Math.round(root.currentLayout.barRadius) : -1
    readonly property int currentScreenCornerRadiusOverride:
        typeof root.currentLayout.screenCornerRadius === "number"
            ? Math.round(root.currentLayout.screenCornerRadius) : 0
    readonly property bool hasBarSizeOverrides:
        root.currentBarHeightOverride > 0
        || root.currentBarMarginOverride >= 0
        || root.currentBarSideMarginOverride >= 0
        || root.currentBarRadiusOverride >= 0
        || root.currentScreenCornerRadiusOverride > 0
    readonly property string currentDockMode: root.currentLayout.dockEnabled === true
        ? "show" : (root.currentLayout.dockEnabled === false ? "hide" : "global")
    readonly property string currentWallpaperOverride:
        typeof root.currentLayout.wallpaper === "string" ? root.currentLayout.wallpaper : ""

    function localPath(url: var): string {
        const text = String(url)
        return text.startsWith("file://") ? decodeURIComponent(text.slice(7)) : text
    }

    function setBarMode(mode: string): void {
        if (!root.current)
            return
        if (mode === "global")
            MonitorService.setDisplayLayout(root.current.description, { barStyle: null, barHidden: null })
        else if (mode === "hidden")
            MonitorService.setDisplayLayout(root.current.description, { barStyle: null, barHidden: true })
        else
            MonitorService.setDisplayLayout(root.current.description, { barStyle: mode, barHidden: null })
    }

    function setDockMode(mode: string): void {
        if (!root.current)
            return
        if (mode === "global")
            MonitorService.setDisplayLayout(root.current.description, { dockEnabled: null })
        else
            MonitorService.setDisplayLayout(root.current.description, { dockEnabled: mode === "show" })
    }


    // ── ARRANGEMENT ─────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "arrangement"

        SettingGroup {
            title: Tr.t("The screens")
            note: Tr.t("Drag one to move it, click one to change it.")
            hint: Tr.t("Arrangements are saved per set of connected monitors, identified by the monitor rather than the port, so moving a cable or closing the lid keeps them.")

            SettingBlock {
                MonitorCanvas {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 230

                    monitors: root.monitors
                    selected: root.current?.description ?? ""
                    enabled: !root.mirrored
                    opacity: root.mirrored ? 0.5 : 1

                    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }

                    onPicked: description => root.chosen = description

                    onArranged: positions => {
                        for (const description in positions)
                            MonitorService.remember(description, {
                                position: `${positions[description].x}x${positions[description].y}`
                            })
                    }
                }
            }

            // Disabled screens have no geometry to draw on the canvas, so each
            // gets a row here instead; clicking one picks it.
            Repeater {
                model: root.monitors.filter(m => m.disabled)

                Item {
                    id: dark

                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: 42

                    SettingDivider {}

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            text: "󰶐"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: root.chosen === dark.modelData.description
                                ? Theme.accent : Theme.textMuted
                        }

                        Text {
                            Layout.fillWidth: true
                            text: Tr.t("%1 — off, and still plugged in").arg(dark.modelData.name)
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.chosen = dark.modelData.description
                    }
                }
            }

            SettingRow {
                label: Tr.t("Arrangement")
                reading: root.mirrored
                    ? Tr.t("Every screen shows the primary's") : Tr.t("Extended across all of them")
                locked: root.single
                reason: Tr.t("Only one screen is plugged in")

                SegmentedControl {
                    options: [
                        { id: "extend", label: Tr.t("Extend") },
                        { id: "mirror", label: Tr.t("Mirror") }
                    ]
                    current: root.mirrored ? "mirror" : "extend"
                    onSelected: id => MonitorService.rememberMirror(id === "mirror")
                }
            }

            SettingRow {
                label: Tr.t("The main screen")
                reading: Tr.t("Where anything with no screen of its own goes, and what mirroring copies.")
                locked: root.single
                reason: Tr.t("Only one screen is plugged in")

                SegmentedControl {
                    options: root.screenOptions
                    current: MonitorService.primaryScreen
                        ? (root.monitors.find(m => m.name === MonitorService.primaryScreen.name)
                            ?.description ?? "")
                        : ""
                    onSelected: id => MonitorService.rememberPrimary(id)
                }
            }
        }

        SettingGroup {
            visible: MonitorService.arranged
            title: Tr.t("This arrangement")
            note: Tr.t("Kept against these screens and no others.")

            SettingRow {
                label: Tr.t("Forget it")
                reading: Tr.t("Hands these screens back to Hyprland's own placement")

                PillButton {
                    text: Tr.t("Forget")
                    onClicked: MonitorService.forget()
                }
            }
        }
    }


    // ── SELECTED SCREEN ─────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "screen"

        // A chooser, not a setting: with one screen it has nothing to offer.
        SettingGroup {
            visible: !root.single
            title: Tr.t("Which screen")

            SettingRow {
                label: Tr.t("Editing")
                reading: root.current
                    ? `${root.current.make} ${root.current.model}`.trim() : ""

                SegmentedControl {
                    options: root.screenOptions
                    current: root.current?.description ?? ""
                    onSelected: id => root.chosen = id
                }
            }
        }

        // Named for the screen, and the monitor's own make and model.
        SettingGroup {
            visible: !!root.current
            title: root.current
                ? [root.current.name, `${root.current.make} ${root.current.model}`.trim()]
                    .filter(part => part !== "").join(" · ")
                : ""

            SettingRow {
                label: Tr.t("On")
                // Disabled: out of the layout, workspaces moved off it. DPMS
                // off: still in the layout with its workspaces, just dark.
                reading: {
                    if (root.currentOff)
                        return Tr.t("Off — out of the layout, and still plugged in")
                    if (root.current && !root.current.dpms)
                        return Tr.t("Dark — the panel is asleep, and the workspaces are still on it")
                    return ""
                }
                // The last enabled screen cannot be disabled; there would be
                // no way back.
                locked: root.lastLit
                reason: Tr.t("The only screen there is")

                ToggleSwitch {
                    checked: !root.currentOff
                    onToggled: checked => root.change({ disabled: !checked })
                }
            }

            SettingSlider {
                label: Tr.t("Scale")
                value: root.current?.scale ?? 1
                from: 1
                to: 3
                stepSize: 0.05
                decimals: 2
                unit: "×"
                locked: root.currentOff
                reason: Tr.t("The screen is off")
                onMoved: value => root.change({ scale: Math.round(value * 20) / 20 })
            }

            SettingRow {
                label: Tr.t("Rotation")
                locked: root.currentOff
                reason: Tr.t("The screen is off")

                SegmentedControl {
                    options: root.rotations.map(entry => ({
                        id: String(entry.id), label: entry.label
                    }))
                    current: String(root.current?.transform ?? 0)
                    onSelected: id => root.change({ transform: Number(id) })
                }
            }

            SettingRow {
                label: Tr.t("Variable refresh")
                locked: root.currentOff || root.current?.vrrCapable === false
                reason: root.currentOff
                    ? Tr.t("The screen is off")
                    : Tr.t("This display does not support VRR")

                ToggleSwitch {
                    checked: root.current?.vrrCapable !== false && (root.current?.vrr ?? 0) !== 0
                    onToggled: checked => root.change({ vrr: checked ? 1 : 0 })
                }
            }
        }

        SettingGroup {
            visible: !!root.current
            title: Tr.t("Resolution")
            note: Tr.t("What the monitor itself reported, largest first.")
            hint: Tr.t("Only the modes the monitor reports are listed. Choosing a resolution selects its highest refresh rate.")

            SettingBlock {
                padding: 6
                enabled: !root.currentOff
                opacity: root.currentOff ? 0.55 : 1

                Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }

                ListView {
                    id: resolutions

                    Layout.fillWidth: true
                    Layout.preferredHeight: 148
                    clip: true
                    model: root.current?.resolutions ?? []
                    currentIndex: -1
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: line

                        required property var modelData

                        readonly property bool active:
                            !!root.current
                            && line.modelData.width === root.current.width
                            && line.modelData.height === root.current.height

                        width: resolutions.width
                        height: 32
                        radius: Theme.radiusSmall
                        color: active ? Theme.accent
                            : (hover.containsMouse ? Theme.islandSurfaceHover : "transparent")

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10

                            Text {
                                Layout.fillWidth: true
                                text: `${line.modelData.width} × ${line.modelData.height}`
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSmall
                                color: line.active ? Theme.accentText : Theme.text
                            }

                            Text {
                                text: `${line.modelData.refreshes[0]} Hz`
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeLabel
                                color: line.active ? Theme.accentText : Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: hover

                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.change({
                                mode: `${line.modelData.width}x${line.modelData.height}@`
                                      + line.modelData.refreshes[0].toFixed(2)
                            })
                        }
                    }
                }
            }

            SettingRow {
                label: Tr.t("Refresh rate")
                reading: `${(root.current?.refresh ?? 0).toFixed(2)} Hz`
                locked: root.currentOff || (root.currentRefreshes?.length ?? 0) < 2
                reason: root.currentOff
                    ? Tr.t("The screen is off") : Tr.t("The only rate at this resolution")

                Row {
                    spacing: 6

                    Repeater {
                        model: root.currentRefreshes

                        PillButton {
                            required property var modelData

                            text: `${modelData} Hz`
                            active: Math.abs((root.current?.refresh ?? 0) - modelData) < 0.05
                            onClicked: root.change({
                                mode: `${root.current.width}x${root.current.height}@`
                                      + modelData.toFixed(2)
                            })
                        }
                    }
                }
            }
        }

        // Per-display shell chrome and wallpaper overrides.
        SettingGroup {
            visible: !!root.current
            title: Tr.t("Per-display layout & wallpaper")
            note: Tr.t("Overrides for this monitor only, keyed by monitor model and serial.")

            SettingBlock {
                SettingLabel {
                    Layout.fillWidth: true
                    label: Tr.t("Bar on this screen")
                    reading: root.currentBarMode === "hidden"
                        ? Tr.t("Hidden on this monitor")
                        : (root.currentBarMode === "global"
                            ? Tr.t("Follows the global bar setting")
                            : Tr.t("Custom bar style for this monitor"))
                }

                SegmentedControl {
                    Layout.fillWidth: true
                    stretch: true
                    options: [
                        { id: "global", label: Tr.t("Follow global") },
                        { id: "grouped", label: Tr.t("Grouped") },
                        { id: "spread", label: Tr.t("Spread") },
                        { id: "island", label: Tr.t("One island") },
                        { id: "bezel", label: Tr.t("Bezel") },
                        { id: "hidden", label: Tr.t("Hidden") }
                    ]
                    current: root.currentBarMode
                    onSelected: id => root.setBarMode(id)
                }
            }

            SettingSlider {
                label: Tr.t("Bar height on this screen")
                value: root.currentBarHeightOverride > 0
                    ? root.currentBarHeightOverride : SettingsService.barHeight
                from: 24
                to: 48
                stepSize: 1
                unit: " px"
                locked: root.currentOff || root.currentBarHidden
                reason: root.currentOff ? Tr.t("The screen is off") : Tr.t("The bar is hidden on this screen")
                reading: root.currentBarHeightOverride > 0
                    ? `${root.currentBarHeightOverride} px`
                    : Tr.t("Global · %1 px").arg(SettingsService.barHeight)
                onMoved: value => {
                    if (root.current)
                        MonitorService.setDisplayLayout(
                            root.current.description, { barHeight: Math.round(value) })
                }
            }

            SettingSlider {
                label: Tr.t("Top margin on this screen")
                value: root.currentBarMarginOverride >= 0
                    ? root.currentBarMarginOverride : SettingsService.barMargin
                from: 0
                to: 36
                stepSize: 1
                unit: " px"
                locked: root.currentOff || root.currentBarHidden
                reason: root.currentOff ? Tr.t("The screen is off") : Tr.t("The bar is hidden on this screen")
                reading: root.currentBarMarginOverride >= 0
                    ? `${root.currentBarMarginOverride} px`
                    : Tr.t("Global · %1 px").arg(SettingsService.barMargin)
                onMoved: value => {
                    if (root.current)
                        MonitorService.setDisplayLayout(
                            root.current.description, { barMargin: Math.round(value) })
                }
            }

            SettingSlider {
                label: Tr.t("Side margin on this screen")
                value: root.currentBarSideMarginOverride >= 0
                    ? root.currentBarSideMarginOverride : SettingsService.barSideMargin
                from: 0
                to: 48
                stepSize: 1
                unit: " px"
                locked: root.currentOff || root.currentBarHidden
                reason: root.currentOff ? Tr.t("The screen is off") : Tr.t("The bar is hidden on this screen")
                reading: root.currentBarSideMarginOverride >= 0
                    ? `${root.currentBarSideMarginOverride} px`
                    : Tr.t("Global · %1 px").arg(SettingsService.barSideMargin)
                onMoved: value => {
                    if (root.current)
                        MonitorService.setDisplayLayout(
                            root.current.description, { barSideMargin: Math.round(value) })
                }
            }

            SettingSlider {
                label: Tr.t("Bar corner radius on this screen")
                value: root.currentBarRadiusOverride >= 0
                    ? root.currentBarRadiusOverride
                    : (SettingsService.barRadius >= 0
                        ? SettingsService.barRadius : Math.round(SettingsService.barHeight / 2))
                from: 0
                to: 24
                stepSize: 2
                unit: " px"
                locked: root.currentOff || root.currentBarHidden
                reason: root.currentOff ? Tr.t("The screen is off") : Tr.t("The bar is hidden on this screen")
                reading: root.currentBarRadiusOverride >= 0
                    ? `${root.currentBarRadiusOverride} px`
                    : Tr.t("Global")
                onMoved: value => {
                    if (root.current)
                        MonitorService.setDisplayLayout(
                            root.current.description, { barRadius: Math.round(value / 2) * 2 })
                }
            }

            SettingSlider {
                visible: SettingsService.screenCorners
                label: Tr.t("Screen corner radius on this screen")
                value: root.currentScreenCornerRadiusOverride > 0
                    ? root.currentScreenCornerRadiusOverride : Theme.screenRadius
                from: 4
                to: 48
                stepSize: 2
                unit: " px"
                locked: root.currentOff
                reason: Tr.t("The screen is off")
                reading: root.currentScreenCornerRadiusOverride > 0
                    ? `${root.currentScreenCornerRadiusOverride} px`
                    : Tr.t("Global · %1 px").arg(Theme.screenRadius)
                onMoved: value => {
                    if (root.current)
                        MonitorService.setDisplayLayout(
                            root.current.description,
                            { screenCornerRadius: Math.round(value / 2) * 2 })
                }
            }

            SettingRow {
                visible: root.hasBarSizeOverrides
                label: Tr.t("Follow global bar sizing")
                reading: Tr.t("Clear height, margin and corner overrides for this screen")

                PillButton {
                    text: Tr.t("Follow global")
                    implicitHeight: 28
                    onClicked: {
                        if (root.current)
                            MonitorService.setDisplayLayout(root.current.description, {
                                barHeight: null,
                                barMargin: null,
                                barSideMargin: null,
                                barRadius: null,
                                screenCornerRadius: null
                            })
                    }
                }
            }

            SettingRow {
                label: Tr.t("Dock on this screen")
                reading: root.currentDockMode === "show"
                    ? Tr.t("Always shown on this monitor")
                    : (root.currentDockMode === "hide"
                        ? Tr.t("Hidden on this monitor")
                        : Tr.t("Follows the global dock setting"))

                SegmentedControl {
                    options: [
                        { id: "global", label: Tr.t("Follow global") },
                        { id: "show", label: Tr.t("Show") },
                        { id: "hide", label: Tr.t("Hide") }
                    ]
                    current: root.currentDockMode
                    onSelected: id => root.setDockMode(id)
                }
            }

            SettingRow {
                label: Tr.t("Wallpaper override")
                reading: root.currentWallpaperOverride !== ""
                    ? root.currentWallpaperOverride.split("/").pop()
                    : Tr.t("Follow global")

                Row {
                    spacing: 6

                    PillButton {
                        text: Tr.t("Choose…")
                        onClicked: wallpaperDialog.open()
                    }

                    PillButton {
                        text: Tr.t("Clear")
                        visible: root.currentWallpaperOverride !== ""
                        onClicked: {
                            if (root.current)
                                MonitorService.setDisplayLayout(
                                    root.current.description, { wallpaper: null })
                        }
                    }
                }
            }

            SettingRow {
                visible: root.hasLayoutOverrides
                label: Tr.t("Reset screen overrides")
                reading: Tr.t("Clear custom bar, dock and wallpaper for this monitor")

                PillButton {
                    text: Tr.t("Reset screen overrides")
                    icon: "󰜉"
                    onClicked: {
                        if (root.current)
                            MonitorService.clearDisplayLayout(root.current.description)
                    }
                }
            }
        }

        // Every screen's brightness, not the selected one's.
        SettingGroup {
            title: Tr.t("Brightness")

            SettingRow {
                label: Tr.t("Dim below the backlight")
                reading: SettingsService.brightnessBelowFloor
                    ? Tr.t("Darker still past the lowest level") : Tr.t("Stops at the lowest level")

                ToggleSwitch {
                    checked: SettingsService.brightnessBelowFloor
                    onToggled: checked => SettingsService.set("brightnessBelowFloor", checked)
                }
            }
        }
    }


    // ── LID ─────────────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "lid"

        SettingGroup {
            title: Tr.t("When the lid closes")
            note: Tr.t("Only applies with another screen connected.")
            hint: Tr.t("With nothing else connected, closing the lid is left to logind, which suspends. With another screen connected, the shell can switch the panel off and move its workspaces to the remaining screen, then bring them back when the lid opens.")

            SettingTiles {
                label: Tr.t("The laptop's screen")
                reading: SettingsService.lidPolicy === "off"
                    ? Tr.t("Switched off, and its workspaces move over")
                    : (SettingsService.lidPolicy === "keep"
                        ? Tr.t("Left on behind the lid")
                        : Tr.t("Left to the system"))
                locked: MonitorService.internalName === ""
                reason: Tr.t("No laptop panel on this machine")

                PreviewTile {
                    caption: Tr.t("Switch it off")
                    selected: SettingsService.lidPolicy === "off"
                    onPicked: SettingsService.set("lidPolicy", "off")

                    LidPreview {
                        anchors.centerIn: parent
                        lit: false
                        external: true
                    }
                }

                PreviewTile {
                    caption: Tr.t("Leave it on")
                    selected: SettingsService.lidPolicy === "keep"
                    onPicked: SettingsService.set("lidPolicy", "keep")

                    LidPreview {
                        anchors.centerIn: parent
                        lit: true
                        external: true
                    }
                }

                PreviewTile {
                    caption: Tr.t("The system decides")
                    selected: SettingsService.lidPolicy === "system"
                    onPicked: SettingsService.set("lidPolicy", "system")

                    LidPreview {
                        anchors.centerIn: parent
                        lit: true
                        external: false
                    }
                }
            }
        }

        SettingGroup {
            title: Tr.t("Right now")
            note: Tr.t("The current state, as the shell detects it.")

            SettingRow {
                label: Tr.t("The laptop's panel")
                reading: {
                    if (MonitorService.internalName === "")
                        return Tr.t("Not on this machine")
                    const found = MonitorService.internal
                    if (!found)
                        return Tr.t("Not on this machine")
                    if (found.disabled)
                        return Tr.t("%1 — off, and still plugged in").arg(found.name)
                    return Tr.t("%1 — on").arg(found.name)
                }

                Text {
                    text: MonitorService.internal
                        && !MonitorService.internal.disabled ? "󰍹" : "󰶐"
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    color: Theme.textMuted
                }
            }

            SettingRow {
                label: Tr.t("Other screens")
                reading: {
                    const others = root.monitors.filter(
                        m => m.name !== MonitorService.internalName)
                    if (others.length === 0)
                        return Tr.t("None — the system handles the lid")
                    return others.map(m => m.name).join(", ")
                }

                Text {
                    text: String(root.monitors.filter(
                        m => m.name !== MonitorService.internalName).length)
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }
            }
        }
    }

    FileDialog {
        id: wallpaperDialog

        title: Tr.t("Choose wallpaper override")
        nameFilters: [Tr.t("Images (*.png *.jpg *.jpeg *.webp *.bmp *.gif)")]
        onAccepted: {
            if (!root.current)
                return
            const path = root.localPath(wallpaperDialog.selectedFile)
            if (path !== "")
                MonitorService.setDisplayLayout(
                    root.current.description, { wallpaper: path })
        }
    }
}
