// Two phones in one room: they find each other, see that it is them, stay together through what happens to phones, and part. And whole visits on
// top of that, from the first sign to the egg in each home.
import Foundation
import Testing
@testable import MorrowFriends

@Suite struct TwoPhones {
    @Test func theyFindEachOtherAndSeeTheSameSigns() {
        let a = Phone("alder"), b = Phone("birch"), air = Air(a, b)
        air.all { $0.look($1) }
        air.pass(4)
        #expect(a.found.count == 1 && b.found.count == 1 && a.found[0].signs == b.found[0].signs)
        #expect(!air.heard.contains { String(decoding: $0, as: UTF8.self).contains("alder") }, "nothing was told of anybody yet")
        air.tell(a) { $0.touch(a.found[0].id, at: air.now) }
        air.pass(1)
        #expect(b.found[0].hasTouched && !b.found[0].isTouched && !a.news.contains(.met) && !b.news.contains(.met), "one hand isn't enough")
        air.tell(b) { $0.touch(b.found[0].id, at: air.now) }
        air.pass(2)
        #expect(a.news.contains(.met) && b.news.contains(.met) && a.visit != nil && a.visit == b.visit)
        #expect(a.home.visit(a.visit!)!.guest == b.pet && a.home.visit(a.visit!)!.ourSide == b.home.visit(b.visit!)!.ourSide.other)
        #expect(!air.heard.contains { String(decoding: $0, as: UTF8.self).contains("alder") }, "and nobody who listens can read it")
        #expect(air.names.isEmpty, "and nobody else can find them any more")
    }

    @Test func inAFullRoomEachPairHasItsOwnSigns() {
        let phones = (0..<4).map { Phone("w\($0)") }, air = Air(phones[0], phones[1], phones[2], phones[3])
        air.all { $0.look($1) }
        air.pass(8)
        #expect(phones.allSatisfy { $0.found.count == 3 })
        air.touchTheSame(phones[0], phones[2])
        air.pass(6)
        #expect(phones[0].visit != nil && phones[0].visit == phones[2].visit && phones[1].visit == nil && phones[3].visit == nil)
        #expect(phones[1].found.count == 1, "the two that are left still see each other")
        air.touchTheSame(phones[1], phones[3])
        air.pass(2)
        #expect(phones[1].visit != nil && phones[1].visit == phones[3].visit && phones[1].visit != phones[0].visit)
    }

    @Test func whoTouchesTheWrongSignsCanTouchOthers() {
        let a = Phone("alder"), b = Phone("birch"), c = Phone("cedar"), air = Air(a, b, c)
        air.all { $0.look($1) }
        air.pass(6)
        let wrong = a.found.first { f in c.found.contains { $0.signs == f.signs } }!
        air.tell(a) { $0.touch(wrong.id, at: air.now) }
        air.pass(1)
        air.touchTheSame(a, b)
        air.pass(2)
        #expect(a.visit != nil && a.visit == b.visit && c.visit == nil)
    }

    /// A phone in between shows each of the two a key of its own. It can't make the signs come out the same.
    @Test func somebodyInBetweenIsSeen() throws {
        var same = 0
        for _ in 0..<300 {
            func greet(_ x: inout Meeting, _ line: Int, _ locks: inout PretendLocks, _ name: String) throws -> Signs? {
                func frames(_ some: [Meeting.Do]) -> [Json] { some.compactMap { if case .send(_, let b) = $0 { try? Json(reading: Array(b.dropFirst(4))) } else { nil } } }
                let theirs = frames(x.connected(line, isCalledByUs: false, at: 0))[0]
                let out = x.received(Meeting.frame(Hello(name: name, print: Hello.print(of: locks.publicKey)).json.canonical), on: line, at: 0)
                let key = [UInt8](hex: frames(out)[0]["key"]!.asText!)!, other = theirs["name"]!.asText!
                _ = x.received(Meeting.frame(Json.record(["key": .text(locks.publicKey.hex)]).canonical), on: line, at: 0)
                let said = Sha256.digest(Array("beasts 2".utf8) + Array((name < other ? name + other : other + name).utf8) + (locks.publicKey.lexicographicallyPrecedes(key) ? locks.publicKey + key : key + locks.publicKey))
                let opens = try locks.meet(key, said: said)
                for case .tell(.signs(let found)) in x.received(Meeting.frame(Json.record(["opens": .text(opens.hex)]).canonical), on: line, at: 0) { return found.first?.signs }
                return nil
            }
            var a = Meeting(name: newName()) { PretendLocks() }, b = Meeting(name: newName()) { PretendLocks() }, toA = PretendLocks(), toB = PretendLocks()
            _ = a.look(at: 0)
            _ = b.look(at: 0)
            let one = try #require(try greet(&a, 1, &toA, b.name)), other = try #require(try greet(&b, 1, &toB, a.name))
            same += one == other ? 1 : 0
        }
        #expect(same <= 2, "one in 3,360")
    }

