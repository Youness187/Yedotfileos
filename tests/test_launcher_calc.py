"""Tests for launcher_calc.py and LauncherService.qml calculation & search logic."""

from __future__ import annotations

import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
import urllib.error
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
CALC_SCRIPT = (
    ROOT / "home" / ".config" / "quickshell" / "scripts" / "launcher_calc.py"
)
LAUNCHER_SERVICE = (
    ROOT / "home" / ".config" / "quickshell" / "services" / "LauncherService.qml"
)


def _load_calc_module():
    spec = importlib.util.spec_from_file_location("launcher_calc", CALC_SCRIPT)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


calc = _load_calc_module()


class _FakeResponse:
    def __init__(self, payload: dict):
        self._bytes = json.dumps(payload).encode("utf-8")

    def read(self) -> bytes:
        return self._bytes

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        return False


class TestMathEvaluator(unittest.TestCase):
    def test_arithmetic_precedence_unary_and_exponents(self):
        self.assertEqual(calc.evaluate_query("2 + 3 * 4")["formatted"], "14")
        self.assertEqual(calc.evaluate_query("(2 + 3) * 4")["formatted"], "20")
        self.assertEqual(calc.evaluate_query("-5 + 3")["formatted"], "-2")
        self.assertEqual(calc.evaluate_query("-2^2")["formatted"], "-4")
        self.assertEqual(calc.evaluate_query("(-2)^2")["formatted"], "4")
        self.assertEqual(calc.evaluate_query("2^3^2")["formatted"], "512")
        self.assertEqual(calc.evaluate_query("2**10")["formatted"], "1024")
        self.assertEqual(calc.evaluate_query("6 × 7")["formatted"], "42")
        self.assertEqual(calc.evaluate_query("15 ÷ 3 − 2")["formatted"], "3")

    def test_float_formatting_and_extreme_magnitudes(self):
        self.assertEqual(calc.evaluate_query("0.1 + 0.2")["formatted"], "0.3")
        self.assertEqual(calc.evaluate_query("1e6")["formatted"], "1000000")
        self.assertEqual(calc.evaluate_query("2.5e-3")["formatted"], "0.0025")
        self.assertEqual(
            calc.evaluate_query("2^64")["formatted"], "18446744073709551616"
        )
        self.assertEqual(calc.evaluate_query("1e-15 * 2")["formatted"], "2e-15")
        big = calc.evaluate_query("2^100")
        self.assertTrue(big["ok"])
        self.assertIn("e30", big["formatted"])

    def test_implicit_multiplication_and_constants(self):
        res_2pi = calc.evaluate_query("2pi")
        self.assertTrue(res_2pi["ok"])
        self.assertAlmostEqual(res_2pi["numericValue"], 2 * 3.141592653589793, places=9)

        self.assertEqual(calc.evaluate_query("2(3+4)")["formatted"], "14")
        self.assertEqual(calc.evaluate_query("(1+2)(3+4)")["formatted"], "21")
        self.assertEqual(calc.evaluate_query("3sqrt(16)")["formatted"], "12")
        self.assertAlmostEqual(
            calc.evaluate_query("2e")["numericValue"], 2 * 2.718281828459045, places=9
        )
        self.assertAlmostEqual(
            calc.evaluate_query("tau / pi")["numericValue"], 2.0, places=9
        )
        self.assertAlmostEqual(
            calc.evaluate_query("phi")["numericValue"], 1.618033988749895, places=9
        )
        self.assertEqual(calc.evaluate_query("√144")["formatted"], "12")

    def test_functions_trig_degrees_logs_stats_combinatorics(self):
        self.assertEqual(calc.evaluate_query("sqrt(144)")["formatted"], "12")
        self.assertEqual(calc.evaluate_query("cbrt(-27)")["formatted"], "-3")
        self.assertEqual(calc.evaluate_query("abs(-42)")["formatted"], "42")
        self.assertEqual(calc.evaluate_query("round(3.14159, 2)")["formatted"], "3.14")
        self.assertEqual(
            calc.evaluate_query("floor(2.9) + ceil(2.1)")["formatted"], "5"
        )

        self.assertEqual(calc.evaluate_query("sin(pi/2)")["formatted"], "1")
        self.assertEqual(calc.evaluate_query("sin(pi)")["formatted"], "0")
        self.assertEqual(calc.evaluate_query("cos(pi/2)")["formatted"], "0")
        self.assertEqual(calc.evaluate_query("sin(30°)")["formatted"], "0.5")
        self.assertEqual(calc.evaluate_query("cos(60 deg)")["formatted"], "0.5")
        self.assertEqual(calc.evaluate_query("sind(30)")["formatted"], "0.5")
        self.assertEqual(calc.evaluate_query("tand(45)")["formatted"], "1")
        self.assertEqual(calc.evaluate_query("asind(0.5)")["formatted"], "30")
        self.assertEqual(calc.evaluate_query("deg(pi)")["formatted"], "180")
        self.assertAlmostEqual(
            calc.evaluate_query("rad(180)")["numericValue"], 3.141592653589793, places=9
        )
        self.assertEqual(
            calc.evaluate_query("sinh(0) + cosh(0) + tanh(0)")["formatted"], "1"
        )

        self.assertEqual(calc.evaluate_query("ln(e)")["formatted"], "1")
        self.assertEqual(calc.evaluate_query("log(1000)")["formatted"], "3")
        self.assertEqual(calc.evaluate_query("log10(100)")["formatted"], "2")
        self.assertEqual(calc.evaluate_query("log2(1024)")["formatted"], "10")
        self.assertEqual(calc.evaluate_query("log(8, 2)")["formatted"], "3")
        self.assertAlmostEqual(
            calc.evaluate_query("exp(1)")["numericValue"], 2.718281828459045, places=9
        )

        self.assertEqual(calc.evaluate_query("0!")["formatted"], "1")
        self.assertEqual(calc.evaluate_query("5!")["formatted"], "120")
        self.assertEqual(calc.evaluate_query("(2+3)!")["formatted"], "120")
        self.assertEqual(calc.evaluate_query("2 * 4!")["formatted"], "48")
        self.assertEqual(calc.evaluate_query("-5!")["formatted"], "-120")
        self.assertEqual(calc.evaluate_query("nCr(10, 3)")["formatted"], "120")
        self.assertEqual(calc.evaluate_query("nPr(10, 3)")["formatted"], "720")
        self.assertEqual(calc.evaluate_query("gcd(48, 18)")["formatted"], "6")
        self.assertEqual(calc.evaluate_query("lcm(12, 18)")["formatted"], "36")

        self.assertEqual(calc.evaluate_query("min(5, 2, 8)")["formatted"], "2")
        self.assertEqual(calc.evaluate_query("max(5, 2, 8)")["formatted"], "8")
        self.assertEqual(calc.evaluate_query("sum(1, 2, 3, 4)")["formatted"], "10")
        self.assertEqual(calc.evaluate_query("mean(10, 20, 30)")["formatted"], "20")
        self.assertEqual(calc.evaluate_query("median(1, 3, 2, 9)")["formatted"], "2.5")
        self.assertEqual(
            calc.evaluate_query("stddev(2, 4, 4, 4, 5, 5, 7, 9)")["formatted"], "2"
        )

    def test_percentages_and_modulo(self):
        self.assertEqual(calc.evaluate_query("15% of 240")["formatted"], "36")
        self.assertEqual(calc.evaluate_query("200 + 15%")["formatted"], "230")
        self.assertEqual(calc.evaluate_query("200 - 15%")["formatted"], "170")
        self.assertEqual(calc.evaluate_query("50%")["formatted"], "0.5")
        self.assertEqual(calc.evaluate_query("50% + 25%")["formatted"], "0.75")
        self.assertEqual(calc.evaluate_query("100 * 20%")["formatted"], "20")
        self.assertEqual(calc.evaluate_query("17 % 5")["formatted"], "2")
        self.assertEqual(calc.evaluate_query("mod(17, 5)")["formatted"], "2")

    def test_bases_bitwise_and_ans(self):
        res = calc.evaluate_query("0xff + 1", mode="calc")
        self.assertEqual(res["formatted"], "256")
        self.assertEqual(res["bases"]["hex"], "0x100")
        self.assertEqual(res["bases"]["bin"], "0b100000000")
        self.assertEqual(res["bases"]["oct"], "0o400")

        self.assertEqual(calc.evaluate_query("0b1010 & 0b1100")["formatted"], "8")
        self.assertEqual(calc.evaluate_query("0b1010 | 0b0101")["formatted"], "15")
        self.assertEqual(calc.evaluate_query("0o755")["formatted"], "493")
        self.assertEqual(calc.evaluate_query("1 << 8")["formatted"], "256")
        self.assertEqual(calc.evaluate_query("256 >> 4")["formatted"], "16")
        self.assertEqual(calc.evaluate_query("~0")["formatted"], "-1")
        self.assertEqual(calc.evaluate_query("xor(0b1010, 0b1100)")["formatted"], "6")

        self.assertEqual(calc.evaluate_query("255 to hex")["formatted"], "0xff")
        self.assertEqual(calc.evaluate_query("0xff to dec")["formatted"], "255")
        self.assertEqual(calc.evaluate_query("42 to bin")["formatted"], "0b101010")
        self.assertEqual(calc.evaluate_query("64 to oct")["formatted"], "0o100")

        self.assertEqual(calc.evaluate_query("ans * 2 + 1", ans=20)["formatted"], "41")

    def test_safety_and_errors(self):
        for unsafe in (
            "__import__('os').system('echo pwn')",
            "open('/etc/passwd')",
            "(1).__class__",
            "[x for x in range(10)]",
            "lambda x: x",
        ):
            res = calc.evaluate_query(unsafe)
            self.assertFalse(res["ok"], f"Unsafe expression should fail: {unsafe}")

        div0 = calc.evaluate_query("1 / 0")
        self.assertFalse(div0["ok"])
        self.assertEqual(div0["errorCode"], "math")

        huge_pow = calc.evaluate_query("9^9^9")
        self.assertFalse(huge_pow["ok"])
        self.assertEqual(huge_pow["errorCode"], "math")

        huge_fact = calc.evaluate_query("10000!")
        self.assertFalse(huge_fact["ok"])
        self.assertEqual(huge_fact["errorCode"], "math")

        inc = calc.evaluate_query("2 +")
        self.assertFalse(inc["ok"])
        self.assertEqual(inc["errorCode"], "incomplete")

        unclosed = calc.evaluate_query("(1 + 2")
        self.assertFalse(unclosed["ok"])
        self.assertEqual(unclosed["errorCode"], "incomplete")


