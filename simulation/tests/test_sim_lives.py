"""Lives worth watching: what makes one pet another than the next, and what a diary makes of it.

How far diaries can be told apart is for `morrow apart`.
"""

from __future__ import annotations

import json
from typing import Any

import pytest

from simulation import golden
from simulation.choosing import Mind
from simulation.diary import Diary
from simulation.growing import founders_genome
from simulation.numbers import DAY, HOUR, drawn
from simulation.players import App, Player, habits
from simulation.rules import day_of
from simulation.stepper import Life, rules_of
from simulation.stories import handle_for
from simulation.watching import own_marks, something_new, told_apart, weighed, words_of

JULY = day_of("2026-07-05") * DAY + 8 * HOUR


def begun(seed: int = 5, **start: Any) -> App:
    return App.begin(rules_of(), seed, {**habits()["start"], "createdAt": JULY, **start})


def thinks(app: App) -> Mind:
    return Mind(handle_for(app.life, "System_Deciding", app.now), rules_of(), app.now, app.pets()[0])


def customs(app: App) -> dict[tuple[str, str], float]:
    return {key: one["customLevel"] for key, one in app.t["Customs"][app.pets()[0]].items()}


# ---- Customs ----


def test_what_is_done_first_becomes_what_it_does_then_and_something_else_undoes_that() -> None:
    """By the page alone, from what it began: each time after an event its custom grows, and every other one after that event shrinks."""
    app, step = begun(), rules_of().book["Temper_Morrow"]["customStep"]
    pet, expected, serial, undone = app.pets()[0], dict[tuple[str, str], float](), [None], [0]

    def watch(_: Any) -> None:
        doing = app.t["CurrentActivity"][pet]
        if not doing or doing["serial"] == serial[0]:
            return
        serial[0], after = doing["serial"], doing["firstAfter"]
        if after is None:
            return
        assert rules_of().book[after]["breedsCustoms"]
        for key in [key for key in expected if key[0] == after]:
            expected[key] *= 1 - step
            undone[0] += key[1] != doing["action"]
        expected[after, doing["action"]] = expected.get((after, doing["action"]), 0.0) + step

    app.life.watchers.append(watch)
    Player(app, "gentle", 5).live(5)
    left = {key: level for key, level in expected.items() if level >= 0.011}
    now = customs(app)
    assert len(left) > 3 and undone[0] > 3
    just_begun = (app.t["CurrentActivity"][pet] or {}).get("firstAfter")
    for key, level in left.items():
        assert key[0] == just_begun or now[key] == pytest.approx(level)


def test_a_custom_counts_only_for_what_it_comes_after() -> None:
    app = begun()
    app.life.advance(HOUR)
    pet, hop = app.pets()[0], rules_of().book["Action_Hop"]
    app.t["Customs"][pet] = {}
    before = thinks(app).inclination(hop, {"doer": pet}, None, "Happening_Thunder")
    app.t["Customs"][pet] = {
        ("Happening_Thunder", "Action_Hop"): {"after": "Happening_Thunder", "action": "Action_Hop", "customLevel": 0.5}
    }
    mind = thinks(app)
    assert mind.inclination(hop, {"doer": pet}, None, "Happening_Thunder") == pytest.approx(before + 0.5 * mind.pull("custom"))
    assert mind.inclination(hop, {"doer": pet}, None, "Action_Sleep") == mind.inclination(hop, {"doer": pet}) == pytest.approx(before)


def test_it_comes_after_the_latest_thing_that_it_has_done_nothing_since() -> None:
    app = begun()
    pet, owner = app.pets()[0], app.life.world.ids("Caretaker")[0]
    app.life.advance(HOUR)
    app.ask({"action": "Action_Cuddle", "participants": {"doer": owner, "other": pet}}, app.now + 1)
    app.life.advance(app.now + 3)
    assert app.t["CurrentActivity"][owner]["action"] == "Action_Cuddle"
    until = app.now
    while app.t["CurrentActivity"][owner]:
        until += 10
        app.life.advance(until)
    began = []

    def watch(life: Any) -> None:
        doing = app.t["CurrentActivity"][pet]
        if doing and (not began or began[-1]["serial"] != doing["serial"]):
            began.append(doing)

    app.life.watchers.append(watch)
    app.life.advance(until + 3 * HOUR)
    cared_for = [one["firstAfter"] == "Action_Cuddle" for one in began]
    assert cared_for[0] and not any(cared_for[1:]), "only the first thing it does is done after that"


def test_others_have_other_customs() -> None:
    found = []
    for seed in range(5, 9):
        app = begun(seed, genes=seed)
        Player(app, "gentle", seed).live(12)
        levels = customs(app)
        found.append({after: max((level, action) for (a, action), level in levels.items() if a == after)[1] for after, _ in levels})
    shared = set.intersection(*(set(one) for one in found))
    assert shared and any(len({one[after] for one in found}) > 1 for after in shared)
    assert len({tuple(sorted(one.items())) for one in found}) == len(found)


# ---- Tastes, and where somebody comes from ----


def test_what_somebody_likes_is_in_their_genes() -> None:
    """Of two in the same place at the same time, the strong one would rather push, and the one that wants nothing new lies about."""
    app = begun()
    pet, book = app.pets()[0], rules_of().book
    app.life.advance(3 * HOUR)
    genome = app.t["Genome"][pet]

    def likes(gene: str, level: float, action: str) -> float:
        def other(one: dict[str, Any]) -> dict[str, Any]:
            def so(allele: dict[str, Any]) -> dict[str, Any]:
                return {**allele, "level": level} if allele["gene"] == gene else allele

            return {**one, "blocks": [{**block, "alleles": [so(a) for a in block["alleles"]]} for block in one["blocks"]]}

        app.t["Genome"][pet] = {which: other(one) for which, one in genome.items()}
        app.life.world.changed("Genome", pet)
        return thinks(app).inclination(book[action], {"doer": pet})

    for gene, action in (("Gene_MuscleGrowth", "Action_Push"), ("Gene_Webbing", "Action_Paddle")):
        assert likes(gene, 0.9, action) > likes(gene, 0.2, action) + 0.3
    assert likes("Gene_NoveltySeeking", 0.1, "Action_LieAbout") > likes("Gene_NoveltySeeking", 0.9, "Action_LieAbout") + 0.3


