// How any body moves: maker/rig.js. It knows spines, feet and things that hang on behind, never who somebody is. Bones are set in the space of
// the world, each by itself, so a snake can lie over a hill and a foot can stay where it stands.
//
//   feet      stay planted, and step in waves: two in turn, four as a walk or a trot, many one after the other
//   no feet   a trail: the head goes ahead, and all the rest comes where it has been
//   sheets    if there is enough of them it travels through the air, low, and comes down to rest
//   parts     lean into the air that passes them, late, each the way its softness and length let it
import Foundation

/// The way ahead over the ground, as x and z, of something that goes along t.
func level(_ t: V3, _ heading: Double) -> SIMD2<Double> { let l = (t.x * t.x + t.z * t.z).squareRoot(); return l < 0.35 ? [sin(heading), cos(heading)] : [t.x / l, t.z / l] }

struct Rig: Sendable {
    struct Goal: Sendable { var x: Double, z: Double, speed: Double, near: Double, face: Double?, age = 0.0 }

    /// A leg, its own or a part that carries it.
    struct Foot: Sendable {
        let s: Double, i: Int, pairs: Int, front: Bool, node: Int, hipAt: V3, out: Double, back: Double, l1: Double, l2: Double, l3: Double, bones: [Int]
        /// Which of the plan's `pool` it is, if it is a part that carries it, and whether there are only two of those.
        var limb: Int?, two = false
        var l = 0.0, tilt = 0.0, arch = false
        /// The one that hurts, if one does.
        var sore = false
        /// Where it stands; then its step: from where, how far it has come, how long it takes; where it belongs.
        /// Which way is ahead for it, if its body is long and it acts.
        var way: Double?
        var w = V3.zero, from = V3.zero, t = 1.0, time = 0.3, was = 0.0, home = V3.zero, air = false, flat = 0.0
        var all: Double { let a = l1 + l2 + l3; return a == 0 ? 1 : a }
    }

    /// A part that hangs on behind.
    struct Hanging: Sendable {
        let n: Int, q: Part, soft: Double, long: Double, seed: Double, broad: [Double]
        /// On which of `hanging` it sits, or on which bone, and how far along.
        var host: Int?, hostBone: Int?, k = 0
        let at: V3, F0: V3, F1: V3
        /// Which way its root went a moment ago, and where its upper side was.
        var rootW = V3.zero, rootU = V3.zero
        var a: [Spring], b: [Spring], pts: [V3], W: [V3], U: [V3], was = V3.zero, flow = V3.zero, fresh = true
    }

    private let byAddress = ByAddress()
    let P: Plan
    /// How fast it can run, how wide it is, and how quickly it turns.
    let run: Double, wide: Double, turnMost: Double, heavy: Double
    let inverse: [Bone], headAt: SIMD2<Double>
    /// It rolls up into a ball; there is a ring of sheets round its head that can close.
    let many: Bool, ball: Bool, ring: Bool, side: Double, least: Double, back: [Double], stride: SIMD2<Double>, lift: Double, ds: Double
    private(set) var noseReach = 0.0
    /// How far it reaches ahead of its place, standing: to its nose or to the front of its head.
    private(set) var foremost = 0.0
    /// How far before it things are that its nose gets to. Who is round and has no neck is in its own way.
    var nosing: Double { P.one ? max(noseReach, foremost * 0.96) : noseReach }

    var pos = V3.zero, heading = 0.0
    private(set) var speed = 0.0, vel = V3.zero, turning = 0.0, goal: Goal?, phase = 0.0, gait = 0.0, up = 0.0, stuck = 0.0
    var fellSide = 1.0
    private var springs: [Spring], face: [Spring], yF: Spring, yB: Spring, curve: Spring, lean: Spring
    /// Its pose after its springs.
    private(set) var v = Pose()
    private(set) var hurt = 0.0, waist = 0.0, feet = 0.0, jolt = 0.0, bow = 0.0, swim = 0.0, wet = 0.0, flap = 0.0, twist = 0.0, signs = Signs()
    /// Where its spine is, and the axes of its pieces. How thin each is now.
    private(set) var spine: [V3], T: [V3], D: [V3], X: [V3], thin: [Double], head: V3, headM = Bone(), headQ = Quat(), mid = V3.zero
    private(set) var bones: [Bone], legs: [Foot] = [], hanging: [Hanging] = []
    private var bowing = 0.0
    private var trail: [V3] = [], gone = 0.0, coil: (c: V3, a: Double)?
    /// How far it leans by now, in a performance.
    private var leans = [Spring](repeating: Spring(0, hz: 2.4, damp: 0.62), count: 3)
    /// Feet that have come down in this step.
    private(set) var landed: [V3] = []

    init(_ plan: Plan, _ ground: Ground, _ rand: inout Chance) {
        let P = plan, h = P.heavy, S = P.S, R = P.R, rest = P.rest; self.P = P; heavy = h
        func node(_ n: Int, _ p: V3) -> V3 { let o = p - rest.p[n]; return V3(dot(o, cross(rest.D[n], rest.T[n])), dot(o, rest.D[n]), dot(o, rest.T[n])) }
        springs = Move.allCases.map { Spring($0 == .look ? 1 : 0, hz: mix(1.9, 0.75, h), damp: 0.66) }
        run = (9.8 * max(P.H, R)).squareRoot() * (P.kind == .glide ? 0.62 : P.long ? 0.55 : 0.62); wide = max(R * 1.3, S * 0.5); turnMost = P.long ? mix(1.7, 1.1, h) : mix(4.2, 1.2, h)
        // At rest: the inverse of where each bone is as the mesh was made. Spine bones sit in the body, and thighs, which are part of the trunk's own
        // surface. All others stand at 0.
        var inv = [Bone](repeating: Bone(), count: P.bones); for i in 0..<P.N { inv[i] = Bone(at: rest.p[i], cross(rest.D[i], rest.T[i]), rest.D[i], rest.T[i]).inverse }; inv[P.N] = Bone(at: -P.headC)
        for l in P.legs where !l.arch { inv[l.bones[0]] = Bone(from: l.hip, to: l.knee.p, looking: AHEAD).inverse }
        for q in P.pool[P.parts] where q.drawn { for (k, n) in q.bones.enumerated() { inv[n] = Bone(at: V3(0, (-Double(k) * q.len) / Double(q.K), 0)) } }
        inverse = inv; bones = [Bone](repeating: Bone(), count: P.bones)
        let o = P.headC - rest.p[P.N]; headAt = [dot(o, rest.T[P.N - 1]), dot(o, rest.D[P.N - 1])]; head = P.headC
        face = [Spring(0, hz: mix(2.2, 0.9, h), damp: 0.62), Spring(0, hz: mix(2.2, 0.9, h), damp: 0.62)]; yF = Spring(0, hz: mix(4, 2, h), damp: 0.75); yB = yF; curve = Spring(0, hz: mix(2, 1, h), damp: 0.65); lean = Spring(0, hz: mix(2.2, 1, h), damp: 0.5)
        spine = rest.p; T = rest.T; D = rest.D; X = zip(rest.D, rest.T).map { cross($0, $1) }; thin = [Double](repeating: 1, count: P.N)

        // Feet: the body's own, and parts that carry it.
        var legs = P.legs.map { l in Foot(s: l.s, i: l.i, pairs: l.pairs, front: l.front, node: l.node, hipAt: node(l.node, l.hip), out: l.foot.x, back: l.foot.z - l.hip.z, l1: l.knee.l1, l2: l.knee.l2, l3: l.knee.l3, bones: l.bones, l: l.l, tilt: l.tilt, arch: l.arch) }
        let limbs = P.parts.filter { P.pool[$0].limb }; var kinds: [Int] = []; for i in limbs where !kinds.contains(P.pool[i].kind) { kinds.append(P.pool[i].kind) }
        let order = kinds.smallestFirst { k in P.pool[limbs.first { P.pool[$0].kind == k }!].along }, two = limbs.count <= 2
        for n in limbs {
            let q = P.pool[n], i = order.firstIndex(of: q.kind)!, s = q.side == 0 ? 1 : q.side, y = q.at.y, far = q.len * 0.74, out = two ? R * 0.95 : max(0.05 * q.len * q.len, far * far - y * y).squareRoot(), fan = two || order.count < 2 ? 0 : (Double(i) / Double(order.count - 1) - 0.5) * 1.5
            legs.append(Foot(s: s, i: i, pairs: max(1, (limbs.count + 1) / 2), front: false, node: q.node!, hipAt: node(q.node!, q.at), out: abs(q.at.x) * s + cos(fan) * out * s, back: sin(fan) * out, l1: q.len * (two ? 0.48 : 0.4), l2: q.len * (two ? 0.52 : 0.6), l3: 0, bones: q.bones, limb: n, two: two))
        }
        let many = legs.count > 4; self.many = many; if let n = legs.lastIndex(where: { $0.s < 0 }) ?? legs.indices.last { legs[n].sore = true }
        let step = legs.first.map { l in l.limb.map { P.pool[$0].len * 0.5 } ?? l.l * 0.8 } ?? S; stride = [step * (many ? 0.5 : 0.62), many ? 0.12 : 0.34]; lift = step * (many ? 0.26 : 0.24); self.legs = legs

        // Everything that hangs on.
        var place: [Int: Int] = [:]
        for (i, n) in P.parts.filter({ P.pool[$0].drawn && !P.pool[$0].limb }).enumerated() {
            let q = P.pool[n], K = Double(q.K), soft = 1 - q.hardness * 0.94, hz = mix(2.6, 0.8, clamp(q.len / 2.6)) * mix(1.6, 1, soft); var at: V3, F = (q.F.W, q.F.U), host: Int?, hostBone: Int?, k = 0
            if let m = q.host {
                let h = P.pool[m]; k = min(h.K - 1, Int((q.hostAt * Double(h.K)).rounded(.down))); let f = h.Fs[k], x = cross(f.W, f.U), o = q.at - h.pts[k]; func own(_ v: V3) -> V3 { V3(dot(v, x), dot(v, f.W), dot(v, f.U)) }
                at = own(o); F = (own(q.F.W), own(q.F.U)); if let p = place[m] { host = p } else { hostBone = h.bones[k] }
            } else if q.region == .back {
                let m = q.node!, x = cross(rest.D[m], rest.T[m]); at = node(m, q.at); if !q.tail { func own(_ v: V3) -> V3 { V3(dot(v, x), dot(v, rest.D[m]), dot(v, rest.T[m])) }; F = (own(q.F.W), own(q.F.U)) }
            } else { at = q.at - P.headC }
            place[n] = hanging.count; let rates = (0..<q.K).map { hz * (1 - 0.4 * (Double($0) / K)) }
            hanging.append(Hanging(n: n, q: q, soft: soft, long: clamp(q.len / (q.rad * 5 + 1e-6), 0.12, 1), seed: Double(i) * 3.7, broad: (0..<q.K).map { q.broad(Double($0 + 1) / K) }, host: host, hostBone: hostBone, k: k, at: at, F0: F.0, F1: F.1,
                                   a: rates.map { Spring(0, hz: $0, damp: 0.34) }, b: rates.map { Spring(0, hz: $0, damp: 0.3) }, pts: [V3](repeating: .zero, count: q.K + 1), W: [V3](repeating: .zero, count: q.K), U: [V3](repeating: .zero, count: q.K)))
        }
        // For long ones, where the front has been.
        let low = (0...P.NT).map { rest.p[$0].y - P.r[$0] }.min()!; least = P.H - low; back = rest.p.map { rest.p[P.NT].z - $0.z }; side = rand.next() < 0.5 ? -1 : 1; ds = R * 0.3
        let all = P.pool[P.parts], petals = all.filter { $0.region == .crown && $0.way == .spread }
        ball = P.a < 1.6 || (P.a < 2.3 && all.contains(where: \.plate)) || (P.a < 3.7 && petals.contains { $0.width > 0.4 }); ring = petals.count > 3
        put(0, 0, ground)
        setSpine(1, 0, ground); let t = T[P.N - 1], s = spine[P.N], l = P.headR * 0.5 + (P.snout?.long ?? 0) + P.headR * 0.5; noseReach = hypot(s.x - pos.x, s.z - pos.z) + l * hypot(t.x, t.z); setSpine(0, 0, ground)
        let c = spine[P.N] + T[P.N - 1] * headAt.x + D[P.N - 1] * headAt.y; foremost = max(noseReach, hypot(c.x - pos.x, c.z - pos.z) + P.headR * 0.95)
    }

