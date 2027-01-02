"""Reads the ontology's schema, shapes and data, and answers questions about them.

`load(root)` gives an `Ontology`. Checks and generators are written against this and need no RDF.

What there can be, from the schema and shapes:

- `o.classes["ActionDefinition"]` is a `Class`: a definition, part, record or component that isn't abstract, or `System`. It has
  `name`, `root` ("Definition", "Part", "Record", "Component" or "System"), `comment` and `fields`, each a `Field`.
- `o.kinds_of("Test")` lists the classes that are some kind of a class, abstract or not: here every test.
- `Field.kind` says what a value is: "number" (with a `unit`), "text", "flag", "choice" (one of `choices`), "reference" (a
  name) or "nested" (a part or record written inside). `many` makes it a list and `keyed_by` a table.
- `o.components()`, `o.entities` and `o.units` are what a world is made of. `Component.fields[..].bound` says how a list is kept,
  and `stored_as` whether each of its records is an entity of its own.

What there is, from ontology/data, and from ontology/samples unless it is loaded without them:

- `o.all("InfluenceDefinition")` lists the entries of a class, or of every kind of an abstract one, in name order.
  `o.entry("Gene_EarGrowth")` is one of them. `o.systems()` lists the systems, which are their own contracts, in running order.
- An `Entry` is read like a dictionary: `influence["strength"]`. A reference is the other's name ("Gene_EarGrowth", or "Genome"
  for a component), a choice its name ("Linear"), a part another `Entry`, a list a tuple and a table a dictionary by name.
  A field that was left out gives its default, `()` for a list, and otherwise None. A field the class doesn't have is a KeyError.
  In which order a list was written means nothing. Whoever reads one gets it in the one order that the export has too (`as_told`).
- `entry.walk()` goes through an entry and every part inside it, however deep. `entry.label` says where it is, as in
  "Influence_TouchOnStress.scaledBy[0]", and `entry.cls.name` what it is.

`Reader` turns any other JSON into entries of the same classes under the same strict rules, for files that aren't definitions,
such as stories. It collects what is wrong in `problems`, each with its file, entry and field.

Rules: `o.rules["Game 4"]` is a `Rule` from ontology/rules.ttl. A check that holds one says so with `@enforces("Game 4")`, which also
ends its messages with the rule. A shape says it with life:enforces. `awaits` is for a rule whose check isn't written yet. A rule of a
group that says canBeLifted can be taken out of rules.ttl: then `o.is_lifted("Game 9")`, and what held it lets everything pass.

Directions: ontology/samples/directions has a folder for each way the game could go. `load(root, direction="hard-limit")` lays one over
the samples: what it declares takes the place of a sample with the same name. Its direction.json, if it has one, says which samples it
`removes`, which stories it `skips` and which rules it `lifts`, for that direction alone, and can sum itself up in `summary`. What only a
removed sample needs goes with it. It is data and nothing else.

Modules: a folder of ontology/schema that nothing outside it names can be left out, with what belongs to it in the other folders.
Population is one. What it says of a class of another folder, such as that its own entities have a component too, it says in its own
files. `o.folder_of("Cohort")` is the folder a class or a system is in.
"""

from __future__ import annotations

import functools
import hashlib
import json
import math
import re
from collections.abc import Callable, Iterable, Iterator, Mapping
from dataclasses import dataclass, field, replace
from pathlib import Path
from types import MappingProxyType
from typing import Any

from rdflib import OWL, RDF, RDFS, SH, XSD, Graph, Literal, Namespace, URIRef
from rdflib.collection import Collection
from rdflib.term import Node

LIFE = Namespace("https://github.com/hmatt1/morrow/ontology#")

# What every data file names as its @context, from the folder it is in. The file is generated from the schema, for other JSON-LD
# tools. The build uses the schema itself, so a stale copy can't change what the data means.
CONTEXT = "context.jsonld"

# The folder in ontology/ with everything that is there only to try things out.
SAMPLES = "samples"
# The folder in that with a folder for each direction the game could go.
DIRECTIONS = "directions"
# What was released, each with a print of what it was then: cores by their names, and the rules by their version.
RELEASED = "released.txt"
# What a direction leaves out, in its folder.
MANIFEST = "direction.json"

# The folders of ontology/schema that can be left out, because nothing outside them names anything in them.
MODULES = ("population",)

# The roots whose classes have fields.
ROOTS = ("Definition", "Part", "Record", "Component", "System")
BOUNDS = ("keepsAtMost", "keepsHours", "replacedEachStep", "untilEnded", "keptForGood")
LARGEST_INTEGER = 2**63 - 1


class OntologyError(Exception):
    """The ontology can't be read far enough to check it."""


def name_of(node: Node) -> str:
    return str(node).rsplit("#", 1)[-1]


def label_of(node: Node) -> str:
    """Where something is written, from the IRI of an entry or a part: Influence_A/scaledBy/0002 is Influence_A.scaledBy[2]."""
    return re.sub(r"/(\d+)", lambda index: f"[{int(index[1])}]", name_of(node)).replace("/", ".")


@functools.lru_cache(maxsize=50_000)
def related_classes(schema: Graph, cls: Node, above: bool) -> frozenset[Node]:
    """A class with everything it is a kind of, or every kind of it. Nothing changes a schema once it is read, so each is asked once."""
    return frozenset(schema.transitive_objects(cls, RDFS.subClassOf) if above else schema.transitive_subjects(RDFS.subClassOf, cls))


def once[**P, T](work: Callable[P, T]) -> Callable[P, T]:
    """Works something out once for each ontology and for what is asked of it. It must go by nothing but what was read, and nobody may
    change what it gives. While entries are still being read, each new one has everything asked again."""

    @functools.wraps(work)
    def known(*about: P.args, **more: P.kwargs) -> T:
        o: Any = about[0]
        if o._known_of != len(o.entries):
            o._known.clear()
            o._known_of = len(o.entries)
        asked = (work, *about[1:], *more.items()) if more else (work, *about[1:])
        if (answer := o._known.get(asked, REFUSED)) is REFUSED:
            answer = o._known[asked] = work(*about, **more)
        return answer

    return known


