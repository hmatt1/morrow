"""A tap is something that happens to it: nine spots, and what it makes of each (section 8, A tap)."""

from __future__ import annotations

from typing import Any

import pytest

from simulation.numbers import DAY, HOUR, MINUTE
from simulation.players import App, habits
from simulation.rules import Look, day_of
from simulation.stepper import rules_of
from simulation.stories import handle_for
from simulation.world import WORLD

JULY = day_of("2026-07-05") * DAY + 8 * HOUR
TAPS = [e["@name"] for e in rules_of().book.all("ActionDefinition") if any(one["signal"] == "Signal_LightTouch" for one in e["emits"])]
LEANS, SHIES = "Action_LeanIn", "Action_ShyAway"


class Finger:
    """A pet that lies there, awake, and a finger."""

    def __init__(self, seed: int, **genes: float) -> None:
        self.app = App.begin(rules_of(), seed, {**habits()["start"], "createdAt": JULY})
        self.t, self.pet, self.owner = self.app.t, self.app.pets()[0], self.app.life.world.ids("Caretaker")[0]
        self.now = 0
        self.wait(HOUR)
        for name, level in genes.items():
            self.has(f"Gene_{name}", level)
        self.levels(Tiredness=0.1, Energy=0.8, Warmth=0.7, Stress=0.1, Sulking=0.0, Patience=1.0)
        self.does("Action_LieAbout")

    def wait(self, seconds: int) -> None:
        self.now += seconds
        self.app.life.advance(self.now)

    def has(self, gene: str, level: float) -> None:
        for one in self.t["Genome"][self.pet].values():
            for block in one["blocks"]:
                for allele in block["alleles"]:
                    if allele["gene"] == gene:
                        allele["level"] = level
        rules_of()._genes.clear()

    def levels(self, **levels: float) -> None:
        self.t["StateLevels"][self.pet] = {**self.t["StateLevels"][self.pet], **{f"State_{name}": level for name, level in levels.items()}}

    def state(self, name: str) -> float:
        level: float = self.t["StateLevels"][self.pet][f"State_{name}"]
        return level

    def does(self, action: str, since: int = 10) -> None:
        """It is in the middle of something, whatever it had in mind."""
        doing = {"serial": self.app.life.world.serial(), "action": action, "participants": {"doer": self.pet}}
        times = {"startSecond": self.now - since, "endSecond": self.now + 2 * HOUR}
        if action == "Action_Sleep":
            doing["participants"]["place"] = self.app.life.world.place_of(self.pet)
        self.t["CurrentIntent"][self.pet] = None
        self.t["CurrentActivity"][self.pet] = {**doing, **times, "sign": None, "signer": None, "firstAfter": None, "howWell": None}

    def taps(self, spot: str, wait: int = 2) -> None:
        self.app.ask({"action": spot, "participants": {"doer": self.owner, "other": self.pet}}, self.now)
        self.wait(wait)

    def felt(self, signal: str) -> float:
        look = Look(rules_of(), handle_for(self.app.life, "System_Deciding", self.now), self.now)
        return look.quantity(self.pet, signal) or 0.0

    def answers(self, sign: str) -> list[str]:
        """What it has done because of that sign."""
        over = [one["event"] for one in self.t["Occurrences"][WORLD].values() if one["participants"].get("doer") == self.pet]
        doing: dict[str, Any] = self.t["CurrentActivity"][self.pet] or {}
        return [*over, *([doing["action"]] if doing.get("sign") == sign else [])]


def test_there_are_nine_spots_and_each_is_a_sign() -> None:
    assert len(TAPS) == 9 and all(rules_of().book[one]["answeredWithinSeconds"] for one in TAPS)


def test_genes_say_which_spot_it_likes() -> None:
    likes, dislikes = (Finger(5, MuscleGrowth=level, CoatGrowth=1.0 - level) for level in (0.9, 0.1))
    for finger, back, ear in ((likes, 0.81, 0.01), (dislikes, 0.01, 0.81)):
        finger.taps("Action_TapBack", 1)
        assert finger.felt("Signal_PleasantTap") == pytest.approx(back, abs=0.02)
        assert finger.felt("Signal_UnpleasantTap") == pytest.approx((1.0 - back**0.5) ** 2, abs=0.02)
        finger.wait(5 * HOUR)
        finger.levels(Patience=1.0, Sulking=0.0)
        finger.taps("Action_TapEar", 1)
        assert finger.felt("Signal_PleasantTap") == pytest.approx(ear, abs=0.02)


def test_it_leans_in_where_it_likes_that_and_draws_back_where_it_does_not() -> None:
    for level, mostly, hardly in ((0.9, LEANS, SHIES), (0.1, SHIES, LEANS)):
        did = []
        for seed in range(5, 13):
            finger = Finger(seed, MuscleGrowth=level)
            finger.taps("Action_TapBack", 4)
            did += finger.answers("Action_TapBack")
        assert did.count(mostly) >= 5 and did.count(hardly) <= 1, (level, did)


def test_too_many_in_a_row_are_too_many_and_that_is_forgotten() -> None:
    finger = Finger(6, MuscleGrowth=0.9)
    finger.taps("Action_TapBack", 1)
    first, before = finger.felt("Signal_PleasantTap"), finger.state("Stress")
    for _ in range(30):
        finger.taps("Action_TapBack")
    assert finger.felt("Signal_PleasantTap") < 0.2 * first and finger.felt("Signal_UnpleasantTap") > 0.5
    assert finger.state("Sulking") > 0.1 and finger.state("Stress") < before + 0.05, "it sulks, and fears nobody"
    finger.wait(HOUR)
    assert finger.state("Patience") > 0.9


def test_a_tap_wakes_somebody_who_has_slept_a_while() -> None:
    for since, wakes in ((40 * MINUTE, True), (5 * MINUTE, False)):
        finger = Finger(7)
        finger.levels(Tiredness=0.6)
        finger.does("Action_Sleep", since)
        asleep = finger.t["CurrentActivity"][finger.pet]["serial"]
        finger.taps("Action_TapNose", 5)
        assert ((finger.t["CurrentActivity"][finger.pet] or {}).get("serial") != asleep) == wakes


def test_what_it_expects_of_an_answer_is_learned_by_spot_and_by_person() -> None:
    finger = Finger(8, MuscleGrowth=0.95)
    praised = rules_of().dimensions["Dimension_Praised"]
    for _ in range(6):
        finger.levels(Patience=1.0, Sulking=0.0, Delight=0.0)
        finger.does("Action_LieAbout")
        finger.taps("Action_TapBack", 1)
        intent = {"action": LEANS, "participants": {"doer": finger.pet, "other": finger.owner}, "settleSecond": finger.now}
        finger.t["CurrentIntent"][finger.pet] = {**intent, "sign": "Action_TapBack", "signer": finger.owner}
        finger.taps("Action_Praise", 5)
        finger.wait(20 * MINUTE)
    look = Look(rules_of(), handle_for(finger.app.life, "System_Deciding", finger.now), finger.now)
    back, tail = (look.expects_of_answer(finger.pet, praised, LEANS, spot, finger.owner) for spot in ("Action_TapBack", "Action_TapTail"))
    assert back > 0.1 and back > tail
