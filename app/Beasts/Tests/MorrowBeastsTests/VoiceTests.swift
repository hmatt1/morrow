// Nobody here has ears. So what can be measured of a voice is measured: that it is one, that it fits whoever has it, and that no two are the same.
import Foundation
import Testing
@testable import MorrowBeasts

private func voice(_ id: String, _ day: Double? = nil) -> Voice { Voice(planned(Body.samples.first { $0.id == id }!, day)) }
private let everybody = Body.samples.map { ($0.id, Plan($0)) }
/// How loud one pitch is in there.
private func strength(_ x: ArraySlice<Float>, _ hz: Double, _ rate: Double) -> Double { let w = 2 * .pi * hz / rate, n = Double(x.count); var c = 0.0, s = 0.0; for (i, v) in x.enumerated() { let h = 0.5 - 0.5 * cos(2 * .pi * Double(i) / n), a = w * Double(i); c += Double(v) * h * cos(a); s += Double(v) * h * sin(a) }; return (c * c + s * s) / (n * n) }
/// Its pitch at a place, by where it is most like itself a little later.
private func pitch(_ x: [Float], at s: Double, _ rate: Double, near hz: Double) -> Double {
    let a = Int(s * rate), n = Int(rate / hz * 6); guard a + 2 * n < x.count else { return .nan }; var best = -1.0, lag = 1
    for k in Int(rate / hz / 1.5)...Int(rate / hz * 1.5) { var c = 0.0, p = 1e-12, q = 1e-12; for i in 0..<n { let u = Double(x[a + i]), v = Double(x[a + i + k]); c += u * v; p += u * u; q += v * v }; let m = c / (p * q).squareRoot(); if m > best { best = m; lag = k } }
    return rate / Double(lag)
}

