"""A visit as a world takes it down, plays it and remembers it, in whatever order it is told of.

The histories are the second and third of `app/Friends`' own example.
"""

from __future__ import annotations

import itertools
import json
import random
from typing import Any

import pytest

from simulation import golden, stepper
from simulation.acting import has_room_for_a_partner, lasts, related
from simulation.feeling import Surrounding
from simulation.numbers import DAY, HOUR
from simulation.players import App, habits
from simulation.receiving import waiting_inputs
from simulation.rules import Look
from simulation.sealing import said
from simulation.stepper import Life, rules_of
from simulation.stories import handle_for, tell
from simulation.world import WORLD, packed

CASES = json.loads(golden.AGREED.read_text(encoding="utf-8"))["cases"]
START = {**habits()["start"], "createdAt": 1775030400}
VISIT = "alder-7c+birch-19"
BRAMBLE = "birch/1/5"


class Phone:
    """A world with one pet and its ball, and what its app tells it. Everybody from elsewhere is named by key."""

    def __init__(self, pets: int = 1, debug: bool = False, seed: int = 7) -> None:
        app = App.begin(rules_of(), seed, START, pets, debug=debug)
        self.life, (self.pet, *self.others) = app.life, app.pets()
        self.place = self.life.world.place_of(self.pet)
        self.ball = next(one for one in self.life.world.ids("Thing") if self.t["ThingKind"][one] == "ThingKind_Ball")

    @property
    def t(self) -> Any:
        return self.life.world.t

    def told(self, payload: dict[str, Any], run: str = "1") -> dict[str, Any]:
        """What the example tells, with the ids of this world."""
        ids = {"ourPet": self.pet, "happensIn": self.place, "ourThing": self.ball, "ourRun": {"run-1": run}.get(payload.get("ourRun", ""))}
        ids["bondWith"] = {"alder/1/5": self.t["Identity"][self.pet]}.get(payload.get("bondWith", ""))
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
def test_the_histories_of_the_example(case: int, monkeypatch: pytest.MonkeyPatch) -> None:
    """After every input: who is known and how they were last seen, each visit and how far it has been played, what goes on and what our pet
    and its ball get of that, what has come of it, and how it is between the two."""
    # The example has nobody in it who wants anything by themselves. That would end a step in between.
    monkeypatch.setitem(stepper.SYSTEMS, "System_Deciding", lambda *_: None)
    phone = Phone()
    t, pet, ball = phone.t, phone.pet, phone.ball
    first = CASES[case]["steps"][0]["second"]
    phone.life.advance(600)
    began = 660 - first
    names = {pet: "alder/1/5", ball: "our ball"}

    def named(roles: dict[str, Any]) -> dict[str, str]:
        return {role: names.get(who) or t["Identity"][who] for role, who in roles.items()}

    def since(one: dict[str, Any]) -> dict[str, Any]:
        """Seconds as the example counts them, and no serials: in a world all sorts of things have those."""
        return {
            name: value - began if name.endswith("Second") or name == "second" else value for name, value in one.items() if name != "serial"
        }

    def goes_on(playing: dict[str, Any] | None) -> dict[str, Any] | None:
        if playing is None:
            return None
        gets = {}
        for who in (pet, ball):
            mine = {one["signal"]: one["level"] for one in t["Exposures"][who] if one["source"] == playing["serial"]}
            gets |= {names[who]: pytest.approx(mine)} if mine else {}
        return packed({**since(playing), "participants": named(playing["participants"])}) | {"receives": gets}

    def looks() -> dict[str, Any]:
        visits, guests = [], phone.life.world.ids("Outsider")
        for one in sorted(t["Visits"][WORLD]["visits"].values(), key=lambda one: one["serial"]):
            for brought in one["thingsBrought"]:
                number, taken = brought["bringsAlong"]["thingNumber"], brought["takenFor"]
                if taken != ball:
                    assert phone.life.world.classes[taken] == "ThingAbroad"
                    assert t["ThingKind"][taken] == brought["bringsAlong"]["broughtKind"]
                    names[taken] = f"a ThingAbroad for thing {number} of {one['visitKey']}"
            things = [{**b, "takenFor": names[b["takenFor"]]} for b in one["thingsBrought"]]
            who = {"ourPet": "alder/1/5", "guest": t["Identity"][one["guest"]], "ourHomeKey": "alder/1/2", "happensIn": "the clearing"}
            visits.append(packed({**since({k: v for k, v in one.items() if v is not None}), **who, "thingsBrought": things}))
        outsiders = {}
        for one in guests:
            lineage, seen, passing = t["Lineage"][one], t["LastSeen"][one], t["Passing"][one]["heardSecond"]
            outsiders[t["Identity"][one]] = {
                "Lineage": said({**lineage["descent"], "geneticOrigin": lineage["geneticOrigin"], "disputed": lineage["disputed"]}),
                "LastSeen": packed(since(seen)),
                **({} if passing is None else {"Passing": passing - began}),
            }
        of_it = [one for one in t["Occurrences"][WORLD].values() if {*one["participants"].values()} & {*guests}]
        after = [one for one in t["AfterEffects"][WORLD].values() if {*one["participants"].values()} & {*guests}]
        return {
            "waiting": phone.waiting(),
            "Visits": {"playing": goes_on(t["Visits"][WORLD]["playing"]), "visits": visits},
            "Outsider": outsiders,
            "Occurrences": [
                packed({k: v for k, v in since({n: x for n, x in one.items() if x is not None}).items() if k != "happensIn"})
                | {"participants": named(one["participants"])}
                | (
                    {"standings": [{**s, "contestant": named({"": s["contestant"]})[""]} for s in one["standings"]]}
                    if one["standings"]
                    else {}
                )
                for one in of_it
            ],
            "AfterEffects": [
                {"signal": one["signal"], "level": one["level"], "receiver": names[one["receiver"]], "endSecond": one["endSecond"] - began}
                for one in after
            ],
            "Relations": {
                t["Identity"][who]: {
                    **{k: v for k, v in since(two).items() if k not in ("withWhom", "localDay")},
                    "bonds": [since(bond) for bond in two.get("bonds") or ()],
                }
                for who, two in t["Relations"][pet].items()
                if who in guests
            },
        }

    def told(then: dict[str, Any]) -> dict[str, Any]:
        found = {name: then[name] for name in then if name not in ("Pairings", "Settled", "Deliveries", "Creature")}
        if "Visits" in found:
            found["Visits"] = {
                **found["Visits"],
                "visits": [{k: v for k, v in o.items() if k != "serial"} for o in found["Visits"]["visits"]],
            }
        return found

    kept = int(rules_of().world["occurrencesKeptHours"] * HOUR)
    expected, happened = looks(), []
    steps = CASES[case]["steps"]
    for number, step in enumerate(steps):
        second, payload = began + step["second"], step.get("payload")
        while second - phone.life.now > 20 * HOUR:  # nobody is away here. It is only a long time
            phone.life.step(phone.life.now + 20 * HOUR)
        if "goesOnInRun" in step:
            phone.life.begin_run(step["goesOnInRun"], second)
        elif payload:
            phone.life.ask(phone.told(payload), second, number)
        expected = {**expected, **told(step["then"])}
        if step["second"] in [one["second"] for one in steps[number + 1 : number + 2]]:
            continue  # all of one second is asked at once
        phone.life.advance(second + 1)
        found = looks()
        for one in found["Occurrences"]:
            if one not in happened:
                happened.append(one)
        lasting = [one for one in expected["Occurrences"] if one["second"] >= step["second"] - kept]
        assert without_nothing(found["Occurrences"]) == without_nothing(lasting), step["why"]
        for name in ("Visits", "AfterEffects", "waiting", "Relations", "Outsider"):
            assert without_nothing(found[name]) == without_nothing(expected[name]), (name, step["why"])
    assert happened == expected["Occurrences"] and len(happened) == (8 if case == 1 else 1)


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
    ours = {**phone.t["Lineage"][phone.pet], "ofLine": None}  # of which line somebody is no other phone tells
    assert phone.t["Lineage"][guest] == ours, "one key in two histories, and nobody is merged"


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


