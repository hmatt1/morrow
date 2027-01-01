"""What reaches whom, and what that does: Surrounding, Physiology and Wearing (sections 4, 5 and 6)."""

from __future__ import annotations

from calendar import monthrange
from datetime import date
from functools import lru_cache
from typing import Any

from .book import Entry
from .numbers import HOUR, LN2, between, exp2, ln, move
from .rules import Influence, Look, Plan, Roles, Rules, date_of, day_of, local_day
from .world import NOTHING, WORLD, Handle

Pushes = dict[str, list[tuple[Influence, dict[str, Any] | None, float]]]


# ---- Giving off ----


def given(look: Look, rules: Rules, e: Entry, giver: int, roles: Roles, how: float | None = None) -> float | None:
    """The level at which an emission goes out, or None when it doesn't (section 5). Self is whoever or whatever gives it."""
    if e["onlyWhen"] and not look.passes(rules.tests(e["onlyWhen"]), giver, roles):
        return None
    return e["level"] * look.product(rules.factors(e["scaledBy"]), giver, roles, how) if e["scaledBy"] else e["level"]


def make_things(h: Handle, rules: Rules, making: Entry, where: dict[str, int]) -> None:
    """Brings new things of a kind into the world, as they begin (section 8, makes)."""
    for _ in range(making["howMany"]):
        begin_thing(h, rules, making["madeKind"], where)


def begin_thing(h: Handle, rules: Rules, kind: str, where: dict[str, int]) -> int:
    thing = h.world.bring("Thing")
    h.write("ThingKind", thing, kind)
    h.write("StateLevels", thing, {s["state"]: s["level"] for s in sorted(rules.book[kind]["startsWith"], key=lambda s: s["state"])})
    h.write("Whereabouts", thing, where)
    return thing


# ---- Surrounding ----


