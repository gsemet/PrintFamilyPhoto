# Requires macOS with Xcode, XcodeGen and SwiftLint (brew install xcodegen swiftlint just).

default:
    @just --list

# Generate PrintFamilyPhoto.xcodeproj from project.yml
generate:
    xcodegen generate

# Validate localizations, format specifiers, app icon and privacy/signing hygiene
check-assets:
    scripts/check-assets.sh

lint:
    swiftlint --strict

# Resolve "iPhone 17" if available, otherwise fall back to the first available iPhone simulator.
[private]
sim-destination:
    @SIM=$(xcrun simctl list devices available iPhone | grep -oE 'iPhone [^()]+' | sed 's/ *$//' | awk '/^iPhone 17$/{found=$0} {if(!first) first=$0} END{print (found ? found : first)}'); \
    echo "platform=iOS Simulator,name=$SIM"

build: generate
    DEST="$(just sim-destination)"; \
    xcodebuild build -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhoto -destination "$DEST" CODE_SIGNING_ALLOWED=NO

# Unsigned Release build for physical iOS devices (catches device-only & Release-only issues)
build-device: generate
    xcodebuild build -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhoto -configuration Release -sdk iphoneos CODE_SIGNING_ALLOWED=NO

test: generate
    DEST="$(just sim-destination)"; \
    xcodebuild test -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhoto -destination "$DEST" -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO

# Unit tests under Thread Sanitizer (detects data races at runtime)
test-tsan: generate
    DEST="$(just sim-destination)"; \
    xcodebuild test -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhoto -destination "$DEST" -enableThreadSanitizer YES CODE_SIGNING_ALLOWED=NO

# Update project-managed guidelines from their registry
update-guidelines:
    uvx --config-file uv.toml --from ai-guidelines guidelines update

# Fast gate: `just lint`. Long gate: `just longgate` (assets, lint, tests and device Release build).
longgate: check-assets lint test build-device

# Full CI gate, identical to the macOS path of .github/workflows/ci.yml.
ci-check: check-assets lint test-tsan build-device

# Build the static GitHub Pages showcase & test report locally into build/pages.
build-pages:
    python3 scripts/build-pages.py --out build/pages

# Bump MARKETING_VERSION & CURRENT_PROJECT_VERSION in project.yml and commit (e.g. `just version 1.0.1`).
version *args:
    python3 scripts/bump-version.py {{args}}

# Verify main CI is green, create annotated tag v<MARKETING_VERSION> and push it (pass `--wait` to wait for CI).
release-tag *args:
    scripts/release-tag.sh {{args}}

# Local fallback for the CI App Store upload: sign and export a tag to build/ (add `--upload` to send it).
release-upload-local *args:
    scripts/release-upload-local.sh {{args}}

# Attach the uploaded build of X.Y.Z to its App Store version (add `--submit` to send it to App Review).
[positional-arguments]
app-store-submit *args:
    uv --config-file uv.toml run --script scripts/app-store-submit.py "$@"
