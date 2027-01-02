// What the game holds in its hand: asking, receipts, saves of any age, and what would be.
import Foundation
import Testing
import Definitions
import Living

private let day0 = 1_775_030_400  // eight in the morning of the first of April 2026
/// Somebody who has just hatched in Wind country, with a ball, a blanket and a box: a world that was set up, because nobody can ask for that.
private func begun(_ seed: Int = 7, _ name: String = "gentle") throws -> Household {
    try Household(rules, texts, world: changed(golden(name).recorded["begins"], ["components", "Origin", "0", "seed"]) { _ in .int(seed) })
}
/// An egg that somebody has just found, as an app begins.
private func found(_ seed: Int, isCalm: Bool = false) throws -> Household {
    try Household(Definitions.rules(isCalm: isCalm), texts, start, Beginning(seed: seed, createdAt: day0, worldKey: "world-\(seed)", secret: "secret"), isCalm: isCalm)
}
/// Holds it until somebody comes out, and says for how many seconds that was.
@discardableResult private func hold(_ home: Household) throws -> Int {
    let egg = try #require(home.shown.beings.first { $0.hatched == nil && $0.death == nil }), from = home.now
    home.ask(Wish(id: "hold-\(from)", at: from + 1, kind: .act, act: "Action_WarmEgg", other: egg.id))
    while home.now < from + 1800, home.shown.beings.contains(where: { $0.id == egg.id && $0.hatched == nil }) { home.live(until: home.now + 1) }
    return home.now - from
}
private func act(_ id: String, _ act: String, at: Int, other: Int? = nil, thing: String? = nil, which: Int? = nil) -> Wish { Wish(id: id, at: day0 + at, kind: .act, act: act, other: other, thing: thing, which: which) }

@Test func somebodyIsThere() throws {
    let home = try begun(), seen = home.shown, pet = try #require(seen.beings.first)
    #expect(seen.beings.count == 1 && pet.hatched == day0 && pet.death == nil && pet.signs.isEmpty)
    #expect(pet.stage.hasPrefix("LifeStage_") && pet.place == "PlaceKind_Den" && seen.things.count == 3)
    #expect(pet.states.keys.allSatisfy { rules.isVisible($0) } && !pet.states.isEmpty, "only what can be seen of it: \(pet.states.keys)")
    let body = try #require(home.body(of: pet.id))
    #expect(body.parts.count > 5 && body.parts.contains { $0.region == nil && $0.sprout == nil } && !body.sprouts.isEmpty)
}

@Test func aWishIsDoneInItsSecond() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    home.ask(act("hold", "Action_Cuddle", at: 100, other: pet))
    home.live(until: day0 + 100)
    #expect(home.shown.applied.isEmpty && home.shown.beings[0].activity?.action != "Action_Cuddle")
    home.live(until: day0 + 101)
    #expect(home.shown.applied == ["hold"])
    let doing = home.shown.beings[0].activity
    #expect(doing?.action == "Action_Cuddle" && doing?.doer == Shown.player && doing?.other == pet && doing?.began == day0 + 100)
    // The same one again does nothing, before and after a save.
    home.ask(act("hold", "Action_Cuddle", at: 100, other: pet))
    home.live(until: day0 + 400)
    let again = try Household(rules, texts, saved: home.saved, isCopy: true)  // and nobody has gone meanwhile
    again.ask(act("hold", "Action_Cuddle", at: 401, other: pet))
    again.ask(Wish(id: "enough", at: day0 + 402, kind: .stop, act: "Action_Cuddle", other: pet))
    again.live(until: day0 + 410)
    #expect(again.shown.applied == ["hold", "enough"])
    #expect(again.shown.outcomes.contains { $0.action == "Action_Cuddle" && $0.end == "Completed" && $0.at == day0 + 402 })
    #expect(again.shown.beings[0].activity?.action != "Action_Cuddle")
}

@Test func livingAtOnceIsTheSame() throws {
    func asked(_ home: Household) {
        let pet = home.shown.beings[0].id
        for (i, one) in ["Action_Cuddle", "Action_Feed", "Action_RaiseHand", "Action_Praise", "Action_BrushCoat", "Action_PlayCatch", "Action_Nonsense"].enumerated() {
            home.ask(act("wish-\(i)", one, at: 300 + i * 400, other: pet, thing: one == "Action_Feed" ? "ThingKind_Apple" : one == "Action_BrushCoat" ? "ThingKind_Brush" : nil))
        }
        home.ask(Wish(id: "name", at: day0 + 20, kind: .name, other: pet, name: "Käfer"))
    }
    let once = try begun(), pieces = try begun()
    asked(once); asked(pieces)
    once.live(until: day0 + 40_000)
    var closed = pieces
    for at in stride(from: 11, through: 40_000, by: 311) + [40_000] { closed.live(until: day0 + at); if at % 5 == 0 { closed = try Household(rules, texts, saved: closed.saved, isCopy: true) } }
    #expect(once.saved == closed.saved)
    #expect(once.shown == closed.shown && once.shown.beings[0].name == "Käfer" && once.shown.applied.count == 8)
}

private func goes(_ id: String, at: Int) -> Wish { Wish(id: id, at: day0 + at, kind: .goes) }
private func comes(_ id: String, at: Int) -> Wish { Wish(id: id, at: day0 + at, kind: .comes) }
/// Since when the one who plays has been there, as the world has it.
private func since(_ home: Household) throws -> Int? { try JSON(reading: home.saved)["world"]["components"]["Presence"].record.values.first?["cameSecond"].int }
private func doing(_ home: Household) throws -> String? { try JSON(reading: home.saved)["world"]["components"]["CurrentActivity"].record.values.map { $0["currentActivity"]["action"] }.first { $0.text == "Action_LookOn" }?.text }

