// 5 Snow country. A white valley with a frozen river going down it, firs that carry too much, and a sun that never gets high. What happens there: the sky.
//
// Everybody leaves their own line, and it stays until it snows again: then nobody has ever been here. One sees them breathe, and when they are afraid they
// hold their breath. At night lights move in the sky. The word passes a hand over it: at night the lights take on a color that runs out from above whoever
// is there, and by day it lets go of some snow.
import Foundation

/// What the snow country's shaders are told. In memory as the struct of the same name in Morrow/Countries/Snow.metal; a test compares the two.
struct SnowTold: Sendable {
    var print = F4.zero, fir = F4.zero, fir2 = F4.zero, bark = F4.zero, bark2 = F4.zero, rock = F4.zero, rock2 = F4.zero, ice = F4.zero, ice2 = F4.zero, crack = F4.zero, peak = F4.zero, peak2 = F4.zero
    var straw = F4.zero, straw2 = F4.zero, puff = F4.zero, puff2 = F4.zero, flake = F4.zero, song = F4.zero, lit = F4.zero, lit2 = F4.zero, lit3 = F4.zero
    /// Where the picture of all lines lies (`Sheet.told`).
    var sheet = F4.zero
    /// How much there is of the lights, how far an answer has run through them, how strong it is, and how gray it is from snow.
    var lights = F4.zero
    /// A finger that the lights follow: how far round and how high it is, how much they do, and from where round an answer runs.
    var hand = F4.zero
    /// Where on the form of the ground its edge between light and shade lies.
    var edge = F4.zero
    var ring = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
}