# ---- What it is to our pet ----


def romps(phone: Phone, seconds: int = 300, number: int = 1, **more: Any) -> dict[str, Any]:
    """Begins a romp with the guest, and says what is played then."""
    if not phone.t["Visits"][WORLD]["visits"]:
        phone.ask(meet())
    phone.ask(event(number, lastedSeconds=seconds, **more))
    return phone.t["Visits"][WORLD]["playing"]


def does(phone: Phone, who: int, action: str, seconds: int, **roles: int) -> dict[str, Any]:
    """Somebody is in the middle of something, whatever they want."""
    now = phone.life.now
    one = {"action": action, "participants": {"doer": who, **roles}, "startSecond": now, "endSecond": now + seconds}
    phone.t["CurrentActivity"][who] = {"serial": phone.life.world.serial(), **one}
    return phone.t["CurrentActivity"][who]


def test_it_is_as_if_somebody_at_home_had_been_there() -> None:
    """The same romp with somebody of the same kind who lives here: what it is given and what it makes of that is the same."""
    found = []
    for visits in (True, False):
        phone = Phone(pets=2)
        other = phone.others[0]
        phone.ask(meet() if visits else {"names": other, "petName": "Bramble"})
        began = phone.life.now + 1
        if visits:
            phone.ask(event(1, lastedSeconds=300))
            other = phone.visit()["guest"]
        else:
            for who in (phone.pet, other):
                phone.t["CurrentActivity"][who] = phone.t["CurrentIntent"][who] = None
            phone.life.step(began)
            phone.t["Relations"][phone.pet] = {}  # they haven't met before either
            does(phone, phone.pet, "Action_Romp", 300, other=other)
            phone.life.step(began)  # what reaches whom is worked out with it
        t, pet = phone.t, phone.pet
        gives = {one["signal"]: one["level"] for one in t["Exposures"][pet] if one["emitter"] == "Action_Romp"}
        phone.life.step(began + 60)  # one step, before those at home think of something else
        two = t["Relations"][pet][other]
        known = {(k[1], k[2], k[3]): one["goodFading"] for k, one in t["Impressions"][pet].items() if k[0] == other and k[2] == "Lived"}
        kind = {k[1] for k in t["Impressions"][pet] if k[0] == "Species_Morrow"}
        shared = [
            one for one in t["Experiences"][pet]["sharedExperiences"].values() if one["partner"] == other and one["event"] == "Action_Romp"
        ]
        knows = t["Familiarity"][pet][other]["known"]
        found.append((gives, {k: two[k] - began for k in ("metSecond", "togetherSecond", "apartSecond")}, set(known), kind, len(shared)))
        assert known and kind and knows > 0.0 and all(key[2] for key in known), "it was with them, and that is what it knows"
    assert found[0] == found[1] and found[0][0]["Signal_Company"] == 0.5


