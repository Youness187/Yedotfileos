// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   B A R   C H I P                                                        │
// │   one bar item, placed by the layout                                     │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick

import Quickshell
import "../../theme"
import "../../services"
import "../modules"

// One item on the bar. A module is drawn by `ChipFace` (symbol or ring, with
// its figure never, always or on hover), and a click asks the bar to open its
// detail in the island (`Bar.qml`). A button opens or closes its panel.
//
// Sharing a capsule, the chip is drawn inside it, the ring at 0.85 so it does
// not touch the capsule's outline. Alone, the chip is the capsule: a full-size
// ring, a circular button, or a pill just wide enough for symbol and figure.
//
// `reveal` is animated here and the Row reads the resulting width each frame,
// so each chip has exactly one clock.
Item {
    id: root

    property string moduleId: ""

    property bool alone: false
    property int capsuleHeight: Theme.capsuleHeight

    // The piece's own look, "" for the bar's (`SettingsService.barItems`).
    property string ownShape: ""
    property string ownFigure: ""
    property string ownWhen: ""
    // A connected device (`DeviceService`) under the "devices" piece.
    property var device: null
    readonly property string figure: ModuleService.figureOf(root.ownFigure)
    // The figure waits for the pointer in a card under the piece, not beside it.
    readonly property bool cardHover: root.figure === "hover" && SettingsService.chipHover === "card"

    readonly property bool button: ModuleService.isButton(root.moduleId)
    readonly property var door: ModuleService.buttons[root.moduleId] ?? null

    Component.onCompleted: ModuleService.watch(root.moduleId, true)
    Component.onDestruction: {
        ModuleService.watch(root.moduleId, false)
        ModuleService.hidePeek(root)
    }

    readonly property bool open: root.button
        ? ModuleService.shownPanel === root.door.panel
        : ModuleService.openId === root.moduleId

    // Out always, never, or while the pointer is on it (not with the hover card).
    property real reveal: {
        if (root.figure === "on")
            return 1
        if (root.figure === "hover" && mouse.containsMouse && !root.cardHover)
            return 1
        return 0
    }

    readonly property string peekLabel: {
        if (root.button)
            return ""
        const name = Tr.t(ModuleService.entry(root.moduleId)?.name ?? "")
        return face.value !== "" ? `${name} · ${face.value}` : name
    }

    onPeekLabelChanged: {
        if (ModuleService.peekSource === root)
            ModuleService.peekText = root.peekLabel
    }

    // A moment's rest before the card, so passing over pieces shows nothing.
    Timer {
        id: peekIntent

        interval: 280
        onTriggered: ModuleService.showPeek(root, root.peekLabel)
    }

    // Fast, on a curve that starts quickly, so it answers the pointer at once.
    Behavior on reveal {
        NumberAnimation { duration: Theme.durationFast; easing.type: Easing.OutCubic }
    }

    // Hidden when the machine lacks the module, or when it is set to show only
    // while running and is not; the Row closes up.
    visible: ModuleService.shows(root.moduleId, root.ownWhen)
    implicitWidth: root.button ? root.capsuleHeight : face.implicitWidth
    implicitHeight: root.capsuleHeight
    width: root.implicitWidth
    height: root.implicitHeight

    readonly property bool urgent: !root.button
        && ModuleService.shows(root.moduleId, root.ownWhen)
        && ModuleService.tintOf(root.moduleId) === Theme.indicatorBad

    // Highlight on hover, while open, or when carrying an urgent indicator.
    // Alone, it fills the capsule less its outline.
    Rectangle {
        id: chipWash

        anchors.centerIn: parent
        width: parent.width - (root.alone ? 2 : 3)
        height: root.alone ? parent.height - 2 : root.capsuleHeight - 7
        radius: height / 2
        color: root.urgent
            ? Qt.alpha(Theme.indicatorBad, mouse.containsMouse || root.open ? 0.24 : 0.14)
            : (root.open ? Theme.accentWash : Theme.surfaceHoverIn(QsWindow.window))
        border.color: root.urgent
            ? Qt.alpha(Theme.indicatorBad, 0.48)
            : (root.open ? Qt.alpha(Theme.accent, 0.50)
                : (Theme.lively && mouse.containsMouse ? Theme.specularLine : "transparent"))
        border.width: 1
        opacity: mouse.containsMouse || root.open || root.urgent ? 1 : 0
        scale: mouse.pressed ? 0.96 : 1.0

        Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }
        Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            visible: Theme.lively && !root.urgent
            radius: Math.max(0, parent.radius - 1)

            gradient: Gradient {
                GradientStop { position: 0.0; color: root.open ? Qt.alpha(Theme.accentHover, 0.18) : Theme.surfaceGradientTop }
                GradientStop { position: 1.0; color: Theme.surfaceGradientBottom }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.button
        text: root.door ? root.door.glyph : ""
        font.family: Theme.fontMono
        font.pixelSize: Math.round(root.capsuleHeight * 0.44 * Theme.iconScale)
        color: root.open ? Theme.accentHover : (mouse.containsMouse ? Theme.accent : Theme.text)

        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
    }

    ChipFace {
        id: face

        visible: !root.button
        moduleId: root.button || !ModuleService.shows(root.moduleId, root.ownWhen) ? "" : root.moduleId
        device: root.device
        shape: ModuleService.shapeOf(root.moduleId, root.ownShape)
        alone: root.alone
        capsuleHeight: root.capsuleHeight
        reveal: root.reveal
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: {
            if (mouse.containsMouse && root.cardHover && root.peekLabel !== "") {
                peekIntent.restart()
            } else {
                peekIntent.stop()
                ModuleService.hidePeek(root)
            }
        }
        onClicked: {
            peekIntent.stop()
            ModuleService.hidePeek(root)
            if (root.button && root.door.panel)
                ModuleService.togglePanel(root.door.panel)
            else if (root.button)
                root.door.action()
            // The player with no player open has nothing to open onto.
            else if (ModuleService.has(root.moduleId))
                ModuleService.activate(root.moduleId)
        }
    }
}