struct Snow: Scenery {
    /// From here on it is night, and there are lights.
    static let night = 0.7
    private struct Puff: Sendable { var p = V3(0, -99, 0), v = V3.zero, age = 9.0, life = 1.0, r = 0.0, song = 0.0, s = 0.0 }
    private(set) var sheet: Sheet, rings = Rings(), falls = 0.0, white = 0.0, heard = 0.0, far = 0.0
    private var trail = Trail(), left = 0.0, song = 0.0, puffs = [Puff](repeating: Puff(), count: 36), next = 1.2, n = 0, go = V3.zero, drip = 0.4, chance: Chance, breath: [F4]?, still: V3?, tint = V3(1, 0.68, 0.36)
    private let flakes: [SIMD4<Double>], shadows: [F4], level: Double
    /// Firs near by: x, the height of their foot, z, and how tall.
    private let firs: [SIMD4<Double>]
    /// How often one of them has let its snow go.
    private(set) var shed = 0
    private func wide(_ f: SIMD4<Double>, _ high: Double) -> Double { 0.25 * f.w * max(0, 1 - high / (1.02 * f.w)) }
    func wall(_ o: V3, _ d: V3, _ land: Land) -> Upright? {
        let flat = hypot(d.x, d.z); guard flat > 1e-4 else { return nil }; var best: (t: Double, i: Int)?
        for (i, f) in firs.enumerated() { let t = ((f.x - o.x) * d.x + (f.z - o.z) * d.z) / (flat * flat), q = o + d * t, h = q.y - f.y; if t > 0.8, t < best?.t ?? 26, h > 0.12 * f.w, h < f.w, hypot(q.x - f.x, q.z - f.z) < wide(f, h) + 0.006 * t { best = (t, i) } }
        guard let b = best else { return nil }; let f = firs[b.i], at = o + d * max(0.5, b.t - wide(f, o.y + d.y * b.t - f.y) * 0.9); if let g = land.hit(o, d, far: b.t), length(g - o) < b.t - 0.4 { return nil }; return Upright(at: at, kind: .snow, bits: 12, which: b.i)
    }
    /// A fir that is touched lets its snow go: a small cloud of it comes down, and what has fallen lies before it.
    mutating func down(_ p: V3, on: Beneath, _ a: Around) {
        if on == .wall { drop(p, 1, a) } else if on == .ground, Self.bank(p.x, p.z) < -0.1 { let l = Answers.replies(.ice); gives.append(Thrown(p, .ice, l[chips % l.count])); chips += 1 } // it is snow that lies on ice
    }
    /// How far a place is from the edge of the frozen river: below 0 it is on it. Its middle goes with z, and so does its breadth; the same in Snow.metal.
    static func bank(_ x: Double, _ z: Double) -> Double { abs(x - (0.5 + 2.3 * cos(z * 0.21 - 0.1) * exp(-max(0, -z - 14) * 0.02))) - (1.15 + 0.3 * sin(z * 0.5) + max(0, -z - 6) * 0.03) }
    private var chips = 0, peak = Seldom(), stone = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch (q.name, q.matter) {
        case ("snow_peak", _): // very far off something lets go, and comes down without a sound
            guard peak.comes() else { return false }; gives.append(Thrown(q.at, .snow, [Answers.Part(.puff, .drifts, 5, 0.06, .pale, wide: 0.3, quick: 0.25), Answers.Part(.chip, .falls, 9, 0.02, .pale, wide: 0.3, quick: 0.3)])); return true
        case ("snow_thing", .stone): // it was warm under there
            guard stone.comes() else { return false }; gives.append(Thrown(q.at, .stone, [Answers.Part(.eyes, .looks, 1, 0.05, .pale, wide: 0, late: 0.25), Answers.Part(.chip, .falls, 5, 0.015, .pale)])); return true
        default: return false
        }
    }
    private mutating func drop(_ p: V3, _ much: Double, _ a: Around) {
        guard let f = firs.min(by: { hypot($0.x - p.x, $0.z - p.z) < hypot($1.x - p.x, $1.z - p.z) }) else { return }; shed += 1; let out = normalize(V3(p.x - f.x, 0, p.z - f.z) + V3(1e-3, 0, 0)), s = clamp(f.w / 3, 0.6, 1.5) * (0.6 + 0.4 * much), ground = a.land.y(p.x, p.z)
        for i in 0..<(much < 1 ? 3 : 7) { let k = Double(i), side = V3(out.z, 0, -out.x) * chance.next(-0.3, 0.3) * s; puffs[n % 36] = Puff(p: p + out * 0.08 + side - V3(0, 0.1 * k * s, 0), v: out * chance.next(0.15, 0.4) + V3(0, -chance.next(0.5, 1.1) * s, 0), age: -0.03 * k, life: chance.next(0.9, 1.5), r: chance.next(0.13, 0.22) * s, song: 0, s: chance.next(0.4, 2.2)); n += 1 }
        for k in 0..<(much < 1 ? 1 : 4) { let w = chance.next(0.07, 0.14) * s, x = p.x + out.x * 0.25 + chance.next(-0.3, 0.3) * s, z = p.z + out.z * 0.25 + chance.next(-0.2, 0.2) * s; if p.y - ground < 4 { sheet.put(x, z, Double(k), .hole, w, w * 0.9) } }
    }
    /// By night the lights come down a little to somewhere, and by day a fir lets go of some of its snow.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        if a.hour > Self.night, falls < 0.3, hand.much == 0, let w = s.first(turn, [(0.3, 0.24), (0.7, 0.26), (0.5, 0.22)], { answers(sky: $0, hour: a.hour) ? $0 : nil }) { sky(w, a); hand.rests = 1.15; return Sign(at: s.eye + w * 40, kind: .light) }
        let l = firs.indices.filter { let f = firs[$0]; return s.sees(V3(f.x, f.y + f.w * 0.55, f.z), edge: 0.04) && length(V3(f.x, f.y, f.z) - s.eye) < 24 }.sorted { firs[$0].w / length(V3(firs[$0].x, firs[$0].y, firs[$0].z) - s.eye) > firs[$1].w / length(V3(firs[$1].x, firs[$1].y, firs[$1].z) - s.eye) }; guard !l.isEmpty else { return nil }; let f = firs[l[turn % min(2, l.count)]], h = f.w * 0.55, out = normalize(V3(s.eye.x - f.x, 0, s.eye.z - f.z)), p = V3(f.x, f.y + h, f.z) + out * wide(f, h); drop(p, 0.5, a); return Sign(at: p, kind: .snow, bits: 7)
    }

    init(_ sheet: Sheet, shadows: [F4], firs: [SIMD4<Double>], level: Double, _ c: inout Chance) { self.firs = firs; self.sheet = sheet; self.shadows = shadows; self.level = level; flakes = (0..<620).map { _ in let a = c.next(), b = c.next(), d = c.next(); return SIMD4(a, b, d, c.next()) }; chance = c }

    mutating func stand(_ here: [String: [[Double]]]) {
        // Nobody's line is there but those of that moment: each print as it was put, where, which way, what kind, how broad, how long, how deep.
        if let l = here["prints"] { sheet = Sheet(x: sheet.x, z: sheet.z, wide: sheet.wide); for p in l { if p[7] > sheet.filled { sheet.fill(p[7] - sheet.filled) }; sheet.put(p[0], p[1], p[2], [.pad, .paw, .hole, .furrow, .broom, .hollow, .fan][Int(p[3])], p[4], p[5], p[6]) } }
        breath = here["breath"]?.map { F4(SIMD4($0)) }; rings.stand(here["rings"] ?? [])
        if let s = here["sky"]?.first { falls = s[0]; far = s[1]; heard = s[2] }; if let g = here["go"] { go = V3(g[0][0], g[0][1], g[0][2]); still = V3(g[1][0], g[1][1], g[1][2]) }
        if let f = here["filled"]?.first?.first, f > sheet.filled { sheet.fill(f - sheet.filled) }; if let s = here["song"]?.first { tint = V3(s) }
    }
    /// How much falls now: now and then a flake, always.
    private var falling: Double { max(falls, 0.035, 0.16 * held) }
    private var held = 0.0, room = 0.0, swept = 0.0
    /// What life says: how hard it snows, and whether the sky moves. Until its lights answer again, and whether anybody has looked yet.
    /// There are lights in the sky.
    var lit: Bool { moves || heard > 0.1 }
    private var snows = 0.0, moves = false, again = 0.0, begun = false

    mutating func step(_ a: Around) {
        let dt = a.dt, much = left > 0 ? 1 : snows; begun = true; left = max(0, left - dt); falls += (much - falls) * (1 - exp(-dt * (much > falls ? 0.9 : 0.5))); if falls < 0.004 { falls = 0 }
        // What has fallen lies on whoever stands there, too, and goes again.
        // Where it snows for hours they stay who they are: it lies on them, and they aren't under it.
        white = clamp(white + dt * (falls > 0.35 && (left > 0 || snows == 0 || white < 0.5) ? 0.13 * falls : -0.03), 0, 0.85)
        trail.step(a, &sheet); if falls > 0.35 || sheet.filled > 0 { sheet.fill(dt * 0.2 * max(falls, 0.5)) }
        held = a.cradle?.held ?? 0; if let c = a.cradle { let r = c.gone ? a.size * 0.75 : 0.34 + 0.34 * max(c.held, c.born == nil ? 0 : 1); if sheet.filled < swept { swept = 0 }; if r > room + 0.02 || c.gone && sheet.filled > swept + 0.25 { room = r; swept = sheet.filled; sheet.put(a.at.x, a.at.z, 0.4, .hollow, r, r * 0.9, 1) } } else { room = 0 }
        let w = a.wind.at(a.at.x, a.at.z); go += V3(w.x * 2.4, -(0.5 + 0.5 * falling), w.z * 2.4) * dt
        breathe(a); rings.step(dt); touch(a); follow(dt)
        // The sky has been asked: the color runs out from above them, stays, and goes.
        // On a night when the sky moves by itself it answers now and then, and nobody has to ask.
        if moves, a.hour > Self.night, song == 0 { again -= dt; if again < 0 { far = 0; song = 7; again = chance.next(22, 40) } }
        song = max(0, song - dt); if song > 0 { far = min(1, far + dt * 0.34) }; heard += ((song > 0 ? 1 : 0) - heard) * (1 - exp(-dt * 1.1)); if heard < 0.005, song == 0 { heard = 0; far = 0 }
    }
    /// One sees them breathe, slower the larger they are and quicker when they run, and not at all while they are afraid: it holds its breath.
    private mutating func breathe(_ a: Around) {
        let dt = a.dt, ahead = V3(sin(a.heading), 0, cos(a.heading)), heavy = clamp((a.size - 0.5) / 1.4); next = a.fear > 0.4 ? max(next, 0.15) : next - dt
        if next <= 0 {
            next = mix(2.1, 4.2, heavy) * (a.asleep ? 1.7 : 1) / (1 + clamp(a.speed) * 1.6); let r = clamp(a.size * 0.17 * (a.asleep ? 0.7 : 1), 0.07, 0.3), low = a.land.y(a.at.x, a.at.z) + a.size * (a.asleep ? 0.3 : 0.82), at = V3(a.at.x, low, a.at.z) + ahead * (a.nose + 0.05), v = ahead * (0.5 + a.size * 0.5) + V3(0, 0.12, 0), life = mix(1.7, 2.6, heavy)
            for i in 0..<3 { puffs[n % 36] = Puff(p: at + V3([0, 0.85, -0.8][i] * r, [0.1, -0.1, -0.2][i] * r, 0), v: v * chance.next(0.75, 1.2), age: Double(i) * -0.07, life: life * chance.next(0.85, 1.15), r: r * [0.85, 0.62, 0.5][i] * chance.next(0.9, 1.1), song: 0, s: chance.next(0.4, 2.2)); n += 1 }
        }
        for i in puffs.indices where puffs[i].age < puffs[i].life { var q = puffs[i]; q.age += dt; let w = a.wind.at(q.p.x, q.p.z); q.v *= exp(-dt * 1.7); q.p += q.v * dt + V3(w.x * 0.9, 0.1, w.z * 0.9) * dt; puffs[i] = q }
    }
    private mutating func touch(_ a: Around) {
        drip -= a.dt; guard drip < 0 else { return }; drip = 0.9; let x = a.at.x + sin(a.heading) * a.nose, z = a.at.z + cos(a.heading) * a.nose; if a.doing == "Action_Paddle", a.land.y(x, z) < level { rings.add(x, z, 0.5) }
    }
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { guard land.y(x, z) < level else { return false }; rings.add(x, z, k); return true }
    /// It keeps a finger's line as it keeps everybody's.
    mutating func line(_ from: V3, _ to: V3, _ wide: Double) {
        let w = clamp(wide * 0.42, 0.07, 0.2), dx = to.x - from.x, dz = to.z - from.z, l = hypot(dx, dz); guard l > 0 else { sheet.put(to.x, to.z, 0, .hole, w * 1.15, w * 1.15); return }
        let n = max(1, Int((l / (w * 0.5)).rounded(.up))); for i in 1...n { let t = Double(i) / Double(n); sheet.put(from.x + dx * t, from.z + dz * t, atan2(dx, dz), .pad, w, w) }
    }
    mutating func happen(at p: V3, way: Double?, _ a: Around) { if a.hour > Self.night { if song == 0 { far = 0; begins = 0.02 }; song = 7; again = 22 } else { left = 8 } }
    /// The lights go after a finger, a little late, stay for a moment where it was, and go back. rests: for how long nobody has been there.
    private var hand = (x: Spring(hz: 1.9, damp: 0.75), y: Spring(hz: 1.9, damp: 0.75), much: 0.0, rests: 9.0), begins = 0.02
    /// How much they do that, 0 to 1, and where: for tests, and for what one hears.
    var follows: (round: Double, high: Double, much: Double) { (hand.x.x, hand.y.x, hand.much) }
    func answers(sky way: V3, hour: Double) -> Bool { hour > Self.night && way.y > 0.1 && falls < 0.4 }
    mutating func sky(_ way: V3?, _ a: Around) {
        guard let way else { return }; let x = atan2(way.x, -way.z); hand.rests = 0
        if hand.much < 0.05 { hand.x.set(x); hand.y.set(way.y) } else { hand.x.to = hand.x.x + atan2(sin(x - hand.x.x), cos(x - hand.x.x)); hand.y.to = way.y }
    }
    private mutating func follow(_ dt: Double) { hand.rests += dt; hand.x.step(dt); hand.y.step(dt); hand.much = toward(hand.much, hand.rests < 1.6 ? 1 : 0, hand.rests < 1.6 ? 11 : 1.3, dt); if hand.much < 0.004, hand.rests > 1.6 { hand.much = 0 } }
    /// Touched, they answer from there, and life is told that somebody has asked them.
    mutating func touch(_ thing: Int, _ a: Around) -> Bool { guard thing == World.sky else { return false }; begins = hand.x.to; far = 0; song = 7; again = 22; return true }
    /// It is cold there all year, so whatever rain life speaks of is snow, and a storm of it takes the sky away. Whoever comes while it snows finds it snowing.
    mutating func hear(_ signal: String, _ level: Double) {
        switch signal {
        case "Signal_Rain": snows = level > 0.05 ? clamp(level * 1.15, 0.45, 1) : 0; if !begun { falls = snows; white = snows > 0 ? 0.4 : 0 }
        case "Signal_SkyLights": let now = level > 0.1; if now, !moves { again = max(0, again - 20) }; moves = now
        default: break
        }
    }
    mutating func drawing() -> [Sheet.Patch] { sheet.taken() }
    /// What is worth a line of its own just now.
    var news: String? { song > 1.5 ? "Happening_SkyLights" : nil }
    /// What somebody looks up at: the lights, just after they have answered.
    var sight: V3? { song > 1.5 ? V3(-3, 14, -40) : nil }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> F4 { row(c.color(n, a.hour), 1) }; func number(_ n: String) -> Float { Float(c.number(n, a.hour)) }; let r = rings.list.map { F4($0) }, strong = still == nil ? heard * smooth(Self.night, 0.95, a.hour) * (1 - falls) : heard
        d.told = Setting.rows(SnowTold(print: color("print"), fir: color("fir"), fir2: color("fir2"), bark: color("bark"), bark2: color("bark2"), rock: color("rock"), rock2: color("rock2"), ice: color("ice"), ice2: color("ice2"), crack: color("crack"), peak: color("peak"), peak2: color("peak2"), straw: color("straw"), straw2: color("straw2"),
            puff: color("puff"), puff2: color("puff2"), flake: color("flake"), song: row(tint, 1), lit: color("lit"), lit2: color("lit2"), lit3: color("lit3"), sheet: sheet.told, lights: F4(number("lights") * Float(1 - smooth(0.1, 0.7, falls)), Float(far), Float(strong < 0.03 ? 0 : strong), Float(smooth(0.15, 0.95, falls) * 0.86)), hand: F4(Float(hand.x.x), Float(hand.y.x), Float(still == nil ? hand.much * smooth(Self.night, 0.8, a.hour) * (1 - falls) : 0), Float(begins)),
            edge: F4(number("edge"), 0, 0, 0), ring: (r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])))
        // Flakes, in a box that goes along with the picture.
        let box = V3(11, 7, 13), mid = still ?? V3(a.at.x, a.land.y(a.at.x, a.at.z) + 1, a.at.z), lo = mid - box * V3(0.5, 0.22, 0.62)
        let air = flakes.filter { $0.w <= falling }.map { q -> F4 in
            var p = V3(q.x, q.y, q.z) * box + go * (0.75 + 0.5 * q.w) - lo; p.x += 0.22 * sin(a.t * (1 + q.w) + q.x * 40); p -= box * (p / box).rounded(.down); p += lo; let far = length(p - a.eye.at), k = (q.w * 17).truncatingRemainder(dividingBy: 1); return row(p, (0.014 + 0.034 * k * k * k) * smooth(0.7, 2.2, far) * (1 + far * 0.03))
        }
        let puffs = breath ?? puffs.flatMap { q -> [F4] in let t = q.age / q.life; return t < 0 || t > 1 ? [] : [row(q.p, q.r * (0.16 + 0.84 * smooth(0, 0.6, t)) * (1 - 0.35 * smooth(0.7, 1, t))), F4(Float(t), Float(q.song), Float(q.s), 0)] }
        // The nearest last, since each is clear round its edge.
        let order = stride(from: 0, to: puffs.count, by: 2).sorted { dot(V3(Double(puffs[$0].x), Double(puffs[$0].y), Double(puffs[$0].z)) - a.eye.at, a.eye.back) < dot(V3(Double(puffs[$1].x), Double(puffs[$1].y), Double(puffs[$1].z)) - a.eye.at, a.eye.back) }
        d.lists = [shadows, order.flatMap { [puffs[$0], puffs[$0 + 1]] }, air]; d.white = Float(white); f.air_clouds.y = Float(0.006 + 0.05 * smooth(0.1, 1, falls))
    }
}

