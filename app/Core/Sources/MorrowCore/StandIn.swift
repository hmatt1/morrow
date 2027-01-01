// Somebody to stand in for life until the real simulation is there: Pip, twelve days old, who does this and that and answers more often than
// not. None of its numbers mean anything. All of this file goes when app/Life comes, and Resources/standin.bin with app/Beasts.
import Foundation

public struct StandIn: Life, Codable {
    public private(set) var seen: Seen
    private var chance = 11, next = 100, asked: [Request] = [], full = 0.55, quietUntil: Second = 0
    /// It holds still, for a picture of something that doesn't happen every day.
    private var posed = false

    public init(now: Second) {
        let day: Second = 86400
        seen = Seen(now: now, beings: [Being(id: 1, name: "Pip", stage: "LifeStage_Adolescent", hatched: now - 12 * day - 7000, place: "PlaceKind_Clearing", activity: nil,
            states: ["State_Tiredness": 0.2, "State_Delight": 0.2], signs: [], traits: ["Trait_Curiosity": 0.8, "Trait_Trustfulness": 0.7, "Trait_CoatThickness": 0.3, "Trait_MuscleStrength": 0.45],
            experiences: [("Hatched", 12.1, "Clearing"), ("Action_WrapUp", 11.6, "Clearing"), ("Action_Eat", 10.4, "Thicket"), ("Happening_Rain", 8.2, "Clearing"), ("Action_Call", 6.1, "Clearing"), ("Action_PlayCatch", 3.3, "Clearing"), ("Action_Paddle", 1.2, "StreamBank")]
                .map { Being.Experience(at: now - Second($0.1 * Double(day)), event: $0.0, place: "PlaceKind_" + $0.2) })],
            things: [Thing(id: 2, kind: "ThingKind_Ball", place: "PlaceKind_Clearing", heldBy: nil), Thing(id: 3, kind: "ThingKind_Blanket", place: "PlaceKind_Den", heldBy: nil)])
    }
    /// Somebody at another moment, for the pictures of the workflow: an egg, a goodbye, whoever needs help, a family.
    public init(now: Second, as what: String) {
        self.init(now: now); let day: Second = 86400; var b = seen.beings[0]; posed = true
        func ill(_ i: String, _ s: String) { b.ails = [.init(illness: "Illness_" + i, sign: "WarningSign_" + s, since: now - 7200)]; b.signs = ["WarningSign_" + s] }
        switch what {
        case "egg": b.name = nil; b.hatched = nil; b.stage = "LifeStage_FreshEgg"; b.experiences = []; b.states = [:]
        case "ripe": b.name = nil; b.hatched = nil; b.stage = "LifeStage_RipeEgg"; b.experiences = []; b.states = [:]
        case "hatched": b.name = nil; b.hatched = now - 60; b.stage = "LifeStage_Newborn"; b.experiences = []
        case "starving": ill("Starvation", "Listless"); b.states["State_Hunger"] = 0.9
        case "freezing": ill("Hypothermia", "Shivering")
        case "old": b.hatched = now - 128 * day; b.stage = "LifeStage_Elder"; b.ails = [.init(illness: nil, sign: "WarningSign_Fading", since: now - day)]; b.signs = ["WarningSign_Fading"]
        case "evening": b.hatched = now - 128 * day; b.stage = "LifeStage_Elder"; b.ails = [.init(illness: nil, sign: "WarningSign_Fading", since: now - day, seen: true)]; b.signs = ["WarningSign_Fading"]; b.activity = Activity(id: 90, action: "Action_Sleep", doer: 1, began: now, ends: now + day)
        case "gone": b.hatched = now - 131 * day - 7200; b.death = .init(at: now - 3600, illness: nil, accompanied: true)
        case "early": b.hatched = now - 9 * day - 7200; b.death = .init(at: now - 3600, illness: "Illness_Hypothermia")
        default: posed = false
        }
        if what == "known" || what == "family" {
            b.hatched = now - 41 * day - 99; b.stage = "LifeStage_Adult"; b.close = [.init("ThingKind_Blanket", when: "Happening_Thunder"), .init("PlaceKind_StreamBank", when: "State_Tiredness"), .init(Being.Close.you)]
            b.tricks = [.init(sign: "Action_RaiseHand", answer: "Action_Tumble"), .init(sign: "Action_Call", answer: "Action_ComeWhenCalled")]; b.looks = [.init(at: now - 42 * day, stage: "LifeStage_FreshEgg"), .init(at: now - 41 * day - 99, stage: "LifeStage_Newborn"), .init(at: now - 36 * day, stage: "LifeStage_Juvenile"), .init(at: now, stage: "LifeStage_Adult")]
            seen.family = [Kin(id: 1, name: "Pip", born: now - 41 * day, country: "wind"), Kin(id: 7, name: "Umber", born: now - 200 * day, died: true, with: "Mira"), Kin(id: 5, name: "Rusty", parents: [1, 7], born: now - 20 * day, country: "wind", says: "Pip\u{2019}s ears again, and Umber\u{2019}s coat."), Kin(id: 6, name: "Eddy", born: now - 30 * day, with: "Jona"), Kin(id: 9, name: "Freckle", parents: [5, 6], born: now - 2 * day, country: "marsh", says: "Pip\u{2019}s ears, and Eddy\u{2019}s tail.")]
        }
        seen.beings[0] = b
    }
    public init(saved: Data) throws { self = try JSONDecoder().decode(StandIn.self, from: saved) }
    public func saved() throws -> Data { try JSONEncoder().encode(self) }

