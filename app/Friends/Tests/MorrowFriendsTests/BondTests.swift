// Partners in two homes: the random lives of tools/tests/test_partners.py, told of the real `Home` and compared with Python's, and the rules
// those lives are there for, one by one.
import Foundation
import Testing
@testable import MorrowFriends

private let day = 86_400

/// Some homes whose pets promise themselves to each other, part, are born and die. The first letter of a pet's name says where it lives.
private struct Homes {
    var chance: PythonRandom, houses: [String: Home] = [:], now = 0, visits = 0, saves: [String: [Home]] = [:], waiting: [(String, BondTold)] = []
    var trace: [UInt8] = []
    /// From then on Python counts days as floats, and names whoever is born by them.
    private var isSeven = false
    static let names = ["a", "b", "c"]

    init(_ seed: Int) {
        chance = PythonRandom(seed)
        for name in Self.names { var home = Home(worldKey: name, secret: [1], run: "r"); home.ours = ["\(name)1", "\(name)2"]; houses[name] = home }
    }
    private func living(_ name: String) -> [String] { houses[name]!.ours.filter { !houses[name]!.dead.contains($0) }.sorted() }

    private mutating func deliver(_ to: String, _ told: BondTold, surely: Bool = false) {
        let fate = surely ? 1 : chance.random()
        if fate < 0.25 { return }
        if fate < 0.45 { waiting.append((to, told)); return }
        for _ in 0..<(fate < 0.6 ? 2 : 1) { for case .bond(let answer) in houses[to]!.hear(.bond(told), at: now * day) { deliver(String(told.bondOf.prefix(1)), answer, surely: surely) } }
    }
    private mutating func meet(_ one: String, _ other: String, surely: Bool = false, who: (String, String)? = nil) {
        let (a, b) = (living(one), living(other))
        if a.isEmpty || b.isEmpty { return }
        let pets = who ?? (chance.choice(a), chance.choice(b))
        visits += 1
        for (name, ours, guest, from) in [(one, pets.0, pets.1, other), (other, pets.1, pets.0, one)] {
            let meet = Meet(visitKey: "v\(visits)", ourPet: ours, ourSide: .first, ourHomeKey: "\(name)/1/2", ourRun: "r", introduces: Introduction(key: guest, lineages: [], looks: nothingToSee), theirWorldKey: from, theirBranch: "1", theirHomeKey: "\(from)/1/2", commonRules: 1, canPair: true)
            _ = houses[name]!.begin(meet, at: now * day)
        }
        for (sender, to) in [(one, other), (other, one)] {
            for told in houses[sender]!.bonds.says(to: to, on: "v\(visits)", dead: Set(houses[sender]!.dead)) { deliver(to, told, surely: surely) }
        }
    }
    private func isFree(_ home: Home, _ pet: String) -> Bool { !home.dead.contains(pet) && home.bonds.partners(of: pet, dead: Set(home.dead)).isEmpty }

