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
// went. Disabled, it fades instead of turning grey. Shape and anatomy follow
// the active `Theme.designSystem` (Material 3 Expressive, macOS, Windows 11,
// Spatial, Minimal).
Rectangle {
    id: root

    property bool checked: false

    signal toggled(bool checked)

    readonly property bool glassy: Theme.styleIn(QsWindow.window) !== "classic"
    readonly property bool m3: Theme.isMaterial3
    readonly property bool t3: Theme.isT3Code
    readonly property bool oled: Theme.isOled
    readonly property bool win11: Theme.isWindows11
    readonly property bool mac: Theme.isMacOS

    readonly property int thumbW: {
        if (root.m3)
            return root.checked ? 24 : (mouse.pressed || mouse.containsMouse ? 20 : 16)
        if (root.t3)
            return 16
        if (root.oled)
            return 16
        if (root.win11)
            return mouse.pressed ? 15 : 12
        if (root.mac)
            return 20
        return root.height - 6
    }
    readonly property int thumbH: {
        if (root.m3)
            return root.thumbW
        if (root.t3 || root.oled)
            return 16
        if (root.win11)
            return 12
        if (root.mac)
            return 20
        return root.height - 6
    }
    readonly property real pad: root.m3 ? (root.height - root.thumbH) / 2
        : (root.win11 ? 4 : (root.t3 || root.mac ? 2 : 3))
    readonly property real thumbX: root.checked
        ? root.width - root.thumbW - root.pad
        : (root.m3 && !root.checked ? Math.max(4, (30 - root.thumbW) / 2) : root.pad)

    implicitWidth: root.m3 ? 52 : (root.t3 ? 38 : (root.oled ? 44 : (root.win11 ? 44 : (root.mac ? 42 : 44))))
    implicitHeight: root.m3 ? 30 : (root.t3 ? 20 : (root.oled ? 22 : (root.win11 ? 20 : (root.mac ? 24 : 24))))
    radius: height / 2
    opacity: root.enabled ? 1 : 0.45

    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }

    color: {
        if (root.m3)
            return root.checked ? Theme.accent : Theme.m3SurfaceContainerHighest
        if (root.t3)
            return root.checked ? Theme.accent : Theme.islandBorder
        if (root.oled)
            return root.checked ? Theme.accent : "#000000"
        if (root.win11)
            return root.checked ? Theme.accent : (mouse.containsMouse ? Theme.surfaceHoverIn(QsWindow.window) : "transparent")
        if (root.mac)
            return root.checked ? Theme.accent : (Theme.lightPalette ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.18))
        return root.glassy ? Qt.rgba(0, 0, 0, 0.34) : Theme.island
    }
    border.color: {
        if (root.m3)
            return root.checked ? Theme.accent : Theme.m3Outline
        if (root.t3)
            return root.checked ? Theme.accent : Theme.islandBorder
        if (root.oled)
            return root.checked ? Theme.accent : "#32323a"
        if (root.win11)
            return root.checked ? Theme.accent : Theme.m3Outline
        if (root.mac)
            return "transparent"
        return root.checked
            ? Qt.alpha(Theme.accentHover, 0.85)
            : (mouse.containsMouse ? Theme.accent : Theme.borderIn(QsWindow.window))
    }
    border.width: root.m3 ? (root.checked ? 0 : 2) : (root.mac ? 0 : 1)

    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

    // Smooth accent gradient fill faded in when checked (Spatial / Minimal).
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: Theme.useSpecularChrome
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
        visible: Theme.useSpecularChrome && !root.win11 && !root.mac && !root.t3 && !root.oled
        color: root.checked ? Qt.rgba(1, 1, 1, 0.28) : Theme.specularLine

        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
    }

    // Soft halo glow behind the thumb when ON or hovered (Spatial / Aurora).
    Rectangle {
        x: root.thumbX + root.thumbW / 2 - width / 2
        y: (root.height - height) / 2
        width: root.thumbH + 10
        height: width
        radius: width / 2
        visible: Theme.useAmbientGlow
        color: root.checked ? Theme.accentGlow : Qt.alpha(Theme.accent, 0.16)
        opacity: root.checked
            ? (mouse.containsMouse ? 0.95 : 0.55)
            : (mouse.containsMouse ? 0.5 : 0)

        Behavior on x {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
        Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
    }

    // Subtle elevation shadow beneath the raised thumb (non-Fluent, non-T3, non-OLED).
    Rectangle {
        x: root.thumbX
        y: (root.height - root.thumbH) / 2 + 1
        width: root.thumbW
        height: root.thumbH
        radius: root.thumbH / 2
        visible: !root.win11 && !root.m3 && !root.t3 && !root.oled
        color: Qt.rgba(0, 0, 0, root.mac ? 0.28 : 0.34)

        Behavior on x {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
        Behavior on width {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
    }

    // Raised thumb adapted per design system.
    Rectangle {
        id: thumb

        y: (root.height - root.thumbH) / 2
        x: root.thumbX
        width: root.thumbW
        height: root.thumbH
        radius: root.thumbH / 2
        color: {
            if (root.m3)
                return root.checked ? Theme.accentText : Theme.m3Outline
            if (root.t3)
                return root.checked ? Theme.accentText : "#f4f4f5"
            if (root.oled)
                return root.checked ? "#000000" : "#ffffff"
            if (root.mac)
                return "#ffffff"
            if (root.win11)
                return root.checked ? Theme.accentText : Theme.m3Outline
            return root.checked ? Theme.accentText : Theme.text
        }
        border.color: (root.m3 || root.t3 || root.oled || root.win11 || root.mac)
            ? "transparent"
            : (root.checked ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.22))
        border.width: (root.m3 || root.t3 || root.oled || root.win11 || root.mac) ? 0 : 1

        Behavior on x {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
        Behavior on width {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
        Behavior on height {
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }
        Behavior on color { ColorAnimation { duration: Theme.durationFast } }

        // Material 3 Expressive checkmark glyph inside active thumb.
        Text {
            anchors.centerIn: parent
            visible: root.m3 && root.checked
            text: "󰄬"
            font.family: Theme.fontMono
            font.pixelSize: 13
            font.weight: Font.Bold
            color: Theme.accent
        }

        // Spatial / Minimal delicate inner dot indicator.
        Rectangle {
            anchors.centerIn: parent
            visible: !root.m3 && !root.t3 && !root.oled && !root.win11 && !root.mac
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
