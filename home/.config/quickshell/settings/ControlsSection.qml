// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   C O N T R O L S   S E C T I O N                                        │
// │   control centre · its grid, and the buttons over it                     │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../theme"
import "../services"
import "../components"
import "../bar/island/controls"

// The control centre: its grid's size (also under the island while
// arranging), the way into arranging it and back to its default, and the
// buttons of its top row. A toggles or shortcuts block picks what it carries
// in `BlockInspector`.
SettingsSection {
    id: root

    // Unused: this page has no parts, but `SettingsPanel` sets it on all pages.
    property string tab: ""

    // `SettingsPanel` opens the control centre, then closes the window.
    signal arranging()

    SettingGroup {
        title: Tr.t("Sound")
        note: Tr.t("What the volume sliders reach.")
        hint: Tr.t("Above 100 % the sound is amplified and can distort. The sliders, the volume key and the volume command all stop at the same place.")

        SettingRow {
            label: Tr.t("Volume above 100 %")
            reading: SettingsService.volumeMax > 100
                ? Tr.t("The sliders go to 150 %") : Tr.t("The sliders stop at 100 %")

            ToggleSwitch {
                checked: SettingsService.volumeMax > 100
                onToggled: checked => SettingsService.set("volumeMax", checked ? 150 : 100)
            }
        }
    }

    SettingGroup {
        title: Tr.t("The panel")
        note: Tr.t("A grid of the size chosen here, arranged on the panel itself.")
        hint: Tr.t("Edit shows the grid, its columns and rows under the island, and a card of every block under them. Drag a block onto the cells, pull a corner or scroll to resize it, and drop it on the card to remove it; a click on a toggles or shortcuts block chooses what it carries. Columns come and go on both sides alike, so the blocks stay centred. Escape leaves, and the right button on the panel enters or leaves without opening settings.")

        // The same picker as under the island while arranging.
        SettingRow {
            label: Tr.t("Size")
            reading: Tr.t("Click the cell that should be the grid's corner")

            GridSize {
                bare: true
            }
        }

        SettingRow {
            label: Tr.t("Arrange the control centre")

            Row {
                spacing: 8

                PillButton {
                    text: Tr.t("Default layout")
                    implicitHeight: 30
                    onClicked: ControlsService.restore()
                }

                PillButton {
                    text: Tr.t("Edit")
                    implicitHeight: 30
                    onClicked: {
                        ControlsService.edit(true)
                        root.arranging()
                    }
                }
            }
        }
    }

    SettingGroup {
        title: Tr.t("Scale & surface")
        note: Tr.t("Tune the control centre's cell size, spacing, padding, corners and opacity independently of the design system.")
        hint: Tr.t("Column width and row height scale every block and the arranging grid together. Leave padding, corner radius or opacity on Auto to follow the rest of the shell.")

        SettingSlider {
            label: Tr.t("Column width")
            value: SettingsService.centreCellWidth
            from: 100
            to: 180
            stepSize: 4
            unit: " px"
            reading: `${SettingsService.centreCellWidth} px · ${ControlsService.panelWidth}w`
            onMoved: value => SettingsService.set("centreCellWidth", Math.round(value / 4) * 4)
        }

        SettingSlider {
            label: Tr.t("Row height")
            value: SettingsService.centreCellHeight
            from: 48
            to: 88
            stepSize: 4
            unit: " px"
            reading: `${SettingsService.centreCellHeight} px · ${ControlsService.panelHeight}h`
            onMoved: value => SettingsService.set("centreCellHeight", Math.round(value / 4) * 4)
        }

        SettingSlider {
            label: Tr.t("Block spacing")
            value: SettingsService.centreSpacing
            from: 4
            to: 24
            stepSize: 2
            unit: " px"
            onMoved: value => SettingsService.set("centreSpacing", Math.round(value / 2) * 2)
        }

        SettingSlider {
            label: Tr.t("Panel padding")
            value: SettingsService.centrePadding > 0
                ? SettingsService.centrePadding : Theme.panelPadding
            from: 8
            to: 36
            stepSize: 2
            unit: " px"
            reading: SettingsService.centrePadding > 0
                ? `${SettingsService.centrePadding} px`
                : Tr.t("Auto · %1 px").arg(Theme.panelPadding)
            onMoved: value => SettingsService.set("centrePadding", Math.round(value / 2) * 2)
        }

        SettingRow {
            visible: SettingsService.centrePadding > 0
            label: Tr.t("Automatic padding")
            reading: Tr.t("Follows the shell's panel padding")

            PillButton {
                text: Tr.t("Auto")
                implicitHeight: 28
                onClicked: SettingsService.set("centrePadding", 0)
            }
        }

        SettingSlider {
            label: Tr.t("Surface opacity")
            value: SettingsService.centreOpacity > 0
                ? SettingsService.centreOpacity : SettingsService.barOpacity
            from: 35
            to: 100
            stepSize: 5
            unit: "%"
            locked: SettingsService.gameMode
            reason: Tr.t("Turn off game mode first")
            reading: SettingsService.centreOpacity > 0
                ? `${SettingsService.centreOpacity}%`
                : Tr.t("Bar · %1%").arg(SettingsService.barOpacity)
            onMoved: value => SettingsService.set("centreOpacity", Math.round(value / 5) * 5)
        }

        SettingRow {
            visible: SettingsService.centreOpacity > 0
            label: Tr.t("Follow bar opacity")
            reading: Tr.t("Match the bar's background opacity")

            PillButton {
                text: Tr.t("Follow bar")
                implicitHeight: 28
                onClicked: SettingsService.set("centreOpacity", 0)
            }
        }

        SettingSlider {
            label: Tr.t("Corner radius")
            value: SettingsService.centreRadius >= 0
                ? SettingsService.centreRadius
                : (SettingsService.islandPanelRadius >= 0
                    ? SettingsService.islandPanelRadius : Theme.radiusLarge)
            from: 0
            to: 36
            stepSize: 2
            unit: " px"
            reading: SettingsService.centreRadius >= 0
                ? `${SettingsService.centreRadius} px`
                : Tr.t("Follow island")
            onMoved: value => SettingsService.set("centreRadius", Math.round(value / 2) * 2)
        }

        SettingRow {
            visible: SettingsService.centreRadius >= 0
            label: Tr.t("Follow island corner radius")
            reading: Tr.t("Match expanded island panels")

            PillButton {
                text: Tr.t("Follow island")
                implicitHeight: 28
                onClicked: SettingsService.set("centreRadius", -1)
            }
        }

        SettingRow {
            visible: SettingsService.centreCellWidth !== 140
                || SettingsService.centreCellHeight !== 64
                || SettingsService.centreSpacing !== 12
                || SettingsService.centrePadding !== 0
                || SettingsService.centreOpacity !== 0
                || SettingsService.centreRadius !== -1
            label: Tr.t("Reset scale & surface")
            reading: Tr.t("Keeps your arranged blocks and grid size")

            PillButton {
                text: Tr.t("Reset")
                implicitHeight: 28
                onClicked: SettingsService.resetKeys([
                    "centreCellWidth", "centreCellHeight", "centreSpacing",
                    "centrePadding", "centreOpacity", "centreRadius"
                ])
            }
        }
    }

    SettingGroup {
        title: Tr.t("The controls grid")
        note: Tr.t("Right-click the control centre to arrange its blocks and toggles.")
    }

    // ── THE TOP ROW ─────────────────────────────────────────────────────────

    SettingGroup {
        title: Tr.t("The top row")
        note: Tr.t("Small buttons over the grid, on the right; the time and the battery go on the left. With none of them, there is no row.")

        SettingBlock {
            TopRowEditor {
                Layout.fillWidth: true
            }
        }
    }
}
