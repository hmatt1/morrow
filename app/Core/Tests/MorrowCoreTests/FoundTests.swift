// The first egg, found in the grass: a player goes from finding it to seeing somebody, through `Encounter` and `Keeper`, as in the app.
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

/// An egg as life has it by its rules: found a day old, which is ripe already, and it hatches only once a hand has warmed it long enough.
private struct InTheGrass: Life {
    var seen: Seen, held = false, asked: [Act] = []
    init(now: Second, calm: Bool = false) {
        seen = Seen(now: now, beings: [Being(id: 1, name: nil, stage: "LifeStage_RipeEgg", hatched: nil, place: "PlaceKind_Clearing", states: ["State_Incubation": 0.56])])
    }
    init(saved: Data) throws { self.init(now: 0) }
    func saved() throws -> Data { Data() }
    func form(of id: EntityID, at: Second?) -> Form? { Form(drawn: "pip", day: seen.beings[0].hatched == nil ? nil : 0) }
    mutating func ask(_ r: Request) { seen.applied.append(r.id); if let a = r.act { asked.append(a) }; if r.act == .warmEgg { held = r.kind == .act } }
    mutating func live(until: Second) {
        while seen.now < until {
            seen.now += 1; guard held, var w = seen.beings[0].states["State_Incubation"] else { continue }; w = min(1, w + 0.02); seen.beings[0].states["State_Incubation"] = w
            if w >= 1 { seen.beings[0].hatched = seen.now; seen.beings[0].stage = "LifeStage_Hatchling"; seen.beings[0].states = ["State_Stress": 0.9, "State_Hunger": 0.8]; seen.beings[0].activity = Activity(id: 9, action: "Action_Investigate", doer: 1, began: seen.now, ends: seen.now + 9999) }
        }
    }
}

@Suite struct Found {
    private let begins: Second = 1_800_000_000

    @Test func theFirstEggHatches() async throws {
        let life = InTheGrass(now: begins), k = Keeper(life); var s = Encounter(World(Place.make("wind")), life.seen), now = begins, said: [String] = [], chapters: [Chapter] = []
        func lives(_ seconds: Int, _ deed: Deed? = nil) async {
            if let deed { for r in s.act(deed, now: now) { await k.ask(r) } }
            for _ in 0..<seconds {
                now += 1; s.tell(await k.live(until: now)); for n in s.needs { if let f = await k.form(of: n.id) { s.grown(Outer(f, few: n.few, hatches: n.hatches, lies: n.lies), for: n.id) } }
                for _ in 0..<30 { s.step(1 / 30) }; #expect(s.line.isEmpty || s.chapter == .living, "\(s.line)"); if said.last != s.line.spoken { said.append(s.line.spoken) }; if chapters.last != s.chapter { chapters.append(s.chapter) }
            }
        }
        // It is found, and nobody knocks yet, here or on the phone.
        await lives(3); #expect(s.chapter == .egg(.found)); let ahead = await k.ahead(hours: 5); #expect(Outside.calls(ahead, parted: [], offset: { _ in 0 }).isEmpty); #expect(Outside.what(s.who, awaited: []) == .egg)
        // A hand lies on it, and it says so at first, and then that something in there has turned over.
        await lives(4, .touch); #expect(s.chapter == .egg(.held)); await lives(8); #expect(s.chapter == .egg(.turned)); await lives(20)
        // Somebody knocks from inside, one knocks back, and there it is, with its eyes on us.
        #expect(s.chapter == .ripe(0), "\(chapters)"); await lives(2, .letGo); await lives(1, .knock); #expect(s.chapter == .ripe(1)); await lives(9, .knock); #expect(s.figure?.out == true && s.chapter == .there, "\(chapters)")
        // For a minute it stays there and has its face to us, whatever life says it has begun, and however it feels.
        var turned = 0.0, moved = 0.0; let there = s.figure!.at; for _ in 0..<40 { await lives(1); let f = s.figure!, e = s.world.eye.at - f.at; turned = max(turned, abs(atan2(sin(atan2(e.x, e.z) - f.heading), cos(atan2(e.x, e.z) - f.heading)))); moved = max(moved, hypot(f.at.x - there.x, f.at.z - there.z)) }
        #expect(turned < 0.5 && moved < 0.5, "\(turned) \(moved)"); await lives(25); #expect(s.who?.activity?.action == "Action_Investigate")
        #expect(said.count >= 5, "\(said)"); #expect(await k.lost.isEmpty)
    }
    /// Only held still does an egg get warm. Let go too early, it waits, and can be held again.
    @Test func letGoTooEarly() async {
        let life = InTheGrass(now: begins); var l = life, s = Encounter(World(Place.make("wind")), life.seen); for r in s.act(.touch, now: begins) { l.ask(r) }; l.live(until: begins + 3); s.tell(l.seen); for r in s.act(.letGo, now: begins + 3) { l.ask(r) }; l.live(until: begins + 300); s.tell(l.seen)
        #expect(s.chapter == .egg(.later) && s.who?.hatched == nil); #expect(s.act(.touch, now: begins + 300).map(\.act) == [.warmEgg]); #expect(l.asked == [.warmEgg, .warmEgg])
    }
}
