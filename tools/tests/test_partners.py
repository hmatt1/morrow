"""Partners in two homes: whatever phones lose, repeat, delay and forget, both come to say the same of a bond, and nobody is taken for dead
who has come here alive since, as docs/SIMULATION.md has it.

What a home can say is read from the ontology, and so is how many partners somebody can have and how long a bond lasts by itself. So what is
taken out there is missing here."""

from __future__ import annotations

import copy
import random
from dataclasses import dataclass, field

import pytest
from conftest import real
from morrow_ontology.stories import read_all


def message() -> set[str]:
    """What a home has words for when it speaks of a bond."""
    return set(real().classes["BondTold"].fields)


def at_once() -> int:
    return real().entry("WorldRules_Standard")["partnersAtOnce"]


@dataclass
class Between:
    """What one home has saved of two: the number of turns, when they last had each other's company, and the days of every bond."""

    turns: int = 0
    together: int = 0
    apart: int = 0  # since when they have been without each other
    bonds: list[list[int | None]] = field(default_factory=list)
    fell: bool = False  # whether a number was ever taken back, which nobody would save
    cut_short: bool = False  # whether a bond ended by time before that time was over

    @property
    def partners(self) -> bool:
        return self.turns % 2 == 1

    def comes_to(self, turns: int, now: int, anew: bool = True) -> None:
        """A higher number is taken, by this home's own clock. A bond that lasts here goes on when the number is odd again: that it was
        broken off and begun anew meanwhile nobody here has lived through. With one that begins here their time together begins `anew`."""
        lasts = bool(self.bonds) and self.bonds[-1][1] is None
        if turns % 2 and not lasts:
            self.bonds.append([now, None])
            if anew:
                self.together = self.apart = now
        elif not turns % 2 and lasts:
            self.bonds[-1][1] = now
        self.fell = self.fell or turns < self.turns
        self.turns = turns


# What the page asks for, to see that the model would notice when it is left out
RULES = {
    "the higher number counts",
    "a death counts whatever the number",
    "whoever comes lives",
    "an old word of a death does nothing",
    "a bond it is told of begins anew",
}


