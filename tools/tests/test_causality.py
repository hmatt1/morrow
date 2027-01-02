"""Breaks the rules of life one at a time, and then changes a lot that is honest, which no check may refuse."""

from __future__ import annotations

import math
import random
from collections.abc import Callable

import pytest
from conftest import Case, Copy, scale_numbers
from morrow_ontology.causality import Scene, creditor, fewest_generations, reach, report
from morrow_ontology.cli import ROOT
from morrow_ontology.inheritance import most, room_for, share_needed
from morrow_ontology.model import load

AIRY, DOWNY = ({"quantity": f"life:Reading_{name}", "atLeast": 0.25} for name in ("Lift", "Insulation"))
ADULT = {"duringStage": "life:LifeStage_Adult"}


def level(state: str, **limits: float) -> dict:
    return {"quantity": f"life:{state}", **limits}


def push(life: Copy, name: str, cause: str, effect: str, strength: float, **fields: object) -> None:
    """A new influence."""
    fields = {"strengthPer": "life:Timescale_Hour", "responseCurve": "Linear", **fields}
    life.add(f"Influence_{name}", "InfluenceDefinition", cause=f"life:{cause}", effect=f"life:{effect}", strength=strength, **fields)


def care(life: Copy, name: str, *signals: str, **fields: object) -> None:
    """A new action of the caretaker that gives these signals to the creature."""
    emits = [{"signal": f"life:{signal}", "level": 1, "to": "Other"} for signal in signals]
    fields = {
        "performedBy": "Caretaker",
        "involves": "Other",
        "otherIs": "Hatched",
        "shortestSeconds": 20,
        "longestSeconds": 60,
        "emits": emits,
        **fields,
    }
    life.add(f"Action_{name}", "ActionDefinition", **fields)


def relieve(life: Copy, illness: str, *actions: str) -> None:
    life.set(f"Illness_{illness}", relievedBy=[f"life:Action_{action}" for action in actions])


HAPPENS = {
    "a signal nothing gives off": Case(
        lambda c: c.set("Happening_Thunder", emits=None), "quantities.jsonld: Signal_Thunderclap can never reach anyone"
    ),
    "an action with nothing to do it with": Case(
        lambda c: c.set("ThingKind_CardboardBox", offersAffordance="life:Affordance_Climbable"),
        "Action_Hide can never be done: there is nothing to do it with",
    ),
    "a skill that needs itself": Case(
        # Only climbing would make it strong enough to climb.
        lambda c: (
            c.set("Influence_ExertionOnMuscleStrength", cause="life:Signal_Balancing"),
            c.set("Influence_GeneOnMuscleStrength", strength=-0.003, responseCurve="Linear"),
            c.set("Action_Scramble", onlyWhen=[level("Trait_MuscleStrength", atLeast=0.3)]),
        ),
        "Action_Climb can never be done: nothing can raise Trait_MuscleStrength to 0.3",
    ),
    "a level that is high and low": Case(
        lambda c: c.set("Influence_GeneOnEarLength", onlyWhen=[level("State_Energy", atLeast=0.6), level("State_Energy", below=0.3)]),
        "Influence_GeneOnEarLength can never push anything: State_Energy can't be at least 0.6 and below 0.3 at once",
    ),
    "growth after the window closed": Case(
        lambda c: c.set("Influence_EnergyOnLength", onlyWhen=[ADULT]),
        "Influence_EnergyOnLength can never push anything: there is no age at which it could, with LifeStage_Adult",
    ),
    "a signal at no strength": Case(
        lambda c: c.set("Happening_Thunder", emits=[{"signal": "life:Signal_Thunderclap", "level": 0, "to": "Everyone"}]),
        "Happening_Thunder.emits[0] gives nothing off",
    ),
    "a signal that is never given": Case(
        lambda c: c.set(
            "ThingKind_Ball",
            emits=[{"signal": "life:Signal_Cover", "level": 1, "to": "Holder", "scaledBy": [level("State_Sweetness", of="Thing")]}],
        ),
        "ThingKind_Ball.emits[0] is never given off: ThingKind_Ball.emits[0].scaledBy[0] is always 0",
    ),
    "an illness nobody gets": Case(
        lambda c: c.remove("Influence_SpoilageOnNausea"),
        "Illness_UpsetStomach.setsInWhen can never pass: nothing can raise State_Nausea to 0.4",
    ),
    "an illness nobody recovers from": Case(
        lambda c: c.set("Illness_UpsetStomach", clearsWhen=[level("State_Nausea", below=0)]),
        "Illness_UpsetStomach.clearsWhen can never pass, so nobody recovers",
    ),
    "a thing that says it can be gone": Case(
        lambda c: c.set("ThingKind_Cheese", goneWhen=[level("State_Savoriness", below=0.5)]),
        "ThingKind_Cheese.goneWhen can never pass: nothing can bring State_Savoriness below 0.5",
    ),
    "food nothing has taught it to suspect": Case(
        lambda c: c.set("Dimension_Safe", learnsFrom="life:State_Energy", goodWhen="Rises", delay=None, credits="Action"),
        "Circumstance_SuspectsFood can never be so",
    ),
    "a comfort that only proves itself": Case(
        # Without a plain push, nothing is ever expected to be comforting in the first place.
        lambda c: c.remove("Influence_TouchOnStress", "Influence_CoverOnStress", "Influence_PartnerCompanyOnStress"),
        "Influence_TrustedTouchOnStress can never push anything: Influence_TrustedTouchOnStress.scaledBy[0] is always 0",
    ),
    "a lesson nobody can learn": Case(
        lambda c: c.set("Dimension_Nourishing", credits="Tool"),
        "Dimension_Nourishing can never be learned: no signal with anyone it credits",
    ),
}

