"""Days of a life with visits of three to five minutes, twice a day, by the page's formulas and the samples' own numbers: being fed and
staying well, being missed, holding that against somebody and forgiving them."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from conftest import real
from living import DAY, HOUR, MINUTE, Between, Felt, Pet, Room

HELD_AGAINST = "Dimension_Constant"
type Visit = Callable[[Room, str], None]


def three_minutes(room: Room, who: str = "Owner") -> None:
    """As little as somebody can come for: a meal, and being held for a moment."""
    room.do("SpoonFeed", who, 1.5 * MINUTE, other="Pip")
    room.do("Cuddle", who, 1.5 * MINUTE, other="Pip")


def five_minutes(room: Room, who: str = "Owner") -> None:
    room.do("SpoonFeed", who, 2 * MINUTE, other="Pip")
    room.do("Cuddle", who, 2 * MINUTE, other="Pip")
    room.do("PlayCatch", who, MINUTE, other="Pip", thing="a ball")


def only_a_meal(room: Room, who: str = "Sitter") -> None:
    room.do("SpoonFeed", who, 2 * MINUTE, other="Pip")


def a_long_evening(room: Room, who: str = "Owner") -> None:
    """All that one act can be: held for as long as anybody ever is."""
    only_a_meal(room, who)
    room.do("Cuddle", who, real().entry("Action_Cuddle")["longestSeconds"], other="Pip")


SHORT = {"three minutes": three_minutes, "five minutes": five_minutes}
BOTH = pytest.mark.parametrize("visit", SHORT.values(), ids=SHORT.keys())


def day(room: Room, *visits: Visit, who: str = "Owner", look: Callable[[], object] | None = None) -> None:
    """One day of Pip's, from seven in the morning on: visits at half past seven and at seven in the evening, and nine hours of sleep."""
    begins = room.now
    for hour, visit in zip((0.5, 12), visits):
        room.rest(begins + hour * HOUR)
        visit(room, who)
        if look:
            look()
    room.rest(begins + 15 * HOUR)
    room.rest(begins + DAY, asleep=("Pip",))


def at_home(visit: Visit, days: int = 25, place: str | None = None, new_year: float = 0) -> tuple[Room, Pet]:
    """Pip, after its first weeks with somebody who comes twice a day."""
    room = Room(real(), caretakers={"Owner", "Rowan", "Sitter"}, now=7 * HOUR, place=place, new_year=new_year)
    pip = room.add("Pip", 0)
    for _ in range(days):
        day(room, visit, visit)
    return room, pip


def left(room: Room, days: int, minded: bool = True) -> None:
    for _ in range(days):
        day(room, *((only_a_meal, only_a_meal) if minded else ()), who="Sitter")


def back(room: Room, pip: Pet, visits: int, visit: Visit, who: str = "Owner") -> list[float]:
    """What Pip expects of somebody's staying, after each of so many ordinary visits."""
    seen: list[float] = []
    while len(seen) < visits:
        day(room, visit, visit, who=who, look=lambda: seen.append(pip.expects(HELD_AGAINST, who)))
    return seen[:visits]


# ---- Danger is real, and a few minutes are enough ----

SEASONS = {"in January": 14.0, "in July": 195.0}


@BOTH
@pytest.mark.parametrize("new_year", SEASONS.values(), ids=SEASONS.keys())
def test_whoever_comes_twice_a_day_for_a_few_minutes_has_a_healthy_pet(visit: Visit, new_year: float) -> None:
    """From its first day until it is grown and beyond."""
    room, pip = at_home(visit, 40, place="PlaceKind_Den", new_year=new_year)
    assert [name for name, _ in pip.fell_ill if real().entry(name)["fatalAfterHours"] is not None] == []
    assert pip.levels["State_Hunger"] < 0.1 and pip.levels["State_Stress"] < 0.3 and pip.levels["State_Sulking"] < 0.05
    assert pip.levels["Trait_Trustfulness"] > real().entry("Trait_Trustfulness")["startingLevel"], "and it comes to trust them"


