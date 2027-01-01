// Reading JSON, and writing it letter for letter as Python's json.dumps(..., sort_keys=True) does. So a print of a save says whether two worlds are
// the same, whichever language they were lived in.

public enum JSON: Sendable, Equatable {
    case null, flag(Bool), int(Int), number(Double), text(String), list([JSON]), record([String: JSON])

    public subscript(_ name: String) -> JSON { if case .record(let r) = self { r[name] ?? .null } else { .null } }
    public var isNull: Bool { self == .null }
    public var flag: Bool? { if case .flag(let b) = self { b } else { nil } }
    public var int: Int? { if case .int(let n) = self { n } else { nil } }
    public var number: Double? { switch self { case .number(let x): x; case .int(let n): Double(n); default: nil } }
    public var text: String? { if case .text(let s) = self { s } else { nil } }
    public var list: [JSON] { if case .list(let l) = self { l } else { [] } }
    public var record: [String: JSON] { if case .record(let r) = self { r } else { [:] } }
    public var texts: [String] { list.compactMap(\.text) }
}

public struct Unreadable: Error, CustomStringConvertible {
    public let description: String
    public init(_ why: String) { description = why }
}

// ---- Reading ----

extension JSON {
    public init(reading bytes: [UInt8]) throws {
        self = try bytes.withUnsafeBufferPointer { room in
            var reader = Reader(room: room)
            let value = try reader.value(deep: 0)
            reader.blanks()
            guard reader.at == room.count else { throw Unreadable("there is more after the end, at byte \(reader.at)") }
            return value
        }
    }
}

private struct Reader {
    let room: UnsafeBufferPointer<UInt8>
    var at = 0

    mutating func blanks() { while at < room.count, room[at] == 0x20 || (room[at] >= 0x09 && room[at] <= 0x0d) { at += 1 } }
    func wrong(_ what: String) -> Unreadable { Unreadable("\(what) at byte \(at)") }

    mutating func value(deep: Int) throws -> JSON {
        guard deep < 200 else { throw wrong("too deep") }
        blanks()
        guard at < room.count else { throw wrong("it ends too soon") }
        switch room[at] {
        case UInt8(ascii: "{"):
            at += 1
            var found: [String: JSON] = [:]
            blanks()
            if at < room.count, room[at] == UInt8(ascii: "}") { at += 1; return .record(found) }
            while true {
                blanks()
                let name = try text()
                blanks()
                try expect(UInt8(ascii: ":"))
                found[name] = try value(deep: deep + 1)
                blanks()
                if at < room.count, room[at] == UInt8(ascii: ",") { at += 1; continue }
                try expect(UInt8(ascii: "}"))
                return .record(found)
            }
        case UInt8(ascii: "["):
            at += 1
            var found: [JSON] = []
            blanks()
            if at < room.count, room[at] == UInt8(ascii: "]") { at += 1; return .list(found) }
            while true {
                found.append(try value(deep: deep + 1))
                blanks()
                if at < room.count, room[at] == UInt8(ascii: ",") { at += 1; continue }
                try expect(UInt8(ascii: "]"))
                return .list(found)
            }
        case UInt8(ascii: "\""): return .text(try text())
        case UInt8(ascii: "t"): try word("true"); return .flag(true)
        case UInt8(ascii: "f"): try word("false"); return .flag(false)
        case UInt8(ascii: "n"): try word("null"); return .null
        default: return try number()
        }
    }
    mutating func expect(_ byte: UInt8) throws {
        guard at < room.count, room[at] == byte else { throw wrong("expected \(Character(UnicodeScalar(byte)))") }
        at += 1
    }
    mutating func word(_ w: StaticString) throws {
        for i in 0..<w.utf8CodeUnitCount { guard at < room.count, room[at] == w.utf8Start[i] else { throw wrong("expected \(w)") }; at += 1 }
    }
    mutating func number() throws -> JSON {
        let start = at
        var isWhole = true
        while at < room.count {
            switch room[at] {
            case 0x30...0x39, UInt8(ascii: "-"), UInt8(ascii: "+"): break
            case UInt8(ascii: "."), UInt8(ascii: "e"), UInt8(ascii: "E"): isWhole = false
            default:
                return try made(start, isWhole)
            }
            at += 1
        }
        return try made(start, isWhole)
    }
    func made(_ start: Int, _ isWhole: Bool) throws -> JSON {
        let digits = String(decoding: UnsafeBufferPointer(rebasing: room[start..<at]), as: UTF8.self)
        if isWhole, let n = Int(digits) { return .int(n) }
        guard let x = Double(digits), x.isFinite else { throw wrong("no number") }
        return .number(x)
    }
    mutating func text() throws -> String {
        try expect(UInt8(ascii: "\""))
        let start = at
        while at < room.count, room[at] != UInt8(ascii: "\""), room[at] != UInt8(ascii: "\\") { at += 1 }
        guard at < room.count else { throw wrong("a text without an end") }
        if room[at] == UInt8(ascii: "\"") {
            let s = String(decoding: UnsafeBufferPointer(rebasing: room[start..<at]), as: UTF8.self)
            at += 1
            return s
        }
        var bytes = Array(room[start..<at]), high: UInt32 = 0
        func add(_ scalar: UInt32) { if let u = Unicode.Scalar(scalar) { bytes.append(contentsOf: Array(String(Character(u)).utf8)) } }
        while at < room.count {
            let byte = room[at]
            at += 1
            if byte == UInt8(ascii: "\"") { return String(decoding: bytes, as: UTF8.self) }
            if byte != UInt8(ascii: "\\") { bytes.append(byte); continue }
            guard at < room.count else { break }
            let kind = room[at]
            at += 1
            switch kind {
            case UInt8(ascii: "n"): bytes.append(0x0a)
            case UInt8(ascii: "t"): bytes.append(0x09)
            case UInt8(ascii: "r"): bytes.append(0x0d)
            case UInt8(ascii: "b"): bytes.append(0x08)
            case UInt8(ascii: "f"): bytes.append(0x0c)
            case UInt8(ascii: "u"):
                guard at + 4 <= room.count, let unit = UInt32(String(decoding: UnsafeBufferPointer(rebasing: room[at..<at + 4]), as: UTF8.self), radix: 16) else { throw wrong("no letter") }
                at += 4
                if unit >= 0xd800 && unit < 0xdc00 { high = unit } else if unit >= 0xdc00 && unit < 0xe000 && high != 0 { add(0x10000 + (high - 0xd800) << 10 + (unit - 0xdc00)); high = 0 } else { add(unit) }
            default: bytes.append(kind)
            }
        }
        throw wrong("a text without an end")
    }
}

