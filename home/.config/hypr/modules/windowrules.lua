-- ╭──────────────────────────────────────────────────────────────────────────╮
-- │                                                                          │
-- │   W I N D O W R U L E S                                                  │
-- │   per-window rules                                                       │
-- │                                                                          │
-- │   github.com/andreumassanet/impasto                                      │
-- │                                                                          │
-- ╰──────────────────────────────────────────────────────────────────────────╯

-- ── GENERAL ─────────────────────────────────────────────────────────────────

-- https://wiki.hypr.land/Configuring/Basics/Window-Rules/

-- · ignore maximize requests from every app
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

-- · workaround for XWayland dragging issues
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})


-- ── SHELL ───────────────────────────────────────────────────────────────────

-- · the settings window is a regular toplevel; float it instead of tiling.
-- · The title is set by settings/SettingsWindow.qml.
hl.window_rule({
    name  = "quickshell-settings",
    match = {
        -- A regex, not a Lua pattern.
        class = "^(org\\.quickshell)$",
        title = "^(Settings)$",
    },

    float  = true,
    center = true,
    size   = {980, 680},
})


-- · the key sheet in a window, floated and sized the same way.
hl.window_rule({
    name  = "quickshell-keys",
    match = {
        class = "^(org\\.quickshell)$",
        title = "^(Keys)$",
    },

    float  = true,
    center = true,
    size   = {1240, 820},
})


-- · imv, a look at one picture from the desk or from yazi, floats over the
-- · layout instead of reflowing it.
hl.window_rule({
    name  = "imv-float",
    match = { class = "^(imv)$" },

    float  = true,
    center = true,
    size   = "monitor_w*0.7 monitor_h*0.7",
})


-- · satty, opened by the capture surface without --fullscreen
hl.window_rule({
    name  = "satty-float",
    match = { class = "^(com\\.gabm\\.satty)$" },

    float  = true,
    center = true,
    size   = {1200, 800},
})


-- · the terminals the shell opens: package manager from the packages panel, and the
--   installer from Settings
hl.window_rule({
    name  = "shell-terminal",
    match = { class = "^(yedotfileos-packages|yedotfileos-update)$" },

    float  = true,
    center = true,
    size   = {1000, 620},
})


-- ── APPS ────────────────────────────────────────────────────────────────────

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = {20, "monitor_h-120"},
    float = true,
})

hl.window_rule({
    name  = "picture-in-picture",
    match = { title = "^(Picture-in-Picture|Picture in picture)$" },

    float             = true,
    pin               = true,
    keep_aspect_ratio = true,
    size              = {480, 270},
    move              = {"monitor_w-500", "monitor_h-290"},
})

hl.window_rule({
    name  = "desktop-dialogs-float",
    match = { class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol|nm-connection-editor|blueman-manager|system-config-printer|xdg-desktop-portal-gtk|org\\.gnome\\.Calculator)$" },

    float  = true,
    center = true,
})

hl.window_rule({
    name  = "file-dialogs-float",
    match = { title = "^(Open File|Save File|Save As|Choose Files|Select a File|Select Folder).*$" },

    float  = true,
    center = true,
    size   = {960, 640},
})

-- · Chromium/Electron touchpad scrolling
--
-- Chromium's Wayland backend scales every axis delta by kWheelDelta /
-- kAxisValueScale = 53 / 10 (ui/ozone/platform/wayland/host/
-- wayland_pointer.cc), so it scrolls 5.3× faster than GTK/Qt. 0.19 ≈ 1/5.3.
-- Chrome web apps report `chrome-<id>-Default`.
hl.window_rule({
    name  = "chromium-touchpad-scroll",
    match = { class = "^(google-chrome|chrome-.*|discord|code)$" },

    scroll_touchpad = 0.19,
})

-- · OpenWhispr transparent overlays (dictation pill, meeting notification,
-- · assistant, guides): frameless XWayland surfaces with click-through padding
-- · that must not pick up compositor blur, shadows, borders, rounding, or glass.
hl.window_rule({
    name  = "openwhispr-overlays",
    match = {
        class = "^([Oo]pen-?[Ww]hispr)$",
        float = true,
        title = "negative:^(Control Panel)$",
    },

    no_blur     = true,
    no_shadow   = true,
    no_glow     = true,
    no_dim      = true,
    no_anim     = true,
    border_size = 0,
    rounding    = 0,
    tag         = "+hyprglass_disabled",
})


-- ── USER RULES ──────────────────────────────────────────────────────────────

-- · GUI-defined rules generated by Settings → Windows
local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
local user_rules = state .. "/quickshell/windowrules.lua"
local f = io.open(user_rules, "r")
if f then
    f:close()
    pcall(dofile, user_rules)
end
