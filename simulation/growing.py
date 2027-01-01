"""What a creature is born with and becomes: Starting, Development, Committing, Hatching and Aging (section 7, and 13 for old age)."""

from __future__ import annotations

from collections.abc import Callable
from typing import Any

from .book import Book, Entry
from .feeling import Pushes, pushes_on
from .friends import inherited
from .numbers import DAY, HOUR, LN2, clamp, drawn, exp2, move, shorter_way, triangle
from .rules import Look, PartKey, Roles, Rules, above, date_of, gathered, is_core, local_day, part_passes, seconds_in
from .world import NOTHING, WORLD, Handle

SETS = {"First": "firstSet", "Second": "secondSet"}


# ---- What is inherited ----


def line_of(rules: Rules, species: Entry, home_kind: str, chance: Callable[[str], float]) -> Entry | None:
    """The line a founder comes of: one of those of its species that are found in such a home, each as likely as another.
    Section 7, Lines."""
    lines = [e for e in rules.book.all("LineDefinition") if e["ofSpecies"] == species["@name"] and e["foundIn"] == home_kind]
    return lines[int(chance("line") * len(lines))] if lines else None


def founders_genome(species: Entry, draw: Any, line: Entry | None = None) -> dict[str, Any]:
    """Two sets, each drawn by itself (section 7, Founders). `draw` gives a number for whatever it is asked for. What a line gives takes the
    place of the same block of its species, whole."""

    def level(given: Entry, *about: str) -> float:
        return clamp(given["founderMean"] + given["founderSpread"] * triangle(draw(*about)))

    founds = {block["block"]: block for one in (species, line) if one for block in one["foundsWith"]}
    genome = {}
    for which in SETS.values():
        blocks = []
        for name, block in sorted(founds.items()):
            alleles = [
                {"address": a["address"], "gene": a["gene"], "level": level(a, which, name, a["address"], a["gene"])}
                for a in sorted(block["foundsAlleles"], key=lambda a: a["address"])
            ]
            sprouts = [
                {
                    **{k: s[k] for k in ("address", "onRegion", "onSprout", "along", "around", "leaning", "turned", "rolled", "mirrored")},
                    "inheritedLevels": {
                        one["quality"]: level(one, which, name, s["address"], one["quality"])
                        for one in sorted(s["foundsLevels"], key=lambda one: one["quality"])
                    },
                    "startsAt": {one["quality"]: one["startingLevel"] for one in s["foundsLevels"] if one["startingLevel"] is not None},
                }
                for s in sorted(block["foundsSprouts"], key=lambda s: s["address"])
            ]
            blocks.append({"block": name, "alleles": alleles, "sprouts": sprouts})
        genome[which] = {"blocks": blocks}
    return genome


def goes_round(book: Book, channel: str) -> bool:
    return book[channel].get("primitive") in book.data["goesRound"]


def halfway(book: Book, one: dict[str, Any], other: dict[str, Any]) -> dict[str, Any]:
    """The sprout that lies halfway between two: what the body itself grows from when it takes after both parents."""

    def between(a: float, b: float, round_one: bool) -> float:
        low, high = (a, b) if a <= b else (b, a)
        if not round_one:
            return (low + high) / 2.0
        x = low + shorter_way(low, high) / 2.0
        return x - int(x) if x >= 0.0 else x + 1.0

    mine, theirs = one["inheritedLevels"], other["inheritedLevels"]
    levels = {
        name: between(mine.get(name, theirs.get(name)), theirs.get(name, mine.get(name)), goes_round(book, name))
        for name in sorted({*mine, *theirs})
    }
    return {
        **one,
        "leaning": between(one["leaning"], other["leaning"], False),
        "turned": between(one["turned"], other["turned"], True),
        "inheritedLevels": levels,
        "startsAt": {**(other.get("startsAt") or {}), **(one.get("startsAt") or {})},
    }


def variants(genome: dict[str, Any], block: str) -> dict[str, dict[str, dict[str, Any]]]:
    """The sprouts of one block by address, in each set that has it."""
    found = {}
    for which, name in SETS.items():
        for one in (genome.get(name) or NOTHING).get("blocks") or ():
            if one["block"] == block:
                found[which] = {s["address"]: s for s in one.get("sprouts") or ()}
    return found


