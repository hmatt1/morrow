"""Skills that grow by doing and fade without it, and tricks that are done on somebody's sign."""

from __future__ import annotations

import random
from collections.abc import Callable

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import pushes, reach


def claimed(change: Callable[[dict], object], file: str = "raised-hand") -> Callable[[Copy], object]:
    """Changes what a story looks at when it asks how much somebody would be drawn to its trick."""

    def tell(told: dict[str, dict]) -> None:
        change(told["Story"]["must"][0]["inSomeWorld"][1]["more"])

    return lambda life: life.retell(file, tell)


def moss(**fields: object) -> Callable[[Copy], object]:
    return lambda life: life.retell("old-tricks", lambda told: told["Moss"]["impressions"].update(fields))


def unsigned(told: dict[str, dict]) -> None:
    del told["Moss"]["impressions"]["sign"]


BROKEN: dict[str, Case] = {
    "a sign that nobody can find the meaning of": Case(
        lambda c: c.set("Dimension_Praised", credits="Partner"),
        "Action_RaiseHand can be taken for a sign, but no dimension credits an Answer, so nobody finds out what for",
    ),
    "answers where there are no signs": Case(
        lambda c: c.set("Action_RaiseHand", answeredWithinSeconds=None),
        "Dimension_Praised credits an Answer, but nothing can be taken for a sign",
    ),
    "answers that nothing a creature does leads to": Case(
        # Being fed is nothing it does itself.
        lambda c: (
            c.set("Action_Eat", emits=[{"signal": "life:Signal_BeingEaten", "level": 1, "to": "Thing"}]),
            c.set("Dimension_Praised", delay={"signal": "life:Signal_Nourishment", "hours": 1, "creditHalfLifeHours": 1, "uneventful": 0}),
        ),
        "Dimension_Praised credits an Answer, but nothing a creature does itself leads to that",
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
    "a blanket as an answer": Case(moss(cue="life:Room"), "What answers a sign is an action, so an impression with a sign has an action"),
    "a trick it knows already": Case(
        lambda c: c.retell(
            "old-tricks", lambda told: told["Pip"].update(impressions={**told["Moss"]["impressions"], "lastSecond": 950 * 86400 - 60})
        ),
        "Pip starts with an impression of Action_Tumble",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


HONEST = {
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
        [(c.root / "ontology/samples/stories" / f"{file}.jsonld").unlink() for file in ("raised-hand", "old-tricks")],
        c.remove("Action_RaiseHand", "Action_Praise", "Action_Tumble", "Drive_Praise", "Dimension_Praised"),
        c.remove("Influence_PracticeOnTumbling", "Influence_TumblingSeenOnTumbling", "Influence_KindWordsOnDelight", "Trait_Tumbling"),
        c.remove("Signal_Tumbling", "Signal_TumblingSeen", "Signal_Performing", "Signal_KindWords", "Gene_Nimbleness"),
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
