// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S L I D E R   R O W                                                    │
// │   a level control · icon, track and reading                              │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import QtQuick.Layouts
import QtQuick.Controls

import "../theme"

// The track is the control: it is dragged directly, and the icon sitting
// inside it is the target for muting rather than a separate button.
Item {
    id: root

    property string icon: ""
    property int value: 0
    property int from: 0
    property int to: 100

    // What the reading is counted in.
    property string unit: "%"
    property bool available: true
    property bool dimmed: false

    // A chevron at the end that opens more, as Wi-Fi's tile does. The drag
    // stops short of it.
    property bool expandable: false

    signal moved(int value)
    signal iconClicked()
    signal expandClicked()

    implicitHeight: 42

    Rectangle {
        id: track

        anchors.fill: parent
        radius: (Theme.isWindows11 || Theme.isT3Code) ? Theme.radiusMedium : height / 2
        color: Theme.isOled ? "#000000"
            : (Theme.isMaterial3 ? Theme.m3PrimaryContainer : Theme.surfaceIn(QsWindow.window))
        border.color: Theme.isOled ? "#222228"
            : (slider.hovered || slider.pressed || iconArea.containsMouse
                ? (Theme.useSpecularChrome ? Theme.specularLine : Theme.borderIn(QsWindow.window))
                : Theme.borderIn(QsWindow.window))
        border.width: Theme.isMaterial3 ? 0 : 1
        opacity: root.available ? 1 : 0.45

        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

        // Subtle vertical depth wash across the track shell.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            visible: Theme.useSpecularChrome
            radius: Math.max(0, parent.radius - 1)

            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.cardWashTop }
                GradientStop { position: 1.0; color: Theme.cardWashBottom }
            }
        }

        // Fill behind everything: the whole row is the track.
        Rectangle {
            id: fill

            readonly property real usable: Math.max(0, parent.width - 2)
            readonly property real minSpan: Math.max(0, parent.height - 2)

            anchors.left: parent.left
            anchors.leftMargin: Theme.isMaterial3 ? 0 : 1
            anchors.top: parent.top
            anchors.topMargin: Theme.isMaterial3 ? 0 : 1
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.isMaterial3 ? 0 : 1
            width: Math.min(fill.usable, Math.max(fill.minSpan, fill.usable * slider.position))
            radius: Theme.isWindows11 ? Math.max(2, track.radius - 1) : height / 2
            color: root.dimmed
                ? (Theme.isMaterial3 ? Theme.m3SurfaceContainerHighest : Theme.surfaceHoverIn(QsWindow.window))
                : Theme.accent
            opacity: root.dimmed ? 0.95 : 0.96

            gradient: (!root.dimmed && Theme.useSpecularChrome) ? activeFillGradient : null

            Gradient {
                id: activeFillGradient
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.darker(Theme.accent, 1.14) }
                GradientStop { position: 0.65; color: Theme.accent }
                GradientStop { position: 1.0; color: Theme.accentHover }
            }

            Behavior on width {
                NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
            }
            Behavior on color { ColorAnimation { duration: Theme.durationFast } }

            // Soft specular edge along the top of the active fill.
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 1
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Math.max(8, parent.radius * 0.7)
                anchors.rightMargin: Math.max(8, parent.radius * 0.7)
                height: 1
                visible: !root.dimmed && Theme.useSpecularChrome

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.28) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Leading handle: tall pill in M3 Expressive, glowing halo knob in Spatial.
            Item {
                anchors.right: parent.right
                anchors.rightMargin: Theme.isMaterial3 ? 6 : 4
                anchors.verticalCenter: parent.verticalCenter
                width: 24
                height: 24
                visible: !root.dimmed && root.available

                Rectangle {
                    anchors.centerIn: parent
                    width: slider.pressed ? 24 : 20
                    height: width
                    radius: width / 2
                    color: Theme.accentGlow
                    opacity: Theme.useAmbientGlow && (slider.hovered || slider.pressed) ? 0.65 : 0

                    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
                    Behavior on width { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Theme.isMaterial3 ? 5 : 4
                    height: Theme.isMaterial3 ? 22 : (slider.pressed ? 18 : 14)
                    radius: width / 2
                    color: Theme.accentText
                    opacity: Theme.isMaterial3 ? 0.95 : (slider.hovered || slider.pressed ? 0.92 : 0.42)

                    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
                    Behavior on height { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }
                }
            }
        }

        // Crisp 1px top specular highlight on the track rim.
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Math.max(10, parent.radius * 0.7)
            anchors.rightMargin: Math.max(10, parent.radius * 0.7)
            height: 1
            visible: Theme.useSpecularChrome

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Theme.specularLine }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 13
            anchors.rightMargin: 10
            spacing: 8

            Text {
                Layout.preferredWidth: 18
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                text: root.icon
                font.family: Theme.fontMono
                font.pixelSize: Math.round(15 * Theme.iconScale)
                color: root.dimmed ? Theme.textMuted : Theme.accentText
            }

            Item { Layout.fillWidth: true }

            // Tabular value pill so the readout holds alignment and stays crisp
            // whether the fill is short or at 100%.
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: Math.max(40, reading.implicitWidth + 14)
                implicitHeight: 22
                radius: (Theme.isWindows11 || Theme.isT3Code) ? Theme.radiusSmall : height / 2
                color: Theme.isOled ? "#000000"
                    : (root.dimmed
                        ? (Theme.isMaterial3 ? Theme.m3SurfaceContainer : Qt.rgba(1, 1, 1, 0.05))
                        : (Theme.isMaterial3 ? Theme.m3SurfaceContainerHigh : Qt.rgba(0, 0, 0, 0.24)))
                border.color: Theme.isOled ? "#26262e"
                    : ((root.dimmed || Theme.isMaterial3)
                        ? "transparent"
                        : Qt.rgba(1, 1, 1, 0.14))
                border.width: 1

                Text {
                    id: reading
                    anchors.centerIn: parent
                    text: `${root.value}${root.unit}`
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel + 1
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                    color: root.dimmed ? Theme.textMuted : Theme.text
                }
            }

            Text {
                Layout.preferredWidth: 16
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                visible: root.expandable
                text: "󰅂"
                font.family: Theme.fontMono
                font.pixelSize: 13
                color: more.containsMouse ? Theme.accentHover : Theme.textMuted

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
            }
        }

        // Invisible; supplies only the drag behaviour.
        Slider {
            id: slider
            anchors.fill: parent
            anchors.rightMargin: root.expandable ? 30 : 0
            from: root.from
            to: root.to
            value: root.value
            enabled: root.available
            opacity: 0
            onMoved: root.moved(Math.round(slider.value))
        }

        // Icon click target placed above the Slider so muting works reliably.
        MouseArea {
            id: iconArea
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 36
            hoverEnabled: true
            enabled: root.available
            cursorShape: Qt.PointingHandCursor
            onClicked: root.iconClicked()
        }

        MouseArea {
            id: more

            anchors.right: parent.right
            width: 30
            height: parent.height
            visible: root.expandable
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expandClicked()
        }
    }
}
