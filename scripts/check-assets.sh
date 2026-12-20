#!/usr/bin/env bash
set -euo pipefail

# Validates localizations, printf specifiers, app icon requirements, and privacy/signing hygiene.

echo "==> Checking Localizable.strings syntax, key parity and format specifiers across all locales"
python3 - <<'PY'
import glob, os, plistlib, re, subprocess, sys

res_dir = "Sources/Shared/Resources"
lprojs = sorted(glob.glob(os.path.join(res_dir, "*.lproj")))
if not lprojs:
    sys.exit("ERROR: No .lproj directories found under " + res_dir)

locales = [os.path.basename(p).removesuffix(".lproj") for p in lprojs]
mappings = {}

for lproj, locale in zip(lprojs, locales):
    strings_path = os.path.join(lproj, "Localizable.strings")
    if not os.path.isfile(strings_path):
        sys.exit(f"ERROR: Missing {strings_path}")
    subprocess.run(["plutil", "-lint", "-s", strings_path], check=True)
    xml_bytes = subprocess.check_output(["plutil", "-convert", "xml1", "-o", "-", strings_path])
    mapping = plistlib.loads(xml_bytes)
    if not mapping:
        sys.exit(f"ERROR: Empty strings file {strings_path}")
    mappings[locale] = mapping

    info_strings = os.path.join(lproj, "InfoPlist.strings")
    if not os.path.isfile(info_strings):
        sys.exit(f"ERROR: Missing {info_strings}")
    subprocess.run(["plutil", "-lint", "-s", info_strings], check=True)
    info_xml = subprocess.check_output(["plutil", "-convert", "xml1", "-o", "-", info_strings])
    info_map = plistlib.loads(info_xml)
    if not info_map.get("NSPhotoLibraryUsageDescription"):
        sys.exit(f"ERROR: Missing NSPhotoLibraryUsageDescription in {info_strings}")

    for sdict in glob.glob(os.path.join(lproj, "*.stringsdict")):
        subprocess.run(["plutil", "-lint", "-s", sdict], check=True)

privacy_manifest = "Sources/Shared/PrivacyInfo.xcprivacy"
if not os.path.isfile(privacy_manifest):
    sys.exit(f"ERROR: Missing {privacy_manifest}")
subprocess.run(["plutil", "-lint", "-s", privacy_manifest], check=True)
with open(privacy_manifest, "rb") as f:
    privacy = plistlib.load(f)
if privacy.get("NSPrivacyTracking") is not False:
    sys.exit("ERROR: NSPrivacyTracking must be false in PrivacyInfo.xcprivacy")
api_types = {entry.get("NSPrivacyAccessedAPIType") for entry in privacy.get("NSPrivacyAccessedAPITypes", [])}
for required_api in ("NSPrivacyAccessedAPICategoryUserDefaults", "NSPrivacyAccessedAPICategoryFileTimestamp"):
    if required_api not in api_types:
        sys.exit(f"ERROR: Missing {required_api} in {privacy_manifest}")

base = mappings.get("en")
if not base:
    sys.exit("ERROR: Missing English (en) base localization")

spec_re = re.compile(r"%(?:\d+\$)?(?:ll|l|z)?[@dDuUxXoOfeEgGcCsSp]")
base_keys = set(base.keys())

for locale, mapping in mappings.items():
    keys = set(mapping.keys())
    missing = sorted(base_keys - keys)
    extra = sorted(keys - base_keys)
    if missing or extra:
        sys.exit(f"ERROR: Locale {locale} key mismatch. missing={missing} extra={extra}")
    for key, val in mapping.items():
        if spec_re.findall(base[key]) != spec_re.findall(val):
            sys.exit(f"ERROR: Format specifier mismatch in {locale} for key {key!r}: {val!r}")

# Verify project.yml declares the exact same locales for both targets
with open("project.yml", "r", encoding="utf-8") as f:
    yml = f.read()
blocks = re.findall(r"CFBundleLocalizations:\n((?:\s+-\s+\S+\n)+)", yml)
if len(blocks) < 2:
    sys.exit("ERROR: Expected CFBundleLocalizations on both app and share extension targets in project.yml")
for idx, block in enumerate(blocks):
    declared = sorted(re.findall(r"-\s+(\S+)", block))
    if declared != sorted(locales):
        sys.exit(f"ERROR: Target {idx} CFBundleLocalizations {declared} != .lproj locales {sorted(locales)}")

print(f"OK: {len(locales)} locales validated ({', '.join(locales)}), {len(base_keys)} keys each.")
PY

echo "==> Checking AppIcon.png (1024x1024, opaque RGB without alpha)"
ICON="Sources/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
W=$(sips -g pixelWidth "$ICON" | awk '/pixelWidth/{print $2}')
H=$(sips -g pixelHeight "$ICON" | awk '/pixelHeight/{print $2}')
ALPHA=$(sips -g hasAlpha "$ICON" | awk '/hasAlpha/{print $2}')
if [ "$W" != "1024" ] || [ "$H" != "1024" ] || [ "$ALPHA" != "no" ]; then
  echo "ERROR: AppIcon.png must be 1024x1024 with hasAlpha=no (got ${W}x${H}, hasAlpha=${ALPHA})"
  exit 1
fi
echo "OK: AppIcon.png is ${W}x${H}, hasAlpha=${ALPHA}."

echo "==> Checking privacy, signing hygiene and EXIF GPS metadata via ImageIO"
if git ls-files | grep -qiE '\.mobileprovision$|\.p12$|\.p8$|\.cer$|^LocalSigning\.xcconfig$'; then
  echo "ERROR: Signing artifact tracked in git"
  exit 1
fi
if git grep -nE 'DEVELOPMENT_TEAM\s*[:=]\s*"?[A-Z0-9]{10}"?|local\.pfp\.' -- ':!scripts/check-assets.sh' >/dev/null 2>&1; then
  echo "ERROR: Personal signing setting found in tracked files"
  git grep -nE 'DEVELOPMENT_TEAM\s*[:=]\s*"?[A-Z0-9]{10}"?|local\.pfp\.' -- ':!scripts/check-assets.sh'
  exit 1
fi

swift - <<'SWIFT'
import Foundation
import ImageIO

let dir = URL(fileURLWithPath: "Tests/Fixtures/SamplePhotos")
let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension.lowercased() == "jpg" }
    .sorted { $0.lastPathComponent < $1.lastPathComponent }

for url in files {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] else { continue }
    if let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any], !gps.isEmpty {
        fputs("ERROR: GPS EXIF metadata found in \(url.lastPathComponent)\n", stderr)
        exit(1)
    }
}
print("OK: Verified \(files.count) sample photos have zero GPS EXIF metadata.")
SWIFT
