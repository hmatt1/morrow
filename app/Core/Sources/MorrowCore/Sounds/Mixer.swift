// Plays what the game says is to be heard. This is the loudspeaker's own thread: it reads no file, asks for no memory and waits for nobody. A few places, each with one sound in it; who is pushed out of one
// goes softly. While somebody speaks all else is a little quieter, and nothing ever gets louder than a limit, however much comes together.
import Foundation

/// One sound that has begun. take: where it lies in the bank; side: -1 to 1, from the left to the right; over: it may cut somebody short; seat: whose place it takes, if that isn't its own. take -1: whatever
/// has that seat goes, softly.
struct Ping: Sendable, Equatable { var take = 0, loud: Float = 1, fast: Float = 1, dull: Float = 0, side: Float = 0, over = false, seat: Tone.Seat? }

/// The last sixteen, and how many there have been: the loudspeaker's thread reads that when it has time, and nothing is lost. Plain numbers, because it may not ask for memory.
public struct Cued: Sendable, Equatable {
    static let most = 16
    public private(set) var count = 0
    private var take = SIMD16<Int32>.zero, loud = SIMD16<Float>.zero, fast = SIMD16<Float>.zero, dull = SIMD16<Float>.zero, side = SIMD16<Float>.zero, over = SIMD16<Int32>.zero
    /// How loud a ball rolls just now: that changes while it is heard. 0: it doesn't.
    var rolls: Float = 0
    public init() {}
    mutating func add(_ p: Ping) { let i = count % Self.most; take[i] = Int32(p.take); loud[i] = p.loud; fast[i] = p.fast; dull[i] = p.dull; side[i] = p.side; over[i] = (p.over ? 1 : 0) + Int32((p.seat?.rawValue ?? -1) + 1) * 2; count += 1 }
    subscript(n: Int) -> Ping { let i = n % Self.most; return Ping(take: Int(take[i]), loud: loud[i], fast: fast[i], dull: dull[i], side: side[i], over: over[i] & 1 == 1, seat: Tone.Seat(rawValue: Int(over[i] >> 1) - 1)) }
}

public struct Mixer: Sendable {
    public var cued = Cued(), bank: Bank?
    private struct Voice: Sendable { var on = false, take = 0, seat = Tone.Seat.contact, rolls = false, at = 0.0, fast = 1.0, left: Float = 0, right: Float = 0, soft: Float = 1, low: Float = 0, much: Float = 0, stays: Float = 1, goes: Float = 0 }
    private static let most = 16
    private let rate: Double
    private var all = [Voice](repeating: Voice(), count: most), seen = -1, rolls: Float = 0, hush: Float = 1
    /// How loud anything may get: -7 dB of what a loudspeaker can. It is known three thousandths of a second before it is heard, so nothing has to be cut off.
    static let ceiling: Float = 0.4467
    private let ahead: Int
    private var left: [Float], right: [Float], least: [Float], order: [Int], floor: [Float], now = 0, head = 0, many = 0, sum = 0.0, holds: Float = 1, still = 0
    /// How many are heard just now.
    var playing: Int { all.reduce(0) { $0 + ($1.on ? 1 : 0) } }
    func plays(_ t: Tone) -> Bool { all.contains { $0.on && $0.goes == 0 && Tone.of($0.take) == t } }

    public init(rate: Double) { self.rate = rate; ahead = max(8, Int(rate * 0.003)); left = [Float](repeating: 0, count: ahead); right = left; least = left; order = [Int](repeating: 0, count: ahead); floor = [Float](repeating: 1, count: ahead); sum = Double(ahead) }

