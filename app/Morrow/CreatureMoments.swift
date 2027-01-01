// Whoever lives there, in moments that can be compared with the web version: `-creatures` in the simulator, and app/tools/soft on a PC. Both draw with
// this same file. The scenes are in app/tools/creatures.json, which isn't part of the app: the workflow puts it into the simulator's Documents.
//
// A scene has a moment of the country, as in moments.json, and whoever is in it: a body in the maker's words, and either how the web version had it
// then (bones, hair, eyes ...), or nothing of that, and then it lives by app/Beasts until that second.
import CoreGraphics
import Foundation
import Metal
import MorrowBeasts
import struct MorrowBeasts.Seen
import MorrowCore

@MainActor enum CreatureMoments {
    struct Being: Decodable {
        var body: MorrowBeasts.Body, day: Double?, few: Bool?, x: Double?, z: Double?, heading: Double?, doing: String?, feel: [String: Double]?
        /// An egg: how ripe it is, and if the web version had one there, how that lay and how far it was cracked.
        var egg: Double?, place: [Float]?, crack: Float?
        var bones: [Float]?, hair: [Float]?, webs: [Float]?, clearWebs: [Float]?, eyes: [Float]?, puffs: [Float]?, now: [Float]?, mouth: [Float]?, wound: [Float]?
    }
    /// hatch: so many seconds after the second knock. flowers: where somebody lay, as x, z and how broad.
    struct Scene: Decodable { var name: String, eye: [Double], moment: Moment, beings: [Being], seconds: Double?, hatch: Double?, flowers: [[Double]]?, white: Float?, gust: [[Float]]?, way: [[Float]]? }

    /// Draws all of them, and gives each picture to `save`. bare: each once more without anybody, which tells where they are to be seen.
    static func draw(_ file: URL, bare: Bool = false, say: (String) -> Void, save: (CGImage, String) throws -> Void) throws {
        let scenes = try JSONDecoder().decode([Scene].self, from: Data(contentsOf: file)), renderer = try Renderer(); var load: Load?
        for s in scenes {
            if load?.place.country.id != s.moment.country { load = Load(s.moment.country) }
            try renderer.go(to: load!) // every time, or the footprints of the last one are still there
            let place = load!.place, ground = Ground { place.land.y($0, $1) }, things = try things(in: s, renderer.creatures, ground), p = picture(s, place), high = Int((1179 / s.moment.aspect).rounded())
            renderer.white = s.white ?? 0; renderer.creatures.white = renderer.white
            try save(renderer.image(p, things, width: 1179, height: high), s.name); if bare { try save(renderer.image(p, width: 1179, height: high), s.name + "-without") }
            say("creature \(s.name)")
        }
    }

    /// The country then. A gust that blows just then isn't in a `Moment`, so it is said beside it.
    private static func picture(_ s: Scene, _ place: Place) -> Picture {
        var w = World(place, s.moment), p = w.picture(s.moment.aspect); guard let g = s.gust, let d = s.way else { return p }
        func four(_ l: [Float]) -> SIMD4<Float> { SIMD4(l[0], l[1], l.count > 2 ? l[2] : 0, l.count > 3 ? l[3] : 0) }
        p.frame.gust = (four(g[0]), four(g[1]), four(g[2])); p.frame.gust_way = (four(d[0]), four(d[1]), four(d[2])); return p
    }
    private static func list<T>(_ f: [Float]?, _: T.Type) -> [T] { guard let f, !f.isEmpty else { return [] }; return f.withUnsafeBytes { Array($0.bindMemory(to: T.self)) } }

