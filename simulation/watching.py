"""Whether lives are worth watching, by what can be read of them and nothing else.

`morrow apart` asks a blind reader. It is given one week each of two diaries and then another week of one of them, without names, and
says whose that is. The two live in the same country under the same weather, and differ in one thing: in who looks after them, or in their
genes. The reader knows nothing of the game. It goes by which words a diary uses more than others do.

It also says how much two days of one life are alike, and how often a day has something in it that wasn't told for two weeks.
"""

from __future__ import annotations

import math
import re
from collections import Counter
from collections.abc import Iterable
from typing import Any

from .diary import Diary
from .many import lived
from .numbers import DAY, HOUR
from .players import App, Player, habits, home_called
from .rules import day_of
from .stepper import rules_of

WEEK = 7
Words = dict[str, float]


# ---- One life, as it is read ----


def one_diary(job: dict[str, Any]) -> dict[str, Any]:
    """A life by what its diary says: each day's lines, and of each what sort of thing it tells."""
    rules = rules_of()
    start = {**habits()["start"], "createdAt": day_of(job["date"]) * DAY + 8 * HOUR, **home_called(rules, job["home"])}
    app = App.begin(rules, job["seed"], {**start, "genes": job.get("genes")}, 1, Player.helpers(job["player"]))
    diary = Diary(app.life, app.pets()[0])
    Player(app, job["player"], job["seed"]).live(job["days"])
    weeks = max(1, job["days"] / WEEK)
    return {
        "did": {event[0]: times / weeks for event, times in diary.ever.items() if event[1]},
        "days": [lines for _, lines in diary.days],
        "sorts": [list(sorts) for sorts in diary.sorts],
        "marks": list(diary.marks),
    }


def words_of(lines: Iterable[str]) -> Counter[str]:
    """Words, and words that stand side by side. Nobody's name is among them, nor what time of day it was."""
    found: Counter[str] = Counter()
    names = {name.lower() for name in habits()["start"]["names"]}
    for line in lines:
        said = re.sub(r"^(At|In the) \w+: ", "", line).lower()
        words = [word for word in re.findall(r"[a-z']+", said) if word not in names]
        found.update(words)
        found.update(f"{one} {other}" for one, other in zip(words, words[1:]))
    return found


def weighed(words: Counter[str], rare: Words) -> Words:
    """How much each word says: more if it comes often here, and if it is seldom seen elsewhere."""
    found = {word: (1.0 + math.log(n)) * rare.get(word, 0.0) for word, n in words.items()}
    length = math.sqrt(math.fsum(x * x for x in found.values())) or 1.0
    return {word: x / length for word, x in found.items()}


def likeness(one: Words, other: Words) -> float:
    return math.fsum(x * other[word] for word, x in one.items() if word in other)


def rarity(texts: list[Counter[str]]) -> Words:
    seen = Counter(word for words in texts for word in words)
    return {word: math.log((1 + len(texts)) / (1 + n)) + 0.1 for word, n in seen.items()}


# ---- The reader ----


def told_apart(one: list[Words], other: list[Words]) -> list[bool]:
    """Of two lives, each as some weeks: for every week, whether the reader gives it to the right one after another week of each."""
    right = []
    for mine, theirs in ((one, other), (other, one)):
        for asked, week in enumerate(mine):
            for known in range(len(mine)):
                if known != asked:
                    right.append(likeness(week, mine[known]) > likeness(week, theirs[known]))
    return right


def weeks_of(life: dict[str, Any], first: int) -> list[Counter[str]]:
    days = life["days"]
    return [words_of(line for day in days[at : at + WEEK] for line in day) for at in range(first, len(days) - WEEK + 1, WEEK)]


def something_new(sorts: list[list[str]], first: int, back: int = 14) -> float:
    """In how many of the days there is something that wasn't told in the two weeks before."""
    days = range(first, len(sorts))
    return sum(any(sort not in {s for day in sorts[max(0, n - back) : n] for s in day} for sort in sorts[n]) for n in days) / max(
        1, len(days)
    )


def alike(days: list[Words]) -> float:
    """How much two days that follow each other have in common, on average. At 1 they say the same."""
    pairs = [likeness(one, other) for one, other in zip(days, days[1:])]
    return sum(pairs) / max(1, len(pairs))


def own_marks(lives: list[dict[str, Any]], worlds: list[int]) -> list[int]:
    """For each life how many of its marks hardly any of the others in the very same world have: at most one in four."""
    found = []
    for n, life in enumerate(lives):
        others = [set(one["marks"]) for at, one in enumerate(lives) if at != n and worlds[at] == worlds[n]]
        found.append(sum(sum(mark in one for one in others) <= len(others) / 4 for mark in set(life["marks"])))
    return found


