"""Checks the rules of life that only show in the whole graph of causes and effects.

Everything here asks what is possible, never how likely or how well balanced it is, so numbers can be tuned freely:

- A push counts by its direction. If anything can push a level up, it can get all the way up, however weak the push is.
- Whatever could be so is taken to be so. A check refuses only what no creature could ever live.
- Strengths are compared in one place only: a cure that the same signal undoes at least as strongly is no cure.
- What gates a push counts like what causes it, so a cure can take two things at once. Whoever is to be helped has a plain body, and whoever
  could be harmed may have any.

`Reach` is what can ever happen. It starts from eggs, founders, things and places as they are when new, and grows until nothing is
added. An egg counts as another kind than a creature that has hatched, and whatever it can become carries over as it hatches.
"""

from __future__ import annotations

import functools
import itertools
import math
from collections.abc import Callable, Iterable, Iterator
from dataclasses import dataclass, field, replace
from typing import Any

import networkx

from .inheritance import NEARLY, crowded_out, founding, inherited, most, own_starts, repeated, root, share_needed, sorts_of_founder
from .model import LIFE, Check, Entry, Ontology, enforces, once
from .structure import STANDING, at, behind, owner_of, parts_in, reached, scopes

# Loops with more links than this aren't looked for: finding every loop takes far longer as they get longer.
LONGEST_LOOP = 8

FOREVER = (0.0, math.inf)
NEVER = (0.0, 0.0)
WAY = {1: "up", -1: "down"}
# What is asked of an age and nothing else.
TIMES = ("duringStage", "nearItsEnd")

# What is said of a claim that a limit doesn't prove, or doesn't prove any more.
CHANGED_ON_PURPOSE = (
    "A claim that something can never happen may rest on a limit that is there to make it so. If that limit was changed on purpose, change "
    "the claim with it (rule: Checks 2)"
)

# The kinds a creature counts as here, by what `during` and `otherIs` say. A Guest is somebody else's pet: its own world works out what
# reaches it, and all that can be read of it here is what shows.
PHASES = {"Egg": ("Egg",), "Hatched": ("Creature",), "Both": ("Creature", "Egg")}
SORTS = {"Egg": "Egg", "Hatched": "Creature", "Caretaker": "Caretaker", "Guest": "Guest"}
CREATURES = PHASES["Both"]
# Whom a creature can do something with and remember for it.
PARTNERS = ("Creature", "Caretaker", "Guest", "Egg")
# Who is with whom in something.
WITH = {"Doer": "Other", "Other": "Doer"}
# A group as a whole. All that can be read of one is what its lives come to together.
GROUP = "Group"
OF_A_GROUP = ("GroupSize", "ShareGot")


def is_a(o: Ontology, name: str, cls: str) -> bool:
    return o.is_kind_of(name, f"{cls}Definition")


# ---- Tests ----


@dataclass(frozen=True)
class Condition:
    """One thing a test asks: a level, an amount or an expectation in a range, or a stage. `so` is False when it must not be."""

    kind: str  # what is asked: quantity, atMost (of the raw amount), expects, firsthand (the same, from nothing else), or one of TIMES
    name: str
    role: str = "Self"
    low: float = -math.inf
    high: float = math.inf  # not included
    so: bool = True
    toward: str | None = None  # of what is between two: the role of the other


def ways(o: Ontology, tests: Iterable[Entry], so: bool = True) -> Iterator[tuple[Condition, ...]]:
    """Every combination of conditions that makes all of these tests pass or, when not `so`, makes them not all pass."""
    each = [ways_of(o, test, so) for test in tests]
    if not so:
        yield from itertools.chain(*each)
        return
    for chosen in itertools.product(*map(list, each)):
        yield tuple(itertools.chain(*chosen))


class Remembered[T]:
    """What an iterator gives, for whoever goes through it again. Nothing is worked out before somebody gets that far."""

    def __init__(self, source: Iterator[T]) -> None:
        self.source, self.found = source, list[T]()

    def __iter__(self) -> Iterator[T]:
        for i in itertools.count():
            if i == len(self.found):
                try:
                    self.found.append(next(self.source))
                except StopIteration:
                    return
            yield self.found[i]


@once
def all_ways(o: Ontology, tests: tuple[Entry, ...]) -> Remembered[tuple[Condition, ...]]:
    return Remembered(ways(o, tests))


@once
def roles_in(o: Ontology, parts: tuple[Entry, ...]) -> tuple[str, ...]:
    """Everyone in a scene that what these say can depend on."""
    roles = {"Self"} | {role for part in reached(o, parts) for role in (part.get("of"), part.get("about"), part.get("newness")) if role}
    return tuple(sorted(roles | ({"Doer", "Other"} if "Partner" in roles else set())))


def ways_of(o: Ontology, test: Entry, so: bool) -> Iterator[tuple[Condition, ...]]:
    if name := test.get("circumstance"):
        yield from ways(o, o.entry(name)["onlyWhen"], so)
    elif test.get("anyOf") or test.get("noneOf"):
        wanted = so if test.get("anyOf") else not so
        each = [list(ways_of(o, inner, wanted)) for inner in test.get("anyOf") or test.get("noneOf")]
        if wanted:
            yield from itertools.chain(*each)
        else:
            yield from (tuple(itertools.chain(*chosen)) for chosen in itertools.product(*each))
    elif test.get("duringStage"):
        yield (Condition("duringStage", test["duringStage"], so=so),)
    elif test.get("nearItsEnd") is not None:
        yield (Condition("nearItsEnd", "the end of its life", so=so == test["nearItsEnd"]),)
    else:
        kind = "quantity" if test.get("quantity") else "expects"
        name, role = test[kind], test["of"] if kind == "quantity" else test["about"]
        kind = "firsthand" if test.get("firsthand") else kind
        toward = test["about"] if kind == "quantity" else None
        low, high = test["atLeast"], test["below"]
        # Just above the most there may be, because the upper end of a range is not included.
        most_allowed = None if test.get("atMost") is None else math.nextafter(test["atMost"], math.inf)
        if so:
            levels = Condition(kind, name, role, -math.inf if low is None else low, math.inf if high is None else high, toward=toward)
            asked = () if (low, high) == (None, None) else (levels,)
            yield asked if most_allowed is None else (*asked, Condition("atMost", name, role, high=most_allowed, toward=toward))
            return
        if most_allowed is not None:
            yield (Condition("atMost", name, role, low=most_allowed, toward=toward),)
        if low is not None:
            yield (Condition(kind, name, role, high=low, toward=toward),)
        if high is not None:
            yield (Condition(kind, name, role, low=high, toward=toward),)
        yield (Condition(kind, name, role, so=False, toward=toward),)


def seen_by(role: str, conditions: Iterable[Condition]) -> tuple[Condition, ...]:
    """The same conditions, with Self written as the role it has, and Partner as that of whoever it is with."""
    roles = {"Self": role, "Partner": WITH[role]}
    return tuple(replace(c, role=roles.get(c.role, c.role), toward=roles.get(c.toward or "", c.toward)) for c in conditions)


# ---- What can happen ----


@dataclass(frozen=True)
class Scene:
    """Who is involved, by role: which individual, and what it is (Creature, Egg, Guest, Caretaker, or a kind of thing, place or home).

    Self and Doer can be one and the same. `ages` are those Self can have. `body` is what is certain of how Self has grown: nothing when
    it is None, that it is nothing special when it is PLAIN, and otherwise the reading of its body that is as high as it can be.
    """

    who: dict[str, tuple[str, str]]
    ages: tuple[float, float] = FOREVER
    body: str | None = None

    def seat(self, role: str) -> str:
        """The role itself, and for Partner that of whoever Self is with. Somebody who is neither Doer nor Other is with nobody, and so is
        a creature that does something to a caretaker: that one is with it only in what they do themselves."""
        if role != "Partner":
            return role
        me = self.who["Self"][0]
        alone = me == "Doer" and "Other" in self.who and self.who["Other"][1] == "Caretaker"
        return "nobody" if alone else WITH.get(me, "nobody")

    def kind(self, role: str) -> str | None:
        return self.who[self.seat(role)][1] if self.seat(role) in self.who else None

    def of(self, role: str) -> Scene:
        """The same scene, with Self in this role."""
        return Scene({**self.who, "Self": self.who[role]})


PLAIN = ""


@dataclass(frozen=True)
class Exposure:
    """One way in which a signal can reach someone. Self in the scene is whoever receives it."""

    signal: str
    emitter: str
    to: str
    scene: Scene
    uses: frozenset[str]  # the dimensions its level depends on


def as_it_is[**P, T](work: Callable[P, T]) -> Callable[P, T]:
    """Works something out once for what is asked of a Reach, until something more can happen there."""

    @functools.wraps(work)
    def known(*about: P.args, **more: P.kwargs) -> T:
        can: Any = about[0]
        asked = (work, *about[1:], *more.items()) if more else (work, *about[1:])
        try:
            return can.answers_by_now[asked]
        except KeyError:
            answer = can.answers_by_now[asked] = work(*about, **more)
            return answer

    return known


