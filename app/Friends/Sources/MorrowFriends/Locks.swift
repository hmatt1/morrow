// How two phones know that it is them, and that nobody listens. What does the locking is behind a border: on Apple's systems CryptoKit's HPKE
// (RFC 9180, in MorrowNearby), and in the tests something that only behaves like it.
//
// 1. Each phone makes a key for this one connection, and says a print of it before it has seen the other's (Hello).
// 2. Then each shows its key (Reveal). One that doesn't fit its print ends the connection.
// 3. Out of all that was said both work out the same three signs. Somebody in between would have to show each of the two another key, and has
//    committed to those before it knew theirs. So the signs on the two screens would differ, but for one time in 3,360.
// 4. Both players see that the signs are the same, and touch them. Until then nothing was told of anybody.

/// Locks for one connection, made anew for each. Both directions have their own, and each message can be opened once, in its order.
public protocol Locks: Sendable {
    /// 32 bytes.
    var publicKey: [UInt8] { get }
    /// Takes the other's key and all that was said so far, and gives back what the other needs to open what this one locks.
    mutating func meet(_ theirs: [UInt8], said: [UInt8]) throws -> [UInt8]
    /// What the other gave back to its own `meet`.
    mutating func open(with theirs: [UInt8]) throws
    mutating func lock(_ plain: [UInt8]) throws -> [UInt8]
    mutating func unlock(_ locked: [UInt8]) throws -> [UInt8]
    /// Something both have after `open`, and nobody else.
    func secret() throws -> [UInt8]
}

/// Three signs that both phones show, all different. Two that belong together show the same ones in the same order.
public struct Signs: Hashable, Sendable, CustomStringConvertible {
    /// What can be drawn: sixteen things a child can tell apart without colors, and has a word for.
    public static let all = ["sun", "moon", "star", "cloud", "leaf", "flower", "mushroom", "acorn", "shell", "feather", "egg", "drop", "snail", "bee", "fish", "flame"]
    public let three: [String]
    init(of said: [UInt8]) {
        let print = Sha256.digest(Array("beasts signs".utf8) + said)
        // Each is taken from those that are left, by four bytes of its own: so each of the 3,360 rows there are comes as often as any other.
        var left = Signs.all
        three = (0..<3).map { i in left.remove(at: Int(print[i * 4..<i * 4 + 4].reduce(UInt32(0)) { $0 << 8 | UInt32($1) } % UInt32(left.count))) }
    }
    public var description: String { three.joined(separator: ", ") }
}

/// The first two things said on a connection, for anybody to read: nothing in them is about anybody.
struct Hello: Equatable, Sendable {
    /// The oldest and the newest version of these messages that is understood. Anything that changes what is above has another name altogether.
    /// 2: three signs are never the same. Whoever has the first one hears that it is older, and never sees other signs than its friend.
    static let oldest = 2, newest = 2
    var oldest = Hello.oldest, newest = Hello.newest
    /// What this phone calls itself for as long as it looks for a friend. Drawn from true chance.
    let name: String
    let print: [UInt8]

    static func print(of key: [UInt8]) -> [UInt8] { Sha256.digest(Array("beasts key".utf8) + key) }

    var json: Json { .record(["beasts": .whole(oldest), "to": .whole(newest), "name": .text(name), "print": .text(print.hex)]) }
    init(name: String, print: [UInt8]) { self.name = name; self.print = print }
    init(told j: Json) throws(Malformed) {
        name = try j.text("name")
        guard let bytes = [UInt8](hex: try j.text("print")), bytes.count == 32, Hello.isName(name) else { throw Malformed("that is no hello") }
        print = bytes; oldest = try j.whole("beasts"); newest = try j.whole("to")
        guard 1 <= oldest, oldest <= newest else { throw Malformed("that is no hello") }
    }
    static func isName(_ name: String) -> Bool { name.utf8.count == 24 && [UInt8](hex: name) != nil }
}
