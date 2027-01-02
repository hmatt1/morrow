"""The ten countries: what each has, what is only there, how lives go in them, and what becomes of whoever grows up there."""

from __future__ import annotations

import functools
import itertools
from statistics import mean

import pytest
from conftest import Case, Copy, forgets, real
from lives import Act, Home
from living import DAY, HOUR, MINUTE, Room
from morrow_ontology.causality import reach, withheld

COUNTRIES = ["Wind", "Tide", "Marsh", "Canyon", "Snow", "Wood", "Heath", "Rain", "Bones", "High"]
SEASONS = {"January": 14, "April": 110, "July": 195, "October": 285}
CARE: tuple[Act, ...] = (("SpoonFeed", 1.5), ("Cuddle", 1.5))
# What a player can call up, and where.
CALLS = {
    "CallTheWind": {"Wind", "High"},
    "CallAWave": {"Tide"},
    "CallTheLights": {"Marsh"},
    "WakeTheEcho": {"Canyon"},
    "StirTheSky": {"Snow", "Bones"},
    "SendTheLight": {"Wood"},
    "WarmAStone": {"Heath"},
    "CallTheRain": {"Rain", "Bones"},
    "CallTheCloud": {"High"},
}
FOOD = {"State_Fruiting", "State_Seeding", "State_Thorny", "State_Tidal"}


def home(country: str) -> str:
    return f"HomeKind_{country}"


def with_state(country: str, *states: str) -> list[str]:
    o = real()
    return [place for place in o.entry(home(country))["opensWith"] if set(states) & {s["state"] for s in o.entry(place)["startsWith"]}]


def affording(country: str, affordance: str) -> list[str]:
    return [place for place in real().entry(home(country))["opensWith"] if affordance in real().entry(place)["offersAffordance"]]


def climate(country: str, signal: str, day: float, hour: float) -> float:
    """The most of a signal there is anywhere out there at some hour of some day of the year."""
    places = real().entry(home(country))["opensWith"]
    felt = [f for p in places for f in Room(real(), home=home(country), place=p, new_year=day + hour / 24).weather()]
    return max((f.level for f in felt if f.signal == signal), default=0.0)


# ---- What each has ----


def test_there_are_ten_and_a_cottage() -> None:
    assert {h.name for h in real().all("HomeKindDefinition")} == {home(c) for c in COUNTRIES} | {"HomeKind_Cottage"}
    assert all(real().entry(home(c))["mostInWorld"] == 1 for c in COUNTRIES)


@pytest.mark.parametrize("country", COUNTRIES)
def test_each_has_a_den_water_food_and_somewhere_to_look_out_from(country: str) -> None:
    kind = real().entry(home(country))
    assert 4 <= len(kind["opensWith"]) <= 6 and len(kind["opensPassages"]) >= len(kind["opensWith"]) - 1
    assert affording(country, "Affordance_Sheltering") and affording(country, "Affordance_Lookout")
    assert with_state(country, "State_Water") and with_state(country, *FOOD)
    assert climate(country, "Signal_Daylight", 195, 12) > 0.2 and climate(country, "Signal_ColdAir", 14, 4) > 0.1


def test_no_two_have_a_place_in_common_and_each_has_something_only_it_has() -> None:
    places = [place for c in COUNTRIES for place in real().entry(home(c))["opensWith"]]
    assert len(places) == len(set(places))
    done = reach(real()).done
    found = {call: {c for c in COUNTRIES if set(real().entry(home(c))["opensWith"]) & where(call)} for call in CALLS}
    assert found == CALLS and all(done[f"Action_{call}"] for call in CALLS)
    assert all(any(country in there for there in CALLS.values()) for country in COUNTRIES), "a word for each"


def where(call: str) -> set[str]:
    """The kinds of places something can be called up in."""
    return {scene.kind("Place") for scene in reach(real()).done[f"Action_{call}"]}


def test_what_can_be_called_up_also_comes_by_itself() -> None:
    """Or nobody would ever know of it who doesn't ask."""
    o, can = real(), reach(real())
    for call in CALLS:
        for emission in o.entry(f"Action_{call}")["emits"]:
            by_itself = {
                e.emitter for e in can.exposures if e.signal == emission["signal"] and not o.is_kind_of(e.emitter, "ActionDefinition")
            }
            assert by_itself, call


# ---- Its climate ----


