"""Holds the table in docs/SIMULATION.md by which two homes agree on a pairing to what the page promises.

homes.py plays that table through random stories, in which everything goes wrong that can. What must hold there is in `Story.look_at`, at
every moment, and in `Story.check`, in the end. Here a short run of them is played, and each rule of the table is left out once: that has to
be caught, and for the very reason the rule is there. The cells of the table on the page are worked out by the model, one by one.
"""

from __future__ import annotations

import re
from collections.abc import Iterator
from dataclasses import replace

import pytest
from homes import WITHIN, Home, Message, Offer, Pairing, Request, Story, Visit, Wrong, play
from morrow_ontology.cli import ROOT
from morrow_ontology.kinship import APART, Known, relation

STORIES = 1500


@pytest.mark.parametrize("first", range(0, 8 * STORIES, STORIES))
def test_whatever_is_lost_repeated_late_or_restored_the_agreement_holds(first: int) -> None:
    wrong = {seed: failed for seed in range(first, first + STORIES) if (failed := play(seed)[0])}
    assert wrong == {}


# ---- The same table with one rule left out ----


class RefusesWithoutSayingWhat(Home):
    """A no says only which visit it is about, so an old one ends whatever is under way in it."""

    def refuse(self, theirs: Offer) -> Iterator[Message]:
        yield from (replace(message, about=f"visit {theirs.visit}") for message in super().refuse(theirs))

    def on_Refusal(self, ours: str) -> Iterator[Message]:
        visit = ours.removeprefix("visit ")
        approved = [pairing.of(self.name).key for pairing in self.pairings.values() if pairing.visit == visit]
        for offer in [*approved, *(offer.key for offer in [self.ours(visit)] if offer)]:
            yield from super().on_Refusal(offer)


class NamesPairingsByVisit(Home):
    """Another try in the same visit gives children of the same name."""

    def work_out(self, one: Offer, other: Offer) -> Pairing:
        made = super().work_out(one, other)
        children = tuple(replace(child, key=child.key.replace(made.key, made.visit)) for child in made.children)
        return replace(made, key=made.visit, children=children)


class ForgetsWhatItGaveUp(Home):
    def drop(self, ours: str, became: str) -> None:
        super().drop(ours, became)
        self.settled.discard((ours, "Withdrawn"))


class TakesBackItsYes(Home):
    """Giving up throws away the approval too, though the other home may have it already."""

    def ask_Withdraw(self, request: Request) -> Iterator[Message]:
        yield from super().ask_Withdraw(request)
        self.pairings = {key: p for key, p in self.pairings.items() if not self.became(p.of(self.name).key, "Withdrawn")}


class DropsAnEarlyYes(Home):
    """A yes counts only for a home that has said its own already."""

    def on_ApprovalArrives(self, told: Pairing, final: bool) -> Iterator[Message]:
        if told.of(self.name).key not in self.offers:
            yield from super().on_ApprovalArrives(told, final)


class NeverSaysItAgain(Home):
    def says_again(self, friend: str) -> Iterator[Message]:
        yield from ()


class SaysOnlyWhatItWantsAgain(Home):
    """What its own player gave up isn't told again."""

    def says_again(self, friend: str) -> Iterator[Message]:
        yield from (yes for yes in super().says_again(friend) if not self.became(yes.about.of(self.name).key, "Withdrawn"))


class NeverSaysAgainWhatWasRefused(Home):
    def says_again(self, friend: str) -> Iterator[Message]:
        for yes in super().says_again(friend):
            if yes.final or not self.became(yes.about.of(self.name).key, "Refused"):
                yield yes


class TakesOldRequests(Home):
    """A request that nobody remembers any more is done again."""

    def is_fresh(self, request: Request) -> bool:
        return True


class BringsBackOldRequests(Home):
    """How far back they are refused is worked out from what the rules say now, and not saved."""

    def is_fresh(self, request: Request) -> bool:
        return request.hour >= self.hour - self.kept_hours


class RefusesWhatItAgreedTo(Home):
    """Their offer comes a second time, and isn't known to be in what was approved."""

    def is_spent(self, offer: Offer) -> bool:
        return False


class PairsOneYesTwice(Home):
    def approve(self, pairing: Pairing) -> None:
        ours = self.offers.get(pairing.of(self.name).key)
        super().approve(pairing)
        self.offers |= {ours.key: ours} if ours else {}


class PairsTwiceInOneVisit(Home):
    def state(self, visit: str) -> str:
        return "Offered" if self.ours(visit) else "Open"


