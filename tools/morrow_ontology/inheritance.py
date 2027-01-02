"""Checks what can be inherited: what founders carry, what can happen to it, and how far bodies can go.

The rules of a readable genome are the same for what a species' founders begin with and for a genome that is saved, so stories are
held to them too, and so are the bodies they start with. `most` is what the limits alone allow a body in some generation, whatever its
care, its luck or its levels. It is an upper bound: that something is out of reach is proven by it, and that something can be reached is
not.
"""

from __future__ import annotations

import functools
import math
from collections.abc import Iterable, Iterator, Mapping
from dataclasses import dataclass
from typing import Any, Protocol

from .model import LIFE, Entry, Ontology, Outdated, once
from .structure import at

# Sums of shares are never quite exact.
NEARLY = 1e-9

# What makes a face in whoever has just hatched, by what the artist measured on those one falls for. With these widths the app draws an eye
# with a third to nearly half of its head's radius: smaller ones are beads, larger ones goggles. Further up, or nearer to its sides, they
# aren't what one sees first. Whoever has none begins with a mouth from cheek to cheek. Nothing else there is larger than a nub.
SEES, EYE_WIDTHS, BROAD_SMILE, NUB = 0.5, (0.45, 0.7), 0.8, 0.2
PAIR_ALONG, PAIR_AROUND, MIDDLE_ALONG = (0.4, 0.9), (0.12, 0.14), (0.9, 1.0)

# How sprouts are written, in a species and in a saved genome.
SPROUTS = {"FoundingBlock": ("foundsAlleles", "foundsSprouts", "foundsLevels"), "Block": ("alleles", "sprouts", "inheritedLevels")}


# ---- What can be read ----


def repeated(values: Iterable[object]) -> list[object]:
    values = list(values)
    return sorted({value for value in values if values.count(value) > 1}, key=str)


def is_core(sprout: Entry) -> bool:
    """Whether a sprout or a part is the body itself, the one that is attached to nothing."""
    return sprout["onRegion"] is None and sprout["onSprout"] is None


def block_problems(o: Ontology, block: Entry) -> Iterator[str]:
    """Why one block can't be read, in a founder or in a save. What this version doesn't know is never a reason."""
    alleles, sprouts, levels = SPROUTS[block.cls.name]
    where, found = block.label, {sprout["address"]: sprout for sprout in block[sprouts]}
    for address in repeated(occurrence["address"] for occurrence in block[alleles] + block[sprouts]):
        yield f"{where} has two occurrences at {address}, and an address belongs to one"
    if found and o.entry(block["block"])["scaffoldExpression"] is None:
        yield f"{where} has sprouts, so {block['block']} must say in scaffoldExpression which of two variants a body grows from"
    if found and o.entry(block["block"])["scaffoldExpression"] == "Blended" and not all(map(is_core, found.values())):
        part = next(sprout for sprout in block[sprouts] if not is_core(sprout))
        yield f"{part.label} is in {block['block']}, which is Blended, but only the body itself can grow from both its parents' variants"
    for sprout in block[sprouts]:
        for quality in repeated(level["quality"] for level in sprout[levels]):
            yield f"{sprout.label} gives {quality} twice"
        if sprout["onSprout"] is not None and sprout["onSprout"] not in found:
            yield f"{sprout.label} is attached to {sprout['onSprout']}, but there is no such sprout in the same block"
        elif sprout["onSprout"] is not None and is_core(found[sprout["onSprout"]]):
            yield f"{sprout.label} is attached to {sprout['onSprout']}, but that is the body itself: parts grow on its regions"
        elif depth(sprout, found) is None:
            yield f"{sprout.label} is attached to itself, in a circle"
        if is_core(sprout) and (ways := [one["quality"] for one in sprout[levels] if o.is_kind_of(one["quality"], "DirectionDefinition")]):
            yield f"{sprout.label} is the body itself, which goes no way, but it leans to {ways[0]}"
        if is_core(sprout) and block.cls.name == "Block":
            clear = [one["quality"] for one in sprout[levels] if o.entry(one["quality"]).get("primitive") == "Clearness"]
            yield from (f"{sprout.label} is the body itself and has {name}, so it could be clear as glass" for name in clear)
        if sprout.get("copiedFromBlock") == block["block"]:
            yield f"{sprout.label} says in copiedFromBlock what is only said of another block than its own"
        source = found.get(sprout.get("copiedFrom") or "") if not sprout.get("copiedFromBlock") else None
        if source is not None and all(sprout[key] == source[key] for key in ("onRegion", "onSprout", "along", "around")):
            yield f"{sprout.label} sits exactly where {source['address']} does, but a copy sits beside what it was made from"


def line_of(sprout: Entry, others: Mapping[str, Entry]) -> list[Entry]:
    """A sprout, what it is on, what that is on and so on, down to the core. In a block that can't be read it ends where nothing follows, or
    where a circle closes."""
    line, seen = [], set()
    while sprout is not None and sprout["address"] not in seen:
        line.append(sprout)
        seen.add(sprout["address"])
        sprout = others.get(sprout["onSprout"]) if sprout["onRegion"] is None else None
    return line


