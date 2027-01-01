// The border between the game and life. Life (a package of its own, later) decides everything that happens. The game sees components and sends
// requests, and that is all that passes: no formula, no threshold and no "if it likes that" on this side.
//
// Names are those of the ontology without their prefix ("Action_Cuddle", "State_Hunger"), and stay words here. So something new in the
// ontology needs no new code in the game, only something to be said and seen for it.
import Foundation

/// Whole seconds since 1970, as the world of SIMULATION.md section 6 counts them from its own beginning.
public typealias Second = Int64
public typealias ID = Int

// What there is to see: components of section 16, as far as anybody can see or is told of them.

public struct Activity: Codable, Sendable, Equatable {
    public let id: ID, action: String
    /// Who does it. The caretaker is `Seen.caretaker`.
    public let doer: ID, other: ID?, thing: ID?, began: Second, ends: Second
    /// The sign it answers, if it does.
    public var answers: String?
    public init(id: ID, action: String, doer: ID, other: ID? = nil, thing: ID? = nil, began: Second, ends: Second, answers: String? = nil) {
        self.id = id; self.action = action; self.doer = doer; self.other = other; self.thing = thing; self.began = began; self.ends = ends; self.answers = answers
    }
}
public struct Being: Codable, Sendable, Equatable, Identifiable {
    public let id: ID
    public var name: String?, stage: String, hatched: Second?, place: String
    /// What it is doing, and what its caretaker is doing with it. Only one of the two goes on.
    public var activity: Activity?
    /// Only visible states, 0 to 1, and warning signs.
    public var states: [String: Double], signs: [String], traits: [String: Double]
    /// What has happened to it, the latest last.
    public var experiences: [Experience]
    public struct Experience: Codable, Sendable, Equatable { public let at: Second, event: String, place: String; public init(at: Second, event: String, place: String) { self.at = at; self.event = event; self.place = place } }
    public init(id: ID, name: String?, stage: String, hatched: Second?, place: String, activity: Activity? = nil, states: [String: Double] = [:], signs: [String] = [], traits: [String: Double] = [:], experiences: [Experience] = []) {
        self.id = id; self.name = name; self.stage = stage; self.hatched = hatched; self.place = place; self.activity = activity; self.states = states; self.signs = signs; self.traits = traits; self.experiences = experiences
    }
}
public struct Thing: Codable, Sendable, Equatable, Identifiable { public let id: ID, kind: String; public var place: String, heldBy: ID?; public init(id: ID, kind: String, place: String, heldBy: ID? = nil) { self.id = id; self.kind = kind; self.place = place; self.heldBy = heldBy } }
/// Something asked for that is over, or never began.
public struct Outcome: Codable, Sendable, Equatable {
    public enum End: String, Codable, Sendable { case completed = "Completed", interrupted = "Interrupted", declined = "Declined", failed = "Failed" }
    public let id: ID, action: String, other: ID?, at: Second, end: End
    public init(id: ID, action: String, other: ID?, at: Second, end: End) { self.id = id; self.action = action; self.other = other; self.at = at; self.end = end }
}

/// Everything there is to see at one second.
public struct Seen: Codable, Sendable, Equatable {
    public static let caretaker: ID = 0
    public var now: Second, beings: [Being], things: [Thing], outcomes: [Outcome]
    /// Receipts: which requests have been applied lately, whatever came of them. One that isn't among them by the end of its second is asked again.
    public var applied: [UUID]
    public init(now: Second, beings: [Being] = [], things: [Thing] = [], outcomes: [Outcome] = [], applied: [UUID] = []) { self.now = now; self.beings = beings; self.things = things; self.outcomes = outcomes; self.applied = applied }
}

// What can be asked.

/// What a caretaker can do. A test holds these names against ontology/samples/behavior.jsonld.
public enum Act: String, Codable, Sendable, CaseIterable {
    case raiseHand = "Action_RaiseHand", praise = "Action_Praise", cuddle = "Action_Cuddle", feed = "Action_Feed", wrapUp = "Action_WrapUp"
    case giveMedicine = "Action_GiveMedicine", brush = "Action_BrushCoat", playCatch = "Action_PlayCatch"
    case spoonFeed = "Action_SpoonFeed", dressWounds = "Action_DressWounds", holdClose = "Action_HoldClose"
    /// Calling, as a sign of its own, and the country's own word. The plan of the game has both, and the ontology doesn't yet.
    case call = "Action_Call", countrysWord = "Action_CountrysWord"
    static let notInTheOntology: [Act] = [.call, .countrysWord]
}

/// Where on the ground a finger was. Life knows only places such as the stream bank; where in it is for whoever draws.
public struct Spot: Codable, Sendable, Equatable {
    public var x, z: Double
    public init(_ x: Double, _ z: Double) { self.x = x; self.z = z }
}

/// One thing a player asks for (section 6, Inputs): the same id twice does nothing, and it takes effect at its second or the next that is left.
public struct Request: Codable, Sendable, Equatable, Identifiable {
    public enum What: Codable, Sendable, Equatable {
        /// thing: the kind it is done with. One that lies there is taken, and else a new one.
        case act(Act, other: ID?, thing: String?, howWell: Double?)
        case stop(Act)
        case name(ID, String)
    }
    public let id: UUID, at: Second, what: What, spot: Spot?
    public init(_ what: What, at: Second, spot: Spot? = nil, id: UUID = UUID()) { self.id = id; self.at = at; self.what = what; self.spot = spot }
}

/// Whoever lives the lives. What it saves is its own affair; the game only keeps the bytes.
public protocol Life: Sendable {
    init(saved: Data) throws
    func saved() throws -> Data
    var seen: Seen { get }
    /// Once applied, the same id does nothing. Until then it may be asked again.
    mutating func ask(_ r: Request)
    /// Lives until just before that second. Going back in time does nothing.
    mutating func live(until: Second)
}

/// Keeps a life beside the main thread, so that catching up on a week never holds up a picture.
public actor Keeper {
    private var life: any Life, open: [(request: Request, tries: Int)] = []
    /// Requests that were never applied, however often they were asked. There must be none, and whoever sees one should say so aloud.
    public private(set) var lost: [Request] = []
    public init(_ life: any Life) { self.life = life }
    public func ask(_ r: Request) { open.append((r, 1)); life.ask(r) }
    /// Nothing a player asked for gets lost silently: what has no receipt once its second is over is asked again.
    public func live(until s: Second) -> Seen {
        life.live(until: s); let seen = life.seen; var still: [(request: Request, tries: Int)] = []
        for o in open where !seen.applied.contains(o.request.id) {
            if o.request.at >= s { still.append(o) } else if o.tries < 5 { life.ask(o.request); still.append((o.request, o.tries + 1)) } else { lost.append(o.request) }
        }
        open = still; return seen
    }
    public func saved() throws -> Data { try life.saved() }
}