    private mutating func agree(_ one: String, _ other: String, begins: Bool) {
        let (x, y) = (String(one.prefix(1)), String(other.prefix(1)))
        guard living(x).contains(one), living(y).contains(other) else { return }
        if x != y { meet(x, y, who: (one, other)) }
        let turns = (houses[x]!.bonds.turns(one, other), houses[y]!.bonds.turns(one, other))
        if begins, turns.0 % 2 == 1 || turns.1 % 2 == 1 || !isFree(houses[x]!, one) || !isFree(houses[y]!, other) { return }
        if !begins, turns.0 % 2 == 0 { return }
        let next = Bonds.next(begins: begins, turns.0, turns.1), missed = chance.choice([nil, nil, nil, 0, 1] as [Int?])
        if x == y { houses[x]!.agreeAtHome(one, other, begins: begins, at: now * day); return }
        for (i, name, ours, theirs) in [(0, x, one, other), (1, y, other, one)] where i != missed { houses[name]!.lives(ours, theirs, turns: next, at: now * day, in: "v\(visits)") }
    }
    mutating func anything() {
        let pick = chance.random(), pair = chance.sample(Self.names, 2), one = pair[0]
        let everybody = Self.names.flatMap { houses[$0]!.ours }.sorted()
        if pick < 0.33 { meet(one, pair[1]) }
        else if pick < 0.6 { let two = chance.sample(everybody, 2); agree(two[0], two[1], begins: chance.random() < 0.7) }
        else if pick < 0.64 { let n = everybody.count + now, new = isSeven ? "\(one)\(Double(n))" : "\(one)\(n)"; if !houses[one]!.ours.contains(new) { houses[one]!.ours.append(new) } }
        else if pick < 0.72 { saves[one, default: []].append(houses[one]!) }
        else if pick < 0.8, let some = saves[one] { houses[one] = chance.choice(some) }
        else if pick < 0.84, living(one).count > 1 { let pet = chance.choice(houses[one]!.ours.sorted()); if !houses[one]!.dead.contains(pet) { houses[one]!.dead.append(pet) } }
        else if !waiting.isEmpty { let (to, told) = waiting.remove(at: chance.below(waiting.count)); deliver(to, told, surely: true) }
        let days = chance.choice([0, 1, 1, 7])
        now += days
        isSeven = isSeven || days == 7
        for name in Self.names { houses[name]!.passTime(to: now * day) }
        note()
    }
    mutating func allMeet() {
        for _ in 0..<2 { for (one, other) in [("a", "b"), ("a", "c"), ("b", "c")] {
            let (here, there) = (living(one), living(other))
            if here.isEmpty || there.isEmpty { continue }
            for i in 0..<max(here.count, there.count) { meet(one, other, surely: true, who: (here[i % here.count], there[i % there.count])) }
        } }
        note()
    }
    private mutating func note() {
        for name in Self.names {
            let home = houses[name]!
            let bonds = home.bonds.between.filter { $0.turns > 0 }.map { b in (two: [b.one, b.other].sorted(), said: "[[\([b.one, b.other].sorted().map { "\"\($0)\"" }.joined(separator: ","))],\(b.turns),[\(b.bonds.map { "[\($0.began / day),\($0.ended.map { "\($0 / day)" } ?? "null")]" }.joined(separator: ","))]]") }
            let dead = (home.dead + home.bonds.passed.map(\.key)).sorted().map { "\"\($0)\"" }
            trace += Array("[\"\(name)\",[\(bonds.sorted { $0.two.lexicographicallyPrecedes($1.two) }.map(\.said).joined(separator: ","))],[\(dead.joined(separator: ","))],\(home.visits.count)]\n".utf8)
        }
    }
    /// Bonds of which two homes don't say the same, though both know of the pets.
    var disagreements: [String] {
        Self.names.flatMap { name in houses[name]!.bonds.between.filter { b in
            let other = String(b.other.prefix(1))
            return other != name && houses[other]!.ours.contains(b.other) && houses[other]!.bonds.turns(b.one, b.other) != b.turns
        }.map { "\($0.one) \($0.other)" } }
    }
    var isCrowded: Bool { Self.names.contains { name in houses[name]!.ours.contains { houses[name]!.bonds.partners(of: $0, dead: Set(houses[name]!.dead)).count > 1 } } }
}

extension Home {
    /// Lives through a bond that was agreed on in a visit, as `begun` does for an event.
    fileprivate mutating func lives(_ ours: String, _ other: String, turns: Int, at now: Moment, in visit: String) {
        let number = (self.visit(visit)!.events.last?.eventNumber ?? 0) + 1
        let event = SharedEvent(eventNumber: number, played: "Action_PromiseEachOther", doneBy: .first, outcome: .completed, secondsIn: 0, lastedSeconds: 60, bondTurns: turns)
        _ = hear(.event(visitKey: visit, event), at: now)
        let next = nextToPlay()!
        precondition(next.event == event && self.visit(visit)!.ourPet == ours && self.visit(visit)!.guest == other)
        begun(event, in: visit, at: now)
    }
}

