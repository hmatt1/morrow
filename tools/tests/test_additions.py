"""Things somebody new to Morrow might want to add, each laid over a copy as data and nothing else.

They come from two reviews that tried them out. What those couldn't say then, or only by a detour, is said here directly. From the first: a
pet that keeps a hoard, a game in a pond, leaves that pile up, a loud guest, one long tail that isn't four short ones, and a cure that takes
two things at once. From the second: a toy that is made of two things and uses them up, feeling at home in a place because of what was done
there, learning more by watching the old, wild ones among the samples themselves, and a kind of creature with a state that no other has.
"""

from __future__ import annotations

import json
from collections.abc import Callable
from dataclasses import dataclass

import pytest
from conftest import WITH_GROUPS, Case, Copy, real
from morrow_ontology.causality import fewest_generations, reach, withheld
from morrow_ontology.inheritance import most
from morrow_ontology.model import MODULES, Ontology, directions, load
from morrow_ontology.stories import outdated
from morrow_ontology.structure import lacks

HOUR, MINUTE, A_DAY = ({"strengthPer": f"life:Timescale_{name}"} for name in ("Hour", "Minute", "Day"))


def one(name: str, summary: str, **fields: object) -> dict:
    """One definition. Its class is in its name."""
    return {"@id": f"life:{name}", "@type": f"{name.split('_')[0]}Definition", "summary": summary, **fields}


def push(name: str, cause: str, effect: str, strength: float, per: dict, **fields: object) -> dict:
    summary = f"{cause} pushes {effect}."
    ends = {"cause": f"life:{cause}", "effect": f"life:{effect}", "strength": strength, "responseCurve": "Linear"}
    return one(f"Influence_{name}", summary, **ends, **per, **fields)


def gives(signal: str, to: str, level: float = 1, *scaled_by: dict, **fields: object) -> dict:
    return {"signal": f"life:{signal}", "level": level, "to": to, **({"scaledBy": list(scaled_by)} if scaled_by else {}), **fields}


def of(quantity: str, whose: str = "Self", **limits: object) -> dict:
    return {"quantity": f"life:{quantity}", "of": whose, **limits}


def lasts(shortest: int, longest: int) -> dict:
    return {"shortestSeconds": shortest, "longestSeconds": longest}


def by(performer: str, *involves: str, **fields: object) -> dict:
    return {"performedBy": performer, **({"involves": list(involves)} if involves else {}), **fields}


def drawn(weight: float, *factors: dict) -> list[dict]:
    return [{"weight": weight, "scaledBy": list(factors)}]


def fun(*roles: str) -> list[dict]:
    return [{"seeks": "life:Dimension_Fun", "from": list(roles)}]


CURIOUS = of("Trait_Curiosity")

# ---- The ten ----

MUSIC_BOX = [
    one("Signal_Music", "Soft notes from a music box."),
    one("Signal_WindingUp", "A spring being wound tight."),
    one("State_Winding", "How tightly it is wound.", describes="Thing", startingLevel=1, restingLevel=0, halfLifeHours=2),
    one("Affordance_Windable", "It has a key that can be wound."),
    one(
        "ThingKind_MusicBox",
        "It calms whoever is near, and wears down while it plays.",
        offersAffordance="life:Affordance_Windable",
        startsWith=[{"state": "life:State_Intact", "level": 1}, {"state": "life:State_Winding", "level": 1}],
        goneWhen=[of("State_Intact", below=0.05)],
        emits=[gives("Signal_Music", "Around", 0.8, of("State_Winding"))],
    ),
    push("MusicOnStress", "Signal_Music", "State_Stress", -0.02, MINUTE),
    push("PlayingWearsIt", "State_Winding", "State_Intact", -0.01, HOUR),
    push("WindingUpOnWinding", "Signal_WindingUp", "State_Winding", 1, MINUTE),
    one(
        "Action_WindUp",
        "The caretaker winds it up.",
        **by("Caretaker", "Thing", needsAffordance="life:Affordance_Windable"),
        **lasts(5, 15),
        emits=[gives("Signal_WindingUp", "Thing")],
    ),
]

HOUSEPLANT = [
    one("Signal_Watering", "Fresh water poured onto soil."),
    one("Signal_Greenery", "Something green and alive in the room."),
    one("State_Moisture", "How damp the soil is.", describes="Thing", startingLevel=1, restingLevel=0, halfLifeHours=48),
    one(
        "State_Lushness",
        "How upright it stands.",
        describes="Thing",
        startingLevel=1,
        visible=True,
        playerSees="Its leaves droop when it is dry, and perk up again once it has water.",
    ),
    one("Affordance_Waterable", "It can be watered."),
    one(
        "ThingKind_Houseplant",
        "A plant in a pot. It brightens a room, and wilts without water.",
        offersAffordance="life:Affordance_Waterable",
        startsWith=[{"state": "life:State_Moisture", "level": 1}, {"state": "life:State_Lushness", "level": 1}],
        goneWhen=[of("State_Lushness", below=0.05)],
        emits=[gives("Signal_Greenery", "Around", 0.6, of("State_Lushness"))],
    ),
    one(
        "Action_WaterPlant",
        "The caretaker waters it.",
        **by("Caretaker", "Thing", needsAffordance="life:Affordance_Waterable"),
        **lasts(5, 15),
        emits=[gives("Signal_Watering", "Thing")],
    ),
    push("WateringOnMoisture", "Signal_Watering", "State_Moisture", 1, MINUTE),
    {**push("MoistureOnLushness", "State_Moisture", "State_Lushness", 0.05, HOUR), "responseCurve": "Centered"},
    push("GreeneryOnStress", "Signal_Greenery", "State_Stress", -0.01, HOUR),
]

