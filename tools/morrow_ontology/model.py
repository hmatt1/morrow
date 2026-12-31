"""Reads the ontology's schema, shapes and data, and answers questions about them."""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from rdflib import OWL, RDF, RDFS, SH, XSD, Graph, Literal, Namespace, URIRef
from rdflib.collection import Collection
from rdflib.term import Node

LIFE = Namespace("https://github.com/hmatt1/morrow/ontology#")

# What every data file names as its @context. The file is generated from the schema, for other JSON-LD tools. The build
# uses the schema itself, so a stale copy can't change what the data means.
CONTEXT_REFERENCE = "../context.jsonld"


def name_of(node: Node) -> str:
    return str(node).rsplit("#", 1)[-1]


def python_value(node: Node) -> Any:
    return node.toPython() if isinstance(node, Literal) else name_of(node)


class OntologyError(Exception):
    """The ontology can't be read far enough to check it."""


@dataclass(frozen=True)
class Field:
    """One property of a definition class, with the limits its shape sets."""

    name: str
    uri: URIRef
    range: URIRef
    comment: str
    required: bool
    many: bool
    choices: tuple[str, ...]
    build_only: bool


@dataclass(frozen=True)
class DefinitionClass:
    """A class with instances in ontology/data."""

    name: str
    uri: URIRef
    prefix: str
    comment: str
    fields: tuple[Field, ...]


@dataclass(frozen=True)
class ComponentField:
    name: str
    range: URIRef
    comment: str
    keyed_by: URIRef | None
    locked_by: str | None


@dataclass(frozen=True)
class Component:
    name: str
    uri: URIRef
    comment: str
    write_once: bool
    is_input: bool
    fields: tuple[ComponentField, ...]


@dataclass
class Ontology:
    root: Path
    schema: Graph
    shapes: Graph
    data: Graph
    load_problems: list[str] = field(default_factory=list)

    # ---- Schema ----

    def comment(self, node: Node) -> str:
        return str(self.schema.value(node, RDFS.comment) or "")

    def is_marked(self, node: Node, annotation: URIRef) -> bool:
        return self.schema.value(node, annotation) == Literal(True)

    def properties(self) -> list[URIRef]:
        found = set(self.schema.subjects(RDF.type, OWL.DatatypeProperty)) | set(self.schema.subjects(RDF.type, OWL.ObjectProperty))
        return sorted(found, key=str)

    def ancestors(self, cls: Node) -> set[Node]:
        """The class and everything it is a kind of."""
        return set(self.schema.transitive_objects(cls, RDFS.subClassOf))

    def descendants(self, cls: Node) -> set[Node]:
        """The class and every kind of it."""
        return set(self.schema.transitive_subjects(RDFS.subClassOf, cls))

    def domain(self, prop: Node) -> set[Node]:
        """The classes a property is declared on, with a union written out."""
        classes: set[Node] = set()
        for node in self.schema.objects(prop, RDFS.domain):
            union = self.schema.value(node, OWL.unionOf)
            classes |= set(Collection(self.schema, union)) if union else {node}
        return classes

    def has_property(self, cls: Node, prop: Node) -> bool:
        return bool(self.domain(prop) & self.ancestors(cls))

    def shape_of(self, cls: Node) -> Node | None:
        """The closed shape that lists a class's fields."""
        for shape in self.shapes.subjects(SH.targetClass, cls):
            if self.shapes.value(shape, SH.property):
                return shape
        return None

    def shape_fields(self, cls: Node) -> dict[URIRef, Node]:
        """The property shape for each field a class's shape lists."""
        shape = self.shape_of(cls)
        found: dict[URIRef, Node] = {}
        for prop_shape in self.shapes.objects(shape, SH.property) if shape else ():
            path = self.shapes.value(prop_shape, SH.path)
            if isinstance(path, URIRef):
                found[path] = prop_shape
        return found

    def concrete_classes(self) -> list[DefinitionClass]:
        """Every class with instances, in name order."""
        classes = []
        for cls in sorted(self.schema.subjects(LIFE.idPrefix, None), key=str):
            fields = []
            for path, prop_shape in sorted(self.shape_fields(cls).items(), key=lambda item: str(item[0])):
                choices = self.shapes.value(prop_shape, SH["in"])
                fields.append(
                    Field(
                        name=name_of(path),
                        uri=path,
                        range=self.schema.value(path, RDFS.range),
                        comment=self.comment(path),
                        required=int(self.shapes.value(prop_shape, SH.minCount) or 0) > 0,
                        many=self.shapes.value(prop_shape, SH.maxCount) is None,
                        choices=tuple(str(c) for c in Collection(self.shapes, choices)) if choices else (),
                        build_only=self.is_marked(path, LIFE.buildOnly),
                    )
                )
            classes.append(DefinitionClass(name_of(cls), cls, str(self.schema.value(cls, LIFE.idPrefix)), self.comment(cls), tuple(fields)))
        return classes

    def definition_classes(self) -> list[DefinitionClass]:
        return [c for c in self.concrete_classes() if c.uri != LIFE.System]

    def class_named(self, uri: Node) -> DefinitionClass:
        return next(c for c in self.concrete_classes() if c.uri == uri)

    def components(self) -> list[Component]:
        components = []
        for cls in sorted(self.descendants(LIFE.Component) - {LIFE.Component}, key=str):
            fields = []
            for prop in self.properties():
                if cls not in self.domain(prop):
                    continue
                lock = self.schema.value(prop, LIFE.lockedBy)
                fields.append(
                    ComponentField(
                        name=name_of(prop),
                        range=self.schema.value(prop, RDFS.range),
                        comment=self.comment(prop),
                        keyed_by=self.schema.value(prop, LIFE.keyedBy),
                        locked_by=name_of(lock) if lock else None,
                    )
                )
            components.append(
                Component(
                    name_of(cls),
                    cls,
                    self.comment(cls),
                    self.is_marked(cls, LIFE.writeOnce),
                    self.is_marked(cls, LIFE.isInput),
                    tuple(fields),
                )
            )
        return components

    # ---- Data ----

    def instances(self, cls: Node) -> list[URIRef]:
        """Every instance of a class or of any kind of it, in name order."""
        found = {s for kind in self.descendants(cls) for s in self.data.subjects(RDF.type, kind)}
        return sorted(found, key=str)

    def value(self, subject: Node, prop: Node) -> Any:
        """A property's one value: a Python value, or another instance's IRI."""
        node = self.data.value(subject, prop)
        return node.toPython() if isinstance(node, Literal) else node

    def values(self, subject: Node, prop: Node) -> list[Node]:
        return sorted(self.data.objects(subject, prop), key=str)

    def is_a(self, subject: Node, cls: Node) -> bool:
        return any(cls in self.ancestors(kind) for kind in self.data.objects(subject, RDF.type))


