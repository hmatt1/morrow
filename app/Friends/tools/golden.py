"""Writes what the Swift package goes by and what it has to come to, from the ontology and the models in tools/.

    uv run python app/Friends/tools/golden.py            writes rules.json and the golden files
    uv run python app/Friends/tools/golden.py --check    says which of them are out of date

- `Resources/rules.json`: the rules two homes pair under, and the form of everything they tell each other. Only what is in the ontology.
- `Golden/breeding.json`: families over many generations, bred here by section 7 of docs/SIMULATION.md with a chance that says what
  each draw is for. Every child is judged by the build's own code (`kinship.py`), which knows nothing of how it was made, and the
  families have to look like those of tools/tests/breeding.py. Otherwise nothing is written.
- `Golden/life.json`: what a life gets from a visit and what becomes of it, told by life.py. LIFE.md says what it is for.
- `Golden/stories.json`: the random stories of tools/tests/homes.py and tools/tests/test_partners.py, by a print of what happened.
"""

from __future__ import annotations

import hashlib
import hmac
import itertools
import json
import math
import random
import sys
from collections import Counter
from collections.abc import Iterator
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/tests"))

import breeding  # noqa: E402
import homes  # noqa: E402
import life  # noqa: E402
import test_partners as partners  # noqa: E402
from morrow_ontology.inheritance import round_channels  # noqa: E402
from morrow_ontology.kinship import pairing_problems  # noqa: E402
from morrow_ontology.model import LIFE, Entry, Ontology, Reader, load, parse_json  # noqa: E402

HERE = ROOT / "app/Friends"
RULES = HERE / "Sources/MorrowFriends/Resources/rules.json"
GOLDEN = HERE / "Tests/MorrowFriendsTests/Golden"
VERSION = 1  # the version of the rules that the samples are, until the ontology says so itself


# ---- What is taken from the ontology ----


def rules(o: Ontology) -> dict[str, Any]:
    circles, world = round_channels(o), o.entry("WorldRules_Standard")

    def since(entry: Entry) -> int:
        return entry["knownSince"]

    def factor(f: Entry) -> dict[str, Any]:
        return {"gene": f["quantity"], "curve": f["curve"], "inverted": f["inverted"]}

    return {
        "version": VERSION,
        "species": {
            s.name: {key: s["bodyLimits"][key] for key in ("mostOccurrences", "deepestBranching", "additionsPerPassing")}
            for s in o.all("SpeciesDefinition")
            if s["bodyLimits"]
        },
        "blocks": {
            b.name: {"since": since(b), **({"expression": b["scaffoldExpression"]} if b["scaffoldExpression"] else {})}
            for b in o.all("BlockDefinition")
        },
        "genes": {
            g.name: {"expression": g["geneExpression"], "unmatched": g["unmatched"], "combining": g["combining"], "since": since(g)}
            for g in o.all("GeneDefinition")
        },
        "qualities": {
            q.name: {
                "goesRound": q.name in circles,
                "isDirection": q.cls.name == "DirectionDefinition",
                "isClearness": q.get("primitive") == "Clearness",
                "since": since(q),
            }
            for cls in ("GrowthChannelDefinition", "DirectionDefinition")
            for q in o.all(cls)
        },
        "regions": {r.name: since(r) for r in o.all("RegionDefinition")},
        "mutations": [
            {
                "name": m.name,
                "does": m["does"],
                "appliesTo": m["appliesTo"],
                "onlyTo": sorted(m["onlyTo"]),
                "chance": m["mutationChance"],
                "size": m["mutationSize"] or 0.0,
                "scaledBy": [factor(f) for f in m["scaledBy"]],
            }
            for m in sorted(o.all("MutationDefinition"), key=lambda m: m.name)
        ],
        "pairings": {p.name: {"notWithin": p["notWithin"], "offspring": p["offspring"]} for p in o.all("PairingDefinition")},
        "contests": {a.name: a["contest"]["luck"] for a in o.all("ActionDefinition") if a["contest"]},
        "bonds": {
            a.name: {"begins": a["bond"] == "Begins", **({"notWithin": a["notWithin"]} if a["notWithin"] is not None else {})}
            for a in o.all("ActionDefinition")
            if a["bond"]
        },
        "partnersAtOnce": world["partnersAtOnce"],
        "bondsKeptDays": world["bondsKeptDays"],
    }


