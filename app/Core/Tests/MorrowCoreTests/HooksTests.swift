// That what goes on in a country arrives where it is heard.
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

@Suite struct Hooks {
    private let now: Second = 1_800_000_000
    /// Somebody saved before life knew of lines has none.
    @Test func olderOnesHaveNoLine() throws { #expect(try JSONDecoder().decode(Being.self, from: JSONEncoder().encode(Being(id: 1, name: nil, stage: "", hatched: nil, place: ""))).line == nil) }
    @Test func itsCountryIsHeard() {
        var s = Encounter(World(made["bones"]!, hour: 0), StandIn(now: now).seen); #expect(s.hears.place == Soundscape.place("bones") && s.hears.own.much < 0.01 && s.hears.air == s.heard); _ = s.act(.happen(nil), now: now); for _ in 0..<180 { s.step(1 / 60) }; #expect(s.hears.own.much > 0.9); #expect(Encounter(World(Place.make("wind"), hour: 0), StandIn(now: now).seen).hears.own == Own())
    }
    /// The first picture of a moment carries the whole ground, so that nothing of the one before is left.
    @Test func noFootprintsOfSomebodyElse() { for id in ["canyon", "bones"] { for m in Moment.every where m.country == id { var w = World(made[id]!, m); let t = w.picture(m.aspect).tracks!; #expect(t.width == Tracks.n && t.height == Tracks.n) } } }
}