def test_a_founder_knows_which_line_it_is_of() -> None:
    rules = rules_of()
    for seed in range(3):
        app = App.find(rules, seed, {**habits()["start"], "createdAt": JULY}, 1)
        app.life.advance(1)
        (egg,) = app.pets()
        line = rules.book[app.t["Lineage"][egg]["ofLine"]]
        assert line["foundIn"] == app.t["HomeKind"][app.life.world.ids("Home")[0]]
        species = rules.book[app.t["CreatureKind"][egg]]
        like = founders_genome(species, lambda *about: drawn("any", *about), line)
        held = {which: {b["block"] for b in one["blocks"]} for which, one in app.t["Genome"][egg].items()}
        assert held == {which: {b["block"] for b in one["blocks"]} for which, one in like.items()}


# ---- What is kept ----


def test_what_was_only_watched_is_kept_no_longer_than_it_can_teach_something() -> None:
    app = App.begin(rules_of(), 5, {**habits()["start"], "createdAt": JULY}, 3)
    Player(app, "trainer", 5).live(1)
    for pet in app.pets():
        kept = app.t["Experiences"][pet]
        late = kept["lateExperiences"]
        watched = {serial: one for serial, one in late.items() if one["how"] == "Watched"}
        assert len(watched) < len(late) and len(watched) <= 6
        for serial, one in watched.items():
            doer = one["participants"]["doer"]
            going_on = one["startSecond"] + one["lastedSeconds"] >= app.now
            assert going_on or any(source == serial for _, source in app.t["Traces"].get(doer) or {})
        assert any(one["how"] == "Watched" for one in kept["firstExperiences"].values()), "its first of each it keeps"


# ---- What a diary makes of it ----


def test_a_diary_tells_what_has_become_a_custom_and_only_that() -> None:
    app = begun(7)
    diary = Diary(app.life, app.pets()[0])
    Player(app, "gentle", 7).live(30)
    assert len(diary.marks) >= 3
    does = diary.says["does"]
    levels = customs(app)
    for name, (action, _) in diary.habit.told.items():
        events = [e for e in diary.says["marks"][name].get("after", ()) if "_" in e]
        if events:
            assert action in does and any((e, action) in levels for e in events), f"{name}: it never did {action} then"
    lines = [line for _, day in diary.days for line in day]
    assert not any("{" in line for line in lines)


def test_a_diary_says_who_it_was() -> None:
    """A guest has its name, and what somebody else did is never said of whoever the diary is of."""
    began = json.loads((golden.FOLDER / "a-friend-comes.json").read_text(encoding="utf-8"))
    life = Life.go_on(began["begins"], rules_of())
    for one in began["inputs"]:
        life.ask(one["payload"], one["second"], one["sequence"], one["inputId"])
    pip, linnet = life.world.ids("Creature")
    diaries = {pet: Diary(life, pet) for pet in (pip, linnet)}
    life.advance((life.now or 0) + HOUR)
    (bramble,) = [who for who in life.world.ids("Outsider") if (life.world.t["LastSeen"][who]["lastSeen"] or {}).get("nameShown")]
    diary, mine = (
        diaries[pip],
        {"felt": {}, "before": {}, "after": {}, "thing": None, "place": None, "new": True, "happening": False, "serial": 0},
    )

    def told(event: str, doer: int, other: int, outcome: str = "Completed") -> str:
        return diary.tell({**mine, "event": event, "participants": {"doer": doer, "other": other}, "outcome": outcome})

    assert diary.name_of(bramble) == "Bramble"
    for _ in range(6):
        lines = told("Action_SnuggleUp", bramble, pip), told("Action_SnuggleUp", pip, linnet), told("Action_Romp", bramble, pip)
        assert lines[0].index("Bramble") < (lines[0] + "Pip").index("Pip")
        assert lines[1].index("Pip") < (lines[1] + "Linnet").index("Linnet")
        assert lines[2].startswith("Pip and Bramble")
        assert "Bramble" in told("Action_Romp", pip, bramble, "Declined") and "Pip" in told("Action_Romp", bramble, pip, "Declined")


def test_the_blind_reader_goes_by_words_alone() -> None:
    hops, sleeps = ["Pip hops about the clearing."], ["Pip lies there. Somebody has to."]
    rare = dict.fromkeys(words_of(hops + sleeps), 1.0)
    one, other = ([weighed(words_of(lines), rare)] * 2 for lines in (hops, sleeps))
    assert all(told_apart(one, other)) and not any(told_apart(one, one))
    assert "pip" not in words_of(hops)


def test_what_is_ones_own_is_what_hardly_anybody_else_has() -> None:
    lives = [{"marks": ["rain: a", "sky: b"]}, {"marks": ["sky: b"]}, {"marks": ["sky: b", "rain: c"]}]
    assert own_marks(lives, [0, 0, 0]) == [1, 0, 1]
    assert own_marks(lives, [0, 1, 1]) == [2, 0, 1]
    assert something_new([["a"], ["a"], ["b"], ["a", "b"]], 1) == pytest.approx(1 / 3)
