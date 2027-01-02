"""Tuning is free: which numbers can be scaled by ten either way, what the build only reports about its stories then, and what it must still
refuse because a number says that something written down can never be."""

from __future__ import annotations

import random
import re
from collections.abc import Callable
from dataclasses import dataclass, field

import pytest
from conftest import Case, Copy, real, scale_numbers, takes_a_day
from morrow_ontology.stories import genomes, other_qualities, read_all
from test_stories import joined_body

DAY = 86400
BEGINS = 30 * DAY  # when the story of the two eggs begins


def told_as(file: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def limits(**changed: int) -> Callable[[Copy], object]:
    usual = {"mostParts": 24, "deepestBranching": 4, "mostOccurrences": 12, "additionsPerPassing": 1}
    return lambda c: c.set("Species_Morrow", bodyLimits={**usual, **changed})


# ---- Every number of the data, ten times as much and a tenth of it ----

# Numbers that only mean something together are scaled together. Every other one is scaled by itself, in all definitions that have it.
TOGETHER = [("startsAtDay", "endsAtDay", "opensAtDay", "closesAtDay"), ("shortestSeconds", "longestSeconds"), ("atLeast", "below")]

FREE = """
    lastsSeconds startsOpen travelSeconds chancePerHour peaksAt longestStepSeconds intentSettlesAfterSeconds
    happeningChanceEverySeconds retryAfterSeconds occurrencesKeptHours inputsKeptHours impressionsKept firstExperiencesKept
    sharedExperiencesKept experiencesKeptHours sightingsKept longestTrustedAbsence atMost howWellOr afterSeconds level
    halfLifeHours plasticityAfterClosing strength fatalAfterHours leavesOpen effort dullsNoticing evidenceForHalf
    fadesHalfLifeDays kindShare lastingShare watchingShare boredomStep boredomHalfLifeHours weight howMany hours creditHalfLifeHours
    uneventful additionsPerPassing founderMean founderSpread joinsAt leaningCounts mutationChance mutationSize
    acquaintancesKept halfKnownAfterHours newAgainHalfLifeDays kindsKnownShare watchedKnownShare visitStep visitHalfLifeDays
    customStep customWithinSeconds
    walkingOnLastsSeconds
    comingLastsSeconds contentForHours inVain foundAtDay furtherShare whenNone notWithin mostInWorld leaning turned rolled
    answeredWithinSeconds paysOffWithinSeconds luck mostRivals everyMonths everyHours
    makesUpForHours fullLifeDays moreDays nearDays partnersAtOnce
    bondsKeptDays easesHalfLifeDays longestOnVisitSeconds restsOnVisitSeconds
""".split()

# What can't be scaled one way, and why. The first two are a rule of the game. Where eyes sit and how wide they begin is a
# newborn's face, which is as the artist measured it. The rest is what the definitions say of themselves: that
# founders have the parts they have, that nobody has all of two things that share one skin, and that a wing is beyond founders and still
# something that a family can come to. A flower for one day has to wilt.
HELD: dict[tuple[tuple[str, ...], float], str] = {
    (("rescueHours",), 0.1): "A player always has at least 24 hours to act after seeing a warning. ",
    (("goodbyeDays",), 0.1): "A player always has at least three days with a pet after seeing that its life is nearing its end.",
    **{((name,), by): "hatches without a face in" for name in ("along", "around", "startingLevel") for by in (10, 0.1)},
    (("mostOccurrences",), 0.1): "Species_Morrow has 4 occurrences in Block_Frame, but mostOccurrences is",
    (("mostParts",), 0.1): "Species_Morrow begins with 17 parts, but mostParts is",
    (("deepestBranching",), 0.1): "deeper than deepestBranching allows, which is 1",
    (("restingLevel",), 0.1): "ThingKind_DesertFlower.goneWhen can never pass: nothing can raise State_Rot to 0.3",
    (("takes",), 10): "Circumstance_AllSailAndAllDown.onlyWhen[0] can't even pass by itself",
    (("takes",), 0.1): "so there is room for everything at once",
    (("fullAt",), 10): "Influence_DownOnWarmth can never push anything: nothing can raise Reading_Insulation",
    (("fullAt",), 0.1): "Circumstance_BroadWinged is meant to be beyondFounders",
    (("atLeast", "below"), 10): "Influence_DownOnWarmth can never push anything: nothing can raise Reading_Insulation",
    (("atLeast", "below"), 0.1): "Circumstance_BroadWinged is meant to be beyondFounders",
}


def numbers() -> set[str]:
    """Every number that some definition gives."""
    parts = (part for d in real().all("Definition") for part in d.walk())
    return {f.name for part in parts for f in part.cls.fields.values() if f.kind == "number" and f.name in part.values}


GROUPS: list[tuple[str, ...]] = [*TOGETHER, *((name,) for name in sorted(numbers() - {name for group in TOGETHER for name in group}))]


def test_the_table_names_every_number_there_is() -> None:
    """Whoever adds a number says here whether it can be tuned."""
    held = {name for group, _ in HELD for name in group}
    assert {*FREE, *held, *(name for group in TOGETHER for name in group)} == numbers()
    assert not set(FREE) & held


@pytest.mark.parametrize("by", [10, 0.1])
@pytest.mark.parametrize("group", GROUPS, ids=" ".join)
def test_a_number_can_be_scaled_by_ten(life: Copy, group: tuple[str, ...], by: float) -> None:
    """As far as its unit goes. Nothing of the build fails, or it is the one thing the table says."""
    scale_numbers(life, group, by)
    found, held = life.problems(), HELD.get((group, by))
    if held is None:
        assert found == []
    else:
        assert any(held in problem for problem in found), found


# ---- What the build only reports ----


def two_more_branches(told: dict[str, dict]) -> None:
    sprouts = told["ChildOfFern"]["firstSet"]["blocks"][0]["sprouts"]
    for address in ("tip", "other-tip"):
        sprouts.append({**sprouts[1], "address": address, "onSprout": sprouts[1]["address"], "copiedFrom": sprouts[1]["address"]})


def with_an_allele(told: dict[str, dict]) -> None:
    allele = {"address": "webbing", "gene": "life:Gene_Webbing", "level": 1}
    told["GreatGrandchild"]["firstSet"]["blocks"][0]["alleles"] = [allele]


def without_width(blocks: dict[str, dict]) -> None:
    levels = blocks["Back"]["foundsSprouts"][0]["foundsLevels"]
    levels[:] = [level for level in levels if level["quality"] != "life:Channel_Width"]


def cuddled(told: dict[str, dict]) -> None:
    cuddle = {"action": "life:Action_Cuddle", "participants": {"doer": "life:Owner", "other": "life:CoolEgg"}}
    told["Story"]["inputs"] = [{"inputId": "cuddle", "second": BEGINS + 60, "sequence": 5, "payload": cuddle}]


def descends(told: dict[str, dict]) -> None:
    told["Story"]["must"].append({"individual": "life:Grandchild", "relatedTo": "life:Fern", "pairedBy": "life:Pairing_Friends"})


CHILL = {"bodyOf": "life:CoolEgg", "showing": "life:WarningSign_Shivering", "atSecond": BEGINS + 60}


def where_eggs_take_a_day(change: Callable[[Copy], object]) -> Callable[[Copy], object]:
    return lambda c: (takes_a_day(c), change(c))


# Each says which story, and which number it rests on.
REPORTED: dict[str, tuple[Callable[[Copy], object], str]] = {
    "adults that are a week older": (
        lambda c: (c.set("LifeStage_Adolescent", endsAtDay=21), c.set("LifeStage_Adult", startsAtDay=21)),
        "stories/grandchild.jsonld: ChildOfFern began 18 days after its parent Fern hatched, but by today's LifeStage_Adult.startsAtDay",
    ),
    "eggs that take a week": (
        where_eggs_take_a_day(lambda c: (c.set("LifeStage_FreshEgg", endsAtDay=7), c.set("LifeStage_RipeEgg", startsAtDay=7))),
        "wing.jsonld: FernsChild hatched 1.5 days after it began, but by today's LifeStage_RipeEgg.startsAtDay it can't have by then",
    ),
    "a wing that is easier to grow": (
        lambda c: c.set("Circumstance_BroadWinged", onlyWhen=[{"quantity": "life:Reading_BroadestSurface", "atLeast": 0.7}]),
        "Story_Wing.mustNever[2] isn't proven: by today's Circumstance_BroadWinged.onlyWhen and Reading_BroadestSurface.fullAt and "
        "Species_Morrow.bodyLimits there is room for Circumstance_BroadWinged from 2 generations after the founders on",
    ),
    "a wing that is harder to grow": (
        lambda c: c.set("Reading_BroadestSurface", fullAt=6),
        "Story_Wing.must[0].inSomeWorld[0] can never be so: by today's Circumstance_BroadWinged.onlyWhen",
    ),
    "families that gain more at once": (limits(additionsPerPassing=2), "Story_Wing.mustNever[2] isn't proven: by today's"),
    "a family that gained more than one can now": (
        told_as("grandchild", two_more_branches),
        "ChildOfFern.firstSet.blocks[0] has 4 sprouts, but 1 generations after the founders none can have over 3, by today's "
        "additionsPerPassing of Species_Morrow",
    ),
    "bodies that branch less": (
        limits(deepestBranching=2),
        "GreatGrandchild.firstSet.blocks[0] has a sprout that is 4 deep, but today's deepestBranching of Species_Morrow is 2",
    ),
    "genomes that hold less": (
        lambda c: (limits(mostOccurrences=4)(c), c.retell("wing", with_an_allele)),
        "GreatGrandchild.firstSet.blocks[0] has 5 occurrences, but today's mostOccurrences of Species_Morrow is 4",
    ),
    "a body from before anything was shared": (
        told_as("first-winter", lambda told: [one["measures"][2].update(level=1) for one in told["Linnet"]["bodyParts"][4:]]),
        "Linnet.bodyParts take 1.32 times what there is, by what today's Allocation_Skin.uses take",
    ),
    "parts that joined more easily once": (
        lambda c: (c.set("Channel_Joining", joinsAt=0.9), c.retell("blanket", lambda told: told["Pip"].update(joined_body()))),
        "Pip.committedJoins[0] joins two, of which one settled at 0.7, but by today's Channel_Joining.joinsAt they join from 0.9 on",
    ),
    "a channel founders don't have any more": (
        lambda c: c.found(without_width),
        "GreatGrandchild.firstSet.blocks[0].sprouts[0] speaks of Channel_Width, but in today's Block_Back no founder's bud does",
    ),
    "relatives that count for less long": (
        lambda c: (c.retell("grandchild", descends), c.set("Pairing_Friends", notWithin=1)),
        "Grandchild and Fern aren't close relatives, by today's Pairing_Friends.notWithin of 1",
    ),
    "a parent that is a day old": (
        told_as("two-eggs", lambda told: told["Pip"].update(beganSecond=BEGINS - DAY, hatchedSecond=BEGINS - DAY)),
        "WarmEgg began 1 days after its parent Pip hatched, but by today's LifeStage_Adult.startsAtDay and LifeStage_Elder",
    ),
    "an egg that hatched the same day": (
        where_eggs_take_a_day(
            told_as("grandchild", lambda told: told["ChildOfFern"].update(beganSecond=told["ChildOfFern"]["hatchedSecond"]))
        ),
        "ChildOfFern hatched 0 days after it began",
    ),
    "a cuddle for an egg": (
        where_eggs_take_a_day(told_as("two-eggs", cuddled)),
        "speaks of Action_Cuddle, but by today's LifeStage_RipeEgg.startsAtDay CoolEgg can't have hatched by 2592060",
    ),
    "a chill that shows on an egg": (
        where_eggs_take_a_day(told_as("two-eggs", lambda told: told["Story"]["must"].append(CHILL))),
        "CoolEgg can't have hatched by 2592060, and an egg can't have WarningSign_Shivering",
    ),
    "an egg that must die": (
        where_eggs_take_a_day(told_as("two-eggs", lambda told: told["Story"]["must"].append(told["Story"]["mustNever"].pop()))),
        "CoolEgg can't have hatched by 2678400, and an egg never dies",
    ),
}


@pytest.mark.parametrize(("change", "expected"), REPORTED.values(), ids=REPORTED.keys())
def test_a_story_that_a_number_no_longer_bears_out_is_reported(life: Copy, change: Callable[[Copy], object], expected: str) -> None:
    """And stops nothing."""
    life.pin()
    change(life)
    found = life.outdated()
    assert any(expected in line for line in found), found


def test_no_genome_in_a_story_speaks_of_what_nobody_could_have_inherited() -> None:
    """Every new sprout is called after the conception, the set and the mutation it began with, as docs/SIMULATION.md makes an address, and
    whatever a sprout speaks of, that of a founder does too."""
    made = 0
    for direction in (None, "hard-limit", "crowding"):
        for story in read_all(real(direction))[0]:
            assert list(other_qualities(real(direction), story)) == [], story.name
            for sprout in (sprout for block in genomes(story) for sprout in block["sprouts"] if sprout["copiedFrom"]):
                began = rf".+/origin/\d+/(First|Second)/Mutation_Sprout(Copy|Extend|Graft)/(Block_\w+/)?{re.escape(sprout['copiedFrom'])}"
                assert re.fullmatch(began, sprout["address"]), sprout.label
                made += 1
    assert made > 10


# ---- What has to pass all the same ----

HONEST = {
    "days that don't fall on a second": lambda c: c.set("Window_PartGrowth", closesAtDay=28.000001),
    "stages of a minute or two": lambda c: scale_numbers(c, TOGETHER[0], 0.001),
    "starvation that comes less easily": lambda c: c.set("State_Energy", restingLevel=0.5),
    "nobody who starves by doing nothing": lambda c: c.set("State_Energy", restingLevel=0.9),
    "an illness of eggs that its systems know of": lambda c: (
        c.lift("Game10"),
        c.set("Illness_Cold", during="Both"),
        c.set("State_Infection", during="Both"),
        c.set("Influence_ColdAirOnInfection", during="Both"),
        c.set("System_Sickening", during="Both"),
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


# ---- What used to pass in silence ----


def bruised(resting: float) -> Callable[[Copy], object]:
    """A blow can be given to a guest, and what heals doesn't quite heal."""
    return lambda c: (c.set("Action_Quarrel", otherIs=["Hatched", "Guest"]), c.set("State_Injury", restingLevel=resting))


BROKEN: dict[str, Case] = {
    "a chance at every moment there is": Case(
        lambda c: c.edit("data/core/world.jsonld", '"happeningChanceEverySeconds": 60', '"happeningChanceEverySeconds": 0'),
        "WorldRules_Standard.happeningChanceEverySeconds",
    ),
    "leanings that count for nothing": Case(
        lambda c: [c.set(f"Direction_{name}", leaningCounts=0) for name in ("Stretch", "Spread", "Cover")],
        "Direction_Spread is all nurture: nothing inherited has any influence on it (rule: Game 3)",
        "check_nature_and_nurture",
    ),
    "bodies with no room for the wing": Case(
        # A family that never gains a sprout has no more on its back than a founder, however many parts there could be.
        lambda c: (c.drop_lines(), limits(additionsPerPassing=0)(c)),
        "Action_Soar can never be done: nothing can raise Reading_BroadestSurface to 0.78",
    ),
    "an illness that clears where it sets in": Case(
        lambda c: c.set("Illness_Starvation", clearsWhen=[{"quantity": "life:State_Energy", "atLeast": 0.1}]),
        "Illness_Starvation sets in where it clears already, so it would come and go",
    ),
    "an illness of eggs that no system gives them": Case(
        lambda c: (c.lift("Game10"), c.set("Illness_Cold", during="Both")),
        "Illness_Cold is for Both, but System_Sickening writes Ailments and only runs for Hatched",
    ),
    "a deadly one that no egg could die of": Case(
        lambda c: (c.lift("Game10"), c.set("Illness_Wounds", during="Both"), c.set("System_Sickening", during="Both")),
        "Illness_Wounds is for Both, but System_Dying writes Death and only runs for Hatched",
    ),
    "a blow to a guest that heals badly": Case(bruised(0.3), "Action_Quarrel can be done to a guest, but brings State_Injury toward"),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


# ---- A longer memory for inputs brings nothing back ----


@dataclass
class Inbox:
    """What docs/SIMULATION.md says of inputs, in section 6, and nothing more. With `forgetful` it doesn't save how far back it refuses."""

    forgetful: bool = False
    applied: dict[str, int] = field(default_factory=dict)  # by id: the second
    refuses_before: int = 0
    done: list[str] = field(default_factory=list)

    def receive(self, name: str, second: int, now: int, kept: int) -> None:
        self.applied = {one: when for one, when in self.applied.items() if when >= now - kept}
        self.refuses_before = now - kept if self.forgetful else max(self.refuses_before, now - kept)
        if second >= self.refuses_before and name not in self.applied:
            self.applied[name] = second
            self.done.append(name)


def upgraded(inbox: Inbox) -> list[str]:
    """Finding 8 of the second review, in hours: kept for 72, then for 168 by newer rules, and the first input comes once more."""
    for name, second, now, kept in (("X", 0, 0, 72), ("Y", 73, 73, 72), ("X", 0, 80, 168)):
        inbox.receive(name, second, now, kept)
    return inbox.done


def test_nothing_is_done_twice_when_inputs_are_kept_for_longer() -> None:
    assert upgraded(Inbox(forgetful=True)) == ["X", "Y", "X"]
    assert upgraded(Inbox()) == ["X", "Y"]
    saved = real().classes["PendingInputs"].fields["refusesBefore"]
    assert saved.optional and "never goes back" in saved.comment


def test_nothing_is_ever_done_twice_whatever_the_rules_become() -> None:
    chance = random.Random(5)
    for _ in range(300):
        inbox, now, sent = Inbox(), 0, []
        for i in range(60):
            now += chance.randint(0, 20)
            if not sent or chance.random() < 0.5:
                sent.append((f"i{i}", now))
            name, second = chance.choice(sent)
            inbox.receive(name, second, now, chance.choice([5, 40, 200]))
        assert len(inbox.done) == len(set(inbox.done))
