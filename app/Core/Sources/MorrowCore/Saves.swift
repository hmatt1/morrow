// What is kept when the app is closed, or falls over. One save is one file: whole or not at all, with a number for how it is written, and the last
// few are kept. Life supplies what is in it; here it is only bytes.
//
//   beasts <check>\n      16 digits for everything after this line, so that half a file is never taken for a whole one
//   {head}\n              how it is written, when, where somebody lives, what was chosen, and what was asked for and not done yet
//   life                  the rest
import Foundation

/// What somebody has chosen on the page of settings. What the phone says already (text size, contrast, less motion, VoiceOver) isn't asked again.
public struct Choices: Codable, Sendable, Equatable {
    /// Every word there is, all the time, for whoever would rather not use gestures.
    public var allWords = false
    /// Words stay when nobody touches anything.
    public var wordsStay = false
    /// The camera doesn't drift.
    public var calm = false
    public var sound = true, touch = true
    /// It may send a notification, when something is wrong and can't wait. Stronger letters than the phone asks for.
    public var mayCall = true, clear = false
    public init() {}
    /// What an older save doesn't know is as it is for somebody new.
    public init(from d: any Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); func is_(_ k: CodingKeys, _ or: Bool) throws -> Bool { try c.decodeIfPresent(Bool.self, forKey: k) ?? or }
        allWords = try is_(.allWords, false); wordsStay = try is_(.wordsStay, false); calm = try is_(.calm, false); sound = try is_(.sound, true); touch = try is_(.touch, true); mayCall = try is_(.mayCall, true); clear = try is_(.clear, false)
    }
}

public struct Save: Sendable, Equatable {
    /// Goes up when the head is written in another way. Every app has to open all older ones: a test keeps one of each. The first line, and `version` in a head of
    /// JSON, stay as they are for good: by them an older app knows a newer save from a broken one.
    public static let version = 1
    public enum Trouble: Error, Equatable { case notWhole, newer(Int) }
    private struct Head: Codable { let version: Int, written: Second, country: String, choices: Choices, kept: Kept?, waiting: [Request] }
    private struct Version: Codable { let version: Int }

    public var written: Second, country: String, choices: Choices, kept: Kept, waiting: [Request], life: [UInt8]
    public init(written: Second, country: String, choices: Choices, kept: Kept = Kept(), waiting: [Request], life: [UInt8]) { self.written = written; self.country = country; self.choices = choices; self.kept = kept; self.waiting = waiting; self.life = life }

    public func bytes() throws -> [UInt8] {
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        let rest = [UInt8](try e.encode(Head(version: Self.version, written: written, country: country, choices: choices, kept: kept, waiting: waiting))) + [10] + life
        return Array("beasts \(Self.check(rest[...]))\n".utf8) + rest
    }
    public init(_ all: [UInt8]) throws {
        guard all.count > 24, all[23] == 10, all[..<7].elementsEqual("beasts ".utf8), all[7..<23].elementsEqual(Self.check(all[24...]).utf8), let line = all[24...].firstIndex(of: 10) else { throw Trouble.notWhole }
        let head = Data(all[24..<line]), v = try JSONDecoder().decode(Version.self, from: head).version; if v > Self.version { throw Trouble.newer(v) }
        let h = try JSONDecoder().decode(Head.self, from: head); self.init(written: h.written, country: h.country, choices: h.choices, kept: h.kept ?? Kept(), waiting: h.waiting, life: Array(all[(line + 1)...]))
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
            if i >= last, !first || days.count > Self.days + 1, !isNewer(file) { try? FileManager.default.removeItem(at: file) }
        }
    }
    /// Written by a newer app. Nobody here can tell what is in it, so it isn't for this one to delete.
    private static func isNewer(_ file: URL) -> Bool {
        do { _ = try Save([UInt8](Data(contentsOf: file))); return false } catch Save.Trouble.newer { return true } catch { return false }
    }
    /// The latest one that is whole and that `open` can open. What is broken is passed over. What a newer app has written isn't, whether `Save` finds that or
    /// `open`: it throws `Save.Trouble.newer`, and nobody goes on from an older one, because that life would then lie on top of the newer one. Nil: nothing has ever been saved. Throws if there is something and none of it opens;
    /// then nobody may begin anew as if nothing had been there.
    public static func read<T>(in folder: URL, _ open: (Save) throws -> T) throws -> T? {
        var trouble: (any Error)?
        for f in all(folder) { do { return try open(Save([UInt8](Data(contentsOf: folder.appending(path: f.name))))) } catch let newer as Save.Trouble where newer != .notWhole { throw newer } catch { trouble = trouble ?? error } }
        if let trouble { throw trouble }; return nil
    }
}
