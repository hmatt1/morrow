// Where life and looks meet. Takes a creature as the game has it, by the ontology's own names, and says what the maker draws: which body
// (`Likeness`) and what it feels and does (`Now`). Nothing else in this package knows a name of the game's, and nothing here decides anything
// about life. A test reads the ontology itself, and fails as soon as something can be seen there that has no place here.
import Foundation

/// What of a creature can be seen. Names are the ontology's, with or without `life:` before them.
public struct Components: Sendable, Equatable {
    public enum Side: String, Codable, Sendable { case middle = "Middle", original = "Original", mirrored = "Mirrored" }
    /// Which part: its block, its address there, and which of two.
    public struct Which: Hashable, Sendable { public var block: String, address: String, side: Side; public init(_ block: String, _ address: String, _ side: Side) { self.block = bare(block); self.address = address; self.side = side } }
    public struct Part: Sendable, Equatable {
        public var which: Which
        /// What it is attached to: a region, or the address of another part of its block. Neither: it is the body itself.
        public var region: String?, sprout: String?
        public var along = 0.0, around = 0.0, leaning = 0.0, turned = 0.0, rolled = 0.0
        /// How far it has grown, by channel; what speaks for each way it could go.
        public var measures: [String: Double] = [:], evidence: [String: Double] = [:]
        public init(_ which: Which) { self.which = which }
    }
    /// How strong a sprout is in something, and where that begins, if it says so itself.
    public struct Level: Sendable, Equatable { public var level: Double, starts: Double?; public init(_ level: Double, starts: Double? = nil) { self.level = level; self.starts = starts } }
    public struct Join: Hashable, Sendable { public var a: Which, b: Which; public init(_ a: Which, _ b: Which) { self.a = a; self.b = b } }

    /// `Body`, and `CommittedBody`: what of it is settled for good.
    public var parts: [Part] = [], settled: [Which: [String: Double]] = [:], went: [Which: String] = [:], joins: [Join] = []
    /// What its parts grow toward, by block and address and then by channel or direction: of its genome, what `Scaffolds` says it grows from.
    public var sprouts: [String: [String: [String: Level]]] = [:]
    public var traits: [String: Double] = [:], states: [String: Double] = [:]
    /// The warning signs of the illnesses it has now.
    public var signs: Set<String> = []
    public var began = 0.0, hatched: Double?
    public init() {}
}

/// Without `life:`.
private func bare(_ s: String) -> String { s.hasPrefix("life:") ? String(s.dropFirst(5)) : s }
/// `life:Channel_MarkHue` is `markHue`.
private func word(_ s: String) -> String { let w = bare(s).split(separator: "_", maxSplits: 1).last.map(String.init) ?? s; return w.prefix(1).lowercased() + w.dropFirst() }
private func level(_ x: Double?) -> Double? { x.flatMap { $0.isFinite ? clamp($0) : nil } }

/// Somebody at one moment of its life: the body it has now, the one it grows toward, and how old it is.
public struct Likeness: Sendable, Equatable {
    /// As it is to be drawn: what has really grown, and what a newborn is drawn with besides (see `drawn`).
    public var body: Body
    /// What its legs and its colors are is read here, so that a leg is one before it is long enough, and nobody changes color while growing.
    public var toward: Body
    /// Days since it hatched. Nil: it is an egg, and `ripe` says how far.
    public var day: Double?, ripe = 1.0
}

extension Grown {
    public init(_ l: Likeness, detail: Double = 1) { let day = l.day ?? 0, age = Age(day: day), who = Plan(l.toward); self.init(Plan(l.body, age: age, ref: age.grown ? nil : who), detail: detail) }
}
extension Egg {
    public init(_ l: Likeness, seed: UInt32 = 7) { self.init(l.toward, ripe: l.ripe, seed: seed) }
}

