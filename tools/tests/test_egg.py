"""The egg in the grass: who finds one, where it lies, that it waits for somebody, and that nothing bad comes to it."""

from __future__ import annotations

from collections import Counter

import pytest
from breeding import country_drawn
from conftest import Case, Copy, forgets, real, takes_a_day
from lives import Act, Home
from living import DAY, HOUR, MINUTE, Pet
from test_countries import COUNTRIES

CARE: tuple[Act, ...] = (("SpoonFeed", 1.5), ("Cuddle", 1.5))


def found(country: str, new_year: float = 14, seed: int = 1) -> tuple[Home, Pet]:
    """Somebody who has nobody finds an egg there at four in the morning, which is when it is coldest."""
    there = Home(real(), now=4 * HOUR, home=f"HomeKind_{country}", new_year=new_year, seed=seed)
    there.foretell(12, seed=seed)
    there.places = list(real().entry(f"HomeKind_{country}")["opensWith"])
    egg = there.find_egg("Pip")
    egg.place = there.stands = real().entry(f"HomeKind_{country}")["eggLiesIn"]
    return there, egg


def tapped_until_it_hatches(there: Home, egg: Pet, most: int = 30) -> int:
    """How many taps it takes."""
    taps = 0
    while egg.egg_since is not None and taps < most:
        there.do("TapEgg", "Owner", 1, other="Pip")
        taps += 1
    return taps


# ---- Where it lies ----


def test_it_lies_in_any_of_the_ten_countries_and_nobody_can_ask_for_one() -> None:
    o = real()
    drawn = Counter(country_drawn(o, (n + 0.5) / 1000)[0] for n in range(1000))
    assert drawn == dict.fromkeys(sorted(f"HomeKind_{country}" for country in COUNTRIES), 100)
    assert country_drawn(o, 0.0)[0] == "HomeKind_Bones" and country_drawn(o, 0.999999)[0] == "HomeKind_Wood", "by name, counted from 0"
    assert set(o.classes["Found"].fields) == {"founds"}


def test_all_who_were_thought_up_can_be_somebodys_first() -> None:
    o = real()
    where = {country_drawn(o, (n + 0.5) / 1000)[0] for n in range(1000)}
    assert all(line["foundIn"] in where for line in o.all("LineDefinition")) and len(o.all("LineDefinition")) == 36


def test_it_never_lies_in_water() -> None:
    for home in real().all("HomeKindDefinition"):
        if home["eggLiesIn"]:
            states = {start["state"] for start in real().entry(home["eggLiesIn"])["startsWith"]}
            assert not states & {"State_Water", "State_Tidal"}, home.name


# ---- It waits ----


