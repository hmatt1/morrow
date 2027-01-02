// One goes by oneself, to any place of the country. A tap on something in the distance that belongs to another place answers as always, and then one walks there: low
// through the grass, in a few seconds, without a cut, and a drag looks round on the way. Nobody has to come along. Whoever lives there goes on with what life says.
//
//   world.meant(finger)     which other place that is, if it is one
//   Trip                    the eye on its way there
//   Away                    where one stands then, as long as one isn't with whoever lives there
//   Treads                  how one sees where one can go: flat stones from place to place, in every country
//
// What is asked of life is in Encounter.swift, "Going by oneself": that one has walked there (`Request.walks`), and nothing of anybody else.
import Foundation

/// Where one has gone by oneself.
struct Away: Sendable {
    /// at: what one looks at there. yaw: from which side.
    struct Stand: Sendable { let place: String, at: V3; var yaw: Double }
    /// Nil: one is with whoever lives there, and the eye goes after them.
    var stand: Stand?
    /// When they were called from here, as long as nobody knows what came of it.
    var called: Double?
    /// Since when somebody near by is out of the picture; and whether a finger has turned the view here, for then it stays as that wants it.
    var missed: Double?, turned = false
    /// When nothing had come of a call from here.
    var vain = -99.0
    /// Whoever is coming stops there, so that all of them is in the picture, and the eye goes so far back for the rest.
    var stops: V3?, back = near
    /// How far off the eye is from where one stands by oneself.
    static let near = 5.4
    /// Another country: where a tap would lead, and where one is on the way to. And where one has come in to this one (Beyond.swift).
    var wants: String?, leaves: String?, gate: V3?
    /// So near to each other nobody is alone.
    static let apart = 3.5
}

/// The eye on its way. The camera (`Follow`) is where it is to arrive from the beginning, and keeps its law there; this only says where the eye is meanwhile. So it
/// ends exactly in what the camera sees then, also if that has moved.
struct Trip: Sendable {
    private let from: Eye, way: [V3], reached: [Double], long, lasts, yaw, pitch, heading: Double
    private var age = 0.0, turned = 0.0, tipped = 0.0, end: Double?
    /// How high over the ground it goes, and how far behind the place where one is on the way.
    static let low = 0.55, behind = 1.3

    /// way: over the ground, from what one looks at now to what one will look at. lasts: seconds, if that isn't to go by how far it is.
    init(_ e: Eye, along way: [V3], lasts: Double? = nil) {
        from = e; self.way = way; var l = [0.0]; for (p, q) in zip(way, way.dropFirst()) { l.append(l[l.count - 1] + hypot(q.x - p.x, q.z - p.z)) }; reached = l; let all = l[l.count - 1]; long = all
        let y = atan2(e.back.x, e.back.z), z = way[way.count - 1]; yaw = y; pitch = asin(clamp(e.back.y, -1, 1)); heading = all > 2.5 ? atan2(e.at.x - z.x, e.at.z - z.z) : y; self.lasts = lasts ?? clamp(1.5 + (all + max(0, hypot(e.at.x - way[0].x, e.at.z - way[0].z) - 5)) / 2.3, 2, 7)
    }
    var isOver: Bool { age >= lasts }
    var share: Double { age / lasts }
    /// A finger turns it, as `Follow.drag` does.
    mutating func drag(_ dx: Double, _ dy: Double) { turned -= dx * 0.0062; tipped += dy * 0.0036 }

    private func point(_ far: Double) -> V3 {
        guard let i = reached.lastIndex(where: { $0 <= far }), i + 1 < way.count else { return way[way.count - 1] }
        let l = reached[i + 1] - reached[i]; return l < 1e-9 ? way[i + 1] : way[i] + (way[i + 1] - way[i]) * ((far - reached[i]) / l)
    }
    /// Round the upright.
    private static func turn(_ v: V3, _ a: Double) -> V3 { V3(v.x * cos(a) + v.z * sin(a), v.y, v.z * cos(a) - v.x * sin(a)) }

