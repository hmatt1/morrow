// The buttons (app/Core, Buttons.swift) with a real life: what stands on them is what then happens.
import Foundation
import Testing
import LivingInGame
import MorrowCore

private let begins: Second = 1_775_030_400, utc = TimeZone(identifier: "UTC")!

/// Somebody presses Feed for as long as it can be pressed. Each time something falls and is eaten where it lies, until nobody is hungry any more; then the button
/// says so, and whoever is asked all the same turns away. Then Play, and a call.
@Test func theButtonsKeepTheirWord() throws {
    var life = try Lived(now: begins, zone: utc, seed: 5); let country = life.seen.goesOn(in: "nowhere", parted: []), id = life.seen.beings[0].id; var now = begins
    life.ask(.comes(at: now)); life.ask(.act(.warmEgg, other: id, at: now + 1)); now += 600; life.live(until: now); life.ask(.stop(.warmEgg, other: id, at: now)); now += 30; life.live(until: now); try #require(life.seen.beings.first?.hatched != nil)
    var s = Encounter(World(Place.make(country)), life.seen.there(country)); s.buttonsFrom = 0.81; s.grow(by: life); s.met()
    func live(_ seconds: Int, _ each: () -> Bool = { false }) { for _ in 0..<seconds { now += 1; life.live(until: now); s.tell(life.seen.there(country)); if !s.needs.isEmpty { s.grow(by: life) }; for _ in 0..<20 { s.step(1 / 20) }; if each() { return } } }
    func state(_ w: Push.What) -> Push? { s.buttons().first { $0.what == w } }
    live(5); #expect(s.buttons().map(\.what).prefix(3) == [.call, .feed, .play]); var meals = 0
    while let p = state(.feed), p.state == .there, meals < 12 {
        for r in s.falls(p.food, now: now) { life.ask(r) }; #expect(state(.feed)?.state == .out, "nothing fell"); var ate = false
        live(6) { ate = life.seen.beings[0].activity?.action == "Action_Feed"; return ate }; #expect(ate, "meal \(meals): nobody ate"); live(90) { state(.feed)?.state != .out }; #expect(state(.feed)?.state != .out, "meal \(meals) never ends"); meals += 1
        live(40) { life.seen.beings[0].activity?.action != "Action_Sleep" }
    }
    #expect(meals > 0 && meals < 12, "\(meals) meals"); if life.seen.beings[0].activity?.action != "Action_Sleep", let p = state(.feed) {
        #expect(p.state == .no && life.seen.beings[0].offer(.feed, thing: "ThingKind_Apple")?.why.isEmpty == false); let r = s.asksInVain(p, now: now); #expect(r.count == 1); for q in r { life.ask(q) }; var no = false; live(5) { no = life.seen.outcomes.contains { $0.action == "Action_Feed" && $0.end == .declined }; return no }; #expect(no, "it didn't turn away")
    }
    live(300) { state(.play)?.state == .there }; try #require(state(.play)?.state == .there); for r in s.act(.give(.ball), now: now) { life.ask(r) }; var plays = false; live(6) { plays = state(.play)?.state == .out; return plays }; #expect(plays, "nobody plays")
    print("buttons in \(country): \(meals) meals")
}
