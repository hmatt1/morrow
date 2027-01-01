// A visit (ontology/schema/family/visits.ttl): who comes, what the two do, and what they do it with. Whatever both keep names the two by side.

public enum Side: String, Codable, Sendable, CaseIterable {
    case first = "First", second = "Second"
    public var other: Side { self == .first ? .second : .first }
}
public enum Outcome: String, Codable, Sendable { case completed = "Completed", interrupted = "Interrupted", declined = "Declined", failed = "Failed" }

/// What a visitor's own world tells of it. Its looks and portraits have the form of an Appearance and of Portraits. Whoever draws them reads them.
public struct Introduction: Equatable, Telling {
    public static let form = "Introduction"
    public let key: String, lineages: [Lineage], looks: Json, showsPortraits: [Json]
    public init(key: String, lineages: [Lineage], looks: Json, showsPortraits: [Json] = []) {
        self.key = key; self.lineages = lineages.sorted { $0.key < $1.key }; self.looks = looks; self.showsPortraits = showsPortraits
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(key: try j.text("key"), lineages: try j.all("lineages"), looks: try j.field("looks"), showsPortraits: j["showsPortraits"]?.asList ?? [])
        guard lineages.contains(where: { $0.key == key }) else { throw Malformed("it doesn't say where the guest itself comes from") }
        guard lineages.count <= Book.mostAncestors, ([looks] + showsPortraits.compactMap { $0["looks"] }).allSatisfy({ ($0["partsSeen"]?.asList?.count ?? 0) <= Book.mostParts }), showsPortraits.count <= 32 else {
            throw Malformed("nobody has that many parts, portraits or ancestors")
        }
    }
    public var json: Json {
        .record(["key": .text(key), "lineages": .list(lineages.map(\.json)), "looks": looks, "showsPortraits": .some(showsPortraits)])
    }
    /// What its player calls it, without anything that isn't a letter one could write on a collar.
    public var name: String? {
        let plain = (looks["nameShown"]?.asText ?? "").unicodeScalars.filter { !$0.properties.isDefaultIgnorableCodePoint && $0.properties.generalCategory != .control && $0.properties.generalCategory != .lineSeparator && $0.properties.generalCategory != .paragraphSeparator }
        let name = String(String(String.UnicodeScalarView(plain)).prefix(Book.longestName))
        return name.allSatisfy(\.isWhitespace) ? nil : name
    }
}

/// The first thing each phone says to the other once both players have shown that it is them.
public struct Arrival: Equatable, Sendable {
    public let introduces: Introduction, homeKey: String, worldKey: String, branch: String
    /// Which versions of the rules it still pairs under, and its newest.
    public let rules: [Int]
    /// Its part of the visitKey, from true chance.
    public let part: String
    public init(introduces: Introduction, homeKey: String, worldKey: String, branch: String, rules: [Int], part: String) {
        self.introduces = introduces; self.homeKey = homeKey; self.worldKey = worldKey; self.branch = branch; self.rules = rules; self.part = part
    }
    public init(told j: Json, by book: Book) throws(Malformed) {
        self.init(
            introduces: try Introduction(told: j.field("introduces"), by: book), homeKey: try j.text("homeKey"), worldKey: try j.text("worldKey"), branch: try j.text("branch"),
            rules: (j["rules"]?.asList ?? []).compactMap(\.asWhole), part: try j.text("part"))
        guard [homeKey, worldKey, branch, part].allSatisfy({ Book.isKey($0) && $0.utf8.count <= 200 && !$0.contains("+") }), 1...100 ~= rules.count, rules.allSatisfy({ $0 > 0 }) else {
            throw Malformed("it doesn't say where it comes from")
        }
    }
    public var json: Json {
        .record([
            "introduces": introduces.json, "homeKey": .text(homeKey), "worldKey": .text(worldKey), "branch": .text(branch), "rules": .list(rules.map { .number(Double($0)) }),
            "part": .text(part),
        ])
    }
}