def depth(sprout: Entry, others: Mapping[str, Entry]) -> int | None:
    """How many parts there are from the core up to a sprout's, or None when it never gets to the core. The core itself is at none."""
    if is_core(sprout):
        return 0
    line = line_of(sprout, others)
    return len(line) if line[-1]["onRegion"] is not None else None


def root(sprout: Entry, others: Mapping[str, Entry]) -> Entry:
    """The sprout on the core that one leads back to. The block must be readable."""
    return line_of(sprout, others)[-1]


def is_twice(sprout: Entry, others: Mapping[str, Entry]) -> bool:
    """Whether its part is there on both sides, because it is mirrored or something it is on is."""
    return any(one["mirrored"] for one in line_of(sprout, others))


def shorter_way(one: float, other: float) -> float:
    """How far it is from one place on a circle to another by the shorter way: below 0 when that goes back past the beginning."""
    return (other - one + 0.5) % 1.0 - 0.5


def round_channels(o: Ontology) -> set[str]:
    """The channels that measure a place on a circle."""
    round_ones = {str(name) for name in o.schema.objects(LIFE.Primitive, LIFE.goesRound)}
    return {channel.name for channel in o.all("GrowthChannelDefinition") if channel["primitive"] in round_ones}


def halfway(o: Ontology, one: Entry, other: Entry) -> dict[str, float]:
    """What the body itself grows toward when it takes after both parents: for each measure what lies halfway between their two sprouts,
    and how it leans and turns. What only one of them speaks of goes by that one."""
    says = [
        {
            "leaning": sprout["leaning"],
            "turned": sprout["turned"],
            **{level["quality"]: level["level"] for level in sprout["inheritedLevels"]},
        }
        for sprout in (one, other)
    ]
    goes_round = {"turned", *round_channels(o)}

    def between(name: str) -> float:
        first, second = (each.get(name, says[1 - i].get(name)) for i, each in enumerate(says))
        # Measured from the lower one, so that it comes to the same whichever parent is named first.
        low, high = sorted((first, second))
        return (low + shorter_way(low, high) / 2) % 1.0 if name in goes_round else (low + high) / 2

    return {name: between(name) for name in {**says[0], **says[1]}}


def means(occurrence: Entry) -> str:
    """What is inherited at an address, in everyone who carries it. A mutation only changes how much of it there is, and how a sprout sits
    where it is. What a sprout says something about isn't asked, because founders of a later version can bring one more channel."""
    if gene := occurrence.get("gene"):
        return gene
    if is_core(occurrence):
        return "the body itself"
    return f"a sprout on {occurrence['onRegion'] or occurrence['onSprout']}{', on both sides' if occurrence['mirrored'] else ''}"


def other_meanings(blocks: Iterable[Entry], known: dict[tuple[str, str], tuple[str, str]]) -> Iterator[str]:
    """Where a block has something else at an address than was `known` to be there, by block and address. What is new is added to that."""
    for block in blocks:
        alleles, sprouts, _ = SPROUTS[block.cls.name]
        for occurrence in block[alleles] + block[sprouts]:
            was, first = known.setdefault((block["block"], occurrence["address"]), (means(occurrence), occurrence.label))
            if means(occurrence) != was:
                yield (
                    f"{occurrence.label} is {means(occurrence)}, but in {first} the same address holds {was}. The same address means the "
                    "same inherited thing"
                )


# ---- Founders ----


def sorts_of_founder(o: Ontology) -> Iterator[tuple[Entry, Entry, tuple[Entry, ...]]]:
    """Every sort there is: where it is written, its species, and all the blocks it begins with. What a line gives takes the place of the
    same block of its species."""
    for species in o.all("SpeciesDefinition"):
        yield species, species, species["foundsWith"]
    for line in o.all("LineDefinition"):
        species, own = o.entry(line["ofSpecies"]), {block["block"] for block in line["foundsWith"]}
        yield line, species, line["foundsWith"] + tuple(block for block in species["foundsWith"] if block["block"] not in own)


def check_founders(o: Ontology) -> list[str]:
    """What founders carry can be read, fits the limits and the core of their species, and means the same in every species and line."""
    problems = []
    meant: dict[tuple[str, str], tuple[str, str]] = {}
    for core in o.all("CoreDefinition"):
        for region in repeated(place["region"] for place in core["coreRegions"]):
            problems.append(f"{at(o, core.name)} has {region} twice")
    for sort, species, blocks in sorts_of_founder(o):
        own = sort["foundsWith"]
        problems += [f"{at(o, sort.name)}.foundsWith gives {name} twice" for name in repeated(block["block"] for block in own)]
        unreadable = [problem for block in own for problem in block_problems(o, block)]
        problems += [f"{at(o, problem)}" for problem in unreadable]
        itself = [sprout for block in blocks for sprout in block["foundsSprouts"] if is_core(sprout)]
        problems += [f"{at(o, extra.label)} is the body itself, but {itself[0].label} is already" for extra in itself[1:]]
        if not itself and any(is_core(sprout) for block in species["foundsWith"] for sprout in block["foundsSprouts"]):
            problems.append(f"{at(o, sort.name)} leaves out the body itself, which its species has")
        if itself and species["core"] is None:
            problems.append(f"{at(o, itself[0].label)} is the body itself, but {species.name} has no core for it to shape")
        if not unreadable:
            problems += [f"{at(o, sort.name)} {problem}" for problem in misfits(o, species, blocks)]
        problems += [at(o, problem) for problem in other_meanings(own, meant)]
    return problems + bodies_apart(o)


