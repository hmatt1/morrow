// The law of the camera (Camera.swift), whatever anybody asks of it. That real lives keep it in every country is tested in app/Life/InGame.
import Foundation
import Testing
@testable import MorrowCore

@Suite struct CameraTests {
    private let land = Place.make("wind").land
    private func short(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
    private func who(_ x: Double = 0, _ z: Double = 0) -> Follow.Who { .init(at: V3(x, land.y(x, z) + 0.4, z), speed: 0, heading: 0) }

    /// Somebody who turns round and round, lies down and gets up, and is wanted from somewhere else all the time.
    @Test func itNeverSpins() {
        for seed in 1...6 as ClosedRange<UInt32> {
            var f = Follow(), r = Chance(seed), side = 0.0, held = false, last: Double?, tilt: Double?, turned: [Double] = [], x = 0.0, lens = Cast.Lens(), way = 0.0, flips = 0
            for i in 0..<36000 { // ten minutes
                if r.next() < 0.02 { side += r.next(-3, 3) }; if r.next() < 0.002 { held.toggle() }; if r.next() < 0.03 { lens.pitch = r.next(0.05, 0.16); lens.rise = r.next(-0.5, 1); lens.sky = r.next(0, 0.23); lens.near = r.next(2, 9) }; x += 0.02 * sin(Double(i) / 700)
                f.look(lens, drift: 0, tilt: 0, 1 / 60, instant: i == 0); f.step(1 / 60, who(x), land, near: lens.near, side: side, still: held, instant: i == 0)
                let d = last.map { short(f.yawNow - $0) } ?? 0, t = asin(f.eye.back.y); last = f.yawNow; turned.append(abs(d)); if abs(d) > 1e-4, d * way < 0 { flips += 1 }; if abs(d) > 1e-4 { way = d }
                #expect(abs(d) * 60 <= Follow.quickest + 1e-9); if let was = tilt, abs(t - was) * 60 > 0.9 { Issue.record("it tilts by \(t - was) at once") }; tilt = t
            }
            let most = stride(from: 0, to: turned.count - 600, by: 60).map { turned[$0..<($0 + 600)].reduce(0, +) }.max()!; #expect(most < 2 && flips < 40, "\(most) in ten seconds, \(flips) times the other way in ten minutes")
        }
    }
    /// The first player turned it round a few times, and six seconds later it turned all of that back in one go.
    @Test func whatAFingerHasTurnedStays() {
        var f = Follow(); f.step(1 / 60, who(), land, near: 5, side: 0, instant: true); f.drift = 0; for _ in 0..<60 { f.drag(-50, 0); f.step(1 / 60, who(), land, near: 5, side: 0, instant: false) }
        let there = f.yawNow; #expect(there > 18); for i in 0..<7200 { f.step(1 / 60, who(), land, near: 5, side: i % 900 < 450 ? 2 : -1, instant: false) }; #expect(abs(f.yawNow - there) < 1e-9)
        // They have gone somewhere else, and it goes there from where it is, the short way.
        var far = 0.0; for _ in 0..<3600 { let was = f.yawNow; f.step(1 / 60, who(4), land, near: 5, side: 0.5, instant: false); far += abs(f.yawNow - was) }; #expect(far < .pi && abs(short(f.yawNow - 0.5)) < 0.05)
    }
    @Test func nobodyWhoIsHeldIsCircled() {
        var f = Follow(); f.step(1 / 60, who(), land, near: 5, side: 0, instant: true); f.drift = 0; for _ in 0..<1020 { f.step(1 / 60, who(), land, near: 5, side: 2, instant: false) }; #expect(f.yawNow > 0.1 && f.yawNow < 1)
        for _ in 0..<120 { f.step(1 / 60, who(), land, near: 5, side: 2, still: true, instant: false) }; let there = f.yawNow; for _ in 0..<3600 { f.step(1 / 60, who(), land, near: 5, side: 2, still: true, instant: false) }; #expect(abs(f.yawNow - there) < 0.01)
    }
}
