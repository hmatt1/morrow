"""Old age: a life that nothing else ends does end, gently and seen from afar, and never as a way around a warning."""

from __future__ import annotations

import random
from collections.abc import Callable
from dataclasses import dataclass

import pytest
from conftest import Case, Copy, forgets, real
from living import HOUR, MINUTE, Between, Room
from morrow_ontology.causality import Scene, reach
from morrow_ontology.structure import old_age_of

DAY = 86400
NEAR = 130 * DAY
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


def on_a_visit(**ends: int) -> Callable[[Copy], object]:
    """Bramble was with Rue as it died, or had been."""

    def change(told: dict[str, dict]) -> None:
        homes = {"ourHomeKey": told["RuesWilds"]["key"], "theirHomeKey": "cedar/1/2", "theirWorldKey": "cedar", "theirBranch": "1"}
        visit = {
            "visitKey": "birch-01+cedar-02",
            "serial": 40,
            "ourPet": "life:Rue",
            "ourSide": "First",
            "guest": "life:Bramble",
            "commonRules": 1,
        }
        when = {"happensIn": told["Rue"]["whereabouts"]["inPlace"], "startSecond": 149 * DAY - 600, "eventsPlayed": 0, **ends}
        world = told["RuesWorld"]
        world["visits"] = [{**homes, **visit, **when}]
        descent = {"foundedIn": "cedar"}
        told["Bramble"] = {"@id": "life:Bramble", "@type": "Outsider", "key": "cedar/1/5", "geneticOrigin": "cedar/1/5", "descent": descent}
        next(one for one in told["Story"]["worlds"] if one["world"] == world["@id"])["holds"].append("life:Bramble")

    return lambda life: (rue_died(149 * DAY, nearSeenSecond=135 * DAY)(life), told(change)(life))


def starving(**fields: object) -> dict:
    return {"serial": 7, "illness": "life:Illness_Starvation", "onsetSecond": 145 * DAY, **fields}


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


