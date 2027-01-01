// The parts of a body while they find their places: compose, place, spread and what keeps a face free. The second half of maker/plan.js.
import Foundation

/// Where the core's regions of a head are and which way they look: Core_Morrow in the ontology. From behind to the front, in degrees from ahead.
private let HEAD: [Region: (leaning: Double, turned: Double, from: Double, to: Double, around: Double)] = [.crown: (0.4, 0, 118, 48, 1), .brow: (0.2, 0, 72, 22, 1.5), .muzzle: (0.1, 0.5, 66, 14, -1.6)]

struct Planner {
    let S: Double, R: Double, headR: Double, headC: V3, NT: Int, one: Bool, rest: Spine, r: [Double]
    /// First its legs, then everything else.
    var P: [Part] = []

    init(S: Double, R: Double, headR: Double, headC: V3, NT: Int, one: Bool, rest: Spine, r: [Double]) { self.S = S; self.R = R; self.headR = headR; self.headC = headC; self.NT = NT; self.one = one; self.rest = rest; self.r = r }

    /// What makes a body one design. Rules of the hand, not of nature:
    ///   - one thing is the largest: the hero grows a little, what competes with it shrinks a little
    ///   - several of a kind stand in a row with even steps, and swell and fade like a phrase
    mutating func compose(_ all: Range<Int>) {
        func ext(_ q: Part) -> Double { q.len * (0.5 + (q.rad / S) * 1.6) }
        let seen = all.filter { P[$0].side >= 0 && P[$0].seeing < 0.3 && !P[$0].limb && P[$0].region != .muzzle }.largestFirst { ext(P[$0]) }
        if seen.count > 1 {
            let h = seen[0], next = ext(P[seen[1]]), clear = ext(P[h]) / (next == 0 ? 1 : next), kind = P[h].kind, way = P[h].way
            for i in all {
                if P[i].kind == kind { P[i].len *= 1.1; P[i].rad *= 1.08; P[i].hero = true } else if !P[i].limb && P[i].seeing < 0.3 && P[i].way != way && ext(P[i]) > ext(P[h]) * 0.5 { let k = mix(0.72, 1, clamp((clear - 1) / 0.8)); P[i].len *= k; P[i].rad *= k }
            }
        } else if let h = seen.first { let kind = P[h].kind; for i in all where P[i].kind == kind { P[i].hero = true } }
        var rows: [(key: String, of: [Int])] = []
        for i in all {
            let q = P[i]; if q.region == .muzzle || q.region == .brow || q.host != nil || q.seeing >= 0.3 { continue }
            let k = "\(q.region),\(q.side),\(q.way?.rawValue ?? ""),\(Int(round(abs(aside(q.around)) * 6))),\(q.under)"
            if let n = rows.firstIndex(where: { $0.key == k }) { rows[n].of.append(i) } else { rows.append((k, [i])) }
        }
        for (_, row) in rows where row.count >= 3 {
            let along = row.map { P[$0].along }, sides = row.map { aside(P[$0].around) }
            if along.max()! - along.min()! < 0.04 && sides.max()! - sides.min()! > 0.06 { continue } // side by side at one height: a ring or a fan, and meant so
            let l = row.smallestFirst { P[$0].along }, n = Double(l.count), lo = P[l[0]].along, hi = P[l[l.count - 1]].along, need = min(0.92, max(hi - lo, (n - 1) * 0.085)), mid = clamp((lo + hi) / 2, need / 2 + 0.02, 0.98 - need / 2)
            let len = l.reduce(0) { $0 + P[$1].len } / n, rad = l.reduce(0) { $0 + P[$1].rad } / n, lean = l.reduce(0) { $0 + P[$1].leaning } / n
            for (i, k) in l.enumerated() {
                let t = Double(i) / (n - 1), swell = P[k].limb ? 1 : 0.62 + 0.5 * sin(.pi * mix(0.16, 0.86, t))
                P[k].along = mid + (t - 0.5) * need; P[k].len = mix(P[k].len, len, 0.7) * swell; P[k].rad = min(mix(P[k].rad, rad, 0.7) * swell, P[k].way == .spread ? 9 : R * 0.9); P[k].leaning = mix(P[k].leaning, lean, 0.75) + (P[k].limb ? 0 : (0.5 - t) * 0.12)
            }
        }
    }

