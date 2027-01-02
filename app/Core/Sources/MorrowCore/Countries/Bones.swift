// 9 Bone desert. Pale dunes with an edge like a knife, and in them the ribs of something enormous, standing like the pillars of a hall that never had a roof.
// At night there are more stars than sky. What happens there: rain, and flowers for one day after it.
//
// Flowers come up where somebody has walked, and where somebody has slept: a footprint holds water longer than a dune does. So one sees where they have been,
// for it has bloomed. They are there for a day by the clock, also if nobody looks. By night it is stars that fall, and where one lands a flower opens that
// shines. And those of the stars that stand still over the ribs are the one whose ribs they are: as it was, and very slowly walking. When somebody is afraid
// it bends down to them.
import Foundation

/// What the bone desert's shaders are told. In memory as the struct of the same name in Morrow/Countries/Bones.metal, which goes on with two rows for each rib,
/// so that the sand knows where their shadows fall; a test compares the two.
struct BonesTold: Sendable {
    var pond: Pond
    /// How wet the sand is, how far the flowers are open, how dark it is, and how hard it rains. Round whom it rains, and how bright the one in the sky is.
    var wet_bloom_dark_fall = F4.zero, middle_lift = F4.zero
    /// Two ribs that somebody has just touched: which, and how long ago, one after the other.
    var rings = F4(-1, 9, -1, 9)
    var bone = F4.zero, bone2 = F4.zero, haze = F4.zero, gap = F4.zero, petal = F4.zero, petal2 = F4.zero, petalb = F4.zero, petalb2 = F4.zero, stem = F4.zero, stem2 = F4.zero, wet = F4.zero, wet2 = F4.zero, star = F4.zero
}

struct Bones: Scenery {
    static let level = -0.1, pool = (x: -2.3, z: 1.5), day = 86400.0
    /// How long ago it began to rain. At first it is as if that were long past.
    private(set) var age = 2 * day, rings = Rings()
    /// The flowers that shine at night, and where somebody was last seen to go.
    private(set) var shining: [V3] = [], sky = Ancient()
    private var trail: V3?, treads: [Tread] = [], chance: Chance, motes = Motes(18, fall: 0.02, reach: 7, high: 1.6), drip = 0.4, dark = 0.0, mid = V3.zero
    /// Whether life says that it rains, and that the stars come down. due: it has begun to, or had before anybody looked, and how long ago that is to look.
    private var rains: Bool?, stars = false, due: Double?
    /// For so long what life says may only be what a hand has done.
    private var mine = 0.0
    /// As it was in the web version, for one moment: how wet, how far open, how hard it rained, and how high the cloud was.
    private var still: [Double]?
    private let ribs: [F4]
    static let stars = Starry(.stars(22000))

    init(_ r: inout Chance) { chance = r; ribs = Rib.all.flatMap(\.told) }

    /// How much of everything there is, so long after it began. The flowers need some seconds to open, and the last hours of their day to go.
    var fall: Double { still?[2] ?? smooth(0, 1.4, age) * smooth(8.5, 6.2, age) }
    var bloom: Double { still?[1] ?? smooth(3.4, 10.5, age) * (1 - smooth(Self.day - 7200, Self.day, age)) * 0.9 }
    private var wet: Double { still?[0] ?? smooth(0.6, 5, age) * (1 - smooth(13, 34, age)) * 0.66 * (1 - dark * 0.6) }
    /// One cloud brings it: it comes down from above, stays as long as it has water, and goes. 1: it isn't there.
    private var lid: Double { still?[3] ?? 1 - smooth(-0.6, 2, age) * smooth(12, 7.5, age) * (1 - dark) }

    mutating func stand(_ here: [String: [[Double]]]) {
        still = here["rain"]?.first; if let m = here["middle"]?.first { mid = V3(m) }; if let s = here["sky"]?.first { sky = Ancient(t: s[0], bow: s[1], glow: s[2]) }; rings.stand(here["rings"] ?? []); motes.stand(here["motes"] ?? [])
    }
    /// It rained so long ago, and nobody was there since.
    mutating func resume(after s: Double) { age = max(s, 0) }