class TestUnitConversions(unittest.TestCase):
    def test_length_mass_data_time_speed_volume_area_angle(self):
        km_mi = calc.evaluate_query("10 km to miles")
        self.assertTrue(km_mi["ok"])
        self.assertEqual(km_mi["category"], "unit")
        self.assertAlmostEqual(km_mi["numericValue"], 6.21371192237, places=4)
        self.assertTrue(km_mi["formatted"].endswith(" mi"))

        gb_mib = calc.evaluate_query("2.5 gb to mib")
        self.assertTrue(gb_mib["ok"])
        self.assertAlmostEqual(gb_mib["numericValue"], 2.5e9 / (1024**2), places=3)
        self.assertEqual(gb_mib["formatted"], "2384.19 MiB")

        self.assertAlmostEqual(
            calc.evaluate_query("10 in to cm")["numericValue"], 25.4, places=6
        )
        self.assertAlmostEqual(
            calc.evaluate_query("25.4 cm in in")["numericValue"], 10.0, places=6
        )
        self.assertAlmostEqual(
            calc.evaluate_query("100 kg to lb")["numericValue"], 220.462262, places=3
        )
        self.assertEqual(calc.evaluate_query("3.5 h to min")["formatted"], "210 min")
        self.assertAlmostEqual(
            calc.evaluate_query("100 km/h to mph")["numericValue"], 62.1371, places=3
        )
        self.assertAlmostEqual(
            calc.evaluate_query("1 gal to l")["numericValue"], 3.785411784, places=4
        )
        self.assertEqual(
            calc.evaluate_query("(10 + 5) km to m")["formatted"], "15000 m"
        )
        self.assertEqual(calc.evaluate_query("pi rad to deg")["formatted"], "180 °")

    def test_temperature_and_mismatch(self):
        f_to_c = calc.evaluate_query("100 f to c")
        self.assertTrue(f_to_c["ok"])
        self.assertAlmostEqual(f_to_c["numericValue"], 37.7777777778, places=4)
        self.assertEqual(f_to_c["formatted"], "37.7778 °C")

        self.assertEqual(calc.evaluate_query("-40 c to f")["formatted"], "-40 °F")
        self.assertEqual(calc.evaluate_query("0 c to k")["formatted"], "273.15 K")
        self.assertEqual(calc.evaluate_query("32°F to °C")["formatted"], "0 °C")

        mismatch = calc.evaluate_query("10 km to kg")
        self.assertFalse(mismatch["ok"])
        self.assertEqual(mismatch["errorCode"], "unit_mismatch")


