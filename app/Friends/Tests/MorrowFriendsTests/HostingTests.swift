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
private func says(yes p: Player, _ air: Air) { air.run(p.run(p.hosting.consent(), air.now), of: p) }

@Suite struct AsTheAppDoesIt {
    /// Many kinds of pets, and each time the same: they play, one of them scrapes a nest, both players touch it, and an egg lies in each home.
    @Test(arguments: 0..<12) func fromTheFirstCallToAnEggInEachHome(_ seed: Int) throws {
        let a = Player("alder", seed: UInt64(seed)), b = Player("birch", seed: UInt64(seed + 100)), air = Air(a, b)
        #expect(together(a, b, air) && a.hosting.guest?.name == "Pet of birch" && b.hosting.guest?.name == "Pet of alder")
        #expect(a.hosting.nest == .none && VisitWords.key(a.hosting) == "arrives")
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun }, "they never came to like each other")
        says(yes: a, air)
        #expect(a.hosting.nest == .ours)
        try #require(wait(air, 10) { b.hosting.nest == .theirs })
        says(yes: b, air)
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

    /// Both say yes, and just then the phones lose each other. Whoever heard has an egg, and the other gets it as they meet again.
    @Test func anEggThatIsOwed() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        says(yes: a, air)
        try #require(wait(air, 10) { b.hosting.nest == .theirs })
        says(yes: b, air)
        air.isClear = false
        #expect(wait(air, 200) { a.hosting.part == .over(.lost) && b.hosting.part == .over(.lost) })
        #expect(b.hosting.isOwed && VisitWords.key(b.hosting) == "over.owed" && b.hosting.eggs.isEmpty)
        for p in [a, b] { p.ends() }
        air.isClear = true
        #expect(together(a, b, air))
        #expect(wait(air, 10) { b.hosting.eggs.count == 1 && a.hosting.eggs.isEmpty && a.saved.deliveries.count == 1 }, "ours came long ago")
    }

    @Test func aFingerOffTheNestAndNoRoom() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        a.hosting.pet.hasRoom = false
        #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        says(yes: a, air)
        #expect(a.hosting.nest == .full && a.hosting.home.offers.isEmpty && VisitWord.all(a.hosting) == [.goodbye])
        a.hosting.pet.hasRoom = true
        #expect(VisitWord.all(a.hosting) == [.nest, .off] && VisitWords.key(a.hosting) == "nest.begun", "there is room now, and so it is asked again")
        says(yes: a, air)
        #expect(a.hosting.nest == .ours)
        air.run(a.run(a.hosting.withdraw(), air.now), of: a)
        #expect(a.hosting.nest == .none && a.saved.offers.isEmpty && a.saved.reservations.isEmpty)
        #expect(wait(air, 120) { a.hosting.nest == .begun }, "and one can say yes again")
        says(yes: a, air)
        #expect(a.hosting.nest == .ours)
    }

    /// A no is a no for this visit: nobody asks again, also when the friend would like to. But whoever touches the straw after all has said yes.
    @Test func aNoIsntAskedAgain() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        #expect(together(a, b, air)); try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun && a.hosting.doing == nil && b.hosting.doing == nil })
        #expect(a.hosting.asks && VisitWord.all(a.hosting) == [.nest, .off] && VisitWords.key(a.hosting) == "nest.begun")
        air.run(a.run(a.hosting.refuse(), air.now), of: a); func quiet() -> Bool { !a.hosting.asks && VisitWord.all(a.hosting) == [.goodbye] && !VisitWords.key(a.hosting).hasPrefix("nest") }; #expect(quiet())
        says(yes: b, air); #expect(wait(air, 10) { a.hosting.nest == .theirs } && quiet()); #expect(b.hosting.waits || b.hosting.doing != nil); #expect(!wait(air, 90) { a.hosting.asks })
        #expect(wait(air, 60) { a.hosting.nest == .theirs && a.hosting.doing == nil }); says(yes: a, air); #expect(wait(air, 10) { a.hosting.eggs.count + b.hosting.eggs.count > 0 })
    }
    /// Both names, and while a question or a trouble stands there, none. Before somebody is here, and after, there is only ours.
    @Test func whoStandsInTheSky() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b); #expect(VisitWords.names(a.hosting, name: "Pip") == "Pip" && VisitWords.names(a.hosting, name: nil) == "")
        #expect(together(a, b, air)); let both = VisitWords.names(a.hosting, name: "Pip"), guest = a.hosting.guest?.name; #expect(both == (guest.map { "Pip, " + $0 } ?? "Pip")); #expect(VisitWords.standard.line(a.hosting, name: "Pip").says.isEmpty)
        air.run(a.run(a.hosting.goodbye(), air.now), of: a); #expect(VisitWords.names(a.hosting, name: "Pip") == "Pip")
    }

    /// Brother and sister can play, and nobody hears why there is no egg.
    @Test func ofTheseTwoNothingComes() throws {
        func kin(_ world: String) -> Lineage { Lineage(key: "\(world)/1/5", parents: ("rowan/1/1", "rowan/1/2"), geneticOrigin: "\(world)/origin") }
        let a = Player("alder", seed: 1, lineage: kin("alder")), b = Player("birch", seed: 2, lineage: kin("birch")), air = Air(a, b)
        #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        says(yes: a, air)
        try #require(wait(air, 10) { b.hosting.nest == .theirs })
        says(yes: b, air)
        #expect(wait(air, 3) { VisitWords.key(b.hosting) == "nothing" && b.hosting.nest == .none })
        #expect(wait(air, 120) { b.hosting.doing != nil } && a.hosting.eggs.isEmpty && b.hosting.eggs.isEmpty)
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

    @Test func whatIsKeptBetweenVisits() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "shelf-\(UInt64.random(in: 0 ... .max))"), shelf = Shelf(folder); defer { try? FileManager.default.removeItem(at: folder) }
        #expect(try await shelf.read() == nil)
        let egg = try #require(Rehearsal.egg.play(Hosting.Pet(parent("ours/1/5"), homeKey: "ours/1/2", branch: "1", looks: nothingToSee), with: Hosting.Pet(parent("theirs/1/5"), homeKey: "theirs/1/2", branch: "1", looks: nothingToSee)))
        var one = Shelved(home: egg.home, eggs: egg.eggs)
        try await shelf.write(one)
        #expect(try await shelf.read() == one)
        one.goOn(at: 2_000_000)
        #expect(one.home.visits.allSatisfy { !$0.isUnderWay } && one.home.run != egg.home.run)
        #expect(Shelved.new().home.worldKey != Shelved.new().home.worldKey)
        // What a later game has written, or what is broken, is left as it is.
        for (text, newer) in [(#"{"version":9}"#, true), ("half a fi", false)] {
            try Data(text.utf8).write(to: folder.appending(path: "friends.json"))
            let trouble = await #expect(throws: (any Error).self) { try await shelf.read() }
            #expect((trouble as? Shelf.Trouble == .newer(9)) == newer)
            #expect(try String(contentsOf: folder.appending(path: "friends.json"), encoding: .utf8) == text)
        }
    }

    /// What can't be written down is told to nobody.
    @Test func aFullDisk() throws {
        let a = Player("alder", seed: 1), b = Player("birch", seed: 2), air = Air(a, b)
        #expect(together(a, b, air))
        try #require(wait(air) { a.hosting.nest == .begun && b.hosting.nest == .begun })
        a.isDiskFull = true
        says(yes: a, air)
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
        #expect(words.all.filter { $0.value[0].isEmpty }.count == 18)
        for word in VisitWord.allCases { #expect(!word.says.isEmpty && word.aloud != word.says) }
        #expect(words.line("arrives", name: nil, guest: "{name}{guest}" + String(repeating: "x", count: 60)).aloud == "nameguestxxxxxxxx\u{2026} has come.")
    }
}

private extension Rehearsal {
    /// With two who stand in, and never say no.
    func play(_ pet: Hosting.Pet, with friend: Hosting.Pet) -> Hosting? { play(pet, with: friend) { StandInMind(seed: UInt64(3 + $0), isEager: true) } }
}
