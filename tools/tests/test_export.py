"""The export: that it has all there is, read back without the code that wrote it, and that the same ontology always gives the same file."""

from __future__ import annotations

import functools
import json
import random
import re
import shutil
from typing import Any

import pytest
from conftest import Copy, real
from morrow_ontology.causality import worsens
from morrow_ontology.exporting import WORKED_OUT, export, page
from morrow_ontology.inheritance import sorts_of_founder
from morrow_ontology.model import MODULES, Class, Entry, Field, OntologyError, as_told, data_files, load, text_of


@functools.cache
def written() -> str:
    return export(real())


@functools.cache
def read() -> dict[str, Any]:
    return json.loads(written())


def every(value: Any) -> list[dict[str, Any]]:
    """Every object in something, however deep."""
    inside = value.values() if isinstance(value, dict) else value if isinstance(value, list) else ()
    return ([value] if isinstance(value, dict) else []) + [one for inner in inside for one in every(inner)]


def same(f: Field, got: Any, meant: Any) -> bool:
    """Whether what the file has in a field is what the model has there, and in the same order."""
    if not f.many:
        return one_is(f, got, meant)
    return isinstance(got, list) and len(got) == len(meant) and all(one_is(f, a, b) for a, b in zip(got, meant))


def one_is(f: Field, got: Any, meant: Any) -> bool:
    if meant is None or got is None:
        return got is meant and not f.required
    if f.kind == "nested":
        several = len(real().kinds_of(f.range)) > 1
        kind = meant.cls.name if several else None
        return got.get("kind") == kind and not wrong_in(meant.cls, got, meant, {"kind"} if several else set())
    if f.kind == "reference":
        return got == f"life:{meant}"
    return type(got) is type(meant) and got == meant


def wrong_in(cls: Class, got: dict[str, Any], meant: Entry, besides: set[str]) -> list[str]:
    """The fields the file has otherwise than the model, has not at all, or has too many."""
    wrong = {name for name, f in cls.fields.items() if name not in got or not same(f, got[name], meant[name])}
    return sorted(wrong | (got.keys() - cls.fields.keys() - besides))


# ---- It has all there is ----


def test_every_definition_is_in_it_with_every_field() -> None:
    """Defaults included, so whoever reads it has to know none."""
    o, told = real(), read()["definitions"]
    of_groups = {c.name for c in o.of_root("Definition") if o.folder_of(c.name) in MODULES}
    assert told.keys() == {c.name for c in o.of_root("Definition")} - of_groups
    for name, entries in told.items():
        assert [e["id"] for e in entries] == [f"life:{e.name}" for e in o.all(name)], name
        for got, meant in zip(entries, o.all(name)):
            wrong = wrong_in(meant.cls, got, meant, {"id", *(field for of, field in WORKED_OUT if of == name)})
            assert wrong == (["foundsWith"] if name == "LineDefinition" else []), meant.name


def test_every_system_is_in_it_in_order_with_what_it_touches() -> None:
    o, systems = real(), read()["systems"]
    meant = [s for s in o.systems() if o.folder_of(s.name) not in MODULES]
    assert [s["id"] for s in systems] == [f"life:{s.name}" for s in meant] and systems
    assert [s["order"] for s in systems] == sorted(s["order"] for s in systems)
    for got, one in zip(systems, meant):
        assert wrong_in(one.cls, got, one, {"id"}) == [], one.name
    assert all({"reads", "sees", "writes"} <= s.keys() for s in systems) and any(s["sees"] for s in systems)


def test_it_has_the_units_the_time_scales_and_the_version() -> None:
    o, told = real(), read()
    units = {u["id"].removeprefix("life:"): (u["lowest"], u["highest"], u["notZero"]) for u in told["units"]}
    assert units == {u.name: (u.lowest, u.highest, u.not_zero) for u in o.units.values()}
    lasts = {scale["id"]: scale["lastsSeconds"] for scale in told["definitions"]["TimescaleDefinition"]}
    assert {i["strengthPer"] for i in told["definitions"]["InfluenceDefinition"]} <= lasts.keys() and all(lasts.values())
    assert type(told["form"]) is type(told["rulesVersion"]) is int and re.fullmatch(r"[0-9a-f]{64}", told["fingerprint"])


def test_a_line_has_all_that_its_founders_carry() -> None:
    o = real()
    carried = {sort.name: blocks for sort, _, blocks in sorts_of_founder(o)}
    f = o.classes["LineDefinition"].fields["foundsWith"]
    lines = read()["definitions"]["LineDefinition"]
    assert len(lines) == 36 and all(
        same(f, line["foundsWith"], sorted(carried[line["id"].removeprefix("life:")], key=lambda b: b["block"])) for line in lines
    )
    assert all("life:Block_Habits" in {block["block"] for block in line["foundsWith"]} for line in lines), "which is its species' own"