class TestCurrencyAndCrypto(unittest.TestCase):
    def setUp(self):
        self._tmpdir = tempfile.TemporaryDirectory(prefix="yedot-calc-test-")
        self._env_patch = mock.patch.dict(
            os.environ, {"XDG_CACHE_HOME": self._tmpdir.name}
        )
        self._env_patch.start()

    def tearDown(self):
        self._env_patch.stop()
        self._tmpdir.cleanup()

    def test_fiat_conversion_and_cache(self):
        ecb_payload = {
            "amount": 1.0,
            "base": "EUR",
            "date": "2026-12-30",
            "rates": {"USD": 1.085, "GBP": 0.85, "JPY": 165.0},
        }
        with mock.patch(
            "urllib.request.urlopen", return_value=_FakeResponse(ecb_payload)
        ) as m_open:
            res = calc.evaluate_query("100 usd to eur")
            self.assertTrue(res["ok"])
            self.assertEqual(res["category"], "currency")
            self.assertEqual(m_open.call_count, 1)
            expected_eur = 100.0 / 1.085
            self.assertAlmostEqual(res["numericValue"], expected_eur, places=4)
            self.assertEqual(res["formatted"], f"€{expected_eur:,.2f}")
            self.assertIn("1 USD =", res["subtitle"])
            self.assertIn("1 EUR =", res["subtitle"])
            self.assertIn("ECB", res["subtitle"])

            # Second query should hit the disk cache and NOT call urlopen again
            res2 = calc.evaluate_query("$50 to gbp")
            self.assertTrue(res2["ok"])
            self.assertEqual(m_open.call_count, 1)
            self.assertTrue(res2["meta"]["cached"])
            self.assertFalse(res2["meta"]["stale"])
            self.assertTrue(res2["formatted"].startswith("£"))

            # JPY zero-decimal formatting
            res_jpy = calc.evaluate_query("100 eur to jpy")
            self.assertTrue(res_jpy["ok"])
            self.assertEqual(res_jpy["formatted"], "¥16,500")

            # Pound alias with fiat target -> GBP
            res_gbp = calc.evaluate_query("100 pounds to usd")
            self.assertTrue(res_gbp["ok"])
            self.assertTrue(res_gbp["formatted"].startswith("$"))

    def test_crypto_conversion_quotes_and_cache(self):
        cg_payload = {
            "bitcoin": {
                "usd": 96500.0,
                "usd_24h_change": 2.45,
                "eur": 88940.0,
                "eur_24h_change": 2.1,
            },
            "ethereum": {
                "usd": 3250.0,
                "usd_24h_change": -1.25,
                "eur": 2995.0,
            },
        }
        with mock.patch(
            "urllib.request.urlopen", return_value=_FakeResponse(cg_payload)
        ) as m_open:
            res = calc.evaluate_query("0.25 btc to usd")
            self.assertTrue(res["ok"])
            self.assertEqual(res["category"], "crypto")
            self.assertAlmostEqual(res["numericValue"], 24125.0, places=2)
            self.assertEqual(res["formatted"], "$24,125.00")
            self.assertIn("CoinGecko", res["subtitle"])
            self.assertEqual(m_open.call_count, 1)

            # `btc eur` quote hits cache
            res_eur = calc.evaluate_query("btc eur")
            self.assertTrue(res_eur["ok"])
            self.assertEqual(res_eur["category"], "quote")
            self.assertEqual(res_eur["formatted"], "€88,940.00")
            self.assertIn("+2.10% 24h", res_eur["subtitle"])
            self.assertEqual(m_open.call_count, 1)

            # `eth price` fetches ethereum
            res_eth = calc.evaluate_query("eth price")
            self.assertTrue(res_eth["ok"])
            self.assertEqual(res_eth["category"], "quote")
            self.assertEqual(res_eth["formatted"], "$3,250.00")
            self.assertIn("-1.25% 24h", res_eth["subtitle"])
            self.assertEqual(m_open.call_count, 2)

            # Fiat -> crypto (`9650 usd to btc` -> 0.1 BTC), hits bitcoin cache
            res_rev = calc.evaluate_query("9650 usd to btc")
            self.assertTrue(res_rev["ok"])
            self.assertAlmostEqual(res_rev["numericValue"], 0.1, places=6)
            self.assertEqual(res_rev["formatted"], "0.1 BTC")
            self.assertEqual(m_open.call_count, 2)

            # Crypto -> crypto (`1 btc to eth`), hits both caches
            res_x = calc.evaluate_query("1 btc to eth")
            self.assertTrue(res_x["ok"])
            self.assertAlmostEqual(res_x["numericValue"], 96500.0 / 3250.0, places=4)
            self.assertTrue(res_x["formatted"].endswith(" ETH"))
            self.assertEqual(m_open.call_count, 2)

    def test_offline_stale_cache_and_unknown_currency(self):
        # Offline with empty cache -> calm offline error, never hardcoded rates
        with mock.patch(
            "urllib.request.urlopen",
            side_effect=urllib.error.URLError("Network is unreachable"),
        ):
            off = calc.evaluate_query("100 usd to eur")
            self.assertFalse(off["ok"])
            self.assertEqual(off["errorCode"], "offline")

            off_crypto = calc.evaluate_query("eth price")
            self.assertFalse(off_crypto["ok"])
            self.assertEqual(off_crypto["errorCode"], "offline")

        # Write an expired fiat cache entry and verify stale fallback when offline
        cache_path = Path(self._tmpdir.name) / "yedotfileos" / "calc-fiat-rates.json"
        cache_path.parent.mkdir(parents=True, exist_ok=True)
        cache_path.write_text(
            json.dumps(
                {
                    "fetchedAt": time.time() - 48 * 3600,
                    "date": "2026-12-28",
                    "rates": {"EUR": 1.0, "USD": 1.1},
                }
            ),
            encoding="utf-8",
        )
        with mock.patch(
            "urllib.request.urlopen",
            side_effect=urllib.error.URLError("Offline"),
        ):
            stale = calc.evaluate_query("110 usd to eur")
            self.assertTrue(stale["ok"])
            self.assertTrue(stale["meta"]["stale"])
            self.assertEqual(stale["formatted"], "€100.00")
            self.assertIn("offline", stale["subtitle"])

        # Unknown currency / ticker
        unk = calc.evaluate_query("100 usd to zzz")
        self.assertFalse(unk["ok"])
        self.assertEqual(unk["errorCode"], "unknown_currency")

        unk_price = calc.evaluate_query("notacoin price")
        self.assertFalse(unk_price["ok"])
        self.assertEqual(unk_price["errorCode"], "unknown_currency")

    def test_cli_subprocess_protocol(self):
        env = dict(os.environ, XDG_CACHE_HOME=self._tmpdir.name)
        out = subprocess.check_output(
            [
                sys.executable,
                str(CALC_SCRIPT),
                "eval",
                "--mode",
                "calc",
                "--ans",
                "10",
                "--req-id",
                "7",
                "--",
                "ans * 3 + 2",
            ],
            text=True,
            env=env,
        )
        payload = json.loads(out)
        self.assertTrue(payload["ok"])
        self.assertEqual(payload["reqId"], 7)
        self.assertEqual(payload["formatted"], "32")
        self.assertEqual(payload["numericValue"], 32)
        self.assertEqual(payload["bases"]["hex"], "0x20")

        # Negative query after `--` is not treated as a CLI flag
        neg = json.loads(
            subprocess.check_output(
                [sys.executable, str(CALC_SCRIPT), "eval", "--", "-40 c to f"],
                text=True,
                env=env,
            )
        )
        self.assertTrue(neg["ok"])
        self.assertEqual(neg["formatted"], "-40 °F")


