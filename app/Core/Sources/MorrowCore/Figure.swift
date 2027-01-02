// The one place where a being becomes a drawing. Life says what somebody looks like (`Form`), that is grown into a body beside the main thread
// (`Outer`), and a `Figure` is that body alive: it walks, stands, feels and shows it. `Encounter` says where it goes, what life says it is doing, with
// what and with whom; how that looks only app/Beasts knows. What there is to be drawn of it is its `parts`.
import Foundation
import MorrowBeasts

/// What somebody looks like at one second of its life: what of a genome and a life a body is grown from. An egg has the looks of who is in it.
public struct Form: Sendable, Equatable {
    private enum Of: Sendable, Equatable { case life(Likeness), drawn(MorrowBeasts.Body) }
    private let of: Of
    /// Days since it hatched, or nil for an egg, and how ripe that is.
    public let day: Double?, ripe: Double
    /// As life has it, by the ontology's own components.
    public init(_ c: Components, at second: Double) { let l = c.likeness(at: second); of = .life(l); day = l.day; ripe = l.ripe }
    /// Somebody from elsewhere, as their own phone shows them.
    public init(_ l: Likeness) { of = .life(l); day = l.day; ripe = l.ripe }
    /// One of the 42 that were drawn for the web version, for whoever only stands in (MorrowStandIn).
    public init?(drawn id: String, day: Double?, ripe: Double = 1) { guard let b = MorrowBeasts.Body.samples.first(where: { $0.id == id }) else { return nil }; of = .drawn(b); self.day = day; self.ripe = ripe }
    fileprivate func grown(_ detail: Double) -> Grown { switch of { case .life(let l): Grown(l, detail: detail); case .drawn(let b): Grown(b, day: day, detail: detail) } }
    fileprivate var egg: Egg { switch of { case .life(let l): Egg(l); case .drawn(let b): Egg(b, ripe: ripe) } }
}

/// A body that has been grown, and everything about it that stays as it is. Takes some hundredths of a second, so make it beside the main thread.
/// Whoever draws it keeps what it has put into memory by which one it is.
public final class Outer: Sendable {
    public let form: Form, egg: Egg
    /// Nil as long as there is only an egg.
    public let grown: Grown?
    /// Fewer triangles, for company.
    public let few: Bool
    /// The egg whole, and if it is still to open, in its three pieces.
    public let shell: ShellMesh, pieces: (left: ShellMesh, right: ShellMesh, cap: ShellMesh)?
    /// Places on its skin, moved by its bones: those that reach farthest, its feet, and where on its back a bird would sit.
    fileprivate let ends: [Dot], feet: [Dot], perch: Dot?, headBone: Int
    /// How high the highest of it is as it stands.
    fileprivate let high: Double
    /// Where it touches the ground when it sleeps, from its place and as it faces: x, z and how broad. Only of somebody who has died.
    fileprivate let lay: [SIMD3<Double>]

    /// hatches: it is still to come out of its egg, before somebody's eyes. lies: it has died, and flowers stand where it lay.
    public init(_ f: Form, few: Bool = false, hatches: Bool = false, lies: Bool = false) {
        form = f; self.few = few; egg = f.egg; grown = f.day == nil ? nil : f.grown(few ? 0.5 : 1); shell = ShellMesh(egg); pieces = hatches ? ShellMesh.pieces(egg) : nil
        guard let g = grown else { ends = []; feet = []; perch = nil; lay = []; headBone = 0; high = 0; return }; headBone = g.headBone
        let all = g.solid.corners + (g.clear?.corners ?? []), middle = all.reduce(SIMD3<Float>.zero) { $0 + Dot.rest($1) } / Float(max(1, all.count)); func far(_ c: Corner) -> Float { let d = Dot.rest(c) - middle; return (d * d).sum() }; high = Double(all.map(\.y).max() ?? 0)
        // Of each bone the corner that is farthest out: wherever all of it goes, it ends at one of these.
        var out: [UInt16: Corner] = [:], low: [Double: Corner] = [:], back: Corner?
        for c in all where c.weights.x >= 0.5 {
            if out[c.bones.x].map({ far($0) < far(c) }) ?? true { out[c.bones.x] = c }
            let what = g.pieces[Int(c.piece)].what; if what >= 3, low[what].map({ $0.y > c.y }) ?? true { low[what] = c }
            if what == 1.5, c.head < 0.1, abs(c.x) < Float(g.broad * 0.3), back.map({ $0.y < c.y }) ?? true { back = c }
        }
        ends = out.sorted { $0.key < $1.key }.map { Dot($0.value) }; feet = low.sorted { $0.key < $1.key }.map { Dot($0.value) }; perch = back.map(Dot.init)
        guard lies else { lay = []; return }
        let flat = Ground { _, _ in 0 }; var b = Beast(g, flat); for i in 1...150 { b.step(1 / 30, Double(i) / 30, Now(.nap, age: Double(i) / 30), flat) }
        let wide = max(0.1, g.broad * 1.1); lay = ends.map { $0.at(b.seen.bones) }.filter { $0.y < g.broad * 2.2 }.map { SIMD3($0.x, $0.z, wide) }
    }
    /// Its colors, in the light and out of it, the first one the most of it: for shells on a page.
    public var colors: [(lit: Tint, dim: Tint)] { [(Tint(light: egg.shell.lit), Tint(light: egg.shell.dim)), (Tint(light: egg.shell.blot), Tint(light: egg.shell.blotDim))] }
    /// Smaller flowers for somebody small.
    fileprivate var flowers: Double { grown.map(FlowerMesh.high) ?? 0.45 }

