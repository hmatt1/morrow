"""The lines founders come of: two of one are of a kind, two of two aren't, a child is of both, and none is harder to keep."""

from __future__ import annotations

import functools
import itertools
import json
import math
import re
from collections import Counter, defaultdict
from collections.abc import Callable, Iterator
from statistics import mean, median

import pytest
from breeding import Body, Breeder, Pet, line_drawn, unlike
from conftest import ROOT, Case, Copy, forgets, real
from lives import Act, Home
from living import HOUR
from morrow_ontology.inheritance import shorter_way, sorts_of_founder
from morrow_ontology.kinship import differences
from morrow_ontology.model import Entry, Field
from test_breeding import TERMS
from test_countries import COUNTRIES

LIMITS = {"mostParts": 128, "deepestBranching": 8, "mostOccurrences": 32, "additionsPerPassing": 1}
LINES = [line.name for line in real().all("LineDefinition")]
CARE: tuple[Act, ...] = (("SpoonFeed", 1.5), ("Cuddle", 1.5))


@functools.cache
def breeder() -> Breeder:
    return Breeder(real(), 11)


@functools.cache
def founders(line: str | None) -> list[tuple[Pet, Body]]:
    """Three founders of a line, with the bodies they grow by themselves."""
    return [(one, breeder().body(one)) for one in (breeder().founder(line) for _ in range(3))]


# ---- What a line is ----


def test_every_country_has_lines_of_its_own() -> None:
    found = Counter(line["foundIn"] for line in real().all("LineDefinition"))
    assert found.keys() == {f"HomeKind_{country}" for country in COUNTRIES} and min(found.values()) >= 3 and len(LINES) == 36
    assert found["HomeKind_Wind"] == max(found.values()), "nearly everybody begins there"


def test_two_of_a_line_are_plainly_of_a_kind_and_never_the_same() -> None:
    for line in LINES:
        (_, one), (_, other), _ = founders(line)
        assert 0 < unlike(one, [other], breeder().circles) < 0.12, line
        assert [part.kind for part in one.parts] == [part.kind for part in other.parts], line


def test_two_lines_have_next_to_nothing_in_common() -> None:
    apart = [unlike(founders(one)[0][1], [founders(other)[0][1]], breeder().circles) for one, other in itertools.combinations(LINES, 2)]
    assert mean(apart) > 0.65 and min(apart) > 0.25


def test_no_line_brings_a_wing_or_a_body_past_the_limits() -> None:
    o = real()
    most = next(test["atLeast"] for test in o.entry("Circumstance_BroadWinged")["onlyWhen"] if test.get("quantity"))
    for line in LINES:
        for _, body in founders(line):
            assert body.left_out == body.full_blocks == 0, line
            surface = o.entry("Reading_BroadestSurface")
            assert breeder().reckoned(body)["Reading_BroadestSurface"] / surface["fullAt"] < most, line


def test_a_newborn_of_any_line_is_mostly_head() -> None:
    """Most of what a line is known by comes as it grows. That there is a face on that head, the build sees to."""
    for sort, _, blocks in (one for one in sorts_of_founder(real()) if one[0].name in LINES):
        sprouts = {sprout["address"]: sprout for block in blocks for sprout in block["foundsSprouts"]}
        head = next(level for level in sprouts["body"]["foundsLevels"] if level["quality"] == "Channel_Head")
        assert head["startingLevel"] in (None, 1) and head["founderMean"] < 1, sort.name


def goes_long(length: float, width: float, bend: float) -> bool:
    """Whether the app draws it as somebody who goes like a snake or a centipede (`long` in app/Beasts, Plan.swift)."""
    slender = math.exp(2.5 * length - 1.3 * width + 0.25)
    return slender > 4.4 or (slender > 3.4 and bend > 0.55)


def test_nobody_turns_into_another_build_overnight() -> None:
    """Until day 10 the app goes by what a body grows toward, and then by what it has come to. Care adds this much to it."""
    fed, o = {"Channel_Length": 0.15, "Channel_Width": 0.1, "Channel_Bend": 0.0}, real()
    window = o.entry("Window_PartGrowth")
    hours = 24 * (window["closesAtDay"] - window["opensAtDay"]) / 2

    def settled(name: str, toward: float) -> float:
        begins, half = o.entry(name)["startingLevel"], o.entry(name)["halfLifeHours"]
        return begins + (toward + fed[name] - begins) * (1 - 0.5 ** (hours / half))

    for line in LINES:
        for _ in range(25):
            itself = breeder().body(breeder().founder(line)).itself
            toward = [itself[name] for name in fed]
            assert goes_long(*toward) == goes_long(*(settled(name, itself[name]) for name in fed)), (line, toward)