/// A visit begins. It names the run of our own app that it is with, and in any other it does nothing.
public struct Meet: Equatable, Sendable {
    public let visitKey: String, ourPet: String, ourSide: Side, ourHomeKey: String, ourRun: String
    public let introduces: Introduction, theirWorldKey: String, theirBranch: String, theirHomeKey: String
    /// The newest rules both know. Without any in common it is the older of their newest, and the two can play but not pair.
    public let commonRules: Int, canPair: Bool
    public init(visitKey: String, ourPet: String, ourSide: Side, ourHomeKey: String, ourRun: String, introduces: Introduction, theirWorldKey: String, theirBranch: String, theirHomeKey: String, commonRules: Int, canPair: Bool) {
        self.visitKey = visitKey; self.ourPet = ourPet; self.ourSide = ourSide; self.ourHomeKey = ourHomeKey; self.ourRun = ourRun; self.introduces = introduces
        self.theirWorldKey = theirWorldKey; self.theirBranch = theirBranch; self.theirHomeKey = theirHomeKey; self.commonRules = commonRules; self.canPair = canPair
    }
    /// What each phone makes of what the two told each other. Both come to the same key and to different sides.
    public init(ours: Arrival, theirs: Arrival, ourRun: String) throws(Malformed) {
        guard ours.part != theirs.part else { throw Malformed("it says what we said") }
        let isFirst = ours.part < theirs.part, common = Set(ours.rules).intersection(theirs.rules).max()
        self.init(
            visitKey: isFirst ? "\(ours.part)+\(theirs.part)" : "\(theirs.part)+\(ours.part)", ourPet: ours.introduces.key, ourSide: isFirst ? .first : .second, ourHomeKey: ours.homeKey, ourRun: ourRun,
            introduces: theirs.introduces, theirWorldKey: theirs.worldKey, theirBranch: theirs.branch, theirHomeKey: theirs.homeKey, commonRules: common ?? min(ours.rules.max()!, theirs.rules.max()!), canPair: common != nil)
    }
}

/// How one of the two did in what they played, as its own home says.
public struct SideDid: Hashable, Codable, Telling {
    public static let form = "SideDid"
    public let whichSide: Side, howWell: Double?, didWell: Double?
    public init(whichSide: Side, howWell: Double? = nil, didWell: Double? = nil) { self.whichSide = whichSide; self.howWell = howWell; self.didWell = didWell }
    public init(_ j: Json) throws(Malformed) { self.init(whichSide: try j.choice("whichSide"), howWell: j["howWell"]?.asNumber, didWell: j["didWell"]?.asNumber) }
    public var json: Json { .record(["whichSide": .text(whichSide.rawValue), "howWell": .number(howWell), "didWell": .number(didWell)]) }
}

/// One thing the two did, as both agree it was.
public struct SharedEvent: Hashable, Codable, Telling {
    public static let form = "SharedEvent"
    public var eventNumber: Int, played: String, doneBy: Side, outcome: Outcome, secondsIn: Int, lastedSeconds: Int
    public var withThing: Int?
    public var bondTurns: Int?
    public var didBetter: Side?
    public var howTheyDid: [SideDid]
    public init(eventNumber: Int, played: String, doneBy: Side, outcome: Outcome, secondsIn: Int, lastedSeconds: Int, withThing: Int? = nil, bondTurns: Int? = nil, didBetter: Side? = nil, howTheyDid: [SideDid] = []) {
        self.eventNumber = eventNumber; self.played = played; self.doneBy = doneBy; self.outcome = outcome; self.secondsIn = secondsIn; self.lastedSeconds = lastedSeconds
        self.withThing = withThing; self.bondTurns = bondTurns; self.didBetter = didBetter
        self.howTheyDid = howTheyDid.sorted { $0.whichSide.rawValue < $1.whichSide.rawValue }
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(
            eventNumber: try j.whole("eventNumber"), played: try j.text("played"), doneBy: try j.choice("doneBy"), outcome: try j.choice("outcome"), secondsIn: try j.whole("secondsIn"),
            lastedSeconds: try j.whole("lastedSeconds"), withThing: j["withThing"]?.asWhole, bondTurns: j["bondTurns"]?.asWhole, didBetter: j["didBetter"]?.asText.flatMap(Side.init), howTheyDid: try j.all("howTheyDid"))
        guard eventNumber >= 1, Set(howTheyDid.map(\.whichSide)).count == howTheyDid.count else { throw Malformed("an event says something twice") }
    }
    public var json: Json {
        .record([
            "eventNumber": .whole(eventNumber), "played": .text(played), "doneBy": .text(doneBy.rawValue), "outcome": .text(outcome.rawValue), "secondsIn": .whole(secondsIn),
            "lastedSeconds": .whole(lastedSeconds), "withThing": .whole(withThing), "bondTurns": .whole(bondTurns), "didBetter": .text(didBetter?.rawValue), "howTheyDid": .some(howTheyDid.map(\.json)),
        ])
    }