    /// One broad, round, soft thing on top of a head is a hat in one piece: as wide as it is broad, as high as it is long. Nothing else there is
    /// larger than the head, and a leg is never a thread.
    mutating func hats(_ all: Range<Int>) {
        for i in all {
            var q = P[i]; let crown = q.region == .crown
            if crown && q.host == nil && q.side == 0 && q.way == .cover && q.width >= 0.75 && q.flatness < 0.5 && q.down < 0.3 && q.seeing < 0.3 { q.hat = true; q.rad = headR * mix(1.1, 1.9, (q.width - 0.75) * 4); q.len = q.rad * mix(0.3, 1, clamp(q.length * 2)); q.bend = 0 }
            if !q.hat && crown && q.way != .spread && q.flatness < 0.6 && q.rad > headR * 0.85 { let k = (headR * 0.85) / q.rad; q.rad *= k; q.len = min(q.len, q.len * k * 1.3) }
            if q.limb { q.rad = max(q.rad, q.len * 0.026) }; P[i] = q
        }
    }

    /// Where a part sits, at rest, and the frame it starts with.
    mutating func place(_ i: Int) {
        var q = P[i], F: Frame, at: V3
        if let n = q.host {
            let h = P[n], k = clamp(q.along, 0.04, 1), c = h.curve(k), rr = h.broad(k), t = q.around * TAU; F = c.F.child(q.leaning, q.turned).roll(q.rolled); at = c.p
            if k < 0.97 { let up = cos(t) * rr * (1 - h.flatness * 0.8), out = sin(t) * rr * (h.side < 0 ? -1 : 1), o: V3 = c.F.U * up + c.F.X * out; at += o * 0.75 }
            if h.side < 0 { F = c.F.mirror.child(q.leaning, q.turned).roll(q.rolled).mirror }; q.hostAt = k
        } else if q.region == .back {
            let al = q.under ? clamp((legAt(q.along) - 0.03) / 0.77, 0, 1.05) : q.along, t = mix(0.03, 0.8, al) * Double(NT), n = min(NT - 1, Int(t.rounded(.down))), f = t - Double(n), c = lerp(rest.p[n], rest.p[n + 1], f)
            let core = Frame(rest.T[n], rest.D[n]), az = (q.under ? 0.5 - q.around : q.around) * TAU, rr = mix(r[n], r[n + 1], f), armor = q.hardness > 0.5 && q.flatness > 0.35 && q.leaning > 0.3 && q.rolled == 0
            F = core.child(0.5, q.under ? 0.5 : 0).child(q.leaning, q.turned); at = c + core.U * (cos(az) * rr * 0.8) + core.X * (sin(az) * rr * 0.8); q.node = n; if q.limb { F = Frame(core.X * 0.8 + UP * 0.6, UP) }
            if one { // A body that is one with its head is covered from its rump to its brow.
                let th = mix(-115, 62, al) * RAD, u = V3(sin(az), cos(az), 0), n3 = u * cos(th) + AHEAD * sin(th), z0 = rest.p[0].z - r[0], z1 = headC.z + headR, hz = (z1 - z0) / 2, hr = max(r.max()!, headR)
                at = V3(0, mix(rest.p[1].y, headC.y, 0.5), (z0 + z1) / 2) + V3(n3.x * hr, n3.y * hr, n3.z * hz) * 0.99; q.node = th < 0.2 ? min(1, NT - 1) : NT - 1
                if armor { F = Frame(u * sin(th) + AHEAD * -cos(th) + n3 * 0.2, -n3); q.plate = true }
            } else if armor { // Armor lies on the body it covers, whatever way that falls off, unless it says itself which side of it is up.
                let fall = asin(clamp((0.55 - t / Double(NT)) * 1.7, -0.7, 0.92)), out = core.U * cos(az) + core.X * sin(az), back = core.W * -cos(fall) + out * (-sin(fall) + 0.16)
                F = Frame(back, -(out * cos(fall) + core.W * -sin(fall))); at += core.W * (-rr * 0.2 * max(0, sin(fall))); q.plate = true
            }
            // What sits at the very end of it goes on from the spine, as a tail does.
            if !one && !q.under && q.along < 0.14 && q.side == 0 && abs(aside(q.around)) < 0.2 {
                at += core.U * (-rr * 0.45) + core.W * (-rr * 0.55); q.tail = true; if F.W.z > -0.4 || F.W.y < -0.3 { F = Frame(V3(F.W.x, max(F.W.y, -0.25), min(F.W.z, -0.55)), V3(0, -1, 0)) }
            }
        } else {
            let g = HEAD[q.region]!, po = mix(g.from, g.to, q.along) * RAD, az = (q.region == .muzzle ? .pi : 0) + clamp(aside(q.around), -0.5, 0.5) * TAU * g.around, d = V3(sin(az) * sin(po), cos(az) * sin(po), cos(po))
            F = Frame(AHEAD, UP).child(g.leaning, g.turned).child(q.leaning, q.turned); at = headC + d * (headR * 0.86); q.onHead = d
            if q.hat { at = headC + UP * (headR * 0.5); F = Frame(V3(F.W.x * 0.25, 1, -0.14), AHEAD) }
            // Nothing hangs before the face, and what is thick sits further back on the head.
            if !q.hat && q.region == .crown && (q.plume > 0.3 || q.way == .cover) && q.rad > headR * 0.45 { let b = clamp((q.rad / headR - 0.45) * 0.9, 0, 0.8); at += V3(0, 0.25, -1) * (headR * b); F = Frame(V3(F.W.x, max(F.W.y, 0.2), min(F.W.z, -b)), F.U) }
            if q.region == .crown && F.W.z > 0.35 && q.hardness <= 0.3 { F = Frame(V3(F.W.x, F.W.y + 0.3, F.W.z * 0.3), F.U) }
        }
        if q.host == nil { if !q.limb { F = F.roll(q.rolled) }; if q.side < 0 { F = F.mirror; at.x = -at.x; if let d = q.onHead { q.onHead = V3(-d.x, d.y, d.z) } } }
        q.at = at; line(&q, F); P[i] = q
    }

