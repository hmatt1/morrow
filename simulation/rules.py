"""What the definitions ask, made into functions once, and the `Look` through which those functions see a world (sections 3, 4 and 7).

A test is a function of (look, who, roles) that says whether it passes, and a factor one of (look, who, roles, how well) that gives a number
from 0 to 1. `who` is Self, and `roles` are the participants of what it is about, as records save them: doer, other, thing, tool and place.
"""

from __future__ import annotations

import math
from collections.abc import Callable, Iterable
from datetime import date
from functools import lru_cache
from typing import Any

from .book import Book, Entry
from .numbers import CURVES, DAY, HOUR, LN2, exp2, turn_cos
from .world import NOTHING, WORLD

Roles = dict[str, Any]
TestFn = Callable[["Look", int, Roles], bool]
FactorFn = Callable[["Look", int, Roles, float | None], float]

SORTS = {
    "GeneDefinition": "Gene",
    "SignalDefinition": "Signal",
    "StateDefinition": "State",
    "TraitDefinition": "Trait",
    "ReadingDefinition": "Reading",
    "GrowthChannelDefinition": "Channel",
    "DirectionDefinition": "Direction",
}
# What a creature has lived through with somebody as its partner, what else it has lived through, and what it has only seen.
WAYS = (("Lived", True), ("Lived", False), ("Watched", False))


class Influence:
    """One InfluenceDefinition, ready to be asked how hard it pushes."""

    __slots__ = ("name", "cause", "sort", "effect", "rate", "curve", "tests", "factors", "dims", "used", "asks", "where", "during", "entry")

    def __init__(self, rules: Rules, e: Entry) -> None:
        self.entry, self.name, self.cause, self.effect, self.during = e, e["@name"], e["cause"], e["effect"], e["during"]
        self.sort = rules.sort[e["cause"]]
        self.rate = e["strength"] / rules.book[e["strengthPer"]]["lastsSeconds"]
        self.curve = CURVES[e["responseCurve"]]
        self.tests, self.factors = rules.tests(e["onlyWhen"]), rules.factors(e["scaledBy"])
        self.dims = rules.expectations_in([*e["onlyWhen"], *e["scaledBy"], {"@class": "", "quantity": e["cause"]}])
        self.used, self.asks = list(self.dims), bool(self.tests or self.factors)
        self.where = tuple(e["where"])

    def push(self, look: Look, who: int, level: float, roles: Roles) -> float:
        """How far it pushes in a second, by the level of its cause."""
        for test in self.tests:
            if not test(look, who, roles):
                return 0.0
        force = self.rate * self.curve(level)
        for factor in self.factors:
            force *= factor(look, who, roles, None)
        return force


class Dimension:
    __slots__ = (
        "name",
        "state",
        "good",
        "credits",
        "half",
        "fades",
        "kind_share",
        "lasting",
        "window",
        "watching",
        "scaled",
        "watched",
        "delay",
    )

    def __init__(self, rules: Rules, e: Entry) -> None:
        self.name, self.state, self.good = e["@name"], e["learnsFrom"], 1.0 if e["goodWhen"] == "Rises" else -1.0
        self.credits, self.half, self.fades, self.kind_share = (
            e["credits"],
            e["evidenceForHalf"],
            e["fadesHalfLifeDays"] * DAY,
            e["kindShare"],
        )
        self.lasting, self.window, self.watching = e["lastingShare"], e["imprintsDuring"], e["watchingShare"]
        self.scaled, self.watched, self.delay = rules.factors(e["scaledBy"]), rules.factors(e["watchingScaledBy"]), e["delay"]


class State:
    """How one state goes back to rest by itself."""

    __slots__ = ("rest", "half", "_steps")

    def __init__(self, e: Entry) -> None:
        self.rest, self.half = e["restingLevel"], None if e["halfLifeHours"] is None else e["halfLifeHours"] * HOUR
        self._steps: dict[int, tuple[float, float]] = {}

    def step(self, seconds: int) -> tuple[float, float]:
        """What is left after so many seconds of how far it was from rest, and how far a push of 1 a second gets in them."""
        kept = self._steps.get(seconds)
        if kept is None:
            left = 1.0 if self.half is None else exp2(-seconds / self.half)
            kept = self._steps[seconds] = (left, float(seconds) if self.half is None else self.half / LN2 * (1.0 - left))
        return kept


class Kind:
    """What can change by itself in things or places of a kind, so that nobody has to look at what can't."""

    __slots__ = ("drifts", "pushed_by", "gone_by_itself", "gives_around")

    def __init__(self, rules: Rules, e: Entry) -> None:
        self.gives_around = any(emission["to"] == "Around" for emission in e["emits"])
        names = {s["state"] for s in e["startsWith"]}
        plan = rules.on_things["Thing" if e["@class"] == "ThingKindDefinition" else "Place"]
        self.drifts = any(rules.states[name].half is not None for name in names)
        self.drifts = self.drifts or any(i.effect in names for i in plan.steady["Hatched"])
        self.pushed_by = frozenset(signal for signal, found in plan.by_signal["Hatched"].items() if any(i.effect in names for i in found))
        # Whether it is only ever gone by what its own states come to. Then it stays as long as those do.
        tests = [one for test in e.get("goneWhen") or () for one in (test.get("anyOf") or test.get("noneOf") or [test])]
        self.gone_by_itself = not all(
            t["@class"] == "QuantityTest" and t["of"] == "Self" and rules.sort[t["quantity"]] == "State" for t in tests
        )