class TriesAgainAfterGivingUp(Home):
    """Once it has given up what it had approved in a visit, it makes another offer in that."""

    def state(self, visit: str) -> str:
        ours = [pairing.of(self.name).key for pairing in self.pairings.values() if pairing.visit == visit]
        stands = any(not self.became(offer, "Withdrawn") and not self.became(offer, "Refused") for offer in ours)
        return super().state(visit) if stands or self.ours(visit) else "Open"


class KeepsAPlaceAfterTheVisit(Home):
    def on_VisitEnds(self, visit: str) -> None:
        kept = self.places.copy()
        super().on_VisitEnds(visit)
        self.places = kept


class KeepsAPlaceThatWasRefused(Home):
    def on_Refusal(self, ours: str) -> Iterator[Message]:
        kept = self.places.copy()
        yield from super().on_Refusal(ours)
        self.places = kept


class GivesUpWhatIsSure(Home):
    """A no that comes when both have agreed still frees the place."""

    def on_Refusal(self, ours: str) -> Iterator[Message]:
        self.drop(ours, "Refused")
        yield from ()


class PairsWithKin(Home):
    def are_apart(self, one: Offer, other: Offer) -> bool:
        return True


class LooksOnlyAtTheOffers(Home):
    """What it learned since it made its own doesn't count."""

    def look_at(self, ours: Offer, theirs: Offer) -> bool:
        knows, self.knows = self.knows, {}
        fits = super().look_at(ours, theirs)
        self.knows = knows
        return fits


class TakesTheirYesForItsOwn(Home):
    """A yes to something nobody here knows of counts as if both had said it."""

    def on_ApprovalArrives(self, told: Pairing, final: bool) -> Iterator[Message]:
        is_known = told.key in self.pairings or told.of(self.name).key in self.offers
        yield from super().on_ApprovalArrives(told, final or not is_known)


class TakesAYesAfterTheVisit(Home):
    """An offer that ended with its visit can still be approved."""

    def on_ApprovalArrives(self, told: Pairing, final: bool) -> Iterator[Message]:
        ours = told.of(self.name)
        if told.key not in self.pairings and self.became(ours.key, "Ended") and self.are_apart(*told.sides):
            self.approve(told)
            self.make_final(told)
            yield self.our_yes(told)
        else:
            yield from super().on_ApprovalArrives(told, final)


class BelievesNoProof(Home):
    """What it has forgotten it never takes, though the other home has both yeses."""

    def on_ApprovalArrives(self, told: Pairing, final: bool) -> Iterator[Message]:
        yield from super().on_ApprovalArrives(told, final and told.key in self.pairings)


class TakesThePlaceBack(Home):
    """A place that was given back is there again once both have agreed, without asking."""

    def make_final(self, pairing: Pairing) -> None:
        super().make_final(pairing)
        ours = pairing.of(self.name).key
        if self.is_sure(ours) and pairing.child(self.name).key not in self.delivered:
            self.places.add(ours)


class LetsAnyEggIn(Home):
    """An egg without a place comes without asking whether there is room."""

    def ask_ClaimEgg(self, request: Request) -> Iterator[Message]:
        most, self.most = self.most, 999
        yield from super().ask_ClaimEgg(request)
        self.most = most


class LosesAnEggWithoutAPlace(Home):
    def ask_ClaimEgg(self, request: Request) -> Iterator[Message]:
        most, self.most = self.most, 0
        yield from super().ask_ClaimEgg(request)
        self.most = most


class KnowsAnOfferByItsKeyAlone(Home):
    """Whatever is told of its own pet under that key is taken for what it said itself."""

    def is_what_we_would_write(self, told: Pairing) -> bool:
        return told == self.work_out(*told.sides)


class SavesWhatItIsTold(Home):
    """It doesn't work the pairing out by itself."""

    def on_ApprovalArrives(self, told: Pairing, final: bool) -> Iterator[Message]:
        yield from super().on_ApprovalArrives(self.work_out(*told.sides), final)
        self.pairings |= {told.key: told} if told.key in self.pairings else {}


class FreesNobody(Home):
    """A yes that comes to nothing isn't answered."""

    def on_ApprovalArrives(self, told: Pairing, final: bool) -> Iterator[Message]:
        yield from (answer for answer in super().on_ApprovalArrives(told, final) if answer.kind != "Refusal")


