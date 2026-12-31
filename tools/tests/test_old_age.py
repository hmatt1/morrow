"""Old age: a life that nothing else ends does end, gently and seen from afar, and never as a way around a warning."""

from __future__ import annotations

import random
from collections.abc import Callable
from dataclasses import dataclass

import pytest
from conftest import Case, Copy, real
from morrow_ontology.structure import old_age_of

DAY = 86400
NEAR = 985 * DAY
SLEEP = {"quantity": "life:Signal_Slumber", "atLeast": 0.5}


def told(change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    return lambda life: life.retell("long-life", change)


def rue_died(second: int, **fields: object) -> Callable[[Copy], object]:
    """Rue, whose player hadn't looked, has died of old age by the time the story begins."""

    def change(told: dict[str, dict]) -> None:
        told["Rue"].update({"death": {"second": second, "ofOldAge": True}, **fields})
        for key in [key for key, value in told["Rue"].items() if value is None]:
            del told["Rue"][key]
        told["Story"]["mustNever"].pop()

    return told(change)


def starving(**fields: object) -> dict:
    return {"serial": 7, "illness": "life:Illness_Starvation", "onsetSecond": 1080 * DAY, **fields}


def egg_in(told: dict[str, dict]) -> dict:
    return next(one for one in told.values() if one["@type"] == "Creature" and "hatchedSecond" not in one)


def age(**fields: object) -> Callable[[Copy], object]:
    return lambda life: life.set("OldAge_Morrow", **fields)


def new_field(name: str, range_: str, extra: str = "") -> str:
    kind = "Object" if range_.startswith("life:") else "Datatype"
    return (
        f"life:{name} a owl:{kind}Property ; rdfs:domain life:OldAgeDefinition ; rdfs:range {range_} ; {extra} "
        'rdfs:comment "Added by a test." .\n'
    )


def another_old_age(life: Copy) -> None:
    fields = {
        "comesTo": "life:Species_Morrow",
        "warningSign": "life:WarningSign_Fading",
        "fullLifeDays": 10,
        "nearDays": 2,
        "goodbyeDays": 3,
    }
    life.add("OldAge_Mayfly", "OldAgeDefinition", **fields)


def seen(second: int, **changed: object) -> Callable[[Copy], object]:
    """Fern's player sees something else, or sees it at another time."""
    return told(
        lambda t: (
            t["Story"]["worlds"][0]["inputs"][0].update(second=second),
            t["Story"]["worlds"][0]["inputs"][0]["payload"].update(changed),
        )
    )


BROKEN: dict[str, Case] = {
    # What old age can say
    "an end with a day's notice": Case(
        age(goodbyeDays=1), "OldAge_Morrow.goodbyeDays: A player always has at least three days with a pet", "GoodbyeDaysField"
    ),
    "an end without a goodbye": Case(age(goodbyeDays=None), "OldAge_Morrow.goodbyeDays"),
    "an end that nothing shows": Case(age(warningSign=None), "OldAge_Morrow.warningSign"),
    "something that takes days away": Case(age(longerBy=[{"moreDays": -30}]), "OldAge_Morrow.longerBy[0].moreDays"),
    "a schema in which hunger brings the end near": Case(
        lambda c: c.append("schema/life/definitions.ttl", new_field("nearWhen", "life:Test")),
        "OldAgeDefinition.nearWhen holds a Test, so something besides age could bring the end of a life near (rule: Game 5)",
        "check_only_age_ends_a_full_life",
    ),
    "a schema in which something makes a life shorter": Case(
        lambda c: c.append(
            "schema/life/definitions.ttl", new_field("lessBy", "xsd:double", 'life:unit life:Offset ; life:moreMeans "longer" ;')
        ),
        "OldAgeDefinition.lessBy can be below 0, so something could make a life shorter (rule: Game 5)",
    ),
    "a species that grows old in two ways": Case(another_old_age, "Species_Morrow grows old in two ways: OldAge_Mayfly and OldAge_Morrow"),
    "an end that never comes": Case(age(onlyWhen=[{"quantity": "life:State_Intact", "atLeast": 0.5}]), "OldAge_Morrow never ends a life: "),
    "days that nobody is ever given": Case(
        age(longerBy=[{"moreDays": 30, "scaledBy": [{"quantity": "life:State_Intact"}]}]),
        "OldAge_Morrow.longerBy[0] never gives anybody a day",
    ),
    "an end that asks about somebody else": Case(
        age(onlyWhen=[SLEEP, {"expects": "life:Dimension_Comforting", "about": "Other", "atLeast": 0.1}]),
        "OldAge_Morrow.onlyWhen[1] speaks of a Other",
    ),
    "a system that takes lives and doesn't look who was told": Case(
        lambda c: c.edit("data/life/systems.jsonld", '"life:Pethood", "life:LastDays",', '"life:Pethood",'),
        "System_Dying writes Death, but doesn't know of LastDays, so a pet could die of age before its player saw that",
    ),
    # Who died of it
    "a death of both": Case(
        rue_died(
            1099 * DAY,
            nearSeenSecond=1000 * DAY,
            ailments=[starving(playerSawSecond=1081 * DAY)],
            death={"second": 1099 * DAY, "ofOldAge": True, "diedOf": 7},
        ),
        "Whoever dies of an ailment doesn't die of old age: give diedOf or ofOldAge, and not both",
    ),
    "an old pet found dead by a player who never knew": Case(
        rue_died(1099 * DAY), "Rue died of old age, but its player never saw that its end was near (rule: Game 5)", "check_pets_die_fairly"
    ),
    "a pet that died of age out of nowhere": Case(
        rue_died(1099 * DAY, nearSecond=None), "Rue died of old age, but it never showed that its end was near (rule: Game 5)"
    ),
    "a goodbye of a day": Case(
        rue_died(1099 * DAY, nearSeenSecond=1098 * DAY),
        "Rue died of old age 1 days after its player saw that its end was near, and there are always 3 (rule: Game 5)",
    ),
    "hunger that passes for old age": Case(
        rue_died(1099 * DAY, nearSeenSecond=1000 * DAY, ailments=[starving()]),
        "Rue died of old age, but it had Illness_Starvation, which can kill and has a warning and a time of its own (rule: Game 5)",
    ),
    "hunger that was seen, and still passes for old age": Case(
        rue_died(1099 * DAY, nearSeenSecond=1000 * DAY, ailments=[starving(playerSawSecond=1081 * DAY)]),
        "Rue died of old age, but it had Illness_Starvation",
    ),
    "a player who foresaw it": Case(
        told(lambda t: t["Rue"].update(nearSeenSecond=NEAR - DAY)), "but nobody could see that its end was near before it was"
    ),
    "an egg near the end of its life": Case(lambda life: life.retell("two-eggs", lambda t: egg_in(t).update(nearSecond=0)), "nearSecond"),
    # What stories claim
    "seeing an end that isn't near": Case(
        seen(1000 * DAY + 60, onsetSecond=990 * DAY), "has been near the end of its life since 85536000, but nobody in FernsWorld has"
    ),
    "a pet that must die unseen": Case(
        told(lambda t: t["Story"]["must"].append({"inSomeWorld": [t["Story"]["mustNever"].pop()]})),
        "Rue is a pet, and its player never sees any warning by",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def without_long_life(blocks: dict[str, dict]) -> None:
    for block in (block for block in blocks.values() if "foundsAlleles" in block):
        block["foundsAlleles"] = [allele for allele in block["foundsAlleles"] if allele["gene"] != "life:Gene_LongLife"]


def without_old_age(life: Copy) -> None:
    life.remove("OldAge_Morrow", "WarningSign_Fading", "Expression_Fading", "Trait_Vigor", "Influence_GeneOnVigor")
    life.remove("Influence_EnergyOnVigor", "Influence_TouchOnVigor", "Gene_LongLife")
    life.found(without_long_life)
    (life.root / "ontology/samples/stories/long-life.jsonld").unlink()


HONEST = {
    "a game in which nobody dies of age": without_old_age,
    "an end that waits for nothing": age(onlyWhen=None),
    "a life that nothing makes longer": lambda c: (
        c.set("OldAge_Morrow", longerBy=None),
        c.set("Gene_LongLife", keptFor="A game in which families grow old."),
        c.set("Trait_Vigor", keptFor="A game in which care makes lives longer."),
    ),
    "a pet that died of age, long since understood": rue_died(1099 * DAY, nearSeenSecond=1000 * DAY),
    "a pet with a cold that died of age": rue_died(1099 * DAY, nearSeenSecond=1000 * DAY, ailments=[starving(illness="life:Illness_Cold")]),
    "a pet that got over its hunger and died of age": rue_died(
        1099 * DAY, nearSeenSecond=1000 * DAY, ailments=[starving(playerSawSecond=1081 * DAY, endedSecond=1082 * DAY)]
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


@pytest.mark.parametrize("change", [age(fullLifeDays=2000), age(goodbyeDays=400)])
def test_how_long_a_life_is_is_tuned_so_a_story_is_only_reported(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert any("Fern can't die of age before" in line for line in life.outdated())


# ---- When it ends, as docs/SIMULATION.md has it ----


@dataclass
class Old:
    """A life that is lived day by day. Days are counted from hatching."""

    vigor: float = 0.4
    long_life: float = 0.5
    near: int | None = None
    saw: int | None = None

    def end(self) -> float:
        rules = real().entry("OldAge_Morrow")
        by = {"Gene_LongLife": self.long_life, "Trait_Vigor": self.vigor}
        return rules["fullLifeDays"] + sum(more["moreDays"] * by[more["scaledBy"][0]["quantity"]] for more in rules["longerBy"])

    def day(self, today: int, looks: bool, at_peace: bool, deadly: bool) -> bool:
        """Whether it dies of old age today."""
        rules = real().entry("OldAge_Morrow")
        if self.near is None and today >= self.end() - rules["nearDays"]:
            self.near = today
        gone = self.saw is not None and today >= self.saw + rules["goodbyeDays"] and today >= self.end()
        if self.near is not None and looks and self.saw is None:
            self.saw = today
        return gone and at_peace and not deadly


def lived(chance: random.Random, looks_from: int = 0, days: int = 4000) -> tuple[Old, int | None]:
    pet = Old(chance.random(), chance.random())
    for today in range(days):
        pet.vigor = min(1.0, max(0.0, pet.vigor + chance.uniform(-0.02, 0.02)))
        if pet.day(today, today >= looks_from and chance.random() < 0.3, chance.random() < 0.6, chance.random() < 0.05):
            return pet, today
    return pet, None


def test_everybody_lives_a_full_life_and_is_seen_off() -> None:
    rules, chance = real().entry("OldAge_Morrow"), random.Random(5)
    for _ in range(60):
        pet, died = lived(chance)
        assert died is not None and died >= rules["fullLifeDays"], "no care, however bad, makes a life shorter"
        assert pet.near is not None and pet.saw is not None and pet.near <= pet.saw <= died - rules["goodbyeDays"]


def test_nobody_dies_of_age_until_their_player_has_looked() -> None:
    chance = random.Random(6)
    goodbye = real().entry("OldAge_Morrow")["goodbyeDays"]
    for _ in range(20):
        pet, died = lived(chance, looks_from=2500)
        assert died is not None and died >= 2500 + goodbye
    assert lived(chance, looks_from=9999)[1] is None


def test_genes_and_a_good_life_only_ever_add_days() -> None:
    least = Old(0, 0).end()
    assert least == real().entry("OldAge_Morrow")["fullLifeDays"]
    assert least < Old(1, 0).end() < Old(1, 1).end() and least < Old(0, 1).end()


def test_the_rules_tell_a_player_so() -> None:
    o = real()
    five, twelve = (o.rules[label] for label in ("Game 5", "Game 12"))
    assert "lives its full life" in five.statement and "Nothing but age brings it on" in five.statement
    assert "Old age is no danger" in twelve.statement
    assert old_age_of(o, "Species_Morrow") is not None and old_age_of(real("calm"), "Species_Morrow") is None
