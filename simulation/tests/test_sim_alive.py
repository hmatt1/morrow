"""The ten decisions of .opencode/work/alive.md, each as something that can be seen in a life.

How often and how much is for `morrow alive`.
"""

from __future__ import annotations

from collections import Counter
from typing import Any

import pytest

from simulation.choosing import Mind
from simulation.numbers import DAY, HOUR, MINUTE
from simulation.players import App, Player, habits
from simulation.rules import Look
from simulation.stepper import Life, rules_of
from simulation.stories import handle_for

APRIL = 1775001600  # midnight on the first of April 2026


def begun(seed: int = 5, **start: Any) -> App:
    return App.begin(rules_of(), seed, {**habits()["start"], "createdAt": APRIL, **start})


def act(app: App, name: str, pet: int, who: int, second: int, **more: int) -> None:
    app.ask({"action": f"Action_{name}", "participants": {"doer": who, "other": pet, **more}}, second)


def looks(app: App) -> Look:
    return Look(rules_of(), handle_for(app.life, "System_Deciding", app.now), app.now)


def set_levels(app: App, pet: int, **levels: float) -> None:
    app.t["StateLevels"][pet] = {**app.t["StateLevels"][pet], **{f"State_{name}": level for name, level in levels.items()}}


def what_it_could_do(app: App, pet: int) -> list[tuple[str, dict[str, int]]]:
    mind = Mind(handle_for(app.life, "System_Deciding", app.now), rules_of(), app.now, pet)
    return [(e["@name"], roles) for e, roles, _ in mind.candidates()]


# ---- 1 and 2. Care and calm ----


def test_care_takes_seconds_and_what_is_still_to_be_done_goes_on_by_itself() -> None:
    app = begun()
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    blanket = app.things(kind="ThingKind_Blanket")[0]
    act(app, "WrapUp", pet, owner, HOUR, thing=blanket)
    app.life.advance(HOUR + 2 * MINUTE)
    assert app.t["CurrentActivity"][owner] is None, "the hand is free again"
    assert looks(app).quantity(pet, "Signal_Cover") >= 0.8, "and it is still snug"
    for e in rules_of().book.all("ActionDefinition"):
        if e["performedBy"] == "Caretaker" and e["emergency"]:
            assert e["longestSeconds"] <= MINUTE, f"{e['@name']} keeps a player waiting"


def test_a_contented_pet_rests_where_calm_is_and_nerves_show() -> None:
    stress = {}
    for nerves in (0.4, 0.9):
        app = begun()
        pet = app.pets()[0]
        genome = app.t["Genome"][pet]
        for which in genome.values():
            for block in which["blocks"]:
                for allele in block["alleles"]:
                    if allele["gene"] == "Gene_StressReactivity":
                        allele["level"] = nerves
        rules_of()._genes.clear()
        for _ in range(36):
            set_levels(app, pet, Energy=1.0, Company=1.0, Wetness=0.0)
            app.life.advance(app.now + HOUR)
        stress[nerves] = app.t["StateLevels"][pet]["State_Stress"]
    assert 0.0 < stress[0.4] < stress[0.9], "full and never alone, and still not pressed against nothing"


# ---- 3 and 4. Luck, and what is new ----


def test_ten_things_to_sniff_at_make_sniffing_no_likelier() -> None:
    """The same pet at the same moment, with other luck: once with one new thing about, and once with ten."""

    def sniffs(things: int) -> int:
        app, found = begun(things=["ThingKind_Lamp"] * things), 0
        pet = app.pets()[0]
        app.life.advance(2 * HOUR)
        app.t["CurrentActivity"][pet] = None
        for seed in range(300):
            app.t["Origin"][0]["seed"] = seed
            intent = Mind(handle_for(app.life, "System_Deciding", app.now), rules_of(), app.now, pet).choose()
            found += bool(intent) and intent["action"] == "Action_Investigate"
        return found

    one, ten = sniffs(1), sniffs(10)
    assert 10 < one and ten < 2.5 * one, (one, ten)


