# Mechanics

What the ontology could say about 108 mechanics from genetic evolution games, when this was written (2026-12-31). A subagent running
Gemini judged each one from the schema. The verdicts that matter for the next step were compared with a separate review by GPT-6.3 Astra.
None of this has been simulated.

It was judged before genomes, bodies, eggs and identities were rebuilt, so rows about those, and any that mention fates, are out of date: most
are further along than they say.

These are ideas, not plans. The page isn't generated, so it goes out of date as the ontology changes.

| Status | Meaning |
| --- | --- |
| Supported | Can be written today as data. "Untried" means no sample does it yet |
| Partly | Some of it can. The row says what is missing |
| Addition | Needs new vocabulary, and leaves what exists alone |
| Reshape | Needs a change to the core: identity, genome, body, time, entities or saves |
| Not the ontology's job | A screen, tool, renderer or game mode on top of it |

| Section | Supported | Partly | Addition | Reshape | Not the ontology's job | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1. Genetics, Genomes, and Inheritance | 3 | 3 | 3 | 4 | 2 | **15** |
| 2. Morphology, Anatomy, and Physics | 1 | 4 | 0 | 4 | 3 | **12** |
| 3. Brains, AI, and Behavior | 1 | 9 | 2 | 3 | 0 | **15** |
| 4. Metabolism, Physiology, and Survival | 6 | 2 | 1 | 3 | 0 | **12** |
| 5. Direct Engineering and Lab Tools | 0 | 1 | 2 | 3 | 4 | **10** |
| 6. Ecology, Ecosystems, and Flora | 0 | 1 | 0 | 6 | 0 | **7** |
| 7. Planetary Scale and Environment | 1 | 5 | 1 | 3 | 1 | **11** |
| 8. Time Control and Macro Progression | 0 | 0 | 0 | 3 | 3 | **6** |
| 9. Observation, Data, and Exploration | 0 | 0 | 1 | 0 | 11 | **12** |
| 10. Active Gameplay Loops and Genres | 0 | 1 | 0 | 1 | 6 | **8** |
| **Overall** | **12** | **26** | **10** | **30** | **30** | **108** |

## 1. Genetics, Genomes, and Inheritance (15)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Mendelian alleles | Supported | `Genome.firstAlleles`/`secondAlleles` and `GeneExpression` `HigherWins`/`LowerWins` model dominant/recessive hidden carriers on 0ΓÇô1 alleles. | High |
| Incomplete dominance | Supported | `GeneExpression` `"Blended"` blends a creature's two `Genome` copies between both parents' alleles. | High |
| Blended scalar traits | Supported | Continuous 0ΓÇô1 `GeneDefinition` alleles with `"Blended"`, `mutationChance`, and `mutationSize` drive continuous `TraitDefinition`s. | High |
| Chromosomal bitstrings | Reshape | Replaces `Genome`'s named `GeneDefinition` tables and definition-level `geneExpression` with ordered bitstrings and per-copy dominance markers. | Low |
| Visible gene slots | Not the ontology's job | UI screen; `Genome` and `GeneDefinition` already hold both alleles and expression rules. | Against its rules |
| Genetic linkage | Addition | `Genome` already separates parent-1 and parent-2 haplotypes, so this only needs chromosome/locus fields on `GeneDefinition` and crossover in `Conceiving`. | Medium |
| Genetic drift | Partly | Random diploid copy selection in `Conceiving` produces drift across generations, but there is no autonomous population reproduction or cross-world breeding. | Medium |
| Inbreeding coefficients (COI) | Partly | `Birth.parents` and persistent dead `Creature`s track same-world ancestry, but cross-world pedigrees and a relatedness `Quantity`/`Test` are missing. | Medium |
| Embryonic lethality | Reshape | Requires deletable genes, an egg/embryo stage, and pre-birth/non-ailment death, conflicting with dense `Genome` tables, `Birth` conflating conception and birth, and `DeathRecord.diedOf` requiring an `Ailment`. | Against its rules |
| Evolvable mutation rates | Addition | `mutationChance` and `mutationSize` are static on `GeneDefinition`, so this needs vocabulary letting a gene or stress state scale them in `Conceiving`. | Medium |
| Cell-by-cell blueprint growth | Reshape | Replaces single-entity `Creature`, `Genome`, and fixed `TraitLevels`/`CommittedFates` with cellular constructor agents and DNA scripts. | Low |
| True common ancestry | Reshape | Requires single-parent cell splitting, mutable branching species, and a single founder origin, changing `Parents` and `writeOnce` `CreatureKind`. | Low |
| Automatic hybridization | Partly | `Genome` already mixes genes from any two parents because genes are global, but `Conceive` and `CreatureKind` force one static `SpeciesDefinition` with no hybrid temper/species blending. | High |
| Recipe-based breeding | Addition | Needs breeding-recipe definitions testing parent traits/genes to pick a target `SpeciesDefinition` in `Conceiving`. | Against its rules |
| Fitness validation | Not the ontology's job | Procedural-anatomy spawn validator; the ontology uses fixed `TraitDefinition`/`PrimordiumDefinition` tables that are viable by construction and holds no body topology to check. | Low |

