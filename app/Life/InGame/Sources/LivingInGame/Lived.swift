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

    public init(now: Second) {
        do { try self.init(now: now, zone: .current) } catch { fatalError("nobody can live by the definitions in this app: \(error)") }
    }
    /// An egg that somebody finds, in a new world and in one of the countries. Seed and keys come from true chance, which is never the seed's (SIMULATION.md section 1). Only whoever wants the same
    /// life again gives a seed.
    public init(now: Second, zone: TimeZone, seed: Int? = nil) throws {
        func key(_ n: Int) -> String { seed.map { "\($0)-\(n)" } ?? (0..<n).map { _ in String(UInt64.random(in: .min ... .max), radix: 36) }.joined() }
        let begins = Beginning(seed: seed ?? Int.random(in: 0..<1 << 53), createdAt: Int(now), offset: Lived.offset(zone, now), worldKey: key(2), secret: key(4), branch: key(1), run: key(1))
        self.init(try Household(Definitions.rules.get(), Definitions.texts.get(), Definitions.start.get(), begins), zone)
    }
    public init(saved: Data) throws { try self.init(saved: saved, zone: .current) }
    /// What can't be read is told in the game's own words, so that it looks for an older save.
    public init(saved: Data, zone: TimeZone) throws {
        do { self.init(try Lived.opened([UInt8](saved), run: String(UInt64.random(in: .min ... .max), radix: 36)), zone) } catch { print("a life can't be read: \(error)"); throw Save.Trouble.notWhole }
    }
    private static func opened(_ saved: [UInt8], run: String? = nil, isCopy: Bool = false) throws -> Household { try Household(Definitions.rules.get(), Definitions.texts.get(), saved: saved, run: run, isCopy: isCopy) }
    public func saved() throws -> Data { Data(held.home.saved) }

    public mutating func ask(_ r: Request) { own(); held.home.ask(Wish(r)) }
    public mutating func tell(_ message: [UInt8]) throws { own(); try held.home.tell(JSON(reading: message)) }
    public func introduces(_ id: EntityID) -> [UInt8]? { held.home.introduces(id).map { var out = Written(); out.put($0); return out.bytes } }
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
    public static func callsUp(in country: String) -> String? { try? Definitions.rules.get().callsUp(in: "HomeKind_" + country.prefix(1).uppercased() + country.dropFirst()) }
    /// A country of the game by the kind of home it is in life: `HomeKind_Wind` is `wind`.
    static func country(_ home: String) -> String { home.split(separator: "_").last.map { $0.lowercased() } ?? home }
    private static func offset(_ zone: TimeZone, _ at: Second) -> Int { zone.secondsFromGMT(for: Date(timeIntervalSince1970: TimeInterval(at))) }

    public func mind(of id: EntityID, with guest: String) -> [UInt8]? { held.home.mind(of: id, with: guest).map { var out = Written(); out.put($0); return out.bytes } }
    public func country(ofHome key: String) -> String? { held.home.kind(ofHome: key).map(Lived.country) }
    public func form(ofChild child: [UInt8]) -> Form? { (try? JSON(reading: child)).flatMap { held.home.body(ofChild: $0) }.map { Form(Components($0), at: Double($0.at)) } }
    public func form(of id: EntityID, at: Second?) -> Form? { held.home.body(of: id, at: at.map { Int($0) }).map { Form(Components($0), at: Double($0.at)) } }
}

// What there is to see.