    mutating func step(_ a: Around) {
        mine = max(0, mine - a.dt); if let d = due { due = nil; happen(at: a.at, way: nil, a); age = d; mine = 0 }
        for i in rung.indices { rung[i].ago = min(9, rung[i].ago + a.dt) }
        let dt = a.dt, was = age; age += dt; if rains == true { age = min(age, Self.pours) } // as long as it rains it is the middle of the rain
         dark = smooth(0.55, 0.85, a.hour); mid = a.at; nods = max(0, nods - dt); sky.step(dt, dark, rain: fall, afraid: stars || nods > 0 ? 1 : max(a.fear, a.cradle?.held ?? 0)); rings.step(dt); motes.step(a); drip -= dt
        // Where somebody goes something stays. Nobody sees it until it rains. When the flowers go, that goes, too.
        let p = V3(a.at.x, 0, a.at.z); if let t = trail { let l = length(p - t); if l > 2 { trail = p } else if l > 0.3 { treads.append(.wear([(t.x, t.z), (p.x, p.z)], 0.34)); trail = p } } else { trail = p }
        if was <= Self.day, age > Self.day { treads.append(.forget) }; if age < 60, a.asleep || a.fear > 0.5 { treads.append(.press(a.at.x, a.at.z, 0.9, 0.5)) }
        if drip < 0 {
            drip = 0.46; func ring(_ x: Double, _ z: Double, _ k: Double) { _ = self.ring(x, z, k, a.land) }
            if a.speed > 0.2 { ring(a.at.x, a.at.z, 0.4) } else if a.doing == "Action_Paddle" { ring(a.at.x + sin(a.heading) * a.nose, a.at.z + cos(a.heading) * a.nose, 0.6) }
        }
    }
    /// The ribs are the keys of something. Each has its own note: the longer it is, the lower.
    private(set) var rung = [(rib: Int, ago: Double)](repeating: (-1, 9), count: 2)
    static let notes: [Double] = { let long = Rib.all.indices.sorted { Rib.all[$0].long > Rib.all[$1].long }, steps = [1, 1.125, 1.25, 1.5, 1.6667]; var n = [Double](repeating: 1, count: long.count); for (k, i) in long.enumerated() { n[i] = steps[k % 5] * pow(2, Double(k / 5)) }; return n }()
    /// One of them hums by itself.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        let l = Rib.all.indices.filter { i in [0.35, 0.5, 0.65].contains { s.sees(Rib.all[i].point($0).at) } && length(Rib.all[i].point(0.5).at - s.eye) < 30 }; guard !l.isEmpty else { return nil }; let i = l[(turn * 3) % l.count]; rung[1] = rung[0]; rung[0] = (i, 0.12); return Sign(at: Rib.all[i].point(0.5).at, kind: .bone, bits: 4, note: Self.notes[i])
    }
    func wall(_ o: V3, _ d: V3, _ land: Land) -> Upright? {
        var best: (t: Double, i: Int, at: V3)?
        for (i, r) in Rib.all.enumerated() { for k in 0...40 { let (p, thick) = r.point(Double(k) / 40), t = dot(p - o, d); guard t > 0.5, t < best?.t ?? 60 else { continue }; let q = o + d * t; if length(q - p) < thick + 0.008 * t { best = (t, i, p) } } }
        guard let b = best else { return nil }; if let g = land.hit(o, d, far: b.t), length(g - o) < b.t - 0.5 { return nil }; return Upright(at: b.at, kind: .bone, bits: 7, note: Self.notes[b.i], which: b.i)
    }
    mutating func down(_ p: V3, on: Beneath, _ a: Around) {
        guard on == .wall else { return }; func off(_ r: Rib) -> Double { (0...22).map { length(r.point(Double($0) / 22).at - p) }.min()! }; let i = Rib.all.indices.min { off(Rib.all[$0]) < off(Rib.all[$1]) }!
        if rung[0].rib != i { rung[1] = rung[0] }; rung[0] = (i, 0)
    }
    /// For how long the one in the sky still bends down because somebody has pointed at it.
    private var nods = 0.0, back = Seldom(), skull = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    /// Before one of the eyes of the skull: where that stands and how it is turned is said in `Place.bones`.
    static func socket(_ land: Land, _ side: Double) -> V3 {
        let t = Turn(axis: V3(1, 0, 0), angle: 0.14) * Turn(axis: V3(0, 1, 0), angle: 0.3) * Turn(axis: V3(0, 0, 1), angle: -0.1); return t.apply(V3(side * 0.53, 0.46, 0.6) * 3.5) + V3(-0.5, land.y(-0.5, -38.5) - 0.5, -38.5)
    }
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch q.name {
        case "bones_bone" where q.at.z < -33.2: // the skull, from its snout on: somebody has moved into one of its eyes, and is large enough to be seen from the hall
            guard skull.comes() else { return false }; let l = Self.socket(a.land, -1), r = Self.socket(a.land, 1), eye = length(l - a.eye.at) < length(r - a.eye.at) ? l : r
            gives.append(Thrown(eye, .bone, [Answers.Part(.eyes, .looks, 1, 0.11, .pale, wide: 0, late: 0.3), Answers.Part(.wings, .flies, 1, 0.15, .beast, wide: 0, late: 2)])); return true
        case "bones_bone" where q.at.z < -8 && abs(q.at.x) < 2.6: // what runs down a back: one piece after the other
            guard back.comes() else { return false }; let k = min(8, max(0, Int(((-9.5 - q.at.z) / 3.1).rounded())))
            for j in k..<min(9, k + 5) { let z = -9.5 - Double(j) * 3.1, x = 0.9 * sin(z * 0.16) + 0.5, late = 0.16 * Double(j - k); gives.append(Thrown(V3(x, a.land.y(x, z) + 0.45, z), .bone, [Answers.Part(.puff, .drifts, 2, 0.03, .dust, late: late), Answers.Part(.chip, .falls, 2, 0.015, late: late)])) }; return true
        case "sky" where q.matter == .star: // the one whose ribs they are bends down to whoever points at it
            let v = normalize(q.at - a.eye.at); guard v.z < -0.9, abs(v.x) < 0.2, v.y < 0.26 else { return false }; nods = 2.4; return true
        default: return false
        }
    }
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { guard land.y(x, z) < Self.level - 0.01 else { return false }; rings.add(x, z, k); return true }
    mutating func happen(at p: V3, way: Double?, _ a: Around) {
        mine = 6; age = 0; shining = (0..<5).map { _ in let b = chance.next(0, 6.283), r = chance.next(0.9, 3.4), x = p.x + cos(b) * r, z = p.z + sin(b) * r - 0.6; return V3(x, a.land.y(x, z) + 0.28, z) }
    }
    private static let pours = 6.0
    mutating func hear(_ signal: String, _ level: Double) {
        if signal == "Signal_SkyLights" { stars = level > 0.1 }; guard signal == "Signal_WarmRain" else { return }; let now = level > 0.1; if now, rains != true, mine <= 0 { due = rains == nil ? Self.pours : 0 }; rains = now
    }
    mutating func tread() -> [Tread] { defer { treads = [] }; return treads }
    var news: String? { age > 1 && age < 9 ? "Action_BatheInRain" : nil }
    var sight: V3? { age > 0.3 && age < 3.2 ? V3(mid.x + 1, 7, mid.z + 3) : nil }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> F4 { row(c.color(n, a.hour), 1) }; let dark = smooth(0.55, 0.85, a.hour), fall = fall, bloom = bloom, lid = lid
        d.told = Setting.rows(BonesTold(pond: Pond(wind: 0.3, clear: 0, glow: c.color("water2", a.hour), rings, a.eye, Self.level), wet_bloom_dark_fall: F4(Float(wet), Float(bloom), Float(dark), Float(fall)), middle_lift: row(mid, sky.glow), rings: F4(Float(rung[0].rib), Float(rung[0].ago), Float(rung[1].rib), Float(rung[1].ago)), bone: color("bone"), bone2: color("bone2"), haze: color("haze"), gap: color("gap"),
            petal: color("petal"), petal2: color("petal2"), petalb: color("petalb"), petalb2: color("petalb2"), stem: color("stem"), stem2: color("stem2"), wet: color("wet"), wet2: color("wet2"), star: color("star"))) + ribs
        d.lists = [motes.drawn(c.color("flash", a.hour), a.eye.at), dark > 0.3 ? sky.drawn(a.t, dark) : [], dark < 0.02 ? [] : Self.stars.seen(a.eye)]
        if dark < 0.02 { d.hides.insert("bones_star") }; if bloom < 0.001 { d.hides.insert("bones_flower") }; if fall < 0.01 { d.hides.insert("bones_rain") }; f.center.y = lid < 0.995 ? Float(lid * 130) : -9999
        f.lamps(shining.enumerated().map { i, p in SIMD4(p.x, p.y, p.z, dark * smooth(0.25 + Double(i) * 0.1, 0.6 + Double(i) * 0.1, bloom / 0.9) * (0.6 + 0.08 * Double(i))) }, [V3](repeating: c.color("petalb", a.hour), count: 5), pools: true)
    }
}

