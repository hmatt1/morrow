"""Works out on which days birthdays and holidays fall, and checks what is said of them.

A happening that `comesOn` a date, or on the day something happened to somebody, comes by local time. When that is depends on when a world
was created and on its local offset. A story that doesn't say when its world was created leaves open which days it has, and nothing is said
of those then.

Whether one is due is decided by `due`, from local dates alone: that on which it all began, today's, and the one it last fell on.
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
A_DAY = timedelta(days=1)
# How far local time can be behind and ahead of Greenwich, in seconds.
FURTHEST = (-12 * 3600, 14 * 3600)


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
    """The day an occasion falls on for the so-many-th time. Of a date the number is the year, and otherwise it is counted from `first`,
    which is none itself."""
    if occasion.cls.name == "DateOfYear":
        month, day = map(int, occasion["onDate"].split("-"))
        return in_month(number, month, day)
    months = first.year * MONTHS + first.month - 1 + number * occasion["everyMonths"]
    return in_month(months // MONTHS, months % MONTHS + 1, first.day)


def latest(occasion: Entry, first: date, today: date) -> date | None:
    """The last day it fell on that isn't after today, or None when there has been none since `first`. Of a date that day itself counts,
    and of what happened to somebody it doesn't: a birthday is a month or a year after the first."""
    if occasion.cls.name == "DateOfYear":
        day = max(day for year in (today.year - 1, today.year) if (day := nth(occasion, first, year)) <= today)
        return day if day >= first else None
    number = (today.year - first.year) * MONTHS + today.month - first.month
    number = max(0, number) // occasion["everyMonths"]
    number -= nth(occasion, first, number) > today
    return nth(occasion, first, number) if number > 0 else None


def due(occasion: Entry, first: date, today: date, held: date | None) -> tuple[bool, date]:
    """Whether it can begin today, and the day from which on it counts again: what is saved as heldDay. Of what was before anything was
    saved nothing is made up for."""
    held = today - A_DAY if held is None else held
    day = latest(occasion, first, today)
    if day is None or day <= held:
        return False, held
    return today - day <= A_DAY, day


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


# ---- In a story ----


def as_day(written: str) -> date | None:
    """The day that is written so, or None when there is none."""
    try:
        return date.fromisoformat(written)
    except ValueError:
        return None


def odd_days(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """Which local dates can't have been, by when a world was created and when what they are of happened, and which occasions are kept in a
    way that would let one come twice or never."""
    itself = next(iter(story.those_in(world.name, "World")), None)
    created = itself.has("createdAt") if itself else None
    for i in (i for i in story.cast.values() if i.world == world.name):
        dated = [(i.name, i.has("localDay"), i.has("hatchedSecond") if i.entity == "Creature" else i.has("heardSecond"))]
        dated += [(r.label, r["localDay"], r["metSecond"]) for r in i.has("relations") or ()]
        dated += [(f"{i.name}.death", i.has("death")["localDay"], i.has("death")["second"])] if i.has("death") else []
        for where, told, second in dated:
            if told is None:
                continue
            if (day := as_day(told)) is None:
                yield f"{where}.localDay is {told}, but there is no such day"
            elif second is None:
                yield f"{where}.localDay is {told}, but it doesn't say when that was"
            elif created is not None:
                earliest, last = (local_date(created, second, offset) for offset in FURTHEST)
                if not earliest <= day <= last:
                    yield f"{where}.localDay is {told}, but it was {earliest} or {last} then, wherever its player is"
    for record in itself.has("held") or () if itself else ():
        happening = o.entry(record["happening"])
        comes_on = happening["comesOn"]
        if as_day(record["heldDay"]) is None:
            yield f"{record.label}.heldDay is {record['heldDay']}, but there is no such day"
        if comes_on is None:
            yield f"{record.label} is about {happening.name}, which comes on no certain day"
        elif (record["heldIn"] is not None) != (not is_about_somebody(happening) and happening["reaches"] == "Place"):
            which = "says in heldIn which place it came to, but it is for all places at once" if record["heldIn"] else "doesn't say where"
            yield f"{record.label} {which}: a day that comes to every place by itself is kept for each of them, and no other is"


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
    since, told = began(story, occasion, people) if occasion.get("dayOf") else (0, None)
    if len(worlds) > 1 or created is None or since is None:
        return
    for offset in offsets(itself, world):
        first = date.fromisoformat(told) if told else local_date(created, since, offset)
        day = latest(occasion, first, local_date(created, claim["bySecond"], offset))
        # It begins on its day, or on the day after when that was passed over, and is over when it has lasted as long as it can.
        longest = 2 * SECONDS_IN_A_DAY + happening["longestSeconds"]
        if day and begins_at(created, day, offset) + longest >= claim["fromSecond"]:
            return
    says = f"{claim.label} can never be so: {happening.name} doesn't come between {claim['fromSecond']} and {claim['bySecond']}"
    yield Outdated(f"{says}, by today's {happening.name}.comesOn.everyMonths") if occasion.get("dayOf") else says


def offsets(itself: Individual, world: World) -> Iterator[int]:
    yield itself.has("localOffset") or 0
    yield from (given["payload"]["localOffset"] for given in world.written() if given["payload"].cls.name == "ClockOffset")


def began(story: Story, occasion: Entry, people: Entry | None) -> tuple[int | None, str | None]:
    """When what is remembered happened, and the local date it was then, each None when the story doesn't say or it hasn't."""
    who = story.cast.get(people["doer"] or "") if people else None
    other = story.cast.get(people["other"] or "") if people else None
    if who is None:
        return None, None
    if occasion["dayOf"] == "Hatched":
        return who.has("hatchedSecond"), who.has("localDay")
    if other is None:
        return None, None
    if occasion["dayOf"] == "Lost":
        death = other.has("death")
        return (death["second"], death["localDay"]) if death else (other.has("heardSecond"), other.has("localDay"))
    met = next((relation for relation in who.has("relations") or () if relation["withWhom"] == other.name), None)
    return (met["metSecond"], met["localDay"]) if met else (None, None)