DEVELOPS = {
    "a body with no nature": Case(
        lambda c: c.remove("Influence_GeneOnMuscleStrength"),
        "Trait_MuscleStrength is all nurture: nothing inherited has any influence on it (rule: Game 3)",
        "check_nature_and_nurture",
    ),
    "a body with no nurture": Case(
        lambda c: c.remove("Influence_EnergyOnBodySize"),
        "Trait_BodySize is all nature",
        "check_nature_and_nurture",
    ),
    "a direction with no nurture": Case(
        lambda c: c.remove("Influence_BalancingOnStretch"), "Direction_Stretch is all nature", "check_nature_and_nurture"
    ),
    "nurture that comes too late": Case(
        lambda c: (
            c.remove("Influence_EnergyOnBodySize"),
            push(c, "LateGrowth", "Signal_Novelty", "Trait_BodySize", 0.1, onlyWhen=[ADULT], keptFor="A test of what comes too late."),
        ),
        "Trait_BodySize is all nature",
    ),
    "a character that can't grow bolder": Case(
        # Its genes still push it, but they never change.
        lambda c: c.remove("Influence_NoveltyOnCuriosity"),
        "Trait_Curiosity can't change for life: during LifeStage_Adolescent, nothing that happens to a creature pushes it up",
        "check_character_can_change",
    ),
    "a character that settles in old age": Case(
        lambda c: c.set("Influence_StressOnTrustfulness", onlyWhen=[{"noneOf": [{"duringStage": "life:LifeStage_Elder"}]}]),
        "Trait_Trustfulness can't change for life: during LifeStage_Elder, nothing that happens to a creature pushes it down",
        "check_character_can_change",
    ),
    "a character only the airy can change": Case(
        lambda c: [c.set(f"Influence_{name}OnTrustfulness", onlyWhen=[AIRY]) for name in ("Company", "Fireflies")],
        "with a plain body, nothing that happens to a creature pushes it up",
        "check_character_can_change",
    ),
}

LOOPS = {
    "a loop nobody meant": Case(
        lambda c: c.set("Influence_TrustfulnessOnStress", reinforcesBecause=None),
        "this loop feeds itself: give one of them reinforcesBecause, or break it: Influence_StressOnTrustfulness, Influence_Trust",
    ),
    "a loop through a factor": Case(
        lambda c: c.set("Influence_GermsOnInfection", scaledBy=[level("State_Immunity")]),
        "or break it: Influence_GermsOnInfection, Influence_InfectionOnImmunity",
    ),
    "a loop through a test": Case(
        lambda c: c.set("Influence_GermsOnInfection", scaledBy=None, onlyWhen=[{"noneOf": [level("State_Immunity", below=0.1)]}]),
        "or break it: Influence_GermsOnInfection, Influence_InfectionOnImmunity",
    ),
    "a loop through a curve that goes both ways": Case(
        # More energy means less stress, and more stress means less energy.
        lambda c: push(c, "StressOnEnergy", "State_Stress", "State_Energy", -0.01),
        "or break it: Influence_EnergyOnStress, Influence_StressOnEnergy",
    ),
    "a reason for no loop": Case(
        lambda c: c.set("Influence_NauseaOnStress", reinforcesBecause="It seemed like a good idea."),
        "Influence_NauseaOnStress says reinforcesBecause, but is in no loop",
    ),
}

ILLNESS = {
    "a cure that does nothing": Case(
        lambda c: relieve(c, "Starvation", "Feed", "Push"),
        "Illness_Starvation: Action_Push is meant to relieve it, but nothing it does can bring State_Energy up",
    ),
    "cold air against the cold": Case(
        # It warms a creature with thick down, and makes others grow some. Neither is a cure.
        lambda c: (care(c, "Air", "Signal_ColdAir"), relieve(c, "Hypothermia", "Air", "WrapUp")),
        "Illness_Hypothermia: Action_Air is meant to relieve it, but nothing it does can bring State_Warmth up",
    ),
    "cold air that warms less than it chills": Case(
        lambda c: (
            care(c, "Air", "Signal_ColdAir"),
            relieve(c, "Hypothermia", "Air", "WrapUp"),
            c.set("Influence_DownOnWarmth", onlyWhen=None),
        ),
        "Illness_Hypothermia: Action_Air is meant to relieve it",
    ),
    "a cure by growing": Case(
        lambda c: (
            push(c, "MuscleOnNausea", "Trait_MuscleStrength", "State_Nausea", -0.1),
            relieve(c, "UpsetStomach", "GiveMedicine", "Hop"),
        ),
        "Illness_UpsetStomach: Action_Hop is meant to relieve it",
    ),
    "less of what lowers is no push up": Case(
        # Medicine lowers infection, which lowers energy. But energy never comes back by itself.
        lambda c: (
            c.set("State_Energy", restingLevel=0),
            push(c, "InfectionOnEnergy", "State_Infection", "State_Energy", -0.1),
            relieve(c, "Starvation", "Feed", "GiveMedicine"),
        ),
        "Illness_Starvation: Action_GiveMedicine is meant to relieve it",
    ),
    "a cure for a state no illness waits for": Case(
        lambda c: c.set("Illness_UpsetStomach", clearsWhen=[ADULT]),
        "Illness_UpsetStomach: Action_GiveMedicine is meant to relieve it, but no state decides whether that clears",
    ),
    "a death the player can't prevent": Case(
        lambda c: relieve(c, "Starvation", "Eat"),
        "Illness_Starvation can kill, but nothing a caretaker does can help against it (rule: Game 5)",
        "check_player_can_save",
    ),
    "a starving creature that always refuses": Case(
        lambda c: (relieve(c, "Starvation", "Feed"), c.set("Action_Feed", declinedWhen=[level("State_Energy", below=0.9)])),
        "Illness_Starvation can kill, but Action_Feed never works while a creature has it",
        "check_player_can_save",
    ),
    "a sleep that ends only when rested": Case(
        lambda c: c.set("Action_Sleep", endsWhen=[level("State_Tiredness", below=0.1)]),
        "Action_Sleep dulls noticing and can go on while Illness_Hypothermia sets in, which can kill (rule: Game 5)",
        "check_sleepers_wake",
    ),
    "a sleep that has to be slept out": Case(
        lambda c: c.set("Action_Sleep", endsWhen=None), "Action_Sleep dulls noticing and can go on while Illness_Starvation sets in"
    ),
    "a sleep that ends when it is too late": Case(
        lambda c: c.set("Action_Sleep", endsWhen=[{"anyOf": [level("State_Warmth", below=0.1), level("State_Energy", below=0.2)]}]),
        "Action_Sleep dulls noticing and can go on while Illness_Hypothermia sets in",
    ),
    "food only for the well fed": Case(
        lambda c: (relieve(c, "Starvation", "Feed"), c.set("Action_Feed", onlyWhen=[level("State_Energy", of="Other", atLeast=0.5)])),
        "Illness_Starvation can kill, but Action_Feed never works while a creature has it",
        "check_player_can_save",
    ),
}

