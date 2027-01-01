"""Homes that agree on eggs by the table in docs/SIMULATION.md, section 12, and by nothing else. test_agreement.py plays them.

`Home` is one copy of one home: what it saves, and what the table does with that. It is a model to try the rules with, and no part of any
simulation. `Story` is what can happen to three of them. Messages get lost, come twice, late, in another order or changed. Apps die in the
middle, phones go on from older saves, and two copies of one phone live on side by side. Nothing is let off for having been restored.

What is only written down for the test stands apart in each: a home never looks at it, so that it can't help the rules to hold.

    uv run python tools/tests/homes.py 1000000    plays so many stories, and says what came of them
"""

from __future__ import annotations

import itertools
import os
import random
import sys
from collections import Counter
from collections.abc import Callable, Iterable, Iterator
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field, replace

from morrow_ontology.kinship import APART, RELATED, Known, learn, relation

WITHIN = 2  # how many generations back count. Any number will do, and so will those below
KEPT_HOURS = (24, 72, 168)  # how long an applied input is remembered, by the version of the rules
NAMES = ("A", "B", "C")

RUNS = itertools.count(1)  # each time an app starts it draws a number that no run ever had, by true chance

type Lineages = tuple[tuple[str, Known], ...]


# ---- What is told and saved ----


@dataclass(frozen=True)
class Offer:
    """One side of a pairing: whose yes it is, and all that its pet brings."""

    key: str
    home: str
    visit: str
    parent: str
    genome: str
    lineages: Lineages
    made: int = 0  # how long after its visit began


@dataclass(frozen=True)
class Child:
    key: str
    home: str
    inherits: tuple[str, ...]


@dataclass(frozen=True)
class Pairing:
    key: str
    visit: str
    sides: tuple[Offer, Offer]
    children: tuple[Child, Child]

    def of(self, home: str) -> Offer:
        return next(side for side in self.sides if side.home == home)

    def besides(self, home: str) -> Offer:
        return next(side for side in self.sides if side.home != home)

    def child(self, home: str) -> Child:
        return next(child for child in self.children if child.home == home)


@dataclass(frozen=True)
class Seal:
    """What only `home` can make, and only it can check: that a copy of it once approved this very pairing."""

    home: str
    pairing: Pairing


@dataclass(frozen=True)
class Visit:
    pet: str
    guest: str
    friend: str  # the guest's home
    under_way: bool = True


@dataclass(frozen=True)
class Message:
    kind: str  # Meet, OfferArrives, ApprovalArrives or Refusal
    to: str
    about: object
    seal: Seal | None = None  # of an approval: that of the home that sends it
    returns: Seal | None = None  # of an approval: the one the other home once gave with its own, if that has got there
    begins: Visit | None = None  # of a Meet
    branch: str = ""  # of a Meet: the one copy of the home that this visit is with
    run: int = 0  # of a Meet: the one run of its app that this visit is with
    lineages: Lineages = ()


@dataclass(frozen=True)
class Request:
    """What a player asks of their own home, with its id and the hour it was asked in."""

    kind: str  # Consent, Withdraw, ClaimEgg or AddThing
    id: str
    hour: int
    about: str
    offer: str = ""
    number: int = 0  # which comes later of two


def brought_apart(one: Offer, other: Offer, knows: dict[str, Known] | None = None) -> bool:
    known = dict(knows or {})
    for key, told in (*one.lineages, *other.lineages):
        learn(known, key, told)
    return relation(known, one.parent, other.parent, WITHIN) == APART


# ---- A home ----