extension Components {
    /// The body to be drawn at this second of its world.
    public func likeness(at second: Double) -> Likeness {
        let day = hatched.map { max(0, (second - $0) / 86400) }, old = (second - began) / 86400
        // Of two that are each other's image the maker makes one. If they have come out differently, each is a part of its own.
        var byWhich: [Which: Part] = [:]; for p in parts { byWhich[p.which] = p }; var odd = Set<String>()
        func name(_ w: Which) -> String { w.block + "/" + w.address }
        for p in parts where p.which.side == .original {
            guard let q = byWhich[Which(p.which.block, p.which.address, .mirrored)] else { odd.insert(name(p.which)); continue }
            if way(p) != way(q) || p.measures.contains(where: { abs($0.value - (q.measures[$0.key] ?? $0.value)) > 0.05 }) { odd.insert(name(p.which)) }
        }
        func apart(_ p: Part) -> Bool { var q: Part? = p; for _ in 0..<40 { guard let o = q else { return false }; if odd.contains(name(o.which)) { return true }; q = o.sprout.flatMap { byWhich[Which(o.which.block, $0, o.which.side)] ?? byWhich[Which(o.which.block, $0, .middle)] } }; return false }

        var now = Body(), to = Body(); now.parts = []; now.size = level(traits.first { bare($0.key) == "Trait_BodySize" }?.value) ?? now.size; now.coat = level(traits.first { bare($0.key) == "Trait_CoatThickness" }?.value) ?? now.coat; to.size = now.size; to.coat = now.coat
        for p in parts {
            let (have, goal, starts) = levels(p); if p.region == nil && p.sprout == nil { now.leaning = clamp(p.leaning); now.levels = have; to.leaning = now.leaning; to.levels = goal; continue }
            let split = p.which.side != .middle && apart(p), image = split && p.which.side == .mirrored; if p.which.side == .mirrored && !split { continue }
            func id(_ address: String) -> String { p.which.block + "/" + address + (image && byWhich[Which(p.which.block, address, .mirrored)] != nil ? "'" : "") }
            var q = Body.Part(id: id(p.which.address), on: p.region.map(word) ?? id(p.sprout!)); q.along = clamp(p.along); q.leaning = clamp(p.leaning); q.around = turn(image ? -p.around : p.around); q.turned = turn(image ? -p.turned : p.turned); q.rolled = turn(image ? -p.rolled : p.rolled)
            q.mirrored = p.which.side == .original && !split; q.way = way(p).flatMap(Body.Way.init); q.levels = have; q.starts = starts; now.parts.append(q); q.levels = goal; to.parts.append(q)
        }
        if day ?? 0 >= 10 || !joins.isEmpty { let all = Set(joins.map { Set([name($0.a), name($0.b)]) }); now.joined = all; to.joined = all }
        return Likeness(body: day.map { drawn(now, toward: to, day: $0) } ?? now, toward: to, day: day, ripe: clamp(mix(0.55, 1, old / 1.5)))
    }

    /// The way it went, or as long as that is open the one that most speaks for.
    private func way(_ p: Part) -> String? {
        if let w = went[p.which] { return word(w) }; func most(_ l: [(String, Double)]) -> String? { l.filter { $0.1 > 0 }.max { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0 > $1.0 }?.0 }
        let leaning = (sprouts[p.which.block]?[p.which.address] ?? [:]).filter { bare($0.key).hasPrefix("Direction") }.map { (word($0.key), $0.value.level) }; return most(p.evidence.map { (word($0.key), $0.value) }) ?? most(leaning)
    }
    /// What it measures now, what it grows toward, and where that begins if it says so. What is settled is its own goal.
    private func levels(_ p: Part) -> (have: [Body.Channel: Double], goal: [Body.Channel: Double], starts: [Body.Channel: Double]) {
        var have: [Body.Channel: Double] = [:], goal: [Body.Channel: Double] = [:], starts: [Body.Channel: Double] = [:]; let sprout = sprouts[p.which.block]?[p.which.address] ?? [:]
        for (k, x) in p.measures { if let c = Body.Channel(rawValue: word(k)), let x = level(x) { have[c] = x; goal[c] = x } }
        for (k, x) in sprout { if let c = Body.Channel(rawValue: word(k)), have[c] != nil { goal[c] = level(x.level); starts[c] = level(x.starts) } }
        for (k, x) in settled[p.which] ?? [:] { if let c = Body.Channel(rawValue: word(k)), have[c] != nil { goal[c] = level(x) } }
        return (have, goal, starts)
    }

