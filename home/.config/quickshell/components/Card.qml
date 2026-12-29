// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   C A R D                                                                │
// │   the surface every control centre section sits on                       │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick

import Quickshell
import "../theme"

// The rounded surface every control centre section uses. `bare` drops the
// surface and keeps the contents, for module details shown directly on the
// island.
Rectangle {
    id: root

    default property alias content: inner.data
    property int padding: Theme.padMedium
    property bool bare: false

    radius: Theme.radiusMedium
    color: root.bare ? "transparent"
        : (Theme.isMaterial3 ? Theme.m3SurfaceContainer : Theme.surfaceIn(QsWindow.window))
    border.color: Theme.isMaterial3 ? Theme.m3OutlineVariant : Theme.borderIn(QsWindow.window)
    border.width: root.bare ? 0 : Theme.borderWidth

    Behavior on color { ColorAnimation { duration: Theme.paletteTransition } }

    // Subtle 2-stop vertical wash inset inside the rim so rounded corners stay crisp.
    Rectangle {
        anchors.fill: parent
        anchors.margins: root.border.width
        visible: !root.bare && Theme.useSpecularChrome
        radius: Math.max(0, root.radius - root.border.width)

        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.cardWashTop }
            GradientStop { position: 1.0; color: Theme.cardWashBottom }
        }
    }

    // Crisp 1px top specular highlight, faded toward the curved corners.
    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: Math.max(1, root.border.width)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.max(8, Math.min(root.radius, 18))
        anchors.rightMargin: Math.max(8, Math.min(root.radius, 18))
        height: 1
        visible: !root.bare && Theme.useSpecularChrome

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.specularLine }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
