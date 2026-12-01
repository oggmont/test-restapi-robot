#!/usr/bin/env python3
"""Markdown summary of a run, and the quality gate.

    uv run python scripts/results-summary.py [reports/output.xml]

Prints totals, results per area, every failure with its message, the known API differences
(docs/FINDINGS.md) and the cases skipped on purpose. In GitHub Actions it also writes the summary to
the run page ($GITHUB_STEP_SUMMARY). Exit code 1 when any test failed (a known difference that
passes again counts as a failure: its tag must be removed), 2 when the output file is missing.
"""

from __future__ import annotations

import os
import sys
from collections import Counter, defaultdict
from pathlib import Path

from robot.api import ExecutionResult, ResultVisitor

AREAS = [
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
]


class Collector(ResultVisitor):
    def __init__(self) -> None:
        self.failed: list[tuple[str, str]] = []
        self.known: list[tuple[str, str, str]] = []
        self.skipped: list[tuple[str, str]] = []
        self.by_area: dict[str, Counter[str]] = defaultdict(Counter)

    def visit_test(self, test) -> None:  # noqa: ANN001 - Robot's model
        tags = set(test.tags)
        area = next((a for a in AREAS if a in tags), "other")
        known = "known-issue" in tags
        status = "KNOWN" if known and test.status == "SKIP" else test.status
        self.by_area[area][status] += 1
        if test.status == "FAIL":
            self.failed.append((test.name, test.message))
        elif status == "KNOWN":
            finding = next((t.upper() for t in tags if t.upper().startswith("F-")), "F-?")
            self.known.append((finding, test.name, test.message))
        elif test.status == "SKIP":
            self.skipped.append((test.name, test.message))


def one_line(text: str, limit: int = 300) -> str:
    text = " ".join(text.split()).replace("|", "\\|")
    return text if len(text) <= limit else text[:limit] + "…"


def main(argv: list[str]) -> int:
    path = Path(argv[0] if argv else "reports/output.xml")
    if not path.is_file():
        print(f"No results at {path}: did the tests run?", file=sys.stderr)
        return 2
    result = ExecutionResult(str(path))
    collector = Collector()
    result.visit(collector)
    total = sum(sum(c.values()) for c in collector.by_area.values())
    passed = sum(c["PASS"] for c in collector.by_area.values())
    elapsed = result.suite.elapsed_time.total_seconds()

    out: list[str] = []
    verdict = "❌ failed" if collector.failed else "✅ passed"
    out.append(f"## Runlist API tests (Robot Framework): {verdict}\n")
    out.append(
        f"**{total}** tests · **{passed}** passed · **{len(collector.failed)}** failed · "
        f"**{len(collector.known)}** known API differences · **{len(collector.skipped)}** skipped · "
        f"{elapsed:.0f} s\n"
    )
    out.append("| Area | Passed | Failed | Known | Skipped |\n|---|---|---|---|---|")
    for area in [*AREAS, "other"]:
        c = collector.by_area.get(area)
        if c:
            out.append(f"| {area} | {c['PASS']} | {c['FAIL']} | {c['KNOWN']} | {c['SKIP']} |")
    if collector.failed:
        out.append("\n### Failures\n\n| Test | Message |\n|---|---|")
        out += [f"| {name} | {one_line(msg)} |" for name, msg in collector.failed]
    if collector.known:
        out.append("\n### Known API differences ([docs/FINDINGS.md](docs/FINDINGS.md))\n")
        out.append("| Finding | Test |\n|---|---|")
        out += [f"| {finding} | {name} |" for finding, name, _ in sorted(collector.known)]
    if collector.skipped:
        out.append("\n### Skipped on purpose\n\n| Test | Why |\n|---|---|")
        out += [f"| {name} | {one_line(msg)} |" for name, msg in collector.skipped]
    text = "\n".join(out) + "\n"
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as fh:
            fh.write(text)
    return 1 if collector.failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
