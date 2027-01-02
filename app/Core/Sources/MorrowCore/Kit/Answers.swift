// How a thing answers a tap, by what it is made of: leaves come down, a splinter jumps off, somebody small flies up or runs out from under it. Small, quick, over
// in two or three seconds, and never the same answer twice running from one material. TAPS.md has the list.
//
// All of it is drawn like what lives there (Kit/There.metal), so no shader is new: a few shapes of one pair of tones each, and five pairs of tones that are free
// among those the shader is told.
import Foundation

struct Answers: Sendable {
    /// What flies about. Each is one mesh, in the order of `pieces` and `lists`.
    enum Shape: Int, Sendable, CaseIterable { case leaf, chip, puff, wings, cone, runner, eyes }
    /// It falls, jumps once and lies; comes down turning like a leaf; drifts off with the wind; flies up and away; runs off over the ground; goes straight, as a star does; or is there, looks, blinks once, and isn't there any more.
    enum Goes: Sendable { case falls, flutters, drifts, flies, runs, shoots, looks }
    /// In which colors: its own, or those of something else that was there.
    enum Ink: Sendable { case own, leaf, beast, pale, water, dust, spark }
    struct Part: Sendable {
        let shape: Shape, way: Goes, many: Int, size: Double, ink: Ink
        /// How much higher than the finger it begins, and how far to each side.
        var up = 0.0, wide = 0.12
        /// How much quicker than others of its kind, how much later than the finger, and whether it comes from the foot of the thing.
        var quick = 1.0, late = 0.0, foot = false
        /// To which side it goes: 1 to our right, -1 to our left, 0 to either.
        var side = 0.0
        init(_ shape: Shape, _ way: Goes, _ many: Int, _ size: Double, _ ink: Ink = .own, up: Double = 0, wide: Double = 0.12, quick: Double = 1, late: Double = 0, foot: Bool = false, side: Double = 0) {
            self.shape = shape; self.way = way; self.many = many; self.size = size; self.ink = ink; self.up = up; self.wide = wide; self.quick = quick; self.late = late; self.foot = foot; self.side = side
        }
    }
    struct Tone: Sendable, Equatable { let lit, dim: String; var glows = false }
    /// What there was to notice about an answer, for whoever lives there: it sounded, something came down or moved, or somebody fled. Of several the last one counts.
    enum Came: Int, Sendable, Comparable {
        case sounds, falls, flees
        static func < (a: Came, b: Came) -> Bool { a.rawValue < b.rawValue }
        /// By its name in the ontology.
        var act: Act { switch self { case .sounds: Act(rawValue: "Action_TouchSounds"); case .falls: Act(rawValue: "Action_TouchFalls"); case .flees: Act(rawValue: "Action_TouchFlees") } }
        static let all: Set<Act> = [Came.sounds.act, Came.falls.act, Came.flees.act]
    }
    /// By what it does, and not by what it is: somebody small is in it, or something comes down that isn't only water.
    static func came(_ parts: [Part]) -> Came { parts.contains { $0.ink == .beast || $0.shape == .eyes } ? .flees : parts.contains { [.falls, .flutters].contains($0.way) && $0.ink != .water } ? .falls : .sounds }

