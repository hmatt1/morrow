"""Things by hand (section 8): what is laid down, thrown or taken is noticed, and the blanket comes off.

How many of sixteen go for an apple, and how soon, is in CHANGES.md.
"""

from __future__ import annotations

from typing import Any

import pytest

from simulation.choosing import Mind
from simulation.numbers import DAY, HOUR, MINUTE
from simulation.players import App, habits
from simulation.rules import Look, day_of
from simulation.stepper import rules_of
from simulation.stories import handle_for
from simulation.world import WORLD

JULY = day_of("2026-07-05") * DAY + 8 * HOUR


class Hands:
    """A pet that is awake, its player, and a hand that moves things."""

    def __init__(self, seed: int = 5, pets: int = 1) -> None:
        self.app = App.begin(rules_of(), seed, {**habits()["start"], "createdAt": JULY}, pets)
        self.t, self.pet, self.owner = self.app.t, self.app.pets()[0], self.app.life.world.ids("Caretaker")[0]
        # A newborn can't eat by itself, so it has been there for three days.
        self.t["Hatching"][self.pet] = {**self.t["Hatching"][self.pet], "hatchedSecond": -3 * DAY}
        self.app.life.world.changed("Hatching", self.pet)
        self.now = 0
        self.wait(2 * HOUR)
        while self.asleep():
            self.levels(Tiredness=0.0)
            self.wait(MINUTE)
        self.app.ask({"comes": self.owner, "location": {"inPlace": self.here()}}, self.now)
        self.wait(MINUTE)

    def wait(self, seconds: int) -> None:
        self.now += seconds
        self.app.life.advance(self.now)

    def doing(self) -> dict[str, Any]:
        return self.t["CurrentActivity"][self.pet] or {}

    def asleep(self) -> bool:
        return bool(self.doing()) and rules_of().book[self.doing()["action"]]["dullsNoticing"] > 0.0

    def here(self) -> int:
        return self.app.life.world.place_of(self.pet)

    def levels(self, **levels: float) -> None:
        self.t["StateLevels"][self.pet] = {**self.t["StateLevels"][self.pet], **{f"State_{name}": level for name, level in levels.items()}}

    def thing(self, kind: str) -> int:
        return max(one for one in self.app.life.world.alive("Thing") if self.t["ThingKind"][one] == f"ThingKind_{kind}")

    def moves(self, thing: int, **where: int) -> None:
        self.app.ask({"movesThing": thing, "location": where}, self.now)
        self.wait(1)

    def lays_down(self, kind: str) -> int:
        self.app.ask({"addsThing": f"ThingKind_{kind}", "location": {"inPlace": self.here()}}, self.now)
        self.wait(1)
        return self.thing(kind)

    def busy_with(self, action: str, **roles: int) -> None:
        """It begins something, whatever it had in mind."""
        self.t["CurrentIntent"][self.pet] = {"action": action, "participants": {"doer": self.pet, **roles}, "settleSecond": self.now}
        self.app.ask({"comes": self.owner, "location": {"inPlace": self.here()}}, self.now)
        self.wait(1)
        assert self.doing()["action"] == action

    def done_by_hand(self) -> list[dict[str, Any]]:
        return [one for one in self.t["Occurrences"][WORLD].values() if rules_of().book[one["event"]].get("byHand")]

    def drawn_to(self, action: str, **roles: int) -> float:
        mind = Mind(handle_for(self.app.life, "System_Deciding", self.now), rules_of(), self.now, self.pet)
        return mind.inclination(rules_of().book[action], {"doer": self.pet, **roles})

    def left_behind(self, action: str) -> list[dict[str, Any]]:
        return [one for one in self.t["AfterEffects"][WORLD].values() if one["action"] == action]


# ---- Laid down ----


def test_what_is_laid_down_makes_it_think_again_and_what_it_hopes_for_draws_it() -> None:
    for_food = 0
    for seed in range(5, 11):
        hands = Hands(seed)
        hands.levels(Energy=0.3, Tiredness=0.1, Warmth=0.7)
        hands.busy_with("Action_LieAbout")
        apple = hands.lays_down("Apple")
        hands.wait(29)
        over = [one for one in hands.t["Occurrences"][WORLD].values() if one["event"] == "Action_Eat"]
        for_food += any(one["participants"]["thing"] == apple for one in over) or hands.doing().get("action") == "Action_Eat"
    assert for_food >= 4, "most hungry ones are there within half a minute, though they lay there"


def test_somebody_asleep_notices_nothing() -> None:
    hands = Hands()
    hands.levels(Tiredness=0.9, Energy=0.6)
    hands.busy_with("Action_Sleep", place=hands.here())
    asleep = hands.doing()["serial"]
    hands.lays_down("Apple")
    hands.wait(MINUTE)
    assert hands.doing()["serial"] == asleep


