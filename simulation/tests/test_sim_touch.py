"""What one touches in the country: who goes and sees, who looks up, who starts, and who goes on (section 8)."""

from __future__ import annotations

from simulation.numbers import HOUR, MINUTE
from simulation.stepper import rules_of
from simulation.tests.test_sim_taps import Finger

KINDS = ["Action_TouchSounds", "Action_TouchFalls", "Action_TouchFlees"]
GOES, LOOKS, STARTS = "Action_GoAndSee", "Action_LookUp", "Action_Flinch"


def somebody(seed: int, curious: float, trusting: float, nerves: float, tired: float = 0.1) -> Finger:
    finger = Finger(seed, StressReactivity=nerves)
    traits = {"Trait_Curiosity": curious, "Trait_Trustfulness": trusting}
    finger.t["TraitLevels"][finger.pet] = {**finger.t["TraitLevels"][finger.pet], **traits}
    finger.levels(Tiredness=tired, Wonder=1.0)
    return finger


def touches(finger: Finger, what: str, wait: int = 4) -> None:
    place = finger.app.life.world.place_of(finger.pet)
    finger.app.ask({"comes": finger.owner, "location": {"inPlace": place}}, finger.now)
    finger.app.ask({"action": what, "participants": {"doer": finger.owner, "place": place}}, finger.now)
    finger.wait(wait)


def answers(what: str, **like: float) -> list[str]:
    """What eight of them do because of it."""
    found = []
    for seed in range(5, 13):
        finger = somebody(seed, **like)
        touches(finger, what)
        found += [one for one in finger.answers(what) if one in (GOES, LOOKS, STARTS)]
    return found


def test_nobody_takes_it_for_just_being_there() -> None:
    """Somebody who does nothing is known by an action without any role, and so is what is called up in a country."""
    assert all(rules_of().book[one]["involves"] == ["Place"] for one in KINDS)


def test_the_curious_go_and_see() -> None:
    for what in KINDS:
        assert answers(what, curious=0.95, trusting=0.9, nerves=0.1).count(GOES) >= 5, what


def test_the_wary_look_up_or_start() -> None:
    did = answers("Action_TouchFlees", curious=0.1, trusting=0.05, nerves=0.9)
    assert did.count(LOOKS) + did.count(STARTS) >= 5 and did.count(GOES) <= 1 and did.count(STARTS) >= 1


def test_the_tired_and_the_sleeping_go_on() -> None:
    assert len(answers("Action_TouchSounds", curious=0.6, trusting=0.6, nerves=0.3, tired=0.95)) <= 2
    finger = somebody(7, curious=0.95, trusting=0.9, nerves=0.9, tired=0.6)
    finger.does("Action_Sleep", 40 * MINUTE)
    asleep = finger.t["CurrentActivity"][finger.pet]["serial"]
    touches(finger, "Action_TouchFlees")
    assert finger.t["CurrentActivity"][finger.pet]["serial"] == asleep


def test_what_happens_often_is_soon_nothing_new() -> None:
    finger = somebody(8, curious=0.95, trusting=0.5, nerves=0.5)
    before = finger.state("Stress")
    for _ in range(8):
        touches(finger, "Action_TouchFalls", 10)
    assert finger.state("Wonder") < 0.2 and finger.state("Stress") < before + 0.05
    finger.wait(4 * HOUR)
    assert finger.state("Wonder") > 0.95


def test_who_is_somewhere_else_hears_nothing() -> None:
    finger = somebody(9, curious=0.95, trusting=0.9, nerves=0.9)
    here = finger.app.life.world.place_of(finger.pet)
    other = next(one for one in finger.app.life.world.ids("Place") if one != here)
    finger.app.ask({"comes": finger.owner, "location": {"inPlace": other}}, finger.now)
    finger.wait(1)
    finger.does("Action_LieAbout")
    finger.app.ask({"action": "Action_TouchFlees", "participants": {"doer": finger.owner, "place": other}}, finger.now)
    finger.wait(5)
    assert finger.felt("Signal_WorldStirs") == 0.0 and finger.answers("Action_TouchFlees")[-1:] not in ([GOES], [LOOKS], [STARTS])