@dataclass
class Home:
    name: str
    branch: str
    pets: dict[str, str]  # by key: what it carries
    knows: dict[str, Known]  # where everybody comes from, as far as anybody told
    most: int
    lodgers: int = 0  # who lives there besides
    visits: dict[str, Visit] = field(default_factory=dict)
    offers: dict[str, Offer] = field(default_factory=dict)  # ours, and theirs that wait for our player
    pairings: dict[str, Pairing] = field(default_factory=dict)  # for good
    settled: set[tuple[str, str]] = field(default_factory=set)  # an offer of ours and what became of it, for good
    seals: dict[str, Seal | None] = field(default_factory=dict)  # by pairing that is final here: the other home's, to give back to it
    places: set[str] = field(default_factory=set)  # by our offer
    delivered: set[str] = field(default_factory=set)  # by child, for good
    eggs: list[Child] = field(default_factory=list)  # every creature that began here from one
    residents: set[str] = field(default_factory=set)  # those of them that still live here
    things: list[str] = field(default_factory=list)
    waiting: list[tuple[int, Message]] = field(default_factory=list)  # what came before its visit, since when
    applied: dict[str, int] = field(default_factory=dict)  # by id of the input: the hour
    refuses_before: int = 0
    kept_hours: int = 72
    hour: int = 0
    run: int = field(default_factory=lambda: next(RUNS))
    # Only for the test: what really happened in the life of this copy, whatever it has kept of that
    made: set[str] = field(default_factory=set)  # offers
    approved: set[str] = field(default_factory=set)  # pairings it said yes to itself
    given_up: set[str] = field(default_factory=set)  # its own offers

    KEEPS = ("visits", "offers", "pairings", "places", "delivered", "eggs", "residents", "things", "waiting", "applied", "settled", "seals")
    KEEPS += ("pets", "knows", "made", "approved", "given_up")
    sends_before_saving = False

    def copy(self) -> Home:
        other = object.__new__(type(self))
        other.__dict__.update(self.__dict__)
        for name in self.KEEPS:
            setattr(other, name, getattr(self, name).copy())
        return other

    @staticmethod
    def half_saved(before: Home, after: Home) -> Home:
        """What is left when the app dies while it saves. A boundary is saved as one, or not at all."""
        return before

    # ---- What the table asks ----

    def became(self, offer: str, what: str) -> bool:
        return (offer, what) in self.settled

    def ours(self, visit: str) -> Offer | None:
        return next((offer for offer in self.offers.values() if offer.visit == visit and offer.home == self.name), None)

    def theirs(self, visit: str) -> Offer | None:
        return next((offer for offer in self.offers.values() if offer.visit == visit and offer.home != self.name), None)

    def state(self, visit: str) -> str:
        if self.ours(visit):
            return "Offered"
        ours = [pairing.of(self.name).key for pairing in self.pairings.values() if pairing.visit == visit]
        if any(self.became(offer, "Final") for offer in ours):
            return "Final"
        return "Approved" if ours else "Open"

    def is_sure(self, ours: str) -> bool:
        """Whether a child is to come of an offer of this home, or has come."""
        return self.became(ours, "Final") and not self.became(ours, "Withdrawn")

    def is_waiting(self, ours: str) -> bool:
        """Whether an offer of this home is in something it approved, and nobody has said yet what becomes of that."""
        approved = any(pairing.of(self.name).key == ours for pairing in self.pairings.values())
        return approved and not self.became(ours, "Final") and not self.became(ours, "Refused")

    def is_spent(self, offer: Offer) -> bool:
        return any(offer.key in [side.key for side in pairing.sides] for pairing in self.pairings.values())

    def heads(self) -> int:
        return self.lodgers + len(self.residents) + len(self.places)

    def has_room(self) -> bool:
        return self.heads() < self.most

    def lineages_of(self, pet: str) -> Lineages:
        found, frontier = {}, [pet]
        for _ in range(WITHIN + 1):
            found |= {key: self.knows[key] for key in frontier if key in self.knows}
            frontier = [parent for key in frontier for parent in (self.knows.get(key) or Known()).parents or ()]
        return tuple(sorted(found.items()))

    def are_apart(self, one: Offer, other: Offer) -> bool:
        """By what both sides brought, which has to show it to anybody for good, and also by all that this home has learned up to now."""
        return brought_apart(one, other) and brought_apart(one, other, self.knows)

    def work_out(self, one: Offer, other: Offer) -> Pairing:
        """What comes of two offers, and of nothing else."""
        first, second = sorted((one, other), key=lambda offer: offer.parent)
        key = f"{first.key}+{second.key}"
        children = (
            Child(f"{key}/child/{place}", side.home, (f"{key}/origin/{place}", first.genome, second.genome))
            for place, side in enumerate((first, second), 1)
        )
        return Pairing(key, first.visit, (first, second), tuple(children))

    def is_what_we_would_write(self, told: Pairing) -> bool:
        """Letter for letter, of a pairing with our open offer in it."""
        return told.of(self.name) == self.offers[told.of(self.name).key] and told == self.work_out(*told.sides)

    def holds_together(self, told: Pairing) -> bool:
        """Otherwise it was damaged, and who knows what it said."""
        return told == self.work_out(*told.sides)

    def is_the_guests(self, theirs: Offer) -> bool:
        """Nobody makes an offer for anybody else. The homes here never lie, so no story needs this: test_agreement.py has those who do."""
        visit = self.visits[theirs.visit]
        return theirs.home == visit.friend != self.name and theirs.parent == visit.guest

    def is_ours(self, seal: Seal | None, told: Pairing) -> bool:
        """Whether this home has sealed that very pairing, in whatever copy of it."""
        return seal == Seal(self.name, told)

    # ---- What the table does ----

    def refuse(self, theirs: Offer) -> Iterator[Message]:
        """It only tells the other home that it needn't keep a place for what can't ever come to anything here. Nothing rests on it."""
        self.offers.pop(theirs.key, None)
        yield Message("Refusal", theirs.home, theirs.key)

    def drop(self, ours: str, became: str) -> None:
        self.settled.add((ours, became))
        self.offers.pop(ours, None)
        self.places.discard(ours)

    def approve(self, pairing: Pairing) -> None:
        self.pairings[pairing.key] = pairing
        self.approved.add(pairing.key)
        for side in pairing.sides:
            self.offers.pop(side.key, None)

    def look_at(self, ours: Offer, theirs: Offer) -> bool:
        """Both offers are here: approved, or ours has ended."""
        if self.are_apart(ours, theirs):
            self.approve(self.work_out(ours, theirs))
            return True
        self.drop(ours.key, "Ended")
        return False

    def our_yes(self, pairing: Pairing) -> Message:
        to = pairing.besides(self.name).home
        return Message("ApprovalArrives", to, pairing, seal=Seal(self.name, pairing), returns=self.seals.get(pairing.key))

    def make_final(self, pairing: Pairing, seal: Seal | None) -> None:
        self.settled.add((pairing.of(self.name).key, "Final"))
        self.seals.setdefault(pairing.key, seal)

    # ---- What comes ----

    def hear(self, message: Message) -> Iterator[Message]:
        if message.kind == "Meet":
            yield from self.on_Meet(message)
        elif message.kind == "ApprovalArrives":
            yield from self.on_ApprovalArrives(message.about, message.seal, message.returns)
        else:
            yield from getattr(self, f"on_{message.kind}")(message.about)

    def on_Meet(self, meet: Message) -> Iterator[Message]:
        if meet.about in self.visits or not self.is_with_us(meet):
            return
        self.visits[meet.about] = meet.begins
        for key, told in meet.lineages:
            learn(self.knows, key, told)
        yield from self.says_again(meet.begins.friend)
        early = [message for _, message in self.waiting if message.about.visit == meet.about]
        self.waiting = [(since, message) for since, message in self.waiting if message.about.visit != meet.about]
        for message in early:
            yield from self.hear(message)

    def is_with_us(self, meet: Message) -> bool:
        """A visit is between two apps that run. One that has started again since, from whatever save, has no part in it any more."""
        return meet.run == self.run

    def says_again(self, friend: str) -> Iterator[Message]:
        """Every yes it ever gave that home, whatever became of it here."""
        yield from (self.our_yes(pairing) for pairing in self.pairings.values() if pairing.besides(self.name).home == friend)

    def on_OfferArrives(self, theirs: Offer) -> Iterator[Message]:
        if theirs.visit not in self.visits:
            self.waiting.append((self.hour, Message("OfferArrives", self.name, theirs)))
        elif not self.visits[theirs.visit].under_way or self.is_spent(theirs) or not self.is_the_guests(theirs):
            pass
        elif self.state(theirs.visit) in ("Approved", "Final"):
            yield from self.refuse(theirs)
        elif (ours := self.ours(theirs.visit)) and self.look_at(ours, theirs):
            yield self.our_yes(self.work_out(ours, theirs))
        elif (before := self.theirs(theirs.visit)) is None or before.made <= theirs.made:
            if before:
                del self.offers[before.key]
            self.offers[theirs.key] = theirs

    def on_ApprovalArrives(self, told: Pairing, seal: Seal | None, returns: Seal | None) -> Iterator[Message]:
        ours, theirs = told.of(self.name), told.besides(self.name)
        if told.key in self.pairings:
            if told == self.pairings[told.key]:
                self.make_final(told, seal)
        elif ours.key in self.offers:
            if self.is_what_we_would_write(told) and self.is_the_guests(theirs):
                if self.look_at(ours, theirs):
                    self.make_final(told, seal)
                    yield self.our_yes(told)
                else:
                    yield from self.refuse(theirs)
        elif self.is_ours(returns, told):
            self.pairings[told.key] = told
            self.make_final(told, seal)
        elif self.holds_together(told):
            yield from self.refuse(theirs)

    def on_Refusal(self, ours: str) -> Iterator[Message]:
        if ours in self.offers or self.is_waiting(ours):
            self.drop(ours, "Refused")
        yield from ()

    def on_VisitEnds(self, visit: str) -> None:
        if visit in self.visits:
            self.visits[visit] = replace(self.visits[visit], under_way=False)
            if ours := self.ours(visit):
                self.drop(ours.key, "Ended")
            if theirs := self.theirs(visit):
                del self.offers[theirs.key]

    # ---- What the player asks ----

    def ask(self, request: Request) -> Iterator[Message]:
        """An input that was applied already does nothing, and one from before what is still remembered of those is refused."""
        if request.id not in self.applied and self.is_fresh(request):
            self.applied[request.id] = self.hour
            yield from getattr(self, f"ask_{request.kind}")(request)

    def is_fresh(self, request: Request) -> bool:
        return request.hour >= self.refuses_before

    def ask_Consent(self, request: Request) -> Iterator[Message]:
        visit = self.visits.get(request.about)
        if visit is None or not visit.under_way or self.state(request.about) != "Open":
            return
        if not self.has_room() or visit.pet not in self.pets or visit.friend == self.name:
            return
        theirs = self.theirs(request.about)
        brings = (visit.pet, self.pets[visit.pet], self.lineages_of(visit.pet))
        ours = Offer(request.offer, self.name, request.about, *brings, made=request.number)
        self.offers[ours.key] = ours
        self.made.add(ours.key)
        self.places.add(ours.key)
        if theirs is None:
            yield Message("OfferArrives", visit.friend, ours)
        elif self.look_at(ours, theirs):
            yield self.our_yes(self.work_out(ours, theirs))

    def ask_Withdraw(self, request: Request) -> Iterator[Message]:
        if request.about in self.offers or (self.is_waiting(request.about) and not self.became(request.about, "Withdrawn")):
            self.given_up.add(request.about)
            self.drop(request.about, "Withdrawn")
        yield from ()

    def ask_ClaimEgg(self, request: Request) -> Iterator[Message]:
        for pairing in self.pairings.values():
            ours, child = pairing.of(self.name).key, pairing.child(self.name)
            if child.key == request.about and self.is_sure(ours):
                if child.key not in self.delivered and (ours in self.places or self.has_room()):
                    self.places.discard(ours)
                    self.delivered.add(child.key)
                    self.eggs.append(child)
                    self.residents.add(child.key)
                    for side in pairing.sides:
                        for key, known in side.lineages:
                            learn(self.knows, key, known)
        yield from ()

    def ask_AddThing(self, request: Request) -> Iterator[Message]:
        self.things.append(request.id)
        yield from ()

    # ---- Going on ----

    def pass_time(self, hours: int) -> None:
        self.hour += hours
        self.refuses_before = max(self.refuses_before, self.hour - self.kept_hours)
        self.applied = {name: hour for name, hour in self.applied.items() if hour >= self.refuses_before}
        self.waiting = [(since, message) for since, message in self.waiting if since >= self.refuses_before]

    def go_on(self) -> None:
        """From its last save, after the app died or on another phone, whether or not anybody notices that. Every visit is over."""
        self.run = next(RUNS)
        for visit in [key for key, visit in self.visits.items() if visit.under_way]:
            self.on_VisitEnds(visit)

    def restored(self, branch: str, hour: int) -> Home:
        """Another copy, that goes on from this save."""
        other = self.copy()
        other.branch = branch
        other.go_on()
        other.pass_time(hour - other.hour)
        return other


