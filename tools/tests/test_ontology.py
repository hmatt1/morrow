"""Breaks a copy of the real ontology in one way at a time, and expects the build to say what is wrong."""

from __future__ import annotations

import json
import shutil
from collections.abc import Callable
from pathlib import Path

import pytest
from morrow_ontology.causality import report
from morrow_ontology.cli import ROOT, find_problems, generate
from morrow_ontology.model import OntologyError, load


class Copy:
    """A copy of the ontology to break."""

    def __init__(self, root: Path) -> None:
        self.root = root
        shutil.copytree(ROOT / "ontology", root / "ontology")

    def _file_with(self, name: str) -> tuple[Path, dict]:
        for path in (self.root / "ontology/data").glob("*.jsonld"):
            document = json.loads(path.read_text(encoding="utf-8"))
            if any(node["@id"] == f"life:{name}" for node in document["@graph"]):
                return path, document
        raise KeyError(name)

    def set(self, name: str, **fields: object) -> None:
        """Changes fields of one entry. None removes a field."""
        path, document = self._file_with(name)
        node = next(n for n in document["@graph"] if n["@id"] == f"life:{name}")
        for key, value in fields.items():
            if value is None:
                del node[key]
            else:
                node[key] = value
        path.write_text(json.dumps(document), encoding="utf-8")

    def remove(self, *names: str) -> None:
        for name in names:
            path, document = self._file_with(name)
            document["@graph"] = [n for n in document["@graph"] if n["@id"] != f"life:{name}"]
            path.write_text(json.dumps(document), encoding="utf-8")

    def add(self, name: str, cls: str, **fields: object) -> None:
        path = self.root / "ontology/data/time.jsonld"
        document = json.loads(path.read_text(encoding="utf-8"))
        document["@graph"].append({"@id": f"life:{name}", "@type": cls, "summary": "Added by a test.", **fields})
        path.write_text(json.dumps(document), encoding="utf-8")

    def edit(self, file: str, old: str, new: str) -> None:
        path = self.root / "ontology" / file
        text = path.read_text(encoding="utf-8")
        assert old in text
        path.write_text(text.replace(old, new, 1), encoding="utf-8")

    def problems(self) -> list[str]:
        return find_problems(load(self.root))


@pytest.fixture
def life(tmp_path: Path) -> Copy:
    return Copy(tmp_path)


def test_the_real_ontology_is_sound() -> None:
    o = load(ROOT)
    assert find_problems(o) == []
    assert report(o) == []


def test_generating_twice_gives_the_same_files() -> None:
    assert generate(load(ROOT)) == generate(load(ROOT))


