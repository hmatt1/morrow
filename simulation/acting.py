"""Resolving: ends what is over, takes out what is gone, and lets begin what somebody wants (section 8)."""

from __future__ import annotations

import math
from typing import Any

from .book import Entry
from .feeling import given, make_things, receivers
from .numbers import between
from .rules import Look, Roles, Rules
from .world import NOTHING, WORLD, Handle


def lasts(rules: Rules, look: Look, e: Entry, doer: int, roles: Roles) -> tuple[int, int]:
    """How long an action takes this doer, at least and at most. With a guest nothing takes long (section 12)."""
    least, most = e["shortestSeconds"], e["longestSeconds"]
    if e["durationScaledBy"]:
        share = look.product(rules.factors(e["durationScaledBy"]), doer, roles)
        least, most = max(1, math.ceil(least * share)), max(1, math.ceil(most * share))
    if any(look.classes.get(roles.get(role)) == "Outsider" for role in ("doer", "other")):
        most = min(most, rules.world["longestOnVisitSeconds"])
    return min(least, most), most


def ways_from(look: Look, rules: Rules, here: int) -> dict[int, int]:
    """Every place of the same home that can be got to, and the seconds that takes before anybody's own way of going counts."""
    homes = look.t["PartOfHome"]
    mine = [place for place in look.h.world.ids("Place") if homes[place] == homes[here]]
    passages = [(key, one) for key, one in sorted(look.h.singleton("Passages").items()) if key[0] in mine]
    if not passages:
        return {place: 0 if place == here else rules.world["travelSeconds"] for place in mine}
    # A way that isn't there at this hour is shut, however open it was left.
    passages = [(key, one) for key, one in passages if one["openness"] > 0.0 and look.is_there(one["passageKind"])]
    far = {here: 0}
    while True:  # there are only a few places, so going on until nothing gets shorter is quick
        nearer = {}
        for (one, other), passage in passages:
            takes = rules.book[passage["passageKind"]]["travelSeconds"]
            for a, b in ((one, other), (other, one)):
                if a in far and far[a] + takes < nearer.get(b, far.get(b, math.inf)):
                    nearer[b] = far[a] + takes
        if not nearer:
            return dict(sorted(far.items()))
        far |= nearer


def is_kind_of_other(look: Look, e: Entry, other: int) -> bool:
    """Whether somebody is one of those an action can be done to or with."""
    sort = look.classes.get(other)
    if sort == "Creature":
        return look.phase(other) in e["otherIs"]
    return sort == "Caretaker" and "Caretaker" in e["otherIs"]


def goes_to_other(e: Entry) -> bool:
    """Whether an action takes its doer to its Other, as another one takes it to a place. Then they needn't be in one place to begin with.
    Section 8."""
    return e["moves"] is not None and e["moves"]["what"] == "DoerToOther"


def elsewhere(look: Look, one: int | None, other: int | None) -> bool:
    """Whether two places are there, and in two homes."""
    return one is not None and other is not None and look.t["PartOfHome"][one] != look.t["PartOfHome"][other]


def lets_in(h: Handle, rules: Rules, second: int, home: int) -> bool:
    """Whether a home's policy passes, with everybody where they are just now."""
    policy = h.t["HomePolicy"][home] or rules.book[h.t["HomeKind"][home]]["policy"]
    return Look(rules, h, second).passes(rules.tests(rules.book[policy]["admitWhen"]), home)


def affords(look: Look, eid: int, wanted: list[str]) -> bool:
    return not wanted or set(wanted) <= set(look.book[look.kind_of(eid)]["offersAffordance"])


def taken_by(look: Look, thing: int) -> set[int]:
    """Who is using a thing so that nobody else can: an exclusive activity names it."""
    found = set()
    for agent in (*look.h.world.alive("Creature"), *look.h.world.ids("Caretaker")):
        doing = look.t["CurrentActivity"][agent]
        if (
            doing
            and look.book[doing["action"]]["exclusive"]
            and thing in (doing["participants"].get("thing"), doing["participants"].get("tool"))
        ):
            found.add(agent)
    # What a player has in their hand is theirs for as long.
    holder = (look.t["Whereabouts"][thing] or NOTHING).get("heldBy") if look.classes.get(thing) == "Thing" else None
    if holder is not None and look.classes[holder] == "Caretaker":
        found.add(holder)
    return found


