"""Checks what is said of groups: how they can live, what a world starts with of them, and what a story asks and claims of them.

Everything here is about ontology/schema/population. Without that folder there is no class it looks for, and it finds nothing wrong.

A group is judged by the genomes its lives really have. What its descendants can carry follows from passing on alone: each block comes whole
from one of a parent's two, so what shares one stays together, and a gene that nobody has never comes about. That proves what can never be,
as the limits of bodies do. What does come of a group, and how soon, only a simulation can show.
"""

from __future__ import annotations

import itertools
import math
from collections.abc import Iterable, Iterator
from dataclasses import dataclass
from typing import TYPE_CHECKING

from .causality import Reach, Scene, is_a, reach, ways
from .inheritance import repeated
from .kinship import listed
from .model import LIFE, Entry, Ontology, Outdated, enforces
from .structure import SECONDS_IN_A_DAY, at, behind, held_in, parts_in, reached

if TYPE_CHECKING:
    from .stories import Individual, Story, World

# Each part of a way of life: how much there is of it at most, when it is so, and what makes it smaller.
PARTS = {
    "feedsOn": ("wantsPerDay", None, "reachScaledBy"),
    "perils": ("perilPerDay", "perilWhen", "perilScaledBy"),
    "breeds": ("youngPerDay", "breedsWhen", "youngScaledBy"),
    "bears": ("bearsPerDay", None, "bearsScaledBy"),
    "roams": ("roamsPerDay", None, "roamsScaledBy"),
}


# ---- What can be written ----


@enforces("Ontology 4", by="Schema")
def check_no_pool_is_saved(o: Ontology) -> list[str]:
    """What is saved of a group is how many live with which genome. How common a gene is among them follows from that, so a group has no
    field for it: it would forget which genes are inherited together."""
    inherited = {cls for name in ("Heritable", "BlockDefinition") for cls in o.descendants(LIFE[name])}
    problems = []
    for c in (c for c in o.components() if "Population" in c.owned_by):
        for path, f in held_in(o, c):
            about = [LIFE[name] for name in (f.range, f.keyed_by) if name]
            # A likeness shows parts of a body that somebody had. It says nothing of what they carried.
            if "likenesses" not in path.split(".") and any(o.descendants(name) & inherited for name in about):
                problems.append(f"{c.name}.{path} would save something inherited of a group as a whole: it is in the genomes of its lives")
    return problems


def check_rules_for_groups(o: Ontology) -> list[str]:
    """Wherever a group can live there is one set of numbers for all of them."""
    lived, rules = o.all("WayOfLifeDefinition") if "WayOfLifeDefinition" in o.classes else [], []
    if "PopulationRulesDefinition" in o.classes:
        rules = o.all("PopulationRulesDefinition")
    if len(rules) > 1 or (lived and not rules):
        return [f"there must be exactly one PopulationRulesDefinition where there is a way of life, not {len(rules)}"]
    return []


def check_feeding(o: Ontology) -> list[str]:
    """Each food is named once, and what makes it harder to get at speaks of what that food is."""
    problems = []
    for way in ways_of_life(o):
        problems += [f"{at(o, way.name)}.feedsOn names {food} twice" for food in repeated(one["eats"] for one in way["feedsOn"])]
        for feeding in way["feedsOn"]:
            eaten, lacking = ("Other", "Thing") if is_a(o, feeding["eats"], "Species") else ("Thing", "Other")
            for factor in (factor for factor in feeding["reachScaledBy"] if factor.get("of") == lacking):
                problems.append(f"{at(o, factor.label)} speaks of a {lacking}, but {feeding['eats']} is eaten as {eaten}")
    return problems


def ways_of_life(o: Ontology) -> list[Entry]:
    return [way for way in o.all("WayOfLifeDefinition") if not way["keptFor"]] if "WayOfLifeDefinition" in o.classes else []


def check_ways_can_be_lived(o: Ontology) -> list[str]:
    """Whatever a way of life says its lives do, risk, bring forth or have can really come about for some of them."""
    if not (lived := ways_of_life(o)):
        return []
    can, problems = reach(o), []
    for way in lived:
        for name, (much, when, less) in PARTS.items():
            for part in parts_in(way, name):
                if reason := never_so(can, name, part, much, when, less):
                    problems.append(f"{at(o, part.label)} never does anything: {reason}")
    return problems


