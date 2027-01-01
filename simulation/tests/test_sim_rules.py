"""Single rules of docs/SIMULATION.md, and that the code knows none of the names in the data."""

from __future__ import annotations

import io
import json
import math
import re
import shutil
import tokenize
from pathlib import Path

import pytest

from simulation import book as books
from simulation import numbers
from simulation.feeling import last_date, last_month
from simulation.growing import shared_out
from simulation.numbers import DAY, HOUR, MINUTE
from simulation.players import App, habits
from simulation.rules import Look, Rules, day_of
from simulation.stepper import rules_of
from simulation.stories import handle_for
from simulation.world import NOTHING, WORLD, Handle, Undeclared

SPRING, WINTER = 1775030400, 1768464000  # eight in the morning on the first of April and on the fifteenth of January 2026
HERE = Path(books.__file__).resolve().parent


def begun(pets: int = 1, created: int = SPRING, seed: int = 7, where: str | None = None) -> App:
    start = {**habits()["start"], "createdAt": created}
    if where:
        start["in"] = where
    return App.begin(rules_of(), seed, start, pets)


def set_level(app: App, pet: int, **levels: float) -> None:
    app.t["StateLevels"][pet] = {**app.t["StateLevels"][pet], **{f"State_{name}": level for name, level in levels.items()}}


def level(app: App, pet: int, name: str) -> float:
    return app.t["StateLevels"][pet][f"State_{name}"]


def act(app: App, action: str, minutes: float, **roles: int) -> None:
    """A caretaker does something for so long."""
    owner, now = app.life.world.ids("Caretaker")[0], app.now + 1
    app.ask({"action": f"Action_{action}", "participants": {"doer": owner, **roles}}, now)
    app.ask({"stops": owner}, now + int(minutes * MINUTE))
    app.life.advance(now + int(minutes * MINUTE) + 1)


# ---- The code and the data ----


def test_the_code_names_nothing_that_is_in_the_data() -> None:
    """Only the words of the schema. What the command line and the texts are about is in simulation/data."""
    o = rules_of().book
    words = {entry["@name"] for entry in o.entries.values() if entry["@class"] != "System"}
    short = {name.split("_", 1)[1].lower() for name in words if "_" in name}
    schema = {name.lower() for c in o.classes.values() for name in c["fields"]} | {
        name.lower() for name in (*o.classes, *o.data["kindsOf"])
    }
    schema |= {name.lower() for entry in o.entries.values() for name in keys_in(entry)}
    for path in (books.ROOT / "ontology" / "schema").rglob("*.ttl"):
        for choices in re.findall(r"owl:oneOf \(([^)]*)\)", path.read_text(encoding="utf-8")):
            schema |= {name.lower() for name in re.findall(r'"(\w+)"', choices)}
    for path in (HERE / "data").glob("*.json"):  # what the players, the promises and the diary's texts are written with
        schema |= {name.lower() for name in keys_in(json.loads(path.read_text(encoding="utf-8"))) if "_" not in name}
    schema.add("morrow")  # the command
    for path in HERE.glob("*.py"):
        text = path.read_text(encoding="utf-8")
        assert not [name for name in words if re.search(rf"\b{name}\b", text)], path.name
        for token in tokenize.generate_tokens(io.StringIO(text).readline):
            if token.type == tokenize.STRING and not token.string.startswith(('"""', 'f"')):
                said = token.string.strip("\"'").lower()
                assert said not in short - schema, f"{path.name}:{token.start[0]} names {token.string}"


def keys_in(value: object) -> set[str]:
    """Every field there is in an entry and its parts."""
    if isinstance(value, list):
        return {key for one in value for key in keys_in(one)}
    return set() if not isinstance(value, dict) else set(value) | {key for one in value.values() for key in keys_in(one)}