class Rules:
    """A book with everything in it that is asked again and again made ready."""

    def __init__(self, book: Book) -> None:
        self.book = book
        self.sort = {e["@name"]: sort for cls, sort in SORTS.items() for e in book.all(cls)}
        self.world = book.world_rules
        self._tests: dict[int, TestFn] = {}
        self._factors: dict[int, FactorFn] = {}
        self._lists: dict[int, tuple[Any, tuple[Any, ...]]] = {}
        self._used: dict[int, list[str]] = {}
        self._genes: dict[int, tuple[Any, dict[str, float]]] = {}
        self.dimensions = {d["@name"]: Dimension(self, d) for d in book.all("DimensionDefinition")}
        self.influences = [Influence(self, e) for e in book.all("InfluenceDefinition")]
        # By what they push: the states of a creature, those of things and places, and what develops.
        describes = {e["@name"]: e["describes"] for e in book.all("StateDefinition")}
        self.on_states = Plan(i for i in self.influences if describes.get(i.effect) == "Creature")
        self.on_things = {kind: Plan(i for i in self.influences if describes.get(i.effect) == kind) for kind in ("Thing", "Place")}
        self.on_traits = Plan(i for i in self.influences if self.sort[i.effect] == "Trait")
        self.on_parts = Plan(i for i in self.influences if self.sort[i.effect] in ("Channel", "Direction"))
        self.company = {s["@name"]: s["makesUpForHours"] for s in book.all("SignalDefinition") if s["makesUpForHours"]}
        # Those that can be asked of a creature that decides, or of a caretaker.
        self.actions = {who: [a for a in book.all("ActionDefinition") if a["performedBy"] == who] for who in ("Creature", "Caretaker")}
        self.ages = self._ages()
        self.settles: dict[str, list[int]] = {"Beginning": [], "Hatching": []}  # the ages at which something in a body is settled for good
        for e in book.all("WindowDefinition"):
            if e["afterClosing"] == "Irreversible":
                self.settles[e["countsFrom"]].append(seconds_in(e["closesAtDay"]))
        # The roles that some dimension can learn something about.
        credited = {name for d in self.dimensions.values() for name in d.credits}
        self.creditable = credited | ({"Other"} if "Partner" in credited else set())
        self.states = {e["@name"]: State(e) for e in book.all("StateDefinition")}
        self.kinds = {e["@name"]: Kind(self, e) for name in ("ThingKindDefinition", "PlaceKindDefinition") for e in book.all(name)}
        self.old_age = {name: e for e in book.all("OldAgeDefinition") for name in e["comesTo"]}
        self.withheld = frozenset(name for names in book.data["withheld"].values() for name in names)  # what any illness can forbid

    def _ages(self) -> dict[str, list[int]]:
        """Every age in seconds at which a stage or a window begins or ends, by where it is counted from. Each makes a boundary."""
        found: dict[str, set[int]] = {"Beginning": set(), "Hatching": set()}
        for e in [*self.book.all("LifeStageDefinition"), *self.book.all("WindowDefinition")]:
            for name in ("startsAtDay", "endsAtDay", "opensAtDay", "closesAtDay"):
                if e.get(name) is not None:
                    found[e["countsFrom"]].add(seconds_in(e[name]))
        return {name: sorted(ages) for name, ages in found.items()}

    # ---- What is asked ----

    def expectations_in(self, parts: Iterable[Entry]) -> tuple[str, ...]:
        """The dimensions of every expectation that these go by, also inside a circumstance or a reading."""
        found: set[str] = set()
        for part in parts:
            if part.get("expects"):
                found.add(part["expects"])
            if part.get("circumstance"):
                found.update(self.expectations_in(self.book[part["circumstance"]]["onlyWhen"]))
            found.update(self.expectations_in([*(part.get("anyOf") or ()), *(part.get("noneOf") or ())]))
            if part.get("quantity") and self.sort[part["quantity"]] == "Reading":
                found.update(self._behind(part["quantity"]))
        return tuple(sorted(found))

    def _behind(self, reading: str) -> Iterable[str]:
        e = self.book[reading]
        made = e["reckonedFrom"]
        yield from self.expectations_in(e["scaledBy"])
        if made.get("caredFor"):
            yield made["caredFor"]
        for key in ("portion", "over"):
            if made.get(key) and self.sort[made[key]] == "Reading":
                yield from self._behind(made[key])

    def tests(self, parts: list[Entry]) -> tuple[TestFn, ...]:
        """A list of the book's tests as functions. Each list is made ready once, and the book holds on to it."""
        kept = self._lists.get(id(parts))
        if kept is None:
            kept = self._lists[id(parts)] = (parts, tuple(self.test(part) for part in parts))
        return kept[1]

    def factors(self, parts: list[Entry]) -> tuple[FactorFn, ...]:
        kept = self._lists.get(id(parts))
        if kept is None:
            kept = self._lists[id(parts)] = (parts, tuple(self.factor(part) for part in parts))
        return kept[1]

    def used_in(self, e: Entry) -> list[str]:
        """The dimensions of every expectation that an emission goes by."""
        kept = self._used.get(id(e))
        if kept is None:
            kept = self._used[id(e)] = list(self.expectations_in([*e["onlyWhen"], *e["scaledBy"]]))
        return kept

    def test(self, e: Entry) -> TestFn:
        if id(e) not in self._tests:  # the book holds on to every part, so no id is ever given twice
            self._tests[id(e)] = getattr(self, f"_{e['@class']}")(e)
        return self._tests[id(e)]

    def pays_off(self, d: Dimension, trace: dict[str, Any]) -> float:
        """For how many seconds something that follows can still be what came of it, before anybody's own pace counts. A sign can say so
        itself: whoever is called expects something for longer than whoever sees a hand go up (section 9, Delays)."""
        own = self.book[trace["sign"]]["paysOffWithinSeconds"] if trace.get("sign") else None
        return d.delay["hours"] * HOUR if own is None else float(own)

    def factor(self, e: Entry) -> FactorFn:
        if id(e) not in self._factors:
            self._factors[id(e)] = getattr(self, f"_{e['@class']}")(e)
        return self._factors[id(e)]

    # ---- Tests ----

    def _QuantityTest(self, e: Entry) -> TestFn:
        name, low, high, most = e["quantity"], e["atLeast"], e["below"], e["atMost"]
        of, about = e["of"].lower(), e["about"]
        mine = of == "self"
        if most is not None:

            def raw(look: Look, who: int, roles: Roles) -> bool:
                whose = who if mine else roles.get(of)
                toward = look.seat(about, who, roles) if about else None
                amount = None if whose is None or (about and toward is None) else look.amount(whose, name, toward)
                if amount is None or amount > most:
                    return False
                level = look.quantity(whose, name, toward)
                return (low is None or level >= low) and (high is None or level < high)

            return raw
        if mine and not about:

            def own(look: Look, who: int, roles: Roles) -> bool:
                level = look.quantity(who, name)
                return level is not None and (low is None or level >= low) and (high is None or level < high)

            return own

        def other(look: Look, who: int, roles: Roles) -> bool:
            whose = who if mine else roles.get(of)
            toward = look.seat(about, who, roles) if about else None
            if whose is None or (about and toward is None):
                return False
            level = look.quantity(whose, name, toward)
            return level is not None and (low is None or level >= low) and (high is None or level < high)

        return other

    def _StageTest(self, e: Entry) -> TestFn:
        stage = self.book[e["duringStage"]]
        since, starts = stage["countsFrom"], seconds_in(stage["startsAtDay"])
        ends = math.inf if stage["endsAtDay"] is None else seconds_in(stage["endsAtDay"])

        def during(look: Look, who: int, roles: Roles) -> bool:
            began = look.age_start(who, since)
            # A stage that counts from Beginning is for as long as it is an egg, and no longer.
            if began is None or (since == "Beginning" and look.hatched(who) is not None):
                return False
            return starts <= look.second - began < ends

        return during

    def _LastDaysTest(self, e: Entry) -> TestFn:
        wanted = e["nearItsEnd"]
        return lambda look, who, roles: ((look.t["LastDays"].get(who) or NOTHING).get("nearSecond") is not None) == wanted

    def _ExpectationTest(self, e: Entry) -> TestFn:
        dimension, about, low, high, firsthand = self.named(e["expects"]), e["about"], e["atLeast"], e["below"], e["firsthand"]

        def expects(look: Look, who: int, roles: Roles) -> bool:
            whom = look.seat(about, who, roles)
            if whom is None:
                return False
            level = look.expects(who, dimension(), whom, firsthand)
            return (low is None or level >= low) and (high is None or level < high)

        return expects

    def _CircumstanceTest(self, e: Entry) -> TestFn:
        tests = self.tests(self.book[e["circumstance"]]["onlyWhen"])
        return lambda look, who, roles: all(test(look, who, roles) for test in tests)

    def _AnyOfTest(self, e: Entry) -> TestFn:
        tests = self.tests(e["anyOf"])
        return lambda look, who, roles: any(test(look, who, roles) for test in tests)

    def _NoneOfTest(self, e: Entry) -> TestFn:
        tests = self.tests(e["noneOf"])
        return lambda look, who, roles: not any(test(look, who, roles) for test in tests)

    def named(self, dimension: str) -> Callable[[], Dimension]:
        """A dimension, found only when it is needed, because dimensions have factors themselves."""
        return lambda: self.dimensions[dimension]

    # ---- Factors ----

    def _QuantityFactor(self, e: Entry) -> FactorFn:
        name, of, about, curve, inverted = e["quantity"], e["of"].lower(), e["about"], CURVES[e["curve"]], e["inverted"]
        mine = of == "self"
        if mine and not about:

            def own(look: Look, who: int, roles: Roles, how: float | None) -> float:
                x = curve(look.quantity(who, name) or 0.0)
                return 1.0 - x if inverted else x

            return own

        def other(look: Look, who: int, roles: Roles, how: float | None) -> float:
            whose = who if mine else roles.get(of)
            toward = look.seat(about, who, roles) if about else None
            level = None if whose is None or (about and toward is None) else look.quantity(whose, name, toward)
            x = curve(level or 0.0)
            return 1.0 - x if inverted else x

        return other

    def _ExpectationFactor(self, e: Entry) -> FactorFn:
        dimension, about, firsthand = self.named(e["expects"]), e["about"], e["firsthand"]
        side, curve, inverted = 1.0 if e["side"] == "Good" else -1.0, CURVES[e["curve"]], e["inverted"]

        def expects(look: Look, who: int, roles: Roles, how: float | None) -> float:
            whom = look.seat(about, who, roles)
            level = 0.0 if whom is None else side * look.expects(who, dimension(), whom, firsthand)
            x = curve(level if level > 0.0 else 0.0)
            return 1.0 - x if inverted else x

        return expects

    def _HowWellFactor(self, e: Entry) -> FactorFn:
        otherwise, curve, inverted = e["howWellOr"], CURVES[e["curve"]], e["inverted"]

        def how_well(look: Look, who: int, roles: Roles, how: float | None) -> float:
            x = curve(otherwise if how is None else how)
            return 1.0 - x if inverted else x

        return how_well

    def _NewnessFactor(self, e: Entry) -> FactorFn:
        role, curve, inverted = e["newness"], CURVES[e["curve"]], e["inverted"]

        def new(look: Look, who: int, roles: Roles, how: float | None) -> float:
            whom = look.seat(role, who, roles)
            x = curve(0.0 if whom is None else look.newness(who, whom))
            return 1.0 - x if inverted else x

        return new

    # ---- Genes ----

    def shown(self, genome: dict[str, Any]) -> dict[str, float]:
        """The level at which each gene in a genome shows (section 7, Showing). A genome never changes, so it is worked out once."""
        kept = self._genes.get(id(genome))
        if kept is not None and kept[0] is genome:
            return kept[1]
        found: dict[str, dict[tuple[str, str], list[float]]] = {}
        for which in ("firstSet", "secondSet"):
            for block in (genome.get(which) or NOTHING).get("blocks") or ():
                for allele in block.get("alleles") or ():
                    found.setdefault(allele["gene"], {}).setdefault((block["block"], allele["address"]), []).append(allele["level"])
        levels = {}
        for name in sorted(found):
            gene, total, highest = self.book[name], 0.0, 0.0
            for _, pair in sorted(found[name].items()):
                one = pair[0]
                other = pair[1] if len(pair) > 1 else one if gene["unmatched"] == "Alone" else 0.0
                low, high = (one, other) if one <= other else (other, one)
                level = {"Blended": (low + high) / 2.0, "HigherWins": high, "LowerWins": low}[gene["geneExpression"]]
                total, highest = total + level, max(highest, level)
            levels[name] = min(1.0, total) if gene["combining"] == "Added" else highest
        self._genes[id(genome)] = (genome, levels)
        return levels

    def plasticity(self, window: Entry, age: float) -> float:
        """How open development is at an age in seconds (section 7)."""
        opens = window["opensAtDay"] * DAY
        left = {"Irreversible": 0.0, "Resistant": window["plasticityAfterClosing"], "Flexible": 1.0}[window["afterClosing"]]
        if age < opens:
            return 0.0
        if window["closesAtDay"] is None or age >= window["closesAtDay"] * DAY:
            return left
        u = (age - opens) / (window["closesAtDay"] * DAY - opens)
        if window["plasticityCurve"] == "Constant":
            return 1.0
        if window["plasticityCurve"] == "Falling":
            return 1.0 - (1.0 - left) * u
        return left + (1.0 - left) * (1.0 - abs(2.0 * u - 1.0))


