"""Skills that grow by doing and fade without it, and tricks that are done on somebody's sign."""

from __future__ import annotations

import random
from collections.abc import Callable

import pytest
from conftest import Case, Copy, forgets, real
from living import DAY, HOUR, MINUTE, Pet, Room
from morrow_ontology.causality import pushes, reach

TAPS = [f"Action_Tap{spot}" for spot in "Nose Cheek Crown Ear Back Belly Tail Foot Horn".split()]
TAPS += ["Action_TouchSounds", "Action_TouchFalls", "Action_TouchFlees"]  # signs as well


def claimed(change: Callable[[dict], object], file: str = "raised-hand") -> Callable[[Copy], object]:
    """Changes what a story looks at when it asks how much somebody would be drawn to its trick."""

    def tell(told: dict[str, dict]) -> None:
        change(told["Story"]["must"][0]["inSomeWorld"][1]["more"])

    return lambda life: life.retell(file, tell)


def moss(**fields: object) -> Callable[[Copy], object]:
    return lambda life: life.retell("old-tricks", lambda told: told["Moss"]["impressions"].update(fields))


def unsigned(told: dict[str, dict]) -> None:
    del told["Moss"]["impressions"]["sign"]


def took_place(**changed: object) -> Callable[[Copy], object]:
    """The world of the touch remembers that Pip was held an hour before."""
    held = {"serial": 40, "event": "life:Action_Cuddle", "second": 700, "outcome": "Completed", "startSecond": 100}
    record = {**held, "participants": {"doer": "life:Owner", "other": "life:Pip"}, **changed}
    said = {key: value for key, value in record.items() if value is not None}
    return lambda life: life.retell("touch", lambda told: told["ThisWorld"].update(occurrences=[said]))


def answered(**changed: object) -> Callable[[Copy], object]:
    """Pip has rolled over because somebody raised a hand. Nobody has said anything to that yet, and the activity is over and forgotten."""
    answer = {
        "dimension": "life:Dimension_Praised",
        "source": "life:Clearing",
        "action": "life:Action_Tumble",
    }
    asked = {"sign": "life:Action_RaiseHand", "signer": "life:Owner"}
    when = {"dose": 10, "firstSecond": 172700, "lastSecond": 172710, "badOutcome": False}
    trace = {key: value for key, value in {**answer, **asked, **when, **changed}.items() if value is not None}
    return lambda life: life.retell("touch", lambda told: told["Pip"].update(traces=[trace]))


