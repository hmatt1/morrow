// The game in the middle: components come in from life (`Seen`), and are turned into who stands where and how; deeds come in from hands, and go
// out as requests. What it makes up is only how things look: which way it walks, where the ball rolls. It never decides what somebody does. What a
// body is only its `Figure` knows.
import Foundation

/// What a hand feels, if the phone can say so.
public enum Felt: Sendable, Equatable { case touched, stroked, called, answered, knocked }

public struct Encounter: Sendable {
    public typealias Maker = @Sendable (Being) -> any Figure
    public var world: World
    public private(set) var seen = Seen(now: 0)
    /// Whoever is looked at, as they are drawn. See Figure.swift.
    public private(set) var figure: any Figure
    private let words: Words, make: Maker
    private var telling: Telling, drawn: EntityID?, goal: Goal?, doing: EntityID?, chance = Chance(31), t = 0.0, still = 0.0
    /// Where the place lay to which it went last.
    private var lay = V3.zero
    private struct Goal: Sendable { var x, z: Double, near: Double, run: Bool, face: Double? }
    /// The ball, as light as in the web version.
    private var ball: V3, rolls = V3.zero, turn = Turn()
    private static let ballSize = 0.16
    /// What was asked last and when, where a finger called to, whether a hand is on it, how long it stays near, and when it last did something for us.
    private var said: (act: Act, at: Double)?, calledTo: Spot?, touched = false, near = 0.0, pleased = -99.0, given: (kind: String, at: Double)?
    /// Until the next sip, how far a hand has stroked since it was last felt, and what there is to be felt.
    private var sip = 0.5, stroked = 0.0, feelings: [Felt] = [], aside = 0.0, warmth = 0.0
    /// Somebody of the same shape who only does what has been done, where there is an echo one can see.
    public private(set) var echo: Echo?
    public private(set) var handOpen = false

    public init(_ world: World, _ seen: Seen, kept: Kept = Kept(), words: Words = .all, figure make: @escaping Maker = { StandInFigure($0) }) {
        self.world = world; self.words = words; self.make = make; telling = Telling(kept)
        let s = world.place.spots["PlaceKind_Clearing"]!, b = world.free(s.x - 1.5, s.z + 0.9, Self.ballSize); ball = V3(b.x, world.place.land.y(b.x, b.z) + Self.ballSize, b.z)
        figure = make(seen.beings.first ?? Being(id: 0, name: nil, stage: "", hatched: nil, place: "")); figure.put(s.x, s.z, heading: 0.6, world.place.land); drawn = seen.beings.first?.id; self.seen = seen; resume(); begin()
    }
    /// What is left of the last time the country's word was said, after nobody has looked for a while.
    private mutating func resume() { if let s = kept.said[world.place.country.id] { world.resume(after: Double(seen.now - s)) } }

    /// Whoever this is about: the first of whom nobody has taken leave.
    public var who: Being? { seen.beings.first { !telling.kept.parted.contains($0.id) } }
    public var kept: Kept { telling.kept }
    private var at: V3 { figure.at }
    private var asleep: Bool { who?.activity?.action == "Action_Sleep" || who?.death != nil }
    private func thing(_ kind: String) -> Thing? { seen.things.first { $0.kind == "ThingKind_" + kind } }
    private var blanketHangs: Bool { world.place.line != nil && thing("Blanket").map { $0.heldBy == nil && $0.place == "PlaceKind_Den" } == true }
    /// It comes because it was called.
    private static let comes = ["Action_RunToMeet", "Action_ComeWhenCalled"]
    /// What the sky shows of how it feels (wild/countries/wind/index.js).
    private var mood: Mood {
        guard let b = who, b.hatched != nil, b.death == nil else { return Mood() }
        func s(_ n: String) -> Double { b.states["State_" + n] ?? 0 }
        var m = Mood(); m.fear = b.signs.contains("WarningSign_Cowering") ? 1 : smooth(0.55, 0.9, s("Stress"))
        m.glad = max(smooth(0.35, 0.75, s("Delight")), (Self.comes + ["Action_PlayCatch", "Action_Tumble", "Action_GoWithTheWind"]).contains(b.activity?.action ?? "") ? 1 : 0)
        m.low = b.signs.contains { $0 != "WarningSign_Cowering" && $0 != "WarningSign_Sneezing" } ? 1 : max(s("Longing"), s("Sulking"), s("Hunger")); return m
    }
    /// Towards us.
    private var us: Double { let e = world.eye.at - at; return atan2(e.x, e.z) }
    /// An egg, a hatching, a goodbye, or an ordinary day.
    public var chapter: Chapter { var l = telling; return l.chapter(who, touched: touched) }

