// simulation/feeling.py: what reaches whom, and what that does. Surrounding, Physiology and Wearing (sections 4, 5 and 6).

extension World {
    /// A draw for one thing and nothing else (section 6, Chance).
    func chance(_ system: System.Does, _ second: Int, _ entity: EntityID, _ purpose: String, _ about: Drawn...) -> Double {
        draw.cut(to: 0)
        draw.add(seed); draw.add(system.rawValue); draw.add(second); draw.add(entity); draw.add(purpose)
        for one in about { one.add(to: draw) }
        return draw.number()
    }

    @discardableResult func beginThing(_ kind: Def, _ at: Where) -> Thing {
        let thing = Thing(serial(), rules)
        thing.kind = kind; thing.at = at
        start(thing)
        add(thing)
        return thing
    }
    /// Gives a thing or a place the levels its kind begins with.
    func start(_ one: Receptive) { for i in rules.kind(one.kind).starts { one.states[rules.starts[i].state] = rules.starts[i].level } }
    /// Brings new things of a kind into the world, as they begin (section 8, makes).
    func make(_ making: Living.Making, _ at: Where) { for _ in 0..<making.howMany { beginThing(making.kind, at) } }
}

// ---- Giving off ----

extension Look {
    /// The level at which an emission goes out, or nothing when it doesn't (section 5). Self is whoever or whatever gives it.
    @inline(__always) func given(_ e: Emission, _ giver: EntityID, _ roles: Roles, _ how: Double? = nil) -> Double? {
        if !e.tests.isEmpty && !passes(e.tests, giver, roles) { return nil }
        return e.factors.isEmpty ? e.level : e.level * product(e.factors, giver, roles, how)
    }
}

/// The same signal from one source to one receiver is one exposure, at its highest level.
@inline(__always) func noteDown(_ mine: inout Heap<Exposure>, _ one: Exposure) {
    for i in mine.indices where mine.base[i].source == one.source && mine.base[i].signal == one.signal {
        if mine.base[i].level < one.level { mine.base[i] = one }
        return
    }
    mine.append(one)
}

/// Exposures in the one order in which they are always gone through: by signal and then by source.
private func sortInPlace(_ all: Heap<Exposure>) {
    let a = all.base
    for i in 0..<all.count {
        let one = a[i]
        var j = i
        while j > 0 && (one.signal, one.source) < (a[j - 1].signal, a[j - 1].source) { a[j] = a[j - 1]; j -= 1 }
        a[j] = one
    }
}

extension World {
    /// Who gets what an action gives off, each with the participants as that one sees them: a rival is the Other in what reaches it.
    func receivers(_ to: Receiver, _ roles: Roles, _ there: [Creature], _ give: (EntityID, Roles) -> Void) {
        switch to {
        case .bystanders: for c in there where c.id != roles.doer && !isWith(roles, c.id) { give(c.id, roles) }
        case .other:
            let rivals = rivals(roles)
            if roles.other != nobody && !rivals.contains(roles.other) { give(roles.other, roles) }
            for who in (rivals.contains(roles.other) ? [roles.other] : []) + rivals { var seen = roles; seen.other = who; give(who, seen) }
        case .doer: if roles.doer != nobody { give(roles.doer, roles) }
        case .thing: if roles.thing != nobody { give(roles.thing, roles) }
        case .tool: if roles.tool != nobody { give(roles.tool, roles) }
        case .place: if roles.place != nobody { give(roles.place, roles) }
        default: break
        }
    }
}

// ---- Surrounding ----

/// One boundary of it: happenings start and end, and then every exposure of the coming step is worked out.
struct Surrounding {
    let world: World, rules: Rules, look: Look, second: Int

    func run() {
        let count = rules.signals.count
        world.cycles.update(repeating: 0.0, count: count)
        for c in rules.cycles { world.cycles[c.signal] = world.strength(of: c, at: second) }
        for place in world.places { place.heard.update(from: world.cycles, count: count) }
        look.listens = true; look.second = second
        endHappenings()
        holdOccasions()
        beginByChance()
        expose()
    }

