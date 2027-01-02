"""Minds, homes, friends and eggs: what the build refuses about them, what it must accept, and what changes when a rule is lifted."""

from __future__ import annotations

import json
from collections.abc import Callable
from dataclasses import replace

import pytest
from conftest import WITH_GROUPS, Case, Copy, real
from living import Room
from morrow_ontology.agreeing import home_of
from morrow_ontology.causality import fewest_generations, reach
from morrow_ontology.cli import ROOT
from morrow_ontology.kinship import APART, RELATED, UNKNOWN, Known, forebears, generation, relation
from morrow_ontology.model import LIFE, MANIFEST, Entry, OntologyError, directions, load
from morrow_ontology.stories import Story, known_in, read_all
from morrow_ontology.structure import lifted_rules

DIRECTIONS = [name for name in directions(ROOT) if name not in WITH_GROUPS]
DAY = 86400
BEGINS = 30 * DAY  # when most stories of friends begin
OURS, THEIRS = "alder/1/2/c0", "birch/1/2/77"  # what Pip's home and Bramble's offer


def told_as(file: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def household(**changed: object) -> dict:
    """How many live in a home, as a reading."""
    return {"reckonedFrom": {"includes": ["Hatched", "Eggs", "Reserved"], "within": "Home", **changed}, "fullAt": 4}


def policy(*tests: dict, **reckoned: object) -> Callable[[Copy], object]:
    """The family's home asks for this, with a reading of its household."""
    return lambda c: (
        c.set("Reading_Household", **household(**reckoned)),
        c.set("HomePolicy_Family", admitWhen=list(tests) or [{"quantity": "life:Reading_Household", "atMost": 4}]),
    )


def request(name: str, on: str, value_range: str) -> str:
    """One more field in Turtle, on something a player can ask."""
    return (
        f"life:{name} a owl:ObjectProperty ; rdfs:domain life:{on} ; rdfs:range life:{value_range} ;\n"
        '    rdfs:comment "Added by a test." .\n'
    )


# ---- Definitions ----

LIKING = {"expects": "life:Dimension_Fun", "about": "Other", "firsthand": True, "atLeast": 0.2}
FRIENDS = "Pairing_Friends: Pets have an egg only with a friend's pet they visited"

PAIRING = {
    "two of one home": Case(lambda c: c.set("Pairing_Friends", meetIn=["Visit", "Home"]), FRIENDS, "FriendsOnlyRule"),
    "an egg without playing": Case(lambda c: c.set("Pairing_Friends", play=None), FRIENDS),
    "an egg without liking": Case(lambda c: c.set("Pairing_Friends", liking=None), FRIENDS),
    "an egg with somebody it only heard of": Case(lambda c: c.set("Pairing_Friends", liking={**LIKING, "firsthand": False}), FRIENDS),
    "liking of itself": Case(lambda c: c.set("Pairing_Friends", liking={**LIKING, "about": "Doer"}), FRIENDS),
    "liking that asks for nothing": Case(lambda c: c.set("Pairing_Friends", liking={**LIKING, "atLeast": 0}), FRIENDS),
    "indifference that will do": Case(
        lambda c: c.set("Pairing_Friends", liking={"expects": "life:Dimension_Fun", "about": "Other", "firsthand": True, "below": 0.5}),
        FRIENDS,
    ),
    "an egg of close relatives": Case(
        lambda c: c.set("Pairing_Friends", notWithin=None), "Pairing_Friends: Close relatives never have eggs together", "NoCloseKinRule"
    ),
    "an egg of brother and sister": Case(lambda c: c.set("Pairing_Friends", notWithin=0), "Pairing_Friends: Close relatives never have"),
    "a pairing after a cuddle": Case(
        lambda c: c.set("Pairing_Friends", play="life:Action_Cuddle"),
        "Pairing_Friends asks for Action_Cuddle, which nobody can do with a Guest",
    ),
    "a liking nothing teaches": Case(
        # Food is credited to the thing and the action, and never to whoever is there.
        lambda c: c.set("Pairing_Friends", liking={**LIKING, "expects": "life:Dimension_Nourishing"}),
        "Pairing_Friends can never come about: nothing can raise Dimension_Nourishing to 0.2",
    ),
    "a liking that is only watched": Case(
        # Without its partner among those it credits, nothing it lives through is about the other as that.
        lambda c: c.set("Dimension_Fun", credits=["Thing", "Action"]),
        "Pairing_Friends can never come about: nothing can raise Dimension_Fun",
    ),
    "asking how the friend feels inside": Case(
        lambda c: c.set("Pairing_Friends", alsoWhen=[{"quantity": "life:State_Energy", "of": "Other", "atLeast": 0.5}]),
        "Pairing_Friends can never come about: Guest has no State_Energy",
    ),
    "a pairing that asks about a thing": Case(
        lambda c: c.set("Pairing_Friends", alsoWhen=[{"expects": "life:Dimension_Fun", "about": "Thing", "atLeast": 0.1}]),
        "speaks of a Thing, but a pairing is between Self and Other alone",
    ),
}

VISITING = {
    "a caretaker for somebody else's pet": Case(
        lambda c: c.set("Action_Cuddle", otherIs=["Hatched", "Guest"]), "Action_Cuddle is for a Guest, so a Creature does it"
    ),
    "a guest that is given our things": Case(
        lambda c: c.set("Action_BringForComfort", otherIs=["Hatched", "Guest"]),
        "Action_BringForComfort is for a Guest, but moves something, and a visit changes nothing",
    ),
    "asking of a friend's ball what doesn't show": Case(
        lambda c: c.set("Action_ChaseTogether", onlyWhen=[{"quantity": "life:State_Sweetness", "of": "Thing", "below": 0.5}]),
        "Action_ChaseTogether is for a Guest, but asks for State_Sweetness of a Thing, which never shows",
    ),
    "going to a guest": Case(
        lambda c: c.set("Action_SnuggleUp", otherIs=["Hatched", "Guest"]), "Action_SnuggleUp is for a Guest, but moves something"
    ),
    "a blow to a guest": Case(
        lambda c: c.set("Action_Quarrel", otherIs=["Hatched", "Guest"]),
        "Action_Quarrel can be done to a guest, but brings State_Injury toward Illness_Wounds",
    ),
}


def joins(*ends: str) -> Callable[[Copy], object]:
    """The wild home opens with nothing but paths between these places, two and two."""
    paths = [
        {"passageKind": "life:PassageKind_Path", "oneEnd": f"life:PlaceKind_{one}", "otherEnd": f"life:PlaceKind_{other}"}
        for one, other in zip(ends[::2], ends[1::2])
    ]
    return lambda life: life.set("HomeKind_Wind", opensPassages=paths)


HOMES = {
    "a home nobody can enter": Case(
        policy({"quantity": "life:Reading_Household", "atMost": 0}),
        "HomePolicy_Family never lets anyone in: nothing can bring Reading_Household",
    ),
    "a home that forgets what it promised": Case(
        policy(includes=["Hatched", "Eggs"]), "counts Eggs and not Reserved, so a place promised to a child could go to another"
    ),
    "a home that looks into one room": Case(
        policy(includes="Hatched", within="Place"),
        "HomePolicy_Family.admitWhen[0] depends on Reading_Household.reckonedFrom, but a home has nothing",
    ),
    "a home in a good mood": Case(
        lambda c: c.set("HomePolicy_Family", admitWhen=[{"quantity": "life:State_Stress", "below": 0.5}]),
        "HomePolicy_Family.admitWhen[0] depends on State_Stress, but a home has nothing except who and what is in it",
    ),
    "a home that expects something": Case(
        lambda c: c.set("HomePolicy_Family", admitWhen=[{"duringStage": "life:LifeStage_Adult"}]),
        "asks what only a creature has (duringStage)",
    ),
    "places kept free in one room": Case(
        lambda c: c.set("Reading_Clutter", reckonedFrom={"includes": ["Things", "Reserved"], "within": "Place"}),
        "Reading_Clutter.reckonedFrom: Only a home keeps places free or has several places",
    ),
    "a path to a place it hasn't": Case(
        joins("Clearing", "Snowfield"),
        "HomeKind_Wind opens with a passage between PlaceKind_Clearing and PlaceKind_Snowfield, but not with both",
    ),
    "a path from a place to itself": Case(joins("Den", "Den"), "but not with both as two of its places"),
    "two places that are joined twice": Case(
        joins("Clearing", "Den", "Den", "Clearing"), "HomeKind_Wind joins PlaceKind_Clearing and PlaceKind_Den twice"
    ),
    "a stream that nobody can get to": Case(
        joins("Clearing", "Den", "Clearing", "Thicket"),
        "has passages, but none that leads to PlaceKind_Tarn, so nobody could ever go there",
    ),
    "a home with no places": Case(lambda c: c.set("HomeKind_Cottage", opensWith=None), "HomeKind_Cottage.opensWith"),
}

SAVED = {
    "death with nobody free to help": Case(
        lambda c: c.set("Action_DressWounds", emergency=None),
        "Illness_Wounds can kill, but no emergency helps against it, so a pet could wait in vain while another is saved (rule: Game 12)",
        "check_every_pet_can_be_saved",
    ),
    "a rescue that hits whoever looks on": Case(
        # S2. Two wounded pets in one room: dressing the one would wound the other.
        lambda c: c.set("Action_DressWounds", emits=[*dressing(), also("Signal_Blow", "Bystanders")]),
        "Action_DressWounds is an emergency, but makes Illness_Wounds worse in whoever is near, who may be waiting to be saved too",
        "check_every_pet_can_be_saved",
    ),
    "a rescue that hurts whoever has grown a certain way": Case(
        # Whoever looks on can have any body, and not only a plain one.
        lambda c: (
            c.set("Action_DressWounds", emits=[*dressing(), also("Signal_Blow", "Bystanders")]),
            c.set("Influence_BlowOnInjury", onlyWhen=[{"quantity": "life:Reading_GlideSurface", "atLeast": 0.1}]),
        ),
        "Action_DressWounds is an emergency, but makes Illness_Wounds worse in whoever is near",
        "check_every_pet_can_be_saved",
    ),
    "a rescue that chills whoever it saves": Case(
        lambda c: c.set("Action_DressWounds", emits=[*dressing(), also("Signal_ColdAir", "Other")]),
        "Action_DressWounds is an emergency, but makes Illness_Hypothermia worse in whoever it saves",
    ),
    "a rescue that does harm hours later": Case(
        lambda c: c.set(
            "Action_SpoonFeed", emits=[also("Signal_Nourishment", "Other"), also("Signal_Blow", "Bystanders", afterSeconds=3600)]
        ),
        "Action_SpoonFeed is an emergency, but makes Illness_Wounds worse in whoever is near",
    ),
    "a death in the middle of a cure": Case(
        # S1. The dressing works for hours after it is put on, and all that time the wound is still bad.
        lambda c: c.edit("data/life/systems.jsonld", '"life:CurrentIntent", "life:AfterEffects"],', '"life:CurrentIntent"],'),
        "System_Dying writes Death, but doesn't know of AfterEffects, so somebody could die while being saved (rule: Game 12)",
        "check_help_counts_until_it_has_worked",
    ),
    "an emergency that doesn't help": Case(
        lambda c: c.set("Illness_Wounds", relievedBy=["life:Action_DressWounds", "life:Action_SpoonFeed"]),
        "Illness_Wounds: Action_SpoonFeed is meant to relieve it, but nothing it does can bring State_Injury down",
    ),
    "a rescue that can be refused": Case(
        lambda c: c.set("Action_DressWounds", declinedWhen=[{"quantity": "life:State_Stress", "atLeast": 0.9}]),
        "Action_DressWounds: Nothing may stand in the way of an emergency",
        "EmergencyRule",
    ),
    "a rescue for the calm": Case(
        lambda c: c.set("Action_HoldClose", onlyWhen=[{"quantity": "life:State_Stress", "of": "Other", "below": 0.5}]),
        "Action_HoldClose: Nothing may stand in the way",
    ),
    "a rescue that needs a bowl": Case(
        lambda c: c.set("Action_SpoonFeed", involves=["Other", "Thing"], needsAffordance="life:Affordance_Edible"),
        "Action_SpoonFeed: Nothing may stand in the way",
    ),
    "a rescue by whoever feels like it": Case(
        lambda c: c.set("Action_Quarrel", emergency=True), "Action_Quarrel: Nothing may stand in the way of an emergency"
    ),
    "an illness of eggs": Case(
        lambda c: c.set("Illness_Cold", during="Both"),
        "Illness_Cold: An egg never falls ill, so an illness is only",
        "IllnessSparesEggsRule",
    ),
}

NOBODYS = {"@id": "life:Gene_Nobodys", "@type": "GeneDefinition", "summary": "Added by a test.", "keptFor": "Somebody, some day."}
NOBODYS |= {"geneExpression": "Blended", "unmatched": "Alone", "combining": "Added"}

MINDS = {
    "a mind that can never learn": Case(
        lambda c: (c.add_node(NOBODYS), c.set("Dimension_Fun", scaledBy=[{"quantity": "life:Gene_Nobodys"}])),
        "Dimension_Fun can never be learned",
    ),
    "a memory that reaches back no time": Case(
        lambda c: (
            c.add_node(NOBODYS),
            c.edit(
                "samples/behavior.jsonld",
                '{ "quantity": "life:Reading_Age", "curve": "Steep", "inverted": true }',
                '{ "quantity": "life:Gene_Nobodys" }',
            ),
        ),
        "Dimension_Safe can never be learned",
    ),
    "learning by whom it is from": Case(
        lambda c: c.set("Dimension_Fun", scaledBy=[{"expects": "life:Dimension_Comforting", "about": "Other", "side": "Good"}]),
        "Dimension_Fun.scaledBy[0] speaks of a Other, but a Dimension has none",
    ),
    "never forgetting what can't be told apart": Case(
        lambda c: c.edit("schema", "life:neverForgets life:Someone", "life:neverForgets life:WindowDefinition"),
        "Impressions.impressions neverForgets a WindowDefinition, but it has no limit or nothing that tells its records apart can be one",
    ),
    "never forgetting where there is no limit": Case(
        lambda c: c.edit(
            "schema",
            "    life:identifiedBy ( life:visitKey ) ;",
            "    life:identifiedBy ( life:visitKey ) ;\n    life:neverForgets life:Someone ;",
        ),
        "Visits.visits neverForgets a Someone, but it has no limit",
    ),
}

HELD = {
    "a founder made to order": Case(
        lambda c: c.append("schema/core/inputs.ttl", request("withGene", "Found", "GeneDefinition")),
        "Found.withGene could hold a GeneDefinition, but a player shapes a pet and never designs one (rule: Game 13)",
        "check_player_never_designs",
    ),
    "a founder of a line of one's choice": Case(
        lambda c: c.append("schema/core/inputs.ttl", request("ofLine", "Found", "LineDefinition")),
        "Found.ofLine could hold a LineDefinition, but a player shapes a pet and never designs one (rule: Game 13)",
        "check_player_never_designs",
    ),
    "an input of nobody in particular": Case(
        lambda c: c.edit(
            "schema/core/inputs.ttl",
            "rdfs:subClassOf life:Request ;\n    life:recognizedBy life:founds",
            "rdfs:subClassOf life:Payload ;\n    life:recognizedBy life:founds",
        ),
        "Found is neither a Request nor a Message, so nothing says whether a player can give it (rule: Game 13)",
    ),
    "an egg made to order": Case(
        # However deep inside a request it is, and whatever it is called there.
        lambda c: c.append("schema/core/inputs.ttl", request("wishing", "ClaimEgg", "GeneSet")),
        "ClaimEgg.wishing.blocks.alleles.gene could hold a GeneDefinition",
    ),
    "a wish for anything there is": Case(
        lambda c: c.append("schema/core/inputs.ttl", request("raising", "Act", "Quantity")), "Act.raising could hold a Quantity"
    ),
    "a wish nobody can read": Case(
        lambda c: c.append("schema/core/inputs.ttl", request("with", "NamePet", "Unknown")), "NamePet.with could hold a Unknown"
    ),
    "a past that can be changed": Case(
        lambda c: c.edit(
            "schema/family/pairing.ttl", "    life:ownedBy life:World ;\n    life:writeOnce true ;", "    life:ownedBy life:World ;"
        ),
        "Pairings must be a writeOnce component, because it says what a pet carries or has become (rule: Living pets 4)",
        "check_nothing_is_rewritten",
    ),
    "a genome that drops what it doesn't know": Case(
        lambda c: c.edit(
            "schema",
            "( life:GeneSet life:Block life:Appearance life:Unfamiliar ) ]",
            "( life:GeneSet life:Appearance life:Unfamiliar ) ]",
        ),
        "Block must have unknowns, or what this version doesn't know would be lost",
    ),
    "a thing that drops what it doesn't know": Case(
        lambda c: c.edit("schema/life", "life:Place , life:Thing , life:Caretaker ,", "life:Place , life:Caretaker ,"),
        "Unfamiliar must be ownedBy Thing, or what this version doesn't know of one would be lost (rule: Living pets 4)",
        "check_nothing_is_rewritten",
    ),
}


# ---- What crosses between two phones ----


def pips(change: Callable[[dict], object]) -> Callable[[Copy], object]:
    """Changes the pairing as Pip's home has saved it, and nowhere else."""
    return told_as("lost-connection", lambda told: change(told["PipsWorld"]["pairings"][0]))


def swap(pairing: dict) -> None:
    pairing["firstSide"], pairing["secondSide"] = pairing["secondSide"], pairing["firstSide"]


def child(pairing: dict, index: int = 0) -> dict:
    return pairing["children"][index]


def asked(told: dict[str, dict], world: int = 0) -> list[dict]:
    return told["Story"]["worlds"][world]["inputs"]


def twice(told: dict[str, dict]) -> None:
    """Pip's home has its egg already, and is still to have it."""
    told["PipsWorld"]["settled"] = [{"offerKey": OURS, "became": "Final", "second": 5, "seal": "s"}]
    told["PipsWilds"]["deliveries"] = [{"childKey": f"{BOTH}/child/1", "claimedSecond": 5, "child": "life:Pip"}]


def everywhere(change: Callable[[dict], object], file: str = "lost-connection") -> Callable[[Copy], object]:
    """Changes every copy of a pairing in a story, so that all say the same."""
    return told_as(file, lambda told: [change(pairing) for pairing in pairings(list(told.values()))])


def pairings(part: object) -> list[dict]:
    """Every pairing in a story, however deep."""
    if isinstance(part, dict):
        return ([part] if "firstSide" in part else []) + [found for value in part.values() for found in pairings(value)]
    return [found for value in part for found in pairings(value)] if isinstance(part, list) else []


BOTH = f"{OURS}+{THEIRS}"


def never_asked(told: dict[str, dict]) -> None:
    """Nothing says that Pip's home ever made an offer, and still a yes to it arrives and the egg is claimed."""
    told["PipsWorld"].pop("pairings")
    told["PipsWilds"].pop("reservations")
    del told["Story"]["must"][1]


def early(told: dict[str, dict]) -> None:
    told["Story"]["must"][3].update(bySecond=2592060)


def grown_back(sprouts: int) -> dict:
    """A block with so many sprouts side by side on the back."""
    place = {"onRegion": "life:Region_Back", "along": 0.6, "around": 0.05, "leaning": 0.5, "turned": 0.1}
    levels = [{"quality": "life:Channel_Length", "level": 0.6}]
    return {"block": "life:Block_Back", "sprouts": [{"address": f"s{i}", **place, "inheritedLevels": levels} for i in range(sprouts)]}


def one_block(told: dict[str, dict], block: dict) -> None:
    told["Pip"].update(firstSet={"blocks": [block]}, secondSet={"blocks": [block]})


def unknown_gene(level: int) -> list[dict]:
    return [{"unknownName": "Gene_Whistling", "rulesVersion": 9, "content": f'{{"level": {level}}}'}]


def whistling(pairing: dict, inherited: int) -> None:
    """Bramble carries something from newer rules, and Pip's child has it from there at this level."""
    for one, level in ((pairing["secondSide"]["firstSet"], 1), (pairing["children"][0]["secondSet"], inherited)):
        one["blocks"][0]["unknowns"] = unknown_gene(level)
    pairing["children"][1]["secondSet"]["blocks"][0]["unknowns"] = unknown_gene(1)


def from_a_copy(told: dict[str, dict]) -> None:
    """Bramble lives in another copy of Pip's own world."""
    told["BramblesWorld"].update(worldKey="alder", branch="2")
    told["PipsWorld"]["visits"][0].update(theirWorldKey="alder", theirBranch="2")
    for pairing in pairings(list(told.values())):
        pairing["secondSide"].update(worldKey="alder")


def visited(told: dict[str, dict], *worlds: str, guest: str = "Bramble", world: str = "ThisWorld") -> None:
    """Somebody came on a visit, once from each of these worlds."""
    fields = {"ourPet": "life:Pip", "guest": f"life:{guest}", "ourSide": "First", "ourHomeKey": "alder/1/2", "commonRules": 1}
    place = next(name for name, node in told.items() if node["@type"] == "Place")
    fields |= {"happensIn": f"life:{place}", "startSecond": 5, "endedSecond": 6, "eventsPlayed": 0, "theirBranch": "2"}
    told[world].update(worldKey="alder", branch="1")
    told[world].setdefault("visits", [])
    told[world]["visits"] += [
        {**fields, "visitKey": f"visit-{i}", "serial": 70 + i, "theirWorldKey": key, "theirHomeKey": f"{key}/1/2"}
        for i, key in enumerate(worlds)
    ]


def a_copy_comes_by(told: dict[str, dict]) -> None:
    """Finding 15. Long after Pip and Bramble agreed, a restored copy of Pip's own world pays a visit, with its own Pip."""
    told["PipCopy"] = {"@id": "life:PipCopy", "@type": "Outsider", "key": "alder/1/5"}
    told["Story"]["worlds"][0]["holds"].append("life:PipCopy")
    visited(told, "alder", guest="PipCopy", world="PipsWorld")


def add_sprouts(pairing: dict) -> None:
    """Pip's child gains two sprouts at once, on a back its parent has one on."""
    bud = grown_back(1)["sprouts"][0]
    for side, name in ((pairing["firstSide"], "firstSet"), (pairing["children"][0], "firstSet")):
        side[name]["blocks"].append({"block": "life:Block_Back", "sprouts": [bud]})
    more = [{**bud, "address": f"new{i}", "copiedFrom": "s0"} for i in range(2)]
    pairing["children"][0]["firstSet"]["blocks"][1] = {"block": "life:Block_Back", "sprouts": [bud, *more]}


LAST_PLACE = "samples/directions/hard-limit/stories/last-place.jsonld"


PROMISED = '"reservations": [{ "offerKey": "alder/1/2/55" }]'


def _another_gene(c: Copy) -> None:
    path = c.root / "ontology" / LAST_PLACE
    document = json.loads(path.read_text(encoding="utf-8"))
    for pairing in pairings(document["@graph"]):
        pairing["children"][0]["firstSet"]["blocks"][0]["alleles"][0].update(gene="life:Gene_SweetTooth")
    path.write_text(json.dumps(document), encoding="utf-8")


def _forget_source(pairing: dict) -> None:
    del child(pairing)["firstSet"]["blocks"][1]["sprouts"][1]["copiedFrom"]


def other_try(told: dict[str, dict], ours: str = OURS, theirs: str = THEIRS, visit: str = "alder-c0+birch-77") -> dict:
    """The same two, agreeing once more: other offers, so another pairing with children of other names."""
    text = json.dumps(told["PipsWorld"]["pairings"][0]).replace(OURS, ours).replace(THEIRS, theirs)
    return {**json.loads(text), "inVisit": visit}


def event(told: dict[str, dict], index: int) -> dict:
    """What both agree on in one of the inputs of a story."""
    return told["Story"]["inputs"][index]["payload"]["shares"]


def playing(told: dict[str, dict], **changed: object) -> None:
    """Pip and Bramble are in the middle of what they do in a visit, as the world is saved."""
    told["PipsWorld"]["playing"] = {
        "serial": 90,
        "action": "life:Action_Romp",
        "participants": {"doer": "life:Pip", "other": "life:BrambleAbroad"},
        "startSecond": BEGINS - 100,
        "endSecond": BEGINS + 500,
        "visitKey": "alder-c0+birch-77",
        "eventNumber": 1,
        **changed,
    }


def saved_event(told: dict[str, dict], **changed: object) -> dict:
    return {**told["PipsWorld"]["visits"][0]["events"][0], **changed}


def again(told: dict[str, dict], index: int, second: int = BEGINS + 1700, **changed: object) -> dict:
    """An input that gets here once more, under another id."""
    given = told["Story"]["inputs"][index]
    return {"inputId": f"{given['inputId']}-again", "second": second, "sequence": 1, "payload": {**given["payload"], **changed}}


def looks(told: dict[str, dict]) -> dict:
    return told["Story"]["inputs"][4]["payload"]["introduces"]["looks"]


def looked_like(**levels: float) -> dict:
    """What could be seen of somebody: how it was doing, and what it had become."""
    return {"seenLevels": [{"quantity": f"life:{name}", "level": level} for name, level in levels.items()]}


def onset(**changed: object) -> dict:
    return {"ails": "life:Pip", "illness": "life:Illness_Cold", "onsetSecond": 190000, **changed}


def ailment(serial: int, illness: str = "Cold", **changed: object) -> dict:
    return {"serial": serial, "illness": f"life:Illness_{illness}", "onsetSecond": 5, **changed}


def saw(who: str, illness: str, since: int) -> dict:
    return {"seenOn": who, "illness": f"life:Illness_{illness}", "onsetSecond": since}


def related_by_birth(pairing: dict) -> None:
    """Bramble turns out to be Pip's child, as its own home tells."""
    pairing["secondSide"]["lineages"] = [
        {"key": "birch/1/5", "geneticOrigin": "o", "firstParentKey": "alder/1/5", "secondParentKey": "reed/1/5"},
        {"key": "alder/1/5", "geneticOrigin": "alder/1/5", "foundedIn": "alder"},
        {"key": "reed/1/5", "geneticOrigin": "reed/1/5", "foundedIn": "reed"},
    ]


def newborn_parent(told: dict[str, dict]) -> None:
    told["Pip"].update(beganSecond=BEGINS - DAY, hatchedSecond=BEGINS - DAY)


def wing_of(told: dict[str, dict]) -> list[dict]:
    return [told["GreatGrandchild"][name] for name in ("firstSet", "secondSet")]


def more_branches(who: dict) -> None:
    sprouts = who["firstSet"]["blocks"][0]["sprouts"]
    sprouts.append({**sprouts[1], "address": "tip", "onSprout": sprouts[1]["address"], "copiedFrom": sprouts[1]["address"]})


def _wish_with(c: Copy, **known: object) -> None:
    """In the story of the last place, Pip's home is to agree on an egg with Bramble, of whom this is known."""
    path = c.root / "ontology" / LAST_PLACE
    document = json.loads(path.read_text(encoding="utf-8"))
    told = {node["@id"]: node for node in document["@graph"]}
    told["life:Bramble"].update(known)
    told["life:Story_LastPlace"]["must"].insert(1, {"individual": "life:Pip", "pairedWith": "life:Bramble", "bySecond": BEGINS + DAY})
    path.write_text(json.dumps(document), encoding="utf-8")


def cousins(pairing: dict) -> None:
    """The two share a grandparent, which the terms they agreed on allow."""
    pairing["terms"]["notWithin"] = 1
    for side, parent in (("firstSide", "alder/1/5"), ("secondSide", "birch/1/5")):
        middle = f"child-of-{parent}"
        pairing[side]["lineages"] = [
            {"key": parent, "geneticOrigin": parent, "firstParentKey": middle, "secondParentKey": f"{parent}/x"},
            {"key": middle, "geneticOrigin": middle, "firstParentKey": "old", "secondParentKey": f"{parent}/y"},
            *({"key": key, "geneticOrigin": key, "foundedIn": "far"} for key in (f"{parent}/x", f"{parent}/y", "old")),
        ]


def learned_later(told: dict[str, dict]) -> None:
    """After the two agreed, somebody visits whose world tells another story about where Bramble comes from."""
    visit = {**told["PipsWorld"]["visits"][0], "visitKey": "alder-d1+cedar-20", "theirWorldKey": "cedar", "theirHomeKey": "cedar/1/2"}
    meet = {
        key: visit[key]
        for key in ("visitKey", "ourPet", "ourSide", "theirWorldKey", "theirBranch", "theirHomeKey", "commonRules", "happensIn")
    }
    meet["ourRun"] = "run-1"
    lineages = [
        {"key": "cedar/1/5", "geneticOrigin": "cedar/1/5", "foundedIn": "cedar"},
        {"key": "birch/1/5", "geneticOrigin": "o", "firstParentKey": "alder/1/5", "secondParentKey": "reed/1/5"},
    ]
    meet["introduces"] = {"key": "cedar/1/5", "looks": {"nameShown": "Moss"}, "lineages": lineages}
    asked(told).append({"inputId": "gossip", "second": 2952000, "sequence": 1, "payload": meet})


def children_before(told: dict[str, dict]) -> None:
    """The two agreed once already, on an earlier visit, and Pip's home hasn't claimed that egg yet."""
    told["PipsWorld"]["pairings"].insert(0, other_try(told, "alder/1/2/a0", "birch/1/2/b0", "earlier"))
    told["PipsWorld"]["settled"] = [{"offerKey": "alder/1/2/a0", "became": "Final", "second": 5, "seal": "s"}]
    told["PipsWilds"]["reservations"].append({"offerKey": "alder/1/2/a0"})


def an_old_yes(told: dict[str, dict]) -> None:
    """A yes to an earlier try in the same visit arrives too, long after that was given up."""
    told["PipsWorld"]["settled"] = [{"offerKey": "alder/1/2/a0", "became": "Withdrawn", "second": 5}]
    old = other_try(told, "alder/1/2/a0", "birch/1/2/b0")
    asked(told).append({"inputId": "old-yes", "second": 4406399, "sequence": 1, "payload": {"approves": old, "seal": "s"}})


def told_once_more(told: dict[str, dict]) -> None:
    """The same event and the same beginning of a visit, sent again as if nobody had answered."""
    told["Story"]["inputs"] += [again(told, 1), again(told, 0, second=BEGINS + 1750)]


def wounded_on_the_way(told: dict[str, dict]) -> None:
    """Pip catches a cold during the story, and its player sees that."""
    told["Story"]["onsets"] = [onset()]
    key = told["Pip"].setdefault("key", "alder/1/5")
    told["Story"]["inputs"].append({"inputId": "seen", "second": 200000, "sequence": 1, "payload": saw(key, "Cold", 190000)})


def founded_anew(c: Copy) -> None:
    """A world that has only just been created, in which nothing has been lived."""

    def begin(told: dict[str, dict]) -> None:
        for name in ("Pip", "Cheese"):
            del told[name]
        told["ThisWorld"].pop("lastBoundary")
        found = {"founds": "life:Species_Morrow"}
        told["Story"].update(
            inputs=[{"inputId": "founding", "second": 0, "sequence": 1, "payload": found}],
            arrivals=[{"newcomer": "life:Pip", "broughtBy": "founding"}],
        )

    c.retell("time-away", begin)


def _both_draw_the_same(c: Copy) -> None:
    """What is drawn from true chance is only a part of an offer's key, so that two draw the same says nothing."""
    path = c.root / "ontology/samples/stories/lost-connection.jsonld"
    path.write_text(path.read_text(encoding="utf-8").replace(THEIRS, "birch/1/2/c0"), encoding="utf-8")


def dressing() -> list[dict]:
    return [{"signal": "life:Signal_WoundCare", "level": 1, "to": "Other", "afterSeconds": 28800}]


def also(signal: str, to: str, **fields: object) -> dict:
    return {"signal": f"life:{signal}", "level": 1, "to": to, **fields}


def spoon_feeding(c: Copy) -> dict:
    document = json.loads((c.root / "ontology/samples/family.jsonld").read_text(encoding="utf-8"))
    return next(node for node in document["@graph"] if node["@id"] == "life:Action_SpoonFeed")


def test_one_player_has_to_say_yes_for_both(life: Copy) -> None:
    """An agreement at home is no less one: what only one of the two was asked for comes to nothing."""
    eggs = []
    life.retell("two-eggs", lambda told: (eggs.append(pair_at_home(told)), told["Story"]["inputs"].pop(1)))
    life.set("Pairing_Friends", meetIn=["Visit", "Home"], liking=None, play=None)
    life.lift("Game8")
    found = life.problems()
    assert any(f"claims {eggs[0]}, but nothing agreed on gives a home in ThisWorld that child" in p for p in found)


def test_without_game_13_a_player_could_be_given_a_way_to_design(life: Copy) -> None:
    """Nothing in the vocabulary says how: that takes a field of its own. Without the rule it can have one, and a story can use it."""
    life.append("schema/core/inputs.ttl", request("withGene", "Found", "GeneDefinition"))
    life.edit(
        "shapes/core/core.ttl",
        "sh:path life:founds ;",
        "sh:path life:withGene ; sh:class life:GeneDefinition ] ;\n    sh:property [ sh:path life:founds ;",
    )
    founded_anew(life)
    life.retell("time-away", lambda told: told["Story"]["inputs"][0]["payload"].update(withGene="life:Gene_EarGrowth"))
    assert life.problems() and all(problem.endswith("(rule: Game 13)") for problem in life.problems())
    life.lift("Game13")
    assert life.problems() == []


AGREED = {
    "sides in another order": Case(
        pips(swap), "must name the parent whose key comes first as firstSide, or the two homes would write it differently"
    ),
    "a pairing called after its visit": Case(
        # B2. Another try in the same visit would give other children of the same name.
        everywhere(lambda p: p.update(pairingKey="alder-c0+birch-77")),
        f"is called alder-c0+birch-77, but its two offers make it {BOTH}, and nothing else tells it from another try",
    ),
    "two children with one key": Case(
        pips(lambda p: child(p, 1).update(childKey=child(p)["childKey"])),
        f"children[1].childKey is {BOTH}/child/1, but by its offers and terms (Siblings) it is {BOTH}/child/2",
    ),
    "both eggs for one player": Case(pips(lambda p: child(p, 1).update(forHome="alder/1/2")), "but each of its homes gets one"),
    "an egg for somebody else": Case(pips(lambda p: child(p, 1).update(forHome="cedar/1/2")), "gives children to alder/1/2 and cedar/1/2"),
    "siblings that are twins": Case(
        pips(lambda p: child(p, 1).update(geneticOrigin=child(p)["geneticOrigin"])), f"children[1].geneticOrigin is {BOTH}/origin/1, but by"
    ),
    "twins that aren't alike": Case(
        pips(lambda p: (p["terms"].update(offspring="Twins"), child(p, 1).update(geneticOrigin=child(p)["geneticOrigin"]))),
        "has twins that inherit different things",
    ),
    "a gene from nowhere": Case(
        pips(lambda p: child(p)["firstSet"]["blocks"][0].update(block="life:Block_Nature")),
        "children[0].firstSet has Block_Nature, which its parent alder/1/5 doesn't carry",
    ),
    "another gene at an address": Case(
        lambda c: _another_gene(c),
        "nocturnal is Gene_SweetTooth, but was Gene_Nocturnal",
        direction="hard-limit",
    ),
    "something unknown that changed on the way": Case(
        everywhere(lambda p: whistling(p, inherited=2)), "it holds something unknown, so it is passed on letter for letter"
    ),
    "a block that got lost on the way": Case(
        # Both sets of the parent have it, and what goes on is one of the two, whole.
        everywhere(lambda p: child(p)["firstSet"].update(blocks=[{"block": "life:Block_Frame"}])),
        "children[0].firstSet has no Block_Habits, but both sets of its parent alder/1/5 do, so one of them was passed on",
    ),
    "something unknown that got lost on the way": Case(
        everywhere(lambda p: [p["secondSide"][name].update(unknowns=unknown_gene(1)) for name in ("firstSet", "secondSet")]),
        "secondSet has no Gene_Whistling, but both sets of its parent birch/1/5 do",
    ),
    "two new sprouts at once": Case(everywhere(add_sprouts), "it gained new0 and new1 at once, but its terms allow 1"),
    "a sprout made from nothing": Case(
        everywhere(lambda p: (add_sprouts(p), child(p)["firstSet"]["blocks"][1]["sprouts"].pop(), _forget_source(p))),
        "new0 wasn't there, and is made from nothing that was",
    ),
    "a gene from newer rules than both agreed on": Case(
        # S8. Pip's phone knows it by now, Bramble's didn't then. Both had to leave that block alone.
        lambda c: c.set("Gene_Nocturnal", knownSince=2),
        "names Gene_Nocturnal, which only came with rules 2: what was agreed under 1 keeps it as unknown",
    ),
    "a genome with an address twice": Case(
        pips(
            lambda p: p["secondSide"]["secondSet"]["blocks"][0]["alleles"].append(p["secondSide"]["secondSet"]["blocks"][0]["alleles"][0])
        ),
        "secondSide.secondSet.blocks[0] has two occurrences at nocturnal",
    ),
    "a child of another kind": Case(
        lambda c: (
            c.add("Species_Moss", "SpeciesDefinition"),
            pips(lambda p: child(p).update(species="life:Species_Moss"))(c),
        ),
        "children[0] is a Species_Moss, but neither parent is",
    ),
    "a parent of unknown descent": Case(
        everywhere(lambda p: p["firstSide"]["lineages"][0].update(key="other")),
        "firstSide brings alder/1/5, but its lineages leave out where that comes from",
    ),
    "a pairing that met nowhere": Case(
        everywhere(lambda p: p.pop("inVisit")),
        "PipsWorld.pairings[0] doesn't say in which visit the two met (rule: Game 8)",
        "check_pets_pair_with_friends",
    ),
    "an egg with a copy of one's own world": Case(
        # S18. The keys of the two pets and homes look like those of two worlds, and only the world itself can say.
        told_as("lost-connection", from_a_copy),
        "is between two of one world, alder, but an egg comes only from a friend's (rule: Game 8)",
        "check_pets_pair_with_friends",
    ),
    "a child of a guest from another copy of this world": Case(
        told_as("two-eggs", lambda told: visited(told, "alder")),
        "WarmEgg.descent is about birch/1/5, who came on a visit from another copy of this very world, and not from a friend's",
        "check_pets_pair_with_friends",
    ),
    "a side that isn't from here": Case(
        everywhere(lambda p: p["firstSide"].update(worldKey="fir")), "firstSide says it is from fir, but PipsWorld is alder"
    ),
    "two homes that approved different things": Case(
        # By its own account each world has only one, and both hold together.
        told_as(
            "lost-connection",
            lambda told: [child(p)["firstSet"]["blocks"][0]["alleles"][0].update(level=0.2) for p in pairings(told["BramblesWorld"])],
        ),
        f"but both are the one pairing {BOTH}, and that is the same for everybody",
    ),
    "a yes that never came": Case(
        told_as("lost-connection", lambda told: [asked(told).pop(1), asked(told).pop(1)]),
        "must[1] can never be so: no yes of both homes to one and the same pairing ever comes together in PipsWorld",
    ),
    "a yes that comes too late": Case(
        told_as("lost-connection", lambda told: told["Story"]["must"][1].update(bySecond=4406300)),
        "must[1] can never be so: the two homes only agree on that at 4406400",
    ),
    "an egg nobody here ever asked for": Case(
        told_as("lost-connection", never_asked), f"claims {BOTH}/child/1, but nothing agreed on gives a home in PipsWorld that child"
    ),
    "an egg that comes before it is agreed on": Case(
        told_as("lost-connection", early),
        f"must[3] can never be so: nobody claims {BOTH}/child/1 by then after both homes have agreed on it",
    ),
    "an egg that was never asked for": Case(
        told_as("lost-connection", lambda told: [asked(told).pop(3), asked(told).pop(3), told["Story"]["arrivals"].pop(0)]),
        f"must[3] can never be so: nobody ever claims {BOTH}/child/1",
    ),
    "somebody else's egg": Case(
        told_as("lost-connection", lambda told: asked(told)[3]["payload"].update(claimsChild=f"{BOTH}/child/2")),
        "but nothing agreed on gives a home in PipsWorld that child",
    ),
    "an egg in the wrong home": Case(
        lambda c: c.edit(
            LAST_PLACE, '/child/1", "location": { "inPlace": "life:Room" }', '/child/1", "location": { "inPlace": "life:OtherRoom" }'
        ),
        "in OtherRoom, which isn't in the home it is for",
        direction="hard-limit",
    ),
    "an egg for somebody in the wrong home to hold": Case(
        lambda c: c.edit(
            LAST_PLACE, '/child/1", "location": { "inPlace": "life:Room" }', '/child/1", "location": { "heldBy": "life:Fern" }'
        ),
        "in OtherRoom, which isn't in the home it is for",
        direction="hard-limit",
    ),
    "an egg that may still come without a place": Case(
        told_as("lost-connection", lambda told: told["PipsWilds"].pop("reservations")),
        f"PipsWilds keeps no place for the child of {OURS}, which may still come",
    ),
    "a place for a ghost": Case(
        lambda c: c.edit(LAST_PLACE, PROMISED, PROMISED.replace(" }]", ' }, { "offerKey": "ghost" }]')),
        "Cottage.reservations[1] keeps a place for ghost, but no child is to come of that any more",
        direction="hard-limit",
    ),
    "a place for an offer that was given up": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"].update(settled=[{"offerKey": OURS, "became": "Withdrawn", "second": 5}])),
        f"PipsWilds.reservations[0] keeps a place for {OURS}, but no child is to come of that any more",
    ),
    "an egg that came without a pairing": Case(
        told_as(
            "lost-connection",
            lambda told: told["PipsWilds"].update(deliveries=[{"childKey": "x", "claimedSecond": 5, "child": "life:Pip"}]),
        ),
        "says x has come, but no final pairing gives PipsWilds that child",
    ),
    "an egg that became somebody else": Case(told_as("lost-connection", twice), "became Pip, who has another key"),
    "a place still kept for who has come": Case(
        told_as("lost-connection", twice), f"keeps a place for {OURS}, but no child is to come of that any more"
    ),
    "a child of the other home": Case(
        # S14. Bramble's egg has hatched where Pip lives.
        told_as("restored-phone", lambda told: told["BramblesWilds"].update(key="birch/1/3")),
        f"BramblesChild lives here, but {BOTH} gives that child to birch/1/2, and none here claimed it",
    ),
    "a child that isn't as was agreed": Case(
        told_as("restored-phone", lambda told: told["BramblesChild"]["firstSet"]["blocks"][0]["alleles"][0].update(level=0.4)),
        f"BramblesChild.firstSet isn't what {BOTH} says of that child",
    ),
    "a pairing of two others": Case(
        told_as("lost-connection", lambda told: told["PipsWilds"].update(key="alder/1/77")),
        "is between other homes, so it has no place in PipsWorld",
    ),
    "an offer in two pairings": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"]["pairings"].append(other_try(told, theirs="birch/1/2/78"))),
        f"PipsWorld.pairings has {OURS} in two pairings, but an offer goes into one",
    ),
    "two pairings of one visit": Case(
        told_as(
            "lost-connection",
            lambda told: (
                told["PipsWorld"]["pairings"].append(other_try(told, "alder/1/2/c1", "birch/1/2/78")),
                told["PipsWorld"].update(settled=[{"offerKey": "alder/1/2/c1", "became": "Refused", "second": 5}]),
            ),
        ),
        "PipsWorld has two pairings of alder-c0+birch-77, but a visit leads to one at most",
    ),
    "an offer that is final in no pairing": Case(
        told_as("friend", lambda told: told["ThisWorld"].update(settled=[{"offerKey": "x", "became": "Final", "second": 5, "seal": "s"}])),
        "ThisWorld.settled says x is Final, but it is in no pairing that was approved here",
    ),
    "an egg that is claimed after it was given up": Case(
        # Second review, finding 5. The other home says yes later, and that is final. Only this child never comes.
        told_as("lost-connection", lambda told: gives_up(told, BEGINS + 100)),
        f"must[3] can never be so: PipsWilds gave {BOTH}/child/1 up, and what is given up nobody can claim",
    ),
    "an egg that was given up long ago": Case(
        told_as("lost-connection", lambda told: settle(told, "Withdrawn")), f"PipsWilds gave {BOTH}/child/1 up, and what is given up"
    ),
    "an egg that came though it was given up": Case(
        told_as("lost-connection", lambda told: (twice(told), settle(told, "Final", "Withdrawn"))),
        f"says {BOTH}/child/1 has come, but PipsWilds had given that child up",
    ),
    "a place that was given back and is there again": Case(
        told_as(
            "lost-connection",
            lambda told: (settle(told, "Final", "Refused"), told["PipsWilds"].update(reservations=[{"offerKey": OURS}])),
        ),
        f"keeps a place for {OURS}, but no child is to come of that any more, or its place was given back",
    ),
    "a yes to an offer whose visit is over": Case(
        told_as("lost-connection", lambda told: only_offered(told)),
        "must[1] can never be so: no yes of both homes to one and the same pairing",
    ),
    "a yes to an offer that was taken back": Case(
        told_as("lost-connection", lambda told: (only_offered(told, ends=False), gives_up(told, BEGINS + 100))),
        "must[1] can never be so: no yes of both homes to one and the same pairing",
    ),
    "a yes to an offer that was refused": Case(
        told_as("lost-connection", lambda told: (only_offered(told, ends=False), gives_up(told, BEGINS + 100, "refuses"))),
        "must[1] can never be so: no yes of both homes to one and the same pairing",
    ),
    "a yes that proves nothing to who has forgotten": Case(
        # Findings 1 and 2. A phone that goes on from an older save can't know whether it ever agreed to that.
        told_as("restored-phone", lambda told: [yes["payload"].pop("returnsSeal") for yes in asked(told)[1:3]]),
        "must[0] can never be so: no yes of both homes to one and the same pairing",
    ),
    "a yes to an offer that is in another pairing already": Case(
        # Third review. Bramble's home took one offer back and made another. The first had met Pip's before that.
        told_as("lost-connection", lambda told: (only_offered(told, ends=False), met_another(told))),
        "must[1] can never be so: no yes of both homes to one and the same pairing",
    ),
    "a visit of the phone that broke": Case(
        # Third review. This world goes on from an older save, and a visit of before begins once more.
        told_as("restored-phone", lambda told: asked(told)[0]["payload"].update(ourRun="run-1")),
        "is with run-1 of PipsWorld's app, but this is run-2, so nothing comes of it here",
    ),
    "both agreed, and nothing to show for it": Case(
        told_as("restored-phone", lambda told: told["BramblesWorld"]["settled"][0].pop("seal")),
        "is Final. Only what is Final has the other home's seal, and it always does",
    ),
    "a seal of what was refused": Case(
        told_as("lost-connection", lambda told: (settle(told, "Refused"), told["PipsWorld"]["settled"][0].update(seal="s"))),
        "is Refused. Only what is Final has the other home's seal",
    ),
    "a yes without a seal": Case(
        told_as("lost-connection", lambda told: asked(told)[1]["payload"].pop("seal")), "payload.seal: Less than 1 values"
    ),
    "an offer that comes back with something else in it": Case(
        # Finding 4. The pairing holds together by itself, and has the key of an offer this home made. But that said something else.
        told_as("lost-connection", lambda told: (only_offered(told, ends=False), offered_otherwise(told))),
        f"but both are the one offer {OURS}, and that is the same for everybody",
    ),
    "a parent that carries something else": Case(
        told_as("restored-phone", lambda told: told["Pip"].update(firstSet=grown_up_otherwise(told))),
        "firstSide.firstSet isn't what Pip carries, so PipsWorld never offered that",
    ),
    "an offer that outlives its visit": Case(
        told_as(
            "lost-connection",
            lambda told: (told["PipsWorld"].update(offers=[offered(told)]), told["PipsWorld"]["visits"][0].update(endedSecond=BEGINS - 5)),
        ),
        "is still open, but alder-c0+birch-77 is over, and an offer lasts only as long as its visit",
    ),
    "an offer by somebody else": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"].update(offers=[{**offered(told), "offerKey": "fern"}])),
        f"is fern, but {THEIRS} is what it brings",
    ),
    "an open offer that is settled": Case(
        told_as(
            "lost-connection",
            lambda told: told["PipsWorld"].update(offers=[offered(told)], settled=[{"offerKey": THEIRS, "became": "Refused", "second": 5}]),
        ),
        "is still open, but it is settled already",
    ),
    "giving up what was never offered": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][3].update(payload={"withdraws": "x"})),
        "gives up x, but no home in ThisWorld ever offered that",
    ),
    "a no to nothing": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][3].update(payload={"refuses": "x"})),
        "turns down x, but no home in ThisWorld ever offered that",
    ),
    "a second yes with the first one's key": Case(
        told_as(
            "stranger", lambda told: told["Story"]["inputs"].append({**told["Story"]["inputs"][5], "inputId": "again", "second": 3196930})
        ),
        "makes the offer alder/1/2/5d a second time, but every yes draws a key of its own",
    ),
}


