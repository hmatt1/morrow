"""What reaches what is around it, the ways between places, and tools: what the build refuses, and what it must accept."""

from __future__ import annotations

import json
import math
from collections.abc import Callable

import pytest
from conftest import ROOT, Case, Copy, real
from living import DAY, HOUR, MINUTE, Room
from morrow_ontology.causality import CREATURES, creditor, reach
from morrow_ontology.model import Entry
from morrow_ontology.stories import read_all

GARDEN = "PlaceKind_Garden"
JANUARY = 2592000  # when both stories begin


def told_as(file: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def gives(signal: str, to: str, *scaled_by: str, **fields: object) -> dict:
    factors = {"scaledBy": [{"quantity": f"life:{name}"} for name in scaled_by]} if scaled_by else {}
    return {"signal": f"life:{signal}", "level": 0.5, "to": to, **factors, **fields}


def only_doors(life: Copy) -> None:
    """There are no paths, so homes in the wild have none that they open with."""
    for home in ("Wilds", "Heights", "Burrow"):
        life.set(f"HomeKind_{home}", opensPassages=None)
    life.remove("PassageKind_Path", "PassageKind_Burrow")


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
        lambda c: (only_doors(c), c.remove("PassageKind_Door", "Action_OpenDoor", "Action_ShutDoor")),
        "PlaceKind_Garden.emits[2] is never given off: there is no kind of passage from one place to the next",
    ),
    "a door that is no kind of passage": Case(
        lambda c: (only_doors(c), c.remove("PassageKind_Door")), "Action_ShutDoor can never be done: there is no kind of passage"
    ),
    "doors nobody ever opens": Case(
        lambda c: (only_doors(c), c.remove("Action_OpenDoor")),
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


# ---- The wild home ----


def wild_places() -> list[Entry]:
    return [real().entry(name) for name in real().entry("HomeKind_Wilds")["opensWith"]]


def test_the_first_home_is_wild_country_with_all_it_takes() -> None:
    """A den that shelters, water, something that grows food, and all of it can be got to from anywhere."""
    o = real()
    affords = {name for place in wild_places() for name in place["offersAffordance"]}
    assert {"Affordance_Sheltering", "Affordance_Shallow"} <= affords
    starts = {start["state"] for place in wild_places() for start in place["startsWith"]}
    assert {"State_Fruiting", "State_Flowers", "State_Water"} <= starts
    assert 4 <= len(wild_places()) <= 5 and len(o.entry("HomeKind_Wilds")["opensPassages"]) >= len(wild_places()) - 1
    wild = [s for s in read_all(o)[0] if any(i.kind == "HomeKind_Wilds" for i in s.cast.values())]
    indoors = [s for s in read_all(o)[0] if any(i.kind == "HomeKind_Cottage" for i in s.cast.values())]
    assert len(wild) > 20 and len(indoors) >= 2, "most stories are told there, and some in a cottage"


def test_each_direction_has_the_homes_the_page_and_its_own_words_say() -> None:
    page = (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8")
    rows = [[cell.strip(" `") for cell in line.split("|")[1:-1]] for line in page.splitlines() if line.startswith("  | ")]
    told = {row[0]: row[1:] for row in rows if row[0] in ("the samples", "hard-limit", "crowding", "climates", "plain")}
    assert len(told) == 5
    for name, (most, crowd, elsewhere) in told.items():
        direction = None if name == "the samples" else name
        o = real(direction)
        homes = {home.name.removeprefix("HomeKind_").lower(): home for home in o.all("HomeKindDefinition")}
        limits = {test["atMost"] for home in homes.values() for test in o.entry(home["policy"])["admitWhen"]}
        assert limits == ({int(most)} if most != "any" else set()), name
        assert ("Influence_CrowdingOnStress" in o.entries) == crowd.startswith("yes"), name
        others = set() if elsewhere == "none" else set(elsewhere.split(", "))
        assert set(homes) == {"wilds", "cottage"} | others and homes["wilds"]["mostInWorld"] == 1 and homes["cottage"]["mostInWorld"] == 2
        says = json.loads((ROOT / f"ontology/samples/directions/{direction}/direction.json").read_text())["summary"] if direction else ""
        assert not direction or (
            "wilds" in says and "two cottages" in says and all((one in says) == (one in others) for one in ("burrow", "heights"))
        )


def test_the_den_keeps_the_winter_out() -> None:
    cold = {}
    for place in wild_places():
        room = Room(real(), now=0.0, place=place.name, new_year=14)
        cold[place.name] = max((felt.level for felt in room.weather() if felt.signal == "Signal_ColdAir"), default=0.0)
    assert cold["PlaceKind_Den"] < 0.1 < cold["PlaceKind_Thicket"] < cold["PlaceKind_Clearing"]


def comes(name: str, place: str, day: float, hour: float) -> bool:
    """Whether a happening could begin somewhere, by its tests, the time of year and that of day."""
    o = real()
    room = Room(o, now=0.0, new_year=day + hour / 24)
    levels = {start["state"]: start["level"] for start in o.entry(place)["startsWith"]} | room.cycles()
    return all(
        test["quantity"] in levels
        and (test["atLeast"] is None or levels[test["quantity"]] >= test["atLeast"])
        and (test["below"] is None or levels[test["quantity"]] < test["below"])
        for test in o.entry(name)["onlyWhen"]
    )


def test_small_life_comes_and_goes_where_it_belongs_and_by_the_season() -> None:
    """Berries fall in the thicket in late summer, butterflies come to flowers on bright days, and fish to the water all year."""
    january, may, september = 14, 135, 250
    where = [place.name for place in wild_places()]

    def found(name: str, day: float, hour: float = 12) -> list[str]:
        return [place for place in where if comes(name, place, day, hour)]

    assert found("Happening_BerriesFall", september) == ["PlaceKind_Thicket"]
    assert not found("Happening_BerriesFall", january) and not found("Happening_BerriesFall", may)
    assert found("Happening_ButterfliesCome", may) == ["PlaceKind_Clearing"]
    assert not found("Happening_ButterfliesCome", january) and not found("Happening_ButterfliesCome", may, hour=1)
    assert found("Happening_MinnowsCome", january) == found("Happening_MinnowsCome", may) == ["PlaceKind_StreamBank"]


@pytest.mark.parametrize("kind", ["ThingKind_Butterfly", "ThingKind_Minnow"])
def test_what_is_quick_is_gone_within_hours_and_at_once_when_chased(kind: str) -> None:
    """So there are never many, and none of it is saved for long. It is a thing that goes, and no creature and no group."""
    o = real()
    (gone,) = o.entry(kind)["goneWhen"]
    state = o.entry(gone["quantity"])
    alone = (
        -math.log2((state["restingLevel"] - gone["atLeast"]) / (state["restingLevel"] - state["startingLevel"])) * state["halfLifeHours"]
    )
    assert 0.2 < alone < 3
    push = o.entry("Influence_StartleOnRestlessness")
    assert gone["atLeast"] / push["strength"] * o.entry(push["strengthPer"])["lastsSeconds"] <= o.entry("Action_ChaseOff")["longestSeconds"]
    assert not o.in_module(kind) and o.entry("Action_ChaseOff").name in reach(o).done


def test_nobody_can_live_on_what_falls_from_the_bushes() -> None:
    """At the height of the season somebody who isn't fed falls ill a little later, and no more than that."""
    o, onset = real(), {}
    happening, kind = o.entry("Happening_BerriesFall"), o.entry("ThingKind_Berries")
    a_day = 24 * happening["chancePerHour"] * happening["makes"][0]["howMany"]
    start = next(one["level"] for one in kind["startsWith"] if one["state"] == "State_Intact")
    bites = (start - 0.05) / abs(o.entry("Influence_BeingEatenOnIntact")["strength"]) * MINUTE
    for berries in (False, True):
        room = Room(o)
        pip = room.add("Pip")
        pip.levels["State_Energy"] = 0.95
        while not pip.fell_ill and room.now < 10 * DAY:
            room.rest(room.now + DAY / a_day)
            if berries:
                room.do("Eat", "Pip", bites, thing="berries")
        onset[berries] = pip.fell_ill[0][1]
    assert onset[False] < onset[True] < 2 * onset[False]


def test_a_pet_that_goes_in_when_it_is_cold_gets_through_the_winter() -> None:
    """In the clearing in the middle of January, as a baby with a thin coat. What draws it to its den is there from the beginning."""
    o = real()
    seeks = o.entry("Action_SeekShelter")
    room = Room(o, now=7 * HOUR, place="PlaceKind_Clearing", new_year=14)
    pip, inside = room.add("Pip", 0), 0
    pip.levels["Trait_CoatThickness"] = 0.0
    for hour in range(24 * 6):
        cold = pip.passes(seeks["onlyWhen"])
        inside += cold
        room.place = "PlaceKind_Den" if cold else "PlaceKind_Clearing"
        if hour % 12 == 1:
            room.do("SpoonFeed", "Owner", 2 * MINUTE, other="Pip")
        room.rest(room.now + HOUR)
    assert 10 < inside < 24 * 6 and "Illness_Hypothermia" not in dict(pip.fell_ill)
    left_out = Room(o, now=7 * HOUR, place="PlaceKind_Clearing", new_year=14)
    wren = left_out.add("Wren", 0)
    wren.levels["Trait_CoatThickness"] = 0.0
    left_out.rest(left_out.now + DAY)
    assert "Illness_Hypothermia" in dict(wren.fell_ill), "and whoever couldn't get in would be in danger"
