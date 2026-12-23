# Agent instructions

PrintFamilyPhoto is a native iOS/iPadOS app (SwiftUI, iPhone, iPhone Duo, and iPad, iOS 17+) for
printing family photos.

- Building and testing need macOS with Xcode. Elsewhere you can edit files but not run the gates:
  say so, and never report a gate as passed without running it.
- Fast gate, after each change: `just lint`. Long gate, before a pull request: `just longgate`.
- Python tools run through `uv`/`uvx` (for example chantier or `ai-guidelines`) must pass
  `--config-file uv.toml`, so a corporate mirror in the user's `~/.config/uv/uv.toml` is not used.
- For any change, read [constitution.md](constitution.md).

## Guidelines

Managed via [`ai-guidelines`](https://github.com/gsemet/ai-guidelines) (`guidelines.yml`,
`just update-guidelines`), plus project-owned guidelines in `.github/guidelines/`. Read the
relevant guideline before committing, opening a pull request, or preparing a release:

- [`.github/guidelines/git-commit-message.guidelines.md`](.github/guidelines/git-commit-message.guidelines.md):
  Writing Conventional Commit messages (required for all commits).
- [`.github/guidelines/pull-mergerequest.guidelines.md`](.github/guidelines/pull-mergerequest.guidelines.md):
  Preparing clear, evidence-informed GitHub pull requests.
- [`.github/guidelines/release-process.guidelines.md`](.github/guidelines/release-process.guidelines.md):
  Bumping versions (`just version`), monitoring `main` CI, tagging (`just release-tag`), and
  publishing GitHub / App Store Connect releases.

Precedence rule:

- `constitution.md` > `AGENTS.md` > Guidelines > skills > other prompts

## Main Commands

The same `justfile` recipes run locally and in GitHub Actions (`.github/workflows/ci.yml`):

```text
just generate           # generate PrintFamilyPhoto.xcodeproj from project.yml
just check-assets       # validate localizations, InfoPlist.strings, PrivacyInfo.xcprivacy, icon & EXIF
just lint               # run SwiftLint (--strict)
just build              # build Debug for the iOS Simulator
just test               # run unit tests with code coverage on the iOS Simulator
just test-tsan          # run unit tests under Thread Sanitizer
just build-device       # build unsigned Release for iphoneos
just longgate           # full local gate (check-assets, lint, test, build-device)
just ci-check           # full CI gate (check-assets, lint, test-tsan, build-device)
just version X.Y.Z      # bump MARKETING_VERSION & build number and create the release commit
just release-tag        # verify clean main + green CI, create and push annotated tag vX.Y.Z
just app-store-submit X.Y.Z  # attach the uploaded build to its App Store version (--submit: App Review)
just build-pages        # build static GitHub Pages showcase & simulator report locally
just update-guidelines  # refresh managed guidelines from guidelines.yml
```