DUST_FEVER = [
    one("State_Dirt", "How dirty a place has become.", describes="Place", startingLevel=0, restingLevel=1, halfLifeHours=72),
    one("Signal_Filth", "Dust and grime."),
    one("Signal_Sweeping", "Dirt being swept out."),
    one(
        "Action_Sweep",
        "The caretaker sweeps a place.",
        **by("Caretaker", "Place"),
        **lasts(30, 180),
        emits=[gives("Signal_Sweeping", "Place")],
    ),
    push("SweepingOnDirt", "Signal_Sweeping", "State_Dirt", -0.5, MINUTE),
    one("State_Fever", "How far a fever has taken hold.", describes="Creature", startingLevel=0),
    push("FilthOnFever", "Signal_Filth", "State_Fever", 0.05, HOUR),
    # One push that needs both: rest causes it, and only warmth lets it work.
    push("WarmRestOnFever", "Signal_Slumber", "State_Fever", -0.1, HOUR, onlyWhen=[of("State_Warmth", atLeast=0.7)]),
    one(
        "WarningSign_Flushed",
        "A fever that is taking hold.",
        playerSees="Its ears are hot and it breathes heavily.",
        playerHint="It has caught a fever from the dirt. Keep it warm and let it rest.",
    ),
    one("Expression_Flushed", "It breathes fast and heavily.", shows="life:WarningSign_Flushed", gesture="Quicken"),
    one(
        "Illness_DustFever",
        "A fever from a dirty room. Rest cures it, but only in the warm.",
        setsInWhen=[of("State_Fever", atLeast=0.4)],
        clearsWhen=[of("State_Fever", below=0.1)],
        warningSign="life:WarningSign_Flushed",
        relievedBy=["life:Action_Sleep", "life:Action_WrapUp"],
    ),
]

POND = [
    one("Gene_WaterLove", "Whether water delights it or upsets it.", geneExpression="Blended", unmatched="Alone", combining="Added"),
    one("Signal_Water", "Cool water around its feet."),
    one("Affordance_Swimmable", "There is water enough to swim in."),
    one(
        "PlaceKind_Pond",
        "A shallow pond.",
        offersAffordance="life:Affordance_Swimmable",
        startsWith=[{"state": "life:State_Openness", "level": 1}],
        emits=[gives("Signal_Water", "Inside"), gives("Signal_ColdAir", "Inside", 1, of("Signal_Winter"))],
    ),
    push("WaterOnDelight", "Signal_Water", "State_Delight", 0.04, MINUTE, scaledBy=[of("Gene_WaterLove")]),
    push("WaterOnStress", "Signal_Water", "State_Stress", 0.03, MINUTE, scaledBy=[of("Gene_WaterLove", inverted=True)]),
    one(
        "Action_Swim",
        "It goes to wherever there is water and swims.",
        **by("Creature", "Place", placeNeedsAffordance="life:Affordance_Swimmable"),
        **lasts(60, 600),
        moves={"what": "DoerToPlace", "at": "Start"},
        emits=[gives("Signal_Exertion", "Doer", 0.5)],
        appeal=drawn(0.3, of("Gene_WaterLove")),
        hopes=fun("Place"),
    ),
    one(
        "Action_Splash",
        "It splashes about where it is, if that is water.",
        **by("Creature", placeNeedsAffordance="life:Affordance_Swimmable"),
        **lasts(20, 60),
        emits=[gives("Signal_Novelty", "Doer", 0.5)],
        appeal=drawn(0.2, CURIOUS),
    ),
]

TAG = [
    one("Signal_Tagged", "Being tapped, and so being it."),
    one("Signal_Untagged", "Having tapped somebody else."),
    one("State_BeingIt", "Whether it is the one that chases.", describes="Creature", startingLevel=0, restingLevel=0, halfLifeHours=0.5),
    push("TaggedOnBeingIt", "Signal_Tagged", "State_BeingIt", 1, MINUTE),
    push("UntaggedOnBeingIt", "Signal_Untagged", "State_BeingIt", -1, MINUTE),
    one(
        "Action_PlayTag",
        "It chases another and taps it.",
        **by("Creature", "Other", otherIs="Hatched", occupiesOther=True),
        **lasts(15, 120),
        effort=0.15,
        declinedWhen=[{"expects": "life:Dimension_Comforting", "about": "Doer", "below": -0.4}],
        emits=[
            *(gives(signal, to, 0.6) for signal in ("Signal_Exertion", "Signal_Novelty", "Signal_Company") for to in ("Doer", "Other")),
            gives("Signal_Tagged", "Other"),
            gives("Signal_Untagged", "Doer"),
        ],
        appeal=[*drawn(0.3, of("State_Energy"), CURIOUS), *drawn(1.5, of("State_BeingIt"))],
        hopes=fun("Other"),
    ),
]

