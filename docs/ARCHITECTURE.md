# Architecture

How the suite is built and why. For running it see [RUNNING.md](RUNNING.md); for adding cases, [WRITING-TESTS.md](WRITING-TESTS.md).

## Layers

```mermaid
flowchart TB
    subgraph robot["Robot Framework (tests/, resources/)"]
        T["Test suites<br/>tests/&lt;area&gt;/*.robot<br/>Gherkin: Given / When / Then"]
        R["runlist.resource<br/>run lifecycle (Start / Finish The Run)"]
    end
    subgraph lib["Python framework (lib/runlist/)"]
        L["RunlistLibrary<br/>DynamicCore + listener"]
        K["Keyword components<br/>Arrange · Act · Assertions · Run · Inventory"]
        C["Context<br/>settings · client · run data · test scope · last response"]
        D["Domain objects<br/>TestUser · PlaylistRef · Catalog · Account"]
        S["Service objects<br/>Auth · Account · Playlists · Collaborators · Follows · Library · Catalog · Admin"]
        H["ApiClient<br/>requests · logging · contract check"]
        V["contract.py · schemas/ · checks.py"]
    end
    API[("Dev API<br/>localhost:8081")]
    T --> R --> L
    T --> L
    L --> K --> C
    C --> D --> S --> H
    K --> H
    H --> V
    H --> API
```

| Layer | Files | Job |
|---|---|---|
| Tests | `tests/<area>/*.robot` | One suite per endpoint (or a small group), one test per design case, named by its ID. Gherkin steps only. |
| Resource | `resources/runlist.resource` | Imports the library and PabotLib; the run's setup and teardown. |
| Library | `lib/runlist/library.py` | `RunlistLibrary`, assembled from keyword components with PythonLibCore's `DynamicCore`. Also a listener: cleanup, known issues, serial locks. |
| Keyword components | `lib/runlist/keywords/` | `arrange.py` (Given), `act.py` (When), `assertions.py` (Then), `run.py` (lifecycle), `inventory.py` (data-driven targets). Each is a small class over the shared `Context`. |
| Domain | `model.py`, `data.py` | Test data as objects: users that keep their tokens fresh, playlist references, the catalog resolved by slug, a cleanup stack, the run's data, a per-test scope, a resource tracker. |
| Services | `services.py` | The endpoints setup needs, grouped by area and bound to a caller: `api.as_(owner).playlists.create(...)`. They expect success; a broken precondition is a setup error, not a wrong answer. |
| HTTP | `http.py` | One `requests` session; every exchange logged (tokens masked) and checked against the contract. |
| Contract | `contract.py`, `schemas.py`, `schemas/*.json`, `checks.py` | The rules every response follows (§6, X-12), JSON Schema (draft 2020-12) for every response shape, pure check functions. |
| Settings | `config.py` | Environment → `.env` → defaults; **refuses any non-local `BASE_URL`**. |
| Tags | `modifiers.py` | Pre-run modifier: tags from the case ID and folder (`happy`, `p1`, `playlists`, `T-PL-01`). |

## Design decisions

**Gherkin over a small step vocabulary.** Robot strips `Given/When/Then/And/But`, so a test reads like the design's table row and runs as keywords. Three kinds of steps keep tests uniform:

- *Given* arranges through service objects: `Given a fresh shared playlist`, `And the fresh user likes the track ${CATALOG.t1}`.
- *When* sends the request under test with one generic step: `When the owner sends PATCH /playlists/${PL_FRESH}    json={…}    If-Match=${PL_FRESH.etag}`. The request is visible in the test, as in the design.
- *Then* checks the last response: `Then the API answers 412 precondition_failed`, `And the body matches the playlist-detail schema`, `And the value of owner.username is ${OWNER}`.

Embedded arguments carry the data; when two step patterns overlap ("is" / "is not"), Robot picks the more specific one. Custom patterns use `\w` instead of `_` (dynamic libraries normalize underscores in keyword names).

**Objects format as the design's placeholders.** `${OWNER}` is the username, `${OWNER.token}` a token that is always valid (it logs in again after 12 minutes), `${PL_PUBLIC}` the playlist ID, `${PL_FRESH.etag}` its *current* ETag, `${CATALOG.t1}` a track ID. Robot's extended variable syntax calls the properties.

