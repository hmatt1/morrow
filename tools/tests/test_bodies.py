"""The body itself and its face: inherited like any part, never lost, and never more than looks. And colors that go round."""

from __future__ import annotations

import math
import random
import re
from collections.abc import Callable

import pytest
from breeding import Breeder
from conftest import ROOT, Case, Copy, real
from morrow_ontology.causality import reach
from morrow_ontology.inheritance import founding, halfway, is_core, most, rooms, root, shorter_way
from morrow_ontology.kinship import differences
from morrow_ontology.model import LIFE, Entry, Reader, load, parse_json
from morrow_ontology.stories import genomes, read_all
from morrow_ontology.structure import must_show, needs_no_part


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


SETS = ("firstSet", "secondSet")
SETTLED = {"block": "life:Block_Core", "address": "body", "onSide": "Middle"}


def sprouts_of(who: dict, block: str, which: str = "firstSet") -> list[dict]:
    return next(one["sprouts"] for one in who[which]["blocks"] if one["block"] == f"life:Block_{block}")


def built_otherwise(life: Copy) -> None:
    """A second kind, whose body is another inherited thing than that of the first."""
    level = {"quality": "life:Channel_Length", "founderMean": 0.5, "founderSpread": 0.5}
    life.add("Block_Trunk", "BlockDefinition", scaffoldExpression="Blended")
    life.add(
        "Species_Newt",
        "SpeciesDefinition",
        core="life:Core_Morrow",
        temper="life:Temper_Morrow",
        bodyLimits={"mostParts": 4, "deepestBranching": 2, "mostOccurrences": 4, "additionsPerPassing": 1},
        foundsWith=[
            {"block": "life:Block_Trunk", "foundsSprouts": [{"address": "body", "leaning": 0, "turned": 0, "foundsLevels": [level]}]}
        ],
    )


def fed(where: list[dict] | None) -> Callable[[Copy], object]:
    return lambda life: life.set("Influence_EnergyOnWidth", where=where)


