"""Plays the table in docs/SIMULATION.md by which two homes agree on a pairing, and looks whether what it promises holds.

`Home` is that table and nothing more: a model to try the rules with, and no part of any simulation. Random stories lose, repeat, delay and
reorder what the homes tell each other, let phones die and go on from older saves, and let two copies of one home live on side by side.
Whatever happened, this must hold in the end:

    nobody gets two of one egg, no child is ever told two ways, whoever both agreed on can still be claimed by each home that hasn't given
    it up, no place stays reserved for nothing, and relatives never pair.

`FLAWED` takes one rule out of the table at a time. Each has to be caught, or the test would show nothing.
"""

from __future__ import annotations

import copy
import random
import re
from collections.abc import Iterator
from dataclasses import dataclass, field

import pytest
from morrow_ontology.cli import ROOT

KEPT_HOURS = 72  # any number will do: how long an applied input is remembered
STORIES = 1500


@dataclass(frozen=True)
class Offer:
    key: str
    home: str
    visit: str


@dataclass(frozen=True)
class Pairing:
    """What comes of two offers and of nothing else: whoever works it out gets the very same."""

    key: str
    visit: str
    offers: tuple[Offer, Offer]

    def of(self, home: str) -> Offer:
        return next(offer for offer in self.offers if offer.home == home)

    def besides(self, home: str) -> Offer:
        return next(offer for offer in self.offers if offer.home != home)

    def child(self, home: str) -> str:
        return f"{self.key}/child/{1 + [offer.home for offer in self.offers].index(home)}"

    def genomes(self) -> tuple[str, ...]:
        return tuple(offer.key for offer in self.offers)


@dataclass(frozen=True)
class Message:
    kind: str  # Meet, OfferArrives, ApprovalArrives or Refusal
    to: str
    about: Offer | Pairing | str


@dataclass(frozen=True)
class Request:
    """What a player asks of their own home, with its id and the hour it was asked in."""

    kind: str  # Consent, Withdraw, ClaimEgg or AddThing
    id: str
    hour: int
    about: str
    offer: str = ""


