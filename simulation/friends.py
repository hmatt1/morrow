"""What a world gets from a friend's (section 12, and app/Friends/LIFE.md): an egg that two homes have agreed on, and who its family is.

What the two homes tell each other until they agree isn't here. `Home` in app/Friends does that, and tools/tests/homes.py has the same as
a model. A world hears of it once it is settled, and then from our own home, with our own seal. So it can be lived again from its inputs.
"""

from __future__ import annotations

from typing import TYPE_CHECKING, Any

from .sealing import canonical, is_seal, said
from .world import WORLD, Handle, packed

if TYPE_CHECKING:
    from .rules import Rules

FOUNDER = "founder"
NOBODY = {"descent": None, "geneticOrigin": None, "disputed": None}


class Friends:
    """The part of Receiving that is about friends. Each input is known by the one field that only it has, like any other."""

    h: Handle
    t: Any
    rules: Rules
    second: int

    def lets_in(self, home: int) -> bool:
        raise NotImplementedError

    # ---- An egg ----

    def ApprovalArrives(self, p: dict[str, Any]) -> None:
        """Takes down what two homes agreed on, if our own seal shows that ours did. Otherwise nobody here can know, and nothing happens."""
        pairing, origin = p["approves"], self.h.singleton("Origin")
        pairings = self.h.singleton("Pairings")
        mine, known = our_side(pairing, origin["worldKey"]), pairings.get(pairing["pairingKey"])
        if mine is None:
            return
        if known is None:
            if not is_seal(p.get("returnsSeal"), pairing, origin["secret"]):
                return
            self.h.write("Pairings", WORLD, dict(sorted({**pairings, pairing["pairingKey"]: pairing}.items())))
        elif not same(known, pairing):
            return
        settled, final = self.h.singleton("Settled"), (mine["offerKey"], "Final")
        if final not in settled:
            one = {"offerKey": mine["offerKey"], "became": "Final", "second": self.second, "seal": p["seal"]}
            self.h.write("Settled", WORLD, dict(sorted({**settled, final: one}.items())))

    def ClaimEgg(self, p: dict[str, Any]) -> None:
        """The egg begins, once, in the home it is for. If that has no room nothing happens, and it can be asked for again at any time."""
        found = self.promised(p["claimsChild"])
        if found is None:
            return
        pairing, child, offer = found
        home = next((one for one in self.h.world.ids("Home") if self.t["Identity"][one] == child["forHome"]), None)
        if home is None or self.home_at(p["location"]) != home:
            return
        reserved = self.t["Reservations"][home]
        if offer in reserved:
            self.h.write("Reservations", home, {key: one for key, one in reserved.items() if key != offer})
        creature = self.h.world.bring("Creature")
        self.h.write("CreatureKind", creature, child["species"])
        self.h.write("Whereabouts", creature, dict(p["location"]))
        self.h.write("Beginning", creature, self.began(child["species"]))
        self.h.write("Identity", creature, child["childKey"])
        self.h.write("Pethood", creature, True)
        if offer not in reserved and not self.lets_in(home):
            self.h.world.forget(creature)
            return
        sides = (pairing["firstSide"], pairing["secondSide"])
        parents = [side["parentKey"] for side in sides]
        who = self.get_to_know([told for side in sides for told in side.get("lineages") or ()], parents)
        descent = {"firstParent": who[parents[0]], "secondParent": who[parents[1]]}
        self.h.write("Lineage", creature, {"descent": descent, "geneticOrigin": child["geneticOrigin"], "disputed": None})
        delivery = {"childKey": child["childKey"], "child": creature, "claimedSecond": self.second}
        self.h.write("Deliveries", home, dict(sorted({**self.t["Deliveries"][home], child["childKey"]: delivery}.items())))

    def promised(self, key: str) -> tuple[dict[str, Any], dict[str, Any], str] | None:
        """The pairing and the child of that key, if it is ours to claim: both homes have agreed, it is for ours, nobody has given it up and
        it hasn't come yet. And under which offer of ours."""
        world, settled = self.h.singleton("Origin")["worldKey"], self.h.singleton("Settled")
        if any(key in self.t["Deliveries"][home] for home in self.h.world.ids("Home")):
            return None
        for pairing in self.h.singleton("Pairings").values():
            mine = our_side(pairing, world)
            if mine is None or (mine["offerKey"], "Final") not in settled or (mine["offerKey"], "Withdrawn") in settled:
                continue
            for child in pairing["children"]:
                if child["childKey"] == key and child["forHome"] == mine["homeKey"]:
                    return pairing, child, mine["offerKey"]
        return None

    def home_at(self, location: dict[str, int]) -> int | None:
        """Of which home a place is that somebody is to be put in, if there is any such place."""
        ((how, where),) = [(how, where) for how, where in location.items() if where is not None]
        if how == "inPlace":
            return self.t["PartOfHome"].get(where) if self.h.world.classes.get(where) == "Place" else None
        sorts = ("Thing",) if how == "insideThing" else ("Creature", "Caretaker")
        place = self.h.place_of(where) if any(where in self.h.world.alive(sort) for sort in sorts) else None
        return None if place is None else self.t["PartOfHome"][place]

    # ---- Who somebody's family is ----

    def get_to_know(self, told: list[dict[str, Any]], besides: list[str]) -> dict[str, int]:
        """Takes in where some come from, and says who has which key. Whoever nobody here has gets an Outsider: all who are told of, and
        their parents as well, of whom nothing may be known but that. They come letter by letter, by their keys."""
        who = {self.t["Identity"][one]: one for name in ("Outsider", "Creature") for one in self.h.world.ids(name)}
        named = {one[name] for one in told for name in ("key", "firstParentKey", "secondParentKey") if one.get(name)}
        for key in sorted({*named, *besides} - set(who)):
            who[key] = self.h.world.bring("Outsider")
            self.h.write("Identity", who[key], key)
        for one in sorted(told, key=lambda one: one["key"]):
            self.learn(who[one["key"]], one, who)
        return who

    def learn(self, eid: int, told: dict[str, Any], who: dict[str, int]) -> None:
        """What was learned first stays, and what was missing is filled in. Whoever is told of in two ways is disputed, for good."""
        known = {**NOBODY, **self.t["Lineage"][eid]}
        new = known["descent"]
        heard: dict[str, Any] | None = None
        if told.get("firstParentKey"):
            heard = {"firstParent": who[told["firstParentKey"]], "secondParent": who[told["secondParentKey"]]}
        elif told.get("foundedIn"):
            heard = {"foundedIn": told["foundedIn"]}
        # A founder is the first of its kind: its own key is its origin, and nobody needs to say so.
        origin = told.get("geneticOrigin") or (told["key"] if told.get("foundedIn") else None)
        differs = bool(new and heard and family(new) != family(heard))
        differs = differs or bool(known["geneticOrigin"] and origin and known["geneticOrigin"] != origin)
        after = {
            **known,
            "descent": new or heard,
            "geneticOrigin": known["geneticOrigin"] or origin,
            "disputed": True if differs or told.get("disputed") else known["disputed"],
        }
        if after != known:
            self.h.write("Lineage", eid, after)


