// soft.exe <scenes.json> <folder> [gifts | lives | faces | beginnings]: draws them with the app's own code (app/Morrow/CreatureMoments.swift). soft.mjs makes PNGs of what comes out.
import CoreGraphics
import Foundation
import Metal
import MorrowBeasts
import MorrowCore

func say(_ s: String) { print(s); fflush(stdout) }
let arguments = CommandLine.arguments
guard arguments.count > 2 else { say("soft <scenes.json> <folder>"); exit(2) }

/// A country as it lives, with somebody who stands in: what app/tools/lives.mjs says step by step.
struct Lives: Decodable {
    struct Step: Decodable { let place, action, name: String?, signs: [String]?, hour, happen, seconds: Double? }
    let country: String, steps: [Step]
    @MainActor func draw(_ save: (CGImage, String) throws -> Void) throws {
        let load = Load(country), renderer = try Renderer(); try renderer.go(to: load); let life = StandIn(now: 1_800_000_000); var seen = life.seen, scene = Encounter(World(load.place, hour: steps.first?.hour ?? 0), seen), n = 100
        for s in steps {
            var b = seen.beings[0]; if let p = s.place { b.place = p }; if let g = s.signs { b.signs = g }; n += 1; if s.place != nil || s.action != nil { b.activity = s.action.map { Activity(id: n, action: $0, doer: b.id, began: seen.now, ends: seen.now + 9999) } }
            seen.beings[0] = b; if let h = s.hour { scene.world.wantedHour = h }; scene.tell(seen); if let w = s.happen { _ = scene.act(.happen(w), now: seen.now) }
            for _ in 0..<Int((s.seconds ?? 0) * 60) { scene.step(1 / 60) }
            if let name = s.name { try save(renderer.image(scene.picture(1179.0 / 2556), width: 1179, height: 2556), name) }
        }
    }
}

/// Somebody's face on nothing, large: for the icon (app/tools/icon.mjs). from: from which side, 0 is from the front. reach: how many of its heads are in the picture each way.
struct Face: Decodable {
    let name, who: String, from, reach, size: Double, hour, up, aside: Double?, feel: [String: Double]?
    @MainActor func draw(_ stills: Stills) throws -> CGImage {
        let g = Grown(MorrowBeasts.Body.samples.first { $0.id == who }!), flat = MorrowBeasts.Ground { _, _ in 0 }; var b = Beast(g, flat), feelings = Feelings(); for (k, v) in feel ?? [:] { feelings[MorrowBeasts.Feeling(rawValue: k)!] = v }
        for i in 1...240 { var n = Now(.watch, feel: feelings, see: SIMD3(sin(from) * 6, 1.3, cos(from) * 6)); n.age = Double(i) / 60; b.step(1 / 60, Double(i) / 60, n, flat) }
        let s = Sight(b.seen, g.look), r = b.seen.bones[g.headBone], h = g.look.head, p = SIMD4<Float>(h.x, h.y, h.z, 1), at = SIMD3<Double>(Double((r.x * p).sum()), Double((r.y * p).sum()), Double((r.z * p).sum())), k = Double(h.w)
        return try stills.picture(of: [.somebody(try stills.creatures.body(of: g), s)], in: (at + SIMD3(cos(from) * (aside ?? 0) * k, (up ?? 0) * k, -sin(from) * (aside ?? 0) * k), reach * k), heading: from + 0.6, size: Int(size), hour: hour ?? 0)
    }
}

