// The game in the middle: components come in from life (`Seen`), and are turned into who stands where and how; deeds come in from hands, and go
// out as requests. What it makes up is only how things look: which way it walks, where the ball rolls. It never decides what somebody does. What a
// body is only its `Figure` knows.
import Foundation
import MorrowBeasts

/// What a hand feels, if the phone can say so.
public enum Felt: Sendable, Equatable { case touched, answered, refused, knocked, egg(EggNote)
    /// What a finger has come down on.
    case met(Impact)
    /// Something has been picked up. It has come down, so hard: 0 to 1.
    case taken, bounced(Double)
    /// Whoever has the other end of it pulls.
    case tugged(Double)
}

public struct Encounter: Sendable {
    /// So many at most are there at once, guests included.
    public static let most = 4
    /// In lists of one, like everything here that is large: what is taken out of a list isn't copied, and threads beside the main one have little room.
    private var worlds: [World], echoes: [Echo] = []
    public var world: World { _read { yield worlds[0] } _modify { yield &worlds[0] } }
    public private(set) var seen = MorrowCore.Seen(now: 0)
    /// Whoever is there and lives somewhere else. Life knows nothing of them; who sends them here says what they do.
    public var guests: [Being] = [] { didSet {
        // How somebody feels may change from one second to the next. Only who comes, goes or does something else makes them set out anew.
        if guests.elementsEqual(oldValue, by: { $0.id == $1.id && $0.activity == $1.activity }) { return }; gather(); for (i, b) in here.enumerated() where partner(i, b) != nil { begin(i) }
    } }
    /// Somebody who is there, as they are drawn: see Figure.swift. They have a figure as soon as one has been grown for them.
    private struct Actor: Sendable {
        let id: EntityID
        var figure: Figure?, x, z: Double, heading: Double, goal: Goal?, doing: EntityID?
        /// Where the place lay to which it went last, and where whoever plays is for what it does now: on the ground before it.
        var lay = V3.zero, you = V3.zero
        /// For how long it has been where it wanted to, and for how long it has been doing there what it does.
        var still = 0.0, since: Double?
        /// For how long something hard has kept it from where it goes.
        var barred = 0.0
        /// When its body was grown, in the seconds of its life, and whether it was an egg then, or dead.
        var grown: Second = .min, was = Stage.there, few = false
        /// Nobody has seen them yet. They only settle down as they are.
        var new = false
        /// They have come from another country, and walk in from there as soon as they have a body.
        var from: (x: Double, z: Double, heading: Double)?
        init(id: EntityID, x: Double, z: Double, heading: Double) { self.id = id; self.x = x; self.z = z; self.heading = heading }
    }
    private enum Stage: Sendable { case egg, shut, there, dead }
    private struct Goal: Sendable { var x, z: Double, near: Double, run: Bool, face: Double? }
    private var actors: [Actor] = []
    private let words: Words
    private var telling: Telling, chance = Chance(31), t = 0.0, clock = 0.0
    /// Whatever lies there or is carried, by life's number, and what it is by the ontology's name. Whoever holds something moves it.
    private var things: [Stuff] = [], kinds: [Int: String] = [:]
    /// The number of what has just been given: life doesn't count it as a thing.
    private static let gift = -7
    /// Somebody is here on a visit, or expected (Beside.swift). Nil: an ordinary day.
    public var beside: Beside? { didSet { if beside != nil, away.stand != nil { away = Away(); edge.joins = true }; if (beside == nil) != (oldValue == nil), !actors.isEmpty { begin(0) } } }
    /// Where the nest of a visit is, as long as an egg lies in it. Whichever egg life has from then on is that one: it stays where it was seen to come, and isn't laid anywhere else.
    public var nest: Spot?
    /// How many eggs of life's lie in a nest, as far as one sees them.
    public var nestled: Int { actors.filter { $0.figure != nil && telling.kept.lies[$0.id] != nil }.count }
    static let ballSize = 0.16
    /// What was asked last and when, where a finger called to, whether a hand is on it, how long it stays near, and when it last did something for us.
    private var said: (act: Act, at: Double)?, calledTo: Spot?, touched = false, near = 0.0, pleased = -99.0, given: (at: Double, act: Act, hand: V3)?
    /// Until the next sip, and what there is to be felt.
    private var sip = 0.5, feelings: [Felt] = [], aside = 0.0, warmth = 0.0
    /// What a finger does and has (Held.swift).
    @Boxed private var thumb = Thumb()
    /// What there is to be heard (Sounds/Ears.swift).
    @Boxed private(set) var ears = Ears()
    private var finger: SIMD2<Double>? { get { thumb.finger } set { thumb.finger = newValue } }
    private(set) var palm: V3? { get { thumb.palm } set { thumb.palm = newValue } }
    private(set) var held: Held? { get { thumb.held } set { thumb.held = newValue } }
    /// How far down the picture words reach from its top, 0 to 1: nothing dark is to hang behind them. And how far round the camera has gone for that.
    public var wordsReach = 0.2
    private var round = 0.0, looked = 0.0, better = 0, low: Double?
    /// What the lower edge needs, in a box of its own, so that a copy of all this is no larger for it.
    private struct Edge: Sendable {
        /// Where the buttons begin, and how far the view has sunk for that, in heights of the picture.
        var buttonsFrom = 1.0, sunk = 0.0
        /// What was given has fallen into the grass before them, and no hand holds it.
        var fell = false
        /// When somebody last wrote a letter of its name, and when it got one. The hand that shows what one can do with an egg (Hint.swift).
        var stirred = -99.0, glad = -99.0, hint = Hint()
        /// When something of the country was last touched.
        var brushed = -99.0
        /// Where that was, as near as somebody can go to it. And when life was last told of a tap on them.
        var saw: V3?, told = -99.0
        /// A visit has brought one back to them from where one had gone, and life hasn't heard of that yet.
        var joins = false
        /// An egg: when it was last tapped, and what life has been told of that: how many taps it will know of then, for which second, and when that was.
        var tapped = -99.0, asked: (taps: Int, of: EntityID, second: Second, at: Double)?, ticks = 0
    }
    @Boxed private var edge = Edge()
    /// Where one has gone by oneself (Walk.swift).
    @Boxed private(set) var away = Away()
    /// Where the buttons begin, 0 to 1 from the top: nothing one can take is to lie behind them.
    public var buttonsFrom: Double { get { edge.buttonsFrom } set { edge.buttonsFrom = newValue } }
    private static let hops = 2.5
    /// Somebody of the same shape who only does what has been done, where there is an echo one can see.
    public var echo: Echo? { _read { yield echoes.first } }
    public private(set) var handOpen = false
    /// Whether a finger is down, and on what it came down.
    /// Where somebody was last, for when nobody is there any more.
    private var stood = Spot(0, 0)

    /// bodies: whoever has been grown already. `needs` says who is still missing.
    public init(_ world: World, _ seen: MorrowCore.Seen, kept: Kept = Kept(), words: Words = .all, bodies: [EntityID: Outer] = [:]) {
        worlds = [world]; self.words = words; telling = Telling(kept); self.seen = seen; clock = Double(seen.now); if kept.found.contains(world.place.country.id) { self.world.found = true }; self.world.tell(seen, anew: true); self.world.showPaths(); gather(); for o in things where o.cloth != nil { self.world.clears(o.at, o.size * 1.15) }; floors = [self.world.underfoot]; _ = telling.chapter(who); resume()
        for i in actors.indices { begin(i) }; for (id, o) in bodies { grown(o, for: id) }
    }
    /// What is left of the last time the country's word was said, after nobody has looked for a while.
    private mutating func resume() { ears.anew(); if let s = kept.said[world.place.country.id] { world.resume(after: Double(seen.now - s)) } }

    /// Everybody who is there and of whom nobody has taken leave. The first of them is the one that this is about.
    private var here: [Being] { let all = seen.beings.filter { !telling.kept.parted.contains($0.id) }, first = all.filter { $0.id == telling.first }; return ((first.isEmpty ? all : first + all.filter { $0.id != telling.first }).prefix(max(1, Self.most - guests.count)) + guests).prefix(Self.most).map(played) }
    public var who: Being? { (telling.first.flatMap { f in seen.beings.first { $0.id == f && !telling.kept.parted.contains(f) } } ?? seen.beings.first { !telling.kept.parted.contains($0.id) }).map(played) }
    /// As life says, or as the visit does that they are in. And whoever has just come out of an egg does nothing of its own for a minute but look at the one
    /// who held it. Life goes on meanwhile, and after that minute one sees what it has come to.
    private func played(_ b: Being) -> Being { var b = beside?.played(b, seen.now) ?? b; if isNew(b), b.activity?.doer == b.id { b.activity = nil }
        if let o = refused, b.id == seen.beings.first?.id, b.hatched != nil, b.death == nil, b.activity?.action != "Action_Sleep" { b.activity = MorrowCore.Activity(id: o.id, action: o.action, doer: MorrowCore.Seen.caretaker, other: b.id, began: o.at, ends: o.at + Self.refuses) }
        return b }
    /// It has just been asked for something, and won't. For life that is over at once; here one sees it for a while.
    private var refused: Outcome? { seen.outcomes.last.flatMap { $0.end == .declined && seen.now - $0.at < Self.refuses ? $0 : nil } }
    private static let refuses: Second = 5
    private var born: (id: EntityID, at: Double)?
    private func isNew(_ b: Being) -> Bool { born.map { $0.id == b.id && t - $0.at < 60 } == true && b.hatched != nil && b.death == nil }
    private func cue(_ b: Being) -> Beside.Cue? { b.hatched != nil && b.death == nil ? beside?.cues[b.id] : nil }
    public var kept: Kept { telling.kept }
    /// Where an egg lies in this country, and whether whoever this is about is still in theirs, as far as anybody has seen.
    private var beginning: Beginning { .of(world.place.country.id) }
    private var unborn: Bool { who.map { $0.hatched == nil || telling.kept.awaited.contains($0.id) && (telling.breaking ?? 0) < Chapter.seen } ?? false }
    /// An egg that lies, or opens, where this country has its first one.
    private var begins: Bool { unborn && who.map { $0.place == beginning.place && telling.kept.lies[$0.id] == nil } == true }
    /// Whoever this is about, as they are drawn.
    public var figure: Figure? { who == nil ? nil : actors.first?.figure }
    /// Somebody who is there, by who it is, and everybody.
    public func figure(of id: EntityID) -> Figure? { actors.first { $0.id == id }?.figure }
    var crowd: [Figure] { actors.compactMap(\.figure) }
    /// Everybody's bodies, eggs, shells and flowers, for whoever draws them.
    public var parts: [Figure.Part] { actors.flatMap { $0.figure?.parts ?? [] } + (echo?.parts ?? []) }
    private var at: V3 { actors.first.map { place($0) } ?? V3(stood.x, world.place.land.y(stood.x, stood.z), stood.z) }
    private func place(_ a: Actor) -> V3 { a.figure?.at ?? V3(a.x, world.place.land.y(a.x, a.z), a.z) }
    private var heading: Double { actors.first.map { $0.figure?.heading ?? $0.heading } ?? 0 }
    private var asleep: Bool { who?.activity?.action == "Action_Sleep" }
    private func thing(_ kind: String) -> Thing? { seen.things.first { $0.kind == "ThingKind_" + kind } }
    private var ball: Int? { things.firstIndex { $0.kind == .ball } }
    private var ground: Ground { let u = underfoot; return Ground { u($0, $1) } }
    /// Made once: what lies there flat stays there.
    private var underfoot: @Sendable (Double, Double) -> Double { floors.first ?? world.underfoot }
    private var floors: [@Sendable (Double, Double) -> Double] = []
    /// The same for what falls and rolls: that swims where the water is deep.
    private var shore: Ground { guard let b = ballAt, let w = world.water(b.x, b.z) else { return ground }; let u = underfoot; return Ground { max(u($0, $1), w - 0.07) } }
    /// For tests: what lies there, and how much of whoever this is about rock or snow hides now.
    func lying(_ id: EntityID) -> Stuff? { things.first { $0.id == id } }
    var lies: [Stuff] { things }
    var hiddenNow: Double { figure.map { world.place.hides(world.eye.at, [$0.middle, $0.middle + V3(0, $0.tall * 0.35, 0), $0.middle - V3(0, $0.tall * 0.3, 0)]) } ?? 0 }
    /// Where the ball is, if there is one.
    public var ballAt: V3? { ball.map { things[$0].at } }
    public var ballId: EntityID? { ball.map { things[$0].id } }
    /// Whether whoever this is about can be seen doing what life says. Until then they are on their way there.
    public var isDoing: Bool { who?.activity != nil && actors.first?.since != nil }
    private var blanketHangs: Bool { world.place.line != nil && !left && !things.contains { $0.cloth != nil } && thing("Blanket").map { $0.heldBy == nil && $0.place == "PlaceKind_Den" } == true }
    /// It died too early. What is left of it is its blanket, where it lay.
    private var left: Bool { who?.death?.illness != nil }
    /// It comes because it was called.
    private static let comes = ["Action_RunToMeet", "Action_ComeWhenCalled", "Action_GoAlong", "Action_ComeAlong"]
    /// What something does to them that has just happened out there; and what is done right where they are, without going anywhere for it first.
    private static let stirs: Set = ["Action_GoAndSee", "Action_Flinch", "Action_LookUp"], onTheSpot = stirs.union(["Action_TurnItsHead", "Action_LeanIn", "Action_ShyAway", "Action_ComeAlong"])
    /// Whoever has made up its mind to come sets off at once. Life counts it as there only when it can have got there (`Being.next`), and until then it still says what it did before. From its setting off until
    /// it has been with us for a while that is one and the same coming, so it has one number, below all of life's.
    private func setsOff(_ s: MorrowCore.Seen) -> MorrowCore.Seen {
        var s = s
        for (i, b) in s.beings.enumerated() {
            guard let a = [b.activity, b.next].compactMap({ $0 }).first(where: { $0.doer == b.id && ($0.other ?? MorrowCore.Seen.caretaker) == MorrowCore.Seen.caretaker && Self.comes.contains($0.action) }) else { continue }
            let id = -7 - Self.comes.firstIndex(of: a.action)!, was = seen.beings.first { $0.id == b.id }?.activity; if a == b.activity, was?.id != id { continue }
            s.beings[i].activity = Activity(id: id, action: a.action, doer: a.doer, other: a.other, thing: a.thing, began: was?.id == id ? was!.began : s.now, ends: a == b.activity ? a.ends : a.ends + 20, answers: a.answers)
        }
        return s
    }
    /// What is done with the ball, wherever that is.
    private static let plays = ["Action_PlayCatch", "Action_Push", "Action_ChaseTogether"]
    /// What the sky shows of how it feels (wild/countries/wind/index.js).
    private var mood: Mood {
        guard let b = who, b.hatched != nil, b.death == nil else { return Mood() }
        func s(_ n: String) -> Double { b.states["State_" + n] ?? 0 }
        var m = Mood(); m.fear = b.signs.contains("WarningSign_Cowering") ? 1 : smooth(0.55, 0.9, s("Stress"))
        m.glad = max(smooth(0.35, 0.75, s("Delight")), (Self.comes + ["Action_PlayCatch", "Action_Tumble", "Action_GoWithTheWind"]).contains(b.activity?.action ?? "") ? 1 : 0)
        m.low = b.signs.contains { $0 != "WarningSign_Cowering" && $0 != "WarningSign_Sneezing" } ? 1 : max(s("Longing"), s("Sulking"), s("Hunger")); return m
    }
    /// Towards us, from somewhere.
    private func us(_ p: V3) -> Double { let e = world.eye.at - p; return atan2(e.x, e.z) }
    private var us: Double { us(at) }
    /// An egg, a hatching, a goodbye, or an ordinary day.
    public var chapter: Chapter { var l = telling; return l.chapter(who) }

    // Life says.