def grown_from(book: Book, genome: dict[str, Any], block: str, origin: str) -> str | None:
    """Which of its two variants of a block a body grows from (section 7, Which variant)."""
    has = variants(genome, block)
    if not any(has.values()):
        return None
    if len(has) == 1:
        return next(iter(has))
    how, first, second = book[block]["scaffoldExpression"], len(has["First"]), len(has["Second"])
    if how == "Blended":
        return "Both"
    if first == second:
        return "First" if drawn(origin, "grown from", block) < 0.5 else "Second"
    return "First" if (first > second) == (how == "Fuller") else "Second"


def sprouts_of(book: Book, genome: dict[str, Any], scaffolds: dict[str, Any]) -> dict[str, dict[str, dict[str, Any]]]:
    """By block and address, the sprouts a body grows from."""
    found = {}
    for block, scaffold in sorted(scaffolds.items()):
        has = variants(genome, block)
        if scaffold["grownFrom"] != "Both":
            found[block] = has[scaffold["grownFrom"]]
        else:
            one, other = has["First"], has["Second"]
            found[block] = {a: halfway(book, one.get(a, other.get(a)), other.get(a, one.get(a))) for a in sorted({*one, *other})}
    return found


def begun_body(rules: Rules, species: Entry, genome: dict[str, Any], origin: str) -> tuple[dict[str, Any], dict[PartKey, dict[str, Any]]]:
    """What a body is built on, and its parts as they begin."""
    book = rules.book
    if species["core"] is None:
        return {"core": None, "scaffolds": {}}, {}
    open_regions = {r["region"] for r in book[species["core"]]["coreRegions"] if r["takesParts"]}
    scaffolds = {}
    for block in book.all("BlockDefinition"):
        which = grown_from(book, genome, block["@name"], origin)
        if which:
            scaffolds[block["@name"]] = {"block": block["@name"], "grownFrom": which}
    waiting: list[tuple[int, str, str, dict[str, Any], bool]] = []
    for block, sprouts in sprouts_of(book, genome, scaffolds).items():
        for address, sprout in sprouts.items():
            deep, twice, one = 0, bool(sprout["mirrored"]), sprout
            while one is not None and one.get("onSprout") and deep <= len(sprouts):
                deep, one = deep + 1, sprouts.get(one["onSprout"])
                twice = twice or bool(one and one["mirrored"])
            if one is not None and (is_core(sprout) or one.get("onRegion") in open_regions):
                waiting.append((deep, block, address, sprout, twice))
    body: dict[PartKey, dict[str, Any]] = {}
    count = 0
    for _, block, address, sprout, twice in sorted(waiting, key=lambda w: w[:3]):
        if not is_core(sprout):
            count += 2 if twice else 1
            if count > species["bodyLimits"]["mostParts"]:
                break
        levels, starts = sprout["inheritedLevels"], sprout.get("startsAt") or NOTHING
        for side in ("Original", "Mirrored") if twice else ("Middle",):
            body[block, address, side] = {
                "block": block,
                "address": address,
                "onSide": side,
                **{k: sprout.get(k) for k in ("onRegion", "onSprout", "along", "around", "leaning", "turned", "rolled")},
                "measures": {q: starts.get(q, book[q]["startingLevel"]) for q in sorted(levels) if rules.sort[q] == "Channel"},
                "evidence": {q: levels[q] * book[q]["leaningCounts"] for q in sorted(levels) if rules.sort[q] == "Direction"},
            }
    # What parts start with is shared out like any growth, from nothing.
    asked = {key: dict(part["measures"]) for key, part in body.items()}
    bare = {key: {**part, "measures": dict.fromkeys(part["measures"], 0.0)} for key, part in body.items()}
    shares = shared_out(rules, bare, asked)
    for part in body.values():
        part["measures"] = {q: level * shares.get(q, 1.0) for q, level in part["measures"].items()}
    used = {block: one for block, one in scaffolds.items() if any(key[0] == block for key in body)}
    return {"core": species["core"], "scaffolds": used}, dict(sorted(body.items()))


