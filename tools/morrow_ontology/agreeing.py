"""What homes have agreed on in a story, and what can still come of what they said.

It follows the table in docs/SIMULATION.md, section 12, only as far as to say what is possible and from when on. Whether a pet likes another
well enough is for the simulation to show.
"""

from __future__ import annotations

import math
from collections.abc import Iterable, Iterator, Mapping
from dataclasses import dataclass, field, replace
from typing import TYPE_CHECKING, Any

from .kinship import key_of, listed, pairing_problems, said, set_problems, sides_of
from .model import Entry, Ontology

if TYPE_CHECKING:
    from .stories import Individual, Story, World

# A second, and the place among the inputs of that second. Whatever a story starts with has been there before all of them.
type When = tuple[float, float]
BEFORE: When = (-math.inf, 0)
NEVER: When = (math.inf, 0)

# What can be noted of an offer that says why its place is free. It is never kept again after that.
FREED = {"Refused", "Withdrawn", "Ended"}


@dataclass(frozen=True)
class Offered:
    """One offer as one world knows it: whose it is, since when it is here, and until when something can still be approved with it."""

    key: str
    parent: str
    home: str
    visit: str | None
    way: str
    since: When
    until: When = NEVER
    made: int = 0  # how long after the visit began, as its home says. Of two that wait the later one counts

    def is_open(self, at: When) -> bool:
        return self.since <= at < self.until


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
    given_up: bool = False  # whether the player gave up the child of this world, so that nobody can claim it


@dataclass
class Dealings:
    """All that one world knows of offers and pairings, from what it starts with and from what gets there, in the order in which it does."""

    homes: set[str]
    ours: dict[str, Offered] = field(default_factory=dict)
    theirs: dict[str, Offered] = field(default_factory=dict)
    saved: dict[str, Entry] = field(default_factory=dict)  # pairings that were approved here, by key
    told: list[tuple[When, Entry, bool]] = field(
        default_factory=list
    )  # approvals that get here, and whether they bring this home's own seal back
    became: dict[str, set[str]] = field(default_factory=dict)  # by offer, before the story
    ends: dict[str, list[tuple[When, str]]] = field(default_factory=dict)  # by offer or visit: when something of the story ends it, and how

    def is_final(self, pairing: Entry) -> bool:
        return any("Final" in self.of(side) for side in self.our_sides(pairing))

    def is_given_up(self, pairing: Entry) -> bool:
        return any("Withdrawn" in self.of(side) for side in self.our_sides(pairing))

    def is_freed(self, pairing: Entry) -> bool:
        """Whether the place for its child was given back."""
        return any(FREED & self.of(side) for side in self.our_sides(pairing))

    def of(self, side: Entry) -> set[str]:
        return self.became.get(side["offerKey"], set())

    def our_sides(self, pairing: Entry) -> list[Entry]:
        return [side for side in sides_of(pairing) if side["homeKey"] in self.homes]

    def first(self, of: str | None, *how: str, after: When = BEFORE) -> When:
        """When something of the story first ends an offer or a visit in one of these ways, after some moment."""
        return min((at for at, one in self.ends.get(of or "", ()) if one in how and at > after), default=NEVER)


def when(given: Entry) -> When:
    return given["second"], given["sequence"]


def dealings(story: Story, world: World) -> Dealings:
    here = Dealings({home.key for home in story.those_in(world.name, "Home")})
    for i in story.those_in(world.name, "World"):
        here.saved = {pairing["pairingKey"]: pairing for pairing in i.has("pairings") or ()}
        for settlement in i.has("settled") or ():
            here.became.setdefault(settlement["offerKey"], set()).add(settlement["became"])
        for offer in i.has("offers") or ():
            _hear(here, offer, BEFORE)
    for given in sorted(world.written(), key=when):
        payload, at = given["payload"], when(given)
        if payload.cls.name == "OfferArrives":
            _hear(here, payload["offer"], at)
        elif payload.cls.name == "ApprovalArrives":
            here.told.append((at, payload["approves"], payload.get("returnsSeal") is not None))
        elif payload.cls.name == "Consent" and (one := story.cast.get(payload["pairsUp"])):
            home = home_of(story, one)
            ours = Offered(payload["offerKey"], one.key, home.key if home else "", payload["inVisit"], payload["pairedBy"], at)
            here.ours.setdefault(ours.key, ours)
        for name in ("withdraws", "refuses", "endsVisit"):
            if payload.get(name):
                here.ends.setdefault(payload[name], []).append((at, name))
    for known in (here.ours, here.theirs):
        for key, one in known.items():
            ends = here.first(one.visit, "endsVisit", after=one.since)
            known[key] = replace(one, until=min(ends, here.first(key, "withdraws", "refuses", after=one.since)))
    return here


