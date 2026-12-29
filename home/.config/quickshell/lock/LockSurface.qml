// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   L O C K   S U R F A C E                                                │
// │   per-output lock UI · wallpaper, clock, PAM field, media, session       │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell

import "../theme"
import "../services"
import "../components"

// Drawn once per output inside WlSessionLockSurface. Uses the wallpaper (with
// optional blur) over a solid black ground so open windows never appear.
Item {
    id: root

    property string output: ""
    property string confirmAction: ""

    signal submitted(string password)

    readonly property bool stackedClock: SettingsService.lockClock !== "inline"
    readonly property string wallpaperSource: WallpaperService.currentWallpaper !== ""
        ? DesktopService.urlOf(WallpaperService.currentWallpaper) : ""
    readonly property bool blurred: SettingsService.lockBlur > 0
        && wallpaperImage.status === Image.Ready

    function claim(): void {
        passwordField.forceActiveFocus()
    }

    function triggerSession(actionId: string, destructive: bool): void {
        if (destructive && root.confirmAction !== actionId) {
            root.confirmAction = actionId
            confirmReset.restart()
            return
        }
        root.confirmAction = ""
        confirmReset.stop()
        SessionService.run(actionId)
    }

    clip: true

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Timer {
        id: confirmReset
        interval: 4000
        onTriggered: root.confirmAction = ""
    }

    // ── BACKGROUND ──────────────────────────────────────────────────────────

    Rectangle {
        anchors.fill: parent
        color: Theme.island
    }

    Image {
        id: wallpaperImage
        anchors.fill: parent
        source: root.wallpaperSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        visible: status === Image.Ready && SettingsService.lockBlur <= 0
        layer.enabled: SettingsService.lockBlur > 0 && status === Image.Ready
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaperImage
        visible: root.blurred
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: Math.max(0, Math.min(1, SettingsService.lockBlur / 64))
        scale: 1.04
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.42)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.confirmAction = ""
            LockService.rouse()
            root.claim()
        }
    }

    // ── TOP-RIGHT STATUS ────────────────────────────────────────────────────

    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Theme.barTopMargin + 6
        anchors.rightMargin: Theme.barSideMargin
        implicitWidth: statusRow.implicitWidth + 22
        implicitHeight: 32
        radius: Theme.radiusPill
        color: Qt.rgba(0, 0, 0, 0.45)
        border.color: Qt.rgba(1, 1, 1, 0.14)
        border.width: 1

        RowLayout {
            id: statusRow
            anchors.centerIn: parent
            spacing: 10

            RowLayout {
                visible: BatteryService.available
                spacing: 5

                Text {
                    text: BatteryService.icon
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeRegular
                    color: BatteryService.tint
                }

                Text {
                    text: `${BatteryService.percent}%`
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.DemiBold
                    color: Theme.scrimText
                }
            }

            Rectangle {
                visible: BatteryService.available
                Layout.preferredWidth: 1
                Layout.preferredHeight: 12
                color: Qt.rgba(1, 1, 1, 0.22)
            }

            Text {
                text: NetworkService.icon
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeRegular
                color: NetworkService.online || NetworkService.wiredConnected || NetworkService.wifiConnected
                    ? Theme.scrimText : Qt.rgba(1, 1, 1, 0.55)
            }
        }
    }

    // ── CENTER ──────────────────────────────────────────────────────────────

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(root.width - 48, 420)
        spacing: 18

        // Clock + date
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            ColumnLayout {
                visible: root.stackedClock
                Layout.alignment: Qt.AlignHCenter
                spacing: -18

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Tr.date(clock.date, "HH")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 92
                    font.weight: Font.Light
                    color: Theme.scrimText
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Tr.date(clock.date, "mm")
                    font.family: Theme.fontDisplay
                    font.pixelSize: 92
                    font.weight: Font.DemiBold
                    color: Theme.scrimText
                }
            }

            Text {
                visible: !root.stackedClock
                Layout.alignment: Qt.AlignHCenter
                text: Tr.date(clock.date, SettingsService.clockFormat)
                font.family: Theme.fontDisplay
                font.pixelSize: 82
                font.weight: Font.Light
                color: Theme.scrimText
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Tr.date(clock.date, "dddd, d MMMM")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLarge
                color: Qt.rgba(1, 1, 1, 0.84)
            }
        }

        // Account avatar + name
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 10
            spacing: 10

            Avatar {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 84
                Layout.preferredHeight: 84
                source: AccountService.avatar
                initials: AccountService.initials
                ring: LockService.failed ? Theme.indicatorBad : Qt.rgba(1, 1, 1, 0.28)
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: AccountService.name
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Font.DemiBold
                color: Theme.scrimText
            }
        }

        // Password pill
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 296
            Layout.preferredHeight: 44

            Rectangle {
                id: pill
                anchors.fill: parent
                radius: Theme.radiusPill
                color: Qt.rgba(0, 0, 0, 0.56)
                border.color: LockService.failed ? Theme.indicatorBad
                    : (passwordField.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.24))
                border.width: 1
                opacity: LockService.authenticating ? 0.72 : 1

                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }

                transform: Translate { id: shakeOffset; x: 0 }

                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: shakeOffset; property: "x"; to: -10; duration: 45 }
                    NumberAnimation { target: shakeOffset; property: "x"; to: 10; duration: 55 }
                    NumberAnimation { target: shakeOffset; property: "x"; to: -7; duration: 50 }
                    NumberAnimation { target: shakeOffset; property: "x"; to: 7; duration: 50 }
                    NumberAnimation { target: shakeOffset; property: "x"; to: -3; duration: 45 }
                    NumberAnimation { target: shakeOffset; property: "x"; to: 0; duration: 45 }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 6
                    spacing: 8

                    TextInput {
                        id: passwordField

                        Layout.fillWidth: true
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        enabled: !LockService.authenticating
                        text: LockService.typed
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeRegular
                        color: Theme.scrimText
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true

                        onTextEdited: LockService.typed = text
                        onAccepted: root.submitted(passwordField.text)

                        Keys.onEscapePressed: {
                            LockService.typed = ""
                            root.confirmAction = ""
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_CapsLock)
                                LockService.refreshCaps()
                            event.accepted = false
                        }
                        Keys.onReleased: event => {
                            if (event.key === Qt.Key_CapsLock)
                                LockService.refreshCaps()
                            event.accepted = false
                        }

                        Connections {
                            target: LockService

                            function onTypedChanged(): void {
                                if (passwordField.text !== LockService.typed)
                                    passwordField.text = LockService.typed
                            }

                            function onFailedChanged(): void {
                                if (LockService.failed)
                                    shake.restart()
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passwordField.text === ""
                            text: LockService.authenticating
                                ? Tr.t("Checking…") : Tr.t("Enter password")
                            font: passwordField.font
                            color: Qt.rgba(1, 1, 1, 0.55)
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: height / 2
                        color: LockService.authenticating ? Qt.rgba(1, 1, 1, 0.12)
                            : (submitMouse.containsMouse ? Theme.accentHover : Theme.accent)
                        opacity: passwordField.text !== "" || LockService.authenticating ? 1 : 0.45

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                        Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }

                        Text {
                            anchors.centerIn: parent
                            text: LockService.authenticating ? "󰔟" : "󰁔"
                            font.family: Theme.fontMono
                            font.pixelSize: 15
                            color: LockService.authenticating ? Theme.scrimText : Theme.accentText
                        }

                        MouseArea {
                            id: submitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !LockService.authenticating && passwordField.text !== ""
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.submitted(passwordField.text)
                        }
                    }
                }
            }
        }

        // Error + Caps Lock + layout badges
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 20
            spacing: 8

            Text {
                visible: LockService.message !== ""
                text: LockService.message
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
                color: LockService.failed ? Theme.indicatorBad : Theme.scrimText
            }

            Rectangle {
                visible: LockService.capsLock
                implicitWidth: capsLabel.implicitWidth + 14
                implicitHeight: 20
                radius: Theme.radiusPill
                color: Qt.rgba(1, 0.84, 0.04, 0.22)
                border.color: Theme.indicatorWarn
                border.width: 1

                Text {
                    id: capsLabel
                    anchors.centerIn: parent
                    text: Tr.t("Caps Lock")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    font.weight: Font.DemiBold
                    color: Theme.indicatorWarn
                }
            }

            Rectangle {
                visible: KeyboardService.layoutList.length > 1
                implicitWidth: layoutLabel.implicitWidth + 14
                implicitHeight: 20
                radius: Theme.radiusPill
                color: Qt.rgba(0, 0, 0, 0.45)
                border.color: Qt.rgba(1, 1, 1, 0.2)
                border.width: 1

                Text {
                    id: layoutLabel
                    anchors.centerIn: parent
                    text: KeyboardService.shortCode
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLabel
                    font.weight: Font.DemiBold
                    color: Theme.scrimText
                }
            }
        }

        // Compact Now Playing pill
        Rectangle {
            visible: SettingsService.lockMedia && MediaService.available
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 320
            Layout.preferredHeight: 60
            Layout.topMargin: 8
            radius: Theme.radiusLarge
            color: Qt.rgba(0, 0, 0, 0.5)
            border.color: Qt.rgba(1, 1, 1, 0.16)
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10

                CoverArt {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: MediaService.title || Tr.t("Playing")
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: Theme.scrimText
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: MediaService.artist
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        color: Qt.rgba(1, 1, 1, 0.72)
                    }
                }

                IconButton {
                    implicitWidth: 28
                    implicitHeight: 28
                    icon: "󰒮"
                    iconSize: 13
                    iconColor: Theme.scrimText
                    opacity: MediaService.canPrevious ? 1 : 0.35
                    enabled: MediaService.canPrevious
                    onClicked: MediaService.previous()
                }

                IconButton {
                    implicitWidth: 30
                    implicitHeight: 30
                    icon: MediaService.playing ? "󰏤" : "󰐊"
                    iconSize: 15
                    iconColor: Theme.scrimText
                    opacity: MediaService.canToggle ? 1 : 0.35
                    enabled: MediaService.canToggle
                    onClicked: MediaService.toggle()
                }

                IconButton {
                    implicitWidth: 28
                    implicitHeight: 28
                    icon: "󰒭"
                    iconSize: 13
                    iconColor: Theme.scrimText
                    opacity: MediaService.canNext ? 1 : 0.35
                    enabled: MediaService.canNext
                    onClicked: MediaService.next()
                }
            }
        }
    }

    // ── BOTTOM SESSION ACTIONS ──────────────────────────────────────────────

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 28
        implicitWidth: actionsRow.implicitWidth + 16
        implicitHeight: 36
        radius: Theme.radiusPill
        color: Qt.rgba(0, 0, 0, 0.42)
        border.color: Qt.rgba(1, 1, 1, 0.14)
        border.width: 1

        RowLayout {
            id: actionsRow
            anchors.centerIn: parent
            spacing: 6

            Repeater {
                model: [
                    { id: "suspend",  icon: "󰤄", label: "Suspend",   destructive: false },
                    { id: "reboot",   icon: "󰜉", label: "Restart",   destructive: true },
                    { id: "shutdown", icon: "󰐥", label: "Shut down", destructive: true }
                ]

                Rectangle {
                    id: actionChip

                    required property var modelData
                    readonly property bool armed: root.confirmAction === actionChip.modelData.id

                    implicitWidth: actionContent.implicitWidth + 18
                    implicitHeight: 26
                    radius: Theme.radiusPill
                    color: actionChip.armed ? Theme.indicatorBad
                        : (actionMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                    RowLayout {
                        id: actionContent
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: actionChip.modelData.icon
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: actionChip.armed ? Theme.accentText : Theme.scrimText
                        }

                        Text {
                            text: actionChip.armed
                                ? Tr.t("Confirm?") : Tr.t(actionChip.modelData.label)
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            font.weight: actionChip.armed ? Font.DemiBold : Font.Normal
                            color: actionChip.armed ? Theme.accentText : Qt.rgba(1, 1, 1, 0.85)
                        }
                    }

                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.triggerSession(
                            actionChip.modelData.id,
                            actionChip.modelData.destructive)
                    }
                }
            }
        }
    }
}