@dataclass
class House:
    """All that one home knows of bonds. The first letter of a pet's name says where it lives."""

    name: str
    pets: set[str]
    bonds: dict[frozenset[str], Between] = field(default_factory=dict)
    outsiders: set[str] = field(default_factory=set)  # whom of elsewhere it has a record of
    dead: set[str] = field(default_factory=set)  # its own, and whom it has heard of
    came: dict[str, int] = field(default_factory=dict)  # by somebody from elsewhere: which is the last visit on which they came
    visits: dict[int, int] = field(default_factory=dict)  # by key: its serial, as they were taken in here
    said: dict[str, int] = field(default_factory=dict)  # by whom it takes for dead of elsewhere: the visit in which that was said
    without: str | None = None

    def of(self, one: str, other: str) -> Between:
        return self.bonds.setdefault(frozenset((one, other)), Between())

    def partners_of(self, pet: str) -> list[str]:
        """A death ends a bond by itself, and nobody writes that."""
        found = [next(iter(two - {pet})) for two, between in self.bonds.items() if pet in two and between.partners]
        return [one for one in found if one not in self.dead and pet not in self.dead]

    def free(self, pet: str, besides: str = "") -> bool:
        return pet not in self.dead and len([one for one in self.partners_of(pet) if one != besides]) < at_once()

    def begins(self, visit: int, guest: str, now: int) -> None:
        """Meet: whoever comes lives, whatever was told of them before."""
        self.visits.setdefault(visit, now if self.without == "visits go by their order and not by the second" else len(self.visits) + 1)
        self.outsiders.add(guest)
        self.came[guest] = max(self.came.get(guest, 0), self.visits[visit])
        if self.without != "whoever comes lives" and guest in self.dead:
            self.dead.discard(guest)
            self.said.pop(guest, None)
            for two, between in self.bonds.items():
                for pet in two & (self.pets - self.dead) if guest in two and between.partners else ():
                    if not self.free(pet, besides=guest):
                        between.comes_to(between.turns + 1, now)  # it has found somebody else meanwhile, and keeps that one

    def says(self, theirs: str, visit: int) -> list[dict[str, object]]:
        """Of every two of the two homes who ever were partners, how it is by now."""
        told = []
        for two, between in self.bonds.items():
            here, there = next((p for p in two if p in self.pets), None), next((p for p in two if p[0] == theirs), None)
            if here and there and between.turns:
                says = {"visitKey": visit, "bondOf": here, "bondWith": there, "bondTurns": between.turns, "hasDied": here in self.dead}
                told.append({key: value for key, value in says.items() if key in message()})
        return told

    def hears(self, told: dict[str, object], now: int) -> dict[str, object] | None:
        """Takes what counts, and says so at once when it comes to something else than it was told."""
        theirs, ours, turns, visit = str(told["bondOf"]), str(told["bondWith"]), int(told["bondTurns"]), told["visitKey"]
        if visit not in self.visits or ours not in self.pets:
            return None  # it waits for a visit that a forgetful phone never sees begin, or is about nobody here
        self.outsiders.add(theirs)
        between, counts = self.of(ours, theirs), turns > self.of(ours, theirs).turns
        late = self.came.get(theirs, -1) >= self.visits[visit] and self.without != "an old word of a death does nothing"
        if told["hasDied"] and not late and (counts or self.without != "a death counts whatever the number"):
            self.dead.add(theirs)
            self.said.setdefault(theirs, int(visit))
        if not counts and self.without != "the higher number counts":
            return None
        between.comes_to(turns, now, anew=self.without != "a bond it is told of begins anew")
        if between.partners and not self.free(ours, besides=theirs) and ours not in self.dead:
            between.comes_to(turns + 1, now)
            return next(one for one in self.says(theirs[0], int(visit)) if (one["bondOf"], one["bondWith"]) == (ours, theirs))
        return None

    def a_day_passes(self, now: int) -> None:
        kept = real().entry("WorldRules_Standard")["bondsKeptDays"]
        for two, between in self.bonds.items():
            if not between.partners or now - between.together < kept or two & self.dead:
                continue  # nobody writes the end that a death is
            between.cut_short = between.cut_short or now - (between.bonds[-1][0] or 0) < kept
            between.comes_to(between.turns + 1, now)


