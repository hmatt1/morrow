// A real life behind the game's own border: what the stand-in promised, this has to keep.
import Foundation
import Testing
import Definitions
import Living
import LivingInGame
import MorrowCore

private let now: Second = 1_775_030_400, here = TimeZone(identifier: "Europe/Berlin")!
/// Somebody who has just hatched in Wind country, or two: a recorded world that was set up. Nobody can ask for that, and an app begins with an egg.
private func begun(_ name: String = "gentle") throws -> Lived {
    let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Tests/LivingTests/Golden/\(name).json")
    let home = try Household(Definitions.rules(isCalm: false), Definitions.texts.get(), world: JSON(reading: [UInt8](Data(contentsOf: file)))["begins"])
    return try Lived(saved: Data(home.saved), zone: here)
}

@Test func somebodyLives() throws {
    let life = try begun(), b = try #require(life.seen.beings.first)
    #expect(life.seen.now == now + 2 && b.hatched == now && b.place.hasPrefix("PlaceKind_") && b.stage.hasPrefix("LifeStage_"))
    #expect(!b.states.isEmpty && !b.traits.isEmpty && b.ails.isEmpty && life.seen.family.map(\.id) == [b.id])
    #expect(try #require(life.form(of: b.id, at: nil)?.day) < 0.001)
}

@Test func aRequestIsTakenInItsSecond() throws {
    var l = try begun()
    let pet = l.seen.beings[0].id, r = Request.act(.cuddle, other: pet, at: now + 30)
    l.ask(r); l.ask(r)
    l.live(until: now + 30)
    #expect(l.seen.applied.isEmpty)
    l.live(until: now + 31)
    #expect(l.seen.applied == [r.id])
    let a = l.seen.beings[0].activity
    #expect(a?.action == "Action_Cuddle" && a?.doer == Seen.caretaker && a?.began == now + 30)
}

@Test func goesOnFromWhatWasSaved() throws {
    var l = try begun("two-in-winter")
    let now = l.seen.now
    let r = Request.act(.feed, other: l.seen.beings[1].id, thing: "ThingKind_Apple", at: now + 900)
    l.ask(r); l.ask(.name("Umber", for: l.seen.beings[0].id, at: now + 5)); l.ask(.comes(at: now + 2)); l.ask(.goes(at: now + 400))
    l.live(until: now + 500)
    var m = try Lived(saved: l.saved(), zone: here)
    #expect(m.seen == l.seen && m.seen.beings[0].name == "Umber")
    l.live(until: now + 40_000); m.live(until: now + 40_000)
    #expect(m.seen == l.seen && m.seen.applied.contains(r.id))
}

@Test func aCopyLivesItsOwnLife() throws {
    var a = try begun()
    a.live(until: now + 100)
    let b = a, was = b.seen
    a.live(until: now + 9000)
    #expect(b.seen == was && a.seen.now == now + 9000)
    var c = b
    c.live(until: now + 9000)
    #expect(c.seen == a.seen)
}

@Test func aKeeperLosesNothing() async throws {
    let keeper = Keeper(try begun()), pet = try begun().seen.beings[0].id
    for (i, act) in Act.allCases.enumerated() { await keeper.ask(.act(act, other: pet, thing: act == .feed ? "ThingKind_Apple" : act == .brush ? "ThingKind_Brush" : nil, at: now + 10 + Second(i) * 300)) }
    var seen = await keeper.live(until: now + 10)
    for t in stride(from: now + 11, through: now + 5000, by: 7) { seen = await keeper.live(until: t) }
    #expect(await keeper.lost.isEmpty)
    #expect(seen.applied.count == Act.allCases.count)
}

/// Calling, and the word of the country they live in, do something real. That of another country comes to nothing, and is never lost without a word.
@Test func callingAndTheCountrysWord() throws {
    var l = try begun()
    let pet = l.seen.beings[0].id, own = Place.make("wind").country.word.act, other = Act(rawValue: "Action_CallAWave")
    l.ask(.comes(at: now + 5)); l.ask(.act(.call, other: pet, at: now + 10)); l.ask(.act(own, other: pet, at: now + 60)); l.ask(.act(other, other: pet, at: now + 100))
    var ends: [String: Outcome.End] = [:], gust = 0.0
    for s in 1...130 { l.live(until: now + Second(s)); for o in l.seen.outcomes { ends[o.action] = o.end }; gust = max(gust, l.seen.level("Signal_Gust")) }
    #expect(ends["Action_Call"] == .completed && ends[own.rawValue] == .completed && ends[other.rawValue] == .failed && gust > 0.5, "\(ends) \(gust)")
    #expect(l.seen.applied.count == 4)
}

