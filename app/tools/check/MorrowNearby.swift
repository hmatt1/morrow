// The border of app/Friends to Apple's Network and CryptoKit, which a PC lacks.
import MorrowFriends
public actor Nearby {
    public enum News: Sendable, Equatable { case isNotAllowed(Bool), meeting(Meeting.News), notes(String) }
    public nonisolated let news: AsyncStream<News>
    public init(book: Book = .standard, patience: Patience = Patience()) { news = AsyncStream { _ in } }
    public nonisolated func look() {}
    public nonisolated func touch(_ found: Meeting.Found) {}
    public nonisolated func say(_ messages: [Message]) {}
    public nonisolated func part() {}
    public nonisolated func rest() {}
    public nonisolated func wake() {}
}
