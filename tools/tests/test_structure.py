"""Breaks a copy of the real ontology in one way at a time, and expects the build to say what is wrong."""

from __future__ import annotations

import importlib
import json
import shutil
from collections.abc import Callable
from pathlib import Path

import pytest
from conftest import Case, Copy
from morrow_ontology.cli import ROOT, find_problems, generate
from morrow_ontology.model import ENFORCERS, LIFE, Entry, OntologyError, Reader, data_context, data_files, load, name_of, parse_json
from morrow_ontology.structure import shape_problems
from rdflib import RDFS, SH, BNode, Graph, Literal, URIRef
from rdflib.collection import Collection

SIZE, TOUCH = "Trait_BodySize", "Influence_CompanyOnTrustfulness"
LONG = "https://github.com/hmatt1/morrow/ontology#"
ENERGY = {"quantity": "life:State_Energy", "atLeast": 0.5}
ADULT = {"duringStage": "life:LifeStage_Adult"}


def field(name: str, on: str, value_range: str, extra: str = "", comment: str = "Added by a test.") -> str:
    """A property in Turtle."""
    kind = "Datatype" if value_range.startswith("xsd:") else "Object"
    return (
        f'life:{name} a owl:{kind}Property ; rdfs:domain life:{on} ; rdfs:range {value_range} ; {extra}\n    rdfs:comment "{comment}" .\n'
    )


def test_the_real_ontology_is_sound() -> None:
    assert find_problems(load(ROOT)) == []


def test_the_build_needs_no_samples(life: Copy) -> None:
    """Everything in ontology/samples can be thrown away, and what is left still holds together."""
    shutil.rmtree(life.root / "ontology/samples")
    o = load(life.root)
    assert find_problems(o, samples=False) == []
    assert {entry.cls.name for entry in o.entries.values()} == {"System", "WorldRulesDefinition"}


def test_nothing_else_may_name_a_sample(life: Copy) -> None:
    """A definition outside the samples that names one is told so by name, and not only by failing without them."""
    node = {"@id": "life:Mutation_Early", "@type": "MutationDefinition", "summary": "Added by a test.", "onlyTo": "life:Gene_EarGrowth"}
    rest = {"does": "Shift", "appliesTo": "Alleles", "mutationChance": 0.1, "mutationSize": 0.1}
    text = json.dumps({"@context": "../../context.jsonld", "@graph": [{**node, **rest}]})
    (life.root / "ontology/data/life/early.jsonld").write_text(text, encoding="utf-8")
    named = "data/life/early.jsonld: Mutation_Early names Gene_EarGrowth, which is only a sample"
    assert any(named in problem for problem in life.problems())


def test_generating_twice_gives_the_same_files() -> None:
    assert generate(load(ROOT)) == generate(load(ROOT))


INPUT = {
    # Exact types
    "true for a number": Case(
        lambda c: c.set(SIZE, startingLevel=True), "quantities.jsonld: Trait_BodySize.startingLevel must be a number, not true"
    ),
    "text for a number": Case(lambda c: c.set(SIZE, startingLevel="0.5"), 'Trait_BodySize.startingLevel must be a number, not "0.5"'),
    "text for a flag": Case(lambda c: c.set("State_Stress", visible="true"), 'State_Stress.visible must be true or false, not "true"'),
    "a number for a flag": Case(lambda c: c.set("State_Stress", visible=1), "State_Stress.visible must be true or false, not 1"),
    "a fraction for a whole number": Case(
        lambda c: c.set("Timescale_Hour", lastsSeconds=1.5), "time.jsonld: Timescale_Hour.lastsSeconds must be a whole number, not 1.5"
    ),
    "a number for text": Case(lambda c: c.set(SIZE, summary=5), "Trait_BodySize.summary must be text, not 5"),
    "an unknown choice": Case(
        lambda c: c.set("Gene_EarGrowth", geneExpression="Loudest"), "Gene_EarGrowth.geneExpression must be one of Blended"
    ),
    # Numbers there are none of
    "not a number": Case(lambda c: c.set(SIZE, startingLevel=float("nan")), "Trait_BodySize.startingLevel is too large, or not a number"),
    "infinity": Case(lambda c: c.set(TOUCH, strength=float("inf")), "Influence_CompanyOnTrustfulness.strength is too large"),
    "infinity in disguise": Case(
        lambda c: c.renumber("samples/influences.jsonld", "strength", "1e999"),
        "Influence_GeneOnBodySize.strength is too large",
    ),
    "a whole number that doesn't fit": Case(
        lambda c: c.set("Timescale_Hour", lastsSeconds=2**63), "Timescale_Hour.lastsSeconds is too large"
    ),
    # Units
    "a level above 1": Case(lambda c: c.set(SIZE, startingLevel=1.5), "Trait_BodySize.startingLevel is 1.5, but Level is never above 1"),
    "a negative weight": Case(lambda c: c.set("Action_Hop", effort=-1), "Action_Hop.effort is -1, but Weight is never below 0"),
    "an influence of no strength": Case(
        lambda c: c.set(TOUCH, strength=0), "Influence_CompanyOnTrustfulness.strength is 0, but Strength never is"
    ),
    # Nothing where something belongs
    "null": Case(
        lambda c: c.edit("samples/time.jsonld", '"lastsSeconds": 60', '"lastsSeconds": null'), "Timescale_Minute.lastsSeconds is null"
    ),
    "null in a list": Case(lambda c: c.set("Circumstance_SuspectsFood", onlyWhen=[None]), "Circumstance_SuspectsFood.onlyWhen[0] is null"),
    "an empty list": Case(lambda c: c.set(TOUCH, scaledBy=[]), "Influence_CompanyOnTrustfulness.scaledBy is an empty list"),
    "a list for one value": Case(lambda c: c.set(SIZE, startingLevel=[0.2]), "Trait_BodySize.startingLevel holds one value, not a list"),
    # Keys
    "a misspelled field": Case(lambda c: c.set(SIZE, startingLevle=0.2), "Trait_BodySize.startingLevle is not a field of TraitDefinition"),
    "a field of another class": Case(
        lambda c: c.set("Gene_EarGrowth", halfLifeHours=2), "Gene_EarGrowth.halfLifeHours is not a field of GeneDefinition"
    ),
    "a key spelled in full": Case(lambda c: c.set(SIZE, **{f"{LONG}startingLevel": 0.2}), "is not a field of TraitDefinition"),
    "a key written twice": Case(
        lambda c: c.edit("samples/time.jsonld", '"lastsSeconds": 60', '"lastsSeconds": 60, "lastsSeconds": 61'),
        "time.jsonld: Timescale_Minute.lastsSeconds is written twice",
    ),
    "a key written twice in a part": Case(
        lambda c: c.renumber("samples/world.jsonld", "weight", '{}, "weight": 0.9'),
        "Temper_Morrow.caution.weight is written twice",
    ),
    "a nested context": Case(lambda c: c.set(SIZE, **{"@context": {"@vocab": "x"}}), "Trait_BodySize.@context isn't allowed here"),
    "a context in a part": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{"@context": {}, **ENERGY}]),
        "Influence_CompanyOnTrustfulness.onlyWhen[0].@context isn't allowed here",
    ),
    "a part with a type of its own": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{"@type": "QuantityTest", **ENERGY}]), "onlyWhen[0].@type isn't allowed here"
    ),
    # Ids and references
    "the same name twice": Case(lambda c: c.add("Gene_EarGrowth", "GeneDefinition"), "Gene_EarGrowth is declared twice"),
    "the same name in both spellings": Case(
        lambda c: c.add_node({"@id": f"{LONG}Gene_EarGrowth", "@type": "GeneDefinition", "summary": "The same gene."}),
        "Gene_EarGrowth is declared twice, here and in samples/quantities.jsonld",
    ),
    "an id of another kind": Case(
        lambda c: c.add_node({"@id": "Gene_X", "@type": "GeneDefinition"}), 'needs an @id written life:Name, not "Gene_X"'
    ),
    "an entry that isn't one": Case(lambda c: c.add_node("life:Gene_EarGrowth"), "must be an object, not"),
    "a whole object for a reference": Case(
        lambda c: c.set(SIZE, developsDuring={"@id": "life:Window_BodyGrowth"}),
        "Trait_BodySize.developsDuring must name a WindowDefinition, not hold one",
    ),
    "a reference without its prefix": Case(
        lambda c: c.set(SIZE, developsDuring="Window_BodyGrowth"), "must name a WindowDefinition, written life:Name"
    ),
    "the same reference twice": Case(
        lambda c: c.set("Illness_Starvation", relievedBy=["life:Action_Feed", f"{LONG}Action_Feed"]),
        "relievedBy[1] names Action_Feed a second time",
    ),
    # Parts
    "a test of no known kind": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{"atLeast": 0.5}]), "Influence_CompanyOnTrustfulness.onlyWhen[0] must have exactly one of"
    ),
    "a test of two kinds": Case(
        lambda c: c.set(TOUCH, onlyWhen=[ENERGY, {"duringStage": "life:LifeStage_Adult", **ENERGY}]),
        "influences.jsonld: Influence_CompanyOnTrustfulness.onlyWhen[1] must have exactly one of",
    ),
    "a list in a list": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{"anyOf": [{"noneOf": [ENERGY]}]}]),
        "Influence_CompanyOnTrustfulness.onlyWhen[0].anyOf[0] must have exactly one of",
    ),
    "a mistake deep inside a part": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{"anyOf": [ENERGY, {**ENERGY, "atLeast": "half"}]}]),
        "influences.jsonld: Influence_CompanyOnTrustfulness.onlyWhen[0].anyOf[1].atLeast must be a number",
    ),
    "a part that isn't one": Case(
        lambda c: c.set("Temper_Morrow", noise=0.25), "Temper_Morrow.noise must be an object with the fields of a Pull"
    ),
}

