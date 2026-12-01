"""Who and what the tests use (API-Test-Design.md §4), and deleting it all again.

- :class:`RunData` is the run's shared, read-only data: four users, three playlists and the catalog
  lookups (§4.5). One process creates it (pabot's *Run Setup Only Once*); it is handed to the other
  processes as JSON, and the last process deletes it.
- :class:`TestScope` creates what a single test changes (``fresh`` users, ``pl_fresh`` playlists,
  sign-up accounts) and deletes it right after the test, newest first, passed or failed.
- :class:`ResourceTracker` registers the deletion of anything a request *under test* created
  (``POST /playlists``, ``…/copy``, ``POST /users``), even when the API shouldn't have created it.
"""

from __future__ import annotations

import logging
import re
import secrets
from collections.abc import Iterable
from typing import Any

from .http import ApiResponse, Caller
from .model import (
    FAVORITE_LIMIT,
    Account,
    Catalog,
    Cleanup,
    FavoritesAtLimit,
    PlaylistRef,
    TestUser,
)
from .services import Api

log = logging.getLogger("runlist")

ROLES = ("owner", "editor", "viewer", "stranger")


def new_run_id() -> str:
    """``{run}``: 6 random lowercase hex characters, new for each run."""
    return secrets.token_hex(3)


class RunData:
    """The run's shared fixtures (§4.2–4.5). Tests read them; they never change them."""

    def __init__(self, api: Api, run: str, catalog: Catalog | None = None) -> None:
        self.api = api
        self.run = run
        self.password = f"Test-pass-{run}"
        self.catalog = catalog
        self.users: dict[str, TestUser] = {}
        self.playlists: dict[str, PlaylistRef] = {}

    # -- creation (§4.5) -------------------------------------------------------------------------

    @classmethod
    def create(cls, api: Api, run: str | None = None) -> RunData:
        """Sign up the four users, resolve the catalog, create the three playlists and the relations
        between them. On any failure, deletes whatever it already created."""
        data = cls(api, run or new_run_id())
        try:
            api.client.send("GET", "/reference/playlist-roles").expect(200)  # the API is up
            for role in ROLES:
                data.users[role] = TestUser.sign_up(api, f"t{data.run}.{role}", data.password)
            data.catalog = Catalog.resolve(api)
            owner = data.users["owner"]
            for key, name in (("pl_private", "Hidden"), ("pl_public", "Shown"), ("pl_shared", "Shared")):
                created, _ = owner.api.playlists.create(f"{name} {data.run}", data.catalog.t123)
                data.playlists[key] = PlaylistRef(
                    created["playlist_id"], created["name"], owner, created["share_token"]
                )
            owner.api.follows.favorite(data.playlists["pl_public"].id)
            owner.api.collaborators.put(data.playlists["pl_shared"].id, data.users["editor"].username, "editor")
            owner.api.collaborators.put(data.playlists["pl_shared"].id, data.users["viewer"].username, "viewer")
            data.users["editor"].api.follows.follow_user(owner.username)  # editor follows first,
            data.users["stranger"].api.follows.follow_user(owner.username)  # then stranger
        except BaseException:
            data.close()
            raise
        return data

    # -- hand-over between processes -------------------------------------------------------------

    def to_state(self) -> dict[str, Any]:
        return {
            "run": self.run,
            "catalog": self.catalog.to_state() if self.catalog else None,
            "users": {k: u.to_state() for k, u in self.users.items()},
            "playlists": {k: p.to_state() for k, p in self.playlists.items()},
        }

    @classmethod
    def from_state(cls, api: Api, state: dict[str, Any]) -> RunData:
        data = cls(api, state["run"], Catalog.from_state(state["catalog"]))
        data.users = {k: TestUser.from_state(api, u) for k, u in state["users"].items()}
        for key, p in state["playlists"].items():
            data.playlists[key] = PlaylistRef(
                p["id"], p["name"], data.users[p["owner"].split(".")[-1]], p["share_token"]
            )
        return data

    # -- teardown --------------------------------------------------------------------------------

    def close(self) -> list[str]:
        """Delete every user of the run; their playlists, follows and library go with them (§3 rule 7)."""
        cleanup = Cleanup()
        for user in self.users.values():
            cleanup.defer(f"delete user {user}", user.delete)
        return cleanup.run()

    @property
    def missing(self) -> str:
        """``{missing}``: a slug or username that doesn't exist."""
        return f"missing-{self.run}"


