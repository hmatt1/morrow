// What fingers do, and what it means. Touches go in with their time and place, deeds come out. A word at the bottom edge and VoiceOver come out as
// the same deeds, so nothing can be done by a gesture that somebody who can't make it has no other way to do (a test holds that).
import Foundation

/// What can be handed to somebody. What of it there is right now, `Encounter.hand` says.
public enum Gift: String, Sendable, CaseIterable {
    case fruit, cheese, ball, blanket, brush, medicine, broth, dressing, warmth
    /// What of the ontology it is, for whoever draws it.
    public var kind: String { given.kind ?? "Gift_" + rawValue }
    /// With what act it is given, and what kind of thing it is.
    var given: (act: Act, kind: String?) {
        switch self {
        case .fruit: (.feed, "ThingKind_Apple")
        case .cheese: (.feed, "ThingKind_Cheese")
        case .ball: (.playCatch, "ThingKind_Ball")
        case .blanket: (.wrapUp, "ThingKind_Blanket")
        case .brush: (.brush, "ThingKind_Brush")
        case .medicine: (.giveMedicine, nil)
        case .broth: (.spoonFeed, nil)
        case .dressing: (.dressWounds, nil)
        case .warmth: (.holdClose, nil)
        }
    }
}

public enum Deed: Sendable, Equatable {
    /// Looking costs nothing and means nothing. Points across and down; how much nearer.
    case look(Double, Double), nearer(Double)
    /// Without a spot: to us.
    case call(Spot?)
    case touch, stroke(Double), letGo, raiseHand, praise
    case give(Gift)
    /// The ball that was touched. The way of a flick across the screen, in its heights a second; without one it is rolled to where somebody is.
    case throwBall(Double, Double), rollBall
    /// The country's own word. With the way a finger went across the land, if one did.
    case happen(Double?)
    /// One of the country's own things was touched: a flower, a stone (`Scenery.under`).
    case own(Int)
    /// Knocking back on an egg, and taking leave of somebody who has died.
    case knock, part

    /// Which kind of deed it is, whatever its numbers.
    public enum Kind: CaseIterable, Sendable { case look, nearer, call, touch, letGo, raiseHand, praise, give, ball, happen, knock, part }
    public var kind: Kind {
        switch self {
        case .look: .look
        case .nearer: .nearer
        case .call: .call
        case .touch, .stroke: .touch
        case .letGo: .letGo
        case .raiseHand: .raiseHand
        case .praise: .praise
        case .give(.ball), .throwBall, .rollBall: .ball
        case .give: .give
        case .happen, .own: .happen
        case .knock: .knock
        case .part: .part
        }
    }
}

/// What lies under a finger.
public enum Under: Sendable, Equatable { case somebody, ball, own(Int), ground(Spot), sky }

public struct Hands: Sendable {
    public struct Touch: Sendable { public var id: Int, x, y: Double; public init(_ id: Int, _ x: Double, _ y: Double) { self.id = id; self.x = x; self.y = y } }
    private struct Finger { var x0, y0, t0, x, y, t: Double; var way = 0.0 }
    /// Points a finger may shake, seconds until it rests, and points a second from which it is a flick.
    static let shake = 11.0, rest = 0.42, flick = 620.0
    private enum Doing { case nothing, waiting, looking, touching, raised, pinching, flicking }

    private var fingers: [Int: Finger] = [:], doing = Doing.nothing, under = Under.sky, apart = 0.0
    public init() {}
    public var quiet: Bool { fingers.isEmpty }
    public var fingerCount: Int { fingers.count }

    public mutating func down(_ touch: Touch, at t: Double, under u: Under) -> [Deed] {
        fingers[touch.id] = Finger(x0: touch.x, y0: touch.y, t0: t, x: touch.x, y: touch.y, t: t)
        if fingers.count == 1 { under = u; doing = .waiting; return [] }
        let was = doing; doing = .pinching; apart = spread
        return was == .touching ? [.letGo] : []
    }
    private var spread: Double { let f = fingers.values.prefix(2).map { ($0.x, $0.y) }; return f.count < 2 ? 1 : max(20, hypot(f[0].0 - f[1].0, f[0].1 - f[1].1)) }