    // Life says.

    public mutating func tell(_ s: Seen) {
        let was = who, before = seen.now; seen = s; if s.now - before > 30 { resume() }
        if let o = s.outcomes.last, o.end == .completed, s.now - o.at < 2, Self.comes.contains(o.action) || o.action == "Action_Tumble" || o.action == "Action_PlayCatch" { pleased = t }
        if let a = who?.activity, a.answers != nil, a.id != doing { feelings.append(.answered) }
        if who?.id != drawn { renew() } else if who?.activity?.id != doing || who?.place != was?.place || (who?.hatched == nil) != (was?.hatched == nil) { begin() }
    }
    /// Somebody else is there now.
    private mutating func renew() {
        echo = nil; drawn = who?.id; touched = false; near = 0; goal = nil; if let b = who { let p = figure.at, h = figure.heading; figure = make(b); figure.put(p.x, p.z, heading: h, world.place.land) }; begin()
    }
    /// It has begun something else: where does one go for that, in this country?
    private mutating func begin() {
        _ = telling.chapter(who, touched: false)
        let b = who, a = b?.activity; doing = a?.id; still = 0; if b?.hatched == nil || b?.death != nil { goal = nil; figure.stop(); return }
        func round(_ far: Double, _ place: Place.Corner) -> Goal { let a = chance.next(0, 6.283), d = far * chance.next(0.35, 1), q = world.free(place.x + cos(a) * d, place.z + sin(a) * d, 0.5); return Goal(x: q.x, z: q.z, near: 0.1, run: false, face: place.face) }
        let place = world.spot(b?.place ?? "") ?? world.spot("PlaceKind_Clearing")!; lay = V3(place.x, 0, place.z)
        switch a?.action {
        case nil, "Action_Tumble", "Action_Hop": goal = nil
        case "Action_RunToMeet", "Action_ComeWhenCalled":
            let d = V3(sin(us), 0, cos(us)) * 1.7, to = calledTo ?? Spot(at.x + d.x, at.z + d.z), q = world.free(to.x, to.z, 0.5); goal = Goal(x: q.x, z: q.z, near: 0.15, run: true, face: nil); near = t + 30
        case "Action_PlayCatch", "Action_Push": goal = Goal(x: ball.x, z: ball.z, near: 0.55, run: true, face: nil)
        case "Action_Eat", "Action_Investigate": goal = round(max(1.4, place.r), place)
        default: if a?.doer == Seen.caretaker { goal = nil; near = t + 30 } else { goal = round(place.r, place) }
        }
        calledTo = nil; send()
    }
    private mutating func send() { if let g = goal { figure.go(g.x, g.z, quick: g.run, near: g.near, face: g.face) } else { figure.stop() } }

    // A picture.

    /// Somebody has just been spoken to, and looks.
    private var listening: Bool { said.map { t - $0.at < 6 } ?? false }