/// More stars than sky, and a phone shows a fiftieth of them at a time. So they lie in squares, and only those of squares in the picture are drawn.
struct Starry: Sendable {
    let all: [F4]
    private struct Square { let middle: V3, far: Double, list: [Int] }
    private let squares: [Square]

    /// Two rows each: the way there and how large it is, and two chances of its own.
    init(_ l: [F4]) {
        all = l; var by: [Int: [Int]] = [:]; func way(_ i: Int) -> V3 { V3(Double(l[i * 2].x), Double(l[i * 2].y), Double(l[i * 2].z)) }
        for i in 0..<(l.count / 2) { let v = way(i), across = Int((atan2(v.x, v.z) / .pi + 1) * 23.999), up = Int(min(0.999, asin(min(1, v.y)) / .pi * 2) * 12); by[up * 100 + across, default: []].append(i) }
        squares = by.keys.sorted().map { k in let list = by[k]!, m = normalize(list.reduce(V3.zero) { $0 + way($1) }); return Square(middle: m, far: list.map { length(way($0) - m) }.max()! + 0.008, list: list) }
    }
    /// Those in the picture, and a few more, in the order they always have.
    func seen(_ e: Eye) -> [F4] {
        let h = e.half, w = h * e.aspect, kh = 1 / (1 + h * h).squareRoot(), kw = 1 / (1 + w * w).squareRoot(); var l: [Int] = []
        for s in squares { let x = abs(dot(s.middle, e.right)), y = abs(dot(s.middle, e.up)), z = -dot(s.middle, e.back); if (x - z * w) * kw < s.far, (y - z * h) * kh < s.far { l += s.list } }
        l.sort(); var out: [F4] = []; out.reserveCapacity(l.count * 2); for i in l { out.append(all[i * 2]); out.append(all[i * 2 + 1]) }; return out
    }
}

