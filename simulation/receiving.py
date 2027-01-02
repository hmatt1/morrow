"""Receiving: what is asked of a world from outside (sections 5, 6, 8 and 11). What comes from a friend's world is in friends.py
and visiting.py."""

from __future__ import annotations

import math
from typing import Any

from .acting import Resolving, ways_from
from .feeling import begin_thing
from .numbers import HOUR
from .rules import Look, Rules, seconds_in
from .visiting import Visiting, waits
from .world import NOTHING, WORLD, Handle, World


class Receiving(Visiting):
    def __init__(self, h: Handle, rules: Rules, second: int) -> None:
        self.h, self.t, self.rules, self.book, self.second = h, h.t, rules, rules.book, second
        self.hands: list[tuple[dict[str, Any], dict[str, int], int]] = []  # what was done by hand in this second

    def run(self) -> None:
        waiting, forgets = waiting_inputs(self.h.world, self.rules)
        if self.second < forgets and not any(second <= self.second for second in waiting):
            return
        pending = self.h.singleton("PendingInputs")
        inputs, before = dict(pending["pendingInputs"]), pending["refusesBefore"]
        due = [one for one in inputs.values() if one.get("appliedSecond") is None and one["second"] <= self.second]
        due.sort(key=lambda one: (one["second"], one["sequence"], one["inputId"]))
        # Always the first that can be. So as a visit begins, all that waited for it comes before anything else.
        while (one := next((one for one in due if not waits(one["payload"], self.visits())), None)) is not None:
            due.remove(one)
            if before is not None and one["second"] < before:
                del inputs[one["inputId"]]
                continue
            self.apply(one["payload"])
            inputs[one["inputId"]] = {**one, "appliedSecond": self.second}
        self.after_hands()
        oldest = self.second - math.floor(self.rules.world["inputsKeptHours"] * HOUR)
        old = [key for key, one in inputs.items() if (one.get("appliedSecond") or one["second"]) < oldest]
        if old:
            inputs = {key: one for key, one in inputs.items() if key not in old}
            before = max(before or 0, oldest)
        if old or inputs != pending["pendingInputs"]:
            self.h.write("PendingInputs", WORLD, {"pendingInputs": inputs, "refusesBefore": before})

    def apply(self, payload: dict[str, Any]) -> None:
        """What is asked is recognized by the one field that only it has."""
        (sort,) = [name for name in self.book.data["kindsOf"]["Payload"] if self.book.classes[name]["recognizedBy"] in payload]
        does = getattr(self, sort, None)
        if does is None:
            raise NotImplementedError(f"{sort} isn't built yet")
        does(payload)

    def key(self, serial: int) -> str:
        return f"{self.t['Origin'][WORLD]['worldKey']}/{self.t['Branch'][WORLD]['branch']}/{serial}"

    # ---- Doing ----

    def Act(self, p: dict[str, Any]) -> None:
        e, roles = self.book[p["action"]], dict(p["participants"])
        doer = roles["doer"]
        if e["performedBy"] != "Caretaker" or self.h.world.classes.get(doer) != "Caretaker":
            return
        self.at_hand(e, doer, roles)
        if self.h.place_of(doer) is None:
            return  # whoever has gone does nothing here, unless it is with somebody: then they have come
        if not e["emergency"]:
            # Who has just asked to let go has let go, also if nothing comes of what they ask for now.
            before = self.t["CurrentIntent"][doer]
            stops_first = bool(before) and (before.get("stopsFirst") or before.get("action") is None)
            intent = {"action": e["@name"], "participants": roles, "settleSecond": self.second, "howWell": p.get("howWell")}
            self.h.write("CurrentIntent", doer, {**intent, "stopsFirst": True if stops_first else None})
            return
        if (
            roles.get("other") not in self.h.world.alive("Creature")
            or Look(self.rules, self.h, self.second).hatched(roles["other"]) is None
        ):
            return
        activity = {
            "serial": self.h.serial(),
            "action": e["@name"],
            "participants": roles,
            "startSecond": self.second,
            "endSecond": self.second + e["longestSeconds"],
            "howWell": p.get("howWell"),
        }
        self.h.write("Emergencies", doer, {**self.t["Emergencies"][doer], activity["serial"]: activity})

    def at_hand(self, e: dict[str, Any], doer: int, roles: dict[str, Any]) -> None:
        """Puts a caretaker where whoever they do something with is, and what they do it with into their hands.

        The page says that the app puts a caretaker somewhere, and that what a player moves by hand goes anywhere, but no input says where
        a caretaker is. So asking for something says it. Section 8.
        """
        alive = {eid for name in ("Creature", "Thing") for eid in self.h.world.alive(name)}
        first = next((roles[role] for role in ("other", "thing") if roles.get(role) in alive), None)
        if first is None:
            return
        here, stands = self.h.place_of(first), self.h.place_of(doer)
        if e["fromAfar"] and stands is not None and here in ways_from(Look(self.rules, self.h, self.second), self.rules, stands):
            return  # a call carries, so whoever calls stays where they are
        self.be_there(doer, here)
        for role in ("thing", "tool"):
            thing = roles.get(role)
            if thing in alive and self.h.place_of(thing) != here and not self.somebody_in(thing):
                self.h.write("Whereabouts", thing, {"inPlace": here})

    def be_there(self, who: int, place: int) -> None:
        """A caretaker is in a place from now on. If they weren't there at all they have come."""
        if self.t["Presence"][who] is None:
            self.h.write("Presence", who, self.second)
        if self.h.place_of(who) != place:
            self.h.write("Whereabouts", who, {"inPlace": place})

    def ComeHere(self, p: dict[str, Any]) -> None:
        if self.h.world.classes.get(p["comes"]) == "Caretaker" and p["location"].get("inPlace"):
            self.be_there(p["comes"], p["location"]["inPlace"])

    def GoAway(self, p: dict[str, Any]) -> None:
        """Whoever goes is nowhere. Resolving ends what they were doing, and nobody can begin anything with them."""
        who = p["goes"]
        if self.h.world.classes.get(who) == "Caretaker" and self.t["Presence"][who] is not None:
            self.h.write("Presence", who, None)
            self.h.write("Whereabouts", who, None)
            self.h.write("CurrentIntent", who, None)

    def somebody_in(self, thing: int) -> bool:
        look = Look(self.rules, self.h, self.second)
        return any(thing in look.containers(who) for who in self.h.world.alive("Creature"))

    def Stop(self, p: dict[str, Any]) -> None:
        self.stop(p["stops"])

    def stop(self, agent: int) -> None:
        """An intent without an action only wants to stop."""
        self.h.write("CurrentIntent", agent, {"action": None, "participants": {"doer": agent}, "settleSecond": self.second})

    # ---- Things ----

    def AddThing(self, p: dict[str, Any]) -> None:
        self.by_hand("LaysDown", begin_thing(self.h, self.rules, p["addsThing"], dict(p["location"])), None)

    def MoveThing(self, p: dict[str, Any]) -> None:
        thing, where = p["movesThing"], dict(p["location"])
        if thing not in self.h.world.alive("Thing") or self.goes_into_itself(thing, where):
            return
        had, before, here = self.had_by(thing), self.hand_with(thing), self.h.place_of(thing)
        if not self.carry(thing, where):
            return
        after = self.hand_with(thing)
        robbed = [who for who in had if who != self.held_by(thing)]
        if robbed or (after is not None and before is None):
            for who in robbed or [None]:
                self.by_hand("TakesAway", thing, after or before, who, here)
        if after is None:
            self.by_hand("LaysDown", thing, before)

    def RemoveThing(self, p: dict[str, Any]) -> None:
        if (thing := p["removesThing"]) in self.h.world.alive("Thing"):
            for who in self.had_by(thing) or [None]:
                self.by_hand("TakesAway", thing, self.hand_with(thing), who)
            self.h.write("Gone", thing, self.second)

    def hand_with(self, thing: int) -> int | None:
        """The caretaker who has a thing in their hand."""
        holder = self.held_by(thing)
        return holder if holder is not None and self.h.world.classes[holder] == "Caretaker" else None

    def had_by(self, thing: int) -> list[int]:
        """The creatures that hold a thing or are doing something with it."""
        found = []
        for who in self.h.world.alive("Creature"):
            doing = (self.t["CurrentActivity"][who] or NOTHING).get("participants") or NOTHING
            if self.held_by(thing) == who or thing in (doing.get("thing"), doing.get("tool")):
                found.append(who)
        return found

    def by_hand(self, how: str, thing: int, hand: int | None, whom: int | None = None, here: int | None = None) -> None:
        """What a player did with a thing is an action that is over at once (section 8, By hand). When nobody knows whose hand that was, it
        was that of the first caretaker who is there, or else of the first there is."""
        e = next((e for e in self.rules.actions["Caretaker"] if e["byHand"] == how), None)
        people = self.h.world.ids("Caretaker")
        hand = hand or next((who for who in people if self.t["Presence"][who] is not None), None) or next(iter(people), None)
        if e is None or hand is None:
            return
        roles = {"doer": hand, "thing": thing, **({} if whom is None else {"other": whom})}
        self.hands.append((e, roles, here or self.h.place_of(thing)))

    def after_hands(self) -> None:
        """What was done by hand in this second leaves something behind, once everything that was asked has been done."""
        does = Resolving(self.h, self.rules, self.second)
        for e, roles, here in self.hands:
            does.leave_behind(e, roles["doer"], {"participants": roles}, here, None)
            does.note(e, roles, "Completed", self.second, self.second, here)

    def goes_into_itself(self, eid: int, where: dict[str, int]) -> bool:
        at: dict[str, int] | None = where
        while at is not None and not at.get("inPlace"):
            inside = at.get("insideThing") or at["heldBy"]
            if inside == eid:
                return True
            at = self.t["Whereabouts"].get(inside)
        return False

    # ---- Places ----

    def AddPlace(self, p: dict[str, Any]) -> None:
        self.open_place(p["addsPlace"], p["toHome"])

    def open_place(self, kind: str, home: int) -> int:
        place = self.h.world.bring("Place")
        self.h.write("PlaceKind", place, kind)
        self.h.write("PartOfHome", place, home)
        starts = sorted(self.book[kind]["startsWith"], key=lambda s: s["state"])
        self.h.write("StateLevels", place, {s["state"]: s["level"] for s in starts})
        return place

    def AddPassage(self, p: dict[str, Any]) -> None:
        if self.t["PartOfHome"][p["onePlace"]] == self.t["PartOfHome"][p["otherPlace"]]:
            self.join(p["addsPassage"], p["onePlace"], p["otherPlace"])

    def join(self, kind: str, one: int, other: int) -> None:
        passages, key = self.h.singleton("Passages"), (min(one, other), max(one, other))
        if key not in passages and one != other:
            record = {"onePlace": key[0], "otherPlace": key[1], "passageKind": kind, "openness": self.book[kind]["startsOpen"]}
            self.h.write("Passages", WORLD, dict(sorted({**passages, key: record}.items())))

    def EstablishHome(self, p: dict[str, Any]) -> None:
        kind = self.book[p["establishes"]]
        if sum(1 for home in self.h.world.ids("Home") if self.t["HomeKind"][home] == kind["@name"]) < kind["mostInWorld"]:
            self.establish(kind)

    def establish(self, kind: dict[str, Any]) -> int:
        home = self.h.world.bring("Home")
        self.h.write("HomeKind", home, kind["@name"])
        self.h.write("Identity", home, self.key(home))
        places = {place: self.open_place(place, home) for place in kind["opensWith"]}
        for way in kind["opensPassages"]:
            self.join(way["passageKind"], places[way["oneEnd"]], places[way["otherEnd"]])
        return home

    def ChangePolicy(self, p: dict[str, Any]) -> None:
        self.h.write("HomePolicy", p["toHome"], p["newPolicy"])

    # ---- Whoever lives there ----

    def AddCaretaker(self, p: dict[str, Any]) -> None:
        who = self.h.world.bring("Caretaker")
        self.h.write("Presence", who, self.second)
        self.h.write("Whereabouts", who, {"inPlace": p["arrivesIn"]})

    def Found(self, p: dict[str, Any]) -> None:
        """Whoever has nobody finds an egg, in a country that is drawn (section 11, An egg in the grass)."""
        if any(self.t["Pethood"][one] is not False for one in self.h.world.alive("Creature")):
            return
        kinds = [e for e in self.book.all("HomeKindDefinition") if e["eggLiesIn"]]
        if not kinds:
            return
        kind = kinds[int(self.h.chance(WORLD, "country") * len(kinds))]
        home = next((one for one in self.h.world.ids("Home") if self.t["HomeKind"][one] == kind["@name"]), None)
        home = self.establish(kind) if home is None else home
        lies_in = (one for one in self.h.world.ids("Place") if self.t["PartOfHome"][one] == home)
        place = next((one for one in lies_in if self.t["PlaceKind"][one] == kind["eggLiesIn"]), None)
        if place is None:
            return  # it is a home that has lost that place, or never had it
        creature = self.begin_founder(p["founds"], place)
        if not self.lets_in(home):
            self.h.world.forget(creature)

    def begin_founder(self, kind: str, place: int) -> int:
        """Somebody without parents begins. Their egg has lain there already for as long as their species says (section 7, Eggs)."""
        creature = self.h.world.bring("Creature")
        key = self.key(creature)
        self.h.write("CreatureKind", creature, kind)
        self.h.write("Whereabouts", creature, {"inPlace": place})
        self.h.write("Beginning", creature, self.began(kind))
        self.h.write("Identity", creature, key)
        self.h.write(
            "Lineage", creature, {"descent": {"foundedIn": self.t["Origin"][WORLD]["worldKey"]}, "geneticOrigin": key, "disputed": None}
        )
        self.h.write("Pethood", creature, True)
        return creature

    def began(self, kind: str) -> int:
        """When an egg of that kind began that gets here now: it has lain somewhere for a while (section 7, Eggs)."""
        return self.second - seconds_in(self.book[kind]["foundAtDay"])

    def lets_in(self, home: int) -> bool:
        """Whether a home's policy passes, with everybody where they have just been put."""
        policy = self.t["HomePolicy"][home] or self.book[self.t["HomeKind"][home]]["policy"]
        return Look(self.rules, self.h, self.second).passes(self.rules.tests(self.book[policy]["admitWhen"]), home)

    def MoveCreature(self, p: dict[str, Any]) -> None:
        who, where = p["movesCreature"], dict(p["location"])
        if who in self.h.world.alive("Creature") and not self.goes_into_itself(who, where) and self.carry(who, where):
            self.stop(who)

    def carry(self, eid: int, where: dict[str, int]) -> bool:
        """Puts somebody or something somewhere, with all in it. Nothing moves if that takes somebody to a home that won't have them."""
        look = Look(self.rules, self.h, self.second)
        before = self.t["Whereabouts"][eid]
        along = [c for c in self.h.world.alive("Creature") if c == eid or eid in look.containers(c) or self.held_by(c) == eid]
        was = {c: self.t["PartOfHome"][self.h.place_of(c)] for c in along}
        self.h.write("Whereabouts", eid, where)
        becomes = {c: self.t["PartOfHome"][self.h.place_of(c)] for c in along}
        for home in sorted({becomes[c] for c in along if becomes[c] != was[c]}):
            if not self.lets_in(home):
                self.h.write("Whereabouts", eid, before)
                return False
        return True

    def held_by(self, eid: int) -> int | None:
        return (self.t["Whereabouts"][eid] or NOTHING).get("heldBy")

    def NamePet(self, p: dict[str, Any]) -> None:
        self.h.write("PetName", p["names"], p["petName"])

    # ---- Time, and what was seen ----

    def ClockOffset(self, p: dict[str, Any]) -> None:
        self.h.write("Clock", WORLD, {**self.h.singleton("Clock"), "localOffset": p["localOffset"]})

    def ConfirmAbsence(self, p: dict[str, Any]) -> None:
        """Nothing to do in here: the stepper looks for it before it crosses a long gap."""

    def WarningSeen(self, p: dict[str, Any]) -> None:
        """Counts only for the very ailment, or end of a life, that it names by who it is about, with what and since when."""
        for who in self.h.world.ids("Creature"):
            if self.t["Identity"][who] != p["seenOn"]:
                continue
            last = self.t["LastDays"][who]
            if p.get("illness") is None:
                if last["nearSecond"] == p["onsetSecond"] and last["nearSeenSecond"] is None:
                    self.h.write("LastDays", who, {**last, "nearSeenSecond": self.second})
                continue
            ailments, key = self.t["Ailments"][who], (p["illness"], p["onsetSecond"])
            if key in ailments and ailments[key].get("playerSawSecond") is None:
                self.h.write("Ailments", who, {**ailments, key: {**ailments[key], "playerSawSecond": self.second}})


def waiting_inputs(world: World, rules: Rules) -> tuple[list[int], int]:
    """When each input that hasn't been applied yet is to be, and from when on there is one to forget. What is told of a visit that hasn't
    begun here isn't due at any second. Worked out again only when there are other inputs or visits than before."""
    inputs, visits, kept = world.t["PendingInputs"][WORLD]["pendingInputs"], world.t["Visits"][WORLD]["visits"], world.notes.get("inputs")
    if kept is None or kept[0] is not inputs or kept[1] is not visits:
        waiting = [one["second"] for one in inputs.values() if one.get("appliedSecond") is None and not waits(one["payload"], visits)]
        oldest = min((one.get("appliedSecond") or one["second"] for one in inputs.values()), default=2**62)
        kept = world.notes["inputs"] = inputs, visits, (waiting, oldest + math.floor(rules.world["inputsKeptHours"] * HOUR) + 1)
    return kept[2]


def receiving(h: Handle, rules: Rules, second: int) -> None:
    Receiving(h, rules, second).run()