    public mutating func ask(_ r: Request) {
        if seen.applied.contains(r.id) || asked.contains(where: { $0.id == r.id }) { return }
        asked.insert(r, at: asked.firstIndex { $0.at > r.at } ?? asked.count)
    }

    public mutating func live(until: Second) {
        if until - seen.now > 7200 { rest(until - 7200) }
        while seen.now < until { second(); seen.now += 1 }
    }
    /// Long gone by: nobody was there, and nothing much was.
    private mutating func rest(_ to: Second) { seen.now = to; seen.beings[0].activity = nil; full = 0.35 }

    private mutating func draw() -> Double { chance &+= 1; var c = Chance(UInt32(truncatingIfNeeded: chance &* 7919)); _ = c.next(); return c.next() }
    private mutating func id() -> EntityID { next += 1; return next }

    private mutating func second() {
        let now = seen.now
        if seen.beings.isEmpty || seen.beings[0].death != nil || posed { while let r = asked.first, r.at <= now { asked.removeFirst(); take(r); seen.applied.append(r.id) }; if posed, seen.beings.first?.activity?.action == "Action_WarmEgg" { nudge("State_Incubation", 1 / 18) }; return }
        // Each is taken out as it is done. Never look for them twice, once to do them and once to forget them: what the two disagree on is lost.
        while let r = asked.first, r.at <= now { asked.removeFirst(); take(r); seen.applied.append(r.id) }
        if seen.applied.count > 500 { seen.applied.removeFirst(100) }
        if let a = seen.beings[0].activity, a.ends <= now { over(a, .completed) }
        full = max(0, full - 1 / 9000)
        let sleeps = seen.beings[0].activity?.action == "Action_Sleep"
        nudge("State_Tiredness", sleeps ? -1 / 900 : 1 / 7200); nudge("State_Delight", (0.2 - (seen.beings[0].states["State_Delight"] ?? 0.2)) / 90)
        seen.beings[0].states["State_Hunger"] = max(0, 0.5 - full) * 1.6
        if seen.beings[0].activity == nil, now >= quietUntil { decide() }
        seen.outcomes.removeAll { $0.at < now - 60 }
    }
    private mutating func nudge(_ s: String, _ by: Double) { seen.beings[0].states[s] = clamp((seen.beings[0].states[s] ?? 0) + by) }
    private mutating func over(_ a: Activity, _ end: Outcome.End) {
        seen.beings[0].activity = nil; seen.outcomes.append(Outcome(id: a.id, action: a.action, other: a.other, at: seen.now, end: end))
        if a.action == "Action_Feed", end == .completed { full = min(1, full + 0.35) }
        if end == .completed, ["Action_RunToMeet", "Action_PlayCatch", "Action_Cuddle", "Action_Tumble"].contains(a.action) { nudge("State_Delight", 0.35) }
    }
    private mutating func begin(_ action: String, _ seconds: Double, doer: EntityID = 1, thing: EntityID? = nil, answers: String? = nil) {
        if let a = seen.beings[0].activity { over(a, .interrupted) }
        let n = id(); seen.beings[0].activity = Activity(id: n, action: action, doer: doer, other: doer == 1 ? nil : 1, thing: thing, began: seen.now, ends: seen.now + Second(seconds), answers: answers)
    }
    private mutating func decide() {
        let r = draw(), long = draw(); let tired = seen.beings[0].states["State_Tiredness"] ?? 0
        if r < tired * tired * 0.9 { go("Den"); begin("Action_Sleep", 90 + 120 * long); return }
        switch r {
        case ..<0.3: go("Clearing"); quietUntil = seen.now + Second(9 + 12 * long) // it stands, and looks
        case ..<0.55: let far = draw() >= 0.75; go(far ? "Thicket" : "Clearing"); begin("Action_Wander", 12 + 14 * long)
        case ..<0.72: begin("Action_Investigate", 9 + 9 * long)
        case ..<0.84: go("Clearing"); begin("Action_Eat", 14 + 10 * long)
        case ..<0.92: go("StreamBank"); begin("Action_Paddle", 34 + 14 * long)
        default: begin("Action_Hop", 5 + 4 * long)
        }
    }
    private mutating func go(_ place: String) { seen.beings[0].place = "PlaceKind_" + place }
    private mutating func hold() { if let a = seen.beings[0].activity { over(a, .interrupted) }; quietUntil = seen.now + 7 }
    private mutating func decline(_ a: Act) { let n = id(); seen.outcomes.append(Outcome(id: n, action: a.rawValue, other: 1, at: seen.now, end: .declined)) }