TOLD = ("Offer", "Pairing", "Introduction", "SharedEvent", "VisitThing", "BondTold", "SeenLevel")
FREE = {"nameShown", "content"}  # text in which anything may stand. All other text is a key


def forms(o: Ontology) -> dict[str, Any]:
    """The form of everything that is told, and of all that is in it."""
    found: dict[str, Any] = {}
    waiting = list(TOLD)
    while waiting:
        name = waiting.pop()
        if name in found:
            continue
        found[name] = {}
        for field in o.classes[name].fields.values():
            says: dict[str, Any] = {}
            if field.kind == "text":
                says["kind"] = "text" if field.name in FREE else "key"
            elif field.kind == "reference":
                says["kind"] = "name"
            elif field.kind == "choice":
                says |= {"kind": "choice", "choices": list(field.choices)}
            elif field.kind == "nested":
                says |= {"kind": "nested", "of": field.range}
                waiting.append(field.range)
            else:
                says["kind"] = field.kind
                if field.kind == "number":
                    says |= {"whole": True} if field.range == "integer" else {}
                    low, high = (field.unit.lowest, field.unit.highest) if field.unit else (None, None)
                    says |= {key: value for key, value in (("low", low), ("high", high)) if value is not None}
            found[name][field.name] = says | ({"required": True} if field.required else {}) | ({"many": True} if field.many else {})
    return found


# ---- Canonical JSON, as the page asks (RFC 8785) ----


def es_number(x: float) -> str:
    """As ECMAScript writes it. The digits are the same as Python's, and the point goes elsewhere."""
    if x == 0:
        return "0"
    sign, digits, exponent = ("-" if x < 0 else ""), *_digits(abs(float(x)))
    n, point = len(digits), exponent
    if n <= point <= 21:
        return sign + digits + "0" * (point - n)
    if 0 < point <= 21:
        return f"{sign}{digits[:point]}.{digits[point:]}"
    if -6 < point <= 0:
        return f"{sign}0.{'0' * -point}{digits}"
    return f"{sign}{digits[0]}{'.' + digits[1:] if n > 1 else ''}e{point - 1:+d}"


def _digits(x: float) -> tuple[str, int]:
    mantissa, _, power = f"{x!r}".partition("e")
    whole, _, rest = mantissa.partition(".")
    digits, point = whole + rest, len(whole) + int(power or 0)
    stripped = digits.lstrip("0")
    point -= len(digits) - len(stripped)
    return stripped.rstrip("0") or "0", point


def canonical(value: Any) -> str:
    if isinstance(value, dict):
        fields = sorted(value.items(), key=lambda item: item[0].encode("utf-16-be"))
        return "{" + ",".join(f"{canonical(key)}:{canonical(one)}" for key, one in fields) + "}"
    if isinstance(value, list):
        return "[" + ",".join(map(canonical, value)) + "]"
    if isinstance(value, bool) or value is None or isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    return es_number(value)


# ---- Breeding by the page ----


def drawn(*what: str) -> float:
    """simulation/numbers.py"""
    digest = hashlib.sha256("\x1f".join(what).encode()).digest()
    return ((int.from_bytes(digest[:8], "big") >> 12) + 0.5) / 4503599627370496.0


def far(u: float, size: float) -> float:
    return (u * 2.0 - 1.0) * size


def within(x: float) -> float:
    return min(1.0, max(0.0, x))


def circled(x: float) -> float:
    y = x - math.floor(x)
    return 0.0 if y >= 1.0 else y


def beside(other: dict[str, Any], size: float, along: float, around: float) -> dict[str, float]:
    """Where a copy sits: half of the size away at least, either way. At an end it goes as far the other way instead."""

    def away(x: float) -> float:
        return size * (x - 1.0 if x < 0 else x + 1.0) / 2.0

    there = other["along"] + away(along)
    there = there if 0.0 <= there <= 1.0 else other["along"] - away(along)
    return {"along": within(there), "around": circled(other["around"] + away(around))}


