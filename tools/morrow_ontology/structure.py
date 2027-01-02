"""Checks that the schema, the shapes, the data, the systems' contracts and the rules agree with one another.

Nothing here depends on how large a number is, only on what can be written and what fits together. What needs the whole graph of
causes and effects is in causality.py.
"""

from __future__ import annotations

import functools
import hashlib
import itertools
import re
from collections.abc import Hashable, Iterable, Iterator
from dataclasses import dataclass

from pyshacl import validate as shacl_validate
from rdflib import OWL, RDF, RDFS, SH, XSD, Graph, Literal, URIRef
from rdflib.collection import Collection
from rdflib.term import Node

from .model import BOUNDS, ENFORCERS, LIFE, ROOTS, Class, Component, Entry, Field, Ontology, enforces, label_of, name_of, once, with_rule

SCALAR_RANGES = {XSD.string, XSD.integer, XSD.double, XSD.boolean}
SECONDS_IN_A_DAY = 24 * 60 * 60


def at(o: Ontology, label: str) -> str:
    """Where to look: the file an entry is in, and the place inside it."""
    file = o.files.get(re.split(r"[.\[]", label)[0])
    return f"{file}: {label}" if file else label


def descends_from(o: Ontology, cls: Node | None, *roots: str) -> bool:
    return cls is not None and any(LIFE[root] in o.ancestors(cls) for root in roots)


# ---- Input ----


def check_input(o: Ontology) -> list[str]:
    """What the loader refused."""
    return o.load_problems


# ---- The schema ----


def vocabulary(o: Ontology) -> list[URIRef]:
    """Every class, property, annotation, unit and list of choices the schema declares."""
    return sorted({s for s in o.schema.subjects(RDF.type, None) if isinstance(s, URIRef) and str(s).startswith(str(LIFE))}, key=str)


def check_vocabulary(o: Ontology) -> list[str]:
    """Everything in the schema is explained and declared, and every property says what it is on and what it holds."""
    problems = [f"{name_of(term)} has no rdfs:comment" for term in vocabulary(o) if not o.comment(term)]
    twice = [term for term in vocabulary(o) if len(set(o.schema.objects(term, RDFS.comment))) > 1]
    problems += [f"{name_of(term)} is explained twice, so one name would mean two things" for term in twice]
    declared = set(vocabulary(o))
    for graph, folder in ((o.schema, "schema"), (o.shapes, "shapes"), (o.rule_facts, "rules.ttl")):
        used = {p for p in graph.predicates() if str(p).startswith(str(LIFE))}
        problems += [f"{name_of(p)} is used in {folder} but declared nowhere" for p in sorted(used - declared, key=str)]
    for prop in o.properties():
        name = name_of(prop)
        ranges = list(o.schema.objects(prop, RDFS.range))
        if not o.domain(prop):
            problems.append(f"property {name} has no rdfs:domain")
        problems += [f"property {name} is on {name_of(d)}, which is not a class" for d in o.domain(prop) if d not in declared]
        if len(ranges) != 1:
            problems.append(f"property {name} needs exactly one rdfs:range")
        elif ranges[0] not in SCALAR_RANGES | {OWL.Class} | declared:
            problems.append(f"property {name} has range {name_of(ranges[0])}, which the build doesn't know")
        elif (ranges[0] in SCALAR_RANGES or (ranges[0], RDF.type, RDFS.Datatype) in o.schema) != (
            (prop, RDF.type, OWL.DatatypeProperty) in o.schema
        ):
            problems.append(f"property {name} is the wrong kind: only text, numbers, flags and choices are DatatypeProperties")
    return problems


@enforces("Ontology 6", by="Schema")
def check_roots(o: Ontology) -> list[str]:
    """Kinds, individuals and what is saved about them never mix: no class descends from two roots the schema calls disjoint."""
    problems = []
    listed = [o.schema.value(node, OWL.members) for node in o.schema.subjects(RDF.type, OWL.AllDisjointClasses)]
    disjoint = [set(Collection(o.schema, members)) for members in listed if members is not None]
    wanted = {LIFE[root] for root in (*ROOTS, "Entity")}
    if not any(wanted <= group for group in disjoint):
        problems.append(f"the schema must say that {', '.join(sorted(name_of(root) for root in wanted))} are owl:AllDisjointClasses")
    known = wanted | {LIFE.Reference, LIFE.Unit, LIFE.Rule, LIFE.RuleGroup}
    for cls in sorted(o.schema.subjects(RDF.type, OWL.Class), key=str):
        if not isinstance(cls, URIRef):
            continue
        roots = sorted(name_of(root) for root in o.ancestors(cls) & wanted)
        if len(roots) > 1:
            problems.append(f"class {name_of(cls)} is both a {roots[0]} and a {roots[1]}")
        if not o.ancestors(cls) & known:
            problems.append(f"class {name_of(cls)} is no kind of {', '.join(sorted(name_of(root) for root in known))}")
    return problems


@enforces("Ontology 1", by="Schema")
def check_numbers(o: Ontology) -> list[str]:
    """Every number says what it measures, and none is written into the schema's own words."""
    problems = []
    for prop in o.properties():
        is_number = o.schema.value(prop, RDFS.range) in (XSD.integer, XSD.double)
        unit = o.schema.value(prop, LIFE.unit)
        if is_number and (unit is None or name_of(unit) not in o.units):
            problems.append(f"property {name_of(prop)} holds a number, so it needs a life:unit")
        elif not is_number and unit is not None:
            problems.append(f"property {name_of(prop)} holds no number, so it can't have a life:unit")
    for term in vocabulary(o):
        fixed = [n for n in re.findall(r"\d+(?:\.\d+)?", o.comment(term)) if n not in ("0", "1")]
        if fixed:
            problems.append(f"the comment of {name_of(term)} fixes the number {fixed[0]}, which belongs in ontology/data")
    return problems


@enforces("Ontology 2", by="Schema")
def check_meanings(o: Ontology) -> list[str]:
    """Every number says which way more of it pushes, so a new formula knows how to use it."""
    problems = []
    for prop in o.properties():
        is_number = o.schema.value(prop, RDFS.range) in (XSD.integer, XSD.double)
        if is_number and not o.schema.value(prop, LIFE.moreMeans):
            problems.append(f"property {name_of(prop)} holds a number, so it must say in life:moreMeans which way more of it pushes")
    return problems


@enforces("Ontology 3", by="Schema")
def check_choices(o: Ontology) -> list[str]:
    """Each list of choices is written once, in the schema, and something uses it."""
    problems = []
    for shape in o.shapes.subjects(SH["in"], None):
        path = o.shapes.value(shape, SH.path)
        where = f"the shape of {name_of(path)}" if isinstance(path, URIRef) else name_of(shape)
        problems.append(f"{where} writes its own choices with sh:in: declare the list in the schema, and name it with sh:datatype")
    used = {o.schema.value(prop, RDFS.range) for prop in o.properties()} | {LIFE.Enforcement, LIFE.Storage}
    for listed in sorted(o.schema.subjects(RDF.type, RDFS.Datatype), key=str):
        names = o.choices(listed)
        if not names or len(set(names)) != len(names):
            problems.append(f"{name_of(listed)} needs an owl:oneOf with at least one name, and none twice")
        if listed not in used:
            problems.append(f"no property has {name_of(listed)} as its range")
        for both in o.schema.objects(listed, LIFE.goBothWays):
            if str(both) not in names:
                problems.append(f"{name_of(listed)} says {both} goes both ways, but doesn't have it")
    return problems


@enforces("Ontology 4", by="Schema")
def check_saved(o: Ontology) -> list[str]:
    """What is saved is what happened. An expectation is made of evidence by a formula, so nothing can save one."""
    problems = []
    for cls in o.of_root("Component") + o.of_root("Record"):
        for f in cls.fields.values():
            if f.unit and f.unit.name == "Expectation":
                problems.append(f"{cls.name}.{f.name} saves an Expectation: save the evidence it is made of")
    return problems


@enforces("Ontology 5", by="Schema")
def check_nothing_is_foretold(o: Ontology) -> list[str]:
    """No definition has a field that could hold an individual, something learned, or what a creature expects from the start."""
    problems = []
    for cls in o.of_root("Definition") + o.of_root("Part"):
        for f in cls.fields.values():
            value_range = o.schema.value(f.uri, RDFS.range)
            kinds = o.descendants(value_range) if value_range is not None and value_range != OWL.Class else set()
            if any(descends_from(o, kind, "Entity", "Component", "Record") for kind in kinds):
                problems.append(f"{cls.name}.{f.name} could hold a {f.range}, but only a world has those, never a definition")
            if cls.root == "Definition" and f.unit and f.unit.name == "Expectation":
                problems.append(f"{cls.name}.{f.name} gives an Expectation from the start: expectations are learned")
    return problems


def check_fields_and_shapes(o: Ontology) -> list[str]:
    """Each class has one closed shape that lists exactly the fields the schema gives it, with the same ranges."""
    problems = []
    for cls in sorted((c for c in o.classes.values() if c.root != "Component"), key=lambda c: c.name):
        shapes = o.field_shapes(cls.uri)
        if not shapes:
            problems.append(f"{cls.name} has no shape")
            continue
        if len(shapes) > 1:
            problems.append(f"{cls.name} has its fields in {len(shapes)} shapes ({', '.join(sorted(map(name_of, shapes)))}), not in one")
        if any(o.shapes.value(shape, SH.closed) != Literal(True) for shape in shapes):
            problems.append(f"the shape of {cls.name} must be sh:closed, or a misspelled field would pass")
        in_shape = o.shape_fields(cls.uri)
        in_schema = {f.uri for f in cls.fields.values()}
        problems += [f"{cls.name}.{name_of(p)} is in the schema but not in its shape" for p in sorted(in_schema - set(in_shape), key=str)]
        problems += [f"{cls.name}.{name_of(p)} is in its shape but not in the schema" for p in sorted(set(in_shape) - in_schema, key=str)]
        for prop, prop_shape in in_shape.items():
            problems += [f"{cls.name}.{name_of(prop)} {problem}" for problem in shape_field_problems(o, prop, prop_shape)]
    for shape, cls in sorted(o.shapes.subject_objects(SH.targetClass), key=str):
        if name_of(cls) not in o.classes:
            problems.append(f"{name_of(shape)} is for {name_of(cls)}, which is abstract or doesn't exist")
    return problems


