// What a renderer gets. What each of it means and what is to be drawn with it: app/Beasts/DRAWING.md. Everything here is in Float and lies in
// memory as a buffer takes it: rows of four floats.
import Foundation

/// What the shaders are told once about somebody.
public struct Look: Sendable {
    /// The middle of its head at rest, and how large that is.
    public var head: F4
    /// The middle of its mouth at rest, and how large the snout is there.
    public var mouth: F4
    /// How many bands fit on it, and how large its spots are. Then how wide its wounds are.
    public var bands: Float, spot: Float, torn: Float
    /// Each 1 or 0: it has a pale face in a darker coat; a nose; red cheeks; teeth.
    public var plate: Float, nose: Float, blush: Float, teeth: Float
    /// The pale of its face, in the light and out of it, and ink.
    public var bare: F4, bareDim: F4, ink: F4
    /// What doesn't change about each of its eyes.
    public var eyes: [EyeLook]

    init(_ P: Plan) {
        let m = P.mouthAt ?? P.headC + V3(0, -P.headR * 0.35, P.headR * 0.8), pale = P.coat > 0.42 || P.lightness < 0.42, plate = pale || (P.eyes.isEmpty && P.mouth == nil)
        head = F4(P.headC, P.headR); mouth = F4(m, P.snout?.r1 ?? P.headR * 0.5); bands = Float(P.bands); spot = Float(P.R * 1.05); torn = P.one ? 0.55 : 2.3
        self.plate = plate ? 1 : 0; nose = P.snout != nil && (P.mouth?.width ?? 1) < 0.75 ? 1 : 0; blush = P.lightness > 0.6 && !plate && !P.eyes.isEmpty ? 1 : 0; teeth = P.pool[P.parts].contains { $0.region == .muzzle && $0.hardness > 0.5 } ? 1 : 0
        bare = F4(P.paint.bare.lit); bareDim = F4(P.paint.bare.dim); ink = F4(P.paint.ink.lit)
        eyes = P.eyes.map { e in
            let q = P.pool[e.part], light = (q.lightness ?? 0.2) > 0.5, iris = q.iris!, skin = !e.stalk && pale && (e.d?.z ?? 0) > 0.3 ? P.paint.bare : e.stalk ? q.paint : P.paint.body, slit = q.pupil.map { $0 < 0.5 } ?? false
            return EyeLook(pupil: light || slit ? F4(P.paint.ink.lit, 0.62) : F4(iris.dim, 0.74), iris: F4(iris.lit, q.glow), skin: F4(skin.lit, q.pupil ?? -1), skinDim: F4(skin.dim, q.white ?? 0))
        }
    }
}

/// One eye, as far as it doesn't change.
public struct EyeLook: Sendable {
    /// The color of its pupil, and how large that is if nothing is said of it.
    public var pupil: F4
    /// The color of its iris, and how much it glows.
    public var iris: F4
    /// Its lid in the light, and what its pupil is like: from a slit (0) over small and round (.4) to one that fills it (1). Less than 0: nothing is said of it.
    public var skin: F4
    /// Its lid out of the light, and how much white there is round the iris.
    public var skinDim: F4
}

/// One eye in this moment: a dome of `EyeDome`, whose corner p stands at x * p.x + y * p.y + z * p.z + at.
public struct EyeNow: Sendable {
    public var x = F4.zero, y = F4.zero, z = F4.zero, at = F4.zero
    /// How far its lid is open, how it slants, how far it comes up from below, and how glad it looks.
    public var lid = F4.zero
    /// Where it looks, to its left and up, and how large its pupil is.
    public var gaze = F4.zero
}

/// The dome that every eye is.
public enum EyeDome {
    public static func corners(few: Bool) -> [SIMD3<Float>] { let (A, R) = few ? (12, 3) : (18, 5); return [[0, 0, 1]] + (1...R).flatMap { r in (0..<A).map { i in let b = (Double(r) / Double(R)) * 1.62, a = (Double(i) / Double(A)) * 6.2832; return SIMD3<Float>(Float(sin(b) * cos(a)), Float(sin(b) * sin(a)), Float(cos(b))) } } }
    public static func indices(few: Bool) -> [UInt32] {
        let (A, R) = few ? (12, 3) : (18, 5); var ix: [UInt32] = []
        for i in 0..<A { let j = (i + 1) % A; ix += [0, UInt32(1 + i), UInt32(1 + j)]; for r in 0..<(R - 1) { let p = UInt32(1 + r * A + i), q = UInt32(1 + r * A + j), a = UInt32(A); ix += [p, p + a, q, q, p + a, q + a] } }
        return ix
    }
}

