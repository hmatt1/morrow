"""Reads the stories in ontology/samples/stories, and checks that they can be told at all.

A story is how a world starts, what is asked of it, and what must or must never come of that. Its world is written with the same
entities, components and records as a save, so a story that passes shows that the ontology can describe that life. A story of several
worlds has all that for each of them. Every world has its own clock, so a moment is always one of the world somebody is in.

Nothing lives a story yet, because there is no simulation. What is checked here is that it is well formed, that nothing it claims is
impossible, and that it doesn't start with what it is meant to show. Whether it comes true is for the simulation to show: the
stories will be its acceptance tests.
"""

from __future__ import annotations

import math
import re
from collections.abc import Iterator
from dataclasses import dataclass, field, replace
from pathlib import Path
from typing import Any

from rdflib import RDF, Graph, URIRef
from rdflib.term import Node

from .causality import CREATURES, Reach, Scene, is_a, reach
from .inheritance import repeated
from .kinship import RELATED, UNKNOWN, Known, generation, listed, pairing_problems, relation, said, set_problems, sides_of
from .model import (
    DIRECTIONS,
    LIFE,
    SAMPLES,
    Component,
    Entry,
    JsonObject,
    Ontology,
    Reader,
    enforces,
    expand,
    name_of,
    parse_json,
    shown,
    with_rule,
)
from .structure import SECONDS_IN_A_DAY, shape_problems

STORIES = f"{SAMPLES}/stories"
ROLES = {"Doer": "doer", "Other": "other", "Thing": "thing", "Tool": "tool", "Place": "place"}

# What an input brings into the world, by its class: what sort of entity, and the field with its kind. A visitor's kind is in its looks, and
# a child's in its pairing.
BRINGS = {
    "AddThing": ("Thing", "addsThing"),
    "AddPlace": ("Place", "addsPlace"),
    "AddCaretaker": ("Caretaker", None),
    "EstablishHome": ("Home", "establishes"),
    "Found": ("Creature", "founds"),
    "Meet": ("Outsider", None),
    "ClaimEgg": ("Creature", None),
}

# Moments in records that can't be later than the start of the story, because they have already been.
PAST = {
    "beganSecond",
    "hatchedSecond",
    "goneSecond",
    "startSecond",
    "lastSecond",
    "firstSecond",
    "second",
    "onsetSecond",
    "playerSawSecond",
    "endedSecond",
    "claimedSecond",
    "seenSecond",
}


@dataclass(frozen=True)
class Individual:
    """Someone or something in a story, from when to when it is there, and what it starts with, by component."""

    name: str
    entity: str  # its class
    kind: str | None  # the definition that says what kind it is
    since: float
    until: float = math.inf
    components: dict[str, Entry] = field(default_factory=dict)
    brings: dict[str, Any] = field(default_factory=dict)  # what is known of somebody an input brings, by field
    world: str = ""

    @property
    def key(self) -> str:
        """Its key in every world. One that the story doesn't give is like no other."""
        return self.has("key") or f"{self.world}/{self.name}"

    @property
    def is_pet(self) -> bool:
        return self.entity == "Creature" and self.has("isPet") is not False

    @property
    def sort(self) -> str | None:
        """What it counts as in what can happen, as it begins here: an egg, a creature, a guest, a caretaker or its own kind."""
        if self.entity == "Creature":
            return "Creature" if self.has("hatchedSecond") is not None else "Egg"
        return {"Caretaker": "Caretaker", "Outsider": "Guest"}.get(self.entity, self.kind)

    def sorts(self, o: Ontology, by: float = math.inf) -> tuple[str | None, ...]:
        """Everything it can count as up to some second. An egg can hatch on the way, but not before its species lets it."""
        if self.sort != "Egg":
            return (self.sort,)
        old = max(0.0, by - self.has("beganSecond")) / SECONDS_IN_A_DAY
        ready = reach(o).obstacle(o.entry(self.kind)["hatchesWhen"], Scene({"Self": ("Self", "Egg")}, ages=(0.0, old))) is None
        return CREATURES if ready else ("Egg",)

    def has(self, name: str) -> object:
        """One field of what it starts with, or None."""
        return next((c[name] for c in self.components.values() if name in c.values), self.brings.get(name))


@dataclass(frozen=True)
class World:
    """One world of a story: when that begins there, and what gets to it. `told` is the story itself when it is the only one."""

    name: str
    begins: int
    told: Entry

    def written(self) -> list[Entry]:
        """Every input as it is written, a repeated one once."""
        return [*self.told["inputs"], *(repeat["input"] for repeat in self.told["repeats"])]

    def sent(self) -> Iterator[tuple[Entry, int]]:
        """Every input with each second at which it is sent, in no particular order."""
        for given in self.told["inputs"]:
            yield given, given["second"]
        for repeat in self.told["repeats"]:
            for index in range(repeat["times"]):
                yield repeat["input"], repeat["input"]["second"] + index * repeat["everySeconds"]

    def in_order(self) -> list[Entry]:
        return sorted(self.told["inputs"], key=lambda given: (given["second"], given["sequence"]))


@dataclass(frozen=True)
class Story:
    file: str
    entry: Entry
    cast: dict[str, Individual]
    worlds: dict[str, World] = field(default_factory=dict)

    @property
    def name(self) -> str:
        return self.entry.name

    def begins(self, name: str) -> int:
        """When the story begins in the world somebody or something is in."""
        return self.worlds[self.cast[name].world].begins

    def those_in(self, world: str, entity: str) -> list[Individual]:
        return [i for i in self.cast.values() if (i.world, i.entity) == (world, entity)]

    def sent(self) -> Iterator[tuple[Entry, int]]:
        """Every input to any of its worlds."""
        for world in self.worlds.values():
            yield from world.sent()

    def claims(self) -> Iterator[tuple[str, Entry]]:
        """Every claim, with the field it is in: must or mustNever."""
        for says in ("must", "mustNever"):
            for claim in self.entry[says]:
                yield says, claim


# ---- Reading ----