def shape_field_problems(o: Ontology, prop: URIRef, prop_shape: Node) -> Iterator[str]:
    limits = [*o.shapes.objects(prop_shape, SH.datatype), *o.shapes.objects(prop_shape, SH["class"])]
    if len(limits) != 1:
        yield "needs exactly one sh:datatype or sh:class in its shape, or anything would pass"
    elif limits[0] != o.schema.value(prop, RDFS.range):
        yield f"is a {name_of(limits[0])} in its shape but not in the schema"
    most = o.shapes.value(prop_shape, SH.maxCount)
    if most is not None and int(most) != 1:
        yield f"has sh:maxCount {most} in its shape: a field holds one value, or is a list with no limit"


def check_defaults(o: Ontology) -> list[str]:
    """A field with a default can be left out, and its default is a value it could have."""
    problems = []
    for cls in o.classes.values():
        for f in cls.fields.values():
            if f.default is None:
                continue
            fits = {"flag": type(f.default) is bool, "choice": f.default in f.choices, "number": type(f.default) in (int, float)}
            if not fits.get(f.kind, False):
                problems.append(f"{cls.name}.{f.name} can't default to {f.default}")
            if f.required:
                problems.append(f"{cls.name}.{f.name} is required, so its default would never be used")
    return problems


def check_recognition(o: Ontology) -> list[str]:
    """Wherever a field takes several parts or records, one required field that only one of them has tells them apart."""
    problems = []
    for name in sorted({f.range for c in o.classes.values() for f in c.fields.values() if f.kind == "nested"}):
        options = o.kinds_of(name)
        for cls in options if len(options) > 1 else ():
            key = cls.recognized_by
            if key is None or key not in cls.fields or not cls.fields[key].required:
                problems.append(f"{cls.name} is one of several kinds of {name}, so it needs recognizedBy, naming a field it requires")
            elif sharing := [other.name for other in options if other is not cls and key in other.fields]:
                problems.append(f"{cls.name} is recognizedBy {key}, but {sharing[0]} has that field too")
    return problems


# ---- Components ----


def check_components(o: Ontology) -> list[str]:
    """Every component has an owner and a clear way to hold what it holds, and what locks it matches it."""
    problems = []
    components = o.components()
    concrete = {c.name for c in o.of_root("Definition")}
    owners = {f.name: (c, f) for c in components for f in c.fields.values()}
    for c in components:
        if not c.fields:
            problems.append(f"component {c.name} has no properties")
        if not c.owned_by:
            problems.append(f"component {c.name} says no entity in ownedBy")
        problems += [f"component {c.name} is ownedBy {owner}, which is not an entity" for owner in c.owned_by if owner not in o.entities]
        if c.sets_aside and [f.optional for f in c.fields.values()] != [True]:
            problems.append(f"component {c.name} setsAside whoever has its value, so it needs one property, and that must be optional")
        for f in c.fields.values():
            problems += [f"{c.name}.{f.name} {problem}" for problem in component_field_problems(o, c, f, concrete)]
            if f.locked_by is None:
                continue
            owner, lock = owners.get(f.locked_by, (None, None))
            if owner is None or not owner.write_once:
                problems.append(f"{c.name}.{f.name} is lockedBy {f.locked_by}, which is not in a writeOnce component")
            elif c.write_once:
                problems.append(f"{c.name}.{f.name} can't be locked, because {c.name} is already writeOnce")
            elif owner.owned_by != c.owned_by or not locks(lock, f):
                problems.append(f"{c.name}.{f.name} and its lock {f.locked_by} must be tables of the same thing, or lists of it")
    return problems


def locks(lock: Field, f: Field) -> bool:
    """Whether a lock can say which of these values is settled: by the same keys, or by all that tells the records here apart."""
    if f.keyed_by is not None:
        return (lock.keyed_by, lock.range) == (f.keyed_by, f.range)
    return bool(f.identified_by) and lock.identified_by[: len(f.identified_by)] == f.identified_by


def component_field_problems(o: Ontology, c: Component, f: Field, concrete: set[str]) -> Iterator[str]:
    ways = [name for name in BOUNDS if o.schema.value(f.uri, LIFE[name]) is not None]
    if len(ways) > 1:
        yield f"is bounded by both {ways[0]} and {ways[1]}"
    if f.keyed_by is not None and f.keyed_by not in concrete:
        yield f"is keyedBy {f.keyed_by}, which is not a definition class with instances"
    if f.keyed_by is not None and (f.bound or f.kind == "nested"):
        yield "is a table, so it holds one plain value for each key"
    if f.identified_by and not f.bound and not f.optional:
        yield "is a list, so it must say how it is bounded"
    if f.kind == "nested" and not f.bound and not f.optional:
        yield "holds one record, which must be optional"
    if f.bound is None:
        return
    if c.write_once and f.bound.how != "keptForGood":
        yield "is a list in a writeOnce component, so it must be keptForGood"
    if f.kind != "nested":
        yield "is a list, so it must hold records"
        return
    records = o.kinds_of(f.range)
    if not f.identified_by:
        yield "is a list, so it must say in identifiedBy what tells its records apart"
    for name in (*f.identified_by, *f.bound.forgets_lowest):
        if not all(name in record.fields for record in records):
            yield f"names {name}, which is not a field of {f.range}"
    if (f.bound.how == "keepsAtMost") != bool(f.bound.forgets_lowest):
        yield "needs forgetsLowest together with keepsAtMost, and only then"
    if (kept := f.bound.never_forgets) is not None:
        about = {record.fields[name].range for record in records for name in f.identified_by if name in record.fields}
        if f.bound.how != "keepsAtMost" or not any(o.descendants(LIFE[kept]) & o.descendants(LIFE[name]) for name in about):
            yield f"neverForgets a {kept}, but it has no limit or nothing that tells its records apart can be one"
    if f.bound.how in ("keepsAtMost", "keepsHours") and f.bound.limit not in o.classes["WorldRulesDefinition"].fields:
        yield f"must give {f.bound.how} the name of a field of WorldRulesDefinition, because numbers live in data"


@enforces("Ontology 10", by="Schema")
def check_storage(o: Ontology) -> list[str]:
    """Whatever holds records says whether each of them is an entity of its own or kept whole with what holds it. One that is an entity of
    its own has an owner and something that tells it apart, and is never inside another record."""
    problems = []
    ways = o.choices(LIFE.Storage)
    in_components = {f.name for c in o.components() for f in c.fields.values()}
    for prop in sorted(o.schema.subjects(LIFE.storedAs), key=str):
        if name_of(prop) not in in_components:
            problems.append(f"{name_of(prop)} says storedAs, but no component has it: what is in a record is kept with that record")
    for c in o.components():
        for f in c.fields.values():
            problems += [f"{c.name}.{f.name} {problem}" for problem in storage_problems(c, f, ways)]
        for path, inner in held_in(o, c):
            if "." in path and inner.stored_as == "OwnEntity":
                problems.append(f"{c.name}.{path} is an OwnEntity, but it is inside a record, and that is kept in one piece")
    return problems


def storage_problems(c: Component, f: Field, ways: tuple[str, ...]) -> Iterator[str]:
    if f.kind != "nested":
        if f.stored_as:
            yield "says storedAs, but holds no records"
        return
    if f.stored_as not in ways:
        yield f"holds records, so it must say in storedAs whether each is one of {', '.join(ways)}"
        return
    if f.stored_as == "OwnEntity" and not f.identified_by:
        yield "is an OwnEntity, so it must say in identifiedBy what tells it apart"
    if f.stored_as == "OwnEntity" and not c.owned_by:
        yield "is an OwnEntity, so its component must say in ownedBy whose it is"
    unusual = (f.stored_as == "Whole") == (f.bound is not None)
    if unusual and not f.stored_because:
        yield f"must say in storedBecause why {'a list is kept Whole' if f.bound else 'a single record is an OwnEntity'}"
    if f.stored_because and not unusual:
        yield "says storedBecause, but nobody would expect it to be stored in another way"


# ---- What is held by there being no way to write it ----

# What a creature is made of and grows by, with everything of its kind. Something unknown could be any of it.
MAKINGS = ("Heritable", "BlockDefinition", "RegionDefinition", "MutationDefinition", "LineDefinition", "Unknown")

# What a pet has inherited, become and been part of. None of it is ever set twice.
FOR_GOOD = ("Identity", "Lineage", "Pethood", "Genome", "Scaffolds", "CommittedTraits", "CommittedBody", "Portraits")
FOR_GOOD += ("Pairings", "Settled", "Deliveries")


def held_in(o: Ontology, cls: Class, seen: frozenset[str] = frozenset()) -> Iterator[tuple[str, Field]]:
    """Every field of a class and of whatever can be written inside it, with the way there."""
    for f in cls.fields.values():
        yield f.name, f
        for inner in o.kinds_of(f.range) if f.kind == "nested" else ():
            if inner.name not in seen:
                yield from ((f"{f.name}.{path}", deep) for path, deep in held_in(o, inner, seen | {inner.name}))


@enforces("Game 13", by="Schema")
def check_player_never_designs(o: Ontology) -> list[str]:
    """No input a player can give has a field that could name a line, a gene, a sprout, a channel, a direction, a part of a body or a
    level of one. An egg in the grass is asked for by its species alone, not even by where it is to lie, and a child comes from what two
    homes agreed on."""
    makings = {cls for name in MAKINGS for cls in o.descendants(LIFE[name])}
    told = {cls.name for name in ("Request", "Message") for cls in o.kinds_of(name)}
    unclear = [payload.name for payload in o.kinds_of("Payload") if payload.name not in told]
    problems = [f"{name} is neither a Request nor a Message, so nothing says whether a player can give it" for name in unclear]
    return (
        problems
        + [
            f"{request.name}.{path} could hold a {f.range}, but a player shapes a pet and never designs one"
            for request in o.kinds_of("Request")
            for path, f in held_in(o, request)
            if o.descendants(LIFE[f.range]) & makings
        ]
        + [
            f"{request.name}.{path} could say where an egg is found, but that is left to chance"
            for request in o.kinds_of("Request")
            if request.name == "Found"
            for path, f in held_in(o, request)
            if f.kind == "reference" and f.range != "SpeciesDefinition"
        ]
    )


def check_what_worlds_tell_each_other(o: Ontology) -> list[str]:
    """Whatever two phones agree on or tell each other names nobody and nothing by an id, because that means something only in its own save.
    What a message says beside that is what this phone adds for its own world."""
    problems = []
    for message in o.kinds_of("Message"):
        for path, f in held_in(o, message):
            value_range = o.schema.value(f.uri, RDFS.range)
            kinds = o.descendants(value_range) if value_range is not None and f.kind == "reference" else set()
            if "." in path and any(descends_from(o, kind, "Entity") for kind in kinds):
                problems.append(f"{message.name}.{path} names a {f.range} by its id, but the other world has none: use its key or its side")
    return problems


