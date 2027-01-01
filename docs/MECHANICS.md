# Mechanics

How far the ontology can describe 108 mechanics from genetic evolution games. A subagent running Gemini judged each one from the schema, and again
once genomes, bodies, eggs, homes, trade-offs and groups were built (2026-12-31). The rows that tricks, partners, contests and the color of
a body change were brought up to date after that, once more after two reviews, with the game's own numbers, and with legs, marks and rain. None of this has been simulated.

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
| 1. Genetics, Genomes, and Inheritance | 5 | 4 | 1 | 3 | 2 | **15** |
| 2. Morphology, Anatomy, and Physics | 3 | 3 | 0 | 3 | 3 | **12** |
| 3. Brains, AI, and Behavior | 7 | 6 | 0 | 2 | 0 | **15** |
| 4. Metabolism, Physiology, and Survival | 6 | 4 | 0 | 2 | 0 | **12** |
| 5. Direct Engineering and Lab Tools | 1 | 1 | 3 | 1 | 4 | **10** |
| 6. Ecology, Ecosystems, and Flora | 3 | 2 | 0 | 2 | 0 | **7** |
| 7. Planetary Scale and Environment | 1 | 5 | 1 | 3 | 1 | **11** |
| 8. Time Control and Macro Progression | 1 | 0 | 0 | 2 | 3 | **6** |
| 9. Observation, Data, and Exploration | 0 | 0 | 1 | 0 | 11 | **12** |
| 10. Active Gameplay Loops and Genres | 1 | 1 | 0 | 0 | 6 | **8** |
| **Overall** | **28** | **26** | **6** | **18** | **30** | **108** |

## 1. Genetics, Genomes, and Inheritance (15)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Mendelian alleles | Supported | Two sets of blocks, one from each parent. `GeneExpression` "HigherWins" and "LowerWins" with `unmatched` make dominant and recessive alleles, and hidden carriers. | High |
| Incomplete dominance | Supported | `GeneExpression` "Blended". | High |
| Blended scalar traits | Supported | Levels from 0 to 1, blended, and moved by a `Shift` mutation. | High |
| Chromosomal bitstrings | Reshape | Would replace blocks of named genes by ordered bits with a marker of dominance on each. | Low |
| Visible gene slots | Not the ontology's job | UI screen; `Genome` and `GeneDefinition` already hold both alleles and expression rules. | Against its rules |
| Genetic linkage | Supported | What shares a `BlockDefinition` is passed on whole, so it travels together. The story of the same genes in two herds is told with it. | Medium |
| Genetic drift | Supported | Whole genomes in `Cohort`s, `WayOfLifeDefinition.breeds` and `Skip` give drift over many generations of a group, and friends' pets bring in genes from elsewhere. | Medium |
| Inbreeding coefficients (COI) | Partly | `Lineage` goes back through every world and `notWithin` rules out close kin. A reading of how closely two are related, for a push or a peril, is missing. | Medium |
| Embryonic lethality | Partly | A set can lack a gene or a sprout, eggs are creatures of their own, and lives of a group can die of a peril as eggs. A pet's egg never dies (Game 10), and nothing yet ends a followed one. | Against its rules |
| Evolvable mutation rates | Partly | `MutationDefinition.scaledBy` reads the parent's genes, as `Gene_Mutability` does. Stress can't change it, on purpose, and `mutationSize` is the same for all. | Medium |
| Cell-by-cell blueprint growth | Reshape | Would replace a creature with parts by cells that build one. | Low |
| True common ancestry | Reshape | Would need one founder for all, splitting instead of parents, and species that branch. | Low |
| Automatic hybridization | Partly | Any two species can have young, by the blocks they carry, and the shape of its body itself is between theirs. The young one is of one parent's species, with the regions and the temper of that. | High |
| Recipe-based breeding | Addition | Would need recipes that turn two parents into a given species. | Against its rules |
| Fitness validation | Not the ontology's job | A check on bodies that are built by hand. Here limits keep every body one that can live. | Low |

