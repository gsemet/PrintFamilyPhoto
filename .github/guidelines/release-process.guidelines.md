---
name: PrintFamilyPhoto Release Process Guideline
version: 1.5
description: Step-by-step release procedure for versioning, CI verification, tagging, and App Store Connect uploads
metadata:
  owner: Gaetan Semet
  keywords: [release, versioning, tagging, app-store, testflight, github-actions]
  guideline-id: 9b2f7e44-2c8d-4a51-9d07-5b3f8a6e21c0
---

# Release Process Guideline

Follow this procedure whenever preparing a release of **PrintFamilyPhoto**.
Never push directly to `main`, never force-push, and never tag a commit whose `CI` pipeline is not green.

## 1. Prepare the version bump commit

1. Start a branch from an up-to-date `origin/main`:
   ```sh
   git fetch origin
   git checkout -b release/vX.Y.Z origin/main --no-track
   ```
2. Run the `just version` target to bump `MARKETING_VERSION` and increment `CURRENT_PROJECT_VERSION` in `project.yml`, regenerate plists, validate assets, and create the Conventional Commit (`chore(release): bump version to X.Y.Z (build N)`):
   ```sh
   just version X.Y.Z
   ```
   - Never hand-edit `Sources/*/Info.plist` (they are generated from `project.yml` and read `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)`).
   - Every App Store Connect upload requires a strictly higher `CURRENT_PROJECT_VERSION`, even for the same `MARKETING_VERSION`.

## 2. Open and merge the release pull request

1. Push the branch and open a pull request following `.github/guidelines/pull-mergerequest.guidelines.md`.
2. Wait for the required `build-test` CI check (and all relevant checks) to pass.
3. Merge into `main` using **fast-forward / rebase** (`gh pr merge <number> --rebase`), keeping linear history.

## 3. Monitor `main` CI and create the release tag

1. Wait until the `CI` workflow on `main` completes with `success` for the merged commit.
2. Checkout `origin/main` cleanly and run:
   ```sh
   just release-tag
   ```
   (or `scripts/release-tag.sh --wait` to wait for an in-progress `CI` run automatically).
3. `just release-tag` verifies that `HEAD == origin/main`, that `CI` succeeded on that exact commit, creates annotated tag `vX.Y.Z`, and pushes it.

## 4. Automated GitHub Release & App Store upload

Pushing `vX.Y.Z` triggers `.github/workflows/release.yml`:

1. **`github-release`** always runs, on Linux: verifies that the tag matches `project.yml` and that `CI` passed on `main` for the tagged commit, then creates the GitHub Release with generated release notes.
2. **`app-store-upload`** runs automatically when repository variable `APP_STORE_UPLOAD_ENABLED` is set to `true`, building a signed `.xcarchive` and uploading directly to TestFlight / App Store Connect.

## 5. Choose the time and monitor the release

Two jobs of this process need a GitHub-hosted macOS runner: `build-test` on the release PR and
`app-store-upload`. `CI` on `main` runs on Linux when the PR already passed `build-test` on the same
tree (`scripts/ci-scope.sh`), and `github-release` always does. macOS runners are scarce: at busy hours a job can wait in the queue, and GitHub
**cancels a job that no runner picked up after about 15 minutes**. A cancelled job runs no step
and blocks the release until someone re-runs it.

1. **Prefer a quiet window.** Start the release around **01:00 (Paris time)**, when the runners are
   the most available. Avoid the afternoon and the evening, when the queue is the longest.
   Prepare everything beforehand so only the waiting remains at night: version bump PR opened,
   `release/vX.Y.Z` up to date, secrets and the `APP_STORE_UPLOAD_ENABLED` variable checked.
2. **Monitor the release actively, from the PR to the upload.** Whoever runs the release (human or
   agent) must watch it until the end and never assume a queued job will start by itself:
   - check the `build-test` check on the release PR, then the `CI` run on `main`, then the
     `Release` run of the tag, about every 10 minutes;
   - a `CI` or `Release` job cancelled with no step run (no runner) is re-run automatically by
     the `Rerun starved jobs` workflow (up to 16 attempts); if that workflow fails or is not
     running, re-run it by hand (`gh run rerun <run-id> --failed`);
   - when a job fails on a step, read the log (`gh run view <run-id> --log-failed`), find the
     cause and do not re-run blindly; the usual cause of an upload failure is a missing App Store
     Connect record for the bundle id;
   - report the outcome clearly: PR merged, `CI` on `main` green, tag pushed, `github-release`
     done, `app-store-upload` done.
