"""What is only true of one life: what somebody does first in the morning, where it goes when it thunders, what it would rather eat.

A mark is a habit that could be seen: of the last times something was so, it did the same most times. `marks` in `data/texts.json` says what
is looked at, how often and how clearly, and what is said of it. Each is told once, with since when it is so, and now and then it shows
again. Like the diary it only looks.
"""

from __future__ import annotations

from collections import Counter, deque
from typing import TYPE_CHECKING, Any

from .numbers import DAY, HOUR, drawn
from .rules import date_of
from .world import WORLD

if TYPE_CHECKING:
    from .diary import Diary

LOOKS_BACK = 16  # a habit is what it did most of the last so many times
APART = 3  # days between two that are told
HOLDS = 14  # days before anything that has been told can have become something else

Key = tuple[str, str | None]


class Marks:
    def __init__(self, diary: Diary) -> None:
        self.diary, self.kinds = diary, diary.says["marks"]
        self.seen: dict[str, deque[Key]] = {name: deque(maxlen=LOOKS_BACK) for name in self.kinds}
        self.first: dict[tuple[str, Key], int] = {}  # since when it has done that then
        self.gains: dict[str, dict[str, list[float]]] = {}  # by mark and by what it was: how glad of it that made somebody
        self.came: int | None = None  # when its player came, until they have done something
        self.serials: dict[int, int] = {}  # the last thing that each of them began
        self.told: dict[str, Key] = {}
        self.told_on: dict[str, int] = {}
        self.last_told = -APART
        self.shown = -1  # the day on which one of them last showed again

    # ---- Looking ----

    def watch(self, now: int) -> None:
        """What it begins first after something else, and what its player begins first after coming."""
        people = self.diary.life.world.ids("Caretaker")
        for agent in (self.diary.pet, *people[:1]):
            doing = self.diary.t["CurrentActivity"][agent]
            if doing is None or self.serials.get(agent) == doing["serial"]:
                continue
            self.serials[agent] = doing["serial"]
            for name, kind in self.kinds.items():
                if agent == self.diary.pet and doing["action"] in kind.get("answers", ()) and doing.get("sign") in self.diary.says["spots"]:
                    self.note(name, (doing["sign"], None), now)
            if doing["action"] not in self.diary.says["does"]:
                continue
            after = doing.get("firstAfter")
            if agent != self.diary.pet:
                after, self.came = None if self.came is None or now - self.came > HOUR // 2 else "you", None
            for name, kind in self.kinds.items():
                if after is not None and after in kind.get("after", ()):
                    self.note(name, self.key_of(doing["action"], doing["participants"]), now)

    def took_place(self, what: dict[str, Any], part: str) -> None:
        """Marks that count something wherever it happens: what it was done with, or where and when."""
        for name, kind in self.kinds.items():
            if what["event"] not in kind.get("events", ()) or what["outcome"] not in ("Completed", "Interrupted"):
                continue
            if "gladder" in kind:
                if what["thing"]:
                    self.gains.setdefault(name, {}).setdefault(what["thing"], []).append(what["felt"].get(kind["gladder"], 0.0))
            elif what["participants"].get("doer") == self.diary.pet:
                self.note(name, (part, what["place"]), what["second"])

    def key_of(self, action: str, roles: dict[str, Any]) -> Key:
        t = self.diary.t
        if roles.get("thing") is not None:
            return action, t["ThingKind"].get(roles["thing"])
        return action, t["PlaceKind"].get(roles["place"]) if roles.get("place") is not None else None

    def note(self, name: str, key: Key, now: int) -> None:
        self.seen[name].append(key)
        self.first.setdefault((name, key), now)
        diary = self.diary
        if self.told.get(name) == key and "again" in self.kinds[name] and self.shown != diary.day:
            if drawn(diary.t["Origin"][WORLD]["seed"], "diary", "again", now) < 0.3:
                self.shown = diary.day
                diary.signs.append((now, diary.one_of(self.kinds[name]["again"], **self.names(name, key))))

    # ---- Saying ----

    def settled(self, name: str) -> Key | None:
        """What it does most times, if that is plain enough by now."""
        kind = self.kinds[name]
        if "gladder" in kind:
            means = {thing: sum(all_) / len(all_) for thing, all_ in self.gains.get(name, {}).items() if len(all_) >= kind["atLeast"]}
            best, *others = sorted(means, key=lambda thing: -means[thing]) or [None]
            return (best, others[-1]) if best and others and means[best] - means[others[-1]] >= kind["share"] else None
        if len(self.seen[name]) < kind["atLeast"]:
            return None
        key, often = Counter(self.seen[name]).most_common(1)[0]
        return key if often >= kind["share"] * len(self.seen[name]) else None

    def new_one(self, day: int) -> str | None:
        """At the end of a day: one that is so by now and hasn't been told, or one that isn't so any more."""
        if day - self.last_told < APART:
            return None
        for name in sorted(self.kinds, key=lambda name: -len(self.seen[name])):
            key, before = self.settled(name), self.told.get(name)
            if key is None or key == before or day - self.told_on.get(name, -HOLDS) < HOLDS:
                continue
            kind = self.kinds[name]
            names = self.names(name, key)
            text = self.diary.one_of(kind["says"] if before is None or "changed" not in kind else kind["changed"], **names)
            if before is None and (since := self.since(name, key)):
                text = f"{text} {since}"
            self.told[name], self.told_on[name], self.last_told = key, day, day
            self.diary.marks.append(f"{name}: {key[0]} {key[1] or ''}".strip())
            return text
        return None

    def names(self, name: str, key: Key) -> dict[str, str]:
        diary, kind = self.diary, self.kinds[name]
        if "gladder" in kind:
            return {"thing": diary.called(key[0]), "other_thing": diary.called(key[1])}
        if "answers" in kind:
            return {"spot": diary.says["spots"][key[0]]}
        place = {"thing": diary.called(key[1]), **diary.place_names(key[1])}
        if "events" in kind:
            return {"part": key[0][0].lower() + key[0][1:], **place}
        return {"does": diary.fill(diary.says["does"][key[0]], large=False, **place)}

    def since(self, name: str, key: Key) -> str:
        diary, began = self.diary, self.first.get((name, key))
        if began is None:
            return ""
        hatched, origin = diary.t["Hatching"][diary.pet]["hatchedSecond"] or 0, diary.t["Origin"][WORLD]["createdAt"]
        says, today = diary.says["since"], date_of(diary.day)
        month = date_of((origin + began) // DAY)
        if began - hatched < 7 * DAY:
            return diary.one_of(says["first week"])
        if (month.year, month.month) == (today.year, today.month):
            return ""
        return diary.one_of(says["month"], month=month.strftime("%B"))
