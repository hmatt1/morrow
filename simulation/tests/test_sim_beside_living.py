"""One visit lived here and in the small model of tools/tests/living.py, written by somebody else from the same page: what a pet
feels, grows and learns in it comes to the same."""

from __future__ import annotations

import sys
from typing import Any

import pytest

from simulation.book import ROOT
from simulation.numbers import DAY, MINUTE
from simulation.players import App, habits
from simulation.rules import Look
from simulation.stepper import rules_of
from simulation.stories import handle_for

sys.path.insert(0, str(ROOT / "tools" / "tests"))

from living import Pet, Room  # noqa: E402
from morrow_ontology.model import load  # noqa: E402

APRIL = 1775001600  # midnight on the first of April 2026, the ninety-first day of its year
NEAR = 1e-3  # the small model takes every year for 365.25 days, and how open a window is from the start of a step


@pytest.fixture(scope="module")
def ontology() -> Any:
    return load(ROOT)


VISITS = {
    "being held, upset": ("Action_Cuddle", 300, {"State_Stress": 0.8, "State_Company": 0.3, "State_Energy": 0.4}),
    "being held, and full of everything": ("Action_Cuddle", 300, {"State_Stress": 0.02, "State_Company": 0.99, "State_Energy": 0.99}),
    "a meal": ("Action_SpoonFeed", 240, {"State_Stress": 0.5, "State_Energy": 0.2, "State_Nausea": 0.3}),
    "medicine": ("Action_GiveMedicine", 60, {"State_Stress": 0.5, "State_Infection": 0.4, "State_Tiredness": 0.8}),
}


@pytest.mark.parametrize("name", VISITS)
def test_a_visit_comes_to_the_same(ontology: Any, name: str) -> None:
    action, seconds, levels = VISITS[name]
    start = {**habits()["start"], "createdAt": APRIL, "things": []}
    app = App.begin(rules_of(), 5, start)
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    began = 2 * DAY + 600 * MINUTE
    app.life.advance(began)
    app.ask({"action": action, "participants": {"doer": owner, "other": pet}}, began)
    app.life.advance(began + 1)
    app.t["StateLevels"][pet] = {**app.t["StateLevels"][pet], **levels}
    known = {key: dict(one) for key, one in app.t["Impressions"][pet].items()}
    assert app.life.now == began

    room = Room(ontology, now=began, place="PlaceKind_Den", home="HomeKind_Wilds", new_year=90.0, at_home={"Hatched": 1, "Places": 4})
    small: Pet = room.add("Pip", began / DAY)
    small.genes = dict(rules_of().shown(app.t["Genome"][pet]))
    small.levels = {**small.levels, **app.t["StateLevels"][pet], **app.t["TraitLevels"][pet]}

    app.life.advance(began + seconds - 1)  # up to the last step but one, so that nobody has begun anything else
    full = seconds - 60
    room.do(action.removeprefix("Action_"), "Owner", full, other="Pip")
    mine = {**app.t["StateLevels"][pet], **app.t["TraitLevels"][pet]}
    assert app.life.now == began + full
    for quantity, level in mine.items():
        assert level == pytest.approx(small.levels[quantity], abs=NEAR), quantity

    look = Look(rules_of(), handle_for(app.life, "System_Deciding", app.now), app.now)
    for dimension in rules_of().dimensions.values():
        for cue, called in ((owner, "Owner"), (action, action)):
            before = sum(one["goodFading"] + one["badFading"] for key, one in known.items() if key[:2] == (cue, dimension.name))
            if before < 1e-9:  # what it knew already the small model doesn't
                assert look.expects(pet, dimension, cue) == pytest.approx(small.expects(dimension.name, called), abs=3 * NEAR), (
                    dimension.name,
                    called,
                )
