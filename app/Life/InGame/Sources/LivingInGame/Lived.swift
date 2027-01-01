// A real life behind the border of the game (app/Core, Life.swift). It only passes things on, one by one, and decides nothing: what there is to see
// is `Household.shown`, and what is asked becomes a `Wish`.
import Definitions
import Foundation
import Living
import MorrowCore

public struct Lived: Life {
    /// Copies share a household until one of them goes on. Then that one gets a household of its own.
    private final class Held: @unchecked Sendable { let home: Household; init(_ home: Household) { self.home = home } }
    private var held: Held
    private let zone: TimeZone
    public private(set) var seen: Seen

    private init(_ home: Household, _ zone: TimeZone) { held = Held(home); self.zone = zone; seen = Seen(home.shown) }

    /// Somebody new, in a new world. Seed and keys come from true chance, which is never the seed's (SIMULATION.md section 1).
    public init(now: Second, pets: Int = 1, zone: TimeZone = .current) throws {
        func key() -> String { (0..<2).map { _ in String(UInt64.random(in: .min ... .max), radix: 36) }.joined() }
        let begins = Beginning(seed: Int.random(in: 0..<1 << 53), createdAt: Int(now), offset: Lived.offset(zone, now), worldKey: key(), secret: key() + key(), branch: key(), run: key())
        self.init(try Household(Definitions.rules.get(), Definitions.texts.get(), Definitions.start.get(), begins, pets: pets), zone)
    }
    public init(saved: Data) throws { try self.init(saved: saved, zone: .current) }
    public init(saved: Data, zone: TimeZone) throws {
        self.init(try Household(Definitions.rules.get(), Definitions.texts.get(), saved: [UInt8](saved), run: String(UInt64.random(in: .min ... .max), radix: 36)), zone)
    }
    public func saved() throws -> Data { Data(held.home.saved) }

    public mutating func ask(_ r: Request) { own(); held.home.ask(Wish(r)) }
    public mutating func live(until: Second) {
        own()
        // Whoever flies across the sea is noticed as soon as they are asked about the time again.
        held.home.setOffset(Lived.offset(zone, until))
        held.home.live(until: Int(until))
        seen = Seen(held.home.shown)
    }
    private mutating func own() {
        if isKnownUniquelyReferenced(&held) { return }
        guard let rules = try? Definitions.rules.get(), let texts = try? Definitions.texts.get(), let copy = try? Household(rules, texts, saved: held.home.saved) else { fatalError("a household can't read its own save") }
        held = Held(copy)
    }
    private static func offset(_ zone: TimeZone, _ at: Second) -> Int { zone.secondsFromGMT(for: Date(timeIntervalSince1970: TimeInterval(at))) }

    // What the border has no place for yet. See app/Life/FINDINGS.md, C.

    /// The body of a being, for whoever draws it: what `Components` of app/Beasts asks for.
    public func body(of being: EntityID) -> ShownBody? { held.home.body(of: being) }

    /// What comes if nobody does anything, for the widget and for notifications: how everything looks every so many seconds, and each warning there
    /// would be. Whatever was foretold counts for nothing once somebody has done something, so it has to be asked for anew after that.
    public func forecast(until: Second, every seconds: Second = 3600) throws -> (glimpses: [Seen], warnings: [(at: Second, being: EntityID, name: String?, ails: Being.Ailing, sees: String, hint: String)]) {
        let ahead = try held.home.forecast(until: Int(until), every: Int(seconds))
        return (ahead.glimpses.map { Seen($0) }, ahead.warnings.map { (Second($0.at), $0.being, $0.name, Being.Ailing(illness: $0.illness, sign: $0.sign, since: Second($0.at)), $0.sees, $0.hint) })
    }
}

// What there is to see.

extension Seen {
    init(_ s: Shown) {
        self.init(now: Second(s.now), beings: s.beings.map { Being($0) }, things: s.things.map { Thing(id: $0.id, kind: $0.kind, place: $0.place, heldBy: $0.heldBy) },
                  outcomes: s.outcomes.compactMap { o in Outcome.End(rawValue: o.end).map { Outcome(id: o.id, action: o.action, other: o.other, at: Second(o.at), end: $0) } }, applied: s.applied.compactMap { Ticket($0) })
        family = s.family.map { Kin(id: $0.id, name: $0.name, parents: $0.parents, born: Second($0.born), died: $0.died) }
    }
}
extension Being {
    init(_ b: Shown.Being) {
        let doing = b.activity.map { Activity(id: $0.id, action: $0.action, doer: $0.doer, other: $0.other, thing: $0.thing, began: Second($0.began), ends: Second($0.ends), answers: $0.answers) }
        self.init(id: b.id, name: b.name, stage: b.stage, hatched: b.hatched.map(Second.init), place: b.place, activity: doing, states: b.states, signs: b.signs, traits: b.traits,
                  experiences: b.experiences.map { Experience(at: Second($0.at), event: $0.event, place: $0.place, says: $0.says) })
        ails = b.ails.map { Ailing(illness: $0.illness, sign: $0.sign, since: Second($0.since), seen: $0.seen) }
        close = b.close.map { Close($0.what, when: $0.when) }
        tricks = b.tricks.map { Trick(sign: $0.sign, answer: $0.answer) }
        death = b.death.map { Death(at: Second($0.at), illness: $0.illness) }
    }
}

// What is asked.

extension Wish {
    init(_ r: Request) {
        let kind: Kind = switch r.kind { case .act: .act; case .stop: .stop; case .name: .name; case .comes: .comes; case .goes: .goes; case .saw: .saw }
        self.init(id: r.id.text, at: Int(r.at), kind: kind, act: r.act?.rawValue, other: r.other, thing: r.thing, which: r.which, howWell: r.howWell, name: r.name, illness: r.illness, since: r.since.map { Int($0) })
    }
}
extension Ticket {
    var text: String { "\(a)-\(b)" }
    /// The border can only draw new tickets, so one that was saved is read the way Swift reads it.
    init?(_ text: String) {
        let parts = text.split(separator: "-").compactMap { UInt64($0) }
        guard parts.count == 2, let one = try? JSONDecoder().decode(Ticket.self, from: Data("{\"a\":\(parts[0]),\"b\":\(parts[1])}".utf8)) else { return nil }
        self = one
    }
}
