// Still water that mirrors what stands in it, with rings where something has touched it. wild/kit/water.js of the web version; the shader is
// `still_water` in Morrow/Kit/Kit.metal.
import Foundation

/// What `still_water` is told. In memory as the struct of the same name in Kit.h, and the first thing in whatever a country with such water tells its
/// shaders. A test compares the two.
struct Pond: Sendable {
    /// From the world into the mirror's picture.
    var to_mirror = Columns()
    /// How much of its second color the wind draws on it, and how clearly it mirrors, 0 to 1.
    var wind_clear = F4.zero
    /// The color of its rings.
    var glow = F4.zero
    /// x, z, how old, how strong.
    var ring = (F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero, F4.zero)

    init(wind: Double, clear: Double, glow: V3, _ r: Rings, _ eye: Eye, _ level: Double) {
        to_mirror = Columns(eye.below(level).matrix); wind_clear = F4(Float(wind), Float(clear), 0, 0); self.glow = row(glow, 1)
        let l = r.list.map { F4($0) }; ring = (l[0], l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8], l[9])
    }
}

/// Rings on water, the latest ten.
struct Rings: Sendable {
    private(set) var list = [SIMD4<Double>](repeating: [0, 0, 9, 0], count: 10), next = 0
    mutating func add(_ x: Double, _ z: Double, _ strength: Double) { list[next % 10] = [x, z, 0, strength]; next += 1 }
    mutating func step(_ dt: Double) { for i in list.indices { list[i].z += dt } }
    mutating func stand(_ l: [[Double]]) { for (i, r) in l.prefix(10).enumerated() { list[i] = SIMD4(r) } }
}

extension Eye {
    /// The same eye as far below the water as it is above, looking up as steeply as it looks down. Not mirrored left to right: whoever reads the picture
    /// looks for a place in it, and not for a point of the screen.
    func below(_ level: Double) -> Eye {
        var e = self; let at = V3(at.x, 2 * level - self.at.y, self.at.z), way = back * -1; e.look(from: at, to: at + V3(way.x, -way.y, way.z)); return e
    }
    /// Into the picture, with the surface of the water instead of what is right before the lens as the nearest there is: nothing below it is drawn.
    func matrix(above level: Double, by: Double = 0.01) -> Matrix {
        // The plane as the eye sees it, and the corner of the picture that is furthest behind it, which stays as far as it was.
        let c = SIMD4(right.y, up.y, back.y, at.y - level + by), f = 1 / half, q = SIMD4((c.x < 0 ? -1 : 1) * half * aspect, (c.y < 0 ? -1 : 1) * half, -1, 1 / Self.far), s = c / (c * q).sum()
        return Matrix([f / aspect, 0, s.x, 0], [0, f, s.y, 0], [0, 0, s.z, -1], [0, 0, s.w, 0]) * .view(eye: at, right: right, up: up, back: back)
    }
}

extension Frame {
    /// The same for the eye below the water. by: how far below its surface things still count.
    func mirrored(_ eye: Eye, _ level: Double, by: Double = 0.01) -> Frame {
        let e = eye.below(level); var f = self
        f.to_picture = Columns(e.matrix(above: level, by: by)); f.eye_time = row(e.at, Double(eye_time.w))
        f.ahead = row(e.back * -1, 0); f.across = row(e.right * e.half * e.aspect, 0); f.upward = row(e.up * e.half, 0); return f
    }
}