@pytest.mark.parametrize("new_year", [14, 195], ids=["January", "July"])
@pytest.mark.parametrize("country", COUNTRIES)
def test_twelve_taps_open_it_and_it_is_well(country: str, new_year: float) -> None:
    there, egg = found(country, new_year)
    assert tapped_until_it_hatches(there, egg) == 12
    assert egg.hatched == there.now and "State_Incubation" not in egg.levels and "State_Energy" in egg.levels
    there.visit(CARE)
    there.days(2, lambda _: [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
    assert egg.fell_ill == [] and not there.died


@pytest.mark.parametrize("country", ["Snow", "High", "Bones", "Wind"])
def test_it_waits_as_long_as_it_has_to_and_nothing_comes_to_it(country: str) -> None:
    """Ten days and nights of January out there, with nobody near. Then it takes as many taps as any, and is as well."""
    there, egg = found(country)
    there.until(there.now + 10 * DAY)
    assert egg.egg_since is not None and egg.fell_ill == [] and egg.levels["State_Incubation"] == 0
    assert tapped_until_it_hatches(there, egg) == 12
    there.visit(CARE)
    there.days(2, lambda _: [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
    assert egg.fell_ill == [] and not there.died


def test_what_is_cracked_stays_cracked() -> None:
    there, egg = found("Wind")
    for _ in range(5):
        there.do("TapEgg", "Owner", 1, other="Pip")
    there.until(there.now + 2 * DAY)
    assert egg.levels["State_Incubation"] == pytest.approx(5 / 12, abs=0.001)
    assert tapped_until_it_hatches(there, egg) == 7


def test_a_friends_egg_opens_as_it_comes_and_for_nobody_but_who_taps_it() -> None:
    """One that has only just come needn't wait. But nobody who lies against it opens it, and no hands that only hold it."""
    o = real()
    there, egg = found("Wind")
    egg.egg_since, egg.levels["State_Incubation"] = there.now, 0.0
    moss = there.join("Moss", 20, egg.place)
    there.do("WarmEgg", "Owner", 20 * MINUTE, other="Pip")
    there.do("SnuggleUp", "Moss", 20 * MINUTE, other="Pip")
    assert egg.egg_since is not None and egg.levels["State_Incubation"] == 0 and moss.fell_ill == []
    assert tapped_until_it_hatches(there, egg) == 12
    given = {(d.name, e["to"]) for d in o.all("Emitter") for e in d["emits"] if e["signal"] == "Signal_Tapping"}
    assert given == {("Action_TapEgg", "Other")}


# ---- What the build refuses, and what it must accept ----


def anew(**found_too: object):
    """A world in which nothing has been lived, and a second wish for an egg."""

    def begin(c: Copy) -> None:
        def tell(told: dict[str, dict]) -> None:
            for name in ("Pip", "Cheese", "Wilds", "Clearing", "Owner"):
                del told[name]
            told["ThisWorld"].pop("lastBoundary")
            first = {"inputId": "first", "second": 0, "sequence": 1, "payload": {"founds": "life:Species_Morrow"}}
            told["Story"].update(
                inputs=[first, *([{**first, "inputId": "again", **found_too}] if found_too else [])],
                arrivals=[{"newcomer": "life:Pip", "broughtBy": "first"}],
            )

        c.retell("time-away", tell)

    return begin


FOUNDS = "sh:property [ sh:path life:founds ;"
BROKEN = {
    "an egg for somebody who has one": Case(
        anew(second=86400),
        "looks for an egg at 86400, but Pip lives there: only whoever has nobody finds one in the grass (rule: Game 8)",
        "check_pets_pair_with_friends",
    ),
    "an egg for somebody who has a pet": Case(
        lambda c: c.retell(
            "touch",
            lambda told: told["Story"]["inputs"][0].update(payload={"founds": "life:Species_Morrow"}),
        ),
        "looks for an egg at 172860, but",
        "check_pets_pair_with_friends",
    ),
    "an egg without parents beside somebody": Case(
        lambda c: c.retell("touch", lambda told: [told["Pip"].pop(name) for name in ("hatchedSecond", "stateLevels")]),
        "Pip is an egg without parents, but Moss lives there too",
    ),
    "an egg that lies elsewhere": Case(
        lambda c: c.set("HomeKind_Wind", eggLiesIn="life:PlaceKind_Firs"),
        "HomeKind_Wind.eggLiesIn is PlaceKind_Firs, but that is none of the places it opens with",
    ),
    "a game in which nobody ever finds one": Case(
        lambda c: [c.set(f"HomeKind_{country}", eggLiesIn=None) for country in COUNTRIES], "nobody could ever have a first pet"
    ),
    "a line that nobody could be of": Case(
        lambda c: c.set("HomeKind_Snow", eggLiesIn=None), "Line_Huddle is found in HomeKind_Snow, but no egg ever lies there"
    ),
    "a country somebody chooses": Case(
        lambda c: (
            c.edit(
                "schema/core/inputs.ttl",
                "life:MoveThing life:MoveCreature life:Claim",
                "life:MoveThing life:Found life:MoveCreature life:Claim",
            ),
            c.edit("shapes/core/core.ttl", FOUNDS, f"sh:property life:LocationField ;\n    {FOUNDS}"),
        ),
        "could say where an egg is found, but that is left to chance (rule: Game 13)",
        "check_player_never_designs",
    ),
    "eggs found by somebody who can't count the living": Case(
        forgets("Receiving", "Death"),
        "in HomeKind_Bones or elsewhere, but doesn't know of Death",
    ),
    "eggs found without chance": Case(
        lambda c: c.set("System_Receiving", usesChance=None), "or elsewhere, but doesn't say that it usesChance"
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def test_a_founder_that_hatched_as_it_began_is_reported(life: Copy) -> None:
    takes_a_day(life)
    life.retell("time-away", lambda told: told["Pip"].update(beganSecond=0))
    assert any("Pip hatched 0 days after it began, but by today's LifeStage_RipeEgg" in line for line in life.outdated())


HONEST = {
    "a world that begins with its egg": anew(),
    "a country where nobody is found": lambda c: (
        c.drop_lines(),
        c.set("HomeKind_Snow", eggLiesIn=None),
    ),
    "eggs that have lain there for longer": lambda c: c.set("Species_Morrow", foundAtDay=3),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change) -> None:
    change(life)
    assert life.problems() == []
