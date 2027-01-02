// Partners in two homes (docs/SIMULATION.md, section 9): which turn it is, who said so, and who is taken for dead. What one pet came to
// expect of the other isn't here, and is never told.

/// How it is by now between one who lives where this comes from and one who lives here.
public struct BondTold: Hashable, Codable, Telling {
    public static let form = "BondTold"
    public let visitKey: String, bondOf: String, bondWith: String, bondTurns: Int, hasDied: Bool
    public init(visitKey: String, bondOf: String, bondWith: String, bondTurns: Int, hasDied: Bool = false) {
        self.visitKey = visitKey; self.bondOf = bondOf; self.bondWith = bondWith; self.bondTurns = bondTurns; self.hasDied = hasDied
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(visitKey: try j.text("visitKey"), bondOf: try j.text("bondOf"), bondWith: try j.text("bondWith"), bondTurns: try j.whole("bondTurns"), hasDied: j["hasDied"]?.asBool ?? false)
        guard bondOf != bondWith, 0...1_000_000 ~= bondTurns else { throw Malformed("nobody can be told that of a bond") }
    }
    public var json: Json {
        .record(["visitKey": .text(visitKey), "bondOf": .text(bondOf), "bondWith": .text(bondWith), "bondTurns": .whole(bondTurns), "hasDied": hasDied ? .bool(true) : nil])
    }
}

public struct Bonds: Codable, Sendable, Equatable {
    public struct Lasting: Codable, Sendable, Equatable { public let began: Moment; public internal(set) var ended: Moment? }
    /// What is saved of two, of whom one or both live here.
    public struct Between: Codable, Sendable, Equatable {
        public let one: String, other: String
        /// Of which world the other is, when it doesn't live here.
        public let otherWorld: String?
        /// How often they became partners or ceased to be: odd while they are.
        public internal(set) var turns = 0
        public internal(set) var bonds: [Lasting] = []
        /// When they last had each other's company, and since when they are without it. Life goes on writing these two.
        public var togetherSecond: Moment, apartSecond: Moment
        func isOf(_ a: String, _ b: String) -> Bool { (one, other) == (a, b) || (one, other) == (b, a) }
        func besides(_ key: String) -> String { key == one ? other : one }

        /// A higher number is taken, by this world's own clock. One that lasts here goes on when the number is odd again.
        mutating func comes(to turns: Int, at now: Moment) {
            let lasts = bonds.last.map { $0.ended == nil } ?? false
            if turns % 2 == 1, !lasts { bonds.append(Lasting(began: now)); togetherSecond = now; apartSecond = now }
            if turns % 2 == 0, lasts { bonds[bonds.count - 1].ended = now }
            self.turns = turns
        }
    }
    /// Somebody from elsewhere of whom it was heard that it has died, and on which visit, by its serial.
    public struct Passed: Codable, Sendable, Equatable { public let key: String, heardSecond: Moment, serial: Int }

    public private(set) var between: [Between] = [], passed: [Passed] = []
    /// By whom of elsewhere: the serial of the last visit on which they came.
    public private(set) var came: [String: Int] = [:]
    public init() {}

    public func turns(_ a: String, _ b: String) -> Int { between.first { $0.isOf(a, b) }?.turns ?? 0 }
    /// Whoever somebody is partners with, as long as both live. Nobody writes the end that a death is.
    public func partners(of key: String, dead: Set<String>) -> [String] {
        guard !dead.contains(key) else { return [] }
        return between.filter { ($0.one == key || $0.other == key) && $0.turns % 2 == 1 }.map { $0.besides(key) }.filter { other in !dead.contains(other) && !passed.contains { $0.key == other } }
    }

    /// Which turn a bond comes to when two agree on it: the next above what either home had that is odd for a beginning, or even for an end.
    public static func next(begins: Bool, _ ours: Int, _ theirs: Int) -> Int {
        let next = max(ours, theirs) + 1
        return (next % 2 == 1) == begins ? next : next + 1
    }