    public mutating func tell(_ s: MorrowCore.Seen) {
        let was = who, before = seen.now, no = refused?.id, s = setsOff(s); seen = s; if let o = refused, o.id != no { feelings.append(.refused); if !asleep { speak(.no) } }; if abs(clock - Double(s.now)) > 2 { clock = Double(s.now) }; let b = who; world.tell(s, anew: s.now - before > 30); if s.now - before > 30 { resume() }
        if let o = s.outcomes.last, o.end == .completed, s.now - o.at < 2, Self.comes.contains(o.action) || o.action == "Action_Tumble" || o.action == "Action_PlayCatch" { pleased = t }
        if let a = b?.activity, a.answers != nil, a.id != actors.first?.doing { feelings.append(.answered) }
        gather(); _ = telling.chapter(b); if b?.id != was?.id { touched = false; near = 0; echoes = []; if was != nil || away.stand == nil { away = Away() } } // whoever comes after one finds one where one stands
        for (i, o) in here.enumerated() {
            let same = i > 0 || (b?.id == was?.id && (b?.place == was?.place || o.activity.map { $0.id < 0 } == true) && (b?.hatched == nil) == (was?.hatched == nil) && (b?.death == nil) == (was?.death == nil)); if o.activity?.id != actors[i].doing || !same || actors[i].from != nil && actors[i].goal == nil { begin(i) }
        }
    }
    /// Who is there now, and what lies there.
    private mutating func gather() {
        let all = here, home = world.spot("PlaceKind_Clearing")!, first = actors.isEmpty && stood == Spot(0, 0); if let a = actors.first { stood = Spot(place(a).x, place(a).z) }
        if let nest { for b in all where b.hatched == nil && b.death == nil && telling.kept.lies[b.id] == nil && !actors.contains(where: { $0.id == b.id }) {
            let there = telling.kept.lies.values.filter { hypot($0.x - nest.x, $0.z - nest.z) < 1 }.count; telling.kept.lies[b.id] = Spot(nest.x + 0.36 * Double(there), nest.z)
        } }
        actors = all.enumerated().map { i, b in
            if let a = actors.first(where: { $0.id == b.id }) { return a }
            if let p = cue(b)?.from { var a = Actor(id: b.id, x: p.x, z: p.z, heading: p.heading); a.doing = b.activity?.id; return a }
            // One is here by oneself, and somebody has come along after all: they come in by the way one came.
            if let s = away.stand, b.hatched != nil, b.death == nil, !telling.kept.awaited.contains(b.id), let g = away.gate ?? world.borders.min(by: { length($0.at - s.at) < length($1.at - s.at) })?.at {
                var a = Actor(id: b.id, x: g.x, z: g.z, heading: atan2(s.at.x - g.x, s.at.z - g.z)); a.from = (g.x, g.z, a.heading); return a
            }
            // Whoever comes after somebody has gone is where they were. Else at their own place, and not on top of each other.
            if [.egg, .shut].contains(stage(b)), let p = telling.kept.lies[b.id] { return Actor(id: b.id, x: p.x, z: p.z, heading: 0.5) }
            if i == 0, [.egg, .shut].contains(stage(b)), b.place == beginning.place { return Actor(id: b.id, x: beginning.x, z: beginning.z, heading: beginning.heading) }
            let p = world.spot(b.place) ?? home, c = all.count == 1 && !first ? (stood.x, stood.z) : (p.x + [0, 1.4, -1.4, 2.4][i], p.z + [0, 0.5, 0.4, -0.9][i]), q = world.free(c.0, c.1, 0.4)
            var a = Actor(id: b.id, x: q.x, z: q.z, heading: 0.6 - Double(i) * 0.9); a.since = b.activity.map { max(0, Double(seen.now - $0.began)) }; a.doing = b.activity?.id; return a
        }
        // What life says lies there. A blanket on its bough is the country's to draw, and whoever has it on has it on here too.
        let old = things, ground = ground; kinds = [Self.gift: kinds[Self.gift] ?? ""]
        things = seen.things.compactMap { s in
            kinds[s.id] = s.kind; let was = old.first { $0.id == s.id }, used = all.contains { b in b.activity?.thing == s.id || b.wrapped.contains { $0.thing == s.id } }
            // A finger has it, or had it just now: nobody takes it away from there, whatever life makes of it meanwhile.
            if let was, inHand(s.id), was.much > 0.01 { return was }
            switch s.kind {
            case "ThingKind_Blanket":
                if left { let p = at; return Stuff(s.id, .cloth, at: V3(p.x, 0, p.z), size: 0.36, heading: 0.4, ground) }
                if let was, was.held || used || s.heldBy == nil { return was }; if (s.heldBy != nil || blanketHangs) && !used { return nil }
                let p = world.spot(s.place) ?? home, size = actors.first?.figure?.blanket ?? 0.5, n = near(p, home), q = world.free(n.x, n.z, size * 1.2); return Stuff(s.id, .cloth, at: V3(q.x, 0, q.z), size: size, heading: 0.5, ground)
            case "ThingKind_Ball": if let was { return was }; let near = all.first.flatMap { world.spot($0.place) } ?? home, b = all.first.map(isSmall) == true ? behind() : world.free(near.x - 1.5, near.z + 0.9, Self.ballSize); return Stuff(s.id, .ball, at: V3(b.x, world.place.land.y(b.x, b.z) + Self.ballSize, b.z), size: Self.ballSize, ground)
            case "ThingKind_Apple", "ThingKind_Cheese", "ThingKind_Brush":
                // What a hand holds out isn't on the ground yet, and what life counts less of has been eaten.
                if s.heldBy != nil && !used || !world.knows(s.place) || all.contains(where: { $0.activity?.thing == s.id && $0.activity?.doer == MorrowCore.Seen.caretaker }) { return nil }
                if var w = was { if !used { w.much = s.states["State_Intact"] ?? 1 }; return w }
                let i = first ? nil : all.firstIndex { $0.place == s.place }, tall = actors.first?.figure?.tall ?? 0.5, p = i.map { place(actors[$0]) } ?? V3(world.spot(s.place)?.x ?? home.x, 0, world.spot(s.place)?.z ?? home.z), a = Double(s.id % 97) * 2.4, far = i == nil ? 0.75 + 0.12 * Double(s.id % 5) : (actors[i!].figure?.room ?? 0.3) + 0.3
                let q = dry(world.free(p.x + cos(a) * far, p.z + sin(a) * far, 0.12), p), food = s.kind != "ThingKind_Brush"; var o = Stuff(s.id, food ? .food : .other, at: V3(q.x, world.place.land.y(q.x, q.z) + 0.1, q.z), size: 0.03 + 0.057 * clamp(tall), heading: a, ground); if !food { o.at.y -= 0.1 }; o.much = s.states["State_Intact"] ?? 1; return o
            case "ThingKind_CardboardBox":
                // Beside them, a little behind, and open to us, so that one sees who is in it. They fit into it.
                if s.heldBy != nil || !world.knows(s.place) { return nil }; if let was { return was }; let p = world.spot(s.place) ?? home, side = p.side ?? world.place.side, size = clamp((actors.first?.figure?.room ?? 0.3) * 1.9, 0.3, 1.1), from = V3(p.x + sin(side) * 4, world.place.land.y(p.x, p.z) + 1.3, p.z + cos(side) * 4)
                // Not on the blanket, which is to the left, and where one can see it.
                let all = [-1.9, -1.3, -2.5, 2.4, 1.5, -0.8, 0.9].flatMap { a in [size + 0.55, size + 1.1].map { far in (.pi / 2 - side + a, far) } }.map { a, far in dry(world.free(p.x + cos(a) * far, p.z + sin(a) * far, size), V3(p.x, 0, p.z), wide: size) }
                let q = all.first { q in hypot(q.x - p.x, q.z - p.z) > size + 0.35 && world.place.hides(from, [V3(q.x, world.place.land.y(q.x, q.z) + size * 0.6, q.z)]) == 0 } ?? all[0]; return Stuff(s.id, .box, at: V3(q.x, world.place.land.y(q.x, q.z), q.z), size: size, high: size, heading: side + 0.35, ground)
            default: return nil
            }
        }
        // There is only one blanket: once its own is there, the one in the hand was that.
        let own = things.contains { $0.cloth != nil }; things += old.filter { $0.id == Self.gift && !(own && $0.cloth != nil) }
    }

    // Bodies. They are grown beside the main thread, by what life says somebody looks like.

    /// Somebody who has no body yet, or has outgrown it. hatches, lies, few: for `Outer`.
    public struct Need: Sendable { public let id: EntityID, hatches, lies, few: Bool }
    public var needs: [Need] {
        zip(actors, here).compactMap { a, b in
            let s = stage(b), few = actors.count > 1, other = a.was != s && !(a.was == .shut && s == .there)
            return a.figure == nil || other || a.few != few || (s != .dead && seen.now - a.grown > Self.grows) ? Need(id: a.id, hatches: s == .shut, lies: s == .dead, few: few) : nil
        }
    }
    /// Seconds after which one sees that somebody has grown.
    private static let grows: Second = 1800
    private func stage(_ b: Being) -> Stage { b.death != nil ? .dead : b.hatched == nil ? .egg : telling.kept.awaited.contains(b.id) ? .shut : .there }
    public mutating func grown(_ o: Outer, for id: EntityID) {
        guard let i = actors.firstIndex(where: { $0.id == id }), let n = stands(i, o) else { return }; let b = here[i]; actors[i].new = true; defer { actors[i].new = false }; for _ in 0..<n.times { act(i, b, 1 / 30) }; guard n.times > 1 else { return } // in parts: see `step`
        // However large they are, there is room between them.
        if n.free, telling.kept.lies[id] == nil { for j in actors.indices where j != i && makesRoom(i, j) { act(i, b, 1 / 30) } }
        if i == 0 { world.again(); looked = 0; aside = 0; if things.contains(where: { $0.kind == .box }) { things.removeAll { $0.kind == .box }; gather() } } // now one knows how large a box has to be
    }
    /// Gives a body to one of them where they are, and says for how many moments they have to live until they stand there as they are, and whether they stand just anywhere.
    /// Nil: they had one already.
    private mutating func stands(_ i: Int, _ o: Outer) -> (times: Int, free: Bool)? {
        actors[i].grown = seen.now; actors[i].was = stage(here[i]); actors[i].few = o.few; if actors[i].figure != nil { actors[i].figure!.become(o); return nil }
        // Whoever is seen for the first time has been doing for a while what it does: it is there already, lies there if it is asleep or ill, and nobody sees it fall over.
        let b = here[i], g = actors[i].goal.flatMap { $0.run ? nil : $0 }
        // Whoever comes to visit walks in from where they come from.
        if let p = cue(b)?.from { actors[i].figure = Figure(o, p.x, p.z, heading: p.heading, in: world); return (1, false) }
        if let p = actors[i].from { actors[i].figure = Figure(o, p.x, p.z, heading: p.heading, in: world); actors[i].from = nil; pastTheEye(i); send(i); return (1, false) }
        actors[i].figure = Figure(o, g?.x ?? actors[i].x, g?.z ?? actors[i].z, heading: g?.face ?? (b.signs.isEmpty && b.death == nil ? actors[i].heading : slant(b) - Double(i) * 0.6), in: world); if g == nil { send(i) }; if b.activity != nil { actors[i].since = max(12, actors[i].since ?? 0) }; return (60, g == nil)
    }
    /// Whoever comes in after one comes from behind one. Somebody large would fill all of the picture on the way, so they pass a good step beside the eye, on the side where there is room, and go on until all of them is seen.
    private mutating func pastTheEye(_ i: Int) {
        guard let f = actors[i].figure, let s = away.stand, f.room > 0.45 else { return }; let e = world.eye, look = normalize(V3(s.at.x - e.at.x, 0, s.at.z - e.at.z)), side = V3(look.z, 0, -look.x), wide = f.room + 1.1, far = length(V3(s.at.x - e.at.x, 0, s.at.z - e.at.z)); var behind = max(1.5, -dot(f.at - e.at, look))
        func at(_ k: Double, _ ahead: Double, _ w: Double) -> V3 { V3(e.at.x, 0, e.at.z) + look * ahead + side * (k * w) }
        func room(_ k: Double) -> Double { (0...16).map { let q = Double($0) / 16, p = at(k, mix(-behind, far, q), mix(wide, 0.5, q * q)); return min(1.5, place.stones?.away(p.x, p.z) ?? 1.5) }.min()! }; let place = world.place, k = room(1) > room(-1) ? 1.0 : -1
        if room(k) < f.room * 0.7 { behind = -0.3 } // something stands on both sides behind one: then it comes in right beside one, where nobody has looked
        let a = at(k, -behind, wide), b = at(k, far + f.front * 0.6, 0.5), p = world.free(a.x, a.z, f.room), q = world.free(b.x, b.z, f.room); actors[i].figure!.put(p.x, p.z, heading: atan2(q.x - p.x, q.z - p.z)); actors[i].goal = Goal(x: q.x, z: q.z, near: 0.3, run: true, face: atan2(e.at.x - q.x, e.at.z - q.z) + 0.5 * k)
    }
    private mutating func makesRoom(_ i: Int, _ j: Int) -> Bool {
        guard let o = actors[j].figure, let f = actors[i].figure else { return false }
        let d = V3(f.at.x - o.at.x, 0, f.at.z - o.at.z), l = length(d), way = l > 0.01 ? d / l : V3(1, 0, 0), least = f.wide(way) + o.wide(way) + 0.25; guard l < least else { return false }; let q = world.free(o.at.x + way.x * least, o.at.z + way.z * least, 0.3); actors[i].figure!.put(q.x, q.z, heading: f.heading); return true
    }

    /// Grows whoever is missing here and now: at the beginning, when there is no picture yet to hold up.
    public mutating func grow(by life: any Life) { for n in needs { if let f = life.form(of: n.id, at: nil) { grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } } }

    /// Somebody has begun something else: where does one go for that, in this country? moved: it is the place that has gone somewhere else.
    private mutating func begin(_ i: Int, moved: Bool = false) {
        let b = here[i], a = b.activity, from = place(actors[i]);
        if a?.id != actors[i].doing { actors[i].since = nil }; actors[i].doing = a?.id; actors[i].still = 0
        // It nods off: once, and only if somebody has seen it lie down.
        if i == 0 { if let a, a.action == "Action_Sleep" || a.action == "Action_Nap" { if seen.now - a.began < 4, !moved { speak(.sleep, gap: 60, after: 3.5) } } else { ears.hold(.sleep) } }
        if b.hatched == nil || b.death != nil || cue(b) != nil { actors[i].goal = nil; actors[i].figure?.stop(); return }
        let own = actors[i].figure?.room ?? 0.3
        func round(_ far: Double, _ place: Place.Corner) -> Goal {
            let a = chance.next(0, 6.283), d = far * chance.next(0.35, 1); var x = place.x + cos(a) * d, z = place.z + sin(a) * d
            // Nobody lies down on somebody else.
            for (j, o) in actors.enumerated() where j != i {
                let p = o.goal.map { V3($0.x, 0, $0.z) } ?? self.place(o), dx = x - p.x, dz = z - p.z, l = (dx * dx + dz * dz).squareRoot(), least = own + (o.figure?.room ?? 0.3) + 0.5
                if l < least { x = p.x + (l < 0.01 ? 1 : dx / l) * least; z = p.z + (l < 0.01 ? 0 : dz / l) * least }
            }
            // Whoever lies down needs as much room as they are long.
            let long = actors[i].figure.map { ($0.front - $0.behind) * 0.42 } ?? 0, q = world.free(x, z, max(0.5, own, min(1.5, long))); return Goal(x: q.x, z: q.z, near: 0.1, run: false, face: place.face)
        }
        let place = world.spot(b.place) ?? world.spot("PlaceKind_Clearing")!; var goal: Goal?; actors[i].lay = V3(place.x, 0, place.z); let has = a?.thing.map { id in things.contains { $0.id == id } } == true
        // Whoever plays is on the ground before it, and stays there while that goes on.
        // Whoever is called from another place comes as far as that.
        let waits = i == 0 && Self.comes.contains(a?.action ?? "") ? away.stand.map { away.leaves == nil ? stops($0, from) : Spot($0.at.x, $0.at.z) } : nil
        let d = V3(sin(us(from)), 0, cos(us(from))) * 1.7, to = calledTo ?? waits ?? Spot(from.x + d.x, from.z + d.z), bank = dry(world.free(to.x, to.z, 0.5), from, wide: a?.action == "Action_BringForComfort" ? 0.6 : 0), you = a?.action == Act.playCatch.rawValue ? level(from) : bank; actors[i].you = V3(you.x, world.place.land.y(you.x, you.z), you.z)
        // To what has come there by itself it goes from where it is to be seen. With somebody, and with a thing, it finds its way by itself.
        if let w = wild(b) { goal = beside(w, i, b) } else if a != nil, partner(i, b) != nil {
        } else {
            switch a?.action {
            case nil where moved: goal = round(place.r, place)
            case let d? where Self.onTheSpot.contains(d): if i == 0, ["Action_LeanIn", "Action_ShyAway", "Action_ComeAlong"].contains(d) { near = t + 30 }
            case nil, "Action_Tumble", "Action_Hop", "Action_BringForComfort", "Action_PlayCatch", "Action_Push", "Action_ChaseTogether": break
            case "Action_RunToMeet", "Action_ComeWhenCalled", "Action_GoAlong": if i == 0 { near = t + 30 }
            case "Action_Eat", "Action_Investigate": if !has { goal = round(max(1.4, place.r), place) }
            case "Action_Cuddle" where a?.doer == MorrowCore.Seen.caretaker: // whoever has their back to us turns round first, so that one sees how they like it
                if i == 0 { near = t + 30 }; if let f = actors[i].figure, f.out, f.lies == nil { let u = us(from), off = atan2(sin(f.heading - u), cos(f.heading - u)); if abs(off) > 1.5 { goal = Goal(x: from.x, z: from.z, near: 1, run: false, face: u + (off < 0 ? -0.9 : 0.9)) } }
            case "Action_Sleep": goal = round(min(place.r, 0.8), place); goal!.face = place.face ?? slant(b) // so that one sees who sleeps there, and not only how long they are
            default: if a?.doer == MorrowCore.Seen.caretaker { if i == 0 { near = t + 30 } } else { goal = round(place.r, place) }
            }
        }
        // From another country it comes as far as where one stands.
        if let p = actors[i].from, let s = away.stand { let d = V3(p.x - s.at.x, 0, p.z - s.at.z), l = max(length(d), 0.01), q = world.free(s.at.x + d.x / l * min(l, 1.2), s.at.z + d.z / l * min(l, 1.2), max(0.4, own)); goal = Goal(x: q.x, z: q.z, near: 0.2, run: true, face: nil) }
        if i == 0 { calledTo = nil }; actors[i].goal = goal; send(i)
    }
    /// Where whoever comes stops before somebody who stands there: the larger they are the farther off, or one would see nothing of them but a nose. What is missing then the eye goes back.
    private mutating func stops(_ s: Away.Stand, _ from: V3) -> Spot {
        guard let f = figure else { return Spot(s.at.x, s.at.z) }; let far = framed(from: s.yaw).far, d = V3(from.x - s.at.x, 0, from.z - s.at.z), l = length(d), more = max(0, far - Away.near - f.front), k = min(more, 0.35 * l), p = s.at + (l < 1e-6 ? .zero : d / l * k); away.stops = V3(p.x, s.at.y, p.z); away.back = Away.near + more - k; return Spot(p.x, p.z)
    }
    /// Where a blanket lies that life says is there: on the side of that place from which it is soonest in the picture, where it is dry and no rock hides it. Of its own place it lies beside whoever is there.
    private func near(_ p: Place.Corner, _ home: Place.Corner) -> (x: Double, z: Double) {
        let d = V3(home.x - p.x, 0, home.z - p.z), l = length(d), side = world.place.side, eye = V3(home.x + sin(side) * 9, world.place.land.y(home.x, home.z) + 1.6, home.z + cos(side) * 9), from = V3(p.x, 0, p.z); if l < 0.5 { return dry((p.x - 0.7, p.z - 0.5), from) }
        for far in [1.5, 1.1, 0.7] { let w = d / l * min(far, l * 0.6), q = dry(world.free(p.x + w.x, p.z + w.z, 0.5), from, wide: 0.45), y = world.place.land.y(q.x, q.z); if hypot(q.x - beginning.x, q.z - beginning.z) > 1.25, hypot(q.x - home.x, q.z - home.z) > 0.9, world.place.hides(eye, [V3(q.x, y + 0.1, q.z)]) == 0 { return q } } // not where an egg lies, or whoever lives there
        return dry((p.x - 0.7, p.z - 0.5), from)
    }
    /// As far towards there as the ground is dry, or if it is wet here as well, the nearest place that isn't. wide: and so much round it, for a blanket.
    private func dry(_ p: (x: Double, z: Double), _ from: V3, wide: Double = 0) -> (x: Double, z: Double) {
        guard let w = world.place.water ?? world.place.setting?.mirror else { return p }; let land = world.place.land
        func isDry(_ x: Double, _ z: Double) -> Bool { [(0.0, 0.0), (1, 0), (-1, 0), (0, 1), (0, -1)].allSatisfy { land.y(x + $0.0 * wide, z + $0.1 * wide) > w + 0.02 } }
        for k in [1, 0.8, 0.6, 0.4, 0.2] { let x = mix(from.x, p.x, k), z = mix(from.z, p.z, k); if isDry(x, z) { return (x, z) } }; guard wide > 0 else { return (from.x, from.z) }
        for r in 1...12 { for k in 0..<16 { let a = Double(k) * .pi / 8, q = world.free(from.x + sin(a) * Double(r) * 0.4, from.z + cos(a) * Double(r) * 0.4, 0.3); if isDry(q.x, q.z) { return q } } }; return (from.x, from.z)
    }
    /// A keyboard covers the lower half while somebody gets a name. Then there is only room for their face, and nothing else counts or comes.
    private var isTight: Bool { buttonsFrom < 0.72 }
    /// An egg, or somebody who hasn't been out of it for long: one looks at them from so near that a ball beside them would be larger than they are.
    private func isSmall(_ b: Being) -> Bool { b.hatched.map { seen.now - $0 < 4 * 86400 } ?? true }
    /// A few steps behind them, as we look there, where it is dry and nothing stands.
    private func behind() -> (x: Double, z: Double) {
        let p = actors.first.map(place) ?? at, land = world.place.land, side = stage(here[0]) == .egg && begins ? beginning.side : world.place.side; var best = (x: p.x, z: p.z, bad: 9e9)
        for far in [3.6, 3.2, 4] { for k in 0...9 { for s in k == 0 ? [1.0] : [-1.0, 1] { let a = side + .pi + (0.25 + Double(k) * 0.2) * s, x = p.x + sin(a) * far, z = p.z + cos(a) * far, q = world.free(x, z, 0.35), e = 0.15, steep = hypot(land.y(x + e, z) - land.y(x - e, z), land.y(x, z + e) - land.y(x, z - e)) / (2 * e), bad = Double(k) * 0.2 + abs(far - 3.6) + hypot(q.x - x, q.z - z) * 6 + max(0, steep - 0.3) * 8 + (world.water(x, z).map { land.y(x, z) < $0 + 0.03 } == true ? 20 : 0); if bad < best.bad { best = (x, z, bad) } } } }
        return (best.x, best.z)
    }
    /// So far from the eye the ball takes a fifth of the breadth of the picture, and it is never to take more.
    private static func least(_ e: Eye) -> Double { ballSize / (0.17 * e.half * e.aspect) }
    /// Before them, as far toward us as may be, where a ball stays that is laid down there: not in the water, not among stones, not on a slope, and not below the
    /// picture, which is soon reached before somebody small whom one sees from near by.
    private func level(_ from: V3) -> (x: Double, z: Double) {
        let land = world.place.land, u = us(from), lowest = min(buttonsFrom, 0.9) - 0.04, small = who.map(isSmall) == true; var best = (x: from.x, z: from.z, bad: 9e9)
        for far in [1.7, 1.2, 2.3, 0.8, 0.5] { for k in 0...12 { for s in k == 0 ? [1.0] : [1.0, -1] {
            let a = u + Double(k) * 0.25 * s, x = from.x + sin(a) * far, z = from.z + cos(a) * far, q = world.free(x, z, 0.45), y = land.y(x, z), w = world.water(x, z) ?? -.infinity, e = 0.15, steep = hypot(land.y(x + e, z) - land.y(x - e, z), land.y(x, z + e) - land.y(x, z - e)) / (2 * e), p = world.follow.seen(V3(x, y, z))
            let bad = Double(k) * 0.25 + max(0, -cos(Double(k) * 0.25)) * 6 + abs(far - 1.7) * 0.5 + max(0, steep - 0.2) * 8 + hypot(q.x - x, q.z - z) * 6 + (y < w + 0.03 ? 20 : 0) + max(0, p.y - lowest) * 12 + (small ? max(0, cos(Double(k) * 0.25) * far - 0.25) * 4 : 0) + max(0, abs(p.x - 0.5) - 0.34) * 14; if bad < best.bad { best = (x, z, bad) }
        } } }
        return (best.x, best.z)
    }
    /// Half to us, from where one looks there.
    private func slant(_ b: Being) -> Double { (world.spot(b.place)?.side ?? world.place.side) + 0.2 }
    /// Who else of those who are there is in what somebody does.
    private func partner(_ i: Int, _ b: Being) -> Int? { b.activity.flatMap { a in actors.firstIndex { $0.id == (a.doer == b.id ? a.other : a.doer) } }.flatMap { $0 == i ? nil : $0 } }
    /// What has come there by itself and somebody does something with: berries, a butterfly. Of guests nobody here knows what they mean.
    private func wild(_ b: Being) -> Laid? { b.activity.flatMap { a in a.doer == b.id && !guests.contains { $0.id == b.id } ? a.thing : nil }.flatMap { world.thing($0) } }
    /// So near that its nose is there, or as far off as one leaps, and from the bank of any water. Whoever eats doesn't do it with their back to us.
    private func beside(_ w: Laid, _ i: Int, _ b: Being) -> Goal {
        let p = place(actors[i]), d = V3(p.x - w.at.x, 0, p.z - w.at.z), l = length(d), y = world.spot(b.place)?.side ?? world.place.side, us = V3(sin(y), 0, cos(y)); var way = l > 0.01 ? d / l : V3(0, 0, 1)
        if b.activity?.action == "Action_Eat", dot(way, us) > 0.1 { let s = V3(us.z, 0, -us.x); way = normalize(s * (dot(way, s) < 0 ? -1 : 1) - us * 0.25) }
        let q = world.beside(w.at, way, (actors[i].figure?.reach ?? 0.5) + (b.activity?.action == Self.leaps ? (actors[i].figure?.leaps ?? 1) + 0.4 : 0)); return Goal(x: q.x, z: q.z, near: 0.1, run: false, face: atan2(w.at.x - q.x, w.at.z - q.z))
    }
    private static let leaps = "Action_ChaseOff"
    /// The same as something to act with (`Stuff`), for one moment: it lives in the country, which says where it is and how much is left of it. An animal that
    /// doesn't sit there is on its way, and nobody creeps up to that.
    private func stuff(_ w: Laid) -> Stuff? {
        guard let id = w.id else { return nil }; let kind: Stuff.Kind = switch w.living { case .lies: w.kind.contains("Seed") ? .crumbs : .food; case .built: .nest; case .blooms: .other; default: .quick }
        var s = Stuff(id, kind, at: w.at, size: w.size, ground); s.much = w.left; if kind == .quick, !world.sits(id) { s.speed = Self.onTheWay }; return s
    }
    private static let onTheWay = V3(0, 0, 0.6)
    private mutating func send(_ i: Int) { if let g = actors[i].goal { actors[i].figure?.go(g.x, g.z, quick: g.run, near: g.near, face: g.face) } else { actors[i].figure?.stop() } }

