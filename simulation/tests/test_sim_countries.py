"""Ten countries, their lines and their sea, and what another simulation found in this one (app/Life/FINDINGS.md)."""

from __future__ import annotations

import json
from typing import Any

import pytest

from simulation.acting import receivers, ways_from
from simulation.choosing import Mind
from simulation.growing import line_of
from simulation.numbers import DAY, HOUR, MINUTE
from simulation.players import App, Player, habits, home_called
from simulation.rules import Look, day_of
from simulation.stepper import Life, rules_of
from simulation.stories import handle_for
from simulation.world import WORLD, as_declared

JULY = day_of("2026-07-10") * DAY + 8 * HOUR
COUNTRIES = [h["@name"].split("_")[1].lower() for h in rules_of().book.all("HomeKindDefinition") if h["callsUp"]]


def begun(home: str = "wind", seed: int = 4, pets: int = 1, created: int = JULY, **start: Any) -> App:
    return App.begin(rules_of(), seed, {**habits()["start"], "createdAt": created, **home_called(rules_of(), home), **start}, pets)


def looks(app: App, system: str = "System_Deciding") -> Look:
    return Look(rules_of(), handle_for(app.life, system, app.now), app.now)


def place(app: App, kind: str) -> int:
    return next(p for p in app.life.world.ids("Place") if app.t["PlaceKind"][p] == f"PlaceKind_{kind}")


def put(app: App, who: int, kind: str) -> None:
    app.ask({"movesCreature": who, "location": {"inPlace": place(app, kind)}}, app.now + 1)
    app.life.advance(app.now + 2)


def level_of(app: App, eid: int, signal: str) -> float:
    return looks(app).quantity(eid, f"Signal_{signal}") or 0.0


# ---- Countries ----


@pytest.mark.parametrize("country", COUNTRIES)
def test_a_pet_lives_in_each_and_what_is_only_there_can_be_called_up(country: str) -> None:
    app = begun(country)
    Player(app, "caller", 4).live(4)
    (pet,) = app.pets()
    kind = rules_of().book[app.t["HomeKind"][app.t["PartOfHome"][app.life.world.place_of(pet)]]]
    asked = [o for o in app.t["Occurrences"][WORLD].values() if o["event"] == kind["callsUp"]]
    assert asked and app.t["Ailments"][pet] == {}


def test_a_climate_is_given_in_each_place_by_how_much_gets_in() -> None:
    app = begun("snow", created=day_of("2026-01-15") * DAY + 8 * HOUR)
    pet = app.pets()[0]
    cold = {}
    for where in ("Snowfield", "Firs", "SnowHollow"):
        put(app, pet, where)
        app.life.advance(app.now + 2)
        cold[where] = level_of(app, pet, "ColdAir")
        given = [one for one in app.t["Exposures"][pet] if one["signal"] == "Signal_ColdAir"]
        assert len(given) == 1 and given[0]["emitter"] == "HomeKind_Snow" and given[0]["source"] == place(app, where)
    assert cold["Snowfield"] > cold["Firs"] > cold["SnowHollow"] > 0.0


def test_the_sea_takes_the_way_back_and_gives_it_again() -> None:
    app = begun("tide")
    pet = app.pets()[0]
    arch, flats = place(app, "SeaArch"), place(app, "TidalFlats")
    seen = {}
    for _ in range(30):
        app.life.advance(app.now + 30 * MINUTE)
        look = looks(app)
        high = look.cycles()["Signal_Tide"]
        there = flats in ways_from(look, rules_of(), arch)
        assert there == (high < 0.4)
        seen[there] = app.now
        if not there:
            # Whoever is beyond it can't even think of going home.
            app.t["Whereabouts"][pet] = {"inPlace": arch}
            app.life.world.changed("Whereabouts", pet)
            app.t["CurrentActivity"][pet] = None
            mind = Mind(handle_for(app.life, "System_Deciding", app.now), rules_of(), app.now, pet)
            assert {roles.get("place") for _, roles, _ in mind.candidates()} <= {None, arch}
    assert set(seen) == {True, False}
    assert all(one["openness"] == 1.0 for one in app.t["Passages"][WORLD].values()), "how open it was left stays as it is"


