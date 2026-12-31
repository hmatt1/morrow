"""Works out on which days birthdays and holidays fall, and checks what is said of them.

A happening that `comesOn` a date, or on the day something happened to somebody, comes by local time. When that is depends on when a world
was created and on its local offset. A story that doesn't say when its world was created leaves open which days it has, and nothing is said
of those then.
"""

from __future__ import annotations

import calendar
from collections.abc import Iterator
from datetime import date, timedelta
from typing import TYPE_CHECKING

from .model import Entry, Ontology, Outdated
from .structure import SECONDS_IN_A_DAY, at

if TYPE_CHECKING:
    from .stories import Individual, Story, World

EPOCH = date(1970, 1, 1)
MONTHS = 12
# A year that has every day there can be.
LEAP_YEAR = 2000


def local_date(created: int, second: float, offset: int) -> date:
    """The day it is somewhere at some second of a world."""
    return EPOCH + timedelta(days=(created + second + offset) // SECONDS_IN_A_DAY)


def begins_at(created: int, day: date, offset: int) -> int:
    """The second of a world at which a local day begins."""
    return (day - EPOCH).days * SECONDS_IN_A_DAY - created - offset


def in_month(year: int, month: int, day: int) -> date:
    """That day of a month, or its last when it has no such day."""
    return date(year, month, min(day, calendar.monthrange(year, month)[1]))


def nth(occasion: Entry, first: date, number: int) -> date:
    """The day an occasion falls on for the so-many-th time. Of a date the number is the year, and otherwise it is counted from `first`."""
    if occasion.cls.name == "DateOfYear":
        month, day = map(int, occasion["onDate"].split("-"))
        return in_month(number, month, day)
    months = first.year * MONTHS + first.month - 1 + number * occasion["everyMonths"]
    return in_month(months // MONTHS, months % MONTHS + 1, first.day)


def latest(occasion: Entry, first: date, today: date) -> int:
    """The number of the last one that isn't after today, or 0 when there has been none since `first`."""
    if occasion.cls.name == "DateOfYear":
        number = today.year if nth(occasion, first, today.year) <= today else today.year - 1
        return number if nth(occasion, first, number) >= first else 0
    number = max(0, (today.year - first.year) * MONTHS + today.month - first.month) // occasion["everyMonths"]
    return number if nth(occasion, first, number) <= today else number - 1


def check_dates(o: Ontology) -> list[str]:
    """Every date is a day that at least some years have."""
    problems = []
    for happening in (h for h in o.all("HappeningDefinition") if h["comesOn"] and h["comesOn"].get("onDate")):
        month, day = map(int, happening["comesOn"]["onDate"].split("-"))
        if day > calendar.monthrange(LEAP_YEAR, month)[1]:
            problems.append(f"{at(o, happening.name)} comes on {happening['comesOn']['onDate']}, but there is no such day in any year")
    return problems


def is_about_somebody(happening: Entry) -> bool:
    """Whether a happening comes for the sake of one creature, on a day that means something to that one."""
    return happening.cls.name == "HappeningDefinition" and happening["comesOn"] is not None and bool(happening["comesOn"].get("dayOf"))


def day_problems(o: Ontology, story: Story, claim: Entry) -> Iterator[str]:
    """Why a story can't have a birthday or a holiday within the time it says, by the days there are in that."""
    happening, people = o.entry(claim["takesPlace"]), claim["involving"]
    if happening.cls.name != "HappeningDefinition" or not (occasion := happening["comesOn"]):
        return
    named = [people[role] for role in ("doer", "other", "place") if people and people[role]]
    worlds = {story.cast[name].world for name in named} or set(story.worlds)
    world = story.worlds[min(worlds)]
    itself = next(iter(story.those_in(world.name, "World")), None)
    created = itself.has("createdAt") if itself else None
    since = began(story, occasion, people) if occasion.get("dayOf") else 0
    if len(worlds) > 1 or created is None or since is None:
        return
    for offset in offsets(itself, world):
        first = local_date(created, since, offset)
        by = local_date(created, claim["bySecond"], offset)
        number = latest(occasion, first, by)
        # It begins on its day, or on the day after when that was passed over, and is over when it has lasted as long as it can.
        longest = 2 * SECONDS_IN_A_DAY + happening["longestSeconds"]
        if number and begins_at(created, nth(occasion, first, number), offset) + longest >= claim["fromSecond"]:
            return
    says = f"{claim.label} can never be so: {happening.name} doesn't come between {claim['fromSecond']} and {claim['bySecond']}"
    yield Outdated(f"{says}, by today's {happening.name}.comesOn.everyMonths") if occasion.get("dayOf") else says


def offsets(itself: Individual, world: World) -> Iterator[int]:
    yield itself.has("localOffset") or 0
    yield from (given["payload"]["localOffset"] for given in world.written() if given["payload"].cls.name == "ClockOffset")


def began(story: Story, occasion: Entry, people: Entry | None) -> int | None:
    """When what is remembered happened, or None when the story doesn't say or it hasn't."""
    who = story.cast.get(people["doer"] or "") if people else None
    other = story.cast.get(people["other"] or "") if people else None
    if who is None:
        return None
    if occasion["dayOf"] == "Hatched":
        return who.has("hatchedSecond")
    if other is None:
        return None
    if occasion["dayOf"] == "Lost":
        return other.has("death")["second"] if other.has("death") else None
    return next((relation["metSecond"] for relation in who.has("relations") or () if relation["withWhom"] == other.name), None)
