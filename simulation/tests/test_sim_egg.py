"""The egg in the grass: who finds one and where, how far along it is, that it waits for somebody, and another once nobody lives there."""

from __future__ import annotations

import json
from collections import Counter
from typing import Any

import pytest

from simulation.numbers import DAY, HOUR, MINUTE, drawn
from simulation.players import App, Player, habits
from simulation.rules import Look, day_of, seconds_in
from simulation.stepper import Life, rules_of
from simulation.stories import handle_for, tell
from simulation.world import WORLD

JUNE = day_of("2026-06-10") * DAY + 8 * HOUR
START = {**habits()["start"], "createdAt": JUNE}


def found(seed: int = 3, debug: bool = False) -> App:
    return App.find(rules_of(), seed, START, debug=debug)


def tap(app: App, times: int, at_once: int = 1) -> None:
    """Every two seconds. at_once: so many taps within one second."""
    (egg,), owner = app.pets(), app.life.world.ids("Caretaker")[0]
    for _ in range(times):
        app.ask({"action": "Action_TapEgg", "participants": {"doer": owner, "other": egg}, "howWell": at_once / 12}, app.now + 1)
        app.life.advance(app.now + 3)


def home_of(app: App, who: int) -> dict[str, Any]:
    return rules_of().book[app.t["HomeKind"][app.t["PartOfHome"][app.life.world.place_of(who)]]]


def country(seed: int, second: int) -> str:
    """Which one it is for somebody who finds an egg then, as section 11 says it is drawn."""
    kinds = [kind["@name"] for kind in rules_of().book.all("HomeKindDefinition") if kind["eggLiesIn"]]
    return kinds[int(drawn(seed, "System_Receiving", second, WORLD, "country") * len(kinds))]


# ---- Where it lies, and for whom ----


def test_it_lies_in_any_of_ten_countries_where_that_says() -> None:
    drawn = Counter()
    for seed in range(60):
        app = found(seed)
        (egg,) = app.pets()
        kind = home_of(app, egg)
        assert app.t["PlaceKind"][app.life.world.place_of(egg)] == kind["eggLiesIn"]
        drawn[kind["@name"]] += 1
    assert len(drawn) == 10 and max(drawn.values()) < 18


def test_the_home_comes_first_and_then_the_egg() -> None:
    app = found()
    (egg,), places = app.pets(), app.life.world.ids("Place")
    assert app.life.world.ids("Home") == [1] and places == list(range(2, 2 + len(places))) and egg == places[-1] + 1
    kinds = [app.t["PlaceKind"][place] for place in places]
    assert kinds == sorted(kinds)


def test_whoever_has_somebody_finds_nothing_and_an_egg_is_somebody() -> None:
    app = found()
    for taps in (0, 12):
        tap(app, taps)
        before = list(app.life.world.classes)
        app.ask({"founds": "Species_Morrow"}, app.now + 1)
        app.life.advance(app.now + 2)
        assert list(app.life.world.classes) == before
    assert not app.is_egg(app.pets()[0])


def test_another_lies_there_once_the_last_one_has_gone_and_a_home_stays_the_same_one() -> None:
    """Whichever country it is this time. If it is one they have a home in already, it lies in that."""
    again_there = [seed for seed in range(200) if country(seed, 0) == country(seed, HOUR)]
    for seed in (*again_there[:3], *[seed for seed in range(8) if seed not in again_there][:3]):
        app = found(seed)
        (first,) = app.pets()
        home, things = home_of(app, first), app.life.world.ids("Home")
        app.t["Death"][first] = {"second": app.now, "localDay": "2026-06-10", "ofOldAge": True}
        app.life.world.changed("Death", first)
        app.ask({"founds": "Species_Morrow"}, HOUR)
        app.life.advance(HOUR + 2)
        (second,) = app.pets()
        again = home_of(app, second)
        assert second != first and app.is_egg(second)
        assert len(app.life.world.ids("Home")) == (1 if again is home else 2) and things[0] in app.life.world.ids("Home")
        assert (again is home) == (seed in again_there) and again["@name"] == country(seed, HOUR)


