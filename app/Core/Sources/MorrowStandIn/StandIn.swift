// Somebody to stand in for life, for pictures and tests: Pip, twelve days old, who does this and that and answers more often than not, or holds still as
// whoever a picture is wanted of. None of its numbers mean anything. Its body is a real one, by app/Beasts, of those that were drawn for the web version.
//
// Nobody who plays ever meets it. It is a target of its own, for tests and app/tools/soft. The app has this file for the simulator only, where the workflow
// takes its pictures: App.xcconfig leaves it out of everything that is built for a phone.
import Foundation
import MorrowCore

private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }

public struct StandIn: Life, Codable {
    public private(set) var seen: Seen
    private var chance = 11, next = 100, asked: [Request] = [], full = 0.55, quietUntil: Second = 0
    /// It holds still, for a picture of something that doesn't happen every day.
    private var posed = false

    /// It never falls ill by itself, so a calm world is no other one here.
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
        case "egg": b.name = nil; b.hatched = nil; b.stage = "LifeStage_FreshEgg"; b.experiences = []; b.states = ["State_Incubation": 0]
        case "ripe": b.name = nil; b.hatched = nil; b.stage = "LifeStage_RipeEgg"; b.experiences = []; b.states = ["State_Incubation": 11.0 / 12]
        case "hatched": b.name = nil; b.hatched = now - 60; b.stage = "LifeStage_Newborn"; b.experiences = []
        case "starving": ill("Starvation", "Listless"); b.states["State_Hunger"] = 0.9
        case "freezing": ill("Hypothermia", "Shivering")
        case "old": b.hatched = now - 128 * day; b.stage = "LifeStage_Elder"; b.ails = [.init(illness: nil, sign: "WarningSign_Fading", since: now - day)]; b.signs = ["WarningSign_Fading"]
        case "evening": b.hatched = now - 128 * day; b.stage = "LifeStage_Elder"; b.ails = [.init(illness: nil, sign: "WarningSign_Fading", since: now - day, seen: true)]; b.signs = ["WarningSign_Fading"]; b.activity = Activity(id: 90, action: "Action_Sleep", doer: 1, began: now, ends: now + day)
        case "gone": b.hatched = now - 131 * day - 7200; b.death = .init(at: now - 3600, illness: nil, accompanied: true)
        case "early": b.hatched = now - 9 * day - 7200; b.death = .init(at: now - 3600, illness: "Illness_Hypothermia")
        case "company": b.hatched = now - 41 * day - 99; b.stage = "LifeStage_Adult"; seen.beings.append(Being(id: 9, name: "Freckle", stage: "LifeStage_Juvenile", hatched: now - 2 * day, place: b.place, states: ["State_Delight": 0.4]))
        case "nest": posed = false; seen.beings.append(Being(id: 5, name: nil, stage: "LifeStage_FreshEgg", hatched: nil, place: b.place, states: ["State_Incubation": 0])) // a friend's egg, beside somebody who lives there
        case "full": full = 1; quietUntil = now + 20; posed = false
        default: posed = false
        }
        if ["known", "family", "full", "nest", "umber"].contains(what) {
            b.hatched = now - 41 * day - 99; b.stage = "LifeStage_Adult"; b.close = [.init("ThingKind_Blanket", when: "Happening_Thunder"), .init("PlaceKind_StreamBank", when: "State_Tiredness"), .init(Being.Close.you)]
            b.tricks = [.init(sign: "Action_RaiseHand", answer: "Action_Tumble"), .init(sign: "Action_Call", answer: "Action_ComeWhenCalled")]; b.looks = [.init(at: now - 42 * day, stage: "LifeStage_FreshEgg"), .init(at: now - 41 * day - 99, stage: "LifeStage_Newborn"), .init(at: now - 36 * day, stage: "LifeStage_Juvenile"), .init(at: now, stage: "LifeStage_Adult")]
            seen.family = [Kin(id: 1, name: "Pip", born: now - 41 * day, country: "wind"), Kin(id: 7, name: "Umber", born: now - 200 * day, died: true, with: "Mira"), Kin(id: 5, name: "Rusty", parents: [1, 7], born: now - 20 * day, country: "wind", says: "Pip\u{2019}s ears again, and Umber\u{2019}s coat."), Kin(id: 6, name: "Eddy", born: now - 30 * day, with: "Jona"), Kin(id: 9, name: "Freckle", parents: [5, 6], born: now - 2 * day, country: "marsh", says: "Pip\u{2019}s ears, and Eddy\u{2019}s tail.")]
        }
        if what == "umber" { b.name = "Umber"; posed = false }; seen.beings[0] = b
        if what == "family" { seen.beings.append(Being(id: 9, name: "Freckle", stage: "LifeStage_Juvenile", hatched: now - 2 * day, place: "PlaceKind_MossIsland", states: ["State_Delight": 0.4], traits: ["Trait_Curiosity": 0.9], experiences: [.init(at: now - 2 * day, event: "Hatched", place: "PlaceKind_MossIsland")])) }
    }
    /// Whose body each of them has.
    private static let bodies = [1: "pip", 5: "tansy", 6: "eddy", 7: "umber", 9: "dander"]
    public func form(of id: EntityID, at s: Second?) -> Form? {
        guard let body = id == 1 && seen.beings.first?.name == "Umber" ? "umber" : Self.bodies[id] else { return nil }; let b = seen.beings.first { $0.id == id }, k = seen.family.first { $0.id == id }, now = b?.death?.at ?? (k?.died == true ? (k!.born + 120 * 86400) : seen.now), at = min(s ?? now, now)
        guard let h = b.map(\.hatched) ?? k?.born, at >= h else { return Form(drawn: body, day: nil, ripe: b?.stage == "LifeStage_FreshEgg" ? 0.7 : 1) }; return Form(drawn: body, day: Double(at - h) / 86400)
    }
    /// Somebody else lives there, or an egg lies there: for pictures and tests.
    public mutating func adds(_ b: Being) { seen.beings.append(b) }
    public mutating func adds(_ t: Thing) { seen.things.append(t) }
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
        if seen.beings.isEmpty || seen.beings[0].death != nil || posed { while let r = asked.first, r.at <= now { asked.removeFirst(); take(r); seen.applied.append(r.id) }; return }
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
        if [.lifts, .lays, .gives].contains(r.kind), let i = seen.things.firstIndex(where: { $0.id == r.which }) {
            if let now = seen.beings[0].activity, now.thing == r.which { over(now, .interrupted) }
            seen.beings[0].wrapped.removeAll { $0.thing == r.which }; seen.things[i].heldBy = r.kind == .lifts ? Seen.caretaker : r.kind == .gives ? r.other : nil; if let p = r.place { seen.things[i].place = p }; return
        }
        guard let a = r.act else { if let n = r.name { seen.beings[0].name = n }; return }
        switch r.kind {
        case .name, .comes, .goes, .saw, .finds, .lifts, .lays, .gives, .walks: break
        case .stop: if let now = seen.beings[0].activity, now.action == a.rawValue { over(now, seen.now - now.began >= 20 ? .completed : .interrupted) }
        case .act:
            let asleep = seen.beings[0].activity?.action == "Action_Sleep"
            if a == .tapEgg {
                guard let i = seen.beings.firstIndex(where: { $0.id == r.other && $0.hatched == nil }) else { return }; let far = clamp((seen.beings[i].states["State_Incubation"] ?? 0) + (r.howWell ?? 1.0 / 12)); seen.beings[i].states["State_Incubation"] = far
                if far >= 0.95 { seen.beings[i].hatched = seen.now; seen.beings[i].stage = "LifeStage_Newborn"; seen.beings[i].states = ["State_Delight": 0.4, "State_Tiredness": 0.1] }; return
            }
            if seen.beings[0].hatched == nil { return }
            switch a {
            case .call: if !asleep { if draw() < 0.85 { seen.beings[0].place = "PlaceKind_Clearing"; begin("Action_RunToMeet", 14, answers: a.rawValue) } else { hold() } }
            case .raiseHand: if !asleep, draw() < 0.7 { begin("Action_Tumble", 6, answers: a.rawValue) }
            case .praise: nudge("State_Delight", 0.3); if !asleep { hold() }
            case .cuddle: begin(a.rawValue, 1800, doer: Seen.caretaker)
            case .feed, .spoonFeed: if full > 0.9 { decline(a) } else { begin(a.rawValue, 24, doer: Seen.caretaker, thing: r.which) }
            case .wrapUp: begin(a.rawValue, 40, doer: Seen.caretaker, thing: 3); seen.beings[0].wrapped = [.init(thing: 3, act: a, until: seen.now + 1800)]; if let i = seen.things.firstIndex(where: { $0.id == 3 }) { seen.things[i].heldBy = 1 }
            case .playCatch: begin(a.rawValue, 30 + 30 * (r.howWell ?? 0.4), doer: Seen.caretaker, thing: 2)
            case .giveMedicine: if seen.beings[0].signs.isEmpty { decline(a) } else { begin(a.rawValue, 20, doer: Seen.caretaker) }
            case .brush, .dressWounds, .holdClose: begin(a.rawValue, 30, doer: Seen.caretaker)
            // A tap, by how far it trusts; and what something does to it that has answered a finger out there.
            case _ where a != .tapEgg && a.rawValue.hasPrefix("Action_Tap"): if !asleep { begin((seen.beings[0].traits["Trait_Trustfulness"] ?? 0.5) < 0.3 ? "Action_ShyAway" : "Action_LeanIn", 4, answers: a.rawValue) }
            case _ where a.rawValue.hasPrefix("Action_Touch"): if !asleep { begin(a.rawValue == "Action_TouchSounds" ? "Action_LookUp" : "Action_GoAndSee", a.rawValue == "Action_TouchSounds" ? 4 : 9, answers: a.rawValue) }
            default: if !asleep { begin("Action_GoWithTheWind", 7, answers: a.rawValue) } // the country's own
            }
        }
    }
}