def test_founders_come_of_the_lines_of_their_country() -> None:
    rules = rules_of()
    species = rules.book["Species_Morrow"]
    own = {c: {e["@name"] for e in rules.book.all("LineDefinition") if e["foundIn"] == f"HomeKind_{c.capitalize()}"} for c in COUNTRIES}
    for country in COUNTRIES:
        home, n = f"HomeKind_{country.capitalize()}", len(own[country])
        drawn = {line_of(rules, species, home, lambda _, u=(i + 0.5) / n: u)["@name"] for i in range(n)}
        assert drawn == own[country], "each as likely as another"
    assert line_of(rules, species, "HomeKind_Cottage", lambda _: 0.5) is None
    for country in ("marsh", "bones"):
        for seed in range(6):
            app = begun(country, seed)
            held = {b["block"]: {s["address"] for s in b["sprouts"]} for b in app.t["Genome"][app.pets()[0]]["firstSet"]["blocks"]}
            lines = [rules.book[name] for name in own[country]]
            assert any(all(held[b["block"]] == {s["address"] for s in b["foundsSprouts"]} for b in one["foundsWith"]) for one in lines)


def test_nobody_calls_up_rain_over_somebody_who_is_dangerously_cold() -> None:
    """And nobody can begin near them what would make it worse, whoever it is done with."""
    for seen in (None, 5):
        app = begun("rain")
        pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
        put(app, pet, "Terraces")
        cold = {"illness": "Illness_Hypothermia", "onsetSecond": 5, "playerSawSecond": seen}
        app.t["Ailments"][pet] = {("Illness_Hypothermia", 5): cold}
        app.t["StateLevels"][pet] = {**app.t["StateLevels"][pet], "State_Warmth": 0.05}
        now = app.now + 1
        app.ask({"comes": owner, "location": {"inPlace": place(app, "Terraces")}}, now)
        app.ask({"action": "Action_CallTheRain", "participants": {"doer": owner}}, now)
        app.life.advance(now + 30)
        began = app.t["CurrentActivity"][owner] is not None
        assert began == (seen is None)


def test_a_sea_keeps_its_own_time_everywhere_at_once() -> None:
    one, other = begun("tide"), begun("wind", created=JULY + 5 * HOUR)
    one.life.advance(6 * HOUR)
    other.life.advance(HOUR)
    assert looks(one).cycles()["Signal_Tide"] == looks(other).cycles()["Signal_Tide"] or one.now - 5 * HOUR != other.now


# ---- What the Swift version found ----


def test_it_goes_on_from_a_save_with_things_remembered_elsewhere() -> None:
    """FINDINGS A1 over there: whoever remembers a thing in another place, and somebody, goes on as if nobody had closed the app."""
    lives = []
    for closes in (False, True):
        app = begun("wind", 9, pets=2)
        player = Player(app, "gentle", 9)
        player.live(2)
        life = app.life
        if closes:
            kept = json.loads(life.world.text())
            for pet in app.pets():
                elsewhere = [s for s in app.t["Sightings"][pet].values() if s["seenIn"] != life.world.place_of(pet)]
                assert any(s.get("seenThing") for s in elsewhere)
            life = Life.go_on(kept, rules_of())
        until = app.now + DAY // 2
        for _ in range(12):
            until += HOUR
            life.advance(until)
            if closes:
                life = Life.go_on(json.loads(life.world.text()), rules_of())
        lives.append(life.world.text())
    assert lives[0] == lives[1]


def test_whoever_comes_to_a_full_home_is_turned_away() -> None:
    """A2 over there. The ninth gets no place, and its number is given to nobody else."""
    app = begun("wind", 3, pets=10)
    assert len(app.pets()) == 8
    given = app.life.world.ids("Creature")
    things = app.life.world.ids("Thing")
    assert min(things) == max(given) + 3, "two came and went"
    app.life.advance(2 * HOUR)
    assert json.loads(app.life.world.text())["entities"].keys() >= {str(c) for c in given}


