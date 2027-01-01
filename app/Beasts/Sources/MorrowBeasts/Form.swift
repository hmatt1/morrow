// From a plan to one skinned mesh: maker/form.js. The trunk with head and thighs is one seamless surface out of soft volumes; everything that
// grows on it is swept along a line of bones, with an outline cut like paper. Soft is smooth, hard is cut in planes, down ends in a few broad
// tufts.
//
// The web version writes colors and kind of marking into every vertex. Here they are written once for each `Piece`, and a vertex says which
// piece it is of: no triangle ever joins two. Where markings are is decided for each pixel, so that their edges are as sharp as the light's.
import Foundation

/// How a piece is marked. From `line` on it is what the game calls a marking: one line without jumps, from bands (0) over spots (.5) to a patch (1).
enum Marks { static let none = 0.0, bands = 1.0, saddle = 2.0, spots = 3.0, sock = 4.0, tip = 5.0, ribs = 6.0, rim = 7.0
    static func line(_ marking: Double, sheet: Bool = false) -> Double { (sheet ? 10 : 8) + clamp(marking) * 0.98 }
}

/// What is the same all over one piece of a body.
public struct Piece: Sendable, Equatable {
    /// Its color, and that of its markings.
    public var paint: Tones, mark: Tones
    /// How much of it is marked, and which way (`Marks`): 0 not at all, 1 bands, 2 saddle, 3 spots, 4 sock, 5 tip, 6 ribs, 7 rim, from 8 on a line from bands to a patch, from 10 on the same on something flat.
    public var much: Double, kind: Double
    /// How much it glows by itself, and how clear it is.
    public var glow = 0.0, clearness = 0.0
    /// 0 to 1 a part, and how hard. 1.5 the trunk. 3 and more a leg: 3 and its number.
    public var what = 0.0
}

/// A corner of the mesh, as it goes into a buffer: 64 bytes.
public struct Corner: Sendable, Equatable {
    /// Where it is, and how far along its piece, 0 to 1.
    public var x: Float, y: Float, z: Float, along: Float
    /// Which way it looks, and how far round its piece: 1 on its upper side, -1 below.
    public var nx: Float, ny: Float, nz: Float, around: Float
    /// How much each of four bones moves it.
    public var weights: SIMD4<Float>
    public var bones: SIMD4<UInt16>
    /// 1 on the head, and which of `pieces`.
    public var head: Float, piece: UInt32
}

public struct Mesh: Sendable {
    public internal(set) var corners: [Corner] = [], indices: [UInt32] = []
}

typealias Hold = [(bone: Int, much: Double)]
/// Two that are equal to within this are equally near, and the first of them counts. Otherwise the last digit would decide, which is another one
/// on every system: a place outside of a bend in the spine is as far from one piece of it as from the next.
let TIE = 1e-9

/// A growing mesh, in Double: where somebody's parts sit is looked up in it.
struct Geo {
    var at: [V3] = [], out: [V3] = [], along: [Double] = [], around: [Double] = [], head: [Double] = [], piece: [Int] = []
    var bones: [SIMD4<Int32>] = [], weights: [SIMD4<Double>] = [], ix: [UInt32] = [], pieces: [Piece] = []
    let few: Bool
    init(few: Bool) { self.few = few }
    var n: Int { at.count }

    /// From now on it is this that grows.
    mutating func begin(_ p: Piece) -> Int { if let i = pieces.lastIndex(of: p) { return i }; pieces.append(p); return pieces.count - 1 }
    @discardableResult mutating func put(_ p: V3, _ n: V3, _ along: Double, _ around: Double, _ piece: Int, _ hold: Hold, head: Double = 0) -> UInt32 {
        var b = SIMD4<Int32>.zero, w = SIMD4<Double>.zero, s = 0.0; let k = min(4, hold.count)
        for i in 0..<k { s += hold[i].much }; for i in 0..<k { b[i] = Int32(hold[i].bone); w[i] = hold[i].much / s }
        at.append(p); out.append(n); self.along.append(along); self.around.append(around); self.head.append(head); self.piece.append(piece); bones.append(b); weights.append(w); return UInt32(at.count - 1)
    }
    mutating func quad(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32) { ix.append(a); ix.append(b); ix.append(c); ix.append(b); ix.append(d); ix.append(c) }