    /// to: what the camera sees where it arrives. calm: somebody gets dizzy, so it stays as high as it is. floor: how high the ground is, or the water over it.
    mutating func step(_ dt: Double, to: Eye, calm: Bool, _ floor: (Double, Double) -> Double) -> Eye {
        age = min(lasts, age + dt); let s = age / lasts, sets = smooth(0, 0.3, s), comes = smooth(0.4, 1, s), under = sets * (1 - comes), a = way[0], z = way[way.count - 1], on = point(long * smooth(0, 1, s))
        // It looks where it goes, and then as one looks there. Always the short way round, and the same way all the time.
        let last = atan2(to.back.x, to.back.z), k = short(heading - yaw), was = end ?? yaw + k, ends = was + short(last - turned - was); end = ends
        let y = yaw + k * sets + (ends - yaw - k) * comes + turned
        let flat = smooth(1.5, 6, long), tilt = clamp(mix(mix(pitch, 0.03, sets * flat), asin(clamp(to.back.y, -1, 1)), comes) + tipped * (1 - comes), -0.9, 0.9)
        // How far it is from what it looks at: as it was, then close, then as it will be, and it goes round that like the camera does.
        let first = Self.turn(V3(from.at.x - a.x, from.at.y - floor(a.x, a.z), from.at.z - a.z), y - yaw), after = Self.turn(V3(to.at.x - z.x, to.at.y - floor(z.x, z.z), to.at.z - z.z), y - last); var off = first * (1 - comes) + after * comes
        let near = smooth(4, 10, long) * under; off.x += (sin(y) * Self.behind - off.x) * near; off.z += (cos(y) * Self.behind - off.z) * near
        if !calm { off.y += (Self.low + 0.012 * sin(age * 11) - off.y) * flat * under }
        var e = V3(on.x + off.x, floor(on.x, on.z) + off.y, on.z + off.z); let least = min(0.35, from.at.y - floor(from.at.x, from.at.z), to.at.y - floor(to.at.x, to.at.z)); e.y = max(e.y, floor(e.x, e.z) + least)
        var n = to; n.look(from: e, to: e - V3(sin(y) * cos(tilt), sin(tilt), cos(y) * cos(tilt))); return n
    }
}
/// The short way round.
func short(_ a: Double) -> Double { atan2(sin(a), cos(a)) }

extension World {
    /// The country's own places, by their names in the ontology, always in the same order.
    public var ownPlaces: [String] { (Nature.all.homes[place.country.id].map { Array($0.places.keys) } ?? Array(place.spots.keys)).sorted().filter { spot($0) != nil } }
    private func off(_ name: String, _ x: Double, _ z: Double) -> Double { spot(name).map { hypot($0.x - x, $0.z - z) } ?? .infinity }
    /// The one of them that lies nearest to there, if that is near enough.
    func nearest(_ x: Double, _ z: Double, within r: Double = .infinity) -> String? { ownPlaces.min { off($0, x, z) < off($1, x, z) }.flatMap { off($0, x, z) < r ? $0 : nil } }
    /// Life and older data know some of them by the name of one in Wind country.
    func real(_ name: String) -> String { ownPlaces.contains(name) ? name : spot(name).flatMap { nearest($0.x, $0.z) } ?? name }
    /// The ground, or the water over it.
    func floor(_ x: Double, _ z: Double) -> Double { max(place.land.y(x, z), water(x, z) ?? -.infinity) }