# ---- What can happen to them ----


class Wrong(AssertionError):
    """Something the page promises isn't so."""


def must(so: bool, wrong: str) -> None:
    if not so:
        raise Wrong(wrong)


class Story:
    """Three homes, everything on its way between them, and every copy that was ever saved."""

    def __init__(self, seed: int, cls: type[Home] = Home) -> None:
        self.chance = random.Random(seed)
        self.count = self.hour = 0
        self.came = Counter[str]()
        self.truth, pets = self.family()
        self.lies = self.chance.random() < 0.15  # whether somebody tells of an ancestor what isn't so
        self.living: dict[str, list[Home]] = {}
        for name in NAMES:
            most = self.chance.choice([1, 2, 3, 99])
            ours = {pet: f"genes of {pet}" for pet in pets[name]}
            self.living[name] = [cls(name, self.fresh(name), ours, self.known_to(ours), most)]
        self.saves = {name: [homes[0].copy()] for name, homes in self.living.items()}
        self.on_the_way: list[Message] = []
        self.asked: list[tuple[str, Request]] = []
        self.sent: list[Message] = []  # all there ever were
        self.is_calm = False  # whether nothing goes wrong any more
        # What was really said and saved, by whichever copy
        self.told: dict[str, Child] = {}
        self.yes: dict[str, set[str]] = {}  # by pairing: the homes of which a copy said yes to it
        self.noes: dict[str, list[set[str]]] = {}  # by offer: for each time it was refused, what that copy had said yes to by then
        self.dropped: set[str] = set()  # offers their player took back before their home had approved anything with them

    def fresh(self, of: str = "") -> str:
        self.count += 1
        return f"{of}{self.count}"

    # ---- Who descends from whom ----

    def family(self) -> tuple[dict[str, Known], dict[str, list[str]]]:
        """Where everybody really comes from, and who lives with whom. The order of the pets' keys has nothing to do with their homes'."""
        truth = {f"f{i}": Known(f"f{i}", ()) for i in range(8)}
        names = [f"p{i}" for i in range(6)]
        self.chance.shuffle(names)
        founders = list(truth)
        self.chance.shuffle(founders)
        for name in names:
            if self.chance.random() < 0.75:
                truth[name] = Known(name, ())
            else:
                # Some have an ancestor in common, near or further back.
                parents = [self.child_of_two(truth, founders) if self.chance.random() < 0.3 else founders.pop() for _ in "ab"]
                truth[name] = Known(f"of {name}", tuple(parents))
                founders += [self.chance.choice(sorted(truth))] * 2
        return truth, {name: names[2 * i : 2 * i + 2] for i, name in enumerate(NAMES)}

    def child_of_two(self, truth: dict[str, Known], founders: list[str]) -> str:
        name = f"m{len(truth)}"
        truth[name] = Known(f"of {name}", tuple(self.chance.sample(sorted(set(founders)), 2)))
        return name

    def known_to(self, pets: Iterable[str]) -> dict[str, Known]:
        """What a home knows at first: all of its own pets' parents, and nearly always where those come from."""
        known, frontier = {}, list(pets)
        while frontier:
            key = frontier.pop()
            if key in pets or self.chance.random() < 0.9:
                known[key] = self.truth[key]
                frontier += self.truth[key].parents
        return known

    # ---- What happens in a home ----

    def homes(self) -> list[Home]:
        return [home for name in NAMES for home in self.living[name]]

    def anyone(self) -> Home:
        return self.chance.choice(self.homes())

    def happen(self, home: Home, what: Callable[[Home], Iterable[Message] | None]) -> Home:
        """One boundary of one home: worked out, saved, and only then told. The app can die at any point of that."""
        after = home.copy()
        sent = list(what(after) or ())
        dies = "" if self.is_calm or self.chance.random() > 0.04 else self.chance.choice(["before", "while", "after"])
        saved = {"before": home, "while": type(home).half_saved(home, after)}.get(dies, after)
        if dies:
            self.came["apps died"] += 1
            saved = saved.copy()
            saved.go_on()
        homes = self.living[home.name]
        homes[next(i for i, one in enumerate(homes) if one is home)] = saved
        if dies == "" or (dies != "after" and home.sends_before_saving):
            self.on_the_way += sent
            self.sent += sent
            for no in (message for message in sent if message.kind == "Refusal"):
                self.noes.setdefault(no.about, []).append(after.approved)
        self.look_at(home, saved)
        return saved

    def look_at(self, before: Home, home: Home) -> None:
        """What must be so of a copy at every moment, whether or not it was ever restored."""
        name = home.name
        must(home.heads() <= max(home.most, before.heads()), "more are let in than there is room for")
        must(len(home.things) == len(set(home.things)), "one request was done twice")
        must(len(home.eggs) == len({egg.key for egg in home.eggs}), "one egg came twice")
        for key in home.approved - before.approved:
            pairing = home.pairings[key]
            ours, theirs = pairing.of(name), pairing.besides(name)
            self.yes.setdefault(key, set()).add(name)
            must(ours.key in home.made, "a home said yes to what its player never did")
            must(home.are_apart(*pairing.sides), "relatives have paired")
            must(self.lies or relation(self.truth, ours.parent, theirs.parent, WITHIN) != RELATED, "relatives have paired")
            must(brought_apart(*pairing.sides), "nobody can see from what was agreed that they weren't related")
        self.dropped |= {offer for offer in home.given_up - before.given_up if not self.approved_with(home, offer)}
        spent = [home.pairings[key].of(name).key for key in home.approved & set(home.pairings)]
        must(len(spent) == len(set(spent)), "one yes went into two pairings")
        for offer in (offer for offer, became in home.settled - before.settled if became == "Refused"):
            ours = {key for key in home.approved if offer in key.split("+")}
            must(any(not ours & yeses for yeses in self.noes.get(offer, ())), "a place was given back though nobody turned that egg down")
        lost = {offer for offer in before.places - home.places if before.is_sure(offer)}
        must(len(lost) == len(home.eggs) - len(before.eggs) if lost else True, "an egg that was sure to come lost its place")
        finals = Counter[str]()
        kept = {offer.key for offer in home.offers.values() if offer.home == name and home.visits[offer.visit].under_way}
        for pairing in home.pairings.values():
            ours, child = pairing.of(name).key, pairing.child(name)
            for one in pairing.children:
                must(self.told.setdefault(one.key, one) == one, "a child is told two ways")
            must(ours not in self.dropped, "a home said yes to what its player had taken back")
            if home.became(ours, "Final"):
                # Only a phone that has forgotten says no to what its home had agreed to.
                must(self.came["phones restored"] > 0 or not home.became(ours, "Refused"), "an old no took the place of an egg that comes")
                must(self.yes.get(pairing.key) == {side.home for side in pairing.sides}, "a yes counts that nobody gave")
                finals[pairing.visit] += 1
            must(not (ours in home.given_up and child in home.eggs), "a child came that was given up")
            if child not in home.eggs and ours not in home.given_up and (home.became(ours, "Final") or home.is_waiting(ours)):
                kept.add(ours)
        must(home.places <= kept, "a place is kept for nothing")
        must(max(finals.values(), default=0) <= 1, "one visit brought a home two eggs")

    def approved_with(self, home: Home, offer: str) -> bool:
        return any(offer in key.split("+") for key in home.approved)

    # ---- Events ----

    def meet(self) -> None:
        one, other = (self.chance.choice(self.living[name]) for name in self.chance.sample(NAMES, 2))
        self.begin(one, other, self.chance.choice(sorted(one.pets)), self.chance.choice(sorted(other.pets)))

    def begin(self, one: Home, other: Home, pet: str, guest: str) -> str:
        visit = self.fresh("v")
        for home, ours, friend, theirs in ((one, pet, other, guest), (other, guest, one, pet)):
            lineages = tuple((key, self.as_told(key, told)) for key, told in friend.lineages_of(theirs))
            begins = Visit(ours, theirs, friend.name)
            self.on_the_way.append(Message("Meet", home.name, visit, begins=begins, branch=home.branch, run=home.run, lineages=lineages))
        self.sent += self.on_the_way[-2:]
        return visit

    def as_told(self, key: str, known: Known) -> Known:
        """Where somebody comes from as a friend tells it. Now and then another history has claimed the same ancestor."""
        if self.lies and not self.is_calm and key.startswith(("f", "m")) and self.chance.random() < 0.3:
            self.came["ancestors told another way"] += 1
            return Known(f"another {key}", ("x", "y"))
        return known

    def deliver(self, repeat: float = 0.2) -> None:
        if self.on_the_way:
            message = self.on_the_way[self.chance.randrange(len(self.on_the_way))]
            if self.chance.random() >= repeat:
                self.on_the_way.remove(message)
            if homes := [home for home in self.living[message.to] if message.branch in (home.branch, "")]:
                self.happen(self.chance.choice(homes), lambda home: home.hear(message))

    def hear_again(self) -> None:
        """Whatever there ever was gets somewhere once more, to any copy of that home."""
        if self.sent:
            message = self.chance.choice(self.sent)
            for one in [
                message,
                *(later for later in self.sent if message.kind == "Meet" and getattr(later.about, "visit", "") == message.about),
            ]:
                if one.to == message.to and self.living[one.to]:
                    self.happen(self.chance.choice(self.living[one.to]), lambda home, one=one: home.hear(one))

    def lose(self) -> None:
        if self.on_the_way:
            self.on_the_way.pop(self.chance.randrange(len(self.on_the_way)))

    def change_on_the_way(self) -> None:
        """What another phone says of our own pet, or of the children, isn't what it was."""
        if told := [message for message in self.on_the_way if message.kind == "ApprovalArrives"]:
            message = self.chance.choice(told)
            pairing, home = message.about, message.to
            if not self.anyone().holds_together(pairing):
                return  # Damaged once. Twice could make something whole of it again, and that is no accident.
            if (what := self.chance.random()) < 0.3:
                # It says that both had agreed, and has nothing to show for it.
                self.on_the_way[self.on_the_way.index(message)] = replace(message, returns=Seal("nobody", pairing))
                return
            if what < 0.45:
                # Another offer of ours is named than the one it is about.
                sides = tuple(replace(side, key=self.fresh(home)) if side.home == home else side for side in pairing.sides)
                changed = replace(pairing, sides=sides)
            elif what < 0.7:
                sides = [replace(side, genome="other genes") if side.home == home else side for side in pairing.sides]
                changed = Home.work_out(self.anyone(), *sides)
            else:
                children = tuple(replace(child, inherits=("something else",)) for child in pairing.children)
                changed = replace(pairing, children=children)
            self.on_the_way[self.on_the_way.index(message)] = replace(message, about=changed)

    def ask(self, home: Home, kind: str, about: str, offer: str = "") -> Home:
        request = Request(kind, self.fresh("r"), self.hour, about, offer, self.count)
        self.asked.append((home.name, request))
        return self.happen(home, lambda one: one.ask(request))

    def consent(self) -> None:
        home = self.anyone()
        if under_way := [key for key, visit in home.visits.items() if visit.under_way]:
            # A phone draws this from true chance, so no copy ever draws one that was drawn before.
            self.ask(home, "Consent", self.chance.choice(under_way), offer=self.fresh(home.name))

    def both_consent(self) -> None:
        """What the two players came for."""
        home = self.anyone()
        for visit in [key for key, visit in home.visits.items() if visit.under_way]:
            for other in [one for one in self.homes() if visit in one.visits and one.visits[visit].under_way]:
                self.ask(other, "Consent", visit, offer=self.fresh(other.name))
            break

    def withdraw(self) -> None:
        home = self.anyone()
        if home.places:
            self.ask(home, "Withdraw", self.chance.choice(sorted(home.places)))

    def claim(self) -> None:
        home = self.anyone()
        if home.pairings:
            self.ask(home, "ClaimEgg", self.chance.choice([pairing.child(home.name).key for pairing in home.pairings.values()]))

    def add_thing(self) -> None:
        self.ask(self.anyone(), "AddThing", "ball")

    def ask_again(self) -> None:
        if self.asked:
            name, request = self.chance.choice(self.asked)
            self.happen(self.chance.choice(self.living[name]), lambda home: home.ask(request))

    def part(self) -> None:
        home = self.anyone()
        if home.visits:
            visit = self.chance.choice(list(home.visits))
            self.happen(home, lambda one: one.on_VisitEnds(visit))

    def pass_time(self) -> None:
        hours = self.chance.choice([1, 20, 100])
        self.hour += hours
        for home in self.homes():
            home.pass_time(hours)

    def update(self) -> None:
        """Newer rules can keep inputs for longer, or not as long."""
        self.anyone().kept_hours = self.chance.choice(KEPT_HOURS)

    def move(self) -> None:
        """Somebody leaves home, or somebody else moves in, or the player changes how many can live there."""
        home, what = self.anyone(), self.chance.random()
        if what < 0.2:
            home.most = self.chance.choice([1, 2, 3])
        elif home.residents and what < 0.5:
            home.residents.discard(self.chance.choice(sorted(home.residents)))
        elif home.lodgers and what < 0.75:
            home.lodgers -= 1
        elif home.has_room():
            home.lodgers = home.most - len(home.residents) - len(home.places)

    def grow_up(self) -> None:
        """Another pet lives there from now on, of whom no older save knows."""
        home, name = self.anyone(), self.fresh(self.chance.choice("oq"))
        parents = tuple(self.chance.sample(sorted(self.truth), 2)) if self.chance.random() < 0.2 else ()
        self.truth[name] = Known(f"of {name}", parents)
        home.pets[name] = f"genes of {name}"
        for key, known in self.known_to([name]).items():
            learn(home.knows, key, known)

    def save(self) -> None:
        home = self.anyone()
        self.saves[home.name].append(home.copy())

    def restore(self) -> None:
        """A phone goes on from an older save: another one, because the first is broken, or both live on."""
        name = self.chance.choice(NAMES)
        homes = self.living[name]
        restored = self.chance.choice(self.saves[name]).restored(self.fresh(name), self.hour)
        if len(homes) > 1 or self.chance.random() < 0.7:
            homes.pop(self.chance.randrange(len(homes)))
        homes.append(restored)
        self.came["phones restored"] += 1

    LIKELY = {
        meet: 4,
        deliver: 30,
        lose: 2,
        consent: 6,
        both_consent: 6,
        withdraw: 2,
        claim: 3,
        part: 2,
        ask_again: 4,
        pass_time: 2,
        update: 2,
    }
    LIKELY |= {move: 2, save: 2, restore: 1, add_thing: 2, change_on_the_way: 1, grow_up: 1, hear_again: 2}

    def live(self, events: int = 60) -> None:
        for event in self.chance.choices(list(self.LIKELY), weights=list(self.LIKELY.values()), k=events):
            event(self)

    # ---- In the end ----

    def come_to_rest(self) -> None:
        """All visits end, and whoever still lives meets everybody else with nothing lost, again and again, until that is news to nobody."""
        self.on_the_way.clear()
        self.is_calm = True
        if self.chance.random() < 0.1:
            self.living[self.chance.choice(NAMES)].clear()  # a phone that never comes back
            self.came["homes that never came back"] += 1
        for home in self.homes():
            home.go_on()
        for _ in range(8):
            before = [(home.settled.copy(), set(home.pairings), home.places.copy()) for home in self.homes()]
            for one, other in ((a, b) for a in NAMES for b in NAMES if a < b):
                for i in range(len(self.living[one])):
                    for j in range(len(self.living[other])):
                        self.only_meet(self.living[one][i], self.living[other][j])
            if before == [(home.settled, set(home.pairings), home.places) for home in self.homes()]:
                return
        raise Wrong("they never come to rest")

    def only_meet(self, one: Home, other: Home) -> None:
        visit = self.begin(one, other, min(one.pets), min(other.pets))
        self.talk({one.name: one.branch, other.name: other.branch})
        for home in [home for home in self.homes() if home.branch in (one.branch, other.branch)]:
            self.happen(home, lambda after: after.on_VisitEnds(visit))

    def talk(self, branches: dict[str, str]) -> None:
        """Everything on its way gets to these two copies, in any order."""
        while self.on_the_way:
            message = self.on_the_way.pop(self.chance.randrange(len(self.on_the_way)))
            home = next(home for home in self.homes() if home.branch == (message.branch or branches[message.to]))
            self.happen(home, lambda after, message=message: after.hear(message))

    def check(self) -> None:
        agreed = {key for key, homes in self.yes.items() if len(homes) == 2}
        self.come_to_rest()
        self.came["agreed on while all that went on"] += len(agreed)
        known = {p.key for home in self.homes() for p in home.pairings.values() if home.became(p.of(home.name).key, "Final")}
        self.came["agreed on, and then no phone was left that knew"] += len(agreed - known)
        for home in self.homes():
            for pairing in list(home.pairings.values()):
                friends = self.living[pairing.besides(home.name).home]
                if not home.became(pairing.of(home.name).key, "Final"):
                    must(not any(pairing.key in friend.pairings for friend in friends), "both homes agreed on an egg, and one doesn't know")
        for name in NAMES:
            # Whatever any copy still knows to be agreed on is what every copy of both homes can have.
            agreed = {p.key: p for home in self.homes() for p in home.pairings.values() if home.became(p.of(home.name).key, "Final")}
            for i in range(len(self.living[name])):
                # Another copy of the same home can only have heard of it from the other home.
                home = self.living[name][i]
                ours = [p for p in agreed.values() if name in (side.home for side in p.sides)]
                ours = [p for p in ours if home.became(p.of(name).key, "Final") or self.living[p.besides(name).home]]
                self.claim_all(home, sorted(ours, key=lambda p: p.of(name).key not in home.places))
        self.say_yes_once_more()
        eggs = {egg.key for home in self.homes() for egg in home.eggs}
        self.came.update({"eggs that came": len(eggs), "offers that were refused": len(self.noes)})

    def claim_all(self, home: Home, agreed: list[Pairing]) -> None:
        """Its limit stays as it is. Those that have grown up move out, one after another, and then there is room."""
        # A yes that was never answered, because the other phone is gone for good. The player gives it up at last.
        for offer in sorted(ours for ours in home.places if home.is_waiting(ours)):
            must(not self.living[self.friend_in(home, offer)], "a place is kept for nothing")
            home = self.ask(home, "Withdraw", offer)
        for pairing in agreed:
            ours, child = pairing.of(home.name).key, pairing.child(home.name)
            must(home.became(ours, "Final"), "both homes agreed on an egg, and one doesn't know")
            if ours in home.given_up:
                continue
            home = self.ask(home, "ClaimEgg", child.key)
            if child not in home.eggs:
                self.came["eggs that had to wait for room"] += 1
                home.lodgers, home.residents = 0, set()
                must(len(home.places) < home.most or ours in home.places, "a place is kept for nothing")
                home = self.ask(home, "ClaimEgg", child.key)
            must(child in home.eggs, "both homes agreed on an egg, and one can't have it")
            home.residents.discard(child.key)
        must(not home.places, "a place is kept for nothing")

    def friend_in(self, home: Home, ours: str) -> str:
        return next(p.besides(home.name).home for p in home.pairings.values() if p.of(home.name).key == ours)

    def say_yes_once_more(self) -> None:
        """Whatever came before, two who both say yes now, with nothing in the way, have an egg each. And nobody waits for an answer."""
        one, other = (self.living[name][-1] for name in self.chance.sample([name for name in NAMES if self.living[name]], 2))
        pet, guest = self.chance.choice(sorted(one.pets)), self.chance.choice(sorted(other.pets))
        branches = {one.name: one.branch, other.name: other.branch}
        full, at_once = self.chance.random() < 0.2, self.chance.random() < 0.5
        one.lodgers, one.residents = 0, set()
        other.lodgers, other.residents = other.most if full else 0, set()
        visit = self.begin(one, other, pet, guest)
        self.says_yes(one, visit)
        if not at_once:
            self.talk(branches)
            must(self.now(other).theirs(visit) is not None, "a player never hears that the friend said yes")
        self.says_yes(other, visit)
        self.talk(branches)
        one, other = self.now(one), self.now(other)
        # Each looks by what it knows, so one of them can know of a tie that the other doesn't.
        brings = [Offer("", home.name, visit, whom, "", home.lineages_of(whom)) for home, whom in ((one, pet), (other, guest))]
        if not full and one.are_apart(*brings) and other.are_apart(*brings):
            must(one.state(visit) == other.state(visit) == "Final", "two said yes with nothing in the way, and no egg came of it")
            self.came["said yes once more"] += 1
        else:
            # The friend has no room yet, or one of them can't tell whether they are related. An offer can go on waiting, but no longer than
            # the visit.
            for home in (one, other):
                must(not self.happen(home, lambda after: after.on_VisitEnds(visit)).places, "a player waits for an answer that never comes")

    def says_yes(self, home: Home, visit: str) -> None:
        """Their own phone knows of the visit by then, whatever else is still on its way."""
        for meet in [message for message in self.on_the_way if message.branch == home.branch]:
            self.on_the_way.remove(meet)
            self.happen(self.now(home), lambda after, meet=meet: after.hear(meet))
        self.ask(self.now(home), "Consent", visit, offer=self.fresh(home.name))

    def now(self, home: Home) -> Home:
        return next(one for one in self.homes() if one.branch == home.branch)


