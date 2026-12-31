"""What homes have agreed on in a story, and what can still come of what they said.

It follows the table in docs/SIMULATION.md, section 12, only as far as to say what is possible and from when on. Whether a pet likes another
well enough is for the simulation to show.
"""

from __future__ import annotations

import math
from collections.abc import Iterable, Iterator, Mapping
from dataclasses import dataclass, field
from typing import TYPE_CHECKING, Any

from .kinship import key_of, listed, pairing_problems, said, set_problems, sides_of
from .model import Entry, Ontology

if TYPE_CHECKING:
    from .stories import Individual, Story, World

# A second, and the place among the inputs of that second. Whatever a story starts with has been there before all of them.
type When = tuple[float, float]
BEFORE: When = (-math.inf, 0)


@dataclass(frozen=True)
class Offered:
    """One offer as one world knows it: whose it is, and since when it is here."""

    key: str
    parent: str
    home: str
    visit: str | None
    way: str
    since: When


@dataclass(frozen=True)
class Prospect:
    """A pairing that is final in a world, or can be from some moment on."""

    key: str
    parents: frozenset[str]
    children: dict[str, str]  # by the key of each child: that of the home that can claim it
    since: When
    way: str
    visit: str | None
    shown: bool  # whether the pets came to it during the story, so that all it asks for must happen there
    pairing: Entry | None = None


@dataclass
class Dealings:
    """All that one world knows of offers and pairings, from what it starts with and from what gets there."""

    homes: set[str]
    ours: dict[str, Offered] = field(default_factory=dict)
    theirs: dict[str, Offered] = field(default_factory=dict)
    saved: dict[str, Entry] = field(default_factory=dict)  # pairings that were approved here, by key
    told: list[tuple[When, Entry]] = field(default_factory=list)  # approvals that get here
    became: dict[str, set[str]] = field(default_factory=dict)  # by offer
    restored: bool = False

    def is_final(self, pairing: Entry) -> bool:
        return any("Final" in self.became.get(side["offerKey"], ()) for side in self.our_sides(pairing))

    def stands(self, pairing: Entry) -> bool:
        """Whether something can still come of a pairing for this world: it is final, or nobody has given it up."""
        over = {"Refused", "Withdrawn"}
        return self.is_final(pairing) or not any(over & self.became.get(s["offerKey"], set()) for s in self.our_sides(pairing))

    def our_sides(self, pairing: Entry) -> list[Entry]:
        return [side for side in sides_of(pairing) if side["homeKey"] in self.homes]


def when(given: Entry) -> When:
    return given["second"], given["sequence"]


def dealings(story: Story, world: World) -> Dealings:
    here = Dealings({home.key for home in story.those_in(world.name, "Home")})
    for i in story.those_in(world.name, "World"):
        here.restored = i.has("restoredSecond") is not None
        here.saved = {pairing["pairingKey"]: pairing for pairing in i.has("pairings") or ()}
        for settlement in i.has("settled") or ():
            here.became.setdefault(settlement["offerKey"], set()).add(settlement["became"])
        for offer in i.has("offers") or ():
            _hear(here, offer, BEFORE)
    for given in sorted(world.written(), key=when):
        payload = given["payload"]
        if payload.cls.name == "OfferArrives":
            _hear(here, payload["offer"], when(given))
        elif payload.cls.name == "ApprovalArrives":
            here.told.append((when(given), payload["approves"]))
        elif payload.cls.name == "Consent" and (one := story.cast.get(payload["pairsUp"])):
            home = home_of(story, one)
            ours = Offered(payload["offerKey"], one.key, home.key if home else "", payload["inVisit"], payload["pairedBy"], when(given))
            here.ours.setdefault(ours.key, ours)
    return here


def _hear(here: Dealings, offer: Entry, since: When) -> None:
    side = offer["brings"]
    told = Offered(offer["offerKey"], side["parentKey"], side["homeKey"], offer["inVisit"], offer["pairedBy"], since)
    (here.ours if told.home in here.homes else here.theirs).setdefault(told.key, told)


