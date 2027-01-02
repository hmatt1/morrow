// Two weeks of somebody's life, with somebody who plays, all the way from a hand to the save and back.
import Foundation
import Testing
import Definitions
import Living
import LivingInGame
import MorrowCore
import Playing

private let begins: Second = 1_775_030_400, berlin = TimeZone(identifier: "Europe/Berlin")!

@Test func aRealOneHatchesLivesAndIsSaved() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "playing-\(UUID().uuidString)"); defer { try? FileManager.default.removeItem(at: folder) }
    let p = Player(in: folder, zone: berlin, seed: 5)
    // It lies in the grass of whichever country it is, and wants to be tapped. With the twelfth tap it comes out.
    var chapters: [String] = []
    try await p.visit(.init(at: begins, seconds: 480)) { p, _ in let c = "\(p.scene.chapter)".prefix { $0 != "(" }; if chapters.last != String(c) { chapters.append(String(c)) } }
    #expect(chapters == ["egg", "hatching", "there", "living"], "\(chapters)")
    #expect(p.being?.name == "Moss" && p.scene.kept.awaited.isEmpty && p.scene.figure?.out == true)
    let id = p.being!.id
    for (day, hour) in [(0, 11), (1, 1), (1, 11), (3, 1)] { try await p.visit(.init(at: begins + Second(day * 86_400 + hour * 3600), seconds: 215)) }
    let b = try #require(p.being)
    #expect(b.id == id && b.name == "Moss" && b.death == nil && b.signs.isEmpty && p.lost.isEmpty)
    #expect(p.log.contains { $0.says.hasSuffix(" eats.") }, "\(p.log.map(\.says))")
    #expect(p.log.contains { $0.says.contains("leans into your hand") })
    #expect(Pages.words.days(b, now: p.seen.now).count >= 3 && p.outside?.glimpses.isEmpty == false && p.seen.family.count == 1)
    // Nobody comes any more: the phone is told when it can't wait.
    #expect(p.calls.allSatisfy { $0.at > p.seen.now })
    print("seen doing it for \(p.shownDoing) s, on the way for \(p.onTheWay) s")
}

/// The beginning as it really is, in each of the ten countries: from finding an egg to giving somebody a name, through Encounter and Keeper as in the app.
@Test func theBeginningInAllTenCountries() async throws {
    var played: [String: Int] = [:]
    for seed in 1...60 where played.count < 10 {
        let life = try Lived(now: begins, zone: berlin, seed: seed), id = life.seen.beings[0].id, country = life.seen.goesOn(in: "nowhere", parted: [])
        if played[country] != nil { continue }
        let first = Beginning.of(country), k = Keeper(life); var s = Encounter(World(Place.make(country)), life.seen.there(country)), now = life.seen.now, said: [String] = [], chapters: [String] = []
        #expect(s.world.place.country.id == country && s.who?.id == id && s.who?.place == first.place, "\(country): \(s.who?.place ?? "nobody")")
        func grow() async { for n in s.needs { if let f = await k.form(of: n.id) { s.grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } } }
        func lives(_ seconds: Int, _ deed: Deed? = nil) async {
            if let deed { for r in s.act(deed, now: now) { await k.ask(r) } }
            for _ in 0..<seconds {
                now += 1; for r in s.asks(now: now) { await k.ask(r) }; s.tell(await k.live(until: now).there(country)); await grow(); for _ in 0..<10 { s.step(1 / 10) }
                if said.last != s.line.spoken { said.append(s.line.spoken) }; let c = "\(s.chapter)"; if chapters.last != c { chapters.append(c) }
            }
        }
        await grow(); await k.ask(.comes(at: now)); await lives(3)
        #expect(s.chapter == .egg(0) && s.line.isEmpty && s.line.spoken == first.found[0] && s.offers() == [.knock], "\(country): \(s.chapter) \(s.line)")
        let lay = s.figure!.at; #expect(hypot(lay.x - first.x, lay.z - first.z) < 0.1, "\(country): it lies at \(lay)")
        // Tapped a few times and left alone it waits, as it is. Then until it opens: twelve times in all, and life has heard of each.
        for _ in 0..<4 { await lives(1, .knock) }; await lives(60); #expect(s.chapter == .egg(4) && abs((s.who?.states["State_Incubation"] ?? 0) - 4.0 / 12) < 1e-6, "\(country): \(s.chapter) \(s.who?.states ?? [:])")
        var took = 0; while took < 30, s.who?.hatched == nil { await lives(1, .knock); took += 1 }; #expect((8...10).contains(took), "\(country): \(took) s, \(chapters)"); await lives(8)
        #expect(s.figure?.out == true && s.chapter == .there && s.offers() == [.nameIt], "\(country): \(chapters)")
        await k.ask(.name("Moss", for: id, at: now)); s.met(); await lives(75)
        #expect(s.chapter == .living && s.line.name == "Moss" && s.who?.line?.hasPrefix("Line_") == true && s.who?.death == nil, "\(country): \(s.line)")
        // Its first day goes on as any other: a hand on it is a hug again, and the country's own word does something there.
        await lives(5, .touch); #expect(s.who?.activity?.action == "Action_Cuddle", "\(country): \(String(describing: s.who?.activity))"); await lives(3, .letGo); await lives(70, .happen(nil))
        #expect(await k.lost.isEmpty); #expect(said.count >= 5, "\(said)"); played[country] = took
    }
    #expect(Set(played.keys) == Set(Beginning.all.keys), "\(played)"); print("seen doing: after so many seconds more: \(played.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" })")
}

