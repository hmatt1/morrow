// Two weeks of somebody's life, with somebody who plays, all the way from a hand to the save and back.
import Foundation
import Testing
import LivingInGame
import MorrowCore
import Playing

private let begins: Second = 1_775_030_400, berlin = TimeZone(identifier: "Europe/Berlin")!

@Test func aRealOneHatchesLivesAndIsSaved() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "playing-\(UUID().uuidString)"); defer { try? FileManager.default.removeItem(at: folder) }
    let p = Player(in: folder, country: Place.make("wind"), zone: berlin, seed: 5)
    // Nobody has seen yet who is in there. It knocks, and with the second knock back it comes out.
    var chapters: [String] = []
    try await p.visit(.init(at: begins, seconds: 60)) { p, _ in let c = "\(p.scene.chapter)".prefix { $0 != "(" }; if chapters.last != String(c) { chapters.append(String(c)) } }
    #expect(chapters == ["ripe", "hatching", "there", "living"], "\(chapters)")
    #expect(p.being?.name == "Moss" && p.scene.kept.awaited.isEmpty && p.scene.figure?.out == true)
    let id = p.being!.id
    for (day, hour) in [(0, 11), (1, 1), (1, 11), (3, 1)] { try await p.visit(.init(at: begins + Second(day * 86_400 + hour * 3600), seconds: 215)) }
    let b = try #require(p.being)
    #expect(b.id == id && b.name == "Moss" && b.death == nil && b.signs.isEmpty && p.lost.isEmpty)
    #expect(p.log.contains { $0.says.contains("eats out of your hand") || $0.says.contains("chews, and looks at you") }, "\(p.log.map(\.says))")
    #expect(p.log.contains { $0.says.contains("leans into your hand") || $0.says.contains("is warmer than it looks") })
    #expect(Pages.words.days(b, now: p.seen.now).count >= 3 && p.outside?.glimpses.isEmpty == false && p.seen.family.count == 1)
    // Nobody comes any more: the phone is told when it can't wait.
    #expect(p.calls.allSatisfy { $0.at > p.seen.now })
    print("seen doing it for \(p.shownDoing) s, on the way for \(p.onTheWay) s")
}
