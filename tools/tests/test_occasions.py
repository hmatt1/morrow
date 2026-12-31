"""Birthdays and holidays: each comes on its day by local time and exactly once, whatever the clock does."""

from __future__ import annotations

import random
from collections import Counter
from collections.abc import Callable
from datetime import date, timedelta

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import reach
from morrow_ontology.model import Entry, load
from morrow_ontology.occasions import begins_at, latest, local_date, nth
from morrow_ontology.stories import outdated

DAY, HOUR = 86400, 3600
NEW_YEAR = 1767225600  # 2026-01-01, midnight in Greenwich
SAMOA, KIRITIMATI = -11 * HOUR, 14 * HOUR


def birthday(**fields: object) -> Callable[[Copy], object]:
    return lambda c: c.set("Happening_Birthday", **fields)


def told(change: Callable[[dict[str, dict]], object], file: str = "birthday") -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def on_another_day(told: dict[str, dict]) -> None:
    told["Story"]["must"][0].update(fromSecond=27 * DAY, bySecond=28 * DAY)


BROKEN: dict[str, Case] = {
    "a happening that never begins": Case(
        lambda c: c.set("Happening_Thunder", chancePerHour=None), "A happening begins by chance or on certain days"
    ),
    "a feast that also comes by chance": Case(
        lambda c: c.set("Happening_Midwinter", chancePerHour=0.1), "A happening begins by chance or on certain days"
    ),
    "a birthday everywhere at once": Case(birthday(reaches="World"), "A day that is about somebody comes where that one is"),
    "the thirtieth of February": Case(
        lambda c: c.set("Happening_Midwinter", comesOn={"onDate": "02-30"}), "comes on 02-30, but there is no such day in any year"
    ),
    "the thirteenth month": Case(lambda c: c.set("Happening_Midwinter", comesOn={"onDate": "13-01"}), "Happening_Midwinter.comesOn.onDate"),
    "a date in words": Case(
        lambda c: c.set("Happening_Midwinter", comesOn={"onDate": "21 December"}), "Happening_Midwinter.comesOn.onDate"
    ),
    "a birthday every zero months": Case(
        birthday(comesOn={"dayOf": "Hatched", "everyMonths": 0}), "Happening_Birthday.comesOn.everyMonths"
    ),
    "a feast for one alone": Case(
        lambda c: c.set("Happening_Midwinter", emits=[{"signal": "life:Signal_Festivity", "level": 1, "to": "Doer"}]),
        "Happening_Midwinter.emits[0] is to Doer",
    ),
    "a birthday with somebody else": Case(
        birthday(onlyWhen=[{"expects": "life:Dimension_Fun", "about": "Other", "atLeast": 0.1}]),
        "Happening_Birthday.onlyWhen[0] speaks of a Other, but nobody else has to do with such a day",
    ),
    "a gift for whoever isn't there": Case(
        lambda c: c.set("Happening_DayTheyMet", emits=[{"signal": "life:Signal_Festivity", "level": 1, "to": "Other"}]),
        "Happening_DayTheyMet.emits[0] is to Other",
    ),
    "mourning a caretaker, who never dies": Case(
        # Only being fed by somebody would ever teach it that, and no creature feeds another.
        lambda c: (
            c.set(
                "Happening_DayOfLoss", onlyWhen=[{"expects": "life:Dimension_Praised", "about": "Other", "firsthand": True, "atLeast": 0.2}]
            )
            or c.set("Dimension_Praised", credits="Answer")
        ),
        "Happening_DayOfLoss",
    ),
    # Stories
    "a feast in the middle of summer": Case(
        told(lambda t: t["Story"]["must"][0].update(fromSecond=180 * DAY, bySecond=190 * DAY), "midwinter"),
        "can never be so: Happening_Midwinter doesn't come between",
    ),
    "a feast that somebody gives": Case(
        told(lambda t: t["Story"]["must"][0].update(involving={"doer": "life:Pip"}), "midwinter"),
        "names a Doer, but Happening_Midwinter happens by itself",
    ),
    "one birthday that was held twice": Case(
        told(
            lambda t: t["ThisWorld"].update(
                held=[{"happening": "life:Happening_Birthday", "heldFor": "life:Pip", "heldNumber": n} for n in (0, 1)]
            )
        ),
        "ThisWorld.held has two records with the same happening and heldFor and heldWith",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


HONEST = {
    "a feast on a day most years lack": lambda c: (
        c.set("Happening_Midwinter", comesOn={"onDate": "02-29"}),
        (c.root / "ontology/samples/stories/midwinter.jsonld").unlink(),
    ),
    "a birthday that leaves something behind": birthday(
        makes=[{"madeKind": "life:ThingKind_Cheese", "goesTo": "Place", "at": "Start", "howMany": 1}]
    ),
    "a world that doesn't say when it was created": told(lambda t: t["ThisWorld"].pop("createdAt")),
    "a birthday that was held before the story": told(
        lambda t: t["ThisWorld"].update(held=[{"happening": "life:Happening_Birthday", "heldFor": "life:Pip", "heldNumber": 0}])
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


@pytest.mark.parametrize("change", [birthday(comesOn={"dayOf": "Hatched", "everyMonths": 12}), told(on_another_day)])
def test_how_often_a_birthday_comes_is_tuned_so_a_story_is_only_reported(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []
    lines = outdated(load(life.root))
    assert any("Happening_Birthday doesn't come between" in line and "comesOn.everyMonths" in line for line in lines), lines


def test_nobody_gets_credit_for_a_day_they_had_no_part_in() -> None:
    felt = [e for e in reach(real()).exposures if e.emitter in ("Happening_DayTheyMet", "Happening_DayOfLoss")]
    assert felt and not any("Other" in e.scene.who for e in felt)


# ---- Which days there are ----


def occasion(name: str, life: Copy | None = None, **comes_on: object) -> Entry:
    if life is not None:
        life.set(name, comesOn=comes_on)
        return load(life.root).entry(name)["comesOn"]
    return real().entry(name)["comesOn"]


def test_a_month_without_that_day_has_it_on_its_last() -> None:
    monthly = occasion("Happening_Birthday")
    born = date(2026, 1, 31)
    assert [nth(monthly, born, n) for n in range(1, 5)] == [date(2026, 2, 28), date(2026, 3, 31), date(2026, 4, 30), date(2026, 5, 31)]


def test_a_leap_day_is_the_last_of_february_in_other_years(life: Copy) -> None:
    leap = occasion("Happening_Midwinter", life, onDate="02-29")
    assert [nth(leap, date(2026, 1, 1), year) for year in (2027, 2028)] == [date(2027, 2, 28), date(2028, 2, 29)]


def test_the_latest_is_never_after_today_and_the_next_one_is() -> None:
    chance = random.Random(2)
    for name in ("Happening_Birthday", "Happening_DayTheyMet", "Happening_Midwinter"):
        comes_on = occasion(name)
        for _ in range(400):
            first = date(2026, 1, 1) + timedelta(days=chance.randint(0, 500))
            today = first + timedelta(days=chance.randint(0, 900))
            number = latest(comes_on, first, today)
            assert number == 0 or first <= nth(comes_on, first, number) <= today
            following = (
                number + 1 if number else (today.year if name == "Happening_Midwinter" and nth(comes_on, first, today.year) > today else 1)
            )
            if name != "Happening_Midwinter" or number:
                assert nth(comes_on, first, following) > today


# ---- Exactly once, whatever the clock does, as docs/SIMULATION.md has it ----


class World:
    """One world that is lived hour by hour. With `forgetful` it keeps no number, and only looks whether it is that day."""

    def __init__(self, comes_on: Entry, offset: int, forgetful: bool = False) -> None:
        self.comes_on, self.offset, self.forgetful = comes_on, offset, forgetful
        self.first = local_date(NEW_YEAR, 0, offset)
        self.held_number: int | None = None
        self.held: Counter[int] = Counter()
        self.last_day: date | None = None

    def boundary(self, second: int) -> None:
        today = local_date(NEW_YEAR, second, self.offset)
        number = latest(self.comes_on, self.first, today)
        day = nth(self.comes_on, self.first, number) if number else None
        if self.forgetful:
            if day == today and self.last_day != today:
                self.held[number] += 1
            self.last_day = today
            return
        if self.held_number is None:
            self.held_number = number if day is None or day < today else number - 1
        if number > self.held_number:
            if (today - day).days <= 1:
                self.held[number] += 1
            self.held_number = number


def lived(chance: random.Random, name: str, forgetful: bool = False) -> tuple[World, set[int]]:
    """About a year and a half, in which the player goes round the world again and again."""
    world = World(occasion(name), chance.randint(-11, 14) * HOUR, forgetful)
    for hour in range(24 * 550):
        if chance.random() < 0.02:
            world.offset = chance.choice([SAMOA, KIRITIMATI, *(HOUR * h for h in range(-11, 15))])
        world.boundary(hour * HOUR)
    end = local_date(NEW_YEAR, 24 * 550 * HOUR, 0) - timedelta(days=3)
    due = latest(world.comes_on, world.first, end)
    since = 2026 if name == "Happening_Midwinter" else 1
    return world, set(range(since, due + 1))


@pytest.mark.parametrize("name", ["Happening_Birthday", "Happening_Midwinter"])
def test_each_comes_once_and_only_once_wherever_its_player_goes(name: str) -> None:
    chance = random.Random(21)
    for _ in range(12):
        world, due = lived(chance, name)
        assert due and all(world.held[number] == 1 for number in due), (due, world.held)
        assert max(world.held.values()) == 1


def test_looking_only_at_what_day_it_is_would_not_do() -> None:
    chance = random.Random(21)
    counted = Counter(
        times for _ in range(6) for world, due in [lived(chance, "Happening_Birthday", True)] for times in map(world.held.get, due)
    )
    assert any(times and times > 1 for times in counted), "some would come twice"


def test_the_story_of_midwinter_has_no_twenty_first() -> None:
    flight = 354 * DAY + 10 * HOUR + 1800
    for forgetful in (True, False):
        world = World(occasion("Happening_Midwinter"), SAMOA, forgetful)
        world.boundary(flight - HOUR)
        world.offset = KIRITIMATI
        world.boundary(flight)
        world.boundary(flight + 2 * DAY)
        assert world.held[2026] == (0 if forgetful else 1), "who only looks what day it is never sees one that isn't there"
    assert local_date(NEW_YEAR, flight - 1, SAMOA) == date(2026, 12, 20) and local_date(NEW_YEAR, flight, KIRITIMATI) == date(2026, 12, 22)
    assert begins_at(NEW_YEAR, date(2026, 2, 1), 0) == 31 * DAY