class Plan:
    """The influences on one sort of thing: those that go by a signal, by that signal, and the others. Each list is in the order of their
    names, and that is the order in which pushes are added up: first these others, then exposure by exposure."""

    def __init__(self, influences: Iterable[Influence]) -> None:
        self.steady: dict[str, list[Influence]] = {"Egg": [], "Hatched": []}
        self.by_signal: dict[str, dict[str, list[Influence]]] = {"Egg": {}, "Hatched": {}}
        for influence in influences:
            for phase in ("Egg", "Hatched") if influence.during == "Both" else (influence.during,):
                if influence.sort == "Signal":
                    self.by_signal[phase].setdefault(influence.cause, []).append(influence)
                else:
                    self.steady[phase].append(influence)


def seconds_in(days: float) -> int:
    """An age that isn't a whole number of seconds counts as the nearest that is."""
    return math.floor(days * DAY + 0.5)


# ---- Seeing ----


# Somebody or something of another world. Of them only what was seen can be read (section 5), and they are in no place here.
ELSEWHERE = frozenset({"Outsider", "ThingAbroad"})


class Look:
    """What a system sees at one moment. All it reads goes through the handle of that system, so it can't see what that may not."""

    def __init__(self, rules: Rules, h: Any, second: int) -> None:
        self.rules, self.book, self.h, self.t, self.second = rules, rules.book, h, h.t, second
        self.classes = h.world.classes
        self.signals: dict[int, dict[str, float]] | None = None  # while exposures are only being worked out: what reached each place by now
        # Who and what is where seldom changes, so heads are counted again only when it has. In debug mode they always are, by whoever asks.
        self._counted: dict[Any, float | None] = {} if h.debug else h.world.counted

    # ---- By the clock ----

    def cycles(self) -> dict[str, float]:
        """By signal, how strong each cycle is by local time: at full at its peak, and smoothly down to nothing half a period away
        (section 5)."""
        seconds = self.h.singleton("Origin")["createdAt"] + self.second + self.h.singleton("Clock")["localOffset"]
        day, into = divmod(seconds, DAY)
        found = {}
        for c in self.book.all("CycleDefinition"):
            if c["everyHours"] is not None:  # it keeps a time of its own, as the sea does
                share = seconds / (c["everyHours"] * HOUR)
                share -= math.floor(share)
            else:
                share = into / DAY
                if c["period"] == "Year":
                    first, days = year_of(day)
                    share = (day - first + share) / days
            found[c["signal"]] = (1.0 + turn_cos(share - c["peaksAt"])) / 2.0
        return found

    def is_there(self, passage_kind: str) -> bool:
        """Whether a kind of way is there just now, such as a bar of sand that the sea covers. Else it counts as shut (section 5)."""
        tests = self.rules.tests(self.book[passage_kind]["onlyWhen"])
        if not tests:
            return True
        kept, self.signals = self.signals, {WORLD: self.cycles()}
        try:
            return self.passes(tests, WORLD)
        finally:
            self.signals = kept

    # ---- Who ----

    def seat(self, role: str, who: int, roles: Roles) -> Any:
        """Who has a role in something, as `who` sees it."""
        return self.partner(who, roles) if role == "Partner" else roles.get(role.lower())

    def partner(self, who: int, roles: Roles) -> int | None:
        """Whoever somebody is with: the other one of doer and other. A caretaker is with it only in what that caretaker does."""
        if roles.get("doer") == who:
            other = roles.get("other")
            return None if other is None or self.classes[other] == "Caretaker" else other
        return roles.get("doer") if roles.get("other") == who else None

    def kind_of(self, who: int) -> str | None:
        """The definition of what kind of thing somebody or something is. A caretaker has none."""
        name = self.classes[who]
        if name == "Creature":
            return self.t["CreatureKind"][who]
        if name in ("Thing", "ThingAbroad"):
            return self.t["ThingKind"][who]
        if name == "Outsider":
            return (self.t["LastSeen"][who]["lastSeen"] or NOTHING).get("species")
        return self.t["PlaceKind"][who] if name == "Place" else None

    def hatched(self, who: int) -> int | None:
        return (self.t["Hatching"].get(who) or NOTHING).get("hatchedSecond")

    def phase(self, who: int) -> str:
        return "Egg" if self.hatched(who) is None else "Hatched"

    def age_start(self, who: int, since: str) -> int | None:
        return self.hatched(who) if since == "Hatching" else self.t["Beginning"].get(who)

    # ---- Quantities ----

    def quantity(self, who: int, name: str, toward: int | None = None) -> float | None:
        """The level of a quantity, or None when `who` has no such thing."""
        sort = self.rules.sort[name]
        if self.classes.get(who) in ELSEWHERE:
            return self.last_seen(who, name) if sort == "Trait" or (sort == "State" and self.book[name]["visible"]) else None
        if sort == "State":
            return (self.t["StateLevels"].get(who) or NOTHING).get(name)
        if sort == "Reading":
            return self.reading(who, name, toward)
        if sort == "Trait":
            return (self.t["TraitLevels"].get(who) or NOTHING).get(name)
        if sort == "Gene":
            genome = self.t["Genome"].get(who)
            return None if genome is None else self.rules.shown(genome).get(name)
        if self.signals is not None:
            return self.signals.get(who, NOTHING).get(name, 0.0)
        highest = 0.0
        for exposure in self.t["Exposures"].get(who) or ():
            if exposure["signal"] == name and exposure["level"] > highest:
                highest = exposure["level"]
        return highest

    def last_seen(self, who: int, name: str) -> float | None:
        """A level of a guest as it showed when that was last seen, or of something a friend brought as it was brought."""
        if self.classes[who] == "Outsider":
            looks = self.t["LastSeen"][who]["lastSeen"]
        else:
            brought = (one for visit in self.h.singleton("Visits")["visits"].values() for one in visit["thingsBrought"])
            looks = next((one["bringsAlong"] for one in brought if one["takenFor"] == who), None)
        return ((looks or NOTHING).get("seenLevels") or NOTHING).get(name)

    def product(self, factors: Iterable[FactorFn], who: int, roles: Roles = NOTHING, how: float | None = None) -> float:
        total = 1.0
        for factor in factors:
            total *= factor(self, who, roles, how)
        return total

    def passes(self, tests: Iterable[TestFn], who: int, roles: Roles = NOTHING) -> bool:
        for test in tests:
            if not test(self, who, roles):
                return False
        return True

    # ---- Readings ----

    def reading(self, who: int, name: str, toward: int | None = None) -> float | None:
        e = self.book[name]
        made = e["reckonedFrom"]
        if made["@class"] == "BetweenTwo" and toward is None:
            # Without saying toward whom, it is the greatest there is toward anybody.
            found = [self.reading(who, name, other) for other in self.t["Relations"].get(who) or ()]
            return max((level for level in found if level is not None), default=None)
        amount = self.amount(who, name, toward)
        if amount is None:
            return None
        level = min(1.0, amount / e["fullAt"])
        if made["@class"] == "BetweenTwo":
            if made["easesHalfLifeDays"] and amount > e["fullAt"]:
                level *= exp2(-(amount - e["fullAt"]) / made["easesHalfLifeDays"])
            if made["caredFor"]:
                good = self.expects(who, self.rules.dimensions[made["caredFor"]], toward, True)
                level *= good if good > 0.0 else 0.0
        if e["scaledBy"]:
            level *= self.product(self.rules.factors(e["scaledBy"]), who)
        return level

    def amount(self, who: int, name: str, toward: int | None = None) -> float | None:
        """The raw amount of a reading. There is none of whoever lives elsewhere."""
        if self.classes.get(who) in ELSEWHERE:
            return None
        made = self.book[name]["reckonedFrom"]
        sort = made["@class"]
        if sort == "BetweenTwo":
            return self._between(who, made["tie"], toward)
        if sort == "Age":
            began = self.age_start(who, made["ageSince"])
            return None if began is None else (self.second - began) / DAY
        if sort == "Ratio":
            return self._ratio(who, made)
        if sort == "BodyMeasure":
            return self._gathered(who, name, made)
        key, kept = (who, name), self._counted
        if key not in kept:
            kept[key] = self._heads(who, made)
        return kept[key]

    def _ratio(self, who: int, made: Entry) -> float | None:
        portion, over = (
            self.amount(who, made[key]) if self.rules.sort[made[key]] == "Reading" else self.quantity(who, made[key])
            for key in ("portion", "over")
        )
        return None if portion is None or over is None else portion / over if over else made["whenNone"]

    def _between(self, who: int, tie: str, toward: int | None) -> float | None:
        two = (self.t["Relations"].get(who) or NOTHING).get(toward)
        if two is None:
            return None
        if tie == "Awaited":
            return self._awaited(who, toward, two)
        if tie == "WalkedOn":
            return self._walked_on(who, toward)
        if tie == "Partners":
            lasting = self.bond_of(who, toward)
            return None if lasting is None else (self.second - lasting["startSecond"]) / DAY
        return max(0, self.second - two["metSecond" if tie == "Known" else "apartSecond"]) / DAY

    def _awaited(self, who: int, toward: int, two: dict[str, Any]) -> float | None:
        """How used somebody is to a caretaker coming about now (section 9, When they come): at the hour it is or the next, and half as much
        an hour later. Not once it has had their company for now, nor when they have been there for a while."""
        if self.classes.get(toward) != "Caretaker":
            return None
        came, temper = self.t["Presence"][toward], self.temper(who)
        if came is not None and self.second - came > temper["comingLastsSeconds"]:
            return 0.0
        if self.second - two["togetherSecond"] < temper["contentForHours"] * HOUR:
            return 0.0
        now = self.hour_of(self.second)
        most = 0.0
        for one in two.get("visitHours") or ():
            share = {0: 1.0, 1: 1.0, 23: 0.5}.get((one["hour"] - now) % 24, 0.0)
            if share:
                level = one["awaited"] * exp2((one["lastSecond"] - self.second) / (temper["visitHalfLifeDays"] * DAY))
                most = max(most, share * level)
        return most

    def _walked_on(self, who: int, toward: int) -> float | None:
        """Whether a caretaker who was with somebody has just gone to another place of their home (section 8, Going along)."""
        if self.classes.get(toward) != "Caretaker":
            return None
        seen, there = self.t["Sightings"][who].get((None, toward)), self.h.place_of(toward)
        if seen is None or there is None or there == self.h.place_of(who):
            return 0.0
        last = seen["lastSecond"]
        if self.second - last > self.temper(who)["walkingOnLastsSeconds"]:
            return 0.0
        # If it began something itself as it saw them last, it was the one that went.
        doing = self.t["CurrentActivity"][who]
        if doing and doing["startSecond"] == last:
            return 0.0
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] < last:
                break
            if one.get("startSecond") == last and one["participants"].get("doer") == who:
                return 0.0
        return 1.0

    def hour_of(self, second: int) -> int:
        """The hour of the day by local time."""
        origin, clock = self.h.singleton("Origin"), self.h.singleton("Clock")
        return (origin["createdAt"] + clock["localOffset"] + second) % DAY // HOUR

    def temper(self, who: int) -> Entry:
        return self.book[self.book[self.t["CreatureKind"][who]]["temper"]]

    # ---- What it knows ----

    def knows(self, who: int, cue: Any) -> float:
        """How well somebody knows one individual, kind or action by now."""
        one = self.t["Familiarity"][who].get(cue)
        if one is None:
            return 0.0
        return one["known"] * exp2((one["lastSecond"] - self.second) / (self.temper(who)["newAgainHalfLifeDays"] * DAY))

    def newness(self, who: int, cue: Any) -> float:
        """How new somebody or something is to a creature (section 9, Knowing). Another one of a kind it knows is never quite new."""
        new, kind = 1.0 - self.knows(who, cue), self.kind_of(cue) if isinstance(cue, int) else None
        return new if kind is None else new * (1.0 - self.temper(who)["kindsKnownShare"] * self.knows(who, kind))

    def bond_of(self, who: int, toward: int) -> dict[str, Any] | None:
        """The bond that two have right now: the last one, while the number of turns is odd and both live."""
        two = (self.t["Relations"].get(who) or NOTHING).get(toward)
        if two is None or not (two.get("bondTurns") or 0) % 2 or self.has_died(toward):
            return None
        return two["bonds"][-1]

    def has_died(self, whom: int) -> bool:
        """Whether somebody has, as far as anybody here knows: of whoever lives elsewhere only their home can say so."""
        return self.t["Death"].get(whom) is not None or (self.t["Passing"].get(whom) or NOTHING).get("heardSecond") is not None

    def _heads(self, who: int, made: Entry) -> float | None:
        world, t = self.h.world, self.t
        mine = self.classes[who]
        if made["within"] == "Thing":
            inside = who if mine == "Thing" else (t["Whereabouts"][who] or NOTHING).get("insideThing")
            if inside is None:
                return None
            near = lambda eid: inside in self.containers(eid)  # noqa: E731
            places: list[int] = []
        else:
            here = who if mine in ("Place", "Home") else self.h.place_of(who)
            if here is None:
                return None
            home = made["within"] == "Home"
            if home and mine != "Home":
                here = t["PartOfHome"][here]
            places = [p for p in world.ids("Place") if (t["PartOfHome"][p] if home else p) == here]
            near = lambda eid: self.h.place_of(eid) in places  # noqa: E731
        total = 0
        for counted in made["includes"]:
            if counted in ("Hatched", "Eggs"):
                total += sum(1 for c in world.alive("Creature") if (self.hatched(c) is not None) == (counted == "Hatched") and near(c))
                total += sum(t["Crowd"][p]["crowdHatched" if counted == "Hatched" else "crowdEggs"] or 0 for p in places)
            elif counted == "Things":
                wanted = set(made["needsAffordance"])
                there = [thing for thing in world.alive("Thing") if near(thing)]
                total += sum(1 for thing in there if wanted <= set(self.book[t["ThingKind"][thing]]["offersAffordance"]))
            elif counted == "Places":
                total += len(places)
            elif counted == "Reserved" and made["within"] == "Home":
                total += len(t["Reservations"][here])
        return float(total)

    def containers(self, eid: int) -> list[int]:
        """The things somebody or something is inside of, from the innermost out. Whatever is held is where its holder is."""
        found, at = [], self.t["Whereabouts"].get(eid)
        while at is not None and not at.get("inPlace"):
            if at.get("insideThing"):
                found.append(at["insideThing"])
            at = self.t["Whereabouts"][at.get("insideThing") or at["heldBy"]]
        return found

    # ---- Bodies ----

    def _gathered(self, who: int, name: str, made: Entry) -> float | None:
        body = self.t["Body"].get(who)
        if body is None:
            return None
        committed, kept = self.t["CommittedBody"][who], self.h.world.bodies.get((who, name))
        if kept is None or kept[0] is not body or kept[1] is not committed:
            kept = self.h.world.bodies[who, name] = (body, committed, gathered(body, committed, made))
        return kept[2]

    # ---- What is expected ----

    def evidence(
        self, who: int, d: Dimension, cue: Any, firsthand: bool, sign: str | None = None, signer: int | None = None
    ) -> tuple[float, float]:
        """What speaks for and against somebody or something by now."""
        known = self.t["Impressions"][who]
        good = bad = 0.0
        if (cue, d.name) not in known.about:
            return good, bad
        for how, partner in WAYS[:1] if firsthand else WAYS:
            one = known.get((cue, d.name, how, partner, sign, signer))
            if one is not None:
                left = exp2((one["lastSecond"] - self.second) / d.fades)
                good += one["goodFading"] * left + one["goodLasting"]
                bad += one["badFading"] * left + one["badLasting"]
        return good, bad

    def sure(
        self, who: int, d: Dimension, cue: Any, firsthand: bool = False, sign: str | None = None, signer: int | None = None
    ) -> tuple[float, float]:
        """What is expected of one cue by itself, and how sure that is."""
        good, bad = self.evidence(who, d, cue, firsthand, sign, signer)
        total = good + bad
        return (good - bad) / (total + d.half), total / (total + d.half)

    def expects(self, who: int, d: Dimension, cue: Any, firsthand: bool = False) -> float:
        """What somebody expects of an individual, and for as far as it doesn't know that one, of its kind."""
        if self.t["Impressions"].get(who) is None:
            return 0.0
        expected, certain = self.sure(who, d, cue, firsthand)
        if firsthand or not isinstance(cue, int) or not d.kind_share:
            return expected
        kind = self.kind_of(cue)
        return expected if kind is None else expected + (1.0 - certain) * d.kind_share * self.sure(who, d, kind)[0]

    def expects_of_answer(self, who: int, d: Dimension, action: str, sign: str, signer: int) -> float:
        expected, certain = self.sure(who, d, action, False, sign, signer)
        return expected + (1.0 - certain) * d.kind_share * self.sure(who, d, action, False, sign, None)[0]