def test_each_has_a_climate_of_its_own_by_day_and_by_season() -> None:
    cold = {(c, when): climate(c, "Signal_ColdAir", *when) for c in COUNTRIES for when in ((14, 4), (195, 4), (195, 15))}
    assert cold["Snow", (195, 15)] > 0.4 and cold["High", (195, 15)] > 0.1, "two are cold all year"
    assert all(cold[c, (195, 15)] < 0.05 for c in COUNTRIES if c not in ("Snow", "High"))
    assert cold["Bones", (195, 4)] > 0.3 > cold["Bones", (195, 15)], "and one by night"
    assert cold["Rain", (14, 4)] == min(cold[c, (14, 4)] for c in COUNTRIES), "and one never is"
    light = {c: mean(climate_of(place, c, "Signal_Daylight") for place in real().entry(home(c))["opensWith"]) for c in COUNTRIES}
    assert min(light, key=light.__getitem__) == "Wood"


def climate_of(place: str, country: str, signal: str) -> float:
    felt = Room(real(), home=home(country), place=place, new_year=195.5).weather()
    return max((f.level for f in felt if f.signal == signal), default=0.0)


@pytest.mark.parametrize("country", ["Snow", "High"])
def test_a_winter_on_top_of_a_cold_country_counts_as_the_colder_of_the_two(country: str) -> None:
    """Both are cold all year and colder in winter. That is one cold air from one place, and never the two added up."""
    o = real()
    place = o.entry(home(country))["opensWith"][0]
    room = Room(o, home=home(country), place=place, new_year=14)
    pip, open_ = room.add("Pip"), room.of_place("State_Openness", place)
    gives = [e for e in o.entry(home(country))["emits"] if e["signal"] == "Signal_ColdAir"]
    (always,) = (e["level"] * open_ for e in gives if len(e["scaledBy"]) == 1)
    (winter,) = (e["level"] * open_ * room.cycles()["Signal_Winter"] for e in gives if len(e["scaledBy"]) == 2)
    assert always > 0 and winter > 0
    assert [f.level for f in room.reaching(pip) if f.signal == "Signal_ColdAir" and f.action == place] == [
        pytest.approx(max(always, winter))
    ]


