#!/usr/bin/env bash
# Boots an iPhone simulator, loads the sample photos, runs the UI test and
# exports its screenshots to the folder given as $1 (default: build/screenshots).
# Needs macOS with Xcode, and the generated project (`just generate`).
set -euo pipefail

out="${1:-build/screenshots}"
bundle_id="com.example.PrintFamilyPhoto"
rm -rf build/screenshots-raw "$out"
mkdir -p "$out"

udid="$(xcrun simctl list devices available | grep -m1 'iPhone 1[5-9]' | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}')"
echo "Simulator: $udid"
xcrun simctl boot "$udid" || true
xcrun simctl bootstatus "$udid" -b
xcrun simctl addmedia "$udid" Tests/Fixtures/SamplePhotos/*.jpg

# The app must be installed before its permission can be granted.
xcodebuild build-for-testing -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhotoUITests \
  -destination "id=$udid" -derivedDataPath build/ui CODE_SIGNING_ALLOWED=NO
xcrun simctl install "$udid" build/ui/Build/Products/Debug-iphonesimulator/PrintFamilyPhoto.app
xcrun simctl privacy "$udid" grant photos "$bundle_id"

xcodebuild test-without-building -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhotoUITests \
  -destination "id=$udid" -derivedDataPath build/ui -resultBundlePath build/screenshots-raw.xcresult

xcrun xcresulttool export attachments --path build/screenshots-raw.xcresult --output-path build/screenshots-raw
python3 - "$out" <<'PY'
import json, pathlib, shutil, sys
raw, out = pathlib.Path("build/screenshots-raw"), pathlib.Path(sys.argv[1])
for test in json.loads((raw / "manifest.json").read_text()):
    for att in test.get("attachments", []):
        name = att.get("suggestedHumanReadableName", "")
        stem = name.split("_")[0]
        shutil.copy(raw / att["exportedFileName"], out / f"{stem}.png")
        print("screenshot", stem)
PY