def family(descent: dict[str, Any]) -> Any:
    """The two parents, in either order. Of a founder only that it is one: in which world it began says nothing of whom it descends from."""
    return {descent["firstParent"], descent["secondParent"]} if "firstParent" in descent else FOUNDER


def our_side(pairing: dict[str, Any], world: str) -> dict[str, Any] | None:
    """The side of a world, if exactly one of the two is that."""
    ours = [side for side in (pairing["firstSide"], pairing["secondSide"]) if side["worldKey"] == world]
    return ours[0] if len(ours) == 1 else None


def same(one: dict[str, Any], other: dict[str, Any]) -> bool:
    """Letter for letter."""
    return canonical(said(packed(one))) == canonical(said(packed(other)))


def inherited(pairings: dict[str, dict[str, Any]], key: str) -> dict[str, Any] | None:
    """What a child was given as its two homes agreed: both sets as they are. Only what was left out because it says nothing is written out,
    as it is in a founder."""
    child = next((one for pairing in pairings.values() for one in pairing["children"] if one["childKey"] == key), None)
    if child is None:
        return None

    def whole(given: dict[str, Any]) -> dict[str, Any]:
        blocks = []
        for block in given["blocks"]:
            sprouts = [{"mirrored": False, "rolled": 0.0, **sprout} for sprout in block.get("sprouts") or ()]
            blocks.append({**block, "alleles": list(block.get("alleles") or ()), "sprouts": sprouts})
        return {**given, "blocks": blocks}

    return {name: whole(child[name]) for name in ("firstSet", "secondSet")}