@enforces("Living pets 4", by="Schema")
def check_nothing_is_rewritten(o: Ontology) -> list[str]:
    """What a pet inherited, has become and was part of can be set once and never changed. What another version of the game wrote is kept
    whole: of everybody and everything there is a component for it, and what travels between worlds carries it along."""
    problems = []
    for name in FOR_GOOD:
        if not isinstance(c := o.classes.get(name), Component) or not c.write_once:
            problems.append(f"{name} must be a writeOnce component, because it says what a pet carries or has become")
    for name in ("GeneSet", "Block", "Appearance"):
        if name not in o.classes or "unknowns" not in o.classes[name].fields:
            problems.append(f"{name} must have unknowns, or what this version doesn't know would be lost")
    owners = c.owned_by if isinstance(c := o.classes.get("Unfamiliar"), Component) else ()
    missing = [name for name in o.entities if name not in owners]
    return problems + [f"Unfamiliar must be ownedBy {name}, or what this version doesn't know of one would be lost" for name in missing]


@enforces("Game 5", by="Schema")
def check_only_age_ends_a_full_life(o: Ontology) -> list[str]:
    """Old age has no field that could make a life shorter, and none that could ask for anything but an age to bring its end near. All it
    can say of somebody's care is that this gives them more days, and how gently the end comes."""
    problems, tests = [], o.descendants(LIFE.Test)
    if "OldAgeDefinition" not in o.classes:
        return problems
    for path, f in held_in(o, o.classes["OldAgeDefinition"]):
        if path.split(".")[0] == "onlyWhen" or "scaledBy" in path.split("."):
            continue  # what a life waits for as it ends, and how much of the days that are given count
        if f.unit and (f.unit.lowest is None or f.unit.lowest < 0):
            problems.append(f"OldAgeDefinition.{path} can be below 0, so something could make a life shorter")
        if f.kind == "nested" and o.descendants(LIFE[f.range]) & tests:
            problems.append(f"OldAgeDefinition.{path} holds a {f.range}, so something besides age could bring the end of a life near")
    return problems


def old_age_of(o: Ontology, species: str | None) -> Entry | None:
    """How lives of a species end that nothing else ends, or None when nobody of it dies of age."""
    ages = o.all("OldAgeDefinition") if "OldAgeDefinition" in o.classes else []
    return next((age for age in ages if species in age["comesTo"] and not age["keptFor"]), None)


def check_one_old_age(o: Ontology) -> list[str]:
    """No species has two ways to grow old, and no illness shows as old age does: whoever sees that must know that nothing is wrong."""
    ages = [(name, age.name) for age in o.all("OldAgeDefinition") if not age["keptFor"] for name in age["comesTo"]]
    twice = sorted({name for name, _ in ages if [one for one, _ in ages].count(name) > 1})
    problems = [f"{at(o, name)} grows old in two ways: {' and '.join(age for one, age in ages if one == name)}" for name in twice]
    ills = [(sign, illness.name) for illness in o.all("IllnessDefinition") for sign in illness["warningSign"]]
    for age in o.all("OldAgeDefinition"):
        both = [(sign, illness) for sign, illness in ills if sign in age["warningSign"]]
        problems += [f"{at(o, age.name)} shows by {sign}, and so does {illness}: nobody could tell which it is" for sign, illness in both]
    return problems


def print_of(core: Entry) -> str:
    """What the regions of a core are, in short. The same print is the same shape."""
    return hashlib.sha256(repr(sorted(map(plain, core["coreRegions"]), key=repr)).encode()).hexdigest()[:16]


@enforces("Living pets 4")
def check_released_cores(o: Ontology) -> list[str]:
    """A core that was released never changes or goes, because the bodies and portraits of living pets are drawn on it."""
    problems = []
    for name, was in sorted(o.released.items()):
        if name not in o.entries:
            problems.append(f"{name} was released, so it must stay: bodies and portraits are drawn on it")
        elif (now := print_of(o.entry(name))) != was:
            problems.append(f"{at(o, name)} was released with other regions ({was}, now {now}): another shape is another core")
    return problems


# ---- Rules ----


def lifted_rules(o: Ontology) -> list[str]:
    """The rules that were taken out, for the build to report, with what no longer holds them."""
    held: dict[str, list[str]] = {}
    for e in [*ENFORCERS, *o.shape_enforcers()]:
        if o.is_lifted(e.rule):
            held.setdefault(e.rule, []).append(e.name)
    return [f"rule {rule} isn't in rules.ttl, so these let everything pass: {', '.join(names)}" for rule, names in held.items()]


def check_rules(o: Ontology) -> list[str]:
    """Every rule is held by what it says holds it, and nothing claims to hold a rule there isn't."""
    problems = []
    levels = o.choices(LIFE.Enforcement)
    enforcers = [*ENFORCERS, *o.shape_enforcers()]
    for rule in o.rules.values():
        if not rule.group or not rule.number or not rule.statement:
            problems.append(f"rule {name_of(rule.uri)} needs a group, a number and a statement")
        for level in sorted(map(str, o.rule_facts.objects(rule.uri, LIFE.enforcedBy))):
            if level not in levels:
                problems.append(f"rule {rule.label} is enforcedBy {level}, which is not one of {', '.join(levels)}")
        if not rule.enforced_by:
            problems.append(f"rule {rule.label} must say in enforcedBy what holds it, even if that is only Review")
        for level in rule.enforced_by:
            if level in ("Schema", "Shape", "Check") and not any((e.rule, e.by) == (rule.label, level) for e in enforcers):
                problems.append(f"rule {rule.label} says a {level} holds it, but none names it")
    if len(o.rules) != len(set(o.rule_facts.subjects(RDF.type, LIFE.Rule))):
        problems.append("two rules have the same group and number")
    for e in enforcers:
        rule = o.rules.get(e.rule)
        name = e.name or "something still to be written"
        if rule is None:
            if not o.is_lifted(e.rule):
                problems.append(f"{name} enforces {e.rule}, which is not a rule")
        elif e.by not in rule.enforced_by:
            problems.append(f"{name} holds rule {e.rule} as a {e.by}, but the rule doesn't say so in enforcedBy")
    return sorted(set(problems))


def open_rules(o: Ontology) -> list[str]:
    """What the rules still wait for, for the build to report."""
    return [f"rule {e.rule} has no {e.by.lower()} yet" for e in ENFORCERS if e.awaited]


# ---- Names ----


def check_names(o: Ontology) -> list[str]:
    """Every entry is named for its class, and no two differ only in case."""
    problems = []
    prefixes = {c.name: c.prefix for c in [*o.of_root("Definition"), *o.of_root("System")]}
    problems += [f"class {name} has instances, so it needs an idPrefix" for name, prefix in prefixes.items() if prefix is None]
    if len(set(prefixes.values())) != len(prefixes):
        problems.append("two classes share an idPrefix")
    seen: dict[str, str] = {}
    for name, entry in sorted(o.entries.items()):
        if not re.fullmatch(rf"{prefixes[entry.cls.name]}_[A-Z][A-Za-z0-9]*", name):
            problems.append(f"{at(o, name)} must be named life:{prefixes[entry.cls.name]}_<PascalCase>")
        if name.lower() in seen:
            problems.append(f"{at(o, name)} and {seen[name.lower()]} differ only in case")
        seen[name.lower()] = name
    return problems


@functools.lru_cache(maxsize=8)
def names_in(graph: Graph) -> frozenset[str]:
    """Everything of the game's own that the schema or the shapes name. Nothing changes either once it is read."""
    nodes = (node for triple in graph for node in triple if isinstance(node, URIRef))
    return frozenset(name_of(node) for node in nodes if str(node).startswith(str(LIFE)))


@enforces("Ontology 9")
def check_samples_stay_apart(o: Ontology) -> list[str]:
    """Nothing outside ontology/samples names anything in it, so every sample can be thrown away."""
    samples = {name for name in o.entries if o.is_sample(name)}
    problems = []
    for entry in (e for name, e in sorted(o.entries.items()) if name not in samples):
        for part in entry.walk():
            named = {name for f in part.cls.fields.values() if f.kind == "reference" for name in parts_in(part, f.name)}
            problems += [f"{at(o, part.label)} names {name}, which is only a sample" for name in sorted(named & samples)]
    for graph, folder in ((o.schema, "schema"), (o.shapes, "shapes")):
        problems += [f"{name} is only a sample, but {folder} names it" for name in sorted(names_in(graph) & samples)]
    return problems


@enforces("Living pets 2")
def check_retired(o: Ontology) -> list[str]:
    """A name that a living pet's save may still hold is never given to something new."""
    names = {name: at(o, name) for name in o.entries}
    for sort in o.all("SpeciesDefinition") + o.all("LineDefinition"):
        for block in sort["foundsWith"]:
            for occurrence in block["foundsAlleles"] + block["foundsSprouts"]:
                name = f"{block['block']}/{occurrence['address']}"
                names[name] = f"{at(o, occurrence.label)}: {name}"
    return [f"{names[name]} was released and retired, so its name can't be used again" for name in o.retired if name in names]


# ---- Shapes ----

# What the shapes had nothing against: the last schema, so that it isn't checked again for every change of data, and every definition and
# part, by what it says and what those it names say. A shape looks no further than that. What they refuse nothing of is so whatever rules
# are lifted. Otherwise the rules that held belong to it.
type Holding = frozenset[str] | None
SOUND: set[tuple[Graph, Graph, Holding]] = set()
SOUND_ENTRIES: set[tuple[Hashable, ...]] = set()
# How many nodes pyshacl is shown at once. It looks for each of them in a list of all.
AT_ONCE = 60


@functools.lru_cache(maxsize=8)
def class_tree(schema: Graph) -> Graph:
    """Which class is a kind of which, and nothing else of the schema: that is all the shapes of data ask of it."""
    tree = Graph()
    tree += ((cls, RDF.type, OWL.Class) for cls in schema.subjects(RDF.type, OWL.Class) if isinstance(cls, URIRef))
    tree += ((cls, RDFS.subClassOf, above) for cls, above in schema.subject_objects(RDFS.subClassOf))
    return tree


def shape_problems(o: Ontology, data: Graph, beside: Graph | None = None, focus: list[URIRef] | None = None) -> list[str]:
    """What the shapes refuse in a graph, each with the rule its shape holds. What is `beside` it can be named, but isn't checked again.
    With a `focus` only these nodes are looked at.

    Without RDFS inference, on purpose: a range would type whatever a property points at, and then every sh:class would be true of
    anything.
    """
    return told(o, refusals(o, data, beside, focus))