SCHEMA = {
    "one name for two things": Case(
        # The group a rule is in is called that already.
        lambda c: c.append("schema/mind/creature.ttl", field("group", "Trace", "life:Creature")),
        "group is explained twice, so one name would mean two things",
    ),
    "a class without a comment": Case(
        lambda c: c.append("schema/core/core.ttl", "life:Mood a owl:Class ; rdfs:subClassOf life:Part ."), "Mood has no rdfs:comment"
    ),
    "an annotation nobody declared": Case(
        lambda c: c.edit("schema", "life:writeOnce true", "life:computed true"),
        "computed is used in schema but declared nowhere",
    ),
    "a property on nothing": Case(
        lambda c: c.append(
            "schema/core/core.ttl", 'life:mood a owl:DatatypeProperty ; rdfs:range xsd:string ; rdfs:comment "Added by a test." .'
        ),
        "property mood has no rdfs:domain",
    ),
    "a property of the wrong kind": Case(
        lambda c: c.edit("schema", "life:cause a owl:ObjectProperty", "life:cause a owl:DatatypeProperty"),
        "property cause is the wrong kind",
    ),
    "a class of no root": Case(
        lambda c: c.append("schema/core/core.ttl", 'life:Mood a owl:Class ; rdfs:comment "Added by a test." .'),
        "class Mood is no kind of",
        "check_roots",
    ),
    "a kind that is an individual": Case(
        lambda c: c.edit(
            "schema",
            "rdfs:subClassOf life:Entity , life:Cue , life:Source",
            "rdfs:subClassOf life:Definition , life:Entity , life:Cue , life:Source",
        ),
        "class Thing is both a Definition and a Entity (rule: Ontology 6)",
        "check_roots",
    ),
    "roots that can mix": Case(
        lambda c: c.edit("schema", "life:Entity life:Component life:Record", "life:Component life:Record"),
        "are owl:AllDisjointClasses",
    ),
    "an individual in the data": Case(
        lambda c: c.add("Thing_ThisBlanket", "Thing"), "only definitions and systems are written in data (rule: Ontology 6)"
    ),
    "a number without a unit": Case(
        lambda c: c.edit("schema", 'life:unit life:Strength ; life:moreMeans "it is pushed', 'life:moreMeans "it is pushed'),
        "property strength holds a number, so it needs a life:unit (rule: Ontology 1)",
        "check_numbers",
    ),
    "a number in a comment": Case(
        lambda c: c.edit("schema", 'rdfs:comment "What pushes.', 'rdfs:comment "What pushes, at most 0.3 a day.'),
        "the comment of cause fixes the number 0.3",
        "check_numbers",
    ),
    "a number that doesn't say which way it pushes": Case(
        lambda c: c.edit("schema", 'life:moreMeans "it is chosen less" ;', ""),
        "property effort holds a number, so it must say",
        "check_meanings",
    ),
    "a shape with choices of its own": Case(
        lambda c: c.edit("shapes", "sh:datatype life:Curve ; sh:maxCount 1", 'sh:datatype life:Curve ; sh:in ( "Linear" ) ; sh:maxCount 1'),
        "the shape of curve writes its own choices with sh:in",
        "check_choices",
    ),
    "a list of choices nothing uses": Case(
        lambda c: c.append("schema/core/core.ttl", 'life:Mood a rdfs:Datatype ; owl:oneOf ( "Happy" ) ; rdfs:comment "Added by a test." .'),
        "no property has Mood as its range (rule: Ontology 3)",
        "check_choices",
    ),
    "a saved score": Case(
        lambda c: c.append(
            "schema/core/core.ttl", field("score", "Impression", "xsd:double", 'life:unit life:Expectation ; life:moreMeans "better" ;')
        ),
        "Impression.score saves an Expectation",
        "check_saved",
    ),
    "a kind that comes with impressions": Case(
        lambda c: c.append("schema/core/core.ttl", field("knows", "SpeciesDefinition", "life:Impression")),
        "SpeciesDefinition.knows could hold a Impression, but only a world has those",
        "check_nothing_is_foretold",
    ),
    "a kind that is comforting from the start": Case(
        lambda c: c.append(
            "schema/core/core.ttl",
            field("comforting", "ThingKindDefinition", "xsd:double", 'life:unit life:Expectation ; life:moreMeans "better" ;'),
        ),
        "ThingKindDefinition.comforting gives an Expectation from the start",
        "check_nothing_is_foretold",
    ),
    "a default of the wrong kind": Case(
        lambda c: c.edit("schema", 'life:defaultsTo "Linear"', 'life:defaultsTo "Curly"'), "curve can't default to Curly"
    ),
    "a part nothing recognizes": Case(
        lambda c: c.edit("schema", "    life:recognizedBy life:duringStage ;\n", ""),
        "StageTest is one of several kinds of SimpleTest, so it needs recognizedBy",
    ),
    "two parts recognized by the same field": Case(
        lambda c: c.edit(
            "schema", "rdfs:domain life:StageTest", "rdfs:domain [ a owl:Class ; owl:unionOf ( life:StageTest life:CircumstanceTest ) ]"
        ),
        "CircumstanceTest has that field too",
    ),
}

SHAPES = {
    "a shape missing a field": Case(
        lambda c: c.edit("shapes", "life:DevelopsDuringField , life:StartingLevelField", "life:DevelopsDuringField"),
        "GrowthChannelDefinition.startingLevel is in the schema but not in its shape",
    ),
    "a shape with a field too many": Case(
        lambda c: c.edit(
            "shapes",
            "sh:property [ sh:path life:geneExpression",
            "sh:property life:LevelField ;\n    sh:property [ sh:path life:geneExpression",
        ),
        "GeneDefinition.level is in its shape but not in the schema",
    ),
    "an open shape": Case(lambda c: c.edit("shapes", "sh:closed true", "sh:closed false"), "must be sh:closed"),
    "a field that could be anything": Case(
        lambda c: c.edit("shapes", "sh:path life:effect ; sh:class life:Changeable", "sh:path life:effect"),
        "InfluenceDefinition.effect needs exactly one sh:datatype or sh:class",
    ),
    "a list with a limit": Case(
        lambda c: c.edit(
            "shapes",
            "sh:path life:scaledBy ; sh:class life:Factor",
            "sh:path life:scaledBy ; sh:class life:Factor ; sh:maxCount 3",
        ),
        "has sh:maxCount 3 in its shape",
    ),
    "a class with two shapes": Case(
        lambda c: c.append(
            "shapes/core/core.ttl",
            "life:SecondGeneShape a sh:NodeShape ; sh:targetClass life:GeneDefinition ; sh:closed true ; sh:property life:SummaryField .",
        ),
        "GeneDefinition has its fields in 2 shapes",
    ),
    "a shape for an abstract class": Case(
        lambda c: c.append(
            "shapes/core/core.ttl", "life:TestShape a sh:NodeShape ; sh:targetClass life:Test ; sh:property life:SummaryField ."
        ),
        "TestShape is for Test, which is abstract",
    ),
    "a range the schema doesn't give": Case(
        lambda c: c.edit(
            "shapes",
            "sh:path life:core ; sh:class life:CoreDefinition",
            "sh:path life:core ; sh:class life:RegionDefinition",
        ),
        "SpeciesDefinition.core is a RegionDefinition in its shape but not in the schema",
    ),
}

