"""Reads the stories in ontology/samples/stories, and checks that they can be told at all.

A story is how a world starts, what is asked of it, and what must or must never come of that. Its world is written with the same
entities, components and records as a save, so a story that passes shows that the ontology can describe that life. A story of several
worlds has all that for each of them. Every world has its own clock, so a moment is always one of the world somebody is in.

Nothing lives a story yet, because there is no simulation. What is checked here is that it is well formed, that nothing it claims is
impossible, and that it doesn't start with what it is meant to show. Whether it comes true is for the simulation to show: the
stories will be its acceptance tests.

A story holds moments and genomes, and whether those could have come about rests on numbers that are tuned: how old an adult is, how much a
family gains in a generation. When one of these no longer bears a story out, that is Outdated and not a problem. The build says which story
and which number, and goes on.
"""

from __future__ import annotations

import math
import re
from collections.abc import Iterable, Iterator, Mapping
from dataclasses import dataclass, field, replace
from pathlib import Path
from typing import Any

from rdflib import RDF, SH, Graph, URIRef
from rdflib.term import Node

from .agreeing import When, dealings, family_problems, pairings_in, place_of, prospects, said_anywhere, told_twice, when
from .causality import CREATURES, GROUP, Reach, Scene, fewest_generations, is_a, reach
from .inheritance import (
    NEARLY,
    SPROUTS,
    body_problems,
    depth,
    gained_per_passing,
    has_skin,
    is_core,
    means,
    other_meanings,
    repeated,
    room_for,
    rooms,
)
from .kinship import (
    APART,
    RELATED,
    UNKNOWN,
    Known,
    as_agreed,
    generation,
    learn,
    learn_told,
    listed,
    most_occurrences,
    relation,
    said,
    set_problems,
    sides_of,
)
from .model import (
    DIRECTIONS,
    LIFE,
    SAMPLES,
    Component,
    Entry,
    JsonObject,
    Ontology,
    Outdated,
    Reader,
    enforces,
    expand,
    name_of,
    named_in,
    once,
    parse_json,
    shown,
    with_rule,
)
from .occasions import day_problems, is_about_somebody, odd_days
from .population import ABOUT_GROUPS, asking_problems, check_no_pet_was_skipped, size_problems, start_problems, what_following_brings
from .structure import SECONDS_IN_A_DAY, Holding, lacks, old_age_of, reached, refusals, refuses
from .structure import told as told_of

STORIES = f"{SAMPLES}/stories"
SECONDS_IN_AN_HOUR = 60 * 60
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
    "ThingBrought": ("ThingAbroad", None),
    "ClaimEgg": ("Creature", None),
    "Settle": ("Population", None),
    "Follow": ("Creature", None),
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
    "refusesBefore",
    "changedSecond",
    "livedUntilSecond",
    "firstYoungSecond",
    "unfollowedSecond",
    "toldSecond",
    "metSecond",
    "togetherSecond",
    "apartSecond",
    "nearSecond",
    "nearSeenSecond",
    "heardSecond",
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
        """What it counts as in what can happen, as it begins here: an egg, a creature, a guest, a caretaker or its own kind. The lives of
        a cohort count as creatures."""
        if self.entity in ("Creature", "Cohort"):
            return "Creature" if self.has("hatchedSecond") is not None else "Egg"
        return {"Caretaker": "Caretaker", "Outsider": "Guest", "Population": GROUP}.get(self.entity, self.kind)

    def sorts(self, o: Ontology, by: float = math.inf) -> tuple[str | None, ...]:
        """Everything it can count as up to some second. An egg can hatch on the way, but not before its species lets it."""
        if self.sort != "Egg":
            return (self.sort,)
        old = max(0.0, by - self.has("beganSecond")) / SECONDS_IN_A_DAY
        ready = reach(o).obstacle(o.entry(self.kind)["hatchesWhen"], Scene({"Self": ("Self", "Egg")}, ages=(0.0, old))) is None
        return CREATURES if ready else ("Egg",)

    def not_hatched_by(self, o: Ontology, second: float) -> str | None:
        """Which numbers keep it an egg up to some second, though it can hatch later. None when they don't."""
        if self.sorts(o, second) == self.sorts(o):
            return None
        return f"by today's {stages_in(o, o.entry(self.kind)['hatchesWhen'])} {self.name} can't have hatched by {second:.0f}"

    def has(self, name: str) -> object:
        """One field of what it starts with, or None."""
        return next((c[name] for c in self.components.values() if name in c.values), self.brings.get(name))


@dataclass(frozen=True)
class World:
    """One world of a story: when that begins there, and what gets to it. `told` is the story itself when it is the only one."""

    name: str
    begins: int  # the last second that has been lived. One before the first when nothing has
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
        story.worlds[name] = World(name, -1 if begins is None else begins, told)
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
        # What is brought to a visit from here is no newcomer.
        if name is None or payload is None or payload.cls.name not in BRINGS or payload.get("ourThing"):
            yield f"{arrival.label} says {name} is brought by {arrival['broughtBy']}, which is no input that brings anyone or anything"
        elif name in story.cast or name in o.entries:
            yield f"{arrival.label} brings {name}, but that is already the name of something else"
        else:
            cls, kind = BRINGS[payload.cls.name]
            since, brings = given["second"] or 0, what_it_brings(o, story, world, payload, given["second"] or 0)
            kind = payload[kind] if kind else brings.get("species") or brings.get("thingKind")
            story.cast[name] = Individual(name, cls, kind, since, brings={"beganSecond": since, **brings}, world=world.name)
            graph.add((LIFE[name], RDF.type, LIFE[cls]))
    for world in story.worlds.values():
        for given in world.told["inputs"]:
            gone = given["payload"].get("removesThing") if given["payload"] else None
            if gone in story.cast:
                story.cast[gone] = replace(story.cast[gone], until=given["second"] or 0)


def what_it_brings(o: Ontology, story: Story, world: World, payload: Entry, second: int) -> dict[str, Any]:
    """What is certain about somebody an input brings: an egg had lain somewhere for a while, a visitor says who it is, and a child is
    as was agreed."""

    def began(species: str | None) -> int:
        lain = o.entry(species)["foundAtDay"] if o.is_kind_of(species or "", "SpeciesDefinition") else 0
        return second - round(lain * SECONDS_IN_A_DAY)

    if payload.cls.name == "Found":
        return {"beganSecond": began(payload["founds"]), "isFounder": True}
    if payload.cls.name == "AddPlace":
        return {"home": payload["toHome"]}
    if payload.cls.name == "Settle":
        return {"livesBy": payload["settlesBy"], "settles": payload["settles"], "settlesIn": payload["settlesIn"]}
    if payload.cls.name == "Follow":
        return what_following_brings(story, payload)
    if payload.cls.name == "ThingBrought" and (told := payload["bringsAlong"]):
        return {"thingKind": told["broughtKind"]}
    if payload.cls.name == "Meet" and (told := payload["introduces"]):
        return {"key": told["key"], "species": told["looks"]["species"] if told["looks"] else None}
    if payload.cls.name == "ClaimEgg":
        key = payload["claimsChild"]
        for prospect in (one for one in prospects(story, world) if key in one.children):
            if prospect.pairing:
                child = next(child for child in prospect.pairing["children"] if child["childKey"] == key)
                brought = {name: child[name] for name in CHILD if child[name] is not None}
                return {"key": key, "beganSecond": began(child["species"]), **brought}
            # What two of one home will have isn't worked out yet, except that it is of the kind of one of them.
            kinds = {i.kind for i in story.cast.values() if i.key in prospect.parents and i.kind}
            species = min(kinds, default=None)
            return {"key": key, "beganSecond": began(species), "species": species}
        return {"key": key}
    return {}


# What a pairing settles about a child before it begins.
CHILD = ("species", "geneticOrigin", "firstSet", "secondSet")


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
# What the shapes refuse nothing of is so whatever rules are lifted. Otherwise the rules that held belong to it.
type Written = tuple[Graph, Graph, frozenset[tuple[str, str | None]], str, bytes, Holding]
SOUND: dict[Written, Story] = {}


def as_written(o: Ontology, path: Path, written: bytes, holding: Holding = None) -> Written:
    named = {name.decode() for name in re.findall(rb"life:(\w+)", written)}
    classes = frozenset((name, o.entries[name].cls.name if name in o.entries else None) for name in named)
    return o.schema, o.shapes, classes, path.relative_to(o.root).as_posix(), written, holding


def read_all(o: Ontology) -> tuple[list[Story], list[str]]:
    """Every story, held to the shapes together: those of the samples, and those of the direction laid over them."""
    written = {path: path.read_bytes() for path in sorted((o.root / "ontology" / STORIES).glob("*.jsonld"))}
    paths = [path for path in written if not o.without.skips or not named_in(written[path]) & o.without.skips]
    if o.direction:
        paths += sorted((o.root / "ontology" / SAMPLES / DIRECTIONS / o.direction / "stories").glob("*.jsonld"))
    if not paths:
        return [], [f"there are no stories in ontology/{STORIES}"]
    stories: dict[str, Story] = {}
    problems: list[str] = []
    told = Graph()
    new: dict[Written, Story] = {}
    for path in paths:
        known, graph = as_written(o, path, written[path] if path in written else path.read_bytes()), None
        if (story := SOUND.get(known) or SOUND.get((*known[:-1], o.holding()))) is None:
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
        results = refusals(o, told, beside=classes)
        for problem in told_of(o, results):
            story = next((s for s in stories.values() if problem.startswith(s.name)), None)
            problems.append(f"{story.file}: {problem}" if story else problem)
        if not problems:
            SOUND.update({(*known[:-1], o.holding()): story for known, story in new.items()} if refuses(results) else new)
    return list(stories.values()), problems


# ---- What a story starts with ----


