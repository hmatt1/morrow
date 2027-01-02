// 4 Red canyon. A ledge halfway up, bands of stone above and below, a river far down, and as much sky as fits between two walls. What happens there: echo.
//
// Every band of stone is a groove, and a voice runs along them: one sees it go. On a tower out in the gulf stands a shape like the one that lives here, in
// stone. What is done here it does, too, as late as an echo is (Kit/Echo.swift). When somebody is afraid the other one isn't. It stands up and calls across.
// And now and then, after both have called, a third voice comes up the canyon, and nobody knows whose it is.
import Foundation

/// What the canyon's shaders are told. In memory as the struct of the same name in Morrow/Countries/Canyon.metal; a test compares the two.
struct CanyonTold: Sendable {
    var pond: Pond
    /// Four voices on their way: where from and how far they have come, and how much is left of each. Over 1.1 it is the third one's.
    var voice = (F4.zero, F4.zero, F4.zero, F4.zero), much = F4.zero
    var rock = F4.zero, rock2 = F4.zero, pale = F4.zero, pale2 = F4.zero, deep = F4.zero, deep2 = F4.zero, leaf = F4.zero, leaf2 = F4.zero, sound = F4.zero
}

struct Canyon: Scenery {
    typealias Line = [(x: Double, z: Double)]
    static let floor = -14.5, level = -0.07, pool = (x: -2.7, z: 1.2), home = Spot(-0.2, -0.3)
    /// Where the walls stand, at the height of the ledge, from behind us to far away.
    static let left: Line = [(-20, 150), (-12, 110), (-16, 80), (-10, 55), (-9, 38), (-7.4, 24), (-6.4, 14), (-5.8, 8), (-5.3, 3), (-5, -1), (-4.3, -5), (-3.6, -9), (-2.9, -13), (-3.3, -17.5), (-7, -24), (-13, -34), (-15, -44), (-10, -53), (-6, -59),
        (-7.4, -66), (-16, -78), (-28, -98), (-30, -118), (-18, -138), (-5, -152), (-9, -165), (-40, -190), (-80, -230), (-120, -300)]
    static let edge: Line = [(-19.4, 150), (-11.4, 110), (-15.4, 80), (-9.4, 55), (-8.2, 38), (3.4, 27), (4.2, 18), (3.5, 12), (2.8, 7), (2, 3.6), (1.5, 1.3), (1.05, -0.4), (0.2, -1.6), (-1.3, -2.5), (-3.3, -3.7), (-3.7, -5.6), (-3, -9.5), (-2.3, -13), (-2.7, -17.5),
        (-6.2, -24), (-12.2, -34), (-14.2, -44), (-9.2, -53), (-5.2, -59), (-6.6, -66), (-15.2, -78), (-27, -98), (-29, -118), (-17, -138), (-4, -152), (-8, -165), (-39, -190), (-79, -230), (-119, -300)]
    static let right: Line = [(24, 150), (14, 110), (22, 80), (30, 55), (22, 36), (17, 20), (16, 6), (14, -6), (11, -16), (8.6, -24), (6.6, -30), (6.4, -36), (10, -44), (20, -54), (26, -68), (22, -82), (13, -92), (10.5, -98), (12, -106), (22, -120), (38, -140), (40, -165),
        (26, -185), (22, -200), (40, -240), (60, -300)]
    static let river: Line = [(4, 150), (0, 110), (4, 80), (10, 55), (8, 30), (8, 8), (5, -12), (1.5, -26), (-2, -38), (0, -50), (3, -62), (1, -76), (3, -92), (-3, -108), (4, -128), (9, -150), (12, -170), (0, -195), (-20, -240), (-30, -300)]
    /// The bands. The same everywhere, for it was one land once.
    static let up: [Rock.Layer] = [(-0.3, 0.75, 0, 2, 0.12), (0.75, 2.7, -0.28, 0, 0.3), (2.7, 3.15, 0.1, 1, 0.16), (3.15, 6, 0.25, 0, 0.35), (6, 6.9, 1, 2, 0.25), (6.9, 10.4, 0.7, 0, 0.5), (10.4, 11.2, 1.5, 1, 0.3), (11.2, 16, 1.35, 0, 0.6), (16, 17.2, 2.5, 2, 0.3), (17.2, 23, 2.2, 0, 0.7), (23, 25, 2, 1, 0.5)]
    static let down: [Rock.Layer] = [(floor, -9.3, -2.5, 0, 0.5), (-9.3, -8.5, -1.3, 2, 0.3), (-8.5, -4.7, -1.6, 0, 0.4), (-4.7, -4.1, -0.8, 1, 0.2), (-4.1, -1.3, -0.9, 0, 0.3), (-1.3, -0.5, 0.35, 2, 0.15), (-0.5, 0, 0, 1, 0)]
    static let tower: [Rock.Layer] = [(floor, -13, -1.5, 2, 0.3), (-13, -12.4, -0.9, 1, 0.2), (-12.4, -7.6, -0.75, 0, 0.25), (-7.6, -6.9, -0.1, 2, 0.12), (-6.9, -3, -0.35, 0, 0.16), (-3, -2.5, 0.05, 1, 0.1), (-2.5, -0.7, -0.05, 0, 0.12), (-0.7, 0.1, 0.34, 2, 0.06), (0.1, 0.55, -0.12, 1, 0.08)]
    /// Where a line is at some depth of the picture.
    static func across(_ l: Line, _ z: Double) -> Double {
        var i = 0; while i < l.count - 2, l[i + 1].z > z { i += 1 }; let a = l[i], b = l[i + 1]; return mix(a.x, b.x, clamp((a.z - z) / (a.z - b.z)))
    }

