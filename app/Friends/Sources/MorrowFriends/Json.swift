// JSON as it is sealed and told: written in one way only (RFC 8785), and read by somebody who trusts nobody.

public enum Json: Sendable, Equatable {
    case null, bool(Bool), number(Double), text(String), list([Json]), object([String: Json])

    /// A record. What is missing is left out.
    public static func record(_ fields: KeyValuePairs<String, Json?>) -> Json {
        var found: [String: Json] = [:]
        for (name, value) in fields { if let value { found[name] = value } }
        return .object(found)
    }
    static func text(_ one: String?) -> Json? { one.map { .text($0) } }
    static func number(_ one: Double?) -> Json? { one.map { .number($0) } }
    static func whole(_ one: Int?) -> Json? { one.map { .number(Double($0)) } }
    /// Nothing for a list without anything in it: that says no more than leaving it out.
    static func some(_ list: [Json]) -> Json? { list.isEmpty ? nil : .list(list) }
}

/// Why something that was told can't be read.
public struct Malformed: Error, Equatable, Sendable {
    public let why: String
    init(_ why: String) { self.why = why }
}

// ---- Written ----

extension Json {
    /// The one way to write it: no space, names in the order of their UTF-16, numbers as ECMAScript writes them.
    public var canonical: [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(1024)
        write(to: &out)
        return out
    }

    private func write(to out: inout [UInt8]) {
        switch self {
        case .null: out += Array("null".utf8)
        case .bool(let yes): out += Array((yes ? "true" : "false").utf8)
        case .number(let x): out += Array(Json.written(x).utf8)
        case .text(let text): Json.write(text, to: &out)
        case .list(let list):
            out.append(0x5b)
            for (i, one) in list.enumerated() {
                if i > 0 { out.append(0x2c) }
                one.write(to: &out)
            }
            out.append(0x5d)
        case .object(let fields):
            out.append(0x7b)
            for (i, name) in fields.keys.sorted(by: { $0.utf16.lexicographicallyPrecedes($1.utf16) }).enumerated() {
                if i > 0 { out.append(0x2c) }
                Json.write(name, to: &out)
                out.append(0x3a)
                fields[name]!.write(to: &out)
            }
            out.append(0x7d)
        }
    }

    private static func write(_ text: String, to out: inout [UInt8]) {
        out.append(0x22)
        for byte in text.utf8 {
            switch byte {
            case 0x22: out += [0x5c, 0x22]
            case 0x5c: out += [0x5c, 0x5c]
            case 0x08: out += [0x5c, 0x62]
            case 0x09: out += [0x5c, 0x74]
            case 0x0a: out += [0x5c, 0x6e]
            case 0x0c: out += [0x5c, 0x66]
            case 0x0d: out += [0x5c, 0x72]
            case 0..<0x20: out += Array("\\u00".utf8) + Array([byte].hex.utf8)
            default: out.append(byte)
            }
        }
        out.append(0x22)
    }

    /// A number as ECMAScript writes it. Both languages find the same shortest digits, and differ only in where the point goes.
    static func written(_ x: Double) -> String {
        precondition(x.isFinite, "JSON has no such number")
        if x == 0 { return "0" }
        let parts = "\(x.magnitude)".split(separator: "e")
        let sides = parts[0].split(separator: ".", omittingEmptySubsequences: false)
        var digits = Array((sides[0] + (sides.count > 1 ? sides[1] : "")).utf8)
        var point = sides[0].utf8.count + (parts.count > 1 ? Int(parts[1])! : 0)  // how many digits stand before the point
        while digits.count > 1, digits.first == 48 { digits.removeFirst(); point -= 1 }
        while digits.count > 1, digits.last == 48 { digits.removeLast() }
        let all = String(decoding: digits, as: UTF8.self), n = digits.count, sign = x < 0 ? "-" : ""
        func zeros(_ n: Int) -> String { String(repeating: "0", count: n) }
        if n <= point, point <= 21 { return sign + all + zeros(point - n) }
        if 0 < point, point <= 21 { return sign + all.prefix(point) + "." + all.dropFirst(point) }
        if -6 < point, point <= 0 { return sign + "0." + zeros(-point) + all }
        let power = point - 1, rest = all.dropFirst()
        return sign + all.prefix(1) + (rest.isEmpty ? "" : "." + rest) + "e" + (power < 0 ? "-" : "+") + "\(abs(power))"
    }
}

// ---- Read ----

extension Json {
    /// How deep anything that homes tell each other is nested, and then some.
    static let deepest = 24

    public init(reading bytes: [UInt8]) throws(Malformed) {
        var reader = Reader(bytes: bytes)
        self = try reader.value(depth: 0)
        reader.space()
        guard reader.at == bytes.count else { throw Malformed("there is more after the end") }
    }

    private struct Reader {
        let bytes: [UInt8]
        var at = 0

        var next: UInt8? { at < bytes.count ? bytes[at] : nil }

        mutating func space() { while let c = next, c == 0x20 || c == 0x0a || c == 0x0d || c == 0x09 { at += 1 } }

        mutating func take(_ c: UInt8) throws(Malformed) {
            guard next == c else { throw Malformed("it breaks off or goes wrong at \(at)") }
            at += 1
        }

        mutating func word(_ word: String, _ means: Json) throws(Malformed) -> Json {
            for c in word.utf8 { try take(c) }
            return means
        }

        mutating func value(depth: Int) throws(Malformed) -> Json {
            guard depth < Json.deepest else { throw Malformed("it is nested too deep") }
            space()
            switch next {
            case 0x7b: return try object(depth)
            case 0x5b: return try list(depth)
            case 0x22: return .text(try text())
            case 0x74: return try word("true", .bool(true))
            case 0x66: return try word("false", .bool(false))
            case 0x6e: return try word("null", .null)
            default: return .number(try number())
            }
        }

