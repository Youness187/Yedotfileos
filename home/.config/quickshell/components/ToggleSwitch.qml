// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   T O G G L E   S W I T C H                                              │
// │   an on/off control for a settings row                                   │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick

import Quickshell
import "../theme"

// The knob slides rather than jumping, so the switch shows which way it
// went. Disabled, it fades instead of turning grey.
Rectangle {
    id: root

    property bool checked: false

    signal toggled(bool checked)

    readonly property bool glassy: Theme.styleIn(QsWindow.window) !== "classic"
    readonly property int thumbSize: root.height - 6
    readonly property real thumbX: root.checked ? root.width - root.thumbSize - 3 : 3

    implicitWidth: 44
    implicitHeight: 24
    radius: height / 2
    opacity: root.enabled ? 1 : 0.45

    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }

    color: root.glassy ? Qt.rgba(0, 0, 0, 0.34) : Theme.island
    border.color: root.checked
        ? Qt.alpha(Theme.accentHover, 0.85)
        : (mouse.containsMouse ? Theme.accent : Theme.borderIn(QsWindow.window))
    border.width: 1

    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

    // Smooth accent gradient fill faded in when checked.
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        opacity: root.checked ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.accent }
            GradientStop { position: 1.0; color: Theme.accentHover }
        }
    }

    // Crisp inner top specular highlight.
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 1
        anchors.leftMargin: parent.radius
        anchors.rightMargin: parent.radius
        height: 1
        color: root.checked ? Qt.rgba(1, 1, 1, 0.28) : Theme.specularLine

        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
    }

    // Soft halo glow behind the thumb when ON or hovered.
    Rectangle {
        x: root.thumbX - 5
        y: (root.height - height) / 2
        width: root.thumbSize + 10
        height: width
        radius: width / 2
        color: root.checked ? Theme.accentGlow : Qt.alpha(Theme.accent, 0.16)
        opacity: root.checked
            ? (mouse.containsMouse ? 0.95 : 0.55)
            : (mouse.containsMouse ? 0.5 : 0)

        Behavior on x {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
        Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
    }

    // Subtle elevation shadow beneath the raised thumb.
    Rectangle {
        x: root.thumbX
        y: 4
        width: root.thumbSize
        height: width
        radius: width / 2
        color: Qt.rgba(0, 0, 0, 0.34)

        Behavior on x {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
    }

    // Raised thumb with delicate inner dot indicator.
    Rectangle {
        id: thumb

        y: 3
        x: root.thumbX
        width: root.thumbSize
        height: width
        radius: width / 2
        color: root.checked ? Theme.accentText : Theme.text
        border.color: root.checked
            ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.22)
        border.width: 1

        Behavior on x {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
        Behavior on color { ColorAnimation { duration: Theme.durationFast } }

        Rectangle {
            anchors.centerIn: parent
            width: 4
            height: 4
            radius: 2
            color: root.checked ? Theme.accent : Qt.alpha(Theme.textMuted, 0.55)

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggled(!root.checked)
    }
}