    public mutating func step(_ dt: Double) {
        t += dt; telling.step(dt, who); let land = world.place.land, a = who?.activity?.action, was = at, egg = who?.hatched == nil, gone = who?.death != nil
        if a == "Action_PlayCatch" || a == "Action_Push", !egg, !gone {
            figure.go(ball.x, ball.z, quick: true, near: 0.55, face: nil)
            let dx = ball.x - at.x, dz = ball.z - at.z; if (dx * dx + dz * dz).squareRoot() < 0.62, rolls.x * rolls.x + rolls.z * rolls.z < 0.5 { rolls = V3(sin(figure.heading + 0.5) * 2.6, 2.2, cos(figure.heading + 0.5) * 2.6) }
        } else if !figure.going, !egg, !gone {
            // Whoever wanders stands for a moment where they have come to, and then goes on, for as long as life lets them.
            still += dt; if a == "Action_Wander" || a == "Action_Investigate" || a == "Action_Eat", still > (a == "Action_Wander" ? 1.6 : 5) { begin() }
            // Its place may have moved, as the warm stone does. Whoever sleeps stays where they are.
            if a == nil || a == "Action_Wander", !touched, let p = world.spot(who?.place ?? ""), length(V3(p.x, 0, p.z) - lay) > 0.5 { begin() }
            if Self.comes.contains(a ?? "") { figure.turn(us) } else if goal == nil, a != "Action_Sleep", touched || a != nil || listening { figure.turn(us + 0.35) }
        }
        if var b = who {
            if let s = telling.breaking, s < Chapter.seen || kept.awaited.contains(b.id) { b.activity = nil; b.stage = "Hatching \(s)" }
            let w = world.wind.at(at.x, at.z); var s = Showing(being: b, now: seen.now); s.wind = [w.x, w.z]; s.touched = touched; s.listening = listening; s.see = touched || listening || Self.comes.contains(a ?? "") ? world.eye.at : world.sight; figure.step(dt, s, in: world)
            if let e = world.echo, !egg, !gone { if echo == nil { echo = Echo(make(b), e, world.place.country, heading: .pi - figure.heading) }; echo!.step(dt, t, e, s, figure, afraid: mood.fear) } else { echo = nil }
        }
        roll(dt)
        // Where its nose or its feet touch the water, there are rings.
        let h = figure.heading, ahead = V3(sin(h), 0, cos(h)); sip -= dt
        if sip < 0 { sip = 0.46; if a == "Action_Paddle", !figure.going, still > 0.4 { world.ring(at.x + ahead.x * figure.front, at.z + ahead.z * figure.front, 1) } else if figure.speed > 0.2 { world.ring(at.x, at.z, 0.6) } }

        // The camera, and what the grass makes way for.
        let f = figure, low = egg || asleep; var c = Cast(); c.focus = at + V3(0, low ? 0.25 : 0.45, 0) + ahead * (low ? 0 : (f.front + f.behind) * 0.4); c.speed = f.speed; c.heading = h; c.wide = 0.5; c.reach = 1.9
        // So far off that all of it is in the picture, from its nose to its tail, however it stands.
        let e = world.eye, close = touched || (t < near && f.speed < 0.3), across = max(close ? 0 : 0.9, abs(ahead.x * e.right.x + ahead.z * e.right.z)), span = low ? 1 : (f.front - f.behind) * across + f.aside * 2 * (1 - across) + 0.5, need = span / (2 * e.half * e.aspect * 0.88)
        let side = world.spot(who?.place ?? "")?.side ?? world.place.side
        c.lens = egg ? .init(near: touched ? 2.5 : 2.8, pitch: 0.075, slack: 0.3, lead: 0, rise: 0.34, side: world.place.side) : .init(near: gone ? 5.4 : max(need, close ? 5.6 : asleep ? 6.4 : 7.4), pitch: close ? 0.055 : 0.07, slack: 0.52, lead: 0.38, rise: close ? 0.5 : 0.8, side: side)
        aside(dt, low: low); c.lens.aside = aside
        f.show(&c); if who == nil || gone { c.body = nil }; c.other = echo?.body
        c.mood = mood; c.tall = f.tall; c.back = f.back; c.nose = f.front; c.hangs = blanketHangs; c.doing = a; c.afraid = a == "Action_Hide" ? 1 : mood.fear
        if thing("Ball") != nil { c.props.append(.init(kind: "Ball", at: ball, turn: turn, size: Self.ballSize)) }
        if let g = given, let prop = held(g) { c.props.append(prop) }
        if !blanketHangs, let b = thing("Blanket"), b.heldBy == nil, let s = world.place.spots[b.place] { let x = s.x + 1.1, z = s.z + 0.8; c.props.append(.init(kind: b.kind, at: V3(x, land.y(x, z) + 0.02, z), turn: Turn(axis: V3(0, 1, 0), angle: 0.5), size: 0.36)) }
        let limbs = who == nil ? [] : f.limbs; c.push = limbs + [SIMD4(ball.x, ball.y, ball.z, Self.ballSize * 1.4)]
        c.press = [(ball.x, ball.z, 0.24)]
        if egg || gone { c.press.append((at.x, at.z, 0.5)) } else if asleep, f.speed < 0.1 { c.press.append((at.x, at.z, 0.42)) } else if length(at - was) > 1e-4, limbs.count > 1 { let l = limbs[Int(t * 5) % min(4, limbs.count)]; c.press.append((l.x, l.z, 0.14)) }
        let w = touched && egg ? 1.0 : 0; warmth = toward(warmth, w, 2, dt); world.step(dt, c)
    }
    /// Nobody is cut off at the edge of the picture, also not while they turn: the eye moves to the side until both ends are in it.
    private mutating func aside(_ dt: Double, low: Bool) {
        let h = figure.heading, ahead = V3(sin(h), 0, cos(h)), over = V3(cos(h), 0, -sin(h)), y = V3(0, figure.tall * 0.7, 0), head = at + ahead * (figure.front * 0.6) + y
        let p = (low ? [at] : [at + ahead * figure.front + y * 0.5, at + ahead * figure.behind + y, head + over * figure.aside, head - over * figure.aside]).map { world.follow.seen($0) }.filter { $0.far > 0.5 }
        guard let lo = p.map(\.x).min(), let hi = p.map(\.x).max(), let far = p.map(\.far).max() else { return }
        let off = hi - lo > 0.88 ? (hi + lo) / 2 - 0.5 : hi > 0.94 ? hi - 0.94 : lo < 0.06 ? lo - 0.06 : 0, e = world.eye, most = far * e.half * e.aspect
        aside = clamp(aside + off * 2 * most * min(1, dt * 4) - (off == 0 ? aside * min(1, dt * 0.25) : 0), -most, most)
    }
    /// It flies, bounces, rolls downhill, and the wind takes it.
    private mutating func roll(_ dt: Double) {
        let r = Self.ballSize, land = world.place.land, w = world.wind.at(ball.x, ball.z), g = (w.x * w.x + w.z * w.z).squareRoot() > 0.6 ? 3.5 : 0
        rolls.y -= 9 * dt; rolls.x += w.x * dt * g; rolls.z += w.z * dt * g; ball += rolls * dt
        let y = land.y(ball.x, ball.z) + r
        if ball.y < y {
            ball.y = y; rolls.y = rolls.y < -0.8 ? -rolls.y * 0.5 : 0; let n = land.normal(ball.x, ball.z), e = exp(-dt * 1.4)
            rolls.x = (rolls.x + n.x * 5 * dt) * e; rolls.z = (rolls.z + n.z * 5 * dt) * e
            if rolls.x * rolls.x + rolls.z * rolls.z < 0.04 { rolls.x *= 0.85; rolls.z *= 0.85 }
        }
        let q = world.free(ball.x, ball.z, r); ball.x = q.x; ball.z = q.z
        let home = world.place.spots["PlaceKind_Clearing"]!, dx = ball.x - home.x, dz = ball.z - home.z, d = (dx * dx + dz * dz).squareRoot(); if d > 9 { ball.x = home.x + dx / d * 9; ball.z = home.z + dz / d * 9; rolls.x *= -0.3; rolls.z *= -0.3 }
        let s = (rolls.x * rolls.x + rolls.z * rolls.z).squareRoot(); if s > 0.01 { turn = Turn(axis: V3(rolls.z / s, 0, -rolls.x / s), angle: s * dt / r) * turn }
    }
    /// What was given lies before it as long as that goes on, and gets less.
    private func held(_ g: (kind: String, at: Double)) -> Cast.Prop? {
        guard let a = who?.activity, a.doer == Seen.caretaker || t - g.at < 1.6, g.kind != "ThingKind_Ball" else { return nil }
        let far = 0.62, h = figure.heading, x = at.x + sin(h) * far, z = at.z + cos(h) * far, left = a.action == "Action_Feed" ? 1 - 0.75 * clamp((t - g.at) / 24) : 1
        if g.kind == "ThingKind_Blanket" { return .init(kind: g.kind, at: V3(x, world.place.land.y(x, z) + 0.02, z), turn: Turn(axis: V3(0, 1, 0), angle: h), size: 0.34) }
        return .init(kind: g.kind, at: V3(x, world.place.land.y(x, z) + 0.1 * left + 0.03, z), turn: Turn(axis: V3(0, 1, 0), angle: 1.2), size: 0.13 * left)
    }
    public mutating func picture(_ aspect: Double) -> Picture { world.picture(aspect) }
    /// How far down in the picture its feet are, 0..1 from the top.
    public var feet: Double { let q = world.follow.seen(at); return q.far > 0 ? clamp(q.y) : 0.7 }
    /// The light round a hand that holds an egg: where in the picture, and how much of it there is.
    public var glow: (x: Double, y: Double, much: Double)? { guard warmth > 0.01 else { return nil }; let q = world.follow.seen(at + V3(0, 0.3, 0)); return (q.x, q.y, warmth) }
    /// What there is to hear here now.
    public var heard: Bed.Air {
        let w = world.wind.at(at.x, at.z), g = (w.x * w.x + w.z * w.z).squareRoot(); var a = Bed.Air()
        a.wind = clamp(g, 0, 1.4); a.grass = clamp(figure.speed * 0.45) + (who?.activity?.action == "Action_Hop" ? 0.4 : 0); a.light = 1 - world.hour; return a
    }