    /// Somebody comes on a visit. Whoever comes lives, whatever was told of them before. If its partner here took it for dead and has found
    /// somebody else, that bond stays, and the old one is over. `says` tells their home.
    mutating func comes(_ guest: String, on serial: Int, at now: Moment, dead: Set<String>, atOnce: Int) {
        came[guest] = max(came[guest] ?? 0, serial)
        guard passed.contains(where: { $0.key == guest }) else { return }
        passed.removeAll { $0.key == guest }
        for i in between.indices where between[i].turns % 2 == 1 && [between[i].one, between[i].other].contains(guest) {
            let ours = between[i].besides(guest)
            if !dead.contains(ours), partners(of: ours, dead: dead).filter({ $0 != guest }).count >= atOnce { between[i].comes(to: between[i].turns + 1, at: now) }
        }
    }

    /// What this world says to another as they meet: of every two of the two who ever were partners.
    func says(to world: String, on visit: String, dead: Set<String>) -> [BondTold] {
        between.filter { $0.otherWorld == world && $0.turns > 0 }.sorted { ($0.one, $0.other) < ($1.one, $1.other) }
            .map { BondTold(visitKey: visit, bondOf: $0.one, bondWith: $0.other, bondTurns: $0.turns, hasDied: dead.contains($0.one)) }
    }
    mutating func write(_ i: Int, together: Moment, apart: Moment) { between[i].togetherSecond = together; between[i].apartSecond = apart }

    /// Takes what counts of what another world says of a bond, and answers only when it comes to something else here. `ours` are all who live
    /// or lived here, and `isKin` whether the two are close relatives, by what this world knows.
    mutating func hear(_ told: BondTold, on visit: Visit, at now: Moment, ours: Set<String>, dead: Set<String>, atOnce: Int, isKin: Bool) -> BondTold? {
        let (theirs, our) = (told.bondOf, told.bondWith)
        guard ours.contains(our), !ours.contains(theirs) else { return nil }
        // An old word of a death, from before they last came here, does nothing.
        if told.hasDied, (came[theirs] ?? -1) < visit.serial, !passed.contains(where: { $0.key == theirs }) { passed.append(Passed(key: theirs, heardSecond: now, serial: visit.serial)) }
        guard told.bondTurns > turns(our, theirs) else { return nil }
        let i = place(our, theirs, of: visit.theirWorldKey, at: now)
        between[i].comes(to: told.bondTurns, at: now)
        // One bond too many, or with a close relative: then the one it has by now stays, and this one is over. That is news to them.
        let others = partners(of: our, dead: dead).filter { $0 != theirs }
        guard told.bondTurns % 2 == 1, !dead.contains(our), others.count >= atOnce || isKin else { return nil }
        between[i].comes(to: told.bondTurns + 1, at: now)
        return BondTold(visitKey: told.visitKey, bondOf: our, bondWith: theirs, bondTurns: told.bondTurns + 1)
    }

    /// Two have agreed on it, here or on a visit. Only a higher number counts.
    public mutating func agree(_ ours: String, _ other: String, of world: String?, on turns: Int, at now: Moment) {
        let i = place(ours, other, of: world, at: now)
        if turns > between[i].turns { between[i].comes(to: turns, at: now) }
    }

    /// A bond is over by time when two have had nothing of each other for so long. Not once one of them is known to have died: that ended it, and nobody writes it.
    public mutating func pass(to now: Moment, keptSeconds: Moment, dead: Set<String>) {
        let gone = dead.union(passed.map(\.key))
        for i in between.indices where between[i].turns % 2 == 1 && now - between[i].togetherSecond >= keptSeconds && gone.isDisjoint(with: [between[i].one, between[i].other]) { between[i].comes(to: between[i].turns + 1, at: now) }
    }

    private mutating func place(_ ours: String, _ other: String, of world: String?, at now: Moment) -> Int {
        if let i = between.firstIndex(where: { $0.isOf(ours, other) }) { return i }
        between.append(Between(one: ours, other: other, otherWorld: world, togetherSecond: now, apartSecond: now))
        return between.count - 1
    }
}
