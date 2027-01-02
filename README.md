# Small Strange Beasts

A virtual pet for iPhone that really grows up. (Morrow is the name of the project.)

You raise a small creature. Its genes give it leanings, and what happens to it decides what becomes of them. A bump on its back
stretches, spreads or thickens in its first days, and stays that way for life. It learns whom and what to trust, one person and one
blanket at a time. It can fall ill, and it can die, but never without giving you time to help. One that is cared for lives a full life, and you see its end coming long before.

You never design a creature. You shape it through care, play and friendship, and over generations a family can grow into something no
new game could give you.

It is free and open source, with nothing to buy. Its website is [hmatt1.github.io/small-strange-beasts](https://hmatt1.github.io/small-strange-beasts/), made from [`site/`](site/index.html).

## Where it stands

This repository holds the **ontology**: the definitions of everything a life is made of, the rules they must obey, and the tool that
checks them. What is here shows what the
game can describe, not that it happens: there is no simulation in it yet. How it is to look can be tried in the browser, as a
[release](https://github.com/hmatt1/small-strange-beasts/releases/tag/world-1), and the iPhone app has begun in [`app/`](app/README.md) with a test of its grass.

| | |
| --- | --- |
| Built | Needs, moods, illness and fair death. Learning, memory of individuals, choosing. Things, places, weather and seasons. Permanent identities, genes that build bodies part by part, abilities that come from the body. Friends' pets, eggs from friendship, families and homes. Connected places. Trade-offs in growth, bodies and faces of any shape, and how feelings show on them. Tricks and practice, birthdays and holidays, missing someone, partners, friendly contests, and old age. How it all maps to an entity component system.<br>As a module that can be left out: populations of animals and plants that live, feed and evolve as groups |
| Only a model so far | How two phones agree on an egg, on partners and on who won a race. The first was played through a million random stories, and none of it yet on two phones |
| Next | A first simulation of one life, and the look in Swift and Metal |

The numbers are those of the game as it is planned, in [docs/NUMBERS.md](docs/NUMBERS.md) by what a player would notice. They have been worked through on paper and in small models, and nobody has played them yet. The creatures, objects and stories are samples.

## Read this first

- **[ATLAS.md](ATLAS.md)**: how it all hangs together, in plain words: how the game is built, what influences what, and how to add something
- **[docs/RULES.md](docs/RULES.md)**: what must always hold, and what enforces it
- [docs/NUMBERS.md](docs/NUMBERS.md): how long a life is, what happens when nobody looks in, and what becomes of a family
- [docs/SIMULATION.md](docs/SIMULATION.md): the current method for working out a life. It may change freely
- [docs/REFERENCE.md](docs/REFERENCE.md): every definition, field and record, to look things up in
- [docs/MECHANICS.md](docs/MECHANICS.md): 108 mechanics from related games, and how far this can describe them

## How it works

```
ontology/schema     the words: what kinds of things exist, and what each field means      (OWL)
ontology/shapes     what makes an entry valid                                             (SHACL)
ontology/rules.ttl  the rules of the game and of the ontology, and what holds each
ontology/data       what every world needs
ontology/samples    sample creatures, things and stories. The build passes without them.
                    directions/ has eight ways the game could go, which differ only in data
        |
        v  uv run morrow-ontology build
ATLAS.md, docs/NUMBERS.md, docs/REFERENCE.md, docs/RULES.md, ontology/context.jsonld
```

The build refuses an ontology that breaks a rule and says which one. For example:

- a trait of character that could lock for good, or a body that owes nothing to its genes or nothing to its life
- an illness that can kill without a visible warning, or that the player can do nothing about
- a sickly egg
- a story that takes for granted what it is meant to show
- a number that doesn't say what more of it means

## Working on it

You need [uv](https://docs.astral.sh/uv/).

```
uv run morrow-ontology build    check everything, then write the generated files
uv run morrow-ontology check    check everything, and that the generated files are up to date
uv run pytest                   break copies of the ontology and expect to be told what is wrong (two or three minutes)
```

[AGENTS.md](AGENTS.md) has the conventions, for people and coding agents alike.

## License

[MIT](LICENSE)