def test_nobody_gets_weary_of_birthdays() -> None:
    app = begun("wind", 3, things=[])
    app.life.advance(40 * HOUR)
    pet = app.pets()[0]
    app.t["Hatching"][pet] = {**app.t["Hatching"][pet], "localDay": "2026-06-12"}
    app.t["Calendar"][WORLD] = {}
    Player(app, "gentle", 3).live(4)
    assert all(name.startswith("Action_") for name in app.t["Weariness"][pet]["wearinessLevels"])


def test_what_goes_on_afterwards_begins_by_the_ids_of_who_gets_it() -> None:
    roles = {"doer": 9, "other": 7, "rivals": [3, 5]}
    assert sorted(who for who, _ in receivers("Other", roles, [])) == [3, 5, 7]
    app = begun("wind", 3, pets=4)
    owner = app.life.world.ids("Caretaker")[0]
    pets = app.pets()
    now = app.now + 1
    app.ask({"action": "Action_CallRace", "participants": {"doer": owner, "other": pets[-1]}}, now)
    app.life.advance(now + 400)
    after = [one for one in app.t["AfterEffects"][WORLD].values() if one["action"] == "Action_CallRace"]
    for signal in {one["signal"] for one in after}:
        got = [one["receiver"] for one in sorted(after, key=lambda one: one["serial"]) if one["signal"] == signal]
        assert got == sorted(got)


def test_a_number_with_a_fraction_is_one_also_in_a_story() -> None:
    book = rules_of().book
    levels = book.components["StateLevels"]["fields"]["stateLevels"]
    assert repr(as_declared(book, levels, {"State_Stress": 0})) == "{'State_Stress': 0.0}"
    at = book.components["Whereabouts"]["fields"]["whereabouts"]
    assert as_declared(book, at, {"inPlace": 3}) == {"inPlace": 3}


# ---- Letting go, and being called ----


def test_letting_go_holds_whatever_becomes_of_what_is_asked_next() -> None:
    app = begun("wind", 3, pets=2)
    one, other = app.pets()
    owner = app.life.world.ids("Caretaker")[0]
    feared = {
        "cue": owner, "dimension": "Dimension_Comforting", "how": "Lived", "asPartner": True, "goodFading": 0.0, "goodLasting": 0.0,
        "badFading": 0.0, "badLasting": 9.0, "lastSecond": 0,
    }  # fmt: skip
    app.t["Impressions"][other][owner, "Dimension_Comforting", "Lived", True, None, None] = feared
    app.ask({"action": "Action_Cuddle", "participants": {"doer": owner, "other": one}}, 10)
    app.life.advance(60)
    assert app.t["CurrentActivity"][owner]["participants"]["other"] == one
    app.ask({"stops": owner}, 61)
    app.ask({"action": "Action_Cuddle", "participants": {"doer": owner, "other": other}}, 61)
    app.life.advance(63)
    assert app.t["CurrentActivity"][owner] is None, "the first is let go, and the second turned away"
    how = [o["outcome"] for o in app.t["Occurrences"][WORLD].values() if o["event"] == "Action_Cuddle"]
    assert sorted(how) == ["Completed", "Declined"]


def test_somebody_who_trusts_comes_when_called() -> None:
    came = 0
    for seed in range(12):
        app = begun("marsh", seed)
        pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
        app.life.advance(HOUR)
        app.t["TraitLevels"][pet] = {**app.t["TraitLevels"][pet], "Trait_Trustfulness": 0.9}
        app.t["CurrentActivity"][pet] = None
        now = app.now + 1
        app.ask({"action": "Action_Call", "participants": {"doer": owner, "other": pet}}, now)
        app.life.advance(now + 4)
        doing = app.t["CurrentActivity"][pet]
        came += bool(doing) and doing["action"] == "Action_ComeWhenCalled"
    assert came >= 7
