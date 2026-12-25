# Exports

Final rendered deliverables ready for review or publishing:

- Master renders (`<project>-<aspect>-<lang>-v<N>.mp4`, e.g. `launch-teaser-9x16-en-v1.mp4`)
- Sidecar subtitles (`.srt`, `.vtt`) generated with Whisper (`whisper-cli`)
- Poster frames / video thumbnails (`.png`, `.jpg`)

> Rendered video binaries in this folder are gitignored by default to keep the Git repository lightweight. Only commit small published assets explicitly (e.g. `git add -f`) when intended for GitHub Pages or documentation.