HOARD = [
    one("Affordance_Shiny", "It glints and catches the eye."),
    one("ThingKind_Pebble", "A smooth and shiny pebble.", offersAffordance="life:Affordance_Shiny"),
    one(
        "Reading_Hoard",
        "How many shiny things there are in it.",
        reckonedFrom={"includes": "Things", "within": "Thing", "needsAffordance": "life:Affordance_Shiny"},
        fullAt=10,
    ),
    one("Signal_Riches", "Looking at all it has gathered."),
    push("RichesOnDelight", "Signal_Riches", "State_Delight", 0.05, MINUTE),
    one(
        "Action_Stash",
        "It puts something shiny into its box, unless that is full.",
        **by("Creature", "Thing", "Tool", needsAffordance="life:Affordance_Shiny", toolNeedsAffordance="life:Affordance_Hollow"),
        **lasts(20, 60),
        onlyWhen=[of("Reading_Hoard", "Tool", atMost=30)],
        moves={"what": "ThingIntoTool", "at": "Completion"},
        emits=[gives("Signal_Novelty", "Doer", 0.5)],
        appeal=drawn(0.5, CURIOUS),
        hopes=fun("Thing", "Tool"),
    ),
    one(
        "Action_Admire",
        "It looks into its box. The more there is in it, the better.",
        **by("Creature", "Thing", needsAffordance="life:Affordance_Hollow"),
        **lasts(20, 120),
        onlyWhen=[of("Reading_Hoard", "Thing", atLeast=0.1)],
        emits=[gives("Signal_Riches", "Doer", 1, of("Reading_Hoard", "Thing"))],
        appeal=drawn(0.3, of("Reading_Hoard", "Thing")),
        hopes=fun("Thing"),
    ),
    one(
        "Action_LayOut",
        "It takes something shiny out and puts it down where it is.",
        **by("Creature", "Thing", needsAffordance="life:Affordance_Shiny"),
        **lasts(5, 20),
        moves={"what": "ThingToPlace", "at": "Completion"},
        emits=[gives("Signal_Novelty", "Doer", 0.2)],
        appeal=drawn(0.1, CURIOUS),
    ),
]

SUNG_TO = [
    one("Signal_Lullaby", "A soft song sung to an egg."),
    one(
        "Action_SingToEgg",
        "The caretaker sings to an egg.",
        **by("Caretaker", "Other", otherIs="Egg"),
        **lasts(20, 600),
        emits=[gives("Signal_Lullaby", "Other")],
    ),
    one(
        "Window_EggTemper",
        "When an egg's temper is shaped by what it hears.",
        countsFrom="Beginning",
        opensAtDay=0,
        closesAtDay=3,
        plasticityCurve="Constant",
        afterClosing="Resistant",
        plasticityAfterClosing=0.05,
    ),
    one(
        "Trait_Calmness",
        "How easily it settles down.",
        aspect="Character",
        developsDuring="life:Window_EggTemper",
        startingLevel=0.3,
        playerSeesLow="It starts at small noises and takes a while to settle.",
        playerSeesHigh="It hums softly to itself and settles easily.",
    ),
    one("Expression_Settled", "It lies loosely.", shows="life:Trait_Calmness", gesture="Droop"),
    one("Expression_Jumpy", "It twitches all over.", shows="life:Trait_Calmness", inverted=True, gesture="Tremble"),
    push("LullabyOnHue", "Signal_Lullaby", "Channel_Hue", 0.2, A_DAY, during="Egg"),
    push("LullabyOnCalmness", "Signal_Lullaby", "Trait_Calmness", 0.3, A_DAY, during="Egg"),
    push("TouchOnCalmness", "Signal_GentleTouch", "Trait_Calmness", 0.02, HOUR),
    push("StressOnCalmness", "State_Stress", "Trait_Calmness", -0.02, A_DAY),
    push(
        "CalmnessOnStress",
        "Trait_Calmness",
        "State_Stress",
        -0.02,
        HOUR,
        reinforcesBecause="Calm feeds itself. Stress drifts back to rest, and calmness gets hard to change.",
    ),
]

