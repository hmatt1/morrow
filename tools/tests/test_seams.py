"""The moments when something changes hands: time from a group to a creature and back, food from a bush to whoever eats it, a box with
somebody in it, an identity, and a save from one version of the game to another.

Two things are played through random sequences, in valley.py: that a life's time is always settled before it changes hands, and that food is
an event of one change. The rest are single seams, each held by the smallest thing that shows it.
"""

from __future__ import annotations

import json
import random
from collections.abc import Callable
from itertools import pairwise

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import creditor, reach
from morrow_ontology.model import load
from morrow_ontology.stories import outdated
from morrow_ontology.structure import print_of
from test_population import AGES, BEGINS, LIKENESS, THERE, VALLEY, asks, claims, hungry, told
from valley import RULES, Valley, draw, lived, whole

# ---- A valley, lived through ----


@pytest.mark.parametrize("pet", [True, False], ids=["with a pet", "without one, so that time can be skipped"])
def test_nothing_is_lost_or_there_twice_whatever_is_asked(pet: bool) -> None:
    """No second of a life, no life, no berry. Nobody known is dissolved, and no pet is moved, eaten or left nowhere."""
    turns: set[str] = set()
    for seed in range(120):
        for valley in lived(seed, pet=pet):
            valley.check()
        turns |= {turn for group in valley.groups for turn, *_ in group.told} | {str(life.died) for life in valley.all}
    # Or it would show nothing.
    assert turns >= {"Began", "Moved", "Parted", "Merged", "DiedOut", "eaten", "peril", "an ailment"}


@pytest.mark.parametrize("rule", sorted(RULES))
def test_no_rule_about_changing_hands_can_be_left_out(rule: str) -> None:
    """Without it some sequence loses something, or has it twice."""

    def goes_wrong(seed: int) -> bool:
        try:
            for valley in lived(seed, without=rule):
                valley.check()
        except AssertionError:
            return True
        return False

    assert any(goes_wrong(seed) for seed in range(60))


def test_nothing_depends_on_the_order_in_which_anything_is_stored() -> None:
    """Births, deaths, meals and turns are drawn for by name: a life without one by what its cohort is, and which of so many it is."""
    for seed in range(25):
        *_, plain = lived(seed)
        *_, turned = lived(seed, shuffled=True)
        assert plain.summary() == turned.summary()


@pytest.mark.parametrize("tick", [9, 10, 11])
def test_somebody_followed_around_a_change_lives_each_second_once(tick: int) -> None:
    """Astra B1: just before a boundary, on it and just after it, and let go again."""
    valley = Valley(1, pet=False)
    while valley.now < 25:
        valley.tick()
        if valley.now % 10 == 0:
            for group in valley.groups:
                valley.settle(group)
        if valley.now == tick:
            somebody = valley.follow(valley.groups[0], valley.groups[0].counted[0].sort())
        if valley.now == tick + 1:
            valley.let_go(somebody)
        if valley.now % 10 == 0:
            valley.change()
        valley.check()


def test_a_pet_in_two_boxes_held_by_a_wild_one_stays_where_it_is() -> None:
    """Astra B6, one way after another."""
    ways: list[Callable[[Valley], object]] = [
        lambda v: v.let_go(v.creatures[-1]),
        lambda v: v.walk(v.creatures[-1], "wood"),
        lambda v: v.die(v.creatures[-1], "an ailment"),
        lambda v: v.remove(v.boxes[0]),
        lambda v: v.remove(v.boxes[1]),
    ]
    for way in ways:
        valley = Valley(3)
        wild = valley.follow(valley.groups[0], valley.groups[0].counted[0].sort())
        inner, outer = valley.boxes
        valley.creatures[0].at, inner.at, outer.at = inner, outer, wild
        way(valley)
        valley.check()


# ---- Time that is crossed at once ----

DECIDES, STOPS = 14, 42  # the days on which a bud goes one way, and on which all growing ends


def grown(size: int, start: int, end: int, favored: bool, cut: bool = True) -> int:
    """What a measure comes to, from one day of a life to another, at a day's growth a day. It is settled where the bud goes its way."""
    moments = [start, *(day for day in (DECIDES, STOPS) if cut and start < day < end), end]
    for a, b in pairwise(moments):
        size += max(0, min(b, STOPS) - a) if a < DECIDES or favored else 0
    return size


