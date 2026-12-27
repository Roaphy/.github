#!/usr/bin/env bash
# Roaphy Gate - shared compliance checks for Roaphy repositories.
#
# Usage:
#   roaphy-gate.sh [--strict|--no-strict] [--target DIR]
#
# Environment:
#   GATE_STRICT=true|false   Fail on findings (default true). When false,
#                            findings are reported as warnings and exit is 0.
#
# Checks:
#   1. Required files: LICENSE (Apache-2.0 text), AUTHORS, MAINTAINERS.md,
#      README.md, .gitignore, .gitattributes, .editorconfig.
#   2. Workflows: every action and reusable workflow is pinned to a full
#      40-character commit SHA (only local ./ references are exempt), and
#      every workflow declares a top-level permissions: block.
#   3. No tracked scratch or secret artifacts: .tmpedit/, .env, *.pem, *.key,
#      *.bundle.
#   4. README.md: no personal email addresses, at most 4 top-level badges, and
#      no broken relative file links. Fenced code blocks are ignored.
set -uo pipefail

STRICT="${GATE_STRICT:-true}"
TARGET="."

usage() {
  sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --strict)
      STRICT="true"
      ;;
    --no-strict|--relaxed)
      STRICT="false"
      ;;
    --target)
      if [ "$#" -lt 2 ]; then
        echo "Roaphy Gate: --target needs a directory" >&2
        exit 2
      fi
      TARGET="$2"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Roaphy Gate: unknown argument: $1" >&2
      exit 2
      ;;
  esac
  shift
done

case "$STRICT" in
  true|false) ;;
  *)
    echo "Roaphy Gate: GATE_STRICT must be 'true' or 'false' (got: $STRICT)" >&2
    exit 2
    ;;
esac

if ! cd "$TARGET" 2>/dev/null; then
  echo "Roaphy Gate: target directory not found: $TARGET" >&2
  exit 2
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Roaphy Gate: $TARGET is not a git repository" >&2
  exit 2
fi

problems=0

report() {
  local file="$1"
  local line="$2"
  local message="$3"
  local kind="error"
  problems=$((problems + 1))
  if [ "$STRICT" = "false" ]; then
    kind="warning"
  fi
  if [ -n "$line" ]; then
    printf '::%s file=%s,line=%s::%s\n' "$kind" "$file" "$line" "$message"
  else
    printf '::%s file=%s::%s\n' "$kind" "$file" "$message"
  fi
}

echo "Roaphy Gate: target=$(pwd) strict=$STRICT"

# ---------------------------------------------------------------------------
# 1. Required files
# ---------------------------------------------------------------------------
for required in LICENSE AUTHORS MAINTAINERS.md README.md .gitignore .gitattributes .editorconfig; do
  if [ ! -f "$required" ]; then
    report "$required" "" "required file is missing: $required"
  fi
done

if [ -f LICENSE ]; then
  if ! grep -q "Apache License" LICENSE || ! grep -q "Version 2.0" LICENSE; then
    report "LICENSE" "" "LICENSE must contain the Apache License 2.0 text ('Apache License' and 'Version 2.0')"
  fi
fi

# ---------------------------------------------------------------------------
# 2. Workflow pinning and permissions
# ---------------------------------------------------------------------------
shopt -s nullglob
workflow_files=(.github/workflows/*.yml .github/workflows/*.yaml)
shopt -u nullglob

for wf in "${workflow_files[@]}"; do
  if ! grep -qE '^permissions[[:space:]]*:' "$wf"; then
    report "$wf" "1" "workflow is missing an explicit top-level 'permissions:' block"
  fi

  while IFS=$'\t' read -r lineno value; do
    case "$value" in
      ./*)
        # Local action or reusable workflow from the same repository.
        continue
        ;;
    esac
    if ! [[ "$value" =~ @[0-9a-fA-F]{40}$ ]]; then
      report "$wf" "$lineno" "action or reusable workflow is not pinned to a 40-character commit SHA: $value"
    fi
  done < <(awk '
    {
      line = $0
      sub(/[[:space:]]+#.*$/, "", line)
      if (match(line, /^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*/)) {
        value = substr(line, RLENGTH + 1)
        sub(/[[:space:]]+$/, "", value)
        first = substr(value, 1, 1)
        if (length(value) >= 2 && (first == "\"" || first == "\047") && substr(value, length(value), 1) == first) {
          value = substr(value, 2, length(value) - 2)
        }
        if (value != "") {
          printf "%d\t%s\n", NR, value
        }
      }
    }
  ' "$wf")
