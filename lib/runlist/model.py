"""The test data objects (API-Test-Design.md §4): users, playlists, the catalog, sign-up accounts.

They format as the design's placeholders in Robot: ``${OWNER}`` is the username, ``${OWNER.token}``
a valid access token, ``${PL_PUBLIC}`` the playlist ID, ``${PL_FRESH.etag}`` its *current* ETag,
``${CATALOG.t1}`` a track ID. Users and playlists serialize to plain dicts, so the run's shared data
can be handed from the process that created it to the other pabot processes.
"""

from __future__ import annotations

import logging
import time
from collections.abc import Callable
from dataclasses import asdict, dataclass
from typing import Any

from .config import TOKEN_MAX_AGE_S
from .services import Api

log = logging.getLogger("runlist")

PLAYLIST_LIMIT = 20
FAVORITE_LIMIT = 5
MISSING_ID = 999999999
STALE_ETAG = '"999999"'
BAD_TOKEN = "not-a-jwt"
NIL_UUID = "00000000-0000-0000-0000-000000000000"


class TestUser:
    """A user the suite signed up (or the configured admin), logged in.

    ``token`` logs in again before the 15-minute expiry, so long runs never send a stale token
    (§3 rule 8). ``str(user)`` is the username.
    """

    def __init__(
        self, api: Api, username: str, password: str, user_id: int, tokens: dict[str, Any], logged_in_at: float
    ) -> None:
        self._api = api
        self.username = username
        self.password = password
        self.user_id = user_id
        self._tokens = tokens
        self._logged_in_at = logged_in_at
        self.deleted = False

    @classmethod
    def sign_up(cls, api: Api, username: str, password: str, **fields: Any) -> TestUser:
        api.account.sign_up(username, password, **fields)
        return cls.login(api, username, password)

    @classmethod
    def login(cls, api: Api, username: str, password: str) -> TestUser:
        tokens = api.auth.login(username, password)
        me = api.client.send("GET", "/me", caller=_Bearer(tokens["access_token"])).expect(200).json
        return cls(api, username, password, me["user_id"], tokens, time.time())

    # -- what tests read -------------------------------------------------------------------------

    @property
    def token(self) -> str:
        if time.time() - self._logged_in_at > TOKEN_MAX_AGE_S:
            self.relogin()
        return self._tokens["access_token"]

    @property
    def refresh(self) -> str:
        """The refresh token of the current session."""
        return self._tokens["refresh_token"]

    @property
    def email(self) -> str:
        return f"{self.username}@example.com"

    @property
    def tampered_token(self) -> str:
        """A valid access token with its last 4 characters changed: a bad signature (U3)."""
        token = self.token
        tail = "".join("A" if c != "A" else "B" for c in token[-4:])
        return token[:-4] + tail

    @property
    def api(self) -> Api:
        return self._api.as_(self)

    # -- actions ---------------------------------------------------------------------------------

    def relogin(self) -> TestUser:
        self._tokens = self._api.auth.login(self.username, self.password)
        self._logged_in_at = time.time()
        return self

    def new_session(self) -> dict[str, Any]:
        """Another, independent login (a second session); this one is left as it is."""
        return self._api.auth.login(self.username, self.password)

    def delete(self) -> bool:
        """``DELETE /me``. True when the account is gone (``401``: gone already)."""
        if self.deleted:
            return True
        status = self.api.account.delete().status
        self.deleted = status in (204, 401)
        return self.deleted

    # -- serialization ---------------------------------------------------------------------------

    def to_state(self) -> dict[str, Any]:
        return {
            "username": self.username,
            "password": self.password,
            "user_id": self.user_id,
            "tokens": self._tokens,
            "logged_in_at": self._logged_in_at,
        }

    @classmethod
    def from_state(cls, api: Api, state: dict[str, Any]) -> TestUser:
        return cls(api, state["username"], state["password"], state["user_id"], state["tokens"], state["logged_in_at"])

    def __str__(self) -> str:
        return self.username

    def __repr__(self) -> str:
        return f"TestUser({self.username})"


class _Bearer:
    def __init__(self, token: str) -> None:
        self.token = token

    def __str__(self) -> str:
        return "a new session"


@dataclass(eq=False)
class PlaylistRef:
    """A playlist the suite created. ``str(ref)`` is its ID: ``/playlists/${PL_PUBLIC}``."""

    id: int
    name: str
    owner: TestUser
    share_token: str | None = None

    @property
    def etag(self) -> str:
        """The current ETag, read as the owner each time (versions are opaque: never computed)."""
        return self.owner.api.playlists.etag(self.id)

    @property
    def weak_etag(self) -> str:
        """``W/"<version>"``: a weak tag, refused with ``412`` (PL-25, P3)."""
        return f"W/{self.etag}"

    def to_state(self) -> dict[str, Any]:
        return {"id": self.id, "name": self.name, "owner": self.owner.username, "share_token": self.share_token}

    def __str__(self) -> str:
        return str(self.id)


