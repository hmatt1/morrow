"""Plays whole lives in a home, on top of living.py: pets that choose for themselves by section 10 of docs/SIMULATION.md, and players who
come at their hours, do what they always do, and see what there is to see.

What it leaves out: bodies and what grows on them, things that wear out or lie about (so nobody finds anything to eat by itself),
happenings that only make things, signs but for those that something `answers`, how long a way takes unless a test lets that pass, waiting
for somebody at their hour, and that something new makes a pet think again. So it can show where the numbers lose a pet or its trust, and
never prove that they don't.
"""

from __future__ import annotations

import functools
import math
import random
from collections.abc import Callable, Iterable
from dataclasses import dataclass, field

from living import DAY, HOUR, MINUTE, Felt, Pet, Room, once
from morrow_ontology.causality import withheld
from morrow_ontology.model import Entry

LONGEST = 10 * MINUTE  # how long a step can be while nothing begins or ends
type Act = tuple[str, float]  # an action of a caretaker, and for how many minutes


@dataclass
class Doing:
    """One activity: who is in it, since when, until when, and what it gives to whom."""

    action: Entry
    people: dict[str, str]
    since: float
    ends: float
    gives: list[tuple[str, Felt]] = field(default_factory=list)


@dataclass
class Home(Room):
    """A home of some kind with all its places, whose pets go about their days. A box or a ball lies there for whoever wants one."""

    seed: int = 0
    things: dict[str, str] = field(default_factory=lambda: {"a ball": "ThingKind_Ball"})
    under_way: list[Doing] = field(default_factory=list)
    weary: dict[tuple[str, str], tuple[float, float]] = field(default_factory=dict)  # by pet and action: how much, and since when
    seen: dict[tuple[str, str], float] = field(default_factory=dict)  # by pet and illness: when its player saw that
    died: dict[str, tuple[str, float]] = field(default_factory=dict)
    declined: list[tuple[str, str, float]] = field(default_factory=list)
    did: list[tuple[float, str, str]] = field(default_factory=list)  # when, who and what, of all that was begun
    stands: str | None = None  # where whoever is there stands, and where they last were with somebody
    there: bool = False  # whether anybody is there. They come for a visit and go after it
    signs: dict[str, tuple[str, str, float]] = field(default_factory=dict)  # by pet: the latest that was given to it, by whom, and when
    sighted: dict[tuple[str, str], tuple[str | None, float]] = field(
        default_factory=dict
    )  # by pet and whom: where it saw them, and until when

    def __post_init__(self) -> None:
        super().__post_init__()
        self.chance = random.Random(self.seed)
        self.places = list(self.o.entry(self.home)["opensWith"])
        # Where whoever comes to live here begins, if nobody says: where there is a roof, or else in the first place by name.
        sheltering = [place for place in self.places if "Affordance_Sheltering" in self.o.entry(place)["offersAffordance"]]
        self.den = (sheltering or self.places)[0]
        self.worse = functools.cache(
            lambda ill: set(withheld(self.o, self.o.entry(ill))) if self.o.entry(ill)["fatalAfterHours"] else set()
        )
        self.acts = [a for a in self.o.all("ActionDefinition") if a["performedBy"] == "Creature"]
        self.drives = self.o.all("DriveDefinition")
        self.temper = self.o.entry(self.o.entry("Species_Morrow")["temper"])

    def join(self, name: str, age_days: float = 0.0, place: str | None = None, **genes: float) -> Pet:
        pet = self.add(name, age_days)
        pet.genes, pet.place = {f"Gene_{gene}": level for gene, level in genes.items()}, place or self.den
        self.stands = self.stands or pet.place
        self.at_home = {"Hatched": len(self.pets), "Places": len(self.places)}
        return pet

    # ---- Choosing (section 10) ----

    def can(self, pet: Pet) -> Iterable[tuple[Entry, dict[str, str], str | None]]:
        """Everything it could begin now: the action, with whom or what, and in what place that is, if it has one."""
        for action in self.acts:
            involves, place = action["involves"], None
            others = [None]
            if "Other" in involves:
                comes = action["fromAfar"] or action["moves"] is not None and action["moves"]["what"] == "DoerToOther"
                near = self.in_reach(pet.place) if comes else {pet.place}
                fits = {False: "Hatched" in action["otherIs"], True: "Egg" in action["otherIs"]}
                others = [p.name for p in self.pets.values() if p is not pet and fits[p.egg_since is not None]]
                others = [one for one in others if self.pets[one].place in near and not self.held(one)]
                others += sorted(self.caretakers) if "Caretaker" in action["otherIs"] and self.there else []
                if action["answers"]:
                    others = [one for one in others if one == self.asked_by(pet, action["answers"]) and self.stands in near]
            things = [None]
            if "Thing" in involves:
                things = [
                    n for n, kind in self.things.items() if set(action["needsAffordance"]) <= set(self.o.entry(kind)["offersAffordance"])
                ]
            wants = set(action["placeNeedsAffordance"])
            fits = [p for p in self.places if wants <= set(self.o.entry(p)["offersAffordance"])]
            if "Place" not in involves:
                if wants and pet.place not in fits:
                    continue
                fits = [None]
            elif pet.place in self.places:
                fits = [place for place in fits if place in self.in_reach(pet.place)]
                if not wants and not any("Place" in hope["from"] for hope in action["hopes"]):
                    fits = [place for place in fits if place != pet.place]  # going somewhere is going somewhere else
            for other in others:
                for thing in things:
                    for place in fits:
                        people = {"Doer": pet.name, "Other": other, "Thing": thing}
                        people = {role: who for role, who in people.items() if who}
                        felt = Felt("", 0, people, action.name)
                        if pet.passes(action["onlyWhen"], felt) and not self.turned_down(action, people):
                            yield action, people, place

    def asked_by(self, pet: Pet, sign: str) -> str | None:
        """Who gave it a sign that it can still answer, if that was the latest."""
        latest, who, when = self.signs.get(pet.name, (None, None, -math.inf))
        return who if latest == sign and self.now - when <= self.o.entry(sign)["answeredWithinSeconds"] else None

    def takes(self, here: str, there: str) -> float:
        """The seconds it takes from one place to another by the quickest way there is just now."""
        ways = self.o.entry(self.home)["opensPassages"]
        kinds = {frozenset((one["oneEnd"], one["otherEnd"])): self.o.entry(one["passageKind"]) for one in ways}
        far, frontier = {here: 0.0}, [here]
        while frontier:
            at = frontier.pop()
            for to, openness in self.next_to(at):
                then = far[at] + kinds[frozenset((at, to))]["travelSeconds"]
                if openness > 0 and then < far.get(to, math.inf):
                    far[to] = then
                    frontier.append(to)
        return far.get(there, math.inf)

    def in_reach(self, place: str | None) -> set[str]:
        """The places somebody can get to from one by themselves just now, that one included."""
        if not self.o.entry(self.home)["opensPassages"] or place not in self.places:
            return set(self.places)
        found, size = {place}, 0
        while size != (size := len(found)):
            found |= {there for one in found for there, openness in self.next_to(one) if openness > 0}
        return found

    def turned_down(self, action: Entry, people: dict[str, str]) -> bool:
        """Whether the Other declines it, or it would make something worse that can kill and that its player has seen: in the Other, or in
        whoever is near."""
        doer, other = self.pets.get(people["Doer"]), self.pets.get(people.get("Other", ""))
        here = doer.place if doer else other.place if other else self.stands
        for one in (p for p in self.pets.values() if p is other or (p is not doer and p.place == here)):
            if any((one.name, ill) in self.seen and action.name in self.worse(ill) for ill in one.ailments):
                return True
        return other is not None and bool(action["declinedWhen"]) and other.passes(action["declinedWhen"], Felt("", 0, people, action.name))

    def score(self, pet: Pet, action: Entry, people: dict[str, str], place: str | None) -> float:
        felt = Felt("", 0, {**people, "Place": place or pet.place}, action.name, place=place)
        involved = [people[role] for role in ("Other", "Thing") if role in people] + ([place] if place else [])
        score = sum(one["weight"] * pet.scaled(one["scaledBy"], felt) for one in action["appeal"])
        for drive in self.drives:
            for hope in (hope for hope in action["hopes"] if hope["seeks"] == drive["seeks"]):
                good = [pet.expects(drive["seeks"], felt.people[role]) for role in hope["from"] if role in felt.people]
                good.append(pet.expects(drive["seeks"], action.name))
                score += pet.scaled(drive["scaledBy"]) * (1 - math.prod(1 - max(0.0, one) for one in good))
        dimensions = [d.name for d in self.all("DimensionDefinition")]
        worst = max((max(0.0, -pet.expects(d, one)) for d in dimensions for one in involved), default=0.0)
        tired, since = self.weary.get((pet.name, action.name), (0.0, self.now))
        tired *= 0.5 ** ((self.now - since) / HOUR / self.temper["boredomHalfLifeHours"])
        for name, much in (("caution", -worst), ("curiosity", 1 - pet.knows(action.name)), ("boredom", -tired)):
            score += self.temper[name]["weight"] * pet.scaled(self.temper[name]["scaledBy"]) * much
        return score - action["effort"] * pet.scaled(action["effortScaledBy"], felt)

    def luck(self) -> float:
        return self.temper["noise"]["weight"] * -math.log(-math.log(self.chance.uniform(1e-9, 1 - 1e-9)))

    def choose(self, pet: Pet) -> None:
        """Luck is drawn for each action among all it could be done with, and then among the actions."""
        of_each: dict[str, tuple[float, int, float, tuple]] = {}
        for i, one in enumerate(self.can(pet)):
            score, name = self.score(pet, *one), one[0].name
            of_each[name] = max(of_each.get(name, (-math.inf, 0, 0.0, one)), (score + self.luck(), i, score, one), key=lambda of: of[:2])
        if of_each:
            _, _, (action, people, place) = max(
                ((score + self.luck(), i, one) for _, i, score, one in of_each.values()), key=lambda of: of[:2]
            )
            shortest, longest = action["shortestSeconds"], action["longestSeconds"]
            lasts = longest if action["endsWhen"] else self.chance.uniform(shortest, longest)
            self.begin(action, people, max(1.0, lasts * pet.scaled(action["durationScaledBy"])), place)

    # ---- Doing ----

    def held(self, name: str) -> bool:
        """Whether somebody who isn't its own doer keeps it busy, or nothing may interrupt what it is in."""
        return any(one.people.get("Other") == name and one.action["occupiesOther"] for one in self.under_way)

    def begin(self, action: Entry, people: dict[str, str], seconds: float, place: str | None = None) -> None:
        self.end()
        doer, other = self.pets.get(people["Doer"]), self.pets.get(people.get("Other", ""))
        if other and action["occupiesOther"]:
            self.under_way = [one for one in self.under_way if other.name not in (one.people["Doer"], one.people.get("Other"))]
            other.doing = None
        self.did.append((self.now, people["Doer"], action.name))
        if doer:
            doer.doing = action.name
            moves = action["moves"]["what"] if action["moves"] else None
            doer.place = {"DoerToPlace": place, "DoerToOther": other.place if other else self.stands}.get(moves, doer.place)
        elif other:
            if not action["fromAfar"] or other.place not in self.in_reach(self.stands):
                self.stands = other.place
            if action["answeredWithinSeconds"] is not None and other.notices == 1:
                self.signs[other.name] = (action.name, people["Doer"], self.now)
        here = doer.place if doer else self.stands
        near = [p.name for p in self.pets.values() if p.place == here and p.name not in people.values()]
        doing, felt_after = Doing(action, people, self.now, self.now + seconds), []
        for e in action["emits"]:
            for name in near if e["to"] == "Bystanders" else [people.get(e["to"])] if people.get(e["to"]) in self.pets else []:
                asked = doer or self.pets[name]
                felt = Felt("", 0, people, action.name)
                level = e["level"] * asked.scaled(e["scaledBy"], felt) * asked.passes(e["onlyWhen"], felt)
                (felt_after if e["afterSeconds"] else doing.gives).append((name, Felt(e["signal"], level, people, action.name)))
        doing.after = [
            (name, felt, e["afterSeconds"]) for (name, felt), e in zip(felt_after, (e for e in action["emits"] if e["afterSeconds"]))
        ]
        if here:  # where it is done takes part as well
            people.setdefault("Place", here)
        self.under_way.append(doing)

    def reaching(self, pet: Pet) -> list[Felt]:
        given = [felt for one in self.under_way for name, felt in one.gives if name == pet.name]
        for other in (p for p in self.pets.values() if p is not pet and p.place == pet.place):
            for illness in map(self.o.entry, other.ailments):
                given += [Felt(e["signal"], e["level"], {"Doer": other.name}, illness.name) for e in illness["emits"]]
        return once(given) + super().reaching(pet)

    def over(self, one: Doing) -> bool:
        doer = self.pets.get(one.people["Doer"])
        early = (
            doer
            and one.action["endsWhen"]
            and self.now >= one.since + one.action["shortestSeconds"]
            and doer.passes(one.action["endsWhen"])
        )
        return self.now >= one.ends - 1e-6 or bool(early)

    def end(self) -> None:
        """Whatever is over is Completed, and what it leaves behind goes on working."""
        for one in [one for one in self.under_way if self.over(one)]:
            self.under_way.remove(one)
            self.after += [(name, felt, self.now + after) for name, felt, after in one.after]
            if (doer := self.pets.get(one.people["Doer"])) is not None:
                doer.doing = None
                tired, since = self.weary.get((doer.name, one.action.name), (0.0, self.now))
                tired *= 0.5 ** ((self.now - since) / HOUR / self.temper["boredomHalfLifeHours"])
                self.weary[doer.name, one.action.name] = (tired + (1 - tired) * self.temper["boredomStep"], self.now)

    def until(self, end: float) -> None:
        """Lets everybody live until then."""
        while self.now < end - 1e-6:
            self.end()
            busy = {name for one in self.under_way for name in (one.people["Doer"], one.people.get("Other")) if name}
            idle = [pet for pet in self.pets.values() if pet.name not in busy or (pet.doing is None and not self.held(pet.name))]
            for pet in idle:
                if not self.held(pet.name) and pet.egg_since is None:
                    self.choose(pet)
            due = [one.ends for one in self.under_way] + [ends for _, _, ends in self.after]
            waking = [one.since + one.action["shortestSeconds"] for one in self.under_way if one.action["endsWhen"]]
            self.step(
                min([LONGEST, end - self.now, *self.turns(), *(when - self.now for when in (*due, *waking) if when > self.now + 1e-6)])
            )
            self.bury()

    def step(self, seconds: float) -> None:
        began = self.now
        super().step(seconds)
        self.look(began)

    def look(self, began: float) -> None:
        """Learning: whom each has before its eyes, and where whoever was there until now has gone. Nobody asleep sees anybody go."""
        where = {
            **dict.fromkeys(self.caretakers, self.stands if self.there else None),
            **{pet.name: pet.place for pet in self.pets.values()},
        }
        for pet in (pet for pet in self.pets.values() if pet.notices == 1):
            for whom, place in where.items():
                if whom != pet.name and place == pet.place:
                    self.sighted[pet.name, whom] = (place, self.now)
                elif place is not None and self.sighted.get((pet.name, whom), (None, -1))[1] == began:
                    self.sighted[pet.name, whom] = (place, began)

    def bury(self) -> None:
        """Dying: of an ailment that can kill, and only once its player has seen that and had the time there is."""
        for pet in list(self.pets.values()):
            for name, onset in pet.ailments.items():
                illness, saw = self.o.entry(name), self.seen.get((pet.name, name), -math.inf)
                if illness["fatalAfterHours"] is not None and saw >= onset:
                    if self.now >= max(onset + illness["fatalAfterHours"] * HOUR, saw + illness["rescueHours"] * HOUR):
                        self.died[pet.name] = (name, self.now)
            if pet.name in self.died:
                del self.pets[pet.name]
                self.under_way = [one for one in self.under_way if pet.name not in one.people.values()]
                self.at_home["Hatched"] = len(self.pets)

    # ---- Players ----

    def visit(self, acts: Iterable[Act], who: str = "Owner", helps: bool = True) -> None:
        """Somebody comes, sees what there is to see of each pet, helps whoever is ill if they do, does what they came for, and goes."""
        self.there, self.stands = True, self.places[0]
        for name in list(self.pets):
            first = []
            for illness in map(self.o.entry, self.pets[name].ailments):
                self.seen.setdefault((name, illness.name), self.now)
                if self.seen[name, illness.name] < self.pets[name].ailments[illness.name]:
                    self.seen[name, illness.name] = self.now
                ways = [self.o.entry(way) for way in illness["relievedBy"]]
                ways = [way for way in ways if way["performedBy"] == "Caretaker" and "Thing" not in way["involves"]]
                first += [(way.name.removeprefix("Action_"), way["longestSeconds"] / MINUTE) for way in ways[:1]] if helps else []
            for action, minutes in (*first, *acts):
                if name in self.pets:
                    self.act(action, minutes, name, who)
        self.there = False

    def act(self, action: str, minutes: float, name: str, who: str) -> None:
        d = self.o.entry(f"Action_{action}")
        people = {"Doer": who, "Other": name, **({"Thing": "a ball"} if "Thing" in d["involves"] else {})}
        if "Other" not in d["involves"]:  # done to nobody: somebody calls something up where the pet is, if that can be called there
            del people["Other"]
            self.stands = self.pets[name].place
            if not self.pets[name].passes(d["onlyWhen"]):
                return
        if self.turned_down(d, people):
            self.declined.append((name, d.name, self.now))
            return
        self.begin(d, people, minutes * MINUTE)
        self.until(self.now + minutes * MINUTE)

    def days(
        self, count: float, visits: Callable[[int], Iterable[tuple[float, Iterable[Act], str]]], each: Callable[[], object] | None = None
    ) -> None:
        """So many days. `visits` says of each by its number when somebody comes, at which hour, to do what, and who that is."""
        first = self.now // DAY
        for number in range(math.ceil(count)):
            for hour, acts, who in visits(number):
                self.until((first + number) * DAY + hour * HOUR)
                self.visit(acts, who)
            self.until((first + number + 1) * DAY)
            if each:
                each()
