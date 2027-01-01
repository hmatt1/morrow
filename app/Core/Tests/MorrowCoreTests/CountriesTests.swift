// Every country that has a file of its own: it has to come to the numbers of the web version (Numbers/numbers-<id>.json, by app/tools/countries.mjs), its
// shaders have to know the same structs, and somebody has to be able to live there. What only one country has is tested at the end.
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

struct CountryNumbers: Decodable {
    struct Shape: Decodable { let vertices: Int, triangles, positions, normals: Double }
    struct Plants: Decodable {
        struct Shape: Decodable { let vertices: Int, indices, positions, high, kind: Double }
        struct Seen: Decodable { let eye: [Double], fov, aspect: Double, key: String, plants: [Int], sums: [Double] }
        let shapes: [Shape], seen: [Seen]
    }
    struct Moment: Decodable { let ownMatrix, sun, wind, windAt, drift: [Double], time: Double, planted: [[Int]] }
    let places: [[Double]], y, normal: [Double], slopes: Double, land: Shape, ridges: [Shape], worn: Double, landHidden: Bool?, blocks: [Double], stands: [Shape], plants: [Plants], colors: [String: [Double]], moments: [String: Moment], own: [String: [Double]]?
    static func of(_ id: String) -> CountryNumbers { try! JSONDecoder().decode(CountryNumbers.self, from: Data(contentsOf: Bundle.module.url(forResource: "numbers-" + id, withExtension: "json")!)) }
}
let made: [String: Place] = Dictionary(uniqueKeysWithValues: Countries.all.map { ($0.id, Place.make($0.id)) })
private let ids = Countries.all.map(\.id)
private func numbers(_ v: F4) -> [Double] { [Double(v.x), Double(v.y), Double(v.z), Double(v.w)] }

