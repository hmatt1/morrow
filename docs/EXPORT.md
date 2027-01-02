# The export

`uv run morrow-ontology export <file>` writes one JSON file with all a simulation or an app needs to know of the ontology: every definition
of `ontology/data` and `ontology/samples`, every system, the units and the version of the rules. Stories aren't in it. This page is written
by the build.

It is for reading by code that knows no state, action or country by name. A new illness is a new line in the file and no new line of code.

## What it promises

- **The same ontology gives the same bytes.** In which order a list was written means nothing. Here each has the one order there is: that of
  its items as they stand here, as text, letter by letter. Definitions are in the order of their `id`, and systems in that of `order`.
- **Go through a list in this order** wherever one is needed: to multiply, to add up, to draw, and to give ids. Another order is another
  life (section 6 of [SIMULATION.md](SIMULATION.md)).
- **Every field is always there.** What was left out has its default, a list that has nothing is `[]`, and anything else is `null`. A type
  that ends in `?` below is the only kind that can be `null`.
- **Ids are as they are written:** `life:State_Energy`. Whatever an `ID` names is in the file too, and has its `id`.
- **What the build works out is in it.** `IllnessDefinition.withheld`: what nobody can begin with somebody, or near them, once
  its player has seen that they have it. `GrowthChannelDefinition.goesRound`: whether 1 is 0 again. Neither stands in any definition.
- **A line is whole.** `LineDefinition.foundsWith` has each block its founders carry, also those it takes from its species.
- **The module for groups isn't in it,** so the file is the same with and without `population`.
- It is only written when the build finds nothing wrong.

## What is in it

| Key | Holds |
| --- | --- |
| `form` | Int: the form of the file, 1 by now. Whoever reads it refuses any other |
| `rulesVersion` | Int: what a world keeps as its `rulesVersion`. By hand, in `ontology/version.txt` |
| `fingerprint` | String: the same for the same contents, and another one for any others |
| `units` | A list of `Unit`: what a number can be |
| `entities` | A list of `Entity`: what a world is made of, and which of `Agent` and `Someone` each is |
| `components` | A list of `Component`: what is saved of each. `setsAside`: nothing runs any more for whoever has one |
| `records` | A list of `Record`: what stands in the fields of components, inputs and messages |
| `systems` | A list of `System`, in the order they run in |
| `definitions` | An object with a list for each class below, by its name. A class nothing is of has an empty one |

How long a minute, an hour and a day last is in `TimescaleDefinition`, as `lastsSeconds`. A strength is for one of these.

## Reading it in Swift

Each class below is a `struct` with just these fields, and each choice an `enum` of strings. `ID` is a `String` of its own type. Where a
field holds one of several classes, each of them has a `kind` with the name of its class beside its fields:

```swift
enum Test: Decodable {
    case anyOfTest(AnyOfTest)
    // ... one for each class below that is a Test

    private enum Key: String, CodingKey { case kind }

    init(from decoder: Decoder) throws {
        switch try decoder.container(keyedBy: Key.self).decode(String.self, forKey: .kind) {
        case "AnyOfTest": self = .anyOfTest(try AnyOfTest(from: decoder))
        // ...
        case let other: throw UnknownKind(name: other)
        }
    }
}
```

- `Factor` is one of `ExpectationFactor`, `HowWellFactor`, `NewnessFactor`, `QuantityFactor`
- `Occasion` is one of `Anniversary`, `DateOfYear`
- `PartTest` is one of `DirectionTest`, `ItselfTest`, `MeasureTest`, `RegionTest`
- `Reckoning` is one of `Age`, `BetweenTwo`, `BodyMeasure`, `GroupSize`, `HeadCount`, `Ratio`, `ShareGot`
- `SimpleTest` is one of `CircumstanceTest`, `ExpectationTest`, `LastDaysTest`, `QuantityTest`, `StageTest`
- `Test` is one of `AnyOfTest`, `CircumstanceTest`, `ExpectationTest`, `LastDaysTest`, `NoneOfTest`, `QuantityTest`, `StageTest`

## The classes

In brackets: the unit of a number, or what an `ID` names. What each means is in [REFERENCE.md](REFERENCE.md).