def test_three_founders_of_a_line_can_be_told_apart() -> None:
    """By the color of their body or how much of it is marked: that is what one sees first."""
    alike = Counter()
    for line in LINES:
        for (_, one), (_, other) in itertools.combinations(founders(line), 2):
            color = max(
                abs(shorter_way(one.itself["Channel_Hue"], other.itself["Channel_Hue"])) * 2,
                abs(one.itself["Channel_Lightness"] - other.itself["Channel_Lightness"]),
                abs(one.itself["Channel_Pattern"] - other.itself["Channel_Pattern"]),
                abs(shorter_way(one.itself["Channel_MarkHue"], other.itself["Channel_MarkHue"])) * 2,
            )
            alike[line] += color < 0.04
    assert alike.total() < len(LINES) * 3 * 0.15, alike


# ---- All are one species ----


@functools.cache
def children() -> list[tuple[Pet, Body]]:
    """One child of every line with the next one, and one with the one after the ninth."""
    pairs = [(line, LINES[(i + step) % len(LINES)]) for step in (1, 9) for i, line in enumerate(LINES)]
    born = [breeder().child(founders(one)[0][0], founders(other)[0][0]) for one, other in pairs]
    return [(child, breeder().body(child)) for child in born]


def test_any_two_lines_can_have_young_that_the_build_finds_nothing_wrong_with() -> None:
    for child, body in children():
        for given, parent in zip((child.first, child.second), child.parents):
            carried = [breeder().saved(parent.first), breeder().saved(parent.second)]
            for block in breeder().saved(given)["blocks"]:
                before = [variant for one in carried for variant in one["blocks"] if variant["block"] == block["block"]]
                wrong = [list(differences(block, variant, TERMS, carried)) for variant in before]
                assert [] in wrong, wrong
        assert body.itself and body.parts


def test_a_child_of_two_lines_is_plainly_of_both() -> None:
    """Its body, color and marks are about halfway between theirs but for what has changed in it, and nearly every one has parts of each
    besides."""
    circles, both, off = breeder().circles, [], defaultdict(list)
    for child, body in children():
        ones = [founders(parent.line)[0][1] for parent in child.parents]
        for name, level in body.itself.items():
            one, other = (each.itself[name] for each in ones)
            if name in circles:
                off[name].append(abs(shorter_way(one + shorter_way(one, other) / 2, level)))
            else:
                off[name].append(abs((one + other) / 2 - level))
        kinds = [{part.kind for part in one.parts} for one in ones]
        sizes = [sum(part.size for part in body.parts if part.kind in kind) for kind in kinds]
        both.append(min(sizes) > 0)
        near = mean(unlike(body, [one], circles) for one in ones)
        strangers = [founders(line)[0][1] for line in LINES[::5] if line not in {parent.line for parent in child.parents}]
        assert near < mean(unlike(body, [one], circles) for one in strangers) + 0.02
    assert mean(both) > 0.8
    assert circles & off.keys() and len(off) >= 10
    for name, far in off.items():
        assert median(far) < 0.06 and mean(one < 0.15 for one in far) > 0.8, f"{name}: like one parent's it would be 0.07 off or more"


def test_a_line_is_written_in_no_genome() -> None:
    """A founder's is kept beside its parentage, for whoever tells of it. That is the only place, so nothing inherits one, no message takes
    one to a friend, and no condition can ask for one."""
    o = real()
    named = {(c.name, f.name) for c in o.classes.values() for f in c.fields.values() if f.range == "LineDefinition"}
    assert named == {("Lineage", "ofLine")}
    references = (name for d in o.entries.values() for part in d.walk() for f in part.cls.fields.values() for name in names(part, f))
    assert not set(references) & set(LINES)


def names(part: Entry, f: Field) -> tuple[str, ...]:
    value = part[f.name] if f.kind == "reference" else None
    return value if isinstance(value, tuple) else (value,) if value else ()


def test_whoever_has_parents_is_of_no_line() -> None:
    """In every life that was recorded. Of a founder it can be missing, if it is somebody else's or from before this was kept."""

    def lineages(told: object) -> Iterator[dict]:
        if isinstance(told, dict) and told.get("descent"):
            yield told
        for inner in told.values() if isinstance(told, dict) else told if isinstance(told, list) else ():
            yield from lineages(inner)

    recorded = [json.loads(path.read_text(encoding="utf-8")) for path in sorted((ROOT / "simulation/golden").glob("*.json"))]
    found = [one for life in recorded for one in lineages(life)]
    children = [one for one in found if "firstParent" in one["descent"]]
    assert children and not any(one.get("ofLine") for one in children)
    assert any(one.get("ofLine") in LINES for one in found)


