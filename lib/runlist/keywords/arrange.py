"""Given steps: arrange the state a test needs, through the service objects.

Each step expects success (a broken precondition fails as a setup error, not as a wrong answer of
the endpoint under test) and registers the deletion of what it creates in the test's scope.
"""

from __future__ import annotations

from typing import Any

from robot.api.deco import keyword
from robot.libraries.BuiltIn import BuiltIn

from ..checks import as_list
from ..model import CatalogRow, PlaylistRef, TestUser
from .context import Context


def _set(name: str, value: Any) -> None:
    BuiltIn().set_test_variable(f"${{{name}}}", value)


def _ids(value: Any) -> list[int]:
    if value is None or (isinstance(value, str) and value.strip().lower() in ("", "none", "no tracks")):
        return []
    return [int(v) for v in as_list(value)]


class ArrangeKeywords:
    def __init__(self, ctx: Context) -> None:
        self.ctx = ctx

    # -- users -----------------------------------------------------------------------------------

    @keyword("a fresh user")
    def a_fresh_user(self, **fields: Any) -> TestUser:
        """A new user, signed up and logged in for this test only: ``${FRESH}``, called ``the fresh user``."""
        return self.a_fresh_user_known_as("fresh", **fields)

    @keyword("a fresh user known as ${alias}")
    def a_fresh_user_known_as(self, alias: str, **fields: Any) -> TestUser:
        """A new user known in steps as ``alias`` and as the variable ``${ALIAS}`` (``fresh2`` → ``${FRESH2}``)."""
        user = self.ctx.scope.user(alias, **fields)
        _set(alias.upper(), user)
        return user

    @keyword("a fresh user who owns ${count:\\d+} playlists")
    def a_fresh_user_who_owns(self, count: int) -> TestUser:
        user = self.a_fresh_user()
        self.ctx.scope.fill(user, int(count))
        return user

    @keyword("a fresh user at the favorite limit")
    def at_favorite_limit(self) -> Any:
        """``${FRESH}`` with 5 favorites (``${FULL.favorites}``: own playlists, now public) and a 6th,
        private playlist ``${FULL.spare}``."""
        full = self.ctx.scope.at_favorite_limit()
        _set("FRESH", full.user)
        _set("FULL", full)
        return full

    @keyword("a sign-up account")
    def a_sign_up_account(self) -> Any:
        """``${ACCOUNT}``: a username nobody has (``${ACCOUNT.username}``, ``.email``, ``.password``)."""
        account = self.ctx.scope.account()
        _set("ACCOUNT", account)
        return account

    @keyword("the admin is signed in")
    def the_admin_is_signed_in(self) -> TestUser:
        """``${ADMIN}``: the seed's super user. Skips the test when no admin credentials are set."""
        admin = self.ctx.admin
        _set("ADMIN", admin)
        return admin

    @keyword("${who} is promoted to ${role:curator|listener|admin}")
    def promoted(self, who: Any, role: str) -> None:
        user = self.ctx.user(who)
        self.ctx.admin.api.admin.set_role(user.username, role)

    @keyword("${who} logs in again")
    def logs_in_again(self, who: Any) -> dict[str, Any]:
        """A second, independent session of the user: returns its token pair (``${session.refresh_token}``)."""
        return self.ctx.user(who).new_session()

    # -- playlists -------------------------------------------------------------------------------

    @keyword("a fresh playlist of ${who}")
    def a_fresh_playlist_of(self, who: Any, tracks: Any = "default", name: str | None = None) -> PlaylistRef:
        """A private playlist of ``who`` with t1, t2, t3 (or ``tracks=…``, ``tracks=none``): ``${PL_FRESH}``."""
        owner = self.ctx.user(who)
        track_ids = None if tracks == "default" else _ids(tracks)
        playlist = self.ctx.scope.playlist(owner, track_ids, name)
        _set("PL_FRESH", playlist)
        return playlist

    @keyword("a fresh shared playlist")
    def a_fresh_shared_playlist(self, tracks: Any = "default") -> PlaylistRef:
        """``pl_fresh`` of §9.5: the owner's, editor as editor, viewer as viewer: ``${PL_FRESH}``."""
        playlist = self.ctx.scope.shared_playlist(None if tracks == "default" else _ids(tracks))
        _set("PL_FRESH", playlist)
        return playlist

    @keyword("a fresh public playlist of ${who}")
    def a_fresh_public_playlist_of(self, who: Any, tracks: Any = "default", name: str | None = None) -> PlaylistRef:
        """A playlist of ``who`` that ``who`` favorited, which makes it public (G-01)."""
        playlist = self.a_fresh_playlist_of(who, tracks, name)
        self.ctx.user(who).api.follows.favorite(playlist.id)
        return playlist

    @keyword("${who} adds the tracks ${tracks} to the playlist ${playlist}")
    def adds_tracks(self, who: Any, tracks: Any, playlist: Any, position: int | None = None) -> None:
        self.ctx.user(who).api.playlists.add_tracks(int(str(playlist)), _ids(tracks), position)

    @keyword("${who} makes ${user} ${role:editor|viewer} of the playlist ${playlist}")
    def makes_collaborator(self, who: Any, user: Any, role: str, playlist: Any) -> None:
        self.ctx.user(who).api.collaborators.put(int(str(playlist)), str(self.ctx.user(user)), role)

    # -- library and follows ---------------------------------------------------------------------

    @keyword("${who} likes the tracks ${tracks}")
    def likes_tracks(self, who: Any, tracks: Any) -> None:
        for track in _ids(tracks):
            self.ctx.user(who).api.library.like(track)

    @keyword("${who} likes the track ${track:[^\\s,]+}")
    def likes_track(self, who: Any, track: Any) -> None:
        self.likes_tracks(who, track)

    @keyword("${who} saves the album ${album}")
    def saves_album(self, who: Any, album: Any) -> None:
        self.ctx.user(who).api.library.save_album(int(str(album)))

    @keyword("${who} favorites the playlist ${playlist:[^\\s,]+}")
    def favorites(self, who: Any, playlist: Any) -> None:
        self.ctx.user(who).api.follows.favorite(int(str(playlist)))

    @keyword("${who} favorites the playlists ${playlists}")
    def favorites_all(self, who: Any, playlists: Any) -> None:
        for playlist in as_list(playlists):
            self.favorites(who, playlist)

    @keyword("${who} unfavorites the playlist ${playlist}")
    def unfavorites(self, who: Any, playlist: Any) -> None:
        self.ctx.user(who).api.follows.unfavorite(int(str(playlist)))

    @keyword("${who} follows the user ${user}")
    def follows_user(self, who: Any, user: Any) -> None:
        self.ctx.user(who).api.follows.follow_user(str(user))

    @keyword("${who} follows the artist ${slug}")
    def follows_artist(self, who: Any, slug: Any) -> None:
        user = self.ctx.user(who)
        user.api.follows.follow_artist(str(slug))
        # a run user's follow would outlive the test: undo it (fresh users take theirs with them)
        if user in self.ctx.data.users.values():
            self.ctx.scope.defer(f"unfollow {slug}", lambda: user.api.follows.unfollow_artist(str(slug)))

    @keyword("a fresh user who favorited playlists named ${names}")
    def favorited_in_order(self, names: Any) -> TestUser:
        """``${FRESH}`` owns playlists named ``names`` (comma-separated) and favorited them in that order."""
        user = self.a_fresh_user()
        for name in as_list(names):
            playlist = self.ctx.scope.playlist(user, [], name)
            user.api.follows.favorite(playlist.id)
        return user

    # -- catalog (admin) -------------------------------------------------------------------------

    @keyword("an artist created by the admin")
    def an_artist(self) -> CatalogRow:
        """``${ARTIST}`` (``.id``, ``.name``, ``.slug``). Catalog rows stay until ``make stack-reset``."""
        run = self.ctx.data.run
        n = self.ctx.scope.unique_name("a").split(".")[-1]
        body = {"name": f"Test Artist {run} {n}", "artist_type": "group", "country_code": "MX"}
        created = self.ctx.admin.api.admin.create_artist(body)
        row = CatalogRow(created["artist_id"], created["name"], created.get("slug"))
        _set("ARTIST", row)
        return row

    @keyword("an album created by the admin")
    def an_album(self) -> CatalogRow:
        """``${ALBUM}`` by a new ``${ARTIST}``, studio, one primary genre (Rock)."""
        artist = self.an_artist()
        body = {
            "title": f"Test Album {self.ctx.data.run} {artist.id}",
            "artist_id": artist.id,
            "album_type": "studio",
            "release_date": "2003-11-17",
            "artists": [{"artist_id": artist.id, "role": "main"}],
            "genres": [{"genre_id": self.ctx.data.catalog.genre_id, "is_primary": True}],
        }
        created = self.ctx.admin.api.admin.create_album(body)
        row = CatalogRow(created["album_id"], created["title"])
        _set("ALBUM", row)
        return row
