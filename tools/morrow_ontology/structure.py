"""Checks that the schema, the shapes, the data and the systems' contracts agree with one another."""

from __future__ import annotations

import re

from pyshacl import validate as shacl_validate
from rdflib import RDF, RDFS, SH, Literal, URIRef

from .model import LIFE, Ontology, name_of

SCALAR_RANGES = {"string", "integer", "double", "boolean"}


def check_schema(o: Ontology) -> list[str]:
    """Every class and property is explained, and each shape lists exactly the fields its class declares."""
    problems = list(o.load_problems)
    declared = set(o.properties())

    for cls in sorted(o.descendants(LIFE.Definition) | o.descendants(LIFE.Component) | {LIFE.System}, key=str):
        if not o.comment(cls):
            problems.append(f"class {name_of(cls)} has no rdfs:comment")
    for prop in sorted(declared, key=str):
        name = name_of(prop)
        value_range = o.schema.value(prop, RDFS.range)
        if not o.comment(prop):
            problems.append(f"property {name} has no rdfs:comment")
        if not o.domain(prop):
            problems.append(f"property {name} has no rdfs:domain")
        if value_range is None:
            problems.append(f"property {name} has no rdfs:range")
        elif not str(value_range).startswith(str(LIFE)) and name_of(value_range) not in SCALAR_RANGES:
            problems.append(f"property {name} has range {name_of(value_range)}, which the build can't turn into Swift")

    for cls in sorted(o.schema.subjects(LIFE.idPrefix, None), key=str):
        name = name_of(cls)
        shape = o.shape_of(cls)
        if shape is None:
            problems.append(f"{name} has instances but no shape")
            continue
        if o.shapes.value(shape, SH.closed) != Literal(True):
            problems.append(f"{name_of(shape)} must be sh:closed, or a misspelled field would pass")
        in_shape = o.shape_fields(cls)
        in_schema = {p for p in declared if o.has_property(cls, p)}
        for prop in sorted(in_schema - set(in_shape), key=str):
            problems.append(f"{name}.{name_of(prop)} is in the schema but not in its shape")
        for prop in sorted(set(in_shape) - in_schema, key=str):
            problems.append(f"{name}.{name_of(prop)} is in its shape but not declared for it in the schema")
        for prop, prop_shape in in_shape.items():
            limit = o.shapes.value(prop_shape, SH.datatype) or o.shapes.value(prop_shape, SH["class"])
            if limit is not None and limit != o.schema.value(prop, RDFS.range):
                problems.append(f"{name}.{name_of(prop)} is a {name_of(limit)} in its shape but not in the schema")

    for prop in sorted(set(o.data.predicates()) - declared - {RDF.type}, key=str):
        users = ", ".join(name_of(s) for s in sorted(o.data.subjects(prop, None), key=str)[:3])
        problems.append(f"'{name_of(prop)}' is not a property in the schema (used by {users})")
    return problems


def check_names(o: Ontology) -> list[str]:
    """Every instance is of a known class and named for it, and no two would share a Swift name."""
    problems = []
    prefixes = {c: str(p) for c, p in o.schema.subject_objects(LIFE.idPrefix)}
    if len(set(prefixes.values())) != len(prefixes):
        problems.append("two classes share an idPrefix")
    seen: dict[str, str] = {}
    for subject, cls in sorted(o.data.subject_objects(RDF.type), key=str):
        name = name_of(subject)
        if cls not in prefixes:
            problems.append(f"{name} has type {name_of(cls)}, which is not a class with instances")
            continue
        if not str(subject).startswith(str(LIFE)) or not re.fullmatch(rf"{prefixes[cls]}_[A-Z][A-Za-z0-9]*", name):
            problems.append(f"{name} must be named life:{prefixes[cls]}_<PascalCase>")
        if name.lower() in seen:
            problems.append(f"{name} and {seen[name.lower()]} differ only in case")
        seen[name.lower()] = name
    return problems


