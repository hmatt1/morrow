"""The suite is split over several machines on GitHub. Nothing may be lost by that."""

from __future__ import annotations

import json
import random

import pytest
from parts import TIMES, part_to_run, parts_of, takes_about, times_in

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
    takes = [sum(takes_about(case, times) for case in part) for part in parts_of(times, 6, times)]
    assert max(takes) < 1.1 * min(takes)


def test_a_case_that_takes_far_longer_than_others_of_its_test_counts_as_what_it_takes() -> None:
    told = "90.00s call a.py::test_x[slow]\n0.50s call a.py::test_x[b]\n" + "".join(f"30.00s call b.py::test_y[{i}]\n" for i in range(3))
    times = times_in([told])
    assert times["a.py::test_x[slow]"] == 90 and times["a.py::test_x"] == 0.5
    (one, other) = parts_of([*times, "a.py::test_x[b]"], 2, times)
    assert "a.py::test_x[slow]" in one and not any("test_y" in case for case in one) and sum("test_y" in case for case in other) == 3


@pytest.mark.parametrize("asked", ["7/6", "0/6", "2", "a/b", "1/0", "1/6 "])
def test_a_part_there_is_none_of_is_refused(asked: str) -> None:
    with pytest.raises(ValueError, match="PART must be one of so many"):
        part_to_run(CASES, asked)


def test_times_are_read_from_what_pytest_tells() -> None:
    told = "  12.00s call     a.py::test_x[one thing]\n4.00s setup    a.py::test_x[one thing]\n2.00s call     a.py::test_x[b]\n3 passed"
    by_github = "Tests (5)\tRun uv run pytest\t2027-01-02T00:28:10.8948538Z 1.50s call     a.py::test_y\n"
    assert times_in([told, by_github]) == {"a.py::test_x": 2.0, "a.py::test_x[one thing]": 16.0, "a.py::test_y": 1.5}