## 2. Morphology, Anatomy, and Physics (12)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Soft-body particle bonding | Not the ontology's job | Physics engine; the ontology stores no particles, spatial coordinates, or material elasticity. | Low |
| Articulated joints | Not the ontology's job | Physics and animation. The ontology says which part sits where on what, how it is turned and how far it has grown. | Low |
| Physics-bound anatomy | Supported | Readings of a body, such as lift for its size or how far its legs reach, scale `travelScaledBy`, `effortScaledBy` and `durationScaledBy`, and push what upkeep costs. | High |
| Body segmentation | Supported | Parts grow on parts, by a `Copy`, `Extend` or `Graft` mutation, as far as `BodyLimits` go. A graft puts what grows in one place beside or on what grows in another. `Gathering` "Longest" measures a chain of them. | Medium |
| Internal organ ratios | Partly | An `AllocationDefinition` makes several channels share one opportunity, over the whole body, with some more of it for each further part. Organs without a part of their own, and how far a creature senses, are missing. | Medium |
| Cell specialization roles | Reshape | Replaces single-entity `Creature` anatomy with multicellular cell-role entities. | Low |
| Uniform cell membranes | Reshape | Assumes a cellular body model absent from the ontology (a macroscopic skin-material tradeoff alone would fit an `AllocationDefinition`). | Low |
| Body cavities | Partly | Growth can depend on what other parts have become (`where`, `onlyWhen`). That one part opens room for another inside it is missing. | Low |
| Endosymbiosis | Reshape | Requires permanently hosting one `Creature` inside another as a functional organelle, breaking `Entity` boundaries and `Location`. | Low |
| Niche-pivoting mutations | Supported | Mutations take families past what founders had, readings of bodies protect from what a place gives off, and `onlyWhen` can open an action to who has them. The wing is a sample of it. | High |
| Shells and torso armor | Partly | Parts can protect by a reading that scales a push. An exposure has no direction, so front and back are the same. | Medium |
| Global physics toggles | Not the ontology's job | Physics engine and sandbox UI sliders; the ontology neither simulates physics nor supports runtime `WorldRulesDefinition` overrides. | Low |

## 3. Brains, AI, and Behavior (15)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Per-cell neural networks | Reshape | Replaces single-entity `Creature` and the `Impression`/`Drive`/`Temper` decision model with cellular neural networks. | Low |
| Evolving neural topology | Reshape | Would replace drives, tempers and impressions by inherited networks. | Low |
| Mutable neural weights | Partly | Continuous mutating `GeneDefinition`s in `ActionDefinition.appeal` or `InfluenceDefinition.scaledBy` can tune pre-wired reflex gains (untried), but there are no neural networks or per-synapse weights. | Low |
| Neuron energy costs | Partly | `InfluenceDefinition` can drain `State_Energy` from a cognitive trait (untried), but there are no neurons and memory capacity (`WorldRulesDefinition.impressionsKept`) is a global constant. | Low |
| Pheromone signaling | Partly | An action can raise a decaying scent `StateDefinition` on a `Place` that `PlaceKind` emits to `Inside` (untried), but `Place` states cannot store *whose* scent it is, `AfterEffect` receivers freeze at completion, and there are no trails. | Low |
| Emergent pack hunting | Partly | `Feeding.reachScaledBy` can ask how large the hunter's group is, so packs can pay. Several who act together on one, each in a role, and carcasses are missing. | Against its rules |
| Food stockpiling | Supported | `ThingIntoTool` and `ThingToPlace` put things away, and a `HeadCount` of what a box holds says when there is enough. | Medium |
| Grabbing and throwing | Partly | Things are held, handed over, put down and put into others. Throwing, and moving somebody who died, are missing. | Medium |
| Direct agent training | Supported | What a caretaker does can be a sign, and what a pet does within `answeredWithinSeconds` answers it. A dimension that credits the `Answer` learns which sign asks for what, of one person or of anybody, by what comes of it from them. Anything a pet can do can become a trick, and others learn it by watching. Practice builds up a trait. | High |
| Digging and denning | Supported | An action `makes` a hollow thing with a state that decays, and it is Gone when that is over. | Medium |
| Hygiene systems | Supported | Actions can make waste, head counts see how much lies about, and an illness can come of it. Untried. | High |
| Territory fights | Partly | A `Contest` settles who does better, and whoever comes in behind can sulk about it, but thinks no worse of whoever won. That a place belongs to somebody, and packs, are missing. No contest may bring anybody nearer to what kills. | Low |
| Rare social rituals | Supported | `onlyWhen` can combine a stage, a body, a season and what each expects of the other, and `declinedWhen` asks the other. `Action_PromiseEachOther` does, and makes the two partners, in two homes as in one, until they part, one dies or they have long been apart. Holidays and birthdays come by themselves. | High |
| Seasonal migration | Supported | `WayOfLifeDefinition.roams`, scaled by what a season does to a body, through open passages. Among several ways the choice is chance. | Low |
| Emergent shelter building | Supported | `Action_BuildNest`, and `Making.usesUp` for what is made of two other things. | Medium |