/// The one that was, in some forty stars and lines between them. It walks, so slowly that one isn't sure, and bends down when somebody is afraid.
struct Ancient: Sendable {
    private(set) var t = 0.0, bow = 0.0, glow = 0.0
    private static let body: [(String, Double, Double)] = [("rump", -1.15, 1.42), ("b1", -0.72, 1.72), ("b2", -0.2, 1.8), ("b3", 0.32, 1.7), ("chest", 0.72, 1.5), ("n1", 1.02, 1.78), ("n2", 1.22, 2.1), ("head", 1.46, 2.22), ("nose", 1.86, 2.02), ("jaw", 1.52, 1.98), ("horn1", 1.3, 2.62), ("horn2", 1, 2.84),
        ("t1", -1.45, 1.3), ("t2", -1.68, 1.02), ("t3", -1.74, 0.72), ("belly1", -0.7, 1.06), ("belly2", -0.2, 0.98), ("belly3", 0.3, 1.02)]
    private static let legs: [(String, Double)] = [("h1", 0), ("h2", 0.5), ("f1", 0.25), ("f2", 0.75)]
    private static let names = body.map(\.0) + legs.flatMap { l in ["k", "f", "t"].map { l.0 + $0 } }
    private static let lines: [(String, String)] = [("rump", "b1"), ("b1", "b2"), ("b2", "b3"), ("b3", "chest"), ("chest", "n1"), ("n1", "n2"), ("n2", "head"), ("head", "nose"), ("nose", "jaw"), ("jaw", "n2"), ("head", "horn1"), ("horn1", "horn2"), ("rump", "t1"), ("t1", "t2"), ("t2", "t3"), ("b1", "belly1"), ("b2", "belly2"), ("b3", "belly3")]
        + legs.flatMap { l in [(l.0.hasPrefix("h") ? "rump" : "chest", l.0 + "k"), (l.0 + "k", l.0 + "f"), (l.0 + "f", l.0 + "t")] }
    /// How many of them there are, points and lines.
    static let count = names.count + lines.count

    init(t: Double = 0, bow: Double = 0, glow: Double = 0) { self.t = t; self.bow = bow; self.glow = glow }
    mutating func step(_ dt: Double, _ dark: Double, rain: Double, afraid: Double) { guard dark > 0.3 else { return }; t += dt * 0.085; bow = toward(bow, afraid > 0.5 ? 1 : 0, 0.5, dt); glow = toward(glow, max(rain, afraid > 0.5 ? 0.8 : 0), 0.8, dt) }

    /// Four rows each: its corners, as ways from the eye, with a 1 if it is a line. time: of the world, for the stars to twinkle by.
    func drawn(_ time: Double, _ dark: Double) -> [F4] {
        var at: [String: (x: Double, y: Double)] = [:]; let w = t * 6.283, show = smooth(0.3, 0.9, dark)
        for (n, x, y) in Self.body { let front = smooth(0.5, 1.4, x); at[n] = (x + bow * front * 0.25, y + 0.025 * sin(w * 2 + x) - bow * front * (0.55 + 0.45 * smooth(1, 1.6, x)) * 1.1) }
        at["t3"]!.x += 0.08 * sin(w + 1); at["t2"]!.x += 0.04 * sin(w + 1.6)
        for (l, o) in Self.legs {
            let hind = l.hasPrefix("h"), hip = at[hind ? "rump" : "chest"]!, f = (t + o).truncatingRemainder(dividingBy: 1), down = f < 0.7, s = down ? mix(0.3, -0.3, f / 0.7) : mix(-0.3, 0.3, smooth(0.7, 1, f)), up = down ? 0 : 0.14 * sin((f - 0.7) / 0.3 * .pi), back = hind ? 0.1 : -0.08
            at[l + "k"] = (hip.x + s * 0.45 - back * 1.3, mix(hip.y, 0.35, 0.44) + up * 0.6); at[l + "f"] = (hip.x + s * 0.85 + (hind ? -0.12 : 0.02), 0.52 + up); at[l + "t"] = (hip.x + s, 0.3 + up)
        }
        // It fills the sky over the ribs, wherever they are seen from.
        func way(_ n: String) -> V3 { let p = at[n]!, x = (p.x * 0.74 + 0.1) * 0.1, y = (p.y * 0.74 + 0.1) * 0.1; return V3(sin(x) * cos(y), sin(y), -cos(x) * cos(y)) }
        var out: [F4] = []
        for (i, n) in Self.names.enumerated() {
            let a = way(n), x = normalize(cross(V3(0, 1, 0), a)), y = cross(a, x), s = (["head", "chest", "rump", "horn2"].contains(n) ? 0.0052 : 0.0034) * show * (1 + 0.15 * sin(time * 1.3 + Double(i * 4)) + 0.3 * glow); out += [a - x * s, a - y * (s * 1.25), a + x * s, a + y * (s * 1.25)].map { row($0, 0) }
        }
        for (m, n) in Self.lines { let a = way(m), b = way(n), l = length(b - a), d = (b - a) / max(l, 1e-9), x = normalize(cross(a, d)) * (0.0007 * show * (1 + 0.5 * glow)), g = min(0.009, l * 0.25), p = a + d * g, q = b - d * g; out += [p - x, q - x, q + x, p + x].map { row($0, 1) } }
        return out
    }
}