class Surrounding:
    """One boundary of it: happenings start and end, and then every exposure of the coming step is worked out."""

    def __init__(self, h: Handle, rules: Rules, second: int) -> None:
        self.h, self.t, self.rules, self.book, self.second = h, h.t, rules, rules.book, second
        self.look = Look(rules, h, second)
        self.origin, self.clock = h.singleton("Origin"), h.singleton("Clock")
        self.got: dict[int, dict[tuple[str, int], dict[str, Any]]] = {}
        self.of_places: set[tuple[str, int]] = set()  # the exposures that come from a place, which walls keep out

    def run(self) -> None:
        places = self.h.world.ids("Place")
        cycles = self.look.cycles()
        self.look.signals = {where: dict(cycles) for where in (WORLD, *places)}
        self.end_happenings()
        self.hold_occasions()
        self.begin_by_chance()
        self.expose(cycles)

    # ---- Happenings ----

    def end_happenings(self) -> None:
        under_way = self.h.singleton("HappeningsUnderWay")
        for serial, one in sorted(under_way.items()):
            if one["endSecond"] > self.second:
                continue
            self.leave(one, "Completion")
            under_way = {key: other for key, other in under_way.items() if key != serial}
            over = {
                "serial": serial,
                "event": one["happening"],
                "participants": one.get("participants") or {},
                "happensIn": one.get("happensIn"),
                "startSecond": one["startSecond"],
                "second": self.second,
                "outcome": "Completed",
            }
            self.h.write("HappeningsUnderWay", WORLD, under_way)
            self.h.put("Occurrences", serial, over)

    def begin(self, e: Entry, where: int | None, roles: Roles, about: tuple[object, ...]) -> None:
        serial = self.h.serial()
        lasts = between(self.h.chance(WORLD, "lasts", e["@name"], *about), e["shortestSeconds"], e["longestSeconds"])
        one = {
            "serial": serial,
            "happening": e["@name"],
            "happensIn": where,
            "participants": roles,
            "startSecond": self.second,
            "endSecond": self.second + lasts,
        }
        self.h.write("HappeningsUnderWay", WORLD, {**self.h.singleton("HappeningsUnderWay"), serial: one})
        self.leave(one, "Start")

    def leave(self, one: dict[str, Any], at: str) -> None:
        """What a happening makes is put in its place, or in every place when it reaches the World."""
        for making in self.book[one["happening"]]["makes"]:
            if making["at"] == at:
                for place in [one["happensIn"]] if one.get("happensIn") else self.h.world.ids("Place"):
                    make_things(self.h, self.rules, making, {"inPlace": place})

    def begin_by_chance(self) -> None:
        every = self.rules.world["happeningChanceEverySeconds"]
        if self.second % every:
            return
        for e in self.book.all("HappeningDefinition"):
            if e["chancePerHour"] is None:
                continue
            going_on = {one.get("happensIn") for one in self.h.singleton("HappeningsUnderWay").values() if one["happening"] == e["@name"]}
            for place in [None] if e["reaches"] == "World" else self.h.world.ids("Place"):
                roles = {"place": place} if place else {}
                if place in going_on or not self.look.passes(self.rules.tests(e["onlyWhen"]), place or WORLD, roles):
                    continue
                chance = 1.0 - exp2(log2_of_rest(e["chancePerHour"]) * every / HOUR)
                if self.h.chance(WORLD, "begins", e["@name"], place or "everywhere") < chance:
                    self.begin(e, place, roles, (place or "everywhere",))

    # ---- Birthdays and holidays ----

    def hold_occasions(self) -> None:
        today = local_day(self.origin, self.clock["localOffset"], self.second)
        for e in self.book.all("HappeningDefinition"):
            occasion = e["comesOn"]
            if occasion is None:
                continue
            if occasion["@class"] == "DateOfYear":
                fell = last_date(occasion["onDate"], today)
                for place in [None] if e["reaches"] == "World" else self.h.world.ids("Place"):
                    self.hold(e, fell, today, place, place or WORLD, {"place": place} if place else {}, (place, None, None))
                continue
            for who in self.h.world.alive("Creature"):
                for first, whom in self.days_of(who, occasion["dayOf"]):
                    here = self.h.place_of(who)
                    fell = last_month(first, occasion["everyMonths"], today)
                    roles = {"doer": who, "place": here, **({"other": whom} if whom else {})}
                    self.hold(e, fell, today, here, who, roles, (None, who, whom))

    def days_of(self, who: int, what: str) -> list[tuple[str, int | None]]:
        """The local dates a creature remembers something for, and whom each is about."""
        if what == "Hatched":
            hatched = self.t["Hatching"][who]
            return [(hatched["localDay"], None)] if hatched["hatchedSecond"] is not None else []
        found = []
        for whom, two in sorted(self.t["Relations"][who].items()):
            died = self.t["Death"].get(whom) or self.t["Passing"].get(whom)  # the day on which that was heard
            if what == "Met":
                found.append((two["localDay"], whom))
            elif died is not None and died["localDay"] is not None:
                found.append((died["localDay"], whom))
        return found

    def hold(self, e: Entry, fell: int | None, today: int, where: int | None, who: int, roles: Roles, key: tuple[Any, ...]) -> None:
        calendar = self.h.singleton("Calendar")
        key = (e["@name"], *key)
        held = day_of(calendar[key]["heldDay"]) if key in calendar else None
        if held is not None and (fell is None or fell <= held):
            return
        becomes = today - 1 if held is None else held
        if fell is not None and fell > becomes:
            if fell < today - 1:
                becomes = fell
            elif self.look.passes(self.rules.tests(e["onlyWhen"]), who, roles):
                self.begin(e, where, roles, key[1:])
                becomes = fell
        if becomes != held:
            record = {"happening": key[0], "heldIn": key[1], "heldFor": key[2], "heldWith": key[3], "heldDay": date_of(becomes).isoformat()}
            self.h.write("Calendar", WORLD, {**calendar, key: record})

    # ---- Exposures ----

    def reach(self, who: int, signal: str, level: float, source: int, emitter: str, roles: Roles, dims: list[str]) -> None:
        """The same signal from one source to one receiver is one exposure, at its highest level."""
        note_down(self.got.setdefault(who, {}), signal, level, source, emitter, roles, dims)

    def through(self, one: list[int], other: list[int]) -> float:
        """What is left of something after every thing that has either the giver or the receiver inside it, and not both."""
        level = 1.0
        for thing in sorted(set(one) ^ set(other)):
            level *= self.look.product(self.rules.factors(self.book[self.t["ThingKind"][thing]]["letsThroughScaledBy"]), thing)
        return level

    def who_is_where(self) -> tuple[dict[int, list[int]], dict[int, list[int]], dict[int, list[int]]]:
        """By place the creatures and the things in it, and by whoever is inside something what that is. Kept until somebody moves."""
        world = self.h.world
        if "there" not in world.notes or self.h.debug:
            living: dict[int, list[int]] = {place: [] for place in world.ids("Place")}
            there: dict[int, list[int]] = {place: [] for place in world.ids("Place")}
            creatures, things = world.alive("Creature"), world.alive("Thing")
            for who in creatures:
                living[self.h.place_of(who)].append(who)
            for what in things:
                there[self.h.place_of(what)].append(what)
            walled = {eid: self.look.containers(eid) for eid in (*creatures, *things) if not self.t["Whereabouts"][eid].get("inPlace")}
            world.notes["there"] = living, there, {eid: walls for eid, walls in walled.items() if walls}
        return world.notes["there"]

    def expose(self, cycles: dict[str, float]) -> None:
        h, t, look, world = self.h, self.t, self.look, self.h.world
        places, creatures, things = world.ids("Place"), world.alive("Creature"), world.alive("Thing")
        living, there, inside = self.who_is_where()
        # What a place and a happening give is the same for everybody there. It is worked out once, for creatures and for things.
        to_living: dict[int, dict[Any, Any]] = {place: {} for place in places}
        to_things: dict[int, dict[Any, Any]] = {place: {} for place in places}
        # First cycles, to every place.
        for c in self.book.all("CycleDefinition"):
            for place in places:
                self.reach(place, c["signal"], cycles[c["signal"]], place, c["@name"], {"place": place}, [])
        # Then happenings.
        for serial, one in sorted(h.singleton("HappeningsUnderWay").items()):
            self.from_happening(serial, one, to_living, to_things)
        # Then places, which read nothing but those two.
        for place in places:
            self.from_place(place, (to_living, to_things), living, there, inside)
        # Then everything else, and none of that reads a signal.
        for agent in (*creatures, *world.ids("Caretaker")):
            doing = [t["CurrentActivity"][agent]] if t["CurrentActivity"][agent] else []
            if world.classes[agent] == "Caretaker":
                doing += [one for _, one in sorted(t["Emergencies"][agent].items())]
            for activity in doing:
                self.from_activity(agent, activity, living)
        if h.singleton("Visits")["playing"]:
            self.from_visit(h.singleton("Visits")["playing"])
        filled = {thing for walls in inside.values() for thing in walls}
        for thing in things:
            kind = self.book[t["ThingKind"][thing]]
            # What only whoever is inside or holds it would get, nobody gets from a thing that is empty and that nobody holds.
            if kind["emits"] and (thing in filled or self.rules.kinds[kind["@name"]].gives_around or t["Whereabouts"][thing].get("heldBy")):
                self.from_thing(thing, kind, living, there, inside)
        for who in creatures:
            for _, ailment in sorted(t["Ailments"][who].items()):
                for e in self.book[ailment["illness"]]["emits"] if ailment.get("endedSecond") is None else ():
                    roles = {"doer": who}
                    level = given(look, self.rules, e, who, roles)
                    for near in living[h.place_of(who)] if level is not None else ():
                        if near != who:
                            self.reach(near, e["signal"], level, ailment["serial"], ailment["illness"], roles, self.rules.used_in(e))
        for serial, after in sorted(h.singleton("AfterEffects").items()):
            receiver = after["receiver"]
            if receiver in living or receiver in creatures or receiver in things:
                dims = after.get("dimensionsUsed") or []
                self.reach(receiver, after["signal"], after["level"], serial, after["action"], after["participants"], dims)
        for given_here, those in ((to_living, living), (to_things, there)):
            for place, here in those.items():
                shared = in_order(given_here[place])
                for eid in here:
                    mine = self.got.get(eid)
                    if eid in inside:
                        # Happenings reach whoever is inside something all the same, and what the place gives was worked out for each.
                        mine = {**{k: one for k, one in given_here[place].items() if k not in self.of_places}, **(mine or {})}
                        h.write("Exposures", eid, in_order(mine))
                    else:
                        h.write("Exposures", eid, in_order({**given_here[place], **mine}) if mine else shared)
        for place in places:
            h.write("Exposures", place, in_order(self.got.get(place, {})))
        for eid in world.left:  # whoever has just died, and what is gone since the last boundary
            h.write("Exposures", eid, [])
        world.left.clear()

    def from_happening(self, serial: int, one: dict[str, Any], to_living: dict[int, Any], to_things: dict[int, Any]) -> None:
        e = self.book[one["happening"]]
        where = one.get("happensIn")
        roles = one.get("participants") or {}
        giver = roles.get("doer") or where or WORLD
        for emission in e["emits"]:
            level = given(self.look, self.rules, emission, giver, roles)
            if level is None:
                continue
            signal, dims = emission["signal"], self.rules.used_in(emission)
            if emission["to"] == "Doer":
                if self.t["Death"][roles["doer"]] is None:
                    self.reach(roles["doer"], signal, level, serial, e["@name"], roles, dims)
                continue
            for place in [where] if where else list(to_living):
                if emission["to"] == "Places":
                    self.reach(place, signal, level, serial, e["@name"], roles, dims)
                    signals = self.look.signals[place]
                    signals[signal] = max(signals.get(signal, 0.0), level)
                else:
                    reached = to_living if emission["to"] == "Everyone" else to_things
                    note_down(reached[place], signal, level, serial, e["@name"], roles, dims)

    def from_place(self, place: int, to: tuple[dict[int, Any], dict[int, Any]], *where: dict[int, list[int]]) -> None:
        living, there, inside = where
        roles = {"place": place}
        # What the kind of its home gives off is given here as if the kind of this place did, and after that (section 11, A climate).
        kinds = [self.t["PlaceKind"][place], self.t["HomeKind"][self.t["PartOfHome"][place]]]
        for emitter, e in [(name, e) for name in kinds for e in self.book[name]["emits"]]:
            level = given(self.look, self.rules, e, place, roles)
            if level is None:
                continue
            signal, dims = e["signal"], self.rules.used_in(e)
            self.of_places.add((signal, place))
            if e["to"] == "Inside":
                reached = [(place, 1.0)]
            else:
                passages = self.h.singleton("Passages").items()
                joined = [(key, one) for key, one in passages if place in key and self.look.is_there(one["passageKind"])]
                reached = [(key[1] if key[0] == place else key[0], one["openness"]) for key, one in joined]
            for other, share in reached:
                for given_there, those in zip(to, (living, there)):
                    note_down(given_there[other], signal, level * share, place, emitter, roles, dims)
                    for who in those[other] if inside else ():
                        if who in inside:
                            self.reach(who, signal, level * share * self.through(inside[who], []), place, emitter, roles, dims)

    def from_activity(self, agent: int, activity: dict[str, Any], living: dict[int, list[int]]) -> None:
        e = self.book[activity["action"]]
        taking_part = activity["participants"]
        at = self.h.place_of(agent)
        if at is None:  # an emergency goes on by itself when whoever began it has gone
            at = self.h.place_of(taking_part["other"])
        here = taking_part.get("place") or at
        roles = {**taking_part, "place": here}
        for emission in e["emits"]:
            if emission["afterSeconds"] is not None:
                continue
            level = given(self.look, self.rules, emission, agent, roles, activity.get("howWell"))
            if level is None:
                continue
            dims = self.rules.used_in(emission)
            for who, seen in receivers(emission["to"], roles, living[at]):
                if self.h.world.classes[who] in ("Creature", "Thing", "Place"):
                    self.reach(who, emission["signal"], level, activity["serial"], e["@name"], seen, dims)

    def from_visit(self, playing: dict[str, Any]) -> None:
        """What two do on a visit gives our pet what its role gets, and a thing of ours what the Thing gets. The guest and a friend's thing
        get theirs at home, and nobody else here notices anything (section 12)."""
        e, roles = self.book[playing["action"]], playing["participants"]
        pet = next(roles[role] for role in ("doer", "other") if self.h.world.classes[roles[role]] == "Creature")
        if self.t["Death"][pet] is not None:
            return
        roles = {**roles, "place": self.h.place_of(pet)}
        for emission in e["emits"]:
            if emission["afterSeconds"] is not None or emission["to"] not in ("Doer", "Other", "Thing"):
                continue
            level = given(self.look, self.rules, emission, roles["doer"], roles, playing.get("howWell"))
            for who, seen in receivers(emission["to"], roles, []) if level is not None else ():
                if who == pet or who in self.h.world.alive("Thing"):
                    self.reach(who, emission["signal"], level, playing["serial"], e["@name"], seen, self.rules.used_in(emission))

    def from_thing(
        self, thing: int, kind: Entry, living: dict[int, list[int]], there: dict[int, list[int]], inside: dict[int, list[int]]
    ) -> None:
        place = self.h.place_of(thing)
        roles = {"thing": thing, "place": place}
        for e in kind["emits"]:
            level = given(self.look, self.rules, e, thing, roles)
            if level is None:
                continue
            dims = self.rules.used_in(e)
            if e["to"] == "Holder":
                holder = self.t["Whereabouts"][thing].get("heldBy")
                reached = [(holder, level)] if holder and self.h.world.classes[holder] == "Creature" else []
            elif e["to"] == "Inside":
                reached = [(who, level) for who in (*living[place], *there[place]) if thing in inside.get(who, ())]
            else:
                mine = inside.get(thing, [])
                near = [who for who in (*living[place], *there[place]) if who != thing]
                reached = [(who, level * self.through(mine, inside.get(who, [])) if mine or who in inside else level) for who in near]
                reached.append((place, level * self.through(mine, [])))
            for who, left in reached:
                self.reach(who, e["signal"], left, thing, kind["@name"], roles, dims)