def settle(told: dict[str, dict], *became: str) -> None:
    """What has become of the offer of Pip's home before the story. Its place is gone."""
    told["PipsWorld"]["settled"] = [
        {"offerKey": OURS, "became": one, "second": 5, **({"seal": "s"} if one == "Final" else {})} for one in became
    ]
    told["PipsWilds"].pop("reservations", None)


def gives_up(told: dict[str, dict], second: int, how: str = "withdraws") -> None:
    asked(told).append({"inputId": "give-up", "second": second, "sequence": 1, "payload": {how: OURS}})


def only_offered(told: dict[str, dict], ends: bool = True) -> None:
    """Pip's home has offered as the story begins and approved nothing. The friend's yes gets there weeks later."""
    told["PipsWorld"]["offers"] = [offered(told, "firstSide")]
    del told["PipsWorld"]["pairings"]
    if not ends:
        del asked(told)[0]


def met_another(told: dict[str, dict]) -> None:
    """An offer of theirs that they have taken back since gets to Pip's home first."""
    first = json.loads(json.dumps(offered(told_before(told))))
    first["offerKey"] = first["brings"]["offerKey"] = "birch/1/2/76"
    asked(told).insert(0, {"inputId": "first-offer", "second": BEGINS + 10, "sequence": 1, "payload": {"offer": first}})


