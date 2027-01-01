"""Days of a life with visits of two to four minutes, twice a day, by the page's formulas and the samples' own numbers: being fed and
staying well, being missed, holding that against somebody and forgiving them."""

from __future__ import annotations

import itertools
import math
from collections.abc import Callable
from statistics import mean

import pytest
from conftest import real
from lives import Home
from living import DAY, HOUR, MINUTE, Between, Felt, Pet, Room

HELD_AGAINST = "Dimension_Constant"
type Visit = Callable[[Room, str], None]


def lasts(action: str) -> float:
    """How long something takes that isn't done for its own sake: what the rules say, and not what would be enough."""
    return real().entry(f"Action_{action}")["longestSeconds"]


def meal() -> tuple[str, float]:
    """A meal as an act of a player, in minutes."""
    return "SpoonFeed", lasts("SpoonFeed") / MINUTE


def three_minutes(room: Room, who: str = "Owner") -> None:
    """As little as somebody can come for: a meal, and being held for a moment."""
    room.do("SpoonFeed", who, lasts("SpoonFeed"), other="Pip")
    room.do("Cuddle", who, 1.5 * MINUTE, other="Pip")


def five_minutes(room: Room, who: str = "Owner") -> None:
    room.do("SpoonFeed", who, lasts("SpoonFeed"), other="Pip")
    room.do("Cuddle", who, 2 * MINUTE, other="Pip")
    room.do("PlayCatch", who, MINUTE, other="Pip", thing="a ball")


def played_with(room: Room, who: str = "Owner") -> None:
    """Fed and played with, and never held."""
    room.do("SpoonFeed", who, lasts("SpoonFeed"), other="Pip")
    room.do("PlayCatch", who, 2 * MINUTE, other="Pip", thing="a ball")


def held(room: Room, who: str = "Owner") -> None:
    """Fed and held, and never played with."""
    room.do("SpoonFeed", who, lasts("SpoonFeed"), other="Pip")
    room.do("Cuddle", who, 3.5 * MINUTE, other="Pip")


def talked_to(room: Room, who: str = "Owner") -> None:
    """Fed, played with, and told a few times how good that was."""
    room.do("SpoonFeed", who, lasts("SpoonFeed"), other="Pip")
    room.do("PlayCatch", who, 2 * MINUTE, other="Pip", thing="a ball")
    for _ in range(3):
        room.do("Praise", who, lasts("Praise"), other="Pip")


def only_a_meal(room: Room, who: str = "Sitter") -> None:
    room.do("SpoonFeed", who, lasts("SpoonFeed"), other="Pip")


def a_long_evening(room: Room, who: str = "Owner") -> None:
    """All that one act can be: held for as long as anybody ever is."""
    only_a_meal(room, who)
    room.do("Cuddle", who, real().entry("Action_Cuddle")["longestSeconds"], other="Pip")


SHORT = {"three minutes": three_minutes, "five minutes": five_minutes}
HABITS = {**SHORT, "play": played_with, "holding it": held, "a few words": talked_to}
BOTH = pytest.mark.parametrize("visit", HABITS.values(), ids=HABITS.keys())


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


EVERYWHERE = [(home.name, place) for home in real().all("HomeKindDefinition") for place in home["opensWith"]]


@pytest.mark.parametrize("new_year", SEASONS.values(), ids=SEASONS.keys())
@pytest.mark.parametrize(("home", "place"), EVERYWHERE)
def test_nobody_falls_ill_of_a_night_wherever_it_lay_down(home: str, place: str, new_year: float) -> None:
    """Its player sleeps for nine hours. Newborn or grown, thin coated or not, it wakes when it gets cold and goes where it is warmer."""
    for age, coat, seed in itertools.product((0, 30), (0.0, 0.2, 0.7), range(3)):
        there = Home(real(), now=22 * HOUR, home=home, new_year=new_year, seed=seed)
        pip = there.join("Pip", age, place)
        pip.levels |= {"Trait_CoatThickness": coat, "State_Tiredness": 0.7}
        there.begin(real().entry("Action_Sleep"), {"Doer": "Pip"}, 8 * HOUR)
        there.until(there.now + 9 * HOUR)
        assert pip.fell_ill == [], (age, coat, seed)


