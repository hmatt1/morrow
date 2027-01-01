// The game in the middle: components come in from life (`Seen`), and are turned into who stands where and how; deeds come in from hands, and go
// out as requests. What it makes up is only how things look: which way it walks, where the ball rolls. It never decides what somebody does.
import Foundation

/// What a hand feels, if the phone can say so.
public enum Felt: Sendable, Equatable { case touched, stroked, called, answered }

public struct Encounter: Sendable {
    public var world: World
    public private(set) var seen = Seen(now: 0)
    private let words: Words, body: StandInBody

    /// How it stands there. Poses are numbers of the body; `from` goes over into `to`.
    private var at: V3, heading = 0.6, speed = 0.0, way = 0.0, from = 0, to = 0, fade = 1.0, lid = 1.0, hop = 0.0, blink = 2.0, goal: Goal?, doing: EntityID?, chance = Chance(31), t = 0.0
    private struct Goal: Sendable { var x, z: Double, near: Double, run: Bool, face: Double? }
    /// The ball, as light as in the web version.
    private var ball: V3, rolls = V3.zero, turn = Turn()
    private static let ballSize = 0.16
    /// What was asked last and when, where a finger called to, whether a hand is on it, how long it stays near, and when it last did something for us.
    private var said: (act: Act, at: Double)?, calledTo: Spot?, touched = false, near = 0.0, pleased = -99.0, given: (kind: String, at: Double)?
    /// Until the next sip, how far a hand has stroked since it was last felt, and what there is to be felt.
    private var sip = 0.5, stroked = 0.0, feelings: [Felt] = []
    public private(set) var handOpen = false

    public init(_ world: World, _ seen: Seen, body: StandInBody = .pip, words: Words = .all) {
        self.world = world; self.words = words; self.body = body
        let s = world.place.spots["PlaceKind_Clearing"]!; at = V3(s.x, world.place.land.y(s.x, s.z), s.z)
        let b = world.free(s.x - 1.5, s.z + 0.9, Self.ballSize); ball = V3(b.x, world.place.land.y(b.x, b.z) + Self.ballSize, b.z)
        self.seen = seen; begin()
    }

    private var who: Being? { seen.beings.first }
    private var asleep: Bool { who?.activity?.action == "Action_Sleep" }
    private func thing(_ kind: String) -> Thing? { seen.things.first { $0.kind == "ThingKind_" + kind } }
    private var blanketHangs: Bool { world.place.line != nil && thing("Blanket").map { $0.heldBy == nil && $0.place == "PlaceKind_Den" } == true }
    /// It comes because it was called.
    private static let comes = ["Action_RunToMeet", "Action_ComeWhenCalled"]
    /// What the sky shows of how it feels (wild/countries/wind/index.js).
    private var mood: Mood {
        guard let b = who else { return Mood() }
        func s(_ n: String) -> Double { b.states["State_" + n] ?? 0 }
        var m = Mood(); m.fear = b.signs.contains("WarningSign_Cowering") ? 1 : smooth(0.55, 0.9, s("Stress"))
        m.glad = max(smooth(0.35, 0.75, s("Delight")), (Self.comes + ["Action_PlayCatch", "Action_Tumble", "Action_GoWithTheWind"]).contains(b.activity?.action ?? "") ? 1 : 0)
        m.low = b.signs.contains { $0 != "WarningSign_Cowering" && $0 != "WarningSign_Sneezing" } ? 1 : max(s("Longing"), s("Sulking"), s("Hunger")); return m
    }
    /// Towards us.
    private var us: Double { let e = world.eye.at - at; return atan2(e.x, e.z) }

    // Life says.

    public mutating func tell(_ s: Seen) {
        let was = seen; seen = s
        if let o = s.outcomes.last, o != was.outcomes.last, o.end == .completed, Self.comes.contains(o.action) || o.action == "Action_Tumble" || o.action == "Action_PlayCatch" { pleased = t }
        if let a = who?.activity, a.answers != nil, a.id != doing { feelings.append(.answered) }
        if who?.activity?.id != doing || who?.place != was.beings.first?.place { begin() }
    }
    /// It has begun something else: where does one go for that, in this country?
    private mutating func begin() {
        let a = who?.activity; doing = a?.id; var r = Chance(UInt32(truncatingIfNeeded: (a?.id ?? 7) &* 2_654_435_761)); _ = r.next()
        let place = world.place.spots[who?.place ?? ""] ?? world.place.spots["PlaceKind_Clearing"]!
        func round(_ x: Double, _ z: Double, _ far: Double) -> Goal { let a = r.next(0, 6.283), d = far * r.next(0.35, 1), q = world.free(x + cos(a) * d, z + sin(a) * d, 0.5); return Goal(x: q.x, z: q.z, near: 0.1, run: false, face: place.face) }
        switch a?.action {
        case nil, "Action_Tumble", "Action_Hop": goal = nil
        case "Action_RunToMeet", "Action_ComeWhenCalled":
            let d = V3(sin(us), 0, cos(us)) * 1.7, to = calledTo ?? Spot(at.x + d.x, at.z + d.z), q = world.free(to.x, to.z, 0.5); goal = Goal(x: q.x, z: q.z, near: 0.15, run: true, face: nil); near = t + 30
        case "Action_PlayCatch", "Action_Push": goal = Goal(x: ball.x, z: ball.z, near: 0.55, run: true, face: nil)
        case "Action_Eat", "Action_Investigate": goal = round(place.x, place.z, max(1.4, place.r))
        default: if a?.doer == Seen.caretaker { goal = nil; near = t + 30 } else { goal = round(place.x, place.z, place.r) }
        }
        calledTo = nil
    }

