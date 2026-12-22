#!/usr/bin/env bash
# Fails when a signing artifact or a personal signing setting is tracked in git.
# Needs only git and grep, so it also runs on Linux.
set -euo pipefail

tracked="$(git ls-files)"
if grep -qiE '\.mobileprovision$|\.p12$|\.p8$|\.cer$|^LocalSigning\.xcconfig$' <<<"$tracked"; then
  echo "ERROR: Signing artifact tracked in git"
  exit 1
fi
pattern='DEVELOPMENT_TEAM[[:space:]]*[:=][[:space:]]*"?[A-Z0-9]{10}"?|local\.pfp\.'
if git grep -nE "$pattern" -- ':!scripts/check-hygiene.sh'; then
  echo "ERROR: Personal signing setting found in tracked files"
  exit 1
fi
echo "OK: no signing artifact or personal signing setting is tracked."