    /// A child compares them with another phone: two suns in one row would only confuse. Every phone has to come to the same out of the same.
    @Test func noSignStandsTwiceInARow() {
        var seen: [Signs: Int] = [:]
        for i in 0..<20_000 { seen[Signs(of: [UInt8(i >> 8), UInt8(i & 255)]), default: 0] += 1 }
        #expect(seen.keys.allSatisfy { Set($0.three).count == 3 })
        #expect(seen.count > 3_300 && seen.values.max()! < 24, "all 3,360 rows there are, and none much more often")
        #expect(Signs(of: [7]).three == ["mushroom", "moon", "sun"] && Signs(of: [14]).three == ["drop", "leaf", "cloud"])
    }

    /// Whoever is in between could hear which signs would show, go away, and try again until they fit. Nobody gets to try that often.
    @Test func nobodyGetsToTryItsLuck() {
        var a = Meeting(name: newName()) { PretendLocks() }, tries = 0
        _ = a.look(at: 0)
        while !a.isOver, tries < 100 {
            tries += 1
            let now = Double(tries), locks = PretendLocks()
            _ = a.connected(tries, isCalledByUs: false, at: now)
            _ = a.received(Meeting.frame(Hello(name: newName(), print: Hello.print(of: locks.publicKey)).json.canonical), on: tries, at: now)
            _ = a.closed(tries, at: now)
        }
        #expect(a.isOver && tries == Limits.brokenOff)
    }

    @Test func aKeyThatWasntSpokenOfEndsIt() {
        var a = Meeting(name: newName()) { PretendLocks() }
        let (one, other) = (PretendLocks(), PretendLocks())
        _ = a.look(at: 0)
        _ = a.connected(1, isCalledByUs: false, at: 0)
        _ = a.received(Meeting.frame(Hello(name: newName(), print: Hello.print(of: one.publicKey)).json.canonical), on: 1, at: 0)
        #expect(a.received(Meeting.frame(Json.record(["key": .text(other.publicKey.hex)]).canonical), on: 1, at: 0) == [.close(1)])
    }

    @Test func whoHasAnotherVersionHearsWhichOneIsOlder() {
        for (oldest, newest, end) in [(Hello.oldest - 1, Hello.oldest - 1, Meeting.End.friendsIsOlder), (Hello.newest + 1, Hello.newest + 2, .oursIsOlder)] {
            var a = Meeting(name: newName()) { PretendLocks() }
            _ = a.look(at: 0)
            _ = a.connected(1, isCalledByUs: false, at: 0)
            let hello = Json.object(["beasts": .number(Double(oldest)), "to": .number(Double(newest)), "name": .text(newName()), "print": .text(String(repeating: "a", count: 64))])
            let out = a.received(Meeting.frame(hello.canonical), on: 1, at: 0)
            #expect(out.contains(.tell(.over(end))))
        }
    }

