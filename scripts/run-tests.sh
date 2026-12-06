#!/usr/bin/env bash
# run-tests.sh — the pack's one test command (`bun run test`, `npm test`).
#
# Runs every test/test-*.sh, or only the suites given as arguments, each in its
# own bash, then lists the suites that failed and exits 1 if any did. A failing
# suite does not stop the rest, so one run shows the whole state of the tree.
#
# Usage: scripts/run-tests.sh [suite.sh ...]
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ $# -gt 0 ]; then
  suites=("$@")
else
  suites=("$ROOT"/test/test-*.sh)
fi

failed=()
for t in "${suites[@]}"; do
  echo "=== $(basename "$t")"
  # stdin from /dev/null: a suite that waits on a terminal fails instead of hanging.
  bash "$t" </dev/null || failed+=("$(basename "$t")")
done

echo
echo "run-tests: $(( ${#suites[@]} - ${#failed[@]} )) of ${#suites[@]} suites passed"
if [ "${#failed[@]}" -gt 0 ]; then
  printf 'FAILED: %s\n' "${failed[@]}"
  exit 1
fi