    /// To which other place whatever a finger is on belongs, 0 to 1 from the picture's left and its top: to the one it stands at, or, in the distance, to the one that lies
    /// before it or behind it. here: what one looks at now, and in which of them that is. alone: nobody is there who could be called, so the land leads to whichever place is near. Nil: to none, or to what one could reach from here.
    func meant(_ p: (x: Double, y: Double), from here: V3, in stands: String?, alone: Bool = false) -> String? {
        let o = follow.eye.at; guard let t = met(p) else { return nil }; let flat = V3(t.x - o.x, 0, t.z - o.z), far = length(flat); guard far > 0.3 else { return nil }
        let w = flat / far, near = hypot(t.x - here.x, t.z - here.z), us = (here.x - o.x) * w.x + (here.z - o.z) * w.z; var best: String?, least = Double.infinity
        for n in ownPlaces where n != stands {
            guard let c = spot(n) else { continue }; let apart = hypot(c.x - here.x, c.z - here.z), at = hypot(c.x - t.x, c.z - t.z), x = c.x - o.x, z = c.z - o.z; guard apart > 0.5 else { continue }
            let along = x * w.x + z * w.z, aside = abs(w.x * z - w.z * x); var cost = Double.infinity
            if at < min(apart * 0.5, 1.6) { cost = at * 0.3 } else if near > 2.4, along > 1, along > us - 0.5 {
                let q = aside + (far < along ? 0.5 * (along - far) : 0.04 * (far - along)); if q < 0.9 + 0.1 * along { cost = 0.5 + q }
            }
            if alone, near > 1.2, at < 4 { cost = min(cost, 3 + at) }
            if cost < least { least = cost; best = n }
        }
        // Out of the country only by what lies right at the end of such a way, or about there.
        for b in borders {
            let at = hypot(b.at.x - t.x, b.at.z - t.z), x = b.at.x - o.x, z = b.at.z - o.z, along = x * w.x + z * w.z, aside = abs(w.x * z - w.z * x); var cost = Double.infinity
            if at < 1.2 { cost = at * 0.3 } else if near > 2.4, along > 1, along > us - 0.5 { let q = aside + (far < along ? 0.6 * (along - far) : 0.1 * (far - along)); if q < 0.5 + 0.05 * along { cost = 0.55 + q } }
            if cost < least { least = cost; best = Border.mark + b.to }
        }
        return best
    }
    /// Where a finger meets something that stays where it is.
    private func met(_ p: (x: Double, y: Double)) -> V3? {
        if let q = asked(at: p) { return ["sky", "moon", "own"].contains(q.name) || q.id != nil || [Matter.beast, .steam, .star, .disc, .cloud].contains(q.matter) ? nil : q.at }
        let o = follow.eye.at, d = follow.ray(p.x, p.y), g = place.land.hit(o, d), wide = follow.eye.aspect
        // What the country has an answer of its own for, such as a seed head, is for that.
        let thing = own({ q in let s = follow.seen(q); return s.far > 0 ? hypot((p.x - s.x) * wide, p.y - s.y) * 1000 : .infinity }, g.map { Spot($0.x, $0.z) }); if let thing, thing < Self.over { return nil }
        guard let w = theScenery?.wall(o, d, place.land)?.at else { return g }; return g.map { length($0 - o) < length(w - o) ? $0 : w } ?? w
    }

    /// A way over the ground that goes round stones, trees and water, and never over an edge.
    func route(_ a: V3, _ b: V3, wide: Double = 0.3) -> [V3] {
        let blocks = place.blocks
        func round(_ a: V3, _ b: V3, _ left: Int) -> [V3] {
            let d = V3(b.x - a.x, 0, b.z - a.z), l = length(d); guard left > 0, l > 0.2 else { return [] }; let w = d / l, side = V3(w.z, 0, -w.x); var by: V3?, most = 0.0
            for c in blocks {
                let q = c.z + wide, x = c.x - a.x, z = c.y - a.z, along = x * w.x + z * w.z, off = x * side.x + z * side.z, deep = q - abs(off)
                guard along > 0.05, along < l - 0.05, deep > most, hypot(x, z) > q, hypot(c.x - b.x, c.y - b.z) > q else { continue }
                most = deep; by = V3(c.x, 0, c.y) + side * ((off > 0 ? -1 : 1) * (q + 0.05))
            }
            guard let by else { return [] }; return round(a, by, left - 1) + [by] + round(by, b, left - 1)
        }
        let corners = [V3(a.x, 0, a.z)] + round(a, b, 4) + [V3(b.x, 0, b.z)]; var l = [corners[0]]
        for (p, q) in zip(corners, corners.dropFirst()) { let n = max(1, Int((length(q - p) / 0.25).rounded(.up))); for i in 1...n { l.append(p + (q - p) * (Double(i) / Double(n))) } }
        for _ in 0..<3 where l.count > 2 { let was = l; for i in 1..<(l.count - 1) { l[i] = (was[i - 1] + was[i] * 2 + was[i + 1]) / 4 } }
        return l.map { let q = free($0.x, $0.z, wide); return V3(q.x, 0, q.z) }
    }
    /// From which side one looks there as one arrives: as one always does, if that is about how one comes; else as one comes, so that nobody is turned round. Not from behind a rock.
    /// sees: from there one would see whoever is near by, and that goes first.
    func arrives(_ p: V3, _ usual: Double, far: Double, sees: Double? = nil) -> Double {
        let e = follow.eye, y = floor(p.x, p.z) + 0.5, came = far > 2.5 ? atan2(e.at.x - p.x, e.at.z - p.z) : atan2(e.back.x, e.back.z), want = sees ?? (far > 2.5 && abs(short(usual - came)) < 1.1 ? usual : came)
        func clear(_ a: Double) -> Bool { let q = V3(p.x + sin(a) * 5.2, y + 0.9, p.z + cos(a) * 5.2); return place.land.y(q.x, q.z) < q.y + 1.5 && place.hides(q, [V3(p.x, y, p.z)]) == 0 }
        for i in 0...8 { for s in [1.0, -1] { let a = want + 0.35 * Double(i) * s; if clear(a) { return a } } }; return want
    }
    /// Paths between its places: from each to those that no other one lies between.
    var paths: [[V3]] {
        let l = ownPlaces.compactMap { spot($0) }.map { V3($0.x, 0, $0.z) }; var all: [[V3]] = []
        for i in l.indices { for j in l.indices where j > i {
            let d = length(l[i] - l[j]); var between = d < 1; for k in l.indices where k != i && k != j { if max(length(l[i] - l[k]), length(l[j] - l[k])) < d - 1e-6 { between = true } }
            if !between { all.append(route(l[i], l[j])) }
        } }
        return all
    }
}

