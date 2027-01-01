// SHA-256 (FIPS 180-4) and HMAC (RFC 2104), written out so that seals and chance come to the same wherever this runs, also where there is no
// CryptoKit. What keeps a connection secret isn't made of this: see Locks.swift.

public enum Sha256 {
    public static func digest(_ message: [UInt8]) -> [UInt8] {
        var state = State()
        let whole = message.count / 64
        message.withUnsafeBufferPointer { for i in 0..<whole { state.take($0.baseAddress! + i * 64) } }
        var tail = Array(message[(whole * 64)...])
        tail.append(0x80)
        while tail.count % 64 != 56 { tail.append(0) }
        let bits = UInt64(message.count) * 8
        for shift in stride(from: 56, through: 0, by: -8) { tail.append(UInt8(truncatingIfNeeded: bits >> UInt64(shift))) }
        tail.withUnsafeBufferPointer { for i in 0..<(tail.count / 64) { state.take($0.baseAddress! + i * 64) } }
        return state.bytes
    }

    /// Of some words in their order, with U+001F between, which none of them holds.
    public static func digest(of words: [String]) -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(256)
        for (i, one) in words.enumerated() {
            if i > 0 { bytes.append(0x1f) }
            bytes.append(contentsOf: one.utf8)
        }
        return digest(bytes)
    }

    public static func hmac(key: [UInt8], _ message: [UInt8]) -> [UInt8] {
        var block = key.count > 64 ? digest(key) : key
        block += [UInt8](repeating: 0, count: 64 - block.count)
        return digest(block.map { $0 ^ 0x5c } + digest(block.map { $0 ^ 0x36 } + message))
    }

    private struct State {
        var a: UInt32 = 0x6a09e667, b: UInt32 = 0xbb67ae85, c: UInt32 = 0x3c6ef372, d: UInt32 = 0xa54ff53a
        var e: UInt32 = 0x510e527f, f: UInt32 = 0x9b05688c, g: UInt32 = 0x1f83d9ab, h: UInt32 = 0x5be0cd19

        var bytes: [UInt8] {
            [a, b, c, d, e, f, g, h].flatMap { word in [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: word >> UInt32($0)) } }
        }

        mutating func take(_ block: UnsafePointer<UInt8>) {
            withUnsafeTemporaryAllocation(of: UInt32.self, capacity: 64) { w in
                for i in 0..<16 {
                    let at = i * 4
                    w[i] = UInt32(block[at]) << 24 | UInt32(block[at + 1]) << 16 | UInt32(block[at + 2]) << 8 | UInt32(block[at + 3])
                }
                for i in 16..<64 {
                    let x = w[i - 15], y = w[i - 2]
                    let s0 = turn(x, 7) ^ turn(x, 18) ^ (x >> 3), s1 = turn(y, 17) ^ turn(y, 19) ^ (y >> 10)
                    w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
                }
                var (a, b, c, d, e, f, g, h) = (self.a, self.b, self.c, self.d, self.e, self.f, self.g, self.h)
                Sha256.k.withUnsafeBufferPointer { k in
                    for i in 0..<64 {
                        let t1 = h &+ (turn(e, 6) ^ turn(e, 11) ^ turn(e, 25)) &+ ((e & f) ^ (~e & g)) &+ k[i] &+ w[i]
                        let t2 = (turn(a, 2) ^ turn(a, 13) ^ turn(a, 22)) &+ ((a & b) ^ (a & c) ^ (b & c))
                        h = g; g = f; f = e; e = d &+ t1; d = c; c = b; b = a; a = t1 &+ t2
                    }
                }
                self.a &+= a; self.b &+= b; self.c &+= c; self.d &+= d; self.e &+= e; self.f &+= f; self.g &+= g; self.h &+= h
            }
        }

        @inline(__always) private func turn(_ x: UInt32, _ n: UInt32) -> UInt32 { x >> n | x << (32 - n) }
    }

    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]
}

extension Array where Element == UInt8 {
    /// As two letters for each byte: how bytes are written in keys, seals and plain messages.
    public var hex: String {
        let digits = Array<UInt8>("0123456789abcdef".utf8)
        return String(decoding: flatMap { [digits[Int($0 >> 4)], digits[Int($0 & 15)]] }, as: UTF8.self)
    }

    public init?(hex: String) {
        let values = hex.utf8.map { c -> UInt8? in
            switch c {
            case 48...57: c - 48
            case 97...102: c - 87
            default: nil
            }
        }
        guard values.count % 2 == 0, !values.contains(nil) else { return nil }
        self = stride(from: 0, to: values.count, by: 2).map { values[$0]! << 4 | values[$0 + 1]! }
    }

    /// Whether two are the same, in a time that says nothing about where they differ.
    func isSame(as other: [UInt8]) -> Bool {
        count == other.count && zip(self, other).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }
}

/// A draw that depends on nothing but what it is drawn for, so both phones come to the same (docs/SIMULATION.md, section 6). Which function
/// that is the page leaves open. This is the one of simulation/numbers.py: the first 52 bits of the SHA-256 of all of it, with U+001F between.
public func drawn(_ what: String...) -> Double {
    let first = Sha256.digest(of: what).prefix(8).reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
    return (Double(first >> 12) + 0.5) / 4503599627370496.0
}