    private mutating func take(_ r: Request) {
        if seen.beings.isEmpty || seen.beings[0].death != nil { return }
        if r.kind == .saw { for i in seen.beings[0].ails.indices where seen.beings[0].ails[i].illness == r.illness { seen.beings[0].ails[i].seen = true }; return }
        guard let a = r.act else { if let n = r.name { seen.beings[0].name = n }; return }
        switch r.kind {
        case .name, .comes, .goes, .saw: break
        case .stop: if let now = seen.beings[0].activity, now.action == a.rawValue { over(now, seen.now - now.began >= 20 ? .completed : .interrupted) }
        case .act:
            let asleep = seen.beings[0].activity?.action == "Action_Sleep"
            if seen.beings[0].hatched == nil { if a == .warmEgg { begin(a.rawValue, 1800, doer: Seen.caretaker) }; return }
            switch a {
            case .call: if !asleep { if draw() < 0.85 { seen.beings[0].place = "PlaceKind_Clearing"; begin("Action_RunToMeet", 14, answers: a.rawValue) } else { hold() } }
            case .raiseHand: if !asleep, draw() < 0.7 { begin("Action_Tumble", 6, answers: a.rawValue) }
            case .praise: nudge("State_Delight", 0.3); if !asleep { hold() }
            case .cuddle: begin(a.rawValue, 1800, doer: Seen.caretaker)
            case .feed, .spoonFeed: if full > 0.9 { decline(a) } else { begin(a.rawValue, 24, doer: Seen.caretaker) }
            case .wrapUp: begin(a.rawValue, 40, doer: Seen.caretaker, thing: 3)
            case .playCatch: begin(a.rawValue, 30 + 30 * (r.howWell ?? 0.4), doer: Seen.caretaker, thing: 2)
            case .giveMedicine: if seen.beings[0].signs.isEmpty { decline(a) } else { begin(a.rawValue, 20, doer: Seen.caretaker) }
            case .brush, .dressWounds, .holdClose: begin(a.rawValue, 30, doer: Seen.caretaker)
            default: if !asleep { begin("Action_GoWithTheWind", 7, answers: a.rawValue) } // the country's own
            }
        }
    }
}

