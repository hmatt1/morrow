"""What families come to over the generations: what the owner asked of bodies, played by breeding.py with the samples' own numbers.

A generation looks like its parents, five are clearly a new family, and twenty are something nobody has seen. Nobody gets stuck at a limit
or crumbles into dust, and whoever comes of it has the one body that everything can be read on.
"""

from __future__ import annotations

import copy
import itertools
import json
import random
from statistics import mean

import pytest
from breeding import Body, Breeder, Pet, Row, circle, grafts_from, row, unlike
from conftest import Copy, real
from morrow_ontology.inheritance import is_core, shorter_way
from morrow_ontology.kinship import differences
from morrow_ontology.model import Ontology, load

CIRCLES = 3
TERMS = {"offspring": "Siblings", "notWithin": 2, "additionsPerPassing": 1, "deepestBranching": 8, "mostOccurrences": 32}


@pytest.fixture(scope="module")
def families() -> list[dict[int, Row]]:
    """Three circles of forty friends with founders of every line, and what they come to after so many generations."""
    found = []
    for seed in range(CIRCLES):
        breeder = Breeder(real(), seed)
        found.append({g: row(breeder, g, pets) for g, pets in enumerate(circle(breeder, 40, 100)) if g in (0, 1, 5, 20, 100)})
    return found


def test_a_generation_looks_like_its_parents(families: list[dict[int, Row]]) -> None:
    for rows in families:
        assert all(rows[g].to_parents < 0.9 * rows[g].to_strangers for g in (1, 5, 20))
        assert rows[20].to_parents < 0.7 * rows[20].to_strangers, "the wilder they get, the plainer it is whose child one is"


def test_five_generations_are_a_new_family_and_twenty_are_something_new(families: list[dict[int, Row]]) -> None:
    for rows in families:
        as_founders_differ = rows[0].to_strangers
        assert as_founders_differ > 0.55, "two lines have next to nothing in common"
        assert rows[1].to_founders < 0.7 * as_founders_differ < 0.85 * as_founders_differ < rows[5].to_founders
        assert rows[20].to_founders > 1.05 * as_founders_differ, "further from any founder than founders are from each other"
        assert rows[1].new < 0.1 < 0.15 < rows[20].new, "parts turn up where no founder has any of the kind"
        assert rows[20].parts > 1.7 * rows[0].parts


def test_nobody_gets_stuck_at_a_limit_or_crumbles_into_dust(families: list[dict[int, Row]]) -> None:
    for rows in families:
        assert all(rows[g].full == 0 for g in rows)
        assert all(rows[g].small < 0.15 and rows[g].size > 0.12 for g in rows)


def test_a_family_wanders_and_does_not_grow_for_ever(families: list[dict[int, Row]]) -> None:
    """A hundred generations are years of play. They are as wild as after twenty, and nobody has turned into a bare lump either. All of it
    by how many parts founders begin with, because each block they bring gains and loses by itself."""
    begin = mean(rows[0].parts for rows in families)
    for g in (20, 100):
        most = max(rows[g].most_parts for rows in families)
        assert 5 / 3 * begin < mean(rows[g].parts for rows in families) < 10 / 3 * begin and 3 * begin < most
    assert all(rows[g].bare < 0.05 for rows in families for g in rows)


def test_at_a_hundred_generations_they_still_change_and_some_are_simpler_than_their_parents() -> None:
    breeder = Breeder(real(), 7)
    *_, before, last = (list(map(breeder.body, pets)) for g, pets in enumerate(circle(breeder, 24, 100)) if g in (0, 80, 100))
    assert mean(min(unlike(body, [one], breeder.circles) for one in before) for body in last) > 0.25
    breeder = Breeder(real(), 8)
    *_, last = circle(breeder, 24, 100)
    counts = [(breeder.body(pet).count, [breeder.body(parent).count for parent in pet.parents]) for pet in last]
    assert 0.1 < mean(count < min(parents) for count, parents in counts) < 0.6
    assert 0.05 < mean(count > max(parents) for count, parents in counts) < 0.6


def test_what_keeps_families_from_filling_up_is_that_parts_get_lost(life: Copy) -> None:
    life.set("Mutation_SproutLoss", mutationChance=0.0)
    o = load(life.root)
    breeder = Breeder(o, 7)
    *_, last = circle(breeder, 24, 60)
    assert row(breeder, 60, last).full > 0.5


