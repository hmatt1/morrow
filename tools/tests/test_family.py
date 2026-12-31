"""Minds, homes, friends and eggs: what the build refuses about them, what it must accept, and what changes when a rule is lifted."""

from __future__ import annotations

import json
from collections.abc import Callable

import pytest
from conftest import Case, Copy, real
from morrow_ontology.causality import fewest_generations, reach
from morrow_ontology.cli import ROOT
from morrow_ontology.kinship import APART, RELATED, UNKNOWN, Known, forebears, generation, relation
from morrow_ontology.model import directions, load
from morrow_ontology.stories import known_in, read_all
from morrow_ontology.structure import lifted_rules

DIRECTIONS = directions(ROOT)
DAY = 86400
BEGINS = 100 * DAY  # when most stories of friends begin


def told_as(file: str, change: Callable[[dict[str, dict]], object]) -> Callable[[Copy], object]:
    return lambda life: life.retell(file, change)


def household(**changed: object) -> dict:
    """How many live in a home, as a reading."""
    return {"reckonedFrom": {"includes": ["Hatched", "Eggs", "Reserved"], "within": "Home", **changed}, "fullAt": 4}


def policy(*tests: dict, **reckoned: object) -> Callable[[Copy], object]:
    """The family's home asks for this, with a reading of its household."""
    return lambda c: (
        c.add("Reading_Household", "ReadingDefinition", **household(**reckoned)),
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
        "Action_BringForComfort is for a Guest, so it can't involve a Thing",
    ),
    "going to a guest": Case(
        lambda c: c.set("Action_SnuggleUp", otherIs=["Hatched", "Guest"]), "Action_SnuggleUp is for a Guest, but moves something"
    ),
    "a blow to a guest": Case(
        lambda c: c.set("Action_Quarrel", otherIs=["Hatched", "Guest"]),
        "Action_Quarrel can be done to a guest, but brings State_Injury toward Illness_Wounds",
    ),
}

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
    "a home with no places": Case(lambda c: c.set("HomeKind_Cottage", opensWith=None), "HomeKind_Cottage.opensWith"),
}

SAVED = {
    "death with nobody free to help": Case(
        lambda c: c.set("Action_DressWounds", emergency=None),
        "Illness_Wounds can kill, but no emergency helps against it, so a pet could wait in vain while another is saved (rule: Game 12)",
        "check_every_pet_can_be_saved",
    ),
    "an emergency that doesn't help": Case(
        lambda c: c.set("Illness_Wounds", relievedBy=["life:Action_DressWounds", "life:Action_SpoonFeed"]),
        "Illness_Wounds: Action_SpoonFeed is meant to relieve it, but nothing it does can bring State_Injury down",
    ),
    "a wounded pet anyone can hit": Case(
        lambda c: c.set("Illness_Wounds", sparedFrom=None),
        "Illness_Wounds gets worse by Action_Quarrel, which others can do to a pet that has it: name it in sparedFrom",
    ),
    "a starving pet that is made to run": Case(
        lambda c: c.set("Illness_Starvation", sparedFrom="life:Action_Romp"), "Illness_Starvation gets worse by Action_PlayCatch"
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
            "( life:GeneSet life:Block life:Appearance ) ] ;\n    rdfs:range life:Unknown",
            "( life:GeneSet life:Appearance ) ] ;\n    rdfs:range life:Unknown",
        ),
        "Block must have unknowns, or what this version doesn't know would be lost",
    ),
}


# ---- What crosses between two phones ----


def pips(change: Callable[[dict], object]) -> Callable[[Copy], object]:
    """Changes the pairing that Pip's home has approved."""
    return told_as("lost-connection", lambda told: change(told["PipsWorld"]["proposals"][0]["approves"]))


def swap(pairing: dict) -> None:
    pairing["firstSide"], pairing["secondSide"] = pairing["secondSide"], pairing["firstSide"]


def child(pairing: dict, index: int = 0) -> dict:
    return pairing["children"][index]


def asked(told: dict[str, dict], world: int = 0) -> list[dict]:
    return told["Story"]["worlds"][world]["inputs"]


def twice(told: dict[str, dict]) -> None:
    """Pip's home has its egg already, and is still to have it."""
    told["PipsWorld"]["pairings"] = [told["PipsWorld"].pop("proposals")[0]["approves"]]
    key = told["PipsWorld"]["pairings"][0]["children"][0]["childKey"]
    told["PipsCottage"]["deliveries"] = [{"childKey": key, "claimedSecond": 5, "child": "life:Pip"}]