/// Three rows of a matrix whose last row is 0 0 0 1: a place p goes to (dot(x, (p, 1)), dot(y, (p, 1)), dot(z, (p, 1))).
public struct Rows: Sendable {
    public var x = F4(1, 0, 0, 0), y = F4(0, 1, 0, 0), z = F4(0, 0, 1, 0)
    init() {}
    init(_ b: Bone) { x = F4(Float(b.x.x), Float(b.y.x), Float(b.z.x), Float(b.at.x)); y = F4(Float(b.x.y), Float(b.y.y), Float(b.z.y), Float(b.at.y)); z = F4(Float(b.x.z), Float(b.y.z), Float(b.z.z), Float(b.at.z)) }
}

/// What its skin shows in this moment. All of it comes and goes softly.
public struct SkinNow: Sendable {
    /// How pale it has gone, how green its face is, how blue its ends are, how red its nose is: each 0 to 1.
    public var fade: Float { Float(v[0]) }; public var green: Float { Float(v[1]) }; public var cold: Float { Float(v[2]) }; public var sneeze: Float { Float(v[3]) }
    /// How far its ribs show, 0 to 1.25, and how far its wounds are open.
    public var ribs: Float { Float(v[4]) }; public var torn: Float { Float(v[5]) }
    /// How sore a foot is, and the number of that leg, or -1 for somebody without legs: then it is a stretch of the trunk.
    public var sore: Float { Float(v[6]) }
    public internal(set) var soreLeg: Float = -1
    /// How much of the snow that fell on it lies there still. 1 is all of it; shaking takes it off.
    public internal(set) var snow: Float = 1
    /// How wide its mouth is, how far open, and how far its corners are up or down. Width 0: it has none.
    public internal(set) var mouth = SIMD3<Float>.zero
    /// From the world to the place on it where its wounds are.
    public internal(set) var wound = Rows()
    var v = [Double](repeating: 0, count: 7)
}

/// What is the same all over one piece of a body, as it goes into a buffer: 80 bytes. Colors are linear.
public struct PieceRows: Sendable {
    /// Its color in the light, and how much of it is marked. Its color out of the light, and which kind of marking.
    public var lit_much: F4, dim_kind: F4
    /// The color of its marks in the light, and how much it glows. That out of the light, and how clear it is.
    public var mark_glow: F4, mark_dim_clear: F4
    /// What it is (`Piece.what`), and nothing in the other three.
    public var what: F4
    public init(_ p: Piece) { lit_much = F4(p.paint.lit, p.much); dim_kind = F4(p.paint.dim, p.kind); mark_glow = F4(p.mark.lit, p.glow); mark_dim_clear = F4(p.mark.dim, p.clearness); what = F4(Float(p.what), 0, 0, 0) }
}

/// Everything the shader of skin is told about somebody in this picture, as it goes into a buffer: 192 bytes. `Look` and `SkinNow` in one.
public struct SkinRows: Sendable {
    /// The middle of its head at rest, and its radius. The middle of its mouth at rest, and the radius of the snout there.
    public var head: F4, mouth: F4
    /// The pale of its face in the light and whether it has one; out of the light, and whether it has red cheeks; ink, and whether it has a nose.
    public var bare_plate: F4, bare_dim_blush: F4, ink_nose: F4
    /// How many bands fit on it, how large its spots are, how wide its wounds are, whether it has teeth.
    public var bands_spot_torn_teeth: F4
    /// What it feels: fade, green, cold, sneeze. Then ribs, torn, sore, and which leg is sore.
    public var fade_green_cold_sneeze: F4, ribs_torn_sore_leg: F4
    /// How wide its mouth is, how far open, how far its corners are up, and how much snow lies on it.
    public var lips_snow: F4
    /// From the world to where its wounds are.
    public var wound: Rows
    public init(_ l: Look, _ s: SkinNow) {
        func row(_ c: F4, _ w: Float) -> F4 { F4(c.x, c.y, c.z, w) }; head = l.head; mouth = l.mouth; bare_plate = row(l.bare, l.plate); bare_dim_blush = row(l.bareDim, l.blush); ink_nose = row(l.ink, l.nose); bands_spot_torn_teeth = F4(l.bands, l.spot, l.torn, l.teeth)
        fade_green_cold_sneeze = F4(s.fade, s.green, s.cold, s.sneeze); ribs_torn_sore_leg = F4(s.ribs, s.torn, s.sore, s.soreLeg); lips_snow = F4(s.mouth.x, s.mouth.y, s.mouth.z, s.snow); wound = s.wound
    }
}

