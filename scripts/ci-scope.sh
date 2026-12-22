#!/usr/bin/env bash
# Decides whether the CI run needs a macOS runner. Prints `macos=true` or `macos=false`
# on stdout (for $GITHUB_OUTPUT) and the reason on stderr. Any doubt means `true`.
#
# `false` in two cases only:
# - pull request: every changed file is documentation (see `is_docs`);
# - push to main: the pull request of this commit passed `build-test` on the same git tree.
#
# Needs: GITHUB_EVENT_NAME, GITHUB_REPOSITORY, GITHUB_SHA, GH_TOKEN, and for a pull request a
# checkout of the merge commit with its first parent (fetch-depth: 2).
set -euo pipefail

decide() {
  echo "macos=$1"
  echo "macOS runner needed: $1 ($2)" >&2
  exit 0
}

is_docs() {
  case "$1" in
    Sources/* | Tests/*) return 1 ;;
    *.md | docs/* | LICENSE | guidelines.yml | guidelines.lock.json) return 0 ;;
    *) return 1 ;;
  esac
}

case "$GITHUB_EVENT_NAME" in
  pull_request)
    files="$(git diff --name-only --no-renames HEAD^1 HEAD)" || decide true "cannot list the changed files"
    [ -n "$files" ] || decide true "no changed file found"
    while IFS= read -r file; do
      is_docs "$file" || decide true "$file changed"
    done <<<"$files"
    decide false "documentation only"
    ;;
  push)
    api="repos/$GITHUB_REPOSITORY"
    tree="$(gh api "$api/git/commits/$GITHUB_SHA" --jq .tree.sha)" || decide true "cannot read the commit"
    heads="$(gh api "$api/commits/$GITHUB_SHA/pulls" \
      --jq '.[] | select(.merged_at != null and .base.ref == "main") | .head.sha')" \
      || decide true "cannot find the pull request"
    for head in $heads; do
      head_tree="$(gh api "$api/git/commits/$head" --jq .tree.sha)" || continue
      [ "$head_tree" = "$tree" ] || continue
      passed="$(gh api "$api/commits/$head/check-runs?check_name=build-test" \
        --jq '[.check_runs[] | select(.conclusion == "success" and .app.slug == "github-actions")] | length')" \
        || continue
      [ "$passed" -gt 0 ] && decide false "same tree already passed build-test at ${head:0:7}"
    done
    decide true "no passed build-test for this tree"
    ;;
  *) decide true "event $GITHUB_EVENT_NAME" ;;
esac
