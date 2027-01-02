// Whole visits by the code that the app runs: `Hosting` decides, `Meeting` connects, and the air between them is that of Phone.swift.
import Foundation
import Testing
@testable import MorrowFriends
import MorrowStandInMind

/// A phone as the app is one: whatever `Hosting` asks for is done in its order, and a save is what there is after the app has ended.
private final class Player: Phone {
    var hosting: Hosting, saved: Home, isDiskFull = false, toldTooSoon = 0
    private let seed: UInt64

    init(_ world: String, seed: UInt64, lineage: Lineage? = nil) {
        self.seed = seed
        let key = "\(world)/1/5", known = lineage ?? Lineage(key: key, foundedIn: world)
        var home = Home(worldKey: world, secret: secret(world), run: "\(world)-run-0", lineages: [known]); home.ours = [key]
        saved = home
        hosting = Hosting(home, pet: Player.pet(world, key), mind: StandInMind(seed: seed), clock: 1_000_000)
        super.init(world)
    }
    private static func pet(_ world: String, _ key: String) -> Hosting.Pet { Hosting.Pet(parent(key), homeKey: "\(world)/1/2", branch: "1", looks: .object(["species": .text("Species_Morrow"), "nameShown": .text("Pet of \(world)")])) }

    func call(_ now: Double) -> [Meeting.Do] {
        hosting = Hosting(saved, pet: hosting.pet, mind: StandInMind(seed: seed), clock: 1_000_000)
        meeting = Meeting(name: newName(), patience: patience, book: book) { PretendLocks() }
        _ = hosting.pass(to: now, clock: clock)
        return run(hosting.call(), now)
    }
    override func heard(_ one: Meeting.News, _ now: Double) -> [Meeting.Do] { let out = run(hosting.hear(one), now); if case .over = one { meeting = nil }; return out }

    func run(_ asks: [Hosting.Ask], _ now: Double) -> [Meeting.Do] {
        var out: [Meeting.Do] = []
        for ask in asks {
            switch ask {
            case .look: out += meeting?.look(at: now) ?? []
            case .touch(let found): out += meeting?.touch(found.id, at: now) ?? []
            case .save: if isDiskFull { return out + (meeting?.part(at: now) ?? []) }; saved = hosting.home
            case .say(let messages):
                // Nothing between two homes is told before it is on the disk.
                if saved.pairings.count < hosting.home.pairings.count || saved.offers != hosting.home.offers, messages.contains(where: { if case .said(.offer) = $0 { true } else if case .said(.yes) = $0 { true } else { false } }) { toldTooSoon += 1 }
                out += messages.flatMap { meeting?.say($0, at: now) ?? [] }
            case .rest: out += meeting?.rest(at: now) ?? []
            case .wake: out += meeting?.wake(at: now) ?? []
            case .part: out += meeting?.part(at: now) ?? []
            }
        }
        return out
    }
    func ends() { meeting = nil; saved.goOn(run: "\(world)-run-\(Int.random(in: 1..<1_000_000_000))", at: clock); hosting = Hosting(saved, pet: hosting.pet, mind: StandInMind(seed: seed), clock: 1_000_000) }
}

private func wait(_ air: Air, _ seconds: Double = 600, until isThere: () -> Bool = { false }) -> Bool {
    let end = air.now + seconds
    while air.now < end { if isThere() { return true }; air.pass(0.25); for one in air.phones { let p = one as! Player; air.run(p.run(p.hosting.pass(to: air.now, clock: p.clock), air.now), of: p) } }
    return isThere()
}
private func together(_ a: Player, _ b: Player, _ air: Air) -> Bool {
    for p in [a, b] { air.run(p.call(air.now), of: p) }
    guard wait(air, 30, until: { a.hosting.part == .signs && b.hosting.part == .signs }) else { return false }
    for (one, other) in [(a, b), (b, a)] { let same = one.hosting.found.first { f in other.hosting.found.contains { $0.signs == f.signs } }!; air.run(one.run(one.hosting.touch(same.id), air.now), of: one) }
    return wait(air, 10) { a.hosting.part == .here && b.hosting.part == .here }
}
private func helps(_ p: Player, _ air: Air) { air.run(p.run(p.hosting.help(), air.now), of: p) }