    // ---- Happenings ----

    private func endHappenings() {
        for one in world.underWay.sorted(by: { $0.serial < $1.serial }) where one.end <= second {
            leave(one, atStart: false)
            world.underWay.removeAll { $0.serial == one.serial }
            world.occurrences.append(Occurrence(serial: one.serial, event: one.happening, roles: one.roles, place: one.place, start: one.start, second: second, outcome: .completed, standings: nil))
        }
    }

    private func begin(_ e: Happening, _ place: EntityID, _ roles: Roles, _ about: [Drawn]) {
        let serial = world.serial()
        let draw = Draw()
        draw.add(world.seed); draw.add(System.Does.surrounding.rawValue); draw.add(second); draw.add(nobody); draw.add("lasts"); draw.add(rules.book.names[e.def])
        for one in about { one.add(to: draw) }
        let one = UnderWay(serial: serial, happening: e.def, place: place, roles: roles, start: second, end: second + between(draw.number(), e.shortest, e.longest))
        world.underWay.append(one)
        leave(one, atStart: true)
    }

    /// What a happening makes is put in its place, or in every place when it reaches the World.
    private func leave(_ one: UnderWay, atStart: Bool) {
        for i in rules.happening(one.happening).makes where rules.makings[i].atStart == atStart {
            let making = rules.makings[i]
            for place in one.place != nobody ? [one.place] : world.places.map(\.id) { world.make(making, .inPlace(place)) }
        }
    }

    private func beginByChance() {
        if second % rules.world.chanceEvery != 0 { return }
        for e in rules.happenings.all where !e.chance.isNaN {
            let chance = e.chance
            for i in 0..<(e.everywhere ? 1 : world.places.count) {
                let place = e.everywhere ? nobody : world.places[i].id, roles = Roles(place: place)
                if !look.passes(e.onlyWhen, place, roles) || world.underWay.contains(where: { $0.happening == e.def && $0.place == place }) { continue }
                let about: Drawn = place == nobody ? "everywhere" : .number(place)
                if world.chance(.surrounding, second, nobody, "begins", .word(rules.book.names[e.def]), about) < chance { begin(e, place, roles, [about]) }
            }
        }
    }

    // ---- Birthdays and holidays ----

    private func holdOccasions() {
        let today = localDay(world.createdAt, world.offset, second)
        if world.settledDays == (today, world.memories) { return }
        var settled = true
        if world.occasions.today != today {
            world.occasions = OccasionNotes(today: today)
            world.occasions.dates = rules.happenings.all.map { if case .date(let month, let day) = $0.comes { lastDate(month, day, today) } else { nil } }
        }
        for at in rules.happenings.indices {
            let e = rules.happenings.base + at
            switch e.pointee.comes {
            case .byChance: continue
            case .date:
                let fell = world.occasions.dates[at]
                for place in e.pointee.everywhere ? [nobody] : world.places.map(\.id) { settled = hold(e.pointee, fell, today, place, place, Roles(place: place), Occasion(happening: e.pointee.def, place: place, who: nobody, with: nobody)) && settled }
            case .onHatching(let months): for c in world.living { if c.hatched != nil, let first = c.hatchedDay { settled = remember(e.pointee, c, first, nobody, months, today) && settled } }
            case .onMeeting(let months): for c in world.living { for two in c.relations { if let first = two.day { settled = remember(e.pointee, c, first, two.whom, months, today) && settled } } }
            case .onLosing(let months): for c in world.living { for two in c.relations { if let first = world.creature(two.whom)?.death?.day ?? world.stranger(two.whom)?.passedDay { settled = remember(e.pointee, c, first, two.whom, months, today) && settled } } }
            }
        }
        // Until tomorrow, or until there is something new to remember, all of this would come to nothing.
        if settled { world.settledDays = (today, world.memories) }
    }
    private func remember(_ e: Happening, _ c: Creature, _ first: Int, _ whom: EntityID, _ months: Int, _ today: Int) -> Bool {
        let key = first << 12 | months
        let fell: Int?
        if let kept = world.occasions.months[key] { fell = kept } else { fell = lastMonth(first, months, today); world.occasions.months[key] = .some(fell) }
        let here = world.place(of: c.id)
        return hold(e, fell, today, here, c.id, Roles(doer: c.id, other: whom, place: here), Occasion(happening: e.def, place: nobody, who: c.id, with: whom))
    }

