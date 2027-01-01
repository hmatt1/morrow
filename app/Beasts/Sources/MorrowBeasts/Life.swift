// What somebody does between the things the game says it does: base/life.js. It wants something, goes where that is, does it for as long as it
// likes, and wants something else. What a pet really does, needs and becomes is decided by the simulation alone: this is for whoever has none
// behind it, such as somebody in a picture, and for the small things in between.
import Foundation

/// Whoever can be sent somewhere.
public protocol Walker {
    var going: Bool { get }
    mutating func go(_ x: Double, _ z: Double, speed: Double, near: Double, face: Double?)
    mutating func stop()
}
extension Beast: Walker {}

public struct Life: Sendable {
    public enum Need: Int, CaseIterable, Sendable { case thirst, sleep, hunger, play
        /// How much more of it there is each second.
        var grows: Double { switch self { case .thirst: 1 / 90; case .sleep: 1 / 150; case .hunger: 1 / 110; case .play: 1 / 60 } }
    }
    public struct Spot: Sendable { public var x: Double, z: Double, near = 0.15, face: Double?; public init(x: Double, z: Double, near: Double = 0.15, face: Double? = nil) { self.x = x; self.z = z; self.near = near; self.face = face } }
    /// Something it can want.
    public struct Wish: Sendable {
        public var name: String, time: ClosedRange<Double>, pace: Double, eases: [Need: Double]
        /// Where it does it, if not where it stands, and how much it wants to.
        public var at: (@Sendable () -> Spot)?, weigh: @Sendable (Life) -> Double
        public init(_ name: String, time: ClosedRange<Double>, pace: Double = 0.8, eases: [Need: Double] = [:], at: (@Sendable () -> Spot)? = nil, weigh: @escaping @Sendable (Life) -> Double) { self.name = name; self.time = time; self.pace = pace; self.eases = eases; self.at = at; self.weigh = weigh }
    }
    public enum Happened: String, Sendable { case going, doing, over }

    public private(set) var fear = 0.0, joy = 0.4, need: [Need: Double] = [.thirst: 0.5, .sleep: 0.2, .hunger: 0.5, .play: 0.5]
    /// What it wants, also on the way there; what it does once it is there, for how long already and for how long still.
    public private(set) var wish: String?, doing: String?, age = 0.0, left = 0.0
    /// What has begun and ended since somebody last took it.
    public var told: [(String, Happened)] = []
    private let wishes: [Wish]
    private var rand: Chance, before: [String?] = [nil, nil, nil], time = 0.0

    public init(_ wishes: [Wish], first: String? = nil, seed: UInt32, _ who: inout some Walker) { self.wishes = wishes; rand = Chance(seed); begin(first ?? wishes[0].name, &who) }

    public mutating func begin(_ name: String, for seconds: Double? = nil, at: Spot? = nil, _ who: inout some Walker) {
        guard let w = wishes.first(where: { $0.name == name }) else { return }
        if doing != nil { told.append((wish!, .over)) }; before = [wish, before[0], before[1]]; wish = name; doing = nil; age = 0; time = seconds ?? rand.next(w.time.lowerBound, w.time.upperBound)
        if let p = at ?? w.at?() { who.go(p.x, p.z, speed: w.pace, near: p.near, face: p.face) } else { who.stop() }; told.append((name, .going))
    }
    public mutating func please(_ k: Double = 0.3) { joy = clamp(joy + k) }
    private mutating func choose() -> String {
        let l = wishes.map { w in (w.name, max(0, w.weigh(self)) * (w.name == wish ? 0.05 : before.contains(w.name) ? 0.35 : 1)) }; var x = rand.next() * l.reduce(0) { $0 + $1.1 }; for (n, w) in l { x -= w; if x <= 0 && w > 0 { return n } }; return l[0].0
    }
    /// hide: what it falls into for as long as it is afraid.
    @discardableResult public mutating func step(_ dt: Double, afraid: Bool = false, hide: String? = nil, _ who: inout some Walker) -> String? {
        fear = toward(fear, afraid ? 1 : 0, afraid ? 4 : 0.7, dt); joy = toward(joy, afraid ? 0 : 0.4, 0.12, dt); let eases = doing.flatMap { d in wishes.first { $0.name == d } }?.eases ?? [:]
        for n in Need.allCases { need[n] = clamp(need[n]! + dt * (eases[n].map { $0 == 0 ? n.grows : -$0 / 8 } ?? n.grows)) }
        if let hide { if afraid && wish != hide { begin(hide, &who) }; if !afraid && wish == hide && fear < 0.35 { begin(choose(), &who) } }
        if doing == nil { if !who.going { doing = wish; age = 0; left = time; told.append((wish!, .doing)) } } else { age += dt; left -= dt; if left <= 0 && !(hide != nil && afraid) { begin(choose(), &who) } }
        return doing
    }
}
