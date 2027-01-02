"""What a life gets from a visit, and what becomes of it in its world: app/Friends/LIFE.md, as it can be run.

`World` takes the seven inputs that are described there, one method each and by the names of the ontology, and keeps what they write. It is
as plain as the page is, so that whoever builds this into a life can put the two side by side. `cases` tells three short histories with it,
which `golden.py` writes to `Golden/life.json`: every input, and after each of them what has changed. `LifeTests.swift` plays
them with `Home`.

Here everybody is called by their key. In a life the same record holds the id of whoever has that key.
"""

from __future__ import annotations

import copy
import hashlib
import hmac
import math
from collections.abc import Callable, Iterator
from typing import Any

from morrow_ontology.model import Ontology

Record = dict[str, Any]
MINUTE, HOUR, DAY = 60, 3600, 86400


def drawn(*what: str) -> float:
    """simulation/numbers.py"""
    digest = hashlib.sha256("\x1f".join(what).encode()).digest()
    return ((int.from_bytes(digest[:8], "big") >> 12) + 0.5) / 4503599627370496.0


def better(visit: str, event: int, first: float, second: float, luck: float) -> str:
    """Who did better in a contest: the same on both phones, whoever works it out. Equals go to the First."""
    came = {side: (1.0 - luck) * well + luck * drawn(visit, str(event), side) for side, well in (("First", first), ("Second", second))}
    return "First" if came["First"] >= came["Second"] else "Second"


def without_nothing(record: Record) -> Record:
    return {key: value for key, value in record.items() if value is not None}


