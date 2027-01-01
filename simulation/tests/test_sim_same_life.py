"""The same inputs give the same life: lived twice, saved and gone on, with the app open or closed, stored in another order, on another run
of Python, and with everything looked up anew as it is in debug mode."""

from __future__ import annotations

import hashlib
import json
import random
import subprocess
import sys
from typing import Any

import pytest

from simulation import golden
from simulation.numbers import HOUR, MINUTE
from simulation.players import App, Player, habits
from simulation.stepper import Life, rules_of
from simulation.world import WORLD, World

START = {**habits()["start"], "createdAt": 1775030400}  # eight in the morning of the first of April 2026


def begun(seed: int = 7, pets: int = 1, debug: bool = False) -> App:
    return App.begin(rules_of(), seed, START, pets, 2, debug)


def asked(app: App) -> None:
    """A morning with a bit of everything in it: a meal, a game, medicine, a blanket, a thing that comes and one that goes."""
    owner, other = app.life.world.ids("Caretaker")
    things = {app.t["ThingKind"][thing]: thing for thing in app.life.world.alive("Thing")}
    ball, blanket = things["ThingKind_Ball"], things["ThingKind_Blanket"]
    for pet in app.pets():
        who = {"doer": owner, "other": pet}
        for minute, payload in (
            (10, {"action": "Action_SpoonFeed", "participants": who}),
            (15, {"action": "Action_PlayCatch", "participants": {**who, "thing": ball}, "howWell": 0.8}),
            (19, {"stops": owner}),
            (20, {"action": "Action_GiveMedicine", "participants": {**who, "doer": other}}),
            (21, {"action": "Action_WrapUp", "participants": {**who, "thing": blanket}}),
            (27, {"stops": owner}),
            (40, {"addsThing": "ThingKind_Apple", "location": {"inPlace": app.life.world.place_of(pet)}}),
            (95, {"action": "Action_RaiseHand", "participants": who}),
            (97, {"movesCreature": pet, "location": {"inPlace": app.life.world.ids("Place")[1]}}),
            (130, {"localOffset": 3600}),
            (150, {"action": "Action_Cuddle", "participants": who}),
        ):
            app.ask(payload, minute * MINUTE + pet)
    app.ask({"removesThing": ball}, 200 * MINUTE)
    # And one that comes to nothing, because a thing can't be thrown that isn't there any more.
    gone = {"doer": owner, "other": app.pets()[0], "thing": ball}
    app.ask({"action": "Action_PlayCatch", "participants": gone}, 201 * MINUTE)


def text_of(life: Life) -> str:
    return life.world.text()


@pytest.fixture(scope="module")
def lived() -> str:
    app = begun()
    asked(app)
    app.life.advance(8 * HOUR)
    return text_of(app.life)


def test_twice(lived: str) -> None:
    app = begun()
    asked(app)
    app.life.advance(8 * HOUR)
    assert text_of(app.life) == lived


def test_another_seed_is_another_life(lived: str) -> None:
    app = begun(8)
    asked(app)
    app.life.advance(8 * HOUR)
    assert text_of(app.life) != lived


def test_however_often_the_app_was_open(lived: str) -> None:
    """Advancing never makes a boundary."""
    app, looks = begun(), random.Random(1)
    asked(app)
    at = 2
    while at < 8 * HOUR:
        at = min(8 * HOUR, at + looks.choice((1, 7, 59, 61, 600, 3601)))
        app.life.advance(at)
    assert text_of(app.life) == lived


def test_saved_and_gone_on_at_any_moment(lived: str) -> None:
    """Also in the middle of a meal, a second after something was asked, and as it sleeps."""
    app = begun()
    asked(app)
    life = app.life
    for at in (3, 10 * MINUTE + 30, 15 * MINUTE + 9, 21 * MINUTE + 10, 41 * MINUTE, 97 * MINUTE + 9, 3 * HOUR, 5 * HOUR + 17):
        life.advance(at)
        life = Life.go_on(json.loads(text_of(life)), rules_of())
    life.advance(8 * HOUR)
    assert text_of(life) == lived
    assert '"outcome": "Failed"' in lived, "also with something in it that never began"


def shuffled(value: Any, chance: random.Random) -> Any:
    """The same save with all of its keys, and all lists of records, in another order."""
    if isinstance(value, dict):
        items = [(k, shuffled(v, chance)) for k, v in value.items()]
        chance.shuffle(items)
        return dict(items)
    if isinstance(value, list) and value and isinstance(value[0], dict):
        found = [shuffled(one, chance) for one in value]
        chance.shuffle(found)
        return found
    return value


