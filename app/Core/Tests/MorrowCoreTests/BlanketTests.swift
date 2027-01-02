// The blanket, from a finger on it to what comes of that.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct TheBlanket {
    private let now: Second = 1_800_000_000
    private static let wool = "ThingKind_Blanket"
    private static let all = Country.all.map(\.id)
    /// Somebody and their blanket, and a thumb that plays as on glass: by `Hands`, and never past it.
    private struct Play {
        let wool = TheBlanket.wool; var l: StandIn, s: Encounter, h = Hands(), t = 0.0, asked: [Request] = [], felt: [Felt] = []
        init(_ country: String, _ who: String, _ now: Second) { l = StandIn(now: now, as: who); s = Encounter(World(Place.make(country)), l.seen); s.grow(by: l); run(2) }
        var f: Figure { s.figure! }
        mutating func act(_ d: [Deed]) { for d in d { let r = s.act(d, now: l.seen.now); asked += r; for r in r { l.ask(r) } } }
        mutating func run(_ seconds: Double, _ each: (inout Play) -> Void = { _ in }) {
            for _ in 0..<Int((seconds * 60).rounded()) { let was = Int(t); act(h.wait(until: t)); let r = s.asks(now: l.seen.now); asked += r; for r in r { l.ask(r) }; s.step(1 / 60); felt += s.felt(); t += 1 / 60; if Int(t) != was { l.live(until: l.seen.now + 1); s.tell(l.seen) }; each(&self) }
        }
        mutating func down(_ x: Double, _ y: Double) { let u = s.under(x / 393, y / 852, finger: 26 / 852); s.point(x / 393, y / 852); act(h.down(.init(1, x, y), at: t, under: u)) }
        mutating func move(_ x: Double, _ y: Double) { s.point(x / 393, y / 852); act(h.moved(.init(1, x, y), at: t)) }
        mutating func up() { act(h.up(1, at: t, height: 852)); s.pointsNowhere() }
        /// Where a finger finds it now, in points: nil if it isn't in the picture, or something is before it. Of what somebody has on, somewhere in its middle.
        var there: (x: Double, y: Double)? {
            func finds(_ q: (x: Double, y: Double)) -> Bool { q.x > 0.04 && q.x < 0.96 && q.y > 0.08 && q.y < 0.96 && s.under(q.x, q.y, finger: 26 / 852) == .thing(3) }
            if let q = s.sees(wool), finds(q) { return (q.x * 393, q.y * 852) }; guard let c = s.lying(3)?.cloth else { return nil }
var best: (x: Double, y: Double)?, least = 9.0
            for q in c.corners { let w = s.world.follow.seen(V3(Double(q.x), Double(q.y), Double(q.z))), off = hypot(w.x - 0.5, w.y - 0.6); if off < least, finds((w.x, w.y)) { least = off; best = (w.x * 393, w.y * 852) } }; return best
        }
        /// Turns the camera, as a finger on the land does, until it is there: how many points that finger had to go, to the left and then to the right.
        mutating func finds() -> Int? { let was = (l, s, h, t); for way in [-1.0, 1] { for k in 0..<20 { if there != nil { return k * 20 }; act([.look(20 * way, 0)]); run(0.35) }; (l, s, h, t) = was }; return nil }
        mutating func takes() -> Bool { guard let p = there else { return false }; down(p.x, p.y); last = p; run(0.25); return s.held?.id == 3 }
        var last = (x: 0.0, y: 0.0)
        mutating func goes(_ x: Double, _ y: Double, _ seconds: Double = 0.8) { drag(last, (x, y), seconds); last = (x, y) }
        func on(_ w: Touched) -> (x: Double, y: Double) { let p = s.sees(w) ?? (0.5, 0.6); return (p.x * 393, p.y * 852) }
        /// Over their back, and it is let go of there.
        mutating func lays() { let b = on(.back), c = on(.cheek); goes((b.x + c.x) / 2, b.y - 78, 1); run(0.5); up(); run(3) }
        func isOn() -> Bool { f.wears == 3 }
        mutating func drag(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), _ seconds: Double) { let n = max(1, Int(seconds * 60)); for i in 1...n { let k = Double(i) / Double(n); move(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k); run(1 / 60) } }
    }
    private static let everybody = ["known", "umber", "hatched"]
    private static func said(_ l: [Request]) -> [String] { l.map { $0.act?.rawValue ?? $0.kind.rawValue } }

    /// All of it, by a finger, wherever they live: it is there as soon as one turns a little, comes up, lies round them, stays when it is only tapped, comes off after the finger, and lies there. Life
    /// hears each of it once, and when it is so.
    @Test(arguments: all) func allOfIt(_ country: String) throws {
        for who in Self.everybody {
            let n = Comment(rawValue: "\(country) \(who)"); var p = Play(country, who, now); let far = p.finds(), has = p.takes(); #expect(far ?? 999 <= 160, n); #expect(has, n); #expect(p.felt.contains(.met(Tone.blanketTake.way.feel!)) && Self.said(p.asked) == ["lifts"] && p.asked[0].which == 3, n)
            p.asked = []; p.lays(); #expect(p.isOn() && Self.said(p.asked) == ["Action_WrapUp"] && p.asked.first?.which == 3, "\(n): \(Self.said(p.asked))"); p.run(6); #expect(p.isOn(), n)
            p.asked = []; p.felt = []; let q = try #require(p.there, n); p.down(q.x, q.y); p.run(0.1); p.up(); p.run(1); #expect(p.isOn() && p.asked.count == 1 && Self.said(p.asked)[0].hasPrefix("Action_Tap") && (p.felt.contains(.touched) || p.felt.contains(.knocked) /* a horn can be before it */), "\(n): a tap is for them, and not for what they have on: \(Self.said(p.asked))")
            p.asked = []; let again = p.takes(); #expect(again && p.asked.isEmpty, "\(n): \(again) \(Self.said(p.asked))"); let a = p.last, away = a.x < 196 ? 360.0 : 33; p.goes(away, 560, 1); p.run(0.6); p.goes(away, 700, 0.5); p.run(0.5); #expect(!p.isOn() && Self.said(p.asked) == ["lifts"] && p.asked.first?.other == 1, "\(n): \(Self.said(p.asked))")
            p.asked = []; p.goes(away, 640, 0.3); p.up(); p.run(4); #expect(p.s.lying(3)?.cloth != nil && p.asked.count == 1, "\(n): \(Self.said(p.asked))"); if !p.isOn() { #expect(Self.said(p.asked) == ["lays"], n) }
        }
    }
    /// It hangs on its bough in Wind country. Taken down, and held up there again, it hangs there again.
    @Test func itsBough() throws {
        var p = Play("wind", "known", now); #expect(p.s.lying(3) == nil && p.s.world.place.line != nil); _ = p.finds(); let has = p.takes(); #expect(has); let was = p.s.held!.at; p.goes(200, 500); p.run(0.4); #expect(p.s.lying(3) != nil && length(p.s.held!.at - was) > 0.3)
        let l = p.s.world.place.line!, q = p.s.world.follow.seen((l.0 + l.1) / 2); p.goes(q.x * 393, q.y * 852 + 20); p.run(0.6); p.asked = []; p.up(); p.run(2)
#expect(p.s.lying(3) == nil && Self.said(p.asked) == ["lays"] && p.asked.first?.place == "PlaceKind_Den", "\(Self.said(p.asked))")
    }
    /// It has it in its mouth, because it brings it. A finger has the other end then; life hears that it is taken from them, and either of the two lets go in the end.
    @Test func outOfItsMouth() throws {
        var p = Play("marsh", "known", now); var l = p.l.seen; l.beings[0].activity = .init(id: 41, action: "Action_BringForComfort", doer: 1, thing: 3, began: l.now, ends: l.now + 99); l.things[1].heldBy = 1; p.s.tell(l); var has = false
        for _ in 0..<(60 * 20) where !has { p.s.step(1 / 60); has = p.s.lying(3)?.held == true }; #expect(has); p.s.tell(l); guard p.there != nil || p.finds() != nil else { Issue.record("one doesn't see it"); return }; let q = p.there!; p.asked = []; p.down(q.x, q.y); p.last = q
        #expect(Self.said(p.asked) == ["lifts"] && p.asked[0].other == 1 && p.s.held?.id == 3); p.l = StandIn(now: now, as: "known"); let a = q.x < 196 ? 360.0 : 33; for _ in 0..<12 where p.s.held != nil { p.goes(a, q.y - 60, 0.6); p.goes(a, q.y + 30, 0.6) }; p.up(); p.run(4); #expect(p.s.lying(3)!.finger == nil && Self.said(p.asked).last != "lifts")
    }
    /// Somebody lively goes after the end that drags, gets hold of it and pulls, and one feels that. Life isn't told anything new by it until it lies there.
    @Test func itTugs() {
        var p = Play("tide", "known", now); _ = p.finds(); let has = p.takes(); #expect(has); var held = false, tugged = false; p.asked = []
        for i in 0..<30 where p.s.held != nil { let f = p.on(.foot); p.goes(held && i % 2 == 0 ? 370 : 196 + 110 * sin(Double(i) * 0.65), f.y - (held ? 130 : 38), 0.5); held = held || p.s.lying(3)!.held; tugged = tugged || p.felt.contains { if case .tugged = $0 { true } else { false } } }
        #expect(held && tugged); #expect(p.asked.allSatisfy { $0.kind == .lays }); p.up(); p.run(4); #expect(p.asked.count == 1, "\(Self.said(p.asked))")
    }
    /// An apple is lifted in the same way. At its mouth it is being fed, by the apple that was lifted; anywhere else it lies there.
    @Test func anApple() throws {
        for feeds in [true, false] {
            var p = Play("wind", "known", now); p.l.adds(Thing(id: 50, kind: "ThingKind_Apple", place: p.l.seen.beings[0].place)); p.s.tell(p.l.seen); p.run(1); let a = try #require(p.s.sees("ThingKind_Apple")); #expect(p.s.under(a.x, a.y, finger: 26 / 852) == .thing(50))
            p.last = (a.x * 393, a.y * 852); p.down(p.last.x, p.last.y); p.run(0.2); #expect(p.s.held?.id == 50); p.asked = p.asked.filter { $0.kind != .lifts }; if feeds { for _ in 0..<16 { let n = p.on(.nose); p.goes(n.x, n.y + 30, 0.4) }; #expect(p.asked.contains { $0.act == .feed && $0.which == 50 }, "\(Self.said(p.asked))") } else { p.goes(330, 620); p.up(); p.run(3); #expect(Self.said(p.asked) == ["lays"], "\(Self.said(p.asked))") }
        }
    }
    /// Without a finger: a word lays it round them, and another takes it off. Each is there when it can be done.
    @Test func byWords() {
        var p = Play("snow", "known", now); func words() -> [Word] { p.s.buttons(all: true).compactMap { if case .word(let w) = $0.what { w } else { nil } } }; #expect(words().contains(.gift(.blanket)) && !words().contains(.unwrap))
        p.act([Word.gift(.blanket).deed()!]); p.run(8); #expect(p.isOn() && words().contains(.unwrap) && !words().contains(.gift(.blanket))); p.asked = []; p.act([Word.unwrap.deed()!]); #expect(Self.said(p.asked) == ["lays"]); p.run(5); #expect(!p.isOn() && p.s.lying(3) != nil && !words().contains(.unwrap))
    }
}