# ---- Bodies ----

PartKey = tuple[str, str, str]


def is_core(part: dict[str, Any]) -> bool:
    return not part.get("onRegion") and not part.get("onSprout")


def above(key: PartKey, body: dict[PartKey, dict[str, Any]]) -> PartKey | None:
    """The part that another one is attached to: on its side, or in the middle."""
    sprout = body[key].get("onSprout")
    return None if not sprout else next((up for side in (key[2], "Middle") if (up := (key[0], sprout, side)) in body), None)


def region_of(key: PartKey, body: dict[PartKey, dict[str, Any]]) -> str | None:
    """The region a part, or what it is on, begins at."""
    while body[key].get("onSprout"):
        key = above(key, body)
    return body[key].get("onRegion")


def part_passes(tests: Iterable[Entry], key: PartKey, body: dict[PartKey, Any], committed: dict[str, Any]) -> bool:
    for e in tests:
        sort = e["@class"]
        if sort == "MeasureTest":
            level = body[key]["measures"].get(e["channel"])
            if level is None or (e["atLeast"] is not None and level < e["atLeast"]) or (e["below"] is not None and level >= e["below"]):
                return False
        elif sort == "DirectionTest":
            went = committed["committedDirections"].get(key)
            if went is None or went["direction"] != e["wentToward"]:
                return False
        elif sort == "RegionTest":
            if region_of(key, body) != e["growsFrom"]:
                return False
        elif is_core(body[key]) != e["bodyItself"]:
            return False
    return True