extension Place {
    /// x, z, how tall, how much snow, and which way it has bowed, if it has: those where one looks. The rest stands by chance up both sides of the valley.
    private static let firs: [(x: Double, z: Double, tall: Double, load: Double, bow: Double)] = [(1.75, -4.1, 1.5, 1, -1), (-2.1, -6.6, 2.7, 0.55, 0), (3.3, -6.6, 3.5, 0.5, 0), (4.5, -5.5, 2.5, 0.8, 0), (5.4, -7.6, 4.3, 0.4, 0), (-2.9, -4.7, 2, 1, 1), (-4.4, -7.6, 4.1, 0.5, 0), (-5.6, -6.2, 3.3, 0.7, 0), (-3.9, -9.6, 2.9, 1, -1),
        (-4, -12.6, 4.6, 0.4, 0), (-5.4, -12, 3.7, 0.6, 0), (5.6, -12.4, 2.9, 1, -1), (6.4, -14, 5, 0.4, 0), (-7.6, -3.6, 4, 0.6, 0), (8, -3, 3.4, 0.5, 0)]
    /// Water that hasn't frozen.
    /// How far beside the river that is, and less than 0 on its ice: where its middle is for each z, and half its width. The same in Snow.metal.
    static func river(_ x: Double, _ z: Double) -> Double { abs(x - (0.5 + 2.3 * cos(z * 0.21 - 0.1) * exp(-max(0, -z - 14) * 0.02))) - (1.15 + 0.3 * sin(z * 0.5) + max(0, -z - 6) * 0.03) }
    static let iceHole = (x: 2.5, z: 1.0)

