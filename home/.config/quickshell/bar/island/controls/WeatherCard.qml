// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   W E A T H E R   C A R D                                                │
// │   weather · now and the rest of the day                                  │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import "../../../theme"
import "../../../services"
import "../../../components"

// Current conditions and the next few hours from wttr.in, which geolocates by
// IP, so the location is shown as part of the reading.
//
// One row: a single line. Two rows: now. Three: the rest of the day below it.
// Four columns: the two side by side.
Card {
    id: root

    property int cols: 2
    property int rows: 3

    readonly property bool oneLine: root.rows <= 1
    readonly property bool beside: root.cols >= 4 && root.rows <= 2
    readonly property bool showAhead: !root.oneLine && (root.rows >= 3 || root.beside)

    readonly property color conditionTint: {
        if (!WeatherService.available)
            return Theme.accent
        const text = `${WeatherService.icon} ${WeatherService.description}`.toLowerCase()
        if (/rain|drizzle|shower|storm|thunder/.test(text))
            return Theme.blue
        if (/snow|sleet|ice|frost|blizzard/.test(text))
            return "#9bd5ff"
        if (/clear|sun|sunny|fair/.test(text))
            return Theme.yellow
        return Theme.accent
    }

    // A tap opens the weather: the dashboard's tab, or the weather card.
    signal panelRequested(string panel)

    Component.onCompleted: WeatherService.subscribe()
    Component.onDestruction: WeatherService.release()

    // Atmospheric corner radial-like glow wash tinted by condition or accent.
    ClippingRectangle {
        anchors.fill: parent
        anchors.margins: -root.padding + Math.max(1, root.border.width)
        radius: Math.max(0, root.radius - root.border.width)
        color: "transparent"

        Item {
            id: glowSource
            anchors.fill: parent
            visible: false
            layer.enabled: Theme.lively

            Rectangle {
                width: Math.max(120, parent.width * 0.56)
                height: width
                x: -width * 0.28
                y: -height * 0.36
                radius: width / 2
                color: root.conditionTint
                opacity: 0.26
            }

            Rectangle {
                width: Math.max(88, parent.width * 0.36)
                height: width
                x: parent.width - width * 0.65
                y: parent.height - height * 0.55
                radius: width / 2
                color: root.conditionTint
                opacity: 0.14
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: glowSource
            visible: Theme.lively
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 48
            blur: 1.0
        }
    }

    HoverHandler { cursorShape: Qt.PointingHandCursor }

    TapHandler {
        gesturePolicy: TapHandler.ReleaseWithinBounds
        // With no reading there is no detail to open, and the control centre
        // would close on nothing.
        onTapped: if (WeatherService.available) root.panelRequested("weather")
    }

    // ── LINE ────────────────────────────────────────────────────────────────

    RowLayout {
        anchors.fill: parent
        visible: root.oneLine
        spacing: 10

        Text {
            text: WeatherService.available ? WeatherService.glyph : "󰅤"
            font.family: Theme.fontMono
            font.pixelSize: 22
            color: weatherArt1.shown ? "transparent" : root.conditionTint

            WeatherArt {
                id: weatherArt1

                name: WeatherService.available ? WeatherService.icon : ""
            }
        }

        Text {
            text: WeatherService.available ? `${WeatherService.temperature}°` : "—"
            font.family: Theme.fontFamily
            font.pixelSize: 21
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
            color: Theme.text
        }

        Text {
            Layout.fillWidth: true
            text: WeatherService.available
                ? Tr.t("%1  ·  feels %2°").arg(WeatherService.description).arg(WeatherService.feelsLike)
                : Tr.t("No reading")
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
        }

        Rectangle {
            visible: WeatherService.available
            implicitWidth: hiLoLine.implicitWidth + 14
            implicitHeight: 20
            radius: height / 2
            color: Qt.alpha(root.conditionTint, 0.14)
            border.color: Qt.alpha(root.conditionTint, 0.28)
            border.width: 1

            Text {
                id: hiLoLine
                anchors.centerIn: parent
                text: `${WeatherService.high}° / ${WeatherService.low}°`
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeLabel
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
                color: Theme.text
            }
        }
    }

    // ── CARD ────────────────────────────────────────────────────────────────

    GridLayout {
        anchors.fill: parent
        visible: !root.oneLine
        columns: root.beside ? 2 : 1
        rowSpacing: 10
        columnSpacing: 16

        // ── NOW ─────────────────────────────────────────────────────────────

        RowLayout {
            Layout.fillWidth: true
            // Side by side, equal preferred widths so the two halves split the
            // card evenly.
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 12

            Text {
                text: WeatherService.available ? WeatherService.glyph : "󰅤"
                font.family: Theme.fontMono
                font.pixelSize: 40
                color: weatherArt2.shown ? "transparent" : root.conditionTint

                WeatherArt {
                    id: weatherArt2

                    name: WeatherService.available ? WeatherService.icon : ""
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: WeatherService.available
                            ? `${WeatherService.temperature}°`
                            : "—"
                        font.family: Theme.fontFamily
                        font.pixelSize: 31
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                        color: Theme.text
                    }

                    // Pushed to the far edge.
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        visible: WeatherService.available
                        implicitWidth: hiLoCard.implicitWidth + 14
                        implicitHeight: 20
                        radius: height / 2
                        color: Qt.alpha(root.conditionTint, 0.14)
                        border.color: Qt.alpha(root.conditionTint, 0.28)
                        border.width: 1

                        Text {
                            id: hiLoCard
                            anchors.centerIn: parent
                            text: `${WeatherService.high}° / ${WeatherService.low}°`
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            font.weight: Font.DemiBold
                            font.features: { "tnum": 1 }
                            color: Theme.text
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: WeatherService.available
                        ? Tr.t("%1  ·  feels %2°").arg(WeatherService.description).arg(WeatherService.feelsLike)
                        : Tr.t("No reading")
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.textMuted
                }

                // Location and age share the line under the conditions to save
                // a row for the calendar in the same column.
                Text {
                    Layout.fillWidth: true
                    visible: WeatherService.available
                    text: `󰍎 ${WeatherService.place}, ${WeatherService.region}`
                        + `  ·  ${WeatherService.age}`
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                    opacity: 0.78
                }
            }
        }

        // Only when stacked: keeps the hours at the bottom of the card.
        Item {
            Layout.fillHeight: true
            visible: !root.beside
        }

        // ── REST OF THE DAY ─────────────────────────────────────────────────

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: root.beside ? Qt.AlignVCenter : Qt.AlignBottom
            implicitHeight: aheadRow.implicitHeight + 12
            radius: Theme.radiusSmall
            color: Qt.rgba(1, 1, 1, 0.04)
            border.color: Theme.hairline
            border.width: 1
            visible: root.showAhead && WeatherService.ahead.length > 0

            RowLayout {
                id: aheadRow
                anchors.fill: parent
                anchors.margins: 6
                spacing: 4

                Repeater {
                    model: ScriptModel {
                        values: WeatherService.ahead
                    }

                    // A filling Item holding a centred Column: `Layout.fillWidth`
                    // and `Layout.alignment` on the same item conflict, since an
                    // alignment stops the layout from resizing it.
                    Item {
                        id: block

                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: stack.implicitHeight

                        Column {
                            id: stack

                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                // Marks hours past midnight, so 21, 0, 3, 6 doesn't
                                // read as a broken sort.
                                text: {
                                    const hour = `${block.modelData.hour}`.padStart(2, "0")
                                    return block.modelData.tomorrow ? `${hour}:00⁺` : `${hour}:00`
                                }
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeLabel
                                font.features: { "tnum": 1 }
                                color: Theme.textMuted
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: block.modelData.glyph
                                font.family: Theme.fontMono
                                font.pixelSize: 16
                                color: weatherArt3.shown ? "transparent" : Theme.text

                                WeatherArt {
                                    id: weatherArt3

                                    name: block.modelData.icon ?? ""
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: `${block.modelData.temperature}°`
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Bold
                                font.features: { "tnum": 1 }
                                color: Theme.text
                            }

                            // Only when there is some chance of rain.
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: block.modelData.rain >= 20
                                text: `${block.modelData.rain}%`
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeLabel
                                font.features: { "tnum": 1 }
                                color: Theme.blue
                            }
                        }
                    }
                }
            }
        }
    }
}