@dataclass
class Homes:
    """Some homes whose pets promise themselves to each other, part, are born and die."""

    chance: random.Random
    houses: dict[str, House]
    now: int = 0
    visits: int = 0
    saves: dict[str, list[House]] = field(default_factory=dict)
    waiting: list[tuple[str, dict[str, object]]] = field(default_factory=list)

    def deliver(self, to: str, told: dict[str, object], surely: bool = False) -> None:
        """Lost, late, twice, or as it should be."""
        fate = 1.0 if surely else self.chance.random()
        if fate < 0.25:
            return
        if fate < 0.45:
            self.waiting.append((to, told))
            return
        for _ in range(2 if fate < 0.6 else 1):
            if answer := self.houses[to].hears(told, self.now):
                self.deliver(str(told["bondOf"])[0], answer, surely)

    def meet(self, one: str, other: str, surely: bool = False, who: tuple[str, str] | None = None) -> None:
        """Two living pets meet, and their homes speak of all there is between any two of them."""
        living = [sorted(self.houses[name].pets - self.houses[name].dead) for name in (one, other)]
        if not all(living):
            return
        pets = who or (self.chance.choice(living[0]), self.chance.choice(living[1]))
        self.visits += 1
        for name, guest in ((one, pets[1]), (other, pets[0])):
            self.houses[name].begins(self.visits, guest, self.now)
        for sender, to in ((one, other), (other, one)):
            for told in self.houses[sender].says(to, self.visits):
                self.deliver(to, told, surely)

    def agree(self, one: str, other: str, begins: bool) -> None:
        """Both are there, and each answers for its own. What they agree on says which turn it is, and one of the two can miss that."""
        houses = [self.houses[one[0]], self.houses[other[0]]]
        if one not in houses[0].pets - houses[0].dead or other not in houses[1].pets - houses[1].dead:
            return
        if houses[0] is not houses[1]:
            self.meet(one[0], other[0], who=(one, other))
        both = [house.of(one, other) for house in houses]
        if begins and (any(between.partners for between in both) or not (houses[0].free(one) and houses[1].free(other))):
            return
        if not begins and not both[0].partners:
            return
        turns = max(between.turns for between in both) + 1
        turns += turns % 2 != begins
        missed = self.chance.choice([None, None, None, 0, 1])
        for index, between in enumerate(both[:1] if houses[0] is houses[1] else both):
            if index != missed or houses[0] is houses[1]:
                between.comes_to(turns, self.now)

    def anything(self) -> None:
        pick = self.chance.random()
        one, other = self.chance.sample(list(self.houses), 2)
        everybody = sorted(pet for house in self.houses.values() for pet in house.pets)
        if pick < 0.33:
            self.meet(one, other)
        elif pick < 0.6:
            self.agree(*self.chance.sample(everybody, 2), begins=self.chance.random() < 0.7)
        elif pick < 0.64:
            self.houses[one].pets.add(f"{one}{len(everybody) + self.now}")
        elif pick < 0.72:
            self.saves.setdefault(one, []).append(copy.deepcopy(self.houses[one]))
        elif pick < 0.8 and self.saves.get(one):
            self.houses[one] = copy.deepcopy(self.chance.choice(self.saves[one]))
        elif pick < 0.84 and len(self.houses[one].pets - self.houses[one].dead) > 1:
            self.houses[one].dead.add(self.chance.choice(sorted(self.houses[one].pets)))
        elif self.waiting:
            to, told = self.waiting.pop(self.chance.randrange(len(self.waiting)))
            self.deliver(to, told, surely=True)
        self.now += self.chance.choice([0, 1, 1, real().entry("WorldRules_Standard")["bondsKeptDays"] // 3])
        for house in self.houses.values():
            house.a_day_passes(self.now)

    def all_meet(self) -> None:
        """Everybody who lives comes to every home, and for once no word is lost. Somebody who lives in a copy of their world that went on
        from an older save is only known to live once they have come."""
        for _ in range(2):
            for one in self.houses:
                for other in (other for other in self.houses if other > one):
                    here, there = (sorted(self.houses[name].pets - self.houses[name].dead) for name in (one, other))
                    for i in range(max(len(here), len(there)) if here and there else 0):
                        self.meet(one, other, surely=True, who=(here[i % len(here)], there[i % len(there)]))


def homes(seed: int, without: str | None = None) -> Homes:
    built = {
        name: House(name, set(pets), without=without) for name, pets in (("a", ("a1", "a2")), ("b", ("b1", "b2")), ("c", ("c1", "c2")))
    }
    return Homes(random.Random(seed), built)


def disagreements(told: Homes) -> list[tuple[str, ...]]:
    """Bonds of which two homes don't say the same, though both know of the pets."""
    found = set()
    for house in told.houses.values():
        for two, between in house.bonds.items():
            for other in (other for other in told.houses.values() if other.name in {pet[0] for pet in two}):
                its_own = next((pet for pet in two if pet[0] == other.name), None)
                if its_own in other.pets and other.bonds.get(two, Between()).turns != between.turns:
                    found.add(tuple(sorted(two)))
    return sorted(found)


def wrongly_dead(told: Homes) -> list[tuple[str, str]]:
    """Whom a home takes for dead who came to it alive as they all met, or for living though its partner's home said it has died."""
    found = []
    for house in told.houses.values():
        for two, between in house.bonds.items():
            ours, theirs = next((p for p in two if p in house.pets), None), next((p for p in two if p[0] != house.name), None)
            if ours and theirs and between.turns and theirs in told.houses[theirs[0]].pets:
                if (theirs in house.dead) != (theirs in told.houses[theirs[0]].dead):
                    found.append((house.name, theirs))
    return found


def taken_back(told: Homes) -> list[str]:
    """What a home holds by a word that something newer had made void: a number that fell, a bond that was over as soon as it was heard of,
    and the death of somebody who came here since."""
    bonds = [(house.name, sorted(two), between) for house in told.houses.values() for two, between in house.bonds.items()]
    found = [f"{name}: {two}" for name, two, between in bonds if between.fell or between.cut_short]
    for house in told.houses.values():
        found += [f"{house.name}: {pet}" for pet, visit in house.said.items() if house.came.get(pet, -1) >= house.visits[visit]]
    return found


def crowded(told: Homes) -> list[str]:
    """Whoever has more partners than anybody can have, by what its own home says."""
    return [pet for house in told.houses.values() for pet in house.pets if len(house.partners_of(pet)) > at_once()]


def misshapen(told: Homes) -> list[str]:
    """What no save may hold: a bond that lasts under an even number or none under an odd one, one that began before the last had ended, and
    somebody of elsewhere nobody has a record of."""
    found = []
    for house in told.houses.values():
        for two, between in house.bonds.items():
            lasting = [bond for bond in between.bonds if bond[1] is None]
            if len(lasting) != between.turns % 2 or (lasting and lasting[0] is not between.bonds[-1]):
                found.append(f"{house.name}: {sorted(two)} {between}")
            if any(pet[0] != house.name and pet not in house.outsiders for pet in two if between.turns):
                found.append(f"{house.name} says something of {sorted(two)}, and doesn't know who that is")
    return found


def test_two_homes_come_to_say_the_same_whatever_was_lost_repeated_late_or_forgotten() -> None:
    apart = lasting = hearsay = 0
    for seed in range(400):
        told = homes(seed)
        for _ in range(60):
            told.anything()
            assert crowded(told) == [] and misshapen(told) == [] and taken_back(told) == [], seed
        apart += bool(disagreements(told))
        told.all_meet()
        assert disagreements(told) == [] and crowded(told) == [] and misshapen(told) == [], seed
        assert wrongly_dead(told) == [], seed
        lasting += any(house.partners_of(pet) for house in told.houses.values() for pet in house.pets)
        hearsay += any(between.turns and not between.bonds for house in told.houses.values() for between in house.bonds.values())
    assert apart > 100 and lasting > 100, "until they meet they often say something different, and bonds do last"
    assert hearsay > 10, "and some know only from others that two were partners once"


@pytest.mark.parametrize("without", sorted(RULES))
def test_every_rule_is_needed(without: str) -> None:
    """Leaving out one of them, some lives go wrong."""
    for seed in range(1500):
        told = homes(seed, without)
        for _ in range(100):
            told.anything()
            if taken_back(told):
                return
        told.all_meet()
        if disagreements(told) or wrongly_dead(told):
            return
    pytest.fail(f"nothing goes wrong without it: {without}")


def partners(*lasting: tuple[str, str, str], without: str | None = None) -> Homes:
    """Homes that know of these bonds: which home, and between whom."""
    told = homes(1, without)
    for home, one, other in lasting:
        told.houses[home].of(one, other).comes_to(1, 0)
    return told


def test_what_came_later_is_never_undone_by_what_was_forgotten() -> None:
    """Two have parted, and only one home heard it. The other goes on from a save in which they are partners, and still learns of it."""
    for without, comes_to in ((None, {2}), ("the higher number counts", {1})):
        told = partners(("a", "a1", "b1"), ("b", "a1", "b1"), without=without)
        told.houses["b"].of("a1", "b1").comes_to(2, 5)
        told.meet("a", "b", surely=True)
        there = {house.of("a1", "b1").turns for house in (told.houses["a"], told.houses["b"])}
        assert there == comes_to, "whoever went by what was said last would make them partners again"


def test_whoever_found_somebody_else_meanwhile_keeps_that_one_in_both_homes() -> None:
    """Its phone had forgotten the first. Both homes come to say that this one is over, and the second stays."""
    told = partners(("b", "a1", "b1"), ("a", "a1", "a2"))
    told.meet("a", "b", surely=True)
    ours, theirs = told.houses["a"], told.houses["b"]
    assert ours.partners_of("a1") == ["a2"] and theirs.partners_of("b1") == []
    assert ours.of("a1", "b1").turns == theirs.of("a1", "b1").turns == 2


def test_somebody_whose_partner_never_comes_back_is_free_again_by_time_alone() -> None:
    house, kept = partners(("a", "a1", "b1")).houses["a"], real().entry("WorldRules_Standard")["bondsKeptDays"]
    house.a_day_passes(int(kept) - 1)
    assert house.partners_of("a1") == ["b1"]
    house.a_day_passes(int(kept))
    assert house.free("a1") and house.of("a1", "b1").turns == 2, "and that there was one is remembered"
    asked = {name for cls in real().kinds_of("Request") for name in cls.fields}
    assert not asked & {"bondTurns", "bonds", "hasDied"}, "no player ever ends one"


# ---- A death is told apart from the turn (R1) ----


def test_a_death_ends_a_bond_on_both_sides_and_nobody_writes_it() -> None:
    """Both say the same number, so only the death is news. It counts all the same."""
    for without in (None, "a death counts whatever the number"):
        told = partners(("a", "a1", "b1"), ("b", "a1", "b1"), without=without)
        ours, theirs = told.houses["a"], told.houses["b"]
        ours.dead.add("a1")
        assert theirs.partners_of("b1") == ["a1"], "nobody has told them yet"
        told.meet("a", "b", surely=True)
        assert theirs.free("b1") == (without is None) and theirs.of("a1", "b1").turns == ours.of("a1", "b1").turns == 1


def test_a_word_of_a_death_never_takes_somebody_who_has_come_here_alive_since() -> None:
    """Its phone dies after it did, and goes on from a save in which it lives. The word of its death is still on its way."""
    told = partners(("a", "a1", "b1"), ("b", "a1", "b1"))
    before = copy.deepcopy(told.houses["a"])
    told.houses["a"].dead.add("a1")
    told.visits, told.now = told.visits + 1, told.now + 1
    told.houses["b"].begins(told.visits, "a2", told.now)  # another of that home comes, and the word is held up
    (word,) = told.houses["a"].says("b", told.visits)
    told.houses["a"] = before
    told.meet("a", "b", surely=True, who=("a1", "b1"))
    assert told.houses["b"].partners_of("b1") == ["a1"]
    told.houses["b"].hears(word, told.now)
    assert told.houses["b"].partners_of("b1") == ["a1"], "it was said before that visit"
    # A word from after that visit counts, whichever copy of that world says it.
    told.houses["a"].dead.add("a1")
    told.meet("a", "b", surely=True, who=("a2", "b1"))
    assert told.houses["b"].free("b1")


def test_whoever_comes_alive_after_all_finds_its_partner_with_somebody_else() -> None:
    """a1 dies, b1 hears of it and finds b2. Then a1 comes, from an older save. The newer bond stays, and both homes say that the old one
    is over."""
    told = partners(("a", "a1", "b1"), ("b", "a1", "b1"))
    before = copy.deepcopy(told.houses["a"])
    told.houses["a"].dead.add("a1")
    told.now = 1
    told.meet("a", "b", surely=True, who=("a2", "b2"))
    assert told.houses["b"].free("b1")
    told.houses["b"].of("b1", "b2").comes_to(1, 2)
    told.houses["a"], told.now = before, 3
    told.meet("a", "b", surely=True, who=("a1", "b2"))
    assert told.houses["b"].partners_of("b1") == ["b2"] and told.houses["a"].partners_of("a1") == [] and crowded(told) == []
    assert {told.houses[name].of("a1", "b1").turns for name in ("a", "b")} == {2}
    assert told.houses["b"].of("a1", "b1").bonds == [[0, 3]], "it lasted until then"


def test_time_writes_no_end_to_a_bond_that_a_death_has_ended() -> None:
    """Whether it is its own pet or the other one. If that one comes alive after all, the bond is over by time then."""
    kept = int(real().entry("WorldRules_Standard")["bondsKeptDays"])
    for dead in ("a1", "b1"):
        house = partners(("a", "a1", "b1")).houses["a"]
        house.dead.add(dead)
        house.a_day_passes(3 * kept)
        assert house.of("a1", "b1").turns == 1 and house.partners_of("a1") == []
    house.begins(1, "b1", 3 * kept)
    house.a_day_passes(3 * kept)
    assert house.of("a1", "b1").turns == 2


# ---- Told of somebody nobody here knows (R2) ----


def test_a_bond_with_somebody_this_world_has_forgotten_begins_anew_and_lasts() -> None:
    told = partners(("a", "a1", "b1"))
    told.now = 9
    told.meet("a", "b", surely=True, who=("a2", "b2"))  # neither of the two is on this visit
    theirs = told.houses["b"]
    assert "a1" in theirs.outsiders and theirs.partners_of("b1") == ["a1"]
    assert theirs.of("a1", "b1").bonds == [[told.now, None]] and theirs.of("a1", "b1").together == told.now


def test_a_bond_one_is_told_of_begins_anew_also_when_the_two_had_met_before() -> None:
    """They romped here long ago, and promised themselves to each other on a visit this home has forgotten. By the old days alone the bond
    would be over in the very step in which it is heard of."""
    for without in (None, "a bond it is told of begins anew"):
        told = partners(("a", "a1", "b1"), without=without)
        told.houses["b"].of("a1", "b1").together = 2
        told.now = 40
        told.meet("a", "b", surely=True, who=("a2", "b2"))
        told.houses["b"].a_day_passes(told.now + 1)
        assert told.houses["b"].partners_of("b1") == ([] if without else ["a1"])
        here = told.houses["b"].of("a1", "b1")
        assert without or here.together == here.apart == told.now


def test_a_death_that_is_told_counts_also_when_another_visit_began_in_the_same_second() -> None:
    """a1 comes, and then a2, whose home says that a1 has died. It isn't that old word of before a1 came."""
    for without in (None, "visits go by their order and not by the second"):
        told = partners(("a", "a1", "b1"), ("b", "a1", "b1"), without=without)
        told.meet("a", "b", surely=True, who=("a1", "b1"))
        told.houses["a"].dead.add("a1")
        told.meet("a", "b", surely=True, who=("a2", "b1"))
        assert told.houses["b"].free("b1") == (without is None)
    assert "higher number was taken in later" in real().classes["Visit"].fields["serial"].comment


def test_a_bond_that_was_over_before_anybody_here_heard_of_it_is_only_a_number() -> None:
    told = partners(("a", "a1", "b1"))
    told.houses["a"].of("a1", "b1").comes_to(2, 5)
    told.meet("a", "b", surely=True)
    assert told.houses["b"].of("a1", "b1").turns == 2 and told.houses["b"].of("a1", "b1").bonds == []


def test_news_of_a_pet_that_an_older_save_has_never_heard_of_does_nothing_until_it_is_there() -> None:
    told = partners(("a", "a1", "b9"))
    told.meet("a", "b", surely=True)
    assert not told.houses["b"].bonds and disagreements(told) == []
    told.houses["b"].pets.add("b9")  # an egg that was agreed on is claimed after all, and has the key it always had
    told.meet("a", "b", surely=True)
    assert told.houses["b"].partners_of("b9") == ["a1"], "each says it again whenever they meet"


def test_who_parted_and_promised_again_elsewhere_has_been_partners_all_along_here() -> None:
    told = partners(("a", "a1", "b1"), ("b", "a1", "b1"))
    for turns in (2, 3):
        told.houses["a"].of("a1", "b1").comes_to(turns, 5)
    told.meet("a", "b", surely=True)
    here = told.houses["b"].of("a1", "b1")
    assert here.turns == 3 and here.bonds == [[0, None]], "its partner is still its partner, and nothing was taken away"


def test_what_the_model_does_is_what_the_schema_says() -> None:
    o = real()
    told, turns, bonds = o.classes["BondTold"], o.classes["Relation"].fields["bondTurns"], o.classes["Relation"].fields["bonds"]
    assert "counts whatever the number is" in told.comment and "gets an Outsider with that key" in told.comment
    assert "whatever bondTurns is" in told.fields["hasDied"].comment and "comes late" in told.fields["hasDied"].comment
    assert "without any bonds" in turns.comment and "fewer than bondTurns speaks of" in bonds.comment


def test_the_story_tells_pips_home_what_it_never_heard() -> None:
    story = next(story for story in read_all(real())[0] if story.name == "Story_Promise")
    pips, brambles = story.worlds["PipsWorld"], story.worlds["BramblesWorld"]
    heard = [given["payload"]["shares"] for given in brambles.in_order() if given["payload"].cls.name == "VisitEvent"]
    lost = [given["payload"]["shares"] for given in pips.told["loses"]]
    told = [given["payload"] for given in pips.in_order() if given["payload"].cls.name == "BondTold"]
    assert [one["played"] for one in lost] == [heard[-1]["played"]] == ["Action_PromiseEachOther"]
    assert [one["bondTurns"] for one in told] == [one["bondTurns"] for one in lost] == [heard[-1]["bondTurns"]]