/// Flat stones, as somebody lays them who walks there often. They lead from place to place in every country, and are drawn like what lives there.
struct Treads: Sendable {
    /// Four rows each, as `There.rows`, and where they lie: x, z, how wide.
    private(set) var rows: [F4] = [], under: [V3] = []
    /// Those that stand upright, at the end of a way out of the country (Beyond.swift).
    var posts: [F4] = []
    static let most = 116, every = 0.42
    /// In which pair of tones: one that the country tells its shaders anyway, and that stands out from its ground. Which set (see `There.tell`), and which pair in it.
    static let tone: [String: (set: Int, pair: Int)] = ["wind": (5, 0), "tide": (0, 0), "marsh": (2, 2), "canyon": (5, 0), "snow": (2, 0), "wood": (2, 2), "heath": (2, 2), "rain": (2, 2), "bones": (2, 1), "high": (5, 1)]

    init() {}
    /// Nobody lays a blanket on a stone: those under it are taken away.
    mutating func clear(_ x: Double, _ z: Double, _ r: Double) { for i in under.indices.reversed() where hypot(under[i].x - x, under[i].y - z) < r + under[i].z { under.remove(at: i); rows.removeSubrange((i * 4)..<(i * 4 + 4)) } }
    /// lies: how high a stone lies there. Nil: one wouldn't put any there.
    init(_ paths: [[V3]], _ id: String, lies: (Double, Double) -> Double?) {
        let t = Self.tone[id] ?? (5, 0), tone = Float(Double(t.set * There.tones + t.pair) / Double(There.tones)); var r = Chance(53)
        for p in paths {
            var gone = 0.0, next = 0.55, n = 0; var all = 0.0; for (a, b) in zip(p, p.dropFirst()) { all += length(b - a) }
            for (a, b) in zip(p, p.dropFirst()) {
                let d = b - a, l = length(d); guard l > 1e-6 else { continue }
                while next <= gone + l, next < all - 0.5 {
                    let side = (n % 2 == 0 ? 1 : -1) * r.next(0.05, 0.12), q = a + d * ((next - gone) / l) + V3(d.z, 0, -d.x) * (side / l), size = r.next(0.1, 0.155), turn = Turn(axis: V3(0, 1, 0), angle: r.next(0, 6.283)); n += 1; next += Self.every * r.next(0.85, 1.15)
                    guard under.count < Self.most, let y = lies(q.x, q.z) else { continue }; under.append(V3(q.x, q.z, size * 1.5)); rows += [row(V3(q.x, y, q.z), size), F4(turn.v), .zero, F4(tone, 0, 0, 0)]
                }
                gone += l
            }
        }
    }
}
extension Mesh {
    /// One of them: about 1 to each side, most of it in the ground.
    static let tread: Mesh = {
        let r = [1, 0.86, 1.04, 0.9, 1.08, 0.82]; func at(_ i: Int, _ k: Double, _ y: Double) -> V3 { let a = Double(i % 6) / 6 * 2 * .pi, far = r[i % 6] * k; return V3(sin(a) * far, y, cos(a) * far) }
        var l = [leaf((0..<6).map { at($0, 0.86, 0.42) }).cut(0)]; for i in 0..<6 { l.append(leaf([at(i, 1.05, -0.5), at(i + 1, 1.05, -0.5), at(i + 1, 0.86, 0.42), at(i, 0.86, 0.42)]).cut(0)) }; return one(l)
    }()
}
