"""Breaks the stories one at a time, and then tells them differently in ways that must stay allowed."""

from __future__ import annotations

from collections.abc import Callable
from pathlib import Path

import pytest
from conftest import Case, Copy
from morrow_ontology.cli import ROOT
from morrow_ontology.model import load
from morrow_ontology.stories import read_all

EVIDENCE = {"how": "Lived", "asPartner": False, "goodFading": 3, "goodLasting": 0, "badFading": 0, "badLasting": 0, "lastSecond": 3600}
FRIGHTENED = 3024120  # when Pip has just been given nasty medicine, in the story of the blanket


def telling(file: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def knows(cue: str, dimension: str = "Comforting") -> Callable[[dict[str, dict]], object]:
    """Pip starts out with a good impression of something."""

    def learn(told: dict[str, dict]) -> None:
        impression = {"cue": f"life:{cue}", "dimension": f"life:Dimension_{dimension}", **EVIDENCE}
        told["Pip"].update(impressions={**impression, "lastSecond": max(impression["lastSecond"], told["Pip"]["beganSecond"])})

    return learn


def meal_not_forgotten(told: dict[str, dict]) -> None:
    """Pip starts out still waiting for how an apple turns out."""
    told["Pip"]["traces"] = {
        "dimension": "life:Dimension_Safe",
        "source": "life:RottenApple",
        "signal": "life:Signal_Nourishment",
        "cues": ["life:ThingKind_Apple"],
        "dose": 60,
        "firstSecond": 172000,
        "lastSecond": 172100,
        "badOutcome": True,
    }


PARTS = {side: {"block": "life:Block_Back", "address": "bud", "onSide": side} for side in ("Original", "Mirrored")}


def grown_body() -> dict:
    """A pair of sheets on the back, as a save holds them."""
    place = {"onRegion": "life:Region_Back", "along": 0.6, "around": 0.05, "leaning": 0.5, "turned": 0.1}
    measures = [{"channel": "life:Channel_Length", "level": 0.8}, {"channel": "life:Channel_Hue", "level": 0.3}]
    return {
        "scaffolds": [{"block": "life:Block_Back", "grownFrom": "First"}],
        "bodyParts": [{**part, **place, "measures": measures} for part in PARTS.values()],
        "committedDirections": [{**part, "direction": "life:Direction_Spread"} for part in PARTS.values()],
        "committedMeasures": [{**part, "channel": "life:Channel_Hue", "level": 0.3, "suppressed": False} for part in PARTS.values()],
    }


def must(*claims: dict) -> Callable[[dict[str, dict]], object]:
    return lambda told: told["Story"].update(must=list(claims))


def stress(whose: str, second: int, **other: object) -> dict:
    return {"levelOf": "life:State_Stress", "whose": f"life:{whose}", "atSecond": second, **other}


def webbing(whose: str) -> dict:
    return {"levelOf": "life:Gene_Webbing", "whose": f"life:{whose}", "atSecond": 3024000}


def expected(cue: str, dimension: str = "Comforting", second: int = FRIGHTENED) -> dict:
    return {"expectationIn": f"life:Dimension_{dimension}", "mindOf": "life:Pip", "expectedOf": f"life:{cue}", "atSecond": second}


def drawn(action: str, second: int = FRIGHTENED, **involving: str) -> dict:
    people = {"involving": {role: f"life:{name}" for role, name in involving.items()}} if involving else {}
    return {"inclinationTo": f"life:Action_{action}", "mindOf": "life:Pip", "atSecond": second, **people}


def happens(event: str, after: int = 0, **fields: object) -> dict:
    return {"takesPlace": f"life:{event}", "fromSecond": FRIGHTENED + after, "bySecond": FRIGHTENED + 3600, **fields}


def wrapped_in(told: dict[str, dict], **participants: str) -> None:
    told["Story"]["repeats"][1]["input"]["payload"]["participants"] = participants


FORM = {
    "a story that isn't JSON": Case(
        lambda c: (c.root / "ontology/samples/stories/blanket.jsonld").write_text("{", encoding="utf-8"),
        "blanket.jsonld: this isn't valid JSON",
    ),
    "a story with a context of its own": Case(
        lambda c: c.edit("samples/stories/blanket.jsonld", '"../../context.jsonld"', "{}"), "blanket.jsonld: must hold only"
    ),
    "a file with no story": Case(telling("blanket", lambda told: told.pop("Story")), "blanket.jsonld: must hold exactly one Story"),
    "the same story twice": Case(
        telling("touch", lambda told: told["Story"].update({"@id": "life:Story_Watching"})), "watching.jsonld: Story_Watching is told twice"
    ),
    "a definition in a story": Case(
        telling("blanket", lambda told: told.update(Quilt={"@id": "life:ThingKind_Quilt", "@type": "ThingKindDefinition"})),
        'has @type "ThingKindDefinition", but a story holds only itself and entities, and never a definition (rule: Ontology 6)',
    ),
    "a pet named like a definition": Case(
        telling("blanket", lambda told: told["Owner"].update({"@id": "life:Gene_EarGrowth"})),
        "Gene_EarGrowth is already the name of something",
    ),
    "a place that was born": Case(
        telling("blanket", lambda told: told["Den"].update(beganSecond=0)), "blanket.jsonld: Den.beganSecond is nothing a Place has"
    ),
    "a level that isn't one": Case(
        telling("touch", lambda told: told["Pip"].update(stateLevels={"life:State_Stress": 4})),
        "touch.jsonld: Pip.stateLevels.life:State_Stress is 4",
    ),
    "someone who isn't there at all": Case(
        telling("blanket", lambda told: told["Pip"].update(whereabouts={"inPlace": "life:Attic"})),
        "blanket.jsonld: Story_Blanket.Pip.whereabouts.inPlace",
    ),
    "a result that says how much": Case(
        telling("touch", lambda told: told["Story"]["must"][0].update(byHowMuch=0.2)),
        "Story_Touch.must[0].byHowMuch is not a field of Comparison",
    ),
    "a story that shows nothing": Case(
        telling("touch", lambda told: told["Story"].pop("must")), "touch.jsonld: Story_Touch: A story needs at least one result"
    ),
    "results with a field for an amount": Case(
        lambda c: c.append(
            "schema/core/core.ttl",
            "life:byHowMuch a owl:DatatypeProperty ; rdfs:domain life:Comparison ; rdfs:range xsd:double ;\n"
            '    life:unit life:Level ; life:moreMeans "a larger difference" ; rdfs:comment "Added by a test." .',
        ),
        "byHowMuch: A story's result compares, orders, or says that something happens or never does.",
        "ResultsNeverMeasureRule",
    ),
    "an amount shared with something else": Case(
        lambda c: c.edit(
            "schema",
            "    rdfs:domain life:PushEffect ;\n    rdfs:range xsd:double ;",
            "    rdfs:domain [ a owl:Class ; owl:unionOf ( life:PushEffect life:LevelObservation ) ] ;\n    rdfs:range xsd:double ;",
        ),
        "amount: A story's result compares, orders, or says that something happens or never does.",
        "ResultsNeverMeasureRule",
    ),
    "a story with a lucky seed": Case(
        telling("grandchild", lambda told: told["FernsWorld"].update(seed=7, createdAt=0, rulesVersion=1)),
        "A story holds whatever the seed, so it can't choose one. Say inSomeWorld of what is left to chance. (rule: Checks 2)",
        "StoryHasNoSeedRule",
    ),
}

START = {
    "a pet that is nowhere": Case(
        telling("blanket", lambda told: told["Pip"].pop("whereabouts")), "blanket.jsonld: Pip needs whereabouts: a Creature can't be there"
    ),
    "a thing of no kind": Case(telling("blanket", lambda told: told["FirstBlanket"].pop("thingKind")), "FirstBlanket needs thingKind"),
    "a pet that was never born": Case(telling("blanket", lambda told: told["Pip"].pop("beganSecond")), "Pip needs beganSecond"),
    "no world": Case(telling("touch", lambda told: told.pop("ThisWorld")), "must start with exactly one World"),
    "a blanket that rots": Case(
        telling("blanket", lambda told: told["FirstBlanket"].update(stateLevels={"life:State_Rot": 1})),
        "FirstBlanket.stateLevels gives it State_Rot, which no ThingKind_Blanket has",
    ),
    "a pet born tomorrow": Case(
        telling("blanket", lambda told: told["Pip"].update(beganSecond=90000)), "Pip.beganSecond is after the story begins"
    ),
    "a feeling left over from a step nobody lived": Case(
        telling(
            "blanket",
            lambda told: told["Pip"].update(
                pushEffects={"state": "life:State_Stress", "influence": "life:Influence_CoverOnStress", "amount": -0.1}
            ),
        ),
        "Pip.pushEffects is made anew in every step, so a story can't start with it",
    ),
    "two impressions of one person": Case(
        telling("touch", lambda told: told["Pip"].update(impressions=[told["Pip"]["impressions"]] * 2)),
        "Pip.impressions has two records with the same cue and dimension and how and asPartner and sign and signer",
    ),
}

ASKED = {
    "a caretaker who hides": Case(
        telling(
            "touch",
            lambda told: told["Story"]["inputs"][0].update(
                payload={"action": "life:Action_Hop", "participants": {"doer": "life:Owner"}},
            ),
        ),
        "has a Caretaker do Action_Hop, but only a Creature can",
    ),
    "wrapping it in nothing": Case(
        telling("blanket", lambda told: wrapped_in(told, doer="life:Owner", other="life:Pip")),
        "Story_Blanket.repeats[1].input.payload needs a Thing, but Action_WrapUp involves Doer, Other, Thing",
    ),
    "wrapping it in cheese": Case(
        telling(
            "blanket",
            lambda told: (
                told.update(Cheese={**told["FirstBlanket"], "@id": "life:Cheese", "thingKind": "life:ThingKind_Cheese"}),
                wrapped_in(told, doer="life:Owner", other="life:Pip", thing="life:Cheese"),
            ),
        ),
        "speaks of Action_WrapUp with Doer Owner (Caretaker), Other Pip (Creature), Thing Cheese (ThingKind_Cheese), but that can never be",
    ),
    "something asked before the start": Case(
        telling("touch", lambda told: told["Story"]["inputs"][0].update(second=5)), "is sent at 5, but the story begins at 172800"
    ),
    "something that was already done": Case(
        telling("touch", lambda told: told["Story"]["inputs"][0].update(appliedSecond=172860)), "has an appliedSecond, but nothing has been"
    ),
    "a newcomer with a name that is taken": Case(
        telling("blanket", lambda told: told["Story"]["arrivals"][0].update(newcomer="life:FirstBlanket")),
        "arrivals[0] brings FirstBlanket, but that is already the name of something else",
    ),
    "the same id twice": Case(
        telling("touch", lambda told: told["Story"]["inputs"][1].update(inputId="hold-pip")),
        "inputId is hold-pip a second time, but with something else in it",
    ),
    "two things at the very same time": Case(
        telling("touch", lambda told: told["Story"]["inputs"][2].update(sequence=1)), "has the same second and sequence as another input"
    ),
    "someone brought by nobody": Case(
        telling("blanket", lambda told: told["Story"]["arrivals"][0].update(broughtBy="medicine-again")),
        "says SecondBlanket is brought by medicine-again, which is no input that brings anyone",
    ),
    "a stranger who acts before arriving": Case(
        telling("watching", lambda told: told["Story"]["inputs"][2].update(second=1040000)),
        "speaks of Stranger, who isn't there at 1040000",
    ),
}

CLAIMED = {
    "comparing what the story starts with": Case(
        telling("touch", must({"more": stress("Pip", 172800), "less": stress("Moss", 172800)})),
        "Story_Touch.must[0] only compares what the story starts with, so it shows nothing",
    ),
    "looking at what was before the story": Case(
        telling("touch", must({"more": stress("Pip", 100), "less": stress("Pip", 172870)})), "looks at 100, before the story begins"
    ),
    "asking one pet what another would do": Case(
        telling(
            "watching",
            must({"more": drawn("Hide", 1044120, doer="Moss", thing="Box"), "less": drawn("Hide", 1044120, thing="OtherBox")}),
        ),
        "asks Pip, but has Moss do it",
    ),
    "thunder that somebody makes": Case(
        telling("blanket", must({"inSomeWorld": happens("Happening_Thunder", involving={"doer": "life:Pip"})})),
        "names a Doer, but Happening_Thunder happens by itself",
    ),
    "comparing genes the story gives": Case(
        telling("grandchild", must({"more": webbing("ChildOfFern"), "less": webbing("ChildOfSedge")})),
        "Story_Grandchild.must[0] only compares what the story starts with",
    ),
    "comparing stress with hunger": Case(
        telling("touch", must({"more": stress("Pip", 172860), "less": stress("Pip", 172860, levelOf="life:State_Energy")})),
        "Story_Touch.must[0] compares two different things",
    ),
    "comparing something with itself": Case(
        telling("touch", must({"more": stress("Pip", 172860), "less": stress("Pip", 172860)})), "must[0] compares something with itself"
    ),
    "a level a thing doesn't have": Case(
        telling("blanket", must({"more": stress("Pip", FRIGHTENED), "less": stress("FirstBlanket", FRIGHTENED)})),
        "reads State_Stress, which FirstBlanket doesn't have",
    ),
    "a signal as if it lasted": Case(
        telling(
            "touch",
            must({"more": stress("Pip", 172870, levelOf="life:Signal_Cover"), "less": stress("Moss", 172870, levelOf="life:Signal_Cover")}),
        ),
        "reads Signal_Cover, but a signal is only there while something gives it off",
    ),
    "expecting what nothing teaches": Case(
        telling("blanket", must({"more": expected("Owner", "Safe"), "less": expected("Vet", "Safe")})),
        "can never be so: nothing teaches a creature good Dimension_Safe of Owner",
    ),
    "knowing what hasn't come yet": Case(
        telling("blanket", must({"more": expected("FirstBlanket", second=90000), "less": expected("SecondBlanket", second=90000)})),
        "speaks of SecondBlanket, who isn't there at 90000",
    ),
    "wanting to hide in a blanket": Case(
        telling("blanket", must({"more": drawn("Hide", thing="FirstBlanket"), "less": drawn("Hide", thing="SecondBlanket")})),
        "speaks of Action_Hide with Doer Pip (Creature), Thing FirstBlanket (ThingKind_Blanket), but that can never be done",
    ),
    "wanting to hide in nothing in particular": Case(
        telling("blanket", must({"more": drawn("Hide"), "less": drawn("Hide", FRIGHTENED - 60)})), "needs a Thing, but Action_Hide involves"
    ),
    "wanting what a caretaker does": Case(
        telling("blanket", must({"more": drawn("Cuddle", other="Owner"), "less": drawn("Cuddle", other="Vet")})),
        "has a Creature do Action_Cuddle, but only a Caretaker can",
    ),
    "refusing what nobody refuses": Case(
        telling("blanket", must(happens("Action_GiveMedicine", endingAs="Declined"))),
        "speaks of Action_GiveMedicine being Declined, but nobody ever declines that",
    ),
    "thunder that fails": Case(
        telling("blanket", must({"inSomeWorld": happens("Happening_Thunder", endingAs="Failed")})), "but a happening is always Completed"
    ),
    "something that was so before": Case(
        telling("blanket", must(happens("Action_Hop", after=3600 - FRIGHTENED))), "but only what ends after 3600 is part of the story"
    ),
    "never, in some world": Case(
        telling("blanket", lambda told: told["Story"].update(mustNever={"inSomeWorld": happens("Action_Hop")})),
        "Story_Blanket.mustNever[0] is a PossibleOutcome, which only makes sense as something that must be",
    ),
    "closing the app before it opened": Case(
        telling("time-away", must({"sameWhenClosedAt": 5, "bySecond": 259200})), "closes the app at 5, which is not between"
    ),
}

ASSUMED = {
    "a blanket it already loves": Case(
        telling("blanket", knows("FirstBlanket")),
        "Pip.impressions[0]: Pip starts with an impression of FirstBlanket, but Story_Blanket.must[1].more is meant",
    ),
    "a love of all blankets": Case(telling("blanket", knows("ThingKind_Blanket")), "Pip starts with an impression of ThingKind_Blanket"),
    "a habit it already has": Case(
        telling("blanket", knows("Action_BringForComfort")), "Pip starts with an impression of Action_BringForComfort"
    ),
    "someone it already trusts to bring it to": Case(telling("blanket", knows("Owner")), "Pip starts with an impression of Owner"),
    "a blanket it already finds fun": Case(
        telling("blanket", knows("FirstBlanket", "Fun")), "Pip starts with an impression of FirstBlanket, but Story_Blanket.must[2].more"
    ),
    "a box it already knows": Case(
        telling("watching", knows("Box")), "watching.jsonld: Pip.impressions[0]: Pip starts with an impression of Box"
    ),
    "apples it already suspects": Case(
        telling("apple", knows("ThingKind_Apple", "Safe")), "Pip starts with an impression of ThingKind_Apple"
    ),
    "a meal it already regrets": Case(
        telling("apple", meal_not_forgotten), "Pip.traces[0]: Pip starts with an impression of ThingKind_Apple"
    ),
    "a pet that already means to hide": Case(
        telling(
            "watching",
            lambda told: told["Pip"].update(
                currentIntent={
                    "action": "life:Action_Hide",
                    "participants": {"doer": "life:Pip", "thing": "life:Box"},
                    "settleSecond": 1036801,
                }
            ),
        ),
        "is meant to show Action_Hide, but Pip already has that as its currentIntent when the story begins",
    ),
}

BUD = PARTS["Original"]


def grown(**changes: object) -> Callable[[Copy], object]:
    """Pip has a grown body, with some of it changed."""
    return telling("blanket", lambda told: told["Pip"].update(**{**grown_body(), **changes}))


def friend(told: dict[str, dict], **fields: object) -> None:
    """Pip has met somebody from another world, and thinks well of them."""
    seen = {"nameShown": "Bramble", "species": "life:Species_Morrow", **grown_body()}
    del seen["committedMeasures"], seen["scaffolds"]
    seen["partsSeen"] = seen.pop("bodyParts")
    told["Bramble"] = {"@id": "life:Bramble", "@type": "Outsider", "key": "their-world/1", "lastSeen": seen, "seenSecond": 3000, **fields}
    knows("Bramble", "Fun")(told)


def egg(**fields: object) -> Callable[[Copy], object]:
    """Something else is so of the egg that lies out in the garden, of Moss and somebody from elsewhere."""
    return telling("two-eggs", lambda told: told["CoolEgg"].update(fields))


def warmed(told: dict[str, dict], action: str = "WarmEgg") -> None:
    warming = {"action": f"life:Action_{action}", "participants": {"doer": "life:Owner", "other": "life:CoolEgg"}}
    told["Story"]["inputs"] = [{"inputId": "warm", "second": 2592060, "sequence": 5, "payload": warming}]


def joined_body() -> dict:
    """The same with a branch on each sheet, that has become one surface with it."""
    body, joining = grown_body(), {"channel": "life:Channel_Joining", "level": 0.7}
    along = {"onSprout": "bud", "along": 1, "around": 0, "leaning": 0, "turned": 0}
    both = [part for side in PARTS.values() for part in (side, {**side, "address": "branch"})]
    body["bodyParts"] = [{**part, "measures": [*part["measures"], joining]} for part in body["bodyParts"]]
    body["bodyParts"] += [{**side, "address": "branch", **along, "measures": [joining]} for side in PARTS.values()]
    body["committedDirections"] = [{**part, "direction": "life:Direction_Spread"} for part in both]
    body["committedMeasures"] = [{**part, **joining, "suppressed": False} for part in both]
    body["committedJoins"] = [joins(side["onSide"]) for side in PARTS.values()]
    return body


def joins(side: str, to: str | None = None, address: str = "branch") -> dict:
    return {**PARTS[side], "joinedBlock": "life:Block_Back", "joinedAddress": address, "joinedSide": to or side}


def body(change: Callable[[dict], object], file: str = "blanket", who: str = "Pip") -> Callable[[Copy], object]:
    """Somebody has a body in which parts have joined, with something about it changed."""

    def grow(told: dict[str, dict]) -> None:
        grown = joined_body()
        change(grown)
        told[who].update(grown)

    return telling(file, grow)


def branched(change: Callable[[dict], object]) -> Callable[[Copy], object]:
    """Changes the block with a branch that the child of Fern carries."""
    return telling("grandchild", lambda told: change(told["ChildOfFern"]["firstSet"]["blocks"][0]))


def shown(whose: str, what: str, second: int) -> dict:
    return {"bodyOf": f"life:{whose}", "showing": f"life:{what}", "atSecond": second}


def another_gene(told: dict[str, dict], who: str, gene: str) -> None:
    allele = {"address": "somewhere/new", "gene": f"life:Gene_{gene}", "level": 0.5}
    told[who]["firstSet"]["blocks"][0]["alleles"] = [allele]


BRANCH = "fen/1/2/07+ivy/1/2/19/origin/1/First/Mutation_SproutExtend/bud"


def carrier(told: dict[str, dict], grown_from: str, *addresses: str) -> None:
    """The child of Fern has a body. Its first set has a branch on the bud, and its second doesn't."""
    places = {sprout["address"]: sprout for sprout in told["ChildOfFern"]["firstSet"]["blocks"][0]["sprouts"]}
    where = ("onRegion", "onSprout", "along", "around", "leaning", "turned", "rolled")
    told["ChildOfFern"].update(
        scaffolds=[{"block": "life:Block_Back", "grownFrom": grown_from}],
        bodyParts=[
            {**side, "address": address, **{key: places[address][key] for key in where if key in places[address]}}
            for address in addresses
            for side in PARTS.values()
        ],
    )


def wing_sprouts(told: dict[str, dict], name: str) -> list[dict]:
    return told["GreatGrandchild"][name]["blocks"][0]["sprouts"]


def round_and_round(told: dict[str, dict]) -> None:
    """Finding 12. Two sprouts that carry each other, in both sets, and the two parts that grew from them."""
    place = {"along": 1, "around": 0, "leaning": 0, "turned": 0}
    on = {"a": "b", "b": "a"}
    levels = [{"quality": "life:Channel_Length", "level": 0.5}]
    block = {
        "block": "life:Block_Back",
        "sprouts": [{"address": a, "onSprout": b, **place, "inheritedLevels": levels} for a, b in on.items()],
    }
    told["Pip"].update(
        firstSet={"blocks": [block]},
        secondSet={"blocks": [block]},
        scaffolds=[{"block": "life:Block_Back", "grownFrom": "First"}],
        bodyParts=[{"block": "life:Block_Back", "address": a, "onSide": "Middle", "onSprout": b, **place} for a, b in on.items()],
    )


def joining_by(level: float, *parts: int) -> Callable[[dict], object]:
    """Some of the parts that have joined did so with only this much to join with."""

    def change(grown: dict) -> None:
        for part in parts:
            grown["committedMeasures"][part].update(level=level)
            next(
                one for one in grown["bodyParts"] if all(one[key] == grown["committedMeasures"][part][key] for key in ("address", "onSide"))
            )["measures"][-1].update(level=level)

    return change


def in_the_middle(who: dict) -> dict:
    return {**who["bodyParts"][0], "onSide": "Middle"}


def a_plate_down_the_middle(grown: dict) -> None:
    """One part in the middle of the back, that has joined what is on both sides."""
    joining = {"channel": "life:Channel_Joining", "level": 0.7}
    middle = {"block": "life:Block_Back", "address": "plate", "onSide": "Middle"}
    grown["bodyParts"].append({**grown["bodyParts"][0], **middle, "measures": [joining]})
    grown["committedDirections"].append({**middle, "direction": "life:Direction_Spread"})
    grown["committedMeasures"].append({**middle, **joining, "suppressed": False})
    grown["committedJoins"] += [joins(side, "Middle", "plate") for side in PARTS]


LIVES = {
    "an egg with a cold": Case(
        egg(ailments={"serial": 7, "illness": "life:Illness_Cold", "onsetSecond": 5}),
        "CoolEgg: A pet's egg never falls ill and never dies",
        "OnlyHatchedFallIllRule",
    ),
    "an egg that died": Case(egg(death={"second": 5, "diedOf": 7}), "CoolEgg: A pet's egg never falls ill and never dies"),
    "a pet that died of nothing": Case(
        telling("blanket", lambda told: told["Pip"].update(death={"second": 5})),
        "Pip: A pet dies only of an ailment its player was warned of, or of old age. So its death says in diedOf which ailment it was, or",
        "PetsDieOfAilmentsRule",
    ),
    "an egg of nobody": Case(
        telling("blanket", lambda told: told["Pip"].pop("hatchedSecond")), "Pip is an egg, so it needs a descent with its two parents"
    ),
    "an egg with a mood": Case(egg(stateLevels={"life:State_Stress": 0.5}), "gives it State_Stress, which no Egg has"),
    "hatching before it began": Case(
        telling("blanket", lambda told: told["Pip"].update(beganSecond=50, hatchedSecond=40)), "Pip hatched before it began"
    ),
    "a child of one": Case(
        telling("two-eggs", lambda told: told["WarmEgg"]["descent"].update(secondParent="life:Pip")), "Story_TwoEggs.WarmEgg.descent"
    ),
    "a child of itself": Case(
        telling("two-eggs", lambda told: told["WarmEgg"]["descent"].update(secondParent="life:WarmEgg")), "WarmEgg descends from itself"
    ),
    "a child of nobody known": Case(
        telling("two-eggs", lambda told: told["WarmEgg"].update(hatchedSecond=2592000) or told["WarmEgg"].pop("descent")),
        "WarmEgg lives here, so all of its lineage is known: it needs both descent and geneticOrigin",
    ),
    "a child of a garden": Case(
        egg(descent={"firstParent": "life:Clearing", "secondParent": "life:Bramble"}), "Story_TwoEggs.CoolEgg.descent.firstParent"
    ),
    "somebody from elsewhere without a key": Case(
        telling("blanket", lambda told: friend(told) or told["Bramble"].pop("key")),
        "Bramble needs key: a Outsider can't be there without it",
    ),
    "two strangers with one key": Case(
        telling("two-eggs", lambda told: told["Clover"].update(key="birch/1/5")),
        "Clover has the key of Bramble, but a key belongs to one individual",
    ),
    "a key that says nothing": Case(telling("blanket", lambda told: told["Pip"].update(key="")), "Pip.key says nothing"),
    "holding somebody who lives elsewhere": Case(
        telling("touch", lambda told: friend(told) or told["Story"]["inputs"][0]["payload"]["participants"].update(other="life:Bramble")),
        "inputs[0].payload: Somebody who lives elsewhere takes part only in what a visit agreed on",
    ),
    "putting somebody from elsewhere in the room": Case(
        telling("blanket", lambda told: friend(told, whereabouts={"inPlace": "life:Clearing"})),
        "Bramble.whereabouts is nothing a Outsider has",
    ),
    "a founder who comes late": Case(
        telling(
            "touch",
            lambda told: told["Story"]["inputs"][0].update(
                payload={"founds": "life:Species_Morrow", "location": {"inPlace": "life:Clearing"}}
            ),
        ),
        "founds somebody at 172860, but founders begin only in a world's first second",
    ),
    "a pet that is fond of itself": Case(
        telling("blanket", knows("Pip")), "Pip.impressions has one of Pip, but nobody ever learns anything about themselves"
    ),
    "asking a pet what it expects of itself": Case(
        telling("blanket", must({"more": expected("Pip"), "less": expected("Owner")})),
        "asks what Pip expects of itself, but nobody ever learns",
    ),
    # Genomes and bodies in a save, by the same rules as what founders begin with
    "a genome with one address twice": Case(
        branched(
            lambda block: block["sprouts"][1].update(address="bud", onRegion="life:Region_Back") or block["sprouts"][1].pop("onSprout")
        ),
        "ChildOfFern.firstSet.blocks[0] has two occurrences at bud",
    ),
    "an address that holds another gene in one set": Case(
        # One of the two sets of one parent, and nothing else.
        lambda c: c.edit(
            "samples/directions/hard-limit/stories/last-place.jsonld", '"gene": "life:Gene_Nocturnal"', '"gene": "life:Gene_SweetTooth"'
        ),
        "is Gene_SweetTooth, but in Species_Morrow.foundsWith[2].foundsAlleles[0] the same address holds Gene_Nocturnal",
        direction="hard-limit",
    ),
    "an address no founder has that is two things in one genome": Case(
        telling("wing", lambda told: wing_sprouts(told, "secondSet")[3].update(address=wing_sprouts(told, "firstSet")[1]["address"])),
        "but in GreatGrandchild.firstSet.blocks[0].sprouts[1] the same address holds a sprout on bud",
    ),
    "an address that is two things in two homes": Case(
        telling("twins", lambda told: [another_gene(told, *who) for who in (("ClearingTwin", "Nocturnal"), ("DenTwin", "SweetTooth"))]),
        "blocks[0].alleles[0] the same address holds Gene_Nocturnal. The same address means the same inherited thing",
    ),
    "a branch that lost its stem": Case(
        branched(lambda block: block["sprouts"].pop(0)), "is attached to bud, but there is no such sprout in the same block"
    ),
    "a genome with a block twice": Case(
        telling("grandchild", lambda told: told["ChildOfFern"]["firstSet"]["blocks"].append(told["ChildOfFern"]["secondSet"]["blocks"][0])),
        "ChildOfFern.firstSet has Block_Back twice",
    ),
    "a part on nothing": Case(
        grown(bodyParts=[{**grown_body()["bodyParts"][0], "onRegion": None, "onSprout": "stem"}]), "Pip.bodyParts[0].onRegion is null"
    ),
    "a part on one that isn't there": Case(
        grown(bodyParts=[{k: v for k, v in {**part, "onSprout": "stem"}.items() if k != "onRegion"} for part in grown_body()["bodyParts"]]),
        "Pip.bodyParts[0] is attached to stem, but there is no such part on its side or in the middle",
    ),
    "parts that carry each other": Case(
        body(lambda b: [part.update(onSprout="branch") or part.pop("onRegion") for part in b["bodyParts"][:2]]),
        "Pip.bodyParts[0] is attached to itself, in a circle",
    ),
    "one part twice": Case(
        grown(bodyParts=grown_body()["bodyParts"][:1] * 2), "Pip.bodyParts has two records with the same block and address and onSide"
    ),
    "half of a pair": Case(
        # S9. The limits cut it off, and nobody could tell it from one in the middle any more.
        grown(bodyParts=grown_body()["bodyParts"][:1]),
        "Pip.bodyParts[0] is Original, but the other of the two isn't there: they are there together, or it is the Middle one",
    ),
    "a pair with one in the middle": Case(
        grown(bodyParts=[*grown_body()["bodyParts"], {**grown_body()["bodyParts"][0], "onSide": "Middle"}]),
        "is on a side and in the Middle, but a sprout gives one part or two",
    ),
    "a body that doesn't say what it grows from": Case(
        # B7. Two variants with as many sprouts, and the one was drawn long ago.
        telling("blanket", lambda told: told["Pip"].update({k: v for k, v in grown_body().items() if k != "scaffolds"})),
        "is there, but scaffolds doesn't say which of its two variants of Block_Back it grows from",
    ),
    "a branch of the variant it doesn't grow from": Case(
        telling("grandchild", lambda told: carrier(told, "Second", "bud", BRANCH)),
        f"grows from Block_Back of its Second set, but that has no sprout {BRANCH}",
    ),
    "one in the middle of what is mirrored": Case(
        telling(
            "grandchild",
            lambda told: (carrier(told, "Second", "bud"), told["ChildOfFern"].update(bodyParts=[in_the_middle(told["ChildOfFern"])])),
        ),
        "ChildOfFern.bodyParts[0] is Middle, but its sprout gives one on each side",
    ),
    "a part that sits elsewhere than its sprout": Case(
        telling(
            "grandchild",
            lambda told: (
                carrier(told, "Second", "bud"),
                [p.update(onRegion="life:Region_Crown") for p in told["ChildOfFern"]["bodyParts"]],
            ),
        ),
        "ChildOfFern.bodyParts[0] isn't attached as its sprout says",
    ),
    "a decision about no part": Case(
        grown(committedDirections={**BUD, "address": "stem", "direction": "life:Direction_Spread"}),
        "Pip.committedDirections[0] is about Block_Back stem Original, but it has no such part",
    ),
    "a measure that is settled and still something else": Case(
        body(lambda b: b["committedMeasures"][0].update(level=0.2)),
        "Pip.committedMeasures[0] settles Channel_Joining at 0.2 for good, but its part has 0.7",
    ),
    "a measure that is settled and isn't there": Case(
        body(lambda b: b["committedMeasures"][0].update(channel="life:Channel_Width")), "at 0.7 for good, but its part says nothing of it"
    ),
    "a part that joins itself": Case(
        body(lambda b: b.update(committedJoins=[joins("Original", address="bud")])), "Pip.committedJoins[0] joins a part with itself"
    ),
    "a wing across the back": Case(
        body(lambda b: b.update(committedJoins=[joins("Original", "Mirrored", "bud")])),
        "joins two on opposite sides, but only one in the Middle can be a neighbor of both",
    ),
    "two that join from afar": Case(
        body(lambda b: [part.update(onRegion="life:Region_Crown") or part.pop("onSprout") for part in b["bodyParts"][2:]]),
        "joins two that aren't neighbors: attached to each other, or both to the same",
    ),
    "two that join and went different ways": Case(
        body(lambda b: b["committedDirections"][0].update(direction="life:Direction_Stretch")),
        "joins two that haven't both gone the same way",
    ),
    "all there is of both in one body": Case(
        telling("siblings", lambda told: told["Story"]["must"].append(told["Story"]["mustNever"].pop())),
        "must[1] can never be so: no body has room for that much Reading_GlideSurface and Reading_Insulation, by what Allocation_Skin",
    ),
    "hunger that shows by itself": Case(
        telling("touch", lambda told: told["Story"]["must"].append(shown("Pip", "State_Energy", 172900))),
        "must[2] can never be so: nothing shows State_Energy on Pip",
    ),
    "two that join with nothing to join with": Case(
        # Finding 13. That much is no more than enough by any rules.
        body(joining_by(0, 0)),
        "Pip.committedJoins[0] joins two, but Block_Back bud Original has nothing to join with",
    ),
    "a genome that goes round and round, and its body": Case(
        telling("blanket", round_and_round), "Pip.firstSet.blocks[0].sprouts[0] is attached to itself, in a circle"
    ),
    "a branch that speaks of less than its stem": Case(
        # Finding 14. No mutation takes a channel out of a sprout.
        branched(lambda block: block["sprouts"][1]["inheritedLevels"].pop(0)),
        "ChildOfFern.firstSet.blocks[0].sprouts[1] speaks of other things than bud, from which it was made, but nothing changes that",
    ),
    "a pet that fell ill before it was an egg": Case(
        # Finding 16. Its days are counted from when it began.
        egg(isPet=False, ailments={"serial": 7, "illness": "life:Illness_Cold", "onsetSecond": 5}),
        "CoolEgg.ailments[0].onsetSecond is 5, but CoolEgg only began at 2592000",
    ),
    "a warning that was seen too early": Case(
        telling(
            "touch",
            lambda told: told["Pip"].update(
                ailments={"serial": 7, "illness": "life:Illness_Cold", "onsetSecond": 50, "playerSawSecond": 40}
            ),
        ),
        "Pip.ailments[0] was seen at 40, but it only set in at 50",
    ),
    "two that join before that is settled": Case(
        body(lambda b: b.update(committedMeasures=b["committedMeasures"][1:])),
        "joins two, but how readily each joins isn't settled for both",
    ),
}

BROKEN: dict[str, Case] = {**FORM, **START, **ASKED, **CLAIMED, **ASSUMED, **LIVES}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


def test_there_must_be_stories(life: Copy) -> None:
    for path in (life.root / "ontology/samples/stories").glob("*.jsonld"):
        path.unlink()
    assert life.problems() == ["Stories: there are no stories in ontology/samples/stories"]


# ---- What must stay allowed ----

HONEST = {
    # What a pet already knows, as long as it isn't what the story shows
    "a pet that already loves cheese": telling("blanket", knows("ThingKind_Cheese", "Nourishing")),
    "an older pet that already knows the box": telling(
        "watching",
        lambda told: told["Moss"].update(
            impressions={"cue": "life:Box", "dimension": "life:Dimension_Comforting", **EVIDENCE},
        ),
    ),
    "a pet with a grown body": telling(
        "blanket",
        lambda told: told["Pip"].update(traitLevels={"life:Trait_BodySize": 0.8}, **grown_body()),
    ),
    "a friend from another world": telling("touch", lambda told: friend(told) or told["Pip"].pop("impressions")),
    "a friend whose family is known in part": telling(
        "blanket",
        lambda told: (
            friend(told, geneticOrigin="their-world/1", descent={"firstParent": "life:Old", "secondParent": "life:Older"}),
            told.update(
                {
                    "Old": {"@id": "life:Old", "@type": "Outsider", "key": "their-world/2", "descent": {"foundedIn": "their-world"}},
                    "Older": {"@id": "life:Older", "@type": "Outsider", "key": "third-world/4"},
                }
            ),
        ),
    ),
    "a friend whose family is told in two ways": telling(
        "blanket", lambda told: friend(told, geneticOrigin="their-world/1", descent={"foundedIn": "their-world"}, disputed=True)
    ),
    "a friend of no known kind": telling("blanket", lambda told: friend(told) or told["Bramble"]["lastSeen"].pop("species")),
    "two histories that claim the same pet": telling("blanket", lambda told: friend(told) or told["Pip"].update(key="their-world/1")),
    "an egg that is kept warm": telling("two-eggs", warmed),
    "twins, one in each world": telling(
        "two-eggs",
        lambda told: told.update(
            Twin={
                "@id": "life:Twin",
                "@type": "Outsider",
                "key": "the-other-one",
                "geneticOrigin": told["WarmEgg"]["geneticOrigin"],
                "descent": told["WarmEgg"]["descent"],
            }
        ),
    ),
    "a genome with what this version doesn't know": branched(
        lambda block: block.update(unknowns={"unknownName": "Gene_Whistling", "rulesVersion": 9, "content": '{"level": 1}'})
    ),
    "a carrier that doesn't show its branch": telling("grandchild", lambda told: carrier(told, "Second", "bud")),
    "a carrier that shows it": telling("grandchild", lambda told: carrier(told, "First", "bud", BRANCH)),
    "parts that became one on each side": body(lambda b: None),
    "one surface across the back": body(a_plate_down_the_middle),
    "a mini-game that went well": telling("touch", lambda told: told["Story"]["inputs"][0]["payload"].update(howWell=0.9)),
    # Other lives of the same kind
    "far fewer evenings": telling("blanket", lambda told: told["Story"]["repeats"][1].update(times=2)),
    "comparing two pets": telling("touch", must({"more": stress("Moss", 173460), "less": stress("Pip", 173460)})),
    "comparing before with after": telling("touch", must({"more": stress("Pip", 172800), "less": stress("Pip", 173160)})),
    "remembering a thing that is gone": telling(
        "apple",
        must({"more": expected("LateApple", "Safe", 604800), "less": expected("FreshApple", "Safe", 604800)}),
    ),
    "something with whoever happens to be there": telling("blanket", must({"inSomeWorld": happens("Action_Hop")})),
    "a storm some day": telling("blanket", must({"inSomeWorld": happens("Happening_Thunder")})),
    "never doing what it could": telling(
        "touch",
        lambda told: told["Story"].update(
            mustNever={
                "takesPlace": "life:Action_Cuddle",
                "endingAs": "Failed",
                "fromSecond": 172860,
                "bySecond": 173460,
                "involving": {"other": "life:Pip"},
            }
        ),
    ),
    "a worn-out ball that is gone": telling(
        "time-away",
        lambda told: told.update(
            OldBall={"@id": "life:OldBall", "@type": "Thing", "thingKind": "life:ThingKind_Ball", "goneSecond": 500},
        ),
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


# ---- The stories themselves ----


def test_every_story_the_rules_were_made_for_is_told() -> None:
    told, problems = read_all(load(ROOT))
    assert problems == []
    names = {"Blanket", "Watching", "Apple", "LastApple", "Grandchild", "Touch", "TimeAway"}
    names |= {"Friend", "Stranger", "OneSided", "LostConnection", "RestoredPhone", "Twins", "TwoEggs", "Wing", "Stove", "Door"}
    names |= {"Siblings", "SecondPair", "FirstWinter", "SameFear", "NoEars", "SharedBall", "Faces", "WellFed", "Rain"}
    names |= {"RaisedHand", "OldTricks", "LeftAlone", "Promise", "Race", "RaceWithAFriend", "Birthday", "Midwinter", "LongLife", "EyedEars"}
    names |= {"HighWater", "Lanterns", "Giant", "OneDayFlowers", "Called"}
    assert {f"Story_{name}" for name in names} == {story.name for story in told}


def test_a_story_knows_its_cast_and_when_they_come() -> None:
    told, _ = read_all(load(ROOT))
    story = next(story for story in told if story.name == "Story_Blanket")
    second = story.cast["SecondBlanket"]
    assert (story.begins("SecondBlanket"), second.entity, second.kind, second.since) == (3600, "Thing", "ThingKind_Blanket", 3024000)
    evenings = sorted(second for given, second in story.sent() if given["inputId"] == "evening-in-the-blanket")
    assert evenings[:2] == [72000, 158400] and len(evenings) == 5


def test_no_story_says_what_its_pets_have_learned_of_the_blanket_or_box() -> None:
    """The two stories that are about coming to love something start with nobody knowing anything."""
    for file in ("blanket", "watching"):
        assert "impressions" not in Path(ROOT / f"ontology/samples/stories/{file}.jsonld").read_text(encoding="utf-8")
