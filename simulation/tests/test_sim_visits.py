"""A visit as a world takes it down: who comes, what is shared, what they did and when it was over, in whatever order it gets here.

The histories are the second and third of `app/Friends`' own example. What is played of them, and bonds, are left out until that is built.
"""

from __future__ import annotations

import json
import random
from typing import Any

import pytest

from simulation import golden
from simulation.numbers import HOUR
from simulation.players import App, habits
from simulation.receiving import waiting_inputs
from simulation.sealing import said
from simulation.stepper import Life, rules_of
from simulation.world import WORLD, packed

CASES = json.loads(golden.AGREED.read_text(encoding="utf-8"))["cases"]
START = {**habits()["start"], "createdAt": 1775030400}
VISIT = "alder-7c+birch-19"


class Phone:
    """A world with one pet and its ball, and what its app tells it. Everybody from elsewhere is named by key."""

    def __init__(self) -> None:
        app = App.begin(rules_of(), 7, START)
        self.life, (self.pet,) = app.life, app.pets()
        self.place = self.life.world.place_of(self.pet)
        self.ball = next(one for one in self.life.world.ids("Thing") if self.t["ThingKind"][one] == "ThingKind_Ball")

    @property
    def t(self) -> Any:
        return self.life.world.t

    def told(self, payload: dict[str, Any], run: str = "1") -> dict[str, Any]:
        """What the example tells, with the ids of this world."""
        ids = {"ourPet": self.pet, "happensIn": self.place, "ourThing": self.ball, "ourRun": {"run-1": run}.get(payload.get("ourRun", ""))}
        mine = {name: ids[name] or payload[name] for name in ids if name in payload}
        return json.loads(json.dumps({**payload, **mine}))

    def ask(self, payload: dict[str, Any], after: int = 1) -> None:
        second = self.life.now + after
        self.life.ask(self.told(payload), second)
        self.life.advance(second + 1)

    def who(self, key: str) -> int:
        (found,) = [one for one in self.life.world.ids("Outsider") if self.t["Identity"][one] == key]
        return found

    def visit(self, key: str = VISIT) -> dict[str, Any]:
        return self.t["Visits"][WORLD]["visits"][key]

    def waiting(self) -> int:
        return sum(1 for one in self.t["PendingInputs"][WORLD]["pendingInputs"].values() if one.get("appliedSecond") is None)


def meet(visit: str = VISIT, **comes: Any) -> dict[str, Any]:
    found = next(s["payload"] for s in CASES[1]["steps"] if s.get("payload", {}).get("visitKey") == VISIT and "introduces" in s["payload"])
    return {**found, "visitKey": visit, "introduces": {**found["introduces"], **comes}}


def event(number: int, **more: Any) -> dict[str, Any]:
    levels = {"seenLevels": more.pop("seenLevels")} if "seenLevels" in more else {}
    shares = {
        "eventNumber": number,
        "played": "Action_Romp",
        "doneBy": "First",
        "outcome": "Completed",
        "secondsIn": 5,
        "lastedSeconds": 30,
    }
    return {"visitKey": VISIT, "shares": {**shares, **more}, **levels}


def thing(number: int, **more: Any) -> dict[str, Any]:
    return {"visitKey": VISIT, "bringsAlong": {"thingNumber": number, "broughtKind": "ThingKind_Ball", "broughtBySide": "Second"}, **more}


# ---- The example ----