GENE = {"geneExpression": "Blended", "unmatched": "Alone", "combining": "Added"}
UNUSED = {
    "a gene for nothing": Case(
        lambda c: c.add("Gene_Whistling", "GeneDefinition", **GENE),
        "Gene_Whistling does nothing: it influences nothing, and no rule reads it. Use it, remove it, or say in keptFor what will (rule",
        "check_nothing_is_unused",
    ),
    "a signal nobody feels": Case(
        lambda c: c.remove("Influence_BitterTasteOnStress", "Influence_BitterTasteOnDelight"),
        "Signal_BitterTaste does nothing",
        "check_nothing_is_unused",
    ),
    "a state nobody notices": Case(
        lambda c: (
            c.add("State_Itch", "StateDefinition", describes="Creature", startingLevel=0),
            push(c, "Itch", "State_Stress", "State_Itch", 1),
        ),
        "State_Itch does nothing: it doesn't show",
        "check_nothing_is_unused",
    ),
    "a wish nothing can meet": Case(
        lambda c: c.add("Drive_Safety", "DriveDefinition", scaledBy=[level("State_Nausea")], seeks="life:Dimension_Safe"),
        "Drive_Safety does nothing: no action hopes for what it seeks",
        "check_nothing_is_unused",
    ),
    "an affordance no action needs": Case(
        lambda c: c.add("Affordance_Shiny", "AffordanceDefinition"), "Affordance_Shiny does nothing", "check_nothing_is_unused"
    ),
    "a circumstance only another unused one names": Case(
        lambda c: (
            c.add("Circumstance_Full", "CircumstanceDefinition", onlyWhen=[level("State_Energy", atLeast=0.9)]),
            c.add("Circumstance_Content", "CircumstanceDefinition", onlyWhen=[{"circumstance": "life:Circumstance_Full"}]),
        ),
        "Circumstance_Full does nothing",
        "check_nothing_is_unused",
    ),
}

BACK, CROWN, BELLY = ({"growsFrom": f"life:Region_{name}"} for name in ("Back", "Crown", "Belly"))
SPREAD, STRETCH = ({"wentToward": f"life:Direction_{name}"} for name in ("Spread", "Stretch"))


def limits(**changed: int) -> Callable[[Copy], object]:
    usual = {"mostParts": 24, "deepestBranching": 4, "mostOccurrences": 12, "additionsPerPassing": 1}
    return lambda c: c.set("Species_Morrow", bodyLimits={**usual, **changed})


def winged(at_least: float) -> list[dict]:
    return [level("Reading_BroadestSurface", atLeast=at_least)]


BODIES = {
    "a reading of parts that can't be": Case(
        lambda c: c.set("Reading_Counterweight", reckonedFrom={"gathers": "Count", "where": [SPREAD, STRETCH]}),
        "Reading_Counterweight is always 0: nothing that can be or grow gives it anything",
    ),
    "a push on parts in two places": Case(
        lambda c: c.set("Influence_ColdAirOnDown", where=[BACK, CROWN]),
        "Influence_ColdAirOnDown can never push anything: no part is both Region_Back and Region_Crown",
    ),
    "a push where nothing grows": Case(
        lambda c: c.set("Influence_AirTimeOnFlatness", where=[BELLY]), "can never push anything: nothing ever grows from Region_Belly"
    ),
    "a say in what is decided": Case(
        lambda c: c.set("Influence_ColdAirOnCover", where=[SPREAD]), "can never push anything: a part that went Direction_Spread is decided"
    ),
    "a measure with no nurture": Case(
        lambda c: c.remove("Influence_ColdAirOnDown"), "Channel_Down is all nature: nothing that happens", "check_nature_and_nurture"
    ),
    "a loop through a body": Case(
        # Down keeps it warm, and here warmth would thicken its down.
        lambda c: push(c, "WarmthOnDown", "State_Warmth", "Channel_Down", 0.01),
        "or break it: Influence_DownOnWarmth, Influence_WarmthOnDown",
    ),
    "a wing a founder could grow": Case(
        lambda c: c.set("Circumstance_BroadWinged", onlyWhen=winged(0.2)),
        "Circumstance_BroadWinged is meant to be beyondFounders, but nothing in the limits of a founder's body keeps one from it",
    ),
    "a wing that is only beyond founders in one of two ways": Case(
        lambda c: c.set("Circumstance_BroadWinged", onlyWhen=[{"anyOf": [*winged(0.78), level("Reading_Lift", atLeast=0.9)]}]),
        "Circumstance_BroadWinged is meant to be beyondFounders",
    ),
    "a wing no family can grow": Case(
        lambda c: (c.drop_lines(), limits(additionsPerPassing=0)(c)),
        "Action_Soar can never be done: nothing can raise Reading_BroadestSurface to 0.78",
    ),
    "a wing nobody can use": Case(lambda c: c.remove("Action_Soar"), "Circumstance_BroadWinged does nothing", "check_nothing_is_unused"),
    "a reading nobody reads": Case(
        lambda c: c.set("Action_BuildNest", onlyWhen=None),
        "Reading_Clutter does nothing: it influences nothing, and no rule reads it",
        "check_nothing_is_unused",
    ),
}