    /// Stands it here, from one moment to the next.
    mutating func put(_ x: Double, _ z: Double, heading h: Double = 0, _ ground: Ground) {
        pos = V3(x, 0, z); heading = h; gone = 0; trail = []; coil = nil
        if P.long { for i in 0..<260 { let d = ds * Double(i); trail.append(V3(x - sin(h) * d, z - cos(h) * d, -d)) } }
        let y = ground.y(x, z); yF.set(y); yB.set(y); for i in hanging.indices { hanging[i].fresh = true }
        setSpine(0, 0, ground); for i in legs.indices { legs[i].w = home(legs[i], 0, ground); legs[i].t = 1 }
    }
    /// It has another body now, and goes on with what the one before was at.
    mutating func goOn(from r: Rig) {
        springs = r.springs; face = r.face; curve = r.curve; lean = r.lean; v = r.v; speed = r.speed; vel = r.vel; turning = r.turning; phase = r.phase; gait = r.gait; up = r.up; hurt = r.hurt; waist = r.waist; feet = r.feet; bow = r.bow; swim = r.swim; flap = r.flap; fellSide = r.fellSide
        if let g = r.goal { goal = Goal(x: g.x, z: g.z, speed: g.speed / r.run * run, near: max(g.near, wide * 0.4), face: g.face, age: g.age) }
    }
    /// Sends it there. `speed` 1 is as it likes to walk; `face` is which way it is to look then.
    mutating func go(_ x: Double, _ z: Double, speed: Double = 0.8, near: Double = 0.15, face: Double? = nil) { goal = Goal(x: x, z: z, speed: speed * run * 0.62, near: max(near, wide * 0.4), face: face); stuck = 0 }
    mutating func stop() { goal = nil }
    /// Ahead by so much without a step: it slides, leaps or rolls.
    mutating func slide(_ d: Double) {
        // In pieces shorter than those of its trail, or two places of that would be the same and have no way between them.
        let n = P.long ? max(1, Int((abs(d) / (ds * 0.8)).rounded(.up))) : 1, d = d / Double(n)
        for _ in 0..<n { pos.x += sin(heading) * d; pos.z += cos(heading) * d; if P.long { gone += d; while gone - trail[0].z > ds { trail.insert(V3(pos.x, pos.z, trail[0].z + ds), at: 0); trail.removeLast() } } }
    }
    /// How fast it goes when it is sent with speed 1.
    var pace: Double { run * 0.62 }

    private mutating func walk(_ dt: Double, _ t: Double, _ slow: Double, _ blocks: [Block], _ ground: Ground) {
        var want = 0.0, face: Double?; let top = turnMost
        if var g = goal {
            let dx = g.x - pos.x, dz = g.z - pos.z, d = hypot(dx, dz)
            if d < g.near { face = P.long ? nil : g.face; if face.map({ abs(angle($0 - heading)) < 0.14 }) ?? true { goal = nil } } else {
                var vx = dx / d, vz = dz / d
                for o in blocks {
                    let ox = pos.x - o.x, oz = pos.z - o.z, q = hypot(ox, oz), room = o.r + wide; if q >= room * 2.2 || q <= 0.01 { continue }
                    let own = hypot(g.x - o.x, g.z - o.z) < room * 1.9 ? 0.12 : 1, k = own * clamp((room * 2.2 - q) / (room * 1.2)), turn = ox * vz - oz * vx, side = turn == 0 ? 1 : sign(turn), w = k * 1.5 * (ox * vx + oz * vz < 0 ? 1 : 0.25)
                    vx += (ox / q) * w * 0.7 + vz * side * w * 0.7; vz += (oz / q) * w * 0.7 - vx * side * w * 0.7
                }
                let off = angle(atan2(vx, vz) - heading); turning = toward(turning, clamp(off * 2.2, -top, top), 6, dt)
                want = min(g.speed, 0.2 * run + d * 1.1) * mix(0.25, 1, slow) * (P.legless && hurt > 0.3 ? 0.35 + 1.1 * max(0, sin(t * 3.4)) : 1) * (P.long ? 1 : clamp(1.25 - abs(off) * 0.8, 0.12, 1))
                if P.long && abs(off) > 1.2 && d < speed / top * 2.2 { want *= 0.5 }
                stuck += dt * (speed < 0.05 * run ? 1 : -0.5); g.age += dt; goal = stuck > 2.5 || g.age > 30 ? nil : g
            }
        }
        if let face { let off = angle(face - heading); turning = toward(turning, clamp(off * 2.6, -top * 0.6, top * 0.6), 6, dt) } else if want == 0 { turning = toward(turning, 0, 8, dt) }
        if P.kind == .glide && want > 0 && v[.fly] < 0.35 { want *= 0.05 }
        let rate = mix(4, 1.6, heavy); speed = toward(speed, want, want > speed ? rate : rate * 1.5, dt); if speed < 0.01 { speed = 0 }
        let fx = sin(heading), fz = cos(heading), y0 = ground.y(pos.x, pos.z), slope = (ground.y(pos.x + fx * 0.4, pos.z + fz * 0.4) - y0) / 0.4, now = speed * clamp(1 - slope * 0.7, 0.5, 1.15)
        heading = angle(heading + turning * dt); vel = V3(fx * now, 0, fz * now); pos += vel * dt
        if P.long { gone += now * dt; while gone - trail[0].z > ds { trail.insert(V3(pos.x, pos.z, trail[0].z + ds), at: 0); trail.removeLast() } }
    }

