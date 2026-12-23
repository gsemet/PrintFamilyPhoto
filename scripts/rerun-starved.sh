#!/usr/bin/env bash
# Re-runs a workflow run whose jobs GitHub cancelled because no hosted runner picked them up
# (about 15 minutes in the queue, no step run). A job that failed on a step is never re-run.
#
# Usage: scripts/rerun-starved.sh RUN_ID      watch the run and re-run it while it starves
#        scripts/rerun-starved.sh --classify JOBS_API_PATH
#                                             print `starved` or `other` for that jobs listing
#
# Needs: gh, GITHUB_REPOSITORY and GH_TOKEN. Optional: MAX_ATTEMPTS (default 16, counted on
# the run itself) and POLL_SECONDS (default 60).
set -euo pipefail

classify() {
  gh api "$1" --jq '[.jobs[] | select(.conclusion != "success" and .conclusion != "skipped")]
    | if length > 0 and all(.conclusion == "cancelled" and (.steps | length) == 0)
      then "starved" else "other" end'
}

if [ "${1:-}" = "--classify" ]; then
  classify "${2:?usage: rerun-starved.sh --classify JOBS_API_PATH}"
  exit 0
fi

run_id="${1:?usage: rerun-starved.sh RUN_ID}"
max_attempts="${MAX_ATTEMPTS:-16}"
poll="${POLL_SECONDS:-60}"
api="repos/${GITHUB_REPOSITORY:?}/actions/runs/${run_id}"
last_rerun=0

while true; do
  read -r status conclusion attempt < <(gh api "$api" \
    --jq '"\(.status) \(.conclusion // "none") \(.run_attempt)"')
  # Right after a re-run the API can still describe the previous attempt.
  if [ "$status" != "completed" ] || [ "$attempt" -le "$last_rerun" ]; then
    sleep "$poll"
    continue
  fi
  # A run cancelled by hand or by concurrency ends as `cancelled`; a starved one as `failure`.
  if [ "$conclusion" != "failure" ]; then
    echo "Run ${run_id} ended with ${conclusion}: nothing to re-run."
    exit 0
  fi
  if [ "$(classify "$api/jobs?filter=latest&per_page=100")" != "starved" ]; then
    echo "Run ${run_id} failed on a step: read its log, it is not re-run." >&2
    exit 0
  fi
  if [ "$attempt" -ge "$max_attempts" ]; then
    echo "ERROR: run ${run_id} still has no runner after ${attempt} attempts." >&2
    exit 1
  fi
  echo "Attempt ${attempt}/${max_attempts} got no runner: re-running run ${run_id}."
  gh run rerun "$run_id" --failed --repo "$GITHUB_REPOSITORY"
  last_rerun="$attempt"
  sleep "$poll"
done