3. **Do not tag before `CI` on `main` is green for the merged commit** (see section 3): tagging early
   only moves the wait to the `Release` run.
4. The build uploaded to App Store Connect appears in TestFlight after Apple has processed it
   (a few minutes to an hour). Submitting it for App Review is a separate step (section 8).

## 6. Activating App Store Connect uploads (one-time setup)

Uploads use **cloud-managed signing**: Xcode creates and fetches the Apple Distribution certificate
and the App Store provisioning profiles through an App Store Connect API key, so no `.p12` or
profile is stored in GitHub.

1. Create an **App Store Connect API Key** (`.p8`, role Admin, required for cloud-managed
   distribution signing) and the App Store Connect record for `<bundle-id>` and
   `<bundle-id>.Share`. The explicit App IDs are created on the first upload, or on
   `developer.apple.com` beforehand.
2. Register the **App Group** `group.<bundle-id>` on `developer.apple.com` (Certificates, Identifiers &
   Profiles, Identifiers, App Groups; role Account Holder or Admin), then enable the App Groups capability
   on **both** App IDs, `<bundle-id>` and `<bundle-id>.Share`, and assign that group to each. The app and the
   share extension keep their common print settings in it. Do this **before** the first signed build that
   has the entitlement: Apple documents that `-allowProvisioningUpdates` creates App IDs, certificates and
   profiles, not App Groups, so do not count on CI or `just release-upload-local` to do it.
3. Add these **GitHub Repository Secrets** (never commit any of them):
   - `APPLE_TEAM_ID` — 10-character Apple Developer Team ID
   - `ASC_API_KEY_BASE64` — base64-encoded `.p8` App Store Connect API key (no line breaks)
   - `ASC_API_KEY_ID` — Key ID of the `.p8` key
   - `ASC_API_ISSUER_ID` — Issuer ID from App Store Connect
4. Set the **GitHub Repository Variable** `APP_STORE_UPLOAD_ENABLED` = `true`.
5. For local Xcode archives, copy `LocalSigning.xcconfig.example` to `LocalSigning.xcconfig`
   (git-ignored) and fill in your Team ID locally.

## 7. Fallback: publish from a Mac when CI cannot

The GitHub Release does not depend on the App Store upload: `github-release` runs first and always,
and `app-store-upload` only needs it. If the upload job fails or cannot get a macOS runner, the
GitHub Release is still complete, and the build can be signed and uploaded later from a Mac:

```text
just release-upload-local vX.Y.Z            # archive + sign + export to build/release-vX.Y.Z (nothing is uploaded)
just release-upload-local vX.Y.Z --upload   # same, then upload to App Store Connect (asks to confirm; --yes skips)
```

The script builds the tag in a temporary worktree and signs with the same API key and cloud-managed
signing as CI. It reads the credentials from the environment (`APPLE_TEAM_ID`, `ASC_API_KEY_ID`,
`ASC_API_ISSUER_ID`, and `ASC_API_KEY_PATH` or `ASC_API_KEY_BASE64`) or from a git-ignored SOPS vault,
`.secrets/apple.sops.yaml`, with the keys `team_id`, `issuer_id`, `key_id` and `key_p8_base64`.
The vault is encrypted with an age key kept outside the repository (`SOPS_AGE_KEY_FILE`); back that
key up, because Apple does not let you download the `.p8` a second time. Add `.secrets/` to
`.git/info/exclude`. Apple rejects an upload whose build number was already used, so a re-upload of
a tag that CI already uploaded fails.

## 8. Submit the version to App Review

Submitting needs an explicit decision by the owner, so no tag triggers it. Once the build is
uploaded, use the **Submit to App Review** workflow (GitHub, Actions tab) or, from a Mac:

```text
just app-store-submit X.Y.Z --wait 60                               # create or rename the version, attach the build
just app-store-submit X.Y.Z --whats-new "Text for users" --submit   # same, then send it to App Review
```

- `--whats-new` is required for an update; the first version has no such field.
- Credentials are read as in section 7 (the Team ID is not needed).
- The version keeps a manual release: after approval, the owner publishes it in App Store Connect.
- When Apple refuses the submission, the script prints each missing item (metadata, price, privacy).
- Two items exist only on the App Store Connect website: the App Privacy answers must be
  **published** (not only saved), and the trader status (EU Digital Services Act) must be declared
  in Business, otherwise the app is not available in the European Union.
