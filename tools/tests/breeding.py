"""Breeds circles of friends over many generations, by section 7 of docs/SIMULATION.md and with the samples' own numbers.

It is no simulation. Nobody lives here: whoever is born is grown, and has young once with a friend's pet that is no close relative, by how
far back the samples look. Each of the two homes gets one, and whoever finds nobody tries again with the next generation. What that leaves
out: that friends don't all meet, have several pets at once and choose them, also for their looks, and that a pet likes one better than
another. A body is what its genes make of it, without what a life would add. What each passing on comes to is judged by the build's own code
(`kinship.differences`), which knows nothing of how it was made here.

One thing is simpler than on the page: draws come one after another from one seed, and don't each say what they are for. That two phones
come to the same by them is what test_inheritance.py is about.
"""

from __future__ import annotations

import hashlib
import itertools
import json
import math
import random
from collections import Counter
from collections.abc import Iterator, Sequence
from dataclasses import dataclass, field
from statistics import mean, median

from morrow_ontology.cli import ROOT
from morrow_ontology.inheritance import has_skin, room_for, round_channels, shorter_way, sorts_of_founder
from morrow_ontology.model import LIFE, Entry, Ontology, Reader, load, parse_json
from morrow_ontology.population import shown


def country_drawn(o: Ontology, u: float) -> tuple[str, str]:
    """In which kind of home an egg is found, and in which kind of place there (section 11, An egg in the grass)."""
    found = sorted(home.name for home in o.all("HomeKindDefinition") if home["eggLiesIn"])
    kind = found[int(u * len(found))]
    return kind, o.entry(kind)["eggLiesIn"]


def line_drawn(o: Ontology, species: str, home_kind: str, u: float) -> str | None:
    """Which line a founder comes of (section 7, Lines)."""
    found = [line.name for line in o.all("LineDefinition") if line["ofSpecies"] == species and line["foundIn"] == home_kind]
    return sorted(found)[int(u * len(found))] if found else None


COORDINATES = ("along", "around", "leaning", "turned", "rolled")
ROUND = ("around", "turned", "rolled")
ADDS = ("Copy", "Extend", "Graft")
type Sprout = dict  # as it is saved, but with its levels by name, and where those begin that say so themselves
type Block = dict[str, dict[str, dict]]  # "alleles" and "sprouts", each by address
type GeneSet = dict[str, Block]


@dataclass
class Pet:
    key: str
    first: GeneSet = field(repr=False)  # a family would print every one of its forebears, as often as it has them
    second: GeneSet = field(repr=False)
    parents: tuple[Pet, ...] = field(default=(), repr=False)
    generation: int = 0
    line: str | None = None  # of a founder, which one it was drawn from. Nothing that comes after asks


@dataclass(frozen=True)
class Part:
    kind: str  # the founder's sprout that it all began with, such as "eye"
    region: str  # where the line of parts it is in begins
    deep: int
    twice: bool
    measures: dict[str, float]
    went: str | None = None  # the direction it took, if it had one to take

    @property
    def size(self) -> float:
        return max(self.measures.get("Channel_Length", 0.0), self.measures.get("Channel_Width", 0.0))


@dataclass
class Body:
    itself: dict[str, float]
    parts: list[Part]  # one of each pair
    left_out: int  # how many more there were than a body can show
    full_blocks: int  # how many blocks of its genome hold all that one can
    got: float = 1.0  # how much of what its parts were to grow there was skin for

    @property
    def count(self) -> int:
        return sum(2 if part.twice else 1 for part in self.parts)


def bare(name: str) -> str:
    return name.removeprefix("life:")


def new_address(origin: str, which: str, mutation: str, block: str, source: str) -> str:
    """Where something is that a mutation adds: a print of where it comes from, as long in any generation."""
    return hashlib.sha256("\x1f".join((origin, which, mutation, block, source)).encode()).hexdigest()[:32]


def is_itself(sprout: Sprout) -> bool:
    return sprout["onRegion"] is None and sprout["onSprout"] is None


