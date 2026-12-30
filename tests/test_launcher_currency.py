"""Extended fiat coverage tests for launcher_calc.py."""

from __future__ import annotations

import importlib.util
import json
import os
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


def _load_calc_module():
    spec = importlib.util.spec_from_file_location("launcher_calc_currency", CALC_SCRIPT)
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


class TestBroadCurrencySupport(unittest.TestCase):
    def setUp(self):
        self._tmpdir = tempfile.TemporaryDirectory(prefix="yedot-currency-test-")
        self._env_patch = mock.patch.dict(
            os.environ, {"XDG_CACHE_HOME": self._tmpdir.name}
        )
        self._env_patch.start()

    def tearDown(self):
        self._env_patch.stop()
        self._tmpdir.cleanup()

    def test_common_world_currencies_and_aliases(self):
        expected = {
            "MAD", "AED", "SAR", "QAR", "KWD", "BHD", "OMR", "JOD",
            "EGP", "DZD", "TND", "LYD", "IQD", "LBP", "SYP", "YER",
            "AFN", "PKR", "BDT", "LKR", "NPR", "NGN", "KES", "GHS",
            "ETB", "ZAR", "ARS", "CLP", "COP", "PEN", "VND", "THB",
            "IDR", "PHP", "TWD", "UAH", "RUB", "KZT", "XAF", "XOF",
            "XPF", "XCD", "XCG", "MXN", "BRL",
        }
        self.assertTrue(expected <= calc.FIAT_CODES)
        self.assertEqual(calc.resolve_fiat("mad"), "MAD")
        self.assertEqual(calc.resolve_fiat("moroccan dirham"), "MAD")
        self.assertEqual(calc.resolve_fiat("uae dirham"), "AED")
        self.assertEqual(calc.resolve_fiat("₺"), "TRY")
        self.assertEqual(calc.format_fiat(1234.5, "MAD"), "1,234.50 MAD")

    def test_mad_uses_broad_fallback_and_caches_merged_table(self):
        ecb_payload = {
            "amount": 1.0,
            "base": "EUR",
            "date": "2026-12-30",
            "rates": {"USD": 1.085, "GBP": 0.85, "JPY": 165.0},
        }
        broad_payload = {
            "result": "success",
            "base_code": "USD",
            "time_last_update_utc": "Wed, 30 Dec 2026 00:02:32 +0000",
            "rates": {
                "USD": 1.0,
                "EUR": 0.8,
                "MAD": 10.0,
                "AED": 3.6725,
                "SAR": 3.75,
            },
        }
        calls: list[str] = []

        def fake_urlopen(req, timeout=0):
            url = req.full_url
            calls.append(url)
            if "frankfurter" in url:
                return _FakeResponse(ecb_payload)
            if "open.er-api.com" in url:
                return _FakeResponse(broad_payload)
            raise urllib.error.URLError("unexpected url")

        with mock.patch("urllib.request.urlopen", side_effect=fake_urlopen):
            res = calc.evaluate_query("100 mad to eur")
            self.assertTrue(res["ok"])
            self.assertEqual(res["formatted"], "€8.00")
            self.assertEqual(res["category"], "currency")
            self.assertAlmostEqual(res["numericValue"], 8.0, places=6)
            self.assertIn("ExchangeRate-API", res["meta"]["source"])
            self.assertIn("ECB", res["meta"]["source"])
            self.assertEqual(len(calls), 2)

            # Cache now holds both ECB and broad rates; no more requests.
            res2 = calc.evaluate_query("100 eur to mad")
            self.assertTrue(res2["ok"])
            self.assertEqual(res2["formatted"], "1,250.00 MAD")
            self.assertTrue(res2["meta"]["cached"])
            self.assertEqual(len(calls), 2)

        cached = calc._read_cache("calc-fiat-rates.json")
        self.assertIn("MAD", cached["rates"])
        self.assertIn("ExchangeRate-API", cached["source"])

    def test_broad_only_when_ecb_unreachable(self):
        broad_payload = {
            "result": "success",
            "base_code": "USD",
            "time_last_update_utc": "Wed, 30 Dec 2026 00:02:32 +0000",
            "rates": {
                "USD": 1.0,
                "EUR": 0.8,
                "MAD": 10.0,
                "JPY": 150.0,
            },
        }
        calls: list[str] = []

        def fake_urlopen(req, timeout=0):
            url = req.full_url
            calls.append(url)
            if "frankfurter" in url:
                raise urllib.error.URLError("ECB offline")
            if "open.er-api.com" in url:
                return _FakeResponse(broad_payload)
            raise urllib.error.URLError("unexpected url")

        with mock.patch("urllib.request.urlopen", side_effect=fake_urlopen):
            res = calc.evaluate_query("100 usd to mad")
            self.assertTrue(res["ok"])
            self.assertEqual(res["formatted"], "1,000.00 MAD")
            self.assertEqual(res["meta"]["source"], "ExchangeRate-API")
            self.assertEqual(len(calls), 3)

            res_jpy = calc.evaluate_query("100 mad to jpy")
            self.assertTrue(res_jpy["ok"])
            self.assertEqual(res_jpy["formatted"], "¥1,500")
            self.assertEqual(len(calls), 3)

    def test_currency_api_cdn_payload_is_filtered_to_fiat(self):
        cdn_payload = {
            "date": "2026-12-30",
            "usd": {
                "usd": 1.0,
                "eur": 0.8,
                "mad": 10.0,
                "btc": 0.00001,
            },
        }
        calls: list[str] = []

        def fake_urlopen(req, timeout=0):
            url = req.full_url
            calls.append(url)
            if "frankfurter" in url or "open.er-api.com" in url:
                raise urllib.error.URLError("provider offline")
            if "currency-api" in url:
                return _FakeResponse(cdn_payload)
            raise urllib.error.URLError("unexpected url")

        with mock.patch("urllib.request.urlopen", side_effect=fake_urlopen):
            res = calc.evaluate_query("100 mad to eur")
            self.assertTrue(res["ok"])
            self.assertEqual(res["formatted"], "€8.00")
            self.assertEqual(res["meta"]["source"], "ExchangeRate-API")
            self.assertEqual(len(calls), 4)

        cached = calc._read_cache("calc-fiat-rates.json")
        self.assertIn("MAD", cached["rates"])
        self.assertNotIn("BTC", cached["rates"])

    def test_fresh_ecb_cache_is_augmented_without_refetching_ecb(self):
        cache_dir = Path(self._tmpdir.name) / "yedotfileos"
        cache_dir.mkdir(parents=True, exist_ok=True)
        (cache_dir / "calc-fiat-rates.json").write_text(
            json.dumps(
                {
                    "fetchedAt": time.time(),
                    "date": "2026-12-30",
                    "source": "ECB",
                    "rates": {"EUR": 1.0, "USD": 1.085},
                }
            ),
            encoding="utf-8",
        )
        broad_payload = {
            "result": "success",
            "base_code": "USD",
            "date": "2026-12-30",
            "rates": {"USD": 1.0, "EUR": 0.8, "MAD": 10.0},
        }
        calls: list[str] = []

        def fake_urlopen(req, timeout=0):
            url = req.full_url
            calls.append(url)
            if "open.er-api.com" in url:
                return _FakeResponse(broad_payload)
            raise urllib.error.URLError("should not call " + url)

        with mock.patch("urllib.request.urlopen", side_effect=fake_urlopen):
            res = calc.evaluate_query("100 mad to eur")
            self.assertTrue(res["ok"])
            self.assertEqual(res["formatted"], "€8.00")
            self.assertEqual(len(calls), 1)
            self.assertIn("open.er-api.com", calls[0])

    def test_offline_stale_cache_with_mad(self):
        cache_dir = Path(self._tmpdir.name) / "yedotfileos"
        cache_dir.mkdir(parents=True, exist_ok=True)
        (cache_dir / "calc-fiat-rates.json").write_text(
            json.dumps(
                {
                    "fetchedAt": time.time() - 48 * 3600,
                    "date": "2026-12-28",
                    "source": "ECB + ExchangeRate-API",
                    "rates": {"EUR": 1.0, "USD": 1.085, "MAD": 10.0},
                }
            ),
            encoding="utf-8",
        )
        with mock.patch(
            "urllib.request.urlopen",
            side_effect=urllib.error.URLError("Offline"),
        ):
            stale = calc.evaluate_query("100 mad to eur")
            self.assertTrue(stale["ok"])
            self.assertTrue(stale["meta"]["stale"])
            self.assertEqual(stale["formatted"], "€10.00")
            self.assertIn("offline", stale["subtitle"])

    def test_offline_without_mad_in_cache_remains_offline(self):
        cache_dir = Path(self._tmpdir.name) / "yedotfileos"
        cache_dir.mkdir(parents=True, exist_ok=True)
        (cache_dir / "calc-fiat-rates.json").write_text(
            json.dumps(
                {
                    "fetchedAt": time.time(),
                    "date": "2026-12-30",
                    "source": "ECB",
                    "rates": {"EUR": 1.0, "USD": 1.085},
                }
            ),
            encoding="utf-8",
        )
        with self.assertRaises(calc.CalcError) as ctx:
            calc.get_fiat_rates(offline=True, required={"MAD", "EUR"})
        self.assertEqual(ctx.exception.code, "offline")


if __name__ == "__main__":
    unittest.main()