def test_who_is_no_pet_does_not_count_and_a_full_home_turns_it_away() -> None:
    """What `app/Life/FINDINGS.md` A2 was about: whoever isn't let in leaves nothing behind, and their number is given to nobody else."""
    full, other = (next(seed for seed in range(200) if (country(seed, 2) == "HomeKind_Wind") == full) for full in (True, False))
    for seed in (full, other):
        app = App.begin(rules_of(), seed, START, 8)
        for one in app.pets():
            app.t["Pethood"][one] = False
        last = max(app.life.world.classes)
        app.ask({"founds": "Species_Morrow"}, 2)
        app.life.advance(4)
        eggs = [one for one in app.pets() if app.is_egg(one)]
        assert bool(eggs) == (seed == other)
        if eggs:
            continue
        assert max(app.life.world.classes) == last and app.life.world.serial() > last + 1
        app.life.advance(app.now + 10 * MINUTE)
        assert len(json.loads(app.life.world.text())["entities"]) == len(app.life.world.classes)


# ---- How far along it is ----


def test_it_is_as_far_along_as_after_a_day_by_itself() -> None:
    app, rules = found(), rules_of()
    (egg,) = app.pets()
    lain = seconds_in(rules.book["Species_Morrow"]["foundAtDay"])
    assert app.t["Beginning"][egg] == -lain
    assert app.t["StateLevels"][egg]["State_Incubation"] == 0, "its shell is whole"
    assert set(app.t["StateLevels"][egg]) == {
        s["@name"] for s in rules.book.all("StateDefinition") if s["describes"] == "Creature" and s["during"] in ("Egg", "Both")
    }
    moved = 0
    for part in app.t["Body"][egg].values():
        for channel, level in part["measures"].items():
            window = rules.book[rules.book[channel]["developsDuring"]]
            if window["countsFrom"] == "Hatching":
                assert level <= rules.book[channel]["startingLevel"] + 1e-12 or part["block"], channel
            else:
                moved += level != rules.book[channel]["startingLevel"]
    assert moved, "what develops in the egg has begun to"


def test_what_closed_before_it_was_found_closes_as_it_is_found(monkeypatch: pytest.MonkeyPatch) -> None:
    """In the samples nothing does. So here it has lain there for three days, and the two of the egg are over."""
    from simulation.rules import Rules

    book = rules_of().book
    monkeypatch.setitem(book.entries["Species_Morrow"], "foundAtDay", 3.0)
    rules = Rules(book)
    app = App.find(rules, 3, START)
    app.life.advance(2 * MINUTE)
    (egg,) = app.pets()
    early = {q["@name"] for q in book.all("GrowthChannelDefinition") if q["developsDuring"] == "Window_InTheEgg"}
    settled = {key[3] for key in app.t["CommittedBody"][egg]["committedMeasures"]}
    assert early & {c for part in app.t["Body"][egg].values() for c in part["measures"]} == settled


# ---- It waits for somebody ----


def test_it_waits_for_as_long_as_it_has_to_and_nothing_comes_to_it() -> None:
    app = found()
    (egg,) = app.pets()
    Player(app, "nobody", 3).live(6)
    assert app.pets() == [egg] and app.is_egg(egg) and app.t["Ailments"][egg] == {}
    assert app.t["StateLevels"][egg]["State_Incubation"] == 0
    tap(app, 12)
    assert not app.is_egg(egg)


def test_twelve_taps_open_it_however_quick_and_what_is_cracked_stays_cracked() -> None:
    for at_once, times in ((1, 12), (3, 4), (5, 3), (12, 1)):
        app = found()
        (egg,) = app.pets()
        tap(app, times - 1, at_once)
        app.life.advance(app.now + DAY)
        assert app.is_egg(egg) and app.t["StateLevels"][egg]["State_Incubation"] == pytest.approx((times - 1) * at_once / 12, abs=1e-9)
        tap(app, 1, at_once)
        levels = app.t["StateLevels"][egg]
        assert not app.is_egg(egg) and "State_Incubation" not in levels and "State_Energy" in levels


