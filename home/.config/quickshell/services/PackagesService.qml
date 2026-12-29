// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   P A C K A G E S   S E R V I C E                                        │
// │   installed, pending, and found · pacman and the AUR, read here          │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Backs the packages panel. Everything here is read-only (`packages.py` for
// installed packages and search).
// Install and Remove run in a terminal so the prompts, the password and the
// output stay visible; the list refreshes when it closes.
Singleton {
    id: root

    // ── PANEL ───────────────────────────────────────────────────────────────
    //
    // Declared sizes: the field, the rows and the footer.
    readonly property int panelWidth: 820
    readonly property int panelHeight: 560
    readonly property int fieldHeight: 36
    readonly property int rowHeight: 46
    readonly property int footerHeight: 30

    // The view persists between openings; the query does not, so a stale
    // filter never hides rows.
    property string view: "find"
    property string query: ""

    // "mine" (explicitly installed, `pacman -Qe`), "all" or "aur".
    property string installedFilter: "mine"

    readonly property var views: [
        { id: "installed", label: "Installed" },
        { id: "updates",   label: "Updates" },
        { id: "find",      label: "Find" }
    ]

    function step(delta: int): void {
        const ids = root.views.map(entry => entry.id)
        root.view = ids[(ids.indexOf(root.view) + delta + ids.length) % ids.length]
    }

    // ── INSTALLED ───────────────────────────────────────────────────────────

    property bool loaded: false
    property bool loading: false
    property var installed: []
    property string manager: ""
    property string helper: ""
    readonly property bool isDnf: root.manager === "dnf"

    readonly property int mineCount: root.installed.filter(row => row.explicit).length
    readonly property int aurCount: root.installed.filter(row => row.aur).length

    function load(): void {
        if (root.loading)
            return
        root.loading = true
        root.installedProcess.running = true
    }

    readonly property Process installedProcess: Process {
        command: [Quickshell.shellPath("scripts/packages.py"), "installed"]
        onExited: root.loading = false
        stdout: StdioCollector {
            onStreamFinished: {
                let report = null
                try {
                    report = JSON.parse(text)
                } catch (error) {
                    console.warn("Cannot parse the installed packages:", error)
                    return
                }
                if (report.available !== true)
                    return
                root.installed = report.packages ?? []
                root.manager = report.manager ?? root.manager
                root.helper = report.helper ?? ""
                root.loaded = true
            }
        }
    }

    // ── UPDATES ─────────────────────────────────────────────────────────────

    property var updates: []
    property bool updatesLoaded: false
    property bool checkingUpdates: false

    function checkUpdates(): void {
        if (root.checkingUpdates)
            return
        root.checkingUpdates = true
        root.updatesProcess.running = true
    }

    readonly property Process updatesProcess: Process {
        command: [Quickshell.shellPath("scripts/packages.py"), "updates"]
        onExited: root.checkingUpdates = false
        stdout: StdioCollector {
            onStreamFinished: {
                let report = null
                try {
                    report = JSON.parse(text)
                } catch (error) {
                    console.warn("Cannot parse package updates:", error)
                    return
                }
                if (report.manager)
                    root.manager = report.manager
                if (report.helper !== undefined)
                    root.helper = report.helper
                root.updates = report.updates ?? []
                root.updatesLoaded = true
            }
        }
    }

    function updateAll(): void {
        if (root.isDnf)
            root.open(["sudo", "dnf", "upgrade"])
        else if (root.helper !== "")
            root.open([root.helper, "-Syu"])
        else
            root.open(["sudo", "pacman", "-Syu"])
    }

    // ── SEARCH ──────────────────────────────────────────────────────────────
    //
    // Debounced 250 ms: each search is a pacman query plus an AUR request.

    property var found: []
    property string foundTerm: ""
    property int foundRepos: 0
    property int foundAur: 0
    // "ok", "prefix" (the AUR matched too much and answered the names that
    // start with it), "offline", or "short" (under two letters).
    property string foundNote: ""
    property bool searching: false

    readonly property string term: root.query.trim().toLowerCase()

    onQueryChanged: {
        if (root.view === "find")
            root.debounce.restart()
    }

    onViewChanged: {
        if (root.view === "find" && root.term !== root.foundTerm)
            root.debounce.restart()
        else if (root.view === "updates" && !root.updatesLoaded)
            root.checkUpdates()
    }

    readonly property Timer debounce: Timer {
        interval: 250
        onTriggered: root.search()
    }

    function search(): void {
        if (root.term.length < 2) {
            root.found = []
            root.foundTerm = root.term
            root.foundNote = root.term === "" ? "" : "short"
            return
        }
        // Replaces any search in flight; late answers for an old term are
        // dropped in the collector.
        root.searching = true
        root.searchProcess.running = false
        root.searchProcess.command = [Quickshell.shellPath("scripts/packages.py"),
                                      "search", root.term]
        root.searchProcess.running = true
    }

    readonly property Process searchProcess: Process {
        onExited: root.searching = false
        stdout: StdioCollector {
            onStreamFinished: {
                let report = null
                try {
                    report = JSON.parse(text)
                } catch (error) {
                    console.warn("Cannot parse the package search:", error)
                    return
                }
                if (report.term !== root.term)
                    return
                root.found = report.results ?? []
                root.foundTerm = report.term
                root.foundRepos = report.repos ?? 0
                root.foundAur = report.aurCount ?? 0
                root.foundNote = report.aur ?? ""
            }
        }
    }

    // ── ROWS ────────────────────────────────────────────────────────────────
    //
    // One shape for all three lists, so the panel draws one row:
    //   { name, version, description, source, installed, from, to, size,
    //     votes, outOfDate }
    // with only the fields that list has.

    function matches(row: var): bool {
        return root.term === "" || row.name.toLowerCase().includes(root.term)
    }

    readonly property var rows: {
        if (root.view === "installed") {
            // A query searches every installed package, ignoring the filter.
            const pool = root.term !== "" ? root.installed
                : root.installed.filter(row => root.installedFilter === "all"
                    || (root.installedFilter === "aur" ? row.aur : row.explicit))
            return pool.filter(row => root.matches(row)).map(row => Object.assign(
                { source: row.aur ? "aur" : "", installed: true }, row))
        }
        if (root.view === "updates")
            return root.updates.filter(row => root.matches(row))
        return root.term === root.foundTerm ? root.found : []
    }

    // ── ACTIONS ─────────────────────────────────────────────────────────────

    // A terminal is open on something this service asked for.
    readonly property bool busy: root.terminal.running

    function install(row: var): void {
        if (!row)
            return
        if (root.isDnf)
            root.open(["sudo", "dnf", "install", row.name])
        else if (root.helper !== "")
            root.open([root.helper, "-S", row.name])
        else if (row.source !== "aur")
            root.open(["sudo", "pacman", "-S", row.name])
    }

    // -Rns on Arch removes orphaned dependencies and .pacsave files; dnf
    // handles dependency cleanup automatically.
    function remove(row: var): void {
        if (!row)
            return
        root.open(root.isDnf
            ? ["sudo", "dnf", "remove", row.name]
            : ["sudo", "pacman", "-Rns", row.name])
    }

    // AUR packages need a helper.
    function installable(row: var): bool {
        return !!row && !row.installed && (row.source !== "aur" || root.helper !== "")
    }

    // The command is passed as arguments, never interpolated into the
    // script. The --class matches a floating window rule, and the script
    // keeps the window open with the exit status until Enter.
    readonly property string holdScript: "\"$@\"; status=$?; printf '\\n'; "
        + "if [ $status -eq 0 ]; then printf '  Done. '; "
        + "else printf '  Stopped, with status %s. ' \"$status\"; fi; "
        + "printf 'Enter closes this window.'; read -r _"

    function open(command: var): void {
        if (root.terminal.running)
            return
        root.terminal.command = ["kitty", "--class", "yedotfileos-packages",
                                 "--title", command.join(" "),
                                 "sh", "-c", root.holdScript, "sh"].concat(command)
        root.terminal.running = true
    }

    readonly property Process terminal: Process {
        onExited: {
            root.load()
            if (root.updatesLoaded)
                root.checkUpdates()
            if (root.foundTerm !== "")
                root.search()
        }
    }
}
