"""The stepper: takes a world from boundary to boundary and lets each system have its turn (section 6)."""

from __future__ import annotations

import bisect
import math
from collections.abc import Callable
from typing import Any

from .acting import resolving
from .ailing import deadline, dying, sickening
from .book import Book, read
from .choosing import deciding
from .feeling import Surrounding, physiology, wearing
from .growing import aging, committing, development, hatching, starting
from .learning import learning
from .numbers import HOUR
from .receiving import receiving, waiting_inputs
from .rules import Look, Rules
from .world import NOTHING, WORLD, Handle, Undeclared, World, as_declared, prints, unpacked

# What runs under each name the ontology has for a system. One that isn't here isn't built yet: see README.md.
SYSTEMS: dict[str, Callable[..., None]] = {
    "System_Receiving": receiving,
    "System_Starting": starting,
    "System_Resolving": resolving,
    "System_Dying": dying,
    "System_Surrounding": lambda h, rules, second: Surrounding(h, rules, second).run(),
    "System_Deciding": deciding,
    "System_Physiology": physiology,
    "System_Wearing": wearing,
    "System_Development": development,
    "System_Committing": committing,
    "System_Hatching": hatching,
    "System_Aging": aging,
    "System_Sickening": sickening,
    "System_Learning": learning,
}
NOT_BUILT = ("System_Portraying",)

# In debug mode every read and write is looked at. That nothing was changed in place as well takes long to see, so that is only looked at
# at every so many boundaries.
EVERY_SO_MANY = 50


