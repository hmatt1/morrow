// Between a life and a visit: what `Hosting` and `Home` of app/Friends need of whoever lives here, and what life is told of what came of it. Life itself
// knows nothing of MorrowFriends, and MorrowFriends nothing of life. Between them it is JSON by the names of the ontology.
import MorrowFriends

/// Who of ours meets a guest, and of which world they are.
public struct Visitor: Sendable {
    public let pet: Hosting.Pet, lineages: [MorrowFriends.Lineage]
    public let worldKey: String, run: String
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
        worldKey = try text("worldKey"); run = try text("run"); secret = Array(try text("secret").utf8)
    }

    /// The `Home` that goes with this world, and has its key and its secret: a new one, or the one that was kept if it is of this very world. Nobody else may
    /// draw them, or a seal would belong to somebody who doesn't exist. What `kept` was of another world is of no use to this one.
    public func home(_ kept: Home? = nil, at now: Moment) -> Home {
        var home = kept.flatMap { $0.worldKey == worldKey ? $0 : nil } ?? Home(worldKey: worldKey, secret: secret, run: run)
        if home.run != run { home.goOn(run: run, at: now) }
        if !home.ours.contains(pet.parent.key) { home.ours.append(pet.parent.key) }
        home.learn(lineages)
        return home
    }
}

extension Home {
    /// What life is told of an egg that both homes have agreed on, for `Keeper.tell`. It can be told as often as one likes. Nil as long as it isn't final.
    public func tells(of egg: Offspring) -> [UInt8]? {
        approval(of: egg.childKey).map { Json.record(["approves": $0.approves.json, "seal": .text($0.seal), "returnsSeal": .text($0.returnsSeal)]).canonical }
    }
}
