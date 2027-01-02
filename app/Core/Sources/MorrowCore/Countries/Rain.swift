// 8 Rain terraces. A hill cut into steps, and on every step a strip of sky. Leaves as large as roofs. What happens there: the warm rain.
//
// It comes when it is called, or when life says so, and only where the cloud is: its shade has an edge, and that goes over the steps. Everybody looks for a
// leaf their size. The leaves fill, tip over, and begin again. When somebody is afraid, the leaves near by bow down round them, and the frogs are under water.
// When somebody is poorly, the nearest leaf leans over them, and one frog sits down beside them.
import Foundation

/// What the rain terraces' shaders are told. In memory as the struct of the same name in Morrow/Countries/Rain.metal; a test compares the two.
struct RainTold: Sendable {
    /// From the world into the mirror's picture.
    var to_mirror = Columns()
    /// Leaves one can stand under: x, z, how far they reach, and how high.
    var leaf = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    /// How hard it rains, and how high the water lies that mirrors whoever is there.
    var rain = F4.zero
    var ring = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)
    var bank = F4.zero, bank2 = F4.zero, mist = F4.zero, top = F4.zero, top2 = F4.zero, vein = F4.zero, vein2 = F4.zero, under = F4.zero, under2 = F4.zero, rice = F4.zero, rice2 = F4.zero, stem = F4.zero, stem2 = F4.zero, drop = F4.zero, frog = F4.zero, frog2 = F4.zero
}

/// The form of the land: steps, each a curve along the hill, with a wall, a grassy rim and still water behind it. Said as curves and not as heights, so that every
/// edge is as clean as if it were cut.
enum Steps {
    static let low = -9, high = 26, bed = 0.07
    private static let ux = sin(0.6), uz = -cos(0.6)
    /// Where each begins up the hill, and how high it lies.
    private static let each: (v: [Double], y: [Double]) = {
        var v = [Double](repeating: 0, count: high - low + 1), y = v, a = 3.1, h = 0.0; v[-low] = -2.9
        for n in 1...high { h += 0.3 + 0.036 * Double(n); v[n - low] = a; y[n - low] = h; a += 1.75 + 0.045 * Double(n) }
        a = -2.9; h = 0; for n in stride(from: -1, through: low, by: -1) { a -= 2.1 + 0.1 * Double(-n); h -= 0.34 + 0.12 * Double(-n); v[n - low] = a; y[n - low] = h }; return (v, y)
    }()
    /// Along the hill (u) and up the hill (v), and back.
    static func uv(_ x: Double, _ z: Double) -> (u: Double, v: Double) { (x * -uz + z * ux, x * ux + z * uz) }
    static func xz(_ u: Double, _ v: Double) -> (x: Double, z: Double) { (u * -uz + v * ux, u * ux + v * uz) }
    static func level(_ n: Int) -> Double { each.y[min(max(n, low), high) - low] }
    /// Where step n begins at u. To the left the hill draws back and leaves the valley open.
    static func edge(_ n: Int, _ u: Double) -> Double { let k = Double(n); return each.v[n - low] + 0.115 * pow(max(0, -u - 3), 1.62) + 0.03 * pow(max(0, u - 5), 1.5) + 0.55 * sin(u * 0.24 + k * 0.42 + 0.6) + 0.2 * sin(u * 0.66 + k * 1.35) }
    /// Which step a place is on, how far behind its edge, and how far along the hill.
    static func at(_ x: Double, _ z: Double) -> (n: Int, t: Double, u: Double) { let (u, v) = uv(x, z); var n = high; while n > low, v < edge(n, u) { n -= 1 }; return (n, v - edge(n, u), u) }
    /// How high the water lies there.
    static func water(_ x: Double, _ z: Double) -> Double { level(at(x, z).n) }
    private static let profile: [(Double, Double?)] = [(0, nil), (0.1, 0.015), (0.17, 0.075), (0.45, 0.06), (0.62, -bed)]
    static func height(_ x: Double, _ z: Double) -> Double {
        let (n, t, _) = at(x, z), y = level(n); if t < 0 { return y }; if t >= 0.62 { return y - bed }
        for i in 1..<profile.count where t < profile[i].0 { let (a, b) = profile[i - 1], (c, d) = profile[i], from = b ?? (n > low ? level(n - 1) : y - 0.4) - bed - y; return y + mix(from, d!, (t - a) / (c - a)) }
        return y - bed
    }
    /// Walls and rims, and water. In place of colors each corner says: what it is (0 wall, 1 rim, 2 water), how far up or back, which step; then how far it is to
    /// the next wall, how high that is, and how far along the hill.
    static func meshes() -> (walls: Mesh, water: Mesh) {
        var us: [Double] = [], u = -62.0; while u < 34 { us.append(u); u += mix(0.26, 1.5, smooth(9, 34, abs(u + 3))) }
        var walls = Mesh(), water = Mesh(); typealias Row = (Double) -> Vertex
        func corner(_ u: Double, _ v: Double, _ y: Double, _ n: V3, _ a: (Double, Double, Double), _ b: (Double, Double)) -> Vertex { let p = xz(u, v); var c = Vertex(V3(p.x, y, p.z), n); c.r = Float(a.0); c.g = Float(a.1); c.b = Float(a.2); c.r2 = Float(b.0); c.g2 = Float(b.1); c.b2 = Float(u); return c }
        func strip(_ m: inout Mesh, _ rows: [Row]) { let o = m.vertices.count, w = rows.count; for (i, u) in us.enumerated() { for r in rows { m.vertices.append(r(u)) }; if i > 0 { for j in 1..<w { let c = o + i * w + j; m.indices += [c - w - 1, c - w, c - 1, c - w, c, c - 1].map(UInt32.init) } } } }
        for n in low...high {
            let y = level(n), y0 = (n > low ? level(n - 1) : y - 0.5) - bed - 0.05, k = Double(n)
            func out(_ u: Double, _ up: Double) -> V3 { let s = (edge(n, u + 0.1) - edge(n, u - 0.1)) / 0.2, l = (1 + s * s + up * up).squareRoot(), p = xz(s / l, -1 / l); return V3(p.x, up / l, p.z) }
            strip(&walls, [{ corner($0, edge(n, $0), y0, out($0, 0.25), (0, 0, k), (0, y - y0)) }, { corner($0, edge(n, $0) + 0.1, y + 0.02, out($0, 0.25), (0, 1, k), (0, y - y0)) }])
            strip(&walls, [(0.1, 0.02, 0.7), (0.17, 0.075, 0.35), (0.45, 0.062, 0.0), (0.62, -0.05, -0.3)].enumerated().map { i, q in { u in let o = out(u, 1); return corner(u, edge(n, u) + q.0, y + q.1, V3(o.x * q.2, max(0.1, 1 - q.2 * q.2).squareRoot(), o.z * q.2), (1, Double(i) / 3, k), (0, 0)) } })
            if n < high { let next = level(n + 1) - y + 0.07, up = V3(0, 1, 0); strip(&water, [{ corner($0, edge(n, $0) + 0.5, y, up, (2, 0, k), (edge(n + 1, $0) - edge(n, $0) - 0.5, next)) }, { corner($0, edge(n + 1, $0) + 0.06, y, up, (2, 1, k), (0, next)) }]) }
        }
        return (walls, water)
    }
}

