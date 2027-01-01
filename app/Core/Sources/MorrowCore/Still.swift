// A frame for a picture on nothing: one light, one eye, and no country round it. Morrow/Stills.swift draws with it.
import Foundation

extension Frame {
    /// at: what is looked at. reach: how much of what is round it is to be seen. from: from which side, as a heading. above: how much from above, in radians.
    /// The light always comes from the left, over the shoulder of whoever looks, wherever that is.
    public static func still(country: String, hour: Double, at: SIMD3<Double>, reach: Double, from side: Double, above: Double) -> Frame {
        var f = Frame(), e = Eye(); e.fov = 20; e.aspect = 1; let way = V3(sin(side) * cos(above), sin(above), cos(side) * cos(above)); e.look(from: at + way * (reach / e.half), to: at)
        let sun = normalize(e.right * -0.62 + V3(0, 1, 0) * 0.72 + way * 0.5)
        func four(_ v: V3, _ w: Double) -> F4 { F4(Float(v.x), Float(v.y), Float(v.z), Float(w)) }
        f.hour = (Country.all.first { $0.id == country } ?? Country.all[0]).at(hour); f.to_picture = Columns(e.matrix); f.to_own = Columns(World.cast(at, sun, reach * 1.5, World.ownSize))
        f.eye_time = four(e.at, 0); f.ahead = four(e.back * -1, 0); f.across = four(e.right * e.half, 0); f.upward = four(e.up * e.half, 0); f.sun = four(sun, 0)
        f.air_clouds = F4(1e6, 0, 1, 0); f.drift_world_fear = F4(0, 0, 1, 0); f.shade_own = F4(0, 1, 1 / Float(World.ownSize), Float(reach * 1.5)) // no air, no clouds, and a country's shadow map that is empty
        f.prop.0 = F4(0, 0, 0, 1); f.prop_turn.0 = F4(0, 0, 0, 1) // a thing lies in the middle, as large as it is
        return f
    }
}

extension Place {
    /// The shape of something one can give: by its kind in the ontology, or as in `Mesh.gifts`.
    public static func gift(_ kind: String) -> Mesh? { Mesh.gifts.first { $0.0 == kind }?.1 ?? Mesh.things.first { $0.0 == kind }?.1 }
}
extension Mesh {
    /// Its middle, and how far it reaches from there.
    public var box: (middle: SIMD3<Double>, reach: Double) {
        guard var lo = vertices.first?.p else { return (.zero, 1) }; var hi = lo; for v in vertices { lo = V3(min(lo.x, v.p.x), min(lo.y, v.p.y), min(lo.z, v.p.z)); hi = V3(max(hi.x, v.p.x), max(hi.y, v.p.y), max(hi.z, v.p.z)) }
        let m = (lo + hi) / 2; return (m, vertices.reduce(0) { max($0, length($1.p - m)) })
    }
}
