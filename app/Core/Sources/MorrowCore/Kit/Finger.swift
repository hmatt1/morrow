// A finger on the country itself, the same in all ten: on the ground, in plants and in water. It is seen in the next picture, whatever life says of it later.
//
//   world.finger(at: (x, y))   it is there in the picture, 0 to 1 from its left and its top, or has come there; nil: it is gone
//
// Plants part along its way and close again behind it, and a ring runs outward through them from where it came down (`finger_at` in Look.h). Something flies up that
// belongs there: seeds, snow, sand, sparks, drops (`Turf`). Snow and sand keep its line. Water has rings from it. What a country does beyond that is its own
// (`Scenery.ring` and `Scenery.line`), and how it sounds is in Sounds/Fingers.swift.
import Foundation

/// What a country's ground gives when it is touched.
struct Turf: Sendable {
    /// How it sounds, in the order of `Fingers.all`.
    enum Kind: Int, Sendable { case grass, moss, snow, sand, stone, ember, water, puff, rock, leaf, light, cloud, bone }
    let kind: Kind
    /// What flies up, in two pairs of tones, as in `Guest`, and how large it is.
    let tones: [(String, String)], size: Double
    /// How much of it there is at a touch. light: it drifts off with the wind and doesn't fall. glows: it has its own light.
    var many = 6, light = false, glows = false
    /// Its tracks stay for a while: a finger draws in it.
    var keeps = false

    static func of(_ id: String) -> Turf {
        switch id {
        case "marsh": Turf(kind: .moss, tones: [("#eef7b4", "#8fbf96"), ("#ffe9a0", "#d8b070")], size: 0.04, light: true)
        case "wood": Turf(kind: .moss, tones: [("#dcec94", "#7da065"), ("#e8a860", "#8a5448")], size: 0.045, light: true)
        case "high": Turf(kind: .grass, tones: [("petal", "petal2"), ("#fffdf2", "#a9c0ec")], size: 0.05, light: true)
        case "rain": Turf(kind: .grass, tones: [("#b8e890", "#4f9a78"), ("#eefaf4", "#9cc4d0")], size: 0.045, light: true)
        case "snow": Turf(kind: .snow, tones: [("#ffffff", "#c4d4f6"), ("#fff4e6", "#b0c2ee")], size: 0.042, many: 11, keeps: true)
        case "tide": Turf(kind: .sand, tones: [("#fff0cc", "#c89a98"), ("#e8b888", "#8f6280")], size: 0.026, many: 10, keeps: true)
        case "bones": Turf(kind: .sand, tones: [("#fff6dc", "#b8a4cc"), ("#f4cf96", "#9a78a8")], size: 0.026, many: 10, keeps: true)
        case "canyon": Turf(kind: .stone, tones: [("#ffdcb8", "#b8808c"), ("#e07a50", "#7a3450")], size: 0.03, many: 7, keeps: true)
        case "heath": Turf(kind: .ember, tones: [("#ffc866", "#ffc866"), ("#ff7a3c", "#ff7a3c")], size: 0.022, many: 8, light: true, glows: true)
        default: Turf(kind: .grass, tones: [("#fffaea", "#d6c8b4"), ("#f6d878", "#b88a48")], size: 0.055, light: true)
        }
    }
}

struct Finger: Sendable {
    /// Where it meets the country, whether that is water, and how wide it is there.
    struct On: Sendable { let at: V3, wet: Bool, wide: Double }
    /// What the country is told of it: it has touched water, or has drawn from one place to another.
    enum Done: Sendable { case ring(V3, Double), line(V3, V3, Double) }

    /// Places it has been at. begins: nothing leads there from the one before.
    private struct Mark: Sendable {
        var x, z, wide: Double, age = 0.0, begins: Bool
        static let stays = 1.15, life = 2.1
        /// How far what grows there is bent: at once, for a second, and then back and a little too far.
        var much: Double { let u = age - Self.stays; return u < 0 ? smooth(-0.02, 0.07, age) : u < 0.55 ? 1 - smooth(0, 0.55, u) : -0.2 * sin(.pi * clamp((u - 0.55) / 0.4)) }
    }
    private struct Burst: Sendable {
        var x, z, wide: Double, age = 0.0
        static let life = 1.2
        private var u: Double { clamp(age / Self.life) }
        var across: Double { wide * 1.25 }
        /// How far it has run, and how strong it still is.
        var far: Double { wide * (0.6 + 7 * (1 - (1 - u) * (1 - u))) }
        var power: Double { 2.4 * (1 - u * u) * smooth(-0.03, 0.03, age) }
    }
    private struct Bit: Sendable { var p, v: V3, age = 0.0, life: Double, size: Double, tone: Int, light: Bool, turn: Double, spin: Double }
    static let marksAtOnce = 12, burstsAtOnce = 3
    private static let bitsAtOnce = 96

