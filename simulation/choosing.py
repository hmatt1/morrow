"""Deciding: what a creature wants to do next (section 10)."""

from __future__ import annotations

import math
from typing import Any

from .acting import affords, are_kin, elsewhere, goes_to_other, has_room_for_a_partner, occupied_by, taken_by, ways_from
from .book import Entry
from .numbers import HOUR, exp2, gumbel
from .rules import Look, Roles, Rules
from .world import NOTHING, Handle


class Mind:
    """One creature as it thinks about what to do."""

    def __init__(self, h: Handle, rules: Rules, second: int, me: int) -> None:
        self.h, self.t, self.rules, self.book, self.second, self.me = h, h.t, rules, rules.book, second, me
        self.look = Look(rules, h, second)
        species = self.book[self.t["CreatureKind"][me]]
        self.species, self.temper = species, self.book[species["temper"]] if species["temper"] else None
        self.here = h.place_of(me)
        self._pulls: dict[str, float] = {}
        self._wants: dict[str, float] | None = None
        self._known: dict[Any, float] = {}
        self._latest: tuple[int, int, str, int, int | None] | None = None
        self._asked = False  # whether the latest sign has been looked for

    # ---- Whether it thinks at all ----

    def thinks_now(self) -> bool:
        if self.temper is None:
            return False
        if occupied_by(self.look, self.me, at_home=True):
            return False  # whoever is held, fed or romped with has no hands free. Section 6.
        doing = self.t["CurrentActivity"][self.me]
        if self.lives_through_a_visit():
            return self.is_called() and (not (doing or self.t["CurrentIntent"][self.me]) or self.is_asked_now(doing))
        if self.t["CurrentIntent"][self.me]:
            return self.is_asked_now(doing)  # whoever is on its way to something else hears a call, too
        began = self.something_began(doing)
        if doing:
            return began
        return began or not self.waits()

    def lives_through_a_visit(self) -> bool:
        """Whether what it did with a guest is played just now. Only a call gets through to it then (section 12)."""
        return occupied_by(self.look, self.me) is not None and occupied_by(self.look, self.me, at_home=True) is None

    def is_called(self) -> bool:
        """Whether the latest sign it noticed was meant for it and is one that some action answers."""
        sign = self.sign()
        return (
            sign is not None and self.asks_it(sign[0]) is not None and any(e["answers"] == sign[0] for e in self.rules.actions["Creature"])
        )

    def waits(self) -> bool:
        """After something that Failed it waits before it tries again, and so it does when it was turned away. Section 6."""
        after = self.rules.world["retryAfterSeconds"]
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] <= self.second - after:
                return False
            if one.get("startSecond") is None and one["participants"].get("doer") == self.me:
                return True
            if one.get("startSecond") is not None and one["participants"].get("doer") == self.me:
                return False
        return False

    def something_began(self, doing: dict[str, Any] | None) -> bool:
        """Whether something has just begun that it notices and that concerns it: done to it, a sign, or a happening. What others do by
        themselves is none of its business, or two in one place would never let each other finish anything. Section 6."""
        if doing and self.book[doing["action"]]["dullsNoticing"] > 0.0:
            return False
        for one in self.h.singleton("HappeningsUnderWay").values():
            if one["startSecond"] == self.second and one.get("happensIn") in (None, self.here) and self.book[one["happening"]]["emits"]:
                return True
        for who in self.h.world.ids("Caretaker"):
            there, seen = self.h.place_of(who), self.t["Sightings"][self.me].get((None, who))
            was_here = seen is not None and seen["lastSecond"] == self.second and seen["seenIn"] == self.here
            if there == self.here and seen is not None and not was_here and not (doing and doing["startSecond"] == self.second):
                return True  # somebody whom it last saw somewhere else is here
            if self.has_just_left(who):
                return True
            if self.t["Presence"][who] == self.second and there in ways_from(self.look, self.rules, self.here):
                return True  # somebody has just come, and it hears or sees that anywhere at home
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] < self.second:
                break
            if self.book[one["event"]].get("byHand") and (one["happensIn"] == self.here or one["participants"].get("other") == self.me):
                return True  # a hand has just laid something down or taken something
        for agent, one in self.what_others_do():
            if one["startSecond"] != self.second:
                continue
            if one["participants"].get("other") == self.me:
                return True  # also from afar
            if self.h.place_of(agent) == self.here and self.book[one["action"]]["answeredWithinSeconds"] is not None:
                return True
        return False

    def is_asked_now(self, doing: dict[str, Any] | None) -> bool:
        """Whether somebody has just given it a sign that was meant for it, or has walked on from here, and it notices."""
        if doing and self.book[doing["action"]]["dullsNoticing"] > 0.0:
            return False
        return any(self.has_just_left(who) for who in self.h.world.ids("Caretaker")) or any(
            one["startSecond"] == self.second
            and one["participants"].get("other") == self.me
            and self.book[one["action"]]["answeredWithinSeconds"] is not None
            for _, one in self.what_others_do()
        )

    def has_just_left(self, who: int) -> bool:
        """Whether a caretaker who was here up to now has set off for another place that a way leads to, or for another country."""
        there, seen = self.h.place_of(who), self.t["Sightings"][self.me].get((None, who))
        if seen is None or seen["lastSecond"] != self.second or seen["seenIn"] != self.here or there in (None, self.here):
            return False
        return elsewhere(self.look, self.here, there) or there in ways_from(self.look, self.rules, self.here)

    def what_others_do(self) -> list[tuple[int, dict[str, Any]]]:
        others = [who for who in (*self.h.world.alive("Creature"), *self.h.world.ids("Caretaker")) if who != self.me]
        return [(who, self.t["CurrentActivity"][who]) for who in others if self.t["CurrentActivity"][who]]

    # ---- Signs ----

    def sign(self) -> tuple[str, int] | None:
        """The latest sign it noticed that can still be answered, and who gave it (section 8, A sign)."""
        if not self._asked:
            self._latest, self._asked = self.latest_sign(), True
        return None if self._latest is None else self._latest[2:4]

    def latest_sign(self) -> tuple[int, int, str, int, int | None] | None:
        """When it began, its serial, what it was, who gave it and to whom."""
        found: list[tuple[int, int, str, int, int | None]] = []
        for agent, one in self.what_others_do():
            if self.noticed(one["action"], one["startSecond"], one["participants"], self.h.place_of(agent)):
                found.append((one["startSecond"], one["serial"], one["action"], agent, one["participants"].get("other")))
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] < self.second - self.longest_sign():
                break
            if one.get("startSecond") is not None and self.noticed(
                one["event"], one["startSecond"], one["participants"], one.get("happensIn")
            ):
                roles = one["participants"]
                found.append((one["startSecond"], one["serial"], one["event"], roles["doer"], roles.get("other")))
        return max(found, key=lambda one: one[:2], default=None)

    def asks_it(self, sign: str) -> int | None:
        """Who it could answer that sign to: whoever gave it, if it is the latest and was given to nobody but this one."""
        self.sign()
        return self._latest[3] if self._latest is not None and self._latest[2] == sign and self._latest[4] == self.me else None

    def has_answered(self, action: str) -> bool:
        """Whether it has done that since the latest sign: nobody gives the same answer twice."""
        if self._latest is None:
            return False
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] < self._latest[0]:
                return False
            began = one.get("startSecond")
            if one["event"] == action and began is not None and began >= self._latest[0] and one["participants"].get("doer") == self.me:
                return True
        return False

    def longest_sign(self) -> int:
        return max((a["answeredWithinSeconds"] or 0 for who in self.rules.actions.values() for a in who), default=0)

    def noticed(self, action: str, start: int, roles: Roles, where: int | None) -> bool:
        within = self.book[action].get("answeredWithinSeconds")
        if within is None or start < self.second - within or roles.get("doer") == self.me:
            return False
        if where != self.here and roles.get("other") != self.me:
            return False
        for one in self.h.singleton("Occurrences").values() if start < self.second else ():
            if (
                one["participants"].get("doer") == self.me
                and one.get("startSecond") is not None
                and one["startSecond"] <= start < one["second"]
            ):
                if self.book[one["event"]].get("dullsNoticing"):
                    return False
        doing = self.t["CurrentActivity"][self.me]
        return not (doing and doing["startSecond"] <= start and self.book[doing["action"]]["dullsNoticing"])

    # ---- What it could do ----

    def candidates(self, in_use_too: bool = False, if_asked: tuple[str, int] | None = None) -> list[tuple[Entry, Roles, int]]:
        """Everything it could do, with whom and what, and how long it takes to get there. What somebody else is using it can't. With
        `if_asked` it is as if it had been given that sign by that one."""
        look, t, world = self.look, self.t, self.h.world
        ways = ways_from(look, self.rules, self.here)
        share = look.product(self.rules.factors(self.species["travelScaledBy"]), self.me) if self.species["travelScaledBy"] else 1.0
        far = {place: max(1, math.ceil(seconds * share)) if seconds else 0 for place, seconds in ways.items()}
        others = [(who, self.h.place_of(who)) for who in (*world.alive("Creature"), *world.ids("Caretaker")) if who != self.me]
        things = [thing for thing in world.alive("Thing") if self.h.place_of(thing) == self.here]
        mine = {thing for thing in things if (t["Whereabouts"][thing] or NOTHING).get("heldBy") == self.me}
        taken = set() if in_use_too else {thing for thing in things if thing not in mine and taken_by(look, thing) - {self.me}}
        if not in_use_too:  # what another one holds it leaves alone
            taken |= {thing for thing in things if (t["Whereabouts"][thing] or NOTHING).get("heldBy") not in (None, self.me)}
        free = [thing for thing in things if thing not in taken]
        # A thing that it remembers somewhere else. Whether that is still there it can't know.
        known = ((one["seenThing"], one["seenIn"]) for (thing, _), one in t["Sightings"][self.me].items() if thing is not None)
        remembered = sorted((thing, place) for thing, place in known if place != self.here)
        remembered = [(thing, place) for thing, place in remembered if place in far]
        phase, found = look.phase(self.me), []
        for e in self.rules.actions["Creature"]:
            if e["during"] not in (phase, "Both"):
                continue
            takes = e["involves"]
            options: list[tuple[Roles, int]] = [({"doer": self.me}, 0)]
            if "Other" in takes:
                comes = goes_to_other(e)
                allowed = [(who, far[at]) for who, at in others if (at == self.here or (comes and at in far)) and self.can_be_other(e, who)]
                if e["fromAfar"]:
                    allowed = [(who, 0) for who, at in others if at in far and self.can_be_other(e, who)]
                if e["leavesHome"]:
                    journey = self.rules.world["travelSeconds"]
                    allowed = [(who, journey) for who, at in others if elsewhere(look, self.here, at) and self.can_be_other(e, who)]
                if e["answers"] is not None:
                    asked = if_asked[1] if if_asked is not None and if_asked[0] == e["answers"] else self.asks_it(e["answers"])
                    allowed = [
                        (who, seconds)
                        for who, seconds in allowed
                        if who == asked and not (if_asked is None and self.has_answered(e["@name"]))
                    ]
                options = [({**roles, "other": who}, seconds) for roles, _ in options for who, seconds in allowed]
            if "Thing" in takes and options:
                wanted = e["needsAffordance"]
                fit = [(thing, 0) for thing in free if affords(look, thing, wanted)]
                if "Other" not in takes and "Tool" not in takes:
                    fit += [(thing, far[place]) for thing, place in remembered if affords(look, thing, wanted)]
                options = [({**roles, "thing": thing}, seconds) for roles, _ in options for thing, seconds in fit]
            if "Tool" in takes and options:
                fit = [(tool, 0) for tool in free if affords(look, tool, e["toolNeedsAffordance"])]
                options = [
                    ({**roles, "tool": tool}, seconds) for roles, seconds in options for tool, _ in fit if roles.get("thing") != tool
                ]
            if "Place" in takes and options:
                there = [(place, seconds) for place, seconds in far.items() if affords(look, place, e["placeNeedsAffordance"])]
                if e["leavesOpen"] is not None:
                    there = [
                        (other if one == self.here else one, 0) for one, other in self.h.singleton("Passages") if self.here in (one, other)
                    ]
                elif not e["placeNeedsAffordance"] and not any("Place" in hope["from"] for hope in e["hopes"]):
                    # Going somewhere is going somewhere else, unless it is for what the place offers or for what it hopes for there.
                    there = [(place, seconds) for place, seconds in there if place != self.here]
                options = [({**roles, "place": place}, seconds) for roles, _ in options for place, seconds in there]
            elif options and not affords(look, self.here, e["placeNeedsAffordance"]):
                continue
            tests = self.rules.tests(e["onlyWhen"])
            for roles, seconds in options:
                if not tests or look.passes(tests, self.me, {**roles, "place": roles.get("place") or self.here}):
                    found.append((e, roles, seconds))
        return found

    def can_be_other(self, e: Entry, who: int) -> bool:
        look = self.look
        if look.classes[who] == "Caretaker":
            return "Caretaker" in e["otherIs"]
        if look.phase(who) not in e["otherIs"] or (e["occupiesOther"] and occupied_by(look, who)):
            return False
        # Whether the other one is ill with something this makes worse it only finds out as it tries.
        if e["bond"] != "Begins":
            return True
        room = has_room_for_a_partner(look, self.me) and has_room_for_a_partner(look, who)
        return room and not are_kin(look, self.me, who, e["notWithin"] or 0)

    # ---- How much it is drawn to it ----

    def pull(self, which: str) -> float:
        """One of the four parts of its temper."""
        if which not in self._pulls:
            part = self.temper[which]
            self._pulls[which] = part["weight"] * self.look.product(self.rules.factors(part["scaledBy"]), self.me)
        return self._pulls[which]

    def wants(self) -> dict[str, float]:
        """By dimension: how strongly each drive that seeks it pulls. Several that seek the same are added up."""
        if self._wants is None:
            self._wants, phase = {}, self.look.phase(self.me)
            for drive in self.book.all("DriveDefinition"):
                if drive["during"] in (phase, "Both"):
                    arousal = self.look.product(self.rules.factors(drive["scaledBy"]), self.me)
                    self._wants[drive["seeks"]] = self._wants.get(drive["seeks"], 0.0) + arousal
        return self._wants

    def worst_of(self, cue: Any) -> float:
        """The worst that it expects of something in any dimension."""
        if cue not in self._known:
            worst = 0.0
            about, kind = self.t["Impressions"][self.me].about, self.look.kind_of(cue) if isinstance(cue, int) else None
            for d in self.rules.dimensions.values():
                if (cue, d.name) in about or (kind, d.name) in about:
                    worst = max(worst, -self.look.expects(self.me, d, cue))
            self._known[cue] = worst
        return self._known[cue]

    def weariness(self, action: str) -> float:
        """How weary it is of something by now. What ended at this very boundary counts already, though Learning only writes it down at the
        end of the step: otherwise nothing it has just done would ever bore it as it chooses. Section 6."""
        level, last = self.t["Weariness"][self.me]["wearinessLevels"].get(action, 0.0), None
        if level:
            last = self.t["Weariness"][self.me]["wearinessSeconds"][action]
            level *= exp2((last - self.second) / (self.temper["boredomHalfLifeHours"] * HOUR))
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] < self.second:
                break
            if one["event"] == action and one["participants"].get("doer") == self.me and one.get("startSecond") is not None:
                level += (1.0 - level) * self.temper["boredomStep"]
        return level

    def first_after(self) -> str | None:
        """What it would do its next thing after, if that is something customs grow from and it has begun nothing since (section 10)."""
        since, found = self.second - self.temper["customWithinSeconds"], []
        doing = self.t["CurrentActivity"][self.me]
        began = doing["startSecond"] if doing else since
        for one in reversed(self.h.singleton("Occurrences").values()):
            if one["second"] < since:
                break
            roles = one["participants"]
            if one.get("startSecond") is None or self.me not in (roles.get("doer"), roles.get("other")):
                continue
            if self.book[one["event"]]["@class"] != "ActionDefinition":
                continue
            if roles["doer"] == self.me:
                began = max(began, one["startSecond"])
            if self.book[one["event"]]["breedsCustoms"]:
                found.append((one["second"], one["serial"], one["event"]))
        for serial, one in self.h.singleton("HappeningsUnderWay").items():
            if one.get("happensIn") in (None, self.here) and self.book[one["happening"]]["breedsCustoms"]:
                found.append((one["startSecond"], serial, one["happening"]))
        second, _, event = max(found, default=(-1, 0, None))
        return event if event and second >= max(since, began) else None

    def inclination(self, e: Entry, roles: Roles, sign: tuple[str, int] | None = None, first_after: str | None = None) -> float:
        """How much it is drawn to do something, leaving chance aside."""
        look, rules, me = self.look, self.rules, self.me
        seen = {**roles, "place": roles.get("place") or self.here}
        total = 0.0
        for pull in e["appeal"]:
            total += pull["weight"] * look.product(rules.factors(pull["scaledBy"]), me, seen)
        wants, hoped = self.wants(), set()
        for hope in e["hopes"]:
            arousal = wants.get(hope["seeks"], 0.0)
            hoped.add(hope["seeks"])
            if arousal:
                total += arousal * self.together(e, hope["seeks"], [roles.get(role.lower()) for role in hope["from"]], sign, True)
        if sign:
            # To a sign everything it can do could be the answer.
            for d in rules.dimensions.values():
                if "Answer" in d.credits and wants.get(d.name):
                    if d.name not in hoped:
                        total += wants[d.name] * self.together(e, d.name, [], sign, False)
                    total += wants[d.name] * min(0.0, look.expects_of_answer(me, d, e["@name"], *sign))  # what nobody was glad of
        taking_part = [roles[role.lower()] for role in e["involves"] if roles.get(role.lower()) is not None]
        for thing in (roles.get("thing"), roles.get("tool")):  # and whoever has just laid that down
            for one in self.t["Exposures"].get(thing) or () if thing else ():
                if self.book[one["emitter"]].get("byHand"):
                    taking_part.append(one["participants"]["doer"])
        if taking_part:
            total -= self.pull("caution") * max(self.worst_of(cue) for cue in taking_part)
        # It is curious about doing what it has hardly ever done, and to a sign about answers it hasn't tried. What it is done with
        # makes no difference here: for that there is finding out about things, which goes by how new they are.
        curious = 1.0 - look.knows(me, e["@name"])
        if sign:
            for d in rules.dimensions.values():
                if "Answer" in d.credits:
                    curious = max(curious, 1.0 - look.sure(me, d, e["@name"], False, *sign)[1])
        total += self.pull("curiosity") * curious
        bored = self.weariness(e["@name"])
        if sign:  # what somebody has just asked for and is glad of doesn't bore it
            for d in rules.dimensions.values():
                if "Answer" in d.credits:
                    bored *= 1.0 - max(0.0, look.expects_of_answer(me, d, e["@name"], *sign))
        total -= self.pull("boredom") * bored
        if first_after and (custom := self.t["Customs"][me].get((first_after, e["@name"]))):
            total += self.pull("custom") * custom["customLevel"]
        if e["effort"]:
            total -= e["effort"] * look.product(rules.factors(e["effortScaledBy"]), me, seen)
        return total

    def together(self, e: Entry, dimension: str, cues: list[Any], sign: tuple[str, int] | None, itself: bool) -> float:
        """What it hopes for from all of these together: two comforts beat one, and never add up past the whole need."""
        d, rest = self.rules.dimensions[dimension], 1.0
        for cue in [*(cue for cue in cues if cue is not None), *([e["@name"]] if itself else [])]:
            rest *= 1.0 - max(0.0, self.look.expects(self.me, d, cue))
        if sign and "Answer" in d.credits:
            rest *= 1.0 - max(0.0, self.look.expects_of_answer(self.me, d, e["@name"], *sign))
        return 1.0 - rest

    def choose(self) -> dict[str, Any] | None:
        """The intent it comes to, or None when there is nothing it could do, or it would rather go on.

        Luck is drawn twice: for each action among all it could be done with, and then among the actions, each with the best of these. So
        ten things to sniff at make sniffing no likelier than one does."""
        sign, noise = self.sign(), self.pull("noise")
        first_after = None if sign else self.first_after()
        of_each: dict[str, Any] = {}
        for e, roles, seconds in self.candidates():
            about = [roles.get(role) or 0 for role in ("other", "thing", "tool", "place")]
            drawn_to = self.inclination(e, roles, sign, first_after)
            luck = gumbel(self.h.chance(self.me, "chooses", e["@name"], *about)) if noise else 0.0
            key = (drawn_to + noise * luck, about)
            if e["@name"] not in of_each or key > of_each[e["@name"]][0]:
                of_each[e["@name"]] = (key, drawn_to, e, roles, seconds)
        best = None
        for name, (_, drawn_to, e, roles, seconds) in of_each.items():
            luck = gumbel(self.h.chance(self.me, "chooses", name)) if noise else 0.0
            key = (drawn_to + noise * luck, name)
            if best is None or key > best[0]:
                best = (key, e, roles, seconds)
        if best is None:
            return None
        _, e, roles, seconds = best
        doing, wanted = self.t["CurrentActivity"][self.me], self.t["CurrentIntent"][self.me]
        for now in (doing, wanted):
            if now and now.get("action") == e["@name"] and all(now["participants"].get(k) == v for k, v in roles.items()):
                return None
        return {
            "action": e["@name"],
            "participants": roles,
            "settleSecond": self.second + self.rules.world["intentSettlesAfterSeconds"] + seconds,
            "sign": sign[0] if sign else None,
            "signer": sign[1] if sign else None,
            "firstAfter": first_after,
        }


def deciding(h: Handle, rules: Rules, second: int) -> None:
    mind = Mind(h, rules, second, h.me)
    if mind.thinks_now():
        intent = mind.choose()
        if intent and mind.lives_through_a_visit() and rules.book[intent["action"]]["answers"] is None:
            return  # it would rather do something else than answer, and that has to wait
        if intent:
            h.write("CurrentIntent", h.me, intent)
