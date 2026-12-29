// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   D O C K   I T E M                                                      │
// │   one application on the dock · its icon, its dot and its drag           │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick

import "../theme"
import "../services"

// One application on the dock: the icon and a running dot. The position comes
// from DockService, so the name label can use the same arithmetic.
//
// Magnifying, the icon swells with its neighbours as the dock works out
// (`Dock.qml`); otherwise hovering lifts it slightly and nothing else moves.
Item {
    id: root

    required property var modelData
    required property int index

    // The capsule this sits in, passed in rather than reached through parents.
    required property Item capsule

    readonly property string key: root.modelData.key
    readonly property bool running: root.modelData.running
    readonly property bool active: root.modelData.active

    readonly property bool vertical: DockService.vertical
    readonly property string edge: DockService.edge

    // Only pinned applications can be reordered, and only among themselves.
    readonly property bool movable: root.modelData.pinned && DockService.pinnedCount > 1
    readonly property bool held: DockService.dragging === root.key

    readonly property bool hovered: hover.hovered

    // The menu has to draw outside the capsule and above the other icons, so
    // the request goes up to the dock.
    signal menuRequested(string key)

    readonly property int slot: root.index + (DockService.hasLauncher ? 1 : 0)
    readonly property real along: root.capsule.alongOf(root.slot,
        DockService.offsetOf(DockService.shifted(root.index)))

    width: Theme.dockIcon
    height: Theme.dockIcon

    z: root.held ? 2 : (root.hovered ? 1 : 0)

    // Dragging assigns x or y directly, which would break a plain binding, so
    // the binding is separate and disabled while held (as in Widget).
    Binding {
        target: root
        property: "x"
        value: root.vertical ? Theme.dockPadding : root.along
        when: !drag.active
        restoreMode: Binding.RestoreBindingOrValue
    }

    Binding {
        target: root
        property: "y"
        value: root.vertical ? root.along : Theme.dockPadding
        when: !drag.active
        restoreMode: Binding.RestoreBindingOrValue
    }

    // Animates the neighbours making room, and the held icon returning when the
    // drop changes nothing.
    Behavior on x {
        enabled: !drag.active && root.capsule.swell === 0
        NumberAnimation { duration: Theme.durationMedium; easing.type: Theme.easing }
    }

    Behavior on y {
        enabled: !drag.active && root.capsule.swell === 0
        NumberAnimation { duration: Theme.durationMedium; easing.type: Theme.easing }
    }

    // ── ICON ────────────────────────────────────────────────────────────────

    Item {
        id: slot

        width: Theme.dockIcon
        height: Theme.dockIcon

        scale: SettingsService.dockMagnify
            ? root.capsule.scaleOf(root.slot)
            : (root.hovered || root.held ? Theme.dockLift : 1)
        transformOrigin: SettingsService.dockMagnify ? root.capsule.growFrom : Item.Center

        Behavior on scale {
            enabled: !SettingsService.dockMagnify
            NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
        }

        // Subtle ambient radial-like accent glow under active/focused item.
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.vertical ? 0 : Theme.dockIcon * 0.16
            anchors.horizontalCenterOffset: root.edge === "right" ? Theme.dockIcon * 0.16
                : (root.edge === "left" ? -Theme.dockIcon * 0.16 : 0)
            width: Theme.dockIcon * 0.92
            height: width
            radius: width / 2
            color: Theme.accentGlow
            opacity: Theme.useAmbientGlow
                ? (root.active ? 0.34 : (root.hovered && root.running ? 0.20 : 0)) : 0
            visible: opacity > 0

            Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
        }

        // Hover / active highlight plate, kept inside the gap between icons.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: (Theme.isWindows11 || Theme.isT3Code || Theme.isOled) ? 6 : Theme.radiusMedium
            color: Theme.isOled ? "#000000"
                : (Theme.isMaterial3
                    ? (root.active ? Theme.m3SecondaryContainer : Theme.m3SurfaceContainerHigh)
                    : (root.active ? Theme.accentWash : Theme.veilHoverOf(Theme.dockStyle)))
            border.color: Theme.isOled ? (root.active ? Theme.accent : "#26262e")
                : (Theme.isWindows11 || Theme.isT3Code ? (root.active ? Theme.m3OutlineVariant : "transparent")
                    : (root.active ? Qt.alpha(Theme.accent, 0.30)
                        : (Theme.useSpecularChrome ? Theme.specularLine : "transparent")))
            border.width: 1
            opacity: (root.hovered || root.held || root.active) && !SettingsService.dockMagnify ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
            }
        }

        // Resolve via IconService with both icon name and desktop appId so
        // per-app overrides work cleanly.
        readonly property string iconSource: (root.modelData.icon || root.modelData.id)
            ? Theme.appIconFor(root.modelData.icon ?? "", root.modelData.id ?? "") : ""

        Image {
            id: picture

            anchors.fill: parent
            anchors.margins: Theme.dockInset
            source: slot.iconSource
            sourceSize: Qt.size(Theme.dockIcon * 2, Theme.dockIcon * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
            asynchronous: true
            visible: slot.iconSource !== "" && status === Image.Ready
        }

        Text {
            anchors.centerIn: parent
            visible: !picture.visible
            text: "󰀻"
            font.family: Theme.fontMono
            font.pixelSize: Math.round((Theme.dockIcon - 2 * Theme.dockInset) * 0.6)
            color: Theme.textMuted
        }
    }

    // ── RUNNING INDICATOR ───────────────────────────────────────────────────
    //
    // Crisp rounded-pill indicator(s), up to three windows: elongated accent
    // pill for the focused app, compact rounded pills for running background
    // windows, hollow when minimized. Positioned cleanly for bottom/left/right.
    Grid {
        id: dots

        readonly property int shown: Math.min(3, root.modelData.windows.length)
        readonly property int pillLength: Theme.isMacOS ? 4
            : (Theme.isT3Code || Theme.isOled ? (root.active ? 10 : 4)
                : (Theme.isWindows11 ? (root.active ? 16 : 6)
                    : (Theme.isMaterial3 ? (root.active ? 14 : 6)
                        : (root.active ? Math.max(12, Math.round(Theme.dockIcon * 0.28)) : 6))))
        readonly property int pillThickness: Theme.isMacOS ? 4
            : (Theme.isT3Code || Theme.isOled ? 2
                : (Theme.isMaterial3 ? 4 : 3))

        rows: root.vertical ? dots.shown : 1
        columns: root.vertical ? 1 : dots.shown
        spacing: 3

        // Centred between the drawn icon and the rim on the screen-edge side.
        readonly property real room: Theme.dockPadding + Theme.dockInset

        x: root.edge === "right"
            ? root.width - Theme.dockInset + (room - width) / 2
            : (root.edge === "left"
                ? Theme.dockInset - (room + width) / 2
                : (root.width - width) / 2)
        y: root.edge === "bottom"
            ? root.height - Theme.dockInset + (room - height) / 2
            : (root.height - height) / 2

        opacity: root.running ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.durationMedium; easing.type: Theme.easing }
        }

        Repeater {
            model: dots.shown

            Item {
                id: pillSlot

                required property int index

                // Hollow for a minimized window.
                readonly property bool away: root.modelData.windows[index]?.minimized ?? false
                readonly property bool primary: root.active && pillSlot.index === 0
                readonly property int segLen: Theme.isMacOS ? 4
                    : (pillSlot.primary ? dots.pillLength
                        : (Theme.isT3Code || Theme.isOled ? 4 : (Theme.isWindows11 ? 6 : 5)))

                width: root.vertical ? dots.pillThickness : pillSlot.segLen
                height: root.vertical ? pillSlot.segLen : dots.pillThickness

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 4
                    height: parent.height + 4
                    radius: Math.min(width, height) / 2
                    color: Theme.accentGlow
                    opacity: Theme.useAmbientGlow && pillSlot.primary && !pillSlot.away ? 0.55 : 0
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.isWindows11 ? 1.5 : Theme.radiusPill
                    color: pillSlot.away ? "transparent"
                        : (root.active ? Theme.accent : Theme.textMuted)
                    border.width: pillSlot.away ? 1 : 0
                    border.color: Theme.textMuted

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                }
            }
        }
    }

    // ── INPUT ───────────────────────────────────────────────────────────────

    // The grown icon and half the gap either side answer the pointer, so
    // swollen icons leave no dead space between them; across the dock it
    // reaches out by the growth, away from the screen edge.
    containmentMask: Item {
        readonly property real span: Theme.dockIcon * slot.scale + Theme.dockGap
        readonly property real grown: Theme.dockIcon * Math.max(0, slot.scale - 1)
        readonly property real before: root.edge === "left" ? 0 : grown

        parent: root
        x: root.vertical ? -Theme.dockPadding - before : (root.width - span) / 2
        y: root.vertical ? (root.height - span) / 2 : -Theme.dockPadding - before
        width: root.vertical ? Theme.dockThickness + grown : span
        height: root.vertical ? span : Theme.dockThickness + grown
    }

    HoverHandler {
        id: hover

        cursorShape: root.held ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        // The next item can be entered before this one is left, so only clear
        // the hover if it still points here.
        onHoveredChanged: {
            if (hover.hovered)
                root.capsule.hoveredIndex = root.index
            else if (root.capsule.hoveredIndex === root.index)
                root.capsule.hoveredIndex = -1
        }
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

        // A drag takes the grab, so a press that moved never arrives as a tap.
        onSingleTapped: (point, button) => {
            if (button === Qt.RightButton) {
                root.menuRequested(root.key)
                return
            }
            if (button === Qt.MiddleButton) {
                DockService.launch(root.modelData)
                return
            }
            DockService.activate(root.modelData)
        }
    }

    DragHandler {
        id: drag

        enabled: root.movable
        target: root

        // Constrained to the dock's axis.
        xAxis.enabled: !root.vertical
        yAxis.enabled: root.vertical
        xAxis.minimum: 0
        xAxis.maximum: Math.max(0, root.capsule.width - root.width)
        yAxis.minimum: 0
        yAxis.maximum: Math.max(0, root.capsule.height - root.height)

        onActiveChanged: {
            if (drag.active) {
                DockService.beginDrag(root.key, root.index)
                return
            }
            DockService.endDrag()
        }

    }

    // Tracked live while dragging, so the others make room. Uses the position
    // rather than the handler's translation, because the drop reads the
    // position. Saved only on drop.
    onXChanged: root.track()
    onYChanged: root.track()

    function track(): void {
        if (!drag.active)
            return
        DockService.dropAt = DockService.slotAt(
            (root.vertical ? root.y : root.x) + Theme.dockIcon / 2)
    }
}