def _extract_qml_function(source: str, name: str) -> str:
    """Extract a QML JS function and strip Qt type annotations for Node execution."""
    pattern = re.compile(
        rf"^\s*function\s+{re.escape(name)}\s*\(([^)]*)\)\s*"
        rf"(?::\s*\w+)?\s*\{{",
        re.MULTILINE,
    )
    match = pattern.search(source)
    if not match:
        raise AssertionError(f"Could not find function {name} in LauncherService.qml")
    start = match.end()
    depth = 1
    pos = start
    while pos < len(source) and depth > 0:
        ch = source[pos]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        pos += 1
    raw_params = match.group(1)
    # Strip `: type` annotations from parameters while preserving defaults
    clean_params = re.sub(r":\s*[A-Za-z_]\w*", "", raw_params)
    body = source[start : pos - 1]
    return f"function {name}({clean_params}) {{{body}}}"


def _extract_qml_property_expr(source: str, prop_name: str) -> str:
    """Extract a readonly property initializer from LauncherService.qml."""
    pattern = re.compile(
        rf"^\s*readonly\s+property\s+\w+\s+{re.escape(prop_name)}\s*:\s*", re.MULTILINE
    )
    match = pattern.search(source)
    if not match:
        raise AssertionError(
            f"Could not find property {prop_name} in LauncherService.qml"
        )
    pos = match.end()
    while pos < len(source) and source[pos] in " \t\n":
        pos += 1
    if source[pos] == "(":
        depth = 0
        start = pos
        while pos < len(source):
            if source[pos] == "(":
                depth += 1
            elif source[pos] == ")":
                depth -= 1
                if depth == 0:
                    return source[start : pos + 1]
            pos += 1
    end_line = source.find("\n", pos)
    return source[pos : len(source) if end_line < 0 else end_line].strip()