def line(sprout: Sprout, others: dict[str, Sprout]) -> list[Sprout]:
    found = [sprout]
    while found[-1]["onSprout"] is not None:
        found.append(others[found[-1]["onSprout"]])
    return found


def twice(sprout: Sprout, others: dict[str, Sprout]) -> bool:
    return any(one["mirrored"] for one in line(sprout, others))


def grafts_from(inherited: GeneSet) -> list[tuple[str, str]]:
    """All that a graft can come beside or on, in the order in which it is drawn from: never the body itself, and nothing of a block that
    holds something unknown."""
    known = {name: block["sprouts"] for name, block in inherited.items() if not block.get("unknowns")}
    return sorted((name, address) for name, sprouts in known.items() for address, one in sprouts.items() if not is_itself(one))


@dataclass
class Breeder:
    o: Ontology
    seed: int
    kinds: dict[str, str] = field(default_factory=dict)  # by address: which founder's sprout it descends from

    def __post_init__(self) -> None:
        self.chance = random.Random(self.seed)
        self.species = self.o.entry("Species_Morrow")
        self.limits = self.species["bodyLimits"]
        self.mutations = self.o.all("MutationDefinition")
        self.circles = round_channels(self.o)
        self.sorts = {sort.name: blocks for sort, _, blocks in sorts_of_founder(self.o)}
        self.lines = [line.name for line in self.o.all("LineDefinition")]
        self.serial = 0

    # ---- Founders ----

    def founder(self, line: str | None = None) -> Pet:
        """A founder of a line, or of none, with just what its species says."""
        self.serial += 1
        return Pet(f"founder/{self.serial}", self.founded(line), self.founded(line), line=line)

    def friends(self, count: int) -> list[Pet]:
        """A founder for each of so many friends, of as many lines as there are."""
        drawn: list[str | None] = []
        while len(drawn) < count:
            drawn += self.chance.sample(self.lines, len(self.lines)) or [None]
        return [self.founder(line) for line in drawn[:count]]

    def drawn(self, given: Entry) -> float:
        return min(1.0, max(0.0, given["founderMean"] + given["founderSpread"] * self.chance.triangular(-1, 1, 0)))

    def founded(self, line: str | None = None) -> GeneSet:
        found: GeneSet = {}
        for block in self.sorts[line or self.species.name]:
            alleles = {
                a["address"]: {"address": a["address"], "gene": a["gene"], "level": self.drawn(a), "copiedFrom": None}
                for a in block["foundsAlleles"]
            }
            sprouts = {}
            for s in block["foundsSprouts"]:
                self.kinds[s["address"]] = s["address"]
                sprouts[s["address"]] = {
                    **{key: s[key] for key in ("address", "onRegion", "onSprout", "mirrored", *COORDINATES)},
                    **({"rolled": None} if s["onRegion"] is None and s["onSprout"] is None else {}),  # the body itself has no such side
                    "levels": {level["quality"]: self.drawn(level) for level in s["foundsLevels"]},
                    "starts": {
                        level["quality"]: level["startingLevel"] for level in s["foundsLevels"] if level["startingLevel"] is not None
                    },
                    "copiedFrom": None,
                    "copiedFromBlock": None,
                }
            found[block["block"]] = {"alleles": alleles, "sprouts": sprouts}
        return found

    # ---- Passing on ----

    def child(self, one: Pet, other: Pet) -> Pet:
        self.serial += 1
        origin = f"{self.serial}/origin/1"
        first, second = self.passed(one, origin, "First"), self.passed(other, origin, "Second")
        return Pet(f"child/{self.serial}", first, second, (one, other), max(one.generation, other.generation) + 1)

    def gene(self, pet: Pet, gene: str) -> float:
        variants = [
            tuple(
                {a["address"]: (a["gene"], a["level"]) for a in inherited[block]["alleles"].values()}
                for inherited in (pet.first, pet.second)
            )
            for block in pet.first
        ]
        return shown(self.o, gene, variants)

    def passed(self, parent: Pet, origin: str, which: str) -> GeneSet:
        was = {block: self.chance.choice((parent.first, parent.second))[block] for block in parent.first}
        now = {
            name: {
                "alleles": {address: dict(one) for address, one in block["alleles"].items()},
                "sprouts": {address: {**one, "levels": dict(one["levels"])} for address, one in block["sprouts"].items()},
            }
            for name, block in was.items()
        }
        rates = {}
        for mutation in self.mutations:
            rate = mutation["mutationChance"]
            for factor in mutation["scaledBy"]:
                rate *= self.gene(parent, factor["quantity"])
            rates[mutation.name] = rate
        self.change(now, rates)
        self.add(was, now, rates, origin, which)
        self.lose(was, now, rates)
        return now

    def happen(self, does: tuple[str, ...], to: str, rates: dict[str, float]) -> Iterator[tuple[Entry, float]]:
        yield from ((m, rates[m.name]) for m in self.mutations if m["does"] in does and m["appliesTo"] == to)

    def change(self, now: GeneSet, rates: dict[str, float]) -> None:
        """Shift and Move. All that fall on one level are added up before it is kept in range."""
        chance = self.chance
        for block in now.values():
            for allele in block["alleles"].values():
                by = [m["mutationSize"] for m, rate in self.happen(("Shift",), "Alleles", rates) if chance.random() < rate]
                if by:
                    allele["level"] = min(1.0, max(0.0, allele["level"] + sum(chance.uniform(-size, size) for size in by)))
            for sprout in block["sprouts"].values():
                levels = sprout["levels"]
                for m, rate in self.happen(("Shift",), "Sprouts", rates):
                    size, moved = m["mutationSize"], sprout.setdefault("moved", {})
                    for quality in levels:
                        if (not m["onlyTo"] or quality in m["onlyTo"]) and chance.random() < rate:
                            moved[quality] = moved.get(quality, 0.0) + chance.uniform(-size, size)
                for quality, far in sprout.pop("moved", {}).items():
                    there = levels[quality] + far
                    levels[quality] = there % 1.0 if quality in self.circles else min(1.0, max(0.0, there))
                for m, rate in self.happen(("Move",), "Sprouts", rates):
                    if chance.random() < rate:
                        for name in (name for name in COORDINATES if sprout[name] is not None):
                            there = sprout[name] + chance.uniform(-m["mutationSize"], m["mutationSize"])
                            sprout[name] = there % 1.0 if name in ROUND else min(1.0, max(0.0, there))

    def beside(self, sprout: Sprout, size: float) -> dict[str, float]:
        far, round_it = (self.chance.choice((-1, 1)) * self.chance.uniform(size / 2, size) for _ in range(2))
        along = sprout["along"] + far if 0 <= sprout["along"] + far <= 1 else sprout["along"] - far
        return {"along": min(1.0, max(0.0, along)), "around": (sprout["around"] + round_it) % 1.0}

    def add(self, was: GeneSet, now: GeneSet, rates: dict[str, float], origin: str, which: str) -> None:
        """Copy, Extend and Graft, in the order of a draw each has for that, as far as the limits go."""
        chance, limits = self.chance, self.limits
        for name, block in was.items():
            for m, rate in self.happen(("Copy",), "Alleles", rates):
                for address in block["alleles"]:
                    if chance.random() < rate and self.held(now[name]) < limits["mostOccurrences"]:
                        new = new_address(origin, which, m.name, name, address)
                        now[name]["alleles"][new] = {**block["alleles"][address], "address": new, "copiedFrom": address}
        drawn = [
            (chance.random(), m, name, address)
            for m, rate in self.happen(ADDS, "Sprouts", rates)
            for name, block in was.items()
            for address, sprout in block["sprouts"].items()
            if not is_itself(sprout) and chance.random() < rate
        ]
        places = grafts_from(was)
        gained: Counter[str] = Counter()
        for _, m, name, address in sorted(drawn, key=lambda one: one[0]):
            source, there = now[name]["sprouts"][address], name
            new = {**source, "levels": dict(source["levels"]), "copiedFrom": address, "copiedFromBlock": None}
            pair = twice(source, now[name]["sprouts"])
            if m["does"] == "Copy":
                new.update(self.beside(source, m["mutationSize"]))
            elif m["does"] == "Extend":
                new.update(onRegion=None, onSprout=address, along=1.0, mirrored=False)
            else:
                there, by = chance.choice(places)
                others = now[there]["sprouts"]
                beside, on_pair = others[by], twice(others[by], others)
                if chance.random() < 0.5:
                    under = beside["onSprout"] is not None and twice(others[beside["onSprout"]], others)
                    new.update(self.beside(beside, m["mutationSize"]), onRegion=beside["onRegion"], onSprout=beside["onSprout"])
                    new["mirrored"] = (pair or on_pair) and not under
                else:
                    new.update(onRegion=None, onSprout=by, along=chance.random(), around=chance.random(), mirrored=pair and not on_pair)
                new["copiedFromBlock"] = name if there != name else None
            into = now[there]
            new["address"] = new_address(origin, which, m.name, name, address)
            deep = len(line(new, {**into["sprouts"], new["address"]: new}))
            room = gained[there] < limits["additionsPerPassing"] and self.held(into) < limits["mostOccurrences"]
            if room and deep <= limits["deepestBranching"]:
                gained[there] += 1
                into["sprouts"][new["address"]] = new
                self.kinds[new["address"]] = self.kinds[address]

    def held(self, block: Block) -> int:
        return len(block["alleles"]) + len(block["sprouts"])

    def lose(self, was: GeneSet, now: GeneSet, rates: dict[str, float]) -> None:
        """What is lost goes with all that is on it by now, unless that would leave nothing of its block's sprouts."""
        for name, block in was.items():
            sprouts = now[name]["sprouts"]
            for to, held in (("alleles", block["alleles"]), ("sprouts", block["sprouts"])):
                gone = {
                    address
                    for m, rate in self.happen(("Lose",), to.capitalize(), rates)
                    for address, one in held.items()
                    if (to == "alleles" or not is_itself(one)) and self.chance.random() < rate
                }
                if to == "sprouts":
                    gone = {address for address, one in sprouts.items() if gone & {under["address"] for under in line(one, sprouts)}}
                    gone = set() if len(gone) == len(sprouts) else gone
                for address in gone:
                    del now[name][to][address]

    # ---- Growing ----

    def body(self, pet: Pet) -> Body:
        o, chosen, full, itself = self.o, [], 0, {}
        for name in pet.first:
            both = (pet.first[name], pet.second[name])
            full += sum(self.held(one) >= self.limits["mostOccurrences"] for one in both)
            how = o.entry(name)["scaffoldExpression"]
            if how == "Blended":
                (one, other) = (next(iter(each["sprouts"].values()))["levels"] for each in both)
                itself = {key: self.halfway(key, one[key], other[key]) for key in one}
            elif how is not None:
                pick = (max if how == "Fuller" else min)(len(one["sprouts"]) for one in both)
                equals = [one["sprouts"] for one in both if len(one["sprouts"]) == pick]
                sprouts = self.of(pet, name).choice(equals)
                chosen += [(len(line(s, sprouts)), name, s["address"], s, sprouts) for s in sprouts.values()]
        shown_parts, room, left_out = [], self.limits["mostParts"], 0
        for deep, _, address, sprout, sprouts in sorted(chosen, key=lambda one: one[:3]):
            pair = twice(sprout, sprouts)
            room -= 2 if pair else 1
            if room < 0 or left_out:
                left_out += 1
                continue
            region = line(sprout, sprouts)[-1]["onRegion"]
            shown_parts.append(Part(self.kinds[address], region, deep, pair, *self.grown(sprout, self.of(pet, address))))
        return Body(itself, shown_parts, left_out, full, self.share(shown_parts))

    def of(self, pet: Pet, what: str) -> random.Random:
        """What is left to chance as a body begins is drawn once and for good, from where it comes from."""
        return random.Random(f"{self.seed}/{pet.key}/{what}")

    def halfway(self, name: str, one: float, other: float) -> float:
        return (one + shorter_way(one, other) / 2) % 1.0 if name in self.circles else (one + other) / 2

    def grown(self, sprout: Sprout, chance: random.Random) -> tuple[dict[str, float], str | None]:
        """How far each measure gets by itself: all the way it has time for, or only until its part went another way. And which way."""
        o, levels, starts = self.o, sprout["levels"], sprout["starts"]
        ways = {name: level for name, level in levels.items() if o.is_kind_of(name, "DirectionDefinition")}
        went = chance.choice([name for name, level in ways.items() if level == max(ways.values())]) if ways else None
        grown = {}
        for name in levels.keys() - ways.keys():
            channel = o.entry(name)
            window = o.entry(channel["developsDuring"])
            until = window["closesAtDay"]
            if went and name not in o.entry(went)["favors"] and window["countsFrom"] == "Hatching":
                until = min(until or 99, o.entry(o.entry(went)["developsDuring"])["closesAtDay"])
            hours = 24 * ((until or 30) - window["opensAtDay"]) * (0.5 if window["plasticityCurve"] != "Constant" else 1)
            begins = starts.get(name, channel["startingLevel"])
            way = shorter_way(begins, levels[name]) if name in self.circles else levels[name] - begins
            grown[name] = (begins + way * (1 - 2 ** (-hours / channel["halfLifeHours"]))) % 1.0000001
        return grown, went

    def reckoned(self, body: Body) -> dict[str, float]:
        """What each reading of parts comes to by itself, before it is made a level. What goes by lines of parts is left out."""
        found = {}
        for reading in self.o.all("ReadingDefinition"):
            how = reading["reckonedFrom"]
            if how.cls.name != "BodyMeasure" or how["gathers"] == "Longest":
                continue
            there = [part for part in body.parts if all(self.fits(part, test) for test in how["where"])]
            each = [math.prod(part.measures.get(name, 0.0) for name in how["multiplies"]) for part in there]
            if how["gathers"] == "Largest":
                found[reading.name] = max(each, default=0.0)
            else:
                found[reading.name] = sum(much * (2 if part.twice else 1) for part, much in zip(there, each))
        return found

    def fits(self, part: Part, test: Entry) -> bool:
        if test.cls.name == "RegionTest":
            return part.region == test["growsFrom"]
        if test.cls.name == "DirectionTest":
            return part.went == test["wentToward"]
        level = part.measures.get(test["channel"])
        return level is not None and (test["atLeast"] or 0) <= level < (test["below"] or math.inf)

    def share(self, parts: list[Part]) -> float:
        """What competes gets as much less as there is too little of. Says how much of what was to grow there is."""
        got = 1.0
        for allocation in self.o.all("AllocationDefinition"):
            takes = {use["channel"]: use["takes"] for use in allocation["uses"]}
            whole = room_for(allocation, sum(2 if p.twice else 1 for p in parts if has_skin(self.o, allocation, set(p.measures))))
            asked = sum((2 if p.twice else 1) * takes[name] * p.measures[name] for p in parts for name in takes if name in p.measures)
            if asked > whole:
                got = min(got, whole / asked)
                for part in parts:
                    part.measures.update({name: part.measures[name] * whole / asked for name in takes if name in part.measures})
        return got

    # ---- Judged by the build ----

    def saved(self, inherited: GeneSet) -> Entry:
        """A set as a save has it, read by the build."""

        def sprout(one: Sprout) -> dict:
            levels = [
                {"quality": f"life:{name}", "level": level, **({"startingLevel": one["starts"][name]} if name in one["starts"] else {})}
                for name, level in one["levels"].items()
            ]
            links = {key: f"life:{one[key]}" for key in ("onRegion", "copiedFromBlock") if one[key]}
            rest = {key: one[key] for key in ("address", "onSprout", "copiedFrom", *COORDINATES) if one[key] is not None}
            return {**rest, **links, **({"mirrored": True} if one["mirrored"] else {}), "inheritedLevels": levels}

        def allele(one: dict) -> dict:
            return {key: f"life:{value}" if key == "gene" else value for key, value in one.items() if value is not None}

        blocks = [
            {
                "block": f"life:{name}",
                **({"alleles": [allele(one) for one in block["alleles"].values()]} if block["alleles"] else {}),
                **({"sprouts": [sprout(one) for one in block["sprouts"].values()]} if block["sprouts"] else {}),
                **({"unknowns": [{**one, "rulesVersion": 9, "content": "{}"} for one in block["unknowns"]]} if "unknowns" in block else {}),
            }
            for name, block in inherited.items()
        ]
        reader = Reader(self.o, "genome.jsonld")
        read = reader.read_object(self.o.classes["GeneSet"], parse_json(json.dumps({"blocks": blocks})), LIFE.Some_Set, "set")
        assert reader.problems == [], reader.problems
        return read


