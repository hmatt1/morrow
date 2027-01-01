// Everything one phone says to another once the two have found each other, written as JSON by the names of the ontology. What comes in is
// checked for its form and its limits before anything reads it. What a later version says in words this one lacks is passed over.

/// Something a pet would like to do with its guest.
public struct Wish: Hashable, Codable, Sendable {
    public let action: String, doneBy: Side, withThing: Int?
    public init(_ action: String, doneBy: Side, withThing: Int? = nil) { self.action = action; self.doneBy = doneBy; self.withThing = withThing }
}
/// The two do it, from now on.
public struct Begun: Hashable, Codable, Sendable {
    public let wish: Wish, eventNumber: Int, secondsIn: Int
}
/// How it ended for one of the two, as its own home says.
public struct Over: Hashable, Codable, Sendable {
    public let outcome: Outcome, lastedSeconds: Int
    /// How well its player did, if they played, and of a contest how well the pet did by itself.
    public let howWell: Double?, didWell: Double?
    /// Of what begins or ends a bond: which turn that was at in its home.
    public let bondTurns: Int?
    public init(_ outcome: Outcome, lastedSeconds: Int, howWell: Double? = nil, didWell: Double? = nil, bondTurns: Int? = nil) {
        self.outcome = outcome; self.lastedSeconds = lastedSeconds; self.howWell = howWell; self.didWell = didWell; self.bondTurns = bondTurns
    }
}

public enum Message: Equatable, Sendable {
    /// Who comes. The first that either says.
    case arrives(Arrival)
    /// What homes tell each other, to be given to `Home.hear`.
    case said(Said)
    /// What the two do together, to be given to `Doings.hear`.
    case wish(Wish), answer(Bool), begins(Begun), over(Over), brings(kind: String, seenLevels: [SeenLevel])
    /// How our pet looks by now: visible states and traits, warning signs, and what it is doing. Only to be drawn.
    case shows(seenLevels: [SeenLevel], signs: [String], doing: String?)
}

extension Message {
    public var json: Json {
        switch self {
        case .arrives(let arrival): .record(["arrives": arrival.json])
        case .said(let said): said.json
        case .wish(let wish): .record(["wish": wish.json])
        case .answer(let yes): .record(["answer": .bool(yes)])
        case .begins(let begun): .record(["begins": begun.wish.json, "eventNumber": .whole(begun.eventNumber), "secondsIn": .whole(begun.secondsIn)])
        case .over(let over):
            .record([
                "over": .text(over.outcome.rawValue), "lastedSeconds": .whole(over.lastedSeconds), "howWell": .number(over.howWell), "didWell": .number(over.didWell), "bondTurns": .whole(over.bondTurns),
            ])
        case .brings(let kind, let levels): .record(["brings": .text(kind), "seenLevels": .list(levels.map(\.json))])
        case .shows(let levels, let signs, let doing): .record(["shows": .list(levels.map(\.json)), "signs": .list(signs.map { .text($0) }), "doing": .text(doing)])
        }
    }

    /// What was said, or nil when this version has no such word.
    public init?(told j: Json, by book: Book) throws(Malformed) {
        if let arrival = j["arrives"] { self = .arrives(try Arrival(told: arrival, by: book)); return }
        if let wish = j["wish"] { self = .wish(try Wish(told: wish)); return }
        if let yes = j["answer"]?.asBool { self = .answer(yes); return }
        if let wish = j["begins"] { self = .begins(Begun(wish: try Wish(told: wish), eventNumber: try j.count("eventNumber"), secondsIn: try j.count("secondsIn"))); return }
        if j["over"] != nil {
            let outcome: Outcome = try j.choice("over")
            guard outcome == .completed || outcome == .interrupted else { throw Malformed("what has begun doesn't end like that") }
            self = .over(Over(outcome, lastedSeconds: try j.count("lastedSeconds"), howWell: try j.level("howWell"), didWell: try j.level("didWell"), bondTurns: j["bondTurns"] == nil ? nil : try j.count("bondTurns")))
            return
        }
        if j["brings"] != nil { self = .brings(kind: try j.name("brings"), seenLevels: try j.levels("seenLevels", book)); return }
        if j["shows"] != nil {
            let signs = (j["signs"]?.asList ?? []).compactMap(\.asText), doing = j["doing"] == nil ? nil : try j.name("doing")
            guard signs.count <= 50, signs.allSatisfy(Book.isName) else { throw Malformed("nobody shows such signs") }
            self = .shows(seenLevels: try j.levels("shows", book), signs: signs, doing: doing)
            return
        }
        guard let said = try Said(told: j, by: book) else { return nil }
        self = .said(said)
    }
}

