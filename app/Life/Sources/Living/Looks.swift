// How somebody looks, now and as they once did: for whoever draws them.
//
// SIMULATION.md keeps a portrait of a creature when it hatched, whenever a stage of its life begins, and when it dies (Portraying, Dying). Neither is
// built in Python yet, so a world has none. Until then a household keeps them beside its world, and as soon as a world has them these can go.

/// The body of a creature at one second, and what it grows toward: all that `Components` of app/Beasts asks for, by the same names.
public struct ShownBody: Sendable, Equatable {
    public struct Which: Sendable, Hashable { public var block: String, address: String, side: String }
    public struct Part: Sendable, Equatable {
        public var which: Which; public var region: String?; public var sprout: String?; public var along: Double?; public var around: Double?; public var leaning: Double; public var turned: Double; public var rolled: Double?
        public var measures: [String: Double], evidence: [String: Double]
        /// What can't change any more of it, and which way it went.
        public var settled: [String: Double]; public var went: String?
    }
    public struct Level: Sendable, Equatable { public var level: Double; public var starts: Double? }
    public struct Join: Sendable, Equatable { public var one: Which, other: Which }
    /// Which second this is of, when it began and when it hatched.
    public var at: Int; public var began: Int; public var hatched: Int?
    public var core: String; public var parts: [Part]; public var joins: [Join]; public var traits: [String: Double]
    /// By block and address what a part grows toward, by channel or direction.
    public var sprouts: [String: [String: [String: Level]]]
}

/// What changes about a body: how far each of its parts had grown at one second of its world.
struct Portrait {
    var second: Int, stage: String
    /// Whether what grows together had done so by then.
    var joined: Bool
    var traits: [String: Double]
    /// By channel or direction, and then part by part in the order that a body has them in. Nothing where a part has none of it.
    var measures: [String: [Double]], evidence: [String: [Double]]

    var saved: JSON {
        // Four digits are more than anybody sees.
        func short(_ x: Double) -> JSON { x.isNaN ? .null : .number((x * 10_000).rounded() / 10_000) }
        func lists(_ all: [String: [Double]]) -> JSON { .record(all.mapValues { .list($0.map(short)) }) }
        return .record(["second": .int(second), "stage": .text(stage), "joined": .flag(joined), "traits": .record(traits.mapValues(short)), "measures": lists(measures), "evidence": lists(evidence)])
    }
}
extension Portrait {
    init(_ r: JSON) {
        func lists(_ r: JSON) -> [String: [Double]] { r.record.mapValues { $0.list.map { $0.number ?? .nan } } }
        self.init(second: r["second"].int ?? 0, stage: r["stage"].text ?? "", joined: r["joined"].flag ?? false, traits: r["traits"].record.compactMapValues(\.number), measures: lists(r["measures"]), evidence: lists(r["evidence"]))
    }
}

extension World {
    func portrait(of c: Creature, _ stage: String, at second: Int) -> Portrait? {
        guard let body = c.body else { return nil }
        let names = rules.book.names, parts = body.frame.parts.indices, width = rules.channels.count, ways = rules.directions.count
        func lists(_ count: Int, _ def: (Int) -> Def, _ level: (Int, Int) -> Double) -> [String: [Double]] {
            Dictionary(uniqueKeysWithValues: (0..<count).map { k in (names[def(k)], parts.map { level($0, k) }) }).filter { !$0.value.allSatisfy(\.isNaN) }
        }
        return Portrait(second: second, stage: stage, joined: !c.committed.joins.isEmpty, traits: Dictionary(uniqueKeysWithValues: rules.traits.indices.filter { !c.traits[$0].isNaN }.map { (names[rules.traits[$0].def], c.traits[$0]) }),
                        measures: lists(width, { rules.channels[$0].def }) { body.measures[$0 * width + $1] }, evidence: lists(ways, { rules.directions[$0].def }) { body.evidence[$0 * ways + $1] })
    }

    /// Its body as a portrait has it, with everything about it that never changes.
    func body(of c: Creature, as p: Portrait) -> ShownBody? {
        guard let body = c.body, let genome = c.genome else { return nil }
        let names = rules.book.names, width = rules.channels.count, parts = body.frame.parts, settled = c.committed
        func name(_ d: Def) -> String? { d == none ? nil : names[d] }
        func which(_ i: Int) -> ShownBody.Which { .init(block: names[parts[i].block], address: parts[i].address, side: parts[i].side) }
        func of(_ i: Int, _ all: [String: [Double]]) -> [String: Double] { all.compactMapValues { i < $0.count && !$0[i].isNaN ? $0[i] : nil } }
        var sprouts: [String: [String: [String: ShownBody.Level]]] = [:]
        for (block, from) in c.scaffolds { for s in rules.sprouts(genome, block, from) { sprouts[names[block], default: [:]][s.address] = Dictionary(uniqueKeysWithValues: s.levels.map { (names[$0.quality], .init(level: $0.level, starts: $0.starts)) }) } }
        return ShownBody(at: p.second + createdAt, began: (c.began ?? 0) + createdAt, hatched: c.hatched.map { $0 + createdAt }, core: name(c.core) ?? "", parts: parts.indices.map { i in
            let part = parts[i]
            return .init(which: which(i), region: name(part.region), sprout: part.on, along: part.along, around: part.around, leaning: part.leaning, turned: part.turned, rolled: part.rolled, measures: of(i, p.measures), evidence: of(i, p.evidence),
                         settled: settled.measures.isEmpty ? [:] : Dictionary(uniqueKeysWithValues: (0..<width).filter { !settled.measures[i * width + $0].isNaN }.map { (names[rules.channels[$0].def], settled.measures[i * width + $0]) }),
                         went: settled.directions.isEmpty || settled.directions[i] == none ? nil : names[rules.directions[settled.directions[i]].def])
        }, joins: p.joined ? settled.joins.map { .init(one: which($0.one), other: which($0.other)) } : [], traits: p.traits, sprouts: sprouts)
    }