    /// Nothing that anybody sends breaks it, whatever that is and whenever it comes.
    @Test func rubbishDoesNothing() {
        var chance = PythonRandom(5)
        for round in 0..<3000 {
            var a = Meeting(name: newName()) { PretendLocks() }
            _ = a.look(at: 0)
            _ = a.connected(1, isCalledByUs: round % 2 == 0, at: 0)
            for step in 0..<4 {
                let bytes = (0..<chance.below(60)).map { _ in UInt8(chance.below(256)) }
                let said = [bytes, Meeting.frame(bytes), Meeting.frame(Array("{\"name\":\"\",\"print\":1}".utf8)), Meeting.frame(Hello(name: newName(), print: [UInt8](repeating: 7, count: 32)).json.canonical), [255, 255, 255, 255], [0, 0, 0, 0]]
                _ = a.received(chance.choice(said), on: 1, at: Double(step))
            }
            #expect(!a.isTogether)
        }
    }
    /// One changed byte on its way, and the connection is no more. What was said is said again on the next.
    @Test func whatIsChangedOnItsWayOpensNothing() {
        let a = Phone("alder"), b = Phone("birch"), air = Air(a, b)
        air.meet(a, b)
        #expect(a.visit != nil)
        var isChanged = false
        air.change = { bytes in if isChanged || bytes.count < 60 { return bytes }; isChanged = true; var other = bytes; other[20] ^= 1; return other }
        air.run(a.consent(air.now), of: a)
        air.pass(10)
        #expect(isChanged && b.home.theirOffer(in: a.visit ?? "") == nil && b.news.contains(.over(.disturbed)))
    }

    // ---- What happens to phones ----

    private func said(_ phone: Phone) -> [Int] { phone.news.compactMap { if case .told(.begins(let b)) = $0 { b.eventNumber } else { nil } } }

    /// Connections break, apps are put away for a while, and each thing that is said gets there once and in its order.
    @Test(arguments: 0..<40) func everythingGetsThereOnceAndInOrder(_ seed: Int) {
        var chance = PythonRandom(seed)
        let a = Phone("alder"), b = Phone("birch"), air = Air(a, b)
        air.meet(a, b)
        for phone in [a, b] { phone.doings = nil }  // these are only numbers, and no doings
        var sent = [0, 0]
        for _ in 0..<80 {
            let i = chance.below(2), phone = [a, b][i]
            switch chance.below(10) {
            case 0..<6:
                sent[i] += 1
                air.tell(phone) { $0.say(.begins(Begun(wish: Wish("Action_Romp", doneBy: .first), eventNumber: sent[i], secondsIn: 0)), at: air.now) }
            case 6: for w in air.wires.indices { air.cut(w) }
            case 7: air.tell(phone) { $0.rest(at: air.now) }; air.pass(Double(chance.below(20))); air.tell(phone) { $0.wake(at: air.now) }
            case 8: air.isClear = false; air.pass(Double(chance.below(30))); air.isClear = true
            default: air.pass(Double(chance.below(8)))
            }
            air.pass(0.1)
        }
        air.pass(40)
        #expect(a.meeting?.isTogether == true && b.meeting?.isTogether == true, "\(a.news.suffix(3)) \(b.news.suffix(3))")
        #expect(said(a) == Array(1...max(1, sent[1])).filter { $0 <= sent[1] } && said(b) == Array(1...max(1, sent[0])).filter { $0 <= sent[0] })
    }

