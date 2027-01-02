// To other countries with somebody who really lives: whether they come along is theirs to say, and nobody is ever lost by it (app/Core, Beyond.swift).
import Foundation
import Testing
import LivingInGame
import MorrowCore

private let begins: Second = 1_775_030_400, zone = TimeZone(identifier: "UTC")!, ids = Elsewhere.all.map(\.id)
/// Somebody who came out of their egg a while ago, whom one has fed and held since then.
private func hatched(_ seed: Int) throws -> (life: Lived, now: Second, id: EntityID) {
    var l = try Lived(now: begins, zone: zone, seed: seed); let id = l.seen.beings[0].id; l.ask(.comes(at: begins)); l.ask(.act(.tapEgg, other: id, howWell: 1, at: begins + 1)); for k in 0..<6 { let t = begins + 600 + Second(k) * 1500; l.ask(.act(.feed, other: id, thing: "ThingKind_Apple", at: t)); l.ask(.act(.cuddle, other: id, at: t + 120)); l.ask(.stop(.cuddle, other: id, at: t + 420)) }
    let now = begins + 10_000; l.live(until: now); return (l, now, id)
}
private func country(_ s: Seen, _ id: EntityID) -> String? { s.family.first { $0.id == id }?.country }
/// One goes, as Game.swift asks for it, and waits for a while over there.
private func go(_ l: inout Lived, _ now: inout Second, from: String, to: String, with id: EntityID, waits: Second = 45) -> [Request] {
    let there = l.seen.there(to).beings.first?.place ?? Ring.entrance(to, from: from), together = country(l.seen, id) == from, r = Request.walks(to: there, with: together ? id : nil, at: now); l.ask(r); now += waits; l.live(until: now); return [r]
}