    // A picture.

    /// Somebody has just been spoken to, and looks.
    private var listening: Bool { said.map { t - $0.at < 6 } ?? false || t - edge.stirred < 2.5 }

    public mutating func step(_ dt: Double) {
        // In parts, each with its own room: whoever moves a body, and an echo's after it, needs most of what there is (Boxed.swift).
        passes(dt); for (i, b) in here.enumerated() { act(i, b, dt) }; keepApart(dt); listen(); things(dt); stage(dt); sounds(dt)
    }
    private mutating func passes(_ dt: Double) {
        let shut = (telling.breaking ?? 0) < Chapter.falls; t += dt; breaks(dt); clock = min(max(clock + dt, Double(seen.now)), Double(seen.now) + 1.5); telling.step(dt, who, ready: actors.first?.figure?.canOpen == true); if shut, let s = telling.breaking, s >= Chapter.falls { touched = false; world.born(at: at); hear(EggNote(kind: .breaks, loud: 1, high: 1, felt: true)) }; if telling.breaking != nil, let b = who, born?.id != b.id { born = (b.id, t); near = t + 60 }
    }
    private mutating func things(_ dt: Double) {
        if let g = given, !(who?.activity?.action == g.act.rawValue || t - g.at < 1.6) { given = nil; lower() }; feelHand(dt)
        carry(dt); fall(dt)
    }
    private mutating func stage(_ dt: Double) {
        // Where its nose or its feet touch the water, there are rings.
        let b = who, a = b?.activity?.action, f = figure, gone = b?.death != nil, h = heading; var cast = Cast(); sip -= dt
        if sip < 0, let f, f.out { sip = 0.46; if a == "Action_Paddle", actors[0].since ?? 0 > 0.4 { world.ring(f.at.x + sin(h) * f.reach, f.at.z + cos(h) * f.reach, 1) } else if f.speed > 0.2 { world.ring(f.at.x, f.at.z, 0.6) } }

        // What the grass makes way for, and what presses it down.
        cast.speed = f?.speed ?? 0; cast.heading = h; cast.mood = mood; cast.tall = f?.tall ?? 0.5; cast.nose = f.map { $0.out ? $0.reach : $0.front } ?? 0.55; cast.stone = !echoes.isEmpty; cast.back = f?.back ?? at; cast.head = f.flatMap { $0.out ? SIMD4($0.head, $0.headSize) : nil }; cast.hangs = blanketHangs; cast.doing = a; cast.afraid = a == "Action_Hide" ? 1 : mood.fear
        if unborn || gone || telling.breaking != nil { cast.cradle = Cradle(held: warmth, born: telling.breaking.flatMap { $0 < Chapter.falls ? nil : $0 - Chapter.falls }, gone: gone) }
        let others = actors.dropFirst().compactMap { $0.figure?.limbs.first }; if let f, !gone { let l = f.limbs; cast.push = Array(l.prefix(1) + others + l.dropFirst()) }
        if let s = beside { cast.push.insert(contentsOf: s.push, at: min(cast.push.count, actors.count)); cast.press += s.press }
        weigh(&cast)
        for o in things where o.kind == .box { cast.press.append((o.at.x, o.at.z, o.size * 1.2)) }
        for f in actors.compactMap(\.figure) {
            if let l = f.lies { cast.press.append((l.x, l.y, l.z)) }
            for s in f.steps { cast.press.append((s.x, s.z, max(0.07, min(0.16, f.room * 0.35)))) }
        }
        if low == nil { for l in things where l.shown > 0 && !(beside?.hidesBall == true && l.kind == .ball) {
            if let c = l.cloth { cast.cloth = c.corners } else if let k = kinds[l.id] { cast.props.append(.init(kind: k, at: l.at, turn: Turn(l.turn), size: l.shown)) }
        } }
        meets(); look(&cast, dt); watch(&cast, dt); if let s = beside, let b, b.hatched != nil, !gone, f != nil { hold(s, &cast) }; warmth = toward(warmth, f?.out != true && t - edge.tapped < 6 ? f?.egg?.far ?? 1 : 0, 2, dt); world.step(dt, cast); showHow(dt)
        if world.found, !telling.kept.found.contains(world.place.country.id) { telling.kept.found.append(world.place.country.id) }
    }
    private mutating func showHow(_ dt: Double) { let can: (way: Hint.Way?, after: Double) = unborn ? Self.shows(chapter) : (beside?.shows == nil ? nil : .tap, 10); edge.hint.step(dt, can.way, after: can.after, busy: touched || finger != nil || handOpen) }

    /// One of them for a moment: where it goes, and what life says it is doing there.
    private mutating func act(_ i: Int, _ b: Being, _ dt: Double) {
        guard actors[i].figure != nil else { return }; if stage(b) == .egg || stage(b) == .shut { remember(i, b) }; walk(i, b, dt); if i == 0, who != nil { lay() }
        // What has come there by itself is among the things as long as somebody does something with it, and if they leap at it, it is off.
        let w = wild(b).flatMap(stuff); if let w { things.append(w) }; let s = shows(i, b); actors[i].figure!.step(dt, s, &things); keepsOut(i, dt)
        if let w, let k = things.lastIndex(where: { $0.id == w.id }) { if w.kind == .quick, w.speed == .zero, things[k].speed != .zero { world.leap(at: w.id) }; things.remove(at: k) }
        if i == 0, who != nil { answer(dt, s) }
    }
    /// Two touch, and aren't in each other. Who is lighter goes aside further.
    private mutating func keepApart(_ dt: Double) {
        guard actors.count > 1 else { return }
        for i in actors.indices { for j in actors.indices where j > i { guard let a = actors[i].figure, let b = actors[j].figure, a.out, b.out, hypot(a.at.x - b.at.x, a.at.z - b.at.z) < 7 else { continue }
            let d = a.apart(from: b), l = length(d); if l < 0.01 { continue }; let m = a.tall * a.room, n = b.tall * b.room, k = n / max(1e-6, m + n), go = d / l * min(l * (1 - exp(-dt * 14)), 1.7 * dt); actors[i].figure!.shifts(go * k); actors[j].figure!.shifts(go * (k - 1))
        } }
    }
    /// Nobody is in a rock, a trunk or a wall, and nobody goes over the edge of the land. As quickly as one goes aside.
    private mutating func keepsOut(_ i: Int, _ dt: Double) {
        guard let f = actors[i].figure, f.out else { return }; let stands = f.stands, d = world.aside(f.trunk), l = length(d); if l > 0.01 { actors[i].figure!.shifts(d * (min(l, (1.2 + 1.2 * f.speed) * dt) / l)) }
        // What it goes to can lie so near a rock that it never quite gets there. Then it is there.
        actors[i].barred = l > 0.01 && f.going ? actors[i].barred + dt : max(0, actors[i].barred - dt); if actors[i].barred > 0.7, let g = actors[i].goal, hypot(g.x - f.at.x, g.z - f.at.z) < max(0.9, f.front) { actors[i].barred = 0; actors[i].figure!.stop(); if let a = g.face { actors[i].figure!.turn(a) } }
        // Nor in the eye of whoever goes by: it steps aside.
        guard world.walks else { return }; let e = world.eye.at; var most = 0.0, way = V3.zero; for p in stands { let v = V3(p.x - e.x, 0, p.y - e.z), far = length(v), need = p.z + 0.6 - far; if need > most { most = need; way = far > 0.05 ? v / far : V3(world.eye.right.x, 0, world.eye.right.z) } }
        if most > 0.01 { let r = world.eye.right, side = V3(r.x, 0, r.z) * (dot(way, r) < 0 ? -1 : 1), to = normalize(way + side * 0.8); actors[i].figure!.shifts(to * min(most, (1 + 1.2 * f.speed) * dt)) }
    }
    /// Where there is an echo that one can see, it does the same, only later.
    private mutating func answer(_ dt: Double, _ s: Showing) {
        guard let now = actors[0].figure, let e = world.echo, now.out else { echoes = []; return }
        if echoes.isEmpty { echoes = [Echo(now.outer, e, world.place.country, heading: .pi - now.heading)] }; echoes[0].step(dt, t, e, s, now, afraid: mood.fear)
    }
    private mutating func walk(_ i: Int, _ b: Being, _ dt: Double) {
        guard let f = actors[i].figure else { return }
        let a = b.activity?.action ?? "", me = i == 0 && who != nil, out = b.hatched != nil && b.death == nil, acts = b.activity.map { Figure.acts($0.action) } == true
        if let c = cue(b), c.go != nil || b.activity == nil {
            actors[i].figure!.follow(c); if actors[i].doing != b.activity?.id { actors[i].doing = b.activity?.id; actors[i].since = nil }; actors[i].since = (actors[i].since ?? 0) + dt; return
        } else if me, palm != nil || attends || thumb.stopped && handled, a != Act.cuddle.rawValue, !acts || actors[i].goal != nil {
            // Whoever is on their way stands still under a hand, and goes on when they have answered it.
            if f.going, !thumb.stopped { thumb.stopped = true; actors[i].figure!.stop() }; actors[i].since = nil; return
        } else if me, thumb.stopped { thumb.stopped = false; if a != Act.cuddle.rawValue { send(i) }; return
        } else if out, isNew(b), b.activity == nil { if !f.going, !(me && handled) { actors[i].figure!.turn(us(f.at)) }; actors[i].since = nil; return
        } else if out, acts, actors[i].goal == nil {
            // From here on it goes where that takes it.
            if actors[i].doing != b.activity?.id { actors[i].doing = b.activity?.id; actors[i].since = nil }; actors[i].since = (actors[i].since ?? 0) + dt; return
        } else if out, acts, !f.going { actors[i].goal = nil; actors[i].since = actors[i].since ?? 0; return
        } else if out, !f.going {
            // Whoever wanders stands for a moment where they have come to, and then goes on, for as long as life lets them.
            // And the place itself may have moved, as the warm stone does. Whoever sleeps stays where they are.
            actors[i].still += dt; if me, handled { actors[i].since = (actors[i].since ?? 0) + dt; return }; if a == "" || a == "Action_Wander", let p = world.spot(b.place), length(V3(p.x, 0, p.z) - actors[i].lay) > 0.5 { begin(i, moved: true) }; let u = us(f.at)
            if a == "Action_Wander", actors[i].still > 1.6 { begin(i) } else if actors[i].goal == nil, a == "", me && (touched || listening) { actors[i].figure!.turn(u + 0.35) }
        }
        if actors[i].figure!.going { actors[i].since = nil } else { actors[i].since = (actors[i].since ?? 0) + dt }
    }
    /// The hand that held something out is gone. Of food, what is left lies there; nothing else is ours to leave behind.
    private mutating func lower() {
        guard let k = things.firstIndex(where: { $0.id == Self.gift }) else { return }; let g = things[k]; things.remove(at: k); guard g.kind == .food, g.much > 0.05 else { return }
        var s = Stuff(g.id, .food, at: g.at, size: g.size, heading: g.heading, ground); s.much = g.much; things.append(s)
    }
    /// Where on them a finger there in the picture is, and how far beside them, in shares of its height. What is thin is found also half a finger beside it.
    private func skin(_ x: Double, _ y: Double) -> (at: V3, by: V3, beside: Double) { guard let f = figure else { return (at, at, 9) }; let size = 2 * max(0.3, world.follow.seen(f.middle).far) * world.eye.half, p = f.skin(world.eye.at, world.follow.ray(x, y), finger: 11.0 / 852 * size); return (p.at, p.by, p.misses / size) }
    /// A hand is on them, or was just now. Their feet are their own then, and nobody sends them anywhere.
    private var handled: Bool { palm != nil || t - thumb.tappedAt < 2 }
    /// Where of whoever this is about something is in the picture, 0 to 1, if they have that: an ear, a tail.
    public func sees(_ w: Touched) -> (x: Double, y: Double)? { figure?.somewhere(w).map { let p = world.follow.seen($0); return (p.x, p.y) } }
    /// Where in the picture one would take a thing: for a blanket its corner that is lowest in the picture.
    public func sees(_ kind: String) -> (x: Double, y: Double)? {
        func at(_ p: V3) -> (x: Double, y: Double) { let q = world.follow.seen(p); return (q.x, q.y) }
        if let o = things.first(where: { kinds[$0.id] == kind }) { guard let c = o.cloth else { return at(o.at) }; let n = 13, l = c.corners; return [n + 1, 2 * n - 2, n * (n - 2) + 1, n * n - n - 2].map { at(V3(Double(l[$0].x), Double(l[$0].y), Double(l[$0].z))) }.max { $0.y < $1.y } }
        guard kind == "ThingKind_Blanket", blanketHangs, let c = world.cloth else { return nil }; return at(c.points[c.points.count - 3])
    }
    /// Where on them the hand is: below the finger. If a word has laid it there, it is on their neck, and strokes by itself.
    private mutating func feelHand(_ dt: Double) {
        guard touched || thumb.onThem && finger != nil, let f = figure, f.out else { palm = nil; return }; let a = V3(sin(f.heading), 0, cos(f.heading))
        /// A finger that goes on past them takes the hand along, as far as they can come after it.
        func under(_ x: Double, _ y: Double) -> V3 { let p = skin(x, y), d = p.by - p.at, l = length(d), most = 0.4 * f.tall; return p.at + (l > most ? d * (most / l) : d) }
        let p = finger.map { under($0.x, $0.y) } ?? f.skin(f.at + a * (f.front * (0.42 + 0.14 * sin(t * 1.9))) + V3(0, 4, 0), V3(0, -1, 0)).at; palm = palm.map { $0 + (p - $0) * (1 - exp(-10 * dt)) } ?? p
    }
    /// What of it is to be seen now.
    private func shows(_ i: Int, _ b: Being) -> Showing {
        let f = actors[i].figure!, a = b.activity?.action ?? "", me = i == 0 && who != nil
        let w = world.wind.at(f.at.x, f.at.z), j = partner(i, b), awaited = telling.kept.awaited.contains(b.id); var s = Showing(being: b, now: clock); s.since = actors[i].since; s.wind = [w.x, w.z]; s.shut = awaited
        if me { s.touched = touched; s.palm = palm; s.listening = listening; s.breaking = telling.breaking; if s.breaking != nil, let g = beginning.goes { s.water = world.water(g[0], g[1]) } }
        s.cue = cue(b); if s.cue == nil { s.you = world.eye.at; s.stays = me && (isTight || handled || world.beckons || attends) || actors[i].new || j != nil || here.enumerated().contains { $0.offset != i && partner($0.offset, $0.element) == i } }; s.acts = s.cue?.go == nil; s.spot = s.cue?.spot ?? (Self.stirs.contains(a) ? edge.saw : nil); let it = wild(b); let with = j.flatMap { actors[$0].figure?.other }; s.other = s.cue != nil && !s.acts ? nil : with ?? .init(at: actors[i].you, head: world.eye.at, player: true)
        s.see = s.cue.map { s.touched || s.listening ? world.eye.at : $0.see } ?? with?.head ?? (me ? palm : nil) ?? (s.touched || s.listening || awaited || Self.comes.contains(a) || b.activity?.doer == MorrowCore.Seen.caretaker ? world.eye.at : world.sight)
        if s.cue == nil, with == nil, !s.touched, !s.listening, let it { s.see = it.at }
        if me { s.hungry = appetite(b) }; s.wrapped = me && f.wears != nil && inHand(f.wears!) && b.wrapped.isEmpty ? nil : !b.wrapped.isEmpty // laid over them just now: life hasn't said anything of it yet
        // A finger is on the land: eyes, ears and head go there, before life has said anything.
        if me, s.cue == nil, with == nil, !s.touched, let p = world.fingered { s.see = p; s.listening = true }
        if me, t - edge.glad < Self.hops { s.glad = t - edge.glad }
        if me, edge.fell, s.cue == nil, a != Act.feed.rawValue, let p = given?.hand { s.see = p; s.listening = true } // there falls something
        // A frown comes later. Now its eyes are open, and on us.
        if isNew(b) { s.being.signs = []; s.being.states = ["State_Delight": max(0.6, b.states["State_Delight"] ?? 0)]; s.see = world.eye.at }
        // What it is done with: the very thing that life says, or what has just been given, which a hand holds out.
        s.thing = b.activity?.thing.flatMap { id in things.contains { $0.id == id } ? id : nil } ?? (me && given != nil ? Self.gift : nil); s.hand = me ? given?.hand ?? palm : nil; if me, a == Act.feed.rawValue, let h = held, things.contains(where: { $0.id == h.id && $0.kind == .food }) { s.thing = h.id; s.hand = h.at }; s.declined = me && refused != nil && b.activity?.id == refused?.id
        s.blocks = world.place.blocks + actors.enumerated().filter { $0.offset != i && $0.offset != j && (s.cue == nil || beside?.cues[$0.element.id] == nil) }.compactMap { $0.element.figure.map { V3($0.at.x, $0.at.z, $0.room) } } + things.filter { $0.kind == .box && $0.id != s.thing }.map { V3($0.at.x, $0.at.z, $0.size) }
        s.beside = actors.enumerated().filter { $0.offset != i }.flatMap { $0.element.figure?.stands ?? [] }; s.near = actors.enumerated().filter { $0.offset != i }.compactMap(\.element.figure).filter { length($0.at - f.at) < 5 }.flatMap(\.balls); return s
    }
    /// What was given is in a hand, as long as that goes on.
    private mutating func lay() { guard let g = given, let k = things.firstIndex(where: { $0.id == Self.gift }), things[k].cloth == nil else { return }
        if edge.fell { if who?.activity?.action == g.act.rawValue { given!.hand.y = min(g.hand.y, world.place.land.y(g.hand.x, g.hand.z) + things[k].size); things[k].at = given!.hand } else { given!.hand = things[k].at }; return }; given!.hand = moved(g.hand, g.act, t - g.at); things[k].at = given!.hand }
    /// A brush goes from its neck to its rump, again and again, and a dressing to the foot that it holds out. Anything else is held still.
    private func moved(_ h: V3, _ act: Act, _ age: Double) -> V3 {
        guard let f = figure else { return h }; let a = V3(sin(f.heading), 0, cos(f.heading)), x = V3(a.z, 0, -a.x)
        switch act {
        case .brush: let u = age.truncatingRemainder(dividingBy: 1.9) / 1.9, k = smooth(0.05, 0.75, u), up = smooth(0.75, 0.85, u); return f.at + a * mix(f.front * 0.45, f.behind * 0.45, k * (1 - smooth(0.85, 1, u))) + V3(0, f.back.y - f.at.y + 0.06 + 0.16 * up * (1 - smooth(0.92, 1, u)), 0)
        case .dressWounds: return f.at + a * (f.front * 0.55) - x * (f.room * 0.7) + V3(0, 0.22 * f.headHigh, 0)
        default: return h
        }
    }
    /// Where a hand holds something out: before it, under its chin and to one side: so it looks up at us, and one sees its mouth go there.
    private var heldOut: V3 { guard let f = figure else { return at }; let u = us(f.at), far = max(f.front, 0.2) + 0.08 + 0.1 * f.tall; return f.at + V3(sin(u) * far, f.headHigh * 0.45, cos(u) * far) + V3(cos(u), 0, -sin(u)) * (0.36 * f.headHigh) }

