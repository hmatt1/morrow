// The border between the game and life. Life (app/Life, by way of app/Life/InGame) decides everything that happens. The game sees components and sends
// requests, and that is all that passes: no formula, no threshold and no "if it likes that" on this side.
//
// Names are those of the ontology without their prefix ("Action_Cuddle", "State_Hunger"), and stay words here. So something new in the
// ontology needs no new code in the game, only something to be said and seen for it.
import Foundation
import enum MorrowBeasts.Touched

/// Whole seconds since 1970, as the world of SIMULATION.md section 6 counts them from its own beginning.
public typealias Second = Int64
/// The number of a being, a thing or an activity. Never call a type of the core `ID`: inside everything `Identifiable` that is already the name of the
/// type of its own id, and files that are compiled apart took the one or the other (README.md, "One trap").
public typealias EntityID = Int

/// The id of a request: 128 bits of chance.
public struct Ticket: Codable, Sendable, Hashable {
    public let a, b: UInt64
    public init() { a = .random(in: .min ... .max); b = .random(in: .min ... .max) }
    public init(a: UInt64, b: UInt64) { self.a = a; self.b = b }
}

// What there is to see: components of section 16, as far as anybody can see or is told of them.

public struct Activity: Codable, Sendable, Equatable {
    public let id: EntityID, action: String
    /// Who does it. The caretaker is `Seen.caretaker`.
    public let doer: EntityID, other: EntityID?, thing: EntityID?, began: Second, ends: Second
    /// The sign it answers, if it does.
    public var answers: String?
    public init(id: EntityID, action: String, doer: EntityID, other: EntityID? = nil, thing: EntityID? = nil, began: Second, ends: Second, answers: String? = nil) {
        self.id = id; self.action = action; self.doer = doer; self.other = other; self.thing = thing; self.began = began; self.ends = ends; self.answers = answers
    }
}
public struct Being: Codable, Sendable, Equatable, Identifiable {
    public let id: EntityID
    public var name: String?, stage: String, hatched: Second?, place: String
    /// What it is doing, and what its caretaker is doing with it. Only one of the two goes on.
    public var activity: Activity?
    /// Only visible states, 0 to 1, and warning signs.
    public var states: [String: Double], signs: [String], traits: [String: Double]
    /// What has happened to it, the latest last.
    public var experiences: [Experience]
    /// says: what life itself has to say of it, in its own words.
    public struct Experience: Codable, Sendable, Equatable { public let at: Second, event: String, place: String, says: String?; public init(at: Second, event: String, place: String, says: String? = nil) { self.at = at; self.event = event; self.place = place; self.says = says } }

    // What else there is to know of it. All of it is empty until life knows it, and then it is on the pages.