def surfaces(body: dict[PartKey, Any], committed: dict[str, Any]) -> dict[PartKey, PartKey]:
    """Which surface each part belongs to, named by the first of its parts. Parts that joined are one."""
    first = {key: key for key in body}
    for join in sorted(committed["committedJoins"]):
        one, other = first[join[:3]], first[join[3:]]
        low, high = min(one, other), max(one, other)
        first = {key: low if of == high else of for key, of in first.items()}
    return first


def gathered(body: dict[PartKey, Any], committed: dict[str, Any], made: Entry) -> float:
    """What a reading gathers from a body (section 7). The body itself gives nothing."""
    gives: dict[PartKey, float | None] = {}
    for key, part in body.items():
        if is_core(part):
            continue
        amount: float | None = None
        if part_passes(made["where"], key, body, committed):
            amount = 1.0
            for channel in made["multiplies"]:
                amount *= part["measures"].get(channel) or 0.0
        gives[key] = amount
    if made["gathers"] == "Longest":
        lines: dict[PartKey, float] = {}

        def line(key: PartKey) -> float:
            if key not in lines:
                up = above(key, body)
                lines[key] = (gives[key] or 0.0) + (line(up) if up in gives else 0.0)
            return lines[key]

        return max((line(key) for key in gives), default=0.0)
    together: dict[PartKey, float] = {}
    of = surfaces(body, committed)
    for key, amount in gives.items():
        if amount is not None:
            together[of[key]] = together.get(of[key], 0.0) + amount
    if made["gathers"] == "Count":
        return float(len(together))
    total = 0.0
    for amount in together.values():
        total = total + amount if made["gathers"] == "Sum" else max(total, amount)
    return total


# ---- Days ----


def local_day(origin: dict[str, Any], offset: int, second: int) -> int:
    """The local day at a second, counted from the first of January 1970 (section 5)."""
    return (origin["createdAt"] + second + offset) // DAY


@lru_cache(maxsize=4096)
def year_of(day: int) -> tuple[int, int]:
    """The first day of the year a day is in, and how many days that year has."""
    year = date_of(day).year
    first = day_of(f"{year:04}-01-01")
    return first, day_of(f"{year + 1:04}-01-01") - first


def date_of(day: int) -> date:
    return date.fromordinal(719163 + day)


def day_of(written: str) -> int:
    return date.fromisoformat(written).toordinal() - 719163
