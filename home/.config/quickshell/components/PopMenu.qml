// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   P O P   M E N U                                                        │
// │   context menu · opened at the click position                            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../theme"

// A small context menu with the dock menu's look (plate, row height, fixed
// width), so right-click menus on the wallpaper, widgets and dock match.
//
// Drawn inside the owning surface, not as a popup (see `DockMenu`). It never
// takes the keyboard: it closes on a click outside, a right click, or a
// choice.
//
//   rows   [{ id, label, icon, warn, hint }] — `warn` reddens under the
//          pointer, `hint` renders an optional shortcut label on the right.
Item {
    id: root

    property var rows: []

    signal chosen(string id)

    implicitWidth: Theme.dockMenuWidth
    implicitHeight: column.implicitHeight + 2 * Theme.dockMenuPadding
    width: implicitWidth
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMedium
        color: Theme.island
        border.color: Theme.borderIn(QsWindow.window)
        border.width: Theme.borderWidth
    }

    ColumnLayout {
        id: column

        anchors.fill: parent
        anchors.margins: Theme.dockMenuPadding
        spacing: 2

        Repeater {
            model: ScriptModel {
                values: root.rows
            }

            Rectangle {
                id: row

                required property var modelData

                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(34 * Theme.density)
                radius: Theme.radiusSmall
                color: rowMouse.containsMouse
                    ? Theme.surfaceHoverIn(QsWindow.window)
                    : Qt.alpha(Theme.surfaceHoverIn(QsWindow.window), 0)

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: parent.height - 14
                    radius: 2
                    visible: rowMouse.containsMouse
                    color: row.modelData.warn ? Theme.red : Theme.accent
                }

                MouseArea {
                    id: rowMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen(row.modelData.id)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 12

                    Text {
                        Layout.preferredWidth: 16
                        horizontalAlignment: Text.AlignHCenter
                        text: row.modelData.icon ?? ""
                        font.family: Theme.fontMono
                        font.pixelSize: Math.round(12 * Theme.iconScale)
                        color: row.modelData.warn && rowMouse.containsMouse
                            ? Theme.red : (rowMouse.containsMouse ? Theme.accent : Theme.textMuted)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.label
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.letterSpacing: Theme.letterTracking
                        color: row.modelData.warn && rowMouse.containsMouse
                            ? Theme.red : Theme.text
                    }

                    Text {
                        visible: (row.modelData.hint ?? "") !== ""
                        text: row.modelData.hint ?? ""
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeLabel
                        color: Theme.textMuted
                    }
                }
            }
        }
    }
}
