# Requires macOS with Xcode, XcodeGen and SwiftLint (brew install xcodegen swiftlint just).

destination := "platform=iOS Simulator,name=iPhone 17"

default:
    @just --list

# Generate PrintFamilyPhoto.xcodeproj from project.yml
generate:
    xcodegen generate

lint:
    swiftlint --strict

build: generate
    xcodebuild build -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhoto -destination '{{destination}}' CODE_SIGNING_ALLOWED=NO

test: generate
    xcodebuild test -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhoto -destination '{{destination}}' CODE_SIGNING_ALLOWED=NO

# Fast gate: `just lint`. Long gate: `just longgate` (lint, build and tests).
longgate: lint test