class SaysNothingWhenItWont(Home):
    """Its player says yes to the friend's offer, but it has no room, and doesn't say so."""

    def ask_Consent(self, request: Request) -> Iterator[Message]:
        yield from (answer for answer in super().ask_Consent(request) if answer.kind != "Refusal")


class LosesWhatComesEarly(Home):
    """An offer that overtakes the beginning of its visit doesn't wait."""

    def on_OfferArrives(self, theirs: Offer) -> Iterator[Message]:
        if theirs.visit in self.visits:
            yield from super().on_OfferArrives(theirs)


class GoesOnVisiting(Home):
    """From an older save, or after the app died, it is still in the visit of that time."""

    def go_on(self) -> None:
        pass


class SaysItBeforeItIsSaved(Home):
    sends_before_saving = True


class SavesTheDeliveryFirst(Home):
    @staticmethod
    def half_saved(before: Home, after: Home) -> Home:
        half = after.copy()
        half.eggs, half.residents = before.eggs.copy(), before.residents.copy()
        return half


class SavesTheEggFirst(Home):
    @staticmethod
    def half_saved(before: Home, after: Home) -> Home:
        half = after.copy()
        half.delivered = before.delivered.copy()
        return half


UNKNOWN = "both homes agreed on an egg, and one doesn't know"
UNASKED = "a home said yes to what its player had taken back"
FOR_NOTHING = "a place is kept for nothing"
NOT_REFUSED = "a place was given back though nobody turned that egg down"
CROWDED = "more are let in than there is room for"
TOLD_TWICE = "a child is told two ways"

# The rule that is left out, what comes of that, and from which story on to look for it. Some need several rare things to come together, and
# wherever one is found by now the search goes on until it is.
FLAWED = [
    (RefusesWithoutSayingWhat, NOT_REFUSED, 0),
    (NamesPairingsByVisit, TOLD_TWICE, 80),
    (ForgetsWhatItGaveUp, "a child came that was given up", 1250),
    (TakesBackItsYes, NOT_REFUSED, 400),
    (DropsAnEarlyYes, "two said yes with nothing in the way, and no egg came of it", 0),
    (NeverSaysItAgain, UNKNOWN, 0),
    (SaysOnlyWhatItWantsAgain, UNKNOWN, 200),
    (TakesOldRequests, "one request was done twice", 0),
    (BringsBackOldRequests, "one request was done twice", 150),
    (RefusesWhatItAgreedTo, NOT_REFUSED, 0),
    (PairsOneYesTwice, "one yes went into two pairings", 0),
    (PairsTwiceInOneVisit, "one visit brought a home two eggs", 0),
    (KeepsAPlaceAfterTheVisit, FOR_NOTHING, 0),
    (KeepsAPlaceThatWasRefused, FOR_NOTHING, 0),
    (GivesUpWhatIsSure, "an egg that was sure to come lost its place", 250),
    (PairsWithKin, "relatives have paired", 0),
    (LooksOnlyAtTheOffers, "relatives have paired", 0),
    (TakesTheirYesForItsOwn, "a yes counts that nobody gave", 0),
    (BelievesNoProof, UNKNOWN, 0),
    (TakesThePlaceBack, CROWDED, 300),
    (LetsAnyEggIn, CROWDED, 300),
    (LosesAnEggWithoutAPlace, "both homes agreed on an egg, and one can't have it", 0),
    (KnowsAnOfferByItsKeyAlone, TOLD_TWICE, 450),
    (SavesWhatItIsTold, TOLD_TWICE, 0),
    (FreesNobody, FOR_NOTHING, 0),
    (SaysNothingWhenItWont, "a player waits for an answer that never comes", 0),
    (LosesWhatComesEarly, "a player never hears that the friend said yes", 0),
    (GoesOnVisiting, UNASKED, 600),
    (SaysItBeforeItIsSaved, "a yes counts that nobody gave", 200),
    (SavesTheDeliveryFirst, "an egg that was sure to come lost its place", 450),
    (SavesTheEggFirst, "one egg came twice", 450),
]


@pytest.mark.parametrize(("cls", "reason", "first"), FLAWED, ids=lambda one: getattr(one, "__name__", ""))
def test_a_rule_that_is_left_out_is_caught_for_what_it_is_there_for(cls: type[Home], reason: str, first: int) -> None:
    assert any(play(seed, cls)[0] == reason for seed in range(first, first + 20 * STORIES))


# ---- Told step by step ----