struct Rain: Scenery {
    /// A leaf one can stand under: where its stalk meets it, how large, and which way its tip looks.
    struct Leaf: Sendable {
        let top: V3, size, yaw: Double; var nod = 0.0, v = 0.0, full: Double, drop = 0.0, pour = 0.0, bow = 0.0, tilt = 0.0
        /// A finger has tipped it: then more comes at once.
        var tipped = false
        var middle: V3 { V3(top.x + sin(yaw) * size * 0.24, top.y, top.z + cos(yaw) * size * 0.24) }
        var tip: V3 { V3(top.x + sin(yaw) * size * 0.97, top.y - size * 0.42, top.z + cos(yaw) * size * 0.97) }
        var reach: Double { size * 0.72 }
        var turn: Turn { Turn(axis: V3(0, 1, 0), angle: yaw) * Turn(axis: V3(1, 0, 0), angle: 0.1 + nod * 0.42) * Turn(axis: V3(0, 0, 1), angle: tilt) }
    }
    struct Frog: Sendable { var x, z: Double, home: (x: Double, z: Double), a: Double, from: (x: Double, z: Double), to: (x: Double, z: Double), t = 1.0, wait, s: Double, puff = 0.0, f: Double, down = 0.0, dived = false, told = 0.0, calls = 0.0 }
    private struct Drop: Sendable { var p = V3(0, -99, 0), v = V3.zero, on = false, s = 0.02 }

    private(set) var leaves: [Leaf], frogs: [Frog] = [], rings = Rings(), hard = 0.0, plane = 0.0
    private var left = 0.0, since = 0.0, said = false, go = 0.0, gray = 0.0, fear = 0.0, glad = 0.0, low = 0.0, drops = [Drop](repeating: Drop(), count: 90), next = 0, motes = Motes(12, fall: 0.01, reach: 6, high: 2.2), doing: String?, size = 0.7, chance: Chance, still: [String: [F4]]?, drip = 0.4
    private let rice: [F4], lines: [F4], splashes: [F4]

    init(_ leaves: [Leaf], rice: [F4], _ c: inout Chance) {
        self.leaves = leaves; self.rice = rice; func some(_ n: Int) -> [F4] { (0..<n).map { _ in let a = c.next(), b = c.next(), d = c.next(); return F4(Float(a), Float(b), Float(d), Float(c.next())) } }; lines = some(900); splashes = some(150)
        for (x, z, a) in [(0.95, 0.75, 2.8), (-0.75, 0.9, 0.5), (1.5, -2.2, 0.2), (-2.2, -0.9, 1), (0.35, -2.9, 0.3), (2.7, 0.4, -0.7), (-0.4, -4.3, 0)] { let w = c.next(2, 9), s = c.next(0.05, 0.075); frogs.append(Frog(x: x, z: z, home: (x, z), a: a, from: (x, z), to: (x, z), wait: w, s: s, f: c.next(0, 6))) }
        chance = c
    }
    mutating func stand(_ here: [String: [[Double]]]) {
        still = here.mapValues { $0.map { l in F4(Float(l[0]), l.count > 1 ? Float(l[1]) : 0, l.count > 2 ? Float(l[2]) : 0, l.count > 3 ? Float(l[3]) : 0) } }; if let r = here["rain"]?.first { hard = r[0]; go = r[1]; gray = r[2]; plane = r[3] }; rings.stand(here["rings"] ?? []); motes.stand(here["motes"] ?? [])
    }

    /// How hard any other rain falls, which comes from far and lasts for hours. Whether the last that fell was the warm one, and whether anybody has looked yet.
    private var wet = 0.0, warm = false, begun = false
    /// A storm, and how light the sky is from its lightning. As in every other country (Weather.swift) it turns light once and doesn't flicker, and never more often
    /// than every seven seconds.
    private var thunder = false, storm = 0.0, after = 9.0, strike = 3.0
    private(set) var claps = 0
    var flash: Double { storm * smooth(0, 0.05, after) * (1 - smooth(0.16, 0.5, after)) }
    private var much: Double { left > 0 || said ? 1 : wet }
    var raining: Bool { much > 0 }
    /// Life says that a warm rain falls here, or an ordinary one, or that it is over. It is never cold there, so none of it is snow. Whoever comes while it rains
    /// finds it raining.
    mutating func hear(_ signal: String, _ level: Double) {
        switch signal { case "Signal_WarmRain": said = level > 0.05; case "Signal_Rain": wet = level > 0.05 ? clamp(level * 1.3, 0.4, 1) : 0; case "Signal_Thunderclap": thunder = level > 0.05; default: return }
        if !begun { storm = thunder ? 1 : 0; hard = much; go = raining ? 1 : 0; gray = go; warm = said }
    }
    /// A short warm one comes down. Asked once more, it goes.
    mutating func happen(at p: V3, way: Double?, _ a: Around) { if left > 0 { left = 0 } else { left = 30; since = 0 } }

