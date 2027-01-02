// How much of the time in which somebody is there each thing is done, in real lives: so one knows what is seen most. `DEEP=1` prints it.
import Foundation
import Testing
import LivingInGame
import MorrowCore

@Test(.enabled(if: ProcessInfo.processInfo.environment["DEEP"] != nil)) func whatIsSeenMost() throws {
    let begins: Second = 1_775_030_400; var all: [String: Int] = [:], n = 0
    for seed in 1...16 {
        var l = try Lived(now: begins, zone: TimeZone(identifier: "UTC")!, seed: seed); let id = l.seen.beings[0].id; l.ask(.comes(at: begins)); l.ask(.act(.tapEgg, other: id, howWell: 1, at: begins + 1)); l.live(until: begins + 900)
        for day in 0..<14 { for hour in [8, 13, 18, 21] {
            let t = begins + Second(day) * 86400 + Second(hour) * 3600; if t < l.seen.now { continue }; l.ask(.comes(at: t)); l.ask(.act(.feed, other: id, thing: "ThingKind_Apple", at: t + 60)); l.ask(.act(.call, other: id, at: t + 150)); l.ask(.act(.cuddle, other: id, at: t + 200)); l.ask(.stop(.cuddle, other: id, at: t + 240))
            for s in stride(from: 0, to: 300, by: 3) { l.live(until: t + Second(s)); if let b = l.seen.beings.first(where: { $0.id == id }), b.death == nil, b.hatched != nil { all[b.activity?.action ?? "stands", default: 0] += 1; n += 1 } }; l.ask(.goes(at: t + 300))
        } }
    }
    for (a, k) in all.sorted(by: { $0.value > $1.value }) { print(String(format: "SHARE|%@|%.2f", a, 100 * Double(k) / Double(n))) }
}
