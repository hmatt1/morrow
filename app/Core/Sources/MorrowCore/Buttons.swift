// The few buttons at the lower edge: which there are now, and whether each can be used. Nothing is guessed here. Life says beforehand what would come of an
// act and which illness it helps against (`Being.offers`); this only puts three of those before somebody. How they look is in Morrow/Buttons.swift.
import Foundation

public struct Push: Sendable, Hashable, Identifiable {
    /// help: in place of Play as long as something is wrong. word: only a word, such as an answer.
    public enum What: Sendable, Hashable { case call, feed, play, help(Gift), word(Word) }
    /// It can be used. What belongs to it is out there in the world now. Or nothing would come of it now, and whoever is asked shows that themselves.
    public enum State: Sendable { case there, out, no }
    public let what: What
    public var state = State.there
    /// What falls into the grass: what life would let them eat.
    public var food = Gift.fruit
    public init(_ w: What, _ s: State = .there, food: Gift = .fruit) { what = w; state = s; self.food = food }
    public var id: What { what }
    public var isHelp: Bool { if case .help = what { true } else { false } }
    /// What stands on it, and what VoiceOver says for it.
    public func says(in country: String) -> String { switch what { case .call: Words.all.word(.call, in: country); case .feed: Words.all.button("feed").says; case .play: Words.all.button("play").says; case .help(let g): Words.all.word(.gift(g), in: country); case .word(let w): Words.all.word(w, in: country) } }
    public func aloud(in country: String) -> String { switch what { case .call: Words.all.aloud(.call, in: country); case .feed: Words.all.button("feed").aloud; case .play: Words.all.button("play").aloud; case .help(let g): Words.all.aloud(.gift(g), in: country); case .word(let w): Words.all.aloud(w, in: country) } }
}

extension Encounter {
    /// all: every word there is instead, for whoever can't or doesn't want to use gestures.
    public func buttons(all: Bool = false) -> [Push] {
        if all { return offers(all: true).flatMap { w in w == .give ? hand.map { Push(.word(.gift($0))) } : [Push(.word(w))] } }
        switch chapter {
        case .egg, .ripe, .hatching, .empty, .evening: return [] // an egg says by itself what one can do with it, and whoever sleeps for the last time is only to be stroked
        case .there: return [Push(.word(.nameIt))]
        case .gone: return [Push(.word(.days)), Push(.word(.leave))]
        case .living, .old: break
        }
        // As life has it. Here somebody may still be seen turning away from what is over for life.
        guard let me = who, let b = seen.beings.first(where: { $0.id == me.id }) else { return [] }
        return Push.three(b, falling: feeding) + (b.name == nil ? [Push(.word(.nameIt))] : [])
    }
}

extension Push {
    /// What helps, the gravest first, as in `Words.first`, and with what act.
    private static let helps: [(sign: String, gift: Gift)] = [("WarningSign_Listless", .broth), ("WarningSign_Limping", .dressing), ("WarningSign_Shivering", .warmth), ("WarningSign_Queasy", .medicine), ("WarningSign_Sneezing", .medicine), ("WarningSign_Cowering", .blanket)]
    /// falling: something to eat is on its way to them.
    static func three(_ b: Being, falling: Bool = false) -> [Push] {
        let ours = b.activity.flatMap { $0.doer == Seen.caretaker ? $0.action : nil }, sleeps = b.activity?.action == "Action_Sleep", knows = !b.offers.isEmpty
        func can(_ g: Gift) -> Bool { knows ? b.offer(g.given.act, thing: g.given.kind).map { $0.end == nil } ?? false : true }
        let food = [Gift.fruit, .cheese].first(where: can), feeds = falling || ours == Act.feed.rawValue, calls = knows ? b.offer(.call)?.makesSense ?? false : true
        var l = [Push(.call, sleeps || !calls ? .no : .there), Push(.feed, feeds ? .out : sleeps || food == nil ? .no : .there, food: food ?? .fruit)]
        // What goes on is still there to be seen, also when life has nothing more to offer of it.
        if let g = helps.first(where: { $0.gift.given.act.rawValue == ours })?.gift { return l + [Push(.help(g), .out)] }
        if let g = helps.first(where: { h in b.signs.contains(h.sign) && (knows ? b.offer(h.gift.given.act, thing: h.gift.given.kind).map { $0.makesSense && !$0.relieves.isEmpty } ?? false : true) })?.gift { return l + [Push(.help(g))] }
        l.append(Push(.play, ours == Act.playCatch.rawValue ? .out : sleeps || !can(.ball) ? .no : .there)); return l
    }
}

extension Words {
    /// A button that is no word of its own.
    func button(_ k: String) -> (says: String, aloud: String) { (words[k] ?? "?", aloud[k] ?? "?") }
}

/// Two notes on a small whistle: for a call from us. Played over whatever the country sounds of.
struct WhistleSound: Sendable {
    private let rate: Double
    private var seen = -1, age = 9.0, phase = 0.0, low = 0.0, dice: UInt64 = 0x51ed_2701_93ab_c04d
    init(rate: Double) { self.rate = rate }
    /// count: how often it has been blown.
    mutating func render(_ l: UnsafeMutablePointer<Float>, _ r: UnsafeMutablePointer<Float>, _ n: Int, _ count: Int, loud: Double) {
        if seen < 0 { seen = count }; if seen != count { seen = count; age = 0; phase = 0 }; guard age < 0.5, loud > 0 else { return }; let dt = 1 / rate, soft = min(1, 2 * .pi * 2600 / rate)
        for i in 0..<n where age < 0.5 {
            let second = age >= 0.17, a = second ? age - 0.17 : age, long = second ? 0.3 : 0.12, u = a / long, f = min(rate * 0.42, second ? 2050 + 420 * sin(.pi * min(1, u * 1.1)) + 26 * sin(a * 210) : 1720 + 200 * u)
            dice ^= dice << 13; dice ^= dice >> 7; dice ^= dice << 17; low += ((Double(dice >> 11) / 9_007_199_254_740_992 * 2 - 1) - low) * soft
            let e = u < 1 ? min(1, a / 0.012) * min(1, (long - a) / 0.05) : 0, s = (sin(phase) + 0.12 * sin(2 * phase) + low * 0.22) * e * 0.085 * loud; phase += 2 * .pi * f * dt; if phase > 2 * .pi { phase -= 2 * .pi }; age += dt
            l[i] = min(1, max(-1, l[i] + Float(s))); r[i] = min(1, max(-1, r[i] + Float(s * 0.94)))
        }
    }
}
