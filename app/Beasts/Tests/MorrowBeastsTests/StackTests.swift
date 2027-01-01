// How much stack it takes. Apple gives every thread but the main one 512 KB, on a phone as well, and a debug build gives every closure and every value
// in between a place of its own. So whoever grows somebody beside the main thread has little room, and nobody notices on a computer with megabytes of it.
//
//     swift test --filter Stack                      a debug build, which is what takes the most
//     swift test -Xswiftc -O --filter Stack          as it is on a phone
import Dispatch
import Foundation
import Testing
@testable import MorrowBeasts
#if os(Windows)
import WinSDK
#endif

/// Does it on a thread with so many KB, and says how many of them were touched, where the system can tell. Without enough of them the whole test run ends here.
@discardableResult private func onThread(_ kb: Int, _ f: @escaping @Sendable () -> Void) -> Int? {
    final class Box: @unchecked Sendable { var used: Int? }; let box = Box(), done = DispatchSemaphore(value: 0)
    let t = Thread {
        f()
        #if os(Windows)
        // What a thread has touched is committed, and below that come a guard and what is only reserved.
        var low: ULONG_PTR = 0, high: ULONG_PTR = 0; GetCurrentThreadStackLimits(&low, &high); var at = low, m = MEMORY_BASIC_INFORMATION()
        while at < high, VirtualQuery(UnsafeRawPointer(bitPattern: UInt(at)), &m, SIZE_T(MemoryLayout<MEMORY_BASIC_INFORMATION>.size)) != 0 { if m.State == DWORD(MEM_COMMIT), m.Protect == DWORD(PAGE_READWRITE) { box.used = Int(high - at) / 1024; break }; at += ULONG_PTR(m.RegionSize) }
        #endif
        done.signal()
    }
    t.stackSize = kb * 1024; t.start(); done.wait(); return box.used
}

private let flat = Ground { _, _ in 0 }
/// Those with the most triangles, the most parts and the most legs among descendants, and one of ours.
private let largest: [Body] = {
    let all = (0..<12).flatMap { strangers(valley: $0) }; func most(_ f: (Plan) -> Int) -> Body { all.max { f(Plan($0)) < f(Plan($1)) }! }
    return [most { $0.pool.count }, most { $0.bones }, most { $0.legs.count }, Body.samples.first { $0.id == "umber" }!]
}()

/// Every action once, by whoever does it and by whoever it is done to.
private func playAll(_ g: Grown) {
    var s = [Stuff(1, .cloth, at: .zero, size: 0.5, flat), Stuff(2, .high, at: V3(1, 0, 1), size: 0.5, flat), Stuff(3, .ball, at: V3(1, 0.2, 0), size: 0.2, flat)]
    for a in Activity.looks.keys { for t in 1...3 { var x = Beast(g, flat); for i in 0..<20 { var n = Now(); n.performance = Performance(a, itself: t != 2, age: Double(i) / 4, thing: t, other: .init(at: V3(0, 0, 2), head: V3(0, 1, 2), player: true)); x.step(0.25, Double(i) / 4, n, flat, &s) } } }
}
/// Whether this is a build that gives everything a place of its own.
private let slow: Bool = { var d = false; assert({ d = true; return true }()); return d }()

@Suite(.serialized) struct Stack {
    /// The largest descendants, as an egg, as a child and grown, and standing there alive: on a thread with 256 KB, half of what Apple gives. Optimized with 128.
    @Test func growsInLittleRoom() {
        for b in largest { onThread(slow ? 256 : 128) { _ = Egg(b); for d in [0.0, 3, nil] as [Double?] { let g = Grown(b, day: d); var x = Beast(g, flat); x.become(g, flat) } } }
    }
    /// And everything they ever do, with 384. What holds them has a stack of its own to think of.
    @Test func playsInLittleRoom() { let g = Grown(largest[0]); onThread(slow ? 384 : 128) { playAll(g) } }

    /// Each of the things that happen when somebody grows, moves and is drawn, by itself on a thread with plenty: what each takes.
    @Test func howMuch() {
        let b = largest[0], egg = Egg(b), g = Grown(b), plan = Plan(b); var l: [(String, Int)] = []
        func say(_ n: String, _ f: @escaping @Sendable () -> Void) { if let k = onThread(4096, f) { l.append((n, k)) } }
        say("nothing") {}; say("Plan") { _ = Plan(b) }; say("Plan of a child") { _ = Plan(b, age: Age(day: 2), ref: nil) }; say("Egg") { _ = Egg(b) }; say("Grown") { _ = Grown(b) }; say("Grown, a child") { _ = Grown(b, day: 2) }; say("Hair") { _ = Hair(plan) }
        say("Beast") { _ = Beast(g, flat) }; say("a step") { var x = Beast(g, flat); for i in 0..<60 { x.step(1 / 60, Double(i) / 60, Now(.greet), flat) } }; say("an egg's step") { var e = egg; e.step(1 / 60, 0, flat) }
        say("all plays") { playAll(g) }
        say("samples") { _ = Body.samples.count }
        for (n, k) in l { print("at most, stack for \(n): \(k) KB") }
    }
}
