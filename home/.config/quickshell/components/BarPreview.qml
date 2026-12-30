// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   B A R   P R E V I E W                                                  │
// │   the bar's style, drawn small                                           │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick

import Quickshell
import "../theme"
import "../services"

// A thumbnail of a screen with the bar on it, showing only what the bar
// settings change: whether the island touches the top edge, where the sides
// sit, and whether it is one capsule. The real bar is a layer surface and
// cannot be embedded.
Item {
    id: root

    property bool attached: false

    // One of `SettingsService.barStyles`.
    property string barStyle: "grouped"
    property string islandPosition: SettingsService.islandPosition

    readonly property bool bezel: root.barStyle === "bezel"
    readonly property bool spread: root.barStyle === "spread"
    readonly property bool grouped: !root.spread && root.barStyle !== "island" && !root.bezel
    readonly property bool unified: root.barStyle === "island"
    readonly property bool leftPos: root.islandPosition === "left"
    readonly property bool rightPos: root.islandPosition === "right"

    implicitWidth: 108
    implicitHeight: 62

    // The screen outline, so "attached" has an edge to attach to.
    Rectangle {
        id: screen

        anchors.centerIn: parent
        width: root.width - 12
        height: root.height - 14
        radius: 5
        color: Theme.island
        border.color: Theme.borderIn(QsWindow.window)
        border.width: 1
        clip: true

        readonly property int band: 7

        // Only the island reaches the top edge; notch mode moves nothing else.
        readonly property int inset: 4

        readonly property int islandWidth: 22
        readonly property int gap: 3
        readonly property int islandX: root.leftPos ? 6
            : (root.rightPos ? screen.width - 6 - screen.islandWidth
                : (screen.width - screen.islandWidth) / 2)

        // Single-capsule style, island positioned inside.
        Rectangle {
            visible: root.unified
            x: root.leftPos ? 6
                : (root.rightPos ? screen.width - 6 - width
                    : (screen.width - width) / 2)
            y: root.attached ? 0 : screen.inset
            width: 66
            height: screen.band + (root.attached ? screen.inset : 0)
            radius: height / 2
            topLeftRadius: root.attached ? 0 : radius
            topRightRadius: root.attached ? 0 : radius
            color: Theme.surfaceIn(QsWindow.window)
        }

        // The bezel: a band across the top edge, the screen's corners curving
        // under its ends when the screen is rounded.
        Rectangle {
            id: frame

            visible: root.bezel
            x: screen.border.width
            y: screen.border.width
            width: screen.width - 2 * screen.border.width
            height: screen.band + screen.inset
            topLeftRadius: screen.radius
            topRightRadius: screen.radius
            color: Theme.surfaceIn(QsWindow.window)
        }

        Repeater {
            model: root.bezel && SettingsService.screenCorners ? [0, 90] : []

            ScreenCorner {
                required property int modelData

                size: screen.radius
                x: modelData === 0 ? frame.x : frame.x + frame.width - width
                y: frame.y + frame.height
                turn: modelData
                color: frame.color
            }
        }

        // The two sides: against the island when grouped, at the edges when
        // spread, shifting clear when the island sits left or right.
        Rectangle {
            visible: !root.unified && !root.bezel
            x: root.leftPos ? screen.islandX + screen.islandWidth + screen.gap
                : (root.rightPos
                    ? (root.spread ? 6 : screen.islandX - screen.gap - 18 - screen.gap - width)
                    : (root.grouped
                        ? (screen.width - screen.islandWidth) / 2 - screen.gap - width
                        : 6))
            y: screen.inset
            width: 12
            height: screen.band
            radius: height / 2
            color: Theme.surfaceIn(QsWindow.window)
        }

        Rectangle {
            visible: !root.unified && !root.bezel
            x: root.leftPos
                ? (root.spread ? screen.width - 6 - width
                    : screen.islandX + screen.islandWidth + screen.gap + 12 + screen.gap)
                : (root.rightPos ? screen.islandX - screen.gap - width
                    : (root.grouped
                        ? (screen.width + screen.islandWidth) / 2 + screen.gap
                        : screen.width - 6 - width))
            y: screen.inset
            width: 18
            height: screen.band
            radius: height / 2
            color: Theme.surfaceIn(QsWindow.window)
        }

        // The island; the bezel's is always cut into the edge.
        Rectangle {
            readonly property bool cut: root.attached || root.bezel

            x: screen.islandX
            y: cut ? 0 : screen.inset
            width: screen.islandWidth
            height: screen.band + (cut ? screen.inset : 0)
            radius: height / 2
            topLeftRadius: cut ? 0 : radius
            topRightRadius: cut ? 0 : radius
            color: Theme.accent
        }
    }
}
