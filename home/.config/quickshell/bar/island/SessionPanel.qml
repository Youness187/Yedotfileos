// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S E S S I O N   P A N E L                                              │
// │   session menu · lock, suspend, log out, reboot, shut down               │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import QtQuick.Layouts

import "../../theme"
import "../../services"
import "../../components"

// The session menu. Shows account header + uptime + shortcut hints over the
// two-press guarded session action tiles (`SessionService.actions`).
FocusScope {
    id: root

    signal closed()

    property int selected: 0
    property string armed: ""

    Component.onCompleted: root.forceActiveFocus()

    function formatUptime(seconds: int): string {
        if (!(seconds > 0))
            return ""
        const days = Math.floor(seconds / 86400)
        const hours = Math.floor((seconds % 86400) / 3600)
        const minutes = Math.floor((seconds % 3600) / 60)
        if (days > 0)
            return Tr.t("Up %1d %2h").arg(days).arg(hours)
        if (hours > 0)
            return Tr.t("Up %1h %2m").arg(hours).arg(minutes)
        return Tr.t("Up %1m").arg(Math.max(1, minutes))
    }

    readonly property Timer disarm: Timer {
        interval: 3000
        onTriggered: root.armed = ""
    }

    function move(delta: int): void {
        const count = SessionService.actions.length
        root.selected = (root.selected + delta + count) % count
        root.armed = ""
    }

    function activate(action: var): void {
        if (!action)
            return
        if (!action.destructive || root.armed === action.id) {
            root.armed = ""
            root.disarm.stop()
            root.closed()
            SessionService.run(action.id)
            return
        }
        root.armed = action.id
        root.disarm.restart()
    }

    function toggleGameMode(): void {
        const next = !SettingsService.gameMode
        SettingsService.set("gameMode", next)
        OsdService.requested(
            "󰺵",
            next
                ? Tr.t("Game mode on — animations, blur, shadow & glass off")
                : Tr.t("Game mode off"),
            -1)
    }

    Keys.onLeftPressed: root.move(-1)
    Keys.onRightPressed: root.move(1)
    Keys.onReturnPressed: root.activate(SessionService.actions[root.selected])
    Keys.onEnterPressed: root.activate(SessionService.actions[root.selected])
    Keys.onTabPressed: root.move(1)
    Keys.onBacktabPressed: root.move(-1)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_G) {
            root.toggleGameMode()
            event.accepted = true
            return
        }
        if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + SessionService.actions.length) {
            root.selected = event.key - Qt.Key_1
            root.activate(SessionService.actions[root.selected])
            event.accepted = true
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // ── HEADER ──────────────────────────────────────────────────────────

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Avatar {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                source: AccountService.avatar
                initials: AccountService.initials
                ring: Qt.alpha(Theme.accent, 0.6)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.textGap

                Text {
                    Layout.fillWidth: true
                    text: AccountService.name || Tr.t("Session")
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.DemiBold
                    font.letterSpacing: Theme.letterTracking
                    color: Theme.text
                }

                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.formatUptime(StatsService.uptime)
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    font.letterSpacing: Theme.letterTracking * 0.5
                    color: Theme.textMuted
                }
            }

            // Interactive Game mode toggle pill in the session menu.
            Rectangle {
                id: gamePill

                readonly property bool active: SettingsService.gameMode

                implicitWidth: gameRow.implicitWidth + 20
                implicitHeight: 28
                radius: Theme.isWindows11 ? Theme.radiusSmall : Theme.radiusPill
                color: gamePill.active
                    ? Theme.accentWashStrong
                    : (gameMouse.containsMouse
                        ? Theme.surfaceHoverIn(QsWindow.window) : Theme.surfaceIn(QsWindow.window))
                border.color: gamePill.active
                    ? Theme.accent
                    : (gameMouse.containsMouse
                        ? Theme.accent : Theme.borderIn(QsWindow.window))
                border.width: gamePill.active ? 1 : Theme.borderWidth

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                MouseArea {
                    id: gameMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleGameMode()
                }

                Row {
                    id: gameRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰺵"
                        font.family: Theme.fontMono
                        font.pixelSize: Math.round(13 * Theme.iconScale)
                        color: gamePill.active ? Theme.accent : Theme.textMuted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Tr.t("Game mode")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        font.weight: gamePill.active ? Font.DemiBold : Font.Medium
                        color: gamePill.active ? Theme.text : Theme.textMuted
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: gameStateText.implicitWidth + 10
                        implicitHeight: 16
                        radius: Theme.radiusPill
                        color: gamePill.active ? Theme.accent : Theme.surfaceHoverIn(QsWindow.window)

                        Text {
                            id: gameStateText
                            anchors.centerIn: parent
                            text: gamePill.active ? Tr.t("On") : Tr.t("Off")
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, Theme.fontSizeLabel - 2)
                            font.weight: Font.DemiBold
                            color: gamePill.active ? Theme.accentText : Theme.textMuted
                        }
                    }
                }
            }

            RowLayout {
                spacing: 6

                Repeater {
                    model: ["1–5", "G", "Enter", "Esc"]

                    Rectangle {
                        required property string modelData
                        implicitWidth: hintText.implicitWidth + 12
                        implicitHeight: 22
                        radius: Theme.radiusSmall - 2
                        color: Theme.surfaceIn(QsWindow.window)
                        border.color: Theme.borderIn(QsWindow.window)
                        border.width: Theme.borderWidth

                        Text {
                            id: hintText
                            anchors.centerIn: parent
                            text: modelData
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.textMuted
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.borderIn(QsWindow.window)
        }

        // ── ACTION TILES ────────────────────────────────────────────────────

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            Repeater {
                model: SessionService.actions

                Rectangle {
                    id: tile

                    required property var modelData
                    required property int index

                    readonly property bool isSelected: root.selected === tile.index
                    readonly property bool isArmed: root.armed === tile.modelData.id

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.isMaterial3
                        ? (tile.isSelected ? Theme.radiusPill : Theme.tileInactiveRadius)
                        : Theme.radiusLarge

                    color: {
                        if (tile.isArmed)
                            return Theme.red
                        if (Theme.isMaterial3 && tile.isSelected)
                            return Theme.m3SecondaryContainer
                        return tile.isSelected
                            ? Theme.surfaceHoverIn(QsWindow.window)
                            : (Theme.isMaterial3 ? Theme.m3SurfaceContainer : Theme.surfaceIn(QsWindow.window))
                    }
                    border.color: {
                        if (tile.isArmed)
                            return Theme.red
                        return tile.isSelected ? Theme.accent : Theme.borderIn(QsWindow.window)
                    }
                    border.width: tile.isSelected || tile.isArmed ? 2 : Theme.borderWidth

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }
                    Behavior on radius { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: tile.border.width
                        anchors.leftMargin: Math.max(10, Math.min(tile.radius * 0.7, 20))
                        anchors.rightMargin: Math.max(10, Math.min(tile.radius * 0.7, 20))
                        height: 1
                        visible: Theme.useSpecularChrome && !tile.isArmed
                        color: Theme.specularLine
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 8

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 54
                            height: 54
                            radius: width / 2
                            color: tile.isArmed
                                ? Qt.alpha(Theme.accentText, 0.18)
                                : (tile.isSelected
                                    ? Qt.alpha(Theme.accent, 0.18)
                                    : Theme.surfaceHoverIn(QsWindow.window))
                            border.color: tile.isArmed
                                ? Qt.alpha(Theme.accentText, 0.3)
                                : (tile.isSelected
                                    ? Qt.alpha(Theme.accent, 0.4)
                                    : Theme.borderIn(QsWindow.window))
                            border.width: Theme.borderWidth

                            Text {
                                anchors.centerIn: parent
                                text: tile.modelData.icon
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(24 * Theme.iconScale)
                                color: tile.isArmed
                                    ? Theme.accentText
                                    : (tile.isSelected ? Theme.accent : Theme.text)

                                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                            }
                        }

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Tr.t(tile.isArmed ? "Confirm" : tile.modelData.label)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeRegular
                                font.weight: tile.isSelected || tile.isArmed
                                    ? Font.DemiBold : Font.Normal
                                font.letterSpacing: Theme.letterTracking
                                color: tile.isArmed ? Theme.accentText : Theme.text

                                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: tile.isArmed ? Tr.t("Press again") : `${tile.index + 1}`
                                font.family: tile.isArmed ? Theme.fontFamily : Theme.fontMono
                                font.pixelSize: Theme.fontSizeLabel
                                color: tile.isArmed
                                    ? Qt.alpha(Theme.accentText, 0.85) : Theme.textMuted
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: root.selected = tile.index
                        onClicked: {
                            root.selected = tile.index
                            root.activate(tile.modelData)
                        }
                    }
                }
            }
        }

        // ── GAME MODE STATUS / HINT ─────────────────────────────────────────

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: SettingsService.gameMode ? 24 : 16
            Layout.fillHeight: false
            radius: Theme.radiusPill
            color: SettingsService.gameMode ? Theme.accentWash : "transparent"
            border.color: SettingsService.gameMode ? Qt.alpha(Theme.accent, 0.4) : "transparent"
            border.width: SettingsService.gameMode ? 1 : 0

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: SettingsService.gameMode ? 10 : 2
                anchors.rightMargin: SettingsService.gameMode ? 10 : 2
                spacing: 6

                Text {
                    text: "󰺵"
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(10, Theme.fontSizeLabel)
                    color: SettingsService.gameMode ? Theme.accent : Theme.textMuted
                }

                Text {
                    Layout.fillWidth: true
                    text: SettingsService.gameMode
                        ? Tr.t("Game mode active · Disables animations, blur, shadow and glass")
                        : Tr.t("Press G for Game mode · Disables animations, blur, shadow and glass")
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                    font.weight: SettingsService.gameMode ? Font.Medium : Font.Normal
                    color: SettingsService.gameMode ? Theme.text : Theme.textMuted
                }

                Text {
                    visible: SettingsService.gameMode
                    text: Tr.t("G · Turn off")
                    font.family: Theme.fontMono
                    font.pixelSize: Math.max(8, Theme.fontSizeLabel - 2)
                    font.weight: Font.DemiBold
                    color: Theme.accent
                }
            }
        }
    }
}
