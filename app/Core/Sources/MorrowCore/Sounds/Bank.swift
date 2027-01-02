// All sounds as samples, read once and beside every other thread, for the rate at which the loudspeaker wants them. Nobody changes anything in there afterwards, so the loudspeaker's thread only reads.
import Dispatch
import Foundation

public final class Bank: @unchecked Sendable {
    public let rate: Double
    private let samples: UnsafeMutablePointer<Int16>, at: [Int], long: [Int]
    /// How much room it takes.
    public let bytes: Int
    deinit { samples.deallocate() }

    /// Nil if a file is missing or broken: then there is nothing to hear, and the game goes on.
    public init?(rate: Double) {
        guard rate >= 4000 else { return nil }; self.rate = rate; var all: [Int16] = [], at: [Int] = [], long: [Int] = [], ribs: [[Int16]] = []; all.reserveCapacity(Int(rate * 170)); func add(_ l: [Int16]) { let q = Self.at(rate, l); at.append(all.count); long.append(q.count); all += q }
        // Each file by itself, on as many threads as there are.
        let files = Tone.allCases.flatMap { t in t.files.map { (t, $0) } }, read = UnsafeMutablePointer<(own: [Int16], all: [Int16])?>.allocate(capacity: files.count); read.initialize(repeating: nil, count: files.count); defer { read.deinitialize(count: files.count); read.deallocate() }
        nonisolated(unsafe) let to = read
        DispatchQueue.concurrentPerform(iterations: files.count) { i in if let u = Bundle.module.url(forResource: files[i].1, withExtension: "flac"), let d = try? Data(contentsOf: u), let q = Flac.read(d), q.rate == 48000 { to[i] = (q.samples, Self.at(rate, q.samples)) } }
        for (i, f) in files.enumerated() { guard let q = read[i] else { return nil }; at.append(all.count); long.append(q.all.count); all += q.all; if f.0 == .rib { ribs.append(q.own) } }
        for i in 0..<Tone.ribs { let s = Self.ring(i, like: ribs); for r in ribs { add(Self.struck(s, r)) } }
        samples = .allocate(capacity: all.count); samples.initialize(from: all, count: all.count); self.at = at; self.long = long; bytes = all.count * 2
    }
    func sound(_ take: Int) -> UnsafeBufferPointer<Int16> { UnsafeBufferPointer(start: samples + at[take], count: long[take]) }
    /// How long it takes, in seconds.
    func seconds(_ take: Int) -> Double { Double(long[take]) / rate }

    /// The ring of a rib: four tones that go on for a while, each for itself. None of it is shorter because it is higher, as it would be if a recording were only played faster.
    private static func ring(_ i: Int, like all: [[Int16]]) -> [Double] {
        let f = 261.626 * Tone.high(rib: i), n = Int(0.58 * 48000); var x = [Double](repeating: 0, count: n)
        for (high, loud, long) in [(1.0, 1.0, 0.111), (2.69, 0.486, 0.075), (5.12, 0.306, 0.051), (8.4992, 0.135, 0.034)] where f * high < 12000 { let turn = 2 * .pi * f * high / 48000, fade = exp(-1 / (long * 48000)); var a = loud; for k in 0..<n { x[k] += a * sin(turn * Double(k)); a *= fade } }
        for k in 0..<432 { let u = 1 - Double(k) / 432; x[k] *= 1 - u * u * u }; for k in 0..<480 { x[n - 1 - k] *= Double(k) / 480 }
        // As loud as the longest one, and the highest a little less.
        func loud(_ v: some Collection<Double>) -> Double { let p = v.prefix(19200); return (p.reduce(0) { $0 + $1 * $1 } / Double(max(1, p.count))).squareRoot() }; let to = all.map { loud($0.map(Double.init)) }.reduce(0, +) / Double(max(1, all.count)), softer = pow(10, -3.6 / 20 * clamp(log2(f / 880) / log2(3140.0 / 880)))
        let by = to / max(1e-9, loud(x)) * softer; return x.map { $0 * by }
    }
    /// And what one hears of the finger on it.
    private static func struck(_ ring: [Double], _ take: [Int16]) -> [Int16] { ring.enumerated().map { k, v in let c = k < 1536 && k < take.count ? 0.26 * Double(take[k]) * min(1, Double(1536 - k) / 480) : 0; return Int16(max(-32767, min(32767, (v + c).rounded()))) } }

    /// The same for another rate: headphones may want fewer samples a second. What is too high for them goes first.
    private static func at(_ rate: Double, _ x: [Int16]) -> [Int16] {
        if rate == 48000 { return x }; func common(_ a: Int, _ b: Int) -> Int { b == 0 ? a : common(b, a % b) }
        let to = Int(rate.rounded()), g = common(48000, to), up = to / g, down = 48000 / g, c = min(1, rate / 48000) * 0.94, half = Int((14 / c).rounded(.up)), n = x.count * up / down; guard up <= 1000 else { return x }
        let by: [[Float]] = (0..<up).map { p in let u = Double(p) / Double(up); var l = (-half + 1...half).map { k -> Double in let d = Double(k) - u, s = d == 0 ? 1 : sin(.pi * c * d) / (.pi * c * d), w = abs(d) < Double(half) ? 0.5 + 0.5 * cos(.pi * d / Double(half)) : 0; return s * w * c }; let all = l.reduce(0, +); for i in l.indices { l[i] /= all }; return l.map(Float.init) }
        return x.withUnsafeBufferPointer { x in (0..<n).map { j in let a = j * down, i = a / up, k = by[a % up]; var s: Float = 0; for m in 0..<(2 * half) { let q = i - half + 1 + m; if q >= 0, q < x.count { s += k[m] * Float(x[q]) } }; return Int16(max(-32767, min(32767, s.rounded()))) } }
    }
}
