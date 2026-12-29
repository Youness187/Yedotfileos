// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   N O T I F I C A T I O N   L A Y E R                                    │
// │   an arriving notification · picture, text and actions                   │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import Quickshell.Widgets

import Quickshell.Services.Notifications

import "../../theme"
import "../../services"
import "../../components"

// The island while a notification is shown, in one row as an incoming call is
// on a phone: urgency accent bar, picture with the app's mark on its corner,
// title with app-name pill badge, up to two lines of body, inline or stacked
// buttons, and a delicate bottom countdown hairline.
Item {
    id: root

    readonly property var notification: NotificationService.current
    readonly property bool critical: NotificationService.critical
    readonly property bool low: root.notification !== null
        && root.notification.urgency === NotificationUrgency.Low
    readonly property color urgencyColor: root.critical
        ? Theme.indicatorBad
        : (root.low ? Theme.indicatorDim : Theme.accent)
    readonly property int timeoutMs: root.notification
        ? NotificationService.timeoutFor(root.notification) : 0
    readonly property var defaultAction: NotificationService.defaultAction(root.notification)
    readonly property var buttons: NotificationService.buttonsOf(root.notification)
    readonly property bool inline: NotificationService.inlineButtons(root.notification)

    property real remaining: 1.0

    function restartCountdown(): void {
        countdownAnim.stop()
        if (!root.notification || root.critical || root.timeoutMs <= 0 || !Theme.lively) {
            root.remaining = 0
            return
        }
        root.remaining = 1.0
        countdownAnim.duration = root.timeoutMs
        countdownAnim.restart()
    }

    onNotificationChanged: root.restartCountdown()
    Component.onCompleted: root.restartCountdown()

    NumberAnimation {
        id: countdownAnim
        target: root
        property: "remaining"
        from: 1.0
        to: 0.0
        duration: Math.max(1000, root.timeoutMs)
        easing.type: Easing.Linear
    }

    Connections {
        target: root.notification
        function onSummaryChanged(): void { root.restartCountdown() }
        function onBodyChanged(): void { root.restartCountdown() }
    }

    // The app's own icon: named or a path, else the one its desktop entry
    // names.
    readonly property string appIcon: {
        const n = root.notification
        if (!n)
            return ""
        return NotificationService.iconOf(n.appIcon || n.desktopEntry || "", n.appName ?? "")
    }

    // What the notification names as its icon, for the badge on the picture.
    readonly property string senderIcon: root.notification
        ? (root.notification.appIcon || root.notification.desktopEntry || "") : ""

    readonly property string picture: root.notification ? (root.notification.image ?? "") : ""

    // For a sender with no icon of its own: the icon set's notifications
    // icon, or its alert for a critical one.
    readonly property string standIn: NotificationService.standIn(root.critical)

    // Subtle spatial wash + top specular hairline behind the toast content.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -6
        visible: Theme.lively
        radius: Theme.radiusMedium

        gradient: Gradient {
            GradientStop { position: 0.0; color: root.critical ? Qt.alpha(Theme.indicatorBad, 0.14) : Theme.cardWashTop }
            GradientStop { position: 1.0; color: Theme.cardWashBottom }
        }
    }

    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: -6
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        height: 1
        visible: Theme.lively

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop {
                position: 0.5
                color: root.critical ? Qt.alpha(Theme.indicatorBad, 0.55) : Theme.specularLine
            }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // ── THE ROW ─────────────────────────────────────────────────────────────

    Item {
        id: row

        width: parent.width
        height: NotificationService.toastRow

        // Under the row's controls, so the buttons keep their own clicks.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: event => {
                if (event.button === Qt.LeftButton && root.defaultAction !== null)
                    NotificationService.invoke(root.defaultAction)
                else
                    NotificationService.close()
            }
        }

        // Left urgency accent bar with subtle ambient glow.
        Item {
            id: urgencyBar
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: Math.max(24, parent.height - 12)

            Rectangle {
                anchors.centerIn: parent
                width: 9
                height: parent.height + 6
                radius: 4.5
                color: root.urgencyColor
                opacity: Theme.lively && !root.low ? 0.24 : 0
            }

            Rectangle {
                anchors.fill: parent
                radius: 1.5
                color: root.urgencyColor
            }
        }

        // The picture: the sender's, else the app's icon, else the icon set's
        // notifications icon, else the bell. A critical notification is ringed
        // in the warning hue.
        Item {
            id: face

            anchors.left: urgencyBar.right
            anchors.leftMargin: 10
            width: NotificationService.toastPicture
            height: width
            anchors.verticalCenter: parent.verticalCenter

            ClippingRectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.surfaceHoverIn(QsWindow.window)
                border.color: root.critical ? Theme.indicatorBad : Theme.specularLine
                border.width: root.critical ? 2 : 1
                contentUnderBorder: true

                Image {
                    id: photo

                    anchors.fill: parent
                    source: root.picture
                    visible: status === Image.Ready
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 96
                    sourceSize.height: 96
                }

                Image {
                    id: mark

                    anchors.centerIn: parent
                    width: parent.width * 0.62
                    height: width
                    source: photo.visible ? "" : (root.appIcon || root.standIn)
                    visible: !photo.visible && status === Image.Ready
                    asynchronous: true
                    sourceSize.width: 64
                    sourceSize.height: 64
                }

                Text {
                    anchors.centerIn: parent
                    visible: !photo.visible && !mark.visible
                    text: root.critical ? "󰀪" : "󰂚"
                    font.family: Theme.fontMono
                    font.pixelSize: 17
                    color: root.critical ? Theme.indicatorBad : Theme.accent
                }
            }

            // The app's mark on the picture's corner, when the picture is the
            // sender's.
            NotificationBadge {
                shown: photo.visible
                x: -4
                y: parent.height - height + 4
                icon: root.senderIcon
                appName: root.notification?.appName ?? ""
                body: root.notification?.body ?? ""
            }
        }

        Column {
            anchors.left: face.right
            anchors.leftMargin: NotificationService.textGap
            anchors.right: actions.visible ? actions.left : parent.right
            anchors.rightMargin: actions.visible ? NotificationService.textGap : 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3

            Item {
                width: parent.width
                height: Math.max(title.implicitHeight, meta.visible ? meta.implicitHeight : 0)

                Text {
                    id: title

                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - (meta.visible ? meta.width + 8 : 0)
                    text: root.notification ? root.notification.summary : ""
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Bold
                    color: Theme.text
                }

                // Crisp app-name pill badge + timestamp when no inline buttons
                // crowd the end of the row.
                Row {
                    id: meta

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !actions.visible
                    spacing: 6

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.notification !== null && (root.notification.appName ?? "") !== ""
                        implicitWidth: Math.min(92, appLabel.implicitWidth + 12)
                        implicitHeight: 17
                        radius: height / 2
                        color: root.critical
                            ? Qt.alpha(Theme.indicatorBad, 0.18)
                            : (root.low ? Theme.surfaceElevated : Theme.accentWash)
                        border.color: root.critical
                            ? Qt.alpha(Theme.indicatorBad, 0.42)
                            : (root.low ? Theme.borderIn(QsWindow.window) : Qt.alpha(Theme.accent, 0.30))
                        border.width: 1

                        Text {
                            id: appLabel
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - 10)
                            elide: Text.ElideRight
                            text: root.notification ? (root.notification.appName ?? "") : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel - 1
                            font.weight: Font.DemiBold
                            color: root.critical ? Theme.indicatorBad : Theme.textMuted
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Tr.t("now")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        font.features: { "tnum": 1 }
                        color: Theme.textMuted
                        opacity: 0.78
                    }
                }
            }

            Text {
                width: parent.width
                visible: text !== ""
                text: root.notification ? (root.notification.body ?? "") : ""
                // Applications send Pango markup and the server advertises
                // support for it, so it is rendered rather than shown as tags.
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: 2
                lineHeight: 1.12
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeRegular
                color: Theme.textMuted
            }
        }

        Row {
            id: actions

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.inline && root.buttons.length > 0
            spacing: NotificationService.buttonGap

            Repeater {
                model: actions.visible ? root.buttons : []

                Rectangle {
                    id: button

                    required property var modelData
                    required property int index

                    readonly property bool first: button.index === 0

                    width: label.implicitWidth + NotificationService.buttonPad
                    height: NotificationService.buttonHeight
                    radius: height / 2
                    color: button.first
                        ? (press.containsMouse ? Theme.accentHover : Theme.accent)
                        : (press.containsMouse ? Theme.borderIn(QsWindow.window) : Theme.surfaceHoverIn(QsWindow.window))
                    border.color: button.first
                        ? Qt.alpha(Theme.accentHover, 0.85)
                        : (press.containsMouse ? Theme.specularLine : Theme.borderIn(QsWindow.window))
                    border.width: 1
                    gradient: button.first ? primaryBtnGradient : null

                    Gradient {
                        id: primaryBtnGradient
                        GradientStop { position: 0.0; color: press.containsMouse ? Theme.accentHover : Theme.accent }
                        GradientStop { position: 1.0; color: Theme.accent }
                    }

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                    Text {
                        id: label

                        anchors.centerIn: parent
                        text: button.modelData.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall + 1
                        font.weight: Font.DemiBold
                        color: button.first ? Theme.accentText : Theme.text
                    }

                    MouseArea {
                        id: press

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NotificationService.invoke(button.modelData)
                    }
                }
            }
        }
    }

    // ── MORE BUTTONS ────────────────────────────────────────────────────────
    //
    // Under the row, sharing the width, split by hairlines.

    Item {
        y: row.height
        width: parent.width
        height: NotificationService.stackedRow
        visible: !root.inline

        Rectangle {
            width: parent.width
            height: 1
            y: 6
            color: Theme.borderIn(QsWindow.window)
        }

        Row {
            y: 7
            width: parent.width
            height: parent.height - 7

            Repeater {
                model: root.inline ? [] : root.buttons

                Item {
                    id: cell

                    required property var modelData
                    required property int index

                    width: parent.width / root.buttons.length
                    height: parent.height

                    Rectangle {
                        visible: cell.index > 0
                        width: 1
                        height: parent.height - 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.borderIn(QsWindow.window)
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 12
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: cell.modelData.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall + 1
                        font.weight: Font.DemiBold
                        color: cell.index === 0 ? Theme.accentHover
                            : cellMouse.containsMouse ? Theme.text : Theme.textMuted
                    }

                    MouseArea {
                        id: cellMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NotificationService.invoke(cell.modelData)
                    }
                }
            }
        }
    }

    // Delicate bottom countdown hairline progress bar for expiring alerts.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        anchors.bottomMargin: -NotificationService.toastPadding + 3
        height: 2
        radius: 1
        visible: !root.critical && root.timeoutMs > 0 && Theme.lively
        color: Qt.rgba(1, 1, 1, 0.08)

        Rectangle {
            width: Math.max(0, parent.width * Math.max(0, Math.min(1, root.remaining)))
            height: parent.height
            radius: parent.radius
            color: root.urgencyColor
            opacity: 0.85
        }
    }
}