@pytest.mark.parametrize("case", [1, 2])
def test_the_histories_of_the_example(case: int) -> None:
    """After every input: who is known, how they were last seen, and each visit, but for how far it has been played."""
    phone = Phone()
    began, serials = phone.life.now - CASES[case]["steps"][0]["second"] + 60, []
    abroad: dict[int, str] = {}

    def looks() -> dict[str, Any]:
        t = phone.t
        visits = []
        for one in sorted(t["Visits"][WORLD]["visits"].values(), key=lambda one: one["serial"]):
            serials.append(one["serial"])
            for brought in one["thingsBrought"]:
                if brought["takenFor"] != phone.ball:
                    assert phone.life.world.classes[brought["takenFor"]] == "ThingAbroad"
                    assert t["ThingKind"][brought["takenFor"]] == brought["bringsAlong"]["broughtKind"]
                    abroad[brought["takenFor"]] = f"a ThingAbroad for thing {brought['bringsAlong']['thingNumber']} of {one['visitKey']}"
            things = [{**b, "takenFor": {phone.ball: "our ball", **abroad}[b["takenFor"]]} for b in one["thingsBrought"]]
            named = {"ourPet": "alder/1/5", "guest": t["Identity"][one["guest"]], "ourHomeKey": "alder/1/2", "happensIn": "the clearing"}
            since = {name: one[name] - began for name in ("startSecond", "endedSecond") if one.get(name) is not None}
            whole = packed({**one, **named, **since, "thingsBrought": things})
            visits.append({name: value for name, value in whole.items() if name not in ("serial", "eventsPlayed")})
        outsiders = {}
        for one in phone.life.world.ids("Outsider"):
            lineage, seen = t["Lineage"][one], t["LastSeen"][one]
            outsiders[t["Identity"][one]] = {
                "Lineage": said({**lineage["descent"], "geneticOrigin": lineage["geneticOrigin"], "disputed": lineage["disputed"]}),
                "LastSeen": packed({**seen, "seenSecond": seen["seenSecond"] - began}),
            }
        return {"Visits": visits, "Outsider": outsiders, "waiting": phone.waiting()}

    def told(then: dict[str, Any]) -> dict[str, Any]:
        """The same of the example."""
        found = {name: then[name] for name in ("waiting", "Outsider") if name in then}
        if "Outsider" in found:
            found["Outsider"] = {key: {n: v for n, v in one.items() if n != "Passing"} for key, one in found["Outsider"].items()}
        if "Visits" in then:
            left_out = ("serial", "eventsPlayed")
            found["Visits"] = [
                {n: [{k: v for k, v in b.items()} for b in v] if n == "thingsBrought" else v for n, v in one.items() if n not in left_out}
                for one in then["Visits"]["visits"]
            ]
        return found

    expected = looks()
    for step in CASES[case]["steps"]:
        second, payload = began + step["second"], step.get("payload")
        while second - phone.life.now > 20 * HOUR:  # nobody is away here. It is only a long time
            phone.life.step(phone.life.now + 20 * HOUR)
        if "goesOnInRun" in step:
            phone.life.begin_run(step["goesOnInRun"], second)
        elif payload and "bondOf" not in payload:
            phone.life.ask(phone.told(payload), second)
        phone.life.advance(second + 1)
        then = told(step["then"])
        if payload and "bondOf" in payload or case == 2 and "waiting" in then:
            then.pop("waiting", None)
        expected = {**expected, **then}
        found = looks()
        if case == 1:
            assert found["waiting"] == expected["waiting"], step["why"]
        assert {name: without_nothing(found[name]) for name in ("Visits", "Outsider")} == {
            name: without_nothing(expected[name]) for name in ("Visits", "Outsider")
        }, step["why"]
    assert len(set(serials)) == len(looks()["Visits"]) == (2 if case == 1 else 4)


def without_nothing(value: Any) -> Any:
    """An empty list and none at all are the same."""
    if isinstance(value, dict):
        return {k: without_nothing(v) for k, v in value.items() if v != [] and v is not None}
    return [without_nothing(v) for v in value] if isinstance(value, list) else value


# ---- Whatever order it gets here in ----


TOLD = [
    meet(),
    thing(1, ourThing="our ball"),
    thing(2),
    event(1, seenLevels=[{"quantity": "State_Tiredness", "level": 0.2}]),
    event(2, withThing=1, played="Action_ChaseTogether"),
    event(3, outcome="Declined", lastedSeconds=0),
    {"endsVisit": VISIT},
]


def test_any_order_comes_to_the_same() -> None:
    chance, found = random.Random(3), []
    for _ in range(6):
        phone, told = Phone(), list(TOLD)
        for payload in told:
            phone.ask(payload)
        seen = said(packed(phone.visit()))
        found.append({name: seen[name] for name in ("events", "ourSide", "theirHomeKey", "ourHomeKey")})
        found[-1]["things"] = [(b["bringsAlong"]["thingNumber"], phone.life.world.classes[b["takenFor"]]) for b in seen["thingsBrought"]]
        found[-1]["over"] = phone.visit()["endedSecond"] is not None
        assert phone.waiting() == 0 and phone.life.world.classes[phone.visit()["guest"]] == "Outsider"
        chance.shuffle(TOLD)
    assert all(one == found[0] for one in found) and found[0]["over"]
    assert found[0]["things"] == [(1, "Thing"), (2, "ThingAbroad")]