def refusals(o: Ontology, data: Graph, beside: Graph | None = None, focus: list[URIRef] | None = None) -> Graph:
    """Everything the shapes refuse, whatever rules are lifted."""
    if beside is not None:
        focus = sorted({node for node in data.subjects() if isinstance(node, URIRef)})
    whole = data if beside is None else data + beside
    classes = o.schema if data is o.schema else class_tree(o.schema)
    _, results, _ = shacl_validate(whole, shacl_graph=o.shapes, ont_graph=classes, inference="none", advanced=True, focus_nodes=focus)
    return results


def told(o: Ontology, results: Graph) -> list[str]:
    """What was refused, but for what only a rule that is lifted refuses."""
    problems = set()
    for result in results.subjects(RDF.type, SH.ValidationResult):
        rule = o.shapes.value(results.value(result, SH.sourceShape), LIFE.enforces)
        if rule is not None and o.is_lifted(o.rule_label(rule)):
            continue
        about = label_of(results.value(result, SH.focusNode))
        path, value = results.value(result, SH.resultPath), results.value(result, SH.value)
        where = f"{about}.{name_of(path)}" if isinstance(path, URIRef) else about
        got = f" (got {label_of(value)})" if value is not None and label_of(value) != about else ""
        problem = f"{at(o, where)}: {results.value(result, SH.resultMessage)}{got}"
        problems.add(with_rule(problem, o.rule_label(rule)) if rule is not None else problem)
    return sorted(problems)


def check_schema_shapes(o: Ontology) -> list[str]:
    """The schema is checked by itself: beside the data, pyshacl takes only the classes from it and none of its annotations."""
    if SOUND.isdisjoint({(o.schema, o.shapes, None), (o.schema, o.shapes, o.holding())}):
        results = refusals(o, o.schema)
        if problems := told(o, results):
            return problems
        SOUND.clear()
        SOUND.add((o.schema, o.shapes, o.holding() if refuses(results) else None))
    return []


def refuses(results: Graph) -> bool:
    return (None, RDF.type, SH.ValidationResult) in results


# What leads from a shape to those within it.
WITHIN = (SH.property, SH.node, SH["not"], SH["or"], SH["and"], SH.xone, SH.qualifiedValueShape, RDF.first, RDF.rest)


@functools.lru_cache(maxsize=8)
def steps_of_shapes(shapes: Graph) -> dict[Node, int]:
    """By class: how many steps its shapes look from whatever is of it, by one path within another."""

    def steps(shape: Node, seen: frozenset[Node] = frozenset()) -> int:
        path = shapes.value(shape, SH.path)
        own = 0 if path is None else 1 if isinstance(path, URIRef) else max(1, sum(1 for _ in shapes.items(path)))
        inner = (one for way in WITHIN for one in shapes.objects(shape, way) if one not in seen)
        return own + max((steps(one, seen | {shape}) for one in inner), default=0)

    found: dict[Node, int] = {}
    for shape, cls in shapes.subject_objects(SH.targetClass):
        found[cls] = max(found.get(cls, 0), steps(shape))
    return found


def check_shapes(o: Ontology) -> list[str]:
    """Every definition and every part that hasn't passed before, or that names a definition that has changed. Most parts name
    little, so a change to a species doesn't have all its lines looked at again down to the last level."""
    under = o.schema, o.shapes
    keys: dict[Node, tuple[Hashable, ...]] = {}

    def look(entry: Entry, name: str | None) -> set[str]:
        """Gives an entry or a part its key, and everything in it its own. Says whom all of that names."""
        named = {one for f in entry.cls.fields.values() if f.kind == "reference" for one in parts_in(entry, f.name)}
        for value in entry.values.values():
            for inner in value if isinstance(value, tuple) else (value,):
                if isinstance(inner, Entry):
                    named |= look(inner, None)
        keys[entry.uri] = (*under, name, entry.print, *((one, o.entries[one].print if one in o.entries else None) for one in sorted(named)))
        return named

    for name, entry in o.entries.items():
        look(entry, name)
    holding = o.holding()
    new = {node for node, key in keys.items() if key not in SOUND_ENTRIES and (*key, holding) not in SOUND_ENTRIES}
    new |= {node for node in o.said if node not in keys}
    if not new:
        return []
    steps = steps_of_shapes(o.shapes)

    @functools.cache
    def reached_from(node: Node) -> set[Node]:
        """A node and all that its shapes get to. A shape within a shape looks at what a node has or names, and pyshacl lets whatever it
        isn't told to look at pass there without a word. So that is looked at with it, also what has passed by itself or somewhere else."""
        near = found = {node}
        classes = (cls for _, about, cls in o.said.get(node, ()) if about == RDF.type)
        for _ in range(max((steps.get(above, 0) for cls in classes for above in o.ancestors(cls)), default=0)):
            near = {inner for one in near for _, _, inner in o.said.get(one, ()) if isinstance(inner, URIRef)}
            found = found | near
        return found

    # If nothing is wrong with one of each, nothing is. If anything is, everything is looked at together, to tell of all there is.
    one_of_each = list({keys.get(node, (node,)): node for node in sorted(new, reverse=True)}.values())
    groups = [one_of_each[i : i + AT_ONCE] for i in range(0, len(one_of_each), AT_ONCE)]

    def refused(some: Iterable[Node]) -> Graph:
        nodes = set().union(*map(reached_from, some))
        return refusals(o, only(o, set().union(*map(reached_from, nodes))), focus=sorted(nodes))

    if any(refuses(refused(group)) for group in groups):
        if problems := told(o, refused(new)):
            return problems
        SOUND_ENTRIES.update((*keys[node], holding) for node in new if node in keys)
    else:
        SOUND_ENTRIES.update(keys[node] for node in new if node in keys)
    return []


def plain(value: object) -> Hashable:
    """What an entry says, as something that can be written down and compared."""
    if isinstance(value, Entry):
        return value.cls.name, tuple(sorted((name, plain(inner)) for name, inner in value.values.items()))
    return tuple(map(plain, value)) if isinstance(value, tuple) else (type(value).__name__, value)


def only(o: Ontology, nodes: set[Node]) -> Graph:
    """What the data says about these nodes, and of what class each is that they name: all that a shape of theirs can ask."""
    shown = Graph(bind_namespaces="none")
    for node in nodes:
        for triple in o.said.get(node, ()):
            shown.add(triple)
            if triple[2] not in nodes:
                for about in o.said.get(triple[2], ()):
                    if about[1] == RDF.type:
                        shown.add(about)
    return shown


# ---- Contracts ----


@enforces("Ontology 10")
def check_systems(o: Ontology) -> list[str]:
    """Each system says what it touches, in a way its place in the order and what it runs for allow."""
    problems = []
    components = {c.name: c for c in o.components()}
    seen: dict[tuple[str, object], str] = {}
    moved: set[str] = set()
    for s in o.systems():
        where = at(o, s.name)
        for key in ("order", "sourcePath"):
            if (key, s[key]) in seen:
                problems.append(f"{where} and {seen[key, s[key]]} have the same {key}, {s[key]}")
            seen[key, s[key]] = s.name
        named = {key: s[key] for key in ("reads", "writes", "readsAtStart", "sees")}
        unknown = {name for names in named.values() for name in names if name not in components}
        problems += [f"{where} names {name}, which is not a component" for name in sorted(unknown)]
        problems += [f"{where} runs for {name}, which is not an entity" for name in s["runsFor"] if name not in o.entities]
        for name in sorted(set(s["reads"]) & set(s["writes"])):
            problems.append(f"{where} lists {name} as read and written; writing it includes reading it")
        problems += [f"{where} {problem}" for problem in reach_problems(s, components)]
        problems += [f"{where} {problem}" for problem in bringing_problems(o, s)]
        for name in s["readsAtStart"]:
            if s["phase"] != "Step" or name not in moved:
                problems.append(f"{where} readsAtStart {name}, but no system before it in the step moves that")
        if s["phase"] == "Step":
            moved |= set(s["writes"])
        elif moved:
            problems.append(f"{where} runs at a Boundary, so its order must be before every system of the Step")
    problems += [f"{at(o, s.name)} {problem}" for s in o.systems() for problem in phase_problems(o, s)]
    return problems


def bringing_problems(o: Ontology, s: Entry) -> Iterator[str]:
    """What a system leaves out of those it brings into the world whole: all that one of them can't be there without."""
    for name in s["bringsWhole"]:
        if name not in o.entities:
            yield f"bringsWhole {name}, which is not an entity"
        if "World" not in s["runsFor"]:
            yield f"bringsWhole a {name}, so it must run for the World: any other system writes only what it is running for"
        for c in (c for c in o.components() if name in c.owned_by and c.name not in s["writes"]):
            if any(is_needed(f) for f in c.fields.values()):
                yield f"bringsWhole a {name}, but doesn't write its {c.name}, without which there can't be one"


def is_needed(f: Field) -> bool:
    """Whether whoever has a component can't be without this value of it. Everybody and everything but what is Gone is somewhere."""
    return f.name == "whereabouts" or not (f.optional or f.bound or f.keyed_by or f.default is not None)


# What a pet's egg never has. Whether it could is the game's choice, and nothing in the vocabulary.
ONLY_HATCHED = ("Ailments", "LastDays", "Death")


@enforces("Game 10")
def check_eggs_are_safe(o: Ontology) -> list[str]:
    """No system that could make a creature ill or end its life is ever handed an egg, unless it spares every pet."""
    problems = []
    for s in (s for s in o.systems() if not s["sparesPets"]):
        if "Creature" in s["runsFor"] and s["during"] != "Hatched":
            wrong = [name for name in ONLY_HATCHED if name in s["writes"]]
            problems += [f"{at(o, s.name)} writes {name}, so it can only run for the hatched: an egg has none" for name in wrong]
        if "World" in s["runsFor"] and "Death" in s["writes"]:
            problems.append(f"{at(o, s.name)} writes Death, so it must run for a Creature that has hatched, and never be handed an egg")
    return problems


def check_illnesses_reach_whom_they_are_for(o: Ontology) -> list[str]:
    """Whoever can have an illness is handed to the systems that begin and end one, and to what ends a life if it can kill. Otherwise it
    would be written down and never come about."""
    phases = {"Egg": {"Egg"}, "Hatched": {"Hatched"}, "Both": {"Egg", "Hatched"}}
    problems = []
    for illness in (i for i in o.all("IllnessDefinition") if not i["keptFor"]):
        for component in ("Ailments", "Death") if illness["fatalAfterHours"] is not None else ("Ailments",):
            for s in (s for s in o.systems() if component in s["writes"] and "Creature" in s["runsFor"]):
                if phases[illness["during"]] - phases[s["during"]]:
                    problems.append(
                        f"{at(o, illness.name)} is for {illness['during']}, but {s.name} writes {component} and only runs for {s['during']}"
                    )
    return problems