COMPONENTS = {
    "a component nobody owns": Case(lambda c: c.edit("schema", "    life:ownedBy life:World ;\n", ""), "says no entity in ownedBy"),
    "a lock that isn't permanent": Case(
        lambda c: c.edit("schema", "life:lockedBy life:committedTraitLevels", "life:lockedBy life:stateLevels"),
        "not in a writeOnce component",
    ),
    "a list without a bound": Case(
        lambda c: c.edit("schema", "    life:untilEnded true ;\n    rdfs:domain life:Traces", "    rdfs:domain life:Traces"),
        "Traces.traces is a list, so it must say how it is bounded",
    ),
    "a list whose records look alike": Case(
        lambda c: c.edit("schema", "    life:identifiedBy ( life:seenThing life:seenSomeone ) ;\n", ""),
        "must say in identifiedBy what tells its records apart",
    ),
    "a list told apart by what isn't there": Case(
        lambda c: c.edit("schema", "( life:seenThing life:seenSomeone )", "( life:serial )"),
        "Sightings.sightings names serial, which is not a field of Sighting",
    ),
    "a list that forgets anything": Case(
        lambda c: c.edit("schema", "    life:forgetsLowest ( life:lastSecond ) ;\n", ""),
        "needs forgetsLowest together with keepsAtMost",
    ),
    "a list with its limit in the schema": Case(
        lambda c: c.edit("schema", "life:keepsAtMost life:sightingsKept", "life:keepsAtMost 100"),
        "must give keepsAtMost the name of a field of WorldRulesDefinition",
    ),
    "a permanent list": Case(
        lambda c: c.edit("schema", "life:Ailments a owl:Class ;", "life:Ailments a owl:Class ;\n    life:writeOnce true ;"),
        "is a list in a writeOnce component, so it must be keptForGood",
    ),
}

TRACES = '    life:storedAs "OwnEntity" ;\n    life:identifiedBy ( life:dimension life:source ) ;\n'
WHERE = 'life:whereabouts a owl:ObjectProperty ;\n    life:storedAs "Whole" ;\n'
STORED = {
    "a list that doesn't say how it is stored": Case(
        lambda c: c.edit("schema/mind", TRACES, TRACES.split("\n", 1)[1]),
        "Traces.traces holds records, so it must say in storedAs whether each is one of OwnEntity, Whole (rule: Ontology 10)",
        "check_storage",
    ),
    "a record that doesn't say how it is stored": Case(
        lambda c: c.edit("schema/core", WHERE, WHERE.split("\n", 1)[0] + "\n"), "Whereabouts.whereabouts holds records, so it must say"
    ),
    "a way of storing there isn't": Case(
        lambda c: c.edit("schema/mind", TRACES, TRACES.replace("OwnEntity", "Somewhere")), "Traces.traces holds records, so it must say"
    ),
    "an entity of its own that is like any other": Case(
        lambda c: c.edit("schema/mind", TRACES, TRACES.split("\n", 1)[0] + "\n"),
        "Traces.traces is an OwnEntity, so it must say in identifiedBy what tells it apart",
    ),
    "a single one that is like any other": Case(
        lambda c: c.edit("schema/mind", "    life:identifiedBy ( life:serial ) ;\n    life:optional true ;", "    life:optional true ;"),
        "CurrentActivity.currentActivity is an OwnEntity, so it must say in identifiedBy",
    ),
    "an entity of its own that is nobody's": Case(
        lambda c: c.edit(
            "schema/mind",
            "life:Traces a owl:Class ;\n    rdfs:subClassOf life:Component ;\n    life:ownedBy life:Creature ;",
            "life:Traces a owl:Class ;\n    rdfs:subClassOf life:Component ;",
        ),
        "Traces.traces is an OwnEntity, so its component must say in ownedBy whose it is",
    ),
    "an entity in a picture of somebody": Case(
        # A copy of a body's parts would be entities inside what is kept in one piece.
        lambda c: c.edit(
            "schema/life/body.ttl",
            "    rdfs:domain life:Body ;\n    rdfs:range life:BodyPart ;",
            "    rdfs:domain [ a owl:Class ; owl:unionOf ( life:Body life:Appearance ) ] ;\n    rdfs:range life:BodyPart ;",
        ),
        "LastSeen.lastSeen.bodyParts is an OwnEntity, but it is inside a record, and that is kept in one piece",
    ),
    "a piece of a record that wants to be more": Case(
        lambda c: c.edit(
            "schema/life/body.ttl",
            "life:measures a owl:ObjectProperty ;",
            'life:measures a owl:ObjectProperty ;\n    life:storedAs "Whole" ;',
        ),
        "measures says storedAs, but no component has it",
    ),
    "a level that is stored like a record": Case(
        lambda c: c.edit(
            "schema/life",
            "life:stateLevels a owl:DatatypeProperty ;",
            'life:stateLevels a owl:DatatypeProperty ;\n    life:storedAs "Whole" ;',
        ),
        "StateLevels.stateLevels says storedAs, but holds no records",
    ),
    "a list kept whole for no reason": Case(
        lambda c: c.edit("schema/mind", TRACES, TRACES.replace("OwnEntity", "Whole")),
        "Traces.traces must say in storedBecause why a list is kept Whole",
    ),
    "an activity of its own for no reason": Case(
        lambda c: c.edit("schema/family", 'life:storedBecause "It is an activity like any other, and is referred to like one." ;', ""),
        "Visits.playing must say in storedBecause why a single record is an OwnEntity",
    ),
    "a reason for what is plain": Case(
        lambda c: c.edit("schema/mind", TRACES, TRACES + '    life:storedBecause "Because." ;\n'),
        "Traces.traces says storedBecause, but nobody",
    ),
}

SEPARATION = {
    "a sample something else needs": Case(
        lambda c: c.append("schema/core/core.ttl", "life:Definition rdfs:seeAlso life:Gene_EarGrowth ."),
        "Gene_EarGrowth is only a sample, but schema names it (rule: Ontology 9)",
        "check_samples_stay_apart",
    ),
    "someone from elsewhere who acts here": Case(
        lambda c: c.edit("schema/family", "life:Individual , life:Someone ;", "life:Individual , life:Someone , life:Receiver ;"),
        "Outsider lives elsewhere, so it can't be a Receiver here",
    ),
    "a lock on a list that names other things": Case(
        lambda c: c.edit("schema/life", "( life:block life:address life:onSide life:channel )", "( life:channel life:block )"),
        "Body.bodyParts and its lock committedMeasures must be tables of the same thing, or lists of it",
    ),
}

RULES = {
    "a rule nothing holds": Case(
        lambda c: c.edit("rules.ttl", 'life:enforcedBy "Review" .', 'life:enforcedBy "Check" .'),
        "rule Game 2 says a Check holds it, but none names it",
    ),
    "a shape that holds a rule there isn't": Case(
        lambda c: c.edit("shapes", "life:enforces life:Game4", "life:enforces life:Ontology99"),
        "DirectionLocksRule enforces Ontology 99, which is not a rule",
    ),
    "a rule that doesn't know what holds it": Case(
        lambda c: c.edit("rules.ttl", 'life:enforcedBy "Shape" , "Check" .', 'life:enforcedBy "Check" .'),
        "holds rule Game 1 as a Shape, but the rule doesn't say so",
    ),
    "a rule held by wishes": Case(
        lambda c: c.edit("rules.ttl", '"Review"', '"Hope"'), "rule Game 2 is enforcedBy Hope, which is not one of"
    ),
    "a retired name used again": Case(
        lambda c: c.append("retired.txt", "Gene_EarGrowth\n"),
        "Gene_EarGrowth was released and retired, so its name can't be used again (rule: Living pets 2)",
        "check_retired",
    ),
    "new content that forgets who already lives": Case(
        lambda c: c.edit("schema", '    life:forTheLiving "Exposure to it from then on." ;\n', ""),
        "SignalDefinition: A class with instances must say in forTheLiving",
        "LivingRule",
    ),
    "a trait nobody can see": Case(
        lambda c: c.set(SIZE, playerSees=None), "Trait_BodySize: A Body trait needs playerSees alone", "TraitShowsRule"
    ),
    "a character with a good end": Case(
        lambda c: c.set("Trait_Curiosity", playerSeesLow=None),
        "Trait_Curiosity: A Body trait needs playerSees alone. A Character trait needs",
        "TraitShowsRule",
    ),
    "a visible state nobody can see": Case(
        lambda c: c.set("State_Stress", playerSees=None), "State_Stress: A visible state needs playerSees", "StateShowsRule"
    ),
    "a warning nobody can see": Case(
        lambda c: c.set("WarningSign_Queasy", playerSees=None), "WarningSign_Queasy: A warning sign needs playerSees", "WarningShowsRule"
    ),
    "a number the player sees": Case(
        lambda c: c.set(SIZE, playerSees="Its ears are 5 inches long."),
        "Trait_BodySize.playerSees: What the player sees and is told",
        "PlayerSeesField",
    ),
    "a number in a low trait": Case(
        lambda c: c.set("Trait_Curiosity", playerSeesLow="It is 10% curious."), "Trait_Curiosity.playerSeesLow", "PlayerSeesLowField"
    ),
    "a number in a high trait": Case(
        lambda c: c.set("Trait_Curiosity", playerSeesHigh="It is 90% curious."), "Trait_Curiosity.playerSeesHigh", "PlayerSeesHighField"
    ),
    "a number in a hint": Case(
        lambda c: c.set("WarningSign_Queasy", playerHint="Its nausea is at 40%."),
        "WarningSign_Queasy.playerHint: What the player sees and is told",
        "PlayerHintField",
    ),
    "character that locks": Case(
        lambda c: c.set("Trait_Curiosity", developsDuring="life:Window_BodyGrowth"),
        "Trait_Curiosity: A Character trait can't develop during an Irreversible window, because character never locks. (rule: Game 4)",
        "CharacterNeverLocksRule",
    ),
    "a part that could change its mind": Case(
        lambda c: c.set("Direction_Spread", developsDuring="life:Window_Temperament"),
        "the window of a direction must be Irreversible. (rule: Game 4)",
        "DirectionLocksRule",
    ),
    "a sudden death": Case(
        lambda c: c.set("Illness_Starvation", rescueHours=3),
        "Illness_Starvation.rescueHours: A player always has at least 24",
        "RescueHoursField",
    ),
    "a death without time to help": Case(
        lambda c: c.set("Illness_Starvation", rescueHours=None),
        "Illness_Starvation: fatalAfterHours and rescueHours only mean something together",
        "FatalRule",
    ),
    "a death without warning": Case(
        lambda c: c.set("Illness_Starvation", warningSign=None), "at least one warning sign", "WarningSignField"
    ),
    "an illness nothing helps": Case(
        lambda c: c.set("Illness_Starvation", relievedBy=None), "at least one action that relieves it", "RelievedByField"
    ),
}