    /// Put away for a moment, and the same visit goes on. For too long, and it is over on both.
    @Test func aMomentIsForgivenAndALongTimeIsnt() {
        let a = Phone("alder"), b = Phone("birch"), air = Air(a, b)
        air.meet(a, b)
        let visit = a.visit
        air.tell(a) { $0.rest(at: air.now) }
        air.pass(60)
        #expect(b.news.contains(.away) && b.isLiving)
        air.tell(a) { $0.wake(at: air.now) }
        air.pass(5)
        #expect(a.news.contains(.back) && b.news.contains(.back) && a.visit == visit && a.home.visit(visit!)!.isUnderWay)
        air.tell(a) { $0.rest(at: air.now) }
        air.pass(130)
        #expect(b.news.last == .over(.lost) && !b.home.visit(visit!)!.isUnderWay)
        air.tell(a) { $0.wake(at: air.now) }
        #expect(a.news.last == .over(.lost) && !a.home.visit(visit!)!.isUnderWay)
    }
    /// The friend's app was ended. The one that starts again isn't in that visit, and nobody can take its place.
    @Test func whoStartsAgainMeetsAnew() {
        let a = Phone("alder"), b = Phone("birch"), air = Air(a, b)
        air.meet(a, b)
        let visit = a.visit!
        a.dies()
        for i in air.wires.indices { air.cut(i) }
        air.pass(3)
        air.run(a.look(air.now), of: a)
        air.pass(20)
        #expect(b.home.visit(visit)!.isUnderWay && a.visit == nil && b.news.last == .away)
        air.pass(120)
        #expect(b.news.contains(.over(.lost)))
        air.meet(a, b)
        #expect(a.visit != nil && a.visit == b.visit && a.visit != visit)
    }
    @Test func partingIsSaidAndNobodyWaits() {
        let a = Phone("alder"), b = Phone("birch"), air = Air(a, b)
        air.meet(a, b)
        air.tell(a) { $0.part(at: air.now) }
        air.pass(1)
        #expect(a.news.last == .over(.parted) && b.news.last == .over(.parted) && !b.home.visits[0].isUnderWay)
    }
    @Test func whoFindsNobodyStopsLooking() {
        let a = Phone("alder"), air = Air(a)
        air.run(a.look(0), of: a)
        air.pass(310)
        #expect(a.news.last == .over(.nobody) && air.names.isEmpty)
    }
    /// A changed app that never stops talking.
    @Test func whoSaysTooMuchAtOnceIsLeft() {
        let a = Phone("alder"), b = Phone("birch"), air = Air(a, b)
        air.meet(a, b)
        for _ in 0..<1000 { air.tell(a) { $0.say(.answer(true), at: air.now) } }
        air.pass(2)
        #expect(b.news.last == .over(.disturbed))
    }
}

// ---- What the two do ----

@Suite struct WhatTheTwoDo {
    private func pair() -> (Doings, Doings) {
        func meet(_ side: Side) -> Meet { Meet(visitKey: "v", ourPet: "x", ourSide: side, ourHomeKey: "h", ourRun: "r", introduces: Introduction(key: "g", lineages: [], looks: nothingToSee), theirWorldKey: "w", theirBranch: "1", theirHomeKey: "k", commonRules: 1, canPair: true) }
        return (Doings(meet(.first)), Doings(meet(.second)))
    }

    /// Both pets want things at any moment, and say yes or no. Messages take their time. Both come to the same events, one after another, and
    /// at worst one of them hasn't heard of the last.
    @Test func whateverTheyWantBothComeToTheSame() {
        var completed = 0, declined = 0, contests = 0
        for seed in 0..<2000 {
            var chance = PythonRandom(seed), both = pair(), box: [[Message]] = [[], []], events: [[SharedEvent]] = [[], []], things: [[VisitThing]] = [[], []]
            func take(_ i: Int, _ step: Doings.Step) {
                #expect(!step.news.contains(.cheats), "\(seed)")
                for case .event(_, let event) in step.save { events[i].append(event) }
                for case .thing(_, let thing) in step.save { things[i].append(thing) }
                box[1 - i] += step.say + step.sayOnceSaved
            }
            func with(_ i: Int, _ what: (inout Doings) -> Doings.Step) { take(i, i == 0 ? what(&both.0) : what(&both.1)) }
            func act(_ i: Int) {
                switch (i == 0 ? both.0 : both.1).now {
                case .nothing where chance.random() < 0.7: with(i) { $0.wish(chance.choice(["Action_Romp", "Action_Race", "Action_PromiseEachOther"]), withThing: things[i].isEmpty ? nil : 1) }
                case .nothing: with(i) { $0.bring("ThingKind_Ball") }
                case .isAsked: with(i) { $0.answer(chance.random() < 0.7, secondsIn: 10) }
                case .doing(_, nil, _): with(i) { $0.over(Over(chance.random() < 0.8 ? .completed : .interrupted, lastedSeconds: chance.below(900), howWell: chance.random() < 0.3 ? 0.5 : nil, didWell: chance.random(), bondTurns: 0), secondsIn: 20) }
                default: break
                }
            }
            func deliver(_ i: Int) { if !box[i].isEmpty { let message = box[i].removeFirst(); with(i) { $0.hear(message, secondsIn: 5) } } }
            for _ in 0..<200 { if chance.random() < 0.5 { act(chance.below(2)) } else { deliver(chance.below(2)) } }
            let short = min(events[0].count, events[1].count)
            #expect(events[0].count - events[1].count <= 1 + box[1].count && events[0].count >= events[1].count && Array(events[0][..<short]) == Array(events[1][..<short]), "\(seed)")
            while !box[0].isEmpty || !box[1].isEmpty { deliver(0); deliver(1) }
            #expect(events[0] == events[1] && things[0] == things[1] && events[0].map(\.eventNumber) == Array(1...max(1, events[0].count)).prefix(events[0].count).map { $0 }, "\(seed)")
            completed += events[0].count { $0.outcome == .completed }; declined += events[0].count { $0.outcome == .declined }; contests += events[0].count { $0.didBetter != nil }
        }
        #expect(completed > 5000 && declined > 2000 && contests > 1000)
    }

