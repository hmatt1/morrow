// simulation/rules.py, its second half: what a system sees at one moment, and how tests, factors and readings are answered (sections 3, 4 and 7).
//
// Each system has a look of its own. What the ontology says it reads as it was at the start of the step (`atStart`) it gets from there. That
// nobody reads what isn't declared is watched by Python in its debug mode and not again here. A level that isn't there is not a number, and every
// comparison with that fails, just as a quantity that nobody has fails its test.

final class Look {
    unowned(unsafe) let world: World
    unowned(unsafe) let rules: Rules
    private let tests: Fixed<Test>, factors: Fixed<Factor>, readings: Fixed<Reading>, dimensions: Fixed<Dimension>
    let atStart: Kept
    /// What changes of it from one moment to the next.
    private struct Moment { var second: Int; var listens = false; var only: (who: EntityID, states: UnsafeMutablePointer<Double>)? = nil }
    private let now: UnsafeMutablePointer<Moment>
    var second: Int { get { now.pointee.second } set { now.pointee.second = newValue } }
    /// While exposures are only being worked out a signal is what has reached each place by now, and nobody else has heard anything yet.
    var listens: Bool { get { now.pointee.listens } set { now.pointee.listens = newValue } }
    /// Wearing asks about a thing as it has just worked that out itself, and then sees the levels of nobody else.
    var only: (who: EntityID, states: UnsafeMutablePointer<Double>)? { get { now.pointee.only } set { now.pointee.only = newValue } }

    init(_ world: World, _ atStart: Kept = [], _ second: Int = 0) {
        self.world = world; rules = world.rules; tests = rules.tests; factors = rules.factors; readings = rules.readings; dimensions = rules.dimensions; self.atStart = atStart
        now = .allocate(capacity: 1)
        now.initialize(to: Moment(second: second))
    }
    deinit { now.deallocate() }

    // ---- Who ----

    /// Whoever somebody is with: the other one of doer and other. A caretaker is with it only in what that caretaker does.
    func partner(_ who: EntityID, _ roles: Roles) -> EntityID {
        if roles.doer == who { return roles.other == nobody || world.isCaretaker(roles.other) ? nobody : roles.other }
        return roles.other == who ? roles.doer : nobody
    }
    /// Who has a role in something, as `who` sees it.
    @inline(__always) func seat(_ role: RoleList.Place, _ who: EntityID, _ roles: Roles) -> EntityID { role == .partner ? partner(who, roles) : roles[role] }

    /// The definition of what kind of thing somebody or something is. A caretaker has none.
    func kind(_ who: EntityID) -> Def { world.row(who)?.pointee.kind ?? world.stranger(who)?.kind ?? none }
    func hatched(_ c: Creature) -> Int? { atStart.contains(.hatching) ? c.hatchedBefore : c.hatched }
    func phase(_ c: Creature) -> Phase { hatched(c) == nil ? .egg : .hatched }
    func ageStart(_ c: Creature, _ since: Since) -> Int? { since == .hatching ? hatched(c) : c.began }

    // ---- Tests ----

    func passes(_ list: TestList, _ who: EntityID, _ roles: Roles = Roles()) -> Bool {
        for i in list where !passes(i, who, roles) { return false }
        return true
    }