DATA = {
    "a missing field": Case(lambda c: c.set(SIZE, startingLevel=None), "quantities.jsonld: Trait_BodySize.startingLevel"),
    "a missing field of a part": Case(
        lambda c: c.set("Temper_Morrow", noise={"scaledBy": [{"quantity": "life:Trait_Curiosity"}]}), "Temper_Morrow.noise.weight"
    ),
    "a reference to nothing": Case(lambda c: c.set(SIZE, developsDuring="life:Window_Nope"), "Trait_BodySize.developsDuring"),
    "a reference to the wrong thing": Case(lambda c: c.set(SIZE, developsDuring="life:Gene_EarGrowth"), "Trait_BodySize.developsDuring"),
    "changing a gene": Case(lambda c: c.set(TOUCH, effect="life:Gene_Sociability"), "Influence_CompanyOnTrustfulness.effect"),
    "a test that tests nothing": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{"quantity": "life:State_Energy"}]), "onlyWhen[0]: This test needs atLeast, below, or both"
    ),
    "a test nothing passes": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{**ENERGY, "below": 0.4}]), "Influence_CompanyOnTrustfulness.onlyWhen[0].atLeast"
    ),
    "a level below 0 in a test": Case(
        lambda c: c.set(TOUCH, onlyWhen=[{**ENERGY, "atLeast": -0.5}]), "Influence_CompanyOnTrustfulness.onlyWhen[0].atLeast"
    ),
    "a name without its prefix": Case(
        lambda c: c.add("Moment", "TimescaleDefinition", lastsSeconds=5), "Moment must be named life:Timescale_"
    ),
    "names that differ only in case": Case(
        lambda c: c.add("Signal_Airtime", "SignalDefinition"), "Signal_Airtime and Signal_AirTime differ only in case"
    ),
    "an unknown class": Case(lambda c: c.add("Mood_Happy", "MoodDefinition"), 'Mood_Happy has @type "MoodDefinition"'),
    "a window closing before it opens": Case(lambda c: c.set("Window_PartGrowth", closesAtDay=0.5), "Window_PartGrowth.opensAtDay"),
    "an irreversible window that never closes": Case(
        lambda c: c.set("Window_PartGrowth", closesAtDay=None), "An Irreversible window needs closesAtDay"
    ),
    "an irreversible window that stays plastic": Case(
        lambda c: c.set("Window_PartGrowth", plasticityAfterClosing=0.2), "An Irreversible window needs closesAtDay"
    ),
    "rest without a half-life": Case(lambda c: c.set("State_Warmth", halfLifeHours=None), "State_Warmth: restingLevel and halfLifeHours"),
    "a lasting share of nothing": Case(
        lambda c: c.set("Dimension_Comforting", imprintsDuring=None), "Dimension_Comforting: lastingShare and imprintsDuring"
    ),
    "learning from an apple's state": Case(
        lambda c: c.set("Dimension_Fun", learnsFrom="life:State_Rot"), "learnsFrom must describe a Creature"
    ),
    "a hungry apple": Case(
        lambda c: c.set("ThingKind_Ball", startsWith=[{"state": "life:State_Energy", "level": 1}]),
        "ThingKind_Ball: A kind of thing can only start with states",
    ),
    "a rotting room": Case(
        lambda c: c.set("PlaceKind_Room", startsWith=[{"state": "life:State_Rot", "level": 1}]),
        "PlaceKind_Room: A kind of place can only start",
    ),
    "a caretaker with drives": Case(
        lambda c: c.set("Action_Cuddle", hopes=[{"seeks": "life:Dimension_Fun", "from": "Other"}]),
        "Action_Cuddle: Only a Creature's action can have appeal and hopes",
    ),
    "an affordance of nothing": Case(
        lambda c: c.set("Action_Hop", needsAffordance="life:Affordance_Soft"), "Action_Hop: An action that needsAffordance"
    ),
    "declining without an Other": Case(
        lambda c: c.set("Action_Hop", declinedWhen=[ENERGY]), "Action_Hop: Only an action that involves an Other"
    ),
    "an after-effect of a box": Case(
        lambda c: c.set("ThingKind_CardboardBox", emits=[{"signal": "life:Signal_Cover", "level": 1, "to": "Inside", "afterSeconds": 5}]),
        "ThingKind_CardboardBox: Only an action's emission can have afterSeconds",
    ),
}


def add_mutation(**fields: object) -> Callable[[Copy], object]:
    return lambda c: c.add("Mutation_New", "MutationDefinition", mutationChance=0.1, **fields)


def add_reading(**reckoned: object) -> Callable[[Copy], object]:
    return lambda c: c.add("Reading_New", "ReadingDefinition", reckonedFrom=reckoned, fullAt=1)


def back(change: Callable[[dict], object]) -> Callable[[Copy], object]:
    """Changes the one sprout founders have on their back."""
    return lambda c: c.found(lambda blocks: change(blocks["Back"]["foundsSprouts"][0]))


def branch(c: Copy, address: str, on: str, **fields: object) -> None:
    """Gives founders one more sprout on their back, on another one."""

    def grow(blocks: dict[str, dict]) -> None:
        bud = {key: value for key, value in blocks["Back"]["foundsSprouts"][0].items() if key not in ("onRegion", "mirrored")}
        blocks["Back"]["foundsSprouts"].append({**bud, "address": address, "onSprout": on, **fields})

    c.found(grow)


def limit(**limits: int) -> Callable[[Copy], object]:
    usual = {"mostParts": 24, "deepestBranching": 4, "mostOccurrences": 12, "additionsPerPassing": 1}
    return lambda c: c.set("Species_Morrow", bodyLimits={**usual, **limits})