# ---- How unlike two bodies are ----


def unlike(one: Body, others: Sequence[Body], circles: set[str]) -> float:
    """From 0 for somebody who looks just like these to 1 for one who has nothing in common with them. Each region goes by whichever of them
    is likest there, because a child has the ears of one parent and the back of the other. There each part is held against the likest one,
    a large one counts for more than a small one, and one that has no match counts in full."""

    def apart(a: dict[str, float], b: dict[str, float]) -> float:
        names = a.keys() | b.keys()
        far = (
            2 * abs(shorter_way(a[n], b[n])) if n in circles and n in a and n in b else abs(a.get(n, 0.0) - b.get(n, 0.0)) for n in names
        )
        return min(1.0, 2 * sum(far) / len(names))

    def there(region: str, other: Body) -> tuple[float, float]:
        """How far they are apart on one region, and how much there is of them."""
        both = [[part for part in body.parts if part.region == region] for body in (one, other)]
        pairs = [(apart(a.measures, b.measures), i, j) for i, a in enumerate(both[0]) for j, b in enumerate(both[1])]
        total, weight, done = 0.0, 0.0, (set(), set())
        for far, i, j in sorted(pairs):
            if i not in done[0] and j not in done[1]:
                done[0].add(i)
                done[1].add(j)
                size = max(both[0][i].size, both[1][j].size)
                total, weight = total + size * far, weight + size
        for parts, matched in zip(both, done):
            alone = sum(part.size for i, part in enumerate(parts) if i not in matched)
            total, weight = total + alone, weight + alone
        return total, weight

    found = [(min(apart(one.itself, other.itself) for other in others), 1.0)]
    for region in {part.region for body in (one, *others) for part in body.parts}:
        found.append(min((there(region, other) for other in others), key=lambda way: way[0] / way[1] if way[1] else 0.0))
    return sum(total for total, _ in found) / sum(weight for _, weight in found)