def read(o: Ontology, path: Path) -> tuple[Story | None, Graph, list[str]]:
    """One story, its graph for the shapes, and what is wrong with how it is written."""
    reader = Reader(o, path.relative_to(o.root / "ontology").as_posix())
    try:
        document = parse_json(path.read_text(encoding="utf-8"))
    except (ValueError, RecursionError) as error:
        return None, reader.graph, [f"{reader.file}: this isn't valid JSON: {error}"]
    in_form = isinstance(document, JsonObject) and set(document) == {"@context", "@graph"} and not document.repeated
    if not in_form or document["@context"] != reader.context or not isinstance(document["@graph"], list):
        form = f'must hold only "@context": "{reader.context}" and "@graph" with a story and whom it starts with'
        return None, reader.graph, [f"{reader.file}: {form}"]
    entries: list[Entry] = []
    entities: dict[str, tuple[str, dict[str, Entry]]] = {}
    for index, node in enumerate(document["@graph"]):
        uri = expand(node.get("@id")) if isinstance(node, JsonObject) else None
        if uri is None:
            reader.note(f"@graph[{index}]", "needs an @id written life:Name")
            continue
        name, cls = name_of(uri), node.get("@type")
        if name in o.entries or name in entities or name in {entry.name for entry in entries}:
            reader.note(name, "is already the name of something else")
        elif cls == "Story":
            entries.append(reader.read_object(o.classes["Story"], node, uri, name, ("@id", "@type")))
        elif isinstance(cls, str) and cls in o.entities:
            entities[name] = cls, read_entity(reader, node, uri, cls)
        else:
            what = "a story holds only itself and entities, and never a definition"
            reader.note(name, with_rule(f"has @type {shown(cls)}, but {what}", "Ontology 6"))
    if len(entries) != 1 or not entries[0].name.startswith("Story_"):
        reader.problems.append(f"{reader.file}: must hold exactly one Story, named life:Story_<PascalCase>")
    if reader.problems:
        return None, reader.graph, reader.problems
    story = Story(reader.file, entries[0], {})
    problems = [f"{reader.file}: {problem}" for problem in introduce(o, reader.graph, story, entities)]
    return story, apart(reader.graph, story), problems


def read_entity(reader: Reader, node: JsonObject, uri: URIRef, cls: str) -> dict[str, Entry]:
    """What an entity starts with. Its fields are written side by side, and each belongs to one component."""
    owned = {name: c for c in reader.o.components() if cls in c.owned_by for name in c.fields}
    parts: dict[str, JsonObject] = {}
    for key, value in node.items():
        if key in owned:
            parts.setdefault(owned[key].name, JsonObject())[key] = value
        elif key not in ("@id", "@type"):
            reader.note(f"{name_of(uri)}.{key}", f"is nothing a {cls} has")
    for key in node.repeated:
        reader.note(f"{name_of(uri)}.{key}", "is written twice")
    found = {}
    for name, part in parts.items():
        component = reader.o.classes[name]
        found[name] = reader.read_object(component, part, uri, name_of(uri))
        reader.graph.remove((uri, RDF.type, component.uri))
    reader.graph.add((uri, RDF.type, LIFE[cls]))
    return found


def introduce(o: Ontology, graph: Graph, story: Story, entities: dict[str, tuple[str, dict[str, Entry]]]) -> Iterator[str]:
    """Fills the worlds, and the cast with everyone the story starts with and everyone its inputs bring."""
    worlds = [name for name, (cls, _) in entities.items() if cls == "World"]
    held = {name: told["world"] for told in story.entry["worlds"] for name in (told["world"], *told["holds"])}
    if len(worlds) > 1 or held:
        told_of = {told["world"]: told for told in story.entry["worlds"]}
        for name in sorted(set(entities) - set(held)):
            yield f"{name} is in none of the story's worlds: a story of several says in worlds who is in which"
        for name in repeated(name for told in story.entry["worlds"] for name in told["holds"]):
            yield f"{name} is in two worlds. The same pet is a Creature in its own and an Outsider in the other, each with a name here"
        if story.entry["inputs"] or story.entry["repeats"]:
            yield f"{story.name} has inputs of its own, but it is told in several worlds: give each world what it receives"
    else:
        told_of = dict.fromkeys(worlds, story.entry)
        held = dict.fromkeys(entities, worlds[0] if worlds else "")
    for name, told in told_of.items():
        begins = next((c["lastBoundary"] for c in entities.get(name, ("", {}))[1].values() if "lastBoundary" in c.values), None)
        story.worlds[name] = World(name, begins or 0, told)
    for name, (cls, components) in entities.items():
        individual = Individual(name, cls, None, -math.inf, components=components, world=held.get(name, ""))
        defined_by = o.entities[cls].kind
        kind = next((c[f.name] for c in components.values() for f in c.cls.fields.values() if f.range == defined_by), None)
        if seen := individual.has("lastSeen"):
            kind = seen["species"]
        story.cast[name] = replace(individual, kind=kind)
    inputs = {given["inputId"]: (world, given) for world in story.worlds.values() for given in world.told["inputs"] if given["inputId"]}
    for arrival in story.entry["arrivals"]:
        name, (world, given) = arrival["newcomer"], inputs.get(arrival["broughtBy"], (None, None))
        payload = given["payload"] if given else None
        if name is None or payload is None or payload.cls.name not in BRINGS:
            yield f"{arrival.label} says {name} is brought by {arrival['broughtBy']}, which is no input that brings anyone or anything"
        elif name in story.cast or name in o.entries:
            yield f"{arrival.label} brings {name}, but that is already the name of something else"
        else:
            cls, kind = BRINGS[payload.cls.name]
            since, brings = given["second"] or 0, what_it_brings(story, world, payload)
            kind = payload[kind] if kind else brings.get("species")
            story.cast[name] = Individual(name, cls, kind, since, brings={"beganSecond": since, **brings}, world=world.name)
            graph.add((LIFE[name], RDF.type, LIFE[cls]))
    for world in story.worlds.values():
        for given in world.told["inputs"]:
            gone = given["payload"].get("removesThing") if given["payload"] else None
            if gone in story.cast:
                story.cast[gone] = replace(story.cast[gone], until=given["second"] or 0)


def what_it_brings(story: Story, world: World, payload: Entry) -> dict[str, Any]:
    """What is certain about somebody an input brings: a founder has hatched, a visitor says who it is, and a child is as was agreed."""
    if payload.cls.name == "Found":
        return {"hatchedSecond": 0}
    if payload.cls.name == "AddPlace":
        return {"home": payload["toHome"]}
    if payload.cls.name == "Meet" and (told := payload["introduces"]):
        return {"key": told["key"], "species": told["looks"]["species"] if told["looks"] else None}
    if payload.cls.name == "ClaimEgg":
        agreed = [child for pairing, _ in pairings_in(story, world) for child in pairing["children"]]
        child = next((child for child in agreed if child["childKey"] == payload["claimsChild"]), None)
        return {"key": payload["claimsChild"], **({name: child[name] for name in CHILD if child[name] is not None} if child else {})}
    return {}


# What a pairing settles about a child before it begins.
CHILD = ("species", "geneticOrigin", "firstSet", "secondSet")


def pairings_in(story: Story, world: World) -> Iterator[tuple[Entry, bool]]:
    """Every pairing a world knows of, whole, and whether it is final there as the story begins. One can come up several times."""
    for i in story.those_in(world.name, "World"):
        yield from ((pairing, True) for pairing in i.has("pairings") or ())
        yield from ((proposal["approves"], False) for proposal in i.has("proposals") or () if proposal["approves"])
    for given in world.written():
        proposal = given["payload"].get("proposal") if given["payload"] else None
        if proposal and proposal["approves"]:
            yield proposal["approves"], False