def household(home: str, pets: int, missed: int | None = 1, seed: int = 0) -> Home:
    """Three days of so many grown pets of one home, and of somebody who comes twice a day to each, but for one day."""
    there = Home(real(), now=7 * HOUR, home=home, new_year=120, seed=seed)
    for number in range(pets):
        there.join(f"pet {number}", 20)
    acts = (meal(), ("Cuddle", 1.5))
    there.days(3, lambda d: [] if d == missed else [(7.5, acts, "Owner"), (19, acts, "Owner")])
    return there


def quarrels(there: Home) -> list[float]:
    return [when for when, _, action in there.did if action == "Action_Quarrel"]


@pytest.mark.parametrize("seed", range(2))
@pytest.mark.parametrize(("home", "pets"), [("HomeKind_Burrow", 2), ("HomeKind_Wilds", 1), ("HomeKind_Wilds", 6), ("HomeKind_Cottage", 3)])
def test_a_missed_day_makes_nobody_ill_however_much_they_run_about(home: str, pets: int, seed: int) -> None:
    """Also six in the wild. Two in the burrow don't even quarrel then."""
    there = household(home, pets, seed=seed)
    assert [pet.fell_ill for pet in there.pets.values()] == [[]] * pets
    assert pets > 2 or not quarrels(there)