def without_long_life(blocks: dict[str, dict]) -> None:
    for block in (block for block in blocks.values() if "foundsAlleles" in block):
        block["foundsAlleles"] = [allele for allele in block["foundsAlleles"] if allele["gene"] != "life:Gene_LongLife"]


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
    "days that nobody is ever given": Case(lambda c: c.found(without_long_life), "OldAge_Morrow.longerBy[0] never gives anybody a day"),
    "days that a bad day takes away": Case(
        age(longerBy=[{"moreDays": 30, "scaledBy": [{"quantity": "life:State_Stress"}]}]),
        "Only what somebody inherited and what they have become over a long time gives them more days",
        "OnlyWhatLastsRule",
    ),
    "days for whoever has less of something": Case(
        age(longerBy=[{"moreDays": 30, "scaledBy": [{"quantity": "life:Trait_Vigor", "inverted": True}]}]),
        "genes and traits, and never less of one",
        "OnlyWhatLastsRule",
    ),
    "days that are gone with whoever it was fond of": Case(
        age(longerBy=[{"moreDays": 30, "scaledBy": [{"quantity": "life:Reading_Partnership"}]}]),
        "Only what somebody inherited and what they have become over a long time gives them more days",
        "OnlyWhatLastsRule",
    ),
    "an old age that looks like a cold": Case(
        lambda c: c.set("Illness_Cold", warningSign=["life:WarningSign_Sneezing", "life:WarningSign_Fading"]),
        "OldAge_Morrow shows by WarningSign_Fading, and so does Illness_Cold: nobody could tell which it is",
    ),
    "an egg from somebody who must be old and young at once": Case(
        lambda c: c.set("Pairing_Friends", alsoWhen=[{"duringStage": "life:LifeStage_Adolescent"}, {"nearItsEnd": True}]),
        "Pairing_Friends can never come about: there is no age at which it could",
    ),
    "a home that is near its end": Case(
        lambda c: c.set("HomePolicy_Family", admitWhen=[{"nearItsEnd": False}]), "asks what only a creature has (nearItsEnd)"
    ),
    "a grown pet that knows nothing of its age": Case(
        lambda c: c.set("Illness_Cold", setsInWhen=[{"quantity": "life:State_Infection", "atLeast": 0.3}, {"nearItsEnd": True}]),
        "System_Sickening looks at Illness_Cold.setsInWhen[1], but doesn't know of LastDays",
        "check_systems_know_enough",
    ),
    "an action that asks for its age of somebody who can't tell": Case(
        lambda c: (c.set("Action_Hop", onlyWhen=[{"nearItsEnd": False}]), forgets("Deciding", "LastDays")(c)),
        "System_Deciding looks at Action_Hop.onlyWhen[0], but doesn't know of LastDays",
        "check_systems_know_enough",
    ),
    "one that only asks as it is done": Case(
        lambda c: (c.set("Action_Hop", endsWhen=[{"nearItsEnd": True}]), forgets("Resolving", "LastDays")(c)),
        "System_Resolving looks at Action_Hop.endsWhen[0], but doesn't know of LastDays",
    ),
    "a push that asks for it by a circumstance": Case(
        lambda c: (
            c.add("Circumstance_Spent", "CircumstanceDefinition", onlyWhen=[{"nearItsEnd": True}]),
            c.set("Influence_ColdAirOnOldBones", onlyWhen=[{"circumstance": "life:Circumstance_Spent"}]),
            forgets("Physiology", "LastDays")(c),
        ),
        "System_Physiology looks at Circumstance_Spent.onlyWhen[0], but doesn't know of LastDays",
    ),
    "a happening that asks for it": Case(
        lambda c: (c.set("Happening_Birthday", onlyWhen=[{"nearItsEnd": False}]), forgets("Surrounding", "LastDays")(c)),
        "System_Surrounding looks at Happening_Birthday.onlyWhen[0], but doesn't know of LastDays",
    ),
    "an end that asks about somebody else": Case(
        age(onlyWhen=[SLEEP, {"expects": "life:Dimension_Comforting", "about": "Other", "atLeast": 0.1}]),
        "OldAge_Morrow.onlyWhen[1] speaks of a Other",
    ),
    "a system that takes lives and doesn't look who was told": Case(
        lambda c: c.edit("data/life/systems.jsonld", '"life:Pethood", "life:LastDays",', '"life:Pethood",'),
        "System_Dying writes Death, but doesn't know of LastDays, so a pet could die of age before its player saw that",
    ),
    "an end that doesn't look who has just asked for something": Case(
        forgets("Dying", "CurrentIntent"),
        "System_Dying ends lives, and never in the moment somebody does something with whoever it is, but doesn't know of CurrentIntent",
        "check_systems_know_enough",
    ),
    "an end that sees what others want and not what it wants itself": Case(
        lambda c: c.edit(
            "data/life/systems.jsonld",
            '"life:CurrentActivity", "life:CurrentIntent", "life:AfterEffects"',
            '"life:CurrentActivity", "life:AfterEffects"',
        ),
        "never in the moment whoever it is does or wants something, or has a friend there, but doesn't know of CurrentIntent",
        "check_systems_know_enough",
    ),
    "an end that waits for music": Case(
        age(onlyWhen=[SLEEP, {"quantity": "life:Signal_Festivity", "atLeast": 0.1}]),
        "OldAge_Morrow.onlyWhen[1] waits for Signal_Festivity, but Happening_Birthday.emits[0] gives that too",
    ),
    "an end that waits to be held": Case(
        age(onlyWhen=[{"quantity": "life:Signal_GentleTouch", "atLeast": 0.1}]),
        "OldAge_Morrow.onlyWhen[0] waits for Signal_GentleTouch, but Action_Cuddle.emits[0] gives that too",
    ),
    "an end in the middle of a visit": Case(
        forgets("Dying", "Visits"),
        "never in the moment whoever it is does or wants something, or has a friend there, but doesn't know of Visits",
        "check_systems_know_enough",
    ),
    "an end beside somebody it can't tell from anybody": Case(
        lambda c: (
            age(onlyWhen=[SLEEP, {"quantity": "life:Reading_Partnership", "atLeast": 0}])(c),
            forgets("Dying", "Relations")(c),
        ),
        "System_Dying looks at OldAge_Morrow.onlyWhen[1], but doesn't know of Relations",
        "check_systems_know_enough",
    ),
    "days for something that Aging never sees": Case(
        forgets("Aging", "TraitLevels"), "System_Aging looks at OldAge_Morrow.longerBy[1].scaledBy[0], but doesn't know of TraitLevels"
    ),
    # Who died of it
    "a death of both": Case(
        rue_died(
            149 * DAY,
            nearSeenSecond=135 * DAY,
            ailments=[starving(playerSawSecond=146 * DAY)],
            death={"second": 149 * DAY, "ofOldAge": True, "diedOf": 7},
        ),
        "Whoever dies of an ailment doesn't die of old age: give diedOf or ofOldAge, and not both",
    ),
    "an old pet found dead by a player who never knew": Case(
        rue_died(149 * DAY), "Rue died of old age, but its player never saw that its end was near (rule: Game 5)", "check_pets_die_fairly"
    ),
    "a pet that died of age out of nowhere": Case(
        rue_died(149 * DAY, nearSecond=None), "Rue died of old age, but it never showed that its end was near (rule: Game 5)"
    ),
    "a goodbye of a day": Case(
        rue_died(149 * DAY, nearSeenSecond=148 * DAY),
        "Rue died of old age 1 days after its player saw that its end was near, and there are always 3 (rule: Game 5)",
    ),
    "hunger that passes for old age": Case(
        rue_died(149 * DAY, nearSeenSecond=135 * DAY, ailments=[starving()]),
        "Rue died of old age, but it had Illness_Starvation, which can kill and has a warning and a time of its own (rule: Game 5)",
    ),
    "hunger that ended after it was dead": Case(
        rue_died(149 * DAY, nearSeenSecond=135 * DAY, ailments=[starving(playerSawSecond=146 * DAY, endedSecond=149 * DAY + 60)]),
        "Rue died of old age, but it had Illness_Starvation",
    ),
    "an end while its friend was there": Case(
        on_a_visit(endedSecond=149 * DAY + 60), "Rue died of old age, but it was with Bramble on birch-01+cedar-02 then"
    ),
    "an end on a visit that isn't over": Case(on_a_visit(), "and nobody does in the middle of a visit"),
    "hunger that was seen, and still passes for old age": Case(
        rue_died(149 * DAY, nearSeenSecond=135 * DAY, ailments=[starving(playerSawSecond=146 * DAY)]),
        "Rue died of old age, but it had Illness_Starvation",
    ),
    "a player who foresaw it": Case(
        told(lambda t: t["Rue"].update(nearSeenSecond=NEAR - DAY)), "but nobody could see that its end was near before it was"
    ),
    "an egg near the end of its life": Case(lambda life: life.retell("two-eggs", lambda t: egg_in(t).update(nearSecond=0)), "nearSecond"),
    # What stories claim
    "seeing an end that isn't near": Case(
        seen(135 * DAY + 60, onsetSecond=131 * DAY), "has been near the end of its life since 11318400, but nobody in FernsWorld has"
    ),
    "a pet that must die unseen": Case(
        told(lambda t: t["Story"]["must"].append({"inSomeWorld": [t["Story"]["mustNever"].pop()]})),
        "Rue is a pet, and its player never sees any warning by",
    ),
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def without_old_age(life: Copy) -> None:
    life.remove("OldAge_Morrow", "WarningSign_Fading", "Expression_Fading", "Trait_Vigor", "Influence_GeneOnVigor")
    life.remove("Influence_EnergyOnVigor", "Influence_TouchOnVigor", "Influence_PartnerCompanyOnVigor", "Gene_LongLife")
    life.found(without_long_life)
    (life.root / "ontology/samples/stories/long-life.jsonld").unlink()


