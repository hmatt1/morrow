// What the tests share: the golden files, Python's own chance so that the same stories are told, and short words for long records.
import Foundation
import Testing
@testable import MorrowFriends

func golden(_ name: String) throws -> Json {
    try Json(reading: Array(Data(contentsOf: #require(Bundle.module.url(forResource: name, withExtension: "json")))))
}
/// The repository, for what is read from the page itself.
let repository = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../..").standardized

/// Whether the optimizer was on: `swift test -Xswiftc -O`. What takes long without it is then done whole.
let isOptimized = !_isDebugAssertConfiguration()

/// random.Random of Python, as far as tools/tests/homes.py and test_partners.py draw from it.
struct PythonRandom {
    private var state = [UInt32](repeating: 0, count: 624), index = 624

    init(_ seed: Int) {
        state[0] = 19_650_218
        for i in 1..<624 { state[i] = 1_812_433_253 &* (state[i - 1] ^ (state[i - 1] >> 30)) &+ UInt32(i) }
        let key = [UInt32(seed)]
        var i = 1, j = 0
        for _ in 0..<624 {
            state[i] = (state[i] ^ ((state[i - 1] ^ (state[i - 1] >> 30)) &* 1_664_525)) &+ key[j] &+ UInt32(j)
            i += 1; j = (j + 1) % key.count
            if i >= 624 { state[0] = state[623]; i = 1 }
        }
        for _ in 0..<623 {
            state[i] = (state[i] ^ ((state[i - 1] ^ (state[i - 1] >> 30)) &* 1_566_083_941)) &- UInt32(i)
            i += 1
            if i >= 624 { state[0] = state[623]; i = 1 }
        }
        state[0] = 0x8000_0000
    }
    private mutating func next() -> UInt32 {
        if index >= 624 {
            for k in 0..<624 {
                let y = (state[k] & 0x8000_0000) | (state[(k + 1) % 624] & 0x7fff_ffff)
                state[k] = state[(k + 397) % 624] ^ (y >> 1) ^ (y & 1 == 1 ? 0x9908_b0df : 0)
            }
            index = 0
        }
        var y = state[index]
        index += 1
        y ^= y >> 11; y ^= (y << 7) & 0x9d2c_5680; y ^= (y << 15) & 0xefc6_0000
        return y ^ (y >> 18)
    }
    mutating func random() -> Double { let a = next() >> 5, b = next() >> 6; return (Double(a) * 67_108_864 + Double(b)) / 9_007_199_254_740_992 }
    mutating func below(_ n: Int) -> Int {
        let bits = UInt32(Int.bitWidth - n.leadingZeroBitCount)
        while true { let r = Int(next() >> (32 - bits)); if r < n { return r } }
    }
    mutating func choice<C: RandomAccessCollection>(_ all: C) -> C.Element where C.Index == Int { all[all.startIndex + below(all.count)] }
    mutating func shuffle<T>(_ all: inout [T]) { for i in stride(from: all.count - 1, to: 0, by: -1) { all.swapAt(i, below(i + 1)) } }
    /// For at most five of them.
    mutating func sample<T>(_ all: [T], _ k: Int) -> [T] {
        precondition(k <= 5)
        if all.count <= 21 {
            var pool = all, found: [T] = []
            for i in 0..<k { let j = below(all.count - i); found.append(pool[j]); pool[j] = pool[all.count - i - 1] }
            return found
        }
        var taken: Set<Int> = []
        return (0..<k).map { _ in
            var j = below(all.count)
            while taken.contains(j) { j = below(all.count) }
            taken.insert(j)
            return all[j]
        }
    }
    mutating func choices<T>(_ all: [(T, Int)], _ k: Int) -> [T] {
        var sums: [Int] = []
        for one in all { sums.append((sums.last ?? 0) + one.1) }
        return (0..<k).map { _ in let x = random() * Double(sums.last!); return all[min(all.count - 1, sums.firstIndex { Double($0) > x } ?? all.count - 1)].0 }
    }
}

/// Rules without mutations, in which a genome is one gene. Breeding has tests of its own.
let plain: Book = {
    var rules = Book.standard.newest
    rules.mutations = []
    return Book.standard.with([rules])
}()

func genes(_ says: String) -> GeneSet { GeneSet(blocks: [Block(block: "Block_Habits", alleles: [Allele(address: says, gene: "Gene_Nocturnal", level: 0.5)])]) }
func parent(_ key: String, _ says: String? = nil) -> Parent { Parent(key: key, species: "Species_Morrow", firstSet: genes(says ?? "genes-of-\(key)"), secondSet: genes(says ?? "genes-of-\(key)")) }
func founder(_ key: String) -> Lineage { Lineage(key: key, foundedIn: "wild") }
let nothingToSee = Json.object(["species": .text("Species_Morrow")])
func secret(_ of: String) -> [UInt8] { Sha256.digest(Array("secret of \(of)".utf8)) }

extension Home {
    /// The one offer key there is for what the stories call `a1`.
    static func bare(_ offerKey: String) -> String { String(offerKey.split(separator: "/").last!) }
}
