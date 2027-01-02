"""An egg from a friend: what a world believes, when it lets the egg begin, whom it comes from, and that it lives like any other.

The pairing is the one in `app/Friends`' own example, whose history is played here step by step as well.
"""

from __future__ import annotations

import copy
import json
from typing import Any

import pytest

from simulation import golden
from simulation.acting import are_kin
from simulation.book import ROOT
from simulation.friends import Friends
from simulation.numbers import DAY, HOUR
from simulation.receiving import Receiving
from simulation.rules import Look
from simulation.sealing import number, said, seal
from simulation.stepper import Life, rules_of
from simulation.stories import Telling, handle_for
from simulation.world import NOTHING, WORLD, Handle, packed, unpacked

CASE = json.loads(golden.AGREED.read_text(encoding="utf-8"))["cases"][0]
AGREED = CASE["pairings"]["agreed"]
YES = CASE["steps"][2]["payload"] | {"approves": AGREED}
CHILD = AGREED["children"][0]["childKey"]
SECRET = "".join(map(chr, range(32)))
THEIRS = AGREED["secondSide"]["parentKey"]
START = 40 * DAY


def sealed(pairing: dict[str, Any]) -> str:
    """Our seal under one as it is written. `seal` has it as a world holds it."""
    return seal(unpacked(pairing), SECRET)


def begun(room: bool = True, debug: bool = False) -> Telling:
    """The world of the recorded life, before anything was asked of it. It is full, unless there is to be room."""
    told = golden.told("egg-from-a-friend")
    told["@graph"][0] |= {"inputs": [], "arrivals": []}
    if room:
        next(e for e in told["@graph"] if e["@id"] == "life:Wood").pop("reservations")
    telling = Telling(told, rules_of(), 4)
    telling.life.debug = debug
    return telling


def ask(life: Life, payload: dict[str, Any], after: int = 1) -> None:
    life.ask(payload, life.now + after)
    life.advance(life.now + after + 1)


def claim(at: dict[str, int], key: str = CHILD) -> dict[str, Any]:
    return {"claimsChild": key, "location": at}


def claimed(telling: Telling) -> int:
    ask(telling.life, YES)
    before = set(telling.life.world.ids("Creature"))
    ask(telling.life, claim({"inPlace": telling.ids["life:Glade"]}))
    (egg,) = set(telling.life.world.ids("Creature")) - before
    return egg


def of_key(life: Life, key: str) -> int:
    (who,) = [one for name in ("Creature", "Outsider") for one in life.world.ids(name) if life.world.t["Identity"][one] == key]
    return who


# ---- The seal ----


def test_a_seal_is_the_same_everywhere() -> None:
    """Against what SIMULATION.md has to compare with, and what app/Friends has."""

    def plain(value: Any) -> Any:
        if isinstance(value, dict):
            return {k.removeprefix("life:"): plain(v) for k, v in value.items() if not k.startswith("@")}
        return [plain(v) for v in value] if isinstance(value, list) else value.removeprefix("life:") if isinstance(value, str) else value

    def pairings(value: Any) -> list[dict[str, Any]]:
        if isinstance(value, dict):
            return ([value] if "pairingKey" in value else []) + [one for v in value.values() for one in pairings(v)]
        return [one for v in value for one in pairings(v)] if isinstance(value, list) else []

    story = json.loads((ROOT / "ontology" / "samples" / "stories" / "lost-connection.jsonld").read_text(encoding="utf-8"))
    seals = {sealed(plain(one)) for one in pairings(story)}
    assert seals == {"9036620e71a6dc871547438ee3e88dbccf3d78bf4f0e5e1dcb9c9b86a8cbe636"}
    assert sealed(AGREED) == YES["returnsSeal"]


@pytest.mark.parametrize(
    ("x", "written"),
    [
        (0.0, "0"),
        (-0.0, "0"),
        (1.0, "1"),
        (-4.5, "-4.5"),
        (100.0, "100"),
        (1e20, "100000000000000000000"),
        (1e21, "1e+21"),
        (1e-6, "0.000001"),
        (1e-7, "1e-7"),
        (1.5e-9, "1.5e-9"),
        (333333333.33333329, "333333333.3333333"),
        (9007199254740992.0, "9007199254740992"),
        (5e-324, "5e-324"),
        (1.7976931348623157e308, "1.7976931348623157e+308"),
    ],
)
def test_numbers_are_written_as_rfc_8785_has_them(x: float, written: str) -> None:
    assert number(x) == written


def test_in_which_order_ancestors_were_told_makes_no_difference_to_a_seal() -> None:
    """`Home` has them letter by letter, whatever order they came in."""
    told = copy.deepcopy(AGREED)
    told["firstSide"]["lineages"] += [{"key": "z/1/9"}, {"key": "z/1/1", "foundedIn": "z"}]
    other = copy.deepcopy(told)
    other["firstSide"]["lineages"].reverse()
    assert sealed(told) == sealed(other) != sealed(AGREED)


