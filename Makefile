# Runlist API tests (Robot Framework). `make help` lists the commands; docs/RUNNING.md explains them.
# Needs uv (https://docs.astral.sh/uv/) and Docker; Node.js only for the Allure report.
SHELL := /bin/bash
PROCESSES ?= 4
ARGS := --argumentfile config/common.args
ROBOT := uv run robot $(ARGS)
PABOT := uv run pabot --processes $(PROCESSES) --pabotlib $(ARGS)
NO_ADMIN := --exclude admin
REPORT := reports/allure-report/index.html

.DEFAULT_GOAL := help
.PHONY: help install env stack-up stack-down stack-status stack-reset sweep \
        test smoke regression full green area admin serial one selftest dryrun \
        report serve open summary coverage keywords lint format pipeline act act-list clean

help: ## List the commands
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  \033[36m%-13s\033[0m %s\n", $$1, $$2}'

install: ## Create .venv with the pinned dependencies (uv.lock)
	uv sync --frozen

env: ## Create .env, taking the admin credentials from ../restapi-spring-runlist/.env
	@test ! -f .env || { echo ".env already exists"; exit 1; }
	@{ echo "# Local settings (git-ignored). See .env.example."; \
	   grep -E '^BASE_URL=' .env.example; \
	   grep -E '^APP_ADMIN_(USERNAME|PASSWORD)=' ../restapi-spring-runlist/.env 2>/dev/null || grep -E '^APP_ADMIN_' .env.example; } > .env
	@chmod 600 .env && echo "Created .env (admin password copied, not shown)."

# ---- dev stack ---------------------------------------------------------------------------------
stack-up: ## Start the local dev stack (DB + API in Docker), or reuse it if it's running
	scripts/dev-stack.sh up

stack-down: ## Stop the dev stack (keeps the data)
	scripts/dev-stack.sh down

stack-status: ## Show the dev stack and whether the API answers
	scripts/dev-stack.sh status

stack-reset: ## Reload the seed and restart the API (also removes the admin tests' catalog rows)
	scripts/dev-stack.sh reset

sweep: ## Delete leftover test users of interrupted runs (dev DB only)
	scripts/dev-stack.sh sweep

# ---- tests (parallel with pabot) ---------------------------------------------------------------
test: ## Everything but the opt-in admin tests (the default run)
	$(PABOT) $(NO_ADMIN) tests

smoke: ## p1: every H1 (each endpoint's happy path)
	$(PABOT) $(NO_ADMIN) --include p1 tests

regression: ## p1 + p2: every build
	$(PABOT) $(NO_ADMIN) --include p1ORp2 tests

full: ## Everything, admin included (needs APP_ADMIN_PASSWORD; leaves catalog rows)
	$(PABOT) tests

green: ## Everything except admin and the known API differences (docs/FINDINGS.md)
	$(PABOT) $(NO_ADMIN) --exclude known-issue tests

area: ## One area: make area AREA=playlists (auth, account, users, tracks, catalog, cross…)
	$(ROBOT) $(if $(filter admin,$(AREA)),,$(NO_ADMIN)) --include $(AREA) tests

admin: ## Only the admin tests (opt-in)
	$(ROBOT) --include admin tests

serial: ## Only the tests that compare shared counters
	$(ROBOT) --include serial tests

one: ## One case by ID: make one CASE=T-PL-01-H1
	$(ROBOT) --test "$(CASE)*" tests

selftest: ## The framework's own tests (no API needed)
	uv run robot --pythonpath lib --outputdir reports/selftest --console dotted selftest

dryrun: ## Check that every step of every test resolves to a keyword (no API needed)
	uv run robot --dryrun --pythonpath lib --pythonpath resources --output NONE --log NONE --report NONE \
	  --console dotted tests

# ---- reports -----------------------------------------------------------------------------------
report: ## Build the Allure 3 report from the last run (reports/allure-report)
	npx --yes allure@3 generate reports/allure-results
	@echo "Open: $(REPORT)   Robot's own: reports/log.html, reports/report.html"

serve: report ## Build the Allure report and open it
	@$(MAKE) --no-print-directory open

open: ## Open the last built Allure report
	open $(REPORT) 2>/dev/null || xdg-open $(REPORT)

summary: ## Markdown summary of the last run + quality gate
	uv run python scripts/results-summary.py reports/output.xml

coverage: ## Map every design case to its test (docs/COVERAGE.md)
	python3 scripts/coverage.py --write docs/COVERAGE.md

keywords: ## The step reference: every Given/When/Then the library offers (reports/keywords/)
	uv run libdoc --pythonpath lib runlist.RunlistLibrary reports/keywords/RunlistLibrary.html
	uv run libdoc --pythonpath lib --pythonpath resources resources/runlist.resource reports/keywords/runlist.html
	@echo "Open: reports/keywords/RunlistLibrary.html"

# ---- quality -----------------------------------------------------------------------------------
lint: ## Robocop (tests) + ruff (Python) + yamllint and actionlint (workflow)
	uv run robocop check tests resources selftest
	uv run robocop format --check tests resources selftest
	uv run ruff check lib selftest scripts
	uv run ruff format --check lib selftest scripts
	uv run yamllint -s .github
	@command -v actionlint >/dev/null && actionlint || echo "actionlint not installed: skipped"

format: ## Format the Robot files and the Python code
	uv run robocop format tests resources selftest
	uv run ruff check --fix lib selftest scripts
	uv run ruff format lib selftest scripts

# ---- pipeline ----------------------------------------------------------------------------------
pipeline: ## Run the CI pipeline locally: checks, stack, tests, report, summary + gate
	scripts/pipeline.sh

act: ## Run the GitHub workflow itself locally with act (stack must be up); results land in reports/
	act workflow_dispatch -W .github/workflows/api-tests.yml \
	  --input include="$(INCLUDE)" --input admin=false \
	  --env-file .env --bind

act-list: ## Show the workflow's jobs as act sees them
	act workflow_dispatch -W .github/workflows/api-tests.yml -l

clean: ## Delete reports and caches
	rm -rf reports pabot_results .pabotsuitenames .ruff_cache
	find . -name __pycache__ -type d -prune -not -path './.venv/*' -exec rm -rf {} +