    /// An illness it has, or, without a name, that it is near the end of a long life. seen: the player has been shown that, and life knows it.
    public struct Ailing: Codable, Sendable, Equatable { public let illness: String?, sign: String, since: Second; public var seen: Bool; public init(illness: String?, sign: String, since: Second, seen: Bool = false) { self.illness = illness; self.sign = sign; self.since = since; self.seen = seen } }
    public var ails: [Ailing] = []
    /// What it holds on to, the dearest first: a kind of thing or place, somebody's number as text, or `you`. when: the happening or the state at which it goes there.
    public struct Close: Codable, Sendable, Equatable { public static let you = "You"; public let what: String, when: String?; public init(_ what: String, when: String? = nil) { self.what = what; self.when = when } }
    public var close: [Close] = []
    /// A sign, and what it has learned to do then. Both are actions.
    public struct Trick: Codable, Sendable, Equatable { public let sign, answer: String; public init(sign: String, answer: String) { self.sign = sign; self.answer = answer } }
    public var tricks: [Trick] = []
    /// When its looks were kept: as an egg, as it hatched, at each stage.
    public struct Look: Codable, Sendable, Equatable { public let at: Second, stage: String; public init(at: Second, stage: String) { self.at = at; self.stage = stage } }
    public var looks: [Look] = []
    /// It has died: of an illness, or else of old age. accompanied: whether its player was there that evening, if that is known.
    public struct Death: Codable, Sendable, Equatable { public let at: Second, illness: String?, accompanied: Bool?; public init(at: Second, illness: String?, accompanied: Bool? = nil) { self.at = at; self.illness = illness; self.accompanied = accompanied } }
    public var death: Death?
    /// The line it is a founder of, such as `Line_Whisk`. Nil for whoever has parents, and as long as life knows of no lines.
    public var line: String?
    /// What it has made up its mind to do, such as to come when it is called, and from when on it will be its `activity`: a second before that, or for as long as it
    /// takes to get there. Whoever draws can begin with it at once. It has no id yet, and now and then it comes to nothing.
    public var next: Activity?
    /// What one could do with it at this moment, each with every kind of thing that is good for it.
    public var offers: [Offered] = []
    public func offer(_ a: Act, thing: String? = nil) -> Offered? { offers.first { $0.act == a && (thing == nil || $0.thing == thing) } }
    /// What lies on it and warms it, such as its blanket, and until when. It is on it for just as long, whatever it has in its hands.
    public struct Wrapped: Codable, Sendable, Equatable { public let thing: EntityID, act: Act, until: Second; public init(thing: EntityID, act: Act, until: Second) { self.thing = thing; self.act = act; self.until = until } }
    public var wrapped: [Wrapped] = []
    public var nearItsEnd: Bool { ails.contains { $0.illness == nil } }
    public init(id: EntityID, name: String?, stage: String, hatched: Second?, place: String, activity: Activity? = nil, states: [String: Double] = [:], signs: [String] = [], traits: [String: Double] = [:], experiences: [Experience] = []) {
        self.id = id; self.name = name; self.stage = stage; self.hatched = hatched; self.place = place; self.activity = activity; self.states = states; self.signs = signs; self.traits = traits; self.experiences = experiences
    }
}
/// states: what can be seen of it, 0 to 1, such as how whole it still is.
public struct Thing: Codable, Sendable, Equatable, Identifiable { public let id: EntityID, kind: String; public var place: String, heldBy: EntityID?, states: [String: Double] = [:]; public init(id: EntityID, kind: String, place: String, heldBy: EntityID? = nil) { self.id = id; self.kind = kind; self.place = place; self.heldBy = heldBy } }
/// Somebody of the family, wherever they live and whether or not they still do.
public struct Kin: Codable, Sendable, Equatable, Identifiable {
    public let id: EntityID, name: String?, parents: [EntityID], born: Second
    public var died = false
    /// Which country they live in here, or with whom if that is a friend. says: what life has to say of them, such as whose ears they have.
    public var country: String?, with: String?, says: String?
    public init(id: EntityID, name: String?, parents: [EntityID] = [], born: Second, died: Bool = false, country: String? = nil, with: String? = nil, says: String? = nil) { self.id = id; self.name = name; self.parents = parents; self.born = born; self.died = died; self.country = country; self.with = with; self.says = says }
}
extension Seen {
    /// What there is to see of it in one country. Where somebody lives the family says; home is where everybody else does.
    /// Things lie where they lay, and aren't seen from another country; what one has in one's own hand is where one is.
    public func there(_ country: String, home: String = "wind") -> Seen {
        var s = self; s.beings = beings.filter { b in (family.first { $0.id == b.id }?.country ?? home) == country }
        // Whoever stands in for life knows only the places of Wind country, by whose names every country has its own (`Place.spots`). Then all of it is here.
        if s.beings.contains(where: { b in Ring.country(of: b.place).map { $0 != country } ?? false }) { return s }
        s.things = things.filter { t in t.heldBy == Self.caretaker || Ring.country(of: t.place).map { $0 == country } ?? true }; return s
    }
    /// The country to look into: the one where somebody was last, as long as anybody is there of whom one hasn't taken leave. Else where the first of the
    /// others is, such as the next egg.
    public func goesOn(in last: String, parted: [EntityID]) -> String {
        let left = beings.filter { !parted.contains($0.id) }; func country(_ b: Being) -> String { family.first { $0.id == b.id }?.country ?? last }
        return left.contains { country($0) == last } ? last : left.first.map(country) ?? last
    }
    /// Whether somebody of ours lives there, so that one can go and see them.
    public func lives(in country: String, home: String = "wind") -> Bool { !there(country, home: home).beings.isEmpty }
}
/// Something asked for that is over, or never began.
public struct Outcome: Codable, Sendable, Equatable {
    public enum End: String, Codable, Sendable { case completed = "Completed", interrupted = "Interrupted", declined = "Declined", failed = "Failed" }
    public let id: EntityID, action: String, other: EntityID?, at: Second, end: End
    public init(id: EntityID, action: String, other: EntityID?, at: Second, end: End) { self.id = id; self.action = action; self.other = other; self.at = at; self.end = end }
}