def test_it_remembers_who_was_there_where_and_what_they_did() -> None:
    phone = Phone()
    playing = romps(phone, 120)
    guest = phone.visit()["guest"]
    phone.life.advance(phone.life.now + 10 * 60)
    t, pet = phone.t, phone.pet
    assert t["Visits"][WORLD]["playing"] is None and guest in t["Relations"][pet]
    (one,) = [one for one in t["Experiences"][pet]["sharedExperiences"].values() if one["partner"] == guest]
    assert one["serial"] == playing["serial"] and one["event"] == "Action_Romp" and one["lastedSeconds"] == 120 and one["did"]
    look = Look(rules_of(), handle_for(phone.life, "System_Deciding", phone.life.now), phone.life.now)
    fun = rules_of().dimensions["Dimension_Fun"]
    assert look.expects(pet, fun, guest) > look.expects(pet, fun, "Species_Morrow") * fun.kind_share > 0.0, "and it was fun"
    phone.ask({"endsVisit": VISIT})
    left = phone.life.now
    phone.life.advance(left + HOUR)
    seen = t["Sightings"][pet][None, guest]
    assert seen["seenIn"] == phone.place and left <= seen["lastSecond"] <= left + 60, "where they said goodbye"


def test_the_story_of_a_friend_comes_about() -> None:
    """A month later somebody comes with another name. It is the same one, and our pet expects fun of it."""
    for seed in (1, 2, 3):
        assert all(tell("friend", seed).values())