@dataclass
class Home:
    """One copy of one home, and everything it has saved."""

    name: str
    kin: bool
    most: int
    lodgers: int = 0  # who lives there besides
    restored: bool = False
    visits: dict[str, bool] = field(default_factory=dict)  # by key: whether it is under way
    offers: dict[str, Offer] = field(default_factory=dict)  # ours, and theirs that wait for our player
    pairings: dict[str, Pairing] = field(default_factory=dict)  # all that were approved here, for good
    settled: set[tuple[str, str]] = field(default_factory=set)  # offer and what became of it, for good
    places: set[str] = field(default_factory=set)  # by our offer
    eggs: list[str] = field(default_factory=list)
    things: list[str] = field(default_factory=list)
    applied: dict[str, int] = field(default_factory=dict)  # by id of the input: the hour
    hour: int = 0
    # Only for the test: what this copy gave up and said yes to, whether or not it has kept that
    gave_up: set[str] = field(default_factory=set)
    said_yes: dict[str, Pairing] = field(default_factory=dict)

    # ---- What the table asks ----

    def became(self, offer: str, *what: str) -> bool:
        return any((offer, one) in self.settled for one in what)

    def ours(self, visit: str) -> Offer | None:
        return next((o for o in self.offers.values() if (o.visit, o.home) == (visit, self.name)), None)

    def theirs(self, visit: str) -> Offer | None:
        return next((o for o in self.offers.values() if o.visit == visit and o.home != self.name), None)

    def agreed(self, visit: str) -> Pairing | None:
        """What this home has approved in a visit and still stands by: Approved or Final."""
        return next((p for p in self.pairings.values() if p.visit == visit and self.stands(p)), None)

    def stands(self, pairing: Pairing) -> bool:
        ours = pairing.of(self.name).key
        return self.became(ours, "Final") or not self.became(ours, "Refused", "Withdrawn")

    def state(self, visit: str) -> str:
        if pairing := self.agreed(visit):
            return "Final" if self.became(pairing.of(self.name).key, "Final") else "Approved"
        return "Offered" if self.ours(visit) else "Open"

    def has_room(self) -> bool:
        return self.lodgers + len(self.eggs) + len(self.places) < self.most

    # ---- What the table does ----

    def refuse(self, offer: Offer) -> Iterator[Message]:
        """A refusal is for good: this home never approves anything with that offer in it afterwards."""
        self.settled.add((offer.key, "Refused"))
        self.offers.pop(offer.key, None)
        yield Message("Refusal", offer.home, offer.key)

    def drop(self, ours: str, became: str) -> None:
        self.settled.add((ours, became))
        self.offers.pop(ours, None)
        self.places.discard(ours)

    def work_out(self, one: Offer, other: Offer) -> Pairing:
        first, second = sorted((one, other), key=lambda offer: offer.home)
        return Pairing(f"{first.key}+{second.key}", first.visit, (first, second))

    def approve(self, pairing: Pairing) -> Iterator[Message]:
        self.pairings[pairing.key] = self.said_yes[pairing.key] = pairing
        for offer in pairing.offers:
            self.offers.pop(offer.key, None)
        yield Message("ApprovalArrives", pairing.besides(self.name).home, pairing)

    def make_final(self, pairing: Pairing) -> None:
        ours = pairing.of(self.name).key
        if other := self.ours(pairing.visit):
            self.drop(other.key, "Ended")
        self.settled.add((ours, "Final"))
        self.places.add(ours)

    def look_at(self, ours: Offer, theirs: Offer) -> Iterator[Message]:
        """Both offers are here."""
        if self.kin:
            self.drop(ours.key, "Ended")
            yield from self.refuse(theirs)
        else:
            yield from self.approve(self.work_out(ours, theirs))

    # ---- What comes ----

    def hear(self, message: Message) -> Iterator[Message]:
        yield from getattr(self, f"on_{message.kind}")(message.about)

    def on_Meet(self, visit: str) -> Iterator[Message]:
        if visit not in self.visits:
            self.visits[visit] = True
            for pairing in self.pairings.values():
                yield Message("ApprovalArrives", pairing.besides(self.name).home, pairing)

    def on_OfferArrives(self, theirs: Offer) -> Iterator[Message]:
        if not self.visits.get(theirs.visit) or self.is_spent(theirs):
            return
        if self.agreed(theirs.visit):
            yield from self.refuse(theirs)
        elif self.became(theirs.key, "Refused"):
            yield from self.refuse(theirs)
        elif ours := self.ours(theirs.visit):
            yield from self.look_at(ours, theirs)
        else:
            self.offers[theirs.key] = theirs

    def on_ApprovalArrives(self, told: Pairing) -> Iterator[Message]:
        ours, theirs, standing = told.of(self.name), told.besides(self.name), self.agreed(told.visit)
        if told.key in self.pairings:
            if not self.became(ours.key, "Withdrawn") and standing in (None, told):
                if not self.became(ours.key, "Final"):
                    self.make_final(told)
        elif standing or self.is_over(ours, theirs) or not self.is_ours(ours):
            yield from self.refuse(theirs)
        elif self.kin:
            if ours.key in self.offers:
                self.drop(ours.key, "Ended")
            yield from self.refuse(theirs)
        elif self.ours(told.visit) or self.has_room():
            yield from self.approve(self.work_out(ours, theirs))
            self.make_final(told)

    def is_over(self, ours: Offer, theirs: Offer) -> bool:
        """Whether one of the two can come to nothing any more."""
        return self.is_spent(ours) or self.is_spent(theirs) or self.became(ours.key, "Withdrawn") or self.became(theirs.key, "Refused")

    def is_spent(self, offer: Offer) -> bool:
        """An offer goes into one pairing and no other, whatever becomes of that."""
        return any(offer in pairing.offers for pairing in self.pairings.values())

    def is_ours(self, offer: Offer) -> bool:
        """Whether this home made an offer. A copy that was restored can't know that of all it made."""
        return offer.key in self.offers or self.became(offer.key, "Ended", "Refused") or self.restored

    def on_Refusal(self, ours: str) -> Iterator[Message]:
        if ours in self.offers or self.is_waiting(ours):
            self.drop(ours, "Refused")
        yield from ()

    def is_waiting(self, ours: str) -> bool:
        approved = any(pairing.of(self.name).key == ours for pairing in self.pairings.values())
        return approved and not self.became(ours, "Final", "Refused", "Withdrawn")

    def on_VisitEnds(self, visit: str) -> None:
        self.visits[visit] = False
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
        return 0 <= self.hour - request.hour <= KEPT_HOURS

    def pass_time(self, hours: int) -> None:
        self.hour += hours
        self.applied = {name: hour for name, hour in self.applied.items() if self.hour - hour <= KEPT_HOURS}

    def ask_Consent(self, request: Request) -> Iterator[Message]:
        visit = request.about
        if not self.visits.get(visit) or self.state(visit) != "Open":
            return
        theirs = self.theirs(visit)
        if not self.has_room():
            yield from self.refuse(theirs) if theirs else ()
            return
        ours = self.offers[request.offer] = Offer(request.offer, self.name, visit)
        self.places.add(ours.key)
        if theirs:
            yield from self.look_at(ours, theirs)
        else:
            yield Message("OfferArrives", "B" if self.name == "A" else "A", ours)

    def ask_Withdraw(self, request: Request) -> Iterator[Message]:
        if request.about in self.offers or self.is_waiting(request.about):
            self.gave_up.add(request.about)
            self.drop(request.about, "Withdrawn")
        yield from ()

    def ask_ClaimEgg(self, request: Request) -> Iterator[Message]:
        for pairing in self.pairings.values():
            ours = pairing.of(self.name).key
            if pairing.child(self.name) == request.about and self.became(ours, "Final") and request.about not in self.eggs:
                self.places.discard(ours)
                self.eggs.append(request.about)
        yield from ()

    def ask_AddThing(self, request: Request) -> Iterator[Message]:
        self.things.append(request.id)
        yield from ()


