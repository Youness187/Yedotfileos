// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   P A L E T T E S                                                        │
// │   curated colour schemes · single source of truth                        │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick

// Curated palettes. This is the only place a palette is described: the
// customizer reads its label and swatches from here, and ThemeService reads
// the tokens from the same entry, so the two can never disagree.
QtObject {
    id: root

    readonly property var list: [
        {
            id: "m3_expressive_violet",
            name: "M3 Expressive Violet",
            badge: "Material 3 Dark",
            swatches: ["#d0bcff", "#f2b8b5", "#a8c7fa", "#b5e8b0"],
            colors: {
                background: "#141218", surface: "#211f26", surfaceHover: "#2b2930",
                border: "#49454f", text: "#e6e0e9", textMuted: "#cac4d0",
                accent: "#d0bcff", accentHover: "#eaddff", accentText: "#381e72",
                red: "#f2b8b5", green: "#b5e8b0", yellow: "#f7d488", blue: "#a8c7fa"
            }
        },
        {
            id: "m3_expressive_berry",
            name: "M3 Expressive Berry",
            badge: "Material 3 Dark",
            swatches: ["#ffb1c8", "#f2be7e", "#b4c5ff", "#b7e7a8"],
            colors: {
                background: "#191114", surface: "#261c20", surfaceHover: "#32262b",
                border: "#524347", text: "#efdfe3", textMuted: "#d5c2c6",
                accent: "#ffb1c8", accentHover: "#ffd9e2", accentText: "#541d32",
                red: "#ffb4ab", green: "#b7e7a8", yellow: "#f2be7e", blue: "#b4c5ff"
            }
        },
        {
            id: "m3_expressive_sage",
            name: "M3 Expressive Sage",
            badge: "Material 3 Dark",
            swatches: ["#a3d39c", "#a1ced5", "#e9c87c", "#ffb4ab"],
            colors: {
                background: "#111510", surface: "#1d211b", surfaceHover: "#272c25",
                border: "#424940", text: "#e1e4dc", textMuted: "#c2c9bd",
                accent: "#a3d39c", accentHover: "#c5f3bc", accentText: "#123814",
                red: "#ffb4ab", green: "#a3d39c", yellow: "#e9c87c", blue: "#a1ced5"
            }
        },
        {
            id: "m3_expressive_light",
            name: "M3 Expressive Daylight",
            badge: "Material 3 Light",
            swatches: ["#6750a4", "#7d5260", "#1a73e8", "#2e7d32"],
            colors: {
                background: "#fef7ff", surface: "#f3edf7", surfaceHover: "#e6e0e9",
                border: "#cac4d0", text: "#1d1b20", textMuted: "#49454f",
                accent: "#6750a4", accentHover: "#7f67be", accentText: "#ffffff",
                red: "#b3261e", green: "#2e7d32", yellow: "#b26a00", blue: "#1a73e8"
            }
        },
        {
            id: "macos_sequoia",
            name: "macOS Sequoia Dark",
            badge: "Apple Dark",
            swatches: ["#0a84ff", "#30d158", "#ffd60a", "#ff453a"],
            colors: {
                background: "#1e1e1e", surface: "#28282b", surfaceHover: "#36363a",
                border: "#46464a", text: "#f5f5f7", textMuted: "#98989d",
                accent: "#0a84ff", accentHover: "#409cff", accentText: "#ffffff",
                red: "#ff453a", green: "#30d158", yellow: "#ffd60a", blue: "#0a84ff"
            }
        },
        {
            id: "macos_daylight",
            name: "macOS Daylight",
            badge: "Apple Light",
            swatches: ["#007aff", "#34c759", "#ff9500", "#ff3b30"],
            colors: {
                background: "#f5f5f7", surface: "#ffffff", surfaceHover: "#e8e8ed",
                border: "#d2d2d7", text: "#1d1d1f", textMuted: "#6e6e73",
                accent: "#007aff", accentHover: "#0063d1", accentText: "#ffffff",
                red: "#ff3b30", green: "#34c759", yellow: "#ff9500", blue: "#007aff"
            }
        },
        {
            id: "fluent_dark",
            name: "Windows 11 Mica Dark",
            badge: "Fluent Dark",
            swatches: ["#60cdff", "#6ccb5f", "#fce100", "#ff99a4"],
            colors: {
                background: "#202020", surface: "#2b2b2b", surfaceHover: "#353535",
                border: "#404040", text: "#ffffff", textMuted: "#c5c5c5",
                accent: "#60cdff", accentHover: "#99ebff", accentText: "#000000",
                red: "#ff99a4", green: "#6ccb5f", yellow: "#fce100", blue: "#60cdff"
            }
        },
        {
            id: "fluent_light",
            name: "Windows 11 Mica Light",
            badge: "Fluent Light",
            swatches: ["#0067c0", "#0f7b0f", "#9d5d00", "#c42b1c"],
            colors: {
                background: "#f3f3f3", surface: "#fbfbfb", surfaceHover: "#ececec",
                border: "#dcdcdc", text: "#1a1a1a", textMuted: "#5d5d5d",
                accent: "#0067c0", accentHover: "#1975c5", accentText: "#ffffff",
                red: "#c42b1c", green: "#0f7b0f", yellow: "#9d5d00", blue: "#0067c0"
            }
        },
        {
            id: "t3_code",
            name: "T3 Code Dark",
            badge: "Zinc IDE",
            swatches: ["#6366f1", "#38bdf8", "#34d399", "#fb7185"],
            colors: {
                background: "#09090b", surface: "#111114", surfaceHover: "#1c1c21",
                border: "#27272a", text: "#f4f4f5", textMuted: "#a1a1aa",
                accent: "#6366f1", accentHover: "#818cf8", accentText: "#ffffff",
                red: "#fb7185", green: "#34d399", yellow: "#fbbf24", blue: "#38bdf8"
            }
        },
        {
            id: "t3_code_light",
            name: "T3 Code Light",
            badge: "Zinc Light",
            swatches: ["#4f46e5", "#0284c7", "#059669", "#e11d48"],
            colors: {
                background: "#fafafa", surface: "#ffffff", surfaceHover: "#f4f4f5",
                border: "#e4e4e7", text: "#09090b", textMuted: "#71717a",
                accent: "#4f46e5", accentHover: "#6366f1", accentText: "#ffffff",
                red: "#e11d48", green: "#059669", yellow: "#d97706", blue: "#0284c7"
            }
        },
        {
            id: "oled_pure",
            name: "OLED Cyan",
            badge: "Pure black · AA text",
            swatches: ["#38bdf8", "#30d158", "#ffd60a", "#ff453a"],
            colors: {
                background: "#000000", surface: "#000000", surfaceHover: "#17171b",
                border: "#5a5a64", text: "#ffffff", textMuted: "#b4b4bd",
                accent: "#38bdf8", accentHover: "#7dd3fc", accentText: "#000000",
                red: "#ff453a", green: "#30d158", yellow: "#ffd60a", blue: "#38bdf8"
            }
        },
        {
            id: "oled_mono",
            name: "OLED Mono",
            badge: "Pure black · AA text",
            swatches: ["#ffffff", "#a1a1aa", "#30d158", "#ff453a"],
            colors: {
                background: "#000000", surface: "#000000", surfaceHover: "#17171b",
                border: "#5a5a64", text: "#ffffff", textMuted: "#b4b4bd",
                accent: "#ffffff", accentHover: "#d4d4d8", accentText: "#000000",
                red: "#ff453a", green: "#30d158", yellow: "#ffd60a", blue: "#38bdf8"
            }
        },
        {
            id: "catppuccin_mocha",
            name: "Catppuccin Mocha",
            badge: "Dark Pastel",
            swatches: ["#89b4fa", "#f5c2e7", "#a6e3a1", "#fab387"],
            colors: {
                background: "#1e1e2e", surface: "#181825", surfaceHover: "#313244",
                border: "#45475a", text: "#cdd6f4", textMuted: "#a6adc8",
                accent: "#89b4fa", accentHover: "#b4befe", accentText: "#11111b",
                red: "#f38ba8", green: "#a6e3a1", yellow: "#f9e2af", blue: "#89b4fa"
            }
        },
        {
            id: "catppuccin_latte",
            name: "Catppuccin Latte",
            badge: "Light Clean",
            swatches: ["#1e66f5", "#8839ef", "#40a02b", "#ea76cb"],
            colors: {
                background: "#eff1f5", surface: "#e6e9ef", surfaceHover: "#ccd0da",
                border: "#bcc0cc", text: "#4c4f69", textMuted: "#6c6f85",
                accent: "#1e66f5", accentHover: "#04a5e5", accentText: "#eff1f5",
                red: "#d20f39", green: "#40a02b", yellow: "#df8e1d", blue: "#1e66f5"
            }
        },
        {
            id: "tokyo_night",
            name: "Tokyo Night",
            badge: "Cyber City",
            swatches: ["#7aa2f7", "#bb9af7", "#9ece6a", "#f7768e"],
            colors: {
                background: "#1a1b26", surface: "#16161e", surfaceHover: "#24283b",
                border: "#292e42", text: "#c0caf5", textMuted: "#7982a9",
                accent: "#7aa2f7", accentHover: "#bb9af7", accentText: "#15161e",
                red: "#f7768e", green: "#9ece6a", yellow: "#e0af68", blue: "#7aa2f7"
            }
        },
        {
            id: "gruvbox_dark",
            name: "Gruvbox Dark",
            badge: "Warm Retro",
            swatches: ["#d79921", "#83a598", "#b8bb26", "#fb4934"],
            colors: {
                background: "#282828", surface: "#1d2021", surfaceHover: "#3c3836",
                border: "#504945", text: "#ebdbb2", textMuted: "#a89984",
                accent: "#d79921", accentHover: "#fabd2f", accentText: "#282828",
                red: "#fb4934", green: "#b8bb26", yellow: "#fabd2f", blue: "#83a598"
            }
        },
        {
            id: "nord",
            name: "Nord",
            badge: "Arctic Frost",
            swatches: ["#88c0d0", "#81a1c1", "#a3be8c", "#bf616a"],
            colors: {
                background: "#2e3440", surface: "#242933", surfaceHover: "#3b4252",
                border: "#434c5e", text: "#eceff4", textMuted: "#d8dee9",
                accent: "#88c0d0", accentHover: "#81a1c1", accentText: "#2e3440",
                red: "#bf616a", green: "#a3be8c", yellow: "#ebcb8b", blue: "#81a1c1"
            }
        },
        {
            id: "rose_pine",
            name: "Rosé Pine",
            badge: "Soho Dusk",
            swatches: ["#ebbcba", "#f6c177", "#31748f", "#eb6f92"],
            colors: {
                background: "#191724", surface: "#1f1d2e", surfaceHover: "#26233a",
                border: "#403d52", text: "#e0def4", textMuted: "#908caa",
                accent: "#ebbcba", accentHover: "#f6c177", accentText: "#191724",
                red: "#eb6f92", green: "#31748f", yellow: "#f6c177", blue: "#9ccfd8"
            }
        },
        {
            id: "cyberpunk",
            name: "Cyberpunk",
            badge: "Neon Synth",
            swatches: ["#ff007f", "#00e5ff", "#ffea00", "#00e676"],
            colors: {
                background: "#0d0f18", surface: "#141726", surfaceHover: "#21253b",
                border: "#ff007f", text: "#e0f7fa", textMuted: "#00e5ff",
                accent: "#ff007f", accentHover: "#00e5ff", accentText: "#ffffff",
                red: "#ff1744", green: "#00e676", yellow: "#ffea00", blue: "#00e5ff"
            }
        },
        {
            id: "bauhaus",
            name: "Bauhaus",
            badge: "Modernist",
            swatches: ["#e52521", "#2b82d9", "#f5a623", "#f5f5f5"],
            colors: {
                background: "#1a1a1a", surface: "#242424", surfaceHover: "#333333",
                border: "#444444", text: "#f5f5f5", textMuted: "#999999",
                accent: "#e52521", accentHover: "#f5a623", accentText: "#ffffff",
                red: "#e52521", green: "#2b82d9", yellow: "#f5a623", blue: "#2b82d9"
            }
        },
        {
            id: "crimson",
            name: "Crimson Moon",
            badge: "Vampiric",
            swatches: ["#e63946", "#ff4d6d", "#ad8394", "#f7e1ea"],
            colors: {
                background: "#120a0d", surface: "#1c1015", surfaceHover: "#2d1822",
                border: "#4a2133", text: "#f7e1ea", textMuted: "#ad8394",
                accent: "#e63946", accentHover: "#ff4d6d", accentText: "#ffffff",
                red: "#e63946", green: "#52b788", yellow: "#ee9b00", blue: "#a2d2ff"
            }
        },
        {
            id: "eclipse",
            name: "Eclipse",
            badge: "Orrery Dark",
            swatches: ["#c8d3f5", "#82aaff", "#7fdc96", "#ff757f"],
            colors: {
                background: "#111214", surface: "#181a1e", surfaceHover: "#24272d",
                border: "#32363f", text: "#eceff4", textMuted: "#9aa2b1",
                accent: "#c8d3f5", accentHover: "#e2e8ff", accentText: "#111214",
                red: "#ff757f", green: "#7fdc96", yellow: "#ffc777", blue: "#82aaff"
            }
        },
        {
            id: "zenith",
            name: "Zenith",
            badge: "Orrery Light",
            swatches: ["#2563eb", "#0ea5e9", "#16a34a", "#e11d48"],
            colors: {
                background: "#f4f5f7", surface: "#eaedf2", surfaceHover: "#dfe3eb",
                border: "#c8cfd9", text: "#181c24", textMuted: "#5c6577",
                accent: "#2563eb", accentHover: "#1d4ed8", accentText: "#ffffff",
                red: "#e11d48", green: "#16a34a", yellow: "#d97706", blue: "#2563eb"
            }
        },
        {
            id: "cassini",
            name: "Cassini",
            badge: "Deep Space",
            swatches: ["#56d4dd", "#7aa2f7", "#73daca", "#f7768e"],
            colors: {
                background: "#0c1118", surface: "#121a24", surfaceHover: "#1b2636",
                border: "#2a3b52", text: "#e4f0f6", textMuted: "#869db4",
                accent: "#56d4dd", accentHover: "#84e6ed", accentText: "#081217",
                red: "#f7768e", green: "#73daca", yellow: "#e0af68", blue: "#7aa2f7"
            }
        },
        {
            id: "high_contrast",
            name: "High Contrast",
            badge: "Accessible",
            swatches: ["#ffd60a", "#40c8ff", "#30d158", "#ffffff"],
            colors: {
                background: "#000000", surface: "#0a0a0a", surfaceHover: "#1a1a1a",
                border: "#ffffff", text: "#ffffff", textMuted: "#d4d4dc",
                accent: "#ffd60a", accentHover: "#ffe047", accentText: "#000000",
                red: "#ff453a", green: "#30d158", yellow: "#ffd60a", blue: "#40c8ff"
            }
        }
    ]

    function byId(paletteId: string): var {
        return root.list.find(palette => palette.id === paletteId) ?? null
    }
}
