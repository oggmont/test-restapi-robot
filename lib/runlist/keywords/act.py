"""When steps: the requests under test.

    When the owner sends POST /playlists    json={"name": "Sunday ${RUN}", "track_ids": [${CATALOG.t1}]}
    When anon sends POST /auth/login    data={"username":
    When the editor sends PATCH /playlists/${PL_FRESH}    json={"name": "x"}    If-Match=${PL_FRESH.etag}

- ``json=`` takes JSON text (or a dict/list) and sends it as the body; ``data=`` sends raw text as
  ``application/json`` (malformed JSON); ``content_type=`` overrides the type.
- Any other named argument is a request header (``If-Match=…``, ``Accept=…``, ``Origin=…``).
- The response becomes the test's *last response* that the Then steps check; it already passed the
  contract rules (§6). Anything it created is deleted after the test.
"""

from __future__ import annotations

import json as jsonlib
from typing import Any

from robot.api.deco import keyword

from ..http import _UNSET
from .context import Context

METHODS = "GET|POST|PUT|PATCH|DELETE|OPTIONS|HEAD"


class ActKeywords:
    def __init__(self, ctx: Context) -> None:
        self.ctx = ctx

    @keyword(f"${{who}} sends ${{method:{METHODS}}} ${{path}}")
    def sends(
        self,
        who: Any,
        method: str,
        path: str,
        json: Any = _UNSET,
        data: str | None = None,
        content_type: str | None = None,
        **headers: str,
    ) -> Any:
        """Send a request as ``who`` (``the owner``, ``anon``, ``a bad token``, a fresh user's alias)."""
        caller = self.ctx.actor(who)
        body = _parse_json(json)
        sent_headers = {k.replace("_", "-"): str(v) for k, v in headers.items()}
        if content_type:
            sent_headers["Content-Type"] = content_type
        if data is not None and content_type is None:
            sent_headers["Content-Type"] = "application/json"
        response = self.ctx.client.send(
            method,
            str(path),
            caller=caller,
            json=body,
            data=data,
            headers=sent_headers,
        )
        self.ctx.last = response
        self.ctx.last_request = (caller, str(path))
        self.ctx.tracker.track(self.ctx.scope, method, str(path), caller, None if body is _UNSET else body, response)
        return response

    @keyword(f"${{who}} sends a raw ${{method:{METHODS}}} ${{path}}")
    def sends_unchecked(self, who: Any, method: str, path: str, **headers: str) -> Any:
        """Like ``sends``, but the contract rules aren't applied (for answers that carry no JSON on
        purpose, such as a CORS preflight); the Then steps still check what they name."""
        response = self.ctx.client.send(
            method, str(path), caller=self.ctx.actor(who), headers=dict(headers), check_contract=False
        )
        self.ctx.last = response
        return response


def _parse_json(value: Any) -> Any:
    if value is _UNSET or not isinstance(value, str):
        return value
    try:
        return jsonlib.loads(value)
    except ValueError as e:
        raise ValueError(f"json= must be valid JSON (use data= for a malformed body): {e}: {value}") from None