AUTUMN = [
    one("Signal_Autumn", "The height of autumn outside."),
    one("Cycle_Autumn", "Autumn, at its height in October.", signal="life:Signal_Autumn", period="Year", peaksAt=0.78),
    one("Signal_LeafFall", "Dry leaves coming down."),
    one("State_Leaves", "How deep the leaves lie.", describes="Place", startingLevel=0, restingLevel=0, halfLifeHours=72),
    one(
        "State_Crispness",
        "How far a pile of leaves is from rotting away.",
        describes="Thing",
        startingLevel=1,
        restingLevel=0,
        halfLifeHours=60,
    ),
    one("Affordance_Scatterable", "It flies apart when something lands in it."),
    one(
        "ThingKind_LeafPile",
        "A pile of dry leaves.",
        offersAffordance="life:Affordance_Scatterable",
        startsWith=[{"state": "life:State_Crispness", "level": 1}],
        goneWhen=[of("State_Crispness", below=0.1)],
    ),
    one(
        "Happening_LeavesFall",
        "Leaves come down wherever it is open to the sky, and gather in a pile.",
        onlyWhen=[of("Signal_Autumn", atLeast=0.4), of("State_Openness", atLeast=0.8)],
        chancePerHour=0.08,
        **lasts(600, 3600),
        reaches="Place",
        makes=[{"madeKind": "life:ThingKind_LeafPile", "goesTo": "Place", "at": "Completion", "howMany": 1}],
        emits=[gives("Signal_LeafFall", "Places")],
    ),
    push("LeafFallOnLeaves", "Signal_LeafFall", "State_Leaves", 0.4, HOUR),
    one(
        "Action_Rustle",
        "It runs through the leaves where it is.",
        **by("Creature"),
        **lasts(30, 300),
        onlyWhen=[of("State_Leaves", "Place", atLeast=0.2)],
        emits=[gives("Signal_Novelty", "Doer", 0.8, of("State_Leaves", "Place"))],
        appeal=drawn(0.6, CURIOUS, of("State_Leaves", "Place")),
    ),
    one(
        "Action_DiveIn",
        "It jumps into a pile of leaves.",
        **by("Creature", "Thing", needsAffordance="life:Affordance_Scatterable"),
        **lasts(5, 20),
        emits=[gives("Signal_AirTime", "Doer", 0.5), gives("Signal_Novelty", "Doer")],
        appeal=drawn(0.4, CURIOUS),
        hopes=fun("Thing"),
    ),
]

LOUD_GUEST = [
    one("Gene_Voice", "How strong its voice tends to be.", geneExpression="Blended", unmatched="Alone", combining="Added"),
    one(
        "Trait_Loudness",
        "How loud its voice is.",
        aspect="Body",
        developsDuring="life:Window_Lifelong",
        startingLevel=0.3,
        restingLevel=0.3,
        halfLifeHours=720,
        playerSees="You can hear it through a closed door.",
    ),
    push("VoiceOnLoudness", "Gene_Voice", "Trait_Loudness", 0.01, A_DAY),
    push("CompanyOnLoudness", "Signal_Company", "Trait_Loudness", 0.01, HOUR),
    one("Signal_LoudVoice", "A booming voice nearby."),
    one(
        "Action_Greet",
        "It greets another, as loudly as it can.",
        **by("Creature", "Other", otherIs=["Hatched", "Guest"]),
        **lasts(10, 60),
        emits=[gives("Signal_LoudVoice", "Other", 1, of("Trait_Loudness", "Doer")), gives("Signal_Company", "Other", 0.8)],
        appeal=drawn(0.3, of("Trait_Trustfulness")),
    ),
    push(
        "LoudVoiceOnStress",
        "Signal_LoudVoice",
        "State_Stress",
        0.04,
        MINUTE,
        scaledBy=[
            of("Trait_Trustfulness", inverted=True),
            {"expects": "life:Dimension_Fun", "about": "Doer", "side": "Good", "inverted": True},
        ],
        reinforcesBecause="A shy pet is upset by what makes it shyer. It gets used to whoever turns out to be fun.",
    ),
]

TAIL = [
    one("Region_Rump", "The rear end of its body."),
    one("Block_Tail", "What grows at its rear.", scaffoldExpression="Fuller"),
    one(
        "Reading_TailLength",
        "How long its longest tail is, from its rump to the tip.",
        reckonedFrom={"gathers": "Longest", "multiplies": "life:Channel_Length", "where": [{"growsFrom": "life:Region_Rump"}]},
        fullAt=4,
    ),
    one(
        "Circumstance_CanHang",
        "Its tail is long enough to wrap around a branch, as no founder's could ever be.",
        beyondFounders=True,
        onlyWhen=[of("Reading_TailLength", atLeast=0.5)],
    ),
    one("Affordance_Graspable", "A long tail can wrap around it."),
    one("ThingKind_Branch", "A sturdy branch.", offersAffordance=["life:Affordance_Graspable", "life:Affordance_Climbable"]),
    one(
        "Action_Hang",
        "It hangs from a branch by its tail.",
        **by("Creature", "Thing", needsAffordance="life:Affordance_Graspable"),
        **lasts(30, 300),
        onlyWhen=[{"circumstance": "life:Circumstance_CanHang"}],
        emits=[gives("Signal_Balancing", "Doer", 0.8)],
        appeal=drawn(0.4, CURIOUS),
        hopes=fun("Thing"),
    ),
]


HANDMADE = [
    one("Affordance_StickLike", "It is long and thin and can be held in the mouth."),
    one("Affordance_Tieable", "It can be wound around something and tied."),
    one("ThingKind_Twig", "A dry twig.", offersAffordance="life:Affordance_StickLike"),
    one("ThingKind_Ribbon", "A bit of ribbon.", offersAffordance="life:Affordance_Tieable"),
    one("ThingKind_Rattle", "A twig with a ribbon around it.", offersAffordance="life:Affordance_Rollable"),
    one(
        "Action_MakeRattle",
        "It winds a ribbon around a twig. Then there is a toy, and no twig and no ribbon any more.",
        **by("Creature", "Thing", "Tool", needsAffordance="life:Affordance_StickLike", toolNeedsAffordance="life:Affordance_Tieable"),
        **lasts(120, 600),
        makes=[{"madeKind": "life:ThingKind_Rattle", "goesTo": "Doer", "at": "Completion", "howMany": 1, "usesUp": ["Thing", "Tool"]}],
        emits=[gives("Signal_Novelty", "Doer", 0.6)],
        appeal=drawn(0.2, CURIOUS),
        hopes=fun("Thing", "Tool"),
    ),
]

