"""A world: entities, which are numbers, and their components, which are data. And how it is saved.

`world.t["StateLevels"][7]` is a component of entity 7. What it looks like follows from the schema and from nothing else:

- A component with one property is the value of that property. One with several is a dictionary of them.
- A table (`keyedBy`) is a dictionary by the names of definitions.
- A list whose records are told apart by something (`identifiedBy`) is a dictionary by that: by the one field, or by all of them together.
- A list that is made anew each step is a list.
- A record is a dictionary with the fields of its class. A field that is missing is left out or None, and both mean the same.

The world itself is entity 0. Every id and every serial comes from one counter, so no two things of any sort ever share one.

Whoever changes a component that others can see puts a new value there and never changes the old one in place. So what was so at the start
of a step is kept by keeping the old values.
"""

from __future__ import annotations

import json
from collections.abc import Iterable
from typing import Any

from .book import Book
from .numbers import drawn

WORLD = 0

# Lists of a name and a number inside records, which are dictionaries while a world runs.
AS_TABLES = {
    "measures": ("channel", "level"),
    "evidence": ("direction", "gathered"),
    "inheritedLevels": ("quality", "level"),
    "seenLevels": ("quantity", "level"),
}
# Lists inside records that have no order of their own, by what tells their entries apart. They are saved in that order, and plain names
# letter by letter. What is sealed is in that order, too (section 12).
IN_ANY_ORDER = {
    "did": ("influence", "feltBy"),
    "standings": ("rank",),
    "visitHours": ("hour",),
    "alleles": ("address",),
    "sprouts": ("address",),
    "blocks": ("block",),
    "events": ("eventNumber",),
    "howTheyDid": ("whichSide",),
    "thingsBrought": ("bringsAlong.thingNumber",),
    "lineages": ("key",),
    "showsPortraits": ("occasion", "stage"),
    "signsSeen": (),
    "partsSeen": ("block", "address", "onSide"),
    "committedDirections": ("block", "address", "onSide"),
    "committedJoins": ("block", "address", "onSide", "joinedBlock", "joinedAddress", "joinedSide"),
    "unknowns": ("unknownIn", "unknownName", "content"),
}
NOTHING: dict[Any, Any] = {}


class Known(dict):
    """What somebody has come to expect, by what tells one impression from another. `about` counts them by cue and dimension, so that it is
    quick to see that nothing is known of something."""

    def __init__(self, records: dict[Any, Any] = NOTHING) -> None:
        super().__init__(records)
        self.about: dict[tuple[Any, str], int] = {}
        for key in records:
            self.about[key[:2]] = self.about.get(key[:2], 0) + 1

    def __setitem__(self, key: Any, record: Any) -> None:
        if key not in self:
            self.about[key[:2]] = self.about.get(key[:2], 0) + 1
        super().__setitem__(key, record)

    def __delitem__(self, key: Any) -> None:
        super().__delitem__(key)
        self.about[key[:2]] -= 1
        if not self.about[key[:2]]:
            del self.about[key[:2]]


# What a head count goes by. When one of these is written, heads are counted again.
COUNTED_BY = frozenset({"Whereabouts", "Hatching", "Death", "Gone", "PartOfHome", "Reservations", "Crowd", "ThingKind"})