/// Whoever is there and does nothing looks on. Whoever goes is nowhere, and what they were doing ends.
@Test func comingAndGoing() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    home.live(until: day0 + 62)
    #expect(try home.isSomebodyThere && since(home) == 0 && doing(home) != nil)
    #expect(home.shown.outcomes.isEmpty, "that somebody looks on is nothing to show")
    home.ask(act("hold", "Action_Cuddle", at: 100, other: pet)); home.ask(goes("bye", at: 200))
    home.live(until: day0 + 210)
    #expect(try !home.isSomebodyThere && since(home) == nil && doing(home) == nil)
    #expect(home.shown.outcomes.contains { $0.action == "Action_Cuddle" && $0.end == "Completed" })
    home.ask(comes("hello", at: 5000))
    home.live(until: day0 + 5010)
    #expect(try home.isSomebodyThere && since(home) == 5000 && doing(home) != nil)
    #expect(home.shown.applied == ["hold", "bye", "hello"])
    // Whoever does something is there, also if they never said that they come.
    home.ask(goes("bye again", at: 6000)); home.ask(act("again", "Action_Praise", at: 7000, other: pet))
    home.live(until: day0 + 7010)
    #expect(try home.isSomebodyThere && since(home) == 7000)
}

// ---- Beginning ----

/// Where it lies is drawn, and so is who is in it. It is as far along as after a day, waits for hands, and a few minutes in them are enough.
@Test func anEggInTheGrass() throws {
    var countries: [String: Int] = [:]
    for seed in 1...60 where countries.count < 10 {
        let home = try found(seed), egg = try #require(home.shown.beings.first), kind = try #require(home.shown.family.first?.home)
        if countries[kind] != nil { continue }
        countries[kind] = seed
        #expect(home.shown.beings.count == 1 && egg.hatched == nil && egg.stage == "LifeStage_RipeEgg" && egg.activity == nil && home.now == day0 + 2)
        #expect(egg.place == rules.eggLies(in: kind) && egg.line != nil && home.shown.things.allSatisfy { $0.place == egg.place } && home.shown.things.count == 3)
        #expect(Set(egg.states.keys) == ["State_Incubation"] && abs(egg.states["State_Incubation"]! - 0.56) < 0.02, "\(egg.states)")
        let took = try hold(home), pet = home.shown.beings[0]
        #expect(took > 120 && took < 600 && pet.hatched != nil && pet.stage == "LifeStage_Newborn" && pet.states["State_Incubation"] == nil && pet.line == egg.line, "\(kind): \(took) s")
        #expect(home.shown.outcomes.contains { $0.action == "Action_WarmEgg" && $0.end == "Interrupted" })
    }
    #expect(countries.count == 10, "\(countries)")
}

/// Let go too early it waits, for as long as it has to, and nothing comes to it.
@Test func anEggWaits() throws {
    let home = try found(3), egg = home.shown.beings[0].id
    home.ask(act("touch", "Action_WarmEgg", at: 10, other: egg)); home.ask(Wish(id: "let go", at: day0 + 70, kind: .stop, act: "Action_WarmEgg", other: egg)); home.ask(goes("bye", at: 100))
    home.live(until: day0 + 6 * 86_400)
    let still = home.shown.beings[0]
    #expect(still.hatched == nil && still.death == nil && still.signs.isEmpty && still.ails.isEmpty && still.states["State_Incubation"]! > 0.95)
    #expect(home.diary(of: egg).count == 6 && home.diary(of: egg).dropFirst().allSatisfy { $0.lines.count == 1 }, "\(home.diary(of: egg).map { $0.lines.map(\.text) })")
    let again = try Household(rules, texts, saved: home.saved)
    again.ask(Wish(id: "hello", at: again.now + 5, kind: .comes)); again.live(until: again.now + 7)
    #expect(try hold(again) < 90, "it was ready long ago, and only wanted somebody")
}

/// Once nobody lives there any more somebody finds another one. Until then there is none, however often one looks.
@Test func anotherEgg() throws {
    let home = try begun(2, "goodbye"), old = home.shown.beings[0].id, from = home.now
    home.ask(Wish(id: "too early", at: from + 5, kind: .finds))
    for day in 1...30 where home.shown.beings.allSatisfy({ $0.death == nil }) { home.live(until: from + day * 86_400) }
    #expect(home.shown.beings.count == 1 && home.shown.beings[0].death != nil && home.shown.beings[0].death?.illness == nil, "\(home.shown.beings.map(\.death))")
    home.ask(Wish(id: "comes", at: home.now + 5, kind: .comes)); home.ask(Wish(id: "looks", at: home.now + 10, kind: .finds))
    home.live(until: home.now + 20)
    let egg = try #require(home.shown.beings.first { $0.death == nil })
    #expect(egg.id != old && egg.hatched == nil && home.shown.beings.count == 2 && home.shown.applied.suffix(2) == ["comes", "looks"])
    try hold(home)
    #expect(home.shown.beings.first { $0.id == egg.id }?.hatched != nil)
    home.ask(Wish(id: "again", at: home.now + 1, kind: .finds)); home.live(until: home.now + 5)
    #expect(home.shown.beings.count == 2)
    #expect(home.diary(of: egg.id).isEmpty && !home.diary(of: old).isEmpty)
}

/// Threads beside the main one have 512 KB of stack on a phone, and life is lived on those. It needs about a tenth of that, and has to do with half.
@Test func aSmallStackIsEnough() throws {
    final class Held: @unchecked Sendable { var seen = 0, trouble: (any Error)?; let done = DispatchSemaphore(value: 0) }
    let held = Held(), thread = Thread {
        do {
            let home = try begun(11, "two-in-winter")
            home.live(until: home.now + 90_000)
            let again = try Household(rules, texts, saved: home.saved)
            again.live(until: again.now + 3600)
            held.seen = again.shown.beings.compactMap { again.body(of: $0.id) }.count
        } catch { held.trouble = error }
        held.done.signal()
    }
    thread.stackSize = 256 * 1024
    thread.start(); held.done.wait()
    #expect(held.trouble == nil && held.seen == 2)
}

