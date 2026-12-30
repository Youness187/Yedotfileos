// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S E T T I N G S   P A N E L                                            │
// │   sections on the left, one page at a time on the right                  │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../theme"
import "../services"
import "../components"

// Sidebar and page. `SettingsWindow` owns the window; this owns the sections.
//
// Settings are filed by what they change, not by how they are applied, so the
// window rounding is under Appearance rather than on a compositor page. The
// sidebar is grouped into categories and a long section is split into parts
// (`TabStrip`): two levels of navigation, no more.
//
// Where an option is a shape, the control is a live miniature built from the
// real components (`PreviewTile`), so it follows the palette and cannot go
// stale the way a screenshot would.
Item {
    id: root

    property string initialSection: "home"
    property string initialTab: ""

    signal closed()
    signal panelRequested(string panel)
    signal navigated(string section, string tab)

    readonly property int gap: 12

    // ── THE GROUPS ──────────────────────────────────────────────────────────

    readonly property var categories: [
        { id: "overview",   label: Tr.t("OVERVIEW") },
        { id: "appearance", label: Tr.t("APPEARANCE") },
        { id: "shell",      label: Tr.t("BAR & DOCK") },
        { id: "apps",       label: Tr.t("APPS & INPUT") },
        { id: "system",     label: Tr.t("SYSTEM") }
    ]

    // ── THE SECTIONS ────────────────────────────────────────────────────────
    //
    // One row per page. `keywords` are extra search terms beyond the label.
    readonly property var sections: [
        { id: "home", category: "overview", icon: "󰋜", label: Tr.t("Studio"),
          blurb: Tr.t("Quick setup, live wallpaper studio, OS theme systems and shortcuts."),
          tabs: [],
          keywords: "home studio dashboard quick setup onboarding theme system design system material 3 expressive t3 code t3code lucide codicon oled amoled true black macos sequoia windows 11 fluent minimal spatial aurora frosted obsidian wallpaper",
          page: homePage },

        { id: "appearance", category: "appearance", icon: "󰏘", label: Tr.t("Appearance"),
          blurb: Tr.t("Theme, wallpaper, surface atmosphere, terminal, fonts and motion."),
          tabs: [{ id: "wallpaper", label: Tr.t("Theme & Wallpaper") },
                 { id: "style", label: Tr.t("UI & Borders") },
                 { id: "terminal", label: Tr.t("Terminal") },
                 { id: "type", label: Tr.t("Type") },
                 { id: "motion", label: Tr.t("Motion") },
                 { id: "gallery", label: Tr.t("Gallery") }],
          tabKeywords: ({
              wallpaper: "theme colour color palette eclipse zenith cassini orrery adaptive custom accent hex override reset wallpaper rescan scan favourite favourites favorite auto rotate transition fade wipe wave circle random applications kitty btop cava yazi nvim imv gtk qt nautilus pack theme pack export import",
              style: "design language theme system surface atmosphere shell mood spatial aurora frosted obsidian border borders width hairline crisp subtle luminous accent corner roundness radius sharp soft default density compact comfortable spacious spacing padding tracking letter spacing typography preview",
              terminal: "terminal kitty ground glass classic liquid greeting fastfetch fa scene lava lamp critters koi invaders",
              type: "font family sans mono nerd icons typeface scale text size",
              motion: "animation speed pace scale duration curve easing smooth snappy springy linear flat motion performance",
              gallery: "gallery components showcase preview button toggle slider tile badge tokens"
          }),
          keywords: "appearance theme design language system surface atmosphere shell mood spatial aurora frosted obsidian colour color palette eclipse zenith cassini orrery adaptive custom accent hex override reset border borders width hairline crisp subtle luminous roundness radius sharp soft default density compact comfortable spacious spacing tracking letter spacing wallpaper rescan scan favourite favourites favorite transition fade wipe wave circle random terminal kitty ground glass greeting fastfetch fa scene lava lamp critters koi invaders font family sans mono nerd icons typeface animation speed pace scale duration curve easing motion performance pack theme pack export import gallery components showcase preview button toggle slider tile badge tokens",
          page: appearancePage },

        { id: "icons", category: "appearance", icon: "󰀻", label: Tr.t("Icons"),
          blurb: Tr.t("Application icon packs, shell glyph styles and per-app overrides."),
          tabs: [{ id: "pack", label: Tr.t("Icon Pack") },
                 { id: "glyphs", label: Tr.t("Shell Glyphs") },
                 { id: "apps", label: Tr.t("App Icons") }],
          tabKeywords: ({
              pack: "icon pack theme papirus breeze adwaita scale size refresh",
              glyphs: "glyph glyphs style nerd t3 code t3code lucide codicon minimal geometric classic custom override slot palette reset",
              apps: "app apps application icon override custom svg png browse file"
          }),
          keywords: "icons icon pack theme papirus breeze adwaita glyph glyphs style nerd t3 code t3code lucide codicon minimal geometric classic custom override app apps scale size reset",
          page: iconsPage },

        { id: "bar", category: "shell", icon: "󰧨", label: Tr.t("Bar"),
          blurb: Tr.t("How the top bar is drawn, what it carries and its workspaces."),
          tabs: [{ id: "style", label: Tr.t("Style") },
                 { id: "layout", label: Tr.t("Layout") },
                 { id: "workspaces", label: Tr.t("Workspaces") }],
          tabKeywords: ({
              style: "bar style grouped spread one capsule bezel frame rounded corners corner radius screen sides capsules wallpaper every screen monitors height margin side margin scale ground glass classic liquid opacity background transparency accent border rim shadow autohide",
              layout: "layout left right split drag catalogue chip icon ring figure hover shape modules media battery timer volume brightness network wifi speed download upload traffic bluetooth weather stats cpu capture record screenshot buttons tray",
              workspaces: "workspaces strip dots bars rings numbers roman kanji greek apps icons shown available shared per screen"
          }),
          keywords: "bar style grouped spread one capsule bezel frame rounded corners corner radius screen sides capsules wallpaper every screen monitors height margin side margin scale ground glass classic liquid opacity background transparency accent border rim shadow layout left right split drag catalogue chip icon ring figure hover shape modules media battery timer volume brightness network wifi speed download upload traffic bluetooth weather stats cpu capture record screenshot buttons workspaces strip dots bars rings numbers roman kanji greek apps icons shown available shared per screen",
          page: barPage },

        { id: "island", category: "shell", icon: "󰌢", label: Tr.t("Island"),
          blurb: Tr.t("The island at rest, what runs beside the time, and notifications."),
          tabs: [{ id: "island", label: Tr.t("The island") },
                 { id: "notifications", label: Tr.t("Notifications") }],
          tabKeywords: ({
              island: "island notch floating position left center centre right width height resting expanded panel scale padding corner radius glance hover clock time date seconds format short us numeric iso beside running activities privacy microphone camera recording virtual machines workspace spectrum music",
              notifications: "notification notifications toast do not disturb silence timeout history clear osd state"
          }),
          keywords: "island notch floating position left center centre right width height resting expanded panel scale padding corner radius glance hover clock time date seconds format short us numeric iso beside running activities privacy microphone camera recording virtual machines workspace notification notifications toast do not disturb silence timeout history clear",
          page: islandPage },

        { id: "dock", category: "shell", icon: "󱂩", label: Tr.t("Dock"),
          blurb: Tr.t("The dock and the applications kept on it."),
          tabs: [],
          keywords: "dock apps applications launcher pinned kept favourite favorite running edge bottom left right align icon size margin gap magnify strength scale ground glass classic liquid background opacity shadow autohide taskbar menu windows close every screen monitors",
          page: dockPage },

        { id: "controls", category: "shell", icon: "󰕰", label: Tr.t("Control Centre"),
          blurb: Tr.t("What the island opens onto when you click it."),
          tabs: [],
          keywords: "controls control centre center panel doors buttons row notes board tasks kanban stats blocks grid toggles tiles arrange edit tray wifi bluetooth airplane microphone focus music keep awake caffeine clock time scale width height spacing padding opacity corner radius surface",
          page: controlsPage },

        { id: "modules", category: "shell", icon: "󰆧", label: Tr.t("Modules"),
          blurb: Tr.t("What the modules know, on the bar and in the panels."),
          tabs: [],
          keywords: "modules weather location place city lyrics lrclib music media card cover shape round circle captures screenshots recordings photos file names suffix calendar events google outlook icloud ics ical link agenda khal notes note handwriting",
          page: modulesPage },

        { id: "launcher", category: "apps", icon: "󰍉", label: Tr.t("Launcher"),
          blurb: Tr.t("Search, sigils and the clipboard history."),
          tabs: [{ id: "results", label: Tr.t("Results") },
                 { id: "sigils", label: Tr.t("Sigils") },
                 { id: "clipboard", label: Tr.t("Clipboard") }],
          tabKeywords: ({
              results: "launcher search apps results fallback fallbacks web address url browser terminal command calculate run window timer note task board order recent frequency preview inspector split pane grid list niche modes more strip feedback alias aliases provider providers bookmarks custom",
              sigils: "prefix sigil sigils calculate desk windows timer clipboard emoji files pass password passwords otp",
              clipboard: "clipboard history copy paste images wipe lock keep retention"
          }),
          keywords: "launcher search apps results fallback fallbacks web address url browser terminal command calculate run window timer note task board prefix sigil order recent frequency clipboard history copy paste images wipe lock pass password passwords otp preview inspector split pane niche modes more strip alias aliases provider providers bookmarks custom",
          page: launcherPage },

        { id: "defaults", category: "apps", icon: "󰣆", label: Tr.t("Default Apps"),
          blurb: Tr.t("Default web browser, file manager, terminal, editor and media handlers."),
          tabs: [],
          keywords: "default apps applications browser web file manager files nautilus dolphin thunar terminal kitty editor code image photo video audio music pdf document mail email mime xdg associations portal upload file chooser save dialog xdg-desktop-portal dbus filemanager1",
          page: defaultsPage },

        { id: "windows", category: "apps", icon: "󰖯", label: Tr.t("Windows"),
          blurb: Tr.t("How Hyprland lays out, draws and animates windows."),
          tabs: [],
          keywords: "windows layout dwindle master scrolling rounding border gaps inner outer opacity inactive blur refraction glass hyprglass shadow animation preset hyprland window rules float pin workspace",
          page: windowsPage },

        { id: "scratchpads", category: "apps", icon: "󰖲", label: Tr.t("Scratchpads"),
          blurb: Tr.t("Special workspaces with a name, a key, an icon and a command."),
          tabs: [],
          keywords: "scratchpad scratchpads special workspace named toggle key shortcut command script terminal app launch icon glyph",
          page: scratchpadsPage },

        { id: "monitors", category: "apps", icon: "󰍹", label: Tr.t("Displays"),
          blurb: Tr.t("Screen layout, modes and the laptop lid."),
          tabs: [{ id: "arrangement", label: Tr.t("Arrangement") },
                 { id: "screen", label: Tr.t("The screen") },
                 { id: "lid", label: Tr.t("The lid") }],
          tabKeywords: ({
              arrangement: "displays monitor arrangement position mirror extend primary layout",
              screen: "resolution refresh rate scale rotate transform vrr brightness dim darker below backlight floor per display per monitor override bar height margin side margin corner radius screen corner dock wallpaper",
              lid: "lid clamshell laptop close suspend power"
          }),
          keywords: "displays monitor screen resolution refresh scale rotate transform vrr mirror extend primary lid clamshell laptop close brightness dim darker below backlight floor per display per monitor override bar height margin side margin corner radius screen corner dock wallpaper",
          page: monitorsPage },

        { id: "input", category: "apps", icon: "󰍽", label: Tr.t("Input"),
          blurb: Tr.t("The keyboard, the pointer and the cursor."),
          tabs: [{ id: "keyboard", label: Tr.t("Keyboard") },
                 { id: "pointer", label: Tr.t("Pointer") }],
          tabKeywords: ({
              keyboard: "input keyboard layout repeat rate delay xkb variant options osk on screen keyboard",
              pointer: "mouse sensitivity accel pointer cursor size colour color shake find dynamic cursors"
          }),
          keywords: "input keyboard layout repeat mouse sensitivity pointer cursor size colour color shake find osk",
          page: inputPage },

        { id: "keys", category: "apps", icon: "󰌌", label: Tr.t("Keys"),
          blurb: Tr.t("Every keybinding, the shell's and Hyprland's."),
          tabs: [{ id: "shell", label: Tr.t("The shell's own") },
                 { id: "compositor", label: Tr.t("The compositor's") }],
          tabKeywords: ({
              shell: "keys shortcut shortcuts binding hotkey super rebind zen launcher game mode",
              compositor: "compositor hyprland window workspace media volume brightness screenshot keybinds"
          }),
          keywords: "keys shortcut shortcuts binding hotkey super rebind zen game mode",
          page: keysPage },

        { id: "session", category: "system", icon: "󰌾", label: Tr.t("Session"),
          blurb: Tr.t("Lock screen, idle timeouts and power behaviour."),
          tabs: [{ id: "idle", label: Tr.t("When you leave") }],
          keywords: "session lock screen blur clock media suspend idle timeout sleep screen off dpms away never lock after",
          page: sessionPage },

        { id: "system", category: "system", icon: "󰍛", label: Tr.t("System"),
          blurb: Tr.t("Profiles, backup, recovery, feature health and this machine."),
          tabs: [{ id: "profiles", label: Tr.t("Profiles & Recovery") },
                 { id: "health", label: Tr.t("Health") },
                 { id: "machine", label: Tr.t("This machine") }],
          tabKeywords: ({
              profiles: "profile profiles switch rename duplicate delete backup restore export import reset recovery safe mode file json confirm defaults",
              health: "health diagnostics bundle report dependencies missing packages portal file chooser upload bluetooth audio pipewire wifi capture brightness ddcutil pass font nerd font",
              machine: "about cpu memory uptime language reload quickshell restart shell onboarding setup quick setup spanish english quick panels bluetooth appearance version changelog update channel rollback"
          }),
          keywords: "system about cpu memory uptime reset confirm defaults language spanish english profile profiles switch rename duplicate delete import export backup restore recovery safe mode file json reload quickshell restart shell quick panels health diagnostics bundle report dependencies missing packages portal upload file chooser bluetooth audio pipewire wifi capture brightness ddcutil pass font onboarding setup quick setup version changelog update channel rollback",
          page: systemPage }
    ]

    // Per-section profile keys offered by the header's 2-step Reset button.
    // Every key here must match a property in `SettingsService.Store`.
    readonly property var sectionResetKeys: ({
        bar: [
            "barStyle", "barSides", "barEverywhere", "barAutohide",
            "barHeight", "barMargin", "barSideMargin", "barRadius", "barOpacity",
            "barAccentBorder", "barShadow", "screenCorners", "screenCornerRadius", "surfaceStyle",
            "barLeft", "barRight", "trayHidden",
            "chipShape", "chipFigure", "chipHover",
            "workspaceStyle", "workspaceApps", "workspaceNumbersOnSuper",
            "workspaceCount", "workspaceMax"
        ],
        island: [
            "islandAttached", "islandPosition", "islandWidth", "islandHeight",
            "islandPadding", "islandRadius", "islandPanelScale",
            "islandPanelPadding", "islandPanelRadius", "islandSummary", "islandSpectrum",
            "islandActivities", "islandActivitiesSeen",
            "clockFormat", "clockShowsDate", "clockShowsSeconds",
            "clockDateFormat", "notificationTimeout", "notificationRules",
            "osdStyle"
        ],
        controls: [
            "centreButtons", "centreTop", "centreColumns", "centreRows",
            "centreCellWidth", "centreCellHeight", "centreSpacing",
            "centrePadding", "centreOpacity", "centreRadius",
            "centreBlocks", "centreToggles", "volumeMax"
        ],
        launcher: [
            "launcherResults", "launcherOrder", "launcherSearchUrl",
            "launcherFits", "launcherLayout", "launcherFeedback",
            "launcherPreview", "launcherAllModes", "launcherPrefixes",
            "launcherAliases",
            "superTapLauncher", "clipboardHistory", "clipboardKeep",
            "clipboardImages", "clipboardWipeOnLock"
        ],
        dock: [
            "dockEnabled", "dockEdge", "dockAlignment", "dockIconSize",
            "dockMagnify", "dockMagnifyScale", "dockMargin", "dockOpacity",
            "dockGround", "dockShadow", "dockRunning", "dockEverywhere",
            "dockAutohide", "dockAutohideWindows", "dockLauncher", "dockPinned"
        ],
        modules: [
            "weatherUnits", "lyrics", "mediaCover",
            "captureNames", "notesHandwriting"
        ],
        appearance: [
            "customAccent", "wallpaperTransition", "designSystem", "shellMood",
            "uiBorderWidth", "uiBorderStyle", "uiRadius", "uiDensity",
            "textTracking", "terminalGround", "greeting",
            "uiScale", "fontFamily", "fontMono", "motionScale", "motionCurve"
        ],
        icons: [
            "iconTheme", "glyphPack", "iconScale",
            "customIcons", "appIconOverrides"
        ],
        windows: [
            "compositor", "windowGlass", "windowShadow",
            "animationPreset", "windowRules"
        ],
        input: [
            "cursorColor", "cursorSize", "shakeToFind", "osk"
        ],
        keys: [
            "keys"
        ],
        session: [
            "lockBlur", "lockClock", "lockMedia",
            "idleLock", "idleScreen", "idleSuspend"
        ]
    })

    property bool confirmingSectionReset: false

    readonly property var currentResetKeys: root.sectionResetKeys[root.section] ?? []
    readonly property bool canResetSection: root.currentResetKeys.length > 0

    readonly property Timer resetDisarmTimer: Timer {
        interval: 4000
        onTriggered: root.confirmingSectionReset = false
    }

    onSectionChanged: {
        root.confirmingSectionReset = false
        root.resetDisarmTimer.stop()
    }

    onCursorChanged: {
        root.confirmingSectionReset = false
        root.resetDisarmTimer.stop()
    }

    function triggerSectionReset(): void {
        const keys = root.currentResetKeys
        if (keys.length === 0)
            return
        if (!root.confirmingSectionReset) {
            root.confirmingSectionReset = true
            root.resetDisarmTimer.restart()
            return
        }
        root.confirmingSectionReset = false
        root.resetDisarmTimer.stop()
        SettingsService.resetKeys(keys)
        if (["windows", "input", "keys", "appearance"].indexOf(root.section) >= 0)
            CompositorService.reassert()
        OsdService.requested("󰜉", Tr.t("Reset %1 to defaults").arg(root.current.label), -1)
    }

    // ── THE GUIDE ───────────────────────────────────────────────────────────
    //
    // Where the help button takes each page, or one part of it, on the
    // documentation site. Keyed "section" or "section/part".
    readonly property string guideRoot: "https://andreumassanet.github.io/impasto-docs/"
    readonly property var guides: ({
        "home": "shell/settings/",
        "bar": "shell/bar/",
        "bar/layout": "shell/bar/#arranging",
        "bar/workspaces": "shell/bar/#size-and-workspaces",
        "island": "shell/island/#settings",
        "island/notifications": "shell/island/#notifications",
        "modules": "shell/desktop/",
        "controls": "shell/control-centre/#arranging",
        "dock": "shell/dock/#settings",
        "launcher": "shell/launcher/#settings",
        "launcher/sigils": "shell/launcher/#modes",
        "launcher/clipboard": "shell/launcher/#the-clipboard",
        "appearance": "shell/settings/#the-pages",
        "appearance/wallpaper": "theming/palettes/",
        "defaults": "shell/settings/#the-pages",
        "windows": "shell/settings/#the-pages",
        "monitors": "shell/displays/",
        "monitors/arrangement": "shell/displays/#arrangement",
        "monitors/screen": "shell/displays/#the-screen",
        "monitors/lid": "shell/displays/#the-lid",
        "input": "shell/settings/#the-pages",
        "keys": "shell/keys-and-packages/#changing-a-key",
        "session": "shell/lock-and-login/",
        "session/lock": "shell/lock-and-login/#the-lock-screen",
        "session/idle": "shell/lock-and-login/#when-you-leave-it-alone",
        "system": "shell/settings/#profiles",
        "system/machine": "shell/settings/#language"
    })

    readonly property string guide: root.guideRoot
        + (root.guides[`${root.section}/${root.tab}`] ?? root.guides[root.section] ?? "")

    // ── NAVIGATION ──────────────────────────────────────────────────────────
    //
    // A history rather than a single id, so a page that links to another can
    // be left with the back button.
    property var trail: [{ section: "home", tab: "" }]
    property int cursor: 0

    readonly property string section: root.trail[root.cursor].section
    readonly property string tab: root.trail[root.cursor].tab

    readonly property var current:
        root.sections.find(entry => entry.id === root.section) ?? root.sections[0]

    readonly property string categoryLabel: {
        const group = root.categories.find(entry => entry.id === root.current.category)
        return group ? group.label : ""
    }

    function firstTab(id: string): string {
        const entry = root.sections.find(other => other.id === id)
        return entry && entry.tabs.length > 0 ? entry.tabs[0].id : ""
    }

    // The part each section was last left on.
    property var visited: ({})

    Component.onCompleted: {
        const entry = root.sections.find(other => other.id === root.initialSection)
        const sec = entry ? entry.id : "home"
        const part = entry && entry.tabs.some(item => item.id === root.initialTab)
            ? root.initialTab : root.firstTab(sec)
        root.trail = [{ section: sec, tab: part }]
        root.cursor = 0
        if (part !== "") {
            const kept = Object.assign({}, root.visited)
            kept[sec] = part
            root.visited = kept
        }
    }

    function go(id: string, wanted: string): void {
        const part = wanted !== undefined && wanted !== ""
            ? wanted : (root.visited[id] ?? root.firstTab(id))
        if (id === root.section && part === root.tab)
            return
        const path = root.trail.slice(0, root.cursor + 1)
        path.push({ section: id, tab: part })
        root.trail = path
        root.cursor = path.length - 1
        page.contentY = 0
        root.navigated(root.section, root.tab)
    }

    function show(part: string): void {
        if (part === root.tab)
            return
        const kept = Object.assign({}, root.visited)
        kept[root.section] = part
        root.visited = kept
        const path = root.trail.slice()
        path[root.cursor] = { section: root.section, tab: part }
        root.trail = path
        page.contentY = 0
        root.navigated(root.section, root.tab)
    }

    function cycleTab(step: int): void {
        const tabs = root.current.tabs
        if (!tabs || tabs.length < 2)
            return
        const idx = tabs.findIndex(item => item.id === root.tab)
        const next = ((idx < 0 ? 0 : idx) + step + tabs.length) % tabs.length
        root.show(tabs[next].id)
    }

    function back(): void {
        if (root.cursor > 0) {
            root.cursor--
            page.contentY = 0
            root.navigated(root.section, root.tab)
        }
    }

    function forward(): void {
        if (root.cursor < root.trail.length - 1) {
            root.cursor++
            page.contentY = 0
            root.navigated(root.section, root.tab)
        }
    }

    function clearSearch(): void {
        search.text = ""
        root.filter = ""
        search.forceActiveFocus()
    }

    Shortcut {
        sequence: "Ctrl+F"
        context: Qt.WindowShortcut
        onActivated: {
            search.forceActiveFocus()
            search.selectAll()
        }
    }

    Shortcut {
        sequence: "Alt+Left"
        context: Qt.WindowShortcut
        onActivated: root.back()
    }

    Shortcut {
        sequence: "Alt+Right"
        context: Qt.WindowShortcut
        onActivated: root.forward()
    }

    Shortcut {
        sequence: "Ctrl+Tab"
        context: Qt.WindowShortcut
        onActivated: root.cycleTab(1)
    }

    Shortcut {
        sequences: ["Ctrl+Shift+Tab", "Ctrl+Backtab"]
        context: Qt.WindowShortcut
        onActivated: root.cycleTab(-1)
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        onActivated: {
            if (root.filter !== "" || search.text !== "") {
                search.text = ""
                root.filter = ""
            } else {
                root.closed()
            }
        }
    }

    property string filter: ""

    function matchingTab(entry: var): string {
        const term = root.filter.trim().toLowerCase()
        if (!entry || term === "" || !entry.tabs || entry.tabs.length === 0)
            return ""
        const byLabel = entry.tabs.find(part => part.label.toLowerCase().includes(term))
        if (byLabel)
            return byLabel.id
        const map = entry.tabKeywords
        if (map) {
            const byKeyword = entry.tabs.find(part => (map[part.id] ?? "").includes(term))
            if (byKeyword)
                return byKeyword.id
        }
        return ""
    }

    function matchingTabLabel(entry: var): string {
        const tabId = root.matchingTab(entry)
        if (tabId === "" || !entry || !entry.tabs)
            return ""
        const found = entry.tabs.find(part => part.id === tabId)
        return found ? found.label : ""
    }

    function matches(entry: var): bool {
        const term = root.filter.trim().toLowerCase()
        if (term === "")
            return true
        // Labels are translated; keywords are English, so both languages match.
        const parts = entry.tabs.map(part => part.label).join(" ").toLowerCase()
        return entry.label.toLowerCase().includes(term)
            || entry.keywords.includes(term)
            || entry.blurb.toLowerCase().includes(term)
            || parts.includes(term)
            || root.matchingTab(entry) !== ""
    }

    readonly property var shown: root.sections.filter(entry => root.matches(entry))

    // Flattened: a heading per non-empty group followed by its sections, so a
    // single ListView and scroll position covers the whole sidebar.
    readonly property var sidebar: {
        const rows = []
        for (const group of root.categories) {
            const members = root.shown.filter(entry => entry.category === group.id)
            if (members.length === 0)
                continue
            rows.push({ heading: true, label: group.label, id: `head:${group.id}` })
            for (const entry of members)
                rows.push({ heading: false, label: entry.label,
                            icon: entry.icon, id: entry.id })
        }
        return rows
    }

    readonly property var activeSystem:
        ThemeService.designSystemOf(SettingsService.designSystem)
        ?? SettingsService.designSystems[0]

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: root.gap

        // ── SIDEBAR ─────────────────────────────────────────────────────────

        Rectangle {
            id: sidebarPanel

            Layout.preferredWidth: 236
            Layout.maximumWidth: 236
            Layout.fillWidth: false
            Layout.fillHeight: true
            radius: Theme.radiusLarge
            color: Theme.isOled ? "#000000" : Theme.islandSurface
            border.color: Theme.isOled ? "#222228" : Theme.islandBorder
            border.width: Theme.borderWidth

            // Subtle 2-stop vertical gradient wash across the sidebar surface.
            Rectangle {
                anchors.fill: parent
                anchors.margins: sidebarPanel.border.width
                visible: Theme.useSpecularChrome
                radius: Math.max(0, sidebarPanel.radius - sidebarPanel.border.width)

                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.surfaceGradientTop }
                    GradientStop { position: 1.0; color: Theme.surfaceGradientBottom }
                }
            }

            // Crisp right-edge specular divider.
            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.rightMargin: sidebarPanel.border.width
                anchors.topMargin: Math.max(12, sidebarPanel.radius * 0.75)
                anchors.bottomMargin: Math.max(12, sidebarPanel.radius * 0.75)
                visible: Theme.useSpecularChrome
                width: 1
                color: Theme.specularLine
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                // T3 Code workspace pill shown in T3 Code design system.
                Rectangle {
                    Layout.leftMargin: 4
                    Layout.topMargin: 2
                    visible: Theme.isT3Code
                    implicitWidth: t3HeaderRow.implicitWidth + 14
                    implicitHeight: 20
                    radius: Theme.radiusSmall
                    color: Theme.surfaceElevated
                    border.color: Theme.islandBorder
                    border.width: 1

                    Row {
                        id: t3HeaderRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ""
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: Theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "T3"
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                    }
                }

                // macOS traffic-light dots shown when using macOS design system.
                Row {
                    Layout.leftMargin: 6
                    Layout.topMargin: 2
                    visible: Theme.isMacOS
                    spacing: 7

                    Repeater {
                        model: ["#ff5f57", "#febc2e", "#28c840"]

                        Rectangle {
                            required property string modelData
                            required property int index
                            width: 11
                            height: 11
                            radius: 5.5
                            color: modelData
                            border.color: Qt.rgba(0, 0, 0, 0.18)
                            border.width: 1

                            MouseArea {
                                anchors.fill: parent
                                enabled: parent.index === 0
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.closed()
                            }
                        }
                    }
                }

                // ── SIGNATURE ───────────────────────────────────────────────
                //
                // The name in the script face, beside the palette board painted
                // in the active palette.
                Item {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    implicitHeight: 38

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        PaletteBoard {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 34
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "yedotfileos"
                            font.family: Theme.fontSignature
                            font.pixelSize: 28
                            color: Theme.text
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: Theme.radiusSmall
                    color: Theme.island
                    border.color: search.activeFocus ? Theme.accent : Theme.islandBorder
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 9
                        spacing: 8

                        Text {
                            text: "󰍉"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: Theme.textMuted
                        }

                        TextInput {
                            id: search

                            Layout.fillWidth: true
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.text
                            selectByMouse: true
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            clip: true
                            focus: true

                            onTextEdited: root.filter = text

                            // Enter opens the first match on its matching tab.
                            Keys.onReturnPressed: {
                                if (root.shown.length > 0)
                                    root.go(root.shown[0].id, root.matchingTab(root.shown[0]))
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: search.text === ""
                                text: Tr.t("Search settings")
                                font: search.font
                                color: Theme.textMuted
                            }
                        }

                        Text {
                            visible: search.text !== ""
                            text: `${root.shown.length}`
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontSizeLabel
                            color: Theme.accent
                        }

                        Text {
                            visible: search.text !== ""
                            text: "󰅖"
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: clearMouse.containsMouse ? Theme.text : Theme.textMuted

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                            MouseArea {
                                id: clearMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearSearch()
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.sidebar.length === 0

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 8
                        height: emptyCol.implicitHeight + 24
                        radius: Theme.radiusMedium
                        color: Theme.island
                        border.color: Theme.islandBorder
                        border.width: 1

                        ColumnLayout {
                            id: emptyCol
                            anchors.centerIn: parent
                            width: parent.width - 24
                            spacing: 10

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: Tr.t("No matching settings")
                                wrapMode: Text.WordWrap
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.textMuted
                            }

                            PillButton {
                                Layout.alignment: Qt.AlignHCenter
                                text: Tr.t("Clear")
                                icon: "󰅖"
                                implicitHeight: 26
                                onClicked: root.clearSearch()
                            }
                        }
                    }
                }

                ListView {
                    visible: root.sidebar.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 1
                    model: root.sidebar
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: entry

                        required property var modelData

                        readonly property bool active:
                            !entry.modelData.heading
                            && entry.modelData.id === root.section
                        readonly property var sectionEntry:
                            entry.modelData.heading
                                ? null
                                : (root.sections.find(item => item.id === entry.modelData.id) ?? null)
                        readonly property string hitTabLabel:
                            root.matchingTabLabel(entry.sectionEntry)

                        width: ListView.view.width
                        height: entry.modelData.heading ? 24 : 30

                        // Group heading; not clickable.
                        Text {
                            visible: entry.modelData.heading
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            text: entry.modelData.label
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.8
                            color: Theme.textMuted
                            opacity: 0.7
                        }

                        Rectangle {
                            visible: !entry.modelData.heading
                            anchors.fill: parent
                            radius: Theme.isMaterial3 ? Theme.radiusPill : Theme.radiusSmall
                            color: entry.active
                                ? (Theme.isOled ? "#000000"
                                    : (Theme.isT3Code ? Theme.surfaceElevated
                                        : (Theme.isMaterial3 ? Theme.m3SecondaryContainer : Theme.islandSurfaceHover)))
                                : (entryMouse.containsMouse ? Theme.island : Qt.alpha(Theme.island, 0))
                            border.color: entry.active
                                ? (Theme.isOled ? Theme.accent
                                    : (Theme.isT3Code ? Theme.islandBorder
                                        : (Theme.isMaterial3 || Theme.isWindows11
                                            ? "transparent" : Qt.alpha(Theme.accent, 0.5))))
                                : "transparent"
                            border.width: Theme.isMaterial3 || Theme.isWindows11 ? 0 : (Theme.isOled || Theme.isT3Code ? 1 : Theme.borderWidth)

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.isWindows11 ? 2 : 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 3
                                height: Theme.isWindows11 ? 16 : parent.height - 12
                                radius: 2
                                visible: entry.active && !Theme.isMaterial3 && !Theme.isT3Code && !Theme.isOled
                                color: Theme.accent
                            }

                            MouseArea {
                                id: entryMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const target = root.sections.find(item => item.id === entry.modelData.id)
                                    root.go(entry.modelData.id, root.matchingTab(target))
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 13
                                anchors.rightMargin: 11
                                spacing: 11

                                Text {
                                    text: IconService.glyph(`nav.${entry.modelData.id}`, entry.modelData.icon ?? "")
                                    font.family: Theme.fontMono
                                    font.pixelSize: Math.round(13 * Theme.iconScale)
                                    color: entry.active ? Theme.accent : Theme.textMuted
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: entry.modelData.label
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.weight: entry.active ? Font.DemiBold : Font.Normal
                                    font.letterSpacing: Theme.letterTracking * 0.5
                                    color: entry.active ? Theme.accent : Theme.text
                                }

                                Rectangle {
                                    visible: root.filter.trim() !== "" && entry.hitTabLabel !== ""
                                    Layout.maximumWidth: 92
                                    implicitWidth: Math.min(92, hitTabText.implicitWidth + 10)
                                    implicitHeight: 17
                                    radius: Theme.radiusPill
                                    color: entry.active
                                        ? Qt.alpha(Theme.accent, 0.16)
                                        : Theme.island
                                    border.color: entry.active
                                        ? Qt.alpha(Theme.accent, 0.45)
                                        : Theme.islandBorder
                                    border.width: 1

                                    Text {
                                        id: hitTabText
                                        anchors.centerIn: parent
                                        width: Math.min(implicitWidth, parent.width - 8)
                                        text: entry.hitTabLabel
                                        elide: Text.ElideRight
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.max(8, Theme.fontSizeLabel - 2)
                                        color: entry.active ? Theme.accent : Theme.textMuted
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.islandBorder
                }

                // Calm footer status pill linking back to Studio.
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: (Theme.isWindows11 || Theme.isT3Code) ? Theme.radiusSmall : Theme.radiusPill
                    color: studioPillMouse.containsMouse
                        ? Theme.accentWash
                        : (root.section === "home" ? Theme.surfaceElevated : Theme.island)
                    border.color: studioPillMouse.containsMouse || root.section === "home"
                        ? Qt.alpha(Theme.accent, 0.5) : Theme.islandBorder
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    MouseArea {
                        id: studioPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.go("home", "")
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 7

                        Text {
                            text: root.activeSystem.icon
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            color: Theme.accent
                        }

                        Text {
                            Layout.fillWidth: true
                            text: `${root.activeSystem.shortLabel} · ${Tr.t(Theme.activeName)}`
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLabel
                            font.weight: Font.Medium
                            color: Theme.text
                        }

                        Text {
                            text: "󰅂"
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                            color: studioPillMouse.containsMouse ? Theme.accent : Theme.textMuted
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 2
                    horizontalAlignment: Text.AlignHCenter
                    text: "Ctrl+F · Alt+←/→ · Ctrl+Tab · Esc"
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    color: Theme.textMuted
                    opacity: 0.75
                }
            }
        }

        // ── PAGE ────────────────────────────────────────────────────────────

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.gap

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                IconButton {
                    icon: "󰅁"
                    iconSize: 13
                    opacity: root.cursor > 0 ? 1 : 0.3
                    onClicked: root.back()
                }

                IconButton {
                    icon: "󰅂"
                    iconSize: 13
                    opacity: root.cursor < root.trail.length - 1 ? 1 : 0.3
                    onClicked: root.forward()
                }

                Text {
                    Layout.leftMargin: 6
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: root.categoryLabel !== ""
                        ? `${root.categoryLabel} · ${root.current.label}`
                        : root.current.label
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLabel
                    font.weight: Font.Medium
                    color: Theme.textMuted
                }

                PillButton {
                    visible: root.canResetSection
                    icon: root.confirmingSectionReset ? "󰀦" : "󰜉"
                    text: root.confirmingSectionReset ? Tr.t("Confirm reset") : Tr.t("Reset")
                    implicitHeight: 28
                    active: root.confirmingSectionReset
                    onClicked: root.triggerSectionReset()
                }

                PillButton {
                    visible: (ProfileService.current?.name ?? "") !== ""
                    icon: "󰀉"
                    text: ProfileService.current?.name ?? ""
                    implicitHeight: 28
                    active: root.section === "system" && root.tab === "profiles"
                    onClicked: root.go("system", "profiles")
                }

                // This page, or this part of it, on the documentation site.
                IconButton {
                    icon: "󰋗"
                    iconSize: 13
                    onClicked: Qt.openUrlExternally(root.guide)
                }

                IconButton {
                    icon: "󰅖"
                    iconSize: 13
                    onClicked: root.closed()
                }
            }

            // One scroll area for the whole page, hero and strip included;
            // sections never scroll on their own.
            Flickable {
                id: page

                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: body.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: body

                    width: page.width
                    spacing: root.gap

                    // Ambient elevated header banner (hidden on Studio home,
                    // which renders its own live wallpaper hero).
                    Rectangle {
                        id: heroBanner

                        Layout.fillWidth: true
                        visible: root.section !== "home"
                        implicitHeight: heroInner.implicitHeight + 28
                        radius: Theme.radiusLarge
                        color: Theme.isOled ? "#000000" : Theme.islandSurface
                        border.color: Theme.isOled ? "#222228" : Theme.islandBorder
                        border.width: Theme.borderWidth

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: heroBanner.border.width
                            visible: Theme.useSpecularChrome
                            radius: Math.max(0, heroBanner.radius - heroBanner.border.width)

                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Theme.accentWash }
                                GradientStop { position: 0.45; color: Theme.cardWashTop }
                                GradientStop { position: 1.0; color: Theme.cardWashBottom }
                            }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.topMargin: heroBanner.border.width
                            anchors.leftMargin: Math.max(12, heroBanner.radius * 0.75)
                            anchors.rightMargin: Math.max(12, heroBanner.radius * 0.75)
                            visible: Theme.useSpecularChrome
                            height: 1
                            color: Theme.specularLine
                        }

                        SettingsHero {
                            id: heroInner

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            icon: IconService.glyph(`nav.${root.current.id}`, root.current.icon)
                            title: root.current.label
                            blurb: root.current.blurb ?? ""
                        }
                    }

                    TabStrip {
                        Layout.fillWidth: true
                        tabs: root.current.tabs
                        current: root.tab
                        onPicked: id => root.show(id)
                    }

                    Loader {
                        id: pageLoader

                        Layout.fillWidth: true
                        sourceComponent: root.current.page

                        onLoaded: pageLoader.item.tab = Qt.binding(() => root.tab)

                        onSourceComponentChanged: pageFade.restart()

                        NumberAnimation {
                            id: pageFade
                            target: pageLoader
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Theme.durationFast
                            easing.type: Theme.easing
                        }
                    }
                }
            }
        }
    }

    Component { id: homePage;       StudioHomeSection {
        onOpenSection: id => root.go(id, "")
        onOpenTab: (sec, tab) => root.go(sec, tab)
        onPanelRequested: name => root.panelRequested(name) } }
    Component { id: barPage;        BarSection {} }
    Component { id: islandPage;     IslandSection {} }
    Component { id: modulesPage;    ModulesSection {} }
    // Open the control centre before closing, while this panel still exists
    // to emit the request.
    Component { id: controlsPage;   ControlsSection {
        onArranging: {
            root.panelRequested("controls")
            root.closed()
        } } }
    Component { id: dockPage;       DockSection {} }
    Component { id: launcherPage;   LauncherSection {} }
    Component { id: appearancePage; AppearanceSection {
        onOpenSection: sec => root.go(sec, "")
        onPanelRequested: name => root.panelRequested(name) } }
    Component { id: iconsPage;      IconsSection {} }
    Component { id: defaultsPage;   DefaultsSection {} }
    Component { id: windowsPage;    WindowsSection {} }
    Component { id: inputPage;      InputSection {} }
    Component { id: monitorsPage;   MonitorsSection {} }
    Component { id: scratchpadsPage; ScratchpadsSection {} }
    Component { id: keysPage;       KeysSection {} }
    Component { id: sessionPage;    SessionSection {} }
    Component { id: systemPage;     SystemSection {
        onPanelRequested: name => root.panelRequested(name) } }
}