def check_start(o: Ontology, story: Story) -> Iterator[str]:
    """Everyone is complete enough to be there, and has only what one of its kind can have."""
    can = reach(o)
    worlds = [i for i in story.cast.values() if i.entity == "World"]
    if not worlds:
        yield "must start with exactly one World, or name each in worlds. Without a lastBoundary nothing in it has been lived yet"
        return
    for i in story.cast.values():
        if i.since > -math.inf:
            continue
        for component in (c for c in o.components() if i.entity in c.owned_by):
            yield from incomplete(i, component)
        yield from mistakes(o, can, story, i)
        if i.entity == "Creature":
            yield from impossible_lives(o, story, i)
    for world in story.worlds.values():
        yield from family_problems(o, story, world)
        yield from passage_problems(story, world)
        yield from left_nowhere(story, world)
        yield from visit_problems(o, story, world)
        yield from start_problems(o, story, world)
        yield from odd_relations(o, story, world)
        yield from odd_days(o, story, world)
    yield from other_meanings(genomes(story), dict(meant_by_founders(o)))  # a copy of its own, to which it adds
    yield from other_qualities(o, story)
    yield from told_twice(((pairing["pairingKey"], pairing) for pairing in said_anywhere(story)), "the one pairing")
    yield from told_twice(((side["offerKey"], side) for side in said_anywhere(story, "Contribution")), "the one offer")
    yield from told_twice(shared_anywhere(story), "the one event")
    yield from told_twice(brought_anywhere(story), "the one thing")


@once
def meant_by_founders(o: Ontology) -> dict[tuple[str, str], tuple[str, str]]:
    """What founders have at each address, by block and address, and where that is written."""
    return {
        (block["block"], one["address"]): (means(one), one.label)
        for sort in o.all("SpeciesDefinition") + o.all("LineDefinition")
        for block in sort["foundsWith"]
        for one in block["foundsAlleles"] + block["foundsSprouts"]
    }


@once
def spoken_of_by_founders(o: Ontology) -> dict[tuple[str, str], set[str]]:
    """Every channel and direction that a founder's sprout has a level for, by block and address."""
    founders: dict[tuple[str, str], set[str]] = {}
    for sort in o.all("SpeciesDefinition") + o.all("LineDefinition"):
        for block in sort["foundsWith"]:
            for sprout in block["foundsSprouts"]:
                founders.setdefault((block["block"], sprout["address"]), set()).update(qualities(sprout))
    return founders


def other_qualities(o: Ontology, story: Story) -> Iterator[str]:
    """Where a sprout speaks of a channel or direction that what it comes from doesn't. No mutation adds or takes away one of these, so
    whatever a founder's sprout has there is all that any descendant's can. What a story leaves out of a sprout is only untold."""
    founders = spoken_of_by_founders(o)
    for block in genomes(story):
        there = {sprout["address"]: sprout for sprout in block["sprouts"]}
        for sprout in there.values():
            has, known = qualities(sprout), founders.get((block["block"], sprout["address"]))
            if sprout["copiedFromBlock"]:  # what it was made from is in another block, and founders of that say what it can speak of
                known = founders.get((sprout["copiedFromBlock"], sprout["copiedFrom"]))
            elif (source := there.get(sprout["copiedFrom"] or "")) and qualities(source) != has:
                yield f"{sprout.label} speaks of other things than {source['address']}, from which it was made, but nothing changes that"
            elif known is not None and has - known:
                # Founders may have had it when the story was written, so this is no mistake of the story's.
                more = listed(sorted(has - known))
                yield Outdated(f"{sprout.label} speaks of {more}, but in today's {block['block']} no founder's {sprout['address']} does")


def qualities(sprout: Entry) -> set[str]:
    levels = next(names[2] for names in SPROUTS.values() if names[2] in sprout.cls.fields)
    return {level["quality"] for level in sprout[levels]}


def genomes(story: Story) -> Iterator[Entry]:
    """Every block that is written anywhere in a story: of whoever is in it, agreed on, offered, or lost on the way."""
    started = [component for i in story.cast.values() for component in i.components.values()]
    yield from (part for entry in [story.entry, *started] for part in entry.walk() if part.cls.name == "Block")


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
                if o.is_kind_of(i.kind or "", "SpeciesDefinition"):
                    without = [quantity for quantity in value if lacks(o, o.entry(i.kind), quantity)]
                    yield from (f"{i.name}.{f.name} gives it {quantity}, which no {i.kind} has" for quantity in without)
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
            yield from unseen(o, part)
            yield from odd_standings(o, part)
    yield from odd_lives(story, i)
    yield from unsettled(o, i)
    if i.sort == "Egg" and i.kind in o.entries and not o.entry(i.kind)["hatchesWhen"]:
        yield Outdated(f"{i.name} is an egg, but by today's {i.kind}.hatchesWhen there is nothing to wait for, so it would have hatched")
    if "Genome" in i.components:
        yield from set_problems(o, i.components["Genome"])
    yield from body_problems(o, i)


def odd_standings(o: Ontology, part: Entry) -> Iterator[str]:
    """What is wrong with who is said to have come in where: exactly one is first, everybody who was in it has a place of their own, and
    only a contest that was Completed has any of that."""
    if part.cls.name not in ("Occurrence", "Experience"):
        return
    event, standings, people = o.entry(part["event"]), part["standings"], part["participants"]
    contest = event.cls.name == "ActionDefinition" and event["contest"] is not None
    outcome = part.get("outcome")
    if not standings:
        if contest and outcome == "Completed":
            yield f"{part.label} is a contest that was Completed, so it says in standings how everybody did"
        return
    if not contest:
        yield f"{part.label} has standings, but {event.name} is no contest"
        return
    if outcome not in (None, "Completed"):
        yield f"{part.label} has standings, but nobody does better in one that was {outcome}"
    if sorted(one["rank"] for one in standings) != list(range(1, len(standings) + 1)):
        yield f"{part.label}.standings has ranks {listed(str(one['rank']) for one in standings)}, but one is first, and each has a place"
    inside = {people["other"], *people["rivals"], *([people["doer"]] if event["performedBy"] == "Creature" else [])} - {None}
    if sorted(inside) != sorted(one["contestant"] for one in standings):
        placed = listed(sorted(one["contestant"] for one in standings))
        yield f"{part.label}.standings is about {placed}, but in it were {listed(sorted(inside))}"


def unsettled(o: Ontology, i: Individual) -> Iterator[str]:
    """Where a level is settled for good and the one that is worked with says something else. Then two who read the same body would see two.
    What is settled in a body part by part is looked at with that body."""
    fields = {f.name: f for component in o.components() for f in component.fields.values()}
    for f in (f for f in fields.values() if f.locked_by and f.keyed_by):
        for name, level in (i.has(f.locked_by) or {}).items():
            if (now := (i.has(f.name) or {}).get(name)) != level:
                says = f"says nothing of it in {f.name}" if now is None else f"has {now:g} in {f.name}"
                yield f"{i.name}.{f.locked_by} settles {name} at {level:g} for good, but it {says}"


def left_nowhere(story: Story, world: World) -> Iterator[str]:
    """Whoever and whatever isn't in any place, however deep it is inside or held by something: in a circle, or in what is gone."""
    here = {i.name: i for i in story.cast.values() if i.world == world.name and i.since == -math.inf}
    for i in here.values():
        if i.has("goneSecond") is not None:
            left = next((name for name in ("whereabouts", "stateLevels") if i.has(name)), None)
            yield from [f"{i.name} is gone, so it has no {left} any more"] if left else []
            continue
        where, passed = i.has("whereabouts"), [i.name]
        while where is not None and (into := where.get("insideThing") or where.get("heldBy")) in here:
            if into in passed:
                yield f"{i.name} is in no place: {listed(passed)} are in one another, in a circle"
                break
            passed.append(into)
            if here[into].has("goneSecond") is not None:
                yield f"{i.name} is in {into}, but that is gone, and whoever is in something gets out before it goes"
                break
            where = here[into].has("whereabouts")


def strangers(story: Story, world: str, part: Entry) -> Iterator[str]:
    """Whoever a part names that is in another world. An id means something only in its own."""
    for f in part.cls.fields.values():
        value = part[f.name] if f.kind == "reference" else None
        for name in value if isinstance(value, tuple) else (value,):
            if name in story.cast and story.cast[name].world != world:
                yield f"{part.label}.{f.name} names {name}, who is in another world: worlds know each other's only by key, as an Outsider"


def odd_lives(story: Story, i: Individual) -> Iterator[str]:
    """What is wrong with who somebody is and where they come from."""
    began = i.has("beganSecond") or 0
    if i.has("hatchedSecond") is not None and began > i.has("hatchedSecond"):
        yield f"{i.name} hatched before it began"
    for part in (part for component in i.components.values() if i.entity == "Creature" for part in component.walk()):
        early = [name for name in part.cls.fields if name in PAST and part[name] is not None and part[name] < began]
        yield from (f"{part.label}.{name} is {part[name]}, but {i.name} only began at {began}" for name in early if name != "hatchedSecond")
        if part.cls.name == "Ailment" and part["playerSawSecond"] is not None and part["playerSawSecond"] < part["onsetSecond"]:
            yield f"{part.label} was seen at {part['playerSawSecond']}, but it only set in at {part['onsetSecond']}"
    if i.has("nearSeenSecond") is not None and (i.has("nearSecond") is None or i.has("nearSeenSecond") < i.has("nearSecond")):
        yield f"{i.name}.nearSeenSecond is {i.has('nearSeenSecond')}, but nobody could see that its end was near before it was"
    for key in ("key", "geneticOrigin"):
        if i.has(key) == "":
            yield f"{i.name}.{key} says nothing"
    # A creature here and someone elsewhere can have one key: then two histories claim the same individual.
    same = [j for j in story.cast.values() if j.name < i.name and (j.world, j.entity) == (i.world, i.entity)]
    twins = [j.name for j in same if i.has("key") and j.has("key") == i.has("key")]
    yield from (f"{i.name} has the key of {name}, but a key belongs to one individual" for name in twins)
    descent = i.has("descent")
    # Of whoever came out of a group nobody needs to know from whom it descends.
    ours = i.entity == "Creature" and (i.is_pet or i.has("partOf") is None)
    if ours and "Lineage" in i.components and (descent is None or not i.has("geneticOrigin")):
        yield f"{i.name} lives here, so all of its lineage is known: it needs both descent and geneticOrigin"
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


# ---- Who is related to whom ----