    private func passes(_ i: Int, _ who: EntityID, _ roles: Roles) -> Bool {
        let t = tests[i]
        switch t.kind {
        case .quantity:
            let whose = t.of == .itself ? who : roles[t.of], toward = t.about == .itself ? nobody : seat(t.about, who, roles)
            // The world itself has no id but 0, and is only ever asked as itself.
            if (whose == nobody && t.of != .itself) || (t.about != .itself && toward == nobody) { return false }
            if t.hasMost {
                let raw = amount(whose, t.quantity.at, toward)
                if raw.isNaN || raw > t.most { return false }
            }
            let level = quantity(whose, t.quantity, toward)
            return level >= t.low && level < t.high
        case .stage:
            guard let c = world.creature(who), let began = ageStart(c, t.since) else { return false }
            // A stage that counts from Beginning is for as long as it is an egg, and no longer.
            if t.since == .beginning && hatched(c) != nil { return false }
            let age = second - began
            return age >= t.starts && age < t.ends
        case .lastDays: return (world.creature(who)?.near != nil) == t.wanted
        case .expects:
            let whom = seat(t.about, who, roles)
            if whom == nobody { return false }
            let level = expects(who, t.dimension, whom, t.firsthand)
            return level >= t.low && level < t.high
        case .circumstance: return passes(t.list, who, roles)
        case .anyOf:
            for j in t.list where passes(j, who, roles) { return true }
            return false
        case .noneOf:
            for j in t.list where passes(j, who, roles) { return false }
            return true
        }
    }

    // ---- Factors ----

    func product(_ list: FactorList, _ who: EntityID, _ roles: Roles = Roles(), _ how: Double? = nil) -> Double {
        var total = 1.0
        for i in list { total *= factor(i, who, roles, how) }
        return total
    }

    func factor(_ i: Int, _ who: EntityID, _ roles: Roles, _ how: Double?) -> Double {
        let f = factors[i]
        var level = 0.0
        switch f.kind {
        case .quantity:
            let whose = f.of == .itself ? who : roles[f.of], toward = f.about == .itself ? nobody : seat(f.about, who, roles)
            if !(whose == nobody && f.of != .itself) && !(f.about != .itself && toward == nobody) {
                level = quantity(whose, f.quantity, toward)
                if level.isNaN { level = 0.0 }
            }
        case .expects:
            let whom = seat(f.about, who, roles)
            level = whom == nobody ? 0.0 : f.side * expects(who, f.dimension, whom, f.firsthand)
            level = level > 0.0 ? level : 0.0
        case .howWell: level = how ?? f.otherwise
        case .newness:
            let whom = seat(f.about, who, roles)
            level = whom == nobody ? 0.0 : newness(who, whom)
        }
        let x = f.curve(level)
        return f.inverted ? 1.0 - x : x
    }

    /// How far an influence pushes in a second, by the level of its cause.
    func push(_ one: borrowing Influence, _ who: EntityID, _ level: Double, _ roles: Roles) -> Double {
        if !passes(one.tests, who, roles) { return 0.0 }
        var force = one.rate * one.curve(level)
        for i in one.factors { force *= factor(i, who, roles, nil) }
        return force
    }

    // ---- Quantities ----

    /// A level of a guest as it showed when that was last seen, or of something a friend brought as it was brought. All else is missing.
    private func lastSeen(_ who: EntityID, _ def: Def) -> Double { world.stranger(who)?.levels[def] ?? .nan }
    /// What there is of a signal where nobody can look: nothing, or not even that of whoever is elsewhere.
    private func unheard(_ who: EntityID) -> Double { world.stranger(who)?.isElsewhere ?? false ? .nan : 0.0 }

    /// The level of a quantity, or not a number when `who` has no such thing.
    func quantity(_ who: EntityID, _ q: Quantity, _ toward: EntityID = nobody) -> Double {
        switch q.sort {
        case .state:
            if let only { return only.who == who ? only.states[q.at] : .nan }
            guard let row = world.row(who) else { return lastSeen(who, rules.states[q.at].def) }
            return atStart.contains(.states) ? row.pointee.statesBefore[q.at] : row.pointee.states[q.at]
        case .signal:
            if listens { return who == nobody ? world.cycles[q.at] : world.place(who)?.heard[q.at] ?? unheard(who) }
            guard let row = world.row(who) else { return unheard(who) }
            return strongest(row, q.at)
        case .trait:
            guard let row = world.row(who) else { return lastSeen(who, rules.traits[q.at].def) }
            if row.pointee.sort != .creature { return .nan }
            return atStart.contains(.traits) ? row.pointee.traitsBefore[q.at] : row.pointee.traits[q.at]
        case .gene:
            guard let row = world.row(who), row.pointee.sort == .creature else { return .nan }
            return row.pointee.shown[q.at]
        case .reading: return reading(who, q.at, toward)
        case .channel, .direction: return .nan
        }
    }

