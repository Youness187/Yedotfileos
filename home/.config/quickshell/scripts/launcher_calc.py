#!/usr/bin/env python3

# ╭──────────────────────────────────────────────────────────────────────────╮
# │                                                                          │
# │   L A U N C H E R   C A L C U L A T O R                                  │
# │   safe AST math · units · live fiat & crypto conversions                 │
# │                                                                          │
# │   github.com/andreumassanet/impasto                                      │
# │                                                                          │
# ╰──────────────────────────────────────────────────────────────────────────╯

"""Advanced calculator, unit converter, and live currency/crypto helper.

CLI JSON Protocol
-----------------
Invocation::

    python3 launcher_calc.py eval [--mode calc|plain] [--ans VALUE]
                                  [--req-id INT] [--offline] -- <query>

Stdout is always a single JSON object (UTF-8).

Success payload::

    {
      "ok": true,
      "reqId": 1,
      "category": "math" | "unit" | "base" | "currency" | "crypto" | "quote",
      "query": "<raw input>",
      "expression": "<normalized display expression>",
      "formatted": "<primary formatted result>",
      "copyText": "<clipboard value>",
      "numericValue": 42.0,
      "subtitle": "<concise subtitle>",
      "bases": {"hex": "0x2a", "bin": "0b101010", "oct": "0o52"},
      "meta": { ... }
    }

Error payload::

    {
      "ok": false,
      "reqId": 1,
      "query": "<raw input>",
      "error": "<calm human-readable message>",
      "errorCode": "incomplete" | "syntax" | "math" | "unit_mismatch"
                   | "unknown_currency" | "offline",
      "hint": "<optional secondary line>"
    }

Live Rate Sources & Cache
-------------------------
* Fiat: Frankfurter (ECB) for official ECB rates, with a broad
  ExchangeRate-API / currency-api fallback for the full ISO currency list
  (including MAD), cached under
  ``$XDG_CACHE_HOME/yedotfileos/calc-fiat-rates.json`` (TTL: 6 hours).
* Crypto: CoinGecko ``/api/v3/simple/price`` keyless API, cached under
  ``$XDG_CACHE_HOME/yedotfileos/calc-crypto-rates.json`` (TTL: 3 minutes).
* No hardcoded exchange rates are shipped. When offline, expired disk cache is
  used with an explicit stale/offline marker if present; otherwise a calm
  ``offline`` error is returned.
"""

from __future__ import annotations

import ast
import json
import math
import os
import re
import statistics
import sys
import tempfile
import time
from decimal import Decimal

# ── LIMITS & CONSTANTS ──────────────────────────────────────────────────────

MAX_EXPR_LENGTH = 500
MAX_AST_DEPTH = 64
MAX_FACTORIAL = 1000
MAX_SHIFT = 256
MAX_EXP_LOG10 = 1000.0

HTTP_TIMEOUT_SECONDS = 3.0
HTTP_USER_AGENT = "Yedotfileos-Launcher/1.0"

FIAT_CACHE_TTL_SECONDS = 6 * 3600  # 6 hours
CRYPTO_CACHE_TTL_SECONDS = 3 * 60  # 3 minutes

FRANKFURTER_URLS = (
    "https://api.frankfurter.dev/v1/latest?base=EUR",
    "https://api.frankfurter.app/latest?from=EUR",
)
BROAD_FIAT_URLS = (
    "https://open.er-api.com/v6/latest/USD",
    (
        "https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/"
        "v1/currencies/usd.json"
    ),
)
COINGECKO_SIMPLE_PRICE_URL = (
    "https://api.coingecko.com/api/v3/simple/price"
)

PHI = (1.0 + math.sqrt(5.0)) / 2.0

MATH_CONSTANTS = {
    "pi": math.pi,
    "e": math.e,
    "tau": math.tau,
    "phi": PHI,
}

# ── MATH FUNCTIONS ──────────────────────────────────────────────────────────


class CalcError(Exception):
    """Structured evaluation error."""

    def __init__(self, message: str, code: str = "syntax", hint: str = ""):
        super().__init__(message)
        self.message = message
        self.code = code
        self.hint = hint


def _snap_trig(val: float) -> float:
    return 0.0 if abs(val) < 1e-14 else val


def _safe_factorial(x):
    if isinstance(x, bool) or not isinstance(x, (int, float)):
        raise CalcError("Factorial requires a non-negative integer", "math")
    if isinstance(x, float):
        if not x.is_integer():
            raise CalcError("Factorial requires an integer", "math")
        x = int(x)
    if x < 0:
        raise CalcError("Factorial is undefined for negative numbers", "math")
    if x > MAX_FACTORIAL:
        raise CalcError(f"Factorial input too large (max {MAX_FACTORIAL})", "math")
    return math.factorial(x)


def _require_int(x, name: str) -> int:
    if isinstance(x, bool) or not isinstance(x, (int, float)):
        raise CalcError(f"{name}() requires integer arguments", "math")
    if isinstance(x, float):
        if not x.is_integer():
            raise CalcError(f"{name}() requires integer arguments", "math")
        return int(x)
    return x


def _fn_cbrt(x):
    if hasattr(math, "cbrt"):
        return math.cbrt(x)
    return math.copysign(abs(x) ** (1.0 / 3.0), x)


def _fn_log(*args):
    if len(args) == 1:
        if args[0] <= 0:
            raise CalcError("Logarithm domain error", "math")
        return math.log10(args[0])
    if len(args) == 2:
        if args[0] <= 0 or args[1] <= 0 or args[1] == 1:
            raise CalcError("Logarithm domain error", "math")
        return math.log(args[0], args[1])
    raise CalcError("log() takes 1 or 2 arguments", "math")


def _fn_ln(x):
    if x <= 0:
        raise CalcError("ln() domain error", "math")
    return math.log(x)


def _fn_log10(x):
    if x <= 0:
        raise CalcError("log10() domain error", "math")
    return math.log10(x)


def _fn_log2(x):
    if x <= 0:
        raise CalcError("log2() domain error", "math")
    return math.log2(x)


def _fn_sqrt(x):
    if x < 0:
        raise CalcError("sqrt() domain error", "math")
    return math.sqrt(x)


def _fn_round(*args):
    if len(args) == 1:
        return round(args[0])
    if len(args) == 2:
        digits = _require_int(args[1], "round")
        return round(args[0], digits)
    raise CalcError("round() takes 1 or 2 arguments", "math")


def _fn_sign(x):
    if x > 0:
        return 1
    if x < 0:
        return -1
    return 0


def _fn_gcd(*args):
    if len(args) < 2:
        raise CalcError("gcd() requires at least 2 arguments", "math")
    ints = [_require_int(a, "gcd") for a in args]
    return math.gcd(*ints)


def _fn_lcm(*args):
    if len(args) < 2:
        raise CalcError("lcm() requires at least 2 arguments", "math")
    ints = [_require_int(a, "lcm") for a in args]
    return math.lcm(*ints)


def _fn_comb(n, k):
    ni = _require_int(n, "nCr")
    ki = _require_int(k, "nCr")
    if ni < 0 or ki < 0:
        raise CalcError("nCr() requires non-negative integers", "math")
    if ni > 10000:
        raise CalcError("nCr() input too large", "math")
    return math.comb(ni, ki)


def _fn_perm(n, k=None):
    ni = _require_int(n, "nPr")
    if ni < 0 or ni > 10000:
        raise CalcError("nPr() input out of range", "math")
    if k is None:
        return _safe_factorial(ni)
    ki = _require_int(k, "nPr")
    if ki < 0:
        raise CalcError("nPr() requires non-negative integers", "math")
    return math.perm(ni, ki)


def _fn_xor(a, b):
    return _require_int(a, "xor") ^ _require_int(b, "xor")


def _fn_mod(a, b):
    if b == 0:
        raise CalcError("Division by zero", "math")
    return a % b


def _fn_pow(a, b):
    return _safe_power(a, b)


def _fn_min(*args):
    if not args:
        raise CalcError("min() requires at least 1 argument", "math")
    return min(args)


def _fn_max(*args):
    if not args:
        raise CalcError("max() requires at least 1 argument", "math")
    return max(args)


def _fn_sum(*args):
    if not args:
        raise CalcError("sum() requires at least 1 argument", "math")
    return sum(args)


def _fn_mean(*args):
    if not args:
        raise CalcError("mean() requires at least 1 argument", "math")
    return statistics.fmean(args)


def _fn_median(*args):
    if not args:
        raise CalcError("median() requires at least 1 argument", "math")
    return statistics.median(args)


def _fn_stddev(*args):
    if not args:
        raise CalcError("stddev() requires at least 1 argument", "math")
    return statistics.pstdev(args)


def _fn_stdev(*args):
    if len(args) < 2:
        raise CalcError("stdev() requires at least 2 arguments", "math")
    return statistics.stdev(args)


def _fn_variance(*args):
    if not args:
        raise CalcError("variance() requires at least 1 argument", "math")
    return statistics.pvariance(args)


def _fn_asin(x):
    if x < -1 or x > 1:
        raise CalcError("asin() domain error", "math")
    return math.asin(x)


def _fn_acos(x):
    if x < -1 or x > 1:
        raise CalcError("acos() domain error", "math")
    return math.acos(x)


def _fn_acosh(x):
    if x < 1:
        raise CalcError("acosh() domain error", "math")
    return math.acosh(x)


def _fn_atanh(x):
    if x <= -1 or x >= 1:
        raise CalcError("atanh() domain error", "math")
    return math.atanh(x)


MATH_FUNCTIONS = {
    "sqrt": _fn_sqrt,
    "cbrt": _fn_cbrt,
    "abs": abs,
    "round": _fn_round,
    "floor": math.floor,
    "ceil": math.ceil,
    "trunc": math.trunc,
    "sign": _fn_sign,
    "sin": lambda x: _snap_trig(math.sin(x)),
    "cos": lambda x: _snap_trig(math.cos(x)),
    "tan": lambda x: _snap_trig(math.tan(x)),
    "asin": _fn_asin,
    "acos": _fn_acos,
    "atan": math.atan,
    "atan2": math.atan2,
    "sind": lambda x: _snap_trig(math.sin(math.radians(x))),
    "cosd": lambda x: _snap_trig(math.cos(math.radians(x))),
    "tand": lambda x: _snap_trig(math.tan(math.radians(x))),
    "asind": lambda x: math.degrees(_fn_asin(x)),
    "acosd": lambda x: math.degrees(_fn_acos(x)),
    "atand": lambda x: math.degrees(math.atan(x)),
    "deg": math.degrees,
    "degrees": math.degrees,
    "rad": math.radians,
    "radians": math.radians,
    "sinh": math.sinh,
    "cosh": math.cosh,
    "tanh": math.tanh,
    "asinh": math.asinh,
    "acosh": _fn_acosh,
    "atanh": _fn_atanh,
    "log": _fn_log,
    "ln": _fn_ln,
    "log10": _fn_log10,
    "log2": _fn_log2,
    "exp": math.exp,
    "pow": _fn_pow,
    "hypot": math.hypot,
    "min": _fn_min,
    "max": _fn_max,
    "sum": _fn_sum,
    "mean": _fn_mean,
    "avg": _fn_mean,
    "median": _fn_median,
    "stddev": _fn_stddev,
    "pstdev": _fn_stddev,
    "stdev": _fn_stdev,
    "variance": _fn_variance,
    "gcd": _fn_gcd,
    "lcm": _fn_lcm,
    "fact": _safe_factorial,
    "factorial": _safe_factorial,
    "ncr": _fn_comb,
    "comb": _fn_comb,
    "choose": _fn_comb,
    "npr": _fn_perm,
    "perm": _fn_perm,
    "mod": _fn_mod,
    "xor": _fn_xor,
}

