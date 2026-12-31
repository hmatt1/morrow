"""What is between two: missing somebody, holding that against them and forgiving them, and being partners."""

from __future__ import annotations

import math
import random
from collections.abc import Callable
from dataclasses import dataclass, field

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import PARTNERS, reach, withheld
from morrow_ontology.stories import read_all

DAY = 86400
BEGINS = 200 * DAY  # when Bramble comes to visit, in the story of the promise
TOWARD_OTHER = {"quantity": "life:Reading_Missing", "about": "Other"}
MISSED = {"quantity": "life:Reading_Missing", "about": "Doer"}


def retold(change: Callable[[dict[str, dict]], object], file: str = "promise") -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def knows(whom: str, *bonds: dict, met: int = 0, together: int = 100) -> dict:
    return {"withWhom": f"life:{whom}", "metSecond": met, "togetherSecond": together, **({"bonds": list(bonds)} if bonds else {})}


def related(who: str, *relations: dict, file: str = "promise") -> Callable[[Copy], object]:
    return retold(lambda told: told[who].update(relations=list(relations)), file)


def two_at_home(first: tuple[dict, ...], second: tuple[dict, ...], **moss: object) -> Callable[[Copy], object]:
    """Pip and Moss live in one room, and each knows something of the other."""

    def change(told: dict[str, dict]) -> None:
        told["Pip"].update(relations=[knows("Moss", *first)])
        told["Moss"].update(relations=[knows("Pip", *second)], **moss)

    return retold(change, "touch")


def kin_promise(told: dict[str, dict]) -> None:
    """The guest is Pip's child by another name, as its own world says."""
    lineage = {"key": "birch/1/5", "geneticOrigin": "birch/1/5", "firstParentKey": "alder/1/5", "secondParentKey": "cedar/1/9"}
    told["Story"]["worlds"][0]["inputs"][0]["payload"]["introduces"]["lineages"] = [lineage]


def unknown_promise(told: dict[str, dict]) -> None:
    told["Story"]["worlds"][0]["inputs"][0]["payload"]["introduces"]["lineages"] = [{"key": "birch/1/5", "geneticOrigin": "birch/1/5"}]


def deadly_longing(c: Copy) -> None:
    c.add(
        "Influence_LongingOnWarmth",
        "InfluenceDefinition",
        cause="life:State_Longing",
        effect="life:State_Warmth",
        strength=-0.1,
        strengthPer="life:Timescale_Hour",
        responseCurve="Linear",
    )


def touch_needs_trust(c: Copy) -> None:
    """Being held only helps against sulking from somebody who has never been away."""
    trusted = [{"expects": "life:Dimension_Constant", "about": "Doer", "side": "Good"}]
    c.set("Influence_TouchOnSulking", scaledBy=trusted)
    c.remove("Influence_NoveltyOnSulking")


MISSING: dict[str, Case] = {
    "missing a blanket": Case(
        lambda c: c.set("Action_BringForComfort", appeal=[{"weight": 1, "scaledBy": [{**TOWARD_OTHER, "about": "Thing"}]}]),
        "Only a reading of what is between two is read toward somebody",
    ),
    "being tired toward somebody": Case(
        lambda c: c.set("Action_RunToMeet", appeal=[{"weight": 1, "scaledBy": [{"quantity": "life:State_Tiredness", "about": "Other"}]}]),
        "Only a reading of what is between two is read toward somebody",
    ),
    "how much somebody else is missing it": Case(
        lambda c: c.set("Action_RunToMeet", appeal=[{"weight": 1, "scaledBy": [{**TOWARD_OTHER, "of": "Other"}]}]),
        "it is always Self's own, so there is no of",
    ),
    "missing whoever isn't there": Case(
        lambda c: c.set("Drive_Comfort", scaledBy=[MISSED]), "Drive_Comfort.scaledBy[0] speaks of a Doer, but a Drive has none"
    ),
    "a grudge that nothing makes up for": Case(
        lambda c: c.remove("Influence_TouchOnSulking", "Influence_NoveltyOnSulking"),
        "Dimension_Constant holds it against somebody that they were away, but nothing a caretaker does makes up for it",
    ),
    "a grudge that only whoever was never away can make up for": Case(
        touch_needs_trust, "Dimension_Constant holds it against somebody that they were away, but nothing a caretaker does makes up for it"
    ),
    "a grudge for which it turns down what would make up for it": Case(
        lambda c: [
            c.set(f"Action_{name}", declinedWhen=[{"expects": "life:Dimension_Constant", "about": "Doer", "below": -0.2}])
            for name in ("Cuddle", "BrushCoat", "PlayCatch")
        ],
        "Dimension_Constant holds it against somebody that they were away, but nothing a caretaker does makes up for it",
    ),
    "dying of having been left": Case(
        deadly_longing, "Illness_Hypothermia can kill, and being left brings on State_Warmth, so a pet could die of missing somebody"
    ),
    "missing whom it can never care for": Case(
        # Only a thing ever fills it, so nobody is ever expected to.
        lambda c: c.set("Reading_Missing", reckonedFrom={"tie": "Apart", "caredFor": "life:Dimension_Nourishing"}),
        "Reading_Missing is always 0",
    ),
}