    struct Voice: Sendable {
        var at = V3.zero, far = -99.0, much = 0.0, quick = 9.0, more = 1.5, reach = 90.0, age = 0.0
        /// How much of it there is to see.
        var seen: Double { much > 1.1 ? (far < reach ? much : 0) : much * smooth(reach, reach * 0.6, far) }
    }
    private enum What: Sendable { case call, answer, other, third(first: Bool) }
    private(set) var voices = [Voice](repeating: Voice(), count: 4), rings = Rings(), calls = 0, third = 0.0
    /// How often somebody has said something, and who it was last: 0 whoever lives here, 1 the other one, 2 the third one. For what one hears.
    private(set) var said = (count: 0, who: 0)
    /// Where the tower stands: x, how much higher than it was built, z.
    private(set) var stands: V3?
    private var next = 0, soon: [(left: Double, what: What)] = [], quiet = 0.0, calling = false, motes = Motes(14, fall: 0, reach: 6, high: 3.4, floor: -1), birds: Flock, chance: Chance, drip = 0.4, heard = false, mine = 0.0

    init(_ r: inout Chance) { birds = Flock(7, high: (-2.6, 1.4), away: 26, &r); chance = r }

    mutating func stand(_ here: [String: [[Double]]]) {
        for (i, v) in (here["voices"] ?? []).enumerated() { voices[i] = Voice(at: V3(v[0], v[1], v[2]), far: v[3], much: v[4], reach: 1e9) }
        if let t = here["tower"]?.first { stands = V3(t[0], t[1], t[2]) }; rings.stand(here["rings"] ?? []); motes.stand(here["motes"] ?? []); birds.stand(here["birds"] ?? [])
    }
    /// The top of the tower, and the head of whoever stands there.
    private func top(_ s: V3) -> V3 { V3(s.x, s.y + 0.55, s.z) }
    var echo: Echo.Stand? { stands.map { Echo.Stand(at: top($0), reach: 0.6, home: Self.home, calls: calls) } }
    var news: String? { third > 0 && third < 4 ? "Happening_ThirdVoice" : nil }
    var sight: V3? { third > 0 && third < 3.6 ? V3(-6, 0, -60) : nil }

    private mutating func say(_ p: V3, _ who: Int?, much: Double = 1, quick: Double = 9, more: Double = 1.6, reach: Double = 95) { if let who { said = (said.count + 1, who) }; voices[next] = Voice(at: p, far: 0.2, much: much, quick: quick, more: more, reach: reach); next = (next + 1) % 4 }
    /// Twice, as one calls into a canyon. The other one answers when it has heard it.
    private mutating func call() { for t in [0.55, 1.35] { soon.append((t, .call)); soon.append((t + 2.4, .answer)) } }