BROKEN: dict[str, tuple[Callable[[Copy], None], str]] = {
    # Schema, names and data
    "a misspelled field": (lambda c: c.set("Trait_EarLength", startingLevle=0.2), "'startingLevle' is not a property"),
    "a field of another class": (lambda c: c.set("Trait_EarLength", halfLifeHours=2), "Trait_EarLength.halfLifeHours"),
    "a missing field": (lambda c: c.set("Trait_EarLength", startingLevel=None), "Trait_EarLength.startingLevel"),
    "a level above 1": (lambda c: c.set("Trait_EarLength", startingLevel=1.5), "Trait_EarLength.startingLevel"),
    "text for a number": (lambda c: c.set("Trait_EarLength", startingLevel="long"), "Trait_EarLength.startingLevel"),
    "an unknown choice": (lambda c: c.set("Gene_EarGrowth", geneExpression="Loudest"), "Gene_EarGrowth.geneExpression"),
    "a reference to nothing": (lambda c: c.set("Trait_EarLength", developsDuring="life:Window_Nope"), "Trait_EarLength.developsDuring"),
    "a reference to the wrong thing": (
        lambda c: c.set("Trait_EarLength", developsDuring="life:Gene_EarGrowth"),
        "Trait_EarLength.developsDuring",
    ),
    "a name without its prefix": (lambda c: c.add("Moment", "TimescaleDefinition", stepSeconds=5), "must be named life:Timescale_"),
    "an unknown class": (lambda c: c.add("Mood_Happy", "MoodDefinition"), "not a class with instances"),
    "the same name twice": (lambda c: c.add("Gene_EarGrowth", "GeneDefinition"), "declared twice"),
    "a shape missing a field": (
        lambda c: c.edit("shapes/shapes.ttl", "sh:property life:StartingLevelField ;", ""),
        "startingLevel is in the schema but not in its shape",
    ),
    "an open shape": (lambda c: c.edit("shapes/shapes.ttl", "sh:closed true", "sh:closed false"), "must be sh:closed"),
    # Windows and stages
    "a window closing before it opens": (lambda c: c.set("Window_EarGrowth", closesAtDay=0.5), "Window_EarGrowth.opensAtDay"),
    "an irreversible window that never closes": (
        lambda c: c.set("Window_EarGrowth", closesAtDay=None),
        "An Irreversible window needs closesAtDay",
    ),
    "an irreversible window that stays plastic": (
        lambda c: c.set("Window_EarGrowth", plasticityAfterClosing=0.2),
        "An Irreversible window needs closesAtDay",
    ),
    "tissue that could change its mind": (
        lambda c: c.set("Primordium_BackBud", developsDuring="life:Window_Temperament"),
        "must be Irreversible",
    ),
    "tissue with one fate": (
        lambda c: c.remove(
            "Fate_InsulatingRuff",
            "Influence_RuffOnWarmth",
            "Influence_GeneOnRuff",
            "Influence_ColdAirOnRuff",
            "Fate_BalancingTail",
            "Influence_GeneOnTail",
            "Influence_BalancingOnTail",
        ),
        "at least two fates",
    ),
    "a gap between life stages": (lambda c: c.set("LifeStage_Infant", endsAtDay=6), "must end on the day LifeStage_Juvenile starts"),
    "an influence too slow for its window": (
        lambda c: c.set("Window_BackBud", opensAtDay=13.5),
        "acts too slowly to ever act before Window_BackBud closes",
    ),
    # Causes and effects
    "changing a gene": (lambda c: c.set("Influence_TouchOnTrust", effect="life:Gene_Sociability"), "Influence_TouchOnTrust.effect"),
    "an influence of no strength": (lambda c: c.set("Influence_TouchOnTrust", strength=0), "Influence_TouchOnTrust.strength"),
    "a trait with no nature": (
        lambda c: c.remove("Influence_GeneOnMuscleStrength"),
        "no gene has any influence on Trait_MuscleStrength",
    ),
    "a trait with no nurture": (
        lambda c: c.remove("Influence_NoveltyOnCuriosity", "Influence_StressOnCuriosity"),
        "no experience has any influence on Trait_Curiosity",
    ),
    "a loop nobody meant": (lambda c: c.set("Influence_TrustOnStress", reinforcesBecause=None), "this loop feeds itself"),
    "a loop that never flattens out": (
        lambda c: c.set("Influence_TrustOnStress", responseCurve="Linear"),
        "must be Saturating",
    ),
    "a skill that needs itself": (
        # Fins come only from gliding, and gliding needs fins.
        lambda c: (
            c.remove("Influence_GeneOnFins"),
            c.set("Action_Hop", producesSignal="life:Signal_Exertion"),
        ),
        "Capability_Gliding can never develop",
    ),
    "an action with no object for it": (
        lambda c: c.set("Object_CardboardBox", offersAffordance="life:Affordance_Climbable"),
        "Action_Hide can never be done",
    ),
    # Illness and death
    "a sudden death": (lambda c: c.set("Condition_Starvation", fatalAfterHours=3), "at least 24 hours"),
    "a death without warning": (lambda c: c.set("Condition_Starvation", hasWarningSign=None), "at least one warning sign"),
    "a cure that does nothing": (
        lambda c: c.set("Condition_Starvation", relievedByAction=["life:Action_Feed", "life:Action_Push"]),
        "Action_Push is meant to relieve Condition_Starvation",
    ),
    "a death the player can't prevent": (
        lambda c: c.set("Condition_Starvation", relievedByAction="life:Action_Eat"),
        "the player can do nothing about Condition_Starvation",
    ),
    "being born ill": (lambda c: c.set("State_Energy", startingLevel=0.1), "born with Condition_Starvation"),
    # Contracts
    "two systems writing what is permanent": (
        lambda c: c.set(
            "System_Development",
            readsComponent=["life:Genome", "life:LifeClock", "life:Experience", "life:StateLevels"],
            writesComponent=["life:TraitLevels", "life:FateLevels", "life:CommittedFates"],
        ),
        "CommittedFates is writeOnce",
    ),
    "a system writing the app's input": (
        lambda c: c.set("System_Aging", writesComponent=["life:LifeClock", "life:Origin"]),
        "Origin is set by the app",
    ),
    "state nobody writes": (lambda c: c.remove("System_Mortality"), "no system writes Death"),
    "a component that doesn't exist": (lambda c: c.set("System_Aging", readsComponent="life:Soul"), "Soul, which is not a component"),
    "an active system with no file": (lambda c: c.set("System_Aging", systemStatus="Active"), "doesn't exist"),
    "a lock that isn't permanent": (
        lambda c: c.edit("schema/components.ttl", "life:lockedBy life:committedTraitLevels", "life:lockedBy life:fateLevels"),
        "not in a writeOnce component",
    ),
}


@pytest.mark.parametrize(("break_it", "expected"), BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, break_it: Callable[[Copy], object], expected: str) -> None:
    break_it(life)
    problems = life.problems()
    assert any(expected in problem for problem in problems), problems


def test_a_key_written_twice_is_refused(life: Copy) -> None:
    life.edit("data/time.jsonld", '"stepSeconds": 1 }', '"stepSeconds": 1, "stepSeconds": 2 }')
    with pytest.raises(OntologyError, match="stepSeconds"):
        load(life.root)


def test_the_report_names_what_does_nothing_yet(life: Copy) -> None:
    life.add("Gene_Whistling", "GeneDefinition", geneExpression="Blended", mutationChance=0.01)
    assert life.problems() == []
    assert report(load(life.root)) == ["Gene_Whistling influences nothing"]
