---
name: PrintFamilyPhoto Release Process Guideline
version: 1.0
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

1. **`github-release`** always runs: verifies the tag matches `project.yml`, runs `just check-assets`, `just lint`, and `just build-device`, then creates the GitHub Release with generated release notes.
2. **`app-store-upload`** runs automatically when repository variable `APP_STORE_UPLOAD_ENABLED` is set to `true`, building a signed `.xcarchive` and uploading directly to TestFlight / App Store Connect.

## 5. Activating App Store Connect uploads (one-time setup)

Once your Apple Developer account and final Bundle IDs (`<bundle-id>` and `<bundle-id>.Share`) are ready:

1. Create both explicit App IDs on `developer.apple.com`, create the App Store Connect record, and generate an **Apple Distribution** certificate (`.p12`), two **App Store** provisioning profiles (app + `.Share`), and an **App Store Connect API Key** (`.p8`).
2. Add these **GitHub Repository Secrets** (never commit any of them):
   - `APPLE_TEAM_ID` — 10-character Apple Developer Team ID
   - `APPLE_DIST_CERT_BASE64` — base64-encoded `.p12` Apple Distribution certificate
   - `APPLE_DIST_CERT_PASSWORD` — password for the `.p12`
   - `APPLE_APP_PROFILE_BASE64` — base64-encoded App Store `.mobileprovision` for the main app
   - `APPLE_SHARE_PROFILE_BASE64` — base64-encoded App Store `.mobileprovision` for the `.Share` extension
   - `ASC_API_KEY_BASE64` — base64-encoded `.p8` App Store Connect API key
   - `ASC_API_KEY_ID` — Key ID of the `.p8` key
   - `ASC_API_ISSUER_ID` — Issuer ID from App Store Connect
3. Set **GitHub Repository Variables**:
   - `APP_STORE_UPLOAD_ENABLED` = `true`
   - `APP_BUNDLE_ID` = your final Bundle ID (defaults to `net.xeberon.PrintFamilyPhoto` if omitted)
4. For local Xcode archives, copy `LocalSigning.xcconfig.example` to `LocalSigning.xcconfig` (git-ignored) and fill in your Team ID locally.