LENGTH = {"channel": "life:Channel_Length", "atLeast": 0.5}
BODIES = {
    # What the shapes hold
    "an amount of something that has none": Case(
        lambda c: c.set("Action_BuildNest", onlyWhen=[{"quantity": "life:State_Stress", "atMost": 3}]), "Only a reading has a raw amount"
    ),
    "a room that hatches": Case(
        lambda c: c.set("State_Openness", during="Egg"), "State_Openness: Only a Creature hatches, so only a state that describes one"
    ),
    "a caretaker that hatches": Case(
        lambda c: c.set("Action_Cuddle", during="Both"), "Action_Cuddle: Only a Creature hatches, so only a Creature's action"
    ),
    "an Other of no kind": Case(
        lambda c: c.set("Action_Cuddle", otherIs=None), "Action_Cuddle: An action that involves an Other must say in otherIs"
    ),
    "a kind of nobody": Case(
        lambda c: c.set("Action_Hop", otherIs="Egg"), "Action_Hop: An action that involves an Other must say in otherIs"
    ),
    "a sprout in two places": Case(
        back(lambda bud: bud.update(onSprout="bud")), "foundsSprouts[0]: A sprout or part is attached to one thing"
    ),
    "a sprout on nothing": Case(back(lambda bud: bud.pop("onRegion")), "foundsSprouts[0]: A sprout or part is attached to one thing"),
    "a shift of no size": Case(add_mutation(does="Shift", appliesTo="Alleles"), "Mutation_New: A Shift and a Move go some way"),
    "a copy of some size": Case(
        add_mutation(does="Copy", appliesTo="Alleles", mutationSize=0.1), "Mutation_New: A Shift and a Move go some way"
    ),
    "a gene that moves": Case(add_mutation(does="Move", appliesTo="Alleles", mutationSize=0.1), "Mutation_New: Only a sprout is attached"),
    "a gene that turns up elsewhere": Case(
        add_mutation(does="Graft", appliesTo="Alleles", mutationSize=0.1), "Mutation_New: Only a sprout is attached anywhere"
    ),
    "a graft that sits in what it is beside": Case(
        add_mutation(does="Graft", appliesTo="Sprouts", mutationSize=0), "Mutation_New: A Shift and a Move go some way"
    ),
    "a gene that branches": Case(add_mutation(does="Extend", appliesTo="Alleles"), "Mutation_New: Only a sprout is attached anywhere"),
    "a gene in a sprout": Case(
        add_mutation(does="Shift", appliesTo="Sprouts", mutationSize=0.1, onlyTo="life:Gene_EarGrowth"), "Mutation_New: onlyTo names genes"
    ),
    "losing half a sprout": Case(
        add_mutation(does="Lose", appliesTo="Sprouts", onlyTo="life:Channel_Hue"), "Mutation_New: onlyTo names genes for Alleles"
    ),
    "a family without bounds": Case(
        lambda c: c.set("Species_Morrow", bodyLimits=None), "Species_Morrow: A species whose founders carry anything needs bodyLimits"
    ),
    "parts that join and come apart": Case(
        lambda c: c.set("Channel_Joining", developsDuring="life:Window_Lifelong"), "Channel_Joining: A Joining channel needs joinsAt"
    ),
    "length that joins": Case(lambda c: c.set("Channel_Length", joinsAt=0.5), "Channel_Length: A Joining channel needs joinsAt"),
    "counting by length": Case(add_reading(gathers="Count", multiplies="life:Channel_Length"), "A Count only counts parts"),
    "a sum of nothing": Case(add_reading(gathers="Sum"), "Every other way of gathering needs"),
    "a circumstance of one part": Case(
        lambda c: c.set("Influence_ColdAirOnDown", where=[{"channel": "life:Channel_Length"}]), "where[0]: This test needs atLeast"
    ),
    "an action that makes a creature": Case(
        lambda c: c.set("Action_BuildNest", makes=[{"madeKind": "life:Species_Morrow", "goesTo": "Place", "at": "Start", "howMany": 1}]),
        "Action_BuildNest.makes[0].madeKind",
    ),
    # What founders carry
    "two things at one address": Case(
        lambda c: c.found(lambda blocks: blocks["Back"]["foundsAlleles"][0].update(address="bud")),
        "samples/bodies.jsonld: Species_Morrow.foundsWith[4] has two occurrences at bud, and an address belongs to one",
    ),
    "a block twice": Case(
        lambda c: c.found(lambda blocks: blocks["Nature"].update(block="life:Block_Habits")), "foundsWith gives Block_Habits twice"
    ),
    "two variants and no way to choose": Case(
        lambda c: c.set("Block_Back", scaffoldExpression=None), "so Block_Back must say in scaffoldExpression which of two variants"
    ),
    "a sprout with two lengths": Case(
        back(lambda bud: bud["foundsLevels"].append(bud["foundsLevels"][0])), "foundsSprouts[0] gives Channel_Length twice"
    ),
    "a sprout on one that isn't there": Case(
        lambda c: branch(c, "tip", "stem"), "foundsSprouts[2] is attached to stem, but there is no such sprout in the same block"
    ),
    "a sprout on one of another block": Case(lambda c: branch(c, "tip", "ear"), "is attached to ear, but there is no such sprout"),
    "sprouts that carry each other": Case(
        lambda c: (branch(c, "tip", "end"), branch(c, "end", "tip")), "foundsSprouts[2] is attached to itself, in a circle"
    ),
    "a wing on its face": Case(
        back(lambda bud: bud.update(onRegion="life:Region_Face")), "has bud on Region_Face, where its core has no room for a part"
    ),
    "a part and no core": Case(lambda c: c.set("Species_Morrow", core=None), "has ear on Region_Crown, where its core has no room"),
    "a face twice": Case(
        lambda c: c.edit("samples/bodies.jsonld", '"region": "life:Region_Belly"', '"region": "life:Region_Face"'),
        "Core_Morrow has Region_Face twice",
    ),
    "founders with too many parts": Case(limit(mostParts=3), "Species_Morrow begins with 17 parts, but mostParts is 3"),
    "founders that carry too much": Case(limit(mostOccurrences=3), "has 4 occurrences in Block_Frame, but mostOccurrences is 3"),
    "founders that branch too far": Case(
        lambda c: (branch(c, "tip", "bud"), limit(deepestBranching=1)(c)), "has tip deeper than deepestBranching allows, which is 1"
    ),
    "one address for two things": Case(
        lambda c: (
            c.add("Block_Other", "BlockDefinition", keptFor="A test of addresses."),
            c.add(
                "Species_Burrower",
                "SpeciesDefinition",
                bodyLimits={"mostParts": 4, "deepestBranching": 2, "mostOccurrences": 4, "additionsPerPassing": 1},
                foundsWith=[
                    {
                        "block": "life:Block_Habits",
                        "foundsAlleles": [{"address": "nocturnal", "gene": "life:Gene_SweetTooth", "founderMean": 1, "founderSpread": 0}],
                    }
                ],
            ),
        ),
        "the same address holds Gene_SweetTooth. The same address means the same inherited thing",
    ),
    "a birth that remembers": Case(
        lambda c: c.set("Mutation_GeneShift", scaledBy=[{"quantity": "life:State_Stress"}]),
        "Mutation_GeneShift.scaledBy[0] must read a gene: nothing that happened to a parent changes what it passes on",
    ),
    "a retired address": Case(
        lambda c: c.append("retired.txt", "Block_Back/bud\n"), "Block_Back/bud was released and retired, so its name can't be used again"
    ),
    # How parts grow
    "directions decided at two moments": Case(
        lambda c: c.set("Direction_Cover", developsDuring="life:Window_PartGrowth"),
        "so they must all share one, and not Window_Budding and",
    ),
    "one way to go": Case(
        lambda c: _only_stretch(c),
        "Direction_Stretch is the only direction, so there is nothing to decide",
    ),
    "two ways to join": Case(
        lambda c: c.set("Channel_Width", primitive="Joining", joinsAt=0.5), "Channel_Joining and Channel_Width both say how parts join"
    ),
    "a channel no part has": Case(
        lambda c: c.add(
            "Channel_Shine",
            "GrowthChannelDefinition",
            primitive="Hue",
            developsDuring="life:Window_Lifelong",
            startingLevel=0,
            halfLifeHours=9,
        ),
        "Channel_Shine can never be in any part: no founder's sprout says anything about it",
    ),
    "a part of a mood": Case(
        lambda c: c.set("Influence_ColdAirOnWarmth", where=[LENGTH]), "says where, but State_Warmth isn't something each part has"
    ),
    "an apple that hatches": Case(
        lambda c: c.set("Influence_RoughPlayOnIntact", during="Both"), "Influence_RoughPlayOnIntact says during, but a Thing never hatches"
    ),
    # Readings
    "a reading of itself": Case(
        lambda c: c.set("Reading_GlideSurface", scaledBy=[{"quantity": "life:Reading_Lift"}]), "Reading_GlideSurface depends on itself"
    ),
    "a signal hidden in a reading": Case(
        lambda c: (
            add_reading(portion="life:Signal_Cover", over="life:State_Stress", whenNone=0)(c),
            c.set(
                "Action_Hop",
                emits=[{"signal": "life:Signal_AirTime", "level": 1, "to": "Doer", "scaledBy": [{"quantity": "life:Reading_New"}]}],
            ),
        ),
        "Action_Hop.emits[0].scaledBy[0] reads Signal_Cover, but Action_Hop can only read the signals of nothing",
    ),
    "a game nobody plays": Case(
        lambda c: c.set("Action_Hop", appeal=[{"weight": 1, "scaledBy": [{"howWellOr": 0.5}]}]),
        "Action_Hop.appeal[0].scaledBy[0] reads how well something was done, but only what an action emits can, and a contest",
    ),
    # Whom systems run for
    "a system that forgets eggs": Case(
        lambda c: c.set("System_Physiology", during=None), "System_Physiology must say in during whether it runs for eggs"
    ),
    "a room's system that hatches": Case(lambda c: c.set("System_Wearing", during="Both"), "System_Wearing must say in during"),
    "a sick egg": Case(
        lambda c: c.set("System_Sickening", during="Both"),
        "System_Sickening writes Ailments, so it can only run for the hatched: an egg has none (rule: Game 10)",
        "check_eggs_are_safe",
    ),
    "a dying egg": Case(lambda c: c.set("System_Dying", during="Egg"), "System_Dying writes Death, so it can only run for the hatched"),
    "a world that kills": Case(
        lambda c: c.set("System_Resolving", writes=["life:Death"]), "System_Resolving writes Death, so it must run for a Creature"
    ),
    "a system for somebody elsewhere": Case(
        lambda c: c.set("System_Deciding", runsFor=["life:Creature", "life:Outsider"]),
        "System_Deciding runs for Outsider, who lives elsewhere",
    ),
    "an egg of no age": Case(
        lambda c: c.set("LifeStage_FreshEgg", startsAtDay=0.1), "LifeStage_FreshEgg is the first stage from Beginning and doesn't"
    ),
    "an old egg": Case(
        lambda c: c.set("LifeStage_RipeEgg", endsAtDay=9), "LifeStage_RipeEgg is the last stage from Beginning, so it can't have endsAtDay"
    ),
}