@dataclass(frozen=True)
class Catalog:
    """Catalog rows the tests use, resolved once per run by stable keys (§4.4): IDs change with
    the seed, slugs don't."""

    album_id: int
    label_slug: str
    tracks: tuple[int, ...]
    song_id: int
    person_id: int
    genre_id: int
    other_genre_id: int
    many: tuple[int, ...]
    band: str = "the-beatles"
    band2: str = "pink-floyd"
    solo: str = "jose-jose"
    album_slug: str = "abbey-road"

    @classmethod
    def resolve(cls, api: Api) -> Catalog:
        album = api.catalog.get(f"/artists/{cls.band}/albums/{cls.album_slug}")
        album_tracks = api.catalog.get(f"/albums/{album['album_id']}/tracks")["items"]
        members = api.catalog.get(f"/artists/{cls.band}/members")["items"]
        person = next((m["person_id"] for m in members if m["name"] == "George Harrison"), None)
        if person is None:
            raise AssertionError(f"George Harrison isn't a member of {cls.band}: the seed changed")
        many: list[int] = []
        while len(many) < 21:
            for item in api.catalog.get("/tracks/random", limit=25)["items"]:
                if item["track_id"] not in many:
                    many.append(item["track_id"])
        genres = api.catalog.get("/genres")
        return cls(
            album_id=album["album_id"],
            label_slug=album["label"]["slug"],
            tracks=tuple(t["track_id"] for t in album_tracks[:5]),
            song_id=album_tracks[1]["song_id"],
            person_id=person,
            genre_id=(rock := _find_genre(genres, "Rock")),
            other_genre_id=next(g["genre_id"] for g in genres if g["genre_id"] != rock),
            many=tuple(many[:21]),
        )

    # ${CATALOG.t1} Come Together, ${CATALOG.t2} Something, …
    t1 = property(lambda self: self.tracks[0])
    t2 = property(lambda self: self.tracks[1])
    t3 = property(lambda self: self.tracks[2])
    t4 = property(lambda self: self.tracks[3])
    t5 = property(lambda self: self.tracks[4])

    @property
    def t123(self) -> list[int]:
        """``[t1, t2, t3]``: the content of every fixture playlist."""
        return list(self.tracks[:3])

    @property
    def t_many(self) -> list[int]:
        """21 distinct track IDs: one more than a playlist may hold."""
        return list(self.many)

    def to_state(self) -> dict[str, Any]:
        return asdict(self)

    @classmethod
    def from_state(cls, state: dict[str, Any]) -> Catalog:
        return cls(**{**state, "tracks": tuple(state["tracks"]), "many": tuple(state["many"])})


def _find_genre(nodes: list[dict[str, Any]], name: str) -> int:
    for node in nodes:
        if node["name"] == name:
            return node["genre_id"]
        found = _find_genre(node.get("children") or [], name)
        if found:
            return found
    return 0


@dataclass
class Account:
    """Credentials for a sign-up a test sends itself (T-ACC-01). Deleted after the test if created."""

    username: str
    password: str

    @property
    def email(self) -> str:
        return f"{self.username}@example.com"

    def __str__(self) -> str:
        return self.username


@dataclass
class CatalogRow:
    """A catalog row an admin test created (``${ARTIST}`` is its ID). The API can't delete catalog
    rows: they stay until ``make stack-reset``; their names contain the run ID."""

    id: int
    name: str
    slug: str | None = None

    def __str__(self) -> str:
        return str(self.id)


@dataclass
class FavoritesAtLimit:
    """A user with 5 favorites: ``${FULL.user}``, ``${FULL.favorites}[0]``, ``${FULL.spare}``."""

    user: TestUser
    favorites: list[PlaylistRef]
    spare: PlaylistRef


class Cleanup:
    """A stack of undo actions, run newest first. Best effort: a failure is logged, never raised,
    so cleanup can't fail a test that passed (or hide why it failed)."""

    def __init__(self) -> None:
        self._undo: list[tuple[str, Callable[[], Any]]] = []

    def defer(self, what: str, action: Callable[[], Any]) -> None:
        self._undo.append((what, action))

    def __len__(self) -> int:
        return len(self._undo)

    def run(self) -> list[str]:
        """Run every action; returns what couldn't be undone."""
        failed: list[str] = []
        while self._undo:
            what, action = self._undo.pop()
            try:
                if action() is False:
                    failed.append(what)
            except Exception as e:  # noqa: BLE001 - cleanup is best effort by design
                failed.append(f"{what}: {e}")
        return failed