# What says that a creature is being saved, or that what saved it is still at work.
SAVING = ("Ailments", "CurrentActivity", "Emergencies", "AfterEffects")


@enforces("Game 12")
def check_help_counts_until_it_has_worked(o: Ontology) -> list[str]:
    """Whatever can end a pet's life knows of every help that is under way, and of what a help that is over still does. So no pet dies of
    what it was just treated for."""
    problems = []
    for s in (s for s in o.systems() if "Death" in s["writes"] and not s["sparesPets"]):
        known = {name for key in ("reads", "writes", "sees") for name in s[key]}
        missing = [name for name in SAVING if name in o.classes and name not in known]
        problems += [
            f"{at(o, s.name)} writes Death, but doesn't know of {name}, so somebody could die while being saved" for name in missing
        ]
    return problems


@enforces("Game 5")
def check_only_pethood_protects(o: Ontology) -> list[str]:
    """Whatever can take a creature's life knows whether that is a pet. It goes by the ailments its player was warned of, or it spares every
    pet. So a pet is protected by being one, and nobody is by being followed."""
    problems = []
    for s in o.systems():
        known = {*s["reads"], *s["writes"]}
        if ("Death" in s["writes"] or s["sparesPets"]) and "Pethood" in o.classes and "Pethood" not in known:
            what = "spares pets" if s["sparesPets"] else "writes Death"
            problems.append(f"{at(o, s.name)} {what}, but doesn't read Pethood, so it can't know who is one")
        if "Death" in s["writes"] and "Ailments" not in known and not s["sparesPets"]:
            problems.append(f"{at(o, s.name)} writes Death without knowing of any Ailments, so it must say that it sparesPets")
        if "Death" in s["writes"] and "LastDays" in o.classes and "LastDays" not in known and not s["sparesPets"]:
            problems.append(
                f"{at(o, s.name)} writes Death, but doesn't know of LastDays, so a pet could die of age before its player saw that"
            )
    return problems


def check_head_counts_are_whole(o: Ontology) -> list[str]:
    """Whatever can count who is in a home counts those too whom no creature stands for. So a limit holds however closely they are followed,
    and nobody has to know which module they come from."""
    problems = []
    for s in o.systems():
        known = {name for key in ("reads", "writes", "readsAtStart", "sees") for name in s[key]}
        if "Reservations" in known and "Crowd" in o.classes and "Crowd" not in known:
            problems.append(f"{at(o, s.name)} can count who is in a home, but doesn't know of its Crowd, so a whole herd wouldn't count")
    return problems


def phase_problems(o: Ontology, s: Entry) -> Iterator[str]:
    """What a system leaves open or gets wrong about whom it runs for."""
    for name in s["runsFor"]:
        if name in o.entities and o.entities[name].elsewhere:
            yield f"runs for {name}, who lives elsewhere: another world does that"
    if ("Creature" in s["runsFor"]) != ("during" in s.values):
        yield "must say in during whether it runs for eggs, the hatched or both, if it runs for a Creature and only then"


def check_outsiders(o: Ontology) -> list[str]:
    """Who lives elsewhere can be known, remembered and descended from, and nothing here can act on them."""
    problems = []
    for entity in (e for e in o.entities.values() if e.elsewhere):
        ancestors = {name_of(cls) for cls in o.ancestors(LIFE[entity.name])}
        wrong = [cls for cls in ("Agent", "Receiver", "Source") if cls in ancestors]
        problems += [f"{entity.name} lives elsewhere, so it can't be a {cls} here" for cls in wrong]
    return problems


def check_visiting(o: Ontology) -> list[str]:
    """What can be done with a guest is for the two alone, at most with a thing one of them brought: neither world can take, move or make
    anything of the other's. Of such a thing a phone that it isn't from knows only what shows."""
    problems = []
    for action in (a for a in o.all("ActionDefinition") if "Guest" in a["otherIs"]):
        if action["performedBy"] != "Creature":
            problems.append(f"{at(o, action.name)} is for a Guest, so a Creature does it: only pets meet, and nobody cares for another's")
        if with_what := sorted(set(action["involves"]) - {"Other", "Thing"}):
            problems.append(f"{at(o, action.name)} is for a Guest, so it can't involve a {with_what[0]}: the other world has none of ours")
        hidden = {part["quantity"] for part in action.walk() if part.get("of") == "Thing" and part.get("quantity")}
        hidden = {name for name in hidden if not (o.is_kind_of(name, "StateDefinition") and o.entry(name)["visible"])}
        problems += [f"{at(o, action.name)} is for a Guest, but asks for {name} of a Thing, which never shows" for name in sorted(hidden)]
        changes = [key for key in ("moves", "makes") if action[key]]
        problems += [f"{at(o, action.name)} is for a Guest, but {key} something, and a visit changes nothing" for key in changes]
    for pairing in o.all("PairingDefinition"):
        wanted = {"Visit": "Guest", "Home": "Hatched"}
        for where in pairing["meetIn"]:
            wrong = [
                name for name in pairing["play"] if o.is_kind_of(name, "ActionDefinition") and wanted[where] not in o.entry(name)["otherIs"]
            ]
            problems += [f"{at(o, pairing.name)} asks for {name}, which nobody can do with a {wanted[where]}" for name in wrong]
    return problems


def cut_off(home: Entry) -> Iterator[str]:
    """What is wrong with how the places of a new home hang together: every one can be got to, or none is joined to any."""
    joined = [(one["oneEnd"], one["otherEnd"]) for one in home["opensPassages"]]
    for one, other in joined:
        if one == other or not {one, other} <= set(home["opensWith"]):
            yield f"opens with a passage between {one} and {other}, but not with both as two of its places"
    if twice := sorted({pair for pair in map(tuple, map(sorted, joined)) if [tuple(sorted(j)) for j in joined].count(pair) > 1}):
        yield f"joins {' and '.join(twice[0])} twice"
    reached_, frontier = set(), set(home["opensWith"][:1])
    while frontier - reached_:
        reached_ |= frontier
        frontier = {end for pair in joined if set(pair) & reached_ for end in pair}
    if joined and (lonely := sorted(set(home["opensWith"]) - reached_)):
        yield f"has passages, but none that leads to {lonely[0]}, so nobody could ever go there"


def check_whoever_is_cut_off_has_shelter(o: Ontology) -> list[str]:
    """Whoever is beyond a way that is only there at times stays there until it is back. So wherever that can be, there is what a place has
    to offer for whatever draws somebody the more, the nearer it is to what can kill."""
    fatal = [illness for illness in o.all("IllnessDefinition") if illness["fatalAfterHours"] is not None]
    asked = [test for illness in fatal for test in reached(o, illness["setsInWhen"]) if test.get("quantity")]
    nearer = {(test["quantity"], test["below"] is not None) for test in asked if (test["below"] is None) != (test["atLeast"] is None)}
    needed: dict[str, str] = {}
    for action in (a for a in o.all("ActionDefinition") if a["performedBy"] == "Creature"):
        drawn = {
            (factor["quantity"], factor["inverted"]) for pull in action["appeal"] for factor in pull["scaledBy"] if factor.get("quantity")
        }
        if drawn & nearer:
            needed |= dict.fromkeys(parts_in(action, "placeNeedsAffordance"), action.name)
    problems = []
    for home in o.all("HomeKindDefinition"):
        ways = [(one["oneEnd"], one["otherEnd"], bool(o.entry(one["passageKind"])["onlyWhen"])) for one in home["opensPassages"]]
        for place in sorted({end for one, other, at_times in ways if at_times for end in (one, other)}):
            left, size = {place}, 0
            while size != (size := len(left)):
                left |= {end for one, other, at_times in ways if not at_times and {one, other} & left for end in (one, other)}
            has = {affordance for name in left for affordance in o.entry(name)["offersAffordance"]}
            for affordance, action in sorted(needed.items()):
                if affordance not in has:
                    problems.append(
                        f"{at(o, home.name)} can have somebody cut off in {place}, but nowhere they can still go has {affordance}, "
                        f"which {action} needs"
                    )
    return problems


def check_homes(o: Ontology) -> list[str]:
    """A policy asks only what a home has, and never forgets whom the home has promised a place. An egg can be found somewhere, and there
    whoever is in it."""
    problems = [f"{at(o, home.name)} {problem}" for home in o.all("HomeKindDefinition") for problem in cut_off(home)]
    homes = {home.name: home["eggLiesIn"] for home in o.all("HomeKindDefinition")}
    for name, place in homes.items():
        if place is not None and place not in o.entry(name)["opensWith"]:
            problems.append(f"{at(o, name)}.eggLiesIn is {place}, but that is none of the places it opens with")
    if homes and not any(homes.values()):
        problems.append("no kind of home says in eggLiesIn where an egg is found, so nobody could ever have a first pet")
    for line in (line for line in o.all("LineDefinition") if homes.get(line["foundIn"], "") is None):
        problems.append(f"{at(o, line.name)} is found in {line['foundIn']}, but no egg ever lies there, so nobody would ever be of it")
    for policy in o.all("HomePolicyDefinition"):
        for part in reached(o, policy["admitWhen"]):
            if not part.get("quantity"):
                continue
            made_of = [o.entry(name) for name in sorted(behind(o, part["quantity"]))]
            counts = [e["reckonedFrom"] for e in made_of if e.cls.name == "ReadingDefinition"]
            wrong = [e.name for e in made_of if e.cls.name != "ReadingDefinition"]
            wrong += [r.label for r in counts if r.cls.name != "Ratio" and r.get("within") != "Home"]
            if wrong:
                problems.append(f"{at(o, part.label)} depends on {wrong[0]}, but a home has nothing except who and what is in it")
            forgetful = [r.label for r in counts if "Eggs" in (r.get("includes") or ()) and "Reserved" not in r["includes"]]
            problems += [
                f"{at(o, label)} counts Eggs and not Reserved, so a place promised to a child could go to another" for label in forgetful
            ]
    return problems


def check_ends_wait_for_what_it_does(o: Ontology) -> list[str]:
    """What old age waits for of a signal is only what a creature gives itself by what it is doing, such as its sleep. Whatever else could
    give it one may be over by the moment its life would end, and nobody could tell."""
    problems = []
    given = [(d, emission) for d in o.all("Emitter") for emission in d["emits"]]
    for age in o.all("OldAgeDefinition"):
        for part in reached(o, age["onlyWhen"]):
            name = part.get("quantity")
            if not name or not o.is_kind_of(name, "SignalDefinition"):
                continue
            for d, emission in ((d, e) for d, e in given if e["signal"] == name):
                own = d.cls.name == "ActionDefinition" and d["performedBy"] == "Creature" and emission["to"] == "Doer"
                if not own or emission["afterSeconds"]:
                    problems.append(
                        f"{at(o, part.label)} waits for {name}, but {emission.label} gives that too, and an end can only wait for what the "
                        "creature gives itself while it does something"
                    )
    return problems


