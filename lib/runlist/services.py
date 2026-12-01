"""Service objects: the endpoints that setup and cleanup need, grouped by area and bound to a caller.

``Api(client).as_(user).playlists.create(...)``. They exist for *arranging* state: each method
expects success and raises :class:`ApiError` otherwise, so a broken precondition fails as a setup
error, not as a misleading assertion. The requests *under test* are sent by the When steps.
"""

from __future__ import annotations

from collections.abc import Iterable
from typing import Any

from .http import ANON, ApiClient, ApiResponse, Caller


class _Service:
    def __init__(self, api: Api) -> None:
        self._api = api

    def _send(self, method: str, path: str, **kwargs: Any) -> ApiResponse:
        return self._api.client.send(method, path, caller=self._api.caller, **kwargs)


class AuthService(_Service):
    def login(self, username: str, password: str) -> dict[str, Any]:
        """``POST /auth/login`` → the token pair."""
        return self.try_login(username, password).expect(200).json

    def try_login(self, username: str, password: str) -> ApiResponse:
        return self._api.client.send("POST", "/auth/login", json={"username": username, "password": password})


class AccountService(_Service):
    def sign_up(self, username: str, password: str, **fields: Any) -> dict[str, Any]:
        body = {
            "username": username,
            "display_name": fields.pop("display_name", username),
            "email": fields.pop("email", f"{username}@example.com"),
            "password": password,
            **fields,
        }
        return self._api.client.send("POST", "/users", json=body).expect(201).json

    def me(self) -> dict[str, Any]:
        return self._send("GET", "/me").expect(200).json

    def delete(self) -> ApiResponse:
        """``DELETE /me``: cascades to the user's playlists, collaborations, library and follows."""
        return self._send("DELETE", "/me")


class PlaylistService(_Service):
    def create(self, name: str, track_ids: Iterable[int] = ()) -> tuple[dict[str, Any], str]:
        """The created playlist and its ETag."""
        r = self._send("POST", "/playlists", json={"name": name, "track_ids": [int(t) for t in track_ids]})
        r.expect(201)
        return r.json, r.header("ETag") or ""

    def get(self, playlist_id: int) -> ApiResponse:
        return self._send("GET", f"/playlists/{playlist_id}")

    def etag(self, playlist_id: int) -> str:
        """The current version as the ETag to send back in ``If-Match`` (opaque: never computed)."""
        return self.get(playlist_id).expect(200).header("ETag") or ""

    def entries(self, playlist_id: int) -> list[dict[str, Any]]:
        return self._send("GET", f"/playlists/{playlist_id}/tracks", params={"limit": 100}).expect(200).json["items"]

    def delete(self, playlist_id: int) -> ApiResponse:
        return self._send("DELETE", f"/playlists/{playlist_id}")

    def add_tracks(self, playlist_id: int, track_ids: Iterable[int], position: int | None = None) -> dict[str, Any]:
        body: dict[str, Any] = {"track_ids": [int(t) for t in track_ids]}
        if position is not None:
            body["position"] = position
        headers = {"If-Match": self.etag(playlist_id)}
        return self._send("POST", f"/playlists/{playlist_id}/tracks", json=body, headers=headers).expect(201).json

    def owned(self) -> list[dict[str, Any]]:
        r = self._send("GET", "/me/playlists", params={"role": "owner", "limit": 100})
        return r.json.get("items", []) if r.status == 200 else []

    def share_token(self, playlist_id: int) -> str:
        return self.get(playlist_id).expect(200).json["share_token"]


class CollaboratorService(_Service):
    def put(self, playlist_id: int, username: str, role: str) -> dict[str, Any]:
        path = f"/playlists/{playlist_id}/collaborators/{username}"
        return self._send("PUT", path, json={"role": role}).expect(200, 201).json


class FollowService(_Service):
    def favorite(self, playlist_id: int) -> dict[str, Any]:
        return self._send("PUT", f"/me/following/playlists/{playlist_id}").expect(200).json

    def unfavorite(self, playlist_id: int) -> dict[str, Any]:
        return self._send("DELETE", f"/me/following/playlists/{playlist_id}").expect(200).json

    def follow_user(self, username: str) -> None:
        self._send("PUT", f"/me/following/users/{username}").expect(204)

    def follow_artist(self, slug: str) -> None:
        self._send("PUT", f"/me/following/artists/{slug}").expect(204)

    def unfollow_artist(self, slug: str) -> None:
        self._send("DELETE", f"/me/following/artists/{slug}").expect(204)


class LibraryService(_Service):
    def like(self, track_id: int) -> None:
        self._send("PUT", f"/me/tracks/{track_id}").expect(204)

    def save_album(self, album_id: int) -> None:
        self._send("PUT", f"/me/albums/{album_id}").expect(204)


class CatalogService(_Service):
    def get(self, path: str, **params: Any) -> Any:
        return self._send("GET", path, params=params or None).expect(200).json


class AdminService(_Service):
    def create_artist(self, body: dict[str, Any]) -> dict[str, Any]:
        return self._send("POST", "/admin/artists", json=body).expect(201).json

    def create_album(self, body: dict[str, Any]) -> dict[str, Any]:
        return self._send("POST", "/admin/albums", json=body).expect(201).json

    def add_album_tracks(self, album_id: int, tracks: list[dict[str, Any]]) -> dict[str, Any]:
        return self._send("POST", f"/admin/albums/{album_id}/tracks", json={"tracks": tracks}).expect(201).json

    def set_role(self, username: str, role: str) -> dict[str, Any]:
        return self._send("PUT", f"/admin/users/{username}/role", json={"role": role}).expect(200).json


class Api:
    """The API seen by one caller (anonymous unless bound with :meth:`as_`)."""

    def __init__(self, client: ApiClient, caller: Caller | None = None) -> None:
        self.client = client
        self.caller = caller or ANON

    def as_(self, caller: Caller | None) -> Api:
        return Api(self.client, caller)

    @property
    def auth(self) -> AuthService:
        return AuthService(self)

    @property
    def account(self) -> AccountService:
        return AccountService(self)

    @property
    def playlists(self) -> PlaylistService:
        return PlaylistService(self)

    @property
    def collaborators(self) -> CollaboratorService:
        return CollaboratorService(self)

    @property
    def follows(self) -> FollowService:
        return FollowService(self)

    @property
    def library(self) -> LibraryService:
        return LibraryService(self)

    @property
    def catalog(self) -> CatalogService:
        return CatalogService(self)

    @property
    def admin(self) -> AdminService:
        return AdminService(self)