    // The camera. How near it is comes from how large whoever is there is now, standing or lying.

    /// How they are to be looked at: how near, from how far above, and where the middle of them is.
    private struct Frame { var far: Double, pitch, rise: Double, middle: V3, tall: Double, span: Double }
    private func framed(from side: Double) -> Frame {
        let e = world.eye, b = who, f = figure, gone = b?.death != nil, egg = f?.out != true, lies = f?.lies != nil || asleep, right = V3(cos(side), 0, -sin(side)), all = actors.compactMap(\.figure).prefix(telling.first == nil ? Self.most : 1).filter { length($0.at - at) < 4 + ($0.front - $0.behind) } // whoever opens an egg looks at that
        let ill = b?.signs.contains { $0 != "WarningSign_Sneezing" } == true, close = touched || (t < near && (f?.speed ?? 0) < 0.3) || ill || handOpen
        // Everybody who is near is in the picture: how wide they are together as we see them, and how tall the tallest.
        var l = 9e9, r = -9e9, top = 0.0
        for g in all { let x = dot(g.middle - at, right), w = g.wide(right); l = min(l, x - w); r = max(r, x + w); top = max(top, g.at.y + g.tall - at.y) }
        if all.isEmpty { l = -0.5; r = 0.5; top = 0.5 }; if let s = f?.litter { l = min(l, -s); r = max(r, s) }
        // While it stands it may turn at any moment, so there is room for that.
        let tall = max(0.15, top), turns = f.map { all.count == 1 && !close && !lies && $0.out ? ($0.front - $0.behind) * 0.9 : 0 } ?? 0, span = max(r - l, turns)
        let (wide, up) = gone ? (0.8, 0.24) : egg ? (0.5, 0.3) : lies ? (0.76, 0.26) : close ? (0.82, 0.28) : (0.82, 0.22); var far = clamp(max(span / (2 * e.half * e.aspect * wide), tall / (2 * e.half * up)) * (handOpen && lies ? 1.25 : 1), 1.5, 30)
        let mid = all.count > 1 ? at + right * ((l + r) / 2) : f?.middle ?? at
        if begins, low == nil { let l = beginning.lens(far: f?.egg?.far ?? 0, open: telling.breaking != nil); return Frame(far: max(l.near, far), pitch: l.pitch, rise: l.rise, middle: at + V3(0, 0.25, 0), tall: tall, span: span) }
        // What of them comes towards the eye is larger in the picture than what stands beside it.
        let toUs = V3(sin(side), 0, cos(side)), near = all.map { dot($0.middle - mid, toUs) + $0.wide(toUs) }.max() ?? 0; far += max(0, near) * 0.6
        // A little below the middle of the picture, and higher as long as a hand is open there.
        return Frame(far: far, pitch: low != nil ? 0.1 : egg || gone ? 0.1 : lies ? 0.15 : close ? 0.08 : 0.07, rise: far * (low.map { 0.06 - $0 * 0.42 } ?? (handOpen ? (lies ? -0.09 : 0.01) : gone ? 0.05 : lies ? 0.1 : 0.135)), middle: V3(mid.x, at.y + tall * 0.5, mid.z), tall: tall, span: span)
    }
    /// A ball that lies before somebody small would be larger than they are. So one looks from farther off as long as it is there.
    private func roomForTheBall(_ f: inout Frame) {
        guard !isTight, low == nil, beside?.hidesBall != true, let b = who, isSmall(b), let k = ball, things[k].finger == nil else { return }; let e = world.eye, d = things[k].at - f.middle, q = dot(d, normalize(V3(e.back.x, 0, e.back.z))), most = min(f.far * 2, Self.least(e) * 1.1 + q)
        if most > f.far, f.far - q > 0.1, abs(dot(d, e.right)) < (most - q) * e.half * e.aspect * 1.15 { f.rise *= most / f.far; f.far = most }
    }
    private mutating func look(_ c: inout Cast, _ dt: Double) {
        let b = who, first = begins && low == nil, egg = first || figure?.out != true, side = first ? beginning.side : egg ? world.place.side : world.spot(b?.place ?? "")?.side ?? world.place.side
        looked -= dt
        if looked < 0, low == nil, away.stand == nil { // outside of the game there are no words in the sky
            // Somebody who walks past a tree is hidden for a moment, and nobody goes round them for that: only what has been better for a while counts.
            looked = 0.4; let now = world.side(side + round) - side; if world.mayTurn { let a = clear(side, now); better = abs(a - now) < 0.01 ? 0 : better + 1; if better > 4 || figure == nil || world.isNew { round = a; better = 0 } } else { better = 0 }
        }
        var f = framed(from: world.side(side + round)); if b?.hatched != nil { roomForTheBall(&f) }; let lies = figure.map { $0.out && $0.lies != nil } ?? false; c.focus = f.middle; c.wide = clamp(f.span * 0.3, 0.2, 0.7); c.reach = max(1.2, f.span * 0.8 + 0.3, f.tall * 0.8 + 0.3)
        if let s = away.stand { c.gaze = s.at; c.lens = .init(near: away.back, pitch: 0.07, slack: 0.3, lead: 0, rise: 0.9, side: s.yaw, still: true); aside = 0; edge.sunk = 0; return }
        c.lens = .init(near: f.far, pitch: f.pitch, slack: egg ? 0.3 : 0.07 * f.far, lead: egg ? 0 : 0.38, rise: f.rise, side: side + round, sky: handOpen || low != nil ? 0 : lies ? 0.1 : 0.23, still: touched || handOpen || given != nil || b?.activity?.doer == MorrowCore.Seen.caretaker); if world.walks { aside = 0 } else { aside(dt); sink(dt) }; c.lens.aside = aside; c.lens.rise -= edge.sunk * 2 * f.far * world.eye.half
    }
    /// Nobody is cut off at the edge of the picture, also not while they turn: the eye moves to the side until both ends are in it.
    private mutating func aside(_ dt: Double) {
        guard let f = figure else { return }
        let r = world.eye.right, w = f.wide(r), p = [f.middle + r * w, f.middle - r * w, f.head].map { world.follow.seen($0) }.filter { $0.far > 0.5 }
        guard let lo = p.map(\.x).min(), let hi = p.map(\.x).max(), let far = p.map(\.far).max() else { return }
        let off = hi - lo > 0.84 ? (hi + lo) / 2 - 0.5 : hi > 0.92 ? hi - 0.92 : lo < 0.08 ? lo - 0.08 : 0, e = world.eye, most = far * e.half * e.aspect
        aside = clamp(aside + clamp(off * 2 * most * 4, -1.2, 1.2) * dt - (off == 0 ? aside * min(1, dt * 0.25) : 0), -most, most)
    }
    /// What of them is lowest in the picture: the ground at their feet, as far as they come towards us, and below their head, where ears and horns hang down.
    private func lowest(_ f: Figure) -> [V3] { let u = us(f.at), toUs = V3(sin(u), 0, cos(u)), l = world.place.land; return [f.at, f.at + toUs * (f.wide(toUs) * 0.7), V3(f.head.x, f.at.y, f.head.z) + toUs * (f.headSize * 0.8)].map { V3($0.x, l.y($0.x, $0.z), $0.z) } }
    /// Its feet, and whatever lies there that one can take, are above the buttons: the view sinks until they are. What is far off may go out of the picture.
    private mutating func sink(_ dt: Double) {
        guard buttonsFrom < 1, low == nil, let f = figure, f.out else { edge.sunk = toward(edge.sunk, 0, 1, dt); return }
        let near = isTight ? [] : things.filter { [.ball, .food].contains($0.kind) && !$0.held && $0.shown > 0 && hypot($0.at.x - f.at.x, $0.at.z - f.at.z) < 3.2 }.map { world.follow.seen($0.at - V3(0, $0.size, 0)) }.filter { $0.far > 0 && $0.x > -0.1 && $0.x < 1.1 }
        let off = (near.map(\.y) + lowest(f).map { world.follow.seen($0).y }).max()! - buttonsFrom + 0.02; edge.sunk = clamp(edge.sunk + clamp(off * (off > 0 ? 2.5 : 0.5), -0.05, 0.3) * dt, 0, 0.24)
    }
    /// How far to go round whom we look at: as little as possible and not to and fro, but no dark leaves are to hang behind the words or before whoever is
    /// there. And whoever lies there is seen from before and at a slant. From the side they would be long and low, and far off so that all of them is there.
    /// now: from where it is seen. Going round has to be worth it.
    private func clear(_ side: Double, _ now: Double) -> Double {
        guard let f = figure else { return 0 }
        let lies = f.out && f.lies != nil, e = world.eye
        /// How much of them rock or snow would hide from there.
        func hidden(_ q: Frame, _ y: Double) -> Double {             let m = q.middle, e = m + V3(0, q.rise, 0) + V3(sin(y) * cos(q.pitch), sin(q.pitch), cos(y) * cos(q.pitch)) * q.far, d = m - e, l = d.x * d.x + d.z * d.z
            // A box does so as well, but not to whoever is in it.
            let boxed = things.contains { o in guard o.kind == .box, hypot(o.at.x - m.x, o.at.z - m.z) > o.size else { return false }; let k = ((o.at.x - e.x) * d.x + (o.at.z - e.z) * d.z) / max(l, 1e-6); return k > 0 && k < 1 && hypot(e.x + d.x * k - o.at.x, e.z + d.z * k - o.at.z) < o.size * 1.15 && e.y + d.y * k < o.at.y + o.high * 1.3 }
            return max(boxed ? 0.6 : 0, world.place.hides(e, [m, m + V3(0, q.tall * 0.35, 0), m - V3(0, q.tall * 0.3, 0)]))
        }
        if !lies, world.place.crown.isEmpty, hidden(framed(from: side), side) == 0 { return 0 }
        func cost(_ a: Double) -> Double {
            let y = side + a, q = framed(from: y); var c = abs(atan2(sin(a), cos(a))) * (lies ? 0.1 : 0.35) + abs(atan2(sin(a - now), cos(a - now))) * 0.12
            if lies { c += q.far * 0.2 + max(0, 0.3 - cos(f.heading - y)) * 4 }; c += hidden(q, y) * 8; if world.place.crown.isEmpty { return c }
            let to = q.middle + V3(0, q.rise, 0); var e = e; e.look(from: to + V3(sin(y) * cos(q.pitch), sin(q.pitch), cos(y) * cos(q.pitch)) * q.far, to: to); let d = covered(e, q.far); return c + (d.words + d.them) * 14
        }
        var best = (now, cost(now) - 0.35); for k in 0...30 { for s in [1.0, -1] { let a = Double(k) * 0.1 * s, c = cost(a); if c < best.1 { best = (a, c) } } }; return best.0
    }
    /// How much of the words has something dark behind it, and how much of whoever is there is hidden by it: 0 to 1 each.
    private func covered(_ e: Eye, _ far: Double) -> (words: Double, them: Double) {
        var words = 0.0, them = 0.0; func over(_ a: Double, _ b: Double, _ lo: Double, _ hi: Double) -> Double { max(0, min(b, hi) - max(a, lo)) / (hi - lo) }
        for c in world.place.crown {
            let v = c.at - e.at, d = -dot(v, e.back); guard d > 0.2 else { continue }
            let x = dot(v, e.right) / (d * e.half * e.aspect) / 2 + 0.5, y = 0.5 - dot(v, e.up) / (d * e.half) / 2, w = c.wide / (d * e.half * e.aspect) / 2, h = c.high / (d * e.half) / 2
            words += over(x - w, x + w, 0.03, 0.85) * over(y - h, y + h, 0.05, max(0.12, wordsReach)); if d < far * 1.1 { them += over(x - w, x + w, 0.2, 0.8) * over(y - h, y + h, 0.4, 0.75) }
        }
        return (min(1, words), min(1, them))
    }
    /// How much of what is written in the sky has dark leaves behind it now, 0 to 1: then it needs more light round it.
    public var behindWords: Double { min(1, covered(world.eye, 0).words * 4) }