    static func snow(_ c: Country) -> Place {
        func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        // The river: where its middle is for each z, and half its width. The same in Snow.metal.
        @Sendable func bank(_ x: Double, _ z: Double) -> Double { Snow.bank(x, z) }
        func base(_ z: Double) -> Double { 0.25 - 6.2 * smooth(1.5, 34, -z) + 0.5 * smooth(0, 14, z) }
        let hole = iceHole, level = base(hole.z) - 0.5
        let land = Land(size: 150, cells: 420) { x, z in
            let side = x - 0.5 - 0.06 * z, off = smooth(5, 34, abs(side)), d = bank(x, z), crest = pow(1 - abs(hills(x * 0.16 + z * 0.05 + 3, z * 0.13, 2)), 4) // drifts with a crest
            var h = base(z) + 7.5 * off * off + 1.1 * smooth(2, 9, abs(side)) * smooth(2, 12, -z + 6) + 0.55 * crest + 0.5 * hills(x * 0.21, z * 0.17, 2) + 0.34 * exp(-((x * x + (z + 0.8) * (z + 0.8)) / 9)); let e = (d - 0.55) / 0.5; h += 0.16 * exp(-(e * e))
            let ice = base(z) - 0.42; h = mix(ice, max(h, ice + 0.1), smooth(0, 0.6, d)); return h - 0.5 * smooth(0.62, 0.34, far(x - hole.x, z - hole.z))
        }
        var meshes: [Mesh] = [], pieces: [Piece] = [], blocks: [V3] = [], r = Chance(7)
        func add(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none) { pieces.append(Piece(w, .mesh(meshes.count), shadow: shadow)); meshes.append(m) }
        add(land.mesh(rings: 116, around: 176, far: 74, near: 0.2, power: 1.7, center: (0.5, -3)), Way("thing_corner", "snow_ground"))

        // Firs, and the ones that have had too much of it: bent, white, and standing about like somebody. In their color each corner says what it is of.
        var all = firs
        for _ in 0..<900 where all.count < 118 {
            let a = r.next(0, 6.283), d = 9 + 46 * pow(r.next(), 0.8), x = sin(a) * d, z = cos(a) * d - 4, side = abs(x - 0.5 - 0.06 * z)
            if (z > -4 && abs(x) < 11) || bank(x, z) < 2 || side < 3 + max(0, -z - 10) * 0.16 || hills(x * 0.09 + 5, z * 0.09, 2) < -0.12 + 0.25 * smooth(20, 6, side) || all.contains(where: { far($0.x - x, $0.z - z) < 1.5 }) { continue }
            let tall = r.next(3, 6) * mix(1, 1.25, smooth(18, 46, d)); if r.next() < 0.13 { all.append((x, z, tall * 0.62, 1, r.next() < 0.5 ? 1 : -1)) } else { all.append((x, z, tall, r.next(0.2, 0.9), 0)) }
        }
        var near: [Mesh] = [], off: [Mesh] = []
        for (i, f) in all.enumerated() {
            let parts = f.bow != 0 ? Mesh.bowed(f.tall, i, f.bow) : Mesh.fir(f.tall, f.load, i), m = Mesh.together(parts).set(V3(f.x, land.y(f.x, f.z) - 0.12, f.z), f.bow != 0 ? 0 : Double(i) * 1.7)
            if far(f.x, f.z + 2) < 16 { near.append(m); blocks.append(V3(f.x, f.z, f.tall * (f.bow != 0 ? 0.17 : 0.12))) } else { off.append(m) }
        }
        for s in [[1.15, -2.9, 0.3, 0.24, 0.3, 3], [2.7, -3.3, 0.5, 0.4, 0.4, 8], [-2.3, -3.1, 0.34, 0.3, 0.3, 5], [0.9, -10.4, 0.7, 0.5, 0.6, 12], [4.6, -1.4, 0.55, 0.5, 0.5, 15], [2.4, 3.9, 0.42, 0.3, 0.4, 18], [-1.5, -15.6, 0.8, 0.6, 0.7, 22]] {
            near.append(Mesh.stone(s[2], s[3], s[4], s[5]).two("#0000ff", "#0000ff", at: V3(s[0], land.y(s[0], s[1]) + s[3] * 0.25, s[1]), turnY: s[5])); blocks.append(V3(s[0], s[1], s[2] * 0.95))
        }
        add(.together(near), Way("thing_corner", "snow_thing", shadow: "paper_shadow", both: true), shadow: .still); add(.together(off), Way("thing_corner", "snow_thing", both: true))
        add(.together([[-24, -150, 30, 20], [17, -176, 36, 29], [46, -150, 34, 19], [-66, -130, 44, 28], [-4, -140, 20, 11], [4, -170, 24, 18], [92, -120, 46, 28], [-130, -40, 60, 36], [130, -60, 62, 38], [120, 50, 60, 30], [-110, 70, 60, 34], [20, 150, 70, 36], [-60, 130, 50, 30]].enumerated().map { .peak($1, $0) }), Way("thing_corner", "snow_peak", both: true))
        var sky = Mesh(); sky.vertices = Array(repeating: Vertex(.zero), count: 3); sky.indices = [0, 1, 2]; add(sky, Way("sky_corner", "snow_sky", both: true)); add(.disc(r: 0.72, at: V3(hole.x, level, hole.z), around: 28), Way("thing_corner", "snow_well"))

        var s = Setting(Snow({ var s = Sheet(x: 1, z: -1.5, wide: 30); Trail.came([(-5.5, -13.5), (-2.2, -11), (-2.7, -7.8), (-1, -5.4), (-1.3, -3), (-0.3, -1.3), (0, -0.7)], &s); return s }(), shadows: all.map { F4(Float($0.x), Float($0.z), Float($0.tall * 0.96), Float($0.tall * 0.19)) }, firs: all.filter { far($0.x, $0.z + 2) < 16 }.map { SIMD4($0.x, land.y($0.x, $0.z) - 0.12, $0.z, $0.tall) }, level: level, &r))
        func each(_ m: Mesh, _ w: Way, _ list: Int, _ rows: Int) { pieces.append(Piece(w, .each(mesh: meshes.count, list: list, rows: rows))); meshes.append(m) }
        each(.longShadow, Way("long_shadow_corner", "long_shadow", both: true, clear: true), 0, 1); each(.square, Way("breath_corner", "breath", both: true, clear: true), 1, 2); each(.square, Way("flake_corner", "flake", both: true, clear: true), 2, 1)
        s.meshes = meshes
        // A little dry grass, only where the wind has been.
        let tufts = [(-1.55, -1.9, 0.5), (1.9, -2.5, 0.42), (-2.6, -0.3, 0.5), (2.1, 2.5, 0.5), (-0.9, -6.2, 0.7), (-3.1, -7.7, 0.8), (3.2, -9.3, 0.8), (-1.4, 2.6, 0.5)]
        s.growths = [Growth([.init(shape: Sprout(blades: 4, bend: 2, wide: 0.014, spread: 0.07, lean: (0.1, 0.5), long: (0.5, 1.2), seed: 3), to: 18, per: 16, kept: 260)], square: 2) { x, z in
            bank(x, z) > 0.1 ? tufts.reduce(0) { m, t in let a = x - t.0, b = z - t.1; return max(m, 1 - smooth(t.2 * 0.35, t.2, (a * a + b * b).squareRoot())) } : 0
        }]
        s.pieces = pieces + [Piece(Way("straw_corner", "straw", both: true), .plants(0))]; s.tilt = 0.025; s.over = 0.5; s.far = 46; s.sheet = true

        var p = Place(c, land, s); p.center = (0.5, -3); p.band = 0.16; p.disc = 0.9; p.side = 0.02; p.blocks = blocks; p.after = [] // its sky is its own: there are lights in it
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others.
        let field = Corner(x: 0, z: -0.8, face: nil, side: nil, r: 2), well = Corner(x: 1.56, z: 0.8, face: 1.35, side: nil, r: 0), firs = Corner(x: -1.9, z: -3.9, face: nil, side: nil, r: 0.4), hollow = Corner(x: -1.5, z: -1.1, face: nil, side: nil, r: 0.15)
        p.spots = ["PlaceKind_Snowfield": field, "PlaceKind_IceHole": well, "PlaceKind_Firs": firs, "PlaceKind_SnowHollow": hollow, "PlaceKind_Clearing": field, "PlaceKind_StreamBank": well, "PlaceKind_Thicket": firs, "PlaceKind_Den": hollow]
        return p
    }
}