def known_in(story: Story, world: str, by: float = math.inf) -> dict[str, Known]:
    """Where everyone comes from, by key, as far as one world gets to know it in the story up to some second."""
    known: dict[str, Known] = {}
    for i in [*story.those_in(world, "Creature"), *story.those_in(world, "Outsider")]:
        if i.since > by:
            continue
        descent, origin, disputed = i.has("descent"), i.has("geneticOrigin"), i.has("disputed") is True
        if descent and descent.cls.name == "Parents":
            named = [descent[key] for key in ("firstParent", "secondParent")]
            learn(known, i.key, Known(origin, tuple(story.cast[name].key for name in named if name in story.cast), disputed))
        elif i.has("partOf") is not None:
            learn(known, i.key, Known(origin, None, disputed))  # out of a group, where nobody told who had whom
        elif descent or (i.entity == "Creature" and i.since == -math.inf) or i.has("isFounder"):
            learn(known, i.key, Known(origin or i.key, (), disputed))
        else:
            learn(known, i.key, Known(origin, None, disputed))
    for given in (given for given in story.worlds[world].written() if given["second"] <= by):
        payload = given["payload"]
        if payload.get("introduces"):
            learn_told(known, payload["introduces"]["lineages"])
        elif payload.get("offer"):
            learn_told(known, payload["offer"]["brings"]["lineages"])
    for pairing in pairings_in(story, story.worlds[world]):
        parents = tuple(side["parentKey"] for side in sides_of(pairing))
        for child in pairing["children"]:
            learn(known, child["childKey"], Known(child["geneticOrigin"], parents))
    return known


@dataclass(frozen=True)
class Couple:
    """Two who have had young in a story, or are said to come to have some."""

    where: str  # what says so
    world: str
    keys: tuple[str, str]
    by: float  # until when what is known of them counts
    past: bool = False  # whether all there is of it is a child
    visits: frozenset[str] = frozenset()  # those in which their players wished for it, as far as the story tells


def couples(story: Story) -> Iterator[Couple]:
    """All but those whose pairing is known in their world: that is judged by itself."""
    for world in story.worlds.values():
        agreed = list(pairings_in(story, world))
        born = {child["childKey"] for pairing in agreed for child in pairing["children"]}
        for i in story.those_in(world.name, "Creature"):
            descent = i.has("descent")
            if i.is_pet and i.key not in born and descent and descent.cls.name == "Parents":
                one, other = (story.cast[descent[key]] for key in ("firstParent", "secondParent"))
                yield Couple(descent.label, world.name, (one.key, other.key), math.inf, past=True)
        paired = {frozenset(side["parentKey"] for side in sides_of(pairing)) for pairing in agreed}
        for says, claim in story.claims():
            for made in claim.walk() if says == "must" else ():
                if made.cls.name == "PairingMade" and story.cast[made["individual"]].world == world.name:
                    one, other = story.cast[made["individual"]], story.cast[made["pairedWith"]]
                    if frozenset((one.key, other.key)) not in paired:
                        wishes = [given["payload"] for given in world.written() if given["payload"].cls.name == "Consent"]
                        visits = {w["inVisit"] for w in wishes if {w["pairsUp"], w["pairsWith"]} == {one.name, other.name} and w["inVisit"]}
                        yield Couple(made.label, world.name, (one.key, other.key), made["bySecond"], visits=frozenset(visits))


@enforces("Game 8")
def check_pets_pair_with_friends(o: Ontology, story: Story) -> Iterator[str]:
    """In every story, whoever has an egg met on a visit: one parent lives here and the other in another world, by what that world says of
    itself, and what their homes agreed on says in which visit they met."""
    for world in story.worlds.values():
        here = {i.key: i.name for i in story.those_in(world.name, "Creature")}
        own = next((i.has("worldKey") for i in story.those_in(world.name, "World")), None)
        met = list(worlds_met(story, world))
        # Each with the visits it came of. Of a child whose pairing isn't told, that can be any in which the other parent came.
        pairs = [(couple.where, couple.keys, couple.visits) for couple in couples(story) if couple.world == world.name]
        for pairing in pairings_in(story, world):
            sides = sides_of(pairing)
            pairs.append((pairing.label, tuple(side["parentKey"] for side in sides), frozenset({pairing["inVisit"] or ""})))
            if pairing["inVisit"] is None:
                yield f"{pairing.label} doesn't say in which visit the two met"
            if sides[0]["worldKey"] == sides[1]["worldKey"]:
                yield f"{pairing.label} is between two of one world, {sides[0]['worldKey']}, but an egg comes only from a friend's"
        for where, keys, visits in pairs:
            living = [here[key] for key in keys if key in here]
            if len(living) != 1:
                who = f"{listed(living)} both live here" if living else "neither lives here"
                yield f"{where} is about two parents of whom {who}, but an egg comes only from a pet of this world and a friend's"
            for key in (key for key in keys if visits or key not in here):
                # Another copy of this world can come by later, and says nothing about an egg of another visit.
                came_from = {theirs for visit, guest, theirs in met if guest == key and (visit in visits or not visits)}
                if own and came_from == {own}:
                    yield f"{where} is about {key}, who came on a visit from another copy of this very world, and not from a friend's"
        yield from eggs_in_the_grass(story, world)
        born = [i for i in story.those_in(world.name, "Creature") if i.is_pet and i.has("geneticOrigin")]
        for origin in repeated(i.has("geneticOrigin") for i in born):
            twins = listed(i.name for i in born if i.has("geneticOrigin") == origin)
            yield f"{twins} are of one conception and both came to {world.name}, but the friend's home gets the other egg"


def eggs_in_the_grass(story: Story, world: World) -> Iterator[str]:
    """Every egg that has no parents is found by somebody who has nobody else: no pet and no egg, in any home of that world."""
    pets = [i for i in story.those_in(world.name, "Creature") if i.is_pet and i.has("death") is None]
    dies = {claim["dies"]: claim["bySecond"] for says, claim in story.claims() if says == "must" and claim.cls.name == "Dies"}

    def with_them(second: float, but: str | None = None) -> str | None:
        return next((i.name for i in pets if i.name != but and i.since < second and dies.get(i.name, math.inf) > second), None)

    for i in (i for i in pets if i.since == -math.inf and i.sort == "Egg"):
        descent = i.has("descent")
        if (descent is None or descent.cls.name != "Parents") and (other := with_them(world.begins, i.name)):
            yield f"{i.name} is an egg without parents, but {other} lives there too: only whoever has nobody finds an egg in the grass"
    for given, second in world.sent():
        if given["payload"].cls.name == "Found" and (other := with_them(second)):
            yield f"{given.label} looks for an egg at {second}, but {other} lives there: only whoever has nobody finds one in the grass"


@enforces("Game 9")
def check_pets_never_pair_with_kin(o: Ontology, story: Story) -> Iterator[str]:
    """In no story do two pets have an egg who share an ancestor or a genetic origin too few generations back, or of whom that isn't
    known. What was agreed on is judged by the terms and the lineages it was agreed on with."""
    kin, unsure = "but they are close relatives", "but too little of their ancestry is known to rule out kin"
    for world in story.worlds.values():
        for pairing in pairings_in(story, world):
            within, keys = pairing["terms"]["notWithin"], [side["parentKey"] for side in sides_of(pairing)]
            related = APART if within is None else relation(as_agreed(pairing), *keys, within)
            if related != APART:
                yield f"{pairing.label} is about {listed(keys)} as parents, {kin if related == RELATED else unsure}"
    asked = [way["notWithin"] for way in o.all("PairingDefinition") if way["notWithin"] is not None]
    for couple in couples(story) if asked else ():
        related = relation(known_in(story, couple.world, couple.by), *couple.keys, min(asked))
        if related == RELATED or (related == UNKNOWN and not couple.past):
            yield f"{couple.where} is about {listed(couple.keys)} as parents, {kin if related == RELATED else unsure}"


@enforces("Game 9")
def check_partners_are_no_kin(o: Ontology, story: Story) -> Iterator[str]:
    """In no story are two pets partners, become so on a visit, are told that they are or are meant to become so, who share an ancestor
    or a genetic origin too few generations back. Nor of whom that isn't known, unless another home tells of what both agreed on once."""
    asked = [action["notWithin"] for action in o.all("ActionDefinition") if action["notWithin"] is not None]
    if not asked:
        return
    for world in story.worlds.values():
        pairs = [(relation.label, i.key, story.cast[relation["withWhom"]].key, math.inf) for i, relation in partners_in(story, world)]
        told: list[str] = []  # what another home says there is already: both looked at who is kin as that began
        for i in story.those_in(world.name, "World"):
            for visit in i.has("visits") or ():
                two = story.cast[visit["ourPet"]].key, story.cast[visit["guest"]].key
                pairs += [(event.label, *two, math.inf) for event in visit["events"] if begins_a_bond(o, event["played"], event["outcome"])]
        met = {given["payload"]["visitKey"]: given["payload"] for given in world.written() if given["payload"].cls.name == "Meet"}
        # What the two agreed on they had agreed on, also when word of it got lost on its way here.
        for given in (*world.written(), *(world.told.get("loses") or ())):
            payload = given["payload"]
            shared = payload["shares"] if payload.cls.name == "VisitEvent" and payload["visitKey"] in met else None
            if shared and begins_a_bond(o, shared["played"], shared["outcome"]):
                meet = met[payload["visitKey"]]
                pairs.append((payload.label, story.cast[meet["ourPet"]].key, meet["introduces"]["key"], given["second"]))
            elif payload.cls.name == "BondTold" and payload["bondTurns"] % 2:
                pairs.append((payload.label, payload["bondWith"], payload["bondOf"], given["second"]))
                told.append(payload.label)
        for claim in (part for says, one in story.claims() if says == "must" for part in one.walk() if part.cls.name == "Incident"):
            people = claim["involving"]
            two = [story.cast[people[key]] for key in ("doer", "other") if people and people[key]]
            if len(two) == 2 and two[0].world == world.name and begins_a_bond(o, claim["takesPlace"], claim["endingAs"]):
                pairs.append((claim.label, two[0].key, two[1].key, claim["bySecond"]))
        for where, one, other, by in pairs:
            related = relation(known_in(story, world.name, by), one, other, min(asked))
            if related == RELATED or (related != APART and where not in told):
                why = "but they are close relatives" if related == RELATED else "but too little of their ancestry is known to rule out kin"
                yield f"{where} makes {listed((one, other))} partners, {why}"


def begins_a_bond(o: Ontology, event: str, outcome: str | None) -> bool:
    """Whether two are partners once an action has ended so. Without an outcome it can have been Completed."""
    return outcome in (None, "Completed") and is_a(o, event, "Action") and o.entry(event)["bond"] == "Begins"


def partners_in(story: Story, world: World) -> Iterator[tuple[Individual, Entry]]:
    """Every pet that has or had a partner as the story begins, with what there is between them."""
    for i in (i for i in story.those_in(world.name, "Creature") if i.is_pet):
        yield from ((i, relation) for relation in i.has("relations") or () if relation["bonds"])