def test_a_guest_has_only_what_it_showed() -> None:
    phone = Phone()
    looks = {"species": "Species_Morrow", "seenLevels": [{"quantity": "Trait_Tumbling", "level": 0.9}]}
    phone.ask(meet(looks=looks))
    phone.ask(thing(2, bringsAlong={"thingNumber": 2, "broughtKind": "ThingKind_Ball", "broughtBySide": "Second", "seenLevels": []}))
    guest = phone.visit()["guest"]
    look = Look(rules_of(), handle_for(phone.life, "System_Resolving", phone.life.now), phone.life.now)
    assert look.quantity(guest, "Trait_Tumbling") == 0.9 and look.kind_of(guest) == "Species_Morrow"
    others = ("Trait_MuscleStrength", "State_Tiredness", "Gene_Sociability", "Signal_Company", "Reading_Household", "Reading_Partnership")
    assert all(look.quantity(guest, name) is None for name in others if name in rules_of().sort)
    abroad = phone.visit()["thingsBrought"][0]["takenFor"]
    assert look.kind_of(abroad) == "ThingKind_Ball" and look.quantity(abroad, "State_Intact") is None


def test_what_two_do_on_a_visit_is_short() -> None:
    """At home a romp can go on for a quarter of an hour, and with a guest it can't."""
    phone = Phone(pets=2)
    phone.ask(meet())
    rules, look = rules_of(), Look(rules_of(), handle_for(phone.life, "System_Resolving", phone.life.now), phone.life.now)
    short, pet, guest = rules.world["longestOnVisitSeconds"], phone.pet, phone.visit()["guest"]
    for e in rules.actions["Creature"]:
        if "Guest" in e["otherIs"]:
            least, most = lasts(rules, look, e, pet, {"doer": pet, "other": guest})
            assert 1 <= least <= most <= short, e["@name"]
    romp = rules.book["Action_Romp"]
    assert lasts(rules, look, romp, pet, {"doer": pet, "other": phone.others[0]})[1] > short


# ---- L1: what it was doing ----


def test_what_it_was_doing_ends_and_it_wants_nothing_until_it_is_over() -> None:
    phone = Phone(pets=2)
    phone.ask(meet())
    t, pet, other = phone.t, phone.pet, phone.others[0]
    did = does(phone, pet, "Action_Wander", 900, place=phone.place)
    does(phone, other, "Action_Romp", 900, other=pet)
    playing = romps(phone, 300)
    ended = t["Occurrences"][WORLD]
    assert ended[did["serial"]]["outcome"] == "Interrupted" and ended[did["serial"]]["second"] == playing["startSecond"]
    assert t["CurrentActivity"][other] is None, "nor does anybody here go on with it"
    assert did["serial"] < playing["serial"]
    while phone.life.now < playing["endSecond"]:
        assert t["CurrentActivity"][pet] is None and t["CurrentIntent"][pet] is None
        phone.life.step(phone.life.next_boundary())
    phone.life.advance(phone.life.now + 1200)
    assert any(one["participants"]["doer"] == pet and one["second"] > playing["endSecond"] for one in ended.values()), "then it does again"