    /// Where the front was, so far back. Whoever has no feet winds as it goes, and all of it winds through the same places.
    private func past(_ d: Double) -> V3 {
        let s = gone - d, i = min(trail.count - 2, max(0, Int(((trail[0].z - s) / ds).rounded(.down)))), p = trail[i], q = trail[i + 1], gap = p.z - q.z, k = clamp((p.z - s) / (gap == 0 ? 1 : gap)), dx = p.x - q.x, dz = p.y - q.y, l0 = hypot(dx, dz), l = l0 == 0 ? 1 : l0
        var x = mix(p.x, q.x, k), z = mix(p.y, q.y, k); if d < -p.z || (i == 0 && s > p.z) { let g = gone - p.z, e = clamp((s - p.z) / (g == 0 ? 1 : g)); x = mix(p.x, pos.x, e); z = mix(p.y, pos.z, e) }
        let w = (P.legless ? P.R * mix(1.1, 2.6, P.bend) : P.R * 0.7 * P.bend) * smooth(0, P.R * 7, d), o = sin(s * (1 / (P.R * mix(4.4, 2.7, P.bend)))) * w; var nx = dz / l, nz = -dx / l
        // Where it has turned on the spot its trail has a corner. There it winds less, and by the way the trail goes over a longer piece, so that nothing of it is thrown over.
        var ax = 0.0, az = 0.0, m = 0.0; for j in max(0, i - 5)...min(trail.count - 2, i + 5) { let ex = trail[j].x - trail[j + 1].x, ez = trail[j].y - trail[j + 1].y, e = hypot(ex, ez); m += 1; if e > 0 { ax += ex / e; az += ez / e } }; let even = hypot(ax, az) / m, bent = smooth(0.94, 0.75, even); if bent > 0 { nx = mix(nx, az / m, bent); nz = mix(nz, -ax / m, bent) }
        return V3(x + nx * o, 0, z + nz * o)
    }

    /// Lays its spine. down: how far it bends to something with its nose.
    private mutating func setSpine(_ down: Double, _ t: Double, _ ground: Ground) {
        let p = v, N = P.N, NT = P.NT, R = P.R, h = heading, fast = clamp(speed / run), w = phase * .pi * 2, G = gait, two = legs.count == 2, curl = p[.curl], crouch = p[.crouch], lie = p[.lie]
        // Whoever has no neck turns all of itself away, and not its face within its body.
        twist = P.one ? p[.away] * 1.7 : 0
        if P.long {
            let L = back[0], nt = Double(NT), n = Double(N); if curl > 0.02 && coil == nil { let a = coilAt ?? past(L * 0.32); coil = (a, atan2(pos.x - a.x, pos.z - a.z)) } else if curl <= 0.02 { coil = nil }
            for i in 0...N {
                let d = back[min(i, NT)], over = i > NT ? P.rest.p[i].z - P.rest.p[NT].z : 0, f = Double(i), r = P.r[i]
                var q = over != 0 ? V3(pos.x + sin(h + p[.bend] * 0.5) * over, 0, pos.z + cos(h + p[.bend] * 0.5) * over) : past(max(0, d))
                let lift = P.rest.p[i].y - P.H + (f >= nt * 0.7 ? (p[.headUp] + p[.tall]) * R * 2.2 * smooth(nt * 0.7, n, f) : 0), floor = ground.y(q.x, q.z), sunk = P.legless ? 0 : hurt * smooth(nt * 0.3, nt * 0.62, f)
                let base = mix(P.legless ? r * 0.92 : P.H * (1 + 0.35 * hurt * (1 - sunk)), r * 0.92, P.legless ? 1 : max(crouch, sunk)), rise = lift * (1 - crouch * 0.9) - down * P.H * smooth(nt * 0.6, n, f) * 1.4
                var y = floor + base + max(-base + r * 0.9, rise) + (P.legless ? 0 : sin(w - f * 0.9) * R * 0.09 * G)
                if let coil {
                    let k = smooth(0, 1, clamp(curl * 1.7 - 0.7 * (f / n))), f = d + (i > NT ? -over * 0.6 : 0), R1 = min(max(R * 1.7, L / 6.6), max(coilWide, R * 1.3)), th = coil.a + side * ((L - f) / (R1 * mix(1.12, 0.92, 1 - f / L))), in_ = 1 - f / L, rho = R1 * mix(1.2, 0.62, in_ * in_), cx = coil.c.x + sin(th) * rho, cz = coil.c.z + cos(th) * rho
                    let turns = (L - f) / (R1 * 6.28), top = ground.y(cx, cz) + r * 0.92 + max(0, turns - 0.86) * 1.9 * R; q.x = mix(q.x, cx, k); q.z = mix(q.z, cz, k); y = mix(y, top, k)
                }
                if P.legless && hurt > 0.01 { // no foot to hold up: a stretch of it stands up in a sharp bend
                    let m = max(0, 1 - abs(f - nt * 0.5) / 2.1) * hurt, bow = sin(clamp((f / nt - 0.2) / 0.6) * .pi * 2) * hurt * R * 1.2; y += m * R * (3.1 + 0.12 * sin(t * 47)); q.x += cos(h) * bow; q.z -= sin(h) * bow
                }
                if lie > 0.01 { y = mix(y, floor + r * 0.92, lie) }
                if swim > 0 { let afloat = wet - R * 0.2 + (i >= NT ? y - floor - r : 0) + sin(t * 1.9 - f * 0.6) * R * 0.08; y = max(floor + r * 0.9, mix(y, afloat, swim)) }
                q.y = y + up; spine[i] = q
            }
            let roll = p[.fell] * 1.3 * fellSide + (P.legless ? 0 : hurt * 0.3)
            for i in 0..<N { let t = normalize(spine[i + 1] - spine[i]); var d = normalize(UP - t * t.y); if roll != 0 { d = rotate(d, axis: t, by: -roll) }; T[i] = t; D[i] = d; X[i] = cross(d, t) }
            return
        }
        let slope = atan2(yF.x - yB.x, max(P.L * 0.8, R * 1.4)) * 0.8 * (1 - p[.fly]), at = P.anchor / Double(N), upright = P.leaning < 0.45; var e: [Double] = [], y: [Double] = []; e.reserveCapacity(N); y.reserveCapacity(N)
        for i in 0..<N {
            let f = (Double(i) + 0.5) / Double(N), neck = i >= NT, nk = neck ? 1.0 : 0; var ei = P.e[i] + slope * P.leaning - p[.pitch] * 0.7 + (0.5 - f) * p[.arch] * 2
            ei += (neck ? p[.headUp] * 0.7 / Double(P.NN) : 0) + (upright ? -fast * 0.3 * (1 - nk * 0.7) : 0) + p[.tall] * (neck ? 0.3 : 0.1); ei -= down * (neck ? 1.55 : 0.42 * (upright ? 2.3 : 1))
            var yi = (f - at) * (curve.x * 1.1 + p[.bend] * 1.6) + (neck ? face[0].x * 0.22 * Double(i - NT + 1) : 0)
            if curl > 0.01 { if ball && !signs.side { ei = mix(ei, upright ? mix(1.6, -1.7, f) : mix(1.5, -2.2, f), curl) } else { ei = mix(ei, neck ? -0.12 : 0, curl); yi += (f - 0.42) * 3.5 * side * curl } }
            if lie > 0.01 { ei = mix(ei, neck ? -0.06 : 0.02, lie); yi *= 1 - 0.3 * lie }; e.append(ei); y.append(yi + h + twist)
        }
        let bob = P.S * 0.045 * G * (0.6 + fast) * -cos(w * 2 + 0.5), swing = P.S * (two ? 0.1 : 0.035) * G * sin(w + 0.7), base0 = yB.x * (1 - at) + yF.x * at, afloat = wet - P.H + R * (0.3 - 0.55 * curl) + sin(t * 1.9) * R * 0.06, base = swim > 0 ? mix(base0, afloat, swim) : base0
        let H = mix(P.H * (1 + p[.tall] * 0.06) - down * P.H * 0.12, least, clamp(crouch)), s = MorrowBeasts.run(e, y, P.len, anchor: P.anchor, at: V3(pos.x + cos(h) * swing, base + H + bob * (1 - crouch) + up, pos.z - sin(h) * swing)); spine = s.p
        var low = 9.0; for i in 0...NT { low = min(low, spine[i].y - P.r[i] * 0.97 - ground.y(spine[i].x, spine[i].z)) }
        let gap = low - up, fall = p[.fly] > 0.1 || swim > 0.02 ? max(0, -low) : gap < 0 ? -gap : -gap * smooth(0.45, 1, crouch); for i in spine.indices { spine[i].y += fall }
        let limp = hurt * ((P.one ? 0.8 : many ? 0.62 : 0.3) + 0.16 * G * sin(w)), roll = p[.roll] + p[.over] * 2.85 * side + p[.fell] * (P.one ? 1.5 : 1.35) * fellSide + limp + lean.x + (two ? 0.07 : 0.03) * G * sin(w + 1.2) * (P.width + 0.4)
        for i in 0..<N { let d = roll != 0 ? rotate(s.D[i], axis: s.T[i], by: -roll) : s.D[i]; T[i] = s.T[i]; D[i] = d; X[i] = cross(d, s.T[i]) }
    }

