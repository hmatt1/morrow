"""Runs the stories of `ontology/samples/stories`: lives each from how it starts, asks of it what it asks, and says whether what must come
of it does. A story holds whatever the seed, so it is lived with many.

A story leaves out what doesn't matter to it, and that is filled in as its schema says: levels as in a new one, a genome drawn as for a
founder, traits and parts grown as that genome alone would have it, and nobody has learned anything.
"""

from __future__ import annotations

import json
from collections.abc import Callable
from pathlib import Path
from typing import Any

from .book import ROOT
from .choosing import Mind
from .feeling import pushes_on
from .growing import founders_genome, grown_body, grown_traits, settled_body, starting
from .numbers import DAY, HOUR, drawn
from .rules import Look, Rules, date_of, local_day, part_passes, seconds_in
from .stepper import Life, rules_of
from .world import NOTHING, WORLD, Handle, World, as_declared

FOLDER = ROOT / "ontology" / "samples" / "stories"
SPRING = 1775001600  # the first of April 2026. A story that says nothing of when it happens doesn't depend on it


class NotBuilt(Exception):
    """A story needs something the simulation hasn't got yet."""


def names_of(folder: Path = FOLDER) -> list[str]:
    return [path.stem for path in sorted(folder.glob("*.jsonld"))]


def handle_for(life: Life, system: str, second: int) -> Handle:
    """What one system could see right now, to ask what it would make of it."""
    entry = life.rules.book[system]
    return Handle(life.world, {**entry, "readsAtStart": []}, NOTHING, second, False)