class TestScope:
    """Function-scoped data (§4.2 ``fresh``, §4.3 ``pl_fresh``): created for one test, deleted right
    after it, newest first. Names are unique across parallel processes: ``t{run}.f{queue}n{n}``."""

    _counter = 0  # per process; the queue index makes names unique between processes

    def __init__(self, data: RunData, queue: str = "0") -> None:
        self.data = data
        self.queue = re.sub(r"[^0-9]", "", str(queue)) or "0"
        self.cleanup = Cleanup()
        self.actors: dict[str, Caller] = {}

    def unique_name(self, kind: str) -> str:
        """``t{run}.{kind}{queue}n{n}``: unique in this run, across parallel processes."""
        TestScope._counter += 1
        return f"t{self.data.run}.{kind}{self.queue}n{TestScope._counter}"

    def user(self, alias: str = "fresh", **fields: Any) -> TestUser:
        """A new user ``t{run}.f…``, signed up and logged in, known in steps as ``alias``."""
        user = TestUser.sign_up(self.data.api, self.unique_name("f"), self.data.password, **fields)
        self.cleanup.defer(f"delete user {user}", user.delete)
        self.actors[alias] = user
        return user

    def account(self) -> Account:
        """A username nobody has yet, for a sign-up the test sends itself (T-ACC-01). The tracker
        deletes the account after the test if the API created it."""
        return Account(self.unique_name("s"), self.data.password)

    def playlist(self, owner: TestUser, tracks: Iterable[int] | None = None, name: str | None = None) -> PlaylistRef:
        """A private playlist of ``owner`` (default tracks t1, t2, t3)."""
        tracks = self.data.catalog.t123 if tracks is None else [int(t) for t in tracks]
        TestScope._counter += 1
        name = name or f"Fresh {self.data.run} {self.queue}n{TestScope._counter}"
        created, _ = owner.api.playlists.create(name, tracks)
        playlist = PlaylistRef(created["playlist_id"], name, owner, created["share_token"])
        self.cleanup.defer(f"delete playlist {name}", lambda: delete_playlist(playlist))
        return playlist

    def shared_playlist(self, tracks: Iterable[int] | None = None) -> PlaylistRef:
        """``pl_fresh`` of §9.5: owner's, with editor as editor and viewer as viewer."""
        owner, editor, viewer = (self.data.users[r] for r in ("owner", "editor", "viewer"))
        playlist = self.playlist(owner, tracks)
        owner.api.collaborators.put(playlist.id, editor.username, "editor")
        owner.api.collaborators.put(playlist.id, viewer.username, "viewer")
        return playlist

    def fill(self, user: TestUser, count: int) -> None:
        """``user`` creates ``count`` empty playlists (they go with the user)."""
        for i in range(count):
            user.api.playlists.create(f"Filler {self.data.run} {i + 1}")

    def at_favorite_limit(self, alias: str = "fresh") -> FavoritesAtLimit:
        """A fresh user with 5 favorites (5 own playlists, now public) and a 6th, private playlist."""
        user = self.user(alias)
        favorites = []
        for i in range(FAVORITE_LIMIT):
            playlist = self.playlist(user, [], f"Fav {i + 1}")
            user.api.follows.favorite(playlist.id)
            favorites.append(playlist)
        return FavoritesAtLimit(user, favorites, self.playlist(user, [], "Spare"))

    def defer(self, what: str, action: Any) -> None:
        self.cleanup.defer(what, action)

    def close(self) -> list[str]:
        return self.cleanup.run()


def delete_playlist(playlist: PlaylistRef) -> bool:
    if playlist.owner.deleted:
        return True  # went with the account (cascade)
    return playlist.owner.api.playlists.delete(playlist.id).status in (204, 404, 401)


def delete_by_credentials(api: Api, username: str, passwords: Iterable[str]) -> bool:
    """Log in with the first password that works and delete the account (if it exists)."""
    for password in passwords:
        login = api.auth.try_login(username, password)
        if login.status == 200:
            token = login.json["access_token"]
            return api.client.send("DELETE", "/me", caller=_Token(token)).status == 204
    return True  # never created, or already gone


class _Token:
    def __init__(self, token: str) -> None:
        self.token = token


class ResourceTracker:
    """Registers the deletion of whatever a request under test created, from the request and the
    answer alone: a test that creates through the endpoint under test can't leave anything behind,
    not even when the API wrongly accepts a request the test expected it to refuse."""

    PLAYLIST = re.compile(r"/playlists(/\d+/copy)?/?(\?.*)?$")
    USERS = re.compile(r"/users/?(\?.*)?$")

    def __init__(self, api: Api) -> None:
        self.api = api

    def track(self, scope: TestScope, method: str, path: str, caller: Caller, body: Any, response: ApiResponse) -> None:
        if method.upper() != "POST" or response.status != 201:
            return
        clean = path.split("?", maxsplit=1)[0].rstrip("/") or "/"
        if self.PLAYLIST.search(clean) and isinstance(caller, TestUser):
            playlist = PlaylistRef(response.find("playlist_id"), str(response.find("name")), caller)
            scope.defer(f"delete created playlist {playlist.id}", lambda: delete_playlist(playlist))
        elif self.USERS.search(clean) and isinstance(body, dict) and body.get("username"):
            username, password = str(body["username"]), str(body.get("password", ""))
            scope.defer(
                f"delete signed-up user {username}",
                lambda: delete_by_credentials(self.api, username, [password]),
            )
        elif clean.startswith("/admin"):
            log.info("Catalog rows can't be deleted through the API; they stay until `make stack-reset`.")