EGGS = {
    "an egg that waits for a meal": Case(
        lambda c: c.set("Species_Morrow", hatchesWhen=[level("State_Energy", atLeast=0.5)]),
        "Species_Morrow.hatchesWhen can never pass in an egg: Egg has no State_Energy",
    ),
    "an egg that waits to be grown": Case(
        lambda c: c.set("Species_Morrow", hatchesWhen=[ADULT]), "hatchesWhen can never pass in an egg: there is no age at which it could"
    ),
    "an egg nothing brings on": Case(
        lambda c: (
            c.remove("Influence_WarmthOnIncubation", "Influence_BodyHeatOnIncubation"),
            c.set("State_Incubation", restingLevel=None, halfLifeHours=None),
        ),
        "Species_Morrow.hatchesWhen can never pass in an egg: nothing can raise State_Incubation to 0.8",
    ),
    "an egg brought on by what only the hatched feel": Case(
        lambda c: c.set("Influence_WarmthOnIncubation", cause="life:State_Delight"),
        "Influence_WarmthOnIncubation can never push anything: nothing that has State_Incubation ever has State_Delight",
    ),
    "a push for the hatched on what only eggs have": Case(
        lambda c: c.set("Influence_WarmthOnIncubation", during="Hatched"),
        "Influence_WarmthOnIncubation can never push anything: it is only",
    ),
    "an illness of eggs": Case(
        lambda c: c.set("Illness_UpsetStomach", setsInWhen=[level("State_Incubation", atLeast=0.4)]),
        "Illness_UpsetStomach.setsInWhen can never pass: Creature has no State_Incubation",
    ),
    "color that is decided before anything can change it": Case(
        lambda c: c.set("Influence_WarmthOnHue", during="Hatched", onlyWhen=[ADULT]), "Influence_WarmthOnHue can never push anything"
    ),
}

CREDIT = {
    "thanking itself for a meal": Case(
        # Whoever is fed is the Other, and whoever eats alone has none. So there is nobody to credit.
        lambda c: c.set("Dimension_Safe", credits="Other"),
        "Dimension_Safe can never be learned: no signal with anyone it credits",
    ),
    "expecting something of itself": Case(
        lambda c: c.set("Action_Cuddle", declinedWhen=[{"expects": "life:Dimension_Comforting", "about": "Other", "below": -0.6}]),
        "Action_Cuddle.declinedWhen can never pass",
    ),
}

SAIL, DOWN = level("Reading_GlideSurface", atLeast=0.75), level("Reading_Insulation", atLeast=1)
BOTH = "Circumstance_AllSailAndAllDown"


def takes(flatness: float, down: float) -> Callable[[Copy], object]:
    uses = [{"channel": "life:Channel_Flatness", "takes": flatness}, {"channel": "life:Channel_Down", "takes": down}]
    return lambda c: c.set("Allocation_Skin", uses=uses)


