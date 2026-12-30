// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   L A U N C H E R   S E R V I C E                                        │
// │   application index · search, math, clipboard, files, pass               │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../theme"

// Application index and launcher query logic.
//
// The first character selects the mode: plain text searches applications, and
// a sigil switches to calculator, shell entries (`>`), windows, timer,
// clipboard, emoji, files, or pass passwords. Modes are strictly declarative
// (never read `query` or call `modeFor`/`termFor`) to avoid binding loops.
QtObject {
    id: root

    readonly property int maxResults: SettingsService.launcherResults

    // The prefix-less mode must be last. Sigils come from the settings
    // (`SettingsService.launcherPrefixDefaults`).
    readonly property var modes: [
        { id: "calculate", prefix: SettingsService.launcherPrefix("calculate"),
          label: Tr.t("Calculate"), shortLabel: Tr.t("Math"), icon: IconService.glyph("mode.calculate", "󰃬"),
          hint: Tr.t("Work something out") },
        { id: "desk",      prefix: SettingsService.launcherPrefix("desk"),
          label: Tr.t("Desk"), shortLabel: Tr.t("Desk"), icon: IconService.glyph("mode.desk", "󰍜"),
          hint: Tr.t("Open a panel or an action") },
        { id: "windows",   prefix: SettingsService.launcherPrefix("windows"),
          label: Tr.t("Windows"), shortLabel: Tr.t("Windows"), icon: IconService.glyph("mode.windows", "󰖯"),
          hint: Tr.t("Find an open window") },
        { id: "timer",     prefix: SettingsService.launcherPrefix("timer"),
          label: Tr.t("Timer"), shortLabel: Tr.t("Timer"), icon: IconService.glyph("mode.timer", "󰔟"),
          hint: Tr.t("Start a countdown") },
        { id: "clipboard", prefix: SettingsService.launcherPrefix("clipboard"),
          label: Tr.t("Clipboard"), shortLabel: Tr.t("Clip"), icon: IconService.glyph("mode.clipboard", "󰅍"),
          hint: Tr.t("Copy something again") },
        { id: "emoji",     prefix: SettingsService.launcherPrefix("emoji"),
          label: Tr.t("Emoji"), shortLabel: Tr.t("Emoji"), icon: IconService.glyph("mode.emoji", "󰇲"),
          hint: Tr.t("Copy an emoji") },
        { id: "files",     prefix: SettingsService.launcherPrefix("files"),
          label: Tr.t("Files"), shortLabel: Tr.t("Files"), icon: IconService.glyph("mode.files", "󰈞"),
          hint: Tr.t("Search files in your home folder") },
        { id: "pass",      prefix: SettingsService.launcherPrefix("pass"),
          label: Tr.t("Passwords"), shortLabel: Tr.t("Pass"), icon: IconService.glyph("mode.pass", "󰌋"),
          hint: Tr.t("Manage passwords with pass") },
        { id: "apps",      prefix: "",
          label: Tr.t("Apps"), shortLabel: Tr.t("Apps"), icon: IconService.glyph("mode.apps", "󰀻"),
          hint: Tr.t("Search applications") }
    ]

    readonly property var primaryModeOrder: [
        "apps", "files", "calculate", "clipboard", "desk"
    ]

    readonly property var secondaryModeOrder: [
        "pass", "windows", "timer", "emoji"
    ]

    readonly property var modeBarOrder:
        root.primaryModeOrder.concat(root.secondaryModeOrder)

    readonly property var modeBarItems: {
        const items = []
        for (const id of root.modeBarOrder) {
            const found = root.modes.find(mode => mode.id === id)
            if (found)
                items.push(found)
        }
        return items
    }

    function visibleModeItems(expanded: bool): var {
        const showAll = SettingsService.launcherAllModes || expanded === true
        const order = showAll
            ? root.primaryModeOrder.concat(root.secondaryModeOrder)
            : root.primaryModeOrder.slice()
        if (!showAll) {
            const activeId = root.modeFor(root.query).id
            if (root.secondaryModeOrder.indexOf(activeId) >= 0
                    && order.indexOf(activeId) < 0)
                order.push(activeId)
        }
        const items = []
        for (const id of order) {
            const found = root.modes.find(mode => mode.id === id)
            if (found)
                items.push(found)
        }
        return items
    }

    readonly property var visibleModeBarItems: root.visibleModeItems(false)

    function modeFor(query: string): var {
        const raw = query ?? ""
        for (const mode of root.modes) {
            if (mode.prefix !== "" && raw.startsWith(mode.prefix))
                return mode
        }
        return root.modes[root.modes.length - 1]
    }

    function termFor(query: string): string {
        return (query ?? "").slice(root.modeFor(query).prefix.length).trim()
    }

    function emptyText(modeId: string, query: string): string {
        switch (modeId) {
        case "calculate":
            return Tr.t("Try 12 * 34, 15% of 240, 10 km to miles, 100 usd to eur, btc price")
        case "desk":
            return Tr.t("Nothing on the desk by that name")
        case "windows":
            return Tr.t("No window by that name is open")
        case "timer":
            return Tr.t("A duration — 25m, 90s, 1:30")
        case "clipboard":
            return ClipboardService.entries.length === 0
                ? Tr.t("Nothing has been copied yet")
                : Tr.t("Nothing copied says that")
        case "emoji":
            return Tr.t("No emoji by that name")
        case "files":
            if (root.fileSearching)
                return Tr.t("Searching…")
            return root.termFor(query).length < 2
                ? Tr.t("Type at least two letters")
                : Tr.t("No files match that name")
        case "pass":
            if (PassService.loading)
                return Tr.t("Loading password store…")
            return Tr.t("No password entries match that name")
        default:
            return Tr.t("No application matches. Type %1 for what the shell itself can do.")
                .arg(SettingsService.launcherPrefix("desk"))
        }
    }

    function stepMode(delta: int, expanded = false): void {
        const items = root.visibleModeItems(expanded === true)
        if (items.length === 0)
            return
        const current = root.modeFor(root.query).id
        const index = items.findIndex(item => item.id === current)
        const next = items[(index + delta + items.length) % items.length]
        root.query = next.prefix
    }

    // ── QUERY AND SIZE ──────────────────────────────────────────────────────
    //
    // The query lives here, not in the panel, because with `launcherFits` the
    // panel height depends on the results and the island must know its size
    // before the panel exists. Cleared when the panel closes.
    property string query: ""

    property var fileResults: []
    property string fileTerm: ""
    property bool fileSearching: false

    readonly property string calcScript:
        Quickshell.shellPath("scripts/launcher_calc.py")
    property var calcResult: null
    property string calcTerm: ""
    property string calcMode: ""
    property string calcPendingTerm: ""
    property string calcPendingMode: ""
    property string calcActiveTerm: ""
    property string calcActiveMode: ""
    property bool calcLoading: false
    property int calcSeq: 0
    property var lastCalcAnswer: null

    onQueryChanged: {
        root.updateFileSearch()
        root.updateCalcSearch()
    }

    function updateFileSearch(): void {
        if (root.modeFor(root.query).id !== "files") {
            root.fileDebounce.stop()
            root.fileSearching = false
            if (root.fileResults.length > 0)
                root.fileResults = []
            return
        }
        const term = root.termFor(root.query)
        if (term.length < 2) {
            root.fileDebounce.stop()
            root.fileSearching = false
            root.fileTerm = term
            root.fileResults = []
            return
        }
        root.fileDebounce.restart()
    }

    function updateCalcSearch(): void {
        const modeId = root.modeFor(root.query).id
        const raw = root.termFor(root.query)
        const isCalcMode = modeId === "calculate"
        const isPlainCalc = modeId === "apps"
            && !root.parseSearchBang(raw)
            && root.looksLikeMath(raw)

        if ((!isCalcMode && !isPlainCalc) || raw === "") {
            root.calcDebounce.stop()
            root.calcProcess.running = false
            root.calcLoading = false
            root.calcPendingTerm = ""
            root.calcPendingMode = ""
            if (root.calcResult !== null || root.calcTerm !== "") {
                root.calcTerm = ""
                root.calcMode = ""
                root.calcResult = null
            }
            return
        }

        if (root.calcTerm === raw && root.calcMode === modeId && root.calcResult !== null) {
            root.calcDebounce.stop()
            root.calcLoading = false
            return
        }

        root.calcPendingTerm = raw
        root.calcPendingMode = modeId
        root.calcDebounce.interval = root.looksLikeNetworkCalc(raw) ? 220 : 45
        root.calcDebounce.restart()
    }

    readonly property Timer calcDebounce: Timer {
        interval: 45
        onTriggered: root.runCalc()
    }

    function runCalc(): void {
        const modeId = root.modeFor(root.query).id
        const raw = root.termFor(root.query)
        if (raw === "" || raw !== root.calcPendingTerm || modeId !== root.calcPendingMode)
            return
        root.calcSeq = root.calcSeq + 1
        const reqId = root.calcSeq
        root.calcActiveTerm = raw
        root.calcActiveMode = modeId
        root.calcLoading = true
        root.calcProcess.running = false
        const args = [
            "python3",
            root.calcScript,
            "eval",
            "--mode", modeId === "calculate" ? "calc" : "plain",
            "--req-id", String(reqId)
        ]
        if (typeof root.lastCalcAnswer === "number" && Number.isFinite(root.lastCalcAnswer))
            args.push("--ans", String(root.lastCalcAnswer))
        args.push("--", raw)
        root.calcProcess.command = args
        root.calcProcess.running = true
    }

    readonly property Process calcProcess: Process {
        onExited: {
            if (!root.calcProcess.running)
                root.calcLoading = false
        }
        stdout: StdioCollector {
            onStreamFinished: {
                const trimmed = (text ?? "").trim()
                if (trimmed === "") {
                    if (!root.calcProcess.running)
                        root.calcLoading = false
                    return
                }
                let data = null
                try {
                    data = JSON.parse(trimmed)
                } catch (error) {
                    console.warn("Cannot parse launcher calc result:", error)
                    if (!root.calcProcess.running)
                        root.calcLoading = false
                    return
                }
                if (!data || data.reqId !== root.calcSeq)
                    return
                const modeId = root.modeFor(root.query).id
                const raw = root.termFor(root.query)
                if (raw !== root.calcActiveTerm || modeId !== root.calcActiveMode)
                    return
                root.calcLoading = false
                root.calcTerm = raw
                root.calcMode = modeId
                root.calcResult = data
            }
        }
    }

    readonly property Timer fileDebounce: Timer {
        interval: 180
        onTriggered: root.searchFiles()
    }

    function searchFiles(): void {
        const term = root.termFor(root.query)
        if (root.modeFor(root.query).id !== "files" || term.length < 2)
            return
        root.fileTerm = term
        root.fileSearching = true
        root.fileSearchProcess.running = false
        root.fileSearchProcess.command = [
            "sh", "-c",
            'term="$1"\n'
            + 'if command -v fd >/dev/null 2>&1; then\n'
            + '    fd --max-results 40 --exclude .git --exclude node_modules --exclude .cache --fixed-strings -- "$term" "$HOME"\n'
            + 'elif command -v fdfind >/dev/null 2>&1; then\n'
            + '    fdfind --max-results 40 --exclude .git --exclude node_modules --exclude .cache --fixed-strings -- "$term" "$HOME"\n'
            + 'else\n'
            + '    find "$HOME" \\( -name .git -o -name node_modules -o -name .cache \\) -prune -o -iname "*$term*" -print 2>/dev/null | head -n 40\n'
            + 'fi',
            "sh", term
        ]
        root.fileSearchProcess.running = true
    }

    readonly property Process fileSearchProcess: Process {
        onExited: root.fileSearching = false
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.modeFor(root.query).id !== "files"
                        || root.termFor(root.query) !== root.fileTerm)
                    return
                const home = Quickshell.env("HOME") || ""
                const rows = []
                for (const raw of text.split("\n")) {
                    const path = raw.trim()
                    if (path === "")
                        continue
                    const cut = path.lastIndexOf("/")
                    const name = cut >= 0 ? path.slice(cut + 1) : path
                    const dir = cut > 0 ? path.slice(0, cut) : "/"
                    const prettyDir = home !== "" && dir.startsWith(home)
                        ? `~${dir.slice(home.length)}` : dir
                    rows.push({
                        kind: "file",
                        id: path,
                        icon: "󰈞",
                        name: name,
                        subtitle: prettyDir,
                        path: path,
                        dir: dir
                    })
                }
                root.fileResults = rows
            }
        }
    }

    readonly property var results: root.search(root.query)

    // ── INDEX ───────────────────────────────────────────────────────────────
    //
    // A phone book's A–Z down the side of the whole list: alphabetical order,
    // nothing typed, and more applications than fit.
    readonly property bool indexed: root.order === "alphabetical"
        && root.query === "" && root.results.length > root.maxResults

    // The letter an application files under: its first letter without an
    // accent, or # for anything else.
    function letterOf(name: string): string {
        const first = (name ?? "").normalize("NFD").charAt(0).toUpperCase()
        return first >= "A" && first <= "Z" ? first : "#"
    }

    // Each letter present, once, with the row it starts at.
    readonly property var letters: {
        if (!root.indexed)
            return []
        const out = []
        root.results.forEach((entry, index) => {
            const letter = root.letterOf(entry.name)
            if (!out.some(known => known.letter === letter))
                out.push({ letter: letter, index: index })
        })
        return out
    }

    // Panel metrics, shared with the layout so the height math stays in sync.
    readonly property int fieldHeight: Math.round((SettingsService.launcherCompact ? 44 : 46) * Theme.density)
    readonly property int modeBarHeight: 30
    readonly property int hintBarHeight: 24
    readonly property int shelfHeight: 78
    readonly property int inspectorWidth: 268
    readonly property int paneSpacing: 14
    readonly property int rowHeight: Math.round((SettingsService.launcherCompact ? 40 : 52) * Theme.density)
    readonly property int rowSpacing: SettingsService.launcherCompact ? 2 : 4
    readonly property int gap: SettingsService.launcherCompact ? 6 : 10

    // Top up to 7 apps for the empty-query Quick-Launch App Shelf. Always
    // ranked by frecency + dock-pin bonus, and never depends on `query`,
    // `results`, `modeFor`, or `termFor`.
    readonly property var quickApps: {
        if (!root.applications || root.applications.length === 0)
            return []
        const list = root.applications.slice()
        list.sort((a, b) => {
            const weight = root.weightOf(b) - root.weightOf(a)
            if (Math.abs(weight) > 0.0001)
                return weight
            const keptA = root.favourites.indexOf(a.id)
            const keptB = root.favourites.indexOf(b.id)
            if (keptA >= 0 && keptB >= 0 && keptA !== keptB)
                return keptA - keptB
            return a.name.localeCompare(b.name, undefined, { sensitivity: "base" })
        })
        return list.slice(0, 7)
    }

    readonly property bool showsShelf: !SettingsService.launcherCompact && root.modeFor(root.query).id === "apps"
        && root.termFor(root.query) === "" && root.quickApps.length > 0

    readonly property int appColumns: 4
    readonly property int appCellHeight: Math.round(98 * Theme.density)
    readonly property bool appGrid:
        root.modeFor(root.query).id === "apps" && SettingsService.launcherLayout === "grid"

    // The emoji mode's row of groups, under the mode strip.
    readonly property int stripHeight: 30
    readonly property bool showsStrip: root.modeFor(root.query).id === "emoji"
    readonly property bool showsHintBar: !SettingsService.launcherCompact

    readonly property int panelWidth:
        Math.round((SettingsService.launcherPreview ? 780 : (SettingsService.launcherCompact ? 600 : 680)) * Theme.islandPanelScale)

    readonly property int resultsPaneWidth: SettingsService.launcherPreview
        ? root.panelWidth - 2 * Theme.panelPadding - root.inspectorWidth - root.paneSpacing
        : root.panelWidth - 2 * Theme.panelPadding

    // The emoji mode is a grid of glyphs rather than rows: square cells, as
    // many to a line as the active results pane holds.
    readonly property int emojiCell: 52
    readonly property int emojiColumns:
        Math.max(4, Math.floor(root.resultsPaneWidth / root.emojiCell))

    // Field, optional classic chrome, emoji groups, shelf and hint bar.
    readonly property int chromeHeight: root.fieldHeight
        + (SettingsService.launcherCompact ? 0 : root.modeBarHeight)
        + (SettingsService.launcherCompact ? (root.showsStrip ? 2 : 1) : 3) * root.gap
        + (SettingsService.launcherCompact ? 0 : 1)
        + (root.showsShelf ? root.shelfHeight + root.gap : 0)
        + (root.showsStrip ? root.stripHeight + root.gap : 0)
        + (root.showsHintBar ? root.hintBarHeight + root.gap : 0)

    // At least one row, for the "no results" line. Grids count lines of
    // cells, capped at the same number as a list of rows.
    readonly property int rows: root.showsStrip
        ? Math.max(1, Math.min(Math.ceil(root.results.length / root.emojiColumns),
                               root.maxResults))
        : (root.appGrid
            ? Math.max(1, Math.min(Math.ceil(root.results.length / root.appColumns),
                                   Math.max(2, Math.ceil(root.maxResults / 2))))
            : Math.max(1, Math.min(root.results.length, root.maxResults)))

    function listHeight(rows: int): int {
        return rows * root.rowHeight + (rows - 1) * root.rowSpacing
    }

    // A full grid stops where a full list does, strip included, so the two
    // modes open to one height; the grid scrolls under its last partial line.
    function heightFor(rows: int): int {
        const list = root.showsStrip
            ? Math.min(rows * root.emojiCell,
                       root.listHeight(root.maxResults) - root.stripHeight - root.gap)
            : (root.appGrid ? rows * root.appCellHeight : root.listHeight(rows))
        return root.chromeHeight + list + 2 * Theme.panelPadding
    }

    // Fixed height with a scrolling list, or (`launcherFits`) sized to the
    // results up to `maxResults` rows.
    readonly property int panelHeight:
        SettingsService.launcherFits ? root.heightFor(root.rows)
            : Math.round((SettingsService.launcherCompact ? 500 : 620) * Theme.islandPanelScale)

    // Whitelisted math identifiers mapped to JS `Math` equivalents.
    readonly property var mathSymbols: ({
        pi: "Math.PI",
        e: "Math.E",
        tau: "(2 * Math.PI)",
        sqrt: "Math.sqrt",
        cbrt: "Math.cbrt",
        abs: "Math.abs",
        round: "Math.round",
        floor: "Math.floor",
        ceil: "Math.ceil",
        sin: "Math.sin",
        cos: "Math.cos",
        tan: "Math.tan",
        asin: "Math.asin",
        acos: "Math.acos",
        atan: "Math.atan",
        log: "Math.log10",
        log10: "Math.log10",
        log2: "Math.log2",
        ln: "Math.log",
        exp: "Math.exp",
        pow: "Math.pow",
        min: "Math.min",
        max: "Math.max"
    })

    readonly property var mathFuncLead:
        /^(sqrt|cbrt|abs|round|floor|ceil|trunc|sign|sin|cos|tan|asin|acos|atan|atan2|sind|cosd|tand|asind|acosd|atand|sinh|cosh|tanh|asinh|acosh|atanh|log|log10|log2|ln|exp|pow|hypot|min|max|sum|mean|avg|median|stddev|pstdev|stdev|variance|gcd|lcm|fact|factorial|ncr|comb|choose|npr|perm|deg|degrees|rad|radians|mod|xor)\s*\(/i

    // Known fiat/crypto tickers and aliases for plain-mode quote/pair detection
    // and network debounce classification.
    readonly property var calcMoneyTokens: ({
        aave: true, ada: true, aed: true, afn: true, algo: true, algorand: true, all: true, amd: true,
        ang: true, aoa: true, apt: true, aptos: true, arb: true, arbitrum: true, ars: true, atom: true,
        aud: true, avalanche: true, avax: true, awg: true, azn: true, baht: true, balboa: true, bam: true,
        bbd: true, bch: true, bdt: true, bgn: true, bhd: true, bif: true, birr: true, bitcoin: true,
        bmd: true, bnb: true, bnd: true, bob: true, bolivar: true, brl: true, bsd: true, btc: true,
        btn: true, bwp: true, byn: true, bzd: true, cad: true, cardano: true, cdf: true, cedi: true,
        chainlink: true, chf: true, clf: true, clp: true, cnh: true, cny: true, colon: true, cop: true,
        cordoba: true, cosmos: true, crc: true, cup: true, cve: true, czk: true, dai: true, dash: true,
        dh: true, dirham: true, dirhams: true, djf: true, dkk: true, doge: true, dogecoin: true, dollar: true,
        dollars: true, dong: true, dop: true, dot: true, dram: true, dzd: true, egp: true, ern: true,
        etb: true, etc: true, eth: true, ether: true, ethereum: true, eur: true, euro: true, euros: true,
        fil: true, filecoin: true, fjd: true, fkp: true, fok: true, forint: true, franc: true, francs: true,
        gbp: true, gel: true, ggp: true, ghs: true, gip: true, gmd: true, gnf: true, gtq: true,
        guarani: true, gyd: true, hbar: true, hedera: true, hkd: true, hnl: true, hrk: true, hryvnia: true,
        htg: true, huf: true, icp: true, idr: true, ils: true, imp: true, inr: true, iqd: true,
        irr: true, isk: true, jep: true, jmd: true, jod: true, jpy: true, kes: true, kgs: true,
        khr: true, kid: true, kmf: true, koruna: true, krona: true, kronor: true, krw: true, kwd: true,
        kyat: true, kyd: true, kzt: true, lak: true, lari: true, lbp: true, lempira: true, link: true,
        lira: true, litecoin: true, lkr: true, lrd: true, lsl: true, ltc: true, lyd: true, mad: true,
        manat: true, matic: true, mdl: true, mga: true, mkd: true, mmk: true, mnt: true, monero: true,
        mop: true, mru: true, mur: true, mvr: true, mwk: true, mxn: true, myr: true, mzn: true,
        nad: true, naira: true, near: true, ngn: true, nio: true, nok: true, npr: true, nzd: true,
        omr: true, op: true, optimism: true, pab: true, pen: true, pepe: true, peso: true, pesos: true,
        pgk: true, php: true, pkr: true, pln: true, pol: true, polkadot: true, polygon: true, pound: true,
        pounds: true, pyg: true, qar: true, quetzal: true, quid: true, rand: true, reais: true, real: true,
        ripple: true, riyal: true, riyals: true, rmb: true, ron: true, rouble: true, rsd: true, rub: true,
        ruble: true, rubles: true, rufiyaa: true, rupee: true, rupees: true, rwf: true, sar: true, sbd: true,
        scr: true, sdg: true, sek: true, sgd: true, shekel: true, shekels: true, shib: true, shp: true,
        sle: true, sll: true, sol: true, solana: true, som: true, somoni: true, sos: true, srd: true,
        ssp: true, stellar: true, sterling: true, stn: true, sui: true, syp: true, szl: true, taka: true,
        tenge: true, tether: true, thb: true, tjs: true, tmt: true, tnd: true, ton: true, toncoin: true,
        top: true, tron: true, trx: true, "try": true, ttd: true, tvd: true, twd: true, tzs: true,
        uah: true, ugx: true, uni: true, uniswap: true, usd: true, usdc: true, usdt: true, uyu: true,
        uzs: true, vechain: true, ves: true, vet: true, vnd: true, vuv: true, won: true, wst: true,
        xaf: true, xbt: true, xcd: true, xcg: true, xdr: true, xlm: true, xmr: true, xof: true,
        xpf: true, xrp: true, yen: true, yer: true, yuan: true, zar: true, zcash: true, zec: true,
        zloty: true, zmw: true, zwg: true, zwl: true
    })

    property var applications: []
    property var providers: []
    property var providerItems: []
    property string providersDirectory: ""

    readonly property string providersScript:
        Quickshell.shellPath("scripts/launcher_providers.py")
    property bool providersPending: false

    function refreshProviders(): void {
        if (root.providersProcess.running) {
            root.providersPending = true
            return
        }
        root.providersProcess.running = true
    }

    function createSampleProvider(): void {
        if (root.sampleProviderProcess.running)
            return
        root.sampleProviderProcess.running = true
    }

    readonly property Process providersProcess: Process {
        command: ["python3", root.providersScript, "list"]
        running: true
        onExited: {
            if (root.providersPending) {
                root.providersPending = false
                root.refreshProviders()
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return
                try {
                    const data = JSON.parse(text)
                    if (!data || !data.ok)
                        return
                    root.providersDirectory = String(data.directory ?? "")
                    root.providers = Array.isArray(data.providers) ? data.providers : []
                    root.providerItems = Array.isArray(data.items) ? data.items : []
                } catch (error) {
                    console.warn("Cannot parse launcher providers:", error)
                }
            }
        }
    }

    readonly property Process sampleProviderProcess: Process {
        command: ["python3", root.providersScript, "init-example"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text.trim())
                    if (data && data.ok) {
                        OsdService.requested(
                            "󰃀",
                            data.created
                                ? Tr.t("Created sample bookmarks provider")
                                : Tr.t("Sample bookmarks provider already exists"),
                            -1)
                        root.refreshProviders()
                    } else {
                        const err = data && data.error
                            ? String(data.error) : Tr.t("Could not create sample provider")
                        OsdService.requested("󰀦", err, -1)
                    }
                } catch (error) {
                    OsdService.requested("󰀦", Tr.t("Could not create sample provider"), -1)
                }
            }
        }
    }

    // ── LAUNCH HISTORY ──────────────────────────────────────────────────────
    //
    // Results are ranked by a launch count with exponential decay (frecency),
    // stored in the state directory.
    readonly property string order: SettingsService.launcherOrder

    readonly property real halfLife: 30 * 24 * 3600 * 1000

    // Mirrors the adapter; reading a JsonAdapter back in the same turn as a
    // write returns the old value.
    property var launches: ({})

    readonly property FileView historyFile: FileView {
        path: `${SettingsService.stateDirectory}/launcher-history.json`
        watchChanges: true

        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: root.launches = history.launches ?? ({})
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter()
        }

        JsonAdapter {
            id: history

            // Desktop id -> { count, last }. Decay is applied on read.
            property var launches: ({})
        }
    }

    function scoreOf(id: string): real {
        const row = root.launches[id]
        if (!row || !row.count)
            return 0
        const age = Date.now() - (row.last ?? 0)
        return row.count * Math.pow(0.5, age / root.halfLife)
    }

    function record(id: string): void {
        if (!id)
            return
        const next = Object.assign({}, root.launches)
        next[id] = { count: root.scoreOf(id) + 1, last: Date.now() }
        root.launches = next
        history.launches = next
    }

    // ── FAVOURITES ──────────────────────────────────────────────────────────
    //
    // The dock's pinned apps, read from the settings rather than `DockService`
    // (which depends on this service). They get a bonus of one launch.
    readonly property var favourites: SettingsService.dockPinned ?? []

    function weightOf(app: var): real {
        return root.scoreOf(app.id)
            + (root.favourites.indexOf(app.id) >= 0 ? 1 : 0)
    }

    readonly property Process applicationsProcess: Process {
        command: [Quickshell.shellPath("scripts/applications.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text || text.trim() === "")
                    return
                try {
                    root.applications = JSON.parse(text)
                } catch (error) {
                    console.warn("Cannot parse the application list:", error)
                }
            }
        }
    }

    // Launches use execDetached, not Process: a Process child dies with a
    // config reload, and gtk-launch run that way exits 0 without launching.

    function refresh(): void {
        root.applicationsProcess.running = true
        root.refreshProviders()
    }

    function isMoneyToken(token: string): bool {
        const clean = String(token ?? "").trim().toLowerCase()
        if (clean === "")
            return false
        if (/^(?:us\$|usd\$|cad\$|aud\$|nz\$|hk\$|c\$|a\$|s\$|r\$|[$€£¥₩₹₺₪₦₴₸₫₽])$/.test(clean))
            return true
        return root.calcMoneyTokens[clean] === true
    }

    function looksLikeConversion(raw: string): bool {
        return /^(?:(?:us\$|usd\$|cad\$|aud\$|nz\$|hk\$|c\$|a\$|s\$|r\$|[$€£¥₩₹₺₪₦₴₸₫₽])\s*)?(?:[+-]?[\d.(]|(?:pi|tau|phi|e|ans|π|τ|φ)\b).+?(?:\s+(?:to|in|as)\s+|\s*(?:->|→)\s*)[a-zA-Z°µ$€£¥₩₹₺₪₦₴₸₫₽][a-zA-Z0-9°µ\/^²³._\s-]*$/i.test(raw)
    }

    function looksLikeQuoteOrPair(raw: string): bool {
        const priceLead = raw.match(/^(?:price(?:\s+of)?\s+([a-zA-Z0-9$€£¥₩₹₺₪₦₴₸₫₽]+)(?:\s+(?:in\s+)?([a-zA-Z$€£¥₩₹₺₪₦₴₸₫₽]+))?|([a-zA-Z0-9$€£¥₩₹₺₪₦₴₸₫₽]+)\s+price(?:\s+(?:in\s+)?([a-zA-Z$€£¥₩₹₺₪₦₴₸₫₽]+))?)$/i)
        if (priceLead) {
            const asset = priceLead[1] || priceLead[3] || ""
            return root.isMoneyToken(asset)
        }
        const pair = raw.match(/^([a-zA-Z$€£¥₩₹₺₪₦₴₸₫₽]{1,12})\s+([a-zA-Z$€£¥₩₹₺₪₦₴₸₫₽]{1,12})$/)
        if (pair && root.isMoneyToken(pair[1]) && root.isMoneyToken(pair[2]))
            return true
        const leadSym = raw.match(/^(us\$|usd\$|cad\$|aud\$|nz\$|hk\$|c\$|a\$|s\$|r\$|[$€£¥₩₹₺₪₦₴₸₫₽])\s*[\d,._+\-*/() ]+\s+([a-zA-Z$€£¥₩₹₺₪₦₴₸₫₽]{1,12})$/i)
        if (leadSym && root.isMoneyToken(leadSym[2]))
            return true
        const amtPair = raw.match(/^[+-]?[\d,._]+\s+([a-zA-Z$€£¥₩₹₺₪₦₴₸₫₽]{1,12})\s+([a-zA-Z$€£¥₩₹₺₪₦₴₸₫₽]{1,12})$/)
        if (amtPair && root.isMoneyToken(amtPair[1]) && root.isMoneyToken(amtPair[2]))
            return true
        return false
    }

    function looksLikeNetworkCalc(raw: string): bool {
        const text = String(raw ?? "").trim()
        if (text === "")
            return false
        if (/[$€£¥₩₹₺₪₦₴₸₫₽]/.test(text) || /\bprice\b/i.test(text))
            return true
        const words = text.toLowerCase().match(/[a-z]{2,12}/g)
        if (!words)
            return false
        for (const w of words) {
            if (root.calcMoneyTokens[w] === true)
                return true
        }
        return false
    }

    function looksLikeMath(raw: string): bool {
        if (raw === "")
            return false
        if (root.looksLikeConversion(raw) || root.looksLikeQuoteOrPair(raw))
            return true
        if (/\d\s*%\s*of\s*-?\d/i.test(raw))
            return true
        if (root.mathFuncLead.test(raw))
            return true
        if (/^0[xbo][0-9a-f_]+/i.test(raw))
            return true
        if (/\d\s*!/.test(raw) || /^√/.test(raw))
            return true
        if (/^[+-]?(?:\d+(?:\.\d+)?|\.\d+)\s*(?:pi|tau|phi|π|τ|φ|e\b|\(|[a-z]+\()/i.test(raw))
            return true
        if (/^\s*\([^)]*\d/.test(raw))
            return true
        if (/\b(?:pi|tau|phi)\b|[πτφ]/i.test(raw) && /[+\-*/^%×÷−()]/.test(raw))
            return true
        if (typeof root.lastCalcAnswer === "number" && /\bans\b/i.test(raw))
            return true
        return /\d/.test(raw)
            && /[+\-*/^%×÷−&|<>~]/.test(raw)
            && !/^[a-zA-Z][a-zA-Z0-9_-]*-[a-zA-Z0-9_-]*$/.test(raw)
    }

    // Direct search bangs in plain mode: `g <query>` (web) and `yt <query>` (YouTube).
    // The space + non-empty query is required so app names starting with `g` or `y`
    // continue searching applications normally.
    function parseSearchBang(raw: string): var {
        const text = String(raw ?? "").trim()
        const match = text.match(/^(g|yt)\s+(.+)$/i)
        if (!match)
            return null
        const query = match[2].trim()
        if (query === "")
            return null
        const bang = match[1].toLowerCase()
        return {
            bang: bang,
            kind: bang === "yt" ? "youtube" : "web",
            query: query
        }
    }

    function search(query: string): var {
        const mode = root.modeFor(query)
        const raw = root.termFor(query)
        const term = raw.toLowerCase()

        switch (mode.id) {
        case "calculate":
            return root.calculate(raw, true)
        case "desk":
            return root.desk(term)
        case "windows":
            return root.windows(term)
        case "timer":
            return root.timer(raw)
        case "clipboard":
            return root.clipboard(term)
        case "emoji":
            return root.emoji(term)
        case "files":
            return root.fileResults
        case "pass":
            return root.pass(raw)
        }

        const bang = root.parseSearchBang(raw)
        if (bang) {
            const primaryRow = bang.kind === "youtube"
                ? root.youtubeSearchRow(bang.query)
                : root.webSearchRow(bang.query)
            const aliasMatch = root.aliasMatches(term)
            const appRows = root.rank(term).filter(app => !aliasMatch.appIds[app.id])
            const providerRows = root.matchProviders(term)
            const extraFallbacks = root.fallbacks(raw, bang.kind, bang.query)
            return [primaryRow].concat(aliasMatch.rows, appRows, providerRows, extraFallbacks)
        }

        // A sum, unit/currency conversion, or quote typed without the calculator's prefix, first.
        const sum = root.looksLikeMath(raw) ? root.calculate(raw, false) : []
        const aliasMatch = root.aliasMatches(term)
        const appRows = root.rank(term).filter(app => !aliasMatch.appIds[app.id])
        const providerRows = root.matchProviders(term)
        return sum.concat(aliasMatch.rows, appRows, providerRows, root.fallbacks(raw))
    }

    function aliasMatches(term: string): var {
        const rows = []
        const appIds = {}
        const map = SettingsService.launcherAliases
        if (!term || !map || typeof map !== "object")
            return { rows: rows, appIds: appIds }

        const hits = []
        for (const key of Object.keys(map)) {
            const rawKey = String(key ?? "").trim()
            const rawTarget = String(map[key] ?? "").trim()
            if (rawKey === "" || rawTarget === "")
                continue
            const keyLower = rawKey.toLowerCase()
            if (keyLower === term)
                hits.push({ alias: rawKey, target: rawTarget, rank: 0 })
            else if (keyLower.startsWith(term))
                hits.push({ alias: rawKey, target: rawTarget, rank: 1 })
        }

        hits.sort((a, b) => {
            if (a.rank !== b.rank)
                return a.rank - b.rank
            return a.alias.localeCompare(b.alias, undefined, { sensitivity: "base" })
        })

        for (const hit of hits) {
            const targetLower = hit.target.toLowerCase()
            const app = root.applications.find(item => {
                const idLower = String(item.id ?? "").toLowerCase()
                const nameLower = String(item.name ?? "").toLowerCase()
                return idLower === targetLower
                    || idLower === `${targetLower}.desktop`
                    || nameLower === targetLower
            })
            if (app) {
                if (appIds[app.id])
                    continue
                appIds[app.id] = true
                rows.push(Object.assign({}, app, {
                    subtitle: Tr.t("Alias %1 · %2").arg(hit.alias).arg(app.subtitle || app.name),
                    aliasKey: hit.alias
                }))
            } else {
                rows.push({
                    kind: "command",
                    id: `alias:${hit.alias}`,
                    icon: "󰆍",
                    name: hit.alias,
                    subtitle: Tr.t("Alias → %1").arg(hit.target),
                    argv: ["sh", "-c", hit.target],
                    aliasKey: hit.alias
                })
            }
        }
        return { rows: rows, appIds: appIds }
    }

    function matchProviders(term: string): var {
        if (!term || !root.providerItems || root.providerItems.length === 0)
            return []
        const lead = []
        const rest = []
        for (const item of root.providerItems) {
            if (!item || !item.name)
                continue
            const nameLower = String(item.name).toLowerCase()
            const subLower = String(item.subtitle ?? "").toLowerCase()
            const provLower = String(item.providerName ?? "").toLowerCase()
            const kwLower = Array.isArray(item.keywords)
                ? item.keywords.join(" ").toLowerCase()
                : String(item.keywords ?? "").toLowerCase()
            if (nameLower.startsWith(term))
                lead.push(item)
            else if (nameLower.includes(term) || subLower.includes(term)
                     || kwLower.includes(term) || provLower.includes(term))
                rest.push(item)
        }
        return lead.concat(rest).map(item => ({
            kind: "provider",
            id: String(item.id || `${item.providerId || "provider"}:${item.name}`),
            icon: String(item.icon || "󰃀"),
            name: String(item.name),
            subtitle: item.subtitle
                ? `${item.providerName || Tr.t("Provider")} · ${item.subtitle}`
                : String(item.providerName || Tr.t("Provider")),
            exec: String(item.exec || ""),
            url: String(item.url || ""),
            copy: String(item.copy || ""),
            providerName: String(item.providerName || "")
        }))
    }

    // ── FALLBACK ROWS ───────────────────────────────────────────────────────
    //
    // Under the applications: open what looks
    // like an address, search the web, or run the text as a command, in the
    // background or in a terminal that stays open. Each row carries its
    // `argv`, not a function, which a model would drop on the way to a click.
    readonly property string defaultSearchUrl: "https://www.google.com/search?q="
    readonly property string youtubeSearchUrl: "https://www.youtube.com/results?search_query="

    // Optional scheme, a dotted host, optional port and path, no spaces.
    readonly property var addressPattern: /^(https?:\/\/)?[\w-]+(\.[\w-]+)+(:\d+)?(\/\S*)?$/

    function webSearchRow(query: string): var {
        const searchUrl = SettingsService.launcherSearchUrl || root.defaultSearchUrl
        const searchHost = (searchUrl.match(/^https?:\/\/([^\/?#]+)/) ?? [])[1] ?? ""
        return {
            kind: "command",
            id: "web",
            icon: "󰜏",
            name: Tr.t("Search the web for “%1”").arg(query),
            subtitle: searchHost || Tr.t("Web search"),
            argv: ["xdg-open", searchUrl + encodeURIComponent(query)]
        }
    }

    function youtubeSearchRow(query: string): var {
        return {
            kind: "command",
            id: "youtube",
            icon: "󰗃",
            name: Tr.t("Search YouTube for “%1”").arg(query),
            subtitle: "youtube.com",
            argv: ["xdg-open", root.youtubeSearchUrl + encodeURIComponent(query)]
        }
    }

    function fallbacks(text: string, skipId = "", searchQueryOverride = ""): var {
        const query = text.trim()
        if (query === "")
            return []
        const searchQuery = (searchQueryOverride || query).trim()
        const rows = []
        if (root.addressPattern.test(query))
            rows.push({ kind: "command", id: "open", icon: "󰖟",
                        name: Tr.t("Open %1").arg(query), subtitle: Tr.t("In the browser"),
                        argv: ["xdg-open", /^https?:\/\//.test(query) ? query : `https://${query}`] })
        if (skipId !== "web")
            rows.push(root.webSearchRow(searchQuery))
        if (skipId !== "youtube")
            rows.push(root.youtubeSearchRow(searchQuery))
        rows.push({ kind: "command", id: "run", icon: "󰆍",
                    name: Tr.t("Run %1").arg(query), subtitle: Tr.t("As a command, in the background"),
                    argv: ["sh", "-c", query] })
        // The command is an argument, never part of the script; `--hold`
        // keeps the window and its output once it ends.
        rows.push({ kind: "command", id: "terminal", icon: "󰞷",
                    name: Tr.t("Run %1 in a terminal").arg(query), subtitle: Tr.t("Stays open at the end"),
                    argv: ["kitty", "--hold", "sh", "-c", query] })
        return rows
    }

    // All applications matching `term`, sorted by:
    //
    //   1. name starts with the term (applies in every order)
    //   2. weight: decayed launches plus the favourite bonus
    //   3. dock order, between two favourites of equal weight
    //   4. name
    //
    // With `order` set to alphabetical only 1 and 4 apply.
    function rank(term: string): var {
        const found = []
        for (const app of root.applications) {
            if (term !== "" && !app.name.toLowerCase().includes(term)
                    && !app.keywords.includes(term))
                continue
            found.push(app)
        }

        const byUse = root.order !== "alphabetical"
        found.sort((a, b) => {
            if (term !== "") {
                const leadA = a.name.toLowerCase().startsWith(term) ? 0 : 1
                const leadB = b.name.toLowerCase().startsWith(term) ? 0 : 1
                if (leadA !== leadB)
                    return leadA - leadB
            }
            if (byUse) {
                const weight = root.weightOf(b) - root.weightOf(a)
                if (Math.abs(weight) > 0.0001)
                    return weight
                const keptA = root.favourites.indexOf(a.id)
                const keptB = root.favourites.indexOf(b.id)
                if (keptA >= 0 && keptB >= 0 && keptA !== keptB)
                    return keptA - keptB
            }
            // Accents and case aside, so Á files under A as the index does.
            return a.name.localeCompare(b.name, undefined, { sensitivity: "base" })
        })
        return found
    }

    // ── CALCULATOR ──────────────────────────────────────────────────────────

    function calculate(expression: string, showBases: bool): var {
        if (expression === "")
            return []
        const expectedMode = showBases ? "calculate" : "apps"
        if (root.calcTerm === expression && root.calcMode === expectedMode && root.calcResult !== null) {
            const res = root.calcResult
            if (res.ok === true) {
                const num = typeof res.numericValue === "number" && Number.isFinite(res.numericValue)
                    ? res.numericValue : null
                let subtitle = String(res.subtitle ?? "")
                if (subtitle === "") {
                    const parts = [String(res.expression || expression)]
                    if (showBases && res.bases) {
                        if (res.bases.hex) parts.push(String(res.bases.hex))
                        if (res.bases.bin) parts.push(String(res.bases.bin))
                    }
                    parts.push(Tr.t("Enter copies it"))
                    subtitle = parts.join("  ·  ")
                }
                const formatted = String(res.formatted ?? "")
                return [{
                    kind: "calculation",
                    id: String(res.category || "calc"),
                    icon: "󰃬",
                    name: formatted,
                    subtitle: subtitle,
                    expression: String(res.expression || expression),
                    numericValue: num,
                    copyText: String(res.copyText ?? formatted)
                }]
            }
            if (!showBases)
                return []
            const code = String(res.errorCode ?? "")
            if (code === "offline" || code === "unknown_currency"
                    || code === "unit_mismatch" || code === "math") {
                return [{
                    kind: "calculation",
                    id: "calc-info",
                    icon: "󰃬",
                    name: String(res.error || Tr.t("Could not evaluate expression")),
                    subtitle: String(res.hint || expression),
                    expression: expression,
                    numericValue: null,
                    copyable: false
                }]
            }
            return []
        }

        // Fast synchronous preview for basic arithmetic while `launcher_calc.py` runs.
        const value = root.evaluate(expression)
        if (value !== null) {
            const parts = [expression]
            if (showBases && Number.isSafeInteger(value) && value >= 0 && value <= 0xffffffff) {
                parts.push(`0x${value.toString(16)}`)
                if (value <= 0xffff)
                    parts.push(`0b${value.toString(2)}`)
            }
            parts.push(Tr.t("Enter copies it"))
            return [{
                kind: "calculation", id: "", icon: "󰃬",
                name: `${value}`, subtitle: parts.join("  ·  "),
                expression: expression, numericValue: value,
                copyText: `${value}`
            }]
        }

        if (showBases && root.calcLoading && root.looksLikeNetworkCalc(expression)) {
            return [{
                kind: "calculation",
                id: "calc-info",
                icon: "󰃬",
                name: Tr.t("Fetching rates…"),
                subtitle: expression,
                expression: expression,
                numericValue: null,
                copyable: false
            }]
        }
        return []
    }

    function evaluate(expression: string): var {
        try {
            let expr = String(expression ?? "").trim()
            if (expr === "")
                return null
            // Normalize Unicode operators and exponentiation.
            expr = expr.replace(/×/g, "*").replace(/÷/g, "/")
                .replace(/−/g, "-").replace(/\^/g, "**")
            // Natural percentages: `15% of 240`, `200 + 15%`, `50%`.
            expr = expr.replace(/(\d+(?:\.\d+)?)\s*%\s*of\s*(-?\d+(?:\.\d+)?)/gi,
                "(($1 / 100) * $2)")
            expr = expr.replace(/(\d+(?:\.\d+)?|\))\s*([+-])\s*(\d+(?:\.\d+)?)\s*%/g,
                "$1 * (1 $2 ($3 / 100))")
            expr = expr.replace(/(\d+(?:\.\d+)?)\s*%/g, "($1 / 100)")

            // Only safe math characters may remain (no quotes, braces, `;`, `=`).
            if (!/^[0-9a-zA-Z_.+\-*/(),\s]+$/.test(expr))
                return null

            // Validate and map identifiers while skipping hex/binary literals.
            let ok = true
            const compiled = expr.replace(/\b0[xX][0-9a-fA-F]+\b|\b0[bB][01]+\b|\b[A-Za-z_][A-Za-z0-9_]*\b/g, token => {
                if (/^0[xXbB]/.test(token))
                    return token
                const mapped = root.mathSymbols[token.toLowerCase()]
                if (!mapped) {
                    ok = false
                    return token
                }
                return mapped
            })
            if (!ok)
                return null

            const value = Function(`"use strict"; return (${compiled})`)()
            if (!Number.isFinite(value))
                return null
            if (Math.abs(value) < 1e-12)
                return 0
            return Number(value.toPrecision(12))
        } catch (error) {
            return null
        }
    }

    // ── PASS MODE ───────────────────────────────────────────────────────────

    function validPassPath(name: string): bool {
        if (!name || name.startsWith("/") || name.endsWith("/") || /\s/.test(name))
            return false
        const parts = name.split("/")
        return parts.every(part => part !== "" && part !== "." && part !== ".." && !part.startsWith("."))
    }

    function pass(raw: string): var {
        if (!PassService.available) {
            return [{
                kind: "pass-info", id: "missing", icon: "󰌋",
                name: Tr.t("pass is not installed"),
                subtitle: Tr.t("Install pass (./setup packages) to manage passwords")
            }]
        }
        if (!PassService.initialized) {
            return [{
                kind: "pass-init", id: "init", icon: "󰌆",
                name: Tr.t("Initialize password store"),
                subtitle: Tr.t("Opens a terminal to run pass init <gpg-key-id>")
            }]
        }
        const term = raw.trim()
        const matches = PassService.search(term, 60)
        const rows = matches.map(entry => ({
            kind: "pass",
            id: entry.name,
            icon: "󰌋",
            name: entry.label,
            subtitle: entry.folder || entry.name,
            passName: entry.name
        }))
        const exact = term !== "" && matches.some(entry => entry.name === term)
        if (term !== "" && !exact && root.validPassPath(term)) {
            rows.push({
                kind: "pass-create",
                id: term,
                icon: "󰐕",
                name: Tr.t("Create password “%1”").arg(term),
                subtitle: Tr.t("Opens the new password form"),
                passName: term
            })
        }
        return rows
    }

    // ── DESK MODE ───────────────────────────────────────────────────────────
    //
    // The `>` list: the control centre's doors, the other launcher modes, and
    // the one-shot tiles (`closes`). Stateful toggles are left out since a
    // list row cannot show their state, as are the launcher itself and
    // anything unavailable. Matches on label and subtitle.
    function desk(term: string): var {
        const lead = []
        const rest = []

        function offer(entry) {
            if (term === "") {
                rest.push(entry)
                return
            }
            const name = entry.name.toLowerCase()
            if (name.startsWith(term))
                lead.push(entry)
            else if (name.includes(term) || entry.subtitle.toLowerCase().includes(term))
                rest.push(entry)
        }

        for (const door of ControlsService.doors) {
            if (door.id === "launcher")
                continue
            offer({
                kind: "panel", id: door.id, icon: door.icon,
                name: door.label, subtitle: door.detail, panel: door.panel
            })
        }

        for (const mode of root.modes) {
            // Skip the current mode and the plain-text one.
            if (mode.id === "desk" || mode.prefix === "")
                continue
            // Not advertised while history is off; the sigil still works.
            if (mode.id === "clipboard" && !SettingsService.clipboardHistory)
                continue
            offer({
                kind: "mode", id: mode.id, icon: mode.icon,
                name: mode.label, subtitle: mode.hint, sigil: mode.prefix
            })
        }

        // Indexed: `toggleCatalogue` is a QML list, not a JS array.
        for (let index = 0; index < ControlsService.toggleCatalogue.length; index++) {
            const tile = ControlsService.toggleCatalogue[index]
            if (!tile.closes || !tile.available)
                continue
            offer({
                kind: "action", id: tile.key, icon: tile.icon,
                name: tile.label, subtitle: tile.detail
            })
        }

        for (const action of SessionService.actions) {
            offer({
                kind: "session", id: action.id, icon: action.icon,
                name: Tr.t(action.label), subtitle: Tr.t("Session")
            })
        }

        // Not truncated to `maxResults`: the list is short, and cutting it
        // would hide the actions behind the doors. The panel still caps its
        // visible height; the rest scrolls.
        return lead.concat(rest)
    }

    function timer(text: string): var {
        const milliseconds = TimerService.parse(text)
        if (milliseconds <= 0)
            return []
        return [{
            kind: "timer", id: "", icon: "󰔟",
            name: Tr.t("Start a %1 timer").arg(root.spell(milliseconds)),
            subtitle: Tr.t("Counts down on the island"),
            milliseconds: milliseconds
        }]
    }

    // Clipboard history, pinned first then newest first.
    function clipboard(term: string): var {
        const found = []
        for (const entry of ClipboardService.search(term, 50)) {
            found.push({
                kind: "clip", id: entry.key, icon: "󰅍",
                name: ClipboardService.title(entry),
                subtitle: ClipboardService.describe(entry),
                pinned: entry.pinned === true,
                kindClip: entry.kind,
                // Images show a thumbnail instead of a glyph, and can be
                // opened in imv.
                picture: entry.kind === "image" ? `file://${entry.file}` : "",
                file: entry.kind === "image" ? entry.file : "",
                bytes: entry.bytes ?? 0,
                copied: entry.copied ?? 0,
                mime: entry.mime ?? "text/plain",
                preview: entry.preview ?? ""
            })
        }
        return found
    }

    // Recent picks first when the term is empty; the glyph, in the chosen
    // skin tone, is the whole cell, and the name is only searched. Not cut to
    // `maxResults`: a group is browsed as much as searched, and the list only
    // builds the cells in view.
    function emoji(term: string): var {
        return EmojiService.search(term).map(item => ({
            kind: "emoji", id: item.glyph, icon: "", item: item,
            glyph: EmojiService.glyphOf(item), name: item.name, subtitle: ""
        }))
    }

    // Open windows filtered by title or class. The client list is loaded when
    // the launcher opens.
    function windows(term: string): var {
        const found = []
        for (const client of HyprlandService.clients) {
            if (found.length >= root.maxResults)
                break
            const title = (client.title ?? "").toLowerCase()
            const cls = (client.class ?? "").toLowerCase()
            if (term !== "" && !title.includes(term) && !cls.includes(term))
                continue
            found.push({
                kind: "window", id: client.address, icon: "󰖯",
                name: client.title || client.class,
                subtitle: Tr.t("%1  ·  workspace %2").arg(client.class).arg(client.workspace.id),
                windowClass: client.class ?? "",
                workspaceId: client.workspace?.id ?? 0
            })
        }
        return found
    }

    function spell(milliseconds: real): string {
        const total = Math.round(milliseconds / 1000)
        const hours = Math.floor(total / 3600)
        const minutes = Math.floor((total % 3600) / 60)
        const seconds = total % 60
        const parts = []
        if (hours > 0) parts.push(`${hours}h`)
        if (minutes > 0) parts.push(`${minutes}m`)
        if (seconds > 0) parts.push(`${seconds}s`)
        return parts.join(" ") || "0s"
    }

    function togglePin(appId: string): bool {
        if (!appId)
            return false
        const kept = Array.from(SettingsService.dockPinned ?? [])
        const index = kept.indexOf(appId)
        let pinned = false
        if (index >= 0) {
            kept.splice(index, 1)
        } else {
            kept.push(appId)
            pinned = true
        }
        SettingsService.set("dockPinned", kept)
        return pinned
    }

    function activate(entry: var): void {
        if (!entry)
            return
        if (entry.kind === "app") {
            // Recorded here, not in `launchDesktop`, so dock launches do not
            // count towards the ranking.
            root.record(entry.id)
            root.launchDesktop(entry.id, true)
        }
        else if (entry.kind === "action") {
            const tile = ControlsService.tileOf(entry.id)
            if (tile)
                tile.activate()
        }
        else if (entry.kind === "timer")
            TimerService.start(entry.milliseconds, entry.subtitle ?? "")
        else if (entry.kind === "window")
            HyprlandService.focusWindow(entry.id)
        else if (entry.kind === "calculation") {
            if (entry.copyable === false || entry.id === "calc-info")
                return
            const toCopy = entry.copyText !== undefined && String(entry.copyText) !== ""
                ? String(entry.copyText) : String(entry.name)
            if (typeof entry.numericValue === "number" && Number.isFinite(entry.numericValue))
                root.lastCalcAnswer = entry.numericValue
            root.copy(toCopy)
            OsdService.requested("󰃬", Tr.t("Copied %1").arg(toCopy), -1)
        }
        else if (entry.kind === "clip") {
            ClipboardService.copy(entry.id)
            OsdService.requested("󰅍", Tr.t("Copied"), -1)
        }
        else if (entry.kind === "emoji")
            EmojiService.copy(entry.item)
        else if (entry.kind === "file") {
            if (!entry.path) {
                OsdService.requested("󰀦", Tr.t("Cannot open file: missing path"), -1)
                return
            }
            root._fileQueue.push({
                path: String(entry.path),
                name: String(entry.name || entry.path)
            })
            root._drainFileQueue()
        }
        else if (entry.kind === "pass")
            PassService.copyPassword(entry.passName ?? entry.id)
        else if (entry.kind === "pass-init")
            PassService.initInTerminal()
        else if (entry.kind === "provider") {
            const label = String(entry.name || entry.providerName || Tr.t("item"))
            if (entry.url && String(entry.url).trim() !== "") {
                Quickshell.execDetached(["xdg-open", String(entry.url).trim()])
                OsdService.requested(entry.icon || "󰖟", Tr.t("Opening %1…").arg(label), -1)
            } else if (entry.exec && String(entry.exec).trim() !== "") {
                Quickshell.execDetached(["sh", "-c", String(entry.exec)])
                OsdService.requested(entry.icon || "󰆍", Tr.t("Running %1…").arg(label), -1)
            } else if (entry.copy && String(entry.copy) !== "") {
                root.copy(String(entry.copy))
                OsdService.requested(entry.icon || "󰅍", Tr.t("Copied %1").arg(label), -1)
            } else {
                OsdService.requested("󰀦", Tr.t("Provider item has no action: %1").arg(label), -1)
            }
        }
        else if (entry.kind === "session")
            SessionService.run(entry.id)
        else if (entry.kind === "command") {
            const argv = entry.argv ? Array.from(entry.argv) : []
            if (argv.length === 0 || String(argv[0] ?? "").trim() === "") {
                OsdService.requested("󰀦", Tr.t("Cannot run command: missing arguments"), -1)
                return
            }
            if ((entry.id === "run" || entry.id === "terminal")
                    && String(argv[argv.length - 1] ?? "").trim() === "") {
                OsdService.requested("󰀦", Tr.t("Cannot run command: empty command"), -1)
                return
            }
            root._commandQueue.push({
                argv: argv,
                bin: String(argv[0]),
                name: String(entry.name || argv[0]),
                icon: String(entry.icon || "󰆍")
            })
            root._drainCommandQueue()
        }
        // `panel`, `mode`, `pass-create`, and `pass-info` are handled by the
        // launcher panel.
    }

    function copy(text: string): void {
        Quickshell.execDetached(["wl-copy", "--", text])
    }

    // Parses the leading executable token from a desktop entry's Exec= string,
    // skipping leading `env`, env flags, `KEY=VAL` assignments, and `--`.
    function execBinary(rawExec: string): string {
        const src = String(rawExec ?? "").trim()
        if (src === "")
            return ""
        const tokens = []
        let current = ""
        let quote = ""
        let escaped = false
        for (let i = 0; i < src.length; i++) {
            const ch = src[i]
            if (escaped) {
                current += ch
                escaped = false
            } else if (ch === "\\" && quote !== "'") {
                escaped = true
            } else if (quote !== "") {
                if (ch === quote)
                    quote = ""
                else
                    current += ch
            } else if (ch === "'" || ch === "\"") {
                quote = ch
            } else if (/\s/.test(ch)) {
                if (current !== "") {
                    tokens.push(current)
                    current = ""
                }
            } else {
                current += ch
            }
        }
        if (current !== "")
            tokens.push(current)

        let i = 0
        if (tokens.length > 0 && (tokens[0] === "env" || tokens[0] === "/usr/bin/env")) {
            i = 1
            while (i < tokens.length) {
                const tok = tokens[i]
                if (tok === "--") {
                    i++
                    break
                }
                if (tok === "-u" || tok === "-C") {
                    i += 2
                    continue
                }
                if (tok.startsWith("-") || /^[A-Za-z_][A-Za-z0-9_]*=/.test(tok)) {
                    i++
                    continue
                }
                break
            }
        }
        return i < tokens.length ? tokens[i] : ""
    }

    property var _fileQueue: []
    property var _activeFile: null

    function _drainFileQueue(): void {
        if (root.fileCheck.running || root._activeFile !== null || root._fileQueue.length === 0)
            return
        const job = root._fileQueue.shift()
        root._activeFile = job
        root.fileCheck.command = [
            "sh", "-c",
            'if [ ! -e "$1" ]; then echo missing; '
            + 'elif ! command -v xdg-open >/dev/null 2>&1; then echo no-xdg-open; '
            + 'else echo ok; fi',
            "sh", job.path
        ]
        root.fileCheck.running = true
    }

    readonly property Process fileCheck: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const job = root._activeFile
                root._activeFile = null
                if (!job)
                    return
                const status = text.trim()
                if (status === "no-xdg-open") {
                    OsdService.requested("󰀦",
                        Tr.t("Cannot open file: xdg-open not installed"), -1)
                } else if (status !== "ok") {
                    OsdService.requested("󰀦",
                        Tr.t("File not found: %1").arg(job.name), -1)
                } else {
                    if (SettingsService.launcherFeedback)
                        OsdService.requested(IconService.glyph("mode.files", "󰈞"),
                            Tr.t("Opening %1…").arg(job.name), -1)
                    Quickshell.execDetached(["xdg-open", job.path])
                }
                Qt.callLater(root._drainFileQueue)
            }
        }
        onExited: {
            if (root._activeFile === null)
                Qt.callLater(root._drainFileQueue)
        }
    }

    property var _commandQueue: []
    property var _activeCommand: null

    function _drainCommandQueue(): void {
        if (root.commandCheck.running || root._activeCommand !== null
                || root._commandQueue.length === 0)
            return
        const job = root._commandQueue.shift()
        root._activeCommand = job
        root.commandCheck.command = [
            "sh", "-c",
            'if [ -x "$1" ] || command -v "$1" >/dev/null 2>&1; then echo ok; '
            + 'else echo missing; fi',
            "sh", job.bin
        ]
        root.commandCheck.running = true
    }

    readonly property Process commandCheck: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const job = root._activeCommand
                root._activeCommand = null
                if (!job)
                    return
                if (text.trim() !== "ok") {
                    OsdService.requested("󰀦",
                        Tr.t("Cannot run command: %1 not found").arg(job.bin), -1)
                } else {
                    if (SettingsService.launcherFeedback)
                        OsdService.requested(job.icon, `${job.name}…`, -1)
                    Quickshell.execDetached(job.argv)
                }
                Qt.callLater(root._drainCommandQueue)
            }
        }
        onExited: {
            if (root._activeCommand === null)
                Qt.callLater(root._drainCommandQueue)
        }
    }

    property var _desktopQueue: []
    property var _activeDesktop: null

    function _drainDesktopQueue(): void {
        if (root.desktopCheck.running || root._activeDesktop !== null
                || root._desktopQueue.length === 0)
            return
        const job = root._desktopQueue.shift()
        root._activeDesktop = job
        root.desktopCheck.command = [
            "sh", "-c",
            'bin="$1"\n'
            + 'term="$2"\n'
            + 'case "$bin" in\n'
            + '  "~/"*) bin="$HOME/${bin#??}" ;;\n'
            + 'esac\n'
            + 'if [ "$term" = "1" ]; then\n'
            + '  if ! command -v kitty >/dev/null 2>&1; then\n'
            + '    echo no-kitty\n'
            + '  elif [ -n "$bin" ] && [ ! -x "$bin" ] && ! command -v "$bin" >/dev/null 2>&1; then\n'
            + '    echo missing\n'
            + '  else\n'
            + '    echo terminal\n'
            + '  fi\n'
            + 'elif command -v gtk-launch >/dev/null 2>&1; then\n'
            + '  echo gtk-launch\n'
            + 'elif [ -n "$bin" ] && { [ -x "$bin" ] || command -v "$bin" >/dev/null 2>&1; }; then\n'
            + '  echo exec\n'
            + 'else\n'
            + '  echo missing\n'
            + 'fi',
            "sh", job.bin, job.terminal ? "1" : "0"
        ]
        root.desktopCheck.running = true
    }

    readonly property Process desktopCheck: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                const job = root._activeDesktop
                root._activeDesktop = null
                if (!job)
                    return
                const status = text.trim()
                if (status === "no-kitty") {
                    OsdService.requested("󰀦",
                        Tr.t("Could not start %1: kitty not installed").arg(job.label), -1)
                } else if (status === "terminal") {
                    if (job.feedback && SettingsService.launcherFeedback)
                        OsdService.requested(IconService.glyph("mode.apps", "󰀻"),
                            Tr.t("Starting %1…").arg(job.label), -1)
                    Quickshell.execDetached(["kitty", "sh", "-c", job.exec])
                } else if (status === "gtk-launch") {
                    if (job.feedback && SettingsService.launcherFeedback)
                        OsdService.requested(IconService.glyph("mode.apps", "󰀻"),
                            Tr.t("Starting %1…").arg(job.label), -1)
                    if (job.exec !== "")
                        Quickshell.execDetached([
                            "sh", "-c",
                            'gtk-launch "$1" >/dev/null 2>&1 || exec sh -c "$2"',
                            "sh", job.desktopId, job.exec
                        ])
                    else
                        Quickshell.execDetached(["gtk-launch", job.desktopId])
                } else if (status === "exec") {
                    if (job.feedback && SettingsService.launcherFeedback)
                        OsdService.requested(IconService.glyph("mode.apps", "󰀻"),
                            Tr.t("Starting %1…").arg(job.label), -1)
                    Quickshell.execDetached(["sh", "-c", job.exec])
                } else {
                    OsdService.requested("󰀦",
                        Tr.t("Could not start %1: executable not found").arg(job.label), -1)
                }
                Qt.callLater(root._drainDesktopQueue)
            }
        }
        onExited: {
            if (root._activeDesktop === null)
                Qt.callLater(root._drainDesktopQueue)
        }
    }

    function launchDesktop(desktopId: string, feedback = false): void {
        if (!desktopId) {
            OsdService.requested("󰀦", Tr.t("Cannot launch: missing desktop id"), -1)
            return
        }
        const entry = root.applications.find(app => app.id === desktopId)
        const execStr = entry && entry.exec ? String(entry.exec) : ""
        root._desktopQueue.push({
            desktopId: desktopId,
            label: entry && entry.name ? String(entry.name) : desktopId,
            exec: execStr,
            bin: root.execBinary(execStr),
            terminal: Boolean(entry && entry.terminal && execStr !== ""),
            feedback: feedback
        })
        root._drainDesktopQueue()
    }
}