/// Calling it, and asking for what there is only in this country.
@Test func calling() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    func ends(_ act: String) -> String? { home.shown.outcomes.last { $0.action == act }?.end }
    home.ask(goes("bye", at: 50)); home.ask(act("call", "Action_Call", at: 100, other: pet))
    home.live(until: day0 + 110)
    #expect(ends("Action_Call") == "Completed" && home.isSomebodyThere)
    home.ask(act("wind", "Action_CallTheWind", at: 200, other: pet))
    home.live(until: day0 + 203)
    let blows = home.shown.heard.values.map { $0["Signal_Gust"] ?? 0 }.max() ?? 0
    home.live(until: day0 + 230)
    #expect(ends("Action_CallTheWind") == "Completed" && home.shown.applied.contains("wind") && blows > 0.5, "\(home.shown.outcomes) \(blows)")
    // There is no sea here to ask.
    home.ask(act("wave", "Action_CallAWave", at: 300, other: pet))
    home.live(until: day0 + 302)
    #expect(ends("Action_CallAWave") == "Failed" && home.shown.applied.contains("wave"))
}

/// A founder comes of one of the lines there are in its country, and that is still known later.
@Test func whatLineItIsOf() throws {
    var all: Set<String> = []
    for seed in 1...12 {
        let home = try found(seed), line = try #require(home.shown.beings[0].line)
        #expect(line.hasPrefix("Line_"))
        all.insert(line)
        if seed < 3 { #expect(try Household(rules, texts, saved: home.saved).shown.beings[0].line == line) }
    }
    #expect(all.count > 4, "\(all)")
}

/// An app that is closed from outside never says that anybody goes. Whoever opens it again finds that they had.
@Test func closedWithoutAWord() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    home.ask(act("hold", "Action_Cuddle", at: 100, other: pet))
    home.live(until: day0 + 400)
    let again = try Household(rules, texts, saved: home.saved)
    again.live(until: day0 + 4000)
    #expect(try !again.isSomebodyThere && since(again) == nil && again.shown.beings[0].activity?.doer != Shown.player)
    // So it is with a save that doesn't know yet that anybody comes and goes, and has them standing where they were last.
    var older = changed(try JSON(reading: home.saved), ["world", "components"]) { .record($0.record.filter { $0.key != "Presence" }) }
    older = changed(older, ["isSomebodyThere"]) { _ in .flag(false) }
    let opened = try Household(rules, texts, saved: text(older)); opened.live(until: day0 + 4000)
    #expect(try since(opened) == nil)
    // Once somebody has gone, opening it again changes nothing.
    #expect(try Household(rules, texts, saved: again.saved).saved == again.saved)
}

@Test func whatIsNotThereIsBrought() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    #expect(!home.shown.things.contains { $0.kind == "ThingKind_Apple" })
    home.ask(act("eat", "Action_Feed", at: 50, other: pet, thing: "ThingKind_Apple"))
    home.live(until: day0 + 53)
    #expect(home.shown.things.contains { $0.kind == "ThingKind_Apple" })
    #expect(home.shown.beings[0].activity?.action == "Action_Feed" || home.shown.outcomes.contains { $0.action == "Action_Feed" })
    // What nobody knows here comes to nothing, and is never lost without a word.
    home.ask(act("no", "Action_CountrysWord", at: 60, other: pet))
    home.live(until: day0 + 62)
    #expect(home.shown.applied.contains("no") && home.shown.outcomes.contains { $0.action == "Action_CountrysWord" && $0.end == "Failed" })
}

@Test func aWeekAwayAndMore() throws {
    let home = try begun()
    home.ask(goes("bye", at: 60))
    home.live(until: day0 + 11 * 86_400)
    #expect(home.shown.now == day0 + 11 * 86_400, "nobody is there who could confirm it, so it goes on")
    let pet = home.shown.beings[0]
    #expect(pet.death == nil, "nobody dies of what nobody has seen")
    let hunger = try #require(pet.ails.first { $0.sign == "WarningSign_Listless" })
    #expect(!hunger.seen && pet.signs.contains("WarningSign_Listless"))
    home.ask(Wish(id: "saw", at: home.now, kind: .saw, other: pet.id, illness: hunger.illness, since: hunger.since))
    home.live(until: home.now + 2)
    #expect(home.shown.beings[0].ails.first { $0.sign == "WarningSign_Listless" }?.seen == true)
    #expect(home.diary(of: pet.id).count >= 10 && pet.experiences.contains { $0.says != nil })
    // And now it can, if nobody does anything about it.
    home.live(until: home.now + 5 * 86_400)
    #expect(home.shown.beings[0].death?.illness == hunger.illness)
    home.live(until: home.now + 86_400)
    #expect(home.shown.beings[0].activity == nil)
}

@Test func aClockThatGoesBack() throws {
    let home = try begun()
    home.live(until: day0 + 5000)
    let text = home.saved
    home.live(until: day0 + 1000)
    #expect(home.saved == text && home.shown.now == day0 + 5000)
}

/// What would be if nobody came is lived by a copy (section 6). If nobody comes, it comes true.
@Test func aCopyKnowsWhatWouldBe() throws {
    let home = try begun(3)
    home.ask(goes("bye", at: 3600))
    home.live(until: day0 + 7200)
    let before = home.saved, ahead = try Household(rules, texts, saved: before, isCopy: true)
    ahead.live(until: day0 + 4 * 86_400)
    #expect(home.saved == before && ahead.shown.beings[0].signs.contains("WarningSign_Listless"), "nobody feeds it for four days")
    home.live(until: day0 + 4 * 86_400)
    #expect(home.saved == ahead.saved)
}

/// Whoever is only praised, or sees a raised hand, goes on with their own.
@Test func whatItDoesIsItsOwn() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    home.live(until: day0 + 200)
    for s in stride(from: 200, to: 900, by: 50) {
        home.ask(act("hand-\(s)", "Action_RaiseHand", at: s, other: pet)); home.live(until: day0 + s + 2)
        #expect(home.shown.beings[0].activity?.action != "Action_RaiseHand")
    }
    home.ask(act("hold", "Action_Cuddle", at: 950, other: pet)); home.live(until: day0 + 952)
    #expect(home.shown.beings[0].activity?.doer == Shown.player)
}

