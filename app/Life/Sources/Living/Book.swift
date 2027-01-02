// simulation/book.py: every definition, as `morrow-ontology export` writes them (docs/EXPORT.md). This is the only place that knows what that file
// looks like.

/// The place of a definition's name among all names in their order. So comparing two of them is comparing their names, as Python does.
typealias Def = Int
let none = -1

public final class Book: @unchecked Sendable {
    /// The form of the export that is understood here.
    static let form = 1
    let names: [String]
    let entries: [JSON]
    private let places: [String: Def]
    private let byClass: [String: [Def]]
    /// What the schema says of components and records: by name their `root`, who has one (`ownedBy`), and of each field its `kind`, whether it is
    /// `many`, and what it is `keyedBy`.
    let classes: [String: JSON]
    /// The fields of records that hold a number with a point. A name means the same wherever it is.
    let doubles: Set<String>
    /// The entities that are somebody.
    let someone: Set<String>
    /// Names in older saves that have become others since: what was called that is the same thing, and goes on under its new name.
    let renamed: [String: String]
    /// The fingerprint of the definitions, to say by which somebody lived.
    public let print: String

    /// Every list in it stands in the one order there is, and is gone through like that. `direction` is one of ontology/samples/directions: these
    /// definitions without some of them (tools/export_rules.py writes it).
    public init(reading bytes: [UInt8], direction: [UInt8]? = nil, renamed: [UInt8]? = nil) throws {
        self.renamed = try renamed.map { try JSON(reading: $0).record.compactMapValues(\.text) } ?? [:]
        let all = try JSON(reading: bytes), way = try direction.map { try JSON(reading: $0) } ?? .null
        guard all["form"].int == Self.form else { throw Unreadable("these definitions have a form that nobody here can read") }
        guard let print = all["fingerprint"].text, way.isNull || way["of"].text == print else { throw Unreadable("these files are of other definitions") }
        let without = Set(way["without"].texts)
        var found: [String: (className: String, entry: JSON)] = [:]
        func take(_ one: JSON, _ className: String) { if let id = one["id"].text, !without.contains(id) { let name = Book.name(id); found[name] = (className, Book.plain(one, className)) } }
        for (className, some) in all["definitions"].record { for one in some.list { take(one, className) } }
        for one in all["systems"].list { take(one, "System") }
        names = found.keys.sorted(by: before)
        let names = self.names
        entries = names.map { found[$0]!.entry }
        places = Dictionary(uniqueKeysWithValues: names.enumerated().map { ($1, $0) })
        byClass = Dictionary(grouping: names.indices, by: { found[names[$0]]!.className })
        var classes: [String: JSON] = [:]
        for (list, root) in [("components", "Component"), ("records", "Record")] {
            for one in all[list].list {
                let fields = Dictionary(uniqueKeysWithValues: one["fields"].list.map { ($0["name"].text ?? "", JSON.record(["kind": $0["holds"], "many": $0["many"], "keyedBy": $0["keyedBy"]])) })
                classes[Book.name(one["id"].text ?? "")] = .record(["root": .text(root), "fields": .record(fields), "ownedBy": Book.plain(one["ownedBy"])])
            }
        }
        self.classes = classes
        doubles = Set((all["components"].list + all["records"].list).flatMap { $0["fields"].list }.filter { $0["of"].text == "double" }.compactMap { $0["name"].text })
        someone = Set(all["entities"].list.filter { $0["isA"].texts.contains("Someone") }.map { Book.name($0["id"].text ?? "") })
        self.print = way["fingerprint"].text ?? print
        guard !entries.isEmpty, !classes.isEmpty, !someone.isEmpty else { throw Unreadable("these are not all definitions there are") }
    }

    /// An id without the space it is in, as worlds and everybody here have it.
    private static func name(_ id: String) -> String { id.hasPrefix("life:") ? String(id.dropFirst(5)) : id }
    /// An entry or a part with plain names, and with its class under one name, whether that is in the file as its `kind` or is known from where it is.
    private static func plain(_ value: JSON, _ className: String? = nil) -> JSON {
        switch value {
        case .text(let text): return .text(name(text))
        case .list(let all): return .list(all.map { plain($0) })
        case .record(let r):
            var new: [String: JSON] = [:]
            // What something means is only told to people, but for a happening: the diary falls back on it.
            for (key, one) in r where key != "id" { new[key == "kind" ? "@class" : key] = key == "summary" || key.hasPrefix("player") ? one : plain(one) }
            if let className { new["@class"] = .text(className) }
            return .record(new)
        default: return value
        }
    }

    func find(_ name: String) -> Def? { places[name] }
    subscript(_ def: Def) -> JSON { entries[def] }

    /// Every entry of a class, in the order of their names.
    func all(_ className: String) -> [Def] { byClass[className] ?? [] }

    var components: [String] { classes.filter { $0.value["root"].text == "Component" }.keys.sorted(by: before) }
}
