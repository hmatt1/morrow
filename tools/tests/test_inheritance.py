"""What docs/SIMULATION.md says of passing on and growing: that every draw is one of its own, that two phones come to the same child, and
that which parts a body has depends on nothing but what it inherited.

The small functions here are the method as that page has it, to try it with. They are no part of the build or of a simulation.
"""

from __future__ import annotations

import hashlib
import itertools
import random
import re
from collections.abc import Iterable, Iterator
from dataclasses import dataclass

from breeding import new_address
from conftest import ROOT, real
from morrow_ontology.inheritance import room_for
from morrow_ontology.model import Entry

COORDINATES = ("along", "around", "leaning", "turned", "rolled")
ORIGIN = "alder/1/2/c0+birch/1/2/77/origin/1"


# ---- Every draw says exactly what it is for (S7) ----


def draws(set_name: str) -> Iterator[tuple[str, ...]]:
    """All that is drawn as what a founder carries is passed on, by what it is drawn for."""
    o = real()
    for block in o.entry("Species_Morrow")["foundsWith"]:
        yield ORIGIN, set_name, block["block"], "which variant"
        for mutation in o.all("MutationDefinition"):
            named = (ORIGIN, set_name, mutation.name, block["block"])
            alleles = mutation["appliesTo"] == "Alleles"
            for occurrence in block["foundsAlleles" if alleles else "foundsSprouts"]:
                for target in targets(mutation, occurrence):
                    yield *named, occurrence["address"], target, "whether"
                    if mutation["does"] in ("Copy", "Extend", "Graft"):
                        yield *named, occurrence["address"], target, "which first"
                    if mutation["does"] == "Graft":
                        yield *named, occurrence["address"], target, "by which"
                        yield *named, occurrence["address"], target, "beside or on"
                    for changed in COORDINATES if mutation["does"] == "Move" else (target,) if mutation["does"] == "Shift" else ():
                        yield *named, occurrence["address"], changed, "how far"


def targets(mutation: Entry, occurrence: Entry) -> list[str]:
    """What of an occurrence a mutation can happen to: each level of a sprout by itself, and otherwise the whole of it."""
    if mutation["does"] == "Shift" and mutation["appliesTo"] == "Sprouts":
        return [level["quality"] for level in occurrence["foundsLevels"] if level["quality"] in (mutation["onlyTo"] or [level["quality"]])]
    fits = not mutation["onlyTo"] or occurrence.get("gene") in mutation["onlyTo"]
    return ["all of it"] if fits else []


def test_no_two_draws_are_for_the_same() -> None:
    every = [*draws("First"), *draws("Second")]
    assert len(every) == len(set(every)) > 100
    # What the page said before: the origin, the set, the mutation and the address. That gave every level of a bud the same draw.
    before = [draw[:5] for draw in every if draw[-1] == "whether"]
    assert len(set(before)) < len(before)


def drawn(*parts: str) -> float:
    digest = hashlib.sha256("\x1f".join(parts).encode()).digest()
    return ((int.from_bytes(digest[:8], "big") >> 12) + 0.5) / 2**52


