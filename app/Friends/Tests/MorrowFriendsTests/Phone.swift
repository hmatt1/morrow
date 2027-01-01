// A phone with everything in it that the app has to put together: the meeting, what the two do, and the home that is saved. Whoever builds the
// app can read here in which order all of it is called. And the air between phones, in which connections break, and somebody can listen.
import Foundation
@testable import MorrowFriends

/// Behaves like locks and is none: enough to see that a wrong key, another order or a changed byte opens nothing.
struct PretendLocks: Locks {
    let publicKey: [UInt8], secretKey: [UInt8]
    private var theirs: [UInt8] = [], said: [UInt8] = [], shared: [UInt8]?, sent = 0, got = 0
    init() { secretKey = (0..<32).map { _ in .random(in: 0...255) }; publicKey = Sha256.digest(secretKey) }
    /// Stands in for what only the two can work out: a book of whose secret belongs to which key, that only this file can look into.
    nonisolated(unsafe) private static var book: [[UInt8]: [UInt8]] = [:]
    private static let lock = NSLock()

    mutating func meet(_ theirs: [UInt8], said: [UInt8]) throws -> [UInt8] {
        self.theirs = theirs; self.said = said
        Self.lock.withLock { Self.book[publicKey] = secretKey }
        return Sha256.hmac(key: secretKey, theirs + said)
    }
    mutating func open(with proof: [UInt8]) throws {
        guard let other = Self.lock.withLock({ Self.book[theirs] }), proof == Sha256.hmac(key: other, publicKey + said) else { throw Malformed("another key") }
        shared = Sha256.digest((publicKey.lexicographicallyPrecedes(theirs) ? secretKey + other : other + secretKey) + said)
    }
    private func pad(_ from: [UInt8], _ n: Int, _ bytes: [UInt8]) -> [UInt8] {
        var out: [UInt8] = [], i = 0
        while out.count < bytes.count { out += Sha256.digest(shared! + from + Array("\(n)/\(i)".utf8)); i += 1 }
        return zip(bytes, out).map { $0 ^ $1 }
    }
    private func tag(_ from: [UInt8], _ n: Int, _ bytes: [UInt8]) -> [UInt8] { Sha256.hmac(key: shared! + from, Array("\(n)".utf8) + bytes) }
    mutating func lock(_ plain: [UInt8]) throws -> [UInt8] { sent += 1; let hidden = pad(publicKey, sent, plain); return hidden + tag(publicKey, sent, hidden) }
    mutating func unlock(_ locked: [UInt8]) throws -> [UInt8] {
        got += 1
        guard locked.count >= 32, tag(theirs, got, Array(locked.dropLast(32))) == Array(locked.suffix(32)) else { throw Malformed("it was changed on its way") }
        return pad(theirs, got, Array(locked.dropLast(32)))
    }
    func secret() throws -> [UInt8] { shared! }
}

func newName() -> String { (0..<12).map { _ in UInt8.random(in: 0...255) }.hex }

final class Phone {
    let world: String, pet: String
    var home: Home, book: Book
    var meeting: Meeting?, doings: Doings?
    var isLiving: Bool { meeting != nil }
    var ours: Arrival?, visit: String?, began = 0, clock = 1_000_000
    var eggs: [Offspring] = [], news: [Meeting.News] = [], found: [Meeting.Found] = [], happened: [Doings.News] = [], isShown = false
    var hasRoom = true, isWilling: (Wish) -> Bool = { _ in true }, patience = Patience()
    private var runs = 0, parts = 0

    init(_ world: String, book: Book = .standard, genome: (GeneSet, GeneSet)? = nil) {
        self.world = world; self.book = book
        pet = "\(world)/1/5"
        home = Home(worldKey: world, secret: secret(world), run: "\(world)-run-0", lineages: [Lineage(key: pet, foundedIn: world)])
        home.ours = [pet]
        genes = genome ?? (MorrowFriendsTests.genes("first-of-\(world)"), MorrowFriendsTests.genes("second-of-\(world)"))
    }
    private let genes: (GeneSet, GeneSet)

    /// The player would like to meet a friend.
    func look(_ now: Double) -> [Meeting.Do] {
        (news, found, happened, visit, doings, ours) = ([], [], [], nil, nil, nil)
        meeting = Meeting(name: newName(), patience: patience, book: book) { PretendLocks() }
        return meeting!.look(at: now)
    }

