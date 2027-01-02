// Visits, beyond the two lives of them that are recorded (`a-friend-comes`, `partners-elsewhere`): a save in the middle of something, a new run of the app,
// what is damaged, and what of it there is to see.
import Testing
import Definitions
import Living

/// The home to which a friend comes, and what it was told there, by the name of each message.
private func home() throws -> (home: Household, told: [String: JSON]) {
    let recorded = try golden("a-friend-comes").recorded
    return (try Household(rules, texts, world: recorded["begins"]), Dictionary(uniqueKeysWithValues: recorded["inputs"].list.map { ($0["inputId"].text ?? "", $0["payload"]) }))
}
private func with(_ value: JSON, _ new: [String: JSON]) -> JSON { .record(value.record.merging(new) { $1 }) }
private func world(_ home: Household) throws -> JSON { try JSON(reading: home.saved)["world"] }
private func visits(_ home: Household) throws -> JSON { try world(home)["components"]["Visits"]["0"] }

@Test func aSaveInTheMiddleOfSomethingPlayed() throws {
    let life = try golden("a-friend-comes"), middle = 3_456_950
    try life.live(rules, at: [middle]) { _, one in
        let playing = try JSON(reading: one.text)["components"]["Visits"]["0"]["playing"]
        #expect(playing["action"].text == "Action_Romp" && playing["eventNumber"].int == 2, "\(playing)")
    }
    #expect(try life.differences(rules, closing: [3_456_595, middle, 3_457_050, 3_457_150, 3_457_435]).isEmpty)
}

/// What is told of a visit that hasn't begun here waits for it, and as the app is started anew the visit is over.
@Test func anotherRunEndsAVisit() throws {
    let (one, told) = try home(), meets = try #require(told["meets"])
    try one.tell(#require(told["greets"])); one.live(until: one.now + 2)
    #expect(try visits(one)["visits"].list.isEmpty && visits(one)["playing"].isNull)
    try one.tell(meets); one.live(until: one.now + 2)
    #expect(try visits(one)["visits"].list.count == 1 && visits(one)["playing"]["action"].text == "Action_GreetGuest" && visits(one)["visits"].list[0]["endedSecond"].isNull)

    let next = try Household(rules, texts, saved: one.saved, run: "the-next")
    // Another visit with the run before this one is none.
    try next.tell(with(meets, ["visitKey": .text("late")])); next.live(until: next.now + 60)
    let after = try visits(next)
    #expect(after["visits"].list.count == 1 && after["visits"].list[0]["endedSecond"].int != nil && after["visits"].list[0]["eventsPlayed"].int == 1, "what was agreed on is played all the same")
    try next.tell(with(meets, ["visitKey": .text("new"), "ourRun": .text("the-next")])); next.live(until: next.now + 5)
    #expect(try visits(next)["visits"].list.count == 2)
}

/// What another phone says can be anything. What can't be read isn't taken, and nothing has happened.
@Test func whatIsDamagedIsNotTaken() throws {
    let (one, told) = try home(), meets = try #require(told["meets"]), romps = try #require(told["romps"]), ball = try #require(told["their-ball"])
    func comes(_ new: [String: JSON]) -> JSON { with(meets, ["introduces": with(meets["introduces"], new)]) }
    func shares(_ new: [String: JSON]) -> JSON { with(romps, ["shares": with(romps["shares"], new)]) }
    let before = try world(one)
    let damaged: [JSON] = [
        with(meets, ["ourPet": .null]), with(meets, ["ourSide": .text("Third")]), with(meets, ["visitKey": .text("")]), comes(["key": .text("")]), comes(["looks": .record(["species": .text("Species_Nobody")])]),
        comes(["lineages": .list([.record(["key": .text("")])])]), comes(["lineages": .list([.record(["key": .text("a"), "firstParentKey": .text("b")])])]),
        comes(["lineages": .list([.record(["key": .text("a"), "firstParentKey": .text("b"), "secondParentKey": .text("")])])]),
        shares(["played": .text("Action_Yodel")]), shares(["played": .text("State_Tiredness")]), shares(["outcome": .text("Perhaps")]), shares(["eventNumber": .int(0)]), shares(["lastedSeconds": .int(-5)]), shares(["lastedSeconds": .int(1 << 40)]),
        with(ball, ["bringsAlong": with(ball["bringsAlong"], ["broughtKind": .text("ThingKind_Nothing")])]),
        .record(["visitKey": .text("v"), "bondOf": .text("a"), "bondWith": .text("b")]), .record(["visitKey": .text("v"), "bondOf": .text("a"), "bondWith": .text("b"), "bondTurns": .int(-1)]),
    ]
    for one in damaged.indices { let (fresh, _) = try home(); #expect(throws: Unreadable.self, "number \(one)") { try fresh.tell(damaged[one]) } }
    for message in damaged { try? one.tell(message) }
    #expect(try world(one) == before)
    try one.tell(meets); one.live(until: one.now + 5)
    #expect(try visits(one)["visits"].list.count == 1)
}

/// What two did on a visit was seen as they did it. A life feels it a little later, and that isn't shown a second time.
@Test func whatWasPlayedIsNotShownAgain() throws {
    let (one, told) = try home(), pet = try #require(told["meets"]?["ourPet"].int), known = Set(one.shown.beings.map(\.id) + [Shown.player])
    try one.tell(#require(told["meets"])); try one.tell(#require(told["greets"])); try one.tell(#require(told["romps"]))
    one.live(until: one.now + 60)
    #expect(try visits(one)["playing"]["action"].text == "Action_Romp")
    #expect(one.shown.beings.first { $0.id == pet }?.activity == nil)
    one.live(until: one.now + 160)
    #expect(try visits(one)["playing"].isNull)
    #expect(one.shown.outcomes.allSatisfy { $0.other.map(known.contains) ?? true })
    let relations = try world(one)["components"]["Relations"][String(pet)]["relations"].list, guest = try visits(one)["visits"].list[0]["guest"]
    #expect(relations.contains { $0["withWhom"] == guest }, "it knows its guest now")
}

/// Outside nobody knows an id: who of ours meets the guest is told by their key, and what of ours is shared by its kind.
@Test func whoIsMeant() throws {
    let (one, told) = try home(), meets = try #require(told["meets"]), ball = try #require(told["our-ball"]), pet = try #require(meets["ourPet"].int)
    let key = try #require(world(one)["components"]["Identity"][String(pet)]["key"].text)
    try one.tell(with(meets, ["ourPet": .text(key), "happensIn": .null])); try one.tell(with(ball, ["ourThing": .text("ThingKind_Ball")]))
    one.live(until: one.now + 2)
    let visit = try #require(visits(one)["visits"].list.first)
    let places = try world(one)["components"]["PlaceKind"].record
    #expect(visit["ourPet"].int == pet && visit["happensIn"].int.map { places[String($0)] != nil } == true)
    #expect(visit["thingsBrought"].list.first?["takenFor"] == ball["ourThing"])
    let before = try world(one)
    #expect(throws: Unreadable.self) { try one.tell(with(meets, ["ourPet": .text("somebody/else"), "visitKey": .text("other")])) }
    #expect(try world(one) == before)
}