def test_a_player_can_hold_it_all_the_same_and_both_go_on() -> None:
    phone = Phone()
    playing = romps(phone, 300)
    owner = phone.life.world.ids("Caretaker")[0]
    phone.ask({"action": "Action_Cuddle", "participants": {"doer": owner, "other": phone.pet}}, 5)
    assert phone.t["CurrentActivity"][owner] and phone.t["Visits"][WORLD]["playing"] == playing
    phone.life.advance(playing["endSecond"] + 1)
    assert phone.t["Occurrences"][WORLD][playing["serial"]]["outcome"] == "Completed"


COME = "Action_ComeWhenCalled"


def test_a_call_gets_through_while_it_lives_through_a_visit() -> None:
    came = 0
    for seed in range(5, 13):
        phone = Phone(seed=seed)
        t, pet, owner = phone.t, phone.pet, phone.life.world.ids("Caretaker")[0]
        playing = romps(phone, 300, doneBy="First" if seed % 2 else "Second")
        t["TraitLevels"][pet] = {**t["TraitLevels"][pet], "Trait_Trustfulness": 0.95}
        t["StateLevels"][pet] = {**t["StateLevels"][pet], "State_Attentiveness": 1.0, "State_Tiredness": 0.1, "State_Sulking": 0.0}
        phone.ask({"action": "Action_Call", "participants": {"doer": owner, "other": pet}}, 5)
        phone.life.advance(phone.life.now + 35)
        did = {one["event"] for one in t["Occurrences"][WORLD].values() if one["participants"].get("doer") == pet}
        did.add((t["CurrentActivity"][pet] or {}).get("action"))
        assert t["Visits"][WORLD]["playing"] == playing, "and it goes on with the other"
        if COME in did:
            came += 1
            assert any(one.get("action") == COME for one in t["Traces"][pet].values()), "it can learn from that, as ever"
        phone.life.advance(playing["endSecond"] + 1)
        romp = t["Occurrences"][WORLD][playing["serial"]]
        assert (romp["outcome"], romp["second"]) == ("Completed", playing["endSecond"])
    assert came >= 6


def test_what_waits_to_be_lived_through_stops_nobody_who_comes() -> None:
    phone = Phone()
    phone.ask(meet())
    comes = does(phone, phone.pet, COME, 20, other=phone.life.world.ids("Caretaker")[0])
    phone.ask(event(1))
    assert phone.t["Visits"][WORLD]["playing"] is None and phone.t["CurrentActivity"][phone.pet] == comes
    phone.life.advance(comes["endSecond"] + 1)
    assert phone.t["Occurrences"][WORLD][comes["serial"]]["outcome"] == "Completed"
    assert phone.t["Visits"][WORLD]["playing"]["startSecond"] == comes["endSecond"]


# ---- L2: it has died ----


def dies(phone: Phone) -> None:
    phone.t["Death"][phone.pet] = {"second": phone.life.now, "localDay": "2026-04-01", "ofOldAge": True}
    phone.life.world.changed("Death", phone.pet)


def test_whoever_dies_in_the_middle_ends_it_right_there_and_what_comes_after_has_come_to_nothing() -> None:
    phone = Phone()
    playing = romps(phone, 600)
    died = phone.life.now
    dies(phone)
    phone.ask(event(2), 30)
    first, second = [one for one in phone.t["Occurrences"][WORLD].values() if one["event"] == "Action_Romp"]
    assert first["serial"] == playing["serial"] and (first["outcome"], first["second"]) == ("Interrupted", died)
    assert second["outcome"] == "Interrupted" and second["startSecond"] is None
    assert phone.visit()["eventsPlayed"] == 2 and phone.t["Visits"][WORLD]["playing"] is None


# ---- L3: nobody else has a part in it ----