# ── TOKENIZER & EXPRESSION NORMALIZATION ────────────────────────────────────

TOKEN_SPEC = re.compile(
    r"""
    \s+                                              | # skip whitespace
    (?P<HEX>0[xX][0-9a-fA-F][0-9a-fA-F_]*)           | # hex literal
    (?P<BIN>0[bB][01][01_]*)                         | # binary literal
    (?P<OCT>0[oO][0-7][0-7_]*)                       | # octal literal
    (?P<NUM>(?:\d[\d_]*\.(?:\d[\d_]*)?|\.\d[\d_]*|\d[\d_]*)(?:[eE][+-]?\d[\d_]*)?) |
    (?P<IDENT>[A-Za-z_][A-Za-z0-9_]*)                |
    (?P<OP>\*\*|//|<<|>>|[+\-*/^%&|~])               |
    (?P<LPAREN>\()                                   |
    (?P<RPAREN>\))                                   |
    (?P<COMMA>,)                                     |
    (?P<BANG>!)                                      |
    (?P<DEG>°)                                       |
    (?P<OTHER>.)
    """,
    re.VERBOSE,
)


def _preprocess_unicode(expr: str) -> str:
    text = expr.strip()
    text = (
        text.replace("×", "*")
        .replace("·", "*")
        .replace("⋅", "*")
        .replace("÷", "/")
        .replace("−", "-")
        .replace("–", "-")
        .replace("—", "-")
        .replace("²", "**2")
        .replace("³", "**3")
    )
    # Replace √(x) and √x with sqrt(...)
    text = re.sub(r"√\s*\(", "sqrt(", text)
    text = re.sub(
        r"√\s*([0-9]+(?:\.[0-9]+)?|[A-Za-z_][A-Za-z0-9_]*)", r"sqrt(\1)", text
    )
    # Greek constants (word-boundary safe)
    text = text.replace("π", " pi ").replace("τ", " tau ").replace("φ", " phi ")
    return text.strip()


def _tokenize(expr: str) -> list[tuple[str, str]]:
    tokens: list[tuple[str, str]] = []
    for match in TOKEN_SPEC.finditer(expr):
        kind = match.lastgroup
        if kind is None:
            continue
        val = match.group()
        if kind == "OTHER":
            raise CalcError(f"Unexpected character '{val}'", "syntax")
        if kind in ("HEX", "BIN", "OCT"):
            tokens.append(("NUM", val))
        elif kind == "OP" and val == "^":
            tokens.append(("OP", "**"))
        else:
            tokens.append((kind, val))
    return tokens


def _check_incomplete(tokens: list[tuple[str, str]]) -> None:
    if not tokens:
        raise CalcError("Empty expression", "incomplete")
    depth = 0
    for idx, (kind, val) in enumerate(tokens):
        if kind == "LPAREN":
            depth += 1
            if idx + 1 < len(tokens) and tokens[idx + 1][0] == "RPAREN":
                raise CalcError("Empty parentheses", "incomplete")
        elif kind == "RPAREN":
            depth -= 1
            if depth < 0:
                raise CalcError("Unmatched ')'", "syntax")
    if depth > 0:
        raise CalcError("Unclosed '('", "incomplete")
    last_kind, last_val = tokens[-1]
    if last_kind == "COMMA":
        raise CalcError("Trailing comma", "incomplete")
    if last_kind == "OP" and last_val != "%":
        raise CalcError("Incomplete expression", "incomplete")
    if last_kind == "IDENT" and last_val.lower() == "of":
        raise CalcError("Incomplete expression", "incomplete")


def _convert_postfix_deg_words(
    tokens: list[tuple[str, str]],
) -> list[tuple[str, str]]:
    """Turn `30 deg` or `(45+45) deg` into postfix DEG tokens.

    Leaves `deg(x)` function calls alone.
    """
    out: list[tuple[str, str]] = []
    for idx, (kind, val) in enumerate(tokens):
        if (
            kind == "IDENT"
            and val.lower() in ("deg", "degrees")
            and out
            and out[-1][0] in ("NUM", "RPAREN")
            and (idx + 1 >= len(tokens) or tokens[idx + 1][0] != "LPAREN")
        ):
            out.append(("DEG", "°"))
        else:
            out.append((kind, val))
    return out


def _insert_implicit_mul(
    tokens: list[tuple[str, str]], constants: set[str]
) -> list[tuple[str, str]]:
    out: list[tuple[str, str]] = []
    for idx, tok in enumerate(tokens):
        if out:
            pk, pv = out[-1]
            ck, cv = tok
            cv_lower = cv.lower() if ck == "IDENT" else ""
            pv_lower = pv.lower() if pk == "IDENT" else ""
            need_mul = False
            if pk == "NUM":
                if ck == "LPAREN" or ck == "IDENT" and cv_lower != "of":
                    need_mul = True
            elif (
                pk in ("RPAREN", "BANG", "DEG")
                or pk == "IDENT" and pv_lower in constants
            ) and (
                ck in ("NUM", "LPAREN")
                or ck == "IDENT" and cv_lower != "of"
            ):
                need_mul = True
            if need_mul:
                out.append(("OP", "*"))
        out.append(tok)
    return out


def _pop_primary(
    out: list[tuple[str, str]], func_names: set[str]
) -> list[tuple[str, str]]:
    """Pop the immediately preceding primary expression from `out`."""
    if not out:
        raise CalcError("Missing operand", "syntax")
    kind, _ = out[-1]
    if kind in ("NUM", "IDENT"):
        return [out.pop()]
    if kind == "RPAREN":
        depth = 0
        start = len(out) - 1
        while start >= 0:
            tk = out[start][0]
            if tk == "RPAREN":
                depth += 1
            elif tk == "LPAREN":
                depth -= 1
                if depth == 0:
                    break
            start -= 1
        if depth != 0:
            raise CalcError("Unmatched parentheses", "syntax")
        # Include leading function name if this is a call like sqrt(9)!
        if (
            start > 0
            and out[start - 1][0] == "IDENT"
            and out[start - 1][1].lower() in func_names
        ):
            start -= 1
        segment = out[start:]
        del out[start:]
        return segment
    raise CalcError("Invalid operand", "syntax")


def _pop_additive_base(out: list[tuple[str, str]]) -> list[tuple[str, str]]:
    """Pop the additive LHS expression before `+`/`-` up to enclosing `(` or `,`."""
    depth = 0
    start = len(out)
    for idx in range(len(out) - 1, -1, -1):
        tk = out[idx][0]
        if tk == "RPAREN":
            depth += 1
        elif tk == "LPAREN":
            if depth == 0:
                start = idx + 1
                break
            depth -= 1
        elif tk == "COMMA" and depth == 0:
            start = idx + 1
            break
        start = idx
    segment = out[start:]
    del out[start:]
    return segment


def _transform_postfix_and_percent(
    tokens: list[tuple[str, str]], func_names: set[str]
) -> str:
    """Rewrite `!`, `°`, and `%` (natural percentages vs modulo) into Python expr."""
    out: list[tuple[str, str]] = []
    # Track indices in `out` where a standalone percentage expression ends,
    # so `50% + 25%` adds 0.5 + 0.25 instead of compounding 0.5 * 1.25.
    pct_end_positions: set[int] = set()

    i = 0
    n = len(tokens)
    while i < n:
        kind, val = tokens[i]
        if kind == "BANG":
            primary = _pop_primary(out, func_names)
            out.append(("IDENT", "factorial"))
            out.append(("LPAREN", "("))
            out.extend(primary)
            out.append(("RPAREN", ")"))
            i += 1
            continue

        if kind == "DEG":
            primary = _pop_primary(out, func_names)
            out.append(("LPAREN", "("))
            out.extend(primary)
            out.append(("OP", "*"))
            out.append(("IDENT", "pi"))
            out.append(("OP", "/"))
            out.append(("NUM", "180"))
            out.append(("RPAREN", ")"))
            i += 1
            continue

        if kind == "OP" and val == "%":
            next_tok = tokens[i + 1] if i + 1 < n else None
            # Case 1: `<pct>% of <expr>`
            if (
                next_tok is not None
                and next_tok[0] == "IDENT"
                and next_tok[1].lower() == "of"
            ):
                primary = _pop_primary(out, func_names)
                out.append(("LPAREN", "("))
                out.append(("LPAREN", "("))
                out.extend(primary)
                out.append(("OP", "/"))
                out.append(("NUM", "100"))
                out.append(("RPAREN", ")"))
                out.append(("RPAREN", ")"))
                out.append(("OP", "*"))
                i += 2  # consume `%` and `of`
                continue

            # Case 2: binary modulo `a % b` when followed by primary atom
            if next_tok is not None and next_tok[0] in ("NUM", "IDENT", "LPAREN"):
                out.append((kind, val))
                i += 1
                continue

            # Case 3: postfix percentage (`200 + 15%`, `200 - 15%`, `50%`, `100 * 20%`)
            primary = _pop_primary(out, func_names)
            if (
                len(out) >= 2
                and out[-1][0] == "OP"
                and out[-1][1] in ("+", "-")
                and out[-2][0] in ("NUM", "IDENT", "RPAREN")
                and (len(out) - 2) not in pct_end_positions
            ):
                sign_op = out.pop()
                base = _pop_additive_base(out)
                if base:
                    out.append(("LPAREN", "("))
                    out.extend(base)
                    out.append(("OP", "*"))
                    out.append(("LPAREN", "("))
                    out.append(("NUM", "1"))
                    out.append(sign_op)
                    out.append(("LPAREN", "("))
                    out.extend(primary)
                    out.append(("OP", "/"))
                    out.append(("NUM", "100"))
                    out.append(("RPAREN", ")"))
                    out.append(("RPAREN", ")"))
                    out.append(("RPAREN", ")"))
                    i += 1
                    continue
                out.append(sign_op)

            out.append(("LPAREN", "("))
            out.extend(primary)
            out.append(("OP", "/"))
            out.append(("NUM", "100"))
            out.append(("RPAREN", ")"))
            pct_end_positions.add(len(out) - 1)
            i += 1
            continue

        out.append((kind, val))
        i += 1

    return " ".join(tok[1] for tok in out)


# ── SAFE AST EVALUATOR ──────────────────────────────────────────────────────


def _safe_power(base, exp):
    if isinstance(base, bool) or isinstance(exp, bool):
        raise CalcError("Invalid exponent operand", "math")
    if base == 0 and exp < 0:
        raise CalcError("Division by zero", "math")
    if base < 0 and isinstance(exp, float) and not exp.is_integer():
        raise CalcError("Complex result not supported", "math")
    abs_base = abs(base)
    if abs_base > 1 and exp > 0:
        try:
            est = float(exp) * math.log10(float(abs_base))
        except (OverflowError, ValueError):
            raise CalcError("Exponent result too large", "math") from None
        if est > MAX_EXP_LOG10:
            raise CalcError("Exponent result too large", "math")
    if 0 < abs_base < 1 and exp < 0:
        try:
            est = float(-exp) * math.log10(1.0 / float(abs_base))
        except (OverflowError, ValueError):
            raise CalcError("Exponent result too large", "math") from None
        if est > MAX_EXP_LOG10:
            raise CalcError("Exponent result too large", "math")
    try:
        res = base**exp
    except (OverflowError, ZeroDivisionError, ValueError) as exc:
        raise CalcError(str(exc), "math") from None
    if isinstance(res, complex):
        raise CalcError("Complex result not supported", "math")
    return res