    /// A corner of its skin.
    fileprivate struct Dot: Sendable {
        let p: SIMD4<Float>, w: SIMD4<Float>, b: SIMD4<UInt16>
        init(_ c: Corner) { let r = Self.rest(c); p = SIMD4(r.x, r.y, r.z, 1); w = c.weights; b = c.bones }
        static func rest(_ c: Corner) -> SIMD3<Float> { SIMD3(c.x, c.y, c.z) }
        func at(_ bones: [Rows]) -> V3 { var o = SIMD3<Float>.zero; for i in 0..<4 where w[i] > 0 { let r = bones[Int(b[i])]; o += SIMD3((r.x * p).sum(), (r.y * p).sum(), (r.z * p).sum()) * w[i] }; return V3(Double(o.x), Double(o.y), Double(o.z)) }
    }
}

private extension Tint {
    /// From light to what a screen wants.
    init(light c: SIMD4<Float>) { func s(_ x: Float) -> UInt32 { let x = Double(x), v = x <= 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055; return UInt32((clamp(v) * 255).rounded()) }; self.init("#" + String(0x1000000 | s(c.x) << 16 | s(c.y) << 8 | s(c.z), radix: 16).dropFirst()) }
}

/// What somebody shows in this picture: what life says of them, and what is going on round them.
struct Showing {
    var being: Being, now: Double
    /// For how long it has been doing that where it is done. Nil: it is on its way there, and nothing of it is to be seen yet.
    var since: Double?
    /// What they look at, or nil, and the wind where they stand.
    var see: V3?, wind = SIMD2<Double>.zero
    /// A hand is on them. They have just been spoken to. Nobody has seen them come out of their egg yet; if they are coming out, for so many seconds.
    /// palm: where on them that hand is, also before anybody knows whether it stays.
    var touched = false, palm: V3?, listening = false, shut = false, breaking: Double?
    /// It has just got its name, for so many seconds now.
    var glad: Double?
    /// How high the water stands where half its shell goes, if that goes anywhere (Beginning.swift).
    var water: Double?
    /// Whom they do it with, and with which thing (`Stuff.id`).
    var other: Performance.Other?, thing: Int?
    /// From where one looks at them: who somebody is shows in how they stand before whoever plays, and in how they take a hand.
    var you: V3?, stays = false
    /// How much it would like to eat by the rules of its life, for food in a hand: 0 is not at all. And whether it has a blanket on, as far as life has said.
    var hungry: Double?, wrapped: Bool?
    /// The place that belongs to it, such as the water, and where a hand is that is on them or holds something out.
    var spot: V3?, hand: V3?
    /// It is asked, and won't.
    var declined = false
    /// It is acted out (DRAWING.md). Otherwise it is only shown where they stand.
    var acts = true
    /// What they are to do while somebody is on a visit.
    var cue: Beside.Cue?
    /// What they have to walk round: x, z, how wide.
    var blocks: [V3] = []
    /// Who stands there, too, from one end to the other.
    var beside: [V3] = []
    /// Their bodies, as balls, if they are near.
    var near: [SIMD4<Double>] = []
}

