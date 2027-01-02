// Two worlds whose pets meet, with the real `Home` of app/Friends between them: an egg for each, and what a life makes of it.
import Foundation
import Testing
import LivingAmongFriends
import LivingInGame
import MorrowCore
import MorrowFriends
import MorrowStandInMind

private let begins: Second = 1_775_030_400, here = TimeZone(identifier: "Europe/Berlin")!
/// Somebody who has found an egg and held it until somebody came out of it.
private func somebody(_ seed: Int, called name: String) throws -> Lived {
    var l = try Lived(now: begins, zone: here, seed: seed)
    let egg = l.seen.beings[0].id
    l.ask(.act(.tapEgg, other: egg, howWell: 1, at: begins + 3)); l.live(until: begins + 600)
    l.ask(.name(name, for: egg, at: begins + 601)); l.ask(.goes(at: begins + 700)); l.live(until: begins + 3 * 86400)
    try #require(l.seen.beings[0].hatched != nil && l.seen.beings[0].name == name)
    return l
}
/// Both meet and both say yes. The homes as they are then, and the egg that is for each.
private func agree(_ a: Visitor, _ b: Visitor, visit: String = "v", at now: MorrowFriends.Moment) throws -> (Home, Home) {
    var one = a.home(at: now), other = b.home(at: now)
    func meet(_ ours: Visitor, _ home: Home, _ theirs: Visitor, _ guest: Home, _ side: Side) -> Meet {
        Meet(visitKey: visit, ourPet: ours.pet.parent.key, ourSide: side, ourHomeKey: ours.pet.homeKey, ourRun: home.run, introduces: guest.introduce(theirs.pet.parent.key, looks: theirs.pet.looks), theirWorldKey: theirs.worldKey, theirBranch: theirs.pet.branch, theirHomeKey: theirs.pet.homeKey, commonRules: Book.standard.newest.version, canPair: true)
    }
    let first = meet(a, one, b, other, .first), second = meet(b, other, a, one, .second)
    var toOther = one.begin(first, at: now), toOne = other.begin(second, at: now)
    toOther += one.consent(in: visit, offerPart: "o-1", parent: a.pet.parent, hasRoom: a.pet.hasRoom, at: now + 10)
    toOne += other.consent(in: visit, offerPart: "o-2", parent: b.pet.parent, hasRoom: b.pet.hasRoom, at: now + 12)
    for _ in 0..<6 { let (x, y) = (toOther, toOne); toOther = []; toOne = []; for s in x { toOne += other.hear(s, at: now + 14) }; for s in y { toOther += one.hear(s, at: now + 14) } }
    return (one, other)
}