    /// What it feels, by what shows on it: each visible state as strong as it is, a warning sign in full, and of its character the end it is nearer to.
    public var feelings: Feelings {
        var f = Feelings(); for (k, x) in states { if let n = Self.shown[bare(k)] { f[n] = max(f[n], x) } }; for s in signs { if let n = Self.shown[bare(s)] { f[n] = 1 } }
        for (k, x) in traits { if let (high, low) = Self.character[bare(k)] { f[high] = 2 * x - 1; f[low] = 1 - 2 * x } }; return f
    }
    /// Everything that can be seen of a creature besides its body, and the maker's word for it.
    public static let shown: [String: Feeling] = [
        "State_Hunger": .hunger, "State_Tiredness": .tiredness, "State_Stress": .stress, "State_Delight": .delight, "State_Nausea": .nausea, "State_Longing": .longing, "State_Sulking": .sulking, "State_Injury": .injury, "State_Wetness": .flattened,
        "WarningSign_Listless": .listless, "WarningSign_Shivering": .shivering, "WarningSign_Cowering": .cowering, "WarningSign_Queasy": .queasy, "WarningSign_Sneezing": .sneezing, "WarningSign_Fading": .fading, "WarningSign_Limping": .limping,
    ]
    public static let character: [String: (high: Feeling, low: Feeling)] = ["Trait_Curiosity": (.bold, .careful), "Trait_Trustfulness": (.trusting, .reserved)]
}

/// What a creature is doing, by the game's own name for it.
public struct Activity: Sendable, Equatable {
    public var action: String, startSecond: Double, endSecond: Double?
    /// It does this itself. Otherwise somebody does it with it.
    public var itself = true
    public init(_ action: String, from startSecond: Double, to endSecond: Double? = nil, itself: Bool = true) { self.action = bare(action); self.startSecond = startSecond; self.endSecond = endSecond; self.itself = itself }

    /// How each action looks on whoever does it and on whoever it is done with. Nil is somebody who only walks, or stands.
    public static let looks: [String: (itself: Doing?, with: Doing?)] = [
        // Done with it by whoever plays.
        "Action_Feed": (nil, .graze), "Action_SpoonFeed": (nil, .graze), "Action_GiveMedicine": (nil, .drink), "Action_Cuddle": (nil, .nuzzle), "Action_HoldClose": (nil, .nuzzle), "Action_WrapUp": (nil, .mind), "Action_BrushCoat": (nil, .stretch), "Action_DressWounds": (nil, .watch),
        "Action_PlayCatch": (nil, .play), "Action_RaiseHand": (nil, .watch), "Action_Praise": (nil, .greet), "Action_CallRace": (nil, .watch), "Action_OpenDoor": (nil, .watch), "Action_ShutDoor": (nil, .watch), "Action_WarmEgg": (nil, nil),
        // What it does by itself.
        "Action_Eat": (.graze, .watch), "Action_Sleep": (.nap, .nap), "Action_Hide": (.nap, .watch), "Action_SeekShelter": (.nap, .watch), "Action_Investigate": (.sniff, .watch), "Action_BuildNest": (.sniff, .watch), "Action_Wander": (nil, .watch), "Action_Climb": (nil, .watch),
        "Action_Paddle": (.play, .watch), "Action_ChaseOff": (.bow, .watch), "Action_Push": (.play, .watch), "Action_Hop": (.play, .watch), "Action_Glide": (.gust, .watch), "Action_Soar": (.gust, .watch), "Action_Tumble": (.play, .watch),
        // With others.
        "Action_SnuggleUp": (.nuzzle, .nuzzle), "Action_RunToMeet": (.greet, .greet), "Action_BringForComfort": (.nuzzle, .nuzzle), "Action_Romp": (.play, .bow), "Action_ChaseTogether": (.play, .play), "Action_Race": (nil, nil), "Action_PromiseEachOther": (.nap, .nap), "Action_PartWays": (.watch, .watch), "Action_Quarrel": (.bow, .watch),
    ]
    /// What nobody has drawn yet is looked at.
    public var doing: Doing? { Self.looks[action].map { itself ? $0.itself : $0.with } ?? .watch }
}

extension Now {
    /// Somebody as the game has it at this second. see: what it looks at; nose: where the water, the food or the other one is; wind where it stands.
    public init(_ c: Components, _ activity: Activity?, at second: Double, see: V3? = nil, nose: V3? = nil, wind: SIMD2<Double> = .zero, blocks: [Block] = []) {
        self.init(activity?.doing, age: activity.map { max(0, second - $0.startSecond) } ?? 0, left: activity?.endSecond.map { max(0, $0 - second) } ?? 9, feel: c.feelings, see: see, nose: nose, wind: wind, blocks: blocks)
        // Who is wet shakes it off, from time to time and if nothing else is to be done.
        let c = second.truncatingRemainder(dividingBy: 6); if feel[.flattened] > 0.3 && (doing == nil || doing == .watch) && c < 1.3 { doing = .shake; age = c; left = 1.3 - c }
    }
}