def prospects(story: Story, world: World) -> Iterator[Prospect]:
    """Every pairing that is final in a world, or that can become so by what gets there and is asked there."""
    here = dealings(story, world)
    approved = {pairing["pairingKey"]: since for since, pairing in reversed(here.told)}  # the first time each gets here
    for key, pairing in here.saved.items():
        if here.is_final(pairing):
            yield as_prospect(pairing, BEFORE, False)
        elif key in approved and not any("Withdrawn" in here.became.get(side["offerKey"], ()) for side in here.our_sides(pairing)):
            yield as_prospect(pairing, approved[key], False)
    for since, pairing in here.told:
        key, ours = pairing["pairingKey"], here.our_sides(pairing)
        if key in here.saved or approved[key] != since or not ours:
            continue
        became = {one for side in ours for one in here.became.get(side["offerKey"], ())}
        turned_down = any("Refused" in here.became.get(side["offerKey"], ()) for side in sides_of(pairing) if side not in ours)
        mine = [here.ours.get(side["offerKey"]) for side in ours]
        # An offer nobody here knows of was made by a copy that is gone, or by nobody.
        known = [one.since for one in mine if one] or ([BEFORE] if here.restored or became else [])
        if known and "Withdrawn" not in became and not turned_down and max(known) <= since:
            yield as_prospect(pairing, since, any(one and one.since > BEFORE for one in mine))
    for one in here.ours.values():
        for other in here.ours.values():
            if one.parent < other.parent and (one.visit, one.way) == (other.visit, other.way) and wants(story, world, one, other):
                key, homes = key_of(one.key, other.key), list(dict.fromkeys((one.home, other.home)))
                children = {f"{key}/child/{place}": home for place, home in enumerate(homes, 1)}
                yield Prospect(key, frozenset({one.parent, other.parent}), children, max(one.since, other.since), one.way, one.visit, True)


def wants(story: Story, world: World, one: Offered, other: Offered) -> bool:
    """Whether two of one world were each meant for the other."""
    asked = [given["payload"] for given in world.written() if given["payload"].cls.name == "Consent"]
    pairs = {(story.cast[wish["pairsUp"]].key, story.cast[wish["pairsWith"]].key) for wish in asked}
    return {(one.parent, other.parent), (other.parent, one.parent)} <= pairs


def as_prospect(pairing: Entry, since: When, shown: bool) -> Prospect:
    parents = frozenset(side["parentKey"] for side in sides_of(pairing))
    children = {child["childKey"]: child["forHome"] for child in pairing["children"]}
    return Prospect(pairing["pairingKey"], parents, children, since, pairing["pairedBy"], pairing["inVisit"], shown, pairing)


def pairings_in(story: Story, world: World) -> Iterator[Entry]:
    """Every pairing a world approved before the story or is told of in it, each once."""
    here = dealings(story, world)
    yield from {pairing["pairingKey"]: pairing for pairing in [*(p for _, p in here.told), *here.saved.values()]}.values()


def said_anywhere(story: Story) -> Iterator[Entry]:
    """Every pairing wherever in the story it is written, also in what gets lost on the way."""
    for world in story.worlds.values():
        for i in story.those_in(world.name, "World"):
            yield from i.has("pairings") or ()
        for given in [*world.written(), *(world.told.get("loses") or ())]:
            yield from (part for part in given.walk() if part.cls.name == "Pairing")


# ---- Where somebody is ----


def place_of(story: Story, where: Entry | None) -> str | None:
    """The place somebody or something is in, through whatever they are inside or held by, however deep. None when that leads nowhere."""
    seen: set[str] = set()
    while where is not None and where.cls.name != "InPlace":
        holder = where.get("insideThing") or where.get("heldBy")
        if holder in seen or holder not in story.cast:
            return None
        seen.add(holder)
        where = story.cast[holder].has("whereabouts")
    return where["inPlace"] if where else None


def home_of(story: Story, who: Individual) -> Individual | None:
    """The home somebody lives in as the story begins, or of whatever place this is."""
    place = who.name if who.entity == "Place" else place_of(story, who.has("whereabouts"))
    return story.cast.get(story.cast[place].has("home")) if place in story.cast else None


# ---- What is wrong with it as the story begins ----