    mutating func step(_ a: Around) {
        let dt = a.dt; mine = max(0, mine - dt); if stands == nil { stands = Self.tower(from: a.eye, length(a.eye.at - a.at)) }
        let other = top(stands!) + V3(0, a.size * 0.9, 0), mouth = a.at + V3(sin(a.heading) * a.nose * 0.8, a.size * 0.25, cos(a.heading) * a.nose * 0.8), calm = a.fear < 0.35
        for i in voices.indices where voices[i].much > 0 { voices[i].age += dt; voices[i].far += (voices[i].quick + voices[i].more * voices[i].age * 2) * dt; if voices[i].far > voices[i].reach { voices[i].much = 0 } }
        for i in soon.indices { soon[i].left -= dt }; let now = soon.filter { $0.left <= 0 }; soon.removeAll { $0.left <= 0 }; third = max(0, third - dt)
        for s in now {
            switch s.what {
            case .call: if calm { say(mouth, 0) }
            case .answer: if calm { say(other, 1, much: 0.9, quick: 10, more: 1) }
            case .other: say(other, 1, quick: 7, more: 0.8)
            case .third(let first): if first { third = 6 }; say(V3(-6, -4, -74), 2, much: 1.6, quick: 16, more: 2, reach: 130)
            }
        }
        // An egg that somebody holds says something, too. One sees it in the stone, and doesn't hear it.
        if let h = a.cradle?.held, h > 0.5, Int(a.t / 3.5) != Int((a.t - dt) / 3.5) { say(a.at, nil, much: 0.7, quick: 5, more: 0.6) }
        // Whoever lives here may call by themselves, and now and then a third one has heard both.
        let calls = a.doing == "Action_CallOut"; if calls, !calling { call(); if chance.next() < 0.45 { wait(7.6) } }; calling = calls
        // Afraid, one says nothing. The other one does.
        if a.fear > 0.6 { quiet += dt; if quiet > 2.2 { quiet = -5.5; self.calls += 1; soon.append((0.6, .other)) } } else { quiet = 0 }
        rings.step(dt); motes.step(a); birds.step(a); drip -= dt
        if drip < 0 {
            drip = 0.46; func ring(_ x: Double, _ z: Double, _ k: Double) { _ = self.ring(x, z, k, a.land) }
            if a.speed > 0.2 { ring(a.at.x, a.at.z, 0.4) } else if a.doing == "Action_Paddle" { ring(a.at.x + sin(a.heading) * a.nose, a.at.z + cos(a.heading) * a.nose, 0.5) }
        }
    }
    /// Life says that there is an echo here now.
    var echoes: Bool { heard }
    private mutating func wait(_ s: Double) { for (i, t) in [0, 0.9, 2.4].enumerated() { soon.append((s + t, .third(first: i == 0))) } }
    /// Life says that there is a voice: then it is the third one, and nobody has called. mine: somebody has just called, and life only says that as well.
    mutating func hear(_ signal: String, _ level: Double) { guard signal == "Signal_Echo" else { return }; if level > 0.1, !heard, mine <= 0 { wait(0.6) }; heard = level > 0.1 }
    /// Somebody calls, the other one answers, and this time the third one surely does. But whoever is afraid says nothing, and the other one calls at once.
    mutating func ring(_ x: Double, _ z: Double, _ k: Double, _ land: Land) -> Bool { guard land.y(x, z) < Self.level - 0.01 else { return false }; rings.add(x, z, k); return true }
    mutating func happen(at p: V3, way: Double?, _ a: Around) { mine = 6; if a.fear < 0.35 { call(); wait(7.6) } else { quiet = 9 } }

