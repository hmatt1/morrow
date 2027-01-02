"""Plays what a few creatures feel, learn and expect over days, by the formulas of docs/SIMULATION.md and with the numbers of the samples.

It is no simulation. There are no bodies or choices in it, and whoever plays it says who does what and when, and in what kind of place. What
reaches whom, what that pushes, what is learned from it, what is expected then and who falls ill is worked out as the page has it (sections
3, 5, 6, 7, 9, 10 and 13), from the definitions alone: no number of theirs is written down here. So whatever is taken out of the ontology is
gone from here too.
"""

from __future__ import annotations

import functools
import math
import random
from collections.abc import Iterable
from dataclasses import dataclass, field
from datetime import date, timedelta

from morrow_ontology.causality import expectations_in
from morrow_ontology.model import Entry, Ontology

MINUTE, HOUR, DAY = 60, 3600, 86400
# The year the time of a room is counted from. How long a year is says the calendar, as it does for a world, and no number in here.
FIRST_YEAR = date(2026, 1, 1)
WITH = {"Doer": "Other", "Other": "Doer"}
CURVES = {
    "Linear": lambda x: x,
    "Centered": lambda x: 2 * x - 1,
    "Saturating": lambda x: 1 - (1 - x) ** 2,
    "Steep": lambda x: x * x,
}
type Sign = tuple[str, str]  # the action somebody took for one, and who gave it


@dataclass(frozen=True)
class Felt:
    """One exposure: a signal, how strong it is, who was involved in what role, and what it comes from."""

    signal: str
    level: float
    people: dict[str, str]
    action: str
    best: str | None = None
    place: str | None = None  # where it is or would be done, when that is somewhere else than where whoever it reaches is

    def role_of(self, name: str) -> str | None:
        return next((role for role, who in self.people.items() if who == name), None)