MADE_UP = [
    {"@id": "life:Affordance_Drummable", "@type": "AffordanceDefinition", "summary": "It booms when it is hit."},
    {
        "@id": "life:ThingKind_Drum",
        "@type": "ThingKindDefinition",
        "summary": "A small drum.",
        "offersAffordance": "life:Affordance_Drummable",
    },
    {"@id": "life:Signal_Drumming", "@type": "SignalDefinition", "summary": "A dull and steady beat nearby."},
    {
        "@id": "life:State_Rhythm",
        "@type": "StateDefinition",
        "summary": "How much it is in a beat.",
        "describes": "Creature",
        "startingLevel": 0.1,
        "restingLevel": 0,
        "halfLifeHours": 1,
        "keptFor": "a test",
    },
    {
        "@id": "life:Influence_DrummingOnRhythm",
        "@type": "InfluenceDefinition",
        "summary": "Drumming gets it into a beat.",
        "cause": "life:Signal_Drumming",
        "effect": "life:State_Rhythm",
        "strength": 0.2,
        "strengthPer": "life:Timescale_Minute",
        "responseCurve": "Linear",
    },
    {
        "@id": "life:Action_Drum",
        "@type": "ActionDefinition",
        "summary": "It drums on something.",
        "performedBy": "Creature",
        "involves": "Thing",
        "needsAffordance": "life:Affordance_Drummable",
        "shortestSeconds": 60,
        "longestSeconds": 120,
        "emits": [
            {"signal": "life:Signal_Drumming", "level": 1, "to": "Doer"},
            {"signal": "life:Signal_Drumming", "level": 1, "to": "Bystanders"},
        ],
        "appeal": [{"weight": 3}],
    },
    {
        "@id": "life:Dimension_Rhythmic",
        "@type": "DimensionDefinition",
        "summary": "Whether something gets it into a beat.",
        "learnsFrom": "life:State_Rhythm",
        "goodWhen": "Rises",
        "credits": ["Thing", "Action"],
        "evidenceForHalf": 0.3,
        "fadesHalfLifeDays": 10,
        "kindShare": 0.5,
    },
]


def test_what_is_new_in_the_data_works_without_new_code(tmp_path: Path) -> None:
    """A state, a signal, a thing, an action and a way to learn that nobody has heard of."""
    shutil.copytree(books.ROOT / "ontology", tmp_path / "ontology")
    written = {"@context": "../context.jsonld", "@graph": MADE_UP}
    (tmp_path / "ontology" / "samples" / "drum.jsonld").write_text(json.dumps(written), encoding="utf-8")
    rules = Rules(books.read(tmp_path))
    start = {**habits()["start"], "createdAt": SPRING, "things": [*habits()["start"]["things"], "ThingKind_Drum"]}
    app = App.begin(rules, 1, start)
    pet = app.pets()[0]
    drum = app.things(kind="ThingKind_Drum")[0]
    highest = 0.0
    for minute in range(1, 40):
        app.life.advance(minute * MINUTE)
        highest = max(highest, app.t["StateLevels"][pet]["State_Rhythm"])
    done = [one for one in app.t["Occurrences"][WORLD].values() if one["event"] == "Action_Drum" and one["outcome"] == "Completed"]
    assert done and all(one["participants"] == {"doer": pet, "thing": drum} for one in done)
    assert highest > 0.3, "it is in a beat"
    look = Look(rules, handle_for(app.life, "System_Deciding", app.now), app.now)
    assert look.expects(pet, rules.dimensions["Dimension_Rhythmic"], drum) > 0.2, "and has learned what gets it there"


# ---- What a system may touch ----


def test_a_system_gets_nothing_it_does_not_declare() -> None:
    app = begun(2)
    world, (one, other) = app.life.world, app.pets()
    systems = {s["@name"]: s for s in rules_of().book.systems}
    h = Handle(world, systems["System_Physiology"], NOTHING, 10, True)
    h.me = one
    assert h.t["StateLevels"][one] and h.t["StateLevels"][other], "it reads its own, and sees others'"
    for component, whose in (("CurrentIntent", one), ("Impressions", other), ("Traces", one)):
        with pytest.raises(Undeclared):
            h.t[component][whose]
    with pytest.raises(Undeclared):
        h.write("TraitLevels", one, {})
    with pytest.raises(Undeclared):
        h.write("StateLevels", other, {})
    with pytest.raises(Undeclared):
        h.chance(one, "anything")