    /// For the graphics card. `from` is where its pieces begin among everybody's.
    func mesh(from: Int) -> Mesh {
        Mesh(corners: at.indices.map { i in
            let p = SIMD3<Float>(at[i]), o = SIMD3<Float>(out[i])
            return Corner(x: p.x, y: p.y, z: p.z, along: Float(along[i]), nx: o.x, ny: o.y, nz: o.z, around: Float(around[i]), weights: SIMD4<Float>(weights[i]), bones: SIMD4<UInt16>(truncatingIfNeeded: bones[i]), head: Float(head[i]), piece: UInt32(piece[i] + from))
        }, indices: ix)
    }
}

/// Along a line of bones that stand one after the other on the y axis: which hold a place so far along.
private func hold(_ bones: [Int], _ f: Double, smoothly: Bool) -> Hold {
    let i = Int(f.rounded(.down)), k = smoothly ? smooth(0, 1, f - Double(i)) : f - Double(i); return k > 0.001 && i + 1 < bones.count ? [(bones[i], 1 - k), (bones[i + 1], k)] : [(bones[i], 1)]
}

extension Geo {
    /// Something swept along `bones`: x is its broad side, z its upper side. rx(t), rz(t) half breadth and half thickness. cut: with so many flat
    /// sides. how(t, a): how far along and round it is there.
    mutating func sweep(_ bones: [Int], len: Double, rx: (Double) -> Double, rz: (Double) -> Double, rings many: Int, around broad: Int, cut: Int = 0, shift: Double = 0.5, _ p: Int, how: (Double, Double) -> (Double, Double)) {
        let rings = few ? max(4, Int(round(Double(many) * 0.6))) : many, around = few ? max(6, Int(round(Double(broad) * 0.62))) : broad, K = Double(bones.count)
        func at(_ t: Double, _ a: Double) -> V3 { V3(sin(a) * rx(t), t * len, cos(a) * rz(t)) }
        func skin(_ t: Double) -> Hold { hold(bones, clamp(t * K - 0.5, 0, K - 1), smoothly: true) }
        /// Closer together toward the end.
        func T(_ i: Int) -> Double { let x = Double(i) / Double(rings); return x > 0.8 ? 0.8 + 0.2 * (1 - pow(1 - (x - 0.8) / 0.2, 1.5)) : x }
        if cut > 0 { // flat sides, each with corners of its own
            for k in 0..<cut {
                let a0 = ((Double(k) + shift) / Double(cut)) * 6.2832, a1 = ((Double(k + 1) + shift) / Double(cut)) * 6.2832, am = (a0 + a1) / 2
                for i in 0..<rings {
                    let t0 = T(i), t1 = T(i + 1), q = [at(t0, a0), at(t0, a1), at(t1, a0), at(t1, a1)]; var side = q[1] - q[0]; if length(side) < 1e-7 { side = q[3] - q[2] }
                    var n = normalize(cross(at(min(1, t0 + 0.12), am) - at(max(0, t0 - 0.12), am), side)); if n.x * sin(am) + n.z * cos(am) < 0 { n = -n }
                    let h0 = how(t0, am), h1 = how(t1, am), s0 = skin(t0), s1 = skin(t1)
                    quad(put(q[0], n, h0.0, h0.1, p, s0), put(q[1], n, h0.0, h0.1, p, s0), put(q[2], n, h1.0, h1.1, p, s1), put(q[3], n, h1.0, h1.1, p, s1))
                }
            }
            return
        }
        let first = UInt32(n), row = UInt32(around + 1), e = 0.012
        for i in 0...rings {
            let t = T(i), s = skin(t)
            for k in 0...around {
                let a = (Double(k) / Double(around)) * 6.2832; var n = cross(at(min(1, t + e), a) - at(max(0, t - e), a), at(t, a + 0.05) - at(t, a - 0.05)); if length(n) < 1e-12 { n = V3(0, i > 0 ? 1 : -1, 0) }
                n = normalize(n); if n.x * sin(a) + n.z * cos(a) < -0.02 { n = -n }; let h = how(t, a); put(at(t, a), n, h.0, h.1, p, s)
            }
        }
        for i in 0..<UInt32(rings) { for k in 0..<UInt32(around) { let a = first + i * row + k; quad(a, a + 1, a + row, a + row + 1) } }
    }

