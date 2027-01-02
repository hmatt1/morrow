// Birds far off, of two folds, that go to sleep when it gets dark: wild/kit/small.js of the web version. Wind country's have a will of their own (Air.swift).
import Foundation

struct Flock: Sendable {
    private struct Bird: Sendable { var at = V3.zero, turn = Turn(), r, a, h, v: Double }
    private var birds: [Bird] = [], hour = 0.0, still: [F4]?
    private let away: Double
    /// For how long they are still startled, and how far that has driven them apart, 0 to 1.
    private var scared = 0.0, wild = 0.0
    /// A finger was there. They fly up and apart, and find together again.
    mutating func startle() { scared = 1.6 }
    /// For a finger (Kit/Asked.swift): where each of them is, if they aren't asleep.
    var moving: [Moving] { hour >= 0.7 || still != nil ? [] : birds.indices.filter { birds[$0].at != .zero }.map { Moving(at: birds[$0].at, size: 0.6, matter: .beast, name: "flock", which: $0) } }
    /// high: between which heights over the land. away: how far off.
    init(_ count: Int, high: (Double, Double), away: Double, _ c: inout Chance) { self.away = away; for _ in 0..<count { birds.append(Bird(r: c.next(8, 18), a: c.next(0, 6), h: c.next(high.0, high.1), v: c.next(0.35, 0.6))) } }

    mutating func step(_ a: Around) {
        hour = a.hour; scared = max(0, scared - a.dt); wild = toward(wild, scared > 0 ? 1 : 0, scared > 0 ? 3 : 0.5, a.dt)
        for i in birds.indices {
            var b = birds[i]; let was = b.at; b.a += a.dt * b.v * (1 + 1.6 * wild); let r = b.r * (1 + 0.35 * wild * (i % 2 == 0 ? 1 : -1)), x = a.at.x + sin(b.a) * r - 1, z = a.at.z - away + cos(b.a * 1.3) * r * 0.7; b.at = V3(x, a.land.y(x, z) + b.h + sin(b.a * 2.1) * 1.1, z); b.at.y += wild * (1.2 + 0.7 * Double(i % 3)); let d = b.at - was
            if dot(d, d) > 1e-8, was != .zero { b.turn = Turn(axis: V3(0, 1, 0), angle: atan2(d.x, d.z)) * Turn(axis: V3(1, 0, 0), angle: -atan2(d.y, (d.x * d.x + d.z * d.z).squareRoot())) * Turn(axis: V3(0, 0, 1), angle: -0.5 * cos(b.a * 1.3)) }
            birds[i] = b
        }
    }
    /// l: two rows each, where, and its turn.
    mutating func stand(_ l: [[Double]]) { still = l.map { F4(SIMD4($0)) } }
    /// Three rows each, for `flock_corner`: where; its turn; its color, and which one it is.
    func drawn(_ color: V3) -> [F4] {
        if let s = still { return stride(from: 0, to: s.count, by: 2).flatMap { [s[$0], s[$0 + 1], row(color, Double($0 / 2))] } }
        return hour >= 0.7 ? [] : birds.enumerated().flatMap { [row($1.at, 1), F4($1.turn.v), row(color, Double($0))] }
    }
    static let way = Way("flock_corner", "flock", both: true)
}
