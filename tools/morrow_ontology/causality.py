"""Checks the rules of life that only show in the whole graph of causes and effects."""

from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass

import networkx
from rdflib import URIRef

from .model import LIFE, Ontology, name_of

# Loops with more links than this aren't looked for: finding every loop takes far longer as they get longer.
LONGEST_LOOP = 8


@dataclass(frozen=True)
class Influence:
    uri: URIRef
    cause: URIRef
    effect: URIRef
    sign: int
    curve: str
    reinforces: bool


def influences(o: Ontology) -> list[Influence]:
    return [
        Influence(
            uri=i,
            cause=o.value(i, LIFE.cause),
            effect=o.value(i, LIFE.effect),
            sign=1 if o.value(i, LIFE.strength) > 0 else -1,
            curve=o.value(i, LIFE.responseCurve),
            reinforces=o.value(i, LIFE.reinforcesBecause) is not None,
        )
        for i in o.instances(LIFE.InfluenceDefinition)
    ]


def reachable(links: list[Influence], starts: Iterable[URIRef]) -> set[tuple[URIRef, int]]:
    """Everything the starts can move, each with the direction (1 up, -1 down) more of a start can push it."""
    found: set[tuple[URIRef, int]] = set()
    frontier = [(start, 1) for start in starts]
    while frontier:
        node, sign = frontier.pop()
        for link in links:
            step = (link.effect, sign * link.sign)
            if link.cause == node and step not in found:
                found.add(step)
                frontier.append(step)
    return found


@dataclass(frozen=True)
class Possible:
    """What can ever happen, starting from a newborn with nothing learned."""

    signals: set[URIRef]
    actions: set[URIRef]
    capabilities: set[URIRef]


def possible(o: Ontology, links: list[Influence]) -> Possible:
    """Grows the set of possible things until nothing new appears.

    So an action whose capability can only come from doing that same action is never possible.
    """
    genes = o.instances(LIFE.GeneDefinition)
    offers = [set(o.values(thing, LIFE.offersAffordance)) for thing in o.instances(LIFE.ObjectDefinition)]
    signals = {s for s in o.instances(LIFE.SignalDefinition) if o.value(s, LIFE.comesFromSurroundings)}
    while True:
        rising = {node for node, sign in reachable(links, [*genes, *signals]) if sign > 0}

        def met(requirement: URIRef, rising: set[URIRef] = rising) -> bool:
            quantity = o.value(requirement, LIFE.requiredQuantity)
            return quantity in rising or (o.value(quantity, LIFE.startingLevel) or 0) >= o.value(requirement, LIFE.minimumLevel)

        capabilities = {c for c in o.instances(LIFE.CapabilityDefinition) if all(met(r) for r in o.values(c, LIFE.hasRequirement))}
        actions = set()
        for action in o.instances(LIFE.ActionDefinition):
            affordances = set(o.values(action, LIFE.needsAffordance))
            has_object = not affordances or any(affordances <= offered for offered in offers)
            if has_object and set(o.values(action, LIFE.needsCapability)) <= capabilities:
                actions.add(action)
        grown = signals | {s for a in actions for s in o.values(a, LIFE.producesSignal)}
        if grown == signals:
            return Possible(signals, actions, capabilities)
        signals = grown


def check_life_stages(o: Ontology) -> list[str]:
    """The stages cover all of life, in order, with no gap."""
    stages = sorted(o.instances(LIFE.LifeStageDefinition), key=lambda s: o.value(s, LIFE.startsAtDay))
    if not stages:
        return ["there are no life stages"]
    problems = []
    if o.value(stages[0], LIFE.startsAtDay) != 0:
        problems.append(f"life starts at day 0, but {name_of(stages[0])} starts at day {o.value(stages[0], LIFE.startsAtDay):g}")
    for stage, following in zip(stages, stages[1:]):
        if o.value(stage, LIFE.endsAtDay) != o.value(following, LIFE.startsAtDay):
            problems.append(f"{name_of(stage)} must end on the day {name_of(following)} starts")
    if o.value(stages[-1], LIFE.endsAtDay) is not None:
        problems.append(f"{name_of(stages[-1])} is the last stage, so it can't have endsAtDay")
    return problems


def check_windows(o: Ontology) -> list[str]:
    """Undecided tissue decides for good, and every influence is strong and quick enough to matter."""
    # Not in the shapes, because SHACL compares values as written, so its 0.0 isn't 0.
    idle = [i for i in o.instances(LIFE.InfluenceDefinition) if o.value(i, LIFE.strength) == 0]
    problems = [f"{name_of(influence)}.strength is 0, so it does nothing" for influence in idle]
    for primordium in o.instances(LIFE.PrimordiumDefinition):
        window = o.value(primordium, LIFE.developsDuring)
        if o.value(window, LIFE.afterClosing) != "Irreversible":
            problems.append(f"{name_of(primordium)} becomes one thing for life, so {name_of(window)} must be Irreversible")
    for influence in o.instances(LIFE.InfluenceDefinition):
        effect = o.value(influence, LIFE.effect)
        window = o.value(o.value(effect, LIFE.fateOf) or effect, LIFE.developsDuring)
        closes = o.value(window, LIFE.closesAtDay) if window is not None else None
        if closes is None:
            continue
        open_seconds = (closes - o.value(window, LIFE.opensAtDay)) * 86400
        if o.value(o.value(influence, LIFE.actsEvery), LIFE.stepSeconds) > open_seconds:
            problems.append(f"{name_of(influence)} acts too slowly to ever act before {name_of(window)} closes")
    return problems