@dataclass
class Reach:
    """What can ever happen, starting from what is new with nothing learned."""

    o: Ontology
    levels: dict[tuple[str, str], tuple[float, float]] = field(default_factory=dict)  # by kind and quantity: lowest and highest
    # One exposure for all that differ in nothing but which place they are in, except where something goes by that
    examples: list[Exposure] = field(default_factory=list)
    done: dict[str, list[Scene]] = field(default_factory=dict)  # by action: the scenes in which it can start
    # Dimension, side, and what it can be expected of: a sort, or "firsthand" and the kind of partner it was lived through with
    expected: set[tuple[str, str, str]] = field(default_factory=set)
    acting: set[str] = field(default_factory=set)  # influences
    # See `as_it_is`. Whatever changes levels, received, partners or expected empties it.
    answers_by_now: dict[tuple[Any, ...], Any] = field(default_factory=dict, repr=False)
    _scenes: dict[Entry, list[Scene]] = field(default_factory=dict, repr=False)

    def __post_init__(self) -> None:
        self.things = [kind.name for kind in self.o.all("ThingKindDefinition")]
        self.places = [kind.name for kind in self.o.all("PlaceKindDefinition")]
        self.homes = [kind.name for kind in self.o.all("HomeKindDefinition")]
        self.passages = self.o.all("PassageKindDefinition")
        self.place_matters = asks_of_places(self.o)
        # The signals of which something asks in what place they were felt
        self.placed = {
            influence["cause"]
            for influence in self.o.all("InfluenceDefinition")
            if "Place" in roles_in(self.o, (*influence["onlyWhen"], *influence["scaledBy"]))
        }
        self._start()
        size = None
        while size != (size := self.size()):
            self._hatch()
            self._emit()
            self._push()
            self._learn()

    def size(self) -> tuple[float, int, int, int]:
        """How much can happen by what is known so far. It only ever grows."""
        levels = sum(high - low for low, high in self.levels.values())
        return levels, len(self.examples), len(self.expected), sum(map(len, self.partners.values()))

    @functools.cached_property
    def exposures(self) -> list[Exposure]:
        """Every way in which any signal can reach anyone, in every place."""
        found = self._cycles()
        for d, emission, scene, uses in self.given:
            receivers = [receiver for one in self.somewhere(d, scene) for receiver in self._receivers(emission["to"], one)]
            found += [Exposure(emission["signal"], d.name, emission["to"], receiver, uses) for receiver in receivers]
        return found if self.place_matters else list({self._wherever(e): e for e in reversed(found)}.values())[::-1]

    def _now(self, kind: str, quantity: str, low: float, high: float) -> None:
        """What a level can be by now."""
        if self.levels.get((kind, quantity)) != (low, high):
            self.levels[kind, quantity] = (low, high)
            self.answers_by_now.clear()

    # ---- Asking ----

    @as_it_is
    def range(self, kind: str | None, quantity: str) -> tuple[float, float] | None:
        """The lowest and highest level it can have, or None when it has no such thing."""
        if kind is None:
            return None
        if kind == "Guest":
            shows = is_a(self.o, quantity, "Trait") or (is_a(self.o, quantity, "State") and self.o.entry(quantity)["visible"])
            return (0.0, 1.0) if shows else None
        if is_a(self.o, quantity, "Gene"):
            return (0.0, 1.0) if kind in CREATURES and quantity in self.carried else None
        if is_a(self.o, quantity, "Signal"):
            return (0.0, 1.0 if (kind, quantity) in self.received else 0.0)
        if is_a(self.o, quantity, "Reading"):
            reading = self.o.entry(quantity)
            if (amount := self.amount(kind, quantity)) is None:
                return None
            stopped = any(self.vanishes(factor, Scene({"Self": ("Self", kind)})) for factor in reading["scaledBy"])
            return (0.0, 0.0 if stopped else min(1.0, amount / reading["fullAt"]))
        return self.levels.get((kind, quantity))

    @as_it_is
    def amount(self, kind: str, name: str) -> float | None:
        """The most a reading can come to for one of a kind before it is made a level, or None when it says nothing about that kind."""
        reading, owner = self.o.entry(name), owner_of(self.o, name)
        reckoned = reading["reckonedFrom"]
        if reckoned.cls.name in OF_A_GROUP or kind == GROUP:
            most_there_is = {"GroupSize": math.inf, "ShareGot": 1.0}.get(reckoned.cls.name)
            return most_there_is if kind in (*CREATURES, GROUP) else None
        if kind == "Guest" or (owner is not None and self.owner(kind) != owner):
            return None
        if reckoned.cls.name == "HeadCount":
            within, asked = reckoned["within"], set(reckoned["needsAffordance"])
            if (kind in self.homes and within != "Home") or (kind in self.places and within == "Thing"):
                return None
            countable = reckoned["includes"] != ("Things",) or any(asked <= self.affords(thing) for thing in self.things)
            return math.inf if countable else 0.0
        if reckoned.cls.name == "BetweenTwo":
            return max((most for most in (self.between(kind, name, other) for other in PARTNERS) if most is not None), default=None)
        if reckoned.cls.name == "Age":
            return None if kind == "Egg" and reckoned["ageSince"] == "Hatching" else math.inf
        if reckoned.cls.name == "Ratio":
            portion = self.amount(kind, reckoned["portion"]) if is_a(self.o, reckoned["portion"], "Reading") else None
            portion = portion if portion is not None else (self.range(kind, reckoned["portion"]) or (0.0, 0.0))[1]
            return most(self.o, reading) if portion > 0 else reckoned["whenNone"]
        if self.where_never(reckoned["where"], kind) or any(test.get("bodyItself") for test in reckoned["where"]):
            return 0.0  # no part is like that, and no reading gathers the body itself
        measures = [self.levels.get((kind, channel), (0.0, 0.0))[1] for channel in reckoned["multiplies"]]
        return most(self.o, reading, fullest=math.prod(measures)) if all(measures) else 0.0

    def between(self, kind: str | None, name: str, other: str | None) -> float | None:
        """The most a reading of what is between two can come to toward one of some kind, or None when there never is any."""
        reckoned = self.o.entry(name)["reckonedFrom"]
        if kind != "Creature" or other not in self.partners["Bond" if reckoned["tie"] == "Partners" else "Known"]:
            return None
        if reckoned["tie"] in ("Awaited", "WalkedOn") and other != "Caretaker":
            return None  # nobody else comes and goes
        cares = reckoned["caredFor"] is None or (reckoned["caredFor"], "Good", f"firsthand {other}") in self.expected
        return math.inf if cares else 0.0

    def least(self, kind: str, name: str) -> float:
        """The least it can come to. A home is only asked with somebody on the way in, so if all of those count there is one."""
        includes = self.o.entry(name)["reckonedFrom"].get("includes") or ()
        return 1.0 if kind in self.homes and {"Hatched", "Eggs", "Reserved"} <= set(includes) else 0.0

    def affords(self, kind: str) -> set[str]:
        return set(self.o.entry(kind)["offersAffordance"])

    def owner(self, kind: str) -> str:
        return "Creature" if kind in CREATURES else "Home" if kind in self.homes else self.sort(kind)

    @functools.cached_property
    def begun(self) -> set[str | None]:
        """The regions founders' parts begin on, and None for a body with a shape of its own."""
        return {root(sprout, others)["onRegion"] for sprout, others in founding(self.o)}

    @as_it_is
    def where_never(self, tests: tuple[Entry, ...], kind: str, undecided: bool = False) -> str | None:
        """Why no part of any body can pass all of these, or None when one can."""
        begun = self.begun
        gone = {test["wentToward"] for test in tests if test.get("wentToward")}
        regions = {test["growsFrom"] for test in tests if test.get("growsFrom")}
        itself = {test["bodyItself"] for test in tests if test.get("bodyItself") is not None}
        if True in itself and (gone or regions or False in itself):
            return "the body itself is on no region and goes no way, and no part on it is that"
        if True in itself and None not in begun:
            return "no body here has a shape of its own"
        if gone and undecided:
            return f"a part that went {sorted(gone)[0]} is decided, and nothing speaks for a direction in it any more"
        if len(gone) > 1 or len(regions) > 1:
            return f"no part is both {' and '.join(sorted(gone if len(gone) > 1 else regions))}"
        if missing := sorted(regions - begun):
            return f"nothing ever grows from {missing[0]}"
        for test in (test for test in tests if test.get("channel")):
            low, high = self.levels.get((kind, test["channel"]), (0.0, -1.0))
            if high < (test["atLeast"] or 0.0) or (test["below"] is not None and low >= test["below"]):
                return f"no part can have {test['channel']} like that"
        return None

    def expects(self, dimension: str, side: str, kind: str | None) -> bool:
        return (dimension, side, self.sort(kind)) in self.expected

    def sort(self, kind: str | None) -> str | None:
        """What something is to whoever learns about it: a Thing, a Place, an Agent, or the Action itself."""
        if kind is None or kind in self.things or kind in self.places:
            return kind and ("Thing" if kind in self.things else "Place")
        return "Action" if is_a(self.o, kind, "Action") or is_a(self.o, kind, "Happening") else "Agent"

    def obstacle(self, tests: Iterable[Entry], scene: Scene) -> str | None:
        """Why these tests can never all pass in this scene, or None when they can."""
        tests = tuple(tests)
        return self._obstacle(tests, *self._concerned(tests, scene))

    def _concerned(self, parts: tuple[Entry, ...], scene: Scene) -> tuple[tuple[Any, ...], tuple[float, float], str | None]:
        """All of a scene that what these say can depend on, as something that can be looked up."""
        return tuple((role, scene.who[role]) for role in roles_in(self.o, parts) if role in scene.who), scene.ages, scene.body

    @as_it_is
    def _obstacle(self, tests: tuple[Entry, ...], who: tuple[Any, ...], ages: tuple[float, float], body: str | None) -> str | None:
        return self.first_obstacle(all_ways(self.o, tests), Scene(dict(who), ages, body))

    def first_obstacle(self, options: Iterable[tuple[Condition, ...]], scene: Scene) -> str | None:
        first = None
        for conditions in options:
            problem = self._contradiction(conditions, scene)
            if problem is None:
                return None
            first = first or problem
        return first or "nothing could make it so"

    def _contradiction(self, conditions: tuple[Condition, ...], scene: Scene) -> str | None:
        ranges: dict[tuple[str, str, str], tuple[float, float]] = {}
        for c in conditions:
            if c.kind in TIMES:
                continue
            individual, kind = scene.who.get(scene.seat(c.role), (c.role, None))
            if c.toward is not None:
                individual, most_there_is = f"{individual} toward {c.toward}", self.toward(scene, c.role, c.name, c.toward)
                can = None if most_there_is is None else (0.0, most_there_is if c.kind == "atMost" else min(1.0, most_there_is))
            elif c.kind == "quantity":
                can = self.range_in(scene, c.role, c.name)
            elif c.kind == "atMost":
                can = None if kind is None or (amount := self.amount(kind, c.name)) is None else (self.least(kind, c.name), amount)
            else:
                can = self._expectations(c.name, scene, c.role, c.kind == "firsthand")
            if not c.so:
                if can is not None and not is_between_two(self.o, c.name):  # two never have to have anything to do with each other
                    return f"its {c.role} always has {c.name}"
                continue
            if can is None:
                return f"{kind or c.role} has no {c.name}"
            low, high = ranges.get((c.kind, individual, c.name), (-math.inf, math.inf))
            low, high = ranges[c.kind, individual, c.name] = (max(low, c.low), min(high, c.high))
            if low >= high:
                return f"{c.name} can't be at least {low:g} and below {high:g} at once"
            if can[1] < low:
                return f"nothing can raise {c.name} to {low:g}{', which it only ever comes near' if low == 1 > can[1] > 0.99 else ''}"
            if can[0] >= high:
                return f"nothing can bring {c.name} below {high:g}"
        for individual in {individual for _, individual, _ in ranges}:
            asked = {name: low for (kind, who, name), (low, _) in ranges.items() if (kind, who) == ("quantity", individual)}
            if reason := crowded_out(self.o, raw_amounts(self.o, asked)):
                return reason
        return self._untimely(conditions, scene)

    def range_in(self, scene: Scene, role: str, quantity: str) -> tuple[float, float] | None:
        """The same as range, for whoever has a role in a scene, with what is certain there about Self's body."""
        can = self.range(scene.kind(role), quantity)
        of_self = role in scene.who and scene.who[role][0] == scene.who["Self"][0]
        if can is None or scene.body is None or not of_self or not is_of_body(self.o, quantity):
            return can
        return (0.0, 0.0) if scene.body == PLAIN else (can[1], can[1]) if scene.body == quantity else can

    def toward(self, scene: Scene, role: str, name: str, other: str) -> float | None:
        """The most that somebody in a scene can have of a reading toward another in it."""
        role, other = scene.seat(role), scene.seat(other)
        if role not in scene.who or other not in scene.who or scene.who[role][0] == scene.who[other][0]:
            return None
        return self.between(scene.kind(role), name, scene.kind(other))

    def _expectations(self, dimension: str, scene: Scene, role: str, firsthand: bool) -> tuple[float, float] | None:
        kind = scene.kind(role)
        if kind is None or scene.kind("Self") == "Guest":
            return None  # what a guest expects is known only in its own world
        if scene.who[scene.seat(role)][0] == scene.who["Self"][0]:
            return (0.0, 0.0)  # nobody ever learns to expect anything of themselves
        what = f"firsthand {kind}" if firsthand else self.sort(kind)
        # However much speaks for something, a little doubt is left, so nothing is ever expected quite surely.
        nearly = math.nextafter(1.0, 0.0)
        return tuple(way * nearly if (dimension, side, what) in self.expected else 0.0 for side, way in (("Bad", -1), ("Good", 1)))

    def _untimely(self, conditions: tuple[Condition, ...], scene: Scene) -> str | None:
        """What stops someone from being in these stages, and near the end of their life or not, all at one age."""
        stages = [c for c in conditions if c.kind in TIMES]
        for role in dict.fromkeys(["Self", *(c.role for c in stages)]):
            mine, kind = [c for c in stages if c.role == role], scene.kind(role)
            # Everything holds from some age up to another, so if they all hold at all, they do at the moment one of them begins.
            spans = [(self._span(c.name, kind), c.so) if c.kind == "duringStage" else (self._last_days(kind, c.so), True) for c in mine]
            if role in scene.who and scene.who[role][0] == scene.who["Self"][0]:
                spans.append((scene.ages, True))
            moments = [0.0, *(moment for span, _ in spans for moment in span if moment < math.inf)]
            if not any(all((begins <= moment < ends) == so for (begins, ends), so in spans) for moment in moments):
                names = sorted({c.name for c in mine})
                return f"there is no age at which it could{', with ' if names else ''}{' and '.join(names)}"
        return None

    def _span(self, stage: str, kind: str | None) -> tuple[float, float]:
        """The ages between which somebody is in a stage. An egg is never in one that counts from Hatching, nor the hatched in others."""
        entry = self.o.entry(stage)
        if kind != ("Egg" if entry["countsFrom"] == "Beginning" else "Creature"):
            return NEVER
        return entry["startsAtDay"], math.inf if entry["endsAtDay"] is None else entry["endsAtDay"]

    def _last_days(self, kind: str | None, near: bool) -> tuple[float, float]:
        """The ages at which somebody can be near the end of their life, or can still not be: how long a life is differs."""
        lives = self.o.all("OldAgeDefinition") if kind == "Creature" else []
        first = min((age["fullLifeDays"] - age["nearDays"] for age in lives), default=math.inf)
        last = max(
            (age["fullLifeDays"] - age["nearDays"] + sum(more["moreDays"] for more in age["longerBy"]) for age in lives), default=math.inf
        )
        return (max(0.0, first), math.inf) if near else (0.0, max(0.0, last))

    def vanishes(self, factor: Entry, scene: Scene) -> bool:
        """Whether a factor is always 0, so that what it makes smaller is never there."""
        if factor.get("expects"):
            return not factor["inverted"] and not self.is_ever_expected(factor, scene)
        if factor.get("howWellOr") is not None or factor.get("newness"):
            return False  # everything is new once, and nothing ever becomes quite known
        if factor["about"] is not None:
            return not factor["inverted"] and not self.toward(scene, "Self", factor["quantity"], factor["about"])
        low, high = self.range_in(scene, factor["of"], factor["quantity"]) or (0.0, 0.0)
        return low >= 1 if factor["inverted"] else high <= 0

    def is_ever_expected(self, factor: Entry, scene: Scene) -> bool:
        low, high = self._expectations(factor["expects"], scene, factor["about"], factor["firsthand"]) or (0.0, 0.0)
        return high > 0 if factor["side"] == "Good" else low < 0

    def hindrance(self, part: Entry, scene: Scene) -> str | None:
        """Why an influence or an emission can never do anything in this scene, or None when it can."""
        return self._hindrance(part, *self._concerned((part,), scene))

    @as_it_is
    def _hindrance(self, part: Entry, who: tuple[Any, ...], ages: tuple[float, float], body: str | None) -> str | None:
        scene = Scene(dict(who), ages, body)
        if part.get("effect"):
            kind = scene.kind("Self")
            if kind in CREATURES and kind not in PHASES[part["during"]]:
                return f"it is only for {part['during']}"
            if part["where"] and (reason := self.where_never(part["where"], kind, is_a(self.o, part["effect"], "Direction"))):
                return reason
        if part.get("to") == "Next" and (reason := self.never_open()):
            return reason
        for factor in part["scaledBy"]:
            if self.vanishes(factor, scene):
                lacks = factor.get("quantity") and self.range(scene.kind(factor["of"]), factor["quantity"]) is None
                why = f", because {scene.kind(factor['of']) or factor['of']} has no {factor['quantity']}" if lacks else ""
                return f"{factor.label} is always 0{why}"
        return self.obstacle(part["onlyWhen"], scene)

    def never_open(self) -> str | None:
        """Why nothing ever gets from one place to the next, or None when it can."""
        if not self.passages:
            return "there is no kind of passage from one place to the next"
        opens = [kind["startsOpen"] for kind in self.passages] + [a["leavesOpen"] or 0.0 for a in self.o.all("ActionDefinition")]
        return None if any(opens) else "every passage begins shut, and nothing opens one"

    def scenes_for(self, influence: Entry, ages: tuple[float, float] = FOREVER, body: str | None = None) -> list[Scene]:
        """Every scene in which an influence's cause can be there for something that has its effect, while that can still change."""
        effect = influence["effect"]
        if is_a(self.o, effect, "Direction"):
            owners = set(CREATURES) if any(True for _ in founding(self.o)) else set()
        else:
            owners = {kind for kind, name in self.levels if name == effect}
        if is_a(self.o, influence["cause"], "Signal"):
            scenes = [e.scene for e in self.felt.get(influence["cause"], ()) if e.scene.kind("Self") in owners]
        else:
            there = [kind for kind in sorted(owners) if self._pushes_at_all(influence, self.range(kind, influence["cause"]))]
            scenes = [Scene({"Self": ("Self", kind)}) for kind in there]
        open_ages = {kind: changeable_during(self.o, effect, kind) for kind in owners}
        lives = [(scene, open_ages[scene.kind("Self")]) for scene in scenes]
        return [Scene(scene.who, (max(span[0], ages[0]), min(span[1], ages[1])), body) for scene, span in lives]

    def _pushes_at_all(self, influence: Entry, can: tuple[float, float] | None) -> bool:
        return can is not None and (goes_both_ways(self.o, influence) or can[1] > 0)

    def acts(self, influence: Entry, ages: tuple[float, float], body: str | None = None) -> bool:
        return any(self.hindrance(influence, scene) is None for scene in self.scenes_for(influence, ages, body))

    # ---- Growing ----

    def _start(self) -> None:
        self.carried = {allele["gene"] for s, _, _ in sorts_of_founder(self.o) for b in s["foundsWith"] for allele in b["foundsAlleles"]}
        named = {start["state"] for species in self.o.all("SpeciesDefinition") for start in species["startsWith"]}
        for quantity in self.o.all("StateDefinition") + self.o.all("TraitDefinition"):
            if quantity.get("describes") in (None, "Creature") and (quantity.name in named or not quantity.get("onlyIfNamed")):
                for kind in PHASES[quantity.get("during") or "Both"]:
                    self._begin(kind, quantity, quantity["startingLevel"])
        for start in (start for species in self.o.all("SpeciesDefinition") for start in species["startsWith"]):
            for kind in PHASES[self.o.entry(start["state"])["during"]]:
                low, high = self.levels[kind, start["state"]]
                self._now(kind, start["state"], min(low, start["level"]), max(high, start["level"]))
        grown, starts = inherited(self.o), own_starts(self.o)
        for channel in (c for c in self.o.all("GrowthChannelDefinition") if c.name in grown):
            there = {*grown[channel.name], channel["startingLevel"], *starts.get(channel.name, ())}
            for kind in CREATURES:  # a part goes from where it starts toward what its sprout says
                self._now(kind, channel.name, min(there), max(there))
        for kind in self.o.all("ThingKindDefinition") + self.o.all("PlaceKindDefinition"):
            for start in kind["startsWith"]:
                self._begin(kind.name, self.o.entry(start["state"]), start["level"])
        self.received: set[tuple[str, str]] = set()
        self.felt: dict[str, list[Exposure]] = {}  # the examples, by signal
        self.partners: dict[str, set[str]] = {"Known": set(), "Bond": set()}

    def _begin(self, kind: str, quantity: Entry, level: float) -> None:
        """A level starts somewhere and drifts to where it rests, so everything between those can be."""
        rest = level if quantity["restingLevel"] is None else quantity["restingLevel"]
        self._now(kind, quantity.name, min(level, rest), max(level, rest))

    def _hatch(self) -> None:
        """Whatever an egg can become is there as it hatches."""
        for (kind, name), (low, high) in list(self.levels.items()):
            if kind == "Egg" and ("Creature", name) in self.levels:
                before = self.levels["Creature", name]
                self._now("Creature", name, min(low, before[0]), max(high, before[1]))

    def scenes_of(self, d: Entry) -> list[Scene]:
        """Everyone who could take part in a definition's emissions and tests, whether or not those can pass."""
        if d not in self._scenes:
            self._scenes[d] = self._scenes_of(d)
        return self._scenes[d]

    def _scenes_of(self, d: Entry) -> list[Scene]:
        if d.cls.name == "ActionDefinition":
            return self._action_scenes(d)
        places = [{"Place": ("Place", place)} for place in self.places]
        if d.cls.name == "HappeningDefinition" and (day := (d["comesOn"] or {}).get("dayOf")):
            who = {"Doer": ("Doer", "Creature"), "Self": ("Doer", "Creature")}
            # A caretaker never dies. Of somebody elsewhere their home says so, if they were ever a partner of somebody here.
            others = {"Hatched": [], "Met": ["Creature", "Caretaker", "Guest"], "Lost": ["Creature", "Guest"]}[day]
            withs = [{"Other": ("Other", other)} for other in others] or [{}]
            return [Scene({**place, **who, **other}) for place in places for other in withs]
        if d.cls.name == "HappeningDefinition":
            return [Scene({**place, "Self": place["Place"]}) for place in places]
        if d.cls.name == "ThingKindDefinition":
            return [Scene({**place, "Thing": ("Thing", d.name), "Self": ("Thing", d.name)}) for place in places]
        if d.cls.name == "PlaceKindDefinition":
            return [self._place(d.name)]
        if d.cls.name == "HomeKindDefinition":  # a player can add others, whose climate is the same
            return [self._place(place) for place in d["opensWith"]]
        # An illness, or a way of life, which is for all who have hatched.
        return [Scene({"Doer": ("Doer", kind), "Self": ("Doer", kind)}) for kind in PHASES[d.get("during") or "Hatched"]]

    def _action_scenes(self, action: Entry) -> list[Scene]:
        can_be = {"Other": [SORTS[kind] for kind in action["otherIs"]]}
        for role, key in (("Thing", "needsAffordance"), ("Tool", "toolNeedsAffordance"), ("Place", "placeNeedsAffordance")):
            kinds = self.places if role == "Place" else self.things
            can_be[role] = [kind for kind in kinds if set(action[key]) <= self.affords(kind)]
        roles = [role for role in can_be if role in action["involves"]]
        # Where its doer is matters only to an action that asks for it.
        around = ["Place"] if "Place" not in roles and self.asks_where(action) else []
        doers = PHASES[action["during"]] if action["performedBy"] == "Creature" else ["Caretaker"]
        scenes = []
        for doer, *kinds in itertools.product(doers, *(can_be[role] for role in roles + around)):
            others = {role: (role, kind) for role, kind in zip(roles + around, kinds)}
            scenes.append(Scene({"Self": ("Doer", doer), "Doer": ("Doer", doer), **others}))
        if "Guest" in action["otherIs"]:  # then a guest can do it with ours as well
            besides = [role for role in roles if role != "Other"] + around
            for kind, *kinds in itertools.product(doers, *(can_be[role] for role in besides)):
                others = {role: (role, one) for role, one in zip(besides, kinds)}
                scenes.append(Scene({"Self": ("Doer", "Guest"), "Doer": ("Doer", "Guest"), "Other": ("Other", kind), **others}))
        return scenes

    def asks_where(self, action: Entry) -> bool:
        """Whether anything about an action depends on the place its doer is in."""
        if action["placeNeedsAffordance"] or any(emission["to"] == "Place" for emission in action["emits"]):
            return True
        parts = reached(self.o, tuple(part for name in scopes(self.o, action) for part in parts_in(action, name)))
        return any("Place" in (part.get("of"), part.get("about")) for part in parts)

    def somewhere(self, d: Entry, scene: Scene) -> list[Scene]:
        """The scene as an exposure remembers it. What is done is done in some place, and whoever feels it can come to think well of that.
        As long as nothing asks, it makes no difference which. Whoever a day reminds somebody of has no part in it."""
        if d.cls.name == "HappeningDefinition":
            return [replace(scene, who={role: who for role, who in scene.who.items() if role != "Other"})]
        if d.cls.name != "ActionDefinition" or "Place" in scene.who or not self.place_matters:
            return [scene]
        return [replace(scene, who={**scene.who, "Place": ("Place", place)}) for place in self.places] or [scene]

    def _cycles(self) -> list[Exposure]:
        cycles = self.o.all("CycleDefinition")
        return [
            Exposure(cycle["signal"], cycle.name, "Places", self._place(place), frozenset()) for cycle in cycles for place in self.places
        ]

    def _emit(self) -> None:
        self.done = {}
        self.given: list[tuple[Entry, Entry, Scene, frozenset[str]]] = []  # what is given off, by whom, in which scene, and what it goes by
        for d in self.o.all("Emitter"):
            needs = {"HappeningDefinition": "onlyWhen", "ActionDefinition": "onlyWhen", "IllnessDefinition": "setsInWhen"}.get(d.cls.name)
            # Whether a guest can do something is for its own world to say.
            free = needs is None or not d[needs]
            scenes = [
                scene for scene in self.scenes_of(d) if free or scene.kind("Self") == "Guest" or self.obstacle(d[needs], scene) is None
            ]
            if d.get("answers"):
                scenes = [scene for scene in scenes if self.nobody_gives_it(d, scene) is None]
            self.done[d.name] = scenes
            for emission, scene in itertools.product(d["emits"], scenes):
                if emission["level"] > 0 and self.hindrance(emission, scene) is None:
                    uses = expectations_in(self.o, (*emission["onlyWhen"], *emission["scaledBy"]))
                    self.given.append((d, emission, scene, uses))
        self.__dict__.pop("exposures", None)
        self.examples = self._examples()
        self.felt = {}
        for e in self.examples:
            self.felt.setdefault(e.signal, []).append(e)
        self.received = {(e.scene.kind("Self"), e.signal) for e in self.examples}
        self.answers_by_now.clear()
        self._meet()

    def nobody_gives_it(self, action: Entry, scene: Scene) -> str | None:
        """Why the sign that an action answers is never given to its doer by its Other, or None when it can be."""
        sign = self.o.entry(action["answers"])
        if sign["answeredWithinSeconds"] is None:
            return f"it answers {sign.name}, which nobody takes for a sign"
        for given in self.scenes_of(sign):
            if (given.kind("Doer"), given.kind("Other")) == (scene.kind("Other"), scene.kind("Doer")):
                if self.obstacle(sign["onlyWhen"], given) is None:
                    return None
        return f"it answers {sign.name}, which no {scene.kind('Other')} can ever do to a {scene.kind('Doer')}"

    def _examples(self) -> list[Exposure]:
        """The first of all exposures that differ in nothing but the place."""
        found = self._cycles()
        seen: set[tuple[object, ...]] = set()
        for d, emission, scene, uses in self.given:
            signal, to = emission["signal"], emission["to"]
            if signal in self.placed:
                receivers = [receiver for one in self.somewhere(d, scene) for receiver in self._receivers(to, one)]
                found += [Exposure(signal, d.name, to, receiver, uses) for receiver in receivers]
                continue
            # In another place the same is felt by the same, but for that place itself.
            besides = tuple(who for role, who in scene.who.items() if role != "Place" and who[0] != "Place")
            known = (d, emission, "Place" in scene.who, besides)
            here = self.somewhere(d, scene)
            if known in seen:
                here = here if to in ("Place", "Around") else []
            for i, one in enumerate(here):
                receivers = self._receivers(to, one)
                if i or known in seen:
                    receivers = [receiver for receiver in receivers if receiver.who["Self"][0] == "Place"]
                found += [Exposure(signal, d.name, to, receiver, uses) for receiver in receivers]
                if to not in ("Place", "Around"):
                    break
            seen.add(known)
        return found

    def _wherever(self, e: Exposure) -> tuple[object, ...]:
        """An exposure without the place it is felt in, unless that is what feels it. As long as nothing asks, one stands for all."""
        others = tuple((role, who) for role, who in sorted(e.scene.who.items()) if role != "Place" or e.scene.who["Self"][0] == "Place")
        return e.signal, e.emitter, e.to, e.uses, e.scene.body, others

    def _meet(self) -> None:
        """Whose company a creature can ever have, and whose partner it can become."""
        company = {signal.name for signal in self.o.all("SignalDefinition") if signal["makesUpForHours"] is not None}
        met = [e.scene for signal in company for e in self.felt.get(signal, ()) if e.scene.kind("Self") == "Creature"]
        self.partners["Known"] |= {scene.kind("Partner") for scene in met} & set(PARTNERS)
        for action in (action for action in self.o.all("ActionDefinition") if action["bond"] == "Begins"):
            for scene in self.done[action.name]:
                pair = (scene.kind("Doer"), scene.kind("Other"))
                found = {other for me, other in (pair, pair[::-1]) if me == "Creature" and other in PARTNERS}
                self.partners["Known"] |= found
                self.partners["Bond"] |= found
        self.answers_by_now.clear()

    def _place(self, kind: str) -> Scene:
        return Scene({"Place": ("Place", kind), "Self": ("Place", kind)})

    def _receivers(self, to: str, scene: Scene) -> list[Scene]:
        """The scene as each possible receiver sees it. A player can put any creature or thing inside, beside or with anything."""
        if to in scene.who:
            return [scene.of(to)] if scene.kind(to) != "Guest" else []
        if to in STANDING:  # anybody in it can do better than the others
            return [scene.of(role) for role in ("Doer", "Other") if scene.kind(role) == "Creature"]
        movable = [*CREATURES, *self.things]
        kinds = {
            "Things": self.things,
            "Places": self.places,
            "Holder": ["Creature"],
            **dict.fromkeys(("Inside", "Around", "Next"), movable),
        }
        seen = [Scene({**scene.who, "Self": ("Self", kind)}) for kind in kinds.get(to, CREATURES)]
        return [*seen, scene.of("Place")] if to == "Around" else seen

    def _push(self) -> None:
        for influence in self.o.all("InfluenceDefinition"):
            effect = influence["effect"]
            for scene in self.scenes_for(influence):
                if self.hindrance(influence, scene) is not None:
                    continue
                self.acting.add(influence.name)
                key = (scene.kind("Self"), effect)
                if key in self.levels:
                    low, high = self.levels[key]
                    self._now(*key, 0.0 if -1 in pushes(self.o, influence) else low, 1.0 if 1 in pushes(self.o, influence) else high)

    def _learn(self) -> None:
        """What can come to be expected good or bad, by pushes that didn't depend on an expectation themselves."""
        for dimension in self.o.all("DimensionDefinition"):
            state, delay = dimension["learnsFrom"], dimension["delay"]
            learners = [kind for kind in CREATURES if self.learns(dimension, kind)]
            answers = delay is not None and delay["signal"] is None
            traced = self.answers(learners) if answers else [e.scene for e in self.felt.get(delay["signal"], ())] if delay else []
            traced = [scene for scene in traced if scene.kind("Self") in learners]
            if traced and delay["uneventful"] > 0:
                self._expect(dimension, "Good", traced)
            for influence in self.o.all("InfluenceDefinition"):
                if influence["effect"] != state or influence.name not in self.acting:
                    continue
                used = expectations_in(self.o, (*influence["onlyWhen"], *influence["scaledBy"]))
                felt = [
                    e.scene
                    for e in self.felt.get(influence["cause"], ())
                    if e.scene.kind("Self") in learners
                    and not any(self.o.entry(name)["learnsFrom"] == state for name in used | e.uses)
                    and self.hindrance(influence, e.scene) is None
                ]
                plain = not any(self.o.entry(name)["learnsFrom"] == state for name in used)
                # What comes of an answer comes from somebody else. What it does itself never praises it.
                plain = plain and (not answers or any(scene.kind("Doer") and scene.who["Self"][0] != "Doer" for scene in felt))
                for way in pushes(self.o, influence):
                    side = "Good" if (way > 0) == (dimension["goodWhen"] == "Rises") else "Bad"
                    self._expect(dimension, side, (traced if plain else []) if delay else felt)

    def answers(self, learners: list[str]) -> list[Scene]:
        """Everything a creature can do because of a sign: whatever it can do at all, once anything can be taken for one."""
        done = [scene for a in self.o.all("ActionDefinition") if a["performedBy"] == "Creature" for scene in self.done.get(a.name, ())]
        return [scene for scene in done if scene.kind("Self") in learners] if self.signs() else []

    @as_it_is
    def signs(self) -> list[str]:
        """Everything somebody can do that can be taken for a sign."""
        return [a.name for a in self.o.all("ActionDefinition") if a["answeredWithinSeconds"] is not None and self.done.get(a.name)]

    def learns(self, dimension: Entry, kind: str) -> bool:
        """Whether what makes a creature learn less, or look back less far, can ever leave anything."""
        factors = dimension["scaledBy"] + (dimension["delay"]["scaledBy"] if dimension["delay"] else ())
        return not any(self.vanishes(factor, Scene({"Self": ("Self", kind)})) for factor in factors)

    def _expect(self, dimension: Entry, side: str, scenes: list[Scene]) -> None:
        known = len(self.expected)
        for scene, credited in itertools.product(scenes, dimension["credits"]):
            if credited == "Action":
                self.expected.add((dimension.name, side, "Action"))
            elif credited == "Answer":
                if self.signs() and scene.who["Self"][0] == "Doer":
                    self.expected.add((dimension.name, side, "Answer"))
            elif role := creditor(scene, credited):
                self.expected.add((dimension.name, side, self.sort(scene.kind(role))))
                if role == creditor(scene, "Partner"):
                    self.expected.add((dimension.name, side, f"firsthand {scene.kind(role)}"))
        if len(self.expected) > known:
            self.answers_by_now.clear()


