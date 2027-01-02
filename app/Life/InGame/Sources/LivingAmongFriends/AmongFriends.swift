// Between a life and a visit: what `Hosting` and `Home` of app/Friends need of whoever lives here, and what life is told of what came of it. Life itself
// knows nothing of MorrowFriends, and MorrowFriends nothing of life. Between them it is JSON by the names of the ontology.
import MorrowFriends

/// Who of ours meets a guest, and of which world they are.
public struct Visitor: Sendable {
    public let pet: Hosting.Pet, lineages: [MorrowFriends.Lineage]
    public let worldKey: String, run: String
    /// Everybody of this world who lives here or ever did, and who of them has died, by their keys.
    public let ours: [String], dead: [String]
    /// Who ever was whose partner, as this life has it.
    private let bonds: [(one: String, other: String, turns: Int, together: Moment, apart: Moment)]
    private let secret: [UInt8]
    public struct Missing: Error { public let name: String }

    /// From what `Life.introduces` says. Throws if that isn't all of it.
    public init(_ introduced: [UInt8]) throws {
        let j = try Json(reading: introduced)
        func field(_ name: String) throws -> Json { guard let one = j[name] else { throw Missing(name: name) }; return one }
        func text(_ name: String) throws -> String { guard let one = try field(name).asText else { throw Missing(name: name) }; return one }
        pet = Hosting.Pet(Parent(key: try text("key"), species: try text("species"), firstSet: try GeneSet(field("firstSet")), secondSet: try GeneSet(field("secondSet"))),
                          homeKey: try text("homeKey"), branch: try text("branch"), looks: try field("looks"), hasRoom: j["hasRoom"]?.asBool ?? false)
        lineages = try (j["lineages"]?.asList ?? []).map { try MorrowFriends.Lineage($0) }
        ours = (j["ours"]?.asList ?? []).compactMap(\.asText); dead = (j["dead"]?.asList ?? []).compactMap(\.asText)
        bonds = (j["bonds"]?.asList ?? []).compactMap { b in
            guard let one = b["one"]?.asText, let other = b["other"]?.asText, let turns = b["turns"]?.asNumber, let together = b["together"]?.asNumber, let apart = b["apart"]?.asNumber else { return nil }
            return (one, other, Int(turns), Moment(together), Moment(apart))
        }
        worldKey = try text("worldKey"); run = try text("run"); secret = Array(try text("secret").utf8)
    }

    /// The `Home` that goes with this world, and has its key and its secret: a new one, or the one that was kept if it is of this very world. Nobody else may
    /// draw them, or a seal would belong to somebody who doesn't exist. What `kept` was of another world is of no use to this one.
    public func home(_ kept: Home? = nil, at now: Moment) -> Home {
        var home = kept.flatMap { $0.worldKey == worldKey ? $0 : nil } ?? Home(worldKey: worldKey, secret: secret, run: run)
        if home.run != run { home.goOn(run: run, at: now) }
        for key in ours + [pet.parent.key] where !home.ours.contains(key) { home.ours.append(key) }
        home.dead = dead
        home.learn(lineages)
        for b in bonds { home.lived(b.one, b.other, turns: b.turns, together: b.together, apart: b.apart, at: now) }
        return home
    }
}

/// What goes on in the mind of ours during a visit, as its life says at one moment (`Household.mind`). Ask for it again every second or so. Before life has thought of the guest at all it wants
/// nothing and joins in with nothing.
public struct LivedMind: Mind {
    private var want: Want?, doable: Set<String> = [], welcome: Set<String> = [], lasting: [String: Int] = [:], longest: [String: Int] = [:], well: [String: Double] = [:], wellAsOther: [String: Double] = [:]
    public private(set) var wouldHaveYoung = false
    public init() {}
    public init(_ told: [UInt8]) throws {
        let j = try Json(reading: told)
        func names(_ name: String) -> Set<String> { Set((j[name]?.asList ?? []).compactMap(\.asText)) }
        func numbers(_ name: String) -> [String: Double] { if case .object(let all)? = j[name] { all.compactMapValues(\.asNumber) } else { [:] } }
        want = j["wants"]?.asText.map { Want($0, with: j["with"]?.asText) }; doable = names("could"); welcome = names("joins")
        lasting = numbers("lasts").mapValues { Int($0) }; longest = numbers("longest").mapValues { Int($0) }; well = numbers("well"); wellAsOther = numbers("wellAsOther"); wouldHaveYoung = j["wouldHaveYoung"]?.asBool ?? false
    }
    /// Once: then it has said so, and it thinks anew.
    public mutating func wants() -> Want? { defer { want = nil }; return want }
    public func joins(_ action: String) -> Bool { welcome.contains(action) }
    public func could(_ action: String) -> Bool { doable.contains(action) }
    public func lasts(_ action: String, isOurs: Bool) -> Int { (isOurs ? lasting : longest)[action] ?? 1 }
    public func doesWell(_ action: String, isOurs: Bool) -> Double { (isOurs ? well : wellAsOther)[action] ?? 0 }
    /// Life is told of it (`Hosting.takeTells`).
    public func lived(_ event: SharedEvent) {}
}

extension Hosting.Tells {
    /// The same for `Keeper.tell`, by the names of the ontology. Ours is named by its key, and a thing of ours by its kind: which one that is, and where, only life knows.
    public var told: [UInt8] {
        let said: Json = switch self {
        case .meets(let m):
            .record(["visitKey": .text(m.visitKey), "ourPet": .text(m.ourPet), "ourSide": .text(m.ourSide.rawValue), "ourRun": .text(m.ourRun), "introduces": m.introduces.json, "theirWorldKey": .text(m.theirWorldKey),
                     "theirBranch": .text(m.theirBranch), "theirHomeKey": .text(m.theirHomeKey), "commonRules": .number(Double(m.commonRules))])
        case .bond(let told): told.json
        case .brings(let thing, let visit, let isOurs): .record(["visitKey": .text(visit), "bringsAlong": thing.json, "ourThing": isOurs ? .text(thing.broughtKind) : nil])
        case .did(let event, let visit, let levels):
            .record(["visitKey": .text(visit), "shares": event.json, "seenLevels": Self.each(levels)])
        case .ends(let visit): .record(["endsVisit": .text(visit)])
        }
        return said.canonical
    }
    /// Each once, whatever the other phone has said.
    private static func each(_ levels: [SeenLevel]) -> Json? {
        var all: [String: SeenLevel] = [:]; for one in levels { all[one.quantity] = one }
        return all.isEmpty ? nil : .list(all.keys.sorted().map { all[$0]!.json })
    }
}

extension Home {
    /// What life is told of an egg that both homes have agreed on, for `Keeper.tell`. It can be told as often as one likes. Nil as long as it isn't final.
    public func tells(of egg: Offspring) -> [UInt8]? {
        approval(of: egg.childKey).map { Json.record(["approves": $0.approves.json, "seal": .text($0.seal), "returnsSeal": .text($0.returnsSeal)]).canonical }
    }
}
