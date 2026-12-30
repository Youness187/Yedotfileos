# Support and compatibility

This project has two kinds of compatibility evidence. The automated checks
run headless and cover the Python tools, installer behavior, data formats,
settings registration, and QML structure. They do not boot a compositor or
prove that every shell panel works on every GPU and monitor.

| System | Project target | Automated coverage | Notes |
|---|---|---|---|
| Arch Linux (rolling) | Supported | Headless checks only | Uses `packages/pacman.txt`; package names and compositor APIs can change as Arch rolls. |
| Fedora Linux / Nobara | Supported | Headless checks only | Uses `packages/dnf.txt`; validate package availability on the release you run. |
| Hyprland | 0.56 or newer | Version check in `./setup doctor`; no compositor integration job | Lua configuration is required. |
| Quickshell | 0.3 or newer | Headless structural checks; no live shell job | QML syntax and import behavior can vary by Quickshell/Qt build. |

The GitHub Actions check currently runs on Ubuntu and validates repository
artifacts; Ubuntu is a CI host, not a supported desktop target. A release
should be marked runtime-verified only after a maintainer has completed the
manual checklist below on that distro and release.

## Runtime release checklist

- Start a clean Hyprland session and confirm the shell starts without QML
  errors; test watchdog safe boot and reload.
- Open the launcher, settings, lock screen, capture UI, network/audio controls,
  and system health panel.
- Test one and multiple displays, including unplugging or reconfiguring a
  display while the shell is running.
- Test laptop battery behavior and an external monitor brightness path when
  the hardware is available.
- Run `./setup doctor`, change one setting, update, and exercise rollback in a
  disposable user account.

Health reports identify battery presence, detected monitor count, and GPU
vendors when the active session and sysfs expose that information. Unknown
hardware data is reported as unavailable rather than inferred.
