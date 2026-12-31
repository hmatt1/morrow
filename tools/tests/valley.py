"""A small valley that is lived by docs/SIMULATION.md, section 18, and by nothing else: two herds of grazers, their hunters, a pet, and
boxes that can be put into one another. test_seams.py plays it through random sequences.

The method only knows what a save has: how many lives there are of each sort, and the creatures. What is really so of each single life is
written down beside that, where the method never looks, so that a life that is lived twice, or lost on the way, can be found out.

Each rule that hands something over can be left out by its name. Then some sequence has to go wrong, or it wouldn't be needed.
"""

from __future__ import annotations

import hashlib
import random
from collections import Counter
from collections.abc import Iterator
from dataclasses import dataclass, field

EVERY, SKIPS = 10, 45  # ticks from one change of the groups to the next, and while the world skips ahead
GROWN = 12  # ticks old before anybody has young
PLACES = ("meadow", "wood")
RULES = {
    "lives are lived up to now before they change hands",
    "food is an event of one change",
    "who is eaten is somebody real",
    "whoever is in something is let out before it goes",
    "a parent stays somebody",
    "one goes on when several become one",
    "head counts count everybody",
}


def draw(*what: object) -> float:
    """Chance, as a pure function of what is drawn for. A place in a list is never among it."""
    return int.from_bytes(hashlib.sha256(repr(what).encode()).digest()[:7]) / 2**56


def whole(amount: float, *what: object) -> int:
    """So many whole ones: a part of one is a draw, and never rounded up."""
    return int(amount) + (draw("part", *what) < amount - int(amount))


@dataclass(eq=False)
class Life:
    """What is really so of one life."""

    species: str
    genome: tuple[str, str]
    born: int
    lived: list[tuple[int, int]] = field(default_factory=list)
    ate: list[object] = field(default_factory=list)  # each a berry or a life, and no two ever the same
    died: str | None = None
    is_somebody: bool = False

    def sort(self) -> tuple:
        """All by which it could be told from others in its group. Whoever is the same in this is of one cohort."""
        return self.species, self.genome, self.born, len(self.ate)


@dataclass(eq=False)
class Group:
    id: int
    species: str
    place: str
    until: int
    changed: int
    counted: list[Life] = field(default_factory=list)  # who is in some cohort. The method only asks how many there are of each sort
    told: list[tuple] = field(default_factory=list)
    helping: dict[tuple, list] = field(default_factory=dict)  # only when food is no event: what a cohort got and hasn't eaten yet

    @property
    def ended(self) -> bool:
        return any(turn in ("Merged", "DiedOut") for turn, *_ in self.told)


@dataclass(eq=False)
class Box:
    id: int
    at: object


@dataclass(eq=False)
class Creature:
    id: int
    life: Life
    at: object
    group: Group | None = None
    is_pet: bool = False
    followed: bool = True
    named: bool = False
    had_young: bool = False
    helping: list = field(default_factory=list)

    @property
    def is_known(self) -> bool:
        return self.named or self.had_young


