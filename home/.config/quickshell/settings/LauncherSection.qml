// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   L A U N C H E R   S E C T I O N                                        │
// │   launcher · results, prefixes and clipboard                             │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../theme"
import "../services"
import "../components"

// Launcher modes are chosen by the first character typed; the sigils are
// listed and changed here.
SettingsSection {
    id: root

    // The visible part; set by `SettingsPanel`.
    property string tab: ""

    readonly property var aliasEntries: {
        const map = SettingsService.launcherAliases ?? ({})
        const out = []
        if (map && typeof map === "object") {
            for (const key of Object.keys(map)) {
                const target = String(map[key] ?? "").trim()
                if (key.trim() !== "" && target !== "")
                    out.push({ key: key, target: target })
            }
        }
        out.sort((a, b) => a.key.localeCompare(b.key, undefined, { sensitivity: "base" }))
        return out
    }

    function addAlias(): void {
        const key = aliasKeyInput.text.trim().toLowerCase()
        const target = aliasTargetInput.text.trim()
        if (key === "" || target === "")
            return
        const next = Object.assign({}, SettingsService.launcherAliases ?? ({}))
        next[key] = target
        SettingsService.set("launcherAliases", next)
        aliasKeyInput.text = ""
        aliasTargetInput.text = ""
    }

    function removeAlias(key: string): void {
        const next = Object.assign({}, SettingsService.launcherAliases ?? ({}))
        if (!Object.prototype.hasOwnProperty.call(next, key))
            return
        delete next[key]
        SettingsService.set("launcherAliases", next)
    }

    // Letters, digits and spaces start an application search, so none of them
    // can be a sigil, and neither can one another mode already uses.
    function accepts(mode: string, sigil: string): bool {
        if (sigil.length !== 1 || /[A-Za-z0-9 ]/.test(sigil))
            return false
        return !LauncherService.modes.some(other =>
            other.id !== mode && other.prefix === sigil)
    }

    // ── RESULTS ─────────────────────────────────────────────────────────────

    SettingGroup {
        visible: root.tab === "results"
        title: Tr.t("The list")
        note: Tr.t("What the launcher lists with nothing typed, and how tall it gets.")
        hint: Tr.t("By use ranks applications by launches, with older launches counting for less; those kept on the dock come first until something else is used more. As tall as the answer sizes the island to the results, up to the limit above; off, the box is fixed and the list scrolls.")

        SettingRow {
            label: Tr.t("Order")

            SegmentedControl {
                options: [
                    { id: "recent", label: Tr.t("By use") },
                    { id: "alphabetical", label: Tr.t("Alphabetical") }
                ]
                current: SettingsService.launcherOrder
                onSelected: id => SettingsService.set("launcherOrder", id)
            }
        }

        SettingRow {
            label: Tr.t("Compact command palette")
            reading: SettingsService.launcherCompact
                ? Tr.t("Minimal field and one-line results")
                : Tr.t("Classic launcher chrome")

            ToggleSwitch {
                checked: SettingsService.launcherCompact
                onToggled: checked => SettingsService.set("launcherCompact", checked)
            }
        }

        SettingRow {
            label: Tr.t("App view")
            reading: SettingsService.launcherLayout === "grid"
                ? Tr.t("Four-column icon grid")
                : (SettingsService.launcherCompact
                    ? Tr.t("One-line app list") : Tr.t("Detailed list with subtitles"))

            SegmentedControl {
                options: [
                    { id: "list", label: Tr.t("List"), icon: "󰍜" },
                    { id: "grid", label: Tr.t("Grid"), icon: "󰀻" }
                ]
                labelled: true
                iconSize: 13
                current: SettingsService.launcherLayout
                onSelected: id => SettingsService.set("launcherLayout", id)
            }
        }

        SettingRow {
            label: Tr.t("Live preview pane")
            reading: SettingsService.launcherPreview
                ? Tr.t("Split-pane inspector beside results (Ctrl+P)")
                : Tr.t("Compact single-pane launcher")

            ToggleSwitch {
                checked: SettingsService.launcherPreview
                onToggled: checked => SettingsService.set("launcherPreview", checked)
            }
        }

        SettingRow {
            label: Tr.t("Show niche modes in strip")
            reading: SettingsService.launcherAllModes
                ? Tr.t("Pass, Windows, Timer and Emoji always shown")
                : Tr.t("Tucked under More (sigils still work)")

            ToggleSwitch {
                checked: SettingsService.launcherAllModes
                onToggled: checked => SettingsService.set("launcherAllModes", checked)
            }
        }

        SettingRow {
            label: Tr.t("Launch feedback")
            reading: SettingsService.launcherFeedback
                ? Tr.t("Show Starting… on the island when an app opens")
                : Tr.t("Launch silently")

            ToggleSwitch {
                checked: SettingsService.launcherFeedback
                onToggled: checked => SettingsService.set("launcherFeedback", checked)
            }
        }

        SettingRow {
            label: Tr.t("Tap Super")
            reading: SettingsService.superTapLauncher
                ? Tr.t("Super pressed and let go alone opens the launcher")
                : Tr.t("Super alone does nothing")

            ToggleSwitch {
                checked: SettingsService.superTapLauncher
                onToggled: checked => SettingsService.set("superTapLauncher", checked)
            }
        }

        SettingSlider {
            label: Tr.t("Results shown")
            value: SettingsService.launcherResults
            from: 4
            to: 14
            reading: `${SettingsService.launcherResults} ${Tr.t("rows")}`
            onMoved: value => SettingsService.set("launcherResults", Math.round(value))
        }

        SettingRow {
            label: Tr.t("As tall as the answer")
            reading: SettingsService.launcherFits
                ? Tr.t("Only as tall as it needs") : Tr.t("A fixed box")

            ToggleSwitch {
                checked: SettingsService.launcherFits
                onToggled: checked => SettingsService.set("launcherFits", checked)
            }
        }

        // Skeleton preview of the list at the chosen length.
        SettingBlock {
            Behavior on implicitHeight {
                NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 250
                implicitHeight: rows.implicitHeight + 20
                radius: Theme.radiusMedium
                color: Theme.island
                border.color: Theme.islandBorder
                border.width: 1

                ColumnLayout {
                    id: rows

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 3
                        spacing: 8

                        Text {
                            text: "󰍉"
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }

                        Rectangle {
                            Layout.preferredWidth: 52
                            Layout.preferredHeight: 4
                            radius: 2
                            color: Theme.textMuted
                            opacity: 0.5
                        }

                        Item { Layout.fillWidth: true }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.hairline
                    }

                    Repeater {
                        model: SettingsService.launcherResults

                        Rectangle {
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: 18
                            radius: Theme.radiusSmall - 2
                            color: index === 0 ? Theme.islandSurfaceHover : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 9
                                    Layout.preferredHeight: 9
                                    radius: 3
                                    color: Theme.islandSurfaceHover
                                    border.color: Theme.islandBorder
                                    border.width: 1
                                }

                                // Varied widths, so the skeleton reads as
                                // names rather than stripes.
                                Rectangle {
                                    Layout.preferredWidth: 48 + (index * 37) % 76
                                    Layout.preferredHeight: 4
                                    radius: 2
                                    color: Theme.textMuted
                                    opacity: index === 0 ? 0.8 : 0.4
                                }

                                Item { Layout.fillWidth: true }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── FALLBACKS ───────────────────────────────────────────────────────────

    SettingGroup {
        visible: root.tab === "results"
        title: Tr.t("Fallbacks")
        note: Tr.t("Rows under the applications that act on the text as typed.")
        hint: Tr.t("Open an address, search the web, run the text as a command, or run it in a terminal that stays open. Only in the plain-text mode; a command runs as soon as its row is chosen.")

        SettingField {
            label: Tr.t("Web search address")
            reading: Tr.t("The text is added at the end, encoded")
            placeholder: LauncherService.defaultSearchUrl
            value: SettingsService.launcherSearchUrl
            onEdited: value => SettingsService.set("launcherSearchUrl", value.trim())
        }
    }

    // ── APP ALIASES ─────────────────────────────────────────────────────────

    SettingGroup {
        visible: root.tab === "results"
        title: Tr.t("App aliases")
        note: Tr.t("Short keywords that jump straight to an app or command at the top of search.")
        hint: Tr.t("Map a short alias like ff to a desktop id, app name (firefox), or shell command. Exact matches appear first, followed by prefix matches.")

        SettingBlock {
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 110
                    Layout.preferredHeight: 30
                    radius: Theme.radiusSmall
                    color: Theme.island
                    border.color: aliasKeyInput.activeFocus
                        ? Theme.accent : Theme.borderIn(QsWindow.window)
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    TextInput {
                        id: aliasKeyInput
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 9
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.text
                        selectByMouse: true
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true
                        onAccepted: root.addAlias()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: aliasKeyInput.text === ""
                            text: Tr.t("ff")
                            font: aliasKeyInput.font
                            color: Theme.textMuted
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: Theme.radiusSmall
                    color: Theme.island
                    border.color: aliasTargetInput.activeFocus
                        ? Theme.accent : Theme.borderIn(QsWindow.window)
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    TextInput {
                        id: aliasTargetInput
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 9
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.text
                        selectByMouse: true
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true
                        onAccepted: root.addAlias()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: aliasTargetInput.text === ""
                            text: Tr.t("App name, desktop id, or command")
                            font: aliasTargetInput.font
                            color: Theme.textMuted
                        }
                    }
                }

                PillButton {
                    text: Tr.t("Add")
                    icon: "󰐕"
                    active: true
                    implicitHeight: 30
                    enabled: aliasKeyInput.text.trim() !== ""
                        && aliasTargetInput.text.trim() !== ""
                    onClicked: root.addAlias()
                }
            }
        }

        SettingRow {
            visible: root.aliasEntries.length === 0
            label: Tr.t("No aliases yet")
            reading: Tr.t("Add an alias above to pin quick shortcuts")
        }

        Repeater {
            model: root.aliasEntries

            SettingRow {
                id: aliasRow

                required property var modelData

                label: aliasRow.modelData.key
                reading: `→ ${aliasRow.modelData.target}`

                PillButton {
                    text: Tr.t("Remove")
                    icon: "󰅖"
                    implicitHeight: 26
                    onClicked: root.removeAlias(aliasRow.modelData.key)
                }
            }
        }
    }

    // ── CUSTOM PROVIDERS ────────────────────────────────────────────────────

    SettingGroup {
        visible: root.tab === "results"
        title: Tr.t("Custom providers")
        note: Tr.t("Add your own bookmarks, actions, or script items to launcher search.")
        hint: Tr.t("Drop *.json files or executable *.sh/*.py scripts (supporting --list) into the providers folder, then press Reload.")

        SettingRow {
            label: Tr.t("Providers folder")
            reading: LauncherService.providersDirectory || "~/.config/yedotfileos/providers"

            RowLayout {
                spacing: 8

                PillButton {
                    text: Tr.t("Create sample")
                    icon: "󰃀"
                    implicitHeight: 28
                    onClicked: LauncherService.createSampleProvider()
                }

                PillButton {
                    text: Tr.t("Reload")
                    icon: "󰑐"
                    implicitHeight: 28
                    onClicked: LauncherService.refreshProviders()
                }
            }
        }

        SettingRow {
            label: Tr.t("Loaded providers")
            reading: Tr.t("%1 providers · %2 items")
                .arg(LauncherService.providers.length)
                .arg(LauncherService.providerItems.length)
        }

        Repeater {
            model: LauncherService.providers

            SettingRow {
                id: providerRow

                required property var modelData

                label: String(providerRow.modelData.name || providerRow.modelData.id)
                reading: Tr.t("%1 · %2 items")
                    .arg(String(providerRow.modelData.kind || "json").toUpperCase())
                    .arg(providerRow.modelData.count ?? 0)
            }
        }
    }

    // ── SIGILS ──────────────────────────────────────────────────────────────
    //
    // Each sigil is edited in place, at the end of its mode's row.

    SettingGroup {
        visible: root.tab === "sigils"
        title: Tr.t("Sigils")
        note: Tr.t("Plain text searches applications, and a sigil in front switches mode. Click one to change it.")

        Repeater {
            model: LauncherService.modes

            SettingRow {
                id: mode

                required property var modelData
                readonly property bool fixed: mode.modelData.id === "apps"

                label: Tr.t(mode.modelData.label)
                reading: Tr.t(mode.modelData.hint)

                Rectangle {
                    implicitWidth: 34
                    implicitHeight: 28
                    radius: Theme.radiusSmall
                    color: Theme.island
                    border.color: sigil.activeFocus ? Theme.accent : Theme.islandBorder
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    Text {
                        anchors.centerIn: parent
                        visible: mode.fixed
                        text: "abc"
                        font.family: Theme.fontMono
                        font.pixelSize: 8
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }

                    TextInput {
                        id: sigil

                        anchors.fill: parent
                        visible: !mode.fixed
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        maximumLength: 1
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: Theme.accent
                        selectByMouse: true

                        text: mode.modelData.prefix
                        onTextEdited: {
                            if (root.accepts(mode.modelData.id, sigil.text))
                                SettingsService.setLauncherPrefix(
                                    mode.modelData.id, sigil.text)
                        }
                        // Revert to the stored value, so a rejected
                        // character does not look accepted.
                        onEditingFinished:
                            sigil.text = Qt.binding(() => mode.modelData.prefix)
                    }
                }
            }
        }
    }

    // ── CLIPBOARD ───────────────────────────────────────────────────────────
    //
    // The clipboard history is a launcher mode, so its settings live here.

    SettingGroup {
        visible: root.tab === "clipboard"
        title: Tr.t("Clipboard history")
        note: Tr.t("Everything copied, searchable from the launcher.")
        hint: Tr.t("Copies from password managers are never stored, and turning the history off stops the watcher entirely. Emptying on lock is off by default, since the lock already protects the session.")

        SettingRow {
            label: Tr.t("Keep a history")
            reading: SettingsService.clipboardHistory
                ? Tr.t("Watching") : Tr.t("Nothing kept")

            ToggleSwitch {
                checked: SettingsService.clipboardHistory
                onToggled: checked => SettingsService.set("clipboardHistory", checked)
            }
        }

        // Locked rather than hidden while the history is off.
        SettingSlider {
            label: Tr.t("Entries kept")
            value: SettingsService.clipboardKeep
            from: 20
            to: 500
            locked: !SettingsService.clipboardHistory
            reason: Tr.t("No history is being kept")
            onMoved: value => SettingsService.set("clipboardKeep", Math.round(value))
        }

        SettingRow {
            label: Tr.t("Keep images")
            reading: SettingsService.clipboardImages
                ? Tr.t("Pictures as well as text") : Tr.t("Text only")
            locked: !SettingsService.clipboardHistory
            reason: Tr.t("No history is being kept")

            ToggleSwitch {
                checked: SettingsService.clipboardImages
                onToggled: checked => SettingsService.set("clipboardImages", checked)
            }
        }

        SettingRow {
            label: Tr.t("Empty it on lock")
            reading: SettingsService.clipboardWipeOnLock
                ? Tr.t("Thrown away on lock") : Tr.t("Kept across a lock")
            locked: !SettingsService.clipboardHistory
            reason: Tr.t("No history is being kept")

            ToggleSwitch {
                checked: SettingsService.clipboardWipeOnLock
                onToggled: checked => SettingsService.set("clipboardWipeOnLock", checked)
            }
        }

        SettingRow {
            label: Tr.t("Stored entries")
            reading: Tr.t("%1 stored · %2 pinned · Password managers auto-ignored")
                .arg(ClipboardService.count)
                .arg(ClipboardService.pinnedCount)

            Rectangle {
                implicitWidth: guardRow.implicitWidth + 14
                implicitHeight: 24
                radius: Theme.radiusPill
                color: Qt.alpha(Theme.indicatorGood, 0.14)
                border.color: Qt.alpha(Theme.indicatorGood, 0.4)
                border.width: 1

                Row {
                    id: guardRow
                    anchors.centerIn: parent
                    spacing: 5

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: Theme.indicatorGood
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Tr.t("Guard active")
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                        font.weight: Font.DemiBold
                        color: Theme.indicatorGood
                    }
                }
            }
        }
    }
}
