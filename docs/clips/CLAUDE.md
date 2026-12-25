# PrintFamilyPhoto — AI Video Editing Workspace (`docs/clips/`)

This file guides AI coding and video-editing agents working inside `docs/clips/`.
All workspace documentation, scripts, and captions defaults are in English (per repository `constitution.md`); localized variants may be produced for any of the app's 10 supported languages (EN, FR, ES, DE, IT, PT, JA, KO, ZH-Hans, AR).

## What PrintFamilyPhoto Is

**PrintFamilyPhoto** is a native iOS & iPadOS SwiftUI app (iOS 17+) that prints family photos straight to AirPrint with their EXIF capture date overlaid only at print time—never modifying originals in Apple Photos.

Key selling points to highlight in promo clips:
- **Zero library clutter:** capture dates are added on the fly at print time, never burned into saved copies.
- **One-step flow:** browse Photos & Collections in-app, or share directly from Apple Photos via the Share Extension.
- **Thoughtful date styling:** 6 visual styles (`Aa 1`–`Aa 6`), Top/Bottom × Left/Center/Right placement, `Long` / `Short` / `ISO` formats, optional time, saved automatically as defaults.
- **True photo-paper printing:** full-bleed `10×15 cm` (4×6 in), `13×18 cm`, and `A4` with automatic 90° rotation for landscape photos.
- **Private & local:** 100% on-device, no account, no cloud upload, no ads, no subscription.

## Where Files Live

```text
docs/clips/
├── CLAUDE.md              # This guide (workspace map, style rules, CLI recipes)
├── README.md              # Quick folder index
├── YYYY-MM-DD-<name>/     # One finished clip: STORYBOARD.md, sources, .mp4, .webm, .gif
├── raw-videos/            # Unedited simulator/device recordings & raw voiceovers
├── references/            # Storyboards, scripts, App Store preview specs, shot lists
├── inspirations/          # Downloaded reference clips (via yt-dlp) & moodboards
├── brand-kit/             # PrintFamilyPhoto colors, typography, and app-asset pointers
├── assets/
│   ├── music/             # Background music beds + ATTRIBUTION.md
│   ├── sfx/               # Shutter, paper, tap, whoosh SFX + ATTRIBUTION.md
│   ├── images/            # Device frames, paper textures, graphic overlays
│   └── fonts/             # Open-licensed font files (SIL OFL / Apache 2.0)
├── skills/                # Project-local video skills & editing playbooks
├── projects/              # Per-clip projects (Remotion, Hyperframes, Lemo-Opuscar, FFmpeg)
│   └── remotion-starter/  # Pre-verified Remotion starter template
└── exports/               # Final renders (.mp4), captions (.srt/.vtt), thumbnails
```

Existing repo media you can reuse directly without copying:
- App icon (`1024×1024`): `Sources/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon.png`
- Simulator screenshots: `docs/demo/screenshots/`
- Baseline demo videos: `docs/demo/use-case-1-print-from-app.mp4`, `docs/demo/use-case-2-share-from-photos.mp4`

## Editing Preferences & Style Rules

- **Formats:**
  - Vertical reels / App Store portrait previews: `1080×1920` (9:16), 30 fps (or 24 fps for cinematic cuts), H.264 `yuv420p`, AAC 48 kHz.
  - Landscape showcase / YouTube / GitHub Pages: `1920×1080` (16:9), 30 fps or 24 fps.
- **Pacing:** Hook in the first 2 seconds with a relatable parent/family problem; show the real app UI clearly; avoid frantic cuts that hide the printed date detail.
- **Visual identity:** Anchor graphics in the app icon palette—Deep Navy `#10265C`, Teal `#16A0A0`, Warm Sun Amber `#FFC43D`, and crisp Photo Paper White `#FFFFFF`—with clean SF Pro or editorial serif captions.
- **Audio mix:** Voiceover clear and forward (`-14` to `-16 LUFS` integrated); warm acoustic/light music ducked to `-24` to `-28 dB` beneath speech; subtle tactile SFX (shutter click, soft paper slide, gentle tap).
- **Captions:** Always generate `.srt` captions with Whisper (`whisper-cli`) and verify spelling of "PrintFamilyPhoto", "AirPrint", and "EXIF" before burning in or embedding in Remotion/Hyperframes.
- **Git hygiene:** Heavy media binaries (`.mp4`, `.mov`, `.wav`, `.mp3`, etc.), `node_modules/`, and render caches inside `docs/clips/` are gitignored. Commit scripts, storyboards, Remotion/Hyperframes source code, configs, `README.md`, and `ATTRIBUTION.md`.