def play(seed: int, cls: type[Home] = Home) -> tuple[str | None, Counter[str]]:
    """What goes wrong first in one random story, if anything does, and what came of it."""
    story = Story(seed, cls)
    try:
        story.live()
        story.check()
    except Wrong as wrong:
        return str(wrong), story.came
    return None, story.came


def play_many(seeds: range) -> tuple[list[str], Counter[str]]:
    wrong, came = [], Counter[str]()
    for seed in seeds:
        failed, what = play(seed)
        wrong += [f"story {seed}: {failed}"] if failed else []
        came.update(what)
        came.update(
            {"stories": 1, "stories with an egg": what["eggs that came"] > 0, "stories with a restored phone": what["phones restored"] > 0}
        )
    return wrong, came


def main(stories: int) -> None:
    wrong, came, at_once = [], Counter[str](), 2000
    with ProcessPoolExecutor(min(6, os.cpu_count() or 1)) as pool:
        for failed, what in pool.map(play_many, (range(i, min(i + at_once, stories)) for i in range(0, stories, at_once))):
            wrong += failed
            came.update(what)
    for name, number in came.most_common():
        print(f"{number:>12,} {name}")
    print("\n".join([f"{len(wrong)} went wrong", *wrong[:20]]))


if __name__ == "__main__":
    main(int(sys.argv[1]))