def _hear(here: Dealings, offer: Entry, since: When) -> None:
    side = offer["brings"]
    told = Offered(
        offer["offerKey"], side["parentKey"], side["homeKey"], offer["inVisit"], offer["pairedBy"], since, made=offer.get("secondsIn") or 0
    )
    (here.ours if told.home in here.homes else here.theirs).setdefault(told.key, told)


def prospects(story: Story, world: World) -> Iterator[Prospect]:
    """Every pairing that is final in a world, or that can become so by what gets there and is asked there."""
    here = dealings(story, world)
    for pairing in {**{p["pairingKey"]: p for _, p, _ in here.told}, **here.saved}.values():
        if here.is_final(pairing):
            yield as_prospect(pairing, BEFORE, False, here.is_given_up(pairing))
        elif (since := final_from(here, pairing)) != NEVER:
            mine = [here.ours.get(side["offerKey"]) for side in here.our_sides(pairing)]
            shown = pairing["pairingKey"] not in here.saved and any(one and one.since > BEFORE for one in mine)
            yield as_prospect(pairing, since, shown, was_given_up(here, pairing, since))
    for one in here.ours.values():
        for other in here.ours.values():
            if one.parent < other.parent and (one.visit, one.way) == (other.visit, other.way) and wants(story, world, one, other):
                if (since := max(one.since, other.since)) >= min(one.until, other.until):
                    continue
                key, homes = key_of(one.key, other.key), list(dict.fromkeys((one.home, other.home)))
                children = {f"{key}/child/{place}": home for place, home in enumerate(homes, 1)}
                yield Prospect(key, frozenset({one.parent, other.parent}), children, since, one.way, one.visit, True)


def taken_by(here: Dealings, ours: Offered) -> tuple[When, str]:
    """The one offer of theirs that this one meets while it is open, and when. Approved or not, it is over with that, so no other can have
    it. Of those that wait already the last counts, and after that the first that comes, by itself or in their yes."""
    came = [
        (one.since, one.made, one.key) for one in here.theirs.values() if one.visit == ours.visit and one.until > max(one.since, ours.since)
    ]
    for at, pairing, _ in here.told:
        sides = sides_of(pairing)
        if at > ours.since and ours.key in [side["offerKey"] for side in sides]:
            came += [(at, 0, side["offerKey"]) for side in sides if side["offerKey"] != ours.key]
    if waiting := [one for one in came if one[0] <= ours.since]:
        return ours.since, max(waiting, key=lambda one: (one[1], one[0]))[2]
    at, _, key = min(came, default=(NEVER, 0, ""))
    return (at, key) if at < ours.until else (NEVER, "")


def approved_from(here: Dealings, pairing: Entry) -> When:
    """From when on a world can have approved a pairing by itself: its own offer was open as it met the other, and had met none before."""
    if pairing["pairingKey"] in here.saved:
        return BEFORE
    mine = here.our_sides(pairing)
    if len(mine) != 1 or (ours := here.ours.get(mine[0]["offerKey"])) is None:
        return NEVER
    at, met = taken_by(here, ours)
    return at if met in [side["offerKey"] for side in sides_of(pairing)] else NEVER


def final_from(here: Dealings, pairing: Entry) -> When:
    """The first yes of the other home that counts: to what was approved here by then, or one that brings this home's own seal back."""
    key, approved = pairing["pairingKey"], approved_from(here, pairing)
    if not here.our_sides(pairing):
        return NEVER
    return next((at for at, told, is_sealed in here.told if told["pairingKey"] == key and (is_sealed or approved <= at)), NEVER)


def was_given_up(here: Dealings, pairing: Entry, final: When) -> bool:
    """Whether its player gave up what a world had approved, before or during the story. What is final nobody can give up any more, and what
    was refused by then was nothing to give up."""
    approved = approved_from(here, pairing)
    for side in here.our_sides(pairing):
        asked = here.first(side["offerKey"], "withdraws", after=approved)
        if asked < min(final, here.first(side["offerKey"], "refuses", after=approved)) and "Refused" not in here.of(side):
            return True
    return here.is_given_up(pairing)


def wants(story: Story, world: World, one: Offered, other: Offered) -> bool:
    """Whether two of one world were each meant for the other."""
    asked = [given["payload"] for given in world.written() if given["payload"].cls.name == "Consent"]
    pairs = {(story.cast[wish["pairsUp"]].key, story.cast[wish["pairsWith"]].key) for wish in asked}
    return {(one.parent, other.parent), (other.parent, one.parent)} <= pairs


