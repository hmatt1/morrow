// Two phones find each other, know that it is them, and stay together through what happens to phones. It is told what happens and says what to
// do, and never does anything itself. So all of it can be tried without a radio, with a clock that runs as one likes.
//
// What it goes by is in `Patience` and `Limits`. Nothing from the other side is believed: not its length, not its form, not its order.

public struct Patience: Sendable {
    /// For each step of a greeting. Phones side by side need a tenth of a second.
    public var greeting = 10.0
    /// Before the one with the higher name calls by itself. Usually the other one has by then.
    public var turn = 2.0
    /// Before somebody who was lost is called again.
    public var again = 1.0
    /// How often a phone that has nothing to say says so, and after how long without a word the other counts as lost.
    public var beat = 2.0, silence = 7.0
    /// How long a friend is waited for. After that the visit is over.
    public var away = 120.0
    /// How long the signs of somebody wait to be touched, and how long anybody is looked for at all.
    public var signs = 120.0, looking = 300.0
    public init() {}
}

public enum Limits {
    /// The largest message before the signs were touched, and after. The largest there is holds four genomes. After a hundred generations
    /// that is half of this.
    public static let stranger = 2_048, friend = 4 * 1_048_576
    /// How many are greeted at once, and how many greetings may break off right before the signs show. Somebody in between could try its
    /// luck with those, and nobody would see it.
    public static let atOnce = 6, brokenOff = 8
    /// How many messages may come at once, and how many a second after that.
    public static let burst = 400.0, each = 40.0
    /// The most that waits to be told again to a friend who is away.
    public static let waiting = 64 * 1_048_576
}

public struct Meeting: Sendable {
    public typealias Line = Int

    /// What whoever has the radio is to do.
    public enum Do: Sendable, Equatable {
        /// Be found under this name, and look for others.
        case look(as: String), stopLooking
        /// Call somebody who was found.
        case call(String)
        case send(Line, [UInt8]), close(Line)
        case tell(News)
    }
    /// What the game has to know.
    public enum News: Sendable, Equatable {
        /// Everybody who is there, by the signs both phones show. One of them is the friend's. An empty list: nobody by now.
        case signs([Found])
        /// Both have touched the same signs. Now each tells who comes.
        case met
        case told(Message)
        /// The friend's phone is gone for the moment, and is looked for. And it is back: nothing was lost, and nothing has to be said again.
        case away, back
        case over(End)
    }
    public struct Found: Sendable, Equatable, Identifiable {
        public let id: Line, signs: Signs
        /// Whether our player has touched them, and whether the friend has.
        public let isTouched: Bool, hasTouched: Bool
    }
    public enum End: Sendable, Equatable {
        /// One of the two went home.
        case parted
        /// The phones lost each other, and didn't find each other again.
        case lost
        /// Nobody was found, or nobody touched.
        case nobody
        /// The friend has an older version of the game, or we have.
        case friendsIsOlder, oursIsOlder
        /// Somebody is disturbing this, or the other phone doesn't keep to what was agreed.
        case disturbed
    }

    private enum Phase: Equatable { case resting, looking(since: Double), together, away(since: Double), over }

    private struct Open {
        let line: Line, isCalledByUs: Bool, since: Double
        var locks: any Locks
        var inbox: [UInt8] = []
        var hello: Hello?, saidKey = false, said: [UInt8]?
        var signs: Signs?, secret: [UInt8]?
        var isTouched = false, hasTouched = false
        var at: Double, heard: Double
        var isLocked: Bool { signs != nil }
    }

    /// All there is with the friend, whichever connection it goes over.
    private struct Friend {
        let name: String, secret: [UInt8]
        var line: Line?
        /// How many messages were said and heard, and those of which the other hasn't said yet that it has them.
        var said = 0, heard = 0
        var waiting: [(number: Int, bytes: [UInt8])] = []
        var lastSaid = 0.0, lastHeard = 0.0
        var budget = Limits.burst, filled = 0.0
    }

    private var phase = Phase.resting
    /// The app is put away. Whatever still gets through is none of its business.
    private var isPutAway = false
    private var open: [Line: Open] = [:]
    private var friend: Friend?
    private var found: [String: Double] = [:]  // by name: since when
    private var calls: [String: Double] = [:]  // by name: when last called
    private var brokenOff = 0
    private let makeLocks: @Sendable () -> any Locks
    private let book: Book
    public let patience: Patience
    /// Nobody is told more of us than this, until the signs are touched. Another one for each meeting.
    public let name: String

    /// `name` are 12 bytes from true chance, as hex.
    public init(name: String, patience: Patience = Patience(), book: Book = .standard, locks: @escaping @Sendable () -> any Locks) {
        precondition(Hello.isName(name))
        self.name = name; self.patience = patience; self.book = book; makeLocks = locks
    }