    let soil: Turf
    private var marks: [Mark] = [], bursts: [Burst] = [], bits: [Bit] = [], chance = Chance(97)
    private var last: On?, since = 99.0, quick = 0.0, gone = 0.0, waits = 0.0
    /// How often it has come down, on what, and how much it brushes along now, 0 to 1: for the loudspeaker.
    private(set) var taps = 0, on = Turf.Kind.grass, brush = 0.0, struck = Turf.Kind.grass, note = 1.0, force = 1.0
    /// Something else that it has touched, where somebody looks as well, and how long ago.
    private var noticed: (at: V3, ago: Double)?

    init(_ soil: Turf) { self.soil = soil; on = soil.kind }

    /// Where somebody looks because a finger is there, or was a moment ago.
    var sight: V3? { if let n = noticed, n.ago < 2.2, n.ago <= since { return n.at }; return since < 2.2 ? last?.at : nil }
    /// Whether anything of it is to be seen.
    var shows: Bool { !marks.isEmpty || !bursts.isEmpty || !bits.isEmpty }

    /// began: it has come down since the last picture, there. now: it is there.
    mutating func step(_ a: Around, began: On?, now: On?) -> [Done] {
        let dt = a.dt; var done: [Done] = []; since += dt; noticed?.ago += dt
        for i in marks.indices { marks[i].age += dt * (i < marks.count - Self.marksAtOnce + 3 ? 3 : 1) }; for i in bursts.indices { bursts[i].age += dt }; fly(a)
        if marks.contains(where: { $0.age > Mark.life }) { marks.removeAll { $0.age > Mark.life }; if !marks.isEmpty { marks[0].begins = true } }; bursts.removeAll { $0.age > Burst.life }
        let was = last; if let began { down(began, &done) }
        if let now {
            if let from = began ?? (since < dt * 1.5 ? was : nil), from.wet == now.wet, length(now.at - from.at) < 3 { drag(from, now, dt, &done) } else if began == nil { down(now, &done) }
            last = now; since = 0
        } else { quick = 0 }
        brush = toward(brush, clamp(quick / (4 * max(last?.wide ?? 0.2, 0.15)) ), quick > 0 ? 18 : 9, dt); return done
    }
    private mutating func down(_ p: On, _ done: inout [Done]) {
        last = p; since = 0; taps += 1; gone = 0; waits = 0.3; on = p.wet ? .water : soil.kind; struck = on; note = 1; force = 1
        if p.wet { done.append(.ring(p.at, 1.5)); throw_(p, 7, wet: true); return }
        leave(Mark(x: p.at.x, z: p.at.z, wide: p.wide, begins: true)); bursts.append(Burst(x: p.at.x, z: p.at.z, wide: p.wide)); if bursts.count > Self.burstsAtOnce { bursts.removeFirst() }
        throw_(p, soil.many, wet: false); done.append(.ring(p.at, 0.7)); done.append(.line(p.at, p.at, p.wide))
    }
    private mutating func drag(_ from: On, _ p: On, _ dt: Double, _ done: inout [Done]) {
        let far = length(V3(p.at.x - from.at.x, 0, p.at.z - from.at.z)); quick = toward(quick, far / max(dt, 1e-4), 14, dt); gone += far; waits -= dt; on = p.wet ? .water : soil.kind
        if p.wet { // a wake, and drops as soon as it is quick
            if gone > p.wide * 1.1, waits < 0.16 { gone = 0; waits = 0.3; done.append(.ring(p.at, clamp(0.45 + quick * 0.25, 0.45, 1.1))); if quick > 1.2 { throw_(p, 2, wet: true) } }; return
        }
        guard let n = marks.indices.last else { leave(Mark(x: p.at.x, z: p.at.z, wide: p.wide, begins: true)); return }
        let first = marks[n].begins, before = first ? marks[n] : marks[max(0, n - 1)], l = hypot(p.at.x - before.x, p.at.z - before.z)
        if first { if l > 0.04 { leave(Mark(x: p.at.x, z: p.at.z, wide: p.wide, age: 0.07, begins: false)) } else { marks[n].age = min(marks[n].age, 0.5) } } else {
            marks[n].x = p.at.x; marks[n].z = p.at.z; marks[n].wide = p.wide; marks[n].age = min(marks[n].age, 0.5); if l > p.wide * 1.6 { leave(Mark(x: p.at.x, z: p.at.z, wide: p.wide, age: 0.07, begins: false)) }
        }
        if far > 1e-3 { done.append(.line(from.at, p.at, p.wide)) }; if gone > p.wide * 0.9 { gone = 0; throw_(p, soil.light ? 1 : 2, wet: false) }
    }
    /// It has touched something that stands there: a wall, a seed head. wide: how wide the finger is there. bits: how much comes off it, and whether that is water.
    mutating func strike(_ p: V3, _ kind: Turf.Kind, wide: Double, bits: Int = 0, wet: Bool = false, note: Double = 1, force: Double = 1) { taps += 1; struck = kind; self.note = note; self.force = force; notice(p); if bits > 0 { throw_(On(at: p, wet: wet, wide: wide), bits, wet: wet) } }
    /// The country has done something like that by itself: it is heard, but softly, and nobody has touched anything.
    mutating func sign(_ s: Sign, wide: Double) { taps += 1; struck = s.kind; note = s.note; force = 0.35; if s.pressed { leave(Mark(x: s.at.x, z: s.at.z, wide: wide, begins: true)) }; if s.bits > 0 { throw_(On(at: s.at, wet: s.wet, wide: wide), s.bits, wet: s.wet) } }
    /// Somebody looks there.
    mutating func notice(_ p: V3) { noticed = (p, 0) }
    /// Seeds let go there, and go that way.
    mutating func scatter(_ p: V3, _ n: Int, _ way: V3, size: Double) {
        for _ in 0..<n { let d = normalize(V3(chance.next(-1, 1), chance.next(-0.8, 1), chance.next(-1, 1)) + V3(0, 1e-3, 0)), b = chance.next(0, 2 * .pi)
            bits.append(Bit(p: p + d * (size * chance.next(0.1, 0.19)), v: d * chance.next(0.3, 0.9) + way * chance.next(0.6, 2.2) + V3(0, chance.next(0.2, 0.9), 0), life: chance.next(2.4, 4.6), size: soil.size * chance.next(0.75, 1.1), tone: 0, light: true, turn: b, spin: chance.next(-3, 3))) }
        if bits.count > Self.bitsAtOnce { bits.removeFirst(bits.count - Self.bitsAtOnce) }
    }
    private mutating func leave(_ m: Mark) { marks.append(m); if marks.count > Self.marksAtOnce { marks.removeFirst(); marks[0].begins = true } }

