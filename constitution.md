# Constitution

Rules for changing PrintFamilyPhoto. Modern Swift and SwiftUI conventions are assumed; only the
easy-to-miss points are written down.

## Build

```sh
brew install xcodegen swiftlint just
just generate   # creates PrintFamilyPhoto.xcodeproj from project.yml
just longgate   # lint, then build and unit tests on the iOS Simulator
```

## Add a patch

1. Work on a branch.
2. Add or update a unit test with each behaviour change.
3. Run `just lint` after each change and `just longgate` before the pull request; both must be green.
4. Commit using Conventional Commits following `.github/guidelines/git-commit-message.guidelines.md`
   (for example, `feat(grid): add photo picker`).
5. Prepare pull requests following `.github/guidelines/pull-mergerequest.guidelines.md`.

## iOS conventions

- Swift 5.9+, SwiftUI, XCTest; Universal iOS/iPadOS (iPhone, iPhone Duo, and iPad), iOS 17+.
- Keep views small; put logic in plain Swift types that unit tests cover.
- Put PhotoKit and UIKit printing behind small protocols (seams) so tests use fakes.
- Code, comments and documents are in English.

## Pitfalls

- Never edit or commit `*.xcodeproj`: change `project.yml`, then run `just generate`.
- A new file under `Sources/` or `Tests/` needs `just generate`.
- `Info.plist` and the `.entitlements` files are generated from `project.yml`; do not edit them.
- The simulator named in the `justfile` must exist in the installed Xcode.
- Photo access has three outcomes (full, limited, denied): handle each one.
- `swiftlint --strict` runs in CI: warnings fail the build.
