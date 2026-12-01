"""Pre-run modifier: tags from the case ID and the folder (API-Test-Design.md §7).

    robot --prerunmodifier runlist.modifiers.CaseTags …

``T-PL-01-H1 …`` in ``tests/playlists/`` gets ``happy``, ``p1``, ``playlists`` and ``T-PL-01``; an
``L`` case gets ``limit`` and ``p3``; every other case ``p2``, unless the test names a priority
itself. It runs before ``--include``/``--exclude``, so the derived tags can select tests:
``--include p1``, ``--include playlistsANDhappy``, ``--exclude admin``.
"""

from __future__ import annotations

import re
from pathlib import Path

from robot.api import SuiteVisitor

CASE_ID = re.compile(r"^(?P<endpoint>T-[A-Z]+-\d+)-(?P<letter>[A-Z])(?P<num>\d+)[a-z]?\b|^(?P<cross>X-\d+)[a-z]?\b")
CATEGORY = {
    "H": "happy",
    "U": "unauth",
    "I": "invalid",
    "E": "empty",
    "N": "notfound",
    "F": "forbidden",
    "P": "precondition",
    "C": "conflict",
    "L": "limit",
}
PRIORITIES = ("p1", "p2", "p3")
AREAS = frozenset(
    {
        "auth",
        "account",
        "users",
        "playlists",
        "tracks",
        "collaborators",
        "library",
        "follows",
        "catalog",
        "search",
        "reference",
        "admin",
        "cross",
    }
)


def tags_for(name: str, existing: list[str], area: str | None) -> list[str]:
    """The tags a test named ``name`` gets, given its own tags and its folder's area."""
    added: list[str] = []
    if area:
        added.append(area)
    m = CASE_ID.match(name)
    if not m:
        return added
    explicit = any(t in PRIORITIES for t in existing)
    if m.group("cross"):
        added.append("cross")
        priority = "p2"
    else:
        letter, number = m.group("letter"), m.group("num")
        added += [m.group("endpoint"), CATEGORY[letter]]
        priority = "p1" if (letter, number) == ("H", "1") else "p3" if letter == "L" else "p2"
    if not explicit:
        added.append(priority)
    return added


class CaseTags(SuiteVisitor):
    def start_suite(self, suite) -> None:  # noqa: ANN001 - Robot's model
        area = None
        if suite.source:
            area = next((p for p in Path(suite.source).parts[::-1] if p in AREAS), None)
        for test in suite.tests:
            test.tags.add(tags_for(test.name, list(test.tags), area))

    def visit_test(self, test) -> None:  # noqa: ANN001 - tags are set in start_suite
        pass
