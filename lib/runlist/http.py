"""The one HTTP client of the suite, and the response object every check works on.

Every response goes through :mod:`contract` before anyone looks at it, and every exchange is written
to the Robot log (request, response, timing) with tokens masked.
"""

from __future__ import annotations

import json as jsonlib
from typing import Any, Protocol

import jmespath
import requests

from . import contract
from .config import Settings

_UNSET: Any = object()


class Caller(Protocol):
    """Anyone who sends requests: a user, an anonymous caller, a raw (bad) token."""

    @property
    def token(self) -> str | None: ...


class Anonymous:
    """No ``Authorization`` header."""

    token = None

    def __str__(self) -> str:
        return "anon"


class RawToken:
    """Sends ``Authorization: Bearer <value>`` as given: a bad, tampered or deleted account's token."""

    def __init__(self, value: str, label: str = "a raw token") -> None:
        self.token = value
        self.label = label

    def __str__(self) -> str:
        return self.label


ANON = Anonymous()


class ApiError(AssertionError):
    """A setup or cleanup request got an answer it didn't expect."""


class ApiResponse:
    """A received response: status, headers, body, and JMESPath lookups into the JSON body."""

    def __init__(self, raw: requests.Response) -> None:
        self.raw = raw
        self.status = raw.status_code
        self.headers = raw.headers
        self.text = raw.text
        self._json: Any = _UNSET

    @property
    def request_line(self) -> str:
        return f"{self.raw.request.method} {self.raw.request.url}"

    @property
    def json(self) -> Any:
        if self._json is _UNSET:
            try:
                self._json = self.raw.json()
            except ValueError as e:
                raise AssertionError(f"Expected a JSON body from {self.request_line}, got: {self.text[:300]!r}") from e
        return self._json

    def find(self, path: str) -> Any:
        """The value at a JMESPath (``items[].track.track_id``); ``@`` or ``$`` is the whole body."""
        return self.json if path in ("", "@", "$") else jmespath.search(path, self.json)

    def header(self, name: str) -> str | None:
        return self.headers.get(name)

    def describe(self, limit: int = 800) -> str:
        body = self.text if len(self.text) <= limit else self.text[:limit] + "…"
        return f"{self.request_line} → {self.status}: {body}"

    def expect(self, *statuses: int) -> ApiResponse:
        """``self`` when the status is one of ``statuses``; else :class:`ApiError` (setup only)."""
        if self.status not in statuses:
            raise ApiError(f"{self.describe()} (expected {' or '.join(map(str, statuses))})")
        return self


class ApiClient:
    """Sends requests to the dev API. Paths are relative to ``BASE_URL`` (``/playlists``) unless
    they start with ``http`` or with ``/api`` (then relative to the origin, for X-04)."""

    def __init__(self, settings: Settings) -> None:
        self.settings = settings
        self.base_url = settings.base_url
        self.session = requests.Session()
        self.session.headers.update({"Accept": "application/json", "User-Agent": "runlist-robot-tests"})

    def url(self, path: str) -> str:
        if path.startswith("http"):
            return path
        if path.startswith("/api/"):
            return f"{self.settings.origin}{path}"
        return f"{self.base_url}{path}"

    def send(
        self,
        method: str,
        path: str,
        *,
        caller: Caller | None = None,
        json: Any = _UNSET,
        data: str | bytes | None = None,
        params: dict[str, Any] | None = None,
        headers: dict[str, str] | None = None,
        check_contract: bool = True,
    ) -> ApiResponse:
        sent_headers = dict(headers or {})
        token = caller.token if caller is not None else None
        if token:
            sent_headers["Authorization"] = f"Bearer {token}"
        kwargs: dict[str, Any] = {"headers": sent_headers, "params": params, "timeout": self.settings.timeout_s}
        if json is not _UNSET:
            kwargs["json"] = json
        if data is not None:
            kwargs["data"] = data.encode("utf-8") if isinstance(data, str) else data
            sent_headers.setdefault("Content-Type", "application/json")
        raw = self.session.request(method.upper(), self.url(path), **kwargs)
        response = ApiResponse(raw)
        _log_exchange(response, caller)
        if check_contract:
            found = contract.violations(response.status, response.headers, response.text)
            if found:
                listed = "\n  - ".join(found)
                raise contract.ContractViolation(
                    f"Contract rule broken by {response.request_line} → {response.status}:\n  - {listed}\n"
                    f"Body: {response.text[:1500]}"
                )
        return response

    def close(self) -> None:
        self.session.close()


def _mask(value: str) -> str:
    return value if len(value) < 16 else f"{value[:7]}…{value[-6:]}"


def _log_exchange(response: ApiResponse, caller: Caller | None) -> None:
    """One collapsible entry per exchange in log.html (at DEBUG: headers and full bodies)."""
    try:
        from robot.api import logger
        from robot.running.context import EXECUTION_CONTEXTS
    except ImportError:  # pragma: no cover - outside Robot
        return
    if EXECUTION_CONTEXTS.current is None:
        return
    request = response.raw.request
    elapsed = int(response.raw.elapsed.total_seconds() * 1000)
    who = str(caller) if caller is not None else "anon"
    logger.info(f"{request.method} {request.url} as {who} → {response.status} ({elapsed} ms)")
    sent = {k: (_mask(v) if k == "Authorization" else v) for k, v in request.headers.items()}
    body = request.body.decode("utf-8", "replace") if isinstance(request.body, bytes) else request.body
    logger.debug(f"Request headers: {jsonlib.dumps(sent, indent=2)}\nRequest body: {_shorten(body)}")
    received = dict(response.headers)
    logger.debug(f"Response headers: {jsonlib.dumps(received, indent=2)}\nResponse body: {_shorten(response.text)}")


def _shorten(text: str | None, limit: int = 4000) -> str:
    if not text:
        return "(none)"
    if len(text) <= limit:
        try:
            return jsonlib.dumps(jsonlib.loads(text), indent=2, ensure_ascii=False)
        except ValueError:
            return text
    return text[:limit] + f"… ({len(text)} characters)"
