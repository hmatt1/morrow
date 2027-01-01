// What a life gets from a visit (app/Friends/LIFE.md): the three histories of tools/life.py, played with the real `Home`. Python and Swift were written apart
// from each other, and have to keep the same after every input. Whoever builds this into a life can use `Golden/life.json` in the same way.
//
// `Home` knows nothing of time that passes, of places or of what anybody feels. So here the test does what a life does: it plays one event after
// another for as long as each lasted. What only a life can know is in the file all the same: what our pet receives, and since when it is without somebody.
import Foundation
import Testing
@testable import MorrowFriends

/// A world without a life: it has a clock, and plays what is next.
private struct World {
    var home: Home, now = 0, ends: Int?, occurrences: [[Json?]] = []
    let pairings: [String: Json], pet: String, homeKey: String

    init(_ told: Json) throws {
        let it = try #require(told["world"])
        pet = it["pet"]!.asText!; homeKey = it["homeKey"]!.asText!; pairings = told["pairings"].map { if case .object(let all) = $0 { all } else { [:] } } ?? [:]
        home = Home(worldKey: it["worldKey"]!.asText!, secret: [UInt8](hex: it["secret"]!.asText!)!, run: it["run"]!.asText!, lineages: [Lineage(key: pet, geneticOrigin: pet, foundedIn: it["worldKey"]!.asText!)])
        home.ours = [pet]
    }

    /// Ends what is over by then, and begins what is next, each at its own second.
    mutating func lives(until second: Int, inclusive: Bool = false) {
        while let end = ends, end < second || (inclusive && end == second) { now = end; ends = nil; plays() }
        now = second
        if inclusive { plays() }
    }
    private mutating func plays() {
        while ends == nil, let next = home.nextToPlay() {
            let lasts = [.completed, .interrupted].contains(next.event.outcome) ? next.event.lastedSeconds : 0
            // `Home` writes a bond as the event begins, so it is told when that one will be over.
            home.begun(next.event, in: next.visitKey, at: now + lasts)
            occurrences.append([.text(next.event.played), .text(next.event.outcome.rawValue), lasts > 0 ? .whole(now) : nil, .whole(now + lasts)])
            if lasts > 0 { ends = now + lasts }
        }
    }

    mutating func takes(_ p: Json, hasRoom: Bool) throws -> [Said] {
        if p["introduces"] != nil {
            let theirs = try p.field("introduces"), common = try p.whole("commonRules")
            return home.begin(
                Meet(
                    visitKey: try p.text("visitKey"), ourPet: try p.text("ourPet"), ourSide: try p.choice("ourSide"), ourHomeKey: homeKey, ourRun: try p.text("ourRun"), introduces: try Introduction(theirs),
                    theirWorldKey: try p.text("theirWorldKey"), theirBranch: try p.text("theirBranch"), theirHomeKey: try p.text("theirHomeKey"), commonRules: common, canPair: true), at: now)
        }
        if let ends = p["endsVisit"]?.asText { home.end(ends, at: now); return [] }
        if let claims = p["claimsChild"]?.asText { _ = home.claim(claims, hasRoom: hasRoom, at: now); return [] }
        if let which = p["approves"]?.asText { return home.hear(.yes(try Pairing(pairings[which]!), seal: try p.text("seal"), returns: p["returnsSeal"]?.asText), at: now) }
        if let shares = p["shares"] { return home.hear(.event(visitKey: try p.text("visitKey"), try SharedEvent(shares)), at: now) }
        if let brings = p["bringsAlong"] { return home.hear(.thing(visitKey: try p.text("visitKey"), try VisitThing(brings)), at: now) }
        return home.hear(.bond(try BondTold(p)), at: now)
    }
}

private func said(_ one: Said) -> Json {
    switch one {
    case .no(let key): .record(["refuses": .text(key)])
    case .bond(let told): told.json
    case .yes(let pairing, let seal, let returns): .record(["approves": .text(pairing.pairingKey), "seal": .text(seal), "returnsSeal": .text(returns)])
    default: .record(["says": .text("\(one)")])
    }
}

@Suite struct WhatALifeGets {
    @Test(arguments: 0..<3) func isTheSameInPythonAndHere(_ which: Int) throws {
        let told = try golden("life")["cases"]!.asList![which]
        var world = try World(told), knows: [String: Json] = [:]
        for step in told["steps"]!.asList! {
            let why = Comment(rawValue: "\(step["second"]!.asWhole!): \(step["why"]!.asText!)"), second = step["second"]!.asWhole!
            var says: [Said] = []
            if let payload = step["payload"] { world.lives(until: second); says = try world.takes(payload, hasRoom: step["hasRoom"]?.asBool ?? true) }
            if let run = step["goesOnInRun"]?.asText { world.lives(until: second); world.home.goOn(run: run, at: second) }
            world.lives(until: second, inclusive: true)
            #expect(says.map(said) == step["says"]?.asList ?? [], why)
            guard case .object(let changed)? = step["then"] else { Issue.record("nothing is said of it"); return }
            knows.merge(changed) { $1 }
            compare(world, knows, why)
        }
    }

