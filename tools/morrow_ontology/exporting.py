"""Writes all there is as one JSON file, for a simulation or an app that reads no RDF. docs/EXPORT.md, which is generated here too, says
what is in it.

Nothing in here names a state, an action or any other definition. Whatever is added to the ontology is in the file without a change here.
"""

from __future__ import annotations

import hashlib
import json
from typing import Any

from .inheritance import sorts_of_founder
from .model import Class, Entry, Field, Ontology, OntologyError, read_names

# The form of the file, raised whenever something that reads it would have to change for more than a new class or field.
FORM = 1
VERSION = "version.txt"
SWIFT = {"flag": "Bool", "text": "String", "reference": "ID"}


def rules_version(o: Ontology) -> int:
    """The number a world keeps as its rulesVersion."""
    lines = read_names(o.root / "ontology" / VERSION)
    if len(lines) != 1 or not lines[0].isdigit() or int(lines[0]) < 1:
        raise OntologyError(f"{VERSION}: must hold one whole number from 1 on, the version of the rules")
    return int(lines[0])


def classes_told(o: Ontology, root: str) -> list[Class]:
    """The classes the file has: all but those of a module that can be left out, so it is the same with and without one."""
    return [c for c in o.of_root(root) if not o.in_module(c.name)]


def is_one_of_several(o: Ontology, f: Field) -> bool:
    """Whether what a field holds can be of more than one class, so that it has to say of which."""
    return f.kind == "nested" and len(o.kinds_of(f.range)) > 1


def identified(name: str | None) -> str | None:
    return None if name is None else f"life:{name}"


def in_order(items: list[Any]) -> list[Any]:
    """A list by what is in it, since no list of a definition means anything by its order."""
    return sorted(items, key=lambda item: json.dumps(item, sort_keys=True, ensure_ascii=False))


def told(o: Ontology, entry: Entry, **instead: Any) -> dict[str, Any]:
    """Every field of an entry or a part, whether it was written or not."""

    def one(f: Field, value: Any) -> Any:
        if f.kind == "nested" and value is not None:
            return ({"kind": value.cls.name} if is_one_of_several(o, f) else {}) | told(o, value)
        return identified(value) if f.kind == "reference" else value

    found = {}
    for name, f in entry.cls.fields.items():
        value = instead.get(name, entry[name])
        found[name] = in_order([one(f, item) for item in value]) if f.many else one(f, value)
    return found


def contents(o: Ontology) -> dict[str, Any]:
    """All there is in the file but what says which file it is."""
    # A line only says what is different about it. Here it has all that its founders carry.
    carried = {sort.name: {"foundsWith": blocks} for sort, _, blocks in sorts_of_founder(o)}
    definitions = {
        cls.name: [{"id": identified(e.name), **told(o, e, **carried.get(e.name, {}))} for e in o.all(cls.name)]
        for cls in classes_told(o, "Definition")
    }
    components = {c.name for c in classes_told(o, "Component")}
    entities = {name for name in o.entities if not o.in_module(name)}
    return {
        "units": [
            {"id": identified(u.name), "summary": u.comment, "lowest": u.lowest, "highest": u.highest, "notZero": u.not_zero}
            for u in o.units.values()
        ],
        "entities": [{"id": identified(e.name), "summary": e.comment} for name, e in sorted(o.entities.items()) if name in entities],
        "components": [
            {
                "id": identified(c.name),
                "summary": c.comment,
                "ownedBy": [identified(name) for name in c.owned_by if name in entities],
                "writeOnce": c.write_once,
            }
            for c in sorted(o.components(), key=lambda c: c.name)
            if c.name in components
        ],
        "systems": [{"id": identified(s.name), **told(o, s)} for s in o.systems() if not o.in_module(s.name)],
        "definitions": definitions,
    }


def export(o: Ontology) -> str:
    """The file. The same ontology always gives the same text, in whatever order its files or its lists were written."""
    everything = contents(o)
    print_of = hashlib.sha256(json.dumps(everything, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
    head = {"form": FORM, "rulesVersion": rules_version(o), "fingerprint": print_of}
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


def type_of(o: Ontology, f: Field) -> str:
    """What a field is in Swift."""
    if f.kind == "number":
        name = "Int" if f.range == "integer" else "Double"
    else:
        name = SWIFT.get(f.kind, f.range)
    return f"[{name}]" if f.many else name if f.required or f.default is not None else f"{name}?"


def fields_of(o: Ontology, cls: Class) -> str:
    def said(f: Field) -> str:
        means = f.unit.name if f.unit else f.range if f.kind == "reference" else ""
        return f"`{f.name}` {type_of(o, f)}" + (f" ({means})" if means else "")

    return ", ".join(said(f) for _, f in sorted(cls.fields.items()))


PAGE = """\
# The export

`uv run morrow-ontology export <file>` writes one JSON file with all a simulation or an app needs to know of the ontology: every definition
of `ontology/data` and `ontology/samples`, every system, the units and the version of the rules. Stories aren't in it. This page is written
by the build.

It is for reading by code that knows no state, action or country by name. A new illness is a new line in the file and no new line of code.

## What it promises

- **The same ontology gives the same bytes.** Lists are sorted by what is in them, because no list of a definition means anything by its
  order. Definitions are sorted by `id` and systems by `order`.
- **Every field is always there.** What was left out has its default, a list that has nothing is `[]`, and anything else is `null`. A type
  that ends in `?` below is the only kind that can be `null`.
- **Ids are as they are written:** `life:State_Energy`. Whatever an `ID` names is in the file too, and has its `id`.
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
| `entities` | A list of `Entity`: what a world is made of |
| `components` | A list of `Component`: what is saved of each, as far as it takes to read the systems |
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
    several = sorted({f.range for c in told_of for f in c.fields.values() if is_one_of_several(o, f)})
    choices = {f.range: f.choices for c in told_of for f in c.fields.values() if f.kind == "choice"}
    first = o.kinds_of("Test")[0].name
    text = PAGE.format(form=FORM, First=first, first=first[0].lower() + first[1:])
    text += "".join(f"- `{name}` is one of {', '.join(f'`{c.name}`' for c in o.kinds_of(name))}\n" for name in several)
    text += "\n## The classes\n\nIn brackets: the unit of a number, or what an `ID` names. "
    text += "What each means is in [REFERENCE.md](REFERENCE.md).\n\n"
    text += "- **Unit**: `id` ID, `highest` Double?, `lowest` Double?, `notZero` Bool, `summary` String\n"
    text += "- **Entity**: `id` ID, `summary` String\n"
    text += "- **Component**: `id` ID, `ownedBy` [ID] (Entity), `summary` String, `writeOnce` Bool\n"
    for title, classes, begins in (("Systems", systems, "`id` ID, "), ("Definitions", definitions, "`id` ID, "), ("Parts", parts, "")):
        listed = sorted(classes, key=lambda c: c.name)
        text += f"\n### {title}\n\n" + "".join(f"- **{c.name}**: {begins}{fields_of(o, c)}\n" for c in listed)
    text += "\n### Choices\n\n"
    return text + "".join(f"- **{name}**: {', '.join(f'`{one}`' for one in sorted(names))}\n" for name, names in sorted(choices.items()))