    /// Nothing but stone as far as one sees: whatever isn't ledge, river or sky is a wall, or the tower.
    func wall(_ o: V3, _ d: V3, _ land: Land) -> Upright? {
        // An eye that has got into the stone sees out of it, and meets what comes after that.
        var inside = true; var t = 1.0; while t < 230 {
            let q = o + d * t, l = Self.across(Self.left, q.z), e = Self.across(Self.edge, q.z); if q.y < Self.floor { return nil }
            if let s = stands, hypot(q.x - s.x, q.z - s.z) < 1.1, q.y < s.y + 1.5 { return Upright(at: q, kind: .rock) }
            if q.y < 0, q.x > l, q.x < e, q.y > -0.6 { return nil }; if q.x < l || q.x > Self.across(Self.right, q.z) || q.x < e && q.y < 0 { if inside { t += max(0.25, t * 0.015); continue }; return Upright(at: o + d * (t - 0.3), kind: .rock) }
            inside = false; t += max(0.25, t * 0.015)
        }
        return nil
    }
    /// One knocks at it. That runs along the stone, comes back from the other side, and then somebody else has heard it, too.
    mutating func down(_ p: V3, on: Beneath, _ a: Around) {
        guard on == .wall else { return }; say(p, nil, much: 1, quick: 8, more: 1.4); mine = 8; soon.removeAll { if case .other = $0.what { true } else { false } }; soon.append((0.95, .other))
        if third <= 0, !soon.contains(where: { if case .third = $0.what { true } else { false } }) { wait(2.7) }
    }
    /// Something small falls from the wall, and the stone says so a little way.
    mutating func invite(_ a: Around, _ s: Sight, turn: Int) -> Sign? {
        guard third <= 0, soon.isEmpty, let w = s.first(turn, [(0.74, 0.46), (0.14, 0.34), (0.72, 0.36), (0.12, 0.46), (0.86, 0.5), (0.2, 0.25)], { way in wall(s.eye, way, a.land).flatMap { length($0.at - s.eye) < 30 ? $0 : nil } }) else { return nil }; say(w.at, nil, much: 0.95, quick: 7, more: 1, reach: 20); return Sign(at: w.at, kind: .stone, bits: 7)
    }
    func moving(_ a: Around) -> [Moving] { birds.moving }
    private var pods = Seldom(), depths = Seldom(), crown = Seldom(), gives: [Thrown] = []
    mutating func thrown() -> [Thrown] { defer { gives = [] }; return gives }
    mutating func marvel(_ q: Asked, _ a: Around) -> Bool {
        switch q.name {
        case "flock": birds.startle(); return true
        case "canyon_leaf" where q.at.y > 0.9: // the tall stalk of a hard plant: a pod bursts, for which it has waited all its life
            guard pods.comes() else { return false }; gives.append(Thrown(q.at, .leaf, [Answers.Part(.chip, .falls, 10, 0.013, .dust, wide: 0.1, quick: 1.3), Answers.Part(.leaf, .flutters, 2, 0.04), Answers.Part(.puff, .drifts, 2, 0.025, .pale)])); return true
        case "canyon_river", "canyon_floor": // a pebble, and then it takes as long as a pebble does
            guard depths.comes() else { return false }; let wet = q.matter == .water
            gives.append(Thrown(q.at, q.matter, [Answers.Part(.chip, .falls, 1, 0.03, .dust, up: 1.3, wide: 0), Answers.Part(.chip, .falls, wet ? 8 : 4, 0.015, wet ? .water : .dust, quick: 1.2, late: 1.3), Answers.Part(.puff, .drifts, 2, 0.03, wet ? .pale : .dust, late: 1.35)])); return true
        case "canyon_crown": // somebody lives in the tree that grew out of the wall
            guard crown.comes() else { return false }; gives.append(Thrown(q.at, .leaf, [Answers.Part(.eyes, .looks, 1, 0.07, .pale, wide: 0, late: 0.3), Answers.Part(.leaf, .flutters, 4, 0.045, wide: 0.25)])); return true
        default: return false
        }
    }
    /// What there was to do was done when the finger came down. Life is told that somebody has called.
    mutating func touch(_ thing: Int, _ a: Around) -> Bool { thing == World.wall }

    /// How far off it stands depends on how near we are, for the picture is always as wide as whoever lives here. As high as the eye, or a little lower.
    static func tower(from e: Eye, _ near: Double) -> V3 {
        let d = min(34, near * 2.1 + 11), tip = atan2(e.back.y, (e.back.x * e.back.x + e.back.z * e.back.z).squareRoot())
        return V3(e.at.x + d * mix(0.125, 0.155, smooth(5, 9, near)), e.at.y + d * min(0.02, tan(atan(0.3 * e.half) - tip)) - 0.55, e.at.z - d)
    }

    func tell(_ a: Around, _ c: Country, _ d: inout Setting.Drawn, _ f: inout Frame) {
        func color(_ n: String) -> F4 { row(c.color(n, a.hour), 1) }; let v = voices.map { row($0.at, $0.far) }, m = voices.map { Float($0.seen) }
        d.told = Setting.rows(CanyonTold(pond: Pond(wind: 0.25, clear: 0, glow: c.color("water2", a.hour), rings, a.eye, Self.level), voice: (v[0], v[1], v[2], v[3]), much: F4(m[0], m[1], m[2], m[3]),
            rock: color("rock"), rock2: color("rock2"), pale: color("pale"), pale2: color("pale2"), deep: color("deep"), deep2: color("deep2"), leaf: color("leaf"), leaf2: color("leaf2"), sound: color("voice")))
        d.lists = [stands.map { [row($0, 0)] } ?? [], motes.drawn(c.color("flash", a.hour), a.eye.at), birds.drawn(c.color("deep2", a.hour))]
    }
}

/// Rock in layers. A wall is a line on the map and a list of layers; each stands a little further out or back than the one below, so a hard band juts over a
/// soft one. Every face is flat. Walls have a front only: whoever looks out from within the rock looks through it.
struct Rock {
    /// Heights; how far behind the line; which kind of stone, 0 rock, 1 pale, 2 deep; how rough. Upwards, without gaps.
    typealias Layer = (from: Double, to: Double, back: Double, kind: Double, rough: Double)
    private(set) var mesh = Mesh()

