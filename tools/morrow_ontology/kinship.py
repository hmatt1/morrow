"""Works out who is related to whom, and checks what homes have agreed on about a child.

Everything here goes by keys and never by a name or an id, so it comes to the same on any phone that knows the same. What isn't known is
never taken for granted: ancestry that is missing, or that two worlds tell differently, is unknown, and unknown isn't unrelated.

A pairing is judged by what is in it: the terms and the lineages it was agreed on with. So neither newer rules nor anything learned later
can make one wrong that was right.
"""

from __future__ import annotations

import math
from collections.abc import Iterable, Iterator
from dataclasses import dataclass

from .inheritance import block_problems, depth, is_core, is_twice, repeated
from .model import Entry, Ontology

RELATED, UNKNOWN, APART = "related", "unknown", "apart"


@dataclass(frozen=True)
class Known:
    """Where somebody comes from: the one conception its genome came from, and its parents' keys. No parents is a founder."""

    origin: str | None = None
    parents: tuple[str, ...] | None = None  # None when it isn't known
    disputed: bool = False  # whether two histories contradicted each other. Nothing told later settles that

    def with_what(self, told: Known) -> Known:
        """The same with what is told besides. Where that contradicts what was known, the ancestry is unknown from then on."""
        parents = None not in (self.parents, told.parents) and set(self.parents) != set(told.parents)
        origins = None not in (self.origin, told.origin) and self.origin != told.origin
        if parents or origins or self.disputed or told.disputed:
            return Known(self.origin or told.origin, None, disputed=True)
        return Known(self.origin or told.origin, self.parents if self.parents is not None else told.parents)


def learn(known: dict[str, Known], key: str, told: Known) -> None:
    known[key] = known[key].with_what(told) if key in known else told


def learn_told(known: dict[str, Known], lineages: Iterable[Entry]) -> None:
    """What one world tells another about where somebody comes from."""
    for told in lineages:
        parents = tuple(told[key] for key in ("firstParentKey", "secondParentKey") if told[key])
        founder = told["foundedIn"] is not None
        origin = told["geneticOrigin"] or (told["key"] if founder else None)
        learn(known, told["key"], Known(origin, parents if parents or founder else None, disputed=told["disputed"] is True))


def as_agreed(pairing: Entry) -> dict[str, Known]:
    """What both homes knew of the two as they agreed."""
    known: dict[str, Known] = {}
    for side in sides_of(pairing):
        learn_told(known, side["lineages"])
    return known


def relation(known: dict[str, Known], one: str, other: str, within: int) -> str:
    """Whether two share anybody, or a genetic origin, within so many generations back, each being generation 0 of its own."""
    keys, origins, complete = zip(*(forebears(known, key, within) for key in (one, other)))
    if keys[0] & keys[1] or origins[0] & origins[1]:
        return RELATED
    return APART if all(complete) else UNKNOWN


def forebears(known: dict[str, Known], key: str, within: int) -> tuple[set[str], set[str], bool]:
    """Everyone up to so many generations back with their genetic origins, and whether that is all there are."""
    keys, frontier, complete = {key}, {key}, True
    for _ in range(within):
        parents = [known.get(one, Known()).parents for one in frontier]
        complete = complete and None not in parents
        frontier = {parent for some in parents for parent in some or ()}
        keys |= frontier
    everyone = [known.get(one, Known()) for one in keys]
    # Somebody of unknown origin could be the twin of anyone. So could somebody of whom two origins are told, in the last generation too.
    sure = all(one.origin and not one.disputed for one in everyone)
    return keys, {one.origin for one in everyone if one.origin}, complete and sure


def generation(known: dict[str, Known], key: str, seen: frozenset[str] = frozenset()) -> float:
    """How many generations after the founders somebody is at most: endlessly many when that isn't known."""
    parents = known.get(key, Known()).parents
    if parents is None or key in seen:
        return math.inf
    return max((generation(known, parent, seen | {key}) + 1 for parent in parents), default=0)


# ---- What homes agree on ----


def sides_of(pairing: Entry) -> tuple[Entry, Entry]:
    return pairing["firstSide"], pairing["secondSide"]


def key_of(*offers: str) -> str:
    """The key of a pairing, from the keys of its offers in the order of its sides."""
    return "+".join(offers)


def set_problems(o: Ontology, holder: Entry, most: float = math.inf) -> Iterator[str]:
    """Why a whole genome can't be read, wherever it is written, or holds more than `most` in one block."""
    for name in ("firstSet", "secondSet"):
        if (inherited := holder[name]) is None:
            continue
        for block in repeated(block["block"] for block in inherited["blocks"]):
            yield f"{holder.label}.{name} has {block} twice"
        itself = [sprout for block in inherited["blocks"] for sprout in block["sprouts"] if is_core(sprout)]
        yield from (f"{extra.label} is the body itself, but {itself[0].label} is already" for extra in itself[1:])
        for block in inherited["blocks"]:
            yield from block_problems(o, block)
            if (held := len(block["alleles"]) + len(block["sprouts"])) > most:
                yield f"{block.label} has {held} occurrences, but no block could ever hold more than {most}"