    /// As long as the ball moves, stones are in its way, and it never goes far from its place or from whoever is there. Where it lies nobody moves it.
    private mutating func rolls(from was: V3?) {
        // It doesn't roll past the place to which it was asked, and not down the slope behind that.
        if let g = thumb.goes, let k = ball { let b = things[k].at, d = V3(g.to.x - b.x, 0, g.to.z - b.z), l = length(d), v = V3(things[k].speed.x, 0, things[k].speed.z)
            if things[k].held || things[k].finger != nil || t - g.at > 5 { thumb.goes = nil } else if l < 0.12 || t - g.at > 0.3 && dot(v, d) <= 0 { thumb.goes = nil; things[k].speed.x = 0; things[k].speed.z = 0 } else { let w = d / l * max(0.45, min(length(v), 1.6 * l)); things[k].speed.x = w.x; things[k].speed.z = w.z }
        }
        guard let k = ball, !things[k].held, things[k].finger == nil, things[k].speed != .zero else { return }; var b = things[k].at, v = things[k].speed
        let q = world.free(b.x, b.z, Self.ballSize), o = V3(q.x - b.x, 0, q.z - b.z), l = length(o); b.x = q.x; b.z = q.z
        if l > 1e-7 { // A stone takes away what goes into it, and where it is wedged in before one, or between two, it lies still.
            let into = dot(v, o / l); if into < 0 { v -= o / l * (1.3 * into) }; let again = world.free(b.x, b.z, Self.ballSize); if let w = was, hypot(again.x - b.x, again.z - b.z) > 1e-4 || hypot(b.x - w.x, b.z - w.z) < 0.004 { let f = world.free(w.x, w.z, Self.ballSize); if hypot(f.x - w.x, f.z - w.z) < 1e-4 { b.x = w.x; b.z = w.z }; v.x = 0; v.z = 0 }
        }
        let all = [world.spot("PlaceKind_Clearing")!, who.flatMap { world.spot($0.place) }].compactMap { $0 }.map { V3($0.x, 0, $0.z) } + [V3(at.x, 0, at.z)], home = all.min { hypot(b.x - $0.x, b.z - $0.z) < hypot(b.x - $1.x, b.z - $1.z) }!, dx = b.x - home.x, dz = b.z - home.z, d = (dx * dx + dz * dz).squareRoot(); if d > 9, dx * v.x + dz * v.z > 0 { v.x = 0; v.z = 0 }
        things[k].at = b; things[k].speed = v
    }
    public mutating func picture(_ aspect: Double) -> Picture { world.picture(aspect) }
    /// How far down in the picture its feet are, 0..1 from the top.
    public var feet: Double { let q = world.follow.seen(standing); return q.far > 0 ? clamp(q.y) : 0.7 }
    /// Something on a visit is heard, and felt if a finger has to do with it: straw, and an egg that is laid.
    public mutating func hear(_ n: EggNote) {
        if n.felt { feelings.append(.egg(n)) }; let s = level(of: at)
        switch n.kind {
        case .tap: ears.play(.egg, take: min(max(n.n, 1), LiveEgg.taps) - 1, side: s)
        case .flake: ears.play(.flake, side: s)
        case .eye: ears.play(.eye, side: s)
        case .knock: ears.play(.knock, n.loud.squareRoot(), fast: clamp(n.high, 0.94, 1.06), side: s)
        case .breaks: ears.play(.burst)
        case .straw: ears.play(.nestStraw, clamp(0.5 + n.loud), side: s)
        case .thud: ears.play(.nestClose, side: s) // an egg that is laid
        case .crack, .stir: break // the crack is in the tap; and who turns over in there is only felt
        }
    }
    /// Where in the picture that is, for the ears: from the left to the right, but never quite at a side.
    private func level(of p: V3, _ much: Double = 0.7) -> Double { let q = world.follow.seen(p); return q.far > 0 ? clamp((q.x - 0.5) * much, -0.35, 0.35) : 0 }
    /// Whoever lives here says something, in their own voice. over: also if it is just saying something else.
    private mutating func speak(_ s: Tone, _ i: Int = 0, loud: Double = 1, gap: Double = 2, after: Double = 0, over: Bool = false) {
        guard actors.indices.contains(i), let f = actors[i].figure, f.out, let o = f.throat else { return }; ears.hold(.boulder); ears.say(s, Throats(o), loud: loud, side: level(of: f.head, 0.4), gap: gap, after: after, over: over)
    }
    /// How high somebody is in the picture, as a share of it. 0: one doesn't see them.
    private func large(_ f: Figure) -> Double { let q = world.follow.seen(f.at + V3(0, f.tall * 0.5, 0)); return q.far > 0 && q.x > -0.15 && q.x < 1.15 ? f.tall / (q.far * world.eye.half * 2) : 0 }
    /// The hand that shows what one can do with an egg, or a nest, and where in the picture that is.
    public var shown: Shown? { guard edge.hint.age != nil else { return nil }; let q = world.follow.seen(unborn ? at + V3(0, 0.5 * (figure?.tall ?? 0.6), 0) : beside?.shows ?? at); return Shown(x: q.x, y: q.y, come: edge.hint.come, knock: edge.hint.knock) }
    /// What there is to hear here now.
    public var hears: Hearing { ears.cued }
    /// This is another country than the one that was heard until now.
    public mutating func goesOn(after h: Hearing) { ears.goesOn(after: h, in: world.place.country.id) }
    /// What has happened since the last picture and is to be heard, beside what is said at its own place. In parts, as `step` is.
    private mutating func sounds(_ dt: Double) {
        for i in ears.step(dt) { feelings.append(.met(i)) }; let own = world.sounds, id = world.place.country.id; if own.taps < ears.taps { ears.taps = own.taps }; if own.count < ears.said || ears.said < 0 { ears.said = own.count } // another country
        if own.taps != ears.taps { ears.taps = own.taps; if ears.hushed { ears.hushed = false } else { struck(own, id) } }
        if own.count != ears.said { ears.said = own.count; answers(own.who) }
        if let p = ears.print { if let s = world.theScenery as? Tide, s.lapped(p.at.x, p.at.z, world.place.land) { ears.print = nil; ears.play(.splash, 0.45, side: level(of: p.at)) } else if ears.now - p.t > 4 { ears.print = nil } }
        if let k = ball { let o = things[k], p = o.at, free = o.finger == nil && !o.held && beside?.hidesBall != true && p.y - world.place.land.y(p.x, p.z) < Self.ballSize + 0.03 && world.water(p.x, p.z).map { world.place.land.y(p.x, p.z) < $0 - 0.05 } != true; ears.rolls(free ? hypot(o.speed.x, o.speed.z) : nil, side: level(of: p)) } else { ears.rolls(nil, side: 0) }
        for i in actors.indices { mouth(i); foot(i) }; stuffs(); alone(own, id)
    }
    /// A finger has come down, or the country has done by itself what it does under one. What stands there sounds, and not the ground below it.
    private mutating func struck(_ own: Own, _ id: String) {
        let hand = own.force >= 0.5, made = own.matter.map { Tone(matter: $0, name: own.name, size: own.size, night: own.night) }; if let made, made == nil { return } // a hill, far off: one sees that, and hears nothing
        let s = (made ?? nil) ?? Tone(Turf.Kind(rawValue: own.struck) ?? .grass, in: id, upright: own.upright), side = hand ? clamp(((finger?.x ?? 0.5) - 0.5) * 0.7, -0.35, 0.35) : 0, loud = hand ? 1 : clamp(own.force); if !hand { ears.signed(by: true); if ears.now < ears.talks + 0.3 { return } }
        func sheds(_ much: Double, _ after: Double) { var p = Ping(take: Tone.detail.first + Detail.index("snow-fir-shed"), loud: Float(much), fast: 1, dull: 5, side: Float(side)); p.seat = .country; ears.later(.detail, p, after) }; if !hand, s == .trunk { sheds(0.35, 0.3); return } // nobody has knocked at it
        guard ears.play(s, loud, rib: s == .rib ? Tone.rib(own.note) : nil, side: side, gap: s == .rib ? 0 : 0.065, seat: hand ? nil : .country) else { return }; if hand, let i = s.way.feel { feelings.append(.met(i)) }
        // And what comes of it, if one sees that.
        switch (id, own.upright) {
        case ("snow", true) where s == .trunk: sheds(1, 0.55)
        case ("rain", true) where hand: ears.play(.splash, 0.4, side: side, after: 0.45)
        case ("canyon", true) where hand: ears.knocked = ears.now
        case ("tide", false) where hand && s == .sand: ears.print = world.fingered.map { ($0, ears.now) }
        default: break
        }
    }
    /// A canyon says something: what was knocked comes back from the other side and from farther off; what was called comes back in the same voice; and now and then there is a third one.
    private mutating func answers(_ who: Int) {
        if ears.now - ears.knocked < 6 { if who == 1 { ears.play(.boulder, 0.38, side: 0.3, dull: 2.8...2.8, gap: 0.4) } else if who == 2, ears.play(.boulder, 0.19, side: -0.3, dull: 1.8...1.8, gap: 0.4) { ears.knocked = -9 }; return }
        if who == 1 { speak(.far, loud: 0.7, gap: 1.2) } else if who == 2, ears.now > ears.talks { ears.heard(Detail.index("canyon-red-reply"), at: -0.4); ears.signed() }
    }
    /// What comes out of somebody's mouth: teeth only if there is something to eat, and of all it says what was recorded.
    private mutating func mouth(_ i: Int) {
        guard let f = actors[i].figure, !f.said.isEmpty, here.indices.contains(i) else { return }; let b = here[i], a = b.activity?.action ?? "", eats = ["Action_Feed", "Action_Eat"].contains(a), food = things.first { $0.kind == .food && $0.much > 0.01 }, side = level(of: f.head, 0.4)
        func box() -> Bool { b.activity?.thing.flatMap { id in things.first { $0.id == id } }?.kind == .box }
        for h in f.said { switch h {
        case .bite: if eats, let food { ears.play(kinds[food.id] == "ThingKind_Cheese" ? .cheese : .bite, side: side, gap: 0.3) }
        case .chew: if eats { ears.play(.chew, side: side, gap: 0.44) }
        case .swallow: if a == Act.spoonFeed.rawValue { ears.play(.broth, side: side, gap: 0.65) }
        case .bound: ears.play(.bandage, side: side)
        case .splash: ears.play(.splash, clamp(0.5 + f.tall * 0.5), side: side, gap: 0.2)
        case .scrape: if a == "Action_BuildNest" { ears.play(.nestStraw, side: side, gap: 0.8) }
        case .thump: if box() { ears.play(.box, side: side, gap: 0.3) } else { tread(f, f.at, strong: 1) }
        case .inhales: if i == 0 { breathes(f) }
        case .call, .says(.call): speak(large(f) > 0.13 ? .hello : .far, i, gap: 1.2)
        case .says(.greet): speak(.hello, i)
        case .says(.ask), .says(.chirp): if b.states["State_Hunger"] ?? 0 > 0.6 { speak(.hungry, i, gap: 20) }
        case .says(.laugh): speak(.joy, i, gap: 9)
        case .says(.purr): speak(.pet, i, gap: 1.3)
        case .says(.grumble), .says(.growl), .says(.yuck), .snap, .says(.snap): speak(.no, i)
        case .says(.whimper): if b.signs.contains("WarningSign_Cowering") { speak(.afraid, i, gap: 12, over: true) } else { speak(.hurt, i, gap: 8, over: true) }
        default: break
        } }
    }
    /// Asleep, and near: now and then one hears it breathe in. Never again and again.
    private mutating func breathes(_ f: Figure) { guard let s = ears.slept, ears.now - s > 8, ears.now > ears.breathes, ears.now > ears.talks + 1.5, ears.now - ears.busy > 3, large(f) > 0.3, chance.next() < 0.25 else { return }; ears.breathes = ears.now + 12; ears.play(.breath, side: level(of: f.head, 0.4)) }
    /// A foot comes down. Who is heavy is lower and louder; and of whom one hardly sees one doesn't hear the feet.
    private mutating func foot(_ i: Int) { guard let f = actors[i].figure, f.out, let p = f.steps.first else { return }; tread(f, p, strong: clamp(0.4 + 0.35 * f.speed, 0.35, 1)) }
    private mutating func tread(_ f: Figure, _ p: V3, strong: Double) {
        guard large(f) > 0.1 else { return }; let w = clamp(log2(max(0.01, pow((f.throat?.size ?? 0.3) / 0.3, 3))) / 4, -1, 1), m = 4.4 - 1.3 * w; ears.treads(world.sole(p), pow(10, 3 * w / 20) * strong, fast: pow(2, -0.23 * w), side: level(of: p), dull: clamp(m - 0.4, 2.6, 6.2)...clamp(m + 0.4, 2.6, 6.2))
    }
    /// Cloth, a nest, a box, a brush: what has changed with them.
    private mutating func stuffs() {
        let w = figure?.wears; if w != ears.wears { if ears.known != nil { if w == nil { ears.play(.blanketShake, side: level(of: at)) } else if held == nil { ears.play(.blanketLay, side: level(of: at), gap: 1) } }; ears.wears = w }
        let boxes = Set(things.filter { $0.kind == .box }.map(\.id)); if let k = ears.known, t > 3, !boxes.isSubset(of: k) { ears.play(.box, side: level(of: at), after: 0.35) }; ears.known = boxes
        let n = things.filter { $0.kind == .nest }.map(\.much).max() ?? 0; if n >= 0.98, ears.nest < 0.98, ears.nest > 0.3 { ears.play(.nestClose, side: level(of: at)) }; ears.nest = n
        if let h = held, things.first(where: { $0.id == h.id })?.cloth != nil, !ears.drawn, h.age > 0.25, length(h.at - h.from) > 0.3 { ears.drawn = true; ears.play(.blanketDraw, side: level(of: h.at)) }
        if let g = given, g.act == .brush, who?.activity?.action == g.act.rawValue { let k = Int((t - g.at) / 1.9); if k != ears.strokes { ears.strokes = k; ears.play(.brush, side: level(of: at)) } }
    }
    /// What goes over them sounds as they are: fur, feathers, plates or skin.
    private func feels(_ s: Touched?) -> Tone { if s == .hard { return .strokePlate }; switch figure?.outer.grown?.hide { case .feathers: return .strokeFeather; case .plates: return .strokePlate; case .skin: return .strokeSkin; default: return .strokeFur } }
    /// A hand goes over them: heard once each time it sets out, and again when it turns round, but not while it rests.
    private mutating func strokes(_ far: Double) {
        guard let p = finger, let f = figure, f.out else { return }; var s = ears.stroke; let d = SIMD2((p.x - s.at.x) * world.eye.aspect, p.y - s.at.y), l = (d.x * d.x + d.y * d.y).squareRoot(); s.at = p
        if l > 1e-4 { let w = d / l; if w.x * s.way.x + w.y * s.way.y < -0.2, ears.now - s.since > 0.35 { s.far = 0; s.heard = false }; s.way += (w - s.way) * 0.5 }
        s.far += far; let q = world.follow.seen(f.at), wide = (f.front - f.behind) / max(0.1, q.far * world.eye.half * 2) * 852
        if !s.heard, s.far > 0.04 * wide { s.heard = true; s.since = ears.now; let o = feels(place(p.x, p.y)); if ears.play(o, side: level(of: f.at), gap: 0.3), let i = o.way.feel { feelings.append(.met(i)) } }; ears.stroke = s
    }
    /// Nobody does anything: now and then the country says something, one thing, if that is there. Never while somebody is asleep close by, afraid, coming out or dying.
    private mutating func alone(_ own: Own, _ id: String) {
        if (world.theScenery as? Rain)?.raining ?? (own.rain > 0.05) || id == "bones" && own.much > 0.1 { ears.wet = ears.now }; if id == "heath", own.much > 0.3 { ears.hot = ears.now }
        let sleeps = asleep || who?.activity?.action == "Action_Nap"; if sleeps, ears.slept == nil { ears.slept = ears.now } else if !sleeps, ears.slept != nil { ears.slept = nil; ears.leave(.country) }
        guard let i = ears.turn(id, night: world.hour > 0.5) else { return }; switch chapter { case .hatching, .gone, .evening: return; default: break }
        if sleeps, let f = figure, large(f) > 0.5 || length(world.eye.at - at) < 3 { return }; if who?.signs.contains("WarningSign_Cowering") == true { return }
        let d = world.has(Detail.all[i], wet: ears.now - ears.wet, hot: ears.now - ears.hot); if d.there { ears.heard(i, at: d.at.map { level(of: $0, 1.3) }) }
    }