    public var isTogether: Bool { phase == .together }
    public var isOver: Bool { phase == .over }
    private var isLooking: Bool { switch phase { case .looking, .away: !isPutAway; default: false } }

    // ---- What the game asks ----

    public mutating func look(at now: Double) -> [Do] {
        guard phase == .resting else { return [] }
        phase = .looking(since: now)
        return [.look(as: name)]
    }

    /// Our player touches these signs: both screens show them.
    public mutating func touch(_ line: Line, at now: Double) -> [Do] {
        guard case .looking = phase, let one = open[line], one.isLocked, !one.isTouched else { return [] }
        // Whoever was touched before was the wrong one. That phone is found again, with other signs.
        var out = open.values.filter { $0.isTouched }.map(\.line).sorted().flatMap { drop($0, now) }
        open[line]!.isTouched = true
        out += send(.record(["touched": .bool(true)]), on: line, now)
        return out + (one.hasTouched ? meet(line, now) : [tellSigns()])
    }

    /// Something for the friend. While the friend is away it waits, and is told as soon as they are back.
    public mutating func say(_ message: Message, at now: Double) -> [Do] {
        guard friend != nil, phase != .over else { return [] }
        friend!.said += 1
        let bytes = Json.record(["say": message.json, "number": .whole(friend!.said)]).canonical
        friend!.waiting.append((friend!.said, bytes))
        guard friend!.waiting.reduce(0, { $0 + $1.bytes.count }) <= Limits.waiting else { return end(.lost, now) }
        guard let line = friend!.line else { return [] }
        return send(bytes, on: line, now)
    }

    /// Our player goes home.
    public mutating func part(at now: Double) -> [Do] {
        var out: [Do] = []
        if let line = friend?.line { out += send(.record(["bye": .bool(true)]), on: line, now) }
        return out + end(.parted, now)
    }

    /// The app is put away. iOS stops it within seconds, so everything is closed while that can still be done in order.
    public mutating func rest(at now: Double) -> [Do] {
        let out = open.keys.sorted().flatMap { close($0) } + (isLooking ? [.stopLooking] : [])
        isPutAway = true
        switch phase {
        case .together: phase = .away(since: now); friend!.line = nil; found = [:]; return out + [.tell(.away)]
        case .looking: found = [:]; return out + [.tell(.signs([]))]
        default: return out
        }
    }
    /// The app is back. Whoever was together looks for the other again, and whoever was looking goes on.
    public mutating func wake(at now: Double) -> [Do] {
        guard isPutAway else { return [] }
        isPutAway = false
        switch phase {
        case .away(let since): return now - since > patience.away ? end(.lost, now) : [.look(as: name)]
        case .looking: phase = .looking(since: now); return [.look(as: name)]
        default: return []
        }
    }

    // ---- What happens out there ----

    /// Everybody who can be found by now, by the names they go by.
    public mutating func found(_ names: [String], at now: Double) -> [Do] {
        guard isLooking else { return [] }
        let others = Set(names).filter { Hello.isName($0) && $0 != name }
        found = Dictionary(uniqueKeysWithValues: others.map { ($0, found[$0] ?? now) })
        return callSomebody(now)
    }

    /// A connection is there: one that we asked for, or one that somebody else did.
    public mutating func connected(_ line: Line, isCalledByUs: Bool, at now: Double) -> [Do] {
        guard isLooking, open[line] == nil, open.count < Limits.atOnce + (isCalledByUs ? 2 : 0) else { return [.close(line)] }
        let locks = makeLocks()
        open[line] = Open(line: line, isCalledByUs: isCalledByUs, since: now, locks: locks, at: now, heard: now)
        return [.send(line, Meeting.frame(Hello(name: name, print: Hello.print(of: locks.publicKey)).json.canonical))]
    }

    public mutating func closed(_ line: Line, at now: Double) -> [Do] { open[line] == nil ? [] : drop(line, now) }

    public mutating func received(_ bytes: [UInt8], on line: Line, at now: Double) -> [Do] {
        guard open[line] != nil else { return [] }
        open[line]!.inbox += bytes
        open[line]!.heard = now
        var out: [Do] = []
        while let one = open[line], one.inbox.count >= 4 {
            let length = one.inbox[0..<4].reduce(0) { $0 << 8 | Int($1) }, isFriend = friend?.line == line
            guard 1...(isFriend ? Limits.friend : Limits.stranger) ~= length else { return out + wrong(line, now) }
            guard one.inbox.count >= 4 + length else { break }
            let message = Array(one.inbox[4..<(4 + length)])
            open[line]!.inbox.removeFirst(4 + length)
            do { out += try one.isLocked ? heard(message, line, now) : greeted(message, line, now) } catch { return out + wrong(line, now) }
        }
        return out
    }

