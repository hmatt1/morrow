"""The generated pages say everything there is to say, and nothing that isn't so."""

from __future__ import annotations

import json
import re

from conftest import Copy
from morrow_ontology import atlas, causality, numbers_page, reference, rules_page
from morrow_ontology.cli import ROOT, generate
from morrow_ontology.model import MANIFEST, directions, load
from morrow_ontology.structure import open_rules


def test_the_pages_in_the_repository_are_up_to_date() -> None:
    for path, content in generate(load(ROOT)).items():
        assert (ROOT / path).read_text(encoding="utf-8") == content, f"{path} is out of date: run `uv run morrow-ontology build`"


# ---- docs/RULES.md ----


def test_every_rule_is_there_with_its_reason_and_what_holds_it() -> None:
    o = load(ROOT)
    page = rules_page.generate(o)
    words = page.replace("**", "").replace("*Why:* ", "")
    for rule in o.rules.values():
        assert rule.statement in words and (rule.why or "") in words, rule.label
        assert rules_page.held_by(o, rule), f"{rule.label} doesn't say what holds it"
    for group in o.rule_groups.values():
        assert f"## {group.title}" in page and (group.statement or "") in page


def test_no_rule_waits_for_what_will_hold_it() -> None:
    assert open_rules(load(ROOT)) == []


def test_whatever_holds_a_rule_says_what_it_makes_sure_of() -> None:
    page = rules_page.generate(load(ROOT))
    assert "`check_player_can_save` in `causality.py`" in page and "`CharacterNeverLocksRule`" in page
    assert not re.search(r"^   - (A shape|A check|The schema): *\(", page, re.MULTILINE)


def test_a_changed_rule_changes_the_page(life: Copy) -> None:
    life.edit("rules.ttl", "It is dynamic. Lives differ", "It is alive. Lives differ")
    assert "2. **It is alive.** Lives differ" in rules_page.generate(load(life.root))


# ---- docs/REFERENCE.md ----


def test_the_reference_lists_everything_under_its_real_name() -> None:
    o = load(ROOT)
    page = reference.generate(o)
    for d in o.all("Definition"):
        assert f"| `{d.name}` | {d['summary']}" in page, d.name
    for c in [*o.of_root("Definition"), *o.of_root("Part")]:
        described = page.split(f"\n### {c.name}\n")[1].split("\n### ")[0]
        assert set(re.findall(r"^\| `(\w+)` \| ", described, re.MULTILINE)) >= set(c.fields), c.name
    for c in o.of_root("Record"):
        row = next(line for line in page.splitlines() if line.startswith(f"| `{c.name}` | {c.comment}"))
        assert all(name in row for name in c.fields), c.name
    for c in [*o.components(), *o.entities.values()]:
        assert f"| `{c.name}` |" in page or f"\n### {c.name}\n" in page, c.name
    for f in (f for c in o.classes.values() for f in c.fields.values() if f.kind == "choice"):
        assert f"| `{f.range}` | {', '.join(f.choices)} |" in page, f.range
    for system in o.systems():
        assert f"`{atlas.bare(system.name)}` | {system['summary']}" in page, system.name


def test_the_reference_has_what_the_directions_declare_as_it_is_written() -> None:
    page = reference.generate(load(ROOT))
    for name in directions(ROOT):
        for path in (ROOT / "ontology/samples/directions" / name).glob("*.jsonld"):
            for node in json.loads(path.read_text(encoding="utf-8"))["@graph"]:
                assert f"| `{node['@id'].removeprefix('life:')}` | {node['summary']} | {reference.as_written(node)} |" in page, node["@id"]


def test_the_reference_says_how_everything_is_stored() -> None:
    o = load(ROOT)
    saved = "\n".join([*reference.what_is_saved(o), *reference.about_groups(o)])
    for c in o.components():
        for f in (f for f in c.fields.values() if f.kind == "nested"):
            rows = reference.stored_table(o, f.stored_as, o.in_module(c.name)).splitlines()
            assert any(row.startswith(f"| `{f.range}` |") and f"`{c.name}" in row and row in saved for row in rows), f"{c.name}.{f.name}"
    for entity in o.entities:
        described = saved.split(f"\n### {entity}\n")[1].split("\n#")[0]
        # What a module adds to somebody is told of in its own chapter.
        owned = {c.name for c in o.components() if entity in c.owned_by and (o.in_module(entity) or not o.in_module(c.name))}
        assert set(re.findall(r"^\| `(\w+)` \|", described, re.MULTILINE)) == owned, entity


def test_the_reference_says_what_influences_what() -> None:
    page = reference.generate(load(ROOT))
    row = next(line for line in page.splitlines() if line.startswith("| **trustfulness**"))
    raised, lowered, alone = (cell.strip() for cell in row.split("|")[2:5])
    assert raised.startswith("company (less with") and "; high sociability genes" in raised
    assert lowered.startswith("low sociability genes") and lowered.endswith("; stress")
    assert alone.endswith("then harder to change")
    assert "Signal_Company --> Trait_Trustfulness" in page and "State_Stress -.-> Trait_Trustfulness" in page
    assert "Gene_Sociability ==> Trait_Trustfulness" in page


# ---- ATLAS.md ----


