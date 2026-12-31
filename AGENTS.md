# AGENTS.md

Morrow is a virtual pet for iPhone: a deep simulation of one creature's life under a very simple game. `README.md` says
what it is and how the build works. Read `ATLAS.md` before searching: it is generated, and lists every definition,
component and system, and what influences what.

## What the game must be

- **Complex underneath, simple on top.** The player sees a creature, never its numbers. Every trait says in
  `playerSees` how it shows.
- **Nature and nurture both matter**, and what is settled early can stay settled for life.
- **A creature can die if it isn't cared for**, but never by surprise: it shows for at least a day first, and the player
  can always help.
- **Free and open source.** Nothing is sold, so nothing is held back or slowed down to sell it.

## The ontology is the source of truth

- Never edit `Sources/LifeOntology/Generated/`, `ATLAS.md` or `ontology/context.jsonld`. Change `ontology/`, run
  `uv run morrow-ontology build`, and commit both.
- Gameplay numbers live in `ontology/data`, not in Swift.
- Everything has a level from 0 to 1. Ages are in real days.
- Each property's `rdfs:comment` in `ontology/schema` is its exact meaning, formulas included. The simulation must do
  what the comment says; if it should do something else, change the comment too.
- A `[REPORT]` line names something that does nothing yet. Wire it up or remove it before you finish.

| To | Change |
| :--- | :--- |
| Add a gene, trait, action, object or illness | An entry in `ontology/data`. The build says what else it needs |
| Add a kind of thing, or a field | `ontology/schema/definitions.ttl` and its closed shape in `ontology/shapes/shapes.ttl` |
| Add to a creature's state | `ontology/schema/components.ttl`, and a system that writes it |
| Write a system | Set it `Active` in `ontology/data/systems.jsonld`, build, then write its file as a `LifeSystem` with the generated contract |
| Add a rule | `tools/morrow_ontology/causality.py` for rules about life, `structure.py` for contracts, and a case in `tools/tests/test_ontology.py` that breaks it |

## The simulation (when writing systems)

- **It is deterministic.** The same seed and the same care give the same life. Take chance from `Origin.seed`, never from
  the system's random numbers, and time from the step, never from the clock.
- **Go through `allCases`, never a dictionary**, when order can matter. A dictionary's order changes from run to run, and
  adding numbers in another order gives a different result.
- **Systems never call each other.** They meet only in the creature's components.
- It must run the same in the app, in the widget and when catching up on hours away, so it uses no UI framework.

## Before you finish

`uv run ruff check`, `uv run ruff format`, `uv run morrow-ontology check` and `uv run pytest` must pass. CI also builds
and tests the Swift package on Linux, so a machine without Swift can rely on it.