## Installed Tools & Quick Recipes

### 1. FFmpeg & FFprobe
Installed via Homebrew (`/opt/homebrew/bin/ffmpeg`).
```sh
# Inspect clip metadata
ffprobe -v error -show_format -show_streams docs/demo/use-case-1-print-from-app.mp4

# Normalize audio and export H.264/AAC MP4
ffmpeg -i input.mov -c:v libx264 -pix_fmt yuv420p -crf 18 -c:a aac -b:a 192k docs/clips/exports/output.mp4
```

### 2. yt-dlp (Reference & Inspiration Downloads)
Installed via Homebrew (`/opt/homebrew/bin/yt-dlp`).
```sh
# Inspect metadata without downloading
yt-dlp --dump-json --no-download "<url>"

# Download reference clip into inspirations/
yt-dlp -f "bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]" -o "docs/clips/inspirations/%(title)s.%(ext)s" "<url>"
```

### 3. Whisper (`whisper.cpp` / `whisper-cli`) — Transcripts & Captions
Installed via Homebrew (`/opt/homebrew/bin/whisper-cli`) with Apple Silicon Metal acceleration.
Multilingual base model cached at `~/.cache/whisper/ggml-base.bin`.
```sh
# Extract 16 kHz mono WAV from a video
ffmpeg -y -i input.mp4 -ar 16000 -ac 1 -c:a pcm_s16le /tmp/audio.wav

# Generate .srt, .vtt, and .txt transcripts
whisper-cli -m ~/.cache/whisper/ggml-base.bin -f /tmp/audio.wav -osrt -ovtt -otxt -of docs/clips/exports/captions
```

### 4. Remotion
Starter template ready in `docs/clips/projects/remotion-starter/`. Copy it for new React-based promo clips, or scaffold a fresh one:
```sh
npx create-video@latest --yes --blank docs/clips/projects/<clip-name>
cd docs/clips/projects/<clip-name>
npm run dev                  # Open Remotion Studio
npx remotion render          # Render MP4
```

### 5. Hyperframes
Installed globally via npm (`hyperframes` CLI).
```sh
hyperframes doctor                                  # Check local environment
hyperframes init docs/clips/projects/<clip-name>    # Create a new HTML/CSS/JS video project
hyperframes preview                                 # Live browser preview
hyperframes render -o ../../exports/<clip-name>.mp4 # Deterministic MP4 render
```

### 6. Openverse & Free Sound Effects (`scripts/fetch-clip-media.py`)
No API key required. Searches **Openverse** (Freesound SFX, Jamendo music, Wikimedia Commons audio, Flickr/Wikimedia images) and **Wikimedia Commons** directly, downloads files into `docs/clips/assets/<type>/`, and appends license attribution to `ATTRIBUTION.md`.
```sh
# Search & download sound effects (Freesound via Openverse)
python3 scripts/fetch-clip-media.py sfx "camera shutter" --limit 5
python3 scripts/fetch-clip-media.py sfx "camera shutter" --download 1

# Search & download sound effects (Wikimedia Commons direct)
python3 scripts/fetch-clip-media.py sfx "shutter" --provider wikimedia --download 1

# Search & download background music (Jamendo via Openverse, commercial-safe)
python3 scripts/fetch-clip-media.py music "warm acoustic" --commercial --download 1

# Search & download openly licensed images
python3 scripts/fetch-clip-media.py image "photo album" --commercial --download 1
```

### 7. Installed AI Plugins
- **Lemo-Opuscar** (`lemo-opuscar@lemolab`) — Code-rendered film direction & scoring.
- **Impeccable** (`impeccable@impeccable`) — Design craft, typography, and motion review.
- When running Python tools via `uv`/`uvx`, always pass `--config-file uv.toml` from the repository root so public PyPI is used.