def must_show(o: Ontology) -> Iterator[tuple[Entry, bool, bool]]:
    """Everything the player has to be able to see on a creature: whether it is the low end of it, and whether an egg can have it too."""
    for state in o.all("StateDefinition"):
        if state["visible"] and state["describes"] == "Creature":
            yield state, False, state["during"] != "Hatched"
    for sign in (sign for sign in o.all("WarningSignDefinition") if not sign["keptFor"]):
        phases = {illness["during"] for illness in o.all("IllnessDefinition") if sign.name in illness["warningSign"]}
        yield sign, False, bool(phases - {"Hatched"})
    for trait in o.all("TraitDefinition"):
        if trait["aspect"] == "Character":
            yield from ((trait, low, False) for low in (False, True))


def lacks(o: Ontology, species: Entry, name: str) -> bool:
    """Whether no creature of a species has a state or a trait: a state that its startsWith leaves out, or character without a mind."""
    quantity = o.entry(name)
    if quantity.cls.name == "TraitDefinition":
        return quantity["aspect"] == "Character" and species["temper"] is None
    if quantity.cls.name != "StateDefinition":
        return False
    starts = {start["state"] for start in species["startsWith"]}
    # Whoever names one that is only there for those who do says nothing about the others by it.
    chooses = any(name in o.entries and not o.entry(name)["onlyIfNamed"] for name in starts)
    return name not in starts and (chooses or quantity["onlyIfNamed"])


def never_has(o: Ontology, species: Entry, shown: Entry) -> bool:
    """Whether something to be seen is never so of a species. Of a warning sign that is when each illness with it asks for what it lacks."""
    if shown.cls.name != "WarningSignDefinition":
        return lacks(o, species, shown.name)
    ills = [ill for ill in o.all("IllnessDefinition") if shown.name in ill["warningSign"]]
    if not ills and any(shown.name in age["warningSign"] for age in o.all("OldAgeDefinition")):
        return (age := old_age_of(o, species.name)) is None or shown.name not in age["warningSign"]
    asked = [[part["quantity"] for part in ill["setsInWhen"] if part.get("quantity")] for ill in ills]
    return bool(ills) and all(any(lacks(o, species, name) for name in names) for names in asked)


def needs_no_part(expression: Entry, core: Entry, egg: bool) -> bool:
    """Whether an expression can be seen on every body with this core: it moves all of the creature, or a region that no part can grow on
    and hide. Of an egg only the whole is seen."""
    if expression["where"] or expression["region"] is None:
        return not expression["where"]
    return not egg and any(place["region"] == expression["region"] and not place["takesParts"] for place in core["coreRegions"])


@enforces("Game 1")
def check_everything_shows(o: Ontology) -> list[str]:
    """Every visible state, every warning sign and both ends of every Character trait show on any body there can be, also on one that
    nobody has seen yet: by a gesture of the whole creature, or of a region of its core that nothing can grow on. A warning sign always has
    one of the whole creature, because a core can be shaped so that some region of it is out of sight."""
    problems = []
    bodies = [(species.name, o.entry(species["core"])) for species in o.all("SpeciesDefinition") if species["core"]]
    for shown, low, in_egg in must_show(o):
        ways = [e for e in o.all("ExpressionDefinition") if (e["shows"], e["inverted"], e["keptFor"]) == (shown.name, low, None)]
        warns = shown.cls.name == "WarningSignDefinition"
        ways = [way for way in ways if way["region"] is None] if warns else ways
        for (species, core), egg in itertools.product(bodies, (False, True) if in_egg else (False,)):
            if not never_has(o, o.entry(species), shown) and not any(needs_no_part(way, core, egg) for way in ways):
                what = f"{at(o, shown.name)}{' at its low end' if low else ''}"
                where = f"an egg of {species}" if egg else species
                region = "" if egg or warns else ", or of a region of its core that takes no parts"
                problems.append(f"{what} could be there and not show on {where}: give it an expression of the whole creature{region}")
    return problems


@enforces("Game 1")
def check_body_can_be_seen(o: Ontology) -> list[str]:
    """Nobody can see through the body itself, whatever it inherits, or no warning could be seen on it. No sprout ever gains a channel, so
    it is enough that no founder's has one for that."""
    problems = []
    for sort in o.all("SpeciesDefinition") + o.all("LineDefinition"):
        for sprout in (s for block in sort["foundsWith"] for s in block["foundsSprouts"]):
            if sprout["onRegion"] is None and sprout["onSprout"] is None:
                clear = [one["quality"] for one in sprout["foundsLevels"] if o.entry(one["quality"]).get("primitive") == "Clearness"]
                problems += [f"{at(o, sprout.label)} is the body itself and has {name}, so it could be clear as glass" for name in clear]
    return problems


def reach_problems(s: Entry, components: dict[str, Component]) -> Iterator[str]:
    """What a system names that isn't its own to read or write. One that runs for the World reaches everything."""
    if "World" in s["runsFor"]:
        if len(s["runsFor"]) > 1:
            yield "runs for the World, so it can't run for anything else"
        if s["sees"]:
            yield "runs for the World and reads everything, so sees says nothing"
        return
    for key in ("reads", "writes", "readsAtStart", "sees"):
        for name in s[key]:
            owners = set(components[name].owned_by) if name in components else set(s["runsFor"])
            if key == "writes" and not owners & set(s["runsFor"]):
                yield f"writes {name}, but runs for {' and '.join(s['runsFor'])}, which has none"
            elif key == "sees" and owners == {"World"}:
                yield f"sees {name}, but that is the World's: it belongs in reads"
            elif key == "reads" and not owners & {*s["runsFor"], "World"}:
                yield f"reads {name}, which is neither its own nor the World's: it belongs in sees"


@enforces("Ontology 10")
def check_writers(o: Ontology) -> list[str]:
    """Every component is written by something that runs for each of its owners, and one that is writeOnce by only one thing. What a
    module adds never stands in for what there must be without it."""
    problems = []
    for c in o.components():
        systems = [s for s in o.systems() if c.name in s["writes"]]
        # Whoever comes into the world whole brings what was written once about them, and that is no second writing.
        writers = [s.name for s in systems if not set(c.owned_by) & set(s["bringsWhole"])]
        writers += ["what alsoWrittenBy names"] if c.also_written_by else []
        for owner in c.owned_by:
            extra = o.in_module(c.name) or o.in_module(owner)
            counting = [s for s in systems if extra or not o.in_module(s.name)]
            if not c.also_written_by and not any({owner, "World"} & set(s["runsFor"]) for s in counting):
                problems.append(f"no system writes {c.name} for a {owner}")
        if c.write_once and len(writers) > 1 and not c.writers_because:
            problems.append(f"{c.name} is writeOnce, so only one may write it, not {', '.join(writers)}, unless writersBecause says why")
        if c.writers_because and (not c.write_once or len(writers) < 2):
            problems.append(f"{c.name} says writersBecause, but isn't a writeOnce component with several writers")
    return problems


# ---- What a system must know to do what the definitions ask ----

# Which fields of a definition are read by the system that runs for a creature and writes a component.
READ_BY = {
    "OldAgeDefinition": {"longerBy": ("LastDays", "Death"), "onlyWhen": ("Death",)},
    "IllnessDefinition": {"setsInWhen": ("Ailments",), "clearsWhen": ("Ailments",)},
}
# Who looks at the tests of every other kind of definition that can ask something of a creature: whatever writes one of these as it does.
LOOKS_AT = {
    "PairingDefinition": ("Offers",),
    "ActionDefinition": ("CurrentActivity", "CurrentIntent", "Exposures"),
    "HappeningDefinition": ("HappeningsUnderWay", "Exposures"),
    "InfluenceDefinition": ("PushEffects", "TraitLevels"),
}
# What nobody dies of age in the middle of: something it does itself or wants to, or a visit, and what others do with it or have asked for.
OWN_COMPANY, OTHERS_COMPANY = ("CurrentActivity", "CurrentIntent", "Visits"), ("CurrentActivity", "CurrentIntent", "Emergencies")
# Whether somebody still lives, here or elsewhere. Without it a bond would outlast a death.
LIVING = ("Death", "Passing")


def needed_for(o: Ontology, parts: tuple[Entry, ...]) -> Iterator[tuple[str, str]]:
    """Every component that has to be known to look at these tests and factors, with the place that asks for it."""
    kinds = {
        "GeneDefinition": "Genome",
        "SignalDefinition": "Exposures",
        "StateDefinition": "StateLevels",
        "TraitDefinition": "TraitLevels",
    }
    reckonings = {
        "BodyMeasure": ("Body", "CommittedBody"),
        "HeadCount": ("Whereabouts", "Crowd", "PartOfHome", "Reservations"),
        "Age": ("Clock", "Beginning", "Hatching"),
        "BetweenTwo": ("Clock", "Relations", *LIVING),
    }
    for part in reached(o, parts):
        found: set[str] = set()
        for entry in (o.entry(name) for name in behind(o, part.get("quantity") or "")):
            if entry.cls.name in kinds:
                found.add(kinds[entry.cls.name])
            elif entry.cls.name == "ReadingDefinition":
                found |= {*reckonings.get(entry["reckonedFrom"].cls.name, ())}
                found |= {"Impressions"} if entry["reckonedFrom"].get("caredFor") else set()
                found |= {"Sightings", "Whereabouts"} if entry["reckonedFrom"].get("tie") == "WalkedOn" else set()
        found |= {"Familiarity", "CreatureKind", "Clock"} if part.get("newness") else set()
        found |= {"Clock", "Beginning", "Hatching"} if part.get("duringStage") else set()
        found |= {"LastDays"} if part.get("nearItsEnd") is not None else set()
        # What is expected of somebody new comes from their kind, and that of a guest is in what its home showed.
        found |= {"Impressions", "CreatureKind", "LastSeen"} if part.get("expects") else set()
        yield from ((part.label, name) for name in sorted(found))