def expand(written: object) -> URIRef | None:
    """The full id for `life:Name` or its long spelling, and None for anything else."""
    if not isinstance(written, str):
        return None
    name = written.removeprefix("life:") if written.startswith("life:") else written.removeprefix(str(LIFE))
    return LIFE[name] if name != written and re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", name) else None


# ---- Rules ----


@dataclass(frozen=True)
class Rule:
    label: str  # such as "Game 4"
    uri: URIRef
    group: str
    number: int
    statement: str
    why: str | None
    enforced_by: tuple[str, ...]


@dataclass(frozen=True)
class RuleGroup:
    label: str
    title: str
    number: int
    statement: str | None
    uri: URIRef
    can_be_lifted: bool  # whether a rule of it may be taken out, so that what held it lets everything pass


@dataclass(frozen=True)
class Enforcer:
    """Something in the build that holds a rule, or that still has to be written."""

    name: str
    rule: str
    by: str
    awaited: bool = False


# Filled as the modules with checks are imported. Shapes are found in the shapes themselves.
ENFORCERS: list[Enforcer] = []

type Check = Callable[[Ontology], list[str]]
# A check of the whole ontology, or of one story in it. Either gives what is wrong.
type Enforced = Callable[..., Iterable[str]]


class Outdated(str):
    """Something a story says that today's numbers don't bear out, with the numbers it rests on. Tuning is free, so the build reports it
    and goes on."""


def with_rule(problem: str, rule: str) -> str:
    """The same problem with the rule it breaks. What is only Outdated stays so."""
    return type(problem)(f"{problem} (rule: {rule})")


def enforces(rule: str, by: str = "Check") -> Callable[[Enforced], Callable[..., list[str]]]:
    """Marks a check as what holds a rule, and ends each of its messages with that rule. Without the rule it finds nothing wrong."""

    def mark(check: Enforced) -> Callable[..., list[str]]:
        ENFORCERS.append(Enforcer(check.__name__, rule, by))

        @functools.wraps(check)
        def checked(o: Ontology, *about: Any) -> list[str]:
            return [] if o.is_lifted(rule) else [with_rule(problem, rule) for problem in check(o, *about)]

        return checked

    return mark


def awaits(rule: str, by: str) -> None:
    """Says that what will hold a rule isn't written yet, so the build reports it as open instead of failing."""
    ENFORCERS.append(Enforcer("", rule, by, awaited=True))


# ---- What there can be ----


@dataclass(frozen=True)
class Unit:
    name: str
    comment: str
    lowest: float | None
    highest: float | None
    not_zero: bool

    def refuses(self, number: float) -> str | None:
        """Why a number can't be one of these, or None when it can."""
        if self.lowest is not None and number < self.lowest:
            return f"is {number:g}, but {self.name} is never below {self.lowest:g}"
        if self.highest is not None and number > self.highest:
            return f"is {number:g}, but {self.name} is never above {self.highest:g}"
        if self.not_zero and number == 0:
            return f"is 0, but {self.name} never is, because it would do nothing"
        return None


@dataclass(frozen=True)
class Bound:
    """How a component's list is kept from growing: `how` is one of BOUNDS."""

    how: str
    limit: str | None  # the field of the world's rules with the number, for keepsAtMost and keepsHours
    forgets_lowest: tuple[str, ...]
    never_forgets: str | None  # what a record must be about to be kept whatever the limit


@dataclass(frozen=True)
class Field:
    """One property of a class, with what its shape and annotations say about it."""

    name: str
    uri: URIRef
    kind: str
    range: str
    comment: str
    required: bool
    many: bool
    choices: tuple[str, ...]
    default: Any
    unit: Unit | None
    more_means: str | None
    # Only on components
    optional: bool
    keyed_by: str | None
    locked_by: str | None
    identified_by: tuple[str, ...]
    bound: Bound | None
    stored_as: str | None  # one of the names in Storage, for whatever holds records
    stored_because: str | None


@dataclass(frozen=True)
class Class:
    """A class that isn't abstract, whose instances have fields."""

    name: str
    uri: URIRef
    root: str
    comment: str
    prefix: str | None
    recognized_by: str | None
    fields: dict[str, Field]


@dataclass(frozen=True)
class Component(Class):
    owned_by: tuple[str, ...]
    write_once: bool
    writers_because: str | None  # every reason there is, one after another
    also_written_by: str | None
    sets_aside: bool = False  # whether what runs for its owner one at a time skips whoever has a value in it


@dataclass(frozen=True)
class EntityClass:
    name: str
    comment: str
    kind: str | None  # the definition class that says what kind of thing one is
    elsewhere: bool = False  # whether it stands for someone in another world


# ---- What there is ----


@dataclass(frozen=True, eq=False)
class Entry:
    """One definition or system, or a part or record inside one."""

    cls: Class
    uri: URIRef
    values: Mapping[str, Any]

    @functools.cached_property
    def name(self) -> str:
        return name_of(self.uri)

    @functools.cached_property
    def label(self) -> str:
        return label_of(self.uri)

    @functools.cached_property
    def print(self) -> str:
        """A fingerprint of all it says, wherever that is written."""

        def told(value: Any) -> Any:
            if isinstance(value, Entry):
                return value.print
            return [told(item) for item in value] if isinstance(value, tuple) else (type(value).__name__, value)

        said = [(name, told(value)) for name, value in sorted(self.values.items())]
        return hashlib.sha256(repr((self.cls.name, said)).encode()).hexdigest()

    def __getitem__(self, name: str) -> Any:
        described = self.cls.fields[name]
        if name in self.values:
            return self.values[name]
        return () if described.many else described.default

    def get(self, name: str) -> Any:
        """Like entry[name], but None when the class has no such field. For going through parts of different classes."""
        return self[name] if name in self.cls.fields else None

    def walk(self) -> Iterator[Entry]:
        """This, and every part or record inside it."""
        return iter(self._inside)

    @functools.cached_property
    def _inside(self) -> tuple[Entry, ...]:
        values = (item for value in self.values.values() for item in (value if isinstance(value, tuple) else (value,)))
        return self, *(part for item in values if isinstance(item, Entry) for part in item._inside)