def test_what_is_settled_for_life_is_so_from_its_day_on_however_much_time_is_crossed() -> None:
    """Astra S4: a year in one go, and the same year in any pieces, come to the same body."""
    chance = random.Random(4)
    for favored in (True, False):
        day_by_day = 0
        for day in range(365):
            day_by_day = grown(day_by_day, day, day + 1, favored)
        for _ in range(100):
            days = sorted({0, 365, *(chance.randrange(1, 365) for _ in range(chance.randrange(6)))})
            size = 0
            for a, b in pairwise(days):
                size = grown(size, a, b, favored)
            assert size == day_by_day == (STOPS if favored else DECIDES)
    assert grown(0, 0, 365, favored=False, cut=False) > DECIDES, "crossed without a cut it would go on growing after its day"


def test_part_of_a_whole_is_a_draw_and_means_the_same_however_time_is_cut() -> None:
    """Astra S12: one that wants a hundredth of something a day gets one in about a hundred days, by the day or by the month."""
    for days in (1, 7, 30):
        times = 60_000 // days
        got = sum(whole(0.01 * days, "wants", days, one) for one in range(times))
        assert abs(got - 600) < 120, days
    assert whole(3.0, "x") == 3 and {whole(0.5, one) for one in range(30)} == {0, 1}
    assert draw("a", 1) == draw("a", 1) != draw("a", 2)


# ---- What a version doesn't know ----


def split(save: dict, known: set[str]) -> dict:
    """What docs/SIMULATION.md, section 14, does as an older version opens a save: whatever names something it lacks is put aside whole."""
    kept, aside = {}, list(save.get("Unfamiliar", []))
    for where, value in ((where, value) for where, value in save.items() if where != "Unfamiliar"):
        items = value.items() if isinstance(value, dict) else [(record["of"], record) for record in value]
        there = [(name, item) for name, item in items if name in known]
        aside += [{"in": where, "name": name, "content": json.dumps(item)} for name, item in items if name not in known]
        kept[where] = dict(there) if isinstance(value, dict) else [record for _, record in there]
    return {**kept, "Unfamiliar": aside}


def join(save: dict, known: set[str]) -> dict:
    """And as a version opens it that knows some of the names: they go back to where they were."""
    whole_again = {where: value.copy() for where, value in save.items() if where != "Unfamiliar"}
    for one in save["Unfamiliar"]:
        if one["name"] in known:
            content = json.loads(one["content"])
            if isinstance(there := whole_again[one["in"]], dict):
                there[one["name"]] = content
            else:
                there.append(content)
    return {**whole_again, "Unfamiliar": [one for one in save["Unfamiliar"] if one["name"] not in known]}


def test_a_save_survives_a_version_that_knows_less() -> None:
    """Newer, older, newer again, and the older one goes on living with it meanwhile."""
    chance = random.Random(14)
    everything = [f"Name_{index}" for index in range(12)]
    for _ in range(200):
        save = {
            "TraitLevels.traitLevels": {name: chance.random() for name in chance.sample(everything, 6)},
            "CommittedBody.committedMeasures": [{"of": name, "level": chance.random()} for name in chance.sample(everything, 5)],
            "Impressions.impressions": [{"of": chance.choice(everything), "cue": cue, "good": chance.random()} for cue in range(6)],
            "Unfamiliar": [],
        }
        older = set(chance.sample(everything, 7))
        opened = split(split(save, older), older)
        assert all(name in older for name in opened["TraitLevels.traitLevels"]) and opened == split(save, older)
        again = join(opened, set(everything))
        order = {where: sorted(value.items() if isinstance(value, dict) else map(repr, value)) for where, value in save.items()}
        assert {where: sorted(value.items() if isinstance(value, dict) else map(repr, value)) for where, value in again.items()} == order


def test_everybody_and_everything_can_keep_what_a_version_does_not_know() -> None:
    o = real()
    assert set(o.classes["Unfamiliar"].owned_by) == set(o.entities)
    assert set(o.classes["Unknown"].fields) == {"unknownIn", "unknownName", "rulesVersion", "content"}


# ---- What the contracts say of these seams ----