    /// Points at even steps along a line, a little irregular, so that faces differ in breadth.
    static func along(_ l: Canyon.Line, _ step: Double, _ seed: UInt32 = 1) -> Canyon.Line {
        var r = Chance(seed), out: Canyon.Line = []
        for (a, b) in zip(l, l.dropFirst()) {
            let m = max(1, Int((((b.x - a.x) * (b.x - a.x) + (b.z - a.z) * (b.z - a.z)).squareRoot() / step + 0.5).rounded(.down)))
            for k in 0..<m { let t = (Double(k) + (k > 0 ? r.next(-0.28, 0.28) : 0)) / Double(m); out.append((mix(a.x, b.x, t), mix(a.z, b.z, t))) }
        }
        return out + [l.last!]
    }
    /// In place of a color: which kind of stone, whether one could stand on it, and whether it is the foot, which stays where it is when the rest is put higher.
    private mutating func face(_ p: [(V3, Double)], _ kind: Double, _ flat: Double) {
        let n = cross(p[1].0 - p[0].0, p[2].0 - p[0].0), l = length(n); guard l >= 1e-7 else { return }
        for q in p { var v = Vertex(q.0, n / l); v.r = Float(kind); v.g = Float(flat); v.b = Float(q.1); mesh.indices.append(UInt32(mesh.vertices.count)); mesh.vertices.append(v) }
    }
    /// side 1: the open is to the right of the line for whoever comes from its start and looks to the left wall; -1 for the other wall, and for walls gone the
    /// other way. closed: it goes round something, which has a lid. part: only from one point of the line to another.
    mutating func wall(_ line: Canyon.Line, _ layers: [Layer], side: Double = 1, seed: Double, closed: Bool = false, part: Range<Int> = 0..<Int.max) {
        for (i, f) in Self.faces(line, layers, side: side, seed: seed, closed: closed) where part.contains(i) { face(f.p, f.kind, f.flat) }
    }

    private typealias Face = (p: [(V3, Double)], kind: Double, flat: Double)
    private static func faces(_ line: Canyon.Line, _ layers: [Layer], side: Double, seed: Double, closed: Bool) -> [(Int, Face)] {
        let n = line.count, N = closed ? n : n - 1, flip = side < 0; var r = Chance(UInt32(seed * 7 + 3)), out: [(Int, Face)] = []
        let nor = line.indices.map { i -> (x: Double, z: Double) in
            let a = line[closed ? (i + n - 1) % n : max(0, i - 1)], b = line[closed ? (i + 1) % n : min(n - 1, i + 1)], x = b.x - a.x, z = b.z - a.z, l = max(1e-9, (x * x + z * z).squareRoot()); return (-z / l * side, x / l * side)
        }
        func tri(_ i: Int, _ a: (V3, Double), _ b: (V3, Double), _ c: (V3, Double), _ kind: Double, _ flat: Double) { out.append((i, flip ? ([a, c, b], kind, flat) : ([a, b, c], kind, flat))) }
        func quad(_ i: Int, _ a: (V3, Double), _ b: (V3, Double), _ c: (V3, Double), _ d: (V3, Double), _ kind: Double, _ flat: Double) { if flip { tri(i, a, b, c, kind, flat); tri(i, a, c, d, kind, flat) } else { tri(i, a, b, c, kind, flat); tri(i, a, c, d, kind, flat) } }
        var under: Canyon.Line?, was = 0.0
        for (k, l) in layers.enumerated() {
            let now = line.indices.map { i -> (x: Double, z: Double) in let o = -l.back + r.next(-1, 1) * l.rough; return (line[i].x + nor[i].x * o, line[i].z + nor[i].z * o) }
            func at(_ q: (x: Double, z: Double), _ y: Double, foot: Bool = false) -> (V3, Double) { (V3(q.x, y, q.z), foot ? 1 : 0) }
            for i in 0..<N {
                let j = (i + 1) % n; if let u = under { quad(i, at(u[i], l.from), at(u[j], l.from), at(now[j], l.from), at(now[i], l.from), was, 1) }
                quad(i, at(now[i], l.from, foot: k == 0), at(now[j], l.from, foot: k == 0), at(now[j], l.to), at(now[i], l.to), l.kind, 0)
            }
            under = now; was = l.kind
        }
        if closed, let u = under, let y = layers.last?.to {
            let m = u.reduce(V3(0, y, 0)) { $0 + V3($1.x / Double(n), 0, $1.z / Double(n)) }; for i in 0..<n { let a = u[i], b = u[(i + 1) % n]; tri(i, (V3(a.x, y, a.z), 0), (V3(b.x, y, b.z), 0), (m, 0), was, 1) }
        }
        return out
    }
}

