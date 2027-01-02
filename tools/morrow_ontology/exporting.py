"""Writes all there is as one JSON file, for a simulation or an app that reads no RDF. docs/EXPORT.md, which is generated here too, says
what is in it.

Nothing in here names a state, an action or any other definition. Whatever is added to the ontology is in the file without a change here.
"""

from __future__ import annotations

import hashlib
import json
from typing import Any

from .causality import withheld
from .inheritance import round_channels, sorts_of_founder
from .model import LIFE, RELEASED, Class, Entry, Field, Ontology, OntologyError, as_told, identified, read_names

# The form of the file, raised whenever something that reads it would have to change for more than a new class or field.
FORM = 1
VERSION = "version.txt"
# The abstract kinds of entity that the page speaks of: who can be somebody's partner, and who is remembered for good.
KINDS_OF_ENTITY = ("Agent", "Someone")
SWIFT = {"flag": "Bool", "text": "String", "reference": "ID"}


def rules_version(o: Ontology) -> int:
    """The number a world keeps as its rulesVersion."""
    lines = read_names(o.root / "ontology" / VERSION)
    if len(lines) != 1 or not lines[0].isdigit() or int(lines[0]) < 1:
        raise OntologyError(f"{VERSION}: must hold one whole number from 1 on, the version of the rules")
    return int(lines[0])


def check_version(o: Ontology) -> list[str]:
    """Every world keeps the version it lives by, and two phones with the same one agree by it. So the same number always means the same
    rules. What is released is written down with its fingerprint, and from then on any change needs the next number."""
    try:
        now = rules_version(o)
    except OntologyError as error:
        return [str(error)]
    written = [line.split() for line in read_names(o.root / "ontology" / RELEASED) if line[0].isdigit()]
    numbers, last = [line[0] for line in written], len(written)
    if numbers != [str(number) for number in range(1, last + 1)]:
        return [f"{RELEASED}: has the versions {', '.join(numbers)} of the rules, but each is there once, in order and from 1 on"]
    if now < last:
        return [f"{VERSION}: is {now}, but version {last} was released already, and a version is never lowered"]
    if now > last + 1:
        return [f"{VERSION}: is {now}, but {RELEASED} says nothing of version {last + 1}: write down what is released, and leave out none"]
    if now == last and (is_now := fingerprint(contents(o))) != (was := " ".join(written[-1][1:])):
        return [
            f"{VERSION}: version {now} was released with other rules ({was or 'no fingerprint'}, now {is_now}): whoever changes anything "
            f"after a release raises this to {now + 1}"
        ]
    return []


def classes_told(o: Ontology, root: str) -> list[Class]:
    """The classes the file has: all but those of a module that can be left out, so it is the same with and without one."""
    return [c for c in o.of_root(root) if not o.in_module(c.name)]


def kinds_of_entity(o: Ontology, name: str) -> list[str]:
    return [kind for kind in KINDS_OF_ENTITY if LIFE[kind] in o.ancestors(LIFE[name])]


def worked_out(o: Ontology, entry: Entry) -> dict[str, Any]:
    """What only the build can say of a definition: it follows from all others together, or only the schema knows it."""
    if entry.cls.name == "IllnessDefinition":
        return {"withheld": [identified(name) for name in sorted(withheld(o, entry))]}
    if entry.cls.name == "GrowthChannelDefinition":
        return {"goesRound": entry.name in round_channels(o)}
    return {}


# Its type in Swift, for the page. By class and field.
WORKED_OUT = {("IllnessDefinition", "withheld"): "[ID] (ActionDefinition)", ("GrowthChannelDefinition", "goesRound"): "Bool"}


def how_kept(f: Field) -> dict[str, Any]:
    """A field of a component or a record: what it holds, and how a list of it is kept from growing."""
    bound = f.bound and {
        "how": f.bound.how,
        "limit": f.bound.limit,
        "forgetsLowest": list(f.bound.forgets_lowest),
        "neverForgets": f.bound.never_forgets,
    }
    return {
        "name": f.name,
        "holds": f.kind,
        "of": f.range,
        "many": f.many,
        "required": f.required,
        "keyedBy": f.keyed_by,
        "identifiedBy": list(f.identified_by),
        "kept": bound,
    }


def fields_kept(c: Class) -> list[dict[str, Any]]:
    return [how_kept(f) for _, f in sorted(c.fields.items())]