class ByThePage(breeding.Breeder):
    """The same families as in breeding.py, but each draw says what it is for. What is passed on is a function of its origin alone."""

    def child(self, one: breeding.Pet, other: breeding.Pet) -> breeding.Pet:
        raise NotImplementedError("children come in pairs here, of two offers")

    def pair(self, one: breeding.Pet, other: breeding.Pet, offers: tuple[str, str]) -> tuple[breeding.Pet, breeding.Pet]:
        """Both children of one pairing. `one` is the parent whose key comes first, and `offers` are in that order."""
        key, born = "+".join(offers), []
        for place in (1, 2):
            origin = f"{key}/origin/{place}"
            first, second = self.passed_on(one, origin, "First"), self.passed_on(other, origin, "Second")
            born.append(breeding.Pet(f"{key}/child/{place}", first, second, (one, other), max(one.generation, other.generation) + 1))
        return born[0], born[1]

    def passed_on(self, parent: breeding.Pet, origin: str, which: str) -> breeding.GeneSet:
        def chance(m: Entry, block: str, address: str, target: str, asked: str) -> float:
            return drawn(origin, which, m.name, block, address, target, asked)

        whole, limits, circles = "all of it", self.limits, self.circles
        names = sorted({*parent.first, *parent.second})
        taken = {name: parent.first if drawn(origin, which, name, "which variant") < 0.5 else parent.second for name in names}
        was = {name: one[name] for name, one in taken.items() if name in one}
        now: breeding.GeneSet = {
            name: {
                "alleles": {a: dict(one) for a, one in sorted(block["alleles"].items())},
                "sprouts": {a: {**one, "levels": dict(one["levels"])} for a, one in sorted(block["sprouts"].items())},
            }
            for name, block in was.items()
        }
        rates, mutations = {}, sorted(self.mutations, key=lambda m: m.name)
        for m in mutations:
            rates[m.name] = m["mutationChance"]
            for f in m["scaledBy"]:
                rates[m.name] *= self.gene(parent, f["quantity"])

        def every(does: tuple[str, ...], to: str) -> list[Entry]:
            return [m for m in mutations if m["does"] in does and m["appliesTo"] == to]

        def happens(m: Entry, block: str, address: str, target: str = whole) -> bool:
            return chance(m, block, address, target, "whether") < rates[m.name]

        # 1. Shift and Move: all that fall on one level or coordinate are added up first.
        for name, block in now.items():
            for address, allele in block["alleles"].items():
                by = 0.0
                for m in every(("Shift",), "Alleles"):
                    if (not m["onlyTo"] or allele["gene"] in m["onlyTo"]) and happens(m, name, address):
                        by += far(chance(m, name, address, whole, "how far"), m["mutationSize"])
                if by:
                    allele["level"] = within(allele["level"] + by)
            for address, sprout in block["sprouts"].items():
                for quality in sorted(sprout["levels"]):
                    by = 0.0
                    for m in every(("Shift",), "Sprouts"):
                        if (not m["onlyTo"] or quality in m["onlyTo"]) and happens(m, name, address, quality):
                            by += far(chance(m, name, address, quality, "how far"), m["mutationSize"])
                    if by:
                        level = sprout["levels"][quality] + by
                        sprout["levels"][quality] = circled(level) if quality in circles else within(level)
                moved: dict[str, float] = {}
                for m in every(("Move",), "Sprouts"):
                    if happens(m, name, address):
                        for c in ("leaning", "turned") if breeding.is_itself(sprout) else breeding.COORDINATES:
                            moved[c] = moved.get(c, 0.0) + far(chance(m, name, address, c, "how far"), m["mutationSize"])
                for c, by in moved.items():
                    there = (sprout[c] or 0.0) + by
                    sprout[c] = circled(there) if c in breeding.ROUND else within(there)

        # 2. What is added, in the order of a draw each has for that.
        added = [
            (chance(m, name, address, whole, "which first"), m.name, name, address, m)
            for m in every(breeding.ADDS, "Alleles") + every(breeding.ADDS, "Sprouts")
            for name, block in was.items()
            for address, one in block[m["appliesTo"].lower()].items()
            if (m["appliesTo"] == "Alleles" or not breeding.is_itself(one)) and happens(m, name, address)
        ]
        places, gained = breeding.grafts_from(was), Counter[str]()
        for _, _, name, address, m in sorted(added, key=lambda one: one[:4]):
            if m["appliesTo"] == "Alleles":
                if self.held(now[name]) < limits["mostOccurrences"]:
                    new = breeding.new_address(origin, which, m.name, name, address)
                    now[name]["alleles"][new] = {**now[name]["alleles"][address], "address": new, "copiedFrom": address}
                continue
            source, there, size = now[name]["sprouts"][address], name, m["mutationSize"]
            new = {**source, "levels": dict(source["levels"]), "copiedFrom": address, "copiedFromBlock": None}

            away = [far(chance(m, name, address, c, "how far"), 1.0) for c in ("along", "around")]
            pair = breeding.twice(source, now[name]["sprouts"])
            if m["does"] == "Copy":
                new |= beside(source, size, *away)
            elif m["does"] == "Extend":
                new |= {"onRegion": None, "onSprout": address, "along": 1.0, "mirrored": False}
            else:
                there, by_which = places[int(chance(m, name, address, whole, "by which") * len(places))]
                others = now[there]["sprouts"]
                other, on_pair = others[by_which], breeding.twice(others[by_which], others)
                if chance(m, name, address, whole, "beside or on") < 0.5:
                    under = other["onSprout"] is not None and breeding.twice(others[other["onSprout"]], others)
                    new |= beside(other, size, *away) | {"onRegion": other["onRegion"], "onSprout": other["onSprout"]}
                    new["mirrored"] = (pair or on_pair) and not under
                else:
                    new |= {"onRegion": None, "onSprout": by_which, "mirrored": pair and not on_pair}
                    new |= {c: chance(m, name, address, c, "how far") for c in ("along", "around")}
                new["copiedFromBlock"] = name if there != name else None
            into = now[there]
            new["address"] = breeding.new_address(origin, which, m.name, name, address)
            deep = len(breeding.line(new, {**into["sprouts"], new["address"]: new}))
            room = gained[there] < limits["additionsPerPassing"] and self.held(into) < limits["mostOccurrences"]
            if room and deep <= limits["deepestBranching"]:
                gained[there] += 1
                into["sprouts"][new["address"]] = new
                self.kinds[new["address"]] = self.kinds[address]

        # 3. What is lost goes with all that is on it by now, unless that would leave none.
        for name, block in was.items():
            for address in block["alleles"]:
                if any(happens(m, name, address) for m in every(("Lose",), "Alleles")):
                    del now[name]["alleles"][address]
            sprouts = now[name]["sprouts"]
            lost = {
                address
                for address, one in block["sprouts"].items()
                if not breeding.is_itself(one) and any(happens(m, name, address) for m in every(("Lose",), "Sprouts"))
            }
            kept = {a: one for a, one in sprouts.items() if not lost & {under["address"] for under in breeding.line(one, sprouts)}}
            if kept:
                now[name]["sprouts"] = kept
        return now


