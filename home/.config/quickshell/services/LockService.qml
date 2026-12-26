// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   L O C K   S E R V I C E                                                │
// │   delegates screen locking to GNOME / logind                             │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Thin delegate with no built-in lock UI: calls GNOME's ScreenSaver Lock
// D-Bus method when available, falling back to `loginctl lock-session`.
Singleton {
    id: root

    property bool locked: false
    property bool secure: false
    property bool shellQuiet: true

    signal unlocked()

    readonly property Process locker: Process {}

    function lock(): void {
        root.locker.command = [
            "sh", "-c",
            "gdbus call --session --dest org.gnome.ScreenSaver "
            + "--object-path /org/gnome/ScreenSaver "
            + "--method org.gnome.ScreenSaver.Lock >/dev/null 2>&1 "
            + "|| loginctl lock-session"
        ]
        root.locker.running = true
    }

    function rouse(): void {}
}
