// A real life behind the game's own border: what the stand-in promised, this has to keep.
import Foundation
import enum MorrowBeasts.Touched
import Testing
import Definitions
import Living
import LivingInGame
import MorrowCore

private let now: Second = 1_775_030_400, here = TimeZone(identifier: "Europe/Berlin")!
/// Somebody who has just hatched in Wind country, or two: a recorded world that was set up. Nobody can ask for that, and an app begins with an egg.
private func begun(_ name: String = "gentle") throws -> Lived {
    let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Tests/LivingTests/Golden/\(name).json")
    let home = try Household(Definitions.rules.get(), Definitions.texts.get(), world: JSON(reading: [UInt8](Data(contentsOf: file)))["begins"])
    return try Lived(saved: Data(home.saved), zone: here)
}

@Test func somebodyLives() throws {
    let life = try begun(), b = try #require(life.seen.beings.first)
    #expect(life.seen.now == now + 2 && b.hatched == now && b.place.hasPrefix("PlaceKind_") && b.stage.hasPrefix("LifeStage_"))
    #expect(!b.states.isEmpty && !b.traits.isEmpty && b.ails.isEmpty && life.seen.family.map(\.id) == [b.id])
    #expect(try #require(life.form(of: b.id, at: nil)?.day) < 0.001)
}

@Test func aRequestIsTakenInItsSecond() throws {
    var l = try begun()
    let pet = l.seen.beings[0].id, r = Request.act(.cuddle, other: pet, at: now + 30)
    l.ask(r); l.ask(r)
    l.live(until: now + 30)
    #expect(l.seen.applied.isEmpty)
    l.live(until: now + 31)
    #expect(l.seen.applied == [r.id])
    let a = l.seen.beings[0].activity
    #expect(a?.action == "Action_Cuddle" && a?.doer == Seen.caretaker && a?.began == now + 30)
}

@Test func goesOnFromWhatWasSaved() throws {
    var l = try begun("two-in-winter")
    let now = l.seen.now
    let r = Request.act(.feed, other: l.seen.beings[1].id, thing: "ThingKind_Apple", at: now + 900)
    l.ask(r); l.ask(.name("Umber", for: l.seen.beings[0].id, at: now + 5)); l.ask(.comes(at: now + 2)); l.ask(.goes(at: now + 400))
    l.live(until: now + 500)
    var m = try Lived(saved: l.saved(), zone: here)
    #expect(m.seen == l.seen && m.seen.beings[0].name == "Umber")
    l.live(until: now + 40_000); m.live(until: now + 40_000)
    #expect(m.seen == l.seen && m.seen.applied.contains(r.id))
}

@Test func aCopyLivesItsOwnLife() throws {
    var a = try begun()
    a.live(until: now + 100)
    let b = a, was = b.seen
    a.live(until: now + 9000)
    #expect(b.seen == was && a.seen.now == now + 9000)
    var c = b
    c.live(until: now + 9000)
    #expect(c.seen == a.seen)
}

@Test func aKeeperLosesNothing() async throws {
    let keeper = Keeper(try begun()), pet = try begun().seen.beings[0].id
    for (i, act) in Act.allCases.enumerated() { await keeper.ask(.act(act, other: pet, thing: act == .feed ? "ThingKind_Apple" : act == .brush ? "ThingKind_Brush" : nil, at: now + 10 + Second(i) * 300)) }
    var seen = await keeper.live(until: now + 10)
    for t in stride(from: now + 11, through: now + 5000, by: 7) { seen = await keeper.live(until: t) }
    #expect(await keeper.lost.isEmpty)
    #expect(seen.applied.count == Act.allCases.count)
}