    /// The same for the loudspeaker: where that is, and what goes on there.
    public var hears: Hearing { var h = Hearing(); h.place = Soundscape.place(world.place.country.id); h.air = heard; h.own = world.sounds; return h }

    /// A picture beside the life that goes on: how it looked then, doing that, from nearer. Without an action, the place alone. After it has been drawn,
    /// the world has to be told `shadeIsGone`.
    public func portrait(_ action: String?, place: String, hour: Double, aspect: Double, alone: Bool = false) -> Picture {
        var s = self; s.world.at(hour); s.world.fit(aspect); s.touched = false; s.said = nil; s.given = nil; s.near = -1; s.aside = 0; s.world.nearer(alone ? 0.9 : 0.62)
        guard var b = s.who else { return Picture() }
        b.place = place; b.activity = action.map { Activity(id: abs($0.hashed), action: $0, doer: b.id, began: seen.now, ends: seen.now + 99) }; b.signs = []; b.death = nil; b.hatched = b.hatched ?? 0; s.telling = Telling(Kept()); s.seen.beings = [b]
        s.chance = Chance(UInt32((action ?? place).hashed)); s.begin()
        if alone { // what there is to be seen of it: the blanket on its bough, the water and not its bank, and else the place itself
            let p = s.world.place.spots[place] ?? s.world.place.spots["PlaceKind_Clearing"]!; var x = p.x, z = p.z
            if place == "PlaceKind_Den", s.blanketHangs, let l = s.world.place.line { x = (l.0.x + l.1.x) / 2 + 0.2; z = l.0.z + 0.9 } else if s.world.place.water != nil, let f = p.face { x += sin(f) * 2.6; z += cos(f) * 2.6 }
            s.goal = nil; s.figure.put(x, z, heading: 0, s.world.place.land)
        } else if let g = s.goal { s.goal = nil; s.figure.put(g.x, g.z, heading: g.face ?? 0.9, s.world.place.land) } else { s.figure.put(s.at.x, s.at.z, heading: s.world.place.side + 0.45, s.world.place.land) }
        s.world.again(); for _ in 0..<60 { s.still = 0; s.step(1 / 30) }
        var p = s.world.picture(aspect); p.tracks = nil; p.shade = true; if alone { p.items.removeAll { $0.surface == .body } }; return p
    }