class World:
    def __init__(self, o: Ontology, seal: Callable[[Record, bytes], str], holds_together: Callable[[Record], bool], **it: Any) -> None:
        self.o, self.seal, self.holds_together = o, seal, holds_together
        self.key, self.secret, self.run = it["worldKey"], it["secret"], it["run"]
        self.home, self.pet, self.sees = it["homeKey"], it["pet"], it.get("seenLevels") or {}
        self.rules = o.entry("WorldRules_Standard")
        self.now = 0
        self.waiting: list[Record] = []  # inputs of a visit that hasn't begun here
        self.visits: dict[str, Record] = {}
        self.playing: Record | None = None
        self.just_over: list[Record] = []  # what ended at the boundary this step began with
        self.occurrences: list[Record] = []
        self.after_effects: list[Record] = []
        self.lineages: dict[str, Record] = {self.pet: {"geneticOrigin": self.pet, "foundedIn": self.key}}
        self.ours = {self.pet}  # all who live here or ever did
        self.outsiders: set[str] = set()
        self.last_seen: dict[str, Record] = {}
        self.passing: dict[str, int] = {}
        self.came: dict[str, int] = {}  # by whom from elsewhere: the serial of the last visit on which they came
        self.relations: dict[str, Record] = {}
        self.pairings: dict[str, Record] = {}
        self.settled: list[Record] = []
        self.deliveries: list[Record] = []
        self.eggs: dict[str, Record] = {}

    # ---- Time ----

    def lives(self, until: int) -> None:
        """Every boundary before that second, as far as visits need any."""
        while self.now < until:
            at = until
            if self.playing or self.just_over:
                at = min(until, (self.now // MINUTE + 1) * MINUTE, self.playing["endSecond"] if self.playing else until)
            self.across(self.now, at)
            self.now = at
            if at < until:
                self.resolve()

    def takes(self, second: int, payload: Record, room: bool = True) -> list[Record]:
        """One input at its second: first Receiving, then Resolving. What is said may only be told once all of it is saved."""
        self.lives(second)
        self.room = room
        said = self.receive(payload)
        self.resolve()
        return said

    def receive(self, p: Record) -> list[Record]:
        """Every input is known by the one field that only it has."""
        by = {
            "introduces": self.meet,
            "bringsAlong": self.thing_brought,
            "shares": self.visit_event,
            "bondOf": self.bond_told,
            "endsVisit": self.visit_ends,
            "approves": self.approval_arrives,
            "claimsChild": self.claim_egg,
        }
        return next(does for field, does in by.items() if field in p)(p) or []

    # ---- 1. Meet ----

    def meet(self, p: Record) -> list[Record]:
        if p["ourRun"] != self.run or p["visitKey"] in self.visits:
            return []
        who = p["introduces"]
        for told in who["lineages"]:
            self.learn(told)
        self.last_seen[who["key"]] = {"lastSeen": who["looks"], "seenSecond": self.now}
        if self.passing.pop(who["key"], None) is not None and lasts(self.relations.get(who["key"], {})):
            others = [key for key, one in self.relations.items() if key != who["key"] and lasts(one) and key not in self.passing]
            if len(others) >= self.rules["partnersAtOnce"]:  # it has found somebody else meanwhile, and keeps that one
                self.comes_to(self.relations[who["key"]], self.relations[who["key"]]["bondTurns"] + 1, self.now)
        serial = self.came[who["key"]] = len(self.visits) + 1
        kept = ("visitKey", "ourPet", "ourSide", "theirHomeKey", "theirWorldKey", "theirBranch", "commonRules", "happensIn")
        visit = {key: p[key] for key in kept} | {"guest": who["key"], "ourHomeKey": self.home, "startSecond": self.now}
        self.visits[p["visitKey"]] = visit | {"serial": serial, "events": {}, "eventsPlayed": 0, "thingsBrought": {}}

        # Every yes that was ever given them is said again, and how it is between every two who ever were partners.
        said = [self.our_yes(one) for one in self.pairings.values() if p["theirWorldKey"] in worlds(one) and p["theirWorldKey"] != self.key]
        for other, two in sorted(self.relations.items()):
            if two.get("bondTurns") and other.split("/")[0] == p["theirWorldKey"]:
                said.append({"visitKey": p["visitKey"], "bondOf": self.pet, "bondWith": other, "bondTurns": two["bondTurns"]})

        # What got here before its visit had begun.
        waited, self.waiting = self.waiting, []
        for one in waited:
            said += self.receive(one)
        return said

    def learn(self, told: Record) -> None:
        """What was learned first stays, what was missing is filled in, and whoever is told of in two ways is disputed for good."""
        key = told["key"]
        if key not in self.lineages and key != self.pet:
            self.outsiders.add(key)
        known = self.lineages.setdefault(key, {})
        before, after = descent(known), descent(told)
        origins = [one.get("geneticOrigin") or (key if "foundedIn" in one else None) for one in (known, told)]
        differs = (before and after and before != after) or (None not in origins and origins[0] != origins[1])
        origin = origins[0] or origins[1]
        if origin:
            known["geneticOrigin"] = origin
        if not before:
            known |= {name: told[name] for name in ("firstParentKey", "secondParentKey", "foundedIn") if name in told}
        if differs or told.get("disputed"):
            known["disputed"] = True

    # ---- 2. ThingBrought ----

    def thing_brought(self, p: Record) -> None:
        visit, thing = self.visits.get(p["visitKey"]), p["bringsAlong"]
        if visit is None:
            self.waiting.append(p)
        elif thing["thingNumber"] not in visit["thingsBrought"]:
            taken_for = p.get("ourThing") or f"a ThingAbroad for thing {thing['thingNumber']} of {p['visitKey']}"
            visit["thingsBrought"][thing["thingNumber"]] = {"bringsAlong": thing, "takenFor": taken_for}

    # ---- 3. VisitEvent ----

    def visit_event(self, p: Record) -> None:
        visit, event = self.visits.get(p["visitKey"]), p["shares"]
        if visit is None:
            self.waiting.append(p)
        elif event["eventNumber"] not in visit["events"]:
            visit["events"][event["eventNumber"]] = event
            if p.get("seenLevels"):
                before = self.last_seen[visit["guest"]]["lastSeen"]
                levels = {one["quantity"]: one for one in (*before.get("seenLevels", ()), *p["seenLevels"])}
                looks = before | {"seenLevels": [levels[name] for name in sorted(levels)]}
                self.last_seen[visit["guest"]] = {"lastSeen": looks, "seenSecond": self.now}

    def resolve(self) -> None:
        """Ends what is over, and begins whatever is next: one at a time in a world, in the order of the visits and of their events."""
        if self.playing and self.playing["endSecond"] <= self.now:
            self.end(self.playing, self.playing["startSecond"])
            self.playing = None
        self.after_effects = [one for one in self.after_effects if one["endSecond"] > self.now]
        while self.playing is None:
            found = self.next_to_play()
            if found is None:
                return
            visit, event = found
            visit["eventsPlayed"] += 1
            one = {"visitKey": visit["visitKey"], "eventNumber": event["eventNumber"], "action": event["played"]}
            one |= {"participants": self.participants(visit, event), "howWell": self.how_well(visit, event)}
            if event["outcome"] in ("Completed", "Interrupted") and event["lastedSeconds"] > 0:
                self.playing = without_nothing(one) | {"startSecond": self.now, "endSecond": self.now + event["lastedSeconds"]}
            else:
                self.end(one, None)

    def next_to_play(self) -> tuple[Record, Record] | None:
        for visit in self.visits.values():
            event = visit["events"].get(visit["eventsPlayed"] + 1)
            if event and (event.get("withThing") is None or event["withThing"] in visit["thingsBrought"]):
                return visit, event
        return None

    def participants(self, visit: Record, event: Record) -> Record:
        """Sides become those who are meant here."""
        two = (visit["ourPet"], visit["guest"]) if event["doneBy"] == visit["ourSide"] else (visit["guest"], visit["ourPet"])
        thing = visit["thingsBrought"][event["withThing"]]["takenFor"] if event.get("withThing") else None
        return without_nothing({"doer": two[0], "other": two[1], "thing": thing})

    def how_well(self, visit: Record, event: Record) -> float | None:
        """Only how our own player did. What the guest's did is the other world's affair."""
        return next((one.get("howWell") for one in event.get("howTheyDid", ()) if one["whichSide"] == visit["ourSide"]), None)

    def end(self, one: Record, began: int | None) -> None:
        visit = self.visits[one["visitKey"]]
        event = visit["events"][one["eventNumber"]]
        done = {"event": one["action"], "participants": one["participants"], "outcome": event["outcome"], "second": self.now}
        done |= without_nothing({"startSecond": began})
        if event.get("didBetter"):
            ours_won = event["didBetter"] == visit["ourSide"]
            order = [visit["ourPet"], visit["guest"]] if ours_won else [visit["guest"], visit["ourPet"]]
            done["standings"] = [{"contestant": who, "rank": rank} for rank, who in enumerate(order, 1)]
            for emission in self.o.entry(one["action"])["emits"]:
                if emission["to"] == ("Best" if ours_won else "Rest"):
                    after = {"signal": emission["signal"], "level": emission["level"], "receiver": visit["ourPet"]}
                    self.after_effects.append(after | {"endSecond": self.now + int(emission["afterSeconds"])})
        self.occurrences.append(done)
        if event.get("bondTurns") and event["outcome"] == "Completed":
            self.just_over.append({"with": visit["guest"], "turns": event["bondTurns"]})

    def receives(self, one: Record) -> Record:
        """Surrounding: what our pet and our own thing get of it in every step. The guest and a friend's thing get theirs in their world."""
        found: Record = {}
        roles = one["participants"]
        for emission in self.o.entry(one["action"])["emits"]:
            who = roles.get(emission["to"].lower())
            if (
                emission["afterSeconds"] is not None
                or who is None
                or who == roles_of_guest(roles, self.pet)
                or who.startswith("a ThingAbroad")
            ):
                continue
            level = emission["level"]
            for factor in emission["scaledBy"]:
                if factor.cls.name == "HowWellFactor":
                    level *= one.get("howWell", factor["howWellOr"])
                else:
                    level *= self.level_of(roles[factor["of"].lower()], factor["quantity"])
            found.setdefault(who, {})[emission["signal"]] = max(level, found.get(who, {}).get(emission["signal"], 0.0))
        return {who: dict(sorted(signals.items())) for who, signals in found.items()}

    def level_of(self, who: str, quantity: str) -> float:
        """Of a guest only what it showed, and what it didn't show is 0."""
        if who == self.pet:
            return self.sees.get(quantity, 0.0)
        shown = self.last_seen[who]["lastSeen"].get("seenLevels", ())
        return next((one["level"] for one in shown if one["quantity"] == quantity), 0.0)

    def across(self, start: int, end: int) -> None:
        """Learning, as far as it writes Relations (section 9, Between two)."""
        if self.playing:
            roles, guest = self.playing["participants"], roles_of_guest(self.playing["participants"], self.pet)
            makes_up = 0.0
            for name, level in self.receives(self.playing).get(self.pet, {}).items():
                makes_up = max(makes_up, level * (self.o.entry(name)["makesUpForHours"] or 0.0))
            if makes_up and guest in roles.values():
                two = self.relations.setdefault(guest, {"metSecond": end, "apartSecond": end})
                made_up = math.floor(makes_up * (end - start) / MINUTE * HOUR + 0.5)
                two |= {"togetherSecond": end, "apartSecond": min(end, two["apartSecond"] + made_up)}
        for over in self.just_over:
            two = self.relations.setdefault(over["with"], {"metSecond": end, "apartSecond": end, "togetherSecond": end})
            if over["turns"] > two.get("bondTurns", 0):
                if over["turns"] % 2:
                    two["togetherSecond"] = end
                self.comes_to(two, over["turns"], start)
        self.just_over = []
        for key, two in self.relations.items():
            if two.get("bondTurns", 0) % 2 and key not in self.passing and end - two["togetherSecond"] >= self.rules["bondsKeptDays"] * DAY:
                self.comes_to(two, two["bondTurns"] + 1, end)

    # ---- 4. BondTold ----

    def bond_told(self, p: Record) -> list[Record]:
        visit, theirs, ours = self.visits.get(p["visitKey"]), p["bondOf"], p["bondWith"]
        if visit is None:
            self.waiting.append(p)
            return []
        if ours not in self.ours or theirs in self.ours:
            return []
        if theirs not in self.lineages:
            self.outsiders.add(theirs)
            self.lineages[theirs] = {}
        if p.get("hasDied") and self.came.get(theirs, 0) < visit["serial"]:
            self.passing.setdefault(theirs, self.now)
        if p["bondTurns"] <= self.relations.get(theirs, {}).get("bondTurns", 0):
            return []
        two = self.relations.setdefault(theirs, {"metSecond": self.now, "togetherSecond": self.now, "apartSecond": self.now})
        begins = p["bondTurns"] % 2 == 1 and not lasts(two)
        self.comes_to(two, p["bondTurns"], self.now)
        if begins:
            two |= {"togetherSecond": self.now, "apartSecond": self.now}
        others = [key for key, one in self.relations.items() if key != theirs and lasts(one) and key not in self.passing]
        if p["bondTurns"] % 2 == 0 or len(others) < self.rules["partnersAtOnce"]:
            return []
        self.comes_to(two, p["bondTurns"] + 1, self.now)  # one too many: the one it has by now stays
        return [{"visitKey": p["visitKey"], "bondOf": ours, "bondWith": theirs, "bondTurns": two["bondTurns"]}]

    def comes_to(self, two: Record, turns: int, second: int) -> None:
        bonds = [dict(one) for one in two.get("bonds", ())]
        if turns % 2 and not lasts(two):
            bonds.append({"startSecond": second})
        elif not turns % 2 and lasts(two):
            bonds[-1]["endedSecond"] = second
        two |= {"bondTurns": turns} | ({"bonds": bonds} if bonds else {})

    # ---- 5. VisitEnds ----

    def visit_ends(self, p: Record) -> None:
        visit = self.visits.get(p["endsVisit"])
        if visit is None:
            self.waiting.append(p)
        elif "endedSecond" not in visit:
            visit["endedSecond"] = self.now

    def goes_on(self, second: int, run: str) -> None:
        """From a save, whichever that is: in a run of its own, and whatever visit was under way is over."""
        self.lives(second)
        self.run = run
        for key in self.visits:
            self.visit_ends({"endsVisit": key})

    # ---- 6. ApprovalArrives ----

    def approval_arrives(self, p: Record) -> list[Record]:
        """Only once all is settled between the two homes, and so with our own seal. The rest of the table is in tools/tests/homes.py."""
        pairing = p["approves"]
        mine, theirs = sides(pairing, self.key)
        known = self.pairings.get(pairing["pairingKey"])
        if known is None and not hmac.compare_digest(p.get("returnsSeal") or "", self.seal(pairing, self.secret)):
            return [{"refuses": theirs["offerKey"]}] if self.holds_together(pairing) else []
        if known is None:
            self.pairings[pairing["pairingKey"]] = pairing
        elif known != pairing:
            return []
        if not any(one["offerKey"] == mine["offerKey"] and one["became"] == "Final" for one in self.settled):
            self.settled.append({"offerKey": mine["offerKey"], "became": "Final", "second": self.now, "seal": p["seal"]})
        return []

    def our_yes(self, pairing: Record) -> Record:
        mine, _ = sides(pairing, self.key)
        returns = next((one["seal"] for one in self.settled if one["offerKey"] == mine["offerKey"] and one["became"] == "Final"), None)
        return without_nothing({"approves": pairing["pairingKey"], "seal": self.seal(pairing, self.secret), "returnsSeal": returns})

    # ---- 7. ClaimEgg ----

    def claim_egg(self, p: Record) -> None:
        for pairing in self.pairings.values():
            mine, _ = sides(pairing, self.key)
            became = {one["became"] for one in self.settled if one["offerKey"] == mine["offerKey"]}
            child = next(
                (one for one in pairing["children"] if one["childKey"] == p["claimsChild"] and one["forHome"] == mine["homeKey"]), None
            )
            if child is None or "Final" not in became or "Withdrawn" in became or p["claimsChild"] in self.eggs or not self.room:
                continue
            for told in (*pairing["firstSide"]["lineages"], *pairing["secondSide"]["lineages"]):
                self.learn(told)
            key, parents = child["childKey"], [pairing[side]["parentKey"] for side in ("firstSide", "secondSide")]
            self.ours.add(key)
            self.lineages[key] = {"geneticOrigin": child["geneticOrigin"], "firstParentKey": parents[0], "secondParentKey": parents[1]}
            self.deliveries.append({"childKey": key, "child": key, "claimedSecond": self.now})
            self.eggs[key] = {
                "Identity": {"key": key},
                "CreatureKind": {"species": child["species"]},
                "Lineage": dict(self.lineages[key]),
                "Pethood": {"isPet": True},
                "Beginning": {"beganSecond": self.now - round(self.o.entry(child["species"])["foundAtDay"] * DAY)},
                "Whereabouts": {"whereabouts": p["location"]},
                "Genome": {"firstSet": child["firstSet"], "secondSet": child["secondSet"]},
            }

    # ---- To look at ----

    def looks(self) -> Record:
        """Every component that visits write, and what goes on. Lists are in the order of what tells their records apart."""
        visits = []
        for one in self.visits.values():
            things = [one["thingsBrought"][number] for number in sorted(one["thingsBrought"])]
            visits.append(one | {"events": [one["events"][number] for number in sorted(one["events"])], "thingsBrought": things})
        goes_on = {"receives": self.receives(self.playing)} if self.playing else {}
        return copy.deepcopy(
            {
                "waiting": len(self.waiting),
                "Visits": {"visits": visits, "playing": self.playing and self.playing | goes_on},
                "Outsider": {
                    key: without_nothing(
                        {
                            "Lineage": self.lineages[key],
                            "LastSeen": self.last_seen.get(key),
                            "Passing": key in self.passing and self.passing[key] or None,
                        }
                    )
                    for key in sorted(self.outsiders)
                },
                "Relations": dict(sorted(self.relations.items())),
                "Occurrences": self.occurrences,
                "AfterEffects": self.after_effects,
                "Pairings": sorted(self.pairings),
                "Settled": self.settled,
                "Deliveries": self.deliveries,
                "Creature": self.eggs,
            }
        )


def lasts(two: Record) -> bool:
    return two.get("bondTurns", 0) % 2 == 1


def roles_of_guest(roles: Record, pet: str) -> str:
    return roles["other"] if roles["doer"] == pet else roles["doer"]


def descent(told: Record) -> set[str] | None:
    """Its parents, nobody for a founder, and None when that isn't said."""
    return {told["firstParentKey"], told["secondParentKey"]} if "firstParentKey" in told else {"founder"} if "foundedIn" in told else None


def worlds(pairing: Record) -> set[str]:
    return {pairing["firstSide"]["worldKey"], pairing["secondSide"]["worldKey"]}


def sides(pairing: Record, world: str) -> tuple[Record, Record]:
    one, other = pairing["firstSide"], pairing["secondSide"]
    return (one, other) if one["worldKey"] == world else (other, one)


# =============================================================================
# Three histories
# =============================================================================


class Telling:
    """Writes down every input with what changes by it."""

    def __init__(self, tells: str, world: World, named: dict[int, str] | None = None) -> None:
        self.world, self.steps, self.before, self.named = world, [], world.looks(), named or {}
        given = {"worldKey": world.key, "secret": world.secret.hex(), "run": world.run, "homeKey": world.home, "pet": world.pet}
        self.told = {"tells": tells, "world": given | {"seenLevels": world.sees}, "steps": self.steps}

    def note(self, step: Record) -> None:
        now = self.world.looks()
        self.steps.append(step | {"then": {name: value for name, value in now.items() if value != self.before[name]}})
        self.before = now

    def takes(self, why: str, second: int, payload: Record, room: bool = True) -> None:
        said = self.world.takes(second, payload, room)
        written = {key: self.named.get(id(value), value) for key, value in payload.items()}
        self.note(
            {"why": why, "second": second, "payload": written} | ({} if room else {"hasRoom": False}) | ({"says": said} if said else {})
        )

    def waits(self, why: str, second: int) -> None:
        """Nobody asks for anything, and that boundary is looked at."""
        self.world.lives(second)
        self.world.resolve()
        self.note({"why": why, "second": second})

    def goes_on(self, why: str, second: int, run: str) -> None:
        self.world.goes_on(second, run)
        self.world.resolve()
        self.note({"why": why, "second": second, "goesOnInRun": run})


def cases(
    o: Ontology, pairing: Record, secret: bytes, seal: Callable[[Record, bytes], str], holds_together: Callable[[Record], bool]
) -> Iterator[Record]:
    def world(**it: Any) -> World:
        return World(o, seal, holds_together, run="run-1", **it)

    pip = {"worldKey": "alder", "secret": secret, "homeKey": "alder/1/2", "pet": "alder/1/5", "seenLevels": {"Trait_Tumbling": 0.5}}

    def meet(visit: str, guest: str = "birch/1/5", name: str = "Bramble", run: str = "run-1", **more: Any) -> Record:
        introduces = {"key": guest, "looks": {"nameShown": name, "species": "Species_Morrow"}}
        introduces["lineages"] = [{"key": guest, "geneticOrigin": guest, "foundedIn": guest.split("/")[0]}]
        their = {"theirWorldKey": guest.split("/")[0], "theirBranch": "1", "theirHomeKey": f"{guest.split('/')[0]}/1/2"}
        ours = {"ourPet": "alder/1/5", "ourSide": "First", "ourRun": run, "commonRules": 1, "happensIn": "the clearing"}
        return {"visitKey": visit, **ours, **their, "introduces": introduces | more}

    def event(visit: str, number: int, played: str, by: str, in_: int, lasted: int, outcome: str = "Completed", **more: Any) -> Record:
        shares = {
            "eventNumber": number,
            "played": f"Action_{played}",
            "doneBy": by,
            "outcome": outcome,
            "secondsIn": in_,
            "lastedSeconds": lasted,
        }
        beside = {"seenLevels": more.pop("seenLevels")} if "seenLevels" in more else {}
        return {"visitKey": visit, "shares": shares | more, **beside}

    # ---- An egg ----

    mine, theirs = pairing["firstSide"], pairing["secondSide"]
    damaged = copy.deepcopy(pairing)
    damaged["children"][0]["geneticOrigin"] += "0"
    egg = world(worldKey=mine["worldKey"], secret=secret, homeKey=mine["homeKey"], pet=mine["parentKey"])
    t = Telling("Two homes have agreed on an egg, and it comes, once.", egg, {id(pairing): "agreed", id(damaged): "damaged"})
    their_seal, our_seal, place = seal(pairing, bytes(range(32, 64))), seal(pairing, secret), {"inPlace": "the clearing"}
    ours, other = (next(c["childKey"] for c in pairing["children"] if c["forHome"] == side["homeKey"]) for side in (mine, theirs))
    t.takes(
        "A yes without our own seal proves nothing to a world that has never heard of it.", 120, {"approves": pairing, "seal": their_seal}
    )
    t.takes("Of a damaged one nobody knows what it said.", 180, {"approves": damaged, "seal": their_seal, "returnsSeal": our_seal})
    yes = {"approves": pairing, "seal": their_seal, "returnsSeal": our_seal}
    t.takes("With it the pairing is here, and our offer in it is Final.", 240, yes)
    t.takes("Twice is once.", 300, yes)
    t.takes("The other child is for the other home.", 360, {"claimsChild": other, "location": place})
    t.takes("There is no room. It waits.", 420, {"claimsChild": ours, "location": place}, room=False)
    t.takes(
        "Now there is, and the egg begins. The friend's pet becomes an Outsider as its parent.",
        480,
        {"claimsChild": ours, "location": place},
    )
    t.takes("It is claimed already.", 540, {"claimsChild": ours, "location": place})
    yield t.told | {"pairings": {"agreed": pairing, "damaged": damaged}}

    # ---- Two play ----

    visit, luck = "alder-7c+birch-19", o.entry("Action_Race")["contest"]["luck"]
    did = [{"whichSide": "First", "didWell": 0.45}, {"whichSide": "Second", "howWell": 0.9, "didWell": 0.52}]
    ball = {
        "thingNumber": 1,
        "broughtKind": "ThingKind_Ball",
        "broughtBySide": "First",
        "seenLevels": [{"quantity": "State_Intact", "level": 0.8}],
    }
    stick = {"thingNumber": 2, "broughtKind": "ThingKind_Ball", "broughtBySide": "Second"}
    t = Telling("Bramble comes to visit, and the two play, whatever order the phones tell it in.", world(**pip))
    romp = event(visit, 1, "Romp", "First", 30, 600, seenLevels=[{"quantity": "State_Tiredness", "level": 0.2}])
    t.takes("It is here before its visit has begun, and waits.", 2592000, romp)
    t.takes("This visit is with another run of the app, and never begins.", 2592030, meet("alder-00+birch-01", run="run-0"))
    begins = meet(visit)
    t.takes("The visit begins. Bramble is an Outsider from now on, and the romp is played at once.", 2592060, begins)
    t.takes("The same visit does nothing.", 2592090, begins)
    chase = event(visit, 2, "ChaseTogether", "Second", 700, 300, withThing=1, howTheyDid=[{"whichSide": "First", "howWell": 0.8}])
    t.takes("It came before the romp is over, and its ball isn't here yet.", 2592200, chase)
    t.waits("The romp is over. The chase still waits for the ball.", 2592660)
    t.takes(
        "Our ball. The chase begins, and our player had played it well.",
        2592700,
        {"visitKey": visit, "ourThing": "our ball", "bringsAlong": ball},
    )
    race = event(visit, 4, "Race", "First", 1100, 60, didBetter=better(visit, 4, 0.45, 0.52, luck), howTheyDid=did)
    t.takes("The fourth is here before the third, and waits.", 2592800, race)
    t.takes("The same again does nothing.", 2592810, race)
    t.waits("The chase is over, and nothing can begin.", 2593000)
    tumble = event(visit, 3, "Romp", "Second", 1050, 0, "Declined")
    t.takes("Nobody wanted the third. It is noted, and the race begins in the same second.", 2593020, tumble)
    t.takes("They part in the middle of it. What was agreed on is played to its end.", 2593050, {"endsVisit": visit})
    t.waits("Who did better had been worked out on both phones.", 2593080)
    t.takes("Their ball, told after the visit.", 2593100, {"visitKey": visit, "bringsAlong": stick})
    late = event(visit, 5, "ChaseTogether", "First", 1200, 45, "Interrupted", withThing=2)
    t.takes("So is the last they did. It was broken off, and counts for as long as it went on.", 2593110, late)
    t.waits("And is over.", 2593155)
    second = "alder-e2+birch-54"
    t.takes("A month later Bramble has another name. It is the same one.", 5184000, meet(second, name="Sir Bramble the Bold"))
    shown = [{"quantity": "Trait_Tumbling", "level": 0.9}]
    t.takes("It can do something by now. Pip watches.", 5184060, event(second, 1, "Tumble", "Second", 30, 10, seenLevels=shown))
    t.takes("Pip does it, as well as it can.", 5184120, event(second, 2, "Tumble", "First", 90, 10))
    t.takes("Three minutes of a romp make up for three of the thirty days.", 5184180, event(second, 3, "Romp", "Second", 150, 180))
    t.waits("It still misses it, only less.", 5184360)
    t.goes_on("The app dies, and goes on from its save in another run.", 5184420, "run-2")
    yield t.told

    # ---- A promise ----

    first, second, third, fourth = "alder-10+birch-10", "alder-20+birch-20", "alder-30+cedar-30", "alder-40+birch-40"
    t = Telling("Pip and Bramble promise themselves to each other, and homes tell each other what became of it.", world(**pip))

    def told(visit: str, of: str, turns: int, **more: Any) -> Record:
        return {"visitKey": visit, "bondOf": of, "bondWith": "alder/1/5", "bondTurns": turns, **more}

    t.takes("The first visit.", 2592000, meet(first))
    t.takes("They promise it, and that is their first turn.", 2592060, event(first, 1, "PromiseEachOther", "First", 30, 120, bondTurns=1))
    t.waits("Learning has written it at the end of the step after it was over.", 2592240)
    t.takes("They part.", 2592300, {"endsVisit": first})
    t.takes("Somebody else comes, whose home says that it was a partner of Pip, too.", 2600000, meet(third, "cedar/1/5", "Moss"))
    t.takes("That would be one too many. The one it has by now stays, and the other home hears so.", 2600000, told(third, "cedar/1/5", 1))
    t.takes("They part.", 2600060, {"endsVisit": third})
    t.takes("It is here before its visit has begun, and waits.", 2700000, told(second, "birch/1/5", 2))
    t.takes("The bond had ended, says the home of Bramble, whose sister comes.", 2700060, meet(second, "birch/1/9", "Fern"))
    t.takes(
        "A lower number does nothing, but that one has died counts whatever the number is.",
        2700120,
        told(second, "birch/1/5", 1, hasDied=True),
    )
    t.takes("They part.", 2700180, {"endsVisit": second})
    t.takes("Bramble comes, alive: somebody has gone on from an older save. It is taken back.", 2800020, meet(fourth))
    t.takes("An old word of a death does nothing any more.", 2800080, told(second, "birch/1/5", 2, hasDied=True))
    yield t.told
