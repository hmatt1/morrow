// The radio for `Meeting`: Network framework with Apple's peer-to-peer Wi-Fi. It needs Wi-Fi to be switched on and no network, no account and
// no internet. Nothing is decided here: bytes go in and out, and `Meeting` says what to do. Why it is this and nothing else is in README.md.
//
// The app's Info.plist has to have NSLocalNetworkUsageDescription, and `Nearby.service` in NSBonjourServices.
#if canImport(Network) && canImport(CryptoKit)
import Dispatch
import MorrowFriends
import Network

public actor Nearby {
    public static let service = "_strange-beasts._tcp"

    public enum News: Sendable, Equatable {
        case meeting(Meeting.News)
        /// The player has said no to the local network, now or long ago. Only Settings can change that. `false` once it works after all.
        case isNotAllowed(Bool)
    }

    /// What happens, in its order. For one reader.
    public nonisolated let news: AsyncStream<News>
    private let tell: AsyncStream<News>.Continuation

    /// Everything happens on this one queue: what Network calls, and what the game asks.
    private let queue = DispatchSerialQueue(label: "beasts.nearby")
    public nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private var meeting: Meeting
    private var listener: NWListener?, browser: NWBrowser?, clock: DispatchSourceTimer?
    private var ends: [String: NWEndpoint] = [:]
    /// Calls nobody has answered yet, and since when.
    private var calls: [String: (connection: NWConnection, since: Double)] = [:]
    /// Peer-to-peer Wi-Fi can take some seconds the first time. A second call would only break off the first.
    private static let rings = 8.0
    private var lines: [Meeting.Line: NWConnection] = [:], last = 0
    private var isNotAllowed = false
    private let began = ContinuousClock.now
    /// For tests without Bonjour: who listens at which port of this very machine.
    private let isOnOneMachine: Bool
    private static let machine = Machine()

    /// One for each time a player looks for a friend.
    public init(book: Book = .standard, patience: Patience = Patience()) { self.init(book: book, patience: patience, isOnOneMachine: false) }
    init(book: Book, patience: Patience, isOnOneMachine: Bool) {
        (news, tell) = AsyncStream.makeStream(of: News.self)
        self.isOnOneMachine = isOnOneMachine
        var chance = SystemRandomNumberGenerator()
        meeting = Meeting(name: (0..<12).map { _ in UInt8.random(in: 0...255, using: &chance) }.hex, patience: patience, book: book) { HpkeLocks() }
    }

    // ---- What the game asks. Each is done in the order in which it was asked ----

    public nonisolated func look() { ask { $0.look(at: $1) } }
    public nonisolated func touch(_ found: Meeting.Found) { ask { $0.touch(found.id, at: $1) } }
    /// Only what is saved already.
    public nonisolated func say(_ messages: [Message]) { ask { meeting, now in messages.flatMap { meeting.say($0, at: now) } } }
    public nonisolated func part() { ask { $0.part(at: $1) } }
    /// The app goes to the background (`scenePhase == .background`, not `.inactive`), and is back.
    public nonisolated func rest() { ask { $0.rest(at: $1) } }
    public nonisolated func wake() { ask { $0.wake(at: $1) } }

    private nonisolated func ask(_ what: @escaping @Sendable (inout Meeting, Double) -> [Meeting.Do]) {
        queue.async { self.assumeIsolated { me in me.run(what(&me.meeting, me.now)) } }
    }
    /// Goes on while the phone sleeps, so that a friend isn't waited for longer than was said.
    private var now: Double { let passed = began.duration(to: .now).components; return Double(passed.seconds) + Double(passed.attoseconds) / 1e18 }

    // ---- What `Meeting` says is to be done ----

    private func run(_ some: [Meeting.Do]) {
        for one in some {
            switch one {
            case .look(let name): look(as: name)
            case .stopLooking: stopLooking()
            case .call(let name): call(name)
            case .send(let line, let bytes): lines[line]?.send(content: bytes, completion: .contentProcessed { _ in })
            case .close(let line):
                // What was said last still goes out.
                lines.removeValue(forKey: line)?.send(content: nil, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in })
            case .tell(let news):
                tell.yield(.meeting(news))
                if case .over = news { stopLooking(); clock?.cancel(); clock = nil; tell.finish() }
            }
        }
    }

    /// Between phones that stand side by side, with or without a network. Never over mobile data.
    private func parameters() -> NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = Int(Self.rings)
        tcp.connectionDropTime = 10
        let all = NWParameters(tls: nil, tcp: tcp)
        all.includePeerToPeer = !isOnOneMachine
        all.prohibitedInterfaceTypes = [.cellular]
        return all
    }

    private func look(as name: String) {
        stopLooking()
        startClock()
        guard let listener = try? NWListener(using: parameters()) else { return }
        // The name of the phone is nobody's business: a number from true chance, another one each time.
        if !isOnOneMachine { listener.service = NWListener.Service(name: name, type: Self.service) }
        listener.newConnectionHandler = { [weak self] connection in self?.assumeIsolated { $0.take(connection, calling: nil) } }
        listener.stateUpdateHandler = { [weak self, weak listener] state in
            self?.assumeIsolated { me in
                switch state {
                case .ready: if me.isOnOneMachine, let port = listener?.port { Self.machine.listens(name, port) } else { me.allowed(true) }
                case .waiting(let error): me.noticed(error)
                case .failed(let error): me.noticed(error); me.listener = nil
                default: break
                }
            }
        }
        listener.start(queue: queue)
        self.listener = listener
        if isOnOneMachine { return }
        let browser = NWBrowser(for: .bonjour(type: Self.service, domain: nil), using: parameters())
        browser.stateUpdateHandler = { [weak self] state in
            self?.assumeIsolated { me in
                switch state {
                case .ready: me.allowed(true)
                case .waiting(let error), .failed(let error): me.noticed(error)
                default: break
                }
            }
        }
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            self?.assumeIsolated { me in
                me.ends = [:]
                // If a name was taken Bonjour has added something to it. Ours are always 24 letters long.
                for case .service(let name, _, _, _) in results.map(\.endpoint) { me.ends[String(name.prefix(24))] = results.first { $0.endpoint.isNamed(name) }?.endpoint }
                me.run(me.meeting.found(Array(me.ends.keys), at: me.now))
            }
        }
        browser.start(queue: queue)
        self.browser = browser
    }

    /// As soon as the friend is there: looking for others slows down what the two tell each other.
    private func stopLooking() {
        listener?.cancel(); listener = nil
        browser?.cancel(); browser = nil
        for one in calls.values { one.connection.cancel() }
        calls = [:]
        ends = [:]
    }

    private func call(_ name: String) {
        guard let end = isOnOneMachine ? Self.machine.end(of: name) : ends[name] else { return }
        if let before = calls[name] {
            if now - before.since < Self.rings { return }
            before.connection.cancel()
        }
        let connection = NWConnection(to: end, using: parameters())
        calls[name] = (connection, now)
        take(connection, calling: name)
    }

    /// A connection that we asked for, or that somebody else did. `Meeting` only hears of it once it is there.
    private func take(_ connection: NWConnection, calling name: String?) {
        guard lines.count < 2 * Limits.atOnce else { return connection.cancel() }
        last += 1
        let line = last
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            self?.assumeIsolated { me in
                guard let connection else { return }
                switch state {
                case .ready:
                    if let name { guard me.calls[name]?.connection === connection else { return connection.cancel() }; me.calls[name] = nil }
                    me.lines[line] = connection
                    me.run(me.meeting.connected(line, isCalledByUs: name != nil, at: me.now))
                    me.listen(on: line, connection)
                case .failed, .cancelled:
                    if let name, me.calls[name]?.connection === connection { me.calls[name] = nil }
                    me.isGone(line)
                default: break
                }
            }
        }
        connection.start(queue: queue)
    }

    private func listen(on line: Meeting.Line, _ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self, weak connection] data, _, isComplete, error in
            self?.assumeIsolated { me in
                guard let connection else { return }
                guard me.lines[line] === connection else { return connection.cancel() }
                if let data, !data.isEmpty { me.run(me.meeting.received([UInt8](data), on: line, at: me.now)) }
                if isComplete || error != nil { connection.cancel(); me.isGone(line) } else { me.listen(on: line, connection) }
            }
        }
    }
    private func isGone(_ line: Meeting.Line) {
        guard lines.removeValue(forKey: line) != nil else { return }
        run(meeting.closed(line, at: now))
    }

    // ---- Time, and what the player allows ----

    private func startClock() {
        guard clock == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
        timer.setEventHandler { [weak self] in
            self?.assumeIsolated { me in
                if me.isOnOneMachine { me.run(me.meeting.found(Self.machine.names, at: me.now)) }
                me.run(me.meeting.tick(at: me.now))
            }
        }
        timer.resume()
        clock = timer
    }

    /// There is no way to ask whether the player allows it. It shows as this error while looking (TN3179).
    private func noticed(_ error: NWError) { if case .dns(let code) = error, code == -65570 { allowed(false) } }
    private func allowed(_ isAllowed: Bool) {
        guard isNotAllowed == isAllowed else { return }
        isNotAllowed = !isAllowed
        tell.yield(.isNotAllowed(isNotAllowed))
    }
}

extension NWEndpoint {
    fileprivate func isNamed(_ name: String) -> Bool { if case .service(name, _, _, _) = self { true } else { false } }
}

/// Stands in for Bonjour where two meet on one machine.
private final class Machine: @unchecked Sendable {
    private let lock = DispatchQueue(label: "beasts.machine")
    private var ports: [String: NWEndpoint.Port] = [:]
    var names: [String] { lock.sync { Array(ports.keys) } }
    func listens(_ name: String, _ port: NWEndpoint.Port) { lock.sync { ports[name] = port } }
    func end(of name: String) -> NWEndpoint? { lock.sync { ports[name].map { .hostPort(host: "127.0.0.1", port: $0) } } }
}
#endif