/// Something that changes or has changed about somebody: a state, and by how much. isGood: whether that is for the better. Nil: nobody can say. isSeen: it is
/// one of those in `Being.states`. Warmth isn't: one can say that it gets warm, but there is no level of it to show.
public struct Change: Codable, Sendable, Equatable { public let state: String, by: Double, isGood: Bool?, isSeen: Bool; public init(state: String, by: Double, isGood: Bool? = nil, isSeen: Bool = true) { self.state = state; self.by = by; self.isGood = isGood; self.isSeen = isSeen } }
/// What it expects more of since, or less. about: `you`, a kind of thing or an action. after: the sign that the action answered.
public struct Learned: Codable, Sendable, Equatable { public static let you = Being.Close.you; public let about, dimension: String, by: Double, after: String?; public init(about: String, dimension: String, by: Double, after: String? = nil) { self.about = about; self.dimension = dimension; self.by = by; self.after = after } }

/// Something one could do with somebody right now, and what would come of it. Life says it beforehand, by the same rules by which it then happens.
public struct Offered: Codable, Sendable, Equatable {
    /// thing: the kind it is done with. which: the one that life would take. Without that one there would be a new one.
    public let act: Act, thing: String?, which: EntityID?
    /// Declined or failed: it would come to nothing. Nil: it can be done.
    public var end: Outcome.End?
    /// Why it would come to nothing, or, where it can be done, why there is no use in it: it sleeps through a sign, or has the blanket already. Names of the
    /// ontology, such as `State_Energy`, `Circumstance_SuspectsFood` or `Action_Sleep`, and of components: `Creature` (nobody is there), `Whereabouts` (it has it), `Ailments` (it isn't ill).
    public var why: [String] = []
    /// What it would be taken out of.
    public var stops: String?
    /// What would change about it, most of all first, if it went on for as long as it can. Nothing of what is full already.
    public var brings: [Change] = []
    /// Which of its illnesses it helps against.
    public var relieves: [String] = []
    /// Only a sign: what comes of it is its own to do.
    public var isSign = false
    /// It can be done, and isn't in vain.
    public var makesSense: Bool { end == nil && why.isEmpty }
    public init(act: Act, thing: String? = nil, which: EntityID? = nil) { self.act = act; self.thing = thing; self.which = which }
}
/// What became of one request, from the second in which it takes effect until a minute after it was over.
public struct Answered: Codable, Sendable, Equatable, Identifiable {
    public let id: Ticket, kind: Request.Kind, act: Act?, other: EntityID?, thing: EntityID?, at: Second
    /// The activity that it is, and until when that would go on.
    public var activity: EntityID?, ends: Second?
    /// How it ended, and when. Nil: it goes on, or is about to begin.
    public var end: Outcome.End?, over: Second?
    /// Why it came to nothing, as in `Offered`. stops: what it was taken out of.
    public var why: [String] = [], stops: String?
    /// What it has done to it so far, and what it has learned by it. until: it goes on doing it good by itself till then, as a blanket or medicine does.
    public var came: [Change] = [], learned: [Learned] = [], until: Second?
    /// After a thing was laid down or given to somebody: what anybody has done with it since, by themselves, and when they began.
    public struct Did: Codable, Sendable, Equatable { public let who: EntityID, act: String, at: Second; public init(who: EntityID, act: String, at: Second) { self.who = who; self.act = act; self.at = at } }
    public var did: [Did] = []
    public init(id: Ticket, kind: Request.Kind, act: Act? = nil, other: EntityID? = nil, thing: EntityID? = nil, at: Second) { self.id = id; self.kind = kind; self.act = act; self.other = other; self.thing = thing; self.at = at }
}