def note_down(mine: dict[Any, Any], signal: str, level: float, source: int, emitter: str, roles: Roles, dims: list[str]) -> None:
    before = mine.get((signal, source))
    if before is None or before["level"] < level:
        mine[signal, source] = {
            "signal": signal,
            "level": level,
            "source": source,
            "emitter": emitter,
            "participants": roles,
            "dimensionsUsed": dims,
        }


def in_order(mine: dict[tuple[str, int], dict[str, Any]]) -> list[dict[str, Any]]:
    """Exposures in the one order in which they are always gone through: by signal and then by source."""
    return [mine[key] for key in sorted(mine)]


def receivers(to: str, roles: Roles, there: list[int]) -> list[tuple[int, Roles]]:
    """Who gets what an action gives off, each with the participants as that one sees them: a rival is the Other in what reaches it."""
    rivals = roles.get("rivals") or []
    if to == "Bystanders":
        taking_part = {roles.get("doer"), roles.get("other"), *rivals}
        return [(who, roles) for who in there if who not in taking_part]
    if to == "Other":
        return [(who, {**roles, "other": who} if who in rivals else roles) for who in (roles.get("other"), *rivals) if who is not None]
    who = roles.get(to.lower())
    return [] if who is None else [(who, roles)]


def log2_of_rest(chance: float) -> float:
    """The logarithm to the base of 2 of the chance that something doesn't happen."""
    return -2000.0 if chance >= 1.0 else ln(1.0 - chance) / LN2


