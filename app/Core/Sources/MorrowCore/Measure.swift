// How a run is judged, and how that is said in plain words. Only numbers go in, so all of it is tested without a phone.
import Foundation

/// How warm the phone is, as iOS says it. iOS gives four steps and no degrees.
public enum Warmth: Int, Codable, Sendable, Comparable {
    case cool, warm, hot, tooHot
    public static func < (a: Warmth, b: Warmth) -> Bool { a.rawValue < b.rawValue }
    public var words: String { ["not warm", "a little warm", "hot", "too hot"][rawValue] }
}

/// Times of pictures in milliseconds, counted in steps of a twentieth, so that ten minutes take no more room than one second.
public struct Times: Sendable {
    private var bins = [Int](repeating: 0, count: 2001)
    public private(set) var count = 0
    public init() {}
    public mutating func add(_ ms: Double) { bins[min(2000, max(0, Int(ms * 20)))] += 1; count += 1 }
    public mutating func add(_ o: Times) { for i in bins.indices { bins[i] += o.bins[i] }; count += o.count }
    /// The time that this share of all pictures stays under: .5 is the median, .95 what the slowest 5% begin with.
    public func at(_ share: Double) -> Double {
        guard count > 0 else { return 0 }
        var n = 0; let want = Int((Double(count) * share).rounded(.up))
        for (i, b) in bins.enumerated() { n += b; if n >= max(1, want) { return (Double(i) + 0.5) / 20 } }
        return 100
    }
}

/// One second, or one minute, of a run.
public struct Span: Sendable {
    public var gpu = Times(), shown = 0, missed = 0, warmth = Warmth.cool
    public init() {}
    /// The share of pictures that came when they were due.
    public var kept: Double { shown + missed == 0 ? 0 : Double(shown) / Double(shown + missed) }
    public mutating func add(_ o: Span) { gpu.add(o.gpu); shown += o.shown; missed += o.missed; warmth = max(warmth, o.warmth) }
    /// A picture stood on the screen for so long. At 60 frames that is a sixtieth; anything more is a picture that didn't come.
    public mutating func stood(_ seconds: Double, rate: Int) { shown += 1; missed += max(0, Int((seconds * Double(rate)).rounded()) - 1) }
}

/// What was switched on, and where.
public struct Setup: Codable, Sendable, Equatable {
    public var phone = "", system = "", build = "", country = "wind", size = "", rate = 60, samples = 4, blades = 100, sharpness = 100, work = 1, brightness = 0, charging = false, saving = false
    public init() {}
    public var words: String {
        var l = ["\(phone), iOS \(system), build \(build)", "\(country == "heath" ? "Heath" : "Wind country"), \(size) pixels, \(samples) samples\(country == "heath" ? "" : ", \(blades)% of the grass"), goal \(rate) frames", "brightness \(brightness)%"]
        if work > 1 { l.append("every picture drawn \(work) times") }
        if charging { l.append("it was charging, which makes a phone warm by itself") }
        if saving { l.append("Low Power Mode was on, which slows a phone down") }
        return l.joined(separator: ", ")
    }
}

public struct Result: Codable, Sendable, Identifiable {
    public struct Minute: Codable, Sendable { public let median, slow, kept: Double; public let warmth: Warmth }
    public let id: UUID, date: Date, setup: Setup, seconds: Int, whole: Bool, minutes: [Minute]
    public static let goal = 10.0, keep = 0.99

    /// The worst minute counts, not the average: warmth comes late.
    public var median: Double { minutes.map(\.median).max() ?? 0 }
    public var slow: Double { minutes.map(\.slow).max() ?? 0 }
    public var kept: Double { minutes.map(\.kept).min() ?? 0 }
    public var warmth: Warmth { minutes.map(\.warmth).max() ?? .cool }
    public var fast: Bool { median < Self.goal }
    public var steady: Bool { kept >= Self.keep }
    public var passed: Bool { whole && fast && steady && warmth < .hot }