def _eval_ast(node: ast.AST, constants: dict[str, float], depth: int = 0):
    if depth > MAX_AST_DEPTH:
        raise CalcError("Expression nested too deeply", "syntax")

    if isinstance(node, ast.Expression):
        return _eval_ast(node.body, constants, depth + 1)

    if isinstance(node, ast.Constant):
        if isinstance(node.value, bool) or not isinstance(node.value, (int, float)):
            raise CalcError("Unsupported literal", "syntax")
        return node.value

    if isinstance(node, ast.Name):
        key = node.id.lower()
        if key in constants:
            return constants[key]
        raise CalcError(f"Unknown identifier '{node.id}'", "syntax")

    if isinstance(node, ast.UnaryOp):
        val = _eval_ast(node.operand, constants, depth + 1)
        if isinstance(node.op, ast.UAdd):
            return +val
        if isinstance(node.op, ast.USub):
            return -val
        if isinstance(node.op, ast.Invert):
            return ~_require_int(val, "~")
        raise CalcError("Unsupported unary operator", "syntax")

    if isinstance(node, ast.BinOp):
        left = _eval_ast(node.left, constants, depth + 1)
        right = _eval_ast(node.right, constants, depth + 1)
        op = node.op
        if isinstance(op, ast.Add):
            return left + right
        if isinstance(op, ast.Sub):
            return left - right
        if isinstance(op, ast.Mult):
            return left * right
        if isinstance(op, ast.Div):
            if right == 0:
                raise CalcError("Division by zero", "math")
            return left / right
        if isinstance(op, ast.FloorDiv):
            if right == 0:
                raise CalcError("Division by zero", "math")
            return left // right
        if isinstance(op, ast.Mod):
            if right == 0:
                raise CalcError("Division by zero", "math")
            return left % right
        if isinstance(op, ast.Pow):
            return _safe_power(left, right)
        if isinstance(op, ast.BitAnd):
            return _require_int(left, "&") & _require_int(right, "&")
        if isinstance(op, ast.BitOr):
            return _require_int(left, "|") | _require_int(right, "|")
        if isinstance(op, ast.LShift):
            li = _require_int(left, "<<")
            ri = _require_int(right, "<<")
            if ri < 0 or ri > MAX_SHIFT:
                raise CalcError(f"Shift count out of range (0..{MAX_SHIFT})", "math")
            return li << ri
        if isinstance(op, ast.RShift):
            li = _require_int(left, ">>")
            ri = _require_int(right, ">>")
            if ri < 0 or ri > MAX_SHIFT:
                raise CalcError(f"Shift count out of range (0..{MAX_SHIFT})", "math")
            return li >> ri
        raise CalcError("Unsupported binary operator", "syntax")

    if isinstance(node, ast.Call):
        if not isinstance(node.func, ast.Name):
            raise CalcError("Only direct function calls are allowed", "syntax")
        if node.keywords:
            raise CalcError("Keyword arguments are not supported", "syntax")
        fname = node.func.id.lower()
        func = MATH_FUNCTIONS.get(fname)
        if func is None:
            raise CalcError(f"Unknown function '{node.func.id}'", "syntax")
        args = [_eval_ast(arg, constants, depth + 1) for arg in node.args]
        try:
            return func(*args)
        except CalcError:
            raise
        except TypeError:
            raise CalcError(
                f"Wrong number of arguments for {fname}()", "math"
            ) from None
        except (ValueError, OverflowError, ZeroDivisionError) as exc:
            raise CalcError(str(exc), "math") from None

    raise CalcError("Unsupported expression syntax", "syntax")


def evaluate_math(expr: str, ans: float | None = None):
    """Safely evaluate a math expression using Python's AST."""
    if not expr or not expr.strip():
        raise CalcError("Empty expression", "incomplete")
    if len(expr) > MAX_EXPR_LENGTH:
        raise CalcError("Expression is too long", "syntax")

    constants = dict(MATH_CONSTANTS)
    if ans is not None and math.isfinite(ans):
        constants["ans"] = ans

    cleaned = _preprocess_unicode(expr)
    tokens = _tokenize(cleaned)
    _check_incomplete(tokens)
    tokens = _convert_postfix_deg_words(tokens)
    tokens = _insert_implicit_mul(tokens, set(constants.keys()))
    compiled = _transform_postfix_and_percent(tokens, set(MATH_FUNCTIONS.keys()))

    try:
        tree = ast.parse(compiled, mode="eval")
    except SyntaxError:
        raise CalcError("Invalid expression syntax", "syntax") from None

    result = _eval_ast(tree, constants)
    if isinstance(result, float):
        if not math.isfinite(result):
            raise CalcError("Result is not finite", "math")
        if result == 0.0:
            result = 0.0  # eliminate -0.0
    return result


# ── NUMBER FORMATTING ───────────────────────────────────────────────────────


def format_number(value: float, sig_figs: int = 12) -> str:
    """Format a number cleanly without floating-point representation noise."""
    if isinstance(value, bool):
        raise CalcError("Invalid numeric result", "math")
    if isinstance(value, int):
        if abs(value) < 10**24:
            return str(value)
        return _format_sci(float(value), 6)

    if not math.isfinite(value):
        raise CalcError("Result is not finite", "math")
    if value == 0.0:
        return "0"

    # Snap near-integers from tiny float drift (e.g. 2.9999999999999996 -> 3)
    if abs(value) < 1e12:
        nearest = round(value)
        if nearest != 0 and abs(value - nearest) <= 1e-12 * abs(nearest):
            return str(int(nearest))

    abs_v = abs(value)
    if abs_v >= 1e12 or abs_v < 1e-6:
        return _format_sci(value, min(sig_figs, 10))

    # Fixed decimal without scientific notation, trimmed via Decimal
    formatted = f"{value:.{sig_figs}g}"
    if "e" in formatted or "E" in formatted:
        dec = Decimal(formatted).normalize()
        text = format(dec, "f")
        if "." in text:
            text = text.rstrip("0").rstrip(".")
        return "0" if text in ("-0", "") else text
    return "0" if formatted == "-0" else formatted


def _format_sci(value: float, sig_figs: int = 8) -> str:
    raw = f"{value:.{sig_figs - 1}e}"
    mantissa, exp_part = raw.split("e")
    if "." in mantissa:
        mantissa = mantissa.rstrip("0").rstrip(".")
    exp_num = int(exp_part)
    return f"{mantissa}e{exp_num}"


def format_unit_number(value: float) -> str:
    """Format unit conversion values concisely (up to 6 significant digits)."""
    return format_number(value, sig_figs=6)


def integer_bases(value: float) -> dict[str, str] | None:
    """Return hex/bin/oct representations for safe non-negative integers."""
    if isinstance(value, float):
        if not value.is_integer():
            return None
        ival = int(value)
    elif isinstance(value, int) and not isinstance(value, bool):
        ival = value
    else:
        return None
    if ival < 0 or ival > 0xFFFFFFFF:
        return None
    bases = {"hex": hex(ival), "oct": oct(ival)}
    if ival <= 0xFFFF:
        bases["bin"] = bin(ival)
    return bases


def to_json_number(value: float) -> int | float | None:
    """Convert to a JSON-safe number (returns None if too large for IEEE-754)."""
    if isinstance(value, int):
        if abs(value) <= (1 << 53) - 1:
            return value
        try:
            fval = float(value)
            return fval if math.isfinite(fval) else None
        except OverflowError:
            return None
    if isinstance(value, float) and math.isfinite(value):
        if value.is_integer() and abs(value) <= (1 << 53) - 1:
            return int(value)
        return value
    return None


# ── UNIT CONVERSIONS ────────────────────────────────────────────────────────

# Linear units: canonical_unit -> (category, display_symbol, factor_to_base)
UNIT_DEFS: dict[str, tuple[str, str, float]] = {
    # Length (base: meter)
    "nm": ("length", "nm", 1e-9),
    "um": ("length", "µm", 1e-6),
    "mm": ("length", "mm", 1e-3),
    "cm": ("length", "cm", 1e-2),
    "dm": ("length", "dm", 1e-1),
    "m": ("length", "m", 1.0),
    "km": ("length", "km", 1000.0),
    "in": ("length", "in", 0.0254),
    "ft": ("length", "ft", 0.3048),
    "yd": ("length", "yd", 0.9144),
    "mi": ("length", "mi", 1609.344),
    "nmi": ("length", "nmi", 1852.0),
    "au": ("length", "AU", 149_597_870_700.0),
    "ly": ("length", "ly", 9_460_730_472_580_800.0),
    # Mass (base: kilogram)
    "ug": ("mass", "µg", 1e-9),
    "mg": ("mass", "mg", 1e-6),
    "g": ("mass", "g", 1e-3),
    "kg": ("mass", "kg", 1.0),
    "t": ("mass", "t", 1000.0),
    "oz": ("mass", "oz", 0.028349523125),
    "lb": ("mass", "lb", 0.45359237),
    "st": ("mass", "st", 6.35029318),
    "uston": ("mass", "ton", 907.18474),
    # Data (base: byte)
    "bit": ("data", "bit", 0.125),
    "kbit": ("data", "kbit", 125.0),
    "mbit": ("data", "Mbit", 125_000.0),
    "gbit": ("data", "Gbit", 125_000_000.0),
    "tbit": ("data", "Tbit", 125_000_000_000.0),
    "byte": ("data", "B", 1.0),
    "kb": ("data", "KB", 1e3),
    "mb": ("data", "MB", 1e6),
    "gb": ("data", "GB", 1e9),
    "tb": ("data", "TB", 1e12),
    "pb": ("data", "PB", 1e15),
    "kib": ("data", "KiB", float(1024**1)),
    "mib": ("data", "MiB", float(1024**2)),
    "gib": ("data", "GiB", float(1024**3)),
    "tib": ("data", "TiB", float(1024**4)),
    "pib": ("data", "PiB", float(1024**5)),
    # Time (base: second)
    "ns": ("time", "ns", 1e-9),
    "us": ("time", "µs", 1e-6),
    "ms": ("time", "ms", 1e-3),
    "s": ("time", "s", 1.0),
    "min": ("time", "min", 60.0),
    "h": ("time", "h", 3600.0),
    "d": ("time", "d", 86400.0),
    "wk": ("time", "wk", 604800.0),
    "mo": ("time", "mo", 2_629_746.0),
    "yr": ("time", "yr", 31_536_000.0),  # 365 days
    # Speed (base: m/s)
    "m/s": ("speed", "m/s", 1.0),
    "km/h": ("speed", "km/h", 1.0 / 3.6),
    "mph": ("speed", "mph", 0.44704),
    "ft/s": ("speed", "ft/s", 0.3048),
    "kn": ("speed", "kn", 1852.0 / 3600.0),
    "mach": ("speed", "Mach", 343.0),
    # Volume (base: liter)
    "ml": ("volume", "mL", 1e-3),
    "cl": ("volume", "cL", 1e-2),
    "dl": ("volume", "dL", 1e-1),
    "l": ("volume", "L", 1.0),
    "m3": ("volume", "m³", 1000.0),
    "tsp": ("volume", "tsp", 0.00492892159375),
    "tbsp": ("volume", "tbsp", 0.01478676478125),
    "floz": ("volume", "fl oz", 0.0295735295625),
    "cup": ("volume", "cup", 0.2365882365),
    "pt": ("volume", "pt", 0.473176473),
    "qt": ("volume", "qt", 0.946352946),
    "gal": ("volume", "gal", 3.785411784),
    "impgal": ("volume", "imp gal", 4.54609),
    # Area (base: square meter)
    "mm2": ("area", "mm²", 1e-6),
    "cm2": ("area", "cm²", 1e-4),
    "m2": ("area", "m²", 1.0),
    "km2": ("area", "km²", 1e6),
    "in2": ("area", "in²", 0.00064516),
    "ft2": ("area", "ft²", 0.09290304),
    "yd2": ("area", "yd²", 0.83612736),
    "acre": ("area", "acre", 4046.8564224),
    "ha": ("area", "ha", 10000.0),
    "mi2": ("area", "mi²", 2_589_988.110336),
    # Angle (base: radian)
    "rad": ("angle", "rad", 1.0),
    "deg": ("angle", "°", math.pi / 180.0),
    "grad": ("angle", "grad", math.pi / 200.0),
    "turn": ("angle", "turn", 2.0 * math.pi),
    # Energy (base: joule)
    "j": ("energy", "J", 1.0),
    "kj": ("energy", "kJ", 1000.0),
    "cal": ("energy", "cal", 4.184),
    "kcal": ("energy", "kcal", 4184.0),
    "wh": ("energy", "Wh", 3600.0),
    "kwh": ("energy", "kWh", 3_600_000.0),
    "btu": ("energy", "BTU", 1055.05585262),
    # Power (base: watt)
    "w": ("power", "W", 1.0),
    "kw": ("power", "kW", 1000.0),
    "mw": ("power", "MW", 1_000_000.0),
    "hp": ("power", "hp", 745.69987158227),
    # Pressure (base: pascal)
    "pa": ("pressure", "Pa", 1.0),
    "kpa": ("pressure", "kPa", 1000.0),
    "mpa": ("pressure", "MPa", 1_000_000.0),
    "bar": ("pressure", "bar", 100_000.0),
    "mbar": ("pressure", "mbar", 100.0),
    "psi": ("pressure", "psi", 6894.757293168),
    "atm": ("pressure", "atm", 101_325.0),
    "mmhg": ("pressure", "mmHg", 133.322387415),
}

