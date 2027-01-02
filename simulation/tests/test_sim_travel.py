"""To another country together: whoever likes comes along, and whoever stays is where one left them (section 11)."""

from __future__ import annotations

import pytest

from simulation.choosing import Mind
from simulation.numbers import HOUR, MINUTE
from simulation.stepper import rules_of
from simulation.stories import handle_for
from simulation.tests.test_sim_calling import Country
from simulation.world import WORLD

ALONG, ABROAD = "Action_ComeAlong", "Snowfield"


def about_to_go(seed: int, fond: bool = True, **levels: float) -> Country:
    """Somebody is with their pet in Wind country, and there is a snow country as well."""
    country = Country(seed, pet="Clearing")
    if fond:
        country.is_fond()
    country.levels(**levels)
    country.app.ask({"establishes": "HomeKind_Snow"}, country.now)
    country.wait(5)
    return country


def home_of(country: Country, who: int) -> str:
    place = country.where(who)
    assert place is not None
    kind: str = country.t["HomeKind"][country.t["PartOfHome"][place]]
    return kind


def strangeness(country: Country) -> float:
    return max((one["level"] for one in country.t["AfterEffects"][WORLD].values() if one["action"] == ALONG), default=0.0)


def test_who_is_fond_of_somebody_comes_along_and_lives_there_from_then_on() -> None:
    came = 0
    for seed in range(5, 13):
        country = about_to_go(seed)
        country.goes(ABROAD)
        assert home_of(country, country.pet) == "HomeKind_Wind", "the way takes its time"
        country.wait(MINUTE)
        if country.began(ALONG):
            came += 1
            assert home_of(country, country.pet) == "HomeKind_Snow" and country.where(country.pet) is not None
    assert came >= 5


def test_strangers_the_tired_and_those_who_sulk_stay_where_one_left_them() -> None:
    for fond, levels in ((False, {}), (True, {"Tiredness": 0.95}), (True, {"Sulking": 0.95})):
        came = 0
        for seed in range(5, 13):
            country = about_to_go(seed, fond, **levels)
            country.goes(ABROAD)
            country.wait(MINUTE)
            came += home_of(country, country.pet) == "HomeKind_Snow"
        assert came <= (3 if fond else 1), (fond, levels)


def test_nobody_goes_to_a_home_that_would_not_have_them(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("simulation.acting.lets_in", lambda *_: False)
    for seed in range(5, 9):
        country = about_to_go(seed)
        country.goes(ABROAD)
        country.wait(MINUTE)
        assert home_of(country, country.pet) == "HomeKind_Wind"
        tried = [one for one in country.t["Occurrences"][WORLD].values() if one["event"] == ALONG]
        assert all(one["outcome"] == "Failed" for one in tried)


def test_if_one_turns_back_on_the_way_nobody_arrives_alone() -> None:
    for seed in range(5, 9):
        country = about_to_go(seed)
        country.goes(ABROAD)
        country.wait(5)
        country.goes("Clearing")
        country.wait(MINUTE)
        assert home_of(country, country.pet) == "HomeKind_Wind"


def test_a_country_is_strange_as_long_as_it_is_new() -> None:
    felt: dict[bool, list[float]] = {True: [], False: []}
    for known in felt:
        for seed in range(5, 13):
            country = about_to_go(seed)
            if known:
                place = country.place(ABROAD)
                one = {"familiarWith": place, "known": 1.0, "lastSecond": country.now}
                country.t["Familiarity"][country.pet] = {**country.t["Familiarity"][country.pet], place: one}
            country.goes(ABROAD)
            country.wait(MINUTE)
            if country.began(ALONG) and strangeness(country):
                felt[known].append(strangeness(country))
    assert felt[False] and min(felt[False]) > 0.7
    assert max(felt[True], default=0.0) < 0.1, "it remembers where it has been"


def test_whoever_stays_lives_on_and_looks_up_when_one_comes_back() -> None:
    country = about_to_go(6, fond=False)
    country.goes(ABROAD)
    country.wait(3 * HOUR)
    assert home_of(country, country.pet) == "HomeKind_Wind"
    country.rests()
    seen = country.t["Sightings"][country.pet][None, country.owner]
    assert seen["seenIn"] != country.where(country.pet) or seen["lastSecond"] < country.now - HOUR

    def thinks(second: int) -> bool:
        mind = Mind(handle_for(country.app.life, "System_Deciding", second), rules_of(), second, country.pet)
        return mind.something_began(country.doing())

    here = country.where(country.pet)
    country.t["Whereabouts"][country.owner] = {"inPlace": here}
    country.app.life.world.changed("Whereabouts", country.owner)
    assert thinks(country.now), "somebody is back"
    by_now = {**seen, "seenIn": here, "lastSecond": country.now}
    country.t["Sightings"][country.pet] = {**country.t["Sightings"][country.pet], (None, country.owner): by_now}
    assert not thinks(country.now), "and by now it has seen that"