@enforces("Ontology 10")
def check_systems_know_enough(o: Ontology) -> list[str]:
    """Each system is handed all it needs for what the definitions ask of it: what a test or a factor reads, who is related to whom, what
    day it is, what somebody it watches was praised for, who of two still lives, and who is with somebody whose life would end."""
    problems: list[str] = []

    def must_know(s: Entry, names: Iterable[str], why: str, keys: tuple[str, ...] = ("reads", "writes", "readsAtStart", "sees")) -> None:
        known = {name for key in keys for name in s[key]}
        problems.extend(f"{at(o, s.name)} {why}, but doesn't know of {name}" for name in names if name in o.classes and name not in known)

    for d in (d for name in READ_BY if name in o.classes for d in o.all(name)):
        for field, writes in READ_BY[d.cls.name].items():
            for s in (s for s in o.systems() if "Creature" in s["runsFor"] and set(writes) & set(s["writes"]) and not s["sparesPets"]):
                for label, name in needed_for(o, parts_in(d, field)):
                    must_know(s, [name], f"looks at {label}")
    for d in (d for name in LOOKS_AT if name in o.classes for d in o.all(name)):
        asks = [part.label for part in reached(o, (d,)) if part.get("nearItsEnd") is not None]
        for s in (s for s in o.systems() if asks and set(LOOKS_AT[d.cls.name]) & set(s["writes"]) and not s["sparesPets"]):
            if d.cls.name != "InfluenceDefinition" or s["phase"] == "Step":  # as somebody begins nothing pushes it yet
                must_know(s, ("LastDays",), f"looks at {asks[0]}")
    kin = [action.name for action in o.all("ActionDefinition") if action["notWithin"] is not None]
    watched = [d.name for d in o.all("DimensionDefinition") if d["delay"] and d["watchingShare"] > 0]
    lines = o.all("LineDefinition")
    finds = [home.name for home in o.all("HomeKindDefinition") if home["eggLiesIn"]]
    climates = [home.name for home in o.all("HomeKindDefinition") if home["emits"]]
    at_times = [kind.name for kind in o.all("PassageKindDefinition") if kind["onlyWhen"]]
    for s in o.systems():
        one_by_one = "Creature" in s["runsFor"]
        if lines and "Genome" in s["writes"] and one_by_one and not s["sparesPets"]:
            must_know(
                s, ("Whereabouts", "PartOfHome", "HomeKind"), f"draws founders, and {lines[0].name} is found in one kind of home only"
            )
            must_know(s, ("Whereabouts",), "draws founders, who can begin inside a thing or held by somebody", ("sees",))
        if finds and {"Beginning", "Deliveries"} <= set(s["writes"]):
            why = f"finds an egg for whoever has nobody, in {finds[0]} or elsewhere"
            must_know(s, ("Death", "Pethood", "HomeKind", "PartOfHome", "PlaceKind"), why)
            if not s["usesChance"]:
                problems.append(f"{at(o, s.name)} {why}, but doesn't say that it usesChance")
        if climates and "Exposures" in s["writes"]:
            must_know(s, ("HomeKind", "PartOfHome"), f"works out what reaches whom, and {climates[0]} gives something in all its places")
        if at_times and "Passages" in s["reads"]:
            must_know(s, ("Origin", "Clock"), f"goes by passages, and {at_times[0]} is only there at times")
        if kin and "CurrentActivity" in s["writes"]:
            must_know(s, ("Lineage", "Identity"), f"settles whether two do {kin[0]}, which close relatives never do")
        if kin and "CurrentIntent" in s["writes"] and one_by_one:
            for keys in (("reads", "writes"), ("sees",)):
                must_know(s, ("Lineage", "Identity"), f"chooses with whom somebody would do {kin[0]}, which close relatives never do", keys)
        if watched and "Impressions" in s["writes"] and one_by_one:
            must_know(s, ("Traces",), f"has somebody learn {watched[0]} by watching, when what came of it comes later", ("sees",))
        dated = [c for c in s["writes"] if c in o.classes and any(f.name in ("localDay", "heldDay") for _, f in held_in(o, o.classes[c]))]
        if dated:
            must_know(s, ("Origin", "Clock"), f"writes the local date into {dated[0]}")
        if "Relations" in {*s["reads"], *s["writes"]}:
            must_know(s, LIVING, "goes by what is between two")
        if "Death" in s["writes"] and one_by_one and not s["sparesPets"]:
            why = "ends lives, and never in the moment"
            must_know(s, OWN_COMPANY, f"{why} whoever it is does or wants something, or has a friend there", ("reads", "writes"))
            must_know(s, OTHERS_COMPANY, f"{why} somebody does something with whoever it is", ("sees",))
    return sorted(set(problems))


# ---- What rules can speak about ----


@dataclass(frozen=True)
class Scope:
    """Whom the tests and factors in one field of a definition can speak about."""

    roles: frozenset[str]
    minded: bool  # whether Self is a creature: nothing else expects anything or has a stage of life
    why: str
    ages: bool = False  # whether Self has a stage of life though nothing is asked of its mind, as one life of a group


def reached(o: Ontology, parts: tuple[Entry, ...], seen: frozenset[str] = frozenset()) -> Iterator[Entry]:
    """Every part in these, and in the circumstances they name."""
    for part in parts:
        for inner in part.walk():
            yield inner
            name = inner.get("circumstance")
            if name and name not in seen and name in o.entries:
                yield from reached(o, o.entry(name)["onlyWhen"], seen | {name})


@once
def owner_of(o: Ontology, quantity: str) -> str | None:
    """What has a quantity: a Creature, Thing or Place. None when all of them can, as with a signal or how many are around."""
    entry = o.entry(quantity)
    if entry.cls.name == "ReadingDefinition":
        if entry["reckonedFrom"].cls.name in ("BodyMeasure", "Age", "BetweenTwo"):
            return "Creature"
        return next((owner for name in sorted(behind(o, quantity) - {quantity}) if (owner := owner_of(o, name))), None)
    return {"StateDefinition": entry.get("describes"), "SignalDefinition": None}.get(entry.cls.name, "Creature")


@once
def behind(o: Ontology, name: str) -> frozenset[str]:
    """A quantity, and everything it is worked out from if it is a reading: other quantities, and the channels of a body."""
    found, frontier = set(), [name]
    while frontier:
        name = frontier.pop()
        if name in found or name not in o.entries:
            continue
        found.add(name)
        if o.is_kind_of(name, "ReadingDefinition"):
            parts = list(o.entry(name).walk())
            frontier += [part[key] for part in parts for key in ("quantity", "portion", "over", "channel") if part.get(key)]
            frontier += [channel for part in parts for channel in part.get("multiplies") or ()]
    return frozenset(found)


def scopes(o: Ontology, d: Entry) -> dict[str, Scope]:
    """The scope of each field of a definition that has tests or factors in it."""
    alone = frozenset({"Self"})
    kind = d.cls.name
    if kind == "InfluenceDefinition":
        by_signal = o.is_kind_of(d["cause"], "SignalDefinition")
        roles = alone | {"Doer", "Other", "Partner", "Thing", "Tool", "Place"} if by_signal else alone
        why = "only an influence whose cause is a signal knows who was involved"
        return dict.fromkeys(("onlyWhen", "scaledBy"), Scope(roles, owner_of(o, d["effect"]) == "Creature", why))
    if kind == "ActionDefinition":
        # Whoever does something is somewhere, so the Place is there to be read whether or not the action involves one.
        with_somebody = {"Partner"} if "Other" in d["involves"] else set()
        roles, why = alone | {"Doer", "Place", *d["involves"], *with_somebody}, "the action doesn't involve one"
        doer = Scope(roles, d["performedBy"] == "Creature", why)
        # Whoever declines can be a caretaker too, who then expects nothing.
        for_doer = ("onlyWhen", "endsWhen", "emits", "appeal", "effortScaledBy", "durationScaledBy")
        judged = Scope(alone, True, "each one in a contest is judged by itself")
        return {**dict.fromkeys(for_doer, doer), "declinedWhen": Scope(roles, True, why), "contest": judged}
    why = f"a {kind.removesuffix('Definition')} has none"
    if kind == "HappeningDefinition" and (day := (d["comesOn"] or {}).get("dayOf")):
        both = alone | {"Doer", "Place"} | ({"Other"} if day != "Hatched" else set())
        return dict.fromkeys(("onlyWhen", "emits"), Scope(both, True, "nobody else has to do with such a day"))
    if kind == "HappeningDefinition":
        return dict.fromkeys(("onlyWhen", "emits"), Scope(alone | {"Place"}, False, why))
    if kind == "ThingKindDefinition":
        itself = dict.fromkeys(("goneWhen", "letsThroughScaledBy"), Scope(alone, False, why))
        return {"emits": Scope(alone | {"Thing", "Place"}, False, why), **itself}
    if kind in ("PlaceKindDefinition", "HomeKindDefinition"):  # what a home gives in a place is as if the place did
        return {"emits": Scope(alone | {"Place"}, False, why)}
    if kind == "PassageKindDefinition":
        return {"onlyWhen": Scope(alone, False, why)}
    if kind == "IllnessDefinition":
        return {"emits": Scope(alone | {"Doer"}, True, why), **dict.fromkeys(("setsInWhen", "clearsWhen"), Scope(alone, True, why))}
    if kind == "OldAgeDefinition":
        return dict.fromkeys(("onlyWhen", "longerBy"), Scope(alone, True, why))
    if kind == "DriveDefinition":
        return {"scaledBy": Scope(alone, True, why)}
    if kind == "DimensionDefinition":
        watching = Scope(alone | {"Doer", "Other"}, True, "whoever watches sees only the two who do something")
        return {**dict.fromkeys(("scaledBy", "delay"), Scope(alone, True, why)), "watchingScaledBy": watching}
    if kind == "PairingDefinition":
        return dict.fromkeys(("liking", "alsoWhen"), Scope(alone | {"Other"}, True, "a pairing is between Self and Other alone"))
    if kind == "HomePolicyDefinition":
        return {"admitWhen": Scope(alone, False, why)}
    if kind == "SpeciesDefinition":
        return dict.fromkeys(("hatchesWhen", "travelScaledBy"), Scope(alone, True, why))
    if kind in ("ReadingDefinition", "MutationDefinition"):
        return {"scaledBy": Scope(alone, False, why)}
    if kind == "WayOfLifeDefinition":
        one = Scope(alone, False, "a way of life is about one life by itself", ages=True)
        eating = Scope(
            alone | {"Other", "Thing"}, False, "only who eats, what is eaten and a thing of a stock take part in feeding", ages=True
        )
        return {**dict.fromkeys(("emits", "perils", "breeds", "bears", "roams"), one), "feedsOn": eating}
    if kind == "TemperDefinition":
        return dict.fromkeys(("caution", "curiosity", "boredom", "noise"), Scope(alone, True, why))
    return {}


def parts_in(d: Entry, name: str) -> tuple[Entry, ...]:
    value = d[name]
    return value if isinstance(value, tuple) else (value,) if value is not None else ()


