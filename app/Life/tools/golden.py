"""Records lives that the Swift package has to live again, and helps to find out where it doesn't.

    uv run python app/Life/tools/golden.py write                 records all of them anew (after a change to the ontology or to simulation/)
    uv run python app/Life/tools/golden.py write gentle blanket  only these
    uv run python app/Life/tools/golden.py diary                 and what Python writes into the diaries of some
    uv run python app/Life/tools/golden.py numbers               what the arithmetic comes to, for the tests of it
    uv run python app/Life/tools/golden.py at gentle 5400        Python's whole save at that second
    uv run python app/Life/tools/golden.py steps gentle 600      a print of the save at every boundary up to there
    uv run python app/Life/tools/golden.py differ gentle 5400 swift.json    where Swift's save at that second is another

A life is what the world began with, or a save it goes on from, and every input there was. What came of it is a print (SHA-256) of the
whole save at chosen seconds. The text that is printed has every component of everybody, and every number with all its digits. So one print
says that all of it is the same, to the last bit.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import random
import struct
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parent))

from export_rules import RESOURCES  # noqa: E402

from simulation import numbers as n  # noqa: E402
from simulation.book import read  # noqa: E402
from simulation.diary import Diary  # noqa: E402
from simulation.feeling import last_date, last_month  # noqa: E402
from simulation.golden import telling  # noqa: E402
from simulation.numbers import DAY, HOUR, MINUTE  # noqa: E402
from simulation.players import DATA, App, Player, habits, home_called  # noqa: E402
from simulation.rules import date_of, day_of  # noqa: E402
from simulation.stepper import Life, new_world, rules_of  # noqa: E402
from simulation.stories import FOLDER as STORIES  # noqa: E402
from simulation.stories import Telling  # noqa: E402
from simulation.world import WORLD  # noqa: E402

FOLDER = Path(__file__).resolve().parents[1] / "Tests" / "LivingTests" / "Golden"

# Who comes, to whom, where and when. `finds`: it begins with an egg somebody finds, in a country that is drawn, and not with a world that
# is set up. `again`: they look for another one once the last has died. `story`: it begins like that one of simulation/data. `closes`: the
# app is closed at these seconds and the world goes on from its save.
PLAYED: dict[str, dict[str, Any]] = {
    "gentle": {"player": "gentle", "seed": 7, "date": "2026-04-01", "days": 6},
    "found": {"player": "gentle", "seed": 3, "date": "2026-06-10", "days": 5, "finds": True, "closes": [1, 2, 95, 240, 420, 90000]},
    "found-in-winter": {"player": "brief", "seed": 4, "date": "2026-12-20", "days": 3, "finds": True},
    "found-by-a-caller": {"player": "caller", "seed": 11, "date": "2026-08-15", "days": 3, "finds": True},
    "nobody-holds-it": {"player": "nobody", "seed": 9, "date": "2026-03-10", "days": 9, "finds": True},
    "goodbye": {"player": "gentle", "seed": 2, "days": 9, "story": "goodbye", "again": True, "closes": [14320900, 14700000, 14850000]},
    "two-in-winter": {"player": "playful", "seed": 11, "date": "2026-12-19", "days": 5, "pets": 2},
    "nobody-comes": {"player": "nobody", "seed": 3, "date": "2026-08-20", "days": 12},
    "tide": {"player": "caller", "seed": 5, "date": "2026-07-10", "days": 6, "pets": 2, "home": "tide"},
    "marsh": {"player": "cuddler", "seed": 21, "date": "2026-10-10", "days": 4, "pets": 3, "home": "marsh"},
    "canyon": {"player": "caller", "seed": 6, "date": "2026-08-03", "days": 5, "home": "canyon"},
    "snow": {"player": "weekends", "seed": 5, "date": "2027-01-15", "days": 5, "pets": 2, "home": "snow"},
    "wood": {"player": "trainer", "seed": 14, "date": "2026-09-20", "days": 5, "home": "wood"},
    "heath": {"player": "playful", "seed": 15, "date": "2026-11-05", "days": 4, "pets": 2, "home": "heath"},
    "rain": {"player": "caller", "seed": 16, "date": "2026-06-01", "days": 5, "home": "rain"},
    "bones": {"player": "caller", "seed": 8, "date": "2026-10-03", "days": 7, "home": "bones"},
    "high": {"player": "caller", "seed": 18, "date": "2026-05-25", "days": 5, "pets": 2, "home": "high"},
    "cottage": {"player": "trainer", "seed": 9, "date": "2026-06-15", "days": 5, "pets": 1, "home": "cottage"},
    "crowd": {"player": "playful", "seed": 13, "date": "2026-07-01", "days": 2, "pets": 8, "home": "cottage"},
    "it-starves": {"player": "watcher", "seed": 4, "date": "2026-05-05", "days": 9},
    "somebody-else": {"player": "holiday", "seed": 17, "date": "2026-09-01", "days": 16},
    "storms": {"player": "forgetful", "seed": 31, "date": "2026-05-20", "days": 20},
    "a-whole-life": {"player": "cuddler", "seed": 2, "date": "2026-03-01", "days": 190, "every": 10, "finds": True, "again": True},
    "taught": {"player": "trainer", "seed": 9, "date": "2026-05-15", "days": 21, "every": 3},
    "waited-for": {"player": "brief", "seed": 12, "date": "2026-09-10", "days": 16, "every": 3, "closes": [400000, 800123]},
    "closed-often": {
        "player": "gentle",
        "seed": 8,
        "date": "2026-04-01",
        "days": 4,
        "pets": 2,
        "closes": [3, 631, 7200, 30001, 90000, 170017, 260000, 300123],
    },
}
TOLD = {
    "apple": 1,
    "birthday": 1,
    "blanket": 3,
    "called": 1,
    "door": 1,
    "egg-in-the-grass": 1,
    "eyed-ears": 1,
    "giant": 1,
    "high-water": 1,
    "lanterns": 1,
    "last-apple": 1,
    "left-alone": 1,
    "midwinter": 2,
    "old-tricks": 1,
    "one-day-flowers": 1,
    "race": 2,
    "raised-hand": 1,
    "second-pair": 1,
    "siblings": 1,
    "stove": 1,
    "time-away": 1,
    "touch": 1,
    "two-eggs": 2,
    "watching": 2,
    "well-fed": 1,
    "wing": 1,
}
LONGEST = 6 * DAY  # of a story. What comes later is there in the lives that are played
BY_HAND = tuple(f"by-hand-{seed}" for seed in (1, 2, 3))
# Stories of simulation/data: what two homes of app/Friends agreed on, and two visits.
AMONG_FRIENDS = ("egg-from-a-friend", "a-friend-comes", "partners-elsewhere")
SPECIAL = ("everything-asked", "no-room", "tapped", "called-on-a-visit", *BY_HAND, *AMONG_FRIENDS)
AT_ONCE = 4
DIARIES = (
    "gentle",
    "two-in-winter",
    "it-starves",
    "somebody-else",
    "storms",
    "everything-asked",
    "taught",
    "waited-for",
    "tide",
    "bones",
    "high",
    "found",
    "nobody-holds-it",
    "goodbye",
    "a-friend-comes",
    "tapped",
)  # whose diaries are recorded as well


def lives() -> list[str]:
    return [*PLAYED, *TOLD, *SPECIAL]


def print_of(life: Life) -> str:
    return hashlib.sha256(life.world.text().encode()).hexdigest()


def rules_print() -> str:
    """Of the definitions the Swift package has. Run export_rules.py before this if the ontology has changed."""
    return json.loads((RESOURCES / "rules.json").read_text(encoding="utf-8"))["fingerprint"]


def listening(life: Life, asked: list[dict[str, Any]]) -> None:
    """Writes down whatever is asked of a life from now on."""
    ask = life.ask

    def listen(payload: dict[str, Any], second: int, sequence: int = 0, input_id: str | None = None) -> None:
        asked.append({"inputId": input_id, "second": second, "sequence": sequence, "payload": payload})
        ask(payload, second, sequence, input_id)

    life.ask = listen  # type: ignore[method-assign]


def begun(app: App) -> list[dict[str, Any]]:
    pending = app.life.world.t["PendingInputs"][WORLD]["pendingInputs"].values()
    return [{k: one[k] for k in ("inputId", "second", "sequence", "payload")} for one in pending]


def origin(app: App) -> dict[str, Any]:
    return {"origin": app.life.world.t["Origin"][WORLD], "offset": 0}


def set_up(app: App) -> dict[str, Any]:
    """A world nobody could have asked for. It is there as it was set up, and then the inputs go on."""
    return {"begins": json.loads(app.life.world.text()), "inputs": []}


def played(how: dict[str, Any]) -> dict[str, Any]:
    rules = rules_of(read())
    if "story" in how:
        app = App(Telling(json.loads((DATA / f"{how['story']}.jsonld").read_text(encoding="utf-8")), rules, how["seed"]).life)
    else:
        start = {**habits()["start"], "createdAt": day_of(how["date"]) * DAY + 8 * HOUR, **home_called(rules, how.get("home"))}
        if how.get("finds"):
            app = App.find(rules, how["seed"], start, Player.helpers(how["player"]))
        else:
            app = App.begin(rules, how["seed"], start, how.get("pets", 1), Player.helpers(how["player"]))
    golden = {**origin(app), "inputs": begun(app)} if how.get("finds") else set_up(app)
    first = app.life.now if "story" in how else 0
    listening(app.life, golden["inputs"])
    Player(app, how["player"], how["seed"], again=how.get("again", False)).live(how["days"])
    days = range(1, how["days"] + 1, how.get("every", 1))
    after = [1, 60, 600, HOUR, 6 * HOUR, 6 * HOUR + 1234, *(day * DAY + shift for day in days for shift in (0, 40000))]
    # A world that was set up has lived its first two seconds by then.
    moments = [first + m for m in after if golden.get("begins") is None or m > 1]
    return {**golden, "moments": [m for m in moments if m <= app.life.now], "closes": how.get("closes", [])}


def no_room() -> dict[str, Any]:
    """Eight live in Wind country who are nobody's pets. An egg that would lie there is turned away, and its number given to nobody else.
    One in any other country comes, and after that there is somebody."""
    rules = rules_of()
    kinds = [kind["@name"] for kind in rules.book.all("HomeKindDefinition") if kind["eggLiesIn"]]

    def drawn_for(seed: int, second: int) -> str:
        return kinds[int(n.drawn(seed, "System_Receiving", second, WORLD, "country") * len(kinds))]

    seed = next(s for s in range(1000) if drawn_for(s, 60) == drawn_for(s, 120) == "HomeKind_Wind" != drawn_for(s, 180))
    app = App.begin(rules, seed, {**habits()["start"], "createdAt": day_of("2026-06-10") * DAY + 8 * HOUR}, 8)
    for one in app.pets():
        app.t["Pethood"][one] = False
    golden = set_up(app)
    listening(app.life, golden["inputs"])
    for second in (60, 120, 180, 240):
        app.ask({"founds": "Species_Morrow"}, second)
    app.life.advance(HOUR)
    return {**golden, "moments": [59, 60, 120, 180, 181, 240, 600, 3000], "closes": [121, 1801]}


def a_story(name: str, seed: int) -> Telling:
    return Telling(json.loads((STORIES / f"{name}.jsonld").read_text(encoding="utf-8")), rules_of(), seed)


class Enough(Exception):
    pass


def told(telling: Telling, least: int = 0) -> dict[str, Any]:
    """One life of a story. It begins as a save, and so can begin anywhere in a life, also as an egg. However short the story is, it goes on
    for at `least` so many seconds: a day of a diary has to be over before anybody can read it."""
    begins, asked = json.loads(telling.life.world.text()), []
    # A story leaves out who takes part in a happening that goes on already when nobody does. A world that was lived always says so.
    for one in begins["components"]["HappeningsUnderWay"]["0"]["happeningsUnderWay"]:
        one.setdefault("participants", {})
    listening(telling.life, asked)
    first = telling.life.now

    def until_enough(life: Life) -> None:
        if life.now > first + LONGEST:
            raise Enough

    telling.life.watchers.append(until_enough)
    try:
        telling.live()
        telling.life.advance(first + least + 1)
    except Enough:
        pass
    last = min(telling.life.now, first + LONGEST)
    asked = [one for one in asked if one["second"] <= last]
    far = last - first
    moments = sorted({first + 1, first + 60, *(first + far * part // 12 for part in range(1, 13))})
    return {
        "begins": begins,
        "inputs": asked,
        "moments": [m for m in moments if m <= last],
        "closes": [first + far // 3, first + far // 2 + 7],
    }


def by_hand(seed: int) -> dict[str, Any]:
    """A day and more in which somebody picks things up, lays them down, gives them away, wraps somebody up and takes that off."""
    rules, chance = rules_of(), random.Random(seed)
    app = App.begin(rules, seed, {**habits()["start"], "createdAt": day_of("2026-04-01") * DAY + 8 * HOUR}, seed, 1)
    golden = set_up(app)
    listening(app.life, golden["inputs"])
    world, owner, at = app.life.world, app.life.world.ids("Caretaker")[0], 5 * MINUTE
    while at < 30 * HOUR:
        app.life.advance(at)
        things, pet, places = world.alive("Thing"), chance.choice(app.pets()), world.ids("Place")
        thing, kinds = chance.choice(things), {app.t["ThingKind"][one]: one for one in things}
        ball, blanket = kinds.get("ThingKind_Ball", thing), kinds.get("ThingKind_Blanket", thing)
        what = chance.randrange(10)
        if what < 2:
            app.ask({"movesThing": thing, "location": {"heldBy": owner}}, at)
        elif what < 4:
            app.ask({"movesThing": thing, "location": {"inPlace": chance.choice((world.place_of(pet), *places))}}, at)
        elif what == 4:
            app.ask({"movesThing": thing, "location": {"heldBy": pet}}, at)
        elif what == 5:
            app.ask({"action": "Action_PlayCatch", "participants": {"doer": owner, "other": pet, "thing": ball}}, at)
            app.ask({"stops": owner}, at + 40)
        elif what == 6:
            app.ask({"addsThing": "ThingKind_Apple", "location": chance.choice(({"heldBy": owner}, {"inPlace": world.place_of(pet)}))}, at)
        elif what == 7 and app.t["ThingKind"][thing] == "ThingKind_Apple":
            app.ask({"removesThing": thing}, at)
        else:
            app.ask({"action": "Action_WrapUp", "participants": {"doer": owner, "other": pet, "thing": blanket}}, at)
            app.ask({"stops": owner}, at + 20)
            off = at + 20 + chance.choice((0, 1, 30, 400, 1799, 1800))
            app.ask(
                {"movesThing": blanket, "location": chance.choice(({"inPlace": world.place_of(pet)}, {"heldBy": owner}, {"heldBy": pet}))},
                off,
            )
            at = off
        at += chance.choice((1, 7, 60, 300, 900, 2400))
    app.life.advance(32 * HOUR)
    return {**golden, "moments": [2, *range(600, 32 * HOUR, 1800)], "closes": [5 * HOUR + 11, 20 * HOUR + 3]}


def tapped() -> dict[str, Any]:
    """Nine days with somebody who taps it on two spots, four times a day, and lays an apple down. So its diary has spots to tell of, and
    by and by which of them it likes best: of two one is always half of them."""
    rules = rules_of()
    app = App.begin(rules, 5, {**habits()["start"], "createdAt": day_of("2026-07-05") * DAY + 8 * HOUR})
    golden = set_up(app)
    listening(app.life, golden["inputs"])
    world, owner, pet = app.life.world, app.life.world.ids("Caretaker")[0], app.pets()[0]
    for at in (day * DAY + hours * HOUR for day in range(9) for hours in (1, 5, 9, 12)):
        app.life.advance(at)
        here = {"inPlace": world.place_of(pet)}
        app.ask({"comes": owner, "location": here}, at)
        app.ask({"addsThing": "ThingKind_Apple", "location": here}, at)
        for tap in range(6):
            spot = ("Action_TapBack", "Action_TapEar")[tap % 2]
            app.ask({"action": spot, "participants": {"doer": owner, "other": pet}}, at + MINUTE + tap * 100)
        app.ask({"goes": owner}, at + 15 * MINUTE)
    app.life.advance(9 * DAY + HOUR)
    moments = [2, 600, HOUR + 62, HOUR + 66, *(day * DAY + shift for day in range(9) for shift in (2 * HOUR, 40000)), 9 * DAY]
    return {**golden, "moments": moments, "closes": [HOUR + 62, 3 * DAY + 5 * HOUR + 163]}


def called_on_a_visit() -> dict[str, Any]:
    """The friend of `a-friend-comes` is here, and whoever plays calls: in the middle of what the pet still lives through of the visit,
    and right before there is more of that, so that it has to wait for whoever is coming."""
    story = json.loads((Path(__file__).resolve().parents[3] / "simulation" / "golden" / "a-friend-comes.json").read_text(encoding="utf-8"))
    told = {one["inputId"]: one["payload"] for one in story["inputs"]}
    life, asked = Life.go_on(story["begins"], rules_of(read())), []
    begins, first, pet, owner = json.loads(life.world.text()), life.now or 0, told["meets"]["ourPet"], life.world.ids("Caretaker")[0]
    listening(life, asked)
    call = {"action": "Action_Call", "participants": {"doer": owner, "other": pet}}
    wanted = [(5, told["meets"]), (6, {"comes": owner, "location": {"inPlace": told["meets"]["happensIn"]}})]
    for number in range(1, 9):
        at, side = 300 * number, "First" if number % 2 else "Second"
        romp = {**told["romps"]["shares"], "eventNumber": number, "doneBy": side, "secondsIn": at - 100, "lastedSeconds": 90}
        wanted += [(at, {**told["romps"], "shares": romp}), (at + 20, call), (at + 295, call)]
    for number, (at, payload) in enumerate([*wanted, (2800, {"endsVisit": told["meets"]["visitKey"]})], 1):
        life.ask(payload, first + at, number, f"asked-{number}")
    life.advance(first + 3600)
    moments = [first + 1, *(first + 300 * number + after for number in range(1, 9) for after in (1, 22, 30, 60, 92, 298)), first + 3600]
    return {"begins": begins, "inputs": asked, "moments": moments, "closes": [first + 323, first + 1499]}


def everything_asked() -> dict[str, Any]:
    """A day in which a player asks for every sort of thing there is, also for what comes to nothing."""
    rules = rules_of()
    start = {**habits()["start"], "createdAt": day_of("2026-04-01") * DAY + 8 * HOUR}
    app = App.begin(rules, 7, start, 2, 2)
    golden = set_up(app)
    asked = golden["inputs"]
    listening(app.life, asked)
    world, (owner, other), (pet, second) = app.life.world, app.life.world.ids("Caretaker"), app.pets()
    things = {app.t["ThingKind"][thing]: thing for thing in world.alive("Thing")}
    ball, blanket, box = (things[f"ThingKind_{name}"] for name in ("Ball", "Blanket", "CardboardBox"))
    places, home = world.ids("Place"), world.ids("Home")[0]
    who = {"doer": owner, "other": pet}
    for minute, payload in (
        (10, {"action": "Action_SpoonFeed", "participants": who}),
        (10, {"action": "Action_HoldClose", "participants": {"doer": other, "other": second}}),
        (15, {"action": "Action_PlayCatch", "participants": {**who, "thing": ball}, "howWell": 0.8}),
        (19, {"stops": owner}),
        (20, {"action": "Action_GiveMedicine", "participants": {**who, "doer": other}}),
        (21, {"action": "Action_WrapUp", "participants": {**who, "thing": blanket}}),
        (27, {"stops": owner}),
        (30, {"movesCreature": pet, "location": {"insideThing": box}}),
        (33, {"movesThing": box, "location": {"inPlace": places[2]}}),
        (34, {"movesThing": box, "location": {"insideThing": box}}),
        (40, {"addsThing": "ThingKind_Apple", "location": {"inPlace": world.place_of(pet)}}),
        (41, {"addsThing": "ThingKind_Ball", "location": {"heldBy": second}}),
        (50, {"establishes": "HomeKind_Cottage"}),
        (51, {"establishes": "HomeKind_Tide"}),
        (52, {"establishes": "HomeKind_Tide"}),
        (55, {"addsPlace": "PlaceKind_Snowfield", "toHome": home}),
        (60, {"newPolicy": "HomePolicy_Family", "toHome": home}),
        (61, {"founds": "Species_Morrow"}),
        (65, {"action": "Action_CallRace", "participants": who, "howWell": 0.6}),
        (66, {"action": "Action_BrushCoat", "participants": who}),
        (70, {"action": "Action_BrushCoat", "participants": {**who, "tool": ball}}),
        (75, {"addsThing": "ThingKind_Brush", "location": {"inPlace": places[1]}}),
        (80, {"names": second, "petName": 'Käfer "the" Ж 🐞\n'}),
        (95, {"action": "Action_RaiseHand", "participants": who}),
        (97, {"movesCreature": pet, "location": {"inPlace": places[1]}}),
        (100, {"seenOn": app.t["Identity"][pet], "illness": "Illness_Cold", "onsetSecond": 5}),
        (130, {"localOffset": 3600}),
        (150, {"action": "Action_Cuddle", "participants": who}),
        (200, {"removesThing": ball}),
        (201, {"action": "Action_PlayCatch", "participants": {**who, "thing": ball}}),
        (210, {"action": "Action_DressWounds", "participants": {**who, "other": second}}),
        # They come and go: idle, in the middle of something, with an emergency under way, and twice over.
        (230, {"action": "Action_LookOn", "participants": {"doer": owner}}),
        (232, {"goes": owner}),
        (233, {"goes": owner}),
        (234, {"action": "Action_LookOn", "participants": {"doer": owner}}),
        (236, {"comes": owner, "location": {"inPlace": places[1]}}),
        (238, {"comes": owner, "location": {"inPlace": places[2]}}),
        (239, {"comes": owner, "location": {"heldBy": pet}}),
        (240, {"action": "Action_Cuddle", "participants": who}),
        (240.2, {"goes": owner}),
        (245, {"action": "Action_Cuddle", "participants": who}),
        (247, {"goes": owner}),
        (250, {"action": "Action_HoldClose", "participants": who}),
        (251, {"goes": owner}),
        (262, {"action": "Action_RaiseHand", "participants": {**who, "doer": other}}),
        (262.1, {"goes": other}),
        (300, {"comes": pet, "location": {"inPlace": places[0]}}),
        (301, {"comes": other, "location": {"inPlace": places[0]}}),
        # Calling, and what a country can be asked for: here, where that is another country's, and by somebody who isn't there.
        (305, {"action": "Action_Call", "participants": who}),
        (306, {"comes": owner, "location": {"inPlace": places[2]}}),
        (306, {"action": "Action_CallTheWind", "participants": {"doer": owner}}),
        (307, {"action": "Action_CallAWave", "participants": {"doer": owner}}),
        # Who asks to let go has let go, also if nothing comes of what they ask for in the same second, or of what comes after that.
        (310, {"action": "Action_Cuddle", "participants": who}),
        (311, {"stops": owner}),
        (311, {"action": "Action_PlayCatch", "participants": {**who, "thing": ball}}),
        (313, {"action": "Action_Cuddle", "participants": who}),
        (314, {"stops": owner}),
        (314, {"action": "Action_RaiseHand", "participants": who}),
        (314, {"action": "Action_Praise", "participants": who}),
        # Somebody goes to another while they hold one.
        (316, {"action": "Action_Cuddle", "participants": who}),
        (317, {"comes": owner, "location": {"inPlace": places[0]}}),
        (317.5, {"comes": owner, "location": {"inPlace": places[3]}}),
        (700, {"localOffset": -7200}),
        (900, {"action": "Action_Cuddle", "participants": {"doer": owner, "other": second}}),
    ):
        app.ask(payload, int(minute * MINUTE) + 7)
    app.life.advance(70 * MINUTE)
    # A place and a passage whose ids are only known by now.
    snow = world.ids("Place")[-1]
    app.ask({"addsPassage": "PassageKind_Path", "onePlace": snow, "otherPlace": places[0]}, 71 * MINUTE)
    cottage = next(p for p in world.ids("Place") if app.t["PlaceKind"][p] == "PlaceKind_Room")
    app.ask({"movesCreature": second, "location": {"inPlace": cottage}}, 72 * MINUTE)
    app.ask({"arrivesIn": cottage}, 73 * MINUTE)
    moments = [2, *range(10 * MINUTE, 330 * MINUTE, 10 * MINUTE), DAY // 2, DAY, 2 * DAY]
    app.life.advance(2 * DAY + 1)
    return {**golden, "moments": moments, "closes": [41 * MINUTE, 97 * MINUTE + 9]}


def diaries(name: str) -> str:
    """What Python writes into the diary of each pet of a recorded life. It is the same words in the same order, or something is another."""
    golden = recorded(name)
    watching: list[Diary] = []
    moments = [one["second"] for one in golden["moments"]]
    # A diary begins with the first of these moments at which somebody is there.
    for _ in lived(golden, moments, False, watching=watching):
        pass
    days = {str(one.pet): one.days for one in watching}
    FOLDER.mkdir(parents=True, exist_ok=True)
    (FOLDER / f"{name}.diary.json").write_text(
        json.dumps(days, sort_keys=True, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    return f"{name}: {sum(len(one) for one in days.values())} days of a diary"


def first_part(name: str) -> dict[str, Any]:
    if name in BY_HAND:
        return by_hand(int(name.removeprefix("by-hand-")))
    if name in PLAYED:
        return {"about": PLAYED[name], **played(PLAYED[name])}
    if name in TOLD:
        return {"about": {"story": name, "seed": TOLD[name]}, **told(a_story(name, TOLD[name]))}
    if name in AMONG_FRIENDS:
        return {"about": {"friends": name}, **told(telling(name), DAY)}
    scripted = {"no-room": no_room, "tapped": tapped, "called-on-a-visit": called_on_a_visit, "everything-asked": everything_asked}
    return {"about": {"scripted": name}, **scripted[name]()}


def lived(golden: dict[str, Any], moments: list[int], closing: bool, watching: list[Diary] | None = None) -> Any:
    """The same inputs, without anybody who looks. At each of the moments the life."""
    rules = rules_of(read())
    if golden.get("begins"):
        life = Life.go_on(golden["begins"], rules)
    else:
        begins = golden["origin"]
        life = new_world(rules, begins["seed"], begins["createdAt"], golden["offset"], begins["worldKey"])
    gap = int(rules.world["longestTrustedAbsence"] * HOUR)
    closes = sorted(golden["closes"]) if closing else []
    waiting = sorted(golden["inputs"], key=lambda one: (one["second"], one["sequence"]))

    def ahead(until: int) -> None:
        nonlocal life
        while closes and closes[0] < until:
            life.advance(closes.pop(0))
            life = Life.go_on(json.loads(life.world.text()), rules)
        while (life.now or 0) + gap < until:
            life.advance(life.now + gap)
        life.advance(until)

    for moment in moments:
        while waiting and waiting[0]["second"] <= moment:
            one = waiting.pop(0)
            ahead(one["second"])
            life.ask(one["payload"], one["second"], one["sequence"], one["inputId"])
        ahead(moment + 1)
        if watching is not None:
            watching += [Diary(life, pet) for pet in life.world.alive("Creature") if pet not in {one.pet for one in watching}]
        yield moment, life


def write(name: str) -> str:
    began = time.perf_counter()
    golden = first_part(name)
    closed: str | None = None
    if golden["closes"]:
        # With the app closed in between it has to be the same life in Python, too. Where it isn't, that is for FINDINGS.md.
        try:
            open_ones = [print_of(life) for _, life in lived(golden, golden["moments"], False)]
            closed_ones = [print_of(life) for _, life in lived(golden, golden["moments"], True)]
            if open_ones != closed_ones:
                closed = "It comes out otherwise when the app is closed"
        except (KeyError, TypeError) as error:
            closed = f"Python fails after the app was closed: {type(error).__name__}: {error}"
    found = [{"second": moment, "print": print_of(life)} for moment, life in lived(golden, golden["moments"], False)]
    whole = {**golden, "rules": rules_print(), "moments": found}
    FOLDER.mkdir(parents=True, exist_ok=True)
    (FOLDER / f"{name}.json").write_text(json.dumps(whole, sort_keys=True, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    took = f"{time.perf_counter() - began:.0f} s{'. ' + closed if closed else ''}"
    return f"{name}: {len(golden['inputs'])} inputs, {len(found)} moments, {took}"


def recorded(name: str) -> dict[str, Any]:
    path = Path(name) if name.endswith(".json") else FOLDER / f"{name}.json"
    golden = json.loads(path.read_text(encoding="utf-8"))
    return {"offset": 0, "closes": [], **golden}


def numbers() -> str:
    """What the arithmetic comes to here, for the tests of it there. Every number as its bits."""
    chance = random.Random(1)

    def bits(x: float) -> str:
        return struct.pack(">d", x).hex()

    def table(does: Any, given: list[float]) -> list[list[str]]:
        return [[bits(x), bits(does(x))] for x in given]

    some = [chance.uniform(0, 1) for _ in range(300)]
    texts = [
        0.0,
        1.0,
        0.1,
        1e-4,
        1e-5,
        12345678.9,
        5e-324,
        1.7976931348623157e308,
        1e15,
        1e16,
        123456789012345680.0,
        2.0**53,
        1e22,
        -0.5,
        -1e-7,
    ]
    texts += [chance.uniform(-1, 1) * 10.0 ** chance.randint(-30, 25) for _ in range(400)]
    days = [-1, 0, 59, 11016, 19782, 20544, 20908, *(chance.randint(0, 80000) for _ in range(100))]
    months = [(day_of("2026-01-31"), 1, day_of(f"2026-{m:02}-{d:02}")) for m in range(2, 13) for d in (1, 27, 28)]
    months += [(day_of("2024-02-29"), 12, chance.randint(19782, 23000)) for _ in range(30)]
    dates = [
        ("12-21", day_of("2026-12-20")),
        ("12-21", day_of("2026-12-21")),
        ("02-29", day_of("2027-03-01")),
        ("02-29", day_of("2028-03-01")),
    ]
    found = {
        "exp2": table(
            n.exp2, [0.0, -1070.0, -1071.0, -1060.3, -1030.7, 0.5, -0.5, *(chance.uniform(-60, 4) for _ in range(300)), *(-x for x in some)]
        ),
        "ln": table(n.ln, [1.0, 0.5, 2.0, 1e-300, 5e-324, 1e300, *some, *(x * 1e-9 for x in some)]),
        "turn_cos": table(n.turn_cos, [0.0, 0.125, 0.25, 0.375, 0.5, 0.75, 1.0, *(chance.uniform(-3, 3) for _ in range(300))]),
        "triangle": table(n.triangle, some),
        "gumbel": table(n.gumbel, [0.5 / 2**52, 1 - 0.5 / 2**52, *some]),
        "drawn": [
            [list(a), bits(n.drawn(*a))]
            for a in (
                (7, "System_Deciding", 61, 9, "chooses", "Action_Hop", 0, 0, 0, 0),
                ("Ünïcode 🐞", -5, ""),
                ("x" * 300, 1),
                ("a" * 55,),
                ("a" * 56,),
                ("a" * 64,),
            )
        ],
        "texts": [[bits(x), repr(x)] for x in texts],
        "days": [[d, date_of(d).isoformat()] for d in days],
        "months": [[a, e, t, last_month(date_of(a).isoformat(), e, t)] for a, e, t in months],
        "dates": [[*map(int, d.split("-")), t, last_date(d, t)] for d, t in dates],
    }
    (FOLDER / "numbers.json").write_text(json.dumps(found, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")
    return f"{sum(len(one) for one in found.values())} numbers"


def differences(was: Any, now: Any, where: str = "") -> Any:
    if isinstance(was, dict) and isinstance(now, dict):
        for key in sorted({*was, *now}):
            if key not in was or key not in now:
                yield f"{where}/{key}: only in {'Python' if key in was else 'Swift'}: {str(was.get(key, now.get(key)))[:200]}"
            else:
                yield from differences(was[key], now[key], f"{where}/{key}")
    elif isinstance(was, list) and isinstance(now, list):
        if len(was) != len(now):
            yield f"{where}: {len(was)} in Python and {len(now)} in Swift"
        for i, (a, b) in enumerate(zip(was, now)):
            yield from differences(a, b, f"{where}[{i}]")
    elif was != now or type(was) is not type(now):
        yield f"{where}: {was!r} in Python and {now!r} in Swift"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("does", choices=("write", "at", "steps", "differ", "diary", "numbers"))
    parser.add_argument("what", nargs="*")
    args = parser.parse_args()
    if args.does == "write":
        with ProcessPoolExecutor(AT_ONCE) as pool:
            for line in pool.map(write, args.what or lives()):
                print(line, flush=True)
        return
    if args.does == "numbers":
        print(numbers())
        return
    if args.does == "diary":
        with ProcessPoolExecutor(AT_ONCE) as pool:
            for line in pool.map(diaries, args.what or DIARIES):
                print(line, flush=True)
        return
    golden, second = recorded(args.what[0]), int(args.what[1])
    if args.does == "steps":
        first = golden["begins"]["components"]["Clock"]["0"]["lastBoundary"] if golden.get("begins") else 0
        for moment, life in lived(golden, list(range(first, second + 1)), False):
            if life.now == moment:
                print(moment, print_of(life))
        return
    _, life = next(iter(lived(golden, [second], False)))
    if args.does == "at":
        sys.stdout.buffer.write(life.world.text().encode())
        return
    found = list(differences(life.save(), json.loads(Path(args.what[2]).read_bytes())))
    print("\n".join(found[:40]) or "the same")


if __name__ == "__main__":
    main()