@Suite struct PartnersInTwoHomes {
    @Test func randomLivesComeToTheSameAsInPython() throws {
        let prints = try golden("stories")["bonds"]!.asList!
        var other: [Int] = [], apart = 0
        for (seed, print) in prints.enumerated() {
            var homes = Homes(seed)
            for _ in 0..<60 { homes.anything(); #expect(!homes.isCrowded, "\(seed)") }
            apart += homes.disagreements.isEmpty ? 0 : 1
            homes.allMeet()
            #expect(homes.disagreements.isEmpty && !homes.isCrowded, "\(seed)")
            if Sha256.digest(homes.trace).hex.prefix(16) != print.asText! { other.append(seed) }
        }
        #expect(other.isEmpty, "\(other.count) went another way, the first is \(other.first ?? -1)")
        #expect(apart > 100, "until they meet they often say something different")
    }

    private func visited(_ key: String, guest: String = "b1", _ home: inout Home, at now: Moment) -> [Said] {
        home.begin(Meet(visitKey: key, ourPet: "a1", ourSide: .first, ourHomeKey: "a/1/2", ourRun: "r", introduces: Introduction(key: guest, lineages: [founder(guest)], looks: nothingToSee), theirWorldKey: "b", theirBranch: "1", theirHomeKey: "b/1/2", commonRules: 1, canPair: true), at: now)
    }
    private func home() -> Home { var home = Home(worldKey: "a", secret: [1], run: "r", lineages: [founder("a1"), founder("a2")]); home.ours = ["a1", "a2"]; return home }
    private func told(_ visit: String, _ turns: Int, dead: Bool = false, of: String = "b1", with: String = "a1") -> Said { .bond(BondTold(visitKey: visit, bondOf: of, bondWith: with, bondTurns: turns, hasDied: dead)) }

    /// The story of the promise: the phones lose each other just then, and a week later their home says so.
    @Test func whatWasLostIsToldAsTheyMeetAgain() {
        var a = home()
        _ = visited("v1", &a, at: 0)
        a.end("v1", at: 100)
        #expect(visited("v2", &a, at: 7 * day) == [] && a.hear(told("v2", 1), at: 7 * day) == [])
        #expect(a.bonds.partners(of: "a1", dead: []) == ["b1"] && a.bonds.between[0].bonds == [Bonds.Lasting(began: 7 * day)])
        #expect(a.hear(told("v2", 1), at: 8 * day) == [] && a.bonds.turns("a1", "b1") == 1, "once more does nothing")
        #expect(visited("v3", &a, at: 9 * day) == [.bond(BondTold(visitKey: "v3", bondOf: "a1", bondWith: "b1", bondTurns: 1))], "and from now on both say it")
        #expect(a.hear(told("v3", 2), at: 9 * day) == [] && a.bonds.partners(of: "a1", dead: []) == [] && a.hear(told("v3", 1), at: 9 * day) == [] && a.bonds.turns("a1", "b1") == 2)
    }
    @Test func aWordThatComesBeforeItsVisitWaits() {
        var a = home()
        #expect(a.hear(told("v1", 1), at: 1) == [] && a.bonds.between.isEmpty)
        _ = visited("v1", &a, at: 2)
        #expect(a.bonds.partners(of: "a1", dead: []) == ["b1"])
    }
    @Test func whoHasSomebodyKeepsThatOneAndSaysSo() {
        var a = home()
        a.agreeAtHome("a1", "a2", begins: true, at: 1)
        _ = visited("v1", &a, at: 2)
        #expect(a.hear(told("v1", 1), at: 2) == [.bond(BondTold(visitKey: "v1", bondOf: "a1", bondWith: "b1", bondTurns: 2))])
        #expect(a.bonds.partners(of: "a1", dead: []) == ["a2"] && !a.canBond(in: "v1"))
    }
    @Test func aBondWithACloseRelativeIsOver() {
        var a = home()
        a.learn([Lineage(key: "b1", parents: ("a1", "x"), geneticOrigin: "o")])
        _ = a.begin(Meet(visitKey: "v1", ourPet: "a1", ourSide: .first, ourHomeKey: "a/1/2", ourRun: "r", introduces: Introduction(key: "b1", lineages: [], looks: nothingToSee), theirWorldKey: "b", theirBranch: "1", theirHomeKey: "b/1/2", commonRules: 1, canPair: true), at: 0)
        #expect(a.hear(told("v1", 1), at: 2) == [.bond(BondTold(visitKey: "v1", bondOf: "a1", bondWith: "b1", bondTurns: 2))] && !a.canBond(in: "v1"))
    }
    @Test func aDeathCountsWhateverTheTurnAndNeverForWhoCameSince() {
        var a = home()
        _ = visited("v1", &a, at: 0)
        _ = a.hear(told("v1", 1), at: 0)
        _ = visited("v2", guest: "b2", &a, at: 1)
        #expect(a.hear(told("v2", 1, dead: true), at: 1) == [] && a.bonds.passed.map(\.key) == ["b1"] && a.bonds.partners(of: "a1", dead: []) == [])
        _ = visited("v3", &a, at: 2)
        #expect(a.bonds.passed.isEmpty && a.bonds.partners(of: "a1", dead: []) == ["b1"], "whoever comes lives")
        #expect(a.hear(told("v2", 1, dead: true), at: 3) == [] && a.bonds.passed.isEmpty, "that was said before they came")
    }
    @Test func aBondIsOverByTimeAlone() {
        var a = home()
        _ = visited("v1", &a, at: 0)
        _ = a.hear(told("v1", 1), at: 0)
        a.passTime(to: 21 * day - 1)
        #expect(a.bonds.partners(of: "a1", dead: []) == ["b1"])
        a.together("a1", "b1", at: 20 * day, apartSecond: 19 * day)
        a.passTime(to: 41 * day - 1)
        #expect(a.bonds.partners(of: "a1", dead: []) == ["b1"])
        a.passTime(to: 41 * day)
        #expect(a.bonds.partners(of: "a1", dead: []) == [] && a.bonds.turns("a1", "b1") == 2)
    }
    @Test func whoeverComesAliveAfterAllFindsItsPartnerWithSomebodyElse() {
        var a = home()
        _ = visited("v1", &a, at: 0)
        _ = a.hear(told("v1", 1), at: 0)
        _ = visited("v2", guest: "b2", &a, at: 1)
        _ = a.hear(told("v2", 1, dead: true), at: 1)
        a.agreeAtHome("a1", "a2", begins: true, at: 2)
        let said = visited("v3", &a, at: 3)
        #expect(said.contains(.bond(BondTold(visitKey: "v3", bondOf: "a1", bondWith: "b1", bondTurns: 2))), "their home hears it at once")
        #expect(a.bonds.partners(of: "a1", dead: []) == ["a2"] && a.hear(told("v3", 1), at: 3) == [] && a.bonds.turns("a1", "b1") == 2)
    }
    @Test func timeWritesNoEndToABondThatADeathHasEnded() {
        var a = home()
        _ = visited("v1", &a, at: 0)
        _ = a.hear(told("v1", 1), at: 0)
        var ours = a
        ours.dead = ["a1"]
        ours.passTime(to: 60 * day)
        #expect(ours.bonds.turns("a1", "b1") == 1)
        _ = visited("v2", guest: "b2", &a, at: 1)
        _ = a.hear(told("v2", 1, dead: true), at: 1)
        a.passTime(to: 60 * day)
        #expect(a.bonds.turns("a1", "b1") == 1 && a.bonds.partners(of: "a1", dead: []) == [])
        _ = visited("v3", &a, at: 60 * day)
        a.passTime(to: 60 * day)
        #expect(a.bonds.turns("a1", "b1") == 2, "it lives after all, and now time has ended it")
    }
    @Test func nobodyIsToldOfAPetThatIsntThere() {
        var a = home()
        _ = visited("v1", &a, at: 0)
        #expect(a.hear(told("v1", 1, with: "a9"), at: 0) == [] && a.bonds.between.isEmpty && a.hear(told("v1", 1, of: "a2"), at: 0) == [] && a.bonds.between.isEmpty)
    }
}