    /// The answers of each material. At least three, so that there is always another one.
    static func replies(_ m: Matter) -> [[Part]] {
        switch m {
        case .wood: [
            [Part(.leaf, .flutters, 3, 0.055, .leaf, up: 0.7, wide: 0.35), Part(.chip, .falls, 3, 0.018)],
            [Part(.cone, .falls, 1, 0.05, up: 0.8, wide: 0.2), Part(.leaf, .flutters, 1, 0.045, .leaf, up: 0.8, wide: 0.2, late: 0.1)],
            [Part(.wings, .flies, 1, 0.1, .beast, up: 0.25, late: 0.12), Part(.leaf, .flutters, 2, 0.05, .leaf, up: 0.5, wide: 0.3, late: 0.15)],
            [Part(.runner, .runs, 1, 0.045, .beast, late: 0.15, foot: true), Part(.chip, .falls, 4, 0.016)],
        ]
        case .stone: [
            [Part(.chip, .falls, 5, 0.02), Part(.puff, .drifts, 2, 0.03, .dust, quick: 0.6)],
            [Part(.runner, .runs, 1, 0.05, .beast, late: 0.18, foot: true), Part(.chip, .falls, 2, 0.016)],
            [Part(.chip, .falls, 1, 0.045, quick: 0.8), Part(.chip, .falls, 3, 0.015, late: 0.05)],
            [Part(.puff, .drifts, 4, 0.032, .dust, quick: 0.7), Part(.wings, .flies, 1, 0.08, .beast, late: 0.2, foot: true)],
        ]
        case .leaf: [
            [Part(.leaf, .flutters, 5, 0.045, up: 0.05, wide: 0.22)],
            [Part(.wings, .flies, 1, 0.085, .beast, late: 0.08), Part(.leaf, .flutters, 2, 0.04)],
            [Part(.chip, .falls, 6, 0.014, .water, wide: 0.2, quick: 0.6)], // it had dew on it
            [Part(.runner, .runs, 1, 0.04, .beast, late: 0.1, foot: true), Part(.leaf, .flutters, 2, 0.04)],
        ]
        case .flower: [
            [Part(.leaf, .flutters, 5, 0.032, wide: 0.1)],
            [Part(.puff, .drifts, 7, 0.013, .pale, wide: 0.08)],
            [Part(.wings, .flies, 1, 0.07, .beast, late: 0.06), Part(.leaf, .flutters, 2, 0.03)],
        ]
        case .reed: [
            [Part(.puff, .drifts, 9, 0.014, .pale, wide: 0.08)],
            [Part(.wings, .flies, 1, 0.09, .beast, late: 0.1), Part(.puff, .drifts, 3, 0.013, .pale)],
            [Part(.leaf, .flutters, 3, 0.05), Part(.chip, .falls, 3, 0.013, .water)],
        ]
        case .mushroom: [
            [Part(.puff, .drifts, 10, 0.012, .pale, wide: 0.1, quick: 0.7)],
            [Part(.runner, .runs, 1, 0.045, .beast, late: 0.1, foot: true), Part(.puff, .drifts, 4, 0.012, .pale)],
            [Part(.chip, .falls, 4, 0.015), Part(.puff, .drifts, 3, 0.012, .pale)],
        ]
        case .shell, .ice: [
            [Part(.chip, .falls, 5, 0.014, .water)],
            [Part(.chip, .falls, 4, 0.016)],
            [Part(.runner, .runs, 1, 0.045, .beast, late: 0.12, foot: true), Part(.chip, .falls, 2, 0.013, .water)],
        ]
        case .ember: [
            [Part(.chip, .drifts, 7, 0.012, .spark, quick: 1.4)],
            [Part(.puff, .drifts, 4, 0.035, .dust), Part(.chip, .drifts, 3, 0.011, .spark)],
            [Part(.chip, .falls, 5, 0.013, .spark, quick: 1.2)],
        ]
        case .steam: [
            [Part(.puff, .drifts, 5, 0.06, .pale, wide: 0.25, quick: 1.3)],
            [Part(.puff, .drifts, 1, 0.13, .pale, quick: 0.9), Part(.puff, .drifts, 2, 0.05, .pale, wide: 0.25, late: 0.15)],
            [Part(.chip, .falls, 5, 0.014, .water, wide: 0.2), Part(.puff, .drifts, 2, 0.06, .pale)],
        ]
        case .bone: [
            [Part(.puff, .drifts, 4, 0.03, .dust, quick: 0.7), Part(.chip, .falls, 2, 0.015)],
            [Part(.runner, .runs, 1, 0.045, .beast, late: 0.18, foot: true), Part(.chip, .falls, 3, 0.014, .dust)],
            [Part(.chip, .falls, 5, 0.018)],
            [Part(.wings, .flies, 1, 0.08, .beast, late: 0.2), Part(.puff, .drifts, 2, 0.028, .dust)],
        ]
        case .water: [
            [Part(.chip, .falls, 6, 0.016, .water)],
            [Part(.chip, .falls, 1, 0.03, .water, quick: 1.4), Part(.chip, .falls, 3, 0.013, .water, late: 0.1)],
            [Part(.puff, .drifts, 4, 0.02, .pale, quick: 0.6)],
        ]
        case .cloud: [
            [Part(.puff, .drifts, 4, 0.09, .pale, wide: 0.35, quick: 0.6)],
            [Part(.wings, .flies, 2, 0.085, .beast, wide: 0.3, quick: 0.9)],
            [Part(.chip, .falls, 7, 0.014, .water, wide: 0.35, quick: 0.3)],
            [Part(.puff, .drifts, 1, 0.13, .pale, quick: 0.5), Part(.wings, .flies, 1, 0.08, .beast, late: 0.25)],
        ]
        case .star: [
            [Part(.chip, .shoots, 1, 0.022, .spark), Part(.chip, .shoots, 1, 0.013, .spark, late: 0.05)],
            [Part(.chip, .falls, 4, 0.013, .spark, wide: 0.2, quick: 0.4)],
            [Part(.chip, .shoots, 3, 0.014, .spark, wide: 0.5, quick: 0.8)],
        ]
        case .disc: [
            [Part(.puff, .drifts, 3, 0.08, .pale, wide: 0.3, quick: 0.5)],
            [Part(.wings, .flies, 3, 0.08, .beast, up: -0.25, wide: 0.35)],
            [Part(.wings, .flies, 1, 0.12, .beast, up: -0.2), Part(.puff, .drifts, 1, 0.09, .pale, quick: 0.4)],
        ]
        case .snow: [
            [Part(.puff, .drifts, 4, 0.035, .pale, quick: 0.6), Part(.chip, .falls, 5, 0.016, .pale)],
            [Part(.chip, .falls, 8, 0.017, .pale, wide: 0.22, quick: 0.5)],
            [Part(.wings, .flies, 1, 0.09, .beast, late: 0.1), Part(.chip, .falls, 4, 0.016, .pale)],
        ]
        case .sand, .earth: [
            [Part(.chip, .falls, 7, 0.014)],
            [Part(.runner, .runs, 1, 0.045, .beast, late: 0.12), Part(.chip, .falls, 3, 0.012)],
            [Part(.puff, .drifts, 4, 0.026, .dust, quick: 0.6)],
        ]
        case .hill: [
            [Part(.wings, .flies, 5, 0.06, .beast, wide: 0.4, quick: 0.8)],
            [Part(.puff, .drifts, 3, 0.055, .dust, wide: 0.25, quick: 0.4)],
            [Part(.wings, .flies, 2, 0.065, .beast, wide: 0.3, quick: 0.9), Part(.chip, .falls, 3, 0.016, .dust)],
        ]
        case .beast: [
            [Part(.puff, .drifts, 3, 0.022, .dust, quick: 0.6)],
            [Part(.chip, .falls, 4, 0.012, .dust)],
            [Part(.puff, .drifts, 1, 0.035, .dust, quick: 0.5), Part(.chip, .falls, 2, 0.011, .dust)],
        ]
        }
    }

