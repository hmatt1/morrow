// What is kept when the app is closed, or falls over. One save is one file: whole or not at all, with a number for how it is written, and the last
// few are kept. Life supplies what is in it; here it is only bytes.
//
//   beasts <check>\n      16 digits for everything after this line, so that half a file is never taken for a whole one
//   {head}\n              how it is written, when, where somebody lives, what was chosen, and what was asked for and not done yet
//   {friends}\n           what this world has agreed on with others (app/Friends), or nothing
//   life                  the rest
import Foundation

/// What somebody has chosen on the page of settings. What the phone says already (text size, contrast, less motion, VoiceOver) isn't asked again.
public struct Choices: Codable, Sendable, Equatable {
    /// Every word there is, all the time, for whoever would rather not use gestures.
    public var allWords = false
    /// The camera doesn't drift.
    public var calm = false
    public var sound = true, touch = true
    /// It may send a notification, when something is wrong and can't wait. Stronger letters than the phone asks for.
    public var mayCall = true, clear = false
    public init() {}
    /// What an older save doesn't know is as it is for somebody new.
    public init(from d: any Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); func is_(_ k: CodingKeys, _ or: Bool) throws -> Bool { try c.decodeIfPresent(Bool.self, forKey: k) ?? or }
        allWords = try is_(.allWords, false); calm = try is_(.calm, false); sound = try is_(.sound, true); touch = try is_(.touch, true); mayCall = try is_(.mayCall, true); clear = try is_(.clear, false)
    }
}

public struct Save: Sendable, Equatable {
    /// Goes up whenever a save is written in another way, or the rules of a life have changed so much that nobody can go on from one. This one number decides: whatever was
    /// written under another is put aside, and a new game begins. Nobody is told or asked.
    public static let version = 3
    public enum Trouble: Error, Equatable { case notWhole, other(Int) }
    private struct Head: Codable { let version: Int, written: Second, country: String, choices: Choices, kept: Kept, waiting: [Request] }
    private struct Version: Codable { let version: Int }

    /// friends: one line, whatever is in it. It goes with this very `life`, and never with another: an egg is in the one or in the other (SIMULATION.md, section 6).
    public var written: Second, country: String, choices: Choices, kept: Kept, waiting: [Request], life: [UInt8], friends: [UInt8]
    public init(written: Second, country: String, choices: Choices, kept: Kept = Kept(), waiting: [Request], life: [UInt8], friends: [UInt8] = []) { self.written = written; self.country = country; self.choices = choices; self.kept = kept; self.waiting = waiting; self.life = life; self.friends = friends }

    public func bytes() throws -> [UInt8] {
        guard !friends.contains(10) else { throw Trouble.notWhole }
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        let rest = [UInt8](try e.encode(Head(version: Self.version, written: written, country: country, choices: choices, kept: kept, waiting: waiting))) + [10] + friends + [10] + life
        return Array("beasts \(Self.check(rest[...]))\n".utf8) + rest
    }
    public init(_ all: [UInt8]) throws {
        guard all.count > 24, all[23] == 10, all[..<7].elementsEqual("beasts ".utf8), all[7..<23].elementsEqual(Self.check(all[24...]).utf8), let line = all[24...].firstIndex(of: 10) else { throw Trouble.notWhole }
        let head = Data(all[24..<line]), v = try JSONDecoder().decode(Version.self, from: head).version; if v != Self.version { throw Trouble.other(v) }
        let h = try JSONDecoder().decode(Head.self, from: head), rest = all[(line + 1)...]; guard let end = rest.firstIndex(of: 10) else { throw Trouble.notWhole }
        self.init(written: h.written, country: h.country, choices: h.choices, kept: h.kept, waiting: h.waiting, life: Array(rest[(end + 1)...]), friends: Array(rest[..<end]))
    }
    /// FNV-1a, 64 bits.
    private static func check(_ b: ArraySlice<UInt8>) -> String {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325; for x in b { h = (h ^ UInt64(x)) &* 0x100_0000_01b3 }
        let s = String(h, radix: 16); return String(repeating: "0", count: 16 - s.count) + s
    }
}

/// The folder they lie in: save-<number>-<day>. Numbers only go up, whatever the clock says.
public enum Saves {
    /// The last three, and the last one of each of the three days before, in case something went wrong and was saved as well.
    static let last = 3, days = 3
    private static func all(_ folder: URL) -> [(number: Int, day: Int, name: String)] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).compactMap { u in
            let f = u.lastPathComponent, p = f.split(separator: "-"); guard p.count == 3, p[0] == "save", let n = Int(p[1]), let d = Int(p[2]) else { return nil }; return (n, d, f)
        }.sorted { $0.number > $1.number }
    }
    public static func write(_ s: Save, in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let n = (all(folder).first?.number ?? 0) + 1
        // Atomic: written beside it under another name, and only then put there. So there is never half of one under this name.
        try Data(s.bytes()).write(to: folder.appending(path: "save-\(n)-\(s.written / 86400)"), options: .atomic)
        var days: [Int] = []
        for (i, f) in all(folder).enumerated() {
            let first = !days.contains(f.day); if first { days.append(f.day) }
            let file = folder.appending(path: f.name)
            if i >= last, !first || days.count > Self.days + 1 { try? FileManager.default.removeItem(at: file) }
        }
    }
    /// The latest one that is whole and that `open` can open. What is broken is passed over. Nil: nobody has ever been here, or nothing of what there is can be gone on from: all
    /// of it is put aside then, with everything else that belongs to that game. Throws only if the phone doesn't hand a file over just now; then nobody knows what is in it.
    public static func read<T>(in folder: URL, _ open: (Save) throws -> T) throws -> T? {
        let files = all(folder); search: for f in files {
            let bytes = try [UInt8](Data(contentsOf: folder.appending(path: f.name))); do { return try open(Save(bytes)) } catch Save.Trouble.other { break search } catch { continue }
        }
        if !files.isEmpty { aside(folder) }; return nil
    }
    /// Beside the folder, under another name. Of those there is only the last one.
    private static func aside(_ folder: URL) { let to = aside(of: folder); try? FileManager.default.removeItem(at: to); try? FileManager.default.moveItem(at: folder, to: to) }
    static func aside(of folder: URL) -> URL { folder.deletingLastPathComponent().appending(path: folder.lastPathComponent + "-before") }
}
