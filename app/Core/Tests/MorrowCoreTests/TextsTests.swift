// What is written while one plays is one line or none (WORDS.md), and whoever can't see it hears all of it. And the hand that shows what one can do with an egg.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct Texts {
    private let now: Second = 1_800_000_000, p = Pages.words
    private func scene(_ who: String, _ set: (inout MorrowCore.Seen) -> Void = { _ in }) -> Encounter { let l = StandIn(now: now, as: who); var q = l.seen; set(&q); var s = Encounter(World(wind), q); s.grow(by: l); for _ in 0..<30 { s.step(1 / 60) }; return s }

    /// On an ordinary day there is only its name, whatever it does and however it feels.
    @Test func onlyItsName() {
        for a in Words.all.doing.keys.sorted() { for f in ["State_Hunger", "State_Sulking"] { let s = scene("known") { $0.beings[0].activity = a.isEmpty ? nil : MorrowCore.Activity(id: 3, action: a, doer: 1, began: now, ends: now + 99); $0.beings[0].states = [f: 0.9] }; #expect(s.line.name == "Pip" && s.line.says.isEmpty && s.line.small.isEmpty && s.line.after.isEmpty && s.line.spoken.hasPrefix("Pip ") && s.line.spoken.hasSuffix("."), "\(s.line)") } }
        let no = scene("hatched"); #expect(no.line.isEmpty && no.line.spoken.hasPrefix("Somebody "))
    }
    /// If something is wrong there is one line, eight words at most, and what helps is spoken. It is about the same illness as the third button.
    @Test func oneLineIfSomethingIsWrong() {
        for (sign, gift) in [("Listless", Gift.broth), ("Shivering", .warmth), ("Limping", .dressing), ("Queasy", .medicine), ("Sneezing", .medicine), ("Cowering", .blanket)] {
            let s = scene("known") { $0.beings[0].signs = ["WarningSign_" + sign] }, l = s.line; #expect(l.says.hasPrefix("Pip ") && l.name.isEmpty && l.small.isEmpty && l.says.split(separator: " ").count <= 8 && l.spoken.hasPrefix(l.says + ".") && l.spoken.count > l.says.count + 8, "\(l)"); #expect(s.buttons().contains { $0.what == .help(gift) })
        }
        for a in ["Listless", "Shivering", "Limping", "Queasy", "Sneezing", "Cowering"] { for b in ["Listless", "Shivering", "Limping", "Queasy", "Sneezing", "Cowering"] where a != b {
            let both = scene("known") { $0.beings[0].signs = ["WarningSign_" + a, "WarningSign_" + b] }, w = Words.first.first { both.seen.beings[0].signs.contains($0) }!, alone = scene("known") { $0.beings[0].signs = [w] }; #expect(both.line == alone.line && both.buttons().last == alone.buttons().last, "\(a) \(b)")
        } }
    }
    /// Each thing that somebody can be seen doing has words, or VoiceOver would say that it stands there. Our own words for the country aren't done by it.
    @Test func everythingIsSpoken() {
        let ours = Set(Country.all.map { $0.word.act.rawValue }).union(["Action_OpenDoor", "Action_ShutDoor", "Action_WarmEgg", "Action_TapEgg", "Action_TouchSounds", "Action_TouchFalls", "Action_TouchFlees"]).union(Touched.allCases.map { Act.tap($0).rawValue }), shown = Set(MorrowBeasts.Activity.looks.keys); #expect(shown.count > 30); #expect(shown.subtracting(ours).subtracting(Words.all.doing.keys).isEmpty, "\(shown.subtracting(ours).subtracting(Words.all.doing.keys).sorted())")
    }
    /// What nobody can have: life says why, and that is spoken.
    @Test func whyNot() {
        func said(_ why: [String]) -> String { scene("known") { var a = Answered(id: Request.act(.feed, other: 1, at: now).id, kind: .act, act: .feed, other: 1, at: now); a.end = .declined; a.why = why; $0.answers = [a]; $0.outcomes = [Outcome(id: 4, action: "Action_Feed", other: 1, at: now, end: .declined)] }.line.spoken }
        #expect(said(["State_Energy"]) == "Pip isn\u{2019}t hungry." && said([]) == "Pip turns its head away." && said(["Nobody_Knows"]) == said([]))
    }
    /// Everything that stands in the sky while one plays, as WORDS.md has it: one line, no second one, and always something to hear.
    @Test func theTextsThemselves() {
        for k in ["egg.cracked", "egg.looks", "egg.opens", "egg.out", "name.done", "old.evening"] { #expect(p[k].count == 2 && p[k][0].isEmpty && !p[k][1].isEmpty, "\(k)") }
        for k in ["name.hint", "name.while", "egg.found", "next", "settings.wordsStay", "who.grown", "days.end", "family.line", "family.before", "elsewhere.line"] { #expect(!p.has(k), "\(k)") }
    }

    /// Nobody touches the egg: after twelve seconds a hand comes, taps twice, and goes. Life and the egg know nothing of it.
    @Test func aHandShowsHow() {
        var s = scene("egg"), came: Double?, gone: Double?, times = 0, up = true; let before = s.chapter
        for i in 0..<(18 * 60) { s.step(1 / 60); let t = 0.5 + Double(i + 1) / 60; if let h = s.shown { if came == nil { came = t; #expect(h.come < 0.05) }; if h.knock > 0.8, up { times += 1; up = false }; if h.knock < 0.1 { up = true }; #expect(h.x > 0.3 && h.x < 0.7 && h.y > 0.4 && h.y < 0.85) } else if came != nil, gone == nil { gone = t } }
        #expect(abs(came! - 12) < 0.2 && times == 2 && abs(gone! - came! - 3) < 0.1, "\(came!) \(times) \(gone!)"); #expect(s.chapter == before && s.asks(now: now).isEmpty)
        // Again after a while, and never while a finger is down. For anybody who has hatched it doesn't come.
        var again = false; for _ in 0..<(20 * 60) { s.step(1 / 60); again = again || s.shown != nil }; #expect(again); s.point(0.5, 0.5); s.step(1 / 60); #expect(s.shown == nil)
        for w in ["known", "gone", "starving", "evening"] { var s = scene(w); for _ in 0..<(30 * 20) { s.step(1 / 20); #expect(s.shown == nil, "\(w)") } }
    }
    /// At its name it hops, and that is over soon. A picture for the pages isn't taken in the middle of it.
    @Test func itHopsAtItsName() {
        func high(_ named: Bool) -> (most: Double, late: Double) { var s = scene("known") { $0.beings[0].activity = nil }; for _ in 0..<300 { s.step(1 / 60) }; if named { s.isNamed() }; var l: [Double] = []; for _ in 0..<420 { s.step(1 / 60); let f = s.figure!; l.append(f.back.y - f.at.y) }; func far(_ a: ArraySlice<Double>) -> Double { a.max()! - a.min()! }; return (far(l[0..<150]), far(l[300..<420])) }
        let hops = high(true), not = high(false); #expect(hops.most > not.most + 0.1 && hops.most > max(hops.late, not.late) + 0.1, "\(hops) \(not)") // later it may shift its weight or sit down, as whoever lives does, but that is no such hop any more
    }
}
