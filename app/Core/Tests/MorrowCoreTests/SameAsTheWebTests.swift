// The Swift version has to come to the numbers of the web version (numbers.json, written by app/tools/web.mjs), to four decimals or better.
import Foundation
import Testing
@testable import MorrowCore

struct Numbers: Decodable {
    struct Shape: Decodable { let vertices: Int, triangles, positions, normals, colors, shades: Double }
    struct Clouds: Decodable { let count: Int, at, ball: Double }
    struct Planted: Decodable { let eye: [Double], fov, aspect: Double, squares: Int, key: String, plants: [Int], sums: [Double] }
    struct Blade: Decodable { let vertices: Int, indices: [UInt32], positions, high: Double }
    struct Gusts: Decodable { let wind, at, gust, way: [Double] }
    struct Land: Decodable {
        let y, normal: [Double], slopes: Double, land: Shape, ridges: [Shape], worn: Double, clouds: Clouds, colors: [String: Colored]
        let still: [Shape]?, blocks: [Double]?, planted: [Planted]?, blades: [Blade]?, wind: [Double]?, windUniforms: Gusts?, follow: [Double]?
        let crust: [Double]?, near: [Double]?, map, points: Double?
    }
    enum Colored: Decodable {
        case number(Double), color([Double])
        init(from d: Decoder) throws { let c = try d.singleValueContainer(); if let n = try? c.decode(Double.self) { self = .number(n) } else { self = .color(try c.decode([Double].self)) } }
    }
    struct Moment: Decodable { let shadeMatrix, ownMatrix, sun, wind, windAt, drift: [Double], time: Double, planted: [Int] }
    let random, hash, wander, rough, hills, spring: [Double], places: [[Double]], wind, heath: Land, moments: [String: Moment]
    static let web: Numbers = try! JSONDecoder().decode(Numbers.self, from: Data(contentsOf: Bundle.module.url(forResource: "numbers", withExtension: "json")!))
}
let web = Numbers.web, wind = Place.make("wind"), heath = Place.make("heath")