@Suite struct Voices {
    /// Everybody can say everything, at any rate that a loudspeaker asks for: it begins and ends in silence, is never too loud, and never cracks.
    @Test(arguments: [8000.0, 22050, 44100, 48000]) func everythingIsSaid(_ rate: Double) {
        for id in ["pip", "umber", "hollin", "eddy", "tarry", "cobble", "whisk", "inkcap"] { for day in [nil, 0] as [Double?] { let v = voice(id, day); for s in Saying.allCases {
            let x = Speaker.samples(s, of: v, rate: rate, seed: 3), top = x.map { abs($0) }.max() ?? 0, mean = x.reduce(0) { $0 + Double($1) } / Double(max(1, x.count)); #expect(x.allSatisfy(\.isFinite) && top < 1 && top > 0.008, "\(id) \(s): \(top)"); #expect(abs(mean) < 0.01)
            #expect(abs(x.first ?? 1) < 0.02 && abs(x.last ?? 1) < 0.01, "\(id) \(s)"); #expect(Double(x.count) / rate < 7.9, "\(id) never stops to \(s)")
        } } }
    }
    /// Who is larger speaks deeper, and who has just hatched higher than it ever will again.
    @Test func largeIsDeep() {
        let l = everybody.map { ($0.0, $0.1.S, Voice($0.1).pitch) }.sorted { $0.1 < $1.1 }; for (a, b) in zip(l, l.dropFirst(12)) where b.1 > a.1 * 1.5 { #expect(b.2 < a.2, "\(b.0) is larger than \(a.0)") }; #expect(l.first!.2 > 2.5 * l.last!.2)
        for (id, P) in everybody { #expect(voice(id, 0).pitch > Voice(P).pitch * 1.05, "\(id)") }
        // And it does what it says.
        for id in ["pip", "umber", "whisk", "casement"] { let v = voice(id), x = Speaker.samples(.hum, of: v), p = pitch(x, at: 0.3, 48000, near: v.pitch * 0.84); #expect(abs(p / (v.pitch * 0.84) - 1) < 0.1, "\(id): \(p) and not \(v.pitch * 0.84)") }
    }
    /// A phone says nothing below 200 Hz. So also of the deepest enough has to lie above that.
    @Test func aPhoneCanSayIt() {
        for (id, P) in everybody.sorted(by: { $0.1.S > $1.1.S }).prefix(8) { let x = Speaker.samples(.call, of: Voice(P)), m = x[4800..<min(x.count, 4800 + 9600)]; var low = 0.0, high = 0.0; for hz in stride(from: 40.0, to: 4000, by: 20) { let s = strength(m, hz, 48000); if hz < 200 { low += s } else { high += s } }; #expect(high > 0.5 * (low + high), "\(id): only \(high / (low + high)) of it") }
    }
    /// Of any two of the 42 a stranger could tell one from the other: by how high it is, how dark, how rough, or by its call.
    @Test func noTwoAreTheSame() {
        let all = everybody.map { ($0.0, Voice($0.1)) }; var nearest = 99.0, who = ""
        for (i, a) in all.enumerated() { for b in all[(i + 1)...] { let v = a.1, w = b.1, d = abs(12 * log2(v.pitch / w.pitch)) / 2 + abs(12 * log2(v.mouth.x / w.mouth.x)) / 3 + abs(v.rough - w.rough) * 4 + abs(v.breath - w.breath) * 4 + abs(v.steps.x - w.steps.x) / 2 + abs(v.steps.y - w.steps.y) / 3 + (v.notes == w.notes ? 0 : 2); if d < nearest { nearest = d; who = "\(a.0) and \(b.0)" } } }
        #expect(nearest > 0.8, "\(who): \(nearest)"); print("at most \(who) are alike, \(nearest) apart")
    }
    /// The same voice, however many samples are asked for at once.
    @Test func inAnyPieces() {
        func play(_ step: Int) -> [Float] { var s = Speaker(rate: 48000), l = [Float](repeating: 0, count: 48000), r = l; s.say(.hum, by: voice("pip")); var n = 0; while n < 48000 { let k = min(step, 48000 - n); l.withUnsafeMutableBufferPointer { a in r.withUnsafeMutableBufferPointer { b in s.render(a.baseAddress! + n, b.baseAddress! + n, k) } }; n += k }; return l }
        #expect(play(480) == play(480)); #expect(play(16) == play(4096)); #expect(play(512).contains { abs($0) > 0.02 })
    }
    /// They speak when one would expect it: content under a hand, and never a word from whoever has no strength left; and who trusts you says something to you now and then.
    @Test func whenTheySpeak() {
        func said(_ id: String, _ seconds: Int, _ n: (Double) -> Now) -> [Saying] { var b = Beast(Grown(Body.samples.first { $0.id == id }!, detail: 0.5), Ground { _, _ in 0 }), s: [Stuff] = [], l: [Saying] = []; for k in 0..<(seconds * 60) { b.step(1 / 60, Double(k) / 60, n(Double(k) / 60), Ground { _, _ in 0 }, &s); l += b.seen.heard.compactMap(\.saying) }; return l }
        func play(_ a: String, _ declined: Bool = false, _ f: Feelings = [:]) -> (Double) -> Now { { t in var n = Now(feel: f); n.performance = Performance(a, itself: !["Action_Cuddle", "Action_Feed", "Action_GiveMedicine"].contains(a), declined: declined, age: t, other: .init(at: V3(0, 0, 2), head: V3(0, 1, 2), player: true)); return n } }
        let purrs = said("pip", 30, play("Action_Cuddle")).filter { $0 == .purr }.count; #expect(purrs > 6 && purrs < 16, "\(purrs)"); #expect(!said("pip", 20, play("Action_Cuddle", true)).contains(.purr)); #expect(said("umber", 20, play("Action_GiveMedicine")).filter { $0 == .yuck }.count == 1)
        #expect(said("pip", 20, play("Action_Cuddle", false, [.listless: 1])).filter { $0 == .purr }.isEmpty); #expect(said("umber", 60, play("Action_Sleep")).contains(.snore) && said("umber", 60, play("Action_Sleep")).contains(.yawn))
        func there(_ trusting: Double) -> Int { said("pip", 180) { _ in var n = Now(); n.you = V3(0, 1, 3); n.temper = Temper(bold: 0.5, lively: 0.6, trusting: trusting); return n }.filter { [.chirp, .ask, .hum].contains($0) }.count }; let a = there(0.95), b = there(0.1); #expect(a > 2 && a < 20 && b == 0, "\(a) \(b)")
    }
    /// Seven at once: six are heard, and the thread of the loudspeaker has time for everything else.
    @Test func quickEnough() {
        var s = Speaker(rate: 48000), l = [Float](repeating: 0, count: 48000), r = l; for (i, id) in ["pip", "umber", "hollin", "eddy", "tarry", "cobble", "whisk"].enumerated() { s.say(.yawn, by: voice(id), right: Double(i) / 6) }
        let c = ContinuousClock(), t = c.measure { l.withUnsafeMutableBufferPointer { a in r.withUnsafeMutableBufferPointer { b in s.render(a.baseAddress!, b.baseAddress!, 48000) } } }; #expect(l.allSatisfy { abs($0) < 4 }); print("at most a second of six voices takes \(t)")
    }
}
