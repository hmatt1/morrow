# What answers a tap

Everything one sees answers a tap: small, quick, over in two or three seconds, and never the same way twice running. Nothing glows that didn't, and nothing is written. A drag turns the camera and nothing else.

**State:** the answers by material, what moves, and the surprises of Wind, Tide, Marsh, Canyon, Snow and Wood are written, and nobody has built or seen them. What is marked *next* below isn't there yet.

## How it hangs together

| Part | What it does |
| --- | --- |
| `Matter.kinds` (Kit/Asked.swift) | says of every function that colors something what that is made of, and how a finger gets at it. Whoever draws something new adds it there, or `TapsTests` fails |
| `World.asked(at:)` | the nearest thing under a finger, with its material, place and size. It looks into the triangles that are drawn (`Stands`), at plants by their roots, and at whoever life has sent |
| `Answers` (Kit/Answers.swift) | three or four answers for each material, made of seven small shapes: a leaf, a chip, a puff, somebody with wings, a cone, somebody with six legs, two eyes |
| `Scenery.marvel` | a country does something of its own about a thing, and the material keeps quiet |
| `Scenery.thrown` | the same small shapes, thrown up by the country itself. `Seldom`: the first time, and then every fourth |
| `Scenery.moving` | a country says where its own animals and its steam are now |

Who answers, in this order: somebody, an egg, the ball (`Encounter`); what the country has of its own (a seed head, a marsh flower, a warm stone); water that lies before everything else; the nearest thing that stands or lives there; a wall, a rib, a large leaf or the sea of clouds; the land; the sky.

## By material

| Material | One of these, by turns | Sound it asks for, and what it has until then |
| --- | --- | --- |
| wood | three leaves and splinters; a cone that falls and jumps once; somebody flies up, with two leaves; somebody runs off below | `wood`: the knock |
| stone | five chips and dust; somebody runs out from under it; a pebble comes off; dust, and somebody flies up | `stone`: stone |
| leaf | five leaves; somebody flies up; dew; somebody runs off | `leaf`: grass |
| flower | petals; pollen; somebody flies up, with two petals | `flower`: grass |
| reed | fluff; somebody flies up; leaves and drops | `reed`: grass |
| mushroom | spores; somebody runs out; crumbs and spores | `mushroom`: moss |
| shell, ice | drops; chips; somebody runs off | `shell`, `ice`: stone |
| ember | sparks that rise; smoke and sparks; sparks that fall | `ember`: embers |
| steam | it parts; one large puff and two small; drops | `steam`: cloud |
| bone | dust; somebody was in it; splinters; somebody flies up | `bone`: the rib |
| water | rings, as before. Far below: drops, one large drop, mist | `water`: water |
| cloud, and the sky by day | pieces come loose; two fly out of it; a few drops; one piece and one bird | `cloud`: cloud |
| star, and the sky by night | one falls; four trickle down; three at once | `star`: light |
| sun and moon | wisps before it; three birds cross it; one large bird | `disc`: light |
| hill, and land too far to touch | five birds go up; dust; two birds | `hill`: moss |
| small animals | they get away (`There.leap`), and leave dust | `beast`: grass |
| grass, moss, sand, snow, embers on the ground | as before (`Turf`) | as before |

The name in the third column is `Matter.rawValue`. `World.lastAsked?.matter` has it for whoever plays the sounds.

## By country

**Own** means that the country itself answers, and not the material. An answer in **bold** is a surprise: it comes the first time, and then every fourth. *Next* comes in the piece that follows; *later* needs the land's own mesh to move.

### 1 Wind country
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | grass, paths | land | as before |
| near | seed heads | own | they burst |
| near | nest, berries, ears with wings, eye that swims | reed, leaf, beast | by material; animals get away |
| near | stones | stone | by material |
| near | **the bent tree**: trunk, boughs, crown | wood, leaf | **it lets go of everything it has**, and a strong gust; else by material, and a gust goes through it |
| near | the blanket on its bough | | belongs to the hand that takes it |
| far | the tarn | water | rings |
| far | three rows of hills | hill | by material |
| sky | clouds, sun, moon, stars | cloud, disc, star | **a cloud lets go of its lower half**; else by material |
| sky | birds | own | they scatter, and find together again |

### 2 Tidelands
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | sand | own | one wave comes up to there |
| near | pools, the sea | water | rings |
| near | flat rocks, boulders | stone | by material |
| near | starfish | shell | by material |
| near | kelp | own, leaf | it slaps over to its other side, and back |
| near | crabs | own | it is under the sand, or only gets out of the way, and all the others put their claws up |
| near | flat fish, when the sea is in | own | all of them turn at once, and a ring |
| near | mussels, nest, one-claw, upright fish | shell, reed, beast | by material; animals get away |
| far | **the arch**, three rocks far out | stone | **seven birds leave the arch, one after the other**; else by material |
| far | hills behind us | hill | by material |
| sky | **the moon**, which is the clock | own | it dips, and one wave comes up to whoever is there |
| sky | clouds, stars, birds | cloud, star, own | by material; the birds scatter |

### 3 Lantern marsh
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | black water | water | rings of light |
| near | lantern flowers | own | they shut, and open again |
| near | leaves on the water | leaf | a ring, and **somebody jumps off it**; else by material |
| near | the stalks of the flowers | leaf | the flower stirs, a ring round its foot, and by material |
| near | reeds | reed | by material, and they bend |
| near | moss, short grass | land | as before |
| near | lights | own | one comes up to the glass and goes back; or all go out, and come on again one after the other |
| near | nest, fluff, bird, three petals, two lamps | reed, leaf, beast | by material; animals get away |
| far | two rows of reeds | reed | by material |
| far | **the drowned trees** | wood | **a light comes on in one of them, and goes out**; else by material |
| sky | clouds, moon, stars | cloud, disc, star | by material |