PROMISE = "life:Dimension_Fun"
PARTNERSHIP: dict[str, Case] = {
    "partners who may be brother and sister": Case(
        lambda c: c.set("Action_PromiseEachOther", notWithin=None), "Close relatives never become partners", "NoBondWithKinRule"
    ),
    "partners who may be parent and child": Case(
        lambda c: c.set("Action_PromiseEachOther", notWithin=0), "Close relatives never become partners"
    ),
    "a romp that asks who is related": Case(
        lambda c: c.set("Action_Romp", notWithin=2), "Who is related matters only to what begins a bond, so no other action has notWithin"
    ),
    "a partner who wasn't asked": Case(
        lambda c: c.set("Action_PromiseEachOther", declinedWhen=None), "A bond is between two creatures who both want it"
    ),
    "partners by accident": Case(
        lambda c: c.set("Action_PromiseEachOther", onlyWhen=None), "A bond is between two creatures who both want it"
    ),
    "a caretaker as a partner": Case(
        lambda c: c.set("Action_PromiseEachOther", otherIs=["Hatched", "Caretaker"]), "A bond is between two creatures who both want it"
    ),
    "parting where nobody was ever a partner": Case(
        lambda c: (
            c.set("Action_PromiseEachOther", bond=None, notWithin=None),
            c.set("Action_PartWays", keptFor="A game in which there are partners."),
        ),
        "Reading_Partnership is always 0: nothing that can be or grow gives it anything",
    ),
    # What a story starts with, and what is agreed on in it
    "a promise between parent and child": Case(
        retold(
            lambda told: (
                told["Pip"].update(relations=[knows("Wren", {"startSecond": 150 * DAY}, met=110 * DAY, together=199 * DAY)]),
                told["Wren"].update(relations=[knows("Pip", {"startSecond": 150 * DAY}, met=110 * DAY, together=199 * DAY)]),
            )
        ),
        "makes alder/1/5 and alder/1/2/c0+cedar/1/2/60/child/1 partners, but they are close relatives (rule: Game 9)",
        "check_partners_are_no_kin",
    ),
    "a promise to a guest who is kin": Case(
        retold(kin_promise), "makes alder/1/5 and birch/1/5 partners, but they are close relatives", "check_partners_are_no_kin"
    ),
    "a promise to a guest of unknown family": Case(
        retold(unknown_promise), "partners, but too little of their ancestry is known to rule out kin", "check_partners_are_no_kin"
    ),
    "a partner who doesn't know": Case(
        two_at_home(({"startSecond": 50},), ()), "makes Moss a partner, but Moss knows nothing of that, and both live here"
    ),
    "a bond older than the two have known each other": Case(
        retold(lambda told: told["Pip"].update(relations=[knows("Moss", {"startSecond": 50, "endedSecond": 60}, met=70)]), "touch"),
        "began at 50, but the two only met at 70",
    ),
    "a second bond while the first lasts": Case(
        two_at_home(({"startSecond": 50}, {"startSecond": 70}), ({"startSecond": 50},)), "still lasted"
    ),
    "a bond that outlives one of them": Case(
        two_at_home(({"startSecond": 50},), ({"startSecond": 50},), isPet=False, death={"second": 5000}),
        "still lasts, but Moss has died, and that ends a bond",
    ),
    "its owner as a partner": Case(
        related("Pip", knows("Owner", {"startSecond": 50}), file="touch"), "makes Owner a partner, but a bond is between two creatures"
    ),
    "knowing itself": Case(related("Pip", knows("Pip"), file="touch"), "is between Pip and itself"),
    "having done something together before they met": Case(
        related("Pip", knows("Moss", met=200, together=100), file="touch"), "Pip.relations[0].metSecond"
    ),
}

