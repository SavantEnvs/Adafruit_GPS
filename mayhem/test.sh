#!/usr/bin/env bash
# mayhem/test.sh — run upstream's host regression suite (extras/tests, built by build.sh).
# Each test prints a "PASS: ..." line per check and "FAIL: ..." on a mismatch; a test passes only
# if it exits 0, prints at least one PASS line and no FAIL line (the sketches' loop() prints the
# overall verdict too). Counts one CTRF test per binary/configuration.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SRC:=/mayhem}"
cd "$SRC"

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

TESTS="$SRC/mayhem/out/tests"
shopt -s nullglob
bins=("$TESTS"/*)
if [ "${#bins[@]}" -eq 0 ]; then
  echo "FAIL: no test binaries in $TESTS — run mayhem/build.sh first" >&2
  emit_ctrf "adafruit-gps-host-tests" 0 1
  exit 1
fi

# Run the binaries in parallel (wait_for_sentence uses the real clock and takes ~10 s each);
# each writes its verdict to a results dir, read back in name order.
: "${MAYHEM_JOBS:=$(nproc)}"
results=$(mktemp -d)
run_one() {
  b="$1" results="$2"; name=$(basename "$b")
  log=$(timeout 120 "$b" 2>&1); rc=$?
  if [ "$rc" -eq 0 ] && grep -q '^PASS' <<<"$log" && ! grep -q 'FAIL' <<<"$log"; then
    echo pass > "$results/$name"
  else
    { echo fail; echo "FAIL: $name (exit $rc)"; printf '%s\n' "$log" | tail -5; } > "$results/$name"
  fi
}
export -f run_one
printf '%s\0' "${bins[@]}" | xargs -0 -P "$MAYHEM_JOBS" -I{} bash -c 'run_one "$1" "$2"' _ {} "$results"
passed=0 failed=0
for b in "${bins[@]}"; do
  r="$results/$(basename "$b")"
  if [ -f "$r" ] && [ "$(head -1 "$r")" = pass ]; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
    if [ -f "$r" ]; then tail -n +2 "$r"; else echo "FAIL: $(basename "$b") (no result)"; fi
  fi
done
rm -rf "$results"
echo "$passed/${#bins[@]} test configurations passed"
emit_ctrf "adafruit-gps-host-tests" "$passed" "$failed"