# The last vocabulary that was worked out, by its schema and shapes. Nothing changes a graph, a class or a unit once it is read.
VOCABULARIES: dict[tuple[Graph, Graph], tuple[dict[str, Unit], dict[str, Class], dict[str, EntityClass]]] = {}


# The triples of an entry and everything in it, by whom each is about.
type Said = dict[Node, list[tuple[Node, Node, Node]]]


class Notes:
    """Takes down triples as a graph would. A graph that can be asked takes far longer to fill."""

    def __init__(self) -> None:
        self.said: Said = {}

    def add(self, triple: tuple[Node, Node, Node]) -> None:
        self.said.setdefault(triple[0], []).append(triple)


# Entries that could be read, by the schema and shapes they were read by and all that is written of each. Nobody can change one, so whoever
# reads the same gets the same. The ones nobody asked for in a long time are forgotten.
ENTRIES: dict[tuple[Graph, Graph, str], tuple[Entry, Said]] = {}
MOST_ENTRIES = 3000


@dataclass(frozen=True)
class LeftOut:
    """What a direction leaves out, for itself alone."""

    removes: frozenset[str] = frozenset()  # samples
    skips: frozenset[str] = frozenset()  # stories
    lifts: frozenset[str] = frozenset()  # rules, such as "Game 8"