class Telling:
    """One life of one story."""

    def __init__(self, story: dict[str, Any], rules: Rules, seed: int) -> None:
        self.rules, self.book, self.seed, self.written = rules, rules.book, seed, story
        self.twin = False  # whether it is only lived to be compared with another
        entries = story["@graph"]
        self.story = next(e for e in entries if e["@type"] == "Story")
        if self.story.get("worlds"):
            raise NotBuilt("it is told in several worlds")
        self.told = [e for e in entries if e["@type"] not in ("Story", "World")]
        self.of_world = next(e for e in entries if e["@type"] == "World")
        for e in self.told:
            if e["@type"] not in ("Home", "Place", "Caretaker", "Creature", "Thing", "Outsider"):
                raise NotBuilt(f"it has an {e['@type']}")
            if "bodyParts" in e:
                raise NotBuilt("it tells of a body, and what it leaves out of one isn't filled in yet")
        self.ids = {self.of_world["@id"]: WORLD} | {e["@id"]: i + 1 for i, e in enumerate(self.told)}
        self.occurrences: dict[int, dict[str, Any]] = {}
        self.closes: list[int] = []  # when the app is closed, so that the world is saved and goes on from that
        self.texts: dict[int, str] = {}
        self.life = self.begun()

    # ---- How it starts ----

    def named(self, value: Any) -> Any:
        """What is written in a story, with an id for every entity and a plain name for every definition."""
        if isinstance(value, dict):
            return {self.named(k): self.named(v) for k, v in value.items() if not k.startswith("@")}
        if isinstance(value, list):
            return [self.named(v) for v in value]
        if isinstance(value, str) and value.startswith("life:"):
            return self.ids.get(value, value.removeprefix("life:"))
        return value

    def begun(self) -> Life:
        world, book = World(self.book), self.book
        for e in self.told:
            world.classes[self.ids[e["@id"]]] = e["@type"]
        for eid in range(1, len(self.told) + 1):
            world.empty(eid)
        for e in [self.of_world, *self.told]:
            self.put(world, self.ids[e["@id"]], e)
        t, began = world.t, self.of_world.get("lastBoundary") or 0
        t["Origin"][WORLD] = {
            **t["Origin"][WORLD],
            "seed": self.seed,
            "createdAt": t["Origin"][WORLD]["createdAt"] or SPRING,
            "worldKey": t["Origin"][WORLD]["worldKey"] or "story",
            "secret": t["Origin"][WORLD]["secret"] or "story",
            "rulesVersion": t["Origin"][WORLD]["rulesVersion"] or 1,
        }
        t["Branch"][WORLD] = {"branch": t["Branch"][WORLD]["branch"] or "1", "run": t["Branch"][WORLD]["run"] or self.its_run()}
        # A happening has who takes part in it, also when that is nobody.
        t["HappeningsUnderWay"][WORLD] = {serial: {"participants": {}, **one} for serial, one in t["HappeningsUnderWay"][WORLD].items()}
        serials = [len(self.told), *serials_in(world)]
        t["Clock"][WORLD] = {"lastBoundary": None, "localOffset": t["Clock"][WORLD]["localOffset"] or 0, "nextSerial": max(serials) + 1}
        life = Life(world, self.rules)
        for eid, name in world.classes.items():
            given = t["StateLevels"].get(eid)
            if name in ("Thing", "Place") and not (name == "Thing" and t["Gone"][eid] is not None):
                kind = book[t[f"{name}Kind"][eid]]
                levels = {s["state"]: s["level"] for s in kind["startsWith"]} | given
                t["StateLevels"][eid] = dict(sorted(levels.items()))
            elif name == "Home" and t["Identity"][eid] is None:
                t["Identity"][eid] = f"story/1/{eid}"
            elif name == "Caretaker":
                t["Presence"][eid] = None if t["Whereabouts"][eid] is None else 0  # whoever a story puts somewhere is there all along
            elif name == "Creature":
                self.fill_in(life, eid, began)
        life.step(began)  # the first half of its last boundary is finished as it begins
        life.watchers.append(self.watch)
        return life

    def its_run(self) -> str:
        """The run of the app that its visits are with. Nobody else asks for it."""
        return next((one["payload"]["ourRun"] for one in self.story.get("inputs") or () if "introduces" in one["payload"]), "1")

    def put(self, world: World, eid: int, e: dict[str, Any]) -> None:
        for prop, value in e.items():
            if prop.startswith("@"):
                continue
            able = [name for name, c in self.book.components.items() if prop in c["fields"] and e["@type"] in c["ownedBy"]]
            component = able[0] if len(able) == 1 else None
            if component is None:
                raise NotBuilt(f"nobody knows what {prop} of {e['@type']} is")
            f = self.book.components[component]["fields"][prop]
            # One of something can be written without the list around it.
            value = [value] if f["many"] and not f["keyedBy"] and not isinstance(value, list) else value
            held = world._loaded(f, as_declared(self.book, f, self.named(value)))
            if len(self.book.components[component]["fields"]) == 1:
                world.t[component][eid] = held
            else:
                world.t[component][eid] = {**world.t[component][eid], prop: held}

    def fill_in(self, life: Life, who: int, began: int) -> None:
        """Whatever a story leaves out of a creature."""
        t, book, rules = life.world.t, self.book, self.rules
        given = {name: t[name][who] for name in ("StateLevels", "TraitLevels")}
        if t["Identity"][who] is None:
            t["Identity"][who] = f"story/1/{who}"
        lineage = t["Lineage"][who]
        if lineage["descent"] is None:
            t["Lineage"][who] = {
                **lineage,
                "descent": {"foundedIn": "story"},
                "geneticOrigin": lineage["geneticOrigin"] or t["Identity"][who],
            }
        t["Pethood"][who] = t["Pethood"][who] is not False
        t["Beginning"][who] = t["Beginning"][who] or 0
        hatched, species = t["Hatching"][who]["hatchedSecond"], book[t["CreatureKind"][who]]
        t["Genome"][who] = filled(t["Genome"][who], founders_genome(species, lambda *about: drawn(self.seed, "untold", who, *about)))
        t["StateLevels"][who], t["TraitLevels"][who] = {}, {}
        system = next(s for s in book.systems if s["@name"] == "System_Starting")
        h = Handle(life.world, system, NOTHING, began, False)
        h.me = who
        starting(h, rules, began)
        h.finish()
        offset = t["Clock"][WORLD]["localOffset"] or 0
        day = None if hatched is None else date_of(local_day(t["Origin"][WORLD], offset, hatched)).isoformat()
        t["Hatching"][who] = {"hatchedSecond": hatched, "localDay": t["Hatching"][who].get("localDay") if hatched is None else day}
        for key, two in t["Relations"][who].items():
            lived = date_of(local_day(t["Origin"][WORLD], offset, two["metSecond"])).isoformat()
            t["Relations"][who][key] = {"localDay": lived, "apartSecond": two["togetherSecond"], **two}
        if hatched is not None:
            self.grow_by_genes_alone(life, who, hatched, began)
        t["StateLevels"][who] = {k: given["StateLevels"].get(k, v) for k, v in t["StateLevels"][who].items()}
        t["TraitLevels"][who] = {k: given["TraitLevels"].get(k, v) for k, v in t["TraitLevels"][who].items()}

    def grow_by_genes_alone(self, life: Life, who: int, hatched: int, until: int) -> None:
        """Lets traits and parts develop hour by hour with no other push than what genes give."""
        t, rules, book = life.world.t, self.rules, self.book
        ages = [a for since in rules.ages.values() for a in since]
        moments = sorted({until, *range(hatched, until, HOUR), *(hatched + a for a in ages if hatched < hatched + a < until)})
        committed_by: set[str] = set()
        for start, end in zip(moments, moments[1:]):
            look = Look(rules, handle_for(life, "System_Development", start), start)
            only_genes = {}
            for plan in (rules.on_traits, rules.on_parts):
                found = pushes_on(look, who, plan, "Hatched")
                only_genes |= {k: [p for p in pushes if p[0].sort == "Gene"] for k, pushes in found.items()}
            t["TraitLevels"][who] = grown_traits(rules, look, who, only_genes, end - start)
            t["Body"][who] = grown_body(rules, look, who, only_genes, end - start)
            closed = {
                w["@name"]
                for w in book.all("WindowDefinition")
                if w["afterClosing"] == "Irreversible" and end - hatched >= seconds_in(w["closesAtDay"])
            }
            if closed != committed_by:
                committed_by = closed
                levels = t["TraitLevels"][who]
                now = {name: level for name, level in levels.items() if book[name]["developsDuring"] in closed}
                t["CommittedTraits"][who] = dict(sorted({**now, **t["CommittedTraits"][who]}.items()))
                is_closed = lambda q, closed=closed: book[q]["developsDuring"] in closed  # noqa: E731
                t["CommittedBody"][who] = settled_body(
                    rules, t["Body"][who], t["CommittedBody"][who], is_closed, t["Lineage"][who]["geneticOrigin"]
                )

    # ---- Living it ----

    def watch(self, life: Life) -> None:
        for serial, one in reversed(life.world.t["Occurrences"][WORLD].items()):
            if one["second"] < life.now - 120:
                break
            self.occurrences[serial] = one

    def inputs(self) -> list[dict[str, Any]]:
        found = list(self.story.get("inputs") or ())
        for again in self.story.get("repeats") or ():
            one = again["input"]
            for time in range(again["times"]):
                found.append({**one, "inputId": f"{one['inputId']}#{time}", "second": one["second"] + time * again["everySeconds"]})
        return sorted(found, key=lambda one: (one["second"], one["sequence"], one["inputId"]))

    def claims(self) -> list[tuple[str, dict[str, Any]]]:
        return [("must", c) for c in self.story.get("must") or ()] + [("never", c) for c in self.story.get("mustNever") or ()]

    def moments(self, claim: Any) -> set[int]:
        """Every second at which a claim looks at something."""
        if isinstance(claim, list):
            return {m for one in claim for m in self.moments(one)}
        if not isinstance(claim, dict):
            return set()
        here = {claim[name] for name in ("atSecond", "bySecond") if name in claim}
        return here | {m for value in claim.values() for m in self.moments(value)}

    def live(self, without: Callable[[dict[str, Any]], bool] = lambda one: False) -> dict[str, bool]:
        """Lives it and says of each claim whether it came true. `without` leaves out some of what is asked."""
        arrivals = {one["broughtBy"]: one["newcomer"] for one in self.story.get("arrivals") or ()}
        if self.story.get("onsets"):
            raise NotBuilt("it speaks of when somebody falls ill")
        claims = self.claims()
        todo = [(one["second"], 0, one) for one in self.inputs() if not without(one)]
        todo += [(moment, 1, None) for moment in sorted(self.moments([c for _, c in claims]))]
        seen: dict[tuple[str, int], Any] = {}
        for second, asks in sorted({(second, later) for second, later, _ in todo}):
            together = [one for at, later, one in todo if (at, later) == (second, asks)]
            if asks:
                self.ahead(second + 1)
                self.look_at(claims, second, seen)
                continue
            # All that is asked in one second is asked at once.
            self.ahead(second)
            together.sort(key=lambda one: (one["sequence"], one["inputId"]))
            expected = self.name_newcomers(together, arrivals)
            finds = [
                arrivals[one["inputId"]] for one in together if one["inputId"] in arrivals and {"founds", "claimsChild"} & {*one["payload"]}
            ]
            there = set(self.life.world.ids("Creature"))
            for one in together:
                self.life.ask(self.named(one["payload"]), second, one["sequence"], one["inputId"])
            if expected:
                self.ahead(second + 1)
                wrong = [eid for eid, sort in expected.items() if self.life.world.classes.get(eid) != sort]
                if wrong:
                    raise AssertionError(f"{self.story['@id']}: whoever came at second {second} got other ids than expected")
            for name in finds:  # where an egg lies is drawn, or others came before it: nobody can know its id before it is there
                self.ahead(second + 1)
                self.ids[name] = next(iter(set(self.life.world.ids("Creature")) - there), -1)
            for one in together:
                if "introduces" in one["payload"] and one["inputId"] in arrivals:
                    self.ahead(second + 1)
                    self.ids[arrivals[one["inputId"]]] = self.guest_of(one["payload"]["visitKey"])
        if self.twin:
            return {}
        return {
            f"{sort} {number + 1}: {self.says(claim)}": self.holds(claim, seen) != (sort == "never")
            for number, (sort, claim) in enumerate(claims)
        }

    def name_newcomers(self, together: list[dict[str, Any]], arrivals: dict[str, str]) -> dict[int, str]:
        """Gives whoever comes in this second the id it will get, since what is asked in the same second can already speak of it. Section 6,
        What is made first, says which."""
        serial, expected = self.life.world.t["Clock"][WORLD]["nextSerial"], {}
        for one in together:
            sort = "Thing" if "addsThing" in one["payload"] else "Caretaker" if "arrivesIn" in one["payload"] else None
            if sort and one["inputId"] in arrivals:
                self.ids[arrivals[one["inputId"]]] = serial
                expected[serial] = sort
            action = self.named(one["payload"]).get("action")
            serial += bool(sort) or bool(action and self.book[action]["emergency"])
        return expected

    def guest_of(self, visit: str) -> int | None:
        return (self.life.world.t["Visits"][WORLD]["visits"].get(visit) or NOTHING).get("guest")

    def ahead(self, until: int) -> None:
        """Goes on however long nobody has asked for anything: a story's silence isn't a clock that is wrong."""
        gap = int(self.rules.world["longestTrustedAbsence"] * HOUR)
        while self.closes and self.closes[0] < until:
            self.life.advance(self.closes.pop(0))
            self.life = Life.go_on(json.loads(self.life.world.text()), self.rules)
            self.life.watchers.append(self.watch)
        while (self.life.now or 0) + gap < until:
            self.life.advance(self.life.now + gap)
        self.life.advance(until)

    # ---- What came of it ----

    def look_at(self, claims: list[Any], second: int, seen: dict[tuple[str, int], Any]) -> None:
        if any(claim.get("sameWhenClosedAt") and claim["bySecond"] == second for _, claim in claims):
            self.texts[second] = self.life.world.text()

        def every(part: Any) -> None:
            if isinstance(part, list):
                for one in part:
                    every(one)
            elif isinstance(part, dict):
                if part.get("atSecond") == second:
                    seen[json.dumps(part, sort_keys=True), second] = self.observe(part)
                for value in part.values():
                    every(value)

        every([claim for _, claim in claims])

    def observe(self, written: dict[str, Any]) -> Any:
        part, t, second = self.named(written), self.life.world.t, written["atSecond"]
        if "levelOf" in part:
            return Look(self.rules, handle_for(self.life, "System_Resolving", second), second).quantity(part["whose"], part["levelOf"])
        if "expectationIn" in part:
            look, d = (
                Look(self.rules, handle_for(self.life, "System_Deciding", second), second),
                self.rules.dimensions[part["expectationIn"]],
            )
            return look.expects(part["mindOf"], d, part["expectedOf"], part.get("firsthand", False))
        if "inclinationTo" in part:
            return self.drawn_to(part, second)
        if "measureOf" in part:
            sides = [part["onSide"]] if part.get("onSide") else ["Original", "Middle"]
            parts = (t["Body"][part["bodyOf"]].get((part["block"], part["address"], side)) for side in sides)
            return next((one["measures"].get(part["measureOf"]) for one in parts if one), None)
        if "livesIn" in part:
            return t["PartOfHome"][self.life.world.place_of(part["individual"])] == part["livesIn"]
        if "inCircumstance" in part:
            look = Look(self.rules, handle_for(self.life, "System_Resolving", second), second)
            return look.passes(self.rules.tests(self.book[part["inCircumstance"]]["onlyWhen"]), part["individual"])
        if "showing" in part:
            return self.shows(part["bodyOf"], part["showing"])
        if "partIs" in part:
            return self.part_is(part)
        raise NotBuilt(f"it looks at {', '.join(k for k in part if k != 'atSecond')}")

    def shows(self, who: int, what: str) -> bool:
        """Whether something can be seen on a creature: it is so, and some expression of it moves something this very body has."""
        t, book = self.life.world.t, self.book
        if book[what]["@class"] == "WarningSignDefinition":
            ailing = [one for one in t["Ailments"][who].values() if one.get("endedSecond") is None]
            there = any(what in book[one["illness"]]["warningSign"] for one in ailing)
        else:
            there = (t["StateLevels"][who].get(what) or 0.0) > 0.0
        body, committed = t["Body"][who], t["CommittedBody"][who]
        expressions = [e for e in book.all("ExpressionDefinition") if e["shows"] == what]
        on_it = [not e["where"] or any(part_passes(e["where"], key, body, committed) for key in body) for e in expressions]
        return there and any(on_it)

    def part_is(self, claim: dict[str, Any]) -> bool:
        t, sides = self.life.world.t, [claim["onSide"]] if claim.get("onSide") else ["Middle", "Original", "Mirrored"]
        keys = [(claim["block"], claim["address"], side) for side in sides]
        committed = t["CommittedBody"][claim["bodyOf"]]
        if claim["partIs"] == "Exists":
            return any(key in t["Body"][claim["bodyOf"]] for key in keys)
        if claim["partIs"] == "Joined":
            return any(key in (join[:3], join[3:]) for join in committed["committedJoins"] for key in keys)
        return any(key[:3] in keys for name in ("committedMeasures", "committedDirections") for key in committed[name])

    def drawn_to(self, part: dict[str, Any], second: int) -> float:
        who = part["mindOf"]
        wanted = {"doer": who, **part.get("involving", {})}
        sign, exposures = (part["sign"], part["signer"]) if part.get("sign") else None, self.life.world.t["Exposures"]
        kept = exposures[who]
        if sign:  # as if that had just been given, with all it gives whoever it is for
            about = {"emitter": sign[0], "participants": {"doer": sign[1], "other": who}, "dimensionsUsed": [], "source": 0}
            gives = [e for e in self.book[sign[0]]["emits"] if e["to"] == "Other" and e["afterSeconds"] is None]
            exposures[who] = [*kept, *({"signal": e["signal"], "level": e["level"], **about} for e in gives)]
        try:
            mind = Mind(handle_for(self.life, "System_Deciding", second), self.rules, second, who)
            for e, roles, _ in mind.candidates(
                in_use_too=True, if_asked=sign
            ):  # what it would do if it chose, also when a thing is in use right then
                if e["@name"] == part["inclinationTo"] and all(roles.get(k) == v for k, v in wanted.items()):
                    return mind.inclination(e, roles, sign)
            return float("-inf")  # what it can't do draws it least of all
        finally:
            exposures[who] = kept

    def holds(self, claim: dict[str, Any], seen: dict[tuple[str, int], Any]) -> bool:
        if "sameWhenClosedAt" in claim:
            again = Telling(self.written, self.rules, self.seed)
            again.closes, again.twin = sorted(claim["sameWhenClosedAt"]), True
            again.live()
            return again.texts[claim["bySecond"]] == self.texts[claim["bySecond"]]
        if "more" in claim:
            more, less = (seen[json.dumps(claim[k], sort_keys=True), claim[k]["atSecond"]] for k in ("more", "less"))
            return more is not None and less is not None and more > less
        if "inSomeWorld" in claim:
            parts = claim["inSomeWorld"]
            return all(self.holds(one, seen) for one in (parts if isinstance(parts, list) else [parts]))
        if "exactlyOneOf" in claim:
            return sum(self.holds(one, seen) for one in claim["exactlyOneOf"]) == 1
        if "takesPlace" in claim:
            return self.took_place(self.named(claim))
        if "recognized" in claim:
            meets = next(one["payload"] for one in self.inputs() if one["inputId"] == claim["broughtBy"])
            return self.named(claim["recognized"]) == self.guest_of(meets["visitKey"]) is not None
        if "dies" in claim:
            died = self.life.world.t["Death"][self.named(claim["dies"])]
            return died is not None and died["second"] <= claim["bySecond"]
        if "atSecond" in claim:
            return bool(seen[json.dumps(claim, sort_keys=True), claim["atSecond"]])
        raise NotBuilt(f"it claims {', '.join(claim)}")

    def took_place(self, claim: dict[str, Any]) -> bool:
        for one in self.occurrences.values():
            if one["event"] != claim["takesPlace"] or not claim["fromSecond"] <= one["second"] <= claim["bySecond"]:
                continue
            if claim.get("endingAs") and one["outcome"] != claim["endingAs"]:
                continue
            if any(one["participants"].get(role) != who for role, who in (claim.get("involving") or {}).items()):
                continue
            if claim.get("wonBy") and not any(s["contestant"] == claim["wonBy"] and s["rank"] == 1 for s in one.get("standings") or ()):
                continue
            return True
        return False

    def says(self, claim: dict[str, Any]) -> str:
        """A claim in a few words, to tell it from the others."""
        if "more" in claim:
            return f"{self.says(claim['more'])} > {self.says(claim['less'])}"
        if "inSomeWorld" in claim:
            parts = claim["inSomeWorld"]
            return "in some life " + " and ".join(self.says(one) for one in (parts if isinstance(parts, list) else [parts]))
        if "exactlyOneOf" in claim:
            return "one of " + ", ".join(self.says(one) for one in claim["exactlyOneOf"])
        if "sameWhenClosedAt" in claim:
            return "the same life, however the app was closed"
        said = []
        for key, value in claim.items():
            if isinstance(value, dict):
                said.append("/".join(str(v).removeprefix("life:") for v in value.values()))
            elif isinstance(value, str):
                said.append(value.removeprefix("life:"))
            elif key in ("atSecond", "bySecond"):
                said.append(f"@{value / DAY:.2f}d")
        return " ".join(said)


