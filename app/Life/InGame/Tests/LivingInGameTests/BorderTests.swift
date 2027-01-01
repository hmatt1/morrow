// A real life behind the game's own border: what the stand-in promised, this has to keep.
import Foundation
import Testing
import LivingInGame
import MorrowCore

private let now: Second = 1_775_030_400, here = TimeZone(identifier: "Europe/Berlin")!
private func begun(pets: Int = 1) throws -> Lived { try Lived(now: now, pets: pets, zone: here) }

@Test func somebodyLives() throws {
    let life = try begun(), b = try #require(life.seen.beings.first)
    #expect(life.seen.now == now + 1 && b.hatched == now && b.place.hasPrefix("PlaceKind_") && b.stage.hasPrefix("LifeStage_"))
    #expect(!b.states.isEmpty && !b.traits.isEmpty && b.ails.isEmpty && life.seen.family.map(\.id) == [b.id])
    #expect(life.body(of: b.id)?.parts.isEmpty == false)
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
    var l = try begun(pets: 2)
    let r = Request.act(.feed, other: l.seen.beings[1].id, thing: "ThingKind_Apple", at: now + 900)
    l.ask(r); l.ask(.name("Umber", for: l.seen.beings[0].id, at: now + 5)); l.ask(.comes(at: now + 2))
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

@Test func whatWouldBe() throws {
    let l = try begun(), ahead = try l.forecast(until: now + 3 * 86_400)
    #expect(ahead.glimpses.count == 71 && l.seen.now == now + 1)
    #expect(ahead.warnings.contains { $0.ails.sign == "WarningSign_Listless" && !$0.sees.isEmpty })
}

/// The time where somebody is comes along: at night there it is night for it, too.
@Test func theTimeWhereItIs() throws {
    var berlin = try begun(), auckland = try Lived(saved: berlin.saved(), zone: TimeZone(identifier: "Pacific/Auckland")!)
    berlin.live(until: now + 86_400); auckland.live(until: now + 86_400)
    #expect(berlin.seen.beings != auckland.seen.beings)
}