    private mutating func throw_(_ p: On, _ n: Int, wet: Bool) {
        let large = clamp(p.wide / 0.24, 0.8, 2.4) // from farther off it has to be larger, or nobody sees it
        for _ in 0..<n {
            let b = chance.next(0, 2 * .pi), out = V3(cos(b), 0, sin(b)), light = soil.light && !wet, up = light ? chance.next(0.7, 1.5) : chance.next(1.1, 2.3), r = chance.next(0.1, 0.6)
            bits.append(Bit(p: p.at + out * (r * p.wide) + V3(0, light && !soil.glows ? 0.22 : 0.03, 0), v: (out * (light ? chance.next(0.2, 0.7) : chance.next(0.35, 1)) + V3(0, up, 0)) * large.squareRoot(), life: light ? chance.next(1.5, 3) : 1.2,
                            size: (wet ? 0.03 : soil.size) * large * chance.next(0.7, 1.25), tone: wet ? 2 : chance.next() < 0.3 ? 1 : 0, light: light, turn: b, spin: chance.next(-4, 4)))
        }
        if bits.count > Self.bitsAtOnce { bits.removeFirst(bits.count - Self.bitsAtOnce) }
    }
    private mutating func fly(_ a: Around) {
        for i in bits.indices {
            var b = bits[i]; b.age += a.dt; b.turn += b.spin * a.dt
            if b.light { let w = a.wind.at(b.p.x, b.p.z), to = V3(w.x * 1.6, soil.glows ? 0.5 : 0.16 * sin(b.age * 3 + b.spin), w.z * 1.6); b.v += (to - b.v) * (1 - exp(-a.dt * 2.2)) } else { b.v.y -= 7.5 * a.dt }
            b.p += b.v * a.dt; if !b.light, b.v.y < 0, b.p.y < a.land.y(b.p.x, b.p.z) { b.age = b.life }; bits[i] = b
        }
        bits.removeAll { $0.age >= $0.life }
    }

