"""What is between two: what the build refuses and accepts of missing somebody, of blaming and forgiving them, and of being partners.

How that goes over days is in test_days.py, and how two homes come to say the same of a bond in test_partners.py."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from conftest import Case, Copy, forgets, real
from morrow_ontology.causality import PARTNERS, reach, withheld

DAY = 86400
BEGINS = 50 * DAY  # when Bramble comes to visit, in the story of the promise
TOWARD_OTHER = {"quantity": "life:Reading_Missing", "about": "Other"}
MISSED = {"quantity": "life:Reading_Missing", "about": "Doer"}


def retold(change: Callable[[dict[str, dict]], object], file: str = "promise") -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def knows(whom: str, *bonds: dict, met: int = 0, together: int = 100, **changed: object) -> dict:
    turns = 2 * len(bonds) - (bool(bonds) and "endedSecond" not in bonds[-1])
    between = {"bonds": list(bonds), "bondTurns": turns} if bonds else {}
    return {"withWhom": f"life:{whom}", "metSecond": met, "togetherSecond": together, "apartSecond": together, **between, **changed}


def related(who: str, *relations: dict, file: str = "promise") -> Callable[[Copy], object]:
    return retold(lambda told: told[who].update(relations=list(relations)), file)


def two_at_home(first: tuple[dict, ...], second: tuple[dict, ...], turns: int | None = None, **moss: object) -> Callable[[Copy], object]:
    """Pip and Moss live in one room, and each knows something of the other."""
    counted = {"bondTurns": turns} if turns else {}

    def change(told: dict[str, dict]) -> None:
        told["Pip"].update(relations=[knows("Moss", *first, **counted)])
        told["Moss"].update(relations=[knows("Pip", *second, **counted)], **moss)

    return retold(change, "touch")


def introduced_as(told: dict[str, dict], lineage: dict) -> None:
    """Each time Bramble comes its home says this of where it comes from."""
    for given in told["Story"]["worlds"][0]["inputs"]:
        if "introduces" in given["payload"]:
            given["payload"]["introduces"]["lineages"] = [lineage]


def kin_promise(told: dict[str, dict]) -> None:
    """The guest is Pip's child by another name, as its own world says."""
    lineage = {"key": "birch/1/5", "geneticOrigin": "birch/1/5", "firstParentKey": "alder/1/5", "secondParentKey": "cedar/1/9"}
    introduced_as(told, lineage)


def unknown_promise(told: dict[str, dict]) -> None:
    introduced_as(told, {"key": "birch/1/5", "geneticOrigin": "birch/1/5"})


def told_again(**changed: object) -> Callable[[Copy], object]:
    """Changes what Bramble's home says of the two as they meet again."""
    return retold(lambda told: told["Story"]["worlds"][0]["inputs"][-1]["payload"].update(changed))


def on_both(**changed: object) -> Callable[[Copy], object]:
    """Changes the promise, wherever it is told."""

    def change(told: dict[str, dict]) -> None:
        for world in told["Story"]["worlds"]:
            for given in (one for one in (*world["inputs"], *world.get("loses", ())) if one["inputId"] == "event-4"):
                shares = {**given["payload"]["shares"], **changed}
                given["payload"]["shares"] = {key: value for key, value in shares.items() if value is not None}

    return retold(change)


def kin_who_must(told: dict[str, dict]) -> None:
    """What the story says can never be, it says must be."""
    told["Story"]["must"].append({"inSomeWorld": [told["Story"].pop("mustNever")[-1]]})


