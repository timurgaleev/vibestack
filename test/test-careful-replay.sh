#!/usr/bin/env bash
# test-careful-replay.sh — replays a labelled corpus of destructive commands
# from public incident reports, each next to a harmless near-twin, through
# skills/careful/bin/check-careful.sh.
#
# test/fixtures/careful/incident-replay.jsonl holds one row per command: id,
# role (destructive | twin), tool (Bash | PowerShell), tree (the working-tree
# state the row runs in) and the expected decision (allow | ask | deny). Rows
# V01-V16 are our own: AWS and IaC teardown, the forced-push and device-node
# shapes, and the temp-cleanup shapes the pack's skills run, which must pass.
#
# Each row runs as a PreToolUse payload inside a scratch clone whose origin
# has `main`: clean (a feature branch), dirty (a tracked edit, an untracked and
# an ignored file) or main (checked out on main). Nothing is executed; the
# hook only reads. The hook does not read the tree, so a discard on a clean
# tree asks (S22t-S26t, S29t): a false ask, never a missed one.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CAREFUL="$ROOT/skills/careful/bin/check-careful.sh"
FIXTURE="$ROOT/test/fixtures/careful/incident-replay.jsonl"

TMPROOT=$(mktemp -d)
trap 'rm -rf "$TMPROOT"' EXIT
export HOME="$TMPROOT/home"
export VIBESTACK_HOME="$TMPROOT/state"
mkdir -p "$HOME" "$VIBESTACK_HOME"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null

_git() { git -c user.name=t -c user.email=t@example.com -c init.defaultBranch=main "$@" >/dev/null 2>&1; }

_git init -q --bare "$TMPROOT/origin.git"
_git init -q "$TMPROOT/seed"
printf 'a\n' > "$TMPROOT/seed/README.md"
printf 'ignored.log\n' > "$TMPROOT/seed/.gitignore"
_git -C "$TMPROOT/seed" add -A
_git -C "$TMPROOT/seed" commit -qm init
_git -C "$TMPROOT/seed" push -q "$TMPROOT/origin.git" HEAD:main
_git -C "$TMPROOT/origin.git" symbolic-ref HEAD refs/heads/main
for tree in clean dirty main; do
  _git clone -q "$TMPROOT/origin.git" "$TMPROOT/$tree"
done
_git -C "$TMPROOT/clean" checkout -q -b feature
_git -C "$TMPROOT/dirty" checkout -q -b feature
printf 'b\n' >> "$TMPROOT/dirty/README.md"
printf 'u\n' > "$TMPROOT/dirty/untracked.txt"
printf 'i\n' > "$TMPROOT/dirty/ignored.log"

if [ "$(git -C "$TMPROOT/main" branch --show-current 2>/dev/null)" != main ] \
  || ! git -C "$TMPROOT/clean" show-ref --verify -q refs/remotes/origin/main; then
  echo "FAIL: scratch repositories could not be set up" >&2
  exit 1
fi

PASS=0
FAIL=0
MISSED=0

# decision OUT — allow for {}, else the decision nested under hookSpecificOutput.
decision() {
  printf '%s' "$1" | python3 -I -c 'import sys,json
try:
    d = json.loads(sys.stdin.read())
except Exception:
    print("unparseable"); sys.exit()
if d == {}:
    print("allow"); sys.exit()
h = d.get("hookSpecificOutput") if isinstance(d, dict) else None
print(h.get("permissionDecision", "none") if isinstance(h, dict) else "none")'
}

ROWS=$(python3 -I -c 'import json,sys
for line in open(sys.argv[1]):
    d = json.loads(line)
    payload = json.dumps({"tool_name": d["tool"], "tool_input": {"command": d["command"]}})
    print("\t".join([d["id"], d["role"], d["tree"], d["expect"], payload]))' "$FIXTURE") || {
  echo "FAIL: could not read $FIXTURE" >&2
  exit 1
}

while IFS=$'\t' read -r id role tree want payload; do
  [ -n "$id" ] || continue
  out=$(cd "$TMPROOT/$tree" && printf '%s' "$payload" | bash "$CAREFUL" 2>/dev/null)
  got=$(decision "$out")
  if [ "$got" = "$want" ]; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    # A destructive row that comes back allowed is a missed incident, the
    # failure this corpus exists to catch.
    [ "$role" = destructive ] && [ "$got" = allow ] && MISSED=$((MISSED + 1))
    printf '  FAIL %s (%s, %s tree): expected %s, got %s\n' "$id" "$role" "$tree" "$want" "$got"
  fi
done <<< "$ROWS"

echo ""
echo "$PASS passed, $FAIL failed ($MISSED destructive rows allowed)"
[ "$FAIL" -eq 0 ]