    /// Who did better in a contest, worked out on each phone by itself: by how well each did, and by a chance made of the visit, the event and
    /// the side (section 8). If it comes out equal, the First.
    public static func better(visit: String, event: Int, first: Double, second: Double, luck: Double) -> Side {
        func came(_ side: Side, _ well: Double) -> Double { (1 - luck) * well + luck * drawn(visit, "\(event)", side.rawValue) }
        return came(.first, first) >= came(.second, second) ? .first : .second
    }
}

public struct SeenLevel: Hashable, Codable, Telling {
    public static let form = "SeenLevel"
    public let quantity: String, level: Double
    public init(_ quantity: String, _ level: Double) { self.quantity = quantity; self.level = level }
    public init(_ j: Json) throws(Malformed) { self.init(try j.text("quantity"), try j.number("level")) }
    public var json: Json { .record(["quantity": .text(quantity), "level": .number(level)]) }
}

/// Something one of the two shares, the same on both phones. It changes no hands, and has no id in here.
public struct VisitThing: Hashable, Codable, Telling {
    public static let form = "VisitThing"
    public let thingNumber: Int, broughtKind: String, broughtBySide: Side, seenLevels: [SeenLevel]
    public init(thingNumber: Int, broughtKind: String, broughtBySide: Side, seenLevels: [SeenLevel] = []) {
        self.thingNumber = thingNumber; self.broughtKind = broughtKind; self.broughtBySide = broughtBySide; self.seenLevels = seenLevels.sorted { $0.quantity < $1.quantity }
    }
    public init(_ j: Json) throws(Malformed) {
        self.init(thingNumber: try j.whole("thingNumber"), broughtKind: try j.text("broughtKind"), broughtBySide: try j.choice("broughtBySide"), seenLevels: try j.all("seenLevels"))
        guard thingNumber >= 1 else { throw Malformed("the first thing is 1") }
    }
    public var json: Json {
        .record(["thingNumber": .whole(thingNumber), "broughtKind": .text(broughtKind), "broughtBySide": .text(broughtBySide.rawValue), "seenLevels": .some(seenLevels.map(\.json))])
    }
}

/// One meeting, as this world keeps it.
public struct Visit: Codable, Sendable, Equatable {
    public let visitKey: String, serial: Int, ourPet: String, ourSide: Side, ourHomeKey: String
    public let guest: String, theirHomeKey: String, theirWorldKey: String, theirBranch: String, commonRules: Int, canPair: Bool
    public let startSecond: Moment
    public internal(set) var endedSecond: Moment?
    /// Everything both agreed on that got here, in the order of its number, and how many of them have been begun.
    public internal(set) var events: [SharedEvent] = [], eventsPlayed = 0
    public internal(set) var things: [VisitThing] = []
    public var isUnderWay: Bool { endedSecond == nil }

    init(_ meet: Meet, serial: Int, at second: Moment) {
        visitKey = meet.visitKey; self.serial = serial; ourPet = meet.ourPet; ourSide = meet.ourSide; ourHomeKey = meet.ourHomeKey; guest = meet.introduces.key
        theirHomeKey = meet.theirHomeKey; theirWorldKey = meet.theirWorldKey; theirBranch = meet.theirBranch; commonRules = meet.commonRules; canPair = meet.canPair; startSecond = second
    }
}
