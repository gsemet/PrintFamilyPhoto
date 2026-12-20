#!/usr/bin/env bash
# Creates and pushes the annotated release tag `v<MARKETING_VERSION>` after verifying:
# 1. Working tree is clean and HEAD matches origin/main.
# 2. The CI workflow on main succeeded for this exact commit.
# 3. The tag does not already exist locally or remotely.
set -euo pipefail

WAIT=0
if [ "${1:-}" = "--wait" ]; then
  WAIT=1
fi

if [ -n "$(git status --porcelain)" ]; then
  echo "ERROR: Working tree is not clean." >&2
  exit 1
fi

version="$(python3 - <<'PY'
import pathlib, re, sys
text = pathlib.Path("project.yml").read_text(encoding="utf-8")
m = re.search(r'^\s*MARKETING_VERSION:\s*"([^"]+)"', text, re.MULTILINE)
if not m:
    sys.exit("ERROR: MARKETING_VERSION not found in project.yml")
print(m.group(1))
PY
)"
tag="v${version}"

git fetch origin main --tags --quiet
head_sha="$(git rev-parse HEAD)"
origin_main_sha="$(git rev-parse origin/main)"

if [ "$head_sha" != "$origin_main_sha" ]; then
  echo "ERROR: HEAD (${head_sha:0:7}) does not match origin/main (${origin_main_sha:0:7})." >&2
  echo "Checkout origin/main after the release PR is merged before tagging." >&2
  exit 1
fi

if git rev-parse "$tag" >/dev/null 2>&1; then
  echo "ERROR: Tag $tag already exists." >&2
  exit 1
fi

echo "==> Checking CI workflow status on main @ ${head_sha:0:7}"
run_json="$(gh run list --branch main --commit "$head_sha" --workflow CI --limit 1 --json databaseId,status,conclusion)"
run_id="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(d[0]["databaseId"] if d else "")' "$run_json")"
status="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(d[0]["status"] if d else "")' "$run_json")"
conclusion="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(d[0]["conclusion"] if d else "")' "$run_json")"

if [ -z "$run_id" ]; then
  echo "ERROR: No CI workflow run found for main @ ${head_sha:0:7}." >&2
  exit 1
fi

if [ "$status" != "completed" ]; then
  if [ "$WAIT" -eq 1 ]; then
    echo "CI run $run_id is $status; waiting for completion..."
    gh run watch "$run_id" --exit-status
  else
    echo "ERROR: CI run $run_id is still $status. Re-run with --wait or wait until CI finishes." >&2
    exit 1
  fi
elif [ "$conclusion" != "success" ]; then
  echo "ERROR: CI run $run_id finished with conclusion='$conclusion' (expected 'success')." >&2
  exit 1
fi

git tag -a "$tag" -m "Release $tag"
git push origin "$tag"
echo "OK: Created and pushed annotated tag $tag on ${head_sha:0:7}."