    private struct Bit: Sendable {
        let shape: Shape, way: Goes, pot: Int, size, life, phase: Double
        var p, v: V3, age: Double, turn: V3, spin: V3
        /// How often it has met the ground, and whether there is any under it.
        var met = 0, ground: Bool
    }
    static let atOnce = 72
    /// Pairs of tones, counted through all sets, that nothing else in `There.tell` uses: the last two of what a finger throws up, and the last three of what a gust carries.
    static let free = [(There.sets - 3) * There.tones + 3, (There.sets - 3) * There.tones + 4, (There.sets - 2) * There.tones + 2, (There.sets - 2) * There.tones + 3, (There.sets - 2) * There.tones + 4]
    /// Before the tones there are so many rows of the weather's (`Weather.told`).
    static let before = 6

    private var bits: [Bit] = [], pots: [Tone?] = Array(repeating: nil, count: free.count), last: [Matter: Int] = [:], chance = Chance(41)
    /// Which answer it was, for tests.
    private(set) var latest: (matter: Matter, which: Int)?
    var shows: Bool { bits.contains { $0.age >= 0 } }

    /// wide: how wide a finger is there, so that from farther off all of it is larger, or nobody would see it. ground: whether the land is under it.
    @discardableResult mutating func answer(_ q: Asked, wide: Double, eye: V3, country id: String, ground: Bool) -> Came {
        let all = Self.replies(q.matter); var n = Int(chance.next() * Double(all.count)); if n == last[q.matter] { n = (n + 1) % all.count }; last[q.matter] = n; latest = (q.matter, n)
        give(all[n], at: q.at, q.matter, wide: wide, eye: eye, country: id, ground: ground); return Self.came(all[n])
    }
    /// These, there. m: what their own color is that of.
    mutating func give(_ parts: [Part], at: V3, _ m: Matter, wide: Double, eye: V3, country id: String, ground: Bool) {
        let s = pow(max(0.7, wide / 0.24), 0.85), to = V3(eye.x - at.x, 0, eye.z - at.z), us = length(to) > 1e-6 ? normalize(to) : V3(0, 0, 1), side = V3(us.z, 0, -us.x)
        for p in parts {
            let pot = inPot(Self.tone(p.ink, m, id)), either = chance.next() < 0.5 ? -1.0 : 1
            for k in 0..<p.many { put(p, pot, at, s, us, side, p.side != 0 ? p.side : k % 2 == 1 ? -either : either, ground) }
        }
        if bits.count > Self.atOnce { bits.removeFirst(bits.count - Self.atOnce) }
    }
    private mutating func put(_ p: Part, _ pot: Int, _ from: V3, _ s: Double, _ us: V3, _ side: V3, _ way: Double, _ ground: Bool) {
        let across = chance.next(-1, 1) * p.wide * s, up = (p.up + chance.next(-0.3, 0.3) * p.wide) * s; var at: V3 = from + side * across
        at += us * ((p.foot && ground ? 0.1 : 0.07) * s); if !(p.foot && ground) { at.y += up } // from its foot it is put on the ground in its first step
        let fast = pow(s, 0.6) * p.quick; var v = V3.zero, life = 1.3
        /// Towards us, to one side, and up.
        func go(_ near: Double, _ aside: Double, _ rise: Double) { v = us * near; v += side * aside; v.y += rise }
        switch p.way {
        case .falls: go(chance.next(0.15, 0.6), chance.next(-0.6, 0.6), p.up > 0.3 ? 0 : chance.next(0.7, 1.5)); life = chance.next(1.2, 1.7)
        case .flutters: go(chance.next(0.05, 0.3), chance.next(-0.35, 0.35), chance.next(0, 0.35)); life = chance.next(2.2, 3.2)
        case .drifts: go(chance.next(0.05, 0.3), chance.next(-0.4, 0.4), chance.next(0.35, 0.8)); life = chance.next(1.3, 2.4)
        case .flies: go(chance.next(-0.1, 0.35), way * chance.next(0.6, 1.1), chance.next(1, 1.5)); life = chance.next(2, 2.8)
        case .runs: go(chance.next(0.1, 0.5), way * chance.next(0.7, 1), 0); life = chance.next(1.4, 2)
        case .shoots: go(0, way * chance.next(3, 4.2), -chance.next(1.2, 2)); life = chance.next(0.6, 0.85)
        case .looks: life = chance.next(1.7, 2.1)
        }
        bits.append(Bit(shape: p.shape, way: p.way, pot: pot, size: p.size * s * chance.next(0.8, 1.2), life: life, phase: chance.next(0, 6.283), p: at, v: v * fast, age: -p.late - chance.next(0, 0.04),
            turn: p.way == .looks ? V3(0, atan2(us.x, us.z), 0) : V3(chance.next(0, 6.283), chance.next(0, 6.283), 0), spin: V3(chance.next(-5, 5), chance.next(-3, 3), chance.next(-4, 4)), ground: ground))
    }
    /// Those of these tones, or the first that nobody uses any more, or else whatever comes first.
    private mutating func inPot(_ t: Tone) -> Int {
        if let i = pots.firstIndex(of: t) { return i }
        let used = Set(bits.map(\.pot)), i = pots.indices.first { !used.contains($0) } ?? 0; pots[i] = t; return i
    }