def test_who_hands_what_over() -> None:
    systems = {s.name.removeprefix("System_"): s for s in real().systems()}
    writers = {name: [s for s in systems if f"{name}" in systems[s]["writes"]] for name in ("Gone", "AfterEffects", "Fed", "HadYoung")}
    # A thing is marked by whoever ends it, and only Resolving, after the last of them in a boundary, takes from it what it still has.
    assert set(writers["Gone"]) == {"Receiving", "Resolving", "Wearing"}
    # What is done by hand is over as it gets here, so Receiving begins what that leaves behind. Resolving begins all else, and ends it all.
    assert set(writers["AfterEffects"]) == {"Receiving", "Resolving"}
    assert {"StateLevels", "Whereabouts"} <= set(systems["Resolving"]["writes"]) and "StateLevels" not in systems["Surrounding"]["reads"]
    assert systems["Receiving"]["order"] < systems["Resolving"]["order"] < systems["Surrounding"]["order"]
    # Who has hatched is known to what ends an activity at the very next boundary, and before anything of it is given off again.
    assert "Hatching" in systems["Resolving"]["reads"]
    if THERE:
        assert writers["Fed"] == ["Turning"] and real().classes["Fed"].fields["helpings"].bound.how == "replacedEachStep"
        assert not any("Fed" in s[key] for s in systems.values() for key in ("reads", "sees")), "nobody else takes it along"
        assert "HadYoung" in systems["Following"]["reads"] and writers["HadYoung"] == ["Turning"]
        assert systems["Settling"]["order"] < systems["Following"]["order"] < systems["Turning"]["order"]
        crowd = {s for s in systems if "Crowd" in systems[s]["writes"]}
        assert crowd == {"Following", "Turning"}, "whoever changes how many there are"


def test_broth_from_a_spoon_leaves_nothing_to_blame() -> None:
    """Astra S9. What it gives is what a dimension looks back on, and there is no thing to credit it to."""
    o = real()
    looked_back_on = o.entry("Dimension_Safe")["delay"]["signal"]
    credited = {
        (e.emitter, any(creditor(e.scene, role) for role in o.entry("Dimension_Safe")["credits"]))
        for e in reach(o).exposures
        if e.signal == looked_back_on
    }
    assert credited == {("Action_SpoonFeed", False), ("Action_Feed", True), ("Action_Eat", True)}
    assert ("Dimension_Safe", "Bad", "Agent") not in reach(o).expected
    assert "leaves none" in o.classes["Trace"].comment


# ---- What the build refuses ----


def blanket(**fields: object) -> Callable[[Copy], object]:
    return lambda life: life.retell("blanket", lambda told: told["Pip"].update(fields))


def ill(saw: int | None = 100, onset: int = 5, **changed: object) -> dict:
    seen = {} if saw is None else {"playerSawSecond": saw}
    return {"serial": 7, "illness": "life:Illness_Starvation", "onsetSecond": onset, **seen, **changed}


def died(second: int, *ailments: dict, of: int = 7) -> Callable[[Copy], object]:
    """The herd that starves, with a pet beside it that did too."""
    return told(
        VALLEY,
        "starving-herd",
        lambda told: (
            told["Pip"].update(death={"second": second, "diedOf": of}, **({"ailments": list(ailments)} if ailments else {})),
            told["Story"].pop("mustNever"),
        ),
    )


def boxed(**boxes: dict) -> Callable[[Copy], object]:
    kind = {"@type": "Thing", "thingKind": "life:ThingKind_CardboardBox"}
    things = {name: {"@id": f"life:{name}", **kind, **fields} for name, fields in boxes.items()}
    return lambda life: life.retell(
        "blanket", lambda told: (told.update(things), told["Pip"].update(whereabouts={"insideThing": "life:Box"}))
    )


def both_went_over(told: dict[str, dict]) -> None:
    for one, other in (("Upper", "Lower"), ("Lower", "Upper")):
        turn = {"toldSecond": 5184000, "tellsOf": "Merged", "withGroup": f"life:{other}", "toldPlace": "life:Vale", "livesThen": 9}
        told[one]["chronicle"].append({**turn, **LIKENESS})
        del told[f"{one}Lives"]
    told["Story"].pop("must")


