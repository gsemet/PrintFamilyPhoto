#!/usr/bin/env bash
# Boots an iPhone simulator, loads the sample photos, runs the UI test and
# exports its screenshots and the two demo recordings to the folder given as $1 (default: build/screenshots).
# Needs macOS with Xcode, and the generated project (`just generate`).
set -euo pipefail
shopt -s nullglob

out="${1:-build/screenshots}"
bundle_id="net.xeberon.PrintFamilyPhoto"
rm -rf build/*-raw build/*.xcresult build/debug "$out"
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
  xcrun simctl io "$udid" recordVideo --codec h264 --force "build/$1-raw.mp4" > "build/$1-rec.log" 2>&1 &
  local recorder=$!
  # The recorder logs "Recording started" the moment the video begins: that file's time is the video's
  # time zero, which the test's marks (wall-clock times) are measured from. A slow runner logs it late:
  # wait for it, up to 30 s. Measured on the clips, the video's time zero is about 3 s after that line,
  # so the marks are moved earlier in the video by that much.
  local waited=0
  until grep -q "Recording started" "build/$1-rec.log"; do
    if [ "$waited" -ge 60 ]; then
      echo "The recorder did not log \"Recording started\" within 30 s" >&2
      kill -INT "$recorder" 2>/dev/null || true
      return 1
    fi
    sleep 0.5
    waited=$((waited + 1))
  done
  local began; began="$(python3 -c "import os,sys; print(os.path.getmtime(sys.argv[1]) + 3)" "build/$1-rec.log")"
  local status=0
  run_tests "$1-raw" "-only-testing:PrintFamilyPhotoUITests/DemoTests/$2" || status=$?
  sleep 1
  kill -INT "$recorder"
  wait "$recorder" || true
  trim_video "build/$1-raw.mp4" "$out/$1.mp4" "$began" "$3"
  return "$status"
}

# Cuts the recording to the part between the test's start and end marks (the start is 1 s after its mark, so that no frame from before it, such as a fading dialog, is kept),
# then shrinks it: a short 540 px wide clip is enough for a pull request.
trim_video() { # $1 = raw video, $2 = output, $3 = recording start time, $4 = marker prefix
  local start end
  start="$(python3 - "$3" "/tmp/pfp-markers/$4.start" <<'PY'
import os, sys
began, path = float(sys.argv[1]), sys.argv[2]
print(max(0.0, float(open(path).read()) - began + 1.0) if os.path.exists(path) else 0.0)
PY
)"
  end="$(python3 - "$3" "/tmp/pfp-markers/$4.end" <<'PY'
import os, sys
began, path = float(sys.argv[1]), sys.argv[2]
print(float(open(path).read()) - began + 0.2 if os.path.exists(path) else 0)
PY
)"
  # The recorder holds its last frame until it is stopped, and the marks drift from the video's own
  # clock: the clip must not run on after the last big change of the picture (the app closing at
  # the end of the test). The end is the earlier of that change and the end mark.
  # A clip with a cut (the share sheet) keeps its marks: its last change is the extension appearing.
  local last=""
  [ -e "/tmp/pfp-markers/$4.cutfrom" ] || last="$(ffmpeg -nostats -i "$1" -vf "select='gt(scene,0.3)',showinfo" -an -f null - 2>&1 \
    | grep -o 'pts_time:[0-9.]*' | tail -1 | cut -d: -f2 || true)"
  if [ -n "$last" ]; then
    end="$(python3 -c "import sys; e, l = float(sys.argv[1]), float(sys.argv[2]); print(min(e, l) if e else l)" "$end" "$last")"
  fi
  echo "Trim $4: from $start to $end of $(ffprobe -v error -show_entries format=duration -of csv=p=0 "$1") s" >&2
  local to=(); [ "$end" != "0" ] && to=(-to "$end")
  # A test can mark a stretch where nothing moves (the share sheet waiting for the extension) with
  # <prefix>.cutfrom and <prefix>.cutto; all of it but a short margin is cut out.
  local cut
  cut="$(python3 - "$3" "$start" "/tmp/pfp-markers/$4" <<'PY'
import os, sys
began, start, prefix = float(sys.argv[1]), float(sys.argv[2]), sys.argv[3]
if os.path.exists(prefix + ".cutfrom") and os.path.exists(prefix + ".cutto"):
    a = float(open(prefix + ".cutfrom").read()) - began - start + 0.8
    b = float(open(prefix + ".cutto").read()) - began - start - 0.3
    print(f"select='not(between(t,{a:.2f},{b:.2f}))',setpts=N/30/TB," if b > a else "")
PY
)"
  ffmpeg -y -loglevel error -ss "$start" ${to[@]+"${to[@]}"} -i "$1" -an \
    -vf "fps=30,${cut}scale=540:-2" \
    -c:v libx264 -crf 28 -preset veryfast -pix_fmt yuv420p -movflags +faststart "$2"
  # An animated GIF (360 px wide, 10 frames per second) is what a pull request comment can show inline.
  ffmpeg -y -loglevel error -i "$2" \
    -vf "fps=10,scale=360:-2:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer:bayer_scale=5" \
    "${2%.mp4}.gif"
}
demo_status=0
record demo-a-print-from-app testDemoPrintFromApp a || demo_status=$?
record demo-b-share-from-photos testDemoShareFromPhotos b || demo_status=$?

for raw in screenshots-raw demo-a-print-from-app-raw demo-b-share-from-photos-raw; do
  xcrun xcresulttool export attachments --path "build/$raw.xcresult" --output-path "build/$raw"
done
python3 - "$out" <<'PY'
import json, pathlib, re, shutil, sys
out = pathlib.Path(sys.argv[1])
for folder in ("screenshots-raw", "demo-a-print-from-app-raw", "demo-b-share-from-photos-raw"):
    raw = pathlib.Path("build") / folder
    for test in json.loads((raw / "manifest.json").read_text()):
        for att in test.get("attachments", []):
            name = att.get("suggestedHumanReadableName", "")
            stem = name.split("_")[0]
            source = raw / att["exportedFileName"]
            if name.startswith("App UI hierarchy"):
                # Kept for diagnosis, outside the published folder: a dump can show local paths.
                debug = pathlib.Path("build") / "debug"
                debug.mkdir(exist_ok=True)
                shutil.copy(source, debug / f"hierarchy-{len(list(debug.iterdir())) + 1}.txt")
                continue
            if not re.fullmatch(r"[A-Za-z0-9.-]+", stem) or source.suffix != ".png":
                continue  # other system attachments (snapshots, recordings) are not ours
            shutil.copy(source, out / f"{stem}.png")
            print("screenshot", stem)
PY
# Half-size PNGs (600 px wide) keep each file small enough for a pull request comment.
for png in "$out"/*.png; do sips --resampleWidth 600 "$png" >/dev/null; done
# Only the PNG, GIF and MP4 files made by the tests are in $out. Names and sizes, nothing else.
find "$out" -type f -exec stat -f "%z bytes  %N" {} + | sed "s|$out/||"
[ "$shots_status" -eq 0 ] && [ "$demo_status" -eq 0 ] || exit 1
