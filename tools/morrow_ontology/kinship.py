"""Works out who is related to whom, and checks what homes have agreed on about a child.

Everything here goes by keys and never by a name or an id, so it comes to the same on any phone that knows the same. What isn't known is
never taken for granted: ancestry that is missing, or that two worlds tell differently, is unknown, and unknown isn't unrelated.
"""

from __future__ import annotations

import math
from collections.abc import Iterable, Iterator
from dataclasses import dataclass

from .inheritance import block_problems, repeated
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
            return Known(self.origin, None, disputed=True)
        return Known(self.origin or told.origin, self.parents if self.parents is not None else told.parents)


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
    origins = {origin for one in keys if (origin := known.get(one, Known()).origin)}
    # Somebody of unknown origin could be the twin of anyone.
    return keys, origins, complete and all(known.get(one, Known()).origin for one in keys)


def generation(known: dict[str, Known], key: str, seen: frozenset[str] = frozenset()) -> float:
    """How many generations after the founders somebody is at most: endlessly many when that isn't known."""
    parents = known.get(key, Known()).parents
    if parents is None or key in seen:
        return math.inf
    return max((generation(known, parent, seen | {key}) + 1 for parent in parents), default=0)


# ---- What homes agree on ----


def sides_of(pairing: Entry) -> tuple[Entry, Entry]:
    return pairing["firstSide"], pairing["secondSide"]


def set_problems(o: Ontology, holder: Entry) -> Iterator[str]:
    """Why a whole genome can't be read, wherever it is written."""
    for name in ("firstSet", "secondSet"):
        if (inherited := holder[name]) is None:
            continue
        for block in repeated(block["block"] for block in inherited["blocks"]):
            yield f"{holder.label}.{name} has {block} twice"
        for block in inherited["blocks"]:
            yield from block_problems(o, block)


def pairing_problems(o: Ontology, pairing: Entry) -> Iterator[str]:
    """Why two homes could never both have written this pairing, or a child of it couldn't be claimed."""
    where, (first, second), children = pairing.label, sides_of(pairing), pairing["children"]
    if first["parentKey"] >= second["parentKey"]:
        yield f"{where} must name the parent whose key comes first as firstSide, or the two homes would write it differently"
    if first["chanceHalf"] == second["chanceHalf"]:
        yield f"{where} has the same chanceHalf on both sides, but each home draws its own"
    homes, given = [first["homeKey"], second["homeKey"]], [child["forHome"] for child in children]
    if sorted(set(homes)) != sorted(given):
        yield f"{where} gives children to {listed(given)}, but each of its homes gets one: {listed(sorted(set(homes)))}"
    for twice in repeated(child["childKey"] for child in children):
        yield f"{where} gives two children the key {twice}"
    origins = {child["geneticOrigin"] for child in children}
    way = o.entry(pairing["pairedBy"])["offspring"] if pairing["pairedBy"] in o.entries else None
    if way == "Siblings" and len(origins) < len(children):
        yield f"{where} has children with one genetic origin, but {pairing['pairedBy']} gives Siblings"
    if way == "Twins" and len(origins) > 1:
        yield f"{where} has children with several genetic origins, but {pairing['pairedBy']} gives Twins"
    if len(origins) == 1 and len({(said(child, "firstSet"), said(child, "secondSet")) for child in children}) > 1:
        yield f"{where} has twins that inherit different things"
    for holder in (first, second, *children):
        yield from set_problems(o, holder)
    for child in children:
        if child["species"] not in (first["species"], second["species"]):
            yield f"{child.label} is a {child['species']}, but neither parent is"
        for name, side in (("firstSet", first), ("secondSet", second)):
            carried = blocks_of(side, "firstSet") | blocks_of(side, "secondSet")
            if new := sorted(blocks_of(child, name) - carried):
                yield f"{child.label}.{name} has {new[0]}, which its parent {side['parentKey']} doesn't carry"


def blocks_of(holder: Entry, name: str) -> set[str]:
    """The names of the blocks in one set, known here or not."""
    inherited = holder[name]
    return {block["block"] for block in inherited["blocks"]} | {unknown["unknownName"] for unknown in inherited["unknowns"]}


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
