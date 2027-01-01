// The arithmetic against Python's own (simulation/numbers.py), bit for bit. tools/golden.py numbers writes what it comes to there.
#if DEBUG
import Testing
@testable import Living

private let numbers = try! JSON(reading: file("numbers.json"))
/// Numbers are written as their bits, so that reading and writing them can't hide anything.
private func real(_ v: JSON) -> Double { Double(bitPattern: UInt64(v.text!, radix: 16)!) }

@Test(arguments: ["exp2", "ln", "turn_cos", "triangle", "gumbel"]) func theSameArithmetic(_ name: String) {
    func does(_ x: Double) -> Double {
        switch name { case "exp2": Living.exp2(x); case "ln": Living.ln(x); case "turn_cos": Living.turnCos(x); case "triangle": Living.triangle(x); default: Living.gumbel(x) }
    }
    for pair in numbers[name].list { let x = real(pair.list[0]); #expect(does(x).bitPattern == real(pair.list[1]).bitPattern, "\(name) of \(x)") }
}

@Test func theSameChance() {
    for one in numbers["drawn"].list {
        let draw = Draw()
        for what in one.list[0].list { if let n = what.int { draw.add(n) } else { draw.add(what.text!) } }
        #expect(draw.number().bitPattern == real(one.list[1]).bitPattern, "\(one.list[0])")
    }
}

@Test func theSameText() {
    for one in numbers["texts"].list { #expect(pythonText(real(one.list[0])) == one.list[1].text) }
    #expect(sha256([]) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
    #expect(sha256(Array(repeating: 0x61, count: 1_000_000)) == "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0")
}

/// The table that nearly everything is looked up in, against Swift's own, with keys that crowd together.
@Test func aTableForgets() {
    var table = Table(), real: [UInt64: Int] = [:], chance = SystemRandomNumberGenerator()
    defer { table.free() }
    for i in 0..<40_000 {
        let key = UInt64.random(in: 0..<600, using: &chance) << (i % 3 * 8)
        if Bool.random(using: &chance) { table[key] = i; real[key] = i } else { table.remove(key); real[key] = nil }
        if i % 500 == 0 { #expect((0..<600).allSatisfy { k in [0, 8, 16].allSatisfy { table[UInt64(k) << $0] == real[UInt64(k) << $0] ?? -1 } }) }
    }
}

@Test func theSameDays() {
    for one in numbers["days"].list { let d = one.list[0].int!; #expect(written(day: d) == one.list[1].text && dayNumber(written: one.list[1].text!) == d) }
    for one in numbers["months"].list { #expect(lastMonth(one.list[0].int!, one.list[1].int!, one.list[2].int!) == one.list[3].int) }
    for one in numbers["dates"].list { #expect(lastDate(one.list[0].int!, one.list[1].int!, one.list[2].int!) == one.list[3].int) }
}
#endif