/// What goes on by itself, such as rain, thunder or minnows. place: where, or empty if it is everywhere. gives: each signal that it gives, and how strongly.
public struct Happening: Codable, Sendable, Equatable, Identifiable { public let id: EntityID, kind, place: String, began: Second, ends: Second, gives: [String: Double]; public init(id: EntityID, kind: String, place: String, began: Second, ends: Second, gives: [String: Double] = [:]) { self.id = id; self.kind = kind; self.place = place; self.began = began; self.ends = ends; self.gives = gives } }

/// Everything there is to see at one second.
public struct Seen: Codable, Sendable, Equatable {
    public static let caretaker: EntityID = 0
    public var now: Second, beings: [Being], things: [Thing], outcomes: [Outcome]
    /// Receipts: which requests have been applied lately, whatever came of them. One that isn't among them by the end of its second is asked again.
    public var applied: [Ticket]
    /// What became of what was asked for, each by its request.
    public var answers: [Answered] = []
    /// Eggs that were agreed on with a friend and have no room here yet, by their keys. They come by themselves once there is some.
    public var awaited: [String] = []
    /// Everybody of the family, those who live here included.
    public var family: [Kin] = []
    public var happenings: [Happening] = []
    /// How strong everything is that comes and goes by itself, 0 to 1, by what it gives: `Signal_Daylight`, and where there is a sea `Signal_Tide`. Whoever draws a
    /// country asks for it by name, and does without if it isn't there.
    public var cycles: [String: Double] = [:]
    /// By place what there is there now, and how strongly, 0 to 1: `Signal_Rain`, `Signal_Cover`. From whatever gives most of it.
    public var heard: [String: [String: Double]] = [:]
    /// How much of something there is in a place, or without one the most there is in any: what comes round by itself, what goes on there, and what else gives it.
    public func level(_ signal: String, in place: String? = nil) -> Double {
        let here = place.map { [heard[$0]?[signal] ?? 0] } ?? heard.values.map { $0[signal] ?? 0 }, goesOn = happenings.filter { $0.place.isEmpty || place == nil || $0.place == place }.map { $0.gives[signal] ?? 0 }
        return max(cycles[signal] ?? 0, here.max() ?? 0, goesOn.max() ?? 0)
    }
    public init(now: Second, beings: [Being] = [], things: [Thing] = [], outcomes: [Outcome] = [], applied: [Ticket] = []) { self.now = now; self.beings = beings; self.things = things; self.outcomes = outcomes; self.applied = applied }
}

// What can be asked.

/// What a caretaker can do. A test holds these names against ontology/samples. Any other name is as good: each country has an act of its own,
/// and its data says which.
public struct Act: RawRepresentable, Codable, Sendable, Hashable, CaseIterable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    private init(_ n: String) { rawValue = "Action_" + n }
    public static let call = Act("Call"), raiseHand = Act("RaiseHand"), praise = Act("Praise"), cuddle = Act("Cuddle"), feed = Act("Feed"), wrapUp = Act("WrapUp"), playCatch = Act("PlayCatch")
    public static let giveMedicine = Act("GiveMedicine"), brush = Act("BrushCoat"), tapEgg = Act("TapEgg"), spoonFeed = Act("SpoonFeed"), dressWounds = Act("DressWounds"), holdClose = Act("HoldClose")
    public static let allCases = [call, raiseHand, praise, cuddle, feed, wrapUp, playCatch, giveMedicine, brush, spoonFeed, dressWounds, holdClose, tapEgg]
    /// A tap on somebody, each spot an act of its own: how they like that, and what they come to like, is different from spot to spot (simulation/CHANGES.md, 16).
    public static func tap(_ w: Touched) -> Act { w == .hard ? Act("TapHorn") : Act("Tap" + w.rawValue.prefix(1).uppercased() + w.rawValue.dropFirst()) }
}