    /// Time passes. Call it about twice a second.
    public mutating func tick(at now: Double) -> [Do] {
        guard !isPutAway else { return [] }
        var out: [Do] = []
        for one in open.values.sorted(by: { $0.line < $1.line }) where friend?.line != one.line {
            if now - one.at > (one.isLocked && friend == nil ? patience.signs : patience.greeting) { out += drop(one.line, now) }
        }
        switch phase {
        case .looking(let since):
            if now - since > patience.looking { return out + end(.nobody, now) }
            out += callSomebody(now)
        case .together:
            if now - friend!.lastHeard > patience.silence { out += drop(friend!.line!, now) }
            else if now - friend!.lastSaid > patience.beat { out += send(.record(["has": .whole(friend!.heard)]), on: friend!.line!, now) }
        case .away(let since):
            if now - since > patience.away { return out + end(.lost, now) }
            out += callSomebody(now)
        default: break
        }
        return out
    }

    // ---- Looking ----

    /// The one with the lower name calls. The other does, too, when that hasn't come about after a while: one can be found and not find.
    private mutating func callSomebody(_ now: Double) -> [Do] {
        let greeted = Set(open.values.compactMap { $0.hello?.name }), isCalling = open.values.contains { $0.isCalledByUs && $0.hello == nil }
        var out: [Do] = []
        for (other, since) in found.sorted(by: { $0.key < $1.key }) where !greeted.contains(other) && !isCalling {
            if let friend, other != friend.name { continue }
            guard now - (calls[other] ?? -.infinity) >= patience.greeting / 4, now - since >= (name < other ? 0 : patience.turn), open.count + out.count < Limits.atOnce else { continue }
            calls[other] = now
            out.append(.call(other))
        }
        return out
    }

    private func tellSigns() -> Do {
        .tell(.signs(open.values.filter(\.isLocked).sorted { $0.line < $1.line }.map { Found(id: $0.line, signs: $0.signs!, isTouched: $0.isTouched, hasTouched: $0.hasTouched) }))
    }

    // ---- Greeting ----

    private mutating func greeted(_ bytes: [UInt8], _ line: Line, _ now: Double) throws -> [Do] {
        let j = try Json(reading: bytes)
        open[line]!.at = now
        if open[line]!.hello == nil {
            let hello = try Hello(told: j), ours = open[line]!.locks.publicKey
            guard hello.name != name, hello.print != Hello.print(of: ours) else { throw Malformed("that is ourselves") }
            if let friend, friend.name != hello.name { return close(line) }
            guard hello.newest >= Hello.oldest else { return friend == nil ? close(line) + end(.friendsIsOlder, now) : close(line) }
            guard hello.oldest <= Hello.newest else { return friend == nil ? close(line) + end(.oursIsOlder, now) : close(line) }
            if let other = open.values.first(where: { $0.line != line && $0.hello?.name == hello.name }) {
                // Both have called each other. Both keep the one that the lower name asked for, unless the signs of the other can be seen already.
                let isCalledByLower = open[line]!.isCalledByUs == (name < hello.name)
                if other.isLocked || !isCalledByLower { return close(line) }
                let out = close(other.line)
                open[line]!.hello = hello
                open[line]!.saidKey = true
                return out + [.send(line, Meeting.frame(Json.record(["key": .text(ours.hex)]).canonical))]
            }
            open[line]!.hello = hello
            open[line]!.saidKey = true
            return [.send(line, Meeting.frame(Json.record(["key": .text(ours.hex)]).canonical))]
        }
        let hello = open[line]!.hello!
        if open[line]!.said == nil {
            guard let key = [UInt8](hex: try j.text("key")), key.count == 32, Hello.print(of: key) == hello.print else { throw Malformed("that isn't the key it spoke of") }
            // All that either said, in an order that is the same for both.
            let ours = open[line]!.locks.publicKey, isFirst = ours.lexicographicallyPrecedes(key)
            let said = Sha256.digest(Array("beasts 1".utf8) + Array((name < hello.name ? name + hello.name : hello.name + name).utf8) + (isFirst ? ours + key : key + ours))
            let opens = try open[line]!.locks.meet(key, said: said)
            open[line]!.said = said
            return [.send(line, Meeting.frame(Json.record(["opens": .text(opens.hex)]).canonical))]
        }
        guard let opens = [UInt8](hex: try j.text("opens")), opens.count <= 256 else { throw Malformed("that opens nothing") }
        try open[line]!.locks.open(with: opens)
        open[line]!.secret = try open[line]!.locks.secret()
        open[line]!.signs = Signs(of: open[line]!.said!)
        guard let friend else { return [tellSigns()] }
        // A friend who was lost shows that it is the same one, and that is all it takes.
        return send(.record(["again": .text(proof(friend.secret, open[line]!.said!, of: name)), "has": .whole(friend.heard)]), on: line, now)
    }