/// Calling, and the word of the country they live in, do something real. That of another country comes to nothing, and is never lost without a word.
@Test func callingAndTheCountrysWord() throws {
    var l = try begun()
    let pet = l.seen.beings[0].id, own = Place.make("wind").country.word.act, other = Act(rawValue: "Action_CallAWave")
    l.ask(.comes(at: now + 5)); l.ask(.act(.call, other: pet, at: now + 10)); l.ask(.act(own, other: pet, at: now + 60)); l.ask(.act(other, other: pet, at: now + 100))
    var ends: [String: Outcome.End] = [:], gust = 0.0
    for s in 1...130 { l.live(until: now + Second(s)); for o in l.seen.outcomes { ends[o.action] = o.end }; gust = max(gust, l.seen.level("Signal_Gust")) }
    #expect(ends["Action_Call"] == .completed && ends[own.rawValue] == .completed && ends[other.rawValue] == .failed && gust > 0.5, "\(ends) \(gust)")
    #expect(l.seen.applied.count == 4)
}

/// Every country's word in the game is the one that its home has in life.
@Test func theWordsAreThoseOfLife() throws {
    for c in Country.all { #expect(Lived.callsUp(in: c.id) == c.word.act.rawValue, "\(c.id)") }
}

/// What the widget and the notifications live by: a copy goes on for three days, and nobody is the worse for it.
@Test func whatWouldBe() async throws {
    let l = try begun(), k = Keeper(l), ahead = await k.ahead()
    #expect(ahead.count == 73 && ahead.last?.now == l.seen.now + 72 * 3600)
    #expect(ahead.contains { $0.beings[0].signs.contains("WarningSign_Listless") }, "nobody feeds it for three days")
    #expect(await k.live(until: now + 2).beings[0].hatched == now)
    let calls = Outside.calls(ahead, parted: []) { _ in 7200 }
    #expect(calls.first?.about == "WarningSign_Listless" && calls.allSatisfy { !$0.text.isEmpty })
}

/// A week in pieces is the same week.
@Test func catchingUpInPieces() async throws {
    let a = Keeper(try begun()), b = Keeper(try begun())
    let once = await a.live(until: now + 6 * 86_400), pieces = await b.catchUp(until: now + 6 * 86_400, piece: 40_000)
    #expect(once == pieces && once.now == now + 6 * 86_400)
}

/// It is somebody: with a body that grows, and looks like itself from one day to the next, and with looks for each age.
@Test func itHasABody() throws {
    var l = try begun()
    let id = l.seen.beings[0].id, newborn = try #require(l.form(of: id, at: nil))
    l.live(until: now + 15 * 86_400)
    let b = l.seen.beings[0], now15 = try #require(l.form(of: id, at: nil)), then = try #require(l.form(of: id, at: now + 1))
    #expect(newborn.day! < 0.01 && abs(now15.day! - 15) < 0.01 && then.day! < 0.01 && newborn != now15)
    #expect(b.looks.map(\.stage).prefix(5) == ["LifeStage_Newborn", "LifeStage_Infant", "LifeStage_Juvenile", "LifeStage_Adolescent", "LifeStage_Adult"])
    #expect(b.looks.map(\.at) == b.looks.map(\.at).sorted() && l.form(of: 999, at: nil) == nil)
    let grown = Outer(now15), small = Outer(newborn)
    func far(_ a: Tint, _ b: Tint) -> Int { max(abs(a.r - b.r), abs(a.g - b.g), abs(a.b - b.b)) }
    #expect(grown.grown != nil && small.grown != nil && far(grown.colors[0].lit, small.colors[0].lit) < 12, "nobody changes color while growing")
    // It looks the same after a save, now and then.
    let again = try Lived(saved: l.saved(), zone: here)
    #expect(again.form(of: id, at: nil) == now15 && again.form(of: id, at: now + 5 * 86_400)?.day == l.form(of: id, at: now + 5 * 86_400)?.day && again.seen.beings[0].looks == b.looks)
}

/// A day is one thing on the page, in the words of the diary, and never in those of the ontology.
@Test func itsDays() throws {
    var l = try begun()
    l.ask(.name("Moss", for: l.seen.beings[0].id, at: now + 2)); l.live(until: now + 9 * 86_400)
    let days = Pages.words.days(l.seen.beings[0], now: l.seen.now), said = days.map(\.says).joined()
    #expect(days.count == 10 && days.last?.when == "The first day" && said.contains("Moss"))
    #expect(!said.contains("about every other day"), "that is how rain is described to whoever builds")
}

/// Whether somebody was there that evening. Whoever closed the app without a word isn't.
@Test func whoWasThere() throws {
    func ends(_ ask: (inout Lived, Being) -> Void) throws -> Being.Death? {
        var l = try begun(); l.live(until: now + 8 * 86_400); let b = l.seen.beings[0]
        for a in b.ails { l.ask(.saw(a, of: b.id, at: l.seen.now)) }
        ask(&l, b)
        for _ in 0..<(24 * 9) where l.seen.beings[0].death == nil { l.live(until: l.seen.now + 3600) }
        return l.seen.beings[0].death
    }
    #expect(try #require(ends { _, _ in }).accompanied == false)
    #expect(try #require(ends { l, _ in l.ask(.comes(at: l.seen.now)); l.ask(.goes(at: l.seen.now + 60)) }).accompanied == false)
    let there = try #require(ends { l, _ in l.ask(.comes(at: l.seen.now)) })
    #expect(there.accompanied == true && there.illness != nil)
}

@Test func whatGoesOnByItself() throws {
    var l = try begun(), kinds = Set<String>(), light: [Double] = []
    for h in 1...(24 * 12) { l.live(until: now + Second(h) * 3600); kinds.formUnion(l.seen.happenings.map(\.kind)); light.append(l.seen.cycles["Signal_Daylight"] ?? -1) }
    #expect(kinds.contains("Happening_Rain") && light.allSatisfy { $0 >= 0 && $0 <= 1 } && light.max()! > 0.95 && light.min()! < 0.05, "\(kinds) \(light.min()!) \(light.max()!)")
    #expect(l.seen.cycles["Signal_Tide"] != nil && l.seen.cycles["Signal_NobodyKnows"] == nil, "the sea has its hours wherever one lives")
}

/// A country asks how much of something there is, and where, and needs to know nothing of what it comes from.
@Test func whatACountryHears() throws {
    var l = try begun(), rained = 0, dry = 0, kinds = Set<String>()
    for h in 1...(24 * 12) {
        l.live(until: now + Second(h) * 3600)
        let rain = l.seen.happenings.filter { $0.kind == "Happening_Rain" }
        for one in l.seen.happenings where !one.gives.isEmpty { kinds.insert(one.kind); #expect(one.gives.values.allSatisfy { $0 > 0 && $0 <= 1 }, "\(one)") }
        let level = l.seen.level("Signal_Rain")
        if rain.isEmpty { dry += 1; #expect(level == 0) } else { rained += 1; #expect(level > 0) }
        for one in rain where !one.place.isEmpty { #expect(l.seen.level("Signal_Rain", in: one.place) > 0) }
        #expect(l.seen.level("Signal_Daylight") >= l.seen.cycles["Signal_Daylight"]!)
    }
    #expect(rained > 0 && dry > 0 && kinds.contains("Happening_Rain") && l.seen.level("Signal_NobodyKnows") == 0)
    #expect(l.seen.things.contains { !$0.states.isEmpty }, "one can see how whole a thing is")
}

@Test func aSaveThatCantBeReadIsPutAside() throws {
    for strange in ["", "{", "{}", "[1]"] { #expect(throws: Save.Trouble.notWhole) { try Lived(saved: Data(strange.utf8)) } }
    let folder = FileManager.default.temporaryDirectory.appending(path: "beasts-\(UInt64.random(in: 0 ... .max))"); defer { try? FileManager.default.removeItem(at: folder) }
    func write(_ life: Data) throws { try Saves.write(Save(written: now, country: "wind", choices: Choices(), waiting: [], life: [UInt8](life)), in: folder) }
    // The last one is broken: the one before it is gone on from. None of them opens: a new game begins.
    try write(begun().saved()); try write(Data("{".utf8)); #expect(try Saves.read(in: folder) { try Lived(saved: Data($0.life)) }?.seen.beings.count == 1)
    try FileManager.default.removeItem(at: folder); try write(Data("{".utf8)); #expect(try Saves.read(in: folder) { try Lived(saved: Data($0.life)) } == nil && !FileManager.default.fileExists(atPath: folder.path))
}

/// The time where somebody is comes along: at night there it is night for it, too.
@Test func theTimeWhereItIs() throws {
    var berlin = try begun(), auckland = try Lived(saved: berlin.saved(), zone: TimeZone(identifier: "Pacific/Auckland")!)
    berlin.live(until: now + 86_400); auckland.live(until: now + 86_400)
    #expect(berlin.seen.beings != auckland.seen.beings)
}

/// What one can do is known beforehand, what came of it afterwards, each by its request. And a finger takes the blanket off again.
@Test func askedBeforehandAndAnswered() throws {
    var l = try begun(); l.live(until: now + 600)
    let b = l.seen.beings[0], blanket = try #require(l.seen.things.first { $0.kind == "ThingKind_Blanket" }), wrap = try #require(b.offer(.wrapUp, thing: blanket.kind))
    #expect(wrap.end == nil && wrap.which == blanket.id && b.offer(.tapEgg) == nil && b.wrapped.isEmpty)
    #expect(Set(b.offers.map(\.act)).isSuperset(of: Act.allCases.filter { $0 != .tapEgg }), "every act there is, but for that with an egg")
    let on = Request.act(.wrapUp, other: b.id, thing: blanket.kind, which: blanket.id, at: now + 601), enough = Request.stop(.wrapUp, other: b.id, at: now + 621)
    l.ask(on); l.ask(enough); l.live(until: now + 610)
    let going = try #require(l.seen.answers.first { $0.id == on.id })
    #expect(going.kind == .act && going.act == .wrapUp && going.end == nil && going.activity == l.seen.beings[0].activity?.id && going.thing == blanket.id)
    l.live(until: now + 700)
    #expect(l.seen.beings[0].wrapped == [.init(thing: blanket.id, act: .wrapUp, until: now + 621 + 1800)] && l.seen.beings[0].offer(.wrapUp, thing: blanket.kind)?.makesSense == false)
    let off = Request.lays(blanket.id, at: now + 701); l.ask(off); l.live(until: now + 703)
    #expect(l.seen.applied.contains(off.id) && l.seen.answers.first { $0.id == off.id }?.end == .completed)
    #expect(l.seen.beings[0].wrapped.isEmpty && l.seen.things.first { $0.id == blanket.id }?.heldBy == nil)
    #expect(try JSONDecoder().decode(Seen.self, from: JSONEncoder().encode(l.seen)) == l.seen)
}

/// The blanket, by a finger on the glass and with a real life behind it: taken from where it hangs, laid over somebody, whom it warms from then on, and pulled off them again. Life has it where one sees it, each time.
@Test func aFingerAndTheBlanket() throws {
    var l = try begun(); l.live(until: now + 1800); let wool = try #require(l.seen.things.first { $0.kind == "ThingKind_Blanket" }).id, pet = l.seen.beings[0].id
    var s = Encounter(World(Place.make("wind")), l.seen), h = Hands(), t = 0.0, asked: [Request] = []; s.grow(by: l)
    func act(_ d: [Deed]) { for d in d { let r = s.act(d, now: l.seen.now); asked += r; for r in r { l.ask(r) } } }
    func run(_ seconds: Double) { for _ in 0..<Int(seconds * 60) { let was = Int(t); act(h.wait(until: t)); let r = s.asks(now: l.seen.now); asked += r; for r in r { l.ask(r) }; s.step(1 / 60); t += 1 / 60; if Int(t) != was { l.live(until: l.seen.now + 1); s.tell(l.seen) } } }
    func go(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), _ seconds: Double) { let n = Int(seconds * 60); for i in 1...n { let k = Double(i) / Double(n), x = a.x + (b.x - a.x) * k, y = a.y + (b.y - a.y) * k; s.point(x, y); act(h.moved(.init(1, x * 393, y * 852), at: t)); run(1.0 / 60 + 1e-6) } }
    func down(_ p: (x: Double, y: Double)) { let u = s.under(p.x, p.y, finger: 26 / 852); s.point(p.x, p.y); act(h.down(.init(1, p.x * 393, p.y * 852), at: t, under: u)) }
    func up() { act(h.up(1, at: t, height: 852)); s.pointsNowhere() }
    func there() -> (x: Double, y: Double)? { s.sees("ThingKind_Blanket").flatMap { (0.04...0.96).contains($0.x) && (0.08...0.96).contains($0.y) && s.under($0.x, $0.y, finger: 26 / 852) == .thing(wool) ? $0 : nil } }
    run(2); for i in 0..<24 where there() == nil { act([.look(i < 8 ? 20 : -20, 0)]); run(0.35) }; let from = try #require(there()); down(from); run(1.2)
    #expect(asked.map(\.kind) == [.lifts] && l.seen.things.first { $0.id == wool }?.heldBy == Seen.caretaker)
    let c = try #require(s.sees(.crown)), b = s.sees(.back) ?? c, over = (x: (b.x + c.x) / 2, y: min(b.y, c.y) - 0.07); go(from, over, 1); run(0.4); up(); run(5)
    #expect(asked.last?.act == .wrapUp && asked.last?.which == wool && l.seen.beings[0].activity?.action == "Action_WrapUp"); run(5)
    #expect(asked.last?.kind == .stop && l.seen.beings[0].wrapped.first?.thing == wool, "\(asked.map { "\($0.kind) \($0.act?.rawValue ?? "")" }) \(l.seen.outcomes)"); #expect(s.figure?.wears == wool)
    run(20); if let p = there() { down(p); let away = (x: p.x < 0.5 ? 0.95 : 0.05, y: 0.68); go(p, away, 1); run(0.5); go(away, (away.x, 0.85), 0.5); run(1.2); #expect(s.figure?.wears == nil && l.seen.beings[0].wrapped.isEmpty && l.seen.things.first { $0.id == wool }?.heldBy == Seen.caretaker); up(); run(4) } else { for r in s.act(.unwrap, now: l.seen.now) { l.ask(r) }; run(4) }
    #expect(l.seen.beings[0].wrapped.isEmpty && l.seen.things.first { $0.id == wool }?.heldBy == nil && l.seen.beings[0].id == pet); #expect(asked.allSatisfy { l.seen.applied.contains($0.id) || $0.at < l.seen.now - 60 }, "life has taken all of it")
}

/// Whoever plays walks away by themselves, in every place of Wind country, with somebody who really lives: nobody is moved by it. One is never lost: either it is in the picture, or one stands in a place and can call. Called, it comes, or whoever calls once more goes to it: nobody is ever stuck.
@Test func oneGoesAndCalls() throws {
    var came = 0, called = 0, lost = 0, lines: [String] = []
    for (i, hour) in [1800, 9000, 20000, 40000, 52000, 61000, 70500, 90000, 101000, 130000, 147000, 161000].enumerated() {
        var l = try begun(); l.live(until: now + Second(hour)); var s = Encounter(World(Place.make("wind")), l.seen), t = 0.0, asked: [Request] = []; s.grow(by: l)
        func ask(_ r: [Request]) { asked += r; for r in r { l.ask(r) } }
        func run(_ seconds: Double) { for _ in 0..<Int(seconds * 30) { let was = Int(t); ask(s.asks(now: l.seen.now)); s.step(1 / 30); t += 1 / 30; if Int(t) != was { l.live(until: l.seen.now + 1); s.tell(l.seen); if !s.isApart, !s.walksNow, let f = s.figure, f.out { let q = s.seen(f.head); if q.x < -0.1 || q.x > 1.1 || q.y > 1.1 { lost += 1 } } } } }
        run(5); let before = l.seen.beings[0].activity?.action ?? "-", places = ["PlaceKind_Tarn", "PlaceKind_Thicket", "PlaceKind_Den", "PlaceKind_Clearing"], to = places[i % 4]; let go = s.act(.goTo(to), now: l.seen.now); if go.isEmpty { lines.append("is in \(to) already"); continue }; ask(go); run(9); #expect(go.allSatisfy { $0.kind == .walks }); let apart = s.isApart; run(20)
        if s.isApart { called += 1; var after = 0.0, calls = 0; while s.isApart, calls < 3 { ask(s.act(.call(nil), now: l.seen.now)); calls += 1; let from = after; while s.isApart, after - from < 30 { run(1); after += 1 } }; if !s.isApart { came += 1 }; lines.append("to \(to.dropFirst(10)), it did \(before.dropFirst(7)), \(s.isApart ? "didn't come, and does \(l.seen.beings[0].activity?.action.dropFirst(7) ?? "-")" : "came after \(Int(after)) s and \(calls) calls")"); run(60); lines.append("  a minute later \(s.isApart ? "apart" : "together"), \(l.seen.beings[0].activity?.action ?? "-")") } else { lines.append("to \(to): together by itself (apart at first: \(apart))") }
        #expect(asked.allSatisfy { l.seen.applied.contains($0.id) || $0.at < l.seen.now - 60 })
    }
    print("-- one goes and calls: " + lines.joined(separator: "; ") + ". Came \(came) of \(called) times. Out of the picture for \(lost) s"); #expect(lost <= 6 && came == called, "\(came) of \(called), \(lost) s")
}

/// A tap on them, asked of a life: their body answers at once, and life soon says which it is, to lean in or to draw back, or that it is busy with something else. Nobody is sent anywhere by it, and nobody who is held is let go of.
@Test func tappedByAFinger() throws {
    var said: [String: Int] = [:], waited: [Double] = [], taps = 0, moved = 0.0
    for (k, place) in [Touched.nose, .cheek, .crown, .ear, .back, .belly, .tail, .foot, .hard, .cheek, .back, .ear].enumerated() {
        var l = try begun(); l.live(until: now + 2400 + Second(k) * 4711); if ["Action_Sleep", "Action_Nap"].contains(l.seen.beings[0].activity?.action ?? "") { continue }
        var s = Encounter(World(Place.make("wind")), l.seen), t = 0.0; s.grow(by: l)
        func run(_ seconds: Double, _ each: () -> Bool = { false }) { for _ in 0..<Int(seconds * 30) { let was = Int(t); for r in s.asks(now: l.seen.now) { l.ask(r) }; s.step(1 / 30); t += 1 / 30; if Int(t) != was { l.live(until: l.seen.now + 1); s.tell(l.seen) }; if each() { return } } }
        run(4); guard let p = s.sees(place), (0.02...0.98).contains(p.x), (0.02...0.98).contains(p.y) else { continue }; s.point(p.x, p.y); let asked = s.act(.tap, now: l.seen.now); s.pointsNowhere(); #expect(asked.count == 1 && asked[0].act?.rawValue.hasPrefix("Action_Tap") == true); taps += 1; for r in asked { l.ask(r) }; l.live(until: l.seen.now + 1); s.tell(l.seen)
        let from = t, at = s.figure!.at; var what: String?; run(5) { let a = l.seen.beings[0].activity?.action ?? ""; if ["Action_LeanIn", "Action_ShyAway"].contains(a) { what = a; return true }; return false }
        if let what { waited.append(t - from); run(1); let d = hypot(s.figure!.at.x - at.x, s.figure!.at.z - at.z); moved = max(moved, d) }; said[what ?? "something else", default: 0] += 1; #expect(l.seen.answers.contains { $0.id == asked[0].id && $0.end != .failed } || l.seen.applied.contains(asked[0].id))
    }
    print("-- tapped \(taps) times: \(said.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }), after \(waited.sorted().map { String(format: "%.1f", $0) }) s, moved \(String(format: "%.2f", moved)) m"); #expect(taps >= 6 && waited.count * 2 >= taps && (waited.max() ?? 9) <= 3 && moved < 1.5)
}

/// On the phone's side: called once from another place, by somebody whom it has known for an evening, most come, and one sees that soon. It sets off as it makes up its mind, and nothing begins anew as life counts it as there.
@Test func calledOnceItComes() throws {
    var came = 0, all = 0, heard = 0, sets: [Int] = [], there: [Int] = [], lives: [Int] = [], waited: [Int] = []
    for k in 0..<24 {
        var l = try begun(); l.live(until: now + 1800 + Second(k) * 4711); if l.seen.beings[0].activity?.action == "Action_Sleep" { continue }
        var s = Encounter(World(Place.make("wind")), l.seen), t = 0.0; s.grow(by: l)
        func ask(_ r: [Request]) { for r in r { l.ask(r) } }
        func run(_ seconds: Double) { for _ in 0..<Int(seconds * 30) { let was = Int(t); ask(s.asks(now: l.seen.now)); s.step(1 / 30); t += 1 / 30; if Int(t) != was { l.live(until: l.seen.now + 1); s.tell(l.seen) } } }
        func does() -> String { l.seen.beings[0].activity?.action ?? "" }
        ask(s.act(.touch, now: l.seen.now)); run(60); ask(s.act(.letGo, now: l.seen.now)); run(30)
        guard let to = s.world.ownPlaces.first(where: { p in var one = s; _ = one.act(.goTo(p), now: l.seen.now); return one.isApart }) else { continue }; ask(s.act(.goTo(to), now: l.seen.now)); run(12); guard s.isApart, does() != "Action_Sleep", does() != "Action_Nap" else { continue }
        all += 1; let from = s.figure!.at; ask(s.act(.call(nil), now: l.seen.now)); var off: Int?, near: Int?, life: Int?, seen = false
        for i in 1...40 { run(1); if ["Action_TurnItsHead", "Action_ComeWhenCalled"].contains(does()) { seen = true }; if off == nil, let f = s.figure, hypot(f.at.x - from.x, f.at.z - from.z) > 0.4 { off = i }; if near == nil, !s.isApart { near = i }; if life == nil, l.seen.beings[0].place == to { life = i } }
        if seen { heard += 1 }; if let off, let near, let life { came += 1; sets.append(off); there.append(near); lives.append(life); waited.append(life - near) }
    }
    func middle(_ l: [Int]) -> String { l.isEmpty ? "-" : "\(l.sorted()[l.count / 2]) (\(l.min()!) to \(l.max()!))" }
    print("-- called once: \(came) of \(all) came, \(heard) show that they have heard; off after \(middle(sets)) s, there after \(middle(there)) s, for life after \(middle(lives)) s, later than one sees by \(middle(waited)) s"); #expect(all >= 10 && came * 3 >= all * 2 && heard * 10 >= all * 9)
}

/// How long a touch waits for an answer, by the clock. A finger comes at any moment of a second. What was asked for is lived at once if the app lives the second
/// it is in, and no later one sees another life by it: each request keeps its second.
@Test func aTouchIsAnsweredAtOnce() throws {
    var waits: [String: [Double]] = [:], kept = 0, made = 0
    for name in ["gentle", "called"] { for i in 0..<40 {
        var was = try begun(name)
        let at = was.seen.now + 1800 + Second(i) * 97, part = Double(i % 10) / 10 + 0.05  // the finger comes at `at` and a part of a second
        was.live(until: at); var soon = was
        let pet = was.seen.beings[0].id, call = Request.act(.call, other: pet, at: at), before = was.seen.beings[0].activity?.id
        was.ask(call); soon.ask(call)
        // As it was: a second is lived when it is over.
        func answers(_ b: Being) -> Bool { b.activity?.answers == "Action_Call" && b.activity?.id != before }
        for s in 1...3 { was.live(until: at + Second(s)); if answers(was.seen.beings[0]) { waits["was", default: []].append(Double(s) - part); break } }
        // And as it can be: the second it is in is lived as soon as something is asked for, and what it has made up its mind to do is seen.
        soon.live(until: at + 1)
        #expect(soon.seen.applied.contains(call.id))
        let next = soon.seen.beings[0].next
        for s in 1...3 { soon.live(until: at + Second(s)); if answers(soon.seen.beings[0]) { waits["act", default: []].append(Double(s) - part); if next?.answers != nil { waits["mind", default: []].append(0) }; break } }
        if let next, next.answers != nil { made += 1; soon.live(until: next.began + 1); if soon.seen.beings[0].activity?.action == next.action { kept += 1 } else { print("seen doing: came to nothing:", next.action, next.began - at, soon.seen.beings[0].activity?.action ?? "-", soon.seen.outcomes.suffix(2).map { "\($0.action) \($0.end)" }) } }
        was.live(until: at + 600); soon.live(until: at + 600)
        let same = try was.saved() == soon.saved()
        #expect(was.seen == soon.seen && same, "the very same life")
    } }
    func said(_ a: [Double]?) -> String { let s = (a ?? []).sorted(); return s.isEmpty ? "-" : String(format: "%.2f to %.2f s, %d times", s[0], s.last!, s.count) }
    print("seen doing: answers to a call until now \(said(waits["was"])); known beforehand \(waits["mind"]?.count ?? 0) times, and \(kept) of \(made) came to be")
    #expect(made > 10 && kept * 10 >= made * 9 && waits["mind"]?.count == waits["was"]?.count)
}

/// The same with the app's own way of talking to life, at every twentieth of a second, and fingers that come alone or several within a second.
@Test func aFingerAndAClock() async throws {
    for soon in [false, true] {
        let life = try begun(), pet = life.seen.beings[0].id, k = Keeper(life), zero = Double(life.seen.now) + 600
        var lived = life.seen.now, open: [(id: Ticket, at: Double, alone: Bool)] = [], alone: [Double] = [], quick: [Double] = [], last = -9.0, ahead = 0.0
        for tick in 0..<12_000 {
            let clock = zero + Double(tick) * 0.05, now = Second(clock); var letters: [Request] = []
            if tick % 97 == 0 || (tick % 485 > 388 && tick % 7 == 0) { let r = tick % 2 == 0 ? Request.act(.praise, other: pet, at: now) : .act(.raiseHand, other: pet, at: now); letters = [r]; open.append((r.id, clock, clock - last > 2)); last = clock }
            if letters.isEmpty && now <= lived { continue }
            for r in letters { await k.ask(r) }
            let seen = await k.catchUp(until: soon ? k.soon(now) : now); lived = now; ahead = max(ahead, Double(seen.now) - clock)
            open.removeAll { o in guard seen.applied.contains(o.id) else { return false }; if o.alone { alone.append(clock - o.at) } else { quick.append(clock - o.at) }; return true }
        }
        print(String(format: "seen doing: %@: a touch alone is lived after %.2f s at most, one of several after %.2f s at most. Life is %.2f s ahead at most. %d and %d of them", soon ? "the second it is in" : "only what is over", alone.max()!, quick.max()!, ahead, alone.count, quick.count))
        #expect(await k.lost.isEmpty && open.count < 2 && alone.count > 50 && quick.count > 50)
        if soon { #expect(alone.max()! == 0 && quick.max()! < 1 && ahead <= 2) }
    }
}

/// Whoever is there and not busy with something better looks up at what a hand does, and gets out of its blanket when it is warm. Both come as any other action does.
@Test func itLooksUpAndPutsOff() throws {
    var seen: [String: Int] = [:]
    for i in 0..<12 {
        var l = try begun(); l.live(until: now + 1800 + Second(i) * 1300); let pet = l.seen.beings[0].id, at = l.seen.now
        let blanket = try #require(l.seen.things.first { $0.kind == "ThingKind_Blanket" }).id, ball = try #require(l.seen.things.first { $0.kind == "ThingKind_Ball" }).id
        for s in 0..<4 { l.ask(.lifts(ball, at: at + Second(s) * 40 + 1)); l.ask(.lays(ball, in: l.seen.beings[0].place, at: at + Second(s) * 40 + 5)) }
        l.ask(.act(.wrapUp, other: pet, thing: "ThingKind_Blanket", which: blanket, at: at + 200)); l.ask(.stop(.wrapUp, other: pet, at: at + 220))
        var last = 0; for s in at + 1...at + 2100 { l.live(until: s); if let a = l.seen.beings[0].activity, a.id != last { last = a.id; seen[a.action, default: 0] += 1 } }
        #expect(l.seen.beings[0].wrapped.isEmpty && !l.seen.outcomes.contains { ["Action_LayDown", "Action_TakeAway"].contains($0.action) })
    }
    print("seen doing: looks up \(seen["Action_LookUp"] ?? 0) times, puts off \(seen["Action_PutOff"] ?? 0) times, pushes \(seen["Action_Push"] ?? 0) times")
    #expect(seen["Action_LookUp"] ?? 0 > 0 && seen["Action_PutOff"] ?? 0 > 0)
}