/// Where on the ground a finger was. Life knows only places such as the stream bank; where in it is for whoever draws.
public struct Spot: Codable, Sendable, Equatable {
    public var x, z: Double
    public init(_ x: Double, _ z: Double) { self.x = x; self.z = z }
}

/// One thing a player asks for (section 6, Inputs): the same id twice does nothing, and it takes effect at its second or the next that is left.
/// Flat, so that it reads the same in a save for years.
public struct Request: Codable, Sendable, Equatable, Identifiable {
    /// comes, goes: somebody has opened the app and is there, and has left it. saw: somebody has had a warning before their eyes (WarningSeen in
    /// SIMULATION.md). Nobody can die of what nobody has seen, so this has to be true.
    /// finds: whoever has nobody any more looks for another egg. In which country it lies is drawn, and nobody can ask for one.
    /// lifts, lays, gives: a thing is moved by hand, whatever it is and wherever it was. What is taken off somebody warms them no more.
    /// walks: whoever plays has gone to another place of the country by themselves (ComeHere). Nobody else is moved by it.
    public enum Kind: String, Codable, Sendable { case act, stop, name, comes, goes, saw, finds, lifts, lays, gives, walks }
    public let id: Ticket, at: Second, kind: Kind
    /// What is done or stopped. Nil if it gets a name.
    public let act: Act?
    /// Whom it is for. thing: the kind it is done with. which: the very one that was touched. Without it life takes one that lies there, the one in reach
    /// or the one it loves; whether there can be a new one is life's to say.
    public let other: EntityID?, thing: String?, which: EntityID?, howWell: Double?
    public let name: String?, spot: Spot?
    /// Of a warning: the illness, or nil for a long life that is near its end, and since when.
    public let illness: String?, since: Second?
    /// The kind of place where a thing is laid down, such as `PlaceKind_Den`, in the country it is in.
    public var place: String?

    public static func act(_ a: Act, other: EntityID?, thing: String? = nil, which: EntityID? = nil, howWell: Double? = nil, at: Second, spot: Spot? = nil) -> Request {
        Request(id: Ticket(), at: at, kind: .act, act: a, other: other, thing: thing, which: which, howWell: howWell, name: nil, spot: spot, illness: nil, since: nil)
    }
    public static func stop(_ a: Act, other: EntityID?, at: Second, spot: Spot? = nil) -> Request {
        Request(id: Ticket(), at: at, kind: .stop, act: a, other: other, thing: nil, which: nil, howWell: nil, name: nil, spot: spot, illness: nil, since: nil)
    }
    public static func name(_ n: String, for other: EntityID, at: Second) -> Request {
        Request(id: Ticket(), at: at, kind: .name, act: nil, other: other, thing: nil, which: nil, howWell: nil, name: n, spot: nil, illness: nil, since: nil)
    }
    /// place: where they are, if that isn't where one comes into the country in which somebody lives.
    public static func comes(at: Second, in place: String? = nil) -> Request { var r = bare(.comes, nil, at); r.place = place; return r }
    public static func goes(at: Second) -> Request { bare(.goes, nil, at) }
    public static func finds(at: Second) -> Request { bare(.finds, nil, at) }
    /// Into the hand: `Seen.caretaker` has it then, and nobody else can use it. from: whoever has it, or on whom it lies. Whoever was busy with it stops. It is laid
    /// down where it is if something else is picked up or done, or if whoever plays goes.
    public static func lifts(_ thing: EntityID, from other: EntityID? = nil, at: Second, spot: Spot? = nil) -> Request { moved(.lifts, thing, other, nil, at, spot) }
    /// Down in a place, out of the hand or without having been in it. Without a place it lies where it is: so a blanket comes off somebody.
    public static func lays(_ thing: EntityID, in place: String? = nil, at: Second, spot: Spot? = nil) -> Request { moved(.lays, thing, nil, place, at, spot) }
    /// Into somebody's arms. That is only holding: a blanket warms them little that way, and nobody eats because of it. For that there are `wrapUp` and `feed`.
    public static func gives(_ thing: EntityID, to other: EntityID, at: Second, spot: Spot? = nil) -> Request { moved(.gives, thing, other, nil, at, spot) }
    /// place: the kind of place where they are from now on, in the country they are in.
    /// It may be in another country, and that is there from then on. other: whom they were with until now, and who may come along.
    public static func walks(to place: String, with other: EntityID? = nil, at: Second, spot: Spot? = nil) -> Request { Request(id: Ticket(), at: at, kind: .walks, act: nil, other: other, thing: nil, which: nil, howWell: nil, name: nil, spot: spot, illness: nil, since: nil, place: place) }
    private static func moved(_ k: Kind, _ thing: EntityID, _ other: EntityID?, _ place: String?, _ at: Second, _ spot: Spot?) -> Request {
        Request(id: Ticket(), at: at, kind: k, act: nil, other: other, thing: nil, which: thing, howWell: nil, name: nil, spot: spot, illness: nil, since: nil, place: place)
    }
    public static func saw(_ a: Being.Ailing, of other: EntityID, at: Second) -> Request { bare(.saw, other, at, a.illness, a.since) }
    private static func bare(_ k: Kind, _ other: EntityID?, _ at: Second, _ illness: String? = nil, _ since: Second? = nil) -> Request {
        Request(id: Ticket(), at: at, kind: k, act: nil, other: other, thing: nil, which: nil, howWell: nil, name: nil, spot: nil, illness: illness, since: since)
    }
}

