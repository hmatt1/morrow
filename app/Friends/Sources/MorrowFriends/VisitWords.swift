// What is said on a visit, and which words there are to touch. The texts are in Resources/visit.json. In the sky stand both names; something is only written
// where nobody can see it: a question, or what is the matter with the phones. All the rest is spoken by VoiceOver (app/WORDS.md).
import Foundation

public struct VisitWords: Sendable {
    let all: [String: [String]]
    public static let standard: VisitWords = {
        let file = Bundle.module.url(forResource: "visit", withExtension: "json")!
        return VisitWords(all: try! JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: file)))
    }()
    public func one(_ key: String) -> String { all[key]?.first ?? "" }
    /// For VoiceOver.
    public func aloud(_ key: String) -> String { all[key]?.last ?? "" }

    /// What stands in the sky, or nothing, and what is spoken.
    public struct Line: Sendable, Equatable { public let key: String, says: String, aloud: String }
    public func line(_ key: String, name: String?, guest: String?) -> Line {
        func put(_ text: String) -> String { text.replacingOccurrences(of: "{guest}", with: Self.short(guest) ?? one("somebody")).replacingOccurrences(of: "{name}", with: name ?? one("somebody")) }
        return Line(key: key, says: put(all[key]?.first ?? ""), aloud: put(all[key]?.last ?? ""))
    }
    /// A friend's pet can be called anything, and the sky is only so wide. What is put in for somebody can't bring braces of its own.
    private static func short(_ name: String?) -> String? { name.map { let n = $0.filter { $0 != "{" && $0 != "}" && !$0.isNewline }; return n.count > 18 ? n.prefix(17) + "\u{2026}" : n } }

    /// Who stands in the sky as long as nothing else has to: ours, and the guest while they are here.
    public static func names(_ h: Hosting, name: String?) -> String { [name, h.part == .here ? short(h.guest?.name) : nil].compactMap { $0 }.joined(separator: ", ") }

    /// What there is to be said about it now.
    public static func key(_ h: Hosting) -> String {
        switch h.part {
        case .calling: return h.isNotAllowed ? "calling.forbidden" : h.isLongGone ? "calling.long" : "calling"
        case .signs: return h.found.contains { $0.isTouched } ? "signs.ours" : h.found.contains { $0.hasTouched } ? "signs.theirs" : h.found.count > 1 ? "signs.many" : "signs"
        case .coming: return "coming"
        case .over(let why):
            switch why {
            case .parted: return "over.parted"
            case .lost: return h.isOwed ? "over.owed" : "over.lost"
            case .nobody: return "over.nobody"
            case .friendsIsOlder: return "over.friendsIsOlder"
            case .oursIsOlder: return "over.oursIsOlder"
            case .disturbed: return "over.disturbed"
            }
        case .here: break
        }
        if h.isAway { return "away" }
        if let doing = h.doing { let action = doing.begun.wish.action; return standard.all[action] == nil ? "other" : action }
        switch h.moment?.what {
        case .arrives: return "arrives"
        case .isBack: return "back"
        case .declines(let isOurs): return isOurs ? "declines.ours" : "declines.theirs"
        case .won(let isOurs): return isOurs ? "won.ours" : "won.theirs"
        case .nothingComesOfIt: return "nothing"
        case nil: break
        }
        // After a no there is only straw.
        if h.nest == .none || h.isRefused && [.begun, .theirs].contains(h.nest) { return ["here.a", "here.b", "here.c"][(h.visitKey.flatMap { h.home.visit($0) }?.events.count ?? 0) % 3] }
        return h.nest == .full && h.asks ? "nest.begun" : "nest." + h.nest.rawValue
    }
    public func line(_ h: Hosting, name: String?) -> Line { line(Self.key(h), name: name, guest: h.guest?.name) }
}

/// A button at the lower edge that belongs to the visit. Yes can be said with a finger on the nest as well.
public enum VisitWord: String, Sendable, CaseIterable {
    case nest, off, settings, stop, goodbye
    public static func all(_ h: Hosting) -> [VisitWord] {
        switch h.part {
        case .calling: h.isNotAllowed ? [.settings, .stop] : [.stop]
        case .signs, .coming: [.stop]
        case .here: h.asks ? [.nest, .off] : h.waits ? [.off, .goodbye] : [.goodbye]
        case .over: []
        }
    }
    public var says: String { VisitWords.standard.one("word." + rawValue) }
    public var aloud: String { VisitWords.standard.aloud("word." + rawValue) }
}
