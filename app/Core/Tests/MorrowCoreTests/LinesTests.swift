// What is said of a particular creature (Countries/Lines.swift).
import Foundation
import Testing
@testable import MorrowCore

@Suite struct ParticularLines {
    private let words = Words.all, every = Words.particular
    private func being(_ action: String?, _ id: Int = 7, signs: [String] = [], states: [String: Double] = [:], place: String = "PlaceKind_Den") -> Being {
        Being(id: 1, name: "Somebody", stage: "LifeStage_Adult", hatched: 0, place: place, activity: action.map { Activity(id: id, action: $0, doer: 1, began: 0, ends: 99) }, states: states, signs: signs)
    }
    private func say(_ b: Being, _ kind: String?, _ country: String = "wind", outcome: Outcome? = nil, said: Act? = nil, news: String? = nil) -> String { words.line(b, of: kind, country: country, outcome: outcome, said: said, news: news) }

    /// In the voice of the look: ten words or so, no number, and a full stop comes by itself.
    @Test func itsVoice() {
        #expect(every.count == 11 && every["anywhere"]!.count == 33); for l in every.values.flatMap(\.values).flatMap(\.values).joined() { #expect(l.split(separator: " ").count <= 11 && !l.contains("!") && !l.contains("'") && !l.hasSuffix(".") && l.rangeOfCharacter(from: .decimalDigits) == nil, "\(l)") }
    }
    private static let ontology = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../ontology/samples/lines.jsonld")
    @Test(.enabled(if: FileManager.default.fileExists(atPath: ontology.path()), "the ontology on this branch has no lines yet")) func theOntologyKnowsThem() throws {
        struct File: Decodable { struct Entry: Decodable { let id: String; enum CodingKeys: String, CodingKey { case id = "@id" } }; let graph: [Entry]; enum CodingKeys: String, CodingKey { case graph = "@graph" } }
        let known = Set(try JSONDecoder().decode(File.self, from: Data(contentsOf: Self.ontology)).graph.map(\.id)); for k in Set(every.values.flatMap(\.keys)) { #expect(known.contains("life:" + k), "\(k)") }
    }
    /// Without a line, or with one that nobody has heard of, everything is as it was.
    @Test func whoeverHasNone() {
        for id in 0..<200 { for a in ["Action_Sleep", "Action_Wander", "Action_Hide", nil] { for c in ["wind", "marsh", "bones"] { let b = being(a, id, states: id % 7 == 0 ? ["State_Hunger": 0.9] : [:]), w = words.line(b, country: c, outcome: nil, said: nil); #expect(say(b, nil, c) == w && say(b, "Line_Nobody", c) == w) } } }
    }
    /// What is said of it here, else what is said of it anywhere, else what is said of anybody.
    @Test func whoItIs() {
        #expect(say(being("Action_Hide"), "Line_Hark", "canyon") == "is under its ears. Echo by echo"); #expect(say(being("Action_Hide"), "Line_Hark") == "is under its ears, and can still hear you"); #expect(say(being("Action_Hide", signs: ["WarningSign_Cowering"]), "Line_Umber", "heath") == "is a rock that came with the others")
        #expect(say(being("Action_Hide"), "Line_Eddy", "canyon") == words.line(being("Action_Hide"), country: "canyon", outcome: nil, said: nil)); #expect((0..<9).contains { say(being("Action_GreetTheGiant", $0), "Line_Choir", "high") == "has met seven more" }); #expect(say(being("Action_CallOut"), "Line_Hark", "canyon", news: "Happening_ThirdVoice") == words.line(being("Action_CallOut"), country: "canyon", outcome: nil, said: nil, news: "Happening_ThirdVoice"))
        #expect(say(being(nil), "Line_Umber", "rain", news: "Happening_AfternoonRain") == "weighs twice as much, and stays"); #expect((0..<9).contains { say(being("Action_KeepWatch", $0, place: "PlaceKind_DryRock"), "Line_Dollop", "tide") == "has been put on the shelf" })
    }
    /// What is graver goes first: that it is ill, that it has said no, that it is hungry.
    @Test func whatIsGraver() {
        #expect(say(being("Action_Sleep", signs: ["WarningSign_Limping"]), "Line_Hark").hasPrefix("is hurt")); #expect(say(being("Action_Hide"), "Line_Hark", outcome: Outcome(id: 1, action: "Action_Cuddle", other: 1, at: 0, end: .declined)).hasSuffix("ready for hands"))
        #expect(say(being("Action_Wander", states: ["State_Hunger": 0.9]), "Line_Dollop") == "is looking at your hands"); #expect(say(being(nil), "Line_Dollop", said: .call) == "has heard you")
    }
    /// It sleeps every night, and has one line for that. It isn't the only one that is heard.
    @Test func notAlwaysTheSame() {
        let l = (0..<300).map { say(being("Action_Sleep", $0 * 4 + 1), "Line_Umber", "bones") }, own = l.filter { $0 == "lies down beside it. Same size, nearly" }.count; #expect(own > 150 && own < 250, "\(own)"); #expect(Set(l).count >= 3, "\(Set(l))")
    }
}