## 2. Morphology, Anatomy, and Physics (12)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Soft-body particle bonding | Not the ontology's job | Physics engine; the ontology stores no particles, spatial coordinates, or material elasticity. | Low |
| Articulated joints | Not the ontology's job | Physics/animation engine; the ontology stores scalar `TraitLevels` and `CommittedFates`, not limb chains or joint rigs. | Low |
| Physics-bound anatomy | Partly | `InfluenceDefinition` lets body traits/fates affect energy upkeep and protection (untried for upkeep), but `travelSeconds`, action durations, `effort`, and derived mass/speed cannot scale with body traits. | High |
| Body segmentation | Reshape | Replaces fixed `TraitLevels`/`CommittedFates` tables with a variable-length repeating body-part hierarchy. | Medium |
| Internal organ ratios | Partly | Genes, traits, and influences can model digestion, strength, and defense separately (untried), but there is no shared zero-sum space budget across traits and no sensory-range model. | Medium |
| Cell specialization roles | Reshape | Replaces single-entity `Creature` anatomy with multicellular cell-role entities. | Low |
| Uniform cell membranes | Reshape | Assumes a cellular body model absent from the ontology (a macroscopic skin-material tradeoff alone would fit `PrimordiumDefinition`). | Low |
| Body cavities | Partly | `FateTest` on `InfluenceDefinition.onlyWhen` can gate growth on a prerequisite fate (untried), but primordia cannot unlock new body-part slots or non-age developmental windows. | Low |
| Endosymbiosis | Reshape | Requires permanently hosting one `Creature` inside another as a functional organelle, breaking `Entity` boundaries and `Location`. | Low |
| Niche-pivoting mutations | Supported | Untried: `GeneDefinition.mutationSize` pushes alleles past founder range, traits/fates mitigate a `PlaceKind`'s hazard emissions via `scaledBy`, and `ActionDefinition.onlyWhen` can gate entry via `of: Place` states. | High |
| Shells and torso armor | Partly | Passive non-directional defense works via `TraitDefinition`/`FateDefinition` + `InfluenceDefinition.scaledBy`, but `Exposure` has no spatial facing or direction. | Medium |
| Global physics toggles | Not the ontology's job | Physics engine and sandbox UI sliders; the ontology neither simulates physics nor supports runtime `WorldRulesDefinition` overrides. | Low |

