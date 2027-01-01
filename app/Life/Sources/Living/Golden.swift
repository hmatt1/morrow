// simulation/golden.py: lives the same inputs as a recorded life, and says where it comes out otherwise.

public struct Golden {
    public let name: String
    let origin: JSON, offset: Int, begins: JSON, last: Int
    let inputs: [(second: Int, sequence: Int, id: String, asked: JSON)]
    /// What was recorded: at which second, and a print of the whole save then.
    public let moments: [(second: Int, print: String)]
    /// At these seconds the world is saved, and goes on from that.
    let closes: [Int]
    public let recorded: JSON
    /// It was lived in a calm world.
    public var isCalm: Bool { recorded["direction"].text == "calm" }

    /// `inputs` in the order in which they were asked, as Python wrote them.
    public init(_ name: String, reading bytes: [UInt8]) throws {
        let all = try JSON(reading: bytes)
        self.name = name; recorded = all
        origin = all["origin"]; offset = all["offset"].int ?? 0; begins = all["begins"]
        inputs = all["inputs"].list.enumerated().sorted { a, b in
            let x = (a.element["second"].int ?? 0, a.element["sequence"].int ?? 0, a.offset), y = (b.element["second"].int ?? 0, b.element["sequence"].int ?? 0, b.offset)
            return x < y
        }.map { ($0.element["second"].int ?? 0, $0.element["sequence"].int ?? 0, $0.element["inputId"].text ?? "", $0.element["payload"]) }
        moments = all["moments"].list.map { ($0["second"].int ?? 0, $0["print"].text ?? "") }
        closes = all["closes"].list.compactMap(\.int)
        // Without anything to compare nothing could ever be different.
        guard let last = moments.map(\.second).max() else { throw Unreadable("\(name) is no recorded life") }
        self.last = last
    }

    public func begun(_ rules: Rules) throws -> Stepper {
        // A world that was set up is there as a save, and the inputs go on from that.
        if !begins.isNull { return try Stepper(rules, saved: begins) }
        return Stepper(rules, Beginning(seed: origin["seed"].int ?? 0, createdAt: origin["createdAt"].int ?? 0, offset: offset, worldKey: origin["worldKey"].text ?? "", secret: origin["secret"].text ?? ""))
    }

    /// Lives it, and calls back at every moment that was recorded, or at every one of `others`. With `closing` it is saved and loaded again and
    /// again in between, which must change nothing. `opened` is told of each time, with the life that was closed and the one that goes on.
    @discardableResult public func live(_ rules: Rules, at others: [Int]? = nil, closing: [Int] = [], from begun: Stepper? = nil, opened: ((Stepper, Stepper) throws -> Void)? = nil, _ look: (Int, Stepper) throws -> Void) throws -> Stepper {
        var life = try begun ?? self.begun(rules), waiting = inputs[...]
        /// A recorded silence isn't a clock that is wrong, so it goes on however long nobody asks for anything.
        func goOn(to second: Int) {
            let gap = whole(rules.world.absence * Double(hour))
            while let now = life.now, now + gap < second { life.advance(to: now + gap) }
            life.advance(to: second)
        }
        func close(before second: Int, _ all: inout [Int]) throws {
            while let at = all.first, at < second { all.removeFirst(); goOn(to: at); let closed = life; life = try Stepper(rules, saved: closed.text); try opened?(closed, life) }
        }
        var ends = (closes + closing).sorted()
        for moment in others ?? moments.map(\.second) {
            while let one = waiting.first, one.second <= moment {
                waiting.removeFirst()
                try close(before: one.second, &ends)
                goOn(to: one.second)
                try life.ask(one.asked, at: one.second, sequence: one.sequence, id: one.id)
            }
            try close(before: moment, &ends)
            goOn(to: moment + 1)
            try look(moment, life)
        }
        return life
    }

    /// The moments at which it comes out otherwise. None, if it is the very same life.
    public func differences(_ rules: Rules, closing: [Int] = []) throws -> [Int] {
        var found: [Int] = [], at = 0
        try live(rules, closing: closing) { second, life in
            if sha256(life.text) != moments[at].print { found.append(second) }
            at += 1
        }
        return found
    }
}
