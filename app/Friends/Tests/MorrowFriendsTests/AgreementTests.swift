// The agreement of section 12: as many stories as one likes, the very same as Python tells them, and each cell of the table on the page.
//
//     STORIES=1000000 swift test -Xswiftc -O --package-path app/Friends --filter manyStories
//
// What it counts is what `uv run python tools/tests/homes.py 1000000` counts.
import Foundation
import Testing
@testable import MorrowFriends

/// Plays stories on all cores there are, and gives back what went wrong and what came of them.
private func play(_ seeds: Range<Int>, flaw: Flaw = .never) async -> (wrong: [Int: String], came: [String: Int]) {
    let each = 250
    return await withTaskGroup(of: ([Int: String], [String: Int]).self) { group in
        for first in stride(from: seeds.lowerBound, to: seeds.upperBound, by: each) {
            group.addTask {
                var wrong: [Int: String] = [:], came: [String: Int] = [:]
                for seed in first..<min(first + each, seeds.upperBound) {
                    let (failed, story) = Story.play(seed, flaw: flaw)
                    wrong[seed] = failed
                    came.merge(story.came, uniquingKeysWith: +)
                }
                return (wrong, came)
            }
        }
        var wrong: [Int: String] = [:], came: [String: Int] = [:]
        for await one in group { wrong.merge(one.0) { a, _ in a }; came.merge(one.1, uniquingKeysWith: +) }
        return (wrong, came)
    }
}

@Suite struct Agreement {
    @Test func chanceIsPythons() throws {
        var chance = PythonRandom(12345)
        for one in try golden("stories")["chance"]!.asList! {
            #expect(chance.random() == one["random"]!.asNumber!)
            #expect(chance.below(1000) == one["below"]!.asWhole!)
            #expect(chance.sample(Array(0..<30), 3) == one["sample"]!.asList!.map { $0.asWhole! })
        }
    }

    /// After every boundary of every home: what is settled, approved, offered, kept, delivered, which visits there are, and all that is said.
    @Test func theSameStoriesComeToTheSameAsInPython() throws {
        let prints = try golden("stories")["stories"]!.asList!, came = try golden("stories")["came"]!
        var all: [String: Int] = [:], other: [Int] = []
        for (seed, print) in prints.enumerated() {
            let (wrong, story) = Story.play(seed, isTraced: true)
            #expect(wrong == nil, "story \(seed)")
            if String(Sha256.digest(story.trace).hex.prefix(16)) != print.asText! { other.append(seed) }
            all.merge(story.came, uniquingKeysWith: +)
        }
        #expect(other.isEmpty, "\(other.count) stories went another way, the first is \(other.first ?? -1)")
        guard case .object(let python) = came else { Issue.record("there is no count"); return }
        #expect(all.filter { $0.value > 0 } == python.compactMapValues(\.asWhole).filter { $0.value > 0 })
    }

    @Test func manyStories() async {
        let stories = ProcessInfo.processInfo.environment["STORIES"].flatMap(Int.init) ?? 6000
        let (wrong, came) = await play(0..<stories)
        #expect(wrong.isEmpty, "\(wrong.count) went wrong, such as \(wrong.min { $0.key < $1.key }.map { "\($0.key): \($0.value)" } ?? "")")
        #expect(came["eggs that came", default: 0] > stories / 3 && came["phones restored", default: 0] > stories / 4)
        print("\(stories) stories:", came.sorted { $0.value > $1.value }.map { "\($0.value) \($0.key)" }.joined(separator: ", "))
    }

    /// If the stories couldn't tell a good app from a bad one, they would show nothing.
    @Test(arguments: [
        (Flaw.saysItBeforeItIsSaved, "a yes counts that nobody gave"), (.goesOnVisiting, "a home said yes to what its player had taken back"),
        (.neverSaysItAgain, "both homes agreed on an egg, and one doesn't know"), (.losesRefusals, "a place is kept for nothing"),
        (.letsAnyEggIn, "more are let in than there is room for"), (.takesOldRequests, "one request was done twice"),
        (.believesAnySeal, "a yes counts that nobody gave"), (.losesWhatComesEarly, "a player never hears that the friend said yes"),
    ]) func whatIsLeftOutIsCaught(_ flaw: Flaw, _ why: String) async {
        for first in stride(from: 0, to: 30_000, by: 3000) {
            if await play(first..<(first + 3000), flaw: flaw).wrong.values.contains(why) { return }
        }
        Issue.record("nobody noticed \(flaw)")
    }
}