class Valley:
    def __init__(self, seed: int, pet: bool = True, without: str | None = None) -> None:
        assert without is None or without in RULES, without
        self.seed, self.without, self.now, self.next = seed, without, 0, 1
        self.all: list[Life] = []
        self.groups: list[Group] = []
        self.creatures: list[Creature] = []
        self.boxes = [Box(self.new_id(), "meadow"), Box(self.new_id(), "meadow")]
        self.stock: dict[str, list[int]] = {place: [] for place in PLACES}
        self.lying: list[int] = []
        self.berries = 0
        self.crowd: Counter[str] = Counter()
        self.pet_belongs = "meadow"
        for species, count, place in (("grazer", 9, "meadow"), ("grazer", 9, "wood"), ("hunter", 3, "meadow")):
            group = Group(self.new_id(), species, place, 0, 0, told=[("Began",)])
            self.groups.append(group)
            for index in range(count):
                self.begin(group, (f"{species}{index % 3}", f"{species}{index % 2}"))
        if pet:
            life = Life("grazer", ("pet", "pet"), 0, is_somebody=True)
            self.all.append(life)
            self.creatures.append(Creature(self.new_id(), life, "meadow", is_pet=True, named=True))
        for place in PLACES:
            self.bear(place, 6)
        self.count_crowd()

    # ---- What there is ----

    def new_id(self) -> int:
        self.next += 1
        return self.next - 1

    def begin(self, group: Group, genome: tuple[str, str]) -> None:
        life = Life(group.species, genome, self.now)
        self.all.append(life)
        group.counted.append(life)

    def bear(self, place: str, many: int) -> None:
        self.stock[place] += range(self.berries, self.berries + many)
        self.berries += many

    def place_of(self, at: object) -> str | None:
        """The place somebody or something is in, through whatever it is in or held by. None when that leads nowhere."""
        seen = []
        while not isinstance(at, str):
            if at in seen or (at not in self.boxes and at not in self.creatures):
                return None
            seen.append(at)
            at = at.at
        return at

    def there(self, group: Group) -> list[Creature]:
        """Who is part of a group one by one: for as long as they are where it is."""
        return [
            c for c in self.creatures if c.group is group and not c.life.died and (not c.followed or self.place_of(c.at) == group.place)
        ]

    def lives_in(self, group: Group) -> list[tuple[tuple, Life, Creature | None]]:
        """Each life of a group under a name that no order decides: which of how many there are of its sort, or its own id."""
        found, numbers = [], Counter()
        for life in sorted(group.counted, key=lambda life: repr(life.sort())):
            found.append(((group.id, life.sort(), numbers[life.sort()]), life, None))
            numbers[life.sort()] += 1
        return found + [((c.id,), c.life, c) for c in sorted(self.there(group), key=lambda c: c.id)]

    # ---- Time ----

    def settle(self, group: Group) -> None:
        """The lives of a group live up to now: those that are counted, and whoever was let go and is still somebody."""
        if group.until < self.now:
            for life in [*group.counted, *(c.life for c in self.there(group) if not c.followed)]:
                life.lived.append((group.until, self.now))
            group.until = self.now
        if self.without == "food is an event of one change":
            self.digest(group)

    def digest(self, group: Group) -> None:
        for sort, eaten in group.helping.items():
            for life, food in zip([life for life in group.counted if life.sort() == sort], eaten):
                life.ate.append(food)
        for c in self.there(group):
            c.life.ate += c.helping
            c.helping = []
        group.helping = {}

    def before_a_change_of_hands(self, group: Group) -> None:
        if self.without != "lives are lived up to now before they change hands":
            self.settle(group)

    def tick(self) -> None:
        for c in (c for c in self.creatures if c.followed and not c.life.died):
            c.life.lived.append((self.now, self.now + 1))
        self.now += 1

    # ---- What the player asks ----

    def follow(self, group: Group, sort: tuple) -> Creature:
        self.before_a_change_of_hands(group)
        # What it is told apart by can only have changed by food, and that is none of what it settled.
        life = next((life for life in group.counted if life.sort() == sort), group.counted[0])
        c = Creature(self.new_id(), life, group.place, group)
        if self.without == "food is an event of one change":
            c.helping = list(group.helping.get(life.sort(), ()))  # as a copy of all that its cohort has
        group.counted.remove(life)
        self.creatures.append(c)
        if self.without != "head counts count everybody":
            self.count_crowd()
        return c

    def follow_again(self, c: Creature) -> None:
        self.before_a_change_of_hands(c.group)
        c.followed = True

    def let_go(self, c: Creature) -> None:
        if c.is_pet or not c.followed or c.life.died:
            return
        place = self.place_of(c.at)
        self.let_out(c)
        c.at = place
        c.group = self.group_at(place, c)
        self.before_a_change_of_hands(c.group)
        if c.is_known:
            c.followed = False
        else:
            c.group.counted.append(c.life)
            self.creatures.remove(c)
        self.count_crowd()

    def group_at(self, place: str, c: Creature) -> Group:
        """The one it is part of from now on: its own if that is here, another of its kind here, or one that begins with it."""
        if c.group.place == place and not c.group.ended:
            return c.group
        here = [g for g in self.groups if (g.place, g.species) == (place, c.group.species) and not g.ended]
        if here:
            return min(here, key=lambda g: (-len(self.lives_in(g)), g.id))
        self.groups.append(Group(self.new_id(), c.group.species, place, self.now, self.now, told=[("Began",)]))
        return self.groups[-1]

    def let_out(self, holder: object) -> None:
        """Whoever and whatever is in something, or held by it, gets out into the place that is in."""
        if self.without == "whoever is in something is let out before it goes":
            return
        place = self.place_of(holder.at)
        for one in [*self.creatures, *self.boxes]:
            if one.at is holder:
                one.at = place

    def remove(self, box: Box) -> None:
        self.let_out(box)
        self.boxes.remove(box)

    def die(self, c: Creature, of: str) -> None:
        self.let_out(c)
        c.life.died = of

    def walk(self, c: Creature, place: str) -> None:
        """By itself. It puts down what it holds, and gets out of what it is in."""
        self.let_out(c)
        c.at = place

    def skip(self, to: int) -> None:
        """All the time between is crossed, with what is left at its end as one more change."""
        if any(c.is_pet and not c.life.died for c in self.creatures):
            return
        for c in list(self.creatures):
            self.let_go(c)
        while self.now < to:
            self.now = min(self.now + SKIPS, to)
            for group in self.groups:
                self.settle(group)
            self.change()

    # ---- A change of the groups ----

    def change(self) -> None:
        """All of it is settled from how it finds them."""
        found = [group for group in sorted(self.groups, key=lambda g: g.id) if not group.ended]
        days = {group.id: self.now - group.changed for group in found}
        for place in PLACES:
            self.share_berries(place, [g for g in found if (g.place, g.species) == (place, "grazer")], days)
            self.hunt([g for g in found if g.place == place], days)
        for group in found:
            self.lose_some(group, days[group.id])
        for group in found:
            self.have_young(group, days[group.id])
        for place in PLACES:
            self.bear(place, whole(4 * EVERY / 10, self.seed, "bushes", self.now, place))
        for group in found:
            self.roam(group, days[group.id])
        self.become_one()
        for group in (g for g in found if not g.ended and not g.counted and not self.there(g)):
            elsewhere = sorted((c for c in self.creatures if c.group is group and not c.life.died), key=lambda c: c.id)
            if elsewhere:  # nobody is left here but one that went elsewhere, and is all there is of it
                group.place = self.place_of(elsewhere[0].at)
                group.told.append(("Moved", group.place))
            else:
                group.told.append(("DiedOut",))
        for group in found:
            group.changed = self.now
        self.count_crowd()

    def share_berries(self, place: str, groups: list[Group], days: dict[int, int]) -> None:
        wants = []
        for group in groups:
            for name, life, c in self.lives_in(group):
                for unit in range(whole(0.15 * days[group.id], self.seed, "wants", self.now, name)):
                    if draw(self.seed, "gets at", self.now, name, unit) < (0.4 if "grazer2" in life.genome else 0.9):
                        wants.append((draw(self.seed, "goes first", self.now, name, unit), name, life, c, group))
        for pet in (c for c in self.creatures if c.is_pet and self.place_of(c.at) == place):
            wants += [(draw(self.seed, "goes first", self.now, pet.id, unit), (pet.id,), None, pet, None) for unit in range(2)]
        given = sorted(wants, key=lambda want: (want[0], repr(want[1])))[: len(self.stock[place])]
        meals: list[tuple[Life, int]] = []
        for _, _, life, c, group in given:
            berry = self.stock[place].pop()
            if life is None:
                self.lying.append(berry)  # laid out for a pet, which eats it or not
            elif self.without == "food is an event of one change":
                (c.helping if c else group.helping.setdefault(life.sort(), [])).append(berry)
            else:
                meals.append((life, berry))
        for life, berry in meals:
            life.ate.append(berry)

    def hunt(self, groups: list[Group], days: dict[int, int]) -> None:
        prey = [one for g in groups if g.species == "grazer" for one in self.lives_in(g)]
        hunters = [(name, life, g) for g in groups if g.species == "hunter" for name, life, _ in self.lives_in(g)]
        goes = [
            (name, life, unit) for name, life, g in hunters for unit in range(whole(0.15 * days[g.id], self.seed, "hunts", self.now, name))
        ]
        reach = {name: 0.0 if "grazer1" in life.genome else 0.8 for name, life, _ in prey}
        if self.without == "who is eaten is somebody real":
            # As many as there are on the average, whoever can be caught.
            awarded = min(len(prey), round(len(goes) * sum(reach.values()) / max(1, len(reach)) + 0.5))
            caught = [one for one in prey if reach[one[0]] > 0][:awarded]
            for (_, hunter, _), index in zip(goes, range(awarded)):
                hunter.ate.append(caught[index][1] if index < len(caught) else object())
        else:
            left, caught = list(prey), []
            for name, hunter, unit in sorted(goes, key=lambda go: draw(self.seed, "goes first", self.now, go[0], go[2])):
                if left:
                    met = left[int(draw(self.seed, "meets", self.now, name, unit) * len(left))]
                    if draw(self.seed, "catches", self.now, name, unit) < reach[met[0]]:
                        left.remove(met)
                        caught.append(met)
                        hunter.ate.append(met[1])
        self.end([(life, c) for _, life, c in caught], groups, "eaten")

    def end(self, lost: list[tuple[Life, Creature | None]], groups: list[Group], of: str) -> None:
        for life, c in lost:
            if c:
                self.die(c, of)
            else:
                life.died = of
                next(g for g in groups if life in g.counted).counted.remove(life)

    def lose_some(self, group: Group, days: int) -> None:
        chance = {name: 0.004 if life.ate else 0.012 for name, life, _ in self.lives_in(group)}
        lost = [
            (life, c)
            for name, life, c in self.lives_in(group)
            if draw(self.seed, "perils", self.now, name) < 1 - (1 - chance[name]) ** days
        ]
        self.end(lost, [group], "peril")

    def have_young(self, group: Group, days: int) -> None:
        grown = [one for one in self.lives_in(group) if one[1].born <= self.now - GROWN]
        born = []
        for name, first, c in grown:
            for number in range(whole(0.012 * days, self.seed, "young", self.now, name)):
                origin = (self.now, name, number)
                if others := [one for one in grown if one[0] != name]:
                    _, second, other = others[int(draw(self.seed, "second parent", origin) * len(others))]
                    born.append(tuple(p.genome[draw(self.seed, "passed on", origin, side) < 0.5] for side, p in enumerate((first, second))))
                    for parent in (one for one in (c, other) if one):
                        parent.life.is_somebody = True
                        parent.had_young = self.without != "a parent stays somebody"
        for genome in born:
            self.begin(group, genome)

    def roam(self, group: Group, days: int) -> None:
        other = PLACES[1 - PLACES.index(group.place)]
        movable = [(name, life, c) for name, life, c in self.lives_in(group) if c is None or not c.followed]
        if group.species == "grazer":  # they go together
            going = movable if movable and draw(self.seed, "roams", self.now, group.id) < 0.03 * days else []
        else:
            going = [one for one in movable if draw(self.seed, "roams", self.now, one[0]) < 0.02 * days]
        if going and len(going) == len(self.lives_in(group)):
            group.place = other
            group.told.append(("Moved", other))
            parted = group
        elif going:
            parted = Group(self.new_id(), group.species, other, self.now, self.now, told=[("Began", group.id)])
            self.groups.append(parted)
            group.told.append(("Parted", parted.id))
        for _, life, c in going:
            if c:
                c.at, c.group = other, parted
            elif parted is not group:
                group.counted.remove(life)
                parted.counted.append(life)

    def become_one(self) -> None:
        """Every two in one place that live alike draw. All that are linked by that become one, and the largest of them goes on."""
        open_groups = sorted((g for g in self.groups if not g.ended and self.lives_in(g)), key=lambda g: g.id)
        pairs = [(a, b) for a in open_groups for b in open_groups if a.id < b.id and (a.place, a.species) == (b.place, b.species)]
        pairs = [(a, b) for a, b in pairs if draw(self.seed, "mixes", self.now, a.id, b.id) < 0.5]
        size = {g.id: len(self.lives_in(g)) for g in open_groups}
        if self.without == "one goes on when several become one":
            for a, b in pairs:
                small, large = sorted((a, b), key=lambda g: (size[g.id], -g.id))
                self.go_over(small, large)
            return
        linked = {g.id: {g.id} for g in open_groups}
        for a, b in pairs:
            both = linked[a.id] | linked[b.id]
            linked |= dict.fromkeys(both, both)
        by_id = {g.id: g for g in open_groups}
        for together in {frozenset(ids) for ids in linked.values() if len(ids) > 1}:
            survivor = min(together, key=lambda id: (-size[id], id))
            for id in sorted(together - {survivor}):
                self.go_over(by_id[id], by_id[survivor])

    def go_over(self, group: Group, into: Group) -> None:
        into.counted += group.counted
        group.counted = []
        for c in (c for c in self.creatures if c.group is group):
            c.group = into
        group.told.append(("Merged", into.id))

    def count_crowd(self) -> None:
        self.crowd = Counter()
        for group in self.groups:
            self.crowd[group.place] += len(group.counted)

    # ---- What always has to be so ----

    def check(self) -> None:
        held = [life for group in self.groups for life in group.counted] + [c.life for c in self.creatures]
        assert len(held) == len(set(map(id, held))), "nobody is there twice"
        assert {id(life) for life in self.all if not life.died} <= set(map(id, held)), "nobody is lost"
        for group in self.groups:
            assert group.until <= self.now and not any(life.died for life in group.counted)
            assert not group.ended or not self.lives_in(group), "a group that is no more has no lives"
            assert sum(turn in ("Merged", "DiedOut") for turn, *_ in group.told) <= 1, "a group ends once"
        self.check_time()
        self.check_food()
        for life in (life for life in self.all if life.is_somebody):
            assert any(c.life is life for c in self.creatures), "nobody who is somebody is ever dissolved"
        for c in (c for c in self.creatures if not c.life.died):
            assert self.place_of(c.at) in PLACES, "nobody is left nowhere"
        for box in self.boxes:
            assert self.place_of(box.at) in PLACES, "and nothing is"
        for pet in (c for c in self.creatures if c.is_pet):
            assert not pet.life.died and pet.group is None, "a pet is never eaten and never one of many"
            assert self.place_of(pet.at) == self.pet_belongs, "nobody but its player moves a pet"
        everybody = [g.place for g in self.groups for _ in g.counted] + [c.at for c in self.creatures if not c.life.died]
        for place in PLACES:
            counted = [c for c in self.creatures if not c.life.died and self.place_of(c.at) == place]
            assert self.crowd[place] + len(counted) == sum(self.place_of(at) == place for at in everybody), "a head count counts everybody"

    def check_time(self) -> None:
        up_to = {id(life): group.until for group in self.groups for life in group.counted}
        up_to |= {id(c.life): self.now if c.followed else c.group.until for c in self.creatures}
        for life in (life for life in self.all if not life.died):
            at = life.born
            for start, end in life.lived:
                assert start == at, f"a life was lived up to {at}, and goes on at {start}"
                at = end
            assert at == max(life.born, up_to[id(life)]), "no time is left out"

    def check_food(self) -> None:
        eaten = [food for life in self.all for food in life.ate]
        waiting = [food for g in self.groups for some in g.helping.values() for food in some] + [
            f for c in self.creatures for f in c.helping
        ]
        berries = (
            [food for food in [*eaten, *waiting] if isinstance(food, int)] + [b for some in self.stock.values() for b in some] + self.lying
        )
        assert sorted(berries) == list(range(self.berries)), "each berry is in one place: on its bush, laid out, or in whoever ate it"
        lives = [food for food in eaten if not isinstance(food, int)]
        victims = [life for life in self.all if life.died == "eaten"]
        assert Counter(map(id, lives)) == Counter(map(id, victims)), "as many are eaten as die of it, and they are the same ones"

    def summary(self) -> list[object]:
        """All that is so, in an order of its own, to compare two valleys by."""
        groups = [(g.id, g.place, g.until, g.changed, g.told, sorted(repr(life.sort()) for life in g.counted)) for g in self.groups]
        creatures = [(c.id, c.life.sort(), c.life.died, c.followed, c.named, c.had_young, self.place_of(c.at)) for c in self.creatures]
        return [sorted(groups, key=repr), sorted(creatures, key=repr), {p: len(self.stock[p]) for p in PLACES}, self.crowd, len(self.lying)]


