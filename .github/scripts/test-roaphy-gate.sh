#!/usr/bin/env bash
# Tests for the pipefail SIGPIPE check in roaphy-gate.sh.
#
# Usage: test-roaphy-gate.sh [path-to-roaphy-gate.sh]
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
gate="${1:-${script_dir}/roaphy-gate.sh}"
gate="$(cd "$(dirname "$gate")" && pwd)/$(basename "$gate")"
test -f "$gate" || { echo "Roaphy Gate script not found: $gate" >&2; exit 2; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# Build one minimal passing Roaphy repository and copy it per test case.
base="$work/base"
mkdir -p "$base/.github/workflows"
printf 'Apache License\nVersion 2.0\n' > "$base/LICENSE"
printf 'Roaphy Authors\n' > "$base/AUTHORS"
printf '# Maintainers\n' > "$base/MAINTAINERS.md"
printf '# Test repo\n' > "$base/README.md"
printf '*.log\n' > "$base/.gitignore"
printf '* text=auto\n' > "$base/.gitattributes"
printf 'root = true\n' > "$base/.editorconfig"
git -C "$base" init -q -b main
git -C "$base" config user.name "Roaphy Gate Test"
git -C "$base" config user.email "test@example.com"
git -C "$base" add -A
git -C "$base" commit -q -m "chore: base"

passed=0
failed=0

new_repo() { # <name>
  local dir="$work/$1"
  cp -R "$base" "$dir"
  printf '%s\n' "$dir"
}

run_case() { # <name> <expect_exit> <expect_substr> <dir> [gate-args...]
  local name="$1" expect_exit="$2" expect_substr="$3" dir="$4"
  shift 4
  local out status
  set +e
  out="$(bash "$gate" "$@" --target "$dir" 2>&1)"
  status=$?
  set -e
  if [ "$status" -ne "$expect_exit" ]; then
    echo "FAIL: $name (expected exit $expect_exit, got $status)"
    printf '%s\n' "$out"
    failed=$((failed + 1))
    return
  fi
  if [ -n "$expect_substr" ] && ! grep -qF "$expect_substr" <<<"$out"; then
    echo "FAIL: $name (output missing: $expect_substr)"
    printf '%s\n' "$out"
    failed=$((failed + 1))
    return
  fi
  echo "PASS: $name (exit $status)"
  passed=$((passed + 1))
}

# 1. .sh with set -euo pipefail + git log | grep -q feat
dir="$(new_repo c01)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
git log | grep -q feat
EOF
git -C "$dir" add check.sh
run_case "01 sh git log | grep -q" 1 "::error file=check.sh,line=3::" "$dir"

# 2. .sh with grep -qE, -m1, -m 1, --max-count=1, -l
dir="$(new_repo c02)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
git log | grep -qE 'feat|fix'
git log | grep -m1 feat
git log | grep -m 1 feat
git log | grep --max-count=1 feat
git log | grep -l feat
EOF
git -C "$dir" add check.sh
run_case "02 sh grep -qE/-m1/-m 1/--max-count/-l" 1 "line=7::" "$dir"
# Confirm every flagged line 3..7 was reported.
set +e
out_c02="$(bash "$gate" --target "$dir" 2>&1)"
set -e
for ln in 3 4 5 6 7; do
  if ! grep -qF "::error file=check.sh,line=${ln}::" <<<"$out_c02"; then
    echo "FAIL: 02 missing line ${ln} in output"
    printf '%s\n' "$out_c02"
    failed=$((failed + 1))
  fi
done

# 3. .sh with printf | head -n 1 and | head -10
dir="$(new_repo c03)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$raw" | head -n 1
printf '%s\n' "$raw" | head -10
EOF
git -C "$dir" add check.sh
run_case "03 sh | head -n 1 and | head -10" 1 "line=4::" "$dir"

# 4. .sh with command substitution inside double quotes
dir="$(new_repo c04)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
version="$(sed -n 's/^V://p' f | head -n 1)"
EOF
git -C "$dir" add check.sh
run_case "04 sh double-quoted command substitution | head" 1 "::error file=check.sh,line=3::" "$dir"

# 5. .sh with multiline backslash-continued pipeline
dir="$(new_repo c05)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
grep -o 'v[0-9.]*' file \
  | sed 's/v//' \
  | head -n 5
EOF
git -C "$dir" add check.sh
run_case "05 sh multiline backslash pipeline exact line" 1 "::error file=check.sh,line=5::" "$dir"

# 6. .sh with |&
dir="$(new_repo c06)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cmd |& grep -q x
EOF
git -C "$dir" add check.sh
run_case "06 sh |& grep -q" 1 "::error file=check.sh,line=3::" "$dir"

# 7. .sh with sed q
dir="$(new_repo c07)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cmd | sed -n '1,5p;5q'
EOF
git -C "$dir" add check.sh
run_case "07 sh | sed q" 1 "::error file=check.sh,line=3::" "$dir"

# 8. .sh with awk exit
dir="$(new_repo c08)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cmd | awk '/foo/ {print; exit}'
EOF
git -C "$dir" add check.sh
run_case "08 sh | awk exit" 1 "::error file=check.sh,line=3::" "$dir"

# 9. .sh with bare read
dir="$(new_repo c09)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cmd | read -r first
EOF
git -C "$dir" add check.sh
run_case "09 sh | read" 1 "::error file=check.sh,line=3::" "$dir"

# 10. .sh with here-string <<< before a failing pipe
dir="$(new_repo c10)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
grep -q ok <<<"$v"
git log | grep -q bad
EOF
git -C "$dir" add check.sh
run_case "10 sh here-string <<< does not hide next line" 1 "::error file=check.sh,line=4::" "$dir"

# 11. Workflow .yml with set -euo pipefail in run: |
dir="$(new_repo c11)"
cat > "$dir/.github/workflows/ci.yml" <<'EOF'
name: ci
on: push
permissions:
  contents: read
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - name: Check
        run: |
          set -euo pipefail
          echo "$info" | grep -q 'ok'
EOF
git -C "$dir" add .github/workflows/ci.yml
run_case "11 workflow set -euo pipefail | grep -q" 1 "::error file=.github/workflows/ci.yml,line=12::" "$dir"

# 12. Workflow .yml with shell: bash (no explicit set -o pipefail)
dir="$(new_repo c12)"
cat > "$dir/.github/workflows/ci.yml" <<'EOF'
name: ci
on: push
permissions:
  contents: read
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - name: Check
        shell: bash
        run: |
          git log | grep -m 1 foo
EOF
git -C "$dir" add .github/workflows/ci.yml
run_case "12 workflow shell: bash | grep -m 1" 1 "::error file=.github/workflows/ci.yml,line=12::" "$dir"

# 13. Workflow .yml with shell: bash AFTER run: |
dir="$(new_repo c13)"
cat > "$dir/.github/workflows/ci.yml" <<'EOF'
name: ci
on: push
permissions:
  contents: read
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - name: Check
        run: |
          cmd | head -n 1
        shell: bash
EOF
git -C "$dir" add .github/workflows/ci.yml
run_case "13 workflow shell: bash after run:" 1 "::error file=.github/workflows/ci.yml,line=11::" "$dir"

# 14. Workflow .yml with workflow-level defaults.run.shell: bash
dir="$(new_repo c14)"
cat > "$dir/.github/workflows/ci.yml" <<'EOF'
name: ci
on: push
permissions:
  contents: read
defaults:
  run:
    shell: bash
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - name: Check
        run: |
          cmd | grep -q foo
EOF
git -C "$dir" add .github/workflows/ci.yml
run_case "14 workflow defaults.run.shell: bash" 1 "::error file=.github/workflows/ci.yml,line=14::" "$dir"

# 15. Workflow .yml with job-level defaults.run.shell: bash + single-line run
dir="$(new_repo c15)"
cat > "$dir/.github/workflows/ci.yml" <<'EOF'
name: ci
on: push
permissions:
  contents: read
jobs:
  test:
    runs-on: ubuntu-latest
    defaults:
      run:
        shell: bash
    steps:
      - name: Check
        run: cmd | head -n 1
EOF
git -C "$dir" add .github/workflows/ci.yml
run_case "15 workflow job defaults.run.shell: bash + single-line run" 1 "::error file=.github/workflows/ci.yml,line=13::" "$dir"

# 16. CRLF workflow .yml with failing step
dir="$(new_repo c16)"
printf 'name: ci\r\non: push\r\npermissions:\r\n  contents: read\r\njobs:\r\n  test:\r\n    runs-on: ubuntu-latest\r\n    steps:\r\n      - name: Check\r\n        run: |\r\n          set -euo pipefail\r\n          cmd | grep -q bad\r\n' > "$dir/.github/workflows/ci.yml"
git -C "$dir" add .github/workflows/ci.yml
run_case "16 CRLF workflow exact line" 1 "::error file=.github/workflows/ci.yml,line=12::" "$dir"

# 17. Non-strict mode reports warning and exits 0
dir="$(new_repo c17)"
cat > "$dir/check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
git log | grep -q feat
EOF
git -C "$dir" add check.sh
run_case "17 non-strict emits warning and exits 0" 0 "::warning file=check.sh,line=3::" "$dir" --no-strict

# 18. Safe .sh under set -euo pipefail with tricky constructs
dir="$(new_repo c18)"
cat > "$dir/safe.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
grep -q foo <<<"$v"
head -10 <<<"$v"
head -c 100 /dev/zero | tr '\0' 'x'
head -n 1 out.csv | sed 's/a/b/' | sort
cmd | sed -n '1,60p'
cmd | sed 's/q/x/g'
cmd | grep -E 'a|b'
cmd | grep -e -q
cmd | grep -- -q
cmd | grep -eq
cmd | awk '{print $1}'
cmd | awk '/exit/ {print}'
cmd | while IFS= read -r line; do echo "$line"; done
awk '/^V:/ {print; exit}' spec
grep -q A f || ! grep -q B f
case "$x" in
  /*|--strict|a|head|grep) echo ok ;;
  esac-foo) echo ok ;;
  *) echo ok ;;
esac
echo "a | head -n 1"
echo 'a | grep -q b'
echo "$(tail -c 10 f | tr '\n' '|' | sed 's/%/%25/g')"
cat <<'EOT'
git log | grep -q feat
EOT
awk '
  BEGIN { a = 1 }
  /foo|bar/ { print $1 }
' file
(set +o pipefail; cmd | head -n 1)
set +o pipefail
cmd | head -n 1
EOF
git -C "$dir" add safe.sh
run_case "18 safe .sh constructs under pipefail" 0 "Roaphy Gate: PASSED." "$dir"

# 19. .sh without pipefail
dir="$(new_repo c19)"
cat > "$dir/no-pf.sh" <<'EOF'
#!/usr/bin/env bash
set -eu
cmd | head -n 1
cmd | grep -q x
EOF
git -C "$dir" add no-pf.sh
run_case "19 .sh without pipefail allowed" 0 "Roaphy Gate: PASSED." "$dir"

# 20. Workflow .yml with safe pipefail step, non-pipefail step, and shell overrides
dir="$(new_repo c20)"
cat > "$dir/.github/workflows/ci.yml" <<'EOF'
name: ci
on: push
permissions:
  contents: read
defaults:
  run:
    shell: bash
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - name: Pipefail safe tee
        run: |
          set -o pipefail
          make build 2>&1 | tee build.log
      - name: Override to sh
        shell: sh
        run: |
          set -eux
          curl -fsS http://127.0.0.1:8080/ | grep -q ok
          cmd | head -n 1
      - name: Override to pwsh
        shell: pwsh
        run: |
          Get-Content a.txt | head -n 1
  no_defaults:
    runs-on: ubuntu-latest
    defaults:
      run:
        shell: sh
    steps:
      - name: Default sh step
        run: |
          set -eux
          curl -fsS http://127.0.0.1:8080/ | grep -q ok
          cmd | head -n 1
EOF
git -C "$dir" add .github/workflows/ci.yml
cat > "$dir/.github/workflows/default-shell.yml" <<'EOF'
name: default-shell
on: push
permissions:
  contents: read
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - name: Default Linux shell without pipefail
        run: |
          set -eux
          curl -fsS http://127.0.0.1:8080/ | grep -q ok
          cmd | head -n 1
EOF
git -C "$dir" add .github/workflows/default-shell.yml
run_case "20 workflow safe pipefail and shell overrides" 0 "Roaphy Gate: PASSED." "$dir"

echo "Roaphy Gate tests: ${passed} passed, ${failed} failed"
if [ "$failed" -ne 0 ]; then
  exit 1
fi
