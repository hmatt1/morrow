// What fingers do, and what it means. Touches go in with their time and place, deeds come out. A word at the bottom edge and VoiceOver come out as
// the same deeds, so nothing can be done by a gesture that somebody who can't make it has no other way to do (a test holds that).
import Foundation
import enum MorrowBeasts.Touched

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
    /// A short one, on an egg or on somebody. Whoever is tapped answers by themselves and at once; life hears where that was, and may have an answer of its own.
    case tap
    /// The same by a word, on that spot.
    case tapOn(Touched)
    case give(Gift)
    /// A thing that lies there comes along with the finger. It is let go of, and falls; or it is thrown, as fast as the finger was: in heights of the screen a second.
    case take(EntityID), letFall, throwIt(Double, Double)
    /// The ball is rolled to where somebody is.
    case rollBall
    /// The blanket comes off whoever has it on, by a word. A finger pulls it off.
    case unwrap
    /// One goes to another place of the country, by a word. A finger taps what stands there.
    case goTo(String)
    /// The country's own word. With the way it goes, if somebody says one.
    case happen(Double?)
    /// One of the country's own things was touched: a flower, a stone (`Scenery.under`).
    case own(Int)
    /// A tap on an egg by a word, where a finger does that by itself (`Encounter.egg`), and taking leave of somebody who has died.
    case knock, part

    /// Which kind of deed it is, whatever its numbers.
    public enum Kind: CaseIterable, Sendable { case look, nearer, call, touch, letGo, raiseHand, praise, give, ball, happen, knock, part }
    public var kind: Kind {
        switch self {
        case .look, .goTo: .look
        case .nearer: .nearer
        case .call: .call
        case .touch, .stroke, .tap, .tapOn: .touch
        case .letGo: .letGo
        case .raiseHand: .raiseHand
        case .praise: .praise
        case .give(.ball), .take, .letFall, .throwIt, .rollBall: .ball
        case .give, .unwrap: .give
        case .happen, .own: .happen
        case .knock: .knock
        case .part: .part
        }
    }
}

/// What lies under a finger. An egg answers that by itself, and at once.
public enum Under: Sendable, Equatable { case somebody, egg(EntityID), thing(EntityID), own(Int), ground(Spot), sky }

public struct Hands: Sendable {
    public struct Touch: Sendable { public var id: Int, x, y: Double; public init(_ id: Int, _ x: Double, _ y: Double) { self.id = id; self.x = x; self.y = y } }
    private struct Finger {
        var x0, y0, t0, x, y, t: Double, way = 0.0, lately: [(t: Double, x: Double, y: Double)] = []
        /// How fast it was in its last moments, in points a second. Whoever stops before they let go doesn't throw.
        func speed(at now: Double) -> (x: Double, y: Double) { guard let a = lately.first(where: { now - $0.t <= Hands.last }), t > a.t, now - t < Hands.last else { return (0, 0) }; let s = max(t - a.t, 1 / 60); return ((x - a.x) / s, (y - a.y) / s) }
    }
    /// Points a finger may shake, seconds until it rests, and points a second from which what it has is thrown.
    static let shake = 11.0, rest = 0.42, flick = 620.0
    /// The seconds before it lets go by which a throw goes.
    static let last = 0.08
    private enum Doing { case nothing, waiting, looking, touching, raised, pinching, carrying, tapping }

    private var fingers: [Int: Finger] = [:], doing = Doing.nothing, under = Under.sky, apart = 0.0
    public init() {}
    public var quiet: Bool { fingers.isEmpty }
    public var fingerCount: Int { fingers.count }

    public mutating func down(_ touch: Touch, at t: Double, under u: Under) -> [Deed] {
        fingers[touch.id] = Finger(x0: touch.x, y0: touch.y, t0: t, x: touch.x, y: touch.y, t: t)
        if fingers.count == 1 { under = u; fingers[touch.id]!.lately = [(t, touch.x, touch.y)]; if case .thing(let id) = u { doing = .carrying; return [.take(id)] }; if case .egg = u { doing = .tapping; return [] }; doing = .waiting; return [] }
        let was = doing; doing = .pinching; apart = spread
        return was == .touching ? [.letGo] : was == .carrying ? [.letFall] : []
    }
    private var spread: Double { let f = fingers.values.prefix(2).map { ($0.x, $0.y) }; return f.count < 2 ? 1 : max(20, hypot(f[0].0 - f[1].0, f[0].1 - f[1].1)) }