class World:
    def __init__(self, book: Book) -> None:
        self.book = book
        self.t: dict[str, dict[int, Any]] = {name: {} for name in book.components}
        self.classes: dict[int, str] = {WORLD: "World"}
        self.aside = [name for name, c in book.components.items() if c["setsAside"]]
        self._ids: dict[str, list[int]] = {}
        self._alive: dict[str, list[int]] = {}
        self._places: dict[int, int | None] = {}
        self.left: set[int] = set()  # who and what was set aside since exposures were last worked out
        self.counted: dict[Any, float | None] = {}
        self.bodies: dict[Any, tuple[Any, Any, float]] = {}  # what was gathered from a body, for as long as it stays the same one
        self.notes: dict[str, Any] = {}  # whatever else a system needn't work out twice. None of it is ever saved
        self.empty(WORLD)

    # ---- Who is there ----

    def empty(self, eid: int) -> None:
        """Gives an entity every component of its class, with nothing in it yet."""
        for name, c in self.book.components.items():
            if self.classes[eid] in c["ownedBy"]:
                self.t[name][eid] = self.nothing_in(name)

    def nothing_in(self, component: str) -> Any:
        fields = self.book.components[component]["fields"]
        empty = {
            name: None if not (f["many"] or f["keyedBy"]) else [] if f["bound"] and f["bound"]["how"] == "replacedEachStep" else {}
            for name, f in fields.items()
        }
        return Known() if component == "Impressions" else next(iter(empty.values())) if len(empty) == 1 else empty

    def serial(self) -> int:
        clock = self.t["Clock"][WORLD]
        given = clock["nextSerial"]
        self.t["Clock"][WORLD] = {**clock, "nextSerial": given + 1}
        return given

    def bring(self, class_name: str) -> int:
        """A new entity, with nothing said of it yet."""
        eid = self.serial()
        self.classes[eid] = class_name
        self.empty(eid)
        self._ids.clear()
        self._alive.clear()
        self.counted.clear()
        self.notes.pop("there", None)
        return eid

    def forget(self, eid: int) -> None:
        """Takes back somebody who was never there: whoever is turned away in the second in which they came. Their id isn't given again."""
        del self.classes[eid]
        for table in self.t.values():
            table.pop(eid, None)
        self._ids.clear()
        self._alive.clear()
        self._places.clear()
        self.counted.clear()
        self.left.discard(eid)
        self.notes.pop("there", None)

    def ids(self, class_name: str) -> list[int]:
        """All entities of a class in the order of their ids, whatever has become of them."""
        if class_name not in self._ids:
            self._ids[class_name] = sorted(eid for eid, name in self.classes.items() if name == class_name)
        return self._ids[class_name]

    def alive(self, class_name: str) -> list[int]:
        """Those that nothing sets aside: no dead creature, and nothing that is gone."""
        if class_name not in self._alive:
            aside = [self.t[name] for name in self.aside if class_name in self.book.components[name]["ownedBy"]]
            self._alive[class_name] = [eid for eid in self.ids(class_name) if all(table[eid] is None for table in aside)]
        return self._alive[class_name]

    def changed(self, component: str, eid: int) -> None:
        """Forgets what was worked out from a component that has just been written."""
        if component not in COUNTED_BY:
            return
        self.counted.clear()
        self.notes.pop("there", None)
        if component == "Whereabouts":
            self._places.clear()
        elif component in self.aside:
            self._alive.clear()
            self.left.add(eid)

    # ---- Where ----

    def place_of(self, eid: int) -> int | None:
        """The place somebody or something is in, also inside a thing or held by somebody. Only what is gone is nowhere."""
        if eid not in self._places:
            at = self.t["Whereabouts"][eid]
            self._places[eid] = None if at is None else at.get("inPlace") or self.place_of(at.get("insideThing") or at["heldBy"])
        return self._places[eid]

    # ---- Saving ----

    def save(self) -> dict[str, Any]:
        """All of it, in one form only: the same world always gives the same, however it was stored."""
        components = {
            name: {str(eid): self._saved(name, value) for eid, value in sorted(table.items())} for name, table in sorted(self.t.items())
        }
        return {"entities": {str(eid): name for eid, name in sorted(self.classes.items())}, "components": components}

    def text(self) -> str:
        return json.dumps(self.save(), sort_keys=True, allow_nan=False)

    def _saved(self, component: str, value: Any) -> dict[str, Any]:
        fields = self.book.components[component]["fields"]
        whole = value if len(fields) > 1 else {next(iter(fields)): value}
        out = {}
        for name, f in fields.items():
            held = whole.get(name)
            if held is None:
                continue
            if f["identifiedBy"] and f["many"]:
                records = held.values() if isinstance(held, dict) else held
                held = sorted((packed(r) for r in records), key=lambda r, by=f["identifiedBy"]: [rank(r.get(k)) for k in by])
            elif f["kind"] == "nested":
                held = [packed(r) for r in held] if f["many"] else packed(held)
            out[name] = held
        return out

    @classmethod
    def load(cls, book: Book, saved: dict[str, Any]) -> World:
        """A world as it was saved. In which order anything stands in the save makes no difference."""
        world = cls(book)
        world.classes = {int(eid): name for eid, name in saved["entities"].items()}
        for name, table in saved["components"].items():
            fields = book.components[name]["fields"]
            for eid, parts in sorted(table.items(), key=lambda item: int(item[0])):
                value = {prop: world._loaded(f, parts.get(prop)) for prop, f in fields.items()}
                if name == "Experiences":  # one experience can be in several of the lists, and is one
                    same = {r["serial"]: r for records in value.values() for r in records.values()}
                    value = {prop: {key: same[r["serial"]] for key, r in records.items()} for prop, records in value.items()}
                world.t[name][int(eid)] = value if len(fields) > 1 else next(iter(value.values()))
        return world

    def _loaded(self, f: dict[str, Any], held: Any) -> Any:
        if f["keyedBy"]:
            return dict(sorted((held or {}).items()))
        if not f["many"]:
            return unpacked(held) if f["kind"] == "nested" and held is not None else held
        records = [unpacked(r) for r in held or ()]
        by = f["identifiedBy"]
        if f["bound"]["how"] == "replacedEachStep":
            return sorted(records, key=lambda r: [rank(r.get(k)) for k in by])
        found = sorted(((identity(r, by), r) for r in records), key=lambda item: rank(item[0]))
        if f["bound"]["how"] == "keepsHours":  # these stand in the order they ended, or else began
            found.sort(key=lambda item: item[1]["second"] if "second" in item[1] else item[1]["startSecond"])
        return Known(dict(found)) if "asPartner" in by else dict(found)


