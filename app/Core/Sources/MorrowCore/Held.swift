// A finger and a thing: how it hangs from there, what the view does meanwhile, and how it flies. Who notices, and what life is asked for, is in Encounter.swift.
import Foundation
import enum MorrowBeasts.Touched

/// What a finger does just now, and what it has just done. In a box of its own (`Boxed`), because whoever is asked anything carries all of an encounter along.
struct Thumb: Sendable {
    /// Where it is in the picture, 0 to 1 from the left and the top, as long as one is down. Where on them the hand is that they feel. It came down on them, and not beside.
    var finger: SIMD2<Double>?, palm: V3?, onThem = false
    /// Where they were tapped last, and when. They have stopped under a hand, and will go on.
    var spot: Touched?, tappedAt = -9.0, stopped = false
    /// What it has, and what it has just let go of, when, and whether that was a throw.
    var held: Held?, loose: (id: EntityID, at: Double, thrown: Bool)?
    /// Where the ball is to come to lie that somebody has asked for, and since when it is on its way.
    var goes: (to: V3, at: Double)?
    /// What is still falling, and will lie there then. And what is at their mouth, and has to be asked for.
    var lands: EntityID?, bites: EntityID?, bitten = false
    /// Somebody still has on what a finger has hold of: it is theirs until it has come off. Then life hears of it, once.
    var worn = false, off: EntityID?
    /// Since when it has been round them: a hand has laid it there, and is done soon after.
    var round: Double?
    /// How hard somebody pulls at the other end.
    var tug = 0.0
    /// For how long the ball has lain there in a game. When it was last thrown.
    var waits = 0.0, thrownAt = 0.0
}
/// A thing that a finger has.
struct Held: Sendable {
    let id: EntityID
    /// For how long, where it hangs now, and how far before us that is, along the ground. Up in the picture is up; only at the ground it comes nearer.
    var age = 0.0, at: V3, far: Double
    /// As the view was when it was taken. As long as a finger has something, that neither turns nor comes nearer.
    var lens: Cast.Lens?, focus = V3.zero
    /// Where it was taken.
    let from: V3
    /// How far the thing is above the finger, in heights of the picture, so that one sees it.
    static let above = 14.0 / 852, nearest = 1.3

    /// Nothing is thrown down by carrying it: how large it is matters only for how high it hangs.
    init(_ id: EntityID, at p: V3, _ f: Follow) { self.id = id; at = p; from = p; far = max(Self.nearest, dot(p - f.eye.at, Self.ahead(f.eye))) }
    static func ahead(_ e: Eye) -> V3 { normalize(V3(-e.back.x, 0, -e.back.z)) }

    /// Time goes by, and the finger is there. r: how large it is.
    mutating func step(_ dt: Double, _ finger: SIMD2<Double>, _ f: Follow, _ land: Land, beside who: V3?, over: (at: V3, tall: Double)? = nil, water: Double?, r: Double) {
        age += dt; let e = f.eye, fw = Self.ahead(e), ray = f.ray(finger.x, finger.y - Self.above - r / (far * e.half * 2)), k = dot(ray, fw); var q = at
        func floor(_ p: V3) -> Double { max(land.y(p.x, p.z), water ?? -.infinity) + r }
        // Whoever is small is near to us. So that it isn't larger than they are, it goes as far off as they stand, as long as it is in the air.
        if let who, at.y > floor(at) + 0.12, case let there = dot(who - e.at, fw) * 0.95, far < there { far += (there - far) * (1 - exp(-2.5 * dt)) }
        // A blanket above somebody is as far off as they are, or it would only hang in front of them or behind.
        if let over, k > 0.05, case let there = dot(over.at - e.at, fw), there > Self.nearest, case let p = e.at + ray * (there / k), p.y > land.y(over.at.x, over.at.z) + 0.5 * over.tall, abs(dot(p - over.at, normalize(V3(e.right.x, 0, e.right.z)))) < 0.25 + 0.7 * over.tall { far += (there - far) * (1 - exp(-9 * dt)) }
        if k > 0.05 { q = e.at + ray * (far / k) }
        if q.y < floor(q) { if let g = land.hit(e.at, ray, far: 40) { far = min(far, max(Self.nearest, dot(g - e.at, fw))); q = e.at + ray * (far / max(k, 0.05)) }; q.y = max(q.y, floor(q)) }
        // At once, and yet one sees it come.
        at += (q - at) * (1 - exp(-22 * dt))
    }
    /// Where the view rests. Whoever carries it to the edge of the picture and stays there takes that along.
    mutating func look(_ dt: Double, _ c: inout Cast, _ finger: SIMD2<Double>, _ e: Eye) {
        if lens == nil { lens = c.lens; focus = c.focus }; lens!.still = true; let edge = smooth(0.86, 0.97, finger.x) - smooth(0.14, 0.03, finger.x); focus += V3(e.right.x, 0, e.right.z) * (edge * 0.9 * dt * smooth(0.5, 1.5, age)); c.lens = lens!; c.focus = focus; c.speed = 0
    }

    /// How fast it leaves. x, y: how fast the finger was, in heights of the picture a second. Up in the picture is away from us and up.
    static func thrown(_ x: Double, _ y: Double, far: Double, _ e: Eye) -> V3 {
        let m = 2 * far * e.half, right = V3(e.right.x, 0, e.right.z), up = -y * m; var v = right * (x * m * 0.9) + ahead(e) * (up > 0 ? up * 0.62 : up * 0.45); let l = length(v), most = 3.5; if l > most { v *= most / l }
        v.y = min(3.1, 0.9 + 0.3 * abs(up)); return v
    }
}