    /// Between two portraits, as it must have been on the way from one to the other.
    func between(_ a: Portrait, _ b: Portrait, at second: Int) -> Portrait {
        if second <= a.second || a.second >= b.second { return a }
        if second >= b.second { return b }
        let share = Double(second - a.second) / Double(b.second - a.second), round = Set(rules.channels.all.filter(\.goesRound).map { rules.book.names[$0.def] })
        func mix(_ x: Double, _ y: Double) -> Double { x.isNaN ? y : y.isNaN ? x : x + (y - x) * share }
        func lists(_ x: [String: [Double]], _ y: [String: [Double]]) -> [String: [Double]] {
            x.reduce(into: y) { all, one in
                guard let other = y[one.key], other.count == one.value.count else { all[one.key] = one.value; return }
                // What goes round has no middle that one could trust. It hardly changes, so the nearer one will do.
                all[one.key] = round.contains(one.key) ? (share < 0.5 ? one.value : other) : zip(one.value, other).map(mix)
            }
        }
        return Portrait(second: second, stage: a.stage, joined: a.joined, traits: a.traits.merging(b.traits, uniquingKeysWith: mix), measures: lists(a.measures, b.measures), evidence: lists(a.evidence, b.evidence))
    }
}

extension Household {
    /// Looks after each boundary whether there is somebody whose looks have to be kept now, and who was there as somebody died.
    func watchLooks() {
        // Nothing of that changes before the next stage of somebody begins, unless somebody comes, hatches or dies.
        guard let now = world.now, now >= looksAgain.second || world.memories != looksAgain.memories else { return }
        looksAgain = (.max, world.memories)
        for c in world.living {
            let since: Since = c.hatched == nil ? .beginning : .hatching, zero = c.hatched ?? c.began ?? 0, until = rules.stays(since, now - zero).until
            if until != .max { looksAgain.second = min(looksAgain.second, zero + until) }
        }
        for c in world.creatures {
            let stage = stage(c), key = c.death == nil ? stage : "dead"
            if looked[c.id] == key { continue }
            looked[c.id] = key
            if let p = world.portrait(of: c, stage, at: c.death?.second ?? now) { portraits[c.id, default: []].append(p) }
            if let death = c.death, let there = lastThere { accompanied[c.id] = isSomebodyThere || death.second + world.createdAt - there < Self.evening }
        }
    }
    /// Whoever was there so many seconds before was there that evening.
    private static let evening = 6 * hour

    /// The body of somebody at a second of their life, or without one as it is now or was at last.
    public func body(of id: Int, at second: Int? = nil) -> ShownBody? {
        guard let c = world.creature(id), let last = world.portrait(of: c, stage(c), at: c.death?.second ?? world.now ?? 0) else { return nil }
        guard let second, second - world.createdAt < last.second else { return world.body(of: c, as: last) }
        let wanted = second - world.createdAt, all = (portraits[id] ?? []).filter { $0.second < last.second } + [last], next = all.firstIndex { $0.second > wanted } ?? all.count - 1
        return world.body(of: c, as: world.between(all[max(0, next - 1)], all[next], at: wanted))
    }

    /// How whoever is in an egg looks that two homes have agreed on (an `Offspring`), before it is an egg here. Only for showing: nothing of it stays. Nil if it can't be
    /// read here.
    public func body(ofChild child: JSON) -> ShownBody? {
        guard let kind = child["species"].text.flatMap(rules.book.find), rules.book[kind]["@class"].text == "SpeciesDefinition", let genome = try? world.genome(of: child), genome.sets.allSatisfy({ $0 != nil }) else { return nil }
        let c = Creature(world.nextSerial, rules), species = rules.species(kind), now = world.now ?? 0
        c.kind = kind; c.began = now - species.lain; c.genome = genome; c.origin = child["geneticOrigin"].text
        c.take(shown: rules.shown(genome))
        for (t, level) in rules.startingTraits(species).enumerated() { c.traits[t] = level }
        (c.core, c.scaffolds, c.body) = rules.begunBody(species, genome, c.origin ?? "", world.version)
        return world.portrait(of: c, stage(c), at: now).flatMap { world.body(of: c, as: $0) }
    }

    /// From when there are looks of it to show: as it hatched, as each stage began, and as it is today if that is another day.
    func looks(_ c: Creature) -> [Shown.Look] {
        var all = (portraits[c.id] ?? []).filter { c.death == nil || $0.second < c.death!.second }.map { Shown.Look(at: $0.second + world.createdAt, stage: $0.stage) }
        if c.death == nil, let hatched = c.hatched, let now = world.now {
            // By days of its life, so that it is the same picture all day.
            let today = hatched + (now - hatched) / day * day
            if let last = all.last, today + world.createdAt - last.at >= day { all.append(Shown.Look(at: today + world.createdAt, stage: stage(c))) }
        }
        return all
    }
}