TRADEOFFS = {
    "a trade-off with room for everything": Case(
        takes(0.4, 0.4),
        "Allocation_Skin rules out Circumstance_AllSailAndAllDown, but all of that together needs only 0.46 of it, so there is room for "
        "everything at once. A claim that something can never happen may rest on a limit that is there to make it so.",
    ),
    "a trade-off with a side nobody can have": Case(
        takes(0.5, 2.8),
        "but Circumstance_AllSailAndAllDown.onlyWhen[1] can't even pass by itself: nothing can raise Reading_Insulation to 1",
    ),
    "a trade-off that never gets to what is read": Case(
        # A small body needs little surface for a lot of lift. So however little there is to share, that stands in nobody's way.
        lambda c: c.set(BOTH, onlyWhen=[level("Reading_Lift", atLeast=0.75), DOWN]),
        "but Reading_Lift needs nothing of it, so there is room for everything at once",
    ),
    "a trade-off with a way around it": Case(
        lambda c: c.set(BOTH, onlyWhen=[{"anyOf": [SAIL, level("Trait_BodySize", atLeast=0.5)]}, DOWN]),
        "so there is room for everything at once",
    ),
    "a trade-off between a thing and itself": Case(lambda c: c.set(BOTH, onlyWhen=[DOWN]), "needs only 0.44 of it"),
    "a trade-off between what nothing reads": Case(
        lambda c: (
            c.add(
                "Reading_Fluff",
                "ReadingDefinition",
                reckonedFrom={"gathers": "Sum", "multiplies": "life:Channel_Down"},
                fullAt=2,
            ),
            c.set(BOTH, onlyWhen=[SAIL, level("Reading_Fluff", atLeast=1)]),
        ),
        "Reading_Fluff does nothing: it influences nothing, and no rule reads it",
        "check_nothing_is_unused",
    ),
    "a share for each part of a growing kind": Case(
        # The more down there is, the more room there would be for down.
        lambda c: c.set("Allocation_Skin", sharedAmong="life:Reading_DownyParts"),
        "Allocation_Skin is sharedAmong Reading_DownyParts, but that isn't a Count of parts by nothing but the channels they have",
    ),
    "a share for each pet at home": Case(
        lambda c: c.set("Allocation_Skin", sharedAmong="life:Reading_PetsAtHome"),
        "How much there is to share may never change while a body grows",
    ),
    "parts that bring nobody knows how much": Case(
        lambda c: c.set("Allocation_Skin", furtherShare=None), "Allocation_Skin: sharedAmong says which parts bring something"
    ),
    "a trade-off that a large body gets around": Case(
        # In all, and not as a share of its parts: with enough of them there is room for any number of sheets and any amount of down.
        lambda c: c.set(BOTH, onlyWhen=[level("Reading_Sheets", atLeast=0.075), level("Reading_DownyParts", atLeast=0.1)]),
        "so there is room for everything at once",
    ),
    "a channel that shares twice": Case(
        lambda c: c.set(
            "Allocation_Skin", uses=[{"channel": "life:Channel_Down", "takes": 0.4}, {"channel": "life:Channel_Down", "takes": 0.3}]
        ),
        "Allocation_Skin.uses gives Channel_Down twice",
    ),
    "an action that needs all there could be of both": Case(
        lambda c: c.set("Action_Glide", onlyWhen=[SAIL, DOWN]),
        "Action_Glide can never be done: no body has room for that much Reading_GlideSurface and Reading_Insulation, by what",
    ),
    "a trade-off that was taken out by halves": Case(
        lambda c: c.remove("Allocation_Skin"), "Circumstance_AllSailAndAllDown does nothing", "check_nothing_is_unused"
    ),
    "a gesture of what no body has": Case(
        lambda c: c.set("Expression_UpsetEars", where=[BELLY]),
        "Expression_UpsetEars can never be seen: nothing ever grows from Region_Belly",
    ),
    "a gesture of a region no core has": Case(
        lambda c: (
            c.add("Region_Tail", "RegionDefinition"),
            c.add("Expression_Wag", "ExpressionDefinition", shows="life:State_Delight", gesture="Sway", region="life:Region_Tail"),
        ),
        "Expression_Wag can never be seen: no core has Region_Tail",
    ),
    "a warning that shows and warns of nothing": Case(
        lambda c: (
            c.add("WarningSign_Itchy", "WarningSignDefinition", playerSees="It scratches itself.", playerHint="It itches. Give it a bath."),
            c.add("Expression_Itchy", "ExpressionDefinition", shows="life:WarningSign_Itchy", gesture="Tremble"),
        ),
        "WarningSign_Itchy does nothing",
        "check_nothing_is_unused",
    ),
}

BROKEN: dict[str, Case] = {**HAPPENS, **DEVELOPS, **LOOPS, **ILLNESS, **UNUSED, **BODIES, **EGGS, **CREDIT, **TRADEOFFS}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


# ---- What no check may refuse ----


def scaled(key: str, by: float) -> Callable[[Copy], object]:
    """The same life with every one of some number multiplied, however deep it is."""

    def scale(node: dict) -> None:
        for value in node.values():
            for part in value if isinstance(value, list) else [value]:
                if isinstance(part, dict):
                    scale(part)
        if key in node:
            node[key] = node[key] * by

    return lambda c: c.retune(scale)


def replaced(key: str, old: object, new: object) -> Callable[[Copy], object]:
    return lambda c: c.retune(lambda node: node.update({key: new}) if node.get(key) == old else None)


def thresholds(node: dict) -> None:
    """Every test asks for a little less at the bottom and a little more at the top."""
    for value in node.values():
        for part in value if isinstance(value, list) else [value]:
            if isinstance(part, dict):
                thresholds(part)
    if node.get("atLeast", 0) > 0:
        node["atLeast"] = node["atLeast"] * 0.7
    if 0 < node.get("below", 0) < 0.5:
        node["below"] = node["below"] * 1.1


def without_tradeoff(c: Copy) -> None:
    """Takes the one trade-off out on purpose: its file, and the two stories that say what it rules out."""
    for file in ("tradeoffs", "stories/siblings", "stories/second-pair"):
        (c.root / f"ontology/samples/{file}.jsonld").unlink()


RETUNED = {
    "pushes a thousand times weaker": scaled("strength", 0.001),
    "pushes a hundred times stronger": scaled("strength", 100),
    "states that recover ten times slower": scaled("halfLifeHours", 10),
    "steep responses": replaced("responseCurve", "Linear", "Steep"),
    "linear responses": replaced("responseCurve", "Saturating", "Linear"),
    "newborns that start hungry": lambda c: c.set("State_Energy", startingLevel=0.1),
    "founders that are all alike": scaled("founderSpread", 0),
    "founders that carry little": scaled("founderMean", 0.3),
    "families that change four times as fast": lambda c: scale_numbers(c, ["mutationChance"], 4),
    "mutations that hardly change anything": scaled("mutationSize", 0.01),
    "bodies with more room": limits(mostParts=60, mostOccurrences=40, deepestBranching=9),
    "air that carries less": scaled("fullAt", 1.5),
    "leanings that hardly count": scaled("leaningCounts", 0.01),
    "a longer childhood": lambda c: (scaled("closesAtDay", 2)(c), scaled("plasticityAfterClosing", 0.1)(c)),
    "a hungrier world": lambda c: (scaled("fatalAfterHours", 0.5)(c), c.set("Influence_NourishmentOnEnergy", strength=0.001)),
    "a creature that learns slowly": lambda c: (
        scaled("evidenceForHalf", 20)(c),
        scaled("kindShare", 0.1)(c),
        scaled("watchingShare", 0.1)(c),
    ),
    "a fearful hand that weighs less": lambda c: c.set("Influence_FearedTouchOnStress", strength=0.001),
}

