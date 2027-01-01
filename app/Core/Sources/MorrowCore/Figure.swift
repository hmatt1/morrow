// The one place where a being becomes a drawing. `Encounter` says where somebody goes, what they are doing and whom they look at; a `Figure` walks,
// stands, feels and shows it, and is the only one that knows what a body is. For now that is `StandInFigure` (StandIn.swift). With app/Beasts it is
// a struct of the app round `Beast`, which has the same words for it: put, go, stop, step. Whoever draws it asks `Encounter.figure` for it.

/// What somebody shows in this picture: what life says of them, and what is going on round them.
public struct Showing: Sendable {
    public var being: Being, now: Second
    /// What they look at, or nil, and the wind where they stand.
    public var see: V3?, wind = SIMD2<Double>.zero
    /// A hand is on them. They have just been spoken to. They are there only as an egg.
    public var touched = false, listening = false
    public var action: String? { being.activity?.action }
    public var asleep: Bool { action == "Action_Sleep" }
    public var egg: Bool { being.hatched == nil }
}

public protocol Figure: Sendable {
    /// Where they stand, which way they face and how fast they are.
    var at: V3 { get }
    var heading: Double { get }
    var speed: Double { get }
    /// On their way somewhere.
    var going: Bool { get }
    /// How far they reach ahead of where they stand, behind it and to each side, how tall they are, and where on their back a bird would sit.
    var front: Double { get }
    var behind: Double { get }
    var aside: Double { get }
    var tall: Double { get }
    var back: V3 { get }
    /// What of them moves plants aside: where, and how wide. The first ones are feet.
    var limbs: [SIMD4<Double>] { get }
    /// Their colors, in the light and out of it, the first one the most of them: for shells and flowers.
    var colors: [(lit: Tint, dim: Tint)] { get }
    /// Here, from one moment to the next.
    mutating func put(_ x: Double, _ z: Double, heading: Double, _ land: Land)
    /// Goes there. face: which way to look then.
    mutating func go(_ x: Double, _ z: Double, quick: Bool, near: Double, face: Double?)
    mutating func stop()
    /// Turns that way where they stand.
    mutating func turn(_ heading: Double)
    mutating func step(_ dt: Double, _ s: Showing, in world: World)
    /// What of them is drawn by the country's own renderer. Nothing, if they bring their own.
    func show(_ c: inout Cast)
}
