#!/usr/bin/env bash
#
# mayhem/test.sh — RUN this repo's OWN functional test suite (already built by mayhem/build.sh).
# exit 0 = pass. EDIT per repo. PATCH-grade oracle: after an agent patches the source, the grader
# rebuilds (build.sh) then runs this. DELETE this file if the repo has no meaningful tests.
#
# IMPORTANT:
#  * Must assert BEHAVIOR/OUTPUT, not just exit status. The oracle has to check asserted values /
#    golden-output diffs / known-answer results — so a PATCH that "fixes" a bug by making the program
#    exit(0) (or any no-op) FAILS here. Running inputs and checking only "exit 0 / didn't crash" is
#    NOT a functional test (it's trivially reward-hackable) — use the project's real assertion suite.
#  * Do NOT build here — mayhem/build.sh already compiled the test suite (with the project's normal
#    flags). This script only RUNS the pre-built tests and reports counts. If the test runner is
#    missing, that's a build.sh bug — fail loudly rather than silently rebuilding.
#  * REQUIRED OUTPUT — a CTRF (https://ctrf.io) summary so Mayhem/the PATCH grader reads the counts:
#      - writes a CTRF JSON report to ${CTRF_REPORT:-$SRC/ctrf-report.json}, and
#      - prints a one-line `CTRF {...}` marker to stdout (same JSON, compact).
#    Only `results.summary` (with tests/passed/failed/pending/skipped/other) is required.
#    Use the emit_ctrf helper below; it computes tests = passed+failed+skipped and sets the exit
#    code (0 iff failed==0). Map your framework's output to passed/failed/skipped.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${MAYHEM_JOBS:=$(nproc)}"   # build parallelism; env-overridable, falls back to nproc (use -j"$MAYHEM_JOBS")
cd "$SRC"

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
# Writes a CTRF report (file + stdout `CTRF {...}` marker) and returns non-zero iff failed>0.
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

# Run the pre-built go test binaries (build.sh, one per package in mayhem/test-packages.txt) in their
# package dirs. Ginkgo suites report "N Passed | M Failed | ..."; plain `go test` packages are
# counted from their `--- PASS/FAIL/SKIP` lines (-test.v).
passed=0; failed=0; skipped=0; pending=0
run_suite() {
  local pkg="$1" bin out rc line n
  bin="$SRC/mayhem/build/tests/$pkg/$(basename "$pkg").test"
  [ -x "$bin" ] || { echo "test.sh: $bin missing (build.sh bug)" >&2; failed=$((failed+1)); return; }
  # Some suites parse os.Args themselves (pflag) and reject go-test flags: retry with fewer flags.
  local flags
  for flags in "-test.v -ginkgo.no-color" "-test.v" ""; do
    out=$(cd "$SRC/$pkg" && "$bin" $flags 2>&1) ; rc=$?
    out=$(echo "$out" | sed -E 's/\x1b\[[0-9;]*m//g')
    echo "$out" | grep -qE 'flag provided but not defined|unknown shorthand flag' || break
  done
  line=$(echo "$out" | grep -E '[0-9]+ Passed \| [0-9]+ Failed' | tail -1)
  if [ -n "$line" ]; then
    passed=$((passed + $(echo "$line" | sed -E 's/.* ([0-9]+) Passed.*/\1/')))
    failed=$((failed + $(echo "$line" | sed -E 's/.*\| ([0-9]+) Failed.*/\1/')))
    pending=$((pending + $(echo "$line" | sed -E 's/.*\| ([0-9]+) Pending.*/\1/')))
    skipped=$((skipped + $(echo "$line" | sed -E 's/.*\| ([0-9]+) Skipped.*/\1/')))
  else
    n=$(echo "$out" | grep -cE '^\s*--- PASS:' || true); passed=$((passed + n))
    n=$(echo "$out" | grep -cE '^\s*--- FAIL:' || true); failed=$((failed + n))
    n=$(echo "$out" | grep -cE '^\s*--- SKIP:' || true); skipped=$((skipped + n))
  fi
  if [ "$rc" -ne 0 ]; then
    echo "test.sh: $pkg exited $rc"; echo "$out" | tail -15
    [ -n "$line" ] && [ "$(echo "$line" | sed -E 's/.*\| ([0-9]+) Failed.*/\1/')" -gt 0 ] || failed=$((failed+1))
  fi
}
while read -r pkg; do
  case "$pkg" in ""|"#"*) continue;; esac
  run_suite "$pkg"
done < "$SRC/mayhem/test-packages.txt"
emit_ctrf "go-test" "$passed" "$failed" "$skipped" "$pending"
