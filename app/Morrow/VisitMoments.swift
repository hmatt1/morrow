// Moments of a visit, drawn without a friend and without a screen: by app/tools/soft on a PC, where there is no Mac, and all sixteen signs in a row. In the
// simulator the workflow starts the app itself at each of them (`-visit romp`), with what is written and what can be touched.
import CoreGraphics
import Foundation
import Metal
import MorrowBeasts
import MorrowCore
import MorrowFriends

@MainActor enum VisitMoments {
    static func draw(_ which: [String], hour: Double = 0, width: Int = 590, say: (String) -> Void, save: (CGImage, String) throws -> Void) throws {
        let renderer = try Renderer(), load = Load("wind"), aspect = 393.0 / 852, high = Int((Double(width) / aspect).rounded()); let pip = StandInFamily.body("pip"), umber = StandInFamily.body("umber")
        func pet(_ b: MorrowBeasts.Body, _ world: String, _ name: String) -> Hosting.Pet { let g = StandInFamily.genes(b); return .init(Parent(key: world + "/1/1", species: "Species_Morrow", firstSet: g, secondSet: g), homeKey: world + "/1/0", branch: "1", looks: StandInFamily.looks(b, called: name)) }
        for name in which {
            try renderer.go(to: load); var scene = Encounter(World(load.place, hour: hour), StandIn(now: 1_700_000_000).seen); scene.world.calm = true
            if name == "all-signs" { try save(all(renderer, &scene, aspect, width, high), name); say("visit \(name)"); continue }
            let parts = name.split(separator: "@"), seconds = parts.count > 1 ? Double(parts[1]) ?? 4 : 4
            let who = parts.count > 2 ? StandInFamily.body(String(parts[2])) : umber; guard let moment = Rehearsal(rawValue: String(parts[0])), let hosting = moment.play(pet(pip, "ours", "Pip"), with: pet(who, "theirs", who.name)) else { throw CreatureRenderer.Trouble("\(name) never comes") }
            let stage = VisitStage(isSettled: moment != .coming); if let guest = hosting.guest { stage.comes(Grown(Likeness(guest: guest.looks), detail: CreatureRenderer.detail(company: 2)), scene) }; if !hosting.eggs.isEmpty { stage.lies(hosting.eggs.map { StandInFamily.grows(from: $0) }, scene) }
            // The first one says how broad the picture is, and the plants that came with it are still wanted.
            let first = scene.picture(aspect); for _ in 0..<Int(seconds * 30) { stage.step(1 / 30, hosting, &scene); scene.step(1 / 30) }
            var p = scene.picture(aspect); p.fresh = first.fresh + p.fresh; p.shade = true; try save(renderer.image(p, stage.things(renderer.creatures, scene), width: width, height: high), name)
            say("visit \(name): \(VisitWords.standard.line(hosting, name: "Pip")), \(stage.targets(hosting, scene))")
        }
    }
    /// The sixteen, four by four.
    private static func all(_ renderer: Renderer, _ scene: inout Encounter, _ aspect: Double, _ width: Int, _ high: Int) throws -> CGImage {
        let c = scene.clearing, land = scene.world.place.land; var b = Beside(), things: [CreatureRenderer.Thing] = []; b.pitch = 0.27; b.hidesBall = true; b.go = (c.x, c.z - 9, true)
        for (i, s) in Signs.all.enumerated() {
            guard let clay = Clay.sign(s) else { throw CreatureRenderer.Trouble("nobody has drawn \(s)") }
            let x = c.x + (Double(i % 4) - 1.5) * 0.72, z = c.z + (Double(i / 4) - 3.2) * 1.7; b.press.append((x, z, 0.45)); b.push.append(SIMD4(x, land.y(x, z), z, 0.4)); b.also.append(SIMD4(x, land.y(x, z), z, 0.3)); things.append(.flowers(try renderer.creatures.shape(clay.standing(SIMD3(x, land.y(x, z), z), heading: c.side, size: 0.56))))
        }
        for _ in 0..<150 { scene.beside = b; scene.step(1 / 30) }; var p = scene.picture(aspect); p.shade = true; p.items.removeAll { $0.surface == .body }; return try renderer.image(p, things, width: width * 2, height: high * 2)
    }
}