    private static func things(in s: Scene, _ creatures: CreatureRenderer, _ ground: Ground) throws -> [CreatureRenderer.Thing] {
        let eye = SIMD3<Double>(s.eye[0], s.eye[1], s.eye[2]); var things: [CreatureRenderer.Thing] = []
        if let f = s.flowers, let b = s.beings.first { return [.flowers(try creatures.shape(FlowerMesh(Egg(b.body), along: f.map { SIMD3($0[0], $0[1], $0[2]) }, high: FlowerMesh.high(Grown(b.body)), ground)))] }
        for b in s.beings {
            if b.egg != nil { things += try egg(b, s, creatures, ground, eye); continue }
            let few = b.few ?? false, grown = Grown(b.body, day: b.day, detail: few ? 0.5 : 1); var beast = Beast(grown, ground); beast.put(b.x ?? 0.4, b.z ?? -1.2, heading: b.heading ?? 0.7, ground)
            if b.bones == nil {
                var feel = Feelings(); for (k, v) in b.feel ?? [:] { if let f = MorrowBeasts.Feeling(rawValue: k) { feel[f] = v } }
                for i in 1...Int((s.seconds ?? 6) * 60) { let t = Double(i) / 60; var n = Now(b.doing.flatMap(Doing.init(rawValue:)), feel: feel, see: eye); n.age = t; beast.step(1 / 60, t, n, ground) }
            }
            things.append(.somebody(try creatures.body(of: grown, few: few), b.bones == nil ? Sight(beast.seen, grown.look) : try sight(b, beast, s.name)))
        }
        return things
    }
    /// As the web version had it. Whoever isn't the same there as here is found out: then the maker has changed, and nothing could be compared.
    private static func sight(_ b: Being, _ beast: Beast, _ name: String) throws -> Sight {
        let g = beast.grown; var s = Sight(beast.seen, g.look); guard let n = b.now, n.count == 9, let m = b.mouth, m.count == 3, let w = list(b.wound, Rows.self).first else { throw CreatureRenderer.Trouble("\(name): not all of it is there") }
        s.bones = list(b.bones, Rows.self); s.hair = list(b.hair, Seen.Place.self); s.webs = list(b.webs, Seen.Place.self); s.clearWebs = list(b.clearWebs, Seen.Place.self); s.eyes = list(b.eyes, EyeNow.self); s.puffs = list(b.puffs, SIMD4<Float>.self)
        s.skin.fade_green_cold_sneeze = SIMD4(n[0], n[1], n[2], n[3]); s.skin.ribs_torn_sore_leg = SIMD4(n[4], n[5], n[6], n[7]); s.skin.lips_snow = SIMD4(m[0], m[1], m[2], n[8]); s.skin.wound = w
        let most = (g.solid.corners + (g.clear?.corners ?? [])).reduce(0) { max($0, Int($1.bones.max())) }
        guard s.hair.count == g.hair.corners.count, s.webs.count == g.webs.corners.count, s.clearWebs.count == g.clearWebs.corners.count, s.eyes.count == g.look.eyes.count, most < s.bones.count else { throw CreatureRenderer.Trouble("\(name): the web version has another body") }
        return s
    }
    /// An egg, whole or as it opens.
    private static func egg(_ b: Being, _ s: Scene, _ creatures: CreatureRenderer, _ ground: Ground, _ eye: SIMD3<Double>) throws -> [CreatureRenderer.Thing] {
        var egg = Egg(b.body, ripe: b.egg!); egg.put(b.x ?? 0.4, b.z ?? -1.2, heading: b.heading ?? 0.7, ground); let whole = try creatures.shape(ShellMesh(egg))
        if let r = list(b.place, Rows.self).first { var e = EggRows(egg, crack: b.crack); e.x = r.x; e.y = r.y; e.z = r.z; return [.shell(whole, e)] }
        guard let until = s.hatch else { for i in 1...60 { egg.step(1 / 60, Double(i) / 60, ground) }; return [.shell(whole, EggRows(egg))] }
        let three = ShellMesh.pieces(egg), left = try creatures.shape(three.left), right = try creatures.shape(three.right), cap = try creatures.shape(three.cap), grown = Grown(b.body, day: 0), head = grown.headBone
        var h = Hatching(egg, toward: eye), young = Beast(grown, ground); young.put(h.at.x, h.at.z, heading: h.heading, ground)
        for i in 0..<Int(until * 60) {
            if let y = h.young { var n = Now(y.doing, feel: [.curious: 1, .delight: y.joy], see: eye); n.age = y.age; young.step(1 / 60, Double(i) / 60, n, ground) }
            h.step(1 / 60, head: young.seen.bones.isEmpty ? nil : (young.seen.bones[head], grown.look.head), ground)
        }
        var all: [CreatureRenderer.Thing] = h.parts.map { p in .shell(p.part == .whole ? whole : p.part == .left ? left : p.part == .right ? right : cap, p.rows) }
        if h.moment != .cracks { all.append(.somebody(try creatures.body(of: grown), Sight(young.seen, grown.look))) }
        return all
    }
}

#if canImport(ImageIO)
import ImageIO

extension CreatureMoments {
    /// For the workflow: draws them into Documents/creatures, and the app ends.
    static func take() async {
        func tell(_ s: String) { FileHandle.standardOutput.write(Data((s + "\n").utf8)) } // at once, so that it is there even if the app falls over
        do {
            let here = URL.documentsDirectory, to = here.appending(path: "creatures"); try FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
            try draw(here.appending(path: "creatures.json"), say: tell) { image, name in
                guard let out = CGImageDestinationCreateWithURL(to.appending(path: name + ".png") as CFURL, "public.png" as CFString, 1, nil) else { throw CreatureRenderer.Trouble("no png") }
                CGImageDestinationAddImage(out, image, nil); guard CGImageDestinationFinalize(out) else { throw CreatureRenderer.Trouble("no png") }
            }
            tell("creatures done"); exit(0)
        } catch { tell("creatures failed: \(error)"); exit(1) }
    }
}
#endif
