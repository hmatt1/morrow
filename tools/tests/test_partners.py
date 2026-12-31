"""Partners in two homes: whatever phones lose, repeat, delay and forget, both come to say the same of a bond, as docs/SIMULATION.md has it.

What a home can say is read from the ontology, and so is how many partners somebody can have and how long a bond lasts by itself. So what is
taken out there is missing here."""

from __future__ import annotations

import copy
import random
from dataclasses import dataclass, field

from conftest import real
from morrow_ontology.stories import read_all


def message() -> set[str]:
    """What a home has words for when it speaks of a bond."""
    return set(real().classes["BondTold"].fields)


def at_once() -> int:
    return real().entry("WorldRules_Standard")["partnersAtOnce"]


@dataclass
class Between:
    """What one home has saved of two: the number of turns, and when they last did something together."""

    turns: int = 0
    together: int = 0

    @property
    def partners(self) -> bool:
        return self.turns % 2 == 1


@dataclass
class House:
    """All that one home knows of bonds. The first letter of a pet's name says where it lives."""

    name: str
    pets: tuple[str, ...]
    bonds: dict[frozenset[str], Between] = field(default_factory=dict)
    dead: set[str] = field(default_factory=set)
    # What the page doesn't say, to see that the model would notice
    goes_by_the_last: bool = False

    def of(self, one: str, other: str) -> Between:
        return self.bonds.setdefault(frozenset((one, other)), Between())

    def partners_of(self, pet: str) -> list[str]:
        """A death ends a bond by itself, and nobody writes that."""
        found = [next(iter(two - {pet})) for two, between in self.bonds.items() if pet in two and between.partners]
        return [one for one in found if one not in self.dead and pet not in self.dead]

    def free(self, pet: str, besides: str = "") -> bool:
        return pet not in self.dead and len([one for one in self.partners_of(pet) if one != besides]) < at_once()

    def says(self, theirs: str) -> list[dict[str, object]]:
        """Of every two of the two homes who ever were partners, how it is by now."""
        told = []
        for two, between in self.bonds.items():
            here, there = next((p for p in two if p in self.pets), None), next((p for p in two if p[0] == theirs), None)
            if here and there and between.turns:
                says = {"bondOf": here, "bondWith": there, "bondTurns": between.turns, "hasDied": here in self.dead}
                told.append({key: value for key, value in says.items() if key in message()})
        return told

    def hears(self, told: dict[str, object], now: int) -> dict[str, object] | None:
        """Takes what counts, and says so at once when it comes to something else than it was told."""
        theirs, ours, turns = str(told["bondOf"]), str(told["bondWith"]), int(told["bondTurns"])
        if told["hasDied"]:
            self.dead.add(theirs)
        between = self.of(ours, theirs)
        if turns <= between.turns and not self.goes_by_the_last:
            return None
        between.turns, between.together = turns, now
        if between.partners and not self.free(ours, besides=theirs) and ours not in self.dead:
            between.turns += 1
            return next(one for one in self.says(theirs[0]) if (one["bondOf"], one["bondWith"]) == (ours, theirs))
        return None

    def a_day_passes(self, now: int) -> None:
        kept = real().entry("WorldRules_Standard")["bondsKeptDays"]
        for between in (between for between in self.bonds.values() if between.partners and now - between.together > kept):
            between.turns += 1


@dataclass
class Homes:
    """Some homes whose pets promise themselves to each other, part and die."""

    chance: random.Random
    houses: dict[str, House]
    now: int = 0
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

    def meet(self, one: str, other: str, surely: bool = False) -> None:
        for sender, to in ((one, other), (other, one)):
            for told in self.houses[sender].says(to):
                self.deliver(to, told, surely)

    def agree(self, one: str, other: str, begins: bool) -> None:
        """Both are there, and each answers for its own. What they agree on says which turn it is, and one of the two can miss that."""
        houses = [self.houses[one[0]], self.houses[other[0]]]
        both = [house.of(one, other) for house in houses]
        if begins and (any(between.partners for between in both) or not (houses[0].free(one) and houses[1].free(other))):
            return
        if not begins and not both[0].partners:
            return
        turns = max(between.turns for between in both) + 1
        turns += turns % 2 != begins
        missed = self.chance.choice([None, None, None, 0, 1])
        for index, between in enumerate(both):
            if index != missed or houses[0] is houses[1]:
                between.turns, between.together = turns, self.now

    def anything(self) -> None:
        pick = self.chance.random()
        one, other = self.chance.sample(list(self.houses), 2)
        if pick < 0.35:
            self.meet(one, other)
        elif pick < 0.62:
            pets = self.chance.sample([pet for house in self.houses.values() for pet in house.pets], 2)
            self.agree(*pets, begins=self.chance.random() < 0.7)
        elif pick < 0.72:
            self.saves.setdefault(one, []).append(copy.deepcopy(self.houses[one]))
        elif pick < 0.8 and self.saves.get(one):
            self.houses[one] = copy.deepcopy(self.chance.choice(self.saves[one]))
        elif pick < 0.81:
            self.houses[one].dead.add(self.chance.choice(self.houses[one].pets))
        elif self.waiting:
            to, told = self.waiting.pop(self.chance.randrange(len(self.waiting)))
            self.deliver(to, told, surely=True)
        self.now += self.chance.choice([0, 1, 3, 20])
        for house in self.houses.values():
            house.a_day_passes(self.now)

    def all_meet(self) -> None:
        """Everybody meets everybody, and for once no word is lost."""
        for _ in range(3):
            for one in self.houses:
                for other in (other for other in self.houses if other > one):
                    self.meet(one, other, surely=True)