    /// Whether there is a picture of something that can be given, and the picture, with nothing round it.
    public func has(_ g: Gift) -> Bool { world.place.props[Self.prop(g)] != nil }
    private static func prop(_ g: Gift) -> String { g == .ball ? "Ball" : g.kind }
    public func cutout(_ g: Gift) -> Picture {
        var c = Cast(); let at = V3(0, 8, 0); c.props = [.init(kind: Self.prop(g), at: at, turn: Turn(axis: V3(0, 1, 0), angle: 0.35) * Turn(axis: V3(0, 0, 1), angle: g == .ball ? 0.35 : 0), size: 1)]
        return world.cutout(c, middle: at + V3(0, g == .blanket ? 0.25 : g == .fruit ? 0.12 : 0, 0), high: 2.7, yaw: 0.1, pitch: 0.2, aspect: 1)
    }
    /// Whoever is there, by themselves.
    public func cutout(aspect: Double) -> Picture {
        var f = make(who ?? Being(id: 0, name: nil, stage: "", hatched: 0, place: "")), c = Cast(); let h = world.place.side + 0.75; f.put(0, 0, heading: h, world.place.land); if var b = who { b.activity = nil; b.signs = []; b.death = nil; for _ in 0..<40 { f.step(1 / 20, Showing(being: b, now: seen.now, see: nil), in: world) } }; f.show(&c)
        let long = f.front - f.behind; return world.cutout(c, middle: f.at + V3(0, f.tall * 0.62, 0) + V3(sin(h), 0, cos(h)) * ((f.front + f.behind) * 0.5), high: max(f.tall * 1.7, long * 0.95 / aspect), yaw: 0, pitch: 0.1, aspect: aspect)
    }