extension Place {
    static func canyon(_ c: Country) -> Place {
        typealias C = Canyon
        @Sendable func foot(_ z: Double) -> Double { C.across(C.left, z) }
        @Sendable func edge(_ z: Double) -> Double { C.across(C.edge, z) }
        @Sendable func inside(_ x: Double, _ z: Double) -> Double { min(x - foot(z), edge(z) - x) }
        @Sendable func bowl(_ x: Double, _ z: Double) -> Double { let a = x - C.pool.x, b = (z - C.pool.z) * 1.15; return 1 - smooth(0.25, 1, (a * a + b * b).squareRoot() / 1.05) }
        // The land is only the ledge. Beyond it the land is said to lie just under the water line: nobody goes there, and the camera, which asks how high the
        // land is under a body that leans over the edge, doesn't dive after it.
        let land = Land(size: 72, cells: 576) { x, z in
            if inside(x, z) < -0.2 || z > 30 || z < -11 { return C.level - 0.36 }
            return smooth(0, 1.4, edge(z) - x) * (0.13 * hills(x * 0.45, z * 0.45, 2) + 0.16 * smooth(1.6, 0.2, x - foot(z))) - 0.3 * bowl(x, z)
        }
        var meshes: [Mesh] = [], pieces: [Piece] = [], lists = 0
        func add(_ m: Mesh, _ w: Way, shadow: Item.Shadow = .none, mirrored: Bool = false) { pieces.append(Piece(w, .mesh(meshes.count), shadow: shadow, mirrored: mirrored)); meshes.append(m) }
        func each(_ m: Mesh, _ w: Way, _ rows: Int) { pieces.append(Piece(w, .each(mesh: meshes.count, list: lists, rows: rows))); meshes.append(m); lists += 1 }

        // Only our own wall throws a shadow on the ledge. The other one would have us in the dark all evening.
        func line(_ l: C.Line) -> C.Line { Rock.along(l.filter { $0.z > 30 }, 7, 2) + Rock.along(l.filter { $0.z <= 30 && $0.z >= -40 }, 1.9, 5) + Rock.along(l.filter { $0.z < -40 }, 5, 9) }
        let here = line(C.left), n = here.firstIndex { $0.z < -7 }!; var near = Rock(), far = Rock(), tower = Rock(), sill = C.up[0]; sill.from = 0
        near.wall(here, C.up, seed: 3, part: 0..<n); far.wall(here, C.up, seed: 3, part: n..<Int.max); far.wall(line(C.edge), C.down, seed: 4); far.wall(line(C.right), C.down + [sill] + C.up.dropFirst(), side: -1, seed: 8)
        tower.wall((0..<11).map { i in let a = -Double(i) / 11 * 6.2832; return (cos(a) * (1 + 0.12 * sin(Double(i) * 2.3)), sin(a)) }, C.tower, seed: 5, closed: true)
        add(near.mesh, Way("thing_corner", "canyon_rock", shadow: "paper_shadow"), shadow: .still); add(far.mesh, Way("thing_corner", "canyon_rock"))

        // The ledge itself, to its very edge.
        let all = Set((C.left + C.edge).map(\.z) + (0..<96).map { 29.9 - Double($0) * 0.43 }).sorted(by: >), across = 18; var ledge = Mesh()
        for (i, z) in all.enumerated() {
            let a = foot(z) - 0.9, b = edge(z), flat = z > 29 || z < -10.5, lo = foot(z) + 0.3
            for j in 0...across {
                let x = mix(a, b, Double(j) / Double(across)), q = clamp(x, lo, max(lo, b - 0.3)), plain = flat || j == across; var n = V3(0, 1, 0); if !plain { n = land.normal(q, z, 0.14); n.y = max(n.y, 0.6) }
                ledge.vertices.append(Vertex(V3(x, plain ? 0 : land.y(q, z), z), n)); if i > 0, j > 0 { let w = UInt32(across), q = UInt32(i) * (w + 1) + UInt32(j); ledge.indices += [q - w - 2, q - w - 1, q - 1, q - w - 1, q, q - 1] }
            }
        }
        add(ledge, Way("thing_corner", "canyon_ledge"))

        // Far below: sand, and a river that has done all this. At the end of it: tables of stone.
        let bed = Rock.along(C.river, 5, 3); var plain = Mesh() // in tiles: a triangle as large as all of it would reach a million pixels beyond the picture
        for j in 0...28 { for i in 0...36 { plain.vertices.append(Vertex(V3(Double(i) * 25 - 450, C.floor, Double(j) * 25 - 500), V3(0, 1, 0))); if i > 0, j > 0 { let q = UInt32(j * 37 + i); plain.indices += [q - 38, q - 1, q - 37, q - 1, q, q - 37] } } }
        add(.ribbon(bed, 6.4, y: C.floor + 0.15).marked(1), Way("thing_corner", "canyon_floor", both: true)); add(plain.marked(0), Way("thing_corner", "canyon_floor", both: true)); add(.ribbon(bed, 4, y: C.floor + 0.3), Way("thing_corner", "canyon_river", both: true))
        add(.ridge(r: 330, center: (0, 0), foot: -20, steps: 520) { f, _, _ in 2 + 26 * smooth(0.02, 0.1, hills(f * 40 + 3, 2, 1)) + 15 * smooth(0.1, 0.16, hills(f * 62 + 9, 7, 1)) }, Way("thing_corner", "canyon_tables", both: true))

        // A few hard plants, and one tree that grew out of the wall and thought better of it.
        let hard: [(x: Double, z: Double, s: Double, stalk: Double, y: Double?)] = [(1.1, 0.75, 0.3, 0, nil), (-1.5, -2.05, 0.3, 0, nil), (-4, -1.9, 0.5, 2.7, nil), (-3.5, -2.6, 0.3, 0, nil), (-4.6, 5.2, 0.55, 0, nil), (2.3, 5.4, 0.4, 0, nil), (-1.05, -12.4, 0.7, 3, 0.02), (5.2, -29.5, 1.2, 4.6, 0.02), (5.6, -33, 0.9, 0, 0.02)]
        add(.together(hard.flatMap { q in Mesh.agave(q.s, q.x * 7 + q.z, stalk: q.stalk).map { $0.two("#ffffff", "#ffffff", at: V3(q.x, q.y ?? land.y(q.x, q.z) - 0.02, q.z)) } }), Way("thing_corner", "canyon_leaf", shadow: "paper_shadow", both: true), shadow: .still, mirrored: true)
        let bough = [V3(-4.35, 1.5, -6.4), V3(-3.5, 1.35, -6.1), V3(-2.75, 1.75, -5.9), V3(-2.3, 2.55, -6), V3(-1.75, 2.95, -6.1)]
        add(.together([Mesh.limb(bough, 0.2, 0.06, n: 14, around: 7), .limb([bough[2], V3(-2.5, 1.95, -5.5), V3(-1.9, 2.05, -5.3)], 0.1, 0.03, n: 8, around: 6)].map { $0.two("#ffffff", "#ffffff") }), Way("thing_corner", "canyon_bough", shadow: "paper_shadow"), shadow: .still, mirrored: true)
        add(.together([(-1.7, 3.05, -6.1, 0.75), (-2.35, 2.95, -6.2, 0.5), (-1.15, 2.8, -6, 0.42), (-1.8, 2.12, -5.3, 0.42)].map { x, y, z, r in Mesh.sphere(1, 16, 9).two("#ffffff", "#ffffff", at: V3(x, y, z), size: V3(r, r * 0.36, r * 0.7)) }), Way("canyon_crown_corner", "canyon_crown", shadow: "canyon_crown_shadow"), shadow: .still, mirrored: true)
        add(.disc(r: 1.25, at: V3(C.pool.x, C.level, C.pool.z)), Way("thing_corner", "pool_water", clear: true))

        each(tower.mesh, Way("canyon_tower_corner", "canyon_rock"), 1); each(Motes.mesh(0.011), Motes.way, 3); each(.bird, Flock.way, 3)
        var r = Chance(7), s = Setting(Canyon(&r)); s.far = 42; s.tilt = 0.075; s.meshes = meshes; s.void = { x, z in inside(x, z) < 0 || z > 30 || z < -11 }
        s.growths = [Growth([.init(shape: Sprout(blades: 5, bend: 2, wide: 0.026, spread: 0.07, lean: (0.1, 0.5), seed: 4), to: 10, per: 5, kept: 150), .init(shape: Sprout(blades: 5, bend: 1, wide: 0.03, spread: 0.1, seed: 8), to: 22, per: 5, kept: 300)], square: 2.6, seed: 5) { x, z in
            let i = inside(x, z); return i < 0.12 || z < -10 ? 0 : smooth(0.16, 0.3, hills(x * 0.55 + 7, z * 0.55, 2)) * smooth(1.1, 0.5, i) * 1.6 * clamp(1 - bowl(x, z) * 3)
        }]
        s.pieces = pieces + [Piece(Way("canyon_grass_corner", "canyon_grass", both: true), .plants(0))]

        var p = Place(c, land, s, heal: 24); p.band = 0.125; p.disc = 0.62; p.side = 0.02; p.blocks = [V3(C.pool.x, C.pool.z, 0.5), V3(-4, -1.9, 0.4)]
        // Nobody falls off. Where the ledge gets too narrow to turn round, nobody goes.
        p.hold = { x, z, r in let z = clamp(z, -3.2, 26), lo = foot(z) + r, hi = edge(z) - min(r * 1.6, 0.75); return (clamp(x, lo, max(lo, hi)), z) }
        // The ontology's places here. The four of Wind country have a place as well, until life itself knows that there are others.
        let ledgeAt = Corner(x: -0.7, z: -0.1, face: nil, side: nil, r: 1.3), pool = Corner(x: -1.88, z: 0.26, face: -0.66, side: nil, r: 0), hang = Corner(x: -2.6, z: -1.5, face: nil, side: nil, r: 0.2), thorns = Corner(x: -3.3, z: 4.4, face: nil, side: nil, r: 0.5)
        p.spots = ["PlaceKind_Ledge": ledgeAt, "PlaceKind_SeepPool": pool, "PlaceKind_StoneSteps": .init(x: -0.4, z: 7.5, face: nil, side: nil, r: 0.8), "PlaceKind_ThornGarden": thorns, "PlaceKind_Overhang": hang,
            "PlaceKind_Clearing": ledgeAt, "PlaceKind_StreamBank": pool, "PlaceKind_Thicket": thorns, "PlaceKind_Den": hang]
        return p
    }
}