def never_so(can: Reach, name: str, part: Entry, much: str, when: str | None, less: str) -> str | None:
    """Why one part of a way of life comes to nothing in every life, or None when it can count in one."""
    if not part[much]:
        return f"its {much} is 0"
    if name == "roams" and (shut := can.never_open()):
        return shut
    who = {"Self": ("Self", "Creature")}
    if name == "feedsOn":
        who |= {"Other": ("Other", "Creature")} if is_a(can.o, part["eats"], "Species") else {"Thing": ("Thing", part["eats"])}
    scene = Scene(who)
    if stopped := next((factor for factor in part[less] if can.vanishes(factor, scene)), None):
        return f"{stopped.label} is always 0"
    return can.obstacle(part[when], scene) if when else None


# ---- What a world starts with ----


def lives_of(story: Story, group: str) -> list[Individual]:
    """Everyone who is part of a group as the story begins: its cohorts, and whoever is part of it one by one."""
    return [i for i in story.cast.values() if i.entity in ("Cohort", "Creature") and i.has("partOf") == group and i.since == -math.inf]


def start_problems(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """What is wrong with the groups and stocks a world starts with, and with whoever is part of one."""
    for i in (i for i in story.cast.values() if i.world == world.name and i.since == -math.inf):
        needs = {"Cohort": ("lives", "partOf"), "Population": ("livesBy",), "Stock": ("left",)}.get(i.entity, ())
        yield from (f"{i.name} needs {name}: a {i.entity} can't be there without it" for name in needs if i.has(name) is None)
        if i.entity == "Cohort" and i.has("lives") == 0:
            yield f"{i.name} stands for no life, and a cohort of which none is left is gone"
        if i.has("unfollowedSecond") is not None and i.has("partOf") is None:
            yield f"{i.name} is unfollowed, but whoever is part of no group is always followed"
        if i.entity in ("Population", "Stock") and i.has("whereabouts") and i.has("whereabouts").cls.name != "InPlace":
            yield f"{i.name} must be in a place: nobody holds a {i.entity}, and it is inside nothing"
        if is_mindless(o, i) and (known := next((name for name in ("impressions", "traces", "currentActivity") if i.has(name)), None)):
            yield f"{i.name} has {known}, but a {i.kind} has no mind, so it never does or learns anything"
        if i.entity == "Population":
            yield from chronicle_problems(story, i)
    stocks = [(i.kind, place_of(i)) for i in story.those_in(world.name, "Stock")]
    for kind, place in repeated(stocks):
        yield f"{place} has two stocks of {kind}, but all there is of one kind in one place is one stock"


def chronicle_problems(story: Story, group: Individual) -> Iterator[str]:
    turns = group.has("chronicle") or ()
    yield from (f"{turn.label} is about {group.name} and itself" for turn in turns if turn["withGroup"] == group.name)
    ended = next((turn for turn in turns if turn["tellsOf"] in ("Merged", "DiedOut")), None)
    if ended and (left := lives_of(story, group.name)):
        yield f"{ended.label} says that {group.name} is no more, but {left[0].name} is still part of it"
    if ended and any(turn["toldSecond"] > ended["toldSecond"] for turn in turns):
        yield f"{ended.label} says that {group.name} is no more, but its chronicle goes on after that"


def is_mindless(o: Ontology, i: Individual) -> bool:
    return i.entity == "Creature" and i.kind in o.entries and o.entry(i.kind)["temper"] is None


def place_of(i: Individual) -> str | None:
    where = i.has("whereabouts")
    return where.get("inPlace") if where else i.has("settlesIn")


@enforces("Game 5")
def check_no_pet_was_skipped(o: Ontology, story: Story) -> Iterator[str]:
    """No world of any story has skipped ahead in which a pet lives: whatever befell it meanwhile would have come without a warning."""
    for world in story.worlds.values():
        for i in (i for i in story.those_in(world.name, "World") if i.has("skippedSeconds")):
            if pet := next((pet for pet in story.those_in(world.name, "Creature") if pet.is_pet), None):
                yield f"{i.name} skipped {i.has('skippedSeconds')} seconds, but {pet.name} is a pet, and time never passes at once for one"


# ---- What is asked of it ----


def what_following_brings(story: Story, payload: Entry) -> dict[str, object]:
    """What is certain about somebody who steps out of a cohort: all that cohort is. Nothing is drawn, and it is no pet."""
    if (cohort := story.cast.get(payload["followsOne"])) is None or cohort.entity != "Cohort":
        return {}
    # How many lives a cohort stands for is the one thing about it that isn't so of each of them.
    fields = {name: value for c in cohort.components.values() for name, value in c.values.items() if name != "lives"}
    group = story.cast.get(cohort.has("partOf"))
    return {**fields, "isPet": False, "whereabouts": group.has("whereabouts") if group else None}


def asking_problems(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """What is asked of groups that can't be done, whatever comes of them."""
    followed: dict[str, int] = {}
    for given in world.in_order():
        payload, second = given["payload"], given["second"]
        if payload.get("settles") and second != 0:
            yield f"{payload.label} settles a group at {second}, but founders begin only in a world's first second"
        if payload.get("skipsTo") is not None and payload["skipsTo"] <= second:
            yield f"{payload.label} skips to {payload['skipsTo']}, but that is no later than {second}, when it is asked"
        if (who := story.cast.get(payload.get("followsOne") or "")) is None:
            continue
        followed[who.name] = followed.get(who.name, 0) + 1
        if who.entity == "Cohort" and followed[who.name] > (who.has("lives") or 0):
            yield f"{payload.label} follows a life of {who.name}, but that stands for {who.has('lives')}, and all are followed already"
        elif who.entity == "Creature" and not was_let_go(story, who, second):
            yield f"{payload.label} follows {who.name}, but nobody ever let go of it"


def was_let_go(story: Story, who: Individual, by: float) -> bool:
    """Whether somebody is asked to be let go before some second, or begins so. For a pet that does nothing."""
    if who.is_pet:
        return False
    asked = (given for given in story.worlds[who.world].written() if given["payload"].get("letsGo") == who.name)
    return who.has("unfollowedSecond") is not None or any(given["second"] < by for given in asked)


def why_somebody(story: Story, who: Individual) -> str | None:
    """Why somebody stays who it is when it is let go: it is a pet, has a name, or somebody knows it or descends from it."""
    if who.is_pet:
        return "it is a pet"
    inputs = [given["payload"] for given in story.worlds[who.world].written()]
    if who.has("petName") or any(payload.get("names") == who.name for payload in inputs):
        return "it has a name"
    for other in (i for i in story.cast.values() if i.world == who.world and i.name != who.name):
        named = [impression["cue"] for impression in other.has("impressions") or ()]
        if who.name in named:
            return f"{other.name} remembers it"
        descent = other.has("descent")
        if descent and who.name in (descent.get("firstParent"), descent.get("secondParent")):
            return f"{other.name} descends from it"
    return None


# ---- What its lives can carry ----

# The genes of one variant of a block, by address: what a story says of it, and what a founder has where it says nothing.
type Variant = dict[str, tuple[str, float]]


@dataclass(frozen=True)
class Genome:
    """What one life carries, for all that a story tells: its two variants of each block."""

    first: dict[str, Variant]
    second: dict[str, Variant]


def genome_of(o: Ontology, i: Individual) -> Genome:
    founds = o.entry(i.kind)["foundsWith"] if i.kind in o.entries else ()
    untold = {block["block"]: {one["address"]: (one["gene"], 1.0) for one in block["foundsAlleles"]} for block in founds}

    def one_set(name: str) -> dict[str, Variant]:
        told = i.has(name)
        found = {block: dict(genes) for block, genes in untold.items()}
        for block in told["blocks"] if told else ():
            found.setdefault(block["block"], {}).update({one["address"]: (one["gene"], one["level"]) for one in block["alleles"]})
        return found

    return Genome(one_set("firstSet"), one_set("secondSet"))


def shown(o: Ontology, gene: str, pairs: Iterable[tuple[Variant, Variant]]) -> float:
    """How strongly a gene shows, given the two variants of each block, as docs/SIMULATION.md says."""
    expression, combined = o.entry(gene), []
    for one, other in pairs:
        for address in sorted({address for variant in (one, other) for address, (name, _) in variant.items() if name == gene}):
            levels = [variant[address][1] for variant in (one, other) if address in variant and variant[address][0] == gene]
            if len(levels) == 1:
                levels.append(levels[0] if expression["unmatched"] == "Alone" else 0.0)
            how = {"Blended": sum(levels) / 2, "HigherWins": max(levels), "LowerWins": min(levels)}
            combined.append(how[expression["geneExpression"]])
    return 0.0 if not combined else min(1.0, sum(combined)) if expression["combining"] == "Added" else max(combined)


def can_show(o: Ontology, wanted: dict[str, float], genomes: list[Genome], born: bool) -> bool:
    """Whether a life can show all of these genes at least so strongly: one of those there are or, if some are `born`, a descendant.

    A descendant gets each block whole from what is there, in any pair, and a mutation can bring a gene that is there to any level. So this
    says no only where the genes that would have to come together can't, however long it takes.
    """
    if not born:
        pairs = [[(g.first.get(b, {}), g.second.get(b, {})) for b in {*g.first, *g.second}] for g in genomes]
        return any(all(shown(o, gene, one) >= low for gene, low in wanted.items()) for one in pairs)
    variants: dict[str, list[Variant]] = {}
    for half in (half for genome in genomes for half in (genome.first, genome.second)):
        for block in {block for genome in genomes for one in (genome.first, genome.second) for block in one}:
            genes = {address: (gene, 1.0) for address, (gene, _) in half.get(block, {}).items() if gene in wanted}
            if genes not in variants.setdefault(block, []):
                variants[block].append(genes)
    choices = [[(one, other) for one in each for other in each] for each in variants.values() if any(each)]
    return any(all(shown(o, gene, chosen) >= low for gene, low in wanted.items()) for chosen in itertools.product(*choices))


def gene_pool(o: Ontology, story: Story, group: str) -> dict[tuple[str, str, str], float]:
    """How common each gene is in a group, by block, address and gene, as a share of all sets its lives have.

    This is what a gene pool is: worked out from genomes and never saved. No check goes by it, because two groups with the same one can have
    different young.
    """
    counts: dict[tuple[str, str, str], int] = {}
    total = 0
    for i in lives_of(story, group):
        many, genome = i.has("lives") or 1, genome_of(o, i)
        total += 2 * many
        for half in (genome.first, genome.second):
            for block, genes in half.items():
                for address, (gene, _) in genes.items():
                    counts[block, address, gene] = counts.get((block, address, gene), 0) + many
    return {key: count / total for key, count in counts.items()}


def within_reach(story: Story, group: Individual) -> set[str]:
    """The groups whose lives could ever get to this one: those in its place, or where passages lead from there, itself included. A passage
    that is shut can be opened."""
    world = story.worlds[group.world]
    joined = [
        {passage["onePlace"], passage["otherPlace"]} for i in story.those_in(world.name, "World") for passage in i.has("passages") or ()
    ]
    joined += [
        {payload["onePlace"], payload["otherPlace"]}
        for payload in (given["payload"] for given in world.written())
        if payload.cls.name == "AddPassage"
    ]
    places, size = {place_of(group)}, 0
    while size != (size := len(places)):
        places |= {place for ends in joined if ends & places for place in ends}
    return {other.name for other in story.those_in(world.name, "Population") if place_of(other) in places}


# ---- What comes of it ----


def ways_lived(o: Ontology, story: Story, group: Individual) -> list[Entry]:
    """How a group lives as the story begins, and every way that is chosen for it later."""
    chosen = [given["payload"] for given in story.worlds[group.world].written()]
    names = [group.has("livesBy"), *(payload["newWay"] for payload in chosen if payload.get("wayFor") == group.name)]
    return [o.entry(name) for name in names if name in o.entries]


def next_change(o: Ontology, story: Story, group: Individual) -> float:
    """The first boundary after the story begins at which groups change, so that somebody can be born or die."""
    every = o.all("PopulationRulesDefinition")[0]["changesEveryDays"] * SECONDS_IN_A_DAY
    return (math.floor(max(story.begins(group.name), 0) / every) + 1) * every


def changes_every(o: Ontology) -> str:
    return f"{o.all('PopulationRulesDefinition')[0].name}.changesEveryDays"


def asks_what_was_got(o: Ontology, circumstance: Entry) -> bool:
    """Whether a circumstance depends on what somebody got when food was shared out."""
    read = {name for part in reached(o, circumstance["onlyWhen"]) if part.get("quantity") for name in behind(o, part["quantity"])}
    return any(is_a(o, name, "Reading") and o.entry(name)["reckonedFrom"].cls.name == "ShareGot" for name in read)


def size_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    """Whether a claim that a group stays as large as it is still holds by the numbers of today. Only births and deaths change that, and
    there are none until the groups change."""
    seen = [claim[side] for side in ("more", "less") if claim[side].cls.name == "LevelObservation"]
    groups = [story.cast[one["whose"]] for one in seen if story.cast[one["whose"]].entity == "Population"]
    if must or len(groups) < 2 or groups[0] is not groups[1]:
        return
    last = max(one["atSecond"] for one in seen)
    if last >= next_change(o, story, groups[0]):
        yield Outdated(f"{claim.label} isn't certain: by today's {changes_every(o)} {groups[0].name} can have changed by {last}")


def some_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    """Whether a life of a group could be in a circumstance, by the genes that are there and by what no body can be."""
    group, circumstance = story.cast[claim["someOf"]], o.entry(claim["areIn"])
    if reason := reach(o).obstacle(circumstance["onlyWhen"], Scene({"Self": ("Self", "Creature")})):
        if must:
            yield f"{claim.label} can never be so: {reason}"
        return
    early, changes = claim["atSecond"] < next_change(o, story, group), changes_every(o)
    if must and early and asks_what_was_got(o, circumstance):
        yield Outdated(f"{claim.label} can't be so: by today's {changes} nothing has been shared out by {claim['atSecond']}")
    if group.since > -math.inf:
        return  # founders, of whom nothing is told
    near = within_reach(story, group)
    genomes = [genome_of(o, i) for name in sorted(near) for i in lives_of(story, name)]
    own = [genome_of(o, i) for i in lives_of(story, group.name)]
    asked = [
        {c.name: c.low for c in conditions if c.kind == "quantity" and c.so and is_a(o, c.name, "Gene") and c.low > 0}
        for conditions in ways(o, circumstance["onlyWhen"])
    ]
    ever = any(can_show(o, wanted, genomes, born=True) for wanted in asked)
    now = any(can_show(o, wanted, own, born=False) for wanted in asked)
    names = listed(sorted({name for wanted in asked for name in wanted}))
    if must and not ever:
        yield f"{claim.label} can never be so: whoever descends from {group.name}, no two sets that are there bring together {names}"
    elif must and early and not now:
        yield Outdated(f"{claim.label} can't be so: none of {group.name} is like that yet, and by today's {changes} nobody is born by then")
    elif not must and all(asked) and now:
        yield f"{claim.label} can't be claimed: {group.name} begins with lives that show {names}"
    elif not must and all(asked) and ever and not early:
        yield f"{claim.label} can't be claimed: two lives that are there can have one that shows {names}"


def chronicled_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    group, turn, other = story.cast[claim["chronicleOf"]], claim["tellsOf"], claim["withGroup"]
    if other == group.name:
        yield f"{claim.label} is about {group.name} and itself"
        return
    if not must:
        if turn == "DiedOut" and claim["bySecond"] >= next_change(o, story, group):
            yield Outdated(
                f"{claim.label} isn't certain: by today's {changes_every(o)} lives of {group.name} can end by {claim['bySecond']}"
            )
        return
    lived = ways_lived(o, story, group)
    roaming = [way["roams"]["roamsTogether"] for way in lived if way["roams"]]
    if turn in ("Met", "Merged") and other and other not in within_reach(story, group):
        yield f"{claim.label} can never be so: no way leads from {group.name} to {other}"
    elif turn == "Merged":
        both = [lived, *([ways_lived(o, story, story.cast[other])] if other else [])]
        if any(not any(way["mixChancePerDay"] > 0 for way in ways) for ways in both):
            yield f"{claim.label} can never be so: living side by side isn't mixing, and one of them has a mixChancePerDay of 0"
    elif turn in ("Parted", "Moved") and (turn == "Moved") not in roaming:
        how = "all of it goes together" if turn == "Moved" else "some of it goes by itself"
        yield f"{claim.label} can never be so: in no way that {group.name} lives {how}"
    elif turn == "DiedOut" and not any(way["perils"] for way in lived) and not is_eaten(o, story, group):
        yield f"{claim.label} can never be so: there is nothing {group.name} could die of"


def is_eaten(o: Ontology, story: Story, group: Individual) -> bool:
    kinds = {i.kind for i in lives_of(story, group.name)} | {group.has("settles")}
    near = [story.cast[name] for name in within_reach(story, group)]
    return any(feeding["eats"] in kinds for other in near for way in ways_lived(o, story, other) for feeding in way["feedsOn"])


def itself_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who, why = story.cast[claim["stillItself"]], why_somebody(story, story.cast[claim["stillItself"]])
    gone = was_let_go(story, who, claim["atSecond"])
    if must and gone and not why:
        yield f"{claim.label} can never be so: {who.name} was let go, and nobody named it, remembers it or descends from it"
    elif not must and why:
        yield f"{claim.label} can't be so: {who.name} stays who it is, because {why}"
    elif not must and not gone:
        yield f"{claim.label} can't be so: nobody lets go of {who.name} by then"


# What to look at in each claim about a group.
ABOUT_GROUPS = {"SomeOfThem": some_problems, "Chronicled": chronicled_problems, "StillItself": itself_problems}