def asks_of_places(o: Ontology) -> bool:
    """Whether anything that a signal does depends on the place it was felt in, or teaches something about that."""
    if any("Place" in dimension["credits"] for dimension in o.all("DimensionDefinition")):
        return True
    felt = [part for i in o.all("InfluenceDefinition") for part in reached(o, (*i["onlyWhen"], *i["scaledBy"]))]
    return any("Place" in (part.get("of"), part.get("about")) for part in felt)


def raw_amounts(o: Ontology, levels: dict[str, float]) -> dict[str, float]:
    """What the readings among these quantities come to at least, before they are made levels. What scales a level never makes it larger."""
    return {name: low * o.entry(name)["fullAt"] for name, low in levels.items() if low > 0 and is_a(o, name, "Reading")}


def creditor(scene: Scene, credited: str) -> str | None:
    """The role that gets the credit from Self, or None when nobody has it. Self never does, in whatever role."""
    me, role = scene.who["Self"][0], scene.seat(credited)
    return role if role in scene.who and scene.who[role][0] != me else None


def reach(o: Ontology) -> Reach:
    """What can ever happen, worked out once for each ontology that is loaded."""
    if not isinstance(known := o.__dict__.get("_reach"), Reach):
        known = o.__dict__["_reach"] = Reach(o)
    return known


