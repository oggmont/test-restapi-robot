#!/usr/bin/env bash
# The CI pipeline on this machine: the same steps as .github/workflows/api-tests.yml, against the
# local dev stack (started here if it isn't running). Never anything but dev.
#
#   scripts/pipeline.sh                  everything but admin
#   INCLUDE=p1 scripts/pipeline.sh       a tag selection (Robot --include pattern: p1, p1ORp2, playlists)
#   ADMIN=true scripts/pipeline.sh       admin tests too
#   KNOWN_ISSUES=fail scripts/pipeline.sh    the known API differences fail the run
#   PROCESSES=4 (default)                 parallel pabot processes
set -euo pipefail
cd "$(dirname "$0")/.."

INCLUDE="${INCLUDE:-}"
ADMIN="${ADMIN:-false}"
PROCESSES="${PROCESSES:-4}"
export KNOWN_ISSUES="${KNOWN_ISSUES:-xfail}"

step() { printf '\n\033[1;35m▶ %s\033[0m\n' "$*"; }

step "1/7 Install the pinned dependencies (uv.lock)"
uv sync --frozen

step "2/7 Static checks: lint, every step resolves (dry run), design coverage"
make --no-print-directory lint
make --no-print-directory dryrun
python3 scripts/coverage.py >/dev/null && echo "Every design case has a test."

step "3/7 Framework self-tests (no API)"
make --no-print-directory selftest

step "4/7 Dev stack"
scripts/dev-stack.sh up

step "5/7 API tests (pabot, $PROCESSES processes)"
args=(--processes "$PROCESSES" --pabotlib --argumentfile config/common.args)
[[ "$ADMIN" == true ]] || args+=(--exclude admin)
[[ -n "$INCLUDE" ]] && args+=(--include "$INCLUDE")
rm -rf reports/allure-results
# A failing test must not stop the report: the quality gate below decides.
uv run pabot "${args[@]}" tests || true

step "6/7 Reports"
if command -v npx >/dev/null; then
  npx --yes allure@3 generate reports/allure-results || echo "Allure report skipped (npx failed)"
else
  echo "Node.js not installed: Allure report skipped. Robot's report: reports/report.html"
fi

step "7/7 Summary and quality gate"
uv run python scripts/results-summary.py reports/output.xml