WATCHED = {"serial": 40, "event": "life:Action_Romp", "how": "Watched", "startSecond": 5, "lastedSeconds": 60}
WATCHED |= {"participants": {"doer": "life:Pip", "other": "life:Pip"}}
FUN = {"state": "life:State_Delight", "influence": "life:Influence_NoveltyOnDelight", "amount": 0.2}
PLACE = {"expects": "life:Dimension_Comforting", "about": "Place", "side": "Good", "inverted": True}
TOY = {"madeKind": "life:ThingKind_Ball", "goesTo": "Place", "at": "Completion", "howMany": 1}
REMEMBERED = {"serial": 40, "event": "life:Action_Romp", "how": "Lived", "partner": "life:Hazel", "startSecond": 5, "lastedSeconds": 60}
REMEMBERED |= {"participants": {"doer": "life:Pip", "other": "life:Hazel"}}
LATER = {"stillItself": "life:Hazel", "atSecond": BEGINS + 7200}


def named_late(told: dict[str, dict]) -> None:
    next(given for given in told["Story"]["inputs"] if given["inputId"] == "names-one")["second"] = BEGINS + 7000


def both_at_once(told: dict[str, dict]) -> None:
    """As the story was before: the two are followed at the same time, for nearly an hour."""
    for given in told["Story"]["inputs"]:
        given["second"] = {"follows-another": BEGINS + 90, "lets-hazel-go": BEGINS + 3500}.get(given["inputId"], given["second"])


def again_and_again(told: dict[str, dict]) -> None:
    first = {"inputId": "again", "second": BEGINS + 90, "sequence": 1, "payload": {"followsOne": "life:Hazel"}}
    told["Story"]["repeats"] = [{"input": first, "everySeconds": 60, "times": 3}]


def back_and_forth(told: dict[str, dict]) -> None:
    asks(BEGINS + 90, letsGo="life:Hazel")(told)
    asks(BEGINS + 120, followsOne="life:LastLife")(told)
    told["Story"].pop("must")


