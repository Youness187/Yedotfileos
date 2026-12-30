# Yedotfileos v2.0.0

**A Hyprland desktop shell and dotfiles set whose colours come from your wallpaper.**
One black island that changes shape, a clean bar and dock, and every program around it repainted by whatever wallpaper is up.

> **Version 2.0.0 — Dependable, Extensible, Multi-Display.** See [CHANGELOG.md](CHANGELOG.md) for the full release notes.

Yedotfileos is a personal fork and continuation of **[impasto](https://github.com/andreumassanet/impasto)** by **Andreu Massanet**. The upstream project is the foundation for everything here: the dynamic island, the bar, the dock, the lock screen, the wallpaper-driven palette system, the setup tooling and the original design. All credit for the original work belongs to the impasto project and its author.

This fork keeps that core and adds a Fedora-friendly setup, more theme systems, default-app management, health and recovery tools, and a large round of reliability and UX changes. It also removes parts of upstream that this desk does not use.

[Fork changes](#what-changed-in-this-fork) ·
[What it does](#what-it-does) ·
[Installation](#installation) ·
[Launcher providers](docs/launcher-providers.md) ·
[Components](#components) ·
[Keys](#keys) ·
[Support boundaries](#support-boundaries) ·
[Credits](#credits)

---

## Fork notice

- **Fork of:** [andreumassanet/impasto](https://github.com/andreumassanet/impasto) (GPL-3.0)
- **Fork repository:** [Youness187/Yedotfileos](https://github.com/Youness187/Yedotfileos)
- **Upstream author:** Andreu Massanet
- **License:** GNU GPL-3.0, unchanged. See [LICENSE](LICENSE).

The original header comments in many files still point at `github.com/andreumassanet/impasto`; that attribution is intentional and required by the license. Fork-specific changes are described below.

---

## What changed in this fork

### Branding and platform

- Renamed the project from **impasto** to **Yedotfileos** everywhere in the shell, CLI (`yedotfileos`), setup state, settings paths and documentation.
- **Fedora support**: `./setup` now detects `dnf`/`rpm` vs `pacman`, adds Fedora COPRs for Hyprland, Quickshell, awww, yazi and starship, and keeps Arch support alongside it.
- Added the `revert` script: undoes installed dotfiles, generated themes, system drop-ins and desktop settings without removing installed packages.
- Reworked `setup` with clearer state tracking, shell-only mode, dry-run, doctor checks and a safer restore path.
- Replaced the bundled wallpapers and README screenshots with a new set.

### Removed from upstream

- Removed the **Claude**, **Codex**, **Markets**, **GitHub** and **Updates** bar modules.
- Removed the **games** panel and all bundled mini-games (Snake, Tetris, 2048, Solitaire, etc.).
- Removed the **pet** feature and **camera** panel.
- Removed the **desktop widget system** and **edge note deck** entirely (`desktop/`, `deck/`, `DesktopService`, `DeckService`, widget settings, shortcuts, profiles and CLI references — roughly 78 files and 15,000+ lines).
- Removed the duplicate **Game Mode** control; Game Mode now lives in one place: the session menu.
- Removed overlapping **Vibe preset** buttons from Studio; the Theme Systems picker is the single full-style chooser.
- Removed dead translations tied to the deleted modules.

### Added and redesigned

- **Theme systems** — seven complete design systems instead of one layout with palette swaps:
  - **Material 3 Expressive** (playful tonal surfaces, pills, springy motion)
  - **T3 Code** (Zinc-950 workspace, 1px hairlines, shadcn-style controls)
  - **True OLED** (true `#000000` surfaces, 1px accent outlines, zero glow)
  - **macOS Sequoia** (menu bar, magnifying glass dock, white knobs, glide motion)
  - **Windows 11 Fluent** (Mica-style geometry, underline taskbar indicators, concentric controls)
  - **Spatial OS** (layered midnight depth, floating capsules, specular hairlines)
  - **Minimal Mono** (tight OLED canvas, flat edges, numbered bar)
- **Shell moods** — `spatial`, `aurora`, `frosted`, `obsidian` surface atmospheres layered over the palette.
- **T3 Code icon pack** — thin-stroke Codicon/outline glyphs, plus the existing `nerd`, `minimal`, `geometric` and `classic` packs.
- **25 curated palettes** including Material 3 Expressive, macOS, Fluent, T3 Code Dark/Light, True OLED Cyan/Mono and the original Catppuccin, Tokyo Night, Gruvbox, Nord, Rosé Pine and custom palettes.
- **Studio home** — a redesigned Settings landing page with a live status strip, quick-customise grid and a dismissible Quick Setup checklist.
- **Theme packs & component gallery** — export, validate, import, apply and remove portable theme packs (`yedotfileosThemePack: 2`), and inspect live interactive primitives and active tokens in **Settings → Appearance → Gallery**.
- **Command Palette 2.0, custom providers & app aliases** — split-pane launcher with hero search, inspector, primary/secondary mode strip, math conversions, clipboard metadata, file search, `pass` password manager, window switcher, timer, emoji, desk panels and app aliases. JSON and executable script providers are supported; see the [provider format and security notes](docs/launcher-providers.md).
- **Per-display layouts & wallpapers** — override bar style/visibility, dock visibility and wallpaper independently per connected monitor from **Settings → Monitors** (`displayLayouts`).
- **Power & Battery Hub** — on-demand sysfs battery health and cycle count readout, active recording idle inhibition, and **Why is my laptop awake?** (`systemd-inhibit`) inspection inside the Power panel.
- **Default Apps manager** — Settings → Default Apps backed by an XDG MIME / role launcher script:
  - browser, file manager, terminal, editor, image, video, audio, PDF and mail roles;
  - writes `~/.config/mimeapps.list` while preserving comments and unrelated entries;
  - browser links and "Show in folder" follow the selected apps;
  - upload/save dialog portal backend is shown as a separate **Advanced compatibility** option and explained honestly;
  - live **Verify defaults** diagnostics;
  - `SUPER + B`, `SUPER + E` and `SUPER + Return` use the selected defaults.
- **Wired Ethernet support** in the network module and bar label/icon.
- **Bluetooth fallback** using `bluetoothctl`/`rfkill`, plus recovery UI and IPC commands.
- **Lock screen upgrade** — themed Wayland PAM lock screen (`WlSessionLock`) with blurred wallpaper, twin status pills, large clock and frosted auth card.
- **Desktop essentials** — Smart Focus (auto DND during fullscreen/sharing, timed silence), clipboard pinning and selective wipe, notification actions/history, scheduled wallpaper rotation and night light, GUI window rules, UI scaling (85–130%), High Contrast palette, recorder audio modes and GIF export, VPN quick-toggle, system health checks.
- **Health, diagnostics & recovery** — `scripts/health.py` (including redacted Markdown **diagnostics bundle** via `bundle` / **Copy diagnostics**), `HealthService`, **Settings → System → Health** with copyable fix commands, **Backup & Recovery** JSON export/import, **Version 2 & Updates** (`main` / `stable` channel, **Run update**, **Copy rollback cmd**), shell watchdog (`yedotfileos-shell`), `./setup recover`, pre-update snapshots with `./setup rollback`, and selective `./setup export` / conflict-previewing `./setup import`.
- **Automated tests & CI** — pure-stdlib `unittest` suite under `tests/` (`defaults.py`, `health.py` redaction, `monitors.py`, `./setup` CLI, `yedotfileos-shell --status`) and `tests/audit_dead_qml.py` (`qmldir` targets, `SettingsService.Store`/alias parity, orphan QML reporting).
- **Schema v2 & guided onboarding** — `VERSION` (`2.0.0`), `schemaVersion: 2`, numeric clamping/migrations in `SettingsService`, and a 5-step guided onboarding checklist on Studio.
- **Reliable controls** — unavailable/error OSD feedback across service-backed controls, launcher target checks, monitor VRR/empty-workspace loop fixes, and safeguard against workspace yanking.
- **Settings cleanup** — task-based sidebar (`Overview`, `Appearance`, `Bar & Dock`, `Apps & Input`, `System`), search that surfaces matching tab pills, section-level reset, and one canonical control for each duplicated feature.

---

## What it does

### The island

**The island is one object that changes shape.** A black capsule in the middle of the bar rests on the time and turns into everything else: the glance under the pointer, the control centre, the launcher, the overview, a notification — each the size of what is in it, with no title and no close button. What is running sits either side of the time — a countdown, the track, or whatever is using the microphone, the camera or the screen — and every module on the bar opens into the island rather than into a popup of its own. A notification arrives there with its buttons and stays in the control centre's list.

### The bar and dock

**Four bar styles, one layout.** Pieces are dragged out of a catalogue onto a picture of the bar, then drawn grouped round the island, spread to the edges, all inside one capsule, or on a bezel across the top edge that the island drops out of. The screen's corners can be rounded to match.

- Modules open their detail or a panel; buttons open control-centre panels, the capture surface or Settings.
- Icons show a symbol or ring, with figures always, never or under the pointer; each piece can override its own look.
- Workspace strip styles: dots, bars, rings or written numbers.
- A system tray holds application icons.
- Wi-Fi and **wired Ethernet** are both supported; plugging in a cable switches the icon and label to `Wired`, and connected/plugged-in interfaces can be clicked to connect or disconnect.
- Multi-monitor: every screen gets the bar, the island is live on the focused screen, and the dock is available on each display.
- Dock has spatial shelf styling, active glow, hover magnification and running indicators.

### Theme systems and wallpaper palettes

**The palette comes out of the wallpaper.** Pick a wallpaper and its colours reach the shell and desk together: island, dock, terminal, neovim, GTK/Qt windows and Nautilus folders. Eleven wallpapers ship with the fork, and a video can be the wallpaper too.

Themes are layered in a clear hierarchy:

1. **Theme system** — layout, controls, radius, density, motion and component anatomy (7 systems listed above).
2. **Shell mood** — `spatial`, `aurora`, `frosted` or `obsidian` surface treatment.
3. **Palette** — curated colours or wallpaper-adaptive, plus optional custom accent hex.
4. **Icon pack** — Nerd, T3 Code, Minimal, Geometric or Classic glyphs.
5. **Surface style** — classic, glass or liquid layers for island, bar, dock and terminal.

### Launcher / Command Palette

- Search apps, desktop entries and files under `~`.
- Scientific and natural math: percentages, powers, functions, hex/bin/oct conversions.
- Clipboard history with pinning, paste-as-plain-text and selective wipe.
- `pass` password manager mode: copy password/username/TOTP, generate, insert, edit, delete with auto-clearing clipboard.
- Session actions, timer, emoji, window switcher and desk panels.
- Primary modes stay visible; less frequent tools sit behind `More` (or the toggle in Launcher settings).
- Keyboard-first with consistent Enter/Escape behaviour and launch error feedback.

### Default apps

**Settings → Default Apps** manages the XDG associations used by the system:

- Core apps: browser, files, terminal, editor.
- Media & documents: image, video, audio, PDF, mail.
- Per-role picker with search, active checkmarks and test launch.
- Upload/save dialog backend (portal) is separate and clearly labelled — Linux file managers generally cannot act as browser upload dialogs unless they ship a compatible portal backend.
- `Verify defaults` checks live associations (browser HTTPS/XDG, file MIME, `FileManager1` D-Bus, portal environment).
- Shortcuts `SUPER + B`, `SUPER + E` and `SUPER + Return` follow the selected defaults.

### Desktop essentials

- **Smart Focus & notifications** — automatic do-not-disturb in fullscreen/sharing, timed silence (`yedotfileos focus 30m`), timestamps, copy/clear-by-app actions in history.
- **Networking & capture** — VPN quick-toggle, click-to-copy IP, recorder audio modes (`Off` / `System` / `Mic`), one-click GIF export and delete, screenshot annotation/OCR surface.
- **Automation & rules** — scheduled wallpaper rotation and night-light windows, GUI per-app Hyprland window rules (float, centre, pin, workspace, opacity), system health checks for failed systemd units and low disk space.
- **Accessibility** — UI text scaling (85–130%) and a High Contrast palette.
- **Notes, tasks, timers, screen time, virtual machines, servers and packages** — all panels inside the island, with a live Updates view for Fedora and Arch package managers.
- **Lock and login** — themed SDDM login and a built-in Wayland PAM lock screen with clock, Caps Lock/keyboard layout indicators, media controls, battery/network status and session actions.

### Settings, health and recovery

- **Studio** landing page with live status and Quick Setup checklist.
- Task-grouped Settings sidebar with search and matching-tab pills.
- Per-section **Reset** and full **JSON backup / restore**.
- **Clipboard & notification guards** — expanded password-manager MIME hint filtering in `scripts/clipboard.py`, clipboard entry/pinned counts in Launcher settings, and proactive inline **Add app rule** creation in **Settings → Island → Notifications**.
- **Shell watchdog (`yedotfileos-shell`)** — launched by Hyprland autostart; supports `--status` (JSON PID & crash counts), `--once` (no respawn), `--safe` (moves `settings.json` aside), and automatic safe boot after 3+ crashes in 60 seconds.
- **Health** tab showing core and optional dependencies with distro-specific install hints and one-click **Copy diagnostics** (redacted Markdown bundle stripping `$HOME`, `$USER`, hostname, IPs and secret tokens).
- **Version 2 & Updates** on **Settings → System → This machine** with `Yedotfileos v2.0.0`, `main`/`stable` channel selector, **Run update**, and **Copy rollback cmd**.
- `./setup recover` moves a broken `settings.json` aside without touching notes, tasks, profiles or `~/.config/hypr/custom`.
- `./setup rollback` restores the newest pre-update snapshot saved by `./setup update` and prints the saved `last-good-commit` SHA.

### CLI and IPC

`yedotfileos` drives the running shell from a terminal, script or assistant. Every command returns one JSON line:

```bash
yedotfileos status
yedotfileos timer start 25m Pomodoro
yedotfileos note add "Buy bread" --tint green
yedotfileos task add "Review the PR" --due tomorrow
yedotfileos theme set tokyo_night
yedotfileos wallpaper random
yedotfileos focus 30m
yedotfileos game on
yedotfileos lock
yedotfileos reload
yedotfileos capture screen
```

Theme systems, moods, defaults and health are also available directly over Quickshell IPC:

```bash
qs ipc call theme system material3      # or t3code, oled, macos, windows11, spatial, minimal
qs ipc call theme mood obsidian         # spatial, aurora, frosted, obsidian
qs ipc call theme accent "#8b5cf6"      # or empty/"auto" to follow the palette
qs ipc call defaults list
qs ipc call defaults set browser brave-origin.desktop
qs ipc call defaults launch files
qs ipc call health get
qs ipc call health refresh
```

---

## Installation

### Requirements

- **Fedora** or **Arch Linux** (rolling). The installer has distro-specific package lists; check the [package lists](packages/) and `./setup doctor` on your target release before installing.
- **Hyprland 0.55+** with Lua configuration (`~/.config/hypr/*.lua`); 0.56+ recommended
- **Quickshell 0.3+**
- A terminal or console for the initial install

### Install

```bash
git clone https://github.com/Youness187/Yedotfileos.git ~/yedotfileos
cd ~/yedotfileos
./setup install
```

`./setup install` installs missing packages, copies `home/` and `system/` into place, sets up the login screen, builds the Hyprland plugins and configures the surrounding programs. Run `./setup` with no command to pick from an interactive menu instead.

After changing files in the repository later:

```bash
./setup sync
```

Then reload Quickshell with <kbd>SUPER</kbd> <kbd>CTRL</kbd> <kbd>R</kbd> or **Settings → System → This machine → Reload**.

### Flags

| Flag | Effect |
|---|---|
| `--skip-packages` | install nothing; copy and build only |
| `--skip-system` | leave `/` alone — no login screen, no printing, no password prompt |
| `--skip-plugins` | skip shake-to-find and window glass plugins |
| `--skip-extras` | leave Nautilus, GTK and Nerd Font alone |
| `--shell-only` | only the shell and Hyprland: `~/.config/quickshell`, `~/.config/hypr` (never its `custom/` folder), shell data, wallpapers and the `yedotfileos` command. No `/`, no plugins, no extras and no other program's config. Remembered by `update` and `sync`; `./setup report` lists what it left out |
| `--full` | everything again and forget `--shell-only` |
| `--aur-helper yay\|paru` | Arch only: which AUR helper to use — built from the AUR if neither is installed |
| `--noconfirm` | accept the default at every question |
| `-n`, `--dry-run` | show what would happen without doing it |

### Other setup commands

```bash
./setup update       # snapshot state + save commit, git pull, then install again
./setup rollback     # restore newest pre-update snapshot and show last-good-commit
./setup sync         # copy home/ into $HOME (use -w to watch for saved changes)
./setup doctor       # check OS, Hyprland/Quickshell versions, dependencies and install state
./setup recover      # move settings.json safely into a timestamped backup
./setup export       # back up shell state and ~/.config/hypr/custom
                     # flags: --only-settings | --only-hypr | --include-apps
./setup import FILE  # restore an exported archive (--dry-run shows [new]/[overwrite] preview)
./setup report       # what a shell-only install left out and how to add it
./setup files        # list or restore installed files you edited or deleted
./setup check        # run the syntax checks CI runs (incl. yedotfileos-shell)
./setup uninstall    # remove installed files and restore what was moved aside
./setup help         # every verb and flag
./revert             # undo dotfiles/settings without removing installed packages
yedotfileos-shell --status  # JSON watchdog status, PID and recent crash count
```

Nothing is symlinked: `setup` copies files, keeps a backup of anything in the way and never overwrites a file you edited (it writes the new version beside it as `<name>.new`).

### Your own Hyprland changes

A file in `~/.config/hypr/custom/` named like a module in `~/.config/hypr/modules/` is loaded right after it, so it can override what the module set, and `./setup update` never touches it. A file that is not there is skipped.

```lua
-- ~/.config/hypr/custom/keybinds.lua
hl.bind("SUPER + D", hl.dsp.exec_cmd("drawio"), { description = "App: draw.io" })
```

The modules are `monitors`, `autostart`, `env`, `look`, `animations`, `input`, `keybinds` and `windowrules`. To change an existing key, use Settings → Keys instead.

---

## Components

| | Component | Project |
|---|---|---|
| 🪟 | Compositor | [Hyprland](https://hypr.land) |
| 🖱️ | Shake to find | [hypr-dynamic-cursors](https://github.com/VirtCode/hypr-dynamic-cursors) |
| 🫧 | Glass on windows | [hyprglass](https://github.com/hyprnux/hyprglass) |
| 🐚 | Desktop shell | [Quickshell](https://quickshell.org) |
| 🖼️ | Wallpaper daemon | [awww](https://github.com/LGFae/swww) |
| 🖥️ | Terminal | [kitty](https://sw.kovidgoyal.net/kitty/) |
| ⌨️ | Interactive shell | [zsh](https://www.zsh.org) · [oh-my-zsh](https://ohmyz.sh) |
| ❯ | Prompt | [starship](https://starship.rs) |
| 🎨 | Greeting | [fastfetch](https://github.com/fastfetch-cli/fastfetch) |
| 📊 | System monitor | [btop](https://github.com/aristocratos/btop) |
| 🎵 | Audio visualiser | [cava](https://github.com/karlstav/cava) |
| 📁 | File manager | [yazi](https://yazi-rs.github.io) |
| 🗂️ | File manager in a window | [Nautilus](https://apps.gnome.org/Nautilus/) |
| ✏️ | Editor | [neovim](https://neovim.io) |
| 🖼️ | Image viewer | [imv](https://sr.ht/~exec64/imv/) |
| 🪄 | Annotator | [satty](https://github.com/gabm/Satty) |
| 🔆 | Monitor brightness | [ddcutil](https://www.ddcutil.com) |
| 🖨️ | Printing | [CUPS](https://openprinting.github.io/cups/) · [Avahi](https://avahi.org) |
| 🔑 | Login screen | [SDDM](https://github.com/sddm/sddm) |

---

## Keys

Every key belongs to a profile: **Settings → Keys** changes any of them, including the compositor's, and switching profile switches them all. A few worth knowing first:

- <kbd>SUPER</kbd> <kbd>Return</kbd> terminal, <kbd>SUPER</kbd> <kbd>Space</kbd> launcher, <kbd>SUPER</kbd> <kbd>Q</kbd> close window
- <kbd>SUPER</kbd> <kbd>B</kbd> default browser, <kbd>SUPER</kbd> <kbd>E</kbd> default file manager
- <kbd>SUPER</kbd> <kbd>1</kbd>…<kbd>0</kbd> workspace on the current screen, <kbd>SUPER</kbd> <kbd>TAB</kbd> all workspaces at once
- <kbd>SUPER</kbd> <kbd>CTRL</kbd> <kbd>←</kbd> <kbd>→</kbd> other screen
- <kbd>SUPER</kbd> <kbd>X</kbd> session menu, <kbd>SUPER</kbd> <kbd>L</kbd> lock, <kbd>SUPER</kbd> <kbd>,</kbd> settings
- <kbd>SUPER</kbd> <kbd>H</kbd> every other key, shown on the island

Each modifier adds one meaning, so an unlearned key can be guessed from one you know:

| Modifier | Means | Example |
|---|---|---|
| <kbd>SUPER</kbd> | open, go to, or act on the focused window | <kbd>T</kbd> appearance, <kbd>F</kbd> full screen, <kbd>1</kbd> workspace 1 |
| <kbd>SHIFT</kbd> | stronger or second form of the same key | <kbd>Q</kbd> close, <kbd>SHIFT</kbd> <kbd>Q</kbd> kill; <kbd>SHIFT</kbd> <kbd>F</kbd> maximise; <kbd>SHIFT</kbd> <kbd>Space</kbd> float |
| <kbd>ALT</kbd> | the window goes there instead of you | <kbd>ALT</kbd> <kbd>1</kbd> sends window to workspace 1; <kbd>ALT</kbd> <kbd>←</kbd> <kbd>→</kbd> to the next screen |
| <kbd>CTRL</kbd> | the shell and screens rather than a window | <kbd>CTRL</kbd> <kbd>R</kbd> restart shell, <kbd>CTRL</kbd> <kbd>←</kbd> <kbd>→</kbd> focus a screen |

They combine: <kbd>SUPER</kbd> <kbd>ALT</kbd> <kbd>SHIFT</kbd> <kbd>←</kbd> <kbd>→</kbd> takes the whole workspace to the next screen. <kbd>ALT</kbd> <kbd>Tab</kbd> and the media keys keep their usual meaning.

---

## Support boundaries

### Platforms and versions

- **Distributions:** Fedora 42–44 / Nobara and Arch Linux (rolling).
- **Compositor:** Hyprland 0.55+ Lua configuration (`~/.config/hypr/*.lua`; 0.56+ recommended).
- **Shell:** Quickshell 0.3+.

### Default apps and browser file dialogs

- **MIME associations** (`~/.config/mimeapps.list`) control which app opens files, folders and links.
- **D-Bus `org.freedesktop.FileManager1`** (`~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service`, backed by Python `gi`) handles browser **Show in folder** requests independently of MIME defaults.
- **`xdg-desktop-portal` `FileChooser`** (`~/.config/xdg-desktop-portal/hyprland-portals.conf`) is separate from your file manager — it controls browser open/save dialogs. Install `xdg-desktop-portal-kde` (Dolphin-style dialogs) or `xdg-desktop-portal-termfilechooser` (terminal pickers such as yazi), then pick the backend in **Settings → Default Apps → Advanced compatibility**. A file manager cannot act as the upload dialog unless it ships a compatible portal backend.

### Optional hardware and feature dependencies

Run `./setup doctor` or open **Settings → System → Health** for live status and distro-specific install hints.

| Dependency | Enables | Notes |
|---|---|---|
| `bluez` (`bluez-utils` on Arch) | Bluetooth panel and toggles | Needs an adapter and `bluetoothd` |
| `ddcutil` / `brightnessctl` | External / laptop display brightness | `ddcutil` requires the `i2c_dev` kernel module |
| `grim` / `slurp` / `satty` / `tesseract` | Screenshot capture, annotation, OCR | `wl-screenrec` or `wf-recorder` for video |
| `hyprsunset` | Night light and evening schedule | Optional Wayland gamma daemon |
| `pass` / `gnupg` | Launcher password manager (`*`) | Initialise `~/.password-store` with `pass init` |
| `hypr-dynamic-cursors` | Shake-to-find cursor magnification | Built via `./setup plugins` |
| `hyprglass` | Window glass refraction effects | Built via `./setup plugins` |

### Safe recovery

- **Per-section reset:** restore individual sections in Settings without losing unrelated choices.
- **Full JSON backup / restore:** export or import every profile and machine setting in **Settings → System → Profiles & Recovery**.
- **Safe-mode reset:** `./setup recover` moves `~/.local/state/quickshell/settings.json` aside to a timestamped `settings.json.recovery-<YYYYMMDD-HHMMSS>` backup without touching notes, tasks, profiles or `~/.config/hypr/custom` (supports `--dry-run`).
- **Crash watchdog:** `yedotfileos-shell` logs non-zero Quickshell exits to `~/.local/state/quickshell/crash.log` and performs one safe boot after 3+ crashes in 60 seconds (`--status`, `--once`, `--safe`).
- **Update rollback:** `./setup update` captures a `pre-update-<YYYYMMDD-HHMMSS>.tar.gz` snapshot and `last-good-commit` before pulling; `./setup rollback` previews or restores the newest snapshot (supports `--dry-run`).
- **Selective state archives:** `./setup export [--only-settings | --only-hypr] [--include-apps]` and `./setup import <archive.tar.gz>` (with `[new]`/`[overwrite]` preview on `--dry-run`).
- **Redacted diagnostics:** `python3 home/.config/quickshell/scripts/health.py bundle` or **Settings → System → Health → Copy diagnostics**.

### Verification & tests

```bash
python3 -m unittest discover -s tests -v   # defaults, health redaction, monitors, setup CLI, watchdog
python3 tests/audit_dead_qml.py            # qmldir entries, SettingsService parity, orphan QML check
./setup check                              # syntax checks CI runs
./setup --dry-run sync                     # dry-run deployment smoke test
```

---

## Branches

Three long-lived branches, from most to least tested:

| Branch | Purpose |
|---|---|
| `stable` | Released versions only — the branch to install for daily use. Currently at v2.0.0. Only advances by merging a tested `main`, then tagging (e.g. `v2.1.0`). |
| `main` | Integration branch — the second tier, what runs on the maintainer's desktop while it is being tested for the next stable release. |
| `test` | Experiments and work in progress. Anything may break here; promote to `main` only once it works on the live desktop. |

Flow: `test` → `main` → `stable` → tag a release. CI (`.github/workflows/check.yml`) runs on all three; the release workflow accepts tags on `main` or `stable`.

```bash
git checkout test    # experiment
git checkout main    # tested on the desktop
git checkout stable  # released version to install
```

---

## Project layout

```
home/.config/quickshell/   the shell: bar, island, dock, lock, settings, services,
                           theme, components, scripts (Python helpers)
home/.config/hypr/         Hyprland Lua modules (monitors, keybinds, windowrules, …)
home/.config/{kitty,nvim,yazi,btop,cava,fastfetch,gtk-3.0,gtk-4.0,starship.toml}
                           the desk around the shell
home/.local/bin/yedotfileos        JSON-speaking CLI over Quickshell IPC
home/.local/bin/yedotfileos-shell  Quickshell watchdog and crash-recovery wrapper
home/.local/share/wallpapers       bundled wallpapers
system/                            login screen, printing and system drop-ins
packages/                          dnf, pacman and AUR package lists
tests/                             automated stdlib unittest suite and QML audit script
VERSION                            release version (2.0.0)
CHANGELOG.md                       release history
setup                              installer, updater, rollback, doctor, recovery and backup tool
revert                             undo dotfiles and settings without removing packages
```

---

## Credits

### Original project

**Yedotfileos is a fork of [impasto](https://github.com/andreumassanet/impasto) by [Andreu Massanet](https://github.com/andreumassanet).** The original shell, design language, palette engine, island architecture, dotfiles and installer are his work, released under the GNU GPL-3.0. Thank you for building and sharing it.

Fork changes and maintenance: [Youness187](https://github.com/Youness187).

### Inspirations credited by impasto

These projects are worth your time whether or not you use this repository. No code was copied from them; what carried over were ideas — one file per island state, one transient signal for every ephemeral event, and input debounced to one frame.

- [pocket-dots](https://github.com/diegoMalagrida/pocket-dots) — a notch on the top edge that every panel unfolds out of, coloured by the wallpaper
- [saneAspect](https://www.youtube.com/@saneAspect) — the Hyprland setups on YouTube that started all this
- [Tide-island](https://github.com/enhaoswen/Tide-island) — the closest thing to a complete dynamic island for Hyprland
- [ChillPill-Shell](https://github.com/LUCKYS1NGHH/ChillPill-Shell) — a dynamic pill bar built to stay light without a dedicated GPU
- [k4](https://github.com/k4ditano/k4) — a dynamic island bar with a documented plugin API

### Built on and bundled

Built on [Quickshell](https://quickshell.org) and [Hyprland](https://hypr.land). The pointer is [Bibata](https://github.com/ful1e5/Bibata_Cursor), repainted; the folders are [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme), re-pointed; the type is [Inter](https://rsms.me/inter/) and [JetBrains Mono](https://www.jetbrains.com/lp/mono/).

Six of the original palettes are other people's work, carried as they are: [Catppuccin](https://catppuccin.com) Mocha and Latte, [Tokyo Night](https://github.com/folke/tokyonight.nvim), [Gruvbox](https://github.com/morhetz/gruvbox), [Nord](https://www.nordtheme.com) and [Rosé Pine](https://rosepinetheme.com).

The fork's Material 3 Expressive, macOS Sequoia, Windows 11 Fluent, T3 Code and True OLED theme systems are inspired by those platforms and tools; their icons use Codicon and Material Design outline glyphs already present in the bundled Nerd Font. The T3 Code icon pack mirrors the thin-stroke visual style of [T3 Code](https://github.com/pingdotgg/t3code).

## License

Copyright © 2026 Andreu Massanet — original impasto project.  
Fork modifications copyright © 2026 Youness187 and contributors.

Released under the [GNU GPL-3.0](LICENSE).

You may use, study, change and share any of it. If you build on it and pass the result on, it stays under the GPL and its source stays available. Keep the header at the top of each file, which carries the original repository's address, and a line of credit back to impasto is the kind thing to do.
