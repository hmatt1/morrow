"""The suite is split over several machines on GitHub. Nothing may be lost by that."""

from __future__ import annotations

import json
import random

import pytest
from parts import TIMES, USUAL, name_of_test, part_to_run, parts_of, times_in

CASES = [f"tools/tests/test_{name}.py::test_it[{number}]" for name in "abcdefg" for number in range(30)] + ["test_h.py::test_alone"]


@pytest.mark.parametrize("count", [1, 2, 6, 500])
def test_every_test_is_in_exactly_one_part(count: int) -> None:
    times = {"tools/tests/test_a.py::test_it": 50.0, "tools/tests/test_b.py::test_it": 0.1, "one/that/is.py::test_gone": 9.0}
    parts = parts_of(CASES, count, times)
    assert len(parts) == count and sorted(case for part in parts for case in part) == sorted(CASES)


def test_every_machine_comes_to_the_same_parts_in_whatever_order_it_finds_them() -> None:
    found = random.Random(1).sample(CASES, len(CASES))
    assert parts_of(found, 6, {}) == parts_of(CASES, 6, {})
    assert set().union(*(part_to_run(found, f"{i}/6") for i in range(1, 7))) == set(CASES)


def test_the_parts_take_about_equally_long() -> None:
    times = json.loads(TIMES.read_text(encoding="utf-8"))
    cases = [f"{test}[{number}]" for test in times for number in range(5)]
    takes = [sum(times.get(name_of_test(case), USUAL) for case in part) for part in parts_of(cases, 6, times)]
    assert max(takes) < 1.1 * min(takes)


@pytest.mark.parametrize("asked", ["7/6", "0/6", "2", "a/b", "1/0", "1/6 "])
def test_a_part_there_is_none_of_is_refused(asked: str) -> None:
    with pytest.raises(ValueError, match="PART must be one of so many"):
        part_to_run(CASES, asked)


def test_times_are_read_from_what_pytest_tells() -> None:
    told = "  12.00s call     a.py::test_x[one thing]\n4.00s setup    a.py::test_x[one thing]\n2.00s call     a.py::test_x[b]\n3 passed"
    assert times_in([told, "1.50s call a.py::test_y\n"]) == {"a.py::test_x": 9.0, "a.py::test_y": 1.5}