    public mutating func moved(_ touch: Touch, at t: Double) -> [Deed] {
        guard var f = fingers[touch.id] else { return [] }
        let dx = touch.x - f.x, dy = touch.y - f.y
        f.way += hypot(dx, dy); f.x = touch.x; f.y = touch.y; f.t = t; fingers[touch.id] = f
        switch doing {
        case .pinching: let now = spread, by = apart / now; apart = now; return [.nearer(by)]
        case .touching: return [.stroke(hypot(dx, dy))]
        case .looking: return [.look(dx, dy)]
        case .flicking where under != .ball && t - f.t0 > Self.rest: doing = .looking; return [.look(f.x - f.x0, f.y - f.y0)]
        case .waiting where hypot(f.x - f.x0, f.y - f.y0) > Self.shake:
            switch under {
            case .somebody: doing = .touching; return [.touch, .stroke(f.way)]
            case .ball: doing = .flicking; return []
            default: // a quick swipe is a wind, and nobody knows yet whether it will be one
                if hypot(f.x - f.x0, f.y - f.y0) / max(t - f.t0, 1 / 240) < Self.flick { doing = .looking; return [.look(f.x - f.x0, f.y - f.y0)] }
                doing = .flicking; return []
            }
        default: return []
        }
    }
    /// Time goes by, also while a finger doesn't move. Call it with every picture.
    public mutating func wait(until t: Double) -> [Deed] {
        guard doing == .waiting, let f = fingers.values.first, t - f.t0 >= Self.rest else { return [] }
        if under == .somebody { doing = .touching; return [.touch] }
        if under == .ball { return [] }
        doing = .raised; return [.raiseHand]
    }
    /// height: of the screen in points, by which a flick is measured.
    public mutating func up(_ id: Int, at t: Double, height: Double) -> [Deed] {
        guard let f = fingers.removeValue(forKey: id) else { return [] }
        defer { if fingers.isEmpty { doing = .nothing } }
        guard fingers.isEmpty else { return [] }
        let held = t - f.t0, far = hypot(f.x - f.x0, f.y - f.y0)
        switch doing {
        case .touching: return [.letGo]
        case .waiting:
            switch under {
            case .ground(let s): return [.call(s)]
            case .own(let n): return [.own(n)]
            case .somebody: return [.touch, .letGo]
            case .ball: return [.rollBall]
            case .sky: return []
            }
        case .flicking:
            let s = max(held, 0.05); if under == .ball { return [.throwBall((f.x - f.x0) / s / height, (f.y - f.y0) / s / height)] }
            return far > 46 ? [.happen(f.x >= f.x0 ? 1 : -1)] : []
        default: return []
        }
    }
    /// A call comes in, or the system takes the finger away: nothing is done, and nobody is held on to.
    public mutating func taken() -> [Deed] { defer { fingers = [:]; doing = .nothing }; return doing == .touching ? [.letGo] : [] }
}

/// The words at the bottom edge.
public enum Word: Hashable, Sendable {
    case call, touch, letGo, hand, praise, give, back, country, gift(Gift), left, right, nearer, farther
    /// For an egg, for somebody new, and for a goodbye.
    case hold, knock, nameIt, days, leave

    public func deed(points: Double = 90) -> Deed? {
        switch self {
        case .call: .call(nil)
        case .touch, .hold: .touch
        case .knock: .knock
        case .leave: .part
        case .letGo: .letGo
        case .hand: .raiseHand
        case .praise: .praise
        case .country: .happen(nil)
        case .gift(let g): .give(g)
        case .left: .look(points, 0)
        case .right: .look(-points, 0)
        case .nearer: .nearer(0.85)
        case .farther: .nearer(1 / 0.85)
        case .give, .back, .nameIt, .days: nil // they only open and close something
        }
    }
}
