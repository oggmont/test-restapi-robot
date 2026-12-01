"""The run's lifecycle: create the shared data once, hand it to every process, delete it at the end."""

from __future__ import annotations

import json

from robot.api import logger
from robot.api.deco import keyword
from robot.libraries.BuiltIn import BuiltIn

from ..data import RunData
from ..model import BAD_TOKEN, MISSING_ID, NIL_UUID, STALE_ETAG
from .context import Context
from .inventory import InventoryKeywords


class RunKeywords:
    def __init__(self, ctx: Context) -> None:
        self.ctx = ctx

    @keyword
    def check_the_dev_stack_answers(self) -> None:
        """Fail fast, with a hint, when the dev API isn't up."""
        try:
            self.ctx.client.send("GET", "/reference/playlist-roles").expect(200)
        except Exception as e:  # noqa: BLE001 - any failure means the stack isn't usable
            raise AssertionError(
                f"The dev API at {self.ctx.settings.base_url} doesn't answer ({e}). Start it: make stack-up"
            ) from None
        logger.info(f"Dev API answers at {self.ctx.settings.base_url}", also_console=False)

    @keyword
    def create_run_data(self) -> str:
        """§4.5: sign up the run's users, create its playlists, resolve the catalog. Returns the
        data as JSON, to be shared with the other processes (``Set Parallel Value For Key``)."""
        data = RunData.create(self.ctx.api)
        self.ctx.data = data
        logger.console(f"\nRun {data.run}: test data created at {self.ctx.settings.base_url}")
        return json.dumps(data.to_state())

    @keyword
    def use_run_data(self, state: str) -> None:
        """Restore the run's data in this process and publish it as global variables:
        ``${RUN}``, ``${PW}``, ``${OWNER}``…``${STRANGER}``, ``${PL_PRIVATE}``, ``${PL_PUBLIC}``,
        ``${PL_SHARED}``, ``${CATALOG}``, ``${MISSING}``, ``${MISSING_ID}``, ``${STALE}``,
        ``${BAD_TOKEN}``, ``${NIL_UUID}``, ``${ACCESS_TOKEN_TTL}``; and the inventories
        ``@{PROTECTED_ENDPOINTS}``, ``@{PUBLIC_ENDPOINTS}``, ``@{PAGED_LISTS}``."""
        if not state:
            raise AssertionError("No run data was shared: the run setup failed or didn't run.")
        if not self.ctx.has_data:
            self.ctx.data = RunData.from_state(self.ctx.api, json.loads(state))
        data = self.ctx.data
        builtin = BuiltIn()
        values = {
            "RUN": data.run,
            "PW": data.password,
            "CATALOG": data.catalog,
            "MISSING": data.missing,
            "MISSING_ID": MISSING_ID,
            "STALE": STALE_ETAG,
            "BAD_TOKEN": BAD_TOKEN,
            "NIL_UUID": NIL_UUID,
            "BASE_URL": self.ctx.settings.base_url,
            "ACCESS_TOKEN_TTL": self.ctx.settings.access_token_ttl or "",
            **{role.upper(): user for role, user in data.users.items()},
            **{key.upper(): playlist for key, playlist in data.playlists.items()},
        }
        for name, value in values.items():
            builtin.set_global_variable(f"${{{name}}}", value)
        # the §8 inventory, for the data-driven templates (X-01, X-02, X-08)
        inventory = InventoryKeywords(self.ctx)
        builtin.set_global_variable("@{PROTECTED_ENDPOINTS}", *inventory.protected_endpoints())
        builtin.set_global_variable("@{PUBLIC_ENDPOINTS}", *inventory.public_endpoints())
        builtin.set_global_variable("@{PAGED_LISTS}", *inventory.paged_lists())

    @keyword
    def delete_run_data(self) -> None:
        """§3 rule 7: ``DELETE /me`` for every user of the run (cascades to all they own)."""
        if not self.ctx.has_data:
            return
        failed = self.ctx.data.close()
        for what in failed:
            logger.warn(f"Cleanup: couldn't {what}. `make sweep` removes leftovers.")
        logger.console(f"Run {self.ctx.data.run}: test data deleted")
        self.ctx.data = None