def _only_stretch(c: Copy) -> None:
    def forget(blocks: dict[str, dict]) -> None:
        for block in ("Crown", "Back"):
            for sprout in blocks[block]["foundsSprouts"]:
                gone = ("life:Direction_Spread", "life:Direction_Cover")
                sprout["foundsLevels"] = [level for level in sprout["foundsLevels"] if level["quality"] not in gone]

    c.drop_lines()
    c.found(forget)
    c.set("Influence_AirTimeOnJoining", where=None)
    c.remove("Direction_Spread", "Direction_Cover", "Influence_AirTimeOnSpread", "Influence_ColdAirOnCover")


FACE, CROWN = "life:Region_Face", "life:Region_Crown"


def faceless(c: Copy) -> None:
    """Another kind of creature, of which nobody has thought yet how it shows anything: it has no face."""
    place = {"along": 0.5, "around": 0, "leaning": 0, "turned": 0}
    c.add("Core_Slug", "CoreDefinition", coreRegions=[{"region": "life:Region_Belly", **place, "takesParts": False}])
    c.add("Species_Slug", "SpeciesDefinition", core="life:Core_Slug")


LOOKS = {
    "a mood nobody can see": Case(
        lambda c: c.remove("Expression_Tired"),
        "State_Tiredness could be there and not show on Species_Morrow: give it an expression of the whole creature, or of a region",
        "check_everything_shows",
    ),
    "a fright only ears show": Case(
        lambda c: c.remove("Expression_Upset"), "State_Stress could be there and not show on Species_Morrow", "check_everything_shows"
    ),
    "a look that a part can cover": Case(
        lambda c: c.set("Expression_Tired", region=CROWN), "State_Tiredness could be there and not show on Species_Morrow"
    ),
    # A core has a shape, and its feet can be out of sight. A feeling may show there alone, and what kills may not.
    "a deadly wound that only the feet show": Case(
        lambda c: c.remove("Expression_Swaying"),
        "WarningSign_Limping could be there and not show on Species_Morrow: give it an expression of the whole creature",
        "check_everything_shows",
    ),
    "an illness nobody can see": Case(
        lambda c: c.remove("Expression_Shivering"), "WarningSign_Shivering could be there and not show on Species_Morrow"
    ),
    "a character that shows at one end only": Case(
        lambda c: c.remove("Expression_Careful"), "Trait_Curiosity at its low end could be there and not show on Species_Morrow"
    ),
    "a new kind of creature without a face": Case(faceless, "State_Tiredness could be there and not show on Species_Slug"),
    "a mood in an egg": Case(
        lambda c: c.set("State_Tiredness", during="Both"),
        "State_Tiredness could be there and not show on an egg of Species_Morrow: give it an expression of the whole creature",
    ),
    "a look that will come some day": Case(
        lambda c: c.set("Expression_Tired", keptFor="A face that can move."), "State_Tiredness could be there and not show"
    ),
    "showing what isn't visible": Case(
        lambda c: c.set("Expression_Tired", shows="life:State_Energy"),
        "Expression_Tired: An expression shows a visible state of a creature, a warning sign or a Character trait",
        "ShowsWhatCanBeSeenRule",
    ),
    "showing what a body has become": Case(
        lambda c: c.set("Expression_Tired", shows="life:Trait_BodySize"), "Expression_Tired: An expression shows a visible state"
    ),
    "showing how sweet an apple is": Case(
        lambda c: (
            c.set("State_Sweetness", visible=True, playerSees="Its skin shines in the light."),
            c.set("Expression_Tired", shows="life:State_Sweetness"),
        ),
        "Expression_Tired: An expression shows a visible state of a creature",
    ),
    "a mood that shows while it isn't there": Case(
        lambda c: c.set("Expression_Tired", inverted=True), "Expression_Tired: Only a Character trait shows at its low end too"
    ),
    "a gesture in two places": Case(
        lambda c: c.set("Expression_Tired", where=[{"growsFrom": CROWN}]), "Expression_Tired: An expression moves a region of the core or"
    ),
    "a gesture nobody could draw": Case(lambda c: c.set("Expression_Tired", gesture="Sparkle"), "must be one of Droop, Raise"),
    "a use that takes nothing": Case(
        lambda c: c.set("Allocation_Skin", uses=[{"channel": "life:Channel_Down", "takes": 0}]), "Allocation_Skin.uses[0].takes"
    ),
    "a trade-off that rules nothing out": Case(lambda c: c.set("Allocation_Skin", rulesOut=None), "Allocation_Skin.rulesOut"),
}

