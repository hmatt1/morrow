"""Groups: that a game without them is the same as before, that being a pet is what protects a pet, what the build refuses to say of a
group, and that the method in docs/SIMULATION.md, section 18, keeps the promises its stories make."""

from __future__ import annotations

import json
import random
import re
import shutil
from collections import Counter
from collections.abc import Callable
from fractions import Fraction

import pytest
from conftest import WITH_GROUPS, Case, Copy, real, scale_numbers
from morrow_ontology import atlas
from morrow_ontology.cli import ROOT, find_problems, generate
from morrow_ontology.model import MANIFEST, MODULES, Component, Ontology, data_files, directions, load
from morrow_ontology.population import gene_pool, genome_of, lives_of
from morrow_ontology.stories import outdated, read_all
from morrow_ontology.structure import plain

THERE = all((ROOT / "ontology/schema" / name).is_dir() for name in MODULES)
needs_groups = pytest.mark.skipif(not THERE, reason="this copy has no groups")

DAY = 86400
BEGINS = 100 * DAY  # when most stories of groups begin
VALLEY, AGES = "wild-valley", "behavior-first"
DEFINED = {VALLEY: "valley", AGES: "kinds"}


def alter(direction: str, name: str, **fields: object) -> Callable[[Copy], object]:
    """Changes fields of one definition of a direction. None removes a field."""

    def change(life: Copy) -> None:
        path = life.root / "ontology/samples/directions" / direction / f"{DEFINED[direction]}.jsonld"
        document = json.loads(path.read_text(encoding="utf-8"))
        node = next(node for node in document["@graph"] if node["@id"] == f"life:{name}")
        node.update(fields)
        for key in (key for key, value in fields.items() if value is None):
            del node[key]
        path.write_text(json.dumps(document), encoding="utf-8")

    return change


def add_to(direction: str, *nodes: dict) -> Callable[[Copy], object]:
    def change(life: Copy) -> None:
        path = life.root / "ontology/samples/directions" / direction / f"{DEFINED[direction]}.jsonld"
        document = json.loads(path.read_text(encoding="utf-8"))
        document["@graph"] += nodes
        path.write_text(json.dumps(document), encoding="utf-8")

    return change