/// Whoever lives the lives. What it saves is its own affair; the game only keeps the bytes.
public protocol Life: Sendable {
    /// A world that begins.
    init(now: Second)
    init(saved: Data) throws
    func saved() throws -> Data
    var seen: Seen { get }
    /// What somebody looks like, whether they live here or are only in the family: at that second of their life, or without one now, or as they last were. Nil: life
    /// doesn't know. Asked only when a body is to be grown, so it needn't be quick: see Form in Figure.swift.
    func form(of id: EntityID, at: Second?) -> Form?
    /// Once applied, the same id does nothing. Until then it may be asked again.
    mutating func ask(_ r: Request)
    /// What came of another phone, as JSON by the names of the ontology (app/Friends/LIFE.md). The same twice does nothing. Throws if it can't be read, and then nothing has happened.
    mutating func tell(_ message: [UInt8]) throws
    /// Who meets a guest, with all that another phone is told of them, and what the seal of this world needs. As JSON, and nil if they can't or life doesn't know.
    func introduces(_ id: EntityID) -> [UInt8]?
    /// How somebody thinks right now of a guest whose visit has begun, by the guest's key: what it would like to do with them, and what it would join in with. As JSON (app/Life, Guesting.swift).
    /// Nil: life knows of no such visit. Asking changes nothing.
    func mind(of id: EntityID, with guest: String) -> [UInt8]?
    /// What an egg looks like that two homes have agreed on, before it is there: a child as JSON by the names of the ontology (`Offspring`). Nil: life can't read it.
    func form(ofChild child: [UInt8]) -> Form?
    /// In which country the home with that key is. Nil: life knows of no such home.
    func country(ofHome key: String) -> String?
    /// Lives until just before that second. Going back in time does nothing.
    mutating func live(until: Second)
}

extension Life {
    public mutating func tell(_ message: [UInt8]) throws {}
    public func introduces(_ id: EntityID) -> [UInt8]? { nil }
    public func form(ofChild child: [UInt8]) -> Form? { nil }
    public func mind(of id: EntityID, with guest: String) -> [UInt8]? { nil }
    public func country(ofHome key: String) -> String? { nil }
}

