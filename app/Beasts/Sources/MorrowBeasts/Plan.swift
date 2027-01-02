// From a body as the game has it to a plan of somebody: how the spine runs, what it stands on, where everything sits, which way it points
// and which colors it gets. No geometry and no motion yet. Everything that decides whether a strange body comes out as a design or as a
// heap is in here and in Planner.swift. maker/plan.js, in the same order, so that the two can be read side by side.
import Foundation

let TAU = Double.pi * 2, RAD = Double.pi / 180

/// Where a part is, on the head or on the trunk.
enum Region: String, Sendable { case crown, brow, muzzle, back }
private let PLACES: Set<String> = ["underside", "brow", "muzzle", "crown", "back"]
/// From this length on, what sits on the underside is a leg (Reading_Footholds).
let LEG = 0.22
/// How far a leg reaches, for how large somebody is, and along the trunk of what share of it a leg sits.
func legReach(_ l: Double) -> Double { 0.12 + 1.2 * l + 1.7 * l * l }
func legAt(_ along: Double) -> Double { mix(0.05, 0.95, along) }

/// W the way it goes, U its upper side, X its other side.
struct Frame: Sendable {
    let W: V3, U: V3, X: V3
    init(_ w: V3, _ u: V3) { W = normalize(w); U = normalize(u - W * dot(u, W)); X = cross(U, W) }
    /// Lean away from W by `leaning`, to the side `turned`.
    func child(_ leaning: Double, _ turned: Double) -> Frame {
        let l = leaning * .pi, t = turned * TAU, d = U * cos(t) + X * sin(t)
        return Frame(W * cos(l) + d * sin(l), W * -sin(l) + d * cos(l))
    }
    /// Turned round the way it goes: which side of it is up.
    func roll(_ k: Double) -> Frame { k == 0 ? self : Frame(W, U * cos(k * TAU) + X * sin(k * TAU)) }
    var mirror: Frame { Frame(V3(-W.x, W.y, W.z), V3(-U.x, U.y, U.z)) }
}

/// Points, the way from each to the next, which goes to the head, and the side of each piece that is the back.
typealias Spine = (p: [V3], T: [V3], D: [V3])
/// The spine: how steep `e` and how far aside `y` each piece goes, from an anchor.
func run(_ e: [Double], _ y: [Double], _ len: [Double], anchor: Double, at: V3) -> Spine {
    let n = e.count; var p = [V3.zero], T: [V3] = [], D: [V3] = []; p.reserveCapacity(n + 1); T.reserveCapacity(n); D.reserveCapacity(n)
    for i in 0..<n { let ce = cos(e[i]), se = sin(e[i]), cy = cos(y[i]), sy = sin(y[i]); T.append(V3(sy * ce, se, cy * ce)); D.append(V3(-sy * se, ce, -cy * se)); p.append(p[i] + T[i] * len[i]) }
    let a = Int(anchor.rounded(.down)), c = lerp(p[a], p[min(n, a + 1)], anchor - Double(a)); for i in p.indices { p[i] = p[i] - c + at }
    return (p, T, D)
}

/// Where a leg's knee is, and how long its three bones are. One that goes up and over has no hock.
struct Knee: Sendable { var p = V3.zero, l1 = 0.0, l2 = 0.0, l3 = 0.0, hock: V3? }

struct Leg: Sendable {
    /// 1 its left, -1 its right, 0 in the middle; which pair, counted from behind, and of how many.
    var s = 0.0, i = 0, pairs = 1, front = false
    /// On which piece of the spine, and how far along the trunk.
    var node = 0, t = 0.0, hip = V3.zero, foot = V3.zero, l = 0.0, rad = 0.0, tilt = 0.0
    /// It goes up and over like a centipede's, and isn't a post.
    var arch = false, bent = 0.0
    /// Which part of the body it is, if the body says so, and which of `pool`.
    var kind: Int?, part: Int?
    var knee = Knee(), bones: [Int] = []

    /// At rest.
    func bend() -> Knee {
        let f = foot, h = hip
        if arch { let out = abs(f.x - h.x) + 1e-3, k = V3(mix(h.x, f.x, 0.55), h.y + out * 0.28, h.z); return Knee(p: k, l1: length(k - h), l2: length(k - V3(f.x, 0, f.z)) * 1.02) }
        let l3 = l * mix(0.27, 0.2, clamp((rad / l) * 2)), hock = V3(f.x, cos(tilt) * l3, f.z - sin(tilt) * l3), d = length(h - hock) * (kind != nil ? 1.02 + 0.07 * bent : 1.045), half = d * 0.5
        var dir = hock - h; let dd = length(dir); dir /= dd
        let x = (dd * dd) / (2 * dd), y = max(0, half * half - x * x).squareRoot(), pole = V3(s * 0.12, 0, front ? -1 : 1), per = normalize(pole - dir * dot(pole, dir))
        return Knee(p: h + dir * x + per * y, l1: half, l2: half, l3: l3, hock: hock)
    }
}