def as_declared(book: Book, f: dict[str, Any], value: Any) -> Any:
    """A value as the schema has it: where that says double, 0 is 0.0. Somebody who writes a story needn't think of that."""
    if isinstance(value, list):
        return [as_declared(book, f, one) for one in value]
    if f["keyedBy"]:
        return {name: float(one) if f["range"] == "double" else one for name, one in value.items()}
    if f["kind"] == "nested" and isinstance(value, dict):
        classes = [book.classes[name] for name in book.data["kindsOf"].get(f["range"], [f["range"]]) if name in book.classes]
        fields = {name: field for c in classes for name, field in c["fields"].items()}
        return {name: as_declared(book, fields[name], one) if name in fields else one for name, one in value.items()}
    return float(value) if f["range"] == "double" and isinstance(value, int) else value


def identity(record: dict[str, Any], by: list[str]) -> Any:
    return record.get(by[0]) if len(by) == 1 else tuple(record.get(k) for k in by)


def rank(value: Any) -> Any:
    """What puts keys of any sort in one order: nothing first, then numbers, then names."""
    if isinstance(value, tuple):
        return [rank(item) for item in value]
    return (0, 0, "") if value is None else (2, 0, value) if isinstance(value, str) else (1, value, "")


def inside(record: Any, path: str) -> Any:
    """A field of a record, or after a dot one of the record in that field."""
    for name in path.split("."):
        record = (record or NOTHING).get(name)
    return record


def packed(record: dict[str, Any]) -> dict[str, Any]:
    """A record as it is saved: nothing that is missing, and lists of records where the schema has lists."""
    out: dict[str, Any] = {}
    for name, value in record.items():
        if value is None:
            continue
        if name == "startsAt":  # goes with the inherited level it is of
            continue
        if name in AS_TABLES:
            key, number = AS_TABLES[name]
            out[name] = [{key: k, number: v} for k, v in sorted(value.items())]
            for one in out[name] if name == "inheritedLevels" else ():
                if one[key] in (record.get("startsAt") or NOTHING):
                    one["startingLevel"] = record["startsAt"][one[key]]
        elif isinstance(value, dict):
            out[name] = packed(value)
        elif isinstance(value, (list, tuple)):
            out[name] = [packed(item) if isinstance(item, dict) else item for item in value]
            if name in IN_ANY_ORDER:
                out[name].sort(key=lambda item, by=IN_ANY_ORDER[name]: [rank(inside(item, k)) for k in by] if by else rank(item))
        else:
            out[name] = value
    return out


def unpacked(record: dict[str, Any]) -> dict[str, Any]:
    out: dict[str, Any] = {}
    for name, value in record.items():
        if name in AS_TABLES:
            key, number = AS_TABLES[name]
            out[name] = {item[key]: item[number] for item in sorted(value, key=lambda item, key=key: item[key])}
            if name == "inheritedLevels":
                out["startsAt"] = {item[key]: item["startingLevel"] for item in value if "startingLevel" in item}
        elif isinstance(value, dict):
            out[name] = unpacked(value)
        elif isinstance(value, list):
            out[name] = [unpacked(item) if isinstance(item, dict) else item for item in value]
        else:
            out[name] = value
    return out


# ---- What a system is handed ----


class Undeclared(Exception):
    """A system asked for something the ontology doesn't say it reads, sees or writes, or changed something it may not."""


# What a system can't do without and isn't handed by the ontology. Each is a gap in ontology/data and in FINDINGS:contracts. In debug mode
# everything that is neither declared nor here raises.
GAPS: dict[str, dict[str, tuple[str, ...]]] = {}


