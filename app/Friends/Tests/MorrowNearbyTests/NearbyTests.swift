// What only Apple's systems have. The locks, and two `Nearby` on one machine: over real connections always, and through Bonjour only when asked,
// because a machine that builds may not be allowed to look around its network.
//
//     NEARBY=1 swift test --package-path app/Friends --filter MorrowNearbyTests
#if canImport(Network) && canImport(CryptoKit)
import Foundation
import Testing
@testable import MorrowFriends
@testable import MorrowNearby

@Suite struct HowItIsLocked {
    private func pair() throws -> (HpkeLocks, HpkeLocks) {
        let a = HpkeLocks(), b = HpkeLocks()
        let said = Array("all that was said".utf8), forB = try a.meet(b.publicKey, said: said), forA = try b.meet(a.publicKey, said: said)
        try a.open(with: forA)
        try b.open(with: forB)
        return (a, b)
    }
    @Test func bothReadWhatTheOtherSays() throws {
        let (a, b) = try pair()
        for n in 0..<50 {
            let text = [UInt8](repeating: UInt8(n), count: n * 1000)
            #expect(try b.unlock(a.lock(text)) == text && a.unlock(b.lock(text)) == text)
        }
        #expect(try a.secret() == b.secret() && a.secret().count == 32)
    }
    @Test func nothingIsLeftOutOrChanged() throws {
        let (a, b) = try pair()
        let one = try a.lock([1]), two = try a.lock([2])
        #expect(throws: (any Error).self) { try b.unlock(two) }
        let (c, d) = try pair()
        var changed = try c.lock(Array("hello".utf8))
        changed[0] ^= 1
        #expect(throws: (any Error).self) { try d.unlock(changed) }
        #expect(throws: (any Error).self) { try d.unlock(one) }
    }
    /// Who only knows both public keys and all that was said can't speak for either.
    @Test func nobodyElseCanSpeak() throws {
        let a = HpkeLocks(), b = HpkeLocks(), stranger = HpkeLocks()
        let said = Array("all that was said".utf8)
        _ = try b.meet(a.publicKey, said: said)
        #expect(throws: (any Error).self) { try b.open(with: stranger.meet(b.publicKey, said: said)); _ = try b.unlock(stranger.lock([1])) }
        _ = try a.meet(b.publicKey, said: said)
    }
}

@Suite(.serialized) struct TwoOnOneMachine {
    /// Waits for what one of them is told, for as long as anybody would.
    private func first<T: Sendable>(_ news: inout AsyncStream<Nearby.News>.Iterator, _ what: (Nearby.News) -> T?) async -> T? {
        while let one = await news.next() { if let found = what(one) { return found } }
        return nil
    }
    private func meet(isOnOneMachine: Bool) async throws {
        let a = Nearby(book: .standard, patience: Patience(), isOnOneMachine: isOnOneMachine), b = Nearby(book: .standard, patience: Patience(), isOnOneMachine: isOnOneMachine)
        var fromA = a.news.makeAsyncIterator(), fromB = b.news.makeAsyncIterator()
        a.look()
        b.look()
        func signs(_ n: Nearby.News) -> Meeting.Found? { if case .meeting(.signs(let some)) = n { some.first } else { nil } }
        let one = try #require(await first(&fromA, signs)), other = try #require(await first(&fromB, signs))
        #expect(one.signs == other.signs)
        a.touch(one)
        b.touch(other)
        func met(_ n: Nearby.News) -> Bool? { n == .meeting(.met) ? true : nil }
        #expect(await first(&fromA, met) == true)
        #expect(await first(&fromB, met) == true)
        // As much as a pairing after a hundred generations, in one piece
        let much = Message.said(.no(offerKey: String(repeating: "k", count: Book.longestKey)))
        a.say((0..<50).map { _ in much } + [.answer(true)])
        #expect(await first(&fromB) { $0 == .meeting(.told(.answer(true))) ? true : nil } == true)
        b.rest()
        #expect(await first(&fromA) { $0 == .meeting(.away) ? true : nil } == true)
        a.say([.answer(false)])
        b.wake()
        #expect(await first(&fromB) { $0 == .meeting(.told(.answer(false))) ? true : nil } == true)
        #expect(await first(&fromA) { $0 == .meeting(.back) ? true : nil } == true)
        b.part()
        #expect(await first(&fromA) { $0 == .meeting(.over(.parted)) ? true : nil } == true)
    }
    @Test(.timeLimit(.minutes(1))) func theyMeetAndLoseEachOtherAndMeetAgain() async throws { try await meet(isOnOneMachine: true) }
    @Test(.timeLimit(.minutes(1)), .enabled(if: ProcessInfo.processInfo.environment["NEARBY"] != nil)) func andThroughBonjour() async throws { try await meet(isOnOneMachine: false) }
}
#endif