def test_whatever_order_it_is_stored_in(lived: str) -> None:
    app, chance = begun(), random.Random(5)
    asked(app)
    life = app.life
    for at in (12 * MINUTE, 90 * MINUTE, 4 * HOUR):
        life.advance(at)
        saved = json.loads(text_of(life))
        life = Life.go_on(shuffled(saved, chance), rules_of())
        scramble(life.world, chance)
    life.advance(8 * HOUR)
    assert text_of(life) == lived


def scramble(world: World, chance: random.Random) -> None:
    """Puts the entities of every table in another order, while the world goes on."""
    for name, table in world.t.items():
        items = list(table.items())
        chance.shuffle(items)
        table.clear()
        table.update(items)
        assert world.t[name] is table
    classes = list(world.classes.items())
    chance.shuffle(classes)
    world.classes.clear()
    world.classes.update(classes)


def test_on_another_run_of_python() -> None:
    """Sets come in another order each time Python starts, so nothing may ever go by that."""
    code = (
        "import hashlib; from simulation.tests.test_sim_same_life import *;"
        "app = begun(); asked(app); app.life.advance(3 * HOUR); print(hashlib.sha256(text_of(app.life).encode()).hexdigest())"
    )
    found = set()
    for seed in ("1", "2"):
        ran = subprocess.run(
            [sys.executable, "-c", code], env={**environment(), "PYTHONHASHSEED": seed}, capture_output=True, text=True, check=True
        )
        found.add(ran.stdout.strip())
    app = begun()
    asked(app)
    app.life.advance(3 * HOUR)
    assert found == {hashlib.sha256(text_of(app.life).encode()).hexdigest()}


def environment() -> dict[str, str]:
    import os

    return dict(os.environ)


def test_everything_looked_up_anew_and_guarded() -> None:
    """In debug mode nothing that was worked out before is used again, and whatever a system doesn't declare raises. It is the same life."""
    quick, careful = begun(pets=2), begun(pets=2, debug=True)
    for app in (quick, careful):
        asked(app)
        app.life.advance(200 * MINUTE)
    assert text_of(quick.life) == text_of(careful.life)


def test_whether_anybody_looks() -> None:
    """A diary and a player's app only look."""
    from simulation.diary import Diary

    plain, watched = begun(), begun()
    Diary(watched.life, watched.pets()[0])
    for app in (plain, watched):
        asked(app)
        app.life.advance(4 * HOUR)
    assert text_of(plain.life) == text_of(watched.life)


@pytest.mark.parametrize("name", golden.LIVES)
def test_as_it_was_recorded(name: str) -> None:
    written = json.loads((golden.FOLDER / f"{name}.json").read_text(encoding="utf-8"))
    if written["rulebook"] != golden.rulebook_print():
        pytest.skip("the ontology has changed since. Record the lives anew with `uv run morrow golden --write`")
    assert golden.differences(name) == []


def test_the_same_input_twice_does_nothing() -> None:
    app = begun()
    pet, place = app.pets()[0], app.life.world.ids("Place")[0]
    for _ in range(2):
        app.life.ask({"addsThing": "ThingKind_Ball", "location": {"inPlace": place}}, 100, 1, "one-ball")
    app.life.advance(200)
    app.life.ask({"addsThing": "ThingKind_Ball", "location": {"inPlace": place}}, 300, 1, "one-ball")
    app.life.advance(400)
    balls = [thing for thing in app.life.world.ids("Thing") if app.t["ThingKind"][thing] == "ThingKind_Ball"]
    assert len(balls) == 2, "the one it began with, and one more"
    assert app.t["Death"][pet] is None


def test_an_input_that_comes_late_takes_effect_at_once_and_one_that_is_too_old_is_refused() -> None:
    app = begun()
    app.life.advance(600)
    app.life.ask({"names": app.pets()[0], "petName": "Late"}, 30, 1, "late")
    app.life.advance(700)
    done = app.t["PendingInputs"][WORLD]["pendingInputs"]["late"]
    assert app.t["PetName"][app.pets()[0]] == "Late" and done["appliedSecond"] == 541, "the earliest second that isn't lived yet"
    pending = app.t["PendingInputs"][WORLD]
    app.t["PendingInputs"][WORLD] = {**pending, "refusesBefore": 500}
    app.life.ask({"names": app.pets()[0], "petName": "Ancient"}, 400, 1, "ancient")
    app.life.advance(800)
    assert app.t["PetName"][app.pets()[0]] == "Late"


def test_a_long_gap_waits_for_somebody_to_say_so() -> None:
    app = begun()
    Player(app, "nobody", 1)
    week = int(rules_of().world["longestTrustedAbsence"] * HOUR)
    assert not app.life.advance(week + HOUR)
    assert app.now < 10, "nothing was lived"
    app.ask({"awayUntil": week + HOUR}, app.now + 1)
    assert app.life.may_cross(week + HOUR)