# ---- What can happen to the two ----


class Story:
    """Two homes, everything on its way between them, and every copy that was ever saved."""

    def __init__(self, seed: int, cls: type[Home] = Home) -> None:
        self.chance = random.Random(seed)
        kin, tight = self.chance.random() < 0.15, self.chance.random() < 0.5
        self.living = {name: [cls(name, kin, most=2 if tight else 99)] for name in ("A", "B")}
        self.saves: dict[str, list[Home]] = {name: [copy.deepcopy(homes[0])] for name, homes in self.living.items()}
        self.on_the_way: list[Message] = []
        self.asked: list[tuple[str, Request]] = []
        self.told: dict[str, set[tuple[str, ...]]] = {}  # by child: all it was ever said to be made of
        self.approved: dict[str, set[str]] = {}  # by pairing: the homes of which some copy ever approved it
        self.count = 0
        self.kin, self.restores = kin, 0

    def fresh(self) -> str:
        self.count += 1
        return f"{self.count}"

    def anyone(self) -> Home:
        return self.chance.choice([home for homes in self.living.values() for home in homes])

    def send(self, messages: Iterator[Message]) -> None:
        self.on_the_way += list(messages)
        self.look_around()

    def look_around(self) -> None:
        for home in (home for homes in self.living.values() for home in homes):
            for pairing in home.pairings.values():
                self.approved.setdefault(pairing.key, set()).add(home.name)
                for name in self.living:
                    self.told.setdefault(pairing.child(name), set()).add(pairing.genomes())
                assert not self.kin, "relatives have paired"
            assert len(home.eggs) == len(set(home.eggs)), "one egg came twice"
            assert len(home.things) == len(set(home.things)), "one request was done twice"
            finals = [p.visit for p in home.pairings.values() if home.became(p.of(home.name).key, "Final")]
            assert len(finals) == len(set(finals)), "one visit led to two pairings"
            spent = [offer.key for pairing in home.pairings.values() for offer in pairing.offers]
            assert len(spent) == len(set(spent)), "one offer went into two pairings"
            for pairing in home.pairings.values():
                ours = pairing.of(home.name).key
                assert not (ours in home.gave_up and pairing.child(home.name) in home.eggs), "a child came that was given up"
            if not self.restores:
                assert home.lodgers + len(home.eggs) + len(home.places) <= home.most, "more were let in than there is room for"
                both = [p for p in home.pairings.values() if self.approved[p.key] == {"A", "B"}]
                assert not any(home.became(p.of(home.name).key, "Refused") for p in both), "a place was freed for an egg both agreed on"
        assert all(len(ways) == 1 for ways in self.told.values()), "a child is told two ways"

    # ---- Events ----

    def meet(self) -> None:
        visit = f"v{self.fresh()}"
        self.on_the_way += [Message("Meet", name, visit) for name in ("A", "B")]

    def deliver(self, repeat: float = 0.2) -> None:
        if self.on_the_way:
            message = self.on_the_way[self.chance.randrange(len(self.on_the_way))]
            if self.chance.random() >= repeat:
                self.on_the_way.remove(message)
            if homes := self.living[message.to]:
                self.send(self.chance.choice(homes).hear(message))

    def lose(self) -> None:
        if self.on_the_way:
            self.on_the_way.pop(self.chance.randrange(len(self.on_the_way)))

    def ask(self, home: Home, kind: str, about: str, offer: str = "") -> None:
        request = Request(kind, f"r{self.fresh()}", home.hour, about, offer)
        self.asked.append((home.name, request))
        self.send(home.ask(request))

    def consent(self) -> None:
        home = self.anyone()
        if under_way := [visit for visit, on in home.visits.items() if on]:
            # A phone draws this from true chance, so no copy ever draws one that was drawn before.
            self.ask(home, "Consent", self.chance.choice(under_way), offer=f"{home.name}{self.fresh()}")

    def withdraw(self) -> None:
        home = self.anyone()
        if waiting := sorted(home.places):
            self.ask(home, "Withdraw", self.chance.choice(waiting))

    def claim(self) -> None:
        home = self.anyone()
        if home.pairings:
            self.ask(home, "ClaimEgg", self.chance.choice(sorted(p.child(home.name) for p in home.pairings.values())))

    def add_thing(self) -> None:
        self.ask(self.anyone(), "AddThing", "ball")

    def ask_again(self) -> None:
        if self.asked:
            name, request = self.chance.choice(self.asked)
            if self.living[name]:
                self.send(self.chance.choice(self.living[name]).ask(request))

    def part(self) -> None:
        home = self.anyone()
        if home.visits:
            home.on_VisitEnds(self.chance.choice(sorted(home.visits)))

    def pass_time(self) -> None:
        self.anyone().pass_time(self.chance.choice([1, 40, 100]))

    def move(self) -> None:
        home = self.anyone()
        home.lodgers = 0 if home.lodgers else int(home.has_room())

    def save(self) -> None:
        home = self.anyone()
        self.saves[home.name].append(copy.deepcopy(home))

    def restore(self) -> None:
        """A phone goes on from an older save: another one, because the first is broken, or both live on."""
        name = self.chance.choice(["A", "B"])
        old = copy.deepcopy(self.chance.choice(self.saves[name]))
        old.restored, self.restores = True, self.restores + 1
        if self.chance.random() < 0.7 or len(self.living[name]) > 1:
            self.living[name].pop(self.chance.randrange(len(self.living[name])))
        self.living[name].append(old)

    def live(self, events: int = 45) -> None:
        likely = {self.meet: 3, self.deliver: 16, self.lose: 3, self.consent: 9, self.withdraw: 2, self.claim: 2, self.part: 2}
        likely |= {self.ask_again: 2, self.pass_time: 1, self.move: 1, self.save: 2, self.restore: 1, self.add_thing: 1}
        for event in self.chance.choices(list(likely), weights=list(likely.values()), k=events):
            event()
            self.look_around()

    # ---- In the end ----

    def come_to_rest(self) -> None:
        """Everybody makes room, all visits end, and every two copies that still live meet once more with nothing lost."""
        for home in (home for homes in self.living.values() for home in homes):
            home.lodgers, home.most = 0, 99
            for visit in list(home.visits):
                home.on_VisitEnds(visit)
        self.on_the_way.clear()
        for _ in range(3):
            for one in self.living["A"]:
                for other in self.living["B"]:
                    pair, visit = {"A": one, "B": other}, f"v{self.fresh()}"
                    waiting = [Message("Meet", name, visit) for name in pair]
                    while waiting:
                        message = waiting.pop(self.chance.randrange(len(waiting)))
                        waiting += pair[message.to].hear(message)
                        self.look_around()
                    for home in pair.values():
                        home.on_VisitEnds(visit)

    def check(self) -> None:
        self.come_to_rest()
        for home in (home for homes in self.living.values() for home in homes):
            # What only a phone knew that is gone can't be known by anyone.
            known = {key: p for one in self.living["B" if home.name == "A" else "A"] for key, p in one.said_yes.items()}
            known |= {p.key: p for p in home.pairings.values() if home.became(p.of(home.name).key, "Final")}
            wanted = {p.of(home.name).key for p in home.pairings.values() if home.became(p.of(home.name).key, "Final")}
            unclaimed = {p.of(home.name).key for p in home.pairings.values() if p.child(home.name) not in home.eggs} & wanted
            assert home.places == unclaimed, "a place is kept for nothing, or none for a child that is to come"
            for pairing in (known[key] for key in sorted(known) if self.approved[key] == {"A", "B"}):
                ours, theirs, child = pairing.of(home.name).key, pairing.besides(home.name).key, pairing.child(home.name)
                another = home.agreed(pairing.visit) not in (None, pairing)
                if ours in home.gave_up or another or home.became(theirs, "Refused"):
                    continue
                self.ask(home, "ClaimEgg", child)
                assert child in home.eggs, "both homes agreed on a child, and one can't have it"


