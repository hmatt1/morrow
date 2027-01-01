// Who is related to whom, by keys alone, as tools/morrow_ontology/kinship.py has it. What isn't known, or is told in two ways, is unknown, and
// unknown isn't unrelated.

/// Where one individual comes from, as homes tell each other: its parents, or the world it was founded in. With neither nobody knows.
public struct Lineage: Hashable, Codable, Telling {
    public static let form = "ToldLineage"
    public let key: String
    public var firstParentKey: String?
    public var secondParentKey: String?
    public var geneticOrigin: String?
    public var foundedIn: String?
    public var disputed: Bool

    public init(key: String, parents: (first: String, second: String)? = nil, geneticOrigin: String? = nil, foundedIn: String? = nil, disputed: Bool = false) {
        self.key = key; firstParentKey = parents?.first; secondParentKey = parents?.second
        self.geneticOrigin = geneticOrigin; self.foundedIn = foundedIn; self.disputed = disputed
    }
    public init(_ j: Json) throws(Malformed) {
        let first = j["firstParentKey"]?.asText, second = j["secondParentKey"]?.asText
        guard (first == nil) == (second == nil), first == nil || first != second else { throw Malformed("nobody has only one parent") }
        self.init(key: try j.text("key"), parents: first.map { ($0, second!) }, geneticOrigin: j["geneticOrigin"]?.asText, foundedIn: j["foundedIn"]?.asText, disputed: j["disputed"]?.asBool ?? false)
        guard first == nil || foundedIn == nil else { throw Malformed("a founder has no parents") }
    }
    public var json: Json {
        .record([
            "key": .text(key), "firstParentKey": .text(firstParentKey), "secondParentKey": .text(secondParentKey), "geneticOrigin": .text(geneticOrigin),
            "foundedIn": .text(foundedIn), "disputed": disputed ? .bool(true) : nil,
        ])
    }

    private var toldParents: [String]? { firstParentKey.map { [$0, secondParentKey!] } ?? (foundedIn == nil ? nil : []) }
    /// Its parents, none for a founder, and nil when that isn't known or is told in two ways.
    var parents: [String]? { disputed ? nil : toldParents }
    /// The one conception its genome came from.
    var origin: String? { geneticOrigin ?? (foundedIn == nil ? nil : key) }

    /// The same with what is told besides. What was learned first stays. Where the two contradict each other it is disputed, for good.
    mutating func learn(_ told: Lineage) {
        let parents = toldParents.map(Set.init), others = told.toldParents.map(Set.init)
        disputed = disputed || told.disputed || (parents != nil && others != nil && parents != others) || (origin != nil && told.origin != nil && origin != told.origin)
        geneticOrigin = origin ?? told.origin
        if geneticOrigin == key, foundedIn != nil || told.foundedIn != nil { geneticOrigin = nil }
        if toldParents == nil { firstParentKey = told.firstParentKey; secondParentKey = told.secondParentKey; foundedIn = told.foundedIn }
    }
}

public enum Kinship: Sendable { case related, unknown, apart }

public struct Lineages: Codable, Sendable, Equatable {
    public private(set) var known: [String: Lineage] = [:]
    public init(_ some: [Lineage] = []) { learn(some) }

    public mutating func learn(_ some: [Lineage]) {
        for told in some { if known[told.key] == nil { known[told.key] = told } else { known[told.key]!.learn(told) } }
    }

    /// Whether two share anybody, or a genetic origin, within so many generations back, each being generation 0 of its own.
    public func relation(_ one: String, _ other: String, within: Int) -> Kinship {
        let a = forebears(of: one, within), b = forebears(of: other, within)
        if !a.keys.isDisjoint(with: b.keys) || !a.origins.isDisjoint(with: b.origins) { return .related }
        return a.isComplete && b.isComplete ? .apart : .unknown
    }

    private func forebears(of key: String, _ within: Int) -> (keys: Set<String>, origins: Set<String>, isComplete: Bool) {
        var keys: Set = [key], frontier: Set = [key], isComplete = true
        for _ in 0..<within {
            var next: Set<String> = []
            for one in frontier { if let parents = known[one]?.parents { next.formUnion(parents) } else { isComplete = false } }
            frontier = next
            keys.formUnion(next)
        }
        // Somebody of unknown origin could be the twin of anyone, in the last generation too.
        let everyone = keys.map { known[$0] }
        isComplete = isComplete && everyone.allSatisfy { $0?.origin != nil && $0?.disputed == false }
        return (keys, Set(everyone.compactMap { $0?.origin }), isComplete)
    }

    /// What is known of somebody and so many generations before, in the order of their keys.
    public func told(of key: String, within: Int) -> [Lineage] {
        var found: [String: Lineage] = [:], frontier = [key]
        for _ in 0...within {
            for one in frontier { found[one] = known[one] }
            frontier = Set(frontier.flatMap { known[$0]?.parents ?? [] }).filter { found[$0] == nil }
            if frontier.isEmpty { break }
        }
        return found.values.sorted { $0.key < $1.key }
    }
}