    /// Whether that was settled already, so that nothing came of looking.
    private func hold(_ e: Happening, _ fell: Int?, _ today: Int, _ place: EntityID, _ who: EntityID, _ roles: Roles, _ key: Occasion) -> Bool {
        let held = world.calendar[key]
        if let held, fell == nil || fell! <= held { return true }
        var becomes = held ?? today - 1
        if let fell, fell > becomes {
            if fell < today - 1 { becomes = fell } else if look.passes(e.onlyWhen, who, roles) {
                // Python draws for the key as it is, and what is missing in it is the word None.
                begin(e, place, roles, [key.place, key.who, key.with].map { $0 == nobody ? "None" : .number($0) })
                becomes = fell
            }
        }
        if becomes != held { world.calendar[key] = becomes }
        return false
    }

    // ---- Exposures ----

    func reach(_ who: EntityID, _ one: Exposure) { if let row = world.row(who) { noteDown(&row.pointee.incoming, one) } }

    /// What is left of something after every thing that has either the giver or the receiver inside it, and not both.
    private func through(_ one: [EntityID], _ other: [EntityID]) -> Double {
        if one.isEmpty && other.isEmpty { return 1.0 }
        var level = 1.0
        for thing in Set(one).symmetricDifference(other).sorted() { level *= look.product(rules.kind(look.kind(thing)).letsThrough, thing) }
        return level
    }

    private func expose() {
        world.seeWhoIsWhere()
        for place in world.places { place.row.pointee.incoming.clear(); place.toCreatures.clear(); place.toThings.clear() }
        for c in world.living { c.row.pointee.incoming.clear() }
        for t in world.there { t.row.pointee.incoming.clear() }
        // First cycles, to every place.
        for c in rules.cycles { for place in world.places { reach(place.id, Exposure(signal: c.signal, source: place.id, level: world.cycles[c.signal], emitter: c.def, dimensions: 0, roles: Roles(place: place.id))) } }
        // Then happenings.
        for one in world.underWay { fromHappening(one) }
        // Then places, which read nothing but those two.
        for place in world.places { fromPlace(place) }
        // Then everything else, and none of that reads a signal.
        for c in world.living { if let doing = c.doing { fromActivity(c.id, doing) } }
        for c in world.caretakers { if let doing = c.doing { fromActivity(c.id, doing) }; for one in c.emergencies { fromActivity(c.id, one) } }
        if let playing = world.playing { fromVisit(playing.activity) }
        for thing in world.there {
            let kind = rules.kind(thing.kind)
            // What only whoever is inside or holds it would get, nobody gets from a thing that is empty and that nobody holds.
            if !kind.emits.isEmpty && (kind.givesAround || thing.at.holder != nobody || isFilled(thing.id)) { fromThing(thing, kind) }
        }
        for c in world.living {
            for ailment in c.ailments where ailment.ended == nil {
                for i in rules.illness(ailment.illness).emits {
                    let e = rules.emissions[i], roles = Roles(doer: c.id)
                    guard let level = look.given(e, c.id, roles) else { continue }
                    for near in world.place(world.place(of: c.at))!.creatures where near !== c { noteDown(&near.row.pointee.incoming, Exposure(signal: e.signal, source: ailment.serial, level: level, emitter: ailment.illness, dimensions: e.dimensions, roles: roles)) }
                }
            }
        }
        for after in world.afterEffects {
            if world.creature(after.receiver)?.death != nil || world.thing(after.receiver)?.gone != nil { continue }
            reach(after.receiver, Exposure(signal: after.signal, source: after.serial, level: after.level, emitter: after.action, dimensions: after.dimensions, roles: after.roles))
        }
        for place in world.places {
            sortInPlace(place.toCreatures); sortInPlace(place.toThings)
            for c in place.creatures { settle(c, place.toCreatures) }
            for t in place.things { settle(t, place.toThings) }
        }
        for place in world.places { sortInPlace(place.row.pointee.incoming); swap(&place.row.pointee.exposures, &place.row.pointee.incoming) }
        for id in world.left { world.row(id)?.pointee.exposures.clear() }  // whoever has just died, and what is gone since the last boundary
        world.left.removeAll()
    }
    private func isFilled(_ thing: EntityID) -> Bool { world.living.contains { $0.walls.contains(thing) } || world.there.contains { $0.walls.contains(thing) } }

