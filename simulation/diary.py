"""The diary of a pet: what happened to it on a day and how that showed, in a few plain words.

It is made from what took place (occurrences), from what could be seen on the pet while it did (visible states, warning signs) and from how
old it is. It never says a number and never asks what a pet expects of anybody. What it says is in `data/texts.json`, and whatever has no
text there is told by its own words in the ontology. It only looks: a life is the same with a diary and without.
"""

from __future__ import annotations

import json
import math
from collections import Counter, deque
from datetime import date
from functools import lru_cache
from pathlib import Path
from typing import Any

from .marks import Marks
from .numbers import DAY, HOUR, drawn
from .rules import date_of, seconds_in
from .stepper import Life
from .world import WORLD

TEXTS = Path(__file__).resolve().parent / "data" / "texts.json"
SEEN = 0.35  # a gesture that is less than this isn't plain to see
WORTH_TELLING = 1.0
ORDINARY = Path(__file__).resolve().parent / "data" / "ordinary.json"
CHANGED = 0.12  # how far something has to change, while it can be seen, for somebody to notice


@lru_cache(maxsize=1)
def texts() -> dict[str, Any]:
    return json.loads(TEXTS.read_text(encoding="utf-8"))


@lru_cache(maxsize=1)
def ordinary() -> dict[str, dict[str, float]]:
    """By home kind: how often a week anybody at all does something there. `morrow ordinary` measures it."""
    return json.loads(ORDINARY.read_text(encoding="utf-8")) if ORDINARY.exists() else {}


