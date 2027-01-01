// What comes to each country, and its weather (Kit/There.swift, Kit/Weather.swift). Nothing of it is connected to the game yet: see app/THERE.md.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct WhatIsThere {
    private static let ids = Dwelling.all.map(\.id), wind = Place.make("wind")
    /// What can come there by the ontology and has no look yet. THERE.md says why. Whoever draws one of them takes it out here.
    private static let waiting = ["wood": ["ThingKind_Minnow"], "snow": ["ThingKind_Bird"], "rain": ["ThingKind_Bird", "ThingKind_Seeds"]]
    private func there(_ id: String) -> There { There(Dwelling.of(id), made[id] ?? Self.wind) }
    private func around(_ id: String, _ at: V3 = V3(30, 0, 30)) -> Around { let p = made[id] ?? Self.wind; var w = Wind(p.country.wind); w.step(1 / 60); var a = Around(wind: w, land: p.land); a.dt = 1 / 60; a.at = at; a.nose = 0; return a }
    private func live(_ t: inout There, _ seconds: Double, _ a: Around) { var a = a; for i in 0..<Int(seconds * 60) { a.t = Double(i) / 60; t.step(a) } }
    private func goings(_ things: [(Int, String, String)], _ going: [String] = [], winter: Double = 0) -> Goings { var g = Goings(); g.things = things.map { Thing(id: $0.0, kind: $0.1, place: $0.2) }; g.going = going.map { .init($0) }; g.cycles["Signal_Winter"] = winter; return g }

    /// Whatever the ontology sends there has a look, and a nest has one everywhere.
    @Test(arguments: ids) func whatCanComeCanBeSeen(_ id: String) {
        let can = Set(Nature.all.homes[id]!.places.values.flatMap(\.kinds)).union(["ThingKind_Nest"]), has = Set(Dwelling.of(id).guests.map(\.kind)); #expect(can.subtracting(has) == Set(Self.waiting[id] ?? [])); #expect(has.subtracting(can).isEmpty)
    }
    /// Shapes of whole triangles, not too many, with marks the shader knows. `There.tell` has room for so many kinds.
    @Test(arguments: ids) func howItIsCut(_ id: String) {
        let d = Dwelling.of(id); #expect(d.guests.count <= There.sets - 2)
        for g in d.guests { let m = g.mesh; #expect(m.indices.count % 3 == 0 && m.indices.count / 3 < 2200 && !m.indices.isEmpty, "\(g.kind) \(m.indices.count / 3)"); #expect(m.vertices.allSatisfy { $0.x.isFinite && $0.ny.isFinite && length($0.p) < 3 && $0.r >= 0 && $0.r <= 4 && $0.b >= 0 && $0.b <= 6 }, "\(g.kind)"); #expect(g.tones.count == 3 && g.idea.split(separator: " ").count <= 12) }
        var t = there(id); t.tell(goings([])); let p = made[id] ?? Self.wind; var drawn = Setting.Drawn(), f = Frame(); if made[id] != nil || id == "wind" { t.tell(around(id), p.country, &drawn, &f); #expect(drawn.told.count == 6 + There.sets * There.tones * 2 && drawn.lists.count == p.there().pieces.count) }
    }
    /// Who was there before is there. Who comes later arrives. What is eaten gets less, leaves something, and then that goes as well.
    @Test func berriesAreEaten() {
        var t = there("wind"); let a = around("wind"), b = (7, "ThingKind_Berries", "PlaceKind_Thicket"); t.tell(goings([b])); #expect(t.all[0].mood == .stays && t.all[0].shows == 1 && t.spot(of: 7) != nil && t.spot(of: 8) == nil)
        t.tell(goings([b, (8, b.1, b.2)])); #expect(t.all[1].mood == .comes); live(&t, 2, a); #expect(t.all[1].mood == .stays && abs(t.all[1].at.y - Self.wind.land.y(t.all[1].at.x, t.all[1].at.z)) < 1e-9)
        var g = goings([b]); g.deeds = [.init("Action_Eat", thing: 7, done: 0.5)]; t.tell(g); live(&t, 0.5, a); #expect(abs(t.all[0].left - 0.575) < 1e-9); t.tell(goings([])); live(&t, 2, a); #expect(t.all.count == 2 && t.all.allSatisfy { $0.mood == .left && $0.left == 0 && $0.shows > 0.9 } && t.spot(of: 7) == nil); live(&t, 65, a); #expect(t.all.isEmpty)
    }
    /// It never gets it: when it lands, whoever was there isn't.
    @Test(arguments: [("wind", "ThingKind_Butterfly", "PlaceKind_Clearing"), ("wind", "ThingKind_Minnow", "PlaceKind_Tarn"), ("marsh", "ThingKind_Bird", "PlaceKind_MossIsland"), ("canyon", "ThingKind_Lizard", "PlaceKind_ThornGarden"), ("tide", "ThingKind_Crab", "PlaceKind_TidalFlats")]) func nobodyGetsThem(_ id: String, _ kind: String, _ place: String) {
        var t = there(id); t.tell(goings([(3, kind, place)])); let was = t.all[0].at; t.leap(at: 3); #expect(t.all[0].mood == .flees); live(&t, 0.7, around(id)); #expect(length(t.all[0].at - was) > 0.35 || t.all[0].shows < 0.1, "\(length(t.all[0].at - was)) \(t.all[0].shows)")
        live(&t, 12, around(id)); #expect(t.all[0].shows > 0.9 && length(t.all[0].at - was) < 3.5); t.tell(goings([])); live(&t, 14, around(id)); #expect(t.all.isEmpty)
    }

    // Weather.

    private func sky(_ id: String, _ going: [String], winter: Double = 0) -> Weather { var t = there(id); t.tell(goings([], going, winter: winter)); t.settle(); return t.weather }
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
    @Test func neverAFlicker() { var t = there("wind"), at: [Double] = [], n = 0; let a = around("wind"); t.tell(goings([], ["Happening_Thunder"])); t.settle(); for i in 0..<(60 * 60) { t.step(a); if t.weather.claps > n { n = t.weather.claps; at.append(Double(i) / 60) } }; #expect(at.count >= 4 && zip(at, at.dropFirst()).allSatisfy { $1 - $0 >= 6.9 }, "\(at)") }
    /// Gusts come where the ontology has wind, and only there.
    @Test func gusts() { func many(_ id: String) -> Int { var t = there(id), n = 0; let a = around(id); t.tell(goings([], ["Happening_Gusts"])); for _ in 0..<900 { t.step(a); n += t.weather.gusts.count }; return n }; #expect(many("wind") >= 3 && many("high") >= 2 && many("marsh") == 0) }
}