# ---- Pushes ----


@once
def goes_both_ways(o: Ontology, influence: Entry) -> bool:
    return influence["responseCurve"] in {str(name) for name in o.schema.objects(LIFE.Curve, LIFE.goBothWays)}


@once
def pushes(o: Ontology, influence: Entry) -> frozenset[int]:
    """The ways it can push: up is 1, down is -1. Only a curve that goes both ways can turn its push around."""
    return frozenset({1, -1} if goes_both_ways(o, influence) else {sign(influence)})


def sign(influence: Entry) -> int:
    """Which way more of the cause moves the effect. That is so for every curve, because more never counts for less."""
    return 1 if influence["strength"] > 0 else -1


@once
def expectations_in(o: Ontology, parts: tuple[Entry, ...]) -> frozenset[str]:
    """The dimensions that what these say depends on: what they ask is expected, and what a reading counts only as far as it is."""
    found = list(reached(o, parts))
    read = {name for part in found if part.get("quantity") for name in behind(o, part["quantity"]) if is_a(o, name, "Reading")}
    cared = {o.entry(name)["reckonedFrom"].get("caredFor") for name in read}
    return frozenset({part["expects"] for part in found if part.get("expects")} | cared - {None})


def is_between_two(o: Ontology, quantity: str) -> bool:
    return is_a(o, quantity, "Reading") and o.entry(quantity)["reckonedFrom"].cls.name == "BetweenTwo"


@once
def is_of_body(o: Ontology, quantity: str) -> bool:
    """Whether something is worked out from the parts of a body, itself or through another reading."""
    return any(is_a(o, name, "Reading") and o.entry(name)["reckonedFrom"].get("gathers") for name in behind(o, quantity))


def window_of(o: Ontology, name: str) -> Entry | None:
    """The window a trait, channel or direction develops in. A state has none."""
    window = o.entry(name).get("developsDuring")
    return o.entry(window) if window else None


@once
def changeable_during(o: Ontology, name: str, kind: str = "Creature") -> tuple[float, float]:
    """The ages, in days, between which it can be pushed at all, in an egg or in a creature that has hatched.

    An egg's age counts from Beginning and that of the hatched from Hatching. How long someone was an egg is open, down to not at all
    for a founder, so a window that counts from Beginning can be open from the moment of hatching.
    """
    window = window_of(o, name)
    if window is None:
        return FOREVER
    opens, closes = window["opensAtDay"], window["closesAtDay"] if window["afterClosing"] == "Irreversible" else math.inf
    if window["countsFrom"] == "Hatching":
        return (opens, closes) if kind == "Creature" else NEVER
    return (0.0, closes) if kind == "Creature" else (opens, closes)


# ---- Everything can happen ----


