// Shading.swift against the real shaders of the web version: shading.json holds pixels that a graphics card has drawn, and tools/web.mjs says how.
import Foundation
import Testing
@testable import MorrowBeasts

private let shading = J.read("shading")

@Suite struct Pixels {
    /// What goes into buffers lies there as DRAWING.md says.
    @Test func layouts() {
        #expect(MemoryLayout<Corner>.stride == 64 && MemoryLayout<Corner>.offset(of: \.nx) == 16 && MemoryLayout<Corner>.offset(of: \.weights) == 32 && MemoryLayout<Corner>.offset(of: \.bones) == 48 && MemoryLayout<Corner>.offset(of: \.head) == 56 && MemoryLayout<Corner>.offset(of: \.piece) == 60)
        #expect(MemoryLayout<Rows>.stride == 48 && MemoryLayout<PieceRows>.stride == 80 && MemoryLayout<SkinRows>.stride == 192 && MemoryLayout<EyeLook>.stride == 64 && MemoryLayout<EyeNow>.stride == 96 && MemoryLayout<Seen.Place>.stride == 24 && MemoryLayout<Ribbons.Corner>.stride == 12 && MemoryLayout<Egg.Corner>.stride == 24 && MemoryLayout<Egg.Shell>.stride == 80)
    }
    @Test(arguments: shading["bodies"].list.indices) func pixels(_ n: Int) {
        let w = shading["bodies"][n], id = w["who"].text!, name = id + (w["age"].isNone ? ", grown" : ", newborn"), b = Body.samples.first { $0.id == id } ?? bodies["far descendant, grown"]!, P = Grown(b, day: w["age"].isNone ? nil : w["age"].v).plan; let Q = P; let g = Q.build().solid, look = Look(Q); var seen = 0
        func hour(_ v: J) -> (dim: Double, veil: V3) { let h = shading["hours"][Int(v.v)]; return (h["dim"].v, V3(h["veil"][0].v, h["veil"][1].v, h["veil"][2].v)) }
        for v in w["points"].list {
            let i = Int(v["corner"].v), feel = v["feel"].text!, t = v["t"].v, (dim, veil) = hour(v["night"]); var p = Pixel(g.pieces[g.piece[i]]), now = SkinNow()
            p.rest = g.at[i]; p.at = p.rest; p.normal = normalize(g.out[i]); p.along = g.along[i]; p.around = g.around[i]; p.head = g.head[i]; now.mouth = SIMD3<Float>(Float(P.mouth?.w ?? 0), 0, 0.25); now.soreLeg = P.legs.isEmpty ? -1 : 1
            switch feel { case "singing": now.mouth.y = 0.9; now.mouth.z = 1; case "hungry": now.v[4] = 1; now.mouth.y = 0.4; now.mouth.z = -0.6; case "sick": now.v[1] = 1; now.v[0] = 0.4; now.mouth.z = -1; case "cold": now.v[2] = 1; now.v[3] = 1; case "hurt": now.v[5] = 1; now.v[6] = 1; default: break }
            now.wound = Rows(Bone(x: V3(1 / P.R, 0, 0), y: V3(0, 1 / P.R, 0), z: V3(0, 0, 1 / P.R), at: P.rest.p[2] * (-1 / P.R))); let frost = v["noise"][0].v, snow = v["noise"][1].v, what = "\(name), corner \(i), \(feel): "
            let (a, d, k) = Shading.tones(p, look, now) { _, _ in frost }; same(k, v["marked"], what + "marked", 2e-4); same(a, v["lit"], what + "lit", 2e-4); same(d, v["dim"], what + "dim", 2e-4)
            // Frost and snow ask the noise at places of their own.
            let c = Shading.skin(p, look, now, lit: t, dim: dim, veil: veil, white: v["white"].v) { x, _ in feel == "cold" && abs(x - (p.at.x * 9 + p.at.y * 7)) < 1e-9 ? frost : snow }; same(c, v["color"], what + "color", 2e-4); seen += 1
        }
        #expect(seen == 96)
        for v in w["eyes"].list {
            let e = look.eyes[Int(v["eye"].v)], (dim, veil) = hour(v["night"]), l = v["lid"].l, g = v["gaze"].l; var now = EyeNow(); now.lid = F4(Float(l[0]), Float(l[1]), Float(l[2]), Float(l[3])); now.gaze = F4(Float(g[0]), Float(g[1]), Float(g[2]), 0)
            same(Shading.eye([v["q"][0].v, v["q"][1].v], e, now, fade: v["fade"].v, lit: v["t"].v, dim: dim, veil: veil), v["color"], "\(name), eye \(v["q"].l)", 2e-4)
        }
    }
}