## 4. Metabolism, Physiology, and Survival (12)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Realistic energy digestion | Supported | Untried for efficiency: food `StateDefinition`s scale `Signal_Nourishment` on `Action_Eat` (optionally with `afterSeconds`) and `InfluenceDefinition.scaledBy` scales `State_Energy` gain by a digestive gene/trait. | High |
| Dietary specialization | Supported | Untried beyond taste: distinct food states/signals plus `InfluenceDefinition.scaledBy` on diet genes/traits specialize energy gain and nausea, mirroring `Gene_SweetTooth`. | High |
| Metabolic engineering flowcharts | Reshape | Requires per-creature mutable causal graphs in saves instead of static build-time `InfluenceDefinition`s. | Against its rules |
| Photosynthesis pathways | Supported | Untried: `Cycle_Daylight` -> `PlaceKind` delivers `Signal_Daylight` to creatures, and chained `InfluenceDefinition`s with multi-gene `scaledBy`/`onlyWhen` can push `State_Energy`. | High |
| Air-breathing transitions | Supported | Untried: places give off air or water, and a body's readings scale what that does to a state of breath. Suffocation would have to obey Game 5. | High |
| Cold-weather fat storage | Supported | Untried: a lifelong `TraitDefinition` like `Trait_CoatThickness` raised by surplus `State_Energy` and genes can insulate against `Signal_ColdAir` via `scaledBy` and replenish low `State_Energy`. | High |
| External and internal parasitism | Partly | Microscopic parasites work as `IllnessDefinition` + `StateDefinition` draining `State_Energy` and spreading to `Bystanders` (untried), but full-size `Creature`-on-`Creature` latching is missing from `Location`. | Low |
| Parasitic nests | Partly | Eggs, nests and whoever warms an egg are there. That a creature lays one by itself, into somebody else's nest, is missing: `makes` only ever makes things. | Low |
| Corpse-borne diseases | Reshape | Dead `Creature`s are skipped by every system and cannot decay or emit signals. | Low |
| Venom and spitting attacks | Supported | Untried: an action open to whoever has the body for it, with a signal that goes on for hours. A poison that kills would have to obey Game 5. | Low |
| Sprinting bursts | Partly | A short action with much exertion works today, and speed follows from the body. A chase, with somebody who gets away or doesn't, only groups have. | Medium |
| Egg laying | Partly | Eggs have a life of their own, with incubation and hatching. They come from a pairing or a group, never from an action a creature chooses. | High |

## 5. Direct Engineering and Lab Tools (10)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Genome and brain editors | Not the ontology's job | Editor tool; `Genome` is `writeOnce` with no edit `Input`, and no neural weights exist. | Against its rules |
| Drag-and-drop creature builders | Not the ontology's job | Visual editor tool; the ontology holds no modular pre-built body assemblies because bodies grow from genes and life. | Against its rules |
| Gene-sequencing minigames | Not the ontology's job | Minigame UI; `Genome` and `InfluenceDefinition` hold gene links, but the ontology lacks a "discovered genes" state and mini-game outcome `Input`s. | Against its rules |
| Gene deletion | Addition | A genome can lack anything, so nothing stands in the way but a request that names what to leave out, and Game 13. | Against its rules |
| Transgenics | Addition | Would need a request that names what is put into a genome, against Game 13. | Low |
| Protein engineering | Reshape | Requires a molecular/biochemical simulation layer beneath `GeneDefinition`, `StateDefinition`, and `TraitDefinition`. | Low |
| DNA field sampling | Not the ontology's job | A tool to look with. Genomes, traits and bodies are there. What a player has discovered isn't. | Against its rules |
| De-extinction resurrection | Addition | The dead stay in the world with their genome, and what died out leaves likenesses. A request that begins somebody from a genome is missing. | Low |
| Captive nurseries | Supported | Shut passages, homes with a policy of their own, pairing at home (`home-breeding`) and groups that breed by themselves. | Against its rules |
| Environmental plant mutation | Partly | Plants are species without a mind, with genomes and mutations like anybody's. How often these happen can depend on genes, and never on surroundings. | Low |

