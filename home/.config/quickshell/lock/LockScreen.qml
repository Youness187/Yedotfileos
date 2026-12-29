// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   L O C K   S C R E E N                                                  │
// │   session lock · one surface per screen                                  │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell.Wayland

import "../components"
import "../services"

// Native ext-session-lock locker: the compositor hides every other surface
// while locked and keeps the session covered if this process exits.
WlSessionLock {
    id: root

    locked: LockService.locked

    // Handler rather than a Binding child: WlSessionLock's default property is
    // its surface component, so a non-surface child binds nothing.
    onSecureStateChanged: LockService.secure = root.secure

    WlSessionLockSurface {
        id: surface

        CornerGuard {}

        LockSurface {
            anchors.fill: parent
            output: surface.screen?.name ?? ""

            Component.onCompleted: claim()
            onSubmitted: password => LockService.submit(password)
        }
    }
}