    /// One flat leaf with a point, that leaves the surface at p in direction d, broad across u.
    mutating func tuft(_ p: V3, _ d: V3, _ u: V3, len: Double, wide: Double, curl: Double, _ piece: Int, how: (Double) -> (Double, Double), skin: (V3) -> Hold) {
        let d = normalize(d), s = normalize(cross(d, u)), o = normalize(cross(s, d)), N = 5; var last: [UInt32] = []
        for i in 0...N {
            let t = Double(i) / Double(N), w = wide * 0.5 * pow(sin(.pi * min(1, 0.26 + t * 0.74)), 0.7), c = p + d * (len * t) - o * (curl * len * t * t), h = how(t), by = skin(c)
            let a = [-1.0, 0, 1].map { x in put(c + s * (w * x) + o * (x != 0 ? 0 : w * 0.32), normalize(o + s * (x * 0.35)), h.0, h.1, piece, by) }
            if !last.isEmpty { quad(last[0], last[1], a[0], a[1]); quad(last[1], last[2], a[1], a[2]) }; last = a
        }
    }

    mutating func ball(_ bone: Int, _ c: V3, _ r: V3, _ piece: Int, along: Double, around: Double = 0, flat: Bool = false) {
        let n = few ? 7 : 10, m = few ? 4 : 6, first = UInt32(self.n), row = UInt32(n + 1)
        for j in 0...m { let b = (Double(j) / Double(m)) * .pi; for i in 0...n { let a = (Double(i) / Double(n)) * 6.2832, d = V3(sin(b) * sin(a), cos(b), sin(b) * cos(a)); put(c + V3(d.x, flat ? max(d.y, -0.7) : d.y, d.z) * r, d, along, around, piece, [(bone, 1)]) } }
        for j in 0..<UInt32(m) { for i in 0..<UInt32(n) { let a = first + j * row + i; quad(a, a + row, a + 1, a + row + 1) } }
    }
}

extension Plan {
    /// Everything a body is made of. Numbers its bones: spine 0..N-1, head N, then legs, then parts.
    func build() -> (solid: Geo, clear: Geo) {
        var geo = Geo(few: detail < 1), clear = Geo(few: detail < 1), count = N + 1
        for i in legs.indices { legs[i].bones = Array(count..<(count + 4)); count += 4; if let p = legs[i].part { pool[p].bones = legs[i].bones } }
        for i in parts where pool[i].drawn { pool[i].bones = Array(count..<(count + pool[i].K)); count += pool[i].K }
        bones = count

        // Trunk, neck, head, snout and thighs.
        let total = len.reduce(0, +); var prims: [Volume] = [], gone = 0.0
        func curve(_ a: V3, _ b: V3, _ c: V3, _ d: V3, _ t: Double) -> V3 { let p: V3 = a * 2 - b * 5 + c * 4 - d, q: V3 = b * 3 - a - c * 3 + d; return (b * 2 + (c - a) * t + p * (t * t) + q * (t * t * t)) * 0.5 }
        func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ t: Double) -> Double { curve(V3(a, 0, 0), V3(b, 0, 0), V3(c, 0, 0), V3(d, 0, 0), t).x }
        for i in 0..<N {
            let p0 = rest.p[i], p1 = rest.p[i + 1], a0 = gone / total; gone += len[i]
            let M = long ? 2 : 3, a1 = gone / total, q0 = i > 0 ? rest.p[i - 1] : p0 * 2 - p1, q3 = i + 2 <= N ? rest.p[i + 2] : p1 * 2 - p0, r0 = r[max(0, i - 1)], r3 = r[min(N, i + 2)]
            for m in 0..<M {
                let s = Double(m) / Double(M), e = Double(m + 1) / Double(M)
                prims.append(Volume(from: curve(q0, p0, p1, q3, s), to: curve(q0, p0, p1, q3, e), curve(r0, r[i], r[i + 1], r3, s), curve(r0, r[i], r[i + 1], r3, e), k: R * 0.03, bone: i, at: mix(a0, a1, s), mix(a0, a1, e)))
            }
        }
        let big = one ? 1.02 : 1; prims.append(Volume(at: headC, V3(headR * big, headR * 0.93 * big, headR * 1.02 * big), k: headR * (one ? 0.7 : 0.35), bone: N, along: 1))
        if let s = snout {
            if s.hangs { mouthAt = V3(0, headC.y - s.long * 0.84, headC.z + headR * 0.34 + s.long * 0.54); prims.append(Volume(from: V3(0, headC.y + headR * 0.1, headC.z + headR * 0.36), to: mouthAt!, s.r0, s.r1, k: headR * 0.3, bone: N, at: 1, 1)) } else {
                let y = headC.y - headR * 0.26; mouthAt = V3(0, y - headR * 0.1 - s.long * 0.24, headC.z + headR * 0.78 - s.r1 * 0.3 + s.long); prims.append(Volume(from: V3(0, y, headC.z + headR * 0.45), to: mouthAt!, s.r0, s.r1, k: headR * 0.4, bone: N, at: 1, 1))
            }
        }
        for l in legs {
            let rr = l.rad
            if l.arch { prims.append(Volume(at: l.hip, V3(repeating: rr * 1.3), k: rr, bone: l.node, along: l.t)) } else { prims.append(Volume(from: l.hip, to: l.knee.p, rr * mix(1.75, 1.25, width), rr, k: rr * 1.1, bone: l.bones[0], at: l.t * 0.9, l.t * 0.9)) }
        }
        findFace(prims)