## 6. Ecology, Ecosystems, and Flora (7)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Functioning food chains | Supported | The `wild-valley` direction: briars that bear, a herd that feeds on them, prowlers that feed on the herd, all by whole lives. Whether all three last is for a simulation to show. | Against its rules |
| Corpse carrying | Reshape | Dead `Creature`s are skipped by all systems, cannot participate in actions, and cannot be moved as `Thing`s. | Low |
| Multi-kingdom co-evolution | Supported | A species without a `temper` has a genome, a body and young like any other. Briar and herd live on in one valley. | Low |
| Aquatic flora adaptation | Supported | The same, in a place that gives off water. Untried. | Low |
| Automatic speciation | Partly | Groups part, drift apart and meet again, and their chronicle tells it. Nothing yet makes two that have grown apart unable to have young together. | Medium |
| Multi-sapient societies | Reshape | Requires tribes, diplomacy, settlements, and civilization entities beyond household pets. | Low |
| Tribal hybridization | Partly | Genes mix between any two, and groups become one. Tribes and alliances are missing. | Low |

## 7. Planetary Scale and Environment (11)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Tectonic plates | Reshape | Requires planetary geography, shifting `Place` topology/isolation, and speciation. | Low |
| Core heat and volcanism | Partly | `HappeningDefinition` emitting to `Places` can alter a `Place`'s temperature and gas states via `Wearing` (untried), but terrain, maps, and geothermal crust models are missing. | Low |
| Atmospheric gas composition | Partly | `Place`s can hold gas/climate states and emit gas signals to `Inside` (untried), but `World` has no shared atmosphere, places don't exchange gases, and creatures cannot passively consume/exhale gases into a `Place`. | Low |
| Surface albedo | Partly | Per-`Place` albedo and warmth states driven by `Cycle_Daylight` and `InfluenceDefinition.scaledBy` work in `Wearing` (untried), but planetary surfaces, maps, and `World`-level climate states are missing. | Low |
| Gravity and orbits | Addition | Needs periods other than a day and a year in `CycleDefinition`, and a gravity. | Low |
| Latitude temperature gradients | Partly | Distinct `PlaceKindDefinition`s can emit different temperatures via `startsWith` states (a room, a den, a clearing and a snowfield do), but `Place`s have no coordinates, latitude, or map. | Low |
| Dynamic weather | Supported | `Happening_Rain` and `Happening_Thunder` give rain to `Places`, and a `PlaceKindDefinition` under the open sky hands it on, scaled by `State_Openness`. It makes wet and cold, and a creature goes in by itself. Wind and lying snow would be more of the same. | High |
| Flowing rivers | Reshape | Requires spatial flow/adjacency between `Place`s and environmental forces mutating `Whereabouts` outside agent actions. | Low |
| Seamless aquatic-to-land transitions | Not the ontology's job | 3D world/movement engine; the ontology tracks discrete `Place`s and `travelSeconds`, not 3D coordinates or ocean depth. | Low |
| Permanent aquatic civilizations | Reshape | Requires underwater settlements, buildings, and civilization entities absent from the ontology. | Low |
| Global catastrophes | Partly | A `HappeningDefinition` can reach the whole world, and a group has perils. That a player sets one off, or that a pet dies of one without warning, is against the rules. | Against its rules |