def asked(valley: Valley, chance: random.Random) -> None:
    """One thing that a player or a creature does, whichever is drawn. It is chosen by names, never by where something is in a list."""
    ours = sorted((c for c in valley.creatures if not c.is_pet and not c.life.died), key=lambda c: c.id)
    followed, others = [c for c in ours if c.followed], [c for c in ours if not c.followed]
    groups = sorted((g for g in valley.groups if g.counted), key=lambda g: g.id)
    pet = next((c for c in valley.creatures if c.is_pet), None)
    boxes = sorted(valley.boxes, key=lambda b: b.id)
    step = chance.randrange(12)
    if step <= 2 and groups:
        group = chance.choice(groups)
        valley.follow(group, chance.choice(sorted({life.sort() for life in group.counted})))
    elif step <= 4 and followed:
        valley.let_go(chance.choice(followed))
    elif step == 5 and followed:
        c = chance.choice(followed)
        c.named = c.life.is_somebody = True
    elif step == 6 and others:
        valley.follow_again(chance.choice(others))
    elif step == 7 and followed:
        valley.walk(chance.choice(followed), chance.choice(PLACES))
    elif step == 8 and pet and boxes:
        box = chance.choice(boxes)
        if valley.place_of(box.at) != valley.pet_belongs:
            box.at = valley.pet_belongs  # the player brings it, empty or not. Whoever else is in it comes along
            return
        pet.at = box
        inner = next((b for b in boxes if b is not box), None)
        if inner and inner.at is not box and valley.place_of(inner.at) == valley.pet_belongs:
            box.at = inner
    elif step == 9 and followed and boxes:
        c, box = chance.choice(followed), chance.choice(boxes)
        if valley.place_of(c.at) == valley.place_of(box.at) and c.at is not box:
            box.at = c
    elif step == 10 and boxes and chance.random() < 0.4:
        valley.remove(chance.choice(boxes))
        valley.boxes.append(Box(valley.new_id(), chance.choice(PLACES)))
    elif step == 11 and followed and chance.random() < 0.3:
        valley.die(chance.choice(followed), "an ailment")


def lived(seed: int, ticks: int = 80, pet: bool = True, without: str | None = None, shuffled: bool = False) -> Iterator[Valley]:
    """A valley at each moment of its life. What is asked takes effect after the groups are settled and before they change."""
    valley, chance, order = Valley(seed, pet, without), random.Random(seed), random.Random(seed + 1)
    while valley.now < ticks:
        valley.tick()
        changes = valley.now % EVERY == 0
        for group in valley.groups if changes else ():
            valley.settle(group)
        for _ in range(chance.choice((0, 1, 1, 2))):
            asked(valley, chance)
            yield valley
        if changes:
            valley.change()
        elif not pet and chance.random() < 0.03:
            valley.skip(valley.now + chance.randint(1, 2 * SKIPS + 7))
        if shuffled:
            for some in (valley.groups, valley.creatures, valley.boxes, *(group.counted for group in valley.groups)):
                order.shuffle(some)
        yield valley
