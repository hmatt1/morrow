// What somebody does in the game is acted out by app/Beasts, with things that lie in the land.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct Acting {
    private let now: Second = 1_800_000_000
    private func scene(_ country: String = "wind", _ who: String = "known") -> (StandIn, Encounter) {
        let l = StandIn(now: now, as: who); var s = Encounter(World(Place.make(country)), l.seen); s.grow(by: l); for _ in 0..<30 { s.step(1 / 30) }; return (l, s)
    }
    /// Where its blanket is in the picture that is drawn: the middle of all its corners.
    private func blanket(_ s: Encounter) -> V3? { var s = s; let p = s.picture(0.46), c = p.cloth; return p.items.contains { $0.surface == .cloth && $0.mesh != nil } && !c.isEmpty ? c.reduce(V3.zero) { $0 + $1.p } / Double(c.count) : nil }

    /// Life says who has a blanket on and until when. Whoever had it on as the game opened has it on in the first picture, keeps it on, and is out of it soon after life says so.
    @Test func asLongAsLifeSays() throws {
        let l = StandIn(now: now, as: "known"); var q = l.seen; q.beings[0].activity = nil; q.beings[0].wrapped = [.init(thing: 3, act: .wrapUp, until: now + 900)]
        var s = Encounter(World(Place.make("wind")), q); s.grow(by: l); s.step(1 / 30); #expect(s.figure?.wears == 3)
        for _ in 0..<(30 * 240) { s.step(1 / 30) }; #expect(s.figure?.wears == 3, "it is off, and life says it is on")
        q.now += 1; q.beings[0].wrapped = []; s.tell(q); for _ in 0..<(30 * 5) { s.step(1 / 30) }; #expect(s.figure?.wears == nil, "it is on, and life says it is off")
    }
    /// It goes to where its blanket is, and brings it here, in every country, and never into the water.
    @Test(arguments: ["wind", "marsh", "tide", "snow"]) func itBringsItsBlanket(_ country: String) throws {
        var (l, s) = scene(country); var seen = l.seen; seen.beings[0].activity = Activity(id: 9, action: "Action_BringForComfort", doer: 1, thing: 3, began: now, ends: now + 99); seen.beings[0].place = "PlaceKind_Clearing"; s.tell(seen); l = StandIn(now: now)
        s.step(1 / 30); let first = try #require(blanket(s)); var carried = false; for _ in 0..<(40 * 30) { s.step(1 / 30); let b = blanket(s)!, f = s.figure!; if b.y - s.world.place.land.y(b.x, b.z) > 0.12, length(b - f.head) < 1 { carried = true } }
        let last = try #require(blanket(s)), f = s.figure!; #expect(carried, "it never had it in its mouth"); #expect(length(last - first) > 0.5, "it is still where it was"); #expect(length(last - f.at) < 2); if let w = s.world.place.water ?? s.world.place.setting?.mirror { #expect(s.world.place.land.y(last.x, last.z) > w - 0.15, "in the water, and not only with its edge") }
    }
    /// It is wrapped up in its own blanket, and not in a second one.
    @Test func thereIsOneBlanket() throws {
        var (l, s) = scene(); for r in s.act(.give(.blanket), now: now) { l.ask(r) }; for i in 1...8 { l.live(until: now + Second(i)); s.tell(l.seen); for _ in 0..<30 { s.step(1 / 30) } }
        let b = try #require(blanket(s)), f = s.figure!; #expect(s.who?.activity?.action == "Action_WrapUp" && hypot(b.x - f.at.x, b.z - f.at.z) < 0.5 && b.y > f.at.y + 0.1, "\(b - f.at)")
    }
    /// A hand on it is where the finger is, and it pushes its head up into that. Nobody looks for it in the grass.
    @Test(arguments: ["known", "hatched"], [true, false]) func itLeansIntoTheHand(_ who: String, _ byFinger: Bool) throws {
        var (l, s) = scene("wind", who); let f = s.figure!, high = f.headHigh, n = s.world.follow.seen(f.at + V3(sin(f.heading) * f.front * 0.5, f.tall * 0.6, cos(f.heading) * f.front * 0.5))
        if byFinger { s.point(n.x, n.y); #expect(s.under(n.x, n.y) == .somebody) }; for r in s.act(.touch, now: now) { l.ask(r) }; var least = 9.0, far = 0.0
        for i in 1...9 { l.live(until: now + Second(i)); s.tell(l.seen); for _ in 0..<30 { s.step(1 / 30); let f = s.figure!, h = s.palm!; least = min(least, f.headHigh); far = max(far, f.balls.map { length(V3($0.x, $0.y, $0.z) - h) - $0.w }.min()!) } }
        #expect(s.who?.activity?.action == "Action_Cuddle" && least > high * 0.6, "its head was at \(least) of \(high)"); #expect(far < 0.35 * f.tall, "the hand was \(far) off it")
        let f2 = s.figure!, e = s.world.eye.at - f2.at, off = atan2(e.x, e.z) - f2.heading; #expect(cos(off) > -0.15, "it has its back to us")
        for r in s.act(.letGo, now: now + 9) { l.ask(r) }; s.pointsNowhere(); s.step(1 / 30); #expect(s.palm == nil)
    }
    /// Whoever is full turns away from the apple. That lies in the grass afterwards, and is there for as long as one looks.
    @Test func aNoIsSeen() throws {
        var (l, s) = scene("wind", "full"); _ = s.felt(); for r in s.act(.give(.fruit), now: now) { l.ask(r) }; var away = 0.0, felt: [Felt] = []
        func live(_ a: Int, _ b: Int) { for i in a...b { l.live(until: now + Second(i)); s.tell(l.seen); felt += s.felt(); for _ in 0..<30 { s.step(1 / 30); if let k = s.apple, i < 5 { let f = s.figure!, q = atan2(k.x - f.at.x, k.z - f.at.z) - f.heading; away = max(away, abs(atan2(sin(q), cos(q)))) } } } }
        live(1, 4); #expect(s.who?.activity?.action == "Action_Feed" && felt.filter { $0 == .refused }.count == 1, "\(felt)"); #expect(away > 0.7, "it only turned by \(away)"); #expect(s.apple!.y > s.figure!.at.y + 0.2)
        live(5, 30); let k = try #require(s.apple); #expect(k.y - s.world.place.land.y(k.x, k.z) < 0.2 && s.who?.activity?.action != "Action_Feed")
    }
    /// What is given is held out before its face, lower than its head, and it eats from there. It gets less, and then it is gone.
    @Test(arguments: ["known", "hatched"]) func itEatsFromTheHand(_ who: String) throws {
        var (l, s) = scene("wind", who); for r in s.act(.give(.fruit), now: now) { l.ask(r) }; var sizes: [Float] = []; let high = s.figure!.head.y
        for i in 1...12 { l.live(until: now + Second(i)); s.tell(l.seen); for _ in 0..<30 { s.step(1 / 30) }; var q = s; let p = q.picture(0.46); if let k = p.items.first(where: { $0.surface == .prop }) { let a = [p.frame.prop.0, p.frame.prop.1, p.frame.prop.2][k.slot]; sizes.append(a.w); #expect(Double(a.y) < high && Double(a.y) > s.figure!.at.y + 0.3 * s.figure!.headHigh) } }
        #expect(sizes.count >= 5 && sizes.last! < sizes.first! * 0.9, "\(sizes)")
    }
}
