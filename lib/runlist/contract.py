"""The rules every response follows (API-Test-Design.md §6 and X-12).

:class:`ApiClient` checks them on every response the suite receives, from the test steps and from
setup alike, so no test repeats them:

- a body is ``application/json``; a ``204`` has none;
- every ``4xx``/``5xx`` body is the error envelope (``schemas/error.json``);
- no body contains ``password``, ``password_hash`` or ``auth_subject``;
- ``*_at`` timestamps are ISO 8601 UTC (GEN-05) and ``duration`` is ``[h:]m:ss`` (GEN-07);
- an ``ETag`` is a strong, quoted integer version.
"""

from __future__ import annotations

import json
import re
from collections.abc import Mapping
from typing import Any

from . import schemas

TIMESTAMP = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$")
DURATION = re.compile(r"^(\d+:)?\d{1,2}:\d{2}$")
ETAG = re.compile(r'^"\d+"$')
SECRET_FIELDS = frozenset({"password", "password_hash", "auth_subject"})
#: 406 means the client refused JSON, so the server can't send the envelope.
NO_ENVELOPE = frozenset({406})


class ContractViolation(AssertionError):
    """A response broke one of the rules every response follows."""


def violations(status: int, headers: Mapping[str, str], body: str) -> list[str]:
    """Every rule the response breaks; empty when it follows them all."""
    found: list[str] = []
    etag = headers.get("ETag")
    if etag is not None and not ETAG.match(etag):
        found.append(f'ETag must match "<integer>" but was {etag}')
    if status == 204:
        if body:
            found.append("204 must have no body")
        return found
    if status in NO_ENVELOPE:
        return found
    if not body:
        if status >= 400:
            found.append("an error must have the error envelope as its body, but it had no body")
        return found
    content_type = headers.get("Content-Type", "")
    if not content_type.startswith("application/json"):
        found.append(f"Content-Type must be application/json but was {content_type or '(none)'}")
        return found
    try:
        tree = json.loads(body)
    except ValueError as e:
        found.append(f"body is not valid JSON: {e}")
        return found
    if status >= 400:
        found += [f"error envelope: {e}" for e in schemas.errors("error", tree)]
    _walk(tree, "$", found)
    return found


def _walk(node: Any, path: str, found: list[str]) -> None:
    if isinstance(node, dict):
        for name, value in node.items():
            child = f"{path}.{name}"
            if name in SECRET_FIELDS:
                found.append(f"secret field must never be sent: {child}")
            if name.endswith("_at") and isinstance(value, str) and not TIMESTAMP.match(value):
                found.append(f"timestamp must be ISO 8601 UTC (GEN-05): {child} = {value!r}")
            if name == "duration" and isinstance(value, str) and not DURATION.match(value):
                found.append(f"duration must be [h:]m:ss (GEN-07): {child} = {value!r}")
            _walk(value, child, found)
    elif isinstance(node, list):
        for i, item in enumerate(node):
            _walk(item, f"{path}[{i}]", found)