### 4 Red canyon
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | the ledge, dry grass | land | as before |
| near | walls, **the tower** | own | the knock runs along them, and somebody answers |
| near | hard plants, and their stalk | leaf | **up on the stalk a pod bursts**; else by material |
| near | the tree in the wall: bough, crown | wood, leaf | **somebody looks out of its crown**; else by material, and a gust goes through it |
| near | the pool | water | rings |
| near | nest, fruit, two heads, thread | reed, leaf, beast | by material; animals get away |
| far | the sand and **the river** far below | sand, water | **a pebble, and after as long as it takes to get down there a splash**; else by material |
| far | tables of stone | hill | by material |
| sky | clouds, sun, moon, stars, birds | cloud, disc, star, own | by material; the birds scatter |

### 5 Snow country
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | snow, dry grass | land | a print that stays |
| near | firs | own | they let their snow go |
| near | bowed firs | own | as firs. *Later: one straightens up, and is rid of it* |
| near | stones | stone | **somebody looks out, for it was warm under there**; else by material |
| near | the frozen river | ice | a print, and drops, chips, or somebody who runs over it |
| near | the hole in the ice | water | rings |
| near | nest, seeds, snowball, face | reed, leaf, beast | by material; animals get away |
| far | firs up the valley | leaf, wood, snow | by material |
| far | mountains | hill | **one lets go of its snow, without a sound**; else by material |
| sky | by night the lights | own | they come, and answer |
| sky | by day sun and clouds | disc, cloud | by material |

### 6 Giant wood
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | the ground round the light | own | the light comes |
| near | other ground, moss | land | as before |
| near | trunks, roots | wood | **somebody looks out of a fold in the bark**; else by material |
| near | **the root that is a gate** | wood | **moss comes off it, from one end to the other**; else by material |
| near | tall ferns, small ferns, sorrel | leaf | **under a tall one somebody has been all the time**; else by material, and they bend |
| near | toadstools | mushroom | by material |
| near | the pool | water | rings |
| near | nest, nuts, nutcracker, leaf that swims | reed, leaf, beast | by material; animals get away |
| far | trunks | wood | by material |
| sky | the roof of leaves | leaf | **it lets go of a whole year**; else leaves come down |

### 7 Ember heath
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | black plates, cracks | land | sparks |
| near | flat stones | own | they get warm |
| near | heather | flower | by material, and it bends |
| near | slabs on their edge | stone | by material |
| near | the stone bowl, and its water | stone, water | by material; a ring |
| near, far | steam | own, steam | the vent holds its breath, and then lets go of all of it; or it blows at once, and the others after it |
| near | nest, berries, ash with wings, bubble | reed, leaf, beast | by material; animals get away |
| far | two ridges | hill | by material |
| far | **the mountain** it all came from | hill | by material. *Next: one ring of smoke* |
| sky | clouds, sun, moon, stars | cloud, disc, star | by material |

### 8 Rain terraces
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | steps, walls of earth, grass on the rims | land | as before |
| near | water on the steps | water | rings |
| near | **leaves as large as roofs** | own | they tip, and pour |
| near | their stalks, leaves in heaps | leaf | by material |
| near | rice | land | it bends. *Next: a whole row bows, one after the other* |
| near | frogs | own | it says one thing and is under water; or the others say it after it |
| near | nest, grains, leaf hat, fish with feet | reed, leaf, beast | by material; animals get away |
| far | mist in the valley | cloud | by material |
| far | hills like teeth | hill | by material |
| sky | clouds, moon, stars | cloud, star | by material. *Next: the moon by itself* |

### 9 Bone desert
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | sand | land | a print |
| near | flowers after rain | land | as sand. *Next: petals, and it shuts* |
| near | ribs | own | each has its note |
| near | pieces of its back | bone | by material. *Next: one after the other, like a row of stones* |
| near | the last pool | water | rings |
| near | nest, red fruit, flower for a day, small bone, rib fish | reed, leaf, flower, beast | by material; animals get away |
| far | **the giant skull** | bone | by material. *Next: something moves in one eye, and isn't there any more* |
| far | dunes | hill | by material |
| sky | sun and clouds | disc, cloud | by material |
| sky | more stars than sky, **and the one they draw** | star | stars fall. *Next: it turns its head* |

### 10 High meadow
| | What one sees | Material | Answer |
| --- | --- | --- | --- |
| near | grass | land | as before |
| near | flowers | flower | by material, and they bend |
| near | cushions | leaf | by material |
| near | the crag, stones, our own cliff | stone | by material |
| near | the pool | water | rings |
| near | nest, berries, flower that flies, fish in the air | reed, leaf, beast | by material; animals get away |
| near | the sea of clouds, the edge | own | one cloud comes up |
| far | **the other islands** | stone | by material. *Next: a stone falls off one, and the cloud under it jumps* |
| sky | clouds, sun, moon, stars, birds | cloud, disc, star, own | by material; the birds scatter |
| sky | the large one in the cloud | | *next: it waves back* |

**Through these a finger goes, and what is behind them answers:** rain, snow as it falls, breath, dust, seeds in the air, shafts of light, long shadows.

## What comes next

1. The surprises, two or three countries at a time.
2. A stone that tips as a whole. It is part of the land's one mesh, so its corners have to know of a finger: two rows in `Frame` and `Look.h`, which aren't the countries' to change.
3. Life hears of it where it matters to whoever lives there. So far they only look.