/// An egg as the game has it: found, held, opening; or the place where somebody lay (app/tools/beginnings.mjs). The game's own `Encounter` says where it lies, from where
/// one sees it and what the country does. Only who is drawn comes from app/Beasts.
struct Start: Decodable {
    let name, country, who: String, hour: Double, held, open: Double?, gone: Bool?
    /// Somebody who takes up room and isn't drawn by the country's renderer.
    struct Nobody: Figure {
        var lies: SIMD2<Double>?, at = V3.zero, heading = 0.0, tall = 0.45, front = 0.3, behind = -0.3, aside = 0.25; var speed: Double { 0 }; var going: Bool { false }; var back: V3 { at + V3(0, tall, 0) }
        var limbs: [SIMD4<Double>] { [SIMD4(at.x, at.y + 0.2, at.z, 0.26)] }; var colors: [(lit: Tint, dim: Tint)] { [] }
        mutating func put(_ x: Double, _ z: Double, heading h: Double, _ land: Land) { let x = lies?.x ?? x, z = lies?.y ?? z; at = V3(x, land.y(x, z), z); heading = h }
        mutating func go(_ x: Double, _ z: Double, quick: Bool, near: Double, face: Double?) {}; mutating func stop() {}; mutating func turn(_ h: Double) {}; mutating func step(_ dt: Double, _ s: Showing, in world: World) {}; func show(_ c: inout Cast) {}
    }
    @MainActor func draw(_ load: Load, _ renderer: Renderer) throws -> CGImage {
        let place = load.place, ground = MorrowBeasts.Ground { place.land.y($0, $1) }, c = renderer.creatures, b = Beginning.of(country), body = MorrowBeasts.Body.samples.first { $0.id == who }!; try renderer.go(to: load)
        var life = StandIn(now: 1_800_000_000, as: gone == true ? "gone" : "ripe").seen; life.things = []; life.beings[0].place = b.place; if gone != true { life.beings[0].stage = "LifeStage_FreshEgg" }
        var kept = Kept(); if gone != true { kept.awaited = [life.beings[0].id] }
        var game = Encounter(World(place, hour: hour), life, kept: kept, figure: { _ in Nobody(lies: gone == true ? SIMD2(b.x, b.z) : nil) }), things: [CreatureRenderer.Thing] = []
        func live(_ s: Double, _ also: (Double) -> Void = { _ in }) { for _ in 0..<Int(s * 60) { game.step(1 / 60); also(1 / 60) } }
        if gone == true {
            // Curled up as it slept: that is where it all comes up.
            let g = Grown(body); var beast = Beast(g, ground); beast.put(b.x, b.z, heading: b.heading, ground); for i in 1...480 { var n = Now(.nap, feel: [.tiredness: 1]); n.age = Double(i) / 60; beast.step(1 / 60, n.age, n, ground) }
            var cells = Set<SIMD2<Int>>(); let line = g.solid.corners.filter { $0.weights.x > 0.9 }.compactMap { k -> SIMD3<Double>? in let m = beast.seen.bones[Int(k.bones.x)], p = SIMD4<Float>(k.x, k.y, k.z, 1), y = Double((m.y * p).sum()) - ground.y(b.x, b.z); return y < g.broad * 2.2 ? SIMD3(Double((m.x * p).sum()), Double((m.z * p).sum()), max(0.1, g.broad * 0.5)) : nil }.filter { cells.insert(SIMD2(Int(($0.x * 9).rounded(.down)), Int(($0.y * 9).rounded(.down)))).inserted }; live(14)
            return try renderer.image(game.picture(1179.0 / 2556), [.flowers(try c.shape(FlowerMesh(Egg(body), along: line, high: FlowerMesh.high(g), country: country, ground)))], width: 1179, height: 2556)
        }
        var egg = Egg(body, ripe: open == nil ? 0.7 : 1), t = 0.0; egg.put(game.figure.at.x, game.figure.at.z, heading: b.heading, ground); let whole = try c.shape(ShellMesh(egg)); live(6)
        if let held { _ = game.act(.touch, now: life.now); live(held) { t += $0; egg.step($0, t, ground) } }
        guard let open else { for i in 1...60 { egg.step(1 / 60, Double(i) / 60, ground) }; return try renderer.image(game.picture(1179.0 / 2556), [.shell(whole, EggRows(egg))], width: 1179, height: 2556) }
        life.beings[0].hatched = life.now; life.beings[0].stage = "LifeStage_Newborn"; game.tell(life); _ = game.act(.knock, now: life.now); _ = game.act(.knock, now: life.now)
        let three = ShellMesh.pieces(egg), left = try c.shape(three.left), right = try c.shape(three.right), cap = try c.shape(three.cap), g = Grown(body, day: 0), head = g.headBone, goes = b.goes.map { SIMD2($0[0], $0[1]) }
        var h = Hatching(egg, toward: SIMD3(game.world.eye.at.x, 0, game.world.eye.at.z), goes: goes), young = Beast(g, ground); young.put(h.at.x, h.at.z, heading: h.heading, ground)
        live(open) { dt in
            if let y = h.young { var n = Now(y.doing, feel: [.curious: 1, .delight: y.joy], see: SIMD3(game.world.eye.at.x, game.world.eye.at.y, game.world.eye.at.z)); n.age = y.age; young.step(dt, h.age, n, ground) }
            h.step(dt, head: young.seen.bones.isEmpty ? nil : (young.seen.bones[head], g.look.head), ground, water: goes.flatMap { game.world.water($0.x, $0.y) })
        }
        things = h.parts.map { p in .shell(p.part == .whole ? whole : p.part == .left ? left : p.part == .right ? right : cap, p.rows) }; if h.moment != .cracks { things.append(.somebody(try c.body(of: g), Sight(young.seen, g.look))) }
        return try renderer.image(game.picture(1179.0 / 2556), things, width: 1179, height: 2556)
    }
}