def check_newborns_have_a_face(o: Ontology) -> list[str]:
    """Somebody holds an egg, and looks at who comes out of it: there are large eyes, or a broad smile, with nothing before them. Blocks are
    passed on apart. So all sorts have that in one and the same block, or two of them could have a grandchild without any."""
    hatch = [(sort, blocks) for sort, species, blocks in sorts_of_founder(o) if species["hatchesWhen"] and blocks]
    names = sorted({block["block"] for _, blocks in hatch for block in blocks})
    wrong = {name: [f"{at(o, sort.name)} {problem}" for sort, blocks in hatch for problem in faceless(o, name, blocks)] for name in names}
    return min(wrong.values(), key=len, default=[])


def faceless(o: Ontology, name: str, blocks: tuple[Entry, ...]) -> Iterator[str]:
    """Why one sees no face in whoever has just hatched with what founders carry in this block."""
    sprouts = [sprout for block in blocks if block["block"] == name for sprout in block["foundsSprouts"] if not is_core(sprout)]
    born = [(sprout, at_birth(o, sprout)) for sprout in sprouts]
    (least, most), eyes = EYE_WIDTHS, [(sprout, now) for sprout, now in born if now.get("Seeing", 0) >= SEES]
    if not any(looks_at_you(sprout) and now.get("Width", 0) >= least for sprout, now in eyes) and not any(
        "Opening" in now and now.get("Width", 0) >= BROAD_SMILE for _, now in born
    ):
        yield (
            f"hatches without a face in {name}: no eye in the middle of its head begins with a Width of {least} and a Seeing of {SEES}, "
            f"and no mouth with a Width of {BROAD_SMILE}"
        )
    for sprout, now in eyes:
        if now.get("Width", 0) > most:
            yield f"hatches with goggles: {sprout['address']} begins with a Width of {now['Width']}, and {most} is the most for an eye"
    for sprout, now in born:
        if not now.keys() & {"Seeing", "Opening"} and (size := max(now.get("Length", 0), now.get("Width", 0))) > NUB:
            yield f"hatches with {sprout['address']} before its face: that begins at {size}, and only eyes and mouths begin above {NUB}"


def looks_at_you(eye: Entry) -> bool:
    """Whether an eye sits where one finds it at once: one of a pair, or a single one in the middle."""
    if eye["onRegion"] is None:
        return False
    along, around = PAIR_ALONG if eye["mirrored"] else MIDDLE_ALONG, PAIR_AROUND if eye["mirrored"] else (0.0, 0.0)
    return along[0] <= eye["along"] <= along[1] and around[0] <= abs(shorter_way(0.0, eye["around"])) <= around[1]


def at_birth(o: Ontology, sprout: Entry) -> dict[str, float]:
    """What a part measures as it hatches, by what is measured: nothing that grows afterwards has begun to."""
    channels = [(o.entry(level["quality"]), level["startingLevel"]) for level in sprout["foundsLevels"]]
    return {
        channel["primitive"]: channel["startingLevel"] if own is None else own
        for channel, own in channels
        if channel.cls.name == "GrowthChannelDefinition"
    }


def bodies_apart(o: Ontology) -> list[str]:
    """Where two species or lines have the body itself in different blocks, or at different addresses. Any two can have young together, and
    a child of such two would inherit two bodies, or none."""
    found: dict[tuple[str, str], str] = {}
    for sort, _, _ in sorts_of_founder(o):
        for block in sort["foundsWith"]:
            for sprout in (one for one in block["foundsSprouts"] if is_core(one)):
                found.setdefault((block["block"], sprout["address"]), sprout.label)
    (first, *others) = found or [None]
    return [
        f"{at(o, found[place])} is the body itself at {' '.join(place)}, but {found[first]} has it at {' '.join(first)}: any two can have "
        "young together, so all species have it in one place"
        for place in others
    ]


