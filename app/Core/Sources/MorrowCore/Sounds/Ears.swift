// Decides what is heard when something happens: which take, how high and how bright this time, and from where. That is the game's side of it; Mixer.swift plays it. None of it changes anything in the game.
import Foundation

/// What the game says to the loudspeaker.
public typealias Hearing = Cued

struct Ears: Sendable {
    private(set) var cued = Cued()
    private var t = 0.0, chance = Chance(53), bags = [[Int]](repeating: [], count: Tone.allCases.count), before = [Int](repeating: -1, count: Tone.allCases.count), last = [Double](repeating: -99, count: Tone.allCases.count), soon: [(at: Double, what: Tone, ping: Ping, felt: Bool)] = []
    /// Since when this take of the ball that rolls is heard, and for how long it may.
    private var rolled = -99.0, rollsFor = 0.0
    /// How often a finger had come down when that was last looked at; whether the next one is only for the eyes; and which of what can be eaten is still in the air, and which has come down.
    var taps = 0, hushed = false, aloft: Int?, fallen: Int?
    /// How long the finger has stroked along since it turned round, where it was then, which way it goes, and whether that was heard. Where a finger has touched the sand, and since when. Since when somebody knocks at a wall.
    var stroke = (far: 0.0, at: SIMD2<Double>.zero, way: SIMD2<Double>.zero, since: -9.0, heard: false), print: (at: V3, t: Double)?, knocked = -9.0
    /// What somebody had on, and which things there were, when that was last looked at; how much of a nest there was; whether cloth in a hand has been heard; how often a brush has gone over them; and how often a canyon has spoken.
    var wears: Int?, known: Set<Int>?, nest = 0.0, drawn = false, strokes = 0, said = -1
    /// When somebody did something last, until when somebody speaks, since when it is asleep, and when it may be heard to breathe again. When it last rained, and was hot.
    private(set) var busy = -99.0, talks = -99.0; var slept: Double?, breathes = 0.0, wet = -1e9, hot = -1e9
    /// When something of the country may be heard next, where, and what it was the last time it was its turn.
    private var trod = -9.0, due: Double?, place = "", latest = -1
    var now: Double { t }

    /// Every take has its turn before one comes again, and never the same twice.
    private mutating func draw(_ s: Tone) -> Int {
        let k = s.rawValue, n = s.way.takes; if n == 1 { return 0 }
        if bags[k].isEmpty { var l = Array(0..<n); for i in stride(from: n - 1, to: 0, by: -1) { l.swapAt(i, min(i, Int(chance.next() * Double(i + 1)))) }; if l.last == before[k] { l.swapAt(0, n - 1) }; bags[k] = l }
        before[k] = bags[k].removeLast(); return before[k]
    }
    /// take: that one and no other. rib: which of them. fast: how much higher than it is written, for a small body. gap: not if it was heard less than that ago. after: in so many seconds, unless `hold` says no.
    @discardableResult mutating func play(_ s: Tone, _ loud: Double = 1, take: Int? = nil, rib: Int? = nil, fast: Double = 1, side: Double = 0, dull: ClosedRange<Double>? = nil, gap: Double = 0, after: Double = 0, over: Bool = false, seat: Tone.Seat? = nil, felt: Bool = false) -> Bool {
        guard loud > 0.001, t + after - last[s.rawValue] >= gap else { return false }; last[s.rawValue] = t + after; let w = s.way, k = take ?? draw(s), d = dull ?? w.dull
        let p = Ping(take: rib.map { Tone.count + $0 * 3 + k } ?? s.first + k, loud: Float(loud * w.loud), fast: Float(fast * mix(w.fast.lowerBound, w.fast.upperBound, chance.next())), dull: Float(mix(d.lowerBound, d.upperBound, chance.next())), side: Float(side), over: over, seat: seat)
        if w.seat == .voice { talks = max(talks, t + after + (s == .sleep ? 1.6 : s == .far || s == .pet ? 1.2 : 0.8)) }; if after > 0 { soon.append((t + after, s, p, felt)) } else { cued.add(p) }; return true
    }
    /// That, in so many seconds.
    mutating func later(_ s: Tone, _ p: Ping, _ after: Double) { soon.append((t + after, s, p, false)) }
    /// A foot. However many come down together, one hears one.
    mutating func treads(_ s: Tone, _ loud: Double, fast: Double, side: Double, dull: ClosedRange<Double>) { guard t - trod > 0.085 else { return }; trod = t; play(s, loud, fast: fast, side: side, dull: dull) }
    /// What was to come doesn't.
    mutating func hold(_ s: Tone) { if soon.contains(where: { $0.what == s }) { soon.removeAll { $0.what == s }; last[s.rawValue] = -99 } }
    /// Whatever has that seat goes.
    mutating func leave(_ s: Tone.Seat) { var p = Ping(take: -1); p.seat = s; cued.add(p) }
    /// Another country: the loudspeaker counts on from what it has heard, and what still sounds of the old one goes. Something of the new one is soon heard.
    mutating func goesOn(after h: Hearing, in id: String) { cued = h; cued.rolls = 0; for s in [Tone.Seat.country, .burst, .shell, .contact, .foot, .voice] { leave(s) }; place = id; latest = -1; due = t + chance.next(1.8, 3.5) }
    /// What a hand is to feel now comes back.
    mutating func step(_ dt: Double) -> [Impact] { t += dt; if soon.isEmpty { return [] }; var l: [Impact] = []; for o in soon where o.at <= t { cued.add(o.ping); if o.felt, let i = o.what.way.feel { l.append(i) } }; soon.removeAll { $0.at <= t }; return l }
    /// Somebody says it in their own voice. Who was recorded twice says it in two ways.
    mutating func say(_ s: Tone, _ o: Throats, loud: Double = 1, side: Double, gap: Double, after: Double = 0, over: Bool = false) {
        let two = s.way.takes > Throats.all.count; if two, o.which == 0 { if bags[s.rawValue].isEmpty { bags[s.rawValue] = [0, 1] }; play(s, loud, take: bags[s.rawValue].removeLast(), fast: o.fast, side: side, gap: gap, after: after, over: over) } else { play(s, loud, take: o.which + (two ? 1 : 0), fast: o.fast, side: side, gap: gap, after: after, over: over) }
    }