def occupied_by(look: Look, who: int, at_home: bool = False) -> dict[str, Any] | None:
    """What somebody is doing with a creature that takes all of it: being held, fed or romped with. What it does on a visit does as well,
    whatever that is and whoever began it, unless only those at home are asked about."""
    t, world = look.t, look.h.world
    playing = look.h.singleton("Visits")["playing"]
    if playing and not at_home and who in (playing["participants"]["doer"], playing["participants"]["other"]):
        return playing
    for agent in (*world.ids("Caretaker"), *world.alive("Creature")):
        doing = [t["CurrentActivity"][agent]] if t["CurrentActivity"][agent] else []
        if world.classes[agent] == "Caretaker":
            doing += t["Emergencies"][agent].values()
        for one in doing:
            roles = one["participants"]
            if look.book[one["action"]]["occupiesOther"] and (roles.get("other") == who or who in (roles.get("rivals") or ())):
                return one
    return None


def is_withheld(look: Look, e: Entry, other: int) -> bool:
    """Whether an action would make something worse that can kill, and that the player has seen (section 13)."""
    for ailment in look.t["Ailments"][other].values():
        if ailment.get("playerSawSecond") is not None and ailment.get("endedSecond") is None:
            if e["@name"] in look.book.data["withheld"][ailment["illness"]]:
                return True
    return False


def worsens(look: Look, e: Entry, doer: int, other: int | None, where: int | None) -> bool:
    """Whether nobody can do something because of somebody it would make worse: its Other, or whoever is near."""
    if e["@name"] not in look.rules.withheld:
        return False
    for who in look.h.world.alive("Creature"):
        if who == other or (who != doer and where is not None and look.h.place_of(who) == where):
            if is_withheld(look, e, who):
                return True
    return False


def are_kin(look: Look, one: int, other: int, within: int) -> bool:
    """Whether two are kin, or whether that isn't known, which counts like it."""
    return related(look, one, other, within) is not False


def related(look: Look, one: int, other: int, within: int) -> bool | None:
    """Whether two share a key or a genetic origin that few generations back, or None when that isn't known (section 12, Kinship). Whose
    parents the last of them are makes no difference any more, and whoever is disputed has none that are known."""

    def line(who: int) -> tuple[set[str], bool]:
        found, known, generation = set(), True, [who]
        for back in range(within + 1):
            before = []
            for each in generation:
                lineage = look.t["Lineage"][each]
                origin, descent = lineage.get("geneticOrigin"), None if lineage.get("disputed") else lineage.get("descent")
                found |= {look.t["Identity"][each], origin} - {None}
                known = known and origin is not None and not lineage.get("disputed") and (descent is not None or back == within)
                before += [descent[name] for name in ("firstParent", "secondParent") if (descent or NOTHING).get(name) is not None]
            generation = before
        return found, known

    mine, theirs = line(one), line(other)
    return True if mine[0] & theirs[0] else False if mine[1] and theirs[1] else None


def comes_to(two: dict[str, Any], turns: int, second: int) -> dict[str, Any]:
    """What is between two once a bond of theirs has come to that turn (section 9, Which turn it is). One that lasts goes on when the number
    is odd again, and when it is even and none lasts there is only the number."""
    bonds, lasts = list(two.get("bonds") or ()), (two.get("bondTurns") or 0) % 2 == 1
    if turns % 2 and not lasts:
        bonds.append({"startSecond": second})
    elif not turns % 2 and lasts:
        bonds[-1] = {**bonds[-1], "endedSecond": second}
    return {**two, "bondTurns": turns, **({"bonds": bonds} if bonds else {})}


def has_room_for_a_partner(look: Look, who: int) -> bool:
    lasting = [whom for whom in look.t["Relations"].get(who) or () if look.bond_of(who, whom)]
    return len(lasting) < look.rules.world["partnersAtOnce"]