    // A picture.

    public mutating func step(_ dt: Double) {
        t += dt; let land = world.place.land, a = who?.activity?.action, was = at
        if a == "Action_PlayCatch" || a == "Action_Push" { goal?.x = ball.x; goal?.z = ball.z }
        // Going there: it turns first and then goes, and slows down before it is there.
        var wanted = 0.0
        if let g = goal {
            let dx = g.x - at.x, dz = g.z - at.z, d = (dx * dx + dz * dz).squareRoot()
            if d > g.near { face(atan2(dx, dz), dt, 5); wanted = (g.run ? 2.3 : 0.85) * smooth(0, 0.7, d - g.near + 0.12) * max(0.15, cos(off(atan2(dx, dz)))) } else if let f = g.face { face(f, dt, 2.5) } else if Self.comes.contains(a ?? "") { face(us, dt, 4) }
            if a == "Action_PlayCatch" || a == "Action_Push", d < 0.62, rolls.x * rolls.x + rolls.z * rolls.z < 0.5 { rolls = V3(sin(heading + 0.5) * 2.6, 2.2, cos(heading + 0.5) * 2.6) }
        } else if a != "Action_Sleep", touched || a != nil || listening { face(us + 0.35, dt, 2.4) }
        speed = toward(speed, wanted, wanted > speed ? 3.5 : 7, dt)
        let q = world.free(at.x + sin(heading) * speed * dt, at.z + cos(heading) * speed * dt, 0.32); at = V3(q.x, land.y(q.x, q.z), q.z); way += speed * dt
        pose(a, dt); roll(dt)
        // Where its nose or its feet touch the water, there are rings.
        let ahead = V3(sin(heading), 0, cos(heading)); sip -= dt
        if sip < 0 { sip = 0.46; if a == "Action_Paddle", speed < 0.1, fade >= 1 { world.ring(at.x + ahead.x * body.front, at.z + ahead.z * body.front, 1) } else if speed > 0.2 { world.ring(at.x, at.z, 0.6) } }
        // The camera, and what the grass makes way for.
        var c = Cast(); c.focus = at + V3(0, 0.45, 0) + ahead * (asleep ? 0 : (body.front + body.behind) * 0.4); c.speed = speed; c.heading = heading; c.wide = 0.5; c.reach = 1.9
        // So far off that all of it is in the picture, from its nose to its tail, however it stands.
        let e = world.eye, span = asleep ? 1 : (body.front - body.behind) * abs(ahead.x * e.right.x + ahead.z * e.right.z) + 0.9, need = span / (2 * e.half * e.aspect * 0.9)
        let close = touched || (t < near && speed < 0.3); c.lens = .init(near: max(need, close ? 5.6 : asleep ? 6.4 : 7.4), pitch: close ? 0.055 : 0.07, slack: 0.52, lead: 0.38, rise: close ? 0.5 : 0.8, side: world.place.spots[who?.place ?? ""]?.side ?? world.place.side)
        c.body = .init(at: at, heading: heading, from: shownFrom.0, to: shownFrom.1, blend: shownFrom.2, lid: lid, hop: hop)
        c.mood = mood; c.tall = body.tall; c.back = at + V3(0, asleep ? 0.4 : 0.67, 0) - ahead * 0.16; c.hangs = blanketHangs
        if thing("Ball") != nil { c.props = [.init(kind: "Ball", at: ball, turn: turn, size: Self.ballSize)] }
        c.doing = a; c.afraid = a == "Action_Hide" ? 1 : mood.fear
        if let g = given, let prop = held(g) { c.props.append(prop) }
        if !blanketHangs, let b = thing("Blanket"), b.heldBy == nil, let s = world.place.spots[b.place] { let x = s.x + 1.1, z = s.z + 0.8; c.props.append(.init(kind: b.kind, at: V3(x, land.y(x, z) + 0.02, z), turn: Turn(axis: V3(0, 1, 0), angle: 0.5), size: 0.36)) }
        let side = [(-0.1, 0.26), (0.1, 0.26), (-0.1, -0.26), (0.1, -0.26)].map { s, l in V3(at.x + cos(heading) * s + sin(heading) * l, 0, at.z - sin(heading) * s + cos(heading) * l) }
        c.push = side.map { SIMD4($0.x, land.y($0.x, $0.z) + 0.1, $0.z, 0.12) } + [SIMD4(at.x, at.y + (asleep ? 0.15 : 0.5), at.z, asleep ? 0.34 : 0.19), SIMD4(ball.x, ball.y, ball.z, Self.ballSize * 1.4)]
        c.press = [(ball.x, ball.z, 0.24)]; if asleep, speed < 0.1 { c.press.append((at.x, at.z, 0.42)) } else if length(at - was) > 1e-4 { c.press.append((side[Int(way * 4) % 4].x, side[Int(way * 4) % 4].z, 0.14)) }
        world.step(dt, c)
    }
    private func off(_ a: Double) -> Double { atan2(sin(a - heading), cos(a - heading)) }
    private mutating func face(_ a: Double, _ dt: Double, _ quick: Double) { heading += clamp(off(a) * 4, -quick, quick) * dt }
    /// Somebody has just been spoken to, and looks.
    private var listening: Bool { said.map { t - $0.at < 6 } ?? false }

