"""Which part of the suite a machine runs when GitHub splits it over several: `PART=2/6 uv run pytest` runs the second of six.

Every test is in exactly one part, and every machine works out the same parts by itself. They take about equally long by the times in
times.json: seconds for a case that is LONG, and for each test what its other cases take on average, as `pytest --durations=0` told them.
One that isn't in there counts as USUAL, so a new test needs no entry, and no time can keep a test from being run. To renew them, give this
what all the parts of one run printed, which is one file if GitHub tells it:

    gh run view <run> --log > <output>
    uv run python tools/tests/parts.py <output> ...
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter, defaultdict
from collections.abc import Iterable
from pathlib import Path

TIMES = Path(__file__).with_name("times.json")
USUAL = 0.3  # what takes less than this isn't told of
LONG = 3.0  # cases of one test can differ by a minute, so each that takes this long is there by itself


def name_of_test(case: str) -> str:
    """The test one case is of: what it was given is left out."""
    return case.split("[")[0]


def takes_about(case: str, times: dict[str, float]) -> float:
    return times.get(case, times.get(name_of_test(case), USUAL))


def parts_of(cases: Iterable[str], count: int, times: dict[str, float]) -> list[list[str]]:
    """The longest first, each to the part that has the least to do by then."""
    parts: list[list[str]] = [[] for _ in range(count)]
    takes = [0.0] * count
    for case in sorted(cases, key=lambda case: (-takes_about(case, times), case)):
        least = min(range(count), key=lambda i: (takes[i], i))
        parts[least].append(case)
        takes[least] += takes_about(case, times)
    return parts


def part_to_run(cases: Iterable[str], asked: str) -> set[str]:
    """The cases of one part, asked for as in 2/6."""
    found = re.fullmatch(r"([1-9]\d*)/([1-9]\d*)", asked)
    if not found or int(found[1]) > int(found[2]):
        raise ValueError(f"PART must be one of so many, as in 2/6, not {asked!r}")
    return set(parts_of(cases, int(found[2]), json.loads(TIMES.read_text(encoding="utf-8")))[int(found[1]) - 1])


def times_in(outputs: Iterable[str]) -> dict[str, float]:
    """Seconds for each long case that is told of in these outputs, and for each test what one of its others takes, all with what it takes
    to set up. GitHub writes the job, the step and the time in front of every line."""
    seconds: dict[str, float] = defaultdict(float)
    for output in outputs:
        for took, case in re.findall(r"^(?:.*\dZ )? *([\d.]+)s (?:call|setup|teardown) +(\S.*?)\s*$", output, re.MULTILINE):
            seconds[case] += float(took)
    times = {case: took for case, took in seconds.items() if took >= LONG}
    others: dict[str, list[float]] = defaultdict(list)
    for case in seconds.keys() - times.keys():
        others[name_of_test(case)].append(seconds[case])
    times |= {test: sum(sorted(took)) / len(took) for test, took in others.items() if test not in times}
    return {name: round(times[name], 1) for name in sorted(times)}


if __name__ == "__main__":
    renewed = times_in(Path(name).read_text(encoding="utf-8", errors="replace") for name in sys.argv[1:])
    TIMES.write_text(json.dumps(renewed, indent=0) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(renewed)} times, the longest {Counter(renewed).most_common(3)}")