def promised_before(told: dict[str, dict]) -> None:
    """Pip met a child of its own before the story began, and promised itself to it."""
    promise = {"eventNumber": 1, "played": "life:Action_PromiseEachOther", "doneBy": "First", "outcome": "Completed", "bondTurns": 1}
    visit = {
        "visitKey": "alder-01+dell-02",
        "serial": 40,
        "ourPet": "life:Pip",
        "ourSide": "First",
        "guest": "life:Reed",
        "happensIn": "life:PipsClearing",
    }
    homes = {"ourHomeKey": "alder/1/2", "theirHomeKey": "dell/1/2", "theirWorldKey": "dell", "theirBranch": "1", "commonRules": 1}
    when = {"startSecond": BEGINS - 9000, "endedSecond": BEGINS - 60, "eventsPlayed": 1}
    told["PipsWorld"]["visits"] = [{**visit, **homes, **when, "events": [{**promise, "secondsIn": 60, "lastedSeconds": 100}]}]
    descent = {"firstParent": "life:Pip", "secondParent": "life:Clover"}
    told["Reed"] = {"@id": "life:Reed", "@type": "Outsider", "key": "dell/1/9", "geneticOrigin": "dell/1/9", "descent": descent}
    told["Story"]["worlds"][0]["holds"].append("life:Reed")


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
    """Being held only reassures it from somebody who has never been away."""
    trusted = [{"expects": "life:Dimension_Constant", "about": "Doer", "side": "Good"}]
    c.set("Influence_CompanyOnReassurance", scaledBy=trusted)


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
        lambda c: c.remove("Influence_CompanyOnReassurance"),
        "Dimension_Constant holds it against somebody that they were away, but nothing a caretaker does makes up for it",
    ),
    "a grudge that only whoever was never away can make up for": Case(
        touch_needs_trust, "Dimension_Constant holds it against somebody that they were away, but nothing a caretaker does makes up for it"
    ),
    "a grudge for which it turns down what would make up for it": Case(
        lambda c: (
            [
                c.set(f"Action_{name}", declinedWhen=[{"expects": "life:Dimension_Constant", "about": "Doer", "below": -0.2}])
                for name in ("Cuddle", "BrushCoat", "PlayCatch", "Feed", "WrapUp", "Praise", "CallRace")
            ],
            c.set("Action_SpoonFeed", emits=[{"signal": "life:Signal_Nourishment", "level": 0.4, "to": "Other"}]),
        ),
        "Dimension_Constant holds it against somebody that they were away, but nothing a caretaker does makes up for it",
    ),
    "dying of having been left": Case(
        deadly_longing, "Illness_Hypothermia can kill, and being left brings on State_Warmth, so a pet could die of missing somebody"
    ),
    "hunger that only clears once nobody is missed": Case(
        lambda c: c.set(
            "Illness_Starvation",
            clearsWhen=[{"quantity": "life:State_Energy", "atLeast": 0.25}, {"quantity": "life:State_Longing", "below": 0.5}],
        ),
        "Illness_Starvation can kill, and being left has a say in State_Longing, so a pet that is cared for might not get well",
    ),
    "missing whom it can never care for": Case(
        # Only a thing ever fills it, so nobody is ever expected to.
        lambda c: c.set("Reading_Missing", reckonedFrom={"tie": "Apart", "caredFor": "life:Dimension_Nourishing", "easesHalfLifeDays": 10}),
        "Reading_Missing is always 0",
    ),
    "longing for ever": Case(
        lambda c: c.set("Reading_Missing", reckonedFrom={"tie": "Apart", "caredFor": "life:Dimension_Fun"}),
        "Nobody misses anybody for ever, so a tie that is Apart says in easesHalfLifeDays how that eases",
    ),
    "a partnership that eases": Case(
        lambda c: c.set("Reading_Partnership", reckonedFrom={"tie": "Partners", "easesHalfLifeDays": 10}), "No other tie has it."
    ),
    "being with somebody in a mood": Case(
        lambda c: c.set("Drive_Comfort", scaledBy=[{**MISSED, "about": "Partner"}]),
        "Drive_Comfort.scaledBy[0] speaks of a Partner, but a Drive has none",
    ),
    "being with whom a day only reminds it of": Case(
        lambda c: c.set(
            "Happening_DayTheyMet", onlyWhen=[{"expects": "life:Dimension_Fun", "about": "Partner", "firsthand": True, "atLeast": 0.4}]
        ),
        "Happening_DayTheyMet.onlyWhen[0] speaks of a Partner",
    ),
}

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
                told["Pip"].update(relations=[knows("Wren", {"startSecond": 40 * DAY}, met=30 * DAY, together=49 * DAY)]),
                told["Wren"].update(relations=[knows("Pip", {"startSecond": 40 * DAY}, met=30 * DAY, together=49 * DAY)]),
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
    "a bond that ends after one of them is dead": Case(
        two_at_home(
            ({"startSecond": 50, "endedSecond": 6000},), ({"startSecond": 50, "endedSecond": 6000},), isPet=False, death={"second": 5000}
        ),
        "goes on after Moss has died at 5000, and that ends a bond by itself",
    ),
    "partners by the number and parted by the days": Case(
        related("Pip", knows("Moss", {"startSecond": 50, "endedSecond": 60}, bondTurns=1), file="touch"),
        "Pip.relations[0].bondTurns is 1, which is odd, but by its bonds the two have parted",
    ),
    "a bond that nobody counted": Case(
        related("Pip", {**knows("Moss"), "bonds": [{"startSecond": 50}]}, file="touch"), "Two who ever were partners have bondTurns"
    ),
    "a promise that doesn't say which turn it is": Case(on_both(bondTurns=None), "changes what is between them, but says no bondTurns"),
    "a promise that ends something": Case(on_both(bondTurns=2), "begins a bond with 2 bondTurns, but two are partners while that is odd"),
    "a romp that makes partners": Case(on_both(played="life:Action_Romp"), "says bondTurns, but it neither begins nor ends a bond"),
    "a promise that was turned down and counts": Case(
        on_both(outcome="Declined", lastedSeconds=0), "says bondTurns, but it neither begins nor ends a bond"
    ),
    "news of a bond in no visit": Case(
        told_again(visitKey="alder-00+birch-00"), "is said in alder-00+birch-00, but no such visit ever begins here"
    ),
    "partners without a bond that lasts": Case(
        related("Pip", knows("Moss", bondTurns=3), file="touch"), "so the two are partners, but there is no bond that lasts"
    ),
    "news of a bond with a child": Case(
        told_again(bondOf="alder/1/2/c0+cedar/1/2/60/child/1"),
        "makes alder/1/5 and alder/1/2/c0+cedar/1/2/60/child/1 partners, but they are close relatives",
        "check_partners_are_no_kin",
    ),
    "news of nothing": Case(told_again(bondTurns=0), "bondTurns"),
    "a promise between parent and child that must come": Case(
        retold(kin_who_must), "partners, but they are close relatives (rule: Game 9)", "check_partners_are_no_kin"
    ),
    "a promise between parent and child on a visit that was": Case(
        retold(promised_before), "makes alder/1/5 and dell/1/9 partners, but they are close relatives", "check_partners_are_no_kin"
    ),
    "its owner as a partner": Case(
        related("Pip", knows("Owner", {"startSecond": 50}), file="touch"), "makes Owner a partner, but a bond is between two creatures"
    ),
    "knowing itself": Case(related("Pip", knows("Pip"), file="touch"), "is between Pip and itself"),
    "having done something together before they met": Case(
        related("Pip", knows("Moss", met=200, together=100), file="touch"), "Pip.relations[0].metSecond"
    ),
}