    // What is to be seen of it.

    func tell(_ f: inout Frame) {
        guard !marks.isEmpty || !bursts.isEmpty else { return }
        func mark(_ i: Int) -> F4 { guard i < marks.count else { return .zero }; let m = marks[i]; return F4(Float(m.x), Float(m.z), Float(m.begins ? -m.wide : m.wide), Float(m.much)) }
        func burst(_ i: Int) -> F4 { guard i < bursts.count else { return .zero }; let b = bursts[i]; return F4(Float(b.x), Float(b.z), Float(b.far), Float(b.power)) }
        f.mark = (mark(0), mark(1), mark(2), mark(3), mark(4), mark(5), mark(6), mark(7), mark(8), mark(9), mark(10), mark(11)); f.burst = (burst(0), burst(1), burst(2))
        f.burst_wide = F4(Float(bursts.first?.across ?? 1), Float(bursts.count > 1 ? bursts[1].across : 1), Float(bursts.count > 2 ? bursts[2].across : 1), 0)
        // A circle round all of it: outside of that no plant has to ask.
        let round = marks.map { ($0.x, $0.z, $0.wide * 3.6) } + bursts.map { ($0.x, $0.z, $0.far + $0.across * 2.5) }, x = round.map(\.0), z = round.map(\.1), c = ((x.min()! + x.max()!) / 2, (z.min()! + z.max()!) / 2)
        f.touched = F4(Float(c.0), Float(c.1), Float(round.map { hypot($0.0 - c.0, $0.1 - c.1) + $0.2 }.max()!), 0)
    }
    /// For both pieces: what drifts, and what falls. Four rows each, as `There.rows`.
    func lists() -> [[F4]] {
        func rows(_ l: [Bit]) -> [F4] { l.flatMap { b -> [F4] in
            let s = b.size * smooth(0, 0.05, b.age) * (1 - smooth(b.life * 0.65, b.life, b.age)), t = Turn(axis: V3(0, 1, 0), angle: b.turn) * Turn(axis: V3(1, 0, 0), angle: b.light ? 0.5 * sin(b.turn) : b.turn)
            return [row(b.p, s), F4(t.v), .zero, F4(Float(There.sets - 3) + Float(b.tone) / Float(There.tones), 0, 0, 0)]
        } }
        let seeds = soil.light && !soil.glows; return [rows(seeds ? bits.filter(\.light) : []), rows(seeds ? bits.filter { !$0.light } : bits)]
    }
    static func pieces(_ each: (Mesh, Way, Item.Shadow, Bool) -> Void) { each(.seedling, There.way, .none, false); each(.crumb, There.way, .none, false) }
}

extension Mesh {
    /// A seed with a small umbrella.
    static let seedling: Mesh = one([thorn(V3(0, -1, 0), V3(0, 0.25, 0), 0.16, end: 0.05, 3).cut(0)] + (0..<5).map { i in let a = Double(i) / 5 * 2 * .pi, d = V3(sin(a), 0, cos(a)), s = V3(d.z, 0, -d.x) * 0.3; return leaf([V3(0, 0.2, 0), d * 0.95 + V3(0, 0.62, 0) - s, d * 1.1 + V3(0, 0.75, 0), d * 0.95 + V3(0, 0.62, 0) + s]).cut(0) })
    /// A little of anything.
    static let crumb: Mesh = egg(.zero, V3(1, 0.9, 1), 6, 4).cut(0)
}
