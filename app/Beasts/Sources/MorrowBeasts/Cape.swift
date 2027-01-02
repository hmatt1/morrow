// A blanket that somebody has on. It isn't a free cloth that is held somewhere and runs into the rest: it is laid over the body anew in every picture, and
// so nothing of that can come through.
//
// Across the body stand a few rows, from its neck to its rump and a little way down behind. For each of them the real surface of the body is asked how far
// out it is now, all round: skin, thighs, fur, and whatever lies flat under the blanket. Over that the cloth is drawn tight from above, as gravity would,
// falls straight down where the body is broadest, and lies on the ground with what is left of it. Who stands upright has it round its shoulders.
//
// Each corner only knows how far along its row it is. So the blanket comes off by sliding along that way: up one side, over the back, down the other and
// out on the ground. On the whole way it never is where the body is.
import Foundation

struct Cape: Sendable {
    private let byAddress = ByAddress()
    static let n = Cloth.n, rays = 32
    /// Which thing it is. How far across from its middle to its edge, and how long it is from neck to rump.
    let id: Int, half: Double, long: Double
    /// Whoever stands upright has it round its shoulders, and doesn't have it hang over its back.
    let round: Bool
    /// It lies over plates, whose corners stand out.
    private let plates: Bool
    /// Where each row lies: how far along the spine from its rump, or less than 0: how far round its rump, or below it.
    private let rows: [Double]
    /// How far to each side each row reaches, as a part of all of it: who has legs that go up beside its back has it between them.
    private let most: [Double]
    /// Which corners of its mesh are under it: on which row, and whether that is on a leg, which goes to and fro, or on a part. Plates have few corners, so there the middle between two is asked as well.
    private struct Under: Sendable { let i: Int, j: Int, row: Double, leg: Bool, part: Bool }
    private let under: [Under], fur: [Under]
    private var out: [Double]
    /// Where its corners were as it was put on, where they hung a moment ago, and how far it is on: it flies there, spreads out flat on its back, and bends down round it.
    var from: [V3], was: [V3] = [], on = 0.0
    /// How far it has slid to one side by now, how long that has gone on, and whether somebody pulls it off. Nil: it stays on.
    var slid = 0.0, side = 1.0, off: Double?, pulled = false
    /// It wasn't brought, but let go of above them: it comes down from where it is.
    var laid = false
    /// For how long it has had it on, and for how long it has been said that it hasn't.
    var worn = 0.0, over = 0.0

    /// How long each of its two sides is between two corners.
    var cell: SIMD2<Double> { SIMD2(2 * half, long) / Double(Self.n - 1) }