def check_everything_can_happen(o: Ontology) -> list[str]:
    """Nothing is written down that could never happen: no signal, action, circumstance, push or test."""
    can = reach(o)
    problems = []
    given = {e.signal for e in can.examples}
    for signal in o.all("SignalDefinition"):
        if signal.name not in given and not signal["keptFor"]:
            problems.append(f"{at(o, signal.name)} can never reach anyone: {never_given(can, signal.name)}")
    for d in o.all("Emitter"):
        if not d["keptFor"]:
            problems += [f"{at(o, label)} {problem}" for label, problem in never(can, d)]
    for reading in (r for r in o.all("ReadingDefinition") if not r["keptFor"]):
        kinds = [*CREATURES, *can.things, *can.places, *can.homes]
        if not any((can.range(kind, reading.name) or (0.0, 0.0))[1] > 0 for kind in kinds):
            problems.append(f"{at(o, reading.name)} is always 0: nothing that can be or grow gives it anything")
    for circumstance in o.all("CircumstanceDefinition"):
        reason = common_obstacle(can, circumstance["onlyWhen"], everywhere(can, "Place" in roles_in(o, circumstance["onlyWhen"])))
        if reason and not circumstance["keptFor"] and circumstance.name not in ruled_out(o):
            problems.append(f"{at(o, circumstance.name)} can never be so: {reason}")
    for influence in o.all("InfluenceDefinition"):
        cause = influence["cause"]
        if influence.name in can.acting or influence["keptFor"] or (is_a(o, cause, "Signal") and cause not in given):
            continue
        scenes = can.scenes_for(influence)
        reason = can.hindrance(influence, scenes[0]) if scenes else f"nothing that has {influence['effect']} ever has {cause}"
        problems.append(f"{at(o, influence.name)} can never push anything: {reason}")
    regions = {place["region"] for core in o.all("CoreDefinition") for place in core["coreRegions"]}
    for expression in (e for e in o.all("ExpressionDefinition") if not e["keptFor"]):
        nowhere = expression["region"] and expression["region"] not in regions and f"no core has {expression['region']}"
        if reason := nowhere or can.where_never(expression["where"], "Creature"):
            problems.append(f"{at(o, expression.name)} can never be seen: {reason}")
    learned = {dimension for dimension, _, _ in can.expected}
    for dimension in o.all("DimensionDefinition"):
        if dimension.name not in learned and not dimension["keptFor"]:
            problems.append(
                f"{at(o, dimension.name)} can never be learned: no signal with anyone it credits pushes {dimension['learnsFrom']} "
                "without already depending on what is expected"
            )
    problems += [
        f"{at(o, label)} {problem}" for d in o.all("Definition") if not d.get("keptFor") for label, problem in never_expected(can, d)
    ]
    problems += [f"{at(o, p.name)} can never come about: {reason}" for p in o.all("PairingDefinition") for reason in never_pairs(can, p)]
    for policy in o.all("HomePolicyDefinition"):
        homes = [home for home in can.homes if o.entry(home)["policy"] == policy.name] or can.homes
        reason = common_obstacle(can, policy["admitWhen"], [Scene({"Self": ("Self", home)}) for home in homes])
        if policy["admitWhen"] and homes and reason:
            problems.append(f"{at(o, policy.name)} never lets anyone in: {reason}")
    return problems


def everywhere(can: Reach, in_every_place: bool) -> Iterator[Scene]:
    """Everyone in every scene there can be. It matters which place that is in only if somebody asks for it."""
    yield from (Scene({"Self": ("Self", kind)}) for kind in [*CREATURES, *can.things, *can.places, *can.homes])
    yield from (e.scene for e in (can.exposures if in_every_place else can.examples))
    yield from (scene.of(role) for scenes in can.done.values() for scene in scenes for role in scene.who)


def never_expected(can: Reach, d: Entry) -> Iterator[tuple[str, str]]:
    """The factors of a definition that go by what is expected of somebody or something, though nothing ever teaches a creature that. Such a
    factor is always nothing or, inverted, always full, and in neither case does it do what it says."""
    for name in scopes(can.o, d):
        factors = [part for part in reached(can.o, parts_in(d, name)) if part.cls.name == "ExpectationFactor"]
        for factor in factors:
            scenes = looked_at_in(can, d, name)
            if scenes and not any(can.is_ever_expected(factor, scene) for scene in scenes):
                what = f"{factor['side'].lower()} {factor['expects']} of a {factor['about']}{' firsthand' if factor['firsthand'] else ''}"
                yield (
                    factor.label,
                    f"goes by {what}, but nothing ever teaches a creature that, so it is always {'full' if factor['inverted'] else 'none'}",
                )


def looked_at_in(can: Reach, d: Entry, name: str) -> list[Scene]:
    """Everyone who could be involved when some field of a definition is read."""
    if d.cls.name == "InfluenceDefinition":
        return can.scenes_for(d)
    if name == "watchingScaledBy":
        whom = ("Creature", "Caretaker", "Guest")
        return [Scene({"Self": ("Self", "Creature"), "Doer": ("Doer", one), "Other": ("Other", two)}) for one in whom for two in whom]
    if is_a(can.o, d.name, "Action") or d.get("emits") is not None:
        return can.scenes_of(d)
    return [Scene({"Self": ("Self", "Creature")})]


def check_signs(o: Ontology) -> list[str]:
    """Whoever can take something for a sign can also find out what it is a sign for, and nothing is learned of answers nobody can give."""
    can, problems = reach(o), []
    credit = [d for d in o.all("DimensionDefinition") if "Answer" in d["credits"] and not d["keptFor"]]
    for action in (a for a in o.all("ActionDefinition") if a["answeredWithinSeconds"] is not None and not a["keptFor"]):
        if not credit:
            problems.append(
                f"{at(o, action.name)} can be taken for a sign, but no dimension credits an Answer, so nobody finds out what for"
            )
    for d in credit:
        if not any((d.name, side, "Answer") in can.expected for side in o.choices(LIFE.Side)):
            why = "nothing anybody does for a creature leads to that" if can.signs() else "nothing can be taken for a sign"
            problems.append(f"{at(o, d.name)} credits an Answer, but {why}")
    return problems


def never_given(can: Reach, signal: str) -> str:
    """Why a signal never gets to anyone here: what stands in the way of the first thing that would give it."""
    for d in can.o.all("Emitter"):
        for emission in (e for e in d["emits"] if e["signal"] == signal and can.done[d.name]):
            if reason := held_back(can, d, emission):
                return f"{emission.label} would give it off, but {reason}"
    return "nothing that can happen gives it off"


def held_back(can: Reach, d: Entry, emission: Entry) -> str | None:
    """Why an emission never reaches anyone here, or None when it does. What only a guest would feel is for its own world to say."""
    scenes = [scene for scene in can.done[d.name] if can._receivers(emission["to"], scene)]
    reasons = [can.hindrance(emission, scene) for scene in scenes]
    return reasons[0] if reasons and all(reasons) else None


def never_pairs(can: Reach, pairing: Entry) -> Iterator[str]:
    """Why two could never pair in one of the ways they are meant to."""
    for where in pairing["meetIn"]:
        other = {"Visit": "Guest", "Home": "Creature"}[where]
        played = [scene for name in pairing["play"] for scene in can.done[name] if scene.kind("Other") == other]
        if pairing["play"] and not played:
            yield f"nobody can ever do any of what it asks for with a {other}"
        asked = (*parts_in(pairing, "liking"), *pairing["alsoWhen"])
        if reason := can.obstacle(asked, Scene({"Self": ("Self", "Creature"), "Other": ("Other", other)})):
            yield reason


def never(can: Reach, d: Entry) -> Iterator[tuple[str, str]]:
    """What a definition that gives off signals says and can never do, with the reason."""
    scenes = can.scenes_of(d)
    if d.get("leavesOpen") is not None and not can.passages:
        yield d.name, f"can never be done: {can.never_open()}"
        return
    if d.cls.name == "ActionDefinition" and not can.done[d.name]:
        reason = common_obstacle(can, d["onlyWhen"], scenes) if scenes else "there is nothing to do it with"
        if not reason and d["answers"]:
            reason = can.nobody_gives_it(d, scenes[0])
        yield d.name, f"can never be done: {reason}"
        return
    others = [scene.of("Other") for scene in scenes if scene.kind("Other") not in (None, "Guest")]
    lists = {
        "HappeningDefinition": [("onlyWhen", scenes, "can never pass")],
        "ActionDefinition": [("endsWhen", scenes, "can never pass"), ("declinedWhen", others, "can never pass")],
        "ThingKindDefinition": [("goneWhen", scenes, "can never pass")],
        "IllnessDefinition": [("setsInWhen", scenes, "can never pass"), ("clearsWhen", scenes, "can never pass, so nobody recovers")],
    }
    for name, where, problem in lists.get(d.cls.name, []):
        if d[name] and (reason := common_obstacle(can, d[name], where)):
            yield f"{d.name}.{name}", f"{problem}: {reason}"
    for emission in d["emits"]:
        if emission["level"] <= 0:
            yield emission.label, "gives nothing off: its level is 0"
        elif reason := held_back(can, d, emission):
            yield emission.label, f"is never given off: {reason}"


def common_obstacle(can: Reach, tests: tuple[Entry, ...], scenes: Iterable[Scene]) -> str | None:
    """Why tests pass in none of these scenes, or None when they pass in one."""
    first = None
    for scene in scenes:
        reason = can.obstacle(tests, scene)
        if reason is None:
            return None
        first = first or reason
    return first or "nobody could be in it"


# ---- Nature and nurture ----


def touched_by(o: Ontology, starts: set[str], learned: bool) -> set[str]:
    """Everything that depends on any of these, through pushes, what makes those smaller, and what they need."""
    can = reach(o)
    found = set(starts)
    links = []
    for influence in (i for i in o.all("InfluenceDefinition") if i.name in can.acting):
        parts = list(reached(o, (*influence["onlyWhen"], *influence["scaledBy"])))
        named = {influence["cause"]} | {part.get("quantity") for part in parts} | {part.get("channel") for part in influence["where"]}
        needs = set().union(*(behind(o, name) for name in named - {None}))
        links.append((needs, learned and any(part.get("expects") for part in parts), influence["effect"]))
    while grown := {effect for needs, by_learning, effect in links if by_learning or needs & found} - found:
        found |= grown
    return found


@enforces("Game 3")
def check_nature_and_nurture(o: Ontology) -> list[str]:
    """What a body becomes depends both on what the creature inherited and on what happens to it."""
    # What a sprout leans toward is inherited, but it only has a say as far as the direction lets that count.
    leans = {name for name, (_, high) in inherited(o).items() if high > 0 and o.entry(name).get("leaningCounts") != 0}
    by_nature = touched_by(o, {gene.name for gene in o.all("GeneDefinition")} | leans, learned=False)
    felt = {e.signal for e in reach(o).examples if e.scene.kind("Self") in CREATURES}
    by_nurture = touched_by(o, felt, learned=True)
    problems = []
    for quantity in [t for t in o.all("TraitDefinition") if t["aspect"] == "Body"] + o.all("PartQuality"):
        if quantity["keptFor"]:
            continue
        if quantity.name not in by_nature:
            problems.append(f"{at(o, quantity.name)} is all nurture: nothing inherited has any influence on it")
        if quantity.name not in by_nurture:
            problems.append(f"{at(o, quantity.name)} is all nature: nothing that happens to a creature has any influence on it")
    return problems


@enforces("Game 4")
def check_character_can_change(o: Ontology) -> list[str]:
    """What happens to a creature can push its character either way at every age after its window has closed."""
    problems = []
    for trait in (t for t in o.all("TraitDefinition") if t["aspect"] == "Character" and not t["keptFor"]):
        window = o.entry(trait["developsDuring"])
        settled = window["closesAtDay"] or window["opensAtDay"]
        for way in (1, -1):
            influences = [i for i in o.all("InfluenceDefinition") if i["effect"] == trait.name and way in pushes(o, i) and varies(o, i)]
            stuck = next((when for when, ages, body in later_lives(o, settled) if not any_acts(o, influences, ages, body)), None)
            if stuck:
                problems.append(
                    f"{at(o, trait.name)} can't change for life: {stuck}, nothing that happens to a creature pushes it {WAY[way]}"
                )
    return problems


