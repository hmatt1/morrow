// Everything one sees answers a tap (Kit/Asked.swift, Kit/Answers.swift, TAPS.md).
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct TapsTests {
    private static let now: Second = 1_800_000_000, ids = Country.all.map(\.id), wind = Place.make("wind")
    private static func place(_ id: String) -> Place { made[id] ?? wind }
    private static func scene(_ id: String, _ place: String = "PlaceKind_Clearing", hour: Double = 0) -> Encounter {
        let l = StandIn(now: now, as: "known"); var s = l.seen; s.beings[0].place = place; var e = Encounter(World(Self.place(id), hour: hour), s); e.grow(by: l); for _ in 0..<60 { e.step(1 / 30) }; _ = e.picture(0.46); return e
    }

    /// Nothing is drawn of which nobody has said what it is made of, and what is found by its root has its size.
    @Test(arguments: ids) func everyKindIsKnown(_ id: String) {
        let p = Self.place(id), drawn = (p.setting?.pieces ?? []) + p.there().pieces; for q in drawn { #expect(Matter.kinds[q.way.color] != nil, "\(id): \(q.way.color)") }
        for q in p.solid + p.after { let n = String(describing: q.surface); #expect(Matter.kinds[n] != nil, "\(id): \(n)") }
        for q in drawn where Matter.kinds[q.way.color]?.how == .plant { #expect(Stands.scale[q.way.corner] != nil, "\(q.way.corner)") }
        // What stands there can be found, unless a thing is drawn in another way than as a mesh.
        let has = Set((p.setting?.stands ?? Stands(p.solid, p.meshes)).names); for q in p.setting?.pieces ?? [] { if case .mesh = q.of, Matter.kinds[q.way.color]?.how == .body { #expect(has.contains(q.way.color), "\(q.way.color)") } }
    }
    /// Three answers at least to each material, all of them there at once, gone after a while, and never the same one twice running. Their colors are the country's own at every hour.
    @Test(arguments: ids) func everyMaterialAnswers(_ id: String) {
        let p = Self.place(id); var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; let at = V3(0, p.land.y(0, -1) + 0.5, -1), eye = at + V3(0, 1, 6)
        for m in Matter.allCases {
            #expect(Answers.replies(m).count >= 3, "\(m)"); var l = Answers(), was = -1
            for _ in 0..<8 {
                l.answer(Asked(matter: m, name: "a test", at: at, far: 6, size: 1), wide: 0.25, eye: eye, country: id, ground: true); let now = l.latest!.which; #expect(now != was, "\(m)"); was = now
                for _ in 0..<5 { l.step(a) }; let rows = l.lists(); #expect(l.shows && rows.count == Answers.Shape.allCases.count && rows.allSatisfy { $0.count % 4 == 0 } && rows.joined().allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite && $0.w.isFinite }, "\(id) \(m) \(now)")
                for _ in 0..<(60 * 4) { l.step(a) }; #expect(!l.shows, "\(m) \(now) stays")
            }
            for k in [Answers.Ink.own, .leaf, .beast, .pale, .water, .dust, .spark] { let t = Answers.tone(k, m, id); for n in [t.lit, t.dim] where !n.hasPrefix("#") { #expect(p.country.hours.allSatisfy { $0.colors[n] != nil }, "\(id) has no color \(n)") } }
        }
    }
    /// Shapes the shader of `There` knows, of one pair of tones, and few triangles. The tones they use belong to nobody else.
    @Test func theirShapes() {
        for s in Answers.Shape.allCases { let m = Answers.mesh(s); #expect(m.indices.count % 3 == 0 && !m.indices.isEmpty && m.indices.count / 3 < 200, "\(s) \(m.indices.count / 3)"); #expect(m.vertices.allSatisfy { $0.x.isFinite && $0.nx.isFinite && $0.r == 0 && $0.b >= 0 && $0.b <= 6 && length($0.p) < 1.6 }, "\(s)") }
        for d in Dwelling.all.map({ $0.make() }) { #expect((d.climate.carries?.tones.count ?? 0) <= 2 && d.soil.tones.count <= 2, "\(d.id)"); #expect(d.guests.count + (d.heads.isEmpty ? 0 : 1) <= There.sets - 3) }; #expect(Set(Answers.free).count == 5 && Answers.free.max()! < (There.sets - 1) * There.tones)
    }
    /// A ray meets what is there, and not what is beside it: a stone, the tree, a toadstool.
    @Test func whatIsThere() throws {
        let p = Self.wind, s = Stands(p.solid, p.meshes), y = p.land.y(3.4, -3.55) + 0.3; let stone = try #require(s.hit(V3(3.4, y, 0), V3(0, 0, -1), until: 20, p.meshes)); #expect(stone.matter == .stone && stone.far > 2 && stone.far < 4 && stone.size < 4, "\(stone)")
        #expect(s.hit(V3(3.4, y, 0), V3(0, 0, -1), until: 1, p.meshes) == nil && s.hit(V3(3.4, y + 40, 0), V3(0, 0, -1), until: 90, p.meshes) == nil)
        let c = p.crown[0].at, o = c + V3(0, 0, 9), tree = try #require(s.hit(o, normalize(c - o), until: 20, p.meshes)); #expect((tree.matter == .leaf || tree.matter == .wood) && tree.far < 9.5, "\(tree)")
        let w = Self.place("wood"), g = w.setting!, foot = w.land.y(1.9, -3.3), from = V3(1.9, foot + 0.3, -1.6), to = V3(1.9, foot + 0.2, -3.3); let plant = try #require(g.stands.plant(from, normalize(to - from), until: 20, g.growths, w.land)); #expect(plant.root != nil && plant.far < 2, "\(plant)")
    }
    /// Wherever one taps in the picture, by day and by night, something is heard and seen, unless it is somebody, an egg or something for the hand. Life is asked no more often than before.
    @Test(arguments: ids, [0.0, 1]) func nothingIsSilent(_ id: String, _ hour: Double) {
        let e = Self.scene(id, hour: hour); var kinds = Set<String>(), n = 0
        for j in 0..<12 { for i in 0..<6 {
            let p = (x: 0.08 + 0.168 * Double(i), y: 0.03 + 0.082 * Double(j)); switch e.under(p.x, p.y, finger: 26.0 / 852) { case .somebody, .thing, .egg: continue; default: break }
            var w = e; let was = w.world.sounds.taps; w.taps(p); for _ in 0..<5 { w.step(1 / 60) }; n += 1; #expect(w.world.sounds.taps > was && w.world.fingered != nil, "\(id) \(p): silent")
            if let q = w.world.lastAsked { kinds.insert(q.matter.rawValue); #expect(w.world.marvelled || w.world.answers.shows && w.picture(0.46).guests!.lists.joined().contains { $0 != .zero }, "\(id) \(p): \(q.name) shows nothing") }
        } }
        #expect(n > 40 && !kinds.isEmpty, "\(n) \(kinds)"); print("TAPS", id, hour, kinds.sorted().joined(separator: " "))
    }
    /// What stands far off answers, and life is asked for nothing because of it.
    @Test(arguments: ids) func farOffNobodyIsSent(_ id: String) {
        let e = Self.scene(id); var n = 0
        for j in 0..<40 { for i in 0..<20 {
            let p = (x: 0.03 + 0.049 * Double(i), y: 0.02 + 0.024 * Double(j)); guard let q = e.world.asked(at: p), q.root == nil, q.id == nil, q.far > World.beyond + 2, case .own(let k) = e.under(p.x, p.y, finger: 26.0 / 852), k == World.over else { continue }
            n += 1; if n % 9 == 1 { var w = e; #expect(w.taps(p).isEmpty, "\(id) \(p) \(q.name)") }
        } }; #expect(n > 5, "\(id): \(n)")
    }
    /// Whatever lives there gets away from a finger, and what stands before the land is meant and not the land.
    @Test func whoeverIsThere() throws {
        let l = StandIn(now: Self.now, as: "known"); var s = l.seen; s.beings[0].place = "PlaceKind_Clearing"; s.things.append(Thing(id: 50, kind: "ThingKind_Butterfly", place: "PlaceKind_Clearing")); var e = Encounter(World(Self.wind), s); e.grow(by: l); for _ in 0..<60 { e.step(1 / 30) }; _ = e.picture(0.46)
        let at = try #require(e.world.thing(50)).at, q = e.world.follow.seen(at); guard q.x > 0.02, q.x < 0.98, q.y > 0.02, q.y < 0.98, e.under(q.x, q.y) != .somebody else { return }
        e.taps((q.x, q.y)); #expect(e.world.lastAsked?.id == 50); for _ in 0..<40 { e.step(1 / 60) }; let gone = try #require(e.world.thing(50)).at; #expect(length(gone - at) > 0.2)
    }
}