- **Unit**: `id` ID, `highest` Double?, `lowest` Double?, `notZero` Bool, `summary` String
- **Entity**: `id` ID, `isA` [String], `summary` String
- **Component**: `fields` [Kept], `id` ID, `ownedBy` [ID] (Entity), `setsAside` Bool, `summary` String, `writeOnce` Bool
- **Record**: `fields` [Kept], `id` ID, `summary` String
- **Kept**, a field of one of these: `holds` String (number, text, flag, choice, reference or nested), `identifiedBy` [String], `kept` Bound?, `keyedBy` String?, `many` Bool, `name` String, `of` String, `required` Bool
- **Bound**, how a list is kept from growing: `forgetsLowest` [String], `how` String, `limit` String? (the field of `WorldRulesDefinition` with the number), `neverForgets` String? (one of what an entity `isA`)

### Systems

- **System**: `id` ID, `bringsWhole` [ID] (Class), `during` LifePhase, `order` Int (Count), `phase` Phase, `reads` [ID] (Class), `readsAtStart` [ID] (Class), `runsFor` [ID] (Class), `sees` [ID] (Class), `sourcePath` String, `sparesPets` Bool, `summary` String, `systemStatus` SystemStatus, `usesChance` Bool, `writes` [ID] (Class)

### Definitions