    /// What everybody in a place gets alike, and over it what this one gets.
    private func settle(_ one: Receptive, _ alike: Heap<Exposure>) {
        let row = one.row, own = row.pointee.incoming.count, walled = !one.walls.isEmpty
        for given in alike.items {
            // Happenings reach whoever is inside something all the same, and what the place gives was worked out for each.
            if walled && world.place(given.source) != nil { continue }
            var has = false
            for i in 0..<own where row.pointee.incoming.base[i].source == given.source && row.pointee.incoming.base[i].signal == given.signal { has = true; break }
            if !has { row.pointee.incoming.append(given) }
        }
        if own > 0 { sortInPlace(row.pointee.incoming) }
        swap(&row.pointee.exposures, &row.pointee.incoming)
    }

    private func fromHappening(_ one: UnderWay) {
        let e = rules.happening(one.happening), giver = one.roles.doer != nobody ? one.roles.doer : one.place
        for i in e.emits {
            let emission = rules.emissions[i]
            guard let level = look.given(emission, giver, one.roles) else { continue }
            let exposure = Exposure(signal: emission.signal, source: one.serial, level: level, emitter: e.def, dimensions: emission.dimensions, roles: one.roles)
            if emission.to == .doer {
                if let doer = world.creature(one.roles.doer), doer.death == nil { reach(doer.id, exposure) }
                continue
            }
            for place in world.places where one.place == nobody || one.place == place.id {
                switch emission.to {
                case .places:
                    reach(place.id, exposure)
                    place.heard[emission.signal] = max(place.heard[emission.signal], level)
                case .everyone: noteDown(&place.toCreatures, exposure)
                default: noteDown(&place.toThings, exposure)
                }
            }
        }
    }

    private func fromPlace(_ place: Place) {
        // What the kind of its home gives off is given here as if the kind of this place did, and after that (section 11, A climate).
        if place.climate == nil { place.climate = (world.find(place.home) as? Home).map { ($0.kind, rules.home($0.kind).emits) } ?? (none, 0..<0) }
        fromPlace(place, place.kind, rules.kind(place.kind).emits)
        fromPlace(place, place.climate!.emitter, place.climate!.emits)
    }
    private func fromPlace(_ place: Place, _ emitter: Def, _ emits: EmissionList) {
        let roles = Roles(place: place.id)
        for i in emits {
            let e = rules.emissions[i]
            guard let level = look.given(e, place.id, roles) else { continue }
            let exposure = Exposure(signal: e.signal, source: place.id, level: level, emitter: emitter, dimensions: e.dimensions, roles: roles)
            if e.to == .inside { give(exposure, 1.0, to: place); continue }
            for p in world.passages where (p.one == place.id || p.other == place.id) && look.isThere(p.kind) { give(exposure, p.openness, to: world.place(p.one == place.id ? p.other : p.one)!) }
        }
    }
    private func give(_ exposure: Exposure, _ share: Double, to other: Place) {
        var one = exposure
        one.level = exposure.level * share
        noteDown(&other.toCreatures, one)
        noteDown(&other.toThings, one)
        for c in other.creatures where !c.walls.isEmpty { one.level = exposure.level * share * through(c.walls, []); noteDown(&c.row.pointee.incoming, one) }
        for t in other.things where !t.walls.isEmpty { one.level = exposure.level * share * through(t.walls, []); noteDown(&t.row.pointee.incoming, one) }
    }

