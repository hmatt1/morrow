// What two homes agree on (ontology/schema/family/pairing.ttl): two offers, and what comes of them and of nothing else.

/// Whole seconds of one world's own clock.
public typealias Moment = Int

/// What one side brings: its parent, where that lives and comes from, and all it carries.
public struct Contribution: Hashable, Codable, Telling {
    public static let form = "Contribution"
    public var offerKey: String, parentKey: String, homeKey: String, worldKey: String, species: String
    public var lineages: [Lineage], firstSet: GeneSet, secondSet: GeneSet
    public init(offerKey: String, parentKey: String, homeKey: String, worldKey: String, species: String, lineages: [Lineage], firstSet: GeneSet, secondSet: GeneSet) {
        self.offerKey = offerKey; self.parentKey = parentKey; self.homeKey = homeKey; self.worldKey = worldKey; self.species = species
        self.lineages = lineages.sorted { $0.key < $1.key }; self.firstSet = firstSet; self.secondSet = secondSet
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(
            offerKey: try j.text("offerKey"), parentKey: try j.text("parentKey"), homeKey: try j.text("homeKey"), worldKey: try j.text("worldKey"),
            species: try j.text("species"), lineages: try j.all("lineages"), firstSet: try GeneSet(j.field("firstSet")), secondSet: try GeneSet(j.field("secondSet")))
        guard !offerKey.contains("+"), lineages.count <= Book.mostAncestors, Set(lineages.map(\.key)).count == lineages.count else { throw Malformed("an offer says something twice") }
    }
    public var json: Json {
        .record([
            "offerKey": .text(offerKey), "parentKey": .text(parentKey), "homeKey": .text(homeKey), "worldKey": .text(worldKey), "species": .text(species),
            "lineages": .list(lineages.map(\.json)), "firstSet": firstSet.json, "secondSet": secondSet.json,
        ])
    }
}

/// One player's yes: everything its home brings to a pairing in this visit.
public struct Offer: Hashable, Codable, Telling {
    public static let form = "Offer"
    public var brings: Contribution
    public let inVisit: String, pairedBy: String, rulesVersion: Int
    /// How long after the visit began. Of several of one home the last counts.
    public let secondsIn: Int
    public var offerKey: String { brings.offerKey }
    public init(_ brings: Contribution, inVisit: String, pairedBy: String, rulesVersion: Int, secondsIn: Int) {
        self.brings = brings; self.inVisit = inVisit; self.pairedBy = pairedBy; self.rulesVersion = rulesVersion; self.secondsIn = secondsIn
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(try Contribution(j.field("brings")), inVisit: try j.text("inVisit"), pairedBy: try j.text("pairedBy"), rulesVersion: try j.whole("rulesVersion"), secondsIn: try j.whole("secondsIn"))
        guard try j.text("offerKey") == offerKey else { throw Malformed("an offer brings another one") }
    }
    public var json: Json {
        .record([
            "offerKey": .text(offerKey), "brings": brings.json, "inVisit": .text(inVisit), "pairedBy": .text(pairedBy), "rulesVersion": .whole(rulesVersion),
            "secondsIn": .whole(secondsIn),
        ])
    }
}

/// What the rules said that two agreed under. They can change afterwards, and this doesn't.
public struct Terms: Hashable, Codable, Telling {
    public static let form = "Terms"
    public let offspring: String, notWithin: Int?, deepestBranching: Int, mostOccurrences: Int, additionsPerPassing: Int
    init(offspring: String, notWithin: Int?, _ limits: Rules.Limits) {
        self.offspring = offspring; self.notWithin = notWithin
        deepestBranching = limits.deepestBranching; mostOccurrences = limits.mostOccurrences; additionsPerPassing = limits.additionsPerPassing
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(
            offspring: try j.text("offspring"), notWithin: j["notWithin"]?.asWhole,
            Rules.Limits(mostOccurrences: try j.whole("mostOccurrences"), deepestBranching: try j.whole("deepestBranching"), additionsPerPassing: try j.whole("additionsPerPassing")))
    }
    public var json: Json {
        .record([
            "offspring": .text(offspring), "notWithin": .whole(notWithin), "deepestBranching": .whole(deepestBranching), "mostOccurrences": .whole(mostOccurrences),
            "additionsPerPassing": .whole(additionsPerPassing),
        ])
    }
}

/// One child, as it is before it begins.
public struct Offspring: Hashable, Codable, Telling {
    public static let form = "Offspring"
    public var childKey: String, geneticOrigin: String, forHome: String, species: String, firstSet: GeneSet, secondSet: GeneSet
    public init(childKey: String, geneticOrigin: String, forHome: String, species: String, firstSet: GeneSet, secondSet: GeneSet) {
        self.childKey = childKey; self.geneticOrigin = geneticOrigin; self.forHome = forHome; self.species = species; self.firstSet = firstSet; self.secondSet = secondSet
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(
            childKey: try j.text("childKey"), geneticOrigin: try j.text("geneticOrigin"), forHome: try j.text("forHome"), species: try j.text("species"),
            firstSet: try GeneSet(j.field("firstSet")), secondSet: try GeneSet(j.field("secondSet")))
    }
    public var json: Json {
        .record([
            "childKey": .text(childKey), "geneticOrigin": .text(geneticOrigin), "forHome": .text(forHome), "species": .text(species), "firstSet": firstSet.json,
            "secondSet": secondSet.json,
        ])
    }
}