def most_occurrences(o: Ontology, terms: Iterable[Entry] = ()) -> float:
    """The most a block of anyone can hold: by today's limits, or by those a pairing was agreed under."""
    limits = [species["bodyLimits"] for species in o.all("SpeciesDefinition") if species["bodyLimits"]]
    return max((limit["mostOccurrences"] for limit in [*limits, *terms]), default=math.inf)


def pairing_problems(o: Ontology, pairing: Entry) -> Iterator[str]:
    """Why two homes could never both have written this pairing, or a child of it couldn't be claimed."""
    where, (first, second), children, terms = pairing.label, sides_of(pairing), pairing["children"], pairing["terms"]
    key = key_of(first["offerKey"], second["offerKey"])
    if first["parentKey"] >= second["parentKey"]:
        yield f"{where} must name the parent whose key comes first as firstSide, or the two homes would write it differently"
    if pairing["pairingKey"] != key:
        yield f"{where} is called {pairing['pairingKey']}, but its two offers make it {key}, and nothing else tells it from another try"
    homes, given = [first["homeKey"], second["homeKey"]], [child["forHome"] for child in children]
    if sorted(set(homes)) != sorted(given):
        yield f"{where} gives children to {listed(given)}, but each of its homes gets one: {listed(sorted(set(homes)))}"
    twins = terms["offspring"] == "Twins"
    for place, child in enumerate(children, 1):
        for name, says in (("childKey", f"{key}/child/{place}"), ("geneticOrigin", f"{key}/origin/{1 if twins else place}")):
            if child[name] != says:
                yield f"{child.label}.{name} is {child[name]}, but by its offers and terms ({terms['offspring']}) it is {says}"
    if twins and len({(said(child, "firstSet"), said(child, "secondSet")) for child in children}) > 1:
        yield f"{where} has twins that inherit different things"
    most = most_occurrences(o, [terms])
    for holder in (first, second, *children):
        yield from set_problems(o, holder, most)
        yield from too_new(o, holder, pairing["rulesVersion"])
    for side in (first, second):
        if side["parentKey"] not in {told["key"] for told in side["lineages"]}:
            yield f"{side.label} brings {side['parentKey']}, but its lineages leave out where that comes from"
    for child in children:
        if child["species"] not in (first["species"], second["species"]):
            yield f"{child.label} is a {child['species']}, but neither parent is"
        for name, side in (("firstSet", first), ("secondSet", second)):
            yield from strayed(child[name], side, terms)


def too_new(o: Ontology, holder: Entry, rules: int) -> Iterator[str]:
    """What a genome names that the rules it was agreed under don't have. Both phones must treat that as unknown, or they would come to
    different children."""
    for part in holder.walk():
        for key in ("species", "block", "gene", "quality", "onRegion", "copiedFromBlock"):
            if (name := part.get(key)) in o.entries and (since := o.entry(name)["knownSince"]) > rules:
                yield f"{part.label} names {name}, which only came with rules {since}: what was agreed under {rules} keeps it as unknown"


def strayed(inherited: Entry, side: Entry, terms: Entry) -> Iterator[str]:
    """What a child's set holds that can't have come from this parent, by whatever can happen as a block is passed on."""
    carried = [side[name] for name in ("firstSet", "secondSet")]
    # One of the two is passed on whole, and nothing that can happen to it takes the block itself away.
    for name in sorted(blocks_of(carried[0]) & blocks_of(carried[1]) - blocks_of(inherited)):
        yield f"{inherited.label} has no {name}, but both sets of its parent {side['parentKey']} do, so one of them was passed on"
    for block in inherited["blocks"]:
        variants = [variant for one in carried for variant in one["blocks"] if variant["block"] == block["block"]]
        if not variants:
            yield f"{inherited.label} has {block['block']}, which its parent {side['parentKey']} doesn't carry"
            continue
        reasons = [next(differences(block, variant, terms, carried), None) for variant in variants]
        if all(reasons):
            yield f"{block.label} can't come from either variant that {side['parentKey']} carries: {reasons[0]}"
    kept = {said(unknown) for one in carried for unknown in one["unknowns"]}
    for unknown in inherited["unknowns"]:
        if said(unknown) not in kept:
            yield f"{unknown.label} isn't as {side['parentKey']} carries it, but what nobody here knows is passed on letter for letter"


