// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   P O W E R   D E T A I L                                                │
// │   the power profile · every one the machine has, one press each          │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../theme"
import "../../services"
import "../../components"

// Opened from the power tile: power profiles, battery health & cycle count
// (when a laptop battery is present), and active idle inhibitors ("Why is my
// laptop awake?"). Sizes are `SystemService`'s.
ColumnLayout {
    id: root

    signal back()

    spacing: 0

    Component.onCompleted: {
        IdleService.refreshInhibitors()
        BatteryService.refreshDetails()
    }

    component InfoRow: Rectangle {
        id: infoRow

        property string label: ""
        property string value: ""
        property color valueColor: Theme.textMuted

        implicitWidth: parent ? parent.width : 0
        implicitHeight: Theme.detailRow
        radius: Theme.radiusSmall
        color: "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: infoRow.label
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeRegular - 1
                color: Theme.text
            }

            Text {
                elide: Text.ElideLeft
                text: infoRow.value
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSmall
                color: infoRow.valueColor
            }
        }
    }

    DetailHeading {
        title: Tr.t("Power")
        detail: SystemService.powerAvailable
            ? Tr.t(SystemService.powerLabel)
            : (BatteryService.available ? `${BatteryService.percent}%` : "")
        onBack: root.back()
    }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: width
        contentHeight: sections.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: sections

            width: parent.width
            spacing: Theme.detailGap

            DetailSection {
                title: Tr.t("Profile")

                Repeater {
                    model: SystemService.powerAvailable ? SystemService.powerProfiles : []

                    DetailChoice {
                        required property var modelData

                        text: `${modelData.icon}   ${Tr.t(modelData.label)}`
                        chosen: SystemService.powerProfile === modelData.id
                        onPicked: SystemService.setPowerProfile(modelData.id)
                    }
                }

                InfoRow {
                    visible: !SystemService.powerAvailable
                    label: Tr.t("Needs power-profiles-daemon")
                    value: "󰀦"
                    valueColor: Theme.indicatorWarn
                }
            }

            DetailSection {
                visible: BatteryService.available
                title: Tr.t("Battery")

                InfoRow {
                    label: `${BatteryService.icon}   ${BatteryService.percent}%`
                    value: BatteryService.estimate !== ""
                        ? `${BatteryService.stateWord} · ${BatteryService.estimate}`
                        : BatteryService.stateWord
                    valueColor: BatteryService.tint
                }

                InfoRow {
                    visible: BatteryService.watts > 0
                    label: Tr.t("Power draw")
                    value: `${BatteryService.watts.toFixed(1)} W`
                }

                InfoRow {
                    visible: BatteryService.effectiveHealthKnown
                    label: Tr.t("Battery health")
                    value: `${BatteryService.effectiveHealth}%`
                    valueColor: BatteryService.effectiveHealth < 60
                        ? Theme.indicatorBad
                        : (BatteryService.effectiveHealth < 80
                            ? Theme.indicatorWarn : Theme.text)
                }

                InfoRow {
                    visible: BatteryService.cycleCount >= 0
                    label: Tr.t("Cycle count")
                    value: String(BatteryService.cycleCount)
                }
            }

            DetailSection {
                title: Tr.t("Awake status")

                Rectangle {
                    width: parent ? parent.width : 0
                    height: Theme.detailRow
                    radius: Theme.radiusSmall
                    color: awakeMouse.containsMouse
                        ? Theme.surfaceHoverIn(QsWindow.window)
                        : Qt.alpha(Theme.surfaceHoverIn(QsWindow.window), 0)

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                    MouseArea {
                        id: awakeMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: IdleService.keepAwake = !IdleService.keepAwake
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: `${IdleService.keepAwake ? "󰅶" : "󰒲"}   ${Tr.t("Keep awake")}`
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeRegular - 1
                            color: Theme.text
                        }

                        ToggleSwitch {
                            checked: IdleService.keepAwake
                            onToggled: checked => IdleService.keepAwake = checked
                        }
                    }
                }

                InfoRow {
                    visible: IdleService.activeReasons.length === 0
                    label: Tr.t("Idle timeouts running normally")
                    value: ""
                }

                Repeater {
                    model: IdleService.activeReasons

                    Rectangle {
                        id: inhibitorRow

                        required property string modelData

                        width: parent ? parent.width : 0
                        height: Theme.detailRow
                        radius: Theme.radiusSmall
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: "󰅶"
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.indicatorWarn
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: inhibitorRow.modelData
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.textMuted
                            }
                        }
                    }
                }
            }
        }
    }
}