    init(_ id: Int, _ g: Grown, _ hair: Hair?, from: [V3]) {
        let P = g.plan, R = P.R, n = Self.n, NT = P.NT; self.id = id; self.from = from; plates = P.pool[P.parts].contains { $0.plate }; round = P.leaning < 0.45 && !P.long
        var arc = [0.0]; for i in 0..<NT { arc.append(arc[i] + P.len[i]) }; let all = arc[NT]
        func at(_ a: Double) -> (Int, Double) { let k = min(NT - 1, max(0, (arc.firstIndex { $0 > a } ?? NT) - 1)); return (k, (a - arc[k]) / max(1e-9, P.len[k])) }
        func middle(_ a: Double) -> V3 { let (k, f) = at(a); return P.rest.p[k] + P.rest.T[k] * (f * P.len[k]) }
        // It begins behind the head, and ends before the tail, or a little way round the rump.
        var front = all; while front > 0.45 * all, length(middle(front) - P.headC) < P.headR * (P.one ? 0.85 : 1.05) { front -= 0.02 * all }
        let r0 = P.r[0], parts = P.pool[P.parts]; var round0 = P.long ? 0 : 0.85; func hides(_ q: Part) -> Bool { q.region == .back && q.drawn && !q.limb }
        for q in parts where q.drawn && q.tail && q.len > 0.25 * P.S { if let b = Optional(q.at - P.rest.p[0]) { let z = -dot(b, P.rest.T[0]), y = dot(b, P.rest.D[0]); round0 = min(round0, atan2(z, max(y, 1e-3)) - q.broad(0.05) * 1.1 / max(r0, 1e-3) - 0.08) } }
        var back = round0 > 0 ? -round0 * r0 : min(0.18 * all, -round0 * R); if P.long { back = max(back, front - 9 * R) }; if round { back = -max(0.25 * R, min(0.9 * R, (P.rest.p[0].y - r0 * 0.2) * 0.75)) }; if front - back < 1.1 * R { back = front - 1.1 * R }
        rows = (0..<n).map { mix(front, back, Double($0) / Double(n - 1)) }; long = front - back
        // So far down that it ends above its feet. Where legs or parts that carry it rise beside its back it ends before those.
        half = round ? 2.0 * R * 1.12 : R * 1.75 + (P.long ? 1.1 * R : clamp(P.H - 0.25 * R, 0.5 * R, 1.3 * R))
        var limits = [Double](repeating: 1, count: n), step = long / Double(n - 1); step = max(step, 1e-6); let half = half
        func ends(_ root: V3, _ rad: Double, _ node: Int) {
            let o = root - P.rest.p[node], a = atan2(abs(dot(o, cross(P.rest.D[node], P.rest.T[node]))), dot(o, P.rest.D[node])), far = max(0.25, (a - rad / R - 0.15)) * R * 1.05 / half, k = (front - (arc[min(node, NT)] + dot(o, P.rest.T[node]))) / step
            for i in 0..<n where abs(Double(i) - k) * step < rad + 0.35 * R { limits[i] = min(limits[i], far) }
        }
        for l in P.legs where l.arch && l.rad > 0.45 * R /* thin ones come out of it as out of sleeves */ { ends(l.hip, l.rad, min(l.node, NT - 1)) }; for q in parts where q.limb && q.node != nil && q.rad > 0.45 * R { ends(q.at, q.rad, min(q.node!, NT - 1)) }
        for _ in 0..<3 { let l = limits; for i in 0..<n { limits[i] = min(l[i], (l[max(0, i - 1)] + l[i] + l[min(n - 1, i + 1)]) / 3) } }; if !round { for i in 0..<n where rows[i] < 0 { let t = min(1, -rows[i] / r0); limits[i] *= 1 - 0.3 * t * t } }; most = limits // its corners behind hang round and not in points

        // What is under it: of every corner only the strongest bone is asked. Its head, its tail, whatever carries it and whatever looks stays free.
        var what = [Int: Int](); for (i, l) in P.legs.enumerated() { for (j, b) in l.bones.enumerated() { what[b] = j < 2 && !l.arch ? -2 - i : 999 } }; let slits = Self.through(g); for i in P.parts { let q = P.pool[i], looks = P.eyes.contains { $0.part == i || P.pool[$0.part].host == i }; for b in q.bones { what[b] = hides(q) && !q.tail && !looks && !slits.contains(i) ? i : 999 } }
        func row(_ p: V3) -> (Double, V3)? { // on which row, and how far from the spine there
            var best = 1e9, a = 0.0, o = V3.zero; for i in 0..<NT { let x = p - P.rest.p[i], t = min(max(dot(x, P.rest.T[i]), i > 0 ? 0 : -9 * R), i < NT - 1 ? P.len[i] : 9 * R), q = x - P.rest.T[i] * max(t, 0), d = dot(q, q); if d < best { best = d; a = arc[i] + t; o = q } }
            if a < 0 { let z = -a, y = dot(p - P.rest.p[0], P.rest.D[0]); a = P.leaning < 0.45 && !P.long ? a : y > 0 || z < 1e-6 ? -atan2(z, max(y, 1e-6)) * r0 : -99 }; return a < -90 ? nil : ((front - a) / step, o)
        }
        var rowOf = [Int: Double](), flat = Set<Int>(); var l: [Under] = [], c = 0; let bones = P.N; l.reserveCapacity(2400)
        for (i, v) in g.solid.corners.enumerated() {
            var b = 0; for k in 1..<4 where v.weights[k] > v.weights[b] { b = k }; let bone = Int(v.bones[b]), kind = bone < bones ? -1 : bone == bones ? 999 : what[bone] ?? 999; if kind == 999 || v.head > 0.6 { continue }
            c += 1; if kind == -1 ? c % 2 == 0 : kind < -1 && c % 3 != 0 { continue }; let p = V3(Double(v.x), Double(v.y), Double(v.z)); guard let (k, o) = row(p), k > -5, k < Double(n) + 4, kind < 0 || k > -2 && k < Double(n) + 3 else { continue }; if kind >= 0, length(o) > 3.4 * R { continue }; rowOf[i] = k; l.append(Under(i: i, j: i, row: k, leg: kind != -1 || k < -1.2 || k > Double(n) + 0.2, part: kind >= 0)); if kind >= 0 { flat.insert(i) }
        }
        let ix = g.solid.indices; for t in stride(from: 0, to: ix.count, by: 3) where flat.contains(Int(ix[t])) { for (a, b) in [(Int(ix[t]), Int(ix[t + 1])), (Int(ix[t + 1]), Int(ix[t + 2])), (Int(ix[t + 2]), Int(ix[t]))] where a < b { if let u = rowOf[a], let v = rowOf[b] { l.append(Under(i: a, j: b, row: (u + v) / 2, leg: true, part: true)) } } }
        under = l; var f: [Under] = []
        if let hair { for (j, lock) in hair.locks.enumerated() { if let node = lock.node, node < NT { let p = lock.at, k = (front - arc[node] - dot(p - P.rest.p[node], P.rest.T[node])) / step; if k > -1, k < Double(n) { for m in 2..<(hair.n * 2) { f.append(Under(i: j * hair.n * 2 + m, j: 0, row: k, leg: true, part: false)) } } } } }; fur = f
        out = [Double](repeating: 0, count: n * Self.rays); was = from
    }

