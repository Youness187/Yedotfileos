// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   B A R   R E S E R V E                                                  │
// │   the space the bar keeps · held by the screen, not by the bar           │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import Quickshell.Wayland

import "../theme"
import "../services"

// One strip per screen, a pixel tall and painting nothing, whose only job is
// the exclusive zone. The bars reserve nothing themselves, so a bar replaced
// by another kind never lets the space go: tiled windows hold still while the
// island changes screens.
PanelWindow {
    id: root

    anchors {
        top: true
        left: true
        right: true
    }

    readonly property string screenName: root.screen?.name ?? ""
    readonly property bool hiddenHere: MonitorService.barHiddenForScreen(root.screenName)
    readonly property int barHeightHere: MonitorService.barHeightForScreen(root.screenName)
    readonly property int barMarginHere: MonitorService.barMarginForScreen(root.screenName)
    readonly property int islandHeightHere: SettingsService.islandHeight > 0
        ? SettingsService.islandHeight : root.barHeightHere

    implicitHeight: 1
    color: "transparent"
    // Nothing in zen, so the windows take the band.
    exclusiveZone: root.hiddenHere
        ? 0 : root.barMarginHere + Math.max(root.barHeightHere, root.islandHeightHere)

    // Under everything, and deaf.
    WlrLayershell.layer: WlrLayer.Background
    mask: Region {}
}