@dataclass
class Ontology:
    root: Path
    schema: Graph
    shapes: Graph
    said: Said = field(default_factory=dict, repr=False)  # every triple of the data
    units: dict[str, Unit] = field(default_factory=dict)
    classes: dict[str, Class] = field(default_factory=dict)
    entities: dict[str, EntityClass] = field(default_factory=dict)
    entries: dict[str, Entry] = field(default_factory=dict)
    files: dict[str, str] = field(default_factory=dict)  # the file each entry is in, from ontology/
    folders: dict[str, str] = field(default_factory=dict)  # the folder of ontology/schema each class is declared in
    rules: dict[str, Rule] = field(default_factory=dict)
    rule_groups: dict[str, RuleGroup] = field(default_factory=dict)
    rule_facts: Graph = field(default_factory=Graph)
    retired: tuple[str, ...] = ()
    released: dict[str, str] = field(default_factory=dict)  # each core that was released, with a print of its regions
    direction: str | None = None  # which of samples/directions is laid over the samples
    without: LeftOut = field(default_factory=LeftOut)  # what that direction leaves out
    written: str = ""  # a fingerprint of all its files but the stories: the same one is the same ontology
    load_problems: list[str] = field(default_factory=list)
    _listed: dict[str, tuple[int, list[Entry]]] = field(
        default_factory=dict, repr=False
    )  # by class: how many entries there were, and its own
    _known: dict[tuple[Any, ...], Any] = field(default_factory=dict, repr=False)  # see `once`
    _known_of: int = field(default=-1, repr=False)  # how many entries there were then

    def __post_init__(self) -> None:
        # Working out the classes takes longer than anything else here, and the same schema and shapes always give the same.
        known = VOCABULARIES.get((self.schema, self.shapes))
        if known:
            self.units, self.classes, self.entities = known
            return
        self.units = {name_of(u): self._unit(u) for u in sorted(self.schema.subjects(RDF.type, LIFE.Unit), key=str)}
        for root in ROOTS:
            for uri in self.leaves(LIFE[root]):
                self.classes[name_of(uri)] = self._class(uri, root)
        for uri in self.leaves(LIFE.Entity):
            kind = self.schema.value(uri, LIFE.kindDefinedBy)
            self.entities[name_of(uri)] = EntityClass(
                name_of(uri), self.comment(uri), name_of(kind) if kind else None, self.is_marked(uri, LIFE.livesElsewhere)
            )
        VOCABULARIES.clear()
        VOCABULARIES[self.schema, self.shapes] = self.units, self.classes, self.entities

    @functools.cached_property
    def data(self) -> Graph:
        """The data as a graph."""
        graph = Graph()
        for triple in (triple for triples in self.said.values() for triple in triples):
            graph.add(triple)
        return graph

    # ---- Asking about classes and entries ----

    @once
    def kinds_of(self, name: str) -> list[Class]:
        """Every class with fields that is a kind of this one, itself included, in name order."""
        return [self.classes[name_of(uri)] for uri in self.leaves(LIFE[name]) if name_of(uri) in self.classes]

    @once
    def is_kind_of(self, name: str, ancestor: str) -> bool:
        """Whether an entry, by its name, is of this class or a kind of it."""
        entry = self.entries.get(name)
        return entry is not None and LIFE[ancestor] in self.ancestors(entry.cls.uri)

    def of_root(self, root: str) -> list[Class]:
        return [c for c in self.classes.values() if c.root == root]

    def components(self) -> list[Component]:
        return [c for c in self.classes.values() if isinstance(c, Component)]

    def all(self, class_name: str) -> list[Entry]:
        # Nothing is ever changed or taken out of what is read, so as long as there are as many of them the answer is the same.
        known = self._listed.get(class_name)
        if known is None or known[0] != len(self.entries):
            names = {c.name for c in self.kinds_of(class_name)}
            found = sorted((e for e in self.entries.values() if e.cls.name in names), key=lambda e: e.name)
            known = self._listed[class_name] = len(self.entries), found
        return list(known[1])

    def entry(self, name: str) -> Entry:
        return self.entries[name]

    def is_sample(self, name: str) -> bool:
        return self.files.get(name, "").startswith(f"{SAMPLES}/")

    def folder_of(self, name: str) -> str:
        """The folder of ontology/schema a class is declared in, or that of ontology/data a system is in."""
        return self.folders.get(name) or self.files.get(name, "//").split("/")[1]

    def in_module(self, name: str) -> bool:
        """Whether a class or a system is in a folder that can be left out."""
        return self.folder_of(name) in MODULES

    def systems(self) -> list[Entry]:
        return sorted(self.all("System"), key=lambda s: s["order"])

    # ---- Asking about rules ----

    def rule_label(self, uri: Node) -> str:
        """What a rule is called, whether or not it is there: life:Game9 is Game 9."""
        name = name_of(uri)
        group = next((g for g in self.rule_groups.values() if re.fullmatch(rf"{name_of(g.uri)}\d+", name)), None)
        return f"{group.label} {name.removeprefix(name_of(group.uri))}" if group else name

    def is_lifted(self, label: str) -> bool:
        """Whether a rule doesn't hold: it was taken out of rules.ttl, or the direction lifts it, from a group whose rules can be."""
        group = self.rule_groups.get(label.rsplit(" ", 1)[0])
        return label not in self.holding() and group is not None and group.can_be_lifted

    def holding(self) -> frozenset[str]:
        """The rules that hold here."""
        return frozenset(self.rules) - self.without.lifts

    # ---- Reading the schema ----

    def comment(self, node: Node) -> str:
        return str(self.schema.value(node, RDFS.comment) or "")

    def is_marked(self, node: Node, annotation: URIRef) -> bool:
        return self.schema.value(node, annotation) == Literal(True)

    def _said(self, node: Node, annotation: URIRef) -> str | None:
        value = self.schema.value(node, annotation)
        return None if value is None else name_of(value) if isinstance(value, URIRef) else str(value)

    def _number(self, node: Node, annotation: URIRef) -> float | None:
        value = self.schema.value(node, annotation)
        return None if value is None else float(value)

    def properties(self) -> list[URIRef]:
        found = set(self.schema.subjects(RDF.type, OWL.DatatypeProperty)) | set(self.schema.subjects(RDF.type, OWL.ObjectProperty))
        return sorted(found, key=str)

    def ancestors(self, cls: Node) -> frozenset[Node]:
        """The class and everything it is a kind of."""
        return related_classes(self.schema, cls, above=True)

    def descendants(self, cls: Node) -> frozenset[Node]:
        """The class and every kind of it."""
        return related_classes(self.schema, cls, above=False)

    def leaves(self, cls: Node) -> list[URIRef]:
        """The kinds of a class that have no kinds of their own, in name order. The others are abstract."""
        return sorted((c for c in self.descendants(cls) if self.schema.value(None, RDFS.subClassOf, c, any=True) is None), key=str)

    def domain(self, prop: Node) -> set[Node]:
        """The classes a property is declared on, with a union written out."""
        classes: set[Node] = set()
        for node in self.schema.objects(prop, RDFS.domain):
            union = self.schema.value(node, OWL.unionOf)
            classes |= set(Collection(self.schema, union)) if union else {node}
        return classes

    def field_shapes(self, cls: Node) -> list[Node]:
        """The shapes that list a class's fields. There should be exactly one: the others are rules about several fields."""
        shapes = self.shapes.subjects(SH.targetClass, cls)
        return [s for s in shapes if any(isinstance(self.shapes.value(p, SH.path), URIRef) for p in self.shapes.objects(s, SH.property))]

    def shape_fields(self, cls: Node) -> dict[URIRef, Node]:
        """The property shape for each field a class's shape lists."""
        found: dict[URIRef, Node] = {}
        for shape in self.field_shapes(cls):
            for prop_shape in self.shapes.objects(shape, SH.property):
                path = self.shapes.value(prop_shape, SH.path)
                if isinstance(path, URIRef):
                    found[path] = prop_shape
        return found

    def choices(self, listed: Node | None) -> tuple[str, ...]:
        """The names in a list of choices, and none for any other range."""
        names = self.schema.value(listed, OWL.oneOf) if listed is not None else None
        return tuple(str(name) for name in Collection(self.schema, names)) if names is not None else ()

    def shape_enforcers(self) -> list[Enforcer]:
        """The shapes that say which rule they hold."""
        named = self.shapes.subject_objects(LIFE.enforces)
        return sorted((Enforcer(name_of(shape), self.rule_label(rule), "Shape") for shape, rule in named), key=str)

    def _unit(self, uri: Node) -> Unit:
        lowest, highest = self._number(uri, LIFE.lowest), self._number(uri, LIFE.highest)
        return Unit(name_of(uri), self.comment(uri), lowest, highest, self.is_marked(uri, LIFE.notZero))

    def _class(self, uri: URIRef, root: str) -> Class:
        in_shape = self.shape_fields(uri)
        ancestors = self.ancestors(uri)
        fields = {name_of(p): self._field(p, root, in_shape.get(p)) for p in self.properties() if self.domain(p) & ancestors}
        shared = (name_of(uri), uri, root, self.comment(uri), self._said(uri, LIFE.idPrefix), self._said(uri, LIFE.recognizedBy), fields)
        if root != "Component":
            return Class(*shared)
        return Component(
            *shared,
            owned_by=tuple(sorted(name_of(owner) for owner in self.schema.objects(uri, LIFE.ownedBy))),
            write_once=self.is_marked(uri, LIFE.writeOnce),
            writers_because=" ".join(sorted(map(str, self.schema.objects(uri, LIFE.writersBecause)))) or None,
            also_written_by=self._said(uri, LIFE.alsoWrittenBy),
            sets_aside=self.is_marked(uri, LIFE.setsAside),
        )

    def _field(self, prop: URIRef, root: str, prop_shape: Node | None) -> Field:
        value_range = self.schema.value(prop, RDFS.range)
        choices = self.choices(value_range)
        default = self.schema.value(prop, LIFE.defaultsTo)
        identity = self.schema.value(prop, LIFE.identifiedBy)
        bound = self._bound(prop)
        in_component = root == "Component"
        return Field(
            name=name_of(prop),
            uri=prop,
            kind=self._kind(prop, value_range, choices),
            range=name_of(value_range) if value_range is not None else "",
            comment=self.comment(prop),
            required=prop_shape is not None and int(self.shapes.value(prop_shape, SH.minCount) or 0) > 0,
            # A field missing from its shape is reported later. Until then its value is taken as it is.
            many=bound is not None if in_component else prop_shape is None or self.shapes.value(prop_shape, SH.maxCount) is None,
            choices=choices,
            default=float(default)
            if default is not None and value_range == XSD.double
            else default.toPython()
            if default is not None
            else None,
            unit=self.units.get(self._said(prop, LIFE.unit) or ""),
            more_means=self._said(prop, LIFE.moreMeans),
            optional=in_component and self.is_marked(prop, LIFE.optional),
            keyed_by=self._said(prop, LIFE.keyedBy),
            locked_by=self._said(prop, LIFE.lockedBy),
            identified_by=tuple(name_of(p) for p in Collection(self.schema, identity)) if identity is not None else (),
            bound=bound,
            stored_as=self._said(prop, LIFE.storedAs),
            stored_because=self._said(prop, LIFE.storedBecause),
        )

    def _kind(self, prop: URIRef, value_range: Node | None, choices: tuple[str, ...]) -> str:
        if choices:
            return "choice"
        if value_range in (XSD.integer, XSD.double):
            return "number"
        if value_range == XSD.boolean:
            return "flag"
        if value_range == XSD.string:
            return "text"
        holds = value_range is not None and {LIFE.Part, LIFE.Record} & self.ancestors(value_range)
        return "nested" if holds else "reference"

    def _bound(self, prop: URIRef) -> Bound | None:
        how = next((b for b in BOUNDS if self.schema.value(prop, LIFE[b]) is not None), None)
        if how is None:
            return None
        limit = self._said(prop, LIFE[how]) if how in ("keepsAtMost", "keepsHours") else None
        matters = self.schema.value(prop, LIFE.forgetsLowest)
        lowest = tuple(name_of(p) for p in Collection(self.schema, matters)) if matters is not None else ()
        return Bound(how, limit, lowest, self._said(prop, LIFE.neverForgets))