/// How it looked at each age is kept, and can be looked at again as it was, also after a save.
@Test func itsLooksAreKept() throws {
    let home = try begun(4), id = home.shown.beings[0].id
    var then: [Int: ShownBody] = [:]
    for day in [1, 3, 7, 14] { home.live(until: day0 + day * 86_400 + 1); then[day] = home.body(of: id) }
    home.live(until: day0 + 20 * 86_400)
    let looks = home.shown.beings[0].looks, again = try Household(rules, texts, saved: home.saved)
    #expect(looks.map { ($0.at - day0) / 86_400 } == [0, 1, 3, 7, 14, 19] && looks.first?.stage == "LifeStage_Newborn" && looks.last?.stage == "LifeStage_Adult")
    for (day, was) in then {
        let now = try #require(again.body(of: id, at: day0 + day * 86_400))
        #expect(now.at == day0 + day * 86_400 && now.parts.count == was.parts.count)
        for (a, b) in zip(now.parts, was.parts) { #expect(a.which == b.which && a.measures.allSatisfy { abs($1 - b.measures[$0]!) < 0.001 }, "day \(day)") }
    }
    let between = try #require(home.body(of: id, at: day0 + 5 * 86_400)), size = "Trait_BodySize"
    let ends = [then[3]!.traits[size]!, then[7]!.traits[size]!]
    #expect(ends[0] != ends[1] && between.traits[size]! > ends.min()! && between.traits[size]! < ends.max()!)
}

@Test func aCalmWorldStaysOne() throws {
    let calm = try Definitions.rules(isCalm: true), home = try found(2, isCalm: true)
    try hold(home)
    home.ask(goes("bye", at: 3600))
    home.live(until: day0 + 15 * 86_400)
    let again = try Household({ try Definitions.rules(isCalm: $0) }, texts, saved: home.saved)
    #expect(again.isCalm && again.life.rules === calm && again.saved == home.saved)
    #expect(again.shown.beings[0].ails.isEmpty && again.shown.beings[0].signs.isEmpty)
}

// ---- Saves of any age ----

private func changed(_ value: JSON, _ path: [String], _ change: (JSON) -> JSON) -> JSON {
    guard let first = path.first, case .record(var r) = value else { return change(value) }
    r[first] = changed(r[first] ?? .null, Array(path.dropFirst()), change)
    return .record(r)
}
private func without(_ value: JSON, _ name: String) -> JSON {
    switch value {
    case .record(let r): .record(r.filter { $0.key != name }.mapValues { without($0, name) })
    case .list(let l): .list(l.map { without($0, name) })
    default: value
    }
}
private func text(_ value: JSON) -> [UInt8] { var out = Written(); out.put(value); return out.bytes }

@Test func aSaveFromLaterIsNotTouched() throws {
    let later = changed(try JSON(reading: begun().saved), ["form"]) { _ in .int(Household.form + 1) }
    #expect(throws: Household.Trouble.newer(Household.form + 1)) { try Household(rules, texts, saved: text(later)) }
}

/// SIMULATION.md section 14: what an older save doesn't have yet is filled in as it is read.
@Test func whatAnOlderSaveLacksIsFilledIn() throws {
    let life = try golden("two-in-winter").live(rules, at: [50_000]) { _, _ in }
    let whole = try JSON(reading: life.text), older = without(without(whole, "localDay"), "apartSecond")
    let read = try JSON(reading: Stepper(rules, saved: older).text)
    for pet in whole["components"]["Hatching"].record.keys {
        #expect(read["components"]["Hatching"][pet]["localDay"] == whole["components"]["Hatching"][pet]["localDay"])
        let was = whole["components"]["Relations"][pet]["relations"].list, now = read["components"]["Relations"][pet]["relations"].list
        #expect(!was.isEmpty && now.map { $0["localDay"] } == was.map { $0["localDay"] } && now.map { $0["apartSecond"] } == was.map { $0["togetherSecond"] })
    }
}

/// What this version has no words for is put aside, and stays there letter for letter for a version that knows it.
@Test func whatNobodyKnowsIsKept() throws {
    let life = try golden("gentle").live(rules, at: [20_000]) { _, _ in }
    let whole = try JSON(reading: life.text), pet = whole["components"]["CreatureKind"].record.keys.first!
    var strange = changed(whole, ["components", "StateLevels", pet, "stateLevels", "State_Homesick"]) { _ in .number(0.25) }
    strange = changed(strange, ["components", "Impressions", pet, "impressions"]) { .list($0.list + [.record(["cue": .text("Action_Yodel"), "dimension": .text("Dimension_Fun"), "how": .text("Lived"), "asPartner": .flag(false), "goodFading": .number(1), "goodLasting": .number(0), "badFading": .number(0), "badLasting": .number(0), "lastSecond": .int(9)])]) }
    strange = changed(strange, ["components", "Horoscope"]) { _ in .record([pet: .record(["sign": .text("Otter")])]) }
    let opened = try Stepper(rules, saved: strange), aside = try JSON(reading: opened.text)["components"]["Unfamiliar"][pet]["unknowns"].list
    #expect(Set(aside.compactMap { $0["unknownName"].text }) == ["State_Homesick", "Action_Yodel", "Horoscope"])
    #expect(aside.first { $0["unknownName"].text == "State_Homesick" }?["content"].text == "0.25")
    // Nothing else is another life for it, and it is still there much later.
    let plain = try Stepper(rules, saved: whole)
    opened.advance(to: 60_000); plain.advance(to: 60_000)
    let later = try JSON(reading: opened.text)
    #expect(later["components"]["Unfamiliar"][pet]["unknowns"].list.count == 3)
    #expect(changed(later, ["components", "Unfamiliar"]) { _ in .null } == changed(try JSON(reading: plain.text), ["components", "Unfamiliar"]) { _ in .null })
}

/// What the first build on a phone has written is opened by this one, and life goes on: some names have become others since.
@Test func aSaveOfTheFirstBuild() throws {
    let home = try Household(rules, texts, saved: file("36a1460.save")), pet = home.shown.beings[0], from = home.now
    #expect(home.shown.beings.count == 1 && pet.hatched != nil && pet.death == nil && home.shown.family[0].home == "HomeKind_Wind" && !home.diary(of: pet.id).isEmpty)
    home.ask(Wish(id: "hello", at: from + 10, kind: .comes)); home.ask(Wish(id: "hold", at: from + 20, kind: .act, act: "Action_Cuddle", other: pet.id))
    home.ask(Wish(id: "wind", at: from + 600, kind: .act, act: "Action_CallTheWind", other: pet.id)); home.ask(Wish(id: "bye", at: from + 900, kind: .goes))
    home.live(until: from + 630)
    #expect(home.shown.outcomes.contains { $0.action == "Action_CallTheWind" && $0.end == "Completed" }, "\(home.shown.outcomes)")
    home.live(until: from + 5 * 86_400)
    #expect(home.shown.beings[0].death == nil && home.diary(of: pet.id).count >= 14)
    #expect(try Household(rules, texts, saved: home.saved).saved == home.saved)
}

/// And what build 37 has written (`7481760`), which had no customs yet and kept a founder's line beside the world. Somebody is wrapped up in it.
@Test func aSaveOfBuild37() throws {
    let was = try JSON(reading: file("7481760.save")), home = try Household(rules, texts, saved: file("7481760.save")), pet = home.shown.beings[0], from = home.now
    #expect(pet.name == "Moss" && pet.line != nil && pet.line == was["lines"][String(pet.id)].text && home.diary(of: pet.id).count == 2)
    #expect(was["world"]["components"]["AfterEffects"]["0"]["afterEffects"].list.contains { $0["action"].text == "Action_WrapUp" })
    home.ask(Wish(id: "hello", at: from + 10, kind: .comes)); home.ask(Wish(id: "up", at: from + 20, kind: .lifts, which: home.shown.things.first { $0.kind == "ThingKind_Ball" }!.id)); home.ask(Wish(id: "down", at: from + 25, kind: .lays, which: home.shown.things.first { $0.kind == "ThingKind_Ball" }!.id, place: pet.place))
    home.live(until: from + 27)
    #expect(try answer(home, "down").end == "Completed")
    home.ask(Wish(id: "bye", at: from + 900, kind: .goes)); home.live(until: from + 5 * 86_400)
    #expect(home.shown.beings[0].death == nil && home.shown.beings[0].line == pet.line && home.diary(of: pet.id).count >= 6)
    let customs = try JSON(reading: home.saved)["world"]["components"]["Customs"][String(pet.id)]["customs"].list
    #expect(!customs.isEmpty, "it gets into the way of things from now on")
    #expect(try Household(rules, texts, saved: home.saved).saved == home.saved)
}

/// Whoever is in a place that nobody knows here can't live. That is said, and nothing falls over.
@Test func aPlaceNobodyKnows() throws {
    let whole = try JSON(reading: begun().saved), kinds = whole["world"]["components"]["PlaceKind"].record.keys.sorted()
    var strange = changed(whole, ["rules"]) { _ in .text("the rules of next year") }
    for id in kinds { strange = changed(strange, ["world", "components", "PlaceKind", id, "placeKind"]) { _ in .text("PlaceKind_Moon") } }
    #expect(throws: Unreadable.self) { try Household(rules, texts, saved: text(strange)) }
}

/// As soon as a version knows the word again, what was put aside goes back to where it was.
@Test func whatIsKnownAgainComesBack() throws {
    let life = try golden("gentle").live(rules, at: [20_000]) { _, _ in }
    let whole = try JSON(reading: life.text), pet = whole["components"]["CreatureKind"].record.keys.first!
    let level = whole["components"]["StateLevels"][pet]["stateLevels"]["State_Hunger"]
    var aside = changed(whole, ["components", "StateLevels", pet, "stateLevels"]) { .record($0.record.filter { $0.key != "State_Hunger" }) }
    aside = changed(aside, ["components", "Unfamiliar", pet]) { _ in .record(["unknowns": .list([.record(["unknownIn": .text("stateLevels"), "unknownName": .text("State_Hunger"), "rulesVersion": .int(1), "content": .text(String(decoding: text(level), as: UTF8.self))])])]) }
    #expect(try Stepper(rules, saved: aside).text == life.text)
}

/// Whoever lives already gets what newer rules add: a state at its start, a trait too.
@Test func newerRulesGiveWhatIsNew() throws {
    let home = try begun()
    home.live(until: day0 + 20_000)
    let whole = try JSON(reading: home.saved), pet = String(home.shown.beings[0].id)
    var older = changed(whole, ["world", "components", "StateLevels", pet, "stateLevels"]) { .record($0.record.filter { $0.key != "State_Delight" }) }
    older = changed(older, ["world", "components", "TraitLevels", pet, "traitLevels"]) { .record($0.record.filter { $0.key != "Trait_Curiosity" }) }
    func shown(_ save: JSON) throws -> Shown.Being { try Household(rules, texts, saved: text(save)).shown.beings[0] }
    #expect(try shown(older).states["State_Delight"] == nil, "under the same rules nothing is missing that has to be made up")
    let now = try shown(changed(older, ["rules"]) { _ in .text("the rules of last year") })
    #expect(now.states["State_Delight"] != nil && now.traits["Trait_Curiosity"] != nil)
    #expect(now.states["State_Hunger"] == home.shown.beings[0].states["State_Hunger"], "and what it had it keeps")
}

// ---- What one can do, and what came of it ----

private func change(_ home: Household, _ path: [String], _ to: (JSON) -> JSON) throws -> Household {
    try Household(rules, texts, saved: text(changed(try JSON(reading: home.saved), path, to)), isCopy: true)
}
private func level(_ home: Household, _ state: String, _ to: Double) throws -> Household { try change(home, ["world", "components", "StateLevels", String(home.shown.beings[0].id), "stateLevels"]) { all in .record(all.record.merging([state: .number(to)]) { $1 }) } }
private func offer(_ home: Household, _ act: String, _ thing: String? = nil) throws -> Shown.Offered { try #require(home.shown.beings[0].offers.first { $0.act == act && (thing == nil || $0.thing == thing) }) }
private func answer(_ home: Household, _ id: String) throws -> Shown.Answered { try #require(home.shown.answers.first { $0.id == id }) }
/// How strongly what covers it is what somebody wrapped it up in, or the blanket itself. Its box covers it too.
private func cover(_ home: Household) throws -> Double { try JSON(reading: home.saved)["world"]["components"]["Exposures"][String(home.shown.beings[0].id)]["exposures"].list.filter { $0["signal"].text == "Signal_Cover" && ["Action_WrapUp", "ThingKind_Blanket"].contains($0["emitter"].text) }.compactMap { $0["level"].number }.max() ?? 0 }

@Test func whatIsOfferedComesTrue() throws {
    // Whatever is offered is asked for, each in a life of its own from the same second: it ends at once just as was said, and for the same reason.
    var tried = 0, refused: Set<String> = []
    for (seed, energy, asleep) in [(1, 0.2, false), (2, 0.99, false), (3, 0.5, true)] {
        var home = try begun(seed); home.live(until: day0 + (asleep ? 15 * 3600 : 900))
        home = try level(home, "State_Energy", energy)
        home.live(until: home.now + 2)
        let pet = home.shown.beings[0]
        #expect(!pet.offers.isEmpty && Set(pet.offers.map(\.act)).contains("Action_Feed"))
        for o in pet.offers {
            let one = try Household(rules, texts, saved: home.saved, isCopy: true)
            one.ask(Wish(id: "it", at: one.now, kind: .act, act: o.act, other: pet.id, thing: o.thing, which: o.which)); one.live(until: one.now + 4)
            let a = try answer(one, "it"); tried += 1
            if let end = o.end { refused.insert("\(o.act) \(o.why)"); #expect(a.end == end && a.why == o.why && a.activity == nil, "\(o.act) \(o.thing ?? ""): said \(end) \(o.why), was \(a.end ?? "-") \(a.why)") }
            else { #expect(a.activity != nil && a.end != "Declined" && a.end != "Failed", "\(o.act) \(o.thing ?? ""): \(a)") }
        }
    }
    print("offered:", tried, "refused:", refused.sorted())
    #expect(refused.contains { $0.hasPrefix("Action_Feed") && $0.contains("State_Energy") })
}

@Test func whyItDoesNotEat() throws {
    let full = try level(try begun(), "State_Energy", 0.99); full.live(until: full.now + 1)
    #expect(try offer(full, "Action_Feed", "ThingKind_Apple").why == ["State_Energy"] && offer(full, "Action_Feed", "ThingKind_Apple").end == "Declined")
    let hungry = try level(try begun(), "State_Energy", 0.3); hungry.live(until: hungry.now + 1)
    let apple = try offer(hungry, "Action_Feed", "ThingKind_Apple")
    #expect(apple.end == nil && apple.why.isEmpty && apple.brings.contains { $0.state == "State_Energy" && $0.by > 0 })
    hungry.ask(Wish(id: "eat", at: hungry.now + 1, kind: .act, act: "Action_Feed", other: hungry.shown.beings[0].id, thing: "ThingKind_Apple")); hungry.live(until: hungry.now + 100)
    let eaten = try answer(hungry, "eat")
    #expect(eaten.end != nil && eaten.came.contains { $0.state == "State_Energy" && $0.by > 0 } && !eaten.learned.isEmpty, "\(eaten)")
}

@Test func theBlanketComesOffAgain() throws {
    for (seed, wait) in [(1, 0), (2, 0), (3, 60), (4, 300)] {
        let home = try begun(seed), pet = home.shown.beings[0].id; home.live(until: day0 + 3000)
        #expect(home.shown.beings[0].wrapped.isEmpty)
        let asked = home.now + 1
        home.ask(Wish(id: "wrap", at: asked, kind: .act, act: "Action_WrapUp", other: pet, thing: "ThingKind_Blanket")); home.ask(Wish(id: "done", at: asked + 20, kind: .stop, act: "Action_WrapUp", other: pet))
        home.live(until: asked + 22)
        let on = try #require(home.shown.beings[0].wrapped.first), blanket = try #require(home.shown.things.first { $0.id == on.thing })
        #expect(try blanket.kind == "ThingKind_Blanket" && cover(home) >= 0.8 && answer(home, "wrap").until == on.until && on.until == asked + 20 + 1800)
        #expect(try offer(home, "Action_WrapUp", "ThingKind_Blanket").why == ["Whereabouts"], "it has it already")
        home.live(until: home.now + wait)
        #expect(try home.shown.beings[0].wrapped.map(\.thing) == [on.thing] && cover(home) >= 0.8, "it stays on for a while")
        // A finger takes it off.
        home.ask(Wish(id: "off", at: home.now + 1, kind: seed % 2 == 0 ? .lays : .lifts, other: seed % 2 == 0 ? nil : pet, which: on.thing)); home.live(until: home.now + 3)
        #expect(try answer(home, "off").end == "Completed" && home.shown.beings[0].wrapped.isEmpty && home.shown.things.first { $0.id == on.thing }?.heldBy != pet)
        let left = try cover(home)
        #expect(left == 0, "and it is no longer warm of it: \(left)")
        #expect(try !offer(home, "Action_WrapUp", "ThingKind_Blanket").why.contains("Whereabouts"))
    }
    let home = try begun(); home.ask(Wish(id: "nothing", at: home.now + 1, kind: .lifts, other: home.shown.beings[0].id, which: 999_999)); home.live(until: home.now + 3)
    #expect(try answer(home, "nothing").end == "Failed" && answer(home, "nothing").why == ["Thing"])
}

@Test func anAnswerOutlivesASave() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    home.ask(act("hold", "Action_Cuddle", at: 100, other: pet)); home.live(until: day0 + 130)
    let going = try answer(home, "hold")
    #expect(going.activity != nil && going.end == nil && going.ends != nil && !going.came.isEmpty, "what it does so far: \(going)")
    let again = try Household(rules, texts, saved: home.saved, isCopy: true)
    #expect(again.shown == home.shown)
    for one in [home, again] { one.ask(Wish(id: "enough", at: day0 + 400, kind: .stop, act: "Action_Cuddle", other: pet)); one.live(until: day0 + 410) }
    let held = try answer(home, "hold")
    #expect(try held == answer(again, "hold"))
    #expect(held.end == "Completed" && !held.came.isEmpty, "\(held)")
    print("held:", held)
    home.live(until: day0 + 500)
    #expect(home.shown.answers.isEmpty)
}

@Test func onlyWhatIsTrueIsSaid() throws {
    let home = try level(try begun(), "State_Energy", 0.4), pet = home.shown.beings[0].id; home.live(until: day0 + 900)
    func does(_ id: String, _ act: String, _ thing: String? = nil, for seconds: Int) throws -> Shown.Answered {
        let from = home.now + 1
        home.ask(Wish(id: id, at: from, kind: .act, act: act, other: pet, thing: thing)); home.ask(Wish(id: id + ".", at: from + seconds, kind: .stop, act: act, other: pet)); home.live(until: from + seconds + 7)
        return try answer(home, id)
    }
    // Nobody brings a nest, but one that somebody has built is there. And only somebody ill needs medicine.
    #expect(home.shown.beings[0].offers.allSatisfy { $0.thing != "ThingKind_Nest" || $0.which != nil })
    #expect(try offer(home, "Action_GiveMedicine").why == ["State_Infection", "State_Nausea"], "neither is amiss")
    #expect(try offer(home, "Action_SpoonFeed").why == ["Ailments"])
    let fed = try does("feed", "Action_Feed", "ThingKind_Apple", for: 70)
    #expect(fed.until == nil && fed.came.first.map { $0.state == "State_Energy" && $0.isGood == true && !$0.isSeen } == true, "a fresh apple does nothing later: \(fed)")
    let held = try does("hold", "Action_Cuddle", for: 300)
    #expect(held.came.contains { $0.state == "State_Stress" && $0.by < 0 && $0.isGood == true && $0.isSeen } && held.learned.contains { $0.about == "You" && $0.by > 0 }, "\(held)")
    _ = try does("sign", "Action_RaiseHand", for: 5)
    let praised = try does("praise", "Action_Praise", for: 5)
    #expect(praised.learned.contains { $0.after == "Action_RaiseHand" && $0.about.hasPrefix("Action_") && $0.by > 0 }, "a trick: \(praised)")
    let wrapped = try does("wrap", "Action_WrapUp", "ThingKind_Blanket", for: 20)
    #expect(wrapped.until != nil && !wrapped.learned.contains { $0.after != nil }, "that a sign came to nothing isn't the blanket's doing: \(wrapped)")
}

@Test func somebodyIllNeedsIt() throws {
    let home = try begun(), pet = home.shown.beings[0].id; home.live(until: day0 + 900)
    let now = home.now - day0 - 1
    let ill = try change(home, ["world", "components", "Ailments", String(pet)]) { _ in .record(["ailments": .list([.record(["serial": .int(900_000), "illness": .text("Illness_UpsetStomach"), "onsetSecond": .int(now - 60), "playerSawSecond": .int(now - 30)])])]) }
    let help = try offer(ill, "Action_GiveMedicine")
    #expect(help.why.isEmpty && help.end == nil && help.relieves == ["Illness_UpsetStomach"], "\(help) \(ill.shown.beings[0].ails)")
}

@Test func anyThingIsMovedByHand() throws {
    let home = try begun(), pet = home.shown.beings[0].id; home.live(until: day0 + 900)
    func thing(_ kind: String) throws -> Shown.Thing { try #require(home.shown.things.first { $0.kind == kind }) }
    func asks(_ id: String, _ kind: Wish.Kind, _ which: Int, to other: Int? = nil, in place: String? = nil) throws -> Shown.Answered {
        home.ask(Wish(id: id, at: home.now + 1, kind: kind, other: other, which: which, place: place)); home.live(until: home.now + 3)
        return try answer(home, id)
    }
    let ball = try thing("ThingKind_Ball").id, box = try thing("ThingKind_CardboardBox").id
    #expect(try asks("up", .lifts, ball).end == "Completed" && thing("ThingKind_Ball").heldBy == Shown.player)
    // It stays in the hand, and nobody else gets it, whatever they would like.
    for _ in 0..<600 {
        home.live(until: home.now + 1)
        #expect(home.shown.beings[0].activity?.thing != ball)
    }
    #expect(try thing("ThingKind_Ball").heldBy == Shown.player)
    // One hand has one thing in it.
    #expect(try asks("box", .lifts, box).end == "Completed" && thing("ThingKind_CardboardBox").heldBy == Shown.player && thing("ThingKind_Ball").heldBy == nil)
    let places = Array(Set(home.shown.heard.keys)).sorted(), there = try #require(places.first { $0 != home.shown.beings[0].place && $0.hasPrefix("PlaceKind_") })
    #expect(try asks("down", .lays, box, in: there).end == "Completed" && thing("ThingKind_CardboardBox").place == there && thing("ThingKind_CardboardBox").heldBy == nil)
    #expect(try asks("arms", .gives, ball, to: pet).end == "Completed")
    // Nobody can lay anything down in a country they aren't in, nor take from somebody what they don't have.
    #expect(try asks("nowhere", .lays, ball, in: "PlaceKind_Nonsense").why == ["PlaceKind_Nonsense"])
    #expect(try asks("not hers", .lifts, box, to: pet).why == ["Whereabouts"])
    // Who goes takes nothing along, and who is torn away neither.
    #expect(try asks("again", .lifts, ball).end == "Completed")
    let torn = try Household(rules, texts, saved: home.saved); torn.live(until: torn.now + 3)
    #expect(torn.shown.things.first { $0.id == ball }.map { $0.heldBy == nil && $0.place != "" } == true)
    home.ask(goes("bye", at: home.now - day0 + 1)); home.live(until: home.now + 4)
    #expect(try thing("ThingKind_Ball").heldBy == nil && thing("ThingKind_Ball").place.hasPrefix("PlaceKind_"))
}

@Test func itIsTakenFromWhoeverUsesIt() throws {
    let home = try begun(), pet = home.shown.beings[0].id
    while home.now < day0 + 7200, !["Action_Push", "Action_Investigate"].contains(home.shown.beings[0].activity?.action) || home.shown.beings[0].activity?.thing == nil { home.live(until: home.now + 1) }
    let doing = try #require(home.shown.beings[0].activity), its = try #require(doing.thing)
    home.ask(Wish(id: "mine", at: home.now, kind: .lifts, which: its)); home.live(until: home.now + 2)
    #expect(home.shown.beings[0].activity?.id != doing.id && home.shown.things.first { $0.id == its }?.heldBy == Shown.player, "\(pet) had \(doing)")
    // And what is in the hand can be used from there. Afterwards it isn't in it any more.
    let ball = try #require(home.shown.things.first { $0.kind == "ThingKind_Ball" }).id
    home.ask(Wish(id: "ball", at: home.now, kind: .lifts, which: ball)); home.ask(Wish(id: "play", at: home.now + 3, kind: .act, act: "Action_PlayCatch", other: pet, which: ball)); home.ask(Wish(id: "enough", at: home.now + 30, kind: .stop, act: "Action_PlayCatch", other: pet))
    home.live(until: home.now + 10)
    #expect(home.shown.beings[0].activity?.action == "Action_PlayCatch" && home.shown.beings[0].activity?.thing == ball)
    home.live(until: home.now + 25)
    #expect(try answer(home, "play").end == "Completed" && home.shown.things.first { $0.id == ball }?.heldBy != Shown.player)
}

/// Entry 10: who is there notices what a hand does, in that same second.
@Test func aHandIsNoticed() throws {
    var eats: [Int] = [], looks = 0, minds = 0, acts: [String: Int] = [:]
    for seed in 1...16 {
        var home = try begun(seed); home.live(until: day0 + 2 * 86_400 + 2 * 3600 + seed * 97)
        home = try level(try level(home, "State_Energy", 0.3), "State_Tiredness", 0.1)
        let pet = home.shown.beings[0].id, place = home.shown.beings[0].place
        if home.shown.beings[0].activity?.action == "Action_Sleep" { continue }
        home.ask(Wish(id: "a", at: home.now + 1, kind: .act, act: "Action_Feed", other: pet, thing: "ThingKind_Apple")); home.ask(Wish(id: "as", at: home.now + 12, kind: .stop, act: "Action_Feed", other: pet)); home.live(until: home.now + 15)
        home = try level(home, "State_Energy", 0.3)
        guard let apple = home.shown.things.first(where: { $0.kind == "ThingKind_Apple" }) else { continue }
        home.ask(Wish(id: "up", at: home.now + 1, kind: .lifts, which: apple.id)); home.ask(Wish(id: "down", at: home.now + 6, kind: .lays, which: apple.id, place: place))
        let lands = home.now + 6; home.live(until: lands + 1)
        if let next = home.shown.beings[0].next { acts[next.action, default: 0] += 1 }
        while home.now < lands + 60 {
            home.live(until: home.now + 1)
            if home.shown.beings[0].activity?.action == "Action_LookUp" { looks += 1 }
            if let a = home.shown.beings[0].activity, a.action == "Action_Eat", a.thing == apple.id { eats.append(a.began - lands); break }
        }
        #expect(eats.isEmpty || !home.shown.outcomes.contains { $0.action == "Action_LayDown" }, "what a hand did is no outcome of an act")
        if home.shown.beings[0].activity?.thing == apple.id {
            let was = home.shown.beings[0].states["State_Stress"]!
            home.ask(Wish(id: "mine", at: home.now, kind: .lifts, which: apple.id)); home.live(until: home.now + 30)
            if home.shown.beings[0].states["State_Stress"]! > was { minds += 1 }
            #expect(home.shown.beings[0].activity?.thing != apple.id)
        }
    }
    print("noticed: eats after", eats, "made up its mind at once to", acts, "seconds of looking up", looks, "minds", minds)
    #expect(eats.count >= 10 && eats.sorted()[eats.count / 2] <= 5 && minds * 2 > eats.count)
}

/// The blanket comes off by itself, and then it warms no more.
@Test func itComesOffByItself() throws {
    var off: [Int] = [], acts: [String: Int] = [:]
    for seed in 1...12 {
        let home = try begun(seed); home.live(until: day0 + 3000); let pet = home.shown.beings[0].id
        home.ask(Wish(id: "wrap", at: home.now + 1, kind: .act, act: "Action_WrapUp", other: pet, thing: "ThingKind_Blanket")); home.ask(Wish(id: "done", at: home.now + 21, kind: .stop, act: "Action_WrapUp", other: pet)); home.live(until: home.now + 23)
        let from = home.now; var last = ""
        while !home.shown.beings[0].wrapped.isEmpty && home.now < from + 2000 { home.live(until: home.now + 1); last = home.shown.beings[0].activity?.action ?? "-" }
        #expect(home.shown.beings[0].wrapped.isEmpty && home.shown.beings[0].wrapped.count <= 1)
        #expect(try cover(home) == 0 || home.shown.things.contains { $0.heldBy == pet })
        off.append(home.now - from); acts[last, default: 0] += 1
    }
    print("noticed: the blanket is off after", off.sorted(), "with", acts)
    #expect(Set(off).count > 3)
}
