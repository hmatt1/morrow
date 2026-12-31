"""Friendly contests: who does better follows from bodies, skill, mood and chance, everybody agrees on it, and nobody is hurt."""

from __future__ import annotations

import random
from collections.abc import Callable

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import given_to, reach
from morrow_ontology.stories import read_all


def race(**fields: object) -> Callable[[Copy], object]:
    """Changes what decides a race."""

    def change(life: Copy) -> None:
        contest = {"mostRivals": 6, "luck": 0.3, "scaledBy": [{"quantity": "life:Trait_MuscleStrength"}], **fields}
        life.set("Action_Race", contest={key: value for key, value in contest.items() if value is not None})

    return change


def told(change: Callable[[dict], object], file: str = "race-with-a-friend") -> Callable[[Copy], object]:
    return lambda life: life.retell(file, lambda everyone: change(everyone["Story"]))


def shared(story: dict, world: int = 0) -> dict:
    """The race, as one of the two phones has it."""
    return story["worlds"][world]["inputs"][1]["payload"]["shares"]


def on_both(**fields: object) -> Callable[[dict], object]:
    def change(story: dict) -> None:
        for world in (0, 1):
            shared(story, world).update(fields)
            for key in [key for key, value in fields.items() if value is None]:
                del shared(story, world)[key]

    return change


def called(**people: object) -> Callable[[Copy], object]:
    return told(lambda story: story["inputs"][0]["payload"]["participants"].update(people), "race")


def alone(story: dict) -> None:
    del story["inputs"][0]["payload"]["participants"]["rivals"]


def blow(to: str, **after: int) -> Callable[[Copy], object]:
    """Whoever is in a race gets hurt in it."""
    return lambda c: c.set("Action_Race", emits=[{"signal": "life:Signal_Blow", "level": 1, "to": to, **after}])


