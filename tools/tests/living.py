"""Plays what a few creatures feel, learn and expect over days, by the formulas of docs/SIMULATION.md and with the numbers of the samples.

It is no simulation. There are no bodies, places or choices in it, and whoever plays it says who does what and when. What reaches whom, what
that pushes, what is learned from it and what is expected then is worked out as the page has it (sections 3, 6, 7, 9 and 10), from the
definitions alone: no number of theirs is written down here. So whatever is taken out of the ontology is gone from here too.
"""

from __future__ import annotations

import math
from collections.abc import Iterable
from dataclasses import dataclass, field

from morrow_ontology.causality import expectations_in
from morrow_ontology.model import Entry, Ontology

MINUTE, HOUR, DAY = 60, 3600, 86400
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

    def role_of(self, name: str) -> str | None:
        return next((role for role, who in self.people.items() if who == name), None)


@dataclass
class Trace:
    """What the learner did as an answer to a sign, whose outcome may still come."""

    dimension: str
    action: str
    partner: str | None
    sign: Sign
    dose: float = 0.0
    last: float = 0.0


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
class Pet:
    """One creature that has hatched. Its genes are all in the middle."""

    room: Room
    name: str
    hatched: float
    levels: dict[str, float] = field(default_factory=dict)
    relations: dict[str, tuple[float, float]] = field(default_factory=dict)  # with whom: when they met, and were last together
    bonds: dict[str, float] = field(default_factory=dict)
    learned: dict[tuple, Evidence] = field(default_factory=dict)  # by dimension, cue, whether it is firsthand, and sign
    traces: list[Trace] = field(default_factory=list)
    pushes: list[Push] = field(default_factory=list)
    before: dict[str, float] = field(default_factory=dict)
    doing: str | None = None

    def __post_init__(self) -> None:
        o = self.room.o
        for q in o.all("StateDefinition") + o.all("TraitDefinition"):
            if q.get("describes") in (None, "Creature") and q.get("during") != "Egg":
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
        if o.is_kind_of(name, "GeneDefinition"):
            return 0.5
        if o.is_kind_of(name, "SignalDefinition"):
            return max((one.level for one in self.room.reaching(self) if one.signal == name), default=0.0)
        if not o.is_kind_of(name, "ReadingDefinition"):
            return self.levels.get(name)
        reading, reckoned = o.entry(name), o.entry(name)["reckonedFrom"]
        if reckoned.cls.name == "Age":
            return min(1.0, (self.room.now - self.hatched) / DAY / reading["fullAt"])
        if reckoned.cls.name != "BetweenTwo":
            return None
        between = [self.between(reading, who) for who in ([toward] if toward else self.relations)]
        return max((one for one in between if one is not None), default=None)

    def between(self, reading: Entry, who: str) -> float | None:
        """A reading of what is between two, as section 7 has it."""
        reckoned = reading["reckonedFrom"]
        if who not in self.relations or (reckoned["tie"] == "Partners" and who not in self.bonds):
            return None
        met, together = self.relations[who]
        days = (self.room.now - {"Known": met, "Apart": together, "Partners": self.bonds.get(who, 0.0)}[reckoned["tie"]]) / DAY
        level = min(1.0, days / reading["fullAt"])
        if eases := reckoned.get("easesHalfLifeDays"):
            level *= 0.5 ** (max(0.0, days - reading["fullAt"]) / eases)
        if cared := reckoned["caredFor"]:
            level *= max(0.0, self.expects(cared, who, firsthand=True))
        return level

    def factor(self, part: Entry, felt: Felt | None = None, how_well: float | None = None) -> float:
        if part.get("howWellOr") is not None:
            level = part["howWellOr"] if how_well is None else how_well
        elif part.get("expects"):
            who = self.seat(part["about"], felt)
            expected = self.expects(part["expects"], who, part["firsthand"]) if who else 0.0
            level = max(0.0, expected if part["side"] == "Good" else -expected)
        elif part["about"]:
            who = self.seat(part["about"], felt)
            level = (self.level(part["quantity"], toward=who) or 0.0) if who else 0.0
        else:
            whose = self if part["of"] == "Self" else self.room.pets.get(self.seat(part["of"], felt) or "")
            level = (whose.level(part["quantity"]) or 0.0) if whose else 0.0
        level = CURVES[part["curve"]](level)
        return 1 - level if part["inverted"] else level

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
            stage, age = self.room.o.entry(test["duringStage"]), (self.room.now - self.hatched) / DAY
            return stage["countsFrom"] == "Hatching" and stage["startsAtDay"] <= age < (stage["endsAtDay"] or math.inf)
        who = self.seat(test["about"], felt) if test["about"] else None
        if test.get("expects"):
            level = self.expects(test["expects"], who, test["firsthand"]) if who else None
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
        o, self.before = self.room.o, dict(self.levels)
        found: dict[str, list[tuple[Entry, Felt | None, float]]] = {}
        for influence in self.room.influences:
            signal = o.is_kind_of(influence["cause"], "SignalDefinition")
            for felt in [one for one in self.room.reaching(self) if one.signal == influence["cause"]] if signal else [None]:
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
        self.levels = moved

    def learn(self) -> None:
        """What the pushes on it, and on those it noticed, speak for."""
        for dimension in self.room.o.all("DimensionDefinition"):
            quick = self.scaled(dimension["scaledBy"])
            self.credit(dimension, self, quick, "Lived")
            for other in (other for other in self.room.pets.values() if other is not self and self.notices > 0):
                state, felt = self.room.o.entry(dimension["learnsFrom"]), next((p.felt for p in other.pushes if p.felt), None)
                if state["visible"] and dimension["watchingShare"] and felt:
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
            me = push.felt.role_of(whose.name)
            named = {"Partner": push.felt.people.get(WITH.get(me or "", "")), "Action": push.felt.action}
            named |= {role: push.felt.people.get(role) for role in ("Doer", "Other", "Thing", "Tool")}
            cues = {(role, named[role]) for role in dimension["credits"] if named.get(role) not in (None, self.name)}
            for role, cue in cues:
                firsthand = how == "Lived" and cue == push.felt.people.get(WITH.get(me or "", ""))
                self.add(dimension, cue, good / len(cues), firsthand)
                if cue in self.room.pets and role != "Action":
                    self.add(dimension, "a creature", good / len(cues), False)

    def credit_traces(self, dimension: Entry, whose: Pet, felt: Felt, good: float, how: str) -> None:
        """What comes later goes to what was done before. As an answer to a sign that is only what came of it from whom it was done for."""
        delay, giver = dimension["delay"], felt.people.get("Doer")
        traces = [t for t in whose.traces if t.dimension == dimension.name and self.room.now - t.last <= delay["hours"] * HOUR]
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