    func hip(_ l: Foot) -> V3 { let n = l.node; return spine[n] + X[n] * l.hipAt.x + D[n] * l.hipAt.y + T[n] * l.hipAt.z }
    /// Which way is ahead for a foot that hangs on there. Who acts may bend until its back is upright or beyond, and then its feet don't turn round for that.
    private func forth(_ t: V3) -> SIMD2<Double> {
        if !acts || P.long { return level(t, heading) }; let h = SIMD2(sin(heading), cos(heading)), l = (t.x * t.x + t.z * t.z).squareRoot(); if l < 1e-6 { return h }
        let u = SIMD2(t.x, t.z) / l, w = smooth(0.2, 0.75, l) * smooth(0, 0.6, (u * h).sum()), f = h + (u - h) * w; return f / (f * f).sum().squareRoot()
    }
    /// Who else is there, as balls: what is soft lies against them.
    var others: [SIMD4<Double>] = []
    /// Somebody acts.
    private var acts = false, flight = 0.0, pressed = 0.0, coilAt: V3?, coilWide = 9.0, flick: Flick?
    /// All of it goes there without a step. Its feet follow.
    mutating func shift(_ d: V3) { pos.x += d.x; pos.z += d.z; if P.long { for i in trail.indices { trail[i].x += d.x; trail[i].y += d.z }; coil?.c.x += d.x; coil?.c.z += d.z } }
    /// Where a foot belongs, so many seconds from now.
    private func home(_ l: Foot, _ ahead: Double, _ ground: Ground) -> V3 {
        let a = hip(l), f = l.way.map { SIMD2(sin($0), cos($0)) } ?? forth(T[l.node]), wide = 1 + v[.spread] * 0.4, out = (l.out - l.hipAt.x) * wide + (l.limb != nil ? 0 : l.hipAt.x * (wide - 1)), back = l.back + (l.front ? v[.reach] : 0) * P.S
        let x = a.x + f.y * out + f.x * back + vel.x * ahead, z = a.z - f.x * out + f.y * back + vel.z * ahead; return V3(x, ground.y(x, z), z)
    }

    private mutating func step(feet dt: Double, _ ground: Ground) {
        if legs.isEmpty { return }; let before = acts ? legs.map(\.w) : []
        // Who acts may be wound up or carried along quicker than any foot can go. Then that comes after.
        defer { for (j, w) in before.enumerated() { let d = legs[j].w - w, l = length(d), most = 12 * (legs[j].all + 0.3 * P.S) * dt; if l > most { legs[j].w = w + d * (most / l) } } }
        let n = legs.count, fast = clamp(speed / run), moving = (speed > 0.04 * run || (abs(turning) > 0.25 && !P.long)) && v[.fly] < 0.3 && v[.tuck] < 0.5, stride = self.stride.x + self.stride.y * speed, pace = max(speed, abs(turning) * P.R * 1.2, 0.12 * run)
        let freq = clamp(pace / stride, 0.35, many ? 3.2 : 4.5), swing = n == 2 ? mix(0.36, 0.52, fast) : many ? 0.4 : mix(0.3, 0.45, fast); if moving { phase += dt * freq }
        var down = legs.reduce(0) { $0 + ($1.t >= 1 ? 1 : 0) }
        for j in legs.indices {
            var l = legs[j]; defer { legs[j] = l }; let half = l.s > 0 ? 0.5 : 0, beat = n == 2 ? half : many ? half + Double(l.i) * 0.17 : half + Double(l.i) * mix(0.25, 0.5, fast), k = turn(phase + beat), start = moving && k < l.was; l.was = k
            // While a long body coils up, a stretch of it may turn round at once. Its feet don't.
            if acts && P.long { let f = level(T[l.node], heading), a = atan2(f.x, f.y), b = l.way ?? a; l.way = b + clamp(angle(a - b) * min(1, dt * 14), -6 * dt, 6 * dt) } else { l.way = nil }
            if v[.fly] > 0.3 { l.w = lerp(l.w, home(l, 0, ground), 1 - exp(-dt * 9)); l.t = 1; l.air = true; continue }; if l.air { l.air = false; if acts { l.from = l.w; l.t = 0; l.time = 0.22 } else { l.w = home(l, 0, ground) } }
            l.home = home(l, 0, ground)
            if l.t >= 1 {
                let off = length(l.home - l.w); var go = start; if !moving && Double(down) > Double(n) * 0.6 { go = off > stride * (many ? 0.45 : 0.34) && up < 0.02 }; if off > stride * 2.2 { go = true }
                if go { l.from = l.w; l.t = 0; l.time = moving ? clamp(swing / freq, 0.12, 0.7) : mix(0.22, 0.5, heavy); down -= 1 }
            }
            if l.t < 1 {
                l.t = min(1, l.t + dt / l.time); let c = home(l, moving ? (1 - l.t) * l.time + ((1 - swing) / freq) * 0.5 : 0, ground), e = l.t * l.t * (3 - 2 * l.t), h = pow(max(0, sin(.pi * min(1, l.t * 1.04))), 0.9) * (l.sore ? 1 - 0.9 * hurt : 1)
                l.w = lerp(l.from, c, e); l.w.y = mix(ground.y(l.from.x, l.from.z), c.y, e) + h * lift * (0.7 + 0.6 * fast) * (moving ? 1 : 0.6); let g = ground.y(l.w.x, l.w.z); if l.w.y < g { l.w.y = g }; if l.t >= 1 { l.w.y = g; landed.append(l.w) }
            } else { l.w.y = ground.y(l.w.x, l.w.z) }
        }
    }