UNIT_ALIASES: dict[str, str] = {
    # Length
    "nanometer": "nm", "nanometers": "nm", "nanometre": "nm", "nanometres": "nm",
    "µm": "um", "micrometer": "um", "micrometers": "um", "micron": "um",
    "microns": "um",
    "millimeter": "mm", "millimeters": "mm", "millimetre": "mm", "millimetres": "mm",
    "centimeter": "cm", "centimeters": "cm", "centimetre": "cm", "centimetres": "cm",
    "decimeter": "dm", "decimeters": "dm",
    "meter": "m", "meters": "m", "metre": "m", "metres": "m",
    "kilometer": "km", "kilometers": "km", "kilometre": "km",
    "kilometres": "km", "kms": "km",
    "inch": "in", "inches": "in",
    "foot": "ft", "feet": "ft",
    "yard": "yd", "yards": "yd", "yds": "yd",
    "mile": "mi", "miles": "mi",
    "nmile": "nmi", "nmiles": "nmi", "nautical mile": "nmi", "nautical miles": "nmi",
    "lightyear": "ly", "lightyears": "ly", "light year": "ly", "light years": "ly",
    # Mass
    "µg": "ug", "mcg": "ug", "microgram": "ug", "micrograms": "ug",
    "milligram": "mg", "milligrams": "mg",
    "gram": "g", "grams": "g",
    "kilogram": "kg", "kilograms": "kg", "kgs": "kg", "kilo": "kg", "kilos": "kg",
    "tonne": "t", "tonnes": "t", "metric ton": "t", "metric tons": "t", "mt": "t",
    "ounce": "oz", "ounces": "oz",
    "lbs": "lb", "pound": "lb", "pounds": "lb",
    "stone": "st", "stones": "st",
    "ton": "uston", "tons": "uston", "short ton": "uston", "short tons": "uston",
    # Data
    "bits": "bit", "kbits": "kbit", "mbits": "mbit", "gbits": "gbit", "tbits": "tbit",
    "b": "byte", "bytes": "byte",
    "kilobyte": "kb", "kilobytes": "kb",
    "megabyte": "mb", "megabytes": "mb",
    "gigabyte": "gb", "gigabytes": "gb",
    "terabyte": "tb", "terabytes": "tb",
    "petabyte": "pb", "petabytes": "pb",
    "kibibyte": "kib", "kibibytes": "kib",
    "mebibyte": "mib", "mebibytes": "mib",
    "gibibyte": "gib", "gibibytes": "gib",
    "tebibyte": "tib", "tebibytes": "tib",
    "pebibyte": "pib", "pebibytes": "pib",
    # Time
    "nanosecond": "ns", "nanoseconds": "ns",
    "µs": "us", "microsecond": "us", "microseconds": "us",
    "millisecond": "ms", "milliseconds": "ms",
    "sec": "s", "secs": "s", "second": "s", "seconds": "s",
    "mins": "min", "minute": "min", "minutes": "min",
    "hr": "h", "hrs": "h", "hour": "h", "hours": "h",
    "day": "d", "days": "d",
    "week": "wk", "weeks": "wk", "wks": "wk",
    "month": "mo", "months": "mo",
    "year": "yr", "years": "yr", "yrs": "yr",
    # Speed
    "mps": "m/s", "meters/s": "m/s", "meters per second": "m/s",
    "kph": "km/h", "kmh": "km/h", "kmph": "km/h",
    "mi/h": "mph", "miles per hour": "mph",
    "fps": "ft/s",
    "kt": "kn", "kts": "kn", "knot": "kn", "knots": "kn",
    # Volume
    "milliliter": "ml", "milliliters": "ml", "millilitre": "ml",
    "millilitres": "ml", "cc": "ml",
    "centiliter": "cl", "centiliters": "cl",
    "deciliter": "dl", "deciliters": "dl",
    "liter": "l", "liters": "l", "litre": "l", "litres": "l",
    "m^3": "m3", "m³": "m3", "cbm": "m3",
    "teaspoon": "tsp", "teaspoons": "tsp",
    "tablespoon": "tbsp", "tablespoons": "tbsp",
    "fl oz": "floz", "fl. oz": "floz", "fluid ounce": "floz", "fluid ounces": "floz",
    "cups": "cup",
    "pint": "pt", "pints": "pt",
    "quart": "qt", "quarts": "qt",
    "gallon": "gal", "gallons": "gal",
    "ukgal": "impgal", "imperial gallon": "impgal",
    # Area
    "mm^2": "mm2", "mm²": "mm2",
    "cm^2": "cm2", "cm²": "cm2",
    "m^2": "m2", "m²": "m2", "sqm": "m2", "sq m": "m2",
    "km^2": "km2", "km²": "km2", "sq km": "km2",
    "in^2": "in2", "in²": "in2", "sq in": "in2",
    "ft^2": "ft2", "ft²": "ft2", "sqft": "ft2", "sq ft": "ft2",
    "yd^2": "yd2", "yd²": "yd2", "sq yd": "yd2",
    "acres": "acre",
    "hectare": "ha", "hectares": "ha",
    "mi^2": "mi2", "mi²": "mi2", "sq mi": "mi2",
    # Angle
    "radian": "rad", "radians": "rad",
    "°": "deg", "degree": "deg", "degrees": "deg",
    "gon": "grad", "gradian": "grad", "gradians": "grad",
    "rev": "turn", "turns": "turn", "revolution": "turn",
    # Energy / Power / Pressure
    "joule": "j", "joules": "j",
    "kilojoule": "kj", "kilojoules": "kj",
    "calorie": "cal", "calories": "cal",
    "kilocalorie": "kcal", "kilocalories": "kcal",
    "watt": "w", "watts": "w",
    "kilowatt": "kw", "kilowatts": "kw",
    "megawatt": "mw", "megawatts": "mw",
    "horsepower": "hp",
    "pascal": "pa", "pascals": "pa",
    "torr": "mmhg",
}

TEMP_ALIASES: dict[str, str] = {
    "c": "C", "°c": "C", "celsius": "C", "centigrade": "C", "degc": "C",
    "f": "F", "°f": "F", "fahrenheit": "F", "degf": "F",
    "k": "K", "kelvin": "K",
}

TEMP_SYMBOLS: dict[str, str] = {"C": "°C", "F": "°F", "K": "K"}

BASE_TARGETS: dict[str, tuple[str, int]] = {
    "hex": ("hex", 16),
    "hexadecimal": ("hex", 16),
    "bin": ("bin", 2),
    "binary": ("bin", 2),
    "oct": ("oct", 8),
    "octal": ("oct", 8),
    "dec": ("dec", 10),
    "decimal": ("dec", 10),
}


def resolve_unit(raw: str) -> tuple[str, str, str, float | None] | None:
    """Resolve a unit string to `(category, canonical_key, display_sym, factor)`."""
    key = re.sub(r"\s+", " ", raw.strip().lower())
    if key in TEMP_ALIASES:
        canon = TEMP_ALIASES[key]
        return ("temperature", canon, TEMP_SYMBOLS[canon], None)
    canon = UNIT_ALIASES.get(key, key)
    entry = UNIT_DEFS.get(canon)
    if entry is not None:
        cat, sym, factor = entry
        return (cat, canon, sym, factor)
    return None


def _convert_temperature(value: float, src: str, dst: str) -> float:
    if src == dst:
        return value
    if src == "C":
        celsius = value
    elif src == "F":
        celsius = (value - 32.0) * 5.0 / 9.0
    elif src == "K":
        celsius = value - 273.15
    else:
        raise CalcError(f"Unknown temperature unit '{src}'", "unit_mismatch")

    if dst == "C":
        return celsius
    if dst == "F":
        return celsius * 9.0 / 5.0 + 32.0
    if dst == "K":
        return celsius + 273.15
    raise CalcError(f"Unknown temperature unit '{dst}'", "unit_mismatch")


# ── FIAT & CRYPTO DEFINITIONS ───────────────────────────────────────────────

FIAT_CODES: set[str] = {
    "AED", "AFN", "ALL", "AMD", "ANG", "AOA", "ARS", "AUD",
    "AWG", "AZN", "BAM", "BBD", "BDT", "BGN", "BHD", "BIF",
    "BMD", "BND", "BOB", "BRL", "BSD", "BTN", "BWP", "BYN",
    "BZD", "CAD", "CDF", "CHF", "CLF", "CLP", "CNH", "CNY",
    "COP", "CRC", "CUP", "CVE", "CZK", "DJF", "DKK", "DOP",
    "DZD", "EGP", "ERN", "ETB", "EUR", "FJD", "FKP", "FOK",
    "GBP", "GEL", "GGP", "GHS", "GIP", "GMD", "GNF", "GTQ",
    "GYD", "HKD", "HNL", "HRK", "HTG", "HUF", "IDR", "ILS",
    "IMP", "INR", "IQD", "IRR", "ISK", "JEP", "JMD", "JOD",
    "JPY", "KES", "KGS", "KHR", "KID", "KMF", "KRW", "KWD",
    "KYD", "KZT", "LAK", "LBP", "LKR", "LRD", "LSL", "LYD",
    "MAD", "MDL", "MGA", "MKD", "MMK", "MNT", "MOP", "MRU",
    "MUR", "MVR", "MWK", "MXN", "MYR", "MZN", "NAD", "NGN",
    "NIO", "NOK", "NPR", "NZD", "OMR", "PAB", "PEN", "PGK",
    "PHP", "PKR", "PLN", "PYG", "QAR", "RON", "RSD", "RUB",
    "RWF", "SAR", "SBD", "SCR", "SDG", "SEK", "SGD", "SHP",
    "SLE", "SLL", "SOS", "SRD", "SSP", "STN", "SYP", "SZL",
    "THB", "TJS", "TMT", "TND", "TOP", "TRY", "TTD", "TVD",
    "TWD", "TZS", "UAH", "UGX", "USD", "UYU", "UZS", "VES",
    "VND", "VUV", "WST", "XAF", "XCD", "XCG", "XDR", "XOF",
    "XPF", "YER", "ZAR", "ZMW", "ZWG", "ZWL",
}