# ---- Reading JSON ----


class JsonObject(dict):
    """A JSON object that remembers which keys were written twice, which a plain one silently forgets."""

    repeated: tuple[str, ...] = ()


class WrittenTwice(JsonObject):
    """One in which a key was written twice. It never looks like one in which that wasn't."""

    def __repr__(self) -> str:
        return f"{super().__repr__()} with {self.repeated} twice"


def parse_json(text: str) -> Any:
    def keep(pairs: list[tuple[str, Any]]) -> JsonObject:
        node = JsonObject(pairs)
        if len(node) < len(pairs):
            keys = [key for key, _ in pairs]
            node = WrittenTwice(pairs)
            node.repeated = tuple(sorted({key for key in keys if keys.count(key) > 1}))
        return node

    return json.loads(text, object_pairs_hook=keep)


@functools.lru_cache(maxsize=128)
def parse_entries(written: bytes) -> tuple[Any, tuple[str, ...]]:
    """What a data file holds, and each of its entries as text. Nobody changes either."""
    document = parse_json(written.decode("utf-8"))
    nodes = document.get("@graph") if isinstance(document, JsonObject) else None
    return document, tuple(map(repr, nodes)) if isinstance(nodes, list) else ()


def shown(value: object) -> str:
    text = json.dumps(value)
    return text if len(text) <= 60 else f"{text[:57]}..."


# Stands for a value that was refused, since None is what JSON's null is read as.
REFUSED = object()