    /// A picture beside the life that goes on: how it looked then, doing that, from nearer. body: the one it had then. Without an action, the place alone.
    /// After it has been drawn, the world has to be told `shadeIsGone`. signs: what is wrong with it. low: for a picture outside of the game, as an egg or as
    /// flowers too if that is what there is, and with so much of its lower edge covered, 0 to 1.
    public func portrait(_ action: String?, place: String, hour: Double, aspect: Double, body: Outer? = nil, alone: Bool = false, signs: [String] = [], low: Double? = nil) -> (Picture, [Figure.Part]) {
        guard var b = who ?? (alone ? Being(id: 0, name: nil, stage: "", hatched: 0, place: place) : nil) else { return (Picture(), []) } // a place can be drawn where nobody is
        var s = self; s.beside = nil; s.away = Away(); s.world.plain(); s.world.at(hour); s.world.fit(aspect); s.touched = false; s.said = nil; s.given = nil; s.held = nil; s.thumb.loose = nil; s.finger = nil; s.near = -1; s.aside = 0; s.round = 0; s.wordsReach = 0; s.buttonsFrom = 1; s.edge.sunk = 0; s.handOpen = false; s.actors = []; s.echoes = []; s.world.nearer(alone ? 0.9 : low == nil ? 0.72 : signs.isEmpty && action == nil && b.death == nil ? 0.8 : 1)
        b.place = place; b.activity = action.map { MorrowCore.Activity(id: abs($0.hashed), action: $0, doer: b.id, began: seen.now, ends: seen.now + 99) }; b.signs = signs; if low == nil { b.death = nil; b.hatched = b.hatched ?? 0 }; s.low = low; s.telling = Telling(low == nil ? Kept() : telling.kept); s.chance = Chance(UInt32((action ?? place).hashed))
        let p = s.world.spot(place) ?? s.world.spot("PlaceKind_Clearing")!
        if alone { // what there is to be seen of it: the blanket on its bough, the water and not its bank, and else the place itself
            s.stood = Spot(p.x, p.z); if place == "PlaceKind_Den", s.blanketHangs, let l = s.world.place.line { s.stood = Spot((l.0.x + l.1.x) / 2 + 0.2, l.0.z + 0.9) } else if s.world.place.water != nil, let f = p.face { s.stood = Spot(p.x + sin(f) * 2.6, p.z + cos(f) * 2.6) }
            s.seen.beings = []; s.guests = []; s.gather()
        } else {
            s.things.removeAll { $0.id == Self.gift }; s.stood = Spot(0, 0); s.seen.beings = [b]; s.guests = []; s.gather(); if let o = body ?? figure?.outer { s.grown(o, for: b.id) }; s.begin(0); s.inTheMiddle()
        }
        s.world.again(); for _ in 0..<75 { if !s.actors.isEmpty { s.actors[0].still = 0 }; s.step(1 / 30) }
        var q = s.world.picture(aspect); q.tracks = nil; q.shade = true; return (q, s.parts)
    }

    /// For a portrait: it is where it was going, and in the middle of what it does.
    private mutating func inTheMiddle() {
        edge.glad = -99; edge.stirred = -99
        let g = actors[0].goal; actors[0].goal = nil; actors[0].since = 12
        let q = g.map { ($0.x, $0.z, $0.face ?? 0.9) } ?? (at.x, at.z, world.place.side + 0.45); actors[0].figure?.put(q.0, q.1, heading: q.2)
    }

    // Hands.

    /// A finger on an egg: that answers at once, as it comes down, and not when it is lifted. False: there is no egg below it. What life hears of that is in `asks`.
    @discardableResult public mutating func egg(_ f: OnEgg) -> Bool {
        ears.isBusy()
        /// On the plane through the middle of the egg that faces us.
        func there(_ x: Double, _ y: Double) -> V3 { let e = world.eye, d = world.follow.ray(x, y), m = at + V3(0, 0.5 * (figure?.tall ?? 0.6), 0); return e.at + d * (dot(m - e.at, e.back) / min(-0.01, dot(d, e.back))) }
        switch f {
        case .down(let x, let y): guard case .egg(let id) = under(x, y, finger: 26.0 / 852) else { return false }; if actors.first?.id != id { telling.first = id; touched = false; near = 0; echoes = []; gather(); _ = telling.chapter(who) }; tap(there(x, y))
        case .moved(let x, let y): guard actors.first?.figure?.holdsEgg == true else { return false }; let p = there(x, y); actors[0].figure!.onEgg { $0.rocked(to: p) }
        case .up: guard actors.first?.figure?.holdsEgg == true else { return false }; actors[0].figure!.onEgg { $0.letGo() }
        }
        listen(); return true
    }
    /// A tap: one more crack, and the last one opens it. That is so here and now; life is told, and says who comes out.
    private mutating func tap(_ p: V3?) {
        guard let b = who, actors.first?.figure?.holdsEgg == true, telling.breaking == nil, [.egg, .shut].contains(stage(b)) else { return }; remember(0, b); let e = world.eye.at; var s = SIMD2<Double>.zero
        actors[0].figure!.onEgg { s = $0.tapped(from: p, eye: e) }; telling.kept.cracks[b.id, default: []] += [s.x, s.y]; edge.tapped = t; if telling.cracks(b) >= LiveEgg.taps { telling.breaking = 0 }
    }
    /// An egg has the cracks that it had when one last looked. Those of which only life knows are where somebody would have tapped it.
    private mutating func remember(_ i: Int, _ b: Being) {
        guard actors[i].figure?.holdsEgg == true else { return }; let n = telling.cracks(b), e = V3(at.x + sin(world.side(beginning.side)) * 3, at.y + 1, at.z + cos(world.side(beginning.side)) * 3); var l = telling.kept.cracks[b.id] ?? []
        if l.count / 2 < n { actors[i].figure!.onEgg { q in while l.count / 2 < n { let s = q.somewhere(l.count / 2, e); l += [s.x, s.y] } }; telling.kept.cracks[b.id] = l }
        if i == 0, l.count / 2 >= LiveEgg.taps, telling.breaking == nil { telling.breaking = 0; edge.tapped = t } // the app was closed just then: it opens now
        if actors[i].figure!.egg!.cracks.count != l.count / 2 { let all = stride(from: 0, to: l.count - 1, by: 2).map { SIMD2(l[$0], l[$0 + 1]) }; actors[i].figure!.onEgg { $0.have(all) } }
    }
    /// It shakes in one's hand, too, quicker and quicker, until it opens.
    private mutating func breaks(_ dt: Double) {
        guard let s = telling.breaking, s < Chapter.falls else { edge.ticks = 0; return }; let n = Int((t - edge.tapped) * 11); if n > edge.ticks { edge.ticks = n; feelings.append(.egg(EggNote(kind: .crack, loud: 0.35 + 0.6 * s / Chapter.falls, high: 1.1 - 0.4 * s / Chapter.falls, felt: true))) }
    }
    /// What life hasn't heard of yet: all of it at the last tap, which mustn't wait for anything, and else as soon as nobody has tapped for a moment. A wish takes it a second, and
    /// of two in the same one it does only the last, so there is one for a second at most. However quickly somebody taps none of it is lost, also not if the app was closed in between: what life still doesn't know after a while is said again.
    private mutating func taps(_ now: Second) -> [Request] {
        guard let b = who, b.hatched == nil, b.death == nil, stage(b) == .egg else { edge.asked = nil; return [] }; let told = Telling.told(b), all = min(LiveEgg.taps, (telling.kept.cracks[b.id]?.count ?? 0) / 2)
        if let a = edge.asked, a.of != b.id || told < a.taps && t - a.at > 5 { edge.asked = nil }; let known = max(told, edge.asked?.taps ?? 0), at = max(now, (edge.asked?.second ?? now - 1) + 1); guard all > known, at <= now + 1, all == LiveEgg.taps || t - edge.tapped > 0.8 else { return [] }
        edge.asked = (all, b.id, at, t); return [.act(.tapEgg, other: b.id, howWell: Double(all - known) / Double(LiveEgg.taps), at: at, spot: Spot(self.at.x, self.at.z))]
    }
    /// It has had its last tap, and only life can say who comes out: it is to be asked at once, and again.
    public var waits: Bool { telling.breaking != nil && who?.hatched == nil }
    /// What there is to be heard of the egg, and to be felt.
    private mutating func listen() {
        guard actors.first?.figure?.holdsEgg == true else { return }; var l: [EggNote] = []; actors[0].figure!.onEgg { l = $0.take() }; for n in l { hear(n) }
    }
    /// Where a finger is now, 0 to 1 from the left and the top of the picture, or nil if none is down. What it does there, `act` says.
    public mutating func point(_ x: Double, _ y: Double) { if finger == nil { thumb.onThem = held == nil && under(x, y, finger: 26.0 / 852) == .somebody }; finger = [x, y]; ears.isBusy() }
    public mutating func pointsNowhere() { finger = nil; thumb.onThem = false }
    /// Where what was given is, for tests.
    var apple: V3? { things.first { $0.id == Self.gift }?.at }

    /// What lies there in the picture, 0..1 from its left and its top. finger: how large a fingertip is, as a share of the picture's height.
    public func under(_ x: Double, _ y: Double, finger: Double = 0.026) -> Under {
        let f = world.follow, a = world.eye.aspect, g = figure, me = f.seen(g?.middle ?? at), large = g.map { max(0.25, ($0.front - $0.behind) * 0.36, $0.tall * 0.55) } ?? 0.5
        func hits(_ p: (x: Double, y: Double, far: Double), _ size: Double) -> Bool { let r = max(finger, size / (p.far * world.eye.half * 2)), dx = (x - p.x) * a, dy = y - p.y; return p.far > 0 && dx * dx + dy * dy < r * r }
        // What is small goes first, and what lies over them before them.
        for o in things.filter({ [.ball, .food].contains($0.kind) && $0.shown > 0 && !($0.kind == .ball && beside?.hidesBall == true) && !($0.id == Self.gift && given != nil && !edge.fell) }).sorted(by: { $0.size < $1.size }) { let p = f.seen(o.at); if hits(p, o.size * 1.3), o.held || p.far < me.far || !hits(me, large * 0.5) { return .thing(o.id) } }
        // An egg, whosever it is.
        for a in actors { if let g = a.figure, g.holdsEgg { let p = f.seen(g.middle); if hits(p, max(0.25, g.tall * 0.55)), !(hits(me, large * 0.5) && me.far < p.far - 0.3 && figure?.holdsEgg != true) { return .egg(a.id) } } }
        if let id = cloth(x, y)?.id { return .thing(id) }
        if who != nil, who?.death == nil, g?.holdsEgg != true, hits(me, large) || g?.out == true && skin(x, y).beside < finger * 0.5 { return .somebody } // also the tip of an ear, far from its middle
        if let id = cloth(x, y, finger)?.id { return .thing(id) } // beside it, as near as a finger is broad
        let on = world.place.land.hit(world.eye.at, f.ray(x, y), far: 40).map { Spot($0.x, $0.z) }
        if let n = world.own({ let p = f.seen($0), dx = (x - p.x) * a, dy = y - p.y; return p.far > 0 ? (dx * dx + dy * dy).squareRoot() / finger * 26 : .infinity }, on, ray: f.ray(x, y)) { return .own(n) }
        return on.map { .ground($0) } ?? .sky
    }

    /// The blanket under a finger, wherever it is: on the ground, on somebody, on its bough. And where the finger meets it.
    private func cloth(_ x: Double, _ y: Double, _ finger: Double = 0) -> (id: EntityID, at: V3)? {
        func near(_ p: [V3]) -> V3? { let f = world.follow, a = world.eye.aspect; func off(_ p: V3) -> Double { let q = f.seen(p); return q.far > 0 ? hypot((q.x - x) * a, q.y - y) : 9 }; return finger > 0 ? p.min { off($0) < off($1) }.flatMap { off($0) < finger ? $0 : nil } : nil }
        let e = world.eye.at, ray = world.follow.ray(x, y); guard beside == nil, !left else { return nil }
        if let c = things.first(where: { $0.cloth != nil }) { return c.hit(from: e, along: ray).map { (c.id, e + ray * $0) } ?? near(c.cloth!.points).map { (c.id, $0) } }; guard blanketHangs, let b = thing("Blanket") else { return nil }; return world.cloth?.hit(e, ray).map { (b.id, e + ray * $0) } ?? near(world.cloth?.points ?? []).map { (b.id, $0) }
    }
    /// Does what of a deed is ours to do, and says what to ask of life. Time and place go along.
    public mutating func act(_ d: Deed, now: Second) -> [Request] {
        ears.isBusy(); let me = who?.id, here = Spot(at.x, at.z), chapter = chapter
        func ask(_ a: Act, thing: String? = nil, at s: Spot? = nil) -> [Request] { [.act(a, other: me, thing: thing, at: now, spot: s ?? here)] }
        switch d {
        case .look(let dx, let dy): world.drag(dx, dy); if away.stand != nil { away.turned = true }; return []
        case .nearer(let k): world.nearer(k); return []
        case .goTo(let p): return goes(to: p, now: now)
        case .part:
            guard let me, who?.death != nil else { return [] }; telling.kept.parted.append(me); gather(); touched = false; near = 0; echoes = []; for i in actors.indices { begin(i) }
            return seen.beings.contains { $0.death == nil } ? [] : [.finds(at: now)] // whoever has nobody any more finds another egg somewhere. It can wait
        default: break
        }
        // On the way into another country one only looks.
        if away.leaves != nil { switch d { case .letGo, .letFall: break; default: return [] } }
        // The land answers a tap at once, whoever is there.
        switch d { case .call(.some), .own: if let p = finger { let to = leads(p.x, p.y); world.tap(at: (p.x, p.y)); let told = tells(d, now); if let to { let first = answered(told, d, now); if to.hasPrefix(Border.mark) { away.wants = String(to.dropFirst(Border.mark.count)); return first }; return first + walk(to: to, now) }; if let told { return told } }; default: break }
        // A thing can be taken whoever is there, and if nobody is.
        switch d {
        case .take(let id): return take(id, now)
        case .letFall: return letGo(nil, now)
        case .throwIt(let x, let y): return letGo([x, y], now)
        case .tap: guard [.living, .there, .old, .evening].contains(chapter) else { return [] }; near = t + 30; return tapped(now)
        case .tapOn(let w): guard spots.contains(w) else { return [] }; near = t + 30; return tapped(now, on: w)
        default: break
        }
        // Nobody can be called who is still in there, or not here any more.
        switch chapter {
        case .gone, .empty, .hatching: return []
        case .egg:
            switch d {
            case .knock: tap(nil); listen(); return asks(now: now)
            case .happen(let way): return happens(way, now)
            case .own(let n): return touched(n, now)
            default: return []
            }
        default: break
        }
        // One is with whoever one does something with.
        switch d { case .touch, .raiseHand, .praise, .give, .rollBall, .unwrap: joins(); default: break }
        switch d {
        case .look, .nearer, .part, .knock, .tap, .tapOn, .take, .letFall, .throwIt, .goTo: return []
        case .call(let s): said = (.call, t); calledTo = s; handOpen = false; if s == nil { ears.play(.call); ears.play(.whistle, after: 0.15); ears.hushed = true; world.tap(at: (0.5, 0.8)); turns() }; return goesBack(now) + ask(.call, at: s) // a ring goes out over the ground to them
        case .touch: if touched { return [] }; touched = true; near = t + 30; ears.stroke = (0, finger ?? .zero, .zero, -9, false); feelings.append(.touched); return ask(.cuddle)
        case .stroke(let far): strokes(far); return []
        case .letGo: if !touched { return [] }; touched = false; return [.stop(.cuddle, other: me, at: now, spot: here)]
        case .raiseHand: said = (.raiseHand, t); return ask(.raiseHand)
        case .praise: said = (.praise, t); pleased = -99; return ask(.praise)
        case .give(.ball): return rolled(now, which: nil)
        case .rollBall: return rolled(now, which: thing("Ball")?.id)
        case .unwrap: guard let id = covered else { return [] }; near = t + 30; return [.lays(id, at: now, spot: here)]
        case .give(let g): handOpen = false; near = t + 30; offer(g); return ask(g.given.act, thing: g.given.kind)
        case .happen(let way): return happens(way, now)
        case .own(let n): return touched(n, now)
        }
    }
    /// Its own blanket is there already. Anything else comes in a hand.
    private mutating func offer(_ g: Gift) {
        guard Place.gift(g.kind) != nil, let f = figure else { return }; edge.fell = false; given = (t, g.given.act, heldOut); things.removeAll { $0.id == Self.gift }; let cloth = g.kind == "ThingKind_Blanket"; if cloth, thing("Blanket") != nil { return }
        kinds[Self.gift] = g.kind; things.append(Stuff(Self.gift, cloth ? .cloth : ["ThingKind_Apple", "ThingKind_Cheese"].contains(g.kind) ? .food : .other, at: heldOut, size: cloth ? 0.5 : 0.03 + 0.057 * clamp(f.tall), heading: cloth ? f.heading : 1.2, ground))
    }
    /// It falls into the grass right before them, beside them as we see it, and there they eat it. For life that is being fed: only so is there something to eat.
    public mutating func falls(_ g: Gift, now: Second) -> [Request] {
        let r = act(.give(g), now: now); guard !r.isEmpty, given != nil, let f = figure, f.lies == nil, let k = things.firstIndex(where: { $0.id == Self.gift }), things[k].kind == .food else { return r }
        // From before its nose round to before us: the first place that is well within the picture.
        let e = world.eye.right, side = e * (sin(f.heading) * e.x + cos(f.heading) * e.z < 0 ? -1 : 1), toUs = V3(sin(us), 0, cos(us))
        let all = (1...8).map { i -> (x: Double, z: Double) in let a = Double(i) * 0.19, way = side * cos(a) + toUs * sin(a), far = mix(max(f.front, 0.2) + 0.2, f.room + 0.45, sin(a)) + 0.15 * f.tall; return dry(world.free(f.at.x + way.x * far, f.at.z + way.z * far, 0.12), f.at) }
        let q = all.first { let p = world.follow.seen(V3($0.x, world.place.land.y($0.x, $0.z), $0.z)); return p.x > 0.1 && p.x < 0.9 && p.y < buttonsFrom - 0.02 } ?? all[4]
        ears.play(.feed); ears.fallen = nil; edge.fell = true; things[k].at = V3(q.x, world.place.land.y(q.x, q.z) + 0.9 + 0.7 * f.tall, q.z); things[k].speed = .zero; given = (t + 1.8, g.given.act, things[k].at); return r
    }
    /// Something to eat is on its way to them, or about to be eaten. What is left of a meal doesn't count: there may be another.
    var feeding: Bool { given?.act == .feed }
    /// It is out there already: it jumps once where it lies.
    public mutating func hops(_ g: Gift) { if let k = things.firstIndex(where: { g == .ball ? $0.kind == .ball : $0.id == Self.gift }), !things[k].held, who?.activity?.action != Act.feed.rawValue { things[k].speed.y = 1.7 } }
    /// Nothing would come of it now. Who is awake shows that themselves, as soon as life has said so. Who sleeps, sleeps on.
    public func asksInVain(_ p: Push, now: Second) -> [Request] { guard p.what == .feed, !asleep, let me = who?.id, seen.beings.first(where: { $0.id == me })?.offer(.feed, thing: p.food.given.kind)?.end == .declined else { return [] }; return [.act(.feed, other: me, thing: p.food.given.kind, at: now, spot: Spot(at.x, at.z))] }
    /// One of the country's own things has been touched. Only if that was its word, life hears of it.
    private mutating func touched(_ thing: Int, _ now: Second) -> [Request] {
        if world.place.country.id == "marsh" { ears.hushed = ears.taps != world.sounds.taps; if ears.play(.flower, side: level(of: at)) { feelings.append(.met(Tone.flower.way.feel!)) } }; guard world.touch(thing) else { return [] }; handOpen = false; let own = world.place.country.word.act; said = (own, t); telling.kept.said[world.place.country.id] = now; return [.act(own, other: who?.id, at: now, spot: Spot(at.x, at.z))]
    }
    private mutating func happens(_ way: Double?, _ now: Second) -> [Request] { handOpen = false; let own = world.place.country.word.act; said = (own, t); telling.kept.said[world.place.country.id] = now; world.happen(at: standing, way: way); return [.act(own, other: who?.id, at: now, spot: Spot(at.x, at.z))] }