HONEST = {
    "length that is all inherited, but only on spare food": lambda c: c.remove("Influence_EnergyOnLength"),
    "a purely learned character": lambda c: (
        c.without_taste_for("life:Gene_NoveltySeeking"),
        c.remove("Influence_GeneOnCuriosity", "Gene_NoveltySeeking"),
        c.found(_without_novelty),
    ),
    "a character each body changes in its own way": lambda c: (
        c.set("Influence_CompanyOnTrustfulness", onlyWhen=[AIRY]),
        push(c, "NearnessOnTrustfulness", "Signal_Company", "Trait_Trustfulness", 0.01, onlyWhen=[{"noneOf": [AIRY]}]),
    ),
    "a character that changes by one thing when young and another when grown": lambda c: (
        c.set("Influence_NoveltyOnCuriosity", onlyWhen=[{"noneOf": [ADULT]}]),
        push(c, "PlayOnCuriosity", "Signal_Exertion", "Trait_Curiosity", 0.01, onlyWhen=[ADULT]),
    ),
    "one body or another": lambda c: c.set("Action_Glide", onlyWhen=[{"anyOf": [AIRY, DOWNY]}]),
    "only a plain body": lambda c: c.set("Action_Hop", onlyWhen=[{"noneOf": [AIRY, DOWNY]}]),
    "food for distress, because hunger frets": lambda c: relieve(c, "Distress", "Feed", "Hide"),
    "holding for distress, though a feared hand upsets": lambda c: (
        relieve(c, "Distress", "Cuddle", "Hide"),
        relieve(c, "Hypothermia", "HoldClose", "WrapUp", "Hide"),
        c.set("Action_Cuddle", emits=[{"signal": "life:Signal_GentleTouch", "level": 1, "to": "Other"}, *_rest_of_cuddle()]),
    ),
    "a cure that takes away what hurts": lambda c: (
        # Medicine never calms by itself, but stress rests low once nothing sickens the creature.
        c.set("Influence_EnergyOnStress", responseCurve="Linear", strength=0.001),
        relieve(c, "Distress", "GiveMedicine", "Hide"),
    ),
    "a box that does all the hiding": lambda c: c.set("Action_Hide", emits=None),
    "a warm place to go": lambda c: (
        c.set("PlaceKind_Room", emits=[{"signal": "life:Signal_Cover", "level": 0.1, "to": "Inside"}]),
        relieve(c, "Hypothermia", "HoldClose", "WrapUp", "Wander"),
    ),
    "an illness only the young get": lambda c: c.set(
        "Illness_UpsetStomach", setsInWhen=[level("State_Nausea", atLeast=0.4), {"noneOf": [ADULT]}]
    ),
    "a loop that holds itself back": lambda c: push(c, "TirednessOnEnergy", "State_Tiredness", "State_Energy", 0.01),
    "a pain it only wants to avoid": lambda c: c.add(
        "Dimension_Painless",
        "DimensionDefinition",
        learnsFrom="life:State_Warmth",
        goodWhen="Rises",
        credits=["Place"],
        evidenceForHalf=1,
        fadesHalfLifeDays=10,
        kindShare=0.5,
    ),
    "a kind of life without a mind": lambda c: c.add(
        # It has a genome and a body, and grows. It has no temper, wants nothing and goes nowhere.
        "Species_Moss",
        "SpeciesDefinition",
        core="life:Core_Morrow",
        bodyLimits={"mostParts": 40, "deepestBranching": 8, "mostOccurrences": 40, "additionsPerPassing": 3},
        foundsWith=[{"block": "life:Block_Back", "foundsSprouts": [{**_bud(), "address": "tuft"}]}],
    ),
    "eggs that hatch at once": lambda c: (
        c.set("Species_Morrow", hatchesWhen=None),
        c.set("State_Incubation", keptFor="Another kind of creature."),
        c.set("LifeStage_RipeEgg", keptFor="Another kind of creature."),
    ),
    "an egg that can be frightened, and calmed": lambda c: (
        c.set("State_Stress", during="Both"),
        c.set("Influence_ThunderOnStress", during="Both"),
        c.set("Influence_CoverOnStress", during="Both"),
    ),
    "holding an egg like anyone else": lambda c: c.set("Action_Cuddle", otherIs=["Egg", "Hatched"]),
    "a new measure of a part, as mere content": lambda c: (
        c.add(
            "Channel_Tip",
            "GrowthChannelDefinition",
            primitive="Hue",
            developsDuring="life:Window_PartGrowth",
            startingLevel=0.2,
            halfLifeHours=100,
        ),
        c.found(
            lambda blocks: blocks["Back"]["foundsSprouts"][0]["foundsLevels"].append(
                {"quality": "life:Channel_Tip", "founderMean": 0.5, "founderSpread": 0.5}
            )
        ),
        push(c, "SunOnTip", "Signal_Daylight", "Channel_Tip", 0.01, where=[BACK]),
    ),
    "a back that shows at once what is added": lambda c: c.set("Block_Back", scaffoldExpression="Fuller"),
    "a gene that does more the more often it is there": lambda c: c.set("Gene_EarGrowth", unmatched="AgainstNothing", combining="Added"),
    "gliding only without a crowd": lambda c: (
        c.add("Reading_Crowd", "ReadingDefinition", reckonedFrom={"includes": ["Hatched", "Eggs"], "within": "Place"}, fullAt=8),
        c.set("Action_Glide", onlyWhen=[AIRY, {"quantity": "life:Reading_Crowd", "atMost": 3}]),
    ),
    "a comfort learned from whoever did it": lambda c: c.set("Dimension_Comforting", credits=["Doer", "Other", "Partner", "Thing"]),
    "things kept for later": lambda c: (
        c.add("Gene_Whistling", "GeneDefinition", keptFor="Whistling, once there are birds.", **GENE),
        c.add("Signal_Whistle", "SignalDefinition", keptFor="Whistling, once there are birds."),
        c.add("Affordance_Whistle", "AffordanceDefinition", keptFor="Whistling, once there are birds."),
        care(
            c,
            "Whistle",
            "Signal_Whistle",
            involves=["Other", "Thing"],
            needsAffordance="life:Affordance_Whistle",
            keptFor="Birds, some day.",
        ),
    ),
    "a new toy, food and illness": lambda c: (
        c.add("ThingKind_Kite", "ThingKindDefinition", offersAffordance="life:Affordance_Rollable"),
        c.add(
            "Illness_Exhaustion",
            "IllnessDefinition",
            setsInWhen=[level("State_Tiredness", atLeast=0.95)],
            clearsWhen=[level("State_Tiredness", below=0.5)],
            warningSign="life:WarningSign_Listless",
            relievedBy="life:Action_Sleep",
        ),
    ),
}