def blocks_of(inherited: Entry) -> set[str]:
    """The names of all blocks in a set, those included that nobody here knows."""
    return {block["block"] for block in inherited["blocks"]} | {unknown["unknownName"] for unknown in inherited["unknowns"]}


def differences(block: Entry, before: Entry, terms: Entry, carried: Iterable[Entry] = ()) -> Iterator[str]:
    """What no mutation could have made of a block that was handed on, by a parent that carried these two sets. A graft can come from any
    block of either that holds nothing unknown. How far a level can shift is a matter of tuning, and isn't asked."""
    if block["unknowns"] or before["unknowns"]:
        if said(block) != said(before):
            yield "it holds something unknown, so it is passed on letter for letter"
        return
    was = {occurrence["address"]: occurrence for occurrence in before["alleles"] + before["sprouts"]}
    sprouts, new = {sprout["address"]: sprout for sprout in block["sprouts"]}, []
    there = {sprout["address"]: sprout for sprout in before["sprouts"] if not is_core(sprout)}
    known = [one for inherited in carried for one in inherited["blocks"] if not one["unknowns"]]
    others = [(one["block"], sprout, one) for one in known for sprout in one["sprouts"]]
    for lost in (one["address"] for one in before["sprouts"] if is_core(one) and one["address"] not in sprouts):
        yield f"{lost} is the body itself, and that is never lost"
    if there and all(map(is_core, sprouts.values())):
        yield f"nothing is left of its sprouts ({listed(sorted(there))}), and no loss ever leaves none"
    for occurrence in block["alleles"] + block["sprouts"]:
        address, old = occurrence["address"], was.get(occurrence["address"])
        source, among = old or was.get(occurrence["copiedFrom"] or ""), before
        if old is None and occurrence.get("copiedFromBlock"):
            wanted = (occurrence["copiedFromBlock"], occurrence["copiedFrom"])
            found = [(sprout, one) for name, sprout, one in others if (name, sprout["address"]) == wanted]
            alike = (one for one in found if nature(one[0]) == nature(occurrence))
            source, among = next(alike, found[0] if found else (None, before))
        if source is None:
            yield f"{address} wasn't there, and is made from nothing that was"
        elif nature(occurrence) != nature(source):
            yield f"{address} is {' and '.join(nature(occurrence))}, but {'was' if old else 'is made from'} {' and '.join(nature(source))}"
        elif old and occurrence.cls.name == "Sprout" and place(occurrence) != place(old):
            yield f"{address} is attached elsewhere than what it comes from"
        elif old and occurrence.get("mirrored") != old.get("mirrored"):
            yield f"{address} is there on another number of sides than it was"
        elif old is None and occurrence.cls.name == "Sprout" and is_core(source):
            yield f"{address} is made from the body itself, and there is only ever one of that"
        elif old is None and occurrence.cls.name == "Sprout":
            new.append(address)
            if occurrence["onSprout"] not in there and place(occurrence) not in map(place, there.values()):
                yield f"{address} is attached elsewhere than what it comes from, and neither beside nor on anything that was there"
            if is_twice(source, {one["address"]: one for one in among["sprouts"]}) and not is_twice(occurrence, sprouts):
                yield f"{address} is there once, but what it is made from is there on both sides, and stays so"
            if (deep := depth(occurrence, sprouts)) is not None and deep > terms["deepestBranching"]:
                yield f"{address} is new and {deep} deep, but its terms allow {terms['deepestBranching']}"
    if len(new) > terms["additionsPerPassing"]:
        yield f"it gained {listed(new)} at once, but its terms allow {terms['additionsPerPassing']}"
    if len(block["alleles"]) + len(block["sprouts"]) > max(terms["mostOccurrences"], len(was)):
        yield f"it grew past the {terms['mostOccurrences']} occurrences its terms allow"


def nature(occurrence: Entry) -> tuple[str, ...]:
    """What never changes about an occurrence while it is passed on: its gene, or what its sprout says something about, and where that
    begins if it says so itself."""
    if occurrence.cls.name == "Allele":
        return (occurrence["gene"],)
    begins = {one["quality"]: one["startingLevel"] for one in occurrence["inheritedLevels"]}
    return tuple(name if start is None else f"{name} from {start:g}" for name, start in sorted(begins.items()))


def place(sprout: Entry) -> tuple[str | None, ...]:
    return sprout["onRegion"], sprout["onSprout"]


def said(entry: Entry, only: str | None = None) -> tuple:
    """What an entry says, to compare it with another wherever that is written."""
    values = {only: entry.values.get(only)} if only else entry.values
    return tuple(sorted((key, _said(value)) for key, value in values.items()))


def _said(value: object) -> object:
    if isinstance(value, Entry):
        return said(value)
    return tuple(map(_said, value)) if isinstance(value, tuple) else value


def listed(names: Iterable[str]) -> str:
    return " and ".join(names) or "nobody"
