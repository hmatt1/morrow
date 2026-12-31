"""Being missed, holding that against somebody and forgiving them, day by day, by the page's formulas and the samples' own numbers."""

from __future__ import annotations

from collections.abc import Callable

import pytest
from conftest import real
from living import DAY, HOUR, MINUTE, Felt, Pet, Room

HELD_AGAINST = "Dimension_Constant"


def day(room: Room, *evening: str, action: str = "Cuddle", minutes: int = 30, look: Callable[[], object] | None = None) -> None:
    """One day of Pip's, from six in the morning on. A sitter feeds it, and in the evening some hold it, one after another."""
    begins = room.now
    for hour in (2, 7, 12):
        room.rest(begins + hour * HOUR)
        room.do("SpoonFeed", "Sitter", 4 * MINUTE, other="Pip")
    room.rest(begins + 14 * HOUR)
    for who in evening:
        room.do(action, who, minutes * MINUTE, other="Pip")
    if look:
        look()
    room.rest(begins + 16 * HOUR)
    room.rest(begins + DAY, asleep=("Pip",))


def at_home(evenings: int = 30, *who: str) -> tuple[Room, Pet]:
    """Pip, grown, after so many days on which these held it every evening."""
    room = Room(real(), caretakers={"Owner", "Rowan", "Sitter"})
    pip = room.add("Pip")
    for _ in range(evenings):
        day(room, *(who or ("Owner",)))
    return room, pip


def left(room: Room, days: int) -> None:
    for _ in range(days):
        day(room)


def back(room: Room, pip: Pet, evenings: int, who: str = "Owner", action: str = "Cuddle", minutes: int = 30) -> list[float]:
    """What Pip expects of somebody's staying, after each of so many evenings they spend with it again."""
    seen: list[float] = []
    for _ in range(evenings):
        day(room, who, action=action, minutes=minutes, look=lambda: seen.append(pip.expects(HELD_AGAINST, who)))
    return seen


# ---- A week away ----


def test_a_week_away_is_held_against_them_and_a_week_of_evenings_makes_up_for_it() -> None:
    room, pip = at_home()
    left(room, 6)
    assert pip.levels["State_Longing"] > 0.5, "it shows that it misses them"
    seen = back(room, pip, 7)
    assert pip.levels["State_Sulking"] < 0.05, "and by the end of the week nothing of that shows any more"
    assert seen[0] < 0, "one evening doesn't forgive"
    assert seen[-1] > 0, "an evening together each day does"
    assert all(later > sooner for sooner, later in zip(seen, seen[1:])), "and each of them counts, the second and the sixth too"


def test_it_sulks_when_they_are_back_and_that_can_be_seen() -> None:
    room, pip = at_home()
    left(room, 6)
    room.rest(room.now + 14 * HOUR)
    before = pip.levels["State_Sulking"]
    room.do("Cuddle", "Owner", 30 * MINUTE, other="Pip")
    assert before < 0.05 < 0.4 < pip.levels["State_Sulking"]


def test_a_holiday_is_made_up_for_within_a_few_days_of_ordinary_care() -> None:
    room, pip = at_home()
    left(room, 5)
    assert back(room, pip, 5)[-1] > 0
    room, pip = at_home()
    left(room, 1)
    assert min(back(room, pip, 2)) > 0, "and somebody who missed an evening has nothing to make up for"


def test_being_played_with_makes_up_for_it_as_well() -> None:
    room, pip = at_home()
    left(room, 6)
    assert back(room, pip, 1)[-1] < 0
    seen = back(room, pip, 6, action="PlayCatch", minutes=15)
    assert seen[-1] > 0 and all(later > sooner for sooner, later in zip(seen, seen[1:]))


def test_whoever_fed_it_meanwhile_is_blamed_for_nothing_and_each_is_forgiven_alone() -> None:
    room, pip = at_home(30, "Owner", "Rowan")
    left(room, 6)
    day(room, "Owner", "Rowan")
    owner, rowan, sitter = (pip.expects(HELD_AGAINST, who) for who in ("Owner", "Rowan", "Sitter"))
    assert owner < 0 and rowan < 0 <= sitter, "it holds it against each of the two, and not against whoever fed it"
    assert back(room, pip, 7)[-1] > max(0, pip.expects(HELD_AGAINST, "Rowan")), "Rowan has only been back once"


def test_nudging_somebody_who_is_not_playing_is_not_having_been_with_them() -> None:
    """Else a pet could end its own longing alone, or hold against its owner what it did by itself."""
    room, pip = at_home()
    left(room, 6)
    missed, met, before = pip.level("Reading_Missing", "Owner"), pip.relations["Owner"], pip.expects(HELD_AGAINST, "Owner")
    for action in ("RunToMeet", "SnuggleUp", "BringForComfort", "Tumble"):
        room.do(action, "Pip", MINUTE, other="Owner")
    assert pip.relations["Owner"] == met and pip.level("Reading_Missing", "Owner") == pytest.approx(missed, rel=0.01)
    assert pip.expects(HELD_AGAINST, "Owner") == pytest.approx(before, abs=1e-3)
    room.do("Cuddle", "Owner", MINUTE, other="Pip")
    assert pip.relations["Owner"][1] == room.now


# ---- Whoever of the two began ----


def test_a_reunion_of_two_pets_is_felt_the_same_whoever_of_them_began() -> None:
    felt = []
    for doer, other in (("Pip", "Moss"), ("Moss", "Pip")):
        room = Room(real())
        pip, moss = room.add("Pip"), room.add("Moss")
        for day_ in range(24):  # they romp every morning, and then one of them is elsewhere for a while
            room.do("Romp", "Pip", 15 * MINUTE, other="Moss") if day_ < 16 else None
            room.rest(room.now + 14 * HOUR)
            room.rest(room.now + 10 * HOUR, asleep=("Pip", "Moss"))
        room.do("Romp", doer, 15 * MINUTE, other=other)
        felt.append([one.expects(HELD_AGAINST, whom) for one, whom in ((pip, "Moss"), (moss, "Pip"))])
        assert min(pip.levels["State_Sulking"], moss.levels["State_Sulking"]) > 0.01
    assert felt[0] == pytest.approx(felt[1]) and felt[0][0] == pytest.approx(felt[0][1])


def test_a_partner_calms_it_whoever_of_the_two_began() -> None:
    room = Room(real())
    pip = room.add("Pip")
    room.add("Moss")
    pip.relations["Moss"], pip.bonds["Moss"] = (0.0, 0.0), 0.0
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
    pip.relations["Fern"] = (0.0, 0.0)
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
    months = [missing(full + 30 * month, 5, lasting=3) for month in range(13)]
    assert all(later < sooner for sooner, later in zip(months, months[1:])), "it eases from the first month on"
    assert months[0] > 0.8 and months[3] < 0.3 and months[12] < 0.01


def test_the_bond_of_early_days_stays_and_only_stops_hurting_every_day() -> None:
    room = Room(real())
    pip = room.add("Pip")
    pip.relations["Fern"] = (0.0, 0.0)
    for name in ("Dimension_Comforting", "Dimension_Fun"):
        pip.add(real().entry(name), "Fern", 3, firsthand=True)
    pip.learned["Dimension_Comforting", "Fern", True, None].lasting_good = 1.0
    room.now = 720 * DAY
    assert (pip.level("Reading_Missing", "Fern") or 0) < 0.01
    remembers = real().entry("Happening_DayOfLoss")["onlyWhen"]
    assert pip.passes(remembers, Felt("", 0, {"Doer": "Pip", "Other": "Fern"}, "Happening_DayOfLoss")), "the day still reminds it of them"
