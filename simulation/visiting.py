"""What a world takes down of a visit as it is told of it (section 12, and app/Friends/LIFE.md, part B): who comes, what the two share, what
they did, and when it was over.

Everything both phones agreed on names the two by side and things by number. What either is here is settled once, as it is taken down.
Anything told of a visit that hasn't begun here waits among the pending inputs, whatever it is, and is taken in right after its Meet.
"""

from __future__ import annotations

from collections.abc import Iterable
from typing import Any

from .friends import Friends
from .world import WORLD


def waits(payload: dict[str, Any], visits: Iterable[str]) -> bool:
    """Whether something is told of a visit that hasn't begun here."""
    key = None if "introduces" in payload else payload.get("visitKey") or payload.get("endsVisit")
    return key is not None and key not in visits


class Visiting(Friends):
    """The part of Receiving that is about visits."""

    def visits(self) -> dict[str, dict[str, Any]]:
        return self.h.singleton("Visits")["visits"]

    def note(self, visit: dict[str, Any], **new: Any) -> None:
        """A visit as it is from now on."""
        all_of_them = self.h.singleton("Visits")
        one = {**visit, **new}
        self.h.write("Visits", WORLD, {**all_of_them, "visits": dict(sorted({**all_of_them["visits"], one["visitKey"]: one}.items()))})

    def Meet(self, p: dict[str, Any]) -> None:
        """A visit begins, once, and only with the run of the app in which the phones met."""
        pet, comes = p["ourPet"], p["introduces"]
        if (
            p["ourRun"] != self.h.singleton("Branch")["run"]
            or p["visitKey"] in self.visits()
            or self.h.world.classes.get(pet) != "Creature"
        ):
            return
        guest = self.guest(comes)
        self.h.write("LastSeen", guest, {"lastSeen": comes["looks"], "seenSecond": self.second})
        if self.t["Passing"][guest]["heardSecond"] is not None:
            self.h.write("Passing", guest, {"heardSecond": None, "localDay": None})  # whoever comes lives
        portraits = self.t["Portraits"][guest]
        shown = {(one["occasion"], one["stage"]): one for one in comes.get("showsPortraits") or ()}
        if set(shown) - set(portraits):
            self.h.write("Portraits", guest, dict(sorted({**shown, **portraits}.items())))
        place = self.h.place_of(pet)
        home = None if place is None else self.t["PartOfHome"][place]
        kept = ("visitKey", "ourPet", "ourSide", "theirWorldKey", "theirBranch", "theirHomeKey", "commonRules", "happensIn")
        self.note(
            {name: p[name] for name in kept},
            serial=self.h.serial(),
            guest=guest,
            ourHomeKey=None if home is None else self.t["Identity"][home],
            startSecond=self.second,
            endedSecond=None,
            events=[],
            eventsPlayed=0,
            thingsBrought=[],
        )

    def guest(self, comes: dict[str, Any]) -> int:
        """Who comes. That is always somebody from elsewhere, also when a copy of one of our own does, with the very same key."""
        key, told = comes["key"], comes.get("lineages") or []
        who = self.get_to_know(told, [key])
        if self.h.world.classes[who[key]] == "Outsider":
            return who[key]
        same = [one for one in self.h.world.ids("Outsider") if self.t["Identity"][one] == key]
        if same:
            return same[0]
        copy = self.h.world.bring("Outsider")
        self.h.write("Identity", copy, key)
        for one in told:
            if one["key"] == key:
                self.learn(copy, one, who)
        return copy

    def ThingBrought(self, p: dict[str, Any]) -> None:
        """Something is shared. Ours stays the very thing it is. Theirs is a ThingAbroad here: a cue, and no Thing."""
        visit, brought = self.visits()[p["visitKey"]], p["bringsAlong"]
        if any(one["bringsAlong"]["thingNumber"] == brought["thingNumber"] for one in visit["thingsBrought"]):
            return
        ours = p.get("ourThing")
        if ours is None or self.h.world.classes.get(ours) != "Thing":
            ours = self.h.world.bring("ThingAbroad")
            self.h.write("ThingKind", ours, brought["broughtKind"])
        things = [*visit["thingsBrought"], {"bringsAlong": brought, "takenFor": ours}]
        self.note(visit, thingsBrought=sorted(things, key=lambda one: one["bringsAlong"]["thingNumber"]))

    def VisitEvent(self, p: dict[str, Any]) -> None:
        """Something happened. Here it is only taken down, each number once, with how the guest looked. Resolving is to play it."""
        visit, event = self.visits()[p["visitKey"]], p["shares"]
        if any(one["eventNumber"] == event["eventNumber"] for one in visit["events"]):
            return
        self.note(visit, events=sorted([*visit["events"], event], key=lambda one: one["eventNumber"]))
        if p.get("seenLevels"):
            guest = visit["guest"]
            looks = self.t["LastSeen"][guest]["lastSeen"]
            levels = dict(sorted({**(looks.get("seenLevels") or {}), **p["seenLevels"]}.items()))
            self.h.write("LastSeen", guest, {"lastSeen": {**looks, "seenLevels": levels}, "seenSecond": self.second})

    def VisitEnds(self, p: dict[str, Any]) -> None:
        visit = self.visits()[p["endsVisit"]]
        if visit.get("endedSecond") is None:
            self.note(visit, endedSecond=self.second)