SCALED = {"quantity": "life:State_Energy", "of": "Doer"}
CONTRACTS = {
    "two systems writing what is permanent": Case(
        lambda c: c.set("System_Development", writes=["life:TraitLevels", "life:Body", "life:CommittedBody"], reads=["life:Clock"]),
        "CommittedBody is writeOnce",
    ),
    "a reason for nothing": Case(
        lambda c: c.edit("schema", "life:Genome a owl:Class ;", 'life:Genome a owl:Class ;\n    life:writersBecause "No reason." ;'),
        "Genome says writersBecause, but isn't",
    ),
    "state nobody writes": Case(lambda c: c.remove("System_Dying"), "no system writes Death for a Creature", "check_writers"),
    "things nobody wears out": Case(
        lambda c: (
            c.set("System_Wearing", runsFor="life:Place", writes="life:StateLevels", reads=["life:Clock"]),
            c.set("System_Receiving", writes=["life:Clock"]),
            c.set("System_Resolving", writes=["life:Whereabouts"], reads=["life:Clock"]),
            c.set("System_Surrounding", writes=["life:Exposures"], reads=["life:Clock"]),
        ),
        "no system writes StateLevels for a Thing",
    ),
    "a component that doesn't exist": Case(
        lambda c: c.set("System_Dying", reads="life:Creature"), "names Creature, which is not a component", "check_systems"
    ),
    "a system for a component": Case(lambda c: c.set("System_Dying", runsFor="life:Genome"), "runs for Genome, which is not an entity"),
    "writing what it reads": Case(lambda c: c.set("System_Dying", reads=["life:Clock", "life:Death"]), "lists Death as read and written"),
    "writing what isn't its own": Case(
        lambda c: c.set(
            "System_Learning", writes=["life:Impressions", "life:Traces", "life:Sightings", "life:Weariness", "life:Occurrences"]
        ),
        "System_Learning writes Occurrences, but runs for Creature",
    ),
    "reading what isn't its own": Case(
        lambda c: c.set("System_Committing", reads=["life:Gone"]), "System_Committing reads Gone, which is neither its own"
    ),
    "seeing the world": Case(lambda c: c.set("System_Learning", sees="life:Clock"), "System_Learning sees Clock, but that is the World's"),
    "a system that sees everything twice": Case(
        lambda c: c.set("System_Resolving", sees="life:Genome"), "System_Resolving runs for the World and reads everything"
    ),
    "a start nobody has left": Case(
        lambda c: c.set("System_Physiology", readsAtStart="life:StateLevels"), "no system before it in the step moves that"
    ),
    "a boundary in the middle of a step": Case(
        lambda c: c.set("System_Deciding", order=101), "System_Deciding runs at a Boundary, so its order"
    ),
    "two systems at once": Case(lambda c: c.set("System_Dying", order=30), "have the same order, 30"),
    "two systems in one file": Case(
        lambda c: c.set("System_Dying", sourcePath="Sources/LifeSimulation/Resolving.swift"),
        "have the same sourcePath, Sources/LifeSimulation/Resolving.swift",
    ),
    "a life that ends without asking whose it is": Case(
        lambda c: c.edit("data/life/systems.jsonld", '"life:Ailments", "life:Pethood",', '"life:Ailments",'),
        "System_Dying writes Death, but doesn't read Pethood, so it can't know who is one (rule: Game 5)",
        "check_only_pethood_protects",
    ),
    "sparing pets without knowing any": Case(
        lambda c: c.set("System_Resolving", sparesPets=True), "System_Resolving spares pets, but doesn't read Pethood"
    ),
    "bringing a component into the world": Case(
        lambda c: c.set("System_Resolving", bringsWhole="life:Genome"), "System_Resolving bringsWhole Genome, which is not an entity"
    ),
    "bringing somebody who isn't all there": Case(
        lambda c: c.set("System_Resolving", bringsWhole="life:Creature"),
        "System_Resolving bringsWhole a Creature, but doesn't write its Beginning, without which there can't be one",
    ),
    "bringing somebody while running for another": Case(
        lambda c: c.set("System_Learning", bringsWhole="life:Creature"),
        "System_Learning bringsWhole a Creature, so it must run for the World",
    ),
    "setting aside whoever has anything": Case(
        lambda c: c.edit("schema/life", "life:TraitLevels a owl:Class ;", "life:TraitLevels a owl:Class ;\n    life:setsAside true ;"),
        "component TraitLevels setsAside whoever has its value, so it needs one property, and that must be optional",
    ),
    "a creature with the state of a thing": Case(
        lambda c: c.set("Species_Morrow", startsWith=[{"state": "life:State_Rot", "level": 0}]),
        "Species_Morrow: A species can only start with states that describe a Creature",
    ),
    "a creature that starts hungry and full": Case(
        lambda c: c.set("Species_Morrow", startsWith=[{"state": "life:State_Energy", "level": level} for level in (0, 1)]),
        "Species_Morrow.startsWith gives State_Energy twice",
    ),
    "a role in a drive": Case(
        lambda c: c.set("Drive_Comfort", scaledBy=[SCALED]), "Drive_Comfort.scaledBy[0] speaks of a Doer, but a Drive has none"
    ),
    "a role where nobody was involved": Case(
        lambda c: c.set("Influence_EnergyOnBodySize", scaledBy=[SCALED]),
        "Influence_EnergyOnBodySize.scaledBy[0] speaks of a Doer, but only an influence whose cause is a signal",
    ),
    "a role the action doesn't have": Case(
        lambda c: c.set("Action_Hop", onlyWhen=[{**ENERGY, "of": "Other"}]),
        "Action_Hop.onlyWhen[0] speaks of a Other, but the action doesn't involve one",
    ),
    "a role hidden in a circumstance": Case(
        lambda c: c.set("Illness_Starvation", setsInWhen=[{"circumstance": "life:Circumstance_SuspectsFood"}]),
        "Circumstance_SuspectsFood.onlyWhen[0], used by Illness_Starvation speaks of a Thing",
    ),
    "a box with expectations": Case(
        lambda c: c.set("ThingKind_Ball", goneWhen=[ADULT]),
        "ThingKind_Ball.goneWhen[0] asks what only a creature has (duringStage)",
    ),
    "a happening that gives to its doer": Case(
        lambda c: c.set("Happening_Thunder", emits=[{"signal": "life:Signal_Thunderclap", "level": 1, "to": "Doer"}]),
        "Happening_Thunder.emits[0] is to Doer",
    ),
    "a signal to nobody": Case(
        lambda c: c.set("Action_Hop", emits=[{"signal": "life:Signal_Exertion", "level": 1, "to": "Other"}]),
        "Action_Hop.emits[0] needs a Other, but Action_Hop involves none",
    ),
    "hoping for something from nothing": Case(
        lambda c: c.set("Action_Hop", hopes=[{"seeks": "life:Dimension_Fun", "from": "Thing"}]),
        "Action_Hop.hopes[0] needs a Thing, but Action_Hop involves none",
    ),
    "moving nothing": Case(
        lambda c: c.set("Action_Hop", moves={"what": "ThingToDoer", "at": "Start"}),
        "Action_Hop.moves needs a Thing, but Action_Hop involves none",
    ),
    "a push from an apple to a creature": Case(
        lambda c: c.set("Influence_NauseaOnStress", cause="life:State_Rot"),
        "goes from a Thing's State_Rot to a Creature's State_Stress, but only emissions cross",
    ),
    "a factor below 0": Case(
        lambda c: c.set("Drive_Comfort", scaledBy=[{"quantity": "life:State_Stress", "curve": "Centered"}]),
        "has a Centered curve, but a factor can't go below 0",
    ),
    "a place that waits for itself": Case(
        lambda c: c.set(
            "PlaceKind_Room",
            emits=[{"signal": "life:Signal_ColdAir", "level": 1, "to": "Inside", "scaledBy": [{"quantity": "life:Signal_Cover"}]}],
        ),
        "PlaceKind_Room.emits[0].scaledBy[0] reads Signal_Cover, but PlaceKind_Room can only read the signals of cycles and happenings",
    ),
    "an action that waits for a signal": Case(
        lambda c: c.set(
            "Action_Hop",
            emits=[
                {"signal": "life:Signal_AirTime", "level": 1, "to": "Doer", "onlyWhen": [{"quantity": "life:Signal_Cover", "below": 0.5}]}
            ],
        ),
        "Action_Hop can only read the signals of nothing",
    ),
    "thunder that depends on one place": Case(
        lambda c: c.set("Happening_Thunder", onlyWhen=[{"quantity": "life:State_Openness", "atLeast": 0.5}]),
        "Happening_Thunder reaches the World",
    ),
    "a circumstance that depends on itself": Case(
        lambda c: c.set("Circumstance_SuspectsFood", onlyWhen=[{"noneOf": [{"circumstance": "life:Circumstance_SuspectsFood"}]}]),
        "behavior.jsonld: Circumstance_SuspectsFood depends on itself",
    ),
    "a state given twice": Case(
        lambda c: c.set(
            "ThingKind_Ball", startsWith=[{"state": "life:State_Intact", "level": 1}, {"state": "life:State_Intact", "level": 0.5}]
        ),
        "ThingKind_Ball.startsWith gives State_Intact twice",
    ),
    "a world with two sets of rules": Case(
        lambda c: c.edit(
            "samples/world.jsonld",
            '    {\n      "@id": "life:Temper_Morrow"',
            _second_world_rules() + '    {\n      "@id": "life:Temper_Morrow"',
        ),
        "exactly one WorldRulesDefinition, not 2",
    ),
    "a gap between life stages": Case(
        lambda c: c.set("LifeStage_Infant", endsAtDay=6), "LifeStage_Infant must end on the day LifeStage_Juvenile starts"
    ),
}


def _second_world_rules() -> str:
    document = json.loads((ROOT / "ontology/data/core/world.jsonld").read_text(encoding="utf-8"))
    rules = next(n for n in document["@graph"] if n["@type"] == "WorldRulesDefinition")
    return json.dumps({**rules, "@id": "life:WorldRules_Other"}) + ",\n"


BROKEN: dict[str, Case] = {
    **INPUT,
    **SCHEMA,
    **SHAPES,
    **COMPONENTS,
    **STORED,
    **SEPARATION,
    **RULES,
    **DATA,
    **BODIES,
    **LOOKS,
    **CONTRACTS,
}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def test_whatever_holds_a_rule_is_broken_by_a_test() -> None:
    """Rule Checks 3. Every test file with a BROKEN of its own counts."""
    names = [path.stem for path in Path(__file__).parent.glob("test_*.py")]
    cases = [case for name in names for case in getattr(importlib.import_module(name), "BROKEN", {}).values()]
    tested = {case.holds for case in cases}
    holding = {e.name for e in [*ENFORCERS, *load(ROOT).shape_enforcers()] if not e.awaited}
    assert holding - tested == set()
    assert tested - holding - {None} == set()


@pytest.mark.parametrize(
    ("file", "old", "new", "expected"),
    [
        ("samples/time.jsonld", '"@graph": [', '"@graph": [,', "time.jsonld: this isn't valid JSON"),
        ("samples/time.jsonld", '"../context.jsonld"', '{ "@vocab": "https://example.org/" }', "time.jsonld: must hold only"),
        ("schema", "life:Definition a owl:Class ;", "life:Definition a owl:Class", "core.ttl: this isn't valid Turtle"),
    ],
)
def test_a_file_that_cannot_be_read_is_named(life: Copy, file: str, old: str, new: str, expected: str) -> None:
    life.edit(file, old, new)
    with pytest.raises(OntologyError, match=expected):
        load(life.root)