    private func strongest(_ row: UnsafeMutablePointer<Row>, _ signal: Int) -> Double {
        var highest = 0.0
        let all = row.pointee.exposures.base
        for i in 0..<row.pointee.exposures.count {
            let s = all[i].signal
            if s == signal { if all[i].level > highest { highest = all[i].level } } else if s > signal { break }
        }
        return highest
    }

    // ---- Readings ----

    func reading(_ who: EntityID, _ at: Int, _ toward: EntityID) -> Double {
        let r = readings[at]
        if case .between = r.made, toward == nobody {
            // Without saying toward whom, it is the greatest there is toward anybody.
            var most = Double.nan
            for two in world.creature(who)?.relations ?? [] { let level = reading(who, at, two.whom); if !level.isNaN && !(most >= level) { most = level } }
            return most
        }
        let raw = amount(who, at, toward)
        if raw.isNaN { return .nan }
        var level = min(1.0, raw / r.fullAt)
        if case .between(_, let caredFor, let eases) = r.made {
            if !eases.isNaN && raw > r.fullAt { level *= exp2(-(raw - r.fullAt) / eases) }
            if caredFor != none { let good = expects(who, caredFor, toward, true); level *= good > 0.0 ? good : 0.0 }
        }
        if !r.scaled.isEmpty { level *= product(r.scaled, who) }
        return level
    }

    /// The raw amount of a reading.
    func amount(_ who: EntityID, _ at: Int, _ toward: EntityID = nobody) -> Double {
        switch readings[at].made {
        case .between(let tie, _, _):
            guard let two = world.creature(who)?.relations.first(where: { $0.whom == toward }) else { return .nan }
            if tie == .awaited { return awaited(who, two) }
            if tie == .walkedOn { return walkedOn(who, toward) }
            if tie == .partners { return bond(two).map { Double(second - $0.start) / Double(day) } ?? .nan }
            return Double(max(0, second - (tie == .known ? two.met : two.apart))) / Double(day)
        case .age(let since):
            guard let c = world.creature(who), let began = ageStart(c, since) else { return .nan }
            return Double(second - began) / Double(day)
        case .ratio(let portion, let over, let whenNone):
            let p = portion.sort == .reading ? amount(who, portion.at) : quantity(who, portion), o = over.sort == .reading ? amount(who, over.at) : quantity(who, over)
            return p.isNaN || o.isNaN ? .nan : o != 0.0 ? p / o : whenNone
        case .body(let gathers, let multiplies, let parts):
            guard let c = world.creature(who) else { return .nan }
            guard let body = c.body else { return 0.0 }
            let before = atStart.contains(.body), committed = atStart.contains(.committed) ? c.committedBefore : c.committed, version = before ? body.versionBefore : body.version
            let kept = c.row.pointee.readings + at
            if kept.pointee.first == version && kept.pointee.second == committed.version { return kept.pointee.amount }
            let amount = gathered(rules, body.frame, before ? body.measuresBefore : body.measures, committed, gathers, multiplies, parts)
            kept.pointee = Row.Kept(first: version, second: committed.version, amount: amount)
            return amount
        case .heads(let within, let counted, let affords):
            guard let row = world.row(who) else { return heads(who, within, counted, affords) ?? .nan }
            let kept = row.pointee.readings + at
            if kept.pointee.first == world.moves { return kept.pointee.amount }
            let found = heads(who, within, counted, affords) ?? .nan
            kept.pointee = Row.Kept(first: world.moves, second: 0, amount: found)
            return found
        }
    }