class Resolving:
    def __init__(self, h: Handle, rules: Rules, second: int) -> None:
        self.h, self.t, self.rules, self.book, self.second = h, h.t, rules, rules.book, second
        self.look = Look(rules, h, second)

    def run(self) -> None:
        self.end_what_is_over()
        self.take_out_what_is_gone()
        self.play()
        self.settle()
        self.take_out_what_is_gone()  # and what was used up as something began
        self.end_what_was_worn()

    # ---- Ending ----

    def end_what_was_worn(self) -> None:
        """What somebody was wrapped in does nothing for them any more once they don't have it, whoever took it off (section 8, moves)."""
        every = self.h.singleton("AfterEffects")

        def is_off(one: dict[str, Any]) -> bool:
            moves, roles = self.book[one["action"]]["moves"], one["participants"]
            if moves is None or moves["what"] != "ThingToOther" or self.h.world.classes[roles["other"]] != "Creature":
                return False
            if self.h.world.classes[roles["thing"]] != "Thing" or one["receiver"] not in (roles["other"], roles["thing"]):
                return False
            return (self.t["Whereabouts"][roles["thing"]] or NOTHING).get("heldBy") != roles["other"]

        if any(map(is_off, every.values())):
            self.h.write("AfterEffects", WORLD, {key: one for key, one in every.items() if not is_off(one)})

    def under_way(self) -> list[tuple[int, dict[str, Any], bool]]:
        """Everything anybody is doing: who, what, and whether it is an emergency, in the order it began."""
        found = []
        for agent in (*self.h.world.ids("Creature"), *self.h.world.ids("Caretaker")):
            if self.t["CurrentActivity"][agent]:
                found.append((agent, self.t["CurrentActivity"][agent], False))
            if self.h.world.classes[agent] == "Caretaker":
                found += [(agent, one, True) for one in self.t["Emergencies"][agent].values()]
        return sorted(found, key=lambda one: one[1]["serial"])

    def end_what_is_over(self) -> None:
        for agent, activity, emergency in self.under_way():
            self.end_playing(activity["serial"])
            verdict = self.verdict(agent, activity, emergency)
            if verdict:
                self.end(agent, activity, emergency, *verdict)
        self.end_playing()
        for _, activity, emergency in self.under_way():
            if emergency and activity["startSecond"] == self.second:
                self.interrupt(activity["participants"]["other"])
        for after in list(self.h.singleton("AfterEffects").values()):
            if after["endSecond"] <= self.second:
                left = {key: one for key, one in self.h.singleton("AfterEffects").items() if key != after["serial"]}
                self.h.write("AfterEffects", WORLD, left)
        occurrences, oldest = self.h.singleton("Occurrences"), self.second - self.rules.world["occurrencesKeptHours"] * 3600
        for key in too_old(occurrences, "second", oldest):
            del occurrences[key]

    def verdict(self, agent: int, activity: dict[str, Any], emergency: bool) -> tuple[str, int] | None:
        """How and when something has ended, or None while it goes on."""
        e, roles, look = self.book[activity["action"]], activity["participants"], self.look
        other = roles.get("other")
        for who in (agent, other):
            died = self.t["Death"].get(who) if who else None
            if died is not None:
                return "Interrupted", died["second"]
        if other is not None and not is_kind_of_other(look, e, other):
            return "Interrupted", self.second
        if self.h.world.classes[agent] == "Creature" and e["during"] not in (look.phase(agent), "Both"):
            return "Interrupted", self.second
        for role in ("thing", "tool"):
            thing = roles.get(role)
            if thing is not None and self.t["Gone"][thing] is not None:
                # It used the thing up if it gives that something, and the thing is past what its kind is gone at.
                gone_when = self.book[self.t["ThingKind"][thing]]["goneWhen"]
                used = any(emission["to"].lower() == role for emission in e["emits"]) and bool(gone_when)
                used = used and look.passes(self.rules.tests(gone_when), thing, {"thing": thing})
                return "Completed" if used else "Interrupted", self.second
        if self.second >= activity["endSecond"]:
            return "Completed", self.second
        here = self.where(agent, roles)
        near = ("thing", "tool") if e["fromAfar"] else ("other", "thing", "tool")
        apart = any(roles.get(role) and self.h.place_of(roles[role]) != here for role in near)
        if any(self.in_a_hand(roles.get(role)) not in (None, agent) for role in ("thing", "tool")):
            return "Interrupted", self.second  # somebody has picked that up
        if not emergency and (apart or self.h.place_of(agent) is None):
            # A caretaker who has gone, or gone to somebody else, has let go: that is as if they had stopped.
            lets_go = self.h.world.classes[agent] == "Caretaker"
            long_enough = self.second - activity["startSecond"] >= lasts(self.rules, look, e, agent, roles)[0]
            return "Completed" if lets_go and long_enough else "Interrupted", self.second
        if worsens(look, e, agent, other, here):
            return "Interrupted", self.second
        if e["endsWhen"] and self.second - activity["startSecond"] >= lasts(self.rules, look, e, agent, roles)[0]:
            if look.passes(self.rules.tests(e["endsWhen"]), agent, {**roles, "place": roles.get("place") or here}):
                return "Completed", self.second
        return None

    def in_a_hand(self, thing: int | None) -> int | None:
        """The caretaker who has a thing in their hand."""
        holder = (self.t["Whereabouts"].get(thing) or NOTHING).get("heldBy") if thing else None
        return holder if holder is not None and self.h.world.classes[holder] == "Caretaker" else None

    def where(self, agent: int, roles: Roles) -> int | None:
        """Where something is done: where its doer is or, when that is a caretaker who has gone, where it was done to somebody."""
        here = self.h.place_of(agent)
        for role in ("other", "thing", "place"):
            if here is None and roles.get(role):
                here = roles["place"] if role == "place" else self.h.place_of(roles[role])
        return here

    def end(self, agent: int, activity: dict[str, Any], emergency: bool, outcome: str, second: int) -> None:
        e, roles = self.book[activity["action"]], activity["participants"]
        here = self.where(agent, roles)
        if emergency:
            self.h.write("Emergencies", agent, {key: one for key, one in self.t["Emergencies"][agent].items() if key != activity["serial"]})
        else:
            self.h.write("CurrentActivity", agent, None)
        standings = None
        if outcome == "Completed":
            standings = self.standings(e, agent, activity) if e["contest"] else None
            self.leave_behind(e, agent, activity, here, standings)
            if e["moves"] and e["moves"]["at"] == "Completion":
                self.move(e, agent, roles)
            self.make(e, agent, roles, "Completion")
            if e["leavesOpen"] is not None:
                self.leave_open(here, roles["place"], e["leavesOpen"])
        self.note(e, roles, outcome, second, activity["startSecond"], here, activity["serial"], standings)

    def stop(self, agent: int) -> None:
        """Whoever wants something else stops what they are doing. It is Completed if it has lasted long enough."""
        activity = self.t["CurrentActivity"][agent]
        if activity:
            shortest, _ = lasts(self.rules, self.look, self.book[activity["action"]], agent, activity["participants"])
            long_enough = self.second - activity["startSecond"] >= shortest
            self.end(agent, activity, False, "Completed" if long_enough else "Interrupted", self.second)

    def interrupt(self, who: int) -> None:
        """Ends what somebody is doing or about to do, and what another creature is doing with it."""
        if self.h.world.classes[who] != "Creature":
            return
        if self.t["CurrentIntent"][who]:
            self.h.write("CurrentIntent", who, None)
        for agent, activity, emergency in self.under_way():
            with_it = activity["participants"].get("other") == who and self.book[activity["action"]]["occupiesOther"]
            if agent == who or (with_it and self.h.world.classes[agent] == "Creature"):
                self.end(agent, activity, emergency, "Interrupted", self.second)

    def note(
        self,
        e: Entry,
        roles: Roles,
        outcome: str,
        second: int,
        start: int | None = None,
        here: int | None = None,
        serial: int | None = None,
        standings: list[dict[str, int]] | None = None,
    ) -> None:
        serial = self.h.serial() if serial is None else serial
        here = self.h.place_of(roles["doer"]) if here is None else here
        record = {
            "serial": serial,
            "event": e["@name"],
            "participants": roles,
            "happensIn": here,
            "startSecond": start,
            "second": second,
            "outcome": outcome,
            "standings": standings,
        }
        self.h.put("Occurrences", serial, record)

    def leave_behind(
        self,
        e: Entry,
        agent: int,
        activity: dict[str, Any],
        here: int | None,
        standings: list[dict[str, int]] | None,
        only: tuple[int | None, ...] | None = None,
    ) -> None:
        """What goes on after something was Completed, with its receiver, its level and its participants fixed now. After a visit that is
        `only` for our own."""
        roles = {**activity["participants"], "place": activity["participants"].get("place") or here}
        for emission in e["emits"]:
            if emission["afterSeconds"] is None:
                continue
            level = given(self.look, self.rules, emission, agent, roles, activity.get("howWell"))
            if level is None:
                continue
            if emission["to"] in ("Best", "Rest"):
                first = [one["contestant"] for one in standings or () if (one["rank"] == 1) == (emission["to"] == "Best")]
                reached = [(who, {**roles, "other": who} if who in (roles.get("rivals") or ()) else roles) for who in first]
            else:
                near = [who for who in self.h.world.alive("Creature") if self.h.place_of(who) == here]
                reached = receivers(emission["to"], roles, near)
            for who, seen in sorted(reached, key=lambda one: one[0]):
                if only is not None and who not in only:
                    continue
                if self.h.world.classes[who] not in ("Creature", "Thing", "Place") or self.t["Gone"].get(who) is not None:
                    continue
                serial = self.h.serial()
                record = {
                    "serial": serial,
                    "signal": emission["signal"],
                    "level": level,
                    "receiver": who,
                    "action": e["@name"],
                    "participants": seen,
                    "endSecond": self.second + emission["afterSeconds"],
                    "dimensionsUsed": self.rules.used_in(emission),
                }
                self.h.write("AfterEffects", WORLD, {**self.h.singleton("AfterEffects"), serial: record})

    def standings(self, e: Entry, agent: int, activity: dict[str, Any]) -> list[dict[str, int]]:
        """Who did how well in a contest (section 8, Who does better)."""
        roles, contest = activity["participants"], e["contest"]
        in_it = [
            who for who in (agent, roles.get("other"), *(roles.get("rivals") or ())) if who and self.h.world.classes[who] == "Creature"
        ]
        did = []
        for who in sorted(set(in_it)):
            played = activity.get("howWell") if who == roles.get("other") and self.h.world.classes[agent] == "Caretaker" else None
            chance = self.h.chance(who, "does better", activity["serial"])
            well = self.look.product(self.rules.factors(contest["scaledBy"]), who, roles, played)
            did.append(((1.0 - contest["luck"]) * well + contest["luck"] * chance, self.h.chance(who, "equals", activity["serial"]), who))
        return [{"contestant": who, "rank": rank + 1} for rank, (_, _, who) in enumerate(sorted(did, reverse=True))]

    # ---- On a visit ----

    def play(self) -> None:
        """Begins what comes next of all that was agreed on (section 12, When it is played). Nothing of it is asked again."""
        while self.h.singleton("Visits")["playing"] is None and (found := self.next_to_play()) is not None:
            visit, event, thing = found
            pet, e = visit["ourPet"], self.book[event["played"]]
            self.write_visit({**visit, "eventsPlayed": visit["eventsPlayed"] + 1})
            two = (pet, visit["guest"]) if event["doneBy"] == visit["ourSide"] else (visit["guest"], pet)
            roles = {"doer": two[0], "other": two[1], **({} if thing is None else {"thing": thing})}
            # Only how our own player did. What the friend's did is for the other world.
            did = next((one.get("howWell") for one in event.get("howTheyDid") or () if one["whichSide"] == visit["ourSide"]), None)
            activity = {"action": e["@name"], "participants": roles, "howWell": did}
            activity |= {"visitKey": visit["visitKey"], "eventNumber": event["eventNumber"]}
            if self.t["Death"][pet] is not None:
                self.note(e, roles, "Interrupted", self.second, here=self.h.place_of(pet))
            elif event["outcome"] in ("Completed", "Interrupted") and event["lastedSeconds"] > 0:
                self.interrupt(pet)
                activity |= {"serial": self.h.serial(), "startSecond": self.second, "endSecond": self.second + event["lastedSeconds"]}
                self.h.write("Visits", WORLD, {**self.h.singleton("Visits"), "playing": activity})
            else:
                self.played(activity, event["outcome"], self.second)

    def next_to_play(self) -> tuple[dict[str, Any], dict[str, Any], int | None] | None:
        """Of the visits in the order in which they began, the next event of the first that has it here, and what it was done with."""
        for visit in sorted(self.h.singleton("Visits")["visits"].values(), key=lambda one: one["serial"]):
            if len(visit["events"]) <= visit["eventsPlayed"] or self.is_answering(visit["ourPet"]):
                continue
            event = next((one for one in visit["events"] if one["eventNumber"] == visit["eventsPlayed"] + 1), None)
            if event is None:
                continue
            number = event.get("withThing")
            thing = next((one["takenFor"] for one in visit["thingsBrought"] if one["bringsAlong"]["thingNumber"] == number), None)
            if number is None or thing is not None:
                return visit, event, thing
        return None

    def is_answering(self, pet: int) -> bool:
        """Whether it is about to answer somebody, or at it, such as coming to a call. What there is to live through waits for that."""
        if self.t["Death"][pet] is not None:
            return False
        both = (self.t["CurrentIntent"][pet], self.t["CurrentActivity"][pet])
        return any(one and one.get("action") and self.book[one["action"]]["answers"] is not None for one in both)

    def write_visit(self, visit: dict[str, Any]) -> None:
        all_of_them = self.h.singleton("Visits")
        self.h.write("Visits", WORLD, {**all_of_them, "visits": {**all_of_them["visits"], visit["visitKey"]: visit}})

    def end_playing(self, before: int | None = None) -> None:
        """Ends what is played on a visit when its time is over, as both agreed that it ended, or right there when our pet has died.
        `before` is the serial of something else that is looked at next."""
        visits = self.h.singleton("Visits")
        playing = visits["playing"]
        if playing is None or (before is not None and playing["serial"] > before):
            return
        visit = visits["visits"][playing["visitKey"]]
        died = self.t["Death"][visit["ourPet"]]
        if died is None and self.second < playing["endSecond"]:
            return
        self.h.write("Visits", WORLD, {**visits, "playing": None})
        if died is not None:
            self.played(playing, "Interrupted", died["second"])
        else:
            event = next(one for one in visit["events"] if one["eventNumber"] == playing["eventNumber"])
            self.played(playing, event["outcome"], self.second)

    def played(self, activity: dict[str, Any], outcome: str, second: int) -> None:
        """What comes of something that was done on a visit, as far as it is anything to this world."""
        visit = self.h.singleton("Visits")["visits"][activity["visitKey"]]
        event = next(one for one in visit["events"] if one["eventNumber"] == activity["eventNumber"])
        e, roles, pet, standings = self.book[activity["action"]], activity["participants"], visit["ourPet"], None
        here = self.h.place_of(pet)  # a guest is nowhere, so it was where ours is
        if outcome == "Completed":
            if event.get("didBetter"):
                order = (pet, visit["guest"]) if event["didBetter"] == visit["ourSide"] else (visit["guest"], pet)
                standings = [{"contestant": who, "rank": rank} for rank, who in enumerate(order, 1)]
            self.leave_behind(e, roles["doer"], activity, here, standings, (pet, roles.get("thing")))
        self.note(e, roles, outcome, second, activity.get("startSecond"), here, activity.get("serial"), standings)

    # ---- What is gone ----

    def take_out_what_is_gone(self) -> None:
        world = self.h.world
        for who in world.ids("Creature"):
            if self.t["Death"][who] is not None:
                self.empty_out(who)
        for thing in sorted(world.left):
            if world.classes[thing] == "Thing" and self.t["Whereabouts"][thing] is not None:
                self.empty_out(thing)
                self.h.write("StateLevels", thing, {})
                self.h.write("Whereabouts", thing, None)

    def empty_out(self, eid: int) -> None:
        """Whoever and whatever is in something, or held by somebody, gets out into the place that is in."""
        here = self.h.place_of(eid)
        for one in (*self.h.world.alive("Creature"), *self.h.world.ids("Caretaker"), *self.h.world.alive("Thing")):
            at = self.t["Whereabouts"][one]
            if at and eid in (at.get("insideThing"), at.get("heldBy")):
                self.h.write("Whereabouts", one, {"inPlace": here})

    # ---- Beginning ----

    def settle(self) -> None:
        """Settles every intent that is due. Of several who want one thing, whoever already uses it comes first, and then by a draw."""
        due = []
        for agent in (*self.h.world.ids("Creature"), *self.h.world.ids("Caretaker")):
            intent = self.t["CurrentIntent"][agent]
            if not intent or intent["settleSecond"] > self.second:
                continue
            self.h.write("CurrentIntent", agent, None)
            if self.h.world.classes[agent] == "Creature" and self.t["Death"][agent] is not None:
                continue
            things = {intent["participants"].get("thing"), intent["participants"].get("tool")} - {None}
            uses = any(agent in taken_by(self.look, thing) for thing in things)
            due.append((not uses, self.h.chance(agent, "comes first"), agent, intent))
        for _, _, agent, intent in sorted(due, key=lambda one: one[:3]):
            if intent.get("stopsFirst"):
                self.stop(agent)  # whatever becomes of what they want next
            if intent.get("action") is None:
                self.stop(agent)
                continue
            e, roles = self.book[intent["action"]], intent["participants"]
            if not self.goes_there(agent, e, roles):
                self.note(e, roles, "Failed", self.second)
                continue
            obstacle = self.obstacle(agent, e, roles)
            if obstacle:
                self.note(e, roles, obstacle, self.second)
            else:
                self.begin(agent, e, roles, intent)

    def goes_there(self, agent: int, e: Entry, roles: Roles) -> bool:
        """A creature that wants something elsewhere has been on its way there, and arrives now (section 8, Going somewhere)."""
        thing, here = roles.get("thing"), self.h.place_of(agent)
        if self.h.world.classes[agent] != "Creature" or thing is None or self.h.place_of(thing) == here:
            return True
        seen = self.t["Sightings"][agent].get((thing, None))
        if seen is None or seen["seenIn"] == here:
            return self.forget(agent, thing)
        if seen["seenIn"] not in ways_from(self.look, self.rules, here):
            return False  # the way was shut meanwhile
        self.stop(agent)
        self.leaves(agent, NOTHING, False)
        self.h.write("Whereabouts", agent, {"inPlace": seen["seenIn"]})
        return self.h.place_of(thing) == seen["seenIn"] or self.forget(agent, thing)

    def forget(self, agent: int, thing: int) -> bool:
        """It isn't where it was thought to be."""
        sightings = self.t["Sightings"][agent]
        if (thing, None) in sightings:
            self.h.write("Sightings", agent, {key: one for key, one in sightings.items() if key != (thing, None)})
        return False

    def obstacle(self, agent: int, e: Entry, roles: Roles) -> str | None:
        """Why something can't start (Failed), or won't be let (Declined)."""
        look, h, world = self.look, self.h, self.h.world
        here, creature = h.place_of(agent), world.classes[agent] == "Creature"
        if creature and e["during"] not in (look.phase(agent), "Both"):
            return "Failed"
        other, thing, tool, place = (roles.get(role) for role in ("other", "thing", "tool", "place"))
        if any(roles.get(role.lower()) is None for role in e["involves"]):
            return "Failed"
        if other is not None:
            lives = world.classes.get(other) == "Caretaker" or other in world.alive("Creature")
            if other == agent or not lives or not is_kind_of_other(look, e, other):
                return "Failed"
            there = h.place_of(other)
            reaches = creature and goes_to_other(e) or e["fromAfar"]
            if e["leavesHome"]:
                if not elsewhere(look, here, there) or not self.would_be_let_in(agent, there):
                    return "Failed"
            elif there != here and not (reaches and there in ways_from(look, self.rules, here)):
                return "Failed"
        for one, wanted in ((thing, e["needsAffordance"]), (tool, e["toolNeedsAffordance"])):
            if one is None:
                continue
            if one not in world.alive("Thing") or h.place_of(one) != here or not affords(look, one, wanted):
                return "Failed"
            if taken_by(look, one) - {agent}:
                return "Failed"
        if thing is not None and thing == tool:
            return "Failed"
        if e["leavesOpen"] is not None:
            if (min(here, place), max(here, place)) not in h.singleton("Passages"):
                return "Failed"
        elif place is not None and place != here and creature and place not in ways_from(look, self.rules, here):
            return "Failed"
        if not affords(look, place or here, e["placeNeedsAffordance"]):
            return "Failed"
        if not look.passes(self.rules.tests(e["onlyWhen"]), agent, {**roles, "place": place or here}):
            return "Failed"
        if worsens(look, e, agent, other, h.place_of(other) if other is not None else place or here):
            return "Failed"
        if other is None or world.classes[other] != "Creature":
            return None
        # Only a player can take somebody out of another's arms. Section 6.
        if creature and e["occupiesOther"] and occupied_by(look, other):
            return "Failed"
        if e["bond"] == "Begins":
            if not (has_room_for_a_partner(look, agent) and has_room_for_a_partner(look, other)) or are_kin(
                look, agent, other, e["notWithin"] or 0
            ):
                return "Failed"
        if e["declinedWhen"] and look.passes(self.rules.tests(e["declinedWhen"]), other, {**roles, "place": place or here}):
            return "Declined"
        if e["contest"] and not creature and not self.rivals(agent, e, roles):
            return "Failed"
        return None

    def would_be_let_in(self, who: int, place: int) -> bool:
        """Whether the home of a place would have somebody there, as if they were there already."""
        before = self.t["Whereabouts"][who]
        self.h.write("Whereabouts", who, {"inPlace": place})
        fits = lets_in(self.h, self.rules, self.second, self.t["PartOfHome"][place])
        self.h.write("Whereabouts", who, before)
        return fits

    def rivals(self, agent: int, e: Entry, roles: Roles) -> list[int]:
        """Whoever joins a contest as it starts."""
        look, here = self.look, self.h.place_of(agent)
        able = []
        for who in self.h.world.alive("Creature"):
            if who in (agent, roles["other"]) or self.h.place_of(who) != here or look.phase(who) == "Egg":
                continue
            doing, held = self.t["CurrentActivity"][who], occupied_by(look, who)
            asleep = doing and self.book[doing["action"]]["dullsNoticing"] > 0.0
            declines = e["declinedWhen"] and look.passes(self.rules.tests(e["declinedWhen"]), who, {**roles, "other": who})
            if not asleep and not declines and not (held and (self.book[held["action"]]["emergency"] or held.get("visitKey"))):
                able.append(who)
        if len(able) > e["contest"]["mostRivals"]:
            able = sorted(able, key=lambda who: self.h.chance(who, "joins", agent))[: e["contest"]["mostRivals"]]
        return sorted(able)

    def begin(self, agent: int, e: Entry, roles: Roles, intent: dict[str, Any]) -> None:
        self.stop(agent)
        roles = dict(roles)
        if e["contest"]:
            roles["rivals"] = self.rivals(agent, e, roles)
        if e["occupiesOther"]:
            for who in (roles["other"], *(roles.get("rivals") or ())):
                self.interrupt(who)
        self.leaves(agent, roles, e["staysInside"])
        if e["moves"] and e["moves"]["at"] == "Start":
            self.move(e, agent, roles)
        shortest, longest = lasts(self.rules, self.look, e, agent, roles)
        creature = self.h.world.classes[agent] == "Creature"
        drawn_end = creature and not e["endsWhen"]  # what ends when there is a reason to goes on until then
        takes = between(self.h.chance(agent, "lasts", e["@name"]), shortest, longest) if drawn_end else longest
        activity = {
            "serial": self.h.serial(),
            "action": e["@name"],
            "participants": roles,
            "startSecond": self.second,
            "endSecond": self.second + takes,
            "sign": intent.get("sign"),
            "signer": intent.get("signer"),
            "firstAfter": intent.get("firstAfter"),
            "howWell": intent.get("howWell"),
        }
        self.h.write("CurrentActivity", agent, activity)
        self.make(e, agent, roles, "Start")

    def leaves(self, agent: int, roles: Roles, stays_inside: bool) -> None:
        """Puts down what it holds and gets out of what it is in, unless it needs that now or stays as it is."""
        needed, here = (roles.get("thing"), roles.get("tool")), self.h.place_of(agent)
        for thing in self.h.world.alive("Thing"):
            if self.t["Whereabouts"][thing].get("heldBy") == agent and thing not in needed and not stays_inside:
                self.h.write("Whereabouts", thing, {"inPlace": here})
        inside = self.t["Whereabouts"][agent].get("insideThing")
        if inside and not stays_inside and inside not in needed:
            self.h.write("Whereabouts", agent, {"inPlace": here})

    def move(self, e: Entry, agent: int, roles: Roles) -> None:
        what, here = e["moves"]["what"], self.h.place_of(agent)
        if what.startswith("Thing"):
            thing, to = roles["thing"], what.removeprefix("ThingTo").removeprefix("ThingInto")
            if self.t["Gone"][thing] is not None:
                return
            where = {"inPlace": roles.get("place") or here}
            if to in ("Doer", "Other"):
                whom = roles[to.lower()]
                where = {"heldBy": whom} if self.h.world.classes[whom] == "Creature" else {"inPlace": self.h.place_of(whom)}
            elif to == "Tool":
                where = {"insideThing": roles["tool"]}
            self.h.write("Whereabouts", thing, where)
        elif what == "DoerIntoThing":
            if self.t["Whereabouts"][roles["thing"]].get("heldBy") == agent:
                self.h.write("Whereabouts", roles["thing"], {"inPlace": here})
            self.h.write("Whereabouts", agent, {"insideThing": roles["thing"]})
        else:
            self.h.write("Whereabouts", agent, {"inPlace": roles["place"] if what == "DoerToPlace" else self.h.place_of(roles["other"])})

    def make(self, e: Entry, agent: int, roles: Roles, at: str) -> None:
        for making in e["makes"]:
            if making["at"] != at:
                continue
            holds = making["goesTo"] == "Doer" and self.h.world.classes[agent] == "Creature"
            make_things(self.h, self.rules, making, {"heldBy": agent} if holds else {"inPlace": self.h.place_of(agent)})
            for role in making["usesUp"]:
                self.h.write("Gone", roles[role.lower()], self.second)

    def leave_open(self, here: int, there: int, openness: float) -> None:
        passages, key = self.h.singleton("Passages"), (min(here, there), max(here, there))
        if key in passages:
            self.h.write("Passages", WORLD, {**passages, key: {**passages[key], "openness": openness}})


def too_old(records: dict[int, dict[str, Any]], since: str, oldest: float) -> list[int]:
    """Which records of a list that keepsHours go. They stand about in the order of their age, so nobody has to look at all: what was
    only noted a little later than it happened is still found."""
    found = []
    for key, one in records.items():
        if one[since] < oldest:
            found.append(key)
        elif one[since] > oldest + 7200:
            break
    return found


def resolving(h: Handle, rules: Rules, second: int) -> None:
    Resolving(h, rules, second).run()
