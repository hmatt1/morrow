// What one hears in each country (Sounds/). Numbers say that nothing crackles, that it goes by hour and wind, and that each country has its own. Whether it is
// beautiful they don't say.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct Soundscapes {
    private static let ids = Recipe.all.map(\.id)
    private struct Taken { var all = 0.0, most = 0.0, step = 0.0, high = 0.0, samples: [Float] = [] }
    /// some seconds of it, after two that don't count. high: how much of it lies above some 2 kHz.
    private func take(_ id: String, _ seconds: Int = 4, _ set: (Double, inout Hearing) -> Void = { _, _ in }) -> Taken {
        let rate = 24000, n = 240; var s = Soundscape(rate: Double(rate)), l = [Float](repeating: 0, count: n), r = l, o = Taken(), last = 0.0, low = 0.0; s.hearing.place = Soundscape.place(id)
        for i in 0..<((seconds + 3) * rate / n) { let t = Double(i * n) / Double(rate) - 3; set(t, &s.hearing); s.render(&l, &r, n); for k in 0..<n { let v = Double(l[k]); if !v.isFinite || !r[k].isFinite { o.most = .infinity }; o.most = max(o.most, abs(v), abs(Double(r[k]))); o.step = max(o.step, abs(v - last)); last = v; low += (v - low) * 0.42; if t >= 0 { o.all += v * v; o.high += (v - low) * (v - low); o.samples.append(l[k]) } } }
        o.high = (o.high / max(o.all, 1e-12)).squareRoot(); o.all = (o.all / Double(seconds * rate)).squareRoot(); return o
    }

    /// Wind country is as it was, and so is any country that nobody has written a list for.
    @Test func windIsTheWind() {
        #expect(Soundscape.place("wind") == 0 && Soundscape.place("nowhere") == 0 && Set(Self.ids.map(Soundscape.place)).count == 9); var b = Bed(rate: 24000), s = Soundscape(rate: 24000); let n = 24000; var l = [Float](repeating: 0, count: n), r = l, x = l, y = l
        for _ in 0..<2 { b.render(&l, &r, n); s.render(&x, &y, n); #expect(l == x && r == y) }
    }
    /// There is something to hear, never louder than a gust in the grass, and nothing at all when it is off.
    @Test(arguments: ids) func nothingCrackles(_ id: String) {
        for light in [1.0, 0] { let q = take(id) { _, h in h.air.light = light; h.air.wind = 0.2 }; #expect(q.all > 0.003 && q.all < 0.03 && q.most < 0.3 && q.step < 0.25, "\(id) \(q.all) \(q.most) \(q.step)") }
        let most = take(id, 6) { t, h in h.air.wind = 1.3; h.air.grass = 1; h.own.much = 1; h.own.level = 1; h.own.count = Int(max(0, t)); h.own.who = Int(max(0, t)) % 3 }; #expect(most.most < 0.8 && most.step < 0.6 && most.all < 0.16, "\(id) \(most.all) \(most.most) \(most.step)")
        #expect(take(id, 1) { _, h in h.air.loud = 0 }.most < 1e-4)
    }
    /// Headphones may want fewer samples a second, and a filter that is set too high for them would run away. Wind country's own sound as well.
    @Test(arguments: [8000.0, 11025, 16000, 22050, 24000, 32000, 44100, 48000]) func forAnyHeadphones(_ rate: Double) {
        let n = Int(rate / 50); var l = [Float](repeating: 0, count: n), r = l
        for id in ["wind"] + Self.ids { var s = Soundscape(rate: rate), most: Float = 0; s.hearing.place = Soundscape.place(id); s.hearing.air.wind = 1.3; s.hearing.air.grass = 1; s.hearing.own = Own(much: 1, level: 1); for _ in 0..<150 { s.render(&l, &r, n); for v in l { most = max(most, v.isFinite ? abs(v) : 99) } }; #expect(most > 0.02 && most < 0.8, "\(id) \(most)") }
    }
    /// The same wind as in the grass, and steps where somebody goes.
    @Test(arguments: ids) func itGoesByTheWind(_ id: String) { let calm = take(id) { _, h in h.air.wind = 0.1 }, gust = take(id) { _, h in h.air.wind = 1.1 }, walks = take(id) { _, h in h.air.wind = 0.1; h.air.grass = 1 }; #expect(gust.all > calm.all * 1.25, "\(id) \(calm.all) \(gust.all)"); #expect(walks.all > calm.all * 1.02, "\(id) \(calm.all) \(walks.all)") }
    /// At night crickets, which are higher than anything there is by day.
    @Test func nights() { let day = take("marsh", 8) { _, h in h.air.light = 1 }, night = take("marsh", 8) { _, h in h.air.light = 0 }; #expect(night.high > day.high * 1.3, "\(day.high) \(night.high)") }
    /// What happens there is heard: rain drums, the sea comes, warmth hums, a call goes across.
    @Test func whatHappens() {
        for id in ["rain", "bones", "heath"] { let no = take(id), yes = take(id) { _, h in h.own.much = 1 }; #expect(yes.all > no.all * 1.4, "\(id) \(no.all) \(yes.all)") }; let out = take("tide", 10) { _, h in h.own.level = 0 }, near = take("tide", 10) { _, h in h.own.level = 1 }; #expect(near.all > out.all * 1.25, "\(out.all) \(near.all)")
        let still = take("canyon"), calls = take("canyon") { t, h in h.own.count = t > 0.5 ? 1 : 0 }; #expect(calls.most > still.most * 1.3, "\(still.most) \(calls.most)"); let bright = take("high"), cloud = take("high") { _, h in h.own.much = 1 }; #expect(cloud.high < bright.high * 0.8, "\(bright.high) \(cloud.high)")
        // Who was called before one came isn't heard once more.
        let before = take("canyon") { _, h in h.own.count = 12 }; #expect(before.most < calls.most / 1.2)
    }
    /// From one to another it goes through silence, without a jump.
    @Test func fromOneToAnother() {
        let q = take("marsh", 9) { t, h in h.place = Soundscape.place(t < 2 ? "marsh" : t < 5 ? "heath" : "wind") }, at = Int(3.45 * 24000); #expect(q.step < 0.2 && q.samples[at..<(at + 1200)].allSatisfy { abs($0) < 0.004 }); #expect(q.samples.suffix(24000).contains { abs($0) > 0.01 })
    }
    /// What the countries here say of themselves.
    @Test func whatTheySay() {
        let p = made["canyon"]!; var c = p.setting!.scenery as! Canyon; let a = around(p) { $0.hour = 0; $0.at = V3(-0.2, 0.4, -0.3); $0.size = 0.7; $0.eye.look(from: V3(0.5, 1.6, 6), to: $0.at) }; c.happen(at: a.at, way: nil, a); #expect(c.sounds.count == 0); live(&c, 2, a); #expect(c.sounds == Own(count: 2, who: 0)); live(&c, 2, a); #expect(c.sounds.count == 4 && c.sounds.who == 1); live(&c, 7, a); #expect(c.sounds.who == 2 && c.sounds.much == 1)
        for id in ["marsh", "heath", "high", "bones"] { let p = made[id]!; var s = p.setting!.scenery; let a = around(p) { $0.hour = 1; $0.at = V3(0.3, 0.4, -0.4); $0.size = 0.7; $0.eye.look(from: V3(0.5, 1.6, 6), to: $0.at) }; func much() -> Double { (s as! any Sounding).sounds.much }; #expect(much() < 0.01, "\(id)"); s.happen(at: a.at, way: nil, a); var most = 0.0; for _ in 0..<480 { s.step(a); most = max(most, much()) }; #expect(most > 0.5 && most <= 1, "\(id) \(most)") }
    }
}