def _bud() -> dict:
    levels = [{"quality": f"life:Channel_{name}", "founderMean": 0.5, "founderSpread": 0.2} for name in ("Length", "Flatness")]
    place = {"onRegion": "life:Region_Back", "along": 0.1, "around": 0, "leaning": 0, "turned": 0}
    return {"address": "bud", **place, "foundsLevels": levels}


def _without_novelty(blocks: dict[str, dict]) -> None:
    alleles = blocks["Nature"]["foundsAlleles"]
    alleles[:] = [allele for allele in alleles if allele["address"] != "novelty-seeking"]


def _rest_of_cuddle() -> list[dict]:
    """What a cuddle gives besides touch, without the cover that would calm by itself."""
    company = {"signal": "life:Signal_Company", "level": 1, "to": "Other"}
    return [company, {"signal": "life:Signal_AffectionSeen", "level": 1, "to": "Bystanders"}]


@pytest.mark.parametrize("change", [*RETUNED.values(), *HONEST.values()], ids=[*RETUNED, *HONEST])
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


def test_a_changed_limit_asks_only_for_the_definitions_that_rest_on_it(life: Copy) -> None:
    """Rule Checks 2. The build says that this is allowed, and once the trade-off is taken back nothing else is wrong."""
    life.retune(thresholds)
    found = life.problems()
    assert found and all("can never happen may rest on a limit" in p and p.endswith("(rule: Checks 2)") for p in found), found
    without_tradeoff(life)
    assert life.problems() == []


# ---- What the limits of a body prove ----


def test_the_wing_needs_four_generations(life: Copy) -> None:
    """No founder, child or grandchild has room for it, and their children do."""
    life.pin()
    o = load(life.root)
    circumstance, reading = o.entry("Circumstance_BroadWinged"), o.entry("Reading_BroadestSurface")
    needed = circumstance["onlyWhen"][0]["atLeast"] * reading["fullAt"]
    assert circumstance["beyondFounders"] and fewest_generations(o, circumstance["onlyWhen"]) == 3
    assert [most(o, reading, generation) >= needed for generation in range(5)] == [False, False, False, True, True]


def test_no_level_a_founder_carries_brings_the_wing_closer(life: Copy) -> None:
    """The proof is from limits alone: founders that carry all there can be of everything are no nearer."""
    life.pin()
    life.retune(lambda node: [_fill(block) for block in node.get("foundsWith", [])])
    assert life.problems() == []
    o = load(life.root)
    assert fewest_generations(o, o.entry("Circumstance_BroadWinged")["onlyWhen"]) == 3


def _fill(block: dict) -> None:
    for sprout in block.get("foundsSprouts", []):
        for inherited_level in sprout["foundsLevels"]:
            inherited_level.update(founderMean=1, founderSpread=0)


def test_parts_only_meet_in_the_middle_when_one_is_there(life: Copy) -> None:
    """A bud on the middle of the back can join what is on both sides, so then twice as many can be one surface."""
    reading = "Reading_BroadestSurface"
    sided = load(ROOT)
    middle = {**_bud(), "address": "middle"}
    middle["foundsLevels"].append({"quality": "life:Channel_Joining", "founderMean": 0.5, "founderSpread": 0})
    life.found(lambda blocks: blocks["Back"]["foundsSprouts"].append(middle))
    both = load(life.root)
    assert (most(sided, sided.entry(reading), 0), most(both, both.entry(reading), 0)) == (1, 4)


def test_gliding_is_worked_out_and_not_named() -> None:
    """What gliding needs is an amount of surface for a size, from any parts of a body and whatever way they went."""
    o = load(ROOT)
    lift = o.entry("Reading_Lift")["reckonedFrom"]
    surface = o.entry(o.entry(lift["portion"])["reckonedFrom"]["portion"])["reckonedFrom"]
    assert "Reading_Lift" in {test.get("quantity") for test in o.entry("Action_Glide")["onlyWhen"]}
    assert surface["where"] == () and lift["over"] == "Trait_BodySize"


# ---- What a trade-off rules out ----

ALL_OF_BOTH = {"Reading_GlideSurface": 0.75, "Reading_Insulation": 1.0}

# All that good care, luck and descent could do about it.
GENEROUS = {
    "all the food and air there is": scaled("strength", 1000),
    "growth that never slows": scaled("halfLifeHours", 0.001),
    "families that change all the time": lambda c: scale_numbers(c, ["mutationChance"], 5),
    "any number of parts": limits(mostParts=1000, mostOccurrences=1000, deepestBranching=1000),
    "founders full of everything": lambda c: c.retune(lambda node: [_fill(block) for block in node.get("foundsWith", [])]),
    "a childhood that lasts": scaled("closesAtDay", 9),
}