    /// What the meeting tells the game.
    func heard(_ one: Meeting.News, _ now: Double) -> [Meeting.Do] {
        news.append(one)
        switch one {
        case .signs(let found): self.found = found
        case .met:
            // Both players have touched the same signs. Now each says who comes.
            parts += 1
            ours = Arrival(introduces: home.introduce(pet, looks: .object(["species": .text("Species_Morrow"), "nameShown": .text("Pet of \(world)")])), homeKey: "\(world)/1/2", worldKey: world, branch: "1", rules: book.versions, part: Sha256.digest(Array("\(world) \(parts) \(home.run)".utf8)).hex)
            return meeting!.say(.arrives(ours!), at: now)
        case .told(.arrives(let theirs)):
            guard visit == nil, let meet = try? Meet(ours: ours!, theirs: theirs, ourRun: home.run) else { return meeting!.part(at: now) }
            doings = Doings(meet, by: book)
            visit = meet.visitKey
            began = clock
            return change(now) { $0.begin(meet, at: clock, by: book) }
        case .told(.said(.event)), .told(.said(.thing)), .told(.wish), .told(.answer), .told(.begins), .told(.over), .told(.brings):
            guard case .told(let message) = one, doings != nil else { return [] }
            return take(doings!.hear(message, secondsIn: clock - began), now)
        case .told(.said(let said)): return change(now) { $0.hear(said, at: clock, by: book) }
        case .told(.shows): isShown = true
        case .over:
            if let visit { _ = change(now) { $0.end(visit, at: clock); return [] } }
            meeting = nil
            doings = nil
        default: break
        }
        return []
    }

    /// A boundary: the home changes, is saved, and only then the other is told.
    func change(_ now: Double, _ what: (inout Home) -> [Said]) -> [Meeting.Do] {
        var after = home
        let answers = what(&after)
        home = after  // here the app saves
        return answers.flatMap { meeting?.say(.said($0), at: now) ?? [] }
    }
    /// What the two did, or would like to.
    func take(_ step: Doings.Step, _ now: Double) -> [Meeting.Do] {
        var out = step.say.flatMap { meeting!.say($0, at: now) }
        for said in step.save { out += change(now) { $0.hear(said, at: clock, by: book) } }
        out += step.sayOnceSaved.flatMap { meeting!.say($0, at: now) }
        happened += step.news
        for one in step.news {
            switch one {
            case .isAsked(let wish): out += take(doings!.answer(isWilling(wish), secondsIn: clock - began), now)
            case .otherIsDone(let theirs): out += take(doings!.over(Over(theirs.outcome, lastedSeconds: theirs.lastedSeconds, didWell: 0.5, bondTurns: home.bonds.turns(pet, home.visit(visit!)!.guest)), secondsIn: clock - began), now)
            case .cheats: out += meeting!.part(at: now)
            default: break
            }
        }
        // Life plays what was agreed on, one after the other.
        while let next = home.nextToPlay() { _ = change(now) { $0.begun(next.event, in: next.visitKey, at: clock, by: book); return [] } }
        return out
    }

    func wish(_ action: String, withThing: Int? = nil, _ now: Double) -> [Meeting.Do] { doings.map { _ in take(doings!.wish(action, withThing: withThing), now) } ?? [] }
    func isDone(_ over: Over, _ now: Double) -> [Meeting.Do] { doings.map { _ in take(doings!.over(over, secondsIn: clock - began), now) } ?? [] }
    func bring(_ kind: String, _ now: Double) -> [Meeting.Do] { doings.map { _ in take(doings!.bring(kind), now) } ?? [] }
    /// The player would like the two to have an egg.
    func consent(_ now: Double) -> [Meeting.Do] {
        guard let visit else { return [] }
        parts += 1
        return change(now) { $0.consent(in: visit, offerPart: "o\(parts)-\(home.run)", parent: Parent(key: pet, species: "Species_Morrow", firstSet: genes.0, secondSet: genes.1), hasRoom: hasRoom, at: clock, by: book) }
    }
    func claim() {
        for child in home.eggsToCome { _ = change(0) { if let egg = $0.claim(child.childKey, hasRoom: hasRoom, at: clock) { eggs.append(egg) }; return [] } }
    }
    /// The app has ended, or was killed, and starts again from a save.
    func dies(from save: Home? = nil) {
        runs += 1
        home = save ?? home
        home.goOn(run: "\(world)-run-\(runs)-\(Int.random(in: 0..<1_000_000_000))", at: clock)
        (meeting, doings, visit, ours) = (nil, nil, nil, nil)
    }
}