/// Keeps a life beside the main thread, so that catching up on a week never holds up a picture.
public actor Keeper {
    /// A request without a receipt yet: how often it was asked, and how far life had come then.
    private struct Open { let request: Request; var tries = 1, asked: Second }
    private var life: any Life, open: [Open] = []
    /// What this world has agreed on with others, as app/Friends writes it, in one line. It goes with this life: both only ever change in one step, so no save has the one
    /// without the other, whoever asks for it.
    public private(set) var friends: [UInt8]
    /// Requests that were never applied, however often they were asked. There must be none, and whoever sees one should say so aloud.
    public private(set) var lost: [Request] = []
    /// waiting: what had been asked for and not been applied when it was saved.
    public init(_ life: any Life, waiting: [Request] = [], friends: [UInt8] = []) {
        var l = life; for r in waiting { l.ask(r) }
        self.friends = friends; self.life = l; open = waiting.map { Open(request: $0, asked: l.seen.now) }
    }
    public func form(of id: EntityID, at s: Second? = nil) -> Form? { life.form(of: id, at: s) }
    public func ask(_ r: Request) { open.append(Open(request: r, asked: life.seen.now)); life.ask(r) }
    /// What came of another phone.
    public func tell(_ message: [UInt8]) throws { try life.tell(message) }
    /// The same, and what is kept of friends from then on. If life can't read it neither has changed. Save right after it, and only then tell the other phone more.
    public func tell(_ message: [UInt8], friends new: [UInt8]) throws { try life.tell(message); friends = new }
    /// Several of them, one after the other, and what is kept of friends whatever life makes of them. Comes back with why life couldn't read some.
    public func tell(all messages: [[UInt8]], friends new: [UInt8]) -> [String] {
        friends = new; return messages.compactMap { m in do { try life.tell(m); return nil } catch { return "\(error)" } }
    }
    public func introduces(_ id: EntityID) -> [UInt8]? { life.introduces(id) }
    public func form(ofChild child: [UInt8]) -> Form? { life.form(ofChild: child) }
    public func mind(of id: EntityID, with guest: String) -> [UInt8]? { life.mind(of: id, with: guest) }
    public func country(ofHome key: String) -> String? { life.country(ofHome: key) }
    /// Nothing a player asked for gets lost silently: what has no receipt once life has lived through its second is asked again. While life stands
    /// still, because somebody has set the clock back, it only waits.
    public func live(until s: Second) -> Seen {
        life.live(until: s); let seen = life.seen; var still: [Open] = []
        for var o in open where !seen.applied.contains(o.request.id) {
            if seen.now <= max(o.request.at, o.asked) { still.append(o) } else if o.tries < 5 { life.ask(o.request); o.tries += 1; o.asked = seen.now; still.append(o) } else { lost.append(o.request) }
        }
        open = still; return seen
    }
    /// How far to live at that moment, so that a touch is answered at once: if something is open, the second it is in is lived right away and not when it is over. Of
    /// several touches within one second the next takes the next second. Further ahead of the clock than that life never gets.
    public func soon(_ now: Second, waits: Bool = false) -> Second { open.isEmpty && !waits ? now : min(max(now, life.seen.now) + 1, now + 2) }
    /// The same after somebody was away for long, a day at a time. In between there is time for others who ask something here.
    public func catchUp(until s: Second, piece: Second = 86400) async -> Seen {
        while s - life.seen.now > piece { let was = life.seen.now; _ = live(until: was + piece); if life.seen.now == was { break }; await Task.yield() }
        return live(until: s)
    }
    /// How life goes on if nobody comes: now, and then every hour. A copy lives it, and nothing of that is kept (Outside.swift).
    public func ahead(hours: Int = 72) -> [Seen] { var l = life; let now = l.seen.now; return [l.seen] + (1...hours).map { h in l.live(until: now + Second(h) * 3600); return l.seen } }
    /// One save, with what still waits.
    public func save(in folder: URL, country: String, choices: Choices, kept: Kept = Kept()) throws {
        try Saves.write(Save(written: life.seen.now, country: country, choices: choices, kept: kept, waiting: open.map(\.request), life: [UInt8](life.saved()), friends: friends), in: folder)
    }
}
