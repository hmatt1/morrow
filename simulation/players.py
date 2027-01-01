"""Players with habits. Each comes at their hours, looks at what there is to see, helps whoever is ill and does what they always do.

A player sees what the game shows and nothing else: states that are visible, once they are plain, warning signs, what is lying about,
and whether somebody sleeps. Who they are is written in `data/players.json`, and all they do goes through inputs like those of the app.
"""

from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path
from typing import Any

from .growing import founders_genome, line_of
from .numbers import DAY, HOUR, MINUTE, drawn
from .receiving import Receiving
from .rules import Rules, date_of, local_day
from .stepper import Life, new_world
from .world import NOTHING, WORLD, Handle

DATA = Path(__file__).resolve().parent / "data"
PLAIN = 0.35  # from what level on a gesture can't be missed


@lru_cache(maxsize=1)
def habits() -> dict[str, Any]:
    return json.loads((DATA / "players.json").read_text(encoding="utf-8"))


def home_called(rules: Rules, name: str | None) -> dict[str, str]:
    """What a world begins with for a kind of home by the end of its name, such as tide."""
    if not name:
        return {}
    kinds = {h["@name"].split("_", 1)[1].lower(): h["@name"] for h in rules.book.all("HomeKindDefinition")}
    if name.lower() not in kinds:
        raise KeyError(f"there is no home called {name}. There are {', '.join(kinds)}")
    return {"home": kinds[name.lower()]}


class App:
    """A world on a phone: what its player sees of it and what they can ask for."""

    def __init__(self, life: Life) -> None:
        self.life, self.book, self.t = life, life.rules.book, life.world.t
        self.sequence = 0

    # ---- Beginning ----

    @classmethod
    def find(cls, rules: Rules, seed: int, start: dict[str, Any], caretakers: int = 1, debug: bool = False) -> App:
        """A new world as an app begins it: somebody finds an egg, and nobody can say in which country. Whoever it is stands beside it a
        second later, with a few things, and knows what it will be called."""
        life = new_world(rules, seed, start["createdAt"], start.get("localOffset", 0))
        life.debug = debug
        app = cls(life)
        app.ask({"founds": start["species"]}, 0)
        life.advance(1)
        (egg,) = app.pets()
        here = life.world.place_of(egg)
        for _ in range(caretakers):
            app.ask({"arrivesIn": here}, 1)
        for thing in start["things"]:
            app.ask({"addsThing": thing, "location": {"inPlace": here}}, 1)
        app.ask({"names": egg, "petName": start["names"][0]}, 1)
        life.advance(2)
        return app

    @classmethod
    def begin(cls, rules: Rules, seed: int, start: dict[str, Any], pets: int = 1, caretakers: int = 1, debug: bool = False) -> App:
        """A world that is set up, as those of stories are: a home of some kind, with as many pets as one likes, who have all hatched just
        now. No app can ask for that. It is for whoever wants to compare lives."""
        life = new_world(rules, seed, start["createdAt"], start.get("localOffset", 0))
        life.debug = debug
        app, kind, world = cls(life), rules.book[start["home"]], life.world
        hands = Receiving(Handle(world, rules.book["System_Receiving"], NOTHING, 0, False), rules, 0)
        home = hands.establish(kind)
        places = {world.t["PlaceKind"][place]: place for place in world.ids("Place") if world.t["PartOfHome"][place] == home}
        # Whoever begins there begins under a roof, unless it is said where.
        roofs = [name for name in places if start["under"] in rules.book[name]["offersAffordance"]]
        first = places[start.get("in") or (roofs or list(places))[0]]
        for _ in range(caretakers):
            hands.AddCaretaker({"arrivesIn": first})
        today = date_of(local_day(world.t["Origin"][WORLD], start.get("localOffset", 0), 0)).isoformat()
        for _ in range(pets):
            pet = hands.begin_founder(start["species"], first)
            world.t["Hatching"][pet] = {"hatchedSecond": 0, "localDay": today}
            world.changed("Hatching", pet)
            if start.get("genes"):  # somebody else in the very same world
                species = rules.book[start["species"]]
                line = line_of(rules, species, kind["@name"], lambda what, pet=pet: drawn("other genes", start["genes"], seed, pet, what))
                genome = founders_genome(species, lambda *about, pet=pet: drawn("other genes", start["genes"], seed, pet, *about), line)
                world.t["Genome"][pet] = genome
                world.t["Lineage"][pet] = {**world.t["Lineage"][pet], "ofLine": line["@name"] if line else None}
        for thing in start["things"]:
            hands.AddThing({"addsThing": thing, "location": {"inPlace": first}})
        life.advance(1)
        for number, pet in enumerate(app.pets()):
            app.ask({"names": pet, "petName": start["names"][number % len(start["names"])]}, 1)
        life.advance(2)
        return app

    def ask(self, payload: dict[str, Any], second: int) -> None:
        self.sequence += 1
        self.life.ask(payload, second, self.sequence, f"app-{self.sequence}")

    @property
    def now(self) -> int:
        return self.life.now or 0

    # ---- Seeing ----

    def pets(self) -> list[int]:
        return self.life.world.alive("Creature")

    def is_egg(self, pet: int) -> bool:
        return self.t["Hatching"][pet]["hatchedSecond"] is None

    def shows(self, pet: int, state: str) -> bool:
        """Whether a visible state is plain to see."""
        return bool(self.book[state]["visible"]) and self.t["StateLevels"][pet].get(state, 0.0) >= PLAIN

    def is_ill(self, pet: int) -> list[dict[str, Any]]:
        """What it shows a warning sign of."""
        return [one for one in self.t["Ailments"][pet].values() if one.get("endedSecond") is None]

    def things(self, kind: str | None = None, affords: str | None = None) -> list[int]:
        found = []
        for thing in self.life.world.alive("Thing"):
            name = self.t["ThingKind"][thing]
            if (kind is None or name == kind) and (affords is None or affords in self.book[name]["offersAffordance"]):
                found.append(thing)
        return found


