// Somebody to stand in for life until the real simulation is there: Pip, twelve days old, who does this and that and answers more often than
// not. None of its numbers mean anything. All of this file goes when app/Life comes, and Resources/standin.bin with app/Beasts.
import Foundation

public struct StandIn: Life, Codable {
    public private(set) var seen: Seen
    private var chance = 11, next = 100, asked: [Request] = [], full = 0.55, quietUntil: Second = 0

    public init(now: Second) {
        let day: Second = 86400
        seen = Seen(now: now, beings: [Being(id: 1, name: "Pip", stage: "LifeStage_Adolescent", hatched: now - 12 * day - 7000, place: "PlaceKind_Clearing", activity: nil,
            states: ["State_Tiredness": 0.2, "State_Delight": 0.2], signs: [], traits: ["Trait_Curiosity": 0.8, "Trait_Trustfulness": 0.7, "Trait_CoatThickness": 0.3, "Trait_MuscleStrength": 0.45],
            experiences: [("Hatched", 12.1, "Clearing"), ("Action_WrapUp", 11.6, "Clearing"), ("Action_Eat", 10.4, "Thicket"), ("Happening_Rain", 8.2, "Clearing"), ("Action_Call", 6.1, "Clearing"), ("Action_PlayCatch", 3.3, "Clearing"), ("Action_Paddle", 1.2, "StreamBank")]
                .map { Being.Experience(at: now - Second($0.1 * Double(day)), event: $0.0, place: "PlaceKind_" + $0.2) })],
            things: [Thing(id: 2, kind: "ThingKind_Ball", place: "PlaceKind_Clearing", heldBy: nil), Thing(id: 3, kind: "ThingKind_Blanket", place: "PlaceKind_Den", heldBy: nil)])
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
        guard let a = r.act else { if let n = r.name { seen.beings[0].name = n }; return }
        switch r.kind {
        case .name: break
        case .stop: if let now = seen.beings[0].activity, now.action == a.rawValue { over(now, seen.now - now.began >= 20 ? .completed : .interrupted) }
        case .act:
            let asleep = seen.beings[0].activity?.action == "Action_Sleep"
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