    private func fromActivity(_ agent: EntityID, _ activity: Activity) {
        // An emergency goes on by itself when whoever began it has gone.
        let e = rules.action(activity.action), at = world.place(of: agent), here = at != nobody ? at : world.place(of: activity.roles.other)
        let roles = activity.roles.place != nobody ? activity.roles : activity.roles.at(here)
        for i in e.emits where rules.emissions[i].after < 0 {
            let emission = rules.emissions[i]
            guard let level = look.given(emission, agent, roles, activity.howWell) else { continue }
            world.receivers(emission.to, roles, world.place(here)?.creatures ?? []) { who, seen in
                reach(who, Exposure(signal: emission.signal, source: activity.serial, level: level, emitter: e.def, dimensions: emission.dimensions, roles: seen))
            }
        }
    }

    private func fromThing(_ thing: Thing, _ kind: Kind) {
        let place = world.place(world.place(of: thing.at))!, roles = Roles(thing: thing.id, place: place.id)
        for i in kind.emits {
            let e = rules.emissions[i]
            guard let level = look.given(e, thing.id, roles) else { continue }
            var one = Exposure(signal: e.signal, source: thing.id, level: level, emitter: kind.def, dimensions: e.dimensions, roles: roles)
            switch e.to {
            case .holder: if let holder = world.creature(thing.at.holder) { reach(holder.id, one) }
            case .inside:
                for c in place.creatures where c.walls.contains(thing.id) { reach(c.id, one) }
                for t in place.things where t.walls.contains(thing.id) { reach(t.id, one) }
            default:
                let mine = thing.walls
                for c in place.creatures { one.level = mine.isEmpty && c.walls.isEmpty ? level : level * through(mine, c.walls); noteDown(&c.row.pointee.incoming, one) }
                for t in place.things where t !== thing { one.level = mine.isEmpty && t.walls.isEmpty ? level : level * through(mine, t.walls); noteDown(&t.row.pointee.incoming, one) }
                one.level = level * through(mine, [])
                noteDown(&place.row.pointee.incoming, one)
            }
        }
    }
}

extension World {
    /// Who and what is in which place, and what each is inside of. It stays so until somebody moves.
    func seeWhoIsWhere() {
        if movesSeen == moves { return }
        movesSeen = moves
        for place in places { place.creatures = []; place.things = [] }
        for c in living { place(place(of: c.at))!.creatures.append(c); c.walls = c.at.place != nobody ? [] : containers(c.id) }
        for t in there { place(place(of: t.at))!.things.append(t); t.walls = t.at.place != nobody ? [] : containers(t.id) }
    }
}

/// The last day a date of the year fell on that isn't after today. In a year without it, it is the last of its month.
func lastDate(_ month: Int, _ day: Int, _ today: Int) -> Int? {
    let year = date(of: today).year
    for one in [year, year - 1] {
        let fell = dayNumber(CalendarDate(year: one, month: month, day: min(day, daysInMonth(one, month))))
        if fell <= today { return fell }
    }
    return nil
}

/// The last time a day came round every so many months that isn't after today. The first day itself is none.
func lastMonth(_ first: Int, _ every: Int, _ today: Int) -> Int? {
    let began = date(of: first), now = date(of: today)
    var months = floorDivide((now.year - began.year) * 12 + now.month - began.month, every) * every
    while months >= every {
        let count = began.year * 12 + began.month - 1 + months, year = floorDivide(count, 12), month = count - year * 12 + 1
        let fell = dayNumber(CalendarDate(year: year, month: month, day: min(began.day, daysInMonth(year, month))))
        if fell <= today { return fell }
        months -= every
    }
    return nil
}

// ---- What that does ----

/// One push, on what, and from which of the exposures, if from any.
struct Push { var force: Double, effect: Int, next: Int, exposure: Int, influence: Int }

