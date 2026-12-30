// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   C L O C K   M O D U L E                                                │
// │   clock · the island's resting face                                      │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell

import "../../theme"
import "../../services"

// The time, optionally with the date. It has no chip or layout slot: it is
// what the island shows at rest.
Item {
    id: root

    implicitWidth: holder.implicitWidth
    implicitHeight: Theme.capsuleHeight

    // Tick every second only when seconds are shown.
    SystemClock {
        id: clock
        precision: SettingsService.clockShowsSeconds
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    // Seconds are appended to the chosen format so the two settings stay
    // independent.
    readonly property string format: SettingsService.clockShowsSeconds
        ? SettingsService.clockFormat.replace("mm", "mm:ss")
        : SettingsService.clockFormat

    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: detail
    }

    Component {
        id: detail

        Item {
            implicitWidth: row.implicitWidth
            implicitHeight: root.height > 0 ? root.height : Theme.capsuleHeight

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 7

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.date(clock.date, root.format)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeRegular
                    font.weight: Font.Bold
                    font.letterSpacing: 0.2
                    font.features: { "tnum": 1 }
                    color: Theme.text
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: SettingsService.clockShowsDate
                    implicitWidth: dateText.implicitWidth + 12
                    implicitHeight: Math.min(20, Math.max(16, (root.height > 0 ? root.height : Theme.capsuleHeight) - 10))
                    radius: height / 2
                    color: Theme.accentWash
                    border.color: Theme.lively ? Qt.alpha(Theme.accent, 0.24) : "transparent"
                    border.width: Theme.lively ? 1 : 0

                    Text {
                        id: dateText
                        anchors.centerIn: parent
                        text: Tr.date(clock.date, SettingsService.clockDateFormat || "ddd d MMM")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.25
                        font.features: { "tnum": 1 }
                        color: Theme.textMuted
                    }
                }
            }
        }
    }
}