/// A small cloud of paper: breath in the cold, a sigh, a sneeze. maker/puff.js.
/// Or a drop of water, which falls.
struct Cloud: Sendable { var p: V3, v: V3, size: Double, life: Double, t = 0.0, falls = false }

/// What can be heard of it, or felt in the hand.
public enum Heard: Sendable, Equatable {
    case touch, breath, sigh, sneeze, step(x: Float, y: Float, z: Float)
    /// In a performance: it bites, chews, swallows; it calls out; it comes down from a leap, splashes, scrapes the ground, and snaps at somebody.
    case bite, chew, swallow, call, thump, splash, scrape, snap
    /// It breathes in: every time. And a hand has pulled a dressing tight.
    case inhales, bound
    /// It says something (Voice.swift). `saying` has that, and all of the others that come out of a mouth.
    case says(Saying)
}

/// Everything about somebody that is different in every picture.
public struct Seen: Sendable {
    /// For each bone: from the mesh at rest to the world.
    public internal(set) var bones: [Rows] = []
    public internal(set) var skin = SkinNow(), eyes: [EyeNow] = []
    /// Where the corners of `Grown.hair`, `webs` and `clearWebs` are, and which way they look.
    public internal(set) var hair: [Place] = [], webs: [Place] = [], clearWebs: [Place] = []
    /// Discs that always look at us: where, and how large.
    public internal(set) var puffs: [F4] = []
    /// What has happened in this step.
    public internal(set) var heard: [Heard] = []
    /// What a camera follows, and what stands in the grass: middle and size, head and size.
    public internal(set) var middle = F4.zero, head = F4.zero
    /// How deep it crouches, 0 to 1: then it presses the grass down.
    public internal(set) var low: Float = 0

    public struct Place: Sendable { public var x: Float, y: Float, z: Float, nx: Float, ny: Float, nz: Float }
}

extension F4 {
    init(_ v: V3, _ w: Double = 1) { self.init(Float(v.x), Float(v.y), Float(v.z), Float(w)) }
}

extension Plan {
    var bands: Double { long ? MorrowBeasts.round(a * 1.5) : 5 }
}

extension Beast {
    /// Where its mouth is.
    private var lips: V3 { let P = rig.P; return rig.headM.place((P.mouthAt ?? V3(P.headC.x, P.headC.y - P.headR * 0.3, P.headC.z + P.headR * 0.95)) - P.headC) }