def any_acts(o: Ontology, influences: list[Entry], ages: tuple[float, float], body: str | None) -> bool:
    return any(reach(o).acts(influence, ages, body) for influence in influences)


def varies(o: Ontology, influence: Entry) -> bool:
    """Whether its cause can still change in a grown creature. Genes and locked traits can't."""
    cause = influence["cause"]
    return not is_a(o, cause, "Gene") and changeable_during(o, cause)[1] == math.inf


def later_lives(o: Ontology, settled: float) -> Iterator[tuple[str, tuple[float, float], str | None]]:
    """Every stage from an age on, with each sort of body a creature may have by then: any, a plain one, and one that is remarkable
    in one way."""
    after = [stage for stage in o.all("LifeStageDefinition") if stage["countsFrom"] == "Hatching"]
    for stage in sorted(after, key=lambda stage: stage["startsAtDay"]):
        ends = math.inf if stage["endsAtDay"] is None else stage["endsAtDay"]
        ages = (max(stage["startsAtDay"], settled), ends)
        if ages[0] >= ends:
            continue
        yield f"during {stage.name}", ages, None
        yield f"during {stage.name} with a plain body", ages, PLAIN
        for reading in (r for r in o.all("ReadingDefinition") if is_of_body(o, r.name)):
            yield f"during {stage.name} with all it can have of {reading.name}", ages, reading.name


# ---- Loops ----


def links_into(o: Ontology, influence: Entry) -> Iterator[tuple[str, int]]:
    """Every quantity of the same entity an influence depends on, with the way more of it moves the effect.

    A factor never turns a push around, but more of it means more or, inverted, less of that push. A test does the same at once.
    Expectations are left out: a push that used one teaches nothing, so they can't feed themselves. A reading stands for what it is
    worked out from.
    """
    for name, way in direct_links(o, influence):
        yield from ((source, way * part) for source, part in made_of(o, name))


def direct_links(o: Ontology, influence: Entry) -> Iterator[tuple[str, int]]:
    yield influence["cause"], sign(influence)
    ways_pushed = pushes(o, influence)
    for factor in influence["scaledBy"]:
        if factor.get("quantity") and factor["of"] == "Self":
            yield from ((factor["quantity"], -way if factor["inverted"] else way) for way in ways_pushed)
    for conditions in ways(o, influence["onlyWhen"]):
        for c in conditions:
            if c.kind in ("quantity", "atMost") and c.role == "Self" and c.so:
                yield from ((c.name, way) for way in ways_pushed if c.low > -math.inf)
                yield from ((c.name, -way) for way in ways_pushed if c.high < math.inf)


def made_of(o: Ontology, quantity: str) -> Iterator[tuple[str, int]]:
    """What influences could push to move a quantity, and which way that moves it: itself, or what a reading is worked out from."""
    if not is_a(o, quantity, "Reading"):
        yield quantity, 1
        return
    reading = o.entry(quantity)
    reckoned = reading["reckonedFrom"]
    yield from ((channel, 1) for channel in reckoned.get("multiplies") or ())
    for test in reckoned.get("where") or ():
        if test.get("channel"):
            yield from [(test["channel"], 1)] if test["atLeast"] is not None else []
            yield from [(test["channel"], -1)] if test["below"] is not None else []
    if reckoned.cls.name == "Ratio":
        yield from made_of(o, reckoned["portion"])
        yield from ((source, -way) for source, way in made_of(o, reckoned["over"]))
    for factor in reading["scaledBy"]:
        if factor.get("quantity"):
            yield from ((source, -way if factor["inverted"] else way) for source, way in made_of(o, factor["quantity"]))


def check_loops(o: Ontology) -> list[str]:
    """A loop that feeds itself is there on purpose, and says why."""
    can = reach(o)
    signs: dict[tuple[str, str], set[int]] = {}
    # Two influences can join the same pair, so each influence is a node of its own between its cause and effect.
    graph = networkx.DiGraph()
    influences = {i.name: i for i in o.all("InfluenceDefinition") if i.name in can.acting}
    for influence in influences.values():
        graph.add_edge(influence.name, influence["effect"])
        for quantity, way in links_into(o, influence):
            graph.add_edge(quantity, influence.name)
            signs.setdefault((quantity, influence.name), set()).add(way)
    problems, needed = [], set()
    for cycle in networkx.simple_cycles(graph, length_bound=2 * LONGEST_LOOP):
        steps = [signs[pair] for pair in zip(cycle, [*cycle[1:], cycle[0]]) if pair in signs]
        if not any(math.prod(chosen) > 0 for chosen in itertools.product(*steps)):
            continue
        names = sorted(name for name in cycle if name in influences)
        explained = {name for name in names if influences[name]["reinforcesBecause"]}
        needed |= explained
        if not explained:
            problems.append(f"this loop feeds itself: give one of them reinforcesBecause, or break it: {', '.join(names)}")
    for influence in o.all("InfluenceDefinition"):
        if influence["reinforcesBecause"] and influence.name not in needed:
            problems.append(f"{at(o, influence.name)} says reinforcesBecause, but is in no loop that feeds itself")
    return sorted(problems)


# ---- Illness and death ----


def cures(o: Ontology, illness: Entry) -> dict[tuple[str, int], bool]:
    """The states whose level decides whether an illness clears, with the way each must go, and whether it gets there at rest."""
    found: dict[tuple[str, int], bool] = {}
    for conditions in ways(o, illness["clearsWhen"]):
        for c in conditions:
            if c.kind == "quantity" and c.so and is_a(o, c.name, "State"):
                rest = o.entry(c.name)["restingLevel"]
                for way, limit in ((1, c.low), (-1, c.high)):
                    if abs(limit) < math.inf:
                        found[c.name, way] = found.get((c.name, way), False) or (rest is not None and c.low <= rest < c.high)
    return found


def given_to(can: Reach, action: Entry, role: str) -> dict[str, list[Exposure]]:
    """What reaches whoever has a role in an action, or its Bystanders, by signal: from the action, and from what it is put inside, given
    or taken to."""
    move = action["moves"]["what"] if action["moves"] else None
    carried = {("DoerIntoThing", "Doer"): ("Thing", "Inside"), ("ThingToDoer", "Doer"): ("Thing", "Holder")}
    carried |= {("ThingToOther", "Other"): ("Thing", "Holder"), ("DoerToPlace", "Doer"): ("Place", "Inside")}
    source, audience = carried.get((move, role), (None, None))
    audiences = {audience, "Around"} if source == "Thing" else {audience}
    kinds = {scene.kind(source) for scene in can.done[action.name]} if source else set()
    found: dict[str, list[Exposure]] = {}
    for e in can.examples:
        by_action = e.emitter == action.name and e.to == role
        if e.scene.kind("Self") == "Creature" and (by_action or (e.emitter in kinds and e.to in audiences)):
            found.setdefault(e.signal, []).append(e)
    return found


def moved_by(
    can: Reach, exposures: list[Exposure], body: str | None = PLAIN, without: frozenset[str] = frozenset()
) -> dict[tuple[str, int], bool]:
    """The states one signal can move and which way, directly or through other states but never through growth. A push that needs the signal
    or such a state, without being caused by it, counts too: it is there only with that. What needs a signal in `without` doesn't.

    The value says whether it is really pushed. Otherwise the signal only takes away what pushed it the other way, which helps as far
    as it then drifts back to rest.
    """
    o, signal = can.o, exposures[0].signal
    scenes = [Scene(e.scene.who, body=body) for e in exposures]
    direct = [i for i in o.all("InfluenceDefinition") if i["cause"] == signal and is_a(o, i["effect"], "State")]
    direct = [i for i in direct if not relies_on(o, i, without) and any(can.hindrance(i, scene) is None for scene in scenes)]
    undone = set()
    for state, way in {(i["effect"], way) for i in direct for way in WAY}:
        against = sum(rate(o, i) for i in direct if i["effect"] == state and pushes(o, i) == {-way} and not avoidable(can, i, scenes))
        helping = sum(rate(o, i) for i in direct if i["effect"] == state and way in pushes(o, i))
        if against and against >= helping:
            undone.add((state, way))
    found = {(i["effect"], way): True for i in direct for way in pushes(o, i) if (i["effect"], way) not in undone}
    onward = [(i, name, way) for i, name, way in links_between_states(can, body) if not relies_on(o, i, without)]
    # What the signal is needed for, though something else causes it. There is only ever more of a signal and never less than none.
    frontier = [*found, (signal, 1)]
    while frontier:
        moved, way = frontier.pop()
        for influence, name, effect_goes in onward:
            step = (influence["effect"], way * effect_goes)
            really = step[1] in pushes(o, influence)
            if name != moved or (name == signal and influence["cause"] == signal) or step in undone:
                continue
            if found.get(step, False) or (step in found and not really):
                continue
            if really or o.entry(step[0])["restingLevel"] is not None:
                found[step] = really
                frontier.append(step)
    return found


def links_between_states(can: Reach, body: str | None) -> list[tuple[Entry, str, int]]:
    """Every influence on a state that can act on somebody with such a body, with each state or signal it depends on, as a cause or a gate,
    and which way more of that moves the effect. Worked out once for each sort of body."""
    known = can.__dict__.setdefault("_links", {})
    if body not in known:
        o = can.o
        acting = [i for i in o.all("InfluenceDefinition") if is_a(o, i["effect"], "State")]
        acting = [i for i in acting if any(can.hindrance(i, scene) is None for scene in can.scenes_for(i, body=body))]
        links = [(i, name, way) for i in acting for name, way in dict.fromkeys(links_into(o, i))]
        known[body] = [link for link in links if is_a(o, link[1], "State") or is_a(o, link[1], "Signal")]
    return known[body]


def relies_on(o: Ontology, influence: Entry, signals: frozenset[str]) -> bool:
    """Whether an influence only pushes while one of these signals is there."""
    return bool(signals) and any(name in signals and way in pushes(o, influence) for name, way in links_into(o, influence))


def broken_off(can: Reach, action: Entry) -> frozenset[str]:
    """The signals a creature has only from what it does itself, when an action interrupts that: one that sleeps is woken."""
    if not action["occupiesOther"]:
        return frozenset()
    given: dict[str, bool] = {}
    for e in (e for e in can.examples if e.scene.kind("Self") == "Creature"):
        own = e.to == "Doer" and is_a(can.o, e.emitter, "Action")
        given[e.signal] = given.get(e.signal, True) and own
    return frozenset(signal for signal, own in given.items() if own)


def rate(o: Ontology, influence: Entry) -> float:
    return abs(influence["strength"]) / o.entry(influence["strengthPer"])["lastsSeconds"]


def avoidable(can: Reach, influence: Entry, scenes: list[Scene]) -> bool:
    """Whether a push can be absent without the creature having to grow a certain way first."""
    if influence["onlyWhen"]:
        return True
    for factor in influence["scaledBy"]:
        if factor.get("expects"):
            return True
        if is_a(can.o, factor["quantity"], "Trait") or is_of_body(can.o, factor["quantity"]):
            continue
        ranges = [can.range(scene.kind(factor["of"]), factor["quantity"]) or (0.0, 0.0) for scene in scenes]
        if any(high >= 1 if factor["inverted"] else low <= 0 for low, high in ranges):
            return True
    return False


def helps(o: Ontology, action: Entry, illness: Entry, at_once: bool = False) -> bool:
    """Whether an action can move what an illness depends on the right way, in whoever has it. If that must be `at_once` it can't rely on
    what it breaks off itself, except by what it leaves behind."""
    can, wanted = reach(o), cures(o, illness)
    roles = ["Other"] if action["performedBy"] == "Caretaker" else ["Doer", "Other"]
    stays = {emission["signal"] for emission in action["emits"] if emission["afterSeconds"] is not None}
    for role in roles:
        for signal, exposures in given_to(can, action, role).items():
            without = broken_off(can, action) if at_once and role == "Other" and signal not in stays else frozenset()
            if any(key in wanted and (really or wanted[key]) for key, really in moved_by(can, exposures, without=without).items()):
                return True
    return False