def alone(pip: Pet, hours: float) -> None:
    """Nobody comes. It sleeps at night."""
    room, until = pip.room, pip.room.now + hours * HOUR
    while room.now < until - 1:
        wake = room.now // DAY * DAY + 7 * HOUR + (DAY if room.now % DAY >= 7 * HOUR else 0)
        sleeps = room.now // DAY * DAY + 22 * HOUR
        if 7 * HOUR <= room.now % DAY < 22 * HOUR:
            room.rest(min(until, sleeps))
        else:
            room.rest(min(until, wake), asleep=("Pip",))


@BOTH
def test_a_day_without_care_shows_and_two_make_it_ill(visit: Visit) -> None:
    room, pip = at_home(visit)
    room.now = room.now // DAY * DAY + 19 * HOUR  # as somebody leaves in the evening
    visit(room, "Owner")
    gone = room.now
    alone(pip, 11)
    assert pip.levels["State_Hunger"] < 0.05, "a night is nothing"
    alone(pip, 15)
    assert pip.levels["State_Hunger"] > 0.4 and not pip.ailments, "after a day it can plainly be seen, and is nothing worse"
    alone(pip, 10)
    assert not pip.ailments, "somebody who had to leave out a whole day comes back to a hungry pet and not to an ill one"
    alone(pip, 24)
    onset = next(when for name, when in pip.fell_ill if name == "Illness_Starvation")
    assert 36 * HOUR < onset - gone < 60 * HOUR


def test_one_meal_saves_it_and_there_is_always_time_for_that() -> None:
    room, pip = at_home(five_minutes)
    alone(pip, 90)
    assert "Illness_Starvation" in pip.ailments
    only_a_meal(room, "Owner")
    assert "Illness_Starvation" not in pip.ailments
    for illness in (i for i in real().all("IllnessDefinition") if i["fatalAfterHours"] is not None):
        assert illness["rescueHours"] >= 24, illness.name


# ---- Days away ----


@BOTH
@pytest.mark.parametrize("days", [5, 6])
def test_days_away_can_be_seen_at_once_and_a_few_days_of_visits_make_up_for_them(visit: Visit, days: int) -> None:
    room, pip = at_home(visit)
    left(room, days)
    assert pip.levels["State_Longing"] > 0.7, "it looks out for them before they have done anything"
    seen = back(room, pip, 10, visit)
    assert seen[0] < 0 and seen[1] < 0, "neither one visit nor a day makes up for that"
    assert seen[-1] > 0, "and before five days are over it has"
    turned = next(i for i, one in enumerate(seen) if one > 0)
    assert all(later > sooner for sooner, later in zip(seen[2:], seen[3:])), "each visit counts, the third and the sixth too"
    assert all(one > 0 for one in seen[turned:]) and pip.levels["State_Sulking"] < 0.05


FIRST = {
    "a meal": lambda room: None,
    "medicine": lambda room: room.do("GiveMedicine", "Owner", MINUTE, other="Pip"),
    "a raised hand": lambda room: room.do("RaiseHand", "Owner", 3, other="Pip"),
    "kind words": lambda room: room.do("Praise", "Owner", 10, other="Pip"),
    "being held": lambda room: room.do("Cuddle", "Owner", 20, other="Pip"),
}


@BOTH
@pytest.mark.parametrize("first", FIRST.values(), ids=FIRST.keys())
def test_no_short_act_ends_a_week_apart(visit: Visit, first: Callable[[Room], object]) -> None:
    """Whatever somebody does first, the reunion is still to come."""
    room, pip = at_home(visit)
    left(room, 6)
    room.rest(room.now + HOUR / 2)
    first(room)
    assert (pip.level("Reading_Missing", "Owner") or 0) > 0.3 and pip.levels["State_Longing"] > 0.6
    visit(room, "Owner")
    assert pip.expects(HELD_AGAINST, "Owner") < 0
    room.rest(room.now + 20 * MINUTE)
    assert pip.levels["State_Sulking"] > 0.4


@pytest.mark.parametrize("days", [5, 6])
def test_no_single_act_makes_up_for_all_of_it_and_more_of_them_do_so_sooner(days: int) -> None:
    visits = {}
    for how, visit in {**SHORT, "long evenings": a_long_evening}.items():
        room, pip = at_home(five_minutes)
        left(room, days)
        seen = back(room, pip, 10, visit)
        visits[how] = next(i for i, one in enumerate(seen) if one > 0)
    assert 0 < visits["long evenings"] < visits["five minutes"] < visits["three minutes"]