def test_no_system_goes_by_a_line() -> None:
    """Starting writes it, as does who sets up a world to try something out. Nothing in the simulation reads it."""
    places = {path.name: re.findall(r'.{0,2}"ofLine".?', path.read_text(encoding="utf-8")) for path in (ROOT / "simulation").glob("*.py")}
    assert {name for name, found in places.items() if found} == {"growing.py", "players.py"}
    assert all(one.endswith(":") for found in places.values() for one in found), places


def test_which_line_it_is_is_the_one_at_the_draw() -> None:
    """By their names, counted from 0, and the last one only just before 1. Where none is found it is none."""
    o, wind = real(), [f"Line_{name}" for name in ("Pip", "Samara", "Skim", "Tittle", "Umber")]
    assert [line_drawn(o, "Species_Morrow", "HomeKind_Wind", u) for u in (0.0, 0.19, 0.2, 0.5, 0.999999)] == [
        wind[i] for i in (0, 0, 1, 2, 4)
    ]
    drawn = Counter(line_drawn(o, "Species_Morrow", "HomeKind_Wind", (n + 0.5) / 1000) for n in range(1000))
    assert drawn == dict.fromkeys(wind, 200)
    assert line_drawn(o, "Species_Morrow", "HomeKind_Cottage", 0.3) is None


# ---- None is harder to keep ----


def moved_in(there: Home, line: str | None) -> None:
    founder, body = founders(line)[0]
    pet = there.join(line or "nobody's", 0)
    pet.genes = {gene.name: breeder().gene(founder, gene.name) for gene in real().all("GeneDefinition")}
    pet.body = breeder().reckoned(body)


