#!/usr/bin/env bash
# Local fallback for the `app-store-upload` job of .github/workflows/release.yml.
# Archives and signs a release tag with the App Store Connect API key (cloud-managed signing),
# exactly like CI does, then exports the .ipa to a local folder. It uploads to App Store Connect
# only when `--upload` is passed and confirmed.
#
# Usage: scripts/release-upload-local.sh [vX.Y.Z] [--upload] [--yes]
#   vX.Y.Z    tag to build (default: tag matching MARKETING_VERSION in project.yml)
#   --upload  upload to App Store Connect (default: export only, nothing leaves this Mac)
#   --yes     skip the interactive confirmation of --upload
#
# Credentials (never committed), first match wins:
#   1. Environment: APPLE_TEAM_ID, ASC_API_KEY_ID, ASC_API_ISSUER_ID and
#      ASC_API_KEY_PATH (path of the .p8) or ASC_API_KEY_BASE64.
#   2. SOPS vault `.secrets/apple.sops.yaml` (git-ignored; keys: team_id, issuer_id, key_id,
#      key_p8_base64). Needs `sops` and an age key in $SOPS_AGE_KEY_FILE.
set -euo pipefail

tag=""
upload=0
assume_yes=0
for arg in "$@"; do
  case "$arg" in
    --upload) upload=1 ;;
    --yes) assume_yes=1 ;;
    v*) tag="$arg" ;;
    *) echo "ERROR: unknown argument: $arg" >&2; exit 2 ;;
  esac
done

repo_root="$(git rev-parse --show-toplevel)"
cd "$repo_root"

if [ -z "$tag" ]; then
  version="$(sed -n 's/^[[:space:]]*MARKETING_VERSION:[[:space:]]*"\([^"]*\)".*/\1/p' project.yml | head -1)"
  tag="v${version}"
fi
git fetch origin --tags --quiet
git rev-parse -q --verify "refs/tags/${tag}" >/dev/null \
  || { echo "ERROR: tag ${tag} not found." >&2; exit 1; }

vault="$repo_root/.secrets/apple.sops.yaml"
vault_get() { sops -d --extract "[\"$1\"]" "$vault" 2>/dev/null || true; }

team_id="${APPLE_TEAM_ID:-}"
key_id="${ASC_API_KEY_ID:-}"
issuer_id="${ASC_API_ISSUER_ID:-}"
if [ -z "$team_id$key_id$issuer_id" ] && [ -f "$vault" ]; then
  team_id="$(vault_get team_id)"
  key_id="$(vault_get key_id)"
  issuer_id="$(vault_get issuer_id)"
fi
for name in team_id key_id issuer_id; do
  [ -n "${!name}" ] || { echo "ERROR: missing ${name} (env or SOPS vault)." >&2; exit 1; }
done

work="$(mktemp -d "${TMPDIR:-/tmp}/pfp-release.XXXXXX")"
tree="$work/src"
cleanup() {
  git -C "$repo_root" worktree remove --force "$tree" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

key_path="${ASC_API_KEY_PATH:-}"
if [ -z "$key_path" ]; then
  key_path="$work/AuthKey.p8"
  b64="${ASC_API_KEY_BASE64:-}"
  [ -n "$b64" ] || b64="$(vault_get key_p8_base64)"
  [ -n "$b64" ] || { echo "ERROR: no API key (ASC_API_KEY_PATH, ASC_API_KEY_BASE64 or vault)." >&2; exit 1; }
  printf '%s' "$b64" | base64 --decode > "$key_path"
  chmod 600 "$key_path"
fi

git worktree add --detach "$tree" "refs/tags/${tag}" >/dev/null
cd "$tree"
xcodegen generate >/dev/null

destination="export"
[ "$upload" -eq 1 ] && destination="upload"
sed -e "s/__APPLE_TEAM_ID__/${team_id}/" \
    -e "s#<string>upload</string>#<string>${destination}</string>#" \
    scripts/ExportOptions.plist.template > "$work/ExportOptions.plist"

if [ "$upload" -eq 1 ] && [ "$assume_yes" -ne 1 ]; then
  read -r -p "Upload ${tag} to App Store Connect? [y/N] " answer
  [ "$answer" = "y" ] || { echo "Aborted."; exit 1; }
fi

auth_args=(
  -allowProvisioningUpdates
  -authenticationKeyPath "$key_path"
  -authenticationKeyID "$key_id"
  -authenticationKeyIssuerID "$issuer_id"
)

xcodebuild archive \
  -project PrintFamilyPhoto.xcodeproj \
  -scheme PrintFamilyPhoto \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$work/PrintFamilyPhoto.xcarchive" \
  DEVELOPMENT_TEAM="$team_id" \
  CODE_SIGN_STYLE=Automatic \
  "${auth_args[@]}"

out="$repo_root/build/release-${tag}"
mkdir -p "$out"
xcodebuild -exportArchive \
  -archivePath "$work/PrintFamilyPhoto.xcarchive" \
  -exportPath "$out" \
  -exportOptionsPlist "$work/ExportOptions.plist" \
  "${auth_args[@]}"

if [ "$upload" -eq 1 ]; then
  echo "Uploaded ${tag} to App Store Connect."
else
  echo "Exported ${tag} to ${out} (nothing uploaded; re-run with --upload)."
fi