def shared_out(rules: Rules, body: dict[PartKey, dict[str, Any]], rises: dict[PartKey, dict[str, float]]) -> dict[str, float]:
    """By channel, how much of what would rise can (section 7, What competes)."""
    shares: dict[str, float] = {}
    for allocation in rules.book.all("AllocationDefinition"):
        takes = {use["channel"]: use["takes"] for use in allocation["uses"]}
        wanted = taken = 0.0
        for key, part in body.items():
            if is_core(part):
                continue
            for channel, each in takes.items():
                taken += each * part["measures"].get(channel, 0.0)
                rise = rises.get(key, NOTHING).get(channel, 0.0)
                if rise > 0.0:
                    wanted += each * rise
        whole = 1.0
        if allocation["sharedAmong"] is not None:
            # Counted part by part, joined or not: how much there is was settled as the body began. FINDINGS:joined-share
            among = gathered(body, {"committedJoins": {}, "committedDirections": {}}, rules.book[allocation["sharedAmong"]]["reckonedFrom"])
            whole = 1.0 + (max(among, 1.0) - 1.0) * allocation["furtherShare"]
        left = max(0.0, whole - taken)
        if wanted > left:
            for channel in takes:
                shares[channel] = min(shares.get(channel, 1.0), left / wanted)
    return shares


# ---- Starting ----


def starting_states(book: Book, species: Entry, phase: str) -> dict[str, float]:
    """The states a creature has in a phase of its life, each as it begins (section 4)."""
    named = {s["state"]: s["level"] for s in species["startsWith"]}
    levels = {}
    for e in book.all("StateDefinition"):
        if e["describes"] == "Creature" and e["during"] in (phase, "Both"):
            if e["@name"] in named or (not e["onlyIfNamed"] and all(book[name]["onlyIfNamed"] for name in named)):
                levels[e["@name"]] = named.get(e["@name"], e["startingLevel"])
    return levels


def starting_traits(book: Book, species: Entry) -> dict[str, float]:
    return {e["@name"]: e["startingLevel"] for e in book.all("TraitDefinition") if species["temper"] or e["aspect"] != "Character"}


def starting(h: Handle, rules: Rules, second: int) -> None:
    """Gives whoever has just begun all it begins with. Newer rules for somebody who lives already aren't built (section 14)."""
    me, t = h.me, h.t
    if t["StateLevels"][me]:
        return
    species, lineage = rules.book[t["CreatureKind"][me]], t["Lineage"][me]
    is_founder = "foundedIn" in (lineage.get("descent") or NOTHING)
    origin = lineage.get("geneticOrigin") or t["Identity"][me]
    genome = t["Genome"][me]
    if genome.get("firstSet") is None:
        if is_founder:
            home = t["HomeKind"][t["PartOfHome"][h.place_of(me)]]
            line = line_of(rules, species, home, lambda what: h.chance(me, what))
            genome = founders_genome(species, lambda *about: h.chance(me, "founder", *about), line)
            if line:
                h.write("Lineage", me, {**lineage, "ofLine": line["@name"]})
        else:  # a child was given all of it as its homes agreed, and nothing is drawn
            genome = inherited(h.singleton("Pairings"), t["Identity"][me])
            if genome is None:
                raise ValueError(f"{t['Identity'][me]} has parents, and nobody here has approved what it has from them")
        h.write("Genome", me, genome)
    since = t["Hatching"][me]["hatchedSecond"]
    if since is None and not species["hatchesWhen"]:
        since = second
        day = date_of(local_day(h.singleton("Origin"), h.singleton("Clock")["localOffset"], second)).isoformat()
        h.write("Hatching", me, {"hatchedSecond": second, "localDay": day})
    # How long a founder's egg had lain there by itself when it was found, or until it hatched.
    lain = (second if since is None else since) - t["Beginning"][me] if is_founder else 0
    states = starting_states(rules.book, species, "Egg" if since is None else "Hatched")
    h.write("StateLevels", me, after_lying(rules, states, lain) if since is None else states)
    h.write("TraitLevels", me, starting_traits(rules.book, species))
    scaffolds, body = begun_body(rules, species, genome, origin)
    if lain and body:
        body = body_after_lying(rules, genome, scaffolds["scaffolds"], body, lain)
    h.write("Scaffolds", me, scaffolds)
    h.write("Body", me, body)


def after_lying(rules: Rules, levels: dict[str, float], seconds: int) -> dict[str, float]:
    """The states of an egg that has lain there by itself: one single step in which nothing pushed (section 7, Eggs)."""
    states = rules.states
    return {
        name: clamp(move(x, states[name].rest, states[name].half, 0.0, seconds, states[name].step(seconds)[0]))
        for name, x in levels.items()
    }