def told_before(told: dict[str, dict]) -> dict[str, dict]:
    """What only_offered took out of Pip's world is still in the friend's."""
    return {**told, "PipsWorld": told["BramblesWorld"]}


def offered_otherwise(told: dict[str, dict]) -> None:
    told["PipsWorld"]["offers"][0]["brings"]["firstSet"]["blocks"][0]["alleles"][0]["level"] = 0.3


def grown_up_otherwise(told: dict[str, dict]) -> dict:
    """Bramble's genes, for Pip."""
    return json.loads(json.dumps(told["BramblesWorld"]["pairings"][0]["secondSide"]["firstSet"]))


def yes_from_both(told: dict[str, dict]) -> None:
    """The friend's home gives back the seal of Pip's."""
    for given in asked(told):
        if "approves" in given["payload"]:
            given["payload"]["returnsSeal"] = "sealed by alder"


def offered(told: dict[str, dict], side: str = "secondSide") -> dict:
    """What Bramble's home offers, or Pip's, before anything has been worked out from it."""
    pairing = told["PipsWorld"]["pairings"][0]
    side = pairing[side]
    return {"offerKey": side["offerKey"], **{key: pairing[key] for key in ("pairedBy", "inVisit", "rulesVersion")}, "brings": side}


def offers_first(told: dict[str, dict]) -> None:
    """The same story, begun a step earlier: Bramble's offer is still on its way when Pip's player consents."""
    del told["Story"]["must"][1:]
    offer = offered(told)
    told["PipsWorld"].pop("pairings")
    told["PipsWilds"].pop("reservations")
    wish = {"pairsUp": "life:Pip", "pairsWith": "life:BrambleAbroad", "pairedBy": "life:Pairing_Friends", "inVisit": offer["inVisit"]}
    payloads = [{**wish, "offerKey": OURS}, {"offer": offer}, {"withdraws": OURS}]
    told["Story"]["worlds"][0]["inputs"] = [
        {"inputId": f"i{i}", "second": BEGINS + 1 + i, "sequence": 1, "payload": payload} for i, payload in enumerate(payloads)
    ]
    del told["Story"]["arrivals"][0], told["Story"]["worlds"][0]["loses"]
    told["Story"]["must"].append({"offerKey": OURS, "keptBy": "life:PipsWilds", "atSecond": BEGINS + 2})