def contents(o: Ontology) -> dict[str, Any]:
    """All there is in the file but what says which file it is."""
    # A line only says what is different about it. Here it has all that its founders carry.
    carried = {sort.name: {"foundsWith": sorted(blocks, key=lambda b: b["block"])} for sort, _, blocks in sorts_of_founder(o)}
    definitions = {
        cls.name: [{"id": identified(e.name), **as_told(o, e, **carried.get(e.name, {})), **worked_out(o, e)} for e in o.all(cls.name)]
        for cls in classes_told(o, "Definition")
    }
    components = {c.name for c in classes_told(o, "Component")}
    entities = {name for name in o.entities if not o.in_module(name)}
    return {
        "units": [
            {"id": identified(u.name), "summary": u.comment, "lowest": u.lowest, "highest": u.highest, "notZero": u.not_zero}
            for u in o.units.values()
        ],
        "entities": [
            {
                "id": identified(e.name),
                "summary": e.comment,
                "isA": [name for name in KINDS_OF_ENTITY if LIFE[name] in o.ancestors(LIFE[e.name])],
            }
            for name, e in sorted(o.entities.items())
            if name in entities
        ],
        "components": [
            {
                "id": identified(c.name),
                "summary": c.comment,
                "ownedBy": [identified(name) for name in c.owned_by if name in entities],
                "writeOnce": c.write_once,
                "setsAside": c.sets_aside,
                "fields": fields_kept(c),
            }
            for c in sorted(o.components(), key=lambda c: c.name)
            if c.name in components
        ],
        "records": [{"id": identified(c.name), "summary": c.comment, "fields": fields_kept(c)} for c in classes_told(o, "Record")],
        "systems": [{"id": identified(s.name), **as_told(o, s)} for s in o.systems() if not o.in_module(s.name)],
        "definitions": definitions,
    }


def fingerprint(everything: dict[str, Any]) -> str:
    return hashlib.sha256(json.dumps(everything, sort_keys=True, ensure_ascii=False).encode()).hexdigest()


def export(o: Ontology) -> str:
    """The file. The same ontology always gives the same text, in whatever order its files or its lists were written."""
    everything = contents(o)
    head = {"form": FORM, "rulesVersion": rules_version(o), "fingerprint": fingerprint(everything)}
    parts = [f"{json.dumps(key)}: {json.dumps(value)}" for key, value in head.items()]
    for key, value in everything.items():
        if isinstance(value, dict):
            inner = ",\n".join(f"{json.dumps(name)}: {lines(items)}" for name, items in sorted(value.items()))
            parts.append(f"{json.dumps(key)}: {{\n{inner}\n}}")
        else:
            parts.append(f"{json.dumps(key)}: {lines(value)}")
    return "{\n" + ",\n".join(parts) + "\n}\n"


def lines(items: list[dict[str, Any]]) -> str:
    """A list with one entry to a line, so that two files can be compared."""
    each = (json.dumps({"id": item["id"], **sort_keys(item)}, ensure_ascii=False) for item in items)
    return "[\n" + ",\n".join(each) + "\n]" if items else "[]"


def sort_keys(value: Any) -> Any:
    if isinstance(value, dict):
        return {key: sort_keys(inner) for key, inner in sorted(value.items())}
    return [sort_keys(item) for item in value] if isinstance(value, list) else value


# ---- The page about it ----


def type_of(f: Field) -> str:
    """What a field is in Swift."""
    if f.kind == "number":
        name = "Int" if f.range == "integer" else "Double"
    else:
        name = SWIFT.get(f.kind, f.range)
    return f"[{name}]" if f.many else name if f.required or f.default is not None else f"{name}?"


def fields_of(cls: Class) -> str:
    def said(f: Field) -> str:
        means = f.unit.name if f.unit else f.range if f.kind == "reference" else ""
        return f"`{f.name}` {type_of(f)}" + (f" ({means})" if means else "")

    told = {name: said(f) for name, f in cls.fields.items()}
    told |= {name: f"`{name}` {holds}" for (of, name), holds in WORKED_OUT.items() if of == cls.name}
    return ", ".join(told[name] for name in sorted(told))