def test_what_is_written_once_never_changes() -> None:
    app = begun()
    systems = {s["@name"]: s for s in rules_of().book.systems}
    h, pet = Handle(app.life.world, systems["System_Receiving"], NOTHING, 10, True), app.pets()[0]
    with pytest.raises(Undeclared):
        h.write("Beginning", pet, 99)


def test_a_change_in_place_is_noticed(monkeypatch: pytest.MonkeyPatch) -> None:
    from simulation import stepper

    def sly(h: Handle, rules: Rules, start: int, end: int) -> None:
        h.world.t["TraitLevels"][h.me]["Trait_Curiosity"] = 0.123

    app = begun()
    app.life.debug = True
    app.life.steps = 0
    monkeypatch.setitem(stepper.SYSTEMS, "System_Aging", sly)
    with pytest.raises(Undeclared, match="TraitLevels"):
        app.life.advance(app.now + 120)


# ---- Arithmetic ----


def test_the_own_arithmetic_is_as_good_as_the_library() -> None:
    for i in range(-400, 400):
        x = i * 0.0737
        assert numbers.exp2(x) == pytest.approx(2.0**x, rel=1e-14)
        assert numbers.turn_cos(x) == pytest.approx(math.cos(2 * math.pi * x), abs=1e-12)
        assert numbers.ln(numbers.exp2(x)) == pytest.approx(x * math.log(2), abs=1e-12)
    assert numbers.exp2(0.0) == 1.0 and numbers.turn_cos(0.0) == 1.0 and numbers.exp2(-5000.0) == 0.0


def test_chance_is_what_it_is_drawn_for_and_fair() -> None:
    assert numbers.drawn(1, "a", 2) == numbers.drawn(1, "a", 2) != numbers.drawn(1, "a", 3)
    draws = [numbers.drawn("fair", i) for i in range(4000)]
    assert all(0 < u < 1 for u in draws) and abs(sum(draws) / 4000 - 0.5) < 0.02
    counts = [numbers.between(u, 1, 4) for u in draws]
    assert {1, 2, 3, 4} == set(counts) and min(counts.count(n) for n in (1, 2, 3, 4)) > 800


# ---- States and learning ----


def test_opposite_pushes_both_count_and_what_finds_its_end_teaches_nothing() -> None:
    app = begun()
    pet = app.pets()[0]
    set_level(app, pet, Energy=1.0)
    act(app, "SpoonFeed", 2, other=pet)
    fed = [p for p in app.t["PushEffects"][pet] if p["state"] == "State_Energy" and p["amount"] > 0]
    assert level(app, pet, "Energy") > 0.99
    assert all(p["amount"] < 0.01 for p in fed), "only what it lost meanwhile can be made up for"


def test_it_learns_who_calmed_it_and_never_credits_itself() -> None:
    app = begun()
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    set_level(app, pet, Stress=0.9)
    act(app, "Cuddle", 5, other=pet)
    look = Look(rules_of(), handle_for(app.life, "System_Deciding", app.now), app.now)
    comforting = rules_of().dimensions["Dimension_Comforting"]
    assert look.expects(pet, comforting, owner) > 0.05 and look.expects(pet, comforting, owner, True) > 0.05
    assert all(key[0] != pet for key in app.t["Impressions"][pet]), "a cuddle speaks for whoever held it"


