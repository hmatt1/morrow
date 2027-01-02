// Moments of a visit, drawn without a friend and without a screen: by app/tools/soft on a PC, where there is no Mac, and all sixteen signs in a row. In the
// simulator the workflow starts the app itself at each of them (`-visit romp`), with what is written and what can be touched.
import CoreGraphics
import Foundation
import Metal
import MorrowBeasts
import MorrowCore
import MorrowFriends
#if canImport(MorrowStandIn)
import MorrowStandIn
import MorrowStandInMind
#endif

@MainActor enum VisitMoments {
    static func draw(_ which: [String], hour: Double = 0, country: String = "wind", width: Int = 590, say: (String) -> Void, save: (CGImage, String) throws -> Void) throws {
        let renderer = try Renderer(), load = Load(country), aspect = 393.0 / 852, high = Int((Double(width) / aspect).rounded())
        for name in which {
            try renderer.go(to: load); let life = StandIn(now: 1_700_000_000), bodies = Bodies(); var scene = Encounter(World(load.place, hour: hour), life.seen); scene.world.calm = true; scene.grow(by: life)
            if name == "all-signs" { try save(all(renderer, &scene, aspect, width, high), name); say("visit \(name)"); continue }
            // `nest-half-egg`: one after another, and the last one as long as is said. Whoever helps on our side taps the nest.
            let row = name.split(separator: "-").map(String.init), parts = (row.last ?? name).split(separator: "@"), seconds = parts.count > 1 ? Double(parts[1]) ?? 4 : 4
            let who = parts.count > 2 ? StandInFamily.pet(String(parts[2]), world: "theirs", called: StandInFamily.body(String(parts[2])).name) : StandInFamily.friend
            func play(_ m: String) -> Hosting? { Rehearsal(rawValue: m)?.play(StandInFamily.pet("pip", world: "ours", called: "Pip"), with: who, mind: { StandInMind(seed: UInt64(3 + $0), isEager: true) }) }
            guard let hosting = play(row.count > 1 ? row[0] : String(parts[0])), let last = play(String(parts[0])) else { throw CreatureRenderer.Trouble("\(name) never comes") }
            let stage = VisitStage(isSettled: row.count == 1 && parts[0] != "coming"); if let guest = hosting.guest { stage.comes(guest.name, &scene); for n in scene.needs { if let f = n.id == VisitStage.guest ? Form(Likeness(guest: guest.looks)) : life.form(of: n.id, at: nil) { scene.grown(Outer(f, few: n.few), for: n.id) } } }; if row.count == 1, !hosting.eggs.isEmpty { stage.lies(hosting.eggs.map { Egg(StandInFamily.grows(from: $0)) }, scene) }
            // The first one says how broad the picture is, and the plants that came with it are still wanted.
            let first = scene.picture(aspect); var now = hosting
            func live(_ s: Double) { for _ in 0..<Int((s * 30).rounded()) { stage.step(1 / 30, now, &scene); scene.step(1 / 30) } }
            if row.count > 1 { live(11) }
            for (i, m) in row.enumerated().dropFirst() {
                let to = i == row.count - 1 ? last : play(m) ?? now; if [.begun, .theirs].contains(now.nest), to.nest != .theirs { stage.helps() }; now = to
                if !to.eggs.isEmpty { stage.lies(to.eggs.map { Egg(StandInFamily.grows(from: $0)) }, isNew: true, scene) }; if i < row.count - 1 { live(4) }
            }
            live(seconds)
            var p = scene.picture(aspect); p.fresh = first.fresh + p.fresh; p.shade = true; try save(renderer.image(p, bodies.things(scene.parts, renderer.creatures) + stage.things(renderer.creatures, scene), width: width, height: high), name)
            say("visit \(name): \(VisitWords.standard.line(last, name: "Pip")), \(stage.targets(last, scene))")
        }
    }
    /// The sixteen, four by four.
    private static func all(_ renderer: Renderer, _ scene: inout Encounter, _ aspect: Double, _ width: Int, _ high: Int) throws -> CGImage {
        let c = scene.clearing, land = scene.world.place.land; var b = Beside(), things: [CreatureRenderer.Thing] = []; b.pitch = 0.27; b.hidesBall = true
        for (i, s) in Signs.all.enumerated() {
            guard let clay = Clay.sign(s) else { throw CreatureRenderer.Trouble("nobody has drawn \(s)") }
            let x = c.x + (Double(i % 4) - 1.5) * 0.72, z = c.z + (Double(i / 4) - 3.2) * 1.7; b.press.append((x, z, 0.45)); b.push.append(SIMD4(x, land.y(x, z), z, 0.4)); b.also.append(SIMD4(x, land.y(x, z), z, 0.3)); things.append(.flowers(try renderer.creatures.shape(clay.standing(SIMD3(x, land.y(x, z), z), heading: c.side, size: 0.56))))
        }
        for _ in 0..<150 { scene.beside = b; scene.step(1 / 30) }; var p = scene.picture(aspect); p.shade = true; return try renderer.image(p, things, width: width * 2, height: high * 2)
    }
}