    /// Which of the body's poses, and how far over into the next.
    private var shownFrom: (Int, Int, Double) {
        if fade < 1 { return (from, to, smooth(0, 1, fade)) }
        guard walks else { return (to, to, 0) }
        let n = Double(body.strides), p = (way / body.long).truncatingRemainder(dividingBy: 1) * n, i = Int(p) % body.strides; return (body.strideFrom + i, body.strideFrom + (i + 1) % body.strides, p - p.rounded(.down))
    }
    private var walks: Bool { to >= body.strideFrom }
    private mutating func pose(_ a: String?, _ dt: Double) {
        var p = StandInBody.Pose.stand
        switch a {
        case "Action_Sleep", "Action_SeekShelter": p = .sleep
        case "Action_Eat", "Action_Feed", "Action_SpoonFeed", "Action_Investigate", "Action_Paddle": p = .down
        case "Action_Hop", "Action_Tumble": p = .glad
        case "Action_Cuddle", "Action_Praise", "Action_RunToMeet", "Action_ComeWhenCalled", "Action_WrapUp", "Action_BrushCoat", "Action_HoldClose", "Action_DressWounds", "Action_GiveMedicine": p = .look
        default: if listening { p = .look }
        }
        if touched, p != .sleep { p = .look }
        let goes = speed > 0.12, next = goes ? body.strideFrom + Int((way / body.long).truncatingRemainder(dividingBy: 1) * Double(body.strides)) % body.strides : p.rawValue
        if goes != walks || (!goes && next != to) { from = shownFrom.2 > 0.5 ? shownFrom.1 : shownFrom.0; to = next; fade = 0 }
        fade = min(1, fade + dt * (p == .sleep ? 1.1 : goes ? 6 : 3.2))
        hop = toward(hop, p == .glad && !goes ? abs(sin(t * 7.5)) * 0.16 : 0, 20, dt)
        blink -= dt; if blink < -0.16 { blink = chance.next(1.6, 5) }
        lid = toward(lid, p == .sleep && !goes ? 0 : blink < 0 ? 0 : touched ? 0.62 : 0.95, 30, dt)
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
        let far = 0.62, x = at.x + sin(heading) * far, z = at.z + cos(heading) * far, left = a.action == "Action_Feed" ? 1 - 0.75 * clamp((t - g.at) / 24) : 1
        if g.kind == "ThingKind_Blanket" { return .init(kind: g.kind, at: V3(x, world.place.land.y(x, z) + 0.02, z), turn: Turn(axis: V3(0, 1, 0), angle: heading), size: 0.34) }
        return .init(kind: g.kind, at: V3(x, world.place.land.y(x, z) + 0.1 * left + 0.03, z), turn: Turn(axis: V3(0, 1, 0), angle: 1.2), size: 0.13 * left)
    }
    public mutating func picture(_ aspect: Double) -> Picture { world.picture(aspect) }
    /// How far down in the picture its feet are, 0..1 from the top.
    public var feet: Double { let q = world.follow.seen(at); return q.far > 0 ? clamp(q.y) : 0.7 }
    /// What there is to hear here now.
    public var heard: Bed.Air {
        let w = world.wind.at(at.x, at.z), g = (w.x * w.x + w.z * w.z).squareRoot(); var a = Bed.Air()
        a.wind = clamp(g, 0, 1.4); a.grass = clamp(speed * 0.45) + (to < body.strideFrom && hop > 0.02 ? 0.4 : 0); a.light = 1 - world.hour; return a
    }
    /// A picture beside the life that goes on: how it looked then, doing that, from nearer. After it has been drawn, the world has to be told `shadeIsGone`.
    public func portrait(_ action: String?, place: String, hour: Double, aspect: Double) -> Picture {
        var s = self; s.world.at(hour); s.world.fit(aspect); s.touched = false; s.said = nil; s.given = nil; s.near = -1; s.world.nearer(0.62)
        guard var b = s.who else { return Picture() }
        b.place = place; b.activity = action.map { Activity(id: abs($0.hashed), action: $0, doer: b.id, began: seen.now, ends: seen.now + 99) }; s.seen.beings = [b]; s.begin()
        if let g = s.goal { s.at = V3(g.x, s.world.place.land.y(g.x, g.z), g.z); s.heading = g.face ?? 0.9; s.goal = nil } else { s.heading = s.world.place.side + 0.45 }
        s.world.again(); for _ in 0..<60 { s.step(1 / 30) }
        var p = s.world.picture(aspect); p.tracks = nil; p.shade = true; return p
    }

