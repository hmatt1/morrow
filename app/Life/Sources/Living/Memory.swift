// Plain memory for what is looked at thousands of times in every second that is lived. Swift counts who holds an array each time somebody touches
// it, and a week took four times as long with that. So rules are rows that never change, and what is hot of a creature has one owner, who gives it
// back. Only plain values go in here: nothing that Swift would have to count.

/// Rows that are made once and never change. Whoever made them frees them.
struct Fixed<Row>: @unchecked Sendable {
    let base: UnsafeMutablePointer<Row>, count: Int
    init(_ rows: [Row]) {
        count = rows.count
        base = .allocate(capacity: max(1, rows.count))
        _ = UnsafeMutableBufferPointer(start: base, count: rows.count).initialize(from: rows)
    }
    @inline(__always) subscript(_ i: Int) -> Row { assert(i >= 0 && i < count); return base[i] }
    var indices: Range<Int> { 0..<count }
    var all: UnsafeBufferPointer<Row> { UnsafeBufferPointer(start: base, count: count) }
    func free() { base.deinitialize(count: count); base.deallocate() }
}

/// A list of plain values that grows and is used again. Whoever owns it frees it.
struct Heap<One> {
    private(set) var base: UnsafeMutablePointer<One>, count = 0, capacity: Int
    init(_ capacity: Int = 4) { self.capacity = max(1, capacity); base = .allocate(capacity: self.capacity) }
    @inline(__always) subscript(_ i: Int) -> One {
        get { assert(i >= 0 && i < count); return base[i] }
        nonmutating set { assert(i >= 0 && i < count); base[i] = newValue }
    }
    @inline(__always) var indices: Range<Int> { 0..<count }
    var isEmpty: Bool { count == 0 }
    var items: UnsafeMutableBufferPointer<One> { UnsafeMutableBufferPointer(start: base, count: count) }
    @inline(__always) mutating func append(_ one: One) {
        if count == capacity { grow() }
        (base + count).initialize(to: one)
        count += 1
    }
    private mutating func grow() {
        let more = UnsafeMutablePointer<One>.allocate(capacity: capacity * 2)
        more.moveInitialize(from: base, count: count)
        base.deallocate()
        base = more; capacity *= 2
    }
    /// Takes one out and puts the last one in its place.
    mutating func swapOut(_ i: Int) { assert(i >= 0 && i < count); count -= 1; if i != count { base[i] = base[count] } }
    mutating func clear() { count = 0 }
    func free() { base.deallocate() }
}

/// So many levels, none of which is there yet.
func levels(_ count: Int) -> UnsafeMutablePointer<Double> {
    let room = UnsafeMutablePointer<Double>.allocate(capacity: max(1, count))
    room.initialize(repeating: .nan, count: max(1, count))
    return room
}

/// Whole numbers by whole numbers, quickly. What isn't there is -1.
struct Table {
    private var keys: UnsafeMutablePointer<UInt64>, values: UnsafeMutablePointer<Int>, count = 0, mask: Int
    private static func room(_ size: Int) -> (UnsafeMutablePointer<UInt64>, UnsafeMutablePointer<Int>) {
        let k = UnsafeMutablePointer<UInt64>.allocate(capacity: size), v = UnsafeMutablePointer<Int>.allocate(capacity: size)
        k.initialize(repeating: .max, count: size); v.initialize(repeating: -1, count: size)
        return (k, v)
    }
    init() { (keys, values) = Table.room(16); mask = 15 }
    @inline(__always) private func start(_ key: UInt64) -> Int { Int(truncatingIfNeeded: (key &* 0x9E37_79B9_7F4A_7C15) >> 32) & mask }
    subscript(_ key: UInt64) -> Int {
        @inline(__always) get {
            var at = start(key)
            while keys[at] != key { if keys[at] == .max { return -1 }; at = (at + 1) & mask }
            return values[at]
        }
        set {
            var at = start(key)
            while keys[at] != key && keys[at] != .max { at = (at + 1) & mask }
            if keys[at] == .max { keys[at] = key; count += 1 }
            values[at] = newValue
            if count * 2 > mask { grow() }
        }
    }
    /// Takes one out, and moves those after it up that would no longer be found.
    mutating func remove(_ key: UInt64) {
        var hole = start(key)
        while keys[hole] != key { if keys[hole] == .max { return }; hole = (hole + 1) & mask }
        var at = (hole + 1) & mask
        while keys[at] != .max {
            // One that begins after the hole, going round, is found without it.
            if (at - start(keys[at])) & mask >= (at - hole) & mask { keys[hole] = keys[at]; values[hole] = values[at]; hole = at }
            at = (at + 1) & mask
        }
        keys[hole] = .max; values[hole] = -1; count -= 1
    }
    private mutating func grow() {
        let old = (keys, values), size = mask + 1
        (keys, values) = Table.room(size * 2)
        mask = size * 2 - 1; count = 0
        for i in 0..<size where old.0[i] != .max { self[old.0[i]] = old.1[i] }
        old.0.deallocate(); old.1.deallocate()
    }
    mutating func clear() { if count > 0 { keys.update(repeating: .max, count: mask + 1); count = 0 } }
    func free() { keys.deallocate(); values.deallocate() }
}
