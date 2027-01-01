"""Being called: who comes from the start, what is learned of whoever calls, that it wears off, and that nobody is hurt by it."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from conftest import Case, Copy, real
from lives import Home
from living import DAY, HOUR, MINUTE, Felt, Pet, Room
from morrow_ontology.causality import reach

COME, CALL = "Action_ComeWhenCalled", "Action_Call"
type Follows = Callable[[Room, str], object]


def called(pip: Pet, who: str = "Owner") -> dict[str, float]:
    """How much draws it to each thing it can do about being called, before any chance."""
    there = pip.room
    assert isinstance(there, Home)
    there.given = {pip.name: [Felt("Signal_BeingCalled", 1, {"Doer": who, "Other": pip.name}, CALL)]}
    draws = {}
    for name in (COME, "Action_TurnItsHead"):
        action, people = real().entry(name), {"Doer": pip.name, "Other": who}
        assert pip.passes(action["onlyWhen"], Felt("", 0, people, name))
        as_answer = max(0.0, pip.expects_of_answer("Dimension_Praised", name, (CALL, who)))
        draws[name] = sum(one["weight"] * pip.scaled(one["scaledBy"], Felt("", 0, people, name)) for one in action["appeal"])
        draws[name] += pip.scaled(real().entry("Drive_Praise")["scaledBy"]) * as_answer
    there.given = {}
    return draws


def somebody(trust: float = 0.5, **levels: float) -> Pet:
    there = Home(real(), now=10 * HOUR, home="HomeKind_Wind", new_year=195, caretakers={"Owner", "Stranger", "Vet"})
    pip = there.join("Pip", 20, "PlaceKind_Clearing")
    pip.levels |= {"Trait_Trustfulness": trust, "State_Tiredness": 0.1, **{f"State_{name}": level for name, level in levels.items()}}
    return pip


def test_whoever_trusts_comes_from_the_start_and_whoever_does_not_looks_up() -> None:
    trusting, shy = called(somebody(0.8)), called(somebody(0.15))
    assert trusting[COME] > trusting["Action_TurnItsHead"] > 0
    assert shy["Action_TurnItsHead"] > shy[COME] > 0, "it may come all the same"


def test_it_depends_on_its_mood() -> None:
    fresh = called(somebody(0.8))[COME]
    assert called(somebody(0.8, Tiredness=0.9))[COME] < fresh / 2 and called(somebody(0.8, Sulking=0.8))[COME] < fresh / 2
    assert real().entry("Action_Sleep")["dullsNoticing"] > 0, "and whoever sleeps hears nothing"


def after_weeks(**what_follows: Follows) -> Pet:
    """Two weeks in which each of these people calls Pip once a day, it comes, and then this happens."""
    room = Home(real(), now=7 * HOUR, home="HomeKind_Wind", new_year=195, caretakers={"Owner", "Stranger", "Vet"})
    pip = room.join("Pip", 20, "PlaceKind_Clearing")
    for _ in range(14):
        began = room.now
        for number, (who, follows) in enumerate(what_follows.items()):
            Room.rest(room, began + (1 + 4 * number) * HOUR)
            room.do("Call", who, 2, other="Pip")
            room.do("ComeWhenCalled", "Pip", 10, other=who, sign=(CALL, who))
            follows(room, who)
            room.do("SpoonFeed", "Owner", MINUTE, other="Pip")
        Room.rest(room, began + 15 * HOUR)
        Room.rest(room, began + DAY, asleep=("Pip",))
    pip.levels["State_Tiredness"] = 0.1
    return pip


def held(room: Room, who: str) -> None:
    room.do("Cuddle", who, 2 * MINUTE, other="Pip")


def nothing(room: Room, who: str) -> None:
    room.rest(room.now + 4 * MINUTE)


def medicine(room: Room, who: str) -> None:
    room.do("GiveMedicine", who, MINUTE, other="Pip")


def test_what_comes_of_it_is_learned_person_by_person() -> None:
    """Whoever is called and held comes sooner, and whoever is called for nothing or for medicine later. Nobody wrote that down."""
    pip = after_weeks(Owner=held, Stranger=nothing, Vet=medicine)
    owner, stranger, vet = (called(pip, who)[COME] for who in ("Owner", "Stranger", "Vet"))
    assert owner > stranger and owner > vet
    answers = {who: pip.expects_of_answer("Dimension_Praised", COME, (CALL, who)) for who in ("Owner", "Stranger", "Vet")}
    assert answers["Owner"] > 0.1 > answers["Stranger"] and answers["Owner"] > answers["Vet"]
    for worse in (nothing, medicine):
        alone = after_weeks(Stranger=worse)
        assert alone.expects_of_answer("Dimension_Praised", COME, (CALL, "Stranger")) < 0 and alone.expects("Dimension_Fun", "Stranger") < 0


def test_it_wears_off_and_comes_back() -> None:
    pip = somebody(0.8)
    fresh = called(pip)[COME]
    for _ in range(6):
        pip.room.do("Call", "Owner", 2, other="Pip")
    Room.rest(pip.room, pip.room.now + 2 * MINUTE)
    assert called(pip)[COME] < fresh / 5
    Room.rest(pip.room, pip.room.now + 5 * HOUR)
    pip.levels["State_Tiredness"] = 0.1
    assert called(pip)[COME] > fresh * 0.8


def test_calling_all_day_hurts_nobody_and_gets_nobody_anywhere() -> None:
    """Every half a minute for twelve hours. That costs a little of the fun there is in somebody, and no more than that."""
    found = {}
    for calls in (False, True):
        pip = somebody(0.5)
        room, until = pip.room, pip.room.now + 12 * HOUR
        for _ in range(5):
            room.do("Cuddle", "Owner", MINUTE, other="Pip")
        while room.now < until:
            if calls:
                room.do("Call", "Owner", 2, other="Pip")
            Room.rest(room, room.now + 28)
        found[calls] = pip
    left, spammed = found[False], found[True]
    assert spammed.fell_ill == left.fell_ill == []
    for name in ("State_Energy", "State_Company", "State_Stress", "State_Warmth", "State_Tiredness", "Trait_Trustfulness"):
        assert spammed.levels[name] == pytest.approx(left.levels[name], abs=0.01), name
    assert spammed.expects("Dimension_Comforting", "Owner") == pytest.approx(left.expects("Dimension_Comforting", "Owner"), abs=0.01)
    assert -0.5 < spammed.expects("Dimension_Fun", "Owner") <= left.expects("Dimension_Fun", "Owner")


def test_being_called_is_being_with_nobody() -> None:
    o, can = real(), reach(real())
    given = {e["signal"] for e in o.entry(CALL)["emits"]}
    assert not any(o.entry(signal)["makesUpForHours"] for signal in given) and can.done[COME]
    assert not any(e.signal in given for e in can.exposures if e.emitter != CALL), "only being called is that"


def never_answered(c: Copy) -> None:
    (c.root / "ontology/samples/stories/called.jsonld").unlink()
    c.set(CALL, answeredWithinSeconds=None)


BROKEN = {
    "a word for nothing": Case(
        lambda c: c.set("HomeKind_Wind", callsUp=None), "HomeKind_Wind: What can be called up in a home and the word"
    ),
    "something without a word": Case(lambda c: c.set("HomeKind_Wind", callsUpWord=None), "HomeKind_Wind: What can be called up in a home"),
    "a word of several": Case(lambda c: c.set("HomeKind_Wind", callsUpWord="the wind"), "HomeKind_Wind.callsUpWord"),
    "something only a creature does": Case(
        lambda c: c.set("HomeKind_Wind", callsUp="life:Action_Hop"),
        "HomeKind_Wind.callsUp is Action_Hop, but that is nothing a player does",
    ),
    "a word for what is elsewhere": Case(
        lambda c: c.set("HomeKind_Wind", callsUp="life:Action_CallAWave"),
        "HomeKind_Wind.callsUp is Action_CallAWave, but that can be done in none of its places",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


HONEST = {
    "a country without a word": lambda c: c.set("HomeKind_Wind", callsUp=None, callsUpWord=None),
    "a call that is no sign": never_answered,
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


def test_every_country_has_its_word() -> None:
    homes = {home.name: home["callsUpWord"] for home in real().all("HomeKindDefinition")}
    assert homes.pop("HomeKind_Cottage") is None and all(homes.values()) and len(homes) == 10