- **ActionDefinition**: `id` ID, `answeredWithinSeconds` Int? (Seconds), `answers` ID? (ActionDefinition), `appeal` [Pull], `bond` BondTurn?, `breedsCustoms` Bool, `byHand` HandMove?, `contest` Contest?, `declinedWhen` [Test], `dullsNoticing` Double (Level), `durationScaledBy` [Factor], `during` LifePhase, `effort` Double (Weight), `effortScaledBy` [Factor], `emergency` Bool, `emits` [Emission], `endsWhen` [Test], `exclusive` Bool, `fromAfar` Bool, `hopes` [Hope], `involves` [RoleBesidesDoer], `keptFor` String?, `leavesHome` Bool, `leavesOpen` Double? (Level), `longestSeconds` Int (Seconds), `makes` [Making], `moves` Move?, `needsAffordance` [ID] (AffordanceDefinition), `notWithin` Int? (Count), `occupiesOther` Bool, `onlyWhen` [Test], `otherIs` [OtherKind], `paysOffWithinSeconds` Int? (Seconds), `performedBy` Performer, `placeNeedsAffordance` [ID] (AffordanceDefinition), `shortestSeconds` Int (Seconds), `staysInside` Bool, `summary` String, `toolNeedsAffordance` [ID] (AffordanceDefinition)
- **AffordanceDefinition**: `id` ID, `keptFor` String?, `summary` String
- **AllocationDefinition**: `id` ID, `furtherShare` Double? (Level), `keptFor` String?, `rulesOut` [ID] (CircumstanceDefinition), `sharedAmong` ID? (ReadingDefinition), `summary` String, `uses` [GrowthUse]
- **BlockDefinition**: `id` ID, `keptFor` String?, `knownSince` Int (Count), `scaffoldExpression` ScaffoldExpression?, `summary` String
- **CircumstanceDefinition**: `id` ID, `beyondFounders` Bool, `keptFor` String?, `onlyWhen` [Test], `summary` String
- **CoreDefinition**: `id` ID, `coreRegions` [CoreRegion], `keptFor` String?, `summary` String
- **CycleDefinition**: `id` ID, `everyHours` Double? (Hours), `keptFor` String?, `peaksAt` Double (Level), `period` Period?, `signal` ID (SignalDefinition), `summary` String
- **DimensionDefinition**: `id` ID, `credits` [Credited], `delay` Delay?, `evidenceForHalf` Double (Evidence), `fadesHalfLifeDays` Double (Days), `goodWhen` RiseOrFall, `imprintsDuring` ID? (WindowDefinition), `keptFor` String?, `kindShare` Double (Level), `lastingShare` Double (Level), `learnsFrom` ID (StateDefinition), `scaledBy` [Factor], `summary` String, `watchingScaledBy` [Factor], `watchingShare` Double (Level)
- **DirectionDefinition**: `id` ID, `developsDuring` ID (WindowDefinition), `favors` [ID] (GrowthChannelDefinition), `keptFor` String?, `knownSince` Int (Count), `leaningCounts` Double (Evidence), `summary` String
- **DriveDefinition**: `id` ID, `during` LifePhase, `keptFor` String?, `scaledBy` [Factor], `seeks` ID (DimensionDefinition), `summary` String
- **ExpressionDefinition**: `id` ID, `gesture` Gesture, `inverted` Bool, `keptFor` String?, `region` ID? (RegionDefinition), `shows` ID (Showable), `summary` String, `where` [PartTest]
- **GeneDefinition**: `id` ID, `combining` Combining, `geneExpression` GeneExpression, `keptFor` String?, `knownSince` Int (Count), `summary` String, `unmatched` Unmatched
- **GrowthChannelDefinition**: `id` ID, `developsDuring` ID (WindowDefinition), `goesRound` Bool, `halfLifeHours` Double (Hours), `joinsAt` Double? (Level), `keptFor` String?, `knownSince` Int (Count), `primitive` Primitive, `startingLevel` Double (Level), `summary` String
- **HappeningDefinition**: `id` ID, `breedsCustoms` Bool, `chancePerHour` Double? (Probability), `comesOn` Occasion?, `emits` [Emission], `keptFor` String?, `longestSeconds` Int (Seconds), `makes` [Making], `onlyWhen` [Test], `reaches` Reach, `shortestSeconds` Int (Seconds), `summary` String
- **HomeKindDefinition**: `id` ID, `callsUp` ID? (ActionDefinition), `callsUpWord` String?, `eggLiesIn` ID? (PlaceKindDefinition), `emits` [Emission], `keptFor` String?, `mostInWorld` Int (Count), `opensPassages` [OpeningPassage], `opensWith` [ID] (PlaceKindDefinition), `policy` ID (HomePolicyDefinition), `summary` String
- **HomePolicyDefinition**: `id` ID, `admitWhen` [Test], `keptFor` String?, `summary` String
- **IllnessDefinition**: `id` ID, `clearsWhen` [Test], `during` LifePhase, `emits` [Emission], `fatalAfterHours` Double? (Hours), `keptFor` String?, `relievedBy` [ID] (ActionDefinition), `rescueHours` Double? (Hours), `setsInWhen` [Test], `summary` String, `warningSign` [ID] (WarningSignDefinition), `withheld` [ID] (ActionDefinition)
- **InfluenceDefinition**: `id` ID, `cause` ID (Quantity), `during` LifePhase, `effect` ID (Changeable), `keptFor` String?, `onlyWhen` [Test], `reinforcesBecause` String?, `responseCurve` Curve, `scaledBy` [Factor], `strength` Double (Strength), `strengthPer` ID (TimescaleDefinition), `summary` String, `where` [PartTest]
- **LifeStageDefinition**: `id` ID, `countsFrom` AgeStart, `endsAtDay` Double? (Days), `keptFor` String?, `startsAtDay` Double (Days), `summary` String
- **LineDefinition**: `id` ID, `foundIn` ID (HomeKindDefinition), `foundsWith` [FoundingBlock], `keptFor` String?, `ofSpecies` ID (SpeciesDefinition), `summary` String
- **MutationDefinition**: `id` ID, `appliesTo` Material, `does` MutationKind, `keptFor` String?, `mutationChance` Double (Probability), `mutationSize` Double? (Level), `onlyTo` [ID] (Heritable), `scaledBy` [Factor], `summary` String
- **OldAgeDefinition**: `id` ID, `comesTo` [ID] (SpeciesDefinition), `fullLifeDays` Double (Days), `goodbyeDays` Double (Days), `keptFor` String?, `longerBy` [MoreLife], `nearDays` Double (Days), `onlyWhen` [Test], `summary` String, `warningSign` [ID] (WarningSignDefinition)
- **PairingDefinition**: `id` ID, `alsoWhen` [Test], `keptFor` String?, `liking` ExpectationTest?, `meetIn` [Meeting], `notWithin` Int? (Count), `offspring` OffspringKind, `play` [ID] (ActionDefinition), `summary` String
- **PassageKindDefinition**: `id` ID, `keptFor` String?, `onlyWhen` [Test], `startsOpen` Double (Level), `summary` String, `travelSeconds` Int (Seconds)
- **PlaceKindDefinition**: `id` ID, `emits` [Emission], `keptFor` String?, `offersAffordance` [ID] (AffordanceDefinition), `startsWith` [StartingState], `summary` String
- **ReadingDefinition**: `id` ID, `fullAt` Double (Amount), `keptFor` String?, `reckonedFrom` Reckoning, `scaledBy` [Factor], `summary` String
- **RegionDefinition**: `id` ID, `keptFor` String?, `knownSince` Int (Count), `summary` String
- **SignalDefinition**: `id` ID, `keptFor` String?, `makesUpForHours` Double? (Hours), `summary` String
- **SpeciesDefinition**: `id` ID, `bodyLimits` BodyLimits?, `core` ID? (CoreDefinition), `foundAtDay` Double (Days), `foundsWith` [FoundingBlock], `hatchesWhen` [Test], `keptFor` String?, `knownSince` Int (Count), `startsWith` [StartingState], `summary` String, `temper` ID? (TemperDefinition), `travelScaledBy` [Factor]
- **StateDefinition**: `id` ID, `describes` Described, `during` LifePhase, `halfLifeHours` Double? (Hours), `keptFor` String?, `onlyIfNamed` Bool, `playerSees` String?, `restingLevel` Double? (Level), `startingLevel` Double (Level), `summary` String, `visible` Bool
- **TemperDefinition**: `id` ID, `boredom` Pull, `boredomHalfLifeHours` Double (Hours), `boredomStep` Double (Level), `caution` Pull, `comingLastsSeconds` Int (Seconds), `contentForHours` Double (Hours), `curiosity` Pull, `custom` Pull, `customStep` Double (Level), `customWithinSeconds` Int (Seconds), `halfKnownAfterHours` Double (Hours), `keptFor` String?, `kindsKnownShare` Double (Level), `newAgainHalfLifeDays` Double (Days), `noise` Pull, `summary` String, `visitHalfLifeDays` Double (Days), `visitStep` Double (Level), `walkingOnLastsSeconds` Int (Seconds), `watchedKnownShare` Double (Level)
- **ThingKindDefinition**: `id` ID, `emits` [Emission], `goneWhen` [Test], `keptFor` String?, `letsThroughScaledBy` [Factor], `offersAffordance` [ID] (AffordanceDefinition), `startsWith` [StartingState], `summary` String
- **TimescaleDefinition**: `id` ID, `keptFor` String?, `lastsSeconds` Int (Seconds), `summary` String
- **TraitDefinition**: `id` ID, `aspect` Aspect, `developsDuring` ID (WindowDefinition), `halfLifeHours` Double? (Hours), `keptFor` String?, `playerSees` String?, `playerSeesHigh` String?, `playerSeesLow` String?, `restingLevel` Double? (Level), `startingLevel` Double (Level), `summary` String
- **WarningSignDefinition**: `id` ID, `keptFor` String?, `playerHint` String, `playerSees` String?, `summary` String
- **WindowDefinition**: `id` ID, `afterClosing` AfterClosing, `closesAtDay` Double? (Days), `countsFrom` AgeStart, `keptFor` String?, `opensAtDay` Double (Days), `plasticityAfterClosing` Double? (Level), `plasticityCurve` PlasticityCurve, `summary` String
- **WorldRulesDefinition**: `id` ID, `acquaintancesKept` Int (Count), `bondsKeptDays` Double (Days), `experiencesKeptHours` Double (Hours), `firstExperiencesKept` Int (Count), `happeningChanceEverySeconds` Int (Seconds), `impressionsKept` Int (Count), `inputsKeptHours` Double (Hours), `intentSettlesAfterSeconds` Int (Seconds), `keptFor` String?, `longestStepSeconds` Int (Seconds), `longestTrustedAbsence` Double (Hours), `occurrencesKeptHours` Double (Hours), `partnersAtOnce` Int (Count), `retryAfterSeconds` Int (Seconds), `sharedExperiencesKept` Int (Count), `sightingsKept` Int (Count), `summary` String, `travelSeconds` Int (Seconds)

