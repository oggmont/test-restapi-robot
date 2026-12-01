"""The state the keyword components share within one Robot process."""

from __future__ import annotations

from typing import Any

from robot.libraries.BuiltIn import BuiltIn

from ..checks import JWT
from ..config import Settings
from ..data import ResourceTracker, RunData, TestScope
from ..http import ANON, ApiClient, ApiResponse, Caller, RawToken
from ..model import BAD_TOKEN, TestUser
from ..services import Api

ANON_NAMES = frozenset({"anon", "anonymous", "an anonymous caller", "nobody", "a caller without a token"})


class Context:
    """Settings, the HTTP client, the run's data, the current test's scope and its last response."""

    def __init__(self) -> None:
        self.settings = Settings.load()  # refuses anything but the local dev stack
        self.client = ApiClient(self.settings)
        self.api = Api(self.client)
        self.tracker = ResourceTracker(self.api)
        self._data: RunData | None = None
        self._scope: TestScope | None = None
        self._last: ApiResponse | None = None
        self.last_request: tuple[Caller, str] | None = None
        self._admin: TestUser | None = None

    # -- run data --------------------------------------------------------------------------------

    @property
    def data(self) -> RunData:
        if self._data is None:
            raise RuntimeError("No run data: the suite setup (tests/__init__.robot) didn't run 'Start The Run'.")
        return self._data

    @data.setter
    def data(self, value: RunData | None) -> None:
        self._data = value

    @property
    def has_data(self) -> bool:
        return self._data is not None

    # -- the current test ------------------------------------------------------------------------

    @property
    def scope(self) -> TestScope:
        """The current test's scope, created on first use and closed when the test ends."""
        if self._scope is None:
            queue = BuiltIn().get_variable_value("${PABOTQUEUEINDEX}", "0")
            self._scope = TestScope(self.data, str(queue))
        return self._scope

    def end_test(self) -> list[str]:
        """Delete what the test created (newest first); forget its last response."""
        scope, self._scope, self._last = self._scope, None, None
        return scope.close() if scope else []

    @property
    def last(self) -> ApiResponse:
        if self._last is None:
            raise AssertionError("No response yet: a When step must send a request first.")
        return self._last

    @last.setter
    def last(self, response: ApiResponse) -> None:
        self._last = response

    # -- who sends -------------------------------------------------------------------------------

    @property
    def admin(self) -> TestUser:
        """The seed's super user (``APP_ADMIN_*``), logged in once per process. Never deleted."""
        if not self.settings.has_admin:
            BuiltIn().skip("The admin tests need APP_ADMIN_USERNAME and APP_ADMIN_PASSWORD (see .env.example).")
        if self._admin is None:
            self._admin = TestUser.login(self.api, self.settings.admin_username, self.settings.admin_password)
        return self._admin

    def actor(self, who: Any) -> Caller:
        """``the owner``, ``anon``, ``fresh2``, ``a bad token``, or a user object itself."""
        if who is None:
            return ANON
        if not isinstance(who, str):
            if hasattr(who, "token"):
                return who
            raise ValueError(f"Not a caller: {who!r}")
        name = who.strip()
        lowered = name.lower()
        if lowered in ANON_NAMES:
            return ANON
        if lowered == "a bad token":
            return RawToken(BAD_TOKEN, "a bad token")
        if lowered == "a tampered token":
            return RawToken(self.data.users["owner"].tampered_token, "a tampered token")
        if JWT.match(name):
            return RawToken(name, "a token")
        bare = lowered.removeprefix("the ").removesuffix(" user").strip()
        if self._scope is not None and (bare in self._scope.actors or lowered in self._scope.actors):
            return self._scope.actors.get(bare) or self._scope.actors[lowered]
        if bare in self.data.users:
            return self.data.users[bare]
        if bare == "admin":
            return self.admin
        for user in [*self.data.users.values(), *(self._scope.actors.values() if self._scope else [])]:
            if str(user) == name:
                return user
        raise ValueError(
            f"Unknown caller {who!r}. Use owner, editor, viewer, stranger, admin, anon, a bad token, "
            f"a tampered token, or an alias given to a fresh user in this test."
        )

    def user(self, who: Any) -> TestUser:
        caller = self.actor(who)
        if not isinstance(caller, TestUser):
            raise ValueError(f"{who!r} must be a signed-up user here")
        return caller
