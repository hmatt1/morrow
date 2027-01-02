// A finger on somebody who really lives: a tap is between it and their body, and a hand that stays is what life hears of.
import Foundation
import Testing
import LivingInGame
import MorrowCore
import enum MorrowBeasts.Touched

@Test func aTapIsOnlySeenAndAHandIsHeard() throws {
    var now: Second = 1_775_030_400, life = try Lived(now: now, zone: TimeZone(identifier: "UTC")!, seed: 8); let id = life.seen.beings[0].id, country = life.seen.goesOn(in: "nowhere", parted: []); life.ask(.comes(at: now)); life.ask(.act(.tapEgg, other: id, howWell: 1, at: now + 1)); now += 600; life.live(until: now)
    var s = Encounter(World(Place.make(country)), life.seen.there(country)), h = Hands(), t = 0.0, asked: [Request] = []; s.grow(by: life); try #require(s.who?.hatched != nil)
    func act(_ l: [Deed]) { for d in l { for r in s.act(d, now: now) { asked.append(r); life.ask(r) } } }
    func live(_ seconds: Double) { for _ in 0..<Int((seconds * 30).rounded()) { act(h.wait(until: t)); s.step(1 / 30); let was = Int(t); t += 1 / 30; if Int(t) != was { now += 1; life.live(until: now + 1); s.tell(life.seen.there(country)) } } }
    func down(_ p: (x: Double, y: Double)) { let u = s.under(p.x, p.y, finger: 26 / 852); #expect(u == .somebody); s.point(p.x, p.y); act(h.down(.init(1, p.x * 393, p.y * 852), at: t, under: u)) }
    func up() { act(h.up(1, at: t, height: 852)); s.pointsNowhere() }
    live(2); for w in [.nose, .back] as [Touched] { down(try #require(s.sees(w))); live(0.1); up(); live(1.5) }; #expect(asked.isEmpty && s.who?.activity?.action != "Action_Cuddle", "\(asked)")
    down(try #require(s.sees(.crown))); live(2.5); #expect(asked.map(\.act) == [.cuddle] && life.seen.beings.first { $0.id == id }?.activity?.action == "Action_Cuddle", "\(asked.map(\.kind)) \(life.seen.answers)"); live(4); up(); live(2)
    #expect(asked.map(\.kind) == [.act, .stop] && life.seen.beings.first { $0.id == id }?.activity?.action != "Action_Cuddle"); #expect(life.seen.answers.contains { $0.act == .cuddle && $0.end != nil && $0.end != .failed }, "\(life.seen.answers)")
}