    // Hands.

    /// What lies there in the picture, 0..1 from its left and its top. finger: how large a fingertip is, as a share of the picture's height.
    public func under(_ x: Double, _ y: Double, finger: Double = 0.026) -> Under {
        let f = world.follow, a = world.eye.aspect, me = f.seen(at + V3(0, asleep ? 0.2 : 0.5, 0)), b = f.seen(ball)
        func hits(_ p: (x: Double, y: Double, far: Double), _ size: Double) -> Bool { let r = max(finger, size / (p.far * world.eye.half * 2)), dx = (x - p.x) * a, dy = y - p.y; return p.far > 0 && dx * dx + dy * dy < r * r }
        if thing("Ball") != nil, hits(b, Self.ballSize * 1.3), b.far < me.far || !hits(me, 0.3) { return .ball }
        if hits(me, 0.62) { return .somebody }
        return world.place.land.hit(world.eye.at, f.ray(x, y), far: 40).map { .ground(Spot($0.x, $0.z)) } ?? .sky
    }

    /// Does what of a deed is ours to do, and says what to ask of life. Time and place go along.
    public mutating func act(_ d: Deed, now: Second) -> [Request] {
        let me = who?.id, here = Spot(at.x, at.z)
        func ask(_ a: Act, thing: String? = nil, which: EntityID? = nil, well: Double? = nil, at s: Spot? = nil) -> [Request] { [.act(a, other: me, thing: thing, which: which, howWell: well, at: now, spot: s ?? here)] }
        switch d {
        case .look(let dx, let dy): world.drag(dx, dy); return []
        case .nearer(let k): world.nearer(k); return []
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
        case .happen(let way): handOpen = false; let own = world.place.country.word.act; said = (own, t); world.happen(at: at, way: way); return ask(own)
        }
    }
    /// What a hand has felt since this was last asked.
    public mutating func felt() -> [Felt] { defer { feelings = [] }; return feelings }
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
        for (s, g) in [("WarningSign_Listless", [Gift.broth]), ("WarningSign_Limping", [.dressing]), ("WarningSign_Shivering", [.warmth, .blanket]), ("WarningSign_Queasy", [.medicine]), ("WarningSign_Sneezing", [.medicine]), ("WarningSign_Cowering", [.blanket])] where signs.contains(s) { l += g }
        if hungry { l += [.fruit, .cheese] }
        for g in [Gift.ball, .fruit, .blanket] where !l.contains(g) { l.append(g) }
        var once: [Gift] = []; for g in l where !once.contains(g) { once.append(g) }
        return Array(once.prefix(4))
    }
    /// The words at the bottom edge. all: every one there is, for whoever can't or doesn't want to use gestures.
    public func offers(all: Bool = false) -> [Word] {
        if handOpen { return hand.map { .gift($0) } + [.back] }
        let here = touched || (t < near && goal.map { abs(at.x - $0.x) + abs(at.z - $0.z) < 0.6 } ?? true)
        if all { return [.call, touched ? .letGo : .touch, .hand, .praise, .give, .country, .left, .right, .nearer, .farther] }
        if here { return [touched ? .letGo : .touch, t - pleased < 20 ? .praise : .hand, .give] }
        return [.call, .give, .country]
    }
    public var line: (name: String, says: String, small: String)? {
        guard let b = who else { return nil }
        return (b.name ?? "Somebody", words.line(b, country: world.place.country.id, outcome: seen.outcomes.last.flatMap { seen.now - $0.at < 7 ? $0 : nil }, said: listening ? said?.act : nil) + ".", words.age(b, now: seen.now))
    }
}

private extension String {
    /// The same number for the same word, in every run.
    var hashed: Int { utf8.reduce(7) { ($0 &* 31 &+ Int($1)) & 0xffff } }
}