class Reader:
    """Reads the JSON of one file into entries, and into a graph for the shapes to check.

    Nothing is converted or guessed: a value of the wrong type is a problem, not something to make the best of. `file` is its path
    from ontology/, which is also what its @context is found from.
    """

    def __init__(self, ontology: Ontology, file: str) -> None:
        self.o = ontology
        self.file = file
        self.context = "../" * file.count("/") + CONTEXT
        self.graph: Graph | Notes = Graph()
        self.problems: list[str] = []
        self.left_out: frozenset[str] = frozenset()  # what a direction removes or has its own of, so that the one in this file isn't read

    def note(self, where: str, problem: str) -> None:
        self.problems.append(f"{self.file}: {where} {problem}")

    def read_definitions(self, written: bytes) -> list[Entry]:
        """Every entry of a data file."""
        try:
            document, texts = parse_entries(written)
        except (ValueError, RecursionError) as error:
            raise OntologyError(f"{self.file}: this isn't valid JSON: {error}") from error
        in_form = isinstance(document, JsonObject) and set(document) == {"@context", "@graph"} and not document.repeated
        if not in_form or document["@context"] != self.context or not isinstance(document["@graph"], list) or not document["@graph"]:
            raise OntologyError(f'{self.file}: must hold only "@context": "{self.context}" and "@graph" with a list of entries')
        nodes = enumerate(zip(document["@graph"], texts))
        read = [self.read_once(node, text, f"@graph[{index}]") for index, (node, text) in nodes if not self.is_left_out(node)]
        return [entry for entry in read if entry is not None]

    def read_once(self, node: object, text: str, where: str) -> Entry | None:
        """An entry of a data file, in the one order its lists have. What was read before with nothing wrong is the same again."""
        written = self.o.schema, self.o.shapes, text
        if (known := ENTRIES.pop(written, None)) is not None:
            ENTRIES[written] = known
        else:
            notes, before = Notes(), len(self.problems)
            self.graph = notes
            if (entry := self.read_definition(node, where)) is None:
                return None
            known = put_in_order(self.o, entry), notes.said
            if len(self.problems) == before:
                ENTRIES[written] = known
                if len(ENTRIES) > MOST_ENTRIES:
                    del ENTRIES[next(iter(ENTRIES))]
        for about, triples in known[1].items():
            self.o.said.setdefault(about, []).extend(triples)
        return known[0]

    def is_left_out(self, node: object) -> bool:
        uri = expand(node.get("@id")) if isinstance(node, JsonObject) else None
        return uri is not None and name_of(uri) in self.left_out

    def read_definition(self, node: object, where: str) -> Entry | None:
        if not isinstance(node, JsonObject):
            return self.note(where, f"must be an object, not {shown(node)}")
        uri, cls = expand(node.get("@id")), self.o.classes.get(node["@type"]) if isinstance(node.get("@type"), str) else None
        if uri is None:
            return self.note(where, f"needs an @id written life:Name, not {shown(node.get('@id'))}")
        if cls is None or cls.root not in ("Definition", "System"):
            problem = f"has @type {shown(node.get('@type'))}, but only definitions and systems are written in data"
            return self.note(name_of(uri), with_rule(problem, "Ontology 6"))
        return self.read_object(cls, node, uri, name_of(uri), ("@id", "@type"))

    def read_object(self, cls: Class, node: JsonObject, uri: URIRef, where: str, keywords: tuple[str, ...] = ()) -> Entry:
        """One object whose class is known. Missing fields are left for the shapes to find."""
        self.graph.add((uri, RDF.type, cls.uri))
        for key in node.repeated:
            self.note(f"{where}.{key}", "is written twice")
        values = {}
        for key, written in node.items():
            described = cls.fields.get(key)
            if key.startswith("@"):
                if key not in keywords:
                    self.note(f"{where}.{key}", "isn't allowed here: only an entry has an @id and @type, and only a file a @context")
            elif described is None:
                self.note(f"{where}.{key}", f"is not a field of {cls.name}")
            else:
                value = self.read_field(described, written, uri, f"{where}.{key}")
                if value is not REFUSED:
                    values[key] = value
        return Entry(cls, uri, MappingProxyType(values))

    def read_field(self, f: Field, written: object, subject: URIRef, where: str) -> Any:
        if written is None:
            return self.refuse(where, "is null: leave the field out instead")
        if f.keyed_by is not None:
            return self.read_table(f, written, subject, where)
        if not isinstance(written, list):
            value = self.read_value(f, written, subject, URIRef(f"{subject}/{f.name}" + ("/0000" if f.many else "")), where)
            return (value,) if f.many and value is not REFUSED else value
        if not written:
            return self.refuse(where, "is an empty list: leave the field out instead")
        if not f.many:
            return self.refuse(where, "holds one value, not a list")
        places = [(item, URIRef(f"{subject}/{f.name}/{index:04}"), f"{where}[{index}]") for index, item in enumerate(written)]
        values = [self.read_value(f, item, subject, uri, place) for item, uri, place in places]
        for index, value in enumerate(values):
            if isinstance(value, str) and value in values[:index]:
                self.note(f"{where}[{index}]", f"names {value} a second time")
        return tuple(value for value in values if value is not REFUSED)

    def read_table(self, f: Field, written: object, subject: URIRef, where: str) -> Any:
        """A component's table: an object with the names of definitions as its keys. It has no triples, and no shape."""
        if not isinstance(written, JsonObject) or not written:
            return self.refuse(where, f"must be an object with a value for each {f.keyed_by}")
        for key in written.repeated:
            self.note(f"{where}.{key}", "is written twice")
        table = {}
        for key, item in written.items():
            uri = expand(key)
            if uri is None or not self.o.is_kind_of(name_of(uri), f.keyed_by):
                self.note(f"{where}.{key}", f"is not the name of a {f.keyed_by}")
            elif name_of(uri) in table:
                self.note(f"{where}.{key}", "is written twice")
            else:
                table[name_of(uri)] = self.read_value(f, item, None, LIFE[f"{name_of(subject)}/{f.name}/{name_of(uri)}"], f"{where}.{key}")
        return {key: value for key, value in table.items() if value is not REFUSED}

    def read_value(self, f: Field, written: object, subject: URIRef | None, inside: URIRef, where: str) -> Any:
        """One value of a field. `inside` is the id a part gets here."""
        if written is None:
            return self.refuse(where, "is null: leave it out instead")
        value, node = getattr(self, f"_read_{f.kind}")(f, written, inside, where)
        if value is not REFUSED and subject is not None:
            self.graph.add((subject, f.uri, node))
        return value

    def refuse(self, where: str, problem: str) -> Any:
        self.note(where, problem)
        return REFUSED

    def _read_number(self, f: Field, written: object, inside: URIRef, where: str) -> tuple[Any, Node | None]:
        # Not isinstance: to Python, true is an integer.
        if type(written) is not int and (type(written) is not float or f.range == "integer"):
            wanted = "a whole number" if f.range == "integer" else "a number"
            return self.refuse(where, f"must be {wanted}, not {shown(written)}"), None
        if not math.isfinite(written) if type(written) is float else abs(written) > LARGEST_INTEGER:
            return self.refuse(where, "is too large, or not a number at all"), None
        problem = f.unit.refuses(written) if f.unit else None
        if problem:
            return self.refuse(where, problem), None
        value = written if f.range == "integer" else float(written)
        return value, Literal(value)

    def _read_flag(self, f: Field, written: object, inside: URIRef, where: str) -> tuple[Any, Node | None]:
        if type(written) is not bool:
            return self.refuse(where, f"must be true or false, not {shown(written)}"), None
        return written, Literal(written)

    def _read_text(self, f: Field, written: object, inside: URIRef, where: str) -> tuple[Any, Node | None]:
        if not isinstance(written, str):
            return self.refuse(where, f"must be text, not {shown(written)}"), None
        return written, Literal(written)

    def _read_choice(self, f: Field, written: object, inside: URIRef, where: str) -> tuple[Any, Node | None]:
        if not isinstance(written, str) or written not in f.choices:
            return self.refuse(where, f"must be one of {', '.join(f.choices)}, not {shown(written)}"), None
        return written, Literal(written, datatype=LIFE[f.range])

    def _read_reference(self, f: Field, written: object, inside: URIRef, where: str) -> tuple[Any, Node | None]:
        if isinstance(written, dict):
            return self.refuse(where, f"must name a {f.range}, not hold one"), None
        uri = expand(written)
        if uri is None:
            return self.refuse(where, f"must name a {f.range}, written life:Name, not {shown(written)}"), None
        return name_of(uri), uri

    def _read_nested(self, f: Field, written: object, inside: URIRef, where: str) -> tuple[Any, Node | None]:
        """A part or record. Where a field takes several classes, the one key that only one of them has says which it is."""
        if not isinstance(written, JsonObject):
            return self.refuse(where, f"must be an object with the fields of a {f.range}, not {shown(written)}"), None
        options = self.o.kinds_of(f.range)
        if len(options) > 1:
            keys = [c.recognized_by for c in options if c.recognized_by]
            options = [c for c in options if c.recognized_by in written]
            if len(options) != 1:
                found = " and ".join(c.recognized_by for c in options) if options else "none"
                return self.refuse(where, f"must have exactly one of {', '.join(keys)}, but has {found}"), None
        return self.read_object(options[0], written, inside, where), inside