@Suite struct AsTheAppDoesIt {
    /// Many kinds of pets, and each time the same: they play, one of them scrapes a nest, both players tap it, and an egg lies in each home.
    @Test(arguments: 0..<12) func fromTheFirstCallToAnEggInEachHome(_ seed: Int) throws {
        let a = Player("alder", seed: UInt64(seed)), b = Player("birch", seed: UInt64(seed + 100)), air = Air(a, b)
        #expect(together(a, b, air) && a.hosting.guest?.name == "Pet of birch" && b.hosting.guest?.name == "Pet of alder")
        #expect(a.hosting.nest == .none && VisitWords.key(a.hosting) == "arrives")
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun }, "they never came to like each other")
        helps(a, air)
        #expect(a.hosting.nest == .ours)
        try #require(wait(air, 10) { b.hosting.nest == .theirs })
        helps(b, air)
        try #require(wait(air, 10) { a.hosting.nest == .egg && b.hosting.nest == .egg })
        #expect(wait(air, 60) { a.hosting.doing == nil && a.hosting.moment == nil })
        #expect(!wait(air, 10) { a.hosting.doing != nil || VisitWords.key(a.hosting) != "nest.egg" }, "and everybody has time to see it")
        let one = try #require(a.hosting.eggs.first), other = try #require(b.hosting.eggs.first)
        #expect(a.hosting.eggs.count == 1 && b.hosting.eggs.count == 1 && one.childKey != other.childKey && one.forHome == "alder/1/2" && other.forHome == "birch/1/2")
        #expect(a.saved.pairings == b.saved.pairings && a.saved.deliveries.count == 1 && a.saved == a.hosting.home)
        air.run(a.run(a.hosting.goodbye(), air.now), of: a)
        #expect(wait(air, 5) { b.hosting.part == .over(.parted) } && a.hosting.part == .over(.parted))
        #expect(a.toldTooSoon + b.toldTooSoon == 0)
        let (mine, theirs) = (a.saved.visits[0].events, b.saved.visits[0].events)
        #expect(!mine.isEmpty && zip(mine, theirs).allSatisfy { $0 == $1 } && abs(mine.count - theirs.count) <= 1)
        // What they did lasted as long as life said, and not until the phones were asked again.
        #expect(mine.filter { $0.outcome == .completed }.allSatisfy { 5...42 ~= $0.lastedSeconds })
    }

    @Test func aPocketInTheMiddle() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.doing != nil && b.hosting.doing != nil })
        air.run(b.run(b.hosting.rest(), air.now), of: b)
        try #require(wait(air, 20) { a.hosting.isAway })
        #expect(VisitWords.key(a.hosting) == "away" && VisitWord.all(a.hosting) == [.goodbye])
        _ = wait(air, 40)
        air.run(b.run(b.hosting.wake(), air.now), of: b)
        try #require(wait(air, 20) { !a.hosting.isAway && !b.hosting.isAway })
        #expect(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun }, "and they go on")
        air.run(b.run(b.hosting.rest(), air.now), of: b)
        #expect(wait(air, 140) { a.hosting.part == .over(.lost) })
    }

    /// Both help, and just then the phones lose each other. Whoever heard has an egg, and the other gets it as they meet again.
    @Test func anEggThatIsOwed() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        helps(a, air)
        try #require(wait(air, 10) { b.hosting.nest == .theirs })
        helps(b, air)
        air.isClear = false
        #expect(wait(air, 200) { a.hosting.part == .over(.lost) && b.hosting.part == .over(.lost) })
        #expect(b.hosting.isOwed && VisitWords.key(b.hosting) == "over.owed" && b.hosting.eggs.isEmpty)
        for p in [a, b] { p.ends() }
        air.isClear = true
        #expect(together(a, b, air))
        #expect(wait(air, 10) { b.hosting.eggs.count == 1 && a.hosting.eggs.isEmpty && a.saved.deliveries.count == 1 }, "ours came long ago")
    }

    /// Life hears of all that `Home` has of a visit, once, and in the order in which it came.
    @Test func whatLifeIsTold() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        #expect(together(a, b, air))
        // Until they have run after a ball, too, if they ever want to.
        _ = wait(air) { a.hosting.home.visits[0].events.count > 3 && !a.hosting.home.visits[0].things.isEmpty }
        air.run(a.run(a.hosting.goodbye(), air.now), of: a)
        #expect(wait(air, 5) { b.hosting.part == .over(.parted) })
        for p in [a, b] {
            let visit = p.hosting.home.visits[0], tells = p.hosting.takeTells()
            guard case .meets(let meet)? = tells.first, case .ends(let over)? = tells.last else { Issue.record("\(tells)"); continue }
            #expect(meet.visitKey == visit.visitKey && over == visit.visitKey && meet.ourRun == p.hosting.home.run && meet.introduces.key == visit.guest)
            var events: [SharedEvent] = [], things: [VisitThing] = []
            for one in tells {
                switch one {
                case .did(let event, let key, _): events.append(event); let isThere = (event.withThing ?? 0) <= things.count; #expect(key == visit.visitKey && isThere)
                case .brings(let thing, _, let isOurs): things.append(thing); #expect(isOurs == (thing.broughtBySide == visit.ourSide))
                default: break
                }
            }
            #expect(events.count > 3 && events == visit.events && things == visit.things)
            let again = p.hosting.takeTells()
            #expect(again.isEmpty)
        }
    }

    /// Two who would promise themselves to each other. Each home says which turn it was at, and a home in which ours has a partner already doesn't let it.
    @Test func aPromise() throws {
        struct Promises: Mind {
            var asks: Want? = Want("Action_PromiseEachOther")
            mutating func wants() -> Want? { defer { asks = nil }; return asks }
            func joins(_ action: String) -> Bool { true }; func could(_ action: String) -> Bool { true }; func lasts(_ action: String, isOurs: Bool) -> Int { isOurs ? 4 : 900 }
            func doesWell(_ action: String, isOurs: Bool) -> Double { 0.5 }; func lived(_ event: SharedEvent) {}; var wouldHaveYoung: Bool { false }
        }
        for isTaken in [false, true] {
            let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b); #expect(together(a, b, air))
            a.hosting.mind = Promises(); b.hosting.mind = Promises(asks: nil)
            if isTaken {
                // At home birch's pet has been somebody's for long.
                let ours = b.hosting.pet.parent.key; var home = b.hosting.home; home.ours.append("birch/1/9"); home.lived(ours, "birch/1/9", turns: 1, together: 999_000, apart: 999_500, at: 1_000_000)
                #expect(home.bonds.turns("birch/1/9", ours) == 1 && home.bonds.between[0].togetherSecond == 999_000 && !home.canBond(in: home.visits[0].visitKey))
                home.lived(ours, "nobody/1/1", turns: 3, together: 1, apart: 1, at: 1_000_000); #expect(home.bonds.turns(ours, "nobody/1/1") == 0); continue
            }
            try #require(wait(air, 60) { a.hosting.doing != nil }); #expect(wait(air, 20) { a.hosting.doing == nil && b.hosting.doing == nil })
            for p in [a, b] { let event = p.hosting.home.visits[0].events.first; #expect(event?.bondTurns == 1 && (event?.lastedSeconds ?? 99) < 7, "the shorter of the two counts"); #expect(p.hosting.home.bonds.turns(a.hosting.pet.parent.key, b.hosting.pet.parent.key) == 1) }
        }
    }

    /// There is no room at home: one is told so as one taps, for a moment, and the friend hears nothing of it. With room again one can help after all.
    @Test func noRoom() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b); a.hosting.pet.hasRoom = false
        #expect(together(a, b, air)); try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        #expect(!VisitWords.key(a.hosting).hasPrefix("nest.full")); helps(a, air)
        #expect(a.hosting.nest == .begun && a.hosting.home.offers.isEmpty && VisitWords.key(a.hosting) == "nest.full"); #expect(!wait(air, 4) { b.hosting.nest != .begun })
        #expect(wait(air, 3) { VisitWords.key(a.hosting) != "nest.full" }, "and then the names are there again")
        a.hosting.pet.hasRoom = true; helps(a, air); #expect(a.hosting.nest == .ours && wait(air, 10) { b.hosting.nest == .theirs })
    }

    /// Nobody is asked anything: no yes, no no, and nothing written. Whoever doesn't tap gets no egg, the visit goes on, and the nest stays open to both until the goodbye.
    @Test func whoeverDoesntTapGetsNone() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b); #expect(together(a, b, air)); var done = 0, was = false
        for everything in [false, true] { #expect(VisitWord.all(a.hosting, everything: everything) == [.goodbye]) }
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        func asksNothing(_ p: Player) -> Bool { VisitWords.standard.line(p.hosting, name: "Pip").says.isEmpty && VisitWord.all(p.hosting) == [.goodbye] }
        #expect(!wait(air, 40) { !asksNothing(a) || !asksNothing(b) }); #expect(VisitWord.all(a.hosting, everything: true) == [.nest, .goodbye])
        helps(b, air); #expect(wait(air, 10) { a.hosting.nest == .theirs } && b.hosting.nest == .ours && VisitWord.all(b.hosting, everything: true) == [.goodbye])
        let straw = b.saved.offers; for _ in 0..<5 { helps(b, air) }; #expect(b.hosting.nest == .ours && b.saved.offers == straw && straw.count == 1, "more taps take nothing back, and tell nothing")
        #expect(!wait(air, 240) { let does = a.hosting.doing != nil; if does, !was { done += 1 }; was = does; return !asksNothing(a) || !asksNothing(b) || a.hosting.nest != .theirs }); #expect(done >= 2, "they go on playing: \(done)")
        air.run(a.run(a.hosting.goodbye(), air.now), of: a); #expect(wait(air, 5) { b.hosting.part == .over(.parted) })
        for p in [a, b] { #expect(p.hosting.eggs.isEmpty && p.saved.offers.isEmpty && p.saved.reservations.isEmpty && !p.hosting.isOwed) }
    }
    /// The nest is there while the two run about, and can be helped with then.
    @Test func inTheMiddleOfAGame() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b); #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun }); try #require(wait(air, 90) { a.hosting.doing != nil && b.hosting.doing != nil })
        #expect(a.hosting.canHelp && b.hosting.canHelp); helps(a, air); helps(b, air); #expect(wait(air, 10) { a.hosting.eggs.count == 1 && b.hosting.eggs.count == 1 })
    }
    /// Both names, and while a trouble stands there, none. Before somebody is here, and after, there is only ours.
    @Test func whoStandsInTheSky() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b); #expect(VisitWords.names(a.hosting, name: "Pip") == "Pip" && VisitWords.names(a.hosting, name: nil) == "")
        #expect(together(a, b, air)); let both = VisitWords.names(a.hosting, name: "Pip"), guest = a.hosting.guest?.name; #expect(both == (guest.map { "Pip, " + $0 } ?? "Pip")); #expect(VisitWords.standard.line(a.hosting, name: "Pip").says.isEmpty)
        air.run(a.run(a.hosting.goodbye(), air.now), of: a); #expect(VisitWords.names(a.hosting, name: "Pip") == "Pip")
    }

    /// Brother and sister can play, and never build a nest: nothing would come of it. So nobody has to hear that either.
    @Test func ofTheseTwoNothingComes() throws {
        func kin(_ world: String) -> Lineage { Lineage(key: "\(world)/1/5", parents: ("rowan/1/1", "rowan/1/2"), geneticOrigin: "\(world)/origin") }
        let a = Player("alder", seed: 1, lineage: kin("alder")), b = Player("birch", seed: 2, lineage: kin("birch")), air = Air(a, b); var played = false
        #expect(together(a, b, air)); #expect(!wait(air, 600) { played = played || a.hosting.doing != nil; return a.hosting.nest != .none || b.hosting.nest != .none }); #expect(played)
        helps(a, air); #expect(a.hosting.home.offers.isEmpty)
    }

    /// Both would like to romp, and ask in the same moment. Nobody has said no to anybody.
    @Test func bothAskAtOnce() throws {
        for seed in 0..<20 {
            let a = Player("alder", seed: UInt64(seed)), b = Player("birch", seed: UInt64(seed + 50)), air = Air(a, b); var isTurnedDown = false
            #expect(together(a, b, air))
            _ = wait(air, 60) { isTurnedDown = isTurnedDown || VisitWords.key(a.hosting).hasPrefix("declines") || VisitWords.key(b.hosting).hasPrefix("declines"); return a.hosting.doing != nil && b.hosting.doing != nil }
            #expect(a.hosting.doing?.begun == b.hosting.doing?.begun && !isTurnedDown)
        }
    }

    @Test func whatIsKeptBetweenVisits() throws {
        let egg = try #require(Rehearsal.egg.play(Hosting.Pet(parent("ours/1/5"), homeKey: "ours/1/2", branch: "1", looks: nothingToSee), with: Hosting.Pet(parent("theirs/1/5"), homeKey: "theirs/1/2", branch: "1", looks: nothingToSee)))
        let one = Dealings(home: egg.home, eggs: egg.eggs), line = try one.line()
        #expect(one.eggs.count == 1 && !line.contains(10), "it has to fit into one line of a save")
        #expect(try Dealings(reading: line) == one)
        #expect(throws: (any Error).self) { try Dealings(reading: Array(line.dropLast())) }
        var later = one; later.home.goOn(run: "another", at: 2_000_000)
        #expect(later.home.visits.allSatisfy { !$0.isUnderWay } && later.home.run != egg.home.run)
    }

    /// What can't be written down is told to nobody.
    @Test func aFullDisk() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        a.isDiskFull = true
        helps(a, air)
        #expect(wait(air, 10) { b.hosting.part == .over(.parted) } && b.hosting.home.offers.isEmpty && a.saved.offers.isEmpty)
    }

    /// Every moment a player can meet, as it is rehearsed for pictures, is there and has words of its own.
    @Test func everyMomentHasItsWords() throws {
        func pet(_ world: String) -> Hosting.Pet { Hosting.Pet(parent("\(world)/1/5"), homeKey: "\(world)/1/2", branch: "1", looks: .object(["nameShown": .text("Umber")])) }
        let words = VisitWords.standard
        var used: Set<String> = []
        for moment in Rehearsal.allCases {
            let played = moment.play(pet("ours"), with: pet("theirs"))
            guard let hosting = played else { Issue.record("\(moment) never comes"); continue }
            let line = words.line(hosting, name: "Pip")
            used.insert(line.key)
            #expect(!line.aloud.isEmpty && !(line.says + line.aloud).contains("{"), "\(moment): \(line)")
        }
        let nest = try #require(Rehearsal.nest.play(pet("ours"), with: pet("theirs")))
        #expect(nest.nest == .begun && Rehearsal.egg.play(pet("ours"), with: pet("theirs"))?.eggs.count == 1)
        let unseen = Set(words.all.keys).subtracting(used).filter { !$0.hasPrefix("word.") }
        #expect(unseen.isSubset(of: ["back", "coming", "declines.ours", "declines.theirs", "family", "here.a", "here.b", "here.c", "how", "other", "somebody", "unsaved", "won.ours", "won.theirs"]), Comment(rawValue: unseen.sorted().joined(separator: " ")))
        for (key, lines) in words.all where key != "how" { for line in lines { #expect(!line.contains(where: \.isNumber) && line.split(separator: " ").count <= 19 && !line.contains(where: { "'!".contains($0) }), "\(line)") }; #expect(key == "family" || key.hasPrefix("word.") || lines[0].split(separator: " ").count <= 9, "\(lines[0])"); #expect(!lines.last!.isEmpty, "\(key)") }
        // What one sees isn't written, and that is most of it.
        #expect(words.all.filter { $0.value[0].isEmpty }.count == 21)
        for word in VisitWord.allCases { #expect(!word.says.isEmpty && word.aloud != word.says) }
        #expect(words.line("arrives", name: nil, guest: "{name}{guest}" + String(repeating: "x", count: 60)).aloud == "nameguestxxxxxxxx\u{2026} has come.")
    }
}

private extension Rehearsal {
    /// With two who stand in, and never say no.
    func play(_ pet: Hosting.Pet, with friend: Hosting.Pet) -> Hosting? { play(pet, with: friend) { StandInMind(seed: UInt64(3 + $0), isEager: true) } }
}