def as_prospect(pairing: Entry, since: When, shown: bool, given_up: bool) -> Prospect:
    parents = frozenset(side["parentKey"] for side in sides_of(pairing))
    children = {child["childKey"]: child["forHome"] for child in pairing["children"]}
    return Prospect(pairing["pairingKey"], parents, children, since, pairing["pairedBy"], pairing["inVisit"], shown, pairing, given_up)


def pairings_in(story: Story, world: World) -> Iterator[Entry]:
    """Every pairing a world approved before the story or is told of in it, each once."""
    here = dealings(story, world)
    yield from {pairing["pairingKey"]: pairing for pairing in [*(p for _, p, _ in here.told), *here.saved.values()]}.values()


def said_anywhere(story: Story, what: str = "Pairing") -> Iterator[Entry]:
    """Every pairing, or every Contribution to one, wherever in the story it is written, also in what gets lost on the way."""
    for world in story.worlds.values():
        for i in story.those_in(world.name, "World"):
            for whole in (*(i.has("pairings") or ()), *(i.has("offers") or ())):
                yield from (part for part in whole.walk() if part.cls.name == what)
        for given in [*world.written(), *(world.told.get("loses") or ())]:
            yield from (part for part in given.walk() if part.cls.name == what)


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
            parent = next((i for i in story.those_in(world.name, "Creature") if i.key == side["parentKey"]), None)
            for name in ("species", "firstSet", "secondSet") if parent else ():
                if (has := parent.has(name)) is not None and _plain(has) != _plain(side[name]):
                    yield f"{side.label}.{name} isn't what {parent.name} carries, so {world.name} never offered that"
    for i in story.those_in(world.name, "World"):
        over = {visit["visitKey"] for visit in i.has("visits") or () if visit["endedSecond"] is not None}
        for offer in i.has("offers") or ():
            if offer["inVisit"] in over:
                yield f"{offer.label} is still open, but {offer['inVisit']} is over, and an offer lasts only as long as its visit"
            if offer["offerKey"] != offer["brings"]["offerKey"]:
                yield f"{offer.label} is {offer['offerKey']}, but {offer['brings']['offerKey']} is what it brings"
            if offer["offerKey"] in here.became:
                yield f"{offer.label} is still open, but it is settled already"
            yield from set_problems(o, offer["brings"])
        spent = [side["offerKey"] for pairing in here.saved.values() for side in sides_of(pairing)]
        for twice in sorted({key for key in spent if spent.count(key) > 1}):
            yield f"{i.name}.pairings has {twice} in two pairings, but an offer goes into one"
        met = [pairing["inVisit"] for pairing in here.saved.values() if pairing["inVisit"]]
        for twice in sorted({visit for visit in met if met.count(visit) > 1}):
            yield f"{i.name} has two pairings of {twice}, but a visit leads to one at most"
        for settlement in i.has("settled") or ():
            if (settlement["became"] == "Final") != (settlement.get("seal") is not None):
                yield f"{settlement.label} is {settlement['became']}. Only what is Final has the other home's seal, and it always does"
        for offer, became in here.became.items():
            if "Final" in became and offer not in spent:
                yield f"{i.name}.settled says {offer} is Final, but it is in no pairing that was approved here"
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
        elif here.is_given_up(children[key][1]):
            yield f"{delivery.label} says {key} has come, but {home.name} had given that child up"
        elif story.cast[delivery["child"]].key != key:
            yield f"{delivery.label} says {key} became {delivery['child']}, who has another key"
    # What one place is kept for: any of the offers this home made for one child
    wanted = [
        {offer.key} for offer in here.ours.values() if offer.home == home.key and offer.since == BEFORE and offer.key not in here.became
    ]
    waiting = []  # children who are sure to come. Their place can have been given back before that was known, and then they wait for room
    for key, (_, pairing) in children.items():
        if key not in came and not here.is_freed(pairing):
            offers = {side["offerKey"] for side in sides_of(pairing) if side["homeKey"] == home.key}
            (waiting if here.is_final(pairing) else wanted).append(offers)
    kept = {reservation["offerKey"]: reservation for reservation in home.has("reservations") or ()}
    for offers in wanted:
        if len(offers & set(kept)) != 1:
            yield f"{home.name} keeps no place for the child of {listed(sorted(offers))}, which may still come"
    for key, reservation in kept.items():
        if not any(key in offers for offers in [*wanted, *waiting]):
            yield f"{reservation.label} keeps a place for {key}, but no child is to come of that any more, or its place was given back"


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