    mutating func show(_ dt: Double, _ t: Double, _ now: Now, _ o: Signs, _ m: Mood, _ ground: Ground) {
        let P = rig.P; var s = Seen(); if touched { s.heard = [.touch]; touched = false }
        s.bones = zip(rig.bones, rig.inverse).map { Rows($0 * $1) }; paint(dt, o, now.doing == .shake || now.doing == .play); blow(dt, o, &s)
        let wide = clamp(mouth.step(dt, m.open * (P.mouth.map { mix(0.3, 1.15, $0.open) } ?? 0)), 0, 1.4)
        // Torn open it reaches round to its cheeks, so that one sees it from the side as well. It is only painted on.
        skin.mouth = SIMD3<Float>(Float((P.mouth?.w ?? 0) * (now.performance == nil ? 1 : 1 + 1.1 * smooth(0.75, 1.5, m.open))), Float(wide), Float(smile.step(dt, m.smile)))
        if !P.eyes.isEmpty { s.eyes = look(dt, t, m) }
        if hair != nil {
            let w = SIMD2(now.wind.x - (rig.vel.x / rig.run) * 0.35, now.wind.y - (rig.vel.z / rig.run) * 0.35); var balls: [SIMD4<Double>] = []
            for i in Swift.stride(from: 0, through: P.NT, by: P.long ? 2 : 1) { balls.append(SIMD4(rig.spine[i], P.r[i] * 0.96 * rig.thin[min(i, P.N - 1)])) }; balls.append(SIMD4(rig.head, P.headR * 0.99))
            let d = now.doing, brave = m.fear < 0.3; hair!.part = toward(hair!.part, (d == .greet || d == .watch || d == .play || poked < 3.5) && brave ? 1 : m.looking && brave && d != .nap ? 0.6 : 0.1, 2.2, dt); hair!.step(dt, t, w, balls, rig, ground, puffed: o.puffed)
            s.hair = places(hair!.at, hair!.out)
        }
        for i in webs.indices { webs[i].step(rig); let p = places(webs[i].at, webs[i].out); if max(rig.hanging[webs[i].a].q.clearness, rig.hanging[webs[i].b].q.clearness) > 0.35 && grown.clear != nil { s.clearWebs += p } else { s.webs += p } }
        for l in rig.landed { s.heard.append(.step(x: Float(l.x), y: Float(l.y), z: Float(l.z))) }
        s.skin = skin; s.middle = F4(rig.mid, grown.size); s.head = F4(rig.head, P.headR); s.low = Float(clamp(rig.v[.crouch])); seen = s
    }
    private func places(_ at: [SIMD3<Float>], _ out: [SIMD3<Float>]) -> [Seen.Place] { zip(at, out).map { Seen.Place(x: $0.x, y: $0.y, z: $0.z, nx: $1.x, ny: $1.y, nz: $1.z) } }

    /// What its feelings paint.
    private mutating func paint(_ dt: Double, _ o: Signs, _ shaking: Bool) {
        let P = rig.P; for (i, (to, rate)) in [(o.pale, 1.5), (o.green, 3), (o.cold, 3), (o.nose, 3), (o.ribs, 3), (o.hurt, 3), (o.sore, 3)].enumerated() { skin.v[i] = toward(skin.v[i], to, rate, dt) }
        skin.soreLeg = Float(rig.legs.firstIndex(where: \.sore) ?? -1); skin.snow = Float(shaking ? toward(Double(skin.snow), 0, 5, dt) : min(1, Double(skin.snow) + dt * 0.03))
        // The wounds go over its back, or over its chest if it stands up.
        let n = P.long ? Int(round(Double(P.NT) * 0.5)) : P.one ? 1 : min(P.NT - 1, 2), r = P.r[n] * rig.thin[n], l = clamp(P.L * 0.2, r * (P.one ? 0.8 : 0.9), r * 1.7); var m = Bone(at: lerp(rig.spine[n], rig.spine[n + 1], 0.5), rig.X[n], rig.D[n], rig.T[n]).inverse
        if P.one || (P.leaning < 0.45 && !P.long) { m = Bone(x: V3(cos(0.95), -sin(0.95), 0), y: V3(sin(0.95), cos(0.95), 0)) * m }; skin.wound = Rows(Bone(x: V3(1 / r, 0, 0), y: V3(0, 1 / r, 0), z: V3(0, 0, 1 / l)) * m)
    }

    /// What comes out of its mouth.
    private mutating func blow(_ dt: Double, _ o: Signs, _ s: inout Seen) {
        let P = rig.P, out = was > 0.55 && breathed <= 0.55; if was <= 0.3, breathed > 0.3 { s.heard.append(.inhales) }; was = breathed; var say = senses.puffs; senses.puffs = []; if o.haze > 0.4 && out { say.append(.breath) }
        for what in say {
            s.heard.append(what == .sneeze ? .sneeze : what == .sigh ? .sigh : .breath); let f = rig.headM.z, at = lips + f * (P.headR * 0.25), sneeze = what == .sneeze, go: Double = sneeze ? 7 : what == .breath ? 1.7 : 1.1
            for _ in 0..<(sneeze ? 9 : what == .breath ? 3 : 2) {
                let x = senses.r.next(-1, 1), y = senses.r.next(-0.4, 1), z = senses.r.next(-1, 1), v = (f + V3(x, y, z) * (sneeze ? 0.42 : 0.3)) * (P.S * go * senses.r.next(0.55, 1)), size = P.headR * (sneeze ? senses.r.next(0.12, 0.34) : senses.r.next(0.22, 0.42)), life = sneeze ? senses.r.next(0.45, 0.85) : senses.r.next(0.9, 1.5)
                if puffs.count < 26 { puffs.append(Cloud(p: at, v: v, size: size, life: life)) }
            }
        }
        puffs = puffs.compactMap { var q = $0; q.t += dt; if q.t >= q.life { return nil }; if q.falls { q.v.y -= 7.5 * dt } else { q.v *= exp(-dt * 3.2); q.v.y += dt * 0.12 }; q.p += q.v * dt; return q }
        s.puffs = puffs.map { let k = $0.t / $0.life; return F4($0.p, $0.size * min(1, k * 5 + 0.25) * (1 - max(0, k - 0.55) / 0.45)) }
    }

