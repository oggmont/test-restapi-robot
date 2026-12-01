"""Then steps: what the last response must be.

Paths are JMESPath into the JSON body: ``owner.username``, ``items[].track.track_id``,
``error.details[0].field``; ``@`` is the whole body. Values compare as text, so ``42`` equals
``"42"``, ``true`` a JSON ``true`` and ``null`` a JSON ``null``.

Status first, then error code, then shape (§3 rule 5). ``error.message`` is never asserted.
"""

from __future__ import annotations

import re
from typing import Any
from urllib.parse import parse_qsl

import jmespath
from robot.api.deco import keyword
from robot.libraries.BuiltIn import BuiltIn

from .. import checks, schemas
from ..checks import as_list, same, text, texts
from ..http import ApiResponse
from .context import Context


class AssertionKeywords:
    def __init__(self, ctx: Context) -> None:
        self.ctx = ctx

    @property
    def last(self) -> ApiResponse:
        return self.ctx.last

    def _find(self, path: str) -> Any:
        return self.last.find(path)

    def _list(self, path: str) -> list[Any]:
        found = self._find(path)
        if found is None:
            return []
        assert isinstance(found, list), f"{path} must be a list, is {found!r}"
        return found

    # -- status and errors -----------------------------------------------------------------------

    @keyword("the API answers ${status:\\d{3}}")
    def answers(self, status: str) -> None:
        """The status code is ``status``."""
        assert self.last.status == int(status), f"Expected {status}, got {self.last.describe()}"

    @keyword("the API answers ${status:\\d{3}} ${code:[a-z]\\w*}")
    def answers_error(self, status: str, code: str) -> None:
        """The status is ``status`` and ``error.code`` is ``code`` (the envelope is checked on every response)."""
        self.answers(status)
        actual = self._find("error.code")
        assert actual == code, f"error.code must be {code!r}, was {actual!r}: {self.last.text[:500]}"

    @keyword("the API answers one of ${statuses}")
    def answers_one_of(self, statuses: str) -> int:
        """The status is one of a comma-separated list; returns it (for open questions such as Q-T-05)."""
        allowed = [int(s) for s in as_list(statuses)]
        assert self.last.status in allowed, f"Expected one of {allowed}, got {self.last.describe()}"
        return self.last.status

    @keyword("the error names the field ${field:[^\\s,]+}")
    def names_field(self, field: str) -> None:
        checks.assert_named_fields(self._find("error") or {}, [field])

    @keyword("the error names the fields ${fields}")
    def names_fields(self, fields: str) -> None:
        checks.assert_named_fields(self._find("error") or {}, as_list(fields))

    # -- shape -----------------------------------------------------------------------------------

    @keyword("the body matches the ${name} schema")
    def matches_schema(self, name: str) -> None:
        """JSON Schema (draft 2020-12) ``lib/runlist/schemas/<name>.json``; lists every violation."""
        schemas.validate(name, self.last.json)

    @keyword("the body has ${path:[^\\s]+}")
    def has(self, path: str) -> None:
        """``path`` is present and not null."""
        assert self._find(path) is not None, f"{path} must be present and not null: {self.last.text[:500]}"

    @keyword("the body has no ${path:[^\\s]+}")
    def has_no(self, path: str) -> None:
        """The key is absent (``my_access``, ``owner.email``); in a list, absent from every element."""
        parent_path, _, key = path.rpartition(".")
        parent = self._find(parent_path) if parent_path else self.last.json
        for obj in parent if isinstance(parent, list) else [parent]:
            assert not (isinstance(obj, dict) and key in obj), f"{path} must be absent: {obj}"

    @keyword("the page echoes limit ${limit:\\d+} and offset ${offset:\\d+}")
    def paged(self, limit: str, offset: str) -> None:
        """§6 paged list: ``items`` array, ``limit``/``offset`` echo the request, ``total ≥ len(items)``,
        ``len(items) ≤ limit``."""
        body = self.last.json
        items = body.get("items")
        assert isinstance(items, list), f"items must be an array: {body}"
        assert body.get("limit") == int(limit), f"limit must echo {limit}, was {body.get('limit')}"
        assert body.get("offset") == int(offset), f"offset must echo {offset}, was {body.get('offset')}"
        assert body.get("total", 0) >= len(items), f"total {body.get('total')} < {len(items)} items"
        assert len(items) <= int(limit), f"{len(items)} items > limit {limit}"

    @keyword("the page is empty")
    def empty_page(self) -> None:
        """``items`` is ``[]`` and, where the list has one, ``total`` is 0."""
        body = self.last.json
        assert body.get("items") == [], f"items must be [], was {body.get('items')}"
        if "total" in body:
            assert body["total"] == 0, f"total must be 0, was {body['total']}"

    # -- values ----------------------------------------------------------------------------------

    @keyword("the value of ${path} is ${expected}")
    def value_is(self, path: str, expected: Any) -> None:
        actual = self._find(path)
        assert same(actual, expected), f"{path} must be {text(expected)}, was {text(actual)}"

    @keyword("the value of ${path} is not ${other}")
    def value_is_not(self, path: str, other: Any) -> None:
        actual = self._find(path)
        assert actual is not None and not same(actual, other), f"{path} must differ from {other!r}, was {actual!r}"

    @keyword("the value of ${path} is at most ${limit:-?\\d+}")
    def at_most(self, path: str, limit: str) -> None:
        actual = self._find(path)
        assert isinstance(actual, int) and actual <= int(limit), f"{path} must be ≤ {limit}, was {actual!r}"

    @keyword("the value of ${path} is at least ${limit:-?\\d+}")
    def at_least(self, path: str, limit: str) -> None:
        actual = self._find(path)
        assert isinstance(actual, int) and actual >= int(limit), f"{path} must be ≥ {limit}, was {actual!r}"

    @keyword("the value of ${path} matches ${pattern}")
    def value_matches(self, path: str, pattern: str) -> None:
        actual = self._find(path)
        assert isinstance(actual, str) and re.search(pattern, actual), f"{path} must match {pattern!r}, was {actual!r}"

    @keyword("the value of ${path} is a UUID")
    def is_uuid(self, path: str) -> None:
        self.value_matches(path, checks.UUID.pattern)

    @keyword("the value of ${path} contains ${part}")
    def value_contains(self, path: str, part: str) -> None:
        actual = self._find(path)
        assert part in text(actual), f"{path} must contain {part!r}, was {actual!r}"

    # -- lists -----------------------------------------------------------------------------------

    @keyword("the list ${path} contains ${value}")
    def list_contains(self, path: str, value: Any) -> None:
        found = texts(self._list(path))
        assert text(value) in found, f"{path} must contain {value!r}; it has {found}"

    @keyword("the list ${path} does not contain ${value}")
    def list_lacks(self, path: str, value: Any) -> None:
        found = texts(self._list(path))
        assert text(value) not in found, f"{path} must not contain {value!r}; it has {found}"

    @keyword("the list ${path} contains all of ${values}")
    def list_contains_all(self, path: str, values: Any) -> None:
        found = texts(self._list(path))
        missing = [v for v in texts(as_list(values)) if v not in found]
        assert not missing, f"{path} must contain {missing}; it has {found}"

    @keyword("the list ${path} is ${values}")
    def list_is(self, path: str, values: Any) -> None:
        """Exactly these values, in this order (comma-separated or a list)."""
        found = texts(self._list(path))
        wanted = texts(as_list(values))
        assert found == wanted, f"{path} must be {wanted}, was {found}"

    @keyword("the list ${path} has ${count:\\d+} items")
    def list_has(self, path: str, count: str) -> None:
        found = self._list(path)
        assert len(found) == int(count), f"{path} must have {count} items, has {len(found)}: {found}"

    @keyword("the list ${path} has at most ${count:\\d+} items")
    def list_has_at_most(self, path: str, count: str) -> None:
        found = self._list(path)
        assert len(found) <= int(count), f"{path} must have at most {count} items, has {len(found)}"

    @keyword("the list ${path} is not empty")
    def list_not_empty(self, path: str) -> None:
        assert self._list(path), f"{path} must not be empty: {self.last.text[:300]}"

    @keyword("the list ${path} holds distinct values")
    def distinct(self, path: str) -> None:
        found = texts(self._list(path))
        assert len(found) == len(set(found)), f"{path} must hold distinct values: {found}"

    @keyword("the list ${path} has ${first} before ${second}")
    def before(self, path: str, first: Any, second: Any) -> None:
        """Relative order: robust when other tests add elements to a shared list."""
        found = texts(self._list(path))
        a, b = text(first), text(second)
        assert a in found and b in found, f"{path} must contain {a!r} and {b!r}: {found}"
        assert found.index(a) < found.index(b), f"{path}: {a!r} must come before {b!r}: {found}"

    @keyword("every item has ${key} equal to ${value}")
    def every_item(self, key: str, value: Any) -> None:
        self.every_item_of("items", key, value)

    @keyword("every item of ${path} has ${key} equal to ${value}")
    def every_item_of(self, path: str, key: str, value: Any) -> None:
        """Every element has ``key`` equal to ``value`` (an empty list fails: nothing was checked)."""
        items = self._list(path)
        assert items, f"{path} is empty: nothing to check"
        wrong = [i for i in items if not same(jmespath.search(key, i), value)]
        assert not wrong, f"every {path} element must have {key}={value!r}; these don't: {wrong[:3]}"

    @keyword("every item matches ${expression}")
    def every_item_matches(self, expression: str) -> None:
        """Every element of ``items`` makes the JMESPath ``expression`` true:
        ``contains(artists, 'Daft Punk') || album.artist_slug == 'daft-punk'``."""
        items = self._list("items")
        assert items, "items is empty: nothing to check"
        wrong = [i for i in items if not jmespath.search(expression, i)]
        assert not wrong, f"every item must match {expression!r}; these don't: {wrong[:2]}"

    @keyword("every item has the keys ${keys}")
    def every_item_has_keys(self, keys: str) -> None:
        self.every_item_of_has_keys("items", keys)

    @keyword("every item of ${path} has the keys ${keys}")
    def every_item_of_has_keys(self, path: str, keys: str) -> None:
        items = self._list(path)
        assert items, f"{path} is empty: nothing to check"
        for key in as_list(keys):
            lacking = [i for i in items if key not in i]
            assert not lacking, f"every {path} element must have {key!r}; this doesn't: {lacking[0]}"

    @keyword("the item with ${key:\\S+} ${value} has ${field:\\S+} equal to ${expected}")
    def item_has(self, key: str, value: Any, field: str, expected: Any) -> None:
        """The element of ``items`` whose ``key`` is ``value`` exists and has ``field`` = ``expected``."""
        self.item_of_has("items", key, value, field, expected)

    @keyword("the item of ${path} with ${key:\\S+} ${value} has ${field:\\S+} equal to ${expected}")
    def item_of_has(self, path: str, key: str, value: Any, field: str, expected: Any) -> None:
        items = self._list(path)
        match = [i for i in items if same(jmespath.search(key, i), value)]
        assert match, f"no element of {path} has {key}={value!r}: {[jmespath.search(key, i) for i in items]}"
        actual = jmespath.search(field, match[0])
        assert same(actual, expected), f"{path}[{key}={value}].{field} must be {text(expected)}, was {text(actual)}"

    @keyword("the item with ${key:\\S+} ${value} has ${field:\\S+} set")
    def item_has_set(self, key: str, value: Any, field: str) -> None:
        """The element of ``items`` whose ``key`` is ``value`` has ``field`` present and not null."""
        match = [i for i in self._list("items") if same(jmespath.search(key, i), value)]
        assert match, f"no element of items has {key}={value!r}"
        assert jmespath.search(field, match[0]) is not None, f"items[{key}={value}].{field} must be set: {match[0]}"

    @keyword("the values of ${path} are in ${order:ascending|descending} order")
    def sorted_values(self, path: str, order: str) -> None:
        """Sorted (text accent- and case-insensitive), nulls last."""
        checks.assert_sorted(self._list(path), descending=order == "descending", what=path)

    @keyword("the items are ordered by ${keys}")
    def ordered_by(self, keys: str) -> None:
        """The items are ordered by the keys (``disc_number, track_number``)."""
        names = as_list(keys)
        tuples = [tuple(jmespath.search(k, i) for k in names) for i in self._list("items")]
        assert tuples == sorted(tuples), f"items must be ordered by {names}: {tuples}"

    @keyword("some page of the list holds ${value} in ${path}")
    def some_page_holds(self, value: Any, path: str) -> None:
        """Pages through the list the last request read (same caller, 100 per page) until one page
        has ``value`` at ``path``: for long lists such as the albums of a genre."""
        caller, request_path = self.ctx.last_request or (None, "")
        base, _, query = request_path.partition("?")
        params = {k: v for k, v in parse_qsl(query, keep_blank_values=True) if k not in ("limit", "offset")}
        offset, total = 0, None
        while total is None or offset < total:
            page = self.ctx.client.send("GET", base, caller=caller, params={**params, "limit": 100, "offset": offset})
            page.expect(200)
            if text(value) in texts(page.find(path) or []):
                return
            total = page.json.get("total", 0)
            offset += 100
        raise AssertionError(f"no page of {base} has {value!r} at {path} (read {total} items)")

    @keyword("the API answers 422 or an empty page")
    def unknown_filter(self) -> None:
        """Q-T-05: an unknown filter value is refused (``422``) or matches nothing (``200``, ``[]``).
        The answer is recorded as the tag ``q-t-05:<status>``, to settle the question in the design."""
        status = self.last.status
        BuiltIn().set_tags(f"q-t-05:{status}")
        if status == 200:
            assert self.last.json.get("items") == [], f"a 200 must have no items: {self.last.text[:300]}"
        else:
            assert status == 422, f"must be 422, or 200 with no items; was {self.last.describe()}"

    # -- playlist entries ------------------------------------------------------------------------

    @keyword("the entries are ${tracks}")
    def entries_are(self, tracks: Any) -> None:
        """The entries hold exactly these track IDs in this order, at positions 1..n (PLT-12)."""
        items = self._list("items")
        self.list_is("items[].track.track_id", tracks)
        checks.assert_positions(items)

    @keyword("the playlist ${playlist} holds ${tracks}")
    def playlist_holds(self, playlist: Any, tracks: Any) -> None:
        """Read the entries as the playlist's owner (without replacing the last response) and check
        them: these track IDs, this order, positions 1..n."""
        ref = playlist if hasattr(playlist, "owner") else None
        reader = ref.owner if ref else self.ctx.data.users["owner"]
        items = reader.api.playlists.entries(int(str(playlist)))
        found = texts(i["track"]["track_id"] for i in items)
        wanted = texts(as_list(tracks))
        assert found == wanted, f"playlist {playlist} must hold {wanted}, holds {found}"
        checks.assert_positions(items)

    # -- headers ---------------------------------------------------------------------------------

    @keyword("the header ${name:\\S+} is ${value}")
    def header_is(self, name: str, value: str) -> None:
        actual = self.last.header(name)
        assert actual == value, f"header {name} must be {value!r}, was {actual!r}"

    @keyword("the header ${name:\\S+} matches ${pattern}")
    def header_matches(self, name: str, pattern: str) -> None:
        actual = self.last.header(name) or ""
        assert re.search(pattern, actual), f"header {name} must match {pattern!r}, was {actual!r}"

    @keyword("the header ${name:\\S+} contains ${part}")
    def header_contains(self, name: str, part: str) -> None:
        actual = self.last.header(name) or ""
        assert part in actual, f"header {name} must contain {part!r}, was {actual!r}"

    @keyword("the header ${name:\\S+} is absent")
    def header_absent(self, name: str) -> None:
        assert self.last.header(name) is None, f"header {name} must not be sent, was {self.last.header(name)!r}"

    @keyword("the Location header ends with ${suffix}")
    def location(self, suffix: str) -> None:
        """``Location`` (absolute or relative) ends with ``suffix``."""
        actual = self.last.header("Location")
        assert actual and actual.endswith(str(suffix)), f"Location must end with {suffix!r}, was {actual!r}"

    @keyword("the ETag differs from ${etag}")
    def etag_changed(self, etag: str) -> None:
        now = self.last.header("ETag")
        assert now, "the response must carry an ETag"
        assert now != etag, f"the ETag must change after a write; still {now}"

    # -- tokens ----------------------------------------------------------------------------------

    @keyword("the access token is a JWT for ${username}")
    def jwt_for(self, username: Any, ttl: int = 900) -> None:
        """T-AUTH-01-H4: header ``alg`` HS256; claims present; ``exp − iat`` = ttl; ``preferred_username``."""
        header, claims = checks.jwt_parts(self._find("access_token"))
        assert header.get("alg") == "HS256", f"alg must be HS256: {header}"
        missing = [c for c in ("sub", "iss", "aud", "iat", "nbf", "exp", "jti") if c not in claims]
        assert not missing, f"claims missing: {missing} in {claims}"
        assert claims["exp"] - claims["iat"] == int(ttl), f"exp − iat must be {ttl}: {claims}"
        assert claims.get("preferred_username") == str(username), f"preferred_username must be {username}: {claims}"

    @keyword("the value of ${path} is a JWT")
    def is_jwt(self, path: str) -> None:
        checks.jwt_parts(self._find(path))

    @keyword("the genre tree holds every genre once")
    def tree_distinct(self) -> None:
        seen = checks.tree_ids(self.last.json)
        dupes = sorted({i for i in seen if seen.count(i) > 1})
        assert not dupes, f"genre_ids appear more than once: {dupes}"

    # -- values for later steps (not Gherkin) ----------------------------------------------------

    @keyword
    def response_value(self, path: str) -> Any:
        """The value at ``path`` of the last response, to use in a later step."""
        return self._find(path)

    @keyword
    def response_header(self, name: str) -> str | None:
        return self.last.header(name)

    @keyword
    def response_status(self) -> int:
        return self.last.status