class Player:
    """Somebody with a habit."""

    @staticmethod
    def helpers(name: str) -> int:
        """How many caretakers a world with this player has: one more if somebody else feeds the pet now and then."""
        return 2 if "sitter" in habits()["players"].get(name, {}) else 1

    def __init__(self, app: App, name: str, seed: int, again: bool = False) -> None:
        """`again`: whether they look for another egg once nobody lives there any more."""
        self.app, self.life, self.book, self.seed, self.again = app, app.life, app.book, seed, again
        everybody = habits()["players"]
        if name not in everybody:
            raise KeyError(f"there is no player called {name}. There are {', '.join(sorted(everybody))}")
        self.name, self.habit = name, everybody[name]
        self.who = app.life.world.ids("Caretaker")
        self.visits = self.spent = 0  # how often somebody came, and for how many seconds in all
        # Days are counted by the calendar: day 0 is the one on which the world began, whatever the hour.
        self.first_day, self.into_day = divmod(self.app.t["Origin"][WORLD]["createdAt"] + self.app.t["Clock"][WORLD]["localOffset"], DAY)
        self.next_day = (self.app.now + self.into_day) // DAY
        self.came: list[tuple[int, int]] = []  # when somebody came, and who
        if self.habit["visits"]:
            self.hold_eggs(self.who[0])  # whoever has just found one doesn't go before it has hatched
        # Everybody is there as a world begins. Nobody stays for long.
        for who in self.who:
            self.app.ask({"goes": who}, self.app.now + (5 * MINUTE if who == self.who[0] and self.habit["visits"] else 1))

    def chance(self, day: int, *about: object) -> float:
        return drawn("player", self.name, self.seed, day, *about)

    def plans(self, day: int) -> list[tuple[int, dict[str, Any], int]]:
        """When somebody comes on a day, what they do then and who it is."""
        found, habit = [], self.habit
        away = any(one["from"] <= day < one["until"] for one in habit.get("away", ()))
        weekday = date_of(self.first_day + day).weekday()
        for number, visit in enumerate(habit["visits"]):
            if away or weekday not in visit.get("weekdays", range(7)) or day < visit.get("fromDay", 0):
                continue
            if self.chance(day, number, "forgets") < habit.get("forgets", 0.0) or self.chance(day, "whole day") < habit.get(
                "forgetsDays", 0.0
            ):
                continue
            late = (self.chance(day, number, "late") * 2 - 1) * habit.get("lateMinutes", 0) * MINUTE
            found.append((int(visit["hour"] * HOUR + late), visit, self.who[visit.get("caretaker", 0)]))
        for visit in habit.get("sitter", {}).get("visits", ()):
            there = away or (not found and habit["sitter"].get("whenNobodyComes", False))
            if there:
                found.append((int(visit["hour"] * HOUR), visit, self.who[-1]))
        return sorted(found, key=lambda one: one[0])

    def live(self, days: int, after_day: Any = None) -> None:
        """So many days of a world with this player."""
        first = self.next_day
        for day in range(first, first + days):
            self.next_day, starts = day + 1, day * DAY - self.into_day
            if self.again and not self.app.pets():
                self.look_for_another(day, starts)
            for seconds, visit, who in self.plans(day) if self.app.pets() else ():
                at = starts + seconds
                if at > self.app.now + 1:
                    self.go_on(at)
                    self.visit(visit, who)
            self.go_on(starts + DAY + 1)  # up to midnight and that itself
            if after_day:
                after_day(day)
            if not self.app.pets() and not self.again:
                return

    def look_for_another(self, day: int, starts: int) -> None:
        """Some days after a goodbye somebody finds another egg, and holds it."""
        t, wait = self.app.t, habits()["start"]["anotherAfterDays"]
        last = max(one["second"] for one in t["Death"].values() if one is not None)
        if day < (last + self.into_day) // DAY + wait:
            return
        self.go_on(starts + int(habits()["start"]["anotherAtHour"] * HOUR))
        now, names = self.app.now + 1, habits()["start"]["names"]
        self.app.ask({"founds": habits()["start"]["species"]}, now)
        self.life.advance(now + 1)
        (egg,) = self.app.pets()
        self.app.ask({"names": egg, "petName": names[(len(self.life.world.ids("Creature")) - 1) % len(names)]}, now + 1)
        self.come(self.who[0], now + 1)
        self.hold_eggs(self.who[0])
        self.app.ask({"goes": self.who[0]}, self.app.now + 1)
        self.life.advance(self.app.now + 2)

    def hold_eggs(self, who: int) -> None:
        """Holds each egg there is in both hands until it hatches, or for as long as there is time."""
        does = habits()["start"]["warms"]
        for egg in [one for one in self.app.pets() if self.app.is_egg(one)]:
            now = self.app.now + 1
            ends = now + int(does["minutes"] * MINUTE)
            self.app.ask({"action": does["act"], "participants": {"doer": who, "other": egg}}, now)
            while self.app.is_egg(egg) and now < ends:
                now = min(ends, now + 20)
                self.life.advance(now + 1)
            if self.app.is_egg(egg):
                self.app.ask({"stops": who}, now + 1)
                self.life.advance(now + 2)

    def go_on(self, until: int) -> None:
        if not self.life.advance(until):
            self.app.ask({"awayUntil": until}, self.app.now + 1)
            self.life.advance(until)

    # ---- A visit ----

    def visit(self, visit: dict[str, Any], who: int) -> None:
        self.visits += 1
        came = self.app.now + 1
        self.come(who, came)
        if visit.get("helps", True):
            self.hold_eggs(who)
        for pet in [one for one in self.app.pets() if not self.app.is_egg(one)]:
            self.see_warnings(pet)
            if visit.get("helps", True):
                self.help(pet, who)
            for step in visit["does"]:
                if pet in self.app.pets():
                    self.do(step, pet, who)
        self.look_on(who, int(visit.get("looksOn", 1) * MINUTE))
        self.app.ask({"goes": who}, self.app.now + 1)
        self.life.advance(self.app.now + 2)
        self.spent += self.app.now - came

    def come(self, who: int, now: int) -> None:
        """Opens the app: somebody stands where one comes into that country, and waits whether anybody comes."""
        self.came.append((now, who))
        t, world = self.app.t, self.life.world
        home = next((t["PartOfHome"][world.place_of(pet)] for pet in self.app.pets()), None)  # in the country somebody lives in
        entrance = next(place for place in world.ids("Place") if home in (None, t["PartOfHome"][place]))
        self.app.ask({"comes": who, "location": {"inPlace": entrance}}, now)
        self.look_on(who, 30)

    def look_on(self, who: int, seconds: int) -> None:
        """Is there and does nothing, which is a little company. The app asks for that whenever a hand has nothing to do."""
        if seconds <= 0:
            return
        now = self.app.now + 1
        called_up = {home["callsUp"] for home in self.book.all("HomeKindDefinition")}
        for e in self.book.all("ActionDefinition"):
            if e["performedBy"] == "Caretaker" and not e["involves"] and e["@name"] not in called_up:
                self.app.ask({"action": e["@name"], "participants": {"doer": who}}, now)
                break
        self.life.advance(now + seconds)

    def call_up(self, pet: int, who: int) -> None:
        """Asks for what there is only in this country, where the pet is."""
        place, now, t = self.life.world.place_of(pet), self.app.now + 1, self.app.t
        what = self.book[t["HomeKind"][t["PartOfHome"][place]]]["callsUp"]
        if what is None:
            return
        self.app.ask({"comes": who, "location": {"inPlace": place}}, now)
        self.app.ask({"action": what, "participants": {"doer": who}}, now)
        self.life.advance(now + self.book[what]["longestSeconds"] + 1)

    def see_warnings(self, pet: int) -> None:
        t, now = self.app.t, self.app.now + 1
        key = t["Identity"][pet]
        for one in self.app.is_ill(pet):
            if one.get("playerSawSecond") is None:
                self.app.ask({"seenOn": key, "illness": one["illness"], "onsetSecond": one["onsetSecond"]}, now)
        last = t["LastDays"][pet]
        if last["nearSecond"] is not None and last["nearSeenSecond"] is None:
            self.app.ask({"seenOn": key, "onsetSecond": last["nearSecond"]}, now)
        self.life.advance(now + 1)

    def help(self, pet: int, who: int) -> None:
        """Does for each thing it is ill with the first that helps and that can be done: that is what the hint of its warning says."""
        for one in self.app.is_ill(pet):
            for name in self.book[one["illness"]]["relievedBy"]:
                e = self.book[name]
                if e["performedBy"] != "Caretaker":
                    continue
                wants = {"act": name, "minutes": e["longestSeconds"] / MINUTE if e["emergency"] else min(5, e["longestSeconds"] / MINUTE)}
                if "Thing" in e["involves"]:
                    there = self.app.things(affords=e["needsAffordance"][0]) if e["needsAffordance"] else self.app.things()
                    if not there:
                        continue
                    wants["thing"] = there[0]
                self.do(wants, pet, who)
                break

    def do(self, step: dict[str, Any], pet: int, who: int) -> None:
        """One thing a player does, if they see a reason to."""
        app, now = self.app, self.app.now + 1
        if step.get("ifShows") and not any(app.shows(pet, state) for state in step["ifShows"]):
            return
        if step.get("unlessShows") and any(app.shows(pet, state) for state in step["unlessShows"]):
            return
        if step.get("sometimes") is not None and self.chance(now // DAY, now, step.get("act", "")) >= step["sometimes"]:
            return
        if step.get("leaves"):
            # Something to find, unless enough of it is lying about.
            if len(app.things(kind=step["leaves"])) < step.get("upTo", 1):
                app.ask({"addsThing": step["leaves"], "location": {"inPlace": self.life.world.place_of(pet)}}, now)
                self.life.advance(now + 1)
            return
        if step.get("callsUp"):
            self.call_up(pet, who)
            return
        if step.get("praisesIfItDid"):
            self.praise(step, pet, who)
            return
        e, people = self.book[step["act"]], {"doer": who, "other": pet}
        for role in ("thing", "tool"):
            if role in step:
                thing = step[role] if isinstance(step[role], int) else self.fetch(step[role], pet)
                people[role] = thing
        now = self.app.now + 1
        payload = {"action": e["@name"], "participants": people}
        if "howWell" in step:
            low, high = step["howWell"]
            payload["howWell"] = low + (high - low) * self.chance(now // DAY, now, "plays")
        app.ask(payload, now)
        lasts = min(e["longestSeconds"], max(e["shortestSeconds"], int(step.get("minutes", 1) * MINUTE)))
        self.life.advance(now + 1)
        if not self.is_busy(who, e["@name"]):
            return  # it was turned away, or is over already
        if lasts < e["longestSeconds"] and not e["emergency"]:
            app.ask({"stops": who}, now + lasts)
        self.life.advance(now + lasts + 1 + step.get("waits", 0))

    def is_busy(self, who: int, action: str) -> bool:
        doing = self.app.t["CurrentActivity"][who]
        return bool(doing) and doing["action"] == action or any(one["action"] == action for one in self.app.t["Emergencies"][who].values())

    def fetch(self, kind: str, pet: int) -> int:
        """Something to do it with. A player who has none gets one."""
        there = self.app.things(kind=kind)
        if not there:
            now = self.app.now + 1
            self.app.ask({"addsThing": kind, "location": {"inPlace": self.life.world.place_of(pet)}}, now)
            self.life.advance(now + 1)
            there = self.app.things(kind=kind)
        return there[0]

    def praise(self, step: dict[str, Any], pet: int, who: int) -> None:
        """Raises a hand, waits for what it does, and is glad if it is what they hoped for."""
        now = self.app.now + 1
        self.app.ask({"action": step["act"], "participants": {"doer": who, "other": pet}}, now)
        for wait in range(2, 24, 2):
            self.life.advance(now + wait)
            doing = self.app.t["CurrentActivity"][pet]
            if doing and doing["startSecond"] > now:
                if doing["action"] == step["praisesIfItDid"]:
                    self.app.ask({"action": step["with"], "participants": {"doer": who, "other": pet}}, self.app.now + 1)
                    self.life.advance(self.app.now + 15)
                break
        self.life.advance(self.app.now + 16)  # nothing else follows at once, or it would seem to be for that
