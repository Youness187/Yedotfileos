// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S E S S I O N   S E C T I O N                                          │
// │   session · lock screen and idle policy                                  │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../theme"
import "../services"
import "../components"

// Lock screen appearance and idle policy.
SettingsSection {
    id: root

    // Kept for `SettingsPanel` compatibility.
    property string tab: ""

    SettingGroup {
        title: Tr.t("Lock screen")
        note: Tr.t("Built-in Wayland lock screen authenticated with PAM.")

        SettingSlider {
            label: Tr.t("Blur")
            value: SettingsService.lockBlur
            from: 0
            to: 64
            unit: " px"
            reading: SettingsService.lockBlur === 0
                ? Tr.t("Off") : `${SettingsService.lockBlur} px`
            onMoved: value => SettingsService.set("lockBlur", Math.round(value))
        }

        SettingRow {
            label: Tr.t("Clock style")

            SegmentedControl {
                options: [
                    { id: "stacked", label: Tr.t("Stacked") },
                    { id: "inline",  label: Tr.t("Inline") }
                ]
                current: SettingsService.lockClock
                onSelected: id => SettingsService.set("lockClock", id)
            }
        }

        SettingRow {
            label: Tr.t("Show media controls")

            ToggleSwitch {
                checked: SettingsService.lockMedia
                onToggled: checked => SettingsService.set("lockMedia", checked)
            }
        }
    }

    SettingGroup {
        title: Tr.t("When you leave it alone")
        note: Tr.t("All three are off by default. Locking uses the built-in Wayland lock screen.")
        hint: Tr.t("The shell uses the compositor's idle notifications, and media that inhibits idle (mpv, browsers) holds all three off.")

        SettingSlider {
            label: Tr.t("Lock after")
            value: SettingsService.idleLock
            from: 0
            to: 60
            unit: " min"
            reading: SettingsService.idleLock === 0
                ? Tr.t("Never") : `${SettingsService.idleLock} min`
            onMoved: value => SettingsService.set("idleLock", Math.round(value))
        }

        SettingSlider {
            label: Tr.t("Screen off after")
            value: SettingsService.idleScreen
            from: 0
            to: 60
            unit: " min"
            reading: SettingsService.idleScreen === 0
                ? Tr.t("Never") : `${SettingsService.idleScreen} min`
            onMoved: value => SettingsService.set("idleScreen", Math.round(value))
        }

        SettingSlider {
            label: Tr.t("Suspend after")
            value: SettingsService.idleSuspend
            from: 0
            to: 60
            unit: " min"
            reading: SettingsService.idleSuspend === 0
                ? Tr.t("Never") : `${SettingsService.idleSuspend} min`
            onMoved: value => SettingsService.set("idleSuspend", Math.round(value))
        }
    }
}
