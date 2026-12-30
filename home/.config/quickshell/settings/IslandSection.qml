// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   I S L A N D   S E C T I O N                                            │
// │   island · where it sits, the time, what runs beside it, notifications   │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../theme"
import "../services"
import "../components"

// Two parts: the island at rest (where it meets the top edge, the time, what
// runs beside it, the glance), and the notifications that take it over. The
// shell is the notification daemon, so they are the island's.
SettingsSection {
    id: root

    // The visible part; set by `SettingsPanel`.
    property string tab: ""
    property string newRuleApp: ""
    property string newRuleMode: "mute"

    function addAppRule(): void {
        const name = root.newRuleApp.trim()
        if (name === "")
            return
        const rules = Object.assign({}, SettingsService.notificationRules ?? ({}))
        rules[name] = root.newRuleMode
        SettingsService.set("notificationRules", rules)
        root.newRuleApp = ""
    }

    // A live clock, so the format tiles show the real time in the real
    // typeface.
    SystemClock {
        id: clock

        precision: SystemClock.Seconds
    }

    // ── THE ISLAND ──────────────────────────────────────────────────────────

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.spacing
        visible: root.tab === "island"

        SettingGroup {
            title: Tr.t("The island")
            note: Tr.t("Where the island meets the top edge, and what opens it.")
            hint: Tr.t("A notch cuts the island into the top edge, and the bar's top margin no longer applies to it.")

            SettingTiles {
                label: Tr.t("Position")
                locked: SettingsService.barStyle === "bezel"
                reason: Tr.t("The bezel is always cut into the top edge")
                reading: SettingsService.notched
                    ? Tr.t("Cut into the top edge")
                    : Tr.t("Floating below the top edge")

                PreviewTile {
                    caption: Tr.t("Floating")
                    selected: !SettingsService.islandAttached
                    onPicked: SettingsService.set("islandAttached", false)

                    BarPreview {
                        anchors.centerIn: parent
                        attached: false
                        barStyle: SettingsService.barStyle
                    }
                }

                PreviewTile {
                    caption: Tr.t("Notch")
                    selected: SettingsService.islandAttached
                    onPicked: SettingsService.set("islandAttached", true)

                    BarPreview {
                        anchors.centerIn: parent
                        attached: true
                        barStyle: SettingsService.barStyle
                    }
                }
            }

            SettingRow {
                label: Tr.t("Screen position")
                reading: SettingsService.islandPosition === "left"
                    ? Tr.t("Pinned to the left edge")
                    : (SettingsService.islandPosition === "right"
                        ? Tr.t("Pinned to the right edge")
                        : Tr.t("Centred along the top edge"))

                SegmentedControl {
                    options: [
                        { id: "left", label: Tr.t("Left") },
                        { id: "center", label: Tr.t("Centre") },
                        { id: "right", label: Tr.t("Right") }
                    ]
                    current: SettingsService.islandPosition
                    onSelected: id => SettingsService.set("islandPosition", id)
                }
            }

            SettingRow {
                label: Tr.t("A glance on hover")
                reading: SettingsService.islandSummary
                    ? Tr.t("Resting the pointer on the island opens it")
                    : Tr.t("Only a click opens anything")

                ToggleSwitch {
                    checked: SettingsService.islandSummary
                    onToggled: checked => SettingsService.set("islandSummary", checked)
                }
            }

            SettingRow {
                label: Tr.t("Music on the resting island")
                reading: SettingsService.islandSpectrum ? Tr.t("Moving with the sound") : Tr.t("A still note")

                ToggleSwitch {
                    checked: SettingsService.islandSpectrum
                    onToggled: checked => SettingsService.set("islandSpectrum", checked)
                }
            }
        }

        // ── RESTING SIZE ────────────────────────────────────────────────────

        SettingGroup {
            title: Tr.t("Resting size")
            note: Tr.t("Independent width, height, padding and corner radius for the island at rest.")
            hint: Tr.t("Width acts as a minimum when live activities are shown beside the clock. Height and corner radius can differ from the rest of the bar.")

            SettingSlider {
                label: Tr.t("Resting width")
                value: SettingsService.islandWidth > 0
                    ? SettingsService.islandWidth : ModuleService.naturalRestWidth
                from: 100
                to: 360
                stepSize: 10
                unit: " px"
                reading: SettingsService.islandWidth > 0
                    ? `${SettingsService.islandWidth} px`
                    : Tr.t("Auto · %1 px").arg(ModuleService.restWidth)
                onMoved: value => SettingsService.set("islandWidth", Math.round(value / 10) * 10)
            }

            SettingRow {
                visible: SettingsService.islandWidth > 0
                label: Tr.t("Automatic resting width")
                reading: Tr.t("Fit the clock and running activities")

                PillButton {
                    text: Tr.t("Auto")
                    implicitHeight: 28
                    onClicked: SettingsService.set("islandWidth", 0)
                }
            }

            SettingSlider {
                label: Tr.t("Resting height")
                value: SettingsService.islandHeight > 0
                    ? SettingsService.islandHeight : SettingsService.barHeight
                from: 24
                to: 56
                stepSize: 2
                unit: " px"
                reading: SettingsService.islandHeight > 0
                    ? `${SettingsService.islandHeight} px`
                    : Tr.t("Bar · %1 px").arg(SettingsService.barHeight)
                onMoved: value => SettingsService.set("islandHeight", Math.round(value / 2) * 2)
            }

            SettingRow {
                visible: SettingsService.islandHeight > 0
                label: Tr.t("Follow bar height")
                reading: Tr.t("Match the active bar height")

                PillButton {
                    text: Tr.t("Follow bar")
                    implicitHeight: 28
                    onClicked: SettingsService.set("islandHeight", 0)
                }
            }

            SettingSlider {
                label: Tr.t("Inner padding")
                value: SettingsService.islandPadding
                from: 0
                to: 32
                stepSize: 2
                unit: " px"
                reading: SettingsService.islandPadding > 0
                    ? `${SettingsService.islandPadding} px`
                    : Tr.t("Default")
                onMoved: value => SettingsService.set("islandPadding", Math.round(value / 2) * 2)
            }

            SettingSlider {
                label: Tr.t("Resting corner radius")
                value: SettingsService.islandRadius >= 0
                    ? SettingsService.islandRadius
                    : (SettingsService.barRadius >= 0
                        ? SettingsService.barRadius : Theme.radiusLarge + 4)
                from: 0
                to: 28
                stepSize: 2
                unit: " px"
                reading: SettingsService.islandRadius >= 0
                    ? `${SettingsService.islandRadius} px`
                    : Tr.t("Follow bar")
                onMoved: value => SettingsService.set("islandRadius", Math.round(value / 2) * 2)
            }

            SettingRow {
                visible: SettingsService.islandRadius >= 0
                label: Tr.t("Follow bar corner radius")
                reading: Tr.t("Match the bar's capsule radius")

                PillButton {
                    text: Tr.t("Follow bar")
                    implicitHeight: 28
                    onClicked: SettingsService.set("islandRadius", -1)
                }
            }
        }

        // ── EXPANDED PANELS ─────────────────────────────────────────────────

        SettingGroup {
            title: Tr.t("Expanded panels")
            note: Tr.t("Sizing, padding and corners for open island panels and the hover glance.")
            hint: Tr.t("The control centre keeps its own dedicated scale, padding, opacity and corner controls under Control Centre → Scale & surface.")

            SettingSlider {
                label: Tr.t("Panel scale")
                value: SettingsService.islandPanelScale
                from: 85
                to: 125
                stepSize: 5
                unit: "%"
                onMoved: value => SettingsService.set("islandPanelScale", Math.round(value / 5) * 5)
            }

            SettingSlider {
                label: Tr.t("Panel padding")
                value: SettingsService.islandPanelPadding > 0
                    ? SettingsService.islandPanelPadding : Theme.panelPadding
                from: 8
                to: 36
                stepSize: 2
                unit: " px"
                reading: SettingsService.islandPanelPadding > 0
                    ? `${SettingsService.islandPanelPadding} px`
                    : Tr.t("Auto · %1 px").arg(Theme.panelPadding)
                onMoved: value => SettingsService.set("islandPanelPadding", Math.round(value / 2) * 2)
            }

            SettingRow {
                visible: SettingsService.islandPanelPadding > 0
                label: Tr.t("Automatic panel padding")
                reading: Tr.t("Follow the active UI density")

                PillButton {
                    text: Tr.t("Auto")
                    implicitHeight: 28
                    onClicked: SettingsService.set("islandPanelPadding", 0)
                }
            }

            SettingSlider {
                label: Tr.t("Panel corner radius")
                value: SettingsService.islandPanelRadius >= 0
                    ? SettingsService.islandPanelRadius : Theme.radiusLarge
                from: 0
                to: 36
                stepSize: 2
                unit: " px"
                reading: SettingsService.islandPanelRadius >= 0
                    ? `${SettingsService.islandPanelRadius} px`
                    : Tr.t("Theme · %1 px").arg(Theme.radiusLarge)
                onMoved: value => SettingsService.set("islandPanelRadius", Math.round(value / 2) * 2)
            }

            SettingRow {
                visible: SettingsService.islandPanelRadius >= 0
                label: Tr.t("Follow theme corner radius")
                reading: Tr.t("Match the active design system")

                PillButton {
                    text: Tr.t("Follow theme")
                    implicitHeight: 28
                    onClicked: SettingsService.set("islandPanelRadius", -1)
                }
            }
        }

        // ── CLOCK ───────────────────────────────────────────────────────────

        SettingGroup {
            title: Tr.t("Clock")
            note: Tr.t("Shown on the resting island, and larger in the glance.")
            hint: Tr.t("Seconds make the clock repaint sixty times as often.")

            SettingTiles {
                label: Tr.t("Clock format")

                Repeater {
                    model: SettingsService.clockFormats

                    PreviewTile {
                        id: formatTile

                        required property var modelData

                        caption: Tr.t(formatTile.modelData.label)
                        selected: SettingsService.clockFormat === formatTile.modelData.id
                        onPicked: SettingsService.set("clockFormat", formatTile.modelData.id)

                        Text {
                            anchors.centerIn: parent
                            text: Tr.date(clock.date, SettingsService.clockShowsSeconds
                                ? formatTile.modelData.id.replace("mm", "mm:ss")
                                : formatTile.modelData.id)
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }
                    }
                }
            }

            SettingRow {
                label: Tr.t("Show the date")
                reading: SettingsService.clockShowsDate
                    ? Tr.t("Beside the time") : Tr.t("The time alone")

                ToggleSwitch {
                    checked: SettingsService.clockShowsDate
                    onToggled: checked => SettingsService.set("clockShowsDate", checked)
                }
            }

            SettingRow {
                label: Tr.t("Date format")
                reading: Tr.date(clock.date, SettingsService.clockDateFormat || "ddd d MMM")
                locked: !SettingsService.clockShowsDate
                reason: Tr.t("Turn on Show the date first")

                SegmentedControl {
                    options: SettingsService.clockDateFormats.map(entry => ({
                        id: entry.id,
                        label: Tr.t(entry.label)
                    }))
                    current: SettingsService.clockDateFormat || "ddd d MMM"
                    onSelected: id => SettingsService.set("clockDateFormat", id)
                }
            }

            SettingRow {
                label: Tr.t("Show seconds")

                ToggleSwitch {
                    checked: SettingsService.clockShowsSeconds
                    onToggled: checked => SettingsService.set("clockShowsSeconds", checked)
                }
            }
        }

        // ── BESIDE THE TIME ─────────────────────────────────────────────────
        //
        // Modules shown either side of the time while they run.

        SettingGroup {
            title: Tr.t("Beside the time")
            note: Tr.t("What is running sits either side of the time, two at most.")
            hint: Tr.t("A recording is always there and comes first; click its dot to stop it. Then the microphone, camera or screen in use, a countdown and media, which still work from their chips on the bar when kept off the island. The workspace comes last, for a bar without the strip; click it for the overview.")

            Repeater {
                model: SettingsService.besideChoices

                SettingRow {
                    id: besideRow

                    required property string modelData

                    readonly property bool privacy: besideRow.modelData === "privacy"
                    readonly property bool workspace: besideRow.modelData === "workspace"
                    readonly property bool machine: besideRow.modelData === "machine"
                    readonly property bool on: SettingsService.beside(besideRow.modelData)

                    label: besideRow.privacy ? Tr.t("Privacy")
                        : besideRow.workspace ? Tr.t("Workspace")
                        : besideRow.machine ? Tr.t("Virtual machines")
                        : Tr.t(ModuleService.entry(besideRow.modelData).name)
                    reading: besideRow.privacy
                        ? (besideRow.on ? Tr.t("What uses the microphone, camera or screen") : Tr.t("Not shown"))
                        : besideRow.workspace
                            ? (besideRow.on ? Tr.t("The one you are on") : Tr.t("Not shown"))
                        : besideRow.machine
                            ? (besideRow.on ? Tr.t("On the island while one runs") : Tr.t("Not shown"))
                        : besideRow.on
                            ? Tr.t("On the island while it runs") : Tr.t("Only where its chip is put")

                    ToggleSwitch {
                        checked: SettingsService.beside(besideRow.modelData)
                        onToggled: checked => SettingsService.setBeside(besideRow.modelData, checked)
                    }
                }
            }
        }

    }

    // ── NOTIFICATIONS ───────────────────────────────────────────────────────

    SettingGroup {
        visible: root.tab === "notifications"
        title: Tr.t("Notifications")
        note: Tr.t("New notifications appear briefly in the island.")
        hint: Tr.t("The shell is the notification daemon: notifications without their own timeout use the time below, and critical ones stay until dismissed. Do not disturb only keeps them off the screen; they still collect in the control centre until the shell restarts.")

        // Locked while Do not disturb is on, since nothing is shown.
        SettingSlider {
            label: Tr.t("How long one stays")
            value: SettingsService.notificationTimeout / 1000
            from: 2
            to: 15
            unit: " s"
            locked: NotificationService.doNotDisturb
            reason: Tr.t("Nothing is shown while Do not disturb is on")
            onMoved: value => SettingsService.set(
                "notificationTimeout", Math.round(value) * 1000)
        }

        SettingRow {
            label: Tr.t("Do not disturb")
            reading: NotificationService.doNotDisturb
                ? (NotificationService.dndRemainingMinutes > 0
                    ? Tr.t("Silenced for %1 min").arg(NotificationService.dndRemainingMinutes)
                    : Tr.t("Nothing takes the screen"))
                : (NotificationService.autoSilenced
                    ? Tr.t("Auto-silenced right now")
                    : Tr.t("Everything is shown"))

            ToggleSwitch {
                checked: NotificationService.doNotDisturb
                onToggled: NotificationService.toggleDoNotDisturb()
            }
        }

        SettingRow {
            label: Tr.t("Silence for")
            reading: NotificationService.dndRemainingMinutes > 0
                ? Tr.t("%1 min left").arg(NotificationService.dndRemainingMinutes)
                : Tr.t("Timed focus mode")

            RowLayout {
                spacing: 6

                Repeater {
                    model: [
                        { label: "30m", minutes: 30 },
                        { label: "1h",  minutes: 60 },
                        { label: "2h",  minutes: 120 },
                        { label: "Off", minutes: -1 }
                    ]

                    PillButton {
                        required property var modelData
                        text: Tr.t(modelData.label)
                        implicitHeight: 28
                        active: modelData.minutes < 0
                            ? !NotificationService.doNotDisturb
                            : (NotificationService.dndRemainingMinutes > 0
                                && Math.abs(NotificationService.dndRemainingMinutes - modelData.minutes) <= 1)
                        onClicked: NotificationService.silenceFor(modelData.minutes)
                    }
                }
            }
        }

        SettingRow {
            label: Tr.t("Auto-silence in fullscreen")

            ToggleSwitch {
                checked: SettingsService.dndOnFullscreen
                onToggled: checked => SettingsService.set("dndOnFullscreen", checked)
            }
        }

        SettingRow {
            label: Tr.t("Auto-silence while screen sharing")

            ToggleSwitch {
                checked: SettingsService.dndOnScreenShare
                onToggled: checked => SettingsService.set("dndOnScreenShare", checked)
            }
        }

        SettingRow {
            label: Tr.t("Kept")
            reading: NotificationService.history.length > 0
                ? `${NotificationService.history.length} ${Tr.t("in this session")}`
                : Tr.t("Nothing kept")

            PillButton {
                text: Tr.t("Clear")
                icon: "󰜉"
                implicitWidth: 92
                implicitHeight: 30
                enabled: NotificationService.history.length > 0
                onClicked: NotificationService.clearHistory()
            }
        }
    }

    // The applications that have notified this session, and any with a rule.
    SettingGroup {
        visible: root.tab === "notifications"
        title: Tr.t("Per application")
        note: Tr.t("What each application's notifications do.")

        SettingBlock {
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Theme.segmentHeight
                    radius: Theme.radiusSmall
                    color: Theme.island
                    border.color: newRuleInput.activeFocus
                        ? Theme.accent : Theme.borderIn(QsWindow.window)
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    TextInput {
                        id: newRuleInput

                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        text: root.newRuleApp
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.text
                        selectByMouse: true
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true

                        onTextEdited: root.newRuleApp = newRuleInput.text
                        onAccepted: root.addAppRule()
                        Keys.onEscapePressed: {
                            newRuleInput.text = ""
                            root.newRuleApp = ""
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            visible: newRuleInput.text === ""
                            text: Tr.t("Add app rule (e.g. Discord)")
                            elide: Text.ElideRight
                            font: newRuleInput.font
                            color: Theme.textMuted
                        }
                    }
                }

                SegmentedControl {
                    options: [
                        { id: "mute", label: Tr.t("Mute") },
                        { id: "silent", label: Tr.t("Silent") },
                        { id: "popup", label: Tr.t("Popup only") }
                    ]
                    current: root.newRuleMode
                    onSelected: id => root.newRuleMode = id
                }

                PillButton {
                    text: Tr.t("Add")
                    enabled: root.newRuleApp.trim() !== ""
                    active: root.newRuleApp.trim() !== ""
                    onClicked: root.addAppRule()
                }
            }
        }

        // The applications that have notified, and any with a rule.
        Repeater {
            id: appRules

            model: ScriptModel {
                values: {
                    const names = Object.keys(SettingsService.notificationRules ?? ({}))
                    for (const entry of NotificationService.history)
                        if (entry.appName && names.indexOf(entry.appName) < 0)
                            names.push(entry.appName)
                    return names.sort()
                }
            }

            SettingRow {
                id: appRow

                required property string modelData
                readonly property string rule: NotificationService.ruleFor(appRow.modelData)

                label: appRow.modelData
                reading: appRow.rule === "mute" ? Tr.t("Closed unseen")
                    : appRow.rule === "silent" ? Tr.t("Kept in the control centre, never shown")
                    : appRow.rule === "popup" ? Tr.t("Shown, never kept")
                    : Tr.t("Shown and kept, as any other")

                SegmentedControl {
                    options: [
                        { id: "", label: Tr.t("Default") },
                        { id: "mute", label: Tr.t("Mute") },
                        { id: "silent", label: Tr.t("Silent") },
                        { id: "popup", label: Tr.t("Popup only") }
                    ]
                    current: appRow.rule
                    onSelected: id => {
                        const rules = Object.assign({}, SettingsService.notificationRules ?? ({}))
                        if (id === "")
                            delete rules[appRow.modelData]
                        else
                            rules[appRow.modelData] = id
                        SettingsService.set("notificationRules", rules)
                    }
                }
            }
        }
    }

    // ── CHANGES OF STATE ────────────────────────────────────────────────────

    SettingGroup {
        visible: root.tab === "notifications"
        title: Tr.t("Changes of state")
        note: Tr.t("Say what changed when the microphone, a radio, a lock key or the like is switched.")
        hint: Tr.t("On the island is the readout that also shows the volume and brightness. As a notification, the changes without a level come as notifications and the volume and brightness stay on the island; Do not disturb silences them. Off also hides the volume, brightness and charging readouts.")

        SettingRow {
            label: Tr.t("Shown")

            SegmentedControl {
                options: [
                    { id: "island", label: Tr.t("On the island") },
                    { id: "notification", label: Tr.t("As a notification") },
                    { id: "off", label: Tr.t("Off") }
                ]
                current: SettingsService.osdStyle
                onSelected: id => SettingsService.set("osdStyle", id)
            }
        }
    }
}