def written_set(inherited: breeding.GeneSet) -> dict[str, Any]:
    """A set as homes tell it: lists in the order of what tells their records apart, and nothing that says no more than leaving it out."""

    def sprout(s: dict[str, Any]) -> dict[str, Any]:
        levels = [
            {"quality": q, "level": level, **({"startingLevel": s["starts"][q]} if q in s["starts"] else {})}
            for q, level in sorted(s["levels"].items())
        ]
        keys = ("address", "onRegion", "onSprout", "along", "around", "leaning", "turned", "rolled", "copiedFrom", "copiedFromBlock")
        said = {key: s[key] for key in keys if s[key] is not None and not (key == "rolled" and s[key] == 0)}
        return {**said, **({"mirrored": True} if s["mirrored"] else {}), "inheritedLevels": levels}

    def block(name: str, b: dict[str, Any]) -> dict[str, Any]:
        alleles = [{key: value for key, value in a.items() if value is not None} for _, a in sorted(b["alleles"].items())]
        sprouts = [sprout(s) for _, s in sorted(b["sprouts"].items())]
        return {"block": name, **({"alleles": alleles} if alleles else {}), **({"sprouts": sprouts} if sprouts else {})}

    return {"blocks": [block(name, b) for name, b in sorted(inherited.items())]}