    /// The story of the race: how well each did is told, and both work out who did better.
    @Test func bothWorkOutTheSameWinner() {
        var firsts = 0, better = 0
        for event in 1...4000 {
            let (x, y) = (drawn("x", "\(event)"), drawn("y", "\(event)"))
            let won = SharedEvent.better(visit: "alder-b4+birch-2d", event: event, first: x, second: y, luck: 0.3)
            better += (won == .first) == (x > y) ? 1 : 0
            firsts += SharedEvent.better(visit: "v", event: event, first: 0.5, second: 0.5, luck: 0.3) == .first ? 1 : 0
        }
        #expect(3000..<4000 ~= better && 1850..<2150 ~= firsts)
        #expect(SharedEvent.better(visit: "v", event: 1, first: 0.5, second: 0.5, luck: 0) == .first)
    }

    /// A First that writes down something else than both said is caught, whatever it is.
    @Test func theSecondBelievesNothing() {
        let changes: [(inout SharedEvent) -> Void] = [
            { $0.didBetter = $0.didBetter!.other }, { $0.howTheyDid = [] }, { $0.lastedSeconds += 1 }, { $0.outcome = .interrupted }, { $0.played = "Action_Romp" }, { $0.bondTurns = 1 }, { $0.eventNumber = 2 }, { $0.doneBy = .second }, { _ in },
        ]
        for (i, change) in changes.enumerated() {
            var (first, second) = pair()
            let asked = second.hear(first.wish("Action_Race").say[0], secondsIn: 1)
            #expect(asked.news.count == 1)
            let begins = first.hear(second.answer(true, secondsIn: 1).say[0], secondsIn: 2)
            _ = second.hear(begins.say[0], secondsIn: 2)
            let ours = first.over(Over(.completed, lastedSeconds: 60, didWell: 0.9), secondsIn: 60)
            _ = second.hear(ours.say[0], secondsIn: 60)
            let written = first.hear(second.over(Over(.completed, lastedSeconds: 61, howWell: 1, didWell: 0.1), secondsIn: 60).say[0], secondsIn: 60)
            guard case .said(.event(let visit, var event)) = written.sayOnceSaved[0] else { Issue.record("nothing was written down"); return }
            change(&event)
            let taken = second.hear(.said(.event(visitKey: visit, event)), secondsIn: 61)
            #expect(taken.news.contains(.cheats) == (i < changes.count - 1) && taken.save.isEmpty == (i < changes.count - 1), "\(i)")
        }
    }

