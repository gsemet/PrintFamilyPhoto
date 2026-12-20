# Agent instructions

PrintFamilyPhoto is a native iOS app (SwiftUI, iPhone, iOS 17+) for printing family photos.

- Building and testing need macOS with Xcode. Elsewhere you can edit files but not run the gates:
  say so, and never report a gate as passed without running it.
- Fast gate, after each change: `just lint`. Long gate, before a pull request: `just longgate`.
- Python tools run through `uv`/`uvx` (for example chantier) must pass `--config-file uv.toml`, so
  a corporate mirror in the user's `~/.config/uv/uv.toml` is not used.
- For any change, read [constitution.md](constitution.md).

## Guidelines

Managed via [`ai-guidelines`](https://github.com/gsemet/ai-guidelines) (`guidelines.yml`,
`just update-guidelines`). Read the relevant guideline before committing or opening a pull request:

- [`.github/guidelines/git-commit-message.guidelines.md`](.github/guidelines/git-commit-message.guidelines.md):
  Writing Conventional Commit messages (required for all commits).
- [`.github/guidelines/pull-mergerequest.guidelines.md`](.github/guidelines/pull-mergerequest.guidelines.md):
  Preparing clear, evidence-informed GitHub pull requests.

Precedence rule:

- `constitution.md` > `AGENTS.md` > Guidelines > skills > other prompts