public struct Figure: Sendable {
    /// What there is to be drawn.
    public enum Part: Sendable { case body(Outer, MorrowBeasts.Seen), stone(Outer, MorrowBeasts.Seen), shell(Outer, Hatching.Part, EggRows), flowers(Outer, Flowers) }
    /// The flowers where somebody lay. They are made once, and stay.
    public final class Flowers: Sendable { public let mesh: FlowerMesh; init(_ m: FlowerMesh) { mesh = m } }

    public private(set) var outer: Outer
    /// In lists of one, and of none as long as there is only an egg: they are large, and so they are passed on without being copied. Threads beside the main
    /// one have little room for what isn't in a list.
    private var alive: [Beast] = [], eggs: [LiveEgg], opens: [Hatching] = []
    private var beast: Beast? { _read { yield alive.first } }
    private var flowers: Flowers?, lost = false, t = 0.0, turning = false
    private let ground: Ground, land: Land, country: String
    /// Where it stands, which way it faces, and how fast it is.
    public private(set) var at = V3.zero
    public private(set) var heading = 0.0
    public var speed: Double { out ? beast?.speed ?? 0 : 0 }
    /// Its egg, as long as it is in there and nothing has broken (Eggs.swift).
    var egg: LiveEgg? { _read { yield holdsEgg ? eggs[0] : nil } }
    /// Whether there is one: whoever only wants to know that needs no copy of it.
    var holdsEgg: Bool { !(out || lost || flowers != nil || !opens.isEmpty) }
    mutating func onEgg(_ what: (inout LiveEgg) -> Void) { if holdsEgg { what(&eggs[0]) } }
    /// Whoever is in there has a body, and their shell is cut: it can open.
    var canOpen: Bool { outer.grown != nil && outer.pieces != nil }
    /// On its way somewhere.
    public var going: Bool { out && !turning && beast?.going == true }
    /// How far it reaches now, as it stands or lies: ahead of its place and behind it, to its right and its left, and up.
    public private(set) var front = 0.3, behind = -0.3, right = 0.3, left = -0.3, tall = 0.5
    /// It is out of its egg, and alive.
    public private(set) var out = false
    /// Where a foot has come down in this step.
    private(set) var steps: [V3] = []
    /// What has come out of its mouth in this step, and what its voice is made of.
    private(set) var said: [Heard] = []
    var throat: Throat? { outer.grown?.throat }

    init(_ o: Outer, _ x: Double, _ z: Double, heading: Double, in world: World) {
        out = o.grown != nil && o.pieces == nil && o.lay.isEmpty; let l = world.place.land, under = world.underfoot; var g = Ground { under($0, $1) }; if let w = world.place.water ?? world.place.setting?.mirror { g.water = { _, _ in w } }; outer = o; land = l; country = world.place.country.id; ground = g; eggs = [LiveEgg(o.egg)]; if let b = o.grown { alive = [Beast(b, g)] }; put(x, z, heading: heading)
    }
    /// Here, from one moment to the next.
    mutating func put(_ x: Double, _ z: Double, heading h: Double) { at = V3(x, ground.y(x, z), z); heading = h; turning = false; eggs[0].put(x, z, heading: h, ground); if !alive.isEmpty { alive[0].put(x, z, heading: h, ground) }; measure() }
    /// It has grown, or has come to light: it goes on where it is, in its new body.
    mutating func become(_ o: Outer) {
        outer = o; eggs[0].become(o.egg, heading: heading, ground); guard let g = o.grown else { alive = []; return }
        if alive.isEmpty { alive = [Beast(g, ground)]; alive[0].put(at.x, at.z, heading: heading, ground) } else { alive[0].become(g, ground) }
    }
    /// Goes there. quick: it runs. face: which way to look then.
    mutating func go(_ x: Double, _ z: Double, quick: Bool, near: Double, face: Double?) { go(x, z, speed: quick ? 1.9 : 0.85, near: near, face: face) }
    mutating func go(_ x: Double, _ z: Double, speed: Double, near: Double, face: Double?) { turning = false; if !alive.isEmpty { alive[0].go(x, z, speed: speed, near: near, face: face) } }
    mutating func stop() { turning = false; if !alive.isEmpty { alive[0].stop() } }
    /// Turns that way where it stands.
    mutating func turn(_ h: Double) { guard !turning, !going, abs(atan2(sin(h - heading), cos(h - heading))) > 0.3, !alive.isEmpty else { return }; turning = true; alive[0].go(at.x, at.z, speed: 0.5, near: 1, face: h) }
    /// Aside, without a step of its own: its feet follow.
    mutating func shifts(_ d: V3) { if out { alive[0].shifts(d) } }
    /// How far it would have to go aside so that nothing hard of it is in somebody else.
    func apart(from o: Figure) -> V3 { guard out, o.out, let a = beast, let b = o.beast else { return .zero }; return Beast.apart(a, b) }
    /// How far before it its nose comes to the ground.
    public var reach: Double { beast?.reach ?? 0.6 }
    /// How much room it needs to each side.
    public var room: Double { out ? beast?.room ?? 0.3 : 0.25 }
    /// The ground that it stands on, from one end to the other: x, z, and how far round that.
    var stands: [V3] { let n = max(1, Int(((front - behind) / max(0.2, room)).rounded(.up))); return (0...n).map { k in let d = mix(behind + room * 0.5, front - room * 0.5, Double(k) / Double(n)); return V3(at.x + sin(heading) * d, at.z + cos(heading) * d, room) } }
    /// The same for its trunk alone: its nose and its tail go over things.
    var trunk: [V3] { let a = behind * 0.55, b = front * 0.5, n = max(1, Int(((b - a) / max(0.2, room)).rounded(.up))); return (0...n).map { k in let d = mix(a, b, Double(k) / Double(n)); return V3(at.x + sin(heading) * d, at.z + cos(heading) * d, room * 0.8) } }
    public var head: V3 { out ? beast?.head ?? at : at + V3(0, tall * 0.7, 0) }
    /// From the middle of its head to its edge.
    var headSize: Double { beast.map { Double($0.seen.head.w) } ?? tall * 0.3 }