    private func proof(_ secret: [UInt8], _ said: [UInt8], of name: String) -> String { Sha256.hmac(key: secret, Array("beasts again \(name)".utf8) + said).hex }

    // ---- Behind locks ----

    private mutating func heard(_ locked: [UInt8], _ line: Line, _ now: Double) throws -> [Do] {
        let j = try Json(reading: open[line]!.locks.unlock(locked))
        guard friend?.line == line else { return try heardBefore(j, line, now) }
        friend!.lastHeard = now
        friend!.budget = min(Limits.burst, friend!.budget + (now - friend!.filled) * Limits.each) - 1
        friend!.filled = now
        guard friend!.budget >= 0 else { return end(.disturbed, now) }
        if j["bye"] != nil { return end(.parted, now) }
        if let has = j["has"]?.asWhole { friend!.waiting.removeAll { $0.number <= has } }
        guard let said = j["say"] else { return [] }
        let number = try j.whole("number")
        // Told again after the phones had lost each other, and here already.
        if number <= friend!.heard { return [] }
        guard number == friend!.heard + 1 else { throw Malformed("something in between is missing") }
        friend!.heard = number
        // What nobody can read counts as lost. It isn't known what it said.
        guard let message = try? Message(told: said, by: book) else { return [] }
        return [.tell(.told(message))]
    }

    private mutating func heardBefore(_ j: Json, _ line: Line, _ now: Double) throws -> [Do] {
        if let friend {
            guard friend.line == nil, try [UInt8](j.text("again").utf8).isSame(as: Array(proof(friend.secret, open[line]!.said!, of: friend.name).utf8)) else { return wrong(line, now) }
            let has = try j.whole("has")
            self.friend!.waiting.removeAll { $0.number <= has }
            join(line, now)
            let others = open.keys.filter { $0 != line }.sorted().flatMap { close($0) }
            return others + [.stopLooking, .tell(.back)] + self.friend!.waiting.flatMap { send($0.bytes, on: line, now) }
        }
        guard j["touched"] != nil, !open[line]!.hasTouched else { throw Malformed("nobody says that yet") }
        open[line]!.hasTouched = true
        open[line]!.at = now
        return open[line]!.isTouched ? meet(line, now) : [tellSigns()]
    }

    /// Both have touched the same signs.
    private mutating func meet(_ line: Line, _ now: Double) -> [Do] {
        friend = Friend(name: open[line]!.hello!.name, secret: open[line]!.secret!)
        join(line, now)
        return open.keys.filter { $0 != line }.sorted().flatMap { close($0) } + [.stopLooking, .tell(.met)]
    }
    private mutating func join(_ line: Line, _ now: Double) {
        friend!.line = line; friend!.lastHeard = now; friend!.lastSaid = now; friend!.filled = now
        phase = .together
        found = [:]; calls = [:]
    }

    // ---- Ends ----

    private mutating func close(_ line: Line) -> [Do] { open.removeValue(forKey: line) == nil ? [] : [.close(line)] }

    /// A connection is gone, or isn't wanted any more.
    private mutating func drop(_ line: Line, _ now: Double) -> [Do] {
        guard let one = open[line] else { return [] }
        var out = close(line)
        if let name = one.hello?.name { calls[name] = now + patience.again - patience.greeting / 4 }
        if friend?.line == line {
            friend!.line = nil
            phase = .away(since: now)
            return out + [.look(as: name), .tell(.away)]
        }
        // The other saw which signs would show, and went away before we could.
        if one.saidKey, !one.isLocked { brokenOff += 1 }
        if brokenOff >= Limits.brokenOff, friend == nil { return out + end(.disturbed, now) }
        if one.isLocked, friend == nil { out.append(tellSigns()) }
        return out
    }
    /// It said something that can't be.
    private mutating func wrong(_ line: Line, _ now: Double) -> [Do] { friend?.line == line ? end(.disturbed, now) : drop(line, now) }

    private mutating func end(_ why: End, _ now: Double) -> [Do] {
        guard phase != .over else { return [] }
        let out = open.keys.sorted().flatMap { close($0) } + (isLooking ? [Do.stopLooking] : [])
        phase = .over
        friend = nil
        return out + [.tell(.over(why))]
    }

    // ---- Sending ----

    private mutating func send(_ json: Json, on line: Line, _ now: Double) -> [Do] { send(json.canonical, on: line, now) }
    private mutating func send(_ plain: [UInt8], on line: Line, _ now: Double) -> [Do] {
        guard plain.count <= Limits.friend - 1_024, let locked = try? open[line]?.locks.lock(plain) else { return [] }
        if friend?.line == line { friend!.lastSaid = now }
        return [.send(line, Meeting.frame(locked))]
    }
    static func frame(_ bytes: [UInt8]) -> [UInt8] { [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: bytes.count >> $0) } + bytes }
}