@pytest.mark.parametrize("country", COUNTRIES)
def test_whoever_is_looked_after_is_well_of_whatever_line(country: str) -> None:
    """Every line in every country, four to a home, in the hardest month. They have the body they will grow from the first day on, because
    whoever has nothing on them yet is played in test_countries.py. A cold goes round now and then, as it does among any four."""
    for four in itertools.batched(LINES, 4):
        there = Home(real(), now=7 * HOUR, home=f"HomeKind_{country}", new_year=14, seed=3)
        there.foretell(4, seed=3)
        for line in four:
            moved_in(there, line)
        there.days(3, lambda _: [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
        assert set(there.pets) == set(four) and not there.died
        for pet in there.pets.values():
            assert {name for name, _ in pet.fell_ill} <= {"Illness_Cold"}, pet.name
            assert pet.levels["State_Stress"] < 0.3 and pet.levels["State_Hunger"] < 0.3, pet.name
        trust = mean(pet.levels["Trait_Trustfulness"] for pet in there.pets.values())
        assert trust > real().entry("Trait_Trustfulness")["startingLevel"], four


def test_no_line_gets_near_freezing_and_down_brings_nobody_more_colds() -> None:
    """Alone in Snow country in January. Down keeps them out in the cold for longer, and has to keep off what that brings as well."""

    def worst(line: str | None, seed: int = 1) -> tuple[float, float]:
        there = Home(real(), now=7 * HOUR, home="HomeKind_Snow", new_year=14, seed=seed)
        there.foretell(4, seed=seed)
        moved_in(there, line)
        (pet,), step, found = there.pets.values(), there.step, [1.0, 0.0]

        def noted(seconds: float) -> None:
            step(seconds)
            found[:] = min(found[0], pet.levels["State_Warmth"]), max(found[1], pet.levels["State_Infection"])

        there.step = noted  # type: ignore[method-assign]
        there.days(3, lambda _: [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
        return found[0], found[1]

    (ill,) = (test["below"] for test in real().entry("Illness_Hypothermia")["setsInWhen"] if test["quantity"] == "State_Warmth")
    found = {line: worst(line) for line in LINES}
    assert all(coldest > ill + 0.1 for coldest, _ in found.values()), found
    # Where one of them wanders makes more of a difference than who it is, so all with down are held against all without.
    downy = {line for line in LINES if breeder().reckoned(founders(line)[0][1])["Reading_DownyParts"]}
    with_down, without = (mean(most for line, (_, most) in found.items() if (line in downy) == so) for so in (True, False))
    assert 5 < len(downy) < 30 and with_down < without + 0.03


# ---- What the build refuses, and what it must accept ----


def of(line: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    """Changes what founders of a line carry, by block."""

    def changed(c: Copy) -> None:
        _, document = c._file_with(f"Line_{line}")
        blocks = next(node for node in document["@graph"] if node["@id"] == f"life:Line_{line}")["foundsWith"]
        by_name = {block["block"].removeprefix("life:Block_"): block for block in blocks}
        change(by_name)
        c.set(f"Line_{line}", foundsWith=list(by_name.values()))

    return changed


def sprout(blocks: dict[str, dict], block: str) -> dict:
    return blocks[block]["foundsSprouts"][0]


def begins(block: str, address: str, measure: str, level: float | None) -> Callable[[dict[str, dict]], None]:
    """Changes where a measure of one of its sprouts begins."""

    def change(blocks: dict[str, dict]) -> None:
        (one,) = (one for one in blocks[block]["foundsSprouts"] if one["address"] == address)
        (found,) = (found for found in one["foundsLevels"] if found["quality"] == f"life:Channel_{measure}")
        found.pop("startingLevel", None)
        found |= {} if level is None else {"startingLevel": level}

    return change


BROKEN = {
    "a newborn with small eyes": Case(
        of("Pip", begins("Face", "pip-eye", "Width", 0.4)),
        "Line_Pip hatches without a face in Block_Face: no eye in the",
    ),
    "a newborn with goggles": Case(of("Pip", begins("Face", "pip-eye", "Width", 0.9)), "Line_Pip hatches with goggles: pip-eye begins"),
    "a newborn with its eyes at its sides": Case(
        of("Pip", lambda blocks: sprout(blocks, "Face").update(around=0.25)), "Line_Pip hatches without a face in Block_Face"
    ),
    "a newborn whose only eye is up on its head": Case(
        of("Pall", lambda blocks: sprout(blocks, "Face").update(along=0.5)), "Line_Pall hatches without a face in Block_Face"
    ),
    "a newborn whose eyes are still shut": Case(
        of("Pip", begins("Face", "pip-eye", "Seeing", None)), "Line_Pip hatches without a face in Block_Face"
    ),
    "a newborn without eyes that doesn't smile": Case(
        of("Hark", begins("Face", "hark-mouth", "Width", 0.3)), "Line_Hark hatches without a face in Block_Face"
    ),
    "a face that is only where its grandchildren lose it": Case(
        of("Inkcap", lambda blocks: blocks["Face"].pop("foundsSprouts")), "Line_Inkcap hatches without a face in Block_Face"
    ),
    "a newborn behind its jaws": Case(
        of("Forfex", begins("Face", "forfex-jaw", "Width", 0.6)), "Line_Forfex hatches with forfex-jaw before its face: that begins at 0.6"
    ),
    "a line of nowhere": Case(lambda c: c.set("Line_Pip", foundIn=None), "Line_Pip.foundIn"),
    "a line of no species": Case(lambda c: c.set("Line_Pip", ofSpecies=None), "Line_Pip.ofSpecies"),
    "a line that is like everybody": Case(lambda c: c.set("Line_Pip", foundsWith=None), "Line_Pip.foundsWith"),
    "a line without a body": Case(
        of("Pip", lambda blocks: blocks["Core"].pop("foundsSprouts")), "Line_Pip leaves out the body itself, which its species has"
    ),
    "a line with another body": Case(of("Pip", lambda blocks: sprout(blocks, "Core").update(address="trunk")), "is the body itself"),
    "a line that gives a block twice": Case(
        lambda c: of("Pip", lambda blocks: blocks.update(Again=dict(blocks["Crown"])))(c), "Line_Pip.foundsWith gives Block_Crown twice"
    ),
    "two lines that mean different things by one address": Case(
        of("Pip", lambda blocks: sprout(blocks, "Crown").update(address="umber-horn", onRegion="life:Region_Back", mirrored=False)),
        "The same address means the same inherited thing",
    ),
    "a line with more than a body can show": Case(
        lambda c: c.set("Species_Morrow", bodyLimits={**LIMITS, "mostParts": 20}), "begins with 33 parts, but mostParts is 20"
    ),
    "founders drawn by who doesn't know where": Case(
        forgets("Starting", "HomeKind"), "System_Starting draws founders, and Line_Button is found in one kind of home only"
    ),
    "founders in a box that is nowhere": Case(
        lambda c: c.set("System_Starting", sees=["life:PartOfHome", "life:HomeKind"]),
        "System_Starting draws founders, who can begin inside a thing or held by somebody, but doesn't know of Whereabouts",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def another_line(c: Copy) -> None:
    """With nothing but what is different about it: all else is as its species says."""
    frame = [{"address": "body-growth", "gene": "life:Gene_BodyGrowth", "founderMean": 0.9, "founderSpread": 0.1}]
    c.add(
        "Line_Colossus",
        "LineDefinition",
        ofSpecies="life:Species_Morrow",
        foundIn="life:HomeKind_Wind",
        foundsWith=[{"block": "life:Block_Frame", "foundsAlleles": frame}],
    )


HONEST = {
    "no lines at all": Copy.drop_lines,
    "another line": another_line,
    "a line with nothing on its back": of("Pip", lambda blocks: blocks["Back"].pop("foundsSprouts")),
    "two lines with the same ears": of("Pip", lambda blocks: sprout(blocks, "Crown").update(address="umber-horn")),
    "a line that is found somewhere else": lambda c: c.set("Line_Pip", foundIn="life:HomeKind_Snow"),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []
