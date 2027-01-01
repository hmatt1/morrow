"""How alive pets are: what .opencode/work/alive.md decided, as numbers over many lives.
It only looks, and nothing in a life depends on it."""

from __future__ import annotations

import json
from collections import Counter
from typing import Any

from .many import PLAIN, Measure, lived
from .numbers import DAY, HOUR, MINUTE
from .players import DATA, App, Player, habits, home_called
from .rules import day_of
from .stepper import Life, rules_of
from .world import WORLD

# What these numbers are about, by the names the samples have for it.
N: dict[str, str] = json.loads((DATA / "alive.json").read_text(encoding="utf-8"))


class Alive(Measure):
    """What is asked of one pet besides what it does all day."""

    def __init__(self, life: Life, player: Player, pet: int) -> None:
        self.player = player
        self.acted: list[tuple[int, str, Any]] = []  # when it began what, and with what
        self.bouts: list[list[int]] = []  # each sleep: when it began, how long it lasted, where
        self.awake_night = [0, 0]  # seconds of the dark half of the night, and how many of them it slept
        self.delights = 0
        self.was_delighted = False
        self.weak = Counter[str]()
        self.peaks: list[float] = []
        self.peak = 0.0
        self.answers: list[tuple[int, str]] = []  # the day on which a hand went up, and what it did
        self.nests: dict[int, int] = {}
        super().__init__(life, pet)

    def watch(self, life: Life) -> None:
        before = self.last
        super().watch(life)
        t, pet, now = self.t, self.pet, life.now
        if t["Death"][pet] is not None:
            return
        passed, levels, doing = now - before, t["StateLevels"][pet], t["CurrentActivity"][pet]
        second_of_day = (now + self.player.into_day) % DAY
        name = doing["action"] if doing else "nothing"
        asleep = bool(doing) and self.book[name]["dullsNoticing"] > 0.6  # a nap is none
        if second_of_day >= 22 * HOUR or second_of_day < 5 * HOUR:
            self.awake_night[0] += passed
            self.awake_night[1] += passed if asleep else 0
        if doing and doing["startSecond"] == now:
            about = doing["participants"].get("thing") or doing["participants"].get("other") or doing["participants"].get("place")
            self.acted.append((now, name, about))
            if doing.get("sign"):
                self.answers.append(((now + self.player.into_day) // DAY, name))
        if asleep:
            if not self.bouts or self.bouts[-1][3] != doing["serial"]:
                self.bouts.append([now, 0, life.world.place_of(pet), doing["serial"]])
            self.bouts[-1][1] = now - self.bouts[-1][0]
        glad = levels[N["delight"]] >= PLAIN
        self.delights += glad and not self.was_delighted
        self.was_delighted = glad
        stress = levels[N["stress"]]
        self.peak = max(self.peak, stress)
        if stress < 0.15 and self.peak > 0.0:
            if self.peak >= 0.25:
                self.peaks.append(self.peak)
            self.peak = 0.0
        frail = levels.get(N["hunger"], 0.0) >= 0.7 or levels[N["injury"]] >= 0.5 or levels[N["infection"]] >= 0.3
        self.weak["weak" if frail else "well"] += passed
        if doing and N["exertion"] in {e["signal"] for e in self.book[name]["emits"]}:
            self.weak["weak, about" if frail else "well, about"] += passed
        if now % DAY < passed:
            self.nests[now // DAY] = sum(k == N["nest"] for x in life.world.alive("Thing") if (k := t["ThingKind"][x]))

    # ---- What came of it ----

    def repeats(self) -> tuple[float, int]:
        """Of all it began awake, how much was the same with the same as one of the three before within an hour; and the most often it did
        one thing with one thing in any hour."""
        same = most = 0
        for i, (when, name, about) in enumerate(self.acted):
            same += any((name, about) == other[1:] and when - other[0] < HOUR for other in self.acted[max(0, i - 3) : i])
        hour: Counter[Any] = Counter()
        start = 0
        for when, name, about in self.acted:
            hour[name, about] += 1
            while self.acted[start][0] < when - HOUR:
                hour[self.acted[start][1:]] -= 1
                start += 1
            most = max(most, hour[name, about])
        return same / max(1, len(self.acted)), most

    def found(self, days: int) -> dict[str, float]:
        life, t, pet, player = self.life, self.t, self.pet, self.player
        owner = player.who[0] if player.who else None
        known = {key[0] for key in t["Impressions"][pet] if isinstance(key[0], int)}
        of_things = [(self.expects(N["comforting"], x), t["ThingKind"][x]) for x in known if x in t["ThingKind"]]
        best = max(of_things, default=(0.0, ""))
        same, most = self.repeats()
        whole = [b for b in self.bouts if b[1] >= 3 * HOUR]
        places = Counter(b[2] for b in whole)
        brought = self.begun[N["bringForComfort"]]
        seconds = max(1, self.seconds)
        hands = [name for day, name in self.answers if day >= days - 7]
        wanted = next((s["praisesIfItDid"] for v in player.habit["visits"] for s in v["does"] if s.get("praisesIfItDid")), None)
        learned = None
        if wanted:
            for day in range(3, days + 1):
                lately = [name for d, name in self.answers if day - 3 <= d < day]
                if len(lately) >= 4 and sum(name == wanted for name in lately) >= 0.6 * len(lately):
                    learned = day
                    break
        genes = life.rules.shown(t["Genome"][pet])
        friendly = {N["runToMeet"], N["snuggleUp"], N["tumble"], N["bringForComfort"]}
        mine = [(at, who) for at, who in player.came if who == owner and at > 7 * DAY]
        met = [any(at <= when <= at + 45 and name in friendly and about == who for when, name, about in self.acted) for at, who in mine]
        before = [when for when, name, _ in self.acted if name == N["lookOut"]]
        waited = [any(0 < at - when <= 75 * MINUTE for when in before) for at, _ in mine]
        row = {
            "stress, mean": self.levels[N["stress"]] / seconds,
            "stress at nothing": self.at_rest[N["stress"]] / seconds,
            "times upset a week": 7.0 * len(self.peaks) / days,
            "comfort, its player": self.expects(N["comforting"], owner) if owner else 0.0,
            "comfort, best thing": best[0],
            "fun, its player": self.expects(N["fun"], owner) if owner else 0.0,
            "brought for comfort": float(brought),
            "nervous gene": genes.get(N["stressReactivity"], 0.0),
            "begun a day": len(self.acted) / days,
            "sniffs a day": self.begun[N["investigate"]] / days,
            "the same again": same,
            "most of one in an hour": float(most),
            "delighted, share": self.plain[N["delight"]] / seconds,
            "delighted, times a day": self.delights / days,
            "hours asleep a day": sum(self.by_hour) / HOUR / days,
            "asleep 22 to 5": self.awake_night[1] / max(1, self.awake_night[0]),
            "long sleeps a day": len(whole) / days,
            "sleeps in its place": max(places.values(), default=0) / max(1, sum(places.values())),
            "about when weak": self.weak["weak, about"] / max(1, self.weak["weak"]),
            "about when well": self.weak["well, about"] / max(1, self.weak["well"]),
            "greets its player": sum(met) / max(1, len(met)),
            "waited for them": sum(waited) / max(1, len(waited)),
            "looks out, hours a day": self.awake[N["lookOut"]] / HOUR / days,
            "nests at the end": float(self.nests.get(max(self.nests, default=0), 0)),
            "things at the end": float(len(life.world.alive("Thing"))),
            "ill of what can kill": float(any(self.kills(i) for i, _ in self.ill)),
            "ill of distress": float(any(i == N["distress"] for i, _ in self.ill)),
            "died": float(t["Death"][pet] is not None),
        }
        if wanted:
            row["trick, day it was there"] = float(learned) if learned is not None else float("nan")
            row["trick, of the last answers"] = sum(name == wanted for name in hands) / max(1, len(hands))
        return row


def one_alive(job: dict[str, Any]) -> dict[str, float]:
    rules = rules_of()
    start = {**habits()["start"], "createdAt": day_of(job["date"]) * DAY + 8 * HOUR, **home_called(rules, job.get("home"))}
    app = App.begin(rules, job["seed"], start, 1, Player.helpers(job["player"]))
    player = Player(app, job["player"], job["seed"])
    alive = Alive(app.life, player, app.pets()[0])
    player.live(job["days"])
    row = alive.found(job["days"])
    row["seconds"] = float(alive.seconds)
    row["acts"] = dict(alive.awake)  # type: ignore[assignment]
    row["answers"] = Counter(name for _, name in alive.answers)  # type: ignore[assignment]
    row["byHour"] = list(alive.by_hour)  # type: ignore[assignment]
    row["steps a day"] = app.life.steps / job["days"]
    row["minutes of a player a day"] = player.spent / MINUTE / job["days"]
    return row


def middle(values: list[float]) -> tuple[float, float, float]:
    """A tenth of the way up, the middle, and nine tenths."""
    good = sorted(v for v in values if v == v)
    return tuple(good[min(len(good) - 1, int(share * len(good)))] for share in (0.1, 0.5, 0.9)) if good else (float("nan"),) * 3


def run_alive(players: list[str], lives: int, days: int, threads: int, date: str, seed: int, home: str | None = None) -> None:
    jobs = [{"player": p, "seed": seed + n, "days": days, "date": date, "home": home} for p in players for n in range(lives)]
    rows = list(lived(jobs, threads, one_alive))
    by = {p: [row for job, row in zip(jobs, rows) if job["player"] == p] for p in players}
    print(f"{days} days from {date}, {lives} lives each: a tenth, the middle, nine tenths\n")
    print(f"{'':28}" + "".join(f"{p:>22}" for p in players))
    names = [
        name
        for name in dict.fromkeys(n for row in rows for n in row)
        if name not in ("acts", "answers", "byHour", "seconds", "nervous gene")
    ]
    for name in names:
        cells = []
        for p in players:
            values = [row[name] for row in by[p] if name in row]
            missing = sum(v != v for v in values)
            low, mid, high = middle(values)
            cells.append("" if not values else f"{low:.2f} {mid:.2f} {high:.2f}" + (f" ({missing} never)" if missing else ""))
        print(f"{name:28}" + "".join(f"{cell:>22}" for cell in cells))
    for p in players:
        half = sorted(by[p], key=lambda row: row["nervous gene"])
        calm, nervous = half[: len(half) // 2], half[len(half) // 2 :]
        if calm:
            told = [sum(row["stress, mean"] for row in some) / len(some) for some in (calm, nervous)]
            print(f"\n{p}: stress of the calm half {told[0]:.3f}, of the nervous half {told[1]:.3f}")
        total = sum(row["seconds"] for row in by[p])
        acts: Counter[str] = Counter()
        for row in by[p]:
            acts.update(row["acts"])  # type: ignore[arg-type]
        print("  its time: " + ", ".join(f"{a.split('_')[-1]} {s / total:.1%}" for a, s in acts.most_common(24)))
        hours = [sum(row["byHour"][h] for row in by[p]) / total * 24 for h in range(24)]  # type: ignore[index]
        tried: Counter[str] = Counter()
        for row in by[p]:
            tried.update(row["answers"])  # type: ignore[arg-type]
        if tried:
            print("  to a hand: " + ", ".join(f"{a.split('_')[-1]} {c / sum(tried.values()):.0%}" for a, c in tried.most_common(8)))
        print("  asleep by the hour: " + " ".join(f"{share:.0%}".rstrip("%") for share in hours))


__all__ = ["WORLD", "run_alive"]