AT_HOME = [
    one("Signal_Surroundings", "All that a place looks, sounds and smells like."),
    one(
        "Dimension_Homeliness",
        "Whether it is calm in this very place. Another room of the same kind says nothing about it.",
        learnsFrom="life:State_Stress",
        goodWhen="Falls",
        credits="Place",
        evidenceForHalf=0.6,
        fadesHalfLifeDays=60,
        kindShare=0,
    ),
    push(
        "StrangePlaceOnStress",
        "Signal_Surroundings",
        "State_Stress",
        0.05,
        HOUR,
        scaledBy=[{"expects": "life:Dimension_Homeliness", "about": "Place", "side": "Good", "inverted": True}],
    ),
]

JEALOUS = [
    push(
        "YoungerOneCuddledOnStress",
        "Signal_AffectionSeen",
        "State_Stress",
        0.03,
        MINUTE,
        scaledBy=[
            {"expects": "life:Dimension_Comforting", "about": "Doer", "side": "Good"},
            {"expects": "life:Dimension_Fun", "about": "Other", "side": "Good", "inverted": True},
            of("Reading_Age"),
            of("Reading_Age", "Other", inverted=True),
        ],
    ),
]

TEACHER = [
    one(
        "Action_ShowAround",
        "An old one shows a younger one something it has come to like.",
        **by("Creature", "Other", "Thing", otherIs="Hatched"),
        **lasts(60, 600),
        onlyWhen=[{"duringStage": "life:LifeStage_Elder"}, {"expects": "life:Dimension_Fun", "about": "Thing", "atLeast": 0.2}],
        emits=[gives("Signal_Novelty", "Other"), gives("Signal_Company", "Other", 0.5), gives("Signal_Company", "Doer", 0.5)],
        appeal=drawn(0.4, of("State_Company", inverted=True)),
    ),
]

WILD_BIRDS = [
    one(
        "PopulationRules_Standard",
        "The numbers of all groups. A direction with groups of its own says others under this very name.",
        changesEveryDays=1,
        skipsEveryDays=30,
        petWantsPerDay=1,
        likenessesKept=3,
    ),
    one("ThingKind_Rowanberries", "A bunch of orange berries.", offersAffordance="life:Affordance_Edible"),
    one("Species_Rowan", "A small tree that is there to be lived on.", startsWith=[{"state": "life:State_Warmth", "level": 0.5}]),
    one(
        "WayOfLife_Fruiting",
        "It bears berries, few enough to run out.",
        bears=[{"bearsKind": "life:ThingKind_Rowanberries", "bearsPerDay": 2}],
    ),
    one(
        "WayOfLife_Flocking",
        "It comes for the berries and goes on where there are none.",
        feedsOn=[{"eats": "life:ThingKind_Rowanberries", "wantsPerDay": 1}],
        roams={"roamsPerDay": 0.2, "roamsTogether": True},
    ),
]

MERLING = [
    one(
        "Core_Merling",
        "A smooth body with a face, a belly and two flanks, and nothing to stand on.",
        coreRegions=[
            {"region": f"life:Region_{name}", "along": along, "around": 0, "leaning": 0, "turned": 0, "takesParts": parts}
            for name, along, parts in (("Face", 1, False), ("Belly", 0.5, False), ("Flank", 0.4, True))
        ],
    ),
    # On a back they would leave a family of mixed descent more room for the wing, and its story would say so.
    one("Region_Flank", "The side of its body."),
    one("Block_Fins", "What grows on a swimmer's flanks.", scaffoldExpression="Fuller"),
    one(
        "Species_Merling",
        "It lives in the sea and has no legs. It feels all that anybody does, and dries out besides.",
        core="life:Core_Merling",
        temper="life:Temper_Morrow",
        bodyLimits={"mostParts": 24, "deepestBranching": 4, "mostOccurrences": 12, "additionsPerPassing": 1},
        startsWith=[{"state": "life:State_WetSkin", "level": 1}],
        foundsWith=[
            {
                "block": "life:Block_Fins",
                "foundsSprouts": [
                    {
                        **{"address": "fin", "onRegion": "life:Region_Flank", "along": 0.5, "around": 0, "leaning": 0.5, "turned": 0},
                        "foundsLevels": [{"quality": "life:Channel_Length", "founderMean": 0.5, "founderSpread": 0.3}],
                    }
                ],
            }
        ],
    ),
    one(
        "State_WetSkin",
        "How wet its skin is.",
        describes="Creature",
        onlyIfNamed=True,
        startingLevel=1,
        restingLevel=0,
        halfLifeHours=6,
        visible=True,
        playerSees="Its skin gleams, and goes dull when it has been out of the water for long.",
    ),
    one("Expression_WetSkin", "It gleams all over.", shows="life:State_WetSkin", gesture="Raise"),
    one("Signal_Seawater", "Salt water all around it."),
    one(
        "PlaceKind_Tidepool",
        "A pool the tide has left.",
        startsWith=[{"state": "life:State_Openness", "level": 1}],
        emits=[gives("Signal_Seawater", "Inside")],
    ),
    push("SeawaterOnWetSkin", "Signal_Seawater", "State_WetSkin", 0.5, MINUTE),
    {**push("WetSkinOnStress", "State_WetSkin", "State_Stress", -0.05, HOUR), "responseCurve": "Centered"},
    # Whoever has no legs shows in another way what others show by them.
    one("Expression_HurtAllOver", "It trembles.", shows="life:State_Injury", gesture="Tremble"),
    one("Expression_LimpingAllOver", "It hangs to one side.", shows="life:WarningSign_Limping", gesture="Droop"),
    one(
        "Expression_CarefulFace",
        "It keeps its head down.",
        shows="life:Trait_Curiosity",
        inverted=True,
        gesture="Droop",
        region="life:Region_Face",
    ),
]


