// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   O S D   L A Y E R                                                      │
// │   transient events · icon, level bar and reading                         │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell

import "../../theme"

// One layer for every ephemeral event. Volume, brightness and battery differ
// only in the icon, the reading and whether there is a level to draw.
//
// Centred as a group with a fixed-width track rather than stretched edge to
// edge, which would push the icon and the reading out to the ends.
Item {
    id: root

    property string icon: ""
    property string label: ""
    property real progress: -1

    readonly property bool hasLevel: root.progress >= 0

    // Crisp 1px top specular highlight centered over the readout lane.
    Rectangle {
        y: (parent.height - Theme.capsuleHeight) / 2 + 1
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

    Row {
        anchors.centerIn: parent
        spacing: 10

        // Glowing icon halo/chip.
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: 22

            Rectangle {
                anchors.centerIn: parent
                width: 26
                height: 26
                radius: 13
                color: Theme.accentGlow
                opacity: Theme.lively ? 0.30 : 0
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.accentWash
                border.color: Qt.alpha(Theme.accent, 0.35)
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: root.icon
                    font.family: Theme.fontMono
                    font.pixelSize: Math.round(13 * Theme.iconScale)
                    color: Theme.accentHover
                }
            }
        }

        // The bar carries the magnitude; the number is only for confirming it.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.hasLevel
            width: 128
            height: 7
            radius: height / 2
            color: Theme.surfaceHoverIn(QsWindow.window)
            border.color: Theme.lively ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
            border.width: Theme.lively ? 1 : 0

            Rectangle {
                readonly property real clamped: Math.min(1, Math.max(0, root.progress))
                anchors.verticalCenter: parent.verticalCenter
                x: 0
                width: clamped > 0 ? Math.max(parent.height, parent.width * clamped) : 0
                height: parent.height
                radius: height / 2

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.darker(Theme.accent, 1.12) }
                    GradientStop { position: 0.65; color: Theme.accent }
                    GradientStop { position: 1.0; color: Theme.accentHover }
                }

                Behavior on width {
                    NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
                }

                // Bright leading tip highlight.
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4
                    height: 4
                    radius: 2
                    visible: Theme.lively && parent.width >= 8
                    color: Theme.accentText
                    opacity: 0.72
                }
            }
        }

        // Tabular readout pill so shifting digit widths never jitter the group.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(40, reading.implicitWidth + 14)
            height: 20
            radius: height / 2
            color: Theme.surfaceElevated
            border.color: Theme.lively ? Theme.specularLine : "transparent"
            border.width: Theme.lively ? 1 : 0

            Text {
                id: reading
                anchors.centerIn: parent
                text: root.label
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel + 1
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
                color: Theme.text
            }
        }
    }
}