    // Hands.

    /// What lies there in the picture, 0..1 from its left and its top. finger: how large a fingertip is, as a share of the picture's height.
    public func under(_ x: Double, _ y: Double, finger: Double = 0.026) -> Under {
        let f = world.follow, a = world.eye.aspect, low = asleep || who?.hatched == nil, me = f.seen(at + V3(0, low ? 0.25 : 0.5, 0)), b = f.seen(ball)
        func hits(_ p: (x: Double, y: Double, far: Double), _ size: Double) -> Bool { let r = max(finger, size / (p.far * world.eye.half * 2)), dx = (x - p.x) * a, dy = y - p.y; return p.far > 0 && dx * dx + dy * dy < r * r }
        if thing("Ball") != nil, hits(b, Self.ballSize * 1.3), b.far < me.far || !hits(me, 0.3) { return .ball }
        if who != nil, who?.death == nil, hits(me, 0.62) { return .somebody }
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
        case .part: if let me, who?.death != nil { telling.kept.parted.append(me); renew() }; return []
        default: break
        }
        // Nobody can be called who is still in there, or not here any more.
        switch chapter {
        case .gone, .empty, .hatching: return []
        case .ripe(let n):
            switch d { case .knock, .touch: telling.knocks = n + 1; feelings.append(.knocked); return []; default: return [] }
        case .egg:
            switch d {
            case .touch: if touched { return [] }; touched = true; feelings.append(.touched); return ask(.warmEgg)
            case .letGo: if !touched { return [] }; touched = false; return [.stop(.warmEgg, other: me, at: now, spot: here)]
            case .happen(let way): return happens(way, now)
            case .own(let n): return touched(n, now)
            default: return []
            }
        default: break
        }
        switch d {
        case .look, .nearer, .part, .knock: return []
        case .call(let s): said = (.call, t); feelings.append(.called); calledTo = s; handOpen = false; return ask(.call, at: s)
        case .touch: if touched { return [] }; touched = true; near = t + 30; stroked = 0; feelings.append(.touched); return ask(.cuddle)
        case .stroke(let far): stroked += far; if stroked > 52 { stroked = 0; feelings.append(.stroked) }; return []
        case .letGo: if !touched { return [] }; touched = false; return [.stop(.cuddle, other: me, at: now, spot: here)]
        case .raiseHand: said = (.raiseHand, t); return ask(.raiseHand)
        case .praise: said = (.praise, t); pleased = -99; return ask(.praise)
        case .give(.ball): return rolled(now, which: nil)
        case .rollBall: return rolled(now, which: thing("Ball")?.id)
        case .give(let g): handOpen = false; near = t + 30; if let k = g.given.kind { given = (k, t) }; return ask(g.given.act, thing: g.given.kind)
        case .throwBall(let x, let y): return thrown(x, y, now)
        case .happen(let way): return happens(way, now)
        case .own(let n): return touched(n, now)
        }
    }
    /// One of the country's own things has been touched. Only if that was its word, life hears of it.
    private mutating func touched(_ thing: Int, _ now: Second) -> [Request] {
        guard world.touch(thing) else { return [] }; handOpen = false; let own = world.place.country.word.act; said = (own, t); return [.act(own, other: who?.id, at: now, spot: Spot(at.x, at.z))]
    }
    private mutating func happens(_ way: Double?, _ now: Second) -> [Request] { handOpen = false; let own = world.place.country.word.act; said = (own, t); telling.kept.said[world.place.country.id] = now; world.happen(at: at, way: way); return [.act(own, other: who?.id, at: now, spot: Spot(at.x, at.z))] }
    /// What a hand has felt since this was last asked.
    public mutating func felt() -> [Felt] { defer { feelings = [] }; return feelings }
    /// It has a name now, or somebody will think of one later.
    public mutating func met() { if let b = who, b.hatched != nil { telling.met(b.id); near = t + 20 } }
    /// Gently, to right before its feet. which: the ball, if it was the ball that was touched.
    private mutating func rolled(_ now: Second, which: EntityID?) -> [Request] {
        handOpen = false; let e = V3(sin(us), 0, cos(us)); ball = at + e * 2.4 + V3(0, 0.5, 0); rolls = e * -2 + V3(cos(us), 0, -sin(us)) * 0.5
        given = ("ThingKind_Ball", t); return [.act(.playCatch, other: who?.id, thing: "ThingKind_Ball", which: which, at: now, spot: Spot(at.x, at.z))]
    }
    /// A flick, in heights of the screen a second. How well it was thrown: toward somebody and neither too short nor over their head.
    private mutating func thrown(_ x: Double, _ y: Double, _ now: Second) -> [Request] {
        let u = us, right = V3(cos(u), 0, -sin(u)), away = V3(-sin(u), 0, -cos(u)), k = clamp((x * x + y * y).squareRoot(), 0.25, 2.6)
        rolls = right * (x * 2.6) + away * (-y * 3.2) + V3(0, 1.6 + k * 1.3, 0)
        let time = (rolls.y + (rolls.y * rolls.y + 18 * 0.1).squareRoot()) / 9, land = ball + V3(rolls.x, 0, rolls.z) * (time * 1.5), d = length(V3(land.x - at.x, 0, land.z - at.z)), well = clamp(1.15 - abs(d - 1.6) / 3)
        given = ("ThingKind_Ball", t); return [.act(.playCatch, other: who?.id, thing: "ThingKind_Ball", which: thing("Ball")?.id, howWell: well, at: now, spot: Spot(ball.x, ball.z))]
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
        let here = touched || (t < near && !figure.going)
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
        case .egg(let e): return e == .found && !kept.parted.isEmpty ? two("next") : two("egg." + e.rawValue)
        case .ripe(let k): return two(k > 0 ? "egg.back" : "egg.knocks")
        case .hatching(let s): return s < Chapter.falls ? two("egg.cracks") : Line()
        case .there: return two("egg.out")
        case .old: if b?.signs.allSatisfy({ $0 == "WarningSign_Fading" }) == true { return two("old.near", n) }
        case .evening: return two("old.evening", n)
        case .gone: let g = p.goodbye(b!); return Line(says: g.says, small: g.small, after: g.after, long: true)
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