    mutating func step(_ dt: Double, _ t: Double, _ ask: Asked, _ ground: Ground) {
        let N = P.N, R = P.R, S = P.S; signs = ask.signs; landed = []; acts = ask.more.acts; flight = ask.more.flight; pressed = ask.more.pressed; coilAt = ask.more.coilAt; coilWide = ask.more.coilWide; flick = ask.more.flick
        waist = toward(waist, signs.waist, 4, dt); hurt = toward(hurt, signs.hurt, 4, dt); feet = toward(feet, signs.feet, 4, dt)
        if signs.kick != 0 { for i in hanging.indices { let k = 6 * signs.kick * hanging[i].soft; for j in hanging[i].a.indices { hanging[i].a[j].kick(k) } }; jolt = signs.kick }; jolt *= exp(-dt * 9)
        for m in Move.allCases { v[m] = springs[m.rawValue].step(dt, ask.pose[m]) }; let p = v; walk(dt, t, ask.slow, ask.blocks, ground)
        // Water, if the country has any. Out of its depth it swims.
        do { let y = ground.water?(pos.x, pos.z) ?? -1e9, deep = y - ground.y(pos.x, pos.z), full = P.long ? R * 1.2 : P.H * 0.72; wet = y; swim = toward(swim, ground.water != nil && p[.fly] < 0.3 ? clamp((deep - full) / (R * 0.7)) : 0, 4, dt); if swim < 0.002 { swim = 0 } }
        let G = speed > 0.03 * run || abs(turning) > 0.25 ? clamp(speed / (0.25 * run) + 0.25) : 0; gait = toward(gait, G * (1 - p[.fly]), 6, dt); if legs.isEmpty { phase += (dt * speed) / (R * 8) }
        curve.step(dt, clamp(turning * 0.24, -0.6, 0.6)); lean.step(dt, clamp(turning * speed * (P.kind == .glide ? 0.3 : 0.07), -0.5, 0.5))
        do {
            let l = P.L * 0.45 * P.leaning, fx = sin(heading) * l, fz = cos(heading) * l, half = legs.count > 2 && !P.long; var f = ground.y(pos.x + fx, pos.z + fz), b = ground.y(pos.x - fx, pos.z - fz)
            if half { // it lies as its feet stand
                func mean(_ of: (Foot) -> Bool) -> Double? { let l = legs.filter(of); return l.isEmpty ? nil : l.reduce(0) { $0 + ground.y($1.w.x, $1.w.z) } / Double(l.count) }
                f = mix(f, mean { $0.i * 2 >= $0.pairs } ?? f, 0.55); b = mix(b, mean { $0.i * 2 < $0.pairs } ?? b, 0.55)
            }
            yF.step(dt, f); yB.step(dt, b)
        }
        up = ask.pose.up + p[.fly] * S * mix(1.5, 1, heavy) * (1 + 0.12 * sin(t * 1.3)); flap += dt * mix(1.9, 0.75, heavy) * (1 + clamp(speed / run) * 0.8)
        // The head looks; the neck helps.
        var yaw = 0.0, pit = 0.0; if let look = ask.look, p[.look] > 0.02 { let a = look - head, h = angle(atan2(a.x, a.z) - heading); yaw = clamp(h, -1.3, 1.3) * p[.look]; if abs(h) > 2.4 { yaw *= 0.4 }; pit = clamp(atan2(a.y, hypot(a.x, a.z)), -0.7, 0.8) * p[.look] }
        face[0].step(dt, P.one ? yaw * 0.45 : yaw + p[.away] * 1.9); face[1].step(dt, P.one ? clamp(-pit * 0.8 + p[.nod], -0.4, 0.4) : -pit * 0.8 + p[.nod])
        // With its nose to something: as far down as it takes.
        var k = 0.0
        if let at = ask.noseAt {
            var lo = 0.0, hi = 1.15; for _ in 0..<7 { k = (lo + hi) / 2; setSpine(k, t, ground); if spine[N].y + T[N - 1].y * P.headR * 0.5 - P.headR * 0.55 - (P.snout?.long ?? 0) * 0.55 > at.y { lo = k } else { hi = k } }; k = min(k, ask.most)
        } else if let at = ask.more.nose { // also up to it
            var lo = -0.9, hi = 1.15; for _ in 0..<7 { k = (lo + hi) / 2; setSpine(k, t, ground); if spine[N].y + T[N - 1].y * P.headR * 0.5 - P.headR * 0.25 > at.y { lo = k } else { hi = k } }
        }
        if ask.more.acts { let most = mix(3.4, 1.7, heavy) * clamp(1.1 / max(0.1, P.len[P.NT...].reduce(0, +) + P.headR), 0.45, 1); bowing = toward(bowing, clamp((k - bow) * 9, -most, most), 20, dt); bow += bowing * dt } else { bowing = 0; bow = toward(bow, k, mix(7, 3, heavy), dt) }; setSpine(bow, t, ground); step(feet: dt, ground)
        if ask.tremble != 0 { for i in 0...N { let n = Double(i); spine[i].x += sin(t * 61 + n) * ask.tremble * S * 0.008; spine[i].z += cos(t * 53 + n * 2) * ask.tremble * S * 0.006 } }
        if jolt > 0.02 { let y = sin(min(1, jolt) * 3.1) * S * 0.16; for i in spine.indices { spine[i].y += y } }
        let more = ask.more; if more != .none || leans.contains(where: { abs($0.x) > 1e-5 }) {
            let l = V3(leans[0].step(dt, more.lean.x), leans[1].step(dt, more.lean.y), leans[2].step(dt, more.lean.z)) + more.thrust; for i in 0...N { spine[i] += l * mix(0.33, 1, smooth(0, 1, Double(i) / Double(N))) }
            if more.hoop > 0 && P.long { makeHoop(more, ground) }
        }

        let sg = p[.sway] * sin(t * mix(9, 4, heavy))
        for i in 0..<N {
            let f = Double(i) / Double(N), b = (f - 0.42) / 0.26, belly = P.long ? smooth(0, 0.16, f) * (1 - smooth(0.9, 1, f)) : exp(-(b * b)), by = signs.bulge.map { g in let k = (f - mix(0.35, 1.05, g.x)) / 0.13; return 0.34 * g.y * exp(-(k * k)) } ?? 0
            let br = (1 + ask.breath * 0.045 * sin(.pi * clamp(f * 1.15 + 0.1))) * (1 - waist * belly * (P.one ? 0.26 : P.long ? 0.44 : 0.46) + by); if sg != 0 { spine[i] += X[i] * (sg * S * 0.05 * (f - 0.3)) }
            bones[i] = Bone(at: spine[i], X[i], D[i], T[i], broad: br); thin[i] = br
        }
        do { // The head is held level by itself, whatever the neck does.
            let n = N - 1, cu = p[.curl], way = atan2(T[n].x, T[n].z), tw = P.long ? way : heading + twist, down = bow * 0.75 + cu * (P.long ? 0.1 : ball ? 1.25 : 0.35), aside = P.long ? 0 : angle(way - heading - twist) * (ball ? 0 : cu)
            headQ = Quat(nod: face[1].x * (1 - cu) + down, turn: tw + face[0].x * (1 - cu * 0.8) + aside + p[.bend] * 0.2, tilt: p[.tilt] + lean.x * 0.5 + sg * 0.12 - p[.fell] * (P.one ? 1.15 : 0.95) * fellSide); head = spine[N] + T[n] * headAt.x + D[n] * headAt.y
            // It lies on the ground and not in it. With its nose to something it may come nearer.
            let least = ground.y(head.x, head.z) + P.headR * mix(0.55, 0.88, clamp(max(p[.crouch], cu, p[.fell]) * 1.4)); if head.y < least && swim <= 0.3 { head.y = least }; headM = Bone(at: head, headQ); bones[N] = headM
            if more.jab != .zero { headQ = headQ * Quat(nod: more.jab.x, turn: more.jab.y, tilt: more.jab.z); headM = Bone(at: head, headQ); bones[N] = headM }
            if more.hoop > 0 && P.long { let k = more.hoop, z = normalize(lerp(headM.z, T[n], k)), y = normalize(lerp(headM.y, D[n], k) - z * dot(lerp(headM.y, D[n], k), z)); headM = Bone(at: lerp(head, spine[N] + T[n] * headAt.x + D[n] * headAt.y, k), cross(y, z), y, z); head = headM.at; bones[N] = headM } else if more.flip != 0 { flip(more.flip, ground) }
        }
        if acts { above(more.flip != 0 || more.hoop > 0, ground) }
        flipped = P.long ? more.hoop : clamp(2 * (1 - cos(more.flip))); rolled = flipped > 0 ? 1 : max(0, rolled - dt / 0.6)
        paws = more.paws
        setLegs(t, ground); for i in hanging.indices { hang(i, dt, t, ask.wind, ground) }; bear(dt)
        var m = 0.0; mid = .zero; for i in Swift.stride(from: 0, through: N, by: P.long ? 1 : 2) { mid += spine[i]; m += 1 }; mid = lerp(mid / m, head, P.long ? 0.42 : 0.4)
    }

    /// What is hard on it can't bend out of the ground. So its trunk is borne by its shell, and its head by its horns: how much higher each is for that. It follows from one picture to the next.
    private var borne = (trunk: 0.0, head: 0.0), bears = (trunk: -1.0, head: -1.0)
    private mutating func bear(_ dt: Double) {
        func next(_ x: Double, _ need: Double, _ most: Double) -> Double { clamp(x + need * min(1, dt * (need > 0 ? 18 : 5)), 0, most) }
        borne = acts && swim <= 0.3 ? (next(borne.trunk, bears.trunk, P.R), next(borne.head, bears.head, 2.5 * P.headR)) : (0, 0); bears = (-P.S, -P.S)
    }
    /// Nothing of it is in the ground, whatever it does: its trunk, its neck and its head are lifted as far as they would be. Its neck gives way bit by bit, or its head would stand off from it.
    /// whole: it goes head over heels, and stays as it is in that.
    private mutating func above(_ whole: Bool, _ ground: Ground) {
        if swim > 0.3 { return }; let N = P.N; var need = [Double](repeating: 0, count: N + 1), most = 0.0
        for i in 0..<N { let s = spine[i], t = T[i].y; need[i] = max(0, ground.y(s.x, s.z) + P.r[i] * thin[i] * max(0.1, 1 - t * t).squareRoot() * 1.01 + borne.trunk - s.y); most = max(most, need[i]) }
        func low(_ p: V3, _ r: Double) -> Double { ground.y(p.x, p.z) + r - p.y }
        let mouth = (P.mouthAt ?? V3(P.headC.x, P.headC.y - P.headR * 0.3, P.headC.z + P.headR * 0.95)) - P.headC; var up = max(low(head, P.headR), low(head + headM.turn(mouth * 0.9), P.headR * 0.42)); for k in P.knobs { up = max(up, low(head + headM.turn(k.at), k.r * 0.95)) }; up = max(0, up + borne.head); most = max(most, up)
        if most < 1e-5 { return }
        if whole { for i in spine.indices { spine[i].y += most }; for i in 0..<N { bones[i].at.y += most }; head.y += most; headM.at = head; bones[N] = headM; return }
        var lift = need; for i in 0...N { for j in 0...N where need[j] > 0 { lift[i] = max(lift[i], need[j] * max(0, 1 - 0.3 * Double(abs(i - j)))) } }
        let first = max(0, P.long ? N - 4 : P.NT - 1); for i in first...N { lift[i] = max(lift[i], up * smooth(0, 1, Double(i - first) / Double(N - first))) }
        for i in 0...N { spine[i].y += lift[i] }; head.y += max(up, lift[N]); headM.at = head; bones[N] = headM
        for i in 0..<N {
            if abs(lift[i + 1] - lift[i]) > 1e-5 { let t = normalize(spine[i + 1] - spine[i]), ax = cross(T[i], t), s = length(ax); if s > 1e-6 { let by = atan2(s, dot(T[i], t)); T[i] = t; D[i] = rotate(D[i], axis: ax / s, by: by); X[i] = cross(D[i], t) }; bones[i] = Bone(at: spine[i], X[i], D[i], T[i], broad: thin[i]) } else { bones[i].at = spine[i] }
        }
    }

    /// How far over it is, and where its front feet are to be.
    private var flipped = 0.0, rolled = 0.0, paws: [More.Paw] = []

