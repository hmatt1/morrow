// Decides what is heard when something happens: which take, how high and how bright this time, and from where. That is the game's side of it; Mixer.swift plays it. None of it changes anything in the game.
import Foundation

/// What the game says to the loudspeaker.
public typealias Hearing = Cued

struct Ears: Sendable {
    private(set) var cued = Cued()
    private var t = 0.0, chance = Chance(53), bags = [[Int]](repeating: [], count: Tone.allCases.count), before = [Int](repeating: -1, count: Tone.allCases.count), last = [Double](repeating: -99, count: Tone.allCases.count), soon: [(at: Double, what: Tone, ping: Ping)] = []
    /// Since when this take of the ball that rolls is heard, and for how long it may.
    private var rolled = -99.0, rollsFor = 0.0
    /// How often a finger had come down when that was last looked at; whether the next one is only for the eyes; and which of what can be eaten is still in the air, and which has come down.
    var taps = 0, hushed = false, aloft: Int?, fallen: Int?

    /// Every take has its turn before one comes again, and never the same twice.
    private mutating func draw(_ s: Tone) -> Int {
        let k = s.rawValue, n = s.way.takes; if n == 1 { return 0 }
        if bags[k].isEmpty { var l = Array(0..<n); for i in stride(from: n - 1, to: 0, by: -1) { l.swapAt(i, min(i, Int(chance.next() * Double(i + 1)))) }; if l.last == before[k] { l.swapAt(0, n - 1) }; bags[k] = l }
        before[k] = bags[k].removeLast(); return before[k]
    }
    /// take: that one and no other. rib: which of them. fast: how much higher than it is written, for a small body. gap: not if it was heard less than that ago. after: in so many seconds, unless `hold` says no.
    @discardableResult mutating func play(_ s: Tone, _ loud: Double = 1, take: Int? = nil, rib: Int? = nil, fast: Double = 1, side: Double = 0, gap: Double = 0, after: Double = 0, over: Bool = false) -> Bool {
        guard loud > 0.001, t + after - last[s.rawValue] >= gap else { return false }; last[s.rawValue] = t + after; let w = s.way, k = take ?? draw(s)
        let p = Ping(take: rib.map { Tone.count + $0 * 3 + k } ?? s.first + k, loud: Float(loud * w.loud), fast: Float(fast * mix(w.fast.lowerBound, w.fast.upperBound, chance.next())), dull: Float(mix(w.dull.lowerBound, w.dull.upperBound, chance.next())), side: Float(side), over: over)
        if after > 0 { soon.append((t + after, s, p)) } else { cued.add(p) }; return true
    }
    /// What was to come doesn't.
    mutating func hold(_ s: Tone) { if soon.contains(where: { $0.what == s }) { soon.removeAll { $0.what == s }; last[s.rawValue] = -99 } }
    mutating func step(_ dt: Double) { t += dt; if !soon.isEmpty { for o in soon where o.at <= t { cued.add(o.ping) }; soon.removeAll { $0.at <= t } } }
    /// A ball on the ground, and how fast it goes. Nil: it flies, lies still, or somebody has it. No take of it ever begins anew: another one comes, as long as it goes on.
    mutating func rolls(_ v: Double?, side: Double) {
        guard let v, v > (cued.rolls > 0 ? 0.12 : 0.3) else { if cued.rolls > 0 { cued.rolls = 0; rolled = -99 }; return }; cued.rolls = Float(min(1, v / 2.5)); let fast = 0.8 + 0.32 * min(1, v / 3)
        if t - rolled > rollsFor { rolled = t; rollsFor = 0.92 / fast; play(.roll, fast: fast, side: side) }
    }
}
