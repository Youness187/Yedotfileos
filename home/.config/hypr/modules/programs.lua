-- ╭──────────────────────────────────────────────────────────────────────────╮
-- │                                                                          │
-- │   P R O G R A M S                                                        │
-- │   default applications · consumed by other modules                       │
-- │                                                                          │
-- │   github.com/andreumassanet/impasto                                      │
-- │                                                                          │
-- ╰──────────────────────────────────────────────────────────────────────────╯

-- Single place declaring which program does what. To use it:
--     local apps = require("modules.programs")

local launch = 'python3 "$HOME/.config/quickshell/scripts/defaults.py" launch'

return {
    terminal     = "kitty",
    terminal_cmd = launch .. " terminal",
    file_manager = launch .. " files",
    browser      = launch .. " browser",
}