/// One thing that has grown on somebody.
struct Part: Sendable {
    private let byAddress = ByAddress()
    /// `kind` is which part of the body it is: both of a mirrored one are of one kind.
    var id = "", kind = 0, side = 0.0, region = Region.back, under = false
    /// What it grows on, in `pool`, how far along that, and how many there are below it.
    var host: Int?, hostAt = 0.0, depth = 0
    // What the body says.
    var along = 0.5, around = 0.0, leaning = 0.5, turned = 0.0, rolled = 0.0, way: Body.Way?
    var length = 0.0, width = 0.1, flatness = 0.0, joining = 0.0, bend = 0.0, hardness = 0.0, opening = 0.0, seeing = 0.0, down = 0.0, pattern = 0.0, glow = 0.0, clearness = 0.0
    var hue: Double?, lightness: Double?, marking: Double?, markHue: Double?, pupil: Double?, white: Double?, hasStarts = false
    // What comes of it.
    var len = 0.0, rad = 0.0, plume = 0.0, limb = false, hero = false, hat = false, plate = false, tail = false, drawn = true
    /// Of a leg that things grow on: how thick it is.
    var legRad: Double?
    var node: Int?, at = V3.zero, F = Frame(AHEAD, UP), onHead: V3?
    /// The line it grows along: K pieces, how far each turns, how much all of it sags, the points and the frame of each piece.
    var K = 0, turns: [Double] = [], hang = 0.0, pts: [V3] = [], Fs: [Frame] = []
    var paint = Tones(INK), mark = Tones(INK), iris: Tones?
    var bones: [Int] = []
    /// On somebody who is one shape: the skin it goes with, and where on it.
    var skin: [(bone: Int, much: Double)] = [], skinAt: V3?

    init(_ p: Body.Part, kind: Int) {
        id = p.id; self.kind = kind; along = p.along; around = p.around; leaning = p.leaning; turned = p.turned; rolled = p.rolled; way = p.way; hasStarts = !p.starts.isEmpty
        let l = p.levels; length = l[.length] ?? 0; width = l[.width] ?? 0.1; flatness = l[.flatness] ?? 0; joining = l[.joining] ?? 0; bend = l[.bend] ?? 0; hardness = l[.hardness] ?? 0; opening = l[.opening] ?? 0
        seeing = l[.seeing] ?? 0; down = l[.down] ?? 0; pattern = l[.pattern] ?? 0; glow = l[.glow] ?? 0; clearness = l[.clearness] ?? 0
        hue = l[.hue]; lightness = l[.lightness]; marking = l[.marking]; markHue = l[.markHue]; pupil = l[.pupil]; white = l[.white]
    }
    var sheet: Bool { flatness > 0.55 || way == .spread }
    func curve(_ t: Double) -> (p: V3, F: Frame) { let x = clamp(t * Double(K), 0, Double(K) - 1e-4), i = Int(x); return (lerp(pts[i], pts[i + 1], x - Double(i)), Fs[i]) }
    func broad(_ t: Double) -> Double { if let legRad { legRad * mix(1, 0.66, t) } else { profile(t) * rad } }

    /// How broad it is along its length, 0..1. This is where Stretch, Spread and Cover become three kinds of shape.
    func profile(_ t: Double) -> Double {
        let tip = max(0, 1 - t)
        if hat { return max(0, 1 - pow(t * 0.995, 2.4)).squareRoot() }
        if bend > 0.88 && way != .spread && !limb { return mix(1, 0.3, t) * min(1, tip * 12).squareRoot() }
        if limb { let k = (t - 0.42) / 0.07; return mix(1, 0.34, smooth(0, 0.85, t)) * (1 + 0.25 * exp(-(k * k))) }
        if way == .spread { return mix(0.24, 1, pow(smooth(0, 0.62, t), 0.9)) * max(0, 1 - pow(smooth(0.66, 1.02, t), 1.6)).squareRoot() }
        if way == .cover { let k = smooth(0.6, 1.0, t); return mix(0.5, 1, smooth(0, 0.55, t)) * max(0, 1 - k * k * 0.96).squareRoot() }
        if hardness > 0.5 && flatness > 0.35 { return mix(0.62, 1, smooth(0, 0.4, t)) * max(0, 1 - pow(t, 3.2)).squareRoot() }
        let soft = mix(tip.squareRoot(), 1, 0.25) * min(1, tip * 9).squareRoot(), horn = (hardness > 0.5 ? pow(tip, 0.62) : soft) * (1 + 0.25 * exp(-t * 14))
        let leaf = mix(0.42, 1, sin(.pi * min(1, 0.12 + t * 0.72))) * min(1, tip * 3.4).squareRoot(), k = smooth(0.7, 1.03, t), fluff = mix(0.2, 1, smooth(0.02, 0.62, t)) * max(0, 1 - k * k).squareRoot()
        return mix(mix(horn, leaf, smooth(0.35, 0.8, flatness) * (1 - hardness)), fluff, plume)
    }
}

