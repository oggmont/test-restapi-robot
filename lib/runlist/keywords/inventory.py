"""The §8 inventory and the paged lists, for the data-driven cross-cutting tests (X-01, X-02, X-08)."""

from __future__ import annotations

from dataclasses import dataclass

from robot.api.deco import keyword

from .. import inventory
from .context import Context


@dataclass(frozen=True)
class Target:
    """One endpoint or list with its path filled in from the run's data."""

    id: str
    method: str
    path: str
    caller: str = "anon"

    def __str__(self) -> str:
        return f"{self.id} {self.method} {self.path}"


class InventoryKeywords:
    def __init__(self, ctx: Context) -> None:
        self.ctx = ctx

    @keyword
    def protected_endpoints(self) -> list[Target]:
        """Every §8 endpoint whose auth isn't ``–`` (X-01)."""
        return [Target(e.id, e.method, e.path) for e in inventory.PROTECTED]

    @keyword
    def public_endpoints(self) -> list[Target]:
        """Every §8 endpoint whose auth is ``–`` (X-02)."""
        return [Target(e.id, e.method, e.path) for e in inventory.PUBLIC]

    @keyword
    def paged_lists(self) -> list[Target]:
        """Every paged list (§6), with the caller who reads it (X-08)."""
        return [
            Target(p.name, "GET", inventory.fill(p.path, self.ctx.data), p.caller or "anon")
            for p in inventory.PAGED_LISTS
        ]

    @keyword
    def with_query(self, path: str, query: str) -> str:
        """``/tracks?q=daft`` + ``limit=5`` → ``/tracks?q=daft&limit=5``."""
        if not query:
            return path
        return f"{path}{'&' if '?' in path else '?'}{query}"