def test_it_counts_for_a_minute_and_by_who_laid_it_down() -> None:
    hands = Hands()
    hands.levels(Energy=0.4, Tiredness=0.1)
    apple = hands.lays_down("Apple")
    (laid,) = [one for one in hands.done_by_hand() if one["participants"]["thing"] == apple]
    assert laid["participants"]["doer"] == hands.owner and laid["happensIn"] == hands.here() and laid["outcome"] == "Completed"
    if hands.app.t["Gone"][apple] is not None:
        pytest.skip("it is gone already")
    at_once = hands.drawn_to("Action_Eat", thing=apple)
    hands.t["Impressions"][hands.pet][hands.owner, "Dimension_Comforting", "Lived", False, None, None] = {
        **{"cue": hands.owner, "dimension": "Dimension_Comforting", "how": "Lived", "asPartner": False, "sign": None, "signer": None},
        **{"goodFading": 0.0, "goodLasting": 0.0, "badFading": 5.0, "badLasting": 0.0, "lastSecond": hands.now},
    }
    look = Look(rules_of(), handle_for(hands.app.life, "System_Deciding", hands.now), hands.now)
    assert look.expects(hands.pet, rules_of().dimensions["Dimension_Comforting"], hands.owner) < -0.5
    assert hands.drawn_to("Action_Eat", thing=apple) < at_once - 0.3, "food from a feared hand is looked at twice"


def test_whatever_is_brought_has_the_id_it_would_have_had() -> None:
    hands = Hands()
    for kind in ("Apple", "Cheese"):
        hands.app.ask({"addsThing": f"ThingKind_{kind}", "location": {"inPlace": hands.here()}}, hands.now)
    hands.wait(1)
    assert hands.thing("Cheese") == hands.thing("Apple") + 1


# ---- In a hand, and taken ----


def test_what_is_in_a_hand_is_nobody_elses() -> None:
    hands = Hands()
    ball = hands.thing("Ball")
    hands.moves(ball, inPlace=hands.here())
    hands.levels(Tiredness=0.1, Energy=0.9)
    hands.busy_with("Action_Push", thing=ball)
    hands.moves(ball, heldBy=hands.owner)
    assert hands.doing().get("participants", {}).get("thing") != ball, "it had that, and has it no more"
    mind = Mind(handle_for(hands.app.life, "System_Deciding", hands.now), rules_of(), hands.now, hands.pet)
    assert all(ball not in roles.values() for _, roles, _ in mind.candidates())
    hands.moves(ball, inPlace=hands.here())
    mind = Mind(handle_for(hands.app.life, "System_Deciding", hands.now), rules_of(), hands.now, hands.pet)
    assert any(roles.get("thing") == ball for _, roles, _ in mind.candidates())


@pytest.mark.parametrize("how", ["into the hand", "somewhere else", "out of the world"])
def test_being_robbed_is_minded_a_little(how: str) -> None:
    hands = Hands()
    hands.levels(Energy=0.3, Tiredness=0.1, Stress=0.1)
    apple = hands.lays_down("Apple")
    hands.busy_with("Action_Eat", thing=apple)
    others = [place for place in hands.app.life.world.ids("Place") if place != hands.here()]
    before = hands.t["StateLevels"][hands.pet]["State_Stress"]
    if how == "out of the world":
        hands.app.ask({"removesThing": apple}, hands.now)
        hands.wait(1)
    else:
        hands.moves(apple, **({"heldBy": hands.owner} if how == "into the hand" else {"inPlace": others[0]}))
    taken = [one for one in hands.done_by_hand() if one["participants"].get("other") == hands.pet]
    assert len(taken) == 1 and taken[0]["participants"] == {"doer": hands.owner, "thing": apple, "other": hands.pet}
    assert any(one["receiver"] == hands.pet for one in hands.left_behind(taken[0]["event"]))
    hands.wait(20)
    assert before + 0.005 < hands.t["StateLevels"][hands.pet]["State_Stress"] < before + 0.1


def test_what_is_only_moved_robs_nobody() -> None:
    hands = Hands()
    ball = hands.thing("Ball")
    hands.busy_with("Action_LieAbout")
    hands.moves(ball, inPlace=hands.here())
    (moved,) = [one for one in hands.done_by_hand() if one["participants"]["thing"] == ball and one["second"] == hands.now - 1]
    assert rules_of().book[moved["event"]]["byHand"] == "LaysDown"


# ---- The blanket ----


def wrapped(hands: Hands) -> int:
    blanket = hands.thing("Blanket")
    hands.app.ask({"action": "Action_WrapUp", "participants": {"doer": hands.owner, "other": hands.pet, "thing": blanket}}, hands.now)
    hands.app.ask({"stops": hands.owner}, hands.now + 20)
    hands.wait(21)
    assert hands.t["Whereabouts"][blanket]["heldBy"] == hands.pet and hands.left_behind("Action_WrapUp")
    return blanket


def test_it_warms_while_it_is_on_and_stays_on_while_somebody_rests() -> None:
    hands = Hands()
    hands.levels(Warmth=0.5, Tiredness=0.3, Energy=0.8)
    blanket = wrapped(hands)
    hands.busy_with("Action_LieAbout")
    assert hands.t["Whereabouts"][blanket].get("heldBy") == hands.pet and hands.left_behind("Action_WrapUp")
    hands.busy_with("Action_Hop")
    assert hands.t["Whereabouts"][blanket] == {"inPlace": hands.here()} and not hands.left_behind("Action_WrapUp")


def test_it_can_be_put_off_or_taken_off() -> None:
    hands = Hands()
    blanket = wrapped(hands)
    hands.busy_with("Action_PutOff", thing=blanket)
    assert not hands.left_behind("Action_WrapUp") and hands.t["Whereabouts"][blanket] == {"inPlace": hands.here()}
    hands = Hands()
    blanket = wrapped(hands)
    hands.moves(blanket, heldBy=hands.owner)
    assert not hands.left_behind("Action_WrapUp"), "the warmth goes with it"
    assert hands.done_by_hand()[-1]["participants"]["other"] == hands.pet