    mutating func step(_ a: Around) {
        guard !bits.isEmpty else { return }; let dt = a.dt
        for i in bits.indices {
            var b = bits[i]; b.age += dt; guard b.age > 0 else { bits[i] = b; continue }
            let low = b.ground ? a.land.y(b.p.x, b.p.z) : -.infinity
            switch b.way {
            case .falls:
                if b.met < 3 { b.v.y -= 7.5 * dt * max(1, b.size / 0.05).squareRoot(); b.p += b.v * dt; b.turn += b.spin * dt }
                if b.p.y < low + b.size * 0.4, b.v.y < 0 { b.p.y = low + b.size * 0.4; b.met += 1; b.v = V3(b.v.x * 0.55, -b.v.y * 0.32, b.v.z * 0.55); b.spin *= 0.6 }
            case .flutters:
                let w = a.wind.at(b.p.x, b.p.z), to = V3(w.x * 0.9 + 0.3 * sin(b.age * 3.4 + b.phase), -0.55, w.z * 0.9 + 0.3 * cos(b.age * 2.7 + b.phase))
                if b.p.y > low + 0.015 { b.v += (to - b.v) * (1 - exp(-dt * 2.4)); b.p += b.v * dt; let roll = V3(1.6 * cos(b.age * 3.4 + b.phase), 1.1, 1.2 * sin(b.age * 2.9 + b.phase)); b.turn += roll * dt } else { b.p.y = low + 0.015; b.turn.x = 0; b.turn.z = 0 }
            case .drifts:
                let w = a.wind.at(b.p.x, b.p.z), to = V3(w.x * 1.4, 0.18, w.z * 1.4); b.v += (to - b.v) * (1 - exp(-dt * 1.9)); b.p += b.v * dt; b.turn += b.spin * (dt * 0.3)
            case .flies:
                // It sets out in a hurry, and then looks where it is going.
                let k = 1 + 0.5 * b.age, bend = V3(-b.v.z, 0, b.v.x) * (0.9 * sin(b.age * 2.1 + b.phase)); b.v += bend * dt; b.p += b.v * (k * dt); b.p.y += 0.25 * sin(b.age * 9 + b.phase) * dt; b.turn = V3(0, atan2(b.v.x, b.v.z), 0)
            case .runs:
                let stops = sin(b.age * 5.5 + b.phase) > -0.55 ? 1.0 : 0, bend = V3(-b.v.z, 0, b.v.x) * (1.6 * sin(b.age * 4 + b.phase)); b.v += bend * dt; b.p += b.v * (stops * dt); b.turn = V3(0, atan2(b.v.x, b.v.z), 0); if b.ground { b.p.y = a.land.y(b.p.x, b.p.z) }
            case .shoots: b.p += b.v * dt
            case .looks: break
            }
            bits[i] = b
        }
        bits.removeAll { $0.age >= $0.life }
    }