// ---- The page ----

/// One home of A's about visit v, as test_agreement.py has it: what it says itself is a1, and B's part of it b1.
private struct Cell {
    var home = Home(worldKey: "A", secret: secret("A"), run: "now", lineages: [founder("p2")])

    static func meet(_ key: String, run: String = "now", from world: String = "B") -> Meet {
        Meet(visitKey: key, ourPet: "p2", ourSide: .first, ourHomeKey: "A/1/2", ourRun: run, introduces: Introduction(key: "p1", lineages: [], looks: nothingToSee), theirWorldKey: world, theirBranch: "2", theirHomeKey: "\(world)/1/2", commonRules: 1, canPair: true)
    }
    /// Another pet of the same home, that isn't on this visit.
    static func somebodyElses(_ key: String) -> Offer { var o = offer(key); o.brings.parentKey = "p0"; o.brings.lineages = [founder("p0")]; return o }
    static func offer(_ key: String, isKin: Bool = false, visit: String = "v") -> Offer {
        let from = isKin ? Lineage(key: "p1", parents: ("p2", "x"), geneticOrigin: "p1") : founder("p1"), p = parent("p1")
        return Offer(Contribution(offerKey: "B/1/2/\(key)", parentKey: "p1", homeKey: "B/1/2", worldKey: "B", species: p.species, lineages: [from], firstSet: p.firstSet, secondSet: p.secondSet), inVisit: visit, pairedBy: "Pairing_Friends", rulesVersion: 1, secondsIn: 5)
    }
    /// What comes of an offer of A's, as A would write it, and that one.
    static func pairing(_ ours: String, _ theirs: Offer) -> Pairing {
        let p = parent("p2")
        let a = Contribution(offerKey: "A/1/2/\(ours)", parentKey: "p2", homeKey: "A/1/2", worldKey: "A", species: p.species, lineages: [founder("p2")], firstSet: p.firstSet, secondSet: p.secondSet)
        return Pairing(Offer(a, inVisit: theirs.inVisit, pairedBy: theirs.pairedBy, rulesVersion: 1, secondsIn: 0), theirs, by: plain)!
    }
    static let forgotten = pairing("a9", offer("b9", visit: "u")), anySeal = String(repeating: "0", count: 64)

    init(_ state: Home.State) {
        _ = home.begin(Cell.meet("v"), at: 0, by: plain)
        if state != .open { _ = consent("a1") }
        if state == .approved || state == .final { _ = home.hear(.offer(Cell.offer("b1")), at: 0, by: plain) }
        if state == .final { _ = home.hear(.yes(home.pairings[0], seal: "theirs", returns: nil), at: 0, by: plain) }
        precondition(home.state(of: "v") == state)
    }
    mutating func consent(_ part: String, hasRoom: Bool = true) -> [Said] { home.consent(in: "v", offerPart: part, parent: parent("p2"), hasRoom: hasRoom, at: 9, by: plain) }
    mutating func hear(_ pairing: Pairing, returns: String? = nil) -> [Said] { home.hear(.yes(pairing, seal: "theirs", returns: returns), at: 9, by: plain) }

    /// What became of a home, in the words of the page.
    static func told(_ before: Home, _ after: Home, _ said: [Said], egg: Offspring?) -> String {
        var words: [String] = []
        if after.state(of: "v") != before.state(of: "v") { words.append("now \(after.state(of: "v").rawValue)") }
        words += after.settled.filter { !before.settled.contains($0) }.map { "noted as \($0.became.rawValue)" }
        let (had, has) = (Set(before.reservations), Set(after.reservations))
        if !has.subtracting(had).isEmpty { words.append("takes a place") } else if !had.subtracting(has).isEmpty { words.append("frees its place") }
        if egg != nil { words.append("the egg begins") }
        let waited = before.theirOffer(in: "v"), waits = after.theirOffer(in: "v")
        if let waits, waits != waited { words.append("theirs waits") } else if waited != nil, waits == nil, said.isEmpty { words.append("theirs goes") }
        words += said.map { one in
            switch one {
            case .offer: "sends our offer"
            case .yes(_, _, let returns): returns == nil ? "sends our yes" : "sends our yes, with their seal"
            default: "refuses theirs"
            }
        }
        return words.isEmpty ? "nothing" : words.joined(separator: "; ")
    }
}

