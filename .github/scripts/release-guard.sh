#!/usr/bin/env bash
# Block a release when a commit in the tag range has a breaking change marker
# (!:, BREAKING CHANGE, or BREAKING-CHANGE) but the notes file has no
# "## Breaking changes" section.
#
# Usage: release-guard.sh <repo-dir> <tag> [notes-file] [previous-tag]
#
# The guard captures the commit list first and then searches the captured text.
# It never pipes git log into grep -q: under set -o pipefail, grep -q exits on
# the first match, git log gets SIGPIPE, and the pipeline reports failure even
# though the marker exists.
set -euo pipefail

usage="usage: release-guard.sh <repo-dir> <tag> [notes-file] [previous-tag]"
repo_dir="${1:?$usage}"
tag="${2:?$usage}"
notes_file="${3:-.github/release-notes/${tag}.md}"
previous_tag="${4:-}"

if ! git -C "$repo_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "::error::release guard: not a git repository: $repo_dir"
  exit 1
fi

if [ -z "$previous_tag" ]; then
  previous_tag="$(git -C "$repo_dir" describe --tags --abbrev=0 "${tag}^" 2>/dev/null || true)"
fi

if [ -z "$previous_tag" ]; then
  echo "Release guard: no previous tag before ${tag}; nothing to check."
  exit 0
fi

case "$notes_file" in
  /*) ;;
  *) notes_file="${repo_dir}/${notes_file}" ;;
esac

commits="$(git -C "$repo_dir" log --format='%s%n%b' "${previous_tag}..${tag}")"
work="$(mktemp)"
trap 'rm -f "$work"' EXIT
printf '%s\n' "$commits" > "$work"

marker_re='^[A-Za-z]+(\([^)]*\))?!:|BREAKING[ -]CHANGE'
if ! grep -qE "$marker_re" "$work"; then
  echo "Release guard: no breaking change marker in ${previous_tag}..${tag}."
  exit 0
fi

if [ ! -f "$notes_file" ]; then
  echo "::error::breaking change commit found in ${previous_tag}..${tag}, but ${notes_file} does not exist; add a '## Breaking changes' section"
  exit 1
fi
if ! grep -q '^## Breaking changes$' "$notes_file"; then
  echo "::error::breaking change commit found in ${previous_tag}..${tag}, but ${notes_file} has no '## Breaking changes' section"
  exit 1
fi

echo "Release guard: breaking change marker found in ${previous_tag}..${tag} and ${notes_file} has a '## Breaking changes' section."