def body_after_lying(
    rules: Rules, genome: dict[str, Any], scaffolds: dict[str, Any], body: dict[PartKey, dict[str, Any]], seconds: int
) -> dict[PartKey, dict[str, Any]]:
    """And its body after that step. Only what develops from the beginning on can have moved: nothing has hatched yet."""
    book, goals = rules.book, sprouts_of(rules.book, genome, scaffolds)
    growing = [(key, channels_of(book, part, goals[key[0]][key[1]]["inheritedLevels"]), False) for key, part in body.items()]

    def open_for(quality: str) -> float:
        window = book[book[quality]["developsDuring"]]
        return rules.plasticity(window, seconds / 2.0) if window["countsFrom"] == "Beginning" else 0.0

    return grown_parts(rules, body, growing, lambda key, quality: 0.0, open_for, seconds)


# ---- Development ----


def age_in(look: Look, who: int, window: Entry) -> int | None:
    """The age a window counts in, in seconds at the start of the step."""
    began = look.age_start(who, window["countsFrom"])
    return None if began is None else look.second - began


def openness(rules: Rules, look: Look, who: int, window: str, seconds: int) -> float:
    """How open development is in the middle of a step."""
    e = rules.book[window]
    age = age_in(look, who, e)
    return 0.0 if age is None else rules.plasticity(e, age + seconds / 2.0)


def development(h: Handle, rules: Rules, start: int, end: int) -> None:
    look, me, seconds = Look(rules, h, start), h.me, end - start
    phase = look.phase(me)
    traits = h.t["TraitLevels"][me]
    after = grown_traits(rules, look, me, pushes_on(look, me, rules.on_traits, phase), seconds)
    if after != traits:
        h.write("TraitLevels", me, after)
    body = h.t["Body"][me]
    if body:
        grown = grown_body(rules, look, me, pushes_on(look, me, rules.on_parts, phase), seconds)
        if grown is not body:
            h.write("Body", me, grown)


def grown_traits(rules: Rules, look: Look, me: int, found: Pushes, seconds: int) -> dict[str, float]:
    committed, after = look.t["CommittedTraits"][me], {}
    for name, level in look.t["TraitLevels"][me].items():
        if name in committed:
            after[name] = committed[name]
            continue
        e, force = rules.book[name], 0.0
        for _, _, push in found.get(name, ()):
            force += push
        force *= openness(rules, look, me, e["developsDuring"], seconds)
        if e["halfLifeHours"] is None:
            after[name] = clamp(level + force * seconds)
        else:
            half = e["halfLifeHours"] * HOUR
            after[name] = clamp(move(level, e["restingLevel"], half, force, seconds, exp2(-seconds / half)))
    return after


def channels_of(book: Book, part: dict[str, Any], levels: dict[str, float]) -> list[tuple[str, float, float, bool]]:
    """Each channel of a part with what it grows toward, its half-life in seconds and whether it goes round."""
    return [(c, levels[c], book[c]["halfLifeHours"] * HOUR, goes_round(book, c)) for c in part["measures"]]


def still_growing(look: Look, me: int) -> list[tuple[PartKey, list[tuple[str, float, float, bool]], bool]]:
    """What in a body can still change: of each part its channels that aren't settled, each with what it grows toward, how fast, and whether
    it goes round, and whether the part is still to go some way. It stays so until something more is settled."""
    book, body, committed = look.book, look.t["Body"][me], look.t["CommittedBody"][me]
    kept = look.h.world.notes.get(("growing", me))
    if kept is not None and kept[0] is committed and not look.h.debug:
        return kept[1]
    settled, went = committed["committedMeasures"], committed["committedDirections"]
    goals = sprouts_of(book, look.t["Genome"][me], look.t["Scaffolds"][me]["scaffolds"])
    found = []
    for key, part in body.items():
        channels = [one for one in channels_of(book, part, goals[key[0]][key[1]]["inheritedLevels"]) if (*key, one[0]) not in settled]
        undecided = bool(part["evidence"]) and key not in went
        if channels or undecided:
            found.append((key, channels, undecided))
    look.h.world.notes["growing", me] = committed, found
    return found


