// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   Q U I C K   T I L E                                                    │
// │   a control centre toggle · icon, name and current state                 │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import QtQuick.Layouts

import "../theme"

// A toggle that states what it is doing ("Bluetooth · WH-1000XM4", not
// "On"). Layered accent washes and a glowing icon badge distinguish active
// tiles without turning the grid into flat solid blocks.
Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property string detail: ""
    property string unavailableReason: ""
    property bool active: false
    property bool available: true

    // Tiles with a detail view get a chevron that opens it; the rest of the
    // tile still toggles.
    property bool expandable: false
    // An expandable tile opens its menu from anywhere on it but the icon,
    // which is what toggles.
    readonly property bool labelOpens: root.expandable

    readonly property bool hovered: mouse.containsMouse || chevron.containsMouse || iconMouse.containsMouse
    readonly property bool pressed: mouse.pressed || chevron.pressed || iconMouse.pressed

    signal toggled()
    signal expanded()

    readonly property bool m3: Theme.isMaterial3
    readonly property bool t3: Theme.isT3Code
    readonly property bool oled: Theme.isOled
    readonly property bool win11: Theme.isWindows11
    readonly property bool mac: Theme.isMacOS
    readonly property bool solidFillActive: (root.m3 || root.win11) && root.active
    readonly property int tileMargin: Math.max(6, Math.min(Math.max(10, Theme.padMedium - 1),
        Math.floor((root.height - 28) / 2)))
    readonly property int badgeSize: Math.max(26, Math.min(36, Math.floor(root.height - 2 * root.tileMargin)))

    radius: root.m3
        ? (root.active ? Math.min(root.height / 2, Theme.radiusPill) : Theme.tileInactiveRadius)
        : (root.mac ? 16 : Theme.radiusMedium)
    opacity: root.available ? 1 : 0.45
    scale: !root.available || root.win11 || root.t3 || root.oled ? 1.0
        : (root.pressed ? 0.97 : (root.hovered ? 1.015 : 1.0))

    color: {
        if (root.solidFillActive)
            return root.hovered ? Theme.accentHover : Theme.accent
        if (root.oled)
            return root.active ? Qt.alpha(Theme.accent, 0.08) : "#000000"
        if (root.t3)
            return root.active ? Theme.accentWash
                : (root.hovered ? Theme.islandSurfaceHover : Theme.islandSurface)
        if (root.m3)
            return root.hovered ? Theme.m3SurfaceContainerHighest : Theme.m3SurfaceContainerHigh
        return root.hovered ? Theme.surfaceHoverIn(QsWindow.window) : Theme.surfaceIn(QsWindow.window)
    }
    border.color: {
        if (root.solidFillActive)
            return Theme.accent
        if (root.oled)
            return root.active ? Theme.accent : (root.hovered ? "#3a3a44" : "#222228")
        if (root.t3)
            return root.active ? Theme.accent : Theme.islandBorder
        if (root.m3)
            return Theme.m3OutlineVariant
        if (root.active)
            return Qt.alpha(Theme.accentHover, root.hovered ? 0.85 : 0.62)
        return root.hovered
            ? Qt.tint(Theme.borderIn(QsWindow.window), Qt.rgba(1, 1, 1, 0.10))
            : Theme.borderIn(QsWindow.window)
    }
    border.width: root.oled && root.active ? 1.5
        : (root.solidFillActive ? 1 : (root.active ? Math.max(1, Theme.borderWidth) : Theme.borderWidth))

    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }
    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
    Behavior on radius { NumberAnimation { duration: Theme.durationMedium; easing.type: Theme.easing } }
    Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

    // Layered gradient surface fill (Spatial / Aurora / macOS).
    Rectangle {
        anchors.fill: parent
        anchors.margins: root.border.width
        visible: Theme.useSpecularChrome && !root.win11
        radius: Math.max(0, root.radius - root.border.width)

        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: root.active
                    ? Qt.alpha(Theme.accentHover, root.hovered ? 0.30 : 0.22)
                    : (root.hovered ? Theme.surfaceGradientTop : Theme.cardWashTop)
            }
            GradientStop {
                position: 1.0
                color: root.active
                    ? Qt.alpha(Theme.accent, 0.08)
                    : Theme.cardWashBottom
            }
        }
    }

    // Crisp 1px top specular highlight.
    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: Math.max(1, root.border.width)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.max(8, Math.min(root.radius, 16))
        anchors.rightMargin: Math.max(8, Math.min(root.radius, 16))
        height: 1
        visible: Theme.useSpecularChrome && !root.win11

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop {
                position: 0.5
                color: root.active
                    ? Qt.tint(Theme.specularLine, Qt.alpha(Theme.accentHover, 0.42))
                    : Theme.specularLine
            }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Above the tile-wide click area, so the icon's own area under it takes
    // the icon's clicks; the texts take none, and a click on them falls through.
    RowLayout {
        z: 1
        anchors.fill: parent
        anchors.margins: root.tileMargin
        spacing: root.tileMargin < 10 ? 8 : 11

        Item {
            Layout.preferredWidth: root.badgeSize
            Layout.preferredHeight: root.badgeSize
            Layout.alignment: Qt.AlignVCenter

            // Soft accent halo behind the active badge (Spatial / Aurora).
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + 6
                height: parent.height + 6
                radius: width / 2
                color: Theme.accentGlow
                opacity: root.active && Theme.useAmbientGlow
                    ? (iconMouse.containsMouse ? 0.52 : 0.34) : 0

                Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
            }

            Rectangle {
                anchors.fill: parent
                radius: root.t3 ? 6 : width / 2
                color: root.solidFillActive
                    ? Qt.alpha(Theme.accentText, 0.16)
                    : (root.active ? Theme.accent
                        : (root.m3 ? Theme.m3SecondaryContainer : Theme.surfaceHoverIn(QsWindow.window)))
                border.color: root.solidFillActive ? Qt.alpha(Theme.accentText, 0.25)
                    : (root.active ? Qt.alpha(Theme.accentHover, 0.9)
                        : (iconMouse.containsMouse ? Theme.specularLine : Theme.borderIn(QsWindow.window)))
                border.width: root.m3 ? 0 : Theme.borderWidth

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                gradient: (Theme.useSpecularChrome && !root.win11)
                    ? (root.active ? activeBadgeGradient : inactiveBadgeGradient) : null

                Gradient {
                    id: activeBadgeGradient
                    GradientStop { position: 0.0; color: Theme.accentHover }
                    GradientStop { position: 1.0; color: Theme.accent }
                }

                Gradient {
                    id: inactiveBadgeGradient
                    GradientStop { position: 0.0; color: Theme.surfaceGradientTop }
                    GradientStop { position: 1.0; color: Theme.surfaceGradientBottom }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.icon
                    font.family: Theme.fontMono
                    font.pixelSize: Math.round(root.badgeSize * 0.44 * Theme.iconScale)
                    color: root.solidFillActive ? Theme.accentText
                        : (root.active ? Theme.accentText : (root.hovered ? Theme.text : Theme.textMuted))

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                }

                MouseArea {
                    id: iconMouse
                    anchors.fill: parent
                    hoverEnabled: root.available && root.labelOpens
                    enabled: root.available && root.labelOpens
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggled()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.max(1, Theme.textGap)
            // Room for the chevron, which sits above this row rather than in
            // the layout so it can have its own hit area.
            Layout.rightMargin: root.expandable ? 18 : 0

            Text {
                Layout.fillWidth: true
                text: root.label
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Bold
                font.letterSpacing: Theme.letterTracking
                color: root.solidFillActive ? Theme.accentText : Theme.text
            }

            Text {
                Layout.fillWidth: true
                text: root.available
                    ? root.detail
                    : (root.unavailableReason !== "" ? root.unavailableReason : root.detail)
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                font.weight: root.active ? Font.Medium : Font.Normal
                font.letterSpacing: Theme.letterTracking * 0.5
                color: root.solidFillActive
                    ? Qt.alpha(Theme.accentText, 0.85)
                    : (root.active ? Theme.accentHover : Theme.textMuted)

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: (root.labelOpens && root.available) ? root.expanded() : root.toggled()
    }

    // Declared with z: 2 so it sits cleanly above the row's layout.
    Item {
        z: 2
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 28
        visible: root.expandable

        Rectangle {
            anchors.centerIn: parent
            width: 20
            height: 20
            radius: 10
            color: chevron.containsMouse
                ? (root.solidFillActive ? Qt.alpha(Theme.accentText, 0.2)
                    : (root.active ? Qt.alpha(Theme.accent, 0.25) : Theme.surfaceHoverIn(QsWindow.window)))
                : "transparent"

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
        }

        Text {
            anchors.centerIn: parent
            text: "󰅂"
            font.family: Theme.fontMono
            font.pixelSize: 13
            color: root.solidFillActive ? Theme.accentText
                : (chevron.containsMouse ? Theme.accentHover : Theme.textMuted)

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
        }

        MouseArea {
            id: chevron
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.available
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded()
        }
    }
}