def test_rain_falls_nowhere_above_the_clouds_and_warm_rain_only_where_it_belongs() -> None:
    o = real()
    wet = {c for c in COUNTRIES if any(e["signal"] == "Signal_Rain" for e in o.entry(home(c))["emits"])}
    assert wet == set(COUNTRIES) - {"High", "Bones"}
    there = Home(o, home=home("Rain"), new_year=195)
    there.foretell(20, seed=1)
    begins = [(start / HOUR) % 24 for place, name, start, _ in there.local if name == "Happening_AfternoonRain"]
    days = {start // DAY for _, name, start, _ in there.local if name == "Happening_AfternoonRain"}
    assert len(days) > 14 and all(12 <= hour <= 19 for hour in begins), "on most afternoons"


def test_the_sea_comes_about_twice_a_day_and_at_another_hour_each_day() -> None:
    there = Home(real(), home=home("Tide"))
    shut = []
    for quarter in range(4 * 24 * 14):
        there.now = quarter * 15 * MINUTE
        shut.append("PlaceKind_TidalFlats" not in there.in_reach("PlaceKind_SeaArch"))
    turns = [i for i, (before, after) in enumerate(itertools.pairwise(shut)) if after and not before]
    assert 24 <= len(turns) <= 29 and len({i % 96 // 4 for i in turns}) > 12
    assert 0.3 < mean(shut) < 0.7


# ---- What a player calls up ----


@pytest.mark.parametrize("call", CALLS)
def test_what_is_called_up_is_no_care_and_speaks_for_nobody(call: str) -> None:
    """It feeds nobody, is no company and cures nothing, and nobody is loved for it."""
    o, can, action = real(), reach(real()), real().entry(f"Action_{call}")
    signals = {e["signal"] for e in action["emits"]}
    assert not any(o.entry(signal)["makesUpForHours"] for signal in signals)
    moved = {i["effect"] for i in o.all("InfluenceDefinition") if i["cause"] in signals}
    assert not moved & {"State_Energy", "State_Company", "State_Reassurance", "State_Longing", "State_Infection", "State_Injury"}
    assert "Other" not in action["involves"] and action["performedBy"] == "Caretaker" and not action["emergency"]
    felt = [e.scene for e in can.exposures if e.emitter == action.name and e.scene.kind("Self") == "Creature"]
    assert felt and all(scene.kind("Partner") is None for scene in felt)
    trust = [i for i in o.all("InfluenceDefinition") if i["cause"] in signals and i["effect"] == "Trait_Trustfulness"]
    assert all("State_Company" in {f["quantity"] for f in i["scaledBy"] if not f["inverted"]} for i in trust), "only on top of company"


def test_nobody_calls_up_a_rain_over_somebody_who_is_dangerously_cold() -> None:
    o = real()
    assert {"Action_CallTheRain", "Action_CallAWave"} <= set(withheld(o, o.entry("Illness_Hypothermia")))
    there = Home(o, now=10 * HOUR, home=home("Rain"), new_year=195)
    pip = there.join("Pip", 20, "PlaceKind_Terraces")
    pip.levels["State_Warmth"] = 0.1
    pip.sicken()
    there.visit([("CallTheRain", 1)], helps=False)
    assert ("Pip", "Action_CallTheRain", there.now) in there.declined
    assert not any(action == "Action_CallTheRain" for _, _, action in there.did)


@functools.cache
def called_all_day(country: str, new_year: float, cares: bool) -> Home:
    """Two days of somebody who does nothing from eight to eight but call up whatever there is, every ten minutes."""
    there = Home(real(), now=7 * HOUR, home=home(country), new_year=new_year, seed=5)
    there.foretell(3, seed=5)
    there.join("Pip", 20, StressReactivity=0.9)
    calls: list[Act] = [(call, real().entry(f"Action_{call}")["longestSeconds"] / MINUTE) for call, at in CALLS.items() if country in at]
    care = {7.5: CARE, 19: CARE} if cares else {}
    visits = [(tenth / 6, calls, "Owner") for tenth in range(48, 120)] + [(hour, acts, "Owner") for hour, acts in care.items()]
    there.days(3, lambda _: sorted(visits, key=lambda visit: visit[0]))
    return there


@pytest.mark.parametrize("new_year", [SEASONS["January"], SEASONS["July"]], ids=["January", "July"])
@pytest.mark.parametrize("country", COUNTRIES)
def test_calling_all_day_hurts_nobody_and_replaces_nothing(country: str, new_year: float) -> None:
    cared_for, only_called = called_all_day(country, new_year, True), called_all_day(country, new_year, False)
    called = [action for _, who, action in cared_for.did if who == "Owner" and action.removeprefix("Action_") in CALLS]
    assert called and cared_for.pets["Pip"].fell_ill == []
    ills = {name for name, _ in only_called.pets["Pip"].fell_ill}
    assert "Illness_Starvation" in ills <= {"Illness_Starvation", "Illness_Distress"}, "of hunger, as it would without"
    lonely, held = (one.pets["Pip"].levels["State_Company"] for one in (only_called, cared_for))
    assert lonely < 0.25 < held, "being there for twelve hours is a little company, and no more than that"


# ---- Lives ----


@functools.cache
def grown_up_in(country: str, new_year: float, days: int = 14, alone: bool = False, seed: int = 3) -> tuple[Home, dict[str, float]]:
    """So long from the first day on, with whatever weather there is and a player who comes twice a day for three minutes. And how much of
    each signal reached the first of the two on average."""
    there = Home(real(), now=7 * HOUR, home=home(country), new_year=new_year, seed=seed)
    there.foretell(days + 1, seed=seed)
    pip, felt, step = there.join("Pip"), dict[str, float](), there.step
    if not alone:
        there.join("Moss", StressReactivity=0.9)
    began = there.now

    def noted(seconds: float) -> None:
        for one in there.reaching(pip):
            felt[one.signal] = felt.get(one.signal, 0.0) + one.level * seconds
        step(seconds)

    there.step = noted  # type: ignore[method-assign]
    there.days(days, lambda _: [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
    return there, {signal: much / (there.now - began) for signal, much in felt.items()}


@pytest.mark.parametrize("new_year", SEASONS.values(), ids=SEASONS.keys())
@pytest.mark.parametrize("country", COUNTRIES)
def test_whoever_is_looked_after_is_well_in_every_country_and_season(country: str, new_year: float) -> None:
    there, _ = grown_up_in(country, new_year)
    assert set(there.pets) == {"Pip", "Moss"} and not there.died
    for pet in there.pets.values():
        assert pet.fell_ill == [] and pet.levels["State_Stress"] < 0.3 and pet.levels["State_Hunger"] < 0.3
        assert pet.levels["Trait_Trustfulness"] > real().entry("Trait_Trustfulness")["startingLevel"]


@pytest.mark.parametrize("country", COUNTRIES)
def test_a_missed_day_is_no_harder_in_one_than_in_another(country: str) -> None:
    there = Home(real(), now=7 * HOUR, home=home(country), new_year=14, seed=2)
    there.foretell(4, seed=2)
    pip = there.join("Pip", 20)
    there.days(4, lambda day: [] if day == 2 else [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
    assert pip.fell_ill == []


def over_the_year(country: str, what: str) -> float:
    """What a trait comes to, or how much of a signal there was, on average of lives that began in winter and in summer. One life says
    little: where somebody happens to wander is as much of it as the country."""
    begun = [(season, seed) for season in ("January", "July") for seed in range(3)]
    lives = [grown_up_in(country, SEASONS[season], days=8, alone=True, seed=seed) for season, seed in begun]
    return mean(there.pets["Pip"].levels[what] if what.startswith("Trait_") else felt.get(what, 0.0) for there, felt in lives)


def test_they_differ_in_what_becomes_of_whoever_grows_up_there() -> None:
    def most(what: str, few: int = 1) -> set[str]:
        return set(sorted(COUNTRIES, key=lambda c: -over_the_year(c, what))[:few])

    assert most("Trait_CoatThickness") == {"Snow"} and most("Signal_AirTime") == {"Wind"}
    climbers = {"Tide", "Canyon", "Wood", "Bones", "High"}
    assert most("Trait_Climbing", 5) == climbers, "where there is something to climb"
    assert min(over_the_year(c, "Trait_Climbing") for c in climbers) > 0.1
    assert most("Trait_Trustfulness") == {"Marsh"}
    coats = {c: over_the_year(c, "Trait_CoatThickness") for c in COUNTRIES}
    assert min(coats, key=coats.__getitem__) == "Rain"
    light = {c: over_the_year(c, "Signal_Daylight") for c in COUNTRIES}
    assert min(light, key=light.__getitem__) == "Wood", "so eyes go on growing there, and necks stay short"


def test_whoever_is_cut_off_by_the_sea_is_well_all_the_same() -> None:
    """In the worst night of January, as a newborn with a thin coat."""
    there = Home(real(), now=0.0, home=home("Tide"), new_year=14, seed=1)
    while "PlaceKind_TidalFlats" in there.in_reach("PlaceKind_SeaArch"):
        there.now += 10 * MINUTE
    pip = there.join("Pip", 0, "PlaceKind_SeaArch")
    pip.levels["Trait_CoatThickness"] = 0.0
    there.skies.append(("Happening_Rain", there.now, there.now + 5 * HOUR))
    while "PlaceKind_TidalFlats" not in there.in_reach("PlaceKind_SeaArch"):
        there.until(there.now + 10 * MINUTE)
        assert pip.place == "PlaceKind_SeaArch" and pip.fell_ill == []
    bar_is_back = there.now
    while pip.place == "PlaceKind_SeaArch" and there.now < bar_is_back + DAY:
        there.until(there.now + 10 * MINUTE)
    assert pip.place != "PlaceKind_SeaArch" and pip.fell_ill == [], "it gets back as soon as it wants to"


# ---- What the build refuses, and what it must accept ----


def gives(signal: str, to: str, *scaled_by: str) -> dict:
    return {"signal": f"life:{signal}", "level": 0.5, "to": to, "scaledBy": [{"quantity": f"life:{name}"} for name in scaled_by]}


BROKEN = {
    "a cycle that comes by the calendar and by itself": Case(
        lambda c: c.set("Cycle_Tide", period="Day"), "Cycle_Tide: A cycle goes by the calendar or keeps a time of its own"
    ),
    "a cycle that never comes round": Case(lambda c: c.set("Cycle_Tide", everyHours=None), "A cycle goes by the calendar or keeps a time"),
    "a cycle of no length": Case(lambda c: c.set("Cycle_Tide", everyHours=0), "Cycle_Tide.everyHours"),
    "a climate that goes next door": Case(
        lambda c: c.set("HomeKind_Wind", emits=[gives("Signal_ColdAir", "Next", "Signal_Winter")]),
        "HomeKind_Wind.emits[0] is to Next, but a HomeKindDefinition can only emit to Inside",
    ),
    "a climate that waits for a lamp": Case(
        lambda c: c.set("ThingKind_Lamp", emits=[{"signal": "life:Signal_Daylight", "level": 0.5, "to": "Around"}]),
        "HomeKind_Wind.emits[0].scaledBy[0] reads Signal_Daylight, but ThingKind_Lamp gives that to places too, and only after",
    ),
    "a climate that reads what it gives": Case(
        lambda c: c.set("HomeKind_Wind", emits=[gives("Signal_ColdAir", "Inside", "Signal_ColdAir")]),
        "HomeKind_Wind.emits[0].scaledBy[0] reads Signal_ColdAir, but HomeKind_Wind can only read the signals of cycles and happenings",
    ),
    "a climate by what no place there has": Case(
        lambda c: c.set("HomeKind_Wind", emits=[gives("Signal_Rain", "Inside", "State_Tidal")]),
        "HomeKind_Wind.emits[0] is never given off",
    ),
    "a bar that waits for a cloud": Case(
        lambda c: c.set("PassageKind_Sandbar", onlyWhen=[{"quantity": "life:Signal_Cloud", "below": 0.5}]),
        "PassageKind_Sandbar.onlyWhen[0] reads Signal_Cloud, but PassageKind_Sandbar can only read the signals of cycles",
    ),
    "a bar that looks at a place": Case(
        lambda c: c.set("PassageKind_Sandbar", onlyWhen=[{"quantity": "life:State_Tidal", "below": 0.5}]),
        "PassageKind_Sandbar is between two places and has nothing itself, so it can only read signals of cycles",
    ),
    "a bar that asks a place": Case(
        lambda c: c.set("PassageKind_Sandbar", onlyWhen=[{"quantity": "life:Signal_Tide", "of": "Place", "below": 0.5}]),
        "PassageKind_Sandbar.onlyWhen[0] speaks of a Place, but a PassageKind has none",
    ),
    "a rock in the sea without a dry corner": Case(
        lambda c: c.set("PlaceKind_SeaArch", offersAffordance=["life:Affordance_Lookout", "life:Affordance_Steep"]),
        "HomeKind_Tide can have somebody cut off in PlaceKind_SeaArch, but nowhere they can still go has Affordance_Sheltering, which "
        "Action_SeekShelter needs",
    ),
    "a shore without a dry corner": Case(
        lambda c: c.set("PlaceKind_DryRock", offersAffordance=None),
        "HomeKind_Tide can have somebody cut off in PlaceKind_TidalFlats, but nowhere they can still go has Affordance_Sheltering",
    ),
    "surroundings that know of no climate": Case(
        forgets("Surrounding", "HomeKind"),
        "System_Surrounding works out what reaches whom, and HomeKind_Bones gives something in all its places",
    ),
    "somebody who goes by a bar and knows no hour": Case(
        forgets("Deciding", "Origin"),
        "System_Deciding goes by passages, and PassageKind_Sandbar is only there at times, but doesn't know of Origin",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def another_country(c: Copy) -> None:
    """With nothing but data, and with places that others have."""
    c.add(
        "HomeKind_Orchard",
        "HomeKindDefinition",
        opensWith=["life:PlaceKind_Clearing", "life:PlaceKind_Rill", "life:PlaceKind_Den"],
        policy="life:HomePolicy_Family",
        mostInWorld=1,
        emits=[gives("Signal_Daylight", "Inside", "Signal_Daylight", "State_OpenSky")],
    )


def dry_by_a_path(c: Copy) -> None:
    """The rock itself has no shelter, but the one beside it has, and the sea never covers the way between those two."""
    c.set("PlaceKind_SeaArch", offersAffordance=["life:Affordance_Lookout", "life:Affordance_Steep"])
    tide = real().entry("HomeKind_Tide")
    ways = [{key: f"life:{one[key]}" for key in ("oneEnd", "otherEnd", "passageKind")} for one in tide["opensPassages"]]
    path = {"oneEnd": "life:PlaceKind_SeaArch", "otherEnd": "life:PlaceKind_Crag", "passageKind": "life:PassageKind_Path"}
    c.set(
        "HomeKind_Tide", opensWith=[*(f"life:{place}" for place in tide["opensWith"]), "life:PlaceKind_Crag"], opensPassages=[*ways, path]
    )


HONEST = {
    "another country": another_country,
    "a dry corner that is never cut off from the rock": dry_by_a_path,
    "a country without weather": lambda c: c.set("HomeKind_High", emits=[gives("Signal_Daylight", "Inside", "Signal_Daylight")]),
    "a tide that always comes at noon": lambda c: c.set("Cycle_Tide", everyHours=None, period="Day"),
    "a bar that is there in winter": lambda c: c.set("PassageKind_Sandbar", onlyWhen=[{"quantity": "life:Signal_Winter", "atLeast": 0.5}]),
    "a bar that is always there": lambda c: c.set("PassageKind_Sandbar", onlyWhen=None),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change) -> None:
    change(life)
    assert life.problems() == []