# ---- What they change of what is there: lists that get one more entry ----


def more(name: str, **entries: list) -> Callable[[Copy], object]:
    """Adds to the lists of an entry."""

    def change(life: Copy) -> None:
        _, document = life._file_with(name)
        node = next(node for node in document["@graph"] if node["@id"] == f"life:{name}")
        before = {key: value if isinstance(value := node.get(key, []), list) else [value] for key in entries}
        life.set(name, **{key: before[key] + entries[key] for key in entries})

    return change


def born_with(block: str, address: str, gene: str) -> Callable[[Copy], object]:
    allele = {"address": address, "gene": f"life:{gene}", "founderMean": 0.5, "founderSpread": 0.4}
    return lambda life: life.found(lambda blocks: blocks[block]["foundsAlleles"].append(allele))


def with_a_tail(life: Copy) -> None:
    place = {"along": 0.1, "around": 0, "leaning": 0.5, "turned": 0}
    levels = [{"quality": "life:Channel_Length", "founderMean": 0.4, "founderSpread": 0.3}]
    sprout = {"address": "tail", "onRegion": "life:Region_Rump", **place, "foundsLevels": levels}
    more("Core_Morrow", coreRegions=[{"region": "life:Region_Rump", **place}])(life)
    more("Species_Morrow", foundsWith=[{"block": "life:Block_Tail", "foundsSprouts": [sprout]}])(life)


@dataclass(frozen=True)
class Addition:
    """New definitions, what that adds to the lists of others, and what has to be so once they are there."""

    adds: list[dict]
    shows: Callable[[Ontology], bool]
    changes: tuple[Callable[[Copy], object], ...] = ()

    def lay(self, life: Copy) -> None:
        text = json.dumps({"@context": "../context.jsonld", "@graph": self.adds})
        (life.root / "ontology/samples/added.jsonld").write_text(text, encoding="utf-8")
        for change in self.changes:
            change(life)


def reaches(o: Ontology, signal: str, whom: str = "Creature", **who: str) -> bool:
    exposures = (e for e in reach(o).exposures if e.signal == signal and e.scene.kind("Self") == whom)
    return any(all(e.scene.kind(role) == kind for role, kind in who.items()) for e in exposures)


ADDITIONS = {
    "a music box that calms and wears down": Addition(MUSIC_BOX, lambda o: reaches(o, "Signal_Music", Thing="ThingKind_MusicBox")),
    "a houseplant that has to be watered": Addition(HOUSEPLANT, lambda o: reaches(o, "Signal_Greenery")),
    "a fever from dirt, cured by rest in the warm": Addition(
        DUST_FEVER,
        lambda o: "Illness_DustFever" in o.entries and withheld(o, o.entry("Illness_DustFever")) == [],
        (
            more(
                "PlaceKind_Room",
                startsWith=[{"state": "life:State_Dirt", "level": 0}],
                emits=[gives("Signal_Filth", "Inside", 1, of("State_Dirt"))],
            ),
        ),
    ),
    "a pond, for families that love water": Addition(
        POND,
        lambda o: {scene.kind("Place") for name in ("Action_Swim", "Action_Splash") for scene in reach(o).done[name]} == {"PlaceKind_Pond"},
        (
            more("HomeKind_Cottage", opensWith=["life:PlaceKind_Pond"]),
            more("Dimension_Fun", credits=["Place"]),
            born_with("Habits", "water-love", "Gene_WaterLove"),
        ),
    ),
    # Nobody has to tell any illness of the new game.
    "a game of tag at home": Addition(TAG, lambda o: "Action_PlayTag" in withheld(o, o.entry("Illness_Starvation"))),
    "a hoard of shiny things in a box": Addition(
        HOARD,
        lambda o: (
            {(s.kind("Thing"), s.kind("Tool")) for s in reach(o).done["Action_Stash"]} == {("ThingKind_Pebble", "ThingKind_CardboardBox")}
        ),
    ),
    "an egg that is sung to": Addition(SUNG_TO, lambda o: reaches(o, "Signal_Lullaby", "Egg")),
    "leaves that fall, pile up and are played in": Addition(
        AUTUMN,
        lambda o: {scene.kind("Place") for scene in reach(o).done["Action_Rustle"]} == {"PlaceKind_Garden"},
        (more("PlaceKind_Garden", startsWith=[{"state": "life:State_Leaves", "level": 0}]),),
    ),
    "a loud guest and a shy pet": Addition(
        LOUD_GUEST, lambda o: reaches(o, "Signal_LoudVoice", Doer="Guest"), (born_with("Frame", "voice", "Gene_Voice"),)
    ),
    "a tail that is one day long enough to hang by": Addition(
        TAIL, lambda o: fewest_generations(o, o.entry("Circumstance_CanHang")["onlyWhen"]) > 0, (with_a_tail,)
    ),
}