FIAT_ALIASES: dict[str, str] = {
    "$": "USD", "us$": "USD", "usd$": "USD",
    "dollar": "USD", "dollars": "USD",
    "€": "EUR", "euro": "EUR", "euros": "EUR",
    "£": "GBP", "quid": "GBP", "sterling": "GBP",
    "¥": "JPY", "yen": "JPY",
    "₩": "KRW", "won": "KRW",
    "₹": "INR", "rupee": "INR", "rupees": "INR",
    "c$": "CAD", "cad$": "CAD",
    "a$": "AUD", "aud$": "AUD",
    "nz$": "NZD",
    "hk$": "HKD",
    "s$": "SGD",
    "r$": "BRL",
    "franc": "CHF", "francs": "CHF",
    "yuan": "CNY", "rmb": "CNY",
    "reais": "BRL", "real": "BRL",
    "peso": "MXN", "pesos": "MXN",
    "argentine peso": "ARS", "chilean peso": "CLP",
    "colombian peso": "COP", "philippine peso": "PHP",
    "zloty": "PLN",
    "shekel": "ILS", "shekels": "ILS",
    "rand": "ZAR",
    "baht": "THB",
    "lira": "TRY",
    "dirham": "MAD", "dirhams": "MAD", "dh": "MAD",
    "moroccan dirham": "MAD", "moroccan dirhams": "MAD",
    "uae dirham": "AED", "emirati dirham": "AED",
    "riyal": "SAR", "riyals": "SAR",
    "qatari riyal": "QAR", "omani rial": "OMR",
    "kuwaiti dinar": "KWD", "bahraini dinar": "BHD",
    "jordanian dinar": "JOD", "algerian dinar": "DZD",
    "tunisian dinar": "TND", "libyan dinar": "LYD",
    "iraqi dinar": "IQD",
    "egyptian pound": "EGP", "lebanese pound": "LBP",
    "syrian pound": "SYP",
    "taka": "BDT", "rufiyaa": "MVR", "kyat": "MMK",
    "forint": "HUF", "koruna": "CZK",
    "krona": "SEK", "kronor": "SEK",
    "norwegian krone": "NOK", "danish krone": "DKK",
    "ruble": "RUB", "rubles": "RUB", "rouble": "RUB",
    "hryvnia": "UAH", "tenge": "KZT", "dong": "VND",
    "naira": "NGN", "cedi": "GHS", "birr": "ETB",
    "dram": "AMD", "lari": "GEL", "manat": "AZN",
    "somoni": "TJS", "som": "KGS",
    "colon": "CRC", "quetzal": "GTQ", "lempira": "HNL",
    "cordoba": "NIO", "balboa": "PAB", "bolivar": "VES",
    "guarani": "PYG",
    "₺": "TRY", "₪": "ILS", "₦": "NGN",
    "₴": "UAH", "₸": "KZT", "₫": "VND", "₽": "RUB",
}

FIAT_SYMBOLS: dict[str, str] = {
    "USD": "$",
    "EUR": "€",
    "GBP": "£",
    "JPY": "¥",
    "CNY": "¥",
    "KRW": "₩",
    "INR": "₹",
    "CAD": "C$",
    "AUD": "A$",
    "NZD": "NZ$",
    "HKD": "HK$",
    "SGD": "S$",
    "BRL": "R$",
    "ILS": "₪",
    "TRY": "₺",
    "PLN": "zł",
    "THB": "฿",
    "PHP": "₱",
    "NGN": "₦",
    "VND": "₫",
    "UAH": "₴",
    "KZT": "₸",
    "RUB": "₽",
    "ZAR": "R",
    "MXN": "MX$",
    "TWD": "NT$",
}

ZERO_DECIMAL_FIAT: set[str] = {
    "BIF", "CLP", "DJF", "GNF", "HUF", "IDR", "ISK", "JPY", "KMF",
    "KRW", "PYG", "RWF", "UGX", "VND", "VUV", "XAF", "XOF", "XPF",
}

# Ticker (uppercase) -> CoinGecko ID
CRYPTO_TICKERS: dict[str, str] = {
    "BTC": "bitcoin",
    "ETH": "ethereum",
    "SOL": "solana",
    "USDT": "tether",
    "USDC": "usd-coin",
    "BNB": "binancecoin",
    "XRP": "ripple",
    "ADA": "cardano",
    "DOGE": "dogecoin",
    "DOT": "polkadot",
    "AVAX": "avalanche-2",
    "POL": "polygon-ecosystem-token",
    "MATIC": "polygon-ecosystem-token",
    "LTC": "litecoin",
    "BCH": "bitcoin-cash",
    "LINK": "chainlink",
    "UNI": "uniswap",
    "ATOM": "cosmos",
    "XLM": "stellar",
    "XMR": "monero",
    "TRX": "tron",
    "SUI": "sui",
    "APT": "aptos",
    "ARB": "arbitrum",
    "OP": "optimism",
    "NEAR": "near",
    "SHIB": "shiba-inu",
    "PEPE": "pepe",
    "TON": "the-open-network",
    "AAVE": "aave",
    "FIL": "filecoin",
    "ICP": "internet-computer",
    "HBAR": "hedera-hashgraph",
    "VET": "vechain",
    "ALGO": "algorand",
    "ETC": "ethereum-classic",
    "ZEC": "zcash",
    "DASH": "dash",
    "DAI": "dai",
}

CRYPTO_NAME_ALIASES: dict[str, str] = {
    "bitcoin": "BTC",
    "xbt": "BTC",
    "ethereum": "ETH",
    "ether": "ETH",
    "solana": "SOL",
    "tether": "USDT",
    "ripple": "XRP",
    "cardano": "ADA",
    "dogecoin": "DOGE",
    "polkadot": "DOT",
    "avalanche": "AVAX",
    "polygon": "POL",
    "litecoin": "LTC",
    "chainlink": "LINK",
    "uniswap": "UNI",
    "cosmos": "ATOM",
    "stellar": "XLM",
    "monero": "XMR",
    "tron": "TRX",
    "aptos": "APT",
    "arbitrum": "ARB",
    "optimism": "OP",
    "toncoin": "TON",
    "filecoin": "FIL",
    "algorand": "ALGO",
    "zcash": "ZEC",
    "vechain": "VET",
    "hedera": "HBAR",
}

# Symbols that can lead an amount like `$100` or `€50`
LEADING_CURRENCY_SYMBOLS = (
    "us$", "usd$", "cad$", "aud$", "nz$", "hk$", "c$", "a$", "s$",
    "r$", "$", "€", "£", "¥", "₩", "₹",
    "₺", "₪", "₦", "₴", "₸", "₫", "₽",
)


def resolve_fiat(raw: str) -> str | None:
    cleaned = raw.strip()
    if not cleaned:
        return None
    low = cleaned.lower()
    if low in FIAT_ALIASES:
        return FIAT_ALIASES[low]
    up = cleaned.upper()
    if up in FIAT_CODES:
        return up
    return None


def resolve_crypto(raw: str) -> tuple[str, str] | None:
    """Return `(TICKER, coingecko_id)` or None."""
    cleaned = raw.strip()
    if not cleaned:
        return None
    low = cleaned.lower()
    if low in CRYPTO_NAME_ALIASES:
        ticker = CRYPTO_NAME_ALIASES[low]
        return (ticker, CRYPTO_TICKERS[ticker])
    up = cleaned.upper()
    if up in CRYPTO_TICKERS:
        return (up, CRYPTO_TICKERS[up])
    return None


def resolve_money(raw: str) -> tuple[str, str, str | None] | None:
    """Resolve fiat or crypto -> `('fiat'|'crypto', CODE, cg_id_or_None)`."""
    fiat = resolve_fiat(raw)
    if fiat is not None:
        return ("fiat", fiat, None)
    crypto = resolve_crypto(raw)
    if crypto is not None:
        return ("crypto", crypto[0], crypto[1])
    return None


def format_fiat(amount: float, code: str) -> str:
    sign = "-" if amount < 0 else ""
    val = abs(amount)
    sym = FIAT_SYMBOLS.get(code)
    if val == 0:
        num_str = "0" if code in ZERO_DECIMAL_FIAT else "0.00"
    elif code in ZERO_DECIMAL_FIAT and val >= 1:
        num_str = f"{val:,.0f}"
    elif val >= 0.01:
        num_str = f"{val:,.2f}"
    elif val >= 1e-6:
        num_str = format_number(val, sig_figs=4)
    else:
        num_str = format_number(val, sig_figs=4)

    if sym:
        if sym in ("zł",):
            return f"{sign}{num_str} {sym}"
        return f"{sign}{sym}{num_str}"
    return f"{sign}{num_str} {code}"


def format_crypto(amount: float, ticker: str) -> str:
    sign = "-" if amount < 0 else ""
    val = abs(amount)
    if val == 0:
        num_str = "0"
    elif val >= 1000:
        num_str = f"{val:,.2f}"
    elif val >= 1:
        num_str = format_number(val, sig_figs=6)
    else:
        num_str = format_number(val, sig_figs=6)
    return f"{sign}{num_str} {ticker}"


def format_age(age_seconds: float) -> str:
    age = max(0, int(age_seconds))
    if age < 60:
        return "just now"
    if age < 3600:
        return f"{age // 60}m ago"
    if age < 86400:
        return f"{age // 3600}h ago"
    return f"{age // 86400}d ago"


# ── CACHE & HTTP HELPERS ────────────────────────────────────────────────────


def cache_dir() -> str:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
    return os.path.join(base, "yedotfileos")


def _read_cache(filename: str) -> dict | None:
    path = os.path.join(cache_dir(), filename)
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
        if isinstance(data, dict):
            return data
    except (OSError, ValueError):
        return None
    return None


def _write_cache(filename: str, payload: dict) -> None:
    directory = cache_dir()
    try:
        os.makedirs(directory, exist_ok=True)
        fd, tmp_path = tempfile.mkstemp(prefix=".calc-cache-", dir=directory)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as handle:
                json.dump(payload, handle)
                handle.write("\n")
            os.replace(tmp_path, os.path.join(directory, filename))
        except OSError:
            try:
                os.unlink(tmp_path)
            except OSError:
                pass
    except OSError:
        pass


def fetch_json(url: str, timeout: float = HTTP_TIMEOUT_SECONDS) -> dict:
    """Fetch JSON over HTTPS using stdlib urllib with a short timeout."""
    import urllib.error
    import urllib.request

    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": HTTP_USER_AGENT,
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8")
            data = json.loads(raw)
            if not isinstance(data, dict):
                raise CalcError("Unexpected API response", "offline")
            return data
    except (urllib.error.URLError, TimeoutError, OSError, ValueError) as exc:
        raise CalcError(
            "Offline — unable to fetch live exchange rates",
            "offline",
            hint=str(exc),
        ) from None


