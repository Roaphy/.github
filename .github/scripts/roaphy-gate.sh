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
#   5. Shell pipelines under pipefail: no early-exit readers (head,
#      grep -q/-m/-l/-L, sed q/Q, awk exit, bare read) on the right side
#      of a pipe in workflow run steps or tracked shell scripts.
set -uo pipefail

STRICT="${GATE_STRICT:-true}"
TARGET="."

usage() {
  sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'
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
# 5. Early-exit pipe readers under pipefail (SIGPIPE risk)
# ---------------------------------------------------------------------------
scan_pipefail_sigpipe() {
  local mode="$1"
  shift
  [ "$#" -gt 0 ] || return 0
  awk -v mode="$mode" '
    BEGIN {
      SQ = "\047"
      DQ = "\""
      BS = "\\"
      cur_file = ""
      reset_file_state()
    }

    function reset_file_state() {
      in_wf_defaults = 0; wf_defaults_indent = -1
      in_wf_defaults_run = 0; wf_defaults_run_indent = -1
      wf_shell = ""
      in_jobs = 0; jobs_indent = -1
      in_job = 0; job_indent = -1
      in_job_defaults = 0; job_defaults_indent = -1
      in_job_defaults_run = 0; job_defaults_run_indent = -1
      job_shell = ""
      in_steps = 0; steps_indent = -1
      in_step = 0; step_item_indent = -1; step_key_indent = -1
      step_shell = ""; has_run = 0; run_n = 0
      in_run_block = 0; run_block_indent = -1; run_block_style = ""
      run_prev_folded = 0; run_prev_blank = 0
      sh_n = 0
      clear_arr(run_lines); clear_arr(run_lnos)
      clear_arr(sh_lines); clear_arr(sh_lnos)
    }

    function flush_file(    init_pf) {
      if (cur_file == "") return
      if (mode == "sh") {
        init_pf = 0
        if (sh_n >= 1 && sh_lines[1] ~ /^#!.*-[A-Za-z]*o[ \t]+pipefail([ \t]|$)/) {
          init_pf = 1
        }
        if (sh_n > 0) scan_lines(sh_lines, sh_lnos, sh_n, init_pf)
      } else {
        flush_step()
      }
    }

    function lead_spaces(s,    k, c, n) {
      n = 0
      for (k = 1; k <= length(s); k++) {
        c = substr(s, k, 1)
        if (c == " ") n++
        else if (c == "\t") n += 2
        else break
      }
      return n
    }

    function trim(s) {
      sub(/^[ \t]+/, "", s)
      sub(/[ \t]+$/, "", s)
      return s
    }

    function ltrim(s) {
      sub(/^[ \t]+/, "", s)
      return s
    }

    function rtrim(s) {
      sub(/[ \t]+$/, "", s)
      return s
    }

    function clear_arr(a,    k) {
      for (k in a) delete a[k]
    }

    function strip_yaml_comment(s,    i, ch, nx, in_s, in_d, prev) {
      in_s = 0; in_d = 0; prev = ""
      for (i = 1; i <= length(s); i++) {
        ch = substr(s, i, 1)
        if (in_s) {
          if (ch == SQ) {
            nx = substr(s, i + 1, 1)
            if (nx == SQ) { i++; prev = SQ; continue }
            in_s = 0
          }
          prev = ch
          continue
        }
        if (in_d) {
          if (ch == BS && i < length(s)) { i++; prev = "x"; continue }
          if (ch == DQ) in_d = 0
          prev = ch
          continue
        }
        if (ch == SQ) { in_s = 1; prev = ch; continue }
        if (ch == DQ) { in_d = 1; prev = ch; continue }
        if (ch == "#" && (i == 1 || prev == " " || prev == "\t")) {
          return rtrim(substr(s, 1, i - 1))
        }
        prev = ch
      }
      return rtrim(s)
    }

    function yaml_unquote(s,    n, f, l, inner, out, i, ch, nx) {
      s = trim(s)
      n = length(s)
      if (n < 2) return s
      f = substr(s, 1, 1)
      l = substr(s, n, 1)
      if (f == SQ && l == SQ) {
        inner = substr(s, 2, n - 2)
        out = ""
        for (i = 1; i <= length(inner); i++) {
          ch = substr(inner, i, 1)
          if (ch == SQ && substr(inner, i + 1, 1) == SQ) {
            out = out SQ
            i++
          } else {
            out = out ch
          }
        }
        return out
      }
      if (f == DQ && l == DQ) {
        inner = substr(s, 2, n - 2)
        out = ""
        for (i = 1; i <= length(inner); i++) {
          ch = substr(inner, i, 1)
          if (ch == BS && i < length(inner)) {
            nx = substr(inner, i + 1, 1)
            if (nx == "n") out = out "\n"
            else if (nx == "t") out = out "\t"
            else if (nx == "r") out = out ""
            else out = out nx
            i++
          } else {
            out = out ch
          }
        }
        return out
      }
      return s
    }

    function emit(lno, msg,    f) {
      f = cur_file
      sub(/^\.\//, "", f)
      printf "%s\t%d\t%s\n", f, lno, msg
    }

    function shell_init_pf(sh,    s, low, t0, t1, rest, nt, toks) {
      s = trim(yaml_unquote(sh))
      if (s == "") return 0
      low = tolower(s)
      nt = split(low, toks, /[ \t]+/)
      t0 = toks[1]
      sub(/^.*\//, "", t0)
      if (t0 == "env" && nt >= 2) {
        t1 = toks[2]
        sub(/^.*\//, "", t1)
        t0 = t1
      }
      if (t0 == "pwsh" || t0 == "pwsh.exe" || t0 == "powershell" || t0 == "powershell.exe" ||
          t0 == "cmd" || t0 == "cmd.exe" || t0 == "python" || t0 == "python3") {
        return -1
      }
      if (s == "bash") return 1
      if (low ~ /(^|[ \t])-[a-z]*o[ \t]+pipefail([ \t]|$)/) return 1
      return 0
    }

    function count_nl(s,    k, c) {
      c = 0
      for (k = 1; k <= length(s); k++) {
        if (substr(s, k, 1) == "\n") c++
      }
      return c
    }

    function is_ident_char(ch) {
      return (ch ~ /[A-Za-z0-9_]/)
    }

    function is_word_start(s, i,    prev) {
      if (i == 1) return 1
      prev = substr(s, i - 1, 1)
      return (prev == " " || prev == "\t" || prev == "\n" || prev == ";" ||
              prev == "&" || prev == "|" || prev == "(" || prev == ")" || prev == "{")
    }

    function find_match_paren(code, open_pos,    len, i, ch, nx, depth, in_s, ansi_s, in_d, bt_end) {
      len = length(code)
      depth = 1
      in_s = 0; ansi_s = 0; in_d = 0
      for (i = open_pos + 1; i <= len; i++) {
        ch = substr(code, i, 1)
        if (in_s) {
          if (ansi_s && ch == BS && i < len) { i++; continue }
          if (ch == SQ) { in_s = 0; ansi_s = 0 }
          continue
        }
        if (in_d) {
          if (ch == BS && i < len) { i++; continue }
          if (ch == "$" && substr(code, i + 1, 1) == "(") {
            i = find_match_paren(code, i + 1)
            continue
          }
          if (ch == "`") {
            bt_end = find_match_bt(code, i, 1)
            i = bt_end
            continue
          }
          if (ch == DQ) in_d = 0
          continue
        }
        if (ch == BS && i < len) { i++; continue }
        if (ch == "#" && is_word_start(code, i)) {
          while (i <= len && substr(code, i, 1) != "\n") i++
          continue
        }
        if (ch == "$" && substr(code, i + 1, 1) == SQ) {
          in_s = 1; ansi_s = 1; i++; continue
        }
        if (ch == SQ) { in_s = 1; ansi_s = 0; continue }
        if (ch == DQ) { in_d = 1; continue }
        if (ch == "`") {
          i = find_match_bt(code, i, 0)
          continue
        }
        if (ch == "(") { depth++; continue }
        if (ch == ")") {
          depth--
          if (depth == 0) return i
        }
      }
      return len + 1
    }

    function find_match_bt(code, open_pos, inside_dq,    len, i, ch, nx) {
      len = length(code)
      for (i = open_pos + 1; i <= len; i++) {
        ch = substr(code, i, 1)
        if (ch == BS && i < len) {
          nx = substr(code, i + 1, 1)
          if (nx == "`" || nx == BS || nx == "$" || (inside_dq && nx == DQ)) {
            i++; continue
          }
        }
        if (ch == "`") return i
      }
      return len + 1
    }

    function unescape_bt(s, inside_dq,    out, i, len, ch, nx) {
      out = ""
      len = length(s)
      for (i = 1; i <= len; i++) {
        ch = substr(s, i, 1)
        if (ch == BS && i < len) {
          nx = substr(s, i + 1, 1)
          if (nx == "`" || nx == BS || nx == "$" || (inside_dq && nx == DQ)) {
            out = out nx
            i++
            continue
          }
        }
        out = out ch
      }
      return out
    }

    function find_match_arith(code, open_pos,    len, i, depth, ch) {
      len = length(code)
      depth = 2
      for (i = open_pos + 2; i <= len; i++) {
        ch = substr(code, i, 1)
        if (ch == "(") depth++
        else if (ch == ")") {
          depth--
          if (depth == 0) return i
        }
      }
      return len + 1
    }

    function tokenize_stage(stage, toks,    len, i, ch, nx, tok, has_tok, in_s, ansi_s, in_d, nt) {
      clear_arr(toks)
      nt = 0
      len = length(stage)
      tok = ""; has_tok = 0
      in_s = 0; ansi_s = 0; in_d = 0
      for (i = 1; i <= len; i++) {
        ch = substr(stage, i, 1)
        if (in_s) {
          if (ansi_s && ch == BS && i < len) {
            tok = tok substr(stage, i + 1, 1)
            i++
            continue
          }
          if (ch == SQ) { in_s = 0; ansi_s = 0; continue }
          tok = tok ch
          continue
        }
        if (in_d) {
          if (ch == BS && i < len) {
            nx = substr(stage, i + 1, 1)
            if (nx == DQ || nx == BS || nx == "$" || nx == "`") {
              tok = tok nx
              i++
              continue
            }
            if (nx == "\n") {
              i++
              continue
            }
            tok = tok ch
            continue
          }
          if (ch == DQ) { in_d = 0; continue }
          tok = tok ch
          continue
        }
        if (ch == BS && i < len) {
          nx = substr(stage, i + 1, 1)
          if (nx == "\n") { i++; continue }
          tok = tok nx
          has_tok = 1
          i++
          continue
        }
        if (ch == "$" && substr(stage, i + 1, 1) == SQ) {
          in_s = 1; ansi_s = 1; has_tok = 1; i++; continue
        }
        if (ch == SQ) { in_s = 1; ansi_s = 0; has_tok = 1; continue }
        if (ch == DQ) { in_d = 1; has_tok = 1; continue }
        if (ch == " " || ch == "\t" || ch == "\n") {
          if (has_tok) {
            toks[++nt] = tok
            tok = ""; has_tok = 0
          }
          continue
        }
        # Drop redirection operators and their targets.
        if (ch == ">" || ch == "<") {
          if (has_tok && tok ~ /^[0-9]+$/) {
            tok = ""; has_tok = 0
          } else if (has_tok && tok == "&" && ch == ">") {
            tok = ""; has_tok = 0
          } else if (has_tok) {
            toks[++nt] = tok
            tok = ""; has_tok = 0
          }
          if (substr(stage, i, 3) == "<<<") i += 2
          else if (substr(stage, i, 2) == ">>" || substr(stage, i, 2) == "<<" ||
                   substr(stage, i, 2) == ">&" || substr(stage, i, 2) == "<&" ||
                   substr(stage, i, 2) == ">|" || substr(stage, i, 2) == "<>") {
            if (substr(stage, i, 3) == "<<-") i += 2
            else i += 1
          }
          # Skip attached or whitespace-separated redirection target word.
          while (i + 1 <= len && (substr(stage, i + 1, 1) == " " || substr(stage, i + 1, 1) == "\t")) i++
          while (i + 1 <= len) {
            nx = substr(stage, i + 1, 1)
            if (nx == " " || nx == "\t" || nx == "\n" || nx == ">" || nx == "<") break
            if (nx == SQ) {
              i++
              while (i + 1 <= len && substr(stage, i + 1, 1) != SQ) i++
              if (i + 1 <= len) i++
            } else if (nx == DQ) {
              i++
              while (i + 1 <= len) {
                if (substr(stage, i + 1, 1) == BS && i + 2 <= len) { i += 2; continue }
                if (substr(stage, i + 1, 1) == DQ) { i++; break }
                i++
              }
            } else if (nx == BS && i + 2 <= len) {
              i += 2
            } else {
              i++
            }
          }
          continue
        }
        tok = tok ch
        has_tok = 1
      }
      if (has_tok) toks[++nt] = tok
      return nt
    }

    function apply_set_pipefail(stage, pf,    nt, toks, i, tok) {
      nt = tokenize_stage(stage, toks)
      i = 1
      while (i <= nt && (toks[i] == "then" || toks[i] == "do" || toks[i] == "else" ||
                         toks[i] == "{" || toks[i] == "!" || toks[i] == "time")) {
        i++
      }
      if (i > nt || toks[i] != "set") return pf
      for (i = i + 1; i <= nt; i++) {
        tok = toks[i]
        if (tok == "--") break
        if (tok ~ /^-[A-Za-z]*o$/) {
          if (i + 1 <= nt && toks[i + 1] == "pipefail") { pf = 1; i++ }
        } else if (tok ~ /^\+[A-Za-z]*o$/) {
          if (i + 1 <= nt && toks[i + 1] == "pipefail") { pf = 0; i++ }
        } else if (tok ~ /^-[A-Za-z]*opipefail$/) {
          pf = 1
        } else if (tok ~ /^\+[A-Za-z]*opipefail$/) {
          pf = 0
        }
      }
      return pf
    }

    function sed_skip_delim(s, pos, delim,    len, i, ch, in_br) {
      len = length(s)
      in_br = 0
      for (i = pos; i <= len; i++) {
        ch = substr(s, i, 1)
        if (ch == BS && i < len) { i++; continue }
        if (in_br) {
          if (ch == "]") in_br = 0
          continue
        }
        if (ch == "[") { in_br = 1; continue }
        if (ch == delim) return i
      }
      return len + 1
    }

    function sed_skip_repl(s, pos, delim,    len, i, ch) {
      len = length(s)
      for (i = pos; i <= len; i++) {
        ch = substr(s, i, 1)
        if (ch == BS && i < len) { i++; continue }
        if (ch == delim) return i
      }
      return len + 1
    }

    function sed_has_quit(s,    len, i, ch, d, p2, p3) {
      len = length(s)
      i = 1
      while (i <= len) {
        ch = substr(s, i, 1)
        if (ch == " " || ch == "\t" || ch == "\n" || ch == ";" || ch == "{" || ch == "}") {
          i++; continue
        }
        if (ch == "#") {
          while (i <= len && substr(s, i, 1) != "\n") i++
          continue
        }
        # Skip addresses.
        if (ch ~ /[0-9$+,~!]/) {
          i++; continue
        }
        if (ch == "/") {
          i = sed_skip_delim(s, i + 1, "/") + 1
          continue
        }
        if (ch == BS && i < len) {
          d = substr(s, i + 1, 1)
          i = sed_skip_delim(s, i + 2, d) + 1
          continue
        }
        if (ch == "q" || ch == "Q") return 1
        if (ch == "s" || ch == "y") {
          if (i + 1 > len) break
          d = substr(s, i + 1, 1)
          p2 = sed_skip_delim(s, i + 2, d)
          p3 = sed_skip_repl(s, p2 + 1, d)
          i = p3 + 1
          if (ch == "s") {
            while (i <= len) {
              ch = substr(s, i, 1)
              if (ch == "w" || ch == "W") {
                while (i <= len && substr(s, i, 1) != "\n") i++
                break
              }
              if (ch ~ /[gGpPiImM0-9]/) { i++; continue }
              break
            }
          }
          continue
        }
        if (ch == ":" || ch == "b" || ch == "t" || ch == "T" ||
            ch == "r" || ch == "R" || ch == "w" || ch == "W") {
          i++
          while (i <= len && substr(s, i, 1) != ";" && substr(s, i, 1) != "\n") i++
          continue
        }
        if (ch == "a" || ch == "i" || ch == "c") {
          i++
          while (i <= len) {
            if (substr(s, i, 1) == BS && substr(s, i + 1, 1) == "\n") {
              i += 2; continue
            }
            if (substr(s, i, 1) == "\n") { i++; break }
            i++
          }
          continue
        }
        i++
      }
      return 0
    }

    function awk_has_exit(s,    len, i, ch, can_re, in_br, id) {
      len = length(s)
      can_re = 1
      i = 1
      while (i <= len) {
        ch = substr(s, i, 1)
        if (ch == " " || ch == "\t" || ch == "\r") { i++; continue }
        if (ch == "\n") { can_re = 1; i++; continue }
        if (ch == "#") {
          while (i <= len && substr(s, i, 1) != "\n") i++
          can_re = 1
          continue
        }
        if (ch == DQ) {
          i++
          while (i <= len) {
            if (substr(s, i, 1) == BS && i < len) { i += 2; continue }
            if (substr(s, i, 1) == DQ) { i++; break }
            i++
          }
          can_re = 0
          continue
        }
        if (ch == "/" && can_re) {
          i++
          in_br = 0
          while (i <= len) {
            ch = substr(s, i, 1)
            if (ch == BS && i < len) { i += 2; continue }
            if (in_br) {
              if (ch == "]") in_br = 0
              i++; continue
            }
            if (ch == "[") { in_br = 1; i++; continue }
            if (ch == "/") { i++; break }
            i++
          }
          can_re = 0
          continue
        }
        if (ch ~ /[A-Za-z_]/) {
          id = ""
          while (i <= len && is_ident_char(substr(s, i, 1))) {
            id = id substr(s, i, 1)
            i++
          }
          if (id == "exit") return 1
          if (id == "return" || id == "print" || id == "printf" || id == "do" ||
              id == "else" || id == "in" || id == "case" || id == "delete") {
            can_re = 1
          } else {
            can_re = 0
          }
          continue
        }
        if (ch ~ /[0-9]/) {
          while (i <= len && substr(s, i, 1) ~ /[0-9.eE]/) i++
          can_re = 0
          continue
        }
        if (ch == ")" || ch == "]" || ch == "}") {
          can_re = 0; i++; continue
        }
        if (ch ~ /[\(\[\{,;=!~?:&|<>+\-*%^]/) {
          can_re = 1; i++; continue
        }
        i++
      }
      return 0
    }

    function report_early_exit(reader, lno) {
      emit(lno, "pipeline uses early-exit reader \047" reader "\047 under pipefail (SIGPIPE risk); capture output or use a full-input reader")
    }

    function check_downstream_stage(stage, lno,    nt, toks, i, cmd, k, tok, j, c, head_neg, val, ns, scripts, has_file, np, progs) {
      nt = tokenize_stage(stage, toks)
      i = 1
      while (i <= nt) {
        tok = toks[i]
        if (tok == "!" || tok == "time" || tok == "{" || tok == "then" ||
            tok == "do" || tok == "else" || tok == "elif") {
          i++; continue
        }
        if (tok ~ /^[A-Za-z_][A-Za-z0-9_]*=/) {
          i++; continue
        }
        if (tok == "command") {
          i++
          while (i <= nt && toks[i] ~ /^-[pvV]+$/) {
            if (toks[i] ~ /[vV]/) return
            i++
          }
          if (i <= nt && toks[i] == "--") i++
          continue
        }
        if (tok == "nohup") {
          i++
          if (i <= nt && toks[i] == "--") i++
          continue
        }
        if (tok == "env") {
          i++
          while (i <= nt) {
            if (toks[i] == "--") { i++; break }
            if (toks[i] == "-i" || toks[i] == "-0" ||
                toks[i] == "--ignore-environment" || toks[i] == "--null") {
              i++; continue
            }
            if (toks[i] == "-u" || toks[i] == "-C" || toks[i] == "-S" ||
                toks[i] == "--unset" || toks[i] == "--chdir" || toks[i] == "--split-string") {
              i += 2; continue
            }
            if (toks[i] ~ /^--(unset|chdir|split-string)=/ || toks[i] ~ /^-[uCS].+/) {
              i++; continue
            }
            if (toks[i] ~ /^[A-Za-z_][A-Za-z0-9_]*=/) { i++; continue }
            break
          }
          continue
        }
        break
      }
      if (i > nt) return
      cmd = toks[i]
      sub(/^.*\//, "", cmd)

      if (cmd == "read") {
        report_early_exit("read", lno)
        return
      }

      if (cmd == "head") {
        head_neg = 0
        for (k = i + 1; k <= nt; k++) {
          tok = toks[k]
          if (tok == "--") break
          if (tok == "-n" || tok == "-c" || tok == "--lines" || tok == "--bytes") {
            if (k + 1 <= nt) {
              val = toks[++k]
              head_neg = (val ~ /^-[0-9]/) ? 1 : 0
            }
          } else if (tok ~ /^-[nc]-?[0-9]/) {
            head_neg = (tok ~ /^-[nc]-[0-9]/) ? 1 : 0
          } else if (tok ~ /^--(lines|bytes)=/) {
            val = tok
            sub(/^--(lines|bytes)=/, "", val)
            head_neg = (val ~ /^-[0-9]/) ? 1 : 0
          }
        }
        if (!head_neg) report_early_exit("head", lno)
        return
      }

      if (cmd == "grep" || cmd == "egrep" || cmd == "fgrep") {
        for (k = i + 1; k <= nt; k++) {
          tok = toks[k]
          if (tok == "--") break
          if (tok == "--quiet" || tok == "--silent") {
            report_early_exit(cmd " " tok, lno); return
          }
          if (tok == "--max-count" || tok ~ /^--max-count=/) {
            report_early_exit(cmd " --max-count", lno); return
          }
          if (tok == "--files-with-matches" || tok == "--files-without-match") {
            report_early_exit(cmd " " tok, lno); return
          }
          if (tok == "--regexp" || tok == "--file" || tok == "--after-context" ||
              tok == "--before-context" || tok == "--context" || tok == "--devices" ||
              tok == "--directories" || tok == "--include" || tok == "--exclude" ||
              tok == "--exclude-from" || tok == "--exclude-dir" || tok == "--label" ||
              tok == "--binary-files" || tok == "--color" || tok == "--colour") {
            k++; continue
          }
          if (tok ~ /^--(regexp|file|after-context|before-context|context|devices|directories|include|exclude|exclude-from|exclude-dir|label|binary-files|color|colour)=/) {
            continue
          }
          if (substr(tok, 1, 1) == "-" && length(tok) > 1 && substr(tok, 2, 1) != "-") {
            for (j = 2; j <= length(tok); j++) {
              c = substr(tok, j, 1)
              if (c == "q") { report_early_exit(cmd " -q", lno); return }
              if (c == "l") { report_early_exit(cmd " -l", lno); return }
              if (c == "L") { report_early_exit(cmd " -L", lno); return }
              if (c == "m") { report_early_exit(cmd " -m", lno); return }
              if (c == "e" || c == "f" || c == "A" || c == "B" || c == "C" || c == "D" || c == "d") {
                if (j == length(tok)) k++
                break
              }
            }
          }
        }
        return
      }

      if (cmd == "sed") {
        ns = 0; has_file = 0
        clear_arr(scripts)
        for (k = i + 1; k <= nt; k++) {
          tok = toks[k]
          if (tok == "--") {
            if (ns == 0 && !has_file && k + 1 <= nt) scripts[++ns] = toks[k + 1]
            break
          }
          if (tok == "-e" || tok == "--expression") {
            if (k + 1 <= nt) scripts[++ns] = toks[++k]
            continue
          }
          if (tok ~ /^--expression=/) {
            val = tok; sub(/^--expression=/, "", val)
            scripts[++ns] = val
            continue
          }
          if (tok ~ /^-e.+/) {
            scripts[++ns] = substr(tok, 3)
            continue
          }
          if (tok == "-f" || tok == "--file") {
            has_file = 1; k++; continue
          }
          if (tok ~ /^--file=/ || tok ~ /^-f.+/) {
            has_file = 1; continue
          }
          if (tok == "-l" || tok == "--line-length") {
            k++; continue
          }
          if (substr(tok, 1, 1) == "-" && length(tok) > 1 && substr(tok, 2, 1) != "-") {
            # Handle combined short options ending in e or f, e.g. -ne script.
            for (j = 2; j <= length(tok); j++) {
              c = substr(tok, j, 1)
              if (c == "e") {
                if (j < length(tok)) scripts[++ns] = substr(tok, j + 1)
                else if (k + 1 <= nt) scripts[++ns] = toks[++k]
                break
              }
              if (c == "f") {
                has_file = 1
                if (j == length(tok)) k++
                break
              }
              if (c == "l") {
                if (j == length(tok)) k++
                break
              }
            }
            continue
          }
          if (substr(tok, 1, 2) == "--") continue
          if (ns == 0 && !has_file) scripts[++ns] = tok
          break
        }
        for (k = 1; k <= ns; k++) {
          if (sed_has_quit(scripts[k])) {
            report_early_exit("sed q", lno)
            return
          }
        }
        return
      }

      if (cmd == "awk" || cmd == "gawk" || cmd == "mawk" || cmd == "nawk") {
        np = 0; has_file = 0
        clear_arr(progs)
        for (k = i + 1; k <= nt; k++) {
          tok = toks[k]
          if (tok == "--") {
            if (np == 0 && !has_file && k + 1 <= nt) progs[++np] = toks[k + 1]
            break
          }
          if (tok == "-f" || tok == "--file") {
            has_file = 1; k++; continue
          }
          if (tok ~ /^--file=/ || tok ~ /^-f.+/) {
            has_file = 1; continue
          }
          if (tok == "-e" || tok == "--source") {
            if (k + 1 <= nt) progs[++np] = toks[++k]
            continue
          }
          if (tok ~ /^--source=/) {
            val = tok; sub(/^--source=/, "", val)
            progs[++np] = val
            continue
          }
          if (tok ~ /^-e.+/) {
            progs[++np] = substr(tok, 3)
            continue
          }
          if (tok == "-F" || tok == "-v" || tok == "-W" || tok == "--field-separator" || tok == "--assign") {
            k++; continue
          }
          if (tok ~ /^-[FvW].+/ || tok ~ /^--(field-separator|assign)=/) continue
          if (substr(tok, 1, 1) == "-" && length(tok) > 1) continue
          if (np == 0 && !has_file) progs[++np] = tok
          break
        }
        for (k = 1; k <= np; k++) {
          if (awk_has_exit(progs[k])) {
            report_early_exit(cmd " exit", lno)
            return
          }
        }
        return
      }
    }

    function finish_stage(cur_stage, stage_idx, stage_li, pf, is_end,    lno) {
      if (trim(cur_stage) == "") return pf
      lno = (stage_li >= 1 && stage_li in scan_lnos) ? scan_lnos[stage_li] : scan_lnos[1]
      if (stage_idx == 1) {
        pf = apply_set_pipefail(cur_stage, pf)
      } else if (pf == 1) {
        check_downstream_stage(cur_stage, lno)
      }
      return pf
    }

    function scan_list(code, start_li, pf, cstack,    len, i, ch, nx, cur_li, stage_li, stage_idx, cur_stage, in_s, ansi_s, in_d, sub_end, inner, sub_li, ctop, tr, wstart, word, prev_ch, is_sep) {
      len = length(code)
      cur_li = start_li
      stage_li = 0
      stage_idx = 1
      cur_stage = ""
      in_s = 0; ansi_s = 0; in_d = 0
      for (i = 1; i <= len; i++) {
        ch = substr(code, i, 1)
        nx = (i < len) ? substr(code, i + 1, 1) : ""
        ctop = (cstack != "") ? substr(cstack, length(cstack), 1) : ""

        if (in_s) {
          if (ansi_s && ch == BS && i < len) {
            cur_stage = cur_stage ch nx
            if (nx == "\n") cur_li++
            i++
            continue
          }
          cur_stage = cur_stage ch
          if (ch == "\n") cur_li++
          if (ch == SQ) { in_s = 0; ansi_s = 0 }
          continue
        }

        if (in_d) {
          if (ch == BS && i < len) {
            cur_stage = cur_stage ch nx
            if (nx == "\n") cur_li++
            i++
            continue
          }
          if (ch == "$" && substr(code, i, 3) == "$((") {
            sub_end = find_match_arith(code, i + 1)
            cur_li += count_nl(substr(code, i, sub_end - i + 1))
            cur_stage = cur_stage "X"
            i = sub_end
            continue
          }
          if (ch == "$" && nx == "(") {
            sub_end = find_match_paren(code, i + 1)
            inner = substr(code, i + 2, sub_end - i - 2)
            sub_li = cur_li
            scan_list(inner, sub_li, pf, "")
            cur_li += count_nl(substr(code, i, sub_end - i + 1))
            cur_stage = cur_stage "X"
            i = sub_end
            continue
          }
          if (ch == "`") {
            sub_end = find_match_bt(code, i, 1)
            inner = unescape_bt(substr(code, i + 1, sub_end - i - 1), 1)
            sub_li = cur_li
            scan_list(inner, sub_li, pf, "")
            cur_li += count_nl(substr(code, i, sub_end - i + 1))
            cur_stage = cur_stage "X"
            i = sub_end
            continue
          }
          cur_stage = cur_stage ch
          if (ch == "\n") cur_li++
          if (ch == DQ) in_d = 0
          continue
        }

        if (ch == BS && i < len) {
          if (nx == "\n") {
            cur_li++
            i++
            continue
          }
          if (stage_li == 0) stage_li = cur_li
          cur_stage = cur_stage ch nx
          i++
          continue
        }

        if (ch == "#" && is_word_start(code, i)) {
          while (i <= len && substr(code, i, 1) != "\n") i++
          if (i <= len && substr(code, i, 1) == "\n") {
            if (ctop != "2") {
              pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
              cur_stage = ""; stage_idx = 1; stage_li = 0
            }
            cur_li++
          }
          continue
        }

        if (ch == "$" && nx == SQ) {
          if (stage_li == 0) stage_li = cur_li
          in_s = 1; ansi_s = 1
          cur_stage = cur_stage ch nx
          i++
          continue
        }
        if (ch == SQ) {
          if (stage_li == 0) stage_li = cur_li
          in_s = 1; ansi_s = 0
          cur_stage = cur_stage ch
          continue
        }
        if (ch == DQ) {
          if (stage_li == 0) stage_li = cur_li
          in_d = 1
          cur_stage = cur_stage ch
          continue
        }

        if (ch == "$" && substr(code, i, 3) == "$((") {
          if (stage_li == 0) stage_li = cur_li
          sub_end = find_match_arith(code, i + 1)
          cur_li += count_nl(substr(code, i, sub_end - i + 1))
          cur_stage = cur_stage "X"
          i = sub_end
          continue
        }
        if ((ch == "$" || ch == "<" || ch == ">") && nx == "(") {
          if (stage_li == 0) stage_li = cur_li
          sub_end = find_match_paren(code, i + 1)
          inner = substr(code, i + 2, sub_end - i - 2)
          sub_li = cur_li
          scan_list(inner, sub_li, pf, "")
          cur_li += count_nl(substr(code, i, sub_end - i + 1))
          cur_stage = cur_stage "X"
          i = sub_end
          continue
        }
        if (ch == "`") {
          if (stage_li == 0) stage_li = cur_li
          sub_end = find_match_bt(code, i, 0)
          inner = unescape_bt(substr(code, i + 1, sub_end - i - 1), 0)
          sub_li = cur_li
          scan_list(inner, sub_li, pf, "")
          cur_li += count_nl(substr(code, i, sub_end - i + 1))
          cur_stage = cur_stage "X"
          i = sub_end
          continue
        }

        # Case pattern handling: skip patterns (including |) until matching ).
        if (ctop == "2") {
          if (ch == "\n") { cur_li++; continue }
          if (ch == ")") {
            cstack = substr(cstack, 1, length(cstack) - 1) "3"
            cur_stage = ""; stage_idx = 1; stage_li = 0
            continue
          }
          if (ch == " " || ch == "\t" || ch == "(" || ch == "|") continue
          # Allow `esac` immediately with no arms.
          if (is_ident_char(ch) && is_word_start(code, i)) {
            wstart = i
            while (i <= len && is_ident_char(substr(code, i, 1))) i++
            word = substr(code, wstart, i - wstart)
            i--
            nx = (i < len) ? substr(code, i + 1, 1) : ""
            is_sep = (i == len || nx == " " || nx == "\t" || nx == "\n" || nx == ";" ||
                      nx == "|" || nx == "&" || nx == ")" || nx == "(" || nx == "}")
            if (word == "esac" && is_sep) {
              cstack = substr(cstack, 1, length(cstack) - 1)
              cur_stage = ""; stage_idx = 1; stage_li = 0
            }
          }
          continue
        }

        # Subshell, function definition (), or array assignment =(...).
        if (ch == "(") {
          tr = trim(cur_stage)
          if (nx == ")" && tr != "" && tr ~ /^(function[ \t]+)?[A-Za-z_][A-Za-z0-9_.:-]*$/) {
            i++
            cur_stage = ""; stage_idx = 1; stage_li = 0
            continue
          }
          sub_end = find_match_paren(code, i)
          inner = substr(code, i + 1, sub_end - i - 1)
          sub_li = cur_li
          scan_list(inner, sub_li, pf, "")
          cur_li += count_nl(substr(code, i, sub_end - i + 1))
          if (stage_li == 0) stage_li = cur_li
          cur_stage = cur_stage "X"
          i = sub_end
          continue
        }

        # Unmatched ) outside a tracked case block acts as a case pattern terminator.
        if (ch == ")") {
          cur_stage = ""; stage_idx = 1; stage_li = 0
          continue
        }

        # List separators: ;, ;;, ;&, ;;&, &&, ||, newline, standalone &.
        if (ch == ";") {
          pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
          cur_stage = ""; stage_idx = 1; stage_li = 0
          if (substr(code, i, 3) == ";;&") {
            if (ctop == "3") cstack = substr(cstack, 1, length(cstack) - 1) "2"
            i += 2
          } else if (nx == ";" || nx == "&") {
            if (ctop == "3") cstack = substr(cstack, 1, length(cstack) - 1) "2"
            i++
          }
          continue
        }
        if (ch == "\n") {
          pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
          cur_stage = ""; stage_idx = 1; stage_li = 0
          cur_li++
          continue
        }
        if (ch == "&" && nx == "&") {
          pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
          cur_stage = ""; stage_idx = 1; stage_li = 0
          i++
          continue
        }
        if (ch == "|" && nx == "|") {
          pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
          cur_stage = ""; stage_idx = 1; stage_li = 0
          i++
          continue
        }
        if (ch == "&") {
          prev_ch = (i > 1) ? substr(code, i - 1, 1) : ""
          if (prev_ch != ">" && prev_ch != "<" && nx != ">") {
            pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
            cur_stage = ""; stage_idx = 1; stage_li = 0
            continue
          }
          if (stage_li == 0) stage_li = cur_li
          cur_stage = cur_stage ch
          continue
        }

        # Pipeline separators: | and |& (not >| clobber redirect).
        if (ch == "|") {
          prev_ch = (i > 1) ? substr(code, i - 1, 1) : ""
          if (prev_ch == ">") {
            if (stage_li == 0) stage_li = cur_li
            cur_stage = cur_stage ch
            continue
          }
          pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 0)
          cur_stage = ""; stage_idx++; stage_li = 0
          if (nx == "&") i++
          continue
        }

        # Track case / in / esac keywords when unquoted.
        if (is_ident_char(ch) && is_word_start(code, i)) {
          wstart = i
          while (i <= len && is_ident_char(substr(code, i, 1))) i++
          word = substr(code, wstart, i - wstart)
          i--
          nx = (i < len) ? substr(code, i + 1, 1) : ""
          is_sep = (i == len || nx == " " || nx == "\t" || nx == "\n" || nx == ";" ||
                    nx == "|" || nx == "&" || nx == ")" || nx == "(" || nx == "}")
          if (is_sep) {
            if (word == "case" && stage_idx == 1 &&
                (trim(cur_stage) == "" || trim(cur_stage) ~ /^(then|do|else|elif|\{)$/)) {
              cstack = cstack "1"
            } else if (word == "in" && ctop == "1") {
              cstack = substr(cstack, 1, length(cstack) - 1) "2"
              cur_stage = ""; stage_idx = 1; stage_li = 0
              continue
            } else if (word == "esac" && ctop != "") {
              pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
              cstack = substr(cstack, 1, length(cstack) - 1)
              cur_stage = ""; stage_idx = 1; stage_li = 0
              continue
            }
          }
          if (stage_li == 0) stage_li = cur_li
          cur_stage = cur_stage word
          continue
        }

        if (ch != " " && ch != "\t" && stage_li == 0) stage_li = cur_li
        cur_stage = cur_stage ch
      }
      pf = finish_stage(cur_stage, stage_idx, stage_li, pf, 1)
      g_cstack = cstack
      return pf
    }

    function analyze_phys_line(raw, state, pend_hd_d, pend_hd_s,    len, i, ch, nx, in_s, ansi_s, in_d, strip_t, delim, bs_cnt, tail, ends_bs, ends_pipe, prev_ch, p) {
      in_s = state["in_s"] + 0
      ansi_s = state["ansi_s"] + 0
      in_d = state["in_d"] + 0
      len = length(raw)
      for (i = 1; i <= len; i++) {
        ch = substr(raw, i, 1)
        nx = (i < len) ? substr(raw, i + 1, 1) : ""
        if (in_s) {
          if (ansi_s && ch == BS && i < len) { i++; continue }
          if (ch == SQ) { in_s = 0; ansi_s = 0 }
          continue
        }
        if (in_d) {
          if (ch == BS && i < len) { i++; continue }
          if (ch == DQ) in_d = 0
          continue
        }
        if (ch == BS && i < len) { i++; continue }
        if (ch == "#" && is_word_start(raw, i)) {
          len = i - 1
          break
        }
        if (ch == "$" && nx == SQ) { in_s = 1; ansi_s = 1; i++; continue }
        if (ch == SQ) { in_s = 1; ansi_s = 0; continue }
        if (ch == DQ) { in_d = 1; continue }
        if (ch == "<" && nx == "<" && substr(raw, i, 3) != "<<<" &&
            (i == 1 || substr(raw, i - 1, 1) != "<")) {
          strip_t = 0
          i += 2
          if (i <= len && substr(raw, i, 1) == "-") { strip_t = 1; i++ }
          while (i <= len && (substr(raw, i, 1) == " " || substr(raw, i, 1) == "\t")) i++
          delim = ""
          while (i <= len) {
            ch = substr(raw, i, 1)
            if (ch == " " || ch == "\t" || ch == ";" || ch == "&" || ch == "|" ||
                ch == ")" || ch == "(" || ch == "<" || ch == ">") {
              i--; break
            }
            if (ch == SQ) {
              i++
              while (i <= len && substr(raw, i, 1) != SQ) { delim = delim substr(raw, i, 1); i++ }
            } else if (ch == DQ) {
              i++
              while (i <= len && substr(raw, i, 1) != DQ) {
                if (substr(raw, i, 1) == BS && i < len) i++
                delim = delim substr(raw, i, 1)
                i++
              }
            } else if (ch == BS && i < len) {
              i++
              delim = delim substr(raw, i, 1)
            } else {
              delim = delim ch
            }
            i++
          }
          if (delim != "") {
            p = state["pend_n"] + 1
            state["pend_n"] = p
            pend_hd_d[p] = delim
            pend_hd_s[p] = strip_t
          }
        }
      }
      state["in_s"] = in_s
      state["ansi_s"] = ansi_s
      state["in_d"] = in_d
      ends_bs = 0
      if (!in_s) {
        bs_cnt = 0
        for (i = length(raw); i >= 1 && substr(raw, i, 1) == BS; i--) bs_cnt++
        if (bs_cnt % 2 == 1) ends_bs = 1
      }
      ends_pipe = 0
      if (!in_s && !in_d && !ends_bs) {
        tail = rtrim(substr(raw, 1, len))
        if (tail ~ /\|&$/ && tail !~ /\|\|&$/) {
          ends_pipe = 1
        } else if (substr(tail, length(tail), 1) == "|") {
          prev_ch = (length(tail) > 1) ? substr(tail, length(tail) - 1, 1) : ""
          if (prev_ch != "|" && prev_ch != ">") ends_pipe = 1
        }
      }
      state["ends_bs"] = ends_bs
      state["ends_pipe"] = ends_pipe
    }

    function scan_lines(lines, lnos, n, init_pf,    pf, idx, raw, cmp, buf, buf_n, hd_n, hd_cur, state, pend_hd_d, pend_hd_s, hd_d, hd_s, k, cstack) {
      pf = init_pf
      cstack = ""
      buf = ""; buf_n = 0
      clear_arr(state); clear_arr(pend_hd_d); clear_arr(pend_hd_s)
      clear_arr(hd_d); clear_arr(hd_s)
      state["in_s"] = 0; state["ansi_s"] = 0; state["in_d"] = 0; state["pend_n"] = 0
      hd_n = 0; hd_cur = 1
      for (idx = 1; idx <= n; idx++) {
        raw = lines[idx]
        if (hd_cur <= hd_n) {
          cmp = raw
          if (hd_s[hd_cur]) sub(/^\t+/, "", cmp)
          if (cmp == hd_d[hd_cur]) hd_cur++
          continue
        }
        if (buf == "") {
          buf = raw
          clear_arr(scan_lnos)
          buf_n = 1
          scan_lnos[1] = lnos[idx]
        } else {
          buf = buf "\n" raw
          buf_n++
          scan_lnos[buf_n] = lnos[idx]
        }
        analyze_phys_line(raw, state, pend_hd_d, pend_hd_s)
        if (!state["in_s"] && !state["in_d"] && !state["ends_bs"] && !state["ends_pipe"]) {
          pf = scan_list(buf, 1, pf, cstack)
          cstack = g_cstack
          buf = ""; buf_n = 0
          if (state["pend_n"] > 0) {
            for (k = 1; k <= state["pend_n"]; k++) {
              hd_n++
              hd_d[hd_n] = pend_hd_d[k]
              hd_s[hd_n] = pend_hd_s[k]
            }
            clear_arr(pend_hd_d); clear_arr(pend_hd_s)
            state["pend_n"] = 0
          }
        }
      }
      if (buf != "") {
        pf = scan_list(buf, 1, pf, cstack)
      }
    }

    function flush_step(    eff_sh, init_pf) {
      if (has_run && run_n > 0) {
        eff_sh = step_shell
        if (eff_sh == "") eff_sh = job_shell
        if (eff_sh == "") eff_sh = wf_shell
        init_pf = shell_init_pf(eff_sh)
        if (init_pf >= 0) {
          scan_lines(run_lines, run_lnos, run_n, init_pf)
        }
      }
      has_run = 0
      run_n = 0
      clear_arr(run_lines)
      clear_arr(run_lnos)
      step_shell = ""
      in_run_block = 0
      run_block_indent = -1
      run_block_style = ""
      run_prev_folded = 0
      run_prev_blank = 0
    }

    function handle_run_value(raw_val, key_indent, lno,    val, ind_spec, first_c) {
      val = trim(strip_yaml_comment(raw_val))
      has_run = 1
      run_n = 0
      clear_arr(run_lines)
      clear_arr(run_lnos)
      run_prev_folded = 0
      run_prev_blank = 0
      if (val ~ /^[|>][+-]?[0-9]*$/ || val ~ /^[|>][0-9]+[+-]?$/) {
        in_run_block = 1
        run_block_style = substr(val, 1, 1)
        ind_spec = val
        gsub(/[^0-9]/, "", ind_spec)
        if (ind_spec != "") {
          run_block_indent = key_indent + (ind_spec + 0)
        } else {
          run_block_indent = -1
        }
        return
      }
      in_run_block = 0
      if (val != "") {
        run_lines[++run_n] = yaml_unquote(val)
        run_lnos[run_n] = lno
      }
    }

    {
      if (FNR == 1) {
        if (cur_file != "") flush_file()
        reset_file_state()
        cur_file = FILENAME
      }
      raw = $0
      sub(/\r$/, "", raw)
      if (mode == "sh") {
        sh_lines[++sh_n] = raw
        sh_lnos[sh_n] = FNR
        next
      }

      # YAML mode.
      ind = lead_spaces(raw)
      stripped = ltrim(raw)

      if (in_run_block) {
        if (stripped == "") {
          if (run_block_style == ">") {
            run_lines[++run_n] = ""
            run_lnos[run_n] = FNR
            run_prev_folded = 0
            run_prev_blank = 1
          } else {
            run_lines[++run_n] = ""
            run_lnos[run_n] = FNR
          }
          next
        }
        if (ind <= step_key_indent || (run_block_indent >= 0 && ind < run_block_indent)) {
          in_run_block = 0
          run_block_indent = -1
          # Fall through to parse this line as YAML.
        } else {
          if (run_block_indent < 0) run_block_indent = ind
          content = substr(raw, run_block_indent + 1)
          if (run_block_style == ">") {
            if (ind == run_block_indent && run_prev_folded && !run_prev_blank && run_n > 0) {
              run_lines[run_n] = run_lines[run_n] " " content
            } else {
              run_lines[++run_n] = content
              run_lnos[run_n] = FNR
            }
            run_prev_folded = (ind == run_block_indent) ? 1 : 0
            run_prev_blank = 0
          } else {
            run_lines[++run_n] = content
            run_lnos[run_n] = FNR
          }
          next
        }
      }

      if (stripped == "" || substr(stripped, 1, 1) == "#") next

      # Leave nested scopes when indentation drops back.
      if (in_step && ind <= steps_indent && !(ind == steps_indent && (stripped ~ /^- / || stripped == "-"))) {
        flush_step()
        in_step = 0
        step_item_indent = -1
        step_key_indent = -1
      }
      if (in_steps && ind <= steps_indent && !(ind == steps_indent && (stripped ~ /^- / || stripped == "-"))) {
        in_steps = 0
        steps_indent = -1
      }
      if (in_job_defaults_run && ind <= job_defaults_run_indent) {
        in_job_defaults_run = 0; job_defaults_run_indent = -1
      }
      if (in_job_defaults && ind <= job_defaults_indent) {
        in_job_defaults = 0; job_defaults_indent = -1
      }
      if (in_job && ind <= job_indent) {
        flush_step()
        in_job = 0; job_shell = ""
      }
      if (in_jobs && ind <= jobs_indent) {
        flush_step()
        in_jobs = 0; jobs_indent = -1; job_indent = -1; job_shell = ""
      }
      if (in_wf_defaults_run && ind <= wf_defaults_run_indent) {
        in_wf_defaults_run = 0; wf_defaults_run_indent = -1
      }
      if (in_wf_defaults && ind <= wf_defaults_indent) {
        in_wf_defaults = 0; wf_defaults_indent = -1
      }

      # Top-level sections.
      if (ind == 0) {
        if (stripped ~ /^defaults[ \t]*:/) {
          in_wf_defaults = 1; wf_defaults_indent = 0
          next
        }
        if (stripped ~ /^jobs[ \t]*:/) {
          in_jobs = 1; jobs_indent = 0
          next
        }
        next
      }

      # Workflow defaults.run.shell
      if (in_wf_defaults && !in_wf_defaults_run && stripped ~ /^run[ \t]*:/) {
        in_wf_defaults_run = 1; wf_defaults_run_indent = ind
        next
      }
      if (in_wf_defaults_run && ind > wf_defaults_run_indent && stripped ~ /^shell[ \t]*:/) {
        val = stripped; sub(/^shell[ \t]*:/, "", val)
        wf_shell = yaml_unquote(strip_yaml_comment(val))
        next
      }

      # Inside jobs:
      if (in_jobs) {
        if (job_indent < 0) job_indent = ind
        if (ind == job_indent && stripped ~ /^[A-Za-z0-9_.-]+[ \t]*:/) {
          flush_step()
          in_job = 1; job_shell = ""
          in_job_defaults = 0; in_job_defaults_run = 0
          in_steps = 0; steps_indent = -1
          in_step = 0; step_item_indent = -1; step_key_indent = -1
          next
        }
        if (in_job) {
          if (!in_steps && !in_job_defaults && stripped ~ /^defaults[ \t]*:/) {
            in_job_defaults = 1; job_defaults_indent = ind
            next
          }
          if (in_job_defaults && !in_job_defaults_run && stripped ~ /^run[ \t]*:/) {
            in_job_defaults_run = 1; job_defaults_run_indent = ind
            next
          }
          if (in_job_defaults_run && ind > job_defaults_run_indent && stripped ~ /^shell[ \t]*:/) {
            val = stripped; sub(/^shell[ \t]*:/, "", val)
            job_shell = yaml_unquote(strip_yaml_comment(val))
            next
          }
          if (!in_steps && ind > job_indent && stripped ~ /^steps[ \t]*:/) {
            in_steps = 1; steps_indent = ind
            step_item_indent = -1; step_key_indent = -1
            next
          }
          if (in_steps) {
            if ((stripped ~ /^- / || stripped == "-") &&
                (step_item_indent < 0 || ind == step_item_indent) &&
                ind >= steps_indent) {
              flush_step()
              in_step = 1
              step_item_indent = ind
              if (stripped == "-") {
                step_key_indent = -1
                next
              }
              rest = stripped
              sub(/^-[ \t]+/, "", rest)
              step_key_indent = ind + (length(stripped) - length(rest))
              if (rest ~ /^run[ \t]*:/) {
                val = rest; sub(/^run[ \t]*:/, "", val)
                handle_run_value(val, step_key_indent, FNR)
              } else if (rest ~ /^shell[ \t]*:/) {
                val = rest; sub(/^shell[ \t]*:/, "", val)
                step_shell = yaml_unquote(strip_yaml_comment(val))
              }
              next
            }
            if (in_step && ind > step_item_indent) {
              if (step_key_indent < 0) step_key_indent = ind
              if (ind == step_key_indent) {
                if (stripped ~ /^run[ \t]*:/) {
                  val = stripped; sub(/^run[ \t]*:/, "", val)
                  handle_run_value(val, step_key_indent, FNR)
                } else if (stripped ~ /^shell[ \t]*:/) {
                  val = stripped; sub(/^shell[ \t]*:/, "", val)
                  step_shell = yaml_unquote(strip_yaml_comment(val))
                }
              }
            }
          }
        }
      }
    }

    END {
      if (cur_file != "") flush_file()
    }
  ' "$@"
}

wf_args=()
for wf in "${workflow_files[@]}"; do
  [ -f "$wf" ] || continue
  wf_args+=("./$wf")
done
if [ "${#wf_args[@]}" -gt 0 ]; then
  while IFS=$'\t' read -r file lineno reason; do
    [ -n "$reason" ] || continue
    report "$file" "$lineno" "$reason"
  done < <(scan_pipefail_sigpipe "yaml" "${wf_args[@]}")
fi

sh_args=()
while IFS= read -r -d '' path; do
  [ -f "$path" ] || continue
  base="${path##*/}"
  is_sh=0
  case "$path" in
    *.sh|*.bash)
      is_sh=1
      ;;
    *)
      case "$base" in
        *.*) ;;
        *)
          if LC_ALL=C grep -Iq . "$path" 2>/dev/null; then
            IFS= read -r first_line < "$path" || true
            case "$first_line" in
              '#!'*bash*|'#!'*/sh|'#!'*/sh' '*|'#!'*' sh'|'#!'*' sh '*)
                is_sh=1
                ;;
            esac
          fi
          ;;
      esac
      ;;
  esac
  if [ "$is_sh" -eq 1 ]; then
    sh_args+=("./$path")
  fi
done < <(git ls-files -z)
if [ "${#sh_args[@]}" -gt 0 ]; then
  while IFS=$'\t' read -r file lineno reason; do
    [ -n "$reason" ] || continue
    report "$file" "$lineno" "$reason"
  done < <(scan_pipefail_sigpipe "sh" "${sh_args[@]}")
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