    private var begun = false
    /// things: what it does something with may be moved by it. Who holds a thing says where that is.
    mutating func step(_ dt: Double, _ s: Showing, _ things: inout [Stuff]) {
        t += dt; steps = []; said = []; let b = s.being
        // Flowers come up for whoever has lived a whole life. For whoever died too early there is no comfort that isn't true.
        if let d = b.death { out = false; lost = d.illness != nil; if !lost, flowers == nil, !alive.isEmpty { flowers = Flowers(bloom()) }; measure(); return }
        var f = Components(); f.states = b.states; f.signs = Set(b.signs); f.traits = b.traits
        out = b.hatched != nil && !alive.isEmpty && (!s.shut || (s.breaking ?? 0) >= Chapter.falls)
        if s.breaking != nil, opens.isEmpty, let e = s.see { opens = [Hatching(eggs[0], toward: e, goes: goes)] }
        if !opens.isEmpty {
            opens[0].waits = (s.breaking ?? 99) < Chapter.falls; let was = opens[0].moment == .cracks, h = opens[0]; var head: (bone: Rows, middle: SIMD4<Float>)?; if out, let g = outer.grown, !alive[0].seen.bones.isEmpty { head = (alive[0].seen.bones[outer.headBone], g.look.head) }
            opens[0].step(dt, head: head, ground, water: s.water); if was, opens[0].moment != .cracks, !alive.isEmpty { alive[0].put(h.at.x, h.at.z, heading: h.heading, ground) }
        }
        guard out else {
            if opens.isEmpty { eggs[0].step(dt, shivering: f.feelings[.shivering], ground) }
            measure(); return
        }
        var n: Now
        if let y = opens.first?.young, s.shut { n = Now(y.doing, age: y.age, feel: [.curious: 1, .delight: y.joy], see: s.see, wind: s.wind) } else {
            // What it does is only to be seen where it does it. Until then it walks, and whoever does nothing stands there and looks, if there is something to look at.
            let doing = b.activity.flatMap { a in s.since.map { MorrowBeasts.Activity(a.action, from: s.now - $0, to: max(Double(a.ends), s.now), itself: a.doer == b.id) } }, acts = s.acts && doing != nil && Self.acts(b.activity!.action)
            n = acts ? Now(f, acting: doing, at: s.now, other: s.other, thing: s.thing, spot: s.spot, hand: s.hand, declined: s.declined, see: s.see, wind: s.wind, you: s.you) : Now(f, doing, at: s.now, see: s.see, nose: nose(s, things), wind: s.wind, you: s.you); n.palm = s.palm; n.stays = s.stays; n.hungry = s.hungry; if doing == nil, s.since != nil, s.listening { n.doing = .watch }; if s.listening { n.feel[.curious] = 1 }
            if let g = s.glad, !acts, !going { n.doing = .play; n.age = g; n.feel[.delight] = 1 }
        }
        if let c = s.cue { n.feel = n.feel.most(c.feel); if let d = c.doing { n.doing = going ? nil : d; n.age = c.age }; if let p = c.nose { n.nose = p } }; alive[0].outlook = s.cue?.outlook
        // Life knows what it has on and until when. Whoever had it on already as the game opened isn't seen putting it on.
        if !begun { begun = true; if let w = b.wrapped.first(where: { w in things.contains { $0.id == w.thing && $0.cloth != nil } }) { alive[0].wrap(in: w.thing, &things) } }; n.wrapped = s.wrapped
        n.blocks = s.blocks.map { Block(x: $0.x, z: $0.y, r: $0.z) }; n.beside = s.beside.map { Block(x: $0.x, z: $0.y, r: $0.z) }; n.near = s.near; alive[0].step(dt, t, n, ground, &things)
        let p = alive[0].at; at = V3(p.x, ground.y(p.x, p.z), p.z); heading = alive[0].heading; if turning, !alive[0].going { turning = false }; for case .step(let x, let y, let z) in alive[0].seen.heard { steps.append(V3(Double(x), Double(y), Double(z))) }; said = alive[0].seen.heard.filter { if case .step = $0 { false } else { $0 != .touch } }; measure()
    }
    /// Whoever wanders only walks, and where to is for the land to say.
    static func acts(_ action: String) -> Bool { action != "Action_Wander" }
    /// As somebody else sees it who does something with it.
    var other: Performance.Other { if out, let b = beast { return .init(b) }; return .init(at: at, head: at + V3(0, tall * 0.7, 0), heading: heading, large: tall, small: true) }
    /// How large a blanket is that fits it, from its middle to its edge.
    var blanket: Double? { out ? beast.map { max(0.2, $0.grown.blanket) } : nil }
    /// The blanket it has on.
    public var wears: Int? { out ? beast?.wears : nil }
    /// What of it cloth lies on and a ball runs into.
    var balls: [SIMD4<Double>] { out ? beast?.balls ?? [] : [] }
    /// And what nothing hard goes through.
    var tubes: [Tube] { out ? beast?.tubes ?? [] : [] }
    /// Where on it a finger is that points there from the eye, and how far that goes past it. finger: how broad that is there.
    func skin(_ eye: V3, _ ray: V3, finger: Double = 0) -> (at: V3, by: V3, misses: Double) { out ? beast?.skin(from: eye, along: ray, finger: finger) ?? (at, at, 9) : (at, at, 9) }
    /// What it acts out just now: for tests.
    var playing: String? { out ? beast?.acts : nil }
    /// A finger has tapped it there, and its body answers by itself. Where that was: nose, ear, tail.
    mutating func tapped(at p: V3) -> Touched? { guard out, !alive.isEmpty else { return nil }; if turning { stop() }; return alive[0].tapped(at: p) }
    /// What of it is at a place.
    func part(at p: V3) -> Touched? { out ? beast?.place(at: p) : nil }
    /// Where its ear is, or its tail, if it has one.
    func somewhere(_ w: Touched) -> V3? { out ? beast?.somewhere(w) : nil }
    /// From how far off it leaps at something, beside how far its nose reaches.
    var leaps: Double { max(0, (beast?.leapsFrom ?? 1.5) - reach) }
    /// Where its mouth is.
    var muzzle: V3 { out ? beast?.muzzle ?? head : head }
    /// How high its head is as it stands. A hand that gives something comes a little lower.
    var headHigh: Double { max(0.1, head.y - at.y) }
    /// Where its nose is to be: at what it eats, at whom it is with, or in the grass before it.
    private func nose(_ s: Showing, _ things: [Stuff]) -> V3? {
        if let o = s.other { return o.head }; if let t = s.thing, let o = things.first(where: { $0.id == t }) { return o.at }; if s.being.activity?.doer == Seen.caretaker { return nil }
        let x = at.x + sin(heading) * reach, z = at.z + cos(heading) * reach; return V3(x, land.y(x, z) + 0.03, z)
    }
    /// Where half its shell goes, if it opens where this country has its first egg.
    private var goes: SIMD2<Double>? { let b = Beginning.of(country); return abs(at.x - b.x) + abs(at.z - b.z) < 0.1 ? b.goes.map { SIMD2($0[0], $0[1]) } : nil }
    /// Flowers come up where it lay, or what there is in place of them in that country (Remains.swift).
    private func bloom() -> FlowerMesh { let c = cos(heading), s = sin(heading); return FlowerMesh(outer.egg, along: outer.lay.map { SIMD3(at.x + $0.x * c + $0.y * s, at.z - $0.x * s + $0.y * c, $0.z) }, high: outer.flowers, country: country, ground) }

