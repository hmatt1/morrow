// soft.exe <scenes.json> <folder> [gifts | lives | faces]: draws them with the app's own code (app/Morrow/CreatureMoments.swift). soft.mjs makes PNGs of what comes out.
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

do {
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