def test_a_file_that_is_not_text_is_named(life: Copy) -> None:
    (life.root / "ontology/samples/time.jsonld").write_bytes(b"\xff\xfe{}")
    with pytest.raises(OntologyError, match="time.jsonld: this isn't valid JSON"):
        load(life.root)


def test_a_shape_looks_no_further_than_what_a_definition_names() -> None:
    """The build doesn't look again at a definition that says the same as before and names nothing that has changed. So no path in a shape
    may go through two definitions."""
    o, long = load(ROOT), []
    for start in set(o.shapes.objects(None, SH.path)):
        steps = [step for step in Collection(o.shapes, start) if isinstance(step, URIRef)] if isinstance(start, BNode) else []
        names = [step for step in steps[:-1] if LIFE.Definition in o.ancestors(o.schema.value(step, RDFS.range))]
        long += [steps] if len(names) > 1 else []
    assert long == []


def test_a_definition_is_looked_at_again_when_what_it_names_has_changed(life: Copy) -> None:
    assert life.problems() == []
    life.set("Window_Temperament", afterClosing="Irreversible", plasticityAfterClosing=None)
    assert any("Trait_Curiosity: A Character trait can't develop during an Irreversible window" in p for p in life.problems())


def test_a_definition_class_can_have_no_instances(life: Copy) -> None:
    life.append(
        "schema/core/core.ttl",
        'life:MoodDefinition a owl:Class ; rdfs:subClassOf life:Definition ; life:idPrefix "Mood" ;\n'
        '    life:forTheLiving "Nothing at all." ; rdfs:comment "Added by a test." .',
    )
    life.append(
        "shapes/core/core.ttl",
        "life:MoodShape a sh:NodeShape ; sh:targetClass life:MoodDefinition ; sh:closed true ;\n"
        "    sh:property life:SummaryField , life:KeptForField .",
    )
    assert life.problems() == []
    assert load(life.root).all("MoodDefinition") == []


# ---- How it shows ----


def test_nothing_in_the_simulation_can_read_how_it_shows() -> None:
    """No field of anything can name an expression, and no system or component has to do with one. So it can change nothing."""
    o = load(ROOT)
    looks = o.descendants(LIFE.ExpressionDefinition)
    named = [f"{c.name}.{f.name}" for c in o.classes.values() for f in c.fields.values() if o.descendants(LIFE[f.range]) & looks]
    assert named == []


def test_a_creature_with_a_core_nobody_has_seen_shows_it_all(life: Copy) -> None:
    """It takes no more than an expression of the whole creature, for whatever it lacks the region for."""
    faceless(life)
    whole = {"State_Tiredness": "Droop", "State_Nausea": "Fade", "State_Injury": "Tremble"}
    whole |= {"WarningSign_Sneezing": "Tremble", "WarningSign_Limping": "Droop"}
    for name, gesture in whole.items():
        life.add(f"Expression_{name.replace('_', '')}", "ExpressionDefinition", shows=f"life:{name}", gesture=gesture)
    for name, gesture, low in (("Bold2", "Raise", False), ("Careful2", "Curl", True)):
        life.add(f"Expression_{name}", "ExpressionDefinition", shows="life:Trait_Curiosity", gesture=gesture, inverted=low)
    assert life.problems() == []


# ---- What the loader gives ----


def test_a_kind_without_a_mind_or_moods_needs_no_face_for_them(life: Copy) -> None:
    """What a species never has it needn't show: a slug that is only ever warm or hungry."""
    faceless(life)
    assert life.problems() != []
    starts = [{"state": f"life:State_{name}", "level": 0.5} for name in ("Energy", "Warmth")]
    life.set("Species_Slug", startsWith=starts)
    assert life.problems() == []


def test_entries_are_read_without_rdf() -> None:
    o = load(ROOT)
    influence = o.entry("Influence_LovedCoverOnStress")
    factor = influence["scaledBy"][0]
    assert (influence["cause"], influence["responseCurve"]) == ("Signal_Cover", "Linear")
    assert isinstance(influence["strength"], float) and influence["strength"] < 0
    assert (factor.cls.name, factor["expects"], factor["about"], factor["curve"], factor["inverted"]) == (
        "ExpectationFactor",
        "Dimension_Comforting",
        "Thing",
        "Linear",
        False,
    )
    assert influence["onlyWhen"] == () and influence["reinforcesBecause"] is None
    assert factor.label == "Influence_LovedCoverOnStress.scaledBy[0]"
    with pytest.raises(KeyError):
        influence["strenght"]
    assert [s.name for s in o.systems() if not o.in_module(s.name)][:2] == ["System_Receiving", "System_Starting"]
    assert {e.cls.name for e in o.all("Changeable")} == {
        "StateDefinition",
        "TraitDefinition",
        "GrowthChannelDefinition",
        "DirectionDefinition",
    }


def test_parts_keep_their_order_past_ten(life: Copy) -> None:
    levels = [index / 100 for index in range(1, 13)]
    life.set("Circumstance_SuspectsFood", onlyWhen=[{"quantity": "life:State_Energy", "atLeast": level} for level in levels])
    o = load(life.root)
    tests = o.entry("Circumstance_SuspectsFood")["onlyWhen"]
    assert [test["atLeast"] for test in tests] == levels
    in_graph = sorted(o.data.objects(LIFE.Circumstance_SuspectsFood, LIFE.onlyWhen), key=str)
    assert [o.data.value(node, LIFE.atLeast) for node in in_graph] == [Literal(level) for level in levels]


def test_other_json_is_read_by_the_same_rules() -> None:
    """What stories need: components with tables, and records that are one of several kinds."""
    o = load(ROOT)
    reader = Reader(o, "story.jsonld")

    def read(component: str, text: str) -> Entry:
        return reader.read_object(o.classes[component], parse_json(text), LIFE.Story_Pet, component)

    assert read("StateLevels", '{ "stateLevels": { "life:State_Stress": 0.9 } }')["stateLevels"] == {"State_Stress": 0.9}
    where = read("Whereabouts", '{ "whereabouts": { "inPlace": "life:Room" } }')["whereabouts"]
    assert (where.cls.name, where["inPlace"], reader.problems) == ("InPlace", "Room", [])

    read("StateLevels", '{ "stateLevels": { "life:State_Stress": 2, "life:Gene_EarGrowth": 0.1 } }')
    read("Whereabouts", '{ "whereabouts": { "inPlace": "life:Room", "heldBy": "life:You" } }')
    assert reader.problems == [
        "story.jsonld: StateLevels.stateLevels.life:State_Stress is 2, but Level is never above 1",
        "story.jsonld: StateLevels.stateLevels.life:Gene_EarGrowth is not the name of a StateDefinition",
        "story.jsonld: Whereabouts.whereabouts must have exactly one of heldBy, inPlace, insideThing, but has heldBy and inPlace",
    ]


def test_records_are_held_to_their_shapes() -> None:
    o = load(ROOT)
    reader = Reader(o, "story.jsonld")
    cold = '{ "ailments": { "serial": 7, "illness": "life:Illness_Cold" } }'
    reader.read_object(o.classes["Ailments"], parse_json(cold), LIFE.Story_Pet, "Ailments")
    reader.read_object(o.classes["Hatching"], parse_json('{ "hatchedSecond": 0 }'), LIFE.Story_Pet, "Hatching")
    assert reader.problems == []
    problems = shape_problems(o, reader.graph + o.data)
    assert len(problems) == 1 and problems[0].startswith("Story_Pet.ailments[0].onsetSecond"), problems


def test_the_context_means_what_the_loader_reads() -> None:
    """The data files are JSON-LD for others too: the generated context gives them the triples the build checks."""

    def comparable(graph: Graph) -> set[tuple[object, ...]]:
        """What entries say themselves. Parts have no names of their own, so another reader names them differently."""
        return {
            (s, p, float(v) if isinstance(v, Literal) and name_of(v.datatype) in ("integer", "double") else v)
            for s, p, v in graph
            if isinstance(s, URIRef)
            and "/" not in name_of(s)
            and not isinstance(v, BNode)
            and "/" not in name_of(v).removeprefix("Sources/")
        }

    o = load(ROOT)
    graph = Graph()
    for path in data_files(ROOT / "ontology", samples=True):
        document = json.loads(path.read_text(encoding="utf-8"))
        graph.parse(data=json.dumps({"@context": data_context(o.schema), "@graph": document["@graph"]}), format="json-ld")
    assert comparable(graph) == comparable(o.data)