    private mutating func measure() {
        if flowers != nil || lost { let l = outer.lay; front = l.map { $0.y + $0.z }.max() ?? 0.5; behind = l.map { $0.y - $0.z }.min() ?? -0.5; right = l.map { $0.x + $0.z }.max() ?? 0.5; left = l.map { $0.x - $0.z }.min() ?? -0.5; tall = 0.8 * outer.flowers; return }
        guard out, let b = beast, !b.seen.bones.isEmpty else { let h = Double(outer.egg.shell.high); front = h * 0.45; behind = -front; right = front; left = -front; tall = h; return }
        let c = cos(heading), s = sin(heading); var lo = SIMD2(9e9, 9e9), hi = -lo, h = 0.1
        for e in outer.ends { let p = e.at(b.seen.bones) - at, q = SIMD2(p.x * c - p.z * s, p.x * s + p.z * c); lo = pointwiseMin(lo, q); hi = pointwiseMax(hi, q); h = max(h, p.y) }
        front = hi.y; behind = lo.y; right = hi.x; left = lo.x; tall = h
    }

    /// While its shell breaks, and for a while after that: how far to each side the pieces lie.
    var litter: Double? { opens.first.flatMap { $0.age < 14 ? Double(outer.egg.shell.high) * 1.25 : nil } }
    /// Its middle, for a camera: as it is now, and not where it stands.
    var middle: V3 { let m = (front + behind) / 2, n = (right + left) / 2, c = cos(heading), s = sin(heading); return at + V3(s * m + c * n, tall * 0.5, c * m - s * n) }
    /// Half as wide as it is for somebody who looks along a line and has that at their right.
    func wide(_ r: V3) -> Double { let a = (front - behind) / 2 * (sin(heading) * r.x + cos(heading) * r.z), b = (right - left) / 2 * (cos(heading) * r.x - sin(heading) * r.z); return (a * a + b * b).squareRoot() }
    /// Where on its back a bird would sit.
    var back: V3 { guard out, let p = outer.perch, let b = beast, !b.seen.bones.isEmpty else { return at + V3(0, tall, 0) }; return p.at(b.seen.bones) }
    /// What of it moves plants aside: where, and how wide. Its body first, then its feet.
    var limbs: [SIMD4<Double>] {
        guard out, let b = beast, !b.seen.bones.isEmpty else { return [SIMD4(at.x, at.y + tall * 0.4, at.z, tall * 0.5)] }
        let m = b.seen.middle, wide = max(0.1, outer.grown!.broad); return [SIMD4(Double(m.x), Double(m.y), Double(m.z), wide * 1.3)] + outer.feet.prefix(4).map { let p = $0.at(b.seen.bones); return SIMD4(p.x, p.y + 0.06, p.z, max(0.07, wide * 0.5)) }
    }
    /// Where it lies and presses down what grows there: x, z and how wide. Nil if it stands.
    var lies: V3? { if !out { return V3(at.x, at.z, Double(outer.egg.shell.high) * 0.6) }; guard let b = beast, b.seen.low > 0.4 || tall < outer.high * 0.62 else { return nil }; return V3(Double(b.seen.middle.x), Double(b.seen.middle.z), outer.grown!.broad * 1.6 + 0.1) }

    public var parts: [Part] {
        if lost { return [] }; if let f = flowers { return [.flowers(outer, f)] }
        var l: [Part] = opens.first.map { h in h.parts.map { .shell(outer, $0.part, $0.rows) } } ?? (out ? [] : eggs[0].parts.map { .shell(outer, $0.part, $0.rows) })
        if out, let b = beast, !b.seen.bones.isEmpty { l.append(.body(outer, b.seen)) }; return l
    }

    /// Somebody by themselves on flat ground, for a picture on a page: as they are on an ordinary day, or asleep.
    public static func alone(_ o: Outer, asleep: Bool = false) -> Part {
        let flat = Ground { _, _ in 0 }; guard let g = o.grown else { var e = o.egg; e.put(0, 0, flat); return .shell(o, .whole, EggRows(e, crack: 0)) }
        var b = Beast(g, flat); for i in 1...(asleep ? 150 : 90) { b.step(1 / 60 * (asleep ? 2 : 1), Double(i) / 60, asleep ? Now(.nap, age: Double(i) / 30) : Now(.watch), flat) }; return .body(o, b.seen)
    }
}