    /// The line a part grows along, from a frame. It curves away from its upper side; more towards the tip. What is long and soft hangs.
    func line(_ q: inout Part, _ F: Frame) {
        q.F = F; let K = q.limb ? 5 : q.hat ? 3 : q.bend > 0.88 ? 15 : q.len < q.rad * 1.2 ? 2 : Int(clamp(round(3 + (q.len / q.rad) * 0.35 + q.bend * 6), 3, 9)), k = Double(K); q.K = K
        let wind = TAU * 1.6 * pow(q.bend, 1.9) * (q.plate || (q.region == .crown && q.hardness < 0.5) ? -1 : 1)
        q.turns = (0..<K).map { (wind / k) * ($0 > 0 ? mix(0.7, 1.3, Double($0) / k) : 0.35) }
        if q.bend > 0.88 && !q.plate { // wound up: tighter and tighter to its end, one and a half times round at .9, nearly three times at 1
            let w = (0..<K).map { 0.1 + 1.9 * pow(Double($0) / k, 1.7) }, all = w.reduce(0, +), by = sign(wind) * TAU * (1.5 + 12 * (q.bend - 0.88)); q.turns = w.map { ($0 / all) * by }
        }
        q.hang = clamp((1 - q.hardness * 1.6) * (q.len / (q.rad * 7 + 1e-6)) * 0.5) * (q.plume != 0 ? 0.25 : 1) * (q.way == .spread ? 0.25 : 1)
        q.pts = [q.at]; q.Fs = []; var f = F; let seg = q.len / k
        for i in 0..<K {
            let c = cos(q.turns[i]), s = sin(q.turns[i]), U = f.U * c + f.W * s; var W = f.W * c - f.U * s
            if q.hang != 0 { W.y -= q.hang * 0.28 * (Double(i) + 0.5) / k * 1.6 }; f = Frame(W, U); q.Fs.append(f); q.pts.append(q.pts[i] + f.W * seg)
        }
    }

    /// Eyes find their places: none on top of another, a pair stays a pair, and what is in the middle stays there.
    func spread(_ all: inout [Eye]) {
        let was = all, l = all.indices.filter { !was[$0].stalk }.largestFirst { was[$0].r }, room = l.reduce(0) { $0 + was[$1].r * was[$1].r }.squareRoot() / (headR * 0.98); if room > 1 { for i in l { all[i].r /= room } }
        for i in l { all[i].d = P[all[i].part].onHead! }
        for _ in 0..<40 {
            for (m, i) in l.enumerated() {
                for (n, j) in l.enumerated() where m != n {
                    var d = all[i].d!, v = d - all[j].d!; let far = length(v), dist = far == 0 ? 1e-3 : far, need = ((all[i].r + all[j].r) * 1.06) / headR, side = P[all[i].part].side; if dist >= need { continue }
                    v *= ((need - dist) / dist) * (all[i].r > all[j].r * 1.15 ? 0.15 : 0.5); if dist < 0.01 { v = V3(0, 0.05 * Double(m - n), 0) }
                    d += v; d.x = side == 0 ? 0 : side * max(abs(d.x), (all[i].r / headR) * 1.02); d.z = max(d.z, 0.12); all[i].d = normalize(d)
                }
            }
        }
        for i in l where P[all[i].part].side > 0 { let kind = P[all[i].part].kind; if let o = l.first(where: { $0 != i && P[was[$0].part].kind == kind }) { let d = all[i].d!; all[o].d = V3(-d.x, d.y, d.z) } }
    }