struct Eye: Sendable {
    /// Which of `pool` it is, its radius, and whether it sits at the end of something.
    var part: Int, r: Double, stalk: Bool
    /// From the middle of the head: which way, how far to the surface, which way that looks, and on a long face how far down it.
    var d: V3?, out = 0.0, n = V3.zero, o = V3.zero
}

private func mean(_ l: [Double]) -> Double { l.reduce(0, +) / Double(max(1, l.count)) }
/// Along the trunk, none closer to the next than `gap`.
private func spaced(_ t: [Double], _ gap: Double) -> [Double] {
    var o = t
    for _ in 0..<30 {
        for i in o.indices.dropFirst() { let d = gap - (o[i] - o[i - 1]); if d > 0 { o[i - 1] -= d / 2; o[i] += d / 2 } }
        for i in o.indices { o[i] = clamp(o[i], 0.06, 0.94) }
    }
    return o
}

/// How somebody is built. A class, for it is large: whoever holds somebody holds this, and threads beside the main one have 512 KB for all they do. Only
/// `Grown` changes anything of it, as long as it makes its meshes and nobody else knows it yet.
final class Plan: @unchecked Sendable {
    /// What sits fast on its head and reaches out of that (Solid.swift).
    var knobs: [(at: V3, r: Double)] = []
    enum Kind: String, Sendable { case walk, glide, slither }
    struct Snout: Sendable { var hangs = false, long = 0.0, r0 = 0.0, r1 = 0.0 }
    struct Paint: Sendable { var body: Tones, second: Tones, bare: Tones, ink: Tones, cream: Tones, lock: Tones }
    struct Mouth: Sendable { var w: Double, open: Double, width: Double }

    let data: Body, age: Age
    // The body itself.
    let length: Double, width: Double, bend: Double, leaning: Double, hue: Double, lightness: Double, pattern: Double, marking: Double?
    let size: Double, coat: Double
    /// Its scale, the radius and the length of its trunk, and how many times longer than broad it is.
    let S: Double, R: Double, L: Double, a: Double, kind: Kind
    /// It moves as a snake or a centipede does; it lies low; it has no leg; it can glide; it stands on parts of it; it has no neck; its legs are data.
    let long: Bool, low: Bool, legless: Bool, flies: Bool, onLimbs: Bool, one: Bool, told: Bool, own: Int
    /// The trunk has NT pieces and the neck NN.
    let N: Int, NT: Int, NN: Int
    let e: [Double], len: [Double], r: [Double], H: Double, anchor: Double, rest: Spine
    var legs: [Leg]
    let headR: Double, headC: V3, snout: Snout?
    /// All there is to grow on: first its legs, then its parts.
    var pool: [Part]
    let legCount: Int
    var eyes: [Eye]
    let mouth: Mouth?
    var mouthAt: V3?
    let paint: Paint, heavy: Double, tall: Double
    // What doesn't change as it grows.
    let legIds: Set<String>, limbIds: Set<String>, onward: [String: [String]], drawnIds: Set<String>
    /// For company: 0.5 is a third of the triangles.
    var detail = 1.0
    var bones = 0

    var parts: Range<Int> { legCount..<pool.count }
    var legParts: Range<Int> { 0..<legCount }