def test_the_atlas_is_for_reading_and_leads_to_the_rest() -> None:
    o = load(ROOT)
    page, rest = atlas.generate(o), reference.generate(o)
    assert len(page.splitlines()) < 600, "what is there to be looked up belongs in the reference"
    headings = {
        re.sub(r"[^a-z0-9 -]", "", line.lstrip("# ").lower()).replace(" ", "-") for line in rest.splitlines() if line.startswith("#")
    }
    links = re.findall(r"REFERENCE\.md#([\w-]+)", page) + re.findall(r"\]\(#([\w-]+)\)", rest)
    assert links and set(links) <= headings
    for system in o.systems():
        assert f"`{atlas.bare(system.name)}` | {system['summary']}" in page, system.name
    for entity in o.entities:
        assert f"| `{entity}` |" in page, entity


def test_a_touch_goes_through_every_system_in_order_and_does_only_what_that_may() -> None:
    o = load(ROOT)
    systems = [s for s in o.systems() if not o.in_module(s.name)]
    assert [name for name, *_ in atlas.TOUCH] == [atlas.bare(s.name) for s in systems]
    for s, (name, _, reads, writes) in zip(systems, atlas.TOUCH):
        assert set(writes) <= set(s["writes"]), name
        assert set(reads) <= {*s["reads"], *s["writes"], *s["readsAtStart"], *s["sees"]}, name


def test_what_the_atlas_shows_how_to_add_can_be_added_just_so(life: Copy) -> None:
    """Each example is taken from the page, letter for letter, and laid over a copy. The build has nothing to say, not even a report."""
    page = atlas.generate(load(ROOT))
    shown = [json.loads(text) for text in re.findall(r"```json\n(.*?)\n```", page, re.DOTALL) if "[ ... ]" not in text]
    entries = [entry for one in shown if isinstance(one, list) for entry in one]
    allele, story, manifest = (one for one in shown if isinstance(one, dict))
    samples = life.root / "ontology/samples"
    (samples / "drum.jsonld").write_text(json.dumps({"@context": "../context.jsonld", "@graph": entries}), encoding="utf-8")
    (samples / "stories/drum.jsonld").write_text(json.dumps(story), encoding="utf-8")
    life.found(lambda blocks: blocks["Habits"]["foundsAlleles"].append(allele))
    (samples / "directions/no-colds").mkdir()
    (samples / "directions/no-colds" / MANIFEST).write_text(json.dumps(manifest), encoding="utf-8")
    assert {entry["@type"] for entry in entries} >= {"ThingKindDefinition", "ActionDefinition", "InfluenceDefinition", "IllnessDefinition"}
    assert life.outdated() == [] and causality.report(load(life.root)) == causality.report(load(ROOT))
    assert set(manifest) == {"summary", "removes", "skips", "lifts"} and life.problems("no-colds") == []
    assert "Signal_Germs" not in load(life.root, direction="no-colds").entries


def test_every_row_of_a_table_has_every_cell() -> None:
    """A stray | in a summary would shift the rest of its row."""
    for page in (atlas.generate(load(ROOT)), reference.generate(load(ROOT)), numbers_page.generate(load(ROOT))):
        columns = None
        for line in page.splitlines():
            cells = len(re.findall(r"(?<!\\)\|", line)) if line.startswith("|") else None
            assert columns is None or cells in (None, columns), line
            columns = cells


# ---- docs/NUMBERS.md ----


def test_the_numbers_follow_the_samples_and_nothing_else(life: Copy) -> None:
    """A number that is changed is changed there, and without the samples there is hardly anything to say."""
    page = numbers_page.generate(load(ROOT))
    assert "A full life is 120 days, and up to 180 with everything" in page and len(page.splitlines()) < 140
    life.set("OldAge_Morrow", fullLifeDays=90)
    life.set("State_Energy", halfLifeHours=load(ROOT).entry("State_Energy")["halfLifeHours"] / 2)
    changed = numbers_page.generate(load(life.root))
    assert "A full life is 90 days, and up to 150" in changed
    alone = [int(re.search(r"by itself in (\d+) hours", text)[1]) for text in (page, changed)]
    assert 40 < alone[0] < 60 and abs(alone[1] - alone[0] / 2) <= 1
    numbers_page.generate(load(ROOT, samples=False))
    made_up = next(line for line in page.splitlines() if "**company**" in line)
    assert made_up.startswith("- A minute of") and f"{load(ROOT).entry('Signal_Company')['makesUpForHours']:g} hours" in made_up


def test_the_numbers_page_says_who_is_too_close(life: Copy) -> None:
    assert "**Too close** to have an egg" in (page := numbers_page.generate(load(ROOT))) and "cousins" in page
    life.set("Pairing_Friends", notWithin=1)
    changed = numbers_page.generate(load(life.root))
    assert "cousins" not in next(line for line in changed.splitlines() if "have an egg" in line and "Too close" in line)


def test_every_test_the_numbers_page_leans_on_is_there() -> None:
    named = re.findall(r"`(?:tools/tests/)?(test_\w+\.py)`", numbers_page.TOGETHER)
    assert len(named) == 3 and all((ROOT / "tools/tests" / name).is_file() for name in named)