def check_roles(o: Ontology) -> list[str]:
    """A test or factor speaks only of roles there are, and asks only creatures what they expect or how old they are."""
    problems = []
    for d in o.all("Definition"):
        for name, scope in scopes(o, d).items():
            for part in reached(o, parts_in(d, name)):
                where = f"{at(o, part.label)}" + ("" if part.label.startswith(d.name) else f", used by {d.name}")
                for role in (role for role in (part.get("of"), part.get("about"), part.get("newness")) if role and role not in scope.roles):
                    problems.append(f"{where} speaks of a {role}, but {scope.why}")
                minds = ("expects", "newness", "nearItsEnd", *(() if scope.ages else ("duringStage",)))
                asks_a_mind = next((key for key in minds if part.get(key) is not None), None)
                if asks_a_mind and not scope.minded:
                    problems.append(f"{where} asks what only a creature has ({asks_a_mind}), but Self isn't one there")
                if part.cls.name == "HowWellFactor" and (d.cls.name != "ActionDefinition" or name not in ("emits", "contest")):
                    problems.append(f"{where} reads how well something was done, but only what an action emits can, and a contest")
    return problems


EMITS_TO = {
    "ActionDefinition": {"Doer", "Other", "Thing", "Tool", "Place", "Best", "Rest", "Bystanders"},
    "HappeningDefinition": {"Everyone", "Things", "Places"},
    "ThingKindDefinition": {"Inside", "Holder", "Around"},
    "PlaceKindDefinition": {"Inside", "Next"},
    "HomeKindDefinition": {"Inside"},
    "IllnessDefinition": {"Bystanders"},
    "WayOfLifeDefinition": {"Doer"},
}
# Who there is only in a contest, once it is over.
STANDING = {"Best", "Rest"}
MOVE_NEEDS = {
    "ThingToDoer": {"Thing"},
    "ThingToOther": {"Thing", "Other"},
    "ThingIntoTool": {"Thing", "Tool"},
    "ThingToPlace": {"Thing"},  # into its Place, or else the one its doer is in
    "DoerIntoThing": {"Thing"},
    "DoerToPlace": {"Place"},
    "DoerToOther": {"Other"},
}


def check_participants(o: Ontology) -> list[str]:
    """What gives off a signal, moves something or hopes for something does so only with whoever takes part."""
    problems = []
    for d in o.all("Emitter"):
        audience = EMITS_TO[d.cls.name] | ({"Doer"} if d.get("comesOn") and d["comesOn"].get("dayOf") else set())
        for emission in d["emits"]:
            if emission["to"] not in audience:
                allowed = ", ".join(sorted(audience))
                problems.append(f"{at(o, emission.label)} is to {emission['to']}, but a {d.cls.name} can only emit to {allowed}")
    for action in o.all("ActionDefinition"):
        involved = {"Doer", *action["involves"]}
        # Whatever is done is done in some place, so that one can always be given something.
        needs = [
            (e.label, {e["to"]} - {"Bystanders", "Place", *STANDING}) for e in action["emits"] if e["to"] in EMITS_TO["ActionDefinition"]
        ]
        for emission in (e for e in action["emits"] if e["to"] in STANDING):
            where = f"{at(o, emission.label)} is to the {emission['to']}, but"
            if action["contest"] is None:
                problems.append(f"{where} {action.name} is no contest, so nobody does better")
            elif emission["afterSeconds"] is None:
                problems.append(f"{where} who that is is only known once it is over: say afterSeconds")
        needs += [(hope.label, set(hope["from"])) for hope in action["hopes"]]
        needs += [(move.label, MOVE_NEEDS[move["what"]]) for move in parts_in(action, "moves")]
        needs += [(f"{action.name}.leavesOpen", {"Place"})] if action["leavesOpen"] is not None else []
        needs += [(f"{making.label}.usesUp", set(making["usesUp"])) for making in action["makes"]]
        for label, roles in needs:
            problems += [f"{at(o, label)} needs a {role}, but {action.name} involves none" for role in sorted(roles - involved)]
    for making in (making for happening in o.all("HappeningDefinition") for making in happening["makes"] if making["goesTo"] != "Place"):
        problems.append(f"{at(o, making.label)} goes to a {making['goesTo']}, but a happening has none: what it makes goes to a Place")
    for making in (making for happening in o.all("HappeningDefinition") for making in happening["makes"] if making["usesUp"]):
        problems.append(f"{at(o, making.label)} uses up a {making['usesUp'][0]}, but a happening has none")
    return problems


def check_influences(o: Ontology) -> list[str]:
    """An influence stays inside one entity, and a factor only makes things smaller."""
    problems = []
    for influence in o.all("InfluenceDefinition"):
        cause, effect = owner_of(o, influence["cause"]), owner_of(o, influence["effect"])
        if cause is not None and cause != effect:
            problems.append(
                f"{at(o, influence.name)} goes from a {cause}'s {influence['cause']} to a {effect}'s {influence['effect']}, "
                "but only emissions cross between entities"
            )
        if influence["where"] and not o.is_kind_of(influence["effect"], "PartQuality"):
            problems.append(f"{at(o, influence.name)} says where, but {influence['effect']} isn't something each part has")
        if "during" in influence.values and effect != "Creature":
            problems.append(f"{at(o, influence.name)} says during, but a {effect} never hatches")
    both_ways = {str(name) for name in o.schema.objects(LIFE.Curve, LIFE.goBothWays)}
    for part in (part for d in o.all("Definition") for part in d.walk() if part.cls.name in {c.name for c in o.kinds_of("Factor")}):
        if part["curve"] in both_ways:
            problems.append(f"{at(o, part.label)} has a {part['curve']} curve, but a factor can't go below 0")
    return problems


def check_signal_order(o: Ontology) -> list[str]:
    """What gives off signals reads only those given before it: cycles first, then happenings, then places and the homes they are in. So
    nothing waits on itself. A signal it reads is never one that places get later in the same moment too, or it would have to wait.
    And whether there is a way from one place to the next goes by cycles alone, because that is asked before anything is given off."""
    cycles = {cycle["signal"] for cycle in o.all("CycleDefinition")}
    happenings = {emission["signal"] for happening in o.all("HappeningDefinition") for emission in happening["emits"]}
    readable = {"HappeningDefinition": ("cycles", cycles), "PassageKindDefinition": ("cycles", cycles)}
    readable |= dict.fromkeys(("PlaceKindDefinition", "HomeKindDefinition"), ("cycles and happenings", cycles | happenings))
    after_places = given_to_places(o, "ThingKindDefinition", "ActionDefinition")
    later = {"HappeningDefinition": given_to_places(o, "HappeningDefinition") | after_places}
    later |= dict.fromkeys(("PlaceKindDefinition", "HomeKindDefinition"), after_places)
    later["PassageKindDefinition"] = later["HappeningDefinition"]
    problems = []
    for d in o.all("Emitter") + o.all("PassageKindDefinition"):
        says, allowed = readable.get(d.cls.name, ("nothing", set()))
        parts = (d.get("emits") or ()) + (d["onlyWhen"] if d.cls.name in ("HappeningDefinition", "PassageKindDefinition") else ())
        for part in reached(o, parts + (d.get("letsThroughScaledBy") or ())):
            quantity = part.get("quantity")
            if not quantity:
                continue
            signals = sorted(name for name in behind(o, quantity) if o.is_kind_of(name, "SignalDefinition"))
            late = [(name, later[d.cls.name][name]) for name in signals if name in later.get(d.cls.name, {})]
            if too_early := [name for name in signals if name not in allowed]:
                problems.append(f"{at(o, part.label)} reads {too_early[0]}, but {d.name} can only read the signals of {says}")
            elif late:
                signal, giver = late[0]
                problems.append(
                    f"{at(o, part.label)} reads {signal}, but {giver} gives that to places too, and only after {d.name} has read it: "
                    "let one of them have a signal of its own"
                )
            elif (d.get("reaches") == "World" or d.cls.name == "PassageKindDefinition") and quantity not in allowed:
                why = (
                    f"{d.name} reaches the World, so it"
                    if d.get("reaches")
                    else f"{d.name} is between two places and has nothing itself, so it"
                )
                problems.append(f"{at(o, part.label)} reads {quantity}, but {why} can only read signals of cycles")
    return problems


def given_to_places(o: Ontology, *classes: str) -> dict[str, str]:
    """The signals that definitions of these classes give to a place itself, each with one that does."""
    emitters = [d for name in classes for d in o.all(name)]
    return {e["signal"]: d.name for d in emitters for e in d["emits"] if e["to"] in ("Place", "Places", "Around")}


def check_circles(o: Ontology) -> list[str]:
    """No circumstance and no reading depends on itself."""
    problems = []
    names = {c.name: {p["circumstance"] for p in c.walk() if p.get("circumstance")} for c in o.all("CircumstanceDefinition")}
    for reading in o.all("ReadingDefinition"):
        names[reading.name] = {p[key] for p in reading.walk() for key in ("quantity", "portion", "over") if p.get(key)}
    for name in names:
        found, frontier = set(), set(names[name])
        while frontier:
            found |= frontier
            frontier = {inner for outer in frontier for inner in names.get(outer, ())} - found
        if name in found:
            problems.append(f"{at(o, name)} depends on itself")
    return problems


def check_kinds(o: Ontology) -> list[str]:
    """A kind gives each state one starting level, and the world has one set of rules."""
    problems = []
    for kind in o.all("ThingKindDefinition") + o.all("PlaceKindDefinition") + o.all("SpeciesDefinition"):
        states = [start["state"] for start in kind["startsWith"]]
        problems += [f"{at(o, kind.name)}.startsWith gives {state} twice" for state in sorted({s for s in states if states.count(s) > 1})]
    if len(o.all("WorldRulesDefinition")) != 1:
        problems.append(f"there must be exactly one WorldRulesDefinition, not {len(o.all('WorldRulesDefinition'))}")
    return problems


def check_ages(o: Ontology) -> list[str]:
    """The stages cover all of life in order with no gap, in the egg and after it."""
    problems = []
    for start in o.choices(LIFE.AgeStart):
        stages = sorted((s for s in o.all("LifeStageDefinition") if s["countsFrom"] == start), key=lambda stage: stage["startsAtDay"])
        if stages and stages[0]["startsAtDay"] != 0:
            problems.append(f"an age starts at day 0, but {at(o, stages[0].name)} is the first stage from {start} and doesn't")
        for stage, following in zip(stages, stages[1:]):
            if stage["endsAtDay"] != following["startsAtDay"]:
                problems.append(f"{at(o, stage.name)} must end on the day {following.name} starts")
        if stages and stages[-1]["endsAtDay"] is not None:
            problems.append(f"{at(o, stages[-1].name)} is the last stage from {start}, so it can't have endsAtDay")
    return problems