    /// An event waits for the one before it, and for what it was done with. None is played twice.
    @Test func eventsArePlayedOnceAndInOrder() {
        var home = Home(worldKey: "a", secret: [1], run: "r")
        func event(_ n: Int, with thing: Int? = nil) -> Said { .event(visitKey: "v", SharedEvent(eventNumber: n, played: "Action_ChaseTogether", doneBy: .first, outcome: .completed, secondsIn: n, lastedSeconds: 1, withThing: thing)) }
        _ = home.hear(event(2), at: 0)
        #expect(home.nextToPlay() == nil)
        _ = home.begin(Meet(visitKey: "v", ourPet: "a1", ourSide: .first, ourHomeKey: "h", ourRun: "r", introduces: Introduction(key: "b1", lineages: [], looks: nothingToSee), theirWorldKey: "b", theirBranch: "1", theirHomeKey: "k", commonRules: 1, canPair: true), at: 1)
        #expect(home.visits[0].events.count == 1 && home.nextToPlay() == nil, "the first isn't here")
        _ = home.hear(event(1, with: 1), at: 2)
        #expect(home.nextToPlay() == nil, "the ball isn't here")
        home.end("v", at: 3)
        let ball = VisitThing(thingNumber: 1, broughtKind: "ThingKind_Ball", broughtBySide: .second)
        for _ in 0..<2 { _ = home.hear(.thing(visitKey: "v", ball), at: 4); _ = home.hear(event(1, with: 1), at: 4) }
        #expect(home.visits[0].things == [ball] && home.nextToPlay()?.thing == ball && home.nextToPlay()?.event.eventNumber == 1, "also once the visit is over")
        home.begun(home.nextToPlay()!.event, in: "v", at: 5)
        #expect(home.nextToPlay()?.event.eventNumber == 2)
        home.begun(home.nextToPlay()!.event, in: "v", at: 6)
        _ = home.hear(event(1), at: 7)
        #expect(home.nextToPlay() == nil && home.visits[0].eventsPlayed == 2)
    }
}

// ---- Whole visits ----

@Suite struct WholeVisits {
    private func founders() throws -> [(GeneSet, GeneSet)] { try golden("breeding")["families"]!.asList![0]["founders"]!.asList!.map { (try GeneSet($0.field("firstSet")), try GeneSet($0.field("secondSet"))) } }

    /// From the first sign to an egg in each home, with a ball, a race and a promise, over the real messages and with real genomes.
    @Test func twoFriendsPlayAndEachHasAnEgg() throws {
        let genomes = try founders(), a = Phone("alder", genome: genomes[0]), b = Phone("birch", genome: genomes[1]), air = Air(a, b)
        air.meet(a, b)
        let visit = try #require(a.visit)
        func play(_ who: Phone, _ action: String, with thing: Int? = nil) {
            air.run(who.wish(action, withThing: thing, air.now), of: who)
            air.pass(2)
            air.run(who.isDone(Over(.completed, lastedSeconds: 2, howWell: 0.9, didWell: 0.6, bondTurns: who.home.bonds.turns(a.pet, b.pet)), air.now), of: who)
            air.pass(1)
        }
        play(a, "Action_Romp")
        air.run(b.bring("ThingKind_Ball", air.now), of: b)
        air.pass(1)
        play(b, "Action_ChaseTogether", with: 1)
        play(a, "Action_Race")
        air.tell(a) { $0.rest(at: air.now) }  // somebody calls
        air.pass(15)
        air.tell(a) { $0.wake(at: air.now) }
        air.pass(5)
        play(b, "Action_PromiseEachOther")
        b.isWilling = { _ in false }
        air.run(a.wish("Action_Romp", air.now), of: a)
        air.pass(1)
        let events = a.home.visit(visit)!.events
        #expect(events == b.home.visit(visit)!.events && events.map(\.outcome) == [.completed, .completed, .completed, .completed, .declined])
        #expect(events[1].withThing == 1 && events[2].didBetter != nil && events[2].howTheyDid.count == 2 && events[3].bondTurns == 1 && a.home.visit(visit)!.eventsPlayed == 5)
        #expect(a.home.visit(visit)!.things == b.home.visit(visit)!.things && a.home.bonds.partners(of: a.pet, dead: []) == [b.pet] && b.home.bonds.partners(of: b.pet, dead: []) == [a.pet])
        air.run(a.consent(air.now), of: a)
        air.pass(1)
        #expect(b.home.theirOffer(in: visit) != nil && a.home.state(of: visit) == .offered && a.home.eggsToCome.isEmpty)
        air.run(b.consent(air.now), of: b)
        air.pass(1)
        #expect(a.home.state(of: visit) == .final && b.home.state(of: visit) == .final && a.home.pairings == b.home.pairings)
        for phone in [a, b] { phone.claim(); phone.claim() }
        #expect(a.eggs.count == 1 && b.eggs.count == 1 && a.eggs[0].geneticOrigin != b.eggs[0].geneticOrigin && a.eggs[0].forHome == "alder/1/2")
        #expect(a.home.reservations.isEmpty && !a.happened.contains(.cheats) && !b.happened.contains(.cheats))
        air.tell(b) { $0.part(at: air.now) }
        air.pass(1)
        #expect(a.news.last == .over(.parted) && !a.home.visit(visit)!.isUnderWay)
        // The two are brother and sister, and can't have young together.
        #expect(a.home.lineages.relation(a.eggs[0].childKey, a.eggs[0].childKey.replacingOccurrences(of: "/child/1", with: "/child/2"), within: 2) != .apart)
    }