def test_gone_things_are_remembered_and_nowhere() -> None:
    app = begun()
    pet = app.pets()[0]
    apple_in = app.life.world.place_of(pet)
    app.ask({"addsThing": "ThingKind_Apple", "location": {"inPlace": apple_in}}, app.now + 1)
    app.life.advance(app.now + 2)
    apple = app.things(kind="ThingKind_Apple")[0]
    set_level(app, pet, Energy=0.3)
    act(app, "Feed", 4, other=pet, thing=apple)
    assert app.t["Gone"][apple] is not None and app.t["Whereabouts"][apple] is None and app.t["StateLevels"][apple] == {}
    meal = next(one for one in app.t["Occurrences"][WORLD].values() if one["event"] == "Action_Feed")
    assert meal["outcome"] == "Completed" and app.t["ThingKind"][apple] == "ThingKind_Apple"
    assert any(key[0] == apple for key in app.t["Impressions"][pet])


# ---- Need, illness and death ----


def test_a_pet_that_gets_cold_in_its_sleep_wakes_and_goes_where_it_is_warm() -> None:
    """N1: with the thinnest coat there is, asleep in the clearing on a night in January."""
    for seed in range(1, 6):
        app = begun(created=WINTER + 12 * HOUR, seed=seed, where="PlaceKind_Clearing")
        pet = app.pets()[0]
        app.t["TraitLevels"][pet] = {**app.t["TraitLevels"][pet], "Trait_CoatThickness": 0.0}
        set_level(app, pet, Tiredness=1.0)
        fatal = [e["@name"] for e in rules_of().book.all("IllnessDefinition") if e["fatalAfterHours"] is not None]
        seen: set[str] = set()
        app.life.watchers.append(lambda life, pet=pet, seen=seen: seen.update(k[0] for k in life.world.t["Ailments"][pet]))
        app.life.advance(app.now + 10 * HOUR)
        assert not seen & set(fatal), f"seed {seed}"


def test_nobody_dies_unseen_and_somebody_who_was_seen_has_the_time_there_is() -> None:
    app = begun()
    pet, rules = app.pets()[0], rules_of()
    app.life.advance(2 * DAY)
    set_level(app, pet, Energy=0.05)
    app.life.advance(2 * DAY + 5 * DAY)
    assert app.t["Death"][pet] is None, "nobody has seen it"
    one = next(a for a in app.is_ill(pet) if rules.book[a["illness"]]["fatalAfterHours"] is not None)
    saw = app.now + 1
    app.ask({"seenOn": app.t["Identity"][pet], "illness": one["illness"], "onsetSecond": one["onsetSecond"]}, saw)
    rescue = int(rules.book[one["illness"]]["rescueHours"] * HOUR)
    app.life.advance(saw + rescue)
    assert app.t["Death"][pet] is None
    app.life.advance(saw + rescue + 5)
    death = app.t["Death"][pet]
    assert death is not None and death["diedOf"] == one["serial"] and death["second"] == saw + rescue
    app.life.advance(app.now + 2 * HOUR)
    assert app.t["Ailments"][pet], "the dead keep what they had"


def test_one_meal_saves_it() -> None:
    app = begun()
    pet = app.pets()[0]
    set_level(app, pet, Energy=0.1)
    app.life.advance(app.now + 120)
    assert app.is_ill(pet)
    act(app, "SpoonFeed", 4, other=pet)
    app.life.advance(app.now + 120)
    assert not [a for a in app.is_ill(pet) if rules_of().book[a["illness"]]["fatalAfterHours"] is not None]


def test_any_number_can_be_saved_at_once() -> None:
    app = begun(4)
    owner = app.life.world.ids("Caretaker")[0]
    for pet in app.pets():
        set_level(app, pet, Energy=0.05)
        app.ask({"action": "Action_SpoonFeed", "participants": {"doer": owner, "other": pet}}, 60)
    app.life.advance(60 + MINUTE)
    assert all(level(app, pet, "Energy") > 0.45 for pet in app.pets()), "each has had a whole meal within the minute"


# ---- Bodies ----


