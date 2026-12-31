import Foundation
import LifeOntology
import Testing

// Imported without @testable, so these tests can do only what the simulation and the app will be able to.

private enum GrowEars: LifeSystem {
    typealias Contract = DevelopmentContract

    static func step(_ reads: Contract.Reads, _ writes: inout Contract.Writes) {
        writes.traitLevels.traitLevels[.earLength, default: 0] += 0.25
    }
}

private enum CommitEars: LifeSystem {
    typealias Contract = CommitmentContract

    static func step(_ reads: Contract.Reads, _ writes: inout Contract.Writes) {
        writes.committedTraits.commit(committedTraitLevels: reads.traitLevels.traitLevels[.earLength] ?? 0, for: .earLength)
        writes.committedFates.commit(committedFates: .glidingFins, for: .backBud)
    }
}

private enum ForgetEverything: LifeSystem {
    typealias Contract = CommitmentContract

    static func step(_ reads: Contract.Reads, _ writes: inout Contract.Writes) {
        writes.committedTraits = CommittedTraits()
        writes.committedFates = CommittedFates()
        writes.committedFates.commit(committedFates: .balancingTail, for: .backBud)
    }
}

@Test func aTraitCanGrowUntilItIsCommitted() {
    var creature = Creature()
    creature.run(GrowEars.self)
    creature.run(GrowEars.self)
    #expect(creature.traitLevels.traitLevels[.earLength] == 0.5)

    creature.run(CommitEars.self)
    creature.run(GrowEars.self)
    #expect(creature.traitLevels.traitLevels[.earLength] == 0.5)
}

@Test func whatIsCommittedCanNeverBeUndone() {
    var creature = Creature()
    creature.run(GrowEars.self)
    creature.run(CommitEars.self)
    creature.run(ForgetEverything.self)
    #expect(creature.committedTraits.committedTraitLevels[.earLength] == 0.25)
    #expect(creature.committedFates.committedFates[.backBud] == .glidingFins)
}

@Test func committingTwiceSaysSo() {
    var fates = CommittedFates()
    let first = fates.commit(committedFates: .glidingFins, for: .backBud)
    let second = fates.commit(committedFates: .balancingTail, for: .backBud)
    #expect(first)
    #expect(!second)
    #expect(fates.committedFates[.backBud] == .glidingFins)
}

@Test func aCreatureSurvivesBeingSaved() throws {
    var creature = Creature()
    creature.origin.seed = 42
    creature.surroundings.ambientSignals[.coldAir] = 0.5
    creature.run(GrowEars.self)
    creature.run(CommitEars.self)

    let save = try JSONEncoder().encode(creature)
    #expect(try JSONDecoder().decode(Creature.self, from: save) == creature)
    // Keyed by name, so a save can be read by people and doesn't depend on the order of an enum's cases.
    #expect(String(decoding: save, as: UTF8.self).contains(#""BackBud":"GlidingFins""#))
}

@Test func everyNameHasItsDefinition() {
    func check<D: Definition>(_: D.Type) {
        #expect(D.table.count == D.ID.allCases.count)
        for id in D.ID.allCases { #expect(D.table[id]?.id == id) }
    }
    check(ActionDefinition.self)
    check(ConditionDefinition.self)
    check(GeneDefinition.self)
    check(InfluenceDefinition.self)
    check(TraitDefinition.self)
    check(WindowDefinition.self)
}

@Test func definitionsKeepTheirMeaning() {
    let window = TraitID.earLength.definition.developsDuring.definition
    #expect(window.afterClosing == .irreversible)
    #expect(window.closesAtDay == 28)
    #expect(InfluenceID.touchOnTrust.definition.cause == .signal(.gentleTouch))
    #expect(WindowID.lifelong.definition.closesAtDay == nil)
}