@pytest.mark.parametrize(("home", "pets"), [("HomeKind_Burrow", 4), ("HomeKind_Wilds", 8)])
def test_a_crowd_gets_on_its_nerves_and_quarrels_come_before_wounds(home: str, pets: int) -> None:
    """With good care that can be seen and nothing worse. Once a day is missed they quarrel, long before the first is badly hurt. Fewer of
    them in the same places are calm again."""

    def upset(there: Home) -> float:
        return mean(pet.levels["State_Stress"] for pet in there.pets.values())

    cared_for, left, fewer = household(home, pets, None), household(home, pets), household(home, pets // 2, None)
    assert upset(cared_for) > upset(fewer) + 0.1 and upset(fewer) < 0.2
    assert not any(pet.fell_ill for pet in cared_for.pets.values())
    hurt = [when for pet in left.pets.values() for name, when in pet.fell_ill if name == "Illness_Wounds"]
    assert quarrels(left) and min(hurt, default=math.inf) > quarrels(left)[0] + 2 * HOUR and not left.died


# ---- Whole lives, by players of different habits ----

MEAL, HUG, GAME = meal(), ("Cuddle", 2), ("PlayCatch", 2)


def life(days: int, *acts: tuple[str, float], hours: tuple[float, ...] = (7.5, 19), helps: bool = True, **genes: float) -> tuple[Home, Pet]:
    """A life in the wild from its first day on, which began late in the autumn."""
    there = Home(real(), now=7 * HOUR, home="HomeKind_Wilds", new_year=330, seed=4)
    pip = there.join("Pip", **genes)
    for number in range(days):
        for hour in hours:
            there.until(number * DAY + hour * HOUR)
            there.visit(acts, helps=helps)
        there.until((number + 1) * DAY)
    return there, pip


@pytest.mark.parametrize("acts", [(MEAL, HUG), (MEAL, GAME)], ids=["holds it", "plays"])
def test_whoever_was_born_shy_comes_to_trust_somebody_kind(acts: tuple) -> None:
    """Nature shows as it grows up. Good care used to be outweighed by it for life, so that a shy pet ended up trusting nobody."""
    young, grown = (life(days, *acts, Sociability=0.1, StressReactivity=0.9)[1].levels["Trait_Trustfulness"] for days in (14, 40))
    assert young < grown and grown > real().entry("Trait_Trustfulness")["startingLevel"]


def test_what_a_pet_does_all_day_does_not_make_all_of_them_alike() -> None:
    """Every one of them used to be as strong, as curious and as good at rolling over as can be within days."""
    grown = {
        level: life(20, MEAL, HUG, **{g.name.removeprefix("Gene_"): level for g in real().all("GeneDefinition")})[1]
        for level in (0.1, 0.5, 0.9)
    }
    for trait in ("Trait_Curiosity", "Trait_MuscleStrength", "Trait_Trustfulness", "Trait_BodySize"):
        weak, middling, strong = (pet.levels[trait] for pet in grown.values())
        assert weak + 0.05 < middling < strong - 0.05 and middling < 0.9, trait
    assert grown[0.5].levels["Trait_Tumbling"] < 0.9


@pytest.mark.parametrize("hour", [7.5, 12.5, 19])
def test_one_proper_visit_a_day_keeps_it_well(hour: float) -> None:
    there, pip = life(20, MEAL, HUG, hours=(hour,))
    assert not [name for name, _ in pip.fell_ill if real().entry(name)["fatalAfterHours"]] and pip.expects("Dimension_Fun", "Owner") > 0.2


def test_whoever_sees_that_it_starves_and_does_not_feed_it_loses_it() -> None:
    """Also when they play with it every day. Danger is real, and there was time."""
    there, pip = life(8, GAME, helps=False)
    illness, when = there.died["Pip"]
    seen = there.seen["Pip", illness]
    assert illness == "Illness_Starvation" and when - seen >= real().entry(illness)["rescueHours"] * HOUR
    assert pip.levels["State_Hunger"] > 0.8, "and it could be seen all the while"


def test_nobody_is_feared_for_nursing_it_through_a_cold() -> None:
    """A player who only ever plays with it, and gives it medicine twice a day for three days."""
    room, pip = at_home(played_with)
    for _ in range(3):
        day(room, *(lambda room, who: (played_with(room, who), room.do("GiveMedicine", who, lasts("GiveMedicine"), other="Pip")),) * 2)
    held_by_them = Felt("", 0, {"Doer": "Owner", "Other": "Pip"}, "Action_Cuddle")
    feared, calmed = (real().entry(f"Influence_{name}OnStress") for name in ("FearedTouch", "Touch"))
    assert feared["strength"] * pip.scaled(feared["scaledBy"], held_by_them) < -calmed["strength"], "being held still calms it"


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
    turned = next(i for i, one in enumerate(seen) if one > 0)
    assert 5 <= turned + 1 <= days + 4, "the third or fourth day of visits makes up for five days, whatever they are"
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
    assert 0 < visits["long evenings"] < visits["five minutes"] <= visits["three minutes"]


@BOTH
def test_no_single_evening_makes_up_for_five_days(visit: Visit) -> None:
    """However long it is, and whatever the pet is used to. It takes some days off, and there are more to come."""
    room, pip = at_home(visit)
    left(room, 5)
    day(room, a_long_evening)
    assert pip.expects(HELD_AGAINST, "Owner") < 0
    seen = back(room, pip, 6, visit)
    assert seen[0] < 0 < seen[-1]


@BOTH
def test_a_missed_day_is_felt_a_little_and_held_against_nobody(visit: Visit) -> None:
    room, pip = at_home(visit)
    usual = pip.levels["State_Longing"]
    left(room, 1)
    room.rest(room.now + HOUR / 2)
    assert usual + 0.05 < pip.levels["State_Longing"] < 0.7
    assert min(back(room, pip, 4, visit)) > 0 and pip.levels["State_Sulking"] < 0.05


@BOTH
def test_a_weekend_costs_something_that_is_made_up_for_in_a_day_or_two(visit: Visit) -> None:
    room, pip = at_home(visit)
    before = pip.expects(HELD_AGAINST, "Owner")
    left(room, 2)
    seen = back(room, pip, 5, visit)
    assert seen[0] < before and seen[3] > 0


def test_whoever_is_only_ever_fed_can_be_seen_to_be_lonely() -> None:
    """From its first day on, when there is nobody yet whom it could miss."""
    room, pip = at_home(only_a_meal, 20)
    assert pip.level("Reading_Missing", "Owner") == 0 and pip.levels["State_Longing"] > 0.4
    for visit in HABITS.values():
        assert at_home(visit, 20)[1].levels["State_Longing"] < 0.25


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