/// The stand-in's body, as app/tools/standin.mjs wrote it.
public struct StandInBody: Sendable {
    public enum Pose: Int, Sendable { case stand, look, down, sleep, glad }
    public let corners: Int, indices: Int, poses: Int
    let strideFrom: Int, strides: Int, long, tall: Double
    /// How far it reaches before and behind the place where it stands.
    let front, behind: Double
    /// For the graphics card as they are: 32 bytes a corner, 2 an index, and 10 for each corner in each pose.
    public let still, index, moving: [UInt8]
    public static let pip: StandInBody = {
        guard let d = (try? Data(contentsOf: Bundle.module.url(forResource: "standin", withExtension: "bin")!)).map({ [UInt8]($0) }) else { fatalError("standin.bin") }
        func whole(_ i: Int) -> Int { Int(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self) }) }
        func real(_ i: Int) -> Double { Double(d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: i * 4, as: Float.self) }) }
        func half(_ i: Int) -> Double { let u = Int(d[i]) | Int(d[i + 1]) << 8, e = (u >> 10) & 31, m = Double(u & 1023) / 1024; return (u >> 15 == 1 ? -1 : 1) * (e == 0 ? m * exp2(-14) : (1 + m) * exp2(Double(e - 15))) }
        let c = whole(0), i = whole(1), p = whole(2), s = whole(3), a = 24, b = a + c * 32, e = b + i * 2, along = (0..<c).map { half(e + $0 * 10 + 4) }
        return StandInBody(corners: c, indices: i, poses: p, strideFrom: p - s, strides: s, long: real(4), tall: real(5), front: along.max()!, behind: along.min()!, still: Array(d[a..<b]), index: Array(d[b..<e]), moving: Array(d[e..<(e + c * p * 10)]))
    }()
}

/// A body in a few still poses. It walks by going over from one to the next.
public struct StandInFigure: Figure {
    public private(set) var at = V3.zero, heading = 0.6, speed = 0.0
    private var way = 0.0, from = 0, to = 0, fade = 1.0, lid = 1.0, hop = 0.0, blink = 2.0, goal: (x: Double, z: Double, quick: Bool, near: Double, face: Double?)?, wish: Double?, chance = Chance(31), t = 0.0, asleep = false, egg = false, stuck = 0.0
    private let body = StandInBody.pip

    public init(_ b: Being) { egg = b.hatched == nil }
    public var going: Bool { goal != nil }
    public var front: Double { egg ? 0.3 : body.front }; public var behind: Double { egg ? -0.3 : curled ? -0.5 : body.behind }; public var aside: Double { egg ? 0.3 : 0.78 }; public var tall: Double { egg ? 0.6 : body.tall }
    private var curled: Bool { to == StandInBody.Pose.sleep.rawValue && fade > 0.5 }
    private var ahead: V3 { V3(sin(heading), 0, cos(heading)) }
    public var back: V3 { at + V3(0, asleep ? 0.4 : 0.67, 0) - ahead * 0.16 }
    public var limbs: [SIMD4<Double>] {
        if egg { return [SIMD4(at.x, at.y + 0.2, at.z, 0.3)] }
        return [(-0.1, 0.26), (0.1, 0.26), (-0.1, -0.26), (0.1, -0.26)].map { s, l in SIMD4(at.x + cos(heading) * s + sin(heading) * l, at.y + 0.1, at.z - sin(heading) * s + cos(heading) * l, 0.12) } + [SIMD4(at.x, at.y + (asleep ? 0.15 : 0.5), at.z, asleep ? 0.34 : 0.19)]
    }
    public var colors: [(lit: Tint, dim: Tint)] { [(Tint("#fff1d6"), Tint("#e2a88e")), (Tint("#e8385e"), Tint("#861c46"))] }

    public mutating func put(_ x: Double, _ z: Double, heading h: Double, _ land: Land) { at = V3(x, land.y(x, z), z); heading = h; speed = 0; goal = nil; wish = nil }
    public mutating func go(_ x: Double, _ z: Double, quick: Bool, near: Double, face: Double?) { goal = (x, z, quick, near, face) }
    public mutating func stop() { goal = nil }
    public mutating func turn(_ h: Double) { wish = h }