class Scene(Story):
    """Two homes whose pets aren't related, with room for four each. Nothing happens but what is said here."""

    def __init__(self, cls: type[Home] = Home, most: int = 4) -> None:
        super().__init__(0, cls)
        self.is_calm, self.lies = True, False
        self.truth = {"p1": Known("p1", ()), "p2": Known("p2", ())}
        # The pet whose key comes first is B's.
        self.living = {
            name: [cls(name, name, {pet: f"genes of {pet}"}, self.truth.copy(), most)] if pet else []
            for name, pet in (("A", "p2"), ("B", "p1"), ("C", ""))
        }

    def at(self, branch: str) -> Home:
        return next(home for home in self.homes() if home.branch == branch)

    def visits(self, one: str, other: str) -> str:
        """Two copies begin a visit, and each hears so."""
        visit = self.begin(self.at(one), self.at(other), *(next(iter(self.at(home).pets)) for home in (one, other)))
        for branch in (one, other):
            self.tell(branch, "Meet")
        return visit

    def tell(self, branch: str, kind: str, about: str = "") -> None:
        """One copy hears whatever of this kind is on its way to it, or only what is about one offer or pairing."""
        home = self.at(branch)
        for message in [one for one in self.on_the_way if one.kind == kind and one.to in (home.name, home.branch)]:
            if about in (getattr(message.about, "key", message.about), ""):
                self.on_the_way.remove(message)
                self.happen(self.at(branch), lambda home, message=message: home.hear(message))

    def says(self, branch: str, kind: str, about: str, offer: str = "") -> None:
        self.ask(self.at(branch), kind, about, offer)

    def goes_on(self, name: str, save: Home, branch: str, beside: bool = False) -> None:
        """A phone goes on from this save, in the place of the last one or beside it."""
        if beside:
            self.has_split = True
        else:
            self.living[name].pop()
        self.living[name].append(save.restored(branch, self.hour))

    def agree(self, visit: str, ours: str = "a1", theirs: str = "b1") -> None:
        """A offers, B approves, and each hears of the other."""
        self.says("A", "Consent", visit, ours)
        self.tell("B", "OfferArrives")
        self.says("B", "Consent", visit, theirs)
        self.tell("A", "ApprovalArrives")
        self.tell("B", "ApprovalArrives")


def child_of(scene: Scene, branch: str, pairing: str) -> str:
    home = scene.at(branch)
    return home.pairings[pairing].child(home.name).key


def test_two_say_yes_and_each_has_an_egg() -> None:
    scene = Scene()
    scene.agree(scene.visits("A", "B"))
    one, other = child_of(scene, "A", "b1+a1"), child_of(scene, "B", "b1+a1")
    # Whose parent's key comes first gets the first child, whatever the homes are called.
    assert (one, other) == ("b1+a1/child/2", "b1+a1/child/1")
    for branch, child in (("A", one), ("B", other)):
        scene.says(branch, "ClaimEgg", child)
        assert [egg.key for egg in scene.at(branch).eggs] == [child] and not scene.at(branch).places
    scene.check()


@pytest.mark.parametrize("order", [("b1+a1", "b2+a2"), ("b2+a2", "b1+a1")], ids=["the old yes first", "the new yes first"])
def test_a_restored_phone_comes_to_what_was_agreed_on_and_not_to_what_was_given_up(order: tuple[str, str]) -> None:
    """Review, finding 1. A first try is taken back, a second is agreed on, and the phone goes on from before both."""
    scene = Scene()
    save = scene.at("A").copy()
    visit = scene.visits("A", "B")
    scene.says("A", "Consent", visit, "a1")
    scene.tell("B", "OfferArrives")
    scene.says("B", "Consent", visit, "b1")
    scene.says("A", "Withdraw", "a1")
    scene.tell("A", "ApprovalArrives")
    scene.tell("B", "Refusal")
    scene.agree(visit, "a2", "b2")
    scene.says("B", "ClaimEgg", child_of(scene, "B", "b2+a2"))
    scene.goes_on("A", save, "A'")
    scene.visits("A'", "B")
    for pairing in order:
        scene.tell("A'", "ApprovalArrives", pairing)
    assert list(scene.at("A'").pairings) == ["b2+a2"]
    scene.says("A'", "ClaimEgg", child_of(scene, "A'", "b2+a2"))
    assert len(scene.at("A'").eggs) == len(scene.at("B").eggs) == 1
    scene.check()