/// Every push on somebody or something, by what it is on: first those that go by no signal, then exposure by exposure. That is the order in which
/// they are added up.
final class Pushes {
    private let rules: Rules, first: UnsafeMutablePointer<Int>, last: UnsafeMutablePointer<Int>, room: UnsafeMutablePointer<Heap<Push>>
    var all: Heap<Push> { room.pointee }
    init(_ rules: Rules) {
        self.rules = rules
        room = .allocate(capacity: 1); room.initialize(to: Heap(128))
        let width = max(rules.states.count, rules.traits.count, rules.channels.count + rules.directions.count)
        first = .allocate(capacity: width); last = .allocate(capacity: width)
        first.initialize(repeating: none, count: width); last.initialize(repeating: none, count: width)
    }
    deinit { first.deallocate(); last.deallocate(); all.free(); room.deallocate() }

    func gather(_ look: Look, _ one: Receptive, _ plan: Plan, _ phase: Phase) {
        nothing()
        let influences = rules.influences.base, id = one.id
        for i in plan.steady(phase) {
            let level = look.quantity(id, influences[i].cause)
            if level.isNaN { continue }
            add(i, influences[i].effect, none, influences[i].asks ? push(look, influences + i, id, level, Roles()) : influences[i].rate * influences[i].curve(level))
        }
        let exposures = one.row.pointee.exposures
        for at in exposures.indices {
            let exposure = exposures.base + at
            for i in plan.by(exposure.pointee.signal, phase) { add(i, influences[i].effect, at, push(look, influences + i, id, exposure.pointee.level, exposure.pointee.roles)) }
        }
    }
    /// Forgets all of them: nothing pushes.
    func nothing() { for p in all.items { first[p.effect] = none }; room.pointee.clear() }
    /// How far an influence pushes in a second, by the level of its cause.
    @inline(__always) private func push(_ look: Look, _ one: UnsafeMutablePointer<Influence>, _ who: EntityID, _ level: Double, _ roles: Roles) -> Double {
        if !one.pointee.tests.isEmpty && !look.passes(one.pointee.tests, who, roles) { return 0.0 }
        var force = one.pointee.rate * one.pointee.curve(level)
        for i in one.pointee.factors { force *= look.factor(i, who, roles, nil) }
        return force
    }
    @inline(__always) private func add(_ influence: Int, _ effect: Int, _ exposure: Int, _ force: Double) {
        if force == 0.0 { return }
        let at = all.count
        room.pointee.append(Push(force: force, effect: effect, next: none, exposure: exposure, influence: influence))
        if first[effect] == none { first[effect] = at } else { all.base[last[effect]].next = at }
        last[effect] = at
    }
    /// The first push on something. Each says which is the next.
    @inline(__always) func on(_ effect: Int) -> Int { first[effect] }
    @inline(__always) func force(on effect: Int) -> Double { var force = 0.0, at = first[effect]; while at != none { force += all.base[at].force; at = all.base[at].next }; return force }
    /// Whether one that pushes on this only does so for some parts.
    func isParticular(_ effect: Int) -> Bool { var at = first[effect]; while at != none { if !rules.influences[all[at].influence].parts.isEmpty { return true }; at = all[at].next }; return false }

