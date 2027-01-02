"""What a world takes down of a visit as it is told of it (section 12, and app/Friends/LIFE.md, part B): who comes, what the two share, what
they did, and when it was over.

Everything both phones agreed on names the two by side and things by number. What either is here is settled once, as it is taken down.
Anything told of a visit that hasn't begun here waits among the pending inputs, whatever it is, and is taken in right after its Meet.
"""

from __future__ import annotations

from collections.abc import Iterable
from typing import Any

from .acting import comes_to, related
from .friends import Friends
from .rules import Look, date_of, local_day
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
            self.comes_back_to(guest)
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

    def comes_back_to(self, guest: int) -> None:
        """Somebody who was taken for dead lives. Whoever here was its partner and has found somebody else keeps that one, and the old bond
        is over (section 9, Partners in two homes). `Home` says so to the guest's home."""
        for pet in self.h.world.alive("Creature"):
            relations = self.t["Relations"][pet]
            two = relations.get(guest)
            if two and (two.get("bondTurns") or 0) % 2 and self.has_others(pet, guest):
                self.h.write("Relations", pet, {**relations, guest: comes_to(two, two["bondTurns"] + 1, self.second)})

    def has_others(self, pet: int, besides: int) -> bool:
        """Whether it has as many partners as one can have without that one."""
        look = Look(self.rules, self.h, self.second)
        others = [who for who in self.t["Relations"][pet] if who != besides and look.bond_of(pet, who)]
        return len(others) >= self.rules.world["partnersAtOnce"]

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

    def BondTold(self, p: dict[str, Any]) -> None:
        """How it is by now between one of theirs and one of ours who ever were partners (section 9, Partners in two homes). That one has
        died is one thing, and what the two are to each other another."""
        visit, identity = self.visits()[p["visitKey"]], self.t["Identity"]
        ours = {identity[one]: one for one in self.h.world.ids("Creature")}
        pet = ours.get(p["bondWith"])
        if pet is None or p["bondOf"] in ours:
            return
        theirs = self.get_to_know([], [p["bondOf"]])[p["bondOf"]]
        today = date_of(local_day(self.h.singleton("Origin"), self.h.singleton("Clock")["localOffset"], self.second)).isoformat()
        came_since = any(one["guest"] == theirs and one["serial"] >= visit["serial"] for one in self.visits().values())
        if p.get("hasDied") and not came_since and self.t["Passing"][theirs]["heardSecond"] is None:
            self.h.write("Passing", theirs, {"heardSecond": self.second, "localDay": today})
        relations = self.t["Relations"][pet]
        met = {"withWhom": theirs, "localDay": today, **dict.fromkeys(("metSecond", "togetherSecond", "apartSecond"), self.second)}
        two, turns = relations.get(theirs) or met, p["bondTurns"]
        before = two.get("bondTurns") or 0
        if turns <= before:
            return
        if turns % 2 and not before % 2:
            two = {**two, "togetherSecond": self.second, "apartSecond": self.second}
        two = comes_to(two, turns, self.second)
        if turns % 2 and self.t["Death"][pet] is None and self.is_one_too_many(pet, theirs):
            two = comes_to(two, turns + 1, self.second)  # the one it has by now stays. `Home` says so to the other home
        self.h.write("Relations", pet, dict(sorted({**relations, theirs: two}.items())))

    def is_one_too_many(self, pet: int, theirs: int) -> bool:
        """Whether a bond that another home tells of can't be: because of another partner, or as the two are known to be close relatives."""
        look = Look(self.rules, self.h, self.second)
        within = [e["notWithin"] or 0 for e in self.book.all("ActionDefinition") if e["bond"] == "Begins"]
        return self.has_others(pet, theirs) or related(look, pet, theirs, max(within, default=0)) is True

    def VisitEnds(self, p: dict[str, Any]) -> None:
        visit = self.visits()[p["endsVisit"]]
        if visit.get("endedSecond") is None:
            self.note(visit, endedSecond=self.second)
