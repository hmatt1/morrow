// What life is told of a tap on something in the country: that it sounded, that something fell, or that somebody fled (World.came, Encounter.tells).
import Foundation
import MorrowStandIn
import Testing
@testable import MorrowCore

@Suite struct TellsTests {
    private static let now: Second = 1_800_000_000, ids = Country.all.map(\.id)
    private static func scene(_ id: String, _ place: String = "PlaceKind_Clearing") -> Encounter {
        let l = StandIn(now: now, as: "known"); var s = l.seen; s.beings[0].place = place; s.beings[0].activity = nil; var e = Encounter(World(made[id] ?? Place.make(id)), s); e.grow(by: l); for _ in 0..<60 { e.step(1 / 30) }; _ = e.picture(0.46); return e
    }
    private static func live(_ e: inout Encounter, _ s: Double) { for _ in 0..<Int((s * 30).rounded()) { e.step(1 / 30) } }
    private static func all(_ e: Encounter, _ good: (Asked?) -> Bool) -> [(x: Double, y: Double)] {
        var l: [(x: Double, y: Double)] = []; for j in 0..<36 { for i in 0..<18 { let p = (x: 0.06 + 0.051 * Double(i), y: 0.03 + 0.026 * Double(j)); switch e.under(p.x, p.y, finger: 26.0 / 852) { case .ground, .own: if good(e.world.asked(at: p)) { l.append(p) }; default: break } } }; return l
    }

    /// By what an answer does: somebody small counts before what falls, that before what only sounds, and water that drips is only heard.
    @Test func whichOfTheThree() {
        typealias A = Answers; let fled = A.Part(.wings, .flies, 1, 0.1, .beast, late: 0.1), leaf = A.Part(.leaf, .flutters, 3, 0.05), drop = A.Part(.chip, .falls, 3, 0.01, .water), fluff = A.Part(.puff, .drifts, 4, 0.01, .pale), eyes = A.Part(.eyes, .looks, 1, 0.1, .pale)
        #expect(A.came([leaf, fled]) == .flees && A.came([eyes, leaf]) == .flees && A.came([leaf, drop]) == .falls && A.came([drop, fluff]) == .sounds && A.came([]) == .sounds); #expect(A.Came.sounds < .falls && A.Came.falls < .flees && A.Came.all.count == 3)
        for m in [Matter.wood, .stone, .leaf, .flower, .reed, .bone] { let c = Set(A.replies(m).map { A.came($0) }); #expect(c.contains(.flees) && c.count >= 2, "\(m): \(c)") }
    }
    /// In the game: what is near is told of in the same moment, as an act of the player's with nobody as its other. What is far off or in the sky isn't, nor the land, to which they are called as before.
    @Test(arguments: ids) func whatIsTold(_ id: String) {
        let e = Self.scene(id); var near = 0, far = 0
        for p in Self.all(e, { $0 != nil }) {
            guard let q = e.world.asked(at: p) else { continue }; var w = e; let r = w.taps(p, all: true), told = r.filter { $0.act.map(Answers.Came.all.contains) == true }, word = e.world.place.country.word.act
            if ["sky", "land", "moon"].contains(q.name) || length(q.at - e.world.eye.at) > World.beyond { far += 1; #expect(told.isEmpty && w.world.came == nil, "\(id) \(p) \(q.name) \(length(q.at - e.world.eye.at)) m, told \(told.count), \(String(describing: w.world.came))") }
            else { near += 1; #expect(told.count == 1 && told[0].other == nil && told[0].spot != nil || r.contains { $0.act == word }, "\(id) \(p) \(q.name): \(r.map { $0.act?.rawValue ?? "" })"); #expect(!r.contains { $0.act == Act.call }, "\(id) \(p) \(q.name)") }
        }
        #expect(far > 0, "\(id): \(near) near, \(far) far"); print("TOLD", id, near, far)
        if let p = Self.all(e, { $0 == nil }).first(where: { if case .ground = e.under($0.x, $0.y, finger: 26.0 / 852) { e.leads($0.x, $0.y) == nil } else { false } }) { var w = e; let r = w.taps(p, all: true); #expect(r.count == 1 && r.first?.act == Act.call && w.world.came == nil, "\(id): \(r.map { $0.act?.rawValue ?? "" })") }
    }
    /// Of many taps life hears once, and again only after ten seconds in which nobody has touched anything. The picture answers each of them.
    @Test func onceForMany() throws {
        // Where that is changes a little, for the view goes along with them.
        func near(_ e: Encounter) throws -> (x: Double, y: Double) { try #require(Self.all(e) { q in q.map { $0.root == nil && $0.id == nil && $0.name != "sky" && $0.far < 11 } == true }.first { e.leads($0.x, $0.y) == nil }, "nothing near by") }; func told(_ r: [Request]) -> Int { r.filter { $0.act.map(Answers.Came.all.contains) == true }.count }
        var e = Self.scene("heath"); #expect(told(e.taps(try near(e), all: true)) == 1); for _ in 0..<5 { Self.live(&e, 3); let was = e.world.sounds.taps; #expect(told(e.taps(try near(e), all: true)) == 0); Self.live(&e, 0.1); #expect(e.world.sounds.taps > was) }; Self.live(&e, 10.5); #expect(told(e.taps(try near(e), all: true)) == 1)
    }
    /// Not while a hand has to do with them: that would let go of them.
    @Test func notWithAHandOnThem() throws {
        var e = Self.scene("heath"); let p = try #require(Self.all(e) { q in q.map { $0.root == nil && $0.id == nil && $0.name != "sky" && $0.far < 11 } == true }.first { e.leads($0.x, $0.y) == nil }); _ = e.act(.touch, now: Self.now); let r = e.taps(p, all: true); #expect(r.isEmpty && e.world.came != nil, "\(r.map { $0.act?.rawValue ?? "" })")
    }
    /// A word of the country's own goes before that: who knocks at the canyon's wall has called.
    @Test func aWordGoesFirst() throws {
        var e = Self.scene("canyon"); var p: (x: Double, y: Double)?; for j in 0..<90 where p == nil { for i in 0..<45 where p == nil { let x = 0.05 + Double(i) * 0.02, y = 0.95 - Double(j) * 0.01; if e.under(x, y) == .own(World.wall), e.world.asked(at: (x, y)) == nil { p = (x, y) } } }
        let at = try #require(p), word = e.world.place.country.word.act, r = e.taps(at, all: true).filter { $0.kind == .act }; #expect(r.count == 1 && r.first?.act == word)
    }
}