def homes(seed: int, goes_by_the_last: bool = False) -> Homes:
    built = {
        name: House(name, pets, goes_by_the_last=goes_by_the_last)
        for name, pets in (("a", ("a1", "a2")), ("b", ("b1",)), ("c", ("c1", "c2")))
    }
    return Homes(random.Random(seed), built)


def disagreements(told: Homes) -> list[tuple[str, str]]:
    """Bonds of which two homes don't say the same."""
    found = set()
    for house in told.houses.values():
        for two, between in house.bonds.items():
            for other in (other for other in told.houses.values() if other.name in {pet[0] for pet in two}):
                if other.bonds.get(two, Between()).turns != between.turns:
                    found.add(tuple(sorted(two)))
    return sorted(found)


def crowded(told: Homes) -> list[str]:
    """Whoever has more partners than anybody can have, by what its own home says."""
    return [pet for house in told.houses.values() for pet in house.pets if len(house.partners_of(pet)) > at_once()]


def test_two_homes_come_to_say_the_same_whatever_was_lost_repeated_late_or_forgotten() -> None:
    apart = lasting = 0
    for seed in range(400):
        told = homes(seed)
        for _ in range(60):
            told.anything()
            assert crowded(told) == [], seed
        apart += bool(disagreements(told))
        told.all_meet()
        assert disagreements(told) == [] and crowded(told) == [], seed
        lasting += any(house.partners_of(pet) for house in told.houses.values() for pet in house.pets)
    assert apart > 100 and lasting > 100, "until they meet they often say something different, and bonds do last"


def partners(*lasting: tuple[str, str, str], goes_by_the_last: bool = False) -> Homes:
    """Homes that know of these bonds: which home, and between whom."""
    told = homes(1, goes_by_the_last)
    for home, one, other in lasting:
        told.houses[home].of(one, other).turns = 1
    return told


def test_what_came_later_is_never_undone_by_what_was_forgotten() -> None:
    """Two have parted, and only one home heard it. The other goes on from a save in which they are partners, and still learns of it."""
    for goes_by_the_last in (False, True):
        told = partners(("a", "a1", "b1"), ("b", "a1", "b1"), goes_by_the_last=goes_by_the_last)
        told.houses["b"].of("a1", "b1").turns = 2
        told.meet("a", "b", surely=True)
        there = {house.of("a1", "b1").turns for house in (told.houses["a"], told.houses["b"])}
        assert there == ({1} if goes_by_the_last else {2}), "whoever went by what was said last would make them partners again"


def test_whoever_found_somebody_else_meanwhile_keeps_that_one_in_both_homes() -> None:
    """Its phone had forgotten the first. Both homes come to say that this one is over, and the second stays."""
    told = partners(("b", "a1", "b1"), ("a", "a1", "a2"))
    told.meet("a", "b", surely=True)
    ours, theirs = told.houses["a"], told.houses["b"]
    assert ours.partners_of("a1") == ["a2"] and theirs.partners_of("b1") == []
    assert ours.of("a1", "b1").turns == theirs.of("a1", "b1").turns == 2


def test_somebody_whose_partner_never_comes_back_is_free_again_by_time_alone() -> None:
    house, kept = partners(("a", "a1", "b1")).houses["a"], real().entry("WorldRules_Standard")["bondsKeptDays"]
    house.a_day_passes(int(kept))
    assert house.partners_of("a1") == ["b1"]
    house.a_day_passes(int(kept) + 1)
    assert house.free("a1") and house.of("a1", "b1").turns == 2, "and that there was one is remembered"
    asked = {name for cls in real().kinds_of("Request") for name in cls.fields}
    assert not asked & {"bondTurns", "bonds", "hasDied"}, "no player ever ends one"


def test_a_death_ends_a_bond_on_both_sides_and_nobody_writes_it() -> None:
    told = partners(("a", "a1", "b1"), ("b", "a1", "b1"))
    ours, theirs = told.houses["a"], told.houses["b"]
    ours.dead.add("a1")
    assert theirs.partners_of("b1") == ["a1"], "nobody has told them yet"
    told.meet("a", "b", surely=True)
    assert theirs.free("b1") and theirs.of("a1", "b1").turns == ours.of("a1", "b1").turns == 1


def test_the_story_tells_pips_home_what_it_never_heard() -> None:
    story = next(story for story in read_all(real())[0] if story.name == "Story_Promise")
    pips, brambles = story.worlds["PipsWorld"], story.worlds["BramblesWorld"]
    heard = [given["payload"]["shares"] for given in brambles.in_order() if given["payload"].cls.name == "VisitEvent"]
    lost = [given["payload"]["shares"] for given in pips.told["loses"]]
    told = [given["payload"] for given in pips.in_order() if given["payload"].cls.name == "BondTold"]
    assert [one["played"] for one in lost] == [heard[-1]["played"]] == ["Action_PromiseEachOther"]
    assert [one["bondTurns"] for one in told] == [one["bondTurns"] for one in lost] == [heard[-1]["bondTurns"]]