    /// How far a lid leans so that it is level, and a little more than that, for whoever looks at its face a little from above. An eye looks to its side, and the far end of its lid is farther back, so it is seen higher up: a lid
    /// that is level on its head is a scowl, and the more so the deeper that is bowed. Who has its eyes open shows nothing of that, so only lids that are half shut lean, and all of a newborn's.
    func level(_ e: EyeNow) -> Float {
        let h = rig.headM, down = clamp(asin(clamp(-h.z.y, -1, 1)) + 0.26, 0, 0.9), up = h.y * cos(down) - h.z * sin(down), much = max(smooth(0.97, 0.8, Double(e.lid.x)), rig.P.age.young); if much == 0 { return 0 }
        func along(_ v: F4) -> Double { dot(V3(Double(v.x), Double(v.y), Double(v.z)), up) }; let y = along(e.y); return y < 1e-6 ? 0 : Float(clamp(-1.25 * along(e.x) / y, -0.8, 0.8) * much)
    }

    private mutating func look(_ dt: Double, _ t: Double, _ m: Mood) -> [EyeNow] {
        let P = rig.P, many = P.eyes.count > 4, h = rig.headM; glances.step(dt, &rand, nervous: m.fear); shut = toward(shut, m.shut, 6, dt); blinks.step(dt, &rand, rate: 12); let w = wide.step(dt, 0.9 + 0.12 * m.fear + (poked < 0.5 ? 0.15 : 0))
        return P.eyes.enumerated().map { i, e in
            let q = P.pool[e.part], s = q.side; var at: V3, x: V3, y: V3, z: V3
            if e.stalk {
                let live = rig.hanging.first { $0.n == e.part }!; at = live.pts[q.K]; z = normalize(live.W[q.K - 1] + h.z * 0.9); x = cross(UP, z); if dot(x, x) < 1e-4 { x = V3(1, 0, 0) }; x = normalize(x); y = cross(z, x)
            } else { // on the head: its middle a little inside, looking out and a little ahead
                let d = e.d!; at = rig.head + h.turn(e.o + d * e.out); z = normalize(h.turn(V3(e.n.x, e.n.y * 0.9, e.n.z + 0.15))); x = normalize(cross(h.y, z)); y = cross(z, x); at += z * (e.r * (q.length * 1.6 - 0.36) * 0.5)
            }
            let deep = e.stalk ? 0.9 : 0.42 + q.length * 0.8, close = max(m.hurt * (s < 0 ? 0.97 : s > 0 ? 0.12 : 0.5), 0) + clamp(shut * (1 - m.fear) + (many && i >= 2 ? m.fear * 0.92 : 0)), slant = s * (-0.24 * max(m.fear, m.worry) - 0.1 * m.joy - 0.12 * m.tired + (fierce ? 0.2 : 0))
            let open = clamp(min(1.05, w) * blinks.open[i % blinks.open.count] * (1 - close * 0.92)), glad = m.joy * (1 - m.fear) * (0.75 + 0.25 * sin(t * 0.9)), eye = m.looking ? .zero : glances.eye
            var now = EyeNow(x: F4(x * e.r, 0), y: F4(y * (e.r * 1.1), 0), z: F4(z * (e.r * deep), 0), at: F4(at, 1), lid: F4(Float(open), Float(slant), Float(clamp(close * 0.75)), Float(glad)), gaze: F4(Float(eye.x * 0.6), Float(eye.y * 0.4), Float(mix(1, 0.72, m.fear) + 0.08 * m.joy), 0))
            now.lid.y += level(now); return now
        }
    }
}
