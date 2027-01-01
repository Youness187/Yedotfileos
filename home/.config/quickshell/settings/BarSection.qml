// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   B A R   S E C T I O N                                                  │
// │   bar · island, layout, workspaces and notifications                     │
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

// Three parts: how the bar is drawn, what it carries (`ModulesPart`), and the
// workspaces its strip shows. What the island shows is `IslandSection`.
SettingsSection {
    id: root

    // The visible part; set by `SettingsPanel`.
    property string tab: ""

    // ── STYLE ───────────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "style"

        SettingGroup {
            title: Tr.t("Shape")
            note: Tr.t("How the bar is drawn round the island.")
            hint: Tr.t("The style keeps what is on the bar and only changes how it is drawn: grouped round the island, spread to the two edges, all inside one capsule, or a bezel across the top edge. What each side carries is arranged in Layout. Rounded corners round every screen, and curve under the bezel's ends.")

            SettingTiles {
                label: Tr.t("Style")
                reading: Tr.t((SettingsService.barStyles.find(
                    entry => entry.id === SettingsService.barStyle) ?? { note: "" }).note)

                Repeater {
                    model: SettingsService.barStyles

                    PreviewTile {
                        id: styleTile

                        required property var modelData

                        caption: Tr.t(styleTile.modelData.label)
                        selected: SettingsService.barStyle === styleTile.modelData.id
                        onPicked: SettingsService.set("barStyle", styleTile.modelData.id)

                        BarPreview {
                            anchors.centerIn: parent
                            attached: SettingsService.islandAttached
                            barStyle: styleTile.modelData.id
                        }
                    }
                }
            }

            SettingRow {
                label: Tr.t("Rounded corners")
                reading: SettingsService.screenCorners
                    ? (SettingsService.screenCornerRadius > 0
                        ? Tr.t("%1 px on every screen").arg(SettingsService.screenCornerRadius)
                        : Tr.t("Every screen's corners curve like the windows"))
                    : Tr.t("Square, as the panel is")

                ToggleSwitch {
                    checked: SettingsService.screenCorners
                    onToggled: checked => SettingsService.set("screenCorners", checked)
                }
            }

            SettingSlider {
                visible: SettingsService.screenCorners
                label: Tr.t("Corner radius")
                reading: SettingsService.screenCornerRadius > 0
                    ? `${SettingsService.screenCornerRadius} px`
                    : Tr.t("Follow design system")
                value: SettingsService.screenCornerRadius || Theme.screenRadius
                from: 4
                to: 48
                stepSize: 2
                unit: " px"
                onMoved: value => SettingsService.set(
                    "screenCornerRadius", Math.round(value / 2) * 2)
            }

            SettingRow {
                visible: SettingsService.screenCorners
                label: Tr.t("Use design system radius")
                reading: SettingsService.screenCornerRadius === 0
                    ? Tr.t("Following the active design system")
                    : Tr.t("Using a custom radius")

                ToggleSwitch {
                    checked: SettingsService.screenCornerRadius === 0
                    onToggled: checked => SettingsService.set(
                        "screenCornerRadius", checked ? 0 : Theme.screenRadius)
                }
            }

            // Locked in one capsule, where the sides sit on its band.
            SettingRow {
                label: Tr.t("Sides")
                reading: SettingsService.barSides === "bare"
                    ? Tr.t("The icons on the wallpaper")
                    : Tr.t("Each group in a capsule")
                locked: SettingsService.barStyle === "island" || SettingsService.barStyle === "bezel"
                reason: Tr.t("In one island the sides sit on its band")

                SegmentedControl {
                    options: [
                        { id: "capsule", label: Tr.t("In capsules") },
                        { id: "bare", label: Tr.t("On the wallpaper") }
                    ]
                    current: SettingsService.barSides
                    onSelected: id => SettingsService.set("barSides", id)
                }
            }

            SettingRow {
                label: Tr.t("On every screen")
                reading: SettingsService.barEverywhere
                    ? Tr.t("One on each, and the one you are on is the live one")
                    : Tr.t("Only on the screen you are on")
                locked: Quickshell.screens.length < 2
                reason: Tr.t("Only one screen is on")

                ToggleSwitch {
                    checked: SettingsService.barEverywhere
                    onToggled: checked => SettingsService.set("barEverywhere", checked)
                }
            }

            SettingRow {
                label: Tr.t("Hide until pointed at")

                ToggleSwitch {
                    checked: SettingsService.barAutohide
                    onToggled: checked => SettingsService.set("barAutohide", checked)
                }
            }
        }

        SettingGroup {
            title: Tr.t("Scale")
            note: Tr.t("The bar itself is the preview: it repaints over this window as the sliders move.")
            hint: Tr.t("Everything on the bar scales with its height. The top margin is the gap to the screen edge (the island ignores it in notch mode), and the side margin is the inset from the left and right edges. Override height, margins and corner radii per monitor in Displays → The screen.")

            SettingSlider {
                label: Tr.t("Bar height")
                value: SettingsService.barHeight
                from: 24
                to: 48
                unit: " px"
                onMoved: value => SettingsService.set("barHeight", Math.round(value))
            }

            SettingSlider {
                label: Tr.t("Top margin")
                value: SettingsService.barMargin
                from: 0
                to: 36
                unit: " px"
                onMoved: value => SettingsService.set("barMargin", Math.round(value))
            }

            SettingSlider {
                label: Tr.t("Side margin")
                value: SettingsService.barSideMargin
                from: 0
                to: 48
                unit: " px"
                onMoved: value => SettingsService.set("barSideMargin", Math.round(value))
            }

            SettingSlider {
                label: Tr.t("Chip padding")
                note: Tr.t("Space between the bar's icons and their capsule edges, helpful with larger icons.")
                value: SettingsService.chipPadding
                from: 4
                to: 16
                stepSize: 1
                unit: " px"
                onMoved: value => SettingsService.set("chipPadding", Math.round(value))
            }

            SettingSlider {
                label: Tr.t("Vertical padding")
                note: Tr.t("Space above and below the bar's icons inside their capsules.")
                value: SettingsService.chipPaddingY
                from: 0
                to: 12
                stepSize: 1
                unit: " px"
                onMoved: value => SettingsService.set("chipPaddingY", Math.round(value))
            }

            SettingSlider {
                label: Tr.t("Capsule corner radius")
                value: SettingsService.barRadius >= 0
                    ? SettingsService.barRadius
                    : Math.round(SettingsService.barHeight / 2)
                from: 0
                to: 24
                stepSize: 2
                unit: " px"
                reading: SettingsService.barRadius >= 0
                    ? `${SettingsService.barRadius} px`
                    : Tr.t("Theme")
                onMoved: value => SettingsService.set("barRadius", Math.round(value / 2) * 2)
            }

            SettingRow {
                visible: SettingsService.barRadius >= 0
                label: Tr.t("Follow design system radius")
                reading: Tr.t("Match the active design system's capsule shape")

                PillButton {
                    text: Tr.t("Follow theme")
                    implicitHeight: 28
                    onClicked: SettingsService.set("barRadius", -1)
                }
            }
        }

        SettingGroup {
            title: Tr.t("Look")
            note: Tr.t("What the bar and the island are made of.")
            hint: Tr.t("Classic is solid black, Glass the terminal's tinted ground over a blur of the wallpaper, and Liquid a clear frosted pane that lets the wallpaper's own colours through. The island is always the bar's.")

            GroundRow {
                key: "surfaceStyle"
            }

            SettingSlider {
                label: Tr.t("Background opacity")
                value: SettingsService.barOpacity
                from: 35
                to: 100
                stepSize: 5
                unit: "%"
                locked: SettingsService.gameMode
                reason: Tr.t("Turn off game mode first")
                onMoved: value => SettingsService.set(
                    "barOpacity", Math.round(value / 5) * 5)
            }

            SettingRow {
                label: Tr.t("Accent border")
                reading: SettingsService.barAccentBorder
                    ? Tr.t("Tinted with the accent colour") : Tr.t("Neutral hairline")
                locked: SettingsService.gameMode
                reason: Tr.t("Turn off game mode first")

                ToggleSwitch {
                    checked: SettingsService.barAccentBorder
                    onToggled: checked => SettingsService.set("barAccentBorder", checked)
                }
            }

            SettingRow {
                label: Tr.t("Shadow")
                reading: SettingsService.barShadow
                    ? Tr.t("Lifted off the wallpaper") : Tr.t("Flat")

                ToggleSwitch {
                    checked: SettingsService.barShadow
                    onToggled: checked => SettingsService.set("barShadow", checked)
                }
            }
        }
    }

    // ── LAYOUT ──────────────────────────────────────────────────────────────

    ModulesPart {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "layout"
    }

    // The tray items the applications have now, to leave out of the bar.
    SettingGroup {
        visible: root.tab === "layout" && TrayService.all.length > 0
        title: Tr.t("Tray")
        note: Tr.t("The applications that are showing a tray icon.")

        Repeater {
            model: ScriptModel {
                objectProp: "id"
                values: TrayService.all
            }

            SettingRow {
                id: trayRow

                required property var modelData
                readonly property bool shown: Array.from(SettingsService.trayHidden ?? [])
                    .indexOf(trayRow.modelData.id) < 0

                label: trayRow.modelData.tooltipTitle || trayRow.modelData.title || trayRow.modelData.id
                reading: trayRow.modelData.id

                ToggleSwitch {
                    checked: trayRow.shown
                    onToggled: checked => {
                        const rest = Array.from(SettingsService.trayHidden ?? [])
                            .filter(id => id !== trayRow.modelData.id)
                        SettingsService.set("trayHidden", checked ? rest : rest.concat([trayRow.modelData.id]))
                    }
                }
            }
        }
    }

    // ── WORKSPACES ──────────────────────────────────────────────────────────

    SettingGroup {
        visible: root.tab === "workspaces"
        title: Tr.t("Workspaces")
        note: Tr.t("The shown workspaces are always drawn; the rest, up to the available count, appear only while they have windows.")

        SettingBlock {
            WorkspaceStyles {
                Layout.fillWidth: true
            }
        }

        SettingRow {
            label: Tr.t("Applications")
            reading: SettingsService.workspaceApps
                ? Tr.t("The focused workspace's icons after its mark")
                : Tr.t("The marks alone")

            ToggleSwitch {
                checked: SettingsService.workspaceApps
                onToggled: checked => SettingsService.set("workspaceApps", checked)
            }
        }

        SettingRow {
            label: Tr.t("Numbers while Super is held")
            reading: SettingsService.workspaceNumbersOnSuper
                ? Tr.t("Holding Super shows each workspace's number")
                : Tr.t("The style stays as it is")

            ToggleSwitch {
                checked: SettingsService.workspaceNumbersOnSuper
                onToggled: checked => SettingsService.set("workspaceNumbersOnSuper", checked)
            }
        }

        SettingSlider {
            label: Tr.t("Workspaces shown")
            value: HyprlandService.slots
            from: 1
            to: HyprlandService.maximum
            onMoved: value => SettingsService.set("workspaceCount", Math.round(value))
        }

        SettingSlider {
            label: Tr.t("Workspaces available")
            // Per screen, each screen has ten.
            value: HyprlandService.maximum
            from: 4
            to: HyprlandService.perScreen ? 10 : 20
            onMoved: value => {
                const max = Math.round(value)
                SettingsService.set("workspaceMax", max)
                // The ceiling cannot end up below the floor.
                if (SettingsService.workspaceCount > max)
                    SettingsService.set("workspaceCount", max)
            }
        }

        SettingRow {
            label: Tr.t("Workspace numbers")
            reading: SettingsService.workspaceNumbers === "real"
                ? Tr.t("Every workspace shows its own number: 23 reads as 23")
                : Tr.t("A screen numbers its own ten from 1")
            locked: !HyprlandService.perScreen
            reason: Tr.t("Only with one set of workspaces for each screen")

            SegmentedControl {
                options: [
                    { id: "block", label: Tr.t("From 1") },
                    { id: "real", label: Tr.t("Real") }
                ]
                current: SettingsService.workspaceNumbers
                onSelected: id => SettingsService.set("workspaceNumbers", id)
            }
        }

        SettingRow {
            label: Tr.t("With more screens")
            reading: HyprlandService.perScreen
                ? Tr.t("Ten for each screen: the main one 1–10, the next 11–20")
                : Tr.t("Every screen shares the same ten")
            locked: Quickshell.screens.length < 2
            reason: Tr.t("Only one screen is on")

            SegmentedControl {
                options: [
                    { id: "shared", label: Tr.t("Shared") },
                    { id: "screen", label: Tr.t("Per screen") }
                ]
                current: SettingsService.workspaceMode
                onSelected: id => SettingsService.set("workspaceMode", id)
            }
        }
    }
}
