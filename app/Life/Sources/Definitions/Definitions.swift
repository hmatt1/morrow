// The files a life is lived by: all definitions, the words of the diary, and with what a new world begins. tools/export_rules.py writes them.
import Foundation
import Living

public enum Definitions {
    private static func read(_ name: String) throws -> [UInt8] {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Resources") ?? Bundle.module.url(forResource: name, withExtension: "json") else { throw Unreadable("there is no \(name).json") }
        return [UInt8](try Data(contentsOf: url))
    }
    /// Made ready once, because everybody lives by the same.
    public static let rules = Result { try Rules(Book(reading: read("rules"), renamed: read("renamed"))) }
    /// Those of a world in which nobody falls ill and nobody dies.
    public static let calmRules = Result { try Rules(Book(reading: read("rules"), direction: read("calm"), renamed: read("renamed"))) }
    public static func rules(isCalm: Bool) throws -> Rules { try (isCalm ? calmRules : rules).get() }
    public static let texts = Result { try Texts(reading: read("texts")) }
    public static let start = Result { try NewWorld(reading: read("start")) }
}
