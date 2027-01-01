// Life and looks meet. What the ontology says can be seen is read from the ontology itself, and so are the creatures of its stories.
import Foundation
import Testing
@testable import MorrowBeasts

// ONTOLOGY=<folder> reads another one, such as the next.
private let ontology = ProcessInfo.processInfo.environment["ONTOLOGY"].map { URL(fileURLWithPath: $0) } ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("ontology/samples")
private struct Graph<T: Decodable>: Decodable { let all: [T]; enum Key: String, CodingKey { case all = "@graph" } ; init(from d: Decoder) throws { all = try d.container(keyedBy: Key.self).decode([T].self, forKey: .all) } }
private func things(_ file: String) -> [J] { try! JSONDecoder().decode(Graph<J>.self, from: Data(contentsOf: ontology.appendingPathComponent(file))).all }
/// Every definition of this kind in the samples, without `life:`.
private func defined(_ kind: String) -> [J] { try! FileManager.default.contentsOfDirectory(atPath: ontology.path).filter { $0.hasSuffix(".jsonld") }.sorted().flatMap(things).filter { $0["@type"].text == kind } }
private func name(_ j: J, _ k: String = "@id") -> String { String(j[k].text!.dropFirst(5)) }
/// Whoever lives in a story and has a body.
private func living(_ story: String) -> [String: Components] {
    struct One: Decodable { let id: String?, who: Components?; enum Key: String, CodingKey { case id = "@id", type = "@type", parts = "bodyParts" }; init(from d: Decoder) throws { let c = try d.container(keyedBy: Key.self); id = try c.decodeIfPresent(String.self, forKey: .id); who = try c.decodeIfPresent(String.self, forKey: .type) == "Creature" && c.contains(.parts) ? Components(from: d) : nil } }
    let all = try! JSONDecoder().decode(Graph<One>.self, from: Data(contentsOf: ontology.appendingPathComponent("stories/\(story)"))).all; return Dictionary(all.compactMap { o in o.who.map { (o.id!, $0) } }) { a, _ in a }
}
private let flatLand = Ground { _, _ in 0 }

/// A body as the game would hold it on that day if nothing had pushed it: each measure goes from where it begins to what its sprout says.
private func components(_ b: Body, day: Double, toward goal: Bool = true) -> Components {
    var c = Components(); c.hatched = 0; c.began = -129_600; let u = clamp((day - 0.5) / 9.5), e = 9.5 * (u - u * u / 2), w = clamp(day / 13), size = w < 0.5 ? 2 * w * w : 1 - 2 * (1 - w) * (1 - w); c.traits = ["life:Trait_BodySize": mix(min(0.1, b.size * 0.5), b.size, size), "life:Trait_CoatThickness": b.coat]
    /// The maker reaches its goal on day 10 and the game nearly does, so here it is the maker's share.
    func share(_ half: Double) -> Double { clamp((1 - pow(2, -e / half)) / (1 - pow(2, -4.75 / half))) }
    func measure(_ k: Body.Channel, _ to: Double, _ starts: Double?) -> Double {
        let begins: [Body.Channel: Double] = [.length: 0.05, .width: 0.1, .flatness: 0.1, .joining: 0, .bend: 0, .hardness: 0, .opening: 0.1, .seeing: 0.3, .pupil: 1, .white: 0, .head: 1, .neck: 0]
        if k == .down { return to * (1 - pow(2, -day / 5)) }; guard let s = starts ?? begins[k] else { return to }; return mix(s, to, share(k == .pupil || k == .head ? 28.0 / 24 : 56.0 / 24))
    }
    func channel(_ k: Body.Channel) -> String { "life:Channel_" + k.rawValue.prefix(1).uppercased() + k.rawValue.dropFirst() }
    var body = Components.Part(.init("life:Block_Core", "body", .middle)); body.leaning = b.leaning; for (k, x) in b.levels { body.measures[channel(k)] = measure(k, x, nil); if goal { c.sprouts["Block_Core", default: [:]]["body", default: [:]][channel(k)] = .init(x) } }; c.parts = [body]
    var twice = Set<String>(); for _ in 0..<9 { for p in b.parts where p.mirrored || twice.contains(p.on) { twice.insert(p.id) } }
    for p in b.parts { for side in twice.contains(p.id) ? [Components.Side.original, .mirrored] : [.middle] {
        var q = Components.Part(.init("life:Block_All", p.id, side)); if ["crown", "brow", "muzzle", "back", "underside"].contains(p.on) { q.region = "life:Region_" + p.on.prefix(1).uppercased() + p.on.dropFirst() } else { q.sprout = p.on }; q.along = p.along; q.around = p.around; q.leaning = p.leaning; q.turned = p.turned; q.rolled = p.rolled
        for (k, x) in p.levels { q.measures[channel(k)] = measure(k, x, p.starts[k]); if goal { c.sprouts["Block_All", default: [:]][p.id, default: [:]][channel(k)] = .init(x, starts: p.starts[k]) } }; if let w = p.way { c.went[q.which] = "life:Direction_" + w.rawValue.prefix(1).uppercased() + w.rawValue.dropFirst() }; c.parts.append(q)
    } }
    return c
}

