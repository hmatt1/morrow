// A real life behind the border of the game (app/Core, Life.swift). It only passes things on, one by one, and decides nothing: what there is to see
// is `Household.shown`, and what is asked becomes a `Wish`.
import Definitions
import Foundation
import Living
// Only what a body is told by: both packages have a Life, an Activity and a Seen of their own.
import struct MorrowBeasts.Components
import MorrowCore

public struct Lived: Life {
    /// Copies share a household until one of them goes on. Then that one gets a household of its own.
    private final class Held: @unchecked Sendable { let home: Household; init(_ home: Household) { self.home = home } }
    private var held: Held
    private let zone: TimeZone
    public private(set) var seen: Seen

    private init(_ home: Household, _ zone: TimeZone) { held = Held(home); self.zone = zone; seen = Seen(home.shown) }

    public init(now: Second, calm: Bool) {
        do { try self.init(now: now, calm: calm, zone: .current) } catch { fatalError("nobody can live by the definitions in this app: \(error)") }
    }
    /// An egg that somebody finds, in a new world and in one of the countries. Seed and keys come from true chance, which is never the seed's (SIMULATION.md section 1). Only whoever wants the same
    /// life again gives a seed.
    public init(now: Second, calm: Bool = false, zone: TimeZone, seed: Int? = nil) throws {
        func key(_ n: Int) -> String { seed.map { "\($0)-\(n)" } ?? (0..<n).map { _ in String(UInt64.random(in: .min ... .max), radix: 36) }.joined() }
        let begins = Beginning(seed: seed ?? Int.random(in: 0..<1 << 53), createdAt: Int(now), offset: Lived.offset(zone, now), worldKey: key(2), secret: key(4), branch: key(1), run: key(1))
        self.init(try Household(Definitions.rules(isCalm: calm), Definitions.texts.get(), Definitions.start.get(), begins, isCalm: calm), zone)
    }
    public init(saved: Data) throws { try self.init(saved: saved, zone: .current) }
    /// What can't be read is told in the game's own words, so that it looks for an older save, and begins nothing new over it.
    public init(saved: Data, zone: TimeZone) throws {
        do { self.init(try Lived.opened([UInt8](saved), run: String(UInt64.random(in: .min ... .max), radix: 36)), zone) } catch Household.Trouble.newer(let form) { throw Save.Trouble.newer(form) } catch { print("a life can't be read: \(error)"); throw Save.Trouble.notWhole }
    }
    private static func opened(_ saved: [UInt8], run: String? = nil, isCopy: Bool = false) throws -> Household { try Household({ try Definitions.rules(isCalm: $0) }, Definitions.texts.get(), saved: saved, run: run, isCopy: isCopy) }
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
        do { held = Held(try Lived.opened(held.home.saved, isCopy: true)) } catch { fatalError("a household can't read its own save: \(error)") }
    }
    /// What whoever plays can ask for only in this country, as its home has it in the ontology.
    public static func callsUp(in country: String) -> String? { try? Definitions.rules(isCalm: false).callsUp(in: "HomeKind_" + country.prefix(1).uppercased() + country.dropFirst()) }
    /// A country of the game by the kind of home it is in life: `HomeKind_Wind` is `wind`.
    static func country(_ home: String) -> String { home.split(separator: "_").last.map { $0.lowercased() } ?? home }
    private static func offset(_ zone: TimeZone, _ at: Second) -> Int { zone.secondsFromGMT(for: Date(timeIntervalSince1970: TimeInterval(at))) }

    public func form(of id: EntityID, at: Second?) -> Form? { held.home.body(of: id, at: at.map { Int($0) }).map { Form(Components($0), at: Double($0.at)) } }
}

// What there is to see.

extension Seen {
    init(_ s: Shown) {
        self.init(now: Second(s.now), beings: s.beings.map { Being($0) }, things: s.things.map { var t = Thing(id: $0.id, kind: $0.kind, place: $0.place, heldBy: $0.heldBy); t.states = $0.states; return t },
                  outcomes: s.outcomes.compactMap { o in Outcome.End(rawValue: o.end).map { Outcome(id: o.id, action: o.action, other: o.other, at: Second(o.at), end: $0) } }, applied: s.applied.compactMap { Ticket($0) })
        family = s.family.map { Kin(id: $0.id, name: $0.name, parents: $0.parents, born: Second($0.born), died: $0.died, country: $0.home.map(Lived.country)) }
        happenings = s.happenings.map { Happening(id: $0.id, kind: $0.kind, place: $0.place, began: Second($0.began), ends: Second($0.ends), gives: $0.gives) }
        cycles = s.cycles; heard = s.heard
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
        looks = b.looks.map { Look(at: Second($0.at), stage: $0.stage) }
        death = b.death.map { Death(at: Second($0.at), illness: $0.illness, accompanied: $0.accompanied) }
        line = b.line
    }
}
extension Components {
    /// The names are the ontology's on both sides.
    init(_ b: ShownBody) {
        func which(_ w: ShownBody.Which) -> Which { Which(w.block, w.address, Side(rawValue: w.side) ?? .middle) }
        self.init()
        began = Double(b.began); hatched = b.hatched.map(Double.init); traits = b.traits
        parts = b.parts.map { p in
            var q = Part(which(p.which))
            q.region = p.region; q.sprout = p.sprout; q.along = p.along ?? 0; q.around = p.around ?? 0; q.leaning = p.leaning; q.turned = p.turned; q.rolled = p.rolled ?? 0; q.measures = p.measures; q.evidence = p.evidence
            return q
        }
        for p in b.parts { if !p.settled.isEmpty { settled[which(p.which)] = p.settled }; if let way = p.went { went[which(p.which)] = way } }
        joins = b.joins.map { Join(which($0.one), which($0.other)) }
        sprouts = b.sprouts.mapValues { $0.mapValues { $0.mapValues { Level($0.level, starts: $0.starts) } } }
    }
}

// What is asked.

extension Wish {
    init(_ r: Request) {
        let kind: Kind = switch r.kind { case .act: .act; case .stop: .stop; case .name: .name; case .comes: .comes; case .goes: .goes; case .saw: .saw; case .finds: .finds }
        self.init(id: r.id.text, at: Int(r.at), kind: kind, act: r.act?.rawValue, other: r.other, thing: r.thing, which: r.which, howWell: r.howWell, name: r.name, illness: r.illness, since: r.since.map { Int($0) })
    }
}
extension Ticket {
    var text: String { "\(a)-\(b)" }
    init?(_ text: String) { let parts = text.split(separator: "-").compactMap { UInt64($0) }; guard parts.count == 2 else { return nil }; self.init(a: parts[0], b: parts[1]) }
}