# ---- Many of them ----


def read_all(worlds: int, days: int, threads: int, seed: int, players: list[str]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    """In each world the same genes with every one of the players, and as many other genes with the first of them."""
    kinds = [h["@name"].split("_", 1)[1].lower() for h in rules_of().book.all("HomeKindDefinition") if h["eggLiesIn"]]
    dates = ("2026-04-10", "2026-07-05", "2026-10-02", "2026-12-28")
    jobs = []
    for n in range(worlds):
        world = {"seed": seed + n, "home": kinds[(seed + n) % len(kinds)], "date": dates[(seed + n) % len(dates)], "days": days, "world": n}
        jobs += [{**world, "player": player, "genes": 0, "differs": "player"} for player in players]
        jobs += [{**world, "player": players[0], "genes": genes, "differs": "genes"} for genes in range(1, len(players))]
    return jobs, list(lived(jobs, threads, one_diary))


def run_apart(worlds: int, days: int, threads: int, seed: int, players: list[str]) -> None:
    first = WEEK  # the first week is that of a baby, and much the same for all
    jobs, lives = read_all(worlds, days, threads, seed, players)
    weeks = [weeks_of(life, first) for life in lives]
    rare = rarity([week for life in weeks for week in life])
    read = [[weighed(week, rare) for week in life] for life in weeks]
    print(f"{worlds} worlds, {days} days each, without the first week.")
    print(f"In each {len(players)} players with the same genes, and as many genes with {players[0]}.\n")
    for differs, says in (("player", "the same genes, other players"), ("genes", "the same player, other genes")):
        right: list[bool] = []
        by: dict[tuple[str, str], list[bool]] = {}
        for n in range(worlds):
            mine = [
                i
                for i, job in enumerate(jobs)
                if job["world"] == n and (job["differs"] == differs or (job["genes"] == 0 and job["player"] == players[0]))
            ]
            for at, one in enumerate(mine):
                for other in mine[at + 1 :]:
                    came = told_apart(read[one], read[other])
                    right += came
                    by.setdefault((jobs[one]["player"], jobs[other]["player"]), []).extend(came)
        print(f"told apart, {says:32} {sum(right) / max(1, len(right)):4.0%} of {len(right)} (a coin: 50%)")
        if differs == "player":
            for pair, came in sorted(by.items(), key=lambda item: sum(item[1]) / len(item[1])):
                print(f"    {pair[0]:>10} and {pair[1]:10} {sum(came) / len(came):4.0%}")
    own = own_marks(lives, [job["world"] for job in jobs])
    of_days = [[words_of(day) for day in life["days"][first:]] for life in lives]
    rare = rarity([day for life in of_days for day in life])
    read_days = [[weighed(day, rare) for day in life] for life in of_days]
    print(f"\n{'':12}{'days alike':>12}{'days with something new':>26}{'lines a day':>14}{'marks':>8}{'its own':>10}")
    for player in players:
        mine = [i for i, job in enumerate(jobs) if job["player"] == player]
        row = [
            sum(of(i) for i in mine) / len(mine)
            for of in (
                lambda i: alike(read_days[i]),
                lambda i: something_new(lives[i]["sorts"], first),
                lambda i: sum(map(len, lives[i]["days"][first:])) / max(1, len(lives[i]["days"][first:])),
                lambda i: len(lives[i]["marks"]),
                lambda i: own[i],
            )
        ]
        print(f"{player:12}{row[0]:12.2f}{row[1]:26.0%}{row[2]:14.1f}{row[3]:8.1f}{row[4]:10.1f}")


def measure_ordinary(lives: int, days: int, threads: int) -> dict[str, dict[str, float]]:
    """By home kind: how often a week anybody at all does something, over a few genes and players."""
    players, rules = ("gentle", "playful", "cuddler"), rules_of()
    kinds = [h["@name"] for h in rules.book.all("HomeKindDefinition") if h["eggLiesIn"]]
    jobs = [
        {"seed": 900 + n, "home": kind.split("_", 1)[1].lower(), "date": ("2026-04-10", "2026-10-02")[n % 2], "days": days}
        | {"player": players[n % len(players)], "genes": n + 1, "kind": kind}
        for kind in kinds
        for n in range(lives)
    ]
    found: dict[str, dict[str, float]] = {kind: {} for kind in kinds}
    for job, life in zip(jobs, lived(jobs, threads, one_diary)):
        for event, times in life["did"].items():
            if rules.book[event].get("performedBy") == "Creature":
                found[job["kind"]][event] = found[job["kind"]].get(event, 0.0) + times / lives
    return {kind: {event: round(times, 1) for event, times in sorted(did.items())} for kind, did in sorted(found.items())}
