# Morrow

A virtual pet for iPhone that really grows up. (Morrow is a working title.)

You raise one small creature. Its genes give it leanings, and what happens to it decides what becomes of them. Some of
that is settled for good in its first weeks: a bump on its back becomes a tail, or fins, or a ruff, and never anything
else. It lives in the app and on your Home Screen, it remembers how you treated it, and it can die.

Underneath is a deep simulation of a life. On the surface there is a creature and a room, with no numbers to manage.

It is free and open source, with nothing to buy.

## Where it stands

The ontology is built: the definitions of life, the rules they must obey, and the Swift types made from them. The
simulation that runs on it, the creature's drawing and the app come next.

The numbers in `ontology/data` are first guesses to build against. None has been played or balanced yet.

## How it works

```
ontology/schema/*.ttl      what exists             (OWL)
ontology/shapes/*.ttl      what makes it valid     (SHACL)
ontology/data/*.jsonld     genes, traits, windows, influences, actions, illnesses, systems
        │
        ▼  uv run morrow-ontology build
        │  checks the schema, the data, the systems' contracts and the rules of life
        ▼
Sources/LifeOntology/Generated/    typed Swift: ids, definitions, the creature's state, the contracts
ATLAS.md                           everything on one page, with a graph of what influences what
```

**[ATLAS.md](ATLAS.md) is the best place to see what a creature is made of.**

### Rules of life

The build refuses an ontology where:

- a trait depends on experience alone, or on genes alone without saying why
- an experience can never happen, an action can never be done, or a skill can only be learned by already having it
- a loop of causes feeds itself without anyone having said it should, or without flattening out
- undecided tissue could change its mind, or an influence acts too slowly to matter before its window closes
- an illness can kill within a day, shows no warning sign, or leaves the player nothing to do about it
- a cure doesn't act on what it is meant to cure

### What is permanent stays permanent

Each system of the simulation declares which parts of the creature it reads and changes. The build turns that into a
Swift contract, and the system is handed those parts and no others, so breaking its contract doesn't compile.

Anything committed for life, such as genes, closed traits, chosen fates and death, is in a component that can be added
to but never changed. If a system hands back something different, what was committed wins.

## Working on it

You need [uv](https://docs.astral.sh/uv/) for the ontology, and Swift 6 for the package.

```
uv run morrow-ontology build    check everything, then write the generated files
uv run morrow-ontology check    check everything, and that the generated files are up to date
uv run pytest                   break copies of the ontology and expect the build to notice
swift test                      test the generated Swift
```

[AGENTS.md](AGENTS.md) has the conventions, for people and coding agents alike.

## License

[MIT](LICENSE)