def prefixed(o: Ontology, cls: str, said: dict[str, Any]) -> dict[str, Any]:
    """The same with the prefix that the build wants before every name of a definition."""
    out: dict[str, Any] = {}
    for key, value in said.items():
        field = o.classes[cls].fields[key]
        if field.kind == "reference":
            out[key] = f"life:{value}"
        elif field.kind == "nested":
            out[key] = [prefixed(o, field.range, one) for one in value] if isinstance(value, list) else prefixed(o, field.range, value)
        else:
            out[key] = value
    return out


def lineage(pet: breeding.Pet) -> dict[str, Any]:
    if not pet.parents:
        return {"key": pet.key, "foundedIn": world_of(pet)}
    one, other = pet.parents
    return {
        "key": pet.key,
        "firstParentKey": one.key,
        "secondParentKey": other.key,
        "geneticOrigin": pet.key.replace("/child/", "/origin/"),
    }


def world_of(pet: breeding.Pet) -> str:
    return pet.key.split("/")[0]


def lineages(pet: breeding.Pet, within_: int) -> list[dict[str, Any]]:
    found, frontier = {}, [pet]
    for _ in range(within_ + 1):
        found |= {one.key: lineage(one) for one in frontier}
        frontier = [parent for one in frontier for parent in one.parents]
    return [found[key] for key in sorted(found)]


def as_pairing(o: Ontology, sides: list[tuple[str, int, breeding.Pet]], children: tuple[breeding.Pet, ...], visit: str) -> dict[str, Any]:
    """All of it, as both homes write it. A side is an offer, which home's it is, and the parent."""
    way, limits = o.entry("Pairing_Friends"), o.entry("Species_Morrow")["bodyLimits"]

    def side(offer: str, home: int, pet: breeding.Pet) -> dict[str, Any]:
        return {
            "offerKey": offer,
            "parentKey": pet.key,
            "homeKey": f"w{home}/1/2",
            "worldKey": f"w{home}",
            "species": "Species_Morrow",
            "lineages": lineages(pet, way["notWithin"]),
            "firstSet": written_set(pet.first),
            "secondSet": written_set(pet.second),
        }

    first, second = (side(*one) for one in sides)
    key = f"{first['offerKey']}+{second['offerKey']}"
    return {
        "pairingKey": key,
        "pairedBy": way.name,
        "inVisit": visit,
        "rulesVersion": VERSION,
        "terms": {
            "offspring": way["offspring"],
            "notWithin": way["notWithin"],
            **{name: limits[name] for name in ("deepestBranching", "mostOccurrences", "additionsPerPassing")},
        },
        "firstSide": first,
        "secondSide": second,
        "children": [
            {
                "childKey": child.key,
                "geneticOrigin": f"{key}/origin/{place}",
                "forHome": one["homeKey"],
                "species": "Species_Morrow",
                "firstSet": written_set(child.first),
                "secondSet": written_set(child.second),
            }
            for place, (child, one) in enumerate(zip(children, (first, second)), 1)
        ],
    }


def judged(o: Ontology, pairing: dict[str, Any]) -> list[str]:
    """What the build finds wrong with a pairing, which must be nothing."""
    reader = Reader(o, "pairing.jsonld")
    read = reader.read_object(o.classes["Pairing"], parse_json(json.dumps(prefixed(o, "Pairing", pairing))), LIFE.Some_Pairing, "pairing")
    return [*map(str, reader.problems), *pairing_problems(o, read)]


SECRET = bytes(range(32))


