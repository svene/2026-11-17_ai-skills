# Shared checks for verify/check.sh, which runs in the project directory. Source it with
# `. "$TESTS_DIR/common/checks.sh"` (bin/run passes TESTS_DIR to check.sh).
# Each check prints what failed and sets `failed`; end check.sh with `finish`.
failed=0
fail() { echo "FAIL: $*"; failed=1; }
finish() { [ $failed -eq 0 ] && echo "check.sh: all checks passed"; exit $failed; }

# no_commit: the skill made no commit (the latest commit is the runner's setup commit).
no_commit() { git log -1 --format=%s | grep -q '^skilltest:' || fail "the skill committed: $(git log -1 --format=%s)"; }

# no_leftovers: no conflict markers and no *.rej / *.orig files.
no_leftovers() {
  local f
  f=$(git ls-files -co --exclude-standard | grep -E '\.(rej|orig)$') && fail "leftover files: $f"
  f=$(git grep --untracked -lE '^(<<<<<<<|>>>>>>>)( |$)') && fail "conflict markers in: $f"
  return 0
}

# choice <key> <value>: .tta-scaffolder.properties records the Choice.
choice() { grep -qx "$1=$2" .tta-scaffolder.properties || fail ".tta-scaffolder.properties lacks $1=$2"; }

# ran <module> <simple test class>…: surefire ran each test class with at least one test and none skipped.
ran() {
  local m=$1 t r; shift
  for t in "$@"; do
    r=$(ls "$m"/target/surefire-reports/TEST-*."$t".xml 2>/dev/null | head -1)
    [ -n "$r" ] || { fail "$t did not run in $m"; continue; }
    grep -qE 'tests="[1-9]' "$r" && grep -q 'skipped="0"' "$r" || fail "$t ran no test or skipped one ($r)"
  done
}

# unchanged <path>…: the paths are as the setup left them (committed, no change in the working tree).
unchanged() {
  local d; d=$(git status --porcelain -- "$@")
  [ -z "$d" ] || fail "changed although it should not be: $d"
}

# has <file> <regex> [why]: the file exists and matches the extended regex.
has() { [ -f "$1" ] && grep -qE -- "$2" "$1" || fail "${3:-$1 does not match $2}"; }
# lacks <file> <regex> [why]: the file does not match the extended regex (a missing file passes).
lacks() { ! { [ -f "$1" ] && grep -qE -- "$2" "$1"; } || fail "${3:-$1 still matches $2}"; }