/// Actions of the branch `simulation`, whose ontology isn't here yet. Once it is, this can go.
private let coming: Set<String> = ["Action_LookOut", "Action_Nap", "Action_LieAbout", "Action_KeepAway", "Action_GreetGuest", "Action_LookOn"]

@Suite struct Bridge {
    /// Whatever the ontology says can be seen has a word here, and nothing here is a name it doesn't have.
    @Test func everythingThatShowsHasAWord() {
        let shown = defined("ExpressionDefinition").map { ($0, name($0, "shows")) }; #expect(shown.count > 20)
        for (e, n) in shown { if let t = Components.character[n] { let c = { var c = Components(); c.traits = ["life:" + n: e["inverted"].yes ? 0 : 1]; return c }(); #expect(c.feelings[e["inverted"].yes ? t.low : t.high] == 1, "\(n)") } else { #expect(Components.shown[n] != nil, "nobody draws \(n)") } }
        let names = Set(shown.map(\.1)); for n in Components.shown.keys { #expect(names.contains(n), "\(n) isn't shown by anything") }
        #expect(Set(defined("WarningSignDefinition").map { name($0) }) == Set(Components.shown.keys.filter { $0.hasPrefix("WarningSign") })); #expect(Set(defined("StateDefinition").filter { $0["visible"].yes && $0["describes"].text != "Thing" }.map { name($0) }).subtracting(["State_Intact"]) == Set(Components.shown.keys.filter { $0.hasPrefix("State") }))
        for s in Components.shown where s.key.hasPrefix("WarningSign") { #expect(s.value.warns, "\(s.key)") }
    }
    @Test func everyActionAndEveryMeasureHasAWord() {
        let actions = defined("ActionDefinition").map { name($0) }; #expect(actions.count > 30); for a in actions { #expect(Activity.looks[a] != nil, "nobody draws \(a)") }; for a in Activity.looks.keys { #expect(actions.contains(a) || coming.contains(a), "there is no \(a)") }
        // And each has a play, on whoever does it and on whoever it is done with.
        for a in actions + Performance.idles { for itself in [true, false] { var b = Beast(Grown(Body.samples[0], detail: 0.5), flatLand), n = Now(); n.performance = Performance(a, itself: itself); b.step(1 / 60, 0, n, flatLand); #expect(!b.performing.strange, "nobody plays \(a)") } }
        for c in defined("GrowthChannelDefinition") { let n = name(c).dropFirst(8), w = n.prefix(1).lowercased() + n.dropFirst(); #expect(Body.Channel(rawValue: w) != nil, "nobody draws \(n)") }; for d in defined("DirectionDefinition") { #expect(Body.Way(rawValue: name(d).dropFirst(10).lowercased()) != nil) }
        for r in things("bodies.jsonld").first(where: { $0["@type"].text == "CoreDefinition" })!["coreRegions"].list where r["takesParts"].isNone { var p = Components.Part(.init("B", "x", .middle)); p.region = r["region"].text; var c = Components(); c.hatched = 0; c.parts = [p]; #expect(["crown", "brow", "muzzle", "back", "underside"].contains(c.likeness(at: 0).body.parts[0].on)) }
    }

    /// Teasel has a long neck and six thin legs. Bryony has the same stripes and no legs at all, and was bitten.
    @Test func rain() {
        let who = living("rain.jsonld"), now = 4_924_860.0, teasel = who["life:Teasel"]!, bryony = who["life:Bryony"]!, T = teasel.likeness(at: now), B = bryony.likeness(at: now), t = Grown(T).plan, b = Grown(B).plan
        same(T.day!, .number((now - 2_721_600) / 86400), "days"); #expect(t.legs.count == 6 && t.kind == .walk && t.told && t.legs.filter { $0.s < 0 }.count == 3); #expect(b.legs.isEmpty && b.legless && b.kind == .slither && b.long)
        #expect(t.len[t.NT...].reduce(0, +) > 2 * b.len[b.NT...].reduce(0, +) && t.marking == 0.1 && b.marking == 0.2 && t.eyes.count == 2 && b.eyes.count == 2); #expect(T.body == T.toward, "grown up, it is what it has become")
        #expect(T.body.parts.map(\.id) == ["Block_Face/eye", "Block_Legs/hind-leg", "Block_Legs/alder/1/2/c0+birch/1/2/77/origin/1/First/Mutation_SproutCopy/hind-leg", "Block_Legs/fore-leg", "Block_Legs/nub"]); #expect(T.body.parts.map(\.mirrored) == [true, true, true, true, false])
        same([T.body.parts[3].along, T.body.parts[3].rolled, T.body.parts[3].levels[.bend]!, T.body.parts[0].starts[.width]!], [0.85, 0.5, 0.6, 0.6], "what a part says"); same([T.body.leaning, T.body.levels[.neck]!, T.body.levels[.hue]!], [0.8, 0.8, 0.3], "the body itself")
        // That it is hurt can be seen on it as on anybody, though it has no foot.
        #expect(bryony.feelings[.injury] == 0.7); var z = Beast(Grown(B), flatLand); for i in 0..<120 { z.step(1 / 60, Double(i) / 60, Now(bryony, nil, at: now + Double(i) / 60), flatLand) }; #expect(z.seen.skin.sore > 0.9 && z.seen.skin.soreLeg == -1 && z.seen.skin.torn > 0.3)
        // Wet, they lay everything flat, and shake.
        var wet = teasel; wet.states["life:State_Wetness"] = 0.8; #expect(wet.feelings[.flattened] == 0.8); #expect(Now(wet, nil, at: 600).doing == .shake && Now(wet, nil, at: 603).doing == nil && Now(wet, Activity("life:Action_SeekShelter", from: 590), at: 600).doing == .nap)
    }
    /// Somebody whom nothing has pushed is drawn at every age just as the maker would grow it.
    @Test(arguments: Body.samples.map(\.id)) func growingUp(_ id: String) {
        let b = Body.samples.first { $0.id == id }!, ref = Plan(b)
        for day in [0.0, 0.7, 2, 5, 9, 11, 40] {
            let mine = components(b, day: day).likeness(at: day * 86400), n = "\(id), day \(day): "; var web = grown(b, day: day, ref: ref)
            if day >= 12 { for i in web.parts.indices { web.parts[i].levels[.down]? *= 1 - 0.25 * pow(2, -day / 5) } } // the maker has all of it at once then
            same([mine.body.size, mine.body.coat], [web.size, web.coat], n + "traits", 1e-9); #expect(mine.body.parts.count == web.parts.count)
            func levels(_ l: [Body.Channel: Double]) -> [Double] { Body.Channel.allCases.map { l[$0] ?? -1 } }; same(levels(mine.body.levels), levels(web.levels), n + "the body itself", 1e-9); for (p, q) in zip(mine.body.parts, web.parts) { same(levels(p.levels), levels(q.levels), n + q.id, 1e-9); #expect(p.way == q.way) }
        }
        // And it comes to the same mesh, whatever its parts are called.
        let x = Grown(components(b, day: 2).likeness(at: 172_800)), y = Grown(b, day: 2); #expect(x.solid.indices == y.solid.indices && x.plan.kind == y.plan.kind && x.plan.legs.count == y.plan.legs.count); same(sum(x.solid.corners.flatMap { [Double($0.x), Double($0.y), Double($0.z)] }), .number(sum(y.solid.corners.flatMap { [Double($0.x), Double($0.y), Double($0.z)] })), id, 1e-5)
    }
    /// Nobody knows what a guest grows toward. It is drawn as it is.
    @Test func aGuest() { let b = Body.samples[0], c = components(b, day: 1, toward: false), l = c.likeness(at: 86400); for (k, x) in c.parts[1].measures { #expect(l.toward.parts[0].levels[Body.Channel(rawValue: k.dropFirst(13).prefix(1).lowercased() + k.dropFirst(14))!] == x) }; let g = Grown(l); #expect(g.plan.told && g.solid.corners.count > 1000) }
    /// What food and warmth have made of it stays, also where its genes say otherwise. How it is built goes by its genes.
    @Test func lifeDecides() {
        var c = components(Body.samples[0], day: 20); let w = c.parts[1].which; c.settled[w] = ["life:Channel_Length": 0.9]; c.parts[1].measures["life:Channel_Length"] = 0.9; if w.side == .original { c.parts[2].measures["life:Channel_Length"] = 0.9; c.settled[c.parts[2].which] = ["life:Channel_Length": 0.9] }
        let l = c.likeness(at: 20 * 86400); #expect(l.body.parts[0].levels[.length] == 0.9 && l.toward.parts[0].levels[.length] == Body.samples[0].parts[0].levels[.length])
    }
    /// Nobody lies until day 10 and stands on the next, because a little less has come of it than could have: for its whole life it is built in one way, and has one set of colors.
    @Test(arguments: Body.samples.map(\.id)) func builtOnce(_ id: String) {
        let b = Body.samples.first { $0.id == id }!, g = b.levels[.width] ?? 0.5
        // As it is, and as near as can be to where one build becomes another, with a tenth less of all that grows.
        for a in [Double?.none, 4.45, 1.66] {
            var b = b; if let a { b.levels[.length] = clamp((log(a) - 0.25 + 1.3 * g) / 2.5) }; var built: Set<[Bool]> = [], legs: Set<Int> = [], colors: Set<[Double]> = []
            for day in [0.1, 3, 9.9, 10.1, 11.9, 12.1, 40, 110] {
                var c = components(b, day: day); for i in c.parts.indices { for k in ["life:Channel_Length", "life:Channel_Width"] { if let x = c.parts[i].measures[k] { c.parts[i].measures[k] = x * mix(1, 0.9, clamp(day / 10)); if day >= 10 { c.settled[c.parts[i].which, default: [:]][k] = x * 0.9 } } } }
                let p = Grown(c.likeness(at: day * 86400), detail: 0.5).plan; built.insert([p.long, p.one, p.legless, p.told]); legs.insert(p.legs.count); colors.insert(([p.paint.body, p.paint.second] + p.pool.flatMap { [$0.paint, $0.mark] }).flatMap { [$0.c.x, $0.c.y, $0.c.z] })
            }
            #expect(built.count == 1 && legs.count == 1 && colors.count == 1, "\(id) \(a ?? 0): \(built) \(legs)")
        }
    }
    /// Of a pair of which each went its own way, each is a part of its own, and so is what sits on them.
    @Test func aPairThatCameApart() {
        var c = Components(); c.hatched = 0; var body = Components.Part(.init("Block_Core", "body", .middle)); body.leaning = 0.6; body.measures = ["Channel_Length": 0.5, "Channel_Width": 0.4]; c.parts = [body]
        for side in [Components.Side.original, .mirrored] { var p = Components.Part(.init("Block_Back", "bud", side)); p.region = "Region_Back"; p.along = 0.6; p.around = 0.1; p.leaning = 0.5; p.turned = 0.1; p.measures = ["Channel_Length": 0.5, "Channel_Width": 0.3]; var q = Components.Part(.init("Block_Back", "tip", side)); q.sprout = "bud"; q.along = 1; q.leaning = 0.1; q.measures = ["Channel_Length": 0.4, "Channel_Width": 0.3]; c.parts += [p, q] }
        let even = c.likeness(at: 86400 * 30).body; #expect(even.parts.map(\.id) == ["Block_Back/bud", "Block_Back/tip"] && even.parts.allSatisfy(\.mirrored))
        c.went[.init("Block_Back", "bud", .original)] = "Direction_Spread"; c.went[.init("Block_Back", "bud", .mirrored)] = "Direction_Stretch"; let odd = c.likeness(at: 86400 * 30).body; #expect(odd.parts.map(\.id) == ["Block_Back/bud", "Block_Back/tip", "Block_Back/bud'", "Block_Back/tip'"] && odd.parts.map(\.on) == ["back", "Block_Back/bud", "back", "Block_Back/bud'"] && !odd.parts.contains(where: \.mirrored))
        let P = Grown(c.likeness(at: 86400 * 30)).plan, a = P.pool[P.parts].map(\.at); same([a[0].x, a[0].z], [-a[2].x, a[2].z], "where they sit", 1e-9)
    }
    /// What has joined is drawn as one surface, and what hasn't isn't, however much skin it has.
    @Test func joins() {
        var c = Components(); c.hatched = 0; var body = Components.Part(.init("Block_Core", "body", .middle)); body.leaning = 0.7; body.measures = ["Channel_Length": 0.6, "Channel_Width": 0.4]; c.parts = [body]
        for (i, a) in ["a", "b", "c"].enumerated() { var p = Components.Part(.init("Block_Back", a, .middle)); p.region = "Region_Back"; p.along = 0.3 + 0.2 * Double(i); p.leaning = 0.5; p.measures = ["Channel_Length": 0.5, "Channel_Width": 0.3, "Channel_Flatness": 0.7, "Channel_Joining": 0.9]; c.went[p.which] = "Direction_Spread"; c.parts.append(p) }
        func webs() -> Int { Grown(c.likeness(at: 86400 * 30)).webs.corners.count / 70 }; #expect(webs() == 0); c.joins = [.init(.init("Block_Back", "a", .middle), .init("Block_Back", "b", .middle))]; #expect(webs() == 1)
    }
    @Test func eggs() { var c = components(Body.samples[0], day: 0); c.hatched = nil; c.began = 0; let young = c.likeness(at: 0), ripe = c.likeness(at: 86400 * 1.5); #expect(young.day == nil && young.ripe < 0.75 && ripe.ripe == 1); #expect(Egg(young).shell.crack == 0 && Egg(ripe).shell.crack > 0.5) }
    /// Everybody who lives in a story can be drawn, and lives through its first minute here.
    @Test func everybodyInTheStories() throws {
        var n = 0; for f in try FileManager.default.contentsOfDirectory(atPath: ontology.appendingPathComponent("stories").path).sorted() where f.hasSuffix(".jsonld") {
            for (id, c) in living(f) where !c.parts.isEmpty { n += 1; for age in [0.0, 3, 30] { let s = (c.hatched ?? 0) + age * 86400; var b = Beast(Grown(c.likeness(at: s), detail: 0.5), flatLand); for i in 0..<40 { b.step(1 / 20, Double(i) / 20, Now(c, Activity("Action_Eat", from: s), at: s + Double(i) / 20), flatLand) }; #expect((b.middle.x + b.middle.y + b.middle.z).isFinite, "\(f) \(id)") } }
        }; #expect(n >= 5, "only \(n)"); print("drawn from stories: \(n)")
    }
    /// What isn't a number in what it is given doesn't bring anybody down.
    @Test func badNumbers() { var c = components(Body.samples[0], day: 20); c.parts[1].measures = c.parts[1].measures.mapValues { _ in .nan }; c.parts[0].measures["life:Channel_Length"] = 99; c.states = ["State_Hunger": .nan, "State_Stress": .infinity]; var b = Beast(Grown(c.likeness(at: 20 * 86400)), flatLand); b.step(1 / 60, 0, Now(c, nil, at: 20 * 86400), flatLand); #expect(b.middle.y.isFinite && c.feelings[.hunger] == 0) }
}
