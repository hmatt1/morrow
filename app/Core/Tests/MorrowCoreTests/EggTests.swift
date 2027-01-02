// The egg that one taps until it opens (Eggs.swift): by itself, and with a finger in all ten countries, as in the app.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct EggsInHand {
    private let now: Second = 1_800_000_000, flat = MorrowBeasts.Ground { _, _ in 0 }, eye = V3(0, 1, 4)
    private func egg(seed: UInt32 = 7, taps: Int = 0) -> LiveEgg { var e = LiveEgg(Egg(MorrowBeasts.Body.samples.first { $0.id == "pip" }!), seed: seed); e.put(0, 0, heading: 0.6, flat); e.have((0..<taps).map { e.somewhere($0, eye) }); return e }
    private func high(_ e: LiveEgg) -> Double { Double(e.egg.shell.high) }
    private func live(_ e: inout LiveEgg, _ s: Double, _ each: (LiveEgg, [EggNote], Double) -> Void = { _, _, _ in }) { for i in 1...max(1, Int((s * 60).rounded())) { e.step(1 / 60, flat); let n = e.take(); each(e, n, Double(i) / 60) } }
    private func tap(_ e: inout LiveEgg, _ x: Double = 0.12, _ y: Double = 0.7) { e.tapped(from: V3(x, y * high(e), 0.1), eye: eye) }
    /// Where its top is: whatever it does, tipping, hopping, turning, one sees that here or at its side.
    private func corners(_ e: LiveEgg) -> [SIMD3<Double>] { let m = e.place; return [V3(0, high(e), 0), V3(0.2, 0.3, 0), V3(0, 0.3, 0.2)].map { m.at + m.turn($0) } }

    /// Every one of the twelve is heard and felt in the same moment, moves it within a tenth of a second, and leaves a crack where the finger was.
    @Test(arguments: [-0.15, 0.02, 0.15]) func everyTapDoesSomething(_ x: Double) {
        var e = egg(), louder: [Double] = []
        for n in 1...12 {
            let y = [0.7, 0.5, 0.35][n % 3], was = corners(e), ring = e.crack, s = e.tapped(from: V3(x, y * high(e), 0.1), eye: eye), heard = e.take(); #expect(heard.contains { $0.kind == .tap && $0.felt } && heard.contains { $0.kind == .crack }, "\(n)"); louder.append(heard.first { $0.kind == .crack }!.loud)
            #expect(e.cracks.count == n && e.crack >= ring); if n != LiveEgg.lifts { let m = e.place, p = m.at + m.turn(V3(sin(s.x) * ShellMesh.broad(s.y), s.y, cos(s.x) * ShellMesh.broad(s.y)) * high(e)); #expect(abs(p.x - x) < 0.06 && abs(p.y - y * high(e)) < 0.08, "\(n): tapped at \(x), cracked at \(p)") }
            live(&e, 0.1); let far = zip(was, corners(e)).map { length($0 - $1) }.max()!; #expect(far > 0.02, "\(n): it moved by \(far)"); live(&e, 0.5)
        }
        #expect(louder.last! > louder[0] * 2)
    }
    /// Within a tenth of a second it tips away from the finger, then rocks back to the other side, and comes to rest.
    @Test(arguments: [0, 5, 10], [-0.15, 0.15]) func itTipsAwayAndRocksBack(_ taps: Int, _ x: Double) {
        var e = egg(taps: taps); tap(&e, x); live(&e, 0.1); #expect(e.lean.x * x < 0 && hypot(e.lean.x, e.lean.z) > 0.08, "\(e.lean)"); var most = 0.0, other = 0.0; live(&e, 0.6) { e, _, _ in most = max(most, hypot(e.lean.x, e.lean.z)); other = max(other, e.lean.x * (x > 0 ? 1 : -1)) }; #expect(most > 0.14 && most <= 0.5201 && other > 0.04, "\(most) \(other)")
    }
    /// No tap is like the one before it.
    @Test func neverTheSame() { var e = egg(), l: Set<String> = []; for _ in 0..<11 { tap(&e); var a = 0.0, b = 0.0; live(&e, 0.35) { e, _, _ in a = max(a, hypot(e.lean.x, e.lean.z)); b = max(b, e.place.at.y) }; l.insert("\(Int(a * 200)) \(Int(b * 200))"); live(&e, 2) }; #expect(l.count >= 10, "\(l)") }
    /// However quick somebody is, each of them counts.
    @Test func quickOnes() { var e = egg(), heard = 0; for _ in 0..<12 { tap(&e); live(&e, 0.05) { _, l, _ in heard += l.filter { $0.kind == .tap }.count } }; #expect(e.cracks.count == 12 && heard == 12) }
    /// Left alone it wants to be tapped: it wiggles and knocks every few seconds, from the first moment on, and the phone on the table keeps still.
    @Test(arguments: [0, 6, 11]) func untouched(_ taps: Int) {
        for seed in [7, 8, 9] as [UInt32] { var e = egg(seed: seed, taps: taps), at: [Double] = [0], knocks = 0, most = 0.0; live(&e, 40) { e, l, t in if !l.isEmpty { at.append(t) }; knocks += l.filter { $0.kind == .knock }.count; #expect(l.allSatisfy { !$0.felt }); most = max(most, hypot(e.lean.x, e.lean.z)) }; #expect(zip(at, at.dropFirst()).allSatisfy { $1 - $0 < 5 } && knocks >= 8 && most > 0.04, "\(at) \(knocks) \(most)") }
    }
    /// Somebody knocks back within a second, if it isn't tapped again before that.
    @Test func somebodyAnswers() { for n in [0, 3, 6] { var e = egg(taps: n), first: Double?; tap(&e); live(&e, 1.4) { _, l, t in if first == nil, l.contains(where: { $0.kind == .knock && $0.felt }) { first = t } }; #expect(first.map { $0 > 0.3 && $0 < 1 } == true, "\(n): \(String(describing: first))") } }
    /// The seventh lifts a piece of its shell, the eighth knocks that off, and then somebody looks out, ducks at every tap, and comes up again.
    @Test func somebodyLooksOut() {
        var e = egg(taps: 6); #expect(e.parts.count == 1 && e.rows.hole.z == 0); tap(&e); live(&e, 0.5); #expect(e.parts.filter { $0.part == .shard(Shards.lid) }.count == 1 && e.rows.hole.z > 0.1 && e.rows.hole.w == 0); let hole = e.cracks[6]
        tap(&e); live(&e, 1.5); #expect(e.rows.hole.w > 0.95 && e.parts.count > 3); tap(&e, -0.1); live(&e, 0.12); #expect(e.rows.hole.w < 0.5); live(&e, 1.5); #expect(e.rows.hole.w > 0.95 && e.cracks[6] == hole && e.rows.hole.z > 0.13)
        // What has come off it lies on the ground.
        live(&e, 3); for p in e.parts.dropFirst() { #expect(abs(Double(p.rows.y.w)) < 0.35) }; var shut = 0; live(&e, 12) { e, _, _ in if e.rows.more.z > 0.5 { shut += 1 } }; #expect(shut > 10 && shut < 120, "it blinks: \(shut)")
    }
    /// It goes along with the finger, never so far that it falls, and swings out to the other side.
    @Test func itIsRocked() {
        var e = egg(taps: 4); let p = V3(0, 0.7 * high(e), 0.1); e.tapped(from: p, eye: eye); live(&e, 0.2); for i in 1...30 { e.rocked(to: p + V3(0.06 * Double(i), 0, 0)); live(&e, 1 / 60) }; live(&e, 0.6); #expect(e.lean.x > 0.4 && hypot(e.lean.x, e.lean.z) <= 0.5201 && e.cracks.count == 5, "\(e.lean)")
        e.letGo(); var other = 0.0, rolls = 0.0; live(&e, 1.2) { e, _, _ in other = min(other, e.lean.x); rolls = max(rolls, e.rolls) }; #expect(other < -0.15 && rolls > 0.3)
    }
    /// It stands on the ground however it leans, and doesn't sink into it.
    @Test func itStaysOnTheGround() {
        var e = egg(taps: 9); let p = V3(0, 0.5 * high(e), 0.1); e.tapped(from: p, eye: eye); e.rocked(to: p + V3(2, 1, 0))
        live(&e, 1.5) { e, _, _ in let m = e.place, low = e.egg.corners.map { m.at.y + m.x.y * Double($0.x) + m.y.y * Double($0.y) + m.z.y * Double($0.z) }.min()! / high(e); #expect(low > -0.12 && low < 0.3, "\(low)") }
    }
    /// It opens out of the movement of the last tap, and doesn't jump. As long as nobody knows who comes out it goes on shaking.
    @Test func itOpensWithoutAJump() {
        for x in [-0.15, 0.15] { var e = egg(taps: 11); live(&e, 1); tap(&e, x); live(&e, 1 / 60); var h = Hatching(e, toward: eye); h.step(1 / 60, head: nil, flat); let a = e.rows, b = h.parts[0].rows
            func top(_ r: EggRows) -> SIMD3<Float> { let y = Float(high(e)); return SIMD3(r.x[1] * y + r.x[3], r.y[1] * y + r.y[3], r.z[1] * y + r.z[3]) }; func foot(_ r: EggRows) -> SIMD3<Float> { SIMD3(r.x[3], r.y[3], r.z[3]) }
            let d = top(a) - top(b), f = foot(a) - foot(b); #expect(b.more.y == a.more.y && b.hole.z == a.hole.z); #expect(Double((d * d).sum().squareRoot()) < 0.16 * high(e) && Double((f * f).sum().squareRoot()) < 0.12 * high(e), "\(d) \(f)")
            h.waits = true; for _ in 0..<180 { h.step(1 / 60, head: nil, flat) }; #expect(h.moment == .cracks && h.parts[0].part == .whole); h.waits = false; for _ in 0..<3 { h.step(1 / 60, head: nil, flat) }; #expect(h.moment == .out && h.parts.filter { if case .shard = $0.part { true } else { false } }.count > 8) }
    }

    /// The game with a finger on it, and a life that is a second late, as in the app.
    private struct Play {
        var l: StandIn, s: Encounter, t = 0.0, asked: [Request] = [], felt: [Felt] = []
        init(_ l: StandIn, _ country: String = "wind", kept: Kept = Kept(), place: Bool = true) { self.l = l; var q = l.seen; if place { q.beings[0].place = Beginning.of(country).place }; self.country = country; self.place = place; s = Encounter(World(made[country] ?? Place.make(country)), q, kept: kept); s.grow(by: l); run(1); felt = [] }
        let country: String, place: Bool
        mutating func ask(_ r: [Request]) { asked += r; for r in r { l.ask(r) } }
        mutating func run(_ seconds: Double) { for _ in 0..<Int((seconds * 60).rounded()) { let was = Int(t); s.step(1 / 60); t += 1 / 60; felt += s.felt(); if Int(t) != was { l.live(until: l.seen.now + 1); var q = l.seen; if place { q.beings[0].place = Beginning.of(country).place }; s.tell(q); s.grow(by: l); ask(s.asks(now: l.seen.now)) } } }
        func middle(_ id: EntityID) -> (x: Double, y: Double) { let f = s.figure(of: id)!, p = s.seen(f.at + V3(0, f.tall * 0.55, 0)); return (p.x, p.y) }
        @discardableResult mutating func tap(_ id: EntityID = 1, _ dx: Double = 0.03) -> Bool { let p = middle(id), done = s.egg(.down(p.x + dx, p.y)); felt += s.felt(); if done { ask(s.asks(now: l.seen.now)) }; run(0.08); s.egg(.up); return done }
    }
    /// From an untouched egg to giving somebody a name, by taps alone, in every country: twelve of them, twice a second.
    @Test(arguments: ["wind"] + Countries.all.map(\.id)) func byTapsAlone(_ id: String) {
        var p = Play(StandIn(now: now, as: "egg"), id); let c = p.middle(1); #expect(p.s.under(c.x, c.y) == .egg(1) && p.s.chapter == .egg(0)); let sky = p.s.egg(.down(0.5, 0.03)); #expect(!sky)
        for n in 1...12 { let was = p.s.hears.egg.count; p.felt = []; let done = p.tap(1, n % 2 == 0 ? 0.05 : -0.05); #expect(done, "\(id) \(n)"); #expect(p.felt.contains { if case .egg(let e) = $0 { e.kind == .tap } else { false } } && p.s.hears.egg.count > was); if n < 12 { #expect(p.s.chapter == .egg(n)) }; p.run(0.42) }
        if case .hatching = p.s.chapter {} else { Issue.record("\(id): \(p.s.chapter)") }; p.felt = []; p.run(2); #expect(p.felt.contains { if case .egg(let e) = $0 { e.kind == .breaks } else { false } } && p.s.figure!.out, "\(id): nobody is out two seconds after the last tap")
        p.run(4); #expect(p.s.chapter == .there && p.s.offers() == [.nameIt] && p.s.buttons().contains { $0.what == .word(.nameIt) }, "\(id): \(p.s.chapter)"); #expect(abs(p.asked.compactMap(\.howWell).reduce(0, +) - 1) < 1e-9 && p.asked.allSatisfy { $0.act == .tapEgg }); p.s.met(); #expect(p.s.chapter == .living && p.s.kept.cracks.isEmpty && p.s.kept.awaited.isEmpty)
    }
    /// As quickly as one can, all twelve within a second and a half: life is told of every one, and it opens as soon.
    @Test func allAtOnce() { var p = Play(StandIn(now: now, as: "egg")); for _ in 0..<12 { p.tap(); p.run(0.04) }; if case .hatching = p.s.chapter {} else { Issue.record("\(p.s.chapter)") }; p.run(3); #expect(p.s.figure!.out && abs(p.asked.compactMap(\.howWell).reduce(0, +) - 1) < 1e-9 && p.asked.count < 6, "\(p.asked.map(\.howWell))") }
    /// By a word, as with VoiceOver, it is the same.
    @Test func byWords() { var p = Play(StandIn(now: now, as: "egg")); #expect(p.s.offers() == [.knock]); for _ in 0..<12 { p.ask(p.s.act(.knock, now: p.l.seen.now)); p.run(0.5) }; p.run(6); #expect(p.s.chapter == .there) }
    /// What is cracked stays cracked, each crack where it was, also if the app is closed before life has heard of it.
    @Test func closedInBetween() throws {
        var p = Play(StandIn(now: now, as: "egg")); for i in 0..<5 { p.tap(1, [0.05, -0.04, 0.02][i % 3]); p.run(0.3) }; let before = p.s.figure!.egg!.cracks, kept = try JSONDecoder().decode(Kept.self, from: JSONEncoder().encode(p.s.kept)); #expect(before.count == 5)
        // Life has gone on from a save in which it knew of none of that.
        var q = Play(StandIn(now: now, as: "egg"), kept: kept); #expect(q.s.figure!.egg!.cracks == before && q.s.chapter == .egg(5)); q.run(2); #expect(abs((q.asked.first?.howWell ?? 0) - 5.0 / 12) < 1e-9); for _ in 0..<7 { q.tap(); q.run(0.3) }; q.run(6); #expect(q.s.chapter == .there)
        #expect(try JSONDecoder().decode(Kept.self, from: Data("{}".utf8)).cracks.isEmpty)
    }
    /// Closed right after the last tap, whether life has heard of that or not: it opens as one looks again. One that hatched while nobody looked on needs one more.
    @Test(arguments: [false, true]) func closedAtTheLast(_ lifeKnows: Bool) { var p = Play(StandIn(now: now, as: "egg")); for _ in 0..<12 { p.tap(); p.run(0.1) }; if lifeKnows { p.l.live(until: p.l.seen.now + 2) }; var q = Play(lifeKnows ? p.l : StandIn(now: now, as: "egg"), kept: p.s.kept); q.run(6); #expect(q.s.chapter == .there, "\(q.s.chapter)") }
    @Test func hatchedUnseen() { var kept = Kept(); kept.awaited = [1]; var p = Play(StandIn(now: now, as: "hatched"), kept: kept); #expect(p.s.chapter == .egg(11)); p.run(3); #expect(p.s.chapter == .egg(11)); p.tap(); p.run(5); #expect(p.s.chapter == .there) }
    /// A friend's egg, beside somebody who lives there: it is tapped as any other, all is about it until whoever comes out has a name, and then about the first one again.
    @Test func aFriendsEgg() {
        var l = StandIn(now: now, as: "known"); l.adds(Being(id: 9, name: nil, stage: "LifeStage_FreshEgg", hatched: nil, place: "PlaceKind_Clearing", states: ["State_Incubation": 0])); var p = Play(l, place: false); #expect(p.s.who?.id == 1 && p.s.figure(of: 9)?.holdsEgg == true); let c = p.middle(9), far = length(p.s.world.eye.at - p.s.figure(of: 9)!.at); #expect(p.s.under(c.x, c.y) == .egg(9), "\(p.s.under(c.x, c.y)) at \(c)")
        for _ in 0..<12 { let done = p.tap(9, 0); #expect(done); p.run(0.4) }; #expect(length(p.s.world.eye.at - p.s.figure(of: 9)!.at) < far * 0.8, "one looks at it from nearer"); #expect(p.s.who?.id == 9 && p.asked.filter { $0.act == .tapEgg }.allSatisfy { $0.other == 9 }); p.run(6); #expect(p.s.chapter == .there && p.s.figure!.out); p.s.met(); #expect(p.s.who?.id == 1 && p.s.chapter == .living); p.run(2); #expect(p.s.figure(of: 9)?.out == true && p.s.parts.count >= 2)
    }
    /// It is heard, over every country and with any headphones, it never crackles, and afterwards there is the country alone again, to the last digit.
    @Test(arguments: [8000.0, 24000, 48000], ["wind", "snow", "rain"]) func oneHearsIt(_ rate: Double, _ id: String) {
        let n = Int(rate / 100); var a = Soundscape(rate: rate), b = a, l = [Float](repeating: 0, count: n), r = l, x = l, y = l; a.hearing.place = Soundscape.place(id); b.hearing = a.hearing
        func rms(_ loops: Int) -> (Double, Float) { var s = 0.0, most: Float = 0; for _ in 0..<loops { a.render(&l, &r, n); b.render(&x, &y, n); for i in 0..<n { let d = Double(l[i] - x[i]); s += d * d; most = max(most, abs(l[i]), abs(r[i])); #expect(l[i].isFinite && r[i].isFinite) } }; return ((s / Double(loops * n)).squareRoot(), most) }
        #expect(rms(150).0 == 0); var loud: [EggNote.Kind: Double] = [:]
        for k in [EggNote.Kind.tap, .crack, .knock, .stir, .breaks, .straw] { a.hearing.egg.add(EggNote(kind: k, loud: 1, high: 1, felt: true)); let (v, most) = rms(40); loud[k] = v; #expect(v > 0.0008 && most < 0.6, "\(k) \(v) \(most)"); #expect(rms(20).0 == 0, "\(k) doesn't end") }; #expect(loud[.breaks]! > loud[.crack]! * 1.5 && loud[.tap]! > loud[.stir]! * 0.8, "\(loud)")
        a.hearing.egg.rolls = 1; let (v, most) = rms(50); #expect(v > 0.001 && most < 0.6, "\(v)"); a.hearing.egg.rolls = 0; _ = rms(60); #expect(rms(10).0 == 0); for _ in 0..<30 { a.hearing.egg.add(EggNote(kind: .knock, loud: 1, high: 1.2, felt: true)) }; #expect(rms(30).1 < 0.95)
    }
}
