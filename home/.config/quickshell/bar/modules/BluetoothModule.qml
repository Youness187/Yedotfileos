// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   B L U E T O O T H   M O D U L E                                        │
// │   bluetooth · connected devices, radio switch when open                  │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../../theme"
import "../../services"
import "../../components"

// The chip names the connected device, so audio that fell back to the
// speakers is visible at a glance; the card exposes quick power, rfkill
// recovery, discoverable toggle, and a door to the full device panel.
Item {
    id: root

    implicitWidth: holder.implicitWidth
    implicitHeight: holder.implicitHeight

    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: detail
    }

    Component {
        id: detail

        ModuleCard {
            title: BluetoothService.summary
            subtitle: {
                if (BluetoothService.powerPending)
                    return Tr.t("Turning on…")
                if (BluetoothService.hardBlocked)
                    return Tr.t("Hardware switch off")
                if (BluetoothService.softBlocked && !BluetoothService.enabled)
                    return Tr.t("Blocked by rfkill")
                if (!BluetoothService.available)
                    return Tr.t("No adapter")
                if (!BluetoothService.enabled)
                    return Tr.t("Adapter off")
                if (BluetoothService.discovering)
                    return Tr.t("Looking for devices…")
                const count = BluetoothService.connectedDevices.length
                if (count === 0)
                    return Tr.t("On · nothing connected")
                return count === 1
                    ? Tr.t("On · 1 device connected")
                    : Tr.t("On · %1 devices connected").arg(count)
            }

            mark: RingIndicator {
                anchors.fill: parent
                thickness: 3
                progress: 0
                trackColor: Theme.indicatorDim

                Text {
                    anchors.centerIn: parent
                    text: BluetoothService.icon
                    font.family: Theme.fontMono
                    font.pixelSize: 18
                    color: BluetoothService.enabled ? Theme.indicator
                        : (BluetoothService.hardBlocked || BluetoothService.softBlocked
                            ? Theme.yellow : Theme.textMuted)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.cardRow
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: BluetoothService.adapterName
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }

                ToggleSwitch {
                    checked: BluetoothService.enabled
                    enabled: BluetoothService.available && !BluetoothService.hardBlocked
                    onToggled: checked => BluetoothService.setPower(checked)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.cardRow
                visible: BluetoothService.softBlocked && !BluetoothService.hardBlocked && !BluetoothService.enabled
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: Tr.t("Blocked by rfkill")
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.yellow
                }

                PillButton {
                    implicitHeight: Theme.cardRow
                    text: Tr.t("Unblock")
                    active: true
                    onClicked: BluetoothService.unblockAndEnable()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.cardRow
                visible: BluetoothService.enabled
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: Tr.t("Discoverable")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }

                ToggleSwitch {
                    checked: BluetoothService.discoverable
                    onToggled: checked => BluetoothService.setDiscoverable(checked)
                }
            }

            CardFact {
                visible: !BluetoothService.enabled
                    && !(BluetoothService.softBlocked && !BluetoothService.hardBlocked)
                name: Tr.t("Status")
                value: BluetoothService.hardBlocked ? Tr.t("Hardware switch off")
                    : (!BluetoothService.available ? Tr.t("No adapter") : Tr.t("Adapter off"))
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.cardRow
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: {
                        const list = BluetoothService.connectedDevices
                        if (list.length === 0)
                            return Tr.t("No devices connected")
                        if (list.length <= 2)
                            return list.map(device => device.name || device.address).join(", ")
                        return Tr.t("%1 devices connected").arg(list.length)
                    }
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }

                PillButton {
                    implicitHeight: Theme.cardRow
                    text: Tr.t("Open")
                    onClicked: ModuleService.requestPanel("bluetooth")
                }
            }
        }
    }
}
