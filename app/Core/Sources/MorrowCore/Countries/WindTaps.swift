// What only Wind country does about a tap, beside its seed heads (Kit/Heads.swift) and its birds: it has no setting of its own that could say so.
import Foundation

struct WindTaps: Sendable {
    private var tree = Seldom(), cloud = Seldom()
    init() {}
    /// Empty: it answers by what it is made of.
    mutating func marvel(_ q: Asked, _ p: Place) -> [Thrown] {
        switch (q.name, q.matter) {
        // The bent tree lets go of everything it has, from all over its crown, and three leave it who had only just sat down.
        case ("crown", _), ("paper", .wood):
            guard tree.comes() else { return [] }
            var l = [Thrown(q.at, .wood, [Answers.Part(.wings, .flies, 3, 0.1, .beast, up: 0.3, wide: 0.5, late: 0.1)])]
            for c in p.crown { l.append(Thrown(c.at - V3(0, c.high * 0.5, 0), .leaf, [Answers.Part(.leaf, .flutters, 4, 0.055, wide: 0.5)])) }; return l
        // A cloud lets go of its lower half.
        case ("sky", .cloud):
            guard cloud.comes() else { return [] }
            return [Thrown(q.at, .cloud, [Answers.Part(.puff, .drifts, 5, 0.1, .pale, up: -0.1, wide: 0.4, quick: 0.4), Answers.Part(.chip, .falls, 12, 0.014, .water, up: -0.2, wide: 0.4, quick: 0.2, late: 0.25)])]
        default: return []
        }
    }
}