PAGE = """\
# The export

`uv run morrow-ontology export <file>` writes one JSON file with all a simulation or an app needs to know of the ontology: every definition
of `ontology/data` and `ontology/samples`, every system, the units and the version of the rules. Stories aren't in it. This page is written
by the build.

It is for reading by code that knows no state, action or country by name. A new illness is a new line in the file and no new line of code.

## What it promises

- **The same ontology gives the same bytes.** In which order a list was written means nothing. Here each has the one order there is: that of
  its items as they stand here, as text, letter by letter. Definitions are in the order of their `id`, and systems in that of `order`.
- **Go through a list in this order** wherever one is needed: to multiply, to add up, to draw, and to give ids. Another order is another
  life (section 6 of [SIMULATION.md](SIMULATION.md)).
- **Every field is always there.** What was left out has its default, a list that has nothing is `[]`, and anything else is `null`. A type
  that ends in `?` below is the only kind that can be `null`.
- **Ids are as they are written:** `life:State_Energy`. Whatever an `ID` names is in the file too, and has its `id`.
- **What the build works out is in it.** `IllnessDefinition.withheld`: what nobody can begin with somebody, or near them, once
  its player has seen that they have it. `GrowthChannelDefinition.goesRound`: whether 1 is 0 again. Neither stands in any definition.
- **A line is whole.** `LineDefinition.foundsWith` has each block its founders carry, also those it takes from its species.
- **The module for groups isn't in it,** so the file is the same with and without `population`.
- It is only written when the build finds nothing wrong.

## What is in it

| Key | Holds |
| --- | --- |
| `form` | Int: the form of the file, {form} by now. Whoever reads it refuses any other |
| `rulesVersion` | Int: what a world keeps as its `rulesVersion`. By hand, in `ontology/version.txt` |
| `fingerprint` | String: the same for the same contents, and another one for any others |
| `units` | A list of `Unit`: what a number can be |
| `entities` | A list of `Entity`: what a world is made of, and which of `Agent` and `Someone` each is |
| `components` | A list of `Component`: what is saved of each. `setsAside`: nothing runs any more for whoever has one |
| `records` | A list of `Record`: what stands in the fields of components, inputs and messages |
| `systems` | A list of `System`, in the order they run in |
| `definitions` | An object with a list for each class below, by its name. A class nothing is of has an empty one |

How long a minute, an hour and a day last is in `TimescaleDefinition`, as `lastsSeconds`. A strength is for one of these.

## Reading it in Swift

Each class below is a `struct` with just these fields, and each choice an `enum` of strings. `ID` is a `String` of its own type. Where a
field holds one of several classes, each of them has a `kind` with the name of its class beside its fields:

```swift
enum Test: Decodable {{
    case {first}({First})
    // ... one for each class below that is a Test

    private enum Key: String, CodingKey {{ case kind }}

    init(from decoder: Decoder) throws {{
        switch try decoder.container(keyedBy: Key.self).decode(String.self, forKey: .kind) {{
        case "{First}": self = .{first}(try {First}(from: decoder))
        // ...
        case let other: throw UnknownKind(name: other)
        }}
    }}
}}
```

"""


def page(o: Ontology) -> str:
    """docs/EXPORT.md."""
    parts, definitions, systems = (classes_told(o, root) for root in ("Part", "Definition", "System"))
    told_of = [*definitions, *parts, *systems]
    several = sorted({f.range for c in told_of for f in c.fields.values() if f.kind == "nested" and len(o.kinds_of(f.range)) > 1})
    choices = {f.range: f.choices for c in told_of for f in c.fields.values() if f.kind == "choice"}
    first = o.kinds_of("Test")[0].name
    text = PAGE.format(form=FORM, First=first, first=first[0].lower() + first[1:])
    text += "".join(f"- `{name}` is one of {', '.join(f'`{c.name}`' for c in o.kinds_of(name))}\n" for name in several)
    text += "\n## The classes\n\nIn brackets: the unit of a number, or what an `ID` names. "
    text += "What each means is in [REFERENCE.md](REFERENCE.md).\n\n"
    text += "- **Unit**: `id` ID, `highest` Double?, `lowest` Double?, `notZero` Bool, `summary` String\n"
    text += "- **Entity**: `id` ID, `isA` [String], `summary` String\n"
    text += "- **Component**: `fields` [Kept], `id` ID, `ownedBy` [ID] (Entity), `setsAside` Bool, `summary` String, `writeOnce` Bool\n"
    text += "- **Record**: `fields` [Kept], `id` ID, `summary` String\n"
    text += (
        "- **Kept**, a field of one of these: `holds` String (number, text, flag, choice, reference or nested), `identifiedBy` [String], "
    )
    text += "`kept` Bound?, `keyedBy` String?, `many` Bool, `name` String, `of` String, `required` Bool\n"
    text += "- **Bound**, how a list is kept from growing: `forgetsLowest` [String], `how` String, `limit` String? (the field of "
    text += "`WorldRulesDefinition` with the number), `neverForgets` String? (one of what an entity `isA`)\n"
    for title, classes, begins in (("Systems", systems, "`id` ID, "), ("Definitions", definitions, "`id` ID, "), ("Parts", parts, "")):
        listed = sorted(classes, key=lambda c: c.name)
        text += f"\n### {title}\n\n" + "".join(f"- **{c.name}**: {begins}{fields_of(c)}\n" for c in listed)
    text += "\n### Choices\n\n"
    return text + "".join(f"- **{name}**: {', '.join(f'`{one}`' for one in sorted(names))}\n" for name, names in sorted(choices.items()))