    private func off(_ a: Double) -> Double { atan2(sin(a - heading), cos(a - heading)) }
    public mutating func step(_ dt: Double, _ s: Showing, in world: World) {
        t += dt; egg = s.egg || s.being.stage.hasPrefix("Hatching") && (Double(s.being.stage.dropFirst(9)) ?? 9) < Chapter.falls; asleep = s.asleep
        let was = at; var wanted = 0.0
        // Going there: it turns first and then goes, and slows down before it is there.
        if let g = goal {
            let dx = g.x - at.x, dz = g.z - at.z, d = (dx * dx + dz * dz).squareRoot()
            // Round what stands in the way, on the side that is nearer.
            var a = atan2(dx, dz); for b in world.place.blocks {
                let x = b.x - at.x, z = b.y - at.z, along = (x * dx + z * dz) / max(d, 1e-6), over = (x * dz - z * dx) / max(d, 1e-6), room = b.z + 0.5; if along > 0, along < min(d, b.z + 1.8), abs(over) < room { a -= (over < 0 ? -1 : 1) * atan2(room - abs(over), max(along - b.z * 0.6, 0.15)) }
            }
            if d > g.near { face(a, dt, 5); wanted = (g.quick ? 2.3 : 0.85) * smooth(0, 0.7, d - g.near + 0.12) * max(0.15, cos(off(a))) } else { goal = nil; wish = g.face }
        } else if let w = wish { face(w, dt, 2.5); if abs(off(w)) < 0.03 { wish = nil } }
        speed = toward(speed, wanted, wanted > speed ? 3.5 : 7, dt)
        let q = world.free(at.x + sin(heading) * speed * dt, at.z + cos(heading) * speed * dt, 0.32); at = V3(q.x, world.place.land.y(q.x, q.z), q.z); way += speed * dt
        // It can't get there: then this is where it wanted to go.
        stuck = goal != nil && speed > 0.1 && length(at - was) < speed * dt * 0.3 ? stuck + dt : 0; if stuck > 1.5 { goal = nil; stuck = 0 }
        pose(s, dt)
    }
    private mutating func face(_ a: Double, _ dt: Double, _ quick: Double) { heading += clamp(off(a) * 4, -quick, quick) * dt }
    private var walks: Bool { to >= body.strideFrom }
    /// Which of the body's poses, and how far over into the next.
    private var shown: (Int, Int, Double) {
        if fade < 1 { return (from, to, smooth(0, 1, fade)) }
        guard walks else { return (to, to, 0) }
        let n = Double(body.strides), p = (way / body.long).truncatingRemainder(dividingBy: 1) * n, i = Int(p) % body.strides; return (body.strideFrom + i, body.strideFrom + (i + 1) % body.strides, p - p.rounded(.down))
    }
    private mutating func pose(_ s: Showing, _ dt: Double) {
        var p = StandInBody.Pose.stand
        switch s.action {
        case "Action_Sleep", "Action_SeekShelter": p = .sleep
        case "Action_Eat", "Action_Feed", "Action_SpoonFeed", "Action_Investigate", "Action_Paddle": p = .down
        case "Action_Hop", "Action_Tumble": p = .glad
        case "Action_Cuddle", "Action_Praise", "Action_RunToMeet", "Action_ComeWhenCalled", "Action_WrapUp", "Action_BrushCoat", "Action_HoldClose", "Action_DressWounds", "Action_GiveMedicine": p = .look
        default: if s.listening { p = .look }
        }
        if s.being.signs.contains(where: { $0 == "WarningSign_Listless" || $0 == "WarningSign_Shivering" }) { p = .sleep }
        if s.touched, p != .sleep { p = .look }
        let goes = speed > 0.12, next = goes ? body.strideFrom + Int((way / body.long).truncatingRemainder(dividingBy: 1) * Double(body.strides)) % body.strides : p.rawValue
        if goes != walks || (!goes && next != to) { from = shown.2 > 0.5 ? shown.1 : shown.0; to = next; fade = 0 }
        fade = min(1, fade + dt * (p == .sleep ? 1.1 : goes ? 6 : 3.2))
        hop = toward(hop, p == .glad && !goes ? abs(sin(t * 7.5)) * 0.16 : 0, 20, dt)
        blink -= dt; if blink < -0.16 { blink = chance.next(1.6, 5) }
        lid = toward(lid, s.asleep && !goes ? 0 : blink < 0 ? 0 : s.touched ? 0.62 : 0.95, 30, dt)
    }
    public func show(_ c: inout Cast) {
        if egg { c.props.append(.init(kind: "Egg", at: at, turn: Turn(axis: V3(0, 0, 1), angle: 0.04 * sin(t * 1.3)), size: 0.6)); return }
        let s = shown; c.body = .init(at: at, heading: heading, from: s.0, to: s.1, blend: s.2, lid: lid, hop: hop)
    }
}

extension Mesh {
    /// An egg of no one in particular, one high.
    static let egg: Mesh = {
        var m = sphere(1, 26, 18); for i in m.vertices.indices { let p = m.vertices[i].p, q = 1 - 0.17 * p.y - 0.05 * p.y * p.y; m.vertices[i].p = V3(p.x * 0.39 * q, (p.y + 1) * 0.5, p.z * 0.39 * q) }; m.smoothNormals(); return together([m.two("#e8385e", "#861c46")])
    }()
}