def grown_body(rules: Rules, look: Look, me: int, found: Pushes, seconds: int) -> dict[PartKey, dict[str, Any]]:
    """Every part after one step, or the very same body when nothing in it moved."""
    book, body, committed = rules.book, look.t["Body"][me], look.t["CommittedBody"][me]
    growing = still_growing(look, me)
    opens: dict[str, float] = {}

    def force_on(key: PartKey, quality: str) -> float:
        force = 0.0
        for influence, _, push in found.get(quality, ()):
            if not influence.where or part_passes(influence.where, key, body, committed):
                force += push
        return force

    def open_for(quality: str) -> float:
        window = book[quality]["developsDuring"]
        if window not in opens:
            opens[window] = openness(rules, look, me, window, seconds)
        return opens[window]

    return grown_parts(rules, body, growing, force_on, open_for, seconds)


def grown_parts(
    rules: Rules,
    body: dict[PartKey, dict[str, Any]],
    growing: list[tuple[PartKey, list[tuple[str, float, float, bool]], bool]],
    force_on: Callable[[PartKey, str], float],
    open_for: Callable[[str], float],
    seconds: int,
) -> dict[PartKey, dict[str, Any]]:
    """Every part of a body after a step, by how hard something pushes each of its qualities and how open that is."""
    book = rules.book
    lefts: dict[tuple[float, float], float] = {}
    changes: dict[PartKey, dict[str, float]] = {}
    evidence: dict[PartKey, dict[str, float]] = {}
    for key, channels, undecided in growing:
        part = body[key]
        for channel, goal, half, round_one in channels:
            plastic = open_for(channel)
            if not plastic:
                continue
            level, lasts = part["measures"][channel], seconds * plastic
            if (half, lasts) not in lefts:
                lefts[half, lasts] = exp2(-lasts / half)
            force = force_on(key, channel)
            if round_one:
                now = move(level, level + shorter_way(level, goal), half, force, lasts, lefts[half, lasts])
            else:
                now = clamp(move(level, goal, half, force, lasts, lefts[half, lasts]))
            if now != level:
                changes.setdefault(key, {})[channel] = now - level
        if undecided:
            gains = {}
            for direction, held in part["evidence"].items():
                gains[direction] = max(0.0, held + force_on(key, direction) * open_for(direction) * seconds)
            if gains != part["evidence"]:
                evidence[key] = gains
    if not changes and not evidence:
        return body
    shares = shared_out(rules, body, changes)
    grown = {}
    for key, part in body.items():
        change = changes.get(key)
        if change is None and key not in evidence:
            grown[key] = part
            continue
        measures = dict(part["measures"])
        for channel, by in (change or NOTHING).items():
            x = measures[channel] + (by * shares.get(channel, 1.0) if by > 0.0 else by)
            measures[channel] = (x - int(x) if x >= 0.0 else x + 1.0) if goes_round(book, channel) else clamp(x)
        grown[key] = {**part, "measures": measures, "evidence": evidence.get(key, part["evidence"])}
    return grown


# ---- Committing ----


def committing(h: Handle, rules: Rules, start: int, end: int) -> None:
    look, me, book = Look(rules, h, end), h.me, rules.book
    begins = {since: look.age_start(me, since) for since in ("Beginning", "Hatching")}
    # A founder's egg had lain there before anybody found it. What closed in that time closes now, in the first step there is of it.
    lain = seconds_in(book[h.t["CreatureKind"][me]]["foundAtDay"]) if "foundedIn" in (h.t["Lineage"][me].get("descent") or NOTHING) else 0
    before = {
        since: -1 if lain and since == "Beginning" and start - began == lain else start - began
        for since, began in begins.items()
        if began is not None
    }
    if not any(passed < age <= end - begins[since] for since, passed in before.items() for age in rules.settles[since]):
        return

    def closed(window: str, by: int) -> bool:
        e = book[window]
        began = begins[e["countsFrom"]]
        return e["afterClosing"] == "Irreversible" and began is not None and by - began >= seconds_in(e["closesAtDay"])

    lineage = h.t["Lineage"][me]
    origin = lineage.get("geneticOrigin") or ""
    traits = h.t["TraitLevels"][me]
    committed = h.t["CommittedTraits"][me]
    now = {name: level for name, level in traits.items() if closed(book[name]["developsDuring"], end)}
    if any(name not in committed for name in now):
        h.write("CommittedTraits", me, dict(sorted({**now, **committed}.items())))
    body = h.t["Body"][me]
    if body:
        h.write(
            "CommittedBody",
            me,
            settled_body(rules, body, h.t["CommittedBody"][me], lambda q: closed(book[q]["developsDuring"], end), origin),
        )


