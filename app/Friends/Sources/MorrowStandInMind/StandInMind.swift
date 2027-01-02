// Somebody to stand in for life on a visit, for tests and pictures. Nobody who plays ever meets it: it is a target of its own, and the app has this file for
// the simulator only (App.xcconfig leaves it out of everything that is built for a phone).
#if canImport(MorrowFriends)
import MorrowFriends
#endif

/// Stands in for life, as StandIn.swift does in the app. None of its numbers mean anything. Each of its pets likes its guest sooner or later.
public struct StandInMind: Mind, Equatable {
    private var chance: UInt64, romps = 0, done = 0
    /// For a picture or a trial: everything goes quickly, and nobody ever says no.
    private let isEager: Bool
    /// It does nothing new any more, so that a moment stays.
    public var isStill = false
    public init(seed: UInt64, isEager: Bool = false) { chance = seed; self.isEager = isEager }
    private mutating func draw() -> Double { chance = chance &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Double(chance >> 33) / 2_147_483_648 }

    public mutating func wants() -> Want? {
        if isStill { return nil }
        if romps == 0 { return Want("Action_Romp") }
        return [Want("Action_ChaseTogether", with: "ThingKind_Ball"), Want("Action_Race"), Want("Action_Romp"), Want("Action_Tumble")][isEager ? done % 4 : Int(draw() * 4)]
    }
    public mutating func joins(_ action: String) -> Bool { isEager || done < 2 || draw() < 0.8 }
    public mutating func could(_ action: String) -> Bool { joins(action) }
    public mutating func lasts(_ action: String, isOurs: Bool) -> Int { if isStill { return 100_000 }; return isEager ? 3 : action == "Action_Tumble" ? 6 : action == "Action_Race" ? 14 : 20 + Int(draw() * 20) }
    public mutating func doesWell(_ action: String, isOurs: Bool) -> Double { 0.3 + 0.6 * draw() }
    public mutating func lived(_ event: SharedEvent) { if event.outcome == .completed { done += 1; if event.played == "Action_Romp" { romps += 1 } } }
    public var wouldHaveYoung: Bool { romps > 0 && done > 1 }
}