def family_problems(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """What is wrong with what a world has agreed on with others, promised and taken in."""
    here, homes = dealings(story, world), {home.key: home for home in story.those_in(world.name, "Home")}
    own = next((i.has("worldKey") for i in story.those_in(world.name, "World")), None)
    for pairing in pairings_in(story, world):
        yield from pairing_problems(o, pairing)
        if not here.our_sides(pairing):
            yield f"{pairing.label} is between other homes, so it has no place in {world.name}"
        for side in here.our_sides(pairing):
            if own and side["worldKey"] != own:
                yield f"{side.label} says it is from {side['worldKey']}, but {world.name} is {own}"
    for i in story.those_in(world.name, "World"):
        for offer in i.has("offers") or ():
            if offer["offerKey"] != offer["brings"]["offerKey"]:
                yield f"{offer.label} is {offer['offerKey']}, but {offer['brings']['offerKey']} is what it brings"
            if offer["offerKey"] in here.became:
                yield f"{offer.label} is still open, but it is settled already"
            yield from set_problems(o, offer["brings"])
        spent = [side["offerKey"] for pairing in here.saved.values() for side in sides_of(pairing)]
        for twice in sorted({key for key in spent if spent.count(key) > 1}):
            yield f"{i.name}.pairings has {twice} in two pairings, but an offer goes into one"
        finals = [pairing["inVisit"] for pairing in here.saved.values() if here.is_final(pairing) and pairing["inVisit"]]
        for twice in sorted({visit for visit in finals if finals.count(visit) > 1}):
            yield f"{i.name} has two final pairings of {twice}, but a visit leads to one at most"
        for offer, became in here.became.items():
            if "Final" in became and offer not in spent:
                yield f"{i.name}.settled says {offer} is Final, but it is in no pairing that was approved here"
            if {"Final", "Withdrawn"} <= became:
                yield f"{i.name}.settled says {offer} is Final and Withdrawn, but nobody can give up what is final"
    for home in homes.values():
        yield from place_problems(story, here, home)
    for i in story.those_in(world.name, "Creature"):
        if i.since == -math.inf:
            yield from child_problems(story, here, homes, i)


def place_problems(story: Story, here: Dealings, home: Individual) -> Iterator[str]:
    """Whether a home keeps a place for each child that is to come or may still come, and for nobody else."""
    children = {child["childKey"]: (child, p) for p in here.saved.values() for child in p["children"] if child["forHome"] == home.key}
    came = {delivery["childKey"]: delivery for delivery in home.has("deliveries") or ()}
    for key, delivery in came.items():
        if key not in children or not here.is_final(children[key][1]):
            yield f"{delivery.label} says {key} has come, but no final pairing gives {home.name} that child"
        elif story.cast[delivery["child"]].key != key:
            yield f"{delivery.label} says {key} became {delivery['child']}, who has another key"
    # What one place is kept for: any of the offers this home made for one child
    wanted = [
        {offer.key} for offer in here.ours.values() if offer.home == home.key and offer.since == BEFORE and offer.key not in here.became
    ]
    for key, (_, pairing) in children.items():
        if key not in came and here.stands(pairing):
            wanted.append({side["offerKey"] for side in sides_of(pairing) if side["homeKey"] == home.key})
    kept = {reservation["offerKey"]: reservation for reservation in home.has("reservations") or ()}
    for offers in wanted:
        if len(offers & set(kept)) != 1:
            yield f"{home.name} keeps no place for the child of {listed(sorted(offers))}, which is still to come"
    for key, reservation in kept.items():
        if not any(key in offers for offers in wanted):
            yield f"{reservation.label} keeps a place for {key}, but no child is to come of that any more"


def child_problems(story: Story, here: Dealings, homes: Mapping[str, Individual], i: Individual) -> Iterator[str]:
    """Whether somebody who was born of a pairing that is known here is who was agreed on, and where they were to be."""
    for pairing in here.saved.values():
        child = next((child for child in pairing["children"] if child["childKey"] == i.key), None)
        if child is None:
            continue
        home = homes.get(child["forHome"])
        if home is None or i.key not in {delivery["childKey"] for delivery in home.has("deliveries") or ()}:
            yield f"{i.name} lives here, but {pairing['pairingKey']} gives that child to {child['forHome']}, and none here claimed it"
        for name in ("species", "geneticOrigin", "firstSet", "secondSet"):
            if (has := i.has(name)) is not None and _plain(has) != _plain(child[name]):
                yield f"{i.name}.{name} isn't what {pairing['pairingKey']} says of that child"


def _plain(value: Any) -> object:
    return said(value) if isinstance(value, Entry) else value


def told_twice(told: Iterable[tuple[object, Entry]], what: str) -> Iterator[str]:
    """Where one thing that all agree on is written in two ways, by the key it has everywhere."""
    first: dict[object, Entry] = {}
    for key, entry in told:
        if said(first.setdefault(key, entry)) != said(entry):
            named = key if isinstance(key, str) else " ".join(map(str, key))
            yield f"{entry.label} differs from {first[key].label}, but both are {what} {named}, and that is the same for everybody"