def test_a_body_begins_with_no_more_than_there_is_and_settles_for_good() -> None:
    app = begun()
    pet, rules = app.pets()[0], rules_of()
    body = app.t["Body"][pet]
    assert shared_out(rules, body, {}) == {}
    sides = {(key[0], key[1]): set() for key in body}
    for block, address, side in body:
        sides[block, address].add(side)
    assert all(found in ({"Middle"}, {"Original", "Mirrored"}) for found in sides.values())
    app.life.advance(4 * DAY)
    ways = app.t["CommittedBody"][pet]["committedDirections"]
    assert ways and all(key in body for key in ways)
    settled = dict(app.t["CommittedBody"][pet]["committedMeasures"])
    app.life.advance(5 * DAY)
    for key, one in settled.items():
        assert app.t["Body"][pet][key[:3]]["measures"][key[3]] == one["level"]


# ---- Days that come round ----


def test_days_come_round_as_the_page_says() -> None:
    assert last_date("12-21", day_of("2026-12-21")) == day_of("2026-12-21")
    assert last_date("12-21", day_of("2026-12-20")) == day_of("2025-12-21")
    assert last_date("02-29", day_of("2026-03-05")) == day_of("2026-02-28")
    assert last_month("2026-01-31", 1, day_of("2026-01-31")) is None, "the day itself is none"
    assert last_month("2026-01-31", 1, day_of("2026-02-28")) == day_of("2026-02-28")
    assert last_month("2026-01-31", 1, day_of("2026-03-30")) == day_of("2026-02-28")
    assert last_month("2026-01-15", 3, day_of("2026-07-20")) == day_of("2026-07-15")


# ---- The words ----


def test_a_diary_never_says_a_number_or_a_name_from_the_data() -> None:
    from simulation.diary import Diary
    from simulation.players import Player

    app = begun()
    diary = Diary(app.life, app.pets()[0])
    Player(app, "playful", 7).live(3)
    lines = [line for _, day in diary.days for line in day]
    assert len(diary.days) == 3 and len(lines) > 9
    for line in lines:
        assert not re.search(r"[0-9%_{}]", line), line


def test_every_player_and_every_text_speaks_of_what_there_is() -> None:
    entries = rules_of().book.entries
    for name in ("players.json", "texts.json", "promises.json"):
        text = (HERE / "data" / name).read_text(encoding="utf-8")
        for said in re.findall(r"\b[A-Z][A-Za-z]+_[A-Z]\w+\b", text):
            assert said in entries, f"{name} speaks of {said}"


def test_a_save_has_only_what_the_schema_knows() -> None:
    app = begun(2)
    act(app, "Cuddle", 2, other=app.pets()[0])
    app.life.advance(5 * HOUR)
    classes = rules_of().book.classes
    saved = app.life.save()
    for component, table in saved["components"].items():
        for eid, value in table.items():
            assert saved["entities"][eid] in classes[component]["ownedBy"]
            for prop, held in value.items():
                f = classes[component]["fields"][prop]
                if f["kind"] == "nested":
                    for record in held if isinstance(held, list) else [held]:
                        check_record(record, f["range"])


def check_record(record: dict, range_: str) -> None:
    """That a record is one of a class, by its fields, and has every one it needs."""
    o = rules_of().book
    able = [name for name in o.data["kindsOf"][range_] if set(record) <= set(o.classes[name]["fields"])]
    able = [name for name in able if {k for k, f in o.classes[name]["fields"].items() if f["required"]} <= set(record)]
    assert able, f"{record} is no {range_}"
    fields = o.classes[able[0]]["fields"]
    for name, held in record.items():
        if fields[name]["kind"] == "nested":
            for one in held if isinstance(held, list) else [held]:
                check_record(one, fields[name]["range"])


def test_a_diary_ends_with_the_life_it_tells() -> None:
    """Whoever has died isn't hungry afterwards, in no line of that day and on no day after it."""
    from simulation.diary import Diary
    from simulation.players import Player

    app = begun()
    diary = Diary(app.life, app.pets()[0])
    Player(app, "watcher", 3).live(9)
    assert app.t["Death"][diary.pet] is not None
    last = diary.days[-1][1][-1]
    assert any(last.endswith(text.replace("{pet}", diary.name_of(diary.pet))) for text in diary.says["died"]["ill"]), last
