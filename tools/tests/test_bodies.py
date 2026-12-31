"""The body itself and its face: inherited like any part, never lost, and never more than looks. And colors that go round."""

from __future__ import annotations

import random
from collections.abc import Callable

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import reach
from morrow_ontology.inheritance import is_core, most, rooms
from morrow_ontology.kinship import differences
from morrow_ontology.model import LIFE, Entry, Reader, load, parse_json
from morrow_ontology.stories import read_all


def core(change: Callable[[dict], object]) -> Callable[[Copy], object]:
    """Changes the sprout that is the body itself, in founders."""
    return lambda life: life.found(lambda blocks: change(blocks["Core"]["foundsSprouts"][0]))


def face(change: Callable[[list[dict]], object]) -> Callable[[Copy], object]:
    """Changes what founders have on their face."""
    return lambda life: life.found(lambda blocks: change(blocks["Face"]["foundsSprouts"]))


def told(change: Callable[[dict], object], who: str = "Moth") -> Callable[[Copy], object]:
    return lambda life: life.retell("faces", lambda everyone: change(everyone[who]))


def another_body(blocks: dict[str, dict]) -> None:
    blocks["Face"]["foundsSprouts"].append({**blocks["Core"]["foundsSprouts"][0], "address": "second-body"})


def itself(who: dict) -> dict:
    return next(part for part in who["bodyParts"] if part["address"] == "body")


SETTLED = {"block": "life:Block_Core", "address": "body", "onSide": "Middle"}

