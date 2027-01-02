#!/usr/bin/env bash
# Check that a pull request title follows Conventional Commits.
#
# Usage: check-pr-title.sh "<pull request title>" ["<pull request author>"]
# Automation accounts (Dependabot, Renovate, GitHub Actions) are skipped.
set -euo pipefail

title="${1:-}"
author="${2:-}"

case "$author" in
  dependabot\[bot\]|renovate\[bot\]|github-actions\[bot\])
    echo "PR title check skipped for automation author: $author"
    exit 0
    ;;
esac

if [ -z "$title" ]; then
  echo "::error::pull request title is empty; use Conventional Commits, for example 'feat(ui): add export button'"
  exit 1
fi

pattern='^(build|chore|ci|docs|feat|fix|perf|refactor|revert|style|test)(\([a-z0-9][a-z0-9._/-]*\))?!?: [^[:space:]].*$'
if ! [[ "$title" =~ $pattern ]]; then
  echo "::error::pull request title must follow Conventional Commits (type(scope): summary), for example 'feat(ui): add export button' or 'fix: handle empty rows': $title"
  exit 1
fi

echo "PR title follows Conventional Commits: $title"
