// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   T H E M E   S E R V I C E                                              │
// │   active palette · persistence and adaptive colours                      │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../theme"

// Owns which palette is active and keeps that choice across restarts.
QtObject {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/theme_manager.py")

    property string activeId: "adaptive"
    property var dynamicColors: null

    // The adaptive entry has no static colours: they come from the wallpaper.
    readonly property var adaptiveTheme: ({
        id: "adaptive",
        name: "Adaptive (Wallpaper)",
        badge: "From Wallpaper",
        adaptive: true,
        colors: null
    })

    // Built from Palettes so a palette is described exactly once.
    readonly property var availableThemes: [root.adaptiveTheme].concat(Palettes.list)

    // The wallpaper colours once extracted, the current theme until then.
    readonly property var adaptiveSwatches: root.dynamicColors
        ? [root.dynamicColors.background, root.dynamicColors.surface,
           root.dynamicColors.accent, root.dynamicColors.text]
        : [Theme.background, Theme.surface, Theme.accent, Theme.text]

    // Restores the persisted choice on startup.
    readonly property Process stateProcess: Process {
        command: [root.script, "get-state"]
        running: true
        stdout: StdioCollector {
            // streamFinished, not textChanged: the collector fires per chunk
            // and JSON.parse on half a document throws.
            onStreamFinished: {
                const state = root.parseJson(text, "shell state")
                if (state && state.activeTheme)
                    root.setTheme(state.activeTheme, false)
            }
        }
    }

    readonly property Process extractProcess: Process {
        command: [root.script, "extract-colors"]
        stdout: StdioCollector {
            onStreamFinished: {
                const colors = root.parseJson(text, "wallpaper colours")
                if (!colors)
                    return
                root.dynamicColors = colors
                if (root.activeId === "adaptive") {
                    Theme.apply(colors, root.adaptiveTheme.name)
                    root.pushTerminal(root.effectiveColors(colors))
                }
            }
        }
    }

    readonly property Process persistProcess: Process {}

    // The applications to write, as the shell holds them, ahead of the
    // settings file's next write.
    readonly property Process terminalProcess: Process {
        environment: ({ YEDOTFILEOS_THEME_TARGETS: root.themeTargets })
        onExited: {
            const colors = root.pendingColors
            root.pendingColors = null
            if (colors)
                root.pushTerminal(colors)
        }
    }

    // ── FONT ────────────────────────────────────────────────────────────────
    //
    // The monospace family is pushed to kitty so the terminal follows the
    // setting.
    readonly property string terminalFont: SettingsService.fontMono

    onTerminalFontChanged: root.pushTerminalFont()

    function pushTerminalFont(): void {
        if (!SettingsService.arrived)
            return
        root.fontProcess.command = [root.script, "push-terminal-font",
                                    SettingsService.fontMono]
        if (root.fontProcess.running)
            root.fontAgain = true
        else
            root.fontProcess.running = true
    }

    // A push asked for while one runs goes again when it exits; a running
    // Process ignores being started.
    property bool fontAgain: false
    readonly property Process fontProcess: Process {
        onExited: if (root.fontAgain) {
            root.fontAgain = false
            root.pushTerminalFont()
        }
    }

    // ── GROUND ──────────────────────────────────────────────────────────────
    //
    // The terminal's ground, chosen beside the shell's.
    readonly property string terminalGround: SettingsService.terminalGround

    onTerminalGroundChanged: root.pushTerminalGround()

    function pushTerminalGround(): void {
        if (!SettingsService.arrived)
            return
        root.groundProcess.command = [root.script, "push-terminal-ground",
                                      SettingsService.terminalGround]
        if (root.groundProcess.running)
            root.groundAgain = true
        else
            root.groundProcess.running = true
    }

    property bool groundAgain: false
    readonly property Process groundProcess: Process {
        onExited: if (root.groundAgain) {
            root.groundAgain = false
            root.pushTerminalGround()
        }
    }

    // Also pushed at startup, once the settings are read: before that they
    // hold the defaults, and a setting that never changes would leave the
    // fragment kitty.conf includes unwritten.
    function pushTerminalSettings(): void {
        root.pushTerminalFont()
        root.pushTerminalGround()
        root.pushGreeting()
    }

    Component.onCompleted: root.pushTerminalSettings()

    readonly property Connections settingsArrival: Connections {
        target: SettingsService
        function onArrivedChanged(): void {
            root.pushedTargets = root.themeTargets
            root.pushTerminalSettings()
        }
    }

    readonly property Connections designSystemWatcher: Connections {
        target: SettingsService
        function onDesignSystemChanged(): void {
            // Re-apply the active palette when switching systems so systems
            // with enforced contrast (OLED Minimal) stay safe on imports too.
            root.setTheme(root.activeId, false)
        }
    }

    // ── GREETING ────────────────────────────────────────────────────────────
    //
    // Which scene `fa` shows. The palette push redraws all of them
    // (`greeting.py`); this only records the choice. `random` is resolved
    // by `fa`.
    readonly property var greetings: [
        { id: "lava", label: "Lava lamp" },
        { id: "critters", label: "Critters" },
        { id: "koi", label: "Koi" },
        { id: "invaders", label: "Invaders" },
        { id: "random", label: "Random" }
    ]

    readonly property string greetingScript: Quickshell.shellPath("scripts/greeting.py")
    readonly property string greeting: SettingsService.greeting

    onGreetingChanged: root.pushGreeting()

    // A running Process ignores being started again, so queue the latest
    // pick.
    property bool greetingPending: false

    function pushGreeting(): void {
        if (root.greetingProcess.running) {
            root.greetingPending = true
            return
        }
        root.greetingProcess.command = [root.greetingScript, "choose", SettingsService.greeting]
        root.greetingProcess.running = true
    }

    readonly property Process greetingProcess: Process {
        onExited: {
            if (root.greetingPending) {
                root.greetingPending = false
                root.pushGreeting()
            }
        }
    }

    // Written by `greeting.py` once every scene is redrawn. The settings
    // tiles reload on this rather than on the palette change, when the new
    // scenes are still being drawn.
    property string greetingStamp: ""

    readonly property FileView greetingStampView: FileView {
        path: `${SettingsService.stateDirectory}/greeting.stamp`
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.greetingStamp = text().trim()
    }

    // The backend writes the colour fragment kitty.conf includes and repaints
    // open kitty windows.
    function pushTerminal(colors: var): void {
        if (!colors)
            return
        if (root.terminalProcess.running) {
            root.pendingColors = colors
            return
        }
        root.terminalProcess.command = [root.script, "push-terminal-palette",
                                        JSON.stringify(colors)]
        root.terminalProcess.running = true
    }

    // A push asked for while one runs, sent when it ends.
    property var pendingColors: null

    // Returns a copy of `colors` with any valid custom accent override written
    // as exact 6-digit #rrggbb strings (required by theme_manager.py).
    function effectiveColors(colors: var): var {
        if (!colors)
            return null
        const out = Object.assign({}, colors)
        const custom = Theme.accentHexFor(SettingsService.customAccent)
        if (custom) {
            out.accent = custom.accent
            out.accentHover = custom.accentHover
            out.accentText = custom.accentText
        }
        return out
    }

    // The colours on screen, for a push that is not a change of palette.
    function currentColors(): var {
        if (root.activeId === "adaptive")
            return root.dynamicColors
        return Palettes.byId(root.activeId)?.colors ?? null
    }

    readonly property string customAccent: SettingsService.customAccent
    onCustomAccentChanged: {
        if (SettingsService.arrived)
            root.pushTerminal(root.effectiveColors(root.currentColors()))
    }

    // A program switched back on in Settings is painted at once rather than
    // on the next change of palette. Compared as text, since a reload of the
    // settings file announces the list again unchanged.
    property string pushedTargets: ""
    readonly property string themeTargets: JSON.stringify(SettingsService.themeTargets ?? null)
    onThemeTargetsChanged: {
        const before = root.pushedTargets
        root.pushedTargets = root.themeTargets
        if (SettingsService.arrived && before !== root.themeTargets)
            root.pushTerminal(root.effectiveColors(root.currentColors()))
    }

    function parseJson(text: string, what: string): var {
        if (!text || text.trim() === "")
            return null
        try {
            return JSON.parse(text)
        } catch (error) {
            console.warn(`Cannot parse ${what}:`, error)
            return null
        }
    }

    function reloadAdaptiveColors(): void {
        root.extractProcess.running = true
    }

    function setTheme(themeId: string, persist = true): void {
        root.activeId = themeId
        Theme.activeId = themeId

        if (themeId === "adaptive") {
            if (root.dynamicColors) {
                Theme.apply(root.dynamicColors, root.adaptiveTheme.name)
                root.pushTerminal(root.effectiveColors(root.dynamicColors))
            } else {
                root.reloadAdaptiveColors()
            }
        } else {
            const palette = Palettes.byId(themeId)
            if (palette) {
                Theme.apply(palette.colors, palette.name)
                root.pushTerminal(root.effectiveColors(palette.colors))
            } else {
                console.warn("Unknown palette:", themeId)
            }
        }

        if (persist) {
            root.persistProcess.command = [root.script, "set-theme", themeId]
            root.persistProcess.running = true
        }
    }

    function designSystemOf(id: string): var {
        const canonical = SettingsService.canonicalDesignSystem(id)
        return SettingsService.designSystems.find(entry => entry.id === canonical) ?? null
    }

    function applyDesignSystem(systemId: string, includeLayout = true): bool {
        const rawId = String(systemId ?? "").trim().toLowerCase()
        const knownId = SettingsService.designSystems.some(entry => entry.id === rawId)
            || Object.prototype.hasOwnProperty.call(
                SettingsService.legacyDesignSystemAliases, rawId)
        if (!knownId) {
            console.warn("Unknown design system:", systemId)
            return false
        }
        const entry = root.designSystemOf(systemId)
        if (!entry) {
            console.warn("Unknown design system:", systemId)
            return false
        }
        SettingsService.set("designSystem", entry.id)
        SettingsService.set("shellMood", entry.shellMood)
        SettingsService.set("surfaceStyle", entry.surfaceStyle)
        SettingsService.set("uiBorderStyle", entry.uiBorderStyle)
        SettingsService.set("uiRadius", entry.uiRadius)
        SettingsService.set("uiDensity", entry.uiDensity)
        SettingsService.set("customAccent", "")
        if (entry.glyphPack)
            SettingsService.set("glyphPack", entry.glyphPack)
        SettingsService.set("motionScale", entry.motionScale)
        SettingsService.set("motionCurve", entry.motionCurve)
        SettingsService.set("animationPreset", entry.animationPreset)
        if (includeLayout) {
            SettingsService.set("barStyle", entry.barStyle)
            SettingsService.set("barHeight", entry.barHeight)
            SettingsService.set("barMargin", entry.barMargin)
            SettingsService.set("islandAttached", entry.islandAttached)
            SettingsService.set("workspaceStyle", entry.workspaceStyle)
            SettingsService.set("dockEnabled", entry.dockEnabled)
            SettingsService.set("dockEdge", entry.dockEdge)
            SettingsService.set("dockAlignment", entry.dockAlignment)
            SettingsService.set("dockMagnify", entry.dockMagnify)
            SettingsService.set("dockMagnifyScale", entry.dockMagnifyScale)
            SettingsService.set("dockMargin", entry.dockMargin)
            SettingsService.set("dockIconSize", entry.dockIconSize)
            SettingsService.set("dockGround", entry.dockGround)
            if (entry.id === "oled") {
                SettingsService.set("barOpacity", 100)
                SettingsService.set("dockOpacity", 100)
                SettingsService.set("barShadow", false)
                SettingsService.set("dockShadow", false)
            }
        }
        root.setTheme(entry.palette)
        OsdService.requested(entry.icon, Tr.t("Theme system: %1").arg(entry.name), -1)
        return true
    }

    function cycleDesignSystem(includeLayout = false): void {
        const list = SettingsService.designSystems
        if (!list || list.length === 0)
            return
        const idx = list.findIndex(entry => entry.id === SettingsService.designSystem)
        const next = list[(idx + 1 + list.length) % list.length]
        root.applyDesignSystem(next.id, includeLayout)
    }

    // ── THEME PACKS ─────────────────────────────────────────────────────────
    //
    // Portable JSON bundles capturing the active design system, palette,
    // atmosphere, geometry, bar/dock layout and motion settings.

    function packSlug(name: string): string {
        const slug = String(name ?? "")
            .trim()
            .toLowerCase()
            .replace(/[^a-z0-9]+/g, "-")
            .replace(/^-+|-+$/g, "")
        return slug !== "" ? slug.slice(0, 48) : "theme-pack"
    }

    function exportThemePack(name: string, author: string, description: string): var {
        const label = String(name ?? "").trim() || Theme.activeName || "Custom theme pack"
        return {
            yedotfileosThemePack: 2,
            id: root.packSlug(label),
            name: label,
            author: String(author ?? "").trim(),
            description: String(description ?? "").trim(),
            exportedAt: new Date().toISOString(),
            designSystem: SettingsService.designSystem,
            palette: root.activeId,
            customAccent: SettingsService.customAccent,
            shellMood: SettingsService.shellMood,
            surfaceStyle: SettingsService.surfaceStyle,
            uiBorderStyle: SettingsService.uiBorderStyle,
            uiBorderWidth: SettingsService.uiBorderWidth,
            uiRadius: SettingsService.uiRadius,
            uiDensity: SettingsService.uiDensity,
            glyphPack: SettingsService.glyphPack,
            iconTheme: SettingsService.iconTheme,
            barStyle: SettingsService.barStyle,
            barHeight: SettingsService.barHeight,
            barMargin: SettingsService.barMargin,
            dockEnabled: SettingsService.dockEnabled,
            dockEdge: SettingsService.dockEdge,
            dockGround: SettingsService.dockGround,
            motionScale: SettingsService.motionScale,
            motionCurve: SettingsService.motionCurve,
            animationPreset: SettingsService.animationPreset
        }
    }

    function validateThemePack(doc: var): var {
        if (!doc || typeof doc !== "object" || Array.isArray(doc))
            return { ok: false, error: Tr.t("Theme pack must be a JSON object") }
        if (doc.yedotfileosThemePack !== 2)
            return { ok: false, error: Tr.t("Unsupported theme pack version (expected v2)") }

        const name = typeof doc.name === "string" ? doc.name.trim() : ""
        if (name === "" || name.length > 80)
            return { ok: false, error: Tr.t("Theme pack requires a name (1–80 characters)") }

        const designIds = SettingsService.designSystems.map(entry => entry.id)
        const rawDesignSystem = typeof doc.designSystem === "string"
            ? doc.designSystem.trim().toLowerCase() : ""
        const legacyDesignSystem = Object.prototype.hasOwnProperty.call(
            SettingsService.legacyDesignSystemAliases, rawDesignSystem)
        if (designIds.indexOf(rawDesignSystem) < 0 && !legacyDesignSystem)
            return { ok: false, error: Tr.t("Invalid design system in theme pack") }
        const designSystem = SettingsService.canonicalDesignSystem(rawDesignSystem)

        const palette = typeof doc.palette === "string" ? doc.palette.trim() : ""
        if (palette !== "adaptive" && !Palettes.byId(palette))
            return { ok: false, error: Tr.t("Unknown palette in theme pack") }

        const moodIds = SettingsService.shellMoods.map(entry => entry.id)
        if (typeof doc.shellMood !== "string" || moodIds.indexOf(doc.shellMood) < 0)
            return { ok: false, error: Tr.t("Invalid shell mood in theme pack") }

        const surfaceIds = ["classic", "glass", "liquid"]
        if (typeof doc.surfaceStyle !== "string" || surfaceIds.indexOf(doc.surfaceStyle) < 0)
            return { ok: false, error: Tr.t("Invalid surface style in theme pack") }

        const borderIds = SettingsService.uiBorderStyles.map(entry => entry.id)
        if (typeof doc.uiBorderStyle !== "string" || borderIds.indexOf(doc.uiBorderStyle) < 0)
            return { ok: false, error: Tr.t("Invalid border style in theme pack") }

        const radiusIds = SettingsService.uiRadii.map(entry => entry.id)
        if (typeof doc.uiRadius !== "string" || radiusIds.indexOf(doc.uiRadius) < 0)
            return { ok: false, error: Tr.t("Invalid UI radius in theme pack") }

        const densityIds = SettingsService.uiDensities.map(entry => entry.id)
        if (typeof doc.uiDensity !== "string" || densityIds.indexOf(doc.uiDensity) < 0)
            return { ok: false, error: Tr.t("Invalid UI density in theme pack") }

        const barIds = SettingsService.barStyles.map(entry => entry.id)
        if (typeof doc.barStyle !== "string" || barIds.indexOf(doc.barStyle) < 0)
            return { ok: false, error: Tr.t("Invalid bar style in theme pack") }

        const dockEdges = ["bottom", "left", "right"]
        if (typeof doc.dockEdge !== "string" || dockEdges.indexOf(doc.dockEdge) < 0)
            return { ok: false, error: Tr.t("Invalid dock edge in theme pack") }

        if (typeof doc.dockGround !== "string" || surfaceIds.indexOf(doc.dockGround) < 0)
            return { ok: false, error: Tr.t("Invalid dock ground in theme pack") }

        let customAccent = ""
        if (doc.customAccent !== undefined && doc.customAccent !== null && doc.customAccent !== "") {
            if (typeof doc.customAccent !== "string" || !/^#[0-9a-fA-F]{6}$/.test(doc.customAccent.trim()))
                return { ok: false, error: Tr.t("Custom accent must be a #rrggbb hex colour") }
            customAccent = doc.customAccent.trim().toLowerCase()
        }

        const glyphIds = SettingsService.glyphPacks.map(entry => entry.id)
        const glyphPack = typeof doc.glyphPack === "string" && glyphIds.indexOf(doc.glyphPack) >= 0
            ? doc.glyphPack : SettingsService.glyphPack

        const curveIds = Theme.easingCurves.map(entry => entry.id)
        const motionCurve = typeof doc.motionCurve === "string" && curveIds.indexOf(doc.motionCurve) >= 0
            ? doc.motionCurve : "OutCubic"

        const rawId = typeof doc.id === "string" ? doc.id.trim() : ""
        const id = rawId !== "" && /^[a-z0-9][a-z0-9_-]{0,47}$/i.test(rawId)
            ? rawId.toLowerCase() : root.packSlug(name)

        const pack = {
            yedotfileosThemePack: 2,
            id: id,
            name: name,
            author: typeof doc.author === "string" ? doc.author.trim().slice(0, 80) : "",
            description: typeof doc.description === "string" ? doc.description.trim().slice(0, 240) : "",
            exportedAt: typeof doc.exportedAt === "string" ? doc.exportedAt.trim() : new Date().toISOString(),
            designSystem: designSystem,
            palette: palette,
            customAccent: customAccent,
            shellMood: doc.shellMood,
            surfaceStyle: doc.surfaceStyle,
            uiBorderStyle: doc.uiBorderStyle,
            uiBorderWidth: SettingsService.clampValue(
                "uiBorderWidth",
                typeof doc.uiBorderWidth === "number" && Number.isFinite(doc.uiBorderWidth)
                    ? Math.round(doc.uiBorderWidth) : 1),
            uiRadius: doc.uiRadius,
            uiDensity: doc.uiDensity,
            glyphPack: glyphPack,
            iconTheme: typeof doc.iconTheme === "string" ? doc.iconTheme.trim() : "",
            barStyle: doc.barStyle,
            barHeight: SettingsService.clampValue(
                "barHeight",
                typeof doc.barHeight === "number" && Number.isFinite(doc.barHeight)
                    ? Math.round(doc.barHeight) : 32),
            barMargin: SettingsService.clampValue(
                "barMargin",
                typeof doc.barMargin === "number" && Number.isFinite(doc.barMargin)
                    ? Math.round(doc.barMargin) : 16),
            dockEnabled: typeof doc.dockEnabled === "boolean" ? doc.dockEnabled : true,
            dockEdge: doc.dockEdge,
            dockGround: doc.dockGround,
            motionScale: SettingsService.clampValue(
                "motionScale",
                typeof doc.motionScale === "number" && Number.isFinite(doc.motionScale)
                    ? Math.round(doc.motionScale) : 100),
            motionCurve: motionCurve,
            animationPreset: typeof doc.animationPreset === "string" && doc.animationPreset.trim() !== ""
                ? doc.animationPreset.trim() : "macos"
        }
        return { ok: true, pack: pack }
    }

    function importThemePack(doc: var, applyNow = true): var {
        const res = root.validateThemePack(doc)
        if (!res.ok)
            return res
        const existing = Array.from(SettingsService.themePacks ?? [])
        const next = []
        let replaced = false
        for (const item of existing) {
            if (item && item.id === res.pack.id) {
                next.push(res.pack)
                replaced = true
            } else {
                next.push(item)
            }
        }
        if (!replaced)
            next.push(res.pack)
        SettingsService.set("themePacks", next)
        if (applyNow)
            root.applyThemePack(res.pack.id)
        else
            OsdService.requested("󰏘", Tr.t("Imported theme pack: %1").arg(res.pack.name), -1)
        return { ok: true, pack: res.pack }
    }

    function applyThemePack(id: string): bool {
        const packs = Array.from(SettingsService.themePacks ?? [])
        const pack = packs.find(item => item && item.id === id)
        if (!pack) {
            console.warn("Unknown theme pack:", id)
            return false
        }
        SettingsService.set(
            "designSystem", SettingsService.canonicalDesignSystem(pack.designSystem))
        SettingsService.set("shellMood", pack.shellMood)
        SettingsService.set("surfaceStyle", pack.surfaceStyle)
        SettingsService.set("uiBorderStyle", pack.uiBorderStyle)
        SettingsService.set("uiBorderWidth", pack.uiBorderWidth ?? 1)
        SettingsService.set("uiRadius", pack.uiRadius)
        SettingsService.set("uiDensity", pack.uiDensity)
        SettingsService.set("customAccent", pack.customAccent ?? "")
        if (pack.glyphPack)
            SettingsService.set("glyphPack", pack.glyphPack)
        SettingsService.set("iconTheme", pack.iconTheme ?? "")
        SettingsService.set("barStyle", pack.barStyle)
        SettingsService.set("barHeight", pack.barHeight ?? 32)
        SettingsService.set("barMargin", pack.barMargin ?? 16)
        SettingsService.set("dockEnabled", pack.dockEnabled !== false)
        SettingsService.set("dockEdge", pack.dockEdge)
        SettingsService.set("dockGround", pack.dockGround)
        SettingsService.set("motionScale", pack.motionScale ?? 100)
        SettingsService.set("motionCurve", pack.motionCurve || "OutCubic")
        if (pack.animationPreset)
            SettingsService.set("animationPreset", pack.animationPreset)
        root.setTheme(pack.palette)
        OsdService.requested("󰏘", Tr.t("Theme pack: %1").arg(pack.name), -1)
        return true
    }

    function removeThemePack(id: string): bool {
        const packs = Array.from(SettingsService.themePacks ?? [])
        const next = packs.filter(item => item && item.id !== id)
        if (next.length === packs.length)
            return false
        SettingsService.set("themePacks", next)
        return true
    }
}
