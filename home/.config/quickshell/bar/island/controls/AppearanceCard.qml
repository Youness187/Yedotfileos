// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   A P P E A R A N C E   C A R D                                          │
// │   current wallpaper · opens the appearance panel                         │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import QtQuick.Layouts
import Quickshell.Widgets

import "../../../theme"
import "../../../services"
import "../../../components"

// Shows the current wallpaper, a quick palette swatch row, an interactive
// shell mood pill, and opens the appearance panel.
ClippingRectangle {
    id: root

    signal requested()

    readonly property var moodOrder: ["spatial", "aurora", "frosted", "obsidian"]
    readonly property var quickPalettes: [
        "adaptive", "m3_expressive_violet", "t3_code", "oled_pure",
        "macos_sequoia", "fluent_dark", "eclipse"
    ]
    readonly property var activeSystem:
        ThemeService.designSystemOf(SettingsService.designSystem)
        ?? SettingsService.designSystems[0]
    readonly property string moodLabel: {
        const entry = SettingsService.shellMoods.find(m => m.id === Theme.shellMood)
        return entry ? Tr.t(entry.label) : Tr.t("Spatial")
    }

    function cycleMood(): void {
        const current = SettingsService.shellMood || "spatial"
        const idx = root.moodOrder.indexOf(current)
        const next = root.moodOrder[(idx + 1) % root.moodOrder.length]
        SettingsService.set("shellMood", next)
    }

    function swatchColor(paletteId: string): color {
        if (paletteId === "adaptive")
            return ThemeService.adaptiveSwatches[2] ?? Theme.accent
        const palette = Palettes.byId(paletteId)
        return palette?.colors?.accent ?? Theme.accent
    }

    contentUnderBorder: true
    radius: Theme.radiusMedium
    color: Theme.surfaceIn(QsWindow.window)
    border.color: mouse.containsMouse ? Theme.accent : Theme.borderIn(QsWindow.window)
    border.width: 1

    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: WallpaperService.currentWallpaper !== ""
            ? `file://${WallpaperService.currentWallpaper}` : ""
        visible: source != "" && status === Image.Ready
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 560
        sourceSize.height: 320
        scale: mouse.containsMouse ? 1.04 : 1

        Behavior on scale {
            NumberAnimation { duration: Theme.durationMedium; easing.type: Theme.easing }
        }
    }

    // Crisp 1px top specular highlight over the photograph.
    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: 1
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        height: 1
        visible: Theme.lively

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.specularLine }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // The label and quick swatch row sit on a deepened gradient scrim.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 92
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.42; color: Theme.scrim }
            GradientStop { position: 1.0; color: Theme.island }
        }
    }

    // Full-card click target declared BEFORE child buttons so swatches and the
    // mood pill reliably intercept their own clicks.
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.requested()
    }

    // Interactive Theme System pill (top-left).
    Rectangle {
        id: systemPill

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: 10
        implicitWidth: systemRow.implicitWidth + 16
        implicitHeight: 24
        radius: Theme.isWindows11 ? Theme.radiusSmall : height / 2
        color: systemMouse.containsMouse
            ? Qt.rgba(0.08, 0.10, 0.16, 0.86)
            : Qt.rgba(0.04, 0.05, 0.09, 0.68)
        border.color: systemMouse.containsMouse
            ? Theme.accentHover : Qt.rgba(1, 1, 1, 0.20)
        border.width: 1
        scale: systemMouse.pressed ? 0.95 : 1.0

        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }
        Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

        Row {
            id: systemRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.activeSystem.icon
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: Theme.accentHover
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.activeSystem.shortLabel
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                color: Theme.scrimText
            }
        }

        MouseArea {
            id: systemMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ThemeService.cycleDesignSystem(false)
        }
    }

    // Interactive Shell Mood pill (top-right).
    Rectangle {
        id: moodPill

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        implicitWidth: moodRow.implicitWidth + 16
        implicitHeight: 24
        radius: height / 2
        color: moodMouse.containsMouse
            ? Qt.rgba(0.08, 0.10, 0.16, 0.86)
            : Qt.rgba(0.04, 0.05, 0.09, 0.68)
        border.color: moodMouse.containsMouse
            ? Theme.accentHover : Qt.rgba(1, 1, 1, 0.20)
        border.width: 1
        scale: moodMouse.pressed ? 0.95 : 1.0

        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }
        Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

        Row {
            id: moodRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.shellMood === "aurora" ? "󰖨"
                    : (Theme.shellMood === "frosted" ? "󰖘"
                        : (Theme.shellMood === "obsidian" ? "󰽥" : "󰏘"))
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: Theme.accentHover
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.moodLabel
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                color: Theme.scrimText
            }
        }

        MouseArea {
            id: moodMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cycleMood()
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 12
        spacing: 8

        // Compact quick palette swatch row.
        Row {
            id: swatchRow
            spacing: 7

            Repeater {
                model: root.quickPalettes

                Item {
                    id: swatchSlot

                    required property string modelData
                    readonly property bool selected: ThemeService.activeId === swatchSlot.modelData

                    width: 18
                    height: 18

                    Rectangle {
                        anchors.centerIn: parent
                        width: swatchSlot.selected ? 18 : 14
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.color: swatchSlot.selected ? Theme.scrimText : "transparent"
                        border.width: swatchSlot.selected ? 1.5 : 0

                        Behavior on width { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 12
                            height: 12
                            radius: 6
                            color: root.swatchColor(swatchSlot.modelData)
                            border.color: swatchSlot.modelData === "adaptive"
                                ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.25)
                            border.width: 1
                            scale: swatchMouse.containsMouse ? 1.18 : 1.0

                            Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }
                        }
                    }

                    MouseArea {
                        id: swatchMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ThemeService.setTheme(swatchSlot.modelData)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColorSwatch {
                Layout.alignment: Qt.AlignVCenter
                swatchSize: 11
                colors: ThemeService.activeId === "adaptive"
                    ? ThemeService.adaptiveSwatches
                    : (Palettes.byId(ThemeService.activeId)?.swatches ?? ThemeService.adaptiveSwatches)
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: Tr.t("Appearance")
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                    color: Theme.scrimText
                }

                Text {
                    Layout.fillWidth: true
                    text: Tr.t(Theme.activeName)
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.scrimText
                    opacity: 0.78
                }
            }

            Text {
                Layout.alignment: Qt.AlignVCenter
                text: "󰅂"
                font.family: Theme.fontMono
                font.pixelSize: 14
                color: mouse.containsMouse ? Theme.accentHover : Theme.scrimText
                opacity: mouse.containsMouse ? 1 : 0.75

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
            }
        }
    }
}
