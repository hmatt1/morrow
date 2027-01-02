// What one world keeps of its dealings with others. It lies in the save of that world, and only ever changes together with it (SIMULATION.md, section 6: one save for one
// world). Nothing here draws a key or a secret: both are the world's own (`Visitor` in app/Life/InGame).
import Foundation

public struct Dealings: Codable, Sendable, Equatable {
    public var home: Home
    /// Eggs that have begun and that life hasn't taken yet: they lie in the nest.
    public var eggs: [Offspring]
    public init(home: Home, eggs: [Offspring] = []) { self.home = home; self.eggs = eggs }

    /// As it lies in a save: one line. Whoever can't read it leaves it as it is, because a world that has forgotten what it agreed to would tell its friends so.
    public init(reading line: [UInt8]) throws { self = try JSONDecoder().decode(Dealings.self, from: Data(line)) }
    public func line() throws -> [UInt8] { let e = JSONEncoder(); e.outputFormatting = .sortedKeys; return [UInt8](try e.encode(self)) }
}