SAVED: dict[str, Case] = {
    # Astra S7
    "a death of an ailment there isn't": Case(
        died(2552000), "Pip died of ailment 7, but it has none of that serial (rule: Game 5)", "check_pets_die_fairly", VALLEY
    ),
    "a death nobody was warned of": Case(
        died(2552000, ill(saw=None)), "but its player never saw the warning (rule: Game 5)", direction=VALLEY
    ),
    "a death within the hour": Case(
        died(2552000, ill(saw=2548400)), "Pip died of Illness_Starvation 1 hours after its player saw the warning", direction=VALLEY
    ),
    "a death of what was over": Case(died(2552000, ill(endedSecond=500)), "but that was over at 500", direction=VALLEY),
    # Astra B6
    "a pet in a box that is gone": Case(
        boxed(Box={"goneSecond": 5}), "Pip is in Box, but that is gone, and whoever is in something gets out before it goes"
    ),
    "a pet in two boxes that are in each other": Case(
        boxed(Box={"whereabouts": {"insideThing": "life:Outer"}}, Outer={"whereabouts": {"insideThing": "life:Box"}}),
        "Pip is in no place: Pip and Box and Outer are in one another, in a circle",
    ),
    "a gone thing that still lies there": Case(
        boxed(Box={"whereabouts": {"inPlace": "life:Den"}}, Old={"goneSecond": 5, "whereabouts": {"inPlace": "life:Den"}}),
        "Old is gone, so it has no whereabouts any more",
    ),
    "one of many that holds a box": Case(
        told(
            VALLEY,
            "starving-herd",
            lambda told: (
                told["Hazel"].update(unfollowedSecond=5),
                told.update(
                    Box={
                        "@id": "life:Box",
                        "@type": "Thing",
                        "thingKind": "life:ThingKind_CardboardBox",
                        "whereabouts": {"heldBy": "life:Hazel"},
                    }
                ),
            ),
        ),
        "Hazel holds Box, but whoever isn't followed any more has put everything down",
        direction=VALLEY,
    ),
    # A body that disagrees with itself
    "a body of two sizes": Case(
        blanket(traitLevels={"life:Trait_BodySize": 0.2}, committedTraitLevels={"life:Trait_BodySize": 0.8}),
        "Pip.committedTraitLevels settles Trait_BodySize at 0.8 for good, but it has 0.2 in traitLevels",
    ),
    "a size only one of two knows": Case(
        blanket(committedTraitLevels={"life:Trait_BodySize": 0.8}), "settles Trait_BodySize at 0.8 for good, but it says nothing of it"
    ),
    # What was watched
    "a watched romp that nobody felt": Case(
        blanket(firstExperiences=[{**WATCHED, "did": [FUN]}]),
        "What was watched happened to somebody else, so each effect in it says in feltBy",
    ),
    "one's own fun that is somebody else's": Case(
        blanket(firstExperiences=[{**WATCHED, "how": "Lived", "did": [{**FUN, "feltBy": "life:Pip"}]}]),
        "What was lived is the creature's own",
    ),
    # Cores
    "a core that changes under living pets": Case(
        lambda c: (
            c.append("released.txt", f"Core_Morrow {print_of(real().entry('Core_Morrow'))}\n"),
            c.edit("samples/bodies.jsonld", '"region": "life:Region_Back", "along": 0.4', '"region": "life:Region_Back", "along": 0.6'),
        ),
        "Core_Morrow was released with other regions",
        "check_released_cores",
    ),
    "a core that is taken away": Case(lambda c: c.append("released.txt", "Core_Old 1234\n"), "Core_Old was released, so it must stay"),
    # Head counts
    "a home that doesn't see a herd": Case(
        lambda c: c.edit("data/core/systems.jsonld", '"life:Crowd", ', ""),
        "System_Receiving can count who is in a home, but doesn't know of its Crowd, so a whole herd wouldn't count",
    ),
    # Expectations nobody ever has
    "a place that was somebody's partner": Case(
        lambda c: c.set("Influence_CoverOnStress", scaledBy=[{**PLACE, "firsthand": True}]),
        "Influence_CoverOnStress.scaledBy[0]: Only the Doer or the Other can have been somebody's partner",
    ),
    "getting used to what nothing teaches": Case(
        lambda c: c.set("Influence_CoverOnStress", scaledBy=[PLACE]),
        "Influence_CoverOnStress.scaledBy[0] goes by good Dimension_Comforting of a Place, but nothing ever teaches a "
        "creature that, so it is always full",
    ),
    "a drive for what nothing teaches": Case(
        lambda c: c.set("Drive_Comfort", scaledBy=[{**PLACE, "about": "Doer"}]), "Drive_Comfort.scaledBy[0] speaks of a Doer"
    ),
    "learning from the thing that is watched": Case(
        lambda c: c.set("Dimension_Fun", watchingScaledBy=[{"quantity": "life:State_Intact", "of": "Thing"}]),
        "speaks of a Thing, but whoever watches sees only the two who do something",
    ),
    # Using something up
    "a nest made of what nobody has": Case(
        lambda c: c.set("Action_BuildNest", makes=[{**TOY, "usesUp": "Tool"}]),
        "Action_BuildNest.makes[0].usesUp needs a Tool, but Action_BuildNest involves none",
    ),
    "a toy that is used up before it is made": Case(
        lambda c: c.set("Action_Push", makes=[{**TOY, "at": "Start", "usesUp": "Thing"}]), "what usesUp anything is at Completion"
    ),
    "a friend that is used up": Case(
        lambda c: c.set("Action_SnuggleUp", makes=[{**TOY, "usesUp": "Other"}]), "Something is made of a Thing or a Tool"
    ),
    "a storm that uses something up": Case(
        lambda c: c.set("Happening_Thunder", makes=[{**TOY, "usesUp": "Thing"}]),
        "Happening_Thunder.makes[0] uses up a Thing, but a happening",
    ),
    # States for some
    "an apple that names what it has": Case(
        lambda c: c.set("State_Rot", onlyIfNamed=True), "only a state that describes a Creature can be onlyIfNamed"
    ),
    "a state nobody asks for": Case(
        lambda c: c.set("State_Nausea", onlyIfNamed=True),
        "Influence_SpoilageOnNausea can never push anything: nothing that has State_Nausea",
    ),
}