AGREED = {
    "sides in another order": Case(
        pips(swap), "must name the parent whose key comes first as firstSide, or the two homes would write it differently"
    ),
    "one half of the chance": Case(pips(lambda p: p["firstSide"].update(chanceHalf="f1")), "has the same chanceHalf on both sides"),
    "two children with one key": Case(
        pips(lambda p: child(p, 1).update(childKey=child(p)["childKey"])), "gives two children the key alder-c0"
    ),
    "both eggs for one player": Case(pips(lambda p: child(p, 1).update(forHome="alder/1/2")), "but each of its homes gets one"),
    "an egg for somebody else": Case(pips(lambda p: child(p, 1).update(forHome="cedar/1/2")), "gives children to alder/1/2 and cedar/1/2"),
    "siblings that are twins": Case(
        pips(lambda p: child(p, 1).update(geneticOrigin=child(p)["geneticOrigin"])), "has twins that inherit different things"
    ),
    "a gene from nowhere": Case(
        pips(lambda p: child(p)["firstSet"]["blocks"][0].update(block="life:Block_Nature")),
        "children[0].firstSet has Block_Nature, which its parent alder/1/5 doesn't carry",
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
    "a pairing that met nowhere": Case(
        pips(lambda p: p.pop("inVisit")),
        "PipsWorld.proposals[0].approves doesn't say in which visit the two met (rule: Game 8)",
        "check_pets_pair_with_friends",
    ),
    "a yes from a stranger": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"]["proposals"][0].update(approvedBy="cedar/1/2")),
        "which isn't a home in it",
    ),
    "a yes to something else": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"]["proposals"][0].update(pairingKey="other")),
        "says it is about other, but approves",
    ),
    "two homes that approved different things": Case(
        pips(lambda p: child(p)["firstSet"]["blocks"][0]["alleles"][0].update(level=0.1)),
        "must[1] can never be so: what the homes approved isn't the very same pairing",
    ),
    "a yes that never came": Case(
        told_as("lost-connection", lambda told: [asked(told).pop(1), asked(told).pop(1)]),
        "must[1] can never be so: birch/1/2 never approves it here",
    ),
    "an egg that was never asked for": Case(
        told_as("lost-connection", lambda told: [asked(told).pop(3), asked(told).pop(3), told["Story"]["arrivals"].pop(0)]),
        "must[3] can never be so: nobody ever claims alder-c0+birch-77/pairing/child/1",
    ),
    "somebody else's egg": Case(
        told_as("lost-connection", lambda told: asked(told)[3]["payload"].update(claimsChild="alder-c0+birch-77/pairing/child/2")),
        "but nothing agreed on gives a home in PipsWorld that child",
    ),
    "an egg in the wrong home": Case(
        lambda c: c.edit(
            "samples/directions/hard-limit/stories/last-place.jsonld",
            '/child/1", "location": { "inPlace": "life:Room" }',
            '/child/1", "location": { "inPlace": "life:OtherRoom" }',
        ),
        "in OtherRoom, which isn't in the home it is for",
        direction="hard-limit",
    ),
    "an egg that came without a pairing": Case(
        told_as(
            "lost-connection",
            lambda told: told["PipsCottage"].update(deliveries=[{"childKey": "x", "claimedSecond": 5, "child": "life:Pip"}]),
        ),
        "says x has come, but no final pairing gives PipsCottage that child",
    ),
    "an egg that became somebody else": Case(told_as("lost-connection", twice), "became Pip, who has another key"),
    "a place still kept for who has come": Case(
        told_as("lost-connection", twice), "still keeps a place for alder-c0+birch-77/pairing/child/1"
    ),
    "a final pairing that still waits": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"].update(pairings=[told["PipsWorld"]["proposals"][0]["approves"]])),
        "PipsWorld.proposals[0] still waits, but that pairing is final",
    ),
    "a pairing of two others": Case(
        told_as("lost-connection", lambda told: told["PipsCottage"].update(key="alder/1/77")),
        "is between other homes, so it has no place in PipsWorld",
    ),
    "an offer by somebody else": Case(
        told_as("lost-connection", lambda told: told["PipsWorld"].update(offers=[offered(told, "fern")])),
        "is said to be from fern, but birch/1/5 brings it",
    ),
}