**The contract is checked once, on every response.** `ApiClient.send` runs `contract.violations` before any step sees a response: JSON content type, the error envelope on every 4xx/5xx, no secret fields, ISO-8601 UTC timestamps, `[h:]m:ss` durations, strong integer ETags. No test repeats those checks, and none can forget them.

**JSON Schemas are shared.** `lib/runlist/schemas/` holds the same files (same `$id`s) as the Python and Java suites, so the three suites validate the same contract.

**Cleanup is automatic.** Three mechanisms, so no test has to remember to delete anything:

1. *Run data* (§4.5): four users and three playlists, created once, deleted once at the end with `DELETE /me` (it cascades).
2. *Test scope*: every Given step registers the deletion of what it created; the library's `end_test` listener runs the stack newest first, passed or failed.
3. *Resource tracker*: a `201` to `POST /playlists`, `POST /playlists/{id}/copy` or `POST /users` sent *by a When step* registers the deletion of the created resource, even when the test expected a refusal. Admin catalog rows can't be deleted through the API; they're opt-in, named with the run ID, and `make stack-reset` removes them.

`make sweep` deletes leftover `t<run>.*` users of a run that was killed.

**Parallel runs share one set of run data.** pabot runs suites in separate processes. `Start The Run` uses PabotLib's *Run Setup Only Once*: one process creates the data and shares it as JSON (`Set Parallel Value For Key`); every process restores it into objects and publishes it as global variables; *Run Teardown Only Once* deletes it in the last process. Names of per-test data include pabot's queue index, so processes never collide. Tests that compare a shared counter (an artist's or the owner's followers) are tagged `serial`; the listener holds a pabot lock around each of them. Without pabot, PabotLib falls back to local behavior, so plain `robot` runs work the same.

```mermaid
sequenceDiagram
    participant P1 as pabot process 1
    participant PL as PabotLib server
    participant Pn as pabot process n
    participant A as Dev API
    P1->>PL: Run Setup Only Once (lock)
    P1->>A: sign up 4 users, create 3 playlists, resolve catalog
    P1->>PL: Set Parallel Value For Key (run data as JSON)
    Pn->>PL: wait for the setup, Get Parallel Value For Key
    Pn->>Pn: restore objects, set ${OWNER}, ${PL_PUBLIC}…
    Note over P1,Pn: suites run; each test deletes what it created
    Pn->>PL: Run Teardown Only Once (last process)
    Pn->>A: DELETE /me for every run user
```

**Known API differences are strict expected failures.** A test tagged `known-issue` + `F-nn` keeps asserting the design. The listener turns its failure into SKIP (with the finding's ID), and its *success* into FAIL, so a fixed API is noticed. The listener has `ROBOT_LISTENER_PRIORITY = 100`, so Allure's listener sees the final status. Dry runs are left alone.

**Tags come from case IDs.** The pre-run modifier runs before `--include/--exclude`, so `--include p1`, `--include playlistsANDhappy` or `--exclude known-issue` select by the design's categories. The admin suites also carry `Test Tags    admin` explicitly, because pabot's own suite discovery doesn't apply pre-run modifiers.

**Data-driven cross-cutting tests use Robot templates.** X-01, X-02 and X-08 iterate the §8 inventory (`inventory.py`, published as `@{PROTECTED_ENDPOINTS}`, `@{PUBLIC_ENDPOINTS}`, `@{PAGED_LISTS}`). A templated test runs every row and reports every failing one.

**Dev only, twice.** `Settings.load` raises `NotDevError` (which stops the whole run) for any host but `localhost`, `127.0.0.1`, `::1` or `host.docker.internal`; `scripts/dev-stack.sh` checks too. The self-tests prove the guard refuses Cloud Run URLs.

## Reports

| Report | Where | What |
|---|---|---|
| Robot log and report | `reports/log.html`, `reports/report.html` | Every step, every request and response (headers and bodies at DEBUG, tokens masked), statistics by tag. |
| Allure 3 | `reports/allure-report/index.html` (`make report`) | Trends, categories (known API differences, product errors), grouping by suite. |
| Summary | `make summary`, the GitHub run page | Markdown table by area, failures, known differences, skips; the quality gate's exit code. |
| xUnit | `reports/xunit.xml` | For tools that read JUnit XML. |
| Step reference | `reports/keywords/` (`make keywords`) | Libdoc of every Given/When/Then step. |
