// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   I C O N   S E R V I C E                                                │
// │   icon themes · glyph packs, per-slot overrides and app icon overrides   │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Resolves application icons (from the chosen icon pack, per-app overrides,
// or Quickshell's default theme) and shell glyphs (from the chosen glyph pack
// or per-slot overrides). Intentionally does not import `Theme` so `Theme`
// can delegate `appIcon()` here without a singleton cycle.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/icons.py")

    readonly property var appIconAliases: ({
        "vesktop": "Vesktop",
        "org.gnome.Nautilus": "yedotfileos-files",
        "thunar": "yedotfileos-files",
        "org.xfce.thunar": "yedotfileos-files"
    })

    property var themes: []
    property var themeIndex: ({})
    property bool loadingThemes: false
    property bool indexing: false
    property int revision: 0

    // Tracks the last theme pushed externally so startup doesn't overwrite
    // GTK/gsettings until the user actually changes `iconTheme`.
    property string appliedTheme: ""
    property bool themeInitialized: false

    // ── GLYPH PACKS ─────────────────────────────────────────────────────────

    readonly property var packMaps: ({
        nerd: {
            "mode.apps": "󰀻", "mode.calculate": "󰃬", "mode.clipboard": "󰅍",
            "mode.pass": "󰌋", "mode.files": "󰈞", "mode.windows": "󰖯",
            "mode.timer": "󰔟", "mode.emoji": "󰇲", "mode.desk": "󰍜",

            "mod.network": "󰖩", "mod.network.wired": "󰌗",
            "mod.network.wifi": "󰤨", "mod.network.off": "󰤮",
            "mod.network.searching": "󰤯", "mod.bluetooth": "󰂯", "mod.volume": "󰕾",
            "mod.brightness": "󰃠", "mod.battery": "󰁹", "mod.notifications": "󰂚",
            "mod.media": "󰎇", "mod.timer": "󰔛", "mod.weather": "󰖐",
            "mod.stats": "󰍛", "mod.calendar": "󰃭", "mod.keyboard": "󰌌",
            "mod.netspeed": "󰓅", "mod.screentime": "󰔛", "mod.devices": "󰂯", "mod.servers": "󰒋",

            "door.controls": "󰨚", "door.settings": "󰒓", "door.launcher": "󰍉",
            "door.overview": "󰕰", "door.appearance": "󰏘", "door.stats": "󰕬",
            "door.notes": "󰎞", "door.board": "󰄲", "door.keys": "󰌌",
            "door.packages": "󰏗", "door.servers": "󰒋", "door.screentime": "󰔛",
            "door.session": "󰐥", "door.capture": "󰹑",

            "session.lock": "󰌾", "session.suspend": "󰤄", "session.logout": "󰗽",
            "session.reboot": "󰜉", "session.shutdown": "󰐥",

            "nav.home": "󰋜", "nav.bar": "󰧨", "nav.island": "󰌢", "nav.controls": "󰕰",
            "nav.launcher": "󰍉", "nav.dock": "󱂩",
            "nav.modules": "󰆧", "nav.appearance": "󰏘", "nav.icons": "󰀻", "nav.defaults": "󰣆",
            "nav.windows": "󰖯", "nav.scratchpads": "󰖲", "nav.monitors": "󰍹",
            "nav.input": "󰍽", "nav.keys": "󰌌", "nav.session": "󰌾",
            "nav.system": "󰍛"
        },
        minimal: {
            "mode.apps": "󰘔", "mode.calculate": "󰆦", "mode.clipboard": "󰆒",
            "mode.pass": "󰷖", "mode.files": "󰉋", "mode.windows": "󰖲",
            "mode.timer": "󰥔", "mode.emoji": "󰞅", "mode.desk": "󰅢",

            "mod.network": "󰤨", "mod.network.wired": "󰌘",
            "mod.network.wifi": "󰤨", "mod.network.off": "󰤮",
            "mod.network.searching": "󰤯", "mod.bluetooth": "󰂰", "mod.volume": "󰖀",
            "mod.brightness": "󰃟", "mod.battery": "󰂂", "mod.notifications": "󰂜",
            "mod.media": "󰝚", "mod.timer": "󰥔", "mod.weather": "󰖙",
            "mod.stats": "󰄨", "mod.calendar": "󰸗", "mod.keyboard": "󰌓",
            "mod.netspeed": "󰓅", "mod.screentime": "󰥔", "mod.devices": "󰋋", "mod.servers": "󰒋",

            "door.controls": "󰕰", "door.settings": "󰢻", "door.launcher": "󰍉",
            "door.overview": "󰕮", "door.appearance": "󰉼", "door.stats": "󰄨",
            "door.notes": "󰠮", "door.board": "󰱒", "door.keys": "󰌓",
            "door.packages": "󰏖", "door.servers": "󰒋", "door.screentime": "󰥔",
            "door.session": "󰐥", "door.capture": "󰄀",

            "session.lock": "󰍁", "session.suspend": "󰒲", "session.logout": "󰍃",
            "session.reboot": "󰑐", "session.shutdown": "󰐦",

            "nav.home": "󰋜", "nav.bar": "󰧪", "nav.island": "󰌢", "nav.controls": "󰨚",
            "nav.launcher": "󰍉", "nav.dock": "󰘔",
            "nav.modules": "󰆦", "nav.appearance": "󰉼", "nav.icons": "󰀻", "nav.defaults": "󰣆",
            "nav.windows": "󰖲", "nav.scratchpads": "󰕮", "nav.monitors": "󰍺",
            "nav.input": "󰍾", "nav.keys": "󰌓", "nav.session": "󰍁",
            "nav.system": "󰢻"
        },
        geometric: {
            "mode.apps": "◈", "mode.calculate": "∑", "mode.clipboard": "▣",
            "mode.pass": "◆", "mode.files": "◫", "mode.windows": "◰",
            "mode.timer": "◷", "mode.emoji": "◉", "mode.desk": "≡",

            "mod.network": "◎", "mod.network.wired": "⌁",
            "mod.network.wifi": "◉", "mod.network.off": "○",
            "mod.network.searching": "◌", "mod.bluetooth": "◈", "mod.volume": "◗",
            "mod.brightness": "◉", "mod.battery": "▮", "mod.notifications": "△",
            "mod.media": "▶", "mod.timer": "◷", "mod.weather": "◌",
            "mod.stats": "▦", "mod.calendar": "⊞", "mod.keyboard": "⌨",
            "mod.netspeed": "⇄", "mod.screentime": "◶", "mod.devices": "◇", "mod.servers": "⬢",

            "door.controls": "⊞", "door.settings": "⚙", "door.launcher": "⌕",
            "door.overview": "▦", "door.appearance": "◐", "door.stats": "▤",
            "door.notes": "◩", "door.board": "◫", "door.keys": "⌨",
            "door.packages": "⬡", "door.servers": "⬢", "door.screentime": "◷",
            "door.session": "⏻", "door.capture": "◎",

            "session.lock": "⬣", "session.suspend": "☾", "session.logout": "↗",
            "session.reboot": "↻", "session.shutdown": "⏻",

            "nav.home": "⌂", "nav.bar": "▬", "nav.island": "▭", "nav.controls": "⊞",
            "nav.launcher": "⌕", "nav.dock": "▁",
            "nav.modules": "⬡", "nav.appearance": "◐", "nav.icons": "◈", "nav.defaults": "◰",
            "nav.windows": "◰", "nav.scratchpads": "◫", "nav.monitors": "▭",
            "nav.input": "◇", "nav.keys": "⌨", "nav.session": "⬣",
            "nav.system": "⚙"
        },
        classic: {
            "mode.apps": "󰣆", "mode.calculate": "󰪚", "mode.clipboard": "󰅌",
            "mode.pass": "󰌆", "mode.files": "󰝰", "mode.windows": "󰖯",
            "mode.timer": "󱎫", "mode.emoji": "󰱨", "mode.desk": "󰍜",

            "mod.network": "󰤥", "mod.network.wired": "󰌘",
            "mod.network.wifi": "󰤨", "mod.network.off": "󰤮",
            "mod.network.searching": "󰤯", "mod.bluetooth": "󰂯", "mod.volume": "󰕾",
            "mod.brightness": "󰃞", "mod.battery": "󰁹", "mod.notifications": "󰂚",
            "mod.media": "󰋋", "mod.timer": "󱎫", "mod.weather": "󰖐",
            "mod.stats": "󰘚", "mod.calendar": "󰃭", "mod.keyboard": "󰌌",
            "mod.netspeed": "󰓅", "mod.screentime": "󱎫", "mod.devices": "󰂯", "mod.servers": "󰒋",

            "door.controls": "󰒓", "door.settings": "󰒓", "door.launcher": "󰣆",
            "door.overview": "󰕰", "door.appearance": "󰸉", "door.stats": "󰘚",
            "door.notes": "󰎚", "door.board": "󰄲", "door.keys": "󰌌",
            "door.packages": "󰏗", "door.servers": "󰒋", "door.screentime": "󱎫",
            "door.session": "󰐥", "door.capture": "󰹑",

            "session.lock": "󰌾", "session.suspend": "󰤄", "session.logout": "󰗽",
            "session.reboot": "󰜉", "session.shutdown": "󰐥",

            "nav.home": "󰋜", "nav.bar": "󰧨", "nav.island": "󰌢", "nav.controls": "󰕰",
            "nav.launcher": "󰣆", "nav.dock": "󱂩",
            "nav.modules": "󰆧", "nav.appearance": "󰸉", "nav.icons": "󰣆", "nav.defaults": "󰣆",
            "nav.windows": "󰖯", "nav.scratchpads": "󰖲", "nav.monitors": "󰍹",
            "nav.input": "󰍽", "nav.keys": "󰌌", "nav.session": "󰌾",
            "nav.system": "󰘚"
        },
        t3code: {
            "mode.apps": "", "mode.calculate": "", "mode.clipboard": "",
            "mode.pass": "", "mode.files": "", "mode.windows": "",
            "mode.timer": "", "mode.emoji": "", "mode.desk": "",

            "mod.network": "", "mod.network.wired": "⇄",
            "mod.network.wifi": "", "mod.network.off": "󰤮",
            "mod.network.searching": "󰤯", "mod.bluetooth": "󰂰", "mod.volume": "",
            "mod.brightness": "󰃟", "mod.battery": "󰂂", "mod.notifications": "",
            "mod.media": "", "mod.timer": "", "mod.weather": "",
            "mod.stats": "", "mod.calendar": "", "mod.keyboard": "󰌓",
            "mod.netspeed": "", "mod.screentime": "", "mod.devices": "", "mod.servers": "",

            "door.controls": "", "door.settings": "", "door.launcher": "",
            "door.overview": "", "door.appearance": "", "door.stats": "",
            "door.notes": "", "door.board": "", "door.keys": "",
            "door.packages": "", "door.servers": "", "door.screentime": "",
            "door.session": "󰐦", "door.capture": "",

            "session.lock": "", "session.suspend": "󰒲", "session.logout": "",
            "session.reboot": "", "session.shutdown": "󰐦",

            "nav.home": "", "nav.bar": "", "nav.island": "", "nav.controls": "",
            "nav.launcher": "", "nav.dock": "",
            "nav.modules": "", "nav.appearance": "", "nav.icons": "", "nav.defaults": "",
            "nav.windows": "", "nav.scratchpads": "", "nav.monitors": "",
            "nav.input": "󰍾", "nav.keys": "", "nav.session": "",
            "nav.system": ""
        }
    })

    readonly property var editableSlots: [
        { group: "Launcher",       id: "mode.apps",       label: "Apps",          fallback: "󰀻" },
        { group: "Launcher",       id: "mode.calculate",  label: "Calculate",     fallback: "󰃬" },
        { group: "Launcher",       id: "mode.clipboard",  label: "Clipboard",     fallback: "󰅍" },
        { group: "Launcher",       id: "mode.pass",       label: "Passwords",     fallback: "󰌋" },
        { group: "Launcher",       id: "mode.files",      label: "Files",         fallback: "󰈞" },
        { group: "Launcher",       id: "mode.windows",    label: "Windows",       fallback: "󰖯" },
        { group: "Launcher",       id: "mode.timer",      label: "Timer",         fallback: "󰔟" },
        { group: "Launcher",       id: "mode.emoji",      label: "Emoji",         fallback: "󰇲" },
        { group: "Launcher",       id: "mode.desk",       label: "Desk",          fallback: "󰍜" },

        { group: "Bar & Controls", id: "mod.network",       label: "Network",       fallback: "󰖩" },
        { group: "Bar & Controls", id: "mod.network.wired", label: "Wired network", fallback: "󰌗" },
        { group: "Bar & Controls", id: "mod.bluetooth",     label: "Bluetooth",     fallback: "󰂯" },
        { group: "Bar & Controls", id: "mod.volume",        label: "Volume",        fallback: "󰕾" },
        { group: "Bar & Controls", id: "mod.brightness",    label: "Brightness",    fallback: "󰃠" },
        { group: "Bar & Controls", id: "mod.battery",       label: "Battery",       fallback: "󰁹" },
        { group: "Bar & Controls", id: "mod.notifications", label: "Notifications", fallback: "󰂚" },
        { group: "Bar & Controls", id: "mod.media",         label: "Media",         fallback: "󰎇" },
        { group: "Bar & Controls", id: "mod.weather",       label: "Weather",       fallback: "󰖐" },
        { group: "Bar & Controls", id: "mod.stats",         label: "Stats",         fallback: "󰍛" },
        { group: "Bar & Controls", id: "mod.calendar",      label: "Calendar",      fallback: "󰃭" },
        { group: "Bar & Controls", id: "door.controls",     label: "Controls",      fallback: "󰨚" },
        { group: "Bar & Controls", id: "door.settings",     label: "Settings",      fallback: "󰒓" },
        { group: "Bar & Controls", id: "door.capture",      label: "Capture",       fallback: "󰹑" },
        { group: "Bar & Controls", id: "door.overview",     label: "Overview",      fallback: "󰕰" },
        { group: "Bar & Controls", id: "door.appearance",   label: "Appearance",    fallback: "󰏘" },
        { group: "Bar & Controls", id: "door.notes",        label: "Notes",         fallback: "󰎞" },
        { group: "Bar & Controls", id: "door.board",        label: "Task board",    fallback: "󰄲" },
        { group: "Bar & Controls", id: "door.packages",     label: "Packages",      fallback: "󰏗" },
        { group: "Bar & Controls", id: "door.servers",      label: "Servers",       fallback: "󰒋" },

        { group: "Session Menu",   id: "session.lock",      label: "Lock",          fallback: "󰌾" },
        { group: "Session Menu",   id: "session.suspend",   label: "Suspend",       fallback: "󰤄" },
        { group: "Session Menu",   id: "session.logout",    label: "Log out",       fallback: "󰗽" },
        { group: "Session Menu",   id: "session.reboot",    label: "Restart",       fallback: "󰜉" },
        { group: "Session Menu",   id: "session.shutdown",  label: "Shut down",     fallback: "󰐥" },

        { group: "Settings",       id: "nav.bar",           label: "Bar",           fallback: "󰧨" },
        { group: "Settings",       id: "nav.island",        label: "Island",        fallback: "󰌢" },
        { group: "Settings",       id: "nav.dock",          label: "Dock",          fallback: "󱂩" },
        { group: "Settings",       id: "nav.icons",         label: "Icons",         fallback: "󰀻" },
        { group: "Settings",       id: "nav.windows",       label: "Windows",       fallback: "󰖯" },
        { group: "Settings",       id: "nav.monitors",      label: "Displays",      fallback: "󰍹" },
        { group: "Settings",       id: "nav.keys",          label: "Keys",          fallback: "󰌌" },
        { group: "Settings",       id: "nav.system",        label: "System",        fallback: "󰍛" }
    ]

    readonly property var glyphPalette: [
        "󰀻", "󰣆", "󰘔", "󰕰", "󰕮", "󰨚", "󰍉", "󰍜",
        "󰃬", "󰪚", "󰆦", "󰅍", "󰆒", "󰌋", "󰌆", "󰷖",
        "󰈞", "󰉋", "󰝰", "󰖯", "󰖲", "󰔟", "󰔛", "󰥔",
        "󱎫", "󰇲", "󰞅", "󰱨", "󰖩", "󰤨", "󰤥", "󰌗", "󰌘", "󰌙", "󰂯",
        "󰂰", "󰕾", "󰖀", "󰃠", "󰃟", "󰃞", "󰁹", "󰂂",
        "󰂚", "󰂜", "󰎇", "󰝚", "󰋋", "󰖐", "󰖙", "󰍛",
        "󰄨", "󰘚", "󰃭", "󰸗", "󰌌", "󰌓", "󰓅", "󰒓",
        "󰢻", "󰏘", "󰉼", "󰸉", "󰎞", "󰠮", "󰄲", "󰱒",
        "󰏗", "󰏖", "󰒋", "󰹑", "󰄀", "󰌾", "󰍁", "󰤄",
        "󰒲", "󰗽", "󰍃", "󰜉", "󰑐", "󰐥", "󰐦", "󰧨",
        "󰌢", "󱂩", "󰆧", "󰍹", "󰍺", "󰍽", "◈", "◆",
        "◎", "◉", "◷", "▦", "⊞", "⬡", "⚙", "⏻",
        "", "", "", "", "", "", "", "",
        "", "", "", "", "", "", "", "",
        "", "", "", ""
    ]

    function packPreview(packId: string): var {
        const pack = root.packMaps[packId] ?? root.packMaps.nerd
        return [
            pack["mode.apps"],
            pack["mod.network.wired"] ?? pack["mod.network"],
            pack["mod.volume"],
            pack["door.settings"],
            pack["session.shutdown"]
        ]
    }

    function glyph(slotId: string, fallback: string): string {
        const custom = SettingsService.customIcons ?? ({})
        const override = custom[slotId]
        if (typeof override === "string" && override !== "")
            return override
        const pack = root.packMaps[SettingsService.glyphPack] ?? root.packMaps.nerd
        const chosen = pack[slotId]
        return (typeof chosen === "string" && chosen !== "") ? chosen : (fallback ?? "")
    }

    function hasCustomGlyph(slotId: string): bool {
        const custom = SettingsService.customIcons ?? ({})
        return typeof custom[slotId] === "string" && custom[slotId] !== ""
    }

    function toUrl(path: string): string {
        if (!path)
            return ""
        return (path.startsWith("file://") || path.startsWith("image://"))
            ? path : `file://${path}`
    }

    function lookupIndexed(name: string): string {
        if (!name)
            return ""
        const hit = root.themeIndex[name] ?? root.themeIndex[name.toLowerCase()]
        return typeof hit === "string" ? hit : ""
    }

    function appIcon(name: string, appId = ""): string {
        // Explicit reads keep Image.source bindings reactive across changes.
        void root.revision
        const chosenTheme = SettingsService.iconTheme ?? ""
        const overrides = SettingsService.appIconOverrides ?? ({})

        const override = (appId && overrides[appId]) || (name && overrides[name]) || ""
        if (typeof override === "string" && override !== "") {
            if (override.startsWith("/") || override.startsWith("file://"))
                return root.toUrl(override)
            if (chosenTheme !== "") {
                const hitOverride = root.lookupIndexed(override)
                if (hitOverride !== "")
                    return root.toUrl(hitOverride)
            }
            return Quickshell.iconPath(override, true)
        }

        const aliased = root.appIconAliases[name] ?? name
        if (chosenTheme !== "") {
            const hit = root.lookupIndexed(aliased) || root.lookupIndexed(name)
            if (hit !== "")
                return root.toUrl(hit)
        }
        return Quickshell.iconPath(aliased, true)
    }

    // ── MUTATORS ────────────────────────────────────────────────────────────

    function setCustomGlyph(slotId: string, value: string): void {
        if (!slotId)
            return
        const next = Object.assign({}, SettingsService.customIcons ?? ({}))
        const trimmed = (value ?? "").trim()
        if (trimmed === "")
            delete next[slotId]
        else
            next[slotId] = trimmed
        SettingsService.set("customIcons", next)
        root.revision += 1
    }

    function resetCustomGlyph(slotId: string): void {
        root.setCustomGlyph(slotId, "")
    }

    function resetAllGlyphs(): void {
        SettingsService.set("customIcons", ({}))
        root.revision += 1
    }

    function setAppIconOverride(key: string, value: string): void {
        if (!key)
            return
        const next = Object.assign({}, SettingsService.appIconOverrides ?? ({}))
        const trimmed = (value ?? "").trim()
        if (trimmed === "")
            delete next[key]
        else
            next[key] = trimmed
        SettingsService.set("appIconOverrides", next)
        root.revision += 1
    }

    function clearAppIconOverride(key: string): void {
        root.setAppIconOverride(key, "")
    }

    function resetAllAppOverrides(): void {
        SettingsService.set("appIconOverrides", ({}))
        root.revision += 1
    }

    // ── THEME LOADING & APPLY ───────────────────────────────────────────────

    function parseJson(text: string): var {
        if (!text || text.trim() === "")
            return null
        try {
            return JSON.parse(text)
        } catch (error) {
            console.warn("Cannot parse icons.py output:", error)
            return null
        }
    }

    function reloadThemes(): void {
        if (root.themesProcess.running)
            return
        root.loadingThemes = true
        root.themesProcess.command = [root.script, "list-themes"]
        root.themesProcess.running = true
    }

    function loadThemeIndex(themeId: string): void {
        if (!themeId) {
            root.themeIndex = ({})
            root.indexing = false
            root.revision += 1
            return
        }
        root.indexing = true
        root.indexProcess.running = false
        root.indexProcess.command = [root.script, "index", themeId]
        root.indexProcess.running = true
    }

    function applyExternalTheme(themeId: string): void {
        root.applyProcess.running = false
        root.applyProcess.command = [root.script, "apply", themeId]
        root.applyProcess.running = true
    }

    readonly property string watchedTheme: SettingsService.iconTheme
    readonly property string watchedPack: SettingsService.glyphPack

    onWatchedThemeChanged: {
        if (!SettingsService.arrived)
            return
        root.loadThemeIndex(root.watchedTheme)
        if (root.themeInitialized && root.watchedTheme !== root.appliedTheme) {
            root.appliedTheme = root.watchedTheme
            root.applyExternalTheme(root.watchedTheme)
            const colors = ThemeService.currentColors()
            if (colors)
                ThemeService.pushTerminal(ThemeService.effectiveColors(colors))
        }
    }

    onWatchedPackChanged: root.revision += 1

    readonly property Connections settingsWatch: Connections {
        target: SettingsService
        function onArrivedChanged(): void {
            if (!SettingsService.arrived)
                return
            root.appliedTheme = SettingsService.iconTheme
            root.themeInitialized = true
            root.loadThemeIndex(SettingsService.iconTheme)
        }
        function onCustomIconsChanged(): void { root.revision += 1 }
        function onAppIconOverridesChanged(): void { root.revision += 1 }
    }

    Component.onCompleted: {
        root.reloadThemes()
        if (SettingsService.arrived) {
            root.appliedTheme = SettingsService.iconTheme
            root.themeInitialized = true
            root.loadThemeIndex(SettingsService.iconTheme)
        }
    }

    readonly property Process themesProcess: Process {
        onExited: root.loadingThemes = false
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = root.parseJson(text)
                if (Array.isArray(parsed))
                    root.themes = parsed
            }
        }
    }

    readonly property Process indexProcess: Process {
        onExited: root.indexing = false
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = root.parseJson(text)
                if (parsed && typeof parsed === "object") {
                    root.themeIndex = parsed
                    root.revision += 1
                }
            }
        }
    }

    readonly property Process applyProcess: Process {}
}