def offered(told: dict[str, dict], parent: str = "birch/1/5") -> dict:
    """What Bramble's home offers, before anything has been worked out from it."""
    pairing = told["PipsWorld"]["proposals"][0]["approves"]
    said = {key: pairing[key] for key in ("pairingKey", "pairedBy", "inVisit")}
    return {**said, "parentOffered": parent, "brings": pairing["secondSide"]}


def offers_first(told: dict[str, dict]) -> None:
    """The same story, begun a step earlier: Bramble's offer is still on its way when Pip's player consents."""
    del told["Story"]["must"][1:2], told["Story"]["must"][2:]
    offer = offered(told)
    told["PipsWorld"].pop("proposals")
    told["PipsCottage"].pop("reservations")
    wish = {"pairsUp": "life:Pip", "pairsWith": "life:BrambleAbroad", "pairedBy": "life:Pairing_Friends", "inVisit": offer["inVisit"]}
    payloads = [{**wish, "chanceHalf": "6b"}, {"offer": offer}, {"withdraws": offer["pairingKey"]}]
    told["Story"]["worlds"][0]["inputs"] = [
        {"inputId": f"i{i}", "second": BEGINS + 1 + i, "sequence": 1, "payload": payload} for i, payload in enumerate(payloads)
    ]
    del told["Story"]["arrivals"][0], told["Story"]["worlds"][0]["loses"]
    told["Story"]["must"].append({"childKey": f"{offer['pairingKey']}/child/1", "keptBy": "life:PipsCottage", "atSecond": BEGINS + 2})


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
    "a third pet in a visit": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][1]["payload"]["participants"].update(other="life:Pip")),
        "must be between Pip and its guest, and nobody else",
    ),
    "a visit that skips something": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][2]["payload"].update(eventNumber=3)),
        "is event 3 of its visit, but 1 came before it",
    ),
    "playing after goodbye": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][2].update(second=BEGINS + 1900)), "but that visit isn't under way then"
    ),
    "the same visit twice": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][4]["payload"].update(visitKey="alder-7c+birch-19")),
        "no two visits have one key",
    ),
    "goodbye to nobody": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][3]["payload"].update(endsVisit="x")), "ends x, but there was no such visit"
    ),
    "a no that took ten minutes": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][1]["payload"].update(outcome="Declined")),
        "only what never started lasted none",
    ),
    "cuddling a guest": Case(
        told_as("friend", lambda told: told["Story"]["inputs"][1]["payload"].update(played="life:Action_SnuggleUp")),
        "speaks of Action_SnuggleUp with Doer Pip (Creature), Other Bramble (Guest), but that can never be done",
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
        told_as("touch", lambda told: told["Story"]["inputs"][1].update(payload={"seenAilment": 9})),
        "but the story starts with no ailment of that serial",
    ),
    "a partner that is a blanket": Case(
        told_as("touch", lambda told: told["Pip"]["impressions"].update(cue="life:ThingKind_Blanket")), "Only somebody can be a partner"
    ),
    "a partner of whoever watched": Case(
        told_as("touch", lambda told: told["Pip"]["impressions"].update(how="Watched")), "nobody is the partner of whoever only watches"
    ),
}


def kin(told: dict[str, dict]) -> None:
    """Bramble turns out to be Pip's child."""
    told["Reed"] = {"@id": "life:Reed", "@type": "Outsider", "key": "reed/1/5"}
    told["Story"]["worlds"][0]["holds"].append("life:Reed")
    told["BrambleAbroad"].update(geneticOrigin="o", descent={"firstParent": "life:Pip", "secondParent": "life:Reed"})