def _normalize_rate_table(doc: dict) -> tuple[dict[str, float], str]:
    """Parse a provider payload into EUR-based rates plus a date label."""
    if doc.get("result") not in (None, "success"):
        raise CalcError("Exchange rate provider returned an error", "offline")

    currency_api = False
    raw_rates = doc.get("rates")
    if not isinstance(raw_rates, dict):
        if isinstance(doc.get("usd"), dict):
            raw_rates = doc["usd"]
            currency_api = True
        else:
            raise CalcError("Empty exchange rate table", "offline")

    base = str(doc.get("base_code") or doc.get("base") or "USD").upper()
    if currency_api:
        base = "USD"

    rates: dict[str, float] = {}
    for key, value in raw_rates.items():
        code = str(key).upper()
        if currency_api and code != "EUR" and code not in FIAT_CODES:
            continue
        try:
            rate = float(value)
        except (TypeError, ValueError):
            continue
        if math.isfinite(rate) and rate > 0:
            rates[code] = rate
    if not rates:
        raise CalcError("Empty exchange rate table", "offline")

    rates.setdefault(base, 1.0)
    if base != "EUR":
        eur_factor = rates.get("EUR")
        if not eur_factor or eur_factor <= 0:
            raise CalcError("Exchange rate table has no EUR rate", "offline")
        rates = {code: rate / eur_factor for code, rate in rates.items()}
    rates["EUR"] = 1.0
    date = str(
        doc.get("date")
        or doc.get("time_last_update_utc")
        or ""
    )
    return rates, date


def _cached_fiat_table(
    cached: dict | None,
) -> tuple[dict[str, float], float, str, str]:
    if not cached or not isinstance(cached.get("rates"), dict):
        return {}, 0.0, "ECB", ""
    rates: dict[str, float] = {}
    for key, value in cached["rates"].items():
        try:
            rate = float(value)
        except (TypeError, ValueError):
            continue
        if math.isfinite(rate) and rate > 0:
            rates[str(key).upper()] = rate
    if rates:
        rates["EUR"] = 1.0
    try:
        fetched_at = float(cached.get("fetchedAt") or 0)
    except (TypeError, ValueError):
        fetched_at = 0.0
    source = str(cached.get("source") or "ECB")
    date = str(cached.get("date") or "")
    return rates, fetched_at, source, date


def _fiat_meta(
    source: str,
    cached: bool,
    stale: bool,
    age_seconds: int,
    date: str,
) -> dict:
    return {
        "source": source,
        "cached": cached,
        "stale": stale,
        "ageSeconds": age_seconds,
        "date": date,
    }


def _is_broad_source(source: str) -> bool:
    return "ExchangeRate-API" in source or "currency-api" in source


def get_fiat_rates(
    offline: bool = False,
    required: set[str] | None = None,
) -> tuple[dict[str, float], dict]:
    """Return `(eur_based_rates, meta)` using cache, ECB, then broad APIs."""
    req = {str(code).upper() for code in (required or set())}
    now = time.time()
    cached = _read_cache("calc-fiat-rates.json")
    cached_rates, fetched_at, cached_source, cached_date = _cached_fiat_table(
        cached
    )
    age = max(0.0, now - fetched_at)
    cache_fresh = bool(cached_rates) and age < FIAT_CACHE_TTL_SECONDS

    def cached_covered(rates: dict[str, float]) -> bool:
        return bool(rates) and (not req or req <= rates.keys())

    if cache_fresh and cached_covered(cached_rates):
        return cached_rates, _fiat_meta(
            cached_source, True, False, int(age), cached_date
        )
    if cache_fresh and _is_broad_source(cached_source):
        # Broad provider table is already loaded; missing codes are unknown.
        return cached_rates, _fiat_meta(
            cached_source, True, False, int(age), cached_date
        )

    if offline:
        if cached_covered(cached_rates):
            return cached_rates, _fiat_meta(
                cached_source, True, True, int(age), cached_date
            )
        raise CalcError("Offline — unable to fetch live exchange rates", "offline")

    last_err: CalcError | None = None
    rates: dict[str, float] = {}
    sources: list[str] = []
    date = cached_date
    broad_ok = False

    # Reuse a fresh ECB-only cache when only an extra currency is missing.
    if cache_fresh:
        rates.update(cached_rates)
        sources.append("ECB")
    else:
        for url in FRANKFURTER_URLS:
            try:
                parsed, parsed_date = _normalize_rate_table(fetch_json(url))
                rates = parsed
                date = parsed_date or date
                sources = ["ECB"]
                break
            except CalcError as exc:
                last_err = exc

    if not rates or not (req <= rates.keys()):
        for url in BROAD_FIAT_URLS:
            try:
                parsed, parsed_date = _normalize_rate_table(fetch_json(url))
                broad_rates = {
                    code: rate
                    for code, rate in parsed.items()
                    if code == "EUR" or code in FIAT_CODES
                }
                if not broad_rates:
                    raise CalcError("Empty exchange rate table", "offline")
                if rates:
                    for code, rate in broad_rates.items():
                        rates.setdefault(code, rate)
                else:
                    rates = broad_rates
                    date = parsed_date or date
                if "ExchangeRate-API" not in sources:
                    sources.append("ExchangeRate-API")
                if not date:
                    date = parsed_date
                last_err = None
                broad_ok = True
                break
            except CalcError as exc:
                last_err = exc

    if rates and (broad_ok or req <= rates.keys()):
        rates["EUR"] = 1.0
        source_label = " + ".join(sources) if sources else "ECB"
        payload = {
            "fetchedAt": now,
            "date": date,
            "source": source_label,
            "rates": rates,
        }
        _write_cache("calc-fiat-rates.json", payload)
        return rates, _fiat_meta(source_label, False, False, 0, date)

    if cached_covered(cached_rates):
        return cached_rates, _fiat_meta(
            cached_source, True, True, int(age), cached_date
        )
    raise last_err or CalcError(
        "Offline — unable to fetch live exchange rates", "offline"
    )


def get_crypto_prices(
    cg_ids: list[str], vs_currencies: list[str], offline: bool = False
) -> tuple[dict[str, dict[str, float]], dict]:
    """Return `(prices_by_id, meta)` using disk cache and CoinGecko simple price."""
    now = time.time()
    req_ids = sorted(set(cg_ids))
    req_vs = sorted(set([v.lower() for v in vs_currencies] + ["usd", "eur"]))

    cached = _read_cache("calc-crypto-rates.json") or {}
    cached_entries = (
        cached.get("entries") if isinstance(cached.get("entries"), dict) else {}
    )

    def _has_fresh(ids: list[str], vs_list: list[str], allow_stale: bool = False):
        out: dict[str, dict[str, float]] = {}
        oldest_age = 0.0
        stale_any = False
        for cid in ids:
            rec = cached_entries.get(cid)
            if not isinstance(rec, dict):
                return None
            prices = rec.get("prices")
            if not isinstance(prices, dict):
                return None
            if not all(v in prices for v in vs_list):
                return None
            age = max(0.0, now - float(rec.get("fetchedAt", 0)))
            if age >= CRYPTO_CACHE_TTL_SECONDS:
                if not allow_stale:
                    return None
                stale_any = True
            oldest_age = max(oldest_age, age)
            out[cid] = {
                k: float(v)
                for k, v in prices.items()
                if isinstance(v, (int, float))
            }
        return out, int(oldest_age), stale_any

    fresh = _has_fresh(req_ids, [v.lower() for v in vs_currencies], allow_stale=False)
    if fresh is not None:
        prices_map, age_sec, _ = fresh
        return prices_map, {
            "source": "CoinGecko",
            "cached": True,
            "stale": False,
            "ageSeconds": age_sec,
        }

    if not offline:
        import urllib.parse

        query = urllib.parse.urlencode(
            {
                "ids": ",".join(req_ids),
                "vs_currencies": ",".join(req_vs),
                "include_24hr_change": "true",
            }
        )
        url = f"{COINGECKO_SIMPLE_PRICE_URL}?{query}"
        try:
            doc = fetch_json(url)
            new_entries = dict(cached_entries)
            out: dict[str, dict[str, float]] = {}
            for cid in req_ids:
                row = doc.get(cid)
                if not isinstance(row, dict) or not row:
                    continue
                cleaned = {
                    str(k).lower(): float(v)
                    for k, v in row.items()
                    if isinstance(v, (int, float))
                }
                existing_prices = {}
                if isinstance(new_entries.get(cid), dict) and isinstance(
                    new_entries[cid].get("prices"), dict
                ):
                    existing_prices = dict(new_entries[cid]["prices"])
                existing_prices.update(cleaned)
                new_entries[cid] = {"fetchedAt": now, "prices": existing_prices}
                out[cid] = existing_prices
            if out:
                _write_cache("calc-crypto-rates.json", {"entries": new_entries})
                return out, {
                    "source": "CoinGecko",
                    "cached": False,
                    "stale": False,
                    "ageSeconds": 0,
                }
            raise CalcError("No market price data returned", "unknown_currency")
        except CalcError:
            stale = _has_fresh(
                req_ids, [v.lower() for v in vs_currencies], allow_stale=True
            )
            if stale is not None:
                prices_map, age_sec, _ = stale
                return prices_map, {
                    "source": "CoinGecko",
                    "cached": True,
                    "stale": True,
                    "ageSeconds": age_sec,
                }
            raise

    stale = _has_fresh(req_ids, [v.lower() for v in vs_currencies], allow_stale=True)
    if stale is not None:
        prices_map, age_sec, _ = stale
        return prices_map, {
            "source": "CoinGecko",
            "cached": True,
            "stale": True,
            "ageSeconds": age_sec,
        }
    raise CalcError("Offline — unable to fetch live crypto prices", "offline")


# ── QUERY PARSING & ROUTING ─────────────────────────────────────────────────


def _parse_amount(text: str, ans: float | None = None) -> float:
    cleaned = text.strip()
    # Allow thousands commas in standalone numbers like `1,250.50`
    if re.fullmatch(r"[+-]?\d{1,3}(?:,\d{3})+(?:\.\d+)?", cleaned):
        cleaned = cleaned.replace(",", "")
    val = evaluate_math(cleaned, ans=ans)
    return float(val)


def _split_leading_currency(expr: str) -> tuple[str, str] | None:
    """Detect leading currency symbol like `$100` or `€ 50.5`."""
    low = expr.strip().lower()
    raw = expr.strip()
    for sym in LEADING_CURRENCY_SYMBOLS:
        if low.startswith(sym):
            rest = raw[len(sym):].strip()
            if rest and re.match(r"^[+-]?[\d.(]", rest):
                return (sym, rest)
    return None


def _split_conversion(raw: str) -> tuple[str, str] | None:
    """Split `<lhs> (to|in|as|->|→) <rhs>` cleanly."""
    # Prefer unambiguous separators first (`to`, `->`, `→`, `as`)
    for pattern in (
        r"\s*(?:->|→)\s*",
        r"\s+(?:to|as)\s+",
    ):
        parts = re.split(pattern, raw, maxsplit=1, flags=re.IGNORECASE)
        if len(parts) == 2 and parts[0].strip() and parts[1].strip():
            return parts[0].strip(), parts[1].strip()
    # For `in`, split on the last ` in ` so `10 in in cm` works cleanly
    matches = list(re.finditer(r"\s+in\s+", raw, flags=re.IGNORECASE))
    if matches:
        m = matches[-1]
        lhs = raw[: m.start()].strip()
        rhs = raw[m.end() :].strip()
        if lhs and rhs:
            return lhs, rhs
    return None