@BOTH
def test_a_missed_day_is_felt_a_little_and_held_against_nobody(visit: Visit) -> None:
    room, pip = at_home(visit)
    usual = pip.levels["State_Longing"]
    left(room, 1)
    room.rest(room.now + HOUR / 2)
    assert usual + 0.05 < pip.levels["State_Longing"] < 0.5
    assert min(back(room, pip, 4, visit)) > 0 and pip.levels["State_Sulking"] < 0.05


@BOTH
def test_a_weekend_costs_something_that_is_made_up_for_in_a_day_or_two(visit: Visit) -> None:
    room, pip = at_home(visit)
    before = pip.expects(HELD_AGAINST, "Owner")
    left(room, 2)
    seen = back(room, pip, 5, visit)
    assert seen[0] < before and seen[-1] > 0


def test_a_pet_that_is_only_fed_misses_company() -> None:
    """Also when it is its owner who feeds it: being together is time with company in it."""
    room, pip = at_home(five_minutes)
    for _ in range(10):
        day(room, only_a_meal, only_a_meal)
    assert (pip.level("Reading_Missing", "Owner") or 0) > 0.3 and pip.levels["State_Longing"] > 0.4
    assert not pip.fell_ill


@BOTH
def test_whoever_fed_it_meanwhile_is_blamed_for_nothing_and_each_is_forgiven_alone(visit: Visit) -> None:
    def both(room: Room, _: str) -> None:
        visit(room, "Owner")
        visit(room, "Rowan")

    room, pip = at_home(both)
    left(room, 5)
    day(room, both, both)
    owner, rowan, sitter = (pip.expects(HELD_AGAINST, who) for who in ("Owner", "Rowan", "Sitter"))
    assert owner < 0 and rowan < 0 <= sitter, "it holds it against each of the two, and not against whoever fed it"
    assert back(room, pip, 8, visit)[-1] > max(0, pip.expects(HELD_AGAINST, "Rowan")), "Rowan has only been back for a day"


# ---- Whom it is with ----


def test_nudging_somebody_who_is_not_playing_is_not_having_been_with_them() -> None:
    """Else a pet could end its own longing alone, hold against its owner what it did by itself, or come to love them for it."""
    room, pip = at_home(five_minutes)
    left(room, 6)
    dimensions = [d.name for d in real().all("DimensionDefinition")]
    apart = pip.relations["Owner"].apart
    before = {name: pip.evidence(name, "Owner") for name in dimensions}
    pip.levels["State_Stress"] = 0.6
    for action in ("RunToMeet", "SnuggleUp", "BringForComfort", "Tumble"):
        room.do(action, "Pip", MINUTE, other="Owner")
    assert pip.relations["Owner"].apart == apart
    for name in dimensions:
        assert pip.evidence(name, "Owner") == pytest.approx(before[name], abs=1e-3), f"{name}: nobody was with it"
    room.do("Cuddle", "Owner", MINUTE, other="Pip")
    assert pip.relations["Owner"].together == room.now and pip.relations["Owner"].apart > apart
    assert pip.evidence("Dimension_Comforting", "Owner")[0] > before["Dimension_Comforting"][0]


def test_time_apart_is_made_up_for_bit_by_bit_and_never_in_advance() -> None:
    made_up = real().entry("Signal_Company")["makesUpForHours"]
    room = Room(real())
    pip = room.add("Pip")
    pip.relations["Owner"] = Between(0.0, 0.0, 0.0)
    room.now = 10 * DAY
    room.do("Cuddle", "Owner", 2 * MINUTE, other="Pip")
    assert pip.relations["Owner"].apart == pytest.approx(2 * made_up * HOUR)
    room.do("Cuddle", "Owner", real().entry("Action_Cuddle")["longestSeconds"], other="Pip")
    assert pip.relations["Owner"].apart == pip.relations["Owner"].together == room.now, "nobody can be there in advance"


