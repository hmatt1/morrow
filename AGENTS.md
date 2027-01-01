# AGENTS.md

Morrow is a virtual pet for iPhone: a deep simulation of a life under a very simple game. To players it is
**Small Strange Beasts**. The **ontology** comes first: what can happen and what it means is only ever decided there. `app/` is the native
iPhone app in Swift and Metal, begun with a test of its drawing: see `app/README.md`.

Read `docs/RULES.md` before changing anything: it binds every change, and the rules of the game change only with the owner. `ATLAS.md` says
how it hangs together and how to add something. Look names up in `docs/REFERENCE.md` before searching.

## Where things are

| To | Change |
| :--- | :--- |
| Add a gene, thing, action, illness or story to try something out | `ontology/samples`. The build says what else it needs |
| Add what every world needs | `ontology/data`. Rare: nothing outside `ontology/samples` may name a sample |
| Add a kind of thing, or a field | `ontology/schema/<core, life, mind, family or population>` and its closed shape in `ontology/shapes` |
| Add or change a rule | `ontology/rules.ttl`, and what holds it: the schema if it can, else a shape with `life:enforces`, else a check with `@enforces` |
| Change how something is worked out | `docs/SIMULATION.md`. No formula goes in the schema |
| Change the build | `tools/morrow_ontology`: `model.py` reads, `structure.py` checks form, `inheritance.py` genomes, bodies and what competes in them, `kinship.py` who is related, `agreeing.py` what two homes agreed on, `population.py` groups, `occasions.py` birthdays and holidays, `numbers_page.py` what a player would notice, `causality.py` what can ever happen |

- Never edit `ATLAS.md`, `docs/NUMBERS.md`, `docs/REFERENCE.md`, `docs/RULES.md` or `ontology/context.jsonld`. They are written by `uv run morrow-ontology build`.
- The simulation is an entity component system. Whatever is saved says how it is held (`storedAs`), and every system what it reads and writes.
- There are two simulations, and they live the same lives: one in Python in `simulation` that tries rules out (`uv run morrow`), and one in Swift in `app/Life` for the phone, which reads what
  `uv run morrow-ontology export <file>` writes (`docs/EXPORT.md`). A rule is decided here, then done in Python, then in Swift. Raise `ontology/version.txt` by hand when rules change after a release.
- `population` is a module: nothing outside its folders may name it, and everything builds without it. What protects a pet comes from its `Pethood` alone.
- Systems are numbered in tens, so that a module's can go between.
- What only this game forbids is a Game rule, never something the vocabulary can't say. Taking such a rule out of `rules.ttl` lifts it, and nothing else has to change.
- `ontology/samples/directions` holds ways the game could go. Each is laid over the samples and may differ from them only in data. Its
  `direction.json` can also leave samples out, skip stories and lift Game rules.
- Every number has a unit and says what more of it means. Numbers and algorithms change often, so no check or story may depend on one.
- How two phones agree is a table in `docs/SIMULATION.md`, section 12. `tools/tests/homes.py` plays it, and has no exceptions: if it fails, the table is wrong.
- `tools/tests/living.py` plays days of a life by the formulas on that page and the samples' own numbers, `lives.py` whole lives of pets that choose for themselves, with players of many habits, `test_partners.py` bonds between two homes, and `breeding.py` families over generations. If either fails, look at the page or the samples first.
- Every shape and check that holds a rule has a test that breaks it, and a graph check also has honest content it must accept.
- Once something is released, its core goes into `ontology/released.txt` and never changes, and a name that goes away into `ontology/retired.txt`.
- Nothing is released, so change the vocabulary freely and delete what is replaced. No compatibility code.
- A `[REPORT]` line, or a definition that needs `keptFor`, is something unfinished. Don't leave one behind without a reason.

## Before you finish

`uv run ruff check` and `uv run ruff format` must pass, and the tests of what you changed: `uv run pytest <files>`, or `swift test -Xswiftc -O --package-path app/<package>`. `uv run morrow-ontology build`
only if `ontology/` or `docs/` changed. Nobody runs the whole suite on this PC: it takes twenty minutes and everybody else waits. GitHub runs it on every push to `main`. The owner has said to commit and push to
`main` whenever that is so. Work on `main`, without branches or pull requests.
