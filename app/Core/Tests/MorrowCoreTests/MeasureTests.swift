// A run must not say "passed" when it didn't.
import Foundation
import Testing
@testable import MorrowCore

func second(_ ms: Double, late: Int = 0, _ warmth: Warmth = .cool) -> Span {
    var s = Span(); s.warmth = warmth
    for i in 0..<(60 - late) { s.gpu.add(ms); s.stood(i < late ? 2 / 60 : 1 / 60, rate: 60) }
    return s
}
func run(_ seconds: Int = 600, _ f: (Int) -> Span) -> Result { var r = Run(Setup()); for i in 0..<seconds { r.second(f(i)) }; return r.result(at: .now) }

@Suite struct Judging {
    @Test func times() {
        var t = Times(); #expect(t.at(0.5) == 0); for i in 1...100 { t.add(Double(i) / 10) }
        #expect(abs(t.at(0.5) - 5) < 0.06 && abs(t.at(0.95) - 9.5) < 0.06); t.add(4000); #expect(t.at(1) >= 100)
    }
    @Test func missedFrames() { let s = second(5, late: 10); #expect(s.shown == 50 && s.missed == 10); var t = Span(); t.stood(1 / 30, rate: 30); #expect(t.missed == 0) }
    @Test func good() { let r = run { _ in second(6, .warm) }; #expect(r.passed && r.minutes.count == 10 && r.words.hasPrefix("Passed.")) }
    @Test func oneSlowMinuteIsEnough() { let r = run { second($0 >= 540 ? 11 : 4) }; #expect(!r.passed && !r.fast && r.steady) }
    @Test func lateFrames() { let r = run { second(6, late: $0 >= 540 ? 2 : 0) }; #expect(!r.passed && r.fast && !r.steady) }
    @Test func hot() { let r = run { second(6, $0 == 300 ? .hot : .cool) }; #expect(!r.passed && r.warmth == .hot) }
    @Test func brokenOff() { let r = run(200) { _ in second(6) }; #expect(!r.passed && !r.whole && r.words.contains("3 min 20 s")) }
    @Test func slowerPhones() {
        func words(_ ms: [Double]) -> String { var s = Slower(); while !s.done { s.second(second(ms[s.work - 1], late: ms[s.work - 1] > 16 ? 20 : 0)) }; return s.words(rate: 60) }
        #expect(words([3, 6, 9]).contains("Even three times")); #expect(words([5, 10, 18]).contains("Twice the work fits")); #expect(words([9, 18, 27]).contains("Already twice")); #expect(words([18, 30, 50]).contains("no room left"))
    }
    @Test func isRemembered() throws { let r = run { _ in second(6) }, d = try JSONEncoder().encode([r]); #expect(try JSONDecoder().decode([Result].self, from: d)[0].words == r.words) }
}
