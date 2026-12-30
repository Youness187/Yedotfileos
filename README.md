# Yedotfileos

**A Hyprland shell whose colours come from your wallpaper.**
One black island that changes shape, a desk of widgets under the windows,
and every program around it repainted by whatever wallpaper is up.

[The island](#the-island) ·
[The bar](#the-bar) ·
[The desktop](#the-desktop) ·
[Liquid glass](#liquid-glass) ·
[Installation](#installation) ·
[Support boundaries](#support-boundaries) ·
[Keys](#keys)

<p align="center">
  <img src=".github/assets/desktop.png" alt="Yedotfileos desktop with the dynamic island, workspace strip, and status bar showing wired Ethernet" width="100%">
</p>

It is a shell first and a dotfiles repository second — `home/.config/quickshell`
is most of the code, and the rest of `home/` is the desk around it: the
terminal, the prompt, the editors, the file managers, and the login screen.
**Change the wallpaper and all of it follows.**

## The island

**The island is one object that changes shape.** A black capsule in the middle
of the bar rests on the time and turns into everything else: the glance under
the pointer, the control centre, the launcher, the overview, a notification —
each the size of what is in it, with no title and no close button. What
is running sits either side of the time — a countdown, the track, or whatever
is using the microphone, the camera or the screen — and every module on the bar
opens into the island rather than into a popup of its own. A notification
arrives there with its buttons, and stays in the control centre's list.

<p align="center">
  <img src=".github/assets/network.png" alt="Network panel inside the island showing an active wired Ethernet connection" width="100%">
</p>

## The bar

**Four styles, one layout.** Pieces are dragged out of a catalogue onto a
picture of the bar, then drawn grouped round the island, spread to the edges,
all inside one capsule, or on a bezel across the top edge that the island
drops out of. The screen's corners can be rounded to match. A module tells you
something and opens its detail; a button opens something — any panel the control
centre does, the capture surface, or Settings. Each shows its symbol or its
ring, with its figure always, never or under the pointer — two settings for the
whole bar, and any piece can have a look of its own. The sides sit in capsules
or straight on the wallpaper, the workspace strip is dots, bars, rings or
numbers written out, and a tray holds the icons applications put there.

The network module supports both **Wi-Fi** and **wired Ethernet** — plugging in
a cable switches the bar icon and label to `Wired`, and the network panel lists
connected/plugged-in Ethernet interfaces with click-to-connect/disconnect.

**On more than one screen, every screen gets the whole bar**, and the island is
live on the one you are typing on. Each screen keeps widgets and notes of its
own and the dock is on all of them, a workspace number brings that workspace to
the screen you are on, and the brightness keys dim that screen — an external
monitor over DDC/CI.

## The desktop

**The palette comes out of the wallpaper.** Pick a wallpaper and its colours
reach everything at once: the island and the widgets, the terminal, neovim,
the GTK and Qt windows, and Nautilus down to its folders.
Eleven wallpapers come with it, and a video can be the wallpaper too.

**Any module can live on the wallpaper**, on a grid, in four shapes, drawn in
one of three themes: *Modern*, *Analogue* or *Sticker*. Right-click the
wallpaper to arrange it.

## Liquid glass

**Every layer picks its material**: the island and the bar, the dock, the
widgets and the terminal, each classic, glass or liquid. The windows can bend
the wallpaper at their edges too.

## Everything else, in the island

**Every tool is a panel of the island**, not a window: notes, tasks,
screen time, virtual machines, the servers you have running, and your
packages (with a live Updates tab for Fedora and Arch), and
<kbd>SUPER</kbd> <kbd>H</kbd> lists the key for each.

## Desktop essentials

- **Smart Focus & notifications**: automatic do-not-disturb during fullscreen
  apps and screen sharing, timed silence (`yedotfileos focus 30m`), timestamps,
  copy/clear-by-app actions in notification history.
- **Launcher & clipboard**: clickable mode strip, scientific/natural math
  (`=`: percentages, powers, functions, hex/bin), home-folder file search (`~`),
  session actions (`>`), `pass` password manager (`*` or
  <kbd>SUPER</kbd> <kbd>SHIFT</kbd> <kbd>P</kbd>: copy password/username/TOTP,
  generate, insert, edit, delete with auto-clearing suppressed clipboard),
  clipboard pinning (`Ctrl+P`), plain-text paste (`Alt+Enter`), and selective
  wipe preserving pinned entries.
- **Networking & capture**: VPN quick-toggle and click-to-copy IP in the
  network panel; recorder audio modes (`Off` / `System` / `Mic`) with one-click
  GIF export and delete.
- **Automation & rules**: scheduled wallpaper rotation and night light windows,
  GUI per-app Hyprland window rules (float, center, pin, workspace, opacity),
  system health checks for failed systemd units and low disk space.
- **Accessibility**: UI text scaling (85–130%) and a High Contrast palette.

## Lock and login

The login screen is themed before there is a session, and locking uses a
built-in Wayland PAM lock screen (`WlSessionLock`) with your blurred wallpaper,
clock, Caps Lock and keyboard-layout indicators, compact media controls,
battery/network status, and session actions.

## Installation

Fedora or Arch Linux and Hyprland 0.56 or newer, from a terminal or a console:

```bash
git clone https://github.com/andreumassanet/impasto.git ~/yedotfileos
cd ~/yedotfileos
./setup install
```

It installs what is missing, copies `home/` and `system/` into place, and sets
up the login screen, the plugins and the programs around the shell. Run
`./setup` alone to pick from a menu instead.

<details>
<summary><b>Flags</b></summary>
<br>

| Flag | |
|---|---|
| `--skip-packages` | install nothing; copy and build only |
| `--skip-system` | leave `/` alone — no login screen, no printing, and no password for it |
| `--skip-plugins` | no shake to find, no glass |
| `--skip-extras` | leave Nautilus, GTK, and Nerd Font alone |
| `--shell-only` | only the shell and Hyprland: `~/.config/quickshell`, `~/.config/hypr` (never its `custom/` folder), the shell's data, the wallpapers and the `yedotfileos` command. The packages are the full list, and `--skip-packages` installs none. No `/`, no plugins, no extras, no other program's config, and the palette is written to none of the other programs until you choose some in Settings › Appearance. Remembered, so `update` and `sync` keep to it, and `./setup report` says what it left out |
| `--full` | everything again, and forget `--shell-only` |
| `--aur-helper yay\|paru` | Arch only: which helper builds the AUR half — built from the AUR if you have neither |
| `--noconfirm` | take the default at every question |
| `-n`, `--dry-run` | say what would happen, and do none of it |

</details>

```bash
./setup update       # git pull, then install again — the same flags
./setup doctor       # check OS, Hyprland/Quickshell versions, deps and install state
./setup recover      # move settings.json aside safely into a timestamped backup
./setup export       # back up shell settings, data and ~/.config/hypr/custom
./setup import FILE  # restore an exported backup archive
./setup uninstall    # remove what it installed, and put back what it moved aside
./setup help         # every verb and flag
```

Nothing is linked: `setup` copies, keeps a backup of anything in the way, and
never overwrites a file you edited.

<details>
<summary><b>Your own Hyprland changes</b></summary>
<br>

A file in `~/.config/hypr/custom/` named like a module in
`~/.config/hypr/modules/` is loaded right after it, so it can change what the
module set, and `setup update` never touches it. A file that is not there is
skipped.

```lua
-- ~/.config/hypr/custom/keybinds.lua
hl.bind("SUPER + D", hl.dsp.exec_cmd("drawio"), { description = "App: draw.io" })
```

The modules are `monitors`, `autostart`, `env`, `look`, `animations`,
`input`, `keybinds` and `windowrules`. To change an existing key, use
Settings → Keys instead.

</details>

<details>
<summary><b>Components</b></summary>
<br>

| | | |
|---|---|---|
| 🪟 | Compositor | [Hyprland](https://hypr.land) |
| 🖱️ | Shake to find | [hypr-dynamic-cursors](https://github.com/VirtCode/hypr-dynamic-cursors) |
| 🫧 | Glass on the windows | [hyprglass](https://github.com/hyprnux/hyprglass) |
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

</details>

## Keys

Every key belongs to a profile: Settings → Keys changes any of them, the
compositor's included, and switching profile switches them all. A few worth
knowing first:

- <kbd>SUPER</kbd> <kbd>Return</kbd> a terminal, <kbd>SUPER</kbd> <kbd>Space</kbd>
  the launcher, <kbd>SUPER</kbd> <kbd>Q</kbd> closes the window
- <kbd>SUPER</kbd> <kbd>1</kbd>…<kbd>0</kbd> a workspace, on the screen you are
  on, <kbd>SUPER</kbd> <kbd>TAB</kbd> all of them at once
- <kbd>SUPER</kbd> <kbd>CTRL</kbd> <kbd>←</kbd> <kbd>→</kbd> the other screen
- <kbd>SUPER</kbd> <kbd>X</kbd> the session menu, <kbd>SUPER</kbd> <kbd>L</kbd>
  locks
- <kbd>SUPER</kbd> <kbd>H</kbd> every other key, on the island

Each modifier adds one meaning, so a key you have not learnt can be guessed
from one you have:

| Modifier | Means | For example |
|---|---|---|
| <kbd>SUPER</kbd> | open, go to, or act on the focused window | <kbd>T</kbd> appearance, <kbd>F</kbd> full screen, <kbd>1</kbd> workspace 1 |
| <kbd>SHIFT</kbd> | the stronger or second form of the same key | <kbd>Q</kbd> closes, <kbd>SHIFT</kbd> <kbd>Q</kbd> kills; <kbd>SHIFT</kbd> <kbd>F</kbd> maximises; <kbd>SHIFT</kbd> <kbd>Space</kbd> floats |
| <kbd>ALT</kbd> | the window goes there instead of you | <kbd>ALT</kbd> <kbd>1</kbd> sends it to workspace 1, <kbd>ALT</kbd> <kbd>←</kbd> <kbd>→</kbd> to the next screen |
| <kbd>CTRL</kbd> | the shell and the screens rather than a window | <kbd>CTRL</kbd> <kbd>B</kbd> the bar, <kbd>CTRL</kbd> <kbd>R</kbd> restarts the shell, <kbd>CTRL</kbd> <kbd>←</kbd> <kbd>→</kbd> focuses a screen |

They combine: <kbd>SUPER</kbd> <kbd>ALT</kbd> <kbd>SHIFT</kbd> <kbd>←</kbd>
<kbd>→</kbd> takes the whole workspace to the next screen. <kbd>ALT</kbd>
<kbd>Tab</kbd> and the media keys keep the meaning they have everywhere else.

## Support boundaries

### Platforms & versions

- **Distributions**: Fedora 42–44 / Nobara and Arch Linux (rolling).
- **Compositor**: Hyprland 0.55+ Lua configuration (`~/.config/hypr/*.lua`; 0.56+ recommended).
- **Shell**: Quickshell 0.3+.

### Default apps & browser file dialogs

- **MIME associations** (`~/.config/mimeapps.list`) control which app opens files, folders, and links.
- **D-Bus `org.freedesktop.FileManager1`** (`~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service`, backed by Python `gi`) handles browser **Show in folder** requests independently of MIME defaults.
- **`xdg-desktop-portal` `FileChooser`** (`~/.config/xdg-desktop-portal/hyprland-portals.conf`) is separate from your file manager — it controls browser open/save dialogs. Install `xdg-desktop-portal-kde` (for Dolphin-style dialogs) or `xdg-desktop-portal-termfilechooser` (for terminal pickers such as yazi), then pick the backend in **Settings → Default Apps**.

### Optional hardware & feature dependencies

Run `./setup doctor` or open **Settings → System → Health** for live status and distro-specific install hints:

| Dependency | Enables | Notes |
|---|---|---|
| `bluez` (`bluez-utils` on Arch) | Bluetooth panel and toggles | Needs an adapter and `bluetoothd` |
| `ddcutil` / `brightnessctl` | External / laptop display brightness | `ddcutil` requires the `i2c_dev` kernel module |
| `grim` / `slurp` / `satty` / `tesseract` | Screenshot capture, annotation, OCR | `wl-screenrec` or `wf-recorder` for video |
| `hyprsunset` | Night light and evening schedule | Optional Wayland gamma daemon |
| `pass` / `gnupg` | Launcher password manager (`*`) | Initialize `~/.password-store` with `pass init` |
| `hypr-dynamic-cursors` | Shake-to-find cursor magnification | Built via `./setup plugins` |
| `hyprglass` | Window glass refraction effects | Built via `./setup plugins` |

### Safe recovery

- **Per-section reset**: restore individual sections in Settings without losing unrelated choices.
- **Full JSON backup / restore**: export or import every profile and machine setting in **Settings → System → Profiles & Recovery**.
- **Safe-mode reset**: `./setup recover` moves `~/.local/state/quickshell/settings.json` aside to a timestamped `settings.json.recovery-<YYYYMMDD-HHMMSS>` backup without touching notes, tasks, profiles, or `~/.config/hypr/custom` (supports `--dry-run`).
- **Full state archives**: `./setup export` and `./setup import <archive.tar.gz>` back up and restore shell state plus `~/.config/hypr/custom`.

## Credits

These are worth your time whether or not you use this repository. No code was
copied from any of them; what carried over from the shells are ideas — one file
per island state, one transient signal for every ephemeral event, and input
debounced to one frame.

- [pocket-dots](https://github.com/diegoMalagrida/pocket-dots) — a notch on
  the top edge that every panel unfolds out of, coloured by the wallpaper
- [saneAspect](https://www.youtube.com/@saneAspect) — the Hyprland setups on
  YouTube that started all this
- [Tide-island](https://github.com/enhaoswen/Tide-island) — the closest thing to
  a complete dynamic island for Hyprland
- [ChillPill-Shell](https://github.com/LUCKYS1NGHH/ChillPill-Shell) — a dynamic
  pill bar built to stay light without a dedicated GPU
- [k4](https://github.com/k4ditano/k4) — a dynamic island bar with a documented
  plugin API

Built on [Quickshell](https://quickshell.org) and [Hyprland](https://hypr.land).
The pointer is [Bibata](https://github.com/ful1e5/Bibata_Cursor), repainted;
the folders are [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme),
re-pointed; the type is [Inter](https://rsms.me/inter/) and
[JetBrains Mono](https://www.jetbrains.com/lp/mono/). Six of the nine palettes
are other people's work, carried as they are:
[Catppuccin](https://catppuccin.com) Mocha and Latte,
[Tokyo Night](https://github.com/folke/tokyonight.nvim),
[Gruvbox](https://github.com/morhetz/gruvbox), [Nord](https://www.nordtheme.com)
and [Rosé Pine](https://rosepinetheme.com).

## License

Copyright © 2026 Andreu Massanet — released under the [GNU GPL-3.0](LICENSE).

You may use, study, change and share any of it. If you build on it and pass the
result on, it stays under the GPL and its source stays available. Keep the
header at the top of each file, which carries this repository's address, and a
line of credit back here is the kind thing to do.
