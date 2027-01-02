// Real lives with somebody who plays, in all ten countries, and what the camera does meanwhile. The law that it keeps is in app/Core, Camera.swift.
import Foundation
import Testing
import LivingInGame
import MorrowCore

private let begins: Second = 1_775_030_400, utc = TimeZone(identifier: "UTC")!
/// Seeds of which the first egg lies in each of the countries. Whoever changes how that is drawn only has to let it look further.
private let homes: [(country: String, life: Lived)] = { var l: [String: Lived] = [:]; for s in 1...400 where l.count < 10 { let a = try! Lived(now: begins, zone: utc, seed: s), c = a.seen.goesOn(in: "nowhere", parted: []); if l[c] == nil { l[c] = a } }; return l.sorted { $0.key < $1.key }.map { ($0.key, $0.value) } }()

@Test(arguments: 0..<10) func itNeverSpinsRoundSomebody(_ n: Int) throws {
    try #require(homes.count == 10); var (country, life) = homes[n]; let id = life.seen.beings[0].id, step = 1 / 20.0; var now = begins, chance = Chance(UInt32(n + 5))
    life.ask(.comes(at: now)); life.ask(.act(.tapEgg, other: id, howWell: 1, at: now + 1)); now += 600; life.live(until: now); try #require(life.seen.beings.first?.hatched != nil)
    var s = Encounter(World(Place.make(country)), life.seen.there(country)), turned: [Double] = [], last: Double?, next = 3.0, t = 0.0, touched: Double?, swipes = 0, finger = -9.0, top = (rate: 0.0, tilt: 0.0, held: 0.0), since = 0.0, tilt: Double?, wasHeld = 0.0; s.wordsReach = 0.27; s.grow(by: life)
    func short(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
    for _ in 0..<270 {
        for _ in 0..<20 {
            var deeds: [Deed] = []
            if swipes > 0 { swipes -= 1; if swipes % 10 > 3 { deeds.append(.look(45, 2)); finger = t } } else if let u = touched { if t > u { touched = nil; deeds.append(.letGo); next = t + chance.next(0.5, 4) } else if chance.next() < 0.1 { deeds.append(.stroke(20)) } } else if t > next {
                next = t + chance.next(4, 15)
                switch Int(chance.next(0, 9)) { // turned round and left alone, above all
                case 0, 1, 2: swipes = 10 * Int(chance.next(1, 7))
                case 3, 4: touched = t + chance.next(3, 25); since = t; deeds.append(.touch)
                case 5: deeds.append(.call(nil))
                case 6: s.open(true); if let g = s.hand.first { deeds.append(.give(g)) }; s.open(false)
                case 7: deeds.append(.give(.ball))
                default: deeds.append(chance.next() < 0.5 ? .raiseHand : .happen(nil))
                }
            }
            for d in deeds { for r in s.act(d, now: now) { life.ask(r) } }; s.step(step); t += step
            let e = s.world.eye, yaw = atan2(e.back.x, e.back.z), d = last.map { short(yaw - $0) } ?? 0, free = t - finger > 0.2, up = asin(e.back.y); last = yaw
            turned.append(free ? abs(d) : 0); if free { top.rate = max(top.rate, abs(d) / step); if let tilt { top.tilt = max(top.tilt, abs(up - tilt) / step) } }; tilt = up
            if touched != nil, t - since > 2, free { wasHeld += d; top.held = max(top.held, abs(wasHeld)) } else { wasHeld = 0 }
        }
        now += 1; life.live(until: now); s.tell(life.seen.there(country)); if !s.needs.isEmpty { s.grow(by: life) }
    }
    let most = stride(from: 0, to: turned.count - 200, by: 10).map { turned[$0..<($0 + 200)].reduce(0, +) }.max()!
    // 13 degrees a second, 125 in ten seconds. Held, only the little that a hand that holds it sways.
    #expect(top.rate < 0.23 && most < 2.2 && top.held < 0.25 && top.tilt < 0.8, "\(country): up to \(top.rate) a second, \(most) in ten, \(top.held) round somebody held, tilts by \(top.tilt)")
    print("camera in \(country): \(top.rate) \(most) \(top.held) \(top.tilt)")
}