def filled(told: dict[str, Any], untold: dict[str, Any]) -> dict[str, Any]:
    """A genome of a story, with what it says nothing of as in a founder: a block, a gene, or one measure of a sprout."""
    genome = {}
    for which, drawn_set in untold.items():
        said = {block["block"]: block for block in (told.get(which) or NOTHING).get("blocks") or ()}
        blocks = []
        for block in drawn_set["blocks"]:
            own = said.pop(block["block"], None)
            if own is None:
                blocks.append(block)
                continue
            alleles = {a["address"]: a for a in block["alleles"]} | {a["address"]: a for a in own.get("alleles") or ()}
            usual = {s["address"]: s["inheritedLevels"] for s in block["sprouts"]}
            starts = {s["address"]: s.get("startsAt") or {} for s in block["sprouts"]}
            sprouts = [
                {
                    "mirrored": False,
                    **s,
                    "inheritedLevels": dict(sorted({**usual.get(s["address"], {}), **s["inheritedLevels"]}.items())),
                    "startsAt": {**starts.get(s["address"], {}), **(s.get("startsAt") or {})},
                }
                for s in own.get("sprouts") or block["sprouts"]
            ]
            blocks.append({**own, "alleles": [alleles[k] for k in sorted(alleles)], "sprouts": sorted(sprouts, key=lambda s: s["address"])})
        genome[which] = {"blocks": sorted([*blocks, *said.values()], key=lambda b: b["block"])}
    return genome


def serials_in(world: World) -> list[int]:
    """Every serial a story gives to something, so that the world's own come after them."""
    found = []

    def look(value: Any) -> None:
        if isinstance(value, dict):
            if isinstance(value.get("serial"), int):
                found.append(value["serial"])
            for one in value.values():
                look(one)
        elif isinstance(value, list):
            for one in value:
                look(one)

    for table in world.t.values():
        for value in table.values():
            look(value)
    return found


def tell(
    name: str, seed: int, without: Callable[[dict[str, Any]], bool] = lambda one: False, rules: Rules | None = None
) -> dict[str, bool]:
    """Lives one story once and says what came of each claim."""
    story = json.loads((FOLDER / f"{name}.jsonld").read_text(encoding="utf-8"))
    return Telling(story, rules or rules_of(), seed).live(without)