    mutating func step(_ a: Around) {
        let dt = a.dt, e = 1 - exp(-dt * 1.6); begun = true; left = max(0, left - dt); since = raining ? since + dt : 0; if left > 0 || said { warm = true } else if wet > 0 || hard == 0 { warm = false }; let to = since > 1.2 ? much : min(hard, much); doing = a.doing; size = a.size
        go = clamp(go + (raining ? dt / 4.2 : -dt / 6)); hard = hard < to ? min(to, hard + dt * 0.5) : max(to, hard - dt * 0.35); gray += ((raining ? 1 : 0) - gray) * (1 - exp(-dt * 0.8))
        fear += (smooth(0.3, 0.7, a.fear) - fear) * e; low += ((a.low > 0.45 || (a.cradle?.held ?? 0) > 0.5 ? 1 : 0) - low) * e; glad += ((a.fear > 0.3 ? 0 : max(a.glad, a.doing == "Action_Hop" ? 1 : 0)) - glad) * e
        let y = Steps.water(a.at.x, a.at.z); plane = abs(plane - y) < 0.02 ? y : toward(plane, y, 9, dt)
        storm = abs((thunder ? 1 : 0) - storm) < 0.002 ? (thunder ? 1 : 0) : toward(storm, thunder ? 1 : 0, 0.5, dt); after += dt; if storm > 0.55 { strike -= dt; if strike < 0 { after = 0; claps += 1; strike = chance.next(7, 13) } } else { strike = max(strike, 2) }
        if var b = bows { b.ago += dt; bows = b.ago > 2.4 ? nil : b }
        nod(a); hop(a); fall(a); motes.step(a); rings.step(dt); touch(a)
    }
    /// A leaf that a finger meets: what lies on the plane of it and within its rim. The hill may be before it.
    func wall(_ o: V3, _ d: V3, _ land: Land) -> Upright? {
        var found: (t: Double, at: V3)?
        for f in leaves { let n = f.turn.apply(V3(0, 1, 0)), k = dot(n, d); guard abs(k) > 1e-4 else { continue }; let t = dot(n, f.top - o) / k, p = o + d * t; guard t > 0.4, t < found?.t ?? 30 else { continue }; let v = f.turn.v, q = Turn(SIMD4(-v.x, -v.y, -v.z, v.w)).apply(p - f.top) / f.size, a = q.x / 0.74, b = (q.z - 0.2) / 0.76; if a * a + b * b < 1 { found = (t, p) } }
        guard let f = found else { return nil }; var t = 0.6; while t < f.t - 0.3 { let p = o + d * t; if p.y < Steps.height(p.x, p.z) { return nil }; t += 0.15 + t * 0.02 }; return Upright(at: f.at, kind: .leaf, bits: 5, wet: true)
    }
    /// It tips, and lets all its water go over whoever is under it. There is always some: if it hasn't rained, it is dew.
    mutating func down(_ p: V3, on: Beneath, _ a: Around) {
        if on != .wall { let near = rice.map { V3(Double($0.x), Double($0.y), Double($0.z)) }.min { length($0 - p) < length($1 - p) }; if let r = near, length(r - p) < 0.45 { bows = (r, 0) }; return }
        guard let i = leaves.indices.min(by: { length(leaves[$0].middle - p) / leaves[$0].size < length(leaves[$1].middle - p) / leaves[$1].size }) else { return }
        leaves[i].pour = 0.55 + 0.6 * leaves[i].full; leaves[i].full = 0; leaves[i].v += 6.5; leaves[i].tipped = true; let q = leaves[i].middle; if hypot(q.x - a.at.x, q.z - a.at.z) < leaves[i].reach + a.size * 0.4, a.at.y < q.y { doused = 2.4 }
    }
    /// A leaf dips, and lets a few drops go.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        let l = leaves.indices.filter { s.sees(leaves[$0].middle) && length(leaves[$0].middle - s.eye) < 14 }; guard !l.isEmpty else { return nil }; let i = l[turn % l.count]; leaves[i].v += 3; leaves[i].pour = 0.22; return Sign(at: leaves[i].middle, kind: .leaf)
    }
    /// For so long somebody still drips who has had a leaf emptied over them.
    private(set) var doused = 0.0
    /// Each leaf holds so much rain, then it nods, and empties itself on whoever stands before it.
    private mutating func nod(_ a: Around) {
        let dt = a.dt, r = hard
        for i in leaves.indices {
            var f = leaves[i]; let n = Double(i), dx = f.middle.x - a.at.x, dz = f.middle.z - a.at.z, w = a.wind.at(f.top.x, f.top.z); f.bow = smooth(3.6, 1, (dx * dx + dz * dz).squareRoot() - f.size * 0.4) * (0.95 * fear + (a.cradle == nil ? 0.42 * low : 0)); f.full += dt * r * (0.16 + 0.05 * sin(n * 3))
            f.v += ((0.16 * f.full + f.bow + 0.05 * sin(a.t * 0.9 + n * 2) + (r > 0.1 ? 0.035 * sin(a.t * 17 + n * 5) * r : 0) - f.nod) * 26 - f.v * 3.2) * dt; if f.full > 1 { f.full = 0; f.pour = 0.5; f.v += 3.2 }
            if f.pour <= 0 { f.tipped = false }
            if f.pour > 0 { f.pour -= dt; for _ in 0..<(f.tipped ? 2 : 1) where chance.next() < dt * 46 { let o = V3(chance.next(-0.06, 0.06) * f.size, -f.nod * f.size * 0.5, chance.next(-0.05, 0.05)), k = chance.next(0.2, 0.7); add(f.tip + o, V3(sin(f.yaw) * k, chance.next(-0.3, 0.3), cos(f.yaw) * k), chance.next(0.014, 0.03)) } }
            f.nod += f.v * dt; f.tilt = 0.02 * sin(a.t * 0.7 + n) - w.x * 0.12; f.drop -= dt * (r > 0.05 ? 1 : f.full > 0.12 ? 0.45 : 0)
            if f.drop < 0 { f.drop = chance.next(0.25, 0.7); if r < 0.05 { f.full = max(0, f.full - 0.07) }; add(f.tip - V3(0, f.nod * f.size * 0.5, 0), .zero, 0.015) }; leaves[i] = f
        }
    }
    private mutating func add(_ p: V3, _ v: V3, _ s: Double) { drops[next % drops.count] = Drop(p: p, v: v, on: true, s: s); next += 1 }
    private mutating func fall(_ a: Around) {
        // Who stands in the rain drips, and for a while after it.
        doused = max(0, doused - a.dt); drip -= a.dt; if drip < 0 { drip = doused > 0 ? 0.07 : 0.16; if hard > 0.4 && !dry(a.at) || doused > 0 { let along = chance.next(-0.3, 0.3) * a.size, side = chance.next(-0.1, 0.1) * a.size; add(V3(a.at.x + sin(a.heading) * along + cos(a.heading) * side, a.at.y - a.size * 0.12, a.at.z + cos(a.heading) * along - sin(a.heading) * side), .zero, 0.011) } }
        for i in drops.indices where drops[i].on {
            var d = drops[i]; d.v.y -= 9 * a.dt; d.p += d.v * a.dt; let y = a.land.y(d.p.x, d.p.z), w = Steps.water(d.p.x, d.p.z); if d.p.y < max(y, w) { d.on = false; if w > y { rings.add(d.p.x, d.p.z, d.s * 24) } }; drops[i] = d
        }
    }
    /// Frogs sit on the rims. When it rains they sing. They leave by the nearest water.
    private mutating func hop(_ a: Around) {
        let dt = a.dt, p = a.at, big = a.size
        func to(_ f: inout Frog, _ x: Double, _ z: Double) { f.from = (f.x, f.z); f.to = (x, z); f.a = atan2(x - f.x, z - f.z); f.t = 0 }
        for i in frogs.indices {
            var f = frogs[i]; let n = Double(i), dx = f.x - p.x, dz = f.z - p.z, d = (dx * dx + dz * dz).squareRoot(); f.wait -= dt; let was = f.told; f.told = max(0, f.told - dt); f.calls = max(0, f.calls - dt); if was > 1.9, f.told <= 1.9, f.t >= 1 { to(&f, f.x + sin(f.a) * 0.9, f.z + cos(f.a) * 0.9); f.wait = 4 }
            let under = fear > 0.35 + n * 0.06 || f.told > 0 && f.told < 1.45; f.down += ((under ? 1 : 0) - f.down) * (1 - exp(-dt * 7)); if fear > 0.4 + n * 0.06, !f.dived { f.dived = true; rings.add(f.x, f.z, 0.9) } else if fear < 0.2 { f.dived = false }
            if f.t >= 1, i == 0, low > 0.5, fear < 0.2 { // one keeps it company
                let s = a.us + 0.95, r = 0.42 + big * 0.62, tx = p.x + sin(s) * r, tz = p.z + cos(s) * r, q = ((tx - f.x) * (tx - f.x) + (tz - f.z) * (tz - f.z)).squareRoot()
                if q > 0.25, f.wait < 20 { let k = min(1, 0.7 / q); to(&f, f.x + (tx - f.x) * k, f.z + (tz - f.z) * k) } else { let w = atan2(p.x - f.x, p.z - f.z) - f.a; f.a += atan2(sin(w), cos(w)) * min(1, dt * 3); f.wait = 3 }
            }
            if f.t < 1 { f.t = min(1, f.t + dt / 0.42); f.x = mix(f.from.x, f.to.x, f.t); f.z = mix(f.from.z, f.to.z, f.t); if f.t >= 1, Steps.water(f.x, f.z) > a.land.y(f.x, f.z) { rings.add(f.x, f.z, 0.7) } }
            else if d < 0.5 + big * 0.8, f.wait < 8, low < 0.5 || i > 0 { let w = atan2(dx, dz) + chance.next(-0.6, 0.6); to(&f, f.x + sin(w) * 0.9, f.z + cos(w) * 0.9); f.wait = d < 0.4 ? 0.2 : 1.2 }
            else if f.wait < 0 {
                f.wait = chance.next(4, 12); let hx = f.home.x - f.x, hz = f.home.z - f.z, hd = (hx * hx + hz * hz).squareRoot(), ax = f.home.x - p.x, az = f.home.z - p.z
                if hd > 0.2, (ax * ax + az * az).squareRoot() > 0.7 + big { let s = min(1, 0.8 / hd); to(&f, f.x + hx * s, f.z + hz * s); f.wait = s < 1 ? 0.7 : 6 } else if chance.next() < 0.5 { f.a += chance.next(-0.9, 0.9) }
            }
            let asked = f.told > 1.9 || f.calls > 0 && f.calls < 0.5, rains = hard > 0.5 ? max(0, sin(a.t * 5 + f.f)) * (sin(a.t * 0.7 + f.f * 2) > -0.2 ? 1 : 0) : 0, sing = asked ? 1.0 : rains; f.puff += (sing - f.puff) * (1 - exp(-dt * 12)); frogs[i] = f
        }
    }
    /// For a finger: the frogs that aren't under water, and at night the moon, which stands where Rain.metal draws it.
    func moving(_ a: Around) -> [Moving] {
        let moon = a.hour > 0.7 ? [Moving(at: a.eye.at + normalize(V3(-0.08, 0.1, -1)) * 300, size: 38, matter: .disc, name: "moon")] : []; return sitting(a) + moon
    }
    private func sitting(_ a: Around) -> [Moving] { frogs.indices.filter { frogs[$0].down < 0.5 }.map { i in let f = frogs[i], y = max(a.land.y(f.x, f.z), Steps.water(f.x, f.z) - 0.02) + sin(.pi * f.t) * 0.34; return Moving(at: V3(f.x, y + 0.06, f.z), size: 0.16, matter: .beast, name: "frog", which: i) } }
    /// How often one has been touched. It says one thing, and is gone under the water. The next time it stays, and the others say it after it, the nearest first.
    private var touched = 0
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch q.name {
        case "frog": guard frogs.indices.contains(q.which) else { return false }; touched += 1; if touched % 2 == 1 { frogs[q.which].told = 2.3 } else { allSay(from: q.at) }; return true
        case "moon": allSay(from: a.at); return true // they have been waiting for somebody to mention it
        case "leaf_heap": // water runs from leaf to leaf, and drips from the last one
            guard heap.comes() else { return false }; gives.append(Thrown(q.at, .leaf, [Answers.Part(.chip, .falls, 5, 0.016, .water, up: 0.25), Answers.Part(.chip, .falls, 4, 0.015, .water, late: 0.3), Answers.Part(.chip, .falls, 3, 0.014, .water, up: -0.25, late: 0.6), Answers.Part(.wings, .flies, 1, 0.08, .beast, late: 0.35)])); return true
        default: return false
        }
    }
    /// One after the other, the nearest first.
    private mutating func allSay(from p: V3) { let f = frogs; func off(_ i: Int) -> Double { hypot(f[i].x - p.x, f[i].z - p.z) }; for (k, i) in f.indices.sorted(by: { off($0) < off($1) }).enumerated() { frogs[i].calls = 0.5 + 0.24 * Double(k) } }
    private var heap = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    /// Where a finger came down among the rice, and how long ago: from there that row bows, one plant after the other.
    private var bows: (at: V3, ago: Double)?
    private func standing() -> [F4] {
        guard let b = bows else { return rice }; var l = rice
        for i in l.indices where abs(Double(l[i].y) - b.at.y) < 0.02 { let far = hypot(Double(l[i].x) - b.at.x, Double(l[i].z) - b.at.z), t = b.ago - far * 0.16; if far < 7, t > 0, t < 1.1 { l[i].w *= Float(1 - 0.45 * sin(.pi * t / 1.1)) } }; return l
    }
    private var steps = 0.4
    private mutating func touch(_ a: Around) {
        steps -= a.dt; guard steps < 0 else { return }; steps = 0.46; func ring(_ x: Double, _ z: Double, _ k: Double) { if Steps.water(x, z) > a.land.y(x, z) + 0.02 { rings.add(x, z, k) } }
        if a.speed > 0.2 { ring(a.at.x, a.at.z, 0.6) } else if a.doing == "Action_Paddle" { ring(a.at.x + sin(a.heading) * a.nose, a.at.z + cos(a.heading) * a.nose, 0.8) }
    }
    /// Whether a place is under one of the leaves.
    func dry(_ p: V3) -> Bool { leaves.contains { f in let x = p.x - f.middle.x, z = p.z - f.middle.z; return x * x + z * z < f.reach * f.reach && p.y < f.top.y - f.size * 0.1 } }
    /// The smallest leaf somebody of that size fits under, on the step where one lives. None, if they are larger than all of them.
    func roof(for size: Double) -> Leaf? { leaves.filter { Steps.at($0.middle.x, $0.middle.z).n == 0 && $0.top.y - $0.size * 0.3 > size * 1.08 && $0.reach > size * 0.6 }.min { $0.top.y < $1.top.y } }
    /// Under the leaf that fits. While it rains one waits there, but for those who have waited for nothing else.
    func spot(_ place: String) -> Place.Corner? {
        let home = ["PlaceKind_Terraces", "PlaceKind_Clearing"].contains(place); guard place == "PlaceKind_BigLeaf" || place == "PlaceKind_Thicket" || home && hard > 0.3 && doing != "Action_BatheInRain" && doing != "Action_Hop", let f = roof(for: size) else { return nil }
        return .init(x: f.middle.x + sin(f.yaw) * f.reach * 0.1, z: f.middle.z + cos(f.yaw) * f.reach * 0.1, face: nil, side: nil, r: 0.1)
    }
    var mirrors: Double? { plane }
    func water(_ x: Double, _ z: Double) -> Double? { Steps.water(x, z) }
    /// Its own rings are only on the step that mirrors.
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { let w = Steps.water(x, z); guard w > land.y(x, z) + 0.005, abs(w - plane) < 0.03 else { return false }; rings.add(x, z, k); return true }
    /// What is worth a line of its own just now.
    var news: String? { warm && hard > 0.35 ? "Happening_AfternoonRain" : nil }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        let cloud = c.color("cloud", a.hour), flash = 0.62 * flash; func lit(_ v: V3) -> V3 { v + (cloud - v) * flash }; func color(_ n: String) -> F4 { row(lit(c.color(n, a.hour)), 1) }; let r = rings.list.map { F4($0) }, l = leaves.map { F4(Float($0.middle.x), Float($0.middle.z), Float($0.reach), Float($0.top.y - $0.size * 0.1)) }, late = smooth(0.6, 1, a.hour), e = smooth(0, 1, go)
        d.told = Setting.rows(RainTold(to_mirror: Columns(a.eye.below(plane).matrix), leaf: (l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7]), rain: F4(Float(hard), Float(plane), 0, 0), ring: (r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9]), bank: color("bank"), bank2: color("bank2"), mist: color("mist"), top: color("leaf"), top2: color("leaf2"),
            vein: color("vein"), vein2: color("vein2"), under: color("under"), under2: color("under2"), rice: color("rice"), rice2: color("rice2"), stem: color("stem"), stem2: color("stem2"), drop: color("rain"), frog: color("frog"), frog2: color("frog2")))
        // The cloud comes over the hill with an edge, and the sky behind it turns to the colors of rain.
        f.air_clouds.w = Float(mix(0.94, mix(1.62, 1.3, late), e)); f.drift_world_fear.x += Float(30 * (1 - e)); f.drift_world_fear.y -= Float(16 * (1 - e)); let g = gray * mix(1, 0.6, late)
        func wet(_ n: String) -> F4 { let p = c.color(n, a.hour); return row(lit(p + (c.color("r" + n, a.hour) - p) * g), 1) }; if flash > 0.002 { f.hour.brighten(toward: cloud, flash) }; f.hour.sky = wet("sky"); f.hour.high = wet("high"); f.hour.mid = wet("mid"); f.hour.low = wet("low"); f.hour.far = wet("far")

        let falls = hard > 0.01, sits = still?["frogs"] ?? frogs.enumerated().flatMap { i, q -> [F4] in
            let y = max(a.land.y(q.x, q.z), Steps.water(q.x, q.z) - 0.02) + sin(.pi * q.t) * 0.34 - q.down * 0.3 + glad * 0.16 * abs(sin(a.t * 5.2 + Double(i) * 0.5)), st = q.t < 1 ? 1.25 : 1; return [row(V3(q.x, y, q.z), q.puff), F4(Turn(axis: V3(0, 1, 0), angle: q.a).v), row(V3(q.s / st.squareRoot(), q.s * (1 + 0.05 * sin(a.t * 3 + q.f)), q.s * st), 0)]
        }
        // Drops that jump up where they land on somebody.
        var on: [F4] = []; if still == nil, falls && !dry(a.back) || doused > 1.2 { for i in 0..<7 { let n = Double(i), T = a.t * (2.3 + n * 0.11) + n * 1.7, k = T.rounded(.down), q = V3((hash(n, k) - 0.5) * 0.2 * a.size, 0, (hash(k, n + 9) - 0.5) * 0.34 * a.size), s = sin(a.heading), o = cos(a.heading); on.append(row(a.back + V3(q.x * o + q.z * s, 0.005, q.z * o - q.x * s), (T - k) * max(hard, doused > 1.2 ? 1 : 0) + 1)) } }
        d.lists = [still?["leaves"] ?? leaves.flatMap { [row($0.top, $0.size), F4($0.turn.v), F4(Float($0.nod), 0, 0, 0)] }, standing(), falls ? lines : [], falls ? splashes : [], on, sits, still?["drops"] ?? drops.filter(\.on).flatMap { [row($0.p, $0.s), F4(Float($0.s * (1 + min(1.6, abs($0.v.y) * 0.3))), 0, 0, 0)] }, motes.drawn(c.color("flash", a.hour), a.eye.at)]
    }
}