/// A rib is a piece of a circle that stands in a plane, so the sand can say exactly where its shadow falls. x, z: the middle of the circle; y: how high that is;
/// side: -1 or 1; end: up to which angle it is still there; thick; lean: along the back.
struct Rib: Sendable {
    let x, y, z, r, side, end, thick, lean: Double
    private static let start = -1.05
    static let all: [Rib] = {
        let gone: [String: Double] = ["-5.2:1": 0.12, "-9.0:-1": 2, "-16.6:1": 0.55, "-24.2:-1": 0.3, "21.0:-1": 0.4]; var l: [Rib] = []
        for (z, k) in [(21.0, 0.9), (-5.2, 0.98), (-9, 1.12), (-12.8, 1.2), (-16.6, 1.2), (-20.4, 1.14), (-24.2, 1.02), (-28, 0.88), (-31.6, 0.72), (-35, 0.56)] { for s in [-1, 1] {
            let side = Double(s), end = gone["\(z):\(s)"] ?? 1.5 + 0.1 * sin(z * 3 + side); if end > 1.9 { continue }; l.append(Rib(x: 0.9 * sin(z * 0.16) + side * 0.55 * k, y: 2.7 * k - 0.15, z: z + side * 0.3, r: 3.55 * k, side: side, end: end, thick: 0.3 * k, lean: -0.1 + 0.05 * sin(z * 1.7 + side)))
        } }
        return l
    }()
    /// How long it is, and where it is so far along it, 0 to 1, with how thick it is there.
    var long: Double { r * (end - Self.start) }
    func point(_ t: Double) -> (at: V3, thick: Double) { let a = mix(Self.start, end, t), h = y + sin(a) * r; return (V3(x + side * cos(a) * r, h, z + lean * h), thick(at: a)) }
    /// How thick it is at an angle: less, the higher. What has broken off breaks off thick.
    private func thick(at a: Double) -> Double { let h = (sin(a) + 0.87) / 1.87; return thick * mix(1, 0.2, h * h) }
    var mesh: Mesh {
        let n = 18; func angle(_ t: Double) -> Double { mix(Self.start, end, t) }
        return .swept((0...n).map { i in let a = angle(Double(i) / Double(n)), h = y + sin(a) * r; return V3(x + side * cos(a) * r, h, z + lean * h) }, { self.thick(at: angle($0)) * 1.05 }, { self.thick(at: angle($0)) }, side: V3(0, 0, 1))
    }
    /// To three places, as the web version's shader has them.
    var told: [F4] { func s(_ v: Double) -> Float { Float((v * 1000).rounded() / 1000) }; return [F4(s(x), s(y), s(z), s(r)), F4(s(side * thick), s(sin(end)), s(cos(end)), s(lean))] }
}

private struct Dune: Sendable {
    let across, at, wide, high, seed, turn: Double
    /// A long slope to the wind and a short one from it, with a crest between that wanders.
    func y(_ x: Double, _ z: Double) -> Double {
        let c = cos(turn), s = sin(turn), u = x * c + z * s - at - 2.6 * hills((x * -s + z * c) * 0.055 + seed, seed, 2), w = -x * s + z * c, ends = smooth(across, across * 0.35, abs(w - 4 * hills(w * 0.02, seed, 1))); guard ends > 0 else { return 0 }
        return high * ends * (u < 0 ? pow(smooth(-wide, 0, u), 1.25) : pow(max(0, 1 - u / (wide * 0.42)), 1.15))
    }
    static let all = [Dune(across: 26, at: 13, wide: 15, high: 2.5, seed: 1, turn: 0.35), Dune(across: 30, at: -21, wide: 17, high: 3.1, seed: 5, turn: 0.2), Dune(across: 40, at: 38, wide: 24, high: 5.5, seed: 9, turn: 0.95), Dune(across: 42, at: 52, wide: 26, high: 6.5, seed: 14, turn: 1.75), Dune(across: 40, at: 34, wide: 20, high: 4, seed: 21, turn: 2.6),
        Dune(across: 44, at: 40, wide: 24, high: 5, seed: 27, turn: -1.5), Dune(across: 50, at: 70, wide: 30, high: 9, seed: 33, turn: 1.3), Dune(across: 50, at: 66, wide: 30, high: 8, seed: 39, turn: 2.1)]
}