extension Wish {
    var json: Json { .record(["action": .text(action), "doneBy": .text(doneBy.rawValue), "withThing": .whole(withThing)]) }
    init(told j: Json) throws(Malformed) { self.init(try j.name("action"), doneBy: try j.choice("doneBy"), withThing: j["withThing"] == nil ? nil : try j.count("withThing")) }
}

extension Said {
    public var json: Json {
        switch self {
        case .offer(let offer): .record(["offer": offer.json])
        case .yes(let pairing, let seal, let returns): .record(["approves": pairing.json, "seal": .text(seal), "returnsSeal": .text(returns)])
        case .no(let key): .record(["refuses": .text(key)])
        case .bond(let told): .record(["bond": told.json])
        case .event(let key, let event): .record(["shares": event.json, "visitKey": .text(key)])
        case .thing(let key, let thing): .record(["bringsAlong": thing.json, "visitKey": .text(key)])
        }
    }
    public init?(told j: Json, by book: Book) throws(Malformed) {
        if let offer = j["offer"] { self = .offer(try Offer(told: offer, by: book)) }
        else if let pairing = j["approves"] { self = .yes(try Pairing(told: pairing, by: book), seal: try j.seal("seal"), returns: j["returnsSeal"] == nil ? nil : try j.seal("returnsSeal")) }
        else if j["refuses"] != nil { self = .no(offerKey: try j.key("refuses")) }
        else if let told = j["bond"] { self = .bond(try BondTold(told: told, by: book)) }
        else if let event = j["shares"] { self = .event(visitKey: try j.key("visitKey"), try SharedEvent(told: event, by: book)) }
        else if let thing = j["bringsAlong"] { self = .thing(visitKey: try j.key("visitKey"), try VisitThing(told: thing, by: book)) }
        else { return nil }
    }
}

extension Json {
    fileprivate func name(_ field: String) throws(Malformed) -> String {
        let name = try text(field)
        guard Book.isName(name) else { throw Malformed("\(field) isn't the name of anything") }
        return name
    }
    fileprivate func key(_ field: String) throws(Malformed) -> String {
        let key = try text(field)
        guard Book.isKey(key) else { throw Malformed("\(field) isn't a key") }
        return key
    }
    fileprivate func seal(_ field: String) throws(Malformed) -> String {
        let seal = try text(field)
        guard seal.utf8.count == 64, [UInt8](hex: seal) != nil else { throw Malformed("\(field) isn't a seal") }
        return seal
    }
    fileprivate func count(_ field: String) throws(Malformed) -> Int {
        let n = try whole(field)
        guard 0...1_000_000 ~= n else { throw Malformed("\(field) is out of all proportion") }
        return n
    }
    fileprivate func level(_ field: String) throws(Malformed) -> Double? {
        guard self[field] != nil else { return nil }
        let x = try number(field)
        guard 0...1 ~= x else { throw Malformed("\(field) is no level") }
        return x
    }
    fileprivate func levels(_ field: String, _ book: Book) throws(Malformed) -> [SeenLevel] {
        guard let list = self[field]?.asList, list.count <= 200 else { throw Malformed("\(field) isn't what anybody shows") }
        var found: [SeenLevel] = []
        for one in list { found.append(try SeenLevel(told: one, by: book)) }
        return found
    }
}