    // Going by oneself (Walk.swift).

    /// What one looks at: where one stands by oneself, or whoever is there.
    private var standing: V3 { away.stand?.at ?? at }
    /// So near to one of the country's places whoever this is about is in it.
    private func isIn(_ name: String) -> Bool { guard let b = who, b.hatched != nil, b.death == nil, figure != nil, world.real(b.place) == name, let c = world.spot(name) else { return false }; return hypot(at.x - c.x, at.z - c.z) < max(3.2, c.r + 1.2) }
    /// In which place one is now. Nil: somewhere between them.
    var standsIn: String? { if let s = away.stand { return s.place }; if let b = who, case let n = world.real(b.place), isIn(n) { return n }; return world.nearest(at.x, at.z, within: 1.5) }
    /// One is on the way just now.
    public var walksNow: Bool { world.walks }
    /// They are somewhere else, and one is alone here.
    public var isApart: Bool { guard let s = away.stand, let b = who, b.hatched != nil, b.death == nil, let f = figure else { return false }; return hypot(f.at.x - s.at.x, f.at.z - s.at.z) > Away.apart }
    /// Where a tap there in the picture would take one: another place of this country, by its name in the ontology. Nobody leaves an egg, somebody new, a goodbye or a visit.
    func leads(_ x: Double, _ y: Double) -> String? { mayLeave ? world.meant((x, y), from: standing, in: standsIn, alone: isApart || away.stand != nil && (who == nil || chapter == .empty)) : nil }
    /// Nobody leaves an egg, somebody new, a goodbye or a visit.
    public var mayLeave: Bool { beside == nil && low == nil && held == nil && !isTight && away.leaves == nil && [.living, .old, .evening, .empty].contains(chapter) }

    // Into another country (Beyond.swift).

    /// Where somebody has tapped who wants to go out of this country. Said once.
    public mutating func setsOutFor() -> String? { guard let id = away.wants else { return nil }; away.wants = nil; return id }
    /// One has set out, and there is still something to be seen of that. What comes after it is behind a veil.
    /// How many points a finger would have to go to one side so that one looks out of the country on the way to that one: for pictures.
    public func turn(toward id: String) -> Double? { world.border(toward: id).map { b in let e = world.eye, c = standing; return -short(atan2(c.x - b.at.x, c.z - b.at.z) - atan2(e.back.x, e.back.z)) / 0.0062 } }
    public var isSettingOut: Bool { away.leaves != nil && world.gone < 0.55 }
    /// Nobody lives here, or they are somewhere else, and one stands in that place.
    public var standsAlone: String? { who == nil ? away.stand?.place : nil }
    /// One goes: along the way out if it leads there, or else a few steps that way. place: where one will be, over there. Life hears that at once, and whom one was with up to now, so that they can come along.
    public mutating func leaves(to id: String, place name: String, now: Second, walking: Bool) -> [Request] {
        guard mayLeave else { return [] }; var r: [Request] = [], from = standing; let with = who.flatMap { b in isApart || b.hatched == nil || b.death != nil ? nil : b.id }
        if touched { touched = false; r.append(.stop(.cuddle, other: who?.id, at: now, spot: Spot(at.x, at.z))) }; handOpen = false; thumb.loose = nil
        if walking, let b = world.border(toward: id) {
            let d = V3(b.at.x - from.x, 0, b.at.z - from.z), far = length(d)
            if away.stand == nil, let f = figure, far > 0.5 { let w = d / far, side = V3(w.z, 0, -w.x), e = world.eye.at - from; from += side * ((dot(e, side) < 0 ? -1 : 1) * (f.room + 0.6)) }
            var way = world.route(from, b.at); if b.to != id || far > 9 { way = Array(way.prefix(24)) }; let end = way[way.count - 1], yaw = world.arrives(end, atan2(-d.x, -d.z), far: far) // 24 of them are six meters
            away = Away(); away.stand = Away.Stand(place: b.place, at: V3(end.x, world.floor(end.x, end.z) + 0.45, end.z), yaw: yaw); world.setsOut(way)
        }
        away.leaves = id; return r + [.walks(to: name, with: with, at: now)]
    }
    /// Nothing has come of it, and one is still here.
    public mutating func stays() { away.leaves = nil }
    /// One comes in from there: by the way that leads back, to the place where it begins, or to whoever is here. With an egg, or a goodbye, one is at once.
    public mutating func arrives(from old: String, walking: Bool) {
        guard beside == nil, let b = world.border(toward: old), let c = world.spot(b.place) else { return }; if let w = who, w.hatched == nil || w.death != nil || telling.kept.awaited.contains(w.id) { return }
        let to = who == nil ? V3(c.x, 0, c.z) : V3(at.x, 0, at.z), way = Array(world.route(b.at, to).suffix(26)), usual = world.spot(who?.place ?? b.place)?.side ?? world.place.side
        if walking { world.begins(at: way[0], toward: way[min(6, way.count - 1)]) }; let yaw = walking ? world.arrives(to, usual, far: 3) : usual
        if who == nil { away = Away(); away.gate = b.at; away.stand = Away.Stand(place: b.place, at: V3(c.x, world.floor(c.x, c.z) + 0.45, c.z), yaw: yaw) } else { looks(from: yaw) }
        if walking { world.setsOut(way) }
    }

    /// What was tapped has answered first, and its word counts also if one goes on from there.
    private mutating func answered(_ told: [Request]?, _ d: Deed, _ now: Second) -> [Request] { if let told { return told }; if case .own(let n) = d, chapter != .empty { return touched(n, now) }; return [] }
    /// One walks there. Life is told where one is from now on. Whoever lives there comes along if they want to.
    /// The same by a word, and for pictures. Nothing if one is there, or couldn't go anywhere now.
    public mutating func goes(to name: String, now: Second) -> [Request] { guard world.ownPlaces.contains(name), name != standsIn, beside == nil, low == nil, held == nil, [.living, .old, .evening, .empty].contains(chapter) else { return [] }; return walk(to: name, now) }
    /// Where in the picture a thing of that material or that name is, for pictures: a stone, bark, the sky.
    public func finds(_ what: String) -> (x: Double, y: Double)? {
        var l: [(x: Double, y: Double)] = []; for j in 4..<44 { for i in 2..<19 { let x = Double(i) * 0.05, y = Double(j) * 0.02; switch under(x, y, finger: 26.0 / 852) { case .ground, .own: if let q = world.asked(at: (x, y)), q.matter.rawValue == what || q.name.contains(what) { l.append((x, y)) }; default: break } } }
        func many(_ p: (x: Double, y: Double)) -> Double { Double(l.filter { hypot($0.x - p.x, ($0.y - p.y) * 2) < 0.16 }.count) - abs(p.x - 0.5) }; return l.max { many($0) < many($1) } // in the middle of the most of it
    }
    private mutating func walk(to name: String, _ now: Second) -> [Request] {
        guard let c = world.spot(name) else { return [] }; var r: [Request] = [], from = standing; let they = isIn(name), to = they ? at : V3(c.x, 0, c.z), far = hypot(to.x - from.x, to.z - from.z)
        if touched { touched = false; r.append(.stop(.cuddle, other: who?.id, at: now, spot: Spot(at.x, at.z))) }; handOpen = false
        // Past them, and not through them: on the side on which one is already.
        if away.stand == nil, let f = figure, far > 0.5 { let w = V3(to.x - from.x, 0, to.z - from.z) / far, side = V3(w.z, 0, -w.x), e = world.eye.at - from; from += side * ((dot(e, side) < 0 ? -1 : 1) * (f.room + 0.6)) }
        let by = figure.flatMap { f in let d = hypot(f.at.x - to.x, f.at.z - to.z); return !they && f.out && d > 0.5 && d < Away.apart + 1 ? atan2(to.x - f.at.x, to.z - f.at.z) : nil } // over the place to whoever is right behind it
        let yaw = world.arrives(to, c.side ?? world.place.side, far: far, sees: by); away = Away(); if they { looks(from: yaw) } else { away.stand = Away.Stand(place: name, at: V3(c.x, world.floor(c.x, c.z) + 0.45, c.z), yaw: yaw) }
        world.setsOut(world.route(from, to)); return r + [.walks(to: name, at: now, spot: Spot(c.x, c.z))]
    }
    /// The camera goes after them again, and from there. What is better to be seen from somewhere else has time.
    private mutating func looks(from yaw: Double) { round = short(yaw - (world.spot(who?.place ?? "")?.side ?? world.place.side)); looked = 1; better = 0 }
    /// One is with them again: if they are near, the eye only goes after them from now on, and else one walks there.
    private mutating func joins() {
        guard let s = away.stand else { return }; let far = hypot(at.x - s.at.x, at.z - s.at.z), from = s.at; away = Away(); if far < Away.apart + 1 { looks(from: world.side(s.yaw)); return }
        looks(from: world.arrives(at, world.spot(who?.place ?? "")?.side ?? world.place.side, far: far)); world.setsOut(world.route(from, at))
    }
    /// They have come, or are in the same place by now. Or they were called and can't come: then one hears them from where they are.
    private mutating func meets() {
        guard away.leaves == nil, let s = away.stand, let b = who else { return }; if b.death != nil { joins(); return }; guard let f = figure, f.out else { return }; let far = hypot(f.at.x - s.at.x, f.at.z - s.at.z), comes = Self.comes.contains(b.activity?.action ?? "")
        if let c = away.called, t - c > 7 { away.called = nil; if !comes { away.vain = t }; if !comes, !f.going, far > Away.apart { world.rustles(f.at) } }
        if !world.walks, comes && hypot(f.at.x - (away.stops ?? s.at).x, f.at.z - (away.stops ?? s.at).z) < max(2, f.front + 0.9) || !f.going && isIn(s.place) && far < Away.apart + 1 { joins(); return }
        // Near by, and not in the picture: one looks over to them, and goes along if they go on.
        let q = world.follow.seen(f.middle); guard !world.walks, !away.turned, far < Away.apart, finger == nil, q.far <= 0 || q.x < 0.04 || q.x > 0.96 || q.y > 0.96 else { away.missed = nil; return }
        if let m = away.missed { if t - m > 0.9 { away.missed = nil; if f.going { joins() } else { turns(); away.called = nil } } } else { away.missed = t }
    }
    /// A call carries, and whether it comes life says. It didn't a moment ago, and isn't on its way: who calls once more goes to it, so nobody is ever stuck somewhere.
    private mutating func goesBack(_ now: Second) -> [Request] {
        guard isApart, let b = who, t - away.vain < 45, !Self.comes.contains(b.activity?.action ?? "") else { return [] }; joins(); return [.walks(to: b.place, at: now, spot: Spot(at.x, at.z))]
    }
    /// Somebody is called who isn't in the picture: one looks to where they are, and so sees them come, and knows where to go if they don't.
    private mutating func turns() {
        guard let s = away.stand, let f = figure else { return }; away.called = t; let q = world.follow.seen(f.middle); if q.far > 0, q.x > 0.08, q.x < 0.92, q.y < 0.9 { return }
        let yaw = atan2(s.at.x - f.at.x, s.at.z - f.at.z), far = abs(short(yaw - world.follow.yaw)); away.stand!.yaw = yaw; world.setsOut([s.at, s.at], lasts: 1.4 + 1.1 * far)
    }

    /// Something of the country has answered a finger, near by: life is told whether that sounded, fell or fled, and whoever is there may go and see. Of many taps it hears once, and not before it has
    /// been quiet for ten seconds; nor while a hand is busy with somebody, for that would let go of them. Nil: it was the land, and whoever is there is called to that.
    private mutating func tells(_ d: Deed, _ now: Second) -> [Request]? {
        guard let c = world.came else { return nil }; let quiet = t - edge.brushed > 10; edge.brushed = t
        let nobody = switch chapter { case .gone, .empty, .hatching: true; default: false } // who could be told the country's word
        if !nobody, case .own(let n) = d { let word = touched(n, now); if !word.isEmpty { return word } }
        if let p = world.lastAsked?.at { // whoever goes to see goes as near as that is dry and nothing stands there, and no farther than a few steps
            let f = V3(at.x, 0, at.z), d = V3(p.x - at.x, 0, p.z - at.z), l = length(d), k = min(1, 4.5 / max(l, 1e-6)), q = dry(world.free(at.x + d.x * k, at.z + d.z * k, 0.2), f), y = world.place.land.y(q.x, q.z); edge.saw = V3(q.x, clamp(p.y, y, y + 1.5), q.z)
        } else { edge.saw = nil }
        guard quiet, !touched, held == nil, given == nil, who?.activity?.doer != MorrowCore.Seen.caretaker else { return [] }; var r = Request.act(c.act, other: nil, at: now, spot: Spot(at.x, at.z)); r.place = who?.place; return [r]
    }
    /// What a hand has felt since this was last asked.
    public mutating func felt() -> [Felt] { defer { feelings = [] }; return feelings }
    /// It has a name now, or somebody will think of one later.
    /// A letter of its name has been written: it listens. And now it is called that, and hops.
    public mutating func listens() { edge.stirred = t }
    public mutating func isNamed() { edge.glad = t; edge.stirred = t }
    public mutating func met() { if let b = who, b.hatched != nil { telling.met(b.id); near = t + 20 } }
    /// Once, where the finger was: its body answers there and at once. What is hard sounds and feels like that. Life is asked what they think of it, at most once a second: what it then says counts. Not while
    /// a hand is busy with them, which would let go of them for that, nor of somebody far off from where one stands.
    private mutating func tapped(_ now: Second, on w: Touched? = nil) -> [Request] { guard let p = w.flatMap({ figure?.somewhere($0) }) ?? finger.map({ skin($0.x, $0.y).at }) ?? figure?.somewhere(.back) else { return [] }; thumb.spot = actors[0].figure?.tapped(at: p); thumb.tappedAt = t; feelings.append(thumb.spot == .hard ? .knocked : .touched); ears.play(feels(thumb.spot), side: level(of: p))
        guard let w = thumb.spot, let b = who, t - edge.told >= 1, !touched, held == nil, given == nil, beside == nil, low == nil, !isApart, b.activity?.doer != MorrowCore.Seen.caretaker else { return [] }
        edge.told = t; return [.act(.tap(w), other: b.id, at: now, spot: Spot(at.x, at.z))]
    }
    /// Where they were tapped last, what of them is there in the picture, and that they look another way: for tests.
    var tappedOn: Touched? { thumb.spot }
    func place(_ x: Double, _ y: Double) -> Touched? { figure?.part(at: skin(x, y).at) }
    mutating func turnWhoever(to h: Double) { if let f = figure { actors[0].figure!.put(f.at.x, f.at.z, heading: h) } }
    /// Gently, to right before them: from where it lies, if one sees that, and else in from the edge of the picture. which: the ball, if it was the ball that was touched.
    private mutating func rolled(_ now: Second, which: EntityID?) -> [Request] {
        handOpen = false; if which == nil { ears.play(.play) }; if let k = ball, !things[k].held {
            let to = level(at), b = things[k].at, p = world.follow.seen(b), e = world.eye, d = V3(to.x - b.x, 0, to.z - b.z)
            if p.far > 0.5, p.x > 0, p.x < 1, p.y > 0, p.y < buttonsFrom, length(d) < 5 { things[k].speed = d * 1.45 + V3(0, 1.7, 0) } else {
                // From the side where it is, unless something stands in its way there. If there is no way in at all it drops down.
                let q = world.follow.seen(V3(to.x, at.y, to.z)), half = q.far * e.half * e.aspect, here = p.x > 0.5 ? 1.0 : -1
                func way(_ s: Double) -> (v: V3, far: Double, whole: Bool) {
                    let v = V3(e.right.x, 0, e.right.z) * s, all = half * (1 - s * (q.x * 2 - 1)) + Self.ballSize * 1.5; var far = 0.0, y = world.place.land.y(to.x, to.z)
                    while far < all { let n = far + 0.15, x = to.x + v.x * n, z = to.z + v.z * n, f = world.free(x, z, Self.ballSize), h = world.place.land.y(x, z); if hypot(f.x - x, f.z - z) > 0.01 || abs(h - y) > 0.09 { return (v, far, false) }; far = n; y = h }; return (v, far, true)
                }
                let a = way(here), b = way(-here), w = a.whole || !b.whole && a.far >= b.far ? a : b, x = to.x + w.v.x * w.far, z = to.z + w.v.z * w.far
                things[k].at = V3(x, world.place.land.y(x, z) + Self.ballSize + (w.whole ? 0.1 : 1.6), z); things[k].speed = w.v * (-1.45 * w.far)
            }
            thumb.goes = (V3(to.x, 0, to.z), t); thumb.loose = (things[k].id, t, true)
        }
        return plays(now, which: which, howWell: nil, from: at)
    }

    // What lies there, in a hand.