@pytest.mark.parametrize("change", GENEROUS.values(), ids=GENEROUS.keys())
def test_nothing_that_helps_growth_lifts_a_trade_off(life: Copy, change: Callable[[Copy], object]) -> None:
    before, _ = load(ROOT), change(life)
    after = load(life.root)
    assert life.problems() == []
    shares = [share_needed(o, o.entry("Allocation_Skin"), ALL_OF_BOTH) for o in (before, after)]
    assert shares[0] == shares[1] > 1
    creature = Scene({"Self": ("Self", "Creature")})
    tests = after.entry(BOTH)["onlyWhen"]
    assert "Allocation_Skin" in reach(after).obstacle(tests, creature)
    assert [reach(after).obstacle((test,), creature) for test in tests] == [None, None]


def test_a_trade_off_is_one_file_to_take_out(life: Copy) -> None:
    """Without it nothing else has to change, and one body can have all of both."""
    tests = load(ROOT).entry(BOTH)["onlyWhen"]
    without_tradeoff(life)
    assert life.problems() == []
    o = load(life.root)
    assert o.all("AllocationDefinition") == [] and reach(o).obstacle(tests, Scene({"Self": ("Self", "Creature")})) is None


def test_what_is_needed_least_is_found_among_bodies_of_any_size() -> None:
    """The build looks at a few numbers of parts only. Trying all of them comes to the same."""
    o = load(ROOT)
    skin, chance = o.entry("Allocation_Skin"), random.Random(5)
    takes = {use["channel"]: use["takes"] for use in skin["uses"]}
    for _ in range(200):
        sheets, downy, glide, warm = (chance.choice([0, chance.uniform(0, most)]) for most in (30, 30, 1, 1))
        asked = {"Reading_Sheets": sheets, "Reading_DownyParts": downy, "Reading_GlideSurface": glide, "Reading_Insulation": warm}
        flat = [takes["Channel_Flatness"] * max(sheets, glide * parts) for parts in range(1, 3000)]
        down = [takes["Channel_Down"] * 0.4 * max(math.ceil(downy), warm * parts) for parts in range(1, 3000)]
        least = min((one + other) / room_for(skin, parts) for parts, (one, other) in enumerate(zip(flat, down), 1))
        assert share_needed(o, skin, asked) <= least + 1e-9 and least < share_needed(o, skin, asked) + 0.02


def test_more_parts_leave_more_room_and_a_little_less_for_each() -> None:
    skin = load(ROOT).entry("Allocation_Skin")
    each = [room_for(skin, parts) / parts for parts in range(1, 60)]
    assert each == sorted(each, reverse=True) and each[-1] > 0.5
    assert room_for(skin, 40) > 5 * room_for(skin, 4), "so a wild body isn't held to the skin of a founder"


def test_what_nothing_shares_never_competes() -> None:
    o = load(ROOT)
    assert share_needed(o, o.entry("Allocation_Skin"), {"Reading_Counterweight": 99.0, "Reading_Clutter": 99.0}) == 0


# ---- Whom a creature thanks ----


def test_a_cuddled_pet_credits_its_partner_and_never_itself() -> None:
    can = reach(load(ROOT))
    held = [e.scene for e in can.exposures if (e.emitter, e.signal, e.to) == ("Action_Cuddle", "Signal_GentleTouch", "Other")]
    assert held
    for scene in held:
        assert scene.who["Self"] == ("Other", "Creature")
        assert creditor(scene, "Partner") == creditor(scene, "Doer") == "Doer" and scene.kind("Doer") == "Caretaker"
        assert creditor(scene, "Other") is None


def test_each_of_two_credits_the_other_and_a_bystander_has_no_partner() -> None:
    can = reach(load(ROOT))
    leaning = [e for e in can.exposures if e.emitter == "Action_SnuggleUp" and e.signal == "Signal_Company"]
    found = {(e.to, e.scene.kind("Other")): creditor(e.scene, "Partner") for e in leaning}
    assert found["Doer", "Creature"] == "Other" and found["Other", "Creature"] == "Doer"
    assert found["Doer", "Caretaker"] is None, (
        "whoever leans against somebody who only looks on is with nobody, whatever little company that is"
    )
    watching = next(e.scene for e in can.exposures if e.signal == "Signal_AffectionSeen")
    assert (creditor(watching, "Partner"), creditor(watching, "Doer"), creditor(watching, "Other")) == (None, "Doer", "Other")


# ---- Eggs ----


def test_an_egg_can_be_cared_for_and_cannot_fall_ill() -> None:
    o = load(ROOT)
    can = reach(o)
    assert {scene.kind("Other") for scene in can.done["Action_WarmEgg"]} == {"Egg"}
    assert ("Egg", "Signal_Cover") in can.received and can.acts(o.entry("Influence_WarmthOnIncubation"), (0, 9))
    for illness in o.all("IllnessDefinition"):
        assert {scene.kind("Self") for scene in can.scenes_of(illness)} == {"Creature"}
    for action in ("Action_Feed", "Action_Cuddle", "Action_GiveMedicine", "Action_Eat"):
        assert "Egg" not in {kind for scene in can.done[action] for _, kind in scene.who.values()}


# ---- The report ----


def test_the_real_ontology_leaves_nothing_to_report() -> None:
    assert report(load(ROOT)) == []


def test_the_report_names_what_does_nothing_yet(life: Copy) -> None:
    life.set("Gene_EarGrowth", keptFor="Ears, once they grow.")
    life.set(
        "Action_Eat", hopes=[{"seeks": "life:Dimension_Nourishing", "from": "Thing"}, {"seeks": "life:Dimension_Safe", "from": "Thing"}]
    )
    assert life.problems() == []
    assert report(load(life.root)) == [
        "Gene_EarGrowth is in use, so it needs no keptFor any more",
        "Action_Eat hopes for Dimension_Safe, but no drive seeks that",
    ]