def apart(graph: Graph, story: Story) -> Graph:
    """The same graph, with the name of the story before everyone in it, so that two stories can each have a Pip."""

    def renamed(node: Node) -> Node:
        inside = isinstance(node, URIRef) and str(node).startswith(str(LIFE)) and name_of(node).split("/")[0] in story.cast
        return LIFE[f"{story.name}/{name_of(node)}"] if inside else node

    renewed = Graph()
    for s, p, v in graph:
        renewed.add((renamed(s), p, renamed(v)))
    return renewed


# The stories that were read and the shapes had nothing against. All that reading one and its shapes ask of a definition it names is of
# which class that is. So a story needn't be read again while it, the schema, the shapes, the rules and those classes are the same.
type Written = tuple[Graph, Graph, frozenset[str], frozenset[tuple[str, str | None]], str, bytes]
SOUND: dict[Written, Story] = {}


def as_written(o: Ontology, path: Path) -> Written:
    written = path.read_bytes()
    named = {name.decode() for name in re.findall(rb"life:(\w+)", written)}
    classes = frozenset((name, o.entries[name].cls.name if name in o.entries else None) for name in named)
    return o.schema, o.shapes, frozenset(o.rules), classes, path.relative_to(o.root).as_posix(), written


def read_all(o: Ontology) -> tuple[list[Story], list[str]]:
    """Every story, held to the shapes together: those of the samples, and those of the direction laid over them."""
    paths = sorted((o.root / "ontology" / STORIES).glob("*.jsonld"))
    if o.direction:
        paths += sorted((o.root / "ontology" / SAMPLES / DIRECTIONS / o.direction / "stories").glob("*.jsonld"))
    if not paths:
        return [], [f"there are no stories in ontology/{STORIES}"]
    stories: dict[str, Story] = {}
    problems: list[str] = []
    told = Graph()
    new: dict[Written, Story] = {}
    for path in paths:
        known, graph = as_written(o, path), None
        if (story := SOUND.get(known)) is None:
            story, graph, wrong = read(o, path)
            problems += wrong
        if story is None:
            continue
        if story.name in stories:
            problems.append(f"{story.file}: {story.name} is told twice, here and in {stories[story.name].file}")
        stories[story.name] = story
        if graph is not None:
            told += graph
            new[known] = story
    if not problems and new:
        # Of the definitions the shapes are shown only which class each is, so that no shape of a story comes to depend on more.
        classes = Graph()
        classes += ((LIFE[entry.name], RDF.type, entry.cls.uri) for entry in o.entries.values())
        # The definitions are there for the stories to refer to. They have passed these shapes already.
        for problem in shape_problems(o, told, beside=classes):
            story = next((s for s in stories.values() if problem.startswith(s.name)), None)
            problems.append(f"{story.file}: {problem}" if story else problem)
        if not problems:
            SOUND.update(new)
    return list(stories.values()), problems


# ---- What a story starts with ----


def check_start(o: Ontology, story: Story) -> Iterator[str]:
    """Everyone is complete enough to be there, and has only what one of its kind can have."""
    can = reach(o)
    worlds = [i for i in story.cast.values() if i.entity == "World"]
    if not worlds or any(world.has("lastBoundary") is None for world in worlds):
        yield "must start with exactly one World, or name each in worlds, with a lastBoundary: the moment at which the story begins"
        return
    for i in story.cast.values():
        if i.since > -math.inf:
            continue
        for component in (c for c in o.components() if i.entity in c.owned_by):
            yield from incomplete(i, component)
        yield from mistakes(o, can, story, i)
    kept: dict[str, tuple] = {}
    for world in story.worlds.values():
        yield from family_problems(o, story, world)
        yield from passage_problems(story, world)
        for pairing in (p for p, done in pairings_in(story, world) if done):
            if kept.setdefault(pairing["pairingKey"], said(pairing)) != said(pairing):
                yield f"{pairing.label} differs from what another home keeps of {pairing['pairingKey']}, but both keep the very same"


def incomplete(i: Individual, component: Component) -> Iterator[str]:
    """What an entity can't be without: what it is, when it began, and where it is. A creature that says nothing of who it is or where it
    comes from is a founder with a key of its own, and a home has one too."""
    own_key = i.entity in ("Creature", "Home") and component.name == "Identity"
    lasting = component.write_once and component.also_written_by is None and not own_key
    for f in component.fields.values():
        needed = (lasting and not f.optional and f.default is None and f.keyed_by is None and f.bound is None) or (
            f.name == "whereabouts" and i.has("goneSecond") is None
        )
        if needed and i.has(f.name) is None:
            yield f"{i.name} needs {f.name}: a {i.entity} can't be there without it"


def mistakes(o: Ontology, can: Reach, story: Story, i: Individual) -> Iterator[str]:
    for component in i.components.values():
        for f in component.cls.fields.values():
            value = component[f.name]
            if value is None or value == ():
                continue
            if f.bound and f.bound.how == "replacedEachStep":
                yield f"{i.name}.{f.name} is made anew in every step, so a story can't start with it"
            if f.name == "impressions" and i.name in {impression["cue"] for impression in value}:
                yield f"{i.name}.{f.name} has one of {i.name}, but nobody ever learns anything about themselves"
            if f.keyed_by in ("StateDefinition", "TraitDefinition"):
                missing = [quantity for quantity in value if i.sort and (i.sort, quantity) not in can.levels]
                yield from (f"{i.name}.{f.name} gives it {quantity}, which no {i.sort} has" for quantity in missing)
            if f.keyed_by and f.kind == "reference":
                wrong = [name for name in value.values() if not o.is_kind_of(name, f.range)]
                yield from (f"{i.name}.{f.name} names {name}, which is not a {f.range}" for name in wrong)
            if f.identified_by and f.many:
                identities = [tuple(record[key] for key in f.identified_by) for record in value]
                if len(set(identities)) < len(identities):
                    yield f"{i.name}.{f.name} has two records with the same {' and '.join(f.identified_by)}"
        for part in component.walk():
            late = [name for name in part.cls.fields if name in PAST and (part[name] or 0) > story.begins(i.name)]
            yield from (f"{part.label}.{name} is after the story begins" for name in late)
            yield from strangers(story, i.world, part)
    yield from odd_lives(story, i)
    if "Genome" in i.components:
        yield from set_problems(o, i.components["Genome"])
    yield from body_problems(o, i)


def strangers(story: Story, world: str, part: Entry) -> Iterator[str]:
    """Whoever a part names that is in another world. An id means something only in its own."""
    for f in part.cls.fields.values():
        value = part[f.name] if f.kind == "reference" else None
        for name in value if isinstance(value, tuple) else (value,):
            if name in story.cast and story.cast[name].world != world:
                yield f"{part.label}.{f.name} names {name}, who is in another world: worlds know each other's only by key, as an Outsider"