@lru_cache(maxsize=4096)
def last_date(written: str, today: int) -> int:
    """The last day a date of the year fell on that isn't after today. In a year without it, it is the last of its month."""
    month, day = (int(part) for part in written.split("-"))
    year = date_of(today).year
    for one in (year, year - 1):
        fell = date(one, month, min(day, monthrange(one, month)[1])).toordinal() - 719163
        if fell <= today:
            return fell
    raise AssertionError("a date comes round every year")


@lru_cache(maxsize=4096)
def last_month(first: str, every: int, today: int) -> int | None:
    """The last time a day came round every so many months that isn't after today. The first day itself is none."""
    began, now = date.fromisoformat(first), date_of(today)
    months = ((now.year - began.year) * 12 + now.month - began.month) // every * every
    while months >= every:
        year, month = divmod(began.year * 12 + began.month - 1 + months, 12)
        fell = date(year, month + 1, min(began.day, monthrange(year, month + 1)[1])).toordinal() - 719163
        if fell <= today:
            return fell
        months -= every
    return None


# ---- What that does ----


def pushes_on(look: Look, who: int, plan: Plan, phase: str) -> Pushes:
    """Every push on somebody or something, by what it is on: first those that go by no signal, then exposure by exposure."""
    found: Pushes = {}
    for influence in plan.steady[phase]:
        level = look.quantity(who, influence.cause)
        if level is not None:
            force = influence.push(look, who, level, NOTHING) if influence.asks else influence.rate * influence.curve(level)
            if force:
                found.setdefault(influence.effect, []).append((influence, None, force))
    by_signal = plan.by_signal[phase]
    for exposure in look.t["Exposures"][who]:
        for influence in by_signal.get(exposure["signal"], ()):
            force = influence.push(look, who, exposure["level"], exposure["participants"])
            if force:
                found.setdefault(influence.effect, []).append((influence, exposure, force))
    return found


