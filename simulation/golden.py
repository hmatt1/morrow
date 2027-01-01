"""Golden files: some lives as inputs, with how the world was at chosen seconds. Whoever builds this again, in Swift or anything else, lives
the same inputs and has to come to the same numbers, to the last bit.

Each file in `golden/` has what the world began with, every input there was, and at some seconds the levels, whereabouts and doings of
everybody, with a print of the whole save. At the last of them there is the whole save. What it began with is `begins`, a save, when the
world was set up as those of stories are, and else only its `origin`: then all there is came with the inputs.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any

from .book import ROOT
from .numbers import DAY, HOUR
from .players import DATA, App, Player, habits, home_called
from .rules import day_of
from .stepper import Life, new_world, rules_of
from .stories import Telling
from .world import WORLD, World

FOLDER = Path(__file__).resolve().parent / "golden"
LIVES: dict[str, dict[str, Any]] = json.loads((DATA / "recorded.json").read_text(encoding="utf-8"))
# The pairing of app/Friends' own example. Its home and this one keep the same egg, and only recording needs the file.
AGREED = ROOT / "app/Friends/Tests/MorrowFriendsTests/Golden/life.json"
SHOWN = ("StateLevels", "TraitLevels", "Whereabouts", "CurrentActivity", "CurrentIntent", "Clock")


def rulebook_print() -> str:
    """Which definitions these lives were lived by. With others they come out otherwise, and nothing is wrong."""
    return hashlib.sha256(json.dumps(rules_of().book.entries, sort_keys=True).encode()).hexdigest()


def print_of(world: World) -> str:
    return hashlib.sha256(world.text().encode()).hexdigest()


def moments(began: int, days: int) -> list[int]:
    return [began + after for after in (1, 60, 600, HOUR, 6 * HOUR, *(day * DAY for day in range(1, days + 1)))]


def told(name: str) -> dict[str, Any]:
    """A story of `data/`. What it calls `agreed` is what two homes agreed on. After a `/` comes something of our side of that, one of
    the two seals under it, or the key of our child or theirs. After our `worldKey` a key can go on."""
    written = json.loads((DATA / f"{name}.jsonld").read_text(encoding="utf-8"))
    example = json.loads(AGREED.read_text(encoding="utf-8"))["cases"][0]
    pairing, yes = example["pairings"]["agreed"], next(one["payload"] for one in example["steps"] if one["then"])
    ours = pairing["firstSide"]
    means = {"agreed": pairing, **{f"agreed/{name}": one for name, one in {**ours, **yes}.items()}}
    means |= {f"agreed/{'ours' if one['forHome'] == ours['homeKey'] else 'theirs'}": one["childKey"] for one in pairing["children"]}

    def said(value: Any) -> Any:
        if isinstance(value, dict):
            return {key: said(one) for key, one in value.items()}
        if isinstance(value, str) and value not in means:
            return value.replace("agreed/worldKey/", f"{ours['worldKey']}/")
        return [said(one) for one in value] if isinstance(value, list) else means[value] if isinstance(value, str) else value

    return said(written)


def telling(name: str) -> Telling:
    return Telling(told(LIVES[name]["story"]), rules_of(), LIVES[name]["seed"])


def begun(name: str) -> App:
    """How one of the lives begins: with an egg somebody finds, as a story does, or with whoever is set down somewhere."""
    how, rules = LIVES[name], rules_of()
    if how.get("story"):
        return App(telling(name).life)
    start = {**habits()["start"], "createdAt": day_of(how["date"]) * DAY + 8 * HOUR, **home_called(rules, how.get("home"))}
    if how.get("finds"):
        return App.find(rules, how["seed"], start, Player.helpers(how["player"]))
    return App.begin(rules, how["seed"], start, how["pets"], Player.helpers(how["player"]))


def record(name: str) -> dict[str, Any]:
    """Lives one of the lives with its player, or else as its story asks, and keeps what was asked and what came of it."""
    how = LIVES[name]
    story = telling(name) if how.get("story") else None
    app = App(story.life) if story else begun(name)
    begins = None if how.get("finds") else json.loads(app.life.world.text())
    asked = [dict(one) for one in app.life.world.t["PendingInputs"][WORLD]["pendingInputs"].values()] if begins is None else []
    ask = app.life.ask

    def listen(payload: dict[str, Any], second: int, sequence: int = 0, input_id: str | None = None) -> None:
        asked.append({"inputId": input_id, "second": second, "sequence": sequence, "payload": payload})
        ask(payload, second, sequence, input_id)

    app.life.ask = listen  # type: ignore[method-assign]
    if how["player"]:
        Player(app, how["player"], how["seed"], again=how.get("again", False)).live(how["days"])
    elif story:
        story.live()
    inputs = [{k: one[k] for k in ("inputId", "second", "sequence", "payload")} for one in asked]
    origin = app.life.world.t["Origin"][WORLD]
    golden = {"about": how, "rulebook": rulebook_print(), "origin": origin, "begins": begins, "inputs": inputs}
    return {**golden, "moments": list(lived_again(golden))}


def lived_again(golden: dict[str, Any]) -> Any:
    """The same inputs, without anybody who looks: at each moment what there is to compare."""
    origin, begins = golden["origin"], golden["begins"]
    if begins is None:
        life: Life = new_world(rules_of(), origin["seed"], origin["createdAt"], 0, origin["worldKey"])
    else:
        life = Life.go_on(begins, rules_of())
    waiting = sorted(golden["inputs"], key=lambda one: (one["second"], one["sequence"]))
    when = moments(life.now or 0, golden["about"]["days"])
    for moment in when:
        while waiting and waiting[0]["second"] <= moment:
            one = waiting.pop(0)
            life.advance(one["second"])
            life.ask(one["payload"], one["second"], one["sequence"], one["inputId"])
        life.advance(moment + 1)
        saved = life.save()
        found = {"second": moment, "print": print_of(life.world), "components": {name: saved["components"][name] for name in SHOWN}}
        yield {**found, "save": saved} if moment == when[-1] else found


def write(names: list[str] | None = None) -> str:
    FOLDER.mkdir(exist_ok=True)
    for name in names or LIVES:
        (FOLDER / f"{name}.json").write_text(json.dumps(record(name), sort_keys=True, indent=1) + "\n", encoding="utf-8", newline="\n")
    return f"Recorded {', '.join(names or LIVES)} in {FOLDER}."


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
