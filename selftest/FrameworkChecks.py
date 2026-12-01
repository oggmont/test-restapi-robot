"""Keywords for the framework's self-tests: they exercise lib/runlist without an API."""

from __future__ import annotations

import json
from typing import Any

from robot.api.deco import keyword, library

from runlist import checks, contract, schemas
from runlist.config import NotDevError, Settings, assert_dev
from runlist.modifiers import tags_for


@library(scope="SUITE")
class FrameworkChecks:
    def __init__(self) -> None:
        self._problems: list[str] = []
        self._tags: list[str] = []

    # -- the dev-only guard ----------------------------------------------------------------------

    @keyword("the base URL ${url} is refused")
    def refused(self, url: str) -> None:
        try:
            assert_dev(url)
        except NotDevError:
            return
        raise AssertionError(f"{url} must be refused: it isn't the local dev stack")

    @keyword("the base URL ${url} is accepted")
    def accepted(self, url: str) -> None:
        assert_dev(url)

    @keyword("settings with BASE_URL ${url} can't be loaded")
    def settings_refused(self, url: str) -> None:
        try:
            Settings.load(env={"BASE_URL": url}, dotenv=None)
        except NotDevError:
            return
        raise AssertionError(f"Settings.load must refuse {url}")

    @keyword("the admin password never shows in the settings' text")
    def password_hidden(self) -> None:
        settings = Settings.load(env={"APP_ADMIN_USERNAME": "admin", "APP_ADMIN_PASSWORD": "s3cr3t-value"})
        assert "s3cr3t-value" not in repr(settings), repr(settings)

    # -- the contract rules ----------------------------------------------------------------------

    @keyword("a ${status:\\d+} response with headers ${headers} and body ${body} is checked")
    def check_response(self, status: str, headers: str, body: str) -> None:
        self._problems = contract.violations(int(status), json.loads(headers), body)

    @keyword("the contract finds no problem")
    def no_problem(self) -> None:
        assert not self._problems, self._problems

    @keyword("the contract finds a problem with ${part}")
    def a_problem(self, part: str) -> None:
        assert any(part in p for p in self._problems), f"expected a problem with {part!r}: {self._problems}"

    # -- schemas ---------------------------------------------------------------------------------

    @keyword("every schema is a valid draft 2020-12 schema")
    def schemas_valid(self) -> None:
        for name in schemas.names():
            schemas.validator(name)  # check_schema + every $ref resolves through the registry

    @keyword("the body ${body} matches the ${name} schema")
    def matches(self, body: str, name: str) -> None:
        schemas.validate(name, json.loads(body))

    @keyword("the body ${body} doesn't match the ${name} schema")
    def mismatches(self, body: str, name: str) -> None:
        assert schemas.errors(name, json.loads(body)), f"{body} must not match {name}"

    # -- tags ------------------------------------------------------------------------------------

    @keyword("the case ${name} in the folder ${area} is tagged")
    def tagged(self, name: str, area: str, existing: Any = ()) -> None:
        self._tags = tags_for(name, list(existing or ()), None if area == "none" else area)

    @keyword("its tags are ${tags}")
    def tags_are(self, tags: str) -> None:
        assert sorted(self._tags) == sorted(checks.as_list(tags)), self._tags

    # -- checks ----------------------------------------------------------------------------------

    @keyword("${values} sort as ${order:ascending|descending}")
    def sorts(self, values: str, order: str) -> None:
        checks.assert_sorted(checks.as_list(values), descending=order == "descending")

    @keyword("${values} don't sort as ${order:ascending|descending}")
    def doesnt_sort(self, values: str, order: str) -> None:
        try:
            checks.assert_sorted(checks.as_list(values), descending=order == "descending")
        except AssertionError:
            return
        raise AssertionError(f"{values} must not count as sorted {order}")

    @keyword("positions ${positions} are contiguous: ${expected:yes|no}")
    def positions(self, positions: str, expected: str) -> None:
        items = [{"position": int(p)} for p in checks.as_list(positions)]
        try:
            checks.assert_positions(items)
            ok = True
        except AssertionError:
            ok = False
        assert ok == (expected == "yes"), f"{positions}: contiguous={ok}"

    @keyword("${actual} and ${expected} compare as the same value")
    def same(self, actual: Any, expected: Any) -> None:
        assert checks.same(_json(actual), expected), f"{actual!r} vs {expected!r}"


def _json(value: Any) -> Any:
    if isinstance(value, str):
        try:
            return json.loads(value)
        except ValueError:
            return value
    return value
