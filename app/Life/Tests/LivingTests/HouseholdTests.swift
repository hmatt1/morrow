// What the game holds in its hand: asking, receipts, saves of any age, and what would be.
import Foundation
import Testing
import Definitions
import Living

private let day0 = 1_775_030_400  // eight in the morning of the first of April 2026
private func begun(_ seed: Int = 7, pets: Int = 1) throws -> Household {
    try Household(rules, texts, start, Beginning(seed: seed, createdAt: day0, worldKey: "world-\(seed)", secret: "secret"), pets: pets)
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
    let again = try Household(rules, texts, saved: home.saved)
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
    for at in stride(from: 11, through: 40_000, by: 311) + [40_000] { closed.live(until: day0 + at); if at % 5 == 0 { closed = try Household(rules, texts, saved: closed.saved) } }
    #expect(once.saved == closed.saved)
    #expect(once.shown == closed.shown && once.shown.beings[0].name == "Käfer" && once.shown.applied.count == 8)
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

@Test func aForecastChangesNothingAndComesTrue() throws {
    let home = try begun(3)
    home.live(until: day0 + 7200)
    let before = home.saved
    let ahead = try home.forecast(until: day0 + 4 * 86_400, every: 3600)
    #expect(home.saved == before)
    #expect(ahead.glimpses.count == 94 && ahead.glimpses.map(\.now) == ahead.glimpses.map(\.now).sorted())
    let warning = try #require(ahead.warnings.first { $0.sign == "WarningSign_Listless" }, "nobody feeds it for four days")
    #expect(!warning.sees.isEmpty && !warning.hint.isEmpty)
    home.live(until: day0 + 4 * 86_400)
    #expect(home.shown.beings[0].ails.contains { $0.illness == warning.illness && $0.since == warning.at })
    #expect(home.shown.beings[0].states == ahead.glimpses.last?.beings[0].states)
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

/// A home takes only so many. Whoever is one too many as a world begins is turned away, and nothing breaks.
@Test func aHomeThatIsFull() throws {
    let home = try begun(1, pets: 9)
    #expect(home.shown.beings.count == 8)
    home.live(until: day0 + 600)
    #expect(home.shown.beings.count == 8)
}