CONTRACTS: dict[str, Case] = {
    "a promise that nobody looks into": Case(
        forgets("Resolving", "Lineage"),
        "System_Resolving settles whether two do Action_PromiseEachOther, which close relatives never do, but doesn't know of Lineage",
        "check_systems_know_enough",
    ),
    "wanting to promise itself to its child, again and again": Case(
        forgets("Deciding", "Lineage"),
        "System_Deciding chooses with whom somebody would do Action_PromiseEachOther, which close relatives never do, but doesn't know of",
        "check_systems_know_enough",
    ),
    "a bond that outlasts a death": Case(
        forgets("Physiology", "Passing"),
        "System_Physiology goes by what is between two, but doesn't know of Passing",
        "check_systems_know_enough",
    ),
    "a birthday on no day": Case(
        forgets("Hatching", "Origin"),
        "System_Hatching writes the local date into Hatching, but doesn't know of Origin",
        "check_systems_know_enough",
    ),
}

BROKEN: dict[str, Case] = {**MISSING, **PARTNERSHIP, **CONTRACTS}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def two_partners(told: dict[str, dict]) -> None:
    """Pip is partner to Moss at home, and to somebody elsewhere besides."""
    told["Bramble"] = {"@id": "life:Bramble", "@type": "Outsider", "key": "birch/1/5", "geneticOrigin": "birch/1/5"}
    told["Bramble"]["descent"] = {"foundedIn": "birch"}
    told["Pip"].update(relations=[knows("Moss", {"startSecond": 50}), knows("Bramble", {"startSecond": 70}, met=60)])
    told["Moss"].update(relations=[knows("Pip", {"startSecond": 50})])