BROKEN: dict[str, Case] = {
    "a contest that nothing decides": Case(race(scaledBy=None), "Action_Race.contest.scaledBy"),
    "a contest with nobody": Case(
        lambda c: c.set("Action_Hop", contest={"mostRivals": 0, "luck": 0, "scaledBy": [{"quantity": "life:State_Energy"}]}),
        "Only creatures that have hatched are in a contest, or a guest, and there are always at least two",
    ),
    "a race against an egg": Case(
        lambda c: c.set("Action_Race", otherIs=["Hatched", "Egg"]), "Only creatures that have hatched are in a contest, or a guest"
    ),
    "a race against a caretaker": Case(
        lambda c: c.set("Action_Race", otherIs=["Hatched", "Caretaker"]), "Only creatures that have hatched are in a contest, or a guest"
    ),
    "a race called for one alone": Case(
        lambda c: c.set("Action_CallRace", contest={"mostRivals": 0, "luck": 0, "scaledBy": [{"quantity": "life:State_Energy"}]}),
        "one that a Caretaker calls has room for a rival",
    ),
    "being better by what somebody else is": Case(
        race(scaledBy=[{"quantity": "life:Trait_MuscleStrength", "of": "Other"}]),
        "Action_Race.contest.scaledBy[0] speaks of a Other, but each one in a contest is judged by itself",
    ),
    "being better by what nobody has": Case(
        race(scaledBy=[{"quantity": "life:State_Intact"}]),
        "Action_Race.contest.scaledBy[0] is always 0, so nobody in Action_Race ever does",
    ),
    "a first in no contest": Case(
        lambda c: c.set("Action_Romp", emits=[{"signal": "life:Signal_Winning", "level": 1, "to": "Best", "afterSeconds": 60}]),
        "Action_Romp.emits[0] is to the Best, but Action_Romp is no contest, so nobody does better",
    ),
    "a first before the race is over": Case(
        lambda c: c.set("Action_Race", emits=[{"signal": "life:Signal_Winning", "level": 1, "to": "Best"}]),
        "Action_Race.emits[0] is to the Best, but who that is is only known once it is over",
    ),
    "a contest in which somebody is hurt": Case(blow("Doer"), "Action_Race is a contest, but brings State_Injury toward Illness_Wounds"),
    "a contest that hurts whoever comes in behind": Case(
        blow("Rest", afterSeconds=60), "Action_Race is a contest, but brings State_Injury toward Illness_Wounds"
    ),
    "somebody who races against itself": Case(
        called(rivals=["life:Pip", "life:Moss"]), "Nobody is in a contest twice: a rival is neither its Doer nor its Other"
    ),
    "a race of one": Case(told(alone, "race"), "calls Action_CallRace for one alone, but it takes two to see who does better"),
    "a cuddle with rivals": Case(
        told(lambda story: story["inputs"][0]["payload"].update(action="life:Action_Cuddle"), "race"),
        "has rivals, but Action_Cuddle is no contest",
    ),
    "a race on two phones that nobody won": Case(
        told(on_both(didBetter=None)), "is a contest that was Completed, so it says which of the two did better"
    ),
    "a race that was turned down and won": Case(
        told(on_both(outcome="Declined", lastedSeconds=0)), "says didBetter, but only a Completed contest says which of the two did better"
    ),
    "a romp that somebody won": Case(
        told(on_both(played="life:Action_Romp")), "says didBetter, but only a Completed contest says which of the two did better"
    ),
    "two phones that each have their own winner": Case(
        told(lambda story: shared(story).update(didBetter="First")), "but both are the one event"
    ),
    "a win that both phones say was the other's": Case(
        told(lambda story: story["must"].append(story["mustNever"].pop(0))),
        "says that Pip does best in Action_Race, but both phones agreed that birch/1/5 did",
    ),
    "winning a cuddle": Case(
        told(lambda story: story["must"][1]["inSomeWorld"][0].update(takesPlace="life:Action_Cuddle"), "race"),
        "says that Pip does best in Action_Cuddle, but that is no contest",
    ),
    "winning what was turned down": Case(
        told(lambda story: story["must"][1]["inSomeWorld"][0].update(endingAs="Interrupted"), "race"),
        "says that Pip does best in Action_CallRace, but nobody does in one that is Interrupted",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


HONEST = {
    "a race of nothing but luck": race(luck=1),
    "a race that the better one always wins": race(luck=0),
    "a contest of skill": lambda c: c.add(
        "Action_TumbleOff",
        "ActionDefinition",
        performedBy="Creature",
        involves="Other",
        otherIs="Hatched",
        shortestSeconds=20,
        longestSeconds=60,
        contest={
            "mostRivals": 0,
            "luck": 0.2,
            "scaledBy": [{"quantity": "life:Trait_Tumbling"}, {"quantity": "life:State_Stress", "inverted": True}],
        },
        appeal=[{"weight": 0.1}],
    ),
    "a race that was broken off": told(
        lambda story: (
            on_both(outcome="Interrupted", didBetter=None)(story),
            story.update(must=story["must"][2:], mustNever=story["mustNever"]),
        )
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


def test_fewer_can_race_at_once_than_did_in_a_story(life: Copy) -> None:
    """How many can is tuned, so the build only says so."""
    contest = {"mostRivals": 2, "luck": 0.3, "scaledBy": [{"quantity": "life:Trait_MuscleStrength"}]}
    life.set("Action_CallRace", contest=contest)
    assert any("has 3 rivals, but by today's Action_CallRace.contest.mostRivals there can be 2" in line for line in life.outdated())


# ---- What it takes and what stays ----


def test_body_skill_mood_play_and_chance_can_all_count() -> None:
    o = real()
    contest = o.entry("Action_Race")["contest"]
    read = {factor["quantity"] for factor in contest["scaledBy"] if factor.get("quantity")}
    assert read == {"Trait_MuscleStrength", "State_Tiredness"} and 0 < contest["luck"] < 1
    assert any(factor.cls.name == "HowWellFactor" for factor in contest["scaledBy"])


def test_the_result_is_remembered_and_learned_from() -> None:
    o = real()
    assert "standings" in o.classes["Experience"].fields and "standings" in o.classes["Occurrence"].fields
    can = reach(o)
    for role, signal in (("Best", "Signal_Winning"), ("Rest", "Signal_BeingBeaten")):
        felt = given_to(can, o.entry("Action_Race"), role)[signal]
        assert {e.scene.who["Self"][0] for e in felt} == {"Doer", "Other"}, "either can come in first, and either behind"
    assert ("Dimension_Fun", "Good", "Action") in can.expected


def test_no_phone_hears_how_well_the_other_pet_did() -> None:
    fields = real().classes["SharedEvent"].fields
    assert fields["didBetter"].kind == "choice"
    assert not [name for name, f in fields.items() if f.unit and f.unit.name == "Level" and name != "howWell"]


# ---- Who does better, as docs/SIMULATION.md has it ----


def come_in(skills: dict[str, float], luck: float, chance: random.Random) -> list[str]:
    """Everybody in the order they come in. The draws belong to whoever they are for, and not to a place in a list."""
    drawn = {name: chance.random() for name in sorted(skills)}
    done = {name: (1 - luck) * skill + luck * drawn[name] for name, skill in skills.items()}
    return sorted(done, key=lambda name: (-done[name], drawn[name]))


def test_the_better_one_mostly_wins_and_never_surely() -> None:
    chance, skills = random.Random(3), {"Pip": 0.8, "Moss": 0.6, "Wren": 0.6}
    first = [come_in(skills, 0.3, chance)[0] for _ in range(3000)]
    assert 0.5 < first.count("Pip") / 3000 < 1 and first.count("Moss") > 50
    assert all(come_in(skills, 0, chance)[0] == "Pip" for _ in range(50))
    even = [come_in(skills, 1, chance)[0] for _ in range(3000)]
    assert max(map(even.count, skills)) < 1.2 * min(map(even.count, skills))


def test_no_order_of_a_list_decides_who_wins() -> None:
    skills = {f"pet{i}": 0.5 for i in range(6)}
    for seed in range(50):
        shuffled = dict(random.Random(seed + 1000).sample(list(skills.items()), len(skills)))
        assert come_in(skills, 0.4, random.Random(seed)) == come_in(shuffled, 0.4, random.Random(seed))


def test_two_phones_tell_of_one_race_and_one_winner() -> None:
    story = next(story for story in read_all(real())[0] if story.name == "Story_RaceWithAFriend")
    told_of = [
        [given["payload"]["shares"]["didBetter"] for given in world.in_order() if given["payload"].cls.name == "VisitEvent"]
        for world in story.worlds.values()
    ]
    assert told_of == [["Second"], ["Second"]]