VISITS = {
    "nursing somebody else's pet": Case(
        told_as("two-eggs", lambda told: told["Story"]["repeats"][0]["input"]["payload"]["participants"].update(other="life:Bramble")),
        "Somebody who lives elsewhere takes part only in what a visit agreed on. Nothing done here can feed, hurt or move them.",
    ),
    "somebody from elsewhere busy in our home": Case(
        told_as(
            "two-eggs",
            lambda told: told["Pip"].update(
                currentActivity={
                    "serial": 9,
                    "action": "life:Action_Romp",
                    "participants": {"doer": "life:Pip", "other": "life:Bramble"},
                    "startSecond": 5,
                    "endSecond": 9,
                }
            ),
        ),
        "Story_TwoEggs.Pip: Somebody who lives elsewhere takes part only in what a visit agreed on",
    ),
    "an event that names our own by id": Case(
        # S5. What means something in one save only can't be what both agree on.
        lambda c: (
            c.edit("schema/core/world.ttl", "life:Act life:Experience ) ] ;", "life:Act life:Experience life:SharedEvent ) ] ;"),
            c.edit(
                "shapes/family/family.ttl",
                "    sh:property life:EventNumberField ;",
                "    sh:property life:EventNumberField , life:ParticipantsField ;",
            ),
        ),
        "VisitEvent.shares.participants.doer names a Someone by its id, but the other world has none: use its key or its side",
    ),
    "a visit that skips something": Case(
        told_as("friend", lambda told: event(told, 2).update(eventNumber=3)),
        "alder-7c+birch-19 has an event 3 in ThisWorld, but event 2 never gets there, so it is never played",
    ),
    "playing in a visit there never was": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][2]["payload"].update(visitKey="x")),
        "is part of x, but no such visit ever begins here",
    ),
    "one event told in two ways": Case(
        told_as("friend", lambda told: told["Story"]["inputs"].append(again(told, 1, shares={**event(told, 1), "lastedSeconds": 30}))),
        "but both are the one event alder-7c+birch-19 1, and that is the same for everybody",
    ),
    "one event told differently in each world": Case(
        told_as("lost-connection", lambda told: told["BramblesWorld"]["visits"][0]["events"][0].update(doneBy="Second")),
        "but both are the one event alder-c0+birch-77 1",
    ),
    "a visit in which both are the first": Case(
        told_as("lost-connection", lambda told: told["BramblesWorld"]["visits"][0].update(ourSide="First")),
        "says our pet is the First of alder-c0+birch-77, but the other world says so of its own",
    ),
    "an event that was played before it was known": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"]["visits"][0]["events"][0].update(eventNumber=9)),
        "PipsWorld.visits[0] has played 1 events, but there is no event 1 among them",
    ),
    "two events of one number": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"]["visits"][0]["events"].append(saved_event(told))),
        "PipsWorld.visits[0] has two events with the number 1",
    ),
    "something played in no visit in particular": Case(
        # S6. A world that is saved in the middle must know what to go on with.
        told_as("lost-connection", lambda told: (playing(told), told["PipsWorld"]["playing"].pop("eventNumber"))),
        "What is played in a visit says which visit it is of and which event of that",
    ),
    "something played that wasn't agreed on": Case(
        told_as("lost-connection", lambda told: playing(told, participants={"doer": "life:BrambleAbroad", "other": "life:Pip"})),
        "PipsWorld.playing isn't what the two agreed on as event 1",
    ),
    "an event played before its turn": Case(
        told_as(
            "lost-connection",
            lambda told: (told["PipsWorld"]["visits"][0]["events"].append(saved_event(told, eventNumber=2)), playing(told, eventNumber=2)),
        ),
        "PipsWorld.playing plays event 2, but the last that was begun is 1",
    ),
    "something played in a visit nobody knows": Case(
        told_as("lost-connection", lambda told: playing(told, visitKey="x")), "is played in x, but this world knows no such visit"
    ),
    "the same visit with somebody else": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][4]["payload"].update(visitKey="alder-7c+birch-19")),
        "again with something else, but no two visits have one key",
    ),
    "goodbye to nobody": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][3]["payload"].update(endsVisit="x")), "ends x, but there was no such visit"
    ),
    "a no that took ten minutes": Case(
        told_as("friend", lambda told: event(told, 1).update(outcome="Declined")), "only what never started lasted none"
    ),
    "cuddling a guest": Case(
        told_as("friend", lambda told: event(told, 1).update(played="life:Action_SnuggleUp")),
        "speaks of Action_SnuggleUp with Doer Pip (Creature), Other Bramble (Guest), but that can never be done",
    ),
    "seeing what never shows": Case(
        told_as("friend", lambda told: looks(told)["seenLevels"][0].update(quantity="life:State_Energy")),
        "shows State_Energy, but that never shows in anybody: only a trait or a visible state can be told of a guest",
    ),
    "seeing how a room is in a guest": Case(
        lambda c: (
            c.set("State_Openness", visible=True, playerSees="A draft moves the curtains."),
            c.retell("friend", lambda told: looks(told)["seenLevels"][0].update(quantity="life:State_Openness")),
        ),
        "shows State_Openness, but that never shows in anybody",
    ),
    "a guest who won't say where it is from": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][0]["payload"]["introduces"]["lineages"][0].update(key="other")),
        "introduces birch/1/5, but its lineages leave out where that comes from",
    ),
    "a guest with one parent": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][0]["payload"]["introduces"]["lineages"][0].update(firstParentKey="a")),
        "Nobody has only one parent, and a founder has none",
    ),
    "a wish about another visit": Case(
        told_as("stranger", lambda told: told["Story"]["inputs"][5]["payload"].update(inVisit="alder-31+birch-08")),
        "is about Pip and Stranger, but they didn't meet in alder-31+birch-08",
    ),
    "a wish without a visit": Case(
        told_as("stranger", lambda told: told["Story"]["inputs"][5]["payload"].pop("inVisit")),
        "is about no visit, but Pairing_Friends is for those who meet in a Visit",
    ),
    "seeing a warning nobody has": Case(
        told_as("touch", lambda told: told["Story"]["inputs"][1].update(payload=saw("alder/1/5", "Cold", 9))),
        "says alder/1/5 has had Illness_Cold since 9, but nobody in ThisWorld has, or gets it then",
    ),
    "a warning from a forecast that came out otherwise": Case(
        # Astra S6. It was starvation that was foretold for that second, and hypothermia that set in, with the same serial.
        told_as(
            "touch",
            lambda told: (
                told["Pip"].update(key="alder/1/5", ailments=[ailment(7, "Hypothermia", onsetSecond=50)]),
                told["Story"]["inputs"][1].update(payload=saw("alder/1/5", "Starvation", 50)),
            ),
        ),
        "says alder/1/5 has had Illness_Starvation since 50, but nobody in ThisWorld has",
    ),
    "a warning that is seen before anything is wrong": Case(
        told_as("touch", lambda told: (wounded_on_the_way(told), told["Story"]["inputs"][-1].update(second=185000))),
        "is sent at 185000, but a warning of what only sets in at 190000 counts for nothing",
    ),
    "two ailments nobody could tell apart": Case(
        told_as("touch", lambda told: told["Pip"].update(ailments=[ailment(7), ailment(8)])),
        "Pip.ailments has two records with the same illness and onsetSecond",
    ),
    "an ailment that sets in too early": Case(
        told_as("touch", lambda told: told["Story"].update(onsets=[onset(onsetSecond=5)])), "but only what comes after the story begins"
    ),
    "a first time that comes twice": Case(
        told_as("touch", lambda told: told["Story"].update(onsets=[onset(), onset(onsetSecond=195000)])),
        "says twice when Pip first gets Illness_Cold",
    ),
    "seeing the warning of another history": Case(
        # Somebody else was ill then, with the same.
        lambda c: c.edit(
            "samples/directions/crowding/stories/crowded-home.jsonld",
            '"seenOn": "alder/1/5"',
            '"seenOn": "alder/1/7"',
        ),
        "says alder/1/7 has had Illness_Wounds since 2588400, but nobody in ThisWorld has",
        direction="crowding",
    ),
    "an ailment that never sets in": Case(
        told_as("touch", lambda told: told["Story"].update(onsets=[onset(illness="life:Illness_Nope")])), "Story_Touch.onsets[0].illness"
    ),
    "an ailment it has already": Case(
        told_as("touch", lambda told: (told["Pip"].update(ailments=[ailment(7)]), told["Story"].update(onsets=[onset()]))),
        "says Pip gets Illness_Cold, but it has that as the story begins",
    ),
    "a partner that is a blanket": Case(
        told_as("touch", lambda told: told["Pip"]["impressions"].update(cue="life:ThingKind_Blanket")), "Only somebody can be a partner"
    ),
    "a partner of whoever watched": Case(
        told_as("touch", lambda told: told["Pip"]["impressions"].update(how="Watched")), "nobody is the partner of whoever only watches"
    ),
}