/// From each of the ten to each other one and back. Wherever they are, there is one of them, in one country, in a place of that country, and every request has arrived.
@Test func fromEachToEachWithSomebodyWhoLives() throws {
    var (l, now, id) = try hatched(5), here = try #require(country(l.seen, id)), came = 0, stayed = 0, asked: [Request] = []
    for from in ids { for to in ids where to != from {
        if here != from { asked += go(&l, &now, from: here, to: from, with: id, waits: 5); here = from }
        for next in [to, from] {
            let was = country(l.seen, id); asked += go(&l, &now, from: here, to: next, with: id); let s = l.seen, all = s.beings.filter { $0.id == id }, lives = try #require(country(s, id)); #expect(all.count == 1 && all[0].death == nil && Ring.country(of: all[0].place) == lives, "\(here) to \(next): \(all.map(\.place)) in \(lives)")
            #expect(lives == was || lives == next, "\(here) to \(next): it is in \(lives)"); #expect(s.heard.keys.contains(Ring.entrance(next, from: here)), "\(next) isn't there"); if was == here { if lives == next { came += 1 } else { stayed += 1 } }; here = next
        }
        // They are looked after in between, wherever they are.
        l.ask(.act(.feed, other: id, thing: "ThingKind_Apple", at: now)); now += 60; l.live(until: now); here = try #require(country(l.seen, id))
    } }
    #expect(asked.allSatisfy { l.seen.applied.contains($0.id) } || l.seen.applied.count >= 500); print("TRAVELS: came along \(came) times, stayed \(stayed) times")
}
/// Among some of them one comes along, and one stays. Whoever comes is there within half a minute, and the other one is found where it was.
@Test func oneComesAndOneStays() throws {
    var came: Int?, stayed: Int?
    for seed in 1...24 where came == nil || stayed == nil {
        var (l, now, id) = try hatched(seed); let home = try #require(country(l.seen, id)), to = Ring.next(home), b = l.seen.beings.first { $0.id == id }!; if b.death != nil { continue }; _ = go(&l, &now, from: home, to: to, with: id)
        if country(l.seen, id) == to { came = came ?? seed; #expect(l.seen.there(to).beings.map(\.id) == [id] && l.seen.there(home).beings.isEmpty && l.seen.goesOn(in: to, parted: []) == to) } else { stayed = stayed ?? seed; #expect(country(l.seen, id) == home && l.seen.goesOn(in: to, parted: []) == home); _ = go(&l, &now, from: to, to: home, with: id); #expect(l.seen.there(home).beings.map(\.id) == [id]) }
    }
    print("COMES with seed \(came ?? -1), STAYS with seed \(stayed ?? -1)"); #expect(came != nil && stayed != nil)
}
/// What is in one's hand comes along. What lies there stays.
@Test func whatIsInTheHand() throws {
    var (l, now, id) = try hatched(5); let home = try #require(country(l.seen, id)), to = Ring.next(home), ball = try #require(l.seen.things.first { $0.kind == "ThingKind_Ball" }), blanket = try #require(l.seen.things.first { $0.kind == "ThingKind_Blanket" })
    l.ask(.lifts(ball.id, at: now)); now += 3; l.live(until: now); _ = go(&l, &now, from: home, to: to, with: id, waits: 6); func place(_ t: Thing) -> String? { l.seen.things.first { $0.id == t.id }.flatMap { Ring.country(of: $0.place) } }; #expect(place(ball) == to && place(blanket) == home)
    l.ask(.lays(ball.id, at: now)); now += 3; l.live(until: now); #expect(l.seen.there(to).things.contains { $0.id == ball.id } && !l.seen.there(home).things.contains { $0.id == ball.id })
}
/// The app is closed a moment after one has set out, or while somebody comes along, or after that. The next time one is where they are, and they are whole.
@Test(arguments: [0, 1, 2, 3, 8, 19, 21, 40] as [Second]) func closedOnTheWay(_ after: Second) async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "travel-\(UUID().uuidString)"); defer { try? FileManager.default.removeItem(at: folder) }
    let (l, now, id) = try hatched(5), home = try #require(country(l.seen, id)), to = Ring.next(home), k = Keeper(l); await k.ask(.walks(to: Ring.entrance(to, from: home), with: id, at: now)); if after > 0 { _ = await k.live(until: now + after) }
    await k.ask(.goes(at: now + after)); _ = await k.catchUp(until: now + after); try await k.save(in: folder, country: after > 4 ? to : home, choices: Choices())
    let (save, again) = try #require(try Saves.read(in: folder) { ($0, try Lived(saved: Data($0.life), zone: zone)) }), q = Keeper(again, waiting: save.waiting), later = now + after + 7200; await q.ask(.comes(at: later)); let s = await q.catchUp(until: later + 5), where_ = s.goesOn(in: save.country, parted: []), b = s.there(where_).beings
    #expect(b.map(\.id) == [id] && b[0].death == nil && [home, to].contains(where_) && Ring.country(of: b[0].place) == where_, "after \(after) s: \(b.map(\.place)) in \(where_)"); let lost = await q.lost; #expect(lost.isEmpty && s.beings.count == 1)
}
/// Opened again where one is alone: life has one there, and not beside whoever stayed.
@Test func backWhereOneIsAlone() throws {
    var (l, now, id) = try hatched(5); let home = try #require(country(l.seen, id)), to = Ring.before(home), place = Ring.entrance(to, from: home); l.ask(.walks(to: place, at: now)); now += 4; l.live(until: now); l.ask(.goes(at: now)); now += 900; l.live(until: now); l.ask(.comes(at: now, in: place)); now += 3; l.live(until: now)
    let ball = try #require(l.seen.things.first { $0.kind == "ThingKind_Ball" }); l.ask(.lifts(ball.id, at: now)); now += 3; l.live(until: now); #expect(l.seen.things.first { $0.id == ball.id }.flatMap { Ring.country(of: $0.place) } == to); #expect(country(l.seen, id) == home)
}