@Suite struct TheTableOnThePage {
    private typealias Does = @Sendable (inout Cell, inout Offspring?) -> [Said]
    /// Each row of the page, in the order it has there, and what happens in it.
    private static let rows: [(String, Does)] = [
        ("`Consent`: the player says yes", { c, _ in c.consent("a2") }),
        ("- and their offer is here", { c, _ in c.consent("a2") }),
        ("- and their offer is here, but the two may be kin", { c, _ in c.consent("a2") }),
        ("- but our pet won't, or there is no room", { c, _ in c.consent("a2", hasRoom: false) + c.home.consent(in: "v", offerPart: "a3", parent: nil, hasRoom: true, at: 9, by: plain) }),
        ("- but the guest is from another copy of our own world", { c, _ in c.consent("a2") }),
        ("`OfferArrives`: another offer of theirs", { c, _ in c.home.hear(.offer(Cell.offer("b2")), at: 9, by: plain) }),
        ("- but the two may be kin", { c, _ in c.home.hear(.offer(Cell.offer("b2", isKin: true)), at: 9, by: plain) }),
        ("- that is in something we approved", { c, _ in c.home.hear(.offer(Cell.offer("b1")), at: 9, by: plain) }),
        ("- that isn't the guest's own", { c, _ in c.home.hear(.offer(Cell.somebodyElses("b2")), at: 9, by: plain) }),
        ("`ApprovalArrives`: their yes to what we approved", { c, _ in c.hear(c.home.pairings[0]) }),
        ("- to our open offer", { c, _ in c.hear(Cell.pairing("a1", c.asOurs("b1"))) }),
        ("- to our open offer, but the two may be kin", { c, _ in c.hear(Cell.pairing("a1", c.asOurs("b1", isKin: true))) }),
        ("- to our open offer, with one that isn't the guest's own", { c, _ in c.hear(Cell.pairing("a1", Cell.somebodyElses("b1"))) }),
        ("- to either of these, but not letter for letter", { c, _ in var p = Cell.pairing("a1", Cell.offer("b1")); p.children[0].firstSet = genes("other"); return c.hear(p) }),
        ("- to anything else, and it brings our own seal back", { c, _ in c.hear(Cell.forgotten, returns: Cell.forgotten.seal(with: secret("A"))) }),
        ("- to anything else", { c, _ in c.hear(Cell.forgotten, returns: Cell.pairing("a8", Cell.offer("b9", visit: "u")).seal(with: secret("A"))) }),
        ("- to anything else, but damaged", { c, _ in var p = Cell.forgotten; p.pairingKey = "x"; return c.hear(p) }),
        ("`Refusal`: their no to our offer", { c, _ in c.home.hear(.no(offerKey: "A/1/2/a1"), at: 9, by: plain) }),
        ("`Withdraw`: the player gives it up", { c, _ in c.home.withdraw("A/1/2/a1", at: 9); return [] }),
        ("`VisitEnds`", { c, _ in c.home.end("v", at: 9); return [] }),
        ("`ClaimEgg`: the player asks for the egg", { c, egg in egg = c.home.claim("B/1/2/b1+A/1/2/a1/child/2", hasRoom: false, at: 9); return [] }),
        ("- and its place was given back", { c, egg in egg = c.home.claim("B/1/2/b1+A/1/2/a1/child/2", hasRoom: true, at: 9); return [] }),
        ("- and its place was given back, and there is no room", { c, egg in egg = c.home.claim("B/1/2/b1+A/1/2/a1/child/2", hasRoom: false, at: 9); return [] }),
        ("- but the player had given it up", { c, egg in egg = c.home.claim("B/1/2/b1+A/1/2/a1/child/2", hasRoom: true, at: 9); return [] }),
        ("`Meet`: another visit from that world begins", { c, _ in c.home.begin(Cell.meet("w"), at: 9, by: plain) }),
        ("- with another run of our app, or another copy", { c, _ in c.home.begin(Cell.meet("w", run: "before"), at: 9, by: plain) }),
    ]