def both_here(told: dict[str, dict]) -> None:
    """The other parent of the warm egg lives in the same home."""
    told["Bramble"] = {**told["Pip"], "@id": "life:Bramble", "key": "alder/1/9"}


def ball(told: dict[str, dict], world: int = 0) -> dict:
    """The input that brings Pip's ball to the visit, in Pip's world or in Bramble's."""
    return asked(told, world)[1]


def chase(told: dict[str, dict], world: int = 0) -> dict:
    """What the two agreed on the first time they chased it."""
    return asked(told, world)[2]["payload"]["shares"]


def in_both(change: Callable[[dict[str, dict], int], object]) -> Callable[[Copy], object]:
    """Changes the story of the shared ball in both worlds alike."""
    return told_as("shared-ball", lambda told: [change(told, world) for world in (0, 1)])


def is_a_lamp(brought: dict) -> None:
    brought.pop("seenLevels")
    brought.update(broughtKind="life:ThingKind_Lamp")


def shared_before(told: dict[str, dict]) -> None:
    """The visit is over as the story begins, and the last chase is still to be played. Bramble's world knows the ball from it."""
    fields = {"serial": 40, "commonRules": 1, "theirBranch": "1", "startSecond": 5, "endedSecond": 1900, "eventsPlayed": 1}
    for world, (name, pet, guest, room, own, their) in enumerate(
        (
            ("PipsWorld", "Pip", "B", "PipsClearing", "alder", "birch"),
            ("BramblesWorld", "Bramble", "P", "BramblesClearing", "birch", "alder"),
        )
    ):
        inputs = asked(told, world)
        thing = {"bringsAlong": inputs[1]["payload"]["bringsAlong"], "takenFor": ["life:Ball", "life:OldBall"][world]}
        told[guest] = {"@id": f"life:{guest}", "@type": "Outsider", "key": f"{their}/1/5"}
        told["Story"]["worlds"][world]["holds"].append(f"life:{guest}")
        told[name]["visits"] = [
            {
                **fields,
                "visitKey": "alder-b4+birch-2d",
                "ourPet": f"life:{pet}",
                "guest": f"life:{guest}",
                "ourSide": ["First", "Second"][world],
                "ourHomeKey": f"{own}/1/2",
                "theirWorldKey": their,
                "theirHomeKey": f"{their}/1/2",
                "happensIn": f"life:{room}",
                "events": [given["payload"]["shares"] for given in inputs[2:4]],
                "thingsBrought": [thing],
            }
        ]
        told["Story"]["worlds"][world].pop("inputs")
    told["OldBall"] = {"@id": "life:OldBall", "@type": "ThingAbroad", "thingKind": "life:ThingKind_Ball"}
    told["Story"]["worlds"][1]["holds"].append("life:OldBall")
    told["Story"].pop("arrivals")
    told["Story"].pop("mustNever")
    told["Story"]["must"] = told["Story"]["must"][2:]


SHARED = {
    "playing with what nobody brought": Case(
        in_both(lambda told, world: chase(told, world).update(withThing=2)),
        "is done with thing 2 of alder-b4+birch-2d, but nobody ever brings that",
    ),
    "a chase after nothing": Case(
        in_both(lambda told, world: chase(told, world).pop("withThing")),
        "has them do Action_ChaseTogether, which takes a Thing, but nothing says",
    ),
    "a romp with a ball": Case(
        in_both(lambda told, world: chase(told, world).update(played="life:Action_Romp")), "has them do Action_Romp, which takes no Thing"
    ),
    "chasing what doesn't roll": Case(
        in_both(lambda told, world: is_a_lamp(ball(told, world)["payload"]["bringsAlong"])),
        "speaks of Action_ChaseTogether with Other Bramble (Creature), Thing PipsBall (ThingKind_Lamp), but that can never be done",
    ),
    "a ball that is another in each world": Case(
        told_as("shared-ball", lambda told: ball(told)["payload"]["bringsAlong"].pop("seenLevels")),
        "but both are the one thing alder-b4+birch-2d 1, and that is the same for everybody",
    ),
    "a ball that each says is the other's": Case(
        told_as("shared-ball", lambda told: ball(told)["payload"].pop("ourThing")),
        "says that thing 1 is ours, but nothing says which thing it is",
    ),
    "a friend's ball that is ours": Case(
        # Then both worlds would have it, and one of them a ball too many.
        in_both(lambda told, world: ball(told, world)["payload"]["bringsAlong"].update(broughtBySide="Second")),
        "says that thing 1 is the friend's, but Ball is a thing of ours",
    ),
    "a ball that is really a box": Case(
        told_as(
            "shared-ball", lambda told: (told["Ball"].pop("stateLevels"), told["Ball"].update(thingKind="life:ThingKind_CardboardBox"))
        ),
        "says that Ball is a ThingKind_Ball, but it is a ThingKind_CardboardBox",
    ),
    "a ball that sweetens the visit": Case(
        in_both(
            lambda told, world: ball(told, world)["payload"]["bringsAlong"].update(
                seenLevels=[{"quantity": "life:State_Sweetness", "level": 1}]
            )
        ),
        "shows State_Sweetness, but that never shows in any thing: only a visible state can be told of one that is brought",
    ),
    "a ball that looks tired": Case(
        in_both(
            lambda told, world: ball(told, world)["payload"]["bringsAlong"].update(
                seenLevels=[{"quantity": "life:State_Tiredness", "level": 1}]
            )
        ),
        "shows State_Tiredness, but that never shows in any thing",
    ),
    "a ball that crosses by its id": Case(
        lambda c: (
            c.edit(
                "schema/family/visits.ttl",
                "rdfs:domain life:ThingBrought ;",
                "rdfs:domain [ a owl:Class ; owl:unionOf ( life:ThingBrought life:VisitThing ) ] ;",
            ),
            c.edit(
                "shapes/family/family.ttl",
                "    sh:property [ sh:path life:broughtKind ;",
                "    sh:property [ sh:path life:ourThing ; sh:class life:Thing ; sh:maxCount 1 ] ;\n"
                "    sh:property [ sh:path life:broughtKind ;",
            ),
        ),
        "ThingBrought.bringsAlong.ourThing names a Thing by its id, but the other world has none",
    ),
    "pushing a friend's ball about at home": Case(
        told_as("shared-ball", lambda told: told["Story"]["must"].extend(told["Story"].pop("mustNever"))),
        "can never be so: PipsBall is a thing of another world, and takes part only in what two do in a visit",
    ),
    "a caretaker with a friend's ball": Case(
        told_as("shared-ball", lambda told: (shared_before(told), pushes(told, "life:OldBall"))),
        "What was brought from another world takes part only in what a visit agreed on. Nothing done here can use it",
    ),
    "a friend's ball in the room": Case(
        told_as(
            "shared-ball", lambda told: (shared_before(told), told["OldBall"].update(whereabouts={"inPlace": "life:BramblesClearing"}))
        ),
        "OldBall.whereabouts is nothing a ThingAbroad has",
    ),
    "something inside a friend's ball": Case(
        told_as("shared-ball", lambda told: (shared_before(told), told["Bramble"].update(whereabouts={"insideThing": "life:OldBall"}))),
        "whereabouts.insideThing",
    ),
    "a friend's ball that nobody brought": Case(
        told_as("shared-ball", lambda told: (shared_before(told), told["BramblesWorld"]["visits"][0].pop("thingsBrought"))),
        "OldBall is a thing of another world, but it was brought to no visit here",
    ),
    "a guest's ball that is a thing of ours": Case(
        told_as(
            "shared-ball",
            lambda told: (
                shared_before(told),
                told.update(Mine={**told["Ball"], "@id": "life:Mine", "whereabouts": {"inPlace": "life:BramblesClearing"}}),
                told["Story"]["worlds"][1]["holds"].append("life:Mine"),
                told["BramblesWorld"]["visits"][0]["thingsBrought"][0].update(takenFor="life:Mine"),
            ),
        ),
        "says that thing 1 is the friend's, but Mine is a thing of ours",
    ),
}


def pushes(told: dict[str, dict], thing: str) -> None:
    """Bramble is busy with something at home."""
    people = {"doer": "life:Bramble", "thing": thing}
    told["Bramble"]["currentActivity"] = {
        "serial": 9,
        "action": "life:Action_Push",
        "participants": people,
        "startSecond": 5,
        "endSecond": 900,
    }