def odd_lives(story: Story, i: Individual) -> Iterator[str]:
    """What is wrong with who somebody is and where they come from."""
    if i.has("hatchedSecond") is not None and (i.has("beganSecond") or 0) > i.has("hatchedSecond"):
        yield f"{i.name} hatched before it began"
    for key in ("key", "geneticOrigin"):
        if i.has(key) == "":
            yield f"{i.name}.{key} says nothing"
    # A creature here and someone elsewhere can have one key: then two histories claim the same individual.
    same = [j for j in story.cast.values() if j.name < i.name and (j.world, j.entity) == (i.world, i.entity)]
    twins = [j.name for j in same if i.has("key") and j.has("key") == i.has("key")]
    yield from (f"{i.name} has the key of {name}, but a key belongs to one individual" for name in twins)
    descent = i.has("descent")
    if i.entity == "Creature" and "Lineage" in i.components and (descent is None or not i.has("geneticOrigin")):
        yield f"{i.name} lives here, so all of its lineage is known: it needs both descent and geneticOrigin"
    if i.entity == "Creature" and i.sort == "Egg" and (descent is None or descent.cls.name != "Parents"):
        yield f"{i.name} is an egg, so it needs a descent with its two parents: founders have hatched as they begin"
    if i.name in ancestors(story, i):
        yield f"{i.name} descends from itself"


def ancestors(story: Story, i: Individual) -> set[str]:
    found: set[str] = set()
    frontier = [i]
    while frontier:
        descent = frontier.pop().has("descent")
        named = {descent[key] for key in ("firstParent", "secondParent")} if descent and descent.cls.name == "Parents" else set()
        frontier += [story.cast[name] for name in named - found if name in story.cast]
        found |= named
    return found