def of_year(days: float) -> float:
    """How much of its year has passed so many days after the start of FIRST_YEAR: the days before today and what there was of today, of as
    many as this year has (section 5)."""
    today = FIRST_YEAR + timedelta(days // 1)
    first, next_first = date(today.year, 1, 1), date(today.year + 1, 1, 1)
    return ((today - first).days + days % 1) / (next_first - first).days


def once(felt: Iterable[Felt]) -> list[Felt]:
    """The same signal from one source is one exposure, at its highest level (section 5). The first of two that are equal stays."""
    found: dict[tuple, Felt] = {}
    for one in felt:
        key = one.signal, one.action, *sorted(one.people.items())
        if key not in found or found[key].level < one.level:
            found[key] = one
    return list(found.values())


@dataclass
class Trace:
    """What the learner did as an answer to a sign, whose outcome may still come."""

    dimension: str
    action: str
    partner: str | None
    sign: Sign
    dose: float = 0.0
    last: float = 0.0
    seen_by: frozenset[str] = frozenset()  # who has a Watched experience of it


@dataclass(frozen=True)
class Push:
    influence: Entry
    felt: Felt | None
    amount: float


@dataclass
class Evidence:
    good: float = 0.0
    bad: float = 0.0
    lasting_good: float = 0.0
    lasting_bad: float = 0.0
    since: float = 0.0


@dataclass
class Between:
    """What is saved of two: when they met, when it last had the other's company, and since when it has been without them."""

    met: float = 0.0
    together: float = 0.0
    apart: float = 0.0


@dataclass
class Pet:
    """One creature that has hatched. Its genes are in the middle, but for those that are given."""

    room: Room
    name: str
    hatched: float
    levels: dict[str, float] = field(default_factory=dict)
    relations: dict[str, Between] = field(default_factory=dict)  # by whose company it has had
    bonds: dict[str, float] = field(default_factory=dict)
    learned: dict[tuple, Evidence] = field(default_factory=dict)  # by dimension, cue, whether it is firsthand, and sign
    traces: list[Trace] = field(default_factory=list)
    pushes: list[Push] = field(default_factory=list)
    before: dict[str, float] = field(default_factory=dict)
    doing: str | None = None
    ailments: dict[str, float] = field(default_factory=dict)  # by illness: when it set in
    fell_ill: list[tuple[str, float]] = field(default_factory=list)  # every one it ever had, and when
    genes: dict[str, float] = field(default_factory=dict)
    body: dict[str, float] = field(default_factory=dict)  # what its parts come to, by reading. Without one it has none
    place: str | None = None  # what kind of place it is in, when that isn't the room's
    reached: list[Felt] | None = None  # what reaches it in the step that is being lived
    known: dict[str, tuple[float, float]] = field(default_factory=dict)  # by whom or what: how well, and since when
    egg_since: float | None = None  # an egg that hasn't hatched: when it began

    def __post_init__(self) -> None:
        o = self.room.o
        for q in o.all("StateDefinition") + o.all("TraitDefinition"):
            if q.get("describes") in (None, "Creature") and q.get("during") in (
                None,
                "Both",
                "Hatched" if self.egg_since is None else "Egg",
            ):
                self.levels.setdefault(q.name, q["startingLevel"])

    # ---- Reading ----

    def seat(self, role: str, felt: Felt | None) -> str | None:
        """Who has a role in something, as this one sees it. A caretaker is with it only in what that one does."""
        if felt is None:
            return None
        if role == "Partner":
            me = felt.role_of(self.name)
            if me == "Doer" and felt.people.get("Other") in self.room.caretakers:
                return None
            return felt.people.get(WITH.get(me or "", ""))
        return felt.people.get(role)

    def level(self, name: str, toward: str | None = None, felt: Felt | None = None) -> float | None:
        """How much of a quantity it has, or None when it has no such thing."""
        o = self.room.o
        if self.room.is_a(name, "GeneDefinition"):
            return self.genes.get(name, 0.5)
        if self.room.is_a(name, "SignalDefinition"):
            return max((one.level for one in (self.reached or self.room.reaching(self)) if one.signal == name), default=0.0)
        if not self.room.is_a(name, "ReadingDefinition"):
            return self.levels.get(name)
        reading, reckoned = o.entry(name), o.entry(name)["reckonedFrom"]
        if reckoned.cls.name == "Age":
            return min(1.0, (self.room.now - self.hatched) / DAY / reading["fullAt"])
        if (amount := self.of_body(name)) is not None:
            return min(1.0, amount / reading["fullAt"])
        if reckoned.cls.name in ("HeadCount", "Ratio"):
            amount = self.room.amount(reading)
            return None if amount is None else min(1.0, amount / reading["fullAt"])
        if reckoned.cls.name != "BetweenTwo":
            return None
        between = [self.between(reading, who) for who in ([toward] if toward else self.relations)]
        return max((one for one in between if one is not None), default=None)

    def of_body(self, name: str) -> float | None:
        """What a reading of its parts comes to, by itself or by something else of it, or None for what isn't of its body."""
        if name in self.body or not self.body or not self.room.is_a(name, "ReadingDefinition"):
            return self.body.get(name)
        reckoned = self.room.o.entry(name)["reckonedFrom"]
        if reckoned.cls.name != "Ratio" or (portion := self.of_body(reckoned["portion"])) is None:
            return None
        over = self.levels.get(reckoned["over"], self.of_body(reckoned["over"]))
        return None if over is None else portion / over if over else reckoned["whenNone"]

    def between(self, reading: Entry, who: str) -> float | None:
        """A reading of what is between two, as section 7 has it."""
        reckoned = reading["reckonedFrom"]
        if who not in self.relations or (reckoned["tie"] == "Partners" and who not in self.bonds):
            return None
        two = self.relations[who]
        if reckoned["tie"] == "Awaited":
            return 0.0  # nobody in here waits for an hour of the day
        if reckoned["tie"] == "WalkedOn":
            return 0.0  # nor does anybody walk from place to place without doing something there
        days = (self.room.now - {"Known": two.met, "Apart": two.apart, "Partners": self.bonds.get(who, 0.0)}[reckoned["tie"]]) / DAY
        level = min(1.0, days / reading["fullAt"])
        if eases := reckoned.get("easesHalfLifeDays"):
            level *= 0.5 ** (max(0.0, days - reading["fullAt"]) / eases)
        if cared := reckoned["caredFor"]:
            level *= max(0.0, self.expects(cared, who, firsthand=True))
        return level

    @property
    def temper(self) -> Entry:
        return self.room.o.entry(self.room.o.entry("Species_Morrow")["temper"])

    def knows(self, cue: str) -> float:
        """How well it knows somebody, something or how to do something by now."""
        level, since = self.known.get(cue, (0.0, self.room.now))
        return level * 0.5 ** ((self.room.now - since) / DAY / self.temper["newAgainHalfLifeDays"])

    def newness(self, cue: str) -> float:
        new, kind = 1 - self.knows(cue), "a creature" if cue in self.room.pets else None
        return new * (1 - self.temper["kindsKnownShare"] * self.knows(kind)) if kind else new

    def get_to_know(self, felt: list[Felt], seconds: float) -> None:
        """Whoever and whatever it has to do with it knows better afterwards."""
        cues = {self.place or self.room.place} | {cue for one in felt if one.people for cue in (*one.people.values(), one.action)}
        cues |= {"a creature"} if cues & (self.room.pets.keys() - {self.name}) else set()
        left = 0.5 ** (seconds * self.notices / HOUR / self.temper["halfKnownAfterHours"])
        self.known |= {cue: (1 - (1 - self.knows(cue)) * left, self.room.now) for cue in cues - {None, self.name}}

    def factor(self, part: Entry, felt: Felt | None = None, how_well: float | None = None) -> float:
        if part.get("howWellOr") is not None:
            level = part["howWellOr"] if how_well is None else how_well
        elif part.get("newness"):
            who = self.seat(part["newness"], felt) if part["newness"] != "Place" else self.place or self.room.place
            level = self.newness(who) if who else 0.0
        elif part.get("expects"):
            who = self.seat(part["about"], felt)
            expected = self.expects(part["expects"], who, part["firsthand"]) if who else 0.0
            level = max(0.0, expected if part["side"] == "Good" else -expected)
        elif part["about"]:
            who = self.seat(part["about"], felt)
            level = (self.level(part["quantity"], toward=who) or 0.0) if who else 0.0
        elif part["of"] == "Place":
            level = self.room.of_place(part["quantity"], felt.place if felt and felt.place else self.place or self.room.place)
        else:
            whose = self if part["of"] == "Self" else self.room.pets.get(self.seat(part["of"], felt) or "")
            level = (whose.level(part["quantity"]) or 0.0) if whose else 0.0
        return shaped(part, level)

    def scaled(self, parts: Iterable[Entry], felt: Felt | None = None, how_well: float | None = None) -> float:
        return math.prod(self.factor(part, felt, how_well) for part in parts)

    def passes(self, tests: Iterable[Entry], felt: Felt | None = None) -> bool:
        return all(self.test(test, felt) for test in tests)

    def test(self, test: Entry, felt: Felt | None) -> bool:
        if test.get("anyOf") or test.get("noneOf"):
            some = any(self.test(inner, felt) for inner in test.get("anyOf") or test.get("noneOf"))
            return some if test.get("anyOf") else not some
        if test.get("circumstance"):
            return self.passes(self.room.o.entry(test["circumstance"])["onlyWhen"], felt)
        if test.get("duringStage"):
            stage, began = self.room.o.entry(test["duringStage"]), self.hatched if self.egg_since is None else self.egg_since
            counts_from = "Hatching" if self.egg_since is None else "Beginning"
            return stage["countsFrom"] == counts_from and stage["startsAtDay"] <= (self.room.now - began) / DAY < (
                stage["endsAtDay"] or math.inf
            )
        if test.get("nearItsEnd") is not None:
            return not test["nearItsEnd"]  # nobody in here grows that old
        who = self.seat(test["about"], felt) if test["about"] else None
        if test.get("expects"):
            level = self.expects(test["expects"], who, test["firsthand"]) if who else None
        elif test["of"] == "Place":
            level = self.room.states_of(self.place).get(test["quantity"])
        elif test["of"] != "Self":
            other = self.room.pets.get(self.seat(test["of"], felt) or "")
            level = other.level(test["quantity"]) if other else None
        else:
            level = self.level(test["quantity"], toward=who) if who or not test["about"] else None
        low, high = test["atLeast"], test["below"]
        return level is not None and (low is None or level >= low) and (high is None or level < high)

    # ---- Expecting ----

    def evidence(
        self, dimension: str, cue: str, firsthand: bool = False, sign: tuple[str, str | None] | None = None
    ) -> tuple[float, float]:
        """What speaks for and against somebody or something by now."""
        half = self.room.o.entry(dimension)["fadesHalfLifeDays"]
        good = bad = 0.0
        for alone in (True,) if firsthand else (True, False):
            if one := self.learned.get((dimension, cue, alone, sign)):
                left = 0.5 ** ((self.room.now - one.since) / DAY / half)
                good, bad = good + one.good * left + one.lasting_good, bad + one.bad * left + one.lasting_bad
        return good, bad

    def sure(self, dimension: str, cue: str, sign: tuple[str, str | None] | None = None, firsthand: bool = False) -> tuple[float, float]:
        """What is expected of one cue by itself, and how sure that is."""
        good, bad = self.evidence(dimension, cue, firsthand, sign)
        half = self.room.o.entry(dimension)["evidenceForHalf"]
        return (good - bad) / (good + bad + half), (good + bad) / (good + bad + half)

    def expects(self, dimension: str, cue: str, firsthand: bool = False) -> float:
        expected, certain = self.sure(dimension, cue, firsthand=firsthand)
        kind = "a creature" if cue in self.room.pets else None
        if firsthand or kind is None:
            return expected
        return expected + (1 - certain) * self.room.o.entry(dimension)["kindShare"] * self.sure(dimension, kind)[0]

    def expects_of_answer(self, dimension: str, action: str, sign: Sign) -> float:
        """What it expects of doing something because of a sign, by this signer and by anybody."""
        expected, certain = self.sure(dimension, action, sign)
        return expected + (1 - certain) * self.room.o.entry(dimension)["kindShare"] * self.sure(dimension, action, (sign[0], None))[0]

    # ---- Living a step ----

    def feel(self, seconds: float) -> None:
        """Physiology and Development: every push of a step, from how all was as it began."""
        o, self.before, self.reached = self.room.o, dict(self.levels), self.room.reaching(self)
        found: dict[str, list[tuple[Entry, Felt | None, float]]] = {}
        for influence in self.room.influences if self.egg_since is None else self.room.on_eggs:
            signal = self.room.is_a(influence["cause"], "SignalDefinition")
            for felt in [one for one in self.reached if one.signal == influence["cause"]] if signal else [None]:
                level = felt.level if felt else self.level(influence["cause"])
                if level is None or not self.passes(influence["onlyWhen"], felt):
                    continue
                push = influence["strength"] / o.entry(influence["strengthPer"])["lastsSeconds"] * CURVES[influence["responseCurve"]](level)
                push *= self.scaled(influence["scaledBy"], felt)
                if push:
                    found.setdefault(influence["effect"], []).append((influence, felt, push))
        self.pushes, moved = [], {}
        for name, level in self.levels.items():
            quantity, pushes = o.entry(name), found.get(name, [])
            window = o.entry(quantity["developsDuring"]) if quantity.get("developsDuring") else None
            open_ = plasticity(window, (self.room.now - self.hatched) / DAY) if window else 1.0
            force, rest = sum(push for _, _, push in pushes) * open_, quantity["restingLevel"]
            if rest is None:
                each, now = seconds, level + force * seconds
            else:
                half = quantity["halfLifeHours"] * HOUR
                left = 0.5 ** (seconds / half)
                each, now = half / math.log(2) * (1 - left), rest + force * half / math.log(2)
                now += (level - now) * left
            moved[name] = min(1.0, max(0.0, now))
            did = [(influence, felt, push * open_ * each) for influence, felt, push in pushes]
            toward = sum(amount for _, _, amount in did if (amount > 0) == (now > moved[name]))
            kept = 1 - (now - moved[name]) / toward if now != moved[name] and toward else 1.0
            self.pushes += [Push(i, felt, amount * (kept if (amount > 0) == (now > moved[name]) else 1.0)) for i, felt, amount in did]
        self.levels, self.reached = moved, None

    def hatch(self, felt: list[Felt]) -> None:
        """Hatching: at the end of a step, if all that its species waits for is so. What is only for eggs goes, and what is only for the
        hatched begins."""
        self.reached = felt
        ready = all(self.passes(species["hatchesWhen"]) for species in self.room.all("SpeciesDefinition"))
        self.reached = None
        if ready:
            before, self.levels = self.levels, {}
            self.egg_since, self.hatched = None, self.room.now
            self.__post_init__()
            self.levels |= {name: level for name, level in before.items() if name in self.levels}

    def sicken(self) -> None:
        """Sickening: what it has clears, or else what could set in does."""
        for illness in self.room.all("IllnessDefinition"):
            if illness.name in self.ailments:
                if self.passes(illness["clearsWhen"]):
                    del self.ailments[illness.name]
            elif self.passes(illness["setsInWhen"]):
                self.ailments[illness.name] = self.room.now
                self.fell_ill.append((illness.name, self.room.now))

    def keep_company(self, felt: list[Felt], seconds: float) -> None:
        """Time with company in it is time together, and makes up for time apart bit by bit. Nothing else is, however it ends."""
        had: dict[str, float] = {}
        for one in felt:
            made_up, who = self.room.o.entry(one.signal)["makesUpForHours"], self.seat("Partner", one)
            if made_up and who and one.level > 0:
                had[who] = max(had.get(who, 0.0), one.level * seconds / MINUTE * made_up * HOUR)
        for who, made_up in had.items():
            two = self.relations.setdefault(who, Between(self.room.now, self.room.now, self.room.now))
            two.together, two.apart = self.room.now, min(self.room.now, two.apart + made_up)

    def learn(self) -> None:
        """What the pushes on it, and on those it noticed, speak for."""
        for dimension in self.room.all("DimensionDefinition"):
            quick = self.scaled(dimension["scaledBy"])
            self.credit(dimension, self, quick, "Lived")
            for other in (other for other in self.room.pets.values() if other is not self and self.room.are_near(self, other)):
                state, felt = self.room.o.entry(dimension["learnsFrom"]), next((p.felt for p in other.pushes if p.felt), None)
                if state["visible"] and dimension["watchingShare"] and felt and state.name in other.before:  # an egg shows nothing
                    whom = Pet.scaled(self, dimension["watchingScaledBy"], felt)
                    self.credit(dimension, other, quick * dimension["watchingShare"] * whom * self.notices, "Watched")

    @property
    def notices(self) -> float:
        return 1 - self.room.o.entry(self.doing)["dullsNoticing"] if self.doing else 1.0

    def credit(self, dimension: Entry, whose: Pet, share: float, how: str) -> None:
        """Turns what was pushed in somebody, itself or whom it watches, into evidence."""
        o, state = self.room.o, dimension["learnsFrom"]
        overall = whose.levels[state] - whose.before[state]
        for push in (push for push in whose.pushes if push.influence["effect"] == state and push.felt):
            used = expectations_in(o, (*push.influence["onlyWhen"], *push.influence["scaledBy"]))
            if any(o.entry(name)["learnsFrom"] == state for name in used) or (how == "Watched" and overall * push.amount <= 0):
                continue
            good = (push.amount if dimension["goodWhen"] == "Rises" else -push.amount) * share
            if dimension["delay"]:
                self.credit_traces(dimension, whose, push.felt, good, how)
                continue
            named = {"Partner": whose.seat("Partner", push.felt), "Action": push.felt.action}
            named |= {role: push.felt.people.get(role) for role in ("Doer", "Other", "Thing", "Tool", "Place")}
            cues = {(role, named[role]) for role in dimension["credits"] if named.get(role) not in (None, self.name)}
            for role, cue in cues:
                firsthand = how == "Lived" and cue == named["Partner"]
                self.add(dimension, cue, good / len(cues), firsthand)
                if cue in self.room.pets and role != "Action":
                    self.add(dimension, "a creature", good / len(cues), False)

    def credit_traces(self, dimension: Entry, whose: Pet, felt: Felt, good: float, how: str) -> None:
        """What comes later goes to what was done before. As an answer to a sign that is only what came of it from whom it was done for."""
        delay, giver = dimension["delay"], felt.people.get("Doer")
        own = {t.sign[0]: self.room.o.entry(t.sign[0])["paysOffWithinSeconds"] for t in whose.traces if t.sign}
        lasts = {sign: seconds or delay["hours"] * HOUR for sign, seconds in own.items()}  # a sign can say for how long itself
        traces = [t for t in whose.traces if t.dimension == dimension.name]
        traces = [t for t in traces if self.room.now - t.last <= (lasts[t.sign[0]] if t.sign else delay["hours"] * HOUR)]
        if how == "Watched":  # praise alone says nothing of a trick it wasn't there for
            traces = [trace for trace in traces if self.name in trace.seen_by]
        if "Answer" in dimension["credits"]:
            traces = [trace for trace in traces if giver != whose.name and giver in (trace.partner, trace.sign[1])]
        weights = [trace.dose * 0.5 ** ((self.room.now - trace.last) / HOUR / delay["creditHalfLifeHours"]) for trace in traces]
        for trace, weight in zip(traces, weights):
            part = good * weight / sum(weights)
            partner = trace.partner if "Partner" in dimension["credits"] and trace.partner != self.name else None
            each = part / 2 if partner else part
            if partner:
                self.add(dimension, partner, each, how == "Lived")
            for sign in (trace.sign, (trace.sign[0], None)):
                self.add(dimension, trace.action, each, False, sign)

    def add(self, dimension: Entry, cue: str, good: float, firsthand: bool, sign: tuple[str, str | None] | None = None) -> None:
        one = self.learned.setdefault((dimension.name, cue, firsthand, sign), Evidence(since=self.room.now))
        left = 0.5 ** ((self.room.now - one.since) / DAY / dimension["fadesHalfLifeDays"])
        one.good, one.bad, one.since = one.good * left, one.bad * left, self.room.now
        window = self.room.o.entry(dimension["imprintsDuring"]) if dimension["imprintsDuring"] else None
        stays = dimension["lastingShare"] * plasticity(window, (self.room.now - self.hatched) / DAY) if window else 0.0
        if good > 0:
            one.good, one.lasting_good = one.good + good * (1 - stays), one.lasting_good + good * stays
        else:
            one.bad, one.lasting_bad = one.bad - good * (1 - stays), one.lasting_bad - good * stays


def plasticity(window: Entry, age: float) -> float:
    """How open development is at an age in days, as section 7 has it."""
    opens, closes = window["opensAtDay"], window["closesAtDay"]
    left = {"Irreversible": 0.0, "Resistant": window["plasticityAfterClosing"], "Flexible": 1.0}[window["afterClosing"]]
    if age < opens:
        return 0.0
    if closes is None or age >= closes:
        return left
    u = (age - opens) / (closes - opens)
    return {"Constant": 1.0, "Falling": 1 - (1 - left) * u, "Peaked": left + (1 - left) * (1 - abs(2 * u - 1))}[window["plasticityCurve"]]


def shaped(factor: Entry, level: float) -> float:
    """What becomes of a level in a factor."""
    level = CURVES[factor["curve"]](level)
    return 1 - level if factor["inverted"] else level


def passes_at(test: Entry, levels: dict[str, float]) -> bool:
    """Whether a test of a signal passes, by what the cycles give."""
    return (test["atLeast"] or 0) <= levels[test["quantity"]] < (test["below"] or math.inf)


@dataclass
class Room:
    """One place with some pets in it, whoever looks after them, and what is going on."""

    o: Ontology
    now: float = 0.0
    caretakers: set[str] = field(default_factory=lambda: {"Owner"})
    pets: dict[str, Pet] = field(default_factory=dict)
    given: dict[str, list[Felt]] = field(default_factory=dict)  # what reaches whom while something goes on
    after: list[tuple[str, Felt, float]] = field(default_factory=list)  # whom, what, and until when: what a finished action still does
    elsewhere: set[str] = field(default_factory=set)  # which pets are in another place just now, where nothing of this reaches them
    place: str | None = None  # what kind of place it is. Without one there is no weather and no light
    new_year: float = 0.0  # how many days after the start of FIRST_YEAR this began
    at_home: dict[str, int] = field(default_factory=dict)  # by what a head count of a home includes: how many there are
    home: str | None = None  # what kind of home it is part of. Without one nothing comes in from next door
    skies: list[tuple[str, float, float]] = field(
        default_factory=list
    )  # the happenings that come over all of it: what, from when, until when
    local: list[tuple[str, str, float, float]] = field(
        default_factory=list
    )  # those of one kind of place: where, what, from when, until when

    def __post_init__(self) -> None:
        states = [i for i in self.o.all("InfluenceDefinition") if i["during"] != "Egg" and not i["where"]]
        kinds = ("StateDefinition", "TraitDefinition")
        self.influences = [i for i in states if any(self.o.is_kind_of(i["effect"], kind) for kind in kinds)]
        on_eggs = [i for i in self.o.all("InfluenceDefinition") if i["during"] != "Hatched" and not i["where"]]
        self.on_eggs = [i for i in on_eggs if any(self.o.is_kind_of(i["effect"], kind) for kind in kinds)]
        # What is asked again and again and never changes.
        self.all, self.is_a = functools.cache(self.o.all), functools.cache(self.o.is_kind_of)
        self.sky: tuple[float, dict[str | None, list[Felt]]] = (-1.0, {})
        self.ways: tuple[tuple[float, str | None], dict[str, list[tuple[str, float]]]] = ((-1.0, None), {})

    def add(self, name: str, age_days: float = 30.0) -> Pet:
        self.pets[name] = Pet(self, name, self.now - age_days * DAY)
        return self.pets[name]

    def find_egg(self, name: str, species: str = "Species_Morrow") -> Pet:
        """Somebody who has nobody finds an egg (section 7, Eggs). It is as one that has lain there by itself for a while."""
        lain = self.o.entry(species)["foundAtDay"] * DAY
        egg = self.pets[name] = Pet(self, name, math.inf, egg_since=self.now - lain)
        for state in map(self.o.entry, [state for state in egg.levels if self.o.is_kind_of(state, "StateDefinition")]):
            if state["restingLevel"] is not None:
                left = 0.5 ** (lain / (state["halfLifeHours"] * HOUR))
                egg.levels[state.name] = state["restingLevel"] + (state["startingLevel"] - state["restingLevel"]) * left
        return egg

    def reaching(self, pet: Pet) -> list[Felt]:
        lasting = [felt for name, felt, ends in self.after if name == pet.name and ends > self.now]
        return once(self.given.get(pet.name, []) + self.weather(pet.place) + self.overhead(pet.place)) + lasting

    def of_place(self, quantity: str, place: str | None) -> float:
        """A level of a place: what kind of place it is, and what the time of day gives to every place."""
        return (self.states_of(place) | self.cycles()).get(quantity, 0.0)

    def cycles(self, when: float | None = None) -> dict[str, float]:
        """What the time of day and of the year give to every place."""
        days = (self.now if when is None else when) / DAY + self.new_year
        passed = {"Day": days, "Year": of_year(days)}
        rounds = ((c, passed[c["period"]] if c["period"] else days * 24 / c["everyHours"]) for c in self.all("CycleDefinition"))
        return {c["signal"]: (1 + math.cos(2 * math.pi * (x - c["peaksAt"]))) / 2 for c, x in rounds}

    def states_of(self, place: str | None) -> dict[str, float]:
        """The states of a kind of place as a new one has them. Nothing in here changes them."""
        place = place or self.place
        return {start["state"]: start["level"] for start in self.o.entry(place)["startsWith"]} if place else {}

    def climate(self, place: str) -> tuple[Entry, ...]:
        """What the home gives off in all its places. Without a home it is that of the one that opens with such a place."""
        home = self.home or next((h.name for h in self.all("HomeKindDefinition") if place in h["opensWith"]), None)
        return self.o.entry(home)["emits"] if home else ()

    def is_time_for(self, happening: Entry, place: str | None, when: float) -> bool:
        """Whether a happening could begin somewhere then, by the time of day and of the year and by what there is in that place."""
        levels = self.states_of(place) | self.cycles(when)
        found = [(levels.get(t["quantity"]), t["atLeast"] or 0, t["below"] or math.inf) for t in happening["onlyWhen"]]
        return all(level is not None and low <= level < high for level, low, high in found)

    def under_the_sky(self) -> list[Entry]:
        """The happenings that are under way everywhere."""
        return [self.o.entry(name) for name, begins, ends in self.skies if begins - 1e-6 <= self.now < ends - 1e-6]

    def under_way_in(self, place: str | None) -> list[Entry]:
        """Those that are under way in one kind of place."""
        found = [(name, begins, ends) for where, name, begins, ends in self.local if where == place]
        return [self.o.entry(name) for name, begins, ends in found if begins - 1e-6 <= self.now < ends - 1e-6]

    def overhead(self, place: str | None = None) -> list[Felt]:
        """What a happening gives to everyone: wherever they are, such as thunder, or in its place, such as a gust."""
        place = place or self.place
        there = self.states_of(place)
        return [
            Felt(e["signal"], e["level"] * math.prod(shaped(f, there.get(f["quantity"], 0.0)) for f in e["scaledBy"]), {}, h.name)
            for h in self.under_the_sky() + self.under_way_in(place)
            for e in h["emits"]
            if e["to"] == "Everyone"
        ]

    def foretell(self, days: float, seed: int) -> None:
        """Draws what will happen for so many days from now on, as section 5 has it: whatever comes by chance and gives something off, over
        the whole world or in each place of this home, whenever it isn't under way already and its tests pass then."""
        chance = random.Random(seed)
        places = self.o.entry(self.home)["opensWith"] if self.home else ()
        for h in (h for h in self.all("HappeningDefinition") if h["chancePerHour"] and h["emits"]):
            for place in (None,) if h["reaches"] == "World" else places:
                when, until = self.now, self.now + days * DAY
                while (when := when + math.log(1 - chance.random()) / math.log(1 - h["chancePerHour"]) * HOUR) < until:
                    if self.is_time_for(h, place, when):
                        ends = when + chance.uniform(h["shortestSeconds"], h["longestSeconds"])
                        self.skies.append((h.name, when, ends)) if place is None else self.local.append((place, h.name, when, ends))
                        when = ends

    def turns(self) -> list[float]:
        """How long it is until the sky next changes."""
        moments = [when for *_, begins, ends in (*self.skies, *self.local) for when in (begins, ends)]
        return [when - self.now for when in moments if when > self.now + 1e-6]

    def amount(self, reading: Entry) -> float | None:
        """What a reading of a home comes to, before it is made a level."""
        reckoned = reading["reckonedFrom"]
        if reckoned.cls.name == "Ratio":
            portion, over = (self.amount(self.o.entry(reckoned[key])) for key in ("portion", "over"))
            return None if portion is None or over is None else portion / over if over else reckoned["whenNone"]
        if reckoned.cls.name != "HeadCount" or reckoned["within"] != "Home" or not self.at_home:
            return None
        return float(sum(self.at_home.get(counted, 0) for counted in reckoned["includes"]))

    def are_near(self, watcher: Pet, other: Pet) -> bool:
        """Whether one notices what the other does: in the same place, and not dulled all the way by what it is doing itself."""
        together = (watcher.name in self.elsewhere) == (other.name in self.elsewhere) and watcher.place == other.place
        return watcher.notices > 0 and together

    def weather(self, place: str | None = None) -> list[Felt]:
        """What a place gives whoever is in it, by the time of day and of the year, and what gets in from those next to it."""
        place = place or self.place
        if place is None:
            return []
        if self.sky[0] != self.now:
            self.sky = (self.now, {})
        if place in self.sky[1]:
            return self.sky[1][place]
        gives = [(place, "Inside", 1.0), *((other, "Next", openness) for other, openness in self.next_to(place))]
        gives_all = [(e["signal"], e["level"]) for h in self.under_the_sky() for e in h["emits"] if e["to"] == "Places"]
        above = self.cycles() | {signal: max(level for name, level in gives_all if name == signal) for signal, _ in gives_all}
        found = []
        for name, to, through in gives:
            there = self.states_of(name) | above
            # What a home gives is given in each of its places, and goes no further.
            emits = self.o.entry(name)["emits"] + (self.climate(name) if to == "Inside" else ())
            for e in (e for e in emits if e["to"] == to):
                scaled = math.prod(shaped(f, there.get(f["quantity"], 0.0)) for f in e["scaledBy"])
                found.append(Felt(e["signal"], e["level"] * through * scaled, {}, name))
        self.sky[1][place] = found
        return found

    def next_to(self, place: str) -> list[tuple[str, float]]:
        """The places that a passage joins to one as a home opens, with how open that is."""
        if self.ways[0] != (self.now, self.home):
            levels, found = self.cycles(), {}
            for one in self.o.entry(self.home)["opensPassages"] if self.home else ():
                kind = self.o.entry(one["passageKind"])
                if all(passes_at(test, levels) for test in kind["onlyWhen"]):
                    for here, there in ((one["oneEnd"], one["otherEnd"]), (one["otherEnd"], one["oneEnd"])):
                        found.setdefault(here, []).append((there, kind["startsOpen"]))
            self.ways = (self.now, self.home), found
        return self.ways[1].get(place, [])

    def do(
        self,
        action: str,
        doer: str,
        seconds: float,
        other: str | None = None,
        thing: str | None = None,
        sign: Sign | None = None,
        how_well: float | None = None,
        rivals: tuple[str, ...] = (),
        best: str | None = None,
    ) -> None:
        """Somebody does something for so long and finishes it. Whoever has no part in it looks on."""
        d = self.o.entry(f"Action_{action}")
        people = {"Doer": doer, **({"Other": other} if other else {}), **({"Thing": thing} if thing else {})}
        # What reaches a rival names that one as the Other.
        for_rivals = {rival: {**people, "Other": rival} for rival in rivals}
        inside = [name for name in (doer, other, *rivals) if name in self.pets]

        def receive(name: str) -> dict[str, str]:
            return for_rivals.get(name, people)

        def receivers(to: str) -> list[str]:
            if to == "Bystanders":
                return [name for name in self.pets if name not in inside and name not in self.elsewhere]
            if to in ("Best", "Rest"):
                return [name for name in inside if (name == best) == (to == "Best")]
            return [name for name in ([other, *rivals] if to == "Other" else [people.get(to)]) if name in self.pets]

        def level(emission: Entry, name: str) -> float:
            asked, felt = self.pets.get(doer) or self.pets[name], Felt("", 0, receive(name), d.name)  # a caretaker has no body behind it
            return emission["level"] * asked.scaled(emission["scaledBy"], felt, how_well) * asked.passes(emission["onlyWhen"], felt)

        given = [
            (name, Felt(e["signal"], level(e, name), receive(name), d.name), e["afterSeconds"])
            for e in d["emits"]
            for name in receivers(e["to"])
        ]
        self.given = {name: [felt for whom, felt, after in given if whom == name and not after] for name in self.pets}
        for name in inside:
            self.pets[name].doing = d.name if name == doer else None
        if sign and doer in self.pets:
            self.answer(self.pets[doer], d, other, sign, seconds)
        self.live(seconds, MINUTE)
        self.given = {}
        for name in inside:
            self.pets[name].doing = None
        self.after += [(name, felt, self.now + after) for name, felt, after in given if after]

    def answer(self, pet: Pet, action: Entry, other: str | None, sign: Sign, seconds: float) -> None:
        partner = pet.seat("Partner", Felt("", 0, {"Doer": pet.name, **({"Other": other} if other else {})}, action.name))
        for dimension in self.o.all("DimensionDefinition"):
            if "Answer" in dimension["credits"] and dimension["delay"] and dimension["delay"]["signal"] is None:
                seen_by = frozenset(one.name for one in self.pets.values() if one is not pet and self.are_near(one, pet))
                pet.traces.append(Trace(dimension.name, action.name, partner, sign, seconds, self.now + seconds, seen_by))

    def rest(self, until: float, asleep: tuple[str, ...] = ()) -> None:
        """Nobody does anything, but some may sleep."""
        for name in asleep:
            sleep = self.o.entry("Action_Sleep")
            self.given[name] = [Felt(e["signal"], e["level"], {"Doer": name}, sleep.name) for e in sleep["emits"]]
            self.pets[name].doing = sleep.name
        self.live(until - self.now, 20 * MINUTE)
        self.given = {}
        for name in asleep:
            self.pets[name].doing = None

    def live(self, seconds: float, longest: float) -> None:
        end = self.now + seconds
        while self.now < end - 1e-6:
            self.step(min([longest, end - self.now, *self.turns(), *(ends - self.now for _, _, ends in self.after if ends > self.now)]))

    def step(self, seconds: float) -> None:
        felt = {pet.name: self.reaching(pet) for pet in self.pets.values()}
        for pet in self.pets.values():
            pet.feel(seconds)
        self.now += seconds
        for egg in [pet for pet in self.pets.values() if pet.egg_since is not None]:
            egg.hatch(felt[egg.name])
        hatched = [pet for pet in self.pets.values() if pet.egg_since is None and pet.hatched < self.now]
        for pet in hatched:
            pet.keep_company(felt[pet.name], seconds)
            pet.get_to_know(felt[pet.name], seconds)
        for pet in hatched:
            pet.sicken()
            pet.learn()
        self.after = [one for one in self.after if one[2] > self.now + 1e-6]
