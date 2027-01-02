"""A call carries, coming answers it, and whoever is fond of somebody goes along (section 8).

Everything happens in Wind country, whose places are joined by ways.
"""

from __future__ import annotations

from typing import Any

from simulation.choosing import Mind
from simulation.numbers import DAY, HOUR, MINUTE
from simulation.players import App, habits
from simulation.rules import Look, day_of
from simulation.stepper import rules_of
from simulation.stories import handle_for
from simulation.world import WORLD

JULY = day_of("2026-07-05") * DAY + 8 * HOUR
CALL, COME, ALONG, TURN = "Action_Call", "Action_ComeWhenCalled", "Action_GoAlong", "Action_TurnItsHead"


class Country:
    """A pet that is awake in one place, and its player in another."""

    def __init__(self, seed: int, pet: str = "Thicket", player: str = "Clearing", pets: int = 1) -> None:
        self.app = App.begin(rules_of(), seed, {**habits()["start"], "createdAt": JULY}, pets)
        self.t, self.pet, self.owner = self.app.t, self.app.pets()[0], self.app.life.world.ids("Caretaker")[0]
        self.now = 0
        self.wait(HOUR)
        while self.asleep():
            self.levels(Tiredness=0.0)
            self.wait(MINUTE)
        self.levels(Tiredness=0.1, Energy=0.8, Warmth=0.7, Stress=0.1, Sulking=0.0, Attentiveness=1.0)
        self.t["Whereabouts"][self.pet] = {"inPlace": self.place(pet)}
        self.app.life.world.changed("Whereabouts", self.pet)
        self.rests()
        self.goes(player)

    def wait(self, seconds: int) -> None:
        self.now += seconds
        self.app.life.advance(self.now)

    def goes(self, player: str) -> None:
        self.app.ask({"comes": self.owner, "location": {"inPlace": self.place(player)}}, self.now)
        self.wait(1)

    def rests(self) -> None:
        """It lies there, and goes on with that until something happens that concerns it."""
        lies = {"serial": self.app.life.world.serial(), "action": "Action_LieAbout", "participants": {"doer": self.pet}}
        since = {"startSecond": self.now - 10, "endSecond": self.now + 40 * MINUTE}
        self.t["CurrentIntent"][self.pet] = None
        self.t["CurrentActivity"][self.pet] = {**lies, **since, "sign": None, "signer": None, "firstAfter": None, "howWell": None}

    def place(self, kind: str) -> int:
        return next(one for one in self.app.life.world.ids("Place") if self.t["PlaceKind"][one] == f"PlaceKind_{kind}")

    def where(self, who: int) -> int | None:
        return self.app.life.world.place_of(who)

    def doing(self, who: int | None = None) -> dict[str, Any]:
        return self.t["CurrentActivity"][who or self.pet] or {}

    def asleep(self) -> bool:
        return bool(self.doing()) and rules_of().book[self.doing()["action"]]["dullsNoticing"] > 0.0

    def levels(self, **levels: float) -> None:
        self.t["StateLevels"][self.pet] = {**self.t["StateLevels"][self.pet], **{f"State_{name}": level for name, level in levels.items()}}

    def trusts(self, level: float) -> None:
        self.t["TraitLevels"][self.pet] = {**self.t["TraitLevels"][self.pet], "Trait_Trustfulness": level}

    def is_fond(self) -> None:
        """It has met its player, and expects much comfort of them, firsthand."""
        about = {"cue": self.owner, "dimension": "Dimension_Comforting", "how": "Lived", "asPartner": True, "sign": None, "signer": None}
        evidence = {"goodFading": 0.0, "goodLasting": 9.0, "badFading": 0.0, "badLasting": 0.0, "lastSecond": self.now}
        self.t["Impressions"][self.pet][self.owner, "Dimension_Comforting", "Lived", True, None, None] = {**about, **evidence}
        met = {"withWhom": self.owner, "metSecond": 0, "localDay": "2026-07-05", "apartSecond": self.now, "togetherSecond": self.now}
        relations = self.t["Relations"][self.pet]
        self.t["Relations"][self.pet] = {**relations, self.owner: {**met, **relations.get(self.owner, {})}}

    def calls(self, whom: int | None = None) -> None:
        self.app.ask({"action": CALL, "participants": {"doer": self.owner, "other": whom or self.pet}}, self.now)
        self.wait(1)

    def could_do(self) -> list[tuple[str, int | None]]:
        mind = Mind(handle_for(self.app.life, "System_Deciding", self.now), rules_of(), self.now, self.pet)
        return [(e["@name"], roles.get("other")) for e, roles, _ in mind.candidates()]

    def walked_on(self) -> float | None:
        look = Look(rules_of(), handle_for(self.app.life, "System_Deciding", self.now), self.now)
        return look.reading(self.pet, "Reading_WalkedOn", self.owner)

    def began(self, action: str) -> bool:
        over = (one["event"] for one in self.t["Occurrences"][WORLD].values() if one["participants"].get("doer") == self.pet)
        return action in over or self.doing().get("action") == action


