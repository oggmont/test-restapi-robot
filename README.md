# test-restapi-robot

Automated tests of the **Runlist REST API** ([restapi-spring-runlist](https://github.com/oggmont/restapi-spring-runlist)) in **Robot Framework**, written in **Gherkin**, built from the test design in [design-system-runlist/API-Test-Design.md](https://github.com/oggmont/design-system-runlist/blob/main/API-Test-Design.md).

- **All 74 endpoints and the cross-cutting rules**: 536 design cases, 533 automated, 3 skipped on purpose (unreachable with today's seed, each visible in the report). 542 tests, **about 70 seconds** on 4 parallel processes.
- **Gherkin that reads like the design**: one test per case, named by its design ID (`T-PL-01-H1`), Given / When / Then steps over a small vocabulary.
- **Every response is validated**: JSON Schema (draft 2020-12) for each response shape, plus the contract rules on every single response (error envelope, JSON content type, no secret fields, timestamp, duration and ETag formats).
- **Dev only.** The suite refuses to start unless the API is on this machine. It never touches prod.
- **Leaves nothing behind.** Each test deletes what it created, including what the API created by mistake; each run deletes every user it signed up.
- **Known API differences are tracked, not hidden**: tagged with their finding ([docs/FINDINGS.md](docs/FINDINGS.md)), reported as skipped, and turned red the day the API is fixed.
- **A manual GitHub Actions pipeline** with its own throwaway stack, and the same pipeline **locally** (`make pipeline`, or the workflow file itself with `act`). Robot log/report, Allure 3, and a summary on the run page.

## Stack

Python 3.13 · [uv](https://docs.astral.sh/uv/) · Robot Framework 7.5 · [pabot](https://pabot.org) (parallel runs, PabotLib) · [PythonLibCore](https://github.com/robotframework/PythonLibCore) · requests · jsonschema + referencing · JMESPath · allure-robotframework + Allure 3 · [Robocop](https://robocop.dev) (lint and format) · ruff · yamllint · actionlint · GitHub Actions · act

## Quick start

Needs uv, Docker, and the two sibling repos (`../db-postgresql-runlist`, `../restapi-spring-runlist`). Node.js only for the Allure report.

```bash
make install      # .venv from uv.lock (uv installs Python 3.13 if needed)
make env          # .env: BASE_URL + admin credentials copied from the API's .env
make stack-up     # dev stack in Docker (reused if it's already running)
make test         # all but the opt-in admin tests, in parallel
make serve        # Allure report; Robot's own is reports/log.html
```

`make help` lists every command. [docs/RUNNING.md](docs/RUNNING.md) covers selection, settings, CI and troubleshooting.

| Command | Runs |
|---|---|
| `make smoke` | p1: the happy path of every endpoint |
| `make regression` | p1 + p2 |
| `make test` | everything except `admin` |
| `make green` | everything except `admin` and the known API differences |
| `make full` | everything, `admin` included |
| `make area AREA=playlists` | one area |
| `make one CASE=T-PL-01-H1` | one case |
| `make pipeline` | the CI pipeline on this machine: checks, self-tests, stack, tests, reports, summary, quality gate |
| `make act` | the GitHub workflow itself, locally, with act |

## A test

```robot
T-PLT-03-H1 Append
    Given a fresh shared playlist
    VAR    ${etag}    ${PL_FRESH.etag}
    When the owner sends POST /playlists/${PL_FRESH}/tracks    json={"track_ids": [${CATALOG.t4}]}    If-Match=${etag}
    Then the API answers 201
    And the body matches the tracks-added schema
    And the ETag differs from ${etag}
    And the value of added[0].added_by is ${OWNER}
    And the playlist ${PL_FRESH} holds ${CATALOG.t1}, ${CATALOG.t2}, ${CATALOG.t3}, ${CATALOG.t4}
```

`a fresh shared playlist` is created for this test (owner's, with the run's editor and viewer) and deleted after it; `${PL_FRESH.etag}` is its current version; `${CATALOG.t4}` was resolved by slug at the start of the run. The tag modifier gives the test `happy`, `p1`, `tracks` and `T-PLT-03` from its ID and folder, and the client has already checked the response against the contract rules. [docs/WRITING-TESTS.md](docs/WRITING-TESTS.md) lists every step.

## How it's built

A Python framework (`lib/runlist/`) under a Robot resource:

- **Settings** with the dev-only guard; one **HTTP client** that logs every exchange (tokens masked) and checks every response against the **contract** and the **JSON Schemas**.
- **Domain objects**: users that log in again before their token expires, playlist references, the catalog resolved by slug.
- **Service objects** per API area for arranging data; a **test scope** and a **resource tracker** that delete everything after each test.
- **`RunlistLibrary`**, assembled from keyword components (Given, When, Then, run lifecycle, inventory) with PythonLibCore, and its own listener for cleanup, known API differences and serial locks.
- A **pre-run modifier** that tags each test from its case ID, so `--include p1` or `--include playlistsANDhappy` select by the design's categories.
- **pabot** runs suites in parallel; PabotLib creates the run's data once and shares it with every process.

[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) explains each part and why.

## Pipeline

**GitHub Actions**, manual only: *Actions → API tests → Run workflow*, or `gh workflow run api-tests.yml -f include=p1`. It checks out the database and the API at the refs you choose, starts them in Docker inside the runner with throwaway secrets, runs lint, a dry run, the coverage check and the framework's self-tests, then the API tests against `localhost`, and publishes the reports as an artifact and a summary on the run page. Failures fail the run; the known API differences don't (unless `fail_on_known_issues`). Details: [RUNNING.md › The pipeline in GitHub Actions](docs/RUNNING.md#the-pipeline-in-github-actions).

**Locally**: `make pipeline` runs the same steps against your dev stack; `make act` runs the workflow file in a container. See [RUNNING.md › The pipeline on your machine](docs/RUNNING.md#the-pipeline-on-your-machine).

## What the tests found

The suite asserts the design, so where the API differs a test fails on purpose and is tracked as a known issue instead of being bent to the API. It found ten such differences, from a misnamed field to wrong-type paging parameters answering `422` instead of `400`, each written up in [docs/FINDINGS.md](docs/FINDINGS.md) with the request, the answer and the document it contradicts. Nine have since been fixed in the API or settled in the design; one is still open (F-04: anonymous calls to unknown routes get `401`).

## Layout

```
.
├── pyproject.toml, uv.lock       dependencies; ruff and Robocop settings
├── Makefile                      every command; make help
├── config/common.args            options every robot / pabot run shares
├── robot.toml                    paths for the RobotCode IDE extension
├── allurerc.mjs                  Allure 3 report settings
├── .env.example                  settings template (.env is git-ignored)
├── .github/workflows/api-tests.yml   the manual pipeline
├── resources/runlist.resource    the library, PabotLib and the run's lifecycle
├── tests/                        the suites: one per endpoint or small group, one test per design case
│   ├── __init__.robot            run setup and teardown
│   ├── auth/ account/ users/ playlists/ tracks/ collaborators/
│   ├── library/ follows/ catalog/ search/ reference/ admin/
│   └── cross/                    X-01 … X-12 (data-driven over the §8 inventory)
├── lib/runlist/                  the framework (installed editable into .venv)
│   ├── library.py                RunlistLibrary: components + listener
│   ├── keywords/                 arrange (Given), act (When), assertions (Then), run, inventory, context
│   ├── config.py                 settings + dev-only guard
│   ├── http.py, services.py      HTTP client and response; service objects per area
│   ├── model.py, data.py         users, playlists, catalog; run data, test scope, resource tracker
│   ├── contract.py, checks.py    the rules every response follows; pure checks
│   ├── schemas.py, schemas/      JSON Schemas (draft 2020-12) and their registry
│   ├── inventory.py              §8 endpoints and the paged lists, as data
│   └── modifiers.py              tags from case IDs
├── selftest/                     the framework's own tests (no API)
├── scripts/
│   ├── dev-stack.sh              start / check / stop / reset the dev stack, sweep leftovers
│   ├── pipeline.sh               the pipeline's steps, locally
│   ├── results-summary.py        Markdown summary + quality gate (output.xml)
│   └── coverage.py               design case IDs → tests (docs/COVERAGE.md)
└── docs/
```

## Documentation

| Document | For |
|---|---|
| [docs/RUNNING.md](docs/RUNNING.md) | Running locally and in CI, settings, reports, cleanup, troubleshooting |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | How the framework is built and why |
| [docs/WRITING-TESTS.md](docs/WRITING-TESTS.md) | Adding or changing a test case; every step |
| [docs/FINDINGS.md](docs/FINDINGS.md) | Where the API differs from the design; answers to its open questions |
| [docs/COVERAGE.md](docs/COVERAGE.md) | Every design case and the test that covers it (generated) |

## Related repositories

| Repo | Role |
|---|---|
| [design-system-runlist](https://github.com/oggmont/design-system-runlist) | API-Design.md (contract), API-Test-Design.md (the cases these tests implement) |
| [restapi-spring-runlist](https://github.com/oggmont/restapi-spring-runlist) | The API under test |
| [db-postgresql-runlist](https://github.com/oggmont/db-postgresql-runlist) | Its PostgreSQL database and seed |
| [test-restapi-python](https://github.com/oggmont/test-restapi-python) | The same design in Python (pytest, Tavern) |
| [test-restapi-java](https://github.com/oggmont/test-restapi-java) | The same design in Java (JUnit, REST Assured) |
