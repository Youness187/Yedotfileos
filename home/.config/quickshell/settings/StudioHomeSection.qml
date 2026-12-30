// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S T U D I O   H O M E   S E C T I O N                                  │
// │   settings · live wallpaper studio, quick setup and theme systems        │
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
// dismissible first-run quick setup card, current system aesthetics strip,
// canonical OS theme systems picker, and quick jumps into settings sections.
SettingsSection {
    id: root

    // Bound by `SettingsPanel`'s page Loader.
    property string tab: ""

    signal openSection(string sectionId)
    signal openTab(string sectionId, string tabId)
    signal panelRequested(string panel)

    property bool applySystemLayout: true

    readonly property var activeSystem:
        ThemeService.designSystemOf(SettingsService.designSystem)
        ?? SettingsService.designSystems[0]

    readonly property bool setupKeyboardReady:
        KeyboardService.layout !== ""
        || Boolean(SettingsService.keyboard && SettingsService.keyboard["input:kb_layout"])
    readonly property string setupKeyboardReading:
        KeyboardService.layout !== ""
            ? `${KeyboardService.shortCode} · ${KeyboardService.layout}`
            : (SettingsService.keyboard && SettingsService.keyboard["input:kb_layout"]
                ? String(SettingsService.keyboard["input:kb_layout"])
                : Tr.t("Configure layout and repeat"))
    readonly property int setupDisplayLayoutCount:
        Object.keys(SettingsService.displayLayouts ?? ({})).length
    readonly property bool setupDisplaysReady: MonitorService.monitors.length > 0
    readonly property string setupDisplaysReading:
        root.setupDisplayLayoutCount > 0
            ? Tr.t("%1 connected · %2 custom layout(s)")
                .arg(MonitorService.monitors.length)
                .arg(root.setupDisplayLayoutCount)
            : Tr.t("%1 connected").arg(MonitorService.monitors.length)
    readonly property string setupBrowserName:
        DefaultsService.roleOf("browser")?.currentApp?.name || Tr.t("Not set")
    readonly property string setupFilesName:
        DefaultsService.roleOf("files")?.currentApp?.name || Tr.t("Not set")
    readonly property bool setupDefaultsReady:
        Boolean(DefaultsService.roleOf("browser")?.currentApp?.name)
        && Boolean(DefaultsService.roleOf("files")?.currentApp?.name)
    readonly property bool setupThemeReady:
        Boolean(SettingsService.designSystem) && Theme.activeName !== ""
    readonly property int healthIssues: HealthService.loaded
        ? Number(HealthService.summary.warn ?? 0) + Number(HealthService.summary.missing ?? 0)
        : 0
    readonly property bool setupHealthReady: HealthService.loaded && root.healthIssues === 0
    readonly property string setupHardwareReading: {
        const capability = HealthService.capabilities || {}
        const device = capability.batteryDetected ? Tr.t("laptop") : Tr.t("desktop/unknown")
        const count = capability.monitorCount
        const display = count === null || count === undefined
            ? Tr.t("displays unknown") : Tr.t("%1 display(s)").arg(count)
        return `${device} · ${display}`
    }
    readonly property int setupReadyCount:
        (root.setupKeyboardReady ? 1 : 0)
        + (root.setupDisplaysReady ? 1 : 0)
        + (root.setupDefaultsReady ? 1 : 0)
        + (root.setupThemeReady ? 1 : 0)
        + (root.setupHealthReady ? 1 : 0)
    readonly property string setupHealthReading: HealthService.loaded
        ? `${root.healthIssues === 0
            ? Tr.t("All %1 checks OK").arg(HealthService.summary.total ?? 0)
            : Tr.t("%1 OK · %2 warn · %3 missing")
                .arg(HealthService.summary.ok ?? 0)
                .arg(HealthService.summary.warn ?? 0)
                .arg(HealthService.summary.missing ?? 0)} · ${root.setupHardwareReading}`
        : Tr.t("Shortcuts, hardware and dependency checks")

    Component.onCompleted: {
        if (!SettingsService.onboardingDismissed && !HealthService.loaded && !HealthService.loading)
            HealthService.refresh()
    }

    readonly property var quickLinks: [
        {
            section: "appearance",
            tab: "wallpaper",
            icon: IconService.glyph("nav.appearance", "󰏘"),
            title: Tr.t("Appearance"),
            detail: Tr.t("Atmosphere, wallpaper, palette & type")
        },
        {
            section: "icons",
            tab: "",
            icon: IconService.glyph("nav.icons", "󰀻"),
            title: Tr.t("Icons"),
            detail: Tr.t("Icon packs, glyphs & overrides")
        },
        {
            section: "bar",
            tab: "",
            icon: IconService.glyph("nav.bar", "󰧨"),
            title: Tr.t("Bar"),
            detail: Tr.t("Layout, style & workspaces")
        },
        {
            section: "dock",
            tab: "",
            icon: IconService.glyph("nav.dock", "󱂩"),
            title: Tr.t("Dock"),
            detail: Tr.t("Pinned apps, edge & magnify")
        },
        {
            section: "launcher",
            tab: "",
            icon: IconService.glyph("nav.launcher", "󰍉"),
            title: Tr.t("Launcher"),
            detail: Tr.t("Modes, preview pane & clipboard")
        },
        {
            section: "defaults",
            tab: "",
            icon: IconService.glyph("nav.defaults", "󰣆"),
            title: Tr.t("Default Apps"),
            detail: Tr.t("Browser, files, terminal & media")
        },
        {
            section: "windows",
            tab: "",
            icon: IconService.glyph("nav.windows", "󰖯"),
            title: Tr.t("Windows"),
            detail: Tr.t("Gaps, glass, shadows & motion")
        },
        {
            section: "keys",
            tab: "",
            icon: IconService.glyph("nav.keys", "󰌌"),
            title: Tr.t("Keys"),
            detail: Tr.t("Shell & Hyprland shortcuts")
        },
        {
            section: "system",
            tab: "",
            icon: IconService.glyph("nav.system", "󰍛"),
            title: Tr.t("System & Health"),
            detail: Tr.t("Profiles, recovery, health & machine")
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

    function paletteOf(paletteId: string): var {
        return Palettes.byId(paletteId)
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
                            text: Tr.t("Game mode active · Open menu")
                            clickable: true
                            onClicked: root.panelRequested("session")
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

    // ── FIRST-RUN QUICK SETUP ───────────────────────────────────────────────

    Rectangle {
        id: quickSetupCard

        Layout.fillWidth: true
        visible: !SettingsService.onboardingDismissed
        implicitHeight: setupCol.implicitHeight + 28
        radius: Theme.radiusLarge
        color: Theme.surfaceIn(QsWindow.window)
        border.color: Qt.alpha(Theme.accent, 0.35)
        border.width: Theme.borderWidth

        Rectangle {
            anchors.fill: parent
            anchors.margins: quickSetupCard.border.width
            visible: Theme.useSpecularChrome
            radius: Math.max(0, quickSetupCard.radius - quickSetupCard.border.width)

            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.accentWash }
                GradientStop { position: 0.45; color: Theme.cardWashTop }
                GradientStop { position: 1.0; color: Theme.cardWashBottom }
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: quickSetupCard.border.width
            anchors.leftMargin: Math.max(12, quickSetupCard.radius * 0.75)
            anchors.rightMargin: Math.max(12, quickSetupCard.radius * 0.75)
            height: 1
            visible: Theme.useSpecularChrome
            color: Theme.specularLine
        }

        ColumnLayout {
            id: setupCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: Theme.radiusMedium
                    color: Theme.accentWashStrong
                    border.color: Qt.alpha(Theme.accent, 0.45)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰓅"
                        font.family: Theme.fontMono
                        font.pixelSize: 14
                        color: Theme.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: Tr.t("Quick setup")
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeRegular
                        font.weight: Font.DemiBold
                        color: Theme.text
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Tr.t("Follow the 5 essentials for Yedotfileos v2.0.0")
                        elide: Text.ElideRight
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLabel
                        color: Theme.textMuted
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: progressBadgeRow.implicitWidth + 16
                    implicitHeight: 24
                    radius: Theme.radiusPill
                    color: Qt.alpha(
                        root.setupReadyCount === 5 ? Theme.indicatorGood : Theme.accent,
                        0.14)
                    border.color: Qt.alpha(
                        root.setupReadyCount === 5 ? Theme.indicatorGood : Theme.accent,
                        0.45)
                    border.width: 1

                    Row {
                        id: progressBadgeRow
                        anchors.centerIn: parent
                        spacing: 6

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: root.setupReadyCount === 5
                                ? Theme.indicatorGood : Theme.accent
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Tr.t("%1 / 5 ready").arg(root.setupReadyCount)
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                            font.weight: Font.DemiBold
                            color: root.setupReadyCount === 5
                                ? Theme.indicatorGood : Theme.accent
                        }
                    }
                }

                PillButton {
                    text: Tr.t("Finish setup")
                    active: root.setupReadyCount === 5
                    implicitHeight: 26
                    onClicked: SettingsService.set("onboardingDismissed", true)
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.borderIn(QsWindow.window)
            }

            SetupRow {
                icon: IconService.glyph("nav.input", "󰍽")
                label: Tr.t("1. Keyboard & Input")
                reading: root.setupKeyboardReading
                statusColor: root.setupKeyboardReady ? Theme.indicatorGood : Theme.indicatorWarn
                statusLabel: root.setupKeyboardReady ? Tr.t("Ready") : Tr.t("Needs setup")

                PillButton {
                    text: Tr.t("Open")
                    implicitHeight: 26
                    onClicked: root.openTab("input", "keyboard")
                }
            }

            SetupRow {
                icon: IconService.glyph("nav.monitors", "󰍹")
                label: Tr.t("2. Displays & Per-Monitor Layout")
                reading: root.setupDisplaysReading
                statusColor: root.setupDisplaysReady ? Theme.indicatorGood : Theme.indicatorWarn
                statusLabel: root.setupDisplaysReady ? Tr.t("Ready") : Tr.t("Pending")

                PillButton {
                    text: Tr.t("Open")
                    implicitHeight: 26
                    onClicked: root.openTab("monitors", "")
                }
            }

            SetupRow {
                icon: IconService.glyph("nav.defaults", "󰣆")
                label: Tr.t("3. Default Browser & File Manager")
                reading: `${root.setupBrowserName} · ${root.setupFilesName}`
                statusColor: root.setupDefaultsReady ? Theme.indicatorGood : Theme.indicatorWarn
                statusLabel: root.setupDefaultsReady ? Tr.t("Ready") : Tr.t("Needs setup")

                PillButton {
                    text: Tr.t("Open")
                    implicitHeight: 26
                    onClicked: root.openTab("defaults", "")
                }
            }

            SetupRow {
                icon: IconService.glyph("nav.appearance", "󰏘")
                label: Tr.t("4. Theme & Design System")
                reading: `${root.activeSystem.shortLabel} · ${Tr.t(Theme.activeName)}`
                statusColor: root.setupThemeReady ? Theme.indicatorGood : Theme.indicatorWarn
                statusLabel: root.setupThemeReady ? Tr.t("Ready") : Tr.t("Needs setup")

                PillButton {
                    text: Tr.t("Open")
                    implicitHeight: 26
                    onClicked: root.openTab("appearance", "wallpaper")
                }
            }

            SetupRow {
                icon: IconService.glyph("nav.keys", "󰌌")
                label: Tr.t("5. Keybindings & Feature Health")
                reading: root.setupHealthReading
                statusColor: !HealthService.loaded
                    ? Theme.textMuted
                    : (root.healthIssues === 0 ? Theme.indicatorGood : Theme.indicatorWarn)
                statusLabel: !HealthService.loaded
                    ? Tr.t("Unchecked")
                    : (root.healthIssues === 0
                        ? Tr.t("Ready")
                        : Tr.t("%1 to review").arg(root.healthIssues))

                RowLayout {
                    spacing: 6

                    PillButton {
                        text: Tr.t("Keys")
                        implicitHeight: 26
                        onClicked: root.openTab("keys", "")
                    }

                    PillButton {
                        text: Tr.t("Health")
                        active: true
                        implicitHeight: 26
                        onClicked: root.openTab("system", "health")
                    }
                }
            }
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
            eyebrow: Tr.t("ATMOSPHERE")
            value: root.activeMoodLabel
            detail: SettingsService.gameMode
                ? Tr.t("Game mode override") : Tr.t("Surface atmosphere")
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

    // ── QUICK CUSTOMISE (3 × 3 GRID) ────────────────────────────────────────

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
                        onClicked: root.openTab(
                            linkCard.modelData.section,
                            linkCard.modelData.tab ?? "")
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

    component SetupRow: RowLayout {
        id: setupRow

        property string icon: ""
        property string label: ""
        property string reading: ""
        property color statusColor: "transparent"
        property string statusLabel: ""
        default property alias action: actionSlot.data

        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: Theme.radiusSmall
            color: Theme.island
            border.color: Theme.borderIn(QsWindow.window)
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: setupRow.icon
                font.family: Theme.fontMono
                font.pixelSize: 12
                color: Theme.accent
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: setupRow.label
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.text
            }

            Text {
                Layout.fillWidth: true
                visible: setupRow.reading !== ""
                text: setupRow.reading
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Math.max(9, Theme.fontSizeLabel - 1)
                color: Theme.textMuted
            }
        }

        Rectangle {
            visible: setupRow.statusLabel !== ""
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: statusPillRow.implicitWidth + 14
            implicitHeight: 22
            radius: Theme.radiusPill
            color: Qt.alpha(setupRow.statusColor, 0.14)
            border.color: Qt.alpha(setupRow.statusColor, 0.4)
            border.width: 1

            Row {
                id: statusPillRow
                anchors.centerIn: parent
                spacing: 5

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: setupRow.statusColor
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: setupRow.statusLabel
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(8, Theme.fontSizeLabel - 1)
                    font.weight: Font.DemiBold
                    color: setupRow.statusColor
                }
            }
        }

        RowLayout {
            id: actionSlot
            Layout.alignment: Qt.AlignVCenter
            spacing: 6
        }
    }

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