def moved(rules: Rules, levels: dict[str, float], found: Pushes, seconds: int, note: bool) -> tuple[dict[str, float], list[dict[str, Any]]]:
    """Every state after one step, and what each push did to it (section 6)."""
    after, effects, states = {}, [], rules.states
    for name, level in levels.items():
        state, pushes = states[name], found.get(name, ())
        left, each = state.step(seconds)
        force = 0.0
        for _, _, push in pushes:
            force += push
        now = move(level, state.rest, state.half, force, seconds, left)
        after[name] = kept = 0.0 if now < 0.0 else 1.0 if now > 1.0 else now
        if note and pushes:
            share, past = 1.0, now - kept
            if past:
                # The pushes toward that end are scaled down equally until the total is what happened.
                toward = 0.0
                for _, _, push in pushes:
                    if (push > 0.0) == (past > 0.0):
                        toward += push * each
                share = 1.0 - past / toward if toward else 1.0
            for influence, exposure, push in pushes:
                amount = push * each * (share if past and (push > 0.0) == (past > 0.0) else 1.0)
                if amount:
                    source, dims = (exposure["source"], exposure["dimensionsUsed"]) if exposure else (None, ())
                    used = sorted({*influence.dims, *dims}) if dims else influence.used
                    effects.append({"state": name, "influence": influence.name, "source": source, "amount": amount, "dimensionsUsed": used})
    return after, effects