def eggs_from_partners(c: Copy) -> None:
    partners = {"quantity": "life:Reading_Partnership", "about": "Other", "atLeast": 0}
    c.set("Pairing_Friends", alsoWhen=[{"duringStage": "life:LifeStage_Adult"}, partners])


HONEST = {
    "eggs only between partners": eggs_from_partners,
    "news of a bond with nobody here": told_again(bondWith="alder/1/99"),
    "news of a bond with somebody nobody here has heard of": told_again(bondOf="birch/1/77"),
    "news of a death": told_again(hasDied=True),
    "partners once, by what another home says": related("Pip", knows("Moss", bondTurns=2), file="touch"),
    "a bond of which a turn or two was never heard here": two_at_home(({"startSecond": 50},), ({"startSecond": 50},), turns=3),
    "somebody with several partners": lambda c: (c.set("WorldRules_Standard", partnersAtOnce=3), c.retell("touch", two_partners)),
    "a bond that a death ended, and nobody wrote that down": two_at_home(
        ({"startSecond": 50},), ({"startSecond": 50},), isPet=False, death={"second": 5000}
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
        c.remove(
            "Reading_Missing",
            "Influence_MissingOnLonging",
            "Influence_ReunionOnDelight",
            "Action_LookOut",
            "Drive_Company",
            "Reading_Awaited",
            "Action_RunToMeet",
            "Action_GreetGuest",
            "Dimension_Constant",
            "State_Reassurance",
        ),
        c.remove(
            *(f"Influence_{name}OnReassurance" for name in ("Reunion", "Company")),
            "Influence_ReassuranceOnSulking",
            "Influence_CompanyOnLonging",
        ),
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
    push = o.entry("Influence_ReunionOnReassurance")
    cared = o.entry("Reading_Missing")["reckonedFrom"]["caredFor"]
    assert o.entry(cared)["learnsFrom"] != push["effect"] == o.entry("Dimension_Constant")["learnsFrom"]


def test_nobody_is_left_by_closing_the_app() -> None:
    """What is saved of two says when they came, and never for how long the app was open or that it was closed."""
    o = real()
    fields = {f.name for name in ("Relation", "Bond", "BetweenTwo") for f in o.classes[name].fields.values()}
    of_two = {
        "withWhom",
        "metSecond",
        "localDay",
        "togetherSecond",
        "apartSecond",
        "bonds",
        "bondTurns",
        "startSecond",
        "endedSecond",
        "visitHours",
    }
    assert fields == {*of_two, "tie", "caredFor", "easesHalfLifeDays"}


def test_whoever_was_away_can_still_help_a_pet_in_danger() -> None:
    """A grudge keeps nobody from saving it."""
    o = real()
    for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None):
        saving = [o.entry(name) for name in illness["relievedBy"] if o.entry(name)["emergency"]]
        assert saving and not any(action["declinedWhen"] for action in saving)
        assert not {action.name for action in saving} & set(withheld(o, illness))


def test_two_partners_where_one_is_allowed_are_only_reported(life: Copy) -> None:
    """How many somebody can have is tuned, and both bonds may be from when it could have more."""
    life.retell("touch", two_partners)
    assert any("Pip.relations has it partner to Bramble and Moss, but today's partnersAtOnce is 1" in line for line in life.outdated())
