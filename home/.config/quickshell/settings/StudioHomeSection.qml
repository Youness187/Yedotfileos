// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S T U D I O   H O M E   S E C T I O N                                  │
// │   settings · live wallpaper studio, vibe presets and quick links         │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

import "../theme"
import "../services"
import "../components"

// The landing studio dashboard inside Settings: live wallpaper hero banner,
// current system aesthetics strip, one-click vibe presets, and quick jumps
// into the most-used customization sections.
SettingsSection {
    id: root

    // Bound by `SettingsPanel`'s page Loader.
    property string tab: ""

    signal openSection(string sectionId)
    signal panelRequested(string panel)

    property bool applySystemLayout: true

    readonly property var activeSystem:
        ThemeService.designSystemOf(SettingsService.designSystem)
        ?? SettingsService.designSystems[0]

    readonly property var presets: [
        {
            id: "spatial_midnight",
            name: "Spatial Midnight",
            tagline: "Deep slate & crisp depth",
            palette: "eclipse",
            shellMood: "spatial",
            surfaceStyle: "classic",
            uiBorderStyle: "subtle",
            uiRadius: "default",
            uiDensity: "comfortable"
        },
        {
            id: "aurora_studio",
            name: "Aurora Studio",
            tagline: "Luminous glass & glow",
            palette: "tokyo_night",
            shellMood: "aurora",
            surfaceStyle: "glass",
            uiBorderStyle: "accent",
            uiRadius: "soft",
            uiDensity: "comfortable"
        },
        {
            id: "arctic_liquid",
            name: "Arctic Liquid",
            tagline: "Frosted cool spacious pane",
            palette: "nord",
            shellMood: "frosted",
            surfaceStyle: "liquid",
            uiBorderStyle: "luminous",
            uiRadius: "soft",
            uiDensity: "spacious"
        },
        {
            id: "alabaster_light",
            name: "Alabaster Light",
            tagline: "Crisp light Orrery studio",
            palette: "zenith",
            shellMood: "frosted",
            surfaceStyle: "liquid",
            uiBorderStyle: "luminous",
            uiRadius: "default",
            uiDensity: "comfortable"
        },
        {
            id: "cyber_noir",
            name: "Cyber Noir",
            tagline: "OLED sharp high-contrast",
            palette: "cassini",
            shellMood: "obsidian",
            surfaceStyle: "classic",
            uiBorderStyle: "accent",
            uiRadius: "sharp",
            uiDensity: "compact"
        }
    ]

    readonly property var quickLinks: [
        {
            section: "appearance",
            icon: IconService.glyph("nav.appearance", "󰏘"),
            title: Tr.t("Appearance"),
            detail: Tr.t("Mood, wallpaper, palette & type")
        },
        {
            section: "icons",
            icon: IconService.glyph("nav.icons", "󰀻"),
            title: Tr.t("Icons"),
            detail: Tr.t("Icon packs, glyphs & overrides")
        },
        {
            section: "bar",
            icon: IconService.glyph("nav.bar", "󰧨"),
            title: Tr.t("Bar"),
            detail: Tr.t("Layout, style & workspaces")
        },
        {
            section: "launcher",
            icon: IconService.glyph("nav.launcher", "󰍉"),
            title: Tr.t("Launcher"),
            detail: Tr.t("Preview pane, sigils & clipboard")
        },
        {
            section: "windows",
            icon: IconService.glyph("nav.windows", "󰖯"),
            title: Tr.t("Windows"),
            detail: Tr.t("Gaps, glass, shadows & motion")
        },
        {
            section: "system",
            icon: IconService.glyph("nav.system", "󰍛"),
            title: Tr.t("System"),
            detail: Tr.t("Profiles, language & diagnostics")
        }
    ]

    readonly property string wallpaperUrl: {
        const path = WallpaperService.currentWallpaper ?? ""
        if (path === "")
            return ""
        return path.startsWith("file://") ? path : `file://${path}`
    }

    readonly property string activeMoodLabel: {
        const found = SettingsService.shellMoods.find(m => m.id === Theme.shellMood)
        return found ? Tr.t(found.label) : Theme.shellMood
    }

    readonly property string activeMotionLabel: {
        const match = Theme.motionPresets.find(
            row => row.scale === SettingsService.motionScale
                && row.curve === SettingsService.motionCurve)
        return match ? Tr.t(match.label) : Tr.t("Custom")
    }

    readonly property string activeSurfaceLabel: {
        const style = Theme.surfaceStyle
        if (style === "liquid") return Tr.t("Liquid")
        if (style === "glass") return Tr.t("Glass")
        return Tr.t("Classic")
    }

    function presetActive(preset: var): bool {
        return SettingsService.shellMood === preset.shellMood
            && SettingsService.surfaceStyle === preset.surfaceStyle
            && SettingsService.uiBorderStyle === preset.uiBorderStyle
            && SettingsService.uiRadius === preset.uiRadius
            && SettingsService.uiDensity === preset.uiDensity
            && ThemeService.activeId === preset.palette
            && SettingsService.customAccent === ""
    }

    function applyPreset(preset: var): void {
        SettingsService.set("shellMood", preset.shellMood)
        SettingsService.set("surfaceStyle", preset.surfaceStyle)
        SettingsService.set("uiBorderStyle", preset.uiBorderStyle)
        SettingsService.set("uiRadius", preset.uiRadius)
        SettingsService.set("uiDensity", preset.uiDensity)
        SettingsService.set("customAccent", "")
        ThemeService.setTheme(preset.palette)
        OsdService.requested("󰏘", Tr.t("Applied %1").arg(preset.name), -1)
    }

    function paletteOf(paletteId: string): var {
        return Palettes.byId(paletteId)
    }

    function previewGround(moodId: string): color {
        if (moodId === "aurora") return "#0d1220"
        if (moodId === "frosted") return "#151b28"
        if (moodId === "obsidian") return "#050507"
        return "#0b0d13"
    }

    // ── LIVE WALLPAPER HERO BANNER ──────────────────────────────────────────

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 196

        ClippingRectangle {
            id: heroClip

            anchors.fill: parent
            radius: Theme.radiusLarge
            color: Theme.island

            // Fallback spatial gradient when no wallpaper is active yet.
            Rectangle {
                anchors.fill: parent
                visible: heroWallpaper.status !== Image.Ready

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.island }
                    GradientStop { position: 0.55; color: Theme.surfaceElevated }
                    GradientStop { position: 1.0; color: Qt.tint(Theme.islandSurface, Theme.accentWash) }
                }
            }

            Image {
                id: heroWallpaper

                anchors.fill: parent
                source: root.wallpaperUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }

            // Directional dark scrim keeping foreground copy legible over any photo.
            Rectangle {
                anchors.fill: parent

                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(0.02, 0.03, 0.06, 0.24) }
                    GradientStop { position: 0.55; color: Qt.rgba(0.02, 0.03, 0.06, 0.58) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.02, 0.03, 0.06, 0.88) }
                }
            }

            // Accent atmospheric wash along bottom-left corner.
            Rectangle {
                anchors.fill: parent

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0.02, 0.03, 0.06, 0.72) }
                    GradientStop { position: 0.5; color: Qt.rgba(0.02, 0.03, 0.06, 0.25) }
                    GradientStop { position: 1.0; color: Qt.alpha(Theme.accent, 0.14) }
                }
            }

            // Content overlay.
            RowLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignBottom
                    spacing: 8

                    // Mood pill badge.
                    Rectangle {
                        implicitWidth: heroMoodRow.implicitWidth + 18
                        implicitHeight: 24
                        radius: Theme.radiusPill
                        color: Qt.rgba(0.04, 0.05, 0.09, 0.62)
                        border.color: Qt.alpha(Theme.accent, 0.55)
                        border.width: 1

                        Row {
                            id: heroMoodRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                height: 6
                                radius: 3
                                color: Theme.accent
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.activeMoodLabel.toUpperCase()
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.1
                                color: Theme.scrimText
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "yedotfileos Studio"
                        elide: Text.ElideRight
                        font.family: Theme.fontDisplay
                        font.pixelSize: Math.round(30 * Theme.uiScale)
                        font.weight: Font.DemiBold
                        font.letterSpacing: -0.4
                        color: Theme.scrimText
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        HeroMetaPill {
                            icon: "󰏘"
                            text: Tr.t(Theme.activeName)
                        }

                        HeroMetaPill {
                            icon: "󰕮"
                            text: root.activeSurfaceLabel
                        }

                        HeroMetaPill {
                            visible: SettingsService.gameMode
                            icon: "󰺵"
                            text: Tr.t("Game mode · Off")
                            clickable: true
                            onClicked: {
                                SettingsService.set("gameMode", false)
                                OsdService.requested("󰺵", Tr.t("Game mode off"), -1)
                            }
                        }

                        Item { Layout.fillWidth: true }
                    }
                }

                // Quick actions anchored bottom-right.
                RowLayout {
                    Layout.alignment: Qt.AlignBottom | Qt.AlignRight
                    spacing: 8

                    PillButton {
                        text: WallpaperService.scanning ? Tr.t("Scanning…") : Tr.t("Reload")
                        icon: "󰑐"
                        implicitHeight: 32
                        horizontalPadding: 14
                        enabled: !WallpaperService.scanning
                        onClicked: {
                            WallpaperService.scan()
                            ThemeService.reloadAdaptiveColors()
                        }
                    }

                    PillButton {
                        text: Tr.t("Wallpapers")
                        icon: "󰏘"
                        active: true
                        implicitHeight: 32
                        horizontalPadding: 16
                        onClicked: root.panelRequested("appearance")
                    }
                }
            }
        }

        // Crisp outer rim + top specular line rendered above the clipped photo.
        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusLarge
            color: "transparent"
            border.color: Theme.borderIn(QsWindow.window)
            border.width: Theme.borderWidth
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: Theme.borderWidth
            anchors.leftMargin: Math.max(14, Theme.radiusLarge * 0.85)
            anchors.rightMargin: Math.max(14, Theme.radiusLarge * 0.85)
            height: 1
            color: Qt.rgba(1, 1, 1, 0.28)
        }
    }

    // ── LIVE STATUS STRIP ───────────────────────────────────────────────────

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        StatusPillCard {
            Layout.fillWidth: true
            eyebrow: Tr.t("SYSTEM")
            value: root.activeSystem.shortLabel
            detail: Tr.t(root.activeSystem.badge)
            icon: root.activeSystem.icon
            showAccentDot: true
        }

        StatusPillCard {
            Layout.fillWidth: true
            eyebrow: Tr.t("MOOD")
            value: root.activeMoodLabel
            detail: SettingsService.gameMode
                ? Tr.t("Game mode override") : Tr.t("Shell atmosphere")
            icon: "󰖨"
        }

        StatusPillCard {
            Layout.fillWidth: true
            eyebrow: Tr.t("PALETTE")
            value: Tr.t(Theme.activeName)
            detail: SettingsService.customAccent !== ""
                ? SettingsService.customAccent.toUpperCase() : Tr.t("Palette accent")
            icon: "󰏘"
            showAccentDot: true
        }

        StatusPillCard {
            Layout.fillWidth: true
            eyebrow: Tr.t("MOTION")
            value: root.activeMotionLabel
            detail: Tr.t("%1% · %2 bar")
                .arg(SettingsService.motionScale)
                .arg(SettingsService.barStyle)
            icon: "󰓅"
        }
    }

    // ── THEME SYSTEMS (FULL OS DESIGN LANGUAGES) ────────────────────────────

    SettingGroup {
        title: Tr.t("Theme systems")
        note: Tr.t("Complete OS design languages — Material 3 Expressive, T3 Code, True OLED, macOS Sequoia, Windows 11 Fluent, Spatial OS and Minimal Mono.")

        SettingRow {
            label: Tr.t("Include bar & dock layout")
            reading: root.applySystemLayout
                ? Tr.t("Full transformation") : Tr.t("Style & controls only")

            ToggleSwitch {
                checked: root.applySystemLayout
                onToggled: checked => root.applySystemLayout = checked
            }
        }

        SettingBlock {
            Flow {
                id: systemFlow

                Layout.fillWidth: true
                spacing: 10

                readonly property int columns: systemFlow.width >= 780 ? 3 : 2
                readonly property int tileWidth: Math.max(
                    210,
                    Math.floor((systemFlow.width - (systemFlow.columns - 1) * systemFlow.spacing)
                        / systemFlow.columns))

                Repeater {
                    model: SettingsService.designSystems

                    delegate: Rectangle {
                        id: systemCard

                        required property var modelData
                        readonly property bool active:
                            SettingsService.designSystem === systemCard.modelData.id
                        readonly property bool featured: systemCard.modelData.featured === true
                        readonly property var pal: root.paletteOf(systemCard.modelData.palette)
                        readonly property var palColors: systemCard.pal?.colors ?? null
                        readonly property color sysAccent: systemCard.palColors?.accent ?? Theme.accent
                        readonly property color sysBg: systemCard.palColors?.background ?? Theme.island
                        readonly property color sysSurface: systemCard.palColors?.surface ?? Theme.islandSurface
                        readonly property color sysText: systemCard.palColors?.text ?? Theme.text
                        readonly property int sysRadius: systemCard.modelData.id === "material3" ? 16
                            : (systemCard.modelData.id === "t3code" ? 6
                                : (systemCard.modelData.id === "oled" ? 10
                                    : (systemCard.modelData.id === "windows11" ? 5
                                        : (systemCard.modelData.id === "minimal" ? 3 : 10))))

                        width: systemFlow.tileWidth
                        implicitHeight: systemCol.implicitHeight + 22
                        radius: Theme.radiusLarge
                        color: systemCard.active
                            ? (Theme.isMaterial3 ? Theme.m3SecondaryContainer : Theme.surfaceElevated)
                            : Theme.surfaceIn(QsWindow.window)
                        border.color: systemCard.active
                            ? Theme.accent
                            : (systemMouse.containsMouse
                                ? Qt.alpha(Theme.accent, 0.65)
                                : (systemCard.featured ? Qt.alpha(systemCard.sysAccent, 0.48) : Theme.borderIn(QsWindow.window)))
                        border.width: systemCard.active || systemCard.featured ? 2 : Theme.borderWidth

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                        MouseArea {
                            id: systemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ThemeService.applyDesignSystem(
                                systemCard.modelData.id, root.applySystemLayout)
                        }

                        ColumnLayout {
                            id: systemCol

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 11
                            spacing: 9

                            // Live miniature UI diorama matching this design system's anatomy.
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 82
                                radius: systemCard.sysRadius
                                color: systemCard.modelData.id === "oled" ? "#000000" : systemCard.sysBg
                                border.color: systemCard.modelData.id === "oled" ? "#26262e"
                                    : (systemCard.modelData.id === "t3code" ? "#27272a"
                                        : Qt.alpha(systemCard.sysAccent, systemCard.featured ? 0.55 : 0.25))
                                border.width: 1

                                // Mini T3 Code icon badge at top-left.
                                Text {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.margins: 6
                                    visible: systemCard.modelData.id === "t3code"
                                    text: ""
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: systemCard.sysAccent
                                }

                                // Mini bar silhouette.
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.topMargin: systemCard.modelData.barStyle === "bezel" ? 0 : 7
                                    width: systemCard.modelData.barStyle === "bezel"
                                        ? parent.width - 2 : Math.min(parent.width - 22, 92)
                                    height: 10
                                    radius: systemCard.modelData.barStyle === "bezel" ? 0 : 5
                                    color: systemCard.sysSurface
                                    border.color: Qt.alpha(systemCard.sysText, 0.14)
                                    border.width: 1

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 24
                                        height: 4
                                        radius: 2
                                        color: systemCard.sysAccent
                                    }
                                }

                                // Mini card + authentic toggle + slider mockup.
                                RowLayout {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: 2
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    // Mini toggle switch.
                                    Rectangle {
                                        Layout.preferredWidth: systemCard.modelData.id === "material3" ? 30 : 24
                                        Layout.preferredHeight: systemCard.modelData.id === "material3" ? 16 : 12
                                        radius: height / 2
                                        color: systemCard.sysAccent

                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.rightMargin: 2
                                            width: parent.height - 4
                                            height: width
                                            radius: width / 2
                                            color: systemCard.modelData.id === "macos"
                                                ? "#ffffff" : (systemCard.palColors?.accentText ?? Theme.accentText)
                                        }
                                    }

                                    // Mini slider (segmented for M3 Expressive!).
                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 14

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width * 0.56
                                            height: systemCard.modelData.id === "material3" ? 7 : 4
                                            radius: height / 2
                                            color: systemCard.sysAccent
                                        }

                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width * (systemCard.modelData.id === "material3" ? 0.34 : 0.44)
                                            height: systemCard.modelData.id === "material3" ? 7 : 4
                                            radius: height / 2
                                            color: Qt.alpha(systemCard.sysText, 0.22)
                                        }

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: parent.width * 0.59
                                            width: systemCard.modelData.id === "material3" ? 3 : 9
                                            height: systemCard.modelData.id === "material3" ? 13 : 9
                                            radius: systemCard.modelData.id === "material3" ? 1.5 : 4.5
                                            color: systemCard.modelData.id === "macos"
                                                ? "#ffffff" : systemCard.sysAccent
                                        }
                                    }
                                }

                                // Mini dock / taskbar silhouette.
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottomMargin: systemCard.modelData.id === "windows11" ? 3 : 6
                                    visible: systemCard.modelData.dockEnabled
                                    width: systemCard.modelData.id === "windows11" ? 74 : 58
                                    height: 11
                                    radius: systemCard.modelData.id === "windows11" ? 3 : 5.5
                                    color: systemCard.sysSurface
                                    border.color: Qt.alpha(systemCard.sysText, 0.14)
                                    border.width: 1

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Repeater {
                                            model: systemCard.pal?.swatches ?? []

                                            Rectangle {
                                                required property string modelData
                                                width: 6
                                                height: 6
                                                radius: systemCard.modelData.id === "windows11" ? 1.5 : 3
                                                color: modelData
                                            }
                                        }
                                    }
                                }

                                // Featured / Active corner badge.
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 6
                                    visible: systemCard.active || systemCard.featured
                                    implicitWidth: badgeText.implicitWidth + 10
                                    implicitHeight: 16
                                    radius: Theme.radiusPill
                                    color: systemCard.active ? systemCard.sysAccent : Qt.alpha(systemCard.sysAccent, 0.22)
                                    border.color: Qt.alpha(systemCard.sysAccent, 0.65)
                                    border.width: 1

                                    Text {
                                        id: badgeText
                                        anchors.centerIn: parent
                                        text: systemCard.active ? Tr.t("ACTIVE") : Tr.t("FLAGSHIP")
                                        font.family: Theme.fontMono
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                        color: systemCard.active
                                            ? (systemCard.palColors?.accentText ?? Theme.accentText)
                                            : systemCard.sysAccent
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 7

                                Text {
                                    text: systemCard.modelData.icon
                                    font.family: Theme.fontMono
                                    font.pixelSize: 15
                                    color: systemCard.active ? Theme.accent : systemCard.sysAccent
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: Tr.t(systemCard.modelData.name)
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeRegular
                                    font.weight: Font.DemiBold
                                    color: systemCard.active ? Theme.accent : Theme.text
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: Tr.t(systemCard.modelData.tagline)
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                color: Theme.textMuted
                            }
                        }
                    }
                }
            }
        }
    }

    // ── VIBE PRESETS ────────────────────────────────────────────────────────

    SettingGroup {
        bare: true
        title: Tr.t("Vibe presets")
        note: Tr.t("One-click desktop themes pairing shell mood, surface material, borders, corners, density and palette.")

        Flow {
            id: presetFlow

            Layout.fillWidth: true
            spacing: 10

            readonly property int columns: presetFlow.width >= 760 ? 5 : 3
            readonly property int tileWidth: Math.max(
                148,
                Math.floor((presetFlow.width - (presetFlow.columns - 1) * presetFlow.spacing)
                    / presetFlow.columns))

            Repeater {
                model: root.presets

                delegate: Rectangle {
                    id: presetCard

                    required property var modelData
                    readonly property var pal: root.paletteOf(presetCard.modelData.palette)
                    readonly property var palColors: presetCard.pal?.colors ?? null
                    readonly property color swatchAccent: presetCard.palColors?.accent ?? Theme.accent
                    readonly property color swatchBg: presetCard.palColors?.background ?? root.previewGround(presetCard.modelData.shellMood)
                    readonly property bool active: root.presetActive(presetCard.modelData)

                    width: presetFlow.tileWidth
                    implicitHeight: presetCol.implicitHeight + 20
                    radius: Theme.radiusLarge
                    color: presetCard.active
                        ? Theme.surfaceElevated : Theme.surfaceIn(QsWindow.window)
                    border.color: presetCard.active
                        ? Theme.accent
                        : (presetMouse.containsMouse
                            ? Qt.alpha(Theme.accent, 0.55) : Theme.borderIn(QsWindow.window))
                    border.width: presetCard.active ? 2 : Theme.borderWidth

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    // Subtle wash overlay.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: presetCard.border.width
                        radius: Math.max(0, presetCard.radius - presetCard.border.width)

                        gradient: Gradient {
                            GradientStop {
                                position: 0.0
                                color: presetCard.active
                                    ? Theme.accentWash : Theme.cardWashTop
                            }
                            GradientStop { position: 1.0; color: Theme.cardWashBottom }
                        }
                    }

                    // Specular top edge.
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: presetCard.border.width
                        anchors.leftMargin: Math.max(10, presetCard.radius * 0.7)
                        anchors.rightMargin: Math.max(10, presetCard.radius * 0.7)
                        height: 1
                        color: presetCard.active ? Qt.alpha(Theme.accent, 0.55) : Theme.specularLine
                    }

                    MouseArea {
                        id: presetMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.applyPreset(presetCard.modelData)
                    }

                    ColumnLayout {
                        id: presetCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 9

                        // Mini mood + palette preview strip.
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            radius: Theme.radiusSmall
                            color: presetCard.swatchBg
                            border.color: presetCard.modelData.uiBorderStyle === "accent"
                                ? Qt.alpha(presetCard.swatchAccent, 0.65)
                                : (presetCard.modelData.uiBorderStyle === "luminous"
                                    ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.12))
                            border.width: 1

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: Math.max(0, parent.radius - 1)

                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 1.0; color: Qt.alpha(presetCard.swatchAccent, 0.22) }
                                }
                            }

                            // Mini bar capsule at top.
                            Rectangle {
                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.topMargin: 7
                                width: Math.min(parent.width - 20, 68)
                                height: 9
                                radius: presetCard.modelData.uiRadius === "sharp" ? 2 : 5
                                color: presetCard.palColors?.surface ?? root.previewGround(presetCard.modelData.shellMood)
                                border.color: Qt.alpha(presetCard.swatchAccent, 0.45)
                                border.width: 1
                            }

                            // Colour swatch row.
                            Row {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.margins: 8
                                spacing: 4

                                Repeater {
                                    model: presetCard.pal?.swatches ?? []

                                    Rectangle {
                                        required property string modelData
                                        width: 10
                                        height: 10
                                        radius: presetCard.modelData.uiRadius === "sharp" ? 2 : 5
                                        color: modelData
                                        border.color: Qt.rgba(0, 0, 0, 0.2)
                                        border.width: 1
                                    }
                                }
                            }

                            // Active checkmark badge.
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                anchors.margins: 6
                                visible: presetCard.active
                                width: 18
                                height: 18
                                radius: 9
                                color: Theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰄬"
                                    font.family: Theme.fontMono
                                    font.pixelSize: 10
                                    color: Theme.accentText
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: Tr.t(presetCard.modelData.name)
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.DemiBold
                                color: presetCard.active ? Theme.accent : Theme.text
                            }

                            Text {
                                Layout.fillWidth: true
                                text: Tr.t(presetCard.modelData.tagline)
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                                color: Theme.textMuted
                            }
                        }

                        Rectangle {
                            implicitWidth: moodTag.implicitWidth + 12
                            implicitHeight: 18
                            radius: Theme.radiusPill
                            color: presetCard.active
                                ? Theme.accentWashStrong : Theme.surfaceHoverIn(QsWindow.window)

                            Text {
                                id: moodTag
                                anchors.centerIn: parent
                                text: `${presetCard.modelData.shellMood} · ${presetCard.modelData.surfaceStyle}`
                                font.family: Theme.fontMono
                                font.pixelSize: 8
                                color: presetCard.active ? Theme.accent : Theme.textMuted
                            }
                        }
                    }
                }
            }
        }
    }

    // ── QUICK CUSTOMISE (3 × 2 GRID) ────────────────────────────────────────

    SettingGroup {
        bare: true
        title: Tr.t("Quick customise")
        note: Tr.t("Jump straight to the controls that shape the desktop most.")

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: root.quickLinks

                delegate: Rectangle {
                    id: linkCard

                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: linkRow.implicitHeight + 24
                    radius: Theme.radiusLarge
                    color: linkMouse.containsMouse
                        ? Theme.surfaceElevated : Theme.surfaceIn(QsWindow.window)
                    border.color: linkMouse.containsMouse
                        ? Qt.alpha(Theme.accent, 0.55) : Theme.borderIn(QsWindow.window)
                    border.width: Theme.borderWidth

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: linkCard.border.width
                        radius: Math.max(0, linkCard.radius - linkCard.border.width)

                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.cardWashTop }
                            GradientStop { position: 1.0; color: Theme.cardWashBottom }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: linkCard.border.width
                        anchors.leftMargin: Math.max(10, linkCard.radius * 0.7)
                        anchors.rightMargin: Math.max(10, linkCard.radius * 0.7)
                        height: 1
                        color: Theme.specularLine
                    }

                    MouseArea {
                        id: linkMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openSection(linkCard.modelData.section)
                    }

                    RowLayout {
                        id: linkRow

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 14
                        anchors.rightMargin: 12
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            Layout.alignment: Qt.AlignVCenter
                            radius: Theme.radiusMedium
                            color: linkMouse.containsMouse ? Theme.accentWashStrong : Theme.accentWash
                            border.color: Qt.alpha(Theme.accent, linkMouse.containsMouse ? 0.55 : 0.28)
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                            Text {
                                anchors.centerIn: parent
                                text: linkCard.modelData.icon
                                font.family: Theme.fontMono
                                font.pixelSize: Math.round(16 * Theme.iconScale)
                                color: Theme.accent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: linkCard.modelData.title
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeRegular
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }

                            Text {
                                Layout.fillWidth: true
                                text: linkCard.modelData.detail
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLabel
                                color: Theme.textMuted
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            text: "󰅂"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: linkMouse.containsMouse ? Theme.accent : Theme.textMuted

                            Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                        }
                    }
                }
            }
        }
    }

    // ── LOCAL HELPERS ───────────────────────────────────────────────────────

    component HeroMetaPill: Rectangle {
        id: metaPill

        property string icon: ""
        property string text: ""
        property bool clickable: false

        signal clicked()

        implicitWidth: metaRow.implicitWidth + 16
        implicitHeight: 24
        radius: Theme.radiusPill
        color: metaPill.clickable && metaMouse.containsMouse
            ? Qt.rgba(0.14, 0.16, 0.24, 0.85) : Qt.rgba(0.05, 0.06, 0.10, 0.58)
        border.color: metaPill.clickable && metaMouse.containsMouse
            ? Theme.accent : Qt.rgba(1, 1, 1, 0.18)
        border.width: 1

        MouseArea {
            id: metaMouse
            anchors.fill: parent
            enabled: metaPill.clickable
            hoverEnabled: metaPill.clickable
            cursorShape: metaPill.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: metaPill.clicked()
        }

        Row {
            id: metaRow
            anchors.centerIn: parent
            spacing: 5

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: metaPill.icon !== ""
                text: metaPill.icon
                font.family: Theme.fontMono
                font.pixelSize: 11
                color: Theme.accent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: metaPill.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLabel
                color: Theme.scrimText
            }
        }
    }

    component StatusPillCard: Rectangle {
        id: statCard

        property string eyebrow: ""
        property string value: ""
        property string detail: ""
        property string icon: ""
        property bool showAccentDot: false

        implicitHeight: statCol.implicitHeight + 22
        radius: Theme.radiusLarge
        color: Theme.surfaceIn(QsWindow.window)
        border.color: Theme.borderIn(QsWindow.window)
        border.width: Theme.borderWidth

        Rectangle {
            anchors.fill: parent
            anchors.margins: statCard.border.width
            visible: Theme.useSpecularChrome
            radius: Math.max(0, statCard.radius - statCard.border.width)

            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.cardWashTop }
                GradientStop { position: 1.0; color: Theme.cardWashBottom }
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: statCard.border.width
            anchors.leftMargin: Math.max(10, Math.min(statCard.radius * 0.7, 22))
            anchors.rightMargin: Math.max(10, Math.min(statCard.radius * 0.7, 22))
            height: 1
            visible: Theme.useSpecularChrome
            color: Theme.specularLine
        }

        ColumnLayout {
            id: statCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: statCard.eyebrow
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.9
                    color: Theme.textMuted
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: statCard.icon !== ""
                    text: statCard.icon
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    color: Theme.accent
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    visible: statCard.showAccentDot
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4
                    color: Theme.accent
                }

                Text {
                    Layout.fillWidth: true
                    text: statCard.value
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeRegular
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
            }

            Text {
                Layout.fillWidth: true
                text: statCard.detail
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                color: Theme.textMuted
            }
        }
    }
}
