// What both phones have to write and draw alike: SHA-256 and HMAC by the published vectors, canonical JSON by those of RFC 8785, and children by
// families bred in Python.
import Foundation
import Testing
@testable import MorrowFriends

@Suite struct Letters {
    /// FIPS 180-4: the empty message, one block, two blocks, and a million letters.
    @Test func sha256() {
        #expect(Sha256.digest([]).hex == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(Sha256.digest(Array("abc".utf8)).hex == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        #expect(Sha256.digest(Array("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)).hex == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
        #expect(Sha256.digest([UInt8](repeating: 0x61, count: 1_000_000)).hex == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
    }
    /// RFC 4231, all but the one that is cut off.
    private static let vectors: [(key: [UInt8], message: [UInt8], print: String)] = [
        ([UInt8](repeating: 0x0b, count: 20), Array("Hi There".utf8), "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"),
        (Array("Jefe".utf8), Array("what do ya want for nothing?".utf8), "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"),
        ([UInt8](repeating: 0xaa, count: 20), [UInt8](repeating: 0xdd, count: 50), "773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe"),
        (Array(1...25), [UInt8](repeating: 0xcd, count: 50), "82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b"),
        ([UInt8](repeating: 0xaa, count: 131), Array("Test Using Larger Than Block-Size Key - Hash Key First".utf8), "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"),
        ([UInt8](repeating: 0xaa, count: 131), Array("This is a test using a larger than block-size key and a larger than block-size data. The key needs to be hashed before being used by the HMAC algorithm.".utf8), "9b09ffa71b942fcb27635fbcd5b0e944bfdc63644f0713938a7f51535c3a35e2"),
    ]
    @Test func hmac() { for one in Self.vectors { #expect(Sha256.hmac(key: one.key, one.message).hex == one.print) } }

    /// RFC 8785, appendix B.
    @Test(arguments: [
        (0x0000000000000000, "0"), (0x8000000000000000, "0"), (0x0000000000000001, "5e-324"), (0x8000000000000001, "-5e-324"), (0x7fefffffffffffff, "1.7976931348623157e+308"),
        (0xffefffffffffffff, "-1.7976931348623157e+308"), (0x4340000000000000, "9007199254740992"), (0xc340000000000000, "-9007199254740992"), (0x4430000000000000, "295147905179352830000"),
        (0x44b52d02c7e14af5, "9.999999999999997e+22"), (0x44b52d02c7e14af6, "1e+23"), (0x44b52d02c7e14af7, "1.0000000000000001e+23"), (0x444b1ae4d6e2ef4e, "999999999999999700000"),
        (0x444b1ae4d6e2ef4f, "999999999999999900000"), (0x444b1ae4d6e2ef50, "1e+21"), (0x3eb0c6f7a0b5ed8c, "9.999999999999997e-7"), (0x3eb0c6f7a0b5ed8d, "0.000001"),
        (0x41b3de4355555553, "333333333.3333332"), (0x41b3de4355555554, "333333333.33333325"), (0x41b3de4355555555, "333333333.3333333"), (0x41b3de4355555556, "333333333.3333334"),
        (0x41b3de4355555557, "333333333.33333343"), (0xbecbf647612f3696, "-0.0000033333333333333333"), (0x43143ff3c1cb0959, "1424953923781206.2"),
    ] as [(UInt64, String)]) func numbers(_ bits: UInt64, _ written: String) { #expect(Json.written(Double(bitPattern: bits)) == written) }

    /// RFC 8785, 3.2.2 to 3.2.4.
    @Test func canonical() throws {
        let sample = #"{"numbers": [333333333.33333329, 1E30, 4.50, 2e-3, 0.000000000000000000000000001], "string": "\u20ac$\u000F\u000aA'\u0042\u0022\u005c\\\"\/", "literals": [null, true, false]}"#
        let bytes = "7b226c69746572616c73223a5b6e756c6c2c747275652c66616c73655d2c226e756d62657273223a5b3333333333333333332e333333333333332c31652b33302c342e352c302e3030322c31652d32375d2c22737472696e67223a22e282ac245c75303030665c6e412742 5c225c5c5c5c5c222f227d".replacingOccurrences(of: " ", with: "")
        #expect(try Json(reading: Array(sample.utf8)).canonical.hex == bytes)
        let names = #"{"\u20ac": "Euro Sign", "\r": "Carriage Return", "\ufb33": "Hebrew Letter Dalet With Dagesh", "1": "One", "\ud83d\ude00": "Emoji: Grinning Face", "\u0080": "Control", "\u00f6": "Latin Small Letter O With Diaeresis"}"#
        let written = String(decoding: try Json(reading: Array(names.utf8)).canonical, as: UTF8.self)
        let order = ["Carriage Return", "One", "Control", "Latin Small", "Euro Sign", "Emoji", "Hebrew"].map { written.range(of: $0)!.lowerBound }
        #expect(order == order.sorted())
    }

    @Test(arguments: [
        "", "{", "[1,]", "{\"a\":1,}", "{\"a\":1,\"a\":2}", "01", "1.", "+1", "1e999", "nul", "\"\\ud800\"", "\"\\u12g4\"", "\"\\u+123\"", "\"\n\"", "[1] 2", "\"\\x\"", "NaN", "\"abc",
        String(repeating: "[", count: 100_000), String(repeating: "{\"a\":", count: 50),
    ]) func whatIsNoJsonIsRefused(_ text: String) { #expect(throws: Malformed.self) { try Json(reading: Array(text.utf8)) } }
    @Test func whatIsNoTextIsRefused() { #expect(throws: Malformed.self) { try Json(reading: [0x22, 0xff, 0xfe, 0x22]) } }
}

@Suite struct Breeding {
    private static func sets(_ j: Json) throws -> (GeneSet, GeneSet) { (try GeneSet(j.field("firstSet")), try GeneSet(j.field("secondSet"))) }

    /// From the founders alone, generation after generation: two offers, what comes of them, and its seal. So a hundred generations come to
    /// the last letter, and each child is the parent of the next.
    @Test(arguments: 0..<2) func familiesComeToTheSameAsInPython(_ which: Int) throws {
        let file = try golden("breeding"), family = file["families"]!.asList![which], secret = [UInt8](hex: file["secret"]!.asText!)!
        var pets: [String: (key: String, GeneSet, GeneSet)] = [:], known = Lineages()
        for (i, one) in family["founders"]!.asList!.enumerated() {
            let (first, second) = try Self.sets(one), key = one["key"]!.asText!
            pets["w\(i)"] = (key, first, second)
            known.learn([Lineage(key: key, foundedIn: "w\(i)")])
        }
        var young = pets, generation = 1, children = 0
        for pair in family["pairs"]!.asList! {
            if !isOptimized, pair["generation"]!.asWhole! > 12 { break }  // a hundred would take minutes
            if pair["generation"]!.asWhole! != generation { generation = pair["generation"]!.asWhole!; pets = young }
            let offers = pair["sides"]!.asList!.map { side -> Offer in
                let world = side.asList![0].asText!, pet = pets[world]!
                let brings = Contribution(offerKey: side.asList![1].asText!, parentKey: pet.key, homeKey: "\(world)/1/2", worldKey: world, species: "Species_Morrow", lineages: known.told(of: pet.key, within: 2), firstSet: pet.1, secondSet: pet.2)
                return Offer(brings, inVisit: pair["visit"]!.asText!, pairedBy: "Pairing_Friends", rulesVersion: 1, secondsIn: 0)
            }
            let pairing = try #require(Pairing(offers[1], offers[0]))
            guard pairing.seal(with: secret) == pair["seal"]!.asText! else { Issue.record("generation \(generation), \(pairing.pairingKey.prefix(60)) is another child"); return }
            for (child, side) in zip(pairing.children, [pairing.firstSide, pairing.secondSide]) {
                young[side.worldKey] = (child.childKey, child.firstSet, child.secondSet)
                known.learn([Lineage(key: child.childKey, parents: (pairing.firstSide.parentKey, pairing.secondSide.parentKey), geneticOrigin: child.geneticOrigin)])
                children += 1
            }
        }
        #expect(children > 60 && generation >= 12)
    }

    /// Two whole ones, letter for letter, and each can be told and read.
    @Test func aWholePairingIsReadAsItWasWritten() throws {
        let whole = try golden("breeding")["whole"]!.asList!
        #expect(whole.count == 2)
        for one in whole {
            let pairing = try Pairing(told: one, by: .standard)
            #expect(pairing.json == one && pairing.holdsTogether())
            let said = Said.yes(pairing, seal: String(repeating: "a", count: 64), returns: nil), bytes = said.json.canonical
            #expect(bytes.count < Limits.friend / 2, "after a hundred generations it is \(bytes.count / 1024) KB")
            #expect(try Said(told: Json(reading: bytes), by: .standard) == said)
            #expect(try JSONDecoder().decode(Pairing.self, from: JSONEncoder().encode(pairing)) == pairing)
        }
    }

    /// Whoever's phone works it out, in whatever order the offers and what is in them came.
    @Test func noOrderDecidesAnything() throws {
        let pairing = try Pairing(told: golden("breeding")["whole"]!.asList![1], by: .standard)
        var offers = pairing.offers
        #expect(Pairing(offers[0], offers[1]) == pairing && Pairing(offers[1], offers[0]) == pairing)
        let blocks = offers[0].brings.firstSet.blocks.reversed().map { Block(block: $0.block, alleles: $0.alleles.reversed(), sprouts: $0.sprouts.reversed().map { s in
            Sprout(address: s.address, onRegion: s.onRegion, onSprout: s.onSprout, along: s.along, around: s.around, leaning: s.leaning, turned: s.turned, rolled: s.rolled ?? 0, mirrored: s.mirrored, levels: s.levels.reversed(), copiedFrom: s.copiedFrom, copiedFromBlock: s.copiedFromBlock)
        }) }
        offers[0].brings.firstSet = GeneSet(blocks: Array(blocks))
        #expect(Pairing(offers[0], offers[1]) == pairing)
    }

    /// The player waits for it, and a phone isn't as fast as whatever this runs on.
    @Test(.enabled(if: isOptimized)) func anEggIsWorkedOutInAMoment() throws {
        let pairing = try Pairing(told: golden("breeding")["whole"]!.asList![1], by: .standard), began = ContinuousClock.now
        for _ in 0..<10 { #expect(pairing.holdsTogether()) }
        let each = (ContinuousClock.now - began) / 10
        print("after a hundred generations a pairing takes \(each)")
        #expect(each < .milliseconds(300))
    }

    // ---- Two versions of the game ----

    /// What came after the rules both know is written as unknown, also by the phone that knows it. Both leave its block alone, and it is passed
    /// on letter for letter.
    @Test func whatOnlyOneOfThemKnowsIsLeftAloneByBoth() throws {
        let old = Book.standard.newest
        var new = old
        new.version = 2
        new.genes["Gene_Whistling"] = Rules.Gene(expression: "Blended", unmatched: "Alone", combining: "Added", since: 2)
        new.blocks["Block_Songs"] = Rules.BlockKind(since: 2, expression: nil)
        for i in new.mutations.indices { new.mutations[i].chance = 1 }
        let newer = Book.standard.with([old, new]), older = Book.standard.with([old])
        let whistles = Allele(address: "w", gene: "Gene_Whistling", level: 0.7), sleeps = Allele(address: "nocturnal", gene: "Gene_Nocturnal", level: 0.5)
        let set = GeneSet(blocks: [Block(block: "Block_Habits", alleles: [sleeps, whistles]), Block(block: "Block_Songs", alleles: [whistles])])
        #expect(new.problem(with: set, most: 32) == nil && old.problem(with: set, most: 32) != nil)
        let told = try #require(old.written(set, by: new))
        #expect(old.problem(with: told, most: 32) == nil && told.blocks.count == 1 && told.unknowns.map(\.unknownName) == ["Block_Songs"])
        #expect(told.blocks[0].alleles == [sleeps] && told.blocks[0].unknowns == [Unknown(unknownName: "Gene_Whistling", rulesVersion: 2, content: String(decoding: whistles.json.canonical, as: UTF8.self))])
        func offer(_ world: String, _ set: GeneSet) -> Offer {
            Offer(Contribution(offerKey: "\(world)/1/2/x", parentKey: "\(world)/1/5", homeKey: "\(world)/1/2", worldKey: world, species: "Species_Morrow", lineages: [Lineage(key: "\(world)/1/5", foundedIn: world)], firstSet: set, secondSet: set), inVisit: "v", pairedBy: "Pairing_Friends", rulesVersion: 1, secondsIn: 0)
        }
        let a = offer("a", told), b = offer("b", genes("x")), pairing = try #require(Pairing(a, b, by: newer))
        #expect(pairing == Pairing(a, b, by: older) && pairing.children.allSatisfy { $0.firstSet == told })
        // A body that would have to grow from something one of them lacks can't be read safely, and isn't offered.
        let bud = Sprout(address: "bud", onRegion: "Region_Back", along: 0.5, around: 0, leaning: 0, turned: 0, levels: [InheritedLevel(quality: "Channel_Singing", level: 1)])
        new.qualities["Channel_Singing"] = Rules.Quality(goesRound: false, isDirection: false, isClearness: false, since: 2)
        #expect(old.written(GeneSet(blocks: [Block(block: "Block_Back", sprouts: [bud])]), by: new) == nil)
    }

    @Test func whatNobodyCanReadIsFound() throws {
        let rules = Book.standard.newest, good = try Pairing(told: golden("breeding")["whole"]!.asList![1], by: .standard).firstSide.firstSet
        #expect(rules.problem(with: good, most: 32) == nil)
        func spoiled(_ change: (inout GeneSet) -> Void) -> String? { var set = good; change(&set); return rules.problem(with: set, most: 32) }
        let back = good.blocks.firstIndex { $0.block == "Block_Back" }!, core = good.blocks.firstIndex { $0.block == "Block_Core" }!
        #expect(spoiled { $0.blocks.append($0.blocks[0]) } == "it has a block twice")
        #expect(spoiled { $0.blocks[back].sprouts.append($0.blocks[back].sprouts[0]) }?.contains("one address holds two things") == true)
        #expect(spoiled { $0.blocks[back].sprouts[0].onRegion = nil; $0.blocks[back].sprouts[0].onSprout = "nobody" }?.contains("on nothing") == true)
        #expect(spoiled { $0.blocks[back].sprouts[0].onRegion = nil; $0.blocks[back].sprouts[0].onSprout = $0.blocks[back].sprouts[0].address }?.contains("on nothing") == true)
        let onBody = try #require(good.blocks[back].sprouts.firstIndex { $0.onRegion != nil })
        #expect(spoiled { $0.blocks[back].sprouts[onBody].onRegion = nil } == "it has two bodies")
        #expect(spoiled { $0.blocks[core].sprouts[0].mirrored = true }?.contains("sits nowhere") == true)
        #expect(spoiled { $0.blocks[back].unknowns = [Unknown(unknownName: "Gene_X", rulesVersion: 9, content: "{}")] }?.contains("nobody here knows") == true)
        #expect(spoiled { set in let one = set.blocks[back].sprouts[0]; set.blocks[back].sprouts += (0..<40).map { var s = one; s.address = "s\($0)"; return s } }?.contains("more than any block") == true)
    }
}

@Suite struct Forms {
    private func told(_ form: String, _ text: String) throws { try Book.standard.check(Json(reading: Array(text.utf8)), form) }

    /// Each says more or less than it may. Where it is said how much that is, it comes from the ontology.
    @Test(arguments: [
        ("SeenLevel", #"{"quantity":"State_Tiredness","level":1.1}"#), ("SeenLevel", #"{"quantity":"State_Tiredness"}"#), ("SeenLevel", #"{"quantity":"State_Tiredness","level":"1"}"#),
        ("SeenLevel", #"{"quantity":"<b>","level":1}"#), ("SeenLevel", #"{"quantity":"State_Tiredness","level":1,"more":1}"#), ("SeenLevel", "[]"),
        ("SharedEvent", #"{"eventNumber":1.5,"played":"Action_Romp","doneBy":"First","outcome":"Completed","secondsIn":0,"lastedSeconds":1}"#),
        ("SharedEvent", #"{"eventNumber":1,"played":"Action_Romp","doneBy":"Third","outcome":"Completed","secondsIn":0,"lastedSeconds":1}"#),
        ("SharedEvent", #"{"eventNumber":1,"played":"Action_Romp","doneBy":"First","outcome":"Completed","secondsIn":-1,"lastedSeconds":1}"#),
        ("BondTold", #"{"visitKey":"v","bondOf":"b é","bondWith":"a","bondTurns":1}"#), ("BondTold", #"{"visitKey":"","bondOf":"b","bondWith":"a","bondTurns":1}"#),
    ]) func whatHasAnotherFormIsRefused(_ form: String, _ text: String) { #expect(throws: Malformed.self) { try told(form, text) } }

    @Test func whatTheStoriesTellHasTheForm() throws {
        for story in ["friend", "shared-ball", "promise", "race-with-a-friend", "lost-connection", "restored-phone"] {
            var text = try String(contentsOf: repository.appending(path: "ontology/samples/stories/\(story).jsonld"), encoding: .utf8)
            text = text.replacingOccurrences(of: "life:", with: "")
            var seen = 0
            func look(_ j: Json) throws {
                if let list = j.asList { for one in list { try look(one) } }
                guard case .object(let fields) = j else { return }
                if let event = fields["shares"] { _ = try SharedEvent(told: event, by: .standard); seen += 1 }
                if let thing = fields["bringsAlong"] { _ = try VisitThing(told: thing, by: .standard); seen += 1 }
                if let guest = fields["introduces"] { _ = try Introduction(told: guest, by: .standard); seen += 1 }
                if fields["bondOf"] != nil { _ = try BondTold(told: j, by: .standard); seen += 1 }
                if let pairing = fields["approves"] { #expect(try Pairing(told: pairing, by: .standard).json == pairing); seen += 1 }
                for one in fields.values { try look(one) }
            }
            try look(Json(reading: Array(text.utf8)))
            #expect(seen > 1, "\(story)")
        }
    }
    @Test func aNameIsOnlyAName() throws {
        func name(_ shown: String) -> String? { Introduction(key: "a", lineages: [founder("a")], looks: .object(["nameShown": .text(shown)])).name }
        #expect(name("Bramble") == "Bramble" && name("  ") == nil && name("") == nil && name("Zoë 🐌") == "Zoë 🐌")
        #expect(name("a\nb\u{202e}c\u{0}") == "abc" && name(String(repeating: "x", count: 5000))?.count == 64)
    }
}