do {
    if arguments.contains("beginnings") {
        let renderer = try Renderer(); var load: Load?; for s in try JSONDecoder().decode([Start].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))) { if load?.place.country.id != s.country { load = Load(s.country) }; let i = try s.draw(load!, renderer); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(s.name + ".bgra")); say("picture \(s.name) \(i.width) \(i.height)") }; exit(0)
    }
    if arguments.contains("faces") { let stills = try Stills(MTLCreateSystemDefaultDevice()!); for f in try JSONDecoder().decode([Face].self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))) { let i = try f.draw(stills); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(f.name + ".bgra")); say("picture \(f.name) \(i.width) \(i.height)") }; exit(0) }
    if arguments.contains("lives") { try JSONDecoder().decode(Lives.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1]))).draw { image, name in try image.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(name + ".bgra")); say("picture \(name) \(image.width) \(image.height)") }; exit(0) }
    try CreatureMoments.draw(URL(fileURLWithPath: arguments[1]), bare: true, say: say) { image, name in
        try image.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(name + ".bgra")); say("picture \(name) \(image.width) \(image.height)")
    }
    // And everything that can be given, on nothing.
    let stills = try Stills(MTLCreateSystemDefaultDevice()!)
    for k in ["ThingKind_Apple", "ThingKind_Cheese", "ThingKind_Blanket", "ThingKind_Brush", "Gift_medicine", "Gift_broth", "Gift_dressing", "Gift_warmth"] where arguments.contains("gifts") { let i = try stills.picture(ofGift: k, size: 240); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent(k + ".bgra")); say("picture \(k) 240 240") }
    for b in MorrowBeasts.Body.samples where arguments.contains("gifts") && ["pip", "umber", "casement", "late1", "cobble", "choir", "late4", "eddy"].contains(b.id) { let g = Grown(b), flat = MorrowBeasts.Ground { _, _ in 0 }; var who = Beast(g, flat); for i in 1...90 { who.step(1 / 60, Double(i) / 60, Now(.watch), flat) }; let s = Sight(who.seen, g.look), i = try stills.picture(of: [.somebody(try stills.creatures.body(of: g), s)], in: s.box(g), size: 420); try i.bytes.write(to: URL(fileURLWithPath: arguments[2]).appendingPathComponent("still-" + b.id + ".bgra")); say("picture still-\(b.id) 420 420") }
    let s = strayed(); if s.times > 0 { say("\(s.times) times four neighbors didn't ask the same, last in \(s.in)") }
} catch { say("failed: \(error)"); exit(1) }