    /// Every state after one step, and what each push did to it (section 6).
    func move(_ row: UnsafeMutablePointer<Row>, _ before: UnsafeMutablePointer<Double>, _ seconds: Int, note: Bool) {
        let after = row.pointee.statesNext, states = rules.states.base, span = Double(seconds)
        for s in 0..<rules.states.count {
            let level = before[s]
            if level.isNaN { after[s] = level; continue }
            let pace = rules.pace(s, seconds), each = pace.each
            let now = Living.move(level, states[s].rest, states[s].half, force(on: s), span, pace.left), kept = now < 0.0 ? 0.0 : now > 1.0 ? 1.0 : now
            after[s] = kept
            var at = first[s]
            if !note || at == none { continue }
            var share = 1.0
            let past = now - kept
            if past != 0.0 {
                // The pushes toward that end are scaled down equally until the total is what happened.
                var toward = 0.0
                while at != none { let force = all.base[at].force; if (force > 0.0) == (past > 0.0) { toward += force * each }; at = all.base[at].next }
                share = toward != 0.0 ? 1.0 - past / toward : 1.0
                at = first[s]
            }
            while at != none {
                let push = all.base[at]
                let amount = push.force * each * (past != 0.0 && (push.force > 0.0) == (past > 0.0) ? share : 1.0)
                if amount != 0.0 {
                    let influence = rules.influences.base + push.influence, from = push.exposure == none ? nil : row.pointee.exposures.base + push.exposure
                    if push.exposure != none { row.pointee.teaches |= rules.learnFrom[s] }
                    row.pointee.effects.append(PushEffect(state: s, influence: influence.pointee.name, source: from?.pointee.source ?? nobody, amount: amount, dimensions: influence.pointee.dimensions | (from?.pointee.dimensions ?? 0), signal: from?.pointee.signal ?? none))
                }
                at = push.next
            }
        }
    }
}

extension Stepper {
    func physiology(_ look: Look, _ seconds: Int) {
        for c in handed {
            pushes.gather(look, c, rules.onStates, c.phase)
            c.row.pointee.effects.clear(); c.row.pointee.teaches = 0
            pushes.move(c.row, c.states, seconds, note: true)
        }
        for c in handed { c.states.update(from: c.row.pointee.statesNext, count: rules.states.count) }
    }

    func wearing(_ look: Look, _ end: Int, _ seconds: Int) {
        var gone: [Thing] = []
        for one in world.places { _ = wear(look, one, end, seconds) }
        for one in world.there where wear(look, one, end, seconds) { gone.append(one) }
        for one in world.places { one.states.update(from: one.row.pointee.statesNext, count: rules.states.count) }
        for one in world.there { one.states.update(from: one.row.pointee.statesNext, count: rules.states.count) }
        for thing in gone { world.setAside(thing, end) }
    }
    /// Works out how a thing or a place is after the step, and says whether that thing is gone by then.
    private func wear(_ look: Look, _ one: Receptive, _ end: Int, _ seconds: Int) -> Bool {
        let kind = rules.kind(one.kind), before = one.row.pointee.statesBefore, next = one.row.pointee.statesNext
        next.update(from: before, count: rules.states.count)
        if kind.starts.isEmpty { return false }
        let worn = kind.drifts || one.exposures.contains { rules.isPushed(one.kind, by: $0.signal) }
        if worn {
            pushes.gather(look, one, one.sort == .thing ? rules.onThings : rules.onPlaces, .hatched)
            pushes.move(one.row, before, seconds, note: false)
        }
        if one.sort != .thing || kind.goneWhen.isEmpty || !(worn || kind.goneByItself) { return false }
        // Python looks at what it has just worked out of this one, and at the levels of nobody else.
        let start = look.second
        look.second = end; look.only = (one.id, next)
        defer { look.second = start; look.only = nil }
        return look.passes(kind.goneWhen, one.id, Roles(thing: one.id))
    }
}

extension World {
    /// How strong a cycle is by local time: at full at its peak, and smoothly down to nothing half a period away (section 5).
    func strength(of c: Cycle, at second: Int) -> Double {
        let seconds = createdAt + second + offset, today = floorDivide(seconds, day), into = seconds - today * day
        var share = Double(into) / Double(day)
        if !c.everyHours.isNaN {  // it keeps a time of its own, as the sea does
            share = Double(seconds) / (c.everyHours * Double(hour))
            share -= share.rounded(.down)
        } else if c.yearly {
            let year = date(of: today).year, first = dayNumber(CalendarDate(year: year, month: 1, day: 1)), days = dayNumber(CalendarDate(year: year + 1, month: 1, day: 1)) - first
            share = (Double(today - first) + share) / Double(days)
        }
        return (1.0 + turnCos(share - c.peak)) / 2.0
    }
}