extension Place {
    static func bones(_ c: Country) -> Place {
        typealias B = Bones
        func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
        let land = Land(size: 120, cells: 480) { x, z in
            func far(_ x: Double, _ z: Double) -> Double { (x * x + z * z).squareRoot() }
            let y = 0.22 * hills(x * 0.11, z * 0.11, 2) * smooth(1, 6, far(x, z)), near = smooth(7, 15, far(x * 1.15, z + (z < 0 ? 0 : -3))), lane = 1 - 0.8 * smooth(17, 4, abs(x)) * smooth(-46, -36, z) * smooth(4, -6, z)
            return y + Dune.all.reduce(0) { max($0, $1.y(x, z)) } * near * lane - 0.34 * (1 - smooth(0.2, 1, far(x - B.pool.x, z - B.pool.z) / 1.1))
        }
        var meshes: [Mesh] = [], pieces: [Piece] = [], lists = 0, blocks: [V3] = []
        func add(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .mesh(meshes.count), shadow: shadow, mirrored: mirrored)); meshes.append(m) }
        func each(_ m: Mesh, _ w: Way, _ rows: Int) { pieces.append(Piece(w, .each(mesh: meshes.count, list: lists, rows: rows))); meshes.append(m); lists += 1 }
        add(land.mesh(rings: 110, around: 190, far: 58, near: 0.3, power: 1.5, center: (0, -6)), Way("thing_corner", "bones_ground"))
        for (r, h, s, n) in [(84.0, 5.0, 3.0, 7), (125, 9, 8, 9), (180, 15, 5, 8)] { add(.dunes(r, high: h, seed: s, many: n), Way("thing_corner", "bones_far", both: true)) }
        var sky = Mesh(); sky.vertices = Array(repeating: Vertex(.zero), count: 3); sky.indices = [0, 1, 2]; add(sky, Way("sky_corner", "bones_sky", both: true))

        // What is left of it. Marked: a 1 where a bone is hollow.
        var left: [Mesh] = []; for r in Rib.all { left.append(r.mesh.placed()); if abs(r.z) < 14 { blocks.append(V3(r.x, r.z, 0.5)) } }
        for i in 0..<9 {
            let k = Double(i), z = -9.5 - k * 3.1, x = 0.9 * sin(z * 0.16) + 0.5, s = 0.66 - 0.03 * k
            left.append(Mesh.vertebra(s, k).placed(at: V3(x, land.y(x, z) - s * (0.45 + 0.25 * sin(k * 4)), z), turn: V3(0.1 * sin(k * 3), 0.2 * sin(k * 5), 0.24 * sin(k * 2)))); if i < 2 { blocks.append(V3(x, z, 0.7)) }
        }
        left.append(Mesh.skull.placed(at: V3(-0.5, land.y(-0.5, -38.5) - 0.5, -38.5), turn: V3(0.14, 0.3, -0.1), size: 3.5)); for (x, z, s, r) in [(-3.7, -2.6, 0.46, 2.0), (3.3, 2.6, 0.36, 4)] { left.append(Mesh.vertebra(s, r).placed(at: V3(x, land.y(x, z) - s * 0.3, z), turn: V3(0.2, r, 0.5))) }
        add(.together(left), Way("bones_corner", "bones_bone", shadow: "paper_shadow", both: true), shadow: .still, mirrored: true)
        add(.disc(r: 1.3, at: V3(B.pool.x, B.level, B.pool.z)), Way("thing_corner", "pool_water", clear: true)); blocks.append(V3(B.pool.x, B.pool.z, 0.5))

        // Its cloud, its rain, and its stars. Strokes never change: where each of them is comes from chance, and the rest from the time.
        var r = Chance(7); let heaps = heaps([[-0.02, 300, 55, 74, 42], [0.3, 330, 68, 60, 36], [-0.34, 340, 74, 64, 36], [0.72, 320, 70, 70, 40], [-0.8, 330, 74, 76, 42]], &r)
        let strokes = (0..<640).map { _ in F4(Float(r.next()), Float(r.next()), Float(r.next()), Float(r.next())) }; var stroke = Mesh(); stroke.vertices = [V3(-1, 0, 0), V3(1, 0, 0), V3(0, 1, 0)].map { Vertex($0) }; stroke.indices = [0, 1, 2]
        var s = Setting(Bones(&r)); s.far = 46; s.tilt = 0.01; s.always = [strokes]
        pieces.append(Piece(Way("bones_rain_corner", "bones_rain", both: true), .always(mesh: meshes.count, list: 0, rows: 1))); meshes.append(stroke); pieces.append(Piece(Way("bones_star_corner", "bones_star", both: true), .each(mesh: meshes.count, list: 2, rows: 2))); meshes.append(.diamond)
        each(Motes.mesh(0.011), Motes.way, 3); each(.square, Way("bones_ancient_corner", "bones_ancient", both: true), 4)

        // Flowers. They are all there already, and wait. Where a foot has been they stand close.
        s.growths = [Growth([.init(shape: .bloom(6, full: true), to: 9, per: 17, kept: 130), .init(shape: .bloom(5, full: false), to: 26, per: 8, kept: 340), .init(shape: .bloom(4, full: false), to: 46, per: 2.4, kept: 620)], square: 2.8, seed: 12) { _, _ in 1 }]
        s.meshes = meshes; s.pieces = pieces + [Piece(Way("bones_flower_corner", "bones_flower", both: true), .plants(0))]

        var p = Place(c, land, s, heal: 75, clouds: heaps); p.after = [Item(.clouds)]; p.center = (0, -6); p.band = 0.15; p.disc = 0.95; p.pale = 0.04; p.side = 0.06; p.blocks = blocks // its sky is its own: more stars than sky
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others. The skull lies far down the hall: who
        // goes there lies down where the heart was, and sees it from there.
        let dunes = Corner(x: 0.3, z: -0.4, face: nil, side: nil, r: 2.4), pool = Corner(x: -1.33, z: 0.73, face: -0.9, side: nil, r: 0), heart = Corner(x: -0.6, z: -2.6, face: nil, side: nil, r: 0.2), thorns = Corner(x: 2.6, z: 1.3, face: nil, side: nil, r: 0.4)
        p.spots = ["PlaceKind_Dunes": dunes, "PlaceKind_RibHall": .init(x: -0.6, z: -6.9, face: nil, side: nil, r: 0.8), "PlaceKind_LastPool": pool, "PlaceKind_SaltThorns": thorns, "PlaceKind_SkullHollow": heart, "PlaceKind_Clearing": dunes, "PlaceKind_StreamBank": pool, "PlaceKind_Thicket": thorns, "PlaceKind_Den": heart]
        return p
    }
}