    /// `ref` is the plan of who it is when grown: what it stands on and its colors are that one's.
    init(_ data: Body, age: Age = Age(), ref K: Plan? = nil) {
        let y = age.young, size = data.size, coat = data.coat, list = data.parts, lean = data.leaning
        let bl = data.levels[.length] ?? 0.4, bw = data.levels[.width] ?? 0.5, bb = data.levels[.bend] ?? 0.1, hue = data.levels[.hue] ?? 0.5, light = data.levels[.lightness] ?? 0.5
        func v(_ p: Body.Part, _ c: Body.Channel) -> Double { p.levels[c] ?? (c == .width ? 0.1 : 0) }
        var by: [String: Int] = [:]; for (i, p) in list.enumerated() { by[p.id] = i }
        /// On which region the line of parts begins that this one is in.
        func root(_ i: Int) -> String? { var p = list[i]; for _ in 0..<40 { if PLACES.contains(p.on) { return p.on }; guard let n = by[p.on] else { return nil }; p = list[n] }; return nil }

        let S = 0.25 * exp(1.9 * size) * (1 - 0.24 * y), a = clamp(exp(2.5 * bl - 1.3 * bw + 0.25), K?.long == true ? 3.5 : 0.85, K?.long == false ? 4.3 : 11)
        // Whoever stands upright would be a bottle at first, for a newborn's trunk is as long as two heads however it stands. So it begins shorter, and mostly head.
        let squat = K == nil ? 0 : y * smooth(0.75, 0.45, lean), R = S * cbrt(0.2 / a) * (1 - (K?.long == true ? 0 : 0.2) * squat), L = 2 * R * a * (1 - 0.45 * squat)
        let sheets = list.filter { $0.on == "back" && $0.way == .spread }, flat = clamp(sheets.reduce(0) { $0 + v($1, .length) * v($1, .width) * v($1, .flatness) * ($1.mirrored ? 2 : 1) } / 0.62)

        // What it could stand on, if parts of it reach down: a stretched part on the lower half of its trunk.
        let told = list.indices.contains { root($0) == "underside" }
        let legs0: [Int] = !told ? [] : list.indices.filter { i in if let K { K.legIds.contains(list[i].id) } else { list[i].on == "underside" && v(list[i], .length) >= LEG } }
        func arched(_ i: Int) -> Bool { if let K { K.limbIds.contains(list[i].id) } else { list[i].leaning >= 0.25 || v(list[i], .hardness) >= 0.5 } }
        let posts = legs0.filter { !arched($0) }.smallestFirst { list[$0].along }
        // A part at the very end of a leg goes on from it: the leg is longer by that, and it isn't drawn as something of its own.
        var onward = K?.onward ?? [:]
        if told && K == nil {
            for i in legs0 {
                var l: [String] = [], q = list[i]
                while l.count < 3, let c = list.first(where: { $0.on == q.id && $0.along >= 0.9 && v($0, .length) >= LEG && v($0, .seeing) < 0.3 && v($0, .flatness) < 0.5 && v($0, .down) < 0.4 }) { q = c; l.append(c.id) }
                if !l.isEmpty { onward[list[i].id] = l }
            }
        }
        func more(_ i: Int) -> Double { (onward[list[i].id] ?? []).reduce(0) { $0 + 0.7 * legReach(by[$1].map { v(list[$0], .length) } ?? 0) } }
        let limbs: [Int] = told ? legs0.filter(arched) : list.indices.filter { i in
            let p = list[i]; if let K { return K.limbIds.contains(p.id) }
            return p.on == "back" && p.way != .cover && p.way != .spread && v(p, .seeing) < 0.3 && v(p, .length) > 0.3 && v(p, .flatness) < 0.6 && abs(aside(p.around)) >= 0.2
        }
        let feet = limbs.reduce(0) { $0 + (list[$1].mirrored ? 2 : 1) }, onLimbs = told ? feet > 0 && posts.isEmpty : feet >= 2
        let slender = clamp(1.02 - bw * 1.15 + (bl - 0.4) * 0.3), neckLong = data.levels[.neck].map { 3 * S * pow($0, 1.5) } ?? 1.8 * S * clamp(1.1 * bl - 0.55 * bw - 0.03)
        let long = K?.long ?? (a > 4.4 || (a > 3.4 && bb > 0.55)), legless = K?.legless ?? (told ? legs0.isEmpty : !onLimbs && bb > 0.42 && a > 3.2), flies = K.map { $0.flies && y < 0.5 } ?? (flat > 0.62 && size < 0.95)
        let guessed = onLimbs || legless ? 0 : long ? 2 * Int(clamp(MorrowBeasts.round(a * 0.75), 3, 7)) : lean < 0.45 ? 2 : 4, own = told ? posts.reduce(0) { $0 + (list[$1].mirrored ? 2 : 1) } : K?.own ?? guessed

        // The spine. Trunk from the rump to the shoulders, then a neck, then a head that looks ahead.
        let NT = long ? Int(clamp(MorrowBeasts.round(a * 1.7), 9, 16)) : 5, neck = long ? min(neckLong, R * 3) : neckLong, NN = neck > R * 0.35 ? (neck > R * 1.6 ? 3 : 2) : 1, N = NT + NN, nt = Double(NT)
        var e: [Double] = [], len: [Double] = [], up = (1 - lean) * 86 * RAD
        let low = long && lean > 0.3 || (legless && (!told || long || (a > 1.9 && lean > 0.45) || (a > 3.2 && bb > 0.42))), rise = legless ? 62 * RAD : 34 * RAD
        let lens = posts.map { S * (legReach(v(list[$0], .length)) + more($0)) }, ats = spaced(posts.map { legAt(list[$0].along) }, clamp((R * 0.75) / L, 0, 0.8 / Double(max(1, posts.count))))
        // On legs at both ends it leans as they let it: as far as the front ones reach, and toward the shorter ones. On a pair at one end it stands
        // up over them, or its rump stays on the ground.
        if !posts.isEmpty && !long {
            let a0 = ats[0], a1 = ats[ats.count - 1], far = (a1 - a0) * L, mid = (a0 + a1) / 2
            if a1 - a0 > 0.25 {
                let hind = mean(lens.indices.filter { ats[$0] < mid }.map { lens[$0] }), fore = mean(lens.indices.filter { ats[$0] >= mid }.map { lens[$0] })
                let most = asin(clamp((fore * 1.25 - hind * 0.85) / far, -0.5, 0.7)), even = asin(clamp((fore - hind) / far, -0.45, 0.45)); up = min(up + even * lean, max(most, 0.02))
            } else if lean >= 0.45 && a1 < 0.45 { up = max(up, (0.5 - a1) * 1.5) }
        }
        let steep = up
        for i in 0..<NT { let t = (Double(i) + 0.5) / nt; len.append(L / nt); e.append(low ? rise * smooth(legless ? 0.72 : 0.78, 1, t) : steep + (0.5 - t) * (bb * 2.3 + 0.24 * lean)) }
        let stout = clamp((bw - 0.45) * 2.4), eN = low ? rise * 1.05 : max(steep * (1 - bb * 0.75), mix(62, 8, stout) * RAD * (1 - bb * 0.9)), e0 = e[NT - 1]
        for i in 0..<NN { len.append(max(neck, R * 0.3) / Double(NN)); e.append(mix(e0, eN, Double(i + 1) / Double(NN))) }
        let mouths = list.filter { $0.on == "muzzle" && v($0, .opening) >= 0.12 && v($0, .hardness) < 0.5 }.largestFirst { v($0, .width) }
        let longFace = mouths.first.map { v($0, .length) > 0.22 && v($0, .width) > 0.5 && (coat > 0.42 || light < 0.42) } ?? false // broad and deep: a face that hangs down
        let usual = S * mix(0.47, 0.285, smooth(0, 1, size)) * mix(0.86, 1.12, bw) * (1 + 0.28 * smooth(0.6, 1, coat) * smooth(0.6, 0.2, lean)) * (1 + 0.62 * y), headR = data.levels[.head].map { S * 0.38 * pow(2, 1.6 * $0 - 0.8) } ?? usual
        let one = K?.one ?? (neck < R * 0.5 && a < 1.7) // without a neck, body and head are one shape
        func round(_ t: Double) -> Double {
            if low { return R * (legless ? mix(0.1, 1, smooth(0, 0.42, t)) * mix(1, 0.78, smooth(0.7, 1, t)) : mix(0.55, 1, smooth(0, 0.22, t)) * mix(1, 0.82, smooth(0.8, 1, t))) }
            if steep > 0.9 { return R * mix(1.14, 0.8, smooth(0.15, 1, t)) }
            return R * (0.95 - mix(0.17, -0.12, bw) * sin(.pi * smooth(0.05, 0.85, t)) + 0.13 * smooth(0.55, 0.9, t))
        }
        var r = (0...N).map { i in i <= NT ? round(Double(i) / nt) : mix(round(1) * 0.86, min(headR * 0.74, round(1) * 0.9), Double(i - NT) / Double(NN)) }; if one { r[N] = max(r[N], headR * 0.9) }

        // What it stands on.
        let legLen = S * mix(one ? 0.5 : 0.88, 1.95, pow(slender, 1.1)) * (1 - 0.48 * y), thick = R * mix(0.2, 0.48, bw) * (1 + 0.5 * y); var H: Double, anchor: Double
        if onLimbs {
            let n = Double(limbs.count), l = limbs.reduce(0) { $0 + reach(list[$1], S).len + S * more($1) } / n
            H = max(l * (feet > 2 ? mix(0.36, 0.6, clamp(v(list[limbs[0]], .hardness))) : 0.9), R * 1.02); anchor = limbs.reduce(0) { $0 + (told ? legAt(list[$1].along) : mix(0.06, 0.8, list[$1].along)) } / n * nt
        } else if told && own > 0 {
            let l = mean(lens) * 0.94, much = smooth(0.08, LEG, mean(posts.map { v(list[$0], .length) })); H = long ? max(l * 0.55, R * mix(1.02, 1.35, much)) : max(l, R * mix(1, 1.12, much)); anchor = mean(ats) * nt
        } else if own == 0 { H = R; anchor = nt * (told && !low ? 0.1 : 0.55) } else { H = long ? max(legLen * 0.42, R * 1.35) : max(legLen * 0.94, R * 1.12); anchor = own == 2 ? nt * mix(0.12, 0.36, lean / 0.45) : nt * 0.5 }
        let straight = e.map { _ in 0.0 }; var rest = run(e, straight, len, anchor: anchor, at: V3(0, H, 0)); if low { let d = H - rest.p[0].y; for i in rest.p.indices { rest.p[i].y += d } }
        // Without a leg it rests on whatever of it is lowest. With legs in front only, its rump does.
        func lowest(_ s: Spine) -> Double { (0...NT).map { s.p[$0].y - r[$0] }.min()! }
        if told && !low && !long {
            if legless { let d = -lowest(rest); H += d; for i in rest.p.indices { rest.p[i].y += d } } else if own > 0 && ats[0] > 0.6 && lean >= 0.45 {
                var k = 0; while k < 24 && lowest(rest) > R * 0.04 { for i in e.indices { e[i] += 0.05 }; rest = run(e, straight, len, anchor: anchor, at: V3(0, H, 0)); k += 1 }
            }
        }
        var legs: [Leg] = []; let spine = rest
        /// Which piece of the trunk, where on it, and how thick it is there.
        func trunk(_ t: Double) -> (node: Int, c: V3, rr: Double) { let k = min(NT - 1, Int((t * nt).rounded(.down))); return (k, lerp(spine.p[k], spine.p[k + 1], t * nt - Double(k)), round(t)) }
        if told && own > 0 {
            let pairs = posts.count, many = clamp(6 / Double(own), 0.55, 1)
            for (i, n) in posts.enumerated() {
                let p = list[n], t = ats[i], (k, c, rr) = trunk(t), rad = R * mix(0.16, 0.62, v(p, .width)) * (1 + 0.5 * y) * many, out = sin(p.around * TAU), wider = long ? 1.75 : own <= 2 ? 1.05 : 1.12
                for s in p.mirrored ? [-1.0, 1] : [0] {
                    let wide = (long ? 0.7 : 0.56) * (s != 0 ? s * mix(0.55, 1.1, clamp(abs(out))) : out * 0.8), hip = V3(rr * wide, c.y - rr * (long ? 0.35 : 0.22), c.z), l = max(hip.y, rad), back = pairs > 1 ? (t - 0.5) * 0.06 : -0.02
                    legs.append(Leg(s: s, i: i, pairs: pairs, front: t > 0.5 && pairs > 1, node: k, t: t, hip: hip, foot: V3(hip.x * wider, 0, hip.z + back * l), l: l, rad: long ? rad * 0.62 : rad, tilt: long ? 0 : mix(0.02, 0.82, v(p, .bend)), arch: long, bent: v(p, .bend), kind: n))
                }
            }
        } else if own > 0 {
            let pairs = own / 2, wider = long ? 1.75 : own == 2 ? 1.05 : 1.12
            for i in 0..<pairs {
                let t = own == 2 ? anchor / nt : own == 4 ? (i > 0 ? 0.86 : 0.14) : mix(0.08, 0.84, Double(i) / Double(pairs - 1)), (n, c, rr) = trunk(t), front = i == pairs - 1 && own == 4
                for s in [-1.0, 1] {
                    let wide = long ? 0.7 : own == 2 ? 0.52 : 0.56, hip = V3(s * rr * wide, c.y - rr * (long ? 0.35 : 0.22), c.z), l = max(hip.y, thick)
                    legs.append(Leg(s: s, i: i, pairs: pairs, front: front, node: n, t: t, hip: hip, foot: V3(hip.x * wider, 0, hip.z + (front ? 0.02 : -0.02) * l), l: l, rad: long ? thick * 0.62 : thick, tilt: long ? 0 : front || own == 2 ? 0.12 : 0.34, arch: long))
                }
            }
        }
        for i in legs.indices { legs[i].knee = legs[i].bend() }

        // The parts, first as places and directions, then composed, then in their colors.
        var headC = rest.p[N] + rest.T[N - 1] * (headR * (one ? 0.15 : 0.5)); if one { headC.z += max(0, r[N] - headR) * 0.55 }
        let snout: Snout? = mouths.first.map { m in
            let ml = v(m, .length), mw = v(m, .width)
            return longFace ? Snout(hangs: true, long: headR * (0.55 + 1.5 * ml), r0: headR * (0.52 + 0.24 * mw), r1: headR * (0.34 + 0.24 * mw)) : Snout(long: headR * (0.12 + 2.6 * ml), r0: headR * (0.42 + 0.3 * mw), r1: headR * (0.2 + 0.45 * mw))
        }
        var maker = Planner(S: S, R: R, headR: headR, headC: headC, NT: NT, one: one, rest: rest, r: r), done: [String: [Int]?] = [:]
        if legs.contains(where: { $0.kind != nil }) {
            for n in posts {
                var out: [Int] = []
                for s in list[n].mirrored ? [1.0, -1] : [0] {
                    let i = legs.firstIndex { $0.kind == n && $0.s == s }!; legs[i].part = maker.P.count; out.append(maker.P.count); maker.P.append(Part(list[n], kind: n, as: legs[i]))
                }
                done[list[n].id] = .some(out); for id in onward[list[n].id] ?? [] { done[id] = .some(out) }
            }
        }
        let legCount = maker.P.count
        func add(_ n: Int) -> [Int]? {
            let p = list[n]; if let d = done[p.id] { return d }
            done[p.id] = .some(nil); var host: [Int]?
            if !PLACES.contains(p.on) { guard let h = by[p.on], let on = add(h) else { return nil }; host = on }
            var m = reach(p, S), depth = 0
            if let first = host?[0] { let h = maker.P[first]; depth = h.depth + 1; let k = pow(0.8, Double(depth)); m.len = min(m.len * k, max(h.len * 1.3, m.len * k * 0.6)); m.rad = min(m.rad * k, max(h.rad * 1.5, m.rad * k * 0.5)) }
            var out: [Int] = []; let limb = (told || onLimbs) && limbs.contains(n)
            for s in p.mirrored || (host?.count ?? 0) > 1 ? [1.0, -1] : [0] {
                var q = Part(p, kind: n); q.side = s; q.len = m.len + (limb ? S * more(n) : 0); q.rad = m.rad; q.plume = m.plume; q.depth = depth; q.limb = limb
                if let host { q.host = host[s < 0 && host.count > 1 ? 1 : 0]; q.region = maker.P[host[0]].region } else { q.under = p.on == "underside"; q.region = Region(rawValue: p.on) ?? .back }
                out.append(maker.P.count); maker.P.append(q)
            }
            done[p.id] = .some(out); if told { for id in onward[p.id] ?? [] { done[id] = .some(out) } }
            return out
        }
        for n in list.indices { _ = add(n) }
        let all = legCount..<maker.P.count; maker.compose(all); maker.hats(all); for i in all { maker.place(i) }
        // An eye that grows on an eye sits beside it on the head.
        for i in all {
            let q = maker.P[i]; guard q.seeing >= 0.3, q.length <= 0.28, let n = q.host else { continue }
            let h = maker.P[n]; if h.seeing >= 0.3 && h.length <= 0.28 && h.region != .back { var d = normalize(q.at - headC); d.z = max(d.z, 0.25); maker.P[i].onHead = d; maker.P[i].region = .brow; maker.P[i].host = nil }
        }

        // Eyes are whatever sees. Of eyes that grow one on another only the last one looks: the others are its stalk. And among many the tiny ones aren't drawn.
        let sees = all.filter { maker.P[$0].seeing >= 0.3 }, ends = sees.filter { i in !maker.P[i].limb && !(maker.P[i].length > 0.28 && sees.contains { maker.P[$0].host == i && maker.P[$0].length > 0.28 }) }
        var eyes = ends.map { i in
            let q = maker.P[i], big = headR * (0.1 + 0.52 * q.width) * (0.6 + 0.4 * q.seeing) * (q.length > 0.28 ? 1.25 : q.region == .brow || q.region == .muzzle ? 1 : 0.8)
            return Eye(part: i, r: (q.hasStarts ? 1 : 1 + 0.22 * y) * max(headR * 0.09, big), stalk: q.length > 0.28 || q.host != nil || q.region == .back || q.region == .crown)
        }
        if y > 0 { for x in eyes where !x.stalk { var d = maker.P[x.part].onHead!; d.y -= 0.3 * y; d.z += 0.12 * y; maker.P[x.part].onHead = normalize(d) } }
        if eyes.count > 7 { let was = eyes, l = was.indices.largestFirst { was[$0].r }, most = was[l[0]].r; eyes = was.indices.filter { was[$0].r > most * 0.3 && l.firstIndex(of: $0)! < 10 }.map { was[$0] } }
        maker.spread(&eyes)
        let mouthP = all.filter { let q = maker.P[$0]; return q.region == .muzzle && q.host == nil && q.opening >= 0.12 && q.hardness < 0.5 }.largestFirst { maker.P[$0].width }.first
        for i in all {
            let q = maker.P[i], painted = q.seeing >= 0.3 && q.length <= 0.28 && !eyes.contains { $0.part == i && $0.stalk }, tiny = q.length < 0.09 && (q.width < 0.2 || q.under), lip = q.region == .muzzle && q.hardness < 0.5 && q.length < 0.2
            maker.P[i].drawn = q.limb || !(painted || i == mouthP || tiny || lip)
        }
        maker.sort(all)
        for x in eyes where x.stalk { maker.P[x.part].drawn = true } // whatever an eye sits on is there
        if let K { let has = Set(eyes.filter(\.stalk).map(\.part)); for i in all { maker.P[i].drawn = K.drawnIds.contains(maker.P[i].id) || has.contains(i) } }
        // What grows on something that is only painted, such as a mouth, sits on what that sits on.
        for i in all { while let h = maker.P[i].host, !maker.P[h].drawn { maker.P[i].node = maker.P[h].node; maker.P[i].tail = false; maker.P[i].host = maker.P[h].host } }
        maker.clearFace(all)

        // Colors: the body's own, then as few others as there can be.
        let skin = tint(hue, light); var want: [(c: Lab, much: Double)] = [(skin, 6 * R * L)], whose: [Int?] = [nil]
        func color(_ q: Part) -> Lab { tint(q.hue ?? hue, q.lightness ?? light) }
        for i in 0..<legCount { let q = maker.P[i]; if q.lightness != nil && apart(color(q), INK) >= 0.17 { want.append((color(q), q.len * q.rad * 0.5)); whose.append(i) } }
        for i in all { let q = maker.P[i]; if q.drawn { want.append((q.hardness > 0.5 && q.hue == nil ? CREAM : q.hue == nil && q.lightness == nil ? skin : color(q), q.len * q.rad * (q.side != 0 ? 0.5 : 1))); whose.append(i) } }
        let few = settle(want), is0 = few.each[0], body = Tones(is0), others = few.all.filter { $0 != is0 }, ink = Tones(INK)
        func other() -> Lab {
            let far = others.filter { apart($0, is0) > 0.2 }
            if let h = data.levels[.markHue] { let mine = mark(on: is0, light: light, hue: h); return far.first { apart($0, mine) < 0.15 } ?? mine }
            return far.first ?? (is0.x < 0.4 ? tint(hue + 0.08, 0.7) : is0.x > 0.84 ? INK : tint(hue + 0.05, 0.93))
        }
        let second = Tones(other())
        for i in maker.P.indices { maker.P[i].paint = i < legCount ? ink : body; maker.P[i].mark = body }
        for (k, i) in whose.enumerated() { if let i { maker.P[i].paint = Tones(few.each[k]) } }
        for i in all {
            let q = maker.P[i], c = q.paint.c
            if let h = q.markHue { maker.P[i].mark = Tones(mark(on: c, light: q.lightness ?? light, hue: h)) } else if q.plate { maker.P[i].mark = Tones(Lab(c.x + (c.x < 0.6 ? 0.2 : -0.18), c.y * 0.9, c.z * 0.9)) } else { maker.P[i].mark = apart(c, body.c) > 0.14 && !(c.x > 0.8 && body.c.x > 0.8) ? body : second }
        }
        for x in eyes { let q = maker.P[x.part]; maker.P[x.part].iris = Tones(tint(q.hue ?? 0.2, mix(0.17, 0.86, q.lightness ?? 0.2))) }
        let bare = Tones(is0.x > 0.86 ? is0 : tint(hue + 0.02, clamp(light + 0.55, 0.84, 0.94)))
        // Nobody changes color while growing.
        if let K {
            var was: [String: Part] = [:]; for i in [K.parts, K.legParts].joined() where was[K.pool[i].id] == nil { was[K.pool[i].id] = K.pool[i] }
            for i in maker.P.indices { if let k = was[maker.P[i].id] { maker.P[i].paint = k.paint; maker.P[i].mark = k.mark; maker.P[i].iris = k.iris ?? maker.P[i].iris } }
        }

        self.data = data; self.age = age; length = bl; width = bw; bend = bb; leaning = lean; self.hue = hue; lightness = light; pattern = data.levels[.pattern] ?? 0; marking = data.levels[.marking]; self.size = size; self.coat = coat
        self.S = S; self.R = R; self.L = L; self.a = a; kind = legless ? .slither : flies ? .glide : .walk; self.long = long; self.low = low; self.legless = legless; self.flies = flies; self.onLimbs = onLimbs; self.one = one; self.told = told; self.own = own
        self.N = N; self.NT = NT; self.NN = NN; self.e = e; self.len = len; self.r = r; self.H = H; self.anchor = anchor; self.rest = rest; self.legs = legs; self.headR = headR; self.headC = headC; self.snout = snout
        self.legCount = legCount; self.eyes = eyes; mouth = mouthP.map { let q = maker.P[$0]; return Mouth(w: mix(0.22, 1.5, pow(q.width, 1.3)), open: q.opening, width: q.width) }
        paint = K?.paint ?? Paint(body: body, second: second, bare: bare, ink: ink, cream: Tones(CREAM), lock: Tones(Lab(is0.x + 0.055, is0.y * 1.08, is0.z * 1.08)))
        heavy = clamp(size * 0.75 + bw * 0.3 - 0.12); tall = H + (rest.p[N].y - H) * 0.5
        legIds = Set(legs0.map { list[$0].id }); limbIds = Set(limbs.map { list[$0].id }); self.onward = onward; drawnIds = Set(all.filter { maker.P[$0].drawn }.map { maker.P[$0].id })
        pool = maker.P
    }
}