class Life:
    """A world with the rules it goes by, as it is lived."""

    def __init__(self, world: World, rules: Rules, debug: bool = False) -> None:
        self.world, self.rules, self.debug = world, rules, debug
        systems = [s for s in rules.book.systems if s["@name"] not in NOT_BUILT]
        unknown = [s["@name"] for s in systems if s["@name"] not in SYSTEMS]
        if unknown:
            raise NotImplementedError(f"the ontology has systems that nothing runs: {', '.join(unknown)}")
        self.at_once = [s for s in systems if s["phase"] == "Boundary"]
        self.across = [s for s in systems if s["phase"] == "Step"]
        self.kept = sorted({name for s in self.across for name in s["readsAtStart"]})
        self.watchers: list[Callable[[Life], None]] = []  # called after each boundary. They only look, and nothing depends on them
        self.steps = 0
        self.handles = {s["@name"]: Handle(world, s, NOTHING, 0, debug) for s in systems}

    # ---- Going on ----

    @property
    def now(self) -> int | None:
        """The last boundary whose first half is finished."""
        return self.world.t["Clock"][WORLD]["lastBoundary"]

    def ask(self, payload: dict[str, Any], second: int, sequence: int = 0, input_id: str | None = None) -> None:
        """What the app does with anything that is asked of a world: it puts it among the pending inputs. The same id twice does nothing."""
        pending = self.world.t["PendingInputs"][WORLD]
        input_id = input_id or f"{second}-{sequence}-{len(pending['pendingInputs'])}-{self.world.t['Clock'][WORLD]['nextSerial']}"
        before = pending["refusesBefore"]
        if input_id in pending["pendingInputs"] or (before is not None and second < before):
            return
        as_held = unpacked(as_declared(self.rules.book, self.rules.book.classes["Input"]["fields"]["payload"], payload))
        one = {"inputId": input_id, "second": second, "sequence": sequence, "payload": as_held}
        pending["pendingInputs"] = {**pending["pendingInputs"], input_id: one}

    def begin_run(self, run: str, second: int) -> None:
        """What the app does as it starts, before anything else: it is another run of it, and whatever visit was under way is over."""
        self.world.t["Branch"][WORLD] = {**self.world.t["Branch"][WORLD], "run": run}
        for key, visit in self.world.t["Visits"][WORLD]["visits"].items():
            if visit.get("endedSecond") is None:
                self.ask({"endsVisit": key}, second, 0, f"{run}-ends-{key}")

    def advance(self, until: int) -> bool:
        """Lives up to a second and stops before it, because more could still be asked in that one. False when it waits for somebody to say
        that they really were away for so long."""
        if not self.may_cross(until):
            return False
        while True:
            at = self.next_boundary()
            if at >= until:
                return True
            self.step(at)

    def may_cross(self, until: int) -> bool:
        now = self.now
        if now is None or until - now <= self.rules.world["longestTrustedAbsence"] * HOUR:
            return True
        inputs = self.world.t["PendingInputs"][WORLD]["pendingInputs"].values()
        return any(one["payload"].get("awayUntil", -1) >= until - 1 for one in inputs)

    def step(self, at: int) -> None:
        """One step to a boundary, and that boundary."""
        now = self.now
        if now is not None:
            # What others may have moved by the time it is read, as it is now. Nobody reads that of what is gone.
            whose = (*self.world.ids("Creature"), *self.world.ids("Place"), *self.world.alive("Thing"))
            tables = ((name, self.world.t[name]) for name in self.kept)
            start = {name: {eid: table[eid] for eid in whose if eid in table} for name, table in tables}
            for system in self.across:
                self.run(system, start, at, now, at)
        for system in self.at_once:
            self.run(system, NOTHING, at, at)
        self.world.t["Clock"][WORLD] = {**self.world.t["Clock"][WORLD], "lastBoundary": at}
        self.steps += 1
        for watcher in self.watchers:
            watcher(self)

    def run(self, system: dict[str, Any], start: Any, second: int, *when: int) -> None:
        h, does = self.handles[system["@name"]], SYSTEMS[system["@name"]]
        h.debug = self.debug
        h.at(second, start)
        looks = self.debug and self.steps % EVERY_SO_MANY == 0
        before = prints(self.world, self.rules.book.components) if looks else {}
        if h.alone:
            does(h, self.rules, *when)
        else:
            for eid in self.runs_for(system):
                h.me = eid
                does(h, self.rules, *when)
            h.finish()
        if looks:
            self.check_untouched(h, before)

    def runs_for(self, system: dict[str, Any]) -> list[int]:
        """The entities a system is handed, in the order of their ids: nobody who is set aside, and no creature in another phase."""
        found = []
        for name in system["runsFor"]:
            alive = self.world.alive(name) if name in self.rules.book.entities else []
            if name == "Creature" and system["during"] != "Both":
                hatched = self.world.t["Hatching"]
                alive = [c for c in alive if (hatched[c]["hatchedSecond"] is not None) == (system["during"] == "Hatched")]
            found += alive
        return sorted(found)

    def check_untouched(self, h: Handle, before: dict[str, dict[int, str]]) -> None:
        """In debug mode: that nothing has changed but what the system says it writes."""
        for component, table in prints(self.world, self.rules.book.components).items():
            if component not in h.writable and component != "Clock":  # serials are handed out by the stepper
                changed = [eid for eid, print_of in table.items() if before[component].get(eid, print_of) != print_of]
                if changed:
                    raise Undeclared(f"{h.system['@name']} changed {component} of {changed}, which it doesn't write")

    # ---- What is due ----

    def next_boundary(self) -> int:
        """The next second at which something is due (section 6)."""
        t, world, now = self.world.t, self.world, self.now
        if now is None:
            return 0  # the first inputs are those of second 0
        waiting = waiting_inputs(world, self.rules)[0]
        every, chance = self.rules.world["longestStepSeconds"], self.rules.world["happeningChanceEverySeconds"]
        soonest = min((now // every + 1) * every, (now // chance + 1) * chance)
        due = [max(one, now + 1) for one in waiting]
        for one in t["HappeningsUnderWay"][WORLD].values():
            due.append(one["endSecond"])
        for one in t["AfterEffects"][WORLD].values():
            due.append(one["endSecond"])
        if t["Visits"][WORLD]["playing"]:
            due.append(t["Visits"][WORLD]["playing"]["endSecond"])
        for agent in (*world.ids("Caretaker"), *world.alive("Creature")):
            doing, wants = t["CurrentActivity"][agent], t["CurrentIntent"][agent]
            if doing:
                due.append(doing["endSecond"])
            if wants:
                due.append(wants["settleSecond"])
        for caretaker in world.ids("Caretaker"):
            due += [one["endSecond"] for one in t["Emergencies"][caretaker].values()]
        for creature in world.alive("Creature"):
            due += self.due_of(creature, now)
        for one in due:
            if now < one < soonest:
                soonest = one
        return soonest

    def due_of(self, creature: int, now: int) -> list[int]:
        """What is due of one creature by itself: its age, its traces and its ailments."""
        t, found = self.world.t, []
        for since, began in (("Beginning", t["Beginning"][creature]), ("Hatching", t["Hatching"][creature]["hatchedSecond"])):
            if began is not None:
                ages = self.rules.ages[since]
                place = bisect.bisect_right(ages, now - began)
                if place < len(ages):
                    found.append(began + ages[place])
        for one in t["Ailments"][creature].values():
            by = deadline(self.rules, one, t["Pethood"][creature] is not False)
            if by is not None:
                found.append(by)
        for (dimension, _), one in t["Traces"][creature].items():
            d = self.rules.dimensions[dimension]
            delay, seconds = d.delay, self.rules.pays_off(d, one)
            if delay["scaledBy"]:
                system = {"@name": "the stepper", "runsFor": ["World"], "readsAtStart": [], "reads": [], "writes": [], "sees": []}
                look = Look(self.rules, Handle(self.world, system, NOTHING, now, False), now)
                seconds *= look.product(self.rules.factors(delay["scaledBy"]), creature)
            found.append(one["lastSecond"] + math.ceil(seconds))
        return found

    # ---- Saving ----

    def save(self) -> dict[str, Any]:
        return self.world.save()

    @classmethod
    def go_on(cls, saved: dict[str, Any], rules: Rules, debug: bool = False) -> Life:
        return cls(World.load(rules.book, saved), rules, debug)


_RULES: dict[int, Rules] = {}


def rules_of(book: Book | None = None) -> Rules:
    """The rules of a book, made ready once."""
    book = book or read()
    if id(book) not in _RULES:
        _RULES[id(book)] = Rules(book)
    return _RULES[id(book)]


def new_world(rules: Rules, seed: int, created_at: int, offset: int = 0, world_key: str | None = None) -> Life:
    """An empty world, as an app creates one. What it draws from true chance comes from the seed here, so that a life can be repeated."""
    world = World(rules.book)
    world.t["Origin"][WORLD] = {
        "seed": seed,
        "createdAt": created_at,
        "worldKey": world_key or f"world-{seed}",
        "secret": f"secret-{seed}",
        "rulesVersion": 1,
    }
    world.t["Branch"][WORLD] = {"branch": "1", "run": "1"}
    world.t["Clock"][WORLD] = {"lastBoundary": None, "localOffset": offset, "nextSerial": 1}
    return Life(world, rules)
