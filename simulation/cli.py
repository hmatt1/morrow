"""`morrow`: live a life and read its diary, look at a day minute by minute, live many at once, or run the ontology's stories."""

from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path
from typing import Any

from .diary import Diary
from .numbers import DAY, HOUR, MINUTE
from .players import App, Player, habits
from .rules import day_of
from .stepper import Life, rules_of
from .world import WORLD


def begin(args: argparse.Namespace, seed: int, player: str) -> tuple[App, Player]:
    rules = rules_of()
    start = {**habits()["start"], "createdAt": day_of(args.date) * DAY + 8 * HOUR}
    if getattr(args, "home", None):
        kind = next((h for h in rules.book.all("HomeKindDefinition") if h["@name"].lower().endswith("_" + args.home.lower())), None)
        if kind is None:
            sys.exit(f"there is no home called {args.home}")
        start |= {"home": kind["@name"], "in": kind["opensWith"][0]}
    app = App.begin(rules, seed, start, args.pets, Player.helpers(player))
    try:
        return app, Player(app, player, seed)
    except KeyError as error:
        sys.exit(str(error.args[0]))


def live(args: argparse.Namespace) -> None:
    """One life, and its diary."""
    began = time.perf_counter()
    app, player = begin(args, args.seed, args.player)
    diaries = [Diary(app.life, pet, args.lines) for pet in app.pets()]
    print(f"{args.days} days with somebody like this: {player.habit['summary']}\n")
    told = [0] * len(diaries)

    def read(_: int) -> None:
        for which, diary in enumerate(diaries):
            for number in range(told[which], len(diary.days)):
                lines = diary.days[number][1]
                print((f"{diary.name_of(diary.pet)}: " if len(diaries) > 1 else "") + diary.heading(number))
                print("\n".join(f"  {line}" for line in lines) + "\n", flush=True)
            told[which] = len(diary.days)

    player.live(args.days, read)
    read(0)
    if args.save:
        Path(args.save).write_text(app.life.world.text(), encoding="utf-8")
        print(f"The world is saved in {args.save}.")
    print(f"({app.life.steps} steps in {time.perf_counter() - began:.0f} seconds)")


def watch(args: argparse.Namespace) -> None:
    """A day as it goes, with everything a pet does and how it is. This one shows the numbers: it is for whoever works on them."""
    app, player = begin(args, args.seed, args.player)
    player.live(args.day)
    pet, t, book, life = app.pets()[0], app.t, app.book, app.life
    names = {
        kind["@name"]: kind["@name"].split("_", 1)[1] for cls in ("ThingKindDefinition", "PlaceKindDefinition") for kind in book.all(cls)
    }
    states = [s["@name"] for s in book.all("StateDefinition") if s["describes"] == "Creature" and s["during"] != "Egg"]

    def called(eid: int) -> str:
        kind = t["ThingKind"].get(eid) or t["PlaceKind"].get(eid)
        return f"{names[kind]}#{eid}" if kind else t["PetName"].get(eid) or f"Caretaker#{eid}"

    def clock(second: int) -> str:
        into = (t["Origin"][WORLD]["createdAt"] + second) % DAY
        return f"{into // HOUR:02}:{into // MINUTE % 60:02}"

    def line(life: Life) -> None:
        for one in reversed(t["Occurrences"][WORLD].values()):
            if one["second"] < life.now:
                break
            roles = one["participants"]
            if pet not in (roles.get("doer"), roles.get("other")):
                continue
            start = one.get("startSecond")
            who = "" if roles["doer"] == pet else f"{called(roles['doer'])}: "
            others = " ".join(called(roles[r]) for r in ("other", "thing", "tool", "place") if roles.get(r) and roles[r] != pet)
            lasted = "" if start is None else f"{(one['second'] - start) / MINUTE:5.1f} min"
            levels = t["StateLevels"][pet]
            how = " ".join(f"{s.split('_')[1][:4]}{levels[s]:.2f}" for s in states if s in levels and (args.all or levels[s] >= 0.01))
            what = f"{who}{one['event'].split('_', 1)[1]} {others}"
            print(f"{clock(one['second'] if start is None else start)} {lasted:>9} {one['outcome'][:4]:4} {what:42.42} | {how}")

    life.watchers.append(line)
    player.live(1)


def stories(args: argparse.Namespace) -> None:
    from .many import run_stories

    run_stories(args.names, args.seeds, args.threads)


def many(args: argparse.Namespace) -> None:
    from .many import run_lives

    run_lives(args.players, args.lives, args.days, args.threads, args.date, args.seed, args.home, args.pets)


def alive(args: argparse.Namespace) -> None:
    from .alive import run_alive

    run_alive(args.players, args.lives, args.days, args.threads, args.date, args.seed)


def golden(args: argparse.Namespace) -> None:
    from .golden import check, write

    print(write() if args.write else check())


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser(prog="morrow", description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    players = ", ".join(sorted(habits()["players"]))

    def command(name: str, does: Any, text: str) -> argparse.ArgumentParser:
        sub = commands.add_parser(name, help=text, description=text)
        sub.set_defaults(does=does)
        return sub

    def whose_life(sub: argparse.ArgumentParser) -> None:
        sub.add_argument("--date", default="2026-04-01", help="the day it begins, which decides the season")
        sub.add_argument("--home", help="the kind of home: wilds, burrow, heights or cottage")
        sub.add_argument("--pets", type=int, default=1)

    one = command("live", live, "Live a life and read its diary.")
    one.add_argument("--days", type=int, default=14)
    one.add_argument("--player", default="gentle", help=players)
    one.add_argument("--seed", type=int, default=7, help="another number is another life")
    one.add_argument("--lines", type=int, default=6, help="how much there is to a day")
    one.add_argument("--save", help="where to put the world afterwards")
    whose_life(one)

    day = command("watch", watch, "Look at one day of a life as it goes, with the numbers.")
    day.add_argument("--day", type=int, default=20)
    day.add_argument("--player", default="gentle", help=players)
    day.add_argument("--seed", type=int, default=7)
    day.add_argument("--all", action="store_true", help="every state, also those that are at nothing")
    whose_life(day)

    lot = command("many", many, "Live many lives at once and see how the promises of docs/NUMBERS.md do.")
    lot.add_argument("--players", nargs="*", help=players)
    lot.add_argument("--lives", type=int, default=20, help="how many with each player")
    lot.add_argument("--days", type=int, default=40)
    lot.add_argument("--threads", type=int, default=0)
    lot.add_argument("--seed", type=int, default=1, help="the first of the seeds")
    whose_life(lot)

    how = command("alive", alive, "Live many lives at once and say how alive they are: nights, comfort, delight, tricks, sameness.")
    how.add_argument("--players", nargs="*", default=["gentle", "playful", "cuddler", "trainer"], help=players)
    how.add_argument("--lives", type=int, default=14)
    how.add_argument("--days", type=int, default=30)
    how.add_argument("--threads", type=int, default=0)
    how.add_argument("--seed", type=int, default=1)
    how.add_argument("--date", default="2026-05-15")

    told = command("stories", stories, "Live the stories of the ontology with many seeds and see whether they come about.")
    told.add_argument("names", nargs="*", help="such as blanket. Without any, all of them")
    told.add_argument("--seeds", type=int, default=40)
    told.add_argument("--threads", type=int, default=0)

    gold = command("golden", golden, "Live the recorded lives again and compare, number by number.")
    gold.add_argument("--write", action="store_true", help="record them anew")

    args = parser.parse_args()
    args.does(args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
