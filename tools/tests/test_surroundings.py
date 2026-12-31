"""What reaches what is around it, the ways between places, and tools: what the build refuses, and what it must accept."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import CREATURES, creditor, reach

GARDEN = "PlaceKind_Garden"
JANUARY = 8640000  # when both stories begin


def told_as(file: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def gives(signal: str, to: str, *scaled_by: str, **fields: object) -> dict:
    factors = {"scaledBy": [{"quantity": f"life:{name}"} for name in scaled_by]} if scaled_by else {}
    return {"signal": f"life:{signal}", "level": 0.5, "to": to, **factors, **fields}


def passage(one: str, other: str, openness: float = 1) -> dict:
    return {"passageKind": "life:PassageKind_Door", "onePlace": f"life:{one}", "otherPlace": f"life:{other}", "openness": openness}


def asks(second: int, **payload: object) -> dict:
    return {"inputId": f"at-{second}", "second": second, "sequence": 1, "payload": payload}


def no_way_through(c: Copy) -> None:
    """Nothing is left of passages, and of the stories that are about them."""
    c.remove("PassageKind_Door", "Action_OpenDoor", "Action_ShutDoor")
    c.set(GARDEN, emits=[gives("Signal_Daylight", "Inside", "Signal_Daylight"), gives("Signal_ColdAir", "Inside", "Signal_Winter")])
    for story in ("door", "stove"):
        (c.root / f"ontology/samples/stories/{story}.jsonld").unlink()


# ---- What would wait for something else in the same moment ----

WAITS = {
    "a room that reads what a lamp gives it": Case(
        lambda c: c.set("ThingKind_Lamp", emits=[gives("Signal_Daylight", "Around")]),
        "reads Signal_Daylight, but ThingKind_Lamp gives that to places too, and only after PlaceKind_Garden has read it",
    ),
    "a room that reads what is done to it": Case(
        lambda c: c.set("Action_OpenDoor", emits=[gives("Signal_Winter", "Place")]),
        "reads Signal_Winter, but Action_OpenDoor gives that to places too, and only after PlaceKind_Garden has read it",
    ),
    "a storm that reads what another gives": Case(
        lambda c: c.add(
            "Happening_Snow",
            "HappeningDefinition",
            chancePerHour=0.1,
            shortestSeconds=60,
            longestSeconds=600,
            reaches="Place",
            emits=[gives("Signal_Winter", "Places")],
        ),
        "Happening_Thunder.onlyWhen[0] reads Signal_Winter, but Happening_Snow gives that to places too, and only after",
    ),
    "a room that reads it through a reading": Case(
        lambda c: (
            c.add(
                "Reading_Glow",
                "ReadingDefinition",
                reckonedFrom={"portion": "life:Signal_Daylight", "over": "life:State_Openness", "whenNone": 0},
                fullAt=1,
            ),
            c.set("ThingKind_Lamp", emits=[gives("Signal_Daylight", "Around")]),
            c.set("PlaceKind_Room", emits=[gives("Signal_Daylight", "Inside", "Reading_Glow")]),
            c.set(GARDEN, emits=[gives("Signal_ColdAir", "Next", "Signal_Winter")]),
        ),
        "PlaceKind_Room.emits[0].scaledBy[0] reads Signal_Daylight, but ThingKind_Lamp gives that to places too",
    ),
    "a room that reads what comes from next door": Case(
        lambda c: c.set(GARDEN, emits=[gives("Signal_ColdAir", "Next", "Signal_ColdAir")]),
        "PlaceKind_Garden.emits[0].scaledBy[0] reads Signal_ColdAir, but PlaceKind_Garden can only read the signals of cycles",
    ),
    "a lamp that waits for the dark": Case(
        lambda c: c.set("ThingKind_Lamp", emits=[gives("Signal_Lamplight", "Around", "Signal_Daylight")]),
        "ThingKind_Lamp.emits[0].scaledBy[0] reads Signal_Daylight, but ThingKind_Lamp can only read the signals of nothing",
    ),
    "a box that lets through what it is given": Case(
        lambda c: c.set("ThingKind_CardboardBox", letsThroughScaledBy=[{"quantity": "life:Signal_RoughPlay"}]),
        "ThingKind_CardboardBox.letsThroughScaledBy[0] reads Signal_RoughPlay, but ThingKind_CardboardBox can only read",
    ),
}

REACHES = {
    "a lamp that shines through a door": Case(
        lambda c: c.set("ThingKind_Lamp", emits=[gives("Signal_Lamplight", "Next")]),
        "ThingKind_Lamp.emits[0] is to Next, but a ThingKindDefinition can only emit to Around, Holder, Inside",
    ),
    "a garden around itself": Case(
        lambda c: c.set(GARDEN, emits=[gives("Signal_ColdAir", "Around")]), "a PlaceKindDefinition can only emit to Inside, Next"
    ),
    "a box that asks where it is": Case(
        lambda c: c.set("ThingKind_CardboardBox", letsThroughScaledBy=[{"quantity": "life:State_Openness", "of": "Place"}]),
        "ThingKind_CardboardBox.letsThroughScaledBy[0] speaks of a Place, but a ThingKind has none",
    ),
    "cold with no way through": Case(
        lambda c: c.remove("PassageKind_Door", "Action_OpenDoor", "Action_ShutDoor"),
        "PlaceKind_Garden.emits[2] is never given off: there is no kind of passage from one place to the next",
    ),
    "a door that is no kind of passage": Case(
        lambda c: c.remove("PassageKind_Door"), "Action_ShutDoor can never be done: there is no kind of passage"
    ),
    "doors nobody ever opens": Case(
        lambda c: c.remove("Action_OpenDoor"),
        "PlaceKind_Garden.emits[2] is never given off: every passage begins shut, and nothing opens one",
    ),
    "opening the way to nowhere": Case(
        lambda c: c.set("Action_OpenDoor", involves=None), "Action_OpenDoor.leavesOpen needs a Place, but Action_OpenDoor involves none"
    ),
}

TOOLS = {
    "a tool of no kind": Case(
        lambda c: c.set("Action_BrushCoat", toolNeedsAffordance=None),
        "Action_BrushCoat: An action that involves a Tool says in toolNeedsAffordance what makes a thing one",
    ),
    "an affordance of no tool": Case(
        lambda c: c.set("Action_Cuddle", toolNeedsAffordance="life:Affordance_Bristly"),
        "Action_Cuddle: An action that involves a Tool says",
    ),
    "a brush there is none of": Case(
        lambda c: c.set("ThingKind_Brush", offersAffordance="life:Affordance_Soft"),
        "Action_BrushCoat can never be done: there is nothing to do it with",
    ),
    "wearing out a tool it doesn't use": Case(
        lambda c: c.set("Action_Hop", emits=[gives("Signal_AirTime", "Doer"), gives("Signal_RoughPlay", "Tool")]),
        "Action_Hop.emits[1] needs a Tool, but Action_Hop involves none",
    ),
    "minding a tool there isn't": Case(
        lambda c: c.set("Action_Cuddle", declinedWhen=[{"expects": "life:Dimension_Comforting", "about": "Tool", "below": -0.6}]),
        "Action_Cuddle.declinedWhen[0] speaks of a Tool, but the action doesn't involve one",
    ),
    "a rescue that needs a tool": Case(
        lambda c: c.set("Action_HoldClose", involves=["Other", "Tool"], toolNeedsAffordance="life:Affordance_Soft"),
        "Action_HoldClose: Nothing may stand in the way of an emergency",
    ),
    "a guest and our brush": Case(
        lambda c: c.set("Action_Romp", involves=["Other", "Tool"], toolNeedsAffordance="life:Affordance_Bristly"),
        "Action_Romp is for a Guest, so it can't involve a Tool",
    ),
}


def two_homes(told: dict[str, dict]) -> None:
    told["Barn"] = {"@id": "life:Barn", "@type": "Home", "homeKind": "life:HomeKind_Cottage"}
    told["MosssRoom"]["home"] = "life:Barn"


def brush_with(tool: str, thing: str | None = None) -> Callable[[dict[str, dict]], object]:
    """Somebody brushes Pip, in the story of the blanket, with whatever this is."""
    people = {"doer": "life:Owner", "other": "life:Pip", "tool": f"life:{tool}", **({"thing": f"life:{thing}"} if thing else {})}
    return lambda told: told["Story"].setdefault("inputs", []).append(asks(4000, action="life:Action_BrushCoat", participants=people))


TOLD = {
    "a door from a room to itself": Case(
        told_as("door", lambda told: told["ThisWorld"]["passages"].append(passage("Garden", "Garden"))),
        "ThisWorld.passages[2]: A passage joins two places, and not one with itself",
    ),
    "a door between two homes": Case(
        told_as("door", two_homes), "ThisWorld.passages[1] joins Garden and MosssRoom, which aren't in one home"
    ),
    "a second door the other way round": Case(
        told_as("door", lambda told: told["ThisWorld"]["passages"].append(passage("Garden", "PipsRoom"))),
        "ThisWorld.passages[2] joins Garden and PipsRoom, which are joined already",
    ),
    "a new door into another home": Case(
        told_as(
            "door",
            lambda told: [
                two_homes(told),
                told["ThisWorld"]["passages"].pop(),
                told["Story"]["inputs"].append(
                    asks(JANUARY + 5, addsPassage="life:PassageKind_Door", onePlace="life:MosssRoom", otherPlace="life:PipsRoom")
                ),
            ],
        ),
        "Story_Door.inputs[1].payload joins MosssRoom and PipsRoom, which aren't in one home",
    ),
    "shutting a door there isn't": Case(
        told_as("door", lambda told: told["ThisWorld"].pop("passages")),
        "Story_Door.inputs[0].payload is about a passage to Garden, but none leads there",
    ),
    "a door that is more than open": Case(
        told_as("door", lambda told: told["ThisWorld"]["passages"][0].update(openness=2)), "ThisWorld.passages[0].openness is 2, but Level"
    ),
    "brushing with a blanket": Case(
        told_as("blanket", brush_with("FirstBlanket")), "Tool FirstBlanket (ThingKind_Blanket), but that can never be done"
    ),
    "a thing that is its own tool": Case(
        told_as("blanket", brush_with("FirstBlanket", "FirstBlanket")), "participants: A tool is another thing than the one it is used on"
    ),
}

BROKEN: dict[str, Case] = {**WAITS, **REACHES, **TOOLS, **TOLD}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


# ---- What no check may refuse ----


def rot_that_spreads(c: Copy) -> None:
    c.add("Signal_Mold", "SignalDefinition")
    c.set("ThingKind_Apple", emits=[gives("Signal_Mold", "Around", "State_Rot")])
    c.add(
        "Influence_MoldOnRot",
        "InfluenceDefinition",
        cause="life:Signal_Mold",
        effect="life:State_Rot",
        strength=0.02,
        strengthPer="life:Timescale_Hour",
        responseCurve="Linear",
    )


def room_that_warms_up(c: Copy) -> None:
    """A stove heats the room itself, and what the room holds of that it gives on, from the next boundary on."""
    c.add("State_RoomWarmth", "StateDefinition", describes="Place", startingLevel=0, restingLevel=0, halfLifeHours=2)
    c.set(
        "PlaceKind_Room",
        startsWith=[{"state": "life:State_RoomWarmth", "level": 0}],
        emits=[gives("Signal_Heat", "Inside", "State_RoomWarmth")],
    )
    c.add(
        "Influence_HeatOnRoom",
        "InfluenceDefinition",
        cause="life:Signal_Heat",
        effect="life:State_RoomWarmth",
        strength=0.1,
        strengthPer="life:Timescale_Hour",
        responseCurve="Linear",
    )


def stick_and_ball(c: Copy) -> None:
    """A creature uses one thing on another, and both can be worn out and hoped for."""
    c.add("Affordance_Long", "AffordanceDefinition")
    wears = {"startsWith": [{"state": "life:State_Intact", "level": 1}], "goneWhen": [{"quantity": "life:State_Intact", "below": 0.05}]}
    c.add("ThingKind_Stick", "ThingKindDefinition", offersAffordance="life:Affordance_Long", **wears)
    c.add(
        "Action_BatAbout",
        "ActionDefinition",
        performedBy="Creature",
        involves=["Thing", "Tool"],
        needsAffordance="life:Affordance_Rollable",
        toolNeedsAffordance="life:Affordance_Long",
        shortestSeconds=60,
        longestSeconds=600,
        onlyWhen=[{"quantity": "life:State_Intact", "of": "Tool", "atLeast": 0.2}],
        emits=[gives("Signal_Exertion", "Doer"), gives("Signal_RoughPlay", "Thing"), gives("Signal_RoughPlay", "Tool")],
        hopes=[{"seeks": "life:Dimension_Fun", "from": ["Thing", "Tool"]}],
    )
    c.set("Dimension_Fun", credits=["Partner", "Thing", "Tool", "Action"])


def thunder_next_door(c: Copy) -> None:
    c.set("Happening_Thunder", emits=[gives("Signal_Thunderclap", "Everyone"), gives("Signal_Thunderclap", "Places")])
    c.set(GARDEN, emits=[gives("Signal_ColdAir", "Next", "Signal_Winter"), gives("Signal_Thunderclap", "Next", "Signal_Thunderclap")])


HONEST = {
    "an apple that spoils the one beside it": rot_that_spreads,
    "a room that warms up": room_that_warms_up,
    "a stick for a ball": stick_and_ball,
    "thunder that is louder with the door open": thunder_next_door,
    "an archway nobody can shut": lambda c: (
        c.add("PassageKind_Archway", "PassageKindDefinition", startsOpen=1, travelSeconds=2),
        c.remove("Action_OpenDoor"),
    ),
    "a door that is left ajar": lambda c: c.set("Action_ShutDoor", leavesOpen=0.1),
    "a world without passages": no_way_through,
    "a door that is asked for twice": told_as(
        "door",
        lambda told: told["Story"]["inputs"].extend(
            asks(JANUARY + second, addsPassage="life:PassageKind_Door", onePlace=f"life:{one}", otherPlace=f"life:{other}")
            for second, one, other in ((20, "PipsRoom", "MosssRoom"), (30, "MosssRoom", "PipsRoom"))
        ),
    ),
    "a door to a new room": told_as(
        "door",
        lambda told: told["Story"].update(
            inputs=[
                *told["Story"]["inputs"],
                asks(JANUARY + 20, addsPlace="life:PlaceKind_Room", toHome="life:Cottage"),
                asks(JANUARY + 21, addsPassage="life:PassageKind_Door", onePlace="life:Attic", otherPlace="life:PipsRoom"),
            ],
            arrivals=[{"newcomer": "life:Attic", "broughtBy": f"at-{JANUARY + 20}"}],
        ),
    ),
    "a brush in a story": told_as(
        "blanket",
        lambda told: [
            told.update(
                Brush={
                    "@id": "life:Brush",
                    "@type": "Thing",
                    "thingKind": "life:ThingKind_Brush",
                    "whereabouts": {"heldBy": "life:Owner"},
                }
            ),
            brush_with("Brush")(told),
        ],
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


# ---- Who gets what ----


def test_a_stove_reaches_everything_around_it_and_the_place() -> None:
    can = reach(real())
    warmed = {kind for kind, signal in can.received if signal == "Signal_Heat"}
    assert warmed == {*CREATURES, *can.things, *can.places}


def test_what_goes_next_door_reaches_whoever_is_there_and_never_the_place() -> None:
    """So two places that are next to each other never wait on each other."""
    can = reach(real())
    through = [e for e in can.exposures if e.to == "Next"]
    assert through and {e.scene.kind("Self") for e in through} == {*CREATURES, *can.things}
    assert not any((place, "Signal_ColdAir") in can.received for place in can.places)


def test_a_brushed_pet_credits_the_brush_and_who_held_it() -> None:
    can = reach(real())
    brushed = [e.scene for e in can.exposures if (e.emitter, e.signal) == ("Action_BrushCoat", "Signal_GentleTouch")]
    assert brushed and {scene.kind("Tool") for scene in brushed} == {"ThingKind_Brush"}
    for scene in brushed:
        assert (creditor(scene, "Tool"), creditor(scene, "Partner")) == ("Tool", "Doer")