    // What is to be seen of it.

    /// One list for each shape, four rows each, as `There.rows`.
    func lists() -> [[F4]] { Shape.allCases.map { s in bits.filter { $0.shape == s && $0.age >= 0 }.flatMap(rows) } }
    private func rows(_ b: Bit) -> [F4] {
        let s = b.size * smooth(0, 0.07, b.age + 0.02) * (1 - smooth(b.life * 0.78, b.life, b.age)); var t = Turn(axis: V3(0, 1, 0), angle: b.turn.y), m = F4.zero
        switch b.way {
        case .flies: t = t * Turn(axis: V3(1, 0, 0), angle: -0.35); m.x = Float(0.25 + 0.85 * sin(b.age * 34 + b.phase))
        case .runs: m.y = Float(0.6 * sin(b.age * 38 + b.phase))
        case .looks: if b.age > 0.8, b.age < 0.9 { return [] }
        default: t = t * Turn(axis: V3(1, 0, 0), angle: b.turn.x) * Turn(axis: V3(0, 0, 1), angle: b.turn.z)
        }
        return [row(b.p, max(0, s)), F4(t.v), m, F4(Float(Double(Self.free[b.pot]) / Double(There.tones)), 0, 0, 0)]
    }
    static func pieces(_ each: (Mesh, Way, Item.Shadow, Bool) -> Void) { for s in Shape.allCases { each(mesh(s), There.way, .none, false) } }
    static func mesh(_ s: Shape) -> Mesh { switch s { case .leaf: .looseLeaf; case .chip: .chipOff; case .puff: .puff; case .wings: .smallWings; case .cone: .smallCone; case .runner: .smallRunner; case .eyes: .twoEyes } }

    /// Puts its tones where the shader looks for them. told: the weather's rows, and then two for each pair (`There.tell`).
    func dye(_ told: inout [F4], _ c: Country, _ hour: Double, _ w: Weather) {
        for (i, t) in pots.enumerated() {
            guard let t else { continue }; let k = Self.before + Self.free[i] * 2; guard k + 1 < told.count else { continue }
            told[k] = ink(t.lit, t.glows, c, hour, w); told[k + 1] = ink(t.dim, t.glows, c, hour, w)
        }
    }
    /// A color as it is, or one of the country's by its name. The last number as in `There.tell`.
    private func ink(_ s: String, _ glows: Bool, _ c: Country, _ hour: Double, _ w: Weather) -> F4 { s.hasPrefix("#") ? row(w.tint(light(s), hour: hour), glows ? 1 : 0) : row(c.color(s, hour), glows ? 1 : 0.3) }
}