### Parts

- **Age**: `ageSince` AgeStart
- **Anniversary**: `dayOf` DayOf, `everyMonths` Int (Count)
- **AnyOfTest**: `anyOf` [SimpleTest]
- **BetweenTwo**: `caredFor` ID? (DimensionDefinition), `easesHalfLifeDays` Double? (Days), `tie` Tie
- **BodyLimits**: `additionsPerPassing` Int (Count), `deepestBranching` Int (Count), `mostOccurrences` Int (Count), `mostParts` Int (Count)
- **BodyMeasure**: `gathers` Gathering, `multiplies` [ID] (GrowthChannelDefinition), `where` [PartTest]
- **CircumstanceTest**: `circumstance` ID (CircumstanceDefinition)
- **Contest**: `luck` Double (Level), `mostRivals` Int (Count), `scaledBy` [Factor]
- **CoreRegion**: `along` Double (Level), `around` Double (Turn), `leaning` Double (Level), `region` ID (RegionDefinition), `takesParts` Bool, `turned` Double (Turn)
- **DateOfYear**: `onDate` String
- **Delay**: `creditHalfLifeHours` Double (Hours), `hours` Double (Hours), `inVain` Double (Evidence), `scaledBy` [Factor], `signal` ID? (SignalDefinition), `uneventful` Double (Evidence)
- **DirectionTest**: `wentToward` ID (DirectionDefinition)
- **Emission**: `afterSeconds` Int? (Seconds), `level` Double (Level), `onlyWhen` [Test], `scaledBy` [Factor], `signal` ID (SignalDefinition), `to` Audience
- **ExpectationFactor**: `about` Role, `curve` Curve, `expects` ID (DimensionDefinition), `firsthand` Bool, `inverted` Bool, `side` Side
- **ExpectationTest**: `about` Role, `atLeast` Double? (Expectation), `below` Double? (Expectation), `expects` ID (DimensionDefinition), `firsthand` Bool
- **FoundingAllele**: `address` String, `founderMean` Double (Level), `founderSpread` Double (Level), `gene` ID (GeneDefinition)
- **FoundingBlock**: `block` ID (BlockDefinition), `foundsAlleles` [FoundingAllele], `foundsSprouts` [FoundingSprout]
- **FoundingLevel**: `founderMean` Double (Level), `founderSpread` Double (Level), `quality` ID (PartQuality), `startingLevel` Double? (Level)
- **FoundingSprout**: `address` String, `along` Double? (Level), `around` Double? (Turn), `foundsLevels` [FoundingLevel], `leaning` Double (Level), `mirrored` Bool, `onRegion` ID? (RegionDefinition), `onSprout` String?, `rolled` Double (Turn), `turned` Double (Turn)
- **GrowthUse**: `channel` ID (GrowthChannelDefinition), `takes` Double (Amount)
- **HeadCount**: `includes` [Counted], `needsAffordance` [ID] (AffordanceDefinition), `within` Surroundings
- **Hope**: `from` [RoleBesidesDoer], `seeks` ID (DimensionDefinition)
- **HowWellFactor**: `curve` Curve, `howWellOr` Double (Level), `inverted` Bool
- **ItselfTest**: `bodyItself` Bool
- **LastDaysTest**: `nearItsEnd` Bool
- **Making**: `at` Moment, `goesTo` Destination, `howMany` Int (Count), `madeKind` ID (ThingKindDefinition), `usesUp` [RoleBesidesDoer]
- **MeasureTest**: `atLeast` Double? (Expectation), `below` Double? (Expectation), `channel` ID (GrowthChannelDefinition)
- **MoreLife**: `moreDays` Double (Days), `scaledBy` [Factor]
- **Move**: `at` Moment, `what` Movement
- **NewnessFactor**: `curve` Curve, `inverted` Bool, `newness` Role
- **NoneOfTest**: `noneOf` [SimpleTest]
- **OpeningPassage**: `oneEnd` ID (PlaceKindDefinition), `otherEnd` ID (PlaceKindDefinition), `passageKind` ID (PassageKindDefinition)
- **Pull**: `scaledBy` [Factor], `weight` Double (Weight)
- **QuantityFactor**: `about` Role?, `curve` Curve, `inverted` Bool, `of` RoleOrSelf, `quantity` ID (Quantity)
- **QuantityTest**: `about` Role?, `atLeast` Double? (Expectation), `atMost` Int? (Count), `below` Double? (Expectation), `of` RoleOrSelf, `quantity` ID (Quantity)
- **Ratio**: `over` ID (Quantity), `portion` ID (Quantity), `whenNone` Double (Amount)
- **RegionTest**: `growsFrom` ID (RegionDefinition)
- **StageTest**: `duringStage` ID (LifeStageDefinition)
- **StartingState**: `level` Double (Level), `state` ID (StateDefinition)