    /// How used somebody is to a caretaker coming about now (section 9, When they come): at the hour it is or the next, and half as much an hour
    /// later. Not once it has had their company for now, nor when they have been there for a while.
    private func awaited(_ who: EntityID, _ two: Relation) -> Double {
        guard let whom = world.caretaker(two.whom), let temper = temper(who) else { return .nan }
        if let came = whom.came, second - came > temper.comingLasts { return 0.0 }
        if Double(second - two.together) < temper.contentHours * Double(hour) { return 0.0 }
        let now = world.hourOfDay(second)
        var most = 0.0
        for one in two.visits ?? [] {
            let away = (one.hour - now + 24) % 24, share = away <= 1 ? 1.0 : away == 23 ? 0.5 : 0.0
            if share != 0.0 { most = max(most, share * (one.awaited * exp2(Double(one.last - second) / (temper.visitDays * Double(day))))) }
        }
        return most
    }
    /// Whether a caretaker who was with somebody has just gone to another place, 1 or 0 (section 8, Going along).
    private func walkedOn(_ who: EntityID, _ toward: EntityID) -> Double {
        guard world.isCaretaker(toward), let c = world.creature(who), let temper = temper(who) else { return .nan }
        let there = world.place(of: toward)
        guard let seen = c.seen.first(where: { $0.what == toward }), there != nobody, there != world.place(of: c.at), second - seen.last <= temper.walkingOnLasts else { return 0.0 }
        // If it began something itself as it saw them last, it was the one that went.
        if c.doing?.start == seen.last { return 0.0 }
        for one in world.occurrences.items.reversed() {
            if one.second < seen.last { break }
            if one.start == seen.last && one.roles.doer == who { return 0.0 }
        }
        return 1.0
    }
    private func temper(_ who: EntityID) -> Temper? { let kind = kind(who); return kind == none ? nil : rules.species(kind).temper }

    // ---- What it knows ----

    /// How well somebody knows one individual, kind or action by now.
    func knows(_ me: UnsafeMutablePointer<Row>, _ cue: Cue, _ temper: Temper) -> Double {
        let at = me.pointee.familiar.find(cue)
        if at == none { return 0.0 }
        let one = me.pointee.familiar.all[at]
        return one.known * exp2(Double(one.last - second) / (temper.newAgainDays * Double(day)))
    }
    /// How new somebody or something is to a creature (section 9, Knowing). Another one of a kind it knows is never quite new.
    private func newness(_ who: EntityID, _ whom: EntityID) -> Double {
        guard let me = world.row(who), me.pointee.sort == .creature, let temper = rules.species(me.pointee.kind).temper else { return 0.0 }
        let new = 1.0 - knows(me, whom, temper), kind = kind(whom)
        return kind == none ? new : new * (1.0 - temper.kindsShare * knows(me, cue(kind), temper))
    }

    /// The bond that two have right now: the last one, while the number of turns is odd and both live.
    func bond(_ two: Relation) -> Bond? {
        (two.turns ?? 0) % 2 == 0 || world.hasDied(two.whom) ? nil : two.bonds?.last
    }

    private func heads(_ who: EntityID, _ within: Within, _ counted: Counted, _ affords: UInt64) -> Double? {
        guard let mine = world.find(who) else { return nil }
        var inside = nobody, places: [Place] = [], home = nobody
        if within == .thing {
            inside = mine.sort == .thing ? who : world.whereabouts(who).thing
            if inside == nobody { return nil }
        } else {
            let here = mine.sort == .place || mine.sort == .home ? who : world.place(of: who)
            if here == nobody { return nil }
            if within == .home {
                home = mine.sort == .home ? who : world.place(here)!.home
                places = world.places.filter { $0.home == home }
            } else { places = world.places.filter { $0.id == here } }
        }
        func near(_ id: EntityID) -> Bool {
            if within == .thing { return world.containers(id).contains(inside) }
            let here = world.place(of: id)
            return places.contains { $0.id == here }
        }
        // A guest is in no place here, and counted nowhere.
        var total = 0
        if counted.contains(.hatched) {
            for c in world.living where hatched(c) != nil && near(c.id) { total += 1 }
            for p in places { total += p.crowd.hatched ?? 0 }
        }
        if counted.contains(.eggs) {
            for c in world.living where hatched(c) == nil && near(c.id) { total += 1 }
            for p in places { total += p.crowd.eggs ?? 0 }
        }
        if counted.contains(.things) { for t in world.there where affords & ~rules.kind(t.kind).offers == 0 && near(t.id) { total += 1 } }
        if counted.contains(.places) { total += places.count }
        if counted.contains(.reserved) && within == .home { total += world.find(home)?.kept["Reservations"]?["reservations"].list.count ?? 0 }
        return Double(total)
    }

