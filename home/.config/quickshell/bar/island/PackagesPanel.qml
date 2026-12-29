// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   P A C K A G E S   P A N E L                                            │
// │   package browser · installed and search                                 │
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

// Two lists under one field: installed, and what the repositories offer,
// switched on the right of the field or with Tab. The field filters the first
// and searches the second. Laid out like the launcher, plus a status line at
// the bottom.
//
// Install and Remove run in a terminal (`PackagesService.open`); nothing here
// changes the system directly.
ColumnLayout {
    id: root

    signal closed()

    spacing: 10

    readonly property string view: PackagesService.view
    readonly property var rows: PackagesService.rows

    Component.onCompleted: {
        field.forceActiveFocus()
        PackagesService.load()
        if (PackagesService.view === "updates" && !PackagesService.updatesLoaded)
            PackagesService.checkUpdates()
    }

    Component.onDestruction: {
        PackagesService.query = ""
    }

    function move(delta: int): void {
        const count = root.rows.length
        if (count === 0)
            return
        list.currentIndex = (list.currentIndex + delta + count) % count
        list.positionViewAtIndex(list.currentIndex, ListView.Contain)
    }

    // The terminal takes the keyboard, so the island closes.
    function act(action: var): void {
        action()
        root.closed()
    }

    // Enter installs from Find and does nothing elsewhere. Removing takes a
    // click on the row's button, and updates are applied all at once from the
    // status line.
    function activateSelected(): void {
        const row = root.rows[list.currentIndex]
        if (root.view === "find" && PackagesService.installable(row))
            root.act(() => PackagesService.install(row))
    }

    readonly property var viewIcons: ({ installed: "󰏗", updates: "󰚰", find: "󰍉" })

    // ── FIELD ───────────────────────────────────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: PackagesService.fieldHeight
        spacing: 12

        Text {
            text: root.viewIcons[root.view] ?? "󰍉"
            font.family: Theme.fontMono
            font.pixelSize: 17
            color: Theme.accent
        }

        TextInput {
            id: field

            Layout.fillWidth: true
            text: PackagesService.query
            font.family: Theme.fontFamily
            font.pixelSize: 16
            color: Theme.text
            clip: true
            selectByMouse: true
            selectionColor: Theme.accent
            selectedTextColor: Theme.accentText

            onTextEdited: PackagesService.query = text
            Keys.onReturnPressed: root.activateSelected()
            Keys.onEnterPressed: root.activateSelected()
            Keys.onUpPressed: root.move(-1)
            Keys.onDownPressed: root.move(1)
            Keys.onTabPressed: PackagesService.step(1)
            Keys.onBacktabPressed: PackagesService.step(-1)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: field.text === ""
                text: Tr.t(root.view === "find" ? "Find a package…"
                    : (root.view === "updates" ? "Filter available updates…" : "Filter what is installed…"))
                color: Theme.textMuted
                font: field.font
            }
        }

        SegmentedControl {
            Layout.alignment: Qt.AlignVCenter
            current: root.view
            options: PackagesService.views.map(entry => ({
                id: entry.id,
                label: entry.id === "updates" && PackagesService.updates.length > 0
                    ? `${Tr.t(entry.label)} · ${PackagesService.updates.length}`
                    : Tr.t(entry.label)
            }))
            onSelected: id => {
                PackagesService.view = id
                field.forceActiveFocus()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.borderIn(QsWindow.window)
    }

    // ── ROWS ────────────────────────────────────────────────────────────────

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        // Explicit empty state.
        Text {
            anchors.centerIn: parent
            width: parent.width - 80
            visible: root.rows.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: {
                const term = PackagesService.term
                if (root.view === "installed")
                    return Tr.t(!PackagesService.loaded ? "Reading the database…" : "Nothing installed is called that.")
                if (root.view === "updates") {
                    if (PackagesService.checkingUpdates)
                        return Tr.t("Checking for updates…")
                    if (!PackagesService.updatesLoaded)
                        return Tr.t("Click Check to look for updates.")
                    return PackagesService.term !== ""
                        ? Tr.t("No matching updates.")
                        : Tr.t("Everything is up to date.")
                }
                if (term === "")
                    return Tr.t(PackagesService.isDnf
                        ? "Type a name to search the repositories."
                        : "Type a name — the repositories and the AUR both answer.")
                if (term.length < 2)
                    return Tr.t("Two letters at least.")
                if (PackagesService.searching || term !== PackagesService.foundTerm)
                    return Tr.t("Searching…")
                return Tr.t("Nothing is called that.")
            }
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeRegular
            color: Theme.textMuted
        }

        ListView {
            id: list

            anchors.fill: parent
            clip: true
            spacing: 2
            model: ScriptModel {
                values: root.rows

                // Back to the top once the rows have landed, not when the list
                // changes: a row inserted above the selection would shift it.
                onValuesChanged: {
                    list.currentIndex = 0
                    list.positionViewAtBeginning()
                }
            }
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: 0

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index

                readonly property bool selected: ListView.view.currentIndex === row.index
                readonly property bool aur: row.modelData.source === "aur"
                readonly property bool update: root.view === "updates"
                readonly property bool isInstalled: row.modelData.installed === true
                readonly property bool hovered: rowHover.hovered

                width: ListView.view.width
                height: PackagesService.rowHeight
                radius: Theme.radiusSmall
                color: row.selected ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                HoverHandler { id: rowHover }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    // On movement, not hover, so a row appearing under a
                    // resting pointer does not take the selection.
                    onPositionChanged: row.ListView.view.currentIndex = row.index
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 12

                    // The row's kind in a disc: pending, installed or
                    // available, with AUR packages in the accent.
                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: width / 2
                        color: Theme.surfaceHoverIn(QsWindow.window)

                        Text {
                            anchors.centerIn: parent
                            text: row.update ? "󰚰"
                                : (root.view === "find" && row.isInstalled ? "󰄬" : "󰏗")
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: row.update || row.aur
                                || (root.view === "find" && row.isInstalled)
                                ? Theme.accent : Theme.textMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.maximumWidth: 380
                                text: row.modelData.name
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeRegular
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }

                            Text {
                                visible: !row.update && (row.modelData.version ?? "") !== ""
                                text: row.modelData.version ?? ""
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeLabel
                                color: Theme.textMuted
                            }

                            // The source, when known: the repository a search
                            // found it in, or the AUR, which is worth checking
                            // before installing.
                            Text {
                                readonly property string label: row.aur ? "AUR"
                                    : (root.view === "find" ? row.modelData.source : "")
                                visible: label !== ""
                                text: label
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.4
                                color: row.aur ? Theme.accent : Theme.textMuted
                            }

                            Text {
                                visible: row.modelData.outOfDate === true
                                text: Tr.t("out of date")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                color: Theme.indicatorWarn
                            }

                            Item { Layout.fillWidth: true }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: row.modelData.description ?? ""
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }
                    }

                    // Right-hand end of the row.

                    // An update says what it was and what it will be.
                    RowLayout {
                        visible: row.update
                        spacing: 6

                        Text {
                            text: row.modelData.from ?? ""
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.textMuted
                        }

                        Text {
                            text: "→"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textMuted
                        }

                        Text {
                            text: row.modelData.to ?? ""
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.text
                        }
                    }

                    // Installed size, or an AUR package's popularity.
                    Text {
                        visible: !row.update && !action.visible && text !== ""
                        // Meta packages have no size, and "0.00 B" would look
                        // like an error.
                        text: root.view === "installed"
                            ? ((row.modelData.size ?? "").startsWith("0.00") ? "" : (row.modelData.size ?? ""))
                            : (row.aur ? Tr.t("%1 votes").arg(row.modelData.votes ?? 0) : "")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                    }

                    Text {
                        visible: root.view === "find" && row.isInstalled && !action.visible
                        text: Tr.t("Installed")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.accent
                    }

                    // The row's single action. Install shows on the selected
                    // row, since Enter triggers it; Remove only on hover,
                    // since only a click does.
                    PillButton {
                        id: action
                        visible: !row.update && (row.isInstalled
                            ? row.hovered
                            : row.selected && PackagesService.installable(row.modelData))
                        text: Tr.t(row.isInstalled ? "Remove" : "Install")
                        icon: row.isInstalled ? "󰆴" : "󰇚"
                        active: !row.isInstalled
                        enabled: !PackagesService.busy
                        implicitHeight: 26
                        onClicked: root.act(row.isInstalled
                            ? () => PackagesService.remove(row.modelData)
                            : () => PackagesService.install(row.modelData))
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

    // ── STATUS LINE ─────────────────────────────────────────────────────────
    //
    // Where the list came from, and actions on the whole list.

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: PackagesService.footerHeight
        spacing: 10

        SegmentedControl {
            visible: root.view === "installed"
            current: PackagesService.installedFilter
            enabled: PackagesService.term === ""
            options: PackagesService.isDnf ? [
                { id: "mine", label: `${Tr.t("By you")} · ${PackagesService.mineCount}` },
                { id: "all",  label: `${Tr.t("All")} · ${PackagesService.installed.length}` }
            ] : [
                { id: "mine", label: `${Tr.t("By you")} · ${PackagesService.mineCount}` },
                { id: "all",  label: `${Tr.t("All")} · ${PackagesService.installed.length}` },
                { id: "aur",  label: `AUR · ${PackagesService.aurCount}` }
            ]
            onSelected: id => {
                PackagesService.installedFilter = id
                field.forceActiveFocus()
            }
        }

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: {
                if (root.view === "installed")
                    return PackagesService.term !== ""
                        ? Tr.t("%1 of %2").arg(root.rows.length).arg(PackagesService.installed.length) : ""
                if (root.view === "updates") {
                    if (PackagesService.checkingUpdates)
                        return Tr.t("Checking for updates…")
                    if (!PackagesService.updatesLoaded)
                        return Tr.t("Not checked yet")
                    return PackagesService.updates.length > 0
                        ? Tr.t("%1 update(s) available").arg(PackagesService.updates.length)
                        : Tr.t("System is up to date")
                }
                if (PackagesService.foundTerm === "" || PackagesService.foundNote === "short")
                    return PackagesService.isDnf
                        ? Tr.t("Installed with dnf, in a terminal")
                        : (PackagesService.helper !== ""
                            ? Tr.t("Installed with %1, in a terminal").arg(PackagesService.helper)
                            : Tr.t("No AUR helper — the repositories only"))
                const parts = [Tr.t("%1 in the repositories").arg(PackagesService.foundRepos)]
                if (!PackagesService.isDnf) {
                    if (PackagesService.foundNote === "offline")
                        parts.push(Tr.t("the AUR did not answer"))
                    else if (PackagesService.foundNote === "prefix")
                        parts.push(Tr.t("the first %1 in the AUR that start with it").arg(PackagesService.foundAur))
                    else
                        parts.push(Tr.t("%1 in the AUR").arg(PackagesService.foundAur))
                }
                return parts.join(" · ")
            }
            horizontalAlignment: root.view === "installed" ? Text.AlignRight : Text.AlignLeft
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
        }

        PillButton {
            visible: root.view === "updates"
            text: Tr.t(PackagesService.checkingUpdates ? "Checking…" : "Check")
            icon: "󰑓"
            enabled: !PackagesService.checkingUpdates
            implicitHeight: 26
            onClicked: PackagesService.checkUpdates()
        }

        PillButton {
            visible: root.view === "updates"
            text: Tr.t("Update all")
            icon: "󰚰"
            active: true
            enabled: PackagesService.updates.length > 0 && !PackagesService.busy
            implicitHeight: 26
            onClicked: root.act(() => PackagesService.updateAll())
        }
    }
}
