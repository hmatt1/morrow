// The game in the middle: components come in from life (`Seen`), and are turned into who stands where and how; deeds come in from hands, and go
// out as requests. What it makes up is only how things look: which way it walks, where the ball rolls. It never decides what somebody does. What a
// body is only its `Figure` knows.
import Foundation
import MorrowBeasts

/// What a hand feels, if the phone can say so.
public enum Felt: Sendable, Equatable { case touched, stroked, called, answered, refused, knocked, egg(EggNote)
    /// Something has been picked up. It has come down, so hard: 0 to 1.
    case taken, bounced(Double)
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
        /// When its body was grown, in the seconds of its life, and whether it was an egg then, or dead.
        var grown: Second = .min, was = Stage.there, few = false
        init(id: EntityID, x: Double, z: Double, heading: Double) { self.id = id; self.x = x; self.z = z; self.heading = heading }
    }
    private enum Stage: Sendable { case egg, shut, there, dead }
    private struct Goal: Sendable { var x, z: Double, near: Double, run: Bool, face: Double? }
    private var actors: [Actor] = []
    private let words: Words
    private var telling: Telling, chance = Chance(31), t = 0.0, clock = 0.0
    /// Whatever lies there or is carried, by life's number, and what it is by the ontology's name. Whoever holds something moves it.
    private var things: [Stuff] = [], kinds: [Int: String] = [:]
    /// The number of a game with the ball that life hasn't heard of yet, or is about to begin.
    private static let play = -9
    /// The number of what has just been given: life doesn't count it as a thing.
    private static let gift = -7
    /// Somebody is here on a visit, or expected (Beside.swift). Nil: an ordinary day.
    public var beside: Beside? { didSet { if (beside == nil) != (oldValue == nil), !actors.isEmpty { begin(0) } } }
    static let ballSize = 0.16
    /// What was asked last and when, where a finger called to, whether a hand is on it, how long it stays near, and when it last did something for us.
    private var said: (act: Act, at: Double)?, calledTo: Spot?, touched = false, near = 0.0, pleased = -99.0, given: (at: Double, act: Act, hand: V3)?
    /// Until the next sip, how far a hand has stroked since it was last felt, and what there is to be felt.
    private var sip = 0.5, stroked = 0.0, feelings: [Felt] = [], eggs = EggHeard(), aside = 0.0, warmth = 0.0
    /// What a finger does and has (Held.swift).
    @Boxed private var thumb = Thumb()
    private var finger: SIMD2<Double>? { get { thumb.finger } set { thumb.finger = newValue } }
    private(set) var palm: V3? { get { thumb.palm } set { thumb.palm = newValue } }
    private(set) var held: Held? { get { thumb.held } set { thumb.held = newValue } }
    private var inPlay: Bool { thumb.inPlay }
    /// How far down the picture words reach from its top, 0 to 1: nothing dark is to hang behind them. And how far round the camera has gone for that.
    public var wordsReach = 0.2
    private var round = 0.0, looked = 0.0, better = 0, low: Double?
    /// Somebody of the same shape who only does what has been done, where there is an echo one can see.
    public var echo: Echo? { _read { yield echoes.first } }
    public private(set) var handOpen = false
    /// Where somebody was last, for when nobody is there any more.
    private var stood = Spot(0, 0)

    /// bodies: whoever has been grown already. `needs` says who is still missing.
    public init(_ world: World, _ seen: MorrowCore.Seen, kept: Kept = Kept(), words: Words = .all, bodies: [EntityID: Outer] = [:]) {
        worlds = [world]; self.words = words; telling = Telling(kept); self.seen = seen; clock = Double(seen.now); self.world.tell(seen, anew: true); gather(); _ = telling.chapter(who, touched: false); resume()
        for i in actors.indices { begin(i) }; for (id, o) in bodies { grown(o, for: id) }
    }
    /// What is left of the last time the country's word was said, after nobody has looked for a while.
    private mutating func resume() { if let s = kept.said[world.place.country.id] { world.resume(after: Double(seen.now - s)) } }

    /// Everybody who is there and of whom nobody has taken leave. The first of them is the one that this is about.
    private var here: [Being] { (seen.beings.filter { !telling.kept.parted.contains($0.id) }.prefix(max(1, Self.most - guests.count)) + guests).prefix(Self.most).map(played) }
    public var who: Being? { seen.beings.first { !telling.kept.parted.contains($0.id) }.map(played) }
    /// As life says, or as the visit does that they are in. And whoever has just come out of an egg does nothing of its own for a minute but look at the one
    /// who held it. Life goes on meanwhile, and after that minute one sees what it has come to.
    private func played(_ b: Being) -> Being { var b = beside?.played(b, seen.now) ?? b; if isNew(b), b.activity?.doer == b.id { b.activity = nil }
        if let o = refused, b.id == seen.beings.first?.id, b.hatched != nil, b.death == nil, b.activity?.action != "Action_Sleep" { b.activity = MorrowCore.Activity(id: o.id, action: o.action, doer: MorrowCore.Seen.caretaker, other: b.id, began: o.at, ends: o.at + Self.refuses) }
        if inPlay, b.id == seen.beings.first?.id, b.activity?.action != Act.playCatch.rawValue { b.activity = MorrowCore.Activity(id: Self.play, action: Act.playCatch.rawValue, doer: MorrowCore.Seen.caretaker, other: b.id, thing: ballId, began: seen.now, ends: seen.now + 99) }; return b }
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
    private var begins: Bool { unborn && who?.place == beginning.place }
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
    private var ground: Ground { let l = world.place.land; return Ground { l.y($0, $1) } }
    /// The same for what falls and rolls: that swims where the water is deep.
    private var shore: Ground { let l = world.place.land; guard let b = ballAt, let w = world.water(b.x, b.z) else { return ground }; return Ground { max(l.y($0, $1), w - 0.07) } }
    /// Where the ball is, if there is one.
    public var ballAt: V3? { ball.map { things[$0].at } }
    public var ballId: EntityID? { ball.map { things[$0].id } }
    /// Whether whoever this is about can be seen doing what life says. Until then they are on their way there.
    public var isDoing: Bool { who?.activity != nil && actors.first?.since != nil }
    private var blanketHangs: Bool { world.place.line != nil && !left && thing("Blanket").map { $0.heldBy == nil && $0.place == "PlaceKind_Den" } == true }
    /// It died too early. What is left of it is its blanket, where it lay.
    private var left: Bool { who?.death?.illness != nil }
    /// It comes because it was called.
    private static let comes = ["Action_RunToMeet", "Action_ComeWhenCalled"]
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
    public var chapter: Chapter { var l = telling; return l.chapter(who, touched: touched) }

    // Life says.

    public mutating func tell(_ s: MorrowCore.Seen) {
        let was = who, before = seen.now, no = refused?.id; seen = s; if let o = refused, o.id != no { feelings.append(.refused) }; if abs(clock - Double(s.now)) > 2 { clock = Double(s.now) }; let b = who; world.tell(s, anew: s.now - before > 30); if s.now - before > 30 { resume() }
        if let o = s.outcomes.last, o.end == .completed, s.now - o.at < 2, Self.comes.contains(o.action) || o.action == "Action_Tumble" || o.action == "Action_PlayCatch" { pleased = t }
        if let a = b?.activity, a.answers != nil, a.id != actors.first?.doing { feelings.append(.answered) }
        gather(); _ = telling.chapter(b, touched: false); if b?.id != was?.id { touched = false; near = 0; echoes = [] }
        for (i, o) in here.enumerated() {
            let same = i > 0 || (b?.id == was?.id && b?.place == was?.place && (b?.hatched == nil) == (was?.hatched == nil) && (b?.death == nil) == (was?.death == nil)); if o.activity?.id != actors[i].doing || !same { begin(i) }
        }
    }
    /// Who is there now, and what lies there.
    private mutating func gather() {
        let all = here, home = world.spot("PlaceKind_Clearing")!, first = actors.isEmpty && stood == Spot(0, 0); if let a = actors.first { stood = Spot(place(a).x, place(a).z) }
        actors = all.enumerated().map { i, b in
            if let a = actors.first(where: { $0.id == b.id }) { return a }
            if let p = cue(b)?.from { var a = Actor(id: b.id, x: p.x, z: p.z, heading: p.heading); a.doing = b.activity?.id; return a }
            // Whoever comes after somebody has gone is where they were. Else at their own place, and not on top of each other.
            if i == 0, [.egg, .shut].contains(stage(b)), b.place == beginning.place { return Actor(id: b.id, x: beginning.x, z: beginning.z, heading: beginning.heading) }
            let p = world.spot(b.place) ?? home, c = all.count == 1 && !first ? (stood.x, stood.z) : (p.x + [0, 1.4, -1.4, 2.4][i], p.z + [0, 0.5, 0.4, -0.9][i]), q = world.free(c.0, c.1, 0.4)
            var a = Actor(id: b.id, x: q.x, z: q.z, heading: 0.6 - Double(i) * 0.9); a.since = b.activity.map { max(0, Double(seen.now - $0.began)) }; a.doing = b.activity?.id; return a
        }
        // What life says lies there. A blanket on its bough is the country's to draw, and whoever has it on and does nothing with it is seen without it.
        let old = things, ground = ground; kinds = [Self.gift: kinds[Self.gift] ?? ""]
        things = seen.things.compactMap { s in
            kinds[s.id] = s.kind; let was = old.first { $0.id == s.id }, used = all.contains { $0.activity?.thing == s.id }
            switch s.kind {
            case "ThingKind_Blanket":
                if left { let p = at; return Stuff(s.id, .cloth, at: V3(p.x, 0, p.z), size: 0.36, heading: 0.4, ground) }
                if let was, was.held || used || s.heldBy == nil { return was }; if (s.heldBy != nil || blanketHangs) && !used { return nil }
                let p = world.spot(s.place) ?? home; let q = dry((p.x - 0.7, p.z - 0.5), V3(p.x, 0, p.z)); return Stuff(s.id, .cloth, at: V3(q.x, 0, q.z), size: 0.5, heading: 0.5, ground)
            case "ThingKind_Ball": let near = all.first.flatMap { world.spot($0.place) } ?? home, b = world.free(near.x - 1.5, near.z + 0.9, Self.ballSize); return was ?? Stuff(s.id, .ball, at: V3(b.x, world.place.land.y(b.x, b.z) + Self.ballSize, b.z), size: Self.ballSize, ground)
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
        guard let i = actors.firstIndex(where: { $0.id == id }) else { return }
        actors[i].grown = seen.now; actors[i].was = stage(here[i]); actors[i].few = o.few; if actors[i].figure != nil { actors[i].figure!.become(o); return }
        // Whoever is seen for the first time has been doing for a while what it does: it is there already, lies there if it is asleep or ill, and nobody sees it fall over.
        let b = here[i], g = actors[i].goal.flatMap { $0.run ? nil : $0 }
        // Whoever comes to visit walks in from where they come from.
        if let p = cue(b)?.from { actors[i].figure = Figure(o, p.x, p.z, heading: p.heading, in: world); act(i, b, 1 / 30); return }
        actors[i].figure = Figure(o, g?.x ?? actors[i].x, g?.z ?? actors[i].z, heading: g?.face ?? (b.signs.isEmpty && b.death == nil ? actors[i].heading : slant(b) - Double(i) * 0.6), in: world); if g == nil { send(i) }; if b.activity != nil { actors[i].since = max(12, actors[i].since ?? 0) }; for _ in 0..<60 { act(i, b, 1 / 30) }
        // However large they are, there is room between them.
        if g == nil { for j in actors.indices where j != i { if let o = actors[j].figure, let f = actors[i].figure {
            let d = V3(f.at.x - o.at.x, 0, f.at.z - o.at.z), l = length(d), way = l > 0.01 ? d / l : V3(1, 0, 0), least = f.wide(way) + o.wide(way) + 0.25; if l < least { let q = world.free(o.at.x + way.x * least, o.at.z + way.z * least, 0.3); actors[i].figure!.put(q.x, q.z, heading: f.heading); act(i, b, 1 / 30) }
        } } }
        if i == 0 { world.again(); looked = 0; aside = 0 }
    }

    /// Grows whoever is missing here and now: at the beginning, when there is no picture yet to hold up.
    public mutating func grow(by life: any Life) { for n in needs { if let f = life.form(of: n.id, at: nil) { grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } } }

    /// Somebody has begun something else: where does one go for that, in this country? moved: it is the place that has gone somewhere else.
    private mutating func begin(_ i: Int, moved: Bool = false) {
        let b = here[i], a = b.activity, from = place(actors[i]); if let a, a.action == Act.playCatch.rawValue, actors[i].doing == Self.play, a.id != Self.play { actors[i].doing = a.id; return } // life plays, too: it goes on as it was
        if a?.id != actors[i].doing { actors[i].since = nil }; actors[i].doing = a?.id; actors[i].still = 0
        if b.hatched == nil || b.death != nil || cue(b) != nil { actors[i].goal = nil; actors[i].figure?.stop(); return }
        let own = actors[i].figure?.room ?? 0.3
        func round(_ far: Double, _ place: Place.Corner) -> Goal {
            let a = chance.next(0, 6.283), d = far * chance.next(0.35, 1); var x = place.x + cos(a) * d, z = place.z + sin(a) * d
            // Nobody lies down on somebody else.
            for (j, o) in actors.enumerated() where j != i {
                let p = o.goal.map { V3($0.x, 0, $0.z) } ?? self.place(o), dx = x - p.x, dz = z - p.z, l = (dx * dx + dz * dz).squareRoot(), least = own + (o.figure?.room ?? 0.3) + 0.5
                if l < least { x = p.x + (l < 0.01 ? 1 : dx / l) * least; z = p.z + (l < 0.01 ? 0 : dz / l) * least }
            }
            let q = world.free(x, z, 0.5); return Goal(x: q.x, z: q.z, near: 0.1, run: false, face: place.face)
        }
        let place = world.spot(b.place) ?? world.spot("PlaceKind_Clearing")!; var goal: Goal?; actors[i].lay = V3(place.x, 0, place.z); let has = a?.thing.map { id in things.contains { $0.id == id } } == true
        // Whoever plays is on the ground before it, and stays there while that goes on.
        let d = V3(sin(us(from)), 0, cos(us(from))) * 1.7, to = calledTo ?? Spot(from.x + d.x, from.z + d.z), bank = dry(world.free(to.x, to.z, 0.5), from, wide: a?.action == "Action_BringForComfort" ? 0.6 : 0), you = a?.action == Act.playCatch.rawValue ? level(from) : bank; actors[i].you = V3(you.x, world.place.land.y(you.x, you.z), you.z)
        // To what has come there by itself it goes from where it is to be seen. With somebody, and with a thing, it finds its way by itself.
        if let w = wild(b) { goal = beside(w, i, b) } else if a != nil, partner(i, b) != nil {
        } else {
            switch a?.action {
            case nil where moved: goal = round(place.r, place)
            case nil, "Action_Tumble", "Action_Hop", "Action_BringForComfort", "Action_PlayCatch", "Action_Push", "Action_ChaseTogether": break
            case "Action_RunToMeet", "Action_ComeWhenCalled": if i == 0 { near = t + 30 }
            case "Action_Eat", "Action_Investigate": if !has { goal = round(max(1.4, place.r), place) }
            case "Action_Cuddle" where a?.doer == MorrowCore.Seen.caretaker: // whoever has their back to us turns round first, so that one sees how they like it
                if i == 0 { near = t + 30 }; if let f = actors[i].figure, f.out, f.lies == nil { let u = us(from), off = atan2(sin(f.heading - u), cos(f.heading - u)); if abs(off) > 1.5 { goal = Goal(x: from.x, z: from.z, near: 1, run: false, face: u + (off < 0 ? -0.9 : 0.9)) } }
            case "Action_Sleep": goal = round(min(place.r, 0.8), place); goal!.face = place.face ?? slant(b) // so that one sees who sleeps there, and not only how long they are
            default: if a?.doer == MorrowCore.Seen.caretaker { if i == 0 { near = t + 30 } } else { goal = round(place.r, place) }
            }
        }
        if i == 0 { calledTo = nil }; actors[i].goal = goal; send(i)
    }
    /// As far towards there as the ground is dry, or if it is wet here as well, the nearest place that isn't. wide: and so much round it, for a blanket.
    private func dry(_ p: (x: Double, z: Double), _ from: V3, wide: Double = 0) -> (x: Double, z: Double) {
        guard let w = world.place.water ?? world.place.setting?.mirror else { return p }; let land = world.place.land
        func isDry(_ x: Double, _ z: Double) -> Bool { [(0.0, 0.0), (1, 0), (-1, 0), (0, 1), (0, -1)].allSatisfy { land.y(x + $0.0 * wide, z + $0.1 * wide) > w + 0.02 } }
        for k in [1, 0.8, 0.6, 0.4, 0.2] { let x = mix(from.x, p.x, k), z = mix(from.z, p.z, k); if isDry(x, z) { return (x, z) } }; guard wide > 0 else { return (from.x, from.z) }
        for r in 1...12 { for k in 0..<16 { let a = Double(k) * .pi / 8, q = world.free(from.x + sin(a) * Double(r) * 0.4, from.z + cos(a) * Double(r) * 0.4, 0.3); if isDry(q.x, q.z) { return q } } }; return (from.x, from.z)
    }
    /// Before them, as far toward us as may be, where a ball stays that is laid down there: not in the water, not among stones, and not on a slope.
    private func level(_ from: V3) -> (x: Double, z: Double) {
        let land = world.place.land, u = us(from); var best = (x: from.x, z: from.z, bad: 9e9)
        for far in [1.7, 1.2, 2.3] { for k in 0...12 { for s in k == 0 ? [1.0] : [1.0, -1] {
            let a = u + Double(k) * 0.25 * s, x = from.x + sin(a) * far, z = from.z + cos(a) * far, q = world.free(x, z, 0.45), y = land.y(x, z), w = world.water(x, z) ?? -.infinity, e = 0.15, steep = hypot(land.y(x + e, z) - land.y(x - e, z), land.y(x, z + e) - land.y(x, z - e)) / (2 * e)
            let bad = Double(k) * 0.25 + abs(far - 1.7) * 0.5 + max(0, steep - 0.2) * 8 + hypot(q.x - x, q.z - z) * 6 + (y < w + 0.03 ? 20 : 0); if bad < best.bad { best = (x, z, bad) }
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
    private var listening: Bool { said.map { t - $0.at < 6 } ?? false }

    public mutating func step(_ dt: Double) {
        let shut = (telling.breaking ?? 0) < Chapter.falls; t += dt; clock = min(max(clock + dt, Double(seen.now)), Double(seen.now) + 1.5); telling.step(dt, who); if shut, let s = telling.breaking, s >= Chapter.falls { touched = false; world.born(at: at) }; if telling.breaking != nil, let b = who, born?.id != b.id { born = (b.id, t); near = t + 60 }; for (i, b) in here.enumerated() { act(i, b, dt) }; thumb.tapped = false; listen()
        if let g = given, !(who?.activity?.action == g.act.rawValue || t - g.at < 1.6) { given = nil; lower() }; feelHand(dt)
        carry(dt); fall(dt); present(dt)
    }
    /// What there is to be seen of all that: what presses down the grass, what lies there, and from where one looks. By itself, because it needs room, and so does what happens.
    private mutating func present(_ dt: Double) {
        // Where its nose or its feet touch the water, there are rings.
        let b = who, a = b?.activity?.action, f = figure, gone = b?.death != nil, h = heading; var cast = Cast(); sip -= dt
        if sip < 0, let f, f.out { sip = 0.46; if a == "Action_Paddle", actors[0].since ?? 0 > 0.4 { world.ring(f.at.x + sin(h) * f.reach, f.at.z + cos(h) * f.reach, 1) } else if f.speed > 0.2 { world.ring(f.at.x, f.at.z, 0.6) } }

        // What the grass makes way for, and what presses it down.
        cast.speed = f?.speed ?? 0; cast.heading = h; cast.mood = mood; cast.tall = f?.tall ?? 0.5; cast.nose = f.map { $0.out ? $0.reach : $0.front } ?? 0.55; cast.stone = !echoes.isEmpty; cast.back = f?.back ?? at; cast.hangs = blanketHangs; cast.doing = a; cast.afraid = a == "Action_Hide" ? 1 : mood.fear
        if unborn || gone || telling.breaking != nil { cast.cradle = Cradle(held: warmth, born: telling.breaking.flatMap { $0 < Chapter.falls ? nil : $0 - Chapter.falls }, gone: gone) }
        let others = actors.dropFirst().compactMap { $0.figure?.limbs.first }; if let f, !gone { let l = f.limbs; cast.push = Array(l.prefix(1) + others + l.dropFirst()) }
        if let s = beside { cast.push.insert(contentsOf: s.push, at: min(cast.push.count, actors.count)); cast.press += s.press }
        weigh(&cast)
        for f in actors.compactMap(\.figure) {
            if let l = f.lies { cast.press.append((l.x, l.y, l.z)) }
            for s in f.steps { cast.press.append((s.x, s.z, max(0.07, min(0.16, f.room * 0.35)))) }
        }
        if low == nil { for l in things where l.shown > 0 && !(beside?.hidesBall == true && l.kind == .ball) {
            if let c = l.cloth { cast.cloth = c.corners } else if let k = kinds[l.id] { cast.props.append(.init(kind: k, at: l.at, turn: Turn(l.turn), size: l.shown)) }
        } }
        look(&cast, dt); watch(&cast, dt); if let s = beside, let b, b.hatched != nil, !gone, f != nil { hold(s, &cast) }; warmth = toward(warmth, touched && f?.out != true ? 1 : 0, 2, dt); world.step(dt, cast)
    }

    /// One of them for a moment: where it goes, and what life says it is doing there.
    private mutating func act(_ i: Int, _ b: Being, _ dt: Double) {
        guard actors[i].figure != nil else { return }; walk(i, b, dt); if i == 0, who != nil { lay() }
        // What has come there by itself is among the things as long as somebody does something with it, and if they leap at it, it is off.
        let w = wild(b).flatMap(stuff); if let w { things.append(w) }; let s = shows(i, b); actors[i].figure!.step(dt, s, &things)
        if let w, let k = things.lastIndex(where: { $0.id == w.id }) { if w.kind == .quick, w.speed == .zero, things[k].speed != .zero { world.leap(at: w.id) }; things.remove(at: k) }
        if i == 0, who != nil { answer(dt, s) }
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
        } else if out, isNew(b), b.activity == nil { if !f.going { actors[i].figure!.turn(us(f.at)) }; actors[i].since = nil; return
        } else if out, acts, actors[i].goal == nil {
            // From here on it goes where that takes it.
            if actors[i].doing != b.activity?.id { actors[i].doing = b.activity?.id; actors[i].since = nil }; actors[i].since = (actors[i].since ?? 0) + dt; return
        } else if out, acts, !f.going { actors[i].goal = nil; actors[i].since = actors[i].since ?? 0; return
        } else if out, !f.going {
            // Whoever wanders stands for a moment where they have come to, and then goes on, for as long as life lets them.
            // And the place itself may have moved, as the warm stone does. Whoever sleeps stays where they are.
            actors[i].still += dt; if a == "" || a == "Action_Wander", !(me && touched), let p = world.spot(b.place), length(V3(p.x, 0, p.z) - actors[i].lay) > 0.5 { begin(i, moved: true) }; let u = us(f.at)
            if me, let p = watched, a == "" { let h = atan2(p.x - f.at.x, p.z - f.at.z), off = atan2(sin(h - f.heading), cos(h - f.heading)); if abs(off) > 0.9 { actors[i].figure!.turn(h) } } else if a == "Action_Wander", actors[i].still > 1.6 { begin(i) } else if actors[i].goal == nil, a == "", me && (touched || listening) { actors[i].figure!.turn(u + 0.35) }
        }
        if actors[i].figure!.going { actors[i].since = nil } else { actors[i].since = (actors[i].since ?? 0) + dt }
    }
    /// The hand that held something out is gone. Of food, what is left lies there; nothing else is ours to leave behind.
    private mutating func lower() {
        guard let k = things.firstIndex(where: { $0.id == Self.gift }) else { return }; let g = things[k]; things.remove(at: k); guard g.kind == .food, g.much > 0.05 else { return }
        var s = Stuff(g.id, .food, at: g.at, size: g.size, heading: g.heading, ground); s.much = g.much; things.append(s)
    }
    /// Where on them the hand is: below the finger. If a word has laid it there, it is on their neck, and strokes by itself.
    private mutating func feelHand(_ dt: Double) {
        guard touched, let f = figure, f.out else { palm = nil; return }; let a = V3(sin(f.heading), 0, cos(f.heading))
        let p = finger.map { f.skin(world.eye.at, world.follow.ray($0.x, $0.y)) } ?? f.skin(f.at + a * (f.front * (0.42 + 0.14 * sin(t * 1.9))) + V3(0, 4, 0), V3(0, -1, 0)); palm = palm.map { $0 + (p - $0) * (1 - exp(-10 * dt)) } ?? p
    }
    /// What of it is to be seen now.
    private func shows(_ i: Int, _ b: Being) -> Showing {
        let f = actors[i].figure!, a = b.activity?.action ?? "", me = i == 0 && who != nil
        let w = world.wind.at(f.at.x, f.at.z), j = partner(i, b), awaited = telling.kept.awaited.contains(b.id); var s = Showing(being: b, now: clock); s.since = actors[i].since; s.wind = [w.x, w.z]; s.shut = awaited
        if me { s.touched = touched; s.tapped = thumb.tapped; s.listening = listening || watched != nil; s.breaking = telling.breaking; if s.breaking != nil, let g = beginning.goes { s.water = world.water(g[0], g[1]) } }
        s.cue = cue(b); s.acts = s.cue?.go == nil; s.spot = s.cue?.spot; let it = wild(b); let with = j.flatMap { actors[$0].figure?.other }; s.other = s.cue != nil && !s.acts ? nil : with ?? .init(at: actors[i].you, head: world.eye.at, player: true)
        s.see = s.cue.map { s.touched || s.listening ? world.eye.at : $0.see } ?? with?.head ?? (me ? palm ?? watched : nil) ?? (s.touched || s.listening || awaited || Self.comes.contains(a) || b.activity?.doer == MorrowCore.Seen.caretaker ? world.eye.at : world.sight)
        if s.cue == nil, with == nil, !s.touched, !s.listening, let it { s.see = it.at }
        // A frown comes later. Now its eyes are open, and on us.
        if isNew(b) { s.being.signs = []; s.being.states = ["State_Delight": max(0.6, b.states["State_Delight"] ?? 0)]; s.see = world.eye.at }
        // What it is done with: the very thing that life says, or what has just been given, which a hand holds out.
        s.thing = b.activity?.thing.flatMap { id in things.contains { $0.id == id } ? id : nil } ?? (me && given != nil ? Self.gift : nil); s.hand = me ? given?.hand ?? palm : nil; s.declined = me && refused != nil && b.activity?.id == refused?.id
        s.blocks = world.place.blocks + actors.enumerated().filter { $0.offset != i && $0.offset != j && (s.cue == nil || beside?.cues[$0.element.id] == nil) }.compactMap { $0.element.figure.map { V3($0.at.x, $0.at.z, $0.room) } }
        return s
    }
    /// What was given is in a hand, as long as that goes on.
    private mutating func lay() { guard let g = given, let k = things.firstIndex(where: { $0.id == Self.gift }), things[k].cloth == nil else { return }; given!.hand = moved(g.hand, g.act, t - g.at); things[k].at = given!.hand }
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
        let e = world.eye, b = who, f = figure, gone = b?.death != nil, egg = f?.out != true, lies = f?.lies != nil || asleep, right = V3(cos(side), 0, -sin(side)), all = actors.compactMap(\.figure).filter { length($0.at - at) < 4 + ($0.front - $0.behind) }
        let ill = b?.signs.contains { $0 != "WarningSign_Sneezing" } == true, close = touched || (t < near && (f?.speed ?? 0) < 0.3) || ill || handOpen
        // Everybody who is near is in the picture: how wide they are together as we see them, and how tall the tallest.
        var l = 9e9, r = -9e9, top = 0.0
        for g in all { let x = dot(g.middle - at, right), w = g.wide(right); l = min(l, x - w); r = max(r, x + w); top = max(top, g.at.y + g.tall - at.y) }
        if all.isEmpty { l = -0.5; r = 0.5; top = 0.5 }; if let s = f?.litter { l = min(l, -s); r = max(r, s) }
        // While it stands it may turn at any moment, so there is room for that.
        let tall = max(0.15, top), turns = f.map { all.count == 1 && !close && !lies && $0.out ? ($0.front - $0.behind) * 0.9 : 0 } ?? 0, span = max(r - l, turns)
        let (wide, up) = gone ? (0.8, 0.24) : egg ? (0.5, 0.3) : lies ? (0.76, 0.26) : close ? (0.82, 0.28) : (0.82, 0.22); var far = clamp(max(span / (2 * e.half * e.aspect * wide), tall / (2 * e.half * up)) * (handOpen && lies ? 1.25 : 1), 1.5, 30)
        let mid = all.count > 1 ? at + right * ((l + r) / 2) : f?.middle ?? at
        if begins, low == nil { let l = beginning.lens(touched: touched, open: telling.breaking != nil); return Frame(far: max(l.near, far), pitch: l.pitch, rise: l.rise, middle: at + V3(0, 0.25, 0), tall: tall, span: span) }
        // What of them comes towards the eye is larger in the picture than what stands beside it.
        let toUs = V3(sin(side), 0, cos(side)), near = all.map { dot($0.middle - mid, toUs) + $0.wide(toUs) }.max() ?? 0; far += max(0, near) * 0.6
        // A little below the middle of the picture, and higher as long as a hand is open there.
        return Frame(far: far, pitch: low != nil ? 0.1 : egg || gone ? 0.1 : lies ? 0.15 : close ? 0.08 : 0.07, rise: far * (low.map { 0.06 - $0 * 0.42 } ?? (handOpen ? (lies ? -0.09 : 0.01) : gone ? 0.05 : lies ? 0.1 : 0.135)), middle: V3(mid.x, at.y + tall * 0.5, mid.z), tall: tall, span: span)
    }
    private mutating func look(_ c: inout Cast, _ dt: Double) {
        let b = who, first = begins && low == nil, egg = first || figure?.out != true, side = first ? beginning.side : egg ? world.place.side : world.spot(b?.place ?? "")?.side ?? world.place.side
        looked -= dt
        if looked < 0, low == nil { // outside of the game there are no words in the sky
            // Somebody who walks past a tree is hidden for a moment, and nobody goes round them for that: only what has been better for a while counts.
            looked = 0.4; let now = world.side(side + round) - side; if world.mayTurn { let a = clear(side, now); better = abs(a - now) < 0.01 ? 0 : better + 1; if better > 4 || figure == nil || world.isNew { round = a; better = 0 } } else { better = 0 }
        }
        let f = framed(from: world.side(side + round)), lies = figure.map { $0.out && $0.lies != nil } ?? false; c.focus = f.middle; c.wide = clamp(f.span * 0.3, 0.2, 0.7); c.reach = max(1.2, f.span * 0.8 + 0.3, f.tall * 0.8 + 0.3)
        c.lens = .init(near: f.far, pitch: f.pitch, slack: egg ? 0.3 : 0.07 * f.far, lead: egg ? 0 : 0.38, rise: f.rise, side: side + round, sky: handOpen || low != nil ? 0 : lies ? 0.1 : 0.23, still: touched || handOpen || given != nil || b?.activity?.doer == MorrowCore.Seen.caretaker); aside(dt); c.lens.aside = aside
    }
    /// Nobody is cut off at the edge of the picture, also not while they turn: the eye moves to the side until both ends are in it.
    private mutating func aside(_ dt: Double) {
        guard let f = figure else { return }
        let r = world.eye.right, w = f.wide(r), p = [f.middle + r * w, f.middle - r * w, f.head].map { world.follow.seen($0) }.filter { $0.far > 0.5 }
        guard let lo = p.map(\.x).min(), let hi = p.map(\.x).max(), let far = p.map(\.far).max() else { return }
        let off = hi - lo > 0.84 ? (hi + lo) / 2 - 0.5 : hi > 0.92 ? hi - 0.92 : lo < 0.08 ? lo - 0.08 : 0, e = world.eye, most = far * e.half * e.aspect
        aside = clamp(aside + clamp(off * 2 * most * 4, -1.2, 1.2) * dt - (off == 0 ? aside * min(1, dt * 0.25) : 0), -most, most)
    }
    /// How far to go round whom we look at: as little as possible and not to and fro, but no dark leaves are to hang behind the words or before whoever is
    /// there. And whoever lies there is seen from before and at a slant. From the side they would be long and low, and far off so that all of them is there.
    /// now: from where it is seen. Going round has to be worth it.
    private func clear(_ side: Double, _ now: Double) -> Double {
        guard let f = figure else { return 0 }
        let lies = f.out && f.lies != nil, e = world.eye; if !lies, world.place.crown.isEmpty { return 0 }
        func cost(_ a: Double) -> Double {
            let y = side + a, q = framed(from: y); var c = abs(atan2(sin(a), cos(a))) * (lies ? 0.1 : 0.35) + abs(atan2(sin(a - now), cos(a - now))) * 0.12
            if lies { c += q.far * 0.2 + max(0, 0.3 - cos(f.heading - y)) * 4 }; if world.place.crown.isEmpty { return c }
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

    /// The wind takes the ball, stones are in its way, and it never goes far from its place or from whoever is there.
    private mutating func blow(_ dt: Double) {
        guard let k = ball, !things[k].held, things[k].finger == nil else { return }; var b = things[k].at, v = things[k].speed; let w = world.wind.at(b.x, b.z), g = (w.x * w.x + w.z * w.z).squareRoot() > 0.6 ? 3.5 : 0; v.x += w.x * dt * g; v.z += w.z * dt * g
        let q = world.free(b.x, b.z, Self.ballSize); b.x = q.x; b.z = q.z
        let all = [world.spot("PlaceKind_Clearing")!, who.flatMap { world.spot($0.place) }].compactMap { $0 }.map { V3($0.x, 0, $0.z) } + [V3(at.x, 0, at.z)], home = all.min { hypot(b.x - $0.x, b.z - $0.z) < hypot(b.x - $1.x, b.z - $1.z) }!, dx = b.x - home.x, dz = b.z - home.z, d = (dx * dx + dz * dz).squareRoot(); if d > 9 { b.x = home.x + dx / d * 9; b.z = home.z + dz / d * 9; v.x *= -0.3; v.z *= -0.3 }
        things[k].at = b; things[k].speed = v
    }
    public mutating func picture(_ aspect: Double) -> Picture { world.picture(aspect) }
    /// How far down in the picture its feet are, 0..1 from the top.
    public var feet: Double { let q = world.follow.seen(at); return q.far > 0 ? clamp(q.y) : 0.7 }
    /// The light round a hand that holds an egg: where in the picture, and how much of it there is.
    public var glow: (x: Double, y: Double, much: Double)? { guard warmth > 0.01 else { return nil }; let q = world.follow.seen(at + V3(0, 0.5 * (figure?.tall ?? 0.6), 0)); return (q.x, q.y, warmth) }
    /// What there is to hear here now.
    public var heard: Bed.Air {
        let w = world.wind.at(at.x, at.z), g = (w.x * w.x + w.z * w.z).squareRoot(); var a = Bed.Air()
        a.wind = clamp(g, 0, 1.4); a.grass = clamp((figure?.speed ?? 0) * 0.45) + (who?.activity?.action == "Action_Hop" ? 0.4 : 0); a.light = 1 - world.hour; return a
    }

    /// The same for the loudspeaker: where that is, and what goes on there.
    public var hears: Hearing { var h = Hearing(); h.place = Soundscape.place(world.place.country.id); h.air = heard; h.own = world.sounds; h.egg = eggs; return h }

    /// A picture beside the life that goes on: how it looked then, doing that, from nearer. body: the one it had then. Without an action, the place alone.
    /// After it has been drawn, the world has to be told `shadeIsGone`. signs: what is wrong with it. low: for a picture outside of the game, as an egg or as
    /// flowers too if that is what there is, and with so much of its lower edge covered, 0 to 1.
    public func portrait(_ action: String?, place: String, hour: Double, aspect: Double, body: Outer? = nil, alone: Bool = false, signs: [String] = [], low: Double? = nil) -> (Picture, [Figure.Part]) {
        guard var b = who else { return (Picture(), []) }
        var s = self; s.beside = nil; s.world.plain(); s.world.at(hour); s.world.fit(aspect); s.touched = false; s.said = nil; s.given = nil; s.held = nil; s.thumb.loose = nil; s.finger = nil; s.thumb.inPlay = false; s.near = -1; s.aside = 0; s.round = 0; s.wordsReach = 0; s.handOpen = false; s.actors = []; s.echoes = []; s.world.nearer(alone ? 0.9 : low == nil ? 0.72 : signs.isEmpty && action == nil && b.death == nil ? 0.8 : 1)
        b.place = place; b.activity = action.map { MorrowCore.Activity(id: abs($0.hashed), action: $0, doer: b.id, began: seen.now, ends: seen.now + 99) }; b.signs = signs; if low == nil { b.death = nil; b.hatched = b.hatched ?? 0 }; s.low = low; s.telling = Telling(low == nil ? Kept() : telling.kept); s.chance = Chance(UInt32((action ?? place).hashed))
        let p = s.world.spot(place) ?? s.world.spot("PlaceKind_Clearing")!
        if alone { // what there is to be seen of it: the blanket on its bough, the water and not its bank, and else the place itself
            s.stood = Spot(p.x, p.z); if place == "PlaceKind_Den", s.blanketHangs, let l = s.world.place.line { s.stood = Spot((l.0.x + l.1.x) / 2 + 0.2, l.0.z + 0.9) } else if s.world.place.water != nil, let f = p.face { s.stood = Spot(p.x + sin(f) * 2.6, p.z + cos(f) * 2.6) }
            s.seen.beings = []; s.guests = []; s.gather()
        } else {
            s.things.removeAll { $0.id == Self.gift }; s.stood = Spot(0, 0); s.seen.beings = [b]; s.guests = []; s.gather(); if let o = body ?? figure?.outer { s.grown(o, for: b.id) }; s.begin(0); let g = s.actors[0].goal; s.actors[0].goal = nil; s.actors[0].since = 12 // it is in the middle of it
            let q = g.map { ($0.x, $0.z, $0.face ?? 0.9) } ?? (s.at.x, s.at.z, s.world.place.side + 0.45); s.actors[0].figure?.put(q.0, q.1, heading: q.2)
        }
        s.world.again(); for _ in 0..<75 { if !s.actors.isEmpty { s.actors[0].still = 0 }; s.step(1 / 30) }
        var q = s.world.picture(aspect); q.tracks = nil; q.shade = true; return (q, s.parts)
    }

    // Hands.

    /// A finger on the egg, at once and as it is: what it means for life, `act` says later. False: there is no egg below it.
    @discardableResult public mutating func egg(_ f: OnEgg) -> Bool {
        guard actors.first?.figure?.egg != nil else { return false }
        /// On the plane through the middle of the egg that faces us.
        func there(_ x: Double, _ y: Double) -> V3 { let e = world.eye, d = world.follow.ray(x, y), m = at + V3(0, 0.5 * (figure?.tall ?? 0.6), 0); return e.at + d * (dot(m - e.at, e.back) / min(-0.01, dot(d, e.back))) }
        switch f {
        case .down(let x, let y): guard under(x, y) == .somebody else { return false }; let p = there(x, y), e = world.eye.at; actors[0].figure!.onEgg { $0.tapped(from: p, eye: e) }
        case .moved(let x, let y): let p = there(x, y); actors[0].figure!.onEgg { $0.rocked(to: p) }
        case .up: actors[0].figure!.onEgg { $0.letGo() }
        }
        listen(); return true
    }
    /// What there is to be heard of the egg, and to be felt.
    private mutating func listen() {
        guard actors.first?.figure?.egg != nil else { if eggs.rolls > 0 { eggs.rolls = 0 }; return }; var l: [EggNote] = [], rolls = 0.0
        actors[0].figure!.onEgg { l = $0.take(); rolls = $0.rolls }; eggs.rolls = rolls; for n in l { eggs.add(n); if n.felt { feelings.append(.egg(n)) } }
    }
    /// Where a finger is now, 0 to 1 from the left and the top of the picture, or nil if none is down. What it does there, `act` says.
    public mutating func point(_ x: Double, _ y: Double) { finger = [x, y] }
    public mutating func pointsNowhere() { finger = nil }
    /// Where what was given is, for tests.
    var apple: V3? { things.first { $0.id == Self.gift }?.at }

    /// What lies there in the picture, 0..1 from its left and its top. finger: how large a fingertip is, as a share of the picture's height.
    public func under(_ x: Double, _ y: Double, finger: Double = 0.026) -> Under {
        let f = world.follow, a = world.eye.aspect, g = figure, me = f.seen(g?.middle ?? at), b = beside?.hidesBall == true ? nil : ball.map { f.seen(things[$0].at) }, large = g.map { max(0.25, ($0.front - $0.behind) * 0.36, $0.tall * 0.55) } ?? 0.5
        func hits(_ p: (x: Double, y: Double, far: Double), _ size: Double) -> Bool { let r = max(finger, size / (p.far * world.eye.half * 2)), dx = (x - p.x) * a, dy = y - p.y; return p.far > 0 && dx * dx + dy * dy < r * r }
        if let b, hits(b, Self.ballSize * 1.3), b.far < me.far || !hits(me, large * 0.5) { return .thing(things[ball!].id) }
        if who != nil, who?.death == nil, hits(me, large) { return .somebody }
        let on = world.place.land.hit(world.eye.at, f.ray(x, y), far: 40).map { Spot($0.x, $0.z) }
        if let n = world.own({ let p = f.seen($0), dx = (x - p.x) * a, dy = y - p.y; return p.far > 0 ? (dx * dx + dy * dy).squareRoot() / finger * 26 : .infinity }, on) { return .own(n) }
        return on.map { .ground($0) } ?? .sky
    }

    /// Does what of a deed is ours to do, and says what to ask of life. Time and place go along.
    public mutating func act(_ d: Deed, now: Second) -> [Request] {
        let me = who?.id, here = Spot(at.x, at.z), chapter = chapter
        func ask(_ a: Act, thing: String? = nil, at s: Spot? = nil) -> [Request] { [.act(a, other: me, thing: thing, at: now, spot: s ?? here)] }
        switch d {
        case .look(let dx, let dy): world.drag(dx, dy); return []
        case .nearer(let k): world.nearer(k); return []
        case .part:
            guard let me, who?.death != nil else { return [] }; telling.kept.parted.append(me); gather(); touched = false; near = 0; echoes = []; for i in actors.indices { begin(i) }
            return seen.beings.contains { $0.death == nil } ? [] : [.finds(at: now)] // whoever has nobody any more finds another egg somewhere. It can wait
        default: break
        }
        // A thing can be taken whoever is there, and if nobody is.
        switch d {
        case .take(let id): return take(id, now)
        case .letFall: return letGo(nil, now)
        case .throwIt(let x, let y): return letGo([x, y], now)
        case .tap: if case .ripe(let n) = chapter { telling.knocks = n + 1; feelings.append(.knocked) } else if [.living, .there, .old, .evening].contains(chapter) { thumb.tapped = true; near = t + 30; feelings.append(.touched) }; return []
        default: break
        }
        // Nobody can be called who is still in there, or not here any more.
        switch chapter {
        case .gone, .empty, .hatching: return []
        case .ripe(let n):
            switch d { case .knock, .touch: telling.knocks = n + 1; feelings.append(.knocked); return []; default: return [] }
        case .egg:
            switch d {
            case .touch: if touched { return [] }; touched = true; let b = who; _ = telling.chapter(b, touched: true); feelings.append(.touched); return ask(.warmEgg)
            case .letGo: if !touched { return [] }; touched = false; return [.stop(.warmEgg, other: me, at: now, spot: here)]
            case .happen(let way): return happens(way, now)
            case .own(let n): return touched(n, now)
            default: return []
            }
        default: break
        }
        switch d {
        case .look, .nearer, .part, .knock, .tap, .take, .letFall, .throwIt: return []
        case .call(let s): said = (.call, t); feelings.append(.called); calledTo = s; handOpen = false; return ask(.call, at: s)
        case .touch: if touched { return [] }; touched = true; near = t + 30; stroked = 0; feelings.append(.touched); return ask(.cuddle)
        case .stroke(let far): stroked += far; if stroked > 52 { stroked = 0; feelings.append(.stroked) }; return []
        case .letGo: if !touched { return [] }; touched = false; return [.stop(.cuddle, other: me, at: now, spot: here)]
        case .raiseHand: said = (.raiseHand, t); return ask(.raiseHand)
        case .praise: said = (.praise, t); pleased = -99; return ask(.praise)
        case .give(.ball): return rolled(now, which: nil)
        case .rollBall: return rolled(now, which: thing("Ball")?.id)
        case .give(let g): handOpen = false; near = t + 30; offer(g); return ask(g.given.act, thing: g.given.kind)
        case .happen(let way): return happens(way, now)
        case .own(let n): return touched(n, now)
        }
    }
    /// Its own blanket is there already. Anything else comes in a hand.
    private mutating func offer(_ g: Gift) {
        guard Place.gift(g.kind) != nil, let f = figure else { return }; given = (t, g.given.act, heldOut); things.removeAll { $0.id == Self.gift }; let cloth = g.kind == "ThingKind_Blanket"; if cloth, thing("Blanket") != nil { return }
        kinds[Self.gift] = g.kind; things.append(Stuff(Self.gift, cloth ? .cloth : ["ThingKind_Apple", "ThingKind_Cheese"].contains(g.kind) ? .food : .other, at: heldOut, size: cloth ? 0.5 : 0.03 + 0.057 * clamp(f.tall), heading: cloth ? f.heading : 1.2, ground))
    }
    /// One of the country's own things has been touched. Only if that was its word, life hears of it.
    private mutating func touched(_ thing: Int, _ now: Second) -> [Request] {
        guard world.touch(thing) else { return [] }; handOpen = false; let own = world.place.country.word.act; said = (own, t); telling.kept.said[world.place.country.id] = now; return [.act(own, other: who?.id, at: now, spot: Spot(at.x, at.z))]
    }
    private mutating func happens(_ way: Double?, _ now: Second) -> [Request] { handOpen = false; let own = world.place.country.word.act; said = (own, t); telling.kept.said[world.place.country.id] = now; world.happen(at: at, way: way); return [.act(own, other: who?.id, at: now, spot: Spot(at.x, at.z))] }
    /// What a hand has felt since this was last asked.
    public mutating func felt() -> [Felt] { defer { feelings = [] }; return feelings }
    /// It has a name now, or somebody will think of one later.
    public mutating func met() { if let b = who, b.hatched != nil { telling.met(b.id); near = t + 20 } }
    /// Gently, to right before its feet. which: the ball, if it was the ball that was touched.
    private mutating func rolled(_ now: Second, which: EntityID?) -> [Request] {
        handOpen = false; let e = V3(sin(us), 0, cos(us)); if let k = ball { things[k].at = at + e * 2.4 + V3(0, 0.5, 0); things[k].speed = e * -2 + V3(cos(us), 0, -sin(us)) * 0.5; thumb.loose = (things[k].id, t, true) }
        return plays(now, which: which, howWell: nil, from: at)
    }

    // What lies there, in a hand.

    private mutating func take(_ id: EntityID, _ now: Second) -> [Request] {
        guard held == nil, let k = things.firstIndex(where: { $0.id == id }) else { return [] }; let goesOn = isPlaying; things[k].take(at: things[k].at); held = Held(id, at: things[k].at, world.follow); thumb.loose = nil; thumb.lands = nil; thumb.waits = 0; thumb.rests = 0; feelings.append(.taken); handOpen = false
        // In a game it is only the next throw. Else it is in a hand from now on, and nobody else can use it.
        return goesOn ? [] : [.lifts(id, from: seen.things.first { $0.id == id }?.heldBy.flatMap { $0 == MorrowCore.Seen.caretaker ? nil : $0 }, at: now, spot: Spot(things[k].at.x, things[k].at.z))]
    }
    /// It falls from there, or flies. Whoever can play is after it, and that is what life is asked for. Else it lies there as soon as it has come down (`asks`), because
    /// only then is there anything to notice.
    private mutating func letGo(_ way: SIMD2<Double>?, _ now: Second) -> [Request] {
        guard let h = held, let k = things.firstIndex(where: { $0.id == h.id }) else { held = nil; return [] }; held = nil; thumb.loose = (h.id, t, way != nil); things[k].drop(); let from = things[k].at
        guard let way else { things[k].speed *= 0.3; thumb.lands = isPlaying ? nil : h.id; return [] }
        let v = Held.thrown(way.x, way.y, far: h.far, world.eye); things[k].speed = v; guard canPlay else { thumb.lands = h.id; return [] }
        // How well: toward somebody, and neither too short nor over their head.
        let high = max(0, from.y - world.place.land.y(from.x, from.z)), time = (v.y + (v.y * v.y + 18 * high).squareRoot()) / 9, land = from + V3(v.x, 0, v.z) * (time * 1.3), d = length(V3(land.x - at.x, 0, land.z - at.z)); return plays(now, which: h.id, howWell: clamp(1.15 - abs(d - 1.6) / 3), from: from)
    }
    /// Whoever it is has it in their mouth; or it lies there, and nobody has it: for tests.
    var thingIsHeld: Bool { ball.map { things[$0].held } ?? false }
    var thingLies: Bool { ball.map { !things[$0].held && things[$0].finger == nil && length(things[$0].speed) < 0.1 } ?? false }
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
    /// What they look at, because a hand has it, or had it just now.
    private var watched: V3? { guard beside == nil, let id = held?.id ?? thumb.loose.flatMap({ t - $0.at < 3 ? $0.id : nil }) else { return nil }; return things.first { $0.id == id }?.at }
    /// The thing goes with the finger, whoever can play is in it, and a ball that nobody has touched for long moves once by itself.
    private mutating func carry(_ dt: Double) {
        if let f = finger, var h = held, let k = things.firstIndex(where: { $0.id == h.id }) { h.step(dt, f, world.follow, world.place.land, beside: (figure?.tall ?? 1) < 0.6 ? at : nil, water: world.water(h.at.x, h.at.z), r: things[k].size); held = h; things[k].move(to: h.at) }
        let game = beside == nil && canPlay && !isPlaying && (held.map { $0.id == ballId && $0.age > 0.35 } ?? thumb.loose.map { $0.thrown && $0.id == ballId && t - $0.at < 2.5 } ?? false); if game != inPlay { thumb.inPlay = game; if !actors.isEmpty, !isPlaying { begin(0) } }
        guard let k = ball else { return }; let lies = things[k].finger == nil && !things[k].held && length(things[k].speed) < 0.05; thumb.waits = lies && isPlaying ? thumb.waits + dt : 0; thumb.rests = lies && !isPlaying ? thumb.rests + dt : 0
        // Where nobody sees it any more it isn't lost: the wind brings it in from the edge of the picture, to right before them.
        if thumb.rests + thumb.waits > 9, let f = figure, !f.going { let p = world.follow.seen(things[k].at); if p.far < 0.5 || p.x < -0.06 || p.x > 1.06 || p.y > 1.03 {
            let to = level(at), e = world.eye.right, side = p.x > 0.5 ? 1.0 : -1, q = world.follow.seen(V3(to.x, at.y, to.z)), half = q.far * world.eye.half * world.eye.aspect, far = half * (1.15 - side * (q.x * 2 - 1)) + 0.3, v = V3(e.x, 0, e.z) * side
            let b = V3(to.x + v.x * far, 0, to.z + v.z * far); things[k].at = V3(b.x, world.place.land.y(b.x, b.z) + Self.ballSize + 0.1, b.z); things[k].speed = v * (-1.45 * far); thumb.rests = 0; thumb.waits = 0; return
        } }
        if thumb.rests > 20, world.calm == false { thumb.rests = 0; let e = world.eye.right; things[k].speed = V3(e.x, 0, e.z) * (Int(t) % 2 == 0 ? 0.4 : -0.4) }
    }
    // In parts, so that a step doesn't need much room at once: threads beside the main one have little.

    /// What nobody holds falls, rolls and lies.
    private mutating func fall(_ dt: Double) { let air = world.wind.at(at.x, at.z), was = ball.map { things[$0].speed.y } ?? 0; Stuff.step(&things, dt, t, wind: [air.x, air.z], bodies: crowd.flatMap(\.balls), shore); blow(dt); land(was) }
    /// The ball presses down what grows below it, unless it is in the air.
    private func weigh(_ c: inout Cast) { guard let k = ball, beside?.hidesBall != true else { return }; let p = things[k].at, high = p.y - world.place.land.y(p.x, p.z); if high < 0.5 { c.push = c.push.prefix(Wind.pushers - 1) + [SIMD4(p.x, p.y, p.z, Self.ballSize * 1.4)] }; if high < Self.ballSize * 1.5 { c.press.append((p.x, p.z, 0.24)) } }
    /// As long as a finger has something the view rests, and the shadow map reaches as far as that.
    private mutating func watch(_ c: inout Cast, _ dt: Double) { guard let f = finger, var h = held else { return }; h.look(dt, &c, f, world.eye); held = h; c.reach = min(6, max(c.reach, length(h.at - c.focus) + 0.5)) }
    /// The ball has come down. was: how fast it rose before.
    private mutating func land(_ was: Double) { guard let k = ball, was < -0.9, things[k].speed.y >= 0, things[k].finger == nil, !things[k].held else { return }; let hard = clamp((-was - 0.6) / 4); let p = things[k].at; if let w = world.water(p.x, p.z), world.place.land.y(p.x, p.z) < w - 0.05 { world.ring(p.x, p.z, 1.4) }; eggs.add(EggNote(kind: .thud, loud: 0.25 + 0.75 * hard, high: 1, felt: false)); if let l = thumb.loose, t - l.at < 5 { feelings.append(.bounced(hard)) } }
    /// What there is to ask of life without anybody having done something just now: the ball lies there, and nobody throws it any more.
    /// And something that was let go of has come down: now it lies there.
    public mutating func asks(now: Second) -> [Request] {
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
        l += hungry ? [.fruit, .cheese] : [.fruit]; if thing("Ball") != nil { l.append(.ball) }; if thing("Blanket") != nil { l.append(.blanket) }; if thing("Brush") != nil { l.append(.brush) }
        var once: [Gift] = []; for g in l where !once.contains(g) { once.append(g) }
        return Array(once.prefix(4))
    }
    /// The words at the bottom edge. all: every one there is, for whoever can't or doesn't want to use gestures.
    public func offers(all: Bool = false) -> [Word] {
        let look: [Word] = all ? [.left, .right, .nearer, .farther] : []
        switch chapter {
        case .egg: return [touched ? .letGo : .hold] + look
        case .ripe: return [.knock] + look
        case .hatching, .empty: return look
        case .there: return [.nameIt] + look
        case .gone: return [.days, .leave]
        case .living, .old, .evening: break
        }
        if handOpen { return hand.map { .gift($0) } + [.back] }
        let name: [Word] = who?.name == nil ? [.nameIt] : []
        if all { return [.call, touched ? .letGo : .touch, .hand, .praise, .give, .country] + name + look }
        if case .evening = chapter { return [touched ? .letGo : .touch] }
        let here = touched || (t < near && figure?.going != true)
        if !name.isEmpty { return [.call, .give] + name }
        if here { return [touched ? .letGo : .touch, t - pleased < 20 ? .praise : .hand, .give] }
        return [.call, .give, .country]
    }
    /// What is said in the sky: the name, if it begins with one, what is said of it, something smaller under that, and at a goodbye what is said below.
    public struct Line: Sendable, Equatable { public var name = "", says = "", small = "", after: [String] = [], long = false; public init() {}; public init(name: String = "", says: String, small: String = "", after: [String] = [], long: Bool = false) { self.name = name; self.says = says; self.small = small; self.after = after; self.long = long } }
    public var line: Line {
        let p = Pages.words; func two(_ k: String, _ n: String = "") -> Line { Line(says: p.one(k, n), small: p[k].count > 1 ? p[k][1] : "") }
        let b = who, n = b?.name ?? p.one("nobody")
        switch chapter {
        case .egg(let e): guard e == .found else { return two("egg." + e.rawValue) }; let l = kept.parted.isEmpty ? beginning.found : beginning.next; return Line(says: l[0], small: l[1])
        case .ripe(let k): return two(k > 0 ? "egg.back" : "egg.knocks")
        case .hatching(let s): return s < Chapter.falls ? two("egg.cracks") : Line()
        case .there: return two("egg.out")
        case .old: if b?.signs.allSatisfy({ $0 == "WarningSign_Fading" }) == true { return two("old.near", n) }
        case .evening: return two("old.evening", n)
        case .gone: let g = p.goodbye(b!); return Line(says: g.says, small: g.small, after: b!.death?.illness == nil ? beginning.stays : g.after, long: true)
        case .empty: return Line()
        case .living: break
        }
        guard let b else { return Line() }
        if let s = Words.first.first(where: b.signs.contains), p.has("help." + s) { let h = p["help." + s]; return Line(name: n, says: h[0] + ".", small: h[1]) }
        return Line(name: n, says: words.line(b, of: b.line, country: world.place.country.id, outcome: seen.outcomes.last.flatMap { seen.now - $0.at < 7 ? $0 : nil }, said: listening ? said?.act : nil, news: world.news) + ".", small: p.age(b, now: seen.now).components(separatedBy: ". ")[0])
    }
}

private extension String {
    /// The same number for the same word, in every run.
    var hashed: Int { utf8.reduce(7) { ($0 &* 31 &+ Int($1)) & 0xffff } }
}