HONEST = {
    "anything at all that asks whether somebody is near their end": lambda c: (
        c.set("Action_Hop", onlyWhen=[{"nearItsEnd": False}]),
        c.set("Influence_ColdAirOnOldBones", onlyWhen=[{"nearItsEnd": True}]),
        c.set("Influence_EnergyOnVigor", onlyWhen=[{"nearItsEnd": False}]),
        c.set("Happening_Birthday", onlyWhen=[{"nearItsEnd": False}]),
    ),
    "a pet whose friend had just left": on_a_visit(endedSecond=149 * DAY - 60),
    "a game in which nobody dies of age": without_old_age,
    "an end that waits for nothing": age(onlyWhen=None),
    "an end that waits until its partner is there, or it has none": age(
        onlyWhen=[
            SLEEP,
            {"anyOf": [{"quantity": "life:Reading_Partnership", "atLeast": 0}, {"quantity": "life:State_Company", "atLeast": 0.2}]},
        ]
    ),
    "a life that nothing makes longer": lambda c: (
        c.set("OldAge_Morrow", longerBy=None),
        c.set("Gene_LongLife", keptFor="A game in which families grow old."),
        c.set("Trait_Vigor", keptFor="A game in which care makes lives longer."),
    ),
    "a pet that died of age, long since understood": rue_died(149 * DAY, nearSeenSecond=135 * DAY),
    "a pet with a cold that died of age": rue_died(149 * DAY, nearSeenSecond=135 * DAY, ailments=[starving(illness="life:Illness_Cold")]),
    "a pet that got over its hunger and died of age": rue_died(
        149 * DAY, nearSeenSecond=135 * DAY, ailments=[starving(playerSawSecond=146 * DAY, endedSecond=147 * DAY)]
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


@pytest.mark.parametrize("change", [age(fullLifeDays=240), age(goodbyeDays=60)])
def test_how_long_a_life_is_is_tuned_so_a_story_is_only_reported(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert any("Fern can't die of age before" in line for line in life.outdated())


def test_a_change_is_checked_against_what_has_passed_before(life: Copy) -> None:
    """Only what has changed is looked at again. What that names hasn't, and still counts for whether it may be named there."""
    assert life.problems() == []
    age(longerBy=[{"moreDays": 30, "scaledBy": [{"quantity": "life:State_Stress"}]}])(life)
    assert any("Only what somebody inherited" in problem for problem in life.problems())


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


def lived(chance: random.Random, looks_from: int = 0, days: int = 500) -> tuple[Old, int | None]:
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
        pet, died = lived(chance, looks_from=300)
        assert died is not None and died >= 300 + goodbye
    assert lived(chance, looks_from=9999)[1] is None


def test_genes_and_a_good_life_only_ever_add_days() -> None:
    least = Old(0, 0).end()
    assert least == real().entry("OldAge_Morrow")["fullLifeDays"]
    assert least < Old(1, 0).end() < Old(1, 1).end() and least < Old(0, 1).end()


def test_whoever_has_a_partner_around_lives_longer() -> None:
    """Said by what being with one does to a trait. A friend it does the same with, and as often, isn't the same."""
    vigor = {}
    for partners in (False, True):
        room = Room(real())
        pip = room.add("Pip")
        room.add("Moss")
        if partners:
            pip.relations["Moss"], pip.bonds["Moss"] = Between(), -30.0 * DAY
        for _ in range(60):
            room.do("SnuggleUp", "Moss", 30 * MINUTE, other="Pip")
            room.rest(room.now + HOUR)
        vigor[partners] = Old(pip.levels["Trait_Vigor"]).end()
    assert vigor[True] > vigor[False]


# ---- Never in the moment somebody is with it ----


@dataclass
class Night:
    """The boundaries of one night, a minute apart, in which it is old enough and all else is so. Dying goes by what it is handed: what it
    felt in the step before, and whatever else of these the ontology says it knows."""

    does: tuple[str, int] = ("Action_Sleep", 0)  # what it is doing, and since when
    felt: str = "Action_Sleep"  # what it was doing in the step before, which is what the exposures of that step tell
    with_it: str | None = None  # what somebody else does with it
    asked: str | None = None  # what somebody has asked for and nobody has settled
    dead: int | None = None

    def boundary(self, now: int, cuddle: str | None, knows: set[str]) -> None:
        self.asked = None
        if cuddle == "begins":  # Resolving: it is woken, and held
            self.does, self.with_it = ("nothing", now), "Action_Cuddle"
        elif cuddle == "is asked for":
            self.asked = "Action_Cuddle"
        elif cuddle == "ends":
            self.with_it = None
        elif self.does[0] == "nothing" and self.with_it is None:
            self.does = ("Action_Sleep", now)
        asleep = self.felt == "Action_Sleep"
        goes_on = "CurrentActivity" not in knows or (self.does[0] == self.felt and self.does[1] < now and self.with_it is None)
        unasked = "CurrentIntent" not in knows or self.asked is None
        if self.dead is None and asleep and goes_on and unasked:
            self.dead = now
        self.felt = self.does[0]


def dying_knows(*without: str) -> set[str]:
    dying = real().entry("System_Dying")
    return {name for key in ("reads", "sees") for name in dying[key]} - set(without)


@pytest.mark.parametrize("cuddle", ["begins", "is asked for"])
def test_nobody_dies_in_the_second_somebody_takes_it_in_their_arms(cuddle: str) -> None:
    """Its time comes at the very boundary at which its owner picks it up, asleep as it was until then."""
    for without, dies_then in (((), False), (("CurrentActivity", "CurrentIntent"), True)):
        night = Night()
        night.boundary(60, cuddle, dying_knows(*without))
        assert (night.dead == 60) == dies_then, "and by what the step before was like alone it would"
        night.boundary(120, "ends" if cuddle == "begins" else None, dying_knows(*without))
        for now in range(180, 600, 60):
            night.boundary(now, None, dying_knows(*without))
        assert night.dead is not None and night.dead > 60 or dies_then, "it falls asleep again, and then its time has come"


def test_it_ends_as_it_sleeps_and_nobody_is_there() -> None:
    chance = random.Random(9)
    for _ in range(200):
        night, held = Night(), False
        for now in range(60, 3600, 60):
            what = None
            if chance.random() < 0.3:
                what, held = ("ends" if held else "begins"), not held
            night.boundary(now, what, dying_knows())
            if night.dead == now:
                assert not held and what is None and night.felt == "Action_Sleep"


def test_eggs_come_once_grown_and_until_the_end_is_near_however_long_a_life_is() -> None:
    """Somebody who lives for half a year can have young long after another of the same age no longer does."""
    o, can = real(), reach(real())
    pairing, rules = o.entry("Pairing_Friends"), o.entry("OldAge_Morrow")
    grown, first = o.entry("LifeStage_Adult")["startsAtDay"], rules["fullLifeDays"] - rules["nearDays"]
    last = first + sum(more["moreDays"] for more in rules["longerBy"])

    def possible(age: float, near: bool | None = None) -> bool:
        asked = pairing["alsoWhen"] if near is None else tuple(t for t in pairing["alsoWhen"] if t.get("nearItsEnd") is None)
        assert any(test.get("nearItsEnd") is False for test in pairing["alsoWhen"])
        return can.obstacle(asked, Scene({"Self": ("Self", "Creature"), "Other": ("Other", "Guest")}, ages=(age, age + 0.5))) is None

    assert not possible(grown - 1) and possible(grown) and possible(first + 1) and possible(last - 1) and not possible(last + 1)
    assert possible(last + 1, near=True), "and it is nothing but the end of its life that stands in the way"


def test_the_rules_tell_a_player_so() -> None:
    o = real()
    five, twelve = (o.rules[label] for label in ("Game 5", "Game 12"))
    assert "lives its full life" in five.statement and "Nothing but age brings it on" in five.statement
    assert "Old age is no danger" in twelve.statement
    assert old_age_of(o, "Species_Morrow") is not None and old_age_of(real("calm"), "Species_Morrow") is None
