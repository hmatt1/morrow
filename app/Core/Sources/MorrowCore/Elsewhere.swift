// The ten countries, as far as the page that shows them needs to know them. Resources/elsewhere.json, written by app/tools/web.mjs.

public struct Elsewhere: Codable, Sendable, Identifiable {
    public let id, name, line: String
    /// Its colors at the hour when it is best seen.
    public let colors: [String: String]
    public static let all: [Elsewhere] = Country.read("elsewhere")
    /// It is there, and not only its colors: one can look into it and go there.
    public var isThere: Bool { Countries.whole.contains(id) }
}
