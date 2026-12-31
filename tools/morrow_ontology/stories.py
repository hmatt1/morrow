"""Reads the stories in ontology/samples/stories, and checks that they can be told at all.

A story is how a world starts, what is asked of it, and what must or must never come of that. Its world is written with the same
entities, components and records as a save, so a story that passes shows that the ontology can describe that life.

Nothing lives a story yet, because there is no simulation. What is checked here is that it is well formed, that nothing it claims is
impossible, and that it doesn't start with what it is meant to show. Whether it comes true is for the simulation to show: the
stories will be its acceptance tests.
"""

from __future__ import annotations

import math
from collections.abc import Iterator
from dataclasses import dataclass, field, replace
from pathlib import Path

from rdflib import RDF, Graph, URIRef
from rdflib.term import Node

from .causality import CREATURES, Reach, Scene, is_a, reach
from .inheritance import block_problems, repeated
from .model import LIFE, SAMPLES, Component, Entry, JsonObject, Ontology, Reader, expand, name_of, parse_json, shown, with_rule
from .structure import SECONDS_IN_A_DAY, shape_problems

STORIES = f"{SAMPLES}/stories"
ROLES = {"Doer": "doer", "Other": "other", "Thing": "thing", "Place": "place"}

# What an input brings into the world, by its class: what sort of entity, and the field with its kind.
BRINGS = {
    "AddThing": ("Thing", "addsThing"),
    "AddPlace": ("Place", "addsPlace"),
    "AddCaretaker": ("Caretaker", None),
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

    @property
    def sort(self) -> str | None:
        """What it counts as in what can happen as the story begins: an egg, a creature, a caretaker or some kind of thing or place."""
        if self.entity == "Creature":
            return "Creature" if self.has("hatchedSecond") is not None else "Egg"
        return self.entity if self.entity in ("Caretaker", "Outsider") else self.kind

    def sorts(self, o: Ontology, by: float = math.inf) -> tuple[str | None, ...]:
        """Everything it can count as up to some second. An egg can hatch on the way, but not before its species lets it."""
        if self.sort != "Egg":
            return (self.sort,)
        old = (by - self.has("beganSecond")) / SECONDS_IN_A_DAY
        ready = reach(o).obstacle(o.entry(self.kind)["hatchesWhen"], Scene({"Self": ("Self", "Egg")}, ages=(0.0, old))) is None
        return CREATURES if ready else ("Egg",)

    def has(self, name: str) -> object:
        """One field of what it starts with, or None."""
        return next((c[name] for c in self.components.values() if name in c.values), None)


@dataclass(frozen=True)
class Story:
    file: str
    entry: Entry
    cast: dict[str, Individual]
    begins: int

    @property
    def name(self) -> str:
        return self.entry.name

    def sent(self) -> Iterator[tuple[Entry, int]]:
        """Every input with each second at which it is sent, in no particular order."""
        for given in self.entry["inputs"]:
            yield given, given["second"]
        for repeat in self.entry["repeats"]:
            for index in range(repeat["times"]):
                yield repeat["input"], repeat["input"]["second"] + index * repeat["everySeconds"]

    def claims(self) -> Iterator[tuple[str, Entry]]:
        """Every claim, with the field it is in: must or mustNever."""
        for says in ("must", "mustNever"):
            for claim in self.entry[says]:
                yield says, claim


# ---- Reading ----


def read(o: Ontology, path: Path) -> tuple[Story | None, Graph, list[str]]:
    """One story, its graph for the shapes, and what is wrong with how it is written."""
    reader = Reader(o, f"{STORIES}/{path.name}")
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
    story = Story(reader.file, entries[0], {}, 0)
    problems = [f"{reader.file}: {problem}" for problem in introduce(o, reader.graph, story, entities)]
    begins = next((i.has("lastBoundary") for i in story.cast.values() if i.entity == "World"), None)
    return replace(story, begins=begins or 0), apart(reader.graph, story), problems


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
    """Fills the cast with everyone the story starts with, and everyone its inputs bring."""
    for name, (cls, components) in entities.items():
        individual = Individual(name, cls, None, -math.inf, components=components)
        defined_by = o.entities[cls].kind
        kind = next((c[f.name] for c in components.values() for f in c.cls.fields.values() if f.range == defined_by), None)
        if seen := individual.has("lastSeen"):
            kind = seen["species"]
        story.cast[name] = replace(individual, kind=kind)
    inputs = {given["inputId"]: given for given in story.entry["inputs"] if given["inputId"]}
    for arrival in story.entry["arrivals"]:
        name, given = arrival["newcomer"], inputs.get(arrival["broughtBy"])
        payload = given["payload"] if given else None
        if name is None or payload is None or payload.cls.name not in BRINGS:
            yield f"{arrival.label} says {name} is brought by {arrival['broughtBy']}, which is no input that brings anyone or anything"
        elif name in story.cast or name in o.entries:
            yield f"{arrival.label} brings {name}, but that is already the name of something else"
        else:
            cls, kind = BRINGS[payload.cls.name]
            story.cast[name] = Individual(name, cls, payload[kind] if kind else None, given["second"] or 0)
            graph.add((LIFE[name], RDF.type, LIFE[cls]))
    for given in story.entry["inputs"]:
        gone = given["payload"].get("removesThing") if given["payload"] else None
        if gone in story.cast:
            story.cast[gone] = replace(story.cast[gone], until=given["second"] or 0)


def apart(graph: Graph, story: Story) -> Graph:
    """The same graph, with the name of the story before everyone in it, so that two stories can each have a Pip."""

    def renamed(node: Node) -> Node:
        inside = isinstance(node, URIRef) and str(node).startswith(str(LIFE)) and name_of(node).split("/")[0] in story.cast
        return LIFE[f"{story.name}/{name_of(node)}"] if inside else node

    renewed = Graph()
    for s, p, v in graph:
        renewed.add((renamed(s), p, renamed(v)))
    return renewed


def read_all(o: Ontology) -> tuple[list[Story], list[str]]:
    """Every story, held to the shapes together."""
    paths = sorted((o.root / "ontology" / STORIES).glob("*.jsonld"))
    if not paths:
        return [], [f"there are no stories in ontology/{STORIES}"]
    stories: dict[str, Story] = {}
    problems: list[str] = []
    told = Graph()
    for path in paths:
        story, graph, wrong = read(o, path)
        problems += wrong
        if story is None:
            continue
        if story.name in stories:
            problems.append(f"{story.file}: {story.name} is told twice, here and in {stories[story.name].file}")
        stories[story.name] = story
        told += graph
    if not problems:
        # The definitions are there for the stories to refer to. They have passed these shapes already.
        for problem in shape_problems(o, told, beside=o.data):
            story = next((s for s in stories.values() if problem.startswith(s.name)), None)
            problems.append(f"{story.file}: {problem}" if story else problem)
    return list(stories.values()), problems


# ---- What a story starts with ----


def check_start(o: Ontology, story: Story) -> Iterator[str]:
    """Everyone is complete enough to be there, and has only what one of its kind can have."""
    can = reach(o)
    worlds = [i for i in story.cast.values() if i.entity == "World"]
    if len(worlds) != 1 or worlds[0].has("lastBoundary") is None:
        yield "must start with exactly one World, with a lastBoundary: the moment at which the story begins"
    for i in story.cast.values():
        if i.since > -math.inf:
            continue
        for component in (c for c in o.components() if i.entity in c.owned_by):
            yield from incomplete(i, component)
        yield from mistakes(o, can, story, i)


def incomplete(i: Individual, component: Component) -> Iterator[str]:
    """What an entity can't be without: what it is, when it began, and where it is. A creature that says nothing of who it is or where it
    comes from is a founder with a key of its own."""
    lasting = component.write_once and component.also_written_by is None and not (i.entity == "Creature" and component.name == "Identity")
    for f in component.fields.values():
        needed = (lasting and not f.optional and f.keyed_by is None and f.bound is None) or (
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
            if f.identified_by:
                identities = [tuple(record[key] for key in f.identified_by) for record in value]
                if len(set(identities)) < len(identities):
                    yield f"{i.name}.{f.name} has two records with the same {' and '.join(f.identified_by)}"
        for part in component.walk():
            late = [name for name in part.cls.fields if name in PAST and (part[name] or 0) > story.begins]
            yield from (f"{part.label}.{name} is after the story begins" for name in late)
    yield from odd_lives(story, i)
    yield from genome_problems(o, i)
    yield from body_problems(o, i)


def odd_lives(story: Story, i: Individual) -> Iterator[str]:
    """What is wrong with who somebody is and where they come from."""
    if i.has("hatchedSecond") is not None and (i.has("beganSecond") or 0) > i.has("hatchedSecond"):
        yield f"{i.name} hatched before it began"
    for key in ("key", "geneticOrigin"):
        if i.has(key) == "":
            yield f"{i.name}.{key} says nothing"
    # A creature here and someone elsewhere can have one key: then two histories claim the same individual.
    twins = [
        j.name for j in story.cast.values() if j.name < i.name and j.entity == i.entity and i.has("key") and j.has("key") == i.has("key")
    ]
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


def genome_problems(o: Ontology, i: Individual) -> Iterator[str]:
    """Why a genome a story gives can't be read, by the same rules as what founders begin with."""
    for name in ("firstSet", "secondSet"):
        if (inherited := i.has(name)) is None:
            continue
        for block in repeated(block["block"] for block in inherited["blocks"]):
            yield f"{i.name}.{name} has {block} twice"
        for block in inherited["blocks"]:
            yield from block_problems(o, block)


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
    ids: set[str] = set()
    moments: set[tuple[int, int]] = set()
    for given in [*story.entry["inputs"], *(repeat["input"] for repeat in story.entry["repeats"])]:
        if given["inputId"] in ids:
            yield f"{given.label}.inputId is {given['inputId']} a second time, and the same id twice does nothing"
        ids.add(given["inputId"])
        if given["appliedSecond"] is not None:
            yield f"{given.label} has an appliedSecond, but nothing has been applied yet"
        if given["second"] <= story.begins:
            yield f"{given.label} is sent at {given['second']}, but the story begins at {story.begins}"
        if given["payload"].cls.name == "Found" and given["second"] != 0:
            yield f"{given.label} founds somebody at {given['second']}, but founders begin only in a world's first second"
        if given["payload"].cls.name == "Act":
            act = given["payload"]
            yield from misfits(o, story, act["action"], act["participants"], act.label, (given["second"],) * 2, "Caretaker")
    for given, second in story.sent():
        if (second, given["sequence"]) in moments:
            yield f"{given.label} has the same second and sequence as another input, so nothing says which comes first"
        moments.add((second, given["sequence"]))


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


def closings(story: Story, claim: Entry) -> Iterator[str]:
    for second in claim["sameWhenClosedAt"]:
        if not story.begins < second < claim["bySecond"]:
            yield f"{claim.label} closes the app at {second}, which is not between the start of the story and its bySecond"


def comparison_problems(o: Ontology, story: Story, claim: Entry) -> Iterator[str]:
    more, less = claim["more"], claim["less"]
    asks = {"LevelObservation": "levelOf", "ExpectationObservation": "expectationIn", "InclinationObservation": None}
    key = asks[more.cls.name]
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


def said(entry: Entry) -> tuple:
    """What an observation says, to compare it with another."""
    return tuple(sorted((key, said(value) if isinstance(value, Entry) else value) for key, value in entry.values.items()))


def sort_of(o: Ontology, story: Story, cue: str) -> str | None:
    """What a cue counts as in what can be expected: an individual, a kind, or an action or happening."""
    if cue in story.cast:
        return story.cast[cue].sort
    return "Creature" if is_a(o, cue, "Species") else cue


def observation_problems(o: Ontology, story: Story, observation: Entry) -> Iterator[str]:
    second = observation["atSecond"]
    if second < story.begins:
        yield f"{observation.label} looks at {second}, before the story begins"
    about = {observation.get("whose"), observation.get("mindOf"), observation.get("expectedOf")} & set(story.cast)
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
    elif observation.cls.name == "InclinationObservation":
        action, people = observation["inclinationTo"], observation["involving"]
        yield from misfits(o, story, action, people, observation.label, (second, second), doer="Creature", mind=observation["mindOf"])


def is_given(o: Ontology, story: Story, observation: Entry) -> bool:
    """Whether an observation says no more than what the story starts with: at its start, or of a gene it gives."""
    if observation["atSecond"] <= story.begins:
        return True
    if observation.cls.name != "LevelObservation" or story.cast[observation["whose"]].since > -math.inf:
        return False
    owner, quantity = story.cast[observation["whose"]], observation["levelOf"]
    if quantity in (owner.has("committedTraitLevels") or {}):
        return True
    return is_a(o, quantity, "Gene") and owner.has("firstSet") is not None and owner.has("secondSet") is not None


def incident_problems(o: Ontology, story: Story, claim: Entry, settled: bool) -> Iterator[str]:
    event, outcome, people = claim["takesPlace"], claim["endingAs"], claim["involving"]
    if claim["fromSecond"] <= story.begins:
        yield f"{claim.label} looks from {claim['fromSecond']} on, but only what ends after {story.begins} is part of the story"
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
    for checks in ([check_start], [check_inputs, check_claims, check_nothing_is_assumed]):
        if problems:
            break
        problems += [f"{s.file}: {problem}" for s in stories for one in checks for problem in one(o, s)]
    return list(dict.fromkeys(problems))