// As it is written in the ontology's stories, so that tests can draw who lives there. How the app gets its components is for whoever holds them.
extension Components: Decodable {
    private enum Key: String, CodingKey { case beganSecond, hatchedSecond, stateLevels, traitLevels, bodyParts, committedMeasures, committedDirections, committedJoins, scaffolds, firstSet, secondSet }
    private struct Record: Decodable {
        struct Measure: Decodable { var channel: String, level: Double }; struct Evidence: Decodable { var direction: String, gathered: Double }; struct Inherited: Decodable { var quality: String, level: Double, startingLevel: Double? }
        var block: String?, address: String?, onSide: Side?, onRegion: String?, onSprout: String?, along: Double?, around: Double?, leaning: Double?, turned: Double?, rolled: Double?, measures: [Measure]?, evidence: [Evidence]?, channel: String?, level: Double?, direction: String?, joinedBlock: String?, joinedAddress: String?, joinedSide: Side?, grownFrom: String?, inheritedLevels: [Inherited]?
        var which: Which { Which(block ?? "", address ?? "", onSide ?? .middle) }
    }
    private struct Genes: Decodable { struct Block: Decodable { var block: String, sprouts: [Record]? }; var blocks: [Block] }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Key.self); func records(_ k: Key) throws -> [Record] { try c.decodeIfPresent([Record].self, forKey: k) ?? [] }
        began = try c.decodeIfPresent(Double.self, forKey: .beganSecond) ?? 0; hatched = try c.decodeIfPresent(Double.self, forKey: .hatchedSecond); states = try c.decodeIfPresent([String: Double].self, forKey: .stateLevels) ?? [:]; traits = try c.decodeIfPresent([String: Double].self, forKey: .traitLevels) ?? [:]
        parts = try records(.bodyParts).map { r in
            var p = Part(r.which); p.region = r.onRegion; p.sprout = r.onSprout; p.along = r.along ?? 0; p.around = r.around ?? 0; p.leaning = r.leaning ?? 0; p.turned = r.turned ?? 0; p.rolled = r.rolled ?? 0
            for m in r.measures ?? [] { p.measures[bare(m.channel)] = m.level }; for e in r.evidence ?? [] { p.evidence[bare(e.direction)] = e.gathered }; return p
        }
        for r in try records(.committedMeasures) { settled[r.which, default: [:]][bare(r.channel ?? "")] = r.level }; for r in try records(.committedDirections) { went[r.which] = bare(r.direction ?? "") }
        for r in try records(.committedJoins) { joins.append(Join(r.which, Which(r.joinedBlock ?? "", r.joinedAddress ?? "", r.joinedSide ?? .middle))) }
        // What it grows toward: of each block the variant that its scaffolds name, or what lies halfway between both.
        let sets = try [Key.firstSet, .secondSet].map { try c.decodeIfPresent(Genes.self, forKey: $0)?.blocks ?? [] }
        func variant(_ set: Int, _ block: String) -> [String: [String: Level]] { var all: [String: [String: Level]] = [:]; for s in sets[set].first(where: { bare($0.block) == block })?.sprouts ?? [] { for l in s.inheritedLevels ?? [] { all[s.address ?? "", default: [:]][bare(l.quality)] = Level(l.level, starts: l.startingLevel) } }; return all }
        for s in try records(.scaffolds) {
            let b = bare(s.block ?? ""); if s.grownFrom != "Both" { sprouts[b] = variant(s.grownFrom == "Second" ? 1 : 0, b); continue }
            sprouts[b] = variant(0, b).merging(variant(1, b)) { $0.merging($1) { x, y in Level(x.level, starts: x.starts ?? y.starts) } }
            for (a, l) in variant(0, b) { for (k, x) in l { if let y = variant(1, b)[a]?[k] { sprouts[b]![a]![k] = Level(halfway(x.level, y.level, round: word(k) == "hue" || word(k) == "markHue"), starts: x.starts ?? y.starts) } } }
        }
    }
}
/// What lies halfway between two, on a circle by the shorter way from the lower of them.
private func halfway(_ a: Double, _ b: Double, round: Bool) -> Double { a == b ? a : round ? turn(min(a, b) + ((max(a, b) - min(a, b) + 0.5).truncatingRemainder(dividingBy: 1) - 0.5) / 2) : (a + b) / 2 }