ADDITIONS |= {
    "a toy it makes of two things": Addition(
        HANDMADE,
        lambda o: o.entry("Action_MakeRattle")["makes"][0]["usesUp"] == ("Thing", "Tool") and bool(reach(o).done["Action_MakeRattle"]),
    ),
    "feeling at home, and strange elsewhere": Addition(
        # Whatever calms it in a place speaks for that place: a cuddle as much as a stove.
        AT_HOME,
        lambda o: (
            ("Dimension_Homeliness", "Good", "Place") in reach(o).expected and reaches(o, "Signal_GentleTouch", Place="PlaceKind_Room")
        ),
        tuple(more(f"PlaceKind_{name}", emits=[gives("Signal_Surroundings", "Inside")]) for name in ("Room", "Garden")),
    ),
    "an older one that is jealous, and comes round": Addition(JEALOUS, lambda o: "Influence_YoungerOneCuddledOnStress" in reach(o).acting),
    "an old one that slows down and teaches": Addition(
        TEACHER,
        lambda o: bool(reach(o).done["Action_ShowAround"]) and o.entry("Dimension_Fun")["watchingScaledBy"][-1]["of"] == "Doer",
        (more("Dimension_Fun", watchingScaledBy=[of("Reading_Age", "Doer", curve="Saturating")]),),
    ),
    "a legless kind that lives in water": Addition(
        MERLING,
        lambda o: (
            [lacks(o, o.entry(f"Species_{name}"), "State_WetSkin") for name in ("Merling", "Morrow")] == [False, True]
            and not lacks(o, o.entry("Species_Merling"), "State_Stress")
        ),
        (more("HomeKind_Cottage", opensWith=["life:PlaceKind_Tidepool"]),),
    ),
}
if all((real().root / "ontology/schema" / name).is_dir() for name in MODULES):
    ADDITIONS["wild birds that share a rowan with the pets"] = Addition(WILD_BIRDS, lambda o: len(o.all("PopulationRulesDefinition")) == 1)


@pytest.mark.parametrize("addition", ADDITIONS.values(), ids=ADDITIONS.keys())
def test_it_can_be_added_as_data(life: Copy, addition: Addition) -> None:
    """The build has nothing against it, no story is the worse for it, and it does what it is there for."""
    addition.lay(life)
    assert set(life.outdated()) <= set(outdated(real()))
    assert addition.shows(load(life.root))


def test_all_of_them_together_in_every_direction(life: Copy) -> None:
    """Whoever adds something to the samples needs to know of none of them."""
    changes = tuple(change for addition in ADDITIONS.values() for change in addition.changes)
    Addition([node for addition in ADDITIONS.values() for node in addition.adds], lambda o: True, changes).lay(life)
    assert set(life.outdated()) <= set(outdated(real()))
    there = directions(life.root)
    assert {"calm", *(WITH_GROUPS if "PopulationRulesDefinition" in real().classes else ())} <= set(there)
    for name in there:
        assert life.problems(name) == [], name


# ---- What the new words must not let through ----


def fever(**changed: object) -> Callable[[Copy], object]:
    """The fever can kill, and the player only has what is said here against it."""

    def change(life: Copy) -> None:
        ADDITIONS["a fever from dirt, cured by rest in the warm"].lay(life)
        path = life.root / "ontology/samples/added.jsonld"
        document = json.loads(path.read_text(encoding="utf-8"))
        document["@graph"][-1].update(fatalAfterHours=48, rescueHours=48, **changed)
        path.write_text(json.dumps(document), encoding="utf-8")

    return change


def hot_bottle(life: Copy) -> None:
    """Something that goes on warming after the caretaker has gone, while the pet goes back to sleep."""
    fever(relievedBy=["life:Action_Sleep", "life:Action_WarmBed"])(life)
    life.add(
        "Action_WarmBed",
        "ActionDefinition",
        **by("Caretaker", "Other", otherIs="Hatched", occupiesOther=True, emergency=True),
        **lasts(20, 60),
        emits=[gives("Signal_Cover", "Other", 1, afterSeconds=14400)],
    )


def without(quantity: str, name: str) -> Callable[[Copy], object]:
    """The greeting is as loud as something that nobody could know of a guest."""

    def change(life: Copy) -> None:
        ADDITIONS["a loud guest and a shy pet"].lay(life)
        greeting = [gives("Signal_LoudVoice", "Other", 1, of(quantity, "Doer")), gives("Signal_Company", "Other", 0.8)]
        _, document = life._file_with(name)
        path = life.root / "ontology/samples/added.jsonld"
        next(node for node in document["@graph"] if node["@id"] == f"life:{name}").update(emits=greeting, otherIs="Guest")
        path.write_text(json.dumps(document), encoding="utf-8")

    return change