def play(cls: type[Home], stories: int = STORIES, seed: int = 0) -> str | None:
    """What goes wrong first in so many random stories, or None."""
    for number in range(seed, seed + stories):
        story = Story(number, cls)
        try:
            story.live()
            story.check()
        except AssertionError as wrong:
            return f"story {number}: {str(wrong).splitlines()[0]}"
    return None


@pytest.mark.parametrize("seed", range(0, 8 * STORIES, STORIES))
def test_whatever_is_lost_repeated_late_or_restored_the_agreement_holds(seed: int) -> None:
    assert play(Home, seed=seed) is None


# ---- The same table with one rule taken out ----


class RefusesWithoutSayingWhat(Home):
    """B1. A refusal says only which visit it is about, so an old one ends whatever is under way in it."""

    def refuse(self, offer: Offer) -> Iterator[Message]:
        for message in super().refuse(offer):
            yield Message("Refusal", message.to, f"visit {offer.visit}")

    def on_Refusal(self, ours: str) -> Iterator[Message]:
        visit = ours.removeprefix("visit ")
        for pairing in [p for p in self.pairings.values() if p.visit == visit]:
            self.drop(pairing.of(self.name).key, "Refused")
            del self.pairings[pairing.key]
        if offer := self.ours(visit):
            self.drop(offer.key, "Refused")
        yield from ()


