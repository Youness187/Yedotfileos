// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S E R V E R S   M O D U L E                                            │
// │   development servers · listening ports on the chip, panel on open       │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../../theme"
import "../../services"
import "../../components"

// The listening port count (or the sole port) on the chip (`ModuleService`);
// this card summarises the first few listeners and opens `ServersPanel` in the
// island for opening, copying or stopping individual ports.
Item {
    id: root

    property bool compact: false

    implicitWidth: holder.implicitWidth
    implicitHeight: holder.implicitHeight

    Component.onCompleted: ServersService.subscribe()
    Component.onDestruction: ServersService.release()

    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: detail
    }

    Component {
        id: detail

        ModuleCard {
            title: Tr.t("Servers")
            subtitle: ServersService.error !== "" ? ServersService.error
                : ServersService.servers.length === 0 ? Tr.t("None listening")
                : `${ServersService.servers.length} ${Tr.t("listening")}`
                  + (ServersService.exposed > 0
                      ? ` · ${ServersService.exposed} ${Tr.t("open to the network")}` : "")

            mark: RingIndicator {
                anchors.fill: parent
                thickness: 3
                progress: 0
                trackColor: Theme.indicatorDim

                Text {
                    anchors.centerIn: parent
                    text: IconService.glyph("mod.servers", "󰒋")
                    font.family: Theme.fontMono
                    font.pixelSize: 18
                    color: ServersService.servers.length > 0 ? Theme.indicator : Theme.textMuted
                }
            }

            Repeater {
                model: ServersService.servers.slice(0, 3)

                CardFact {
                    required property var modelData

                    name: modelData.runner !== ""
                        ? `${modelData.project} · ${modelData.runner}` : modelData.project
                    value: `:${modelData.port}`
                    valueColor: modelData.network ? Theme.indicatorWarn : Theme.accent
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.cardRow
                visible: ServersService.servers.length === 0
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: Tr.t("Start a server inside a project and its port appears here.")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.cardRow
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: ServersService.servers.length > 3
                        ? Tr.t("and %1 more").arg(ServersService.servers.length - 3) : ""
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }

                // Modules can't reach the island, so this requests the panel.
                PillButton {
                    implicitHeight: Theme.cardRow
                    text: Tr.t("Open")
                    onClicked: ModuleService.requestPanel("servers")
                }
            }
        }
    }
}