FOLLOWED: dict[str, Case] = {
    # Astra S13
    "somebody followed who is followed already": Case(
        told(VALLEY, "back-to-the-herd", asks(BEGINS + 5500, followsOne="life:Hazel")),
        "follows Hazel, but it is followed already",
        direction=VALLEY,
    ),
    "following nobody": Case(
        told(VALLEY, "back-to-the-herd", asks(BEGINS + 5500, followsOne="life:TheOther")),
        "follows TheOther, but it was let go and is nobody any more",
        direction=VALLEY,
    ),
    "following again and again whom nobody let go": hungry(again_and_again, "follows Hazel, but nobody ever let go of it"),
    "a name that comes too late": Case(
        told(VALLEY, "back-to-the-herd", named_late),
        "must[0] can never be so: Hazel was let go, and nobody named it",
        direction=VALLEY,
    ),
    "somebody forgotten who has had young": hungry(
        lambda told: (
            told["Hazel"].update(firstYoungSecond=5),
            asks(BEGINS + 90, letsGo="life:Hazel")(told),
            claims("mustNever", LATER)(told),
        ),
        "Hazel stays who it is, because it has had young",
    ),
    # Astra S14
    "nobody, though somebody was with it": Case(
        told(VALLEY, "back-to-the-herd", both_at_once),
        "mustNever[0] isn't certain: Hazel is there one by one while TheOther is, and may have come to remember it",
        direction=VALLEY,
    ),
    # Astra B5
    "two that each went over into the other": Case(
        told(AGES, "divided-valley", both_went_over),
        "says that Upper went over into Lower, but that was no more by then: one of them goes on",
        direction=AGES,
    ),
    "becoming one with those who live in another way": Case(
        told(
            AGES,
            "divided-valley",
            lambda told: told["Lower"].update(livesBy="life:WayOfLife_Treetops"),
        ),
        "living side by side isn't mixing, and no way both live in has a mixChancePerDay above 0",
        direction=AGES,
    ),
}

BROKEN = {**SAVED, **FOLLOWED}
if not THERE:  # without groups only what the build tool itself holds is still there to be held
    BROKEN = {name: case for name, case in SAVED.items() if case.direction is None}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


# ---- What must stay allowed ----

FAIR = ill(saw=BEGINS - 60 * 3600, onset=BEGINS - 100 * 3600)

HONEST: dict[str, tuple[Callable[[Copy], object], str | None]] = {
    "a pet that died long after its player saw it": (died(BEGINS - 60, FAIR), VALLEY),
    "a last one that comes back and is followed again": (told(VALLEY, "last-one", back_and_forth), VALLEY),
    "somebody who is part of what a pet went through": (
        told(
            VALLEY,
            "starving-herd",
            lambda told: (
                told["Pip"].update(sharedExperiences=[REMEMBERED]),
                asks(BEGINS + 90, letsGo="life:Hazel")(told),
                claims("must", LATER)(told),
            ),
        ),
        VALLEY,
    ),
    "somebody a pet may have come to remember": (
        told(VALLEY, "starving-herd", lambda told: (asks(BEGINS + 90, letsGo="life:Hazel")(told), claims("must", LATER)(told))),
        VALLEY,
    ),
    "a pet in a box in a box": (
        boxed(Box={"whereabouts": {"insideThing": "life:Outer"}}, Outer={"whereabouts": {"inPlace": "life:Den"}}),
        None,
    ),
    "a body that agrees with itself": (
        blanket(traitLevels={"life:Trait_BodySize": 0.8}, committedTraitLevels={"life:Trait_BodySize": 0.8}),
        None,
    ),
    "a romp that two felt differently": (
        lambda c: c.retell(
            "first-winter",
            lambda told: told["Wren"].update(
                firstExperiences=[
                    {
                        **WATCHED,
                        "startSecond": 1728100,
                        "participants": {},
                        "did": [{**FUN, "feltBy": "life:Linnet"}, {**FUN, "feltBy": "life:Wren", "amount": 0.4}],
                    }
                ]
            ),
        ),
        None,
    ),
    "what a later version knew of a pet": (
        blanket(unknowns=[{"unknownIn": "TraitLevels.traitLevels", "unknownName": "Trait_Glow", "rulesVersion": 9, "content": "0.4"}]),
        None,
    ),
    "a portrait of a sick pet on the core it had": (
        blanket(
            portraits=[
                {
                    "occasion": "StageBegins",
                    "ageSeconds": 5,
                    "looks": {"core": "life:Core_Morrow", "signsSeen": "life:WarningSign_Shivering"},
                }
            ]
        ),
        None,
    ),
    "a core that stays as it was released": (
        lambda c: c.append("released.txt", f"Core_Morrow {print_of(real().entry('Core_Morrow'))}\n"),
        None,
    ),
    "learning more from the old": (
        lambda c: c.set("Dimension_Fun", watchingScaledBy=[{"quantity": "life:Reading_Age", "of": "Doer"}]),
        None,
    ),
    "a crowd in a room": (lambda c: c.retell("blanket", lambda told: told["Den"].update(crowdHatched=9)), None),
}