@Test func anEggOfAFriendComesToEachOfThem() throws {
    var (a, b) = (try somebody(3, called: "Moss"), try somebody(8, called: "Umber"))
    let now = a.seen.now, pets = (a.seen.beings[0], b.seen.beings[0])
    let x = try Visitor(#require(a.introduces(pets.0.id))), y = try Visitor(#require(b.introduces(pets.1.id)))
    #expect(x.worldKey != y.worldKey && x.pet.hasRoom && !x.lineages.isEmpty && x.pet.homeKey.hasPrefix(x.worldKey + "/"))
    #expect(x.pet.looks["nameShown"]?.asText == "Moss" && (x.pet.looks["partsSeen"]?.asList?.count ?? 0) > 5)
    let (one, other) = try agree(x, y, at: MorrowFriends.Moment(now - begins))
    let egg = try #require(one.eggsToCome.first), theirs = try #require(other.eggsToCome.first)
    #expect(egg.childKey != theirs.childKey && egg.forHome == x.pet.homeKey)

    // Without our own seal nobody believes it, and what is damaged isn't read.
    let told = try #require(one.tells(of: egg)), pairing = String(decoding: told, as: UTF8.self)
    try a.tell(Array(pairing.replacingOccurrences(of: "\"returnsSeal\":\"", with: "\"returnsSeal\":\"0").utf8)); a.live(until: now + 5)
    #expect(a.seen.beings.count == 1 && a.seen.awaited.isEmpty)
    #expect(throws: (any Error).self) { try a.tell(Array(pairing.replacingOccurrences(of: "Gene_BodyGrowth", with: "Gene_Nobody").utf8)) }
    #expect(throws: (any Error).self) { try a.tell(Array("{\"approves\":{}}".utf8)) }

    try a.tell(told); try b.tell(try #require(other.tells(of: theirs)))
    a.live(until: now + 10); b.live(until: now + 10)
    let young = try #require(a.seen.beings.first { $0.hatched == nil })
    #expect(a.seen.beings.count == 2 && b.seen.beings.count == 2 && young.place.hasPrefix("PlaceKind_") && a.seen.awaited.isEmpty)
    #expect(a.seen.family.first { $0.id == young.id }?.parents.contains(pets.0.id) == true, "one of its parents lives here")
    // The same again, also after a save, is the same egg.
    try a.tell(told); a.live(until: now + 20); a = try Lived(saved: a.saved(), zone: here); try a.tell(told); a.live(until: now + 40)
    #expect(a.seen.beings.count == 2)

    // It is an egg like any other: somebody taps it until it opens, and somebody comes out who has something of both.
    a.ask(.comes(at: now + 86_500)); a.ask(.act(.tapEgg, other: young.id, howWell: 1, at: now + 86_510)); a.live(until: now + 86_510 + 1801)
    a.ask(.goes(at: now + 90_300)); a.live(until: now + 4 * 86_400)
    let grown = try #require(a.seen.beings.first { $0.id == young.id })
    #expect(grown.hatched != nil, "\(grown)")
    #expect((a.form(of: young.id, at: nil) != nil))
    let child = try Visitor(#require(a.introduces(young.id)))
    #expect(Set(child.lineages.map(\.key)).isSuperset(of: [x.pet.parent.key, y.pet.parent.key, egg.childKey]))
    let ofOurs = Set(x.pet.parent.firstSet.blocks.flatMap(\.alleles).map(\.address)), ofTheirs = Set(y.pet.parent.firstSet.blocks.flatMap(\.alleles).map(\.address))
    let its = Set((child.pet.parent.firstSet.blocks + child.pet.parent.secondSet.blocks).flatMap(\.alleles).map(\.address))
    #expect(!its.isDisjoint(with: ofOurs) && !its.isDisjoint(with: ofTheirs))
    #expect(try Lived(saved: a.saved(), zone: here).seen.beings.count == 2)
}

/// What is in a save, by the names of the ontology.
private func component(_ name: String, in life: Lived) throws -> [String: Any] {
    let all = try #require(JSONSerialization.jsonObject(with: life.saved()) as? [String: Any]), world = try #require(all["world"] as? [String: Any]), parts = try #require(world["components"] as? [String: Any])
    return try #require(parts[name] as? [String: Any])
}
private func visits(_ life: Lived) throws -> [[String: Any]] { try #require((component("Visits", in: life)["0"] as? [String: Any])?["visits"] as? [[String: Any]]) }

/// The whole of a visit as the app goes through it, only that the letters need no radio: two who really live come to each other, and each life is told what came of it.
@Test func aFriendComesToSomebodyWhoLives() throws {
    var lives = [try somebody(3, called: "Moss"), try somebody(8, called: "Umber")]
    let now = lives[0].seen.now, ids = lives.map { $0.seen.beings[0].id }, began = MorrowFriends.Moment(now)
    let both = try lives.indices.map { try Visitor(#require(lives[$0].introduces(ids[$0]))) }
    #expect(both[0].ours == [both[0].pet.parent.key] && both[0].dead.isEmpty)
    var hosts = both.indices.map { Hosting(both[$0].home(at: began), pet: both[$0].pet, mind: StandInMind(seed: UInt64(3 + $0), isEager: true), clock: began) }
    /// What one says the other hears, letter by letter.
    func hears(_ asks: [Hosting.Ask], from i: Int) throws {
        for case .say(let all) in asks { for one in all { if let told = try Message(told: Json(reading: one.json.canonical), by: .standard) { try hears(hosts[1 - i].hear(.told(told)), from: 1 - i) } } }
    }
    let first = hosts[0].hear(.met), second = hosts[1].hear(.met)
    try hears(first, from: 0); try hears(second, from: 1)
    try #require(hosts.allSatisfy { $0.part == .here }, "what a life says of somebody has the form that homes ask for")
    #expect(hosts[0].guest?.name == "Umber" && hosts[1].guest?.name == "Moss")
    for half in 1...600 { for i in 0...1 { try hears(hosts[i].pass(to: Double(half) / 2, clock: began + half / 2), from: i) } }
    for i in 0...1 { _ = hosts[i].hear(.over(.parted)) }
    let done = hosts[0].home.visits[0].events, ball = try #require(hosts[0].home.visits[0].things.first, "they never ran after the ball")
    #expect(done.count > 3 && done == hosts[1].home.visits[0].events)

    for i in 0...1 {
        for one in hosts[i].takeTells() { try lives[i].tell(one.told) }
        lives[i].live(until: now + 1800)
        let visit = try #require(visits(lives[i]).first), guest = try #require(visit["guest"] as? Int)
        #expect((visit["events"] as? [Any])?.count == done.count && visit["eventsPlayed"] as? Int == done.count && visit["endedSecond"] != nil, "all of it has been lived")
        // It knows its guest now, by name too, and has been through something with them.
        let seen = try #require((component("LastSeen", in: lives[i])[String(guest)] as? [String: Any])?["lastSeen"] as? [String: Any])
        #expect(seen["nameShown"] as? String == ["Umber", "Moss"][i])
        let relations = try #require((component("Relations", in: lives[i])[String(ids[i])] as? [String: Any])?["relations"] as? [[String: Any]])
        #expect(relations.contains { $0["withWhom"] as? Int == guest })
        // The ball is a thing in the life of whoever brought it, and only a cue in the other.
        let taken = try #require((visit["thingsBrought"] as? [[String: Any]])?.first?["takenFor"] as? Int), isOurs = ball.broughtBySide == hosts[i].home.visits[0].ourSide
        let isThere = lives[i].seen.things.contains { $0.id == taken && $0.kind == "ThingKind_Ball" }
        #expect(isThere == isOurs)
        #expect(lives[i].seen.beings.count == 1 && lives[i].seen.beings[0].id == ids[i], "and nobody else lives there now")
    }
    // The same once more, as after a crash, is no second visit.
    #expect(try visits(Lived(saved: lives[0].saved(), zone: here)).count == 1)
}

/// Two mornings later, eight o'clock where they live. Somebody has fed and held them five times a day until then, and is there.
private let morning: Second = begins + 2 * 86400 - 2 * 3600
private func lookedAfter(_ seed: Int, until day: Second) throws -> Lived {
    var l = try Lived(now: begins, zone: here, seed: seed), t = begins + 700; let id = l.seen.beings[0].id
    l.ask(.act(.tapEgg, other: id, howWell: 1, at: begins + 3)); l.live(until: begins + 600); l.ask(.name("N\(seed)", for: id, at: begins + 601))
    while t < day - 600 { l.ask(.comes(at: t)); l.ask(.act(.feed, other: id, thing: "ThingKind_Apple", at: t + 5)); l.ask(.act(.cuddle, other: id, at: t + 90)); l.ask(.stop(.cuddle, other: id, at: t + 200)); l.ask(.goes(at: t + 260)); t += 5 * 3600 }
    l.ask(.comes(at: day - 60)); l.live(until: day); return l
}

/// And sixteen mornings later. By then they are grown, and only who is grown can have young.
private let grown: Second = begins + 16 * 86400 - 2 * 3600

/// What came of a visit: what the two did, after how many seconds each of their phones showed a nest, how often each thought of the other, and the two homes after it.
private struct Came {
    var events: [SharedEvent] = [], nests: [Int?] = [nil, nil], thought = [0, 0], homes: [Home] = [], isTheSame = false
    /// Each home says so for its own pet, and it takes both.
    var nest: Int? { nests.contains { $0 == nil } ? nil : nests.compactMap { $0 }.max() }
    var after: String {
        func minutes(_ seconds: Int?) -> String { seconds.map { String(format: "%.1f", Double($0) / 60) } ?? "-" }
        let each = "on each phone: \(minutes(nests[0])), \(minutes(nests[1]))"
        return nest == nil ? "no nest (\(each))" : "a nest begun after \(minutes(nest)) min (\(each))"
    }
    var completed: [SharedEvent] { events.filter { $0.outcome == .completed } }
    /// A nest is there only after a game on that very visit, and nothing takes longer than two minutes.
    func fits() -> Bool {
        let games = completed.filter { ["Action_Romp", "Action_ChaseTogether", "Action_Race"].contains($0.played) }.map { $0.secondsIn + $0.lastedSeconds }
        return nests.allSatisfy { nest in nest.map { nest in games.contains { $0 <= nest + 1 } } ?? true } && events.allSatisfy { $0.lastedSeconds <= 120 }
    }
}
/// Two with their own minds, as it is on two phones: each second both think of each other, by the rules they have at home, and what came of it is lived as they go on.
private func visit(_ lives: inout [Lived], after kept: [Home?] = [nil, nil], seconds: Int) throws -> Came {
    let now = lives[0].seen.now, began = MorrowFriends.Moment(now), ids = lives.map { $0.seen.beings[0].id }; var hosts: [Hosting] = [], came = Came()
    for i in 0...1 { let one = try Visitor(#require(lives[i].introduces(ids[i]))); hosts.append(Hosting(one.home(kept[i], at: began), pet: one.pet, mind: LivedMind(), clock: began)) }
    func hears(_ asks: [Hosting.Ask], from i: Int) throws {
        for case .say(let all) in asks { for one in all { if let told = try Message(told: Json(reading: one.json.canonical), by: .standard) { try hears(hosts[1 - i].hear(.told(told)), from: 1 - i) } } }
    }
    let first = hosts[0].hear(.met), second = hosts[1].hear(.met); try hears(first, from: 0); try hears(second, from: 1)
    for passed in 1...seconds {
        for i in 0...1 {
            for one in hosts[i].takeTells() { try lives[i].tell(one.told) }
            lives[i].live(until: now + Second(passed))
            if let guest = hosts[i].guest?.key, let told = lives[i].mind(of: ids[i], with: guest) { hosts[i].mind = try LivedMind(told); came.thought[i] += 1 }
            try hears(hosts[i].pass(to: Double(passed), clock: began + passed), from: i)
            if came.nests[i] == nil, hosts[i].nest != Hosting.Nest.none { came.nests[i] = passed }
        }
    }
    let all = hosts.map { $0.home.visits.last?.events ?? [] }; came.events = all[0]; came.isTheSame = all[0] == all[1]
    for i in 0...1 { _ = hosts[i].hear(.over(.parted)); for one in hosts[i].takeTells() { try lives[i].tell(one.told) }; lives[i].live(until: now + Second(seconds) + 1) }
    came.homes = hosts.map(\.home); return came
}

/// Forty minutes of two who are grown. `-- visit` says what they did, and after how many minutes a nest was begun. Then the guest comes again: no nest is there before they have done something together this time, too.
@Test func twoWhoThinkForThemselves() throws {
    var lives = [try lookedAfter(3, until: grown), try lookedAfter(4, until: grown)]
    let came = try visit(&lives, seconds: 2400)
    print("-- visit of forty minutes:", came.events.map { "\($0.played) by \($0.doneBy.rawValue) \($0.outcome.rawValue) \($0.lastedSeconds) s" }.joined(separator: ", "), "|", came.after)
    #expect(came.thought.allSatisfy { $0 > 2300 } && came.isTheSame && came.fits())
    #expect(!came.completed.isEmpty, "in forty minutes they did nothing together"); #expect(came.nest != nil, "in forty minutes nobody began a nest: \(came.nests)")
    // Nobody wants anything by themselves for twenty seconds after something. Life counts the visit from a second or two after the phones do.
    let long = came.events.filter { $0.lastedSeconds > 0 }; for (one, next) in zip(long, long.dropFirst()) { #expect(next.secondsIn - one.secondsIn - one.lastedSeconds >= 18, "\(one) \(next)") }
    let again = try visit(&lives, after: came.homes, seconds: 300)
    print("-- and once more, five minutes:", again.events.map { "\($0.played) \($0.outcome.rawValue) \($0.lastedSeconds) s" }.joined(separator: ", "), "|", again.after)
    #expect(again.isTheSame && again.fits() && lives.allSatisfy { $0.seen.beings[0].death == nil })
}

/// Who isn't grown plays all the same, and nobody begins a nest.
@Test func theYoungOnlyPlay() throws {
    var lives = [try lookedAfter(3, until: morning), try lookedAfter(4, until: morning)]; let came = try visit(&lives, seconds: 600)
    #expect(came.nests.allSatisfy { $0 == nil } && came.fits() && !came.completed.isEmpty, "\(came.nests) \(came.events)")
}

/// The egg in the nest looks like whoever is in it, before any life has it.
@Test func anEggBeforeItIsThere() throws {
    let a = try somebody(3, called: "Moss"), b = try somebody(8, called: "Umber")
    let x = try Visitor(#require(a.introduces(a.seen.beings[0].id))), y = try Visitor(#require(b.introduces(b.seen.beings[0].id)))
    let (one, _) = try agree(x, y, at: 100), egg = try #require(one.eggsToCome.first), form = try #require(a.form(ofChild: egg.json.canonical))
    #expect(form.day == nil && b.form(ofChild: egg.json.canonical) != nil)
    #expect(a.form(ofChild: Array("{}".utf8)) == nil && a.form(ofChild: Array("no".utf8)) == nil)
}

/// A home that was kept goes on with its world, in the next run of the app, and never with another world.
@Test func aHomeIsOfItsWorld() throws {
    let a = try somebody(3, called: "Moss"), x = try Visitor(#require(a.introduces(a.seen.beings[0].id)))
    let home = x.home(at: 10), again = try Visitor(#require(Lived(saved: a.saved(), zone: here).introduces(a.seen.beings[0].id)))
    #expect(again.worldKey == x.worldKey && again.run != x.run && again.home(home, at: 20).run == again.run && again.home(home, at: 20).ours == home.ours)
    let ash = try somebody(5, called: "Ash"), other = try Visitor(#require(ash.introduces(ash.seen.beings[0].id)))
    #expect(other.home(home, at: 20).worldKey == other.worldKey)
    #expect(try ash.introduces(999) == nil && Lived(now: begins, zone: here, seed: 2).introduces(Lived(now: begins, zone: here, seed: 2).seen.beings[0].id) == nil, "an egg goes on no visit")
}

/// Ten minutes of eight visits in the morning. In most of them the two do something together, and most of those begin a nest. Who sleeps, sleeps.
@Test func whatComesOfAVisit() throws {
    var did = 0, all: [String: Int] = [:], lines: [String] = [], nests = 0
    for pair in 0..<8 {
        var lives = [try lookedAfter(pair * 2 + 1, until: grown), try lookedAfter(pair * 2 + 2, until: grown)]; let came = try visit(&lives, seconds: 600)
        #expect(came.isTheSame && came.fits(), "\(came.after) \(came.events)"); if !came.completed.isEmpty { did += 1 }; if came.nest != nil { nests += 1 }; for e in came.completed { all[e.played, default: 0] += 1 }; lines.append(came.after)
    }
    print("-- ten minutes: \(did) of 8 did something, \(all), \(nests) began a nest: \(lines.joined(separator: "; "))"); #expect(did >= 5 && nests * 2 > did)
}

/// Whoever has come along to another country is visited there, and the egg lies there. And if they stayed, they are visited where they are, wherever whoever plays is.
@Test func aVisitInAnotherCountry() throws {
    var came = 0, stayed = 0; let b = try lookedAfter(20, until: morning), theirs = try Visitor(#require(b.introduces(b.seen.beings[0].id)))
    for seed in 1...16 where came == 0 || stayed == 0 {
        var a = try lookedAfter(seed, until: morning), now = morning; let id = a.seen.beings[0].id; func country() -> String? { a.seen.family.first { $0.id == id }?.country }; let first = try #require(country()), to = Ring.next(first)
        a.ask(.walks(to: Ring.entrance(to, from: first), with: id, at: now)); now += 45; a.live(until: now); let lives = try #require(country()); if lives == to { came += 1 } else { stayed += 1; #expect(lives == first) }
        let x = try Visitor(#require(a.introduces(id))); #expect(a.country(ofHome: x.pet.homeKey) == lives && a.country(ofHome: theirs.pet.homeKey) == nil); let (one, _) = try agree(x, theirs, at: MorrowFriends.Moment(now)), egg = try #require(one.eggsToCome.first)
        var host = Hosting(x.home(at: MorrowFriends.Moment(now)), pet: x.pet, mind: LivedMind(), clock: MorrowFriends.Moment(now)), guest = Hosting(theirs.home(at: MorrowFriends.Moment(now)), pet: theirs.pet, mind: LivedMind(), clock: MorrowFriends.Moment(now))
        let asks = host.hear(.met), says = guest.hear(.met); _ = asks; for case .say(let all) in says { for m in all { if let told = try Message(told: Json(reading: m.json.canonical), by: .standard) { _ = host.hear(.told(told)) } } }
        for t in host.takeTells() { try a.tell(t.told) }; now += 5; a.live(until: now); let place = try #require(visits(a).first?["happensIn"] as? Int), kind = try #require((component("PlaceKind", in: a)[String(place)] as? [String: Any])?["placeKind"] as? String)
        #expect(Ring.country(of: kind) == lives && a.mind(of: id, with: theirs.pet.parent.key) != nil, "they meet in \(kind)")
        try a.tell(#require(one.tells(of: egg))); now += 5; a.live(until: now); let young = try #require(a.seen.beings.first { $0.hatched == nil }); #expect(Ring.country(of: young.place) == lives && a.country(ofHome: egg.forHome) == lives, "the egg lies in \(young.place)")
        #expect(a.seen.there(lives).beings.contains { $0.id == young.id } && !a.seen.there(lives == to ? first : to).beings.contains { $0.id == young.id })
    }
    #expect(came > 0 && stayed > 0, "\(came) came and \(stayed) stayed")
}
