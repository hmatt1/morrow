"""Falling ill, getting well and dying: Sickening and Dying (section 13)."""

from __future__ import annotations

import math
from typing import Any

from .growing import full_age
from .numbers import DAY, HOUR
from .rules import Look, Rules, date_of, local_day
from .world import WORLD, Handle


def sickening(h: Handle, rules: Rules, start: int, end: int) -> None:
    look, me = Look(rules, h, end), h.me
    before = h.t["Ailments"][me]
    ailments = {key: one for key, one in before.items() if one.get("endedSecond") is None}
    for e in rules.book.all("IllnessDefinition"):
        if e["during"] not in (look.phase(me), "Both"):
            continue
        has = [key for key in ailments if key[0] == e["@name"]]
        if has:
            if look.passes(rules.tests(e["clearsWhen"]), me):
                ailments[has[0]] = {**ailments[has[0]], "endedSecond": end}
        elif look.passes(rules.tests(e["setsInWhen"]), me):
            ailments[e["@name"], end] = {"serial": h.serial(), "illness": e["@name"], "onsetSecond": end}
    if ailments != before:
        h.write("Ailments", me, dict(sorted(ailments.items())))


def deadline(rules: Rules, ailment: dict[str, Any], pet: bool) -> int | None:
    """From when an ailment can kill, or None while it can't."""
    e = rules.book[ailment["illness"]]
    if e["fatalAfterHours"] is None or ailment.get("endedSecond") is not None:
        return None
    by = ailment["onsetSecond"] + math.floor(e["fatalAfterHours"] * HOUR + 0.5)
    if not pet:
        return by
    saw = ailment.get("playerSawSecond")
    return None if saw is None else max(by, saw + math.floor(e["rescueHours"] * HOUR + 0.5))


def is_helped(h: Handle, rules: Rules, me: int, illness: str) -> bool:
    """Whether something that relieves it is under way for somebody, or still at work."""
    relief = rules.book[illness]["relievedBy"]
    for after in h.singleton("AfterEffects").values():
        if after["receiver"] == me and after["action"] in relief:
            return True
    for agent in (*h.world.alive("Creature"), *h.world.ids("Caretaker")):
        doing = [h.t["CurrentActivity"][agent]] if h.t["CurrentActivity"][agent] else []
        if h.world.classes[agent] == "Caretaker":
            doing += h.t["Emergencies"][agent].values()
        for one in doing:
            if one["action"] in relief and (
                agent == me or me in (one["participants"].get("other"), *(one["participants"].get("rivals") or ()))
            ):
                return True
    return False


def dying(h: Handle, rules: Rules, second: int) -> None:
    me, t = h.me, h.t
    pet = t["Pethood"][me] is not False
    could = []
    for one in t["Ailments"][me].values():
        by = deadline(rules, one, pet)
        if by is not None and by <= second and not is_helped(h, rules, me, one["illness"]):
            could.append((by, one["serial"]))
    died: dict[str, Any] | None = None
    if could:
        died = {"diedOf": min(could)[1]}
    elif t["LastDays"][me]["nearSecond"] is not None and is_time(h, rules, second, pet):
        died = {"ofOldAge": True}
    if died:
        day = date_of(local_day(h.singleton("Origin"), t["Clock"][WORLD]["localOffset"], second)).isoformat()
        h.write("Death", me, {"second": second, "localDay": day, **died})


def is_time(h: Handle, rules: Rules, second: int, pet: bool) -> bool:
    """Whether a long life ends now (section 13, When)."""
    me, t, look = h.me, h.t, Look(rules, h, second)
    e, last = rules.old_age[t["CreatureKind"][me]], t["LastDays"][me]
    if pet and (last["nearSeenSecond"] is None or second < last["nearSeenSecond"] + e["goodbyeDays"] * DAY):
        return False
    if second - t["Hatching"][me]["hatchedSecond"] < full_age(rules, look, me, e) * DAY:
        return False
    if any(
        one.get("endedSecond") is None and rules.book[one["illness"]]["fatalAfterHours"] is not None for one in t["Ailments"][me].values()
    ):
        return False
    if not look.passes(rules.tests(e["onlyWhen"]), me):
        return False
    # The exposures it goes by are those of the step before. So what it is doing it must have been doing all through that, and nobody may
    # have begun anything with it.
    doing = t["CurrentActivity"][me]
    if doing and doing["startSecond"] >= second:
        return False
    for agent in (*h.world.alive("Creature"), *h.world.ids("Caretaker")):
        if agent == me:
            continue
        others = [t["CurrentActivity"][agent], t["CurrentIntent"][agent]]
        others += t["Emergencies"][agent].values() if h.world.classes[agent] == "Caretaker" else ()
        if any(one and me in (one["participants"].get("other"), *(one["participants"].get("rivals") or ())) for one in others):
            return False
    return t["Visits"][WORLD]["playing"] is None