def test_what_is_known_is_not_new_and_becomes_so_again() -> None:
    app = begun()
    pet = app.pets()[0]
    app.life.advance(2 * DAY)
    look, here = looks(app), app.life.world.place_of(pet)
    assert look.newness(pet, here) < 0.05, "it has been there for hours"
    stranger = app.life.world.ids("Place")
    assert 0.0 <= min(look.newness(pet, place) for place in stranger) <= max(look.newness(pet, place) for place in stranger) <= 1.0
    later = Look(rules_of(), handle_for(app.life, "System_Deciding", app.now), app.now + 60 * DAY)
    assert later.newness(pet, here) > 0.5
    ball = app.things(kind="ThingKind_Ball")[0]
    app.t["Familiarity"][pet] = {"ThingKind_Ball": {"familiarWith": "ThingKind_Ball", "known": 1.0, "lastSecond": app.now}}
    assert 0.0 < looks(app).newness(pet, ball) < 0.5, "another one of a kind it knows"


# ---- 5. The night ----


def test_it_sleeps_at_night_until_it_is_rested_and_mostly_in_one_place() -> None:
    app = begun(3)
    player, pet = Player(app, "gentle", 3), app.pets()[0]
    asleep: Counter[bool] = Counter()
    bouts: dict[int, list[int]] = {}

    def watch(life: Life) -> None:
        doing, hour = app.t["CurrentActivity"][pet], life.now % DAY // HOUR
        sleeps = bool(doing) and doing["action"] == "Action_Sleep"
        if life.now > 6 * DAY and hour in (0, 1, 2, 7, 8, 18, 19):
            asleep[sleeps, hour < 3] += 1
        if sleeps and life.now > 6 * DAY:
            bouts[doing["serial"]] = [life.now - doing["startSecond"], life.world.place_of(pet)]

    app.life.watchers.append(watch)
    player.live(16)
    night, day = (asleep[True, dark] / (asleep[True, dark] + asleep[False, dark]) for dark in (True, False))
    assert night > 0.7 > 0.3 > day
    long = [where for lasted, where in bouts.values() if lasted > 3 * HOUR]
    assert len(long) >= 7 and Counter(long).most_common(1)[0][1] >= 0.6 * len(long)


# ---- 6. Coming and going ----


def test_whoever_has_gone_is_nowhere_and_nothing_can_be_done_with_them() -> None:
    app = begun()
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    app.life.advance(HOUR)
    assert any(roles.get("other") == owner for _, roles in what_it_could_do(app, pet))
    act(app, "Cuddle", pet, owner, HOUR + 1)
    app.ask({"goes": owner}, HOUR + MINUTE)
    app.life.advance(HOUR + MINUTE + 1)
    assert app.life.world.place_of(owner) is None and app.t["CurrentActivity"][owner] is None
    hug = next(o for o in reversed(app.t["Occurrences"][0].values()) if o["event"] == "Action_Cuddle")
    assert hug["outcome"] == "Completed", "it was long enough, and they only let go"
    app.life.advance(HOUR + 20 * MINUTE)
    assert not any(roles.get("other") == owner for _, roles in what_it_could_do(app, pet))
    app.ask({"comes": owner, "location": {"inPlace": app.life.world.ids("Place")[0]}}, 2 * HOUR)
    app.life.advance(2 * HOUR + 1)
    assert app.life.world.place_of(owner) == app.life.world.ids("Place")[0] and app.t["Presence"][owner] == 2 * HOUR


def test_an_emergency_goes_on_when_whoever_began_it_goes() -> None:
    app = begun()
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    set_levels(app, pet, Energy=0.1)
    act(app, "SpoonFeed", pet, owner, 60)
    app.ask({"goes": owner}, 63)
    app.life.advance(2 * MINUTE)
    assert app.t["StateLevels"][pet]["State_Energy"] > 0.5


def test_somebody_who_always_comes_at_one_hour_is_waited_for() -> None:
    app = begun()
    Player(app, "gentle", 5).live(12)
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    hours = {one["hour"]: one["awaited"] for one in app.t["Relations"][pet][owner]["visitHours"]}
    assert hours and all(hour in (7, 8, 18, 19, 20) for hour in hours)
    book = handle_for(app.life, "System_Deciding", app.now)

    def awaited(hour: int) -> float:
        return Look(rules_of(), book, app.now - app.now % DAY + DAY + hour * HOUR).reading(pet, "Reading_Awaited", owner) or 0.0

    assert min(awaited(7), awaited(19)) > 0.2 and max(awaited(12), awaited(2)) < 0.05
    # As they come it is glad of them at first, and once they have been there nobody waits any more.
    now = app.now + 1
    app.ask({"comes": owner, "location": {"inPlace": app.life.world.ids("Place")[0]}}, now)
    app.life.advance(now + 5 * MINUTE)
    assert looks(app).reading(pet, "Reading_Awaited", owner) == 0.0


