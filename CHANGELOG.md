# Changelog

All notable changes to **Yedotfileos** are documented here.

Yedotfileos is a fork of [impasto](https://github.com/andreumassanet/impasto) by Andreu Massanet (GNU GPL-3.0).

## [v3.0.0] — "Version 3 — Customizable, Cohesive, Clear"

### Added

- **Screen customization in Settings:** control the screen corner radius, bar capsule radius, island position and resting/expanded size, Control Center scale and surface controls, and per-monitor bar height, margins, corner radius and screen corner radius.
- **Four focused design systems:** Spatial OS, Material 3 Expressive, T3 Code and OLED Minimal. Existing `macos`, `windows11` and `minimal` settings and theme packs migrate to the new systems.
- **OLED contrast enforcement:** OLED Minimal keeps true black surfaces, readable text and separators, and replaces dim accents with accessible bright accents and black label text.
- **Hardware-aware setup and support guidance:** health checks and onboarding report detected battery, monitor count and GPU vendors; added a support matrix and condensed the README feature inventory.
- **Launcher provider validation:** `launcher_providers.py validate` checks static JSON providers (`schemaVersion`, item shape, actions and separators) without executing script providers, with tests and a provider guide covering schema, setup and the script trust boundary.
- **Icon pack coverage:** wired Ethernet now follows the selected glyph pack with dedicated wired, Wi-Fi, off and searching state icons and a **Wired network** override. Added Adwaita to the Arch and Fedora package lists alongside Papirus and Breeze.

### Fixed

- Restored missing separators and the closing parenthesis in the four-theme picker and Studio theme card, with regression coverage.
- Removed stale macOS/Windows 11/Minimal theme branches and aligned theme pickers, previews, controls and dock styling with the four-theme model.
- Aligned README support guidance with `./setup doctor` and the support matrix.
- Settings schema migration now advances to `schemaVersion: 3` and maps retired design-system IDs.

## [v2.0.0] — "Version 2 — Dependable, Extensible, Multi-Display"

### Added

#### Dependability & Recovery
- **Shell watchdog (`home/.local/bin/yedotfileos-shell`)**: wraps `qs` with `--status` (JSON PID and crash counts), `--once` (no respawn), `--safe` (moves `settings.json` aside safely before starting), and automatic crash recovery that logs non-zero exits to `~/.local/state/quickshell/crash.log` and performs one safe boot after 3+ crashes within 60 seconds.
- **Hyprland autostart integration**: launches `yedotfileos-shell` when installed, falling back to `qs -d`.
- **Redacted diagnostics bundle (`health.py bundle` / `--bundle`)**: gathers version, OS/kernel, Hyprland and Quickshell versions, all 14 health checks, `hyprland-portals.conf`, `defaults.py verify` output, and the last 20 lines of `crash.log`, redacting `$HOME`, `$USER`, hostname, IPv4/IPv6 addresses, and secret tokens. Exposed via `HealthService.copyDiagnostics()` and **Settings → System → Health → Copy diagnostics**.
- **Pre-update snapshots & `./setup rollback`**: `./setup update` snapshots shell state and `~/.config/hypr/custom` to `pre-update-<YYYYMMDD-HHMMSS>.tar.gz` and records `last-good-commit` before pulling; `./setup rollback` previews or restores the newest snapshot and prints the saved commit checkout command.
- **Selective export/import**: `./setup export` adds `--only-settings`, `--only-hypr`, and `--include-apps` (`kitty`, `nvim`, `starship.toml`, `yazi`, `btop`); `./setup import --dry-run` prints a per-file `[new]` vs `[overwrite]` conflict preview before touching disk.
- **Release versioning & update channel**: added `VERSION` (`2.0.0`), `schemaVersion: 2`, numeric clamping (`numericBounds` / `SettingsService.clampValue()`), automatic settings migration, and **Settings → System → This machine → Version 2 & Updates** with `main`/`stable` channel selection, **Run update**, and **Copy rollback cmd**.
- **Automated test suite & CI audit**: added stdlib `unittest` suite under `tests/` (`test_defaults.py`, `test_health.py`, `test_monitors.py`, `test_setup_cli.py`), `tests/audit_dead_qml.py` (`qmldir` target checks, `SettingsService.Store`/alias parity, orphan QML reporting), and wired tests, dead-QML audit, and `yedotfileos-shell` bash checks into `./setup check` and `.github/workflows/check.yml`.

#### Extensibility & Design Tooling
- **Theme Packs**: export, validate, import, apply, and remove portable theme pack JSON files (`yedotfileosThemePack: 2`) in `ThemeService` and **Settings → Appearance → Wallpaper**.
- **Component Gallery**: added **Settings → Appearance → Gallery** showcasing interactive shell primitives alongside a live readout of active theme system tokens.
- **Custom Launcher Providers & App Aliases**: added `scripts/launcher_providers.py` scanning `~/.config/yedotfileos/providers/` for JSON and executable providers, plus **App aliases** and custom provider controls in **Settings → Launcher**.
- **5-step guided onboarding**: upgraded the dismissible **Quick setup** card on Studio with live `X / 5 ready` progress tracking across Keyboard & Input, Displays, Default Apps, Theme, and Keybindings & Health.

#### Multi-Display & Power
- **Per-display layouts & wallpapers**: `settings.displayLayouts` lets each connected monitor override its bar style/visibility, dock visibility, and wallpaper via `MonitorService`, `WallpaperService`, `Bar.qml`, `Dock.qml`, and **Settings → Monitors**.
- **Power & Battery Hub**: added on-demand sysfs battery health and cycle count probing in `BatteryService`, active recording + `systemd-inhibit` idle inhibitor tracking ("Why is my laptop awake?") in `IdleService`, and expanded `PowerDetail`.
- **Notification & clipboard hardening**: added inline proactive **Add app rule** controls on **Settings → Island → Notifications** and expanded password-manager MIME hint filtering in `scripts/clipboard.py`.

### Foundation (earlier v2 preparation)
- Removed desktop widgets and edge note decks to keep the shell focused and maintainable.
- Improved control reliability, missing-dependency OSD feedback, launcher target verification, `defaults.py verify`, and multi-monitor empty-workspace safeguards.

### Preserved
- Full upstream credit, file headers, and GNU GPL-3.0 licensing from [andreumassanet/impasto](https://github.com/andreumassanet/impasto).