class NamesPairingsByVisit(Home):
    """B2. Another try in the same visit gives children of the same name."""

    def work_out(self, one: Offer, other: Offer) -> Pairing:
        return Pairing(one.visit, one.visit, super().work_out(one, other).offers)


class ForgetsWhatItWithdrew(Home):
    """B3. Nothing says afterwards that the player gave it up."""

    def drop(self, ours: str, became: str) -> None:
        super().drop(ours, became)
        if became == "Withdrawn":
            self.settled.discard((ours, became))
            self.settled.add((ours, "Ended"))


class TakesBackItsYes(Home):
    """B3. Withdrawing throws away the approval too, though the other home may never have got it."""

    def ask_Withdraw(self, request: Request) -> Iterator[Message]:
        yield from super().ask_Withdraw(request)
        for pairing in [p for p in self.pairings.values() if p.of(self.name).key in self.gave_up]:
            del self.pairings[pairing.key]


class DropsAnEarlyYes(Home):
    """S17. An approval counts only for a home that has approved already."""

    def on_ApprovalArrives(self, told: Pairing) -> Iterator[Message]:
        if told.key in self.pairings:
            yield from super().on_ApprovalArrives(told)


class NeverSaysItAgain(Home):
    """An approval is sent once, and whoever didn't get it waits for good."""

    def on_Meet(self, visit: str) -> Iterator[Message]:
        self.visits.setdefault(visit, True)
        yield from ()