/// The air between phones: it does what each `Meeting` asks for. Bytes come in any pieces, and later than they were sent.
final class Air {
    struct Wire { let a: Phone, b: Phone, lineA: Int, lineB: Int; var isOpen = true }
    var phones: [Phone], now = 0.0, wires: [Wire] = [], names: [(ObjectIdentifier, String)] = []
    private var coming: [(at: Double, what: () -> Void)] = [], lines = 0
    /// What goes over the air, as somebody would hear who listens, and who can change it.
    var heard: [[UInt8]] = [], change: (([UInt8]) -> [UInt8])?
    /// Whether phones can find and reach each other just now.
    var isClear = true { didSet { if !isClear { for i in wires.indices { cut(i) } }; show() } }

    init(_ phones: Phone...) { self.phones = phones }

    func run(_ some: [Meeting.Do], of phone: Phone) {
        for one in some {
            switch one {
            case .look(let name): names.removeAll { $0.0 == ObjectIdentifier(phone) }; names.append((ObjectIdentifier(phone), name)); show()
            case .stopLooking: names.removeAll { $0.0 == ObjectIdentifier(phone) }; show()
            case .call(let name):
                guard isClear, let other = phones.first(where: { p in names.contains { $0.0 == ObjectIdentifier(p) && $0.1 == name } }), other !== phone else { continue }
                lines += 2
                let wire = Wire(a: phone, b: other, lineA: lines, lineB: lines + 1)
                wires.append(wire)
                later { self.tell(wire.a) { $0.connected(wire.lineA, isCalledByUs: true, at: self.now) } }
                later { self.tell(wire.b) { $0.connected(wire.lineB, isCalledByUs: false, at: self.now) } }
            case .send(let line, let bytes):
                guard let i = wires.firstIndex(where: { $0.a === phone && $0.lineA == line || $0.b === phone && $0.lineB == line }), wires[i].isOpen else { continue }
                let sent = change?(bytes) ?? bytes, isA = wires[i].a === phone && wires[i].lineA == line
                heard.append(sent)
                let cut = Int.random(in: 0...sent.count)
                for piece in [Array(sent[..<cut]), Array(sent[cut...])] where !piece.isEmpty {
                    later { if self.wires[i].isOpen { self.tell(isA ? self.wires[i].b : self.wires[i].a) { $0.received(piece, on: isA ? self.wires[i].lineB : self.wires[i].lineA, at: self.now) } } }
                }
            case .close(let line):
                if let i = wires.firstIndex(where: { $0.a === phone && $0.lineA == line || $0.b === phone && $0.lineB == line }) { cut(i) }
            case .tell(let news): run(phone.heard(news, now), of: phone)
            }
        }
    }
    func cut(_ i: Int) {
        guard wires[i].isOpen else { return }
        later {
            guard self.wires[i].isOpen else { return }
            self.wires[i].isOpen = false
            self.tell(self.wires[i].a) { $0.closed(self.wires[i].lineA, at: self.now) }
            self.tell(self.wires[i].b) { $0.closed(self.wires[i].lineB, at: self.now) }
        }
    }
    private func show() {
        for phone in phones { later { self.tell(phone) { $0.found(self.isClear ? self.names.filter { $0.0 != ObjectIdentifier(phone) }.map(\.1) : [], at: self.now) } } }
    }
    func tell(_ phone: Phone, _ what: (inout Meeting) -> [Meeting.Do]) { if phone.meeting != nil { run(what(&phone.meeting!), of: phone) } }
    /// In the order it was asked for, a twentieth of a second from now.
    private func later(_ what: @escaping () -> Void) { coming.append((now + 0.05, what)) }

    func pass(_ seconds: Double) {
        let end = now + seconds
        while now < end {
            now += 0.05
            for phone in phones { phone.clock = 1_000_000 + Int(now) }
            while let first = coming.first, first.at <= now { coming.removeFirst(); first.what() }
            if Int((now * 20).rounded()) % 10 == 0 { for phone in phones { tell(phone) { $0.tick(at: self.now) } } }
        }
    }
    func all(_ what: (Phone, Double) -> [Meeting.Do]) { for phone in phones { run(what(phone, now), of: phone) } }

    /// The players look at both screens, and each touches what both show.
    func touchTheSame(_ a: Phone, _ b: Phone) {
        for (one, other) in [(a, b), (b, a)] {
            guard let same = one.found.first(where: { f in other.found.contains { $0.signs == f.signs } }) else { continue }
            tell(one) { $0.touch(same.id, at: self.now) }
        }
    }
    func meet(_ a: Phone, _ b: Phone) {
        for phone in [a, b] { run(phone.look(now), of: phone) }
        pass(4)
        touchTheSame(a, b)
        pass(2)
    }
}