def data_context(schema: Graph) -> dict[str, Any]:
    """The JSON-LD context for the data files: what each key means and the type of its value."""
    context: dict[str, Any] = {"@vocab": str(LIFE), "life": str(LIFE), "xsd": str(XSD)}
    for prop in sorted(set(schema.subjects(RDF.type, OWL.ObjectProperty)), key=str):
        context[name_of(prop)] = {"@type": "@id"}
    for prop in sorted(set(schema.subjects(RDF.type, OWL.DatatypeProperty)), key=str):
        value_range = schema.value(prop, RDFS.range)
        if value_range is not None and value_range != XSD.string:
            context[name_of(prop)] = {"@type": f"xsd:{name_of(value_range)}"}
    return dict(sorted(context.items()))


def _reject_repeated_keys(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    keys = [key for key, _ in pairs]
    repeated = sorted({key for key in keys if keys.count(key) > 1})
    if repeated:
        raise OntologyError(f"the same key is written twice in one object: {', '.join(repeated)}")
    return dict(pairs)


def load(root: Path) -> Ontology:
    """Loads everything under root/ontology."""
    folder = root / "ontology"
    schema, shapes, data = Graph(), Graph(), Graph()
    for path in sorted((folder / "schema").glob("*.ttl")):
        schema.parse(path, format="turtle")
    for path in sorted((folder / "shapes").glob("*.ttl")):
        shapes.parse(path, format="turtle")

    context = data_context(schema)
    problems: list[str] = []
    declared_in: dict[str, str] = {}
    paths = sorted((folder / "data").glob("*.jsonld"))
    if not paths:
        raise OntologyError(f"no data files in {folder / 'data'}")
    for path in paths:
        try:
            document = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=_reject_repeated_keys)
        except (json.JSONDecodeError, OntologyError) as error:
            raise OntologyError(f"{path.name}: {error}") from error
        if set(document) != {"@context", "@graph"} or document["@context"] != CONTEXT_REFERENCE:
            raise OntologyError(f'{path.name}: must hold only "@context": "{CONTEXT_REFERENCE}" and "@graph"')
        for node in document["@graph"]:
            node_id = node.get("@id")
            if not node_id or not isinstance(node.get("@type"), str):
                problems.append(f"{path.name}: every entry needs an @id and one @type: {json.dumps(node)[:80]}")
            elif node_id in declared_in:
                problems.append(f"{node_id} is declared twice, in {declared_in[node_id]} and {path.name}")
            else:
                declared_in[node_id] = path.name
        data.parse(data=json.dumps({"@context": context, "@graph": document["@graph"]}), format="json-ld")
    return Ontology(root, schema, shapes, data, problems)
