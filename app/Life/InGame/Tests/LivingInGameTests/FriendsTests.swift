// Two worlds whose pets meet, with the real `Home` of app/Friends between them: an egg for each, and what a life makes of it.
import Foundation
import Testing
import LivingAmongFriends
import LivingInGame
import MorrowCore
import MorrowFriends

private let begins: Second = 1_775_030_400, here = TimeZone(identifier: "Europe/Berlin")!
/// Somebody who has found an egg and held it until somebody came out of it.
private func somebody(_ seed: Int, called name: String) throws -> Lived {
    var l = try Lived(now: begins, zone: here, seed: seed)
    let egg = l.seen.beings[0].id
    l.ask(.act(.warmEgg, other: egg, at: begins + 3)); l.live(until: begins + 600)
    l.ask(.name(name, for: egg, at: begins + 601)); l.ask(.goes(at: begins + 700)); l.live(until: begins + 3 * 86400)
    try #require(l.seen.beings[0].hatched != nil && l.seen.beings[0].name == name)
    return l
}
/// Both meet and both say yes. The homes as they are then, and the egg that is for each.
private func agree(_ a: Visitor, _ b: Visitor, visit: String = "v", at now: MorrowFriends.Moment) throws -> (Home, Home) {
    var one = a.home(at: now), other = b.home(at: now)
    func meet(_ ours: Visitor, _ home: Home, _ theirs: Visitor, _ guest: Home, _ side: Side) -> Meet {
        Meet(visitKey: visit, ourPet: ours.pet.parent.key, ourSide: side, ourHomeKey: ours.pet.homeKey, ourRun: home.run, introduces: guest.introduce(theirs.pet.parent.key, looks: theirs.pet.looks), theirWorldKey: theirs.worldKey, theirBranch: theirs.pet.branch, theirHomeKey: theirs.pet.homeKey, commonRules: Book.standard.newest.version, canPair: true)
    }
    let first = meet(a, one, b, other, .first), second = meet(b, other, a, one, .second)
    var toOther = one.begin(first, at: now), toOne = other.begin(second, at: now)
    toOther += one.consent(in: visit, offerPart: "o-1", parent: a.pet.parent, hasRoom: a.pet.hasRoom, at: now + 10)
    toOne += other.consent(in: visit, offerPart: "o-2", parent: b.pet.parent, hasRoom: b.pet.hasRoom, at: now + 12)
    for _ in 0..<6 { let (x, y) = (toOther, toOne); toOther = []; toOne = []; for s in x { toOne += other.hear(s, at: now + 14) }; for s in y { toOther += one.hear(s, at: now + 14) } }
    return (one, other)
}

@Test func anEggOfAFriendComesToEachOfThem() throws {
    var (a, b) = (try somebody(3, called: "Moss"), try somebody(8, called: "Umber"))
    let now = a.seen.now, pets = (a.seen.beings[0], b.seen.beings[0])
    let x = try Visitor(#require(a.introduces(pets.0.id))), y = try Visitor(#require(b.introduces(pets.1.id)))
    #expect(x.worldKey != y.worldKey && x.pet.hasRoom && !x.lineages.isEmpty && x.pet.homeKey.hasPrefix(x.worldKey + "/"))
    #expect(x.pet.looks["nameShown"]?.asText == "Moss" && (x.pet.looks["partsSeen"]?.asList?.count ?? 0) > 5)
    let (one, other) = try agree(x, y, at: MorrowFriends.Moment(now - begins))
    let egg = try #require(one.eggsToCome.first), theirs = try #require(other.eggsToCome.first)
    #expect(egg.childKey != theirs.childKey && egg.forHome == x.pet.homeKey)

    // Without our own seal nobody believes it, and what is damaged isn't read.
    let told = try #require(one.tells(of: egg)), pairing = String(decoding: told, as: UTF8.self)
    try a.tell(Array(pairing.replacingOccurrences(of: "\"returnsSeal\":\"", with: "\"returnsSeal\":\"0").utf8)); a.live(until: now + 5)
    #expect(a.seen.beings.count == 1 && a.seen.awaited.isEmpty)
    #expect(throws: (any Error).self) { try a.tell(Array(pairing.replacingOccurrences(of: "Gene_BodyGrowth", with: "Gene_Nobody").utf8)) }
    #expect(throws: (any Error).self) { try a.tell(Array("{\"approves\":{}}".utf8)) }

    try a.tell(told); try b.tell(try #require(other.tells(of: theirs)))
    a.live(until: now + 10); b.live(until: now + 10)
    let young = try #require(a.seen.beings.first { $0.hatched == nil })
    #expect(a.seen.beings.count == 2 && b.seen.beings.count == 2 && young.place.hasPrefix("PlaceKind_") && a.seen.awaited.isEmpty)
    #expect(a.seen.family.first { $0.id == young.id }?.parents.contains(pets.0.id) == true, "one of its parents lives here")
    // The same again, also after a save, is the same egg.
    try a.tell(told); a.live(until: now + 20); a = try Lived(saved: a.saved(), zone: here); try a.tell(told); a.live(until: now + 40)
    #expect(a.seen.beings.count == 2)

    // It is an egg like any other: somebody holds it, and somebody comes out who has something of both.
    a.ask(.comes(at: now + 86_500)); a.ask(.act(.warmEgg, other: young.id, at: now + 86_510)); a.live(until: now + 86_510 + 1801)
    a.ask(.act(.warmEgg, other: young.id, at: now + 88_400)); a.live(until: now + 88_400 + 1801); a.ask(.goes(at: now + 90_300)); a.live(until: now + 4 * 86_400)
    let grown = try #require(a.seen.beings.first { $0.id == young.id })
    #expect(grown.hatched != nil, "a day and an hour in somebody's hands: \(grown)")
    #expect((a.form(of: young.id, at: nil) != nil))
    let child = try Visitor(#require(a.introduces(young.id)))
    #expect(Set(child.lineages.map(\.key)).isSuperset(of: [x.pet.parent.key, y.pet.parent.key, egg.childKey]))
    let ofOurs = Set(x.pet.parent.firstSet.blocks.flatMap(\.alleles).map(\.address)), ofTheirs = Set(y.pet.parent.firstSet.blocks.flatMap(\.alleles).map(\.address))
    let its = Set((child.pet.parent.firstSet.blocks + child.pet.parent.secondSet.blocks).flatMap(\.alleles).map(\.address))
    #expect(!its.isDisjoint(with: ofOurs) && !its.isDisjoint(with: ofTheirs))
    #expect(try Lived(saved: a.saved(), zone: here).seen.beings.count == 2)
}

/// A home that was kept goes on with its world, in the next run of the app, and never with another world.
@Test func aHomeIsOfItsWorld() throws {
    let a = try somebody(3, called: "Moss"), x = try Visitor(#require(a.introduces(a.seen.beings[0].id)))
    let home = x.home(at: 10), again = try Visitor(#require(Lived(saved: a.saved(), zone: here).introduces(a.seen.beings[0].id)))
    #expect(again.worldKey == x.worldKey && again.run != x.run && again.home(home, at: 20).run == again.run && again.home(home, at: 20).ours == home.ours)
    let ash = try somebody(5, called: "Ash"), other = try Visitor(#require(ash.introduces(ash.seen.beings[0].id)))
    #expect(other.home(home, at: 20).worldKey == other.worldKey)
    #expect(try ash.introduces(999) == nil && Lived(now: begins, zone: here, seed: 2).introduces(Lived(now: begins, zone: here, seed: 2).seen.beings[0].id) == nil, "an egg goes on no visit")
}