# ---- One order ----


def identified(name: str | None) -> str | None:
    """A name as it is written in the data."""
    return None if name is None else f"life:{name}"


def as_told(o: Ontology, entry: Entry, **instead: Any) -> dict[str, Any]:
    """An entry or a part as the export has it: every field, whether it was written or not, and its `kind` where it could be of several
    classes. What is given `instead` takes the place of a field."""

    def one(f: Field, value: Any) -> Any:
        if f.kind == "nested" and value is not None:
            return ({"kind": value.cls.name} if len(o.kinds_of(f.range)) > 1 else {}) | as_told(o, value)
        return identified(value) if f.kind == "reference" else value

    found = {}
    for name, f in entry.cls.fields.items():
        value = instead.get(name, entry[name])
        found[name] = [one(f, item) for item in value] if f.many else one(f, value)
    return found


def text_of(told: Any) -> str:
    return json.dumps(told, sort_keys=True, ensure_ascii=False)


def put_in_order(o: Ontology, entry: Entry) -> Entry:
    """A definition with every list in the one order there is: by what each item is in the export, as text, letter by letter. Two that
    live the same life go through it in that order, and so they multiply, draw and give ids alike."""
    values = {}
    for name, value in entry.values.items():
        f = entry.cls.fields[name]
        if isinstance(value, tuple):
            value = tuple(put_in_order(o, item) if isinstance(item, Entry) else item for item in value)
        elif isinstance(value, Entry):
            value = put_in_order(o, value)
        if f.many and len(value) > 1:
            keys = [text_of(as_told(o, item)) if isinstance(item, Entry) else str(item) for item in value]
            if f.kind == "nested" and len(o.kinds_of(f.range)) > 1:
                keys = [text_of({"kind": item.cls.name, **as_told(o, item)}) for item in value]
            value = tuple(item for _, item in sorted(zip(keys, value), key=lambda pair: pair[0]))
        values[name] = value
    return Entry(entry.cls, entry.uri, MappingProxyType(values))


# ---- Loading ----


def data_context(schema: Graph) -> dict[str, Any]:
    """The JSON-LD context for the data files: what each key means and the type of its value."""
    context: dict[str, Any] = {"@vocab": str(LIFE), "life": str(LIFE), "xsd": str(XSD)}
    for prop in schema.subjects(RDF.type, OWL.ObjectProperty):
        context[name_of(prop)] = {"@type": "@id"}
    for prop in schema.subjects(RDF.type, OWL.DatatypeProperty):
        value_range = schema.value(prop, RDFS.range)
        if value_range is not None and value_range != XSD.string:
            context[name_of(prop)] = {"@type": f"{'life' if str(value_range).startswith(str(LIFE)) else 'xsd'}:{name_of(value_range)}"}
    return dict(sorted(context.items()))


def text_in(written: bytes) -> str:
    return written.decode("utf-8").replace("\r\n", "\n")


def read_turtle(files: Iterable[tuple[Path, bytes]]) -> Graph:
    return parse_turtle(tuple((path.name, text_in(written)) for path, written in files))


@functools.lru_cache(maxsize=8)
def parse_turtle(files: tuple[tuple[str, str], ...]) -> Graph:
    """One graph of all the files, by name and text. Nothing changes it, so the same files needn't be read twice."""
    graph = Graph()
    for name, text in files:
        try:
            graph.parse(data=text, format="turtle")
        except Exception as error:  # rdflib raises whatever its parser happens to trip over
            raise OntologyError(f"{name}: this isn't valid Turtle: {error}") from error
    return graph


def read_rules(o: Ontology, facts: Graph) -> None:
    def said(node: Node, annotation: URIRef) -> str:
        return str(facts.value(node, annotation) or "")

    def number(node: Node) -> int:
        written = said(node, LIFE.number)
        return int(written) if written.isdigit() else 0

    o.rule_facts = facts
    for group in facts.subjects(RDF.type, LIFE.RuleGroup):
        label = said(group, RDFS.label)
        can_be_lifted = facts.value(group, LIFE.canBeLifted) == Literal(True)
        statement = said(group, LIFE.statement) or None
        o.rule_groups[label] = RuleGroup(label, said(group, LIFE.title), number(group), statement, group, can_be_lifted)
    for uri in facts.subjects(RDF.type, LIFE.Rule):
        group = said(facts.value(uri, LIFE.group), RDFS.label)
        held = tuple(level for level in o.choices(LIFE.Enforcement) if (uri, LIFE.enforcedBy, Literal(level)) in facts)
        rule = Rule(f"{group} {number(uri)}", uri, group, number(uri), said(uri, LIFE.statement), said(uri, LIFE.why) or None, held)
        o.rules[rule.label] = rule
    o.rules = dict(sorted(o.rules.items(), key=lambda item: (o.rule_groups[item[1].group].number if item[1].group else 0, item[1].number)))


def read_names(path: Path) -> tuple[str, ...]:
    """The lines of a list of names, such as those that were retired."""
    lines = path.read_text(encoding="utf-8").splitlines() if path.is_file() else []
    return tuple(line.strip() for line in lines if line.strip() and not line.startswith("#"))


def data_files(folder: Path, samples: bool, direction: str | None = None) -> list[Path]:
    """Every file with definitions. Stories are among the samples too, but they define nothing. A direction comes first."""
    over = sorted((folder / SAMPLES / DIRECTIONS / direction).glob("*.jsonld")) if direction else []
    return over + sorted((folder / "data").rglob("*.jsonld")) + (sorted((folder / SAMPLES).glob("*.jsonld")) if samples else [])