    /// What stands so high off its back that a blanket over it would be a tent: wings, sails, spears. These go through it, as through a slit. Parts, by their number.
    static func through(_ g: Grown) -> Set<Int> { let P = g.plan; var l = Set(heights(g).filter { (i, h) in h > 2.4 && (P.pool[i].way == .stretch || P.pool[i].way == .spread || P.pool[i].hardness > 0.6) }.keys)
        // And with them whatever grows on them.
        for i in P.parts { var h = P.pool[i].host; while let k = h { if l.contains(k) { l.insert(i) }; h = P.pool[k].host } }; return l }
    /// How far what it has on its back reaches from its middle, in its trunk's radii.
    private static func heights(_ g: Grown) -> [Int: Double] {
        let P = g.plan; var of = [Int: Int](), l = [Int: Double](); for i in P.parts { let q = P.pool[i]; if q.region == .back, q.drawn, !q.limb, !q.tail { for b in q.bones { of[b] = i } } }; if of.isEmpty { return [:] }
        for v in g.solid.corners { var b = 0; for k in 1..<4 where v.weights[k] > v.weights[b] { b = k }; guard let i = of[Int(v.bones[b])] else { continue }; let p = V3(Double(v.x), Double(v.y), Double(v.z)); var best = 1e9; for s in 0..<P.NT { let x = p - P.rest.p[s], t = min(max(dot(x, P.rest.T[s]), 0), P.len[s]); best = min(best, length(x - P.rest.T[s] * t)) }; l[i] = max(l[i] ?? 0, best / P.R) }; return l
    }

    /// Where a row is now: its middle, and its three axes: up, to its left, and forward.
    private func frame(_ k: Int, _ rig: Rig) -> (c: V3, D: V3, X: V3, T: V3) {
        let P = rig.P, a = rows[k]; if a < 0 {
            if round { return (rig.spine[0] + UP * a, rig.D[0], rig.X[0], rig.T[0]) }; let t = -a / P.r[0]; return (rig.spine[0], rig.D[0] * cos(t) - rig.T[0] * sin(t), rig.X[0], rig.T[0] * cos(t) + rig.D[0] * sin(t))
        }
        var i = 0, left = a; while i < P.NT - 1, left > P.len[i] { left -= P.len[i]; i += 1 }; let f = clamp(left / max(1e-9, P.len[i])), c = lerp(rig.spine[i], rig.spine[i + 1], f), j = f < 0.5 ? max(0, i - 1) : min(P.NT - 1, i + 1), w = abs(f - 0.5)
        let D = normalize(lerp(rig.D[i], rig.D[j], w)), T = normalize(lerp(rig.T[i], rig.T[j], w)), X = normalize(cross(D, T)); return (c, normalize(cross(T, X)), X, T)
    }