BROKEN: dict[str, Case] = {
    # Whoever notices a sign was there as it began, so what took place keeps when that was
    "something over that never began": Case(took_place(startSecond=None), "What was Completed or Interrupted had begun, so it says when"),
    "something that was turned down and began": Case(
        took_place(outcome="Declined"), "What was Declined or has Failed never did, and has none"
    ),
    "something that was over before it began": Case(took_place(startSecond=900), "ThisWorld.occurrences[0].startSecond"),
    "a sign that nobody can find the meaning of": Case(
        lambda c: c.set("Dimension_Praised", credits="Partner", delay=None),
        "Action_RaiseHand can be taken for a sign, but no dimension credits an Answer, so nobody finds out what for",
    ),
    "answers where there are no signs": Case(
        lambda c: [c.set(sign, answeredWithinSeconds=None) for sign in ("Action_RaiseHand", "Action_Call", *TAPS)],
        "Dimension_Praised credits an Answer, but nothing can be taken for a sign",
    ),
    "answers that nobody can be glad of": Case(
        # Longing comes from nothing that anybody does.
        lambda c: c.set("Dimension_Praised", learnsFrom="life:State_Longing"),
        "Dimension_Praised credits an Answer, but nothing anybody does for a creature leads to that",
    ),
    "a trick that something has to mark as one": Case(
        lambda c: c.set(
            "Dimension_Praised", delay={"signal": "life:Signal_Tumbling", "hours": 0.05, "creditHalfLifeHours": 0.02, "uneventful": 0}
        ),
        "a dimension that credits an Answer has a delay that names no signal",
    ),
    "a meal that was in vain": Case(
        lambda c: c.set(
            "Dimension_Safe",
            delay={"signal": "life:Signal_Nourishment", "hours": 8, "creditHalfLifeHours": 2, "uneventful": 0.09, "inVain": 0.1},
        ),
        "Only an answer to a sign can be in vain",
    ),
    "something new to a box": Case(
        lambda c: c.set(
            "ThingKind_CardboardBox",
            emits=[{"signal": "life:Signal_Cover", "level": 0.8, "to": "Inside", "scaledBy": [{"newness": "Thing"}]}],
        ),
        "asks what only a creature has (newness), but Self isn't one there",
    ),
    "the newness of somebody who isn't there": Case(
        lambda c: c.set("Action_Hop", appeal=[{"weight": 1, "scaledBy": [{"newness": "Other"}]}]),
        "speaks of a Other, but the action doesn't involve one",
    ),
    "food that makes nobody sick in particular": Case(
        lambda c: c.set("Dimension_Safe", delay={"hours": 8, "creditHalfLifeHours": 2, "uneventful": 0.09}),
        "a dimension that credits an Answer has a delay that names no signal, and only such a one has",
    ),
    "somebody who watches and can't tell what was praised": Case(
        forgets("Learning", "Traces"),
        "System_Learning has somebody learn Dimension_Praised by watching, when what came of it comes later, but doesn't know of Traces",
        "check_systems_know_enough",
    ),
    "a trace of nothing": Case(
        lambda c: c.retell(
            "touch",
            lambda told: told["Pip"].update(
                traces=[
                    {
                        "dimension": "life:Dimension_Safe",
                        "source": "life:Clearing",
                        "cues": "life:Clearing",
                        "dose": 10,
                        "firstSecond": 100,
                        "lastSecond": 200,
                        "badOutcome": False,
                    }
                ]
            ),
        ),
        "A trace is of a signal, or of an answer to a sign",
    ),
    "a meal of nothing in particular": Case(
        answered(signal="life:Signal_Nourishment", sign=None, signer=None, action=None), "What a signal did is credited to its cues"
    ),
    "an answer with cues of its own": Case(answered(cues="life:Clearing"), "What a signal did is credited to its cues"),
    "an answer that doesn't say what was done": Case(answered(action=None), "and then it says which action that was"),
    "a meal that says which trick it was": Case(
        answered(signal="life:Signal_Nourishment", sign=None, signer=None), "it has a signal, or a sign and an action, and never both"
    ),
    "a sign that is over before it began": Case(
        lambda c: c.set("Action_RaiseHand", answeredWithinSeconds=0), "Action_RaiseHand.answeredWithinSeconds"
    ),
    "a sign that nobody gave": Case(
        claimed(lambda asked: asked.pop("signer")), "A sign is always somebody's: give sign and signer both, or neither"
    ),
    "a sign that nobody takes for one": Case(
        claimed(lambda asked: asked.update(sign="life:Action_Cuddle")), "takes Action_Cuddle for a sign, but nobody ever does"
    ),
    "a hand raised by somebody without any": Case(
        claimed(lambda asked: asked.update(signer="life:Moss"), "old-tricks"),
        "speaks of Action_RaiseHand with Doer Moss (Creature), but that can never be done",
    ),
    "somebody's sign, and no sign": Case(
        lambda c: c.retell("old-tricks", unsigned),
        "What answers a sign is an action, so an impression with a sign has an action as its cue",
    ),
    "a blanket as an answer": Case(
        moss(cue="life:Clearing"), "What answers a sign is an action, so an impression with a sign has an action"
    ),
    "a trick it knows already": Case(
        lambda c: c.retell(
            "old-tricks", lambda told: told["Pip"].update(impressions={**told["Moss"]["impressions"], "lastSecond": 95 * 86400 - 60})
        ),
        "Pip starts with an impression of Action_Tumble",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


HONEST = {
    "a trick that waits to be praised, whatever became of the activity": answered(),
    "what took place before a story": took_place(),
    "what was turned down before a story": took_place(outcome="Declined", startSecond=None),
    "a sign one pet gives another": lambda c: c.add(
        "Action_Bow",
        "ActionDefinition",
        performedBy="Creature",
        involves="Other",
        otherIs="Hatched",
        shortestSeconds=1,
        longestSeconds=3,
        answeredWithinSeconds=30,
        appeal=[{"weight": 0.1}],
    ),
    "what it has learned of signs by anybody": lambda c: c.retell("old-tricks", lambda told: told["Moss"]["impressions"].pop("signer")),
    "a game in which nobody does tricks": lambda c: (
        [(c.root / "ontology/samples/stories" / f"{file}.jsonld").unlink() for file in ("raised-hand", "old-tricks", "called")],
        [c.set(name, answeredWithinSeconds=None) for name in ("Action_Call", *TAPS)],
        c.remove(
            "Reading_KnowsItsOwn",
            "Action_ComeWhenCalled",
            "Action_RaiseHand",
            "Action_Praise",
            "Action_Tumble",
            "Drive_Praise",
            "Dimension_Praised",
        ),
        c.remove("Influence_PracticeOnTumbling", "Influence_TumblingSeenOnTumbling", "Influence_KindWordsOnDelight", "Trait_Tumbling"),
        c.set("Action_TurnItsHead", answers=None, fromAfar=None),
        c.set("Influence_BalancingOnClimbing", scaledBy=[{"quantity": "life:Gene_MuscleGrowth"}]),
        c.without_taste_for("life:Gene_Nimbleness"),
        c.remove("Signal_Tumbling", "Signal_TumblingSeen", "Signal_KindWords", "Gene_Nimbleness"),
        c.found(
            lambda blocks: blocks["Habits"].update(
                foundsAlleles=[a for a in blocks["Habits"]["foundsAlleles"] if a["address"] != "nimbleness"]
            )
        ),
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


# ---- A skill is a trait like any other ----


def test_a_skill_needs_no_word_of_its_own() -> None:
    """It grows by doing and by watching, fades by itself, and genes, a body and an age have a say in it. All of that is data."""
    o = real()
    skill, acting = o.entry("Trait_Tumbling"), reach(o).acting
    raising = [i for i in o.all("InfluenceDefinition") if i["effect"] == skill.name and pushes(o, i) == {1} and i.name in acting]
    assert {i["cause"] for i in raising} == {"Signal_Tumbling", "Signal_TumblingSeen"}
    depends = {factor["quantity"] for i in raising for factor in i["scaledBy"]}
    assert depends == {"Gene_Nimbleness", "Trait_BodySize", "Reading_Age"}
    assert skill["restingLevel"] < 1 and skill["halfLifeHours"] and o.entry(skill["developsDuring"])["afterClosing"] == "Flexible"
    assert not [name for name in o.classes if "Skill" in name or "Trick" in name]


def test_how_good_it_is_can_be_read_like_any_quantity(life: Copy) -> None:
    life.set("Action_Climb", onlyWhen=[{"quantity": "life:Trait_Tumbling", "atLeast": 0.4}])
    life.set("Dimension_Praised", watchingScaledBy=[{"quantity": "life:Trait_Tumbling", "of": "Doer"}])
    assert life.problems() == []


def test_a_friend_on_another_phone_can_teach_a_trick() -> None:
    """What a guest does well can be seen on a visit, so it reaches a pet here as it would from one that lives here."""
    seen = [e for e in reach(real()).exposures if e.signal == "Signal_TumblingSeen" and e.scene.kind("Self") == "Creature"]
    assert {"Guest", "Creature"} <= {e.scene.kind("Doer") for e in seen}


# ---- What is learned from praise, played by the page with the samples' own numbers ----

PRAISED, HAND = "Dimension_Praised", "Action_RaiseHand"


def a_room(*names: str) -> tuple[Room, dict[str, Pet]]:
    room = Room(real(), caretakers={"Owner", "Stranger"})
    return room, {name: room.add(name) for name in names}


def asked(room: Room, who: str, by: str = "Owner", does: str = "Tumble", glad: str | None = "Praise", alone: bool = False) -> None:
    """Somebody raises a hand, a pet does something because of that, and somebody may be glad of it."""
    room.do("RaiseHand", by, 2, other=who)
    room.do(does, who, 10, other=None if alone else by, sign=(HAND, by))
    if glad:
        room.do(glad, by, 10, other=who, **({"thing": "a ball", "how_well": 1.0} if glad == "PlayCatch" else {}))
    room.rest(room.now + 10 * MINUTE)


def test_a_trick_is_done_for_whoever_is_glad_of_it() -> None:
    room, pets = a_room("Pip")
    for _ in range(12):
        asked(room, "Pip")
        asked(room, "Pip", by="Stranger", glad=None)
    owner, stranger = (pets["Pip"].expects_of_answer(PRAISED, "Action_Tumble", (HAND, who)) for who in ("Owner", "Stranger"))
    assert owner > stranger > 0, "and a little of it for anybody who raises a hand"


def test_doing_a_trick_never_praises_itself() -> None:
    """Rolling about delights it. That is no praise, and nobody it was done for was glad."""
    room, pets = a_room("Pip")
    before = pets["Pip"].levels["State_Delight"]
    room.do("Tumble", "Pip", 20, other="Owner", sign=(HAND, "Owner"))
    assert pets["Pip"].levels["State_Delight"] > before
    for _ in range(20):
        asked(room, "Pip", glad=None)
    assert pets["Pip"].expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Owner")) == 0


@pytest.mark.parametrize(("does", "alone"), [("Hop", True), ("Investigate", True), ("Tumble", False), ("Romp", False)])
def test_whatever_it_does_can_become_a_trick(does: str, alone: bool) -> None:
    """No action has to say so, and one done alone can be one as well."""
    room, pets = a_room("Pip")
    for _ in range(12):
        asked(room, "Pip", does=does, alone=alone)
    assert pets["Pip"].expects_of_answer(PRAISED, f"Action_{does}", (HAND, "Owner")) > 0.1


def test_a_game_can_be_what_it_does_it_for() -> None:
    """What it does it for is whatever delights it, from whom it did it for. Nothing says that it must be praise."""
    room, pets = a_room("Pip")
    for _ in range(12):
        asked(room, "Pip", glad="PlayCatch")
    assert pets["Pip"].expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Owner")) > 0


def test_who_wasn_t_asked_and_is_glad_all_the_same_teaches_nothing_about_that_sign() -> None:
    room, pets = a_room("Pip")
    for _ in range(12):
        room.do("RaiseHand", "Stranger", 2, other="Pip")
        room.do("Tumble", "Pip", 10, other="Stranger", sign=(HAND, "Stranger"))
        room.do("Praise", "Owner", 10, other="Pip")
        room.rest(room.now + 10 * MINUTE)
    assert pets["Pip"].expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Stranger")) == 0


def test_a_young_one_learns_a_trick_by_watching_it_praised() -> None:
    """As the story of the old trick has it: Pip sees Moss do it on a sign every day and be praised. Wren is never there."""
    room, pets = a_room("Moss", "Pip")
    elsewhere, others = a_room("Wren")
    pets["Moss"].levels["Trait_Tumbling"] = 0.9
    for _ in range(14):
        asked(room, "Moss")
        for place, asleep in ((room, ("Moss", "Pip")), (elsewhere, ("Wren",))):
            place.rest(place.now + 14 * HOUR)
            place.rest(place.now + 10 * HOUR, asleep=asleep)
    pip, wren = pets["Pip"], others["Wren"]
    seen, never = (one.expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Owner")) for one in (pip, wren))
    assert seen > 0.05 > never == 0
    assert pip.expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Stranger")) > 0, "and what a raised hand asks for, whoever raises it"
    assert pip.levels["Trait_Tumbling"] > wren.levels["Trait_Tumbling"], "it has also got better at it by looking on"
    assert not pip.relations and room.now > 12 * DAY


@pytest.mark.parametrize(
    ("does", "since", "until", "now_in", "noticed"),
    [
        ("Sleep", 100, 900, "Room", False),
        ("Sleep", 100, 500, "Room", False),
        ("Sleep", 501, 900, "Room", True),
        ("Romp", 100, 900, "Room", True),
        ("Romp", 100, 900, "Garden", False),
    ],
    ids=["asleep all through", "woken by it", "fell asleep after it", "busy but awake", "gone elsewhere since"],
)
def test_who_was_asleep_as_a_hand_went_up_has_ignored_nobody(does: str, since: int, until: int, now_in: str, noticed: bool) -> None:
    """Told afterwards, as the page has it, by what an occurrence keeps and where the pet is now. The hand goes up at 500 in the room, and
    comes down at 503. Where anybody else was then nobody has saved, so nothing may ask for it."""
    assert not {"happensIn", "seenIn"} & set(real().classes["StateLevels"].fields) and "startSecond" in real().classes["Occurrence"].fields
    kept = set(real().classes["Occurrence"].fields)

    def occurrence(action: str, began: int, ended: int) -> dict[str, object]:
        says = {"event": f"Action_{action}", "startSecond": began, "second": ended, "outcome": "Completed"}
        return {key: value for key, value in says.items() if key in kept}

    sign, own = occurrence("RaiseHand", 500, 503), occurrence(does, since, until)
    under_way = int(own["startSecond"]) <= int(sign["startSecond"]) <= int(own["second"])
    dulled = under_way and real().entry(str(own["event"]))["dullsNoticing"] > 0
    assert (now_in == "Room" and not dulled) == noticed


def test_nobody_learns_a_trick_in_their_sleep() -> None:
    felt = []
    for asleep in (False, True):
        room, pets = a_room("Moss", "Pip")
        for _ in range(10):
            pets["Pip"].doing = "Action_Sleep" if asleep else None
            asked(room, "Moss")
        felt.append(pets["Pip"].evidence(PRAISED, "Action_Tumble", sign=(HAND, "Owner"))[0])
    awake, sleeping = felt
    assert awake > 3 * sleeping


def test_nobody_does_a_trick_for_praise_without_a_sign() -> None:
    """No action hopes for it, so wanting to please draws it to nothing but an answer. Nor does it come to expect praise of a person."""
    o = real()
    answering = {d.name for d in o.all("DimensionDefinition") if "Answer" in d["credits"]}
    assert answering == {PRAISED} and [drive.name for drive in o.all("DriveDefinition") if drive["seeks"] in answering]
    assert not [action.name for action in o.all("ActionDefinition") for hope in action["hopes"] if hope["seeks"] in answering]
    room, pets = a_room("Pip")
    for _ in range(12):
        asked(room, "Pip")
    about = {(cue, sign) for dimension, cue, _, sign in pets["Pip"].learned if dimension == PRAISED}
    assert about == {("Action_Tumble", (HAND, "Owner")), ("Action_Tumble", (HAND, None))}


def test_a_trick_done_alone_is_learned_like_one_in_front_of_somebody() -> None:
    learned = []
    for alone in (False, True):
        room, pets = a_room("Pip")
        for _ in range(12):
            asked(room, "Pip", alone=alone)
        learned.append(pets["Pip"].expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Owner")))
    assert learned[0] == pytest.approx(learned[1]) and learned[0] > 0.1


def test_what_came_of_an_answer_can_be_told_from_the_save_alone() -> None:
    """The activity is over and its occurrence is forgotten after some hours, so the trace itself has to say what was done."""
    traces = real().classes["Traces"].fields["traces"]
    assert traces.identified_by == ("dimension", "source"), "a signal isn't there in every one, so it can't tell them apart"
    assert "action" in real().classes["Trace"].fields


def test_praise_in_the_very_step_of_a_trick_counts_for_it() -> None:
    """Learning first notes what was done, and then what came of it."""
    room, pets = a_room("Pip")
    room.do("RaiseHand", "Owner", 2, other="Pip")
    pip = pets["Pip"]
    room.answer(pip, real().entry("Action_Tumble"), None, (HAND, "Owner"), 1)
    room.do("Praise", "Owner", 1, other="Pip")
    assert pip.expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Owner")) > 0


def test_whoever_only_comes_in_for_the_praise_learns_nothing_of_the_trick() -> None:
    learned = {}
    for comes in ("for all of it", "for the praise", "never"):
        room, pets = a_room("Moss", "Pip")
        for _ in range(10):
            room.elsewhere = set() if comes == "for all of it" else {"Pip"}
            room.do("RaiseHand", "Owner", 2, other="Moss")
            room.do("Tumble", "Moss", 10, other="Owner", sign=(HAND, "Owner"))
            room.elsewhere = {"Pip"} if comes == "never" else set()
            room.do("Praise", "Owner", 10, other="Moss")
            room.rest(room.now + 10 * MINUTE)
        learned[comes] = pets["Pip"].expects_of_answer(PRAISED, "Action_Tumble", (HAND, "Owner"))
    assert learned["for all of it"] > 0.05 and learned["for the praise"] == learned["never"] == 0


# ---- What is expected of an answer, as docs/SIMULATION.md has it ----


def expected(evidence: dict[str | None, float], signer: str, half: float = 0.4, share: float = 0.4) -> float:
    """e(this signer) + (1 - c(this signer)) g e(anybody). Nothing here ever speaks against an answer, so both e and c are E / (E + K)."""

    def sure(whose: str | None) -> float:
        return evidence.get(whose, 0.0) / (evidence.get(whose, 0.0) + half)

    return sure(signer) + (1 - sure(signer)) * share * sure(None)


def test_what_one_person_asks_for_counts_more_with_them_than_with_anybody() -> None:
    chance = random.Random(6)
    for _ in range(200):
        evidence: dict[str | None, float] = {}
        for _ in range(chance.randint(1, 40)):
            amount = chance.uniform(0.01, 0.2)
            for whose in ("owner", None):  # to whoever gave the sign, and in full to anybody's
                evidence[whose] = evidence.get(whose, 0.0) + amount
        assert 0 < expected(evidence, "stranger") < expected(evidence, "owner") < 1
        assert expected(evidence, "stranger", share=0) == 0, "and a kind that never generalizes does it for nobody else"