def test_it_has_the_words_of_the_countries_and_how_somebody_is_called() -> None:
    """Whoever shows a home finds its word and what that does without knowing either."""
    told = read()["definitions"]
    by_id = {one["id"]: one for entries in told.values() for one in entries}
    words = {home["callsUpWord"]: by_id[home["callsUp"]] for home in told["HomeKindDefinition"] if home["callsUp"]}
    assert len(words) >= 9 and all(action["performedBy"] == "Caretaker" and action["emits"] for action in words.values())
    signs = [action for action in told["ActionDefinition"] if action["answeredWithinSeconds"] is not None]
    assert any(action["id"] == "life:Action_Call" for action in signs)


# ---- What only the build or the schema knows ----


def test_it_says_what_is_withheld_from_somebody_who_could_die() -> None:
    """Nothing but the build can work that out, and without it a player could call up a rain over a pet that is dangerously cold."""
    o, illnesses = real(), read()["definitions"]["IllnessDefinition"]
    held = {one["id"]: one["withheld"] for one in illnesses}
    assert {"life:Action_CallAWave", "life:Action_CallTheRain"} <= set(held["life:Illness_Hypothermia"])
    for one in illnesses:
        assert one["withheld"] == sorted(one["withheld"]) and (one["fatalAfterHours"] is not None or not one["withheld"])
        for name in one["withheld"]:
            action, illness = (o.entry(each.removeprefix("life:")) for each in (name, one["id"]))
            assert not action["emergency"] and any(worsens(o, action, illness, role) for role in ("Other", "Bystanders"))


def test_it_says_what_goes_round_who_is_set_aside_and_who_is_somebody() -> None:
    told = read()
    assert {c["id"] for c in told["definitions"]["GrowthChannelDefinition"] if c["goesRound"]} == {
        "life:Channel_Hue",
        "life:Channel_MarkHue",
    }
    assert {c["id"] for c in told["components"] if c["setsAside"]} == {"life:Death", "life:Gone"}
    somebody = {e["id"] for e in told["entities"] if "Someone" in e["isA"]}
    assert somebody == {"life:Creature", "life:Caretaker", "life:Outsider"} and all("isA" in e for e in told["entities"])


def test_it_says_what_is_kept_of_every_component_and_record_and_for_how_long() -> None:
    o, told = real(), read()
    for key, root in (("components", "Component"), ("records", "Record")):
        by_name = {c["id"].removeprefix("life:"): c for c in told[key]}
        assert by_name.keys() == {c.name for c in o.of_root(root) if o.folder_of(c.name) not in MODULES}
        for name, c in by_name.items():
            fields = o.classes[name].fields
            assert [f["name"] for f in c["fields"]] == sorted(fields), name
            for got in c["fields"]:
                f = fields[got["name"]]
                assert (got["holds"], got["of"], got["many"], got["keyedBy"]) == (f.kind, f.range, f.many, f.keyed_by)
                assert got["identifiedBy"] == list(f.identified_by) and (got["kept"] is None) == (f.bound is None)
    (rules,) = told["definitions"]["WorldRulesDefinition"]
    limits = {f["kept"]["limit"] for c in told["components"] for f in c["fields"] if f["kept"]} - {None}
    assert limits and limits <= rules.keys(), "what a list is kept to is a number of the world's rules"


# ---- It can be read by what knows no names ----


def test_whatever_it_names_is_in_it() -> None:
    told = read()
    parts = [*told["units"], *told["entities"], *told["components"], *told["records"], *told["systems"]]
    ids = [one["id"] for one in [*parts, *(one for entries in told["definitions"].values() for one in entries)]]
    assert len(ids) == len(set(ids))
    assert set(re.findall(r'"(life:\w+)"', written())) == set(ids)


def test_all_of_one_class_have_the_same_fields_and_each_field_one_type() -> None:
    """So that one Codable struct reads each, and only what says so can be missing."""
    o, told = real(), read()
    for name, entries in {**told["definitions"], "System": told["systems"]}.items():
        assert len({frozenset(one) for one in entries}) <= 1, name
        for f in o.classes[name].fields.values():
            kinds = {type(one[f.name]) for one in entries}
            assert type(None) not in kinds or not (f.required or f.many or f.default is not None), f"{name}.{f.name}"
            assert len(kinds - {type(None)}) <= 1, f"{name}.{f.name}"
    for part in (one for one in every(told) if "kind" in one):
        assert set(part) - {"kind"} == set(o.classes[part["kind"]].fields)


def test_the_page_speaks_of_every_class_and_field() -> None:
    text, o = page(real()), real()
    for name in read()["definitions"]:
        (line,) = [line for line in text.splitlines() if line.startswith(f"- **{name}**")]
        assert all(f"`{f}` " in line for f in o.classes[name].fields), name
    assert all(f"`{key}`" in text for key in read())
    assert all(f"**{part['kind']}**" in text for part in every(read()) if "kind" in part)


# ---- The same gives the same ----