class Diary:
    """Watches one pet and writes down each day as it ends."""

    def __init__(self, life: Life, pet: int, lines: int = 6) -> None:
        self.life, self.book, self.t, self.pet, self.most = life, life.rules.book, life.world.t, pet, lines
        self.says = texts()
        self.visible = [s["@name"] for s in self.book.all("StateDefinition") if s["visible"] and s["describes"] == "Creature"]
        self.days: list[tuple[str, list[str]]] = []
        self.sorts: list[list[str]] = []  # by day, what sort of thing each line tells: to see how often there is something new
        self.marks: list[str] = []  # what is only true of this one, as it was told
        self.reached: set[int] = set()  # the happenings of which something has got to it, by serial
        self.events: list[dict[str, Any]] = []  # what took place today that is worth a thought
        self.signs: list[tuple[int, str]] = []  # what else there was to see today: when, and what
        self.noted: deque[int] = deque(maxlen=400)
        self.levels: dict[str, float] = {}
        self.began: dict[int, dict[str, float]] = {}  # how it looked as something began, by its serial
        self.showed: Counter[str] = Counter()
        self.ever: Counter[tuple[Any, ...]] = Counter()
        self.did: Counter[str] = Counter()  # this week, by what it was
        self.tricks: Counter[str] = Counter()  # how often it did what as an answer to a hand
        self.slept: Counter[str] = Counter()  # and for how long in which place
        self.usual: dict[str, float] = {}  # for how many seconds of a day each can be seen on it lately
        self.said: deque[str] = deque(maxlen=60)
        self.ailing: set[tuple[str, int]] = set()
        self.told: dict[str, int] = {}
        self.stage: str | None = None
        self.lately: Counter[str] = Counter()  # how often a week it does what, by the last few weeks
        homes = self.t["HomeKind"]
        self.ordinary = ordinary().get(next((homes[home] for home in life.world.ids("Home")), ""), {})
        self.habit = Marks(self)
        self.company = False
        self.there: dict[int, int] = {}  # which caretakers are there, and since when
        self.came = False  # whether anybody has come today
        self.welcomes = 0
        self.waited: list[dict[str, Any]] = []  # today's looking out for somebody
        self.signs_given: dict[int, tuple[str, int]] = {}  # by what it did: the sign that was an answer to, and who gave it
        self.bed: str | None = None
        self.day = self.today()
        self.was_egg = self.is_egg()
        if self.was_egg:
            kind = self.t["PlaceKind"][life.world.place_of(pet)]
            self.signs.append((life.now or 0, self.one_of(self.says["egg"]["found"], **self.place_names(kind))))
        life.watchers.append(self.watch)
        self.watch(life)

    def today(self) -> int:
        origin, clock = self.t["Origin"][WORLD], self.t["Clock"][WORLD]
        return (origin["createdAt"] + (self.life.now or 0) + clock["localOffset"]) // DAY

    def is_egg(self) -> bool:
        return self.t["Hatching"][self.pet]["hatchedSecond"] is None

    # ---- Watching ----

    def watch(self, life: Life) -> None:
        if self.today() != self.day:
            self.close_day()
            self.day = self.today()
        now, pet = life.now, self.pet
        death = self.t["Death"][pet]
        if death is not None:
            if "died" not in self.told:
                self.told["died"] = now
                self.signs.append((now, self.one_of(self.says["died"]["old" if death.get("ofOldAge") else "ill"])))
            return
        levels = self.t["StateLevels"][pet]
        seen = {name: levels[name] for name in self.visible if name in levels}
        for name, level in seen.items():
            if level >= SEEN:
                self.showed[name] += now - self.last
        self.last = now
        for one in self.going_on():
            self.began.setdefault(one["serial"], seen)
            if one.get("sign"):
                self.signs_given[one["serial"]] = one["sign"], one["signer"]
        got = {one["signal"] for one in self.t["Exposures"][pet] if one["level"] > 0.05}
        for serial, one in self.t["HappeningsUnderWay"][WORLD].items():
            if serial not in self.reached and any(e["signal"] in got for e in self.book[one["happening"]]["emits"]):
                self.reached.add(serial)
        for who in self.life.world.ids("Caretaker"):
            since = self.t["Presence"][who]
            if since is not None and self.there.get(who) != since:
                self.there[who] = since
                self.somebody_came(who, now)
                self.habit.came = now
        for serial, one in reversed(self.t["Occurrences"][WORLD].items()):
            if one["second"] < now:
                break
            if serial not in self.noted:
                self.noted.append(serial)
                self.take_down(one, seen)
        self.habit.watch(now)
        self.look_for_signs(now)

    last = 0

    def going_on(self) -> list[dict[str, Any]]:
        t, world = self.t, self.life.world
        found = [t["CurrentActivity"][agent] for agent in (*world.alive("Creature"), *world.ids("Caretaker"))]
        found += [one for caretaker in world.ids("Caretaker") for one in t["Emergencies"][caretaker].values()]
        return [one for one in found if one] + list(t["HappeningsUnderWay"][WORLD].values())

    def take_down(self, one: dict[str, Any], seen: dict[str, float]) -> None:
        roles, me = one["participants"], self.pet
        before = self.began.pop(one["serial"], seen)
        a_part = me in (roles.get("doer"), roles.get("other"), *(roles.get("rivals") or ()))
        happening = self.book[one["event"]]["@class"] == "HappeningDefinition"
        if happening and self.is_egg():
            return  # an egg sees nothing of that
        here = self.life.world.place_of(me)
        if not a_part and not (happening and one.get("happensIn") in (None, here)):
            return
        if happening and not a_part and self.book[one["event"]]["emits"] and one["serial"] not in self.reached:
            return  # it was somewhere else, or nothing of it got in
        kinds = self.t["ThingKind"]
        felt = {name: seen.get(name, 0.0) - level for name, level in before.items() if name in seen}
        what = {**one, "felt": felt, "before": before, "after": seen, "thing": kinds.get(roles.get("thing")), "happening": happening}
        what["place"] = self.t["PlaceKind"].get(roles.get("place") or one.get("happensIn"))
        what["new"] = self.ever[self.sort_of(what)] == 0
        self.ever[self.sort_of(what)] += 1
        if self.looks_out(one):
            self.waited.append(what)
        self.events.append(what)
        part = self.part_of_day(one.get("startSecond") or one["second"])
        self.habit.took_place(what, part)
        other = roles.get("doer")
        self.company = self.company or (other in self.life.world.ids("Caretaker") and one["outcome"] != "Failed")

    def somebody_came(self, who: int, now: int) -> None:
        """Whoever it has been looking out for lately has come."""
        self.came = True
        waited = [one for one in self.waited if now - one["second"] < 1.5 * HOUR]
        if waited and who == self.life.world.ids("Caretaker")[0]:
            # Somebody who is waited for every day has read that often enough.
            self.welcomes += 1
            if drawn(self.t["Origin"][WORLD]["seed"], "diary", "waited", now) < 1.5 / self.welcomes:
                self.signs.append((now, self.one_of(self.says["together"]["waited and came"], **self.place_names(waited[-1]["place"]))))
            self.waited.clear()

    def place_names(self, kind: str | None) -> dict[str, str]:
        place = self.called(kind)
        return {"place": place, "where": self.says["where"].get(kind) or "in " + place}

    def sort_of(self, what: dict[str, Any]) -> tuple[Any, ...]:
        return what["event"], what["outcome"] in ("Completed", "Interrupted")

    def look_for_signs(self, now: int) -> None:
        for key, ailment in self.t["Ailments"][self.pet].items():
            if key not in self.ailing and ailment.get("endedSecond") is None:
                self.ailing.add(key)
                sign = self.book[self.book[ailment["illness"]]["warningSign"][0]]
                self.signs.append((now, f"{self.says['warned'].format(sees=sign['playerSees'])} {sign['playerHint']}"))
            elif key in self.ailing and ailment.get("endedSecond") is not None:
                self.ailing.discard(key)
                self.signs.append((now, self.one_of(self.says["well_again"])))
        hatched = self.t["Hatching"][self.pet]["hatchedSecond"]
        for stage in self.book.all("LifeStageDefinition"):
            if hatched is not None and stage["countsFrom"] == "Hatching" and now - hatched >= seconds_in(stage["startsAtDay"]):
                ends = stage["endsAtDay"]
                if (ends is None or now - hatched < seconds_in(ends)) and stage["@name"] != self.stage:
                    first, self.stage = self.stage is None and self.was_egg, stage["@name"]
                    says = self.says["egg"]["hatches"] if first else self.says["grown"].get(stage["@name"], [stage["summary"]])
                    self.signs.append((now, self.one_of(says)))
        if self.t["LastDays"][self.pet]["nearSecond"] is not None and "near" not in self.told:
            self.told["near"] = now
            sign = self.book[self.life.rules.old_age[self.t["CreatureKind"][self.pet]]["warningSign"][0]]
            self.signs.append((now, f"{sign['playerSees']} {sign['playerHint']}"))
        for trait in self.book.all("TraitDefinition"):
            self.look_at_trait(trait, now)

    def look_at_trait(self, trait: dict[str, Any], now: int) -> None:
        """What it has become is told once, when it has plainly gone one way from where everybody starts."""
        level = self.t["TraitLevels"][self.pet].get(trait["@name"])
        if level is None:
            return
        far = level - trait["startingLevel"]
        for way, text in (("up", trait["playerSees"] or trait["playerSeesHigh"]), ("down", trait["playerSeesLow"])):
            key = f"{trait['@name']} {way}"
            if text and (far if way == "up" else -far) >= 0.2 and key not in self.told:
                self.told[key] = now
                self.signs.append((now, text))

    # ---- Writing ----

    def one_of(self, options: list[str], **names: str) -> str:
        """One of several ways to say something, if possible one that wasn't used lately."""
        if not options:
            return ""
        seed = self.t["Origin"][WORLD]["seed"]
        fresh = [text for text in options if text not in self.said] or options
        text = fresh[int(drawn(seed, "diary", self.life.now, len(self.said), *options[:1]) * len(fresh))]
        self.said.append(text)
        return self.fill(text, **names)

    def name_of(self, eid: int | None, you: str = "you") -> str:
        if eid is None:
            return "nobody"
        if self.life.world.classes[eid] == "Caretaker":
            return you if eid == self.life.world.ids("Caretaker")[0] else "somebody else"
        if self.life.world.classes[eid] == "Outsider":  # a guest is called what it was when it was last here
            return ((self.t["LastSeen"][eid] or {}).get("lastSeen") or {}).get("nameShown") or "another"
        return self.t["PetName"].get(eid) or ("somebody" if eid == self.pet else "another")

    def called(self, kind: str | None) -> str:
        if kind is None:
            return "something"
        return self.says["names"].get(kind) or "the " + kind.split("_", 1)[-1].lower()

    def fill(self, text: str, large: bool = True, **names: str) -> str:
        names = {"pet": self.name_of(self.pet), **names}
        for key, value in names.items():
            text = text.replace("{" + key + "}", value)
        # Whatever a sentence begins with is written large.
        out = []
        for letter in text:
            out.append(letter.upper() if large and letter.isalpha() else letter)
            large = letter in ".!?" or (large and not letter.isalpha())
        return "".join(out)

    def tell(self, what: dict[str, Any]) -> str:
        roles, event = what["participants"], self.book[what["event"]]
        doer, other = roles.get("doer"), roles.get("other")
        if what["happening"]:
            return self.one_of(self.says["happened"].get(what["event"], [event["summary"]]), **self.place_names(what["place"]))
        people = self.life.world.ids("Caretaker")
        # Whoever does something is told of as the one who does it, and whoever says no as the one who says it. What two do together is told
        # from its own side.
        me = doer if doer not in people and event["@name"] not in self.says["both"] else self.pet
        if what["outcome"] == "Declined" and other is not None:
            me = other
        whom = other if doer == me else doer
        names = {
            "pet": self.name_of(me),
            "other": self.name_of(whom),
            "has": "have" if whom == people[0] else "has",
            "is": "are" if whom == people[0] else "is",
            "others": "your" if whom == people[0] else f"{self.name_of(whom)}'s",
            "whom": self.name_of(whom),
            "who": "you" if doer == people[0] else "others",
            "whose": "your" if doer == people[0] else "somebody's",
            "thing": self.called(what["thing"]),
            "thing_bare": self.called(what["thing"]).split(" ", 1)[-1],
            "was": "were" if what["thing"] in self.says["many"] else "was",
            "it_can": "they can" if what["thing"] in self.says["many"] else "it can",
            "far": self.called(what["place"]),
            **self.place_names(what["place"]),
        }
        names["spot"] = self.says["spots"].get(self.signs_given.get(what["serial"], ("", 0))[0]) or "one spot"
        sort = {"Failed": "missed", "Declined": "declined"}.get(what["outcome"], "did")
        if sort == "did" and doer == self.pet and (told := self.as_an_answer(what, names)):
            return told
        options = self.says[sort].get(what["event"]) or self.says[sort].get("any") or [event["summary"]]
        if sort == "did" and not what["new"]:
            options = [*options, *self.says["did before"].get(what["event"], ())]
        if me != self.pet:  # a line without a name would be read as being about its own
            options = [text for text in options if "{pet}" in text] or options
        text = self.one_of(options, **names)
        if sort == "did" and me == self.pet and (reaction := self.reaction(what, names)):
            text = f"{text} {reaction}"
        return text

    def looks_out(self, one: dict[str, Any]) -> bool:
        """Whether something is looking out for somebody: what hopes to meet them in a place."""
        return one["participants"].get("doer") == self.pet and one["event"] in self.says["looking out"]

    def as_an_answer(self, what: dict[str, Any], names: dict[str, str]) -> str | None:
        """What it did because somebody raised a hand, if that is its trick: something it has answered with at least as often as not."""
        sign = self.signs_given.pop(what["serial"], None)
        if sign is None or sign[1] != self.life.world.ids("Caretaker")[0]:
            return None
        kind = self.says["together"].get(f"trick {what['event']}")
        if kind is None:
            return None
        self.tricks[what["event"]] += 1
        return self.one_of(kind["first"] if self.tricks[what["event"]] == 1 else kind["again"], **names)

    def reaction(self, what: dict[str, Any], names: dict[str, str]) -> str:
        """How it took that, if anything about it changed while it could be seen."""
        most, said = CHANGED, ""
        for name, far in what["felt"].items():
            if abs(far) > most and self.is_telling(what, name):
                most, said = abs(far), (name, self.says["felt"][name]["up" if far > 0 else "down"])
        return self.one_of(said[1], **names) if said else ""

    def is_telling(self, what: dict[str, Any], name: str) -> bool:
        """Whether a change in how it is could be seen, and is anything to speak of: that it was less tired after sleeping isn't."""
        plain = max(what["before"].get(name, 0.0), what["after"].get(name, 0.0)) >= SEEN
        return plain and bool(self.says["felt"].get(name, {}).get("up" if what["felt"][name] > 0 else "down"))

    def worth(self, what: dict[str, Any]) -> float:
        """How much something is worth telling: what is new, what is rare, what others had a part in and what it felt."""
        often = self.ever[self.sort_of(what)]
        worth = 3.0 if what["new"] else 1.6 / (1.0 + often / 6.0)
        worth += self.says["weight"].get(what["event"], 0.0)
        if what["participants"].get("doer") == self.pet:
            worth += 0.8 * self.its_own(what["event"])
        if sum(text in self.said for text in self.says["did"].get(what["event"], ())) == len(self.says["did"].get(what["event"], ())):
            worth -= 0.6  # everything there is to say about it has been said lately
        if what["participants"].get("other") is not None:
            worth += 0.5
        felt = max((abs(far) for name, far in what["felt"].items() if self.is_telling(what, name)), default=0.0)
        worth += 2.5 * felt if felt > CHANGED else 0.0
        if what["outcome"] in ("Failed", "Declined"):
            worth *= 0.5
        return worth + 0.5 * drawn(self.t["Origin"][WORLD]["seed"], "diary", what["serial"])

    def its_own(self, event: str) -> float:
        """How much more than others it does that, in doublings: below 0 when it is less. What others do is known by country."""
        if event not in self.ordinary or not self.lately:
            return 0.0
        return max(-1.0, min(1.5, math.log2((self.lately[event] + 3.0) / (self.ordinary[event] + 3.0))))

    def hour_of(self, second: int) -> int:
        origin, clock = self.t["Origin"][WORLD], self.t["Clock"][WORLD]
        return (origin["createdAt"] + clock["localOffset"] + second) % DAY // HOUR

    def part_of_day(self, second: int) -> str:
        return next(name for until, name in self.says["parts"] if self.hour_of(second) < until)

    def close_day(self) -> None:
        """Writes down a day that is over: the few things worth it, in the order they came. A day with little in it is a short one."""
        people, chosen = self.life.world.ids("Caretaker"), []
        visited: set[str] = set()
        room = self.most - min(3, len(self.signs))
        for what in sorted(self.events, key=self.worth, reverse=True):
            if len(chosen) >= room or (len(chosen) >= (2 if len(self.days) < 14 else 1) and self.worth(what) < WORTH_TELLING):
                break
            if what["participants"].get("doer") in people:
                # Of all that somebody did on one visit the best is enough.
                part = self.part_of_day(what["second"])
                if part in visited:
                    continue
                visited.add(part)
            elif any(one["event"] == what["event"] for one in chosen):
                continue
            chosen.append(what)
        origin, clock = self.t["Origin"][WORLD], self.t["Clock"][WORLD]
        midnight = self.day * DAY - origin["createdAt"] - clock["localOffset"]
        lines = [(max(midnight, what.get("startSecond") or what["second"]), self.tell(what)) for what in chosen] + self.signs
        sorts = [" ".join(str(what[key]) for key in ("event", "outcome", "thing", "new")) for what in chosen]
        sorts += [f"sign {text}" for _, text in self.signs]
        # How it was is only worth a word when that isn't how it usually is.
        unusual = {name: seconds / (HOUR + self.usual.get(name, 0.0)) for name, seconds in self.showed.items() if seconds >= 3 * HOUR}
        for name in sorted(unusual, key=lambda name: -unusual[name])[:1]:
            if unusual[name] > 1.6 and len(lines) < self.most and name in self.says["shows"] and "died" not in self.told:
                lines.append((self.life.now, self.one_of(self.says["shows"][name])))
        for name in {*self.usual, *self.showed}:
            self.usual[name] = 0.8 * self.usual.get(name, 0.0) + 0.2 * self.showed[name]
        written, part = [], ""
        for second, text in sorted(lines, key=lambda line: line[0]):
            now = self.part_of_day(min(second, (self.life.now or 0) - 1))
            written.append(f"{now}: {text}" if now != part else text)
            part = now
        egg = self.is_egg()
        if egg and not written:
            written.append(self.one_of(self.says["egg"]["waits"]))
        if not egg and not chosen and not self.signs and "died" not in self.told:
            written.append(self.one_of(self.says["quiet"]))
        if not egg and not self.company and people and "died" not in self.told:
            waited = self.says["together"]["waited in vain"] if self.waited else None
            names = self.place_names(self.waited[-1]["place"]) if self.waited else {}
            written.append(self.one_of(waited or self.says["nobody_came"], **names))
        if "died" not in self.told and not egg:
            weekly = self.habits()
            own = self.habit.new_one(self.day)
            written += [own] if own else weekly
            sorts += [f"mark {own}"] if own else []
        if written:
            self.days.append((date_of(self.day).isoformat(), written))
            self.sorts.append(sorts)
        self.events, self.signs, self.company, self.came = [], [], False, False
        self.waited.clear()
        self.showed.clear()

    def habits(self) -> list[str]:
        """Once a week, what one only sees over several days: what it did most, where it sleeps, and what there is a lot of by now."""
        for what in self.events:
            if what["participants"].get("doer") != self.pet or what.get("startSecond") is None:
                continue
            lasted = what["second"] - what["startSecond"]
            if self.book[what["event"]].get("dullsNoticing"):
                self.slept[what["place"]] += lasted
            else:
                self.did[what["event"]] += 1
        if len(self.days) % 7 != 6:
            return []
        found, says = [], self.says["habits"]
        for event in {*self.lately, *self.did}:
            self.lately[event] = 0.5 * self.lately[event] + 0.5 * self.did[event] if self.lately[event] else self.did[event]
        # Not what it did most, as that is much the same for everybody, but what it did more than others do.
        by_own = sorted((event for event in says["most"] if self.did[event] >= 5), key=lambda e: (-self.its_own(e), e))
        mostly = by_own[0] if by_own and self.its_own(by_own[0]) >= 0.25 else None
        if mostly:
            found.append(self.one_of(says["most"][mostly]))
        total = sum(self.slept.values())
        for bed, seconds in self.slept.most_common(1):
            if seconds > 0.7 * total and bed != self.bed:
                names = self.place_names(bed)
                if self.bed is None:
                    found.append(self.one_of(says["slept_in"], **names))
                else:
                    before = self.place_names(self.bed)
                    found.append(
                        self.one_of(says["moved"], before=before["where"], before_bare=before["place"], bare=names["place"], **names)
                    )
                self.bed = bed
        kinds = Counter(self.t["ThingKind"][thing] for thing in self.life.world.alive("Thing"))
        for kind, lots in says["lots"].items():
            if kinds[kind] >= 6:
                found.append(self.one_of(lots))
        self.did.clear()
        self.slept.clear()
        return found[:2]

    def heading(self, number: int) -> str:
        one = date.fromisoformat(self.days[number][0])
        return f"Day {number + 1}, {one.strftime('%A')}, {one.strftime('%B')} {one.day}"

    def text(self) -> str:
        """All of it so far."""
        name, out = self.name_of(self.pet), []
        for number in range(len(self.days)):
            lines = self.days[number][1]
            out.append(self.heading(number))
            out += [f"  {line}" for line in lines]
            out.append("")
        return f"{name}'s diary\n\n" + "\n".join(out)