## 3. Brains, AI, and Behavior (15)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Per-cell neural networks | Reshape | Replaces single-entity `Creature` and the `Impression`/`Drive`/`Temper` decision model with cellular neural networks. | Low |
| Evolving neural topology | Reshape | Replaces flat `Genome` tables and `Deciding` with variable-graph neural genomes. | Low |
| Mutable neural weights | Partly | Continuous mutating `GeneDefinition`s in `ActionDefinition.appeal` or `InfluenceDefinition.scaledBy` can tune pre-wired reflex gains (untried), but there are no neural networks or per-synapse weights. | Low |
| Neuron energy costs | Partly | `InfluenceDefinition` can drain `State_Energy` from a cognitive trait (untried), but there are no neurons and memory capacity (`WorldRulesDefinition.impressionsKept`) is a global constant. | Low |
| Pheromone signaling | Partly | An action can raise a decaying scent `StateDefinition` on a `Place` that `PlaceKind` emits to `Inside` (untried), but `Place` states cannot store *whose* scent it is, `AfterEffect` receivers freeze at completion, and there are no trails. | Low |
| Emergent pack hunting | Reshape | Requires multi-agent group roles beyond single `Doer`/`Other`, action-spawned prey/corpses, and predatory combat killing. | Against its rules |
| Food stockpiling | Addition | Needs `ThingToPlace` in `life:Movement` (`core.ttl:126-128`; creatures currently drop held items on unrelated actions), place item-count tests, and storing behavior. | Medium |
| Grabbing and throwing | Partly | `HeldByAgent` and `ThingToDoer`/`ThingToOther` handle grabbing and handing `Thing`s, but `ThingToPlace`, moving corpses, and throwing physics are missing. | Medium |
| Direct agent training | Partly | Caretaker praise/scold actions plus a delayed `DimensionDefinition` crediting `Action` can roughly reinforce recent actions (untried), but `Impression` cannot pair a caretaker cue/command with a specific action. | High |
| Digging and denning | Partly | A pre-existing `Place` can hold a decaying burrow `StateDefinition` raised by a `Dig` action and emitting `Cover` (untried), but actions cannot create new burrow/den `Thing`s or `Place`s. | Medium |
| Hygiene systems | Partly | A `Place` filth state raised by actions and emitting germs to trigger illness works today (untried), but actions cannot spawn mess `Thing`s, rules cannot count crowding, and dead creatures cannot be eaten. | High |
| Territory fights | Partly | 1-on-1 aggressive `ActionDefinition`s emitting `Stress` work today (untried), but place ownership, packs, and contest resolution are missing. | Low |
| Rare social rituals | Supported | Untried: `ActionDefinition.onlyWhen` can combine stage, trait, fate, seasonal signal, and `Self` expectationsΓÇöwith `declinedWhen` checking `Other`'s reciprocityΓÇöfor 1- or 2-agent rituals. | High |
| Seasonal migration | Partly | Individuals can move via `DoerToPlace` and learn `Place` impressions, but impressions are not season-conditioned, `travelSeconds` has no biome map, and there is no group movement. | Low |
| Emergent shelter building | Addition | Needs action-created `Thing`s/`Place`s and optionally multi-ingredient crafting beyond one `Thing` role. | Medium |