BROKEN: dict[str, Case] = {**MISSING, **PARTNERSHIP}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


GROWN = {"noneOf": [{"circumstance": "life:Circumstance_NotGrown"}]}
FOND_OF_DOER = {"expects": PROMISE, "about": "Doer", "firsthand": True}
A_PARTNER = {"quantity": "life:Reading_Partnership", "atLeast": 0}


def eggs_from_partners(c: Copy) -> None:
    partners = {"quantity": "life:Reading_Partnership", "about": "Other", "atLeast": 0}
    c.set("Pairing_Friends", alsoWhen=[{"duringStage": "life:LifeStage_Adult"}, partners])


HONEST = {
    "eggs only between partners": eggs_from_partners,
    "somebody with several partners": lambda c: (
        c.set("Action_PromiseEachOther", onlyWhen=[{"expects": PROMISE, "about": "Other", "firsthand": True, "atLeast": 0.4}, GROWN]),
        c.set("Action_PromiseEachOther", declinedWhen=[{"anyOf": [{**FOND_OF_DOER, "below": 0.4}, {**A_PARTNER, "about": "Doer"}]}]),
        c.set("Circumstance_HasPartner", keptFor="A diary that says so."),
    ),
    "longing that upsets it": lambda c: c.add(
        "Influence_LongingOnStress",
        "InfluenceDefinition",
        cause="life:State_Longing",
        effect="life:State_Stress",
        strength=0.02,
        strengthPer="life:Timescale_Hour",
        responseCurve="Linear",
    ),
    "a rule against partners of one family that is lifted": lambda c: (c.lift("Game9"), c.set("Action_PromiseEachOther", notWithin=None)),
    "two at home who were partners once": two_at_home(
        ({"startSecond": 50, "endedSecond": 60}, {"startSecond": 70}), ({"startSecond": 50, "endedSecond": 60}, {"startSecond": 70})
    ),
    "a widow": two_at_home(
        ({"startSecond": 50, "endedSecond": 5000},), ({"startSecond": 50, "endedSecond": 5000},), isPet=False, death={"second": 5000}
    ),
    "a game in which nobody is ever missed": lambda c: (
        [(c.root / "ontology/samples/stories" / f"{file}.jsonld").unlink() for file in ("left-alone", "long-life")],
        c.remove("Reading_Missing", "Influence_MissingOnLonging", "Influence_ReunionOnSulking", "Action_RunToMeet", "Dimension_Constant"),
        c.remove("State_Longing", "Expression_Longing", "Happening_DayOfLoss", "Influence_RemembranceOnLonging", "Signal_Remembrance"),
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


# ---- What can come about ----


def test_anybody_can_be_missed_and_only_creatures_can_be_partners() -> None:
    can = reach(real())
    assert {"Creature", "Caretaker", "Guest"} <= can.partners["Known"] <= set(PARTNERS)
    assert can.partners["Bond"] == {"Creature", "Guest"}


def test_what_missing_somebody_pushes_teaches_nothing_to_what_it_rests_on() -> None:
    """Else whoever is loved would be loved less for having been away, by nothing but the love."""
    o = real()
    push = o.entry("Influence_ReunionOnSulking")
    cared = o.entry("Reading_Missing")["reckonedFrom"]["caredFor"]
    assert o.entry(cared)["learnsFrom"] != push["effect"] == o.entry("Dimension_Constant")["learnsFrom"]


def test_nobody_is_left_by_closing_the_app() -> None:
    """Nothing that is saved of two, or worked out from it, has a field that could tell whether the app was open."""
    o = real()
    fields = {f.name for name in ("Relation", "Bond", "BetweenTwo") for f in o.classes[name].fields.values()}
    assert fields == {"withWhom", "metSecond", "togetherSecond", "bonds", "startSecond", "endedSecond", "tie", "caredFor"}


def test_whoever_was_away_can_still_help_a_pet_in_danger() -> None:
    """A grudge keeps nobody from saving it."""
    o = real()
    for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None):
        saving = [o.entry(name) for name in illness["relievedBy"] if o.entry(name)["emergency"]]
        assert saving and not any(action["declinedWhen"] for action in saving)
        assert not {action.name for action in saving} & set(withheld(o, illness))


# ---- How much somebody is missed, as docs/SIMULATION.md has it ----


@dataclass
class Tie:
    """One relation, and what speaks for the other in the dimension it is cared for in."""

    good: float = 0.0
    together: float | None = None

    def missed(self, now: float, full: float = 3.0) -> float:
        if self.together is None:
            return 0.0
        return min(1.0, (now - self.together) / DAY / full) * self.good / (self.good + 0.6)


def test_who_is_dear_is_missed_more_and_longer_and_a_stranger_never() -> None:
    dear, friend, stranger = Tie(5, 0), Tie(0.3, 0), Tie(0, 0)
    for days in (1, 2, 5):
        assert dear.missed(days * DAY) > friend.missed(days * DAY) > stranger.missed(days * DAY) == 0
    assert dear.missed(2 * DAY) > dear.missed(DAY) and Tie(5).missed(9 * DAY) == 0
    assert friend.missed(1000 * DAY) < 0.4 < dear.missed(3 * DAY), "time alone makes nobody dear"
    after = [Tie(5 * 0.5 ** (days / 30), 0).missed(days * DAY) for days in range(3, 200)]
    assert all(later < sooner for sooner, later in zip(after, after[1:])) and after[-1] < 0.1, (
        "nobody mourns at full for the rest of its life"
    )


@dataclass
class Meeting:
    """A reunion that lasts some minutes, cut into steps wherever boundaries fall."""

    steps: list[int]
    at_the_end_only: bool = True
    felt: float = field(default=0.0)

    def live(self, tie: Tie, begins: float) -> float:
        now = begins
        for step in self.steps:
            self.felt += tie.missed(now) ** 2 * step
            now += step
            if not self.at_the_end_only:
                tie.together = now
        tie.together = now
        return self.felt


def test_a_reunion_is_felt_the_same_however_its_steps_fall() -> None:
    """If being together were written with every step, all there is of a reunion would be its first step, long or short."""
    chance = random.Random(8)
    for right in (True, False):
        felt = []
        for _ in range(20):
            first = chance.randint(1, 60)
            felt.append(Meeting([first, *[60] * 19, 60 - first or 60], right).live(Tie(5, 0), 6 * DAY))
        assert (max(felt) < 1.05 * min(felt)) == right


# ---- Partners in two homes, as docs/SIMULATION.md has it ----


@dataclass
class Phone:
    """All that one home knows of a bond: the events that began or ended one, by visit and number. What it is now follows from the last."""

    events: dict[tuple[int, int], str] = field(default_factory=dict)

    @property
    def partners(self) -> bool:
        return bool(self.events) and self.events[max(self.events)] == "Begins"

    def meets(self, other: Phone) -> None:
        both = {**self.events, **other.events}
        self.events, other.events = dict(both), dict(both)


def test_a_promise_that_one_phone_never_heard_is_told_again() -> None:
    chance = random.Random(12)
    alone = 0
    for _ in range(300):
        ours, theirs, now = Phone(), Phone(), "Ends"
        for visit in range(chance.randint(1, 8)):
            ours.meets(theirs)
            assert ours.partners == theirs.partners == (now == "Begins")
            if chance.random() < 0.6:
                now = "Ends" if now == "Begins" else "Begins"
                for phone in (ours, theirs):
                    phone.events[visit, 1] = now
                if chance.random() < 0.5:  # the phones lose each other just then
                    del chance.choice((ours, theirs)).events[visit, 1]
            alone += ours.partners != theirs.partners
        ours.meets(theirs)
        assert ours.partners == theirs.partners == (now == "Begins")
    assert alone > 50, "and until then one of them can be alone in knowing it"


def test_the_two_homes_of_the_story_come_to_the_same() -> None:
    story = next(story for story in read_all(real())[0] if story.name == "Story_Promise")
    told = [
        [given["payload"]["shares"] for given in world.in_order() if given["payload"].cls.name == "VisitEvent"]
        for world in story.worlds.values()
    ]
    assert len(told) == 2 and [e["played"] for e in told[0]] == [e["played"] for e in told[1]]
    assert real().entry(told[0][-1]["played"])["bond"] == "Begins" and math.isfinite(BEGINS)