def test_what_a_family_carries_is_bounded_by_its_parts_and_not_by_its_years() -> None:
    """Two homes tell each other both genomes, and keep them for good. So nothing may grow in there that no body shows."""
    breeder = Breeder(real(), 9)
    found = {g: pets for g, pets in enumerate(circle(breeder, 12, 100)) if g in (10, 100)}

    def each(pets: list[Pet]) -> float:
        """How many letters there are for each thing that is inherited."""
        sets = [one for pet in pets for one in (pet.first, pet.second)]
        held = sum(breeder.held(block) for one in sets for block in one.values())
        return sum(len(json.dumps(one)) for one in sets) / held

    # A founder's own addresses are short words, and there are fewer and fewer of those. That is all that is added, and it ends.
    assert each(found[100]) < 1.5 * each(found[10])
    addresses = [a for pet in found[100] for block in pet.first.values() for a in block["sprouts"]]
    assert max(map(len, addresses)) == 32


# ---- What one sees first ----

COAT = ("Channel_Hue", "Channel_Lightness", "Channel_Pattern", "Channel_Marking", "Channel_MarkHue")


def coats_apart(one: Body, other: Body, circles: set[str]) -> float:
    """How unlike two coats are: their color, how light that is, how much they are marked, with what, and in which color."""
    far = [2 * abs(shorter_way(one.itself[n], other.itself[n])) if n in circles else abs(one.itself[n] - other.itself[n]) for n in COAT]
    return sum(far) / len(far)


def legs(body: Body) -> int:
    """How many it goes about on: what sits on its underside and is long enough to be more than a bump."""
    least = next(test["atLeast"] for test in real().entry("Reading_Footholds")["reckonedFrom"]["where"] if test.get("channel"))
    there = [part for part in body.parts if (part.region, part.deep) == ("Region_Underside", 1)]
    return sum(2 if part.twice else 1 for part in there if part.measures["Channel_Length"] >= least)


@pytest.fixture(scope="module")
def generations() -> list[tuple[Breeder, list[tuple[Pet, Body, list[Body]]]]]:
    """The fifth and the twentieth generation of three circles of friends, each with its body and those of its parents."""
    found = []
    for seed in range(CIRCLES):
        breeder = Breeder(real(), seed)
        for pets in itertools.islice(circle(breeder, 40, 20), 5, None, 15):
            found.append((breeder, [(pet, breeder.body(pet), [breeder.body(one) for one in pet.parents]) for pet in pets if pet.parents]))
    return found


def test_a_family_is_known_by_its_coat(generations: list) -> None:
    for breeder, pets in generations:
        own = mean(coats_apart(body, one, breeder.circles) for _, body, parents in pets for one in parents)
        others = mean(coats_apart(pets[i][1], pets[i - 1][1], breeder.circles) for i in range(len(pets)))
        assert own < 0.9 * others


def test_most_have_as_many_legs_as_one_of_their_parents(generations: list) -> None:
    found = []
    for _, pets in generations:
        found.append(mean(legs(body) in map(legs, parents) for _, body, parents in pets))
        assert found[-1] > mean(legs(pets[i][1]) in (legs(pets[i - 1][1]), legs(pets[i - 2][1])) for i in range(len(pets)))
    assert mean(found) > 0.5


def test_legs_are_inherited_copied_and_lost_like_any_part(generations: list) -> None:
    """A founder of no line has four. Within twenty generations there are families on many, on two and on none."""
    breeder = Breeder(real(), 0)
    assert {legs(breeder.body(breeder.founder())) for _ in range(30)} == {4}
    seen = {legs(body) for _, pets in generations for _, body, _ in pets}
    assert {0, 2, 4, 6} <= seen and max(seen) >= 8
    assert any(
        "Region_Crown" == part.region and "leg" in part.kind for _, pets in generations for _, body, _ in pets for part in body.parts
    )


def test_which_side_is_up_wanders_and_the_body_itself_has_none(generations: list) -> None:
    last = [
        one for _, pets in generations[1::2] for pet, _, _ in pets for inherited in (pet.first, pet.second) for one in inherited.items()
    ]
    rolled = [sprout["rolled"] for name, block in last if name != "Block_Core" for sprout in block["sprouts"].values()]
    assert all(0 <= one < 1 for one in rolled) and 0.05 < mean(one != 0 for one in rolled) < 0.95
    assert all(sprout["rolled"] is None for name, block in last if name == "Block_Core" for sprout in block["sprouts"].values())


