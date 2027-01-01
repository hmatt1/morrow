// The egg that one taps, rocks and holds (Eggs.swift): by itself, and with a finger in all ten countries.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct EggsInHand {
    private let now: Second = 1_800_000_000, flat = MorrowBeasts.Ground { _, _ in 0 }, eye = V3(0, 1, 4)
    private func egg(_ far: Double, seed: UInt32 = 7) -> LiveEgg { var e = LiveEgg(Egg(MorrowBeasts.Body.samples.first { $0.id == "pip" }!), seed: seed); e.far = far; e.put(0, 0, heading: 0.6, flat); return e }
    private func high(_ e: LiveEgg) -> Double { Double(e.egg.shell.high) }
    private func live(_ e: inout LiveEgg, _ s: Double, _ each: (LiveEgg, [EggNote], Double) -> Void = { _, _, _ in }) { for i in 1...max(1, Int((s * 60).rounded())) { e.step(1 / 60, flat); let n = e.take(); each(e, n, Double(i) / 60) } }
    private func tap(_ e: inout LiveEgg, _ x: Double = 0.12) { e.tapped(from: V3(x, 0.7 * high(e), 0.1), eye: eye); live(&e, 0.08); e.letGo() }
    private func much(_ e: LiveEgg) -> Double { hypot(e.lean.x, e.lean.z) }

    /// Within a tenth of a second one sees it go, away from the finger, two to three times as far as it did. Then it rocks back to the other side, and comes to rest.
    @Test(arguments: [0.1, 0.5, 1.0], [-0.15, 0.15]) func itTipsAwayAndRocksBack(_ far: Double, _ x: Double) {
        var e = egg(far); e.tapped(from: V3(x, 0.7 * high(e), 0.1), eye: eye); #expect(e.take().map(\.kind) == [.tap]); live(&e, 0.1); #expect(e.lean.x * x < 0 && much(e) > 0.14, "\(e.lean)")
        e.letGo(); var most = 0.0, other = 0.0; live(&e, 0.5) { e, _, _ in most = max(most, much(e)); other = max(other, e.lean.x * (x > 0 ? 1 : -1)) }; #expect(most > 0.2 && most < 0.45 && other > 0.08, "\(most) \(other)")
        live(&e, 3.5); #expect(much(e) < 0.12)
    }
    /// The further it has come the sooner somebody answers, the louder, and the more often. Somebody who has only just come knocks once.
    @Test func somebodyAnswers() {
        func answers(_ far: Double, taps: Int = 1, seed: UInt32) -> [(Double, EggNote)] { var e = egg(far, seed: seed), l: [(Double, EggNote)] = []; live(&e, 1); for i in 0..<taps { tap(&e); if i < taps - 1 { live(&e, 0.2) } }; live(&e, 2.6) { _, n, t in l += n.filter { $0.kind == .knock }.map { (t, $0) } }; return l }
        let seeds = (1...24).map { UInt32($0) }, fresh = seeds.map { answers(0.1, seed: $0) }, ripe = seeds.map { answers(0.95, seed: $0) }
        #expect(fresh.allSatisfy { $0.count == 1 && $0[0].0 > 0.85 } && ripe.allSatisfy { (1...3).contains($0.count) && $0[0].0 < 0.6 }); #expect(Set(ripe.map(\.count)) == [1, 2, 3] && ripe.filter { $0.count == 2 }.count > 8)
        #expect(ripe.flatMap { $0 }.map(\.1.loud).min()! > fresh.flatMap { $0 }.map(\.1.loud).max()! * 1.5 && ripe[0][0].1.high > fresh[0][0].1.high); #expect(answers(0.95, taps: 4, seed: 3).count == 4 && answers(0.95, taps: 6, seed: 3).count == 4)
        #expect(Set(ripe.map { Int($0[0].0 * 1000) }).count > 3, "always the same")
    }
    /// No tap is like the one before it.
    @Test func neverTheSame() { var e = egg(0.7), l: Set<Int> = []; for _ in 0..<8 { tap(&e); var most = 0.0; live(&e, 0.3) { e, _, _ in most = max(most, much(e)) }; l.insert(Int(most * 1000)); live(&e, 9) }; #expect(l.count >= 7, "\(l)") }
    /// Whoever taps without end hears nothing for ten seconds, and then one knock.
    @Test func itHasEnough() { var e = egg(1), n: [Double] = []; for _ in 0..<12 { tap(&e); live(&e, 0.12) }; live(&e, 12) { _, l, t in n += l.filter { $0.kind == .knock }.map { _ in t } }; #expect(n.count == 1 && n[0] > 9 && n[0] < 10.5, "\(n)") }
    /// It goes along with the finger, never so far that it falls, swings out to the other side, and somebody slides along, a little late. Nobody knocks then.
    @Test func itIsRocked() {
        var e = egg(0.6); let p = V3(0, 0.7 * high(e), 0.1); e.tapped(from: p, eye: eye); live(&e, 0.2); for i in 1...30 { e.rocked(to: p + V3(0.06 * Double(i), 0, 0)); live(&e, 1 / 60) }; live(&e, 0.6)
        #expect(e.lean.x > 0.4 && much(e) <= 0.5201, "\(e.lean)"); e.letGo(); var other = 0.0, slid: [Double] = [], knocks = 0, rolls = 0.0; live(&e, 1.2) { e, n, t in other = min(other, e.lean.x); rolls = max(rolls, e.rolls); slid += n.filter { $0.kind == .stir && $0.felt }.map { _ in t }; knocks += n.filter { $0.kind == .knock }.count }
        #expect(other < -0.15 && rolls > 0.3 && knocks == 0 && !slid.isEmpty && abs(slid[0] - 0.27) < 0.05, "\(other) \(rolls) \(slid)")
    }
    /// Held it gets light, and one feels a heart, quicker the further it has come. Let go of, it gets dark again, and is quiet.
    @Test func aHeart() {
        func beats(_ far: Double) -> Int { var e = egg(far), n = 0; e.held = true; live(&e, 3); #expect(e.light > 0.9); live(&e, 20) { _, l, _ in n += l.filter { $0.kind == .beat && $0.felt }.count }; e.held = false; live(&e, 3); #expect(e.light < 0.01); live(&e, 5) { _, l, _ in #expect(l.allSatisfy { !$0.felt && $0.kind != .beat }) }; return n }
        let a = beats(0.05), b = beats(0.5), c = beats(1); #expect((30...40).contains(a) && b > a + 12 && c > b + 12 && c < 84, "\(a) \(b) \(c)")
    }
    /// A finger that rests on it holds it, and that isn't a tap.
    @Test func restingIsHolding() { var e = egg(0.8), n = 0; e.tapped(from: V3(0.1, 0.3, 0.1), eye: eye); live(&e, 1.5); #expect(e.light > 0.5); e.letGo(); live(&e, 1.2) { _, l, _ in n += l.filter { $0.kind == .knock }.count }; #expect(n == 0) }
    /// From the egg alone one sees how far it has come: its crack, how often and how much it stirs, and whoever is in there.
    @Test func oneSeesHowFar() {
        func stirs(_ far: Double) -> (Int, Double) { var e = egg(far), n = 0, most = 0.0; live(&e, 60) { e, l, _ in n += l.filter { $0.kind == .stir }.count; most = max(most, much(e)) }; return (n, most) }
        let a = stirs(0.1), b = stirs(0.6), c = stirs(0.95); #expect(a.0 < b.0 && b.0 < c.0 && a.1 < b.1 && b.1 < c.1 && a.1 < 0.03 && c.1 > 0.07, "\(a) \(b) \(c)"); #expect(egg(0.4).crack == 0 && egg(0.75).crack > 0.2 && egg(0.95).crack > 0.55)
        var e = egg(1); e.ready = true; var k = 0; live(&e, 20) { _, l, _ in k += l.filter { $0.kind == .knock && !$0.felt }.count }; #expect(k > 8) // it knocks by itself, and the phone on the table keeps still
    }
    /// It stands on the ground however it leans, and doesn't sink into it.
    @Test func itStaysOnTheGround() {
        var e = egg(0.9); let p = V3(0, 0.5 * high(e), 0.1); e.tapped(from: p, eye: eye); e.rocked(to: p + V3(2, 1, 0))
        live(&e, 1.5) { e, _, _ in let m = e.place, low = e.egg.corners.map { m.at.y + m.x.y * Double($0.x) + m.y.y * Double($0.y) + m.z.y * Double($0.z) }.min()! / high(e); #expect(low > -0.09 && low < 0.03, "\(low) at \(much(e))") }
    }
    /// Somebody who knocked back sees it open out of the movement of that knock, and not jump.
    @Test func itOpensWithoutAJump() {
        for x in [-0.15, 0.15] { var e = egg(1); e.ready = true; live(&e, 1); e.tapped(from: V3(x, 0.4, 0.1), eye: eye); live(&e, 0.09); e.letGo(); var h = Hatching(e, toward: eye); h.step(1 / 60, head: nil, flat); let a = e.rows, b = h.parts[0].rows
            func top(_ r: EggRows) -> SIMD3<Float> { let y = Float(high(e)); return SIMD3(r.x[1] * y + r.x[3], r.y[1] * y + r.y[3], r.z[1] * y + r.z[3]) }; func foot(_ r: EggRows) -> SIMD3<Float> { SIMD3(r.x[3], r.y[3], r.z[3]) }
            let d = top(a) - top(b), f = foot(a) - foot(b); #expect(a.more == b.more || abs(a.more.y - b.more.y) < 0.1); #expect(Double((d * d).sum().squareRoot()) < 0.12 * high(e) && Double((f * f).sum().squareRoot()) < 0.1 * high(e), "\(d) \(f)") }
    }

    private func game(_ id: String, _ what: String = "egg", hour: Double = 0, far: Double? = 0.7) -> Encounter { let l = StandIn(now: now, as: what); var s = l.seen; s.beings[0].place = Beginning.of(id).place; if let far { s.beings[0].states["State_Incubation"] = far }; var e = Encounter(World(made[id] ?? Place.make(id), hour: hour), s); e.grow(by: l); return e }
    private func live(_ e: inout Encounter, _ seconds: Double) { for _ in 0..<Int(seconds * 60) { e.step(1 / 60) } }
    private func middle(_ e: Encounter) -> (Double, Double) { let f = e.figure!, p = e.seen(f.at + V3(0, f.tall * 0.55, 0)); return (p.x, p.y) }
    /// A finger on the picture, in every country: it tips away to the other side, somebody answers, and hand and loudspeaker hear of it.
    @Test(arguments: ["wind"] + Countries.all.map(\.id)) func aFingerInEveryCountry(_ id: String) {
        var e = game(id); live(&e, 3); _ = e.felt(); let (x, y) = middle(e), was = e.hears.egg.count; #expect(!e.egg(.down(0.5, 0.05)) && e.egg(.down(x + 0.05, y)))
        guard case .egg(let n)? = e.felt().first else { Issue.record("nothing felt at once"); return }; #expect(n.kind == .tap && e.hears.egg.count == was + 1); live(&e, 0.1); let r = e.world.eye.right, l = e.figure!.egg!.lean; #expect(l.x * r.x + l.z * r.z < -0.08, "\(id): \(l)")
        e.egg(.up); live(&e, 1.6); #expect(e.felt().contains { if case .egg(let n) = $0 { n.kind == .knock } else { false } })
        // Pulled to the right it leans there, and held it gets light.
        e.egg(.down(x, y)); for i in 1...20 { e.egg(.moved(x + 0.012 * Double(i), y)); e.step(1 / 60) }; live(&e, 0.5); let w = e.figure!.egg!.lean; #expect(w.x * r.x + w.z * r.z > 0.3, "\(id): \(w)"); #expect(e.figure!.egg!.light > 0.4); e.egg(.up)
    }
    /// What life says of it is what one sees, and what it means to life stays as it was.
    @Test func byWhatLifeSays() {
        for f in [0.2, 0.9] { var e = game("wind", far: f); live(&e, 0.1); #expect(e.figure!.egg!.far == f && !e.figure!.egg!.ready) }; var e = game("wind", "ripe", far: nil); live(&e, 0.1); #expect(e.figure!.egg!.ready && e.figure!.egg!.far == 1)
        e = game("wind"); live(&e, 1); let (x, y) = middle(e); e.egg(.down(x, y)); #expect(e.chapter == .egg(.found)); #expect(e.act(.touch, now: now).map(\.act) == [.warmEgg]); live(&e, 2); #expect(e.figure!.egg!.held && e.figure!.egg!.light > 0.9); e.egg(.up); #expect(e.act(.letGo, now: now).map(\.kind) == [.stop]); live(&e, 2); #expect(!e.figure!.egg!.held && e.figure!.egg!.light < 0.05)
        e = { let l = StandIn(now: now, as: "known"); var e = Encounter(World(wind), l.seen); e.grow(by: l); return e }(); live(&e, 1); let p = middle(e); #expect(!e.egg(.down(p.0, p.1)) && !e.egg(.up)) // nobody who has hatched is an egg
    }
    /// It is heard, over every country and with any headphones, it never crackles, and afterwards there is the country alone again, to the last digit.
    @Test(arguments: [8000.0, 24000, 48000], ["wind", "snow", "rain"]) func oneHearsIt(_ rate: Double, _ id: String) {
        let n = Int(rate / 100); var a = Soundscape(rate: rate), b = a, l = [Float](repeating: 0, count: n), r = l, x = l, y = l; a.hearing.place = Soundscape.place(id); b.hearing = a.hearing
        func rms(_ loops: Int) -> (Double, Float) { var s = 0.0, most: Float = 0; for _ in 0..<loops { a.render(&l, &r, n); b.render(&x, &y, n); for i in 0..<n { let d = Double(l[i] - x[i]); s += d * d; most = max(most, abs(l[i]), abs(r[i])); #expect(l[i].isFinite && r[i].isFinite) } }; return ((s / Double(loops * n)).squareRoot(), most) }
        #expect(rms(150).0 == 0); var loud: [EggNote.Kind: Double] = [:]
        for k in [EggNote.Kind.tap, .knock, .stir, .beat] { a.hearing.egg.add(EggNote(kind: k, loud: 1, high: 1, felt: true)); let (v, most) = rms(40); loud[k] = v; #expect(v > 0.0008 && most < 0.6, "\(k) \(v) \(most)"); #expect(rms(20).0 == 0, "\(k) doesn't end") }; #expect(loud[.knock]! > loud[.beat]! && loud[.tap]! > loud[.stir]! * 0.8, "\(loud)")
        a.hearing.egg.rolls = 1; let (v, most) = rms(50); #expect(v > 0.001 && most < 0.6, "\(v)"); a.hearing.egg.rolls = 0; _ = rms(60); #expect(rms(10).0 == 0); for _ in 0..<30 { a.hearing.egg.add(EggNote(kind: .knock, loud: 1, high: 1.2, felt: true)) }; #expect(rms(30).1 < 0.95)
    }
}