# ---- Calling ----


def test_a_call_is_heard_from_another_place_and_moves_nobody() -> None:
    country = Country(5)
    country.calls()
    assert country.where(country.owner) == country.place("Clearing") and country.where(country.pet) == country.place("Thicket")
    (called,) = [one for one in (country.doing(country.owner),) if one.get("action") == CALL]
    assert any(one["source"] == called["serial"] for one in country.t["Exposures"][country.pet]), "it hears that it is meant"
    country.wait(5)
    over = [one["outcome"] for one in country.t["Occurrences"][WORLD].values() if one["event"] == CALL]
    assert over == ["Completed"]


def test_whoever_trusts_comes_from_another_place_though_the_call_is_long_over() -> None:
    came = 0
    for seed in range(5, 13):
        country = Country(seed)
        country.trusts(0.95)
        country.calls()
        country.wait(2 * MINUTE)
        if country.began(COME):
            came += 1
            (last,) = [one for one in country.t["Occurrences"][WORLD].values() if one["event"] == COME][:1] or [country.doing()]
            assert last["participants"]["other"] == country.owner and last.get("outcome") != "Failed"
            assert country.where(country.owner) == country.place("Clearing")
    assert came >= 4


def test_on_the_first_evening_most_come_soon_and_all_show_that_they_have_heard() -> None:
    """Nobody has taught it anything yet. It was held for a minute, and a little later it is called from another place."""
    came = heard = 0
    for seed in range(5, 17):
        country = Country(seed, player="Thicket")
        country.app.ask({"action": "Action_Cuddle", "participants": {"doer": country.owner, "other": country.pet}}, country.now)
        country.app.ask({"stops": country.owner}, country.now + MINUTE)
        country.wait(5 * MINUTE)
        country.levels(Tiredness=0.3)
        apart = next(one for one in ("Clearing", "Thicket") if country.place(one) != country.where(country.pet))
        country.app.ask({"goes": country.owner}, country.now)  # so that nobody goes along
        country.wait(1)
        country.goes(apart)
        country.calls()
        country.wait(35)
        came += country.began(COME)
        heard += country.began(COME) or country.began(TURN)
    assert came >= 7 and heard >= 11


def test_a_grown_one_thinks_twice_about_a_stranger_and_a_newborn_does_not() -> None:
    """After a while it is drawn less to whoever it hardly knows than to somebody it knows. In its first hours that is all one."""
    drawn = {}
    for days in (0, 30):
        for knows in (False, True):
            country = Country(5)
            hatched = country.t["Hatching"][country.pet]
            country.t["Hatching"][country.pet] = {**hatched, "hatchedSecond": hatched["hatchedSecond"] - days * DAY}
            known = {"familiarWith": country.owner, "known": 1.0 if knows else 0.0, "lastSecond": country.now}
            country.t["Familiarity"][country.pet] = {**country.t["Familiarity"][country.pet], country.owner: known}
            country.calls()
            mind = Mind(handle_for(country.app.life, "System_Deciding", country.now), rules_of(), country.now, country.pet)
            e, roles = next((e, roles) for e, roles, _ in mind.candidates() if e["@name"] == COME)
            drawn[days, knows] = mind.inclination(e, roles, mind.sign())
    assert drawn[30, True] - drawn[30, False] > 0.4 > abs(drawn[0, True] - drawn[0, False])