def test_where_a_measure_starts_goes_along_and_never_changes(generations: list) -> None:
    """So an eye is large from the first day also on a wing, and however small a family's eyes have become."""
    breeder = Breeder(real(), 2)
    founders = [breeder.founded(line) for line in (None, *breeder.lines)]
    begins = {s["address"]: s["starts"] for one in founders for block in one.values() for s in block["sprouts"].values()}
    assert begins["eye"] and not begins["bud"]
    for bred, pets in generations:
        sprouts = [s for pet, _, _ in pets for one in (pet.first, pet.second) for block in one.values() for s in block["sprouts"].values()]
        assert all(s["starts"] == begins[bred.kinds[s["address"]]] for s in sprouts)
    parent = breeder.founder()
    child = copy.deepcopy(parent.first)
    child["Block_Face"]["sprouts"]["eye"]["starts"]["Channel_Width"] = 0.1
    (face,), (before,) = ([b for b in breeder.saved(one)["blocks"] if b["block"] == "Block_Face"] for one in (child, parent.first))
    assert any("Channel_Width from 0.1" in problem for problem in differences(face, before, TERMS)), "and nobody can claim that it did"


# ---- Who is too close ----


def test_eight_friends_go_on_for_twenty_generations_with_the_largest_number_that_lets_them(life: Copy) -> None:
    """The next one would leave them with nobody to pair with, and then the circle ends and nothing hangs."""
    most = real().entry("Pairing_Friends")["notWithin"]
    assert most == real().entry("Action_PromiseEachOther")["notWithin"] >= 1, "partners go by the same"
    assert all(len(list(circle(Breeder(real(), seed), 8, 20))) == 21 for seed in range(8))
    life.set("Pairing_Friends", notWithin=most + 1)
    closer = load(life.root)
    assert all(len(list(circle(Breeder(closer, seed), 8, 20))) < 8 for seed in range(8))


def test_the_build_finds_nothing_wrong_with_any_child() -> None:
    """Breeding here and judging there were written apart, from the same page."""
    breeder, judged, grafted = Breeder(real(), 11), 0, 0
    for pets in circle(breeder, 12, 14):
        for pet in (pet for pet in pets if pet.parents):
            for inherited, parent in ((pet.first, pet.parents[0]), (pet.second, pet.parents[1])):
                carried = [breeder.saved(parent.first), breeder.saved(parent.second)]
                for block in breeder.saved(inherited)["blocks"]:
                    before = [variant for one in carried for variant in one["blocks"] if variant["block"] == block["block"]]
                    wrong = [list(differences(block, variant, TERMS, carried)) for variant in before]
                    assert [] in wrong, wrong
                    judged += 1
                    grafted += sum(sprout["copiedFromBlock"] is not None for sprout in block["sprouts"])
    assert judged > 1000 and grafted > 20


def test_a_graft_the_page_does_not_know_is_refused() -> None:
    """An eye on a wing is honest. One that sits where nothing was, that lost its other half, or that nobody carried isn't."""
    breeder = Breeder(real(), 2)
    parent = breeder.founder()
    eye = parent.first["Block_Face"]["sprouts"]["eye"]

    def grafted(**changed: object) -> list[str]:
        child = copy.deepcopy(parent.first)
        new = {**copy.deepcopy(eye), "address": "new", "copiedFrom": "eye", "copiedFromBlock": "Block_Face"}
        new |= {"onRegion": None, "onSprout": "bud", "mirrored": False, **changed}
        child["Block_Back"]["sprouts"]["new"] = new
        carried = [breeder.saved(parent.first), breeder.saved(parent.second)]
        (back,) = (block for block in breeder.saved(child)["blocks"] if block["block"] == "Block_Back")
        (before,) = (block for block in carried[0]["blocks"] if block["block"] == "Block_Back")
        return list(differences(back, before, TERMS, carried))

    assert grafted() == []
    assert grafted(onSprout=None, onRegion="Region_Back", mirrored=True) == []
    assert "neither beside nor on anything that was there" in grafted(onSprout=None, onRegion="Region_Crown", mirrored=True)[0]
    assert "is there once, but what it is made from is there on both sides" in grafted(onSprout="stub")[0]
    assert "is made from nothing that was" in grafted(copiedFrom="ninth-eye")[0]
    assert "is made from nothing that was" in grafted(copiedFromBlock="Block_Crown")[0]