def test_nobody_else_here_notices_anything_of_a_visit() -> None:
    phone = Phone(pets=2)
    other = phone.others[0]
    phone.life.world.t["Whereabouts"][other] = {"inPlace": phone.place}
    phone.life.world.changed("Whereabouts", other)
    playing = romps(phone, 300, played="Action_Tumble")
    guest = phone.visit()["guest"]
    for number in (2, 3):
        romps(phone, 300, number)
    got = []
    while phone.t["Visits"][WORLD]["playing"] or phone.visit()["eventsPlayed"] < 3:
        phone.life.step(phone.life.next_boundary())
        got += [one for one in phone.t["Exposures"][other] if guest in one["participants"].values()]
    phone.life.advance(phone.life.now + 120)
    t = phone.t
    assert got == [] and guest not in t["Familiarity"][other] and guest not in t["Relations"][other]
    assert not any(key[0] == guest for key in t["Impressions"][other]) and (None, guest) not in t["Sightings"][other]
    for one in t["Experiences"][other]["lateExperiences"].values():
        assert guest not in one["participants"].values() and one["serial"] != playing["serial"]


# ---- Partners in two homes ----


def told(theirs: str = BRAMBLE, turns: int = 1, visit: str = VISIT, **more: Any) -> dict[str, Any]:
    return {"visitKey": visit, "bondOf": theirs, "bondWith": "alder/1/5", "bondTurns": turns, **more}


def promise(phone: Phone, number: int = 1, turns: int = 1, **more: Any) -> dict[str, Any]:
    """The two promise themselves to each other on a visit, and how it is between them then."""
    romps(phone, 30, number, played="Action_PromiseEachOther", bondTurns=turns, **more)
    phone.life.advance(phone.life.now + 120)
    return between(phone)


def between(phone: Phone, key: str = BRAMBLE) -> dict[str, Any]:
    return phone.t["Relations"][phone.pet][phone.who(key)]


def look_of(phone: Phone) -> Look:
    return Look(rules_of(), handle_for(phone.life, "System_Resolving", phone.life.now), phone.life.now)


def are_partners(phone: Phone, key: str = BRAMBLE) -> bool:
    return look_of(phone).bond_of(phone.pet, phone.who(key)) is not None


def test_a_promise_begins_it_and_a_parting_ends_it_with_the_turn_that_was_agreed() -> None:
    phone = Phone()
    two = promise(phone, turns=3)
    (bond,) = two["bonds"]
    assert two["bondTurns"] == 3 and are_partners(phone) and not has_room_for_a_partner(look_of(phone), phone.pet)
    phone.ask(event(2, played="Action_PartWays", lastedSeconds=5, bondTurns=4))
    phone.life.advance(phone.life.now + 120)
    (over,) = between(phone)["bonds"]
    assert between(phone)["bondTurns"] == 4 and over["startSecond"] == bond["startSecond"] < over["endedSecond"] and not are_partners(phone)


@pytest.mark.parametrize("more", [{"outcome": "Interrupted"}, {"outcome": "Declined", "lastedSeconds": 0}])
def test_only_a_promise_that_was_completed_is_one(more: dict[str, Any]) -> None:
    phone = Phone()
    phone.ask(meet())
    phone.ask(event(1, played="Action_PromiseEachOther", bondTurns=1, **more))
    phone.life.advance(phone.life.now + 120)
    assert all(not two.get("bondTurns") for two in phone.t["Relations"][phone.pet].values())


def test_whatever_order_it_is_told_in_the_highest_turn_counts() -> None:
    found = []
    for turns in itertools.permutations((1, 2, 3)):
        phone = Phone()
        phone.ask(meet())
        for one in turns:
            phone.ask(told(turns=one))
        found.append((between(phone)["bondTurns"], are_partners(phone)))
    assert set(found) == {(3, True)}