extension Hour {
    /// All of it but sun, moon and what isn't a color.
    fileprivate mutating func brighten(toward c: V3, _ k: Double) {
        let to = row(c, 1); withUnsafeMutableBytes(of: &self) { let q = $0.bindMemory(to: F4.self); for i in 0..<(q.count - 1) where i != 7 { q[i] += (to - q[i]) * Float(k) } }
    }
}

extension Place {
    /// Leaves one can stand under: where the stalk meets it (x, z), how high, how large, which way its tip looks.
    private static let roofs: [(x: Double, z: Double, y: Double, size: Double, yaw: Double)] = [(-1.55, -1.75, 1.72, 1.2, 1.2), (2.45, -1.75, 3.05, 1.85, -1.3), (1.05, -2.3, 0.9, 0.66, -1.1), (-3.5, -4.2, 3.4, 2, 0.9), (4.1, -6.6, 3.6, 2.1, -0.7), (-3.1, 0.7, 1.15, 0.85, 1.1), (-6.6, -9.5, 4, 2.3, 0.4), (5.4, -2.7, 1.9, 1.25, -1)]
    /// The mound one can sleep on: x, z, how wide.
    static let mound = (x: -1.1, z: -1.55, r: 1.05)

    static func rain(_ c: Country) -> Place {
        func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        let m = mound; @Sendable func nest(_ x: Double, _ z: Double) -> Double { let a = x - m.x, b = z - m.z; return ((a * a + b * b).squareRoot() + 0.16 * hills(x * 1.4, z * 1.4, 2)) / m.r }
        func height(_ x: Double, _ z: Double) -> Double { let h = Steps.height(x, z), q = nest(x, z); return q < 1.15 ? max(h, mix(0.07 + 0.03 * hills(x * 2, z * 2, 2), -Steps.bed, smooth(0.78, 1.1, q))) : h }
        let land = Land(size: 110, cells: 600, height: height); var meshes: [Mesh] = [], pieces: [Piece] = [], blocks: [V3] = [], r = Chance(7)
        func add(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .mesh(meshes.count), shadow: shadow, mirrored: mirrored)); meshes.append(m) }
        let (walls, water) = Steps.meshes(); add(walls, Way("step_corner", "step_earth", shadow: "paper_shadow", both: true), shadow: .still); add(water, Way("step_corner", "step_water", both: true))
        // The mound, of the same earth.
        var hump = Mesh(); let N = 26
        for k in 0...5 { for i in 0..<N {
            let g = Double(i) / Double(N) * 6.2832, e = Double(k) / 5 * m.r * 1.16, x = m.x + cos(g) * e, z = m.z + sin(g) * e; var v = Vertex(V3(x, height(x, z) + 0.004, z)); v.r = 1; v.g = k == 5 ? 0.9 : 0.3; v.b = 0; v.r2 = 0; v.g2 = 0; v.b2 = 0.1; hump.vertices.append(v)
            if k > 0 { let a = k * N + i, b = k * N + (i + 1) % N; hump.indices += [a - N, b, a, a - N, b - N, b].map(UInt32.init) }
        } }
        hump.smoothNormals(); add(hump, Way("step_corner", "step_earth", both: true))

        // The valley: a floor of mist, and hills that stand in it like teeth.
        add(.disc(r: 300, at: V3(0, -6.4, 0), around: 48), Way("thing_corner", "rain_mist"))
        func teeth(_ n: Int, _ w: Double, _ h: Double, _ s: Double, _ more: [(Double, Double, Double)] = []) -> (Double, Double, Double) -> Double {
            let l = (0..<n).map { i in let k = Double(i); return ((k + 0.3 * sin(k * 5.1 + s)) / Double(n), w * (0.75 + 0.5 * abs(sin(k * 3.3 + s))), h * (0.6 + 0.55 * abs(sin(k * 2.1 + s * 2)))) } + more
            return { f, _, _ in l.reduce(-9) { q, t in let d = abs((f - t.0 + 1.5).truncatingRemainder(dividingBy: 1) - 0.5) / t.1; return max(q, d < 1 ? -9 + (t.2 + 9) * pow(1 - pow(d, 1.9), 0.8) : -9) } }
        }
        for (i, q) in [Mesh.ridge(r: 84, center: (0, 0), foot: -9, steps: 900, height: teeth(13, 0.02, 11, 1, [(0.54, 0.016, 15)])), .ridge(r: 128, center: (0, 0), foot: -9, steps: 800, height: teeth(21, 0.017, 21, 4)), .ridge(r: 180, center: (0, 0), foot: -9, steps: 800, height: teeth(23, 0.018, 31, 7))].enumerated() { add(q.marked(Double(i)), Way("thing_corner", "rain_ridge", both: true)) }
        var sky = Mesh(); sky.vertices = Array(repeating: Vertex(.zero), count: 3); sky.indices = [0, 1, 2]; add(sky, Way("sky_corner", "rain_sky", both: true))

        // Rice, in rows that follow the hill.
        var rice: [F4] = []
        for n in [-3, -2, 2, 3, 5, 6, 8, 11] { var t = 0.95; while t < 2.6 { var u = -17.0; while u < 9 {
            let e = Steps.edge(n, u), p = Steps.xz(u + 0.1 * sin(t * 9), e + t); if !(Steps.edge(n + 1, u) - e - t < 0.25 || far(p.x, p.z) > 24 || hills(u * 0.2 + Double(n) * 3, Double(n), 2) < -0.12) { rice.append(row(V3(p.x, Steps.level(n) - 0.03, p.z), 0.34 + 0.12 * r.next())) }; u += 0.34
        }; t += 0.4 } }
        // Leaves on their stalks, and more of them further up, in heaps, under which nobody needs to go.
        var stalks: [Mesh] = [], leaves: [Rain.Leaf] = []
        for q in roofs {
            let s = sin(q.yaw), o = cos(q.yaw), base = land.y(q.x - s * q.size * 0.5, q.z - o * q.size * 0.5), top = V3(q.x, max(0, Steps.water(q.x, q.z)) + q.y, q.z), root = V3(q.x - s * q.size * 0.55, base - 0.1, q.z - o * q.size * 0.55)
            stalks.append(Mesh.limb([root, V3(root.x - s * q.size * 0.1, mix(root.y, top.y, 0.5), root.z - o * q.size * 0.1), V3(mix(root.x, q.x, 0.45), top.y - q.size * 0.06 + 0.02, mix(root.z, q.z, 0.45)), top], 0.035 * (0.5 + q.size), 0.016 * (0.5 + q.size), n: 12, around: 6, knots: 0).two("#ffffff", "#ffffff"))
            blocks.append(V3(root.x, root.z, 0.06 * (0.5 + q.size))); leaves.append(.init(top: top, size: q.size, yaw: q.yaw, full: r.next(0, 0.8)))
        }
        add(.together(stalks), Way("thing_corner", "leaf_stalk", shadow: "paper_shadow"), shadow: .still, mirrored: true)
        var heaps = Mesh(); let small = Mesh.heart(4, 16)
        for (x, z, n, s) in [(7, -9.4, 5, 1.3), (-5.2, -12.4, 5, 1.3), (1.6, -14.6, 4, 1.2), (9, -16.5, 5, 2), (-9, -6.6, 5, 1.1), (5.2, -23.5, 5, 2.3), (14, -26, 5, 2.8), (-5, -27, 4, 2.2)] as [(Double, Double, Int, Double)] { for i in 0..<n {
            let k = Double(i), g = k / Double(n) * 6.28 + x, e = s * (0.35 + 0.5 * (k * 0.618).truncatingRemainder(dividingBy: 1)), t = Turn(axis: V3(0, 1, 0), angle: g) * Turn(axis: V3(1, 0, 0), angle: 0.35), at = V3(x + sin(g) * e, land.y(x, z) + s * (0.55 + 0.9 * (k * 0.382).truncatingRemainder(dividingBy: 1)), z + cos(g) * e), i0 = UInt32(heaps.vertices.count)
            heaps.vertices += small.vertices.map { var v = $0; v.p = t.apply(v.p * (s * 0.62)) + at; v.n = t.apply(v.n); return v }; heaps.indices += small.indices.map { $0 + i0 }
        } }
        add(heaps, Way("thing_corner", "leaf_heap", shadow: "paper_shadow", both: true), shadow: .still)

        var s = Setting(Rain(leaves, rice: rice, &r)), lists = 0
        func each(_ m: Mesh, _ w: Way, _ rows: Int, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .each(mesh: meshes.count, list: lists, rows: rows), shadow: shadow, mirrored: mirrored)); meshes.append(m); lists += 1 }
        each(.heart(7, 30), Way("roof_corner", "roof_leaf", shadow: "roof_shadow", both: true), 3, shadow: .still, mirrored: true); each(.riceBlades, Way("rice_corner", "rice", both: true), 1)
        each(.rainLine, Way("rain_corner", "rain_line", both: true), 1); each(.splash, Way("splash_corner", "rain_line", both: true), 1); each(.splash, Way("splash_on_corner", "rain_line", both: true), 1)
        each(.frog, Way("frog_corner", "frog", shadow: "frog_shadow"), 3, shadow: .living, mirrored: true); each(.drop, Way("drop_corner", "rain_line"), 2); each(Motes.mesh(0.011), Motes.way, 3)
        // Grass on the rims only.
        s.growths = [Growth([.init(shape: Sprout(blades: 6, bend: 2, wide: 0.022, spread: 0.1, seed: 4), to: 9, per: 46, kept: 190), .init(shape: Sprout(blades: 5, bend: 1, wide: 0.05, spread: 0.18, seed: 8), to: 24, per: 15, kept: 420)], square: 2.4, seed: 5) { x, z in
            let q = Steps.at(x, z), run = ((q.u + Double(q.n) * 2.63) / 6.4).truncatingRemainder(dividingBy: 1), k = (run + 1).truncatingRemainder(dividingBy: 1), a = x - m.x, b = z - m.z; return (q.t > 0.06 && q.t < 0.5 && abs(k - 0.5) > 0.03 ? 1 : 0) + (nest(x, z) < 0.92 && (a * a + b * b).squareRoot() > 0.75 ? 1 : 0)
        }]
        s.meshes = meshes; s.pieces = pieces + [Piece(Way("rim_corner", "rim", both: true), .plants(0))]; s.mirror = 0; s.tilt = 0.05; s.over = 0.3

        var p = Place(c, land, s, heal: 7); p.center = (0, -8); p.band = 0.24; p.disc = 0; p.side = 0.03; p.blocks = blocks; p.after = [] // its sky is its own: only at night there is a moon in it
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others.
        let steps = Corner(x: 0.1, z: -0.1, face: nil, side: nil, r: 1.1), paddy = Corner(x: 0.85, z: 0.05, face: 0.8, side: nil, r: 0), leaf = Corner(x: 2.1, z: -1.6, face: nil, side: nil, r: 0.1), dry = Corner(x: m.x + 0.1, z: m.z + 0.1, face: nil, side: nil, r: 0.1)
        p.spots = ["PlaceKind_Terraces": steps, "PlaceKind_Paddies": paddy, "PlaceKind_BigLeaf": leaf, "PlaceKind_DryMound": dry, "PlaceKind_Clearing": steps, "PlaceKind_StreamBank": paddy, "PlaceKind_Thicket": leaf, "PlaceKind_Den": dry]
        return p
    }
}