    public mutating func moved(_ touch: Touch, at t: Double) -> [Deed] {
        guard var f = fingers[touch.id] else { return [] }
        let dx = touch.x - f.x, dy = touch.y - f.y
        f.way += hypot(dx, dy); f.x = touch.x; f.y = touch.y; f.t = t; f.lately.append((t, touch.x, touch.y)); while f.lately.count > 2, t - f.lately[0].t > Self.last { f.lately.removeFirst() }; fingers[touch.id] = f
        switch doing {
        case .pinching: let now = spread, by = apart / now; apart = now; return [.nearer(by)]
        case .touching: return [.stroke(hypot(dx, dy))]
        case .looking: return [.look(dx, dy)]
        // Over them it strokes. Over anything else it turns the camera, however quick it is and however long it has rested before: what is there answers a tap.
        case .waiting where hypot(f.x - f.x0, f.y - f.y0) > Self.shake, .raised where hypot(f.x - f.x0, f.y - f.y0) > Self.shake:
            switch under {
            case .somebody: doing = .touching; return [.touch, .stroke(f.way)]
            default: doing = .looking; return [.look(f.x - f.x0, f.y - f.y0)]
            }
        default: return []
        }
    }
    /// Time goes by, also while a finger doesn't move. Call it with every picture.
    public mutating func wait(until t: Double) -> [Deed] {
        guard doing == .waiting, let f = fingers.values.first, t - f.t0 >= Self.rest else { return [] }
        if under == .somebody { doing = .touching; return [.touch] }
        doing = .raised; return [.raiseHand]
    }
    /// height: of the screen in points, by which a flick is measured.
    public mutating func up(_ id: Int, at t: Double, height: Double) -> [Deed] {
        guard let f = fingers.removeValue(forKey: id) else { return [] }
        defer { if fingers.isEmpty { doing = .nothing } }
        guard fingers.isEmpty else { return [] }
        switch doing {
        case .touching: return [.letGo]
        case .carrying: let v = f.speed(at: t); return [hypot(v.x, v.y) < Self.flick ? .letFall : .throwIt(v.x / height, v.y / height)]
        case .waiting:
            switch under {
            case .ground(let s): return [.call(s)]
            case .own(let n): return [.own(n)]
            case .somebody: return [.tap]
            case .sky, .thing, .egg: return []
            }
        default: return []
        }
    }
    /// A call comes in, or the system takes the finger away: nothing is done, and nobody is held on to.
    public mutating func taken() -> [Deed] { defer { fingers = [:]; doing = .nothing }; return doing == .touching ? [.letGo] : doing == .carrying ? [.letFall] : [] }
}

/// The words at the bottom edge.
public enum Word: Hashable, Sendable {
    case call, touch, letGo, hand, praise, give, unwrap, back, country, gift(Gift), left, right, nearer, farther
    /// For an egg, for somebody new, and for a goodbye.
    case knock, nameIt, days, leave
    /// To one of the country's places, by its name in the ontology.
    case go(String)
    /// On a spot of theirs, for VoiceOver.
    case tap(Touched)

    public func deed(points: Double = 90) -> Deed? {
        switch self {
        case .call: .call(nil)
        case .touch: .touch
        case .knock: .knock
        case .leave: .part
        case .letGo: .letGo
        case .hand: .raiseHand
        case .praise: .praise
        case .country: .happen(nil)
        case .gift(let g): .give(g)
        case .unwrap: .unwrap
        case .go(let p): .goTo(p)
        case .tap(let w): .tapOn(w)
        case .left: .look(points, 0)
        case .right: .look(-points, 0)
        case .nearer: .nearer(0.85)
        case .farther: .nearer(1 / 0.85)
        case .give, .back, .nameIt, .days: nil // they only open and close something
        }
    }
}