def misfits(o: Ontology, species: Entry, blocks: tuple[Entry, ...]) -> Iterator[str]:
    """Where founders already go past the limits of their species, or grow where its core lets nothing grow."""
    limits, parts = species["bodyLimits"], 0
    if not blocks or limits is None:
        return  # then it has no parts, and needs no limits, or a shape says that it needs some
    core = o.entry(species["core"]) if species["core"] else None
    open_regions = {place["region"] for place in core["coreRegions"] if place["takesParts"]} if core else set()
    for block in blocks:
        others = {sprout["address"]: sprout for sprout in block["foundsSprouts"]}
        if (held := len(block["foundsAlleles"]) + len(others)) > limits["mostOccurrences"]:
            yield f"has {held} occurrences in {block['block']}, but mostOccurrences is {limits['mostOccurrences']}"
        for sprout in (one for one in others.values() if not is_core(one)):
            parts += 2 if is_twice(sprout, others) else 1
            if depth(sprout, others) > limits["deepestBranching"]:
                yield f"has {sprout['address']} deeper than deepestBranching allows, which is {limits['deepestBranching']}"
            if sprout["onRegion"] and sprout["onRegion"] not in open_regions:
                yield f"has {sprout['address']} on {sprout['onRegion']}, where its core has no room for a part"
    if parts > limits["mostParts"]:
        yield f"begins with {parts} parts, but mostParts is {limits['mostParts']}"


def check_circles_of_color(o: Ontology) -> list[str]:
    """Nothing reckons with how much there is of a measure that goes round, or shares it out: at the end of a circle is its beginning."""
    round_ones, channels = {str(name) for name in o.schema.objects(LIFE.Primitive, LIFE.goesRound)}, round_channels(o)
    used = [(r.label, name) for r in o.all("ReadingDefinition") for name in r["reckonedFrom"].get("multiplies") or ()]
    used += [(use.label, use["channel"]) for a in o.all("AllocationDefinition") for use in a["uses"]]
    why = "but that is a place on a circle, and there is no more or less of one"
    problems = [f"{at(o, label)} reckons with {name}, {why}" for label, name in used if name in channels]
    return problems + [f"Primitive says {name} goesRound, but doesn't have it" for name in round_ones - set(o.choices(LIFE.Primitive))]


def check_mutations(o: Ontology) -> list[str]:
    """How often something mutates depends on nothing but the genes of whoever passes it on."""
    return [
        f"{at(o, factor.label)} must read a gene: nothing that happened to a parent changes what it passes on"
        for mutation in o.all("MutationDefinition")
        for factor in mutation["scaledBy"]
        if not factor.get("quantity") or not o.is_kind_of(factor["quantity"], "GeneDefinition")
    ]


def founding(o: Ontology) -> Iterator[tuple[Entry, dict[str, Entry]]]:
    """Every sprout some founder begins with, and all those of its block."""
    for sort, _, _ in sorts_of_founder(o):
        for block in sort["foundsWith"]:
            others = {sprout["address"]: sprout for sprout in block["foundsSprouts"]}
            yield from ((sprout, others) for sprout in others.values())


@once
def inherited(o: Ontology) -> dict[str, tuple[float, float]]:
    """The lowest and highest level a sprout can ever give each channel and direction that any founder's names.

    Nothing gives a sprout a channel it hasn't: a new one is made like an old one.
    """
    found: dict[str, tuple[float, float]] = {}
    for sprout, _ in founding(o):
        for level in sprout["foundsLevels"]:
            low, high = found.get(level["quality"], (1.0, 0.0))
            mean, spread = level["founderMean"], level["founderSpread"]
            found[level["quality"]] = (min(low, max(0.0, mean - spread)), max(high, min(1.0, mean + spread)))
    for name in found:
        if any(happens(mutation, "Shift", "Sprouts") and name in (mutation["onlyTo"] or found) for mutation in o.all("MutationDefinition")):
            found[name] = (0.0, 1.0)
    return found


@once
def own_starts(o: Ontology) -> dict[str, set[float]]:
    """Where a channel begins in parts whose sprout says so itself, over all founders. Whoever inherits such a sprout has it from there."""
    found: dict[str, set[float]] = {}
    for level in (level for sprout, _ in founding(o) for level in sprout["foundsLevels"] if level["startingLevel"] is not None):
        found.setdefault(level["quality"], set()).add(level["startingLevel"])
    return found


# What makes one sprout more, and what of it can put one on another
ADDS, DEEPENS = ("Copy", "Extend", "Graft"), ("Extend", "Graft")


def happens(mutation: Entry, does: str, to: str) -> bool:
    return (mutation["does"], mutation["appliesTo"]) == (does, to) and mutation["mutationChance"] > 0


# ---- Growing ----


def check_directions(o: Ontology) -> list[str]:
    """All directions are weighed against one another at one moment, and no two channels say how parts join."""
    problems, directions = [], o.all("DirectionDefinition")
    windows = sorted({direction["developsDuring"] for direction in directions})
    if len(windows) > 1:
        names = " and ".join(windows)
        problems.append(f"directions are decided between when one window closes, so they must all share one, and not {names}")
    if len(directions) == 1:
        problems.append(f"{at(o, directions[0].name)} is the only direction, so there is nothing to decide: a part needs at least two")
    joining = [channel.name for channel in o.all("GrowthChannelDefinition") if channel["primitive"] == "Joining"]
    if len(joining) > 1:
        problems.append(f"{' and '.join(joining)} both say how parts join, but a part joins or it doesn't")
    for quality in o.all("GrowthChannelDefinition"):
        if quality.name not in inherited(o) and not quality["keptFor"]:
            problems.append(f"{at(o, quality.name)} can never be in any part: no founder's sprout says anything about it")
    return problems