def test_told_of_a_bond_that_was_never_here_begins_it_now_and_its_end_is_only_a_number() -> None:
    phone = Phone()
    phone.ask(meet())
    romps(phone, 60)
    phone.life.advance(phone.life.now + 2 * HOUR)
    phone.ask(told(turns=1))
    now, two = phone.life.now, between(phone)
    assert two["bonds"] == [{"startSecond": now}] and two["togetherSecond"] == two["apartSecond"] == now > two["metSecond"]
    other = Phone()
    other.ask(meet())
    other.ask(told(turns=2))
    assert between(other)["bondTurns"] == 2 and not between(other).get("bonds")


def test_one_too_many_is_over_at_once_and_the_one_it_has_stays() -> None:
    phone = Phone()
    promise(phone)
    phone.ask(meet("another", key="cedar/1/5", lineages=[{"key": "cedar/1/5", "foundedIn": "cedar"}]))
    phone.ask(told("cedar/1/5", 1, "another"))
    two = between(phone, "cedar/1/5")
    assert two["bondTurns"] == 2 and two["bonds"][0]["startSecond"] == two["bonds"][0]["endedSecond"]
    assert are_partners(phone) and not are_partners(phone, "cedar/1/5")


@pytest.mark.parametrize("kin", [True, False, None])
def test_a_close_relative_is_none_and_not_knowing_is_no_reason(kin: bool | None) -> None:
    phone = Phone()
    mine = phone.t["Identity"][phone.pet]
    parents = {True: {"firstParentKey": mine, "secondParentKey": "birch/1/5"}, False: {"foundedIn": "birch"}, None: {}}[kin]
    phone.ask(meet(key="birch/1/9", lineages=[{"key": "birch/1/9", "geneticOrigin": "birch/o", **parents}]))
    assert related(look_of(phone), phone.pet, phone.who("birch/1/9"), 2) is kin
    phone.ask(told("birch/1/9"))
    assert are_partners(phone, "birch/1/9") == (kin is not True)


def test_a_death_elsewhere_sets_it_free_and_whoever_comes_after_that_lives() -> None:
    phone = Phone(pets=2)
    promise(phone)
    phone.ask(meet("sister", key="birch/1/9", lineages=[{"key": "birch/1/9", "foundedIn": "birch"}]))
    phone.ask(told(turns=1, visit="sister", hasDied=True))
    died = phone.t["Passing"][phone.who(BRAMBLE)]
    assert died == {"heardSecond": phone.life.now, "localDay": "2026-04-01"}
    assert between(phone)["bondTurns"] == 1, "nobody writes the end that a death is"
    assert not are_partners(phone) and has_room_for_a_partner(look_of(phone), phone.pet)
    surrounds = Surrounding(handle_for(phone.life, "System_Surrounding", phone.life.now), rules_of(), phone.life.now)
    assert ("2026-04-01", phone.who(BRAMBLE)) in surrounds.days_of(phone.pet, "Lost"), "and that is the day on which it is remembered"
    phone.ask(meet("alive"))
    assert are_partners(phone), "it has come, so it lives"
    for visit in (VISIT, "sister"):
        phone.ask(told(turns=1, visit=visit, hasDied=True))
    assert are_partners(phone), "an old word"
    phone.ask(told(turns=1, visit="alive", hasDied=True))
    assert are_partners(phone), "and so is one of the visit on which it came"


def test_who_has_found_somebody_else_by_then_keeps_that_one() -> None:
    for finds in (True, False):
        phone = Phone(pets=2)
        promise(phone)
        phone.ask(meet("sister", key="birch/1/9", lineages=[{"key": "birch/1/9", "foundedIn": "birch"}]))
        phone.ask(told(turns=1, visit="sister", hasDied=True))
        other, now = phone.others[0], phone.life.now
        for one, two in ((phone.pet, other), (other, phone.pet)) if finds else ():
            both = {"withWhom": two, "localDay": "2026-04-01", **dict.fromkeys(("metSecond", "togetherSecond", "apartSecond"), now)}
            phone.t["Relations"][one] = {**phone.t["Relations"][one], two: {**both, "bondTurns": 1, "bonds": [{"startSecond": now}]}}
        phone.ask(meet("alive"))
        assert are_partners(phone) != finds and between(phone)["bondTurns"] == (2 if finds else 1)
        assert between(phone)["bonds"][0].get("endedSecond") == (phone.life.now if finds else None)
        assert not finds or look_of(phone).bond_of(phone.pet, other) and look_of(phone).bond_of(other, phone.pet)


