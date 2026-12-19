#!/usr/bin/env bash
# Boots an iPhone simulator, loads the sample photos, runs the UI test and
# exports its screenshots and the two demo recordings to the folder given as $1 (default: build/screenshots).
# Needs macOS with Xcode, and the generated project (`just generate`).
set -euo pipefail

out="${1:-build/screenshots}"
bundle_id="com.example.PrintFamilyPhoto"
rm -rf build/*-raw build/*.xcresult "$out"
mkdir -p "$out"

udid="$(xcrun simctl list devices available | grep -m1 'iPhone 1[5-9]' | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}')"
echo "Simulator: $udid"
# A clean simulator, so the library holds only the sample photos.
xcrun simctl shutdown "$udid" 2>/dev/null || true
xcrun simctl erase "$udid"
xcrun simctl boot "$udid" || true
xcrun simctl bootstatus "$udid" -b
xcrun simctl addmedia "$udid" Tests/Fixtures/SamplePhotos/*.jpg
# The Photos library indexes the new media in the background; a cold CI simulator needs a moment.
sleep 30

# The app must be installed before its permission can be granted.
xcodebuild build-for-testing -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhotoUITests \
  -destination "id=$udid" -derivedDataPath build/ui CODE_SIGNING_ALLOWED=NO
xcrun simctl install "$udid" build/ui/Build/Products/Debug-iphonesimulator/PrintFamilyPhoto.app
xcrun simctl privacy "$udid" grant photos "$bundle_id"

run_tests() { # $1 = result name, rest = extra xcodebuild arguments
  local name="$1"; shift
  xcodebuild test-without-building -project PrintFamilyPhoto.xcodeproj -scheme PrintFamilyPhotoUITests \
    -destination "id=$udid" -derivedDataPath build/ui -resultBundlePath "build/$name.xcresult" "$@"
}

# Screenshots of the main screens.
shots_status=0
run_tests screenshots-raw -only-testing:PrintFamilyPhotoUITests/ScreenshotTests || shots_status=$?

# One screen recording per use case; the recorder is stopped with SIGINT so the file is finalised.
record() { # $1 = video name, $2 = test name
  xcrun simctl io "$udid" recordVideo --codec h264 --force "$out/$1.mp4" &
  local recorder=$!
  sleep 2
  local status=0
  run_tests "$1-raw" "-only-testing:PrintFamilyPhotoUITests/DemoTests/$2" || status=$?
  sleep 1
  kill -INT "$recorder"
  wait "$recorder" || true
  return "$status"
}
record demo-a-print-from-app testDemoPrintFromApp
record demo-b-share-from-photos testDemoShareFromPhotos

for raw in screenshots-raw demo-b-share-from-photos-raw; do
  xcrun xcresulttool export attachments --path "build/$raw.xcresult" --output-path "build/$raw"
done
python3 - "$out" <<'PY'
import json, pathlib, shutil, sys
out = pathlib.Path(sys.argv[1])
for folder in ("screenshots-raw", "demo-b-share-from-photos-raw"):
    raw = pathlib.Path("build") / folder
    for test in json.loads((raw / "manifest.json").read_text()):
        for att in test.get("attachments", []):
            name = att.get("suggestedHumanReadableName", "")
            stem = name.split("_")[0]
            shutil.copy(raw / att["exportedFileName"], out / f"{stem}.png")
            print("screenshot", stem)
PY
ls -l "$out"
exit "$shots_status"
