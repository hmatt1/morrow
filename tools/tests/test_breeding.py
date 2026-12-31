"""What families come to over the generations: what the owner asked of bodies, played by breeding.py with the samples' own numbers.

A generation looks like its parents, five are clearly a new family, and twenty are something nobody has seen. Nobody gets stuck at a limit
or crumbles into dust, and whoever comes of it has the one body that everything can be read on.
"""

from __future__ import annotations

import copy

import pytest
from breeding import Breeder, Row, circle, row
from conftest import ROOT, real
from morrow_ontology.inheritance import is_core
from morrow_ontology.kinship import differences
from morrow_ontology.model import Ontology, load

CIRCLES = 3
TERMS = {"offspring": "Siblings", "notWithin": 3, "additionsPerPassing": 1, "deepestBranching": 8, "mostOccurrences": 32}


@pytest.fixture(scope="module")
def families() -> list[dict[int, Row]]:
    """Three circles of forty friends, and what they come to after so many generations."""
    found = []
    for seed in range(CIRCLES):
        breeder = Breeder(real(), seed)
        found.append({g: row(breeder, g, pets) for g, pets in enumerate(circle(breeder, 40, 20, 1)) if g in (0, 1, 5, 20)})
    return found


def test_a_generation_looks_like_its_parents(families: list[dict[int, Row]]) -> None:
    for rows in families:
        assert all(rows[g].to_parents < 0.9 * rows[g].to_strangers for g in (1, 5, 20))
        assert rows[20].to_parents < 0.7 * rows[20].to_strangers, "the wilder they get, the plainer it is whose child one is"


def test_five_generations_are_a_new_family_and_twenty_are_something_new(families: list[dict[int, Row]]) -> None:
    for rows in families:
        as_founders_differ = rows[0].to_strangers
        assert rows[1].to_founders < 1.5 * as_founders_differ < rows[5].to_founders
        assert rows[20].to_founders > 2.5 * as_founders_differ
        assert rows[1].new < 0.1 < 0.15 < rows[20].new, "parts turn up where no founder has any of the kind"
        assert rows[20].parts > 1.7 * rows[0].parts


def test_nobody_gets_stuck_at_a_limit_or_crumbles_into_dust(families: list[dict[int, Row]]) -> None:
    for rows in families:
        assert all(rows[g].full == 0 for g in rows)
        assert all(rows[g].small < 0.15 and rows[g].size > 0.12 for g in rows)


@pytest.mark.parametrize(("loses", "stuck"), [(None, False), (0.0, True)])
def test_sixty_generations_go_on_changing(loses: float | None, stuck: bool) -> None:
    """More than two years of play. What keeps families from filling up is that parts get lost as well: without that all would be stuck."""
    o = load(ROOT)
    if loses is not None:
        o.entry("Mutation_SproutLoss").values["mutationChance"] = loses
    breeder = Breeder(o, 7)
    rows = {g: row(breeder, g, pets) for g, pets in enumerate(circle(breeder, 24, 60, 1)) if g in (40, 60)}
    assert (rows[60].full > 0.5) == stuck and (stuck or rows[60].full < 0.1)
    assert stuck or rows[60].to_founders > rows[40].to_founders - 0.05


def test_the_build_finds_nothing_wrong_with_any_child() -> None:
    """Breeding here and judging there were written apart, from the same page."""
    breeder, judged, grafted = Breeder(real(), 11), 0, 0
    for pets in circle(breeder, 12, 14, 1):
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


def test_parts_turn_up_elsewhere_by_grafts_alone() -> None:
    def seen(o: Ontology) -> float:
        breeder = Breeder(o, 3)
        *_, last = circle(breeder, 24, 15, 1)
        return row(breeder, 15, last).new

    without = load(ROOT)
    without.entry("Mutation_SproutGraft").values["mutationChance"] = 0.0
    assert seen(real()) > 0.1 and seen(without) == 0


def test_many_parts_are_no_reason_to_have_less_of_each() -> None:
    """A wild body has skin for nearly all it is to grow. What nobody can have is a body that is all sheets and all down."""
    breeder, wild = Breeder(real(), 5), []
    for pets in circle(breeder, 30, 25, 1):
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
    *_, last = circle(breeder, 24, 20, 1)
    for pet in last:
        assert all(
            [is_itself(one) for one in inherited["Block_Core"]["sprouts"].values()] == [True] for inherited in (pet.first, pet.second)
        )
        assert "Channel_Clearness" not in breeder.body(pet).itself
    itself = [s for species in real().all("SpeciesDefinition") for b in species["foundsWith"] for s in b["foundsSprouts"] if is_core(s)]
    assert itself and not any(real().entry(one["quality"]).get("primitive") == "Clearness" for s in itself for one in s["foundsLevels"])


def is_itself(sprout: dict) -> bool:
    return sprout["onRegion"] is None and sprout["onSprout"] is None
