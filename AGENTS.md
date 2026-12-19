# Agent instructions

PrintFamilyPhoto is a native iOS app (SwiftUI, iPhone, iOS 17+) for printing family photos.

- Building and testing need macOS with Xcode. Elsewhere you can edit files but not run the gates:
  say so, and never report a gate as passed without running it.
- Fast gate, after each change: `just lint`. Long gate, before a pull request: `just longgate`.
- Python tools run through `uv`/`uvx` (for example chantier) must pass `--config-file uv.toml`, so
  a corporate mirror in the user's `~/.config/uv/uv.toml` is not used.
- For any change, read [constitution.md](constitution.md).