def test_what_the_page_gives_to_compare_with_is_so() -> None:
    page = (
        (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8").split("- **To compare with.** For the origin", 1)[1].split("\n\n", 1)[0]
    )
    move = (ORIGIN, "First", "Mutation_SproutMove", "Block_Back", "bud")
    far = drawn(*move, "along", "how far")
    numbers = [
        drawn(ORIGIN, "First", "Block_Back", "which variant"),
        drawn(*move, "all of it", "whether"),
        far,
        (2 * far - 1) * 0.1,
        drawn(ORIGIN, "species"),
    ]
    assert [float(one) for one in re.findall(r"-?\d\.\d{5,}", page)] == numbers
    assert re.findall(r"`([0-9a-f]{32})`", page) == [new_address(ORIGIN, "First", "Mutation_SproutExtend", "Block_Back", "bud")]


def test_a_new_address_says_where_it_comes_from_and_never_grows() -> None:
    """Nothing that came about separately shares one: not in another set, child, block or by another mutation."""
    added = {draw[:5] for which in ("First", "Second") for draw in draws(which) if draw[-1] == "which first"}
    every = {new_address(origin, *parts) for parts in (draw[1:] for draw in added) for origin in (ORIGIN, ORIGIN[:-1] + "2")}
    assert len(every) == 2 * len(added) > 50
    address, seen = "bud", set()
    for generation in range(1000):
        address = new_address(f"{generation}/origin/1", "First", "Mutation_SproutCopy", "Block_Back", address)
        seen.add(address)
    assert len(seen) == 1000 and {len(one) for one in seen} == {32}


def test_shifts_that_meet_are_added_up_before_the_level_is_kept_in_range() -> None:
    """Hue can be shifted by two mutations at once. One after the other, each kept in range, the result would depend on which came first."""

    def in_range(level: float) -> float:
        return min(1.0, max(0.0, level))

    together, one_by_one = set(), set()
    for order in itertools.permutations([0.2, -0.2, 0.05]):
        together.add(round(in_range(0.9 + sum(order)), 9))
        level = 0.9
        for shift in order:
            level = in_range(level + shift)
        one_by_one.add(round(level, 9))
    assert together == {0.95} and len(one_by_one) > 1


# ---- No order decides what is lost ----


def lose(on: dict[str, str | None], drawn: set[str], new: Iterable[str] = ()) -> set[str]:
    """What is left of a block once the losses that were drawn have happened. `on` says what each sprout is attached to, those that are
    `new` this time among them: nothing is drawn for these, and they go with what they are on."""

    def stays(sprout: str | None) -> bool:
        return sprout is None or ((sprout not in drawn or sprout in new) and stays(on[sprout]))

    return {sprout for sprout in on if stays(sprout)}


def test_what_is_lost_goes_with_all_that_is_on_it() -> None:
    """Finding 9. A bud with a tip on it. Which one is looked at first makes no difference to whether anything is left."""
    tree = {"bud": None, "tip": "bud", "ear": None}
    assert lose(tree, {"bud"}) == lose(tree, {"bud", "tip"}) == {"ear"}
    assert lose(tree, {"tip"}) == {"bud", "ear"}
    assert lose({**tree, "new": "tip"}, {"tip"}, new=["new"]) == {"bud", "ear"}, "also with what has only just come there"


def test_no_order_of_a_list_decides_what_is_lost() -> None:
    chance = random.Random(9)
    for _ in range(50):
        names = [f"s{i}" for i in range(8)]
        tree = {name: chance.choice([None, *names[:i]]) for i, name in enumerate(names)}
        drawn = {name for name in names if chance.random() < 0.3}
        shuffled = [dict(chance.sample(list(tree.items()), len(tree))) for _ in range(5)]
        left = lose(tree, drawn)
        assert all(lose(other, drawn) == left for other in shuffled)
        assert all(tree[name] is None or tree[name] in left for name in left), "nothing is left hanging in the air"


# ---- Two phones with different rules leave the same alone (S8) ----


@dataclass(frozen=True)
class Phone:
    """What one version of the game knows of, by the version each came with."""

    version: int
    known_since: dict[str, int]

    def reads(self, name: str, common: int) -> bool:
        """Whether something counts as known in what two do together: by the rules both have, and not by those one has."""
        return self.known_since.get(name, common + 1) <= common

    def can_change(self, block: list[str], common: int) -> bool:
        return all(self.reads(name, common) for name in block)


def test_a_block_with_something_new_is_left_alone_by_both() -> None:
    old = Phone(1, {"Gene_Nocturnal": 1})
    new = Phone(2, {"Gene_Nocturnal": 1, "Gene_Whistling": 2})
    common = min(old.version, new.version)
    for block in (["Gene_Nocturnal"], ["Gene_Nocturnal", "Gene_Whistling"], ["Gene_Whistling"]):
        assert old.can_change(block, common) == new.can_change(block, common)
    assert new.can_change(["Gene_Whistling"], 2) and not new.can_change(["Gene_Whistling"], common)


def test_whatever_a_genome_can_name_says_since_when_it_is_known() -> None:
    o = real()
    for cls in (
        "GeneDefinition",
        "GrowthChannelDefinition",
        "DirectionDefinition",
        "BlockDefinition",
        "RegionDefinition",
        "SpeciesDefinition",
    ):
        assert o.classes[cls].fields["knownSince"].default == 1, cls


# ---- Which parts a body has (S9) ----


@dataclass(frozen=True)
class Bud:
    block: str
    address: str
    depth: int
    twice: bool


def parts_shown(buds: list[Bud], most: int) -> list[tuple[str, str, str]]:
    """The nearest to the core first, then by block and address. A mirrored pair counts as two and fits in together or not at all, and the
    first that doesn't fit ends it."""
    shown: list[tuple[str, str, str]] = []
    for bud in sorted(buds, key=lambda bud: (bud.depth, bud.block, bud.address)):
        sides = ("Original", "Mirrored") if bud.twice else ("Middle",)
        if len(shown) + len(sides) > most:
            break
        shown += [(bud.block, bud.address, side) for side in sides]
    return shown


def test_what_is_shown_never_depends_on_an_order_and_never_cuts_a_pair() -> None:
    chance = random.Random(3)
    buds = [Bud(chance.choice(["Back", "Crown"]), f"s{i}", chance.randint(1, 4), chance.random() < 0.5) for i in range(12)]
    for most in range(0, 25):
        first = parts_shown(buds, most)
        assert len(first) <= most
        for _ in range(5):
            assert parts_shown(chance.sample(buds, len(buds)), most) == first
        assert {part[:2] for part in first if part[2] == "Original"} == {part[:2] for part in first if part[2] == "Mirrored"}
        for block, address, _ in first:
            bud = next(bud for bud in buds if (bud.block, bud.address) == (block, address))
            assert all((o.block, o.address) in {part[:2] for part in first} for o in buds if o.depth < bud.depth)


# ---- What competes ----


def whole(parts: int) -> float:
    """All the skin there is for so many parts, by the samples."""
    return room_for(real().entry("Allocation_Skin"), parts)


def grow(measures: dict[str, float], wanted: dict[str, float], takes: dict[str, float]) -> dict[str, float]:
    """One step as the page has it. What falls does so in full. What rises shares what was left as the step began, all by one factor."""
    rises = {part: max(0.0, wanted[part] - measures[part]) for part in measures}
    left = whole(len({part.split("/")[0] for part in measures})) - sum(
        takes[part.split("/")[1]] * level for part, level in measures.items()
    )
    asked = sum(takes[part.split("/")[1]] * rise for part, rise in rises.items())
    part_of_it = 1.0 if asked <= max(0.0, left) else max(0.0, left) / asked
    return {part: min(level, wanted[part]) + rises[part] * part_of_it for part, level in measures.items()}


def lives(seed: int, parts: int, order: int = 0) -> Iterator[dict[str, float]]:
    """A life with any care at all, step by step. Whatever is settled on the way stays as it is, like what a window has closed on."""
    o, chance = real(), random.Random(seed)
    takes = {use["channel"]: use["takes"] for use in o.entry("Allocation_Skin")["uses"]}
    names = [f"{part}/{channel}" for part in range(parts) for channel in takes]
    toward = {name: chance.random() ** 0.3 for name in names}
    settles = {name: chance.randint(5, 80) for name in names}
    measures = dict.fromkeys(random.Random(order).sample(names, len(names)), 0.0)
    measures = grow(measures, {name: 0.1 for name in measures}, takes)
    for step in range(80):
        wanted = {name: level + 0.2 * (toward[name] - level) for name, level in measures.items()}
        measures = grow(measures, {name: measures[name] if step >= settles[name] else wanted[name] for name in measures}, takes)
        yield measures


def test_no_life_takes_more_than_there_is_and_no_order_decides_who_gets_it() -> None:
    o = real()
    takes = {use["channel"]: use["takes"] for use in o.entry("Allocation_Skin")["uses"]}
    fullest = 0.0
    for seed in range(60):
        parts = 1 + seed % 30
        for one, other in zip(lives(seed, parts), lives(seed, parts, order=seed + 1)):
            taken = sum(takes[name.split("/")[1]] * level for name, level in one.items()) / whole(parts)
            assert taken <= 1 + 1e-9 and all(abs(other[name] - level) < 1e-9 for name, level in one.items())
            sheets = sum(level for name, level in one.items() if name.endswith("Flatness"))
            downy = sum(level >= 0.4 for name, level in one.items() if name.endswith("Down"))
            assert not (sheets >= 0.75 * parts and downy == parts), "what the build says nobody can have"
            fullest = max(fullest, taken)
    assert fullest > 0.999


def test_what_is_settled_is_spent_for_good() -> None:
    """Early sheets are never given back, so there is less down for the rest of its life, however cold it gets."""
    takes = {"Flatness": 0.75, "Down": 1.1}
    early = {**{f"{part}/Flatness": 1.0 for part in range(2)}, "0/Down": 0.0, "1/Down": 0.0}
    for _ in range(500):
        early = grow(early, {**early, "0/Down": 1.0, "1/Down": 1.0}, takes)
    left = (whole(2) - 2 * 0.75) / 2 / 1.1
    assert abs(early["0/Down"] - left) < 1e-9 and left < 0.4 and all(early[f"{part}/Flatness"] == 1.0 for part in range(2))


def test_in_the_first_winter_whoever_has_sheets_has_less_left_for_down() -> None:
    """Story_FirstWinter, by the numbers: four sheets on its back leave less for its ears than four round tails do."""
    takes = {"Flatness": 0.75, "Down": 1.1}
    assert takes == {bare(use["channel"]): use["takes"] for use in real().entry("Allocation_Skin")["uses"]}
    downy = {}
    for name, flat in (("Linnet", 1.0), ("Wren", 0.5)):
        body = {**{f"back{part}/Flatness": flat for part in range(4)}, **{f"ear{side}/Flatness": 0.5 for side in range(2)}}
        body |= {f"ear{side}/Down": 0.3 for side in range(2)}
        for _ in range(200):
            wanted = {part: level + 0.1 * (0.8 - level) if part.endswith("Down") else level for part, level in body.items()}
            body = grow(body, wanted, takes)
        downy[name] = body["ear0/Down"]
    assert downy["Linnet"] < 0.7 < 0.79 < downy["Wren"]


def test_a_second_pair_of_sheets_leaves_each_of_them_rounder() -> None:
    """Story_SecondPair, by the numbers: another pair brings less than it takes."""
    takes, flat = {"Flatness": 0.75, "Down": 1.1}, []
    for pairs in (1, 2):
        body = {f"{part}/{channel}": 0.1 for part in range(2 * pairs + 2) for channel in takes}
        for _ in range(200):
            body = grow(body, {name: level + 0.05 * (1.0 - level) for name, level in body.items()}, takes)
        flat.append(body["0/Flatness"])
    assert flat[1] < flat[0]


def bare(name: str) -> str:
    return name.removeprefix("Channel_")


# ---- What a body goes on growing toward (B7) ----


def test_a_body_saves_which_variant_it_grows_from() -> None:
    """Once and for good, and whoever grows it reads that and doesn't draw again."""
    o = real()
    scaffolds = o.classes["Scaffolds"]
    assert scaffolds.write_once and scaffolds.fields["scaffolds"].identified_by == ("block",)
    writers = [s.name for s in o.systems() if "Scaffolds" in s["writes"] and not o.in_module(s.name)]
    assert writers == ["System_Starting"] and "Scaffolds" in o.entry("System_Development")["reads"]
    assert not o.entry("System_Development")["usesChance"]