    private mutating func take(_ id: EntityID, _ now: Second) -> [Request] {
        guard held == nil else { return [] }; let met = finger.flatMap { cloth($0.x, $0.y, 26.0 / 852) }.flatMap { $0.id == id ? $0.at : nil }
        // From its bough it comes down as it hangs there.
        if !things.contains(where: { $0.id == id }), blanketHangs, thing("Blanket")?.id == id, let c = world.cloth { things.append(Stuff(id, hangs: c.points, size: Cloth.side / 2, ground)) }
        guard let k = things.firstIndex(where: { $0.id == id }) else { return [] }; let goesOn = id == ballId && isPlaying, at = met ?? things[k].at; thumb.worn = things[k].cloth?.isWorn == true; things[k].take(at: at); held = Held(id, at: at, world.follow)
        thumb.loose = nil; thumb.goes = nil; thumb.lands = nil; thumb.bites = nil; thumb.bitten = false; thumb.off = nil; thumb.round = nil; thumb.waits = 0; if things[k].cloth != nil { ears.drawn = false; ears.play(.blanketTake, side: level(of: at)); feelings.append(.met(Tone.blanketTake.way.feel!)) } else { feelings.append(.taken); if id == ballId { ears.play(.caught, side: level(of: at)) } }; handOpen = false
        // In a game it is only the next throw. Else it is in a hand from now on, and nobody else can use it. What somebody has on is theirs until it has come off (`carry`).
        return goesOn || thumb.worn ? [] : lifts(id, now)
    }
    private func lifts(_ id: EntityID, _ now: Second) -> [Request] {
        guard let s = seen.things.first(where: { $0.id == id }) else { return [] }; let p = things.first { $0.id == id }?.at ?? at
        return [.lifts(id, from: s.heldBy.flatMap { $0 == MorrowCore.Seen.caretaker ? nil : $0 } ?? seen.beings.first { b in b.wrapped.contains { $0.thing == id } }?.id, at: now, spot: Spot(p.x, p.z))]
    }
    /// It falls from there, or flies. Whoever can play is after the ball, and that is what life is asked for. Everything else lies there as soon as it has come down (`asks`),
    /// because only then is there anything to notice; or it lies over somebody.
    private mutating func letGo(_ way: SIMD2<Double>?, _ now: Second) -> [Request] {
        guard let h = held, let k = things.firstIndex(where: { $0.id == h.id }) else { held = nil; return [] }; held = nil; thumb.loose = (h.id, t, way != nil); thumb.bites = nil; things[k].drop(); let from = things[k].at, o = things[k]
        if o.cloth != nil {
            // They still have it on: somebody has only laid a finger on them there.
            if thumb.worn { thumb.worn = false; thumb.loose = nil; if h.age < Hands.rest { near = t + 30; return tapped(now) }; return [] }
            ears.play(.blanketLay, side: level(of: from), after: 0.3, felt: true)
            // Held up to its bough, as one sees it there, it hangs there again, unless that is over somebody.
            if let l = world.place.line, case let m = world.follow.seen((l.0 + l.1) / 2 - V3(0, 0.2, 0)), case let q = world.follow.seen(h.at), m.far > 0, hypot((m.x - q.x) * world.eye.aspect, m.y - q.y) < max(0.035, 0.8 / (m.far * world.eye.half * 2)), figure.map({ hypot($0.at.x - h.at.x, $0.at.z - h.at.z) > $0.room + 0.3 || h.at.y > $0.at.y + $0.tall * 1.9 }) != false { things.remove(at: k); thumb.loose = nil; return [.lays(h.id, in: "PlaceKind_Den", at: now, spot: Spot(h.at.x, h.at.z))] }; thumb.lands = h.id; return []
        }
        let fed: [Request] = o.kind == .food && who?.activity?.action == Act.feed.rawValue ? [.stop(.feed, other: who?.id, at: now, spot: Spot(from.x, from.z))] : []
        guard let way else { things[k].speed *= 0.3; thumb.lands = h.id == ballId && isPlaying ? nil : h.id; return fed }
        let v = Held.thrown(way.x, way.y, far: h.far, world.eye); things[k].speed = v; guard h.id == ballId, canPlay else { thumb.lands = h.id; return fed }
        // How well: toward somebody, and neither too short nor over their head.
        let high = max(0, from.y - world.place.land.y(from.x, from.z)), time = (v.y + (v.y * v.y + 18 * high).squareRoot()) / 9, land = from + V3(v.x, 0, v.z) * (time * 1.3), d = length(V3(land.x - at.x, 0, land.z - at.z)); return plays(now, which: h.id, howWell: clamp(1.15 - abs(d - 1.6) / 3), from: from)
    }
    /// What whoever this is about has on, as life says.
    private var covered: EntityID? { guard let b = seen.beings.first(where: { $0.id == who?.id }) else { return nil }; let id = b.wrapped.first?.thing ?? (b.activity?.action == Act.wrapUp.rawValue ? b.activity?.thing : nil); return id.flatMap { id in seen.things.contains { $0.id == id } ? id : nil } }
    /// A finger has it, or had it just now.
    private func inHand(_ id: EntityID) -> Bool { held?.id == id || thumb.loose.map { $0.id == id && t - $0.at < 6 } == true }
    /// Whoever it is has it in their mouth; or it lies there, and nobody has it: for tests.
    var thingIsHeld: Bool { ball.map { things[$0].held } ?? false }
    var thingLies: Bool { ball.map { !things[$0].held && things[$0].finger == nil && length(things[$0].speed) < 0.1 } ?? false }
    /// How much they would like to eat. Whether at all life says beforehand, by the rules by which it then happens.
    private func appetite(_ b: Being) -> Double { let can = [Gift.fruit, .cheese].contains { g in b.offer(.feed, thing: g.given.kind).map { $0.end == nil } ?? false }; return b.offers.isEmpty || can ? max(0.35, b.states["State_Hunger"] ?? 0) : 0 }
    /// Life has a game with the ball going on.
    private var isPlaying: Bool { seen.beings.first?.activity?.action == Act.playCatch.rawValue }
    /// Whether it would come to anything now. Life says that beforehand, by the same rules by which it then happens.
    private var canPlay: Bool {
        guard let b = seen.beings.first(where: { !telling.kept.parted.contains($0.id) }), b.hatched != nil, b.death == nil, !telling.kept.awaited.contains(b.id), b.activity?.action != "Action_Sleep" else { return false }
        return b.offers.isEmpty ? b.signs.isEmpty : b.offer(.playCatch, thing: "ThingKind_Ball")?.end == nil && b.offer(.playCatch, thing: "ThingKind_Ball") != nil
    }
    private mutating func plays(_ now: Second, which: EntityID?, howWell: Double?, from: V3) -> [Request] {
        thumb.waits = 0; thumb.thrownAt = t; return isPlaying ? [] : [.act(.playCatch, other: who?.id, thing: "ThingKind_Ball", which: which, howWell: howWell, at: now, spot: Spot(from.x, from.z))]
    }
    /// A hand has something, or had it just now: their body sees that for itself and goes after it (Beasts, AnswersThings.swift), and nobody sends them anywhere meanwhile.
    private var attends: Bool { beside == nil && (held != nil || thumb.loose.map { t - $0.at < 2 } == true) }
    /// The thing goes with the finger. Where it has come to lie it stays: no wind takes it, and nothing brings it back but whoever presses Play, or they themselves.
    private mutating func carry(_ dt: Double) {
        if let f = finger, var h = held, let k = things.firstIndex(where: { $0.id == h.id }) {
            if things[k].finger == nil { thumb.loose = (h.id, t, false); thumb.lands = h.id; held = nil; thumb.tug = 0; feelings.append(.bounced(0.8)) } // somebody has pulled it out of the hand
            else { h.step(dt, f, world.follow, world.place.land, beside: (figure?.tall ?? 1) < 0.6 ? at : nil, over: things[k].cloth == nil || figure?.out != true ? nil : (at, figure!.tall), water: world.water(h.at.x, h.at.z), r: things[k].cloth == nil ? things[k].size : 0.02); held = h; things[k].move(to: h.at); if let b = figure?.blanket { things[k].fits(b, dt) }; if thumb.worn, things[k].cloth?.isWorn != true { thumb.worn = false; thumb.off = h.id }; atTheMouth(k) }
        }
        guard let k = ball else { return }; let lies = things[k].finger == nil && !things[k].held && length(things[k].speed) < 0.05; thumb.waits = lies && isPlaying ? thumb.waits + dt : 0
    }
    /// What they pull at pulls back. And food that is at their mouth is being fed, if life would have it: that is asked once, and again after it was away from there.
    private mutating func atTheMouth(_ k: Int) {
        let o = things[k]; if o.tug > 0.6, thumb.tug <= 0.6 { feelings.append(.tugged(o.tug)) }; thumb.tug = o.tug; guard o.kind == .food, let f = figure, f.out, let b = who else { return }
        if o.much <= 0.01 { things[k].drop(); held = nil; thumb.loose = nil; if o.id == Self.gift { things.remove(at: k) }; return }; let far = length(o.at - f.muzzle), near = 0.16 + 0.16 * f.tall + o.size; if far > near * 2.2 { thumb.bitten = false }
        if far < near, !thumb.bitten, !asleep, appetite(b) > 0, b.activity?.action != Act.feed.rawValue { thumb.bitten = true; thumb.bites = o.id }
    }
    // In parts, so that a step doesn't need much room at once: threads beside the main one have little.

    /// What nobody holds falls, rolls and lies.
    private mutating func fall(_ dt: Double) { let air = world.wind.at(at.x, at.z), was = ball.map { things[$0].speed.y } ?? 0, from = ball.map { things[$0].at }; Stuff.step(&things, dt, t, wind: [air.x, air.z], bodies: crowd.flatMap(\.balls), tubes: things.contains { [.ball, .food].contains($0.kind) } ? crowd.flatMap(\.tubes) : [], shore); rolls(from: from); land(was); for k in things.indices where things[k].kind == .food { lands(k) } }
    /// What one can eat has come down, if only off somebody's back: once, however often it bounces.
    private mutating func lands(_ k: Int) { let o = things[k], high = o.at.y - world.place.land.y(o.at.x, o.at.z) - o.size; if high > 0.15 { if o.held || o.finger != nil { ears.aloft = nil; ears.fallen = nil } else if ears.fallen != o.id { ears.aloft = o.id } }; guard high < 0.02, ears.aloft == o.id, o.finger == nil else { return }; ears.aloft = nil; ears.fallen = o.id; ears.play(.fall, side: level(of: o.at)); if let l = thumb.loose, l.id == o.id, t - l.at < 5, let i = Tone.fall.way.feel { feelings.append(.met(i)) } }
    /// The ball presses down what grows below it, unless it is in the air.
    private func weigh(_ c: inout Cast) { guard let k = ball, beside?.hidesBall != true else { return }; let p = things[k].at, high = p.y - world.place.land.y(p.x, p.z); if high < 0.5 { c.push = c.push.prefix(Wind.pushers - 1) + [SIMD4(p.x, p.y, p.z, Self.ballSize * 1.4)] }; if high < Self.ballSize * 1.5 { c.press.append((p.x, p.z, 0.24)) } }
    /// As long as a finger has something the view rests, and the shadow map reaches as far as that.
    private mutating func watch(_ c: inout Cast, _ dt: Double) { guard let f = finger, var h = held else { return }; h.look(dt, &c, f, world.eye); held = h; c.reach = min(6, max(c.reach, length(h.at - c.focus) + 0.5)) }
    /// The ball has come down. was: how fast it rose before.
    private mutating func land(_ was: Double) { guard let k = ball, was < -0.9, things[k].speed.y >= 0, things[k].finger == nil, !things[k].held else { return }; let p = things[k].at, full = clamp(-was / 4), s = level(of: p); if let w = world.water(p.x, p.z), world.place.land.y(p.x, p.z) < w - 0.05 { world.ring(p.x, p.z, 1.4); ears.play(.water, full.squareRoot(), side: s, gap: 0.065) } else if full >= 0.12 { ears.play(.bounce, full.squareRoot(), side: s, gap: 0.065) }; if let l = thumb.loose, t - l.at < 5 { feelings.append(.bounced(full)) } }
    /// What there is to ask of life without anybody having done something just now: the ball lies there, and nobody throws it any more.
    /// And something that was let go of has come down: now it lies there.
    public mutating func asks(now: Second) -> [Request] {
        let l = taps(now); if !l.isEmpty { return l }
        // Else a call would take them to where one only stands for life.
        if edge.joins { edge.joins = false; if let b = who { return [.walks(to: b.place, at: now, spot: Spot(at.x, at.z))] } }
        if let id = thumb.off { thumb.off = nil; return lifts(id, now) }
        if let r = thumb.round, t - r > 6 { thumb.round = nil; if who?.activity?.action == Act.wrapUp.rawValue { return [.stop(.wrapUp, other: who?.id, at: now, spot: Spot(at.x, at.z))] } } // from now on it is on, and warms them by itself
        if let id = thumb.bites { thumb.bites = nil; near = t + 30; return [.act(.feed, other: who?.id, thing: kinds[id], which: id == Self.gift ? nil : id, at: now, spot: Spot(at.x, at.z))] }
        if let id = thumb.lands, id == Self.gift { thumb.lands = nil; return [] }
        if let id = thumb.lands, let o = things.first(where: { $0.id == id }), o.cloth != nil, o.finger == nil { // over somebody it is round them now. Else it lies there
            if t - (thumb.loose?.at ?? -9) < 0.5 || o.held && figure?.wears != id { return [] }; thumb.lands = nil; if figure?.wears == id { thumb.round = t }; return figure?.wears == id ? [.act(.wrapUp, other: who?.id, thing: kinds[id], which: id, at: now, spot: Spot(at.x, at.z))] : [.lays(id, at: now, spot: Spot(o.at.x, o.at.z))]
        }
        if let id = thumb.lands, let o = things.first(where: { $0.id == id }), o.finger == nil, t - (thumb.loose?.at ?? -9) > 0.3, o.at.y - world.place.land.y(o.at.x, o.at.z) < o.size * 2 || t - (thumb.loose?.at ?? -9) > 3 { thumb.lands = nil; return [.lays(id, at: now, spot: Spot(o.at.x, o.at.z))] }
        guard thumb.waits > 15 || isPlaying && held == nil && t - thumb.thrownAt > 60 else { return [] }; thumb.waits = 0; thumb.thrownAt = t; return [.stop(.playCatch, other: who?.id, at: now, spot: Spot(at.x, at.z))]
    }

    // Words.

    public mutating func open(_ o: Bool) { handOpen = o }
    /// What there is to give, as much as is needed now and never more than four. Help comes first: it is what relieves each warning in the ontology.
    public var hand: [Gift] {
        var l: [Gift] = []; let signs = who?.signs ?? [], hungry = (who?.states["State_Hunger"] ?? 0) > 0.25
        for (s, g) in [("WarningSign_Listless", [Gift.broth, .fruit]), ("WarningSign_Limping", [.dressing]), ("WarningSign_Shivering", [.warmth, .blanket]), ("WarningSign_Queasy", [.medicine]), ("WarningSign_Sneezing", [.medicine]), ("WarningSign_Cowering", [.blanket])] where signs.contains(s) { l += g }
        // Whoever is freezing needs warmth, and nothing that takes one's mind off it.
        if signs.contains("WarningSign_Shivering") { var once: [Gift] = []; for g in l where !once.contains(g) { once.append(g) }; return Array(once.prefix(4)) }
        l += hungry ? [.fruit, .cheese] : [.fruit]; if thing("Ball") != nil { l.append(.ball) }; if thing("Blanket") != nil, covered == nil { l.append(.blanket) }; if thing("Brush") != nil { l.append(.brush) }
        var once: [Gift] = []; for g in l where !once.contains(g) { once.append(g) }
        return Array(once.prefix(4))
    }
    /// The words at the bottom edge. all: every one there is, for whoever can't or doesn't want to use gestures.
    /// Where on them a tap is possible without a finger: every spot that they have. Not while one isn't with them, or while a hand lies on them.
    public var spots: [Touched] { guard [.living, .there, .old, .evening].contains(chapter), !isApart, !touched, away.leaves == nil, let f = figure, f.out else { return [] }; return Touched.allCases.filter { f.somewhere($0) != nil } }
    private var roads: [Word] { let here = standsIn; return beside == nil && [.living, .old, .evening, .empty].contains(chapter) ? world.ownPlaces.filter { $0 != here }.map { .go($0) } : [] }
    public func offers(all: Bool = false) -> [Word] {
        let look: [Word] = all ? [.left, .right, .nearer, .farther] + roads : []
        switch chapter {
        case .egg: return [.knock] + look
        case .hatching, .empty: return look
        case .there: return [.nameIt] + look
        case .gone: return [.days, .leave]
        case .living, .old, .evening: break
        }
        if isApart, !all { return [.call] } // nobody is here to whom one could give anything
        if handOpen { return hand.map { .gift($0) } + [.back] }
        let name: [Word] = who?.name == nil ? [.nameIt] : []
        if all { return [.call, touched ? .letGo : .touch, .hand, .praise, .give] + (covered == nil ? [] : [.unwrap]) + [.country] + name + look }
        if case .evening = chapter { return [touched ? .letGo : .touch] }
        let here = touched || (t < near && figure?.going != true)
        if !name.isEmpty { return [.call, .give] + name }
        if here { return [touched ? .letGo : .touch, t - pleased < 20 ? .praise : .hand, .give] }
        return [.call, .give, .country]
    }
    /// What is written in the sky: its name, or one line if something is wrong, and more only at a goodbye. What one sees isn't written. aloud: what is spoken, which
    /// is never less than what is written.
    public struct Line: Sendable, Equatable {
        public var name = "", says = "", small = "", after: [String] = [], long = false, aloud = ""
        public init(name: String = "", says: String = "", small: String = "", after: [String] = [], long: Bool = false, aloud: String = "") { self.name = name; self.says = says; self.small = small; self.after = after; self.long = long; self.aloud = aloud }
        public var isEmpty: Bool { name.isEmpty && says.isEmpty && small.isEmpty }
        public var spoken: String { aloud.isEmpty ? ([name, says, small] + after).filter { !$0.isEmpty }.joined(separator: " ") : aloud }
    }
    public var line: Line {
        let p = Pages.words, b = who, n = b?.name ?? p.one("nobody"); func two(_ k: String) -> Line { Line(says: p.one(k, n), aloud: p.aloud(k, n)) }
        switch chapter {
        case .egg(let n): return n == 0 ? Line(aloud: (kept.parted.isEmpty ? beginning.found : beginning.next)[0]) : two(n < LiveEgg.opens ? "egg.cracked" : "egg.looks")
        case .hatching(let s): return s < Chapter.falls ? two("egg.opens") : Line()
        case .there: return two("egg.out")
        case .old: if b?.signs.allSatisfy({ $0 == "WarningSign_Fading" }) == true { return two("old.near") }
        case .evening: return two("old.evening")
        case .gone: let g = p.goodbye(b!); return Line(says: g.says, small: g.small, after: g.after, long: true, aloud: ([g.says, g.small] + (g.after.isEmpty ? beginning.stays : g.after)).joined(separator: " "))
        case .empty: return Line()
        case .living: break
        }
        guard let b else { return Line() }
        if let s = Words.first.first(where: b.signs.contains), p.has("help." + s) { return two("help." + s) }
        let o = seen.outcomes.last.flatMap { seen.now - $0.at < 7 ? $0 : nil }, why = o.flatMap { o in seen.answers.last { $0.act?.rawValue == o.action && $0.end == .declined }?.why } ?? []
        return Line(name: b.name ?? "", aloud: n + " " + words.does(b, outcome: o, why: why, said: said.flatMap { t - $0.at < 6 ? $0.act : nil }) + ".")
    }
}

private extension String {
    /// The same number for the same word, in every run.
    var hashed: Int { utf8.reduce(7) { ($0 &* 31 &+ Int($1)) & 0xffff } }
}