def test_the_order_of_what_is_written_makes_no_difference(life: Copy) -> None:
    chance = random.Random(4)

    def mixed(value: Any) -> Any:
        if isinstance(value, dict):
            return {key: mixed(value[key]) for key in chance.sample(list(value), len(value))}
        return [mixed(one) for one in chance.sample(value, len(value))] if isinstance(value, list) else value

    for path in data_files(life.root / "ontology", samples=True):
        path.write_text(json.dumps(mixed(json.loads(path.read_text(encoding="utf-8")))), encoding="utf-8")
    other = load(life.root)
    assert export(other) == written()
    # Whoever reads the ontology itself, as the simulation in Python does, goes through every list in the very order of the file.
    for name, entry in real().entries.items():
        assert text_of(as_told(real(), entry)) == text_of(as_told(other, other.entry(name))), name


def test_a_new_home_has_its_places_in_one_order_for_everybody() -> None:
    """The ids of places come from it, and every draw in them depends on those."""
    for home in read()["definitions"]["HomeKindDefinition"]:
        kind = real().entry(home["id"].removeprefix("life:"))
        assert home["opensWith"] == sorted(home["opensWith"]) == [f"life:{place}" for place in kind["opensWith"]]
        pairs = [frozenset((way["oneEnd"], way["otherEnd"])) for way in home["opensPassages"]]
        assert len(pairs) == len(set(pairs)), "no two places are joined twice, so a passage needs no number"


@pytest.mark.skipif(
    not all((real().root / "ontology/schema" / name).is_dir() for name in MODULES), reason="there is no module to leave out"
)
def test_it_is_the_same_without_the_module_for_groups(life: Copy) -> None:
    for part, name in ((part, name) for part in ("schema", "shapes", "data") for name in MODULES):
        shutil.rmtree(life.root / "ontology" / part / name)
    assert export(load(life.root)) == written()


def test_any_change_gives_another_fingerprint_and_the_version_is_raised_by_hand(life: Copy) -> None:
    life.set("Influence_ColdAirOnInfection", strength=0.05)
    changed = json.loads(export(load(life.root)))
    assert changed["fingerprint"] != read()["fingerprint"] and changed["rulesVersion"] == read()["rulesVersion"]
    (life.root / "ontology/version.txt").write_text("7\n", encoding="utf-8")
    assert json.loads(export(load(life.root)))["rulesVersion"] == 7
    for wrong in ("", "0", "two", "1\n2"):
        (life.root / "ontology/version.txt").write_text(wrong, encoding="utf-8")
        with pytest.raises(OntologyError, match="must hold one whole number"):
            export(load(life.root))


def released(life: Copy, *prints: str, version: int) -> list[str]:
    """What the build says with these versions released and that one in version.txt."""
    path = life.root / "ontology/released.txt"
    kept = [line for line in path.read_text(encoding="utf-8").splitlines() if not line[:1].isdigit()]
    path.write_text("\n".join([*kept, *(f"{number} {was}" for number, was in enumerate(prints, 1))]) + "\n", encoding="utf-8")
    (life.root / "ontology/version.txt").write_text(f"{version}\n", encoding="utf-8")
    return life.problems()


def test_what_was_released_keeps_its_rules(life: Copy) -> None:
    """Two phones with the same version take it that they live by the same rules."""
    first = read()["fingerprint"]
    assert released(life, version=1) == released(life, first, version=1) == released(life, first, version=2) == []
    life.set("Influence_ColdAirOnInfection", strength=0.05)
    (told,) = released(life, first, version=1)
    second = json.loads(export(load(life.root)))["fingerprint"]
    assert (
        told.startswith(f"Release: version.txt: version 1 was released with other rules ({first}, now {second})")
        and "raises this to 2" in told
    )
    assert released(life, first, version=2) == released(life, first, second, version=2) == []
    assert life.problems("calm") == [], "a direction is no release"


def test_no_release_is_left_out_or_taken_back(life: Copy) -> None:
    first = read()["fingerprint"]
    assert "a version is never lowered" in "".join(released(life, "other", first, version=1))
    assert "says nothing of version 2" in "".join(released(life, first, version=3))
    assert "says nothing of version 1" in "".join(released(life, version=2))
    assert f"(no fingerprint, now {first})" in "".join(released(life, "", version=1)), "so one can look it up"
    life.append("released.txt", "1 another\n")
    assert "each is there once, in order and from 1 on" in "".join(life.problems())
    (life.root / "ontology/version.txt").write_text("soon\n", encoding="utf-8")
    assert "version.txt: must hold one whole number" in "".join(life.problems())


def test_something_new_is_in_it_without_a_change_to_the_tool(life: Copy) -> None:
    life.add("State_Itch", "StateDefinition", describes="Creature", startingLevel=0)
    told = json.loads(export(load(life.root)))["definitions"]["StateDefinition"]
    (itch,) = [one for one in told if one["id"] == "life:State_Itch"]
    assert itch["startingLevel"] == 0.0 and itch.keys() == told[0].keys()
