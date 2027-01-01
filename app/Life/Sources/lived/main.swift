// Lives recorded lives from the command line.
//
//   lived <rules.json> <life.json> ...           says of each whether it is the same life, and how long it took
//   lived <rules.json> <life.json> --at 5400     writes the whole save at that second, to compare it with Python's (tools/golden.py --at)
//   lived <rules.json> <life.json> --at 5400 --mind 7    how much creature 7 is drawn to what at that second
//   lived <rules.json> <life.json> --steps 600   a print of the save at every boundary up to there
//   lived <rules.json> <life.json> --spent 1     how long each system took, and a save at the end
//   lived <rules.json> <life.json> --only 5      only lives it, so many times over, for whoever measures from outside
//   lived <rules.json> --app 30                  what the app has to wait for after so many days: a second, a save, three days ahead, a week away
import Foundation
import Living

func read(_ path: String) throws -> [UInt8] { [UInt8](try Data(contentsOf: URL(fileURLWithPath: path))) }

var given = Array(CommandLine.arguments.dropFirst())
@MainActor func option(_ name: String) -> Int? {
    guard let at = given.firstIndex(of: name), at + 1 < given.count else { return nil }
    defer { given.removeSubrange(at...at + 1) }
    return Int(given[at + 1])
}
let at = option("--at"), steps = option("--steps"), again = option("--again") ?? 1, spent = option("--spent"), only = option("--only"), mind = option("--mind"), app = option("--app")
guard given.count >= 2 || app != nil && given.count == 1 else { print("lived <rules.json> <life.json> ... [--at second] [--steps second] [--again times]"); exit(2) }

let clock = ContinuousClock()
var began = clock.now
// Where Python goes through a list in another order lies beside it.
@MainActor func beside(_ name: String) throws -> [UInt8] { try read(URL(fileURLWithPath: given[0]).deletingLastPathComponent().appending(path: name).path) }
let rules = try Rules(Book(reading: try read(given[0]), orders: try? beside("orders.json")))
let ready = clock.now - began
var wrong = 0
if let app {
    let texts = try Texts(reading: beside("texts.json")), from = 1_775_030_400
    func time(_ what: String, _ times: Int = 1, _ does: () throws -> Void) rethrows { let t = clock.now; for _ in 0..<times { try does() }; print("\(what): \((clock.now - t) / times)") }
    for pets in [1, 3] {
        print("-- \(pets) after \(app) days")
        let home = try Household(rules, texts, NewWorld(reading: beside("start.json")), Beginning(seed: 5, createdAt: from, worldKey: "w", secret: "s"), pets: pets)
        // Two visits a day, each with a meal and a hug for everybody.
        for day in 0..<app { for (i, b) in home.shown.beings.enumerated() { for (at, act, thing) in [(0, "Action_Feed", "ThingKind_Apple"), (700, "Action_Cuddle", nil), (36_000, "Action_Feed", "ThingKind_Apple"), (36_700, "Action_Cuddle", nil)] as [(Int, String, String?)] {
            home.ask(Wish(id: "\(day)-\(i)-\(at)", at: from + day * 86_400 + at + i * 1500 + 2, kind: .act, act: act, other: b.id, thing: thing))
        } }; home.live(until: from + (day + 1) * 86_400) }
        var seen = home.shown.beings.count
        time("a second, and all there is to see then", 2000) { home.live(until: home.now + 1); seen += home.shown.beings.count }
        var save: [UInt8] = []
        time("a save", 10) { save = home.saved }
        print("  of \(save.count / 1024) KB")
        try time("opening it", 10) { _ = try Household(rules, texts, saved: save) }
        try time("three days ahead, hour by hour") { let copy = try Household(rules, texts, saved: home.saved, isCopy: true); for h in 1...72 { copy.live(until: home.now + h * 3600); seen += copy.shown.beings.count } }
        time("a week away") { home.live(until: home.now + 7 * 86_400) }
    }
    exit(0)
}
for path in given.dropFirst() {
    let golden = try Golden(URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent, reading: try read(path)), rules = golden.isCalm ? try Rules(Book(reading: try read(given[0]), orders: try? beside("orders.json"), direction: beside("calm.json"))) : rules
    if let at, let mind {
        try golden.live(rules, at: [at]) { _, life in for one in life.choices(of: mind) { print(one.inclination, one.action, one.other, one.thing, one.tool, one.place) } }
    } else if let at {
        try golden.live(rules, at: [at]) { _, life in FileHandle.standardOutput.write(Data(life.text)) }
    } else if let steps {
        try golden.live(rules, at: Array(0...steps)) { second, life in if life.now == second { print(second, sha256(life.text)) } }
    } else if let only {
        for _ in 0..<only { try golden.live(rules, at: [golden.moments.map(\.second).max() ?? 0]) { _, _ in } }
    } else if spent != nil {
        let life = try golden.begun(rules)
        life.spent = [:]
        try golden.live(rules, at: [golden.moments.map(\.second).max() ?? 0], from: life) { _, _ in }
        for (name, time) in life.spent!.sorted(by: { $0.value > $1.value }) { print(name, time / life.steps, "a step") }
        print("all", life.spent!.values.reduce(.zero, +), "in", life.steps, "steps")
        // And what it costs to keep it at the end of that life.
        life.spent = nil
        began = clock.now
        let save = life.text, written = clock.now - began
        began = clock.now
        let opened = try Stepper(rules, saved: save), read = clock.now - began
        began = clock.now
        opened.advance(to: (opened.now ?? 0) + 86_400)
        print("a save of \(save.count / 1024) KB, written in \(written) and read in \(read). A day after that is lived in \(clock.now - began)")
    } else {
        for _ in 0..<again {
            let last = golden.moments.map(\.second).max() ?? 0
            began = clock.now
            let life = try golden.live(rules, at: [last]) { _, _ in }
            let took = clock.now - began, differ = try golden.differences(rules)
            wrong += differ.isEmpty ? 0 : 1
            print("\(golden.name): \(differ.isEmpty ? "the same, to the last bit, at all \(golden.moments.count) moments" : "another life from second \(differ[0]) on"). \(life.steps) steps in \(took)")
        }
    }
}
if at == nil && steps == nil && spent == nil { print("(the rules were ready in \(ready))") }
exit(wrong == 0 ? 0 : 1)