    // The country.

    /// Somebody does something: for a while the country says nothing.
    mutating func isBusy() { busy = t }
    /// Somebody looks at it anew.
    mutating func anew() { due = nil }
    /// Something of it was heard just now: then it isn't its turn again for a while. by: a sign, which comes so often that it would never be its turn.
    mutating func signed(by sign: Bool = false) { due = sign ? max(due ?? 0, t + chance.next(7, 11)) : t + chance.next(16, 28) }
    /// Whether it is its turn, and what then: nothing at all now and then. Whether that is there at all isn't asked before, and nobody draws again if it isn't.
    mutating func turn(_ id: String, night: Bool) -> Int? {
        if id != place { place = id; due = nil; latest = -1 }; guard let d = due else { due = t + chance.next(9, 17); return nil }; guard t >= d else { return nil }; signed()
        let c = chance.next(), before = latest; latest = -1; let by = night ? [0.2, 0.45, 0.65] : [0.35, 0.65, 0.85]; guard let k = by.firstIndex(where: { c < $0 }), t - busy > 6, t > talks + 1.2, let i = Detail.all.firstIndex(where: { $0.country == id && $0.place == k + (night ? 3 : 0) }), i != before else { return nil }; return i
    }
    mutating func heard(_ i: Int, at side: Double?) {
        latest = i; let d = Detail.all[i]
        var p = Ping(take: Tone.detail.first + i, loud: 1, fast: Float(mix(d.fast.lowerBound, d.fast.upperBound, chance.next())), dull: Float(mix(d.dull.lowerBound, d.dull.upperBound, chance.next())), side: Float(side.map { clamp($0, -d.side, d.side) } ?? chance.next(-d.side, d.side))); p.seat = .country; cued.add(p)
    }

    /// A ball on the ground, and how fast it goes. Nil: it flies, lies still, or somebody has it. No take of it ever begins anew: another one comes, as long as it goes on.
    mutating func rolls(_ v: Double?, side: Double) {
        guard let v, v > (cued.rolls > 0 ? 0.12 : 0.3) else { if cued.rolls > 0 { cued.rolls = 0; rolled = -99 }; return }; cued.rolls = Float(min(1, v / 2.5)); let fast = 0.8 + 0.32 * min(1, v / 3)
        if t - rolled > rollsFor { rolled = t; rollsFor = 0.92 / fast; play(.roll, fast: fast, side: side) }
    }
}
