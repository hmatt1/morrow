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
        if isApart { return [Push(.call)] } // also if they sleep: one hears then where they are
        switch chapter {
        case .egg, .hatching, .empty, .evening: return [] // an egg says by itself what one can do with it, and whoever sleeps for the last time is only to be stroked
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
    private static let helps: [(sign: String, gift: Gift)] = [("WarningSign_Listless", .broth), ("WarningSign_Limping", .dressing), ("WarningSign_Shivering", .warmth), ("WarningSign_Queasy", .medicine), ("WarningSign_Cowering", .blanket), ("WarningSign_Sneezing", .medicine)]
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