# ---- How far bodies can go ----


@dataclass(frozen=True)
class Room:
    """What the limits leave for one block, over all species and lines that have it, since any two can have young together."""

    regions: frozenset[str]  # where its sprouts begin. A new one only ever comes beside or on one of its block, so there are no others
    sprouts: int  # the most a founder has
    joiners: int  # the most of those that have something to join with, which no mutation gives to one that hasn't
    deepest: int  # the most parts one on another that a founder has
    twice: bool  # whether any of its parts can be there on both sides
    sided: bool  # whether all that can join are, so that none is in the middle where both sides could. What is there twice stays so


@functools.lru_cache(maxsize=4096)
def room_of(block: Entry, joining: frozenset[str]) -> Room | None:
    """What founders have in one block. This is asked again and again, and nothing changes a block once it is read."""
    others = {sprout["address"]: sprout for sprout in block["foundsSprouts"] if not is_core(sprout)}
    if not others:
        return None
    joiners = [is_twice(s, others) for s in others.values() if joining & {level["quality"] for level in s["foundsLevels"]}]
    return Room(
        frozenset(root(sprout, others)["onRegion"] for sprout in others.values()),
        len(others),
        len(joiners),
        max(depth(sprout, others) or 0 for sprout in others.values()),
        any(is_twice(sprout, others) for sprout in others.values()),
        all(joiners),
    )


@once
def rooms(o: Ontology) -> dict[str, Room]:
    found: dict[str, Room] = {}
    joining = frozenset(channel.name for channel in o.all("GrowthChannelDefinition") if channel["primitive"] == "Joining")
    for block in (block for sort in o.all("SpeciesDefinition") + o.all("LineDefinition") for block in sort["foundsWith"]):
        if (room := room_of(block, joining)) is not None:
            before = found.get(block["block"], room)
            found[block["block"]] = Room(
                before.regions | room.regions,
                max(before.sprouts, room.sprouts),
                max(before.joiners, room.joiners),
                max(before.deepest, room.deepest),
                before.twice or room.twice,
                before.sided and room.sided,
            )
    return found


def gained_per_passing(o: Ontology, terms: Iterable[Entry] = ()) -> int:
    """The most sprouts a block can gain each time it is passed on: by today's limits, or by those a pairing was agreed under."""
    limits = [species["bodyLimits"] for species in o.all("SpeciesDefinition") if species["bodyLimits"]]
    can_gain = any(happens(m, does, "Sprouts") for m in o.all("MutationDefinition") for does in ADDS)
    return max((limit["additionsPerPassing"] for limit in [*(limits if can_gain else ()), *terms]), default=0)


