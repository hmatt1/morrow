// The same lives as in Python. Each file in Golden/ has what a world began with, or a save it goes on from, every input there was, and a print of the
// whole save at chosen seconds. One print that is the same says that everything in it is: who is there, what each knows and wants, and every number to
// its last bit. tools/golden.py writes them, and helps to find out where a life goes another way.
import Foundation
import Testing
import Definitions
import Living

func file(_ name: String) throws -> [UInt8] { [UInt8](try Data(contentsOf: Bundle.module.bundleURL.appending(path: "Golden").appending(path: name))) }
func golden(_ name: String) throws -> Golden { try Golden(name, reading: file(name + ".json")) }
let rules = try! Definitions.rules.get(), texts = try! Definitions.texts.get(), start = try! Definitions.start.get()

/// Every recorded life.
let lives: [String] = try! FileManager.default.contentsOfDirectory(at: Bundle.module.bundleURL.appending(path: "Golden"), includingPropertiesForKeys: nil).map(\.lastPathComponent)
    .filter { $0.hasSuffix(".json") && !$0.hasSuffix(".diary.json") && $0 != "numbers.json" }.map { String($0.dropLast(5)) }.sorted()
/// A life of 190 days takes a while when nothing is optimized. With ALL_LIVES in the environment they are lived all the same.
#if DEBUG
let short = ProcessInfo.processInfo.environment["ALL_LIVES"] != nil ? lives : lives.filter { !["a-whole-life", "crowd", "storms", "midwinter", "wing", "second-pair", "old-tricks", "siblings"].contains($0) }
#else
let short = lives
#endif

@Test func thereAreLivesToCompare() { #expect(lives.count >= 30, "where are the recorded lives? \(lives)") }

@Test(arguments: lives) func recordedWithTheseDefinitions(_ name: String) throws {
    let life = try golden(name)
    #expect(try life.recorded["rules"].text == Definitions.rules(isCalm: life.isCalm).book.print, "the definitions are others than those \(name) was recorded with: run tools/export_rules.py, and then tools/golden.py write")
}

@Test(arguments: short) func theSameLife(_ name: String) throws {
    let life = try golden(name), differ = try life.differences(Definitions.rules(isCalm: life.isCalm))
    #expect(differ.isEmpty, "\(name) is another life from second \(differ.first ?? 0) on. tools/golden.py differ shows where")
}

/// An app is closed in the middle of a meal, a second after something was asked, and as somebody sleeps. That changes nothing.
@Test(arguments: short) func theSameLifeHoweverOftenItIsClosed(_ name: String) throws {
    let life = try golden(name), first = life.recorded["begins"]["components"]["Clock"]["0"]["lastBoundary"].int ?? 0, last = life.moments.map(\.second).max() ?? 0
    let differ = try life.differences(Definitions.rules(isCalm: life.isCalm), closing: [1, 7, 61, 633, 2461, 5800, 20_011, 86_411, 200_003].map { first + $0 }.filter { $0 < last })
    #expect(differ.isEmpty, "\(name) is another life from second \(differ.first ?? 0) on when it is closed in between")
}

/// Whoever asks more often how somebody is doing changes nothing either.
@Test func theSameLifeHoweverOftenOneLooks() throws {
    let life = try golden("two-in-winter"), last = 86_400
    var once = "", often = ""
    try life.live(rules, at: [last]) { _, l in once = sha256(l.text) }
    try life.live(rules, at: Array(stride(from: 1, to: last, by: 397)) + [last]) { s, l in if s == last { often = sha256(l.text) } }
    #expect(once == often)
}

@Test func anotherSeedIsAnotherLife() throws {
    func text(_ seed: Int) -> [UInt8] {
        let life = Stepper(rules, Beginning(seed: seed, createdAt: 1_775_030_400, worldKey: "w", secret: "s"))
        try? life.ask(.record(["founds": .text("Species_Morrow")]), at: 0, sequence: 1, id: "a")
        life.advance(to: 7200)
        return life.text
    }
    #expect(text(1) == text(1))
    #expect(text(1) != text(2))
}

/// Every life whose diary was recorded, too.
let diaries = try! FileManager.default.contentsOfDirectory(at: Bundle.module.bundleURL.appending(path: "Golden"), includingPropertiesForKeys: nil).map(\.lastPathComponent).filter { $0.hasSuffix(".diary.json") }.map { String($0.dropLast(11)) }.sorted()
@Test func thereAreDiariesToCompare() { #expect(diaries.count >= 14, "where are the recorded diaries? \(diaries)") }

/// Also when the app is closed in between, and the diary with it.
@Test(arguments: diaries, [false, true]) func theSameWordsInTheDiary(_ name: String, closed: Bool) throws {
    let life = try golden(name), wanted = try JSON(reading: file(name + ".diary.json"))
    let first = life.recorded["begins"]["components"]["Clock"]["0"]["lastBoundary"].int ?? 0
    var diaries: [Diary] = []
    try life.live(rules, closing: closed ? [90, 7201, 50_000, 86_390, 86_400, 140_000].map { first + $0 } : [], opened: { _, next in
        diaries = diaries.map { Diary(next, texts, saved: $0.saved) }
        for one in diaries { next.write(one) }
    }) { _, l in
        // A diary begins with the first of these moments at which somebody is there, as in tools/golden.py.
        for pet in l.pets where !diaries.contains(where: { $0.pet == pet }) { let one = Diary(l, of: pet, texts); diaries.append(one); l.write(one) }
    }
    #expect(Set(diaries.map { String($0.pet) }) == Set(wanted.record.keys))
    for one in diaries {
        let days = wanted[String(one.pet)].list
        #expect(one.days.count == days.count, "\(name), pet \(one.pet)")
        for (mine, python) in zip(one.days, days) {
            #expect(mine.date == python.list[0].text)
            #expect(mine.lines.map(\.text) == python.list[1].texts, "\(name), pet \(one.pet), \(mine.date)")
        }
    }
}