@dataclass
class Room:
    """One place with some pets in it, whoever looks after them, and what is going on."""

    o: Ontology
    now: float = 0.0
    caretakers: set[str] = field(default_factory=lambda: {"Owner"})
    pets: dict[str, Pet] = field(default_factory=dict)
    given: dict[str, list[Felt]] = field(default_factory=dict)  # what reaches whom while something goes on
    after: list[tuple[str, Felt, float]] = field(default_factory=list)  # whom, what, and until when: what a finished action still does

    def __post_init__(self) -> None:
        states = [i for i in self.o.all("InfluenceDefinition") if i["during"] != "Egg" and not i["where"]]
        kinds = ("StateDefinition", "TraitDefinition")
        self.influences = [i for i in states if any(self.o.is_kind_of(i["effect"], kind) for kind in kinds)]

    def add(self, name: str, age_days: float = 100.0) -> Pet:
        self.pets[name] = Pet(self, name, self.now - age_days * DAY)
        return self.pets[name]

    def reaching(self, pet: Pet) -> list[Felt]:
        return self.given.get(pet.name, []) + [felt for name, felt, ends in self.after if name == pet.name and ends > self.now]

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
                return [name for name in self.pets if name not in inside]
            if to in ("Best", "Rest"):
                return [name for name in inside if (name == best) == (to == "Best")]
            return [name for name in ([other, *rivals] if to == "Other" else [people.get(to)]) if name in self.pets]

        def level(emission: Entry, name: str) -> float:
            asked = self.pets.get(doer) or self.pets[name]  # what a caretaker does has nobody's body behind it
            return emission["level"] * asked.scaled(emission["scaledBy"], Felt("", 0, receive(name), d.name), how_well)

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
        for name in inside:
            self.were_together(self.pets[name], doer, other)

    def answer(self, pet: Pet, action: Entry, other: str | None, sign: Sign, seconds: float) -> None:
        for dimension in self.o.all("DimensionDefinition"):
            if "Answer" in dimension["credits"] and dimension["delay"] and dimension["delay"]["signal"] is None:
                pet.traces.append(Trace(dimension.name, action.name, other, sign, seconds, self.now + seconds))

    def were_together(self, pet: Pet, doer: str, other: str | None) -> None:
        """With a caretaker that is only what the caretaker does."""
        who = other if pet.name == doer else doer
        if who is None or (who in self.caretakers and who != doer):
            return
        pet.relations[who] = (pet.relations.get(who, (self.now, 0.0))[0], self.now)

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
            step = min([longest, end - self.now, *(ends - self.now for _, _, ends in self.after if ends > self.now)])
            for pet in self.pets.values():
                pet.feel(step)
            self.now += step
            for pet in self.pets.values():
                pet.learn()
            self.after = [one for one in self.after if one[2] > self.now + 1e-6]