/// Everything about one pairing, letter for letter the same in each home.
public struct Pairing: Hashable, Codable, Telling {
    public static let form = "Pairing"
    public var pairingKey: String, inVisit: String, pairedBy: String, rulesVersion: Int, terms: Terms
    public var firstSide: Contribution, secondSide: Contribution, children: [Offspring]

    public init(_ j: Json) throws(Malformed) {
        pairingKey = try j.text("pairingKey"); inVisit = try j.text("inVisit"); pairedBy = try j.text("pairedBy"); rulesVersion = try j.whole("rulesVersion")
        terms = try Terms(j.field("terms")); firstSide = try Contribution(j.field("firstSide")); secondSide = try Contribution(j.field("secondSide"))
        children = try j.all("children")
    }
    public var json: Json {
        .record([
            "pairingKey": .text(pairingKey), "inVisit": .text(inVisit), "pairedBy": .text(pairedBy), "rulesVersion": .whole(rulesVersion), "terms": terms.json,
            "firstSide": firstSide.json, "secondSide": secondSide.json, "children": .list(children.map(\.json)),
        ])
    }

    /// What comes of two offers. Nil when they don't go together: of two visits, under other rules, of one world, or of somebody nobody knows.
    public init?(_ one: Offer, _ other: Offer, by book: Book = .standard) {
        let (a, b) = one.brings.parentKey < other.brings.parentKey ? (one, other) : (other, one)
        guard a.inVisit == b.inVisit, a.pairedBy == b.pairedBy, a.rulesVersion == b.rulesVersion, a.brings.worldKey != b.brings.worldKey, a.offerKey != b.offerKey,
            let rules = book.rules[a.rulesVersion], let way = rules.pairings[a.pairedBy],
            let one = rules.species[a.brings.species], let other = rules.species[b.brings.species]
        else { return nil }
        let limits = Rules.Limits(
            mostOccurrences: max(one.mostOccurrences, other.mostOccurrences), deepestBranching: max(one.deepestBranching, other.deepestBranching),
            additionsPerPassing: max(one.additionsPerPassing, other.additionsPerPassing))
        let key = "\(a.offerKey)+\(b.offerKey)"
        pairingKey = key; inVisit = a.inVisit; pairedBy = a.pairedBy; rulesVersion = a.rulesVersion
        terms = Terms(offspring: way.offspring, notWithin: way.notWithin, limits)
        firstSide = a.brings; secondSide = b.brings
        children = [a.brings, b.brings].enumerated().map { i, side in
            let origin = "\(key)/origin/\(way.offspring == "Twins" ? 1 : i + 1)"
            func passed(_ from: Contribution, _ which: String) -> GeneSet {
                Passing(rules: rules, limits: limits, origin: origin, which: which).on(from.firstSet, from.secondSet)
            }
            return Offspring(
                childKey: "\(key)/child/\(i + 1)", geneticOrigin: origin, forHome: side.homeKey,
                species: drawn(origin, "species") < 0.5 ? a.brings.species : b.brings.species, firstSet: passed(a.brings, "First"), secondSet: passed(b.brings, "Second"))
        }
    }

    /// The offers it says it came from.
    var offers: [Offer] { [firstSide, secondSide].map { Offer($0, inVisit: inVisit, pairedBy: pairedBy, rulesVersion: rulesVersion, secondsIn: 0) } }
    /// Whether it follows from its two offers, letter for letter. Otherwise it was damaged, and who knows what it said.
    public func holdsTogether(by book: Book = .standard) -> Bool { Pairing(offers[0], offers[1], by: book) == self }

    /// The side of a world, when exactly one of the two is that.
    public func side(of world: String) -> Contribution? {
        (firstSide.worldKey == world) == (secondSide.worldKey == world) ? nil : firstSide.worldKey == world ? firstSide : secondSide
    }
    func besides(_ world: String) -> Contribution { firstSide.worldKey == world ? secondSide : firstSide }
    public func child(of home: String) -> Offspring? { children.first { $0.forHome == home } }
    func has(_ offerKey: String) -> Bool { firstSide.offerKey == offerKey || secondSide.offerKey == offerKey }

    /// What proves a world's yes, and only that world can make or check: it takes its secret, which nobody is ever told.
    func seal(with secret: [UInt8]) -> String { Sha256.hmac(key: secret, json.canonical).hex }
}