def golden_life(o: Ontology, pairing: dict[str, Any]) -> dict[str, Any]:
    def seal(one: dict[str, Any], secret: bytes) -> str:
        return hmac.new(secret, canonical(one).encode(), hashlib.sha256).hexdigest()

    return {"cases": list(life.cases(o, pairing, SECRET, seal, lambda one: not judged(o, one)))}


def families(breeder: ByThePage, friends: int, generations: int) -> Iterator[tuple[int, dict[str, Any], list[breeding.Pet]]]:
    """A circle of friends, each with one pet to a generation. Whoever finds nobody still has theirs with the next one."""
    o, seed = breeder.o, breeder.seed
    within_ = o.entry("Pairing_Friends")["notWithin"]
    now = [breeder.founder() for _ in range(friends)]
    for i, pet in enumerate(now):
        pet.key = f"w{i}/1/5"
    yield 0, {}, list(now)
    for generation in range(1, generations + 1):
        known, young = [breeding.forebears(pet, within_) for pet in now], {}
        for a, b in itertools.combinations(breeder.chance.sample(range(friends), friends), 2):
            if a in young or b in young or known[a] & known[b]:
                continue
            sides = sorted(((f"w{i}/1/2/{seed}-{generation}-{i}", i, now[i]) for i in (a, b)), key=lambda side: side[2].key)
            children = breeder.pair(sides[0][2], sides[1][2], (sides[0][0], sides[1][0]))
            young |= {side[1]: child for side, child in zip(sides, children)}
            yield generation, as_pairing(o, sides, children, f"v{seed}-{generation}-{min(a, b)}"), []
        now = [young.get(i, pet) for i, pet in enumerate(now)]
        yield generation, {}, list(now)


def sealed(pairing: dict[str, Any]) -> str:
    return hmac.new(SECRET, canonical(pairing).encode(), hashlib.sha256).hexdigest()


def golden_breeding(o: Ontology) -> dict[str, Any]:
    """Everybody is bred again in Swift from the founders alone, so each generation has to be right for the next to be."""
    found: dict[str, Any] = {"secret": SECRET.hex(), "families": [], "whole": []}
    for seed, friends, generations in ((1, 8, 40), (3, 10, 100)):
        founders: list[dict[str, Any]] = []
        pairs = []
        for generation, pairing, pets in families(ByThePage(o, seed), friends, generations):
            if generation == 0:
                founders = [{"key": p.key, "firstSet": written_set(p.first), "secondSet": written_set(p.second)} for p in pets]
            if pairing:
                assert judged(o, pairing) == [], judged(o, pairing)[:3]
                a, b = pairing["firstSide"], pairing["secondSide"]
                sides = [[side["worldKey"], side["offerKey"]] for side in (a, b)]
                pairs.append({"generation": generation, "visit": pairing["inVisit"], "sides": sides, "seal": sealed(pairing)})
                if (seed, generation) in ((1, 1), (3, 100)) and not any(w["inVisit"][:4] == pairing["inVisit"][:4] for w in found["whole"]):
                    found["whole"].append(pairing)
        found["families"].append({"founders": founders, "pairs": pairs})
    look_alike(o)
    return found


def look_alike(o: Ontology) -> None:
    """Families by the page have to come to what those of breeding.py come to, in all that its table says."""
    breeder = ByThePage(o, 7)
    there = [(generation, pets) for generation, pairing, pets in families(breeder, 40, 20) if not pairing and generation in (5, 20)]
    page = {generation: breeding.row(breeder, generation, pets) for generation, pets in there}
    theirs = {g: [] for g in page}
    for seed in range(3):
        other = breeding.Breeder(o, seed)
        for generation, pets in enumerate(breeding.circle(other, 40, 20)):
            if generation in theirs:
                theirs[generation].append(breeding.row(other, generation, pets))
    for generation, row in page.items():
        for what in ("to_parents", "to_strangers", "to_founders", "parts", "new", "size"):
            usual = [getattr(one, what) for one in theirs[generation]]
            low, high = min(usual) * 0.7, max(usual) * 1.35
            assert low <= getattr(row, what) <= high, (generation, what, getattr(row, what), usual)
        print(f"generation {generation}: {row.parts:.1f} parts, {row.to_parents:.0%} unlike its parents, like breeding.py's")


