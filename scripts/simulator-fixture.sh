#!/usr/bin/env bash
# Prepares a clean iPhone simulator for the demos and prints its UDID on stdout (logs go to stderr).
# The fixture: the simulator erased, booted, holding only the sample photos in
# Tests/Fixtures/SamplePhotos, with the Photos app already opened once so that its first-launch
# screens and indexing do not appear in the recordings.
set -euo pipefail
exec 3>&1 1>&2

udid="$(xcrun simctl list devices available | grep -m1 'iPhone 1[5-9]' | grep -oE '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}')"
echo "Simulator: $udid"
xcrun simctl shutdown "$udid" 2>/dev/null || true
xcrun simctl erase "$udid"
xcrun simctl boot "$udid" || true
xcrun simctl bootstatus "$udid" -b
# Stable status bar for the recordings: 9:41, full battery and signal.
xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
# The sample photos get EXIF capture dates spread over several years (see the script).
dated="$(mktemp -d)"
swift scripts/set-exif-dates.swift Tests/Fixtures/SamplePhotos "$dated"
xcrun simctl addmedia "$udid" "$dated"/*.jpg
rm -rf "$dated"
# The Photos library indexes the new media in the background; a cold CI simulator needs a moment.
sleep 30
xcrun simctl launch "$udid" com.apple.mobileslideshow
sleep 15
xcrun simctl terminate "$udid" com.apple.mobileslideshow
xcrun simctl ui "$udid" appearance light || true

echo "$udid" >&3