### Choices

- **AfterClosing**: `Flexible`, `Irreversible`, `Resistant`
- **AgeStart**: `Beginning`, `Hatching`
- **Aspect**: `Body`, `Character`
- **Audience**: `Around`, `Best`, `Bystanders`, `Doer`, `Everyone`, `Holder`, `Inside`, `Next`, `Other`, `Place`, `Places`, `Rest`, `Thing`, `Things`, `Tool`
- **BondTurn**: `Begins`, `Ends`
- **Combining**: `Added`, `Highest`
- **Counted**: `Eggs`, `Guests`, `Hatched`, `Places`, `Reserved`, `Things`
- **Credited**: `Action`, `Answer`, `Doer`, `Other`, `Partner`, `Place`, `Thing`, `Tool`
- **Curve**: `Centered`, `Linear`, `Saturating`, `Steep`
- **DayOf**: `Hatched`, `Lost`, `Met`
- **Described**: `Creature`, `Place`, `Thing`
- **Destination**: `Doer`, `Place`
- **Gathering**: `Count`, `Largest`, `Longest`, `Sum`
- **GeneExpression**: `Blended`, `HigherWins`, `LowerWins`
- **Gesture**: `Curl`, `Droop`, `Fade`, `Flatten`, `Quicken`, `Raise`, `Sway`, `Tremble`
- **HandMove**: `LaysDown`, `TakesAway`
- **LifePhase**: `Both`, `Egg`, `Hatched`
- **Material**: `Alleles`, `Sprouts`
- **Meeting**: `Home`, `Visit`
- **Moment**: `Completion`, `Start`
- **Movement**: `DoerIntoThing`, `DoerToOther`, `DoerToPlace`, `ThingIntoTool`, `ThingToDoer`, `ThingToOther`, `ThingToPlace`
- **MutationKind**: `Copy`, `Extend`, `Graft`, `Lose`, `Move`, `Shift`
- **OffspringKind**: `Siblings`, `Twins`
- **OtherKind**: `Caretaker`, `Egg`, `Guest`, `Hatched`
- **Performer**: `Caretaker`, `Creature`
- **Period**: `Day`, `Year`
- **Phase**: `Boundary`, `Step`
- **PlasticityCurve**: `Constant`, `Falling`, `Peaked`
- **Primitive**: `Bend`, `Clearness`, `Cover`, `Flatness`, `Glow`, `Hardness`, `Head`, `Hue`, `Joining`, `Length`, `Lightness`, `MarkHue`, `Marking`, `Neck`, `Opening`, `Pattern`, `Pupil`, `Seeing`, `White`, `Width`
- **Reach**: `Place`, `World`
- **RiseOrFall**: `Falls`, `Rises`
- **Role**: `Doer`, `Other`, `Partner`, `Place`, `Thing`, `Tool`
- **RoleBesidesDoer**: `Other`, `Place`, `Thing`, `Tool`
- **RoleOrSelf**: `Doer`, `Other`, `Place`, `Self`, `Thing`, `Tool`
- **ScaffoldExpression**: `Blended`, `Fuller`, `Sparer`
- **Side**: `Bad`, `Good`
- **Surroundings**: `Home`, `Place`, `Thing`
- **SystemStatus**: `Active`, `Planned`
- **Tie**: `Apart`, `Awaited`, `Known`, `Partners`, `WalkedOn`
- **Unmatched**: `AgainstNothing`, `Alone`
