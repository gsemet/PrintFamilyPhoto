#!/usr/bin/env bash
# Boots an iPhone simulator, loads the sample photos, runs the UI test and
# exports its screenshots and the two demo recordings to the folder given as $1 (default: build/screenshots).
# Needs macOS with Xcode, and the generated project (`just generate`).
set -euo pipefail

out="${1:-build/screenshots}"
bundle_id="com.example.PrintFamilyPhoto"
rm -rf build/*-raw build/*.xcresult "$out"
mkdir -p "$out"

udid="$(scripts/simulator-fixture.sh)"
echo "Simulator: $udid"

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
record() { # $1 = video name, $2 = test name, $3 = marker prefix (a or b)
  rm -rf /tmp/pfp-markers
  local began; began="$(python3 -c 'import time; print(time.time())')"
  xcrun simctl io "$udid" recordVideo --codec h264 --force "build/$1-raw.mp4" &
  local recorder=$!
  sleep 2
  local status=0
  run_tests "$1-raw" "-only-testing:PrintFamilyPhotoUITests/DemoTests/$2" || status=$?
  sleep 1
  kill -INT "$recorder"
  wait "$recorder" || true
  trim_video "build/$1-raw.mp4" "$out/$1.mp4" "$began" "$3"
  return "$status"
}

# Cuts the recording to the part between the test's start and end marks (one second of margin),
# then shrinks it: a short 540 px wide clip is enough for a pull request.
trim_video() { # $1 = raw video, $2 = output, $3 = recording start time, $4 = marker prefix
  local start end
  start="$(python3 - "$3" "/tmp/pfp-markers/$4.start" <<'PY'
import os, sys
began, path = float(sys.argv[1]), sys.argv[2]
print(max(0.0, float(open(path).read()) - began - 1.0) if os.path.exists(path) else 0.0)
PY
)"
  end="$(python3 - "$3" "/tmp/pfp-markers/$4.end" <<'PY'
import os, sys
began, path = float(sys.argv[1]), sys.argv[2]
print(float(open(path).read()) - began + 1.0 if os.path.exists(path) else 0)
PY
)"
  local to=(); [ "$end" != "0" ] && to=(-to "$end")
  ffmpeg -y -loglevel error -ss "$start" ${to[@]+"${to[@]}"} -i "$1" -an -vf "scale=540:-2,fps=30" \
    -c:v libx264 -crf 28 -preset veryfast -pix_fmt yuv420p -movflags +faststart "$2"
}
demo_status=0
record demo-a-print-from-app testDemoPrintFromApp a || demo_status=$?
record demo-b-share-from-photos testDemoShareFromPhotos b || demo_status=$?

for raw in screenshots-raw demo-b-share-from-photos-raw; do
  xcrun xcresulttool export attachments --path "build/$raw.xcresult" --output-path "build/$raw"
done
python3 - "$out" <<'PY'
import json, pathlib, re, shutil, sys
out = pathlib.Path(sys.argv[1])
for folder in ("screenshots-raw", "demo-b-share-from-photos-raw"):
    raw = pathlib.Path("build") / folder
    for test in json.loads((raw / "manifest.json").read_text()):
        for att in test.get("attachments", []):
            name = att.get("suggestedHumanReadableName", "")
            stem = name.split("_")[0]
            source = raw / att["exportedFileName"]
            if name.startswith("App UI hierarchy"):
                # Kept for diagnosis when a UI test cannot find an element.
                debug = out / "debug"
                debug.mkdir(exist_ok=True)
                shutil.copy(source, debug / f"hierarchy-{len(list(debug.iterdir())) + 1}.txt")
                continue
            if not re.fullmatch(r"[A-Za-z0-9.-]+", stem) or source.suffix != ".png":
                continue  # other system attachments (snapshots, recordings) are not ours
            shutil.copy(source, out / f"{stem}.png")
            print("screenshot", stem)
PY
ls -l "$out"
[ "$shots_status" -eq 0 ] && [ "$demo_status" -eq 0 ] || exit 1
