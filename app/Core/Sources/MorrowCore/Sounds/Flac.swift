// Reads FLAC: 16 bits, one channel. The files of all sounds are kept like that, a fifth as large as they are and not a bit of them lost, and nothing is put before their first sample, as
// other formats do. Written here so that the same lines read them on a phone and in a test, wherever that runs.
import Foundation

enum Flac {
    private struct Bits {
        let p: UnsafeRawBufferPointer; var at: Int, have = 0, word: UInt64 = 0, over = false
        init(_ p: UnsafeRawBufferPointer, from: Int) { self.p = p; at = from }
        private mutating func fill() { while have <= 56 { word = word << 8 | (at < p.count ? UInt64(p[at]) : 0); if at > p.count + 16 { over = true }; at += 1; have += 8 } }
        /// The next n bits, 32 at most.
        mutating func read(_ n: Int) -> Int { if n == 0 { return 0 }; if have < n { fill() }; have -= n; return Int(word >> UInt64(have) & (1 << UInt64(n) - 1)) }
        mutating func signed(_ n: Int) -> Int { if n == 0 { return 0 }; let v = read(n); return v >= 1 << (n - 1) ? v - 1 << n : v }
        mutating func zeros() -> Int { var n = 0; while read(1) == 0 { n += 1; if over || n > 1 << 20 { over = true; return 0 } }; return n }
        mutating func align() { have -= have % 8 }
    }
    static let straight: [[Int]] = [[], [1], [2, -1], [3, -3, 1], [4, -6, 4, -1]]

    /// Nil if that is none, or one of another kind.
    static func read(_ data: Data) -> (rate: Int, samples: [Int16])? { data.withUnsafeBytes { read($0) } }
    private static func read(_ p: UnsafeRawBufferPointer) -> (rate: Int, samples: [Int16])? {
        guard p.count > 42, p[0] == 0x66, p[1] == 0x4c, p[2] == 0x61, p[3] == 0x43 else { return nil }; var at = 4, rate = 0, all = 0
        while at + 4 <= p.count { // what is said before the sound: only the first of it matters
            let last = p[at] & 0x80 != 0, kind = p[at] & 0x7f, n = Int(p[at + 1]) << 16 | Int(p[at + 2]) << 8 | Int(p[at + 3])
            if kind == 0 { var b = Bits(p, from: at + 14); rate = b.read(20); guard b.read(3) == 0, b.read(5) == 15 else { return nil }; all = b.read(4) << 32 | b.read(32) }; at += 4 + n; if last { break }
        }
        guard rate > 0, all > 0, all < 1 << 24 else { return nil }; var out = [Int16](); out.reserveCapacity(all); var b = Bits(p, from: at), x: [Int] = []
        while out.count < all {
            guard b.read(14) == 0x3ffe else { return nil }; _ = b.read(2); let size = b.read(4), speed = b.read(4), ways = b.read(4); _ = b.read(4); guard ways == 0 else { return nil }
            var first = b.read(8); while first & 0xc0 == 0xc0 { _ = b.read(8); first = first << 1 & 0xff }
            let n = switch size { case 1: 192; case 2...5: 576 << (size - 2); case 6: b.read(8) + 1; case 7: b.read(16) + 1; default: 256 << (size - 8) }
            if speed == 12 { _ = b.read(8) } else if speed > 12 { _ = b.read(16) }; _ = b.read(8); guard size > 0, one(&b, n, &x), !b.over else { return nil }
            b.align(); _ = b.read(16); for v in x { out.append(Int16(truncatingIfNeeded: v)) }
        }
        return (rate, out)
    }
    private static func one(_ b: inout Bits, _ n: Int, _ x: inout [Int]) -> Bool {
        _ = b.read(1); let kind = b.read(6), less = b.read(1) == 1 ? b.zeros() + 1 : 0, deep = 16 - less; x.removeAll(keepingCapacity: true); guard deep > 0 else { return false }
        switch kind {
        case 0: x = [Int](repeating: b.signed(deep), count: n)
        case 1: for _ in 0..<n { x.append(b.signed(deep)) }
        case 8...12, 32...63:
            let order = kind < 32 ? kind - 8 : kind - 31; guard order <= n else { return false }; for _ in 0..<order { x.append(b.signed(deep)) }; var by = kind < 32 ? straight[order] : [], down = 0
            if kind >= 32 { let fine = b.read(4) + 1; down = b.signed(5); guard fine < 16, down >= 0 else { return false }; for _ in 0..<order { by.append(b.signed(fine)) } }
            guard rest(&b, n, order, &x) else { return false }
            x.withUnsafeMutableBufferPointer { x in by.withUnsafeBufferPointer { by in for i in order..<n { var s = 0; for j in 0..<order { s &+= by[j] &* x[i - 1 - j] }; x[i] &+= s >> down } } }
        default: return false
        }
        if less > 0 { for i in x.indices { x[i] <<= less } }; return x.count == n
    }
    private static func rest(_ b: inout Bits, _ n: Int, _ order: Int, _ x: inout [Int]) -> Bool {
        let how = b.read(2), parts = b.read(4); guard how < 2, (n >> parts) << parts == n, n >> parts >= order else { return false }; let wide = how == 0 ? 4 : 5
        for i in 0..<(1 << parts) {
            let k = b.read(wide), m = n >> parts - (i == 0 ? order : 0)
            if k == 1 << wide - 1 { let w = b.read(5); for _ in 0..<m { x.append(b.signed(w)) } } else { for _ in 0..<m { let v = b.zeros() << k | b.read(k); x.append(v >> 1 ^ -(v & 1)) } }; if b.over { return false }
        }
        return true
    }
}