        let cell = max(min(R / 8.5, headR / 6.5), (R * 2 + total) / 150) * (detail < 1 ? 1.6 : 1)
        let guess = Int((turn(hue * 7.3 + pattern * 1.7) * 3).rounded(.down)), style = marking.map { Marks.line($0) } ?? (long ? Marks.bands : [Marks.saddle, Marks.bands, Marks.spots][min(2, guess)])
        let trunk = geo.begin(Piece(paint: paint.body, mark: paint.second, much: pattern, kind: style, what: 1.5))
        // Marks follow where a place lies along the spine and round it, and not which way the surface looks there. So they don't run where a leg begins.
        // Both ends reach out past the spine, to where the body ends.
        let rest = rest, len = len, r0 = r[0], r1 = one ? headR : r[N], all = total + r0 + r1, N = N
        func round(_ p: V3) -> (Double, Double) {
            var b = 1e9, u = 0.0, v = 0.0, a = 0.0
            for i in 0..<N { let T = rest.T[i], x = p - rest.p[i]; let t = min(max(dot(x, T), i > 0 ? 0 : -r0), i < N - 1 ? len[i] : len[i] + r1), q = x - T * t, d = dot(q, q).squareRoot(); if d < b - TIE { b = d; u = (a + t + r0) / all; v = dot(q, rest.D[i]) / (d == 0 ? 1 : d) }; a += len[i] }
            return (clamp(u), v)
        }
        skinOver(prims, cell: cell, soft: R * 0.32, put: { p, n, near in
            var w: Hold = [], at = 0.0, m = 0.0, head = 0.0
            for (i, x) in near {
                let q = prims[i]; if let k = w.firstIndex(where: { $0.bone == q.bone }) { w[k].much = max(w[k].much, x) } else { w.append((q.bone, x)) }
                let t = q.line && q.at1 != q.at0 ? mix(q.at0, q.at1, clamp(dot(q.d, p - q.a) / q.l2)) : q.at0; at += t * x; m += x; if q.bone == N { head += x }
            }
            w = w.largestFirst { MorrowBeasts.round($0.much / TIE) }; if style >= 8 { let q = round(p); return geo.put(p, n, q.0, q.1, trunk, w, head: head / m) }
            let i = min(N - 1, Int(((at / m) * Double(N)).rounded(.down))); return geo.put(p, n, at / m, dot(n, rest.D[i]), trunk, w, head: head / m)
        }, quad: { geo.quad($0, $1, $2, $3) })

        // On somebody who is one shape the skin stretches a long way when it rolls up. What grows on it goes with the skin right there, not with one bone.
        if one {
            for i in parts { let q = pool[i]; if q.drawn && !q.limb && !q.tail && q.host == nil && q.region == .back {
                var b = 1e9, k = 0; for n in 0..<geo.n { let o = geo.at[n] - q.at, d = dot(o, o); if d < b - TIE { b = d; k = n } }
                pool[i].skin = (0..<4).map { (Int(geo.bones[k][$0]), geo.weights[k][$0]) }.filter { $0.1 > 0.001 }; if !q.plate { pool[i].skinAt = geo.at[k] - geo.out[k] * min(R * 0.07, q.rad * 0.6) }
            } }
        }

