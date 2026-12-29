// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S E T T I N G   G R O U P                                              │
// │   settings · a titled card of rows                                       │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import QtQuick.Layouts

import "../theme"

// Its heading, then one card holding the group's rows, divided by hairlines.
// `bare` leaves the card out, for a control that draws its own surface.
ColumnLayout {
    id: root

    property string title: ""

    // Both open behind the heading's info glyph.
    property string note: ""
    property string hint: ""

    property bool bare: false

    default property alias rows: list.data

    Layout.fillWidth: true
    spacing: Math.round(8 * Theme.density)

    GroupHeading {
        visible: root.title !== ""
        title: root.title
        note: root.note
        hint: root.hint
    }

    Rectangle {
        id: card

        Layout.fillWidth: true
        implicitHeight: list.implicitHeight
        radius: Theme.radiusLarge
        color: root.bare ? "transparent"
            : (Theme.isMaterial3 ? Theme.m3SurfaceContainer : Theme.surfaceIn(QsWindow.window))
        border.color: Theme.isMaterial3 ? Theme.m3OutlineVariant : Theme.borderIn(QsWindow.window)
        border.width: root.bare ? 0 : Theme.borderWidth

        // Subtle 2-stop vertical elevation wash inside the card surface.
        Rectangle {
            anchors.fill: parent
            anchors.margins: card.border.width
            visible: !root.bare && Theme.useSpecularChrome
            radius: Math.max(0, card.radius - card.border.width)

            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.cardWashTop }
                GradientStop { position: 1.0; color: Theme.cardWashBottom }
            }
        }

        // Crisp 1px top specular highlight, inset to respect rounded corners.
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: card.border.width
            anchors.leftMargin: Math.max(10, Math.min(card.radius * 0.75, 22))
            anchors.rightMargin: Math.max(10, Math.min(card.radius * 0.75, 22))
            visible: !root.bare && Theme.useSpecularChrome
            height: 1
            color: Theme.specularLine
        }

        ColumnLayout {
            id: list

            width: parent.width
            spacing: root.bare ? 10 : 0
        }
    }
}