extension Mesh {
    /// Somewhere else, turned about y, in the colors it has.
    func set(_ at: V3, _ turnY: Double) -> Mesh { let t = Turn(axis: V3(0, 1, 0), angle: turnY); var m = self; for i in m.vertices.indices { m.vertices[i].p = t.apply(m.vertices[i].p) + at; m.vertices[i].n = t.apply(m.vertices[i].n) }; return m }
    /// A skirt of boughs: a star with a deep rim.
    private static func skirt(_ r: Double, _ y0: Double, _ y1: Double, _ points: Int, _ seed: Int, _ deep: Double = 0.62, _ droop: Double = 0.1) -> Mesh {
        var q = Chance(UInt32(seed)), m = Mesh(); let n = points * 2, off = q.next() * 6; m.vertices = [Vertex(V3(0, y1, 0))]
        for i in 0..<n { let a = Double(i) / Double(n) * 6.2832 + off, tip = i % 2 == 0, k = r * (tip ? q.next(0.86, 1.12) : deep * q.next(0.9, 1.08)); m.vertices.append(Vertex(V3(sin(a) * k, y0 - (tip ? droop * r : -droop * r * 0.8), cos(a) * k))); m.indices += [0, UInt32(1 + i), UInt32(1 + (i + 1) % n)] }
        return m.planes
    }
    private static func whole(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }
    /// A fir: how tall, how much snow is on it (0 to 1), and which one. Its foot is at 0. White stands for snow, black for the tree, red for bark.
    static func fir(_ tall: Double, _ load: Double, _ seed: Int) -> [Mesh] {
        var q = Chance(UInt32(seed * 77 + 5)); let n = whole(mix(5, 8, clamp((tall - 2) / 5))), R = tall * 0.235 * q.next(0.88, 1.12), lean = (q.next(-0.03, 0.03), q.next(-0.03, 0.03)); var out = [cylinder(R * 0.09, R * 0.15, tall * 0.3, 6).moved { $0 + V3(0, tall * 0.13, 0) }.two("#ff0000", "#ff0000")]
        for i in 0..<n {
            let t = Double(i) / Double(n - 1), y = tall * mix(0.15, 0.86, pow(t, 0.94)), r = R * mix(1, 0.2, pow(t, 0.9)), h = tall * 0.34 * mix(1, 0.44, t), points = whole(mix(9, 5, t)), s = whole(q.next() * 9999), at = V3(lean.0 * y, 0, lean.1 * y)
            out.append(skirt(r, y, y + h, points, s).two("#000000", "#000000", at: at)); if q.next() < 0.5 + load { out.append(skirt(r * mix(0.66, 0.92, load), y + h * 0.13, y + h * 1.06, points, s, 0.74, 0.02).two("#ffffff", "#ffffff", at: at)) }
        }
        return out
    }
    /// One that has bowed: mounds of snow one on another along a bent line, a little of the tree showing under each.
    static func bowed(_ tall: Double, _ seed: Int, _ way: Double) -> [Mesh] {
        var out: [Mesh] = []
        for i in 0..<7 {
            let t = (Double(i) + 0.35) / 7, c = V3(way * tall * 0.34 * pow(t, 2.6), tall * (t - 0.17 * pow(t, 5)), 0), r = tall * 0.2 * pow(sin(.pi * mix(0.3, 0.93, t)), 0.8) * (i % 2 == 1 ? 0.9 : 1.06), turn = -way * pow(t, 2.2)
            var g = sphere(1, 14, 9).moved { p in let w = 1 + 0.1 * sin(atan2(p.x, p.z) * 3 + Double(i * 2 + seed)); return V3(p.x * w, p.y < 0 ? p.y * 0.55 : p.y, p.z * w) }; g.smoothNormals()
            out.append(g.two("#ffffff", "#ffffff", at: c + V3(0, r * 0.1, 0), turnZ: turn, size: V3(r, r * 1.02, r))); if i < 6 { out.append(skirt(r * 1.12, -r * 0.55, r * 0.3, 8, seed * 9 + i, 0.72, 0.16).two("#000000", "#000000", at: c, turnZ: turn)) }
        }
        return out
    }
    /// A mountain, cut in planes: x, z, how broad, how tall.
    static func peak(_ l: [Double], _ i: Int) -> Mesh {
        var q = Chance(UInt32(i * 29 + 4)), m = Mesh(); let w = l[2], h = l[3], top = V3(q.next(-0.1, 0.1) * w, h, 0)
        func ring(_ r: Double, _ y: Double, _ j: Double) -> [V3] { (0..<7).map { a in let g = Double(a) / 7 * 6.2832 + q.next(-0.25, 0.25) + j * 0.4, x = sin(g) * w * r * q.next(0.72, 1.25) + top.x * (1 - r), u = y * h * q.next(0.82, 1.12); return V3(x, u, cos(g) * w * r * q.next(0.8, 1.15)) } }
        let A = ring(0.26, 0.66, 0), B = ring(0.62, 0.3, 1), C = ring(1.15, 0, 2).map { V3($0.x, -45, $0.z) }
        for a in 0..<7 { let b = (a + 1) % 7; m.vertices += [top, A[a], A[b], A[a], B[a], A[b], A[b], B[a], B[b], B[a], C[a], B[b], B[b], C[a], C[b]].map { Vertex($0) } }
        m.indices = m.vertices.indices.map(UInt32.init); m.smoothNormals(); return m.two("#ffffff", "#ffffff", at: V3(l[0], 0, l[1]), turnY: Double(i) * 1.9)
    }
    /// The shadow of a fir, laid out from its foot: how far to the side, and how far along.
    static let longShadow: Mesh = {
        var m = Mesh(); for i in 0...14 { let t = Double(i) / 14, w = i == 14 ? 0 : pow(1 - t, 0.9) * (i % 2 == 1 ? 1 : 0.8) + 0.02, q = UInt32(i * 2); m.vertices += [Vertex(V3(-w, t, 0)), Vertex(V3(w, t, 0))]; if i > 0 { m.indices += [q - 2, q - 1, q, q - 1, q + 1, q] } }; return m
    }()
}