        // The lower leg, from the knee down, and a foot.
        for (n, l) in legs.enumerated() {
            let k = l.knee, sock = clamp(0.42 + pattern), dark = l.part.map { pool[$0].paint } ?? (lightness < 0.6 && paint.second.c.x < paint.body.c.x ? paint.second : paint.ink), p = geo.begin(Piece(paint: paint.body, mark: dark, much: sock, kind: Marks.sock, what: 3 + Double(n))), rr = l.rad, b = l.bones
            func shin(_ bone: Int, _ len: Double, _ r0: Double, _ r1: Double, _ t0: Double, _ t1: Double) { geo.sweep([bone], len: len, rx: { mix(r0, r1, $0) }, rz: { mix(r0, r1, $0) }, rings: 5, around: 9, p) { t, _ in (mix(t0, t1, t), 0) } }
            func joint(_ bone: Int, _ r: Double, _ t: Double) { geo.ball(bone, .zero, V3(repeating: r), p, along: t) }
            if l.arch { joint(b[0], rr * 1.25, 0); shin(b[0], k.l1, rr * 1.1, rr * 0.85, 0, 0.4); joint(b[1], rr * 0.95, 0.4); shin(b[1], k.l2, rr * 0.85, rr * 0.42, 0.4, 1) } else {
                shin(b[1], k.l2, rr, rr * 0.66, 0.25, 0.66); joint(b[2], rr * 0.68, 0.66); shin(b[2], k.l3, rr * 0.66, rr * 0.6, 0.66, 1); geo.ball(b[3], V3(0, rr * 0.42, rr * 0.42), V3(rr * 0.88, rr * 0.5, rr * 1.3), p, along: 1, flat: true)
            }
        }
        // Not on whoever has its eyes up there: on the crown, or nowhere on its head itself.
        if age.shell, !eyes.contains(where: { $0.stalk && pool[$0.part].region == .crown }), eyes.isEmpty || eyes.contains(where: { !$0.stalk }) { wearShell(&geo) }
        // What has grown on it.
        for i in parts where pool[i].drawn { if pool[i].clearness > 0.35 { grow(&clear, pool[i], i) } else { grow(&geo, pool[i], i) } }
        return (geo, clear)
    }

    /// How far out the surface is, seen from the middle of the head: that is where eyes sit, however broad the body is there. On a long face they
    /// sit one pair below the other down its front, and look out from that.
    private func findFace(_ prims: [Volume]) {
        prims.withUnsafeBufferPointer { ps in
            let l = Array(0..<Int32(ps.count)); func far(_ p: V3) -> Double { blend(ps, l, p) }
            func out(_ from: V3, _ d: V3, _ s0: Double, _ steps: Int) -> Double { var s = s0; for _ in 0..<steps { let q = far(from + d * s); if q > -1e-4 { break }; s += max(-q * 0.7, headR * 0.004) }; return s }
            let hangs = snout?.hangs == true
            for i in eyes.indices where eyes[i].d != nil {
                var e = eyes[i]
                if hangs {
                    let q = pool[e.part], k = clamp((q.along - 0.3) * 1.15), a = V3(0, headR * 0.16, headR * 0.3), b = mouthAt! - headC, f = normalize(b - a); e.o = lerp(a, b, k * 0.72)
                    e.d = normalize(V3(sign(q.side) * (k > 0.3 ? 0.95 : 0.9), f.z, -f.y))
                }
                let c = headC + e.o, d = e.d!; e.out = out(c, d, headR * (hangs ? 0.05 : 0.3), 90); let p = c + d * e.out, h = headR * 0.12
                e.n = normalize(V3(far(p + V3(h, 0, 0)) - far(p - V3(h, 0, 0)), far(p + V3(0, h, 0)) - far(p - V3(0, h, 0)), far(p + V3(0, 0, h)) - far(p - V3(0, 0, h)))); eyes[i] = e
            }
            if one, let s = snout { let d = normalize(V3(0, -0.3, 1)), c = V3(0, headC.y, headC.z), at = c + d * out(c, d, headR * 0.3, 50); mouthAt = V3(0, at.y, at.z - s.r1 * 0.8) }
        }
    }

    /// On its first day it still wears a piece of the shell.
    private func wearShell(_ geo: inout Geo) {
        let n = 20, m = 5, r = headR * 1.14, color = paint.body.c.x > 0.8 ? paint.second : paint.cream, outside = geo.begin(Piece(paint: color, mark: paint.body, much: 0.5, kind: Marks.spots, what: 1)), inside = geo.begin(Piece(paint: color, mark: paint.body, much: 0, kind: Marks.spots, what: 1))
        for inner in [false, true] {
            let first = UInt32(geo.n), row = UInt32(n + 1)
            for j in 0...m { for i in 0...n {
                let a = (Double(i) / Double(n)) * 6.2832, tooth = (i % 4 < 2 ? 1 : -0.3) * (i % 2 == 1 ? 1 : 0.4), b = (Double(j) / Double(m)) * (0.98 + 0.2 * tooth), x = sin(b) * sin(a), y = cos(b), z = sin(b) * cos(a), k = r * (inner ? 0.97 : 1), s = inner ? -1.0 : 1, ty = y * 0.96 - z * 0.28, tz = z * 0.96 + y * 0.28
                geo.put(V3(headC.x + x * k, headC.y + headR * 0.12 + ty * k * 1.05, headC.z - headR * 0.3 + tz * k * 0.94), V3(x, ty, tz) * s, 0.5, 1, inner ? inside : outside, [(N, 1)])
            } }
            for j in 0..<UInt32(m) { for i in 0..<UInt32(n) { let a = first + j * row + i; geo.quad(a, a + row, a + 1, a + row + 1) } }
        }
    }

    private func grow(_ geo: inout Geo, _ q: Part, _ i: Int) {
        let len = q.len, rad = q.rad, f = q.flatness, h = q.hardness, sheet = q.sheet, thin = q.way == .spread ? mix(0.3, 0.035, smooth(0.1, 0.8, f)) : mix(1, 0.14, pow(f, 0.8)), what = q.limb ? 3 + Double(legs.count + parts.filter { pool[$0].limb }.firstIndex(of: i)!) : h
        func rx(_ t: Double) -> Double { q.profile(t) * rad }
        func rz(_ t: Double) -> Double { max(rx(t) * thin, sheet ? rad * 0.02 * max(0, 1 - t).squareRoot() : 0) }
        func piece(_ mark: Tones, _ much: Double, _ kind: Double) -> Int { geo.begin(Piece(paint: q.paint, mark: mark, much: much, kind: kind, glow: q.glow, clearness: q.clearness, what: what)) }
        func how(_ t: Double, _ a: Double) -> (Double, Double) { (t, sheet ? sin(a) : cos(a)) }
        if q.limb {
            let p = piece(q.mark.c.x < q.paint.c.x ? q.mark : paint.ink, clamp(0.3 + q.pattern), Marks.sock); geo.sweep(q.bones, len: len, rx: rx, rz: rx, rings: 14, around: 9, cut: h > 0.55 ? 5 : 0, p, how: how)
            geo.ball(q.bones[0], .zero, V3(repeating: rx(0) * 1.1), piece(q.mark, 0, Marks.none), along: 0); return
        }
        let plume = q.plume > 0.3 || (q.way == .cover && q.down > 0.3), plate = h > 0.5 && f > 0.35
        let kind = q.marking.map { Marks.line($0, sheet: sheet) } ?? (plume ? Marks.tip : plate ? Marks.rim : sheet ? Marks.ribs : q.pattern > 0.05 ? (h > 0.5 ? Marks.tip : Marks.bands) : Marks.none)
        let much = q.marking != nil ? q.pattern : plume ? clamp(0.2 + q.pattern * 0.6) : plate ? 0.2 + 0.4 * q.pattern : q.pattern, p = piece(q.mark, much, kind), rings = q.hat ? 9 : q.bend > 0.88 ? 44 : Int(clamp(round(6 + (len / rad) * 0.8 + q.bend * 10), 7, 24))
        geo.sweep(q.bones, len: len, rx: rx, rz: rz, rings: rings, around: q.hat ? 20 : sheet || rad > R * 0.3 ? 14 : 10, cut: plate ? 4 : h > 0.55 && !sheet ? 5 : 0, shift: plate ? 0 : 0.5, p, how: how)
        if plume && q.way != .spread { // its end frays in a few broad tufts. The rest of it is one shape.
            let K = Double(q.K), n = Int(clamp(round(5 + q.plume * 2), 5, 7)), L = min(rad * 1.5, len * 0.5), w = min(rad * 1.12, len * 0.5), t0 = 0.8, lift = 0.42
            for k in 0..<n {
                let a = (Double(k) / Double(n)) * 6.2832, x = sin(a), z = cos(a), long = L * (0.92 + 0.08 * Double((k * 7) % 3))
                geo.tuft(V3(x * rx(t0) * 0.78, t0 * len, z * rz(t0) * 0.78), V3(x * lift, 1, z * lift * (thin < 0.4 ? 0.3 : 1)), V3(x, 0.15, z), len: long, wide: w, curl: 0.06, p, how: { (min(1, t0 + ($0 * L) / len), z) }) { hold(q.bones, clamp(($0.y / len) * K - 0.5, 0, K - 1), smoothly: false) }
            }
        }
    }
}