BROKEN: dict[str, Case] = {
    "a body that is there twice": Case(
        core(lambda body: body.update(mirrored=True)),
        "Only the body itself is attached to nothing. It has none of the four, and isn't mirrored",
    ),
    "a body that sits somewhere on itself": Case(
        core(lambda body: body.update(along=0.5)), "foundsSprouts[0]: A sprout or part is attached to one thing"
    ),
    "an eye that sits nowhere": Case(
        face(lambda sprouts: sprouts[0].pop("along")), "foundsSprouts[0]: A sprout or part is attached to one thing"
    ),
    "a region that is nowhere on its core": Case(
        lambda c: c.edit("samples/bodies.jsonld", '"region": "life:Region_Belly", "along": 0.5,', '"region": "life:Region_Belly",'),
        "Core_Morrow.coreRegions[1].along",
    ),
    "founders with two bodies": Case(
        lambda c: c.found(another_body), "foundsSprouts[4] is the body itself, but Species_Morrow.foundsWith[5].foundsSprouts[0] is already"
    ),
    "an eye on no region of the body": Case(
        lambda c: c.found(
            lambda blocks: blocks["Core"]["foundsSprouts"].append(
                {**{k: v for k, v in blocks["Face"]["foundsSprouts"][0].items() if k != "onRegion"}, "onSprout": "body"}
            )
        ),
        "is attached to body, but that is the body itself: parts grow on its regions",
    ),
    "a body that makes up its mind": Case(
        core(lambda body: body["foundsLevels"].append({"quality": "life:Direction_Cover", "founderMean": 1, "founderSpread": 0})),
        "is the body itself, which goes no way, but it leans to Direction_Cover",
    ),
    "a body without a core": Case(
        lambda c: c.set("Species_Morrow", core=None), "is the body itself, but Species_Morrow has no core for it to shape"
    ),
    "gliding by color": Case(
        lambda c: c.set("Reading_Counterweight", reckonedFrom={"gathers": "Sum", "multiplies": "life:Channel_Hue"}),
        "Reading_Counterweight reckons with Channel_Hue, but that is a place on a circle",
    ),
    "sharing out a color": Case(
        lambda c: c.set(
            "Allocation_Skin", uses=[{"channel": "life:Channel_Hue", "takes": 0.5}, {"channel": "life:Channel_Down", "takes": 0.4}]
        ),
        "Allocation_Skin.uses[0] reckons with Channel_Hue",
    ),
    "a circle nobody measures": Case(
        lambda c: c.edit("schema", 'life:goesRound "Hue"', 'life:goesRound "Shine"'), "Primitive says Shine goesRound, but doesn't have it"
    ),
    "a mood that only eyes show": Case(
        lambda c: c.remove("Expression_Tired"), "State_Tiredness could be there and not show on Species_Morrow", "check_everything_shows"
    ),
    "a warning that only a mouth shows": Case(
        lambda c: c.set("Expression_Sneezing", region="life:Region_Muzzle"),
        "WarningSign_Sneezing could be there and not show on Species_Morrow",
    ),
    # A saved body
    "a pet with two bodies": Case(
        told(lambda moth: moth["bodyParts"].append({**itself(moth), "block": "life:Block_Face", "address": "other"})),
        "Moth.bodyParts[2] is the body itself, but Moth.bodyParts[0] is already",
    ),
    "a genome with two bodies": Case(
        told(
            lambda moth: moth["firstSet"]["blocks"][1]["sprouts"].append(
                {**moth["firstSet"]["blocks"][0]["sprouts"][0], "address": "other"}
            )
        ),
        "is the body itself, but Moth.firstSet.blocks[0].sprouts[0] is already",
    ),
    "a body that has gone some way": Case(
        told(lambda moth: moth.update(committedDirections={**SETTLED, "direction": "life:Direction_Stretch"})),
        "Moth.bodyParts[0] is the body itself, which goes no way, but something speaks for one",
    ),
    "a body on one side of itself": Case(
        told(lambda moth: itself(moth).update(onSide="Original")), "Moth.bodyParts[0] is Original, but the other of the two isn't there"
    ),
    "a horn on the body and on no region": Case(
        told(
            lambda moth: moth["bodyParts"].append(
                {
                    "block": "life:Block_Core",
                    "address": "horn",
                    "onSide": "Middle",
                    "onSprout": "body",
                    "along": 0,
                    "around": 0,
                    "leaning": 0,
                    "turned": 0,
                }
            )
        ),
        "Moth.bodyParts[2] is attached to body, but that is the body itself: parts grow on its regions",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def without(*blocks: str) -> Callable[[Copy], object]:
    """Founders carry nothing of these blocks, and no story tells of them either."""

    def change(life: Copy) -> None:
        _, document = life._file_with("Species_Morrow")
        species = next(node for node in document["@graph"] if node["@id"] == "life:Species_Morrow")
        left = [block for block in species["foundsWith"] if block["block"] not in {f"life:Block_{name}" for name in blocks}]
        life.set("Species_Morrow", foundsWith=left)
        life.remove(*(f"Block_{name}" for name in blocks))
        for file in ("faces", "well-fed", "no-ears"):
            (life.root / "ontology/samples/stories" / f"{file}.jsonld").unlink()

    return change


HONEST = {
    "a kind whose body is as whoever draws it has it": without("Core"),
    "founders that lie flat on the ground": core(lambda body: body.update(leaning=1)),
    "founders with one eye": face(lambda sprouts: sprouts.pop(0)),
    "founders with eyes all over their back": lambda c: c.found(
        lambda blocks: blocks["Back"]["foundsSprouts"][0]["foundsLevels"].append(
            {"quality": "life:Channel_Seeing", "founderMean": 0.8, "founderSpread": 0.2}
        )
    ),
    "a look for one part of the circle": lambda c: c.set(
        "Expression_TiredEyes", where=[{"channel": "life:Channel_Hue", "atLeast": 0.2, "below": 0.4}]
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


# ---- The body itself is looks, and nothing else ----


def test_the_body_itself_is_no_part_that_anything_counts() -> None:
    """It takes no room from the parts, leaves the wing where it was, and no reading is the higher for it."""
    o = real()
    assert "Block_Core" not in rooms(o) and rooms(o)["Block_Face"].sprouts == 4
    assert most(o, o.entry("Reading_BroadestSurface"), 2) < 0.78 * 4 <= most(o, o.entry("Reading_BroadestSurface"), 3)
    for name in ("BodyMeasure", "AllocationDefinition"):
        assert "body itself" in o.comment(LIFE[name]), name


def test_food_shapes_the_body_itself_as_it_does_any_part() -> None:
    """Nothing pushes the core but what pushes every part. What is only for some region passes it by, because it is on none."""
    o = real()
    acting = [i for i in o.all("InfluenceDefinition") if i.name in reach(o).acting and not i["where"]]
    pushed = {i["effect"] for i in acting}
    shaped = [level["quality"] for sprout in core_sprouts(o.entry("Species_Morrow")) for level in sprout["foundsLevels"]]
    assert set(shaped) <= pushed


def core_sprouts(species: Entry) -> list[Entry]:
    return [sprout for block in species["foundsWith"] for sprout in block["foundsSprouts"] if is_core(sprout)]


def test_no_action_asks_for_a_face() -> None:
    """Whoever has neither eyes nor mouth can be fed, held and healed like anybody: nothing a caretaker does looks at a part."""
    o = real()
    for action in (a for a in o.all("ActionDefinition") if a["performedBy"] == "Caretaker"):
        read = {part["quantity"] for part in action.walk() if part.get("quantity")}
        assert not [name for name in read if o.is_kind_of(name, "ReadingDefinition")], action.name


# ---- What two homes can never agree on ----

TERMS = {"offspring": "Siblings", "notWithin": 3, "additionsPerPassing": 1, "deepestBranching": 4, "mostOccurrences": 12}


def block(*sprouts: dict) -> Entry:
    levels = [{"quality": "life:Channel_Length", "level": 0.5}]
    text = str({"block": "life:Block_Core", "sprouts": [{"leaning": 0, "turned": 0, "inheritedLevels": levels, **one} for one in sprouts]})
    o = real()
    reader = Reader(o, "genome.jsonld")
    read = reader.read_object(o.classes["Block"], parse_json(text.replace("'", '"')), LIFE.Some_Block, "block")
    assert reader.problems == []
    return read


def test_the_body_itself_is_never_lost_and_never_doubled() -> None:
    before = block({"address": "body"})
    assert list(differences(block({"address": "body", "leaning": 0.9}), before, TERMS)) == []
    empty = parse_json('{"block": "life:Block_Core"}')
    lost = Reader(real(), "genome.jsonld").read_object(real().classes["Block"], empty, LIFE.Some_Block, "block")
    assert "body is the body itself, and that is never lost" in list(differences(lost, before, TERMS))
    twice = block({"address": "body"}, {"address": "x", "copiedFrom": "body"})
    assert "x is made from the body itself, and there is only ever one of that" in list(differences(twice, before, TERMS))


# ---- Colors go round, as docs/SIMULATION.md has it ----


def on_the_circle(place: float) -> float:
    return place % 1.0


def shorter_way(one: float, other: float) -> float:
    """How far it is from one place to the other, by the shorter way: below 0 when that goes back past the beginning."""
    return (other - one + 0.5) % 1.0 - 0.5


def between(one: float, other: float) -> float:
    return on_the_circle(one + shorter_way(one, other) / 2)


def apart(one: float, other: float) -> float:
    return abs(shorter_way(one, other))


def test_the_end_of_the_circle_meets_its_beginning() -> None:
    assert abs(on_the_circle(0.95 + 0.1) - 0.05) < 1e-9 and abs(on_the_circle(0.05 - 0.1) - 0.95) < 1e-9
    assert apart(between(0.9, 0.1), 0) < 1e-9, "two that are close across the end have a child between them and not opposite"
    assert apart(0.97, 0.03) < apart(0.97, 0.8)


def test_no_color_is_an_end_that_families_pile_up_at() -> None:
    """Kept in range like a level, colors that drift would come to a stop at both ends. On a circle every color is as likely as any."""
    chance = random.Random(4)
    round_ones, kept_in = [0.5] * 4000, [0.5] * 4000
    for _ in range(60):
        round_ones = [on_the_circle(hue + chance.uniform(-0.3, 0.3)) for hue in round_ones]
        kept_in = [min(1.0, max(0.0, hue + chance.uniform(-0.3, 0.3))) for hue in kept_in]
    ends = [sum(hue in (0.0, 1.0) for hue in hues) for hues in (round_ones, kept_in)]
    assert ends[0] == 0 and ends[1] > 400
    tenths = [sum(int(hue * 10) == tenth for hue in round_ones) for tenth in range(10)]
    assert max(tenths) < 1.5 * min(tenths)


def test_a_color_settles_by_the_shorter_way() -> None:
    hue, rest = 0.95, 0.1
    seen = []
    for _ in range(40):
        hue = on_the_circle(hue + 0.2 * shorter_way(hue, rest))
        seen.append(hue)
    assert apart(hue, rest) < 0.01 and not any(0.2 < one < 0.9 for one in seen)


# ---- Any number of eyes ----


def test_a_family_can_come_to_seven_eyes_or_to_none() -> None:
    story = next(story for story in read_all(real())[0] if story.name == "Story_Faces")

    def eyes(name: str) -> int:
        parts = story.cast[name].has("bodyParts")
        return sum(one["channel"] == "Channel_Seeing" and one["level"] > 0.5 for part in parts for one in part["measures"])

    assert (eyes("Nix"), eyes("Moth")) == (7, 0)


def test_nothing_says_what_a_body_is_like_to_look_at() -> None:
    """Whether it is cute or frightening is for whoever looks, so no name of anything says so."""
    o = load(real().root)
    names = " ".join([*o.entries, *o.classes, *(f for c in o.classes.values() for f in c.fields)]).lower()
    assert not [word for word in ("cute", "scary", "ugly", "monster", "creepy", "pretty") if word in names]