    /// All of it that `Home` keeps, too.
    private func compare(_ world: World, _ knows: [String: Json], _ why: Comment) {
        let home = world.home
        let visits = knows["Visits"]?["visits"]?.asList ?? []
        #expect(home.visits.count == visits.count, why)
        for (ours, theirs) in zip(home.visits, visits) {
            #expect(ours.visitKey == theirs["visitKey"]?.asText && ours.ourPet == theirs["ourPet"]?.asText && ours.ourSide.rawValue == theirs["ourSide"]?.asText && ours.guest == theirs["guest"]?.asText, why)
            #expect(ours.ourHomeKey == theirs["ourHomeKey"]?.asText && ours.theirHomeKey == theirs["theirHomeKey"]?.asText && ours.theirWorldKey == theirs["theirWorldKey"]?.asText && ours.serial == theirs["serial"]?.asWhole, why)
            #expect(ours.startSecond == theirs["startSecond"]?.asWhole && ours.endedSecond == theirs["endedSecond"]?.asWhole && ours.eventsPlayed == theirs["eventsPlayed"]?.asWhole, why)
            #expect(ours.events.map(\.json) == theirs["events"]?.asList, why)
            #expect(ours.things.sorted { $0.thingNumber < $1.thingNumber }.map(\.json) == theirs["thingsBrought"]?.asList?.compactMap { $0["bringsAlong"] }, why)
        }
        // What is over by now, and the one that is under way.
        let over = world.ends == nil ? world.occurrences : Array(world.occurrences.dropLast())
        #expect(over == (knows["Occurrences"]?.asList ?? []).map { [$0["event"], $0["outcome"], $0["startSecond"], $0["second"]] }, why)
        #expect(world.ends == knows["Visits"]?["playing"]?["endSecond"]?.asWhole, why)
        #expect(home.pairings.map(\.pairingKey) == (knows["Pairings"]?.asList ?? []).compactMap(\.asText), why)
        #expect(home.settled.map { Json.record(["offerKey": .text($0.offerKey), "became": .text($0.became.rawValue), "second": .whole($0.second), "seal": .text($0.seal)]) } == knows["Settled"]?.asList ?? [], why)
        #expect(home.deliveries.map { [$0.childKey, "\($0.claimedSecond)"] } == (knows["Deliveries"]?.asList ?? []).map { [$0["childKey"]!.asText!, "\($0["claimedSecond"]!.asWhole!)"] }, why)

        guard case .object(let outsiders) = knows["Outsider"] ?? .object([:]), case .object(let relations) = knows["Relations"] ?? .object([:]), case .object(let young) = knows["Creature"] ?? .object([:]) else { Issue.record("there is nobody"); return }
        #expect(Set(home.lineages.known.keys) == Set(outsiders.keys).union([world.pet]).union(young.keys), why)
        for (key, one) in outsiders {
            let ours = home.lineages.known[key], theirs = one["Lineage"]
            #expect(ours?.origin == theirs?["geneticOrigin"]?.asText && ours?.foundedIn == theirs?["foundedIn"]?.asText && ours?.firstParentKey == theirs?["firstParentKey"]?.asText, why)
            #expect(home.bonds.passed.first { $0.key == key }?.heardSecond == one["Passing"]?.asWhole, why)
        }
        for (key, one) in relations where world.ends == nil {
            let bond = home.bonds.between.first { $0.isOf(world.pet, key) }
            #expect(bond?.turns ?? 0 == one["bondTurns"]?.asWhole ?? 0, why)
            #expect((bond?.bonds ?? []).map { [$0.began, $0.ended] } == (one["bonds"]?.asList ?? []).map { [$0["startSecond"]?.asWhole, $0["endedSecond"]?.asWhole] }, why)
        }
        for (key, one) in young {
            let child = home.pairings.lazy.flatMap(\.children).first { $0.childKey == key }, parents = home.lineages.known[key]
            #expect(child?.firstSet.json == one["Genome"]?["firstSet"] && child?.secondSet.json == one["Genome"]?["secondSet"] && child?.species == one["CreatureKind"]?["species"]?.asText, why)
            #expect(parents?.geneticOrigin == one["Lineage"]?["geneticOrigin"]?.asText && parents?.firstParentKey == one["Lineage"]?["firstParentKey"]?.asText && parents?.secondParentKey == one["Lineage"]?["secondParentKey"]?.asText, why)
        }
    }

    /// What the app hands over of an egg is enough for a life that has never heard of the two.
    @Test func whatIsHandedOverOfAnEggIsEnough() throws {
        let told = try golden("life")["cases"]!.asList![0]; var here = try World(told), elsewhere = try World(told)
        let pairing = try Pairing(here.pairings["agreed"]!), child = pairing.child(of: here.homeKey)!.childKey, egg = told["steps"]!.asList!.first { $0["payload"]?["returnsSeal"] != nil && $0["then"]?["Settled"] != nil }!["payload"]!
        #expect(here.home.approval(of: child) == nil)
        _ = try here.takes(egg, hasRoom: true)
        let all = try #require(here.home.approval(of: child))
        #expect(all.approves == pairing && all.seal == egg["seal"]?.asText && all.returnsSeal == egg["returnsSeal"]?.asText)
        #expect(elsewhere.home.hear(.yes(all.approves, seal: all.seal, returns: all.returnsSeal), at: 5).isEmpty && elsewhere.home.eggsToCome.map(\.childKey) == [child])
        #expect(here.home.approval(of: pairing.children.first { $0.childKey != child }!.childKey) == nil, "the other one isn't ours")
    }

    /// Both phones work that out by themselves.
    @Test func whoDidBetterIsWorkedOutAlike() throws {
        var found = 0
        for told in try golden("life")["cases"]!.asList! { for step in told["steps"]!.asList! {
            guard let shares = step["payload"]?["shares"], let key = step["payload"]?["visitKey"]?.asText, let better = shares["didBetter"]?.asText else { continue }
            let event = try SharedEvent(shares), did = Dictionary(uniqueKeysWithValues: event.howTheyDid.map { ($0.whichSide, $0.didWell ?? 0) }); found += 1
            #expect(SharedEvent.better(visit: key, event: event.eventNumber, first: did[.first]!, second: did[.second]!, luck: try #require(Book.standard.newest.contests[event.played])).rawValue == better)
        } }
        #expect(found > 0)
    }
}
