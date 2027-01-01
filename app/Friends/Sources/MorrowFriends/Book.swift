// What homes go by as they agree: each version of the rules this phone still pairs under, and the form of everything that is told. All of it
// comes from the ontology, by tools/golden.py, and nothing is decided here.
import Foundation

/// One version of the rules, as far as two homes need it.
public struct Rules: Codable, Sendable, Equatable {
    public struct Limits: Codable, Sendable, Equatable { public var mostOccurrences: Int, deepestBranching: Int, additionsPerPassing: Int }
    public struct Gene: Codable, Sendable, Equatable { public var expression: String, unmatched: String, combining: String, since: Int }
    public struct BlockKind: Codable, Sendable, Equatable { public var since: Int, expression: String? }
    public struct Quality: Codable, Sendable, Equatable { public var goesRound: Bool, isDirection: Bool, isClearness: Bool, since: Int }
    public struct Factor: Codable, Sendable, Equatable { public var gene: String, curve: String, inverted: Bool }
    public struct Mutation: Codable, Sendable, Equatable {
        public var name: String, does: String, appliesTo: String, chance: Double, size: Double
        public var onlyTo: [String]
        public var scaledBy: [Factor]
    }
    public struct Way: Codable, Sendable, Equatable { public var offspring: String, notWithin: Int? }
    public struct Bond: Codable, Sendable, Equatable { public var begins: Bool, notWithin: Int? }

    public var version: Int
    public var species: [String: Limits], blocks: [String: BlockKind], genes: [String: Gene], qualities: [String: Quality]
    public var regions: [String: Int]
    /// In the order of their names, which is that in which shifts are added up.
    public var mutations: [Mutation]
    /// By the name of its definition: a way of pairing.
    public var pairings: [String: Way]
    /// By action: how much of who does better in a contest is luck.
    public var contests: [String: Double]
    /// By action: what it does to a bond.
    public var bonds: [String: Bond]
    public var partnersAtOnce: Int, bondsKeptDays: Double

    func since(_ name: String) -> Int {
        blocks[name]?.since ?? genes[name]?.since ?? qualities[name]?.since ?? regions[name] ?? version
    }
}

public struct Book: Sendable {
    /// What one field of a class can say, by the schema.
    struct Field: Codable, Sendable {
        /// key, text, name, choice, flag, number or nested
        let kind: String
        // Each on its own line: what Swift 6.4 makes of `var a: Int?, b: Int` by itself doesn't read b.
        let required: Bool?
        let many: Bool?
        let of: String?
        let choices: [String]?
        let whole: Bool?
        let low: Double?
        let high: Double?
    }
    struct File: Codable { var rules: [Rules], forms: [String: [String: Field]] }

    public var rules: [Int: Rules]
    let forms: [String: [String: Field]]

    /// The one that comes with this version of the game.
    public static let standard: Book = {
        let file = Bundle.module.url(forResource: "rules", withExtension: "json")!
        return try! Book(reading: Data(contentsOf: file))
    }()

    init(reading data: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        rules = Dictionary(uniqueKeysWithValues: file.rules.map { ($0.version, $0) })
        forms = file.forms
    }
    /// The same with other rules, to try something out.
    public func with(_ some: [Rules]) -> Book {
        var book = self
        book.rules = Dictionary(uniqueKeysWithValues: some.map { ($0.version, $0) })
        return book
    }

    public var newest: Rules { rules[rules.keys.max()!]! }
    public var versions: [Int] { rules.keys.sorted() }

    // ---- The form of what is told ----

    /// The longest a key can be. The longest there are are addresses: each time something copied is copied again, a whole genetic origin is
    /// put before its address.
    static let longestKey = 16_384
    /// The longest name a friend's pet can bring. Whoever draws it has room for no more.
    static let longestName = 64
    /// The most parts of a guest that are drawn: twice as many as any body has by today's rules. And the most ancestors somebody is told with.
    static let mostParts = 260, mostAncestors = 600

    /// Whether something has the form the ontology gives it: no field too many, none missing, and each within its limits. That what it says
    /// makes sense isn't asked here.
    public func check(_ json: Json, _ form: String) throws(Malformed) {
        guard let fields = forms[form] else { throw Malformed("nobody knows the form of \(form)") }
        guard case .object(let said) = json else { throw Malformed("\(form) isn't a record") }
        if let other = said.keys.first(where: { fields[$0] == nil }) { throw Malformed("\(form) has no \(other.prefix(40))") }
        for (name, field) in fields {
            guard let value = said[name] else {
                if field.required == true { throw Malformed("\(form).\(name) is missing") }
                continue
            }
            if field.many == true {
                guard case .list(let list) = value else { throw Malformed("\(form).\(name) isn't a list") }
                for one in list { try check(one, field, "\(form).\(name)") }
            } else { try check(value, field, "\(form).\(name)") }
        }
    }

    private func check(_ value: Json, _ field: Field, _ what: String) throws(Malformed) {
        let fits = switch (field.kind, value) {
        case ("key", .text(let text)): Book.isKey(text)
        case ("name", .text(let text)): Book.isName(text)
        case ("text", .text): true
        case ("choice", .text(let text)): field.choices?.contains(text) == true
        case ("flag", .bool): true
        case ("number", .number(let x)):
            x >= field.low ?? -.infinity && x <= field.high ?? .infinity && (field.whole != true || (x == x.rounded() && x.magnitude < 9007199254740992))
        case ("nested", .object): true
        default: false
        }
        guard fits else { throw Malformed("\(what) says something it can't") }
        if field.kind == "nested" { try check(value, field.of!) }
    }

    /// Keys are compared letter by letter, on every phone alike. So they are made of plain signs, of which there is only one of each.
    static func isKey(_ text: String) -> Bool { 1...longestKey ~= text.utf8.count && text.utf8.allSatisfy { 0x21...0x7e ~= $0 } }
    /// The name of a definition.
    static func isName(_ text: String) -> Bool {
        3...120 ~= text.utf8.count && text.utf8.contains(0x5f) && text.utf8.allSatisfy { 48...57 ~= $0 || 65...90 ~= $0 || 97...122 ~= $0 || $0 == 0x5f }
    }
}