    /// All of it head over heels, and then down until it touches the ground.
    private mutating func flip(_ a: Double, _ ground: Ground) {
        let f = V3(sin(heading), 0, cos(heading)), q = Quat(axis: cross(UP, f), angle: a), c = spine.reduce(V3.zero, +) / Double(spine.count)
        func over(_ p: V3) -> V3 { c + q.apply(p - c) }
        for i in spine.indices { spine[i] = over(spine[i]) }; for i in 0..<P.N { T[i] = q.apply(T[i]); D[i] = q.apply(D[i]); X[i] = q.apply(X[i]); let b = bones[i]; bones[i] = Bone(x: q.apply(b.x), y: q.apply(b.y), z: q.apply(b.z), at: over(b.at)) }
        headQ = q * headQ; head = over(head); var low = head.y - P.headR * 0.95 - ground.y(head.x, head.z); for i in spine.indices { low = min(low, spine[i].y - P.r[i] * 0.97 - ground.y(spine[i].x, spine[i].z)) }
        // Upright it stands on its legs, and only on its way over on itself.
        let down = V3(0, (up - low) * smooth(0, 0.5, 1 - cos(a)), 0); for i in spine.indices { spine[i] += down }; for i in 0..<P.N { bones[i].at += down }; head += down; headM = Bone(at: head, headQ); bones[P.N] = headM
    }
    /// Somebody long takes its own tail, and rolls like a wheel. Its back is outside.
    private mutating func makeHoop(_ m: More, _ ground: Ground) {
        let N = P.N, far = P.len.reduce(0, +), R = far * 1.06 / (2 * .pi), f = V3(sin(heading), 0, cos(heading)), k = m.hoop, c = V3(pos.x, ground.y(pos.x, pos.z) + R + P.r[P.NT / 2] + up, pos.z) - f * (R * 0.4); var d = 0.0, out: [V3] = []
        for i in 0...N { let a = m.flip - 0.6 - (far - d) / R, o = f * sin(a) + UP * cos(a); out.append(o); spine[i] = lerp(spine[i], c + o * R, k); if i < N { d += P.len[i] } }
        for i in 0..<N { let t = normalize(spine[i + 1] - spine[i]), o = lerp(D[i], normalize(out[i] + out[i + 1]), k), y = normalize(o - t * dot(o, t)); T[i] = t; D[i] = y; X[i] = cross(y, t); bones[i] = Bone(at: spine[i], X[i], y, t) }
    }

    /// Where a joint is between two places, a and b long from them, bent toward `pole`. Shortens d to what it can reach.
    private func joint(_ hip: V3, _ d: V3, _ dd: Double, _ a: Double, _ b: Double, toward pole: V3) -> (at: V3, per: V3) {
        let x = clamp((a * a - b * b + dd * dd) / (dd == 0 ? 1 : 2 * dd), -a, a), y = max(0, a * a - x * x).squareRoot(), per = normalize(pole - d * dot(pole, d)); return (hip + d * x + per * y, per)
    }

    /// Which leg it has to spare on that side: one of the foremost. Nobody lifts the only one it stands on.
    func spare(_ side: Double) -> Int? { let l = legs.indices.filter { (side == 0 || legs[$0].s == side) && legs[$0].s != 0 }; return legs.count < 2 ? nil : l.max { legs[$0].i < legs[$1].i } }

    private mutating func setLegs(_ t: Double, _ ground: Ground) {
        let p = v, tuck = p[.tuck], fell = p[.fell], fly = smooth(0.1, 0.6, p[.fly]), still = (1 - tuck) * (1 - p[.splay]) * (1 - fell)
        func floor(_ c: V3) -> V3 { V3(c.x, ground.y(c.x, c.z), c.z) }
        for j in legs.indices {
            let l = legs[j], n = l.node, hip = hip(l), f = level(T[n], heading), F = V3(f.x, 0, f.y), O = V3(f.y * l.s, 0, -f.x * l.s), all = l.all, later = l.front || (many && l.i * 2 > l.pairs), few = legs.count < 3; var foot = l.w, flat = l.flat
            if feet > 0.01 && (l.sore || few) { foot.x += sin(t * 58) * feet * all * 0.022; foot.y += abs(sin(t * 31)) * feet * all * 0.035 }
            if l.sore && hurt > 0.01 && legs.count > 1 {
                let k = hurt * still * (gait > 0.3 ? 0.5 : 1); if many { flat = k }
                var c = floor(hip + F * (all * (l.front || many ? 0.42 : 0.12)) + O * (all * (many ? 0.95 : 0.68))); c.y += abs(sin(t * 26)) * all * 0.02; if gait > 0.3 { c = foot + F * (-all * 0.3) }; foot = lerp(foot, c, k)
            }
            if many && !P.long && l.s < 0 && !l.sore && hurt > 0.01 { flat = hurt * still * (gait > 0.3 ? 0.35 : 1); foot = lerp(foot, floor(hip + O * (all * 0.97) + F * (all * 0.6 * (Double(l.i) / Double(max(1, l.pairs - 1)) - 0.5))), flat) }
            legs[j].flat = flat
            if p[.splay] > 0.01 { foot = lerp(foot, floor(hip + O * (all * 0.62) + F * (all * (later ? 0.42 : -0.42))), p[.splay]) }
            if swim > 0 { let a = t * 4.2 + Double(l.i) * 1.7 + (l.s > 0 ? 3.14 : 0); foot = lerp(foot, hip + UP * (-all * (0.72 + 0.12 * cos(a))) + F * (all * 0.34 * sin(a)) + O * (all * 0.12), swim * (1 - tuck)) }
            if signs.glad != 0 && up > 0.02 && !P.long && l.limb == nil { let g = clamp(up / (P.S * 0.6)) * signs.glad; foot = lerp(foot, hip + UP * (-all * 0.5) + F * (all * (few ? 0.25 * l.s : l.front ? 0.72 : -0.72)) + O * (all * (few ? 0.6 : 0.2)), g) }
            if fell > 0.01 { var c = hip + D[n] * (-all * 0.84) + F * (all * (later ? 0.3 : -0.3)); c.y = max(c.y - all * 0.1, ground.y(c.x, c.z) + 0.02); foot = lerp(foot, c, fell) }
            if p[.over] > 0.01 && acts { // its legs are bent and held loosely before its belly, and one hangs
                let hangs = j == legs.count - 1 && legs.count > 1, k = smooth(0.12, 0.5, p[.over]), sway = sin(t * 1.1 + Double(l.i) * 2 + l.s) * all * 0.05
                foot = lerp(foot, hip - D[n] * (all * (hangs ? 0.16 : 0.4)) + X[n] * (l.s * all * (hangs ? 0.56 : 0.2)) + F * (all * (later ? 0.1 : -0.2) + sway) - UP * (hangs ? all * 0.2 : 0), k); foot.y = max(foot.y, ground.y(foot.x, foot.z))
            } else if p[.over] > 0.01 { foot = lerp(foot, hip + D[n] * (-all * 0.5) + F * (sin(t * 1.3 + Double(l.i) * 2 + l.s) * all * 0.08), smooth(0.4, 0.9, p[.over])) }
            if flipped > 0 { foot = lerp(foot, hip + D[n] * (-all * 0.52) + T[n] * (all * (later ? 0.16 : -0.16)), smooth(0, 0.35, flipped)) }
            if !paws.isEmpty, let w = paws.first(where: { $0.side == 0 || $0.side == l.s }), j == spare(w.side) { foot = lerp(foot, w.at, w.much) }
            /// In the air, stretched out: before it and behind it, or both behind, if it has only two.
            func aloft(_ foot: inout V3) { if flight > 0 { foot = lerp(foot, hip + F * (all * (later ? 0.68 : -0.8)) - D[n] * (all * (later ? 0.24 : 0.1)) + O * (all * 0.12), flight) } }
            /// From the hip to there, no further than it reaches.
            func reach(_ to: inout V3, _ most: Double) -> (d: V3, dd: Double) { var d = to - hip, dd = length(d); if dd > most { d *= most / dd; dd = most; to = hip + d }; return (dd == 0 ? d : d / dd, dd) }

            if let n = l.limb {
                let q = P.pool[n]; if tuck > 0.01 { let r = P.r[l.node], folded = floor(hip + O * (all * 0.34) + F * (l.back * 0.5)), under = spine[l.node] + D[l.node] * (r * 1.22) + X[l.node] * (-l.s * r * 0.25) + F * ((l.back / all) * r * 0.8), beside = acts ? lerp(folded, under, smooth(0.35, 0.75, p[.curl])) : under; foot = lerp(foot, l.two ? floor(hip + O * (all * 0.12) + F * (all * 0.06)) : beside, tuck) }
                if up > 0.02 { foot = lerp(foot, hip + F * (-all * 0.45) + O * (all * 0.1) - UP * (all * 0.62), fly) }
                aloft(&foot); let loose = acts ? smooth(0.12, 0.5, p[.over]) : 0
                let end = q.broad(0.9) * 0.9; if acts, fly == 0 || up < 0.02 { foot.y = max(foot.y, ground.y(foot.x, foot.z) + end) }
                let (d, dd) = reach(&foot, all * 0.992), pole = loose > 0.5 ? X[l.node] * l.s + F * 0.3 : l.two ? F * (tuck > 0.4 ? 0.7 : -1) + O * (0.25 + tuck) + UP * (0.8 * tuck) : UP * ((1 - tuck * 0.55) * (1 - 0.8 * (hurt > 0.01 ? flat : 0))) + O * (0.35 + tuck * 0.9)
                var (knee, per) = joint(hip, d, dd, l.l1, l.l2, toward: pole); if acts { knee.y = max(knee.y, ground.y(knee.x, knee.z) + q.broad(0.5)) }; let K = Double(q.K), kn = l.l1 / all; func at(_ t: Double) -> V3 { var p = t < kn ? lerp(hip, knee, t / kn) : lerp(knee, foot, (t - kn) / (1 - kn)); if acts, t > 0 { p.y = max(p.y, ground.y(p.x, p.z) + q.broad(min(0.9, t)) * 0.95) }; return p }
                for i in 0..<q.K { let p0 = at(Double(i) / K), W = normalize(at(Double(i + 1) / K) - p0), U = normalize(per - W * dot(per, W)); bones[q.bones[i]] = Bone(at: p0, cross(W, U), W, U) }
                continue
            }
            let b = l.bones
            if l.arch {
                if tuck > 0.01 { foot = lerp(foot, floor(hip + O * (l.l2 * 0.35)), tuck) }; aloft(&foot); let (d, dd) = reach(&foot, all * 0.99), (knee, _) = joint(hip, d, dd, l.l1, l.l2, toward: UP + O * 0.5)
                bones[b[0]] = Bone(from: hip, to: knee, looking: F); bones[b[1]] = Bone(from: knee, to: foot, looking: F); bones[b[2]] = Bone(from: foot, to: foot + UP, looking: F); bones[b[3]] = bones[b[2]]; continue
            }
            let swing = l.t < 1 ? sin(.pi * l.t) : 0, behind = clamp(-dot(foot - l.home, F) / (stride.x * 0.7)) * (l.t >= 1 ? 1 : 0.4) * (1 - tuck); if tuck > 0.01 { foot = lerp(foot, floor(hip + F * ((l.front ? 0.34 : 0.3) * l.l) + O * (0.05 * l.l)), tuck) }
            if fly > 0 { foot = lerp(foot, hip + F * (-0.4 * l.l) - UP * (all * 0.6), fly) } else if up > 0.02 { foot.y = max(foot.y, hip.y - all * 0.86) }; aloft(&foot)
            let fl = swing * (l.t < 0.6 ? 0.9 : -0.3) + behind * 0.4 + fly * 1.1, thick = P.legs.first { $0.i == l.i && $0.s == l.s }?.rad ?? 0.05 * P.S
            // Whoever rolls off over its toes stands on them, and not in the ground.
            if acts { let toe = foot + F * (cos(fl) * thick * 2.4); foot.y = max(foot.y, ground.y(foot.x, foot.z) + 0.3 * thick, ground.y(toe.x, toe.z) + max(0, sin(fl)) * thick * 2.4) }
            let tilt = l.tilt + 0.7 * behind + swing * 0.95 + tuck * 1.15 + fly * 0.8, far = V3(0, cos(tilt) * l.l3, 0) + F * (-sin(tilt) * l.l3) + foot; var hock = far; let (d, dd) = reach(&hock, (l.l1 + l.l2) * 0.996); foot += hock - far
            var (knee, _) = joint(hip, d, dd, l.l1, l.l2, toward: F * (l.front ? -1 : 1) + O * (0.12 + tuck * 0.9)); if acts { knee.y = max(knee.y, ground.y(knee.x, knee.z) + thick * 1.25); hock.y = max(hock.y, ground.y(hock.x, hock.z) + thick * 1.1) }; let z = F * cos(fl) - UP * sin(fl), y = UP * cos(fl) + F * sin(fl)
            bones[b[0]] = Bone(from: hip, to: knee, looking: F); bones[b[1]] = Bone(from: knee, to: hock, looking: F); bones[b[2]] = Bone(from: hock, to: foot, looking: F); bones[b[3]] = Bone(at: foot, cross(y, z), y, z)
        }
    }