def test_a_graft_comes_from_either_set_and_from_no_block_that_holds_something_unknown() -> None:
    """The eye of one set can speak of more than that of the other, when only one of them comes from newer founders."""
    breeder = Breeder(real(), 2)
    parent = breeder.founder()
    child = copy.deepcopy(parent.first)
    eye = {**copy.deepcopy(parent.first["Block_Face"]["sprouts"]["eye"]), "address": "new", "copiedFrom": "eye"}
    child["Block_Back"]["sprouts"]["new"] = {**eye, "copiedFromBlock": "Block_Face", "onRegion": None, "onSprout": "bud", "mirrored": False}
    parent.second["Block_Face"]["sprouts"]["eye"]["levels"]["Channel_Bend"] = 0.5

    def refused(*sets: dict) -> list[str]:
        saved = [breeder.saved(one) for one in sets]
        (back,) = (block for block in breeder.saved(child)["blocks"] if block["block"] == "Block_Back")
        (before,) = (block for block in saved[0]["blocks"] if block["block"] == "Block_Back")
        return list(differences(back, before, TERMS, saved))

    assert refused(parent.first, parent.second) == refused(parent.second, parent.first) == []
    strange = {**parent.first, "Block_Face": {**parent.first["Block_Face"], "unknowns": [{"unknownName": "Gene_Whistling"}]}}
    assert "is made from nothing that was" in refused(strange)[0]


def test_no_loss_leaves_a_block_without_sprouts() -> None:
    """From nothing nothing could grow there again, and a family that had lost its last ears would never have any."""
    breeder = Breeder(real(), 2)
    parent = breeder.founder()
    child = copy.deepcopy(parent.first)
    child["Block_Crown"]["sprouts"].clear()
    (crown,), (before,) = ([b for b in breeder.saved(one)["blocks"] if b["block"] == "Block_Crown"] for one in (child, parent.first))
    assert any("no loss ever leaves none" in problem for problem in differences(crown, before, TERMS))


def test_two_phones_draw_the_same_graft_however_they_store_a_set() -> None:
    chance, inherited = random.Random(4), Breeder(real(), 2).founded()
    order = grafts_from(inherited)
    assert order == sorted(order) and ("Block_Core", "body") not in order and len(order) == 11
    for _ in range(20):
        blocks = [
            (name, {**block, "sprouts": dict(chance.sample(list(block["sprouts"].items()), len(block["sprouts"])))})
            for name, block in chance.sample(list(inherited.items()), len(inherited))
        ]
        assert grafts_from(dict(blocks)) == order
    strange = {**inherited, "Block_Face": {**inherited["Block_Face"], "unknowns": [{"unknownName": "Gene_Whistling"}]}}
    assert grafts_from(strange) == [one for one in order if one[0] != "Block_Face"]


def test_parts_turn_up_elsewhere_by_grafts_alone(life: Copy) -> None:
    def seen(o: Ontology) -> float:
        breeder = Breeder(o, 3)
        *_, last = circle(breeder, 24, 15)
        return row(breeder, 15, last).new

    life.set("Mutation_SproutGraft", mutationChance=0.0)
    assert seen(real()) > 0.1 and seen(load(life.root)) == 0


def test_many_parts_are_no_reason_to_have_less_of_each() -> None:
    """A wild body has skin for nearly all it is to grow. What nobody can have is a body that is all sheets and all down."""
    breeder, wild = Breeder(real(), 5), []
    for pets in circle(breeder, 30, 25):
        for body in map(breeder.body, pets):
            skinned = [part for part in body.parts if "Channel_Flatness" in part.measures]
            many = sum(2 if part.twice else 1 for part in skinned)
            sheets = sum(
                (2 if p.twice else 1) * p.measures["Channel_Length"] * p.measures["Channel_Width"] * p.measures["Channel_Flatness"]
                for p in skinned
            )
            downy = sum((2 if part.twice else 1) * (part.measures.get("Channel_Down", 0) >= 0.4) for part in body.parts)
            assert not (many and sheets >= 0.75 * many and downy >= many)
            if body.count >= 30:
                wild.append(body.got)
    assert len(wild) > 50 and sum(wild) / len(wild) > 0.85


def test_everybody_has_the_one_body_that_all_can_be_read_on() -> None:
    """Whatever grows on it. And nothing that is inherited can make that body clear as glass, so no warning can fade with it."""
    breeder = Breeder(real(), 13)
    *_, last = circle(breeder, 24, 20)
    for pet in last:
        assert all(
            [is_itself(one) for one in inherited["Block_Core"]["sprouts"].values()] == [True] for inherited in (pet.first, pet.second)
        )
        assert "Channel_Clearness" not in breeder.body(pet).itself
    itself = [s for species in real().all("SpeciesDefinition") for b in species["foundsWith"] for s in b["foundsSprouts"] if is_core(s)]
    assert itself and not any(real().entry(one["quality"]).get("primitive") == "Clearness" for s in itself for one in s["foundsLevels"])


def is_itself(sprout: dict) -> bool:
    return sprout["onRegion"] is None and sprout["onSprout"] is None
