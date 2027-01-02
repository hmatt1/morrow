// simulation/sealing.py, and of simulation/world.py how a record is held: what comes from outside, in the one form that a save has, and the seal by which
// a world knows its own yes again (section 12).

/// Lists that have no order of their own, by what tells their entries apart. They are saved and sealed in that order, and plain names letter by letter.
/// After a dot it is a field of the record in that field.
private let inAnyOrder: [String: [String]] = [
    "did": ["influence", "feltBy"], "standings": ["rank"], "visitHours": ["hour"], "alleles": ["address"], "sprouts": ["address"], "blocks": ["block"], "events": ["eventNumber"], "howTheyDid": ["whichSide"],
    "thingsBrought": ["bringsAlong.thingNumber"], "lineages": ["key"], "showsPortraits": ["occasion", "stage"], "signsSeen": [], "partsSeen": ["block", "address", "onSide"],
    "committedDirections": ["block", "address", "onSide"], "committedJoins": ["block", "address", "onSide", "joinedBlock", "joinedAddress", "joinedSide"], "unknowns": ["unknownIn", "unknownName", "content"],
    "measures": ["channel"], "evidence": ["direction"], "inheritedLevels": ["quality"], "seenLevels": ["quantity"],
]
/// What says no more than leaving it out would, and isn't sealed. This may never change, or homes no longer know their own yeses.
private let saysNothing: Set<String> = ["mirrored", "disputed", "hasDied", "rolled"]

