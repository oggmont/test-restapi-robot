"""Pure checks on JSON values, shared by the Then steps. Each raises ``AssertionError`` with a
message that names what was expected and what came back. No HTTP, no Robot: unit-testable."""

from __future__ import annotations

import base64
import json
import re
import unicodedata
from collections.abc import Iterable
from typing import Any

JWT = re.compile(r"^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$")
UUID = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")


def as_list(value: Any) -> list[Any]:
    """``"1, 2,3"`` → ``["1", "2", "3"]``; a list stays a list; ``None``/``""`` → ``[]``."""
    if value is None:
        return []
    if isinstance(value, str):
        return [v.strip() for v in value.split(",") if v.strip()]
    if isinstance(value, Iterable):
        return list(value)
    return [value]


def texts(values: Iterable[Any]) -> list[str]:
    return [text(v) for v in values]


def text(value: Any) -> str:
    """JSON-ish text for comparisons: ``True`` → ``true``, ``None`` → ``null``, ``42`` → ``42``."""
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "true" if value else "false"
    return str(value)


def same(actual: Any, expected: Any) -> bool:
    """Compare as text, so ``42 == "42"``, ``True == "true"`` and ``None == "null"``."""
    if expected is None:
        return actual is None
    return text(actual) == text(expected)


def collate(value: str) -> str:
    """Accent- and case-insensitive sort key: ``Ébano`` sorts as ``ebano``."""
    return unicodedata.normalize("NFKD", value).encode("ascii", "ignore").decode().casefold()


def assert_sorted(values: list[Any], *, descending: bool = False, as_text: bool = True, what: str = "values") -> None:
    """Sorted (text: accent- and case-insensitive), nulls last."""
    keyed = [collate(v) if as_text and isinstance(v, str) else v for v in values]
    nulls_last = [v for v in keyed if v is not None] + [v for v in keyed if v is None]
    assert keyed == nulls_last, f"{what}: nulls must come last: {values}"
    present = [v for v in keyed if v is not None]
    order = "descending" if descending else "ascending"
    assert present == sorted(present, reverse=descending), f"{what} must be sorted {order}: {values}"


def assert_positions(items: list[dict[str, Any]]) -> None:
    """Playlist entries sit at positions 1..n with no gaps (PLT-12)."""
    positions = [i.get("position") for i in items]
    assert positions == list(range(1, len(positions) + 1)), f"positions must be 1..n without gaps: {positions}"


def assert_named_fields(error: dict[str, Any], fields: Iterable[str]) -> None:
    """``error.details[].field`` names each field (``track_ids`` also matches ``track_ids[0]``)."""
    named = [d.get("field", "") for d in error.get("details") or []]
    for wanted in fields:
        assert any(f == wanted or re.match(rf"^{re.escape(wanted)}[\[.]", f) for f in named), (
            f"error.details must name the field {wanted!r}; it names {named}: {error}"
        )


def tree_ids(nodes: list[dict[str, Any]], key: str = "genre_id", children: str = "children") -> list[Any]:
    found: list[Any] = []
    for node in nodes:
        found.append(node[key])
        found += tree_ids(node.get(children) or [], key, children)
    return found


def jwt_parts(token: str) -> tuple[dict[str, Any], dict[str, Any]]:
    """Header and claims of a JWT, decoded without checking the signature."""
    assert isinstance(token, str) and JWT.match(token), f"not a JWT (three Base64URL parts): {str(token)[:40]!r}"
    header, claims, _ = token.split(".")
    return _b64(header), _b64(claims)


def _b64(part: str) -> dict[str, Any]:
    return json.loads(base64.urlsafe_b64decode(part + "=" * (-len(part) % 4)))