class Handle:
    """All that one system can touch. It is handed the components that the ontology says it reads, sees and writes, and nothing else.

    `t` has each component as the system is meant to read it: as it is, or as it was at the start of the step if the system says so in
    readsAtStart. `now` has those that it reads both ways as they are by now. In debug mode both refuse what wasn't declared.

    What a system that runs for one entity at a time writes is stored once it has run for all of them, so nobody ever sees half of it.
    """

    def __init__(self, world: World, system: dict[str, Any], start: dict[str, dict[int, Any]], second: int, debug: bool) -> None:
        self.world, self.system, self.second, self.debug = world, system, second, debug
        self.me = WORLD
        self.alone = "World" in system["runsFor"]
        self.buffer: dict[tuple[str, int], Any] = {}
        self.at_start = tuple(system["readsAtStart"])
        gaps = GAPS.get(system["@name"], {})
        self.own = {*system["reads"], *system["writes"], *gaps.get("reads", ()), *gaps.get("writes", ())}
        self.others = {*system["sees"], *gaps.get("sees", ())}
        self.writable = {*system["writes"], *gaps.get("writes", ())}
        self.now: Any = world.t
        self.at(second, start)
        if debug:
            self.now = Guard(self, world.t, True)

    def at(self, second: int, start: dict[str, dict[int, Any]]) -> None:
        """Gets it ready for another moment."""
        self.second, self.me = second, WORLD
        # No table of a world is ever put in the place of another, only what is in them.
        tables = {**self.world.t, **{name: start[name] for name in self.at_start if name in start}} if self.at_start else self.world.t
        self.t: Any = Guard(self, tables, False) if self.debug else tables

    def may_read(self, component: str, eid: int, as_now: bool) -> bool:
        declared = self.own if as_now else self.own.union(self.at_start)
        if self.alone or eid == self.me:
            return component in declared
        return component in self.others or (eid == WORLD and component in declared)

    def write(self, component: str, eid: int, value: Any) -> None:
        if self.debug:
            if component not in self.writable or not (self.alone or eid == self.me):
                raise Undeclared(f"{self.system['@name']} may not write {component} of {eid}")
            if self.world.book.components[component]["writeOnce"]:
                check_written_once(component, self.world.t[component].get(eid), value)
        if self.alone:
            self.world.t[component][eid] = value
            self.world.changed(component, eid)
        else:
            self.buffer[component, eid] = value

    def put(self, component: str, key: Any, record: Any) -> None:
        """Adds a record to one of the world's own lists, in place."""
        if self.debug and (component not in self.writable or not self.alone):
            raise Undeclared(f"{self.system['@name']} may not write {component}")
        self.world.t[component][WORLD][key] = record

    def chance(self, entity: int, purpose: str, *about: object) -> float:
        """A draw for one thing and nothing else (section 6, Chance)."""
        if not self.system["usesChance"]:
            raise Undeclared(f"{self.system['@name']} isn't handed chance")
        return drawn(self.world.t["Origin"][WORLD]["seed"], self.system["@name"], self.second, entity, purpose, *about)

    def finish(self) -> None:
        for (component, eid), value in self.buffer.items():
            self.world.t[component][eid] = value
            self.world.changed(component, eid)
        self.buffer.clear()

    def singleton(self, component: str) -> Any:
        """A component of the world itself."""
        return self.t[component][WORLD]

    def place_of(self, eid: int) -> int | None:
        if not self.debug:
            return self.world.place_of(eid)
        at = self.t["Whereabouts"][eid]
        return None if at is None else at.get("inPlace") or self.place_of(at.get("insideThing") or at["heldBy"])

    def serial(self) -> int:
        return self.world.serial()


def check_written_once(component: str, before: Any, after: Any) -> None:
    """What is written once can gain something and never change."""
    for name, was in before.items() if isinstance(before, dict) else [("", before)]:
        if was is None:
            continue
        now = after.get(name) if isinstance(before, dict) else after
        if isinstance(was, dict) and isinstance(now, dict):
            check_written_once(component, was, now)
        elif now != was:
            raise Undeclared(f"{component} is written once, but {name or 'it'} changed from {was!r} to {now!r}")


class Guard:
    """The components of a handle in debug mode: whatever wasn't declared raises."""

    def __init__(self, handle: Handle, tables: dict[str, dict[int, Any]], as_now: bool) -> None:
        self.handle, self.tables, self.as_now = handle, tables, as_now

    def __getitem__(self, component: str) -> GuardedTable:
        return GuardedTable(self, component)


class GuardedTable:
    def __init__(self, guard: Guard, component: str) -> None:
        self.guard, self.component = guard, component

    def _check(self, eid: int) -> None:
        handle = self.guard.handle
        if eid in self.guard.tables[self.component] and not handle.may_read(self.component, eid, self.guard.as_now):
            whose = "its own" if eid == handle.me else "the world's" if eid == WORLD else f"that of {handle.world.classes[eid]} {eid}"
            raise Undeclared(f"{handle.system['@name']} read {self.component}, {whose}, which it doesn't declare")

    def __getitem__(self, eid: int) -> Any:
        self._check(eid)
        return self.guard.tables[self.component][eid]

    def get(self, eid: int, default: Any = None) -> Any:
        self._check(eid)
        return self.guard.tables[self.component].get(eid, default)


def prints(world: World, components: Iterable[str]) -> dict[str, dict[int, str]]:
    """What each of these components says of each entity, to see afterwards whether anything changed that shouldn't have."""
    return {name: {eid: repr(world._saved(name, value)) for eid, value in world.t[name].items()} for name in components}