WORLDS = {
    "somebody in no world": Case(
        told_as("lost-connection", lambda told: told["Story"]["worlds"][0]["holds"].pop()), "BrambleAbroad is in none of the story's worlds"
    ),
    "somebody in two worlds": Case(
        told_as("lost-connection", lambda told: told["Story"]["worlds"][1]["holds"].append("life:Pip")), "Pip is in two worlds"
    ),
    "somebody known by name in another world": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"]["visits"][0].update(guest="life:PipAbroad")),
        "PipsWorld.visits[0].guest names PipAbroad, who is in another world",
    ),
    "something asked of nobody in particular": Case(
        told_as("lost-connection", lambda told: told["Story"].update(inputs=[asked(told).pop(0)])),
        "has inputs of its own, but it is told in several",
    ),
    "a wish that got lost on the way": Case(
        told_as("lost-connection", lambda told: told["Story"]["worlds"][0].update(loses=[asked(told)[3]])),
        "only what another phone sends can",
    ),
    "an update before the start": Case(
        told_as("lost-connection", lambda told: told["Story"]["worlds"][0]["updates"][0].update(second=5)),
        "PipsWorld is updated at 5, before it begins",
    ),
    "a stranger taken for a friend": Case(
        told_as("stranger", lambda told: told["Story"]["must"].append(told["Story"]["mustNever"].pop(0))),
        "can't be so: stranger-visits introduces cedar/1/5, and Bramble is birch/1/5",
    ),
    "a friend taken for a stranger": Case(
        told_as("friend", lambda told: told["Story"].update(mustNever=[told["Story"]["must"].pop(0)])),
        "second-visit introduces birch/1/5, and Bramble is",
    ),
    "an egg of two who never played": Case(
        told_as("stranger", lambda told: told["Story"]["must"].append(told["Story"]["mustNever"].pop(1))),
        "must[1] can never be so: alder/1/5 and cedar/1/5 never finish any of what Pairing_Friends asks for together: Action_Romp",
    ),
    "a place for an egg of two who never played": Case(
        told_as("stranger", lambda told: told["Story"]["must"].append(told["Story"]["mustNever"].pop())),
        "must[1] can never be so: alder/1/5 and cedar/1/5 never finish any of what Pairing_Friends asks for",
    ),
    "a refusal that comes from nowhere": Case(
        # S11. Then the story itself says no, whatever the pets came to expect.
        told_as(
            "one-sided",
            lambda told: asked(told).insert(
                -1, {"inputId": "they-say-no", "second": 2598010, "sequence": 1, "payload": {"refuses": "alder/1/2/a3"}}
            ),
        ),
        "hands in the refusal that Story_OneSided.mustNever[2] is meant to show",
    ),
    "a founder with a wing": Case(
        told_as("wing", lambda told: told["Story"]["must"][0]["inSomeWorld"][0].update(individual="life:Fern")),
        "can never be so: Circumstance_BroadWinged is beyondFounders, and Fern is one",
    ),
    "a surface of parts that can't join": Case(
        told_as("wing", lambda told: [one["blocks"][0].update(sprouts=one["blocks"][0]["sprouts"][:1]) for one in wing_of(told)]),
        "must[0].inSomeWorld[1] can never be so: Block_Back bud of GreatGrandchild has no neighbor that it could join with",
    ),
    "a part nothing grows into": Case(
        told_as("wing", lambda told: told["Story"]["must"][0]["inSomeWorld"][1].update(address="horn")),
        "speaks of Block_Back horn, but nothing GreatGrandchild has grows such a part",
    ),
    "a child as old as its parent": Case(
        told_as("two-eggs", lambda told: told["WarmEgg"].update(beganSecond=0)),
        "WarmEgg began at 0, but its parent Pip hadn't hatched by then",
    ),
    "both eggs in one home": Case(
        told_as("two-eggs", lambda told: told["CoolEgg"].update(geneticOrigin=told["WarmEgg"]["geneticOrigin"])),
        "WarmEgg and CoolEgg are of one conception and both came to ThisWorld, but the friend's home gets the other egg (rule: Game 8)",
        "check_pets_pair_with_friends",
    ),
    "a pairing with kin": Case(
        everywhere(related_by_birth),
        "is about alder/1/5 and birch/1/5 as parents, but they are close relatives (rule: Game 9)",
        "check_pets_never_pair_with_kin",
    ),
    "a pairing with nobody knows whom": Case(
        everywhere(lambda p: p["secondSide"]["lineages"][0].pop("foundedIn")), "too little of their ancestry is known to rule out kin"
    ),
    "a pairing with somebody disputed": Case(
        # B4. That two histories contradict each other was found out long ago, and is told along with the rest.
        everywhere(lambda p: p["secondSide"]["lineages"][0].update(disputed=True)),
        "too little of their ancestry is known to rule out kin",
    ),
    "a wish for an egg with somebody disputed": Case(
        # The same from what a save says, with nothing in the story that would tell it again.
        lambda c: _wish_with(c, disputed=True),
        "must[1] is about alder/1/5 and birch/1/5 as parents, but too little of their ancestry is known to rule out kin (rule: Game 9)",
        direction="hard-limit",
    ),
    "an egg of two in one home": Case(
        told_as("two-eggs", both_here),
        "WarmEgg.descent is about two parents of whom Pip and Bramble both live here, but an egg comes only from",
    ),
    "an egg of two strangers": Case(
        told_as("two-eggs", lambda told: told.update(Pip={"@id": "life:Pip", "@type": "Outsider", "key": "x"})),
        "of whom neither lives here",
    ),
    "a place kept for nobody": Case(
        told_as("friend", lambda told: told["Story"]["must"].append({"offerKey": "x", "keptBy": "life:Wilds", "atSecond": BEGINS + DAY})),
        "must[2] can never be so: nobody there says yes to x by then, and Wilds keeps no place for that",
    ),
    "a child for the other home": Case(
        told_as("lost-connection", lambda told: told["Story"]["must"][3].update(childKey=f"{BOTH}/child/2")),
        f"must[3] can never be so: nothing agreed on gives PipsWilds the child {BOTH}/child/2",
    ),
    "kin by wishing": Case(
        told_as("two-eggs", lambda told: told["Story"]["must"].append(related("Pip", "Bramble"))),
        "can't be so: by where they come from, Pip and Bramble aren't close relatives",
    ),
    "kin that deny it": Case(
        told_as("two-eggs", lambda told: told["Story"]["mustNever"].append(related("WarmEgg", "Pip"))),
        "WarmEgg and Pip are close relatives",
    ),
    "a gene it never had": Case(
        told_as("wing", lambda told: told["Story"]["must"].append({"individual": "life:GreatGrandchild", "carries": "Gene_Whistling"})),
        "can never be so: nothing GreatGrandchild inherited is called Gene_Whistling",
    ),
    "a guest that moves in": Case(
        told_as(
            "two-eggs",
            lambda told: told["Story"]["must"].append({"individual": "life:Bramble", "livesIn": "life:Wilds", "atSecond": BEGINS + 9}),
        ),
        "is about Bramble living in Wilds, but only somebody of the same world can",
    ),
    "living where it has lived all along": Case(
        told_as(
            "two-eggs", lambda told: told["Story"]["must"].append({"individual": "life:Pip", "livesIn": "life:Wilds", "atSecond": BEGINS})
        ),
        "only says where Pip is as the story begins, so it shows nothing",
    ),
    "a visitor who was a goodbye": Case(
        told_as("friend", lambda told: told["Story"]["must"][0].update(broughtBy="first-goodbye")),
        "speaks of first-goodbye, which introduces nobody",
    ),
    "a wish for an egg nobody asked for": Case(
        told_as(
            "friend",
            lambda told: told["Story"]["must"].append({"individual": "life:Pip", "pairedWith": "life:Bramble", "bySecond": BEGINS + DAY}),
        ),
        "must[2] can never be so: nobody ever asks for it",
    ),
}


BROKEN: dict[str, Case] = {**PAIRING, **VISITING, **HOMES, **SAVED, **MINDS, **HELD, **AGREED, **VISITS, **SHARED, **WORLDS}


@pytest.mark.parametrize("case", BROKEN.values(), ids=BROKEN.keys())
def test_the_build_catches(life: Copy, case: Case) -> None:
    case.check(life)


# ---- What must stay allowed ----


def sibling(told: dict[str, dict], cls: str, name: str, key: str) -> None:
    """One more child of Pip and Bramble."""
    egg = {**told["WarmEgg"], "@id": f"life:{name}", "key": key, "geneticOrigin": f"{key}/origin", "hatchedSecond": BEGINS}
    if cls == "Outsider":
        egg = {field: egg[field] for field in ("@id", "key", "geneticOrigin", "descent")}
    told[name] = {**egg, "@type": cls}


def related(one: str, other: str) -> dict:
    return {"individual": f"life:{one}", "relatedTo": f"life:{other}", "pairedBy": "life:Pairing_Friends"}


def family_reunion(told: dict[str, dict]) -> None:
    """Story 5 of the specification: siblings raised apart are kin, and so are a founder and its own grown child."""
    sibling(told, "Outsider", "RaisedAway", "far/1")
    told["Story"]["must"] += [related("WarmEgg", "RaisedAway"), related("Pip", "WarmEgg")]
    told["Story"]["mustNever"] += [related("Pip", "Bramble"), related("WarmEgg", "CoolEgg")]


def two_that_glide(told: dict[str, dict]) -> None:
    """Story 9: bodies that grew differently both glide, and a bump goes one way for good."""
    told["Box"] = {
        "@id": "life:Box",
        "@type": "Thing",
        "thingKind": "life:ThingKind_CardboardBox",
        "whereabouts": {"inPlace": "life:Clearing"},
    }
    gliding = [
        {
            "takesPlace": "life:Action_Glide",
            "endingAs": "Completed",
            "fromSecond": 62 * DAY,
            "bySecond": 81 * DAY,
            "involving": {"doer": f"life:{name}"},
        }
        for name in ("GreatGrandchild", "FernsGrandchild")
    ]
    settled = {"bodyOf": "life:GreatGrandchild", "block": "life:Block_Back", "address": "bud", "onSide": "Original", "partIs": "Committed"}
    told["Story"]["must"] = [{"inSomeWorld": gliding}, {**settled, "atSecond": 81 * DAY}]


def another_policy(told: dict[str, dict]) -> None:
    """Story 12: the policy changes in the middle of a pairing, and the egg comes all the same."""
    change = {"toHome": "life:PipsWilds", "newPolicy": "life:HomePolicy_Family"}
    asked(told).append({"inputId": "strict", "second": BEGINS + DAY, "sequence": 9, "payload": change})


def a_gene_from_the_future(told: dict[str, dict]) -> None:
    """Story 13: what one phone doesn't know survives the round trip."""
    for pairing in pairings(told):
        whistling(pairing, inherited=1)
    told["Story"]["must"].append({"individual": "life:PipsEgg", "carries": "Gene_Whistling"})


def second_way(c: Copy) -> None:
    """Another way of pairing beside the first, that gives twins and asks for more."""
    asks = [{"quantity": "life:State_Stress", "below": 0.5}, {"quantity": "life:State_Stress", "of": "Other", "below": 0.5}]
    fields = {"meetIn": "Visit", "play": "life:Action_Romp", "liking": LIKING, "alsoWhen": asks, "notWithin": 1, "offspring": "Twins"}
    c.add("Pairing_Calm", "PairingDefinition", **fields)