def test_whoever_is_on_its_way_to_something_else_hears_a_call() -> None:
    came = 0
    for seed in range(5, 13):
        country = Country(seed)
        country.trusts(0.95)
        way = {"doer": country.pet, "place": country.place("Tarn")}
        country.t["CurrentIntent"][country.pet] = {"action": "Action_Wander", "participants": way, "settleSecond": country.now + 15}
        country.calls()
        country.wait(35)
        came += country.began(COME)
    assert came >= 6


def test_nobody_gives_the_same_answer_twice() -> None:
    country = Country(6)
    country.calls()
    country.wait(1)
    sign = (
        next(one["startSecond"] for one in country.t["Occurrences"][WORLD].values() if one["event"] == CALL)
        if not country.doing(country.owner)
        else country.doing(country.owner)["startSecond"]
    )
    country.t["CurrentActivity"][country.pet] = None
    assert TURN in dict(country.could_do()), "it can look up from wherever it is"
    serial = country.app.life.world.serial()
    roles = {"doer": country.pet, "other": country.owner}
    looked = {"serial": serial, "event": TURN, "participants": roles, "startSecond": sign, "second": country.now, "outcome": "Completed"}
    country.t["Occurrences"][WORLD] = {**country.t["Occurrences"][WORLD], serial: {**looked, "happensIn": country.place("Thicket")}}
    assert TURN not in dict(country.could_do()) and COME in dict(country.could_do())


def test_it_can_come_only_when_it_was_called_itself_and_not_long_after() -> None:
    country = Country(6, pets=2)
    assert COME not in dict(country.could_do())
    other = country.app.pets()[1]
    country.calls(other)
    country.wait(3)
    assert COME not in dict(country.could_do()), "it is called by its name"
    country.calls()
    assert (COME, country.owner) in country.could_do()
    country.wait(rules_of().book[CALL]["answeredWithinSeconds"] + 1)
    assert COME not in dict(country.could_do())


def test_without_a_way_whoever_calls_is_put_where_it_is() -> None:
    country = Country(7)
    world = country.app.life.world
    country.t["Passages"][WORLD] = {key: {**one, "openness": 0.0} for key, one in country.t["Passages"][WORLD].items()}
    world.changed("Passages", WORLD)
    country.calls()
    assert country.where(country.owner) == country.where(country.pet) == country.place("Thicket")


# ---- Going along ----


def test_whoever_is_fond_of_somebody_goes_along_and_a_stranger_stays() -> None:
    went = {True: 0, False: 0}
    for fond in went:
        for seed in range(5, 13):
            country = Country(seed, pet="Clearing")
            if fond:
                country.is_fond()
            country.wait(5)
            assert (country.walked_on() or 0.0) == 0.0, "they are still here"
            country.goes("Thicket")
            assert ((country.walked_on() or 0.0) > 0.5) == fond
            country.wait(MINUTE)
            went[fond] += country.began(ALONG)
    assert went[True] >= 4 and went[False] <= 2


def test_nobody_has_walked_on_who_is_far_away_or_was_left_behind() -> None:
    country = Country(8, pet="Clearing")
    country.is_fond()
    country.wait(5)
    country.goes("Thicket")
    last = country.t["Sightings"][country.pet][None, country.owner]["lastSecond"]
    assert (country.walked_on() or 0.0) > 0.5
    country.rests()
    country.t["CurrentActivity"][country.pet]["startSecond"] = last
    assert country.walked_on() == 0.0, "then it was the one that went"
    country.t["CurrentActivity"][country.pet] = None
    country.app.ask({"goes": country.owner}, country.now)
    country.wait(1)
    assert country.walked_on() == 0.0, "and out of the world there is nowhere to go to"


def test_who_sleeps_sleeps_on() -> None:
    country = Country(9, pet="Clearing")
    country.is_fond()
    country.levels(Tiredness=0.9)
    bed = {"doer": country.pet, "place": country.place("Clearing")}
    country.t["CurrentIntent"][country.pet] = {"action": "Action_Sleep", "participants": bed, "settleSecond": country.now}
    country.goes("Clearing")
    assert country.asleep()
    country.wait(2 * MINUTE)
    country.goes("Thicket")
    country.wait(MINUTE)
    assert country.asleep() and not country.began(ALONG)