def test_what_waits_makes_no_boundary_and_is_given_up_with_time() -> None:
    phone, other = Phone(), Phone()
    began = phone.life.now
    phone.ask(event(1))
    other.life.ask({"names": other.pet, "petName": "Pip"}, began + 1)
    for one in (phone, other):
        one.life.advance(began + 2 * HOUR)
    assert phone.life.steps - other.life.steps in range(-3, 4), "it waits, and nobody looks for it every second"
    assert phone.waiting() == 1
    kept = int(rules_of().world["inputsKeptHours"] * HOUR)
    while phone.life.now < began + kept + 2 * HOUR:
        phone.life.step(phone.life.now + 12 * HOUR)
    assert phone.waiting() == 0
    phone.ask(meet())
    assert phone.visit()["events"] == []


def test_the_same_again_does_nothing() -> None:
    phone = Phone()
    for payload in TOLD:
        phone.ask(payload)
    before, seen = phone.t["Visits"][WORLD], dict(phone.t["LastSeen"])
    there = set(phone.life.world.classes)
    for payload in TOLD:
        phone.ask(payload)
    assert phone.t["Visits"][WORLD]["visits"] == before["visits"] and phone.t["LastSeen"] == seen and set(phone.life.world.classes) == there


# ---- Who comes ----


def test_somebody_met_before_is_the_same_one_however_they_look_by_now() -> None:
    phone = Phone()
    looks = {"nameShown": "Bramble", "species": "Species_Morrow", "signsSeen": ["WarningSign_B", "WarningSign_A"]}
    portrait = {"occasion": "Hatching", "stage": "LifeStage_Hatchling", "ageSeconds": 0, "looks": looks}
    phone.ask(meet(looks=looks, showsPortraits=[portrait]))
    guest = phone.visit()["guest"]
    phone.t["Passing"][guest] = {"heardSecond": phone.life.now, "localDay": "2026-04-01"}
    later = {**portrait, "looks": {**looks, "nameShown": "Another"}}
    phone.ask(meet("another", looks={"nameShown": "Sir Bramble", "species": "Species_Morrow"}, showsPortraits=[later]))
    assert phone.visit("another")["guest"] == guest and phone.visit("another")["serial"] > phone.visit()["serial"]
    assert phone.t["LastSeen"][guest]["lastSeen"] == {"nameShown": "Sir Bramble", "species": "Species_Morrow"}
    assert phone.t["Passing"][guest]["heardSecond"] is None, "whoever comes lives"
    (kept,) = phone.t["Portraits"][guest].values()
    assert kept["looks"]["nameShown"] == "Bramble", "a portrait is made once"


def test_a_copy_of_our_own_is_somebody_from_elsewhere() -> None:
    phone = Phone()
    key = phone.t["Identity"][phone.pet]
    lineage = {"key": key, "foundedIn": "world-7", "geneticOrigin": key}
    for visit in ("one", "two"):
        phone.ask(meet(visit, key=key, lineages=[lineage]))
    guest = phone.visit("one")["guest"]
    assert phone.life.world.classes[guest] == "Outsider" and phone.visit("two")["guest"] == guest
    assert phone.t["Lineage"][guest] == phone.t["Lineage"][phone.pet], "one key in two histories, and nobody is merged"


def test_a_visit_of_another_run_never_begins() -> None:
    phone = Phone()
    phone.life.begin_run("2", phone.life.now + 1)
    phone.ask(meet())
    assert phone.t["Visits"][WORLD]["visits"] == {} and phone.life.world.ids("Outsider") == []


def test_as_the_app_starts_whatever_was_under_way_is_over() -> None:
    phone = Phone()
    phone.ask(meet())
    phone.life = Life.go_on(json.loads(phone.life.world.text()), rules_of())
    second = phone.life.now + 30
    phone.life.begin_run("2", second)
    phone.life.ask(phone.told(meet("new"), run="2"), second)
    phone.life.advance(second + 1)
    assert phone.visit()["endedSecond"] == second and phone.visit("new")["endedSecond"] is None


# ---- Saved ----


def test_it_is_the_same_saved_in_between_and_stored_in_any_order() -> None:
    from simulation.tests.test_sim_same_life import shuffled

    texts = []
    for how in ("at once", "saved"):
        phone, chance = Phone(), random.Random(2)
        for payload in [TOLD[-1], *TOLD[:-1]]:
            phone.ask(payload, 20)
            if how == "saved":
                phone.life = Life.go_on(shuffled(json.loads(phone.life.world.text()), chance), rules_of())
        texts.append(phone.life.world.text())
    assert texts[0] == texts[1]


def test_nothing_is_read_or_written_that_is_not_declared() -> None:
    phone = Phone()
    phone.life.debug = True
    for payload in TOLD:
        phone.ask(payload)
    assert waiting_inputs(phone.life.world, rules_of())[0] == []