// ---- Writing ----

/// Text as Python writes JSON: names in order, ", " and ": " between, nothing but ASCII, and numbers as repr() has them.
public struct Written {
    public var bytes: [UInt8] = []
    private var first = true
    public init() {}

    @inline(__always) mutating func raw(_ s: StaticString) { bytes.append(contentsOf: UnsafeBufferPointer(start: s.utf8Start, count: s.utf8CodeUnitCount)) }
    mutating func raw(_ s: String) { bytes.append(contentsOf: s.utf8) }
    private mutating func comma() { if first { first = false } else { bytes.append(0x2c); bytes.append(0x20) } }

    mutating func record(_ inside: (inout Written) -> Void) { bytes.append(0x7b); first = true; inside(&self); bytes.append(0x7d); first = false }
    mutating func list<S: Sequence>(_ all: S, _ one: (inout Written, S.Element) -> Void) {
        bytes.append(0x5b)
        first = true
        for each in all { comma(); one(&self, each); first = false }
        bytes.append(0x5d)
        first = false
    }
    /// What comes next belongs to this name.
    @inline(__always) mutating func name(_ n: StaticString) { comma(); bytes.append(0x22); raw(n); raw("\": ") }
    mutating func name(_ n: String) { comma(); put(n); raw(": ") }

    mutating func put(_ n: Int) {
        if n < 0 { bytes.append(0x2d) }
        var left = n.magnitude, start = bytes.count
        repeat { bytes.append(UInt8(0x30 + left % 10)); left /= 10 } while left > 0
        var end = bytes.count - 1
        while start < end { bytes.swapAt(start, end); start += 1; end -= 1 }
    }
    mutating func put(_ b: Bool) { if b { raw("true") } else { raw("false") } }
    mutating func put(_ x: Double) { raw(pythonText(x)) }
    mutating func put(_ s: String) {
        bytes.append(0x22)
        for byte in s.utf8 where byte < 0x20 || byte > 0x7e || byte == 0x22 || byte == 0x5c { slow(s); bytes.append(0x22); return }
        bytes.append(contentsOf: s.utf8)
        bytes.append(0x22)
    }
    private mutating func slow(_ s: String) {
        for unit in s.utf16 {
            switch unit {
            case 0x22: raw("\\\"")
            case 0x5c: raw("\\\\")
            case 0x0a: raw("\\n")
            case 0x0d: raw("\\r")
            case 0x09: raw("\\t")
            case 0x0c: raw("\\f")
            case 0x08: raw("\\b")
            case 0x20...0x7e: bytes.append(UInt8(unit))
            default:
                raw("\\u")
                let letters = String(unit, radix: 16)
                raw(String(repeating: "0", count: 4 - letters.count) + letters)
            }
        }
    }
    public mutating func put(_ value: JSON) {
        switch value {
        case .null: raw("null")
        case .flag(let b): put(b)
        case .int(let n): put(n)
        case .number(let x): put(x)
        case .text(let s): put(s)
        case .list(let l): list(l) { $0.put($1) }
        case .record(let r): record { out in for name in r.keys.sorted(by: before) { out.name(name); out.put(r[name]!) } }
        }
    }
}

/// Whether one name comes before another as Python orders them: by code points.
func before(_ a: String, _ b: String) -> Bool { a.unicodeScalars.lexicographicallyPrecedes(b.unicodeScalars) }

/// A number as Python's repr() writes it. Both take the fewest digits that still mean the very same number. Only where the point goes differs,
/// for very large ones.
func pythonText(_ x: Double) -> String {
    let text = x.description
    guard let e = text.firstIndex(of: "e"), text[text.index(after: e)] != "-" else { return text }
    var digits = String(text[..<e].filter { $0 != "." && $0 != "-" })
    let power = Int(text[text.index(after: e)...].filter { $0 != "+" })!
    if power >= 16 { let rest = digits.dropFirst(); return (x < 0 ? "-" : "") + digits.prefix(1) + (rest.isEmpty || rest == "0" ? "" : "." + rest) + "e+" + String(power) }
    if digits.count < power + 1 { digits += String(repeating: "0", count: power + 1 - digits.count) }
    let split = digits.index(digits.startIndex, offsetBy: power + 1), after = digits[split...]
    return (x < 0 ? "-" : "") + digits[..<split] + "." + (after.isEmpty ? "0" : after)
}
