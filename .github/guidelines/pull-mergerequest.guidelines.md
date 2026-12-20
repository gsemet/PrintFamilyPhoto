---
name: GitHub Pull Request Guideline
version: 1.0
description: Guidelines for preparing clear, evidence-informed GitHub pull requests
metadata:
  owner: Gaetan Semet
  keywords: [pull-requests, github, reviews, evidence, code-review]
  guideline-id: 58cfe514-7836-490b-90ef-d03ef0f8ddee
---

# GitHub Pull Request Guideline

Use these guidelines when preparing a GitHub pull request.
The target repository's own contribution rules and applicable pull request template take
precedence.

## Follow the repository template

1. Check the target repository for its applicable pull request template and contribution rules.
   Common GitHub locations include `.github/PULL_REQUEST_TEMPLATE.md`,
   `.github/pull_request_template.md`, `.github/PULL_REQUEST_TEMPLATE/`,
   `PULL_REQUEST_TEMPLATE.md`, `docs/PULL_REQUEST_TEMPLATE.md`, and `CONTRIBUTING.md`.
2. Follow the selected template's structure and instructions.
   Do not replace it with this guideline's fallback template.
3. Add supporting details only where the repository's template and rules allow.
   Do not create or change a repository's pull request template just because this guideline is
   installed.
4. If multiple templates exist under `.github/PULL_REQUEST_TEMPLATE/` and it is unclear which
   applies, ask which to use.
5. Use the fallback below only when no applicable repository template exists.

## Follow GitHub pull request conventions

1. Write a clear, concise pull request title that follows the repository's commit convention
   (for example, Conventional Commits when required or when squash merges are enabled).
2. Link related GitHub issues using closing keywords (`Closes #123`, `Fixes #123`) only when
   merging resolves the issue; otherwise reference them with `Refs #123`.
3. Open the pull request as a **Draft** while implementation, required checks, or evidence are
   still in progress.
   Mark it **Ready for review** only when it is ready for review or merge.
4. Keep pull requests focused and reviewable, and explicitly call out any prerequisite or
   stacked pull requests.

## Write for reviewers

Explain the change for reviewers and future maintainers who were not part of the implementation.
Describe the problem or motivation, what the change delivers, and what its effects are.
Use clear, user-facing language and explain project-specific terms when needed.
Keep internal task identifiers and implementation-session details out of the main narrative unless
the repository asks for them.

## Plan appropriate evidence

While planning the work, consider what evidence will help reviewers verify the pull request and
arrange to collect it during development or at the end.
Choose evidence that suits the change; examples include before/after screenshots, short screen
recordings, CLI outputs, or benchmark results.
Use GitHub-flavored Markdown tables or collapsible `<details>` sections when they make visual
comparisons or long outputs easier to scan.
Do not assume every change needs the same evidence.

## Fallback template

When no repository template applies, use and adapt this single fallback template.
Keep its sections and order unless they are genuinely irrelevant to the change.

```markdown
## Summary

<!-- Explain the problem or motivation and what this pull request achieves.
Link related issues (for example, `Closes #123` or `Refs #123`) when applicable. -->

## Deliverables

<!-- Describe what the reader receives. Include a small diagram, example, or other supporting
material when it helps explain the change; omit visuals that add no useful context.
When possible, especially for visual changes, show before/after screenshots in a Markdown table
or code changes using diff blocks. -->

## Changes

<!-- Summarize the important changes without reproducing a line-by-line diff. -->

## Impacts

<!-- Explain what affected users or developers will notice.
Include relevant evidence when useful. -->

## Blast radius

<!-- Identify affected areas, notable risks, and rollback considerations. -->

## Test plan

<!-- List local checks and GitHub Actions workflows actually run and their outcomes.
Use GitHub task checkboxes to distinguish completed checks (`- [x]`) from pending ones (`- [ ]`),
and note checks that were not run or are not applicable. -->
```

## Report accurately

Only claim checks, GitHub Actions runs, or outcomes that are supported by what was actually
observed.
State whether checks remain pending, failed, or were not run, and explain relevant gaps in
evidence.
Do not present missing screenshots, metrics, test results, or pending GitHub Actions workflows
as successful.