        mutating func object(_ depth: Int) throws(Malformed) -> Json {
            var found: [String: Json] = [:]
            try take(0x7b)
            space()
            if next == 0x7d { at += 1; return .object([:]) }
            while true {
                space()
                let name = try text()
                guard found[name] == nil else { throw Malformed("it says \(name.prefix(40)) twice") }
                space()
                try take(0x3a)
                found[name] = try value(depth: depth + 1)
                space()
                if next == 0x2c { at += 1; continue }
                try take(0x7d)
                return .object(found)
            }
        }

        mutating func list(_ depth: Int) throws(Malformed) -> Json {
            var found: [Json] = []
            try take(0x5b)
            space()
            if next == 0x5d { at += 1; return .list([]) }
            while true {
                found.append(try value(depth: depth + 1))
                space()
                if next == 0x2c { at += 1; continue }
                try take(0x5d)
                return .list(found)
            }
        }

        mutating func number() throws(Malformed) -> Double {
            let from = at
            func isDigit(_ c: UInt8?) -> Bool { c.map { 48...57 ~= $0 } ?? false }
            func digits(_ me: inout Reader) throws(Malformed) {
                guard isDigit(me.next) else { throw Malformed("it breaks off or goes wrong at \(me.at)") }
                while isDigit(me.next) { me.at += 1 }
            }
            if next == 0x2d { at += 1 }
            if next == 48 { at += 1 } else { try digits(&self) }
            if next == 0x2e { at += 1; try digits(&self) }
            if next == 0x65 || next == 0x45 {
                at += 1
                if next == 0x2b || next == 0x2d { at += 1 }
                try digits(&self)
            }
            guard at - from <= 64, let x = Double(String(decoding: bytes[from..<at], as: UTF8.self)), x.isFinite else {
                throw Malformed("there is a number nobody can read")
            }
            return x == 0 ? 0 : x
        }

        mutating func text() throws(Malformed) -> String {
            try take(0x22)
            var out: [UInt8] = []
            while let c = next, c != 0x22 {
                at += 1
                guard c >= 0x20 else { throw Malformed("a text has a sign in it that none may have") }
                guard c == 0x5c else { out.append(c); continue }
                guard let escaped = next else { break }
                at += 1
                switch escaped {
                case 0x22, 0x5c, 0x2f: out.append(escaped)
                case 0x62: out.append(0x08)
                case 0x66: out.append(0x0c)
                case 0x6e: out.append(0x0a)
                case 0x72: out.append(0x0d)
                case 0x74: out.append(0x09)
                case 0x75:
                    var code = UInt32(try four())
                    if 0xd800..<0xdc00 ~= code {
                        try take(0x5c)
                        try take(0x75)
                        let low = UInt32(try four())
                        guard 0xdc00..<0xe000 ~= low else { throw Malformed("a text has half a sign in it") }
                        code = 0x10000 + (code - 0xd800) << 10 + (low - 0xdc00)
                    }
                    guard let scalar = Unicode.Scalar(code) else { throw Malformed("a text has half a sign in it") }
                    out += Array(String(Character(scalar)).utf8)
                default: throw Malformed("a text has a sign in it that none may have")
                }
            }
            try take(0x22)
            guard let text = String(validating: out, as: UTF8.self) else { throw Malformed("a text isn't UTF-8") }
            return text
        }

        mutating func four() throws(Malformed) -> UInt16 {
            guard at + 4 <= bytes.count, let code = UInt16(String(decoding: bytes[at..<(at + 4)], as: UTF8.self), radix: 16), bytes[at] != 0x2b
            else { throw Malformed("a text has a sign in it that none may have") }
            at += 4
            return code
        }
    }
}

// ---- Records ----

/// Something homes tell each other, by the names of the ontology.
public protocol Telling: Sendable {
    /// Its class in the ontology, by which its form is checked.
    static var form: String { get }
    init(_ json: Json) throws(Malformed)
    var json: Json { get }
}

extension Telling {
    /// Reads what somebody else says: first whether it has the form of the ontology, then what it says.
    public init(told json: Json, by book: Book) throws(Malformed) {
        try book.check(json, Self.form)
        try self.init(json)
    }
}

extension Json {
    public subscript(_ name: String) -> Json? { if case .object(let fields) = self { fields[name] } else { nil } }
    public var asText: String? { if case .text(let text) = self { text } else { nil } }
    public var asNumber: Double? { if case .number(let x) = self { x } else { nil } }
    var asWhole: Int? { asNumber.flatMap { Int(exactly: $0) } }
    public var asBool: Bool? { if case .bool(let yes) = self { yes } else { nil } }
    public var asList: [Json]? { if case .list(let list) = self { list } else { nil } }

    func text(_ name: String) throws(Malformed) -> String { try must(self[name]?.asText, name) }
    func number(_ name: String) throws(Malformed) -> Double { try must(self[name]?.asNumber, name) }
    func whole(_ name: String) throws(Malformed) -> Int { try must(self[name]?.asWhole, name) }
    func field(_ name: String) throws(Malformed) -> Json { try must(self[name], name) }
    func all<T: Telling>(_ name: String) throws(Malformed) -> [T] {
        var found: [T] = []
        for one in self[name]?.asList ?? [] { found.append(try T(one)) }
        return found
    }
    func choice<T: RawRepresentable>(_ name: String) throws(Malformed) -> T where T.RawValue == String { try must(T(rawValue: text(name)), name) }
    private func must<T>(_ found: T?, _ name: String) throws(Malformed) -> T {
        guard let found else { throw Malformed("\(name) is missing or says something else") }
        return found
    }
}