def test_a_yes_that_was_taken_back_stays_so_when_the_phone_has_forgotten() -> None:
    """Finding 2. The player took it back before their home had agreed to anything, and nothing brings it back."""
    scene = Scene()
    save = scene.at("A").copy()
    visit = scene.visits("A", "B")
    scene.says("A", "Consent", visit, "a1")
    while_open = scene.at("A").copy()
    scene.tell("B", "OfferArrives")
    scene.says("B", "Consent", visit, "b1")
    scene.says("A", "Withdraw", "a1")
    scene.tell("A", "ApprovalArrives")
    scene.tell("B", "Refusal")
    for number, older in enumerate((save, while_open)):
        scene.goes_on("A", older, f"A{number}")
        scene.visits(f"A{number}", "B")
        scene.tell(f"A{number}", "ApprovalArrives")
        scene.tell("B", "Refusal")
        assert not scene.at(f"A{number}").pairings and not scene.at("B").places
    assert scene.at("B").settled == {("b1", "Refused")}
    scene.check()


def test_an_egg_whose_place_is_gone_waits_for_room() -> None:
    """Finding 3. A's other phone has heard of nothing and says no. Before the one that agreed says yes, somebody else moves in at B's."""
    scene = Scene()
    save = scene.at("A").copy()
    visit = scene.visits("A", "B")
    scene.at("B").lodgers = 3
    scene.says("A", "Consent", visit, "a1")
    scene.tell("B", "OfferArrives")
    scene.says("B", "Consent", visit, "b1")
    scene.goes_on("A", save, "A'", beside=True)
    scene.tell("A", "ApprovalArrives")
    scene.on_the_way.clear()  # A's yes to B is lost
    scene.visits("A'", "B")
    scene.tell("A'", "ApprovalArrives")
    scene.tell("B", "Refusal")
    assert scene.at("B").state(visit) == "Open" and not scene.at("B").places
    scene.at("B").lodgers = 4
    scene.visits("A", "B")
    scene.tell("B", "ApprovalArrives")
    child = child_of(scene, "B", "b1+a1")
    scene.says("B", "ClaimEgg", child)
    assert scene.at("B").state(visit) == "Final" and not scene.at("B").eggs and scene.at("B").heads() == 4
    scene.at("B").lodgers = 3
    scene.says("B", "ClaimEgg", child)
    assert [egg.key for egg in scene.at("B").eggs] == [child] and scene.at("B").heads() == 4
    scene.check()


def test_an_offer_stands_for_what_it_said_letter_for_letter() -> None:
    """Finding 4. The same offer comes back with another genome, in a pairing that holds together by itself."""
    scene = Scene()
    visit = scene.visits("A", "B")
    scene.says("A", "Consent", visit, "a1")
    scene.tell("B", "OfferArrives")
    scene.says("B", "Consent", visit, "b1")
    (yes,) = scene.on_the_way
    ours, theirs = yes.about.of("A"), yes.about.besides("A")
    other_genes = scene.at("A").work_out(replace(ours, genome="other genes"), theirs)
    other_ancestry = scene.at("A").work_out(replace(ours, lineages=()), theirs)
    other_child = replace(yes.about, children=(replace(yes.about.children[0], inherits=("something",)), yes.about.children[1]))
    for changed in (other_genes, other_ancestry, other_child):
        before = scene.at("A").copy()
        after = scene.happen(scene.at("A"), lambda home, changed=changed: home.hear(replace(yes, about=changed)))
        assert after == before and len(scene.on_the_way) == 1
    # Nor does one that has forgotten its own offer take another pet for its own, whoever says that both agreed.
    scene.goes_on("A", Home("A", "", {"p2": "genes of p2"}, scene.truth.copy(), 4), "A'")
    assert list(scene.at("A'").on_ApprovalArrives(other_genes, True)) == [] and not scene.at("A'").pairings


def test_what_a_home_learns_counts_until_it_says_yes_and_never_after() -> None:
    """Finding 6. Somebody else's visit tells of an ancestor in another way, while the offer is on its way."""
    for late in (False, True):
        scene = Scene()
        visit = scene.visits("A", "B")
        scene.says("A", "Consent", visit, "a1")
        scene.tell("B", "OfferArrives")
        scene.says("B", "Consent", visit, "b1")
        gossip = Message("Meet", "A", "w", begins=Visit("p2", "q", "C"), lineages=(("p1", Known("another", ("x", "y"))),))
        if late:
            scene.tell("A", "ApprovalArrives")
        scene.happen(scene.at("A"), lambda home, gossip=gossip: home.hear(gossip))
        scene.tell("A", "ApprovalArrives")
        assert scene.at("A").state(visit) == ("Final" if late else "Open")
        assert ("a1", "Ended") in scene.at("A").settled or late


