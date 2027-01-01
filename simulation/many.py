"""Many lives at once: how the promises of docs/NUMBERS.md do, what pets spend their days on, and how often stories come about."""

from __future__ import annotations

import json
import os
import time
from collections import Counter
from collections.abc import Callable, Iterable
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from typing import Any

from .numbers import DAY, HOUR
from .players import DATA, App, Player, habits
from .rules import Look, day_of
from .stepper import Life, rules_of
from .stories import NotBuilt, handle_for, names_of, tell
from .world import WORLD

PLAIN = 0.4  # from how much of it on a visible state counts as plain to see, as in tools/tests/test_days.py


@lru_cache(maxsize=1)
def promises() -> dict[str, Any]:
    return json.loads((DATA / "promises.json").read_text(encoding="utf-8"))


class Measure:
    """Watches one pet and keeps what is asked of a life afterwards. It only looks."""

    def __init__(self, life: Life, pet: int) -> None:
        self.life, self.book, self.t, self.pet = life, life.rules.book, life.world.t, pet
        self.last = life.now
        self.awake: Counter[str] = Counter()  # seconds of each action
        self.by_hour = [0.0] * 24  # seconds asleep by the hour of the day
        self.visible = [s["@name"] for s in self.book.all("StateDefinition") if s["visible"] and s["describes"] == "Creature"]
        self.levels: Counter[str] = Counter()  # seconds x level
        self.plain: Counter[str] = Counter()  # seconds in which it could be seen plainly
        self.at_rest: Counter[str] = Counter()  # seconds at nothing at all
        self.seconds = 0
        self.ill: list[tuple[str, int]] = []
        self.hourly: dict[int, dict[str, float]] = {}
        self.begun: Counter[str] = Counter()
        self.failed = 0
        life.watchers.append(self.watch)

    def watch(self, life: Life) -> None:
        now, t, pet = life.now, self.t, self.pet
        passed, self.last = now - self.last, now
        if t["Death"][pet] is not None:
            return
        self.seconds += passed
        for name, level in t["StateLevels"][pet].items():
            self.levels[name] += level * passed
            if level >= PLAIN:
                self.plain[name] += passed
            if level <= 0.0:
                self.at_rest[name] += passed
        doing = t["CurrentActivity"][pet]
        name = doing["action"] if doing else "nothing"
        self.awake[name] += passed
        if doing and self.book[name]["dullsNoticing"]:
            self.by_hour[(t["Origin"][WORLD]["createdAt"] + now) % DAY // HOUR] += passed
        for one in reversed(t["Occurrences"][WORLD].values()):
            if one["second"] < now:
                break
            if one["participants"].get("doer") == pet:
                self.begun[one["event"]] += 1
                self.failed += one["outcome"] == "Failed"
        for key, _ in t["Ailments"][pet].items():
            if key not in self.ill:
                self.ill.append(key)
        if now % HOUR == 0:
            self.hourly[now] = dict(t["StateLevels"][pet])

    # ---- What came of it ----

    def expects(self, dimension: str, of: Any) -> float:
        now = self.life.now
        return Look(self.life.rules, handle_for(self.life, "System_Deciding", now), now).expects(
            self.pet, self.life.rules.dimensions[dimension], of
        )

    def kills(self, illness: str) -> bool:
        return self.book[illness]["fatalAfterHours"] is not None


def one_life(job: dict[str, Any]) -> dict[str, Any]:
    """Lives one life and says what is asked of it."""
    rules = rules_of()
    start = {**habits()["start"], "createdAt": day_of(job["date"]) * DAY + 8 * HOUR}
    if job.get("home"):
        kind = next(h for h in rules.book.all("HomeKindDefinition") if h["@name"].lower().endswith("_" + job["home"].lower()))
        start |= {"home": kind["@name"], "in": kind["opensWith"][0]}
    app = App.begin(rules, job["seed"], start, job.get("pets", 1), Player.helpers(job["player"]))
    player = Player(app, job["player"], job["seed"])
    measures = [Measure(app.life, pet) for pet in app.pets()]
    t, checks, came = app.t, job.get("checks", ()), {}
    pet, m = measures[0].pet, measures[0]

    def at_end_of(day: int) -> None:
        for number, check in enumerate(checks):
            if check.get("onDay") != day:
                continue
            if "expects" in check:
                level = m.expects(check["expects"], player.who[0])
                came[number] = level > 0.0 if check["above"] else level < 0.0
            else:
                name = check.get("shows") or check["hides"]
                seen = []
                for hour in range(check["hour"], check.get("toHour", check["hour"]) + 1):
                    second = day * DAY - player.into_day + hour * HOUR
                    seen.append(m.hourly[min(m.hourly, key=lambda s, second=second: abs(s - second))].get(name, 0.0))
                came[number] = (max(seen) >= PLAIN) == ("shows" in check)

    player.live(job["days"], at_end_of)
    death = t["Death"][pet]
    for number, check in enumerate(checks):
        fatal = [second for illness, second in m.ill if m.kills(illness)]
        if "neverIll" in check:
            came[number] = not fatal and death is None
        elif "isIll" in check:
            came[number] = any((second + player.into_day) // DAY <= check["byDay"] for second in fatal)
        elif "alive" in check:
            came[number] = death is None
        elif "dies" in check:
            came[number] = death is not None and check["fromDay"] <= (death["second"] + player.into_day) // DAY <= check["byDay"]
        elif "grows" in check:
            came[number] = t["TraitLevels"][pet][check["grows"]] > rules.book[check["grows"]]["startingLevel"]
        came.setdefault(number, False)
    owner = player.who[0] if player.who else None
    everybody = []
    for one in measures:
        who = one.pet
        known = t["Impressions"][who]
        cues = {key[0] for key in known if isinstance(key[0], int)}
        best = {d: max(((one.expects(d, cue), cue) for cue in cues), default=(0.0, 0)) for d in rules.dimensions}
        kind = {d: t["ThingKind"].get(cue) or app.life.world.classes.get(cue, "nobody") for d, (_, cue) in best.items()}
        everybody.append(
            {
                "seconds": one.seconds,
                "acts": dict(one.awake),
                "begun": dict(one.begun),
                "failed": one.failed,
                "byHour": one.by_hour,
                "mean": {name: total / max(1, one.seconds) for name, total in one.levels.items()},
                "plain": {name: total / max(1, one.seconds) for name, total in one.plain.items()},
                "atRest": {name: total / max(1, one.seconds) for name, total in one.at_rest.items()},
                "ill": [(illness, second) for illness, second in one.ill],
                "traits": dict(t["TraitLevels"][who]),
                "genes": dict(rules.shown(t["Genome"][who])),
                "ofOwner": {d: one.expects(d, owner) for d in rules.dimensions} if owner else {},
                "best": {d: (round(best[d][0], 3), kind[d]) for d in best},
                "died": t["Death"][who],
            }
        )
    return {
        "job": {k: job[k] for k in ("player", "seed", "date", "days")},
        "came": [came[number] for number in range(len(checks))],
        "pets": everybody,
        "steps": app.life.steps,
        "things": len(app.life.world.alive("Thing")),
        "ever": len(app.life.world.ids("Thing")),
    }


def lived(jobs: list[dict[str, Any]], threads: int, does: Callable[[dict[str, Any]], Any] = one_life) -> Iterable[Any]:
    """Each in a process of its own, one for each thread there is. What comes of one never depends on the others."""
    rules_of()  # so that the book is made ready once and not by all of them
    with ProcessPoolExecutor(threads or min(6, max(1, (os.cpu_count() or 2) - 2))) as pool:
        yield from pool.map(does, jobs, chunksize=1)


# ---- The promises ----


def run_lives(players: list[str] | None, lives: int, days: int, threads: int, date: str, seed: int, home: str | None, pets: int) -> None:
    began = time.perf_counter()
    if players:
        jobs = [
            {"player": p, "seed": seed + n, "days": days, "date": date, "home": home, "pets": pets} for p in players for n in range(lives)
        ]
        found = list(lived(jobs, threads))
        for player in players:
            how_they_lived(player, [pet for one in found if one["job"]["player"] == player for pet in one["pets"]])
    else:
        keep_promises(lives, threads, seed)
    print(f"({time.perf_counter() - began:.0f} seconds)")


def keep_promises(lives: int, threads: int, seed: int) -> None:
    all_of_them, jobs, whose = promises(), [], []
    for number, one in enumerate(all_of_them["promises"]):
        for season in one["seasons"]:
            for n in range(lives):
                date = all_of_them["seasons"][season]
                jobs.append({"player": one["player"], "seed": seed + n, "days": one["days"], "date": date, "checks": one["checks"]})
                whose.append((number, season))
    found: dict[tuple[int, str], list[dict[str, Any]]] = {}
    for key, life in zip(whose, lived(jobs, threads)):
        found.setdefault(key, []).append(life)
    print(f"The promises of docs/NUMBERS.md, each with {lives} lives:\n")
    for (number, season), several in found.items():
        one = all_of_them["promises"][number]
        kept = sum(all(life["came"]) for life in several)
        print(f"{kept:4} of {len(several)}  {one['says']} ({one['player']}, {season})")
        if kept < len(several):
            for which, check in enumerate(one["checks"]):
                came = sum(life["came"][which] for life in several)
                print(f"           {came:4} {' '.join(f'{k} {v}' for k, v in check.items())}")


def how_they_lived(player: str, pets: list[dict[str, Any]]) -> None:
    """What the pets of one player did all day, how they were and what became of them."""
    book, n = rules_of().book, len(pets)

    def mean(of: Callable[[dict[str, Any]], float]) -> float:
        return sum(of(pet) for pet in pets) / n

    print(f"\n{player}: {habits()['players'][player]['summary']} ({n} lives)")
    acts = sorted(
        {name for pet in pets for name in pet["acts"]}, key=lambda a: -mean(lambda pet, a=a: pet["acts"].get(a, 0) / max(1, pet["seconds"]))
    )
    print(
        "  its time: "
        + ", ".join(f"{a.split('_')[-1]} {mean(lambda p, a=a: p['acts'].get(a, 0) / max(1, p['seconds'])):.0%}" for a in acts[:12])
    )
    begun = Counter(
        {a: mean(lambda p, a=a: p["begun"].get(a, 0) / max(1, p["seconds"] / DAY)) for a in {a for p in pets for a in p["begun"]}}
    )
    print("  a day it begins: " + ", ".join(f"{a.split('_')[-1]} {times:.1f}" for a, times in begun.most_common(12)))
    hours = [mean(lambda p, h=h: p["byHour"][h] / max(1, p["seconds"] / DAY) / HOUR) for h in range(24)]
    print("  asleep by the hour: " + " ".join(f"{share:.0%}".rstrip("%") for share in hours) + f"  ({sum(hours):.1f} hours a day)")
    for name in sorted({s for p in pets for s in p["mean"]}):
        row = [mean(lambda p, name=name, key=key: p[key].get(name, 0.0)) for key in ("mean", "plain", "atRest")]
        if book[name]["visible"]:
            print(f"  {name.split('_')[-1]:12} on average {row[0]:.2f}, plain to see {row[1]:.0%} of the time, at nothing {row[2]:.0%}")
    ill = Counter(illness for p in pets for illness in {i for i, _ in p["ill"]})
    print("  ill at some time: " + (", ".join(f"{i.split('_')[-1]} {c} of {n}" for i, c in ill.most_common()) or "nobody"))
    died = [p["died"] for p in pets if p["died"]]
    print(f"  died: {len(died)} of {n}" + (f", {sum(1 for d in died if d.get('ofOldAge'))} of old age" if died else ""))
    for d in sorted(pets[0]["ofOwner"]):
        best = Counter(p["best"][d][1].split("_")[-1] for p in pets).most_common(2)
        level, top = mean(lambda p, d=d: p["ofOwner"][d]), mean(lambda p, d=d: p["best"][d][0])
        print(
            f"  {d.split('_')[-1]:12} expects {level:+.2f} of its player, most ({top:+.2f}) of {' or '.join(f'{k} ({c})' for k, c in best)}"
        )
    print(
        "  grew: "
        + ", ".join(f"{name.split('_')[-1]} {mean(lambda p, name=name: p['traits'][name]):.2f}" for name in sorted(pets[0]["traits"]))
    )


# ---- Stories ----


def one_story(job: dict[str, Any]) -> dict[str, bool] | str:
    try:
        return tell(job["story"], job["seed"])
    except (NotBuilt, NotImplementedError) as why:
        return str(why)


def run_stories(names: list[str], seeds: int, threads: int) -> None:
    jobs = [{"story": name, "seed": seed} for name in names or names_of() for seed in range(1, seeds + 1)]
    several: list[Any] = []
    waiting = {}
    for job, came in zip(jobs, lived(jobs, threads, one_story)):
        several = [*several, came] if job["seed"] > 1 else [came]
        if len(several) < seeds:
            continue
        name = job["story"]
        if isinstance(several[0], str):
            waiting[name] = several[0]
            continue
        print(f"\n{name}")
        for claim in several[0]:
            came = sum(one[claim] for one in several)
            sure = "" if "in some life" in claim or came == len(several) else "   <- this should always be so"
            never = "   <- this never happened" if "in some life" in claim and not came else ""
            print(f"  {came:4} of {len(several)}  {claim}{sure}{never}", flush=True)
    if waiting:
        print("\nCan't be lived yet:")
        for name, why in waiting.items():
            print(f"  {name}: {why}")
