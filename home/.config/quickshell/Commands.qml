// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   C O M M A N D S                                                        │
// │   the shell over ipc · what the yedotfileos command calls                    │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

import "./services"

// One IPC target per noun, reached as `qs ipc call <target> <verb> <args>`
// and, more kindly, as `yedotfileos <target> <verb> <args>`. Every answer is a
// line of JSON: `{"ok": true, ...}` or `{"error": "..."}`, so a script or an
// assistant can read what happened and go on. Arguments arrive as strings;
// an optional one arrives empty.
Scope {
    id: root

    // The live bar's island, for the panels.
    property var island: null

    function ok(extra: var): string {
        return JSON.stringify(Object.assign({ ok: true }, extra ?? ({})))
    }

    function fail(message: string): string {
        return JSON.stringify({ error: message })
    }

    // "on", "off" or "toggle" against the current state; null if none.
    function switched(word: string, now: bool): var {
        const said = (word || "toggle").toLowerCase()
        if (["on", "true", "yes", "1"].indexOf(said) >= 0)
            return true
        if (["off", "false", "no", "0"].indexOf(said) >= 0)
            return false
        return said === "toggle" ? !now : null
    }

    // Helpers live here, not in a handler: every function of a handler is a
    // command, and a command takes only plain arguments.
    function noteRow(note: var): var {
        return { key: note.key, title: NotesService.titleOf(note), text: note.text,
                 tint: note.tint, archived: note.archived,
                 edited: new Date(note.edited).toISOString() }
    }

    function taskRow(task: var): var {
        return { key: task.key, text: task.text, notes: task.body, state: task.state,
                 due: task.due, overdue: TasksService.isOverdue(task) }
    }

    // A date as the board reads one: today, tomorrow, fri, 12 oct, +3,
    // 2026-10-12. Empty clears it; null is not a date.
    function day(when: string): var {
        if (!when)
            return ""
        const parsed = TasksService.parseDue(when)
        return parsed !== "" ? parsed : null
    }

    function machineDo(verb: string, name: string): string {
        if (!VmService.find(name))
            return root.fail(`no machine ${name}`)
        if (!VmService.act(verb, name))
            return root.fail(`busy with ${VmService.busy}, try again when it is done`)
        return root.ok({ name: name, asked: verb })
    }

    // ── STATUS ──────────────────────────────────────────────────────────────

    IpcHandler {
        target: "status"

        function get(): string {
            return root.ok({
                timer: TimerService.running
                    ? { label: TimerService.label, left: TimerService.display, paused: TimerService.paused }
                    : null,
                media: MediaService.available
                    ? { title: MediaService.title, artist: MediaService.artist, playing: MediaService.playing }
                    : null,
                notes: NotesService.count,
                tasks: { todo: TasksService.countIn("todo"), doing: TasksService.countIn("doing"),
                         done: TasksService.countIn("done") },
                machines: VmService.running.map(machine => machine.name),
                palette: ThemeService.activeId,
                wallpaper: WallpaperService.chosen,
                layout: CompositorService.windowLayout,
                game: SettingsService.gameMode,
                focus: SettingsService.doNotDisturb,
                silenced: NotificationService.silenced,
                autoSilenced: NotificationService.autoSilenced,
                nightLight: SunsetService.on,
                bluetooth: BluetoothService.enabled,
                customAccent: SettingsService.customAccent,
                iconTheme: SettingsService.iconTheme,
                glyphPack: SettingsService.glyphPack,
                uiDensity: SettingsService.uiDensity,
                uiBorderStyle: SettingsService.uiBorderStyle,
                designSystem: SettingsService.designSystem,
                shellMood: SettingsService.shellMood,
                volume: AudioService.volume,
                muted: AudioService.muted,
                brightness: BrightnessService.percent
            })
        }
    }

    // ── TIMER ───────────────────────────────────────────────────────────────

    IpcHandler {
        target: "timer"

        function start(duration: string, label: string): string {
            const milliseconds = TimerService.parse(duration)
            if (!(milliseconds > 0))
                return root.fail(`not a duration: "${duration}" (try 25m, 1h30m, 90s or 10:00)`)
            TimerService.start(milliseconds, label)
            return root.ok({ left: TimerService.display, label: TimerService.label })
        }

        function pause(): string {
            if (!TimerService.running)
                return root.fail("no timer is running")
            TimerService.pause()
            return root.ok({ left: TimerService.display })
        }

        function resume(): string {
            if (!TimerService.running)
                return root.fail("no timer is running")
            TimerService.resume()
            return root.ok({ left: TimerService.display })
        }

        function cancel(): string {
            if (!TimerService.running)
                return root.fail("no timer is running")
            TimerService.cancel()
            return root.ok()
        }

        function get(): string {
            return root.ok({ running: TimerService.running, paused: TimerService.paused,
                             label: TimerService.label, left: TimerService.display })
        }
    }

    // ── NOTES ───────────────────────────────────────────────────────────────

    IpcHandler {
        target: "note"

        function add(text: string, title: string, tint: string): string {
            if (!text && !title)
                return root.fail("a note needs some text")
            const tints = ["yellow", "pink", "blue", "green", "orange", "purple"]
            const key = NotesService.add(title || "", text || "", tints.indexOf(tint) >= 0 ? tint : "yellow")
            return root.ok({ key: key })
        }

        function list(): string {
            return root.ok({ notes: NotesService.live.map(note => root.noteRow(note)) })
        }

        function get(key: string): string {
            const note = NotesService.entry(key)
            return note ? root.ok({ note: root.noteRow(note) }) : root.fail(`no note ${key}`)
        }

        function append(key: string, text: string): string {
            const note = NotesService.entry(key)
            if (!note)
                return root.fail(`no note ${key}`)
            NotesService.update(key, { text: note.text ? `${note.text}\n${text}` : text })
            return root.ok({ key: key })
        }

        function archive(key: string): string {
            if (!NotesService.entry(key))
                return root.fail(`no note ${key}`)
            NotesService.archive(key, true)
            return root.ok({ key: key })
        }

        function remove(key: string): string {
            if (!NotesService.entry(key))
                return root.fail(`no note ${key}`)
            NotesService.remove(key)
            return root.ok({ key: key })
        }
    }

    // ── TASKS ───────────────────────────────────────────────────────────────

    IpcHandler {
        target: "task"

        readonly property var states: ["todo", "doing", "done"]

        function add(text: string, due: string, state: string, notes: string): string {
            if (!text)
                return root.fail("a task needs some text")
            const when = root.day(due)
            if (when === null)
                return root.fail(`not a date: "${due}" (try today, tomorrow, fri, 12 oct or 2026-10-12)`)
            if (state && states.indexOf(state) < 0)
                return root.fail(`not a state: "${state}" (todo, doing or done)`)
            const key = TasksService.add(text, when, state || "todo", notes || "")
            return root.ok({ key: key, due: when })
        }

        function list(state: string): string {
            if (state && states.indexOf(state) < 0)
                return root.fail(`not a state: "${state}" (todo, doing or done)`)
            const rows = state ? TasksService.inState(state) : TasksService.tasks
            return root.ok({ tasks: rows.map(task => root.taskRow(task)) })
        }

        function move(key: string, state: string): string {
            if (!TasksService.entry(key))
                return root.fail(`no task ${key}`)
            if (states.indexOf(state) < 0)
                return root.fail(`not a state: "${state}" (todo, doing or done)`)
            TasksService.setState(key, state)
            return root.ok({ key: key, state: state })
        }

        function done(key: string): string {
            return move(key, "done")
        }

        function due(key: string, when: string): string {
            if (!TasksService.entry(key))
                return root.fail(`no task ${key}`)
            const parsed = root.day(when)
            if (parsed === null)
                return root.fail(`not a date: "${when}"`)
            TasksService.setDue(key, parsed)
            return root.ok({ key: key, due: parsed })
        }

        function remove(key: string): string {
            if (!TasksService.entry(key))
                return root.fail(`no task ${key}`)
            TasksService.remove(key)
            return root.ok({ key: key })
        }
    }

    // ── PANELS ──────────────────────────────────────────────────────────────

    IpcHandler {
        target: "panel"

        readonly property var names: ["launcher", "controls", "overview", "appearance", "palette",
            "stats", "session", "notes", "board", "keys", "packages",
            "machines", "servers", "screentime", "player", "wifi", "bluetooth", "sound", "microphone", "brightness", "nightlight", "power", "record"]

        function open(name: string): string {
            if (names.indexOf(name) < 0)
                return root.fail(`not a panel: "${name}" (${names.join(", ")})`)
            root.island?.open(name)
            return root.ok({ panel: name })
        }

        function close(): string {
            root.island?.close()
            return root.ok()
        }

        function list(): string {
            return root.ok({ panels: names })
        }
    }

    // ── VIRTUAL MACHINES ────────────────────────────────────────────────────

    IpcHandler {
        target: "machine"

        function list(): string {
            return root.ok({ machines: VmService.machines.map(machine => ({
                name: machine.name, title: machine.title, running: machine.running,
                paused: machine.paused, cores: machine.cores, memory: machine.ram
            })) })
        }

        function start(name: string): string { return root.machineDo("start", name) }
        function stop(name: string): string { return root.machineDo("stop", name) }
        function kill(name: string): string { return root.machineDo("kill", name) }
        function pause(name: string): string { return root.machineDo("pause", name) }
        function resume(name: string): string { return root.machineDo("resume", name) }
        function open(name: string): string { return root.machineDo("open", name) }
    }

    // ── MUSIC ───────────────────────────────────────────────────────────────

    IpcHandler {
        target: "media"

        function get(): string {
            return root.ok({ media: MediaService.available
                ? { title: MediaService.title, artist: MediaService.artist,
                    player: MediaService.identity, playing: MediaService.playing }
                : null })
        }

        function play(): string {
            if (!MediaService.available)
                return root.fail("nothing to play")
            if (!MediaService.playing)
                MediaService.toggle()
            return root.ok({ playing: true })
        }

        function pause(): string {
            if (!MediaService.available)
                return root.fail("nothing is playing")
            if (MediaService.playing)
                MediaService.toggle()
            return root.ok({ playing: false })
        }

        function toggle(): string {
            if (!MediaService.available)
                return root.fail("nothing to play")
            const playing = !MediaService.playing
            MediaService.toggle()
            return root.ok({ playing: playing })
        }

        function next(): string {
            if (!MediaService.canNext)
                return root.fail("no next track")
            MediaService.next()
            return root.ok()
        }

        function prev(): string {
            if (!MediaService.canPrevious)
                return root.fail("no previous track")
            MediaService.previous()
            return root.ok()
        }
    }

    // ── CAPTURE ─────────────────────────────────────────────────────────────

    // The interactive ones: the capture surface, as its key opens it. A
    // shot of the whole screen to a file needs no shell, and the command
    // takes it itself.
    IpcHandler {
        target: "capture"

        function open(shape: string): string {
            if (CaptureService.shapes.indexOf(shape) < 0)
                return root.fail(`not a shape: "${shape}" (${CaptureService.shapes.join(", ")})`)
            CaptureService.open(shape, "photo", "file", CaptureService.settle)
            return root.ok({ shape: shape })
        }
    }

    // ── THE DESK ────────────────────────────────────────────────────────────

    IpcHandler {
        target: "game"

        function set(word: string): string {
            const on = root.switched(word, SettingsService.gameMode)
            if (on === null)
                return root.fail("on, off or toggle")
            SettingsService.set("gameMode", on)
            return root.ok({ game: on })
        }
    }

    IpcHandler {
        target: "layout"

        function set(name: string): string {
            const ids = CompositorService.windowLayouts.map(entry => entry.id)
            if (name === "next" || name === "") {
                CompositorService.cycleLayout()
                return root.ok({ layout: CompositorService.windowLayout })
            }
            if (ids.indexOf(name) < 0)
                return root.fail(`not a layout: "${name}" (${ids.join(", ")} or next)`)
            CompositorService.remember("general:layout", name)
            return root.ok({ layout: name })
        }
    }

    IpcHandler {
        target: "osk"

        function toggle(): string {
            if (!SettingsService.osk)
                return root.fail("the on-screen keyboard is off (setting osk)")
            OskService.toggle()
            return root.ok({ open: OskService.open })
        }
    }

    IpcHandler {
        target: "focus"

        function set(word: string): string {
            const raw = (word || "toggle").trim()
            const lower = raw.toLowerCase()
            if (lower === "on" || lower === "true" || lower === "yes" || lower === "1") {
                NotificationService.silenceFor(0)
                return root.ok({ focus: true, minutes: 0 })
            }
            if (lower === "off" || lower === "false" || lower === "no" || lower === "0") {
                NotificationService.silenceFor(-1)
                return root.ok({ focus: false, minutes: 0 })
            }
            if (lower === "toggle") {
                NotificationService.toggleDoNotDisturb()
                return root.ok({ focus: SettingsService.doNotDisturb, minutes: NotificationService.dndRemainingMinutes })
            }
            const milliseconds = TimerService.parse(raw)
            if (milliseconds > 0) {
                const minutes = Math.max(1, Math.round(milliseconds / 60000))
                NotificationService.silenceFor(minutes)
                return root.ok({ focus: true, minutes: minutes })
            }
            return root.fail("on, off, toggle, or a duration like 30m, 1h, 2h")
        }
    }

    IpcHandler {
        target: "nightlight"

        function set(word: string): string {
            const on = root.switched(word, SunsetService.on)
            if (on === null)
                return root.fail("on, off or toggle")
            if (!SunsetService.available)
                return root.fail("the night light needs hyprsunset")
            if (on !== SunsetService.on)
                SunsetService.toggle()
            return root.ok({ nightLight: on })
        }

        function schedule(word: string): string {
            const on = root.switched(word, SettingsService.nightLightSchedule)
            if (on === null)
                return root.fail("on, off or toggle")
            SettingsService.set("nightLightSchedule", on)
            return root.ok({ schedule: on, start: SettingsService.nightLightStart,
                             end: SettingsService.nightLightEnd })
        }
    }

    IpcHandler {
        target: "bar"

        function toggle(): void {
            SettingsService.set("barHidden", !SettingsService.barHidden)
        }
    }

    // ── SOUND AND LIGHT ─────────────────────────────────────────────────────

    IpcHandler {
        target: "volume"

        function set(percent: string): string {
            const value = parseInt(percent)
            if (isNaN(value) || value < 0 || value > AudioService.ceiling)
                return root.fail(`a volume from 0 to ${AudioService.ceiling}`)
            AudioService.setVolume(value)
            return root.ok({ volume: value })
        }

        function mute(word: string): string {
            const on = root.switched(word, AudioService.muted)
            if (on === null)
                return root.fail("on, off or toggle")
            if (on !== AudioService.muted)
                AudioService.toggleMute()
            return root.ok({ muted: on })
        }

        function get(): string {
            return root.ok({ volume: AudioService.volume, muted: AudioService.muted })
        }
    }

    IpcHandler {
        target: "brightness"

        function set(percent: string): string {
            const value = parseInt(percent)
            if (isNaN(value) || value < 0 || value > 100)
                return root.fail("a brightness from 0 to 100")
            // With the dim layer, the slider is what is set and read, so that
            // the layer follows the number.
            if (BrightnessService.belowFloor)
                BrightnessService.setSlider(value)
            else
                BrightnessService.setPercent(value)
            return root.ok({ brightness: value })
        }

        function get(): string {
            return root.ok({ brightness: BrightnessService.belowFloor
                ? BrightnessService.slider : BrightnessService.percent })
        }
    }

    // ── LOOKS ───────────────────────────────────────────────────────────────

    IpcHandler {
        target: "theme"

        function list(): string {
            return root.ok({ current: ThemeService.activeId,
                             palettes: ThemeService.availableThemes.map(entry => ({ id: entry.id, name: entry.name })) })
        }

        function set(id: string): string {
            if (!ThemeService.availableThemes.some(entry => entry.id === id))
                return root.fail(`not a palette: "${id}" (yedotfileos theme list)`)
            ThemeService.setTheme(id)
            return root.ok({ palette: id })
        }

        function accent(hex: string): string {
            const raw = (hex || "").trim()
            const lower = raw.toLowerCase()
            if (lower === "" || lower === "palette" || lower === "auto" || lower === "reset") {
                SettingsService.set("customAccent", "")
                return root.ok({ customAccent: "" })
            }
            if (!/^#[0-9a-fA-F]{6}$/.test(raw))
                return root.fail(`not a hex colour: "${hex}" (try #rrggbb, palette, or auto)`)
            const normalized = lower
            SettingsService.set("customAccent", normalized)
            return root.ok({ customAccent: normalized })
        }

        function mood(id: string): string {
            const raw = (id || "").trim().toLowerCase()
            const allowed = SettingsService.shellMoods.map(entry => entry.id)
            if (raw === "")
                return root.ok({ shellMood: SettingsService.shellMood, moods: allowed })
            if (allowed.indexOf(raw) < 0)
                return root.fail(`not a mood: "${id}" (${allowed.join(", ")})`)
            SettingsService.set("shellMood", raw)
            return root.ok({ shellMood: raw })
        }

        function system(id: string, mode: string): string {
            const raw = (id || "").trim().toLowerCase()
            const allowed = SettingsService.designSystems.map(entry => entry.id)
            if (raw === "")
                return root.ok({ designSystem: SettingsService.designSystem, systems: allowed })
            const legacy = Object.prototype.hasOwnProperty.call(
                SettingsService.legacyDesignSystemAliases, raw)
            if (allowed.indexOf(raw) < 0 && !legacy)
                return root.fail(`not a theme system: "${id}" (${allowed.join(", ")})`)
            const includeLayout = (mode || "").trim().toLowerCase() !== "style"
            ThemeService.applyDesignSystem(raw, includeLayout)
            return root.ok({
                designSystem: SettingsService.canonicalDesignSystem(raw),
                includeLayout: includeLayout
            })
        }
    }

    // ── BLUETOOTH ───────────────────────────────────────────────────────────

    IpcHandler {
        target: "bluetooth"

        function status(): string {
            return root.ok({
                available: BluetoothService.available,
                adapterName: BluetoothService.adapterName,
                enabled: BluetoothService.enabled,
                discoverable: BluetoothService.discoverable,
                discovering: BluetoothService.discovering,
                softBlocked: BluetoothService.softBlocked,
                hardBlocked: BluetoothService.hardBlocked,
                usingFallback: BluetoothService.usingFallback,
                connected: BluetoothService.connectedDevices.map(device => ({
                    name: device.name,
                    address: device.address,
                    batteryAvailable: device.batteryAvailable === true,
                    battery: device.batteryAvailable === true ? device.battery : null
                })),
                error: BluetoothService.lastError
            })
        }

        function power(word: string): string {
            const on = root.switched(word, BluetoothService.enabled)
            if (on === null)
                return root.fail("on, off or toggle")
            if (!BluetoothService.available && !BluetoothService.softBlocked)
                return root.fail("no Bluetooth adapter detected")
            if (on && BluetoothService.hardBlocked)
                return root.fail("Bluetooth is disabled by a hardware switch")
            BluetoothService.setPower(on)
            return root.ok({ enabled: on, asked: on ? "on" : "off" })
        }

        function discoverable(word: string): string {
            const on = root.switched(word, BluetoothService.discoverable)
            if (on === null)
                return root.fail("on, off or toggle")
            if (!BluetoothService.enabled)
                return root.fail("turn Bluetooth on first")
            BluetoothService.setDiscoverable(on)
            return root.ok({ discoverable: on, asked: on ? "on" : "off" })
        }

        function scan(): string {
            if (!BluetoothService.enabled)
                return root.fail("turn Bluetooth on first")
            BluetoothService.scan()
            return root.ok({ scanning: true })
        }

        function connect(address: string): string {
            const device = BluetoothService.findDevice((address || "").trim())
            if (!device)
                return root.fail(`no device "${address}"`)
            if (device.connected)
                return root.ok({ address: device.address, connected: true })
            BluetoothService.connectDevice(device)
            return root.ok({ address: device.address, asked: device.paired ? "connect" : "pair" })
        }

        function disconnect(address: string): string {
            const device = BluetoothService.findDevice((address || "").trim())
            if (!device)
                return root.fail(`no device "${address}"`)
            BluetoothService.disconnectDevice(device)
            return root.ok({ address: device.address, asked: "disconnect" })
        }
    }

    // ── ICONS ───────────────────────────────────────────────────────────────

    IpcHandler {
        target: "icons"

        function list(): string {
            return root.ok({
                iconTheme: SettingsService.iconTheme,
                glyphPack: SettingsService.glyphPack,
                themes: IconService.themes.map(item => ({ id: item.id, name: item.name })),
                packs: SettingsService.glyphPacks.map(item => item.id)
            })
        }

        function theme(name: string): string {
            const raw = (name || "").trim()
            const target = (raw === "auto" || raw === "default") ? "" : raw
            SettingsService.set("iconTheme", target)
            return root.ok({ iconTheme: target })
        }

        function pack(name: string): string {
            const raw = (name || "").trim().toLowerCase()
            const valid = SettingsService.glyphPacks.map(item => item.id)
            if (valid.indexOf(raw) < 0)
                return root.fail(`not a glyph pack: "${name}" (${valid.join(", ")})`)
            SettingsService.set("glyphPack", raw)
            return root.ok({ glyphPack: raw })
        }

        function set(slot: string, glyph: string): string {
            const key = (slot || "").trim()
            if (!key)
                return root.fail("icons set needs <slot> <glyph>")
            IconService.setCustomGlyph(key, glyph || "")
            return root.ok({ slot: key, glyph: glyph || "" })
        }

        function reset(): string {
            IconService.resetAllGlyphs()
            IconService.resetAllAppOverrides()
            SettingsService.set("iconTheme", "")
            SettingsService.set("glyphPack", "nerd")
            return root.ok({ reset: true })
        }
    }

    IpcHandler {
        target: "wallpaper"

        // Kept as it was: the file manager's "Set as Wallpaper" calls it.
        function set(path: string): string {
            if (!path)
                return "usage: qs ipc call wallpaper set <path>"
            WallpaperService.apply(path)
            return path
        }

        function list(): string {
            return root.ok({ current: WallpaperService.chosen,
                             wallpapers: WallpaperService.wallpapers.concat(WallpaperService.animated) })
        }

        function random(): string {
            const all = WallpaperService.wallpapers.filter(path => path !== WallpaperService.chosen)
            if (all.length === 0)
                return root.fail("no other wallpaper")
            const path = all[Math.floor(Math.random() * all.length)]
            WallpaperService.apply(path)
            return root.ok({ wallpaper: path })
        }

        function rotate(minutes: string): string {
            const raw = (minutes || "").trim().toLowerCase()
            if (raw === "") {
                const favs = WallpaperService.favourites.filter(
                    entry => entry && entry.path && !WallpaperService.isMotion(entry.path))
                const pool = (SettingsService.wallpaperRotateFavourites && favs.length > 1)
                    ? favs : WallpaperService.wallpapers
                const hasOther = pool.some(
                    entry => entry && entry.path && entry.path !== WallpaperService.currentWallpaper)
                if (!hasOther)
                    return root.fail("no other wallpaper to rotate to")
                WallpaperService.rotateNow()
                return root.ok({ rotated: true, wallpaper: WallpaperService.chosen })
            }
            if (raw === "off" || raw === "0") {
                SettingsService.set("wallpaperRotateMinutes", 0)
                return root.ok({ minutes: 0 })
            }
            const parsedMs = /^\d+$/.test(raw) ? parseInt(raw, 10) * 60000 : TimerService.parse(raw)
            if (!(parsedMs > 0))
                return root.fail(`not an interval: "${minutes}" (try 15m, 1h, 60 or off)`)
            const mins = Math.max(1, Math.round(parsedMs / 60000))
            SettingsService.set("wallpaperRotateMinutes", mins)
            return root.ok({ minutes: mins })
        }
    }

    // ── CLIPBOARD ───────────────────────────────────────────────────────────

    IpcHandler {
        target: "clipboard"

        function list(): string {
            return root.ok({
                entries: ClipboardService.entries.map(entry => ({
                    key: entry.key,
                    kind: entry.kind,
                    preview: entry.preview,
                    pinned: entry.pinned === true,
                    bytes: entry.bytes,
                    copied: entry.copied
                }))
            })
        }

        function pin(key: string): string {
            if (!key)
                return root.fail("clipboard pin needs <key>")
            if (!ClipboardService.entries.some(entry => entry.key === key))
                return root.fail(`no clipboard entry ${key}`)
            ClipboardService.pin(key)
            return root.ok({ key: key })
        }

        function wipe(all: string): string {
            const flag = (all || "").toLowerCase()
            const wipeAll = flag === "all" || flag === "true" || flag === "1"
            ClipboardService.wipe(wipeAll)
            return root.ok({ all: wipeAll })
        }
    }

    // ── PASS ────────────────────────────────────────────────────────────────

    IpcHandler {
        target: "pass"

        function list(): string {
            return root.ok({
                available: PassService.available,
                initialized: PassService.initialized,
                entries: PassService.entries.map(entry => ({
                    name: entry.name,
                    folder: entry.folder,
                    label: entry.label
                }))
            })
        }

        function copy(name: string): string {
            if (!name)
                return root.fail("pass copy needs <name>")
            PassService.copyPassword(name)
            return root.ok({ name: name, asked: "copy" })
        }

        function user(name: string): string {
            if (!name)
                return root.fail("pass user needs <name>")
            PassService.copyUsername(name)
            return root.ok({ name: name, asked: "copy-user" })
        }

        function otp(name: string): string {
            if (!name)
                return root.fail("pass otp needs <name>")
            PassService.copyOtp(name)
            return root.ok({ name: name, asked: "copy-otp" })
        }

        function generate(name: string, length: string): string {
            if (!name)
                return root.fail("pass generate needs <name>")
            const parsed = length ? parseInt(length, 10) : 24
            const finalLength = isNaN(parsed) ? 24 : Math.max(8, Math.min(128, parsed))
            PassService.generate(name, finalLength, true, "", "", false)
            return root.ok({ name: name, length: finalLength, asked: "generate" })
        }

        function remove(name: string): string {
            if (!name)
                return root.fail("pass remove needs <name>")
            PassService.remove(name)
            return root.ok({ name: name, asked: "remove" })
        }
    }

    // ── DEFAULT APPS ────────────────────────────────────────────────────────

    IpcHandler {
        target: "defaults"

        function list(): string {
            return root.ok({
                roles: DefaultsService.roles.map(role => ({
                    id: role.id,
                    label: role.label,
                    currentId: role.currentId,
                    currentName: role.currentApp ? role.currentApp.name : ""
                })),
                fileChooser: DefaultsService.fileChooser.current ?? "",
                portals: (DefaultsService.fileChooser.portals ?? []).map(p => ({
                    id: p.id,
                    label: p.label
                }))
            })
        }

        function set(role: string, desktopId: string): string {
            const roleKey = (role || "").trim().toLowerCase()
            const targetId = (desktopId || "").trim()
            if (!roleKey || !targetId)
                return root.fail("defaults set needs <role> <desktopId>")
            if (DefaultsService.roles.length > 0 && !DefaultsService.roleOf(roleKey))
                return root.fail(`unknown role "${role}"`)
            DefaultsService.setDefault(roleKey, targetId)
            return root.ok({ role: roleKey, desktopId: targetId, asked: "set" })
        }

        function launch(role: string): string {
            const roleKey = (role || "").trim().toLowerCase()
            if (!roleKey)
                return root.fail("defaults launch needs <role>")
            if (DefaultsService.roles.length > 0 && !DefaultsService.roleOf(roleKey))
                return root.fail(`unknown role "${role}"`)
            DefaultsService.launch(roleKey)
            return root.ok({ role: roleKey, launched: true })
        }

        function portal(id: string): string {
            const target = (id || "").trim().toLowerCase()
            if (!target)
                return root.fail("defaults portal needs <portalId>")
            DefaultsService.setFileChooser(target)
            return root.ok({ portal: target, asked: "set-portal" })
        }
    }

    // ── FEATURE HEALTH ──────────────────────────────────────────────────────

    IpcHandler {
        target: "health"

        function get(): string {
            return root.ok({
                loaded: HealthService.loaded,
                loading: HealthService.loading,
                distro: HealthService.distro,
                lastChecked: HealthService.lastChecked,
                lastError: HealthService.lastError,
                summary: HealthService.summary,
                checks: HealthService.checks
            })
        }

        function refresh(): string {
            HealthService.refresh()
            return root.ok({ asked: "refresh" })
        }
    }

    // ── THE ISLAND SAYS SOMETHING ───────────────────────────────────────────

    IpcHandler {
        target: "osd"

        // Not `show`: `qs ipc show` is a command of its own.
        function say(text: string, icon: string): string {
            if (!text)
                return root.fail("say something")
            OsdService.requested(icon || "󰍡", text, -1)
            return root.ok()
        }
    }

    // ── SESSION ─────────────────────────────────────────────────────────────

    IpcHandler {
        target: "lock"

        function lock(): string {
            LockService.lock()
            return root.ok()
        }
    }

    IpcHandler {
        target: "shell"

        function reload(): void {
            Quickshell.reload(false)
        }
    }
}