extension Mesh {
    /// Somewhere, turned about x, y and z, with every corner by itself, and the marks it had.
    fileprivate func placed(at: V3 = .zero, turn: V3 = .zero, size: Double = 1) -> Mesh { var m = two("#ffffff", "#ffffff", at: at, turnX: turn.x, turnY: turn.y, turnZ: turn.z, size: V3(repeating: size)); for (i, k) in indices.enumerated() { m.vertices[i].r = vertices[Int(k)].r }; return m }
    /// In flat planes, and marked.
    private func facets(_ hollow: Double = 0) -> Mesh { flat().marked(hollow) }
    /// Something swept along points with a few flat sides. wide, high: half breadths, by how far along it is.
    static func swept(_ points: [V3], _ wide: (Double) -> Double, _ high: (Double) -> Double, side: V3, sides: Int = 6) -> Mesh {
        var m = Mesh(); let n = points.count - 1
        for (i, c) in points.enumerated() {
            let t = Double(i) / Double(n), d = normalize(points[min(n, i + 1)] - points[max(0, i - 1)]), x = normalize(side - d * dot(side, d)), y = cross(d, x)
            for j in 0..<sides { let a = (Double(j) + 0.5) / Double(sides) * 6.2832; m.vertices.append(Vertex(c + x * (cos(a) * wide(t)) + y * (sin(a) * high(t)))); if i > 0 { let b = (j + 1) % sides, o = (i - 1) * sides; m.indices += [o + j, o + b, o + sides + j, o + b, o + sides + b, o + sides + j].map(UInt32.init) } }
        }
        let end = m.vertices.count; m.vertices.append(Vertex(points[n])); for j in 0..<sides { m.indices += [n * sides + j, n * sides + (j + 1) % sides, end].map(UInt32.init) }; return m.facets()
    }
    /// One piece of the back: a drum, a blade that stands up from it, and two short wings.
    static func vertebra(_ s: Double, _ seed: Double) -> Mesh {
        let drum = cylinder(0.62, 0.7, 1, 7).moved { V3($0.x, -$0.z, $0.y) }.facets(), blade = swept([V3(0, 0.3, 0.1), V3(0, 0.8, -0.1), V3(0, 1.15 + 0.2 * sin(seed * 2), -0.4)], { mix(0.16, 0.1, $0) }, { mix(0.44, 0.26, $0) }, side: V3(1, 0, 0), sides: 4)
        func wing(_ x: Double) -> Mesh { swept([V3(x * 0.4, 0.15, 0), V3(x, 0.3, -0.1), V3(x * 1.5, 0.12, -0.25)], { mix(0.3, 0.12, $0) }, { mix(0.16, 0.07, $0) }, side: V3(0, 0, 1), sides: 4) }
        return joined([drum, blade, wing(-1), wing(1)]).moved { $0 * s }
    }
    /// The skull, one unit from brow to neck, looking along z. Long in the face, and it had horns.
    static let skull: Mesh = {
        let dome = sphere(1, 9, 6).moved { V3($0.x * 0.62, $0.y * 0.52 + 0.42, $0.z * 0.72 - 0.1) }.facets(), face = swept([V3(0, 0.4, 0.15), V3(0, 0.34, 0.75), V3(0, 0.2, 1.3), V3(0, 0.05, 1.62)], { mix(0.5, 0.24, smooth(0, 0.9, $0)) }, { mix(0.44, 0.17, $0) }, side: V3(1, 0, 0))
        let brow = swept([V3(-0.62, 0.52, 0.3), V3(-0.3, 0.74, 0.5), V3(0, 0.72, 0.58), V3(0.3, 0.74, 0.5), V3(0.62, 0.52, 0.3)], { _ in 0.15 }, { _ in 0.13 }, side: V3(0, 0, 1), sides: 5)
        func horn(_ x: Double) -> Mesh { swept((0...10).map { let t = Double($0) / 10, a = t * 2.7; return V3(x * (0.45 + 1.05 * sin(a * 0.72)), 0.66 + 1.15 * pow(t, 1.1) + 0.25 * sin(a), -0.25 - 0.7 * sin(a * 0.8)) }, { 0.2 * pow(1 - $0, 0.7) + 0.01 }, { 0.2 * pow(1 - $0, 0.7) + 0.01 }, side: V3(0, 0, 1)) }
        func hole(_ x: Double, _ y: Double, _ z: Double, _ r: Double, _ k: Double) -> Mesh { sphere(r, 9, 6).moved { V3($0.x + x, $0.y * k + y, $0.z + z) }.facets(1) }
        return joined([dome, face, brow, horn(-1), horn(1), hole(0.44, 0.46, 0.42, 0.2, 0.85), hole(-0.44, 0.46, 0.42, 0.2, 0.85), hole(0.13, 0.2, 1.5, 0.085, 0.8), hole(-0.13, 0.2, 1.5, 0.085, 0.8)])
    }()
    /// A row of far dunes as one strip of triangles: every crest has a light side, which looks up, and a dark one, which looks down.
    static func dunes(_ r: Double, high: Double, seed: Double, many: Int) -> Mesh {
        var m = Mesh(); func chance(_ i: Double) -> Double { let s = sin(i * 91.7 + seed * 13.3) * 4375.5; return s - s.rounded(.down) }; func put(_ a: Double, _ y: Double, _ r: Double) -> V3 { V3(sin(a) * r, y, cos(a) * r - 6) }
        func tri(_ a: V3, _ b: V3, _ c: V3, _ lit: Bool) { let x = (a.x + b.x + c.x) / 3, z = (a.z + b.z + c.z) / 3, l = (x * x + z * z).squareRoot(), n = lit ? V3(-x / l * 0.2, 1, -z / l * 0.2) : V3(0, -1, 0); for p in [a, b, c] { m.indices.append(UInt32(m.vertices.count)); m.vertices.append(Vertex(p, n)) } }
        for i in 0..<(many * 3) {
            let k = Double(i), n = Double(many * 3), a = (k + chance(k) * 0.6) / n * 6.2832, w = 6.2832 / n * mix(1.1, 2, chance(k + 50)), h = high * mix(0.45, 1, chance(k + 99)), foot = -4.0
            func top(_ t: Double) -> Double { h * pow(sin(.pi * min(1, t)), 1.3) }; func x(_ t: Double) -> Double { a + (t - 0.42) * w * 2 }; func low(_ t: Double) -> Double { max(foot, top(t) - h * 1.5 * pow(t - 0.5, 0.75)) }
            for j in 0..<12 { let p = Double(j) / 12, q = Double(j + 1) / 12; tri(put(x(p), foot, r), put(x(q), foot, r), put(x(p), top(p), r), true); tri(put(x(q), foot, r), put(x(q), top(q), r), put(x(p), top(p), r), true) }
            for j in 0..<8 { let p = 0.5 + Double(j) / 16, q = 0.5 + Double(j + 1) / 16; tri(put(x(p), low(p), r - 0.4), put(x(q), low(q), r - 0.4), put(x(p), top(p), r - 0.4), false); tri(put(x(q), low(q), r - 0.4), put(x(q), top(q), r - 0.4), put(x(p), top(p), r - 0.4), false) }
        }
        return m
    }
    /// A star cut from paper.
    static let diamond: Mesh = { var m = Mesh(); m.vertices = [V3(-1, 0, 0), V3(0, -1.25, 0), V3(1, 0, 0), V3(0, 1.25, 0)].map { Vertex($0, V3(0, 0, 1)) }; m.indices = [0, 1, 2, 0, 2, 3]; return m }()
}