class TestLauncherServiceSearchAndBangs(unittest.TestCase):
    def test_qml_money_tokens_cover_all_fiat_codes_and_aliases(self):
        source = LAUNCHER_SERVICE.read_text(encoding="utf-8")
        expr = _extract_qml_property_expr(source, "calcMoneyTokens")
        tokens = set(re.findall(r'(?:"([^"]+)"|([a-z][a-z0-9]*))\s*:\s*true', expr))
        present = {quoted or bare for quoted, bare in tokens}
        for code in calc.FIAT_CODES:
            self.assertIn(code.lower(), present, f"missing fiat token {code}")
        for alias in calc.FIAT_ALIASES:
            if " " not in alias and alias.isalpha():
                self.assertIn(alias.lower(), present, f"missing fiat alias {alias}")

    def test_qml_wiring_and_layout_untouched(self):
        source = LAUNCHER_SERVICE.read_text(encoding="utf-8")
        # Async helper wiring
        self.assertIn('Quickshell.shellPath("scripts/launcher_calc.py")', source)
        self.assertIn("readonly property Timer calcDebounce: Timer", source)
        self.assertIn("readonly property Process calcProcess: Process", source)
        # YouTube URL constant
        self.assertIn("https://www.youtube.com/results?search_query=", source)
        # Layout properties remain intact
        for prop in (
            "panelWidth",
            "panelHeight",
            "fieldHeight",
            "rowHeight",
            "rowSpacing",
            "chromeHeight",
        ):
            self.assertRegex(source, rf"\bproperty\s+\w+\s+{prop}\b")

    @unittest.skipUnless(
        shutil.which("node"), "node is required to execute QML JS helpers"
    )
    def test_bangs_search_rows_and_plain_detection_in_node(self):
        source = LAUNCHER_SERVICE.read_text(encoding="utf-8")
        math_func_lead = _extract_qml_property_expr(source, "mathFuncLead")
        calc_money_tokens = _extract_qml_property_expr(source, "calcMoneyTokens")
        default_search_url = _extract_qml_property_expr(source, "defaultSearchUrl")
        youtube_search_url = _extract_qml_property_expr(source, "youtubeSearchUrl")
        address_pattern = _extract_qml_property_expr(source, "addressPattern")

        fn_names = (
            "isMoneyToken",
            "looksLikeConversion",
            "looksLikeQuoteOrPair",
            "looksLikeNetworkCalc",
            "looksLikeMath",
            "parseSearchBang",
            "webSearchRow",
            "youtubeSearchRow",
            "fallbacks",
            "calculate",
            "evaluate",
        )
        extracted_fns = "\n".join(_extract_qml_function(source, fn) for fn in fn_names)

        js_harness = f"""
const SettingsService = {{ launcherSearchUrl: "https://duckduckgo.com/?q=" }};
function makeFmt(str) {{
    const obj = new String(str);
    obj.arg = function(v) {{
        return makeFmt(String(this).replace(/%\\d+/, String(v)));
    }};
    return obj;
}}
const Tr = {{ t(s) {{ return makeFmt(s); }} }};

const root = {{
    mathSymbols: {{ pi: "Math.PI", e: "Math.E", sqrt: "Math.sqrt" }},
    mathFuncLead: {math_func_lead},
    calcMoneyTokens: {calc_money_tokens},
    defaultSearchUrl: {default_search_url},
    youtubeSearchUrl: {youtube_search_url},
    addressPattern: {address_pattern},
    calcResult: null,
    calcTerm: "",
    calcMode: "",
    calcLoading: false,
    lastCalcAnswer: null,
    applications: [
        {{ kind: "app", id: "gimp.desktop", name: "GIMP", keywords: "image editor" }},
        {{ kind: "app", id: "ghostty.desktop", name: "Ghostty", keywords: "terminal" }},
        {{ kind: "app", id: "yazi.desktop", name: "Yazi", keywords: "files" }},
        {{ kind: "app", id: "firefox.desktop", name: "Firefox", keywords: "browser" }},
    ],
    modeFor(q) {{
        if (q.startsWith("=")) return {{ id: "calculate", prefix: "=" }};
        return {{ id: "apps", prefix: "" }};
    }},
    termFor(q) {{ return q.startsWith("=") ? q.slice(1).trim() : q.trim(); }},
    aliasMatches() {{ return {{ rows: [], appIds: {{}} }}; }},
    matchProviders() {{ return []; }},
    rank(term) {{
        const list = root.applications.filter(
            a => !term || a.name.toLowerCase().includes(term)
        );
        list.sort((a, b) => {{
            const la = a.name.toLowerCase().startsWith(term) ? 0 : 1;
            const lb = b.name.toLowerCase().startsWith(term) ? 0 : 1;
            return la - lb;
        }});
        return list;
    }},
}};
{extracted_fns}
for (const fn of [{", ".join(fn_names)}]) {{
    root[fn.name] = fn;
}}
// Also attach search()
{_extract_qml_function(source, "search")}
root.search = search;

const normRows = (rows) => rows.map(r => ({{
    kind: r.kind,
    id: r.id,
    name: String(r.name),
    subtitle: String(r.subtitle ?? ""),
    argv: r.argv || null,
    numericValue: r.numericValue ?? null,
    copyable: r.copyable,
}}));

const out = {{
    bangs: {{
        g_space: root.parseSearchBang("g rust async"),
        yt_space: root.parseSearchBang("yt lo-fi beats"),
        g_only: root.parseSearchBang("g"),
        g_trailing: root.parseSearchBang("g   "),
        gimp: root.parseSearchBang("gimp"),
        y_only: root.parseSearchBang("y"),
        yt_only: root.parseSearchBang("yt"),
        yt_trailing: root.parseSearchBang("yt "),
        yt_dlp: root.parseSearchBang("yt-dlp"),
        youtube_word: root.parseSearchBang("youtube"),
    }},
    plainSearch: normRows(root.search("rust async")),
    gBangSearch: normRows(root.search("g rust async")),
    ytBangSearch: normRows(root.search("yt lo-fi beats")),
    gAppSearch: normRows(root.search("g")),
    yAppSearch: normRows(root.search("y")),
    addressSearch: normRows(root.search("example.com")),
    looksLikeMath: {{
        fiat: root.looksLikeMath("100 usd to eur"),
        mad_fiat: root.looksLikeMath("100 mad to eur"),
        mad_inverse: root.looksLikeMath("100 usd to mad"),
        gulf_fiat: root.looksLikeMath("100 aed to sar"),
        lira_symbol: root.looksLikeMath("₺100 to eur"),
        dirham_quote: root.looksLikeMath("dirham price"),
        mad_pair: root.looksLikeMath("mad eur"),
        crypto: root.looksLikeMath("0.25 btc to usd"),
        quote: root.looksLikeMath("btc price"),
        pair: root.looksLikeMath("btc eur"),
        unit: root.looksLikeMath("10 km to miles"),
        data: root.looksLikeMath("2.5 gb to mib"),
        temp: root.looksLikeMath("100 f to c"),
        implicit: root.looksLikeMath("2pi"),
        fact: root.looksLikeMath("5!"),
        pct: root.looksLikeMath("15% of 240"),
        hex: root.looksLikeMath("0xff + 1"),
        app_firefox: root.looksLikeMath("firefox"),
        app_gimp: root.looksLikeMath("gimp"),
        app_yazi: root.looksLikeMath("yazi"),
        app_ytdlp: root.looksLikeMath("yt-dlp"),
        arch: root.looksLikeMath("x86-64"),
        english_price: root.looksLikeMath("good price"),
        english_pair: root.looksLikeMath("file manager"),
    }},
    looksLikeNetwork: {{
        fiat: root.looksLikeNetworkCalc("100 usd to eur"),
        mad: root.looksLikeNetworkCalc("100 mad to eur"),
        crypto: root.looksLikeNetworkCalc("eth price"),
        symbol: root.looksLikeNetworkCalc("₺100 to eur"),
        unit: root.looksLikeNetworkCalc("10 km to miles"),
        math: root.looksLikeNetworkCalc("2 + 2"),
    }},
}};

// Test calculate() with async payload and calm errors
root.calcTerm = "100 usd to eur";
root.calcMode = "calculate";
root.calcResult = {{
    ok: true, category: "currency", expression: "100 USD to EUR",
    formatted: "€92.15", copyText: "€92.15", numericValue: 92.15,
    subtitle: "100 USD → EUR  ·  ECB · just now"
}};
out.calcSuccess = normRows(root.calculate("100 usd to eur", true));

root.calcTerm = "100 usd to eur";
root.calcMode = "calculate";
root.calcResult = {{
    ok: false,
    errorCode: "offline",
    error: "Offline — unable to fetch live exchange rates"
}};
out.calcOffline = normRows(root.calculate("100 usd to eur", true));

root.calcTerm = "2 +";
root.calcMode = "calculate";
root.calcResult = {{
    ok: false, errorCode: "incomplete", error: "Incomplete expression"
}};
out.calcIncomplete = normRows(root.calculate("2 +", true));

root.calcTerm = "100 usd to zzz";
root.calcMode = "apps";
root.calcResult = {{
    ok: false, errorCode: "unknown_currency", error: "Unknown currency"
}};
out.calcPlainError = normRows(root.calculate("100 usd to zzz", false));

console.log(JSON.stringify(out));
"""
        proc = subprocess.run(
            ["node", "-e", js_harness],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, f"Node harness failed: {proc.stderr}")
        data = json.loads(proc.stdout)

        # Bang parsing
        self.assertEqual(data["bangs"]["g_space"]["kind"], "web")
        self.assertEqual(data["bangs"]["g_space"]["query"], "rust async")
        self.assertEqual(data["bangs"]["yt_space"]["kind"], "youtube")
        self.assertEqual(data["bangs"]["yt_space"]["query"], "lo-fi beats")
        for non_bang in (
            "g_only",
            "g_trailing",
            "gimp",
            "y_only",
            "yt_only",
            "yt_trailing",
            "yt_dlp",
            "youtube_word",
        ):
            self.assertIsNone(
                data["bangs"][non_bang], f"{non_bang} must not match bang"
            )

        # Plain search fallbacks include both web and YouTube via xdg-open
        plain_ids = [row["id"] for row in data["plainSearch"]]
        self.assertEqual(plain_ids, ["web", "youtube", "run", "terminal"])
        self.assertEqual(
            data["plainSearch"][0]["argv"],
            ["xdg-open", "https://duckduckgo.com/?q=rust%20async"],
        )
        self.assertEqual(
            data["plainSearch"][1]["argv"],
            ["xdg-open", "https://www.youtube.com/results?search_query=rust%20async"],
        )
        for row in data["plainSearch"]:
            self.assertEqual(row["kind"], "command")

        # Direct bang `g rust async` puts web first, no duplicate web row
        g_ids = [row["id"] for row in data["gBangSearch"]]
        self.assertEqual(g_ids[0], "web")
        self.assertEqual(g_ids.count("web"), 1)
        self.assertIn("youtube", g_ids)
        self.assertIn("run", g_ids)
        self.assertIn("terminal", g_ids)
        self.assertEqual(
            data["gBangSearch"][0]["argv"],
            ["xdg-open", "https://duckduckgo.com/?q=rust%20async"],
        )

        # Direct bang `yt lo-fi beats` puts YouTube first, no duplicate youtube row
        yt_ids = [row["id"] for row in data["ytBangSearch"]]
        self.assertEqual(yt_ids[0], "youtube")
        self.assertEqual(yt_ids.count("youtube"), 1)
        self.assertIn("web", yt_ids)
        self.assertEqual(
            data["ytBangSearch"][0]["argv"],
            ["xdg-open", "https://www.youtube.com/results?search_query=lo-fi%20beats"],
        )

        # App search for `g` and `y` still puts apps BEFORE fallbacks
        self.assertEqual(data["gAppSearch"][0]["kind"], "app")
        self.assertEqual(data["gAppSearch"][0]["name"], "GIMP")
        self.assertEqual(data["yAppSearch"][0]["kind"], "app")
        self.assertEqual(data["yAppSearch"][0]["name"], "Yazi")

        # Address fallback still works before web/youtube
        addr_ids = [row["id"] for row in data["addressSearch"]]
        self.assertEqual(addr_ids[:3], ["open", "web", "youtube"])

        # Plain-mode detection
        for key in (
            "fiat",
            "mad_fiat",
            "mad_inverse",
            "gulf_fiat",
            "lira_symbol",
            "dirham_quote",
            "mad_pair",
            "crypto",
            "quote",
            "pair",
            "unit",
            "data",
            "temp",
            "implicit",
            "fact",
            "pct",
            "hex",
        ):
            self.assertTrue(
                data["looksLikeMath"][key],
                f"looksLikeMath should be True for {key}",
            )
        for key in (
            "app_firefox",
            "app_gimp",
            "app_yazi",
            "app_ytdlp",
            "arch",
            "english_price",
            "english_pair",
        ):
            self.assertFalse(
                data["looksLikeMath"][key],
                f"looksLikeMath should be False for {key}",
            )

        # Network classification
        self.assertTrue(data["looksLikeNetwork"]["fiat"])
        self.assertTrue(data["looksLikeNetwork"]["mad"])
        self.assertTrue(data["looksLikeNetwork"]["symbol"])
        self.assertTrue(data["looksLikeNetwork"]["crypto"])
        self.assertFalse(data["looksLikeNetwork"]["unit"])
        self.assertFalse(data["looksLikeNetwork"]["math"])

        # Calculator row rendering & calm error handling
        self.assertEqual(len(data["calcSuccess"]), 1)
        self.assertEqual(data["calcSuccess"][0]["kind"], "calculation")
        self.assertEqual(data["calcSuccess"][0]["name"], "€92.15")
        self.assertAlmostEqual(data["calcSuccess"][0]["numericValue"], 92.15, places=2)

        self.assertEqual(len(data["calcOffline"]), 1)
        self.assertEqual(data["calcOffline"][0]["kind"], "calculation")
        self.assertFalse(data["calcOffline"][0]["copyable"])
        self.assertEqual(data["calcIncomplete"], [])
        self.assertEqual(data["calcPlainError"], [])


if __name__ == "__main__":
    unittest.main()