func same(_ a: [Double], _ b: [Double], _ off: Double = 1e-5, _ at: SourceLocation = #_sourceLocation) {
    #expect(a.count == b.count, sourceLocation: at)
    for (x, y) in zip(a, b) { #expect(abs(x - y) <= off * max(1, abs(y)), "\(a) is not \(b)", sourceLocation: at) }
}
/// The sum that web.mjs makes of a long list.
func sum(_ l: [Float]) -> Double { var s = 0.0; for (i, v) in l.enumerated() { s += Double(v) * Double(i % 97 + 1) }; return s / Double(l.count) }
func four(_ v: [F4]) -> [Float] { v.flatMap { [$0.x, $0.y, $0.z, $0.w] } }

@Suite struct Chances {
    @Test func random() { var r = Chance(7); same((0..<12).map { _ in r.next() }, web.random, 1e-8) }
    @Test func places() {
        same(web.places.map { hash($0[0], $0[1]) }, web.hash, 1e-8); same(web.places.map { wander($0[0], $0[1]) }, web.wander, 1e-7)
        same(web.places.map { rough($0[0], $0[1]) }, web.rough, 1e-7); same(web.places.map { hills($0[0], $0[1], 3) }, web.hills, 1e-7)
    }
    @Test func springs() {
        var s = Spring(1, hz: 2, damp: 0.4), t = Spring(-1, hz: 0.34, damp: 1), a: [Double] = []
        for i in 0..<90 { s.step(1 / 60, 3); t.step(1 / 60, 2); if i % 30 == 29 { a += [s.x, t.x] } }
        same(a, web.spring, 1e-8)
    }
}

@Suite struct Lands {
    func check(_ p: Place, _ w: Numbers.Land) {
        same(web.places.map { p.land.y($0[0], $0[1]) }, w.y); same(web.places.flatMap { q -> [Double] in let n = p.land.normal(q[0], q[1]); return [n.x, n.y, n.z] }, w.normal)
        same([sum(p.land.slopes())], [w.slopes], 1e-4)
        shape(p.meshes[p.items.first { $0.surface == .windGround || $0.surface == .heathGround }!.mesh!], w.land)
        for (i, r) in p.items.filter({ $0.surface == .ridge }).enumerated() { shape(p.meshes[r.mesh!], w.ridges[i]) }
        var four = [Float](); for i in 0..<(Tracks.n * Tracks.n) { four += [Float(p.tracks.bytes[i * 2]), Float(p.tracks.bytes[i * 2 + 1]), 0, 0] }
        same([sum(four)], [w.worn], 1e-3)
        #expect(p.clouds.count == w.clouds.count); same([sum(MorrowCoreTests.four(p.clouds.map(\.0))), sum(MorrowCoreTests.four(p.clouds.map(\.1)))], [w.clouds.at, w.clouds.ball])
    }
    func shape(_ m: Mesh, _ w: Numbers.Shape) {
        #expect(m.vertices.count == w.vertices && Double(m.indices.count / 3) == w.triangles)
        same([sum(m.vertices.flatMap { [$0.x, $0.y, $0.z] }), sum(m.vertices.flatMap { [$0.nx, $0.ny, $0.nz] })], [w.positions, w.normals], 1e-4)
        same([sum(m.vertices.flatMap { [$0.r, $0.g, $0.b] }), sum(m.vertices.flatMap { [$0.r2, $0.g2, $0.b2] })], [w.colors, w.shades], 1e-4)
    }
    @Test func windCountry() { check(wind, web.wind) }
    @Test func emberHeath() { check(heath, web.heath) }
    @Test func treeAndStones() {
        for (i, s) in wind.items.filter({ $0.shadow == .still }).enumerated() { shape(wind.meshes[s.mesh!], web.wind.still![i]) }
        same(wind.blocks.flatMap { [$0.x, $0.y, $0.z] }, web.wind.blocks!)
    }
    @Test func crust() {
        let c = heath.crust!
        same(web.places.flatMap { p -> [Double] in let q = c.at(p[0], p[1]); return [q.d, q.id] }, web.heath.crust!, 1e-8); same(c.near(0.3, -0.9).prefix(4).flatMap { [$0.x, $0.y, $0.z] }, web.heath.near!, 1e-8)
        let m = c.map(); same([sum((0..<(m.count / 2)).flatMap { [Float(m[$0 * 2]), Float(m[$0 * 2 + 1]), 0, 255] }), sum(c.points())], [web.heath.map!, web.heath.points!])
    }
}

@Suite struct Grass {
    @Test func blades() {
        for (s, w) in zip(wind.shapes, web.wind.blades!) {
            #expect(s.corners.count == w.vertices && Array(s.indices.prefix(w.indices.count)) == w.indices)
            same([sum(s.corners.flatMap { [$0.x, $0.y, $0.z] }), sum(s.corners.map(\.w))], [w.positions, w.high])
        }
    }
    /// The close blades stand exactly where the others do, only with more joints.
    @Test func closeBladesAreTheSame() {
        let few = wind.shapes[0].corners, many = wind.shapes[3].corners; #expect(few.count == 6 * 7 && many.count == 6 * 13)
        for b in 0..<6 { for (i, j) in [(0, 0), (1, 1), (2, 4), (3, 5), (4, 8), (5, 9), (6, 12)] { let d = few[b * 7 + i] - many[b * 13 + j]; #expect((d * d).sum() < 1e-10) } }
    }
    @Test func squares() {
        for w in web.wind.planted! {
            var eye = Eye(); eye.look(from: V3(w.eye[0], w.eye[1], w.eye[2]), to: V3(w.eye[3], w.eye[4], w.eye[5])); eye.fov = w.fov; eye.aspect = w.aspect
            let keys = wind.planting.seen(eye, wind.land); #expect(keys.map { "\($0.lod),\($0.i),\($0.j);" }.joined() == w.key)
            for l in 0..<3 {
                let all = keys.filter { $0.lod == l }.flatMap { wind.planting.plant($0) }
                #expect(all.count == w.plants[l]); same([sum(four(all))], [w.sums[l]])
            }
        }
    }
    @Test func aSquareKeepsItsPlaceAndNoneShareOne() {
        var p = wind.planting, eye = Eye(), held: [Int: Int] = [:]
        for i in 0..<400 {
            let a = Double(i) * 0.05; eye.look(from: V3(a * 3, 2, a), to: V3(a * 3 + sin(a), 1.8, a + cos(a)))
            let ranges = p.look(eye, wind.land); for f in p.taken() { held[f.start] = f.plants.count; #expect(f.start + f.plants.count <= p.capacity) }
            #expect(Set(ranges.map(\.start)).count == ranges.count && ranges.count == p.seen(eye, wind.land).count)
            #expect(ranges.allSatisfy { held[$0.start] == $0.count })
        }
    }
}

@Suite struct Moving {
    @Test func windAndGust() {
        var w = Wind(wind.country.wind), l: [Double] = []
        for i in 0..<600 {
            if i == 420 { w.gust(x: -5, z: -3, dx: 1, dz: 0.3, power: 1.1) }
            w.step(1 / 60); if i % 120 == 119 { let a = w.at(0.4, -1.2), b = w.at(6, -5); l += [a.x, a.z, b.x, b.z] }
        }
        same(l, web.wind.wind!, 1e-7); var f = Frame(); w.tell(&f); let u = web.wind.windUniforms!
        func d(_ v: F4) -> [Double] { [Double(v.x), Double(v.y), Double(v.z), Double(v.w)] }
        same(d(f.wind), u.wind); same(Array(d(f.wind_moved).prefix(2)), u.at); same(d(f.gust.0), u.gust); same(Array(d(f.gust_way.0).prefix(2)), u.way)
    }
    @Test func camera() {
        var f = Follow(), l: [Double] = []; f.pitch = 0.075; f.slack = 0.3; f.lead = 0.2; f.rise = 0.45
        for i in 0..<900 {
            let t = Double(i) / 60, x = 0.4 + 0.5 * t
            f.step(1 / 60, .init(at: V3(x, wind.land.y(x, -1.2) + 0.4, -1.2 - 0.3 * t), speed: 0.58, heading: 2.11), wind.land, near: 4.6, side: -0.08, instant: i == 0)
            if i % 300 == 299 { let e = f.eye.at; l += [e.x, e.y, e.z] }
        }
        same(l, [0, 6, 12].flatMap { web.wind.follow![$0..<($0 + 3)] }, 1e-6)
    }
    @Test func colors() {
        for (p, w) in [(wind, web.wind), (heath, web.heath)] {
            let h = p.country.at(0.3), names = Dictionary(uniqueKeysWithValues: Mirror(reflecting: h).children.map { ($0.label!, $0.value as! F4) })
            for (n, c) in w.colors { if case .color(let c) = c, let mine = names[n == "slab" ? "ridge" : n == "slab2" ? "ridge2" : n] { same([Double(mine.x), Double(mine.y), Double(mine.z)], c) } }
            if case .number(let d)? = w.colors["dim"] { same([Double(h.dim_moon_heat.x)], [d]) }
        }
    }
    /// Time alone gives the web version's wind, sun and shadows at each moment.
    @Test func moments() {
        #expect(Moment.all.count == 5)
        for m in Moment.all {
            let w = web.moments[m.name]!, place = m.country == "wind" ? wind : heath; var world = World(place, m); let p = world.picture(m.aspect), f = p.frame
            func d(_ v: F4) -> [Double] { [Double(v.x), Double(v.y), Double(v.z), Double(v.w)] }
            same(d(f.wind), w.wind); same(Array(d(f.wind_moved).prefix(2)), w.windAt); same(Array(d(f.drift_world_fear).prefix(2)), w.drift); same(Array(d(f.sun).prefix(3)), w.sun); same([Double(f.eye_time.w)], [w.time])
            if m.country == "wind" { #expect((0..<3).map { l in p.plants.filter { $0.shape == l }.reduce(0) { $0 + $1.count } } == w.planted) }
            for (mine, theirs) in [(f.to_shade, w.shadeMatrix), (f.to_own, w.ownMatrix)] { // the same, but for OpenGL's depth from -1 to 1
                for (i, c) in [mine.a, mine.b, mine.c, mine.d].enumerated() { let t = theirs[(i * 4)..<(i * 4 + 4)].map { $0 }; same([Double(c.x), Double(c.y), Double(c.z)], [t[0], t[1], t[2] * 0.5 + t[3] * 0.5], 1e-4) }
            }
        }
    }
    @Test func theBallWalksAndTheListIsComplete() {
        for place in [wind, heath] {
            var w = World(place, hour: 0.6), far = 0.0, shades = 0; let start = w.picture(0.46).frame.ball
            for _ in 0..<1800 {
                w.step(1 / 60); let p = w.picture(0.46), b = p.frame.ball; shades += p.shade ? 1 : 0
                far = max(far, Double(abs(b.x - start.x))); #expect(b.x.isFinite && abs(Double(b.y) - place.land.y(Double(b.x), Double(b.z)) - World.radius) < 1e-4)
                let e = V3(Double(p.frame.eye_time.x), Double(p.frame.eye_time.y), Double(p.frame.eye_time.z)); #expect(length(e - V3(Double(b.x), Double(b.y), Double(b.z))) < 9)
            }
            #expect(far > 3 && shades < 20); #expect(w.picture(0.46).items.map(\.surface).suffix(2) == [.sky, .clouds])
        }
    }
}

/// A test that stands for the game has to look like it: sky and hills above, and nothing between us and the ball.
@Test func theCameraSeesSkyHillsAndTheBall() {
    for place in [wind, heath] {
        var w = World(place)
        for i in 0..<(90 * 60) {
            w.step(1 / 60); guard i % 30 == 0 else { continue }
            let f = w.picture(0.46).frame, eye = V3(Double(f.eye_time.x), Double(f.eye_time.y), Double(f.eye_time.z)), ball = V3(Double(f.ball.x), Double(f.ball.y), Double(f.ball.z))
            let ahead = V3(Double(f.ahead.x), Double(f.ahead.y), Double(f.ahead.z)), half = length(V3(Double(f.upward.x), Double(f.upward.y), Double(f.upward.z)))
            // Where the horizon lies, 0 at the top of the picture and 1 at the bottom.
            let horizon = 0.5 - tan(asin(-ahead.y)) / half / 2
            #expect(horizon > 0.25 && horizon < 0.45, "\(place.country.id) after \(i / 60) s: \(horizon)")
            for b in place.blocks {
                let dx = ball.x - eye.x, dz = ball.z - eye.z, k = clamp(((b.x - eye.x) * dx + (b.y - eye.z) * dz) / (dx * dx + dz * dz), 0, 0.95)
                let x = eye.x + dx * k - b.x, z = eye.z + dz * k - b.y; #expect((x * x + z * z).squareRoot() > b.z, "\(place.country.id) after \(i / 60) s: a thing at \(b.x), \(b.y)")
            }
        }
    }
}

/// The shaders' Look.h has to say the same about `Frame` and `Hour` as Frame.swift.
@Test func theShadersKnowTheSameFrame() throws {
    let header = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Morrow/Look.h"), encoding: .utf8)
    func fields(_ name: String) -> [String] {
        let body = header.components(separatedBy: "struct \(name) {")[1].components(separatedBy: "};")[0]
        return body.split(separator: "\n").map { $0.components(separatedBy: "//")[0] }.joined().split(separator: ";").flatMap { line -> [String] in
            let words = line.split(whereSeparator: { " ,\t\r".contains($0) }).map(String.init); return words.isEmpty ? [] : Array(words.dropFirst())
        }
    }
    func rows(_ n: String) -> Int { n.contains("[") ? Int(n.split(separator: "[")[1].dropLast())! : 1 }
    for (name, value) in [("Hour", Hour() as Any), ("Frame", Frame() as Any)] {
        let mine = Mirror(reflecting: value).children.map { c -> String in let n = Mirror(reflecting: c.value).displayStyle == .tuple ? Mirror(reflecting: c.value).children.count : 1; return n == 1 ? c.label! : "\(c.label!)[\(n)]" }
        #expect(fields(name) == mine); _ = rows
    }
    #expect(MemoryLayout<Hour>.size == 24 * 16 && MemoryLayout<Vertex>.stride == 48)
}
