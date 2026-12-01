# Running the tests

Locally, in GitHub Actions, and the pipeline on your machine. Every path leads to the **dev** stack only.

## Requirements

| Tool | For | Install (macOS) |
|---|---|---|
| [uv](https://docs.astral.sh/uv/) | Python 3.13 and the pinned dependencies | `curl -LsSf https://astral.sh/uv/install.sh \| sh` |
| Docker | The dev stack (database + API) | Docker Desktop |
| The sibling repos | The dev stack | `git clone` [db-postgresql-runlist](https://github.com/oggmont/db-postgresql-runlist) and [restapi-spring-runlist](https://github.com/oggmont/restapi-spring-runlist) next to this repo, each with its `.env` |
| Node.js 20+ | The Allure report only | `brew install node` |
| [act](https://github.com/nektos/act) | Running the workflow file locally (optional) | `brew install act` |
| [design-system-runlist](https://github.com/oggmont/design-system-runlist) next to this repo | `make coverage` (optional) | `git clone` |

## First run

```bash
make install      # .venv from uv.lock; uv fetches Python 3.13 if needed
make env          # .env: BASE_URL + the admin credentials copied from ../restapi-spring-runlist/.env
make stack-up     # starts the database and the API in Docker, or reuses them if they answer
make test         # everything but the opt-in admin tests, 4 processes in parallel
make serve        # Allure report; Robot's own: reports/log.html and reports/report.html
```

## Choosing what runs

| Command | Runs |
|---|---|
| `make smoke` | `p1`: every endpoint's first happy path |
| `make regression` | `p1` + `p2` |
| `make test` | everything except `admin` |
| `make green` | everything except `admin` and the known API differences |
| `make full` | everything, `admin` included |
| `make area AREA=playlists` | one area: `auth`, `account`, `users`, `playlists`, `tracks`, `collaborators`, `library`, `follows`, `catalog`, `search`, `reference`, `admin`, `cross` |
| `make admin` / `make serial` | only those tags |
| `make one CASE=T-PL-01-H1` | one case (a prefix also works: `CASE=T-PL-01`) |
| `make selftest` | the framework's self-tests, no API |
| `make dryrun` | checks every step of every test resolves, no API |

Directly, any Robot selection works (tags are case-insensitive; `AND`, `OR`, `NOT`, `*`):

```bash
uv run pabot --processes 4 --pabotlib --argumentfile config/common.args --include playlistsANDhappy tests
uv run robot --argumentfile config/common.args --exclude admin --include "T-PLT-*" tests
uv run robot --argumentfile config/common.args --test "T-ACC-04-H*" tests
```

`config/common.args` holds the shared options (python path, tag modifier, outputs, Allure listener, tag statistics). Use `robot` for a few suites (one process, quicker to start) and `pabot` for many.

## Settings

Environment variables win over `.env`; `.env.example` documents each.

| Variable | Default | |
|---|---|---|
| `BASE_URL` | `http://localhost:8081/api/v1` | Only `localhost`, `127.0.0.1`, `::1`, `host.docker.internal` are accepted. Anything else stops the run before a single request. |
| `APP_ADMIN_USERNAME`, `APP_ADMIN_PASSWORD` | – | The seed's super user, as in the API's `.env`. Without them the admin tests skip themselves. Never commit the password. |
| `KNOWN_ISSUES` | `xfail` | `fail`: the known API differences ([FINDINGS.md](FINDINGS.md)) fail like any test. |
| `APP_JWT_ACCESS_TOKEN_TTL` | – | Set it (e.g. `1m`) when the API runs with the same short TTL: enables X-09. |
| `PROCESSES` | `4` | pabot processes (`make test PROCESSES=6`). The API's bcrypt (sign-ups, logins) is the ceiling; 4 is the sweet spot. |

## The dev stack

```bash
make stack-up       # start what isn't running, wait until the API answers
make stack-status   # containers, and whether the API answers
make stack-down     # stop (the data volume stays)
make stack-reset    # reload the seed and restart the API: removes the admin tests' catalog rows
make sweep          # delete leftover test users (t<6 hex>.*) of a run that was killed
```

`scripts/dev-stack.sh` uses `../db-postgresql-runlist` and `../restapi-spring-runlist` (override with `DB_REPO`, `API_REPO`). The database listens on host port 55432 (`music-db-postgres`), the API on 8081 (`music-api`).

## What a run leaves behind

Nothing, except the admin tests' catalog rows. The run signs up four users and deletes them at the end; each test deletes the users, playlists and sign-ups it created, passed or failed, including resources the API created by mistake. Catalog rows can't be deleted through the API: they're named with the run ID and only the opt-in admin tests create them; `make stack-reset` removes them. If a run is killed (Ctrl+C twice), `make sweep` cleans up its users.

## Reports

| | |
|---|---|
| `reports/log.html` | Robot's log: every step; every request and response with headers and bodies (expand the DEBUG messages); tokens masked |
| `reports/report.html` | Statistics by tag (`p1`, `happy`, `known-issue`, areas), by suite |
| `make report` / `make serve` | Allure 3 (`reports/allure-report/index.html`, one file); history in `reports/history.jsonl` |
| `make summary` | The Markdown summary and the quality gate (exit 1 on any failure) |
| `make keywords` | The step reference (`reports/keywords/RunlistLibrary.html`) |
| `make coverage` | `docs/COVERAGE.md`: every design case and its test |

Known API differences appear as **SKIP** with `Known API difference F-nn` in Robot and Allure, and in their own section of the summary.

## The pipeline in GitHub Actions

`.github/workflows/api-tests.yml` runs **only when triggered**:

- GitHub: *Actions → API tests → Run workflow*, choose the inputs, *Run workflow*.
- CLI: `gh workflow run api-tests.yml -f include=p1` (then `gh run watch`).

| Input | Default | |
|---|---|---|
| `include` | empty (everything) | A Robot tag pattern: `p1`, `p1ORp2`, `playlists`, `playlistsANDhappy` |
| `admin` | false | Also the admin tests (the stack is thrown away, so their rows don't matter) |
| `fail_on_known_issues` | false | The known API differences fail the job |
| `processes` | 4 | pabot processes |
| `api_ref`, `db_ref` | `main` | Branch, tag or SHA of the API and the database to test |

What it does: checks out this repo, the database, the API and the test design; writes throwaway `.env` files (random JWT secret and admin password, masked); builds the API image with a layer cache; starts the stack **inside the runner**; runs Robocop, ruff, a dry run and the coverage check; the self-tests; the API tests against `http://localhost:8081`; builds the Allure report; uploads the reports (artifact `reports`: Allure, `log.html`, `report.html`, `output.xml`, `xunit.xml`); writes the summary on the run page; stops the stack. Failures fail the job; known differences don't, unless asked. No secrets are needed, and nothing reaches GCP.

## The pipeline on your machine

Two ways, both against your local dev stack:

**`make pipeline`** runs `scripts/pipeline.sh`: install, lint + dry run + coverage, self-tests, `stack-up`, the tests with pabot, the Allure report, the summary and gate. Same selection variables as the workflow:

```bash
make pipeline
INCLUDE=p1 make pipeline
ADMIN=true KNOWN_ISSUES=fail PROCESSES=6 make pipeline
```

**`make act`** runs the workflow file itself in a container with [act](https://github.com/nektos/act) (image `catthehacker/ubuntu:act-latest`, set in `.actrc`). Under act the workflow skips the stack steps and reaches your running dev stack through `host.docker.internal:8081`; start it first (`make stack-up`) and have `.env` (`make env`, passed with `--env-file`). The reports land in your `reports/`.

```bash
make act               # everything but admin
make act INCLUDE=p1    # a selection
make act-list          # the jobs as act sees them
```

## Troubleshooting

| Symptom | Fix |
|---|---|
| `Refusing to run: BASE_URL=… is not the local dev stack` | Intended. Point `BASE_URL` at `localhost`. |
| `The dev API at … doesn't answer` | `make stack-up`; `docker logs music-api` |
| `pabot` processes produce no output | Run it through `uv run` (or `make`), so `robot` is on the `PATH`. |
| The admin tests are skipped | Set `APP_ADMIN_USERNAME`/`APP_ADMIN_PASSWORD` (`make env`), and run `make full` or `make admin`. |
| A known difference shows as FAIL "doesn't reproduce any more" | The API was fixed: remove its `known-issue` and `F-nn` tags and close it in FINDINGS.md. |
| Leftover `t<hex>.…` users after a killed run | `make sweep` |
| `act` can't reach the API | Docker Desktop must expose `host.docker.internal`; the stack must be up on 8081. |