def told(direction: str, file: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    """Changes one story of a direction."""
    return lambda life: life.retell(f"../directions/{direction}/stories/{file}", change)


def also(name: str, cls: str, **fields: object) -> Callable[[dict[str, dict]], object]:
    return lambda told: told.update({name: {"@id": f"life:{name}", "@type": cls, **fields}})


def claims(says: str, *claim: dict) -> Callable[[dict[str, dict]], object]:
    return lambda told: told["Story"].setdefault(says, []).extend(claim)


def asks(second: int, **payload: object) -> Callable[[dict[str, dict]], object]:
    asked = {"inputId": f"asked-{second}", "second": second, "sequence": 9, "payload": payload}
    return lambda told: told["Story"].setdefault("inputs", []).append(asked)


def some(group: str, circumstance: str, second: int = BEGINS + 1000 * DAY) -> dict:
    return {"someOf": f"life:{group}", "areIn": f"life:Circumstance_{circumstance}", "atSecond": second}


def tells(group: str, turn: str, other: str | None = None, second: int = BEGINS + 1000 * DAY) -> dict:
    return {"chronicleOf": f"life:{group}", "tellsOf": turn, "bySecond": second, **({"withGroup": f"life:{other}"} if other else {})}


# ---- A game without groups ----


def without_groups(life: Copy) -> Ontology:
    """The same ontology without the module: its folders, and the two directions that use it."""
    for part, name in ((part, name) for part in ("schema", "shapes", "data") for name in MODULES):
        shutil.rmtree(life.root / "ontology" / part / name)
    for name in WITH_GROUPS:
        shutil.rmtree(life.root / "ontology/samples/directions" / name)
    return load(life.root)


@needs_groups
def test_everything_else_builds_without_groups(life: Copy) -> None:
    """With the samples and without, with every other direction, and with every story."""
    o = without_groups(life)
    assert find_problems(o) == [] and outdated(o) == []
    assert find_problems(load(life.root, samples=False), samples=False) == []
    left = directions(life.root)
    assert left == [name for name in directions(ROOT) if name not in WITH_GROUPS] and len(left) >= 6
    for name in left:
        assert life.problems(direction=name) == [] and life.outdated(direction=name) == real_outdated(name), name


def real_outdated(direction: str) -> list[str]:
    return outdated(real(direction))


@needs_groups
def test_a_game_without_groups_is_the_same_game(life: Copy) -> None:
    """Every class, definition, system and rule there is without the module is letter for letter what it is with it. All that differs is
    that entities of the module own some components too."""
    bare, full = without_groups(life), real()
    extra = {name for name in {**full.classes, **full.entities} if full.in_module(name)}
    assert extra and set(full.classes) - set(bare.classes) == extra & set(full.classes)
    assert set(full.entities) - set(bare.entities) == extra & set(full.entities)
    for name, cls in bare.classes.items():
        same = full.classes[name]
        assert (cls.comment, cls.root, cls.recognized_by) == (same.comment, same.root, same.recognized_by), name
        assert cls.fields == same.fields, name
        if isinstance(cls, Component):
            assert cls.owned_by == tuple(owner for owner in same.owned_by if owner not in extra), name
            assert (cls.write_once, cls.sets_aside) == (same.write_once, same.sets_aside), name
    assert {name: plain(entry) for name, entry in bare.entries.items()} == {
        name: plain(entry) for name, entry in full.entries.items() if not full.files[name].startswith("data/population/")
    }
    assert bare.rules == full.rules


@needs_groups
def test_nobody_reads_of_groups_outside_their_own_chapter(life: Copy) -> None:
    """The pages of a game without groups are these without that chapter and the two directions."""
    pages, bare = generate(real()), generate(without_groups(life))
    whole = pages["docs/REFERENCE.md"]
    alone = whole[: whole.index("\n\n## Groups\n")].replace("\n6. [Groups](#groups): the same for herds and thickets", "")
    assert alone == bare["docs/REFERENCE.md"].rstrip("\n")
    page = pages["ATLAS.md"]
    chapter = page[page.index("## When there are groups") : page.index("## How to add something")]
    rest = [
        line for line in page.replace(chapter, "").splitlines() if not line.startswith(tuple(f"| **{plain_name(n)}**" for n in WITH_GROUPS))
    ]
    assert rest == bare["ATLAS.md"].splitlines()


def plain_name(direction: str) -> str:
    return direction.replace("-", " ")


@needs_groups
def test_nothing_outside_the_module_names_anything_in_it() -> None:
    folder = ROOT / "ontology"
    module = "\n".join(path.read_text(encoding="utf-8") for path in (folder / "schema/population").glob("*.ttl"))
    declared = set(re.findall(r"^life:(\w+) a owl:", module, re.MULTILINE))
    assert {"Population", "Cohort", "lives", "WayOfLifeDefinition"} <= declared
    others = [path for part in ("schema", "shapes") for path in (folder / part).glob("*/*.ttl") if path.parent.name not in MODULES]
    others += [path for path in data_files(folder, samples=True) if path.parent.name not in MODULES]
    others += [folder / "rules.ttl", *(folder / "samples/stories").glob("*.jsonld")]
    for path in others:
        named = set(re.findall(r"life:(\w+)", path.read_text(encoding="utf-8")))
        assert not named & declared, path


# ---- What the build refuses ----

GENE_SHARES = """life:geneShares a owl:DatatypeProperty ;
    life:keyedBy life:GeneDefinition ;
    rdfs:domain life:LivedUntil ;
    rdfs:range xsd:double ;
    life:unit life:Level ; life:moreMeans "the gene is more common" ;
    rdfs:comment "Added by a test." ."""
RULES = {"@id": "life:PopulationRules_Other", "@type": "PopulationRulesDefinition", "summary": "Added by a test."}
RULES |= {"changesEveryDays": 1, "skipsEveryDays": 1, "petWantsPerDay": 1, "likenessesKept": 1}
STRENGTH, ENERGY = {"quantity": "life:Trait_MuscleStrength"}, {"quantity": "life:State_Energy"}
NEVER = {"quantity": "life:State_Incubation"}  # only an egg has that
HUNTS = {"eats": "life:Species_Morrow", "wantsPerDay": 0.2}

LIVED = {
    "a way of life without numbers for groups": Case(
        lambda c: _without(c, "PopulationRules_Standard"),
        "exactly one PopulationRulesDefinition where there is a way of life, not 0",
        direction=VALLEY,
    ),
    "two sets of numbers for groups": Case(
        add_to(VALLEY, RULES), "exactly one PopulationRulesDefinition where there is a way of life, not 2", direction=VALLEY
    ),
    "a gene pool in the save": Case(
        lambda c: c.append("schema/population/population.ttl", GENE_SHARES),
        "LivedUntil.geneShares would save something inherited of a group as a whole: it is in the genomes",
        "check_no_pool_is_saved",
    ),
    "the same food twice": Case(
        alter(VALLEY, "WayOfLife_Prowling", feedsOn=[HUNTS, {**HUNTS, "wantsPerDay": 1}]),
        "WayOfLife_Prowling.feedsOn names Species_Morrow twice",
        direction=VALLEY,
    ),
    "a deer that is a thing": Case(
        alter(VALLEY, "WayOfLife_Prowling", feedsOn=[{**HUNTS, "reachScaledBy": [{"quantity": "life:State_Intact", "of": "Thing"}]}]),
        "speaks of a Thing, but Species_Morrow is eaten as Other",
        direction=VALLEY,
    ),
    "a peril that depends on somebody else": Case(
        alter(VALLEY, "WayOfLife_Rooted", perils=[{"perilPerDay": 0.1, "perilScaledBy": [{**STRENGTH, "of": "Other"}]}]),
        "speaks of a Other, but a way of life is about one life by itself",
        direction=VALLEY,
    ),
    "a peril for who expects the worst": Case(
        alter(
            VALLEY,
            "WayOfLife_Rooted",
            perils=[{"perilPerDay": 0.1, "perilWhen": [{"expects": "life:Dimension_Safe", "about": "Other", "below": 0}]}],
        ),
        "asks what only a creature has (expects)",
        direction=VALLEY,
    ),
    "a peril nobody is ever in": Case(
        alter(VALLEY, "WayOfLife_Rooted", perils=[{"perilPerDay": 0.1, "perilWhen": [{**NEVER, "atLeast": 0.5}]}]),
        "WayOfLife_Rooted.perils[0] never does anything: Creature has no State_Incubation",
        direction=VALLEY,
    ),
    "a peril with no chance": Case(
        alter(VALLEY, "WayOfLife_Rooted", perils=[{"perilPerDay": 0}]), "never does anything: its perilPerDay is 0", direction=VALLEY
    ),
    "food out of everybody's reach": Case(
        alter(VALLEY, "WayOfLife_Prowling", feedsOn=[{**HUNTS, "reachScaledBy": [NEVER]}]),
        "WayOfLife_Prowling.feedsOn[0] never does anything: WayOfLife_Prowling.feedsOn[0].reachScaledBy[0] is always 0",
        direction=VALLEY,
    ),
    "a way of life that is over one day": Case(
        alter(VALLEY, "WayOfLife_Browsing", emits=[{"signal": "life:Signal_Exertion", "level": 1, "to": "Doer", "afterSeconds": 60}]),
        "A way of life is never Completed, so what it emits can't have afterSeconds",
        direction=VALLEY,
    ),
    "a way of life that gives to a place": Case(
        alter(VALLEY, "WayOfLife_Browsing", emits=[{"signal": "life:Signal_Exertion", "level": 1, "to": "Place"}]),
        "is to Place, but a WayOfLifeDefinition can only emit to Doer",
        direction=VALLEY,
    ),
    "a death that no writer spares": Case(
        lambda c: c.set("System_Turning", sparesPets=None),
        "System_Turning writes Death, so it must run for a Creature that has hatched, and never be handed an egg (rule: Game 10)",
    ),
    "a pet that can be eaten unawares": Case(
        lambda c: c.edit(
            "data/population/systems.jsonld", '"life:Unfollowed", "life:Pethood", "life:PetName"', '"life:Unfollowed", "life:PetName"'
        ),
        "System_Turning spares pets, but doesn't read Pethood, so it can't know who is one (rule: Game 5)",
    ),
    "somebody followed who is nobody": Case(
        lambda c: c.edit("data/population/systems.jsonld", '"life:Identity", "life:Lineage",', '"life:Lineage",'),
        "System_Following bringsWhole a Creature, but doesn't write its Identity, without which there can't be one",
    ),
}


def _without(life: Copy, name: str) -> None:
    path = life.root / "ontology/samples/directions" / VALLEY / "valley.jsonld"
    document = json.loads(path.read_text(encoding="utf-8"))
    document["@graph"] = [node for node in document["@graph"] if node["@id"] != f"life:{name}"]
    path.write_text(json.dumps(document), encoding="utf-8")


def began(turn: str = "Began", second: int = 0, **fields: object) -> dict:
    return {"toldSecond": second, "tellsOf": turn, "toldPlace": "life:Meadow", "livesThen": 3, **fields}


LIKENESS = {"likenesses": [{"likenessShows": {"species": "life:Species_Morrow"}, "stoodFor": 3}]}
IMPRESSION = {"cue": "life:Pip", "dimension": "life:Dimension_Fun", "how": "Lived", "asPartner": True, "lastSecond": 0}
IMPRESSION |= {"goodFading": 1, "goodLasting": 0, "badFading": 0, "badLasting": 0}
WILD = {"species": "life:Species_Morrow", "beganSecond": 0, "hatchedSecond": 0, "whereabouts": {"inPlace": "life:Meadow"}, "isPet": False}


def hungry(change: Callable[[dict[str, dict]], object], expected: str, holds: str | None = None) -> Case:
    """The story of the starving herd, changed."""
    return Case(told(VALLEY, "starving-herd", change), expected, holds, VALLEY)


STARTED = {
    "a pet that is one of a herd": hungry(
        lambda told: told["Pip"].update(partOf="life:Herd"),
        "whoever is part of a group has isPet false. (rule: Game 5)",
        "PetsAreNoneOfManyRule",
    ),
    "somebody followed who says nothing of being a pet": hungry(
        # Everybody is a pet of whom nothing else is said.
        lambda told: told["Hazel"].pop("isPet"),
        "so a pet is never one of them",
    ),
    "a pet nobody follows": hungry(lambda told: told["Pip"].update(unfollowedSecond=5), "so a pet is never one of them"),
    "a pet that was skipped over": hungry(
        lambda told: told["ThisWorld"].update(skippedSeconds=DAY),
        "ThisWorld skipped 86400 seconds, but Pip is a pet, and time never passes at once for one (rule: Game 5)",
        "check_no_pet_was_skipped",
    ),
    "a cohort of nobody": hungry(lambda told: told["Old"].update(lives=0), "Old stands for no life"),
    "a cohort that doesn't say how many": hungry(
        lambda told: told["Old"].pop("lives"), "Old needs lives: a Cohort can't be there without it"
    ),
    "a cohort of no group": hungry(lambda told: told["Old"].pop("partOf"), "Old needs partOf"),
    "a cohort with a name": hungry(lambda told: told["Old"].update(petName="Oldie"), "Old.petName is nothing a Cohort has"),
    "a cohort with memories": hungry(lambda told: told["Old"].update(impressions=[IMPRESSION]), "Old.impressions is nothing a Cohort has"),
    "a group that lives in no way": hungry(lambda told: told["Herd"].pop("livesBy"), "Herd needs livesBy"),
    "a group that is nowhere": hungry(lambda told: told["Herd"].pop("whereabouts"), "Herd needs whereabouts"),
    "a group in somebody's hand": hungry(
        lambda told: told["Herd"].update(whereabouts={"heldBy": "life:Pip"}), "Herd must be in a place: nobody holds a Population"
    ),
    "somebody unfollowed of no group": hungry(
        also("Rue", "Creature", **WILD, unfollowedSecond=5), "Rue is unfollowed, but whoever is part of no group is always followed"
    ),
    "a stock that doesn't say how much": hungry(
        also("Berries", "Stock", thingKind="life:ThingKind_Berries", whereabouts={"inPlace": "life:Meadow"}), "Berries needs left"
    ),
    "one stock in two": Case(
        told(
            VALLEY,
            "last-berries",
            also("More", "Stock", thingKind="life:ThingKind_Berries", whereabouts={"inPlace": "life:Meadow"}, left=3),
        ),
        "Meadow has two stocks of ThingKind_Berries",
        direction=VALLEY,
    ),
    "a herd that ended and goes on": hungry(
        lambda told: told["Herd"].update(chronicle=[began(), began("DiedOut", 9, **LIKENESS)]), "says that Herd is no more, but"
    ),
    "a herd that nobody can find again": hungry(
        lambda told: told["Herd"].update(chronicle=[began(), began("DiedOut", 9)]), "so its chronicle keeps at least one of its likenesses"
    ),
    "a herd that met nobody": hungry(
        lambda told: told["Herd"].update(chronicle=[began(), began("Met", 9)]), "says in withGroup with which"
    ),
    "a herd that met itself": hungry(
        lambda told: told["Herd"].update(chronicle=[began(), began("Met", 9, withGroup="life:Herd")]), "is about Herd and itself"
    ),
    "a chronicle of what is to come": hungry(
        lambda told: told["Herd"].update(chronicle=[began(second=BEGINS + 5)]), "toldSecond is after the story begins"
    ),
    "a briar with feelings": hungry(
        also("Thorn", "Creature", **{**WILD, "species": "life:Species_Briar"}, partOf="life:Herd", stateLevels={"life:State_Stress": 0.5}),
        "Thorn.stateLevels gives it State_Stress, which no Species_Briar has",
    ),
    "a briar with character": hungry(
        also(
            "Thorn", "Creature", **{**WILD, "species": "life:Species_Briar"}, partOf="life:Herd", traitLevels={"life:Trait_Curiosity": 0.5}
        ),
        "Thorn.traitLevels gives it Trait_Curiosity, which no Species_Briar has",
    ),
    "a briar that remembers": hungry(
        also("Thorn", "Creature", **{**WILD, "species": "life:Species_Briar"}, partOf="life:Herd", impressions=[IMPRESSION]),
        "Thorn has impressions, but a Species_Briar has no mind",
    ),
}

CLAIMED = {
    "a last one that is followed twice": Case(
        told(VALLEY, "last-one", asks(BEGINS + 90, followsOne="life:LastLife")),
        "follows a life of LastLife, but that stands for 1, and all are followed already",
        direction=VALLEY,
    ),
    "following whom nobody let go": hungry(asks(BEGINS + 90, followsOne="life:Hazel"), "follows Hazel, but nobody ever let go of it"),
    "a group out of nowhere": hungry(
        asks(BEGINS + 90, settles="life:Species_Morrow", settlers=3, settlesIn="life:Meadow", settlesBy="life:WayOfLife_Browsing"),
        "settles a group at 8640090, but founders begin only in a world's first second",
    ),
    "skipping back": hungry(asks(BEGINS + 90, skipsTo=BEGINS), "but that is no later than 8640090"),
    "what never comes together": Case(
        told(AGES, "same-genes", claims("must", {"inSomeWorld": [some("West", "HardyAndThrifty")]})),
        "whoever descends from West, no two sets that are there bring together Gene_Hardiness and Gene_Thrift",
        direction=AGES,
    ),
    "what could very well come": Case(
        told(AGES, "same-genes", claims("mustNever", some("East", "HardyAndThrifty"))),
        "can't be claimed: two lives that are there can have one that shows Gene_Hardiness and Gene_Thrift",
        direction=AGES,
    ),
    "what is there already": Case(
        told(AGES, "hidden-carriers", lambda told: told["WithHalf"].update(secondSet=told["WithHalf"]["firstSet"])),
        "can't be claimed: Carriers begins with lives that show Gene_Thrift",
        direction=AGES,
    ),
    "genes that can come over a pass": Case(
        # With a way between the two vales the herds are no longer apart.
        told(
            AGES,
            "hidden-carriers",
            lambda told: told["ThisWorld"].update(
                passages=[
                    {"passageKind": "life:PassageKind_Pass", "onePlace": "life:EastVale", "otherPlace": "life:WestVale", "openness": 0}
                ]
            ),
        ),
        "mustNever[1] can't be claimed: two lives that are there can have one that shows Gene_Thrift",
        direction=AGES,
    ),
    "a body nobody can have": Case(
        told(AGES, "same-genes", claims("must", some("East", "AllSailAndAllDown"))), "can never be so: no body has room", direction=AGES
    ),
    "meeting with no way there": Case(
        told(AGES, "same-genes", claims("must", {"inSomeWorld": [tells("East", "Met", "West")]})),
        "can never be so: no way leads from East to West",
        direction=AGES,
    ),
    "mixing that neither wants": Case(
        lambda c: [alter(AGES, "WayOfLife_OpenGround", mixChancePerDay=None)(c)],
        "living side by side isn't mixing, and no way both live in has a mixChancePerDay above 0",
        direction=AGES,
    ),
    "a herd that is torn apart though it goes together": Case(
        told(AGES, "divided-valley", claims("must", {"inSomeWorld": [tells("Upper", "Parted")]})),
        "in no way that Upper lives some of it goes by itself",
        direction=AGES,
    ),
    "single ones that move as one": Case(
        told(AGES, "same-genes", claims("must", {"inSomeWorld": [tells("East", "Moved")]})),
        "in no way that East lives all of it goes together",
        direction=AGES,
    ),
    "dying of nothing": Case(
        lambda c: (
            alter(VALLEY, "WayOfLife_Rooted", perils=None)(c),
            alter(VALLEY, "WayOfLife_Browsing", feedsOn=[{"eats": "life:ThingKind_Berries", "wantsPerDay": 1}])(c),
            told(VALLEY, "briar", claims("must", {"inSomeWorld": [tells("Thicket", "DiedOut")]}))(c),
        ),
        "there is nothing Thicket could die of",
        direction=VALLEY,
    ),
    "a nobody that is still somebody": Case(
        told(VALLEY, "back-to-the-herd", claims("must", {"stillItself": "life:TheOther", "atSecond": BEGINS + 7200})),
        "TheOther was let go, and nobody named it, remembers it or descends from it",
        direction=VALLEY,
    ),
    "somebody with a name who is nobody": Case(
        told(VALLEY, "back-to-the-herd", claims("mustNever", {"stillItself": "life:Hazel", "atSecond": BEGINS + 7200})),
        "Hazel stays who it is, because it has a name",
        direction=VALLEY,
    ),
    "somebody lost whom nobody let go": Case(
        told(VALLEY, "last-one", claims("mustNever", {"stillItself": "life:Hazel", "atSecond": BEGINS + 7200})),
        "nobody lets go of Hazel by then",
        direction=VALLEY,
    ),
    "a pet that is lost in a herd": hungry(
        lambda told: (
            asks(BEGINS + 90, letsGo="life:Pip")(told),
            claims("mustNever", {"stillItself": "life:Pip", "atSecond": BEGINS + 7200})(told),
        ),
        "Pip stays who it is, because it is a pet",
    ),
    "a briar that goes for a walk": Case(
        told(VALLEY, "briar", lambda told: claims("must", *told["Story"].pop("mustNever"))(told)),
        "Species_Briar has no temper, so OneBriar never chooses to do anything",
        direction=VALLEY,
    ),
}

EVERY = {**LIVED, **STARTED, **CLAIMED}
# Without the module only what the build tool itself holds is still there to be held.
BROKEN: dict[str, Case] = EVERY if THERE else {name: case for name, case in EVERY.items() if (case.holds or "").startswith("check_")}


@needs_groups
@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


# ---- What must stay allowed ----


def remembered(told: dict[str, dict]) -> None:
    """Hazel has no name, but Pip knows it. So it stays who it is, and can be found again."""
    told["Pip"]["impressions"] = [{**IMPRESSION, "cue": "life:Hazel"}]
    asks(BEGINS + 90, letsGo="life:Hazel")(told)
    claims("must", {"stillItself": "life:Hazel", "atSecond": BEGINS + 7200})(told)


def a_parent(told: dict[str, dict]) -> None:
    child = {**WILD, "beganSecond": BEGINS - 5 * DAY, "hatchedSecond": BEGINS, "partOf": "life:Herd"}
    also("Kit", "Creature", **child, descent={"firstParent": "life:Hazel", "secondParent": "life:Rue"}, geneticOrigin="alder/1/x/1")(told)
    also("Rue", "Creature", **WILD, partOf="life:Herd", unfollowedSecond=BEGINS - DAY)(told)
    asks(BEGINS + 90, letsGo="life:Hazel")(told)
    claims("must", {"stillItself": "life:Hazel", "atSecond": BEGINS + 7200})(told)


HONEST: dict[str, tuple[str, Callable[[Copy], object]]] = {
    "somebody let go whom a pet remembers": (VALLEY, told(VALLEY, "starving-herd", remembered)),
    "somebody let go who is a parent": (VALLEY, told(VALLEY, "starving-herd", a_parent)),
    "somebody followed of whose family nothing is known": (
        VALLEY,
        told(VALLEY, "starving-herd", lambda told: told["Hazel"].update(key="alder/1/77")),
    ),
    "eggs of a herd": (
        VALLEY,
        told(VALLEY, "starving-herd", lambda told: [told["Young"].pop(key) for key in ("hatchedSecond", "stateLevels")]),
    ),
    "a pet asked to be let go, which does nothing": (VALLEY, told(VALLEY, "starving-herd", asks(BEGINS + 90, letsGo="life:Pip"))),
    "a skip that does nothing beside a pet": (VALLEY, told(VALLEY, "starving-herd", asks(BEGINS + 90, skipsTo=BEGINS + 90 * DAY))),
    "a herd that died out long ago": (
        VALLEY,
        told(
            VALLEY,
            "starving-herd",
            also(
                "Gone",
                "Population",
                livesBy="life:WayOfLife_Browsing",
                whereabouts={"inPlace": "life:Meadow"},
                chronicle=[began(), began("Moved", 5), began("DiedOut", 9, **LIKENESS)],
            ),
        ),
    ),
    "a prowler that eats its own kind": (
        VALLEY,
        alter(VALLEY, "WayOfLife_Prowling", feedsOn=[HUNTS, {"eats": "life:Species_Prowler", "wantsPerDay": 0.01}]),
    ),
    "another way of life, as data alone": (
        VALLEY,
        add_to(
            VALLEY,
            {
                "@id": "life:WayOfLife_Scavenging",
                "@type": "WayOfLifeDefinition",
                "summary": "It picks up what others leave.",
                "feedsOn": [{"eats": "life:ThingKind_Berries", "wantsPerDay": 0.5}],
                "breeds": {"youngPerDay": 0.1},
            },
        ),
    ),
    "a pass that is always open": (AGES, alter(AGES, "PassageKind_Pass", startsOpen=1)),
}


@needs_groups
@pytest.mark.parametrize(("direction", "change"), HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, direction: str, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems(direction) == []


@needs_groups
def test_without_game_5_a_pet_could_be_one_of_a_herd(life: Copy) -> None:
    """That it can't is this game's rule, and nothing the vocabulary couldn't say."""
    told(VALLEY, "starving-herd", lambda told: (told["Pip"].update(partOf="life:Herd"), told["ThisWorld"].update(skippedSeconds=DAY)))(life)
    found = life.problems(VALLEY)
    assert found and all(problem.endswith("(rule: Game 5)") for problem in found)
    life.lift("Game5")
    assert life.problems(VALLEY) == []


@needs_groups
@pytest.mark.parametrize("name", WITH_GROUPS)
def test_a_direction_with_groups_is_nothing_but_data(life: Copy, name: str) -> None:
    folder = ROOT / "ontology/samples/directions" / name
    assert {path.suffix for path in folder.rglob("*") if path.is_file() and path.name != MANIFEST} == {".jsonld"}
    o, manifest = real(name), json.loads((folder / MANIFEST).read_text(encoding="utf-8"))
    assert (o.schema, o.shapes, o.rule_facts) == (real().schema, real().shapes, real().rule_facts)
    assert set(manifest) == {"summary"} and o.without.lifts == frozenset(), "it lifts no rule, and leaves nothing out"
    assert "A simulation would have to" in manifest["summary"] and manifest["summary"] in atlas.direction_table(real())
    assert life.problems(direction=name) == [] and life.outdated(direction=name) == []


# ---- Tuning ----


def numbers_of(direction: str) -> list[str]:
    """Every number that only something of the module has, or that this direction gives in what it declares."""
    o = real(direction)
    parts = [part for name, file in o.files.items() if direction in file for part in o.entry(name).walk()]
    return sorted(
        {f.name for part in parts if o.in_module(part.cls.name) for f in part.cls.fields.values() if f.kind == "number"} - {"level"}
    )


SCALES = [(d, n, by) for d in WITH_GROUPS for n in (numbers_of(d) if THERE else ()) for by in (10, 0.1)]


@needs_groups
@pytest.mark.parametrize(("direction", "number", "by"), SCALES, ids=lambda one: str(one))
def test_a_number_of_groups_can_be_scaled_by_ten(life: Copy, direction: str, number: str, by: float) -> None:
    """Rule Checks 2. At most a story is reported."""
    fields = {f.name: f for c in real().classes.values() for f in c.fields.values()}
    path = life.root / "ontology/samples/directions" / direction / f"{DEFINED[direction]}.jsonld"

    def scale(part: object) -> object:
        if isinstance(part, dict):
            return {key: more(value) if key == number else scale(value) for key, value in part.items()}
        return [scale(one) for one in part] if isinstance(part, list) else part

    def more(value: float) -> float:
        if fields[number].range == "integer":
            return max(1, round(value * by)) if value else 0
        highest = fields[number].unit.highest
        return min(value * by, highest) if highest is not None else value * by

    path.write_text(json.dumps(scale(json.loads(path.read_text(encoding="utf-8")))), encoding="utf-8")
    assert life.problems(direction) == []


REPORTED = {
    "berries that are shared out later": (
        10,
        "last-berries.jsonld",
        "PopulationRules_Standard.changesEveryDays nothing has been shared out",
    ),
    "a herd that changes within the hour": (
        0.01,
        "back-to-the-herd.jsonld",
        "PopulationRules_Standard.changesEveryDays Herd can have changed",
    ),
    "a last one that may die within the hour": (
        0.01,
        "last-one.jsonld",
        "PopulationRules_Standard.changesEveryDays lives of Herd can end by",
    ),
}


@needs_groups
@pytest.mark.parametrize(("days", "file", "expected"), REPORTED.values(), ids=REPORTED.keys())
def test_a_story_that_rests_on_when_groups_change_is_reported(life: Copy, days: float, file: str, expected: str) -> None:
    alter(VALLEY, "PopulationRules_Standard", changesEveryDays=days)(life)
    found = life.outdated(VALLEY)
    assert any(file in line and expected in line for line in found), found


@needs_groups
def test_the_samples_can_still_be_tuned_beside_groups(life: Copy) -> None:
    """What the two directions rest on of the samples may be tuned as before."""
    for number in ("strength", "halfLifeHours", "mutationChance"):
        scale_numbers(life, [number], 0.1)
    assert [life.problems(direction) for direction in WITH_GROUPS] == [[], []]


# ---- One biology ----


@needs_groups
def test_a_cohort_has_all_of_a_creatures_biology_and_nothing_of_its_mind() -> None:
    """There is no second genetics and no second way to grow: a cohort has the very components in which a creature has these."""
    o = real()
    owned = {entity: {c.name for c in o.components() if entity in c.owned_by} for entity in o.entities}
    shared = owned["Cohort"] & owned["Creature"]
    life_of_body = {"CreatureKind", "Beginning", "Hatching", "Genome", "Scaffolds", "Body", "CommittedBody"}
    assert life_of_body | {"TraitLevels", "CommittedTraits", "StateLevels"} <= shared
    assert owned["Cohort"] - shared == {"Lives"}
    assert not any(o.folder_of(name) == "mind" for name in owned["Cohort"]) and "Identity" not in owned["Cohort"]
    assert not {"Genome", "Body"} & owned["Population"], "nothing is said of the lives of a group in general"
    module = [c for c in o.classes.values() if o.in_module(c.name)]
    heritable = {name.name for name in o.kinds_of("Heritable")} | {"BlockDefinition", "GeneSet", "Block", "Allele", "Sprout"}
    assert not [f"{c.name}.{f.name}" for c in module for f in c.fields.values() if f.range in heritable or f.keyed_by in heritable]


@needs_groups
def test_no_genome_names_a_species() -> None:
    """A lineage can become anything its genomes allow. Its species says only what its bodies are built on, beside the genome."""
    o = real()
    frontier, seen = ["GeneSet"], set()
    while frontier:
        seen.add(name := frontier.pop())
        for f in o.classes[name].fields.values():
            assert f.range != "SpeciesDefinition", f"{name}.{f.name}"
            frontier += [c.name for c in o.kinds_of(f.range) if f.kind == "nested" and c.name not in seen]


def test_what_being_a_pet_governs() -> None:
    """Whatever can end a life reads Pethood, and nothing at all says that being followed counts for anything."""
    o = real()
    ends = [s for s in o.systems() if "Death" in s["writes"]]
    assert "System_Dying" in {s.name for s in ends}
    for s in ends:
        assert "Pethood" in s["reads"] and ("Ailments" in s["reads"] or s["sparesPets"]), s.name
    assert o.entry("System_Dying")["sparesPets"] is False
    if THERE:
        spared = {s.name for s in o.systems() if s["sparesPets"]}
        moves_lives = {s.name for s in o.systems() if {"Lives", "Unfollowed", "PartOfGroup", "Supply"} & set(s["writes"])}
        assert moves_lives <= spared


# ---- The method, played through ----


def share_out(supply: int, wants: dict[str, Fraction], chance: random.Random) -> dict[str, int]:
    """Step 1 of docs/SIMULATION.md, section 18."""
    total = sum(wants.values())
    due = {name: want if total <= supply else want * supply / total for name, want in wants.items()}
    got = {name: int(much) for name, much in due.items()}
    given = min(supply, sum(due.values()).__ceil__() if total <= supply else supply)
    draws = {name: chance.random() for name in sorted(wants)}
    for name in sorted(due, key=lambda name: (got[name] - due[name], draws[name]))[: given - sum(got.values())]:
        got[name] += due[name] > got[name]
    return got


def test_no_more_is_shared_out_than_there_is_and_no_order_decides() -> None:
    for seed in range(300):
        make = random.Random(seed)
        names = [f"cohort{index}" for index in range(make.randint(1, 8))] + ["pet"]
        wants = {name: Fraction(make.randint(0, 40), 10) for name in names}
        supply = make.randint(0, 20)
        got = share_out(supply, wants, random.Random(seed))
        turned = share_out(supply, dict(sorted(wants.items(), reverse=True)), random.Random(seed))
        assert got == turned, "whoever is asked first gets no more"
        assert sum(got.values()) <= supply and all(got[name] <= wants[name].__ceil__() for name in names)
        if sum(wants.values()) >= supply:
            assert sum(got.values()) == supply, "nothing is left over while somebody goes without"


def test_of_the_last_berries_one_gets_them() -> None:
    outcomes = {name for seed in range(60) for name, got in _last_berries(seed).items() if got}
    assert outcomes == {"OneHerd", "OtherHerd", "Pip"}, "each of the three can be the one"


def _last_berries(seed: int) -> dict[str, int]:
    got = share_out(1, dict.fromkeys(("OneHerd", "OtherHerd", "Pip"), Fraction(2)), random.Random(seed))
    assert sorted(got.values()) == [0, 0, 1]
    return got


class Herd:
    """Cohorts, whoever is followed, and whoever was let go and is still somebody, as section 18 says."""

    def __init__(self, lives: dict[str, int]) -> None:
        self.cohorts = Counter(lives)
        self.creatures: dict[int, str] = {}  # by id: which genome
        self.known: set[int] = set()  # named, remembered or a parent
        self.unfollowed: set[int] = set()
        self.next = 1

    def follow(self, genome: str) -> int | None:
        if not self.cohorts[genome]:
            return None
        self.cohorts[genome] -= 1
        self.creatures[self.next] = genome
        self.next += 1
        return self.next - 1

    def let_go(self, who: int) -> None:
        if who in self.known:
            self.unfollowed.add(who)
        else:
            self.cohorts[self.creatures.pop(who)] += 1

    def genomes(self) -> Counter[str]:
        return +(self.cohorts + Counter(self.creatures.values()))


def test_following_and_letting_go_changes_no_number_and_loses_nobody() -> None:
    for seed in range(200):
        chance = random.Random(seed)
        herd = Herd({"a": 3, "b": 1, "c": 2})
        before, somebody, ids = herd.genomes(), {}, []
        for _ in range(40):
            followed = [who for who in herd.creatures if who not in herd.unfollowed]
            if (step := chance.random()) < 0.4 and (who := herd.follow(chance.choice("abc"))):
                ids.append(who)
            elif step < 0.55 and followed:
                herd.known.add(who := chance.choice(followed))
                somebody[who] = herd.creatures[who]
            elif step < 0.85 and followed:
                herd.let_go(chance.choice(followed))
            elif herd.unfollowed:
                herd.unfollowed.discard(chance.choice(sorted(herd.unfollowed)))
            assert herd.genomes() == before, "nobody is born, lost or counted twice, and no genome is new"
        assert len(ids) == len(set(ids)), "no id is ever given twice"
        assert somebody.items() <= herd.creatures.items(), "whoever is somebody stays that very one"


def young(o: Ontology, story: object, group: str, generations: int, seed: int) -> set[frozenset[str]]:
    """Which of the two genes show, in whoever comes of a group of a story in some life of it: each block passed on whole, one of a parent's
    two, with no mutation. Of two halves a gene shows that is in both."""
    chance = random.Random(seed)
    there = []
    for i in lives_of(story, group):
        genome = genome_of(o, i)
        halves = [frozenset(gene for gene, _ in half.get("Block_Upland", {}).values()) for half in (genome.first, genome.second)]
        there += [tuple(halves)] * i.has("lives")
    shown = {one & other for one, other in there}
    for _ in range(generations):
        parents = [chance.sample(there, 2) for _ in there]
        there = [(chance.choice(one), chance.choice(other)) for one, other in parents]
        shown |= {one & other for one, other in there}
    return shown


@needs_groups
def test_two_herds_with_the_same_gene_pool_have_different_young() -> None:
    """The reason why genomes are saved, and a gene pool never is."""
    o = real(AGES)
    story = next(story for story in read_all(o)[0] if story.name == "Story_SameGenes")
    east, west = (gene_pool(o, story, name) for name in ("East", "West"))
    assert east == west and set(east.values()) >= {0.5}, "every gene is as common in both"
    both = frozenset({"Gene_Hardiness", "Gene_Thrift"})
    assert any(both in young(o, story, "East", 8, seed) for seed in range(20))
    assert not any(both in young(o, story, "West", 8, seed) for seed in range(200))


@needs_groups
def test_what_is_hidden_can_come_back_and_what_is_lost_cannot() -> None:
    o = real(AGES)
    story = next(story for story in read_all(o)[0] if story.name == "Story_HiddenCarriers")
    thrifty = frozenset({"Gene_Thrift"})
    assert thrifty not in young(o, story, "Carriers", 0, 0), "nobody shows it"
    found = [thrifty in young(o, story, "Carriers", 12, seed) for seed in range(60)]
    assert any(found) and not all(found), "chance decides whether it ever shows"
    assert not any(thrifty in young(o, story, "Others", 12, seed) for seed in range(60))


@needs_groups
def test_every_story_of_groups_is_told() -> None:
    told_in = {name: {story.name.removeprefix("Story_") for story in read_all(real(name))[0] if name in story.file} for name in WITH_GROUPS}
    assert told_in == {
        AGES: {"SameGenes", "HiddenCarriers", "TwoStrategies", "DividedValley"},
        VALLEY: {"LastBerries", "StarvingHerd", "LastOne", "BackToTheHerd", "Briar"},
    }
    section = (ROOT / "docs/SIMULATION.md").read_text(encoding="utf-8").split("### Stories of groups")[1].split("### ")[0]
    assert len(re.findall(r"^\d\. \*\*", section, re.MULTILINE)) == 9