    private func ms(_ x: Double) -> String { String(format: "%.1f", x) }
    private func percent(_ x: Double) -> String { String(format: "%.1f%%", (x * 1000).rounded(.down) / 10) }
    public var title: String { !whole ? "Broken off, so it says nothing" : passed ? "Passed" : "Not passed" }
    /// Everything there is to say, ready to be sent to somebody.
    public var words: String {
        var l = ["\(title)."]
        if !whole { l.append("It ran \(seconds / 60) min \(seconds % 60) s of 10 minutes. The app has to stay open and the phone unlocked.") }
        guard let last = minutes.last else { return l.joined(separator: "\n") }
        l.append("Graphics: \(ms(median)) ms for a picture in the slowest minute, \(fast ? "under" : "over") the goal of \(ms(Self.goal)). The slowest 5% took \(ms(slow)) ms or more.")
        l.append("Frames: \(steady ? "\(setup.rate) a second were kept" : "\(setup.rate) a second were not kept"). In the worst minute \(percent(kept)) came in time.")
        l.append("Warmth: \(warmth.words) at most\(warmth >= .hot ? ". iOS slows a phone down when it is that hot" : ""), \(last.warmth.words) at the end.")
        l.append("From minute to minute: " + minutes.map { ms($0.median) }.joined(separator: ", ") + " ms.")
        l.append(setup.words + ".")
        return l.joined(separator: "\n")
    }
}

/// Ten minutes, second by second.
public struct Run: Sendable {
    public static let seconds = 600
    public private(set) var spent = 0
    private var minutes: [Span] = [], setup: Setup
    public init(_ setup: Setup) { self.setup = setup }
    public var left: Int { max(0, Self.seconds - spent) }
    public var done: Bool { spent >= Self.seconds }
    public mutating func second(_ s: Span, charging: Bool = false, saving: Bool = false) {
        if spent % 60 == 0 { minutes.append(Span()) }
        minutes[minutes.count - 1].add(s); spent += 1
        if charging { setup.charging = true }; if saving { setup.saving = true }
    }
    public func result(at date: Date) -> Result {
        Result(id: UUID(), date: date, setup: setup, seconds: spent, whole: done, minutes: minutes.map { .init(median: $0.gpu.at(0.5), slow: $0.gpu.at(0.95), kept: $0.kept, warmth: $0.warmth) })
    }
}

/// What a slower phone would make of it, as far as this one can tell: the same picture once, twice and three times over.
public struct Slower: Sendable {
    /// Seconds for each amount of work, and how many of them are left out, while the graphics chip finds its pace.
    public static let each = 12, settle = 4
    public private(set) var spent = 0
    private var times = [Span(), Span(), Span()]
    public init() {}
    public var work: Int { min(3, spent / Self.each + 1) }
    public var done: Bool { spent >= Self.each * 3 }
    public mutating func second(_ s: Span) { if !done, spent % Self.each >= Self.settle { times[work - 1].add(s) }; spent += 1 }

    public func words(rate: Int) -> String {
        let t = times.map { $0.gpu.at(0.5) }, kept = times.map { $0.kept >= Result.keep }, room = 1000 / Double(rate)
        let most = (0..<3).last { t[$0] > 0 && t[$0] < room * 0.9 && kept[$0] }
        func ms(_ x: Double) -> String { String(format: "%.1f ms", x) }
        let verdict = switch most {
        case 2: "Even three times the work fits into \(ms(room)). A phone whose graphics are a third as fast as this one's would probably keep \(rate) frames for a while."
        case 1: "Twice the work fits into \(ms(room)), three times doesn't. A phone half as fast would probably keep \(rate) frames for a while, one a third as fast wouldn't."
        case 0: "Already twice the work doesn't fit into \(ms(room)). A phone half as fast as this one wouldn't keep \(rate) frames."
        default: "Even this phone has no room left at \(rate) frames. A slower one certainly hasn't."
        }
        return """
        The graphics chip took \(ms(t[0])) for one picture, \(ms(t[1])) for two and \(ms(t[2])) for three.
        \(verdict)
        What this can tell: whether there is room for a slower graphics chip that works the same way.
        What it can't: how warm a smaller or older phone gets after ten minutes, how its memory and processor keep up, or how much slower a certain phone really is. Older phones often have fewer pixels to fill, which helps them, and older chips can be slow at single things. iOS also runs the chip slower when there is little to do, so the first number may look worse than it is. Only the ten minutes on such a phone settle it.
        """
    }
}