def check_shapes(o: Ontology) -> list[str]:
    """Runs SHACL.

    Without RDFS inference, on purpose: a range would type whatever a property points at, and then every sh:class
    would be true of anything.
    """
    _, results, _ = shacl_validate(o.data, shacl_graph=o.shapes, ont_graph=o.schema, inference="none", advanced=True)
    problems = set()
    for result in results.subjects(RDF.type, SH.ValidationResult):
        focus = name_of(results.value(result, SH.focusNode))
        path = results.value(result, SH.resultPath)
        value = results.value(result, SH.value)
        message = str(results.value(result, SH.resultMessage))
        where = f"{focus}.{name_of(path)}" if isinstance(path, URIRef) else focus
        shown = f" (got {name_of(value)})" if value is not None and name_of(value) != focus else ""
        problems.add(f"{where}: {message}{shown}")
    return sorted(problems)


def check_components(o: Ontology) -> list[str]:
    """Write-once state can only be written once, by one system, and what it locks matches it."""
    problems = []
    components = o.components()
    fields = {f.name: (c, f) for c in components for f in c.fields}
    concrete = {c.uri for c in o.definition_classes()}
    for c in components:
        if not c.fields:
            problems.append(f"component {c.name} has no properties")
        if c.write_once and c.is_input:
            problems.append(f"component {c.name} can't be both writeOnce and isInput")
        for f in c.fields:
            if f.keyed_by is not None and f.keyed_by not in concrete:
                problems.append(f"{c.name}.{f.name} is keyed by {name_of(f.keyed_by)}, which has no instances")
            if c.write_once and f.keyed_by is None:
                problems.append(f"{c.name} is writeOnce, so {f.name} must be keyedBy a definition class")
            if f.locked_by is None:
                continue
            owner, lock = fields.get(f.locked_by, (None, None))
            if owner is None or not owner.write_once:
                problems.append(f"{c.name}.{f.name} is lockedBy {f.locked_by}, which is not in a writeOnce component")
            elif c.write_once or c.is_input:
                problems.append(f"{c.name}.{f.name} can't be locked: {c.name} is not state a system changes")
            elif (lock.keyed_by, lock.range) != (f.keyed_by, f.range):
                problems.append(f"{c.name}.{f.name} and its lock {f.locked_by} hold different things")
    return problems


def check_systems(o: Ontology) -> list[str]:
    """Every component has someone to write it, and every system's file is there when it should be."""
    problems = []
    components = {c.uri: c for c in o.components()}
    writers: dict[URIRef, list[str]] = {c: [] for c in components}
    orders: dict[int, str] = {}
    for system in o.instances(LIFE.System):
        name = name_of(system)
        reads, writes = o.values(system, LIFE.readsComponent), o.values(system, LIFE.writesComponent)
        for component in reads + writes:
            if component not in components:
                problems.append(f"{name} names {name_of(component)}, which is not a component")
        for component in sorted(set(reads) & set(writes), key=str):
            problems.append(f"{name} lists {name_of(component)} as read and written; writing it includes reading it")
        for component in writes:
            if component in components:
                writers[component].append(name)

        order = o.value(system, LIFE.order)
        if order in orders:
            problems.append(f"{name} and {orders[order]} both have order {order}")
        orders[order] = name

        source = o.root / o.value(system, LIFE.sourcePath)
        active = o.value(system, LIFE.systemStatus) == "Active"
        contract = f"{name.split('_', 1)[1]}Contract"
        if active and not source.is_file():
            problems.append(f"{name} is Active but {o.value(system, LIFE.sourcePath)} doesn't exist")
        elif active and contract not in source.read_text(encoding="utf-8"):
            problems.append(f"{name} is Active but its file never uses {contract}")
        elif not active and source.exists():
            problems.append(f"{name} is Planned but {o.value(system, LIFE.sourcePath)} exists; make it Active")

    for uri, names in writers.items():
        component = components[uri]
        if component.is_input and names:
            problems.append(f"{component.name} is set by the app, so {', '.join(names)} can't write it")
        elif not component.is_input and not names:
            problems.append(f"no system writes {component.name}")
        elif component.write_once and len(names) > 1:
            problems.append(f"{component.name} is writeOnce, so only one system may write it, not {', '.join(names)}")
    return problems
