// simulation/numbers.py: the arithmetic of a life, the same to the last bit on any machine.
//
// Only + - * / and the square root are the same everywhere, so the exponential, the logarithm and the cosine are worked out from those, in the
// very order Python does it. Nothing here may be rearranged: another order of adding is another last bit, and one bit is another life. Swift
// never joins a product and a sum into one rounding by itself, also not on a phone's processor.

let ln2 = 0.6931471805599453
let twoPi = 6.283185307179586
let minute = 60, hour = 3600, day = 86400

private let inverse: [Double] = (1...14).map { 1.0 / Double($0) }
private let odds: [Double] = stride(from: 25, to: 0, by: -2).map { 1.0 / Double($0) }

/// 2 to the power of x.
func exp2(_ x: Double) -> Double {
    if x < -1070.0 { return 0.0 }
    let whole = (x + 0.5).rounded(.down)
    let r = (x - whole) * ln2
    var p = 1.0
    var n = 13
    while n >= 0 { p = 1.0 + r * inverse[n] * p; n -= 1 }  // 1 + r/1 (1 + r/2 (1 + r/3 ...))
    return p * powerOfTwo(Int(whole))
}

/// Exactly, also where a number has hardly any digits left: then the product is rounded once, as ldexp does it.
private func powerOfTwo(_ e: Int) -> Double {
    if e >= -1022 && e <= 1023 { return Double(bitPattern: UInt64(e + 1023) << 52) }
    return e < -1022 ? Double(bitPattern: 1 << UInt64(max(0, e + 1074))) : .infinity
}

/// The natural logarithm of a number above 0.
func ln(_ x: Double) -> Double {
    var m = x.significand / 2.0, e = Int(x.exponent) + 1
    if m < 0.7071067811865476 { m = m * 2.0; e -= 1 }
    let s = (m - 1.0) / (m + 1.0)
    let q = s * s
    var total = 0.0
    for one in odds { total = total * q + one }
    return 2.0 * s * total + Double(e) * ln2
}

/// The cosine of so many full turns.
func turnCos(_ turns: Double) -> Double {
    var x = turns - (turns + 0.5).rounded(.down)
    x = x < 0.0 ? -x : x
    var sign = 1.0
    if x > 0.25 { x = 0.5 - x; sign = -1.0 }
    if x <= 0.125 {
        let q = (x * twoPi) * (x * twoPi)
        var total = 1.0
        for n in stride(from: 20, to: 0, by: -2) { total = 1.0 - q * total / Double(n * (n - 1)) }
        return sign * total
    }
    let a = (0.25 - x) * twoPi
    let q = a * a
    var total = 1.0
    for n in stride(from: 21, to: 1, by: -2) { total = 1.0 - q * total / Double(n * (n - 1)) }
    return sign * a * total
}

@inline(__always) func clamp(_ x: Double) -> Double { x < 0.0 ? 0.0 : x > 1.0 ? 1.0 : x }

/// The curves of sections 3 and 4, by their names in the schema.
enum Curve: String {
    case linear = "Linear", centered = "Centered", saturating = "Saturating", steep = "Steep"
    @inline(__always) func callAsFunction(_ x: Double) -> Double {
        switch self {
        case .linear: x
        case .centered: 2.0 * x - 1.0
        case .saturating: 1.0 - (1.0 - x) * (1.0 - x)
        case .steep: x * x
        }
    }
}

/// One step of section 6, before it is clamped. `half` is in seconds, and not a number when it never goes back by itself. `left` is 2^(-seconds / half).
@inline(__always) func move(_ level: Double, _ rest: Double, _ half: Double, _ force: Double, _ seconds: Double, _ left: Double) -> Double {
    if rest.isNaN { return level + force * seconds }
    let goal = rest + force * half / ln2
    return goal + (level - goal) * left
}

/// How far it is from one place on a circle to another by the shorter way (section 7, what goes round).
func shorterWay(_ one: Double, _ other: Double) -> Double {
    let x = other - one + 0.5
    return (x - x.rounded(.down)) - 0.5
}