    // ---- What is expected ----

    /// What is expected of one cue by itself, and how sure that is.
    func sure(_ me: UnsafeMutablePointer<Row>, _ dimension: Int, _ cue: Cue, _ firsthand: Bool = false) -> (expected: Double, certain: Double) {
        var good = 0.0, bad = 0.0
        add(me, dimension, me.pointee.known.find(cue, dimension, true, true), &good, &bad)
        if !firsthand {
            add(me, dimension, me.pointee.known.find(cue, dimension, true, false), &good, &bad)
            add(me, dimension, me.pointee.known.find(cue, dimension, false, false), &good, &bad)
        }
        return sure(dimension, good, bad)
    }
    /// The same of an action as the answer to a sign, by whoever gave that, or by anybody.
    func sureOfAnswer(_ me: UnsafeMutablePointer<Row>, _ dimension: Int, _ cue: Cue, _ sign: Def, _ signer: EntityID) -> (expected: Double, certain: Double) {
        var good = 0.0, bad = 0.0
        add(me, dimension, me.pointee.known.find(cue, dimension, true, true, sign, signer), &good, &bad)
        add(me, dimension, me.pointee.known.find(cue, dimension, true, false, sign, signer), &good, &bad)
        add(me, dimension, me.pointee.known.find(cue, dimension, false, false, sign, signer), &good, &bad)
        return sure(dimension, good, bad)
    }
    /// What speaks for and against something by now.
    @inline(__always) private func add(_ me: UnsafeMutablePointer<Row>, _ dimension: Int, _ at: Int, _ good: inout Double, _ bad: inout Double) {
        if at == none { return }
        let one = me.pointee.known.all.base + at, left = one.pointee.last == second ? 1.0 : exp2(Double(one.pointee.last - second) / dimensions.base[dimension].fades)
        good += one.pointee.goodFading * left + one.pointee.goodLasting
        bad += one.pointee.badFading * left + one.pointee.badLasting
    }
    @inline(__always) private func sure(_ dimension: Int, _ good: Double, _ bad: Double) -> (expected: Double, certain: Double) {
        let total = good + bad, half = dimensions.base[dimension].half
        return ((good - bad) / (total + half), total / (total + half))
    }

    /// What somebody expects of an individual, and for as far as it doesn't know that one, of its kind.
    func expects(_ who: EntityID, _ dimension: Int, _ cue: Cue, _ firsthand: Bool = false) -> Double {
        guard let me = world.row(who), me.pointee.sort == .creature else { return 0.0 }
        return expects(me, dimension, cue, firsthand)
    }
    func expects(_ me: UnsafeMutablePointer<Row>, _ dimension: Int, _ cue: Cue, _ firsthand: Bool = false) -> Double {
        let (expected, certain) = sure(me, dimension, cue, firsthand)
        return firsthand ? expected : withKind(me, dimension, cue, expected, certain)
    }
    /// What is expected of one by itself, and for as far as that isn't known, of its kind.
    func withKind(_ me: UnsafeMutablePointer<Row>, _ dimension: Int, _ cue: Cue, _ expected: Double, _ certain: Double) -> Double {
        let share = dimensions.base[dimension].kindShare
        if !isSomebody(cue) || share == 0.0 { return expected }
        let kind = kind(cue)
        return kind == none ? expected : expected + (1.0 - certain) * share * sure(me, dimension, Living.cue(kind)).expected
    }
    func expectsOfAnswer(_ me: UnsafeMutablePointer<Row>, _ dimension: Int, _ action: Def, _ sign: Def, _ signer: EntityID) -> Double {
        let (expected, certain) = sureOfAnswer(me, dimension, cue(action), sign, signer)
        return expected + (1.0 - certain) * dimensions.base[dimension].kindShare * sureOfAnswer(me, dimension, cue(action), sign, nobody).expected
    }
}