/// What a country throws up by itself, of the same shapes: where, of what its own color is, and which.
struct Thrown: Sendable {
    let at: V3, matter: Matter, parts: [Answers.Part]
    init(_ at: V3, _ matter: Matter, _ parts: [Answers.Part]) { self.at = at; self.matter = matter; self.parts = parts }
}
/// What stands out has a surprise of its own: the first time, and then every fourth. In between it answers by what it is made of.
struct Seldom: Sendable {
    private var n = 0
    init() {}
    mutating func comes() -> Bool { n += 1; return n % 4 == 1 }
}

extension Answers {
    /// In which tones something flies about that comes off this, there.
    static func tone(_ ink: Ink, _ m: Matter, _ id: String) -> Tone {
        switch ink {
        case .own: own(m, id)
        case .leaf: own(.leaf, id)
        case .beast: beast(id)
        case .pale: pale(id)
        case .water: Tone(lit: "#eafaf8", dim: "#7fb4c8")
        case .dust: dust(id)
        case .spark: m == .star ? Tone(lit: "#fffdf2", dim: "#fffdf2", glows: true) : Tone(lit: "#ffb45c", dim: "#ffb45c", glows: true)
        }
    }
    private static func own(_ m: Matter, _ id: String) -> Tone {
        switch (m, id) {
        case (.wood, "wind"): Tone(lit: "#8a4a3c", dim: "#4a2a3c")
        case (.wood, "wood"), (.wood, "snow"): Tone(lit: "bark", dim: "bark2")
        case (.wood, _): Tone(lit: "#8a5a48", dim: "#43303f")
        case (.stone, "wind"): Tone(lit: "#efe0c0", dim: "#7d8f94")
        case (.stone, "heath"): Tone(lit: "slab", dim: "slab2")
        case (.stone, "rain"): Tone(lit: "bank", dim: "bank2")
        case (.stone, "tide"), (.stone, "canyon"), (.stone, "snow"), (.stone, "high"): Tone(lit: "rock", dim: "rock2")
        case (.leaf, "wind"): Tone(lit: "#2f9a7c", dim: "#1b5a63")
        case (.leaf, "canyon"), (.leaf, "rain"): Tone(lit: "leaf", dim: "leaf2")
        case (.leaf, "wood"): Tone(lit: "fern", dim: "fern2")
        case (.leaf, "snow"): Tone(lit: "fir", dim: "fir2")
        case (.leaf, "marsh"), (.reed, "marsh"): Tone(lit: "reed", dim: "reed2")
        case (.leaf, "heath"), (.leaf, "bones"): Tone(lit: "stem", dim: "stem2")
        case (.leaf, "tide"): Tone(lit: "weed", dim: "weed2")
        case (.leaf, _): Tone(lit: "root", dim: "root2")
        case (.flower, "heath"): Tone(lit: "bell", dim: "bell2")
        case (.flower, "marsh"), (.flower, "high"), (.flower, "bones"): Tone(lit: "petal", dim: "petal2")
        case (.flower, _): Tone(lit: "#fff4e6", dim: "#b9a2d8")
        case (.mushroom, "wood"): Tone(lit: "cap", dim: "cap2")
        case (.bone, "bones"): Tone(lit: "bone", dim: "bone2")
        case (.shell, "tide"): Tone(lit: "shell", dim: "shell2")
        case (.ice, "snow"): Tone(lit: "ice", dim: "ice2")
        case (.sand, _), (.earth, _): Tone(lit: "ground", dim: "ground2")
        default: Tone(lit: "#d8d0c0", dim: "#857f96")
        }
    }
    /// Whoever small lives there.
    private static func beast(_ id: String) -> Tone {
        switch id {
        case "tide": Tone(lit: "#3f6f8c", dim: "#22355c")
        case "marsh": Tone(lit: "#c9a65a", dim: "#6d5a4c")
        case "canyon": Tone(lit: "#5a2c63", dim: "#2c1840")
        case "snow": Tone(lit: "#a8604e", dim: "#5c3352")
        case "wood": Tone(lit: "#4fa6ac", dim: "#2f7488")
        case "heath": Tone(lit: "#3a2f48", dim: "#171222")
        case "rain": Tone(lit: "#c8608c", dim: "#642f64")
        case "high": Tone(lit: "#9a6f9c", dim: "#5f4a80")
        case "bones": Tone(lit: "#7f86bc", dim: "#4d5288")
        default: Tone(lit: "#1f6f72", dim: "#123f52")
        }
    }
    /// Fluff, spores, snow, steam, and what comes loose from a cloud.
    private static func pale(_ id: String) -> Tone { id == "heath" ? Tone(lit: "steam", dim: "steam2") : id == "snow" ? Tone(lit: "#fffaf2", dim: "#a4c0ee") : Tone(lit: "#fffbee", dim: "#c6c8d4") }
    private static func dust(_ id: String) -> Tone {
        switch id {
        case "canyon": Tone(lit: "pale", dim: "pale2")
        case "bones": Tone(lit: "ground", dim: "ground2")
        case "heath": Tone(lit: "#8d7a8e", dim: "#4a3c56")
        case "snow": Tone(lit: "#fffaf2", dim: "#a4c0ee")
        default: Tone(lit: "#e6d8bc", dim: "#9a90a0")
        }
    }
}