def test_it_is_open_two_seconds_after_the_last_tap() -> None:
    app = found()
    (egg,), owner = app.pets(), app.life.world.ids("Caretaker")[0]
    now = app.now + 1
    app.ask({"action": "Action_TapEgg", "participants": {"doer": owner, "other": egg}, "howWell": 1}, now)
    app.life.advance(now + 2)
    assert app.t["Hatching"][egg]["hatchedSecond"] == now + 1


def test_one_that_is_held_can_be_tapped_and_holding_alone_opens_none() -> None:
    app = found()
    (egg,), owner = app.pets(), app.life.world.ids("Caretaker")[0]
    app.ask({"action": "Action_WarmEgg", "participants": {"doer": owner, "other": egg}}, app.now + 1)
    app.life.advance(app.now + 10 * MINUTE)
    assert app.is_egg(egg) and app.t["CurrentActivity"][owner]["action"] == "Action_WarmEgg"
    tap(app, 12)
    assert not app.is_egg(egg)


def test_a_warm_stove_is_nobody() -> None:
    app = found()
    (egg,) = app.pets()
    place = app.life.world.place_of(egg)
    app.ask({"addsThing": "ThingKind_Stove", "location": {"inPlace": place}}, app.now + 1)
    app.life.advance(3 * DAY)
    assert app.is_egg(egg)


# ---- As any other life ----


def test_its_life_is_the_same_saved_guarded_and_lived_in_one_go() -> None:
    texts = []
    for how in ("at once", "saved", "guarded"):
        app = found(5, debug=how == "guarded")
        owner, (egg,) = app.life.world.ids("Caretaker")[0], app.pets()
        for tap_ in range(12):
            app.ask({"action": "Action_TapEgg", "participants": {"doer": owner, "other": egg}}, 2 * HOUR + 10 * tap_)
        life = app.life
        for at in (HOUR, 2 * HOUR + 90, 2 * HOUR + 400, 5 * HOUR):
            life.advance(at)
            if how == "saved":
                life = Life.go_on(json.loads(life.world.text()), rules_of())
        texts.append(life.world.text())
    assert texts[0] == texts[1] == texts[2]


def test_the_story_of_it_comes_about() -> None:
    came = [tell("egg-in-the-grass", seed) for seed in range(1, 5)]
    assert all(one[claim] for one in came for claim in one if claim.startswith("never"))
    assert any(one[claim] for one in came for claim in one if claim.startswith("must"))


def test_an_egg_expects_nothing_and_wants_nothing() -> None:
    app = found()
    (egg,) = app.pets()
    app.life.advance(6 * HOUR)
    assert app.t["CurrentActivity"][egg] is None and app.t["CurrentIntent"][egg] is None
    look = Look(rules_of(), handle_for(app.life, "System_Resolving", app.now), app.now)
    assert look.phase(egg) == "Egg"


def test_the_diary_begins_with_the_egg_and_says_nothing_an_egg_does_not_do() -> None:
    from simulation.diary import Diary, texts

    app = found()
    (egg,) = app.pets()
    diary = Diary(app.life, egg)
    Player(app, "nobody", 3).live(4)
    for number, (_, lines) in enumerate(diary.days[:3]):
        assert len(lines) == 1, lines
        assert number == 0 or lines[0] in texts()["egg"]["waits"]


def test_somebody_who_lost_one_finds_another_some_days_later_and_opens_it() -> None:
    from simulation.golden import begun

    app = begun("goodbye-and-another-egg")
    (fern,) = app.pets()
    Player(app, "gentle", 2, again=True).live(6)
    died = app.t["Death"][fern]
    (next_one,) = app.pets()
    assert died["ofOldAge"] and not app.is_egg(next_one)
    assert app.t["Hatching"][next_one]["hatchedSecond"] - died["second"] > 2 * DAY