def check_reliefs(o: Ontology) -> list[str]:
    """Whatever is said to relieve an illness can really help against it."""
    problems = []
    for illness in o.all("IllnessDefinition"):
        needed = " or ".join(f"{state} {WAY[way]}" for state, way in sorted(cures(o, illness)))
        for name in illness["relievedBy"]:
            if reach(o).done[name] and not helps(o, o.entry(name), illness):
                wanted = f"nothing it does can bring {needed}" if needed else "no state decides whether that clears"
                problems.append(f"{at(o, illness.name)}: {name} is meant to relieve it, but {wanted}")
    return problems


def check_illnesses_last(o: Ontology) -> list[str]:
    """Nobody can be in what an illness sets in at and what it clears at both, or it would come and go with every step."""
    can = reach(o)
    return [
        f"{at(o, illness.name)} sets in where it clears already, so it would come and go: clearsWhen must begin where setsInWhen has ended"
        for illness in o.all("IllnessDefinition")
        if any(can.obstacle((*illness["setsInWhen"], *illness["clearsWhen"]), scene) is None for scene in can.scenes_of(illness))
    ]


@enforces("Game 5")
def check_player_can_save(o: Ontology) -> list[str]:
    """For everything that can kill there is something the player can do about it that can help, and that the ill creature accepts."""
    can = reach(o)
    problems = []
    for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None):
        cares = [
            a for a in map(o.entry, illness["relievedBy"]) if a["performedBy"] == "Caretaker" and can.done[a.name] and helps(o, a, illness)
        ]
        if not cares:
            problems.append(f"{at(o, illness.name)} can kill, but nothing a caretaker does can help against it")
        elif reasons := [refusal(can, action, illness) for action in cares]:
            if all(reasons):
                problems.append(f"{at(o, illness.name)} can kill, but {cares[0].name} never works while a creature has it: {reasons[0]}")
    return problems


def refusal(can: Reach, action: Entry, illness: Entry) -> str | None:
    """Why an action can never be done to a creature while it is ill, or None when it can."""
    still_ill = [seen_by("Other", conditions) for conditions in ways(can.o, illness["clearsWhen"], so=False)]
    can_start = [seen_by("Doer", conditions) for conditions in ways(can.o, action["onlyWhen"])]
    accepted = (
        [seen_by("Other", conditions) for conditions in ways(can.o, action["declinedWhen"], so=False)] if action["declinedWhen"] else [()]
    )
    options = [ill + start + yes for ill, start, yes in itertools.product(still_ill, can_start, accepted)]
    creatures = [scene for scene in can.done[action.name] if scene.kind("Other") == "Creature"]
    reasons = [can.first_obstacle(options, scene) for scene in creatures]
    return None if not all(reasons) else next(iter(reasons), "it is never done to a creature")


def worsens(o: Ontology, action: Entry, illness: Entry, role: str = "Other") -> bool:
    """Whether an action can push what an illness depends on the wrong way, in the creature it is done to or in whoever has this role,
    whatever body that has. What it gives off afterwards counts like what it gives off at once."""
    can, wanted = reach(o), cures(o, illness)
    moved = [moved_by(can, exposures, body=None) for exposures in given_to(can, action, role).values()]
    return any(states.get((state, -way), False) for states in moved for state, way in wanted)


def withheld(o: Ontology, illness: Entry) -> list[str]:
    """What nobody can do to a creature once its player has seen that it has something that can kill: whatever pushes that the wrong way.
    That counts whoever is near as well as whom it is done to, so nobody calls up a rain over somebody who is dangerously cold.
    No illness names it, so a new game never means a change to an illness. What relieves it stays allowed, and so does every emergency."""
    if illness["fatalAfterHours"] is None:
        return []
    others = [a for a in o.all("ActionDefinition") if not a["emergency"] and reach(o).done[a.name]]
    relieving = {name for name in illness["relievedBy"] if helps(o, o.entry(name), illness)}
    others = [action for action in others if action.name not in relieving]
    return [action.name for action in others if any(worsens(o, action, illness, role) for role in ("Other", "Bystanders"))]


@enforces("Game 5")
def check_sleepers_wake(o: Ontology) -> list[str]:
    """Whoever notices less while it does something, as in its sleep, stops by itself wherever an illness that can kill sets in, if there is
    anything it can do about that. So nobody dies of a night."""
    can, problems = reach(o), []
    for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None and i["during"] != "Egg"):
        alone = {name for name in illness["relievedBy"] if o.entry(name)["performedBy"] == "Creature"}
        for action in (a for a in o.all("ActionDefinition") if a["performedBy"] == "Creature" and a["dullsNoticing"]):
            if not alone or action.name in alone:
                continue
            stays = list(ways(o, action["endsWhen"], so=False)) if action["endsWhen"] else [()]
            options = [(*sets_in, *goes_on) for sets_in in ways(o, illness["setsInWhen"]) for goes_on in stays]
            if any(can.first_obstacle(options, scene) is None for scene in can.done.get(action.name, ())):
                problems.append(f"{at(o, action.name)} dulls noticing and can go on while {illness.name} sets in, which can kill")
    return problems


@enforces("Game 12")
def check_every_pet_can_be_saved(o: Ontology) -> list[str]:
    """Whatever can kill has an emergency that can help against it by itself, so that any number of pets can be saved at once. And no
    emergency makes anything worse that can kill, in whoever it reaches and whatever body they have."""
    problems = []
    fatal = [illness for illness in o.all("IllnessDefinition") if illness["fatalAfterHours"] is not None]
    for illness in fatal:
        emergencies = [a for a in map(o.entry, illness["relievedBy"]) if a["emergency"] and reach(o).done[a.name]]
        if any(helps(o, action, illness, at_once=True) for action in emergencies):
            continue
        later = next((action.name for action in emergencies if helps(o, action, illness)), None)
        why = f"{later} breaks off what it would need" if later else "no emergency helps against it"
        problems.append(f"{at(o, illness.name)} can kill, but {why}, so a pet could wait in vain while another is saved")
    for action in (a for a in o.all("ActionDefinition") if a["emergency"]):
        for illness, role in itertools.product(fatal, ("Other", "Bystanders")):
            if worsens(o, action, illness, role):
                whom = "whoever it saves" if role == "Other" else "whoever is near, who may be waiting to be saved too"
                problems.append(f"{at(o, action.name)} is an emergency, but makes {illness.name} worse in {whom}")
    return problems


def check_visits_do_no_harm(o: Ontology) -> list[str]:
    """Nothing that can be done to a guest, and nothing in a contest, can bring on what kills, unless that comes sooner or later just by
    living. A visit may tire, and so may a race."""
    can, problems = reach(o), []
    anyway, apart = by_living(can), by_living(can, without={a.name for a in o.all("ActionDefinition") if a["contest"]})
    for action in (a for a in o.all("ActionDefinition") if "Guest" in a["otherIs"] or a["contest"]):
        # Creatures race by themselves too, so contests that hurt would excuse themselves and one another.
        living = apart if action["contest"] else anyway
        # What a guest feels is worked out in its own world, where it is the one that lives there and ours is the guest.
        roles, what = (("Doer", "Other", "Best", "Rest"), "is a contest") if action["contest"] else (("Other",), "can be done to a guest")
        moved = [moved_by(can, exposures, body=None) for role in roles for exposures in given_to(can, action, role).values()]
        for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None):
            needed = [key for key in brought_on_by(o, illness) if key not in living]
            if brought := next((key for key in needed if any(states.get(key, False) for states in moved)), None):
                problems.append(f"{at(o, action.name)} {what}, but brings {brought[0]} toward {illness.name}")
    return problems


def check_contests(o: Ontology) -> list[str]:
    """What decides a contest is something that whoever is in it can have. Otherwise all of them always do equally badly."""
    can, problems = reach(o), []
    for action in (a for a in o.all("ActionDefinition") if a["contest"] and not a["keptFor"]):
        for factor in action["contest"]["scaledBy"]:
            if can.vanishes(factor, Scene({"Self": ("Self", "Creature")})):
                problems.append(f"{at(o, factor.label)} is always 0, so nobody in {action.name} ever does any better than by chance")
    return problems


def check_contests_blame_nobody(o: Ontology) -> list[str]:
    """Nothing that being in a contest gives anybody, first or last, speaks against whoever it was with: not against its owner who called
    it, nor against its friend who won. What it holds against them from before is another matter, and so is what it thinks of racing."""
    can, problems = reach(o), []
    people = {"Partner", "Doer", "Other"}
    for action in (a for a in o.all("ActionDefinition") if a["contest"]):
        for role in ("Doer", "Other", "Best", "Rest"):
            for signal in given_to(can, action, role):
                pushing = [i for i in o.all("InfluenceDefinition") if i["cause"] == signal and i.name in can.acting]
                pushing = [i for i in pushing if not expectations_in(o, (*i["onlyWhen"], *i["scaledBy"]))]
                for influence, dimension in itertools.product(pushing, o.all("DimensionDefinition")):
                    bad = -1 if dimension["goodWhen"] == "Rises" else 1
                    if (
                        influence["effect"] == dimension["learnsFrom"]
                        and bad in pushes(o, influence)
                        and people & set(dimension["credits"])
                    ):
                        how = {"Rest": "coming in behind", "Best": "coming in first"}.get(role, "being in it")
                        what = f"by {signal} {how} speaks against whoever it was with, in {dimension.name}"
                        problems.append(f"{at(o, action.name)} is a contest, but {what}")
    return sorted(set(problems))


def brought_on_by(o: Ontology, illness: Entry) -> Iterator[tuple[str, int]]:
    """The states that have to be pushed for an illness to set in, and which way. One that rests where it does needs no push."""
    for c in (c for conditions in ways(o, illness["setsInWhen"]) for c in conditions if c.kind == "quantity" and c.so):
        if is_a(o, c.name, "State"):
            rest = o.entry(c.name)["restingLevel"]
            if rest is None or not c.low <= rest < c.high:
                yield from ((c.name, way) for way, limit in ((1, c.low), (-1, c.high)) if abs(limit) < math.inf)


def by_living(can: Reach, without: Iterable[str] = ()) -> set[tuple[str, int]]:
    """The states that are pushed up or down in a creature nobody does anything to, and which way: by what it does itself, by where it is,
    and by what those bring about, but for what it does `without`. How hard they are pushed, and where they rest, is a matter of tuning and
    isn't asked."""
    o = can.o
    states = {s.name: s for s in o.all("StateDefinition") if s["describes"] == "Creature"}
    # What somebody else does, or gives off by being ill, doesn't come by living.
    others = {"ActionDefinition": ("Doer",), "IllnessDefinition": ()}
    felt = [e for e in can.examples if e.scene.kind("Self") == "Creature" and e.emitter not in without]
    alone = {e.signal for e in felt if e.to in others.get(o.entry(e.emitter).cls.name, (e.to,))}
    links = [i for i in o.all("InfluenceDefinition") if i.name in can.acting and i["effect"] in states]
    found: set[tuple[str, int]] = set()

    def is_there(cause: str, much: int) -> bool:
        """Whether there is ever much of a cause, or little of it, without anybody else."""
        if is_a(o, cause, "Signal"):
            return cause in alone
        if (state := states.get(cause)) is None or (cause, much) in found:
            return True
        begins = [level for level in (state["startingLevel"], state["restingLevel"]) if level is not None]
        return max(begins) > 0 if much > 0 else min(begins) < 1

    size = None
    while size != (size := len(found)):
        found |= {(i["effect"], way) for i in links for way in pushes(o, i) if is_there(i["cause"], way * sign(i))}
    return found


# ---- Old age ----


def check_lives_can_end(o: Ontology) -> list[str]:
    """A life that is to end gently can come to be so, and whatever gives somebody more days can give some."""
    can, problems = reach(o), []
    scene = Scene({"Self": ("Self", "Creature")})
    for age in (age for age in o.all("OldAgeDefinition") if not age["keptFor"]):
        if reason := can.obstacle(age["onlyWhen"], scene):
            problems.append(f"{at(o, age.name)} never ends a life: {reason}")
        for more in age["longerBy"]:
            if stopped := next((factor for factor in more["scaledBy"] if can.vanishes(factor, scene)), None):
                problems.append(f"{at(o, more.label)} never gives anybody a day: {stopped.label} is always 0")
    return problems


# ---- Being missed ----