BROKEN: dict[str, Case] = {
    "an emergency that wakes whoever has to sleep": Case(
        lambda c: (
            fever(relievedBy=["life:Action_Sleep", "life:Action_HoldClose"])(c),
            # Held for as long as somebody holds it, with nothing that lasts.
            c.set("Action_HoldClose", emits=[gives("Signal_Cover", "Other", 0.9)]),
        ),
        "Illness_DustFever can kill, but Action_HoldClose breaks off what it would need, so a pet could wait in vain",
        "check_every_pet_can_be_saved",
    ),
    "warmth that lets nothing work": Case(
        lambda c: (ADDITIONS["a fever from dirt, cured by rest in the warm"].lay(c), _never_warm(c)),
        "Illness_DustFever: Action_WrapUp is meant to relieve it, but nothing it does can bring State_Fever down",
    ),
    "a guest as loud as its genes": Case(
        without("Gene_Voice", "Action_Greet"),
        "Signal_LoudVoice can never reach anyone: Action_Greet.emits[0] would give it off, but Action_Greet.emits[0].scaledBy[0] is "
        "always 0, because Guest has no Gene_Voice",
    ),
    "swimming where there is no water": Case(
        lambda c: (
            c.add("Affordance_Swimmable", "AffordanceDefinition"),
            c.set("Action_Hop", placeNeedsAffordance="life:Affordance_Swimmable"),
        ),
        "Action_Hop can never be done: there is nothing to do it with",
    ),
    "a rescue that needs a pond": Case(
        lambda c: (
            c.add("Affordance_Swimmable", "AffordanceDefinition"),
            c.set("PlaceKind_Garden", offersAffordance="life:Affordance_Swimmable"),
            c.set("Action_HoldClose", placeNeedsAffordance="life:Affordance_Swimmable"),
        ),
        "Action_HoldClose: Nothing may stand in the way of an emergency",
        "EmergencyRule",
    ),
    "asking a place for what it hasn't": Case(
        lambda c: c.set("Action_Hop", onlyWhen=[of("State_Intact", "Place", atLeast=0.5)]),
        "Action_Hop can never be done: PlaceKind_BigLeaf has no State_Intact",
    ),
    "a storm that hands something over": Case(
        lambda c: c.set("Happening_Thunder", makes=[{"madeKind": "life:ThingKind_Nest", "goesTo": "Doer", "at": "Start", "howMany": 1}]),
        "Happening_Thunder.makes[0] goes to a Doer, but a happening has none",
    ),
    "putting something into nothing": Case(
        lambda c: c.set("Action_Push", moves={"what": "ThingIntoTool", "at": "Completion"}),
        "Action_Push.moves needs a Tool, but Action_Push involves none",
    ),
    "counting pets by what they afford": Case(
        lambda c: c.set(
            "Reading_Clutter", reckonedFrom={"includes": "Hatched", "within": "Place", "needsAffordance": "life:Affordance_Soft"}
        ),
        "Reading_Clutter.reckonedFrom: Only things afford anything here",
    ),
    "counting what there is none of": Case(
        lambda c: (
            c.add("Affordance_Shiny", "AffordanceDefinition"),
            c.set("Reading_Clutter", reckonedFrom={"includes": "Things", "within": "Place", "needsAffordance": "life:Affordance_Shiny"}),
        ),
        "Reading_Clutter is always 0",
    ),
    "a tail longer than bodies can branch": Case(
        lambda c: (
            ADDITIONS["a tail that is one day long enough to hang by"].lay(c),
            c.drop_lines(),
            c.set(
                "Species_Morrow",
                bodyLimits={"mostParts": 24, "deepestBranching": 1, "mostOccurrences": 12, "additionsPerPassing": 1},
            ),
        ),
        "Action_Hang can never be done: nothing can raise Reading_TailLength to 0.5",
    ),
}


def _never_warm(life: Copy) -> None:
    """Warmth no longer has anything to do with whether rest works."""
    path = life.root / "ontology/samples/added.jsonld"
    document = json.loads(path.read_text(encoding="utf-8"))
    next(node for node in document["@graph"] if node["@id"] == "life:Influence_WarmRestOnFever").pop("onlyWhen")
    path.write_text(json.dumps(document), encoding="utf-8")


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def test_an_emergency_may_leave_warmth_behind_for_the_sleep_after_it(life: Copy) -> None:
    hot_bottle(life)
    assert life.problems() == []


def test_one_long_tail_is_not_four_short_ones(life: Copy) -> None:
    """Copies beside each other never make the longest line longer. Only what grows from the end of another does."""
    life.pin()
    ADDITIONS["a tail that is one day long enough to hang by"].lay(life)
    grows = load(life.root)
    reading = grows.entry("Reading_TailLength")
    assert [most(grows, reading, generation) for generation in range(5)] == [1, 2, 3, 4, 4]
    life.remove("Mutation_SproutExtend", "Mutation_SproutGraft")
    copies = load(life.root)
    assert [most(copies, copies.entry("Reading_TailLength"), generation) for generation in range(3)] == [1, 1, 1]