/// Every country's word in the game is the one that its home has in life.
@Test func theWordsAreThoseOfLife() throws {
    for c in Country.all { #expect(Lived.callsUp(in: c.id) == c.word.act.rawValue, "\(c.id)") }
}

/// What the widget and the notifications live by: a copy goes on for three days, and nobody is the worse for it.
@Test func whatWouldBe() async throws {
    let l = try begun(), k = Keeper(l), ahead = await k.ahead()
    #expect(ahead.count == 73 && ahead.last?.now == l.seen.now + 72 * 3600)
    #expect(ahead.contains { $0.beings[0].signs.contains("WarningSign_Listless") }, "nobody feeds it for three days")
    #expect(await k.live(until: now + 2).beings[0].hatched == now)
    let calls = Outside.calls(ahead, parted: []) { _ in 7200 }
    #expect(calls.first?.about == "WarningSign_Listless" && calls.allSatisfy { !$0.text.isEmpty })
}

/// A week in pieces is the same week.
@Test func catchingUpInPieces() async throws {
    let a = Keeper(try begun()), b = Keeper(try begun())
    let once = await a.live(until: now + 6 * 86_400), pieces = await b.catchUp(until: now + 6 * 86_400, piece: 40_000)
    #expect(once == pieces && once.now == now + 6 * 86_400)
}

/// It is somebody: with a body that grows, and looks like itself from one day to the next, and with looks for each age.
@Test func itHasABody() throws {
    var l = try begun()
    let id = l.seen.beings[0].id, newborn = try #require(l.form(of: id, at: nil))
    l.live(until: now + 15 * 86_400)
    let b = l.seen.beings[0], now15 = try #require(l.form(of: id, at: nil)), then = try #require(l.form(of: id, at: now + 1))
    #expect(newborn.day! < 0.01 && abs(now15.day! - 15) < 0.01 && then.day! < 0.01 && newborn != now15)
    #expect(b.looks.map(\.stage).prefix(5) == ["LifeStage_Newborn", "LifeStage_Infant", "LifeStage_Juvenile", "LifeStage_Adolescent", "LifeStage_Adult"])
    #expect(b.looks.map(\.at) == b.looks.map(\.at).sorted() && l.form(of: 999, at: nil) == nil)
    let grown = Outer(now15), small = Outer(newborn)
    func far(_ a: Tint, _ b: Tint) -> Int { max(abs(a.r - b.r), abs(a.g - b.g), abs(a.b - b.b)) }
    #expect(grown.grown != nil && small.grown != nil && far(grown.colors[0].lit, small.colors[0].lit) < 12, "nobody changes color while growing")
    // It looks the same after a save, now and then.
    let again = try Lived(saved: l.saved(), zone: here)
    #expect(again.form(of: id, at: nil) == now15 && again.form(of: id, at: now + 5 * 86_400)?.day == l.form(of: id, at: now + 5 * 86_400)?.day && again.seen.beings[0].looks == b.looks)
}

/// A day is one thing on the page, in the words of the diary, and never in those of the ontology.
@Test func itsDays() throws {
    var l = try begun()
    l.ask(.name("Moss", for: l.seen.beings[0].id, at: now + 2)); l.live(until: now + 9 * 86_400)
    let days = Pages.words.days(l.seen.beings[0], now: l.seen.now), said = days.map(\.says).joined()
    #expect(days.count == 10 && days.last?.when == "The first day" && said.contains("Moss"))
    #expect(!said.contains("about every other day"), "that is how rain is described to whoever builds")
}

/// A hand on an egg, until somebody has come out.
private func hold(_ l: inout Lived) {
    l.ask(.act(.warmEgg, other: l.seen.beings[0].id, at: l.seen.now + 1))
    for _ in 0..<900 where l.seen.beings[0].hatched == nil { l.live(until: l.seen.now + 1) }
}

@Test func aCalmWorld() throws {
    var l = Lived(now: now, calm: true); hold(&l)
    for day in 1...130 { l.live(until: now + Second(day) * 86_400); if day == 9 { l = try Lived(saved: l.saved()) } }
    let b = l.seen.beings[0]
    #expect(b.death == nil && b.ails.isEmpty && b.signs.isEmpty && b.stage == "LifeStage_Elder", "nobody came for 130 days, and nobody has to pay for it")
}

/// Whether somebody was there that evening. Whoever closed the app without a word isn't.
@Test func whoWasThere() throws {
    func ends(_ ask: (inout Lived, Being) -> Void) throws -> Being.Death? {
        var l = try begun(); l.live(until: now + 8 * 86_400); let b = l.seen.beings[0]
        for a in b.ails { l.ask(.saw(a, of: b.id, at: l.seen.now)) }
        ask(&l, b)
        for _ in 0..<(24 * 9) where l.seen.beings[0].death == nil { l.live(until: l.seen.now + 3600) }
        return l.seen.beings[0].death
    }
    #expect(try #require(ends { _, _ in }).accompanied == false)
    #expect(try #require(ends { l, _ in l.ask(.comes(at: l.seen.now)); l.ask(.goes(at: l.seen.now + 60)) }).accompanied == false)
    let there = try #require(ends { l, _ in l.ask(.comes(at: l.seen.now)) })
    #expect(there.accompanied == true && there.illness != nil)
}

@Test func whatGoesOnByItself() throws {
    var l = try begun(), kinds = Set<String>(), light: [Double] = []
    for h in 1...(24 * 12) { l.live(until: now + Second(h) * 3600); kinds.formUnion(l.seen.happenings.map(\.kind)); light.append(l.seen.cycles["Signal_Daylight"] ?? -1) }
    #expect(kinds.contains("Happening_Rain") && light.allSatisfy { $0 >= 0 && $0 <= 1 } && light.max()! > 0.95 && light.min()! < 0.05, "\(kinds) \(light.min()!) \(light.max()!)")
    #expect(l.seen.cycles["Signal_Tide"] != nil && l.seen.cycles["Signal_NobodyKnows"] == nil, "the sea has its hours wherever one lives")
}

/// A country asks how much of something there is, and where, and needs to know nothing of what it comes from.
@Test func whatACountryHears() throws {
    var l = try begun(), rained = 0, dry = 0, kinds = Set<String>()
    for h in 1...(24 * 12) {
        l.live(until: now + Second(h) * 3600)
        let rain = l.seen.happenings.filter { $0.kind == "Happening_Rain" }
        for one in l.seen.happenings where !one.gives.isEmpty { kinds.insert(one.kind); #expect(one.gives.values.allSatisfy { $0 > 0 && $0 <= 1 }, "\(one)") }
        let level = l.seen.level("Signal_Rain")
        if rain.isEmpty { dry += 1; #expect(level == 0) } else { rained += 1; #expect(level > 0) }
        for one in rain where !one.place.isEmpty { #expect(l.seen.level("Signal_Rain", in: one.place) > 0) }
        #expect(l.seen.level("Signal_Daylight") >= l.seen.cycles["Signal_Daylight"]!)
    }
    #expect(rained > 0 && dry > 0 && kinds.contains("Happening_Rain") && l.seen.level("Signal_NobodyKnows") == 0)
    #expect(l.seen.things.contains { !$0.states.isEmpty }, "one can see how whole a thing is")
}

@Test func aSaveThatCantBeReadIsSaidSo() throws {
    #expect(throws: Save.Trouble.notWhole) { try Lived(saved: Data("{".utf8)) }
    let later = String(decoding: try begun().saved(), as: UTF8.self).replacingOccurrences(of: "\"form\": 1", with: "\"form\": 9")
    #expect(throws: Save.Trouble.newer(9)) { try Lived(saved: Data(later.utf8)) }
}

/// The time where somebody is comes along: at night there it is night for it, too.
@Test func theTimeWhereItIs() throws {
    var berlin = try begun(), auckland = try Lived(saved: berlin.saved(), zone: TimeZone(identifier: "Pacific/Auckland")!)
    berlin.live(until: now + 86_400); auckland.live(until: now + 86_400)
    #expect(berlin.seen.beings != auckland.seen.beings)
}