def check_missing_can_be_made_up_for(o: Ontology) -> list[str]:
    """Whoever was away for long can make up for it, and nobody dies of having been left: nothing that can kill sets in or clears by how
    long two have been apart. And whatever is held against somebody for that, there is something they can do that works against it,
    whatever is expected of them by then, and that the creature doesn't decline for that very reason."""
    apart = {r.name for r in o.all("ReadingDefinition") if r["reckonedFrom"].get("tie") == "Apart"}
    if not apart:
        return []
    can, problems, reads = reach(o), [], {name for name in (r.name for r in o.all("ReadingDefinition")) if behind(o, name) & apart}
    touched = touched_by(o, reads, learned=False)
    for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None):
        for when, does in (("setsInWhen", "brings on"), ("clearsWhen", "has a say in")):
            asked = {name for part in reached(o, illness[when]) if part.get("quantity") for name in behind(o, part["quantity"])}
            if brought := sorted(asked & touched):
                so = "so a pet could die of missing somebody" if when == "setsInWhen" else "so a pet that is cared for might not get well"
                problems.append(f"{at(o, illness.name)} can kill, and being left {does} {brought[0]}, {so}")
    acting = [i for i in o.all("InfluenceDefinition") if i.name in can.acting]
    for dimension in o.all("DimensionDefinition"):
        state, bad = dimension["learnsFrom"], -1 if dimension["goodWhen"] == "Rises" else 1
        pushing = [i for i in acting if i["effect"] == state]
        blamed = [i for i in pushing if bad in pushes(o, i) and is_a(o, i["cause"], "Signal") and reads & read_by(o, i)]
        # What works whatever the creature thinks of them by then, and however long they were away.
        good = [i for i in pushing if -bad in pushes(o, i) and not i["onlyWhen"]]
        plain = {i["cause"] for i in good if not expectations_in(o, i["scaledBy"]) and not reads & read_by(o, i)}
        if blamed and not any(makes_up(can, action, plain, dimension.name) for action in o.all("ActionDefinition")):
            what = "holds it against somebody that they were away, but nothing a caretaker does makes up for it"
            problems.append(f"{at(o, dimension.name)} {what}")
    return problems


def read_by(o: Ontology, influence: Entry) -> set[str]:
    """Every quantity that says when an influence applies or how strong it is."""
    parts = reached(o, (*influence["onlyWhen"], *influence["scaledBy"]))
    return {name for part in parts if part.get("quantity") for name in behind(o, part["quantity"])}


def makes_up(can: Reach, action: Entry, signals: set[str], dimension: str) -> bool:
    """Whether a caretaker can do this to a creature that thinks badly of them in one way, and give it one of these signals."""
    if action["performedBy"] != "Caretaker" or any(part.get("expects") == dimension for part in reached(can.o, action["declinedWhen"])):
        return False
    given = {e.signal for e in can.examples if e.emitter == action.name and e.to == "Other" and e.scene.kind("Self") == "Creature"}
    return bool(given & signals)


# ---- Eggs ----


def check_eggs_can_hatch(o: Ontology) -> list[str]:
    """What an egg waits for to hatch can come about with nothing but what reaches an egg."""
    can = reach(o)
    reasons = {s.name: can.obstacle(s["hatchesWhen"], Scene({"Self": ("Self", "Egg")})) for s in o.all("SpeciesDefinition")}
    return [f"{at(o, name)}.hatchesWhen can never pass in an egg: {reason}" for name, reason in reasons.items() if reason]


# ---- Out of a founder's reach ----


def fewest_generations(o: Ontology, tests: Iterable[Entry]) -> int | None:
    """How many generations after the founders the limits of bodies first leave room for all of these to pass, or None if never.

    It is proven by the limits alone that nobody does before that, whatever their care. Whether anybody then does is another matter.
    """
    asked = [[c for c in conditions if c.so and c.kind == "quantity" and is_a(o, c.name, "Reading")] for conditions in ways(o, tests)]
    generation, before = 0, None
    while (room := [most(o, reading, generation) for reading in o.all("ReadingDefinition")]) != before:
        for conditions in asked:
            readings = [(o.entry(c.name), c.low) for c in conditions if c.low > -math.inf]
            if all(low * reading["fullAt"] <= most(o, reading, generation) for reading, low in readings):
                return generation
        generation, before = generation + 1, room
    return None


def check_beyond_founders(o: Ontology) -> list[str]:
    """What is said to be beyond founders is proven to be, by the limits of their bodies alone."""
    return [
        f"{at(o, c.name)} is meant to be beyondFounders, but nothing in the limits of a founder's body keeps one from it. "
        f"{CHANGED_ON_PURPOSE}"
        for c in o.all("CircumstanceDefinition")
        if c["beyondFounders"] and fewest_generations(o, c["onlyWhen"]) == 0
    ]


# ---- What nobody can have all at once ----


def ruled_out(o: Ontology) -> set[str]:
    """The circumstances that some trade-off is there to rule out."""
    return {name for allocation in o.all("AllocationDefinition") for name in allocation["rulesOut"]}


def check_tradeoffs(o: Ontology) -> list[str]:
    """What a trade-off rules out can never be, by nothing but what its uses take and parts bring: no care, gene or mutation counts. And
    each side of it can be had by itself, or there would be nothing to choose between."""
    can, problems = reach(o), []
    creatures = [Scene({"Self": ("Self", kind)}) for kind in CREATURES]
    for allocation in o.all("AllocationDefinition"):
        for channel in repeated(use["channel"] for use in allocation["uses"]):
            problems.append(f"{at(o, allocation.name)}.uses gives {channel} twice")
        for circumstance in map(o.entry, allocation["rulesOut"]):
            where = f"{at(o, allocation.name)} rules out {circumstance.name}, but"
            for test in circumstance["onlyWhen"]:
                if reason := common_obstacle(can, (test,), creatures):
                    problems.append(f"{where} {test.label} can't even pass by itself: {reason}. {CHANGED_ON_PURPOSE}")
            for conditions in ways(o, circumstance["onlyWhen"]):
                asked = raw_amounts(o, {c.name: c.low for c in conditions if c.kind == "quantity" and c.so})
                if (share := share_needed(o, allocation, asked)) <= 1 + NEARLY:
                    free = [name for name in sorted(asked) if not share_needed(o, allocation, {name: asked[name]})]
                    why = f"{free[0]} needs nothing of it" if free else f"all of that together needs only {share:.2g} of it"
                    problems.append(f"{where} {why}, so there is room for everything at once. {CHANGED_ON_PURPOSE}")
                    break
    return problems


# ---- What nothing uses ----

# What a definition gives or changes isn't what it uses: a gene that something sets but nothing reads still does nothing.
GIVEN = {("Emission", "signal"), ("CycleDefinition", "signal"), ("InfluenceDefinition", "effect"), ("StartingState", "state")}
GIVEN |= {
    ("ThingKindDefinition", "offersAffordance"),
    ("PlaceKindDefinition", "offersAffordance"),
    ("FoundingAllele", "gene"),
    ("MutationDefinition", "onlyTo"),
}
# A trade-off between readings that nothing else reads would mean nothing.
GIVEN |= {("AllocationDefinition", "rulesOut")}
# A warning sign that shows, but that no illness has, warns of nothing.
GIVEN |= {("ExpressionDefinition", "shows")}

# These do something by being there: they act, happen, can be done or met, or show. A dimension always counts, because whatever is
# expected to be bad in any way is avoided.
COUNT_BY_THEMSELVES = {
    "ActionDefinition",
    "AllocationDefinition",
    "CycleDefinition",
    "DimensionDefinition",
    "DirectionDefinition",
    "ExpressionDefinition",
    "GrowthChannelDefinition",
    "HappeningDefinition",
    "HomeKindDefinition",
    "HomePolicyDefinition",
    "IllnessDefinition",
    "InfluenceDefinition",
    "LineDefinition",
    "MutationDefinition",
    "OldAgeDefinition",
    "PairingDefinition",
    "PassageKindDefinition",
    "PlaceKindDefinition",
    "PopulationRulesDefinition",
    "SpeciesDefinition",
    "ThingKindDefinition",
    "TraitDefinition",
    "WayOfLifeDefinition",
    "WorldRulesDefinition",
}


def uses(o: Ontology, d: Entry) -> set[str]:
    """Every definition that this one needs in order to mean anything."""
    found = set()
    for part in d.walk():
        for f in part.cls.fields.values():
            if f.kind == "reference" and (part.cls.name, f.name) not in GIVEN:
                found |= set(parts_in(part, f.name))
    if d.cls.name == "ActionDefinition":
        hoped = {hope["seeks"] for hope in d["hopes"]}
        # As an answer to a sign, whatever a creature does can be praised.
        if d["performedBy"] == "Creature" and any(a["answeredWithinSeconds"] is not None for a in o.all("ActionDefinition")):
            hoped |= {dimension.name for dimension in o.all("DimensionDefinition") if "Answer" in dimension["credits"]}
        found |= {drive.name for drive in o.all("DriveDefinition") if drive["seeks"] in hoped}
    return found


def used(o: Ontology) -> set[str]:
    """Every definition that does something, or that something which does uses."""
    frontier = [d for d in o.all("Definition") if d.cls.name in COUNT_BY_THEMSELVES or d.get("visible") or d["keptFor"]]
    found = {d.name for d in frontier if not d["keptFor"]}
    while frontier:
        new = uses(o, frontier.pop()) - found
        found |= new
        frontier += [o.entry(name) for name in new]
    return found


def check_homes_call_up(o: Ontology) -> list[str]:
    """What a player can call up in a home is something a player does, and there is a place in it where that can be done."""
    problems = []
    for home in (home for home in o.all("HomeKindDefinition") if home["callsUp"] is not None):
        action, places = o.entry(home["callsUp"]), set(home["opensWith"])
        if action["performedBy"] != "Caretaker":
            problems.append(f"{at(o, home.name)}.callsUp is {action.name}, but that is nothing a player does")
        elif not any(scene.kind("Place") in {*places, None} for scene in reach(o).done.get(action.name, ())):
            problems.append(f"{at(o, home.name)}.callsUp is {action.name}, but that can be done in none of its places")
    return problems


@enforces("Ontology 8")
def check_nothing_is_unused(o: Ontology) -> list[str]:
    """Every definition is used by something, or says in keptFor what will use it."""
    does = {
        "GeneDefinition": "it influences nothing, and no rule reads it",
        "ReadingDefinition": "it influences nothing, and no rule reads it",
        "SignalDefinition": "it influences nothing, and no rule reads it",
        "StateDefinition": "it doesn't show, influences nothing, and no rule reads it",
        "DriveDefinition": "no action hopes for what it seeks",
        "AffordanceDefinition": "nothing needs it",
    }
    in_use = used(o)
    return [
        f"{at(o, d.name)} does nothing: {does.get(d.cls.name, 'nothing uses it')}. Use it, remove it, or say in keptFor what will"
        for d in o.all("Definition")
        if d.name not in in_use and not d["keptFor"] and d.name not in ruled_out(o)
    ]


CHECKS: list[Check] = [
    check_everything_can_happen,
    check_signs,
    check_nature_and_nurture,
    check_character_can_change,
    check_loops,
    check_reliefs,
    check_illnesses_last,
    check_player_can_save,
    check_sleepers_wake,
    check_every_pet_can_be_saved,
    check_visits_do_no_harm,
    check_lives_can_end,
    check_contests,
    check_contests_blame_nobody,
    check_missing_can_be_made_up_for,
    check_eggs_can_hatch,
    check_beyond_founders,
    check_tradeoffs,
    check_homes_call_up,
    check_nothing_is_unused,
]


def report(o: Ontology) -> list[str]:
    """What is allowed but worth knowing."""
    in_use, driven = used(o), {drive["seeks"] for drive in o.all("DriveDefinition")}
    waiting = [d for d in o.all("Definition") if d["keptFor"] and d.cls.name not in COUNT_BY_THEMSELVES]
    lines = [f"{d.name} is in use, so it needs no keptFor any more" for d in waiting if d.name in in_use]
    for action in o.all("ActionDefinition"):
        idle = sorted({hope["seeks"] for hope in action["hopes"]} - driven)
        lines += [f"{action.name} hopes for {dimension}, but no drive seeks that" for dimension in idle]
    return lines