extension Mesh {
    /// A ribbon along a line, flat on the floor.
    static func ribbon(_ l: Canyon.Line, _ w: Double, y: Double) -> Mesh {
        var m = Mesh()
        for (i, q) in l.enumerated() {
            let a = l[max(0, i - 1)], b = l[min(l.count - 1, i + 1)], dx = b.x - a.x, dz = b.z - a.z, d = (dx * dx + dz * dz).squareRoot(), W = w * (0.8 + 0.5 * hills(Double(i) * 0.31, w, 2))
            m.vertices += [V3(q.x - dz / d * W, y, q.z + dx / d * W), V3(q.x + dz / d * W, y, q.z - dx / d * W)].map { Vertex($0, V3(0, 1, 0)) }; if i > 0 { let o = UInt32(i * 2); m.indices += [o - 2, o - 1, o, o - 1, o + 1, o] }
        }
        return m
    }
    /// A hard plant: a star of thick blades, each with a keel, and sometimes one tall stalk, for once in its life.
    static func agave(_ size: Double, _ seed: Double, stalk: Double) -> [Mesh] {
        var star = Mesh(); let n = 15
        for i in 0..<n {
            let k = Double(i) / Double(n), a = Double(i) * 2.4 + seed, up = mix(0.25, 1.25, k), l = size * mix(1, 0.72, k), w = size * 0.13, c = cos(up), s = sin(up)
            func at(_ t: Double, _ x: Double, _ h: Double) -> V3 { let r = t * l * c + 0.03 * size, y = t * l * s - 0.16 * l * t * t + h; return V3(cos(a) * r - sin(a) * x, y, sin(a) * r + cos(a) * x) }
            let A = at(0, -w * 0.7, 0), B = at(0, w * 0.7, 0), C = at(0.45, -w, 0.05 * size), D = at(0.45, w, 0.05 * size), K0 = at(0, 0, -0.05 * size), K = at(0.45, 0, -0.03 * size), T = at(1, 0, 0)
            for p in [A, K0, C, K0, K, C, K0, B, K, B, D, K, C, K, T, K, D, T] { star.indices.append(UInt32(star.vertices.count)); star.vertices.append(Vertex(p)) }
        }
        var out = [star.flat()]; guard stalk > 0 else { return out }
        out.append(limb([.zero, V3(0.04 * stalk, stalk * 0.5, 0), V3(0.02 * stalk, stalk, 0)], size * 0.06, size * 0.03, n: 6, around: 5, knots: 0))
        for i in 0..<6 {
            let t = Double(i) / 5, a = Double(i) * 2.4, l = size * mix(0.5, 0.14, t)
            out.append(together([sphere(1, 7, 4).two("#ffffff", "#ffffff", at: V3(cos(a) * l * 0.7 + 0.03 * stalk, stalk * mix(0.6, 1, t), sin(a) * l * 0.7), turnY: -a, size: V3(l * 0.55, size * 0.07, l * 0.34))]))
        }
        return out
    }
}