/// As the app runs it, sixty times a second: how long it goes on shaking after the last tap until life has said who comes out. Nobody is to wait for that.
@Test(arguments: [0.1, 0.35, 1.3]) func theLastTapIsTheLast(_ every: Double) async throws {
    for seed in [2, 5, 9] {
        let life = try Lived(now: begins, zone: berlin, seed: seed), id = life.seen.beings[0].id, country = life.seen.goesOn(in: "nowhere", parted: []), k = Keeper(life); var s = Encounter(World(Place.make(country)), life.seen.there(country)), t = 0.37, lived = life.seen.now, next = 1.2, last: Double?, out: Double?, out_: [Request] = [.comes(at: life.seen.now)], sent = 0.0
        for n in s.needs { if let f = await k.form(of: n.id) { s.grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } }; let zero = life.seen.now
        while t < 40, out == nil {
            t += 1 / 60; let now = zero + Second(t); s.step(1 / 60); if last == nil, t >= next { next += every; out_ += s.act(.knock, now: now); if case .hatching = s.chapter { last = t } }
            if !out_.isEmpty || now > lived || s.waits { out_ += s.asks(now: now); for r in out_ { sent += r.howWell ?? 0; await k.ask(r) }; out_ = []; lived = now; s.tell(await k.live(until: await k.soon(now, waits: s.waits)).there(country)); for n in s.needs { if let f = await k.form(of: n.id) { s.grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } } }
            if s.figure?.out == true { out = t }
        }
        let waits = try #require(out, "\(country): nobody came out. \(s.chapter), \(s.who?.states ?? [:])") - last!; #expect(waits < 1.3 && abs(sent - 1) < 1e-9 && s.who?.id == id, "every \(every) s, \(country): \(waits) s, \(sent)"); print("seen doing: opens \(String(format: "%.2f", waits)) s after the last tap, one every \(every) s"); #expect(await k.lost.isEmpty)
    }
}

/// After a goodbye there is another egg somewhere. One goes there, and it can wait.
@Test func theNextOne() async throws {
    let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Tests/LivingTests/Golden/goodbye.json")
    let old = try Household(Definitions.rules.get(), Definitions.texts.get(), world: JSON(reading: [UInt8](Data(contentsOf: file)))["begins"])
    var life = try Lived(saved: Data(old.saved), zone: berlin); let id = life.seen.beings[0].id
    for _ in 0..<(24 * 30) where life.seen.beings[0].death == nil { life.live(until: life.seen.now + 3600) }
    let k = Keeper(life); var s = Encounter(World(Place.make("wood")), life.seen.there("wood")), now = life.seen.now
    #expect(s.chapter == .gone(old: true) && life.seen.goesOn(in: "wood", parted: []) == "wood")
    await k.ask(.comes(at: now)); let asked = s.act(.part, now: now); #expect(asked.map(\.kind) == [.finds]); for r in asked { await k.ask(r) }
    var seen = life.seen; for _ in 0..<5 { now += 1; seen = await k.live(until: now) }
    let next = seen.goesOn(in: "wood", parted: s.kept.parted), egg = try #require(seen.beings.first { $0.death == nil })
    #expect(egg.id != id && egg.hatched == nil && seen.lives(in: next) && Beginning.all[next] != nil)
    s = Encounter(World(Place.make(next)), seen.there(next), kept: s.kept)
    #expect(s.chapter == .egg(0) && s.line.spoken == Beginning.of(next).next[0], "\(next): \(s.line)"); #expect(await k.lost.isEmpty)
}