## 8. Time Control and Macro Progression (6)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Bidirectional time scrubbing | Not the ontology's job | Timeline UI/replay runner; deterministic `Origin` supports forecasting ahead, but normal saves prune applied `Input`s after `inputsKeptHours` and `Occurrences` after `occurrencesKeptHours`. | Low |
| Generational time skips | Supported | `Skip`, in a world without a pet, with every day accounted for. | Against its rules |
| Multi-stage scaling | Reshape | Requires multiple incompatible simulation scales and civilization/space eras beyond individual `LifeStageDefinition`s. | Low |
| Micro-to-macro bridges | Reshape | Requires particle automata scaling into 3D survival worlds, replacing the entity and spatial model. | Low |
| Headless batch runs | Not the ontology's job | CLI runner tool; deterministic `Origin`, `Input`s, and `Story` files already hold everything needed with zero rendering coupling. | High |
| Sandbox-to-arena competition | Not the ontology's job | A mode outside it. Two pets from two worlds can be in one contest on a visit, each player playing for their own, and both phones work out the same winner. More than two worlds at once are missing. | Medium |

## 9. Observation, Data, and Exploration (12)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Photographic phylogenetic trees | Not the ontology's job | A screen. `Portraits`, `Likeness` and `Lineage` hold what it would draw, across worlds. | High |
| Real-time cladograms | Not the ontology's job | A screen. `Lineage` and the chronicles of groups hold who came from whom. | Medium |
| Lineage trees | Not the ontology's job | A screen. `Lineage` holds it as far back as anybody knows, across worlds. | High |
| Satellite distribution maps | Not the ontology's job | Map UI; the ontology holds discrete `Place`s, not geographic coordinates or global species distributions. | Low |
| Web-of-life diversity charts | Not the ontology's job | A screen. A gene pool is worked out from genomes when somebody asks. | Against its rules |
| First-person world walking | Not the ontology's job | 3D camera/exploration mode; the ontology holds discrete `Place`s and activities, not 3D terrain or coordinates. | Low |
| Cross-player safari tours | Not the ontology's job | A way to look at somebody else's world. Keys, looks and what a version doesn't know are kept across worlds. A whole world isn't shown. | Medium |
| Detective-style tracking | Not the ontology's job | Exploration/UI loop; `Occurrences` holds recent actions/places for `occurrencesKeptHours`, but spatial tracks and persistent clue entities are missing. | Low |
| Institutional funding and grants | Addition | Needs currency, documentation-reward, and gear-unlock components/inputs on `World`/`Caretaker`. | Low |
| In-game genetics wikis | Not the ontology's job | Reference UI; definitions and `playerSees` hold descriptions, but no per-world "discovered" tracking exists. | Against its rules |
| Shareable export cards | Not the ontology's job | A screen. `Introduction` and `Portrait` are what it would share, and they keep what the other version doesn't know. | High |
| AI-agent scripting | Not the ontology's job | External MCP/server tooling; the JSON-LD schema, components, and `Input` payloads already provide everything needed. | Low |

## 10. Active Gameplay Loops and Genres (8)

| Mechanic | Status | What does it, or what is missing | Fit for this game |
| --- | --- | --- | --- |
| Tactical roguelike combat | Not the ontology's job | A game of its own. Bodies and traits are there. Rules for combat and an input that reports how it went aren't. | Low |
| Counter-evolving dungeon ecologies | Partly | Groups with feeding, perils and passages between places. Combat with a player is missing. | Low |
| Active mount breeding | Not the ontology's job | A game of its own. Speed and effort follow from a body, and a contest makes a race of it in which `howWell` it was played counts. | Medium |
| Cozy color-morph collecting | Supported | `Channel_Hue` is inherited by the body itself and by each part of it, shifts by mutation and with an egg's warmth. So are how light, how clear and how much aglow a part is, how much it is marked, with what, from stripes over spots to a patch, and in which color. | High |
| De-extinction park management | Not the ontology's job | A game of its own. Homes, shut passages and groups are there. Visitors and resurrection aren't. | Low |
| Remote rover intervention | Not the ontology's job | A way of framing it. Groups live and breed by themselves, and a player can feed, follow and say how they live. | Low |
| Challenge modes with leaderboards | Not the ontology's job | Scenario/ranking mode; deterministic `Origin` and `Story` definitions already hold what fixed benchmarks need, though no external leaderboard state exists. | Low |
| Alternate-history Earth scenarios | Not the ontology's job | A mode on top. Groups, passages and time skips are there. Geography isn't. | Low |