def family_problems(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """What is wrong with what a world has agreed on with others, promised and taken in."""
    homes = {home.key: home for home in story.those_in(world.name, "Home")}
    for pairing, _ in pairings_in(story, world):
        yield from pairing_problems(o, pairing)
        if not {side["homeKey"] for side in sides_of(pairing)} & set(homes):
            yield f"{pairing.label} is between other homes, so it has no place in {world.name}"
    final = {child["childKey"]: child for pairing, done in pairings_in(story, world) if done for child in pairing["children"]}
    for i in story.those_in(world.name, "World"):
        ready = {pairing["pairingKey"] for pairing in i.has("pairings") or ()}
        for proposal in i.has("proposals") or ():
            yield from proposal_problems(proposal)
            if proposal["pairingKey"] in ready:
                yield f"{proposal.label} still waits, but that pairing is final"
        for offer in i.has("offers") or ():
            if offer["parentOffered"] != offer["brings"]["parentKey"]:
                yield f"{offer.label} is said to be from {offer['parentOffered']}, but {offer['brings']['parentKey']} brings it"
            yield from set_problems(o, offer["brings"])
    for home in homes.values():
        came = {delivery["childKey"]: delivery for delivery in home.has("deliveries") or ()}
        for key, delivery in came.items():
            if key not in final or final[key]["forHome"] != home.key:
                yield f"{delivery.label} says {key} has come, but no final pairing gives {home.name} that child"
            elif story.cast[delivery["child"]].key != key:
                yield f"{delivery.label} says {key} became {delivery['child']}, who has another key"
        for reservation in home.has("reservations") or ():
            if reservation["childKey"] in came:
                yield f"{reservation.label} still keeps a place for {reservation['childKey']}, who has come already"


def passages_in(story: Story, world: World) -> Iterator[Entry]:
    """Every passage a world starts with, and every one that is asked for."""
    for i in story.those_in(world.name, "World"):
        yield from i.has("passages") or ()
    yield from (given["payload"] for given in world.in_order() if given["payload"].cls.name == "AddPassage")


def passage_problems(story: Story, world: World) -> Iterator[str]:
    """What is wrong with how places hang together: a passage joins two places of one home, and no two join the same. Asking for one
    that is there already does nothing, so that is fine."""
    joined: set[frozenset[str]] = set()
    for passage in passages_in(story, world):
        ends = frozenset(passage[key] for key in ("onePlace", "otherPlace"))
        if len({story.cast[name].has("home") for name in ends}) > 1:
            yield f"{passage.label} joins {listed(sorted(ends))}, which aren't in one home"
        if ends in joined and passage.cls.name == "Passage":
            yield f"{passage.label} joins {listed(sorted(ends))}, which are joined already"
        joined.add(ends)


def proposal_problems(proposal: Entry) -> Iterator[str]:
    pairing = proposal["approves"]
    if proposal["pairingKey"] != pairing["pairingKey"]:
        yield f"{proposal.label} says it is about {proposal['pairingKey']}, but approves {pairing['pairingKey']}"
    if proposal["approvedBy"] not in {side["homeKey"] for side in sides_of(pairing)}:
        yield f"{proposal.label} is approved by {proposal['approvedBy']}, which isn't a home in it"


# ---- Who is related to whom ----


def known_in(story: Story, world: str) -> dict[str, Known]:
    """Where everyone comes from, by key, as far as one world ever gets to know it in the story."""
    known: dict[str, Known] = {}

    def learn(key: str, told: Known) -> None:
        known[key] = known[key].with_what(told) if key in known else told

    for i in [*story.those_in(world, "Creature"), *story.those_in(world, "Outsider")]:
        descent, origin = i.has("descent"), i.has("geneticOrigin")
        if descent and descent.cls.name == "Parents":
            named = [descent[key] for key in ("firstParent", "secondParent")]
            learn(i.key, Known(origin, tuple(story.cast[name].key for name in named if name in story.cast)))
        elif descent or (i.entity == "Creature" and i.since == -math.inf) or i.has("hatchedSecond") == 0:
            learn(i.key, Known(origin or i.key, ()))
        else:
            learn(i.key, Known(origin))
    for given in story.worlds[world].written():
        for told in given["payload"]["introduces"]["lineages"] if given["payload"].get("introduces") else ():
            parents = tuple(told[key] for key in ("firstParentKey", "secondParentKey") if told[key])
            founder = told["foundedIn"] is not None
            origin = told["geneticOrigin"] or (told["key"] if founder else None)
            learn(told["key"], Known(origin, parents if parents or founder else None))
    for pairing, _ in pairings_in(story, story.worlds[world]):
        parents = tuple(side["parentKey"] for side in sides_of(pairing))
        for child in pairing["children"]:
            learn(child["childKey"], Known(child["geneticOrigin"], parents))
    return known


@dataclass(frozen=True)
class Couple:
    """Two who have paired in a story, or are meant to."""

    where: str  # what says so
    world: str
    keys: tuple[str, str]
    way: str | None  # the way of pairing, where that is said
    past: bool = False  # whether all there is of it is a child


def couples(story: Story) -> Iterator[Couple]:
    for world in story.worlds.values():
        for pairing, _ in pairings_in(story, world):
            first, second = sides_of(pairing)
            yield Couple(pairing.label, world.name, (first["parentKey"], second["parentKey"]), pairing["pairedBy"])
        for i in story.those_in(world.name, "Creature"):
            descent = i.has("descent")
            if i.is_pet and descent and descent.cls.name == "Parents":
                one, other = (story.cast[descent[key]] for key in ("firstParent", "secondParent"))
                yield Couple(descent.label, world.name, (one.key, other.key), None, past=True)
    for says, claim in story.claims():
        for made in claim.walk() if says == "must" else ():
            if made.cls.name == "PairingMade":
                one, other = story.cast[made["individual"]], story.cast[made["pairedWith"]]
                yield Couple(made.label, one.world, (one.key, other.key), None)


@enforces("Game 8")
def check_pets_pair_with_friends(o: Ontology, story: Story) -> Iterator[str]:
    """In every story, whoever has an egg met on a visit: one parent lives here and the other in another world, and what their homes
    agreed on says in which visit they met."""
    for couple in couples(story):
        here = {i.key: i.name for i in story.those_in(couple.world, "Creature")}
        living = [here[key] for key in couple.keys if key in here]
        if len(living) != 1:
            who = f"{listed(living)} both live here" if living else "neither lives here"
            yield f"{couple.where} is about two parents of whom {who}, but an egg comes only from a pet of this world and a friend's"
    for world in story.worlds.values():
        for pairing, _ in pairings_in(story, world):
            if pairing["inVisit"] is None:
                yield f"{pairing.label} doesn't say in which visit the two met"


@enforces("Game 9")
def check_pets_never_pair_with_kin(o: Ontology, story: Story) -> Iterator[str]:
    """In no story do two pets have an egg who share an ancestor or a genetic origin too few generations back, or of whom that
    isn't known."""
    asked = [way["notWithin"] for way in o.all("PairingDefinition") if way["notWithin"] is not None]
    for couple in couples(story):
        within = o.entry(couple.way)["notWithin"] if couple.way in o.entries else min(asked, default=None)
        if within is None:
            continue
        related = relation(known_in(story, couple.world), *couple.keys, within)
        if related == RELATED:
            yield f"{couple.where} is about {listed(couple.keys)} as parents, but they are close relatives"
        elif related == UNKNOWN and not couple.past:
            yield f"{couple.where} is about {listed(couple.keys)} as parents, but too little of their ancestry is known to rule out kin"


# What tells one part of a body from another, for life.
PART = ("block", "address", "onSide")


def body_problems(o: Ontology, i: Individual) -> Iterator[str]:
    """What is wrong with a body a story gives: parts attached to nothing, and what is settled about parts there are none of."""
    parts = {tuple(part[key] for key in PART): part for part in i.has("bodyParts") or ()}
    for (block, _, side), part in parts.items():
        above = {(block, part["onSprout"], one) for one in (side, "Original")}
        if part["onSprout"] is not None and not above & set(parts):
            yield f"{part.label} is attached to {part['onSprout']}, but there is no such part on its side or in the middle"
        for key, name in (("measures", "channel"), ("evidence", "direction")):
            yield from (f"{part.label}.{key} gives {twice} twice" for twice in repeated(one[name] for one in part[key]))
    for name in ("committedMeasures", "committedDirections", "committedJoins"):
        for record in i.has(name) or ():
            named = [tuple(record[key] for key in PART)]
            if name == "committedJoins":
                named.append(tuple(record[key] for key in ("joinedBlock", "joinedAddress", "joinedSide")))
                if named[0] == named[1]:
                    yield f"{record.label} joins a part with itself"
            yield from (f"{record.label} is about {' '.join(part)}, but it has no such part" for part in named if part not in parts)


# ---- What is asked of it ----


def check_inputs(o: Ontology, story: Story) -> Iterator[str]:
    """Every input can be sent, one after another, and asks for something that can be done."""
    for world in story.worlds.values():
        yield from sendable(o, story, world)
        yield from follows_a_visit(o, story, world)
        yield from about_a_child(story, world)
        for lost in world.told.get("loses") or ():
            if lost["payload"].cls not in o.kinds_of("Message"):
                yield f"{lost.label} got lost on the way, but only what another phone sends can"
        updates = [update["second"] for update in world.told.get("updates") or ()]
        yield from (f"{world.name} is updated at {second}, before it begins" for second in updates if second <= world.begins)


def sendable(o: Ontology, story: Story, world: World) -> Iterator[str]:
    ids: set[str] = set()
    moments: set[tuple[int, int]] = set()
    ailing = {ailment["serial"] for i in story.those_in(world.name, "Creature") for ailment in i.has("ailments") or ()}
    joined = {passage[key] for passage in passages_in(story, world) for key in ("onePlace", "otherPlace")}
    for given in world.written():
        payload = given["payload"]
        if given["inputId"] in ids:
            yield f"{given.label}.inputId is {given['inputId']} a second time, and the same id twice does nothing"
        ids.add(given["inputId"])
        if given["appliedSecond"] is not None:
            yield f"{given.label} has an appliedSecond, but nothing has been applied yet"
        if given["second"] <= world.begins:
            yield f"{given.label} is sent at {given['second']}, but the story begins at {world.begins}"
        for part in given.walk():
            yield from strangers(story, world.name, part)
        if payload.cls.name == "Found" and given["second"] != 0:
            yield f"{given.label} founds somebody at {given['second']}, but founders begin only in a world's first second"
        if payload.cls.name == "Act":
            yield from misfits(o, story, payload["action"], payload["participants"], payload.label, (given["second"],) * 2, "Caretaker")
            place = payload["participants"]["place"]
            if o.entry(payload["action"])["leavesOpen"] is not None and place is not None and place not in joined:
                yield f"{payload.label} is about a passage to {place}, but none leads there"
        if payload.cls.name == "WarningSeen" and payload["seenAilment"] not in ailing:
            yield f"{payload.label} names ailment {payload['seenAilment']}, but the story starts with no ailment of that serial"
    for given, second in world.sent():
        if (second, given["sequence"]) in moments:
            yield f"{given.label} has the same second and sequence as another input, so nothing says which comes first"
        moments.add((second, given["sequence"]))


def follows_a_visit(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """Whether what is told and asked about visits fits the visits there have been by then."""
    met: dict[str, tuple[str, str, int]] = {}  # by the visit's key: our pet, the guest's key, and how many events there were
    over: set[str] = set()
    for i in story.those_in(world.name, "World"):
        for visit in i.has("visits") or ():
            met[visit["visitKey"]] = visit["ourPet"], story.cast[visit["guest"]].key, len(visit["events"])
            over |= {visit["visitKey"]} if visit["endedSecond"] is not None else set()
    for given in world.in_order():
        payload = given["payload"]
        kind, where = payload.cls.name, payload.label
        if kind == "Meet":
            told = payload["introduces"]
            if payload["visitKey"] in met:
                yield f"{where} begins {payload['visitKey']} again, but no two visits have one key"
            if told["key"] not in {lineage["key"] for lineage in told["lineages"]}:
                yield f"{where} introduces {told['key']}, but its lineages leave out where that comes from"
            met[payload["visitKey"]] = payload["ourPet"], told["key"], 0
        elif kind == "VisitEvent":
            pet, guest, events = met.get(payload["visitKey"], (None, None, 0))
            if pet is None or payload["visitKey"] in over:
                yield f"{where} is part of {payload['visitKey']}, but that visit isn't under way then"
                continue
            if payload["eventNumber"] != events + 1:
                yield f"{where} is event {payload['eventNumber']} of its visit, but {events} came before it"
            met[payload["visitKey"]] = pet, guest, events + 1
            people = payload["participants"]
            pair = {story.cast[people[key]].key if people[key] in story.cast else None for key in ("doer", "other")}
            if pair != {story.cast[pet].key, guest}:
                yield f"{where} must be between {pet} and its guest, and nobody else"
            yield from misfits(o, story, payload["played"], people, where, (given["second"],) * 2)
            if (payload["outcome"] in ("Declined", "Failed")) != (payload["lastedSeconds"] == 0):
                yield f"{where} was {payload['outcome']} after {payload['lastedSeconds']} seconds, but only what never started lasted none"
        elif kind == "VisitEnds":
            if payload["endsVisit"] not in met:
                yield f"{where} ends {payload['endsVisit']}, but there was no such visit"
            over.add(payload["endsVisit"])
        elif kind == "Consent":
            ways, visit = o.entry(payload["pairedBy"])["meetIn"], payload["inVisit"]
            if ("Visit" if visit else "Home") not in ways:
                about = "about a visit" if visit else "about no visit"
                yield f"{where} is {about}, but {payload['pairedBy']} is for those who meet in a {ways[0]}"
            elif visit and met.get(visit, ())[:2] != (payload["pairsUp"], story.cast[payload["pairsWith"]].key):
                yield f"{where} is about {payload['pairsUp']} and {payload['pairsWith']}, but they didn't meet in {visit}"


def about_a_child(story: Story, world: World) -> Iterator[str]:
    """Whether every egg that is claimed was agreed on, for a home in this world, and goes to a place of that home."""
    agreed = {child["childKey"]: child for pairing, _ in pairings_in(story, world) for child in pairing["children"]}
    homes = {home.name: home.key for home in story.those_in(world.name, "Home")}
    for given in world.written():
        payload = given["payload"]
        if payload.cls.name != "ClaimEgg":
            continue
        child, place = agreed.get(payload["claimsChild"]), payload["location"].get("inPlace")
        if child is None or child["forHome"] not in homes.values():
            yield f"{payload.label} claims {payload['claimsChild']}, but nothing agreed on gives a home in {world.name} that child"
        elif place in story.cast and homes.get(story.cast[place].has("home")) != child["forHome"]:
            yield f"{payload.label} puts {payload['claimsChild']} in {place}, which isn't in the home it is for"


def misfits(
    o: Ontology,
    story: Story,
    event: str,
    people: Entry | None,
    where: str,
    span: tuple[int, int],
    doer: str | None = None,
    mind: str | None = None,
) -> Iterator[str]:
    """What is wrong with who and what takes part in an action, at some moment of a span.

    With a `doer` every role must be filled, and by that sort of doer.
    """
    can, action, (first, last) = reach(o), o.entry(event), span
    named = {role: people[key] for role, key in ROLES.items() if people and people[key]}
    if mind:
        if named.get("Doer", mind) != mind:
            yield f"{where} asks {mind}, but has {named['Doer']} do it"
            return
        named = {"Doer": mind, **named}
    if action.cls.name != "ActionDefinition":
        if set(named) - {"Place"}:
            yield f"{where} names a {sorted(set(named) - {'Place'})[0]}, but {event} happens by itself"
        return
    roles = {"Doer", *action["involves"]}
    if doer and action["performedBy"] != doer:
        yield f"{where} has a {doer} do {event}, but only a {action['performedBy']} can"
        return
    for role in sorted(set(named) ^ roles if doer else set(named) - roles):
        yield f"{where} {'names' if role in named else 'needs'} a {role}, but {event} involves {', '.join(sorted(roles))}"
    individuals = {role: story.cast[name] for role, name in named.items()}
    absent = [i.name for i in individuals.values() if i.since > last or i.until < first]
    yield from (f"{where} speaks of {name}, who isn't there at {last}" for name in absent)
    fits = [scene for scene in can.done[event] if all(scene.kind(role) in i.sorts(o, last) for role, i in individuals.items())]
    if not fits and set(named) <= roles:
        who = ", ".join(f"{role} {i.name} ({i.sort})" for role, i in individuals.items())
        yield f"{where} speaks of {event} with {who or 'anyone'}, but that can never be done"


# ---- What comes of it ----


def check_claims(o: Ontology, story: Story) -> Iterator[str]:
    """Every claim is about something that can be, and that the story doesn't start with."""
    for says, claim in story.claims():
        kind = claim.cls.name
        if says == "mustNever" and kind in ("PossibleOutcome", "SameLife"):
            yield f"{claim.label} is a {kind}, which only makes sense as something that must be"
        if kind == "SameLife":
            yield from closings(story, claim)
        for simple in claim.walk():
            if simple.cls.name == "Comparison":
                yield from comparison_problems(o, story, simple)
            elif simple.cls.name == "Incident":
                yield from incident_problems(o, story, simple, settled=says == "must" and kind != "OneOfSeveral")
            elif simple.cls.name in ABOUT_SOMEBODY:
                yield from ABOUT_SOMEBODY[simple.cls.name](o, story, simple, says == "must")


def recognition_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who = story.cast[claim["recognized"]]
    inputs = [given["payload"] for given in story.worlds[who.world].written() if given["inputId"] == claim["broughtBy"]]
    if not inputs or inputs[0].cls.name != "Meet":
        yield f"{claim.label} speaks of {claim['broughtBy']}, which introduces nobody to {who.world}"
    elif (inputs[0]["introduces"]["key"] == who.key) != must:
        yield f"{claim.label} can't be so: {claim['broughtBy']} introduces {inputs[0]['introduces']['key']}, and {who.name} is {who.key}"


def related_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    one, other, within = story.cast[claim["individual"]], story.cast[claim["relatedTo"]], o.entry(claim["pairedBy"])["notWithin"]
    if one.world != other.world:
        yield f"{claim.label} is about {one.name} and {other.name}, but no world knows both under these names"
    elif within is None:
        yield f"{claim.label} asks whether two are close relatives, but {claim['pairedBy']} doesn't"
    elif (relation(known_in(story, one.world), one.key, other.key, within) == RELATED) != must:
        yield f"{claim.label} can't be so: by where they come from, {one.name} and {other.name} are{"n't" if must else ''} close relatives"


def paired_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    one, other = story.cast[claim["individual"]], story.cast[claim["pairedWith"]]
    if one.world != other.world:
        yield f"{claim.label} is about {one.name} and {other.name}, but no world knows both under these names"
        return
    if not must:
        return
    world = story.worlds[one.world]
    pairs = [(p, done) for p, done in pairings_in(story, world) if {side["parentKey"] for side in sides_of(p)} == {one.key, other.key}]
    asked = [given["payload"] for given in world.written() if given["payload"].cls.name == "Consent"]
    if any({consent["pairsUp"], consent["pairsWith"]} == {one.name, other.name} for consent in asked):
        return  # then this home's own yes is for the simulation to give or not
    yes = approvals_in(story, world)
    missing = {side["homeKey"] for p, _ in pairs for side in sides_of(p) if side["homeKey"] not in yes.get(p["pairingKey"], ())}
    if not pairs:
        yield f"{claim.label} can never be so: nobody ever asks for it"
    elif len({said(p) for p, _ in pairs}) > 1:
        yield f"{claim.label} can never be so: what the homes approved isn't the very same pairing"
    elif missing and not any(done for _, done in pairs):
        yield f"{claim.label} can never be so: {listed(sorted(missing))} never approves it here"


def approvals_in(story: Story, world: World) -> dict[str, set[str]]:
    """By each pairing's key, the homes whose yes is saved in a world or gets there."""
    saved = [proposal for i in story.those_in(world.name, "World") for proposal in i.has("proposals") or ()]
    arriving = [proposal for given in world.written() if (proposal := given["payload"].get("proposal"))]
    yes: dict[str, set[str]] = {}
    for proposal in saved + arriving:
        yes.setdefault(proposal["pairingKey"], set()).add(proposal["approvedBy"])
    return yes


def claimed_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    home = story.cast[claim["claimedBy"]]
    agreed = {
        child["childKey"]: child["forHome"] for pairing, _ in pairings_in(story, story.worlds[home.world]) for child in pairing["children"]
    }
    if must and agreed.get(claim["childKey"]) != home.key:
        yield f"{claim.label} can never be so: nothing agreed on gives {home.name} the child {claim['childKey']}"
    asked = [given["payload"]["claimsChild"] for given in story.worlds[home.world].written() if given["payload"].cls.name == "ClaimEgg"]
    if must and agreed.get(claim["childKey"]) == home.key and claim["childKey"] not in asked:
        yield f"{claim.label} can never be so: nobody ever claims {claim['childKey']}"


def kept_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    home = story.cast[claim["keptBy"]]
    world = story.worlds[home.world]
    kept = {reservation["childKey"] for reservation in home.has("reservations") or ()}
    wished = any(given["payload"].cls.name == "Consent" for given in world.written())
    if must and not wished and claim["childKey"] not in kept:
        yield f"{claim.label} can never be so: nobody there wishes for a child, and {home.name} keeps no place for {claim['childKey']}"


def lives_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who, home = story.cast[claim["individual"]], story.cast[claim["livesIn"]]
    if who.world != home.world or who.entity != "Creature":
        yield f"{claim.label} is about {who.name} living in {home.name}, but only somebody of the same world can"
    if claim["atSecond"] <= story.begins(home.name):
        yield f"{claim.label} only says where {who.name} is as the story begins, so it shows nothing"


def dies_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who = story.cast[claim["dies"]]
    if must and who.is_pet and who.sorts(o, claim["bySecond"]) == ("Egg",) and not o.is_lifted("Game 10"):
        yield f"{claim.label} can never be so: {who.name} is an egg until then, and an egg never dies"


def circumstance_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who, circumstance = story.cast[claim["individual"]], o.entry(claim["inCircumstance"])
    if not must:
        return
    # Which generation is the first with room for it depends on numbers that are tuned. That no founder has does not.
    if circumstance["beyondFounders"] and generation(known_in(story, who.world), who.key) == 0:
        yield f"{claim.label} can never be so: {circumstance.name} is beyondFounders, and {who.name} is one"
    reasons = [reach(o).obstacle(circumstance["onlyWhen"], Scene({"Self": ("Self", sort)})) for sort in who.sorts(o, claim["atSecond"])]
    if all(reasons):
        yield f"{claim.label} can never be so: {reasons[0]}"


def carries_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who = story.cast[claim["individual"]]
    sets = [inherited for name in ("firstSet", "secondSet") if (inherited := who.has(name))]
    names = {
        part[key] for inherited in sets for part in inherited.walk() for key in ("gene", "block", "quality", "unknownName") if part.get(key)
    }
    if sets and must and claim["carries"] not in names:
        yield f"{claim.label} can never be so: nothing {who.name} inherited is called {claim['carries']}"


def part_problems(o: Ontology, story: Story, claim: Entry, must: bool = True) -> Iterator[str]:
    """Whether somebody could have the part that is spoken of: one its body starts with, or that something it inherited grows into."""
    who, place = story.cast[claim["bodyOf"]], (claim["block"], claim["address"])
    sets = [inherited for name in ("firstSet", "secondSet") if (inherited := who.has(name))]
    given = [block for inherited in sets for block in inherited["blocks"] if block["block"] == claim["block"]]
    if parts := who.has("bodyParts"):
        there = {(part["block"], part["address"]) for part in parts}
    elif given:
        there = {(block["block"], sprout["address"]) for block in given for sprout in block["sprouts"]}
    else:
        founds = o.entry(who.kind)["foundsWith"] if who.kind in o.entries else ()
        there = {(block["block"], sprout["address"]) for block in founds for sprout in block["foundsSprouts"]}
    if must and place not in there:
        yield f"{claim.label} speaks of {' '.join(place)}, but nothing {who.name} has grows such a part"


# What to look at in each claim about somebody.
ABOUT_SOMEBODY = {
    "Recognition": recognition_problems,
    "Related": related_problems,
    "PairingMade": paired_problems,
    "ChildClaimed": claimed_problems,
    "PlaceKept": kept_problems,
    "LivesIn": lives_problems,
    "Dies": dies_problems,
    "InCircumstance": circumstance_problems,
    "Carries": carries_problems,
    "PartClaim": part_problems,
}


def closings(story: Story, claim: Entry) -> Iterator[str]:
    begins = max((world.begins for world in story.worlds.values()), default=0)
    for second in claim["sameWhenClosedAt"]:
        if not begins < second < claim["bySecond"]:
            yield f"{claim.label} closes the app at {second}, which is not between the start of the story and its bySecond"


def comparison_problems(o: Ontology, story: Story, claim: Entry) -> Iterator[str]:
    more, less = claim["more"], claim["less"]
    asks = {"LevelObservation": "levelOf", "MeasureObservation": "measureOf", "ExpectationObservation": "expectationIn"}
    key = asks.get(more.cls.name)
    if more.cls is not less.cls or (key and more[key] != less[key]):
        yield f"{claim.label} compares two different things: give more and less of the same"
        return
    if said(more) == said(less):
        yield f"{claim.label} compares something with itself"
        return
    for observation in (more, less):
        yield from observation_problems(o, story, observation)
        if observation.cls.name == "ExpectationObservation" and observation["mindOf"] == observation["expectedOf"]:
            yield f"{observation.label} asks what {observation['mindOf']} expects of itself, but nobody ever learns that"
    if all(is_given(o, story, observation) for observation in (more, less)):
        yield f"{claim.label} only compares what the story starts with, so it shows nothing"
    if more.cls.name == "ExpectationObservation":
        can = reach(o)
        better = can.expects(more["expectationIn"], "Good", sort_of(o, story, more["expectedOf"]))
        worse = can.expects(less["expectationIn"], "Bad", sort_of(o, story, less["expectedOf"]))
        if not better and not worse:
            yield (
                f"{claim.label} can never be so: nothing teaches a creature good {more['expectationIn']} of {more['expectedOf']}, "
                f"or bad of {less['expectedOf']}"
            )


def sort_of(o: Ontology, story: Story, cue: str) -> str | None:
    """What a cue counts as in what can be expected: an individual, a kind, or an action or happening."""
    if cue in story.cast:
        return story.cast[cue].sort
    return "Creature" if is_a(o, cue, "Species") else cue


def observation_problems(o: Ontology, story: Story, observation: Entry) -> Iterator[str]:
    second = observation["atSecond"]
    about = {observation.get(key) for key in ("whose", "bodyOf", "mindOf", "expectedOf")} & set(story.cast)
    if any(second < story.begins(name) for name in about):
        yield f"{observation.label} looks at {second}, before the story begins"
    if len({story.cast[name].world for name in about}) > 1:
        yield f"{observation.label} asks one world about somebody in another: worlds know each other's only as Outsiders"
        return
    for i in (story.cast[name] for name in sorted(about)):
        # What is gone can still be remembered, but nobody can have met what hasn't come yet.
        if second < i.since or (second > i.until and observation.get("whose") == i.name):
            yield f"{observation.label} speaks of {i.name}, who isn't there at {second}"
    if observation.cls.name == "LevelObservation":
        quantity, owner = observation["levelOf"], story.cast[observation["whose"]]
        if is_a(o, quantity, "Signal"):
            yield f"{observation.label} reads {quantity}, but a signal is only there while something gives it off: read what it does"
        elif all(reach(o).range(sort, quantity) is None for sort in owner.sorts(o, second)):
            yield f"{observation.label} reads {quantity}, which {owner.name} doesn't have"
    elif observation.cls.name == "MeasureObservation":
        yield from part_problems(o, story, observation)
    elif observation.cls.name == "InclinationObservation":
        action, people = observation["inclinationTo"], observation["involving"]
        yield from misfits(o, story, action, people, observation.label, (second, second), doer="Creature", mind=observation["mindOf"])


def is_given(o: Ontology, story: Story, observation: Entry) -> bool:
    """Whether an observation says no more than what the story starts with: at its start, or of a gene it gives."""
    who = next(observation[key] for key in ("whose", "bodyOf", "mindOf") if observation.get(key))
    if observation["atSecond"] <= story.begins(who):
        return True
    if observation.cls.name != "LevelObservation" or story.cast[observation["whose"]].since > -math.inf:
        return False
    owner, quantity = story.cast[observation["whose"]], observation["levelOf"]
    if quantity in (owner.has("committedTraitLevels") or {}):
        return True
    return is_a(o, quantity, "Gene") and owner.has("firstSet") is not None and owner.has("secondSet") is not None


def incident_problems(o: Ontology, story: Story, claim: Entry, settled: bool) -> Iterator[str]:
    event, outcome, people = claim["takesPlace"], claim["endingAs"], claim["involving"]
    named = [people[key] for key in ROLES.values() if people and people[key]]
    begins = min((story.begins(name) for name in named or story.cast), default=0)
    if len({story.cast[name].world for name in named}) > 1:
        yield f"{claim.label} is about {listed(named)}, but no world knows them all under these names"
        return
    if claim["fromSecond"] <= begins:
        yield f"{claim.label} looks from {claim['fromSecond']} on, but only what ends after {begins} is part of the story"
    yield from misfits(o, story, event, people, claim.label, (claim["fromSecond"], claim["bySecond"]))
    action = o.entry(event) if is_a(o, event, "Action") else None
    if outcome == "Declined" and not (action and action["declinedWhen"]):
        yield f"{claim.label} speaks of {event} being Declined, but nobody ever declines that"
    if action is None and outcome not in (None, "Completed"):
        yield f"{claim.label} speaks of {event} being {outcome}, but a happening is always Completed"
    if not settled or outcome in ("Failed", "Declined"):
        return
    doers = [people["doer"]] if people and people["doer"] else list(story.cast)
    for i in (story.cast[name] for name in doers if name in story.cast):
        for name in ("currentIntent", "currentActivity"):
            if (started := i.has(name)) and started["action"] == event:
                yield f"{claim.label} is meant to show {event}, but {i.name} already has that as its {name} when the story begins"


def check_nothing_is_assumed(o: Ontology, story: Story) -> Iterator[str]:
    """No creature starts with an impression of what a claim says it will come to expect, want or do something with.

    An impression that isn't what a claim is about is fine: a story about a touch can start with whom a pet trusts.
    """
    for _, claim in story.claims():
        for part in claim.walk():
            for mind, cues in relied_on(story, part):
                for start in story.cast[mind].components.values():
                    learned = [(r, {r["cue"]}) for r in start.values.get("impressions", ())]
                    learned += [(r, set(r["cues"])) for r in start.values.get("traces", ())]
                    for record, about in learned:
                        for cue in sorted(about & cues):
                            yield (
                                f"{record.label}: {mind} starts with an impression of {cue}, but {part.label} is meant to show how it "
                                "comes by one. Let that happen in the story"
                            )


def relied_on(story: Story, part: Entry) -> Iterator[tuple[str, set[str]]]:
    """Each creature whose expectations decide a claim, with everything those are about."""
    if part.cls.name == "ExpectationObservation":
        yield part["mindOf"], with_kinds(story, {part["expectedOf"]})
    elif part.cls.name in ("InclinationObservation", "Incident"):
        people = part["involving"]
        named = {people[key] for key in ROLES.values() if people and people[key]}
        named |= {part["mindOf"]} if part.cls.name == "InclinationObservation" else set()
        event = part["inclinationTo"] if part.cls.name == "InclinationObservation" else part["takesPlace"]
        # An incident that doesn't name a creature could be any creature's doing.
        minds = [name for name in sorted(named) if story.cast[name].entity == "Creature"]
        minds = minds or [i.name for i in story.cast.values() if i.entity == "Creature"]
        for mind in minds:
            yield mind, {event} | with_kinds(story, named - {mind})


def with_kinds(story: Story, names: set[str]) -> set[str]:
    return names | {story.cast[name].kind for name in names if name in story.cast and story.cast[name].kind}


def check(o: Ontology) -> list[str]:
    """What is wrong with the stories. Each stage relies on the one before it, so the first to find something is the last."""
    stories, problems = read_all(o)
    kept = [check_pets_pair_with_friends, check_pets_never_pair_with_kin]
    for checks in ([check_start], [check_inputs, check_claims, check_nothing_is_assumed, *kept]):
        if problems:
            break
        problems += [f"{s.file}: {problem}" for s in stories for one in checks for problem in one(o, s)]
    return list(dict.fromkeys(problems))