class TakesOldRequests(Home):
    """S16. A request that nobody remembers any more is done again."""

    def is_fresh(self, request: Request) -> bool:
        return True


class PairsOneOfferTwice(Home):
    """After a withdrawal and another try each home binds the same offer to another one."""

    def is_spent(self, offer: Offer) -> bool:
        return False


class PairsTwiceInOneVisit(Home):
    def agreed(self, visit: str) -> Pairing | None:
        found = super().agreed(visit)
        return None if found and self.became(found.of(self.name).key, "Final") else found


class ForgetsAPlace(Home):
    """A place is kept for an offer though its visit is over."""

    def on_VisitEnds(self, visit: str) -> None:
        kept = set(self.places)
        super().on_VisitEnds(visit)
        self.places = kept


class PairsWithKin(Home):
    def look_at(self, ours: Offer, theirs: Offer) -> Iterator[Message]:
        yield from self.approve(self.work_out(ours, theirs))


FLAWED = [
    RefusesWithoutSayingWhat,
    NamesPairingsByVisit,
    ForgetsWhatItWithdrew,
    TakesBackItsYes,
    DropsAnEarlyYes,
    NeverSaysItAgain,
    TakesOldRequests,
    PairsOneOfferTwice,
    PairsTwiceInOneVisit,
    ForgetsAPlace,
    PairsWithKin,
]


@pytest.mark.parametrize("cls", FLAWED, ids=lambda cls: cls.__name__)
def test_no_rule_of_the_table_can_be_left_out(cls: type[Home]) -> None:
    # The first story that shows it is enough. Some need several rare things to come together.
    assert play(cls, stories=30 * STORIES) is not None


# ---- The single cases of the review ----


def homes(**fields: object) -> tuple[Home, Home]:
    return Home("A", False, 9, **fields), Home("B", False, 9, **fields)


def wish(home: Home, visit: str, offer: str) -> list[Message]:
    return list(home.ask(Request("Consent", f"wish-{offer}", home.hour, visit, offer)))


def hear(home: Home, *messages: Message) -> list[Message]:
    return [answer for message in messages for answer in home.hear(message)]


def met(visit: str = "v") -> tuple[Home, Home]:
    a, b = homes()
    hear(a, Message("Meet", "A", visit))
    hear(b, Message("Meet", "B", visit))
    return a, b


def test_a_late_refusal_ends_only_what_it_refused() -> None:
    """B1."""
    a, b = met()
    b.lodgers = 9  # so that b says no at first
    hear(b, *wish(a, "v", "a1"))
    late = wish(b, "v", "b1")
    assert [message.kind for message in late] == ["Refusal"]
    b.lodgers = 0
    list(a.ask(Request("Withdraw", "w", 0, "a1")))
    yes = hear(b, *wish(a, "v", "a2")) + wish(b, "v", "b2")
    answer = hear(a, *yes)
    assert a.state("v") == "Final"
    hear(a, *late)
    hear(b, *answer)
    assert (a.state("v"), b.state("v"), a.places, b.places) == ("Final", "Final", {"a2"}, {"b2"})


def test_another_try_after_a_restore_gives_other_children() -> None:
    """B2."""
    a, b = met()
    old = copy.deepcopy((a, b))
    hear(a, *hear(b, *wish(a, "v", "a1")), *wish(b, "v", "b1"))
    a2, b2 = old
    hear(a2, *hear(b2, *wish(a2, "v", "a2")), *wish(b2, "v", "b2"))
    (one,), (other,) = a.pairings.values(), a2.pairings.values()
    assert one.child("A") != other.child("A") and one.visit == other.visit


