// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   B L U E T O O T H   D E T A I L                                        │
// │   paired and nearby bluetooth devices                                    │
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

// The list behind the Bluetooth tile. Discovery runs only while this view
// exists: a lingering scan costs power and floods the list.
ColumnLayout {
    id: root

    signal back()
    signal pageRequested(string panel)

    Keys.onPressed: event => event.accepted = tabs.handle(event, index => root.activate(index))

    // The Nth device in the list: pair, connect or disconnect it.
    function activate(index: int): void {
        if (index < root.listed.length)
            BluetoothService.connectDevice(root.listed[index])
    }

    // No back arrow when opened from the bar, where there is nothing to go
    // back to.
    property bool backable: true

    // Unnamed devices are folded away rather than dropped.
    property bool showUnnamed: false

    readonly property var listed: root.showUnnamed
        ? BluetoothService.devices.concat(BluetoothService.unnamedDevices)
        : BluetoothService.devices

    spacing: Theme.cardGap

    Component.onCompleted: {
        BluetoothService.panelOpen = true
        BluetoothService.refresh()
        if (BluetoothService.enabled)
            BluetoothService.setDiscovering(true)
        // Focus on open, or Tab goes to whatever had the keyboard before.
        if (tabs.visible)
            root.forceActiveFocus()
    }
    Component.onDestruction: {
        BluetoothService.panelOpen = false
        BluetoothService.setDiscovering(false)
    }

    // Only in the island: the module card has no panel to switch to.
    ConnectivityTabs {
        id: tabs

        visible: root.backable
        page: "bluetooth"
        onPageRequested: panel => root.pageRequested(panel)
    }

    // The heading a module's card has (`ModuleCard`), with the back arrow in
    // front of it when there is somewhere to go back to.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.cardMark
        spacing: 10

        IconButton {
            icon: "󰅁"
            iconSize: 14
            visible: root.backable
            onClicked: root.back()
        }

        RingIndicator {
            Layout.preferredWidth: Theme.cardMark
            Layout.preferredHeight: Theme.cardMark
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

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: "Bluetooth"
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
                color: Theme.text
            }

            Text {
                Layout.fillWidth: true
                text: {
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
                    return BluetoothService.summary
                }
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
            }
        }

        IconButton {
            icon: "󰑐"
            active: BluetoothService.discovering
            enabled: BluetoothService.enabled
            opacity: enabled ? 1 : 0.4
            onClicked: BluetoothService.scan()
        }

        ToggleSwitch {
            checked: BluetoothService.enabled
            enabled: BluetoothService.available && !BluetoothService.hardBlocked
            onToggled: checked => BluetoothService.setPower(checked)
        }
    }

    // Quick actions when the adapter is live.
    RowLayout {
        Layout.fillWidth: true
        visible: BluetoothService.enabled
        spacing: 8

        PillButton {
            icon: "󰂰"
            text: BluetoothService.discovering ? Tr.t("Scanning…") : Tr.t("Scan")
            active: BluetoothService.discovering
            onClicked: BluetoothService.scan()
        }

        PillButton {
            icon: "󰈈"
            text: Tr.t("Discoverable")
            active: BluetoothService.discoverable
            onClicked: BluetoothService.setDiscoverable(!BluetoothService.discoverable)
        }

        Item { Layout.fillWidth: true }
    }

    // Inline soft-block recovery banner.
    Rectangle {
        Layout.fillWidth: true
        visible: BluetoothService.softBlocked && !BluetoothService.hardBlocked && !BluetoothService.enabled
        implicitHeight: softRow.implicitHeight + 16
        radius: Theme.radiusMedium
        color: Qt.alpha(Theme.yellow, 0.12)
        border.color: Qt.alpha(Theme.yellow, 0.4)
        border.width: 1

        RowLayout {
            id: softRow
            anchors.fill: parent
            anchors.margins: 8
            spacing: 8

            Text {
                text: "󰂲"
                font.family: Theme.fontMono
                font.pixelSize: 14
                color: Theme.yellow
            }

            Text {
                Layout.fillWidth: true
                text: Tr.t("Bluetooth is blocked by rfkill")
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.text
            }

            PillButton {
                text: Tr.t("Unblock & Turn On")
                active: true
                onClicked: BluetoothService.unblockAndEnable()
            }
        }
    }

    // Inline hard-block banner.
    Rectangle {
        Layout.fillWidth: true
        visible: BluetoothService.hardBlocked
        implicitHeight: hardRow.implicitHeight + 16
        radius: Theme.radiusMedium
        color: Qt.alpha(Theme.yellow, 0.12)
        border.color: Qt.alpha(Theme.yellow, 0.4)
        border.width: 1

        RowLayout {
            id: hardRow
            anchors.fill: parent
            anchors.margins: 8
            spacing: 8

            Text {
                text: "󰀦"
                font.family: Theme.fontMono
                font.pixelSize: 14
                color: Theme.yellow
            }

            Text {
                Layout.fillWidth: true
                text: Tr.t("Bluetooth is disabled by a hardware switch")
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.text
            }
        }
    }

    // Inline error banner.
    Rectangle {
        Layout.fillWidth: true
        visible: BluetoothService.lastError !== ""
        implicitHeight: errorRow.implicitHeight + 12
        radius: Theme.radiusMedium
        color: Qt.alpha(Theme.red, 0.12)
        border.color: Qt.alpha(Theme.red, 0.4)
        border.width: 1

        RowLayout {
            id: errorRow
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 6
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 8

            Text {
                text: "󰀦"
                font.family: Theme.fontMono
                font.pixelSize: 13
                color: Theme.red
            }

            Text {
                Layout.fillWidth: true
                text: BluetoothService.lastError
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.text
            }

            IconButton {
                implicitWidth: 24
                implicitHeight: 24
                icon: "󰅖"
                iconSize: 12
                iconColor: Theme.textMuted
                onClicked: BluetoothService.clearError()
            }
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.listed.length === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        text: {
            if (!BluetoothService.available)
                return Tr.t("No Bluetooth adapter detected")
            if (BluetoothService.hardBlocked)
                return Tr.t("Turn on the hardware wireless switch to use Bluetooth")
            if (BluetoothService.softBlocked && !BluetoothService.enabled)
                return Tr.t("Unblock Bluetooth to see devices")
            if (!BluetoothService.enabled)
                return Tr.t("Turn Bluetooth on to see devices")
            return BluetoothService.discovering
                ? Tr.t("Searching for nearby devices…")
                : Tr.t("Nothing found yet")
        }
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.textMuted
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.listed.length > 0
        clip: true
        spacing: 4
        model: ScriptModel {
            values: root.listed
            objectProp: "address"
            comparisonMode: BluetoothService.usingFallback
                ? ObjectComparison.Structure : ObjectComparison.Identity
        }
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: entry

            required property var modelData
            readonly property bool isBusy: BluetoothService.busyAddress !== ""
                && BluetoothService.busyAddress.toUpperCase() === ((entry.modelData.address ?? "") + "").toUpperCase()
            readonly property bool showActions: entry.modelData.paired
                && (entryMouse.containsMouse || trustMouse.containsMouse || forgetMouse.containsMouse)

            width: ListView.view.width
            height: 48
            radius: Theme.radiusMedium
            color: entry.modelData.connected || entryMouse.containsMouse
                || trustMouse.containsMouse || forgetMouse.containsMouse
                ? Theme.surfaceHoverIn(QsWindow.window) : Theme.surfaceIn(QsWindow.window)
            border.color: entry.modelData.connected ? Theme.accent : Theme.borderIn(QsWindow.window)
            border.width: 1

            Behavior on color { ColorAnimation { duration: Theme.durationFast } }

            // Declared before RowLayout so the Trust and Forget buttons sit
            // above it and receive pointer clicks.
            MouseArea {
                id: entryMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // The right button forgets a paired device, as the bin does.
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (entry.modelData.paired)
                            BluetoothService.forgetDevice(entry.modelData)
                        return
                    }
                    BluetoothService.connectDevice(entry.modelData)
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 12
                spacing: 10

                Text {
                    text: BluetoothService.deviceIcon(entry.modelData)
                    font.family: Theme.fontMono
                    font.pixelSize: 15
                    color: entry.modelData.connected ? Theme.accent : Theme.textMuted
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        // The address rather than BlueZ's Alias, which for a
                        // device with no name is the address with dashes.
                        text: BluetoothService.isNamed(entry.modelData)
                            ? entry.modelData.name : entry.modelData.address
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: entry.modelData.connected ? Font.DemiBold : Font.Normal
                        color: entry.modelData.connected ? Theme.accent : Theme.text
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (entry.isBusy) {
                                switch (BluetoothService.busyAction) {
                                case "pair": return Tr.t("Pairing…")
                                case "disconnect": return Tr.t("Disconnecting…")
                                case "trust": return Tr.t("Updating…")
                                case "forget": return Tr.t("Removing…")
                                default: return Tr.t("Connecting…")
                                }
                            }
                            if (!entry.modelData.connected && entry.modelData.pairing)
                                return Tr.t("Pairing…")
                            const bits = []
                            bits.push(Tr.t(entry.modelData.connected ? "Connected"
                                : (entry.modelData.paired ? "Paired" : "Available")))
                            if (entry.modelData.trusted)
                                bits.push(Tr.t("Trusted"))
                            if (entry.modelData.batteryAvailable)
                                bits.push(`${Math.round((entry.modelData.battery ?? 0) * 100)}%`)
                            return bits.join(" · ")
                        }
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                        color: Theme.textMuted
                    }
                }

                Item {
                    visible: entry.showActions
                    implicitWidth: 24
                    implicitHeight: 24

                    Text {
                        anchors.centerIn: parent
                        text: "󰒘"
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: entry.modelData.trusted
                            ? (trustMouse.containsMouse ? Theme.accentHover : Theme.accent)
                            : (trustMouse.containsMouse ? Theme.text : Theme.textMuted)

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                    }

                    MouseArea {
                        id: trustMouse
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.trustDevice(entry.modelData)
                    }
                }

                Item {
                    visible: entry.showActions
                    implicitWidth: 24
                    implicitHeight: 24

                    Text {
                        anchors.centerIn: parent
                        text: "󰆴"
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: forgetMouse.containsMouse ? Theme.red : Theme.textMuted

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                    }

                    MouseArea {
                        id: forgetMouse
                        anchors.fill: parent
                        anchors.margins: -3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.forgetDevice(entry.modelData)
                    }
                }

                Text {
                    visible: entry.modelData.connected
                    text: "󰄬"
                    font.family: Theme.fontMono
                    font.pixelSize: 13
                    color: Theme.accent
                }
            }
        }
    }

    // The fold for devices without a name.
    Item {
        Layout.alignment: Qt.AlignHCenter
        visible: BluetoothService.unnamedCount > 0
        implicitWidth: unnamedRow.implicitWidth + 16
        implicitHeight: unnamedRow.implicitHeight + 8

        Row {
            id: unnamedRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: root.showUnnamed ? "󰅃" : "󰅀"
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeLabel
                color: unnamedMouse.containsMouse ? Theme.text : Theme.textMuted
            }

            Text {
                text: BluetoothService.unnamedCount === 1
                    ? Tr.t("1 unnamed device nearby")
                    : Tr.t("%1 unnamed devices nearby").arg(BluetoothService.unnamedCount)
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                color: unnamedMouse.containsMouse ? Theme.text : Theme.textMuted
            }
        }

        MouseArea {
            id: unnamedMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.showUnnamed = !root.showUnnamed
        }
    }
}
