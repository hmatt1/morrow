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
        with(meets, ["ourPet": .null]), with(meets, ["ourSide": .text("Third")]), with(meets, ["visitKey": .text("")]), comes(["key": .text("")]), comes(["looks": .record([:])]), comes(["looks": .record(["species": .text("Action_Romp")])]),
        comes(["lineages": .list([.record(["key": .text("")])])]), comes(["lineages": .list([.record(["key": .text("a"), "firstParentKey": .text("b")])])]),
        comes(["lineages": .list([.record(["key": .text("a"), "firstParentKey": .text("b"), "secondParentKey": .text("")])])]),
        shares(["played": .null]), shares(["played": .text("State_Tiredness")]), shares(["outcome": .text("Perhaps")]), shares(["eventNumber": .int(0)]), shares(["lastedSeconds": .int(-5)]), shares(["lastedSeconds": .int(1 << 40)]),
        with(ball, ["bringsAlong": with(ball["bringsAlong"], ["broughtKind": .text("PlaceKind_Den")])]),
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

/// A friend can have a newer game. What two did there that nobody here has a word for has been, and all that came after it is lived.
@Test func whatNobodyHereHasAWordFor() throws {
    let (one, told) = try home(), romps = try #require(told["romps"]), ball = try #require(told["their-ball"])
    func did(_ number: Int, _ what: String, with thing: Int? = nil) -> JSON { with(romps, ["shares": with(romps["shares"], ["eventNumber": .int(number), "played": .text(what), "lastedSeconds": .int(10), "withThing": thing.map(JSON.int) ?? .null])]) }
    try one.tell(#require(told["meets"])); try one.tell(did(1, "Action_Yodel")); try one.tell(did(2, "Action_Yodel", with: 2))
    try one.tell(with(ball, ["bringsAlong": with(ball["bringsAlong"], ["broughtKind": .text("ThingKind_Trombone")])])); try one.tell(did(3, "Action_Romp"))
    one.live(until: one.now + 5)
    #expect(try visits(one)["visits"].list[0]["eventsPlayed"].int == 3 && visits(one)["playing"]["action"].text == "Action_Romp")
    // That is so in a save, too, also if the rules are others by then: nobody loses a visit by an update, or the whole game.
    for print in [rules.book.print, "the rules of next year"] {
        var out = Written(); out.put(with(try JSON(reading: one.saved), ["rules": .text(print)]))
        let again = try Household(rules, texts, saved: out.bytes, isCopy: true); again.live(until: again.now + 60)
        #expect(try visits(again)["playing"].isNull && visits(again)["visits"].list[0]["events"].list.count == 3, "\(print)")
    }
}

/// What it would do with its guest goes by the rules it has at home, and asking changes nothing.
@Test func whatItWouldDoWithAGuest() throws {
    let (one, told) = try home(), meets = try #require(told["meets"]), pet = try #require(meets["ourPet"].int), guest = try #require(meets["introduces"]["key"].text)
    #expect(one.mind(of: pet, with: guest) == nil, "nobody is here yet")
    try one.tell(meets); one.live(until: one.now + 5)
    let before = one.saved, mind = try #require(one.mind(of: pet, with: guest))
    func named(_ name: String) -> Set<String> { Set(mind[name].texts) }
    #expect(one.saved == before && one.mind(of: pet, with: "somebody/else") == nil)
    // All that names a guest in the ontology, and nothing that doesn't.
    let withGuests = Set(mind["lasts"].record.keys)
    #expect(withGuests.isSuperset(of: ["Action_GreetGuest", "Action_Romp", "Action_ChaseTogether", "Action_Race"]) && !withGuests.contains("Action_Quarrel") && !withGuests.contains("Action_SnuggleUp"))
    #expect(named("could").isSubset(of: withGuests) && named("joins").isSubset(of: withGuests) && named("joins").contains("Action_Romp"))
    // It hardly knows them: nobody promises anything, nor wants young with them, before the two have played.
    #expect(!named("could").contains("Action_PromiseEachOther") && !named("joins").contains("Action_PromiseEachOther") && mind["wouldHaveYoung"].flag == false)
    #expect(mind["lasts"].record.values.allSatisfy { ($0.int ?? 0) >= 1 } && mind["lasts"]["Action_Romp"].int! <= mind["longest"]["Action_Romp"].int! && (0...1).contains(mind["well"]["Action_Race"].number ?? -1))
    // Asked again and again for an hour it wants something sooner or later, and only what it could do.
    var wanted: Set<String> = [], could: Set<String> = []
    for _ in 0..<900 {
        one.live(until: one.now + 4); let now = try #require(one.mind(of: pet, with: guest)); could.formUnion(now["could"].texts)
        if let what = now["wants"].text { wanted.insert(what); #expect(now["could"].texts.contains(what) && (what != "Action_ChaseTogether" || now["with"].text != nil)) }
    }
    #expect(could.contains("Action_Romp") && !wanted.isEmpty, "an hour, and it wanted nothing with its guest: \(could)")
}

/// Somebody is here on a visit, and whoever plays calls. It hears that as ever, and as long as it is on its way, or answers, it wants nothing of its guest. What the two did goes before that.
@Test func calledWhileAGuestIsHere() throws {
    let (one, told) = try home(), meets = try #require(told["meets"]), pet = try #require(meets["ourPet"].int), guest = try #require(meets["introduces"]["key"].text)
    func it() throws -> Shown.Being { try #require(one.shown.beings.first { $0.id == pet }) }
    try one.tell(meets); one.ask(Wish(id: "comes", at: one.now + 1, kind: .comes)); one.live(until: one.now + 30)
    var onItsWay = 0, answers = 0
    for round in 0..<20 {
        one.ask(Wish(id: "call \(round)", at: one.now + 1, kind: .act, act: "Action_Call", other: pet))
        for _ in 0..<45 {
            one.live(until: one.now + 1); let now = try it(), isAnswer = ["Action_ComeWhenCalled", "Action_TurnItsHead"].contains(now.activity?.action ?? "")
            if now.next != nil { onItsWay += 1 }; if isAnswer { answers += 1 }
            if now.next != nil || isAnswer { #expect(one.mind(of: pet, with: guest)?["wants"].isNull == true, "\(now.next?.action ?? "") \(now.activity?.action ?? "")") }
        }
    }
    #expect(onItsWay > 0 && answers > 0, "twenty calls, and it never turned its head")
    // As soon as nobody calls any more.
    one.live(until: one.now + 90); try one.tell(#require(told["greets"])); one.live(until: one.now + 3)
    #expect(try visits(one)["playing"]["action"].text == "Action_GreetGuest" && it().next == nil)
}

/// What two did is lived after it was seen, and one who calls meanwhile isn't left standing there: it answers, one sees that, and the other goes on beside it. What still waits to be lived doesn't stop it on its way.
@Test func aCallGetsThroughAfterAVisit() throws {
    let (one, told) = try home(), romps = try #require(told["romps"]), pet = try #require(told["meets"]?["ourPet"].int), answers = ["Action_ComeWhenCalled", "Action_TurnItsHead"]
    func it() throws -> Shown.Being { try #require(one.shown.beings.first { $0.id == pet }) }
    func did(_ number: Int) -> JSON { with(romps, ["shares": with(romps["shares"], ["eventNumber": .int(number), "doneBy": .text(number % 2 == 0 ? "First" : "Second"), "lastedSeconds": .int(50)])]) }
    func calls(_ name: String) { one.ask(Wish(id: name, at: one.now + 1, kind: .act, act: "Action_Call", other: pet)) }
    try one.tell(#require(told["meets"])); one.ask(Wish(id: "comes", at: one.now + 1, kind: .comes)); one.live(until: one.now + 5)
    var heard = 0
    for number in 1...8 {
        try one.tell(did(number)); one.live(until: one.now + 3)
        #expect(try visits(one)["playing"]["eventNumber"].int == number && it().activity == nil, "what was seen already isn't shown again")
        calls("call \(number)"); var does = false
        for _ in 0..<25 where !does { one.live(until: one.now + 1); does = try answers.contains(it().activity?.action ?? "") }
        if does { heard += 1; #expect(try visits(one)["playing"]["eventNumber"].int == number, "the other goes on beside it") }
        one.live(until: one.now + 120)
        #expect(try visits(one)["playing"].isNull && visits(one)["visits"].list[0]["eventsPlayed"].int == number)
    }
    #expect(heard > 0, "eight calls, and nobody heard any of them")
    // It has made up its mind to answer, and just then there is more to live through.
    var waited = false
    for round in 0..<12 where !waited {
        calls("again \(round)")
        for _ in 0..<20 where !waited { one.live(until: one.now + 1); if let next = try it().next, answers.contains(next.action) { try one.tell(did(9)); one.live(until: one.now + 1); #expect(try visits(one)["playing"].isNull, "it is on its way"); waited = true } }
        if !waited { one.live(until: one.now + 60) }
    }
    #expect(waited, "twelve calls, and it never made up its mind to answer"); one.live(until: one.now + 180)
    #expect(try visits(one)["visits"].list[0]["eventsPlayed"].int == 9 && visits(one)["playing"].isNull)
}

/// Nothing that two do on a visit takes long, and after it they look at each other for a while. Only what they want by themselves waits for that.
@Test func whatTwoDoIsShortAndThenTheyRest() throws {
    let (one, told) = try home(), meets = try #require(told["meets"]), pet = try #require(meets["ourPet"].int), guest = try #require(meets["introduces"]["key"].text), greets = try #require(told["greets"])
    try one.tell(meets); one.live(until: one.now + 5); let mind = try #require(one.mind(of: pet, with: guest))
    for name in ["lasts", "longest"] { #expect(!mind[name].record.isEmpty && mind[name].record.values.allSatisfy { (1...120).contains($0.int ?? 0) }, "\(mind[name])") }
    // It began 20 seconds in and lasted 10. Until 20 seconds after that it wants nothing.
    let began = try #require(visits(one)["visits"].list[0]["startSecond"].int) + world(one)["components"]["Origin"]["0"]["createdAt"].int!, until = began + greets["shares"]["secondsIn"].int! + greets["shares"]["lastedSeconds"].int! + 20
    try one.tell(greets); one.live(until: one.now + 1)
    while one.now < until - 1 { let now = try #require(one.mind(of: pet, with: guest)); #expect(now["wants"].isNull && !now["joins"].texts.isEmpty, "\(until - one.now) s too soon: \(now["wants"])"); one.live(until: one.now + 1) }
}

/// Whoever plays has the ball in their hand before they throw it to the two. Nobody else can use it then, and the two can run after it all the same.
@Test func aBallInTheHandIsForTheTwo() throws {
    let (one, told) = try home(), meets = try #require(told["meets"]), pet = try #require(meets["ourPet"].int), guest = try #require(meets["introduces"]["key"].text), ball = try #require(told["our-ball"]?["ourThing"].int)
    try one.tell(meets); one.ask(Wish(id: "comes", at: one.now + 1, kind: .comes)); one.ask(Wish(id: "up", at: one.now + 2, kind: .lifts, which: ball)); one.live(until: one.now + 5)
    #expect(one.shown.things.first { $0.id == ball }?.heldBy == Shown.player)
    let mind = try #require(one.mind(of: pet, with: guest))
    #expect(mind["could"].texts.contains("Action_ChaseTogether") && mind["with"].isNull, "\(mind)")
}

/// Who was whose partner is told with whoever goes on a visit, because their home has to count it.
@Test func partnersAreToldOf() throws {
    let recorded = try golden("partners-elsewhere").recorded, one = try Household(rules, texts, world: recorded["begins"])
    for i in recorded["inputs"].list { try one.tell(i["payload"]); one.live(until: one.now + 400) }
    let ours = try #require(one.introduces(8)), told = ours["bonds"].list
    #expect(told.contains { $0["one"].text == "alder/1/5" && $0["other"].text == "birch/1/5" && ($0["turns"].int ?? 0) > 0 && ($0["together"].int ?? 0) > 1_000_000_000 }, "\(told)")
}

/// Whatever second somebody lifts something in, it is in their hand from then on, also if they were just about to look on.
@Test func whatIsLiftedStaysInTheHand() throws {
    for after in 1...90 {
        let (one, told) = try home(), ball = try #require(told["our-ball"]?["ourThing"].int); one.ask(Wish(id: "comes", at: one.now + 1, kind: .comes)); one.ask(Wish(id: "up", at: one.now + 1 + after, kind: .lifts, which: ball)); one.live(until: one.now + after + 5)
        #expect(one.shown.things.first { $0.id == ball }?.heldBy == Shown.player, "lifted after \(after) s")
    }
}