def test_it_ends_by_time_once_they_have_had_nothing_of_each_other_for_so_long() -> None:
    """After exactly `bondsKeptDays`, and not before (L4)."""
    phone = Phone()
    together = promise(phone)["togetherSecond"]
    ends = together + int(rules_of().world["bondsKeptDays"] * DAY)
    while phone.life.now < ends - 20 * HOUR:
        phone.life.step(phone.life.now + 20 * HOUR)
    phone.life.step(ends - 1)
    assert are_partners(phone)
    phone.life.step(ends)
    assert between(phone)["bondTurns"] == 2 and between(phone)["bonds"][0]["endedSecond"] == ends


def test_told_of_somebody_nobody_knows_and_of_a_pet_that_is_not_here() -> None:
    phone = Phone()
    phone.ask(meet())
    phone.ask(told("birch/1/77"))
    unknown, now = phone.who("birch/1/77"), phone.life.now
    assert phone.t["Lineage"][unknown]["descent"] is None and are_partners(phone, "birch/1/77")
    assert between(phone, "birch/1/77")["metSecond"] == now and between(phone, "birch/1/77")["localDay"] == "2026-04-01"
    there = set(phone.life.world.classes)
    phone.ask({**told("birch/1/78"), "bondWith": "nobody"})
    phone.ask(told(phone.t["Identity"][phone.pet]))
    assert set(phone.life.world.classes) == there


# ---- Toys ----


def test_our_ball_wears_out_as_at_home_and_theirs_is_nobodys_here() -> None:
    phone = Phone()
    phone.ask(meet())
    phone.ask(thing(1, ourThing="our ball"))
    phone.ask(thing(2))
    intact = phone.t["StateLevels"][phone.ball]["State_Intact"]
    phone.life.advance(phone.life.now + 600)
    by_itself = intact - phone.t["StateLevels"][phone.ball]["State_Intact"]
    before, abroad = phone.t["StateLevels"][phone.ball]["State_Intact"], phone.visit()["thingsBrought"][1]["takenFor"]
    romps(phone, 600, played="Action_ChaseTogether", withThing=1)
    phone.life.advance(phone.life.now + 660)
    after = phone.t["StateLevels"][phone.ball]["State_Intact"]
    assert before - after > by_itself
    romps(phone, 60, 2, played="Action_ChaseTogether", withThing=2)
    phone.life.advance(phone.life.now + 120)
    t = phone.t
    assert abroad in t["Familiarity"][phone.pet] and any(key[0] == abroad for key in t["Impressions"][phone.pet])
    assert abroad not in t["StateLevels"] and abroad not in t["Whereabouts"]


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
    texts = []
    for debug in (False, True):
        phone = Phone(pets=2, debug=debug)
        for payload in TOLD:
            phone.ask(payload, 20)
        phone.ask(event(4, played="Action_Race", didBetter="Second", doneBy="Second", lastedSeconds=60))
        phone.ask(told(turns=1))
        phone.ask(told("birch/1/9", 1, hasDied=True))
        phone.ask(event(5, played="Action_Tumble", seenLevels=[{"quantity": "Trait_Tumbling", "level": 0.7}], doneBy="Second"))
        phone.ask(event(6, played="Action_PartWays", lastedSeconds=5, bondTurns=2))
        phone.life.advance(phone.life.now + 20 * 60)
        assert (
            waiting_inputs(phone.life.world, rules_of())[0] == []
            and phone.visit()["eventsPlayed"] == 6
            and between(phone)["bondTurns"] == 2
        )
        texts.append(phone.life.world.text())
    assert texts[0] == texts[1]