@Suite struct Abroad {
    @Test(arguments: ids) func itsLandIsTheSame(_ id: String) {
        let p = made[id]!, w = CountryNumbers.of(id); #expect(p.country.id == id)
        same(w.places.map { p.land.y($0[0], $0[1]) }, w.y); same(w.places.flatMap { q -> [Double] in let n = p.land.normal(q[0], q[1]); return [n.x, n.y, n.z] }, w.normal); same([sum(p.land.slopes())], [w.slopes], 1e-4)
        var four = [Float](); for i in 0..<(Tracks.n * Tracks.n) { four += [Float(p.tracks.bytes[i * 2]), Float(p.tracks.bytes[i * 2 + 1]), 0, 0] }; same([sum(four)], [w.worn], 1e-3)
        same(p.blocks.flatMap { [$0.x, $0.y, $0.z] }, w.blocks)
    }
    /// Each mesh of the web version is there, whatever it is called: found by its corners, and compared.
    @Test(arguments: ids) func itsMeshesAreTheSame(_ id: String) {
        let s = made[id]!.setting!, w = CountryNumbers.of(id)
        for shape in (w.landHidden == true ? [] : [w.land]) + w.ridges + w.stands { // some never draw the land as it is, but something else on it
            let alike = s.meshes.filter { $0.vertices.count == shape.vertices && Double($0.indices.count / 3) == shape.triangles }; #expect(!alike.isEmpty, "\(shape)")
            #expect(alike.contains { m in abs(sum(m.vertices.flatMap { [$0.x, $0.y, $0.z] }) - shape.positions) < 1e-3 && abs(sum(m.vertices.flatMap { [$0.nx, $0.ny, $0.nz] }) - shape.normals) < 1e-3 }, "\(shape)")
        }
    }
    @Test(arguments: ids) func theSameGrowsThere(_ id: String) {
        let p = made[id]!, s = p.setting!, w = CountryNumbers.of(id); #expect(s.growths.count == w.plants.count)
        for (g, v) in zip(s.growths, w.plants) {
            #expect(g.shapes.count == v.shapes.count)
            for (a, b) in zip(g.shapes, v.shapes) {
                #expect(a.corners.count == b.vertices); same([sum(a.indices.map { Float($0) }), sum(a.corners.flatMap { [$0.x, $0.y, $0.z] })], [b.indices, b.positions])
                // Height and part lie in one number, and Kit.h takes them apart as here. Parts are kept to a 64th.
                let parts = a.corners.map { ($0.w * 0.25).rounded(.down) }; same([sum(zip(a.corners, parts).map { $0.w - $1 * 4 })], [b.high], 1e-4); #expect(abs(sum(parts.map { $0 / 64 }) - b.kind) <= Double(min(97, a.corners.count) + 1) / 2 / 128)
            }
            for q in v.seen {
                var eye = Eye(); eye.look(from: V3(q.eye[0], q.eye[1], q.eye[2]), to: V3(q.eye[3], q.eye[4], q.eye[5])); eye.fov = q.fov; eye.aspect = q.aspect
                let keys = g.seen(eye, p.land); #expect(keys.map { "\($0.lod),\($0.i),\($0.j);" }.joined() == q.key)
                for l in g.lods.indices { let all = keys.filter { $0.lod == l }.flatMap { g.plant($0) }; #expect(all.count == q.plants[l]); if !all.isEmpty { same([sum(four(all))], [q.sums[l]]) } }
            }
        }
    }
    /// However far one goes, no square is planted over another that is still seen, and nothing lies outside of the buffer.
    @Test(arguments: ids) func aSquareKeepsItsPlace(_ id: String) {
        let p = made[id]!; for growth in p.setting!.growths {
            var g = growth, eye = Eye(), held: [Int: Int] = [:], left = 0
            for i in 0..<300 {
                let a = Double(i) * 0.06; eye.look(from: V3(sin(a) * 9, 1.6, cos(a) * 9), to: V3(sin(a) * 9 + sin(a * 1.7), 1.5, cos(a) * 9 + cos(a * 1.7)))
                let r = g.look(eye, p.land); for f in g.taken() { held[f.start] = f.plants.count; #expect(f.start + f.plants.count <= g.capacity) }
                #expect(Set(r.map(\.start)).count == r.count && r.allSatisfy { held[$0.start] == $0.count && $0.count > 0 }); left += g.seen(eye, p.land).filter { !g.plant($0).isEmpty }.count - r.count
            }
            #expect(left == 0, "\(left) squares weren't drawn: more have to be kept")
        }
    }
    @Test(arguments: ids) func itsColorsAreTheSame(_ id: String) {
        let c = made[id]!.country, w = CountryNumbers.of(id), h = c.at(0.3), names = Dictionary(uniqueKeysWithValues: Mirror(reflecting: h).children.map { ($0.label!, $0.value as! F4) })
        for (n, v) in w.colors where v.count == 3 { let m = c.color(n, 0.3); same([m.x, m.y, m.z], v); if let f = names[n] { same(Array(numbers(f).prefix(3)), v) } }
        same([Double(h.dim_moon_heat.x), Double(h.dim_moon_heat.y)], [w.colors["dim"]![0], w.colors["moon"]![0]])
    }
    /// Time alone gives the web version's wind, sun, shadow and plants at each of its moments.
    @Test(arguments: ids) func itsMomentsAreTheSame(_ id: String) {
        let w = CountryNumbers.of(id), all = Moment.every.filter { $0.country == id }; #expect(all.count == w.moments.count && !all.isEmpty)
        for m in all {
            let v = w.moments[m.name]!; var world = World(made[id]!, m); let p = world.picture(m.aspect), f = p.frame
            same(numbers(f.wind), v.wind); same(Array(numbers(f.wind_moved).prefix(2)), v.windAt); same(Array(numbers(f.drift_world_fear).prefix(2)), v.drift); same(Array(numbers(f.sun).prefix(3)), v.sun); same([Double(f.eye_time.w)], [v.time])
            for (i, c) in [f.to_own.a, f.to_own.b, f.to_own.c, f.to_own.d].enumerated() { let t = v.ownMatrix[(i * 4)..<(i * 4 + 4)].map { $0 }; same([Double(c.x), Double(c.y), Double(c.z)], [t[0], t[1], t[2] * 0.5 + t[3] * 0.5], 1e-4) }
            #expect(p.setting!.plants.enumerated().map { k, r in made[id]!.setting!.growths[k].lods.indices.map { l in r.filter { $0.shape == l }.reduce(0) { $0 + $1.count } } } == v.planted)
        }
    }

    /// Every function that a piece names is there, and each list has whole entries.
    @Test(arguments: ids) func itsFunctionsExist(_ id: String) throws {
        let all = try ["Shaders.metal", "Kit/Kit.metal"].map(shader).joined() + (FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "Countries").path()).filter { $0.hasSuffix(".metal") }.map { try shader("Countries/" + $0) }).joined(), s = made[id]!.setting!
        func has(_ kind: String, _ n: String) -> Bool { all.range(of: "\(kind) \\w+ \(n)\\(", options: .regularExpression) != nil }
        for p in s.pieces { #expect(has("vertex", p.way.corner), "\(p.way)"); #expect(has("fragment", p.way.color), "\(p.way)"); if let n = p.way.shadow { #expect(has("vertex", n), "\(p.way)") }; #expect(p.shadow == .none || p.way.shadow != nil, "\(p.way) throws a shadow, but doesn't say how") }
        var world = World(made[id]!, hour: 0.5); let d = world.picture(0.46).setting!
        for p in s.pieces { switch p.of { case .always(let m, let l, let rows): #expect(s.meshes.indices.contains(m) && s.always[l].count % rows == 0); case .mesh(let m): #expect(s.meshes.indices.contains(m)); case .plants(let g): #expect(s.growths.indices.contains(g)); case .each(let m, let l, let rows): #expect(s.meshes.indices.contains(m) && d.lists[l].count % rows == 0) } }
    }

    /// Somebody lives there for a while: on the ground, in the picture, with sky above, and with words.
    @Test(arguments: ids) func somebodyLivesThere(_ id: String) {
        let now: Second = 1_800_000_000, p = made[id]!; var l = StandIn(now: now), s = Encounter(World(p, hour: 0.5), l.seen), said = Set<String>(); s.grow(by: l)
        for second in 1...800 {
            if second % 47 == 0 { for r in s.act(.call(Spot(Double(second % 5) - 2, 0)), now: now + Second(second)) { l.ask(r) } }
            if second % 101 == 0 { for r in s.act(.happen(second % 2 == 0 ? 1 : nil), now: now + Second(second)) { l.ask(r) } }
            s.world.wantedHour = Double(second % 400) / 400; l.live(until: now + Second(second)); s.tell(l.seen); for _ in 0..<20 { s.step(1 / 20) }
            let q = s.picture(0.46), f = s.figure!, e = s.world.eye, d = q.setting!; #expect(f.at.x.isFinite && f.tall > 0.2 && f.tall < 3) // on a steep bank its ears are far above its feet
            #expect((d.told + d.lists.joined() + [q.frame.lamp.0, q.frame.lamp.4]).allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite && $0.w.isFinite }, "\(second)")
            let u = s.world.follow.seen(f.middle); #expect(u.far > 1 && u.far < 22, "\(second)"); let down = tan(asin(-Double(q.frame.ahead.y))) / e.half / 2; #expect(0.5 - down > 0.06 && 0.5 - down < 0.48, "\(second): \(0.5 - down)")
            said.insert(s.line.says); #expect(!s.line.says.hasPrefix("?"))
        }
        #expect(said.contains { line in Countries.said[id]!.lines.values.joined().contains { line == $0 + "." } }, "none of its own lines was ever said")
    }
    /// Its word, and its lines in the voice of the look: ten words or so, no number, and a full stop comes by itself.
    @Test(arguments: ids) func itHasWords(_ id: String) {
        let c = Countries.said[id]!; #expect(Words.all.word(.country, in: id) == c.word.says && Words.all.aloud(.country, in: id) == c.word.aloud && !c.word.says.isEmpty)
        for l in c.lines.values.joined() { #expect(l.split(separator: " ").count <= 11 && !l.contains("!") && !l.hasSuffix(".") && l.rangeOfCharacter(from: .decimalDigits) == nil, "\(l)") }
        let afraid = Being(id: 1, name: "Pip", stage: "LifeStage_Adolescent", hatched: 0, place: "", signs: ["WarningSign_Cowering"]); #expect(Words.all.line(afraid, country: id, outcome: nil, said: nil) == c.lines["WarningSign_Cowering"]!.first)
    }

    // The ontology's countries: its places each have a spot here, and its word is the one that calls something up.
    private struct Entry: Decodable { let id: String, opens: [String]?, calls, word: String?; enum CodingKeys: String, CodingKey { case id = "@id", opens = "opensWith", calls = "callsUp", word = "callsUpWord" } }
    private struct File: Decodable { let graph: [Entry]; enum CodingKeys: String, CodingKey { case graph = "@graph" } }
    private static let ontology = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../ontology/samples/countries.jsonld")
    @Test(.enabled(if: FileManager.default.fileExists(atPath: ontology.path()), "the ontology on this branch has no countries yet"), arguments: ids) func theOntologyKnowsIt(_ id: String) throws {
        struct Country: Decodable { struct Word: Decodable { let says, act: String }; let word: Word }
        let all = try JSONDecoder().decode(File.self, from: Data(contentsOf: Self.ontology)).graph, home = all.first { $0.id == "life:HomeKind_" + id.prefix(1).uppercased() + id.dropFirst() }!, c: Country = MorrowCore.Country.read("country-" + id)
        #expect(home.calls == "life:" + c.word.act && home.word == c.word.says); for p in home.opens! { #expect(made[id]!.spots[p.replacingOccurrences(of: "life:", with: "")] != nil, "\(p)") }
    }
}

// What Swift and the shaders both have to say.

let folder = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Morrow").standardizedFileURL
func shader(_ file: String) throws -> String { try String(contentsOf: folder.appending(path: file), encoding: .utf8) }
/// The names in a struct of a shader, in order, each with how many rows of four it has.
func fields(_ name: String, _ file: String) throws -> [String] {
    let body = try shader(file).components(separatedBy: "struct \(name) {")[1].components(separatedBy: "};")[0].split(separator: "\n").map { $0.components(separatedBy: "//")[0] }.joined(), others = ["Pond"]
    return body.split(separator: ";").flatMap { line -> [String] in
        let w = line.split(whereSeparator: { " ,\t\r".contains($0) }).map(String.init); guard let type = w.first else { return [] }
        return w.dropFirst().map { n in let m = n.contains("[") ? Int(n.split(separator: "[")[1].dropLast())! : 1, own = type == "float4x4" ? "4" : others.contains(type) ? type : "\(m)"; return n.split(separator: "[")[0] + " " + own }
    }
}
func fields(_ v: Any) -> [String] {
    Mirror(reflecting: v).children.map { c in let m = Mirror(reflecting: c.value), n = c.value is Columns ? "4" : c.value is Pond ? "Pond" : m.displayStyle == .tuple ? "\(m.children.count)" : "1"; return c.label! + " " + n }
}
private let pond = Pond(wind: 0, clear: 0, glow: .zero, Rings(), Eye(), 0)

@Test func waterKnowsTheSame() throws { #expect(try fields("Pond", "Kit/Kit.h") == fields(pond)); #expect(MemoryLayout<Pond>.size == 16 * 16) }

@Suite struct StillWater {
    /// What is seen from below lies in the mirror where the eye sees it on the water.
    @Test func mirrorsWhatStandsInIt() {
        var e = Eye(); e.look(from: V3(1, 1.4, 5), to: V3(0.2, 0.3, 0)); e.fit(0.46); let level = 0.2, p = V3(-0.3, 1.1, -2), m = V3(p.x, 2 * level - p.y, p.z), k = (e.at.y - level) / (e.at.y - m.y), on = e.at + (m - e.at) * k // where on the water one sees it
        func at(_ m: Matrix, _ p: V3) -> SIMD4<Double> { let q = m * SIMD4(p.x, p.y, p.z, 1); return q / q.w }
        let b = e.below(level), x = at(b.matrix, on), y = at(b.matrix, p); #expect(abs(on.y - level) < 1e-9 && abs(x.x - y.x) < 1e-9 && abs(x.y - y.y) < 1e-9)
    }
    /// Above the water everything is drawn, below it nothing, and the picture is the same otherwise.
    @Test func isCutOffAtTheWater() {
        var e = Eye(); e.look(from: V3(1, 1.4, 5), to: V3(0.2, 0.3, 0)); e.fit(0.46)
        for level in [-1.5, 0, 0.3] {
            let b = e.below(level), all = b.matrix, cut = b.matrix(above: level)
            for p in [V3(0, 0.5, 0), V3(-1, 2, -8), V3(2, 0.02, -3), V3(0.4, -0.3, 1), V3(3, -2, -20)].map({ $0 + V3(0, level, 0) }) {
                let q = cut * SIMD4(p.x, p.y, p.z, 1), r = all * SIMD4(p.x, p.y, p.z, 1); #expect(abs(q.x - r.x) < 1e-9 && abs(q.y - r.y) < 1e-9 && abs(q.w - r.w) < 1e-9); #expect((q.z >= 0) == (p.y > level - 0.01), "\(p)"); if q.w > 0, q.z >= 0 { #expect(q.z <= q.w, "\(p)") }
            }
        }
    }
}

// Lantern marsh.

@Suite struct LanternMarsh {
    private let p = made["marsh"]!
    private func marsh() -> Marsh { p.setting!.scenery as! Marsh }
    private func around(_ f: (inout Around) -> Void = { _ in }) -> Around { var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.hour = 1; a.at = V3(0.4, 0.3, -0.5); a.size = 0.7; f(&a); return a }
    private func live(_ m: inout Marsh, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; m.step(a) } }
    private func near(_ m: Marsh, _ a: Around) -> Int { m.lights.list.filter { $0.on > 0.5 && length($0.p - a.at) < 1.6 }.count }

    @Test func shadersKnowTheSame() throws { #expect(try fields("MarshTold", "Countries/Marsh.metal") == fields(MarshTold(pond: pond))); #expect(MemoryLayout<MarshTold>.size == 22 * 16) }
    @Test func itsFlowersAreTheSame() {
        let w = CountryNumbers.of("marsh").own!, f = marsh().flowers; same(f.map(\.mood), w["moods"]!, 1e-8); same(f.flatMap { [$0.top.x, $0.top.y, $0.top.z] }, w["tops"]!); same(f.flatMap { [$0.turn.v.x, $0.turn.v.y, $0.turn.v.z, $0.turn.v.w] }, w["turns"]!)
        let petals = sum(Mesh.lantern.vertices.flatMap { [$0.x, $0.y, $0.z] }); same(f.map { petals * $0.size }, w["petals"]!, 1e-4)
    }
    /// By day they are shut, and the lights sleep in them. At night they open, one after the other.
    @Test func opensWhenItIsDark() {
        var day = marsh(), dusk = marsh(), night = marsh(); live(&day, 20, around { $0.hour = 0 }); live(&dusk, 20, around { $0.hour = 0.42 }); live(&night, 20, around())
        #expect(day.flowers.allSatisfy { $0.open < 0.01 } && day.lights.list.allSatisfy { $0.on < 0.01 }); let open = dusk.flowers.filter { $0.open > 0.9 }.count; #expect(open > 0 && open < 9); #expect(night.flowers.allSatisfy { $0.open > 0.9 } && night.lights.list.allSatisfy { $0.on > 0.3 })
    }
    /// Afraid: all flowers shut, all lights go out, and one stays, close to it.
    @Test func oneLightStays() {
        var m = marsh(); let a = around { $0.fear = 1 }; live(&m, 10, around()); live(&m, 12, a); #expect(m.flowers.allSatisfy { $0.open < 0.05 }); #expect(m.lights.list.dropFirst().allSatisfy { $0.on < 0.05 })
        let one = m.lights.list[0]; #expect(one.on > 0.6 && length(one.p - a.at) < 1.2); live(&m, 12, around()); #expect(m.flowers.allSatisfy { $0.open > 0.9 })
    }
    /// The word calls them together, and whoever sleeps has all of them round it.
    @Test func theyGather() {
        var m = marsh(); let a = around(); live(&m, 12, a); let few = near(m, a); m.happen(at: a.at, way: nil, a); #expect(m.rings.list.filter { $0.z < 0.01 && $0.w > 1 }.count == 3); live(&m, 7, a); let many = near(m, a); #expect(many > few + 6 && many > 20, "\(few), then \(many)")
        live(&m, 14, a); #expect(near(m, a) < many - 6); live(&m, 10, around { $0.doing = "Action_Sleep" }); #expect(near(m, a) > 20)
    }
    /// A finger on a flower shuts it for five seconds, or until it is touched again. Nobody is called by that, and life hears nothing of it.
    @Test func aFlowerShuts() {
        var m = marsh(); let a = around(); live(&m, 12, a); let f = m.flowers[4].top; #expect(m.under({ length($0 - f) * 100 }, nil) == 4 && m.under({ _ in 35 }, nil) == nil)
        let called = m.touch(4, a); live(&m, 2.5, a); #expect(!called && m.flowers[4].open < 0.1 && m.flowers[3].open > 0.9); live(&m, 5, a); #expect(m.flowers[4].open > 0.9); _ = m.touch(4, a); live(&m, 1, a); _ = m.touch(4, a); live(&m, 2, a); #expect(m.flowers[4].open > 0.9)
        // The same in the game, from the finger on.
        let now: Second = 1_800_000_000; var s = Encounter(World(p, hour: 1), StandIn(now: now).seen); for _ in 0..<700 { s.step(1 / 60) }
        func seen(_ i: Int) -> (x: Double, y: Double, far: Double) { s.world.follow.seen(marsh().flowers[i].top) }; let i = marsh().flowers.indices.first { let q = seen($0); return q.far > 0 && (0.05...0.95).contains(q.x) && (0.05...0.9).contains(q.y) }!, q = seen(i)
        #expect(s.under(q.x, q.y) == .own(i)); var h = Hands(); _ = h.down(.init(1, 9, 9), at: 0, under: .own(i)); #expect(h.up(1, at: 0.1, height: 850) == [.own(i)]); #expect(s.act(.own(i), now: now).isEmpty)
    }
    @Test func stepsMakeRings() {
        var m = marsh(); live(&m, 3, around()); #expect(m.rings.list.allSatisfy { $0.w == 0 }); live(&m, 3, around { $0.speed = 0.8 }); #expect(m.rings.list.filter { $0.w > 0 }.count >= 5)
        m = marsh(); live(&m, 3, around { $0.speed = 0.8; $0.at = V3(-1.9, 0.5, -1.5) }); #expect(m.rings.list.allSatisfy { $0.w == 0 }, "rings on dry ground")
    }
}