HONEST = {
    "a limit on those that have hatched": policy(includes="Hatched"),
    "a limit on heads for each room": lambda c: (
        c.add("Reading_Heads", "ReadingDefinition", **household()),
        c.add("Reading_Rooms", "ReadingDefinition", reckonedFrom={"includes": "Places", "within": "Home"}, fullAt=4),
        c.add(
            "Reading_HeadsEach",
            "ReadingDefinition",
            reckonedFrom={"portion": "life:Reading_Heads", "over": "life:Reading_Rooms", "whenNone": 9},
            fullAt=9,
        ),
        c.set("HomePolicy_Family", admitWhen=[{"quantity": "life:Reading_HeadsEach", "atMost": 2}]),
        c.remove("Reading_Household"),
    ),
    "a home for one": policy({"quantity": "life:Reading_Household", "atMost": 1}),
    "a second way to pair, with twins": second_way,
    "relatives that count for longer": lambda c: c.set("Pairing_Friends", notWithin=9),
    "a hand only those who know it trust": lambda c: c.set(
        "Influence_TrustedTouchOnStress",
        scaledBy=[{"expects": "life:Dimension_Comforting", "about": "Doer", "side": "Good", "firsthand": True}],
    ),
    "the old learn more slowly": lambda c: c.set("Dimension_Nourishing", scaledBy=[{"quantity": "life:Reading_Age", "inverted": True}]),
    "the cold learn nothing": lambda c: c.set("Dimension_Nourishing", scaledBy=[{"quantity": "life:State_Warmth", "curve": "Steep"}]),
    "a liking that is nearly certain": lambda c: c.set("Pairing_Friends", liking={**LIKING, "atLeast": 0.999}),
    "blows that hardly hurt": lambda c: c.set("Influence_BlowOnInjury", strength=0.0001),
    "a dressing that hardly works": lambda c: c.set("Influence_WoundCareOnInjury", strength=-0.0001),
    "a species whose founders carry nothing": lambda c: c.add("Species_Moss", "SpeciesDefinition"),
    "wounds that never kill": lambda c: c.set(
        "Illness_Wounds", fatalAfterHours=None, rescueHours=None, relievedBy="life:Action_DressWounds"
    ),
    "a rescue that calms whoever looks on": lambda c: c.set("Action_DressWounds", emits=[*dressing(), also("Signal_Cover", "Bystanders")]),
    # Stories the vocabulary must be able to tell though none is written
    "relatives who have never met": told_as("two-eggs", family_reunion),
    "two bodies that both glide": told_as("wing", two_that_glide),
    "a wish, an offer and giving up": told_as("lost-connection", offers_first),
    "a policy that changes meanwhile": told_as("lost-connection", another_policy),
    "a gene one phone doesn't know": told_as("lost-connection", a_gene_from_the_future),
    "a gene that came with newer rules": lambda c: c.set("Gene_SweetTooth", knownSince=2),
    "a wild egg that dies": told_as("two-eggs", lambda told: told["CoolEgg"].update(isPet=False, ailments=ailment(7, onsetSecond=BEGINS))),
    "a wild child of two that live here": told_as("two-eggs", lambda told: [both_here(told), told["WarmEgg"].update(isPet=False)]),
    "a copy of one's own pet, met on a visit": told_as(
        "friend",
        lambda told: (
            told["Pip"].update(key="birch/1/5"),
            [
                given["payload"].update(theirWorldKey="alder", theirBranch="2")
                for given in told["Story"]["inputs"]
                if "introduces" in given["payload"]
            ],
        ),
    ),
    "a copy of one's own world that comes by later": told_as("lost-connection", a_copy_comes_by),
    "a friend whose copied world came by too": told_as("two-eggs", lambda told: visited(told, "birch", "alder")),
    # What gets here twice, late or out of order
    "an event and a visit that are told again": told_as("friend", told_once_more),
    "the very same yes with the very same id": told_as("lost-connection", lambda told: asked(told)[2].update(inputId="their-yes-again")),
    "an event that arrives after the goodbye": told_as("friend", lambda told: told["Story"]["inputs"][2].update(second=BEGINS + 1900)),
    "an event that overtakes the one before it": told_as(
        "friend",
        lambda told: (told["Story"]["inputs"][2].update(second=BEGINS + 100), told["Story"]["inputs"][1].update(second=BEGINS + 110)),
    ),
    "an event that overtakes its visit": told_as("friend", lambda told: told["Story"]["inputs"][1].update(second=BEGINS + 5)),
    "an event that waits, and one that is played": told_as(
        "lost-connection",
        lambda told: (playing(told), told["PipsWorld"]["visits"][0]["events"].append(saved_event(told, eventNumber=2))),
    ),
    "an event that waits for one that got lost": told_as(
        "lost-connection", lambda told: told["PipsWorld"]["visits"][0]["events"].append(saved_event(told, eventNumber=3))
    ),
    "a ball that overtakes its visit, and a chase that overtakes the ball": in_both(
        lambda told, world: (ball(told, world).update(second=asked(told, world)[0]["second"] - 5), asked(told, world)[2].update(sequence=0))
    ),
    "a ball that is told of twice": in_both(
        lambda told, world: asked(told, world).append({**ball(told, world), "inputId": "again", "second": ball(told, world)["second"] + 9})
    ),
    "a ball that got lost on the way": told_as(
        "shared-ball",
        lambda told: (
            told["Story"]["worlds"][1].update(loses=[asked(told, 1).pop(1)]),
            [told["Story"].pop(name) for name in ("arrivals", "mustNever")],
            told["Story"]["must"].pop(1),
        ),
    ),
    "a visit that is over, with a ball that is remembered": told_as("shared-ball", shared_before),
    "a friend's ball that is remembered": told_as(
        "shared-ball",
        lambda told: (
            shared_before(told),
            told["Bramble"].update(
                impressions=[
                    {
                        **dict.fromkeys(("goodLasting", "badFading", "badLasting"), 0),
                        "cue": "life:OldBall",
                        "dimension": "life:Dimension_Fun",
                        "how": "Lived",
                        "asPartner": False,
                        "goodFading": 1,
                        "lastSecond": 1900,
                    }
                ]
            ),
        ),
    ),
    "a chase that is being played": told_as(
        "shared-ball",
        lambda told: (
            shared_before(told),
            told["BramblesWorld"].update(
                playing={
                    "serial": 90,
                    "action": "life:Action_ChaseTogether",
                    "participants": {"doer": "life:P", "other": "life:Bramble", "thing": "life:OldBall"},
                    "startSecond": 5183900,
                    "endSecond": 5184500,
                    "visitKey": "alder-b4+birch-2d",
                    "eventNumber": 1,
                }
            ),
        ),
    ),
    "children from an earlier visit": told_as("lost-connection", children_before),
    "a yes to something given up long ago": told_as("lost-connection", an_old_yes),
    "a yes that comes back after a refusal": told_as(
        # A restored copy of the other home knew nothing of it and said no. The one that did now says yes.
        "restored-phone",
        lambda told: told["BramblesWorld"]["settled"].append({"offerKey": THEIRS, "became": "Refused", "second": 5}),
    ),
    "a yes to an offer that ended, with our own seal": told_as(
        # It was approved after all, by a phone that broke afterwards.
        "lost-connection",
        lambda told: (only_offered(told), yes_from_both(told)),
    ),
    "a yes to an open offer": told_as("lost-connection", lambda told: only_offered(told, ends=False)),
    "an egg that waits for room": told_as("lost-connection", lambda told: settle(told, "Final")),
    "an egg whose place was given back for a no that was wrong": told_as("lost-connection", lambda told: settle(told, "Refused")),
    "both agreed, and one gave it up": told_as(
        "lost-connection", lambda told: (settle(told, "Final", "Withdrawn"), told["Story"]["must"].pop())
    ),
    "giving up what is final already": told_as("lost-connection", lambda told: gives_up(told, 4406410)),
    "a no about an offer that this phone has forgotten": told_as("restored-phone", lambda told: gives_up(told, BEGINS + 70, "refuses")),
    "an egg of a second try, and then of one that was refused before": told_as(
        # Another phone of the friend's had said no to the first.
        "lost-connection",
        lambda told: (
            told["PipsWorld"]["pairings"].insert(0, other_try(told, "alder/1/2/a0", "birch/1/2/b0", "earlier")),
            told["PipsWorld"].update(
                settled=[
                    {"offerKey": key, "became": became, "second": 5, **({"seal": "s"} if became == "Final" else {})}
                    for key, became in (("alder/1/2/a0", "Refused"), ("alder/1/2/a0", "Final"), (OURS, "Final"))
                ]
            ),
        ),
    ),
    "two phones that draw the same": lambda c: _both_draw_the_same(c),
    "an ailment that sets in on the way": told_as("touch", wounded_on_the_way),
    "a world that begins with its founder": founded_anew,
    # What was agreed on before the rules changed, or before more was known
    "siblings of a time before twins": lambda c: c.set("Pairing_Friends", offspring="Twins"),
    "cousins of a time when that was allowed": everywhere(cousins),
    "a parent whose ancestry is disputed later": told_as("lost-connection", learned_later),
    "a parent somebody contradicted since": told_as(
        "restored-phone", lambda told: told["PipAbroad"].update(disputed=True, descent={"foundedIn": "alder"})
    ),
    "a pet with portraits, a name and memories": told_as(
        "touch",
        lambda told: told["Pip"].update(
            petName="Pip",
            portraits=[{"occasion": "Hatches", "ageSeconds": 0, "looks": looked_like(State_Stress=0.3, Trait_Curiosity=0.6)}],
            sharedExperiences=[
                {
                    "serial": 40,
                    "event": "life:Action_Cuddle",
                    "how": "Lived",
                    "partner": "life:Owner",
                    "participants": {"doer": "life:Owner", "other": "life:Pip"},
                    "startSecond": 9000,
                    "lastedSeconds": 300,
                    "did": [
                        {"state": "life:State_Stress", "influence": "life:Influence_TouchOnStress", "amount": -0.1},
                        {"state": "life:State_Stress", "influence": "life:Influence_FearedTouchOnStress", "amount": 0.05},
                    ],
                }
            ],
        ),
    ),
    "a new home, a new place and a move": told_as(
        "time-away",
        lambda told: told["Story"]["inputs"].extend(
            {"inputId": f"i{i}", "second": 100000 + i, "sequence": 1, "payload": payload}
            for i, payload in enumerate(
                [
                    {"establishes": "life:HomeKind_Cottage"},
                    {"addsPlace": "life:PlaceKind_Garden", "toHome": "life:Wilds"},
                    {"movesCreature": "life:Pip", "location": {"inPlace": "life:Clearing"}},
                    {"names": "life:Pip", "petName": "Pip the Second"},
                ]
            )
        ),
    ),
}


@pytest.mark.parametrize("change", HONEST.values(), ids=HONEST.keys())
def test_the_build_accepts(life: Copy, change: Callable[[Copy], object]) -> None:
    change(life)
    assert life.problems() == []


# ---- The four directions ----


def test_there_is_a_direction_for_each_way_the_owner_named() -> None:
    """Four ways to keep a family to size, and two other games. Those with whole groups are in test_population.py."""
    assert DIRECTIONS == ["calm", "climates", "crowding", "hard-limit", "home-breeding", "plain"]


@pytest.mark.parametrize("name", DIRECTIONS)
def test_a_direction_is_nothing_but_data(life: Copy, name: str) -> None:
    """Rule Game 11. The very same schema, shapes and rules hold with each, and no definition in it says it is one."""
    folder = ROOT / "ontology/samples/directions" / name
    assert {path.suffix for path in folder.rglob("*") if path.is_file() and path.name != MANIFEST} <= {".jsonld"}
    o = real(name)
    assert (o.schema, o.shapes, o.rule_facts) == (real().schema, real().shapes, real().rule_facts)
    assert life.problems(direction=name) == []


def test_the_directions_differ_in_what_they_do() -> None:
    """A limit, a crowd that wears on them, homes in another climate to spread out to. The game itself has all of it, and others less."""

    def does(name: str | None) -> tuple[bool, bool, bool]:
        o = real(name)
        limited = any(home["admitWhen"] for home in o.all("HomePolicyDefinition"))
        crowded = any(i["cause"] == "Reading_Crowding" and i.name in reach(o).acting for i in o.all("InfluenceDefinition"))
        return limited, crowded, any(home.name == "HomeKind_Snow" for home in o.all("HomeKindDefinition"))

    assert {name: does(name) for name in (None, *DIRECTIONS)} == {
        None: (True, True, True),
        "calm": (True, True, True),
        "climates": (False, False, True),
        "crowding": (False, True, False),
        "hard-limit": (True, False, False),
        "home-breeding": (True, True, True),
        "plain": (False, False, False),
    }


@pytest.mark.parametrize(
    ("direction", "file", "number", "new"),
    [
        ("hard-limit", "directions/hard-limit/family", "atMost", "40"),
        ("crowding", "family", "fullAt", "0.5"),
        ("climates", "world", "level", "0.01"),
        (None, "family", "mostInWorld", "20"),
        (None, "family", "atMost", "1"),
    ],
)
def test_a_direction_can_be_retuned(life: Copy, direction: str | None, file: str, number: str, new: str) -> None:
    life.renumber(f"samples/{file}.jsonld", number, new)
    assert life.problems(direction=direction) == []


def test_what_a_direction_declares_takes_the_place_of_a_sample() -> None:
    limited = real("hard-limit")
    most = [o.entry("HomePolicy_Family")["admitWhen"][0]["atMost"] for o in (real(), limited)]
    assert most[0] > most[1] > 0 and real("plain").entry("HomePolicy_Family")["admitWhen"] == ()
    assert (
        limited.files["HomePolicy_Family"].startswith("samples/directions/")
        and limited.files["Gene_EarGrowth"] == "samples/quantities.jsonld"
    )


def rests_at(pets: int, places: int) -> float:
    """How upset a contented pet ends up being in a home, by nothing but who else lives there."""
    room = Room(real(), at_home={"Hatched": pets, "Places": places})
    pip = room.add("Pip")
    for name in ("State_Energy", "State_Company"):
        pip.levels[name] = 0.5  # neither hungry nor full, neither lonely nor in company
    crowd = real().entry("Influence_CrowdingOnStress")
    room.influences = [crowd]
    room.rest(room.now + 24 * 3600)
    return pip.levels["State_Stress"]