def physiology(h: Handle, rules: Rules, start: int, end: int) -> None:
    look = Look(rules, h, start)
    levels = h.t["StateLevels"][h.me]
    after, effects = moved(rules, levels, pushes_on(look, h.me, rules.on_states, look.phase(h.me)), end - start, True)
    h.write("StateLevels", h.me, after)
    h.write("PushEffects", h.me, effects)


def wearing(h: Handle, rules: Rules, start: int, end: int) -> None:
    levels = h.t["StateLevels"][h.me]
    if not levels:
        return
    sort = h.world.classes[h.me]
    kind = h.t["ThingKind" if sort == "Thing" else "PlaceKind"][h.me]
    what = rules.kinds[kind]
    after = levels
    if what.drifts or any(one["signal"] in what.pushed_by for one in h.t["Exposures"][h.me]):
        after, _ = moved(rules, levels, pushes_on(Look(rules, h, start), h.me, rules.on_things[sort], "Hatched"), end - start, False)
        if after != levels:
            h.write("StateLevels", h.me, after)
    gone_when = rules.book[kind]["goneWhen"] if sort == "Thing" else ()
    if gone_when and (after is not levels or what.gone_by_itself):
        look = Look(rules, h, end)
        look.t = Over(h.t, "StateLevels", {h.me: after})
        if look.passes(rules.tests(gone_when), h.me, {"thing": h.me}):
            h.write("Gone", h.me, end)


class Over:
    """The components a system reads, with one of them as it has just worked that out itself."""

    def __init__(self, tables: Any, component: str, table: dict[int, Any]) -> None:
        self.tables, self.component, self.table = tables, component, table

    def __getitem__(self, component: str) -> Any:
        return self.table if component == self.component else self.tables[component]