# ---- Stories ----


class Traced(homes.Story):
    """Writes down what every boundary of every home came to."""

    def __init__(self, seed: int) -> None:
        self.print = hashlib.sha256()
        super().__init__(seed)

    def happen(self, home: homes.Home, what: Any) -> homes.Home:
        before = len(self.sent)
        saved = super().happen(home, what)
        said = [f"{m.kind}:{getattr(m.about, 'key', m.about)}{'*' if m.returns else ''}" for m in self.sent[before:]]
        line = "|".join(
            (
                saved.name,
                saved.branch,
                ",".join(f"{offer}:{became}" for offer, became in sorted(saved.settled)),
                ",".join(saved.pairings),
                ",".join(saved.offers),
                ",".join(sorted(saved.places)),
                ",".join(sorted(saved.delivered)),
                ",".join(f"{key}{'+' if visit.under_way else '-'}" for key, visit in saved.visits.items()),
                ",".join(said),
            )
        )
        self.print.update(line.encode() + b"\n")
        return saved


class Sorted(partners.House):
    """The page names no order in which bonds are told. Here it is that of their keys."""

    def says(self, theirs: str, visit: int) -> list[dict[str, object]]:
        return sorted(super().says(theirs, visit), key=lambda told: (told["bondOf"], told["bondWith"]))


def traced_partners(seed: int) -> str:
    told = partners.homes(seed)
    told.houses = {name: Sorted(name, house.pets) for name, house in told.houses.items()}
    found = hashlib.sha256()

    def note() -> None:
        for house in told.houses.values():
            lasted = {two: [[day if day is None else int(day) for day in bond] for bond in b.bonds] for two, b in house.bonds.items()}
            bonds = sorted((sorted(two), b.turns, lasted[two]) for two, b in house.bonds.items() if b.turns)
            found.update(json.dumps([house.name, bonds, sorted(house.dead), len(house.visits)], separators=(",", ":")).encode() + b"\n")

    for _ in range(60):
        told.anything()
        note()
    told.all_meet()
    note()
    return found.hexdigest()


def golden_stories(stories: int, bonds: int) -> dict[str, Any]:
    found, came = [], Counter[str]()
    for seed in range(stories):
        story = Traced(seed)
        story.live()
        story.check()
        found.append(story.print.hexdigest()[:16])
        came.update(story.came)
    return {"stories": found, "came": dict(sorted(came.items())), "bonds": [traced_partners(seed)[:16] for seed in range(bonds)]}


def chance_samples() -> list[dict[str, Any]]:
    """The generator the stories are told by, for the Swift one to be tried against."""
    chance = random.Random(12345)
    return [{"random": chance.random(), "below": chance.randrange(1000), "sample": chance.sample(range(30), 3)} for _ in range(5)]


# ---- Written, or compared ----


def files() -> Iterator[tuple[Path, str]]:
    o = load(ROOT)
    yield RULES, json.dumps({"rules": [rules(o)], "forms": dict(sorted(forms(o).items()))}, indent=1, sort_keys=True) + "\n"
    bred = golden_breeding(o)
    yield GOLDEN / "breeding.json", json.dumps(bred, separators=(",", ":"), sort_keys=True) + "\n"
    yield GOLDEN / "life.json", json.dumps(golden_life(o, bred["whole"][0]), separators=(",", ":"), sort_keys=True) + "\n"
    yield GOLDEN / "stories.json", json.dumps({**golden_stories(2000, 400), "chance": chance_samples()}, indent=0, sort_keys=True) + "\n"


def main() -> None:
    old = []
    for path, text in files():
        if "--check" in sys.argv:
            if not path.exists() or path.read_text(encoding="utf-8") != text:
                old.append(path.name)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8", newline="\n")
            print(f"{path.relative_to(ROOT).as_posix()}: {len(text) // 1024} KB")
    if old:
        sys.exit(f"{' and '.join(old)} no longer fit the ontology: uv run python app/Friends/tools/golden.py")


if __name__ == "__main__":
    main()