def test_a_seal_fits_what_was_saved_and_gone_on_from() -> None:
    telling = begun()
    ask(telling.life, YES)
    again = Life.go_on(json.loads(telling.life.world.text()), rules_of())
    (kept,) = again.world.t["Pairings"][WORLD].values()
    assert seal(kept, SECRET) == YES["returnsSeal"]


# ---- The example ----


def test_the_history_of_the_example() -> None:
    """`Golden/life.json`, its first case: every input at its second, and after each of them all that changed and nothing else."""
    telling = begun(room=False)
    life, t = telling.life, telling.life.world.t
    glade = telling.ids["life:Glade"]

    def by_key(lineage: dict[str, Any]) -> dict[str, Any]:
        descent = dict(lineage["descent"] or {})
        parents = {f"{name}Key": t["Identity"][descent.pop(name)] for name in ("firstParent", "secondParent") if name in descent}
        return said(packed({**lineage, **parents, **descent, "descent": None}))

    def looks() -> dict[str, Any]:
        eggs = {}
        for one in life.world.ids("Creature"):
            if t["Hatching"][one]["hatchedSecond"] is None:
                eggs[t["Identity"][one]] = {
                    "Identity": {"key": t["Identity"][one]},
                    "CreatureKind": {"species": t["CreatureKind"][one]},
                    "Lineage": by_key(t["Lineage"][one]),
                    "Pethood": {"isPet": t["Pethood"][one]},
                    "Beginning": {"beganSecond": t["Beginning"][one] - START},
                    "Whereabouts": {"whereabouts": {"inPlace": {glade: "the clearing"}[t["Whereabouts"][one]["inPlace"]]}},
                    "Genome": said(packed(t["Genome"][one])),
                }
        return {
            "Pairings": list(t["Pairings"][WORLD]),
            "Settled": [{**one, "second": one["second"] - START} for one in t["Settled"][WORLD].values()],
            "Deliveries": [
                {**one, "child": t["Identity"][one["child"]], "claimedSecond": one["claimedSecond"] - START}
                for home in life.world.ids("Home")
                for one in t["Deliveries"][home].values()
            ],
            "Outsider": {t["Identity"][one]: {"Lineage": by_key(t["Lineage"][one])} for one in life.world.ids("Outsider")},
            "Creature": eggs,
        }

    before, full = looks(), True
    for step in CASE["steps"]:
        payload = dict(step["payload"])
        if "approves" in payload:
            payload["approves"] = CASE["pairings"][payload["approves"]]
        else:
            payload["location"] = {"inPlace": glade}
            if full and step["then"]:  # by now there is room
                life.ask({"movesCreature": telling.ids["life:Linnet"], "location": {"inPlace": telling.ids["life:Room"]}}, life.now + 1)
                full = False
        life.ask(payload, START + step["second"])
        life.advance(START + step["second"] + 1)
        now = looks()
        assert {name: value for name, value in now.items() if value != before[name]} == step["then"], step["why"]
        before = now


# ---- What a world believes ----


def test_nothing_else_is_believed() -> None:
    telling = begun()
    life, t = telling.life, telling.life.world.t
    elsewhere = copy.deepcopy(AGREED)
    elsewhere["firstSide"]["worldKey"] = "elsewhere"
    for payload in (
        {**YES, "returnsSeal": YES["returnsSeal"][::-1]},
        {**YES, "returnsSeal": ""},
        {**YES, "approves": elsewhere, "returnsSeal": sealed(elsewhere)},
    ):
        ask(life, payload)
    assert t["Pairings"][WORLD] == {} and t["Settled"][WORLD] == {}


def test_what_is_known_is_never_changed_by_another_of_that_key() -> None:
    telling = begun()
    life, t = telling.life, telling.life.world.t
    ask(life, YES)
    kept, other = t["Pairings"][WORLD], copy.deepcopy(AGREED)
    other["children"][0]["species"] = "Species_Other"
    ask(life, {**YES, "approves": other, "returnsSeal": sealed(other)})
    assert t["Pairings"][WORLD] is kept


def test_what_is_known_already_needs_no_seal_to_be_final() -> None:
    telling = begun()
    life, t = telling.life, telling.life.world.t
    ask(life, YES)
    t["Settled"][WORLD] = {}
    ask(life, {"approves": AGREED, "seal": YES["seal"]})
    assert [(one["became"], one["seal"]) for one in t["Settled"][WORLD].values()] == [("Final", YES["seal"])]


# ---- Claiming ----