extension [F4] {
    /// Stars, two rows each: the way there and how large it is, and two chances of its own. Half of them lie along a river that goes over everything.
    static func stars(_ n: Int) -> [F4] {
        var r = Chance(77), out: [F4] = []; out.reserveCapacity(n * 2); let river = normalize(V3(0.5, 0.62, 0.6))
        for i in 0..<n {
            let z = r.next(-1, 1), a = r.next(0, 6.283), q = (1 - z * z).squareRoot(); var v = V3(q * cos(a), z, q * sin(a)); if i % 2 == 1 { let off = dot(v, river), b = r.next(), c = r.next(); v = normalize(v + river * (-off + (b + c - 1) * 0.17)) }
            if v.y < 0.015 { v.y = 0.015 - v.y }; v = normalize(v); let c = r.next(), s = c > 0.994 ? r.next(0.0036, 0.0048) : c > 0.87 ? r.next(0.0018, 0.0027) : r.next(0.0009, 0.0014), x = r.next(), y = r.next(); out += [row(v, s), F4(Float(x), Float(y), 0, 0)]
        }
        return out
    }
}

extension Sprout {
    /// A flower for one day: a stem, two leaves, and five or six petals that lie open. Part 0 is the stem, 1 the petals, 2 the heart.
    static func bloom(_ petals: Int, full: Bool) -> Sprout {
        var s = Sprout(); let w = full ? 0.012 : 0.018, y = 0.9; func put(_ x: Double, _ y: Double, _ z: Double, _ h: Double, _ k: Double) -> Int { s.add(V3(x, y, z), h, k) }
        for a in full ? [0, 1.57] : [0] { let c = cos(a) * w, d = sin(a) * w; s.join([put(-c, 0, -d, 0, 0), put(c, 0, d, 0, 0), put(0, 0.92, 0, 0.9, 0)]) }
        if full { for a in [0.7, 3.6] { let c = cos(a), d = sin(a); s.join([put(0, 0.04, 0, 0.05, 0), put(c * 0.13 - d * 0.05, 0.2, d * 0.13 + c * 0.05, 0.3, 0), put(c * 0.3, 0.3, d * 0.3, 0.4, 0), put(0, 0.04, 0, 0.05, 0), put(c * 0.3, 0.3, d * 0.3, 0.4, 0), put(c * 0.13 + d * 0.05, 0.2, d * 0.13 - c * 0.05, 0.3, 0)]) } }
        func tip(_ a: Double, _ r: Double, _ up: Double, _ h: Double) -> Int { put(cos(a) * r, y + up, sin(a) * r, h, 1) }
        for i in 0..<petals { let a = Double(i) / Double(petals) * 6.2832, b = 3.1416 / Double(petals), A = put(0, y, 0, 0.9, 1), B = tip(a - b * 0.82, 0.2, 0.06, 0.95), C = tip(a + b * 0.82, 0.2, 0.06, 0.95), D = tip(a, 0.34, 0.13, 1); s.join([A, B, C, B, D, C]) }
        let n = full ? 5 : 3, m = put(0, y + 0.09, 0, 1, 2); for i in 0..<n { let a = Double(i) / Double(n) * 6.2832, b = Double(i + 1) / Double(n) * 6.2832; s.join([m, put(cos(a) * 0.075, y + 0.045, sin(a) * 0.075, 1, 2), put(cos(b) * 0.075, y + 0.045, sin(b) * 0.075, 1, 2)]) }
        return s
    }
}