def _split_amount_and_token(lhs: str) -> tuple[str, str] | None:
    """Split `100 usd`, `$100`, `2.5 gb`, `100°F`, `pi rad`, `(10+5) km`.

    Returns `(amount_expr, token)`.
    """
    text = lhs.strip()
    # Leading currency symbol: `$100`, `€50.5`, `US$20`
    lead = _split_leading_currency(text)
    if lead is not None:
        sym, rest = lead
        return rest, sym

    amt_part = ""
    tok_part = ""

    # 1. Known two-word unit suffix (e.g. `100 fl oz`, `50 sq ft`, `2 metric tons`)
    m2 = re.match(
        r"^(.+?)\s+([a-zA-Z°µ][a-zA-Z0-9°µ/^²³._-]*\s+[a-zA-Z]+)$",
        text,
    )
    if m2 and resolve_unit(m2.group(2)) is not None:
        amt_part, tok_part = m2.group(1).strip(), m2.group(2).strip()
    else:
        # 2. Space-separated trailing token (e.g. `pi rad`, `100 usd`, `10 + 5 km`)
        m1 = re.match(
            r"^(.+?)\s+([a-zA-Z°µ$€£¥₩₹₺₪₦₴₸₫₽][a-zA-Z0-9°µ/^²³._-]*)$",
            text,
        )
        if m1:
            amt_part, tok_part = m1.group(1).strip(), m1.group(2).strip()
        else:
            # 3. Attached unit after a digit or `)` (e.g. `100°F`, `10km`, `(2+3)mi`)
            m0 = re.match(
                r"^(.+?[\d)])([a-zA-Z°µ$€£¥₩₹₺₪₦₴₸₫₽][a-zA-Z0-9°µ/^²³._-]*)$",
                text,
            )
            if not m0:
                return None
            amt_part, tok_part = m0.group(1).strip(), m0.group(2).strip()

    if not amt_part:
        return None
    # Make sure amt_part looks numeric/expression-like (not plain words like `price of`)
    if not re.search(r"[\d)]", amt_part) and not re.search(
        r"\b(?:pi|tau|phi|e|ans)\b|[πτφ]", amt_part, flags=re.IGNORECASE
    ):
        return None
    # Don't split scientific notation like `1e5` into `1` and `e5`
    if re.search(r"\d$", amt_part) and re.fullmatch(r"[eE][+-]?\d+", tok_part):
        return None
    # Don't split hex/bin/oct literals like `0xff` into `0` and `xff`
    if amt_part == "0" and re.fullmatch(r"[xXbBoO][0-9a-fA-F_]+", tok_part):
        return None
    return amt_part, tok_part


def _try_base_conversion(
    raw: str, lhs: str, rhs: str, ans: float | None
) -> dict | None:
    target = BASE_TARGETS.get(rhs.strip().lower())
    if target is None:
        return None
    label, radix = target
    val = evaluate_math(lhs, ans=ans)
    if isinstance(val, float):
        if not val.is_integer():
            raise CalcError("Base conversion requires an integer", "math")
        ival = int(val)
    else:
        ival = int(val)

    sign = "-" if ival < 0 else ""
    mag = abs(ival)
    if radix == 16:
        formatted = f"{sign}0x{mag:x}"
    elif radix == 2:
        formatted = f"{sign}0b{mag:b}"
    elif radix == 8:
        formatted = f"{sign}0o{mag:o}"
    else:
        formatted = str(ival)

    return {
        "ok": True,
        "category": "base",
        "query": raw,
        "expression": f"{lhs} → {label}",
        "formatted": formatted,
        "copyText": formatted,
        "numericValue": to_json_number(ival),
        "subtitle": f"{lhs} → {label}  ·  Enter copies it",
        "bases": integer_bases(ival),
        "meta": {"radix": radix},
    }


def _try_unit_conversion(
    raw: str, amount: float, src_tok: str, dst_tok: str
) -> dict | None:
    src = resolve_unit(src_tok)
    dst = resolve_unit(dst_tok)
    if src is None or dst is None:
        return None
    src_cat, src_canon, src_sym, src_factor = src
    dst_cat, dst_canon, dst_sym, dst_factor = dst
    if src_cat != dst_cat:
        raise CalcError(
            f"Cannot convert {src_cat} ({src_sym}) to {dst_cat} ({dst_sym})",
            "unit_mismatch",
            hint=f"{src_sym} is {src_cat}, {dst_sym} is {dst_cat}",
        )

    if src_cat == "temperature":
        converted = _convert_temperature(amount, src_canon, dst_canon)
        formatted = f"{format_unit_number(converted)} {dst_sym}"
        amt_str = format_unit_number(amount)
        subtitle = f"{amt_str} {src_sym} → {dst_sym}  ·  Enter copies it"
        meta = {"category": "temperature", "from": src_sym, "to": dst_sym}
    else:
        assert src_factor is not None and dst_factor is not None
        rate = src_factor / dst_factor
        converted = amount * rate
        formatted = f"{format_unit_number(converted)} {dst_sym}"
        amt_str = format_unit_number(amount)
        subtitle = (
            f"{amt_str} {src_sym} → {dst_sym}  ·  "
            f"1 {src_sym} = {format_unit_number(rate)} {dst_sym}  ·  "
            "Enter copies it"
        )
        meta = {
            "category": src_cat,
            "from": src_sym,
            "to": dst_sym,
            "rate": rate,
        }

    return {
        "ok": True,
        "category": "unit",
        "query": raw,
        "expression": f"{format_unit_number(amount)} {src_sym} to {dst_sym}",
        "formatted": formatted,
        "copyText": formatted,
        "numericValue": to_json_number(converted),
        "subtitle": subtitle,
        "bases": None,
        "meta": meta,
    }


def _convert_money(
    raw: str,
    amount: float,
    src_money: tuple[str, str, str | None],
    dst_money: tuple[str, str, str | None],
    offline: bool,
    is_quote: bool = False,
) -> dict:
    src_kind, src_code, src_cg = src_money
    dst_kind, dst_code, dst_cg = dst_money

    # Same currency/crypto
    if src_kind == dst_kind and src_code == dst_code:
        formatted = (
            format_fiat(amount, dst_code)
            if dst_kind == "fiat"
            else format_crypto(amount, dst_code)
        )
        return {
            "ok": True,
            "category": "currency" if dst_kind == "fiat" else "crypto",
            "query": raw,
            "expression": f"{format_number(amount, 8)} {src_code} to {dst_code}",
            "formatted": formatted,
            "copyText": formatted,
            "numericValue": to_json_number(amount),
            "subtitle": f"1 {src_code} = 1 {dst_code}  ·  Enter copies it",
            "bases": None,
            "meta": {"from": src_code, "to": dst_code, "rate": 1.0},
        }

    # Fiat -> Fiat via ECB (Frankfurter)
    if src_kind == "fiat" and dst_kind == "fiat":
        rates, meta = get_fiat_rates(
            offline=offline, required={src_code, dst_code}
        )
        if src_code not in rates:
            raise CalcError(f"Unsupported currency: {src_code}", "unknown_currency")
        if dst_code not in rates:
            raise CalcError(f"Unsupported currency: {dst_code}", "unknown_currency")
        rate = rates[dst_code] / rates[src_code]
        inv_rate = rates[src_code] / rates[dst_code]
        converted = amount * rate
        formatted = format_fiat(converted, dst_code)

        age_str = format_age(meta["ageSeconds"])
        src_badge = f"{meta['source']} · {age_str}"
        if meta.get("stale"):
            src_badge = f"offline · {src_badge}"
        amt_str = format_number(amount, 8)
        subtitle = (
            f"{amt_str} {src_code} → {dst_code}  ·  "
            f"1 {src_code} = {format_number(rate, 5)} {dst_code}  ·  "
            f"1 {dst_code} = {format_number(inv_rate, 5)} {src_code}  ·  "
            f"{src_badge}"
        )
        meta.update(
            {
                "from": src_code,
                "to": dst_code,
                "rate": rate,
                "inverseRate": inv_rate,
            }
        )
        return {
            "ok": True,
            "category": "quote" if is_quote else "currency",
            "query": raw,
            "expression": f"{amt_str} {src_code} to {dst_code}",
            "formatted": formatted,
            "copyText": formatted,
            "numericValue": to_json_number(converted),
            "subtitle": subtitle,
            "bases": None,
            "meta": meta,
        }

    # Involving Crypto (crypto->fiat, fiat->crypto, crypto->crypto)
    cg_ids = [cid for cid in (src_cg, dst_cg) if cid is not None]
    vs_needed = ["usd"]
    if src_kind == "fiat":
        vs_needed.append(src_code.lower())
    if dst_kind == "fiat":
        vs_needed.append(dst_code.lower())

    prices_map, meta = get_crypto_prices(cg_ids, vs_needed, offline=offline)
    change_24h: float | None = None

    def _fiat_in_usd(code: str) -> float:
        if code == "USD":
            return 1.0
        fiat_rates, _ = get_fiat_rates(
            offline=offline, required={code, "USD"}
        )
        if code not in fiat_rates or "USD" not in fiat_rates:
            raise CalcError(f"Unsupported currency: {code}", "unknown_currency")
        return fiat_rates["USD"] / fiat_rates[code]

    if src_kind == "crypto" and dst_kind == "fiat":
        assert src_cg is not None
        coin_row = prices_map.get(src_cg, {})
        dst_low = dst_code.lower()
        if dst_low in coin_row:
            rate = coin_row[dst_low]
            change_key = f"{dst_low}_24h_change"
            if change_key in coin_row:
                change_24h = coin_row[change_key]
        elif "usd" in coin_row:
            usd_price = coin_row["usd"]
            rate = usd_price / _fiat_in_usd(dst_code)
            change_24h = coin_row.get("usd_24h_change")
        else:
            raise CalcError(f"No price available for {src_code}", "unknown_currency")
        converted = amount * rate
        inv_rate = (1.0 / rate) if rate > 0 else 0.0
        formatted = format_fiat(converted, dst_code)
        rate_str = f"1 {src_code} = {format_fiat(rate, dst_code)}"
        inv_str = f"1 {dst_code} = {format_crypto(inv_rate, src_code)}"

    elif src_kind == "fiat" and dst_kind == "crypto":
        assert dst_cg is not None
        coin_row = prices_map.get(dst_cg, {})
        src_low = src_code.lower()
        if src_low in coin_row:
            coin_in_src = coin_row[src_low]
        elif "usd" in coin_row:
            coin_in_src = coin_row["usd"] / _fiat_in_usd(src_code)
        else:
            raise CalcError(f"No price available for {dst_code}", "unknown_currency")
        if coin_in_src <= 0:
            raise CalcError(f"Invalid price for {dst_code}", "math")
        rate = 1.0 / coin_in_src
        inv_rate = coin_in_src
        converted = amount * rate
        formatted = format_crypto(converted, dst_code)
        rate_str = f"1 {dst_code} = {format_fiat(coin_in_src, src_code)}"
        inv_str = ""

    else:
        # crypto -> crypto via USD
        assert src_cg is not None and dst_cg is not None
        src_usd = prices_map.get(src_cg, {}).get("usd")
        dst_usd = prices_map.get(dst_cg, {}).get("usd")
        if not src_usd or not dst_usd:
            raise CalcError(
                f"No price available for {src_code}/{dst_code}", "unknown_currency"
            )
        rate = src_usd / dst_usd
        inv_rate = dst_usd / src_usd
        converted = amount * rate
        formatted = format_crypto(converted, dst_code)
        rate_str = f"1 {src_code} = {format_crypto(rate, dst_code)}"
        inv_str = f"1 {dst_code} = {format_crypto(inv_rate, src_code)}"

    age_str = format_age(meta["ageSeconds"])
    src_badge = f"{meta['source']} · {age_str}"
    if meta.get("stale"):
        src_badge = f"offline · {src_badge}"

    amt_str = format_number(amount, 8)
    parts = [f"{amt_str} {src_code} → {dst_code}"]
    if is_quote and change_24h is not None and math.isfinite(change_24h):
        sign = "+" if change_24h >= 0 else ""
        parts.append(f"{sign}{change_24h:.2f}% 24h")
    else:
        parts.append(rate_str)
    if (
        inv_str
        and not is_quote
        and src_kind == "crypto"
        and dst_kind == "crypto"
    ) or (inv_str and is_quote and amount == 1 and inv_rate > 0):
        parts.append(inv_str)
    parts.append(src_badge)

    meta.update(
        {
            "from": src_code,
            "to": dst_code,
            "rate": rate,
            "inverseRate": inv_rate,
        }
    )
    if change_24h is not None and math.isfinite(change_24h):
        meta["change24h"] = round(change_24h, 2)

    return {
        "ok": True,
        "category": "quote" if is_quote else "crypto",
        "query": raw,
        "expression": f"{amt_str} {src_code} to {dst_code}",
        "formatted": formatted,
        "copyText": formatted,
        "numericValue": to_json_number(converted),
        "subtitle": "  ·  ".join(parts),
        "bases": None,
        "meta": meta,
    }