/// Python's int(): toward nothing.
@inline(__always) func whole(_ x: Double) -> Int { Int(x.rounded(.towardZero)) }
@inline(__always) func ceiling(_ x: Double) -> Int { Int(x.rounded(.up)) }
@inline(__always) func floored(_ x: Double) -> Int { Int(x.rounded(.down)) }
@inline(__always) func floorDivide(_ a: Int, _ b: Int) -> Int { let q = a / b; return a % b != 0 && (a < 0) != (b < 0) ? q - 1 : q }

// ---- Chance ----

/// A number above 0 and below 1 that depends on nothing but what it is drawn for: the first 52 bits of the SHA-256 of all of it as text, one
/// after another with U+001F between.
final class Draw {
    /// Always with room for the end that SHA-256 puts behind a text.
    private var text = UnsafeMutablePointer<UInt8>.allocate(capacity: 512), room = 512
    private(set) var length = 0
    deinit { text.deallocate() }

    func cut(to length: Int) { self.length = length }
    @inline(__always) private func put(_ byte: UInt8) { text[length] = byte; length += 1 }
    private func between(_ more: Int) {
        if length + more + 80 > room {
            let bigger = UnsafeMutablePointer<UInt8>.allocate(capacity: room * 2 + more)
            bigger.update(from: text, count: length)
            text.deallocate()
            text = bigger; room = room * 2 + more
        }
        if length > 0 { put(0x1f) }
    }
    func add(_ word: String) {
        var word = word
        word.withUTF8 { letters in
            between(letters.count)
            if let base = letters.baseAddress { (text + length).update(from: base, count: letters.count); length += letters.count }
        }
    }
    func add(_ number: Int) {
        between(20)
        if number < 0 { put(0x2d) }
        var left = number.magnitude, start = length
        repeat { put(UInt8(truncatingIfNeeded: 0x30 + left % 10)); left /= 10 } while left > 0
        var end = length - 1
        while start < end { let one = text[start]; text[start] = text[end]; text[end] = one; start += 1; end -= 1 }
    }
    func number() -> Double {
        let h = digest(text, length)
        return (Double((UInt64(h.0) << 32 | UInt64(h.1)) >> 12) + 0.5) / 4503599627370496.0
    }
}

func drawn(_ what: Drawn...) -> Double {
    let draw = Draw()
    for one in what { one.add(to: draw) }
    return draw.number()
}
enum Drawn: ExpressibleByStringLiteral, ExpressibleByIntegerLiteral {
    case word(String), number(Int)
    init(stringLiteral s: String) { self = .word(s) }
    init(integerLiteral n: Int) { self = .number(n) }
    func add(to draw: Draw) {
        switch self { case .word(let s): draw.add(s); case .number(let n): draw.add(n) }
    }
}

/// From a uniform draw one on -1 to 1 that is likeliest in the middle.
func triangle(_ u: Double) -> Double { u < 0.5 ? (2.0 * u).squareRoot() - 1.0 : 1.0 - (2.0 * (1.0 - u)).squareRoot() }

/// What makes the highest score a weighted choice (section 10).
func gumbel(_ u: Double) -> Double { -ln(-ln(u)) }

/// A whole number from low to high, each as likely.
func between(_ u: Double, _ low: Int, _ high: Int) -> Int { low + whole(u * Double(high - low + 1)) }

// ---- SHA-256 ----

private let roundKeys = Fixed<UInt32>([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74,
    0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d,
    0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e,
    0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
])
private typealias Eight = (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32)
private let begins: Eight = (0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19)

@inline(__always) private func turned(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }

/// Of a text that has room for at least 72 bytes more behind it, which are written over.
private func digest(_ text: UnsafeMutablePointer<UInt8>, _ count: Int) -> Eight {
    let blocks = (count + 9 + 63) / 64, full = blocks * 64, k = roundKeys.base
    text[count] = 0x80
    (text + count + 1).update(repeating: 0, count: full - count - 1)
    var h = begins
    withUnsafeTemporaryAllocation(of: UInt32.self, capacity: 64) { room in
        let w = room.baseAddress!
        for block in 0..<blocks {
            let bytes = UnsafeRawPointer(text + block * 64)
            for i in 0..<16 { w[i] = UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self)) }
            if block == blocks - 1 { w[14] = UInt32(truncatingIfNeeded: count >> 29); w[15] = UInt32(truncatingIfNeeded: count << 3) }
            for i in 16..<64 {
                let a = w[i - 15], b = w[i - 2]
                w[i] = w[i - 16] &+ (turned(a, 7) ^ turned(a, 18) ^ (a >> 3)) &+ w[i - 7] &+ (turned(b, 17) ^ turned(b, 19) ^ (b >> 10))
            }
            var (a, b, c, d, e, f, g, last) = h
            @inline(__always) func round(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: inout UInt32, _ e: UInt32, _ f: UInt32, _ g: UInt32, _ h: inout UInt32, _ i: Int) {
                let one = h &+ (turned(e, 6) ^ turned(e, 11) ^ turned(e, 25)) &+ (g ^ (e & (f ^ g))) &+ k[i] &+ w[i]
                d = d &+ one
                h = one &+ (turned(a, 2) ^ turned(a, 13) ^ turned(a, 22)) &+ ((a & b) | (c & (a | b)))
            }
            var i = 0
            while i < 64 {
                round(a, b, c, &d, e, f, g, &last, i); round(last, a, b, &c, d, e, f, &g, i + 1); round(g, last, a, &b, c, d, e, &f, i + 2); round(f, g, last, &a, b, c, d, &e, i + 3)
                round(e, f, g, &last, a, b, c, &d, i + 4); round(d, e, f, &g, last, a, b, &c, i + 5); round(c, d, e, &f, g, last, a, &b, i + 6); round(b, c, d, &e, f, g, last, &a, i + 7)
                i += 8
            }
            h = (h.0 &+ a, h.1 &+ b, h.2 &+ c, h.3 &+ d, h.4 &+ e, h.5 &+ f, h.6 &+ g, h.7 &+ last)
        }
    }
    return h
}

/// A whole SHA-256 in letters: the print of a save.
public func sha256(_ text: [UInt8]) -> String {
    let room = UnsafeMutablePointer<UInt8>.allocate(capacity: text.count + 80)
    defer { room.deallocate() }
    _ = UnsafeMutableBufferPointer(start: room, count: text.count).update(from: text)
    let h = digest(room, text.count), letters = Array("0123456789abcdef".utf8)
    var out: [UInt8] = []
    for word in [h.0, h.1, h.2, h.3, h.4, h.5, h.6, h.7] { for shift in stride(from: 28, through: 0, by: -4) { out.append(letters[Int(word >> UInt32(shift) & 15)]) } }
    return String(decoding: out, as: UTF8.self)
}

// ---- Days ----

/// The local day at a second, counted from the first of January 1970 (section 5).
func localDay(_ createdAt: Int, _ offset: Int, _ second: Int) -> Int { floorDivide(createdAt + second + offset, day) }

struct CalendarDate: Equatable { var year: Int, month: Int, day: Int }

func date(of day: Int) -> CalendarDate {
    let z = day + 719468, era = floorDivide(z, 146097), doe = z - era * 146097
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365, doy = doe - (365 * yoe + yoe / 4 - yoe / 100), mp = (5 * doy + 2) / 153
    let month = mp < 10 ? mp + 3 : mp - 9
    return CalendarDate(year: yoe + era * 400 + (month <= 2 ? 1 : 0), month: month, day: doy - (153 * mp + 2) / 5 + 1)
}
func dayNumber(_ d: CalendarDate) -> Int {
    let y = d.month <= 2 ? d.year - 1 : d.year, era = floorDivide(y, 400), yoe = y - era * 400
    let doy = (153 * (d.month > 2 ? d.month - 3 : d.month + 9) + 2) / 5 + d.day - 1
    return era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468
}
func daysInMonth(_ year: Int, _ month: Int) -> Int {
    month == 2 ? (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28) : [4, 6, 9, 11].contains(month) ? 30 : 31
}
/// 2026-04-01
func written(day: Int) -> String {
    let d = date(of: day)
    func padded(_ n: Int, _ width: Int) -> String { let s = String(n); return String(repeating: "0", count: max(0, width - s.count)) + s }
    return "\(padded(d.year, 4))-\(padded(d.month, 2))-\(padded(d.day, 2))"
}
func dayNumber(written: String) -> Int? {
    let parts = written.split(separator: "-").compactMap { Int($0) }
    return parts.count == 3 ? dayNumber(CalendarDate(year: parts[0], month: parts[1], day: parts[2])) : nil
}