extension Seen {
    init(_ s: Shown) {
        self.init(now: Second(s.now), beings: s.beings.map { Being($0) }, things: s.things.map { var t = Thing(id: $0.id, kind: $0.kind, place: $0.place, heldBy: $0.heldBy); t.states = $0.states; return t },
                  outcomes: s.outcomes.compactMap { o in Outcome.End(rawValue: o.end).map { Outcome(id: o.id, action: o.action, other: o.other, at: Second(o.at), end: $0) } }, applied: s.applied.compactMap { Ticket($0) })
        answers = s.answers.compactMap { a in
            guard let id = Ticket(a.id), let kind = Request.Kind(rawValue: a.kind) else { return nil }
            var b = Answered(id: id, kind: kind, act: a.act.map(Act.init), other: a.other, thing: a.thing, at: Second(a.at))
            b.activity = a.activity; b.ends = a.ends.map(Second.init); b.end = a.end.flatMap(Outcome.End.init); b.over = a.over.map(Second.init); b.why = a.why; b.stops = a.stops
            b.came = a.came.map { Change($0) }; b.learned = a.learned.map { Learned(about: $0.about, dimension: $0.dimension, by: $0.by, after: $0.after) }; b.until = a.until.map(Second.init)
            b.did = a.did.map { Answered.Did(who: $0.who, act: $0.act, at: Second($0.at)) }
            return b
        }
        family = s.family.map { Kin(id: $0.id, name: $0.name, parents: $0.parents, born: Second($0.born), died: $0.died, country: $0.home.map(Lived.country)) }
        happenings = s.happenings.map { Happening(id: $0.id, kind: $0.kind, place: $0.place, began: Second($0.began), ends: Second($0.ends), gives: $0.gives) }
        cycles = s.cycles; heard = s.heard; awaited = s.awaited
    }
}
extension Change { init(_ c: Shown.Change) { self.init(state: c.state, by: c.by, isGood: c.isGood, isSeen: c.isSeen) } }
extension Being {
    init(_ b: Shown.Being) {
        func told(_ a: Shown.Activity) -> Activity { Activity(id: a.id, action: a.action, doer: a.doer, other: a.other, thing: a.thing, began: Second(a.began), ends: Second(a.ends), answers: a.answers) }
        let doing = b.activity.map(told)
        self.init(id: b.id, name: b.name, stage: b.stage, hatched: b.hatched.map(Second.init), place: b.place, activity: doing, states: b.states, signs: b.signs, traits: b.traits,
                  experiences: b.experiences.map { Experience(at: Second($0.at), event: $0.event, place: $0.place, says: $0.says) })
        ails = b.ails.map { Ailing(illness: $0.illness, sign: $0.sign, since: Second($0.since), seen: $0.seen) }
        close = b.close.map { Close($0.what, when: $0.when) }
        tricks = b.tricks.map { Trick(sign: $0.sign, answer: $0.answer) }
        looks = b.looks.map { Look(at: Second($0.at), stage: $0.stage) }
        death = b.death.map { Death(at: Second($0.at), illness: $0.illness, accompanied: $0.accompanied) }
        line = b.line
        next = b.next.map(told)
        offers = b.offers.map { o in
            var q = Offered(act: Act(rawValue: o.act), thing: o.thing, which: o.which)
            q.end = o.end.flatMap(Outcome.End.init); q.why = o.why; q.stops = o.stops; q.brings = o.brings.map { Change($0) }; q.relieves = o.relieves; q.isSign = o.isSign
            return q
        }
        wrapped = b.wrapped.map { Wrapped(thing: $0.thing, act: Act(rawValue: $0.act), until: Second($0.until)) }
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
        let kind: Kind = switch r.kind { case .act: .act; case .stop: .stop; case .name: .name; case .comes: .comes; case .goes: .goes; case .saw: .saw; case .finds: .finds; case .lifts: .lifts; case .lays: .lays; case .gives: .gives; case .walks: .walks }
        self.init(id: r.id.text, at: Int(r.at), kind: kind, act: r.act?.rawValue, other: r.other, thing: r.thing, which: r.which, howWell: r.howWell, name: r.name, illness: r.illness, since: r.since.map { Int($0) }, place: r.place)
    }
}
extension Ticket {
    var text: String { "\(a)-\(b)" }
    init?(_ text: String) { let parts = text.split(separator: "-").compactMap { UInt64($0) }; guard parts.count == 2 else { return nil }; self.init(a: parts[0], b: parts[1]) }
}
