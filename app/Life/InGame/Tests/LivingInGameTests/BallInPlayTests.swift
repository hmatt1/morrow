// The ball with a real life: what is asked as it is taken and thrown, and what that life makes of it.
import Foundation
import Testing
import LivingInGame
import MorrowCore

private let begins: Second = 1_775_030_400, utc = TimeZone(identifier: "UTC")!
private let homes: [(country: String, life: Lived)] = { var l: [String: Lived] = [:]; for s in 1...400 where l.count < 10 { let a = try! Lived(now: begins, zone: utc, seed: s), c = a.seen.goesOn(in: "nowhere", parted: []); if l[c] == nil { l[c] = a } }; return l.sorted { $0.key < $1.key }.map { ($0.key, $0.value) } }()

@Test(arguments: 0..<10) func aBallInPlay(_ n: Int) throws {
    var (country, life) = homes[n]; let id = life.seen.beings[0].id; var now = begins
    life.ask(.comes(at: now)); life.ask(.act(.tapEgg, other: id, howWell: 1, at: now + 1)); now += 600; life.live(until: now); let b = try #require(life.seen.beings.first { $0.hatched != nil })
    let ball = try #require(life.seen.things.first { $0.kind == "ThingKind_Ball" }, "\(country) has no ball: \(life.seen.things.map(\.kind))"); var s = Encounter(World(Place.make(country)), life.seen.there(country)); s.grow(by: life); #expect(s.ballId == ball.id)
    #expect(b.offer(.playCatch, thing: "ThingKind_Ball") != nil)
    func lives(_ seconds: Int) { for _ in 0..<seconds { for _ in 0..<30 { s.step(1 / 30) }; now += 1; for r in s.asks(now: now) { life.ask(r) }; life.live(until: now + 1); s.tell(life.seen.there(country)) } }
    func does(_ d: Deed) { for r in s.act(d, now: now) { life.ask(r) } }
    lives(2); s.point(0.4, 0.5); does(.take(ball.id)); lives(2); #expect(life.seen.things.first { $0.id == ball.id }?.heldBy == Seen.caretaker, "\(country): nobody has it")
    let can = s.who?.offer(.playCatch, thing: "ThingKind_Ball")?.end == nil; does(.throwIt(0.15, -1)); s.pointsNowhere(); lives(2); let a = life.seen.beings.first { $0.id == id }?.activity?.action
    if can { #expect(a == "Action_PlayCatch", "\(country): \(a ?? "-"), \(life.seen.answers.suffix(2))") }
    lives(80); #expect(life.seen.beings.first { $0.id == id }?.activity?.action != "Action_PlayCatch", "\(country): it still waits"); #expect(life.seen.things.first { $0.id == ball.id }?.heldBy != Seen.caretaker)
}
