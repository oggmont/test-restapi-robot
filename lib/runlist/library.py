"""``RunlistLibrary``: the Robot Framework library of the suite, assembled from components.

It is also its own listener, which gives every test, passed or failed:

- **cleanup**: what the test created (fresh users, playlists, sign-ups, anything a request under
  test created) is deleted when the test ends, newest first;
- **known API differences**: a test tagged ``known-issue`` and ``F-nn`` (docs/FINDINGS.md) that
  fails is reported as SKIP with the finding's ID; one that passes FAILS, so the tag gets removed
  once the API is fixed (strict xfail). ``KNOWN_ISSUES=fail`` reports them as plain failures;
- **serial tests**: tests tagged ``serial`` compare a shared counter; they hold a pabot lock, so no
  two of them run at the same time in parallel runs.
"""

from __future__ import annotations

import re
from typing import Any

from robot.api import logger
from robot.libraries.BuiltIn import BuiltIn
from robot.running.context import EXECUTION_CONTEXTS
from robotlibcore import DynamicCore

from .keywords.act import ActKeywords
from .keywords.arrange import ArrangeKeywords
from .keywords.assertions import AssertionKeywords
from .keywords.context import Context
from .keywords.inventory import InventoryKeywords
from .keywords.run import RunKeywords

FINDING = re.compile(r"^F-\d+$", re.IGNORECASE)
FINDINGS_URL = "docs/FINDINGS.md"
SERIAL_LOCK = "runlist-serial"


class RunlistLibrary(DynamicCore):
    """Keywords for testing the Runlist REST API in Gherkin style.

    - *Given* steps arrange data through service objects and delete it after the test.
    - *When* steps send the request under test: ``When the owner sends POST /playlists    json={…}``.
    - *Then* steps check the last response: status, error code, JSON Schema, values, headers.

    Every response is checked against the contract rules of API-Test-Design.md §6 before any step
    sees it. The library refuses to start unless ``BASE_URL`` is the local dev stack.
    """

    ROBOT_LIBRARY_SCOPE = "GLOBAL"
    ROBOT_LISTENER_API_VERSION = 3
    #: Before every other listener (Allure's): they must see a known difference as SKIP, not FAIL.
    ROBOT_LISTENER_PRIORITY = 100

    def __init__(self) -> None:
        self.ctx = Context()
        self.ROBOT_LIBRARY_LISTENER = self
        self._locked = False
        super().__init__(
            [
                RunKeywords(self.ctx),
                ArrangeKeywords(self.ctx),
                ActKeywords(self.ctx),
                AssertionKeywords(self.ctx),
                InventoryKeywords(self.ctx),
            ]
        )

    # -- listener --------------------------------------------------------------------------------

    def start_test(self, data: Any, result: Any) -> None:
        if "serial" in result.tags:
            pabot = _pabotlib()
            if pabot is not None:
                pabot.acquire_lock(SERIAL_LOCK)
                self._locked = True

    def end_test(self, data: Any, result: Any) -> None:
        try:
            for what in self.ctx.end_test():
                logger.warn(f"{result.name}: cleanup couldn't {what}. `make sweep` removes leftovers.")
        finally:
            if self._locked:
                _pabotlib().release_lock(SERIAL_LOCK)
                self._locked = False
        self._known_issue(result)

    def _known_issue(self, result: Any) -> None:
        if "known-issue" not in result.tags or self.ctx.settings.known_issues == "fail" or _dry_run():
            return
        finding = next((t.upper() for t in result.tags if FINDING.match(t)), "F-?")
        if result.failed:
            result.status = "SKIP"
            result.message = f"Known API difference {finding} ({FINDINGS_URL}): {result.message}"
        elif result.passed:
            result.status = "FAIL"
            result.message = (
                f"{finding} doesn't reproduce any more: the API now matches the design. Remove the "
                f"known-issue and {finding} tags from this test and close {finding} in {FINDINGS_URL}."
            )


def _dry_run() -> bool:
    """``robot --dryrun`` checks that every step resolves; nothing runs, so nothing is "known"."""
    context = EXECUTION_CONTEXTS.current
    return bool(context and context.dry_run)


def _pabotlib() -> Any:
    try:
        return BuiltIn().get_library_instance("pabot.PabotLib")
    except RuntimeError:
        return None