def most_parts(o: Ontology, generation: float, joined: bool, only: frozenset[str] | None = None) -> float:
    """The most parts anyone can have so many generations after the founders: in all, or `joined` in one surface.

    `only` leaves out what doesn't begin on one of these regions.
    """
    limits = [species["bodyLimits"] for species in o.all("SpeciesDefinition") if species["bodyLimits"]]
    if not limits:
        return 0
    gained = gained_per_passing(o)
    largest = max(limit["mostOccurrences"] for limit in limits)
    everywhere = rooms(o)
    # What is grafted can come from any block, and beside something that is there twice it is so too.
    grafts = generation > 0 and gained > 0 and any(happens(m, "Graft", "Sprouts") for m in o.all("MutationDefinition"))
    joiners = [room for room in everywhere.values() if room.joiners]

    def count(held: int, twice: bool) -> float:
        # With endless generations and nothing gained, 0 times infinity is not a number.
        return min(held + (generation * gained if gained else 0), largest) * (2 if twice else 1)

    there = {name: room for name, room in everywhere.items() if only is None or room.regions & only}
    if joined:
        # Only neighbors join, and neighbors begin on the same region. Two sides only meet in a part that is in the middle.
        regions = {region for room in there.values() for region in room.regions if only is None or region in only}
        by_region = [[room for room in there.values() if region in room.regions] for region in regions]
        # Whatever is on one side only is there a second time on the other, and that takes as much of what a body can show.
        most = max(limit["mostParts"] for limit in limits)
        able = [[room for room in here if room.joiners or (grafts and joiners)] for here in by_region]
        each = [(here, all(room.sided for room in (joiners if grafts else here))) for here in able]
        return max(
            (
                min(sum(count(room.joiners, (room.twice or grafts) and not sided) for room in here), most // 2 if sided else most)
                for here, sided in each
            ),
            default=0,
        )
    parts = sum(count(room.sprouts, room.twice or grafts) for room in there.values())
    return min(parts, max(limit["mostParts"] for limit in limits))


def longest_line(o: Ontology, generation: float, only: frozenset[str] | None = None) -> float:
    """The most parts one on another that anyone can have so many generations after the founders. Only an Extend and a Graft put one on
    another, and what is attached to a sprout is always in its own block."""
    limits = [species["bodyLimits"] for species in o.all("SpeciesDefinition") if species["bodyLimits"]]
    if not limits:
        return 0
    deepens = any(happens(mutation, does, "Sprouts") for mutation in o.all("MutationDefinition") for does in DEEPENS)
    gained = generation * gained_per_passing(o) if deepens and gained_per_passing(o) else 0
    there = [room.deepest for room in rooms(o).values() if only is None or room.regions & only]
    longest = max(there, default=0) + gained if there else 0
    return min(longest, max(limit["deepestBranching"] for limit in limits), max(limit["mostParts"] for limit in limits))


def least_measures(o: Ontology, reading: Entry, amount: float, among: str | None = None) -> tuple[dict[str, float], bool]:
    """The least there must be of each channel, over all the parts of a body together, for a reading to come to some raw amount, and whether
    that is for each of the parts that `among` counts. It is for a reading that says what portion of those is one thing or another.

    No measure is above 1. So what is multiplied in a part is never more than any one of its factors, and a sum of such products is never
    more than there is of each channel in them.
    """
    measure, for_each = reading["reckonedFrom"], False
    if measure.cls.name == "Ratio" and among is not None and measure["over"] == among:
        measure, for_each = o.entry(measure["portion"]).get("reckonedFrom"), True
    if measure is None or measure.cls.name != "BodyMeasure":
        return {}, False
    if measure["gathers"] == "Count" and not for_each:
        amount = math.ceil(amount - NEARLY)
    needs: dict[str, float] = {}
    for test in (test for test in measure["where"] if test.get("channel")):
        needs[test["channel"]] = max(needs.get(test["channel"], 0.0), test["atLeast"] or 0.0)
    return {channel: amount * each for channel, each in {**needs, **dict.fromkeys(measure["multiplies"], 1.0)}.items()}, for_each


def room_for(allocation: Entry, parts: float) -> float:
    """All there is of an allocation in a body with so many of the parts it is shared among: one whole, and some for each further one."""
    return 1.0 if allocation["sharedAmong"] is None else 1.0 + allocation["furtherShare"] * (max(parts, 1) - 1)


def has_skin(o: Ontology, allocation: Entry, channels: set[str]) -> bool:
    """Whether a part with these channels is one of those an allocation is shared among."""
    among = allocation["sharedAmong"]
    return among is not None and all(test.get("channel") in channels for test in o.entry(among)["reckonedFrom"]["where"])


def check_shared_among(o: Ontology) -> list[str]:
    """How much there is to share is settled as a body begins. If it went by anything that grows, growing would make room for growing."""
    problems = []
    for allocation in (a for a in o.all("AllocationDefinition") if a["sharedAmong"] is not None):
        counted = o.entry(allocation["sharedAmong"])["reckonedFrom"]
        lasting = counted.cls.name == "BodyMeasure" and counted["gathers"] == "Count" and not counted["multiplies"]
        if not lasting or any(not test.get("channel") or test["atLeast"] or test["below"] is not None for test in counted["where"]):
            problems.append(
                f"{at(o, allocation.name)} is sharedAmong {allocation['sharedAmong']}, but that isn't a Count of parts by nothing but "
                "the channels they have, atLeast 0. How much there is to share may never change while a body grows"
            )
    return problems


def share_needed(o: Ontology, allocation: Entry, amounts: Mapping[str, float]) -> float:
    """The least portion of all a body has of an allocation that is taken in one where all of these readings come to these raw amounts,
    however many parts it has: more than 1 can't be. One measure can serve several, so only the largest need of a channel counts."""
    among = allocation["sharedAmong"]
    needs = [least_measures(o, o.entry(name), amount, among) for name, amount in amounts.items()]
    uses = []  # what each use needs in all, whatever the number of parts, and what for each of them
    for use in allocation["uses"]:
        fixed, each = (max((n.get(use["channel"], 0.0) for n, one in needs if one is kind), default=0.0) for kind in (False, True))
        uses.append((use["takes"] * fixed, use["takes"] * each))

    def taken(parts: float) -> float:
        return sum(max(fixed, each * parts) for fixed, each in uses) / room_for(allocation, parts)

    if among is None:
        return taken(1)
    # Between two numbers of parts at which another need becomes the larger one, it only rises or only falls. So it is least at one of
    # those, with one part, or with more than anybody could count.
    turns = {fixed / each for fixed, each in uses if each > 0 and fixed > each}
    endless = [sum(each for _, each in uses) / allocation["furtherShare"]] if allocation["furtherShare"] > 0 else []
    return min(*endless, *(taken(max(1, near(turn))) for turn in {1.0, *turns} for near in (math.floor, math.ceil)), math.inf)


def crowded_out(o: Ontology, amounts: Mapping[str, float]) -> str | None:
    """Why no body can have all of these readings at these raw amounts, or None when what competes leaves room for them."""
    full = next((a for a in o.all("AllocationDefinition") if share_needed(o, a, amounts) > 1 + NEARLY), None)
    return f"no body has room for that much {' and '.join(sorted(amounts))}, by what {full.name} shares out" if full else None


@once
def most(o: Ontology, reading: Entry, generation: float = math.inf, fullest: float = 1.0) -> float:
    """The most a reading can come to so many generations after the founders, by the limits alone: of how many parts there can be, none of
    which gives more than `fullest`, and of what those share."""
    shares = [share_needed(o, allocation, {reading.name: 1.0}) for allocation in o.all("AllocationDefinition")]
    by_share = min((1 / share for share in shares if share > 0), default=math.inf)
    if reading["reckonedFrom"].get("gathers") == "Count" and by_share < math.inf:
        by_share = math.floor(by_share + NEARLY)
    return min(most_by_parts(o, reading, generation) * fullest, by_share)


def most_by_parts(o: Ontology, reading: Entry, generation: float) -> float:
    amount = reading["reckonedFrom"]
    if amount.cls.name != "BodyMeasure":
        return math.inf
    regions = [frozenset({test["growsFrom"]}) for test in amount["where"] if test.get("growsFrom")]
    if len(set(regions)) > 1:
        return 0
    only = regions[0] if regions else None
    if amount["gathers"] == "Longest":
        return longest_line(o, generation, only)
    if amount["gathers"] != "Largest":
        return most_parts(o, generation, joined=False, only=only)
    # One part can always be the largest by itself, whether or not it could join any.
    return max(most_parts(o, generation, joined=True, only=only), min(most_parts(o, generation, joined=False, only=only), 1))


# ---- A saved body ----


class Holder(Protocol):
    """Whoever has a body and a genome, by the fields of what is saved about them."""

    def has(self, name: str) -> Any: ...


# What tells one part of a body from another, for life.
PART = ("block", "address", "onSide")
type PartKey = tuple[str, str, str]


def body_problems(o: Ontology, i: Holder) -> Iterator[str]:
    """What is wrong with a body a story gives: parts attached to nothing or in a circle, half of a mirrored pair, what its genome doesn't
    say, and what is settled about its parts in a way that contradicts them."""
    parts = {tuple(part[key] for key in PART): part for part in i.has("bodyParts") or ()}
    itself = [part for part in parts.values() if is_core(part)]
    yield from (f"{extra.label} is the body itself, but {itself[0].label} is already" for extra in itself[1:])
    ways = {tuple(record[key] for key in PART) for record in i.has("committedDirections") or ()}
    for part in (part for part in itself if part["evidence"] or tuple(part[key] for key in PART) in ways):
        yield f"{part.label} is the body itself, which goes no way, but something speaks for one"
    grown = {scaffold["block"]: scaffold["grownFrom"] for scaffold in i.has("scaffolds") or ()}
    for (block, address, side), part in parts.items():
        if part["onSprout"] is not None and any(is_core(one) and one["address"] == part["onSprout"] for one in parts.values()):
            yield f"{part.label} is attached to {part['onSprout']}, but that is the body itself: parts grow on its regions"
        elif part["onSprout"] is not None and above(part, parts) is None:
            yield f"{part.label} is attached to {part['onSprout']}, but there is no such part on its side or in the middle"
        elif in_circle(part, parts):
            yield f"{part.label} is attached to itself, in a circle"
        pair = {one for one in ("Original", "Mirrored") if (block, address, one) in parts}
        if len(pair) == 1:
            yield f"{part.label} is {side}, but the other of the two isn't there: they are there together, or it is the Middle one"
        elif pair and (block, address, "Middle") in parts:
            yield f"{part.label} is on a side and in the Middle, but a sprout gives one part or two"
        if block not in grown:
            yield f"{part.label} is there, but scaffolds doesn't say which of its two variants of {block} it grows from"
        else:
            yield from ungrown(o, i, part, grown[block])
        for key, name in (("measures", "channel"), ("evidence", "direction")):
            yield from (f"{part.label}.{key} gives {twice} twice" for twice in repeated(one[name] for one in part[key]))
    for name in ("committedMeasures", "committedDirections", "committedJoins"):
        for record in i.has(name) or ():
            named = [tuple(record[key] for key in PART)]
            if name == "committedJoins":
                named.append(tuple(record[key] for key in ("joinedBlock", "joinedAddress", "joinedSide")))
                if named[0] == named[1]:
                    yield f"{record.label} joins a part with itself"
            missing = [part for part in named if part not in parts]
            yield from (f"{record.label} is about {' '.join(part)}, but it has no such part" for part in missing)
            if missing or len(set(named)) < len(named):
                continue
            if name == "committedJoins":
                yield from (type(problem)(f"{record.label} {problem}") for problem in join_problems(o, i, parts, *named))
            elif name == "committedMeasures":
                has = next((one["level"] for one in parts[named[0]]["measures"] if one["channel"] == record["channel"]), None)
                if has != record["level"]:
                    says = "says nothing of it" if has is None else f"has {has:g}"
                    yield f"{record.label} settles {record['channel']} at {record['level']:g} for good, but its part {says}"


def above(part: Entry, parts: dict[PartKey, Entry]) -> PartKey | None:
    """The part another one is attached to: on its side, or in the middle."""
    options = [(part["block"], part["onSprout"], side) for side in (part["onSide"], "Middle")]
    return next((key for key in options if key in parts), None)


def in_circle(part: Entry, parts: dict[PartKey, Entry]) -> bool:
    seen: set[PartKey] = set()
    while part["onRegion"] is None:
        key = above(part, parts)
        if key is None or key in seen:
            return key is not None
        seen.add(key)
        part = parts[key]
    return False


def ungrown(o: Ontology, i: Holder, part: Entry, grown_from: str) -> Iterator[str]:
    """Whether the variant a body grows from has the sprout of a part, attached as it is and there as often. The body itself can grow from
    both, and then it leans halfway between them."""
    if grown_from == "Both":
        sets = [i.has(name) for name in ("firstSet", "secondSet")]
        found = [
            next((s for b in one["blocks"] if b["block"] == part["block"] for s in b["sprouts"] if s["address"] == part["address"]), None)
            for one in sets
            if one
        ]
        if not is_core(part):
            yield f"{part.label} grows from both variants of {part['block']}, but only the body itself ever does"
        elif len(found) == 2 and None in found:
            yield f"{part.label} grows from both variants of {part['block']}, but only one of its sets has {part['address']}"
        elif len(found) == 2:
            wanted = halfway(o, *found)
            # Only which side it leans to goes round. Upright and lying flat are the two ends of how far.
            far = {"leaning": part["leaning"] - wanted["leaning"], "turned": shorter_way(part["turned"], wanted["turned"])}
            off = [name for name, way in far.items() if abs(way) > NEARLY]
            yield from (f"{part.label}.{name} is {part[name]:g}, but halfway between its two sets is {wanted[name]:g}" for name in off)
        return
    inherited = i.has({"First": "firstSet", "Second": "secondSet"}[grown_from])
    block = next((one for one in inherited["blocks"] if one["block"] == part["block"]), None) if inherited else None
    if inherited is None:
        return
    sprouts = {sprout["address"]: sprout for sprout in block["sprouts"]} if block else {}
    if (sprout := sprouts.get(part["address"])) is None:
        yield f"{part.label} grows from {part['block']} of its {grown_from} set, but that has no sprout {part['address']}"
    elif (sprout["onRegion"], sprout["onSprout"]) != (part["onRegion"], part["onSprout"]):
        yield f"{part.label} isn't attached as its sprout says"
    elif is_twice(sprout, sprouts) != (part["onSide"] != "Middle"):
        gives = "one on each side" if is_twice(sprout, sprouts) else "one in the Middle"
        yield f"{part.label} is {part['onSide']}, but its sprout gives {gives}"


def join_problems(o: Ontology, i: Holder, parts: dict[PartKey, Entry], one: PartKey, other: PartKey) -> Iterator[str]:
    """Why two parts can never have become one surface."""
    if {one[2], other[2]} == {"Original", "Mirrored"}:
        yield "joins two on opposite sides, but only one in the Middle can be a neighbor of both"
    elif not neighbors(parts, one, other):
        yield "joins two that aren't neighbors: attached to each other, or both to the same"
    ways = {tuple(record[key] for key in PART): record["direction"] for record in i.has("committedDirections") or ()}
    if ways.get(one) is None or ways.get(one) != ways.get(other):
        yield "joins two that haven't both gone the same way"
    joining = {channel.name: channel["joinsAt"] for channel in o.all("GrowthChannelDefinition") if channel["primitive"] == "Joining"}
    settled = {tuple(record[key] for key in PART): record for record in i.has("committedMeasures") or () if record["channel"] in joining}
    if not {one, other} <= set(settled):
        yield "joins two, but how readily each joins isn't settled for both"
        return
    least = min((settled[one], settled[other]), key=lambda record: record["level"])
    if least["level"] <= 0:
        yield f"joins two, but {' '.join(one if least is settled[one] else other)} has nothing to join with"
    elif least["level"] < joining[least["channel"]]:
        # It may have joined under other rules, and what has joined stays so.
        yield Outdated(
            f"joins two, of which one settled at {least['level']:g}, but by today's {least['channel']}.joinsAt they join from "
            f"{joining[least['channel']]:g} on"
        )


def neighbors(parts: dict[PartKey, Entry], one: PartKey, other: PartKey) -> bool:
    first, second = above(parts[one], parts), above(parts[other], parts)
    regions = parts[one]["onRegion"], parts[other]["onRegion"]
    return (
        first == other or second == one or (first is not None and first == second) or (regions[0] is not None and regions[0] == regions[1])
    )