@pytest.mark.parametrize(
    ("change", "direction"),
    [case for case in HONEST.values() if THERE or not case[1]],
    ids=[n for n, c in HONEST.items() if THERE or not c[1]],
)
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object], direction: str | None) -> None:
    change(life)
    assert life.problems(direction) == []


REPORTED: dict[str, tuple[Callable[[Copy], object], str | None, str]] = {
    "a death that came too soon for today's rules": (
        lambda c: (died(BEGINS - 60, FAIR)(c), c.set("Illness_Starvation", rescueHours=200)),
        VALLEY,
        "Pip died of Illness_Starvation at 2591940, but by today's Illness_Starvation it couldn't before",
    ),
    "a death of what doesn't kill any more": (
        lambda c: (died(BEGINS - 60, FAIR)(c), c.set("Illness_Starvation", rescueHours=None, fatalAfterHours=None)),
        VALLEY,
        "but by today's Illness_Starvation that never kills",
    ),
    "a helping that is looked for once it is eaten": (
        lambda c: c.edit("samples/directions/wild-valley/stories/last-berries.jsonld", '"atSecond": 2678400 }', '"atSecond": 2678500 }'),
        VALLEY,
        "has anybody got some of it, and by today's PopulationRules_Standard.changesEveryDays that isn't at 2678500",
    ),
    "an egg of a kind that waits for nothing": (
        lambda c: (
            c.set("Species_Morrow", hatchesWhen=None),
            *(c.set(name, keptFor="Another kind of creature.") for name in ("State_Incubation", "LifeStage_RipeEgg")),
        ),
        None,
        "WarmEgg is an egg, but by today's Species_Morrow.hatchesWhen there is nothing to wait for",
    ),
}


@pytest.mark.parametrize(
    ("change", "direction", "expected"),
    [case for case in REPORTED.values() if THERE or not case[1]],
    ids=[name for name, case in REPORTED.items() if THERE or not case[1]],
)
def test_what_a_number_no_longer_bears_out_is_reported(
    life: Copy, change: Callable[[Copy], object], direction: str | None, expected: str
) -> None:
    change(life)
    found = life.outdated(direction)
    assert any(expected in line for line in found), found


# ---- Easier to work with ----


def test_leaving_out_an_illness_leaves_out_what_only_it_needs() -> None:
    """Its sign and how that shows, the germs only it gives off and what those did. What helps against it is still there to be done. Old age
    goes the same way."""
    calm, usual = real("calm"), real()
    assert set(usual.entries) - set(calm.entries) == {
        *(f"Illness_{name}" for name in ("Starvation", "Hypothermia", "Distress", "UpsetStomach", "Cold", "Wounds")),
        *(
            f"{what}_{sign}"
            for what in ("WarningSign", "Expression")
            for sign in ("Listless", "Shivering", "Cowering", "Queasy", "Sneezing")
        ),
        *("WarningSign_Limping", "Expression_Limping", "Expression_Swaying", "Signal_Germs", "Influence_GermsOnInfection"),
        *("OldAge_Morrow", "WarningSign_Fading", "Expression_Fading"),
    }
    assert {"Action_DressWounds", "Action_GiveMedicine", "State_Nausea"} <= set(calm.entries) and outdated(calm) == []


def test_one_more_look_of_a_sign_goes_with_the_illness(life: Copy) -> None:
    """Gemini 2: whoever adds one needs to know of no direction that has no illness."""
    life.add("Expression_LimpingWhole", "ExpressionDefinition", shows="life:WarningSign_Limping", gesture="Droop")
    assert life.problems() == [] == life.problems("calm")
    assert "Expression_LimpingWhole" not in load(life.root, direction="calm").entries


def test_what_is_done_somewhere_can_teach_about_the_place(life: Copy) -> None:
    """Gemini 5: a pet that is cuddled in a room can come to feel at home there."""
    life.set("Dimension_Comforting", credits=["Partner", "Thing", "Tool", "Action", "Place"])
    assert life.problems() == []
    o = load(life.root)
    can = reach(o)
    assert ("Dimension_Comforting", "Good", "Place") in can.expected
    assert {e.scene.kind("Place") for e in can.exposures if e.emitter == "Action_Cuddle"} == {
        place for home in o.all("HomeKindDefinition") for place in home["opensWith"]
    }