    /// From one way and its upper side toward another, no further than so many radians.
    private func follow(_ w: V3, _ u: V3, to W: V3, _ U: V3, most: Double) -> (V3, V3) {
        let c = clamp(dot(w, W), -1, 1), a = acos(c); var n = cross(w, W); if length(n) < 1e-5 { n = u }; n = normalize(n); let by = min(a, most), w2 = a <= most ? W : normalize(rotate(w, axis: n, by: by)); var u2 = rotate(u, axis: n, by: by); u2 = normalize(u2 - w2 * dot(u2, w2)); let v = normalize(U - w2 * dot(U, w2)); if dot(v, v) < 0.5 { return (w2, u2) }
        let t = atan2(dot(cross(u2, v), w2), dot(u2, v)); return (w2, abs(t) <= most ? v : normalize(rotate(u2, axis: w2, by: clamp(t, -most, most))))
    }

    /// A part: from its root outward, each piece a little later than the one before.
    private mutating func hang(_ i: Int, _ dt: Double, _ t: Double, _ wind: SIMD2<Double>, _ ground: Ground) {
        var o = hanging[i]; hanging[i].pts = []; hanging[i].W = []; hanging[i].U = []; hanging[i].a = []; hanging[i].b = [] // so that nothing is copied
        let q = o.q, p = v, K = Double(q.K), hosted = q.host != nil, s = q.side, tail = q.tail, crown = q.region == .crown, sheet = q.sheet
        /* a shell closes over who rolls up in it */ let shut = P.one && q.plate && !hosted && ball && !signs.side ? clamp(p[.curl]) * (1 - hurt) : 0, wider = 1 + 0.62 * shut, seg = (q.len / K) * wider
        // What it sits on: three axes and a place.
        var x: V3, y: V3, z: V3, at: V3?
        if let h = o.host { y = hanging[h].W[o.k]; z = hanging[h].U[o.k]; x = cross(y, z); at = hanging[h].pts[o.k] } else if let b = o.hostBone { let m = bones[b]; (x, y, z) = (m.x, m.y, m.z); at = m.at } else if !q.skin.isEmpty { // with the skin it sits on, as the mesh has it
            var m = Bone(x: .zero, y: .zero, z: .zero), all = 0.0; for (b, w) in q.skin { let n = bones[b] * inverse[b]; m.x += n.x * w; m.y += n.y * w; m.z += n.z * w; m.at += n.at * w; all += w }
            let n = q.node!, T = P.rest.T[n], D = P.rest.D[n]; x = normalize(m.turn(cross(D, T))); y = normalize(m.turn(D)); z = normalize(m.turn(T)); at = m.place(P.rest.p[n]) / all; if let s = q.skinAt { o.pts[0] = m.place(s) / all; at = nil }
        } else if q.region == .back {
            let n = q.node!; (x, y, z) = (X[n], D[n], T[n]); at = spine[n]; if tail { o.pts[0] = x * o.at.x + y * o.at.y + z * o.at.z + spine[n]; at = nil; /* head over heels it goes along with its body */ if !(acts && flipped > 0.3) { let f = level(z, heading); x = V3(f.y, 0, -f.x); y = UP; z = V3(f.x, 0, f.y) } }
        } else { (x, y, z) = (headM.x, headM.y, headM.z); at = head }
        if let at { o.pts[0] = x * o.at.x + y * o.at.y + z * o.at.z + at }
        var W = x * o.F0.x + y * o.F0.y + z * o.F0.z, U = x * o.F1.x + y * o.F1.y + z * o.F1.z; if shut != 0 { o.pts[0] += U * (-0.24 * P.R * shut) }
        // What it feels turns the root: flat against the body, up, or folded round it.
        let roof = q.rolled != 0 && q.hardness > 0.5 && q.flatness > 0.35, fl = clamp(p[.flatten] * (crown ? 1 : tail || roof ? 0 : 0.8)), wrap = hosted || roof ? 0 : p[.wrap]; var to: V3?, k = 0.0
        if ring && crown && wrap > 0.01 { to = y + x * (-s * 0.16) + z * (-0.35 * (o.at.z < 0 ? -1 : 1)); k = wrap } else if !hosted && !tail && wrap > 0.01 && sheet { to = x * (s * 0.42) + y * (s != 0 ? -0.62 : 0.25) + z * (s != 0 ? -0.45 : -1); k = wrap * 0.92 } else if !hosted && !tail && fl > 0.01 && q.region != .muzzle {
            to = -z + y * (crown ? 0.02 : 0.22) + x * (s * 0.35); k = fl * mix(0.92, 0.5, q.hardness * (q.region == .back ? 1 : 0.5)); if pressed > 0 && q.region == .back && q.hardness > 0.6 && q.len > 1.4 * P.R && !q.plate { /* a house stays standing, and the blanket lies round it */ k *= 1 - 0.9 * pressed } else if pressed > 0 && q.region == .back && !q.plate { let a = 0.97 * pressed; to = lerp(to ?? -z, -z + y * -0.12 + x * (s * 0.3), clamp(a / max(k, 1e-6))); k = max(k, a) }
        } else if p[.raise] > 0.01 && !hosted { to = tail ? UP + z * -0.75 : y + x * (s * 0.6); k = p[.raise] * (tail ? 0.6 : 0.3 * (1 - q.hardness * 0.9)) * (sheet ? 0.4 : 1) }
        // Hurt, nothing on it is even any more: on the sore side it hangs, on the other it is laid back. The tail lies.
        if hurt > 0.01 && !hosted && q.region != .muzzle && q.region != .brow && !q.plate {
            let soft = 1 - 0.9 * q.hardness; if tail { to = UP * -0.5 - z + x * -0.35; k = hurt * 0.9 * soft } else if s <= 0 { to = x * -0.8 + y * (s != 0 ? -0.75 : -0.1) + z * -0.2; k = hurt * (s != 0 ? 0.95 : 0.6) * soft } else { to = x * 0.45 + y * 0.2 - z; k = hurt * 0.6 * soft }
        }
        // A shell that nobody holds together any more: its plates stand off, on the sore side most of all.
        if q.plate && !hosted && (hurt > 0.01 || p[.fell] > 0.01) { to = x * ((s != 0 ? s : -0.5) * 0.9) + y * 0.75 + z * -0.35; k = max(hurt * (s > 0 ? 0.45 : 1), p[.fell] * 0.8) * 0.62 * (1 - 0.95 * pressed) /* a blanket holds them together */ }
        if let to, k > 0 { let to = normalize(to), ax = cross(W, to), si = length(ax); if si > 1e-4 { let an = atan2(si, dot(W, to)) * k; W = rotate(W, axis: ax / si, by: an); U = rotate(U, axis: ax / si, by: an) } }
        if P.kind == .glide && sheet && !tail && q.region == .back && p[.fly] > 0.05 && s != 0 { let f = s * -0.42 * sin(flap * 6.283 - q.along * 1.2) * p[.fly]; W = rotate(W, axis: z, by: f); U = rotate(U, axis: z, by: f) }
        if let f = flick, f.part == i, f.much > 0 { let to = normalize(f.way), ax = cross(W, to), si = length(ax); if si > 1e-4 { let an = atan2(si, dot(W, to)) * f.much; W = rotate(W, axis: ax / si, by: an); U = rotate(U, axis: ax / si, by: an) } }
        // Where two ways round are equally far, its root would change from one to the other at once. Who acts gets into such poses, so it goes there, as quickly as an ear can.
        if acts && !o.fresh { (W, U) = follow(o.rootW, o.rootU, to: W, U, most: 17 * dt) }; o.rootW = W; o.rootU = U
        // The air that passes it.
        if o.fresh { o.was = o.pts[0]; o.flow = .zero }; var air = (o.pts[0] - o.was) / max(dt, 1e-3); let rush = length(air); if rush > run * 4 { air *= run * 4 / rush }; o.was = o.pts[0]
        o.flow = lerp(o.flow, V3(wind.x * 1.3 - air.x / run * 0.75, -air.y / run * 0.6, wind.y * 1.3 - air.z / run * 0.75), 1 - exp(-dt * 12))
        let give = o.soft * mix(0.35, 1, o.long) * (sheet ? 0.8 : 1), fa = clamp(-dot(o.flow, U) * give, -1.1, 1.1), fb = clamp(dot(o.flow, cross(U, W)) * give, -1.1, 1.1), sd = o.seed, idle = give * 0.16, droop = p[.droop], sag = q.hang * 0.45 + droop * give * 0.9 + max(0, droop - 0.6) * o.soft * 1.6
        let wag = tail ? p[.wag] * sin(t * mix(13, 5, heavy)) * 0.75 * mix(0.5, 1, o.soft) : p[.wag] * 0.12 * sin(t * 9 + sd), round = tail ? p[.wrap] * 2.9 * side * o.soft : 0, unwind = (tail ? 1 - 0.85 * clamp(p[.wrap]) : 1) * (1 - 0.6 * clamp(droop - 0.5) * o.soft)
        let flatly = q.way == .spread ? mix(0.3, 0.035, smooth(0.1, 0.8, q.flatness)) : mix(1, 0.14, pow(q.flatness, 0.8)), tuft = acts && (q.plume > 0.3 || (q.way == .cover && q.down > 0.3)) && q.way != .spread ? q.rad * 0.72 + min(q.rad * 1.5, q.len * 0.5) * 0.34 : 0 // as in Solid.swift
        let hard = acts && q.hardness > 0.6 && !tail, yields = max(smooth(0.05, 0.4, p[.curl]), smooth(0, 0.2, flipped)) // rolled up, or rolling over, it lies on them, and they close
        /// How far it reaches down from its middle there. Its tuft is soft.
        func under(_ i: Int, _ w: V3, _ u: V3) -> Double { let b = o.broad[i], x = b * cross(w, u).y, y = b * flatly * u.y; return max((x * x + y * y).squareRoot(), i >= q.K - 2 ? tuft * (i == q.K - 1 ? 0.85 : 0.6) : 0) }
        for i in 0..<q.K {
            let f = Double(i + 1) / K, ta = (fa / K) * 1.7 + (idle * wander(t * 0.55 - f * 0.9, sd)) / K * 2 + (p[.curl] * (tail ? 0 : 0.5) * o.soft) / K, tb = (fb / K) * 1.7 + ((idle * wander(t * 0.45 - f * 0.9, sd + 9)) * 2 + wag * cos(f * 1.7) + round) / K
            let A = o.a[i].step(dt, ta), B = o.b[i].step(dt, tb); if o.fresh { o.a[i].set(ta); o.b[i].set(tb) }
            let th = q.turns[i] * unwind + A - (shut * 0.85) / K, co = cos(th), si = sin(th); var w = W * co - U * si, u = U * co + W * si; if sag > 0 { w.y -= (sag * 0.45 * (Double(i) + 0.5)) / K * 1.6 }
            w = normalize(w * cos(B) + normalize(cross(u, w)) * sin(B)); u = normalize(u - w * dot(u, w))
            var next = o.pts[i] + w * seg; /* while it rolls over, what hangs on it goes into the grass and isn't thrown round by the ground */ let g = ground.y(next.x, next.z) + (acts ? max(under(i, w, u), hard && yields < 1 ? 0 : o.broad[i] * (sheet ? 0.1 : 0.6)) : o.broad[i] * (sheet ? 0.1 : 0.6)) + 0.01
            if hard, yields < 1 || flipped == 0 { if flipped == 0 { let d = g - 0.01 - next.y; if crown || q.region == .muzzle || q.region == .brow { bears.head = max(bears.head, d) } else { bears.trunk = max(bears.trunk, d) } } }
            if hard, yields < 1 {
                let floor = g - (1 - yields) * 1.2 * q.len; if next.y < floor { next.y = floor; w = normalize(next - o.pts[i]); next = o.pts[i] + w * seg; u = normalize(u - w * dot(u, w)) }
            } else if next.y < g, acts, flipped > 0 {
                // While it rolls over, what hangs on it lies down on the grass behind it, always to the same side, and isn't thrown round by the ground.
                let flat = V3(w.x, 0, w.z), l = length(flat), back = V3(-sin(heading), 0, -cos(heading)) + V3(cos(heading), 0, -sin(heading)) * (s * 0.3), to = normalize(flat + back * max(0, 1 - l) * 1.2), down = clamp((o.pts[i].y - g) / seg, -1, 1); w = normalize(to * max(0.05, 1 - down * down).squareRoot() - UP * down); next = o.pts[i] + w * seg; next.y = max(next.y, g); u = normalize(u - w * dot(u, w))
            } else if next.y < g { next.y = g; w = normalize(next - o.pts[i]); next = o.pts[i] + w * seg; if next.y < g { next.y = g }; u = normalize(u - w * dot(u, w)) }
            if acts, !hard, !others.isEmpty { let r0 = o.broad[i] * max(flatly, 0.3) * 0.8; for b in others { let c = V3(b.x, b.y, b.z), d = next - c, l = length(d), r = b.w + r0; if l < r, l > 1e-6, length(o.pts[i] - c) > b.w * 0.9 { next = c + d * (r / l); w = normalize(next - o.pts[i]); next = o.pts[i] + w * seg; u = normalize(u - w * dot(u, w)) } } }
            // Rolling over it turns no faster than all of it does, or it would be flung round.
            if acts, rolled > 0, !o.fresh { (w, u) = follow(o.W[i], o.U[i], to: w, u, most: (flipped > 0 ? 9 : 9 + 30 * (1 - rolled)) * dt); next = o.pts[i] + w * seg }
            o.pts[i + 1] = next; o.W[i] = w; o.U[i] = u; W = w; U = u; bones[q.bones[i]] = Bone(at: o.pts[i], cross(w, u), w, u, broad: wider)
        }
        o.fresh = false; hanging[i] = o
    }
}
