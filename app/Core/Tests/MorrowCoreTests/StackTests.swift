// Threads beside the main one have a stack of 512 KB on a phone, and nobody is told when it is full: the app is gone. Windows and Linux give more, so there
// it would never be seen. What runs beside the main thread, and every test, is measured here as it is built for tests, which takes far more than a release.
import Foundation
import MorrowBeasts
import Testing
@testable import MorrowCore
import MorrowStandIn

/// How deep a stack gets while something is done: all of it is written to first, and afterwards the lowest place that has changed is looked for.
private final class Depth: @unchecked Sendable {
    private let done = DispatchSemaphore(value: 0); private var deepest = 0
    private static let room = 6 << 20, looked = 5 << 20
    @inline(never) private static func fill(_ until: UInt) { withUnsafeTemporaryAllocation(byteCount: 1024, alignment: 16) { b in for i in b.indices { b[i] = 0xA5 }; if UInt(bitPattern: b.baseAddress!) > until { fill(until) } } }
    @inline(never) private static func here() -> UInt { var x = 0; return withUnsafeMutablePointer(to: &x) { UInt(bitPattern: $0) } }
    private func measure(_ work: () -> Void) {
        let top = Self.here() - 8192, low = top - UInt(Self.looked); Self.fill(low - 65536)
        let from = UnsafeRawPointer(bitPattern: low)!, n = Self.looked / 8, was = UnsafeMutablePointer<UInt64>.allocate(capacity: n); for i in 0..<n { was[i] = from.load(fromByteOffset: i * 8, as: UInt64.self) }
        work(); var i = 0; while i < n, from.load(fromByteOffset: i * 8, as: UInt64.self) == was[i] { i += 1 }; deepest = Self.looked - i * 8 + 8192; was.deallocate()
    }
    /// In KB.
    static func of(_ work: @escaping @Sendable () -> Void) -> Int { let d = Depth(), t = Thread { d.measure(work); d.done.signal() }; t.stackSize = room; t.start(); d.done.wait(); return d.deepest / 1024 }
}

@Suite struct StackTests {
    private static let now: Second = 1_800_000_000
    /// What a phone gives is 512. Whatever the system itself puts there first has to fit as well, and somebody who watches over memory takes more for all of it.
    private static let most = 320
    private static func scene(_ country: String, _ who: String = "known") -> (Encounter, StandIn) { let l = StandIn(now: now, as: who); var s = Encounter(World(Place.make(country)), l.seen); s.grow(by: l); return (s, l) }

    @Test(arguments: ["a place", "a body", "an egg that opens", "flowers", "three days", "a picture", "a portrait", "company", "a still"]) func thereIsRoomBesideTheMainThread(_ what: String) {
        let now = Self.now, kb = Depth.of {
            switch what {
            case "a place": for c in Country.all { _ = Place.make(c.id) }
            case "a body": let l = StandIn(now: now, as: "known"); _ = Outer(l.form(of: 1, at: nil)!)
            case "an egg that opens": var (s, _) = Self.scene("wind", "ripe"); let h = StandIn(now: now, as: "hatched"); s.tell(h.seen); s.grow(by: h); _ = s.act(.knock, now: now); _ = s.act(.knock, now: now); for _ in 0..<240 { s.step(1 / 30) }; _ = s.picture(0.46)
            case "flowers": var (s, _) = Self.scene("wind", "gone"); for _ in 0..<60 { s.step(1 / 30) }; _ = s.picture(0.46)
            case "three days": var l = StandIn(now: now, as: "known"); for d in 1...12 { l.live(until: now + Second(d) * 21600) }; _ = try? StandIn(saved: l.saved())
            case "a picture": for c in Country.all { var (s, l) = Self.scene(c.id); for i in 0..<60 { s.step(1 / 30); if i == 30 { _ = s.act(.happen(nil), now: now); _ = s.act(.touch, now: now); s.tell(l.seen); l.live(until: now + 5) } }; _ = s.picture(0.46) }
            case "a portrait": let (s, _) = Self.scene("wind"); _ = s.portrait("Action_Sleep", place: "PlaceKind_Den", hour: 1, aspect: 1.5)
            case "company": let l = StandIn(now: now, as: "company"); var s = Encounter(World(Place.make("wind")), l.seen); s.grow(by: l); for _ in 0..<60 { s.step(1 / 30) }; _ = s.picture(0.46)
            default: var w = World(Place.make("wood"), hour: 0.5); _ = w.still(1)
            }
        }
        print("STACK", what, kb, "KB"); fflush(stdout); #expect(kb < Self.most, "\(what) takes \(kb) KB")
    }
}