@pytest.mark.parametrize(
    ("cls", "times"), [(Home, 1), (SavesTheDeliveryFirst, 0), (SavesTheEggFirst, 2)], ids=["as one", "the delivery first", "the egg first"]
)
def test_an_app_that_dies_while_an_egg_begins_has_it_once(cls: type[Home], times: int) -> None:
    """Finding 7. The player asks again as the app is back."""
    scene = Scene(cls)
    scene.agree(scene.visits("A", "B"))
    home = scene.at("A")
    child = child_of(scene, "A", "b1+a1")
    after = home.copy()
    list(after.ask(Request("ClaimEgg", "r", 0, child)))
    half = cls.half_saved(home, after)
    list(half.ask(Request("ClaimEgg", "again", 0, child)))
    assert [egg.key for egg in half.eggs] == [child] * times


def test_every_yes_is_said_again_also_one_that_was_refused() -> None:
    """Each of the two has a second phone that knows nothing, and each of those says no to what the other one's first phone agreed to. Then
    only the two first phones are left, and neither knows that the other said yes, unless one of them says it again."""

    def play_it(cls: type[Home]) -> None:
        scene = Scene(cls)
        saves = {name: scene.at(name).copy() for name in "AB"}
        visit = scene.visits("A", "B")
        scene.says("A", "Consent", visit, "a1")
        scene.says("B", "Consent", visit, "b1")
        scene.tell("A", "OfferArrives")
        scene.tell("B", "OfferArrives")
        scene.on_the_way.clear()  # both have said yes, and neither has heard so
        for name in "AB":
            scene.goes_on(name, saves[name], f"{name}'", beside=True)
        for one, other in (("A", "B'"), ("B", "A'")):
            scene.visits(one, other)
            scene.tell(other, "ApprovalArrives")
            scene.tell(one, "Refusal")
            assert (("a1" if one == "A" else "b1"), "Refused") in scene.at(one).settled
        scene.check()

    play_it(Home)
    with pytest.raises(Wrong, match=UNKNOWN):
        play_it(NeverSaysAgainWhatWasRefused)


def test_who_gives_up_what_was_approved_tries_again_on_another_visit() -> None:
    """Both give up the egg they agreed on. If they could try again right there, a phone that forgets that could have two of one visit."""

    def play_it(cls: type[Home]) -> None:
        scene = Scene(cls)
        visit = scene.visits("A", "B")
        save = scene.at("A").copy()
        scene.says("A", "Consent", visit, "a1")
        scene.says("B", "Consent", visit, "b1")
        scene.tell("A", "OfferArrives")
        scene.tell("B", "OfferArrives")
        scene.says("A", "Withdraw", "a1")
        scene.says("B", "Withdraw", "b1")
        scene.tell("A", "ApprovalArrives")
        scene.tell("B", "ApprovalArrives")
        scene.agree(visit, "a2", "b2")
        scene.goes_on("A", save, "A'")
        scene.visits("A'", "B")
        scene.tell("A'", "ApprovalArrives")

    play_it(Home)
    with pytest.raises(Wrong, match="one visit brought a home two eggs"):
        play_it(TriesAgainAfterGivingUp)


def test_a_yes_lasts_as_long_as_its_visit() -> None:
    """The player takes it back, and the phone goes on from a save in which it was still open. So such a one must not come to anything."""

    def play_it(cls: type[Home]) -> None:
        scene = Scene(cls)
        visit = scene.visits("A", "B")
        scene.says("A", "Consent", visit, "a1")
        save = scene.at("A").copy()
        scene.tell("B", "OfferArrives")
        scene.says("B", "Consent", visit, "b1")
        scene.says("A", "Withdraw", "a1")
        scene.goes_on("A", save, "A'")
        assert ("a1", "Ended") in scene.at("A'").settled
        scene.tell("A'", "ApprovalArrives")

    play_it(Home)
    with pytest.raises(Wrong, match=UNASKED):
        play_it(TakesAYesAfterTheVisit)


# ---- The page ----