def beginnings(pet: Pet) -> list[Pet]:
    """The founders somebody descends from, each once."""
    found, frontier = {}, [pet]
    while frontier:
        found.update({one.key: one for one in frontier if not one.parents})
        frontier = list({parent.key: parent for one in frontier for parent in one.parents}.values())
    return list(found.values())


def forebears(pet: Pet, within: int) -> set[str]:
    keys, frontier = {pet.key}, [pet]
    for _ in range(within):
        frontier = [parent for one in frontier for parent in one.parents]
        keys |= {one.key for one in frontier}
    return keys


# ---- Many generations ----


@dataclass
class Row:
    """What one generation of a circle of friends looks like."""

    generation: int
    to_parents: float  # how unlike its two parents
    to_strangers: float  # how unlike two others of its generation
    to_founders: float  # how unlike the likest of the founders it descends from
    parts: float
    most_parts: int
    bare: float  # the portion of bodies with fewer parts than any founder has
    new: float  # the portion of parts that are somewhere no founder has any of that kind
    size: float  # of a part in the middle, by size
    small: float  # the portion of bodies whose parts are nearly all tiny
    full: float  # the portion of bodies that show all a body can, or have a block that holds all it can


def circle(breeder: Breeder, friends: int, generations: int) -> Iterator[list[Pet]]:
    """A circle of friends, each with one pet to a generation. Any two whose pets aren't close relatives have young, in no order, and each
    of them gets one. Whoever finds nobody still has their pet with the next generation. It ends where nobody can have young any more."""
    close, now = breeder.o.entry("Pairing_Friends")["notWithin"], breeder.friends(friends)
    yield now
    for _ in range(generations):
        known, young = [forebears(pet, close) for pet in now], {}
        for one, other in itertools.combinations(breeder.chance.sample(range(friends), friends), 2):
            if one not in young and other not in young and not known[one] & known[other]:
                young |= {home: breeder.child(now[one], now[other]) for home in (one, other)}
        if not young:
            return
        now = [young.get(home, pet) for home, pet in enumerate(now)]
        yield now