# ---- Whoever of the two began ----


def test_a_reunion_of_two_pets_is_felt_the_same_whoever_of_them_began() -> None:
    felt = []
    for doer, other in (("Pip", "Moss"), ("Moss", "Pip")):
        room = Room(real())
        pip, moss = room.add("Pip"), room.add("Moss")
        for day_ in range(24):  # they romp every morning, and then one of them is elsewhere for a while
            room.do("Romp", "Pip", 15 * MINUTE, other="Moss") if day_ < 18 else None
            room.rest(room.now + 14 * HOUR)
            room.rest(room.now + 10 * HOUR, asleep=("Pip", "Moss"))
        room.do("Romp", doer, 5 * MINUTE, other=other)
        felt.append([one.expects(HELD_AGAINST, whom) for one, whom in ((pip, "Moss"), (moss, "Pip"))])
        assert min(pip.levels["State_Sulking"], moss.levels["State_Sulking"]) > 0.01
    assert felt[0] == pytest.approx(felt[1]) and felt[0][0] == pytest.approx(felt[0][1])


def test_a_partner_calms_it_whoever_of_the_two_began() -> None:
    room = Room(real())
    pip = room.add("Pip")
    room.add("Moss")
    pip.relations["Moss"], pip.bonds["Moss"] = Between(), 0.0
    room.now = 40 * DAY
    push = real().entry("Influence_PartnerCompanyOnStress")
    for people in ({"Doer": "Pip", "Other": "Moss"}, {"Doer": "Moss", "Other": "Pip"}):
        assert pip.scaled(push["scaledBy"], Felt("Signal_Company", 1, people, "Action_Romp")) > 0
    assert pip.scaled(push["scaledBy"], Felt("Signal_Company", 1, {"Doer": "Owner", "Other": "Pip"}, "Action_Cuddle")) == 0


# ---- Grief becomes quiet ----


def missing(days: float, good: float, lasting: float = 0.0) -> float:
    """How much Pip misses somebody it hasn't seen for so many days, by what speaks for them and what of that never fades."""
    room = Room(real())
    pip = room.add("Pip")
    pip.relations["Fern"] = Between()
    pip.add(real().entry(real().entry("Reading_Missing")["reckonedFrom"]["caredFor"]), "Fern", good, firsthand=True)
    next(iter(pip.learned.values())).lasting_good = lasting
    room.now = days * DAY
    return pip.level("Reading_Missing", "Fern") or 0.0


def test_who_is_dear_is_missed_more_and_longer_and_a_stranger_never() -> None:
    full = real().entry("Reading_Missing")["fullAt"]
    for days in (1, 2, full):
        assert missing(days, 5) > missing(days, 0.3) > missing(days, 0) == 0
    assert missing(full, 5) > missing(1, 5)
    assert Room(real()).add("Pip").level("Reading_Missing", "Stranger") is None


def test_nobody_longs_for_ever_however_dear_they_were() -> None:
    """Also when what speaks for them never fades."""
    full = real().entry("Reading_Missing")["fullAt"]
    weeks = [missing(full + 7 * week, 5, lasting=3) for week in range(11)]
    assert all(later < sooner for sooner, later in zip(weeks, weeks[1:])), "it eases from the first week on"
    assert weeks[0] > 0.8 and weeks[3] < 0.3 and weeks[10] < 0.01


def test_the_bond_of_early_days_stays_and_only_stops_hurting_every_day() -> None:
    room = Room(real())
    pip = room.add("Pip")
    pip.relations["Fern"] = Between()
    for name in ("Dimension_Comforting", "Dimension_Fun"):
        pip.add(real().entry(name), "Fern", 3, firsthand=True)
    pip.learned["Dimension_Comforting", "Fern", True, None].lasting_good = 1.0
    room.now = 90 * DAY
    assert (pip.level("Reading_Missing", "Fern") or 0) < 0.01
    remembers = real().entry("Happening_DayOfLoss")["onlyWhen"]
    assert pip.passes(remembers, Felt("", 0, {"Doer": "Pip", "Other": "Fern"}, "Happening_DayOfLoss")), "the day still reminds it of them"
