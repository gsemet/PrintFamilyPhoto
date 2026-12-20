#!/usr/bin/env python3
"""Bumps MARKETING_VERSION and CURRENT_PROJECT_VERSION in project.yml and creates a release commit."""

from __future__ import annotations

import argparse
import pathlib
import re
import shutil
import subprocess
import sys


SEMVER_RE = re.compile(r"^\d+\.\d+\.\d+$")
PROJECT_YML = pathlib.Path("project.yml")


def read_versions(text: str) -> tuple[str, int]:
    mv = re.search(r'^(\s*MARKETING_VERSION:\s*)"([^"]+)"', text, re.MULTILINE)
    bv = re.search(r'^(\s*CURRENT_PROJECT_VERSION:\s*)"(\d+)"', text, re.MULTILINE)
    if not mv or not bv:
        sys.exit("ERROR: Could not locate MARKETING_VERSION and CURRENT_PROJECT_VERSION in project.yml")
    return mv.group(2), int(bv.group(2))


def main() -> int:
    parser = argparse.ArgumentParser(description="Bump app version & build number and commit.")
    parser.add_argument("version", nargs="?", help="New semantic version (X.Y.Z), e.g. 1.0.1")
    parser.add_argument("--build", type=int, default=None, help="Explicit build number (default: current + 1)")
    parser.add_argument("--no-commit", action="store_true", help="Update files without creating a git commit")
    parser.add_argument("--dry-run", action="store_true", help="Print planned change without modifying files")
    args = parser.parse_args()

    if not PROJECT_YML.is_file():
        sys.exit("ERROR: Run from the repository root (project.yml not found).")

    content = PROJECT_YML.read_text(encoding="utf-8")
    current_version, current_build = read_versions(content)

    if not args.version:
        print(f"Current version: {current_version} (build {current_build})")
        print("Usage: just version X.Y.Z   (for example: just version 1.0.1)")
        return 0

    new_version = args.version.removeprefix("v")
    if not SEMVER_RE.match(new_version):
        sys.exit(f"ERROR: Version '{args.version}' must match X.Y.Z (for example 1.0.1).")

    new_build = args.build if args.build is not None else current_build + 1
    if new_build <= current_build and args.build is None:
        sys.exit(f"ERROR: New build ({new_build}) must be greater than current build ({current_build}).")

    print(f"Bumping version: {current_version} (build {current_build}) -> {new_version} (build {new_build})")
    if args.dry_run:
        return 0

    if not args.no_commit:
        dirty = subprocess.check_output(["git", "status", "--porcelain"], text=True).strip()
        if dirty:
            sys.exit("ERROR: Working tree is not clean. Commit or stash changes before running `just version`.")

    updated = re.sub(
        r'^(\s*MARKETING_VERSION:\s*)"[^"]+"',
        rf'\1"{new_version}"',
        content,
        count=1,
        flags=re.MULTILINE,
    )
    updated = re.sub(
        r'^(\s*CURRENT_PROJECT_VERSION:\s*)"\d+"',
        rf'\1"{new_build}"',
        updated,
        count=1,
        flags=re.MULTILINE,
    )
    PROJECT_YML.write_text(updated, encoding="utf-8")

    if shutil.which("xcodegen"):
        subprocess.run(["xcodegen", "generate"], check=True)
    if pathlib.Path("scripts/check-assets.sh").is_file() and sys.platform == "darwin":
        subprocess.run(["scripts/check-assets.sh"], check=True)

    if args.no_commit:
        print("Updated project.yml (--no-commit set).")
        return 0

    commit_msg = (
        f"chore(release): bump version to {new_version} (build {new_build})\n\n"
        f"Updates the app and share extension marketing version and build number\n"
        f"in preparation for the v{new_version} release.\n"
    )
    subprocess.run(["git", "add", "project.yml"], check=True)
    subprocess.run(["git", "commit", "-F", "-"], input=commit_msg, text=True, check=True)
    print(f"Committed version bump for v{new_version} (build {new_build}).")
    print("Next steps: open a PR, wait for green CI, merge into main, then run `just release-tag`.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
