# Agent instructions

PrintFamilyPhoto is a native iOS app (SwiftUI, iPhone, iOS 17+) for printing family photos.

- Building and testing need macOS with Xcode. Elsewhere you can edit files but not run the gates:
  say so, and never report a gate as passed without running it.
- Fast gate, after each change: `just lint`. Long gate, before a pull request: `just longgate`.
- Python tools run through `uv`/`uvx` (for example chantier or `ai-guidelines`) must pass
  `--config-file uv.toml`, so a corporate mirror in the user's `~/.config/uv/uv.toml` is not used.
- For any change, read [constitution.md](constitution.md).

## Guidelines

Managed via [`ai-guidelines`](https://github.com/gsemet/ai-guidelines) (`guidelines.yml`,
`just update-guidelines`). Read the relevant guideline before committing or opening a pull request:

- [`.github/guidelines/git-commit-message.guidelines.md`](.github/guidelines/git-commit-message.guidelines.md):
  Writing Conventional Commit messages (required for all commits).
- [`.github/guidelines/pull-mergerequest.guidelines.md`](.github/guidelines/pull-mergerequest.guidelines.md):
  Preparing clear, evidence-informed GitHub pull requests.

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
just ci-check           # full CI gate (check-assets, lint, test, test-tsan, build-device)
just update-guidelines  # refresh managed guidelines from guidelines.yml
```
