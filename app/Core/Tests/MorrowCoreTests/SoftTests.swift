// How loud and how sharp it is what one hears of a finger. Nobody can listen here, so it is measured.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct ATapIsSoft {
    private static let rate = 48000.0, names = ["grass", "moss", "snow", "sand", "stone", "embers", "water", "seeds", "wall", "leaf", "light", "cloud", "rib"]
    /// peak: how far the loudspeaker goes at most, in dB. bright: how much of it lies above 2500 Hz, 0 to 1: that is what stings. rise: after how many thousandths of a second half of its peak is there.
    struct Heard { var peak: Double, bright: Double, rise: Double }
    static func hear(_ set: (inout Hearing) -> Void) -> Heard {
        var s = Soundscape(rate: rate); let n = 480; var l = [Float](repeating: 0, count: n), r = l, all: [Double] = []; s.hearing.air.wind = 0; s.hearing.air.grass = 0; s.hearing.air.light = 0
        func still() -> [Double] { var s = s, l = l, r = r, q: [Double] = []; for _ in 0..<60 { s.render(&l, &r, n); q += l.map(Double.init) }; return q }
        for _ in 0..<100 { s.render(&l, &r, n) }; let without = still(); set(&s.hearing); for _ in 0..<60 { s.render(&l, &r, n); all += l.map(Double.init) }
        let x = zip(all, without).map { $0 - $1 }, most = x.map(abs).max() ?? 0; var low = 0.0, sum = 0.0, high = 0.0; let k = 1 - exp(-2 * .pi * 2500 / rate); var low2 = 0.0
        for v in x { low += (v - low) * k; low2 += (low - low2) * k; sum += v * v; high += (v - low2) * (v - low2) }
        return Heard(peak: 20 * log10(max(most, 1e-9)), bright: sum > 0 ? min(1, high / sum) : 0, rise: Double(x.firstIndex { abs($0) >= most / 2 } ?? 0) / rate * 1000)
    }
    static func tap(_ soil: Int) -> Heard { hear { $0.own.taps = 1; $0.own.soil = soil; $0.own.struck = soil; $0.own.note = soil == 12 ? 1.5 : 1 } }
    /// The ground answers so softly that one could fall asleep by it, and nothing of it is there at once. What is hard may be heard a little sooner. An egg is a small event, and its last crack a larger one.
    @Test func nothingStings() {
        for (i, n) in Self.names.enumerated() { let h = Self.tap(i), hard = ["stone", "embers", "wall", "rib", "water"].contains(n); #expect(h.peak < (hard ? -24 : -26) && h.peak > -44 && h.bright < 0.45 && h.rise > (hard ? 2 : 5), "\(n): \(h)") }
        for k in [EggNote.Kind.tap, .crack, .knock, .stir, .thud, .straw] { let h = Self.hear { $0.egg.add(EggNote(kind: k, loud: 1, felt: true)) }; #expect(h.peak < -15 && h.bright < 0.75, "\(k): \(h)") }
        #expect(Self.hear { $0.egg.add(EggNote(kind: .breaks, loud: 1, felt: true)) }.peak < -11 && Self.hear { $0.whistles = 1 }.peak < -21)
    }
    @Test(.enabled(if: ProcessInfo.processInfo.environment["NUMBERS"] != nil)) func numbers() {
        func say(_ n: String, _ h: Heard) { print("TOUCH \(n): peak \(String(format: "%.0f dB, bright %.2f, rise %.1f ms", h.peak, h.bright, h.rise))") }
        for (i, n) in Self.names.enumerated() { say(n, Self.tap(i)) }
        for k in [EggNote.Kind.tap, .crack, .knock, .stir, .breaks, .thud, .straw] { say("egg \(k)", Self.hear { $0.egg.add(EggNote(kind: k, loud: 1, felt: true)) }) }; say("whistle", Self.hear { $0.whistles = 1 })
    }
}
