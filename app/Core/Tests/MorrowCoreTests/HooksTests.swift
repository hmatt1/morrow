// That life's line of a creature and what goes on in a country arrive where they are said and heard.
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct Hooks {
    private let now: Second = 1_800_000_000
    @Test func itsLineIsSaid() throws {
        var l = StandIn(now: now).seen; l.beings[0].activity = Activity(id: 5, action: "Action_Hide", doer: 1, began: now, ends: now + 99); var s = Encounter(World(made["canyon"]!, hour: 0), l); let any = s.line.says; l.beings[0].line = "Line_Cobble"; s.tell(l)
        #expect(s.line.says == "is a stone. The canyon believes it." && any != s.line.says); let old = try JSONDecoder().decode(Being.self, from: JSONEncoder().encode(Being(id: 1, name: nil, stage: "", hatched: nil, place: ""))); #expect(old.line == nil)
    }
    @Test func itsCountryIsHeard() {
        var s = Encounter(World(made["bones"]!, hour: 0), StandIn(now: now).seen); #expect(s.hears.place == Soundscape.place("bones") && s.hears.own.much < 0.01 && s.hears.air == s.heard); _ = s.act(.happen(nil), now: now); for _ in 0..<180 { s.step(1 / 60) }; #expect(s.hears.own.much > 0.9); #expect(Encounter(World(Place.make("wind"), hour: 0), StandIn(now: now).seen).hears.own == Own())
    }
    /// The first picture of a moment carries the whole ground, so that nothing of the one before is left.
    @Test func noFootprintsOfSomebodyElse() { for id in ["canyon", "bones"] { for m in Moment.every where m.country == id { var w = World(made[id]!, m); let t = w.picture(m.aspect).tracks!; #expect(t.width == Tracks.n && t.height == Tracks.n) } } }
}
