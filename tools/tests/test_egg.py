"""The egg in the grass: who finds one, where it lies, that it waits for somebody, and that nothing bad comes to it."""

from __future__ import annotations

from collections import Counter

import pytest
from breeding import country_drawn
from conftest import Case, Copy, forgets, real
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


def held_until_it_hatches(there: Home, egg: Pet, most: float = 30) -> float:
    """How many minutes in somebody's hands it takes."""
    minutes = 0
    while egg.egg_since is not None and minutes < most:
        there.do("WarmEgg", "Owner", MINUTE, other="Pip")
        minutes += 1
    return minutes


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
def test_it_hatches_within_minutes_of_being_held_and_is_well(country: str, new_year: float) -> None:
    there, egg = found(country, new_year)
    assert 2 <= held_until_it_hatches(there, egg) <= 8
    assert egg.hatched == there.now and "State_Incubation" not in egg.levels and "State_Energy" in egg.levels
    there.visit(CARE)
    there.days(2, lambda _: [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
    assert egg.fell_ill == [] and not there.died


@pytest.mark.parametrize("country", ["Snow", "High", "Bones", "Wind"])
def test_it_waits_as_long_as_it_has_to_and_nothing_comes_to_it(country: str) -> None:
    """Ten days and nights of January out there, with nobody near. Then it is ready at once, and as well as any."""
    there, egg = found(country)
    there.until(there.now + 10 * DAY)
    assert egg.egg_since is not None and egg.fell_ill == [] and egg.levels["State_Incubation"] > 0.95
    assert held_until_it_hatches(there, egg) <= 1
    there.visit(CARE)
    there.days(2, lambda _: [(7.5, CARE, "Owner"), (19, CARE, "Owner")])
    assert egg.fell_ill == [] and not there.died


def test_it_can_be_held_a_little_at_a_time() -> None:
    there, egg = found("Wind")
    held = 0
    while egg.egg_since is not None and held < 30:
        there.do("WarmEgg", "Owner", MINUTE, other="Pip")
        held += 1
        there.until(there.now + 3 * MINUTE)
    assert 2 <= held <= 8


def test_a_friends_egg_waits_for_its_day_and_for_somebody_too() -> None:
    """One that has only just come isn't ready however long it is held, and no egg hatches alone. A pet that lies against it is enough."""
    o = real()
    there, egg = found("Wind")
    egg.egg_since, egg.levels["State_Incubation"] = there.now, 0.0
    for _ in range(40):
        there.do("WarmEgg", "Owner", MINUTE, other="Pip")
    assert egg.egg_since is not None and egg.levels["State_Incubation"] > 0.8
    there.until(there.now + 3 * DAY)
    assert egg.egg_since is not None
    moss = there.join("Moss", 20, egg.place)
    there.do("SnuggleUp", "Moss", MINUTE, other="Pip")
    assert egg.egg_since is None and moss.fell_ill == []
    given = {(d.name, e["to"]) for d in o.all("Emitter") for e in d["emits"] if e["signal"] == "Signal_BodyHeat"}
    assert given == {("Action_WarmEgg", "Other"), ("Action_SnuggleUp", "Other")}, "nothing that lies about, and no weather"


def test_what_reaches_it_afterwards_counts_for_nothing() -> None:
    """Nobody is with it once they have let go."""
    o = real()
    assert not any(e["afterSeconds"] for d in o.all("Emitter") for e in d["emits"] if e["signal"] == "Signal_BodyHeat")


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
    life.retell("time-away", lambda told: told["Pip"].update(beganSecond=0))
    assert any("Pip hatched 0 days after it began, but by today's LifeStage_RipeEgg" in line for line in life.outdated())


HONEST = {
    "a world that begins with its egg": anew(),
    "a country where nobody is found": lambda c: (
        c.drop_lines(),
        c.set("HomeKind_Snow", eggLiesIn=None),
    ),
    "eggs that are ready when they are found": lambda c: c.set("Species_Morrow", foundAtDay=3),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change) -> None:
    change(life)
    assert life.problems() == []