## 4. Metabolism, Physiology, and Survival (12)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Realistic energy digestion | Supported | Untried for efficiency: food `StateDefinition`s scale `Signal_Nourishment` on `Action_Eat` (optionally with `afterSeconds`) and `InfluenceDefinition.scaledBy` scales `State_Energy` gain by a digestive gene/trait. | High |
| Dietary specialization | Supported | Untried beyond taste: distinct food states/signals plus `InfluenceDefinition.scaledBy` on diet genes/traits specialize energy gain and nausea, mirroring `Gene_SweetTooth`. | High |
| Metabolic engineering flowcharts | Reshape | Requires per-creature mutable causal graphs in saves instead of static build-time `InfluenceDefinition`s. | Against its rules |
| Photosynthesis pathways | Supported | Untried: `Cycle_Daylight` -> `PlaceKind` delivers `Signal_Daylight` to creatures, and chained `InfluenceDefinition`s with multi-gene `scaledBy`/`onlyWhen` can push `State_Energy`. | High |
| Air-breathing transitions | Supported | Untried: `PlaceKind` air/water signals, respiratory trait/fate-scaled `State_Breath` influences, and `ActionDefinition.onlyWhen` on `Place` states express transitions (fatal suffocation must obey Game 5's >=24h `rescueHours`, `definitions.ttl:616-620`, and creatures cannot passively deplete a place's air). | High |
| Cold-weather fat storage | Supported | Untried: a lifelong `TraitDefinition` like `Trait_CoatThickness` raised by surplus `State_Energy` and genes can insulate against `Signal_ColdAir` via `scaledBy` and replenish low `State_Energy`. | High |
| External and internal parasitism | Partly | Microscopic parasites work as `IllnessDefinition` + `StateDefinition` draining `State_Energy` and spreading to `Bystanders` (untried), but full-size `Creature`-on-`Creature` latching is missing from `Location`. | Low |
| Parasitic nests | Addition | Needs egg/nest lifecycle, autonomous brood-laying actions, and foster-raising rules. | Low |
| Corpse-borne diseases | Reshape | Dead `Creature`s are skipped by every system and cannot decay or emit signals. | Low |
| Venom and spitting attacks | Supported | Untried: a `FateDefinition`-gated `ActionDefinition` emitting `Signal_Venom` with `afterSeconds` to `Other` can cause poison illness and learned avoidance (no spatial range, and fatal poison must obey Game 5's >=24h `rescueHours`). | Low |
| Sprinting bursts | Partly | A short high-exertion action rapidly draining stamina/energy works today (untried), but movement speed, chase, and escape mechanics are missing. | Medium |
| Egg laying | Reshape | `Birth` conflates conception and birth with no egg entity or stage, and actions cannot spawn new entities. | High |

## 5. Direct Engineering and Lab Tools (10)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Genome and brain editors | Not the ontology's job | Editor tool; `Genome` is `writeOnce` with no edit `Input`, and no neural weights exist. | Against its rules |
| Drag-and-drop creature builders | Not the ontology's job | Visual editor tool; the ontology holds no modular pre-built body assemblies because bodies grow from genes and life. | Against its rules |
| Gene-sequencing minigames | Not the ontology's job | Minigame UI; `Genome` and `InfluenceDefinition` hold gene links, but the ontology lacks a "discovered genes" state and mini-game outcome `Input`s. | Against its rules |
| Gene deletion | Reshape | Requires nullable/mutable `Genome` entries instead of dense `writeOnce` tables plus gene-edit `Input`s. | Against its rules |
| Transgenics | Addition | Needs donor-allele override fields on `Conceive`/`Conceiving` (plus species-scoped gene lists if species differ; editing a living pet would instead reshape `Genome`'s `writeOnce`). | Low |
| Protein engineering | Reshape | Requires a molecular/biochemical simulation layer beneath `GeneDefinition`, `StateDefinition`, and `TraitDefinition`. | Low |
| DNA field sampling | Not the ontology's job | Inspection tool/UI; `Genome`, `TraitLevels`, and `CommittedFates` hold creature data, though no "sampled/discovered" state exists. | Against its rules |
| De-extinction resurrection | Addition | Dead `Creature`s already retain their `Genome`, so adding a clone/reconstruct `Payload` for `Conceiving` leaves core structures intact. | Low |
| Captive nurseries | Partly | Multiple `Place`s exist via `AddPlace`, but there is no place locking/isolation to confine creatures and no autonomous enclosure breeding. | Against its rules |
| Environmental plant mutation | Reshape | `Genome` and `Birth` belong only to `Creature`, not `Thing`/plants, and mutation rates cannot respond to environmental signals. | Low |

## 6. Ecology, Ecosystems, and Flora (7)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Functioning food chains | Reshape | Requires edible prey/corpses, autonomous producer/consumer reproduction, and predatory killing. | Against its rules |
| Corpse carrying | Reshape | Dead `Creature`s are skipped by all systems, cannot participate in actions, and cannot be moved as `Thing`s. | Low |
| Multi-kingdom co-evolution | Reshape | Needs heritable `Genome`s and autonomous reproduction on non-minded flora/fungi entities, not just `Creature`. | Low |
| Aquatic flora adaptation | Reshape | Plants modeled as `Thing`s have no `Genome`, no reproduction, and a `writeOnce` `ThingKind`. | Low |
| Automatic speciation | Reshape | Requires runtime-emergent species or genetic-distance compatibility instead of static `writeOnce` `SpeciesDefinition`s. | Medium |
| Multi-sapient societies | Reshape | Requires tribes, diplomacy, settlements, and civilization entities beyond household pets. | Low |
| Tribal hybridization | Partly | `Genome` already mixes genes of any two parents, but tribes, alliances, and hybrid `SpeciesDefinition`s are missing. | Low |

## 7. Planetary Scale and Environment (11)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Tectonic plates | Reshape | Requires planetary geography, shifting `Place` topology/isolation, and speciation. | Low |
| Core heat and volcanism | Partly | `HappeningDefinition` emitting to `Places` can alter a `Place`'s temperature and gas states via `Wearing` (untried), but terrain, maps, and geothermal crust models are missing. | Low |
| Atmospheric gas composition | Partly | `Place`s can hold gas/climate states and emit gas signals to `Inside` (untried), but `World` has no shared atmosphere, places don't exchange gases, and creatures cannot passively consume/exhale gases into a `Place`. | Low |
| Surface albedo | Partly | Per-`Place` albedo and warmth states driven by `Cycle_Daylight` and `InfluenceDefinition.scaledBy` work in `Wearing` (untried), but planetary surfaces, maps, and `World`-level climate states are missing. | Low |
| Gravity and orbits | Addition | Needs custom orbital periods on `CycleDefinition` (`core.ttl:158-160` limits `Period` to `Day`/`Year`) and gravity settings (plus a physics engine for physical weight). | Low |
| Latitude temperature gradients | Partly | Distinct `PlaceKindDefinition`s can emit different temperatures via `startsWith` states (untried beyond Room/Garden), but `Place`s have no coordinates, latitude, or map. | Low |
| Dynamic weather | Supported | Untried for rain/snow: `HappeningDefinition` emitting to `Places`, forwarded by `PlaceKindDefinition` scaled by `State_Openness`, chills exposed creatures and drives coat growth and hiding. | High |
| Flowing rivers | Reshape | Requires spatial flow/adjacency between `Place`s and environmental forces mutating `Whereabouts` outside agent actions. | Low |
| Seamless aquatic-to-land transitions | Not the ontology's job | 3D world/movement engine; the ontology tracks discrete `Place`s and `travelSeconds`, not 3D coordinates or ocean depth. | Low |
| Permanent aquatic civilizations | Reshape | Requires underwater settlements, buildings, and civilization entities absent from the ontology. | Low |
| Global catastrophes | Partly | Random world-wide severe `HappeningDefinition`s exist (`definitions.ttl:332-360`, untried for catastrophes), but there is no player-trigger `Input` and no instant/unpreventable extinction death. | Against its rules |

## 8. Time Control and Macro Progression (6)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Bidirectional time scrubbing | Not the ontology's job | Timeline UI/replay runner; deterministic `Origin` supports forecasting ahead, but normal saves prune applied `Input`s after `inputsKeptHours` and `Occurrences` after `occurrencesKeptHours`. | Low |
| Generational time skips | Reshape | Requires autonomous reproduction, natural turnover, and macro-timescale stepping, contradicting real-second steps, manual `Conceive`, and `WarningSeen`-gated death. | Against its rules |
| Multi-stage scaling | Reshape | Requires multiple incompatible simulation scales and civilization/space eras beyond individual `LifeStageDefinition`s. | Low |
| Micro-to-macro bridges | Reshape | Requires particle automata scaling into 3D survival worlds, replacing the entity and spatial model. | Low |
| Headless batch runs | Not the ontology's job | CLI runner tool; deterministic `Origin`, `Input`s, and `Story` files already hold everything needed with zero rendering coupling. | High |
| Sandbox-to-arena competition | Not the ontology's job | External arena mode; the ontology holds `Genome`/`TraitLevels`/`CommittedFates`, but lacks cross-world pet export/ids, contest resolution, and a result-reporting `Input`. | Medium |

## 9. Observation, Data, and Exploration (12)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Photographic phylogenetic trees | Not the ontology's job | Visualization UI; `Birth.parents` and persistent dead `Creature`s hold same-world pedigrees and traits to redraw, but cross-world ancestor records and photo snapshots are missing. | High |
| Real-time cladograms | Not the ontology's job | Visualization UI; `Birth.parents` holds same-world ancestry, but speciation events and cross-world lineages are missing. | Medium |
| Lineage trees | Not the ontology's job | Pedigree UI; `Birth.parents` and persistent dead `Creature`s hold exact same-world pedigrees, but cross-world parent/ancestor references are missing. | High |
| Satellite distribution maps | Not the ontology's job | Map UI; the ontology holds discrete `Place`s, not geographic coordinates or global species distributions. | Low |
| Web-of-life diversity charts | Not the ontology's job | Analytics UI; `Genome` holds local world alleles to compute variety, though no cross-world gene pool exists. | Against its rules |
| First-person world walking | Not the ontology's job | 3D camera/exploration mode; the ontology holds discrete `Place`s and activities, not 3D terrain or coordinates. | Low |
| Cross-player safari tours | Not the ontology's job | Multiplayer viewing mode; saved `World` components hold a world's state to render, though cross-world identity and unknown-definition resilience are missing. | Medium |
| Detective-style tracking | Not the ontology's job | Exploration/UI loop; `Occurrences` holds recent actions/places for `occurrencesKeptHours`, but spatial tracks and persistent clue entities are missing. | Low |
| Institutional funding and grants | Addition | Needs currency, documentation-reward, and gear-unlock components/inputs on `World`/`Caretaker`. | Low |
| In-game genetics wikis | Not the ontology's job | Reference UI; definitions and `playerSees` hold descriptions, but no per-world "discovered" tracking exists. | Against its rules |
| Shareable export cards | Not the ontology's job | Export/sharing UI; `Creature` components hold the pet's data, but globally unique ids and portable guest/card records with unknown-definition preservation are missing. | High |
| AI-agent scripting | Not the ontology's job | External MCP/server tooling; the JSON-LD schema, components, and `Input` payloads already provide everything needed. | Low |

## 10. Active Gameplay Loops and Genres (8)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Tactical roguelike combat | Not the ontology's job | External turn-based game mode; the ontology holds genes/traits/fates, but lacks combat stats, contest rules, and an `Input` to report run outcomes back. | Low |
| Counter-evolving dungeon ecologies | Reshape | Requires autonomous enemy populations, combat-fitness selection, and dungeon structures absent from the ontology. | Low |
| Active mount breeding | Not the ontology's job | Active racing/adventure mini-game mode; the ontology holds grown traits/fates, but lacks derived speed/performance values and an `Input` to feed mini-game outcomes back. | Medium |
| Cozy color-morph collecting | Partly | Heritable genes/traits/fates exist (untried for colors), but `check_nature_and_nurture` blocks purely genetic `Body` traits/fates, drawing channels are omitted, and egg/breeding mechanics aren't modeled yet. | High |
| De-extinction park management | Not the ontology's job | Park-management game mode; the ontology lacks resurrection `Input`s, isolated enclosures, and ecosystem/visitor simulation. | Low |
| Remote rover intervention | Not the ontology's job | Control/narrative framing; `Caretaker` + `Act` inputs already allow selectively feeding individuals, though no autonomous breeding/selection loop exists to steer. | Low |
| Challenge modes with leaderboards | Not the ontology's job | Scenario/ranking mode; deterministic `Origin` and `Story` definitions already hold what fixed benchmarks need, though no external leaderboard state exists. | Low |
| Alternate-history Earth scenarios | Not the ontology's job | Macro-evolution scenario mode; the ontology lacks planetary geography, speciation, autonomous ecosystems, and macro-timescale stepping. | Low |