# ---- 7 and 8. Delight, and strength ----


def test_delight_passes_within_minutes() -> None:
    app = begun()
    pet = app.pets()[0]
    app.life.advance(HOUR)
    set_levels(app, pet, Delight=1.0)
    app.life.advance(app.now + 40 * MINUTE)
    assert app.t["StateLevels"][pet]["State_Delight"] < 0.35


@pytest.mark.parametrize("state", ["Hunger", "Injury", "Infection", "Nausea"])
def test_whoever_is_weak_does_less(state: str) -> None:
    """Of what takes strength it wants less, and it lasts for a shorter time."""
    drawn = {}
    for level in (0.0, 1.0):
        app = begun()
        pet = app.pets()[0]
        app.life.advance(2 * HOUR)
        for _ in range(12):
            set_levels(app, pet, **{"Energy": 0.05 if state == "Hunger" and level else 0.8, "Tiredness": 0.1, "Warmth": 0.6, state: level})
            app.life.advance(app.now + 30 * MINUTE)
        look = looks(app)
        mind = Mind(handle_for(app.life, "System_Deciding", app.now), rules_of(), app.now, pet)
        hop, lie = (rules_of().book[f"Action_{name}"] for name in ("Hop", "LieAbout"))
        drawn[level] = mind.inclination(hop, {"doer": pet}) - mind.inclination(lie, {"doer": pet})
        drawn[level, "lasts"] = look.product(rules_of().factors(hop["durationScaledBy"]), pet)
    assert drawn[1.0] < drawn[0.0] - 0.5 and drawn[1.0, "lasts"] < 0.7 * drawn[0.0, "lasts"]


# ---- 9. Tricks ----


def asked(app: App, pet: int, owner: int, glad: bool) -> None:
    """A hand goes up, the pet tumbles because of it, and somebody is glad at once or isn't."""
    now = app.now + 1
    act(app, "RaiseHand", pet, owner, now)
    app.life.advance(now + 1)
    intent = {"action": "Action_Tumble", "participants": {"doer": pet, "other": owner}, "settleSecond": now + 1}
    app.t["CurrentIntent"][pet] = {**intent, "sign": "Action_RaiseHand", "signer": owner}
    app.life.advance(now + 3)
    if glad:
        act(app, "Praise", pet, owner, now + 4)
    app.life.advance(now + 10 * MINUTE)


@pytest.mark.parametrize("glad", [True, False], ids=["praised", "in vain"])
def test_an_answer_is_worth_what_comes_of_it(glad: bool) -> None:
    app = begun()
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    app.life.advance(HOUR)
    for _ in range(4):
        app.t["CurrentActivity"][pet] = None
        here = app.life.world.place_of(pet)
        app.t["Whereabouts"][owner] = {"inPlace": here}
        app.life.world.changed("Whereabouts", owner)
        asked(app, pet, owner, glad)
    dimension = rules_of().dimensions["Dimension_Praised"]
    expected = looks(app).expects_of_answer(pet, dimension, "Action_Tumble", "Action_RaiseHand", owner)
    assert expected > 0.3 if glad else expected < -0.3


# ---- 10. Nests ----


def test_one_nest_is_enough_at_a_place_and_none_is_for_ever() -> None:
    app, most, made = begun(6), 0, set()
    player = Player(app, "gentle", 6)

    def watch(life: Life) -> None:
        nonlocal most
        nests = Counter(life.world.place_of(nest) for nest in app.things(kind="ThingKind_Nest"))
        most = max([most, *nests.values()])
        made.update(app.things(kind="ThingKind_Nest"))

    app.life.watchers.append(watch)
    player.live(25)
    assert most == 1 and len(made) > len(app.things(kind="ThingKind_Nest")) > 0
