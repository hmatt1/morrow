"""Being called: who comes from the start, what is learned of whoever calls, that it wears off, and that nobody is hurt by it."""

from __future__ import annotations

import math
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


# ---- From the call to the arrival ----


def coming(there: Home, pip: Pet) -> list[str]:
    """To whom it could come now."""
    return [people["Other"] for action, people, _ in there.can(pip) if action.name == COME]


def calls(there: Home, who: str = "Owner", seconds: float = 3, pet: str = "Pip") -> None:
    there.begin(real().entry(CALL), {"Doer": who, "Other": pet}, seconds)


def apart(caller: str, pet: str) -> tuple[Home, Pet]:
    """Somebody in one place of the wild and a pet in another."""
    pip = somebody(0.8)
    there = pip.room
    assert isinstance(there, Home)
    there.there, there.stands, pip.place = True, f"PlaceKind_{caller}", f"PlaceKind_{pet}"
    return there, pip


@pytest.mark.parametrize(("caller", "pet"), [("Clearing", "Thicket"), ("Thicket", "Clearing"), ("Tarn", "Den"), ("Clearing", "Clearing")])
def test_it_comes_to_whoever_calls_from_wherever_it_is(caller: str, pet: str) -> None:
    """From the call to the arrival. The caller stays where they are, the call is long over when it gets there, and it comes all the same.
    What it gets then counts for its having come."""
    there, pip = apart(caller, pet)
    assert coming(there, pip) == [], "nobody has called"
    calls(there)
    assert (there.stands, pip.place) == (f"PlaceKind_{caller}", f"PlaceKind_{pet}"), "nobody is fetched by a call"
    there.step(1)
    assert pip.level("Signal_BeingCalled") == 1 and coming(there, pip) == ["Owner"]
    there.step(2)
    there.end()
    way = there.takes(pip.place, there.stands)
    assert (way == 0) == (caller == pet) and way < math.inf
    there.step(max(way, 1))
    assert pip.level("Signal_BeingCalled") == 0
    come, people = real().entry(COME), {"Doer": "Pip", "Other": "Owner"}
    assert pip.passes(come["onlyWhen"], Felt("", 0, people, COME)), "what is asked as it starts must still be so as it arrives"
    there.begin(come, people, 10)
    there.answer(pip, come, "Owner", (CALL, "Owner"), 10)
    assert pip.place == there.stands == f"PlaceKind_{caller}"
    there.step(10)
    there.end()
    there.act("Cuddle", 1, "Pip", "Owner")
    assert pip.expects_of_answer("Dimension_Praised", COME, (CALL, "Owner")) > 0


def test_it_comes_only_when_it_is_called_itself_and_not_long_after() -> None:
    there, pip = apart("Clearing", "Thicket")
    moss = there.join("Moss", 20, "PlaceKind_Clearing")
    calls(there, "Vet")
    there.step(3)
    there.end()
    assert coming(there, pip) == ["Vet"] and coming(there, moss) == [], "it is called by its name"
    there.step(real().entry(CALL)["answeredWithinSeconds"] - 3)
    assert coming(there, pip) == ["Vet"]
    there.step(1)
    assert coming(there, pip) == []
    calls(there, "Vet")
    there.end()
    there.begin(real().entry("Action_RaiseHand"), {"Doer": "Owner", "Other": "Pip"}, 1)
    assert coming(there, pip) == [], "and what was asked of it last is something else"


def test_a_call_gets_nowhere_that_no_way_leads_to() -> None:
    """While the sea covers the bar nobody is heard across it. Then whoever calls is put where it is, as for anything else."""
    there = Home(real(), now=0.0, home="HomeKind_Tide", caretakers={"Owner"})
    there.join("Pip", 20, "PlaceKind_SeaArch")
    there.there = True
    heard = {}
    for hour in range(13):
        there.now, there.stands = hour * HOUR, "PlaceKind_TidalFlats"
        across = "PlaceKind_TidalFlats" in there.in_reach("PlaceKind_SeaArch")
        calls(there)
        heard[across] = there.stands
        there.now += MINUTE
        there.end()
    assert heard == {True: "PlaceKind_TidalFlats", False: "PlaceKind_SeaArch"}


def never_answered(c: Copy) -> None:
    (c.root / "ontology/samples/stories/called.jsonld").unlink()
    c.remove(COME, "Reading_KnowsItsOwn")
    c.set("Action_TurnItsHead", answers=None, fromAfar=None)
    c.set(CALL, answeredWithinSeconds=None)


BROKEN = {
    "coming to what is no sign": Case(
        lambda c: c.set(CALL, answeredWithinSeconds=None),
        "Action_ComeWhenCalled can never be done: it answers Action_Call, which nobody takes for a sign",
    ),
    "coming to what nobody gives a creature": Case(
        lambda c: c.set(COME, answers="life:Action_ChaseOff"), "Action_ComeWhenCalled can never be done: it answers Action_ChaseOff"
    ),
    "an answer with nobody": Case(
        lambda c: c.set(COME, involves=None, otherIs=None, moves=None, appeal=None),
        "Only a Creature answers a sign, and with whoever gave it",
    ),
    "a hug from afar": Case(lambda c: c.set("Action_Cuddle", fromAfar=True), "What works fromAfar is heard and not done by hand"),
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
