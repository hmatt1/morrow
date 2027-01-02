// The ball, from a finger on it to what comes of that.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct TheBall {
    private let now: Second = 1_800_000_000
    /// Somebody and a ball, and a thumb that plays as on glass: by `Hands`, and never past it.
    private struct Play {
        var l: StandIn, s: Encounter, h = Hands(), t = 0.0, asked: [Request] = [], felt: [Felt] = [], lives = true
        init(_ country: String, _ who: String, _ now: Second) { l = StandIn(now: now, as: who); s = Encounter(World(Place.make(country)), l.seen); s.grow(by: l); run(1) }
        var f: Figure { s.figure! }
        var ball: V3 { s.ballAt! }
        var high: Double { ball.y - s.world.place.land.y(ball.x, ball.z) }
        func at(_ p: V3) -> (x: Double, y: Double) { let q = s.world.follow.seen(p); return (q.x * 393, q.y * 852) }
        mutating func act(_ d: [Deed]) { for d in d { let r = s.act(d, now: l.seen.now); asked += r; for r in r { l.ask(r) } } }
        /// each: once a picture, sixty times a second.
        mutating func run(_ seconds: Double, _ each: (inout Play) -> Void = { _ in }) {
            for _ in 0..<Int((seconds * 60).rounded()) { let was = Int(t); act(h.wait(until: t)); s.step(1 / 60); felt += s.felt(); t += 1 / 60; if lives, Int(t) != was { l.live(until: l.seen.now + 1); s.tell(l.seen); let r = s.asks(now: l.seen.now); asked += r; for r in r { l.ask(r) } }; each(&self) }
        }
        mutating func down(_ x: Double, _ y: Double) { let u = s.under(x / 393, y / 852, finger: 26 / 852); s.point(x / 393, y / 852); act(h.down(.init(1, x, y), at: t, under: u)) }
        mutating func move(_ x: Double, _ y: Double) { s.point(x / 393, y / 852); act(h.moved(.init(1, x, y), at: t)) }
        mutating func up() { act(h.up(1, at: t, height: 852)); s.pointsNowhere() }
        mutating func drag(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), _ seconds: Double) { let n = max(1, Int(seconds * 60)); for i in 1...n { let k = Double(i) / Double(n); move(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k); run(1 / 60) } }
        /// Takes it, holds it up, and throws it that way, as quick as thumbs are.
        mutating func toss(_ dx: Double, _ dy: Double) { let p = at(ball), q = (x: 200.0, y: 470.0); down(p.x, p.y); drag(p, q, 0.5); run(0.4); drag(q, (q.x + dx, q.y + dy), 0.1); up() }
    }

    /// It comes to the finger at once, hangs above it where one sees it, goes along with it, and the view stands still meanwhile.
    @Test(arguments: ["wind", "marsh", "snow", "canyon"]) func itComesAlong(_ country: String) throws {
        var p = Play(country, "known", now); let a = p.at(p.ball); p.down(a.x + 18, a.y + 14); #expect(p.asked.map(\.kind) == [.lifts] && p.asked[0].which == 2 && p.felt.isEmpty); p.run(0.15); #expect(p.felt.contains(.taken))
        let b = p.at(p.ball); #expect(hypot(b.x - a.x - 18, b.y - a.y) < 60 && b.y < a.y + 14 - 10, "\(a) \(b)"); p.run(1); let e = p.s.world.eye
        p.drag((a.x + 18, a.y + 14), (260, 420), 0.5); p.run(0.3); let c = p.at(p.ball); #expect(abs(c.x - 260) < 12 && c.y > 330 && c.y < 412, "\(c)"); #expect(p.high > 0.3)
        p.run(1); let o = p.s.world.eye; #expect(length(o.at - e.at) < 0.3 && abs(atan2(o.back.x, o.back.z) - atan2(e.back.x, e.back.z)) < 0.04, "the view moved by \(length(o.at - e.at))")
        // It can't be pushed into the ground.
        p.drag((260, 420), (200, 840), 0.6); p.run(0.2); #expect(p.high > 0.1); p.drag((200, 840), (200, 420), 0.5); p.run(0.3); p.up(); p.run(2); #expect(p.high < 0.4 && p.asked.last?.kind == .lays, "\(p.high) \(p.asked.map(\.kind))"); #expect(p.felt.contains { if case .bounced = $0 { true } else { false } })
    }
    /// Its eyes are on it within half a second, and it turns round after it, all before life has said anything.
    @Test func itSeesWhatIsInTheHand() {
        var p = Play("wind", "known", now); p.lives = false; let a = p.at(p.ball); p.down(a.x, a.y); p.run(0.5)
        for x in [330.0, 60, 330] { p.drag((x == 330 ? 60 : 330, 480), (x, 480), 0.4); p.run(2.5); let f = p.f, h = atan2(p.ball.x - f.at.x, p.ball.z - f.at.z), off = atan2(sin(h - f.heading), cos(h - f.heading)); #expect(abs(off) < 1, "\(x): it looks \(off) past it") }
    }
    /// Thrown, it is off after it at once, brings it back and waits. The next throw belongs to the same game, and life isn't asked again.
    @Test(arguments: ["known", "hatched"]) func itBringsItBack(_ who: String) throws {
        var p = Play("wind", who, now); p.lives = false; p.toss(90, -150); let v = p.ball; #expect(p.asked.last?.act == .playCatch && p.asked.last?.which == 2 && (p.asked.last?.howWell ?? -1) >= 0); let a = p.f.at; let way = p.f.heading; p.run(0.5); let turns = abs(atan2(sin(p.f.heading - way), cos(p.f.heading - way))); #expect(turns > 0.25 || length(p.f.at - a) > 0.05, "nobody is after it"); p.run(1); #expect(length(p.ball - v) > 0.8, "it flew \(length(p.ball - v))"); #expect(length(p.f.at - a) > 0.12 * p.f.tall, "it stands there: \(length(p.f.at - a)) of \(p.f.tall)")
        p.lives = true; func brought(_ p: inout Play) -> Double? { var had = false, done: Double?; let t = p.t; p.run(40) { q in if q.high > 0.1, length(q.ball - q.f.head) < 1.2 { had = true }; if had, done == nil, q.s.isDoing, q.s.thingLies { done = q.t - t } }; return done }
        let first = try #require(brought(&p), "it never brought it"); let n = p.asked.count; #expect(n == 2 || p.asked.last?.kind == .stop, "\(p.asked.map(\.kind))"); let s = p.at(p.ball); #expect(s.x > -20 && s.x < 413 && s.y < 870, "it lies out of the picture: \(s)"); print("ball back after \(first) s, \(who)")
    }
    /// A second throw while the game goes on asks for nothing. And once it has lain there for a while and nobody has thrown it, the game is over.
    @Test func aGameGoesOnAndEnds() {
        var p = Play("wind", "known", now); p.toss(60, -120); p.run(12); let n = p.asked.count; #expect(n == 2, "\(p.asked.map(\.kind))"); p.toss(-60, -120); #expect(p.asked.count == n && p.s.who?.activity?.action == "Action_PlayCatch")
        p = Play("wind", "known", now); p.toss(30, -60); var ended: Double?; p.run(34) { q in if ended == nil, q.asked.last?.kind == .stop { ended = q.t } }; #expect(ended != nil && p.asked.last?.act == .playCatch && p.s.who?.activity?.action != "Action_PlayCatch", "\(p.asked.map(\.kind))")
    }
    /// One can take it out of its mouth.
    @Test func itGivesItUp() throws {
        var p = Play("wind", "known", now); p.toss(60, -110); var had = false; for _ in 0..<1200 where !had { p.run(1 / 60); had = p.s.thingIsHeld }; try #require(had); p.run(0.4); let a = p.at(p.ball); p.down(a.x, a.y); try #require(p.s.held != nil); p.drag(a, (200, 400), 0.3); p.run(0.5); let c = p.at(p.ball); #expect(abs(c.x - 200) < 15 && abs(c.y - 365) < 50 && !p.s.thingIsHeld, "\(c)")
    }
    /// Whoever sleeps goes on sleeping, and it lies where it came down.
    @Test func whoeverSleepsSleeps() { var p = Play("wind", "evening", now); guard p.s.ballAt != nil else { return }; p.toss(60, -120); #expect(p.asked.map(\.kind) == [.lifts]); let a = p.f.at; p.run(4); #expect(p.asked.map(\.kind) == [.lifts, .lays]); #expect(length(p.f.at - a) < 0.2 && p.high < 0.4) }
    /// However it is thrown, in no country is it ever lost, and nobody drowns for it.
    @Test(arguments: Countries.all.map(\.id) + ["wind"]) func itIsNeverLost(_ country: String) {
        var p = Play(country, "known", now); var back = 0
        for (i, d) in [(140.0, -60.0), (-140, -60), (0, -240), (120, -200), (-120, -200), (90, 90)].enumerated() {
            p.toss(d.0, d.1); var had = false; p.run(18) { q in had = had || q.s.thingIsHeld }; if had { back += 1 }; #expect(p.ball.x.isFinite && hypot(p.ball.x - p.f.at.x, p.ball.z - p.f.at.z) < 18 && p.high > 0, "\(country) \(i): \(p.ball)")
            if let w = p.s.world.water(p.f.at.x, p.f.at.z) { #expect(p.f.at.y > w - 0.8, "\(country) \(i): it stands \(w - p.f.at.y) deep") }
        }
        #expect(back >= 4, "\(country): it only got it \(back) times"); print("ball in \(country): \(back) of 6")
    }
    /// How far a ball is off a body, by what that says of itself.
    private func off(_ p: V3, _ tubes: [Tube]) -> Double { tubes.map { u in let v = u.b - u.a, l = dot(v, v), t = l > 1e-12 ? min(1, max(0, dot(p - u.a, v) / l)) : 0; return length(p - u.a - v * t) - u.ra - (u.rb - u.ra) * t - Encounter.ballSize }.min() ?? 9 }
    /// Where it lies it stays, whatever the wind does, and however one looks there: unless they walk into it, and then it soon lies still again. Nobody but whoever presses Play brings it back.
    @Test(arguments: Countries.all.map(\.id) + ["wind"]) func itStaysWhereItLies(_ country: String) {
        var p = Play(country, "known", now); p.lives = false; let a = p.ball; var touched = -1e9, moved = 0, alone = 0; for i in 0..<12 { p.s.world.happen(at: a, way: i % 2 == 0 ? 1 : -1); _ = p.s.act(.look(i < 6 ? 60 : -90, 0), now: now); var was = p.ball; p.run(10) { q in let l = length(q.ball - was); was = q.ball; if off(q.ball, q.f.tubes) < 0.05 { touched = q.t }; if l > 1e-3 { moved += 1; if q.t - touched > 8 { alone += 1 } } } }; #expect(alone == 0 && (touched > 0 || hypot(p.ball.x - a.x, p.ball.z - a.z) < 0.01), "\(country): \(a) \(p.ball), \(alone) of \(moved)")
        // A long way off, and out of the picture: there it is still a minute later.
        p = Play(country, "evening", now); p.lives = false; p.toss(140, -60); p.run(20); let b = p.ball; for _ in 0..<6 { p.run(10) }; #expect(hypot(p.ball.x - b.x, p.ball.z - b.z) < 0.01, "\(country): \(b) \(p.ball)")
        _ = p.s.act(.rollBall, now: now); p.run(5); let q = p.at(p.ball); #expect(length(p.ball - b) > 0.01 && q.x > -20 && q.x < 413, "\(country): \(q)")
    }
    /// Before an egg, a newborn and somebody grown it is never so near that it fills the picture: of that it takes a fifth of its breadth at most.
    @Test(arguments: Countries.all.map(\.id) + ["wind"], ["egg", "hatched", "known"]) func itIsNeverHuge(_ country: String, _ who: String) {
        var p = Play(country, who, now), most = 0.0, at = 0.0; p.run(90) { q in let s = q.s.world.follow.seen(q.ball), e = q.s.world.eye, wide = Encounter.ballSize / (s.far * e.half * e.aspect); if s.far > 0, s.x > -wide / 2, s.x < 1 + wide / 2, s.y - wide < 1, wide > most { most = wide; at = q.t } }; #expect(most < 0.2, "\(country) \(who): \(most) of the picture after \(at) s"); // Also when one plays with somebody small: then one looks from a little farther off. As it rolls up it is larger for a moment, since they are hardly larger than it is.
        if who == "hatched" { most = 0; var rest = 0.0; _ = p.s.act(.rollBall, now: now); p.run(40) { q in let s = q.s.world.follow.seen(q.ball), e = q.s.world.eye, wide = Encounter.ballSize / (s.far * e.half * e.aspect); if s.far > 0, s.x > -wide / 2, s.x < 1 + wide / 2, s.y - wide < 1 { most = max(most, wide); if q.t > 102 { rest = max(rest, wide) } } }; #expect(most < 0.42 && rest > 0 && rest < 0.23, "\(country): \(most) as it rolls, and \(rest) where it lies") }
    }
}