    /// How far a body reaches from its middle, with its feet.
    private func solidReach(_ rig: Rig) -> Double { func off(_ p: V3) -> Double { hypot(p.x - rig.mid.x, p.z - rig.mid.z) }; var m = off(rig.head) + rig.P.headR; for i in 0..<rig.P.N { m = max(m, off(rig.spine[i]) + rig.P.r[i]) }; for l in rig.legs { m = max(m, off(l.w) + 0.2 * rig.P.S) }; return m }

    /// Lays it over whoever has it on, as they are now.
    mutating func lay(_ dt: Double, _ rig: Rig, _ g: Grown, _ hair: Hair?, _ ground: Ground) -> [V3] {
        let n = Self.n, B = Self.rays, P = rig.P, R = P.R, S = P.S, thick = 0.014 * S + (plates ? 0.09 : 0.045) * R + 0.004, step = long / Double(n - 1); let at = (0..<n).map { frame($0, rig) }
        // How far out its body is, all round each row.
        var far = [Double](repeating: 0, count: n * B); for k in 0..<n { let a = max(0, rows[k]), (i, f) = { () -> (Int, Double) in var i = 0, l = a; while i < P.NT - 1, l > P.len[i] { l -= P.len[i]; i += 1 }; return (i, clamp(l / max(1e-9, P.len[i]))) }(), r = mix(P.r[i], P.r[i + 1], f) * rig.thin[min(i, rig.thin.count - 1)]; for j in 0..<B { far[k * B + j] = r } }
        var skin = [Bone](); skin.reserveCapacity(rig.bones.count); for i in rig.bones.indices { skin.append(rig.bones[i] * rig.inverse[i]) }
        func touch(_ p: V3, _ row: Double, _ leg: Bool, _ limit: Double, _ part: Bool = false) {
            var row = row; if leg { let k = min(n - 1, max(0, Int(row.rounded()))), q = at[k]; row = Double(k) - dot(p - q.c, q.T) / step; if row < (part ? -1.5 : -1) || row > Double(n) + (part ? 1.8 : 0) { return } }
            let k0 = min(n - 1, max(0, Int(row.rounded(.down)))), k1 = min(n - 1, k0 + 1); for k in k0...k1 {
                let q = at[k], o = p - q.c, x = dot(o, q.X), y = dot(o, q.D), d = (x * x + y * y).squareRoot(); if d > limit { continue }; var a = atan2(x, y) / (2 * .pi); if a < 0 { a += 1 }; let b = a * Double(B), j = Int(b) % B, m = (j + 1) % B; if far[k * B + j] < d { far[k * B + j] = d }; if far[k * B + m] < d { far[k * B + m] = d }
            }
        }
        g.solid.corners.withUnsafeBufferPointer { v in for u in under {
            func where_(_ i: Int) -> V3 { let c = v[i], p = V3(Double(c.x), Double(c.y), Double(c.z)); var q = V3.zero; for k in 0..<4 where c.weights[k] > 0.001 { q += skin[Int(c.bones[k])].place(p) * Double(c.weights[k]) }; return q }
            let q = u.i == u.j ? where_(u.i) : (where_(u.i) + where_(u.j)) * 0.5; touch(q, u.row, u.leg, u.part ? 3.4 * R : 2.6 * R, u.part); if u.part, u.row > -1.2, u.row < Double(n) + 0.8 { touch(q, u.row, false, 3.4 * R) }
        } }
        if let hair { for u in fur { let h = hair.at[u.i]; touch(V3(Double(h.x), Double(h.y), Double(h.z)), u.row, true, 2.2 * R) } }
        // A little more than that, without a dent, and not trembling with every hair.
        var wide = far; for k in 0..<n { for j in 0..<B { var m = 0.0; for a in max(0, k - 1)...min(n - 1, k + 1) { m = max(m, far[a * B + (j + B - 1) % B], far[a * B + j], far[a * B + (j + 1) % B]) }; wide[k * B + j] = mix(far[k * B + j], m, 0.75) } }
        // Where its back bends, a straight piece of cloth from one row to the next would cut the corner.
        for k in 0..<n { var b = 1.0; for a in [max(0, k - 1), min(n - 1, k + 1)] { b = min(b, dot(at[k].T, at[a].T)) }; let c = 1 / max(0.75, ((1 + max(-0.5, b)) / 2).squareRoot()); if c > 1.001 { for j in 0..<B { wide[k * B + j] *= 1 + (c - 1) * 1.3 } } }
        for i in out.indices { let to = wide[i] + thick; out[i] = on == 0 || to > out[i] ? to : toward(out[i], to, 7, dt) }

        // Row by row the cloth over that.
        var p = [V3](repeating: .zero, count: n * n), loose = [Double](repeating: 0, count: n * n), aside = [V3](repeating: .zero, count: n), spread = p
        for k in 0..<n {
            let q = at[k], cap = rows[k] < 0, steep = V3(0, 1, 0) - q.T * q.T.y, lean = smooth(0.35, 0.75, length(steep)); var up = SIMD2(0.0, 1.0); if !round && !cap { let u = SIMD2(dot(steep, q.X), dot(steep, q.D)), v = SIMD2(0, 1) + (u - SIMD2(0, 1)) * lean, l = (v * v).sum().squareRoot(); if l > 1e-3 { up = v / l } }
            let across = SIMD2(up.y, -up.x); var pts: [SIMD2<Double>] = []; pts.reserveCapacity(B); for j in 0..<B { let a = Double(j) / Double(B) * 2 * .pi, r = out[k * B + j], v = SIMD2(sin(a) * r, cos(a) * r); pts.append(SIMD2((v * across).sum(), (v * up).sum())) }
            func world(_ v: SIMD2<Double>) -> V3 { let w = across * v.x + up * v.y; return q.c + q.X * w.x + q.D * w.y }
            pts.sort { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }; func turns(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>) -> Double { (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) }
            var hull: [SIMD2<Double>] = []; hull.reserveCapacity(B); for v in pts { while hull.count > 1, turns(hull[hull.count - 2], hull[hull.count - 1], v) >= 0 { hull.removeLast() }; hull.append(v) } // from its one side over the top to its other
            if round { let top = hull.count; for v in pts.reversed().dropFirst() { while hull.count > top, turns(hull[hull.count - 2], hull[hull.count - 1], v) >= 0 { hull.removeLast() }; hull.append(v) }; hull.removeLast() }
            // Where its middle is: over its back, wherever that looks.
            let m = hull.count, back = SIMD2(-up.x * 1.0, up.y), middle = { () -> (Int, Double) in let b = SIMD2((SIMD2(0, 1) * across).sum(), (SIMD2(0, 1) * up).sum()); _ = back; for i in 0..<(round ? m : m - 1) { let a = hull[i], c = hull[(i + 1) % m], x = a.x * b.y - a.y * b.x, y = c.x * b.y - c.y * b.x; if x <= 0 && y > 0 { return (i, x == y ? 0 : x / (x - y)) } }; return (b.x < 0 ? 0 : max(0, m - 2), b.x < 0 ? 0 : 1) }()
            let l0 = world(hull[0]), l1 = world(hull[m - 1]); var flat = V3(l1.x - l0.x, 0, l1.z - l0.z); flat = length(flat) > 1e-6 ? normalize(flat) : V3(q.X.x, 0, q.X.z); aside[k] = flat; let top = hull.map { world($0) }.max { round ? dot($0 - q.c, q.D) < dot($1 - q.c, q.D) : $0.y < $1.y }!, from = round ? q.D : UP, over = world(hull[middle.0]), base = over + from * max(0, dot(top - over, from)), sideways = round ? q.X : flat; let behind = V3(-q.T.x, 0, -q.T.z)
            for i in 0..<n {
                do { let u = (Double(i) / Double(n - 1) * 2 - 1) * half; spread[k * n + i] = base + sideways * u + from * (0.03 * S) }
                let share = Double(i) / Double(n - 1) * 2 - 1, s = share * half * most[k] + slid * side, way = s < 0 ? -1 : 1; var left = abs(s), a = way > 0 ? middle.0 : middle.0 + 1, here = hull[middle.0] + (hull[(middle.0 + 1) % m] - hull[middle.0]) * middle.1, place: V3?
                for _ in 0..<(round ? m : m + 1) { a = way > 0 ? a + 1 : a - 1; if !round && (a < 0 || a >= m) { break }; let to = hull[(a + 4 * m) % m], d = to - here, l = (d * d).sum().squareRoot(); if left <= l { place = world(here + d * (l > 0 ? left / l : 0)); break }; left -= l; here = to }
                let c = k * n + i
                if let place { p[c] = place; loose[c] = round ? 0.25 : 0 } else if round { p[c] = world(here) } else {
                    // Past the broadest of it: straight down, a little outward in folds, and out on the ground.
                    let end = world(here), high = end.y - ground.y(end.x, end.z) - 0.012, o = flat * Double(way), fan = cap ? behind * (min(1, -rows[k] / P.r[0]) * min(left, R) * 0.75) : .zero, fold = (0.11 + 0.07 * sin(Double(k) * 2.3 + Double(way))) * min(left, max(0, high))
                    if left <= high { p[c] = end - UP * left + o * fold + fan } else { let x = end + o * (fold + (left - max(0, high)) * 0.94) + fan; p[c] = V3(x.x, ground.y(x.x, x.z) + 0.012 + 0.02 * S * (0.5 + 0.5 * sin(Double(k) * 1.7 + left / R * 4)), x.z) }
                    loose[c] = clamp(left / (0.6 * R))
                }
            }
        }
        // Its own head may lie on it or against it, and never in it.
        let head = rig.head, hr = P.headR * 1.06 + thick; for i in p.indices { let d = p[i] - head, l = length(d); if l < hr { p[i] = head + (l > 1e-6 ? d / l : UP) * hr } }
        // Who is long may lie beside itself: there it lies over that as well.
        if P.long { let a1 = rows[n - 1], a0 = rows[0]; var arc = 0.0; for s in 0..<P.NT { let a = arc; arc += P.len[s]; let mid = (a + arc) / 2, r = P.r[s] * 1.05 + thick, c = (rig.spine[s] + rig.spine[s + 1]) * 0.5; for k in 0..<n where abs(rows[k] - mid) > 2.2 * R || mid < a1 || mid > a0 { for i in 0..<n { let d = p[k * n + i] - c, l = d.x * d.x + d.z * d.z; if l < r * r, abs(rows[k] - mid) > 1.6 * R { let top = c.y + (r * r - l).squareRoot(); if p[k * n + i].y < top { p[k * n + i].y = top } } } } } }
        // What hangs down swings after it, but never inward.
        if on > 0 { for k in 0..<n { for i in 0..<n { let c = k * n + i, w = loose[c]; if w > 0 { var d = was[c] - p[c]; let o = aside[k] * (i * 2 < n - 1 ? -1.0 : 1), x = dot(d, o); if x < 0 { d -= o * x }; d.y = max(d.y, -0.1 * R); let l = length(d); if l > 0.16 * R { d *= 0.16 * R / l }; p[c] += d * (w * exp(-dt * mix(40, 11, w))) } } } }
        was = p; for i in p.indices { let g = ground.y(p[i].x, p[i].z) + 0.01; if p[i].y < g { p[i].y = g } }
        // It comes as hands bring it: gathered up and round to its side, or behind whoever stands upright; over it, spread out flat; and then it bends down, its edges last.
        if on < 1 {
            on = min(1, on + dt / 2.2); let about = smooth(0, 0.22, on), there = smooth(0.2, 0.42, on), high = 1 - smooth(0.4, 0.56, on), heap = from.reduce(V3.zero, +) / Double(from.count), q = at[n / 2], far = solidReach(rig) + 0.3 * S + 0.45 * (from.map { hypot($0.x - heap.x, $0.z - heap.z) }.max() ?? 0)
            let a0 = atan2(heap.x - rig.mid.x, heap.z - rig.mid.z), ahead = atan2(sin(rig.heading), cos(rig.heading)), turnTo = round ? ahead + .pi : ahead + (sin(a0 - ahead) < 0 ? -1.0 : 1) * .pi / 2; var turn = (turnTo - a0).truncatingRemainder(dividingBy: 2 * .pi); if turn > .pi { turn -= 2 * .pi } else if turn < -.pi { turn += 2 * .pi }
            let r0 = hypot(heap.x - rig.mid.x, heap.z - rig.mid.z), angle = a0 + turn * about, r = mix(r0, max(r0, far), smooth(0, 0.06, on)) + (far - max(r0, far)) * about, beside = V3(rig.mid.x + sin(angle) * r, 0, rig.mid.z + cos(angle) * r), gather = smooth(0, 0.1, on), size = mix(1, 0.28, gather), reach = (from.map { length($0 - heap) }.max() ?? 0), up = round ? q.D : UP
            for k in 0..<n { for i in 0..<n {
                let c = k * n + i, e = abs(Double(i) / Double(n - 1) * 2 - 1), t = smooth(0.52 + 0.14 * e, 0.8 + 0.2 * e, on); if t >= 1 { continue }; var f = spread[c] + up * (0.75 * S * high - 0.3 * half * e * e * high); if there < 1 {
                    let w = from[c] - heap, /* gathered up it hangs down from where hands have it */ l = length(w), a = beside + w * size + UP * (heap.y + (0.3 * S + 0.8 * reach) * smooth(0, 0.14, on) - 0.8 * gather * l), m = spread[n * n / 2], b = V3(beside.x, 0, beside.z) + UP * (m.y + (round ? 0 : 0.95 * S)) + (spread[c] - m) * 0.7; f = there < 0.4 ? lerp(a, b, smooth(0, 1, there / 0.4)) : lerp(b, f, smooth(0, 1, (there - 0.4) / 0.6)) }
                if laid { let a = smooth(0.3, 0.56, on); f = lerp(from[c], spread[c], a) + up * (0.8 * S * sin(.pi * a)) }; p[c] = lerp(f, p[c], t); let g = ground.y(p[c].x, p[c].z) + 0.01; if p[c].y < g { p[c].y = g }
            } }
        }
        return p
    }
    /// A finger has it at one corner: that corner is there, and what is near it comes along. It slides after the finger to that side. True as soon as there is so little left on them that it comes off.
    mutating func pulled(_ p: inout [V3], _ i: Int, to f: V3, _ dt: Double, _ rig: Rig, _ ground: Ground) -> Bool {
        let n = Self.n, v = f - p[i], l = length(v), a = V3(rig.X[rig.P.NT / 2].x, 0, rig.X[rig.P.NT / 2].z), x = dot(v, length(a) > 1e-6 ? normalize(a) : rig.X[0]), R = rig.P.R; if slid == 0 { side = x < 0 ? -1 : 1 }; slid = max(0, slid + clamp(x * side * 5, -2 * R, 9 * R) * dt)
        let c = cell, wide = 0.45 * max(half, long * 0.5); for k in p.indices { let u = hypot(Double(k % n - i % n) * c.x, Double(k / n - i / n) * c.y), w = exp(-(u * u) / (wide * wide)) * min(1, 1.4 * half / max(l, 1e-6)); p[k] += v * (k == i ? 1 : w); let g = ground.y(p[k].x, p[k].z) + 0.01; if p[k].y < g { p[k].y = g } }; return l > 0.9 * half || slid > 1.25 * half
    }
}