BROKEN: dict[str, Case] = {
    "a body that is there twice": Case(
        core(lambda body: body.update(mirrored=True)),
        "Only the body itself is attached to nothing. It has none of the four, and isn't mirrored",
    ),
    "a body that lies on its back": Case(
        core(lambda body: body.update(rolled=0.5)),
        "Only the body itself is attached to nothing. It has none of the four, and isn't mirrored or rolled",
    ),
    "a way to go that starts somewhere": Case(
        lambda c: c.found(lambda blocks: blocks["Back"]["foundsSprouts"][0]["foundsLevels"][8].update(startingLevel=0.5)),
        "Only a measure starts somewhere, so a startingLevel goes with the level of a channel",
    ),
    "a body that is clear as glass": Case(
        core(lambda body: body["foundsLevels"].append({"quality": "life:Channel_Clearness", "founderMean": 0, "founderSpread": 0.1})),
        "foundsSprouts[0] is the body itself and has Channel_Clearness, so it could be clear as glass (rule: Game 1)",
        "check_body_can_be_seen",
    ),
    "a body from elsewhere that is clear as glass": Case(
        told(lambda moth: sprouts_of(moth, "Core")[0]["inheritedLevels"].append({"quality": "life:Channel_Clearness", "level": 0.9})),
        "is the body itself and has Channel_Clearness, so it could be clear as glass",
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
    "climbing by the color of its marks": Case(
        lambda c: c.set("Reading_Counterweight", reckonedFrom={"gathers": "Sum", "multiplies": "life:Channel_MarkHue"}),
        "Reading_Counterweight reckons with Channel_MarkHue, but that is a place on a circle",
    ),
    "a circle nobody measures": Case(
        lambda c: c.edit("schema", 'life:goesRound "Hue"', 'life:goesRound "Shine"'), "Primitive says Shine goesRound, but doesn't have it"
    ),
    "a mood that only eyes show": Case(
        lambda c: c.remove("Expression_Tired"), "State_Tiredness could be there and not show on Species_Morrow", "check_everything_shows"
    ),
    "a warning that only a mouth shows": Case(
        lambda c: c.set("Expression_Sneezing", region="life:Region_Muzzle"),
        "WarningSign_Sneezing could be there and not show on Species_Morrow: give it an expression of the whole creature",
    ),
    # Taking after both parents
    "eyes halfway between those of two parents": Case(
        lambda c: c.set("Block_Face", scaffoldExpression="Blended"),
        "is in Block_Face, which is Blended, but only the body itself can grow from both its parents' variants",
    ),
    "two kinds whose bodies are inherited apart": Case(
        built_otherwise, "any two can have young together, so all species have it in one place"
    ),
    "a pet whose eyes grew from both its sets": Case(
        told(lambda nix: nix["scaffolds"][1].update(grownFrom="Both"), "Nix"),
        "grows from both variants of Block_Face, but only the body itself ever does",
    ),
    "a pet that leans like one parent alone": Case(
        told(lambda moth: sprouts_of(moth, "Core", "secondSet")[0].update(leaning=0.1)),
        "Moth.bodyParts[0].leaning is 0.9, but halfway between its two sets is 0.5",
    ),
    "a pet that lies flat though both its sets stand upright": Case(
        told(lambda moth: ([sprouts_of(moth, "Core", which)[0].update(leaning=0) for which in SETS], itself(moth).update(leaning=1))),
        "Moth.bodyParts[0].leaning is 1, but halfway between its two sets is 0",
    ),
    "a body from two sets of which one has none": Case(
        told(lambda moth: moth["secondSet"]["blocks"].pop(0)), "grows from both variants of Block_Core, but only one of its sets has body"
    ),
    "food for the body itself on its back": Case(
        fed([{"bodyItself": True}, {"growsFrom": "life:Region_Back"}]),
        "Influence_EnergyOnWidth can never push anything: the body itself is on no region",
    ),
    "gliding with the body itself": Case(
        lambda c: c.set(
            "Reading_Counterweight", reckonedFrom={"gathers": "Sum", "multiplies": "life:Channel_Length", "where": [{"bodyItself": True}]}
        ),
        "Reading_Counterweight is always 0",
    ),
    # Copies
    "a copy that has nowhere to sit": Case(
        lambda c: c.set("Mutation_SproutCopy", mutationSize=None),
        "a copied sprout sits some way from its original, so those need mutationSize",
    ),
    "a copy that sits in its original": Case(
        lambda c: c.set("Mutation_SproutCopy", mutationSize=0),
        "a copied sprout sits some way from its original, so those need mutationSize",
    ),
    "a gene beside a gene": Case(lambda c: c.set("Mutation_GeneCopy", mutationSize=0.1), "Nothing else has any."),
    "two eyes in one": Case(
        told(lambda nix: sprouts_of(nix, "Face")[1].update(along=0.5, around=0.12), "Nix"),
        "sits exactly where eye does, but a copy sits beside",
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
        for file in ("faces", "well-fed", "no-ears", "rain"):
            (life.root / "ontology/samples/stories" / f"{file}.jsonld").unlink()

    return change


HONEST = {
    "a pet that is turned all the way round": told(
        lambda moth: ([sprouts_of(moth, "Core", which)[0].update(turned=0) for which in SETS], itself(moth).update(turned=0.9999999999))
    ),
    "a kind whose body is as whoever draws it has it": lambda c: (
        without("Core")(c),
        c.drop_lines(),
        fed(None)(c),
        c.remove("Influence_NoveltyOnHead", "Influence_DaylightOnNeck", "Channel_Head", "Channel_Neck"),
    ),
    "a kind without legs": lambda c: (
        without("Legs")(c),
        c.drop_lines(),
        c.set("Species_Morrow", travelScaledBy=None),
        *(
            c.set(f"Action_{name}", effortScaledBy=[{"quantity": "life:Reading_Counterweight", "inverted": True}])
            for name in ("Climb", "Scramble")
        ),
        c.remove("Reading_Stride", "Reading_Footholds"),
    ),
    "founders with horns that curve forward": lambda c: c.found(lambda blocks: blocks["Crown"]["foundsSprouts"][1].update(rolled=0.5)),
    "founders that lie flat on the ground": core(lambda body: body.update(leaning=1)),
    "founders with one eye": face(
        lambda sprouts: sprouts.append({**sprouts.pop(0), "address": "one-eye", "mirrored": False, "along": 0.95, "around": 0})
    ),
    "founders with eyes all over their back": lambda c: c.found(
        lambda blocks: blocks["Back"]["foundsSprouts"][0]["foundsLevels"].append(
            {"quality": "life:Channel_Seeing", "founderMean": 0.8, "founderSpread": 0.2}
        )
    ),
    "a kind whose body is that of one parent or the other": lambda c: (
        c.set("Block_Core", scaffoldExpression="Fuller"),
        c.retell("faces", lambda told: [told[name]["scaffolds"][0].update(grownFrom="First") for name in ("Nix", "Moth")]),
    ),
    "food that broadens every part but the body itself": fed([{"bodyItself": False}]),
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
    assert "Block_Core" not in rooms(o) and rooms(o)["Block_Face"].sprouts == 5
    assert most(o, o.entry("Reading_BroadestSurface"), 2) < 0.78 * 4 <= most(o, o.entry("Reading_BroadestSurface"), 3)
    for name in ("BodyMeasure", "AllocationDefinition"):
        assert "body itself" in o.comment(LIFE[name]), name


def test_life_shapes_every_measure_of_the_body_itself() -> None:
    """What is only for some region passes it by, because it is on none. What is for it alone passes by every part."""
    o = real()
    acting = [i for i in o.all("InfluenceDefinition") if i.name in reach(o).acting and not any(t.get("growsFrom") for t in i["where"])]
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


# ---- A copy sits beside its original ----


def test_a_copy_never_sits_where_its_original_does_not_even_at_an_end() -> None:
    """Section 7: along what it is on it goes the other way when it would pass an end, and around that it may go past the beginning."""
    chance, breeder = random.Random(8), Breeder(real(), 8)
    for size in (0.02, 0.08, 0.6, 1.0):
        for along in (0.0, 1.0, *(chance.random() for _ in range(200))):
            around = chance.random()
            there = breeder.beside({"along": along, "around": around}, size)
            assert 0 <= there["along"] <= 1 and there["along"] != along and 0 <= there["around"] < 1
            if size < 0.5:
                assert size / 2 - 1e-9 <= apart(there["around"], around) <= size + 1e-9
            if along in (0.0, 1.0):
                assert size / 2 <= abs(there["along"] - along) <= size, "further out at the root, and further in at the tip"


def test_copies_in_stories_sit_beside_their_originals_both_ways() -> None:
    copies = 0
    for story in read_all(real())[0]:
        for block in genomes(story):
            others = {sprout["address"]: sprout for sprout in block["sprouts"]}
            for sprout in (one for one in others.values() if "Mutation_SproutCopy/" in one["address"].rsplit("/origin/", 1)[-1]):
                source = others[sprout["copiedFrom"]]
                assert sprout["along"] != source["along"] and sprout["around"] != source["around"], sprout.label
                copies += 1
    assert copies >= 4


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


# ---- A child takes after both its parents ----


def test_the_body_itself_takes_after_both_parents_measure_by_measure() -> None:
    """Of two that are as unlike as can be, a child is neither the one nor the other. Its color lies on the shorter way between theirs."""
    o = real()
    assert [block["block"] for block in o.entry("Species_Morrow")["foundsWith"] if any(map(is_core, block["foundsSprouts"]))] == [
        "Block_Core"
    ]
    assert o.entry("Block_Core")["scaffoldExpression"] == "Blended"
    tall = {"leaning": 0.2, "turned": 0.9, "Channel_Length": 0.9, "Channel_Width": 0.1, "Channel_Hue": 0.95}
    broad = {"leaning": 0.6, "turned": 0.1, "Channel_Length": 0.3, "Channel_Width": 0.7, "Channel_Hue": 0.15}
    child = halfway(o, itself_with(tall), itself_with(broad))
    assert child == halfway(o, itself_with(broad), itself_with(tall)), "whichever of the two is named first"
    assert {name: child[name] for name in ("leaning", "Channel_Length", "Channel_Width")} == pytest.approx(
        {"leaning": 0.4, "Channel_Length": 0.6, "Channel_Width": 0.4}
    )
    assert apart(child["Channel_Hue"], 0.05) < 1e-9 and apart(child["turned"], 0) < 1e-9
    for name in ("Channel_Hue", "turned"):
        assert apart(child[name], between(tall[name], broad[name])) < 1e-9, "as the page has it"


def test_what_only_one_parent_says_of_the_body_goes_by_that_one() -> None:
    child = halfway(real(), itself_with({"Channel_Length": 0.4, "Channel_Bend": 0.8}), itself_with({"Channel_Length": 0.6}))
    assert child["Channel_Bend"] == 0.8 and child["Channel_Length"] == pytest.approx(0.5)


def itself_with(says: dict[str, float]) -> Entry:
    levels = [{"quality": f"life:{name}", "level": level} for name, level in says.items() if name.startswith("Channel")]
    turns = {name: says.get(name, 0) for name in ("leaning", "turned")}
    return block({"address": "body", "inheritedLevels": levels, **turns})["sprouts"][0]


# ---- What feeding does, and what is said to whoever looks ----


def grows(influence: Entry, sprout: Entry, others: dict[str, Entry]) -> bool:
    """Whether an influence is for the part that a founder's sprout gives, by where it is and by whether that is the body itself."""
    for test in influence["where"]:
        if test.get("bodyItself") is not None and test["bodyItself"] != is_core(sprout):
            return False
        if test.get("growsFrom") and (is_core(sprout) or root(sprout, others)["onRegion"] != test["growsFrom"]):
            return False
    return influence["effect"] in {level["quality"] for level in sprout["foundsLevels"]}


def test_being_fed_broadens_a_body_and_never_widens_its_eyes() -> None:
    o = real()
    by_food = [
        i for i in o.all("InfluenceDefinition") if i["cause"] in ("State_Energy", "Signal_Nourishment") and i.name in reach(o).acting
    ]
    widens = {
        sprout["address"] for sprout, others in founding(o) for i in by_food if i["effect"] == "Channel_Width" and grows(i, sprout, others)
    }
    assert widens == {"body"}


def test_how_large_and_how_downy_it_is_have_one_source_each() -> None:
    """Its size is a trait and scales all of it. What the body itself inherits says only how that is shaped, and its coat is a trait too."""
    o = real()
    shaped = {
        o.entry(level["quality"])["primitive"] for sprout in core_sprouts(o.entry("Species_Morrow")) for level in sprout["foundsLevels"]
    }
    assert "Cover" not in shaped and {"Length", "Width", "Bend", "Hue"} <= shaped


# What a body on this core can be without. Its face, its belly and its feet are for keeps, and so is a coat, however thin.
MAY_BE_MISSING = "arm beak claw ear eye eyelid fang fin fur horn leg mouth nose paw snout tail tongue tooth teeth trunk whisker wing"


@pytest.mark.parametrize("direction", [None, "calm", "plain", "climates"])
def test_a_player_never_reads_of_a_part_that_this_body_may_not_have(direction: str | None) -> None:
    o = real(direction)
    told = {
        f"{d.name}.{key}": d[key].lower()
        for d in o.all("Definition")
        for key in ("playerSees", "playerSeesLow", "playerSeesHigh", "playerHint")
        if d.get(key)
    }
    named = {(where, word) for where, says in told.items() for word in MAY_BE_MISSING.split() if re.search(rf"\b{word}(s|es)?\b", says)}
    assert told and named == set()


# ---- On any number of legs ----


def on_legs(names: set[str]) -> dict[str, set[str]]:
    """Which definitions name any of these, and in which of their fields."""
    return {
        d.name: {
            key
            for key, value in d.values.items()
            if names & set(re.findall(r"[A-Z]\w+_\w+", str(value) if isinstance(value, str) else said_in(value)))
        }
        for d in real().all("Definition")
        if d.name not in names and names & set(re.findall(r"[A-Z]\w+_\w+", said_in(d)))
    }


def said_in(value: object) -> str:
    """Every name in a value, however deep."""
    if isinstance(value, Entry):
        return " ".join(said_in(inner) for inner in value.values.values())
    return " ".join(map(said_in, value)) if isinstance(value, tuple) else str(value)


def test_no_number_of_legs_is_a_lack() -> None:
    """All that ever asks about legs makes a way shorter or climbing less work, and is full for whoever has none. So nobody with six, one or
    none can do less, is worse off, or is cared for in another way."""
    o = real()
    by_legs = {r.name for r in o.all("ReadingDefinition") if "Region_Underside" in said_in(r)}
    assert by_legs == {"Reading_Stride", "Reading_Footholds"}
    there = on_legs({"Region_Underside", "Block_Legs"})
    lines = {line.name: {"foundsWith"} for line in o.all("LineDefinition")}
    assert there == lines | {
        "Species_Morrow": {"foundsWith"},
        "Core_Morrow": {"coreRegions"},
        **{name: {"reckonedFrom"} for name in by_legs},
    }
    assert on_legs(by_legs) == {
        "Species_Morrow": {"travelScaledBy"},
        "Action_Climb": {"effortScaledBy"},
        "Action_Scramble": {"effortScaledBy"},
    }
    climbing = [factor for name in ("Climb", "Scramble") for factor in o.entry(f"Action_{name}")["effortScaledBy"]]
    asked = [*o.entry("Species_Morrow")["travelScaledBy"], *climbing]
    assert all(factor["inverted"] for factor in asked if factor["quantity"] in by_legs), "nothing of them is nothing off"


def test_everything_that_must_be_seen_is_seen_on_any_legs_and_on_none() -> None:
    """Limping too: that is on its feet, where nothing can grow, and on all of it."""
    o = real()
    core_of_all, looks = o.entry(o.entry("Species_Morrow")["core"]), o.all("ExpressionDefinition")
    takes = {place["region"]: place["takesParts"] for place in core_of_all["coreRegions"]}
    assert takes["Region_Underside"] and not takes["Region_Feet"] and not takes["Region_Belly"] and not takes["Region_Face"]
    shown = [(what, low) for what, low, _ in must_show(o)]
    assert {"WarningSign_Limping", "State_Wetness"} <= {what.name for what, _ in shown}
    for what, low in shown:
        assert any(needs_no_part(e, core_of_all, egg=False) for e in looks if (e["shows"], e["inverted"]) == (what.name, low)), what.name
    assert {e["region"] for e in looks if e["shows"] == "WarningSign_Limping"} == {None, "Region_Feet"}


def test_one_of_two_siblings_has_six_legs_and_one_has_none() -> None:
    """In the story of the rain, by the length from which a bump is a leg."""
    least = next(test["atLeast"] for test in real().entry("Reading_Footholds")["reckonedFrom"]["where"] if test.get("channel"))
    story = next(story for story in read_all(real())[0] if story.name == "Story_Rain")

    def legs(name: str) -> int:
        on_it = [part for part in story.cast[name].has("bodyParts") if part["onRegion"] == "Region_Underside"]
        return sum(one["channel"] == "Channel_Length" and one["level"] >= least for part in on_it for one in part["measures"])

    assert (legs("Teasel"), legs("Bryony")) == (6, 0)


def test_founders_stand_on_four_legs_however_they_are_fed() -> None:
    """The shortest leg is one without a bite to spare, and the longest nub isn't for all the food there is."""
    o, found = real(), {sprout["address"]: sprout for sprout, _ in founding(real())}
    length, food, window = (o.entry(name) for name in ("Channel_Length", "Influence_EnergyOnLength", "Window_PartGrowth"))
    halves = (window["closesAtDay"] - window["opensAtDay"]) * 24 / 2 / length["halfLifeHours"]
    way = 1 - 0.5**halves  # how far it gets while the window is open, which closes little by little
    fed = food["strength"] / 24 * length["halfLifeHours"] / math.log(2) * way
    least = next(test["atLeast"] for test in o.entry("Reading_Footholds")["reckonedFrom"]["where"] if test.get("channel"))

    def grown(address: str, side: int) -> float:
        level = next(one for one in found[address]["foundsLevels"] if one["quality"] == "Channel_Length")
        toward = max(0.0, level["founderMean"] + side * level["founderSpread"])
        return length["startingLevel"] + (toward - length["startingLevel"]) * way

    assert grown("nub", 1) + fed < least < min(grown("hind-leg", -1), grown("fore-leg", -1))


# ---- A newborn ----


def begins_at(sprout: Entry) -> dict[str, float]:
    """Where each measure of a founder's sprout starts: where that says, or else where its channel does."""
    levels = [one for one in sprout["foundsLevels"] if real().is_kind_of(one["quality"], "GrowthChannelDefinition")]
    return {
        one["quality"]: real().entry(one["quality"])["startingLevel"] if one["startingLevel"] is None else one["startingLevel"]
        for one in levels
    }


def test_a_newborn_is_mostly_head_with_large_eyes_and_no_legs_yet() -> None:
    founders = {s["address"]: s for block in real().entry("Species_Morrow")["foundsWith"] for s in block["foundsSprouts"]}
    starts = {address: begins_at(sprout) for address, sprout in founders.items()}
    means = {address: {one["quality"]: one["founderMean"] for one in sprout["foundsLevels"]} for address, sprout in founders.items()}
    assert starts["body"]["Channel_Head"] == 1 > 2 * means["body"]["Channel_Head"] and starts["body"]["Channel_Neck"] == 0
    assert starts["eye"]["Channel_Width"] > means["eye"]["Channel_Width"] > real().entry("Channel_Width")["startingLevel"]
    assert starts["eye"]["Channel_Pupil"] == 1 and starts["eye"]["Channel_Seeing"] > 0.5 > starts["spot"]["Channel_Seeing"] == 0
    assert all(starts["ear"][name] == real().entry(name)["startingLevel"] for name in starts["ear"]), "and all else begins as it did"
    least = next(test["atLeast"] for test in real().entry("Reading_Footholds")["reckonedFrom"]["where"] if test.get("channel"))
    assert all(starts[leg]["Channel_Length"] < least < means[leg]["Channel_Length"] for leg in ("hind-leg", "fore-leg"))


# ---- Marks ----


def test_marks_lie_on_a_line_and_their_color_on_a_circle() -> None:
    """A child of bands and patches has what lies between them, and one of two colors across the end of the circle has the one there."""
    banded, patched = {"Channel_Marking": 0.1, "Channel_MarkHue": 0.95}, {"Channel_Marking": 0.9, "Channel_MarkHue": 0.15}
    child = halfway(real(), itself_with(banded), itself_with(patched))
    assert child["Channel_Marking"] == pytest.approx(0.5) and apart(child["Channel_MarkHue"], 0.05) < 1e-9
    o = real()
    marked = [{one["quality"] for one in sprout["foundsLevels"]} for sprout, _ in founding(o) if is_core(sprout)]
    assert all({"Channel_Marking", "Channel_MarkHue"} <= has for has in marked), "a body says which marks are its own"


# ---- Which side of a part is up ----

type Vector = tuple[float, float, float]


def across(a: Vector, b: Vector) -> Vector:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def turn(one: Vector, toward: Vector, share: float) -> Vector:
    """`one`, turned toward another that is at a right angle to it, by a share of a full turn."""
    far = 2 * math.pi * share
    return tuple(a * math.cos(far) + b * math.sin(far) for a, b in zip(one, toward))


def turned(way: Vector, up: Vector, leaning: float, turned_by: float, rolled: float = 0.0) -> tuple[Vector, Vector]:
    """The way a part goes and its upper side, from those of what it is on, by the three turns of docs/SIMULATION.md, section 7."""
    up = turn(up, across(up, way), turned_by)
    way, up = turn(way, up, leaning / 2), turn(up, tuple(-a for a in way), leaning / 2)
    return way, turn(up, across(up, way), rolled)


AHEAD, UPWARD = (0.0, 0.0, 1.0), (0.0, 1.0, 0.0)  # of a body that stands on all fours


def on_its_region(address: str, **changed: float) -> tuple[Vector, Vector]:
    (sprout,) = (sprout for sprout, _ in founding(real()) if sprout["address"] == address)
    place = next(p for p in real().entry("Core_Morrow")["coreRegions"] if p["region"] == sprout["onRegion"])
    region = turned(AHEAD, UPWARD, place["leaning"], place["turned"])
    return turned(*region, sprout["leaning"], sprout["turned"], changed.get("rolled", sprout["rolled"]))


def test_rolling_says_which_side_is_up_and_changes_nothing_else() -> None:
    way, up = on_its_region("crest")
    for rolled in (0.0, 0.25, 0.5, 1.0):
        same, side = on_its_region("crest", rolled=rolled)
        assert same == pytest.approx(way), "it points where it did"
        assert sum(a * b for a, b in zip(side, up)) == pytest.approx(math.cos(2 * math.pi * rolled), abs=1e-9)
    upside_down = on_its_region("crest", rolled=0.5)[1]
    assert upside_down == pytest.approx(tuple(-a for a in up)), "so a horn that curved one way curves the other"
    sprout, _ = next(founding(real()))
    assert sprout["rolled"] == 0, "what leaves it out has its upper side as it always was"


def test_founders_legs_point_down_and_a_little_outward() -> None:
    for leg in ("hind-leg", "fore-leg"):
        way, _ = on_its_region(leg)
        assert way[1] < -0.9 and 0.1 < abs(way[0]) < 0.5 and abs(way[2]) < 1e-9
    assert on_its_region("nub")[0] == pytest.approx((0, -1, 0), abs=1e-9), "and what is in the middle straight down"


# ---- What a genome says nothing of ----


def test_the_page_says_how_a_body_looks_that_lacks_what_is_new() -> None:
    """For genomes that are older than it, and for families that never had it."""
    page = (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8")
    told = page.split("**What a genome says nothing of,**")[1].split("- **On which core.**")[0]
    assert all(
        f"`{word}`" in told for word in ("Marking", "MarkHue", "Head", "Neck", "Pupil", "White", "rolled", "startingLevel", "knownSince")
    )
    child = halfway(real(), itself_with({"Channel_Length": 0.4}), itself_with({"Channel_Length": 0.6}))
    assert set(child) == {"leaning", "turned", "Channel_Length"}, "and nothing is made up for it"
