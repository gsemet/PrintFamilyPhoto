#!/usr/bin/env bash
# Runs the performance benchmarks on a dedicated simulator with a large synthetic photo library.
# Usage: scripts/bench.sh <simulator UDID> <result name> [xcodebuild arguments, e.g. -only-testing:...]
# The raw figures go to build/bench-results/<result name>.tsv and a summary (medians) to stdout.
# Create a simulator only for this: the first run fills its photo library (6,040 photos, 60 albums).
set -euo pipefail

udid="$1"; name="$2"; shift 2
photos="$PWD/build/bench-photos"
derived="build/bench"
out="$PWD/build/bench-results/$name.tsv"
bundle_id="net.xeberon.PrintFamilyPhoto"
tests=PrintFamilyPhotoBenchmarks

[ -d "$photos" ] || swift scripts/make-bench-photos.swift Tests/Fixtures/SamplePhotos "$photos" 6000 40
mkdir -p "$(dirname "$out")"
rm -f "$out"

xcodegen generate --quiet
common=(-project PrintFamilyPhoto.xcodeproj -scheme "$tests" -destination "id=$udid"
        -derivedDataPath "$derived" ENABLE_TESTABILITY=YES CODE_SIGNING_ALLOWED=NO)
xcodebuild build-for-testing "${common[@]}" -quiet
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl install "$udid" "$derived/Build/Products/Release-iphonesimulator/PrintFamilyPhoto.app"
xcrun simctl privacy "$udid" grant photos "$bundle_id"

export TEST_RUNNER_BENCH_PHOTOS="$photos" TEST_RUNNER_BENCH_ALBUMS=60
xcodebuild test-without-building "${common[@]}" -only-testing:"$tests/PrepareLibraryTests" >"$out.log" 2>&1
export TEST_RUNNER_BENCH_OUT="$out"
status=0
xcodebuild test-without-building "${common[@]}" -skip-testing:"$tests/PrepareLibraryTests" "$@" \
  >>"$out.log" 2>&1 || status=$?
grep -E "error:|Executed" "$out.log" || true

python3 - "$out" <<'PY'
import collections, statistics, sys
rows = collections.OrderedDict()
for line in open(sys.argv[1]):
    name, metric, value = line.rstrip("\n").split("\t")
    if name != "digest":
        rows.setdefault((name, metric), []).append(float(value))
print(f"{'benchmark':<20}{'metric':<32}{'median':>10}{'min':>10}{'max':>10}{'n':>4}")
for (name, metric), values in rows.items():
    print(f"{name:<20}{metric:<32}{statistics.median(values):>10.2f}{min(values):>10.2f}{max(values):>10.2f}{len(values):>4}")
PY
exit "$status"
