// What the game has of somebody (`Figure.Part`), as `CreatureRenderer` draws it. What has been put into memory for a body stays there as long as somebody
// has that body.
import CoreGraphics
import Metal
import MorrowBeasts
import MorrowCore

@MainActor final class Bodies {
    private final class Kept { let outer: Outer; var body: CreatureRenderer.Body?, shells: [Hatching.Part: CreatureRenderer.Shape] = [:], flowers: CreatureRenderer.Shape?; init(_ o: Outer) { outer = o } }
    /// By which one it is. Each holds on to its own, so no other one can come to have the same number.
    private var kept: [ObjectIdentifier: Kept] = [:]

    /// For the next picture. Whoever isn't in it any more is let go, as soon as no picture on its way needs them.
    func things(_ parts: [Figure.Part], _ c: CreatureRenderer) throws -> [CreatureRenderer.Thing] {
        var now: [ObjectIdentifier: Kept] = [:]
        func of(_ o: Outer) -> Kept { let i = ObjectIdentifier(o), k = now[i] ?? kept[i] ?? Kept(o); now[i] = k; return k }
        let all = try parts.compactMap { p -> CreatureRenderer.Thing? in
            switch p {
            case .body(let o, let seen), .stone(let o, let seen):
                guard let g = o.grown else { return nil }; let k = of(o); if k.body == nil { k.body = try c.body(of: g, few: o.few) }; let s = Sight(seen, g.look); if case .stone = p { return .stone(k.body!, s) }; return .somebody(k.body!, s)
            case .shell(let o, let part, let rows):
                let k = of(o); if k.shells[part] == nil { let some: ShellMesh? = switch part { case .whole: o.shell; case .left: o.pieces?.left; case .right: o.pieces?.right; case .cap: o.pieces?.cap; case .shard(let i): .shard(o.egg, i) }; guard let m = some else { return nil }; k.shells[part] = try c.shape(m) }; return .shell(k.shells[part]!, rows)
            case .flowers(let o, let f): let k = of(o); if k.flowers == nil { k.flowers = try c.shape(f.mesh) }; return .flowers(k.flowers!)
            }
        }
        kept = now; return all
    }
}

extension Stills {
    /// Somebody by themselves, as they are on an ordinary day, or asleep, or as an egg.
    func portrait(_ o: Outer, asleep: Bool = false, size: Int) throws -> CGImage {
        let part = Figure.alone(o, asleep: asleep), things = try Bodies().things([part], creatures)
        if case .body(_, let seen) = part, let g = o.grown { return try picture(of: things, in: Sight(seen, g.look).box(g), size: size) }
        let h = Double(o.egg.shell.high); return try picture(of: things, in: (SIMD3(0, h * 0.5, 0), h * 0.56), size: size)
    }
}