def check_nature_and_nurture(o: Ontology) -> list[str]:
    """Every signal can happen, every action can be done, and what develops depends on both genes and experience."""
    links = influences(o)
    can = possible(o, links)
    problems = []
    for signal in o.instances(LIFE.SignalDefinition):
        if signal not in can.signals:
            problems.append(f"{name_of(signal)} can never happen: no possible action produces it")
    for capability in o.instances(LIFE.CapabilityDefinition):
        if capability not in can.capabilities:
            problems.append(f"{name_of(capability)} can never develop from what a newborn can do and be given")
    for action in o.instances(LIFE.ActionDefinition):
        if action not in can.actions:
            problems.append(f"{name_of(action)} can never be done: no object affords it, or what it needs can't develop")
        if o.value(action, LIFE.performedBy) == "Caretaker" and o.values(action, LIFE.needsCapability):
            problems.append(f"{name_of(action)} is the caretaker's, so it can't need a creature's capability")

    from_genes = {node for node, _ in reachable(links, o.instances(LIFE.GeneDefinition))}
    from_signals = {node for node, _ in reachable(links, can.signals)}
    for quantity in o.instances(LIFE.TraitDefinition) + o.instances(LIFE.FateDefinition):
        innate = o.value(quantity, LIFE.innateBecause) is not None
        if quantity not in from_genes:
            problems.append(f"no gene has any influence on {name_of(quantity)}")
        if quantity not in from_signals and not innate:
            problems.append(f"no experience has any influence on {name_of(quantity)}; add one, or say innateBecause")
        if quantity in from_signals and innate:
            problems.append(f"{name_of(quantity)} says it is innate, but experience influences it")
    return problems


def check_feedback_loops(o: Ontology) -> list[str]:
    """A loop that feeds itself is there on purpose, and flattens out."""
    links = influences(o)
    problems = [
        f"{name_of(link.uri)} may reinforce itself, so its responseCurve must be Saturating"
        for link in links
        if link.reinforces and link.curve != "Saturating"
    ]
    # Two influences can join the same pair, so each influence is a node of its own between its cause and effect.
    graph = networkx.DiGraph()
    by_uri = {link.uri: link for link in links}
    for link in links:
        graph.add_edge(link.cause, link.uri)
        graph.add_edge(link.uri, link.effect)
    allowed_in_use = set()
    for cycle in networkx.simple_cycles(graph, length_bound=2 * LONGEST_LOOP):
        loop = [by_uri[node] for node in cycle if node in by_uri]
        sign = 1
        for link in loop:
            sign *= link.sign
        if sign < 0:
            continue
        allowed = {link.uri for link in loop if link.reinforces}
        allowed_in_use |= allowed
        if not allowed:
            names = sorted(name_of(link.uri) for link in loop)
            problems.append(f"this loop feeds itself; give one link reinforcesBecause, or break it: {', '.join(names)}")
    for link in links:
        if link.reinforces and link.uri not in allowed_in_use:
            problems.append(f"{name_of(link.uri)} says reinforcesBecause but is in no loop that feeds itself")
    return problems


def check_conditions(o: Ontology) -> list[str]:
    """No creature is born ill or rests into an illness that kills it unseen, and the player can always help."""
    links = influences(o)
    can = possible(o, links)
    problems = []
    for condition in o.instances(LIFE.ConditionDefinition):
        name = name_of(condition)
        state = o.value(condition, LIFE.drivenByState)
        high = o.value(condition, LIFE.harmfulWhen) == "High"
        limit, birth = o.value(condition, LIFE.setsInAt), o.value(state, LIFE.startingLevel)
        if (birth >= limit) if high else (birth <= limit):
            problems.append(f"every creature would be born with {name}")

        reliefs = o.values(condition, LIFE.relievedByAction)
        for action in reliefs:
            helps = (state, -1 if high else 1) in reachable(links, o.values(action, LIFE.producesSignal))
            if not helps:
                problems.append(f"{name_of(action)} is meant to relieve {name}, but nothing it causes moves {name_of(state)} that way")
        if not any(a in can.actions and o.value(a, LIFE.performedBy) == "Caretaker" for a in reliefs):
            problems.append(f"the player can do nothing about {name}: no caretaker action relieves it")
    return problems


def report(o: Ontology) -> list[str]:
    """What is declared but does nothing yet. Allowed, since a design grows one piece at a time."""
    links = influences(o)
    causes, effects = {link.cause for link in links}, {link.effect for link in links}
    required = {o.value(r, LIFE.requiredQuantity) for r in o.instances(LIFE.RequirementDefinition)}
    driving = {o.value(c, LIFE.drivenByState) for c in o.instances(LIFE.ConditionDefinition)}

    lines = []
    for cls in (LIFE.GeneDefinition, LIFE.SignalDefinition):
        lines += [f"{name_of(q)} influences nothing" for q in o.instances(cls) if q not in causes]
    for quantity in o.instances(LIFE.ChangeableQuantity):
        if quantity not in effects:
            lines.append(f"nothing influences {name_of(quantity)}")
        if o.is_a(quantity, LIFE.StateDefinition) and quantity not in causes | required | driving:
            lines.append(f"{name_of(quantity)} has no effect on anything")
    referenced = set(o.data.objects())
    for cls in (
        LIFE.TimescaleDefinition,
        LIFE.WindowDefinition,
        LIFE.AffordanceDefinition,
        LIFE.CapabilityDefinition,
        LIFE.RequirementDefinition,
        LIFE.WarningSignDefinition,
    ):
        lines += [f"nothing uses {name_of(i)}" for i in o.instances(cls) if i not in referenced]
    return lines