    private static func table() throws -> (head: [String], rows: [[String]]) {
        let page = try String(contentsOf: repository.appending(path: "docs/SIMULATION.md"), encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
        let after = page.components(separatedBy: "**What each message does**")[1]
        let lines = after[after.range(of: "\n|")!.lowerBound...].dropFirst().components(separatedBy: "\n\n")[0].split(separator: "\n")
        let cells = lines.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "|")).components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) } }
        return (cells[0], Array(cells[2...]))
    }

    @Test func everyCellIsWhatAHomeDoes() throws {
        let (head, page) = try Self.table()
        #expect(Array(head[1...]) == Home.State.allCases.map(\.rawValue))
        #expect(page.map { $0[0] } == Self.rows.map(\.0))
        var tried = 0
        for (row, does) in zip(page, Self.rows.map(\.1)) {
            for (state, cell) in zip(Home.State.allCases, row[1...]) where cell != "-" {
                var c = Cell(state)
                // What was before, where a line sets that up
                if row[0].hasPrefix("- and their offer is here") { _ = c.home.hear(.offer(Cell.offer("b2", isKin: row[0].hasSuffix("kin"))), at: 1, by: plain) }
                if row[0] == "`VisitEnds`", state == .open { _ = c.home.hear(.offer(Cell.offer("b1")), at: 1, by: plain) }
                if row[0].hasPrefix("- and its place was given back") { c.home = givenBack() }
                if row[0].hasSuffix("copy of our own world") {
                    c.home = Home(worldKey: "A", secret: secret("A"), run: "now", lineages: [founder("p2")])
                    _ = c.home.begin(Cell.meet("v", from: "A"), at: 0, by: plain)
                }
                if row[0] == "- but the player had given it up" { c = Cell(.approved); c.home.withdraw("A/1/2/a1", at: 1); _ = c.hear(c.home.pairings[0]) }
                // Their offer that waited already counts as news in the first rows, as in the words of the page
                let before = row[0].hasSuffix("offer is here, but the two may be kin") ? Cell(state).home : c.home
                var egg: Offspring?
                let said = does(&c, &egg)
                #expect(Cell.told(before, c.home, said, egg: egg) == cell, "\(row[0]), \(state.rawValue)")
                // Nothing that was settled or approved has changed, and where nothing happens nothing at all has.
                #expect(c.home.settled.starts(with: before.settled) && c.home.pairings.starts(with: before.pairings))
                if cell == "nothing", !row[0].hasPrefix("`VisitEnds"), !row[0].hasPrefix("`Meet`") { #expect(c.home == before, "\(row[0]), \(state.rawValue)") }
                tried += 1
            }
        }
        #expect(tried == page.reduce(0) { $0 + $1[1...].count { $0 != "-" } } && tried > 60)
    }
    /// What the page gives to compare with: draws, an address, and a seal.
    @Test func theExamplesAreSo() throws {
        let page = try String(contentsOf: repository.appending(path: "docs/SIMULATION.md"), encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
        let here = page.components(separatedBy: "- **To compare with.** For the origin")[1].components(separatedBy: "\n\n")[0]
        let origin = "alder/1/2/c0+birch/1/2/77/origin/1", u = drawn(origin, "First", "Mutation_SproutMove", "Block_Back", "bud", "along", "how far")
        for x in [drawn(origin, "First", "Block_Back", "which variant"), drawn(origin, "First", "Mutation_SproutMove", "Block_Back", "bud", "all of it", "whether"), u, (u * 2 - 1) * 0.1, drawn(origin, "species")] { #expect(here.contains("\(x)")) }
        #expect(here.contains(Sha256.digest(of: [origin, "First", "Mutation_SproutExtend", "Block_Back", "bud"]).hex.prefix(32)))
        let story = try String(contentsOf: repository.appending(path: "ontology/samples/stories/lost-connection.jsonld"), encoding: .utf8).replacingOccurrences(of: "life:", with: "")
        func find(_ j: Json) -> Json? { if case .object(let fields) = j { fields["approves"] ?? fields.values.lazy.compactMap(find).first } else { j.asList?.lazy.compactMap(find).first } }
        let pairing = try Pairing(told: #require(find(Json(reading: Array(story.utf8)))), by: .standard)
        #expect(page.contains("`\(pairing.seal(with: Array(0..<32)))`"))
    }

    /// Final, and its place was given back: a phone that had forgotten had said no before their yes came.
    private func givenBack() -> Home {
        var c = Cell(.approved)
        _ = c.home.hear(.no(offerKey: "A/1/2/a1"), at: 1, by: plain)
        _ = c.hear(c.home.pairings[0])
        return c.home
    }
}
extension Cell {
    fileprivate func asOurs(_ key: String, isKin: Bool = false) -> Offer { Cell.offer(key, isKin: isKin) }
}

// ---- What the model doesn't ask, because its homes never lie ----

@Suite struct NobodyIsBelieved {
    private func sealed(_ p: Pairing) -> Said { .yes(p, seal: Cell.anySeal, returns: nil) }

    @Test func nobodyMakesAnOfferForSomebodyElse() {
        for change in [{ $0.parentKey = "p7" }, { $0.homeKey = "C/1/2" }, { $0.worldKey = "C" }, { $0.worldKey = "A" }, { $0.offerKey = "A/1/2/a1" }] as [(inout Contribution) -> Void] {
            for state in [Home.State.open, .offered] {
                var c = Cell(state), theirs = Cell.offer("b1")
                change(&theirs.brings)
                let before = c.home
                #expect(c.home.hear(.offer(theirs), at: 9, by: plain) == [] && c.home == before)
            }
        }
    }
    @Test func aYesForAnotherGuestCountsForNothing() {
        var c = Cell(.offered), theirs = Cell.offer("b1")
        theirs.brings.parentKey = "p0"
        theirs.brings.lineages = [founder("p0")]
        let before = c.home
        #expect(c.hear(Cell.pairing("a1", theirs)) == [] && c.home == before)
    }
    @Test func aGenomeNobodyCanReadComesToNothing() {
        var theirs = Cell.offer("b1")
        theirs.brings.firstSet = GeneSet(blocks: [Block(block: "Block_Habits", alleles: [Allele(address: "a", gene: "Gene_Whistling", level: 1)])])
        var c = Cell(.offered)
        #expect(c.home.hear(.offer(theirs), at: 9, by: plain) == [] && c.home.state(of: "v") == .open && c.home.became("A/1/2/a1", .ended))
    }
    @Test func twoCopiesOfOneWorldCanMeetAndNotPair() {
        var home = Home(worldKey: "A", secret: secret("A"), run: "now", lineages: [founder("p2"), founder("p1")])
        let meet = Meet(visitKey: "v", ourPet: "p2", ourSide: .first, ourHomeKey: "A/1/2", ourRun: "now", introduces: Introduction(key: "p1", lineages: [founder("p1")], looks: nothingToSee), theirWorldKey: "A", theirBranch: "2", theirHomeKey: "A/1/2", commonRules: 1, canPair: true)
        _ = home.begin(meet, at: 0, by: plain)
        #expect(home.visit("v")?.isUnderWay == true)
        #expect(home.consent(in: "v", offerPart: "a1", parent: parent("p2"), hasRoom: true, at: 1, by: plain) == [] && home.offers.isEmpty)
    }
    @Test func aSaveIsTheSameAfterwards() throws {
        for state in Home.State.allCases {
            let home = Cell(state).home
            #expect(try JSONDecoder().decode(Home.self, from: JSONEncoder().encode(home)) == home)
        }
    }
    /// A child's own children are kin of whoever it is kin of, from the moment it has come.
    @Test func whereAChildComesFromIsKnown() {
        var c = Cell(.final)
        let egg = c.home.claim("B/1/2/b1+A/1/2/a1/child/2", hasRoom: false, at: 9)!
        #expect(c.home.lineages.relation(egg.childKey, "p1", within: 2) == .related && c.home.lineages.relation(egg.childKey, "p2", within: 2) == .related)
    }
}
