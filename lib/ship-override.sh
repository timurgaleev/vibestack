#!/bin/bash
# lib/ship-override.sh - keep Claude Code's built-in /ship from hiding the pack's.
#
# Claude Code 2.1.337 ships a built-in /ship and refuses to load a user skill of
# that name while it is on. "skillOverrides": {"ship-local": "off"} in
# ~/.claude/settings.json turns off only that built-in (/steward stays on).
# Without it the pack's /ship is installed but never loads, so every user-scope
# install that lands the claude skills sets it, not only the configuration phase.
#
# Ownership: the key is written only when absent, and only then is the marker
# written; ship_override_revert removes the key only when that marker is present
# and the value is still "off". Any value already there, null included, is the
# user's and is kept. Sourced by install and uninstall; defines functions only.

[ "${BASH_VERSINFO[0]}" -lt 5 ] || BASH_COMPAT=50

ship_override_settings() { echo "$HOME/.claude/settings.json"; }
ship_override_marker() { echo "${VIBESTACK_HOME:-$HOME/.vibestack}/ship-override.txt"; }

ship_override_note() {
  echo "  ! $1: $2. Claude Code's built-in /ship hides this pack's /ship; add"
  echo "      \"skillOverrides\": { \"ship-local\": \"off\" }"
  echo "    to ~/.claude/settings.json, then restart Claude Code."
}

# ship_override_apply [--dry-run|--check] — prints one line when it changes or
# finds something. --check only reports (project scope must not write).
ship_override_apply() {
  local f marker mode="${1:-write}" rc=0 out
  f=$(ship_override_settings); marker=$(ship_override_marker)
  if [ "$mode" = "--dry-run" ]; then
    echo "  would set skillOverrides.ship-local=off in $f (so the pack's /ship loads)"
    return 0
  fi
  if ! command -v python3 >/dev/null 2>&1; then
    ship_override_note "$f" "python3 not found, so it was not checked"
    return 0
  fi
  # Writes through a symlink (dotfile managers) and replaces atomically.
  out=$(python3 -I - "$f" "$mode" <<'PYEOF'
import json, os, sys, tempfile
given, mode = sys.argv[1], sys.argv[2]
path = os.path.realpath(given)

def overrides_of(p):
    if not os.path.exists(p):
        return {}, {}
    with open(p, encoding="utf-8") as fh:
        text = fh.read()
    data = json.loads(text) if text.strip() else {}
    if not isinstance(data, dict):
        raise ValueError("not an object")
    ov = data.get("skillOverrides", {})
    if ov is None:
        ov = {}
    if not isinstance(ov, dict):
        raise ValueError("skillOverrides is not an object")
    return data, ov

data, overrides = overrides_of(path)
# settings.local.json outranks settings.json; a value there decides the outcome.
# It sits beside the path Claude Code reads, not beside a symlink's target.
_, local = overrides_of(os.path.join(os.path.dirname(given), "settings.local.json"))
if "ship-local" in local and local["ship-local"] != "off":
    print("local:" + json.dumps(local["ship-local"])); sys.exit(0)
if "ship-local" in overrides:
    v = overrides["ship-local"]
    print("present" if v == "off" else "user:" + json.dumps(v)); sys.exit(0)
if mode == "--check":
    print("absent"); sys.exit(0)
data["skillOverrides"] = {**overrides, "ship-local": "off"}
os.makedirs(os.path.dirname(path), exist_ok=True)
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".settings.", suffix=".tmp")
with os.fdopen(fd, "w", encoding="utf-8") as fh:
    json.dump(data, fh, indent=2)
    fh.write("\n")
if os.path.exists(path):
    os.chmod(tmp, os.stat(path).st_mode & 0o777)
os.replace(tmp, path)
print("written")
PYEOF
) || rc=$?
  case "$rc:$out" in
    0:written)
      if mkdir -p "$(dirname "$marker")" 2>/dev/null && printf '%s\n' "$f" > "$marker" 2>/dev/null; then
        echo "  + skillOverrides.ship-local=off in $f (Claude Code's built-in /ship would hide the pack's)"
      else
        echo "  + skillOverrides.ship-local=off in $f; could not write $marker, so ./uninstall will leave the key"
      fi ;;
    0:present) : ;;
    0:absent) ship_override_note "$f" "not set" ;;
    0:user:*)
      echo "  ! $f sets skillOverrides.ship-local=${out#user:}; leaving it — the pack's /ship will not load while the built-in is on." ;;
    0:local:*)
      echo "  ! $(dirname "$f")/settings.local.json sets skillOverrides.ship-local=${out#local:}; it wins — the pack's /ship will not load while the built-in is on." ;;
    *) ship_override_note "$f" "could not read or update it (not plain JSON?)" ;;
  esac
  return 0
}

# ship_override_revert — undoes only what ship_override_apply wrote.
ship_override_revert() {
  local f marker out rc=0
  f=$(ship_override_settings); marker=$(ship_override_marker)
  [ -f "$marker" ] || return 0
  if [ ! -f "$f" ]; then rm -f "$marker"; return 0; fi
  if ! command -v python3 >/dev/null 2>&1; then
    echo "  ! python3 not found: skillOverrides.ship-local stays in $f (the next ./uninstall retries)"
    return 0
  fi
  out=$(python3 -I - "$f" <<'PYEOF'
import json, os, sys, tempfile
path = os.path.realpath(sys.argv[1])
with open(path, encoding="utf-8") as fh:
    data = json.load(fh)
overrides = data.get("skillOverrides") if isinstance(data, dict) else None
if not isinstance(overrides, dict) or overrides.get("ship-local") != "off":
    sys.exit(0)
rest = {k: v for k, v in overrides.items() if k != "ship-local"}
out = {k: v for k, v in data.items() if k != "skillOverrides"}
if rest:
    out["skillOverrides"] = rest
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".settings.", suffix=".tmp")
with os.fdopen(fd, "w", encoding="utf-8") as fh:
    json.dump(out, fh, indent=2)
    fh.write("\n")
os.chmod(tmp, os.stat(path).st_mode & 0o777)
os.replace(tmp, path)
print("removed")
PYEOF
) || rc=$?
  if [ "$rc" != 0 ]; then
    echo "  ! could not remove skillOverrides.ship-local from $f; remove it by hand"
    return 0
  fi
  [ "$out" = "removed" ] && echo "  - removed skillOverrides.ship-local from $f"
  rm -f "$marker"
}