extension Part {
    /// A leg as something one can grow on: the same line its bones stand in.
    init(_ p: Body.Part, kind: Int, as l: Leg) {
        self.init(p, kind: kind); side = l.s; under = true; len = l.l; rad = l.rad; flatness = 0; seeing = 0; legRad = l.rad
        pts = [l.hip, l.knee.p] + (l.knee.hock.map { [$0] } ?? []) + [l.foot]; K = pts.count - 1; at = l.hip
        for i in 0..<K { let w = normalize(pts[i + 1] - pts[i]); Fs.append(Frame(w, abs(w.z) > 0.95 ? UP : AHEAD)) }; F = Fs[0]
    }
}

/// How far a part reaches and how thick it gets, for the size of the body it is on.
func reach(_ p: Body.Part, _ S: Double) -> (len: Double, rad: Double, plume: Double) {
    let w = p.way, down = p.levels[.down] ?? 0, soft = 1 - (p.levels[.hardness] ?? 0), length = p.levels[.length] ?? 0, width = p.levels[.width] ?? 0.1, spread = w == .spread
    let len = S * (0.07 + 3.5 * pow(length, 1.75)) * (w == .stretch ? 1.25 : w == .cover ? 0.8 : 1)
    let thick = S * (0.035 + 0.62 * pow(width, 1.25)) * (w == .stretch ? 0.62 : spread ? 1.05 : w == .cover ? 0.95 : 0.75)
    let rad = thick * (1 + 1.1 * smooth(0.2, 0.9, p.levels[.flatness] ?? 0) * (spread ? 0.3 : 1)) * (1 + (spread ? 0 : 1.25) * smooth(0.3, 0.9, down) * soft)
    return (len, rad, spread ? 0 : smooth(0.3, 0.75, down) * soft)
}