def settled_body(rules: Rules, body: dict[PartKey, Any], committed: dict[str, Any], closed: Any, origin: str) -> dict[str, Any]:
    """What is settled for good once some windows have closed: the way each part went, its measures, and what it joined."""
    book = rules.book
    measures, ways, joins = (dict(committed[name]) for name in ("committedMeasures", "committedDirections", "committedJoins"))

    def settle(key: PartKey, channel: str, level: float, suppressed: bool) -> None:
        record = {"block": key[0], "address": key[1], "onSide": key[2], "channel": channel, "level": level, "suppressed": suppressed}
        measures.setdefault((*key, channel), record)

    for key, part in body.items():
        for channel, level in part["measures"].items():
            if closed(channel):
                settle(key, channel, level, False)
        directions = [d for d in part["evidence"] if closed(d)]
        if directions and key not in ways:
            most = max(part["evidence"].values())
            equal = [d for d in sorted(part["evidence"]) if part["evidence"][d] == most]
            way = equal[0] if len(equal) == 1 else equal[int(drawn(origin, "goes", *key) * len(equal))]
            ways[key] = {"block": key[0], "address": key[1], "onSide": key[2], "direction": way}
            for channel, level in part["measures"].items():
                if channel not in book[way]["favors"]:
                    settle(key, channel, level, True)
    joining = {c["@name"]: c["joinsAt"] for c in book.all("GrowthChannelDefinition") if c["primitive"] == "Joining"}
    able = [
        key
        for key in body
        for channel, at in joining.items()
        if key in ways and measures.get((*key, channel), {"level": -1.0})["level"] >= at
    ]
    for one in able:
        for other in able:
            if one < other and ways[one]["direction"] == ways[other]["direction"] and are_neighbors(body, one, other):
                if all(measures[(*key, c)]["level"] > 0.0 for key in (one, other) for c in joining if (*key, c) in measures):
                    names = ("block", "address", "onSide", "joinedBlock", "joinedAddress", "joinedSide")
                    joins.setdefault((*one, *other), dict(zip(names, (*one, *other))))
    return {"committedMeasures": measures, "committedDirections": ways, "committedJoins": joins}


def are_neighbors(body: dict[PartKey, Any], one: PartKey, other: PartKey) -> bool:
    if {one[2], other[2]} == {"Original", "Mirrored"}:
        return False
    first, second = above(one, body), above(other, body)
    if first == other or second == one or (first is not None and first == second):
        return True
    region = body[one].get("onRegion")
    return bool(region) and region == body[other].get("onRegion")


# ---- Hatching and growing old ----


def hatching(h: Handle, rules: Rules, start: int, end: int) -> None:
    look, me = Look(rules, h, end), h.me
    species = rules.book[h.t["CreatureKind"][me]]
    if not look.passes(rules.tests(species["hatchesWhen"]), me):
        return
    day = date_of(local_day(h.singleton("Origin"), h.singleton("Clock")["localOffset"], end)).isoformat()
    h.write("Hatching", me, {"hatchedSecond": end, "localDay": day})
    levels, begins = h.t["StateLevels"][me], starting_states(rules.book, species, "Hatched")
    h.write("StateLevels", me, {name: levels.get(name, level) for name, level in begins.items()})


def full_age(rules: Rules, look: Look, me: int, e: Entry) -> float:
    """The age in days at which a life ends that nothing else ends (section 13, How long)."""
    days = e["fullLifeDays"]
    for more in e["longerBy"]:
        days += more["moreDays"] * look.product(rules.factors(more["scaledBy"]), me)
    return days


def aging(h: Handle, rules: Rules, start: int, end: int) -> None:
    me = h.me
    last = h.t["LastDays"][me]
    e = rules.old_age.get(h.t["CreatureKind"][me])
    if e is None or last["nearSecond"] is not None:
        return
    age = end - h.t["Hatching"][me]["hatchedSecond"]
    if age < (e["fullLifeDays"] - e["nearDays"]) * DAY:
        return  # nothing ever makes a life shorter, so until then there is nothing to work out
    if age >= (full_age(rules, Look(rules, h, end), me, e) - e["nearDays"]) * DAY:
        h.write("LastDays", me, {**last, "nearSecond": end})


__all__ = ["LN2", "WORLD", "Roles", "aging", "committing", "development", "hatching", "starting"]