def _try_quote_or_pair(raw: str, ans: float | None, offline: bool) -> dict | None:
    """Handle `<crypto> price [in <fiat>]`, `price of <crypto>`, `btc eur`, etc."""
    text = raw.strip()

    # 1. `eth price`, `eth price eur`, `eth price in eur`, `price of eth`, `price eth`
    m = re.fullmatch(
        r"([a-zA-Z0-9$€£¥₩₹]+)\s+price(?:\s+(?:in\s+)?([a-zA-Z$€£¥₩₹]+))?",
        text,
        flags=re.IGNORECASE,
    )
    if not m:
        m = re.fullmatch(
            r"price(?:\s+of)?\s+([a-zA-Z0-9$€£¥₩₹]+)"
            r"(?:\s+(?:in\s+)?([a-zA-Z$€£¥₩₹]+))?",
            text,
            flags=re.IGNORECASE,
        )
    if m:
        asset_tok = m.group(1)
        target_tok = m.group(2) or "USD"
        src = resolve_money(asset_tok)
        dst = resolve_money(target_tok)
        if src is None:
            raise CalcError(
                f"Unknown currency or ticker: {asset_tok.upper()}",
                "unknown_currency",
            )
        if dst is None:
            raise CalcError(
                f"Unknown currency or ticker: {target_tok.upper()}",
                "unknown_currency",
            )
        return _convert_money(raw, 1.0, src, dst, offline=offline, is_quote=True)

    # 2. Two bare tickers: `btc eur`, `eth usd`, `usd eur`
    m_pair = re.fullmatch(
        r"([a-zA-Z$€£¥₩₹]{1,12})\s+([a-zA-Z$€£¥₩₹]{1,12})", text
    )
    if m_pair:
        src = resolve_money(m_pair.group(1))
        dst = resolve_money(m_pair.group(2))
        if src is not None and dst is not None:
            return _convert_money(raw, 1.0, src, dst, offline=offline, is_quote=True)

    # 3. `<amount> <ticker1> <ticker2>` or `$100 eur`
    lead = _split_leading_currency(text)
    if lead is not None:
        sym, rest = lead
        m_rest = re.fullmatch(r"([\d,._+\-*/() ]+?)\s+([a-zA-Z$€£¥₩₹]{1,12})", rest)
        if m_rest:
            src = resolve_money(sym)
            dst = resolve_money(m_rest.group(2))
            if src is not None and dst is not None:
                amt = _parse_amount(m_rest.group(1), ans=ans)
                return _convert_money(raw, amt, src, dst, offline=offline)

    m_amt_pair = re.fullmatch(
        r"([+-]?[\d,._]+)\s+([a-zA-Z$€£¥₩₹]{1,12})\s+([a-zA-Z$€£¥₩₹]{1,12})",
        text,
    )
    if m_amt_pair:
        src = resolve_money(m_amt_pair.group(2))
        dst = resolve_money(m_amt_pair.group(3))
        if src is not None and dst is not None:
            amt = _parse_amount(m_amt_pair.group(1), ans=ans)
            return _convert_money(raw, amt, src, dst, offline=offline)

    return None


def evaluate_query(
    query: str,
    mode: str = "calc",
    ans: float | None = None,
    offline: bool = False,
) -> dict:
    """Evaluate any supported math, unit, base, currency, or crypto query."""
    raw = (query or "").strip()
    if not raw:
        return {
            "ok": False,
            "query": raw,
            "error": "Empty expression",
            "errorCode": "incomplete",
        }

    try:
        # 1. Explicit conversion queries: `<lhs> to|in|as|->|→ <rhs>`
        split = _split_conversion(raw)
        if split is not None:
            lhs, rhs = split
            # 1a. Number base conversion (`255 to hex`, `0xff to dec`)
            base_res = _try_base_conversion(raw, lhs, rhs, ans=ans)
            if base_res is not None:
                return base_res

            # 1b. `<amount> <from> to <to>`
            lhs_parts = _split_amount_and_token(lhs)
            if lhs_parts is not None:
                amt_expr, src_tok = lhs_parts
                dst_tok = rhs.strip()

                # Resolve both as units and as money (overlaps like `ton`, `pound`)
                src_unit = resolve_unit(src_tok)
                dst_unit = resolve_unit(dst_tok)
                src_money = resolve_money(src_tok)
                dst_money = resolve_money(dst_tok)

                # Special case: `pound`/`pounds` with another money token -> GBP
                if (
                    src_tok.lower() in ("pound", "pounds")
                    and dst_money is not None
                    and dst_unit is None
                ):
                    src_money = ("fiat", "GBP", None)
                if (
                    dst_tok.lower() in ("pound", "pounds")
                    and src_money is not None
                    and src_unit is None
                ):
                    dst_money = ("fiat", "GBP", None)

                amount = _parse_amount(amt_expr, ans=ans)

                # If both are valid units of the same category, prefer unit conversion
                if (
                    src_unit is not None
                    and dst_unit is not None
                    and src_unit[0] == dst_unit[0]
                ):
                    res = _try_unit_conversion(raw, amount, src_tok, dst_tok)
                    if res is not None:
                        return res

                # If both are valid money (fiat/crypto), do currency/crypto conversion
                if src_money is not None and dst_money is not None:
                    return _convert_money(
                        raw, amount, src_money, dst_money, offline=offline
                    )

                # If both are units of different categories -> unit_mismatch error
                if src_unit is not None and dst_unit is not None:
                    res = _try_unit_conversion(raw, amount, src_tok, dst_tok)
                    if res is not None:
                        return res

                # One side recognized as money or unit, other side unknown
                if src_money is not None or dst_money is not None:
                    unknown = dst_tok if src_money is not None else src_tok
                    raise CalcError(
                        f"Unknown currency or ticker: {unknown.upper()}",
                        "unknown_currency",
                        hint="Check the currency code or crypto ticker",
                    )
                if src_unit is not None or dst_unit is not None:
                    unknown = dst_tok if src_unit is not None else src_tok
                    raise CalcError(
                        f"Unknown unit: {unknown}",
                        "unit_mismatch",
                        hint="Check the unit name or abbreviation",
                    )

                # Both sides look like 3-letter codes (e.g. `100 foo to bar`)
                if re.fullmatch(r"[a-zA-Z]{2,5}", src_tok) and re.fullmatch(
                    r"[a-zA-Z]{2,5}", dst_tok
                ):
                    raise CalcError(
                        f"Unknown unit or currency: {src_tok.upper()} "
                        f"→ {dst_tok.upper()}",
                        "unknown_currency",
                    )

        # 2. Quotes and pairs (`eth price`, `btc eur`, `100 usd eur`)
        quote_res = _try_quote_or_pair(raw, ans=ans, offline=offline)
        if quote_res is not None:
            return quote_res

        # 3. Single crypto ticker in `=` mode (`=btc` -> live USD quote)
        if mode == "calc" and re.fullmatch(r"[a-zA-Z]{2,12}", raw):
            crypto = resolve_crypto(raw)
            if crypto is not None:
                return _convert_money(
                    raw,
                    1.0,
                    ("crypto", crypto[0], crypto[1]),
                    ("fiat", "USD", None),
                    offline=offline,
                    is_quote=True,
                )

        # 4. Safe AST math evaluation
        value = evaluate_math(raw, ans=ans)
        formatted = format_number(value)
        bases = integer_bases(value)
        parts = [raw]
        if mode == "calc" and bases:
            parts.append(bases["hex"])
            if "bin" in bases:
                parts.append(bases["bin"])
        parts.append("Enter copies it")
        return {
            "ok": True,
            "category": "math",
            "query": raw,
            "expression": raw,
            "formatted": formatted,
            "copyText": formatted,
            "numericValue": to_json_number(value),
            "subtitle": "  ·  ".join(parts),
            "bases": bases,
            "meta": {},
        }

    except CalcError as exc:
        payload = {
            "ok": False,
            "query": raw,
            "error": exc.message,
            "errorCode": exc.code,
        }
        if exc.hint:
            payload["hint"] = exc.hint
        return payload


# ── CLI ENTRYPOINT ──────────────────────────────────────────────────────────


def _parse_cli(argv: list[str]) -> tuple[str, str, str, float | None, int | None, bool]:
    """Parse CLI arguments safely even when expression starts with `-`."""
    if len(argv) < 2:
        raise ValueError(
            "Usage: launcher_calc.py eval "
            "[--mode calc|plain] [--ans N] [--req-id N] [--offline] -- <query>"
        )

    action = argv[1]
    mode = "calc"
    ans: float | None = None
    req_id: int | None = None
    offline = False
    query_parts: list[str] = []

    i = 2
    while i < len(argv):
        arg = argv[i]
        if arg == "--":
            query_parts.extend(argv[i + 1 :])
            break
        if arg == "--mode" and i + 1 < len(argv):
            mode = argv[i + 1]
            i += 2
            continue
        if arg == "--ans" and i + 1 < len(argv):
            try:
                ans = float(argv[i + 1])
            except ValueError:
                ans = None
            i += 2
            continue
        if arg == "--req-id" and i + 1 < len(argv):
            try:
                req_id = int(argv[i + 1])
            except ValueError:
                req_id = None
            i += 2
            continue
        if arg == "--query" and i + 1 < len(argv):
            query_parts.append(argv[i + 1])
            i += 2
            continue
        if arg == "--offline":
            offline = True
            i += 1
            continue
        query_parts.append(arg)
        i += 1

    return action, " ".join(query_parts), mode, ans, req_id, offline


def main(argv: list[str]) -> int:
    try:
        action, query, mode, ans, req_id, offline = _parse_cli(argv)
    except ValueError as exc:
        print(json.dumps({"ok": False, "error": str(exc), "errorCode": "syntax"}))
        return 1

    if action != "eval":
        print(
            json.dumps(
                {
                    "ok": False,
                    "error": f"Unknown action '{action}'. Use 'eval'.",
                    "errorCode": "syntax",
                }
            )
        )
        return 1

    result = evaluate_query(query, mode=mode, ans=ans, offline=offline)
    if req_id is not None:
        result["reqId"] = req_id
    print(json.dumps(result, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