def row(breeder: Breeder, generation: int, pets: list[Pet]) -> Row:
    at_home = {(part.kind, part.region) for sort in breeder.sorts for part in breeder.body(breeder.founder(sort)).parts}
    bodies = [breeder.body(pet) for pet in pets]
    parents, strangers, founders = [], [], []
    for i, (pet, body) in enumerate(zip(pets, bodies)):
        strangers.append(unlike(body, (bodies[i - 1], bodies[i - 2]), breeder.circles))
        if pet.parents:
            parents.append(unlike(body, [breeder.body(parent) for parent in pet.parents], breeder.circles))
            founders.append(min(unlike(body, [breeder.body(one)], breeder.circles) for one in beginnings(pet)[:16]))
    parts, founded = (
        [part for body in bodies for part in body.parts],
        min(breeder.body(breeder.founder(sort)).count for sort in breeder.sorts),
    )
    return Row(
        generation,
        mean(parents) if parents else 0.0,
        mean(strangers),
        mean(founders) if founders else 0.0,
        mean(body.count for body in bodies),
        max(body.count for body in bodies),
        mean(body.count < founded for body in bodies),
        mean((part.kind, part.region) not in at_home for part in parts) if parts else 0.0,
        median(part.size for part in parts) if parts else 0.0,
        mean(bool(body.parts) and sum(part.size < 0.15 for part in body.parts) > 0.8 * len(body.parts) for body in bodies),
        mean(body.left_out > 0 or body.full_blocks > 0 for body in bodies),
    )


def table(circles: int = 5, friends: int = 40, at: tuple[int, ...] = (0, 1, 5, 20, 100)) -> str:
    """What families come to, in Markdown: one line for each circle of friends and generation."""
    lines = [
        "| Circle | Generation | Unlike its parents | Unlike two others | Unlike its founders | Parts (most) | In new places | Full |",
        "| --- | --- | --- | --- | --- | --- | --- | --- |",
    ]
    o = load(ROOT)
    for seed in range(circles):
        breeder = Breeder(o, seed)
        for generation, pets in enumerate(circle(breeder, friends, max(at))):
            if generation in at:
                r = row(breeder, generation, pets)
                shares = " | ".join(f"{share:.0%}" if generation else "" for share in (r.to_parents, r.to_strangers, r.to_founders))
                if not generation:
                    shares = f" | {r.to_strangers:.0%} | "
                lines.append(f"| {seed + 1} | {generation} | {shares} | {r.parts:.0f} ({r.most_parts}) | {r.new:.0%} | {r.full:.0%} |")
    return "\n".join(lines)


if __name__ == "__main__":
    print(table())