// Each of one pair of tones: about 1 large, its nose towards z.
extension Mesh {
    /// A leaf, a petal, a scrap.
    fileprivate static let looseLeaf: Mesh = one([leaf([V3(-1, 0, 0), V3(-0.25, 0.1, 0.42), V3(0.45, 0.06, 0.3), V3(1, 0, 0)]).cut(0), leaf([V3(-1, 0, 0), V3(1, 0, 0), V3(0.45, 0.06, -0.3), V3(-0.25, 0.1, -0.42)]).cut(0)])
    /// A splinter, a pebble, a drop.
    fileprivate static let chipOff: Mesh = crystal().moved { $0 * V3(1, 0.66, 0.84) }.cut(0)
    /// Somebody with two wings, for whoever startles them.
    fileprivate static let smallWings: Mesh = {
        var l = [pod([(-0.62, 0, 0.03, 0.02), (-0.25, 0.01, 0.1, 0.09), (0.12, 0.02, 0.13, 0.12), (0.4, 0.04, 0.09, 0.09), (0.58, 0.03, 0.02, 0.02)], around: 6).cut(0), leaf([V3(-0.05, 0, -0.5), V3(0.05, 0, -0.5), V3(0.16, 0.02, -0.95), V3(-0.16, 0.02, -0.95)]).cut(0)]
        for s in [-1.0, 1] { l.append(leaf([V3(s * 0.06, 0.05, 0.28), V3(s * 0.62, 0.08, 0.34), V3(s * 1.1, 0.06, 0), V3(s * 0.5, 0.04, -0.16), V3(s * 0.06, 0.05, -0.14)]).cut(0, .wing, s, at: V3(s * 0.06, 0.05, 0))) }
        return one(l)
    }()
    /// What a tree lets go of.
    fileprivate static let smallCone: Mesh = pod([(-1, 0, 0.06, 0.06), (-0.7, 0, 0.42, 0.42), (-0.2, 0, 0.56, 0.56), (0.4, 0, 0.42, 0.42), (0.85, 0, 0.16, 0.16), (1, 0, 0.03, 0.03)], around: 7).cut(0)
    /// All that one sees of somebody who looks out of somewhere.
    fileprivate static let twoEyes: Mesh = one([-1.0, 1].map { egg(V3($0 * 0.46, 0, 0), V3(0.26, 0.34, 0.14), 9, 6).cut(0, soft: true) })
    /// Somebody with six legs and no time.
    fileprivate static let smallRunner: Mesh = {
        var l = [egg(V3(0, 0.42, -0.2), V3(0.48, 0.36, 0.66), 8, 5).cut(0, soft: true), egg(V3(0, 0.36, 0.58), V3(0.26, 0.22, 0.26), 6, 4).cut(0, soft: true)]
        for s in [-1.0, 1] { for k in 0..<3 { let z = Double(k) * 0.4 - 0.5, h = V3(s * 0.34, 0.32, z); l.append(thorn(h, V3(s * 0.86, 0, z + (Double(k) - 1) * 0.3), 0.06, end: 0.03).cut(0, .sway, k % 2 == 0 ? s : -s, at: h)) } }
        return one(l)
    }()
}