def test_a_crowd_brings_quarrels_and_spreading_out_ends_them() -> None:
    """A few more hardly count. Long before the most a home lets in they go for each other, and half of them in another home don't."""
    o = real()
    quarrels = o.entry("Action_Quarrel")["onlyWhen"][0]["atLeast"]
    places, most = len(o.entry("HomeKind_Wind")["opensWith"]), o.entry("HomePolicy_Family")["admitWhen"][0]["atMost"]
    upset = [rests_at(pets, places) for pets in range(1, most + 1)]
    assert upset == sorted(upset) and upset[2] < 0.3, "three get on well"
    assert upset[most // 2 - 1] < quarrels < upset[most - 2], "and before the home is full they quarrel"
    assert rests_at(most // 2, places) < 0.4, "half of them somewhere else, and there is peace"
    others = [home for home in o.all("HomeKindDefinition") if home.name != "HomeKind_Wind"]
    assert sum(home["mostInWorld"] for home in others) >= 3, "there is room to spread out"


def test_the_calm_game_has_no_illness_and_nobody_dies() -> None:
    calm = real("calm")
    assert calm.all("IllnessDefinition") == [] == calm.all("WarningSignDefinition") and calm.without.lifts == frozenset()
    assert "Story_NoEars" not in {story.name for story in read_all(calm)[0]}
    # For that direction alone
    assert len(real().all("IllnessDefinition")) == 6 and "Story_NoEars" in {story.name for story in read_all(real())[0]}


def test_the_breeding_game_lifts_two_rules_for_itself_alone(life: Copy) -> None:
    home = real("home-breeding")
    assert home.is_lifted("Game 8") and home.is_lifted("Game 9") and not home.is_lifted("Game 10")
    assert not real().is_lifted("Game 8") and lifted_rules(real()) == []
    manifest = life.root / "ontology/samples/directions/home-breeding" / MANIFEST
    manifest.write_text('{ "skips": ["life:Story_OneSided", "life:Story_Stranger"] }', encoding="utf-8")
    found = life.problems("home-breeding")
    assert {problem[-14:] for problem in found} == {"(rule: Game 8)", "(rule: Game 9)"}


LEAVES_OUT = {
    "a sample there isn't": ('{ "removes": ["life:Illness_Boredom"] }', "removes names Illness_Boredom, which is no sample"),
    "what isn't a sample": ('{ "removes": ["life:System_Dying"] }', "removes names System_Dying, which is no sample"),
    "a story nobody tells": ('{ "skips": ["life:Story_Nothing"] }', "skips names Story_Nothing, which is no story among the samples"),
    "a rule of the ontology": ('{ "lifts": ["Ontology 9"] }', "lifts names Ontology 9, which is no rule that can be lifted"),
}


@pytest.mark.parametrize(("manifest", "expected"), LEAVES_OUT.values(), ids=LEAVES_OUT.keys())
def test_a_direction_leaves_out_only_what_is_there(life: Copy, manifest: str, expected: str) -> None:
    (life.root / "ontology/samples/directions/climates" / MANIFEST).write_text(manifest, encoding="utf-8")
    assert life.problems("climates") == [f"Input: samples/directions/climates/{MANIFEST}: {expected}"]
    assert life.problems() == []


def test_a_direction_that_cannot_be_read_is_named(life: Copy) -> None:
    for manifest in ("{", '{ "adds": [] }', '{ "lifts": "Game 8" }', '{ "summary": ["No illness."] }'):
        (life.root / "ontology/samples/directions/climates" / MANIFEST).write_text(manifest, encoding="utf-8")
        with pytest.raises(OntologyError, match=f"directions/climates/{MANIFEST}: "):
            load(life.root, direction="climates")


# ---- Rules that can be lifted ----


def pair_at_home(told: dict[str, dict]) -> str:
    """Pip and Moss live together. Their player says yes for each of them, and an egg comes of that, for the home they are in. Nothing is
    agreed on beforehand. Gives the egg's key."""
    ways = {"pairedBy": "life:Pairing_Friends"}
    room = told["Pip"]["whereabouts"]["inPlace"]
    assert told["Moss"]["whereabouts"]["inPlace"] == room
    home = told[room.removeprefix("life:")]["home"]
    ours = told[home.removeprefix("life:")]["key"]
    egg = f"{ours}/a+{ours}/b/child/1"
    told["Story"].update(
        inputs=[
            {
                "inputId": f"wish-{key}",
                "second": BEGINS + 60,
                "sequence": i,
                "payload": {**ways, "pairsUp": one, "pairsWith": other, "offerKey": key},
            }
            for i, (one, other, key) in enumerate((("life:Pip", "life:Moss", f"{ours}/a"), ("life:Moss", "life:Pip", f"{ours}/b")), 1)
        ]
        + [
            {
                "inputId": "egg",
                "second": BEGINS + 61,
                "sequence": 1,
                "payload": {"claimsChild": egg, "location": {"inPlace": room}},
            }
        ],
        arrivals=[{"newcomer": "life:HomeEgg", "broughtBy": "egg"}],
    )
    told["Story"]["must"] += [
        {"individual": "life:Pip", "pairedWith": "life:Moss", "bySecond": BEGINS + 60},
        {"childKey": egg, "claimedBy": home, "bySecond": BEGINS + 61},
    ]
    return egg


def test_without_game_8_two_of_one_home_pair_by_the_same_records(life: Copy) -> None:
    life.retell("two-eggs", pair_at_home)
    life.set("Pairing_Friends", meetIn=["Visit", "Home"])
    assert [p for p in life.problems() if "(rule: Game 8)" not in p] == [] != life.problems()
    life.set("Pairing_Friends", liking=None, play=None)
    life.lift("Game8")
    assert life.problems() == []


def test_the_stories_are_held_to_game_8_too(life: Copy) -> None:
    life.retell("two-eggs", lambda told: [both_here(told)])
    found = life.problems()
    assert found and all(problem.endswith("(rule: Game 8)") for problem in found)
    life.lift("Game8")
    assert life.problems() == []


def test_without_game_9_kin_can_pair(life: Copy) -> None:
    everywhere(related_by_birth)(life)
    found = life.problems()
    assert found and all(problem.endswith("(rule: Game 9)") for problem in found)
    life.set("Pairing_Friends", notWithin=None)
    everywhere(lambda p: p["terms"].pop("notWithin"))(life)
    found = life.problems()
    assert found and all(problem.endswith("(rule: Game 9)") for problem in found)
    life.lift("Game9")
    assert life.problems() == []


def test_without_game_10_an_egg_can_fall_ill_and_die(life: Copy) -> None:
    """An egg freezes to death: an illness that can kill it, that its player sees, and an emergency that would have helped."""
    ill = {"ailments": ailment(7, "Hypothermia", onsetSecond=BEGINS, playerSawSecond=BEGINS)}
    life.retell(
        "two-eggs",
        lambda told: (
            told["CoolEgg"].update(ill, stateLevels={"life:State_Warmth": 0.05}),
            told["Story"]["must"].append({"inSomeWorld": {**told["Story"]["mustNever"].pop(), "bySecond": BEGINS + 2 * DAY}}),
        ),
    )
    life.set("Illness_Hypothermia", during="Both", fatalAfterHours=48, rescueHours=24)
    life.set("Action_HoldClose", otherIs=["Egg", "Hatched"])
    for system in ("Sickening", "Dying"):
        life.set(f"System_{system}", during="Both")
    assert life.problems() and all(problem.endswith("(rule: Game 10)") for problem in life.problems())
    life.lift("Game10")
    assert life.problems() == []
    o = load(life.root)
    can, illness = reach(o), o.entry("Illness_Hypothermia")
    # It had time: the story claims a death by two days later, and before that nothing could have killed it.
    deadline = BEGINS + 3600 * max(illness["fatalAfterHours"], illness["rescueHours"])
    assert BEGINS < deadline <= next(s for s in read_all(o)[0] if s.name == "Story_TwoEggs").entry["must"][-1]["inSomeWorld"][0]["bySecond"]
    assert any(scene.kind("Self") == "Egg" for scene in can.done["Illness_Hypothermia"])
    assert any(scene.kind("Other") == "Egg" for scene in can.done["Action_HoldClose"])


def test_without_game_12_nobody_needs_an_emergency(life: Copy) -> None:
    life.set("Action_DressWounds", emergency=None)
    assert life.problems() and all(problem.endswith("(rule: Game 12)") for problem in life.problems())
    life.lift("Game12")
    assert life.problems() == []


def test_the_build_reports_a_lifted_rule_and_what_held_it(life: Copy) -> None:
    assert lifted_rules(real()) == []
    life.lift("Game9")
    assert lifted_rules(load(life.root)) == [
        "rule Game 9 isn't in rules.ttl, so these let everything pass: check_pets_never_pair_with_kin, check_partners_are_no_kin, "
        "NoBondWithKinRule, NoCloseKinRule"
    ]


def test_only_the_rules_of_the_game_can_be_lifted(life: Copy) -> None:
    life.lift("Ontology9")
    assert any("check_samples_stay_apart enforces Ontology 9, which is not a rule" in problem for problem in life.problems())


# ---- Who is kin ----


def founder(key: str) -> Known:
    return Known(key, ())


FAMILY = {name: founder(name) for name in ("a", "b", "c", "d")}
FAMILY |= {"ab": Known("o1", ("a", "b")), "ab2": Known("o2", ("a", "b")), "cd": Known("o3", ("c", "d")), "abc": Known("o4", ("ab", "c"))}
FAMILY |= {"told-twice": Known("o7", ("a", "b"), disputed=True), "theirs": Known("o8", ("told-twice", "c"))}
FAMILY |= {"twin": Known("o1", ("a", "b")), "lost": Known("o5"), "half": Known("o6", ("lost", "d")), "old": Known("o9", ("abc", "d"))}


@pytest.mark.parametrize(
    ("one", "other", "within", "expected"),
    [
        ("a", "b", 3, APART),
        ("a", "a", 1, RELATED),  # a copy of one's own pet
        ("a", "ab", 1, RELATED),  # parent and child
        ("ab", "ab2", 1, RELATED),
        ("ab", "twin", 0, RELATED),  # one genetic origin
        ("ab", "cd", 3, APART),
        ("ab2", "abc", 1, APART),  # an aunt, for whom one generation is too short
        ("ab2", "abc", 2, RELATED),
        ("a", "old", 2, APART),
        ("a", "old", 3, RELATED),
        ("lost", "a", 1, UNKNOWN),
        ("half", "a", 1, APART),
        ("half", "a", 2, UNKNOWN),
        ("half", "cd", 2, RELATED),  # known kin is kin, whatever else isn't known
        ("nobody", "a", 1, UNKNOWN),
        ("told-twice", "d", 0, UNKNOWN),  # who is disputed is unknown in the last generation that counts too
        ("theirs", "d", 1, UNKNOWN),
        ("theirs", "d", 0, APART),  # and beyond it nobody asks
    ],
)
def test_kinship(one: str, other: str, within: int, expected: str) -> None:
    assert relation(FAMILY, one, other, within) == relation(FAMILY, other, one, within) == expected


def test_generations_count_from_the_founders() -> None:
    assert [generation(FAMILY, key) for key in ("a", "ab", "abc", "old", "half")] == [0, 1, 2, 3, float("inf")]


def test_two_histories_that_contradict_leave_it_unknown_for_good() -> None:
    told = founder("x").with_what(Known("x", ("a", "b")))
    assert told.parents is None and told.with_what(founder("x")).parents is None
    assert Known("x").with_what(founder("x")).parents == ()
    assert founder("x").with_what(Known()).parents == ()
    assert not forebears({"x": told}, "x", 0)[2] and not forebears({"x": told}, "x", 1)[2]


def test_whose_origin_is_told_in_two_ways_could_be_anyones_twin() -> None:
    """B5. X is one of A's parents, and one generation back is all that counts. A later visitor says X has the origin of one of B's."""
    x = Known("o1", ()).with_what(Known("o2"))
    known = {name: founder(name) for name in ("p", "q")} | {
        "x": x,
        "y": Known("o2", ()),
        "a": Known("oa", ("x", "p")),
        "b": Known("ob", ("y", "q")),
    }
    assert x.disputed and relation(known, "a", "b", 1) == relation(known, "b", "a", 1) == UNKNOWN


def test_a_dispute_that_was_saved_is_never_forgotten() -> None:
    """B4. The inputs that brought it about are long gone, and only the lineage is left to say so."""
    undisputed = Known("o1", ("p", "q"))
    saved = Known("o1", ("p", "q"), disputed=True)
    assert undisputed.with_what(saved).disputed and saved.with_what(undisputed).disputed
    for owner in ("Lineage", "ToldLineage"):
        assert "disputed" in real().classes[owner].fields
    assert real().classes["Lineage"].write_once


# ---- What a friend's toy is ----


def test_a_friends_ball_is_never_one_of_ours() -> None:
    """It is held by there being no way to write it: whatever can be held, moved, counted, worn or gone is a Thing, and this is none."""
    o = real()
    has = {c.name for c in o.components() if "ThingAbroad" in c.owned_by}
    assert has == {"ThingKind", "Unfamiliar"}
    ours = {f"{c.name}.{f.name}" for c in o.classes.values() for f in c.fields.values() if f.range == "Something"}
    assert ours == {"Participants.thing", "ThingInVisit.takenFor"}
    assert not any("ThingAbroad" in s["runsFor"] for s in o.systems())
    story = next(story for story in read_all(o)[0] if story.name == "Story_SharedBall")
    entities = {name: [i.entity for i in story.cast.values() if i.world == name and i.kind == "ThingKind_Ball"] for name in story.worlds}
    assert entities == {"PipsWorld": ["Thing"], "BramblesWorld": ["ThingAbroad"]}


def test_a_guest_can_play_with_ours_as_we_with_the_guest() -> None:
    """Whoever begins it, the thing gets its share, and what is learned of it counts for its kind."""
    can = reach(real())
    doers = {
        (scene.kind("Doer"), scene.kind("Other")) for scene in can.done["Action_ChaseTogether"] if scene.kind("Thing") == "ThingKind_Ball"
    }
    assert {("Creature", "Guest"), ("Guest", "Creature")} <= doers
    assert any(e.emitter == "Action_ChaseTogether" and e.scene.kind("Self") == "ThingKind_Ball" for e in can.exposures)


# ---- What the stories show ----


def test_only_the_great_grandchild_has_room_for_the_wing(life: Copy) -> None:
    """The limits the story was written under prove it for everyone in it, whatever their care."""
    life.pin()
    o = load(life.root)
    story = next(story for story in read_all(o)[0] if story.name == "Story_Wing")
    first = fewest_generations(o, o.entry("Circumstance_BroadWinged")["onlyWhen"])
    known = known_in(story, "ThisWorld")
    room = {name: generation(known, story.cast[name].key) >= first for name in ("Fern", "FernsChild", "FernsGrandchild", "GreatGrandchild")}
    assert list(room.values()) == [False, False, False, True]


def test_a_child_is_as_it_was_agreed_whoever_claims_it() -> None:
    for name, brambles in (("Story_LostConnection", "BramblesEgg"), ("Story_RestoredPhone", "BramblesChild")):
        story = next(story for story in read_all(real())[0] if story.name == name)
        pips, other = story.cast["PipsEgg"], story.cast[brambles]
        assert (pips.key, pips.sort, pips.kind, pips.world) == (f"{BOTH}/child/1", "Egg", "Species_Morrow", "PipsWorld")
        assert relation(known_in(story, "PipsWorld"), pips.key, other.key, 1) == RELATED


def test_a_pet_can_come_to_like_a_guest_only_by_what_it_lived() -> None:
    can = reach(real())
    assert ("Dimension_Fun", "Good", "firsthand Guest") in can.expected
    assert ("Dimension_Nourishing", "Good", "firsthand Guest") not in can.expected
    assert not any(e.scene.kind("Self") == "Guest" for e in can.exposures)
    assert can.range("Guest", "State_Stress") == (0.0, 1.0) and can.range("Guest", "State_Energy") is None
    assert can.range("Guest", "Trait_MuscleStrength") == (0.0, 1.0) and can.range("Guest", "Gene_MuscleGrowth") is None


def test_whoever_expects_something_of_a_guest_can_know_what_kind_it_is() -> None:
    """S10. A guest's kind is in what its home showed, and an expectation of somebody new comes from their kind."""
    o = real()
    for system in (s for s in o.systems() if "Impressions" in {*s["reads"], *s["writes"]} and "World" not in s["runsFor"]):
        assert {"CreatureKind", "LastSeen"} <= set(system["sees"]), system.name
    receiving = o.entry("System_Receiving")
    assert {"Impressions", "CreatureKind", "LastSeen"} <= {*receiving["reads"], *receiving["writes"]}
    assert not o.classes["Appearance"].fields["species"].required and "nothing is expected of them for their kind" in o.comment(
        LIFE.lastSeen
    )


# ---- Who comes to live where (B8) ----


def homes_after(story: Story, moved: str, to: str) -> dict[str, str]:
    """Where every resident would live once something has been put in a place, by what it is then inside of or held by."""
    classes = real().classes
    where = Entry(classes["Whereabouts"], LIFE.Test, {"whereabouts": Entry(classes["InPlace"], LIFE.Test, {"inPlace": to})})
    after = replace(story, cast={**story.cast, moved: replace(story.cast[moved], components={"Whereabouts": where})})
    return {i.name: home_of(after, i).name for i in after.cast.values() if i.entity == "Creature"}


def test_whoever_is_carried_along_comes_to_live_there_too() -> None:
    """The page asks a home about everyone who would live there afterwards, whatever moved them: here Fern, in a box in a crate."""
    told, problems = read_all(real("hard-limit"))
    assert problems == []
    story = next(story for story in told if story.name == "Story_FullHouse")
    assert home_of(story, story.cast["Fern"]).name == "OtherCottage"
    for moved in ("Fern", "Box", "Crate"):
        after = homes_after(story, moved, "Room")
        assert after["Fern"] == "Cottage" and list(after.values()).count("Cottage") == 5, moved
    assert homes_after(story, "EmptyBox", "Room")["Fern"] == "OtherCottage"


def test_any_number_can_be_saved_at_once() -> None:
    """An emergency uses nothing there is only one of: it is kept beside the caretaker's one activity, in a list without a limit."""
    o = real()
    emergencies = o.classes["Emergencies"].fields["emergencies"]
    assert emergencies.many and emergencies.bound.how == "untilEnded"
    assert not o.classes["CurrentActivity"].fields["currentActivity"].many
    for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None):
        assert any(o.entry(name)["emergency"] for name in illness["relievedBy"]), illness.name
