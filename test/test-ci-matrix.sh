#!/usr/bin/env bash
# CI coverage guard: every test/test-*.sh runs in the workflow matrix, and the
# one local test command runs every suite and fails when any of them fails.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WF="$ROOT/.github/workflows/tests.yml"
RUN="$ROOT/scripts/run-tests.sh"
TMP="$(mktemp -d)"
pass=0; fail=0
ok() { pass=$((pass+1)); echo "  ok   $1"; }
no() { fail=$((fail+1)); echo "  FAIL $1"; }
trap 'rm -rf "$TMP"' EXIT

# missing_suites <workflow> -> one line per test/test-*.sh the matrix does not name
missing_suites() {
  local t
  for t in "$ROOT"/test/test-*.sh; do
    t="$(basename "$t")"
    grep -qE "^[[:space:]]+- ${t//./\\.}[[:space:]]*$" "$1" || echo "$t"
  done
}

# 1. The real matrix names every suite.
out="$(missing_suites "$WF")"
[ -z "$out" ] && ok "every test/test-*.sh is in the workflow matrix" \
  || no "suites missing from the matrix: $(printf '%s' "$out" | tr '\n' ' ')"

# 2. The guard sees a suite dropped from the matrix.
grep -v -- '- test-hooks.sh' "$WF" > "$TMP/tests.yml"
out="$(missing_suites "$TMP/tests.yml")"
grep -qx test-hooks.sh <<<"$out" && ok "a suite removed from the matrix is reported" \
  || no "guard missed a removed suite: '$out'"

# 3. package.json's test script is the runner.
t="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("scripts",{}).get("test",""))' "$ROOT/package.json")"
[ "$t" = "bash scripts/run-tests.sh" ] && ok "package.json test runs scripts/run-tests.sh" \
  || no "package.json test is '$t'"

# 4. The runner runs every suite it is given, names the ones that failed and
#    exits non-zero; all green exits 0.
mkdir -p "$TMP/s"
printf '#!/usr/bin/env bash\necho a >> "%s/ran"\n' "$TMP" > "$TMP/s/test-a.sh"
printf '#!/usr/bin/env bash\necho b >> "%s/ran"\nexit 1\n' "$TMP" > "$TMP/s/test-b.sh"
printf '#!/usr/bin/env bash\necho c >> "%s/ran"\n' "$TMP" > "$TMP/s/test-c.sh"
if [ -f "$RUN" ]; then
  out="$(bash "$RUN" "$TMP/s/test-a.sh" "$TMP/s/test-b.sh" "$TMP/s/test-c.sh" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] && [ "$(tr -d '\n' < "$TMP/ran")" = "abc" ] && grep -q 'FAILED: test-b.sh' <<<"$out" \
    && ok "runner runs every suite, names the failure and exits non-zero" \
    || no "runner with one failure: rc=$rc ran='$(tr -d '\n' < "$TMP/ran" 2>/dev/null)' out: $out"
  out="$(bash "$RUN" "$TMP/s/test-a.sh" "$TMP/s/test-c.sh" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && ok "runner exits 0 when every suite passes" || no "runner all-green: rc=$rc out: $out"
else
  no "scripts/run-tests.sh does not exist"
fi

echo
echo "test-ci-matrix: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
