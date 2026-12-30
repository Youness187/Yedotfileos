// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   T H E M E                                                              │
// │   design tokens · consumed by every component                            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell

import "../services"

// Design tokens for the whole shell. Components read Theme.<token> and never
// hardcode a colour, so a palette change repaints everything.
QtObject {
    id: root

    // ── ACTIVE THEME ────────────────────────────────────────────────────────

    property string activeId: "adaptive"
    property string activeName: "Adaptive (Wallpaper)"

    // ── ISLAND ──────────────────────────────────────────────────────────────

    // Pure black in every palette: the island is the shell's identity, not a
    // themed surface. What changes is how much of it there is
    // (`SettingsService.surfaceStyle`): solid, or glass — the terminal's own
    // ground, the accent scaled towards black at kitty's opacity, over the
    // compositor's blur, with a lit edge — or liquid, a clear pane of light
    // frosted over the blur, lit harder. `island` stays opaque for what is
    // cut out of it; the island, the capsules and the toasts are painted in
    // `islandGround`, and what sits on them in white washes.
    // Game mode is solid everywhere: no glass to blur behind.
    readonly property string surfaceStyle: SettingsService.gameMode ? "classic" : SettingsService.surfaceStyle
    readonly property string designSystem: SettingsService.designSystem || "spatial"
    readonly property bool isMaterial3: root.designSystem === "material3"
    readonly property bool isT3Code: root.designSystem === "t3code"
    readonly property bool isOled: root.designSystem === "oled"
    readonly property bool isMacOS: root.designSystem === "macos"
    readonly property bool isWindows11: root.designSystem === "windows11"
    readonly property bool isMinimal: root.designSystem === "minimal"
    readonly property bool isSpatial:
        !root.isMaterial3 && !root.isT3Code && !root.isOled
        && !root.isMacOS && !root.isWindows11 && !root.isMinimal
    readonly property bool lightPalette:
        (0.2126 * root.background.r + 0.7152 * root.background.g + 0.0722 * root.background.b) > 0.55
    readonly property string shellMood: SettingsService.gameMode ? "obsidian" : (SettingsService.shellMood || "spatial")
    readonly property bool solid: !root.seeThrough(root.surfaceStyle)
    readonly property bool glass: root.seeThrough(root.surfaceStyle)

    // Material 3 Expressive dynamic tonal container roles derived from the active palette.
    readonly property color m3SurfaceContainerLowest: root.lightPalette
        ? Qt.tint("#ffffff", Qt.alpha(root.accent, 0.02)) : Qt.darker(root.background, 1.18)
    readonly property color m3SurfaceContainerLow:
        Qt.tint(root.background, Qt.alpha(root.accent, root.lightPalette ? 0.04 : 0.05))
    readonly property color m3SurfaceContainer:
        Qt.tint(root.surface, Qt.alpha(root.accent, root.lightPalette ? 0.06 : 0.08))
    readonly property color m3SurfaceContainerHigh:
        Qt.tint(root.surfaceHover, Qt.alpha(root.accent, root.lightPalette ? 0.09 : 0.11))
    readonly property color m3SurfaceContainerHighest:
        Qt.tint(root.surfaceHover, Qt.alpha(root.accent, root.lightPalette ? 0.14 : 0.17))
    readonly property color m3PrimaryContainer:
        Qt.tint(root.surface, Qt.alpha(root.accent, root.lightPalette ? 0.22 : 0.30))
    readonly property color m3OnPrimaryContainer: root.lightPalette
        ? Qt.darker(root.accent, 1.55) : Qt.tint(root.text, Qt.alpha(root.accent, 0.24))
    readonly property color m3SecondaryContainer:
        Qt.tint(root.surfaceHover, Qt.alpha(root.accent, root.lightPalette ? 0.14 : 0.19))
    readonly property color m3OnSecondaryContainer: root.text
    readonly property color m3Outline: Qt.alpha(root.textMuted, root.lightPalette ? 0.45 : 0.42)
    readonly property color m3OutlineVariant: Qt.alpha(root.textMuted, root.lightPalette ? 0.22 : 0.20)

    // Both glasses let the screen through; only classic does not.
    function seeThrough(style: string): bool {
        return style === "glass" || style === "liquid"
    }

    readonly property real barOpacityFraction: SettingsService.gameMode
        ? 1.0 : Math.max(0.35, Math.min(1.0, (SettingsService.barOpacity || 100) / 100))
    readonly property real centreOpacityFraction: SettingsService.gameMode
        ? 1.0
        : (SettingsService.centreOpacity > 0
            ? Math.max(0.35, Math.min(1.0, SettingsService.centreOpacity / 100))
            : root.barOpacityFraction)
    readonly property color centreGround: root.groundAt(root.surfaceStyle, root.centreOpacityFraction)
    readonly property real islandPanelScale:
        Math.max(0.85, Math.min(1.25, (SettingsService.islandPanelScale || 100) / 100))
    // Always opaque for cutout masks (`Bar.qml`, `SettingsWindow.qml`).
    readonly property color island: root.isOled ? "#000000"
        : (root.isT3Code ? (root.lightPalette ? "#fafafa" : "#09090b")
            : (root.isMaterial3 ? root.m3SurfaceContainerLowest
                : (root.lightPalette ? root.background
                    : (root.isWindows11 ? Qt.tint("#1c1c1c", Qt.alpha(root.accent, 0.03))
                        : (root.isMacOS ? "#1a1a1d"
                            : (root.isMinimal ? "#090a0d"
                                : (root.shellMood === "aurora"
                                    ? Qt.tint("#0a0d16", Qt.alpha(root.accent, 0.09))
                                    : (root.shellMood === "frosted" ? "#0e1118"
                                        : (root.shellMood === "obsidian" ? "#050507" : "#0b0d13")))))))))
    readonly property color islandGround: root.groundAt(root.surfaceStyle, root.barOpacityFraction)

    // The terminal's ground: `TERMINAL_TINT` and kitty's `background_opacity`.
    readonly property real terminalTint: 0.22
    readonly property real terminalOpacity: 0.90
    readonly property color terminalGround: Qt.rgba(root.accent.r * root.terminalTint,
        root.accent.g * root.terminalTint, root.accent.b * root.terminalTint, root.terminalOpacity)

    // The liquid ground: a light, cool frost rather than the accent's tint,
    // so the blurred wallpaper reads through it in its own colours.
    // Dense enough that muted text holds over a light wallpaper: at half
    // alpha the island over a pale one measured mid grey.
    readonly property color liquidGround: root.lightPalette
        ? Qt.rgba(0.96, 0.96, 0.98, 0.78) : Qt.rgba(0.06, 0.07, 0.09, 0.66)

    // Any style's ground and rim, for a picture of one that is not chosen.
    function groundOf(style: string): color {
        if (root.isOled && style === "classic")
            return "#000000"
        if (style === "classic" && root.shellMood === "frosted" && !root.lightPalette)
            return Qt.rgba(0.09, 0.11, 0.16, 0.80)
        return style === "liquid" ? root.liquidGround
            : style === "glass" ? root.terminalGround : root.island
    }

    // A ground at a fraction of its own opacity: the Background slider's,
    // which thins the glass the way it thins the black.
    function groundAt(style: string, fraction: real): color {
        const ground = root.groundOf(style)
        return Qt.rgba(ground.r, ground.g, ground.b, ground.a * fraction)
    }

    // Liquid's own rim is only a trace: its light is `litRim`, drawn by the
    // sheen from one side.
    function rimOf(style: string): color {
        return style === "liquid" ? Qt.rgba(1, 1, 1, 0.08)
            : style === "glass" ? Qt.rgba(1, 1, 1, 0.20) : "#262626"
    }
    // ── DENSITY, BORDERS & ICONS ────────────────────────────────────────────
    readonly property real density: SettingsService.uiDensity === "compact" ? 0.85
        : (SettingsService.uiDensity === "spacious" ? 1.2 : 1.0)
    readonly property int padSmall: Math.round(8 * root.density)
    readonly property int padMedium: Math.round(14 * root.density)
    readonly property int padLarge: Math.round(18 * root.density)
    readonly property int textGap: Math.max(2, Math.round(3 * root.density))
    readonly property real letterTracking:
        Math.max(0, Math.min(1.0, (SettingsService.textTracking ?? 2) / 10.0))
    readonly property real iconScale:
        Math.max(0.85, Math.min(1.30, (SettingsService.iconScale || 100) / 100))
    readonly property int borderWidth: SettingsService.gameMode
        ? Math.min(1, SettingsService.uiBorderWidth ?? 1)
        : Math.max(0, Math.min(2, SettingsService.uiBorderWidth ?? 1))
    readonly property string borderStyle: SettingsService.gameMode
        ? "subtle" : (SettingsService.uiBorderStyle || "subtle")

    readonly property color islandSurface: root.isOled ? "#000000"
        : (root.isT3Code ? (root.lightPalette ? "#ffffff" : "#111114")
            : (root.isMaterial3 ? root.m3SurfaceContainer
                : (root.lightPalette ? root.surface
                    : (root.isWindows11 ? "#272729"
                        : (root.isMacOS ? "#242428"
                            : (root.isMinimal ? "#111318"
                                : (root.shellMood === "aurora"
                                    ? Qt.tint("#131826", Qt.alpha(root.accent, 0.07))
                                    : (root.shellMood === "frosted" ? "#181d29"
                                        : (root.shellMood === "obsidian" ? "#111115" : "#131620")))))))))
    readonly property color islandSurfaceHover: root.isOled ? "#0d0d11"
        : (root.isT3Code ? (root.lightPalette ? "#f4f4f5" : "#1c1c21")
            : (root.isMaterial3 ? root.m3SurfaceContainerHigh
                : (root.lightPalette ? root.surfaceHover
                    : (root.isWindows11 ? "#323235"
                        : (root.isMacOS ? "#303036"
                            : (root.isMinimal ? "#1a1d25"
                                : (root.shellMood === "aurora"
                                    ? Qt.tint("#1c2438", Qt.alpha(root.accent, 0.10))
                                    : (root.shellMood === "frosted" ? "#222938"
                                        : (root.shellMood === "obsidian" ? "#1c1c23" : "#1d2232")))))))))
    readonly property color islandBorder: root.borderStyle === "accent"
        ? Qt.alpha(root.accent, root.isOled ? 0.72 : 0.55)
        : (root.isOled ? "#222228"
            : (root.isT3Code ? (root.lightPalette ? "#e4e4e7" : "#27272a")
                : (root.isMaterial3 ? root.m3OutlineVariant
                    : (root.lightPalette ? Qt.alpha(root.textMuted, 0.24)
                        : (root.isWindows11 ? "#3a3a3e"
                            : (root.isMacOS ? Qt.rgba(1, 1, 1, 0.14)
                                : (root.borderStyle === "luminous" ? Qt.rgba(1, 1, 1, 0.24)
                                    : (root.shellMood === "aurora" ? Qt.tint("#2f374c", Qt.alpha(root.accent, 0.18))
                                        : (root.shellMood === "frosted" ? Qt.rgba(1, 1, 1, 0.16)
                                            : (root.shellMood === "obsidian" ? "#23242b" : "#2c3242"))))))))))

    // Spatial elevation, gradient washes, specular highlights and glow tokens.
    readonly property color surfaceElevated: root.isOled ? "#0a0a0e"
        : (root.isT3Code ? (root.lightPalette ? "#ffffff" : "#18181b")
            : (root.isMaterial3 ? root.m3SurfaceContainerHighest
                : (root.lightPalette ? root.surfaceHover
                    : (root.isWindows11 ? "#38383c"
                        : (root.isMacOS ? "#36363d"
                            : (root.isMinimal ? "#181b22"
                                : (root.shellMood === "aurora"
                                    ? Qt.tint("#1b2234", Qt.alpha(root.accent, 0.10))
                                    : (root.shellMood === "frosted" ? "#202636"
                                        : (root.shellMood === "obsidian" ? "#17171d" : "#191e2c")))))))))
    readonly property color surfaceGradientTop: root.lightPalette ? Qt.rgba(1, 1, 1, 0.62)
        : (root.shellMood === "aurora"
            ? Qt.tint(Qt.rgba(1, 1, 1, 0.075), Qt.alpha(root.accent, 0.12))
            : (root.shellMood === "frosted" ? Qt.rgba(1, 1, 1, 0.095)
                : (root.shellMood === "obsidian" ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(1, 1, 1, 0.065))))
    readonly property color surfaceGradientBottom: root.lightPalette ? Qt.rgba(0, 0, 0, 0.03)
        : (root.shellMood === "obsidian" ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(0, 0, 0, 0.06))
    readonly property color accentWash: Qt.alpha(root.accent, root.shellMood === "aurora" ? 0.20 : 0.14)
    readonly property color accentWashStrong: Qt.alpha(root.accent, root.shellMood === "aurora" ? 0.34 : 0.24)
    readonly property color accentGlow: Qt.alpha(root.accent,
        root.shellMood === "aurora" ? 0.42 : (root.shellMood === "obsidian" ? 0.20 : 0.30))
    readonly property color specularLine: root.lightPalette ? Qt.rgba(1, 1, 1, 0.75)
        : (root.shellMood === "frosted" ? Qt.rgba(1, 1, 1, 0.22)
            : (root.shellMood === "aurora" ? Qt.tint(Qt.rgba(1, 1, 1, 0.15), Qt.alpha(root.accent, 0.22))
                : (root.shellMood === "obsidian" ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.13))))
    readonly property color cardWashTop: root.lightPalette ? Qt.rgba(1, 1, 1, 0.55)
        : (root.shellMood === "aurora"
            ? Qt.tint(Qt.rgba(1, 1, 1, 0.06), Qt.alpha(root.accent, 0.09))
            : (root.shellMood === "frosted" ? Qt.rgba(1, 1, 1, 0.085)
                : (root.shellMood === "obsidian" ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(1, 1, 1, 0.05))))
    readonly property color cardWashBottom: root.lightPalette ? Qt.rgba(0, 0, 0, 0.03)
        : (root.shellMood === "frosted" ? Qt.rgba(1, 1, 1, 0.015) : Qt.rgba(0, 0, 0, 0.04))

    // Data-driven per-system design token table (v2.0.0).
    readonly property var systemTokens: ({
        material3: {
            radiusSmall: 12, radiusMedium: 18, radiusLarge: 26, radiusPill: 999,
            tileInactiveRadius: 20, solidFillActive: true,
            useSpecularChrome: false, useAmbientGlow: false,
            barCorner: 999, dockCorner: 24,
            surfaceBase: "#141218", surfaceRaised: "#1d1b20",
            surfaceHover: "#2b2930", surfaceBorder: "#49454f",
            accentBorderAlpha: 0.55
        },
        t3code: {
            radiusSmall: 4, radiusMedium: 6, radiusLarge: 8, radiusPill: 999,
            tileInactiveRadius: 6, solidFillActive: false,
            useSpecularChrome: false, useAmbientGlow: false,
            barCorner: 0, dockCorner: 8,
            surfaceBase: "#09090b", surfaceRaised: "#111114",
            surfaceHover: "#1c1c21", surfaceBorder: "#27272a",
            accentBorderAlpha: 0.55
        },
        oled: {
            radiusSmall: 8, radiusMedium: 12, radiusLarge: 18, radiusPill: 999,
            tileInactiveRadius: 12, solidFillActive: false,
            useSpecularChrome: false, useAmbientGlow: false,
            barCorner: 999, dockCorner: 18,
            surfaceBase: "#000000", surfaceRaised: "#000000",
            surfaceHover: "#0d0d11", surfaceBorder: "#222228",
            accentBorderAlpha: 0.72
        },
        macos: {
            radiusSmall: 8, radiusMedium: 14, radiusLarge: 20, radiusPill: 999,
            tileInactiveRadius: 16, solidFillActive: false,
            useSpecularChrome: true, useAmbientGlow: false,
            barCorner: 0, dockCorner: 20,
            surfaceBase: "#1a1a1d", surfaceRaised: "#242428",
            surfaceHover: "#303036", surfaceBorder: "#3a3a40",
            accentBorderAlpha: 0.55
        },
        windows11: {
            radiusSmall: 4, radiusMedium: 8, radiusLarge: 12, radiusPill: 999,
            tileInactiveRadius: 8, solidFillActive: true,
            useSpecularChrome: true, useAmbientGlow: false,
            barCorner: 0, dockCorner: 8,
            surfaceBase: "#1c1c1c", surfaceRaised: "#272729",
            surfaceHover: "#323235", surfaceBorder: "#3a3a3e",
            accentBorderAlpha: 0.55
        },
        spatial: {
            radiusSmall: 8, radiusMedium: 14, radiusLarge: 22, radiusPill: 999,
            tileInactiveRadius: 14, solidFillActive: false,
            useSpecularChrome: true, useAmbientGlow: true,
            barCorner: 999, dockCorner: 20,
            surfaceBase: "#0b0d13", surfaceRaised: "#131620",
            surfaceHover: "#1d2232", surfaceBorder: "#2c3242",
            accentBorderAlpha: 0.55
        },
        minimal: {
            radiusSmall: 4, radiusMedium: 6, radiusLarge: 10, radiusPill: 999,
            tileInactiveRadius: 6, solidFillActive: false,
            useSpecularChrome: false, useAmbientGlow: false,
            barCorner: 6, dockCorner: 8,
            surfaceBase: "#090a0d", surfaceRaised: "#111318",
            surfaceHover: "#1a1d25", surfaceBorder: "#242833",
            accentBorderAlpha: 0.50
        }
    })
    readonly property var activeTokens:
        root.systemTokens[root.designSystem] ?? root.systemTokens.spatial

    function token(name: string, fallback: var): var {
        const value = root.activeTokens[name]
        return value === undefined ? fallback : value
    }

    // Design-system chrome switches & expressive geometry tokens.
    readonly property bool useSpecularChrome:
        root.token("useSpecularChrome", true) && root.lively
    readonly property bool useAmbientGlow:
        (root.token("useAmbientGlow", false) || (root.shellMood === "aurora" && root.isSpatial))
        && !root.isMaterial3 && !root.isWindows11 && !root.isMinimal
        && !root.isT3Code && !root.isOled && root.lively
    readonly property int tileActiveRadius: root.isMaterial3 ? root.radiusPill : root.radiusMedium
    readonly property int tileInactiveRadius: root.token("tileInactiveRadius", root.radiusMedium)

    // The dock has a ground of its own (`SettingsService.dockGround`).
    readonly property string dockStyle: SettingsService.gameMode ? "classic"
        : SettingsService.dockGround || root.surfaceStyle
    readonly property bool dockGlass: root.seeThrough(root.dockStyle)

    // The same three on glass: white veils, by style. Only the bar's and the
    // desk's windows are glass, each in its own style (a `glassy` window
    // with a `groundStyle`), and the dock, which asks `dockStyle` directly;
    // everything else — the settings, the lock — stays black, so a part
    // drawn in both asks by its window (`surfaceIn`).
    function veilOf(style: string): color {
        if (root.lightPalette)
            return style === "liquid" ? Qt.rgba(1, 1, 1, 0.42)
                : style === "glass" ? Qt.rgba(0, 0, 0, 0.05) : root.islandSurface
        return style === "liquid" ? Qt.rgba(1, 1, 1, 0.07)
            : style === "glass" ? Qt.rgba(1, 1, 1, 0.08) : root.islandSurface
    }

    function veilHoverOf(style: string): color {
        if (root.lightPalette)
            return style === "liquid" ? Qt.rgba(1, 1, 1, 0.62)
                : style === "glass" ? Qt.rgba(0, 0, 0, 0.09) : root.islandSurfaceHover
        return style === "liquid" ? Qt.rgba(1, 1, 1, 0.13)
            : style === "glass" ? Qt.rgba(1, 1, 1, 0.14) : root.islandSurfaceHover
    }

    function veilLineOf(style: string): color {
        if (root.borderStyle === "accent")
            return Qt.alpha(root.accent, style === "classic" ? 0.48 : 0.52)
        if (root.borderStyle === "luminous")
            return root.lightPalette
                ? Qt.rgba(0, 0, 0, 0.16)
                : (style === "classic" ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.26))
        if (style === "liquid")
            return root.lightPalette ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.22)
        if (style === "glass")
            return root.lightPalette ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.15)
        return root.islandBorder
    }

    function styleIn(window: var): string {
        return !!window && window.glassy === true && !SettingsService.gameMode
            ? (window.groundStyle ?? root.surfaceStyle) : "classic"
    }

    function surfaceIn(window: var): color {
        return root.veilOf(root.styleIn(window))
    }

    function surfaceHoverIn(window: var): color {
        return root.veilHoverOf(root.styleIn(window))
    }

    function borderIn(window: var): color {
        return root.veilLineOf(root.styleIn(window))
    }
    // The outline of the island, the capsules and the desk's widgets: the
    // hairline on solid, a line of light on glass, or the accent/luminous rim.
    readonly property color islandRim: {
        if ((SettingsService.barAccentBorder || root.borderStyle === "accent")
                && !SettingsService.gameMode)
            return Qt.alpha(root.accent, 0.58)
        if (root.borderStyle === "luminous" && !SettingsService.gameMode)
            return Qt.rgba(1, 1, 1, 0.30)
        if (root.surfaceStyle === "classic" && !SettingsService.gameMode)
            return root.islandBorder
        return root.rimOf(root.surfaceStyle)
    }
    // A see-through ground under the pointer: the same glass, a little lit.
    readonly property color islandGroundLit: Qt.tint(root.islandGround, Qt.rgba(1, 1, 1, 0.10))
    // Under the bar's icons when its sides are on the wallpaper.
    readonly property color barShadow: "#000000"
    readonly property int barShadowReach: 8
    // An empty workspace there: white held back, not the dim grey made for
    // a black ground.
    readonly property color barInkDim: Qt.rgba(1, 1, 1, 0.72)
    // The glass style's thick edge (`GlassSheen`): light caught inside the
    // rim, and falling from the top edge.
    readonly property real glassEdge: 0.12
    readonly property color glassSheen: Qt.rgba(1, 1, 1, 0.10)

    // The same, by style: liquid catches more of it, from one side.
    function edgeOf(style: string): real {
        return style === "liquid" ? 0.72 : root.glassEdge
    }

    // Liquid is lit from one side (`LitEdge`): its rim and thick edge are full
    // at the top-left and bottom-right corners and fade to `litTrace` toward
    // the other two.
    function litOf(style: string): bool {
        return style === "liquid"
    }

    readonly property real litRim: 0.88
    readonly property real litTrace: 0.06

    function sheenOf(style: string): color {
        return style === "liquid" ? Qt.rgba(1, 1, 1, 0.20) : root.glassSheen
    }

    // An application's icon, from the set `shell.qml` names. Some apps are
    // drawn there under another name, and every file manager as somebody
    // else's, so those ask for the picture meant for them.
    readonly property var appIconAliases: ({
        "vesktop": "Vesktop",
        "org.gnome.Nautilus": "yedotfileos-files",
        "thunar": "yedotfileos-files",
        "org.xfce.thunar": "yedotfileos-files"
    })

    function appIcon(name: string): string {
        return IconService.appIcon(name, "")
    }

    function appIconFor(name: string, appId: string): string {
        return IconService.appIcon(name, appId)
    }

    // How far down a shape that light reaches, in pixels, so a short pane and
    // a tall one are lit alike; a shape shorter than this keeps some at its
    // foot.
    readonly property int glassSheenDepth: 48

    // ── SEMANTIC COLOURS ────────────────────────────────────────────────────

    property color background: "#0c0c0c"
    property color surface: "#141414"
    property color surfaceHover: "#202020"
    property color border: "#282828"
    property color text: "#ffffff"
    property color paletteMuted: "#8e8e93"
    // The palette's muted grey, lifted toward the text while any ground is
    // liquid: over a pale wallpaper that glass measures mid grey, where the
    // palette's own grey is under 2:1.
    readonly property color textMuted: root.litOf(root.surfaceStyle)
            || root.litOf(root.dockStyle)
        ? Qt.tint(root.paletteMuted, Qt.alpha(root.text, root.mutedLift))
        : root.paletteMuted
    readonly property real mutedLift: 0.45
    property color paletteAccent: "#0a84ff"
    property color paletteAccentHover: "#409cff"
    property color paletteAccentText: "#ffffff"
    property color accent: "#0a84ff"
    property color accentHover: "#409cff"
    property color accentText: "#ffffff"

    property color red: "#ff453a"
    property color green: "#32d74b"
    property color yellow: "#ffd60a"
    property color blue: "#0a84ff"

    // Status indicators are fixed: a wallpaper-derived accent must not change
    // what a battery ring means.
    readonly property color indicator: "#ffffff"
    readonly property color indicatorDim: "#4d4d4d"
    readonly property color indicatorGood: "#32d74b"
    readonly property color indicatorWarn: "#ffd60a"
    readonly property color indicatorBad: "#ff453a"
    readonly property color indicatorTimer: "#64d2ff"

    // What is being watched or listened to, in a phone's colours for the
    // same thing: the microphone orange, the camera green, the screen blue.
    // Fixed, as warnings are.
    readonly property color privacyMicrophone: "#ff9f0a"
    readonly property color privacyCamera: root.indicatorGood
    readonly property color privacyScreen: "#0a84ff"

    // Ground and ink over photographs. Fixed, since the ground is always dark.
    readonly property color scrim: "#bf000000"
    // Not `onScrim`: QML parses "on" + capital as a signal handler.
    readonly property color scrimText: "#ffffff"
    readonly property color hairline: "#20ffffff"

    // Sticky-note paper: a palette tint washed towards white, with ink that
    // stays dark in every palette.
    readonly property color paperWash: "#c4ffffff"
    readonly property color paperInk: "#1c1c1e"
    readonly property color paperInkMuted: "#8a1c1c1e"
    readonly property color paperLine: "#261c1c1e"
    readonly property int paperRadius: 10

    // Sticker widgets: a die-cut edge of vinyl white, fixed like the island's
    // black, around a palette hue washed towards it; what is printed on one
    // is the same hue darkened. The edge is a share of the sticker's short
    // side, the lean a sticker's largest tilt in degrees.
    readonly property color stickerPaper: "#fbf7ee"
    readonly property real stickerWash: 0.45
    readonly property real stickerDeep: 0.62
    readonly property real stickerEdge: 0.028
    readonly property real stickerLean: 5

    // Ranked groups in a chart, as steps of the accent: one hue, so no two
    // groups collide whatever the palette. Everything past them is `text` at
    // `rankRest`.
    readonly property var rankShades: [1, 0.62, 0.4, 0.24]
    readonly property real rankRest: 0.14

    function rankColor(rank: int): color {
        return root.rankColorIn(rank, root.accent, root.text)
    }

    // The same steps off another accent and text, a widget's `ink`.
    function rankColorIn(rank: int, accent: color, text: color): color {
        return rank >= 0 && rank < root.rankShades.length
            ? Qt.rgba(accent.r, accent.g, accent.b, root.rankShades[rank])
            : Qt.rgba(text.r, text.g, text.b, root.rankRest)
    }

    readonly property int paletteTransition: 260

    Behavior on background   { ColorAnimation { duration: root.paletteTransition } }
    Behavior on surface      { ColorAnimation { duration: root.paletteTransition } }
    Behavior on surfaceHover { ColorAnimation { duration: root.paletteTransition } }
    Behavior on border       { ColorAnimation { duration: root.paletteTransition } }
    Behavior on text         { ColorAnimation { duration: root.paletteTransition } }
    Behavior on paletteMuted { ColorAnimation { duration: root.paletteTransition } }
    Behavior on accent       { ColorAnimation { duration: root.paletteTransition } }
    Behavior on accentHover  { ColorAnimation { duration: root.paletteTransition } }
    Behavior on accentText   { ColorAnimation { duration: root.paletteTransition } }

    // ── METRICS ─────────────────────────────────────────────────────────────

    // The bar's scale. Ring chips, the resting island and the one-capsule
    // band are all one capsule tall.
    readonly property int capsuleHeight: SettingsService.barHeight
    readonly property int barTopMargin: SettingsService.barMargin
    readonly property int capsuleSpacing: 8

    // Exclusive zone: exactly what the bar paints. Hyprland adds `gaps_out`
    // below it, so reserving more leaves a larger top gap than on the other
    // edges.
    readonly property int barReserve: root.barTopMargin + root.capsuleHeight

    // Where the bar's input region ends: 8 px of slack under the capsules.
    readonly property int barBand: root.barReserve + 8

    // ── DESKTOP GRID ────────────────────────────────────────────────────────
    //
    // Widgets span whole cells. The gutter matches Hyprland's `gaps_out`.
    // A square is at least `desktopCell` and grows up to `desktopCellLargest`
    // so the board's margin is the same on all four sides. At the least, a
    // 4 × 2 block is 398 × 190.
    readonly property int desktopCell: 86
    readonly property int desktopCellLargest: 108
    readonly property int desktopGutter: 18
    readonly property int desktopStride: root.desktopCell + root.desktopGutter

    // ── CONTROL CENTRE GRID ─────────────────────────────────────────────────
    //
    // Up to 6 × 8 cells (`ControlsService.columns`, `rows`); one cell is one
    // toggle tile, and blocks span whole cells. A round button in the session
    // and shortcut blocks, and the gap between two: six across two cells.
    readonly property int centreColumns: 6
    readonly property int centreRows: 8
    readonly property int centreButton: 42
    readonly property int centreButtonGap: 8
    readonly property int centreCellWidth:
        Math.max(100, Math.min(180, SettingsService.centreCellWidth || 140))
    readonly property int centreCellHeight:
        Math.max(48, Math.min(88, SettingsService.centreCellHeight || 64))
    readonly property int centreGutter:
        Math.max(4, Math.min(24, SettingsService.centreSpacing || 12))
    readonly property int centreStrideX: root.centreCellWidth + root.centreGutter
    readonly property int centreStrideY: root.centreCellHeight + root.centreGutter

    // The pager strip (dots and chevrons) along the bottom of a paged block.
    readonly property int centrePagerLane: 18

    readonly property int panelPadding: SettingsService.islandPanelPadding > 0
        ? Math.max(8, Math.min(36, SettingsService.islandPanelPadding))
        : Math.max(16, Math.min(24, Math.round(20 * root.density)))
    readonly property int centrePadding: SettingsService.centrePadding > 0
        ? Math.max(8, Math.min(36, SettingsService.centrePadding))
        : root.panelPadding

    // A page the control centre opens into (sound): its heading, a
    // section's title, a row (a level or a choice), the gap between rows and
    // between sections, and the column every row's name takes, so every bar
    // on a page starts at the same place.
    readonly property int detailHeader: 38
    readonly property int detailTitle: 24
    readonly property int detailRow: 36
    readonly property int detailRowGap: 4
    readonly property int detailGap: 14
    readonly property int detailLabel: 128

    // The height of a titled section of `rows` rows, with its gap above.
    function detailSection(rows: int): int {
        return root.detailGap + root.detailTitle
            + rows * root.detailRow + Math.max(0, rows - 1) * root.detailRowGap
    }

    // ── MODULE CARDS ────────────────────────────────────────────────────────
    //
    // A module's detail (`ModuleCard`): the island's rim around it, its own
    // padding, a heading on a mark, then rows of one height — a limit, a fact,
    // a level or a choice — so every card has the same margins and one card
    // can be sized from its count of rows before it is built.
    readonly property int cardInset: 4
    readonly property int cardPadding: Math.max(12, Math.min(20, Math.round(16 * root.density)))
    readonly property int cardMark: 44
    readonly property int cardGap: 14
    readonly property int cardRow: 22
    readonly property int cardRowGap: 8
    // A segmented control's height, wherever it sits.
    readonly property int segmentHeight: 28
    readonly property int cardLabel: 84
    readonly property int cardWidth: 380
    // The one figure a heading may carry on its right.
    readonly property int cardFigure: 24

    // The height of a card with `rows` rows under its heading, and `extra`
    // pixels of anything taller than a row.
    function cardHeight(rows: int, extra: int): int {
        const body = rows * root.cardRow + Math.max(0, rows - 1) * root.cardRowGap + (extra ?? 0)
        return 2 * (root.cardInset + root.cardPadding) + root.cardMark
            + (body > 0 ? root.cardGap + body : 0)
    }

    // ── DOCK ────────────────────────────────────────────────────────────────
    //
    // Everything scales off the icon size. The margin matches `gaps_out`.
    readonly property int dockIcon: SettingsService.dockIconSize
    // Little room round the icons, so the icon is most of the dock.
    readonly property int dockPadding: 6
    readonly property int dockGap: root.capsuleSpacing
    readonly property int dockMargin: Math.max(0, Math.min(36, SettingsService.dockMargin))

    // The icons are centred across the dock; the running dot sits in the
    // padding on the screen-edge side. An icon is drawn `dockInset` inside its
    // square, so the dot clears both it and the rim.
    readonly property int dockDot: 4
    readonly property int dockInset: 1

    // The launcher button is a glyph narrower than an icon, so its square is
    // too: the mark with room either side, or it reads as a gap.
    readonly property int dockLauncher: Math.round(root.dockIcon * 0.7)
    readonly property int dockThickness: root.dockIcon + 2 * root.dockPadding

    // Screen-edge strip a hidden dock still listens on.
    readonly property int dockReveal: 4

    // Fixed width so a long window title does not stretch the menu.
    readonly property int dockMenuWidth: 250
    readonly property int dockMenuRow: 30
    readonly property int dockMenuPadding: 6

    readonly property int dockRadius: root.isMaterial3 ? 28
        : (root.isOled ? 16
            : (root.isT3Code ? 12
                : (root.isWindows11 ? 8 : (root.isMinimal ? 4 : root.desktopRadius))))

    // Hover scale when the dock does not magnify. Small enough that the
    // neighbours never move.
    readonly property real dockLift: 1.125


    // ── ON-SCREEN KEYBOARD ──────────────────────────────────────────────────

    // One key is a square of this side; wider keys are multiples of it.
    readonly property int oskKey: 46
    readonly property int oskFnKey: 32
    readonly property int oskGap: 5
    readonly property int oskPadding: 12
    readonly property int oskButton: 40

    // Magnifying, the icon under the pointer grows to this, and the swell
    // falls off over this many icons either side.
    readonly property real dockMagnify:
        Math.max(1.1, Math.min(2.2, (SettingsService.dockMagnifyScale || 170) / 100))
    readonly property real dockReach: 2.5

    readonly property real radiusFactor: SettingsService.uiRadius === "sharp" ? 0.65
        : (SettingsService.uiRadius === "soft" ? 1.2 : 1.0)
    // Matches Hyprland's `rounding`: widgets sit among windows.
    readonly property int desktopRadius: Math.max(4, Math.round(
        (root.isMaterial3 ? 28 : (root.isOled ? 14 : (root.isT3Code ? 10
            : (root.isMacOS ? 20 : (root.isWindows11 ? 8 : (root.isMinimal ? 6 : 22))))))
        * root.radiusFactor))
    // The screen's own corners, when they are rounded: the same curve.
    readonly property int screenRadius: SettingsService.screenCornerRadius > 0
        ? SettingsService.screenCornerRadius : root.desktopRadius

    readonly property int radiusSmall: Math.max(2, Math.round(
        (root.isMaterial3 ? 12 : (root.isOled ? 6 : (root.isT3Code ? 6
            : (root.isMacOS ? 7 : (root.isWindows11 ? 4 : (root.isMinimal ? 2 : 8))))))
        * root.radiusFactor))
    readonly property int radiusMedium: Math.max(3, Math.round(
        (root.isMaterial3 ? 20 : (root.isOled ? 10 : (root.isT3Code ? 8
            : (root.isMacOS ? 12 : (root.isWindows11 ? 6 : (root.isMinimal ? 4 : 12))))))
        * root.radiusFactor))
    readonly property int radiusLarge: Math.max(4, Math.round(
        (root.isMaterial3 ? 28 : (root.isOled ? 14 : (root.isT3Code ? 10
            : (root.isMacOS ? 18 : (root.isWindows11 ? 8 : (root.isMinimal ? 6 : 18))))))
        * root.radiusFactor))
    readonly property int radiusPill: 999

    // Corner radius for pictures, as a fraction of the box. They range from
    // 20 px to 58 px, and no fixed radius looks right at both ends.
    readonly property real pictureCorner: 0.24

    // Where the notch meets the screen edge.
    readonly property int radiusNotch: 6

    // ── FIXED COLOURS ───────────────────────────────────────────────────────
    //
    // For what can be told to keep one colour whatever the palette does (the
    // cursor, the sound bars); "palette" beside them is the accent.
    readonly property var fixedColours: [
        { id: "#000000", label: "Black" },
        { id: "#ffffff", label: "White" },
        { id: "#e5484d", label: "Red" },
        { id: "#f76b15", label: "Orange" },
        { id: "#f5c518", label: "Yellow" },
        { id: "#46a758", label: "Green" },
        { id: "#3b82f6", label: "Blue" },
        { id: "#8b5cf6", label: "Purple" },
        { id: "#e93d82", label: "Pink" }
    ]

    // ── SPECTRUM ────────────────────────────────────────────────────────────
    //
    // Sound bars along a screen edge, as they are placed: a bar
    // `spectrumBar` wide with `spectrumGap` between, reaching `spectrumReach`
    // in from the edge at full level and `spectrumFloor` in silence. Each strip
    // can change the three. Solid at the edge, fading to `spectrumTip` at the
    // end.
    readonly property int spectrumBar: 10
    readonly property int spectrumGap: 6
    readonly property int spectrumReach: 170
    readonly property int spectrumFloor: 3
    readonly property real spectrumBase: 0.95
    readonly property real spectrumTip: 0.25

    // cava reports linear amplitude; a fractional power keeps quiet passages
    // visible.
    readonly property real spectrumCurve: 0.55

    // ── SHADOW ──────────────────────────────────────────────────────────────
    //
    // Shared by Hyprland's `decoration:shadow` (CompositorService) and the
    // bar's own capsule shadow, so both sit at the same height. Only drawn
    // when the setting is on.
    readonly property int shadowRange: 14
    readonly property real shadowOpacity: 0.5
    readonly property color shadowColor: "#000000"

    // Bar only. A Gaussian is at half strength on the edge of its source
    // shape, while Hyprland's shadow is at full strength against the window;
    // blurring a slightly grown copy moves the half-way point outside the
    // capsule.
    readonly property int shadowSpread: 4

    // The bar's capsules are small and have open wallpaper on every side, so
    // the same reach reads much heavier. Scale the reach, keep the darkness.
    readonly property real shadowBarScale: 0.6
    readonly property int shadowBarRange: Math.round(root.shadowRange * root.shadowBarScale)
    readonly property int shadowBarSpread: Math.round(root.shadowSpread * root.shadowBarScale)

    // ── TYPOGRAPHY ──────────────────────────────────────────────────────────

    // Qt matches one family and never a list: a comma-separated stack names
    // no installed font, and fontconfig's default sans is drawn instead. Both
    // settings hold a stack, so Qt is handed the first family in it that
    // exists, or the generic name at the end when none of them do.
    readonly property var installedFonts: Qt.fontFamilies()

    function fontOf(stack: string): string {
        const names = stack.split(",")
        for (const name of names) {
            const family = name.trim()
            if (family !== "" && root.installedFonts.indexOf(family) !== -1)
                return family
        }
        return names[names.length - 1].trim()
    }

    readonly property string fontFamily: root.fontOf(SettingsService.fontFamily)
    readonly property string fontMono: root.fontOf(SettingsService.fontMono)

    // Type drawn very large: Inter's display cut, tighter and finer at that
    // size, when the family is Inter; any other family as it is.
    readonly property string fontDisplay: root.fontFamily === "Inter"
        ? root.fontOf("Inter Display, Inter") : root.fontFamily

    // Script face for the shell's own name, shipped with it.
    readonly property string fontSignature:
        root.fontOf(`Grape Nuts, Georgia, ${root.fontFamily}`)

    // Note bodies: handwriting unless switched off.
    readonly property string fontHand: SettingsService.notesHandwriting
        ? root.fontSignature : root.fontFamily

    readonly property real uiScale:
        Math.max(0.85, Math.min(1.30, (SettingsService.uiScale || 100) / 100))

    readonly property int fontSizeLabel: Math.round(10 * root.uiScale)
    readonly property int fontSizeSmall: Math.round(11 * root.uiScale)
    readonly property int fontSizeRegular: Math.round(13 * root.uiScale)
    readonly property int fontSizeMedium: Math.round(14 * root.uiScale)
    readonly property int fontSizeLarge: Math.round(16 * root.uiScale)

    // Desktop widgets are read from further away. `fontSizeDisplay` is for
    // faces that are a single number (the large clocks).
    readonly property int fontSizeWidget: 30
    readonly property int fontSizeDisplay: 68

    // ── MOTION ──────────────────────────────────────────────────────────────

    // Game mode stills the shell whatever the pace says: nothing morphs and
    // nothing loops while it is on.
    readonly property real motion: SettingsService.gameMode ? 0 : SettingsService.motionScale / 100
    readonly property bool lively: !SettingsService.gameMode
    // The shell's own shadows are blurred on the GPU, so game mode drops them
    // with the compositor's; the settings come back when it is off.
    readonly property bool barShadowShown: SettingsService.barShadow && !SettingsService.gameMode
    readonly property bool dockShadowShown: SettingsService.dockShadow && !SettingsService.gameMode

    readonly property var easingCurves: [
        { id: "OutCubic", label: "Smooth",  type: Easing.OutCubic },
        { id: "OutQuint", label: "Snappy",  type: Easing.OutQuint },
        { id: "OutBack",  label: "Springy", type: Easing.OutBack },
        { id: "Linear",   label: "Flat",    type: Easing.Linear }
    ]

    readonly property int easing: {
        const curve = root.easingCurves.find(entry => entry.id === SettingsService.motionCurve)
        return curve ? curve.type : Easing.OutCubic
    }

    // A preset writes `motionScale` and `motionCurve` together; there is no
    // stored preset key.
    readonly property var motionPresets: [
        { id: "smooth",  label: "Smooth",  scale: 100, curve: "OutCubic" },
        { id: "snappy",  label: "Snappy",  scale: 70,  curve: "OutQuint" },
        { id: "springy", label: "Springy", scale: 110, curve: "OutBack" },
        { id: "off",     label: "None",    scale: 0,   curve: "Linear" }
    ]

    function easingTypeOf(id: string): int {
        const curve = root.easingCurves.find(entry => entry.id === id)
        return curve ? curve.type : Easing.OutCubic
    }

    readonly property int durationFast: Math.round(140 * root.motion)
    readonly property int durationMedium: Math.round(200 * root.motion)
    readonly property int durationMorph: Math.round(380 * root.motion)

    // How long anything that screenshots the screen (lock, picker, capture)
    // waits after closing the island: the morph plus a couple of frames.
    readonly property int durationIslandGone: root.durationMorph + 40


    // ── CAPTURE ─────────────────────────────────────────────────────────────

    // Wash outside the selection. Neutral black: a tinted wash would recolour
    // the screenshot being cropped.
    readonly property color captureWash: "#99000000"

    readonly property int captureBarMargin: root.barTopMargin + 14

    // ── APPLICATION ─────────────────────────────────────────────────────────

    readonly property var tokens: [
        "background", "surface", "surfaceHover", "border", "text", "textMuted",
        "accent", "accentHover", "accentText", "red", "green", "yellow", "blue"
    ]

    // Returns exact 6-digit #rrggbb accent tokens derived from `hex`, or null
    // if `hex` is not a valid 6-digit hex colour.
    function accentHexFor(hex: string): var {
        if (!hex || !/^#[0-9a-fA-F]{6}$/.test(hex))
            return null
        const clean = hex.toLowerCase()
        const r = parseInt(clean.slice(1, 3), 16)
        const g = parseInt(clean.slice(3, 5), 16)
        const b = parseInt(clean.slice(5, 7), 16)
        const lin = c => {
            const s = c / 255
            return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4)
        }
        const lum = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
        const toHex = n => {
            const v = Math.max(0, Math.min(255, Math.round(n)))
            return (v < 16 ? "0" : "") + v.toString(16)
        }
        const hover = lum > 0.5
            ? `#${toHex(r * 0.85)}${toHex(g * 0.85)}${toHex(b * 0.85)}`
            : `#${toHex(r + (255 - r) * 0.18)}${toHex(g + (255 - g) * 0.18)}${toHex(b + (255 - b) * 0.18)}`
        const text = lum > 0.179 ? "#11111b" : "#ffffff"
        return { accent: clean, accentHover: hover, accentText: text }
    }

    function syncAccent(): void {
        const custom = root.accentHexFor(SettingsService.customAccent)
        if (custom) {
            root.accent = custom.accent
            root.accentHover = custom.accentHover
            root.accentText = custom.accentText
        } else {
            root.accent = root.paletteAccent
            root.accentHover = root.paletteAccentHover
            root.accentText = root.paletteAccentText
        }
    }

    readonly property Connections accentWatcher: Connections {
        target: SettingsService
        function onCustomAccentChanged(): void {
            root.syncAccent()
        }
    }

    Component.onCompleted: root.syncAccent()

    // Tokens a palette does not define keep their current value.
    function apply(colors: var, name: string): void {
        if (!colors)
            return
        if (name)
            root.activeName = name
        for (const token of root.tokens) {
            if (!colors[token])
                continue
            if (token === "textMuted")
                root.paletteMuted = colors[token]
            else if (token === "accent")
                root.paletteAccent = colors[token]
            else if (token === "accentHover")
                root.paletteAccentHover = colors[token]
            else if (token === "accentText")
                root.paletteAccentText = colors[token]
            else
                root[token] = colors[token]
        }
        root.syncAccent()
    }
}