def test_whoever_was_given_up_never_comes() -> None:
    telling = begun()
    life, t = telling.life, telling.life.world.t
    ask(life, YES)
    offer = AGREED["firstSide"]["offerKey"]
    t["Settled"][WORLD] = {**t["Settled"][WORLD], (offer, "Withdrawn"): {"offerKey": offer, "became": "Withdrawn", "second": life.now}}
    ask(life, claim({"inPlace": telling.ids["life:Glade"]}))
    assert len(life.world.ids("Creature")) == 2 and life.world.ids("Outsider") == []


def test_it_comes_only_to_the_home_it_is_for() -> None:
    telling = begun()
    life = telling.life
    ask(life, YES)
    for where in ({"inPlace": telling.ids["life:Room"]}, {"inPlace": 9999}, {"heldBy": telling.ids["life:Owner"]}, {"insideThing": 9999}):
        ask(life, claim(where))
        assert len(life.world.ids("Creature")) == 2
    ask(life, {"comes": telling.ids["life:Owner"], "location": {"inPlace": telling.ids["life:Glade"]}})
    ask(life, claim({"heldBy": telling.ids["life:Owner"]}))
    assert len(life.world.ids("Creature")) == 3, "straight into somebody's hands, who is there"


def test_a_full_home_leaves_no_trace_and_a_kept_place_is_its_own() -> None:
    telling = begun(room=False)
    life, t, wood = telling.life, telling.life.world.t, telling.ids["life:Wood"]
    ask(life, YES)
    there, kept = set(life.world.classes), t["Reservations"][wood]
    ask(life, claim({"inPlace": telling.ids["life:Glade"]}))
    assert set(life.world.classes) == there and t["Deliveries"][wood] == {} and t["Reservations"][wood] == kept
    offer = AGREED["firstSide"]["offerKey"]
    t["Reservations"][wood] = {**kept, offer: {"offerKey": offer}}
    life.world.changed("Reservations", wood)
    ask(life, claim({"inPlace": telling.ids["life:Glade"]}))
    assert list(t["Deliveries"][wood]) == [CHILD] and t["Reservations"][wood] == kept


# ---- Whose child it is ----


def test_its_parents_are_who_they_are_and_its_genes_are_what_was_agreed() -> None:
    telling = begun()
    egg = claimed(telling)
    life, t = telling.life, telling.life.world.t
    pall, lull = telling.ids["life:Pall"], of_key(life, THEIRS)
    assert t["Lineage"][egg]["descent"] == {"firstParent": pall, "secondParent": lull}
    assert life.world.classes[lull] == "Outsider" and t["Lineage"][lull]["descent"] == {"foundedIn": AGREED["secondSide"]["worldKey"]}
    assert said(packed(t["Genome"][egg])) == {name: AGREED["children"][0][name] for name in ("firstSet", "secondSet")}
    look = Look(rules_of(), handle_for(life, "System_Resolving", life.now), life.now)
    assert are_kin(look, egg, pall, 2) and are_kin(look, egg, lull, 2)
    assert not are_kin(look, pall, lull, 2) and not are_kin(look, egg, telling.ids["life:Linnet"], 2)


def learns(*told: dict[str, Any]) -> tuple[Life, Friends]:
    life = begun().life
    hands = Receiving(Handle(life.world, rules_of().book["System_Receiving"], NOTHING, life.now, False), rules_of(), life.now)
    for one in told:
        hands.get_to_know([one], [])
    return life, hands


def test_what_was_missing_is_filled_in_and_a_parent_nobody_tells_of_is_only_a_key() -> None:
    life, _ = learns(
        {"key": "b/1/9"},
        {"key": "b/1/9", "geneticOrigin": "o"},
        {"key": "b/1/9", "geneticOrigin": "o", "firstParentKey": "b/1/2", "secondParentKey": "a/1/1"},
    )
    t, who = life.world.t, of_key(life, "b/1/9")
    mother, father = of_key(life, "b/1/2"), of_key(life, "a/1/1")
    assert t["Lineage"][who] == {
        "descent": {"firstParent": mother, "secondParent": father},
        "geneticOrigin": "o",
        "ofLine": None,
        "disputed": None,
    }
    assert father < mother, "they come letter by letter"
    assert t["Lineage"][mother]["descent"] is None and t["Lineage"][mother]["geneticOrigin"] is None


@pytest.mark.parametrize(
    "second",
    [
        {"firstParentKey": "b/1/2", "secondParentKey": "b/1/4"},
        {"geneticOrigin": "another"},
        {"foundedIn": "b"},
        {"firstParentKey": "b/1/2", "secondParentKey": "b/1/3", "geneticOrigin": "o", "disputed": True},
    ],
)
def test_told_in_two_ways_is_disputed_for_good_and_the_first_stays(second: dict[str, Any]) -> None:
    first = {"key": "b/1/9", "geneticOrigin": "o", "firstParentKey": "b/1/2", "secondParentKey": "b/1/3"}
    life, hands = learns(first, {"key": "b/1/9", **second}, first)
    lineage, parents = life.world.t["Lineage"][of_key(life, "b/1/9")], (of_key(life, "b/1/2"), of_key(life, "b/1/3"))
    assert lineage["disputed"] is True and lineage["geneticOrigin"] == "o"
    assert (lineage["descent"]["firstParent"], lineage["descent"]["secondParent"]) == parents