    /// Anything can happen on the way: connections break, apps are put away, end, and go on from older saves. In the end the two meet with
    /// nothing in the way, and each has every egg that both had agreed on and nobody gave up, and the very same ones.
    @Test(arguments: 0..<60) func whateverHappensBothHaveTheSameEggs(_ seed: Int) {
        var chance = PythonRandom(seed), saves: [[Home]] = [[], []]
        let a = Phone("alder", book: plain), b = Phone("birch", book: plain), phones = [a, b], air = Air(a, b)
        for _ in 0..<50 {
            let i = chance.below(2), phone = phones[i]
            switch chance.below(20) {
            case 0..<4: if !a.isLiving, !b.isLiving { air.meet(a, b) }
            case 4..<9: air.run(phone.consent(air.now), of: phone)
            case 9..<12: for one in phones { air.run(one.consent(air.now), of: one) }
            case 12: for w in air.wires.indices { air.cut(w) }
            case 13: air.tell(phone) { $0.rest(at: air.now) }; air.pass(Double(chance.below(40))); air.tell(phone) { $0.wake(at: air.now) }
            case 14: air.tell(phone) { $0.part(at: air.now) }
            case 15: saves[i].append(phone.home)
            case 16:
                // The app is ended, or the phone goes on from an older save
                phone.dies(from: chance.random() < 0.5 || saves[i].isEmpty ? nil : chance.choice(saves[i]))
                for w in air.wires.indices { air.cut(w) }
            case 17: air.run(phone.wish("Action_Romp", air.now), of: phone); air.pass(1); air.run(phone.isDone(Over(.completed, lastedSeconds: 1), air.now), of: phone)
            case 18: if let offer = phone.visit.flatMap({ phone.home.ourOffer(in: $0) }) { phone.home.withdraw(offer.offerKey, at: phone.clock) }
            default: air.pass(Double(chance.below(10)))
            }
            air.pass(Double(chance.below(3)) * 0.1)
        }
        for phone in phones { air.tell(phone) { $0.part(at: air.now) }; phone.dies() }
        air.pass(5)
        for _ in 0..<3 { air.meet(a, b); #expect(a.visit != nil && a.visit == b.visit); air.tell(a) { $0.part(at: air.now) }; air.pass(2) }
        func finals(_ p: Phone) -> [String] { p.home.pairings.filter { p.home.became($0.side(of: p.world)!.offerKey, .final) }.map(\.pairingKey).sorted() }
        #expect(finals(a) == finals(b), "\(seed)")
        for phone in phones { phone.claim(); #expect(phone.home.reservations.isEmpty && phone.home.eggsToCome.isEmpty) }
        // And nothing stands in the way of another.
        air.meet(a, b)
        for phone in phones { air.run(phone.consent(air.now), of: phone) }
        air.pass(2)
        #expect(a.home.state(of: a.visit!) == .final && b.home.state(of: b.visit!) == .final)
    }

    @Test func friendsWithAnotherVersionCanPlayAndNotPair() {
        var other = Book.standard.newest
        other.version = 9
        let a = Phone("alder"), b = Phone("birch", book: Book.standard.with([other])), air = Air(a, b)
        air.meet(a, b)
        for phone in [a, b] { air.run(phone.consent(air.now), of: phone) }
        air.pass(2)
        #expect(a.visit != nil && a.visit == b.visit && a.home.offers.isEmpty && b.home.offers.isEmpty)
    }
}
