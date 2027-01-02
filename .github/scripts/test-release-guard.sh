#!/usr/bin/env bash
# Tests for release-guard.sh.
#
# Usage: test-release-guard.sh <path-to-release-guard.sh>
#
# Creates temporary git repositories for these cases:
#   (a) breaking marker in range + no "## Breaking changes" section -> blocked
#   (b) breaking marker in range + "## Breaking changes" section    -> passes
#   (c) no breaking marker in range                                 -> passes
#
# Every range has a large commit body after the newest commit, so the marker
# is followed by more output than a pipe buffer holds. The old
# `git log | grep -q` pipeline under pipefail fails silently on this shape.
set -euo pipefail

guard="${1:?usage: test-release-guard.sh <path-to-release-guard.sh>}"
guard="$(cd "$(dirname "$guard")" && pwd)/$(basename "$guard")"
test -f "$guard" || { echo "release guard script not found: $guard" >&2; exit 2; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

make_history() { # <dir> <git-commit-args...>
  local dir="$1"
  shift
  mkdir -p "$dir"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.name "Release Guard Test"
  git -C "$dir" config user.email "test@example.com"
  mkdir -p "$dir/.github/release-notes"
  echo "base" > "$dir/file.txt"
  git -C "$dir" add file.txt
  git -C "$dir" commit -q -m "chore: base"
  git -C "$dir" tag v0.1.0
  {
    echo "chore: large body after the newest commit"
    head -c 200000 /dev/zero | tr '\0' 'x'
  } > "$work/big-message"
  git -C "$dir" commit -q --allow-empty -F "$work/big-message"
  git -C "$dir" commit -q --allow-empty "$@"
  git -C "$dir" tag v0.2.0
}

passed=0
failed=0
check() { # <name> <block|allow> <dir> <notes>
  local name="$1" expected="$2" dir="$3" notes="$4"
  local out status
  set +e
  out="$(bash "$guard" "$dir" v0.2.0 "$notes" 2>&1)"
  status=$?
  set -e
  if [ "$expected" = "block" ] && [ "$status" -ne 0 ]; then
    echo "PASS: $name (exit $status) -> $out"
    passed=$((passed + 1))
  elif [ "$expected" = "allow" ] && [ "$status" -eq 0 ]; then
    echo "PASS: $name (exit 0) -> $out"
    passed=$((passed + 1))
  else
    echo "FAIL: $name (expected $expected, got exit $status) -> $out"
    failed=$((failed + 1))
  fi
}

notes=".github/release-notes/v0.2.0.md"

# (a) breaking marker in range + no Breaking changes section -> blocked
dir="$work/a1"
make_history "$dir" -m "feat!: drop the old flag"
check "a1 feat!: marker, no notes file" block "$dir" "$notes"

dir="$work/a2"
make_history "$dir" -m "feat: remove the old flag" -m "BREAKING CHANGE: the old flag is gone"
printf '## Highlights\n- The old flag is gone.\n' > "$dir/$notes"
check "a2 BREAKING CHANGE trailer, notes without Breaking changes" block "$dir" "$notes"

dir="$work/a3"
make_history "$dir" -m "fix: change the default port" -m "BREAKING-CHANGE: scripts must use the new port"
check "a3 BREAKING-CHANGE trailer, no notes file" block "$dir" "$notes"

# (b) breaking marker in range + Breaking changes section -> passes
dir="$work/b"
make_history "$dir" -m "feat!: drop the old flag"
printf '## Breaking changes\n- The old flag is removed — use the new flag.\n' > "$dir/$notes"
check "b feat!: marker, notes with Breaking changes" allow "$dir" "$notes"

# (c) no breaking marker in range -> passes
dir="$work/c"
make_history "$dir" -m "feat: add a small flag"
check "c no breaking marker, no notes file" allow "$dir" "$notes"

echo "Release guard tests: ${passed} passed, ${failed} failed"
if [ "$failed" -ne 0 ]; then
  exit 1
fi
