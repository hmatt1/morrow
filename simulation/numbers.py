"""The arithmetic of a life, written so that it comes to the same last bit on any machine and in any language.

Only + - * / and the square root are the same everywhere. What a system's own library gives for an exponential, a logarithm or a cosine
differs in the last bit from one to the next, and one bit is enough for another choice and so another life. So the three that are needed
are worked out here, from those alone. Floats are always added up one after another in an order that is written down: Python's own sum()
corrects itself since 3.12, which no other language does. Section 6, Arithmetic.
"""

from __future__ import annotations

import hashlib
import math
from collections.abc import Callable

LN2 = 0.6931471805599453
TWO_PI = 6.283185307179586
MINUTE, HOUR, DAY = 60, 3600, 86400

_INVERSE = tuple(1.0 / n for n in range(1, 15))


def exp2(x: float) -> float:
    """2 to the power of x."""
    if x < -1070.0:
        return 0.0
    whole = math.floor(x + 0.5)
    r = (x - whole) * LN2
    p = 1.0
    for inverse in reversed(_INVERSE):  # 1 + r/1 (1 + r/2 (1 + r/3 ...))
        p = 1.0 + r * inverse * p
    return math.ldexp(p, whole)


def ln(x: float) -> float:
    """The natural logarithm of a number above 0."""
    m, e = math.frexp(x)
    if m < 0.7071067811865476:
        m, e = m * 2.0, e - 1
    s = (m - 1.0) / (m + 1.0)
    q, total = s * s, 0.0
    for odd in range(25, 0, -2):
        total = total * q + 1.0 / odd
    return 2.0 * s * total + e * LN2


def turn_cos(turns: float) -> float:
    """The cosine of so many full turns."""
    x = turns - math.floor(turns + 0.5)
    x = -x if x < 0.0 else x
    sign = 1.0
    if x > 0.25:
        x, sign = 0.5 - x, -1.0
    if x <= 0.125:
        q, total = (x * TWO_PI) * (x * TWO_PI), 1.0
        for n in range(20, 0, -2):
            total = 1.0 - q * total / (n * (n - 1))
        return sign * total
    a = (0.25 - x) * TWO_PI
    q, total = a * a, 1.0
    for n in range(21, 1, -2):
        total = 1.0 - q * total / (n * (n - 1))
    return sign * a * total


def clamp(x: float) -> float:
    return 0.0 if x < 0.0 else 1.0 if x > 1.0 else x


# The curves of section 3 and 4, by their names in the schema.
CURVES: dict[str, Callable[[float], float]] = {
    "Linear": lambda x: x,
    "Centered": lambda x: 2.0 * x - 1.0,
    "Saturating": lambda x: 1.0 - (1.0 - x) * (1.0 - x),
    "Steep": lambda x: x * x,
}


def move(level: float, rest: float | None, half_life: float, force: float, seconds: float, left: float) -> float:
    """One step of section 6, before it is clamped. `half_life` is in seconds and `left` is 2^(-seconds / half_life)."""
    if rest is None:
        return level + force * seconds
    goal = rest + force * half_life / LN2
    return goal + (level - goal) * left


def shorter_way(one: float, other: float) -> float:
    """How far it is from one place on a circle to another by the shorter way (section 7, what goes round)."""
    x = other - one + 0.5
    return (x - math.floor(x)) - 0.5


# ---- Chance ----


def drawn(*what: object) -> float:
    """A number above 0 and below 1 that depends on nothing but what it is drawn for.

    The page says what a draw depends on and not by which function. This is the first 52 bits of the SHA-256 of all of it as text, one
    after another with a character between that no name holds. Section 6, Chance.
    """
    digest = hashlib.sha256("\x1f".join(map(str, what)).encode()).digest()
    return ((int.from_bytes(digest[:8], "big") >> 12) + 0.5) / 4503599627370496.0


def triangle(u: float) -> float:
    """From a uniform draw one on -1 to 1 that is likeliest in the middle."""
    return math.sqrt(2.0 * u) - 1.0 if u < 0.5 else 1.0 - math.sqrt(2.0 * (1.0 - u))


def gumbel(u: float) -> float:
    """What makes the highest score a weighted choice (section 10)."""
    return -ln(-ln(u))


def between(u: float, low: int, high: int) -> int:
    """A whole number from low to high, each as likely."""
    return low + int(u * (high - low + 1))