def test_a_founder_keeps_its_line_when_somebody_tells_of_it() -> None:
    life, hands = learns()
    pet = life.world.alive("Creature")[0]
    before = {**life.world.t["Lineage"][pet], "ofLine": "Line_Dander", "descent": {"foundedIn": "b"}, "geneticOrigin": None}
    life.world.t["Lineage"][pet] = before
    hands.get_to_know([{"key": life.world.t["Identity"][pet], "foundedIn": "b"}], [])
    lineage = life.world.t["Lineage"][pet]
    assert lineage["geneticOrigin"] == life.world.t["Identity"][pet] and lineage["ofLine"] == "Line_Dander"


def test_parents_the_other_way_round_are_the_same_and_so_is_a_founder_from_anywhere() -> None:
    first = {"key": "b/1/9", "geneticOrigin": "o", "firstParentKey": "b/1/2", "secondParentKey": "b/1/3"}
    life, _ = learns(
        first, {**first, "firstParentKey": "b/1/3", "secondParentKey": "b/1/2"}, {"key": "c/1/1", "foundedIn": "c"}, {"key": "c/1/1"}
    )
    assert all(one["disputed"] is None for one in life.world.t["Lineage"].values())


# ---- It lives like any other ----


def test_it_is_an_egg_that_waits_opens_for_whoever_taps_it_and_grows_from_both() -> None:
    telling = begun()
    egg = claimed(telling)
    life, t, owner = telling.life, telling.life.world.t, telling.ids["life:Owner"]
    for pet in ("life:Pall", "life:Linnet"):  # so that nobody but us sits with it
        ask(life, {"movesCreature": telling.ids[pet], "location": {"inPlace": telling.ids["life:Room"]}})
    began = t["Beginning"][egg]
    arrived = life.now - 2
    assert began == arrived - 2 * DAY, "it has lain somewhere already, like one in the grass"
    early = {q["@name"] for q in rules_of().book.all("GrowthChannelDefinition") if q["developsDuring"] == "Window_InTheEgg"}
    settled = {key[3] for key in t["CommittedBody"][egg]["committedMeasures"]}
    assert "Channel_Hue" in settled and settled <= early, "its colors are its own as it comes out, and need no time any more"
    life.advance(arrived + 20 * HOUR)
    life.advance(arrived + 40 * HOUR)
    assert t["Hatching"][egg]["hatchedSecond"] is None
    ask(life, {"comes": owner, "location": {"inPlace": telling.ids["life:Glade"]}})
    ask(life, {"action": "Action_TapEgg", "participants": {"doer": owner, "other": egg}, "howWell": 1})
    life.advance(life.now + 2)
    assert t["Hatching"][egg]["hatchedSecond"] is not None
    life.advance(life.now + 6 * HOUR)
    child = AGREED["children"][0]
    told = {
        sprout["address"] for which in ("firstSet", "secondSet") for block in child[which]["blocks"] for sprout in block.get("sprouts", ())
    }
    grown = {key[1] for key in t["Body"][egg]}
    assert grown and grown <= told


def test_its_life_is_the_same_saved_guarded_and_lived_in_one_go() -> None:
    texts = []
    for how in ("at once", "saved", "guarded"):
        telling = begun(debug=how == "guarded")
        egg = claimed(telling)
        life, owner = telling.life, telling.ids["life:Owner"]
        life.ask({"comes": owner, "location": {"inPlace": telling.ids["life:Glade"]}}, START + 2 * HOUR)
        for tap in range(12):
            life.ask({"action": "Action_TapEgg", "participants": {"doer": owner, "other": egg}}, START + 2 * HOUR + 5 + 9 * tap)
        for at in (HOUR, 2 * HOUR + 90, 3 * HOUR):
            life.advance(START + at)
            if how == "saved":
                life = Life.go_on(json.loads(life.world.text()), rules_of())
        texts.append(life.world.text())
    assert texts[0] == texts[1] == texts[2]


def test_the_recorded_one_opens_with_the_last_tap() -> None:
    written = json.loads((golden.FOLDER / "egg-from-a-friend.json").read_text(encoding="utf-8"))
    t = written["moments"][-1]["save"]["components"]
    (egg,) = [int(eid) for eid, one in t["Identity"].items() if one["key"] == CHILD]
    last = max(one["second"] for one in written["inputs"] if one["payload"].get("action") == "Action_TapEgg")
    assert t["Hatching"][str(egg)]["hatchedSecond"] == last + 1