extension Mesh {
    /// A broad leaf shaped like a heart, held where its stalk meets it: its tip along z, one long. In place of a color: how far out, and how far round.
    static func heart(_ R: Int, _ N: Int) -> Mesh {
        var m = Mesh()
        func put(_ t: Double, _ r: Double) {
            let c = cos(t), s = sin(t), b = abs(t) / .pi, k = b < 0.5 ? mix(1, 0.74, smooth(0, 0.42, b)) + 0.1 * exp(-b * 30) : mix(0.74, 0.16, smooth(0.86, 1, b)) - 0.1 * smooth(0.5, 0.8, b), x = s * k * r, z = c * k * r
            var v = Vertex(V3(x, 0.1 * abs(x) - 0.27 * r * r * k * k * (c > 0 ? 1 : 0.6) + 0.02 * sin(t * 9) * r * r, z)); v.r = Float(r); v.g = Float(t / 6.2832 + 0.5); m.vertices.append(v)
        }
        put(0, 0)
        for r in 1...R { for i in 0...N { put((Double(i) / Double(N) * 2 - 1) * .pi, Double(r) / Double(R)); let q = 1 + (r - 1) * (N + 1) + i; if i < N { m.indices += (r == 1 ? [0, q, q + 1] : [q - N - 1, q, q - N, q, q + 1, q - N]).map(UInt32.init) } } }
        m.smoothNormals(); return m
    }
    /// Blades of rice. In place of a color: how high on it a corner is.
    static let riceBlades: Mesh = { let s = Sprout(blades: 6, bend: 2, wide: 0.05, spread: 0.1, lean: (0.1, 0.42), long: (0.6, 1.1), seed: 4); var m = Mesh(); m.vertices = s.corners.map { var v = Vertex(V3(Double($0.x), Double($0.y), Double($0.z))); v.r = $0.w - 4 * ($0.w * 0.25).rounded(.down); return v }; m.indices = s.indices; return m }()
    static let rainLine: Mesh = { var m = Mesh(); m.vertices = [V3(-1, 0, 0), V3(1, 0, 0), V3(0, 1, 0)].map { Vertex($0) }; m.indices = [0, 1, 2]; return m }()
    /// Three points that jump up.
    static let splash: Mesh = { var m = Mesh(); m.vertices = [V3(-0.3, 0, 0), V3(0, 0, 0), V3(-1, 1, 0), V3(-0.15, 0, 0), V3(0.15, 0, 0), V3(0, 1.3, 0), V3(0, 0, 0), V3(0.3, 0, 0), V3(1, 0.9, 0)].map { Vertex($0) }; m.indices = (0..<9).map { $0 }; return m }()
    /// Eight planes, longer than broad.
    static let drop: Mesh = { var m = Mesh(); m.vertices = [V3(1, 0, 0), V3(-1, 0, 0), V3(0, 1, 0), V3(0, -1, 0), V3(0, 0, 1), V3(0, 0, -1)].map { Vertex($0 * V3(0.6, 1.5, 0.6)) }; m.indices = [0, 2, 4, 0, 4, 3, 0, 3, 5, 0, 5, 2, 1, 2, 5, 1, 5, 3, 1, 3, 4, 1, 4, 2]; return m }()
    /// A frog. In place of a color: 2 for an eye, 3 for its throat.
    static let frog: Mesh = {
        let w = "#ffffff"; func ball(_ r: Double, _ a: Int, _ b: Int, _ at: V3, _ size: V3 = .one, _ turn: Double = 0, _ kind: Double = 0) -> Mesh { Mesh.sphere(r, a, b).two(w, w, at: at, turnX: turn, size: size).marked(kind, 0) }
        var l = [ball(1, 10, 7, V3(0, 0.72, 0), V3(0.72, 0.56, 1), -0.5)]; for s in [-1.0, 1] { l += [ball(0.25, 7, 5, V3(s * 0.4, 1.36, 0.55), .one, 0, 2), ball(1, 7, 5, V3(s * 0.74, 0.32, -0.42), V3(0.24, 0.3, 0.62)), ball(1, 6, 4, V3(s * 0.42, 0.36, 0.66), V3(0.13, 0.42, 0.16))] }
        return together(l + [ball(0.42, 8, 6, V3(0, 0.66, 0.72), .one, 0, 3)])
    }()
}
