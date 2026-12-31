"""The generated pages say everything there is to say, and nothing that isn't so."""

from __future__ import annotations

import re

from conftest import Copy
from morrow_ontology import atlas, rules_page
from morrow_ontology.cli import ROOT, generate
from morrow_ontology.model import load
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


# ---- ATLAS.md ----


def test_the_atlas_lists_everything() -> None:
    o = load(ROOT)
    page = atlas.generate(o)
    for d in o.all("Definition"):
        assert f"| `{atlas.bare(d.name)}` | {d['summary']}" in page, d.name
    for c in [*o.components(), *o.entities.values()]:
        assert f"| `{c.name}` |" in page, c.name
    for system in o.systems():
        assert f"`{atlas.bare(system.name)}` | {system['summary']}" in page, system.name


def test_the_atlas_says_how_everything_is_stored() -> None:
    o = load(ROOT)
    built = "\n".join([*atlas.how_it_is_built(o), *atlas.groups_are_built(o)])
    for c in o.components():
        for f in (f for f in c.fields.values() if f.kind == "nested"):
            rows = atlas.stored_table(o, f.stored_as, o.in_module(c.name)).splitlines()
            assert any(row.startswith(f"| `{f.range}` |") and f"`{c.name}" in row and row in built for row in rows), f"{c.name}.{f.name}"
    for entity in o.entities:
        described = built.split(f"\n#### {entity}\n")[1].split("\n#")[0]
        # What a module adds to somebody is told of in its own chapter.
        owned = {c.name for c in o.components() if entity in c.owned_by and (o.in_module(entity) or not o.in_module(c.name))}
        assert set(re.findall(r"^\| `(\w+)` \|", described, re.MULTILINE)) == owned, entity


def test_a_touch_goes_through_every_system_in_order_and_does_only_what_that_may() -> None:
    o = load(ROOT)
    systems = [s for s in o.systems() if not o.in_module(s.name)]
    assert [name for name, *_ in atlas.TOUCH] == [atlas.bare(s.name) for s in systems]
    for s, (name, _, reads, writes) in zip(systems, atlas.TOUCH):
        assert set(writes) <= set(s["writes"]), name
        assert set(reads) <= {*s["reads"], *s["writes"], *s["readsAtStart"], *s["sees"]}, name


def test_the_atlas_says_what_influences_what() -> None:
    page = atlas.generate(load(ROOT))
    row = next(line for line in page.splitlines() if line.startswith("| **trustfulness**"))
    raised, lowered, alone = (cell.strip() for cell in row.split("|")[2:5])
    assert (raised, lowered) == ("high sociability genes; gentle touch", "low sociability genes; stress")
    assert alone.endswith("then harder to change")
    assert "Signal_GentleTouch --> Trait_Trustfulness" in page and "State_Stress -.-> Trait_Trustfulness" in page
    assert "Gene_Sociability ==> Trait_Trustfulness" in page


def test_every_row_of_a_table_has_every_cell() -> None:
    """A stray | in a summary would shift the rest of its row."""
    columns = None
    for line in atlas.generate(load(ROOT)).splitlines():
        cells = len(re.findall(r"(?<!\\)\|", line)) if line.startswith("|") else None
        assert columns is None or cells in (None, columns), line
        columns = cells