def directions(root: Path) -> list[str]:
    """The names of the directions there are samples of."""
    return sorted(path.name for path in (root / "ontology" / SAMPLES / DIRECTIONS).glob("*") if path.is_dir())


def read_manifest(o: Ontology, path: Path) -> LeftOut:
    """What a direction leaves out. Whatever it names must be there, or it would leave nothing out and nobody would know."""
    if not path.is_file():
        return LeftOut()
    where = path.relative_to(o.root / "ontology").as_posix()
    try:
        written = parse_json(path.read_text(encoding="utf-8"))
    except (ValueError, RecursionError) as error:
        raise OntologyError(f"{where}: this isn't valid JSON: {error}") from error
    keys = {"summary", "removes", "skips", "lifts"}
    in_form = isinstance(written, JsonObject) and not written.repeated and set(written) <= keys
    lists = [names for key, names in written.items() if key != "summary"] if in_form else []
    if (
        not in_form
        or not isinstance(written.get("summary", ""), str)
        or not all(isinstance(names, list) and all(isinstance(name, str) for name in names) for names in lists)
    ):
        raise OntologyError(f"{where}: must hold only a summary, and removes, skips and lifts, each a list of names")
    names = {key: frozenset(name.removeprefix("life:") for name in written.get(key, ())) for key in ("removes", "skips", "lifts")}
    samples, folder = o.root / "ontology" / SAMPLES, o.root / "ontology"
    there = {
        "removes": {name for file in data_files(folder, True) if file.parent == samples for name in named_in(file.read_bytes())},
        "skips": {
            name for file in (samples / "stories").glob("*.jsonld") for name in named_in(file.read_bytes()) if name.startswith("Story_")
        },
        "lifts": {label for label, rule in o.rules.items() if o.rule_groups[rule.group].can_be_lifted},
    }
    says = {"removes": "is no sample", "skips": "is no story among the samples", "lifts": "is no rule that can be lifted"}
    o.load_problems += [f"{where}: {key} names {name}, which {says[key]}" for key in names for name in sorted(names[key] - there[key])]
    return LeftOut(**names)


def with_what_only_they_need(o: Ontology, removed: frozenset[str]) -> frozenset[str]:
    """Samples to leave out, with every other one that is nothing without them: what is about one of them, such as how a warning sign shows,
    what only they give off, and what nothing but them uses."""
    from .causality import COUNT_BY_THEMSELVES, uses  # it is built on this module, and only what leaves something out has need of it

    samples = [d for d in o.all("Definition") if o.is_sample(d.name)]
    users: dict[str, set[str]] = {}
    for d in o.all("Definition"):
        for name in uses(o, d):
            users.setdefault(name, set()).add(d.name)
    givers: dict[str, set[str]] = {}
    for d in [*o.all("Emitter"), *o.all("CycleDefinition")]:
        for name in {part["signal"] for part in d.walk() if part.cls.name in ("Emission", "CycleDefinition")}:
            givers.setdefault(name, set()).add(d.name)

    def needs(d: Entry) -> bool:
        about = {d[f.name] for f in d.cls.fields.values() if f.kind == "reference" and f.required and not f.many}
        if about & gone or (d.name in givers and givers[d.name] <= gone):
            return True
        does = d.cls.name in COUNT_BY_THEMSELVES or d["keptFor"] or d.get("visible")
        return not does and d.name in users and users[d.name] <= gone

    gone, size = set(removed), 0
    while size != (size := len(gone)):
        gone |= {d.name for d in samples if needs(d)}
    return frozenset(gone)


def named_in(written: bytes) -> set[str]:
    """The name of every entry of a file, without looking at anything else in it."""
    return set(re.findall(r'"@id":\s*"life:(\w+)"', text_in(written)))


def load(root: Path, samples: bool = True, direction: str | None = None) -> Ontology:
    """Loads everything under root/ontology, or everything but the samples, or the samples with a direction laid over them."""
    folder = root / "ontology"
    schema, shapes = ([(path, path.read_bytes()) for path in sorted((folder / kind).glob("**/*.ttl"))] for kind in ("schema", "shapes"))
    rules = [(path, path.read_bytes()) for path in folder.glob("rules.ttl")]
    o = Ontology(root, read_turtle(schema), read_turtle(shapes), direction=direction)
    for path, written in schema:
        if path.parent.parent == folder / "schema":
            o.folders |= dict.fromkeys(re.findall(r"^life:([A-Z]\w*) a owl:Class", text_in(written), re.MULTILINE), path.parent.name)
    read_rules(o, read_turtle(rules))
    o.retired = read_names(folder / "retired.txt")
    o.released = dict(line.split(maxsplit=1) for line in read_names(folder / RELEASED) if " " in line and not line[0].isdigit())
    paths = data_files(folder, samples, direction)
    if not paths:
        raise OntologyError(f"no data files in {folder / 'data'}")
    data = [(path, path.read_bytes()) for path in paths]
    over = folder / SAMPLES / DIRECTIONS / (direction or "")
    if direction:
        o.without = read_manifest(o, over / MANIFEST)
        if o.without.removes:
            o.without = replace(o.without, removes=with_what_only_they_need(load(root), o.without.removes))
    left_out = map(sorted, (o.without.removes, o.without.skips, o.without.lifts))
    print_of = hashlib.sha256(repr((o.retired, o.released, *left_out)).encode())
    for path, written in [*schema, *shapes, *rules, *data]:
        print_of.update(repr((path.relative_to(folder).as_posix(), written)).encode())
    o.written = print_of.hexdigest()
    for path, written in data:
        reader = Reader(o, path.relative_to(folder).as_posix())
        if direction and path.parent == folder / SAMPLES:
            own = over.relative_to(folder).as_posix() + "/"
            reader.left_out = o.without.removes | {name for name, file in o.files.items() if file.startswith(own)}
        for entry in reader.read_definitions(written):
            if entry.name in o.entries:
                reader.note(entry.name, f"is declared twice, here and in {o.files[entry.name]}")
                continue
            o.entries[entry.name] = entry
            o.files[entry.name] = reader.file
        o.load_problems += reader.problems
    return o
