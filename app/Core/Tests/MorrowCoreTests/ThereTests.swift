// What comes to each country, and its weather (Kit/There.swift, Kit/Weather.swift), and how whoever lives there and the country itself answer to it. What life says is made up
// here, by the names of the ontology.
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct WhatIsThere {
    private static let ids = Dwelling.all.map(\.id), wind = Place.make("wind")

    private func there(_ id: String) -> There { There(Dwelling.of(id), made[id] ?? Self.wind) }
    private func around(_ id: String, _ at: V3 = V3(30, 0, 30)) -> Around { let p = made[id] ?? Self.wind; var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.at = at; a.nose = 0; return a }
    private func live(_ t: inout There, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; t.step(a) } }
    private func things(_ l: (Int, String, String)...) -> [Thing] { l.map { Thing(id: $0.0, kind: $0.1, place: $0.2) } }

    /// Whatever the ontology sends there has a look, and a nest has one everywhere.
    @Test(arguments: ids) func whatCanComeCanBeSeen(_ id: String) {
        let can = Set(Nature.all.homes[id]!.places.values.flatMap(\.kinds)).union(["ThingKind_Nest"]), has = Set(Dwelling.of(id).guests.map(\.kind)); #expect(can == has)
    }
    /// Shapes of whole triangles, not too many, with marks the shader knows. `There.tell` has room for so many kinds.
    @Test(arguments: ids) func howItIsCut(_ id: String) {
        let d = Dwelling.of(id); #expect(d.guests.count + (d.heads.isEmpty ? 0 : 1) <= There.sets - 3)
        for g in d.guests { let m = g.mesh; #expect(m.indices.count % 3 == 0 && m.indices.count / 3 < 2200 && !m.indices.isEmpty, "\(g.kind) \(m.indices.count / 3)"); #expect(m.vertices.allSatisfy { $0.x.isFinite && $0.ny.isFinite && length($0.p) < 3 && $0.r >= 0 && $0.r <= 4 && $0.b >= 0 && $0.b <= 6 }, "\(g.kind)"); #expect(g.tones.count == 3 && g.idea.split(separator: " ").count <= 12) }
        var t = there(id); t.tell([], anew: true); let p = made[id] ?? Self.wind; var drawn = Setting.Drawn(), f = Frame(); if made[id] != nil || id == "wind" { t.tell(around(id), p.country, &drawn, &f); #expect(drawn.told.count == 6 + There.sets * There.tones * 2 && drawn.lists.count + Answers().lists().count + Finger(d.soil).lists().count == p.there().pieces.count) }
    }
    /// Who was there before is there. Who comes later arrives. What is eaten gets less, leaves something, and then that goes as well.
    @Test func berriesAreEaten() {
        var t = there("wind"); let a = around("wind"), b = (7, "ThingKind_Berries", "PlaceKind_Thicket"); t.tell(things(b), anew: true); #expect(t.all[0].mood == .stays && t.all[0].shows == 1 && t.laid(7) != nil && t.laid(8) == nil)
        t.tell(things(b, (8, b.1, b.2)), anew: false); #expect(t.all[1].mood == .comes); live(&t, 2, a); #expect(t.all[1].mood == .stays && abs(t.all[1].at.y - Self.wind.land.y(t.all[1].at.x, t.all[1].at.z)) < 1e-9)
        var l = things(b); l[0].states["State_Intact"] = 0.4; t.tell(l, anew: false); live(&t, 3, a); #expect(abs(t.all[0].left - 0.4) < 0.01); t.tell([], anew: false); live(&t, 2, a); #expect(t.all.count == 2 && t.all.allSatisfy { $0.mood == .left && $0.left == 0 && $0.shows > 0.9 } && t.laid(7) == nil); live(&t, 65, a); #expect(t.all.isEmpty)
        // Who was away for a day finds what there is now, and no leftovers of what went meanwhile.
        t.tell(things(b), anew: false); t.tell(things((9, b.1, b.2)), anew: true); #expect(t.all.map(\.id) == [9] && t.all[0].mood == .stays)
    }
    /// Life tells of all ten countries at once. What is in another one isn't here, and neither is its weather.
    @Test func onlyWhatIsHere() {
        var t = there("wind"); t.tell(things((1, "ThingKind_Minnow", "PlaceKind_TidePools"), (2, "ThingKind_Minnow", "PlaceKind_Tarn"), (3, "ThingKind_Nest", "PlaceKind_Overhang")), anew: true); #expect(t.all.map(\.id) == [2])
        var s = Seen(now: 0); s.happenings = [Happening(id: 1, kind: "Happening_Gusts", place: "PlaceKind_MeadowEdge", began: 0, ends: 9, gives: ["Signal_Gust": 0.8]), Happening(id: 2, kind: "Happening_Rain", place: "", began: 0, ends: 9, gives: ["Signal_Rain": 0.5])]; s.heard = ["PlaceKind_WarmStones": ["Signal_Heat": 0.5], "PlaceKind_Clearing": ["Signal_Rain": 0.3]]; s.cycles = ["Signal_Winter": 0.2]
        #expect(t.signals(s).map(\.0) == ["Signal_Rain", "Signal_Winter"] && t.signals(s).map(\.1) == [0.5, 0.2]); var h = there("high"); #expect(h.signals(s).first { $0.0 == "Signal_Gust" }?.1 == 0.8)
        s.happenings = []; s.heard = [:]; #expect(t.signals(s).first { $0.0 == "Signal_Rain" }?.1 == 0) // what is over is said once more
    }
    /// It never gets it: when it lands, whoever was there isn't.
    @Test(arguments: [("wind", "ThingKind_Butterfly", "PlaceKind_Clearing"), ("wind", "ThingKind_Minnow", "PlaceKind_Tarn"), ("marsh", "ThingKind_Bird", "PlaceKind_MossIsland"), ("canyon", "ThingKind_Lizard", "PlaceKind_ThornGarden"), ("tide", "ThingKind_Crab", "PlaceKind_TidalFlats")]) func nobodyGetsThem(_ id: String, _ kind: String, _ place: String) {
        var t = there(id); t.tell(things((3, kind, place)), anew: true); let was = t.all[0].at; t.leap(at: 3); #expect(t.all[0].mood == .flees); live(&t, 0.7, around(id)); #expect(length(t.all[0].at - was) > 0.35 || t.all[0].shows < 0.1, "\(length(t.all[0].at - was)) \(t.all[0].shows)")
        live(&t, 12, around(id)); #expect(t.all[0].shows > 0.9 && length(t.all[0].at - was) < 3.5); t.tell([], anew: false); live(&t, 14, around(id)); #expect(t.all.isEmpty)
    }

    // Weather.

    private static let gives = ["Happening_Rain": ["Signal_Rain": 0.5], "Happening_Thunder": ["Signal_Thunderclap": 1, "Signal_Rain": 1], "Happening_Gusts": ["Signal_Gust": 0.8]]
    private func told(_ t: inout There, _ going: [String], winter: Double = 0) { var l = ["Signal_Winter": winter]; for g in going { l.merge(Self.gives[g]!) { max($0, $1) } }; for (n, x) in l { t.hear(n, x) } }
    private func sky(_ id: String, _ going: [String], winter: Double = 0) -> Weather { var t = there(id); told(&t, going, winter: winter); t.settle(); return t.weather }
    /// Rain is snow in deep winter, less in some countries, none above the clouds and in the desert, and none of ours where the country has its own.
    @Test func whatFalls() {
        #expect(sky("wind", ["Happening_Rain"]).rain > 0.6 && sky("wind", ["Happening_Rain"]).snow == 0); let w = sky("wind", ["Happening_Rain"], winter: 0.9); #expect(w.snow > 0.8 && w.rain == 0 && w.white > 0.8); #expect(sky("heath", ["Happening_Rain"], winter: 0.9).white == 0)
        for id in ["bones", "high"] { let s = sky(id, ["Happening_Rain", "Happening_Thunder"]); #expect(s.rain == 0 && s.snow == 0 && s.storm > 0.7) }; for id in ["snow", "rain"] { #expect(sky(id, ["Happening_Rain", "Happening_Thunder"]).mark == .zero) }; #expect(sky("canyon", ["Happening_Rain"]).rain < sky("wind", ["Happening_Rain"]).rain)
    }
    /// Without weather a country is as it was. Under a lid of cloud its colors are deeper, and snow turns white what looks up.
    @Test func whatItDoesToColors() {
        let c = Self.wind.country; #expect(sky("wind", []).over(c).color("ground", 0) == c.color("ground", 0)); let r = sky("wind", ["Happening_Rain"]).over(c).color("ground", 0), g = c.color("ground", 0); #expect(r.x < g.x && r.y < g.y && r.z < g.z && r.x > r.z); let s = sky("wind", ["Happening_Rain"], winter: 1).over(c).color("ground", 0); #expect(s.z > 0.4 && s.z > g.z * 2)
    }
    /// Never a flicker: seven seconds at least from one lightning to the next.
    @Test func neverAFlicker() { var t = there("wind"), at: [Double] = [], n = 0; let a = around("wind"); told(&t, ["Happening_Thunder"]); t.settle(); for i in 0..<(60 * 60) { t.step(a); if t.weather.claps > n { n = t.weather.claps; at.append(Double(i) / 60) } }; #expect(at.count >= 4 && zip(at, at.dropFirst()).allSatisfy { $1 - $0 >= 6.9 }, "\(at)") }
    /// Gusts come where the ontology has wind, and only there.
    @Test func gusts() { func many(_ id: String) -> Int { var t = there(id), n = 0; let a = around(id); told(&t, ["Happening_Gusts"]); for _ in 0..<900 { t.step(a); n += t.weather.gusts.count }; return n }; #expect(many("wind") >= 3 && many("high") >= 2 && many("marsh") == 0) }
}

/// The same in the game itself: somebody who lives there, and what life says.
@Suite struct WhatBecomesOfIt {
    private static let now: Second = 1_800_000_000, pip = Outer(StandIn(now: now).form(of: 1, at: nil)!, few: true), wind = Place.make("wind")
    /// Everything that can come anywhere, and the nests.
    static let every: [(String, String, String)] = Nature.all.homes.sorted { $0.key < $1.key }.flatMap { id, h in h.places.sorted { $0.key < $1.key }.flatMap { p, s in s.kinds.filter { k in Dwelling.of(id).guests.contains { $0.kind == k } }.map { (id, p, $0) } } }
    private func scene(_ id: String, _ place: String, hour: Double = 0, _ change: (inout Seen) -> Void = { _ in }) -> (Encounter, Seen) {
        var s = StandIn(now: Self.now).seen; s.beings[0].place = place; change(&s); return (Encounter(World(id == "wind" ? Self.wind : made[id]!, hour: hour), s, bodies: [1: Self.pip]), s)
    }
    private func gives(_ kind: String, _ place: String, _ signal: String, _ level: Double) -> Happening { Happening(id: 70, kind: kind, place: place, began: Self.now, ends: Self.now + 900, gives: [signal: level]) }
    private func live(_ e: inout Encounter, _ s: inout Seen, _ seconds: Int, _ each: (Encounter) -> Void = { _ in }) { for _ in 0..<seconds { s.now += 1; e.tell(s); for _ in 0..<30 { e.step(1 / 30); each(e) } } }
    private static let eaten: Set = ["ThingKind_Berries", "ThingKind_Seeds", "ThingKind_Mussels", "ThingKind_ThornFruit", "ThingKind_DesertFlower"]

    /// Whoever eats goes to the very thing, and looks at it there. It gets less as life says, and when it is gone something of it is left.
    @Test(arguments: every.filter { eaten.contains($0.2) && $0.2 != "ThingKind_DesertFlower" }) func itIsEaten(_ c: (String, String, String)) {
        var (e, s) = scene(c.0, c.1); live(&e, &s, 2); s.things.append(Thing(id: 50, kind: c.2, place: c.1)); s.things[s.things.count - 1].states["State_Intact"] = 1; live(&e, &s, 2); let w = e.world.thing(50); #expect(w != nil, "\(c)")
        s.beings[0].activity = Activity(id: 9, action: "Action_Eat", doer: 1, thing: 50, began: s.now, ends: s.now + 60); live(&e, &s, 22); guard let w, let f = e.figure else { return }
        let d = length(V3(f.at.x - w.at.x, 0, f.at.z - w.at.z)), to = atan2(w.at.x - f.at.x, w.at.z - f.at.z); #expect(e.isDoing && d < f.reach + 0.5, "\(c) \(d) \(f.reach)"); #expect(abs(atan2(sin(to - f.heading), cos(to - f.heading))) < 0.6, "\(c) \(to - f.heading)")
        s.things.removeAll { $0.id == 50 }; s.beings[0].activity = nil; live(&e, &s, 2); #expect(e.world.thing(50) == nil && e.picture(0.46).guests!.lists.contains { !$0.isEmpty }, "\(c)")
    }
    /// Whoever leaps at something alive creeps up first, and it is gone. When it is back, so are they.
    @Test(arguments: every.filter { !eaten.contains($0.2) }) func itIsLeaptAt(_ c: (String, String, String)) {
        var (e, s) = scene(c.0, c.1) { $0.things.append(Thing(id: 50, kind: c.2, place: c.1)) }; live(&e, &s, 2); s.beings[0].activity = Activity(id: 9, action: "Action_ChaseOff", doer: 1, thing: 50, began: s.now, ends: s.now + 60)
        var sat = true, quick = false, gone = 0, leaps = 0, near = 9.0, was = e.figure!.at; live(&e, &s, 45) { e in let sits = e.world.sits(50), at = e.figure!.at, runs = !e.figure!.going && hypot(at.x - was.x, at.z - was.z) * 30 > 0.25; was = at; /* through the air, and not on its feet */ if runs, !quick { leaps += 1 }; quick = runs; if sat, !sits, let f = e.figure, let w = e.world.thing(50) { gone += 1; near = min(near, length(V3(f.at.x - w.at.x, 0, f.at.z - w.at.z)) - f.reach) }; sat = sits }
        #expect(gone >= 2 && near < 1.9 && (c.2 != "ThingKind_Butterfly" || leaps >= 2), "\(c) \(gone) times, \(leaps) leaps, from \(near)")
    }
    /// What every home has: an apple that somebody has dropped and a box to hide in lie there, at a place of this country, and it goes to them, pushes the one and gets into the other.
    @Test(arguments: [("wind", "PlaceKind_Clearing"), ("canyon", "PlaceKind_Ledge"), ("rain", "PlaceKind_DryMound"), ("high", "PlaceKind_FlowerMeadow")]) func whatEveryHomeHas(_ c: (String, String)) {
        var (e, s) = scene(c.0, c.1) { $0.things = [Thing(id: 60, kind: "ThingKind_CardboardBox", place: c.1), Thing(id: 61, kind: "ThingKind_Apple", place: c.1), Thing(id: 62, kind: "ThingKind_Apple", place: c.0 == "wind" ? "PlaceKind_TidalFlats" : "PlaceKind_Tarn")] }; live(&e, &s, 2); let p = e.picture(0.46), items = p.items.filter { $0.surface == .prop }.count; #expect(items == 2, "\(c) \(items)")
        let f = e.figure!, had = e.lying(60)!, apple = e.lying(61)!; #expect(had.size > f.room * 1.5 && length(V3(had.at.x - f.at.x, 0, had.at.z - f.at.z)) > had.size)
        s.beings[0].activity = Activity(id: 9, action: "Action_Hide", doer: 1, thing: 60, began: s.now, ends: s.now + 60); live(&e, &s, 24); let g = e.figure!; #expect(hypot(g.at.x - had.at.x, g.at.z - had.at.z) < had.size, "\(c) \(hypot(g.at.x - had.at.x, g.at.z - had.at.z)) \(had.size)"); #expect(e.lying(60)!.at == had.at)
        s.beings[0].activity = Activity(id: 10, action: "Action_Push", doer: 1, thing: 61, began: s.now, ends: s.now + 60); live(&e, &s, 24); #expect(length(e.lying(61)!.at - apple.at) > 0.1, "\(c)"); s.beings[0].activity = nil; s.things[1].states["State_Intact"] = 0.4; live(&e, &s, 1); #expect(e.lying(61)!.much == 0.4); s.things.removeAll { $0.id == 61 }; live(&e, &s, 1); #expect(e.lying(61) == nil)
    }
    /// What a hand holds out lies nowhere yet. What is left of it afterwards does.
    @Test func whatIsHeldOutDoesntLieThere() {
        var (e, s) = scene("wind", "PlaceKind_Clearing"); _ = e.act(.give(.fruit), now: s.now); s.things.append(Thing(id: 61, kind: "ThingKind_Apple", place: "PlaceKind_Clearing")); s.beings[0].activity = Activity(id: 9, action: "Action_Feed", doer: 0, other: 1, thing: 61, began: s.now, ends: s.now + 30); live(&e, &s, 3); #expect(e.lying(61) == nil); s.beings[0].activity = nil; live(&e, &s, 2); let w = e.lying(61)!; #expect(length(V3(w.at.x - e.figure!.at.x, 0, w.at.z - e.figure!.at.z)) < 1.5)
    }
    /// Wherever somebody small is, no rock and no snow stands before them for long: the eye goes round it.
    @Test(arguments: ["high", "snow", "canyon", "tide", "bones"]) func nothingStandsBefore(_ id: String) {
        let small = Outer(Form(drawn: "pip", day: 1)!); for p in Nature.all.homes[id]!.places.keys.sorted() {
            var s = StandIn(now: Self.now).seen; s.beings[0].place = p; var e = Encounter(World(made[id]!), s, bodies: [1: small]); var hid = 0, n = 0; live(&e, &s, 16) { e in n += 1; if n > 240, e.hiddenNow > 0.4 { hid += 1 } }; #expect(hid < 60, "\(id) \(p): \(hid) of \(n - 240)")
        }
    }
    /// A nest is as large as whoever lives there, and not between us and them.
    @Test func nestsFit() {
        func nest(_ day: Double) -> (Double, Double) { let s = { var s = StandIn(now: Self.now).seen; s.things = [Thing(id: 60, kind: "ThingKind_Nest", place: "PlaceKind_Clearing")]; return s }(); var e = Encounter(World(Self.wind), s, bodies: [1: Outer(Form(drawn: "pip", day: day)!)]), t = s; live(&e, &t, 1); let w = e.world.thing(60)!, c = Self.wind.spots["PlaceKind_Clearing"]!; return (w.size, (w.at.x - c.x) * sin(Self.wind.side) + (w.at.z - c.z) * cos(Self.wind.side)) }
        let small = nest(0.3), large = nest(40); #expect(small.0 < large.0 * 0.7 && small.1 < 0.35, "\(small) \(large)")
    }
    /// What lies where somebody is isn't a toy of whoever visits: the numbers of things are of another life there.
    @Test func guestsMeanOtherThings() {
        var (e, s) = scene("wind", "PlaceKind_Clearing") { $0.things.append(Thing(id: 50, kind: "ThingKind_Butterfly", place: "PlaceKind_Clearing")) }; var g = Being(id: 77, name: nil, stage: "LifeStage_Adult", hatched: Self.now - 86400 * 30, place: "PlaceKind_Clearing"); g.activity = Activity(id: 4, action: "Action_ChaseOff", doer: 77, thing: 50, began: Self.now, ends: Self.now + 60); e.guests = [g]; e.grown(Self.pip, for: 77)
        var ran = false; live(&e, &s, 12) { ran = ran || ($0.figure(of: 77)?.speed ?? 0) > 2.2 }; #expect(!ran)
    }
    /// A portrait shows a day of its own, and not the rain of this one.
    @Test func portraitsHaveNoWeather() {
        let (e, _) = scene("wind", "PlaceKind_Clearing") { $0.happenings = [gives("Happening_Rain", "", "Signal_Rain", 0.5)]; $0.things.append(Thing(id: 50, kind: "ThingKind_Butterfly", place: "PlaceKind_Clearing")) }; var now = e; #expect(now.picture(0.46).guests!.lists.filter { !$0.isEmpty }.count >= 2)
        // Only the seed heads are there, which belong to the country: the last list before those of what answers a tap and the two of a finger.
        let l = e.portrait(nil, place: "PlaceKind_Clearing", hour: 0, aspect: 1).0.guests!.lists; #expect(l.indices.allSatisfy { l[$0].isEmpty != ($0 == l.count - 3 - Answers.Shape.allCases.count) })
    }
    /// Rain that was there before anybody looked is there at once, and its sky over the country; later rain comes slowly, and goes.
    @Test func itRains() {
        let dry = scene("wind", "PlaceKind_Clearing"), rain = [gives("Happening_Rain", "", "Signal_Rain", 0.5)]; var (e, s) = scene("wind", "PlaceKind_Clearing") { $0.happenings = rain }; func light(_ e: Encounter) -> Float { var e = e; let g = e.picture(0.46).frame.hour.ground; return g.x + g.y + g.z }
        let bright = light(dry.0); #expect(light(e) < bright * 0.95); s.happenings = []; live(&e, &s, 20); #expect(abs(light(e) - bright) < 1e-4); s.happenings = rain; live(&e, &s, 1); let soon = light(e); live(&e, &s, 20); #expect(soon > light(e) + 0.01)
    }

    // The countries listen. Their own names, in places of theirs.

    private func country<T: Scenery>(_ id: String, _ as: T.Type) -> T { made[id]!.setting!.scenery as! T }
    private func around(_ id: String, hour: Double) -> Around { let p = made[id]!; var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 30; a.hour = hour; let c = p.spots["PlaceKind_Clearing"]!; a.at = V3(c.x, p.land.y(c.x, c.z) + 0.4, c.z); return a }
    private func live<T: Scenery>(_ s: inout T, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 30) { a.t = Double(i) / 30; s.step(a) } }

    @Test func theMarshsLightsCome() {
        let a = around("marsh", hour: 1); func near(_ m: Marsh) -> Int { m.lights.list.filter { length($0.p - a.at) < 1.6 }.count }
        var m = country("marsh", Marsh.self); live(&m, 20, a); let before = near(m); m.hear("Signal_Fireflies", 0.8); #expect(m.gathers); live(&m, 20, a); let out = near(m); #expect(out > before + 8, "\(before) \(out)"); m.hear("Signal_Fireflies", 0); live(&m, 20, a); #expect(!m.gathers && near(m) < out - 5)
    }
    @Test func theThirdVoiceCallsOnce() {
        let a = around("canyon", hour: 0.5); var c = country("canyon", Canyon.self); live(&c, 1, a); #expect(c.said.count == 0); c.hear("Signal_Echo", 0.8); live(&c, 3.5, a); #expect(c.news == "Happening_ThirdVoice" && c.said.who == 2); for _ in 0..<8 { c.hear("Signal_Echo", 0.8); live(&c, 1, a) }; #expect(c.said.count == 3)
        c.hear("Signal_Echo", 0); c.hear("Signal_Echo", 0.8); live(&c, 5, a); #expect(c.said.count == 6)
    }
    @Test func aStoneGetsWarm() {
        let a = around("heath", hour: 0.5); var h = country("heath", Heath.self); h.hear("Signal_Heat", 0.5); live(&h, 4, a); #expect(h.hot == 0); h.hear("Signal_Heat", 0.1); live(&h, 4, a); #expect(h.hot == 0) // it was warm before, and the land itself always is a little
        h.hear("Signal_Heat", 0.5); live(&h, 4, a); let to = h.hot; #expect(to != 0 && h.warm[to] > 0.9); for _ in 0..<5 { h.hear("Signal_Heat", 0.5); live(&h, 2, a) }; #expect(h.hot == to); let p = h.spot("PlaceKind_WarmStones")!; #expect(p.x == Heath.stones[to].x)
    }
    @Test func theSunFindsAHole() {
        let a = around("wood", hour: 0); var w = country("wood", Wood.self); w.hear("Signal_Sunshaft", 0); live(&w, 2, a); let was = w.goal; w.hear("Signal_Sunshaft", 0.9); live(&w, 8, a); let to = w.goal; #expect(hypot(to.x - was.x, to.z - was.z) > 0.8 && hypot(w.shafts[0].x - to.x, w.shafts[0].z - to.z) < 0.4 && w.spot("PlaceKind_Glade")!.x == to.x)
        for _ in 0..<30 { w.hear("Signal_Sunshaft", 0.9); live(&w, 2, a); #expect(w.shafts.allSatisfy { $0.on == 1 }) }; #expect(w.goal == to); var open = country("wood", Wood.self); let from = open.goal; open.hear("Signal_Sunshaft", 0.9); live(&open, 3, a); #expect(open.goal == from)
    }
    @Test func theCloudRises() {
        let a = around("high", hour: 0); var h = country("high", High.self); h.hear("Signal_Cloud", 0); live(&h, 3, a); #expect(h.up == 0); h.hear("Signal_Cloud", 0.9); live(&h, 1, a); #expect(h.up > 0.05 && h.up < 0.9); live(&h, 30, a); #expect(h.up > 0.95 && h.giant > 0.9 && h.news == "Action_GreetTheGiant"); h.hear("Signal_Cloud", 0); live(&h, 12, a); #expect(h.up == 0 && h.giant == 0)
        var was = country("high", High.self); was.hear("Signal_Cloud", 0.9); #expect(was.up == 1)
    }
    @Test func itRainsInTheDesert() {
        let day = around("bones", hour: 0), night = around("bones", hour: 1); var b = country("bones", Bones.self); b.hear("Signal_WarmRain", 0); live(&b, 1, day); #expect(b.fall == 0); b.hear("Signal_WarmRain", 1); live(&b, 3, day); #expect(b.fall > 0.9)
        live(&b, 60, day); #expect(b.fall > 0.9 && b.news == "Action_BatheInRain"); b.hear("Signal_WarmRain", 0); live(&b, 10, day); #expect(b.fall == 0 && b.bloom > 0.85)
        var was = country("bones", Bones.self); was.hear("Signal_WarmRain", 1); live(&was, 0.1, day); #expect(was.fall > 0.9); var n = country("bones", Bones.self); live(&n, 10, night); #expect(n.sky.bow < 0.01); n.hear("Signal_SkyLights", 0.9); live(&n, 15, night); #expect(n.sky.bow > 0.95); n.hear("Signal_SkyLights", 0); live(&n, 20, night); #expect(n.sky.bow < 0.05)
    }
    /// A hand has done it, and a moment later life says that, too: nothing happens twice. What life says by itself after that is new again.
    @Test func whatAHandDoesHappensOnce() {
        let day = around("heath", hour: 0.5); var h = country("heath", Heath.self); h.hear("Signal_Heat", 0.1); live(&h, 1, day); _ = h.touch(3, day); h.hear("Signal_Heat", 0.1); live(&h, 2, day); h.hear("Signal_Heat", 0.5); live(&h, 6, day); #expect(h.hot == 3); h.hear("Signal_Heat", 0.1); live(&h, 3, day); h.hear("Signal_Heat", 0.5); live(&h, 5, day); #expect(h.hot != 3)
        let w0 = around("wood", hour: 0); var w = country("wood", Wood.self); w.hear("Signal_Sunshaft", 0); live(&w, 1, w0); w.happen(at: w0.at, way: 1, w0); let goal = w.goal; w.hear("Signal_Sunshaft", 0); live(&w, 2, w0); w.hear("Signal_Sunshaft", 0.9); live(&w, 8, w0); #expect(w.goal == goal)
        let c0 = around("canyon", hour: 0.5); var c = country("canyon", Canyon.self); c.hear("Signal_Echo", 0); live(&c, 1, c0); c.happen(at: c0.at, way: nil, c0); live(&c, 1, c0); c.hear("Signal_Echo", 0.8); live(&c, 14, c0); #expect(c.said.count == 7) // twice, twice the answer, and the third one's three
        let b0 = around("bones", hour: 0); var b = country("bones", Bones.self); b.hear("Signal_WarmRain", 0); live(&b, 1, b0); b.happen(at: b0.at, way: nil, b0); live(&b, 3, b0); let age = b.age; b.hear("Signal_WarmRain", 0.8); live(&b, 1, b0); #expect(b.age > age)
    }
    /// The large one in the cloud: all of it is in its own picture, and its face is in ours, however long they are.
    @Test(arguments: ["pip", "eddy", "umber", "weir", "casement"]) func theGiantHasAFace(_ who: String) {
        for (day, far) in [(Double?(40), 0.1), (0.2, 0.1)] {
            var s = StandIn(now: Self.now).seen; s.beings[0].place = "PlaceKind_FlowerMeadow"; s.happenings = [gives("Happening_CloudRises", "", "Signal_Cloud", 0.9)]; var e = Encounter(World(made["high"]!), s, bodies: [1: Outer(Form(drawn: who, day: day)!)]); live(&e, &s, 8)
            let eye = e.world.eye, p = e.picture(0.4615).setting!, told = p.told, g = told.withUnsafeBytes { $0.load(fromByteOffset: MemoryLayout<HighTold>.offset(of: \.giant)!, as: F4.self) }, r = told.withUnsafeBytes { $0.load(fromByteOffset: MemoryLayout<HighTold>.offset(of: \.right)!, as: F4.self) }, h = told.withUnsafeBytes { $0.load(fromByteOffset: MemoryLayout<HighTold>.offset(of: \.head)!, as: F4.self) }
            let right = V3(Double(r.x), 0, Double(r.z)), face = V3(Double(g.x), Double(g.y), Double(g.z)) + right * Double(h.x * g.w) + V3(0, Double(h.y * g.w), 0) - V3(eye.back.x, 0, eye.back.z) * 2.5, d = face - eye.at, deep = -dot(d, eye.back), x = dot(d, eye.right) / (deep * eye.half * eye.aspect), y = dot(d, eye.up) / (deep * eye.half)
            #expect(abs(x) < 0.75 && y > -0.3 && y < 0.75, "\(who) \(day ?? -1): \(x) \(y)"); let f = e.figure!; #expect(abs(Double(h.x)) < 0.5 && Double(h.y) > 0 && Double(h.y) < 1, "\(who)"); let wide = dot(f.head - f.middle, right) / (Double(h.x) + 1e-9); #expect(abs(wide) < 1e9 && g.w > Float(f.tall * (1.5 + far)), "\(who)")
        }
    }
    /// And all the way from what life says.
    @Test(arguments: [("marsh", "PlaceKind_LanternFlowers", "Happening_LightsComeOut", "Signal_Fireflies", 0.8), ("canyon", "PlaceKind_StoneSteps", "Happening_ThirdVoice", "Signal_Echo", 0.8), ("bones", "PlaceKind_Dunes", "Happening_DesertRain", "Signal_WarmRain", 1), ("high", "", "Happening_CloudRises", "Signal_Cloud", 0.9)]) func lifeIsHeardThere(_ c: (String, String, String, String, Double)) {
        var (e, s) = scene(c.0, made[c.0]!.spots.keys.contains(c.1) ? c.1 : "PlaceKind_MeadowEdge", hour: c.0 == "marsh" ? 1 : 0); live(&e, &s, 1); let before = e.world.news, loud = e.world.sounds.much; s.happenings = [gives(c.2, c.1, c.3, c.4)]; var news = false, most = 0.0; live(&e, &s, 8) { news = news || $0.world.news != before; most = max(most, $0.world.sounds.much) }; #expect(news || most > loud + 0.3, "\(c)")
    }
}