extension JSON {
    /// What puts keys of any sort in one order: nothing first, then numbers, then names.
    private static func comes(_ a: JSON, _ b: JSON) -> Bool? {
        func sort(_ v: JSON) -> Int { switch v { case .null: 0; case .int, .number, .flag: 1; default: 2 } }
        if sort(a) != sort(b) { return sort(a) < sort(b) }
        if let x = a.number, let y = b.number { return x == y ? nil : x < y }
        if let x = a.text, let y = b.text { return x == y ? nil : before(x, y) }
        return nil
    }
    func inside(_ path: String) -> JSON { path.split(separator: ".").reduce(self) { $0[String($1)] } }
    /// In the order in which a save has such a list.
    static func inOrder(_ all: [JSON], by: [String]) -> [JSON] {
        all.enumerated().sorted { a, b in
            if by.isEmpty { return comes(a.element, b.element) ?? (a.offset < b.offset) }
            for key in by { if let first = comes(a.element.inside(key), b.element.inside(key)) { return first } }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// As a world holds it: nothing that is missing, lists without an order in the one there is, and with the numbers the schema says.
    func held(_ book: Book) -> JSON {
        func one(_ value: JSON, _ name: String) -> JSON {
            switch value {
            case .record(let r): return .record(Dictionary(uniqueKeysWithValues: r.compactMap { key, v in v.isNull ? nil : (key, one(v, key)) }))
            case .list(let l): let all = l.map { one($0, name) }; return .list(inAnyOrder[name].map { JSON.inOrder(all, by: $0) } ?? all)
            case .int(let n): return book.doubles.contains(name) ? .number(Double(n)) : value
            default: return value
            }
        }
        return one(self, "")
    }

    /// The same without what says nothing.
    private var said: JSON {
        switch self {
        case .record(let r):
            return .record(Dictionary(uniqueKeysWithValues: r.compactMap { name, value in
                let one = value.said
                if one.isNull || one == .list([]) || (saysNothing.contains(name) && (one == .flag(false) || one.number == 0)) { return nil }
                return (name, one)
            }))
        case .list(let l): return .list(l.map(\.said))
        default: return self
        }
    }
    /// The one way to write it (RFC 8785): no space, names in the order of their UTF-16, numbers as ECMAScript writes them.
    private func canonical(_ out: inout [UInt8]) {
        func text(_ s: String) {
            out.append(0x22)
            for byte in s.utf8 {
                switch byte {
                case 0x22: out += [0x5c, 0x22]
                case 0x5c: out += [0x5c, 0x5c]
                case 0x08: out += Array("\\b".utf8)
                case 0x09: out += Array("\\t".utf8)
                case 0x0a: out += Array("\\n".utf8)
                case 0x0c: out += Array("\\f".utf8)
                case 0x0d: out += Array("\\r".utf8)
                case 0..<0x20: let hex = String(byte, radix: 16); out += Array(("\\u00" + (hex.count < 2 ? "0" : "") + hex).utf8)
                default: out.append(byte)
                }
            }
            out.append(0x22)
        }
        switch self {
        case .null: out += Array("null".utf8)
        case .flag(let b): out += Array((b ? "true" : "false").utf8)
        case .int(let n): out += Array(ecmaText(Double(n)).utf8)
        case .number(let x): out += Array(ecmaText(x).utf8)
        case .text(let s): text(s)
        case .list(let l): out.append(0x5b); for (i, one) in l.enumerated() { if i > 0 { out.append(0x2c) }; one.canonical(&out) }; out.append(0x5d)
        case .record(let r):
            out.append(0x7b)
            for (i, name) in r.keys.sorted(by: { $0.utf16.lexicographicallyPrecedes($1.utf16) }).enumerated() { if i > 0 { out.append(0x2c) }; text(name); out.append(0x3a); r[name]!.canonical(&out) }
            out.append(0x7d)
        }
    }
    /// What is sealed: a pairing as it was held, without what says nothing.
    var sealed: [UInt8] { var out: [UInt8] = []; said.canonical(&out); return out }
}

/// A number as ECMAScript writes it. The digits are the same everywhere, the fewest that still mean it. Only where the point goes differs.
func ecmaText(_ x: Double) -> String {
    if x == 0 { return "0" }
    let parts = x.magnitude.description.split(separator: "e"), number = parts[0].split(separator: ".", omittingEmptySubsequences: false)
    let rest = number.count > 1 ? String(number[1]) : "", all = String(number[0]) + rest, power = parts.count > 1 ? Int(parts[1].filter { $0 != "+" })! : 0
    let zeros = all.prefix { $0 == "0" }.count, point = number[0].count + power - zeros
    var digits = String(all.dropFirst(zeros)); while digits.hasSuffix("0") { digits.removeLast() }
    let sign = x < 0 ? "-" : "", n = digits.count
    if n <= point && point <= 21 { return sign + digits + String(repeating: "0", count: point - n) }
    if point > 0 && point <= 21 { return sign + digits.prefix(point) + "." + digits.dropFirst(point) }
    if point > -6 && point <= 0 { return sign + "0." + String(repeating: "0", count: -point) + digits }
    return sign + digits.prefix(1) + (n > 1 ? "." + digits.dropFirst() : "") + "e" + (point - 1 < 0 ? "-" : "+") + String(abs(point - 1))
}

/// HMAC-SHA-256 in letters. The key is the secret of a world as the text it is, in UTF-8, whatever it looks like.
func seal(_ text: [UInt8], _ secret: String) -> String {
    func bytes(_ hex: String) -> [UInt8] { let all = Array(hex.utf8); func digit(_ b: UInt8) -> UInt8 { b < 0x3a ? b - 0x30 : b - 0x57 }; return stride(from: 0, to: all.count, by: 2).map { digit(all[$0]) << 4 | digit(all[$0 + 1]) } }
    var key = Array(secret.utf8)
    if key.count > 64 { key = bytes(sha256(key)) }
    key += [UInt8](repeating: 0, count: 64 - key.count)
    return sha256(key.map { $0 ^ 0x5c } + bytes(sha256(key.map { $0 ^ 0x36 } + text)))
}
/// Whether they are the same, in a time that says nothing about where they differ.
func isSame(_ one: String, _ other: String) -> Bool { let a = Array(one.utf8), b = Array(other.utf8); return a.count == b.count && zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0 }