def table_under(heading: str) -> list[list[str]]:
    page = (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8")
    lines = page.split(heading, 1)[1].split("\n|", 1)[1].split("\n\n", 1)[0].splitlines()
    return [[cell.strip() for cell in line.strip("|").split("|")] for line in lines]


STATES = ["Open", "Offered", "Approved", "Final"]


def offer(key: str, kin: bool = False, visit: str = "v") -> Offer:
    """One of B's."""
    ancestry = Known("p1", ("p2", "x")) if kin else Known("p1", ())
    return Offer(key, "B", visit, "p1", "genes of p1", (("p1", ancestry),))


def pairing(home: Home, ours: str, theirs: Offer) -> Pairing:
    """What comes of an offer of A's, as A would write it, and that one."""
    return home.work_out(Offer(ours, "A", theirs.visit, "p2", "genes of p2", home.lineages_of("p2")), theirs)


def a_home(state: str, refused: bool = False) -> Home:
    """A about visit v: what it has said itself is a1, and B's part of it b1. `refused`: an earlier try, a0 and b0, was approved and then
    refused."""
    home = Home("A", "A", {"p2": "genes of p2"}, {"p2": Known("p2", ())}, 4, visits={"v": Visit("p2", "p1", "B")})
    if refused:
        list(home.ask(Request("Consent", "i0", 0, "v", "a0")))
        list(home.on_OfferArrives(offer("b0")))
        list(home.on_Refusal("a0"))
    if state != "Open":
        list(home.ask(Request("Consent", "i1", 0, "v", "a1")))
    if state in ("Approved", "Final"):
        list(home.on_OfferArrives(offer("b1")))
    if state == "Final":
        list(home.on_ApprovalArrives(home.pairings["b1+a1"], False))
    assert home.state("v") == state
    return home


def asks(home: Home, kind: str, about: str, new: str = "") -> list[Message]:
    return list(home.ask(Request(kind, "now", 0, about, new)))


def says_yes(home: Home, theirs: bool = False, kin: bool = False, full: bool = False) -> list[Message]:
    if theirs:
        list(home.on_OfferArrives(offer("b2", kin)))
    home.lodgers = 4 if full else 0
    return asks(home, "Consent", "v", "a2")


def claims(home: Home, full: bool = False) -> list[Message]:
    """The egg of what is final. Nobody else lives there but for `full`."""
    home.lodgers = 4 if full else 0
    return asks(home, "ClaimEgg", "b1+a1/child/2")


# What each row of the page does to a home, and in which states that can be at all. What comes before it, a line sets up first.
EVERYWHERE, OPEN, OFFERED, FINAL = STATES, ["Open"], ["Offered"], ["Final"]
ROWS = {
    "`Consent`: the player says yes": (EVERYWHERE, False, lambda h: says_yes(h)),
    "- and their offer is here": (OPEN, False, lambda h: says_yes(h, theirs=True)),
    "- and their offer is here, but the two may be kin": (OPEN, False, lambda h: says_yes(h, theirs=True, kin=True)),
    "- and their offer is here, but our pet won't, or there is no room": (OPEN, False, lambda h: says_yes(h, theirs=True, full=True)),
    "`OfferArrives`: another offer of theirs": (EVERYWHERE, False, lambda h: list(h.on_OfferArrives(offer("b2")))),
    "- but the two may be kin": (EVERYWHERE, False, lambda h: list(h.on_OfferArrives(offer("b2", kin=True)))),
    "- that is in something we approved": (
        EVERYWHERE,
        True,
        lambda h: [answer for one in ("b0", "b1") if h.is_spent(offer(one)) for answer in h.on_OfferArrives(offer(one))],
    ),
    "`ApprovalArrives`: their yes to what we approved": (
        EVERYWHERE,
        True,
        lambda h: list(h.on_ApprovalArrives(h.pairings["b1+a1" if "b1+a1" in h.pairings else "b0+a0"], False)),
    ),
    "- to our open offer": (OFFERED, False, lambda h: list(h.on_ApprovalArrives(pairing(h, "a1", offer("b1")), False))),
    "- to our open offer, but the two may be kin": (
        OFFERED,
        False,
        lambda h: list(h.on_ApprovalArrives(pairing(h, "a1", offer("b1", kin=True)), False)),
    ),
    "- to anything else": (EVERYWHERE, False, lambda h: list(h.on_ApprovalArrives(pairing(h, "a9", offer("b9", visit="u")), False))),
    "- to anything else, and they say that both agreed": (
        EVERYWHERE,
        False,
        lambda h: list(h.on_ApprovalArrives(pairing(h, "a9", offer("b9", visit="u")), True)),
    ),
    "- that isn't what we would write, letter for letter": (
        EVERYWHERE,
        False,
        lambda h: [
            answer
            for ours in ("a1", "a9")
            for final in (False, True)
            for answer in h.on_ApprovalArrives(replace(pairing(h, ours, offer("b1")), children=()), final)
        ],
    ),
    "`Refusal`: their no to our offer": (EVERYWHERE, False, lambda h: list(h.on_Refusal("a1"))),
    "`Withdraw`: the player gives it up": (EVERYWHERE, False, lambda h: asks(h, "Withdraw", "a1")),
    "`VisitEnds`": (EVERYWHERE, False, lambda h: list(h.on_VisitEnds("v") or ())),
    "`ClaimEgg`: the player asks for the egg": (EVERYWHERE, False, lambda h: claims(h)),
    "- and its place was given back": (FINAL, False, lambda h: claims(h)),
    "- and its place was given back, and there is no room": (FINAL, False, lambda h: claims(h, full=True)),
    "- but the player had given it up": (FINAL, False, lambda h: claims(h)),
    "`Meet`: another visit of that home begins": (
        EVERYWHERE,
        True,
        lambda h: list(h.on_Meet(Message("Meet", "A", "w", begins=Visit("p2", "p1", "B")))),
    ),
}


# What a home had noted about its offer before, besides that both agreed. Then its place is gone.
NOTED = {
    "- and its place was given back": "Refused",
    "- and its place was given back, and there is no room": "Refused",
    "- but the player had given it up": "Withdrawn",
}


def told(before: Home, after: Home, sent: list[Message]) -> str:
    """What became of a home, in the words of the page: its state, what is settled, its place, the egg, and all that it sends."""
    said = [f"now {after.state('v')}"] if after.state("v") != before.state("v") else []
    said += [f"noted as {became}" for _, became in sorted(after.settled - before.settled)]
    said += ["takes a place"] if after.places - before.places else ["frees its place"] if before.places - after.places else []
    said += ["the egg begins"] * (len(after.eggs) - len(before.eggs))
    waited, waits = before.theirs("v"), after.theirs("v")
    said += ["theirs waits"] if waits and waits != waited else ["theirs goes"] if waited and not waits and not sent else []
    names = {"OfferArrives": "sends our offer", "ApprovalArrives": "sends our yes", "Refusal": "refuses theirs"}
    said += [names[one.kind] + (", and that both agreed" if one.final else "") for one in sent]
    return "; ".join(said) or "nothing"


def test_every_cell_of_the_table_is_what_the_model_does() -> None:
    head, _, *rows = table_under("**What each message does**")
    assert head[1:] == STATES
    assert [row[0] for row in rows] == list(ROWS)
    for name, *cells in rows:
        possible, earlier, happens = ROWS[name]
        for state, cell in zip(STATES, cells):
            if state not in possible:
                assert cell == "-", (name, state)
                continue
            home = a_home(state, refused=earlier and state in ("Open", "Offered"))
            if name == "`VisitEnds`" and state == "Open":
                list(home.on_OfferArrives(offer("b1")))
            if name in NOTED:
                home.drop("a1", NOTED[name])
            before = home.copy()
            sent = happens(home)
            assert told(before, home, sent) == cell, (name, state)
            # Nothing else has changed: not what was approved before, and not what is settled already.
            assert before.settled <= home.settled and before.pairings.items() <= home.pairings.items()
            if cell == "nothing" and not name.startswith(("`VisitEnds", "`Meet")):
                same = {"applied": home.applied, "settled": home.settled, "lodgers": home.lodgers}
                assert replace(before, **same) == home, (name, state)


def test_the_states_on_the_page_are_those_of_the_model() -> None:
    assert [row[0] for row in table_under("**What a home can be in**")[2:]] == STATES


def test_an_egg_that_has_come_does_not_come_again() -> None:
    home = a_home("Final")
    claims(home)
    before = home.copy()
    assert list(home.ask(Request("ClaimEgg", "once more", 0, "b1+a1/child/2"))) == [] and home.eggs == before.eggs


def test_the_model_can_tell_kin_from_others() -> None:
    """Otherwise none of the stories would show anything about relatives."""
    kin = [
        seed for seed in range(300) if relation((story := Story(seed)).truth, *next(iter(story.living.values()))[0].pets, WITHIN) != APART
    ]
    assert 5 < len(kin) < 200


def test_the_page_says_what_a_player_is_promised() -> None:
    page = (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8")
    promises = re.findall(
        r"^\d\. \*\*(.+?)\*\*", page.split("**What a player is promised.**", 1)[1].split("\n\n- ", 1)[0], flags=re.MULTILINE
    )
    assert len(promises) == 8
