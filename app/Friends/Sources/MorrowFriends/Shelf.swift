// Where a home lies between visits, until app/Life saves it along with everything else (section 6: one save for one world). One file, whole or not at
// all. What can't be read is never thrown away, and never begun anew: a world that has forgotten what it agreed to would tell its friends so.
import Foundation

public struct Shelved: Codable, Sendable, Equatable {
    /// Goes up when this is written in another way.
    public static let version = 1
    public var version = Shelved.version, home: Home
    /// Eggs that have begun and that life hasn't taken yet.
    public var eggs: [Offspring]
    public init(home: Home, eggs: [Offspring] = []) { self.home = home; self.eggs = eggs }

    /// A world that has never met anybody. Its key and its secret are drawn from true chance, once.
    public static func new() -> Shelved {
        var chance = SystemRandomNumberGenerator(); func draw(_ n: Int) -> [UInt8] { (0..<n).map { _ in UInt8.random(in: 0...255, using: &chance) } }
        return Shelved(home: Home(worldKey: draw(16).hex, secret: draw(32), run: draw(16).hex))
    }
    /// As the app starts, before anything else: whatever visit was under way is over.
    public mutating func goOn(at now: Moment) { home.goOn(run: (0..<16).map { _ in UInt8.random(in: 0...255) }.hex, at: now) }
}

public actor Shelf {
    public enum Trouble: Error, Equatable { case newer(Int) }
    private struct Version: Decodable { let version: Int }
    private let file: URL
    public init(_ folder: URL) { file = folder.appending(path: "friends.json") }

    /// Nil: nothing has ever been put there.
    public func read() throws -> Shelved? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        let data = try Data(contentsOf: file), version = try JSONDecoder().decode(Version.self, from: data).version
        guard version <= Shelved.version else { throw Trouble.newer(version) }
        return try JSONDecoder().decode(Shelved.self, from: data)
    }
    /// Once this has come back it is on the disk, and may be told.
    public func write(_ one: Shelved) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(one).write(to: file, options: .atomic)
    }
}
