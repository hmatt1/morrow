// What is seen of the game outside of it: the days to come for the widget, and what may be said when the phone is in a pocket.
import Foundation
import Testing
@testable import MorrowCore
import MorrowStandIn

private let now: Second = 1_800_000_000, hour: Second = 3600
/// Somebody, hour by hour, and what becomes of them from some hour on.
private func days(_ n: Int = 72, _ change: (Int, inout Being) -> Void = { _, _ in }) -> [Seen] { (0...n).map { h in var s = StandIn(now: now).seen; s.now += Second(h) * hour; change(h, &s.beings[0]); return s } }
private func outside(_ l: [Seen], parted: [EntityID] = [], awaited: [EntityID] = []) -> Outside { Outside(l, parted: parted, awaited: awaited, country: "wind") { ($0 / hour) % 24 < 12 ? 0 : 1 } }

@Suite struct Outdoor {
    @Test func aWidgetKnowsTheDaysToCome() throws {
        let o = outside(days { h, b in if h >= 30 { b.signs = ["WarningSign_Shivering"] } }); #expect(o.glimpses[0].what == .ease && o.glimpses[0].says == "Pip" && o.glimpses[0].isName && o.glimpses[0].aloud?.hasPrefix("Pip ") == true && o.glimpses[0].help == nil)
        let cold = o.now(now + 31 * hour)!; #expect(cold.what == .freezing && cold.bad && cold.says == "Pip is freezing" && !cold.isName && cold.help == "It needs you"); #expect(o.now(now + 29 * hour)!.what == .ease); #expect(o.now(now - 99) == o.glimpses[0])
        // Nobody knows further than that, and nobody makes something up.
        #expect(o.now(now + 900 * hour)!.says == "Pip" && !o.now(now + 900 * hour)!.bad); #expect(zip(o.glimpses, o.glimpses.dropFirst()).allSatisfy { $0.at < $1.at && ($0.picture != $1.picture || $0.says != $1.says) }); #expect(o.glimpses.count < 20)
        #expect(try JSONDecoder().decode(Outside.self, from: JSONEncoder().encode(o)) == o); #expect(Outside.picture(cold, "small").hasSuffix(".jpg") && !Outside.picture(cold, "small").contains(" "))
    }
    /// A death is met in the game, and nowhere else. Once it has been met the place is there, until somebody takes leave. And nobody hears from a widget who has hatched.
    @Test func whatAWidgetDoesntTell() {
        let o = outside(days { h, b in if h >= 20 { b.death = .init(at: now, illness: nil) } }); #expect(o.glimpses.allSatisfy { $0.what != .gone } && o.glimpses.last!.at <= now + 21 * hour)
        let gone = days(3) { _, b in b.death = .init(at: now - 99, illness: nil) }; #expect(outside(gone).glimpses[0].says == "Pip" && outside(gone, parted: [1]).glimpses[0].what == .nobody && outside(gone, parted: [1]).glimpses[0].says == ""); #expect(outside(days(3), awaited: [1]).glimpses.allSatisfy { $0.says == "Somebody is in there" })
    }
    @Test func itOnlyCallsWhenItCantWait() {
        func calls(_ l: [Seen], awaited: [EntityID] = []) -> [Call] { Outside.calls(l, parted: [], awaited: awaited) { _ in 0 } }
        #expect(calls(days()).isEmpty); #expect(calls(days { h, b in b.states["State_Hunger"] = 1; b.states["State_Longing"] = 1; b.signs = h > 5 ? ["WarningSign_Sneezing"] : [] }).isEmpty)
        let c = calls(days { h, b in if h >= 4 { b.signs = ["WarningSign_Listless"] }; if h >= 9 { b.signs.append("WarningSign_Shivering") } }); #expect(c.map(\.title) == ["Pip is starving", "Pip is freezing"] && c.allSatisfy { !$0.text.isEmpty && $0.at > now })
        // What whoever leaves has seen already isn't said again, and nobody is woken at night.
        #expect(calls(days { _, b in b.signs = ["WarningSign_Shivering"] }).isEmpty); for h in 0..<24 { let t = Outside.morning(now + Second(h) * hour, 3600), at = ((t + 3600) % 86400) / 3600; #expect(at >= 8 && at < 22 && t >= now + Second(h) * hour && t < now + Second(h + 11) * hour) }
        let egg = days { h, b in b.hatched = nil; b.stage = h > 20 ? "LifeStage_RipeEgg" : "LifeStage_FreshEgg" }; #expect(calls(egg).isEmpty, "ripe is not yet awake"); #expect(calls(days { h, b in if h < 8 { b.hatched = nil } }, awaited: [1]).map(\.about) == ["knocked"])
    }
    /// A copy lives ahead. Whoever really lives there knows nothing of it.
    @Test func livingAheadChangesNothing() async { let k = Keeper(StandIn(now: now)), a = await k.ahead(hours: 5); #expect(a.count == 6 && a[0].now == now && a[5].now == now + 5 * hour); #expect(await k.live(until: now + 1).now == now + 1) }
}

/// Whoever sneezes doesn't need anybody today, and is seen sneezing.
@Test func aSneezeIsOnlyASneeze() {
    var b = StandIn(now: now, as: "known").seen.beings[0]; b.signs = ["WarningSign_Sneezing"]; let g = Outside([Seen(now: now, beings: [b])], parted: [], country: "wind") { _ in 0 }.glimpses[0]
    #expect(g.what == .sneezing && g.help == nil && !g.bad && g.says == "Pip has a cold" && Outside.pose(g.what).signs == ["WarningSign_Sneezing"])
}