    /// The next n samples for each ear.
    public mutating func render(_ l: UnsafeMutablePointer<Float>, _ r: UnsafeMutablePointer<Float>, _ n: Int) {
        if seen < 0 { seen = cued.count } else if cued.count < seen { seen = 0 } /* somebody began to count anew */; if cued.count - seen > Cued.most { seen = cued.count - Cued.most }; while seen < cued.count { begin(cued[seen]); seen += 1 }
        if playing == 0 { still += n; if still > ahead * 2 + Int(rate) { for i in 0..<n { l[i] = 0; r[i] = 0 }; rolls = 0; hush = 1; return } } else { still = 0 }
        for i in 0..<n { l[i] = 0; r[i] = 0 }; guard let bank else { return }
        // Whoever speaks first, so that the rest knows of it.
        let speaks = all.contains { $0.on && $0.seat == .voice && $0.goes == 0 }, to: Float = speaks ? 0.708 : 1, ease = Float(1 - exp(-1 / (rate * (speaks ? 0.0073 : 0.06)))), before = hush, rolled = rolls, along = Float(1 - exp(-1 / (rate * 0.01)))
        for k in all.indices where all[k].on {
            var v = all[k]; let x = bank.sound(v.take), last = x.count - 1, fades = Float(exp(-1 / (rate * 0.03))); var h = before, q = rolled
            for i in 0..<n {
                let a = Int(v.at); if a >= last || v.stays <= 0 { v.on = false; break }; let u = Float(v.at - Double(a)), p1 = Float(x[a]), p2 = Float(x[a + 1]), p0 = a > 0 ? Float(x[a - 1]) : 0, p3 = a + 2 <= last ? Float(x[a + 2]) : 0
                // Between two samples it goes in a curve through its neighbors.
                let c = u == 0 ? p1 : p1 + 0.5 * u * (p2 - p0 + u * (2 * p0 - 5 * p1 + 4 * p2 - p3 + u * (3 * (p1 - p2) + p3 - p0))); v.low += v.soft * (c / 32768 - v.low); var s = v.low * v.stays
                h += (to - h) * ease; q += (cued.rolls - q) * along; if v.seat != .voice { s *= h }; if v.rolls { s *= q }; l[i] += s * v.left; r[i] += s * v.right; v.much = max(abs(s), v.much * fades); v.at += v.fast; v.stays -= v.goes
            }
            if v.rolls, cued.rolls == 0, q < 0.001 { v.on = false }; all[k] = v
        }
        for _ in 0..<n { hush += (to - hush) * ease; rolls += (cued.rolls - rolls) * along }; limit(l, r, n)
    }

    private mutating func begin(_ p: Ping) {
        func goes(_ s: Tone.Seat, _ seconds: Double) { for k in all.indices where all[k].on && all[k].goes == 0 && all[k].seat == s { all[k].goes = Float(1 / (rate * seconds)) } }
        if p.take < 0 { if let s = p.seat { goes(s, 0.05) }; return }; guard let bank, p.take < Tone.count + Tone.ribs * 3 else { return }; let tone = Tone.of(p.take), seat = p.seat ?? tone.way.seat, those = all.indices.filter { all[$0].on && all[$0].goes == 0 && all[$0].seat == seat }
        if those.count >= seat.many { if seat == .voice, !p.over { return }; if let k = those.min(by: { all[$0].much < all[$1].much }) { all[k].goes = Float(1 / (rate * (seat == .voice ? 0.025 : 0.012))) } }
        if seat == .voice { goes(.country, 0.018) } // the land is quiet when somebody speaks
        // A free place, or that of whoever has nearly gone.
        guard let k = all.firstIndex(where: { !$0.on }) ?? all.indices.filter({ all[$0].goes > 0 }).min(by: { all[$0].stays < all[$1].stays }) else { return }
        let side = min(1, max(-1, p.side)), soft = Double(p.dull) * 1000 / rate; var v = Voice(); v.on = bank.sound(p.take).count > 4; v.take = p.take; v.seat = seat; v.rolls = tone == .roll; v.fast = Double(min(4, max(0.25, p.fast))); v.left = p.loud * ((1 - side) / 2).squareRoot(); v.right = p.loud * ((1 + side) / 2).squareRoot()
        v.soft = soft <= 0 || soft > 0.45 ? 1 : Float(1 - exp(-2 * .pi * soft)); v.much = 1; all[k] = v
    }

    /// Everything comes three thousandths of a second later, and by then it is known how loud it may be.
    private mutating func limit(_ l: UnsafeMutablePointer<Float>, _ r: UnsafeMutablePointer<Float>, _ n: Int) {
        let back = Float(1 - exp(-1 / (rate * 0.1))), share = 1 / Double(ahead)
        for i in 0..<n {
            let peak = max(abs(l[i]), abs(r[i])), may = peak > Self.ceiling ? Self.ceiling / peak : 1; holds = may < holds ? may : holds + (may - holds) * back; if holds > 0.99999 { holds = 1 }
            // The least of the last few, kept in order.
            if many > 0, now - order[head] >= ahead { head = (head + 1) % ahead; many -= 1 }; while many > 0, least[(head + many - 1) % ahead] >= holds { many -= 1 }; let e = (head + many) % ahead; least[e] = holds; order[e] = now; many += 1
            let k = now % ahead, m = least[head]; sum += Double(m) - Double(floor[k]); floor[k] = m; left[k] = l[i]; right[k] = r[i]; now += 1; let o = now % ahead, g = Float(min(1, sum * share)); l[i] = left[o] * g; r[i] = right[o] * g
        }
    }
}
