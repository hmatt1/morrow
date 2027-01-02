// The buttons at the lower edge (Buttons.swift): which there are, what is in the way, what comes of them, and that nothing lies behind them.
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct Pushes {
    private let now: Second = 1_800_000_000
    private func offer(_ a: Act, _ kind: String? = nil, _ set: (inout Offered) -> Void = { _ in }) -> Offered { var o = Offered(act: a, thing: kind); set(&o); return o }
    private var all: [Offered] { [offer(.call), offer(.feed, "ThingKind_Apple"), offer(.feed, "ThingKind_Cheese"), offer(.playCatch, "ThingKind_Ball")] }
    private func being(_ offers: [Offered], signs: [String] = [], does: (String, EntityID)? = nil) -> Being { var b = StandIn(now: now).seen.beings[0]; b.offers = offers; b.signs = signs.map { "WarningSign_" + $0 }; b.activity = does.map { Activity(id: 5, action: "Action_" + $0.0, doer: $0.1, other: 1, began: now, ends: now + 60) }; return b }
    private func states(_ b: Being, falling: Bool = false) -> [Push.State] { Push.three(b, falling: falling).map(\.state) }

    @Test func threeAndWhatLifeSaysOfThem() {
        #expect(Push.three(being(all)) == [Push(.call), Push(.feed), Push(.play)]); #expect(states(being([])) == [.there, .there, .there]) // whoever only stands in offers nothing
        var l = all; l[1].end = .declined; l[1].why = ["Circumstance_SuspectsFood"]; #expect(Push.three(being(l))[1] == Push(.feed, .there, food: .cheese)); l[2].end = .declined; l[2].why = ["State_Energy"]; #expect(states(being(l)) == [.there, .no, .there])
        l = all; l[0].why = ["Action_Sleep"]; #expect(states(being(l)) == [.no, .there, .there]); #expect(states(being(all, does: ("Sleep", 1))) == [.no, .no, .no]); l = all; l[3].end = .failed; #expect(states(being(l)) == [.there, .there, .no]); #expect(states(being([all[0]])) == [.there, .no, .no])
        #expect(states(being(all, does: ("Feed", 0))) == [.there, .out, .there] && states(being(all), falling: true) == [.there, .out, .there] && states(being(all, does: ("PlayCatch", 0))) == [.there, .there, .out]); #expect(states(being(all, does: ("Push", 1))) == [.there, .there, .there]) // plays by itself
    }
    /// What helps is there in place of Play, as long as it would help, and the gravest first.
    @Test func whatHelps() {
        let warm = offer(.holdClose) { $0.relieves = ["Illness_Hypothermia"] }, broth = offer(.spoonFeed) { $0.relieves = ["Illness_Starvation"] }, bottle = offer(.giveMedicine) { $0.relieves = ["Illness_Cold"] }
        func third(_ o: [Offered], _ s: [String], _ d: (String, EntityID)? = nil) -> Push { Push.three(being(all + o, signs: s, does: d))[2] }
        #expect(third([warm], ["Shivering"]) == Push(.help(.warmth)) && third([bottle, warm, broth], ["Sneezing", "Shivering", "Listless"]) == Push(.help(.broth)) && third([bottle], ["Sneezing"]) == Push(.help(.medicine)))
        #expect(third([warm], ["Shivering"], ("HoldClose", 0)) == Push(.help(.warmth), .out)); #expect(third([warm], []).what == .play && third([], ["Fading"]).what == .play); var had = bottle; had.why = ["Ailments"]; #expect(third([had], ["Sneezing"]).what == .play) // it has had some already
        for (w, g) in [("starving", Gift.broth), ("freezing", .warmth)] { let l = StandIn(now: now, as: w); var s = Encounter(World(wind), l.seen); s.grow(by: l); #expect(s.buttons().map(\.what) == [.call, .feed, .help(g)]) }
    }
    @Test func otherMoments() {
        func what(_ w: String) -> [Push.What] { let l = StandIn(now: now, as: w); var s = Encounter(World(wind), l.seen); s.grow(by: l); return s.buttons().map(\.what) }
        #expect(what("egg").isEmpty && what("ripe").isEmpty && what("evening").isEmpty && what("gone") == [.word(.days), .word(.leave)] && what("old") == [.call, .feed, .play] && what("hatched") == [.call, .feed, .play, .word(.nameIt)])
        let l = StandIn(now: now), s = Encounter(World(wind), l.seen), all = s.buttons(all: true); #expect(all.contains(Push(.word(.gift(.fruit)))) && all.contains(Push(.word(.touch))) && !all.contains(Push(.word(.give)))); for p in all + s.buttons() { #expect(!p.says(in: "wind").contains("?") && !p.aloud(in: "wind").contains("?")) }
    }

    private func scene(_ id: String = "wind") -> (StandIn, Encounter) { let l = StandIn(now: now, as: "known"); var q = l.seen; q.beings[0].activity = nil; var s = Encounter(World(made[id] ?? Place.make(id)), q); s.buttonsFrom = 0.81; s.grow(by: l); return (l, s) }
    private func live(_ s: inout Encounter, _ seconds: Double, _ each: (Encounter) -> Void = { _ in }) { for _ in 0..<Int(seconds * 60) { s.step(1 / 60); each(s) } }
    private func eats(_ s: inout Encounter, _ q: inout MorrowCore.Seen, _ on: Bool) { q.now += 1; q.beings[0].activity = on ? Activity(id: 77, action: "Action_Feed", doer: 0, other: 1, began: q.now, ends: q.now + 24) : nil; s.tell(q) }

    /// It falls at once, within sight and beside its nose, and it is eaten where it lies. Life is asked to feed it, and nothing else.
    @Test(arguments: ["wind"] + Countries.all.map(\.id)) func anAppleFalls(_ id: String) throws {
        var (_, s) = scene(id); live(&s, 4); var q = s.seen; let r = s.falls(.fruit, now: now); #expect(r.map(\.act) == [.feed] && r[0].thing == "ThingKind_Apple"); let top = try #require(s.apple), f = s.figure!; func over(_ p: V3) -> Double { p.y - s.world.place.land.y(p.x, p.z) }
        #expect(over(top) > 1 && s.buttons()[1].state == .out); live(&s, 0.1); #expect(s.apple!.y < top.y - 0.03); live(&s, 1.7); let lies = try #require(s.apple); #expect(over(lies) < 0.3 && hypot(lies.x - f.at.x, lies.z - f.at.z) < f.front + 0.9, "\(id) \(over(lies))")
        let p = s.seen(lies); #expect(p.x > 0.02 && p.x < 0.98 && p.y < 0.82, "\(id): it lies at \(p)"); eats(&s, &q, true); var moved = 0.0, low = 9.0; live(&s, 12) { s in if let a = s.apple { moved = max(moved, hypot(a.x - lies.x, a.z - lies.z)) }; low = min(low, s.figure!.head.y - s.figure!.at.y) }
        #expect(moved < 0.25 && low < 0.75 * (f.head.y - f.at.y), "\(id): \(moved) \(low)"); eats(&s, &q, false); live(&s, 3); #expect(s.buttons()[1].state == .there)
    }
    /// If nobody begins to eat, it stays lying there, and one can feed them again: then there is only the new one.
    @Test func itCanBeTriedAgain() { var (_, s) = scene(); live(&s, 1); _ = s.falls(.cheese, now: now); live(&s, 3); #expect(s.apple != nil && s.buttons()[1].state == .out); live(&s, 2); let old = s.apple!; #expect(s.buttons()[1].state == .there); _ = s.falls(.fruit, now: now); #expect(s.apple!.y > old.y + 0.8 && s.buttons()[1].state == .out) }
    /// With a second row, for a name, they begin higher up, and still nothing is behind them.
    @Test(arguments: [0.74, 0.81]) func alsoAboveTwoRows(_ from: Double) { var (_, s) = scene(); s.buttonsFrom = from; live(&s, 12); let f = s.figure!; #expect(s.seen(f.at).y < from && s.seen(f.head).y > 0.15); if let b = s.ballAt { let p = s.seen(b - V3(0, Encounter.ballSize, 0)); #expect(p.y < from + 0.01 || p.x < -0.1 || p.x > 1.1, "\(p)") } }
    /// Feet, ball and apple are above the buttons, in every country: where the ball lies at first, and where somebody has brought it back to us.
    @Test(arguments: ["wind"] + Countries.all.map(\.id)) func nothingLiesBehindThem(_ id: String) {
        var (_, s) = scene(id); live(&s, 9); func low(_ what: String) { let f = s.figure!, feet = s.seen(f.at).y; #expect(feet < 0.815, "\(id), \(what): its feet at \(feet)"); if let b = s.ballAt, hypot(b.x - f.at.x, b.z - f.at.z) < 3.2 { let p = s.seen(b - V3(0, Encounter.ballSize, 0)); #expect(p.y < 0.82 || p.x < -0.1 || p.x > 1.1, "\(id), \(what): the ball at \(p)") } }
        low("at first"); _ = s.act(.give(.ball), now: now); live(&s, 9); low("rolled"); _ = s.act(.touch, now: now); live(&s, 9); low("stroked"); let head = s.seen(s.figure!.head).y; #expect(head > 0.2, "\(id): its head at \(head)")
    }
    /// Not only their feet: whoever is ill lets head and ears hang, and those are above the buttons, too.
    @Test(arguments: ["wind"] + Countries.all.map(\.id)) func noHeadHangsBehindThem(_ id: String) {
        for w in ["freezing", "starving", "old", "hatched"] { let l = StandIn(now: now, as: w); var s = Encounter(World(made[id] ?? Place.make(id)), l.seen); s.buttonsFrom = 0.81; s.grow(by: l); live(&s, 10); let f = s.figure!, low = s.seen(f.head - V3(0, f.headSize, 0)).y; #expect(low < 0.81 && s.seen(f.at).y < 0.81, "\(id), \(w): \(low)"); #expect(s.seen(f.head).y > 0.2, "\(id), \(w)") }
    }
    /// While it gets a name, a keyboard covers the lower part, the buttons are above that, and the picture stands 150 points higher: on a phone 852 high its face is
    /// between the name and the buttons all the same.
    @Test(arguments: ["wind"] + Countries.all.map(\.id)) func oneSeesItsFaceWhileNamingIt(_ id: String) {
        for w in ["hatched", "known"] { let l = StandIn(now: now, as: w); var q = l.seen; q.beings[0].activity = nil; var s = Encounter(World(made[id] ?? Place.make(id)), q); s.grow(by: l); live(&s, 5); s.buttonsFrom = (440 + 150) / 852.0; live(&s, 6)
            let f = s.figure!, up = s.seen(f.head + V3(0, f.headSize * 0.6, 0)).y * 852 - 150, down = s.seen(f.head - V3(0, f.headSize, 0)).y * 852 - 150; #expect(up > 150 && down < 436 && s.seen(f.at).y * 852 - 150 < 440, "\(id), \(w): its head from \(up) to \(down)") }
    }
    /// A picture for the pages has no buttons in it, so nothing gives way there.
    @Test func portraitsKnowNoButtons() {
        var (_, a) = scene(), b = a; a.buttonsFrom = 0.6; b.buttonsFrom = 1; live(&a, 6); live(&b, 6)
        func eye(_ s: Encounter) -> F4 { s.portrait("Action_Sleep", place: "PlaceKind_Den", hour: 1, aspect: 1.5).0.frame.eye_time }; let d = eye(a) - eye(b); #expect(abs(d.x) + abs(d.y) + abs(d.z) < 0.02, "\(d)")
    }
    /// A call goes out over the ground at once, and is heard. Whoever taps the ground calls without a whistle.
    @Test func oneHearsTheCall() {
        var (_, s) = scene(); live(&s, 2); let h = s.hears; _ = s.act(.call(nil), now: now); live(&s, 0.1); #expect(s.hears.whistles == h.whistles + 1 && s.hears.own.taps == h.own.taps + 1); _ = s.act(.call(Spot(0, 0)), now: now); #expect(s.hears.whistles == h.whistles + 1)
        for rate in [8000.0, 24000, 48000] { let n = Int(rate / 100); var a = Soundscape(rate: rate), b = a, l = [Float](repeating: 0, count: n), r = l, x = l, y = l, sum = 0.0, rest = 0.0; for i in 0..<200 { if i == 100 { a.hearing.whistles = 1 }; a.render(&l, &r, n); b.render(&x, &y, n); for k in 0..<n { let d = Double(l[k] - x[k]); #expect(d.isFinite && abs(l[k]) < 0.6); if i < 100 || i > 155 { rest += abs(d) } else { sum += d * d } } }; #expect((sum / Double(50 * n)).squareRoot() > 0.01 && rest == 0, "\(rate)") }
    }
    /// Nothing would come of it: who is awake is asked all the same, so that one sees them turn away. Nobody is woken for that.
    @Test func aNo() {
        var l = StandIn(now: now, as: "known").seen; var o = offer(.feed, "ThingKind_Apple"); o.end = .declined; l.beings[0].offers = [o]; var s = Encounter(World(wind), l); let p = s.buttons()[1], r = s.asksInVain(p, now: now).map(\.act), none = s.asksInVain(Push(.play, .no), now: now); #expect(p.state == .no && r == [.feed] && none.isEmpty)
        l.beings[0].activity = Activity(id: 3, action: "Action_Sleep", doer: 1, began: now, ends: now + 99); s = Encounter(World(wind), l); let q = s.buttons(), slept = s.asksInVain(q[1], now: now); #expect(q.map(\.state) == [.no, .no, .no] && slept.isEmpty)
    }
}