done

# ---------------------------------------------------------------------------
# 3. Tracked scratch and secret artifacts
# ---------------------------------------------------------------------------
while IFS= read -r -d '' path; do
  base="${path##*/}"
  case "$path" in
    .tmpedit|.tmpedit/*|*/.tmpedit|*/.tmpedit/*)
      report "$path" "" "tracked scratch directory or file: .tmpedit/"
      continue
      ;;
  esac
  case "$base" in
    .env|*.pem|*.key|*.bundle)
      report "$path" "" "tracked secret or scratch artifact: $base"
      ;;
  esac
done < <(git ls-files -z)

# ---------------------------------------------------------------------------
# 4. README.md checks
# ---------------------------------------------------------------------------
if [ -f README.md ]; then
  # 4a. Personal email addresses, ignoring fenced code blocks.
  # Generic placeholder domains and GitHub noreply addresses are allowed.
  email_re='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z][A-Za-z]+'
  while IFS=$'\t' read -r lineno addr; do
    case "$addr" in
      *@users.noreply.github.com|*@noreply.github.com|*@example.com|*@example.org|*@example.net|git@github.*)
        continue
        ;;
    esac
    report "README.md" "$lineno" "README.md contains a personal email address: $addr"
  done < <(EMAIL_RE="$email_re" awk '
    BEGIN { re = ENVIRON["EMAIL_RE"] }
    /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; next }
    in_fence { next }
    {
      line = $0
      while (match(line, re)) {
        printf "%d\t%s\n", FNR, substr(line, RSTART, RLENGTH)
        line = substr(line, RSTART + RLENGTH)
      }
    }
  ' README.md)

  # 4b. Top-level badges (lines starting at column 0 with ![ or [![).
  badge_count="$(awk '
    /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; next }
    in_fence { next }
    /^\[?!\[/ { count++ }
    END { print count + 0 }
  ' README.md)"
  if [ "$badge_count" -gt 4 ]; then
    report "README.md" "" "README.md has $badge_count top-level badges (maximum is 4)"
  fi

  # 4c. Broken relative file links, ignoring fenced code blocks.
  while IFS=$'\t' read -r lineno target; do
    case "$target" in
      ''|\#*|http://*|https://*|mailto:*|tel:*|data:*|ftp://*|//*|/*)
        continue
        ;;
    esac
    clean="${target%%#*}"
    clean="${clean%%\?*}"
    if [ -z "$clean" ]; then
      continue
    fi
    clean="${clean//%20/ }"
    if [ ! -e "$clean" ]; then
      report "README.md" "$lineno" "README.md has a broken relative link: $target"
    fi
  done < <(awk '
    /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; next }
    in_fence { next }
    {
      line = $0
      if (match(line, /^[[:space:]]*\[[^]]+\]:[[:space:]]*[^[:space:]]+/)) {
        value = substr(line, RSTART, RLENGTH)
        sub(/^[[:space:]]*\[[^]]+\]:[[:space:]]*/, "", value)
        gsub(/^<|>$/, "", value)
        printf "%d\t%s\n", FNR, value
      }
      pos = 0
      while ((idx = index(substr(line, pos + 1), "](")) > 0) {
        start = pos + idx + 2
        rest = substr(line, start)
        closepos = index(rest, ")")
        if (closepos == 0) {
          break
        }
        value = substr(rest, 1, closepos - 1)
        gsub(/^[[:space:]]+/, "", value)
        if (substr(value, 1, 1) == "<") {
          sub(/^</, "", value)
          sub(/>.*$/, "", value)
        } else {
          sub(/[[:space:]].*$/, "", value)
        }
        gsub(/^<|>$/, "", value)
        printf "%d\t%s\n", FNR, value
        pos = start + closepos - 1
      }
    }
  ' README.md)
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
if [ "$problems" -gt 0 ]; then
  if [ "$STRICT" = "true" ]; then
    echo "Roaphy Gate: FAILED ($problems problem(s))."
    exit 1
  fi
  echo "Roaphy Gate: passed with warnings ($problems problem(s); strict=false)."
  exit 0
fi

echo "Roaphy Gate: PASSED."
exit 0