def test_who_withdraws_gives_up_only_their_own_child() -> None:
    """B3. Both approved, neither yes got through, and one of the two gives up."""
    a, b = met()
    hear(b, *wish(a, "v", "a1"))
    yes = wish(b, "v", "b1")  # which gets lost
    assert [message.kind for message in yes] == ["ApprovalArrives"]
    list(b.ask(Request("Withdraw", "w", 0, "b1")))
    a.on_VisitEnds("v")
    hear(a, *hear(b, Message("Meet", "B", "later")))
    assert a.state("v") == "Final" and b.state("v") == "Open" and not b.places
    b.pass_time(1000)
    list(b.ask(Request("Consent", "wish-b1", 0, "v", "b1")))
    hear(b, *hear(a, Message("Meet", "A", "later")))
    list(b.ask(Request("ClaimEgg", "c", b.hour, next(iter(b.pairings.values())).child("B"))))
    assert not b.places and not b.eggs


def test_a_yes_that_overtakes_its_offer_is_enough() -> None:
    """S17. It holds all that the offer would have brought."""
    a, b = met()
    hear(b, *wish(a, "v", "a1"))
    hear(a, *wish(b, "v", "b1"))
    assert a.state("v") == "Final"


def test_a_home_that_never_made_an_offer_is_given_no_child() -> None:
    """Only a copy that was restored can have forgotten one."""
    for restored, state in ((False, "Open"), (True, "Final")):
        a = Home("A", False, 9, restored=restored)
        told = a.work_out(Offer("a1", "A", "v"), Offer("b1", "B", "v"))
        answer = hear(a, Message("ApprovalArrives", "A", told))
        assert (a.state("v"), answer[0].kind) == (state, "ApprovalArrives" if restored else "Refusal")


# ---- The page ----


def table_under(heading: str) -> list[list[str]]:
    page = (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8")
    lines = page.split(heading, 1)[1].split("\n|", 1)[1].split("\n\n", 1)[0].splitlines()
    return [[cell.strip(" `*") for cell in re.split(r"(?<!\\)\|", line.strip("|"))] for line in lines]


def test_the_page_has_the_states_and_messages_of_the_model() -> None:
    states = [row[0] for row in table_under("**What a home can be in**")[2:]]
    assert states == ["Open", "Offered", "Approved", "Final"]
    head, _, *rows = table_under("**What each message does**")
    assert head[1:] == states
    heard = {name.split("_", 1)[1] for name in dir(Home) if name.startswith(("on_", "ask_"))} - {"Meet", "AddThing"}
    assert {row[0] for row in rows} == heard


def in_state(state: str) -> Home:
    """Home a in one state about visit v, by what brings it there."""
    a, b = met()
    offer = wish(a, "v", "a1") if state != "Open" else []
    yes = hear(b, *offer) + wish(b, "v", "b1")
    if state == "Approved":
        hear(a, Message("OfferArrives", "A", Offer("b1", "B", "v")))
    elif state == "Final":
        hear(a, *yes)
    assert a.state("v") == state
    return a


def test_where_the_page_says_that_nothing_happens_nothing_does() -> None:
    said = 0
    head, _, *rows = table_under("**What each message does**")
    for message, *cells in rows:
        for state, cell in zip(head[1:], cells):
            home = in_state(state)
            if (message, state) == ("VisitEnds", "Open"):
                hear(home, Message("OfferArrives", "A", Offer("b1", "B", "v")))
            before = copy.deepcopy(home)
            if message in ("Consent", "Withdraw", "ClaimEgg"):
                about = {"Consent": "v", "Withdraw": "a1", "ClaimEgg": "a1+b1/child/1"}[message]
                sent = list(getattr(home, f"ask_{message}")(Request(message, "r", 0, about, "a2")))
            else:
                b1 = Offer("b1", "B", "v")
                yes = home.work_out(Offer("a1", "A", "v"), b1)
                about = {"VisitEnds": "v", "OfferArrives": b1, "ApprovalArrives": yes, "Refusal": "a1"}[message]
                sent = list(getattr(home, f"on_{message}")(about) or ())
            home.visits = before.visits  # that the visit is over is nothing about the pairing
            assert (home == before and not sent) == cell.startswith("nothing"), (message, state, cell)
            said += cell.startswith("nothing")
    assert said > 10
