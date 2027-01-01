"""The seal with which a world knows its own yes again (section 12): HMAC-SHA-256 over a pairing as canonical JSON (RFC 8785).

The key is the `secret` of the world's Origin, as it is written there, in UTF-8. Nothing else is done to it, whatever it looks like.
"""

from __future__ import annotations

import hashlib
import hmac
import json
from typing import Any

from .world import packed

# What says no more than leaving it out would, and isn't written. This may never change, or homes no longer know their own yeses.
SAYS_NOTHING = {"mirrored": False, "disputed": False, "hasDied": False, "rolled": 0}


def seal(pairing: dict[str, Any], secret: str) -> str:
    return hmac.new(secret.encode(), canonical(said(packed(pairing))).encode(), hashlib.sha256).hexdigest()


def is_seal(told: str | None, pairing: dict[str, Any], secret: str) -> bool:
    return hmac.compare_digest(told or "", seal(pairing, secret))


def said(value: Any) -> Any:
    """The same without what says nothing."""
    if isinstance(value, dict):
        fields = {name: said(one) for name, one in value.items()}
        return {name: one for name, one in fields.items() if one is not None and one != [] and not (name in SAYS_NOTHING and not one)}
    return [said(one) for one in value] if isinstance(value, list) else value


def canonical(value: Any) -> str:
    """The one way to write it: no space, names in the order of their UTF-16, numbers as ECMAScript writes them."""
    if isinstance(value, dict):
        fields = sorted(value.items(), key=lambda item: item[0].encode("utf-16-be"))
        return "{" + ",".join(f"{canonical(name)}:{canonical(one)}" for name, one in fields) + "}"
    if isinstance(value, list):
        return "[" + ",".join(map(canonical, value)) + "]"
    if value is None or isinstance(value, (bool, str)):
        return json.dumps(value, ensure_ascii=False)
    return number(float(value))


def number(x: float) -> str:
    """Python finds the same shortest digits. Only where the point goes is different."""
    if x == 0:
        return "0"
    mantissa, _, power = repr(abs(x)).partition("e")
    whole, _, rest = mantissa.partition(".")
    digits, point = whole + rest, len(whole) + int(power or 0)
    point -= len(digits) - len(digits.lstrip("0"))
    digits = digits.strip("0")
    sign, n = "-" if x < 0 else "", len(digits)
    if n <= point <= 21:
        return sign + digits + "0" * (point - n)
    if 0 < point <= 21:
        return f"{sign}{digits[:point]}.{digits[point:]}"
    if -6 < point <= 0:
        return f"{sign}0.{'0' * -point}{digits}"
    return f"{sign}{digits[0]}{'.' + digits[1:] if n > 1 else ''}e{point - 1:+d}"
