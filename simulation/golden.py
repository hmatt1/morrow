"""Golden files: some lives as inputs, with how the world was at chosen seconds. Whoever builds this again, in Swift or anything else, lives
the same inputs and has to come to the same numbers, to the last bit.

Each file in `golden/` has what the world began with, every input there was, and at some seconds the levels, whereabouts and doings of
everybody, with a print of the whole save. At the last of them there is the whole save.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

from .numbers import DAY, HOUR
from .players import App, Player, habits
from .rules import day_of
from .stepper import Life, new_world, rules_of
from .world import WORLD, World

FOLDER = Path(__file__).resolve().parent / "golden"
LIVES = {
    "gentle-spring": {"player": "gentle", "seed": 7, "date": "2026-04-01", "days": 3, "pets": 1},
    "two-in-winter": {"player": "playful", "seed": 11, "date": "2026-12-19", "days": 2, "pets": 2},
    "nobody-comes": {"player": "nobody", "seed": 3, "date": "2026-08-20", "days": 4, "pets": 1},
}
SHOWN = ("StateLevels", "TraitLevels", "Whereabouts", "CurrentActivity", "CurrentIntent", "Clock")


def rulebook_print() -> str:
    """Which definitions these lives were lived by. With others they come out otherwise, and nothing is wrong."""
    return hashlib.sha256(json.dumps(rules_of().book.entries, sort_keys=True).encode()).hexdigest()


def print_of(world: World) -> str:
    return hashlib.sha256(world.text().encode()).hexdigest()


def moments(days: int) -> list[int]:
    return [1, 60, 600, HOUR, 6 * HOUR, *(day * DAY for day in range(1, days + 1))]


def record(name: str) -> dict[str, Any]:
    """Lives one of the lives with its player, and keeps what was asked and what came of it."""
    how, rules = LIVES[name], rules_of()
    start = {**habits()["start"], "createdAt": day_of(how["date"]) * DAY + 8 * HOUR}
    app = App.begin(rules, how["seed"], start, how["pets"], Player.helpers(how["player"]))
    asked: list[dict[str, Any]] = [dict(one) for one in app.life.world.t["PendingInputs"][WORLD]["pendingInputs"].values()]
    ask = app.life.ask

    def listen(payload: dict[str, Any], second: int, sequence: int = 0, input_id: str | None = None) -> None:
        asked.append({"inputId": input_id, "second": second, "sequence": sequence, "payload": payload})
        ask(payload, second, sequence, input_id)

    app.life.ask = listen  # type: ignore[method-assign]
    Player(app, how["player"], how["seed"]).live(how["days"])
    inputs = [{k: one[k] for k in ("inputId", "second", "sequence", "payload")} for one in asked]
    golden = {"about": how, "rulebook": rulebook_print(), "origin": app.life.world.t["Origin"][WORLD], "inputs": inputs}
    return {**golden, "moments": list(lived_again(golden))}


def lived_again(golden: dict[str, Any]) -> Any:
    """The same inputs, without anybody who looks: at each moment what there is to compare."""
    origin = golden["origin"]
    life: Life = new_world(rules_of(), origin["seed"], origin["createdAt"], 0, origin["worldKey"])
    waiting = sorted(golden["inputs"], key=lambda one: (one["second"], one["sequence"]))
    last = golden["about"]["days"] * DAY
    for moment in moments(golden["about"]["days"]):
        while waiting and waiting[0]["second"] <= moment:
            one = waiting.pop(0)
            life.advance(one["second"])
            life.ask(one["payload"], one["second"], one["sequence"], one["inputId"])
        life.advance(moment + 1)
        saved = life.save()
        found = {"second": moment, "print": print_of(life.world), "components": {name: saved["components"][name] for name in SHOWN}}
        yield {**found, "save": saved} if moment == last else found


def write() -> str:
    FOLDER.mkdir(exist_ok=True)
    for name in LIVES:
        (FOLDER / f"{name}.json").write_text(json.dumps(record(name), sort_keys=True, indent=1) + "\n", encoding="utf-8", newline="\n")
    return f"Recorded {', '.join(LIVES)} in {FOLDER}."


def differences(name: str) -> list[str]:
    """Where a life comes out otherwise than it was recorded."""
    golden = json.loads((FOLDER / f"{name}.json").read_text(encoding="utf-8"))
    for was, now in zip(golden["moments"], lived_again(golden)):
        if was["print"] == now["print"]:
            continue
        found = [f"{name} at second {was['second']}:"]
        for component, table in was["components"].items():
            for eid, value in table.items():
                if now["components"][component].get(eid) != value:
                    found.append(f"  {component} of {eid} is {now['components'][component].get(eid)}, and was {value}")
        return found[:8]
    return []


def check() -> str:
    """Lives all of them again. The first moment at which one differs is the one worth looking at."""
    lines = []
    for name in LIVES:
        path = FOLDER / f"{name}.json"
        if not path.is_file():
            return f"There is no {path}. Write them with `morrow golden --write`."
        if json.loads(path.read_text(encoding="utf-8"))["rulebook"] != rulebook_print():
            lines.append(f"{name}: the ontology isn't the one this was recorded with. Record it anew with `morrow golden --write`.")
            continue
        found = differences(name)
        lines += found or [f"{name}: the same, to the last bit"]
    return "\n".join(lines)
