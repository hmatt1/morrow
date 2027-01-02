// What a body can be asked to do, what it feels, and where it stands: the words between feeling (Feel.swift), rig and renderer.
import Foundation

/// Everything a body can do with itself, on whatever it has. All are 0 in somebody who just stands, and `look` is 1.
enum Move: Int, CaseIterable, Sendable {
    case crouch, curl, arch, pitch, roll, bend, tuck, headUp, nod, tilt, look, flatten, raise, droop, wrap, sway, wag, fly, spread, reach, tall, lie, splay, over, away, fell
    /// By the name the web version has for it.
    var name: String { "\(self)" }
}

/// How much of each.
struct Pose: Sendable, Equatable {
    private var v = SIMD32<Double>.zero
    /// How far off the ground it jumps.
    var up = 0.0
    init() { self[.look] = 1 }
    subscript(_ m: Move) -> Double { get { v[m.rawValue] } set { v[m.rawValue] = newValue } }
    /// Goes to these by so much.
    mutating func blend(_ much: Double, _ to: KeyValuePairs<Move, Double>) { if much > 0 { for (m, x) in to { self[m] = mix(self[m], x, much) } } }
    mutating func atLeast(_ m: Move, _ x: Double) { self[m] = max(self[m], x) }
}

/// What a feeling does besides, and what it paints.
struct Signs: Sendable, Equatable {
    // How it holds itself.
    var glad = 0.0, shut = 0.0, open = 0.0, smile = 0.25, up = 0.0, tremble = 0.0, feet = 0.0, hurt = 0.0, slow = 1.0, quick = 0.0, calm = 0.0, waist = 0.0
    /// A swelling that runs along it: where, from belly to throat, and how large.
    var bulge: SIMD2<Double>?
    // What one sees on it.
    var ribs = 0.0, pale = 0.0, green = 0.0, cold = 0.0, nose = 0.0, sore = 0.0, puffed = 0.0, haze = 0.0
    // What happens now and is over.
    var sigh = 0.0, kick = 0.0, worry = 0.0, flinch = 0.0, beg = 0.0
    /// It looks out, and not at you. It lies on its side.
    var far = false, side = false
}

/// The ground somebody stands on.
public struct Ground: Sendable {
    /// How high it is at x, z.
    public var y: @Sendable (Double, Double) -> Double
    /// How high the water stands there, if there is any in this country.
    public var water: (@Sendable (Double, Double) -> Double)?
    public init(y: @escaping @Sendable (Double, Double) -> Double, water: (@Sendable (Double, Double) -> Double)? = nil) { self.y = y; self.water = water }
}

/// Something it walks round: where, and how wide.
public struct Block: Sendable { public var x: Double, z: Double, r: Double; public init(x: Double, z: Double, r: Double) { self.x = x; self.z = z; self.r = r } }

/// What is asked of a rig in one step.
struct Asked: Sendable {
    var pose = Pose(), look: V3?, noseAt: V3?, blocks: [Block] = [], breath = 0.0, wind = SIMD2<Double>.zero, tremble = 0.0, slow = 1.0, signs = Signs()
    /// How deep it can bend to what it puts its nose to.
    var most = 9.0
    /// What a performance asks for besides (Performing.swift).
    var more = More()
}

/// What only a performance asks of a body. As long as all of it is nothing, the rig comes to the numbers of the web version.
struct More: Sendable, Equatable {
    /// Where its nose is to be, also if that is higher than its head.
    var nose: V3?
    /// How far all of it leans over, on its feet; softly, and at once. Its front goes all of the way, its rump a third.
    var lean = V3.zero, thrust = V3.zero
    /// What its head does at once: nod, turn and tilt.
    var jab = V3.zero
    /// How far it has gone head over heels, as an angle, and how far somebody long has made itself into a hoop for that.
    var flip = 0.0, hoop = 0.0
    /// How far its front feet have gone somewhere: its left and its right one, or the only one it has to spare.
    var paws: [Paw] = []
    struct Paw: Sendable, Equatable { var side: Double, at: V3, much: Double }
    /// Somebody acts: its neck gathers speed and slows down on its way, however long it is.
    var acts = false
    /// How far it is stretched out in the air, legs and all.
    var flight = 0.0
    /// Something lies over its back, and everything on that is pressed flat, however hard it is.
    var pressed = 0.0
    /// What somebody long coils up round, or on, and how far out at most.
    var coilAt: V3?, coilWide = 9.0
    /// One part of it goes out from under a finger.
    var flick: Flick?
    static let none = More()
}
