/// The name of one definition. Its raw value is what a save holds.
///
/// Go through `allCases` when the order matters: a dictionary's order changes from run to run, and adding up its values
/// in a different order gives a slightly different creature.
public protocol DefinitionID: RawRepresentable, CaseIterable, Codable, CodingKeyRepresentable, Hashable, Sendable
where RawValue == String {}

/// A fact about how life works, the same for every creature.
public protocol Definition: Identifiable, Sendable where ID: DefinitionID {
    static var table: [ID: Self] { get }
}

/// One part of a creature's state.
public protocol Component: Codable, Equatable, Sendable {
    init()
}

/// What one system may read and change, generated from its declaration in ontology/data/systems.jsonld.
public protocol SystemContract {
    associatedtype Reads: Sendable
    associatedtype Writes: Sendable

    static var name: String { get }
    static var order: Int { get }
    static var runsEvery: TimescaleID { get }

    static func reads(of creature: Creature) -> Reads
    static func writes(of creature: Creature) -> Writes
    static func store(_ writes: Writes, in creature: inout Creature)
}

/// One process of the simulation. It is handed only what its contract declares, so using anything else doesn't compile.
public protocol LifeSystem {
    associatedtype Contract: SystemContract

    /// Moves the creature on by one step of the contract's timescale.
    static func step(_ reads: Contract.Reads, _ writes: inout Contract.Writes)
}

extension Creature {
    /// Runs one step of a system and keeps what it was allowed to change.
    public mutating func run<System: LifeSystem>(_ system: System.Type) {
        var writes = System.Contract.writes(of: self)
        System.step(System.Contract.reads(of: self), &writes)
        System.Contract.store(writes, in: &self)
    }
}
