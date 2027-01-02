// Nothing goes through anything that is drawn: the whole game, looked at again and again. `DEEP=1` prints the table: which pair, who, where, doing what, how deep, how much of the time.
import Foundation
import MorrowBeasts
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct Clipping {
    private static let now: Second = 1_800_000_000, deep = ProcessInfo.processInfo.environment["DEEP"] != nil, lands = ["wind", "tide", "marsh", "rain", "wood", "snow", "high", "canyon", "bones", "heath"]
    /// Somebody with that body in that country. `new`: an hour old.
    static func scene(_ id: String, _ country: String, new: Bool = false, _ change: (inout MorrowCore.Seen) -> Void = { _ in }) -> (StandIn, Encounter) {
        let l = StandIn(now: now, as: "known"); var q = l.seen; q.beings[0].activity = nil; if new { q.beings[0].hatched = now - 3600; q.beings[0].stage = "LifeStage_Newborn" }; change(&q); var s = Encounter(World(Place.make(country)), q); s.world.fit(0.4615); grow(&s, id, new); for _ in 0..<30 { s.step(1 / 30) }; return (l, s)
    }
    static func grow(_ s: inout Encounter, _ id: String, _ new: Bool) { for n in s.needs { let f = n.id == 1 ? Form(drawn: id, day: new ? 0.04 : 41) : n.id == 9 ? Form(drawn: "dander", day: 2) : Form(drawn: "pip", day: 41); s.grown(Outer(f!, few: true), for: n.id) } }
    private static func say(_ w: Watch, _ who: String, _ country: String, _ what: String) { var out = ""; for (p, c) in w.worst where c.deep > 0.5 { out += String(format: "CLIP|%@|%@|%@|%@|%.1f|%.2f|%@|%@\n", p, who, country, what, c.deep, c.share, c.when, c.what) }; print(out, terminator: "") }
    private static let does = ["Sleep", "LieAbout", "Hop", "Investigate", "Tumble", "Push", "Eat", "Climb", "Hide", "LookOut", "Paddle", "Wander", "BuildNest", "Cuddle", "BringForComfort", "Scramble", "SeekShelter", "KeepWatch"]
    /// A country: every play where it is done, and every place of it.
    @Test(.enabled(if: deep), arguments: lands) func inACountry(_ country: String) {
        for (id, new) in [("pip", false), ("umber", false), ("winkle", false), ("pip", true)] { let who = id + (new ? " new" : ""), first = Self.scene(id, country, new: new); var w = Watch(first.1.world); w.eye = id != "winkle"
            func run(_ what: String, _ s: Encounter, _ seconds: Double, _ each: (inout Encounter, Int) -> Void = { _, _ in }) { var s = s, v = w; for k in 0..<Int(seconds * 30) { each(&s, k); s.step(1 / 30); if k % 12 == 6 { v.look(s, Double(k) / 30) } }; Self.say(v, who, country, what) }
            for a in Self.does { var s = first.1, q = s.seen; let spots = [1]; _ = spots; if a == "Eat" { q.things.append(Thing(id: 50, kind: "ThingKind_Apple", place: "PlaceKind_Clearing")); s.tell(q); q.now += 1 }
                let thing = ["Push": 2, "Eat": 50, "Hide": 3, "BringForComfort": 3][a]; q.beings[0].activity = .init(id: 500, action: "Action_" + a, doer: a == "Cuddle" ? MorrowCore.Seen.caretaker : 1, other: a == "Cuddle" ? 1 : nil, thing: thing, began: q.now, ends: q.now + 90); s.tell(q); run(a, s, 14) }
            for g in [Gift.fruit, .ball, .blanket] { var l = first.0, s = first.1; for r in s.act(.give(g), now: Self.now) { l.ask(r) }; run("gift " + g.rawValue, s, 12) { s, k in if k % 30 == 29 { l.live(until: Self.now + Second(k / 30 + 1)); s.tell(l.seen) } } }
            // What falls there or is thrown, and rolls.
            for (i, p) in [(0.3, 0.75), (0.5, 0.82), (0.72, 0.7), (0.5, 0.6)].enumerated() { var s = first.1; s.point(p.0, p.1); _ = s.falls(.fruit, now: Self.now); s.pointsNowhere(); run("apple falls \(i)", s, 5) }
            for (i, v) in [(1.5, -1.5), (-1.5, -1.5), (0.0, -2.5), (2.5, -0.5), (-2.5, -0.5)].enumerated() { var s = first.1; if let p = s.sees("ThingKind_Ball"), let b = s.ballId { s.point(p.x, p.y); _ = s.act(.take(b), now: Self.now); for _ in 0..<12 { s.step(1 / 30) }; _ = s.act(.throwIt(v.0, v.1), now: Self.now); s.pointsNowhere(); run("ball is thrown \(i)", s, 7) } }
            for p in first.1.world.ownPlaces { for a in ["Wander", "Sleep", "Investigate"] { let (_, s) = Self.scene(id, country, new: new) { q in q.beings[0].place = p; q.beings[0].activity = .init(id: 500, action: "Action_" + a, doer: 1, began: Self.now, ends: Self.now + 90) }; run(a + "@" + p.dropFirst(10), s, 9) } }
        }
    }
    /// One goes by oneself to every place, and from another country, and somebody comes in after one.
    @Test(.enabled(if: deep), arguments: lands) func onTheWay(_ country: String) {
        for (id, new) in [("pip", false), ("umber", false)] { let (_, first) = Self.scene(id, country, new: new); let w = Watch(first.world)
            for p in first.world.ownPlaces { var s = first, v = w; if s.act(.goTo(p), now: Self.now).isEmpty { continue }; for k in 0..<420 { s.step(1 / 30); if k % 8 == 4 { v.look(s, Double(k) / 30) } }; Self.say(v, id, country, "one goes to " + p.dropFirst(10)) }
            for from in [Ring.before(country), Ring.next(country)] { var none = first.seen; let b = none.beings; none.beings = []; var s = Encounter(World(Place.make(country)), none), v = w; s.world.fit(0.4615); s.arrives(from: from, walking: true); for _ in 0..<240 { s.step(1 / 30) }; none.now += 8; none.beings = b; none.beings[0].place = Ring.entrance(country, from: from); none.beings[0].activity = .init(id: 9, action: "Action_ComeAlong", doer: 1, other: MorrowCore.Seen.caretaker, began: none.now, ends: none.now + 30); s.tell(none); Self.grow(&s, id, new)
                for k in 0..<420 { s.step(1 / 30); if k % 6 == 3 { v.look(s, Double(k) / 30) } }; Self.say(v, id, country, "comes in from " + from) }
        }
    }
    /// Two of them, in everything that two do, on a visit: where each stands as it begins is as in Morrow/VisitStage.swift.
    static let pairs = ["pip", "umber", "winkle", "eddy", "cobble", "trestle"], together = ["GreetGuest", "Romp", "Race", "Tumble", "ChaseTogether", "PromiseEachOther", "PartWays", "SnuggleUp", "Quarrel", "RunToMeet"]
    static func two(_ a: String, _ b: String, _ act: String, ours: Bool, seconds: Double, _ w: inout Watch, in country: String = "wind") {
        var (_, s) = scene(a, country); let c = s.clearing, r = V3(cos(c.side), 0, -sin(c.side)), n = V3(sin(c.side), 0, cos(c.side)); func spot(_ x: Double, _ z: Double) -> V3 { V3(c.x, 0, c.z) + r * x + n * z }
        let edge = spot(3, -1); var q = Beside(); q.cues[-1] = { var k = Beside.Cue(); k.from = (edge.x, edge.z, c.side - 0.8); return k }(); s.beside = q; s.guests = [Being(id: -1, name: "G", stage: "LifeStage_Adult", hatched: now - 60 * 86400, place: "PlaceKind_Clearing")]; for n in s.needs { s.grown(Outer(Form(drawn: n.id == 1 ? a : b, day: 41)!, few: true), for: n.id) }
        guard let f = s.figure, let g = s.figure(of: -1) else { return }; let front = max(min(f.front, f.reach + 0.15), 0.5), far = min(g.front, g.reach + 0.15), wide = max(g.right, -g.left), gap = front + far + 0.25, small = g.tall > f.tall * 1.7, back = max(0.1, wide * 0.8)
        let mine = small ? spot(-0.45, 0.3) : spot(-gap / 2, -back * 0.3), theirs = small ? spot(0.4, 0.3 - far - 0.75) : spot(gap / 2, -back); var begun: Double?
        for k in 0..<Int((seconds + 8) * 30) { let t = Double(k) / 30; var me = Beside.Cue(), it = Beside.Cue(); let A = s.figure!, B = s.figure(of: -1)!; me.see = B.head; it.see = A.head
            if begun == nil, t > 8 || t > 1 && !A.going && !B.going && hypot(A.at.x - mine.x, A.at.z - mine.z) < 1 && hypot(B.at.x - theirs.x, B.at.z - theirs.z) < 1 { begun = t }
            if let t0 = begun { if t - t0 > seconds { break }; me.action = "Action_" + act; it.action = me.action; me.with = -1; it.with = 1; me.itself = ours; it.itself = !ours; me.left = max(0, seconds - (t - t0)); it.left = me.left; if act == "Race", !small { me.spot = spot(0.4, -3.9); it.spot = me.spot }; if act == "ChaseTogether" { me.thing = s.ballId; it.thing = s.ballId } } else { let z = s.clear(theirs.x, theirs.z, B.room + 0.1); me.go = (mine.x, mine.z, 0.85); me.face = atan2(theirs.x - mine.x, theirs.z - mine.z); it.go = (z.x, z.z, 0.8); it.face = atan2(mine.x - theirs.x, mine.z - theirs.z) }
            var q = s.beside ?? Beside(); q.cues = [1: me, -1: it]; s.beside = q; s.step(1 / 30); if let t0 = begun, k % 5 == 2 { w.look(s, t - t0) }
        }
    }
    @Test(.enabled(if: deep), arguments: pairs) func twoOfThem(_ a: String) {
        var all = Watch(World(Place.make("wind"))); all.eye = false; for b in Self.pairs { for act in Self.together { for ours in [true, false] { var w = all; Self.two(a, b, act, ours: ours, seconds: 14, &w); w.worst = w.worst.filter { $0.key == "body/body" || $0.key.hasPrefix("ball") }; Self.say(w, a + "+" + b, "wind", act + (ours ? "" : " (theirs)")) } } }
    }
    /// And so it stays. In every country, in centimeters: for somebody of Pip's size in what is done most, and for their things.
    @Test(arguments: lands) func itStaysLikeThis(_ country: String) {
        let (l, first) = Self.scene("pip", country); var w = Watch(first.world); w.eye = false
        for a in ["Sleep", "LieAbout", "Investigate", "Push", "Wander"] { var s = first, q = s.seen; q.beings[0].activity = .init(id: 500, action: "Action_" + a, doer: 1, thing: a == "Push" ? 2 : nil, began: q.now, ends: q.now + 90); s.tell(q); for k in 0..<300 { s.step(1 / 30); if k % 15 == 7 { w.look(s, Double(k) / 30) } } }
        var life = l, s = first; for r in s.act(.give(.fruit), now: Self.now) { life.ask(r) }; for k in 0..<300 { s.step(1 / 30); if k % 30 == 29 { life.live(until: Self.now + Second(k / 30 + 1)); s.tell(life.seen) }; if k % 15 == 7 { w.look(s, Double(k) / 30) } }
        func worst(_ p: String, _ deep: Double, _ share: Double) { if let c = w.worst[p] { #expect(c.deep < deep || c.share <= share, "\(country), \(p): \(c.deep) cm, \(Int(c.share * 100)) % of the time, \(c.what) after \(c.when) s") } }
        worst("ground/head", 4, 0.02); worst("ground/trunk", 5, 0.03); worst("ground/leg", 5, 0.03); worst("ground/part", 9, 0.06); worst("country/body", 14, 0.06); worst("path stone/body", 8, 0.06); worst("ball/country", 5, 0.04); worst("ball/ground", 3, 0.03); worst("ball/body", 3, 0.03); worst("food/body", 5, 0.05); worst("blanket/country", 6, 0.05)
    }
    /// Two of them, small and large: they touch, and for most of the time they aren't in each other.
    @Test(arguments: [("pip", "umber"), ("umber", "pip"), ("pip", "pip"), ("cobble", "eddy")]) func twoStayApart(_ c: (String, String)) {
        for a in ["GreetGuest", "Romp", "Tumble", "SnuggleUp"] { var w = Watch(World(Place.make("wind"))); w.eye = false; Self.two(c.0, c.1, a, ours: true, seconds: 10, &w); let x = w.worst["body/body"]!; #expect(x.share < (a == "SnuggleUp" ? 0.6 /* fur on fur */ : 0.25), "\(c) \(a): \(x.deep) cm, \(Int(x.share * 100)) % of the time, \(x.what)") }
    }
}