    /// A dozen things can be told apart, fifty are noise. With up to eleven kinds of part a body is rich, and keeps them. With more it is a heap:
    /// then only what counts is left of it. The smallest kinds aren't drawn, and among many sheets only the largest have markings.
    mutating func sort(_ all: Range<Int>) {
        func ext(_ q: Part) -> Double { q.len * (0.4 + (q.rad / S) * 1.8) }
        let vis = all.filter { let q = P[$0]; return q.drawn && q.seeing < 0.3 && !q.limb && !(q.region == .muzzle && q.host == nil) }.largestFirst { ext(P[$0]) }
        var kinds: [Int] = [], met: [String: Int] = [:], n = 0.0; for i in vis where !kinds.contains(P[i].kind) { kinds.append(P[i].kind) }
        let most = vis.first.map { ext(P[$0]) } ?? 0, heap = kinds.count > 11
        for k in kinds {
            let l = vis.filter { P[$0].kind == k }, q = P[l[0]], row = "\(q.region),\(q.way?.rawValue ?? ""),\(q.depth),\(Int(round(q.hardness * 2)))", m = met[row] ?? 0, on = q.depth > 0, far = ext(q); met[row] = m + 1
            n += !heap ? Double(l.count) : on ? 1.3 : m > 0 ? 0.4 : 1
            let out = heap ? n > 6.5 || (on && (far < most * 0.2 || m > 1)) || q.depth > 2 : n > 18 || (on && far < most * 0.14); if out { for i in l { P[i].drawn = false } }
        }
        let sheets = vis.filter { P[$0].drawn && P[$0].sheet }; if sheets.count > 4 { let k = P[sheets[0]].kind; for i in sheets where P[i].kind != k { P[i].pattern = 0 } }
    }

    /// Nothing stands before the face, whatever it is, unless it is the mouth's: it is leaned back until one sees who it is. An eye on a stalk
    /// grows up from the brow. What sits on any of these goes along.
    mutating func clearFace(_ all: Range<Int>) {
        var moved = Set<Int>()
        for i in all {
            let q = P[i]; if !q.drawn || q.limb || q.tail || q.region == .muzzle || q.hardness > 0.5 || q.plume > 0.3 || q.way == .cover { continue }
            if let h = q.host { if moved.contains(h) { place(i); moved.insert(i) } else { continue } } else if q.region == .back { continue }
            let look = q.seeing >= 0.3, ball = look ? headR * (0.1 + 0.52 * q.width) : 0
            if look && q.host == nil && q.region == .brow && q.at.y - headC.y < headR * 0.3 { let d = normalize(V3(((q.at.x - headC.x) / headR) * 0.8, 1, 0.25)); P[i].at = headC + d * (headR * 0.86); relay(i, Frame(V3(d.x * 0.5, 1, 0.3), V3(0, 0, -1))); moved.insert(i) }
            var k = 0; while k < 12 && before(P[i], ball) { let f = P[i].F; relay(i, Frame(V3(f.W.x * 1.04, f.W.y + 0.2, f.W.z - 0.24), f.U)); moved.insert(i); k += 1 }
        }
    }
    private mutating func relay(_ i: Int, _ F: Frame) { var q = P[i]; line(&q, F); P[i] = q }
    private func before(_ q: Part, _ ball: Double) -> Bool {
        (1...q.K).contains { n in
            let p = q.pts[n], w = max(q.broad(Double(n) / Double(q.K)), n == q.K ? ball : 0), x = abs(p.x - headC.x), y = p.y - headC.y, z = p.z - headC.z
            return z + w * 0.3 > headR * 0.55 && y - w * 0.5 < headR * 0.35 && y + w > -headR && x - w < headR * 0.6
        }
    }
}