def odd_relations(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """What can't be so between two: partners who aren't both creatures, a bond that began before they met, while another lasted or after
    one of them had died, a number of turns that says otherwise, and one that only one of the two knows of though both live here. That
    somebody has more partners than they can have today may have been otherwise once."""
    at_once = o.all("WorldRulesDefinition")[0]["partnersAtOnce"]
    for i in story.those_in(world.name, "Creature"):
        lasting = [r["withWhom"] for r in i.has("relations") or () if r["bonds"] and is_bound(r) and i.has("death") is None]
        lasting = [name for name in lasting if story.cast[name].has("death") is None and story.cast[name].has("heardSecond") is None]
        if len(lasting) > at_once:
            yield Outdated(f"{i.name}.relations has it partner to {listed(sorted(lasting))}, but today's partnersAtOnce is {at_once}")
        for one in i.has("relations") or ():
            other = story.cast.get(one["withWhom"])
            if other is i:
                yield f"{one.label} is between {i.name} and itself"
            if other is not None and not one["bonds"] and (one["bondTurns"] or 0) % 2:
                yield f"{one.label}.bondTurns is {one['bondTurns']}, so the two are partners, but there is no bond that lasts"
            if other is None or not one["bonds"]:
                continue
            if other.entity == "Caretaker":
                yield f"{one.label} makes {other.name} a partner, but a bond is between two creatures"
            in_order = sorted(one["bonds"], key=lambda bond: bond["startSecond"])
            if in_order[0]["startSecond"] < one["metSecond"]:
                yield f"{in_order[0].label} began at {in_order[0]['startSecond']}, but the two only met at {one['metSecond']}"
            for bond, following in zip(in_order, in_order[1:]):
                if bond["endedSecond"] is None or bond["endedSecond"] > following["startSecond"]:
                    yield f"{following.label} began while {bond.label} still lasted"
            if (one["bondTurns"] or 0) % 2 != is_bound(one):
                says = f"{one.label}.bondTurns is {one['bondTurns']}, which is {parity(one['bondTurns'] or 0)}"
                yield f"{says}, but by its bonds the two {'are still partners' if is_bound(one) else 'have parted'}"
            for name, death in ((one_.name, one_.has("death")) for one_ in (i, other) if one_.has("death")):
                if late := next((b for b in in_order if death["second"] < max(b["startSecond"], b["endedSecond"] or 0)), None):
                    yield f"{late.label} goes on after {name} has died at {death['second']}, and that ends a bond by itself"
            if other.entity == "Creature":
                back = next((r for r in other.has("relations") or () if r["withWhom"] == i.name), None)
                if (back["bondTurns"] if back else None) != one["bondTurns"]:
                    yield f"{one.label} makes {other.name} a partner, but {other.name} knows nothing of that, and both live here"


def is_bound(relation: Entry) -> bool:
    """Whether two are partners by what is saved between them, as long as both live."""
    return max(relation["bonds"], key=lambda bond: bond["startSecond"])["endedSecond"] is None


def parity(turns: int) -> str:
    return "odd" if turns % 2 else "even"


@enforces("Game 5")
def check_pets_die_fairly(o: Ontology, story: Story) -> Iterator[str]:
    """In every story, whichever pet has died did so of one of its own ailments that can kill, whose warning its player had seen, and only
    after the time there always is to help. Or it died of old age, with no such ailment, once its player had seen that its end was near and
    had the days there always are."""
    least = float(o.shapes.value(LIFE.RescueHoursField, SH.minInclusive))
    for i in (i for i in story.cast.values() if i.is_pet and i.has("death")):
        death = i.has("death")
        if death["ofOldAge"]:
            yield from too_soon(o, story, i, death["second"])
            continue
        ailment = next((one for one in i.has("ailments") or () if one["serial"] == death["diedOf"]), None)
        if ailment is None:
            yield f"{i.name} died of ailment {death['diedOf']}, but it has none of that serial"
            continue
        illness, saw = o.entry(ailment["illness"]), ailment["playerSawSecond"]
        where = f"{i.name} died of {illness.name}"
        if ailment["endedSecond"] is not None:
            yield f"{where}, but that was over at {ailment['endedSecond']}"
        elif saw is None:
            yield f"{where}, but its player never saw the warning"
        elif death["second"] < saw + least * SECONDS_IN_AN_HOUR:
            had = (death["second"] - saw) / SECONDS_IN_AN_HOUR
            yield f"{where} {had:g} hours after its player saw the warning, and there are always {least:g}"
        elif illness["fatalAfterHours"] is None:
            yield Outdated(f"{where}, but by today's {illness.name} that never kills")
        elif death["second"] < (first := can_kill_from(illness, ailment["onsetSecond"], saw)):
            yield Outdated(f"{where} at {death['second']}, but by today's {illness.name} it couldn't before {first:.0f}")


def too_soon(o: Ontology, story: Story, i: Individual, second: int) -> Iterator[str]:
    """Why a pet can't have died of old age at some second."""
    least = float(o.shapes.value(LIFE.GoodbyeDaysField, SH.minInclusive))
    near, saw, where = i.has("nearSecond"), i.has("nearSeenSecond"), f"{i.name} died of old age"
    lasting = [one for one in i.has("ailments") or () if one["endedSecond"] is None or one["endedSecond"] > second]
    visits = [visit for world in story.those_in(i.world, "World") for visit in world.has("visits") or () if visit["ourPet"] == i.name]
    for visit in (one for one in visits if one["startSecond"] <= second and (one["endedSecond"] is None or one["endedSecond"] > second)):
        yield f"{where}, but it was with {visit['guest']} on {visit['visitKey']} then, and nobody does in the middle of a visit"
    if deadly := next((one for one in lasting if o.entry(one["illness"])["fatalAfterHours"] is not None), None):
        yield f"{where}, but it had {deadly['illness']}, which can kill and has a warning and a time of its own"
    if near is None:
        yield f"{where}, but it never showed that its end was near"
    elif saw is None:
        yield f"{where}, but its player never saw that its end was near"
    elif second < saw + least * SECONDS_IN_A_DAY:
        had = (second - saw) / SECONDS_IN_A_DAY
        yield f"{where} {had:g} days after its player saw that its end was near, and there are always {least:g}"
    elif (age := old_age_of(o, i.kind)) is None:
        yield Outdated(f"{where}, but by today's rules no {i.kind} ever does")
    elif second < (first := full_life(age, i, saw)):
        yield Outdated(f"{where} at {second}, but by today's {age.name} it couldn't before {first:.0f}")


def full_life(age: Entry, i: Individual, saw: int) -> float:
    """The first second at which old age can end a pet's life."""
    return max(i.has("hatchedSecond") + age["fullLifeDays"] * SECONDS_IN_A_DAY, saw + age["goodbyeDays"] * SECONDS_IN_A_DAY)


def can_kill_from(illness: Entry, onset: int, saw: int) -> float:
    """The first second at which an ailment can kill a pet."""
    return max(onset + illness["fatalAfterHours"] * SECONDS_IN_AN_HOUR, saw + illness["rescueHours"] * SECONDS_IN_AN_HOUR)


# ---- What is asked of it ----


def check_inputs(o: Ontology, story: Story) -> Iterator[str]:
    """Every input can be sent, one after another, and asks for something that can be done."""
    yield from odd_onsets(o, story)
    for world in story.worlds.values():
        yield from sendable(o, story, world)
        yield from follows_a_visit(o, story, world)
        yield from about_a_child(story, world)
        yield from about_an_offer(story, world)
        yield from asking_problems(o, story, world)
        for lost in world.told.get("loses") or ():
            if lost["payload"].cls not in o.kinds_of("Message"):
                yield f"{lost.label} got lost on the way, but only what another phone sends can"
        updates = [update["second"] for update in world.told.get("updates") or ()]
        yield from (f"{world.name} is updated at {second}, before it begins" for second in updates if second <= world.begins)


def sendable(o: Ontology, story: Story, world: World) -> Iterator[str]:
    sent: dict[str, Entry] = {}
    moments: set[tuple[int, int]] = set()
    ailing = {(i.key, a["illness"], a["onsetSecond"]) for i in story.those_in(world.name, "Creature") for a in i.has("ailments") or ()}
    onsets = [(story.cast[onset["ails"]], onset) for onset in story.entry["onsets"]]
    ailing |= {(i.key, None, i.has("nearSecond")) for i in story.those_in(world.name, "Creature") if i.has("nearSecond") is not None}
    ailing |= {(who.key, onset["illness"], onset["onsetSecond"]) for who, onset in onsets if who.world == world.name}
    joined = {passage[key] for passage in passages_in(story, world) for key in ("onePlace", "otherPlace")}
    for given in world.written():
        payload = given["payload"]
        # The very same input can get here twice, and does nothing the second time.
        if said(sent.setdefault(given["inputId"], payload)) != said(payload):
            yield f"{given.label}.inputId is {given['inputId']} a second time, but with something else in it, and that would never be read"
        if given["appliedSecond"] is not None:
            yield f"{given.label} has an appliedSecond, but nothing has been applied yet"
        if given["second"] <= world.begins:
            yield f"{given.label} is sent at {given['second']}, but the story begins at {world.begins}"
        for part in given.walk():
            yield from strangers(story, world.name, part)
            yield from unseen(o, part)
        if payload.cls.name == "Act":
            yield from misfits(o, story, payload["action"], payload["participants"], payload.label, (given["second"],) * 2, "Caretaker")
            yield from rivals_problems(o, payload["action"], payload["participants"], payload.label)
            place = payload["participants"]["place"]
            if o.entry(payload["action"])["leavesOpen"] is not None and place is not None and place not in joined:
                yield f"{payload.label} is about a passage to {place}, but none leads there"
        if payload.cls.name == "WarningSeen":
            who, illness, since = payload["seenOn"], payload["illness"], payload["onsetSecond"]
            if (who, illness, since) not in ailing:
                what = f"has had {illness}" if illness else "has been near the end of its life"
                yield f"{payload.label} says {who} {what} since {since}, but nobody in {world.name} has, or gets it then"
            elif given["second"] < since:
                yield f"{payload.label} is sent at {given['second']}, but a warning of what only sets in at {since} counts for nothing"
    for given, second in world.sent():
        if (second, given["sequence"]) in moments:
            yield f"{given.label} has the same second and sequence as another input, so nothing says which comes first"
        moments.add((second, given["sequence"]))


def rivals_problems(o: Ontology, name: str, people: Entry, where: str) -> Iterator[str]:
    """What is wrong with who is in a contest besides its Doer and its Other."""
    action, rivals = o.entry(name), people["rivals"]
    if rivals and action["contest"] is None:
        yield f"{where} has rivals, but {name} is no contest"
    elif action["contest"] and len(rivals) > (most := action["contest"]["mostRivals"]):
        yield Outdated(f"{where} has {len(rivals)} rivals, but by today's {name}.contest.mostRivals there can be {most}")
    elif action["contest"] and not rivals and action["performedBy"] == "Caretaker":
        yield f"{where} calls {name} for one alone, but it takes two to see who does better"


def follows_a_visit(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """Whether what is told and asked about visits fits the visits there have been by then. Messages can overtake one another and come
    more than once, so only what could never be sorted out is wrong."""
    met: dict[str, Met] = {}
    for i in story.those_in(world.name, "World"):
        for visit in i.has("visits") or ():
            events = {event["eventNumber"] for event in visit["events"]}
            things = {one["bringsAlong"]["thingNumber"]: one["takenFor"] for one in visit["thingsBrought"]}
            guest = story.cast[visit["guest"]].key
            met[visit["visitKey"]] = Met(visit["ourPet"], guest, visit["ourSide"], None, -math.inf, events, set(), things)
    for given in world.in_order():
        payload, where = given["payload"], given["payload"].label
        if payload.cls.name != "Meet":
            continue
        told, before = payload["introduces"], met.get(payload["visitKey"])
        now = Met(payload["ourPet"], told["key"], payload["ourSide"], payload, given["second"], set(), set(), {})
        if (run := next((i.has("run") for i in story.those_in(world.name, "World")), None)) not in (None, payload["ourRun"]):
            yield f"{where} is with {payload['ourRun']} of {world.name}'s app, but this is {run}, so nothing comes of it here"
        if told["key"] not in {lineage["key"] for lineage in told["lineages"]}:
            yield f"{where} introduces {told['key']}, but its lineages leave out where that comes from"
        if before is None:
            met[payload["visitKey"]] = now
        elif (before.pet, before.guest, before.side) != (now.pet, now.guest, now.side) or (
            before.opened and said(before.opened) != said(payload)
        ):
            yield f"{where} begins {payload['visitKey']} again with something else, but no two visits have one key"
    lost = [given["payload"] for given in world.told.get("loses") or ()]
    unheard = {(one["visitKey"], one["bringsAlong"]["thingNumber"]) for one in lost if one.cls.name == "ThingBrought"}
    newcomers = {arrival["broughtBy"]: arrival["newcomer"] for arrival in story.entry["arrivals"]}
    for given in world.in_order():
        payload = given["payload"]
        if payload.cls.name == "ThingBrought":
            if (visit := met.get(payload["visitKey"])) is None:
                yield f"{payload.label} is part of {payload['visitKey']}, but no such visit ever begins here"
                continue
            visit.things.setdefault(payload["bringsAlong"]["thingNumber"], payload["ourThing"] or newcomers.get(given["inputId"]))
            yield from odd_things(o, story, visit.side, payload.label, payload["bringsAlong"], payload["ourThing"])
    for given in world.in_order():
        payload, where = given["payload"], given["payload"].label
        visit = met.get(payload.get("visitKey") or payload.get("endsVisit") or payload.get("inVisit") or "")
        if payload.cls.name == "VisitEvent":
            if visit is None:
                yield f"{where} is part of {payload['visitKey']}, but no such visit ever begins here"
                continue
            event, guest = (
                payload["shares"],
                next((i.name for i in story.cast.values() if (i.world, i.key) == (world.name, visit.guest)), None),
            )
            visit.told.add(event["eventNumber"])
            people = by_side(event, visit.side, visit.pet, guest if guest != visit.pet else None, visit.things)
            if ("Thing" in o.entry(event["played"])["involves"]) != (event["withThing"] is not None):
                needs = "takes a Thing, but nothing says which" if event["withThing"] is None else "takes no Thing"
                yield f"{where} has them do {event['played']}, which {needs}"
            elif event["withThing"] is not None and event["withThing"] not in visit.things:
                if (payload["visitKey"], event["withThing"]) not in unheard:
                    yield f"{where} is done with thing {event['withThing']} of {payload['visitKey']}, but nobody ever brings that"
            yield from misfits(o, story, event["played"], people, where, (max(given["second"], visit.since),) * 2)
            judged = o.entry(event["played"])["contest"] is not None and event["outcome"] == "Completed"
            if judged != (event["didBetter"] is not None):
                says = "is a contest that was Completed, so it says" if judged else "says didBetter, but only a Completed contest says"
                yield f"{where} {says} which of the two did better"
            yield from (f"{where} says twice how the {side} did" for side in repeated(one["whichSide"] for one in event["howTheyDid"]))
            for one in event["howTheyDid"]:
                if one["didWell"] is not None and not judged:
                    yield f"{one.label} says didWell, but only of a Completed contest anybody asks that"
            if judged and {one["whichSide"] for one in event["howTheyDid"] if one["didWell"] is not None} != {"First", "Second"}:
                yield f"{where} says who did better, but not of both how well they did, so nobody could have worked that out"
            bond, turns = o.entry(event["played"])["bond"] if event["outcome"] == "Completed" else None, event["bondTurns"]
            if (bond is None) != (turns is None):
                says = (
                    "says bondTurns, but it neither begins nor ends a bond"
                    if turns
                    else "changes what is between them, but says no bondTurns"
                )
                yield f"{where} {says}"
            elif bond and (turns % 2 == 1) != (bond == "Begins"):
                yield f"{where} {bond.lower()} a bond with {turns} bondTurns, but two are partners while that is odd"
            if (event["outcome"] in ("Declined", "Failed")) != (event["lastedSeconds"] == 0):
                yield f"{where} was {event['outcome']} after {event['lastedSeconds']} seconds, but only what never started lasted none"
        elif payload.cls.name == "BondTold":
            if not met:
                yield f"{where} tells how it is between two, but homes only say that when they meet, and no visit begins here"
            elif visit is None:
                yield f"{where} is said in {payload['visitKey']}, but no such visit ever begins here"
        elif payload.cls.name == "VisitEnds" and visit is None:
            yield f"{where} ends {payload['endsVisit']}, but there was no such visit"
        elif payload.cls.name == "Consent":
            ways = o.entry(payload["pairedBy"])["meetIn"]
            if ("Visit" if payload["inVisit"] else "Home") not in ways:
                about = "about a visit" if payload["inVisit"] else "about no visit"
                yield f"{where} is {about}, but {payload['pairedBy']} is for those who meet in a {ways[0]}"
            elif payload["inVisit"] and (
                visit is None or (visit.pet, visit.guest) != (payload["pairsUp"], story.cast[payload["pairsWith"]].key)
            ):
                yield f"{where} is about {payload['pairsUp']} and {payload['pairsWith']}, but they didn't meet in {payload['inVisit']}"
    for key, visit in met.items():
        gone = {one["shares"]["eventNumber"] for one in lost if one.cls.name == "VisitEvent" and one["visitKey"] == key}
        if missing := sorted(set(range(1, max(visit.told, default=0))) - visit.events - visit.told - gone):
            last = max(visit.told)
            yield f"{key} has an event {last} in {world.name}, but event {missing[0]} never gets there, so it is never played"


def odd_things(o: Ontology, story: Story, side: str, where: str, brought: Entry, ours: str | None) -> Iterator[str]:
    """What is wrong with something that is brought to a visit, and with what this world takes it for: its own thing, or no thing of its."""
    if (ours is not None) != (brought["broughtBySide"] == side):
        whose = "ours, but nothing says which thing it is" if ours is None else f"the friend's, but {ours} is a thing of ours"
        yield f"{where} says that thing {brought['thingNumber']} is {whose}"
    elif ours and story.cast[ours].kind != brought["broughtKind"]:
        yield f"{where} says that {ours} is a {brought['broughtKind']}, but it is a {story.cast[ours].kind}"
    for seen in brought["seenLevels"]:
        if (brought["broughtKind"], seen["quantity"]) not in reach(o).levels:
            yield f"{seen.label} shows {seen['quantity']}, which no {brought['broughtKind']} has"


def about_a_child(story: Story, world: World) -> Iterator[str]:
    """Whether every egg that is claimed was agreed on, for a home in this world, and goes to a place of that home."""
    agreed = {child: home for prospect in prospects(story, world) for child, home in prospect.children.items()}
    homes = {home.key: home.name for home in story.those_in(world.name, "Home")}
    for payload in (given["payload"] for given in world.written() if given["payload"].cls.name == "ClaimEgg"):
        home, place = agreed.get(payload["claimsChild"]), place_of(story, payload["location"])
        if home not in homes:
            yield f"{payload.label} claims {payload['claimsChild']}, but nothing agreed on gives a home in {world.name} that child"
        elif place is None:
            yield f"{payload.label} puts {payload['claimsChild']} where no place is"
        elif place in story.cast and story.cast[place].has("home") != homes[home]:
            yield f"{payload.label} puts {payload['claimsChild']} in {place}, which isn't in the home it is for"


def unseen(o: Ontology, part: Entry) -> Iterator[str]:
    """What is said to have been seen of somebody, though it never shows."""
    whose, only = ("Thing", "in any thing: only") if part.cls.name == "VisitThing" else ("Creature", "in anybody: only a trait or")
    for level in part.get("seenLevels") or ():
        if level["quantity"] in o.entries and not (whose == "Creature" and is_a(o, level["quantity"], "Trait")):
            seen = o.entry(level["quantity"])
            if not seen.get("visible") or seen.get("describes") != whose:
                told = "a guest" if whose == "Creature" else "one that is brought"
                yield f"{level.label} shows {seen.name}, but that never shows {only} a visible state can be told of {told}"


def impossible_lives(o: Ontology, story: Story, i: Individual) -> Iterator[str]:
    """What nobody could have come to by the time the story begins: more sprouts than its family can have gained, more grown than there is
    room for, a parent that was too young, or an egg that hatched too soon. Limits and stages say so, whatever its luck. Except for what no
    number could make right that is Outdated: they may have been others when the story was written, or when such a pet grew."""
    can, back = reach(o), generation(known_in(story, i.world), i.key)
    room, terms = rooms(o), [p["terms"] for p in pairings_in(story, story.worlds[i.world])]
    limits = listed(species.name for species in o.all("SpeciesDefinition") if species["bodyLimits"])
    deepest = max((one["deepestBranching"] for one in [*limits_of(o), *terms]), default=math.inf)
    for block in (block for name in ("firstSet", "secondSet") if (inherited := i.has(name)) for block in inherited["blocks"]):
        sprouts = {sprout["address"]: sprout for sprout in block["sprouts"] if not is_core(sprout)}
        if sprouts and block["block"] in room and back < math.inf:
            most = room[block["block"]].sprouts + (back * gained_per_passing(o, terms) if back else 0)
            if len(sprouts) > most:
                says = f"{block.label} has {len(sprouts)} sprouts, but {back:g} generations after the founders none can have over {most:g}"
                yield Outdated(f"{says}, by today's additionsPerPassing of {limits}") if back else says
        if (deep := max((depth(sprout, sprouts) or 0 for sprout in sprouts.values()), default=0)) > deepest:
            yield Outdated(f"{block.label} has a sprout that is {deep} deep, but today's deepestBranching of {limits} is {deepest}")
        if (held := len(block["alleles"]) + len(block["sprouts"])) > (full := most_occurrences(o, terms)):
            yield Outdated(f"{block.label} has {held} occurrences, but today's mostOccurrences of {limits} is {full}")
    for allocation in o.all("AllocationDefinition"):
        takes = {use["channel"]: use["takes"] for use in allocation["uses"]}
        grown = [part["measures"] for part in i.has("bodyParts") or () if not is_core(part)]
        whole = room_for(allocation, sum(has_skin(o, allocation, {one["channel"] for one in measures}) for measures in grown))
        if (taken := sum(takes.get(one["channel"], 0.0) * one["level"] for measures in grown for one in measures) / whole) > 1 + NEARLY:
            yield Outdated(f"{i.name}.bodyParts take {taken:.3g} times what there is, by what today's {allocation.name}.uses take")
    began, hatched, descent = i.has("beganSecond"), i.has("hatchedSecond"), i.has("descent")
    if began is None:
        return
    if hatched is not None and i.entity == "Creature" and i.kind in o.entries:
        ages = (0.0, (hatched - began + 1) / SECONDS_IN_A_DAY)  # the second in which it hatched counts as well
        waits = o.entry(i.kind)["hatchesWhen"]
        if can.obstacle(waits, Scene({"Self": ("Self", "Egg")}, ages=ages)):
            days = f"{(hatched - began) / SECONDS_IN_A_DAY:g} days after it began"
            yield Outdated(f"{i.name} hatched {days}, but by today's {stages_in(o, waits)} it can't have by then")
    if descent is None or descent.cls.name != "Parents":
        return
    for parent in (story.cast[descent[key]] for key in ("firstParent", "secondParent")):
        if parent.entity != "Creature" or not i.is_pet:
            continue
        born = parent.has("hatchedSecond")
        if born is None or born >= began:
            yield f"{i.name} began at {began}, but its parent {parent.name} hadn't hatched by then"
            continue
        who = {"Self": ("Self", "Creature"), "Other": ("Other", "Guest")}
        age = Scene(who, ages=(0.0, (began - born) / SECONDS_IN_A_DAY))
        asked = [way["alsoWhen"] for way in o.all("PairingDefinition")]
        if asked and all(can.obstacle(tests, age) for tests in asked):
            old = f"{age.ages[1]:g} days after its parent {parent.name} hatched"
            yield Outdated(f"{i.name} began {old}, but by today's {stages_in(o, asked[0])} that can't have paired by then")


def limits_of(o: Ontology) -> list[Entry]:
    return [species["bodyLimits"] for species in o.all("SpeciesDefinition") if species["bodyLimits"]]


def stages_in(o: Ontology, tests: tuple[Entry, ...]) -> str:
    """The numbers that say when tests can first pass, by name."""
    stages = {part["duringStage"] for part in reached(o, tests) if part.get("duringStage")}
    return listed(f"{stage}.startsAtDay" for stage in sorted(stages)) if stages else "numbers"


def worlds_met(story: Story, world: World) -> Iterator[tuple[str, str, str]]:
    """Every visit by its key, with the key of who came and that of the world they came from."""
    for i in story.those_in(world.name, "World"):
        yield from ((visit["visitKey"], story.cast[visit["guest"]].key, visit["theirWorldKey"]) for visit in i.has("visits") or ())
    met = [given["payload"] for given in world.written() if given["payload"].cls.name == "Meet"]
    yield from ((meet["visitKey"], meet["introduces"]["key"], meet["theirWorldKey"]) for meet in met)


def shared_anywhere(story: Story) -> Iterator[tuple[object, Entry]]:
    """Every event of a visit, wherever in the story it is written, by its visit and number."""
    for world in story.worlds.values():
        for i in story.those_in(world.name, "World"):
            yield from (((visit["visitKey"], event["eventNumber"]), event) for visit in i.has("visits") or () for event in visit["events"])
        for given in [*world.written(), *(world.told.get("loses") or ())]:
            if given["payload"].cls.name == "VisitEvent":
                yield (given["payload"]["visitKey"], given["payload"]["shares"]["eventNumber"]), given["payload"]["shares"]


def brought_anywhere(story: Story) -> Iterator[tuple[object, Entry]]:
    """Everything that is brought to a visit, wherever in the story it is written, by its visit and number."""
    for world in story.worlds.values():
        for i in story.those_in(world.name, "World"):
            saved = [(visit["visitKey"], one["bringsAlong"]) for visit in i.has("visits") or () for one in visit["thingsBrought"]]
            yield from (((key, one["thingNumber"]), one) for key, one in saved)
        for payload in (given["payload"] for given in [*world.written(), *(world.told.get("loses") or ())]):
            if payload.cls.name == "ThingBrought":
                yield (payload["visitKey"], payload["bringsAlong"]["thingNumber"]), payload["bringsAlong"]


def visit_problems(o: Ontology, story: Story, world: World) -> Iterator[str]:
    """What is wrong with how far the visits have got that a world starts with, and with what was brought to them."""
    known = {
        one["takenFor"] for i in story.those_in(world.name, "World") for visit in i.has("visits") or () for one in visit["thingsBrought"]
    }
    for i in story.those_in(world.name, "ThingAbroad"):
        if i.since == -math.inf and i.name not in known:
            yield f"{i.name} is a thing of another world, but it was brought to no visit here"
    for i in story.those_in(world.name, "World"):
        visits = {visit["visitKey"]: visit for visit in i.has("visits") or ()}
        for key, visit in visits.items():
            numbers = [event["eventNumber"] for event in visit["events"]]
            yield from (f"{visit.label} has two events with the number {number}" for number in repeated(numbers))
            things = {one["bringsAlong"]["thingNumber"]: one["takenFor"] for one in visit["thingsBrought"]}
            if len(things) < len(visit["thingsBrought"]):
                yield f"{visit.label}.thingsBrought has two things with one number"
            for one in visit["thingsBrought"]:
                ours = one["takenFor"] if story.cast[one["takenFor"]].entity == "Thing" else None
                yield from odd_things(o, story, visit["ourSide"], one.label, one["bringsAlong"], ours)
            for event in (event for event in visit["events"] if event["withThing"] is not None and event["withThing"] not in things):
                yield f"{event.label} is done with thing {event['withThing']} of {key}, but nobody brought that"
            missing = [number for number in range(1, visit["eventsPlayed"] + 1) if number not in numbers]
            if missing:
                yield f"{visit.label} has played {visit['eventsPlayed']} events, but there is no event {missing[0]} among them"
            for elsewhere in (w for w in story.worlds.values() if w.name != world.name):
                for other in (one for j in story.those_in(elsewhere.name, "World") for one in j.has("visits") or ()):
                    if other["visitKey"] == key and other["ourSide"] == visit["ourSide"]:
                        yield f"{visit.label} says our pet is the {visit['ourSide']} of {key}, but the other world says so of its own"
        if playing := i.has("playing"):
            yield from playing_problems(story, visits.get(playing["visitKey"]), playing)


def playing_problems(story: Story, visit: Entry | None, playing: Entry) -> Iterator[str]:
    """Whether what is being played is the event it says, and the last that was begun."""
    if visit is None:
        yield f"{playing.label} is played in {playing['visitKey']}, but this world knows no such visit"
        return
    event = next((event for event in visit["events"] if event["eventNumber"] == playing["eventNumber"]), None)
    if event is None or playing["eventNumber"] != visit["eventsPlayed"]:
        yield f"{playing.label} plays event {playing['eventNumber']}, but the last that was begun is {visit['eventsPlayed']}"
        return
    things = {one["bringsAlong"]["thingNumber"]: one["takenFor"] for one in visit["thingsBrought"]}
    people = by_side(event, visit["ourSide"], visit["ourPet"], visit["guest"], things)
    if playing["action"] != event["played"] or any(playing["participants"][role] != name for role, name in people.items()):
        yield f"{playing.label} isn't what the two agreed on as event {event['eventNumber']}"


def by_side(event: Entry, our_side: str, our_pet: str, guest: str | None, things: Mapping[int, str | None]) -> dict[str, str | None]:
    """Who and what had which role in an event of a visit, by their names in this world."""
    ours, thing = event["doneBy"] == our_side, things.get(event["withThing"])
    return {"doer": our_pet if ours else guest, "other": guest if ours else our_pet, "thing": thing, "tool": None, "place": None}


def odd_onsets(o: Ontology, story: Story) -> Iterator[str]:
    """What is wrong with the ailments a story says will set in."""
    for who, illness in repeated((onset["ails"], onset["illness"]) for onset in story.entry["onsets"]):
        yield f"{story.name}.onsets says twice when {who} first gets {illness}"
    for onset in story.entry["onsets"]:
        who, illness = story.cast[onset["ails"]], onset["illness"]
        if onset["onsetSecond"] <= story.begins(who.name):
            yield f"{onset.label} sets in at {onset['onsetSecond']}, but only what comes after the story begins has an onset"
        if not any(scene.kind("Self") in who.sorts(o) for scene in reach(o).done[illness]):
            yield f"{onset.label} says {who.name} gets {illness}, but it never can"
        if illness in {ailment["illness"] for ailment in who.has("ailments") or () if ailment["endedSecond"] is None}:
            yield f"{onset.label} says {who.name} gets {illness}, but it has that as the story begins"


@dataclass
class Met:
    """A visit as far as a world knows of it: who met, and what both agreed on."""

    pet: str
    guest: str  # by key
    side: str
    opened: Entry | None  # what told of it, if that comes during the story
    since: float
    events: set[int]
    told: set[int]  # those of its events that get here during the story
    things: dict[int, str | None]  # what was brought, by its number: what this world takes that for, if the story has a name for it


def about_an_offer(story: Story, world: World) -> Iterator[str]:
    """Whether what is refused or given up was ever offered by a home of this world."""
    here = dealings(story, world)
    ours = set(here.ours) | set(here.became) | {side["offerKey"] for pairing in here.saved.values() for side in here.our_sides(pairing)}
    # A no can also be about an offer this world has forgotten. Then somebody else in the story still tells of it.
    forgotten = {side["offerKey"] for side in said_anywhere(story, "Contribution") if side["homeKey"] in here.homes}
    for payload in (given["payload"] for given in world.written()):
        for name, says in (("refuses", "turns down"), ("withdraws", "gives up")):
            if payload.get(name) and payload[name] not in ours | (forgotten if name == "refuses" else set()):
                yield f"{payload.label} {says} {payload[name]}, but no home in {world.name} ever offered that"
    for key in repeated(given["payload"]["offerKey"] for given in world.written() if given["payload"].cls.name == "Consent"):
        wishes = [given for given in world.written() if given["payload"].get("offerKey") == key]
        if len({given["inputId"] for given in wishes}) > 1:
            yield f"{wishes[-1].label} makes the offer {key} a second time, but every yes draws a key of its own"


def never_played(o: Ontology, story: Story, world: World, way: str, visit: str | None, parents: set[str], by: When) -> str | None:
    """Why two can't have done together what a way of pairing asks for, or None when they can have by then."""
    play = o.entry(way)["play"]
    if not play or visit is None:
        return None  # what two of one home do together is for the simulation to show
    events = [
        event for i in story.those_in(world.name, "World") for v in i.has("visits") or () if v["visitKey"] == visit for event in v["events"]
    ]
    for given in world.written():
        if given["payload"].cls.name == "VisitEvent" and given["payload"]["visitKey"] == visit and when(given) <= by:
            events.append(given["payload"]["shares"])
    if any(event["played"] in play and event["outcome"] == "Completed" for event in events):
        return None
    return f"{listed(sorted(parents))} never finish any of what {way} asks for together: {listed(play)}"


def can_join(o: Ontology, address: str, sprouts: Iterable[Entry]) -> bool:
    """Whether a sprout's part could become one surface with another of the same variant."""
    joining = {channel.name for channel in o.all("GrowthChannelDefinition") if channel["primitive"] == "Joining"}
    levels = {"Sprout": "inheritedLevels", "FoundingSprout": "foundsLevels"}
    ready = {one["address"]: one for one in sprouts if joining & {level["quality"] for level in one[levels[one.cls.name]]}}
    if (this := ready.pop(address, None)) is None:
        return False
    on = (this["onRegion"], this["onSprout"])
    return any(
        one["onSprout"] == address or this["onSprout"] == one["address"] or on == (one["onRegion"], one["onSprout"])
        for one in ready.values()
    )


def can_expect(o: Ontology, story: Story, observation: Entry, side: str) -> bool:
    kind = sort_of(o, story, observation["expectedOf"])
    if observation["firsthand"]:
        return (observation["expectationIn"], side, f"firsthand {kind}") in reach(o).expected
    return reach(o).expects(observation["expectationIn"], side, kind)


def handed_in(story: Story, claim: Entry) -> Iterator[str]:
    """Refusals of the very offers that a claim says come to nothing. Then the story says so itself, and shows no reason for it."""
    who = story.cast[claim["individual"]]
    given = story.worlds[who.world].written()
    pair = {who.name, claim["pairedWith"]}
    wishes = [one["payload"] for one in given if one["payload"].cls.name == "Consent"]
    offers = {wish["offerKey"] for wish in wishes if {wish["pairsUp"], wish["pairsWith"]} == pair}
    for one in given:
        if one["payload"].get("refuses") in offers:
            yield f"{one.label} hands in the refusal that {claim.label} is meant to show. Let it follow from what the pets came to expect"


def misfits(
    o: Ontology,
    story: Story,
    event: str,
    people: Entry | Mapping[str, str | None] | None,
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
        allowed = {"Place", "Doer", "Other"} if is_about_somebody(action) else {"Place"}
        if set(named) - allowed:
            yield f"{where} names a {sorted(set(named) - allowed)[0]}, but {event} happens by itself"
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

    def fits(by: float) -> bool:
        kinds = {role: i.sorts(o, by) for role, i in individuals.items()}
        return any(all(scene.kind(role) in kinds[role] for role in kinds) for scene in can.done[event])

    if set(named) <= roles and not fits(last) and fits(math.inf):
        late = next(reason for i in individuals.values() if (reason := i.not_hatched_by(o, last)))
        yield Outdated(f"{where} speaks of {event}, but {late}")
    elif set(named) <= roles and not fits(last):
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
                yield from size_problems(o, story, simple, says == "must")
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
    elif (relation(known := known_in(story, one.world), one.key, other.key, within) == RELATED) != must:
        says = f"by where they come from, {one.name} and {other.name} are{"n't" if must else ''} close relatives"
        # Whether that is so however many generations count: parents, children, brothers and sisters are, and strangers never.
        always = relation(known, one.key, other.key, len(known) if must else 1) == RELATED
        plain = f"{claim.label} can't be so: {says}"
        yield plain if always != must else Outdated(f"{plain}, by today's {claim['pairedBy']}.notWithin of {within}")


def paired_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    one, other = story.cast[claim["individual"]], story.cast[claim["pairedWith"]]
    if one.world != other.world:
        yield f"{claim.label} is about {one.name} and {other.name}, but no world knows both under these names"
        return
    if not must:
        return
    world, parents, by = story.worlds[one.world], {one.key, other.key}, (claim["bySecond"], math.inf)
    found = [prospect for prospect in prospects(story, world) if prospect.parents == parents]
    if in_time := [prospect for prospect in found if prospect.since <= by]:
        reasons = [never_played(o, story, world, p.way, p.visit, parents, p.since) if p.shown else None for p in in_time]
        if all(reasons):
            yield f"{claim.label} can never be so: {reasons[0]}"
        return
    asked = [given["payload"] for given in world.written() if given["payload"].cls.name == "Consent"]
    wishes = [wish for wish in asked if {wish["pairsUp"], wish["pairsWith"]} == {one.name, other.name}]
    known = [pairing for pairing in pairings_in(story, world) if {side["parentKey"] for side in sides_of(pairing)} == parents]
    if found:
        yield f"{claim.label} can never be so: the two homes only agree on that at {min(p.since for p in found)[0]:.0f}"
    elif not wishes and not known:
        yield f"{claim.label} can never be so: nobody ever asks for it"
    elif wishes and (reason := never_played(o, story, world, wishes[0]["pairedBy"], wishes[0]["inVisit"], parents, by)):
        yield f"{claim.label} can never be so: {reason}"
    else:
        yield f"{claim.label} can never be so: no yes of both homes to one and the same pairing ever comes together in {world.name}"


def claimed_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    home, key = story.cast[claim["claimedBy"]], claim["childKey"]
    if not must:
        return
    world = story.worlds[home.world]
    agreed = [prospect for prospect in prospects(story, world) if prospect.children.get(key) == home.key]
    since = [prospect.since for prospect in agreed if not prospect.given_up]
    asked = [when(given) for given in world.written() if given["payload"].get("claimsChild") == key]
    if agreed and not since:
        yield f"{claim.label} can never be so: {home.name} gave {key} up, and what is given up nobody can claim"
    elif not since:
        yield f"{claim.label} can never be so: nothing agreed on gives {home.name} the child {key}"
    elif not asked:
        yield f"{claim.label} can never be so: nobody ever claims {key}"
    elif not any(min(since) <= moment <= (claim["bySecond"], math.inf) for moment in asked):
        yield f"{claim.label} can never be so: nobody claims {key} by then after both homes have agreed on it"


def kept_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    home, key = story.cast[claim["keptBy"]], claim["offerKey"]
    world = story.worlds[home.world]
    if not must or key in {reservation["offerKey"] for reservation in home.has("reservations") or ()}:
        return
    wishes = [given for given in world.written() if given["payload"].cls.name == "Consent" and given["payload"]["offerKey"] == key]
    wishes = [given for given in wishes if given["second"] <= claim["atSecond"]]
    if not wishes:
        yield f"{claim.label} can never be so: nobody there says yes to {key} by then, and {home.name} keeps no place for that"
        return
    wish = wishes[0]["payload"]
    parents = {story.cast[wish[name]].key for name in ("pairsUp", "pairsWith")}
    if reason := never_played(o, story, world, wish["pairedBy"], wish["inVisit"], parents, when(wishes[0])):
        yield f"{claim.label} can never be so: {reason}"


def lives_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who, home = story.cast[claim["individual"]], story.cast[claim["livesIn"]]
    if who.world != home.world or who.entity != "Creature":
        yield f"{claim.label} is about {who.name} living in {home.name}, but only somebody of the same world can"
    if claim["atSecond"] <= story.begins(home.name):
        yield f"{claim.label} only says where {who.name} is as the story begins, so it shows nothing"


def dies_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who = story.cast[claim["dies"]]
    if must and who.is_pet and who.sort == "Creature" and not o.is_lifted("Game 5"):
        asked = [given["payload"] for given in story.worlds[who.world].written() if given["second"] <= claim["bySecond"]]
        seen = [one for one in asked if one.cls.name == "WarningSeen" and one["seenOn"] == who.key]
        ill = any(one["illness"] for one in seen) or any(one["playerSawSecond"] is not None for one in who.has("ailments") or ())
        near = [
            given["second"] for given in story.worlds[who.world].written() if given["payload"] in seen and not given["payload"]["illness"]
        ]
        near += [who.has("nearSeenSecond")] if who.has("nearSeenSecond") is not None else []
        if not ill and not near:
            yield f"{claim.label} can't be so: {who.name} is a pet, and its player never sees any warning by {claim['bySecond']}"
        elif not ill and (age := old_age_of(o, who.kind)) and claim["bySecond"] < (first := full_life(age, who, min(near))):
            yield Outdated(f"{claim.label} can't be so: by today's {age.name} {who.name} can't die of age before {first:.0f}")
    if must and who.is_pet and who.sorts(o, claim["bySecond"]) == ("Egg",) and not o.is_lifted("Game 10"):
        late, dead = who.not_hatched_by(o, claim["bySecond"]), "and an egg never dies"
        yield Outdated(f"{claim.label} can't be so: {late}, {dead}") if late else f"{claim.label} can't be so: {who.name} is an egg, {dead}"


def circumstance_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who, circumstance = story.cast[claim["individual"]], o.entry(claim["inCircumstance"])
    back = generation(known_in(story, who.world), who.key)
    # Which generation is the first with room for it depends on numbers that are tuned. That no founder has does not.
    first = fewest_generations(o, circumstance["onlyWhen"]) if circumstance["beyondFounders"] else None
    if must and circumstance["beyondFounders"] and back == 0:
        yield f"{claim.label} can never be so: {circumstance.name} is beyondFounders, and {who.name} is one"
    elif first is not None and (back < first) == must:
        readings = {part["quantity"] for part in reached(o, circumstance["onlyWhen"]) if is_a(o, part.get("quantity") or "", "Reading")}
        limits = [f"{species.name}.bodyLimits" for species in o.all("SpeciesDefinition") if species["bodyLimits"]]
        rests = listed([f"{circumstance.name}.onlyWhen", *(f"{name}.fullAt" for name in sorted(readings)), *limits])
        room = (
            f"there is room for {circumstance.name} from {first} generations after the founders on, and {who.name} is {back:g} after them"
        )
        yield Outdated(f"{claim.label} {'can never be so' if must else "isn't proven"}: by today's {rests} {room}")
    if not must:
        return
    in_time, ever = (
        [reach(o).obstacle(circumstance["onlyWhen"], Scene({"Self": ("Self", sort)})) for sort in who.sorts(o, by)]
        for by in (claim["atSecond"], math.inf)
    )
    if all(ever):
        yield f"{claim.label} can never be so: {ever[0]}"
    elif all(in_time):
        yield Outdated(f"{claim.label} can't be so: {who.not_hatched_by(o, claim['atSecond'])}")


def carries_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    who = story.cast[claim["individual"]]
    sets = [inherited for name in ("firstSet", "secondSet") if (inherited := who.has(name))]
    names = {
        part[key] for inherited in sets for part in inherited.walk() for key in ("gene", "block", "quality", "unknownName") if part.get(key)
    }
    if sets and must and claim["carries"] not in names:
        yield f"{claim.label} can never be so: nothing {who.name} inherited is called {claim['carries']}"


def part_problems(o: Ontology, story: Story, claim: Entry, must: bool = True) -> Iterator[str]:
    """Whether somebody could have the part that is spoken of: one its body starts with, or that something it inherited grows into. One that
    is to be Joined needs a neighbor, and both must have something to join with."""
    who, place = story.cast[claim["bodyOf"]], (claim["block"], claim["address"])
    sets = [inherited for name in ("firstSet", "secondSet") if (inherited := who.has(name))]
    given = [block for inherited in sets for block in inherited["blocks"] if block["block"] == claim["block"]]
    founds = o.entry(who.kind)["foundsWith"] if who.kind in o.entries else ()
    variants = [block["sprouts"] for block in given] or [block["foundsSprouts"] for block in founds if block["block"] == claim["block"]]
    if parts := who.has("bodyParts"):
        there = {(part["block"], part["address"]) for part in parts}
    else:
        there = {(claim["block"], sprout["address"]) for sprouts in variants for sprout in sprouts}
    if must and place not in there:
        yield f"{claim.label} speaks of {' '.join(place)}, but nothing {who.name} has grows such a part"
    elif must and claim.get("partIs") == "Joined" and not any(can_join(o, claim["address"], sprouts) for sprouts in variants):
        yield f"{claim.label} can never be so: {' '.join(place)} of {who.name} has no neighbor that it could join with"


def shown_problems(o: Ontology, story: Story, claim: Entry, must: bool) -> Iterator[str]:
    """Whether somebody could have what is to be seen, and a body to see it on. That it then shows on any body is checked for good."""
    who, what, can = story.cast[claim["bodyOf"]], o.entry(claim["showing"]), reach(o)
    if not must:
        return
    if what.cls.name == "WarningSignDefinition":
        having = [
            scene.kind("Self") for ill in o.all("IllnessDefinition") if what.name in ill["warningSign"] for scene in can.done[ill.name]
        ]
        having += ["Creature"] if (age := old_age_of(o, who.kind)) and what.name in age["warningSign"] else []
    else:
        having = [kind for kind, name in can.levels if name == what.name]
    if not set(having) & set(who.sorts(o)):
        yield f"{claim.label} can never be so: {who.name} can't have {what.name}"
    elif not set(having) & set(who.sorts(o, claim["atSecond"])):
        yield Outdated(f"{claim.label} can't be so: {who.not_hatched_by(o, claim['atSecond'])}, and an egg can't have {what.name}")
    elif not any(e["shows"] == what.name for e in o.all("ExpressionDefinition")) or o.entry(who.kind)["core"] is None:
        yield f"{claim.label} can never be so: nothing shows {what.name} on {who.name}"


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
    "Shown": shown_problems,
    "PartClaim": part_problems,
    **ABOUT_GROUPS,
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
        if not can_expect(o, story, more, "Good") and not can_expect(o, story, less, "Bad"):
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
    about = {observation.get(key) for key in ("whose", "bodyOf", "mindOf", "expectedOf", "signer")} & set(story.cast)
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
        elif all(reach(o).range(sort, quantity) is None for sort in owner.sorts(o)):
            yield f"{observation.label} reads {quantity}, which {owner.name} doesn't have"
        elif all(reach(o).range(sort, quantity) is None for sort in owner.sorts(o, second)):
            yield Outdated(f"{observation.label} reads {quantity}, but {owner.not_hatched_by(o, second)}")
    elif observation.cls.name == "MeasureObservation":
        yield from part_problems(o, story, observation)
    elif observation.cls.name == "InclinationObservation":
        action, people = observation["inclinationTo"], observation["involving"]
        yield from misfits(o, story, action, people, observation.label, (second, second), doer="Creature", mind=observation["mindOf"])
        if (sign := observation["sign"]) and observation["signer"]:
            giver = {**dict.fromkeys(ROLES.values()), "doer": observation["signer"]}
            yield from misfits(o, story, sign, giver, observation.label, (second, second))
            if o.entry(sign)["answeredWithinSeconds"] is None:
                yield f"{observation.label} takes {sign} for a sign, but nobody ever does"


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
    if (winner := claim["wonBy"]) is not None:
        if action is None or action["contest"] is None:
            yield f"{claim.label} says that {winner} does best in {event}, but that is no contest"
        elif outcome not in (None, "Completed"):
            yield f"{claim.label} says that {winner} does best in {event}, but nobody does in one that is {outcome}"
        elif action["performedBy"] == "Creature" and people and people["doer"] and people["other"]:
            if winner not in (people["doer"], people["other"], *people["rivals"]) and not action["contest"]["mostRivals"]:
                yield f"{claim.label} says that {winner} does best in {event}, but it isn't in it"
        yield from told_otherwise(story, claim) if settled else ()
    yield from day_problems(o, story, claim) if settled else ()
    if not settled or outcome in ("Failed", "Declined"):
        return
    abroad = [name for name in named if story.cast[name].entity == "ThingAbroad"]
    if abroad and action and "Guest" not in action["otherIs"]:
        yield f"{claim.label} can never be so: {abroad[0]} is a thing of another world, and takes part only in what two do in a visit"
    doers = [people["doer"]] if people and people["doer"] else list(story.cast)
    if action and people and (doer := story.cast.get(people["doer"] or "")) and doer.entity == "Creature":
        if o.entry(doer.kind)["temper"] is None:
            yield f"{claim.label} can never be so: {doer.kind} has no temper, so {doer.name} never chooses to do anything"
    for i in (story.cast[name] for name in doers if name in story.cast):
        for name in ("currentIntent", "currentActivity"):
            if (started := i.has(name)) and started["action"] == event:
                yield f"{claim.label} is meant to show {event}, but {i.name} already has that as its {name} when the story begins"


def told_otherwise(story: Story, claim: Entry) -> Iterator[str]:
    """Where two phones agreed that somebody else did better in the only contest of that kind they tell of."""
    who = story.cast[claim["wonBy"]]
    world = story.worlds[who.world]
    met = {given["payload"]["visitKey"]: given["payload"] for given in world.written() if given["payload"].cls.name == "Meet"}
    told = [given["payload"] for given in world.written() if given["payload"].cls.name == "VisitEvent"]
    told = [one for one in told if one["visitKey"] in met and one["shares"]["played"] == claim["takesPlace"] and one["shares"]["didBetter"]]
    best = {
        story.cast[met[one["visitKey"]]["ourPet"]].key
        if one["shares"]["didBetter"] == met[one["visitKey"]]["ourSide"]
        else met[one["visitKey"]]["introduces"]["key"]
        for one in told
    }
    if best and who.key not in best:
        did = listed(sorted(best))
        yield f"{claim.label} says that {who.name} does best in {claim['takesPlace']}, but both phones agreed that {did} did"


def check_nothing_is_assumed(o: Ontology, story: Story) -> Iterator[str]:
    """No creature starts with an impression of what a claim says it will come to expect, want or do something with, and nobody is told the
    refusal that a story is meant to show.

    An impression that isn't what a claim is about is fine: a story about a touch can start with whom a pet trusts.
    """
    for says, claim in story.claims():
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
            if says == "mustNever" and part.cls.name == "PairingMade":
                yield from handed_in(story, part)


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
    """What is wrong with the stories."""
    return looked_at(o)[0]


def outdated(o: Ontology) -> list[str]:
    """What the stories say that today's numbers don't bear out, for the build to report: which story, and which number."""
    return looked_at(o)[1]


def looked_at(o: Ontology) -> tuple[list[str], list[str]]:
    """What is wrong with the stories, and what is only outdated. Each stage relies on the one before it, so the first to find something
    wrong is the last. Worked out once for each ontology that is loaded."""
    if (known := o.__dict__.get("_stories")) is not None:
        return known
    stories, problems = read_all(o)
    reported: list[str] = []
    kept = [check_pets_pair_with_friends, check_pets_never_pair_with_kin, check_partners_are_no_kin, check_pets_die_fairly]
    kept.append(check_no_pet_was_skipped)
    for checks in ([check_start], [check_inputs, check_claims, check_nothing_is_assumed, *kept]):
        if problems:
            break
        for s, one in ((s, one) for s in stories for one in checks):
            for problem in one(o, s):
                (reported if isinstance(problem, Outdated) else problems).append(f"{s.file}: {problem}")
    found = o.__dict__["_stories"] = list(dict.fromkeys(problems)), list(dict.fromkeys(reported))
    return found
