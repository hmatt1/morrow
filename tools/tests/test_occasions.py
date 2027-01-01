"""Birthdays and holidays: each comes on its day by local time and exactly once, whatever the clock does."""

from __future__ import annotations

import random
from collections.abc import Callable
from dataclasses import dataclass, field
from datetime import date, timedelta
from pathlib import Path

import pytest
from conftest import ROOT, Case, Copy, real
from morrow_ontology.causality import reach
from morrow_ontology.model import Entry, load
from morrow_ontology.occasions import begins_at, due, latest, local_date, nth
from morrow_ontology.stories import outdated
from morrow_ontology.structure import held_in

DAY, HOUR = 86400, 3600
NEW_YEAR = 1767225600  # 2026-01-01, midnight in Greenwich
SAMOA, KIRITIMATI = -11 * HOUR, 14 * HOUR


def birthday(**fields: object) -> Callable[[Copy], object]:
    return lambda c: c.set("Happening_Birthday", **fields)


def told(change: Callable[[dict[str, dict]], object], file: str = "birthday") -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


MIDWINTER = "life:Happening_Midwinter"


def held(*records: dict) -> Callable[[Copy], object]:
    """What the world of the birthday has on its calendar as the story begins."""
    return told(lambda t: t["ThisWorld"].update(held=[{"happening": "life:Happening_Birthday", **record} for record in records]))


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
        held({"heldFor": "life:Pip", "heldDay": "2026-01-01"}, {"heldFor": "life:Pip", "heldDay": "2026-01-26"}),
        "ThisWorld.held has two records with the same happening and heldIn and heldFor and heldWith",
    ),
    "a birthday that was held on no day": Case(held({"heldFor": "life:Pip", "heldDay": "2026-13-01"}), "ThisWorld.held[0].heldDay"),
    "a birthday that was held on the thirtieth of February": Case(
        held({"heldFor": "life:Pip", "heldDay": "2026-02-30"}), "ThisWorld.held[0].heldDay is 2026-02-30, but there is no such day"
    ),
    "a birthday that is kept for a room": Case(
        held({"heldFor": "life:Pip", "heldIn": "life:Clearing", "heldDay": "2026-01-01"}),
        "says in heldIn which place it came to, but it is for all places at once",
    ),
    "a feast of one place that was held somewhere": Case(
        lambda c: (c.set("Happening_Midwinter", reaches="Place"), held({"happening": MIDWINTER, "heldDay": "2025-12-21"})(c)),
        "doesn't say where: a day that comes to every place by itself is kept for each of them",
    ),
    "thunder on the calendar": Case(
        held({"happening": "life:Happening_Thunder", "heldDay": "2026-01-01"}), "is about Happening_Thunder, which comes on no certain day"
    ),
    "a pet that hatched on a day there wasn't": Case(
        told(lambda t: t["Pip"].update(localDay="2026-01-04")),
        "Pip.localDay is 2026-01-04, but it was 2025-12-31 or 2026-01-01 then, wherever its player is",
    ),
    "a hatching on a day in words": Case(
        told(lambda t: t["Pip"].update(localDay="New Year")), "Pip.localDay is New Year, but there is no such day"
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
    "a birthday that was held before the story": held({"heldFor": "life:Pip", "heldDay": "2026-01-01"}),
    "a feast that comes to every place by itself": lambda c: (
        c.set("Happening_Midwinter", reaches="Place"),
        held({"happening": MIDWINTER, "heldIn": "life:Clearing", "heldDay": "2025-12-21"})(c),
    ),
    "a pet that hatched where it was already tomorrow": told(lambda t: t["Pip"].update(localDay="2025-12-31")),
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
            day = latest(comes_on, first, today)
            numbers = range(first.year, today.year + 2) if name == "Happening_Midwinter" else range(1, 40)
            days = [one for number in numbers if first <= (one := nth(comes_on, first, number)) <= today]
            assert day == max(days, default=None)


def test_the_day_itself_is_no_birthday_yet() -> None:
    """It is counted from the first, and the day somebody hatched, met or lost somebody is none."""
    born = date(2026, 3, 1)
    for name in ("Happening_Birthday", "Happening_DayTheyMet", "Happening_DayOfLoss"):
        assert latest(occasion(name), born, born) is None and due(occasion(name), born, born, None)[0] is False
    assert latest(occasion("Happening_Midwinter"), date(2026, 12, 21), date(2026, 12, 21)) == date(2026, 12, 21), "a feast is"


# ---- Exactly once, whatever the clock does, as docs/SIMULATION.md has it ----


@dataclass
class World:
    """One world that is lived hour by hour, in which something comes round. What tells one occasion from another on its calendar is read
    from the ontology. With `recounts` it works out anew on which day all began by where its player is now, as if that weren't saved."""

    comes_on: Entry
    offset: int
    began: int = 0
    everywhere: bool = True
    places: list[str] = field(default_factory=lambda: ["Room"])
    recounts: bool = False
    calendar: dict[tuple, date] = field(default_factory=dict)
    came: list[tuple[str, date]] = field(default_factory=list)

    def __post_init__(self) -> None:
        self.first = local_date(NEW_YEAR, self.began, self.offset)

    def boundary(self, second: int) -> None:
        today = local_date(NEW_YEAR, second, self.offset)
        first = local_date(NEW_YEAR, self.began, self.offset) if self.recounts else self.first
        identity = real().classes["Calendar"].fields["held"].identified_by
        for place in self.places[:1] if self.everywhere else self.places:
            says = {"happening": "this one", "heldIn": None if self.everywhere else place}
            key = tuple(says.get(name) for name in identity)
            begins, held_day = due(self.comes_on, first, today, self.calendar.get(key))
            self.calendar[key] = held_day
            if begins:
                self.came.append((place, today))


def travel(chance: random.Random, world: World) -> None:
    if chance.random() < 0.02:
        world.offset = chance.choice([SAMOA, KIRITIMATI, *(HOUR * h for h in range(-11, 15))])


@pytest.mark.parametrize("name", ["Happening_Birthday", "Happening_Midwinter"])
def test_each_comes_once_and_only_once_wherever_its_player_goes(name: str) -> None:
    """About a year and a half, in which the player goes round the world again and again."""
    chance = random.Random(21)
    for _ in range(12):
        world = World(occasion(name), chance.randint(-11, 14) * HOUR, began=chance.randint(0, 90 * DAY))
        for hour in range(world.began // HOUR, 24 * 550):
            travel(chance, world)
            world.boundary(hour * HOUR)
        end = local_date(NEW_YEAR, 24 * 550 * HOUR, 0) - timedelta(days=3)
        numbers = (2026, 2027) if name == "Happening_Midwinter" else range(1, 40)
        wanted = [day for number in numbers if world.first <= (day := nth(world.comes_on, world.first, number)) <= end]
        came = [day for _, day in world.came if day <= end + timedelta(days=1)]
        assert len(came) == len(wanted) > 0
        assert all(timedelta(0) <= day - due_on <= timedelta(days=1) for day, due_on in zip(came, wanted)), "on its day, or the one after"


def test_flying_west_passes_over_no_birthday() -> None:
    """Pip hatched half an hour into the first of March. Seen from where its player goes at the end of the month that was February."""
    for recounts in (False, True):
        world = World(occasion("Happening_Birthday"), 0, began=59 * DAY + 1800, recounts=recounts)
        assert local_date(NEW_YEAR, world.began, 0) == date(2026, 3, 1)
        for hour in range(59 * 24 + 1, 95 * 24):
            world.offset = -5 * HOUR if hour >= 88 * 24 + 12 else 0
            world.boundary(hour * HOUR)
        assert [day for _, day in world.came] == ([] if recounts else [date(2026, 4, 1)])


def test_a_save_from_before_days_were_kept_takes_the_day_as_it_is_read_and_keeps_that() -> None:
    """Nobody knows any more where its player was then. So it goes by where they are as the save is read, once, and never recounts it."""
    began = 59 * DAY + 1800
    world = World(occasion("Happening_Birthday"), -5 * HOUR, began=began)
    assert world.first == local_date(NEW_YEAR, began, -5 * HOUR) == date(2026, 2, 28), "a day off for whoever has moved since"
    for hour in range(60 * 24, 130 * 24):
        world.offset = 0 if hour > 70 * 24 else -5 * HOUR
        world.boundary(hour * HOUR)
    assert [day for _, day in world.came] == [date(2026, 3, 28), date(2026, 4, 28)]
    for cls in ("Hatching", "Passing"):
        assert real().classes[cls].fields["localDay"].optional, cls


def test_what_an_older_save_lacks_is_filled_in_as_it_is_read_and_by_no_system() -> None:
    """Starting can't: it writes none of what these are in. And the page says it in one place, for whoever adds the next."""
    o, page = real(), (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8")
    dated = {c.name for c in o.components() for _, f in held_in(o, c) if f.name in ("localDay", "apartSecond")}
    assert dated == {"Hatching", "Relations", "Death", "Passing"}
    assert dated - {"Hatching"} == dated - set(o.entry("System_Starting")["writes"])
    (told,) = (part for part in page.split("\n\n") if "didn't save yet" in part)
    assert all(f"`{name}`" in told for name in ("localDay", "apartSecond", "serial")) and "No system does it" in told
    assert "A save from before" not in page and page.count("Starting takes") == 1, "and that is which variants a body grows from"


@pytest.mark.parametrize("months", [(1, 2), (2, 1), (1, 12), (12, 1), (3, 2)])
def test_how_often_it_comes_can_change_for_those_who_live(months: tuple[int, int], tmp_path: Path) -> None:
    """From then on it comes as often as the new rules say, counted from the same first day. None is lost, and none comes twice."""
    rules = [Copy(tmp_path / str(every)) for every in months]
    before, after = (occasion("Happening_Birthday", life, dayOf="Hatched", everyMonths=every) for life, every in zip(rules, months))
    born = date(2026, 1, 1)
    for changed in range(200, 260, 7):
        world = World(before, 0)
        for hour in range(24 * 900):
            world.comes_on = before if hour < changed * 24 else after
            world.boundary(hour * HOUR)
        update, end = born + timedelta(days=changed), born + timedelta(days=899)
        old = [day for number in range(1, 40) if (day := nth(before, born, number)) < update]
        new = [day for number in range(1, 40) if update <= (day := nth(after, born, number)) <= end]
        came = [day for _, day in world.came]
        # A day the new rules have that was yesterday, and that the old ones didn't, still comes.
        assert came in (old + new, [*old, update, *new]) and len(set(came)) == len(came)


def test_a_feast_of_one_place_comes_to_every_such_place_once_each() -> None:
    world = World(occasion("Happening_Midwinter"), 0, everywhere=False, places=["Room", "Garden", "Den"])
    for hour in range(24 * 720):
        world.boundary(hour * HOUR)
    feasts = [date(2026, 12, 21), date(2027, 12, 21)]
    assert sorted(world.came) == sorted((place, day) for place in world.places for day in feasts)


def test_nothing_is_made_up_for_that_was_before_it_was_known() -> None:
    comes_on, born = occasion("Happening_Birthday"), date(2026, 1, 1)
    begins, held_day = due(comes_on, born, date(2026, 8, 20), None)
    assert not begins and due(comes_on, born, date(2026, 9, 1), held_day) == (True, date(2026, 9, 1))


def test_the_story_of_midwinter_has_no_twenty_first() -> None:
    flight = 354 * DAY + 10 * HOUR + 1800
    world = World(occasion("Happening_Midwinter"), SAMOA)
    world.boundary(flight - HOUR)
    world.offset = KIRITIMATI
    for second in (flight, flight + HOUR, flight + 2 * DAY):
        world.boundary(second)
    assert [day for _, day in world.came] == [date(2026, 12, 22)], "it is made up for as the twenty-second begins, once"
    assert local_date(NEW_YEAR, flight - 1, SAMOA) == date(2026, 12, 20) and local_date(NEW_YEAR, flight, KIRITIMATI) == date(2026, 12, 22)
    assert begins_at(NEW_YEAR, date(2026, 2, 1), 0) == 31 * DAY