def both_here(told: dict[str, dict]) -> None:
    """The other parent of the two eggs lives in the same home."""
    told["Bramble"] = {**told["Pip"], "@id": "life:Bramble", "key": "alder/1/6"}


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
    "two homes that remember it differently": Case(
        told_as("grandchild", lambda told: told["SedgesWorld"].update(pairings=[_renumbered(told["FernsWorld"]["pairings"][0])])),
        "differs from what another home keeps of fen-12+sage-88/pairing, but both keep the very same",
    ),
    "a stranger taken for a friend": Case(
        told_as("stranger", lambda told: told["Story"]["must"].append(told["Story"]["mustNever"].pop(0))),
        "can't be so: stranger-visits introduces cedar/1/5, and Bramble is birch/1/5",
    ),
    "a friend taken for a stranger": Case(
        told_as("friend", lambda told: told["Story"].update(mustNever=[told["Story"]["must"].pop(0)])),
        "second-visit introduces birch/1/5, and Bramble is",
    ),
    "a founder with a wing": Case(
        told_as("wing", lambda told: told["Story"]["must"][0]["inSomeWorld"][0].update(individual="life:Fern")),
        "can never be so: Circumstance_BroadWinged is beyondFounders, and Fern is one",
    ),
    "a part nothing grows into": Case(
        told_as("wing", lambda told: told["Story"]["must"][0]["inSomeWorld"][1].update(address="horn")),
        "speaks of Block_Back horn, but nothing GreatGrandchild has grows such a part",
    ),
    "an egg that must die": Case(
        told_as("two-eggs", lambda told: told["Story"]["must"].append(told["Story"]["mustNever"].pop())),
        "CoolEgg is an egg until then, and an egg never dies",
    ),
    "a pairing with kin": Case(
        told_as("lost-connection", kin),
        "is about alder/1/5 and birch/1/5 as parents, but they are close relatives (rule: Game 9)",
        "check_pets_never_pair_with_kin",
    ),
    "a pairing with nobody knows whom": Case(
        told_as("lost-connection", lambda told: told["BrambleAbroad"].pop("descent")),
        "too little of their ancestry is known to rule out kin",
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
        told_as("friend", lambda told: told["Story"]["must"].append({"childKey": "x", "keptBy": "life:Cottage", "atSecond": BEGINS + DAY})),
        "must[2] can never be so: nobody there wishes for a child, and Cottage keeps no place for x",
    ),
    "a child for the other home": Case(
        told_as("lost-connection", lambda told: told["Story"]["must"][3].update(childKey="alder-c0+birch-77/pairing/child/2")),
        "must[3] can never be so: nothing agreed on gives PipsCottage the child alder-c0+birch-77/pairing/child/2",
    ),
    "kin by wishing": Case(
        told_as("two-eggs", lambda told: told["Story"]["must"].append(related("Pip", "Bramble"))),
        "can't be so: by where they come from, Pip and Bramble aren't close relatives",
    ),
    "kin that deny it": Case(
        told_as("two-eggs", lambda told: told["Story"]["mustNever"].append(related("WarmEgg", "CoolEgg"))),
        "WarmEgg and CoolEgg are close relatives",
    ),
    "a gene it never had": Case(
        told_as("wing", lambda told: told["Story"]["must"].append({"individual": "life:GreatGrandchild", "carries": "Gene_Whistling"})),
        "can never be so: nothing GreatGrandchild inherited is called Gene_Whistling",
    ),
    "a guest that moves in": Case(
        told_as(
            "two-eggs",
            lambda told: told["Story"]["must"].append({"individual": "life:Bramble", "livesIn": "life:Cottage", "atSecond": BEGINS + 9}),
        ),
        "is about Bramble living in Cottage, but only somebody of the same world can",
    ),
    "living where it has lived all along": Case(
        told_as(
            "two-eggs", lambda told: told["Story"]["must"].append({"individual": "life:Pip", "livesIn": "life:Cottage", "atSecond": BEGINS})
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


def _renumbered(pairing: dict) -> dict:
    return {**json.loads(json.dumps(pairing)), "rulesVersion": 2}


BROKEN: dict[str, Case] = {**PAIRING, **VISITING, **HOMES, **SAVED, **MINDS, **HELD, **AGREED, **VISITS, **WORLDS}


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
    told["Story"]["must"] += [related("WarmEgg", "RaisedAway"), related("Pip", "WarmEgg"), related("WarmEgg", "CoolEgg")]
    told["Story"]["mustNever"] += [related("Pip", "Bramble")]


def two_that_glide(told: dict[str, dict]) -> None:
    """Story 9: bodies that grew differently both glide, and a bump goes one way for good."""
    told["Box"] = {
        "@id": "life:Box",
        "@type": "Thing",
        "thingKind": "life:ThingKind_CardboardBox",
        "whereabouts": {"inPlace": "life:Garden"},
    }
    gliding = [
        {
            "takesPlace": "life:Action_Glide",
            "endingAs": "Completed",
            "fromSecond": 401 * DAY,
            "bySecond": 480 * DAY,
            "involving": {"doer": f"life:{name}"},
        }
        for name in ("GreatGrandchild", "FernsGrandchild")
    ]
    settled = {"bodyOf": "life:GreatGrandchild", "block": "life:Block_Back", "address": "bud", "onSide": "Original", "partIs": "Committed"}
    told["Story"]["must"] = [{"inSomeWorld": gliding}, {**settled, "atSecond": 480 * DAY}]


def another_policy(told: dict[str, dict]) -> None:
    """Story 12: the policy changes in the middle of a pairing, and the egg comes all the same."""
    change = {"toHome": "life:PipsCottage", "newPolicy": "life:HomePolicy_Family"}
    asked(told).append({"inputId": "strict", "second": BEGINS + DAY, "sequence": 9, "payload": change})


def a_gene_from_the_future(told: dict[str, dict]) -> None:
    """Story 13: what one phone doesn't know survives the round trip."""
    future = {"unknownName": "Gene_Whistling", "rulesVersion": 9, "content": '{"level": 1}'}
    copies = [told["PipsWorld"]["proposals"][0], told["BramblesWorld"]["proposals"][0]]
    copies += [given["payload"]["proposal"] for w in (0, 1) for given in asked(told, w) if "proposal" in given["payload"]]
    copies += [given["payload"]["proposal"] for given in told["Story"]["worlds"][0]["loses"]]
    for pairing in (copy["approves"] for copy in copies):
        for inherited in (pairing["secondSide"]["firstSet"], pairing["children"][0]["secondSet"]):
            inherited["blocks"][0]["unknowns"] = [future]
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
    "blows that hardly hurt": lambda c: c.set("Influence_BlowOnInjury", strength=0.0001),
    "a dressing that hardly works": lambda c: c.set("Influence_WoundCareOnInjury", strength=-0.0001),
    "a species whose founders carry nothing": lambda c: c.add("Species_Moss", "SpeciesDefinition"),
    "wounds that never kill, and nobody spared": lambda c: c.set(
        "Illness_Wounds", fatalAfterHours=None, rescueHours=None, sparedFrom=None, relievedBy="life:Action_DressWounds"
    ),
    # Stories the vocabulary must be able to tell though none is written
    "relatives who have never met": told_as("two-eggs", family_reunion),
    "two bodies that both glide": told_as("wing", two_that_glide),
    "a wish, an offer and giving up": told_as("lost-connection", offers_first),
    "a policy that changes meanwhile": told_as("lost-connection", another_policy),
    "a gene one phone doesn't know": told_as("lost-connection", a_gene_from_the_future),
    "a wild egg that dies": told_as(
        "two-eggs",
        lambda told: told["CoolEgg"].update(isPet=False, ailments={"serial": 7, "illness": "life:Illness_Cold", "onsetSecond": 5}),
    ),
    "a wild child of two that live here": told_as(
        "two-eggs", lambda told: [both_here(told), told["WarmEgg"].update(isPet=False), told["CoolEgg"].update(isPet=False)]
    ),
    "a copy of one's own pet, met on a visit": told_as(
        "friend", lambda told: told["Pip"].update(key=told["Story"]["inputs"][0]["payload"]["introduces"]["key"])
    ),
    "a pet with portraits, a name and memories": told_as(
        "touch",
        lambda told: told["Pip"].update(
            petName="Pip",
            portraits=[{"occasion": "Hatches", "ageSeconds": 0, "looks": {"seenStates": {"state": "life:State_Stress", "level": 0.3}}}],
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
                    {"addsPlace": "life:PlaceKind_Garden", "toHome": "life:Cottage"},
                    {"movesCreature": "life:Pip", "location": {"inPlace": "life:Room"}},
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
    assert DIRECTIONS == ["climates", "crowding", "hard-limit", "mix"]


@pytest.mark.parametrize("name", DIRECTIONS)
def test_a_direction_is_nothing_but_data(life: Copy, name: str) -> None:
    """Rule Game 11. The very same schema, shapes and rules hold with each, and no definition in it says it is one."""
    folder = ROOT / "ontology/samples/directions" / name
    assert {path.suffix for path in folder.rglob("*") if path.is_file()} == {".jsonld"}
    o = real(name)
    assert (o.schema, o.shapes, o.rule_facts) == (real().schema, real().shapes, real().rule_facts)
    assert life.problems(direction=name) == []


def test_the_directions_differ_in_what_they_do() -> None:
    """A limit, a crowd that wears on them, several homes that aren't alike, and all of it at once."""

    def does(name: str) -> tuple[bool, bool, bool]:
        o = real(name)
        limited = any(home["admitWhen"] for home in o.all("HomePolicyDefinition"))
        crowded = any(i["cause"] == "Reading_Crowding" and i.name in reach(o).acting for i in o.all("InfluenceDefinition"))
        return limited, crowded, len({home["opensWith"] for home in o.all("HomeKindDefinition")}) > 1

    assert {name: does(name) for name in DIRECTIONS} == {
        "climates": (False, False, True),
        "crowding": (False, True, False),
        "hard-limit": (True, False, False),
        "mix": (True, True, True),
    }


@pytest.mark.parametrize(
    ("direction", "old", "new"),
    [
        ("hard-limit", '"atMost": 4', '"atMost": 40'),
        ("crowding", '"strength": 0.2', '"strength": 0.0001'),
        ("climates", '"level": 0.6', '"level": 0.01'),
        ("mix", '"mostInWorld": 2', '"mostInWorld": 20'),
    ],
)
def test_a_direction_can_be_retuned(life: Copy, direction: str, old: str, new: str) -> None:
    life.edit(f"samples/directions/{direction}/family.jsonld", old, new)
    assert life.problems(direction=direction) == []


def test_what_a_direction_declares_takes_the_place_of_a_sample() -> None:
    assert real().entry("HomePolicy_Family")["admitWhen"] == ()
    limited = real("hard-limit")
    assert limited.entry("HomePolicy_Family")["admitWhen"][0]["atMost"] == 4
    assert (
        limited.files["HomePolicy_Family"].startswith("samples/directions/")
        and limited.files["Gene_EarGrowth"] == "samples/quantities.jsonld"
    )


# ---- Rules that can be lifted ----


def pair_at_home(told: dict[str, dict]) -> None:
    """Pip and Bramble live together, agree with nobody else, and have an egg. The record is the same as between two homes."""
    both_here(told)
    genome = {
        "blocks": [{"block": "life:Block_Habits", "alleles": [{"address": "sweet-tooth", "gene": "life:Gene_SweetTooth", "level": 0.5}]}]
    }
    sets = {"species": "life:Species_Morrow", "firstSet": genome, "secondSet": genome}
    sides = [{"parentKey": f"alder/1/{i}", "homeKey": "alder/1/2", "chanceHalf": half, **sets} for i, half in ((5, "a"), (6, "b"))]
    egg = {"childKey": "alder/1/2/1/50/child/1", "geneticOrigin": "alder/1/2/1/50/origin/1", "forHome": "alder/1/2", **sets}
    told["ThisWorld"]["pairings"] = [
        {
            "pairingKey": "alder/1/2/1/50",
            "pairedBy": "life:Pairing_Friends",
            "rulesVersion": 1,
            "firstSide": sides[0],
            "secondSide": sides[1],
            "children": [egg],
        }
    ]
    wish = {"pairsUp": "life:Pip", "pairsWith": "life:Bramble", "pairedBy": "life:Pairing_Friends", "chanceHalf": "a"}
    told["Story"]["inputs"] = [
        {"inputId": "wish", "second": BEGINS + 60, "sequence": 1, "payload": wish},
        {
            "inputId": "egg",
            "second": BEGINS + 61,
            "sequence": 1,
            "payload": {"claimsChild": egg["childKey"], "location": {"inPlace": "life:Room"}},
        },
    ]
    told["Story"]["must"].append({"individual": "life:Pip", "pairedWith": "life:Bramble", "bySecond": BEGINS + 60})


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
    life.retell("lost-connection", kin)
    found = life.problems()
    assert found and all(problem.endswith("(rule: Game 9)") for problem in found)
    life.set("Pairing_Friends", notWithin=None)
    found = life.problems()
    assert found and all(problem.endswith("(rule: Game 9)") for problem in found)
    life.lift("Game9")
    assert life.problems() == []


def test_without_game_10_an_egg_can_fall_ill_and_die(life: Copy) -> None:
    ill = {"ailments": {"serial": 7, "illness": "life:Illness_Cold", "onsetSecond": 5}, "death": {"second": 6, "diedOf": 7}}
    life.retell("two-eggs", lambda told: [told["CoolEgg"].update(ill), told["Story"]["mustNever"].pop()])
    assert life.problems() and all(problem.endswith("(rule: Game 10)") for problem in life.problems())
    life.set("System_Sickening", during="Both")
    life.set("State_Infection", during="Both")
    life.set("Illness_Cold", during="Both")
    assert life.problems() and all(problem.endswith("(rule: Game 10)") for problem in life.problems())
    life.lift("Game10")
    assert life.problems() == []


def test_without_game_12_nobody_needs_an_emergency(life: Copy) -> None:
    life.set("Illness_Wounds", sparedFrom=None)
    life.set("Action_DressWounds", emergency=None)
    assert life.problems() and all(problem.endswith("(rule: Game 12)") for problem in life.problems())
    life.lift("Game12")
    assert life.problems() == []


def test_without_game_13_a_player_can_design(life: Copy) -> None:
    life.append("schema/core/inputs.ttl", request("withGene", "Found", "GeneDefinition"))
    life.edit(
        "shapes/core/core.ttl",
        "sh:path life:founds ;",
        "sh:path life:withGene ; sh:class life:GeneDefinition ] ;\n    sh:property [ sh:path life:founds ;",
    )
    assert life.problems() and all(problem.endswith("(rule: Game 13)") for problem in life.problems())
    life.lift("Game13")
    assert life.problems() == []


def test_the_build_reports_a_lifted_rule_and_what_held_it(life: Copy) -> None:
    assert lifted_rules(real()) == []
    life.lift("Game9")
    assert lifted_rules(load(life.root)) == [
        "rule Game 9 isn't in rules.ttl, so these let everything pass: check_pets_never_pair_with_kin, NoCloseKinRule"
    ]


def test_only_the_rules_of_the_game_can_be_lifted(life: Copy) -> None:
    life.lift("Ontology9")
    assert any("check_samples_stay_apart enforces Ontology 9, which is not a rule" in problem for problem in life.problems())


# ---- Who is kin ----


def founder(key: str) -> Known:
    return Known(key, ())


FAMILY = {name: founder(name) for name in ("a", "b", "c", "d")}
FAMILY |= {"ab": Known("o1", ("a", "b")), "ab2": Known("o2", ("a", "b")), "cd": Known("o3", ("c", "d")), "abc": Known("o4", ("ab", "c"))}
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
    assert not forebears({"x": told}, "x", 1)[2]


# ---- What the stories show ----


def test_only_the_great_grandchild_has_room_for_the_wing() -> None:
    """In today's data the limits prove it for everyone in the story, whatever their care."""
    story = next(story for story in read_all(real())[0] if story.name == "Story_Wing")
    first = fewest_generations(real(), real().entry("Circumstance_BroadWinged")["onlyWhen"])
    known = known_in(story, "ThisWorld")
    room = {name: generation(known, story.cast[name].key) >= first for name in ("Fern", "FernsChild", "FernsGrandchild", "GreatGrandchild")}
    assert list(room.values()) == [False, False, False, True]


def test_a_child_is_as_it_was_agreed_whoever_claims_it() -> None:
    story = next(story for story in read_all(real())[0] if story.name == "Story_LostConnection")
    pips, brambles = story.cast["PipsEgg"], story.cast["BramblesEgg"]
    assert (pips.key, pips.sort, pips.kind, pips.world) == ("alder-c0+birch-77/pairing/child/1", "Egg", "Species_Morrow", "PipsWorld")
    assert relation(known_in(story, "PipsWorld"), pips.key, brambles.key, 1) == RELATED


def test_a_pet_can_come_to_like_a_guest_only_by_what_it_lived() -> None:
    can = reach(real())
    assert ("Dimension_Fun", "Good", "firsthand Guest") in can.expected
    assert ("Dimension_Nourishing", "Good", "firsthand Guest") not in can.expected
    assert not any(e.scene.kind("Self") == "Guest" for e in can.exposures)
    assert can.range("Guest", "State_Stress") == (0.0, 1.0) and can.range("Guest", "State_Energy") is None


def test_any_number_can_be_saved_at_once() -> None:
    """An emergency uses nothing there is only one of: it is kept beside the caretaker's one activity, in a list without a limit."""
    o = real()
    emergencies = o.classes["Emergencies"].fields["emergencies"]
    assert emergencies.many and emergencies.bound.how == "untilEnded"
    assert not o.classes["CurrentActivity"].fields["currentActivity"].many
    for illness in (i for i in o.all("IllnessDefinition") if i["fatalAfterHours"] is not None):
        assert any(o.entry(name)["emergency"] for name in illness["relievedBy"]), illness.name