// ---- Bodies ----

func partPasses(_ rules: Rules, _ tests: Range<Int>, _ part: Int, _ frame: Frame, _ measures: UnsafeMutablePointer<Double>, _ committed: Committed) -> Bool {
    for i in tests {
        let t = rules.partTests[i]
        switch t.kind {
        case .measure:
            let level = measures[part * rules.channels.count + t.at]
            if !(level >= t.low && level < t.high) { return false }
        case .direction: if committed.directions.isEmpty || committed.directions[part] != t.at { return false }
        case .region: if frame.sites[part].begins != t.at { return false }
        case .itself: if frame.sites[part].isCore != t.wanted { return false }
        }
    }
    return true
}

/// Which surface each part belongs to, named by the first of its parts. Parts that joined are one.
private func surfaces(_ count: Int, _ joins: [(one: Int, other: Int)]) -> [Int] {
    var first = Array(0..<count)
    for join in joins {
        let one = first[join.one], other = first[join.other], low = min(one, other), high = max(one, other)
        for i in first.indices where first[i] == high { first[i] = low }
    }
    return first
}

/// What a reading gathers from a body (section 7). The body itself gives nothing. `order` is that in which the parts are gone through, when it isn't
/// that in which they stand.
func gathered(_ rules: Rules, _ frame: Frame, _ measures: UnsafeMutablePointer<Double>, _ committed: Committed, _ gathers: Gathers, _ multiplies: Range<Int>, _ tests: Range<Int>, order: [Int]? = nil) -> Double {
    let sites = frame.sites, width = rules.channels.count
    /// What one part gives, or not a number when it doesn't pass.
    func gives(_ i: Int) -> Double {
        if sites[i].isCore || !partPasses(rules, tests, i, frame, measures, committed) { return .nan }
        var amount = 1.0
        for m in multiplies { let level = measures[i * width + rules.numbers[m]]; amount *= level.isNaN ? 0.0 : level }
        return amount
    }
    if gathers == .longest {
        func line(_ i: Int) -> Double {
            let up = sites[i].above, mine = gives(i)
            return (mine.isNaN ? 0.0 : mine) + (up != none && !sites[up].isCore ? line(up) : 0.0)
        }
        var most = 0.0
        for i in sites.indices where !sites[i].isCore { most = max(most, line(i)) }
        return most
    }
    if committed.joins.isEmpty {
        // Then each part is a surface of its own.
        var total = 0.0
        for k in sites.indices {
            let amount = gives(order?[k] ?? k)
            if !amount.isNaN { total = gathers == .count ? total + 1.0 : gathers == .sum ? total + amount : max(total, amount) }
        }
        return total
    }
    let of = surfaces(sites.count, committed.joins)
    var together = [Double](repeating: 0.0, count: sites.count), came: [Int] = []
    for k in sites.indices {
        let i = order?[k] ?? k, amount = gives(i)
        if amount.isNaN { continue }
        if !came.contains(of[i]) { came.append(of[i]) }
        together[of[i]] += amount
    }
    if gathers == .count { return Double(came.count) }
    return came.reduce(0.0) { gathers == .sum ? $0 + together[$1] : max($0, together[$1]) }
}
