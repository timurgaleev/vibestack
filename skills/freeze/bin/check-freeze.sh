#!/usr/bin/env bash
# check-freeze.sh — PreToolUse hook for /freeze skill
# Reads JSON from stdin, checks if the edited path is within the freeze
# boundary: file_path for Edit/Write, notebook_path for NotebookEdit.
# Returns a PreToolUse hookSpecificOutput with permissionDecision "deny" to block,
# or {} to allow. The decision MUST be nested under hookSpecificOutput — Claude
# Code ignores a top-level permissionDecision, which silently no-ops the block.
# The same decision is also emitted flat at the top level, the form Copilot CLI
# documents; the inline envelopes below carry both copies too.
#
# Polarity: freeze is a DENY-tier hook, so an unreadable payload DENIES
# (fail closed), and so does a payload that parses but carries no path: the
# hook is registered only on Edit, Write and NotebookEdit, so a pathless
# payload is a schema it does not understand. Any unexpected death denies too
# (the EXIT trap below). This is the opposite edge-handling from careful's
# ask-tier and intentionally so: /guard runs both, and a boundary that fails
# open is not a boundary.
set -euo pipefail
# bash 5.2+ writes a heredoc or here-string under 64 KiB into a pipe and can hang
# on a small macOS pipe; compat 5.0 keeps the temp file (test/test-heredoc-compat.sh).
[ "${BASH_VERSINFO[0]}" -lt 5 ] || BASH_COMPAT=50

# Deny-tier backstop: any unexpected non-zero exit (a failing pipeline under
# set -e, an unreadable state file, a deleted cwd) would otherwise end with no
# decision JSON, which Claude Code treats as non-blocking — the edit proceeds.
# Every deliberate output sets _FREEZE_DECIDED right after it is printed, so a
# late failure never prints a second JSON object.
_FREEZE_DECIDED=""
# _freeze_inline_deny REASON — a deny built without the shared helpers. REASON
# is a fixed message from this file (no quotes or backslashes), never input.
# Codex fails open on any output key it does not know, so it gets the nested
# copy alone (see vibe_hook_decision).
_freeze_inline_deny() {
  if [ "${VIBESTACK_HOOK_HOST:-}" = codex ]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$1"
  else
    printf '{"permissionDecision":"deny","permissionDecisionReason":"%s","hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$1" "$1"
  fi
}
_freeze_backstop() {
  local rc=$?
  if [ "$rc" -ne 0 ] && [ -z "$_FREEZE_DECIDED" ]; then
    _FREEZE_DECIDED=1
    _freeze_inline_deny "[freeze] Hook failed unexpectedly (exit $rc) - blocked, fail closed. Check ~/.vibestack/freeze-dir.txt or run /unfreeze."
    exit 0
  fi
}
trap _freeze_backstop EXIT

# Opt-in debug logging. No-op unless VIBESTACK_DEBUG=1.
# Subshell-isolated so logging errors never affect the hook decision.
# WARNING: when enabled, records the file paths Claude attempts to edit.
_vibestack_log() {
  [ "${VIBESTACK_DEBUG:-0}" = "1" ] || return 0
  (
    set +e
    local hook="$1" decision="$2" reason="$3" payload="${4:-}"
    local log_dir="${VIBESTACK_HOME:-$HOME/.vibestack}"
    local log_file="$log_dir/hook.log"
    local lock_file="$log_dir/hook.log.lock"
    mkdir -p "$log_dir" 2>/dev/null
    if [ -f "$log_file" ]; then
      local size
      size=$(wc -c < "$log_file" 2>/dev/null || echo 0)
      if [ "$size" -gt 1048576 ] 2>/dev/null; then
        mv "$log_file" "$log_file.1" 2>/dev/null
      fi
    fi
    local ts
    ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    local line
    line=$(printf '%s hook=%s decision=%s reason=%s payload=%q\n' \
      "$ts" "$hook" "$decision" "$reason" "$payload")
    if command -v flock >/dev/null 2>&1; then
      (
        flock 9
        printf '%s\n' "$line" >> "$log_file"
      ) 9>"$lock_file"
    else
      printf '%s\n' "$line" >> "$log_file"
    fi
  ) 2>/dev/null
  return 0
}

# Opt-in structured analytics event (same VIBESTACK_DEBUG gate — no unconditional
# egress). Records only skill/decision/pattern/ts/repo, never the file path.
_vibestack_analytics() {
  [ "${VIBESTACK_DEBUG:-0}" = "1" ] || return 0
  (
    set +e
    local decision="$1" pattern="$2"
    local dir="${VIBESTACK_HOME:-$HOME/.vibestack}/analytics"
    mkdir -p "$dir" 2>/dev/null
    local ts repo
    ts=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    repo=$(basename "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null || echo unknown)
    printf '{"event":"hook_fire","skill":"freeze","decision":"%s","pattern":"%s","ts":"%s","repo":"%s"}\n' \
      "$decision" "$pattern" "$ts" "$repo" >> "$dir/skill-usage.jsonl" 2>/dev/null
  ) 2>/dev/null
  return 0
}

INPUT=$(cat)

# Shared JSON helpers (extractor + encoder) — one copy for careful AND freeze.
# freeze previously carried its own grep-first extractor which truncated at
# escaped quotes and failed OPEN; the shared file kills that drift class.
_HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Freeze is deny-tier: if its own helpers are missing/broken (partial install,
# mid-upgrade state), the boundary must fail CLOSED — inline JSON, since the
# encoder we would normally use lives in the file that just failed to load.
# NOTE: bash treats `.` on a MISSING file as fatal in non-interactive shells
# (an if-guard cannot catch it) — the existence check must come first.
_HOOK_HELPER="$_HOOK_DIR/../../careful/bin/hook-extract.sh"
# shellcheck source=/dev/null  # resolved at run time, beside this script
if [ ! -f "$_HOOK_HELPER" ] || ! . "$_HOOK_HELPER" 2>/dev/null; then
  _freeze_inline_deny "[freeze] Hook helpers unavailable (broken install?) - blocked, fail closed. Reinstall vibestack or run /unfreeze."
  _FREEZE_DECIDED=1
  exit 0
fi

STATE_DIR="${VIBESTACK_HOME:-$HOME/.vibestack}"
FREEZE_FILE="$STATE_DIR/freeze-dir.txt"

if [ ! -f "$FREEZE_FILE" ]; then
  _vibestack_log freeze allow no-freeze-state ""
  echo '{}'
  _FREEZE_DECIDED=1
  exit 0
fi

# Line 1 is the boundary. freeze-state.sh writes it verbatim and stamps line 2
# with its owner token, so that line is used as-is; a hand-written file gets
# LEADING/TRAILING whitespace trimmed. A blanket `tr -d '[:space:]'` would
# delete INTERNAL spaces too, so "~/My Project/src" could never match anything.
# An unreadable file fails here and the backstop denies.
FREEZE_DIR=$(sed -n '1p' "$FREEZE_FILE")
case "$(sed -n '2p' "$FREEZE_FILE")" in
  vibe-freeze-v1:*) ;;
  *) FREEZE_DIR=$(printf '%s\n' "$FREEZE_DIR" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//') ;;
esac
# A literal leading ~ in the state file never matches absolute tool paths
# (tilde is not expanded from variables) — expand it here.
# shellcheck disable=SC2088  # the literal ~ is what is matched
case "$FREEZE_DIR" in
  "~/"*) FREEZE_DIR="$HOME/${FREEZE_DIR#\~/}" ;;
  "~") FREEZE_DIR="$HOME" ;;
esac

if [ -z "$FREEZE_DIR" ]; then
  _vibestack_log freeze allow empty-freeze-dir ""
  echo '{}'
  _FREEZE_DECIDED=1
  exit 0
fi

# A relative boundary means nothing without the cwd it was written from, and
# the hook's cwd is not that. Deny instead of guessing; the state is kept.
case "$FREEZE_DIR" in
  /*) ;;
  *)
    _vibestack_log freeze deny relative-boundary ""
    vibe_hook_decision deny "[freeze] The saved boundary '$FREEZE_DIR' is a relative path, which is ambiguous. Blocked (fail closed). Re-run /freeze with the directory, or run /unfreeze."
    _FREEZE_DECIDED=1
    exit 0
    ;;
esac

# Older bash backs here-strings with a temp file; with no writable temp folder
# (a sandbox) the path loop below would read nothing and allow.
if ! { : <<< x; } 2>/dev/null; then
  vibe_hook_decision deny "[freeze] Cannot check this edit here (no writable temp folder). Blocked (fail closed). Freeze boundary: $FREEZE_DIR"
  _FREEZE_DECIDED=1; exit 0
fi

# Codex's apply_patch names its files in the patch text (tool_input.command),
# in "*** Add File:", "*** Update File:", "*** Delete File:" and "*** Move to:"
# headers. Each path goes back through this hook as a file_path, from the
# payload's cwd; the first non-allow answer is the answer. A patch that cannot
# be read while frozen is denied. Exit 3 from the parser: not an apply_patch.
if ! command -v python3 >/dev/null 2>&1; then
  case "$INPUT" in
    *apply_patch*|*'*** Begin Patch'*)
      vibe_hook_decision deny "[freeze] python3 is needed to read an apply_patch payload. Blocked (fail closed). Freeze boundary: $FREEZE_DIR"
      _FREEZE_DECIDED=1; exit 0 ;;
  esac
else
  set +e
  _PATCH=$(printf '%s' "$INPUT" | python3 -I -c 'import sys, json, os
try:
    d = json.loads(sys.stdin.read())
except Exception:
    sys.exit(3)
if not isinstance(d, dict):
    sys.exit(3)
ti = d.get("tool_input")
patch = ti if isinstance(ti, str) else None
if isinstance(ti, dict):
    patch = next((ti[k] for k in ("command", "input", "patch") if isinstance(ti.get(k), str)), None)
if d.get("tool_name") != "apply_patch" and not (patch or "").lstrip().startswith("*** Begin Patch"):
    sys.exit(3)
def fail(why):
    sys.stdout.write(why)
    sys.exit(2)
if not patch or not patch.strip():
    fail("the apply_patch payload has no patch text")
lines = patch.strip().replace("\r\n", "\n").split("\n")
if lines[0].strip() != "*** Begin Patch" or lines[-1].strip() != "*** End Patch":
    fail("the patch is missing its *** Begin Patch / *** End Patch markers")
heads = ("*** Add File: ", "*** Update File: ", "*** Delete File: ", "*** Move to: ")
paths = []
for line in lines[1:-1]:
    s = line.lstrip()
    if not s.startswith("*** "):
        continue
    h = next((h for h in heads if s.startswith(h)), None)
    if h:
        paths.append(s[len(h):])
    elif s.rstrip() != "*** End of File":
        fail("unrecognized patch header: " + s[:80])
if not paths:
    fail("the patch names no file")
cwd = d.get("cwd") or os.getcwd()
if not isinstance(cwd, str) or not cwd.startswith("/") or "\n" in cwd or not os.path.isdir(cwd):
    fail("the payload cwd is not an absolute directory")
print(cwd)
for p in paths:
    print(json.dumps({"tool_name": "Write", "tool_input": {"file_path": p}}))' 2>/dev/null)
  _PATCH_RC=$?
  set -e
  if [ "$_PATCH_RC" -ne 3 ]; then
    if [ "$_PATCH_RC" -ne 0 ]; then
      _vibestack_log freeze deny unreadable-patch ""
      vibe_hook_decision deny "[freeze] Blocked: ${_PATCH:-the apply_patch payload could not be read}. Freeze boundary: $FREEZE_DIR"
      _FREEZE_DECIDED=1; exit 0
    fi
    _PATCH_CWD="${_PATCH%%$'\n'*}"
    while IFS= read -r _pl; do
      _out=$(cd "$_PATCH_CWD" && printf '%s' "$_pl" | bash "$_HOOK_DIR/check-freeze.sh" 2>/dev/null) || _out=""
      [ "$_out" = "{}" ] && continue
      [ -n "$_out" ] || _out=$(vibe_hook_decision deny "[freeze] Checking one apply_patch path failed. Blocked (fail closed). Freeze boundary: $FREEZE_DIR")
      printf '%s\n' "$_out"
      _FREEZE_DECIDED=1; exit 0
    done <<< "${_PATCH#*$'\n'}"
    _vibestack_log freeze allow patch-inside-boundary ""
    echo '{}'
    _FREEZE_DECIDED=1; exit 0
  fi
fi

# Extract the edited path with the shared real-JSON parser. Edit and Write
# carry tool_input.file_path; NotebookEdit carries tool_input.notebook_path,
# and reading file_path alone let every notebook edit through.
#
# Command substitution strips trailing newlines, which would check a path other
# than the one the tool writes; the "x" sentinel keeps them.
_extract_path() {
  local _raw
  _raw=$(vibe_hook_extract_field "$INPUT" "$1" && printf x) || return 1
  FILE_PATH="${_raw%x}"
}
# Copilot CLI's edit and create tools name the file tool_input.path. Every field
# is read: a payload naming two different paths is denied below, so an inside
# file_path cannot vouch for an outside notebook_path the tool writes.
set +e
PATH_FIELD=""
FILE_PATH=""
_MIXED_PATHS=0
EXTRACT_RC=0
for _f in file_path notebook_path path; do
  _prev="$FILE_PATH"
  _extract_path "$_f" || { EXTRACT_RC=1; break; }
  if [ -z "$FILE_PATH" ]; then
    FILE_PATH="$_prev"
  elif [ -z "$PATH_FIELD" ]; then
    PATH_FIELD="$_f"
  elif [ "$FILE_PATH" != "$_prev" ]; then
    _MIXED_PATHS=1
  fi
done
PATH_FIELD="${PATH_FIELD:-file_path}"
set -e

# Unparseable payload (or no parser available): DENY. A boundary hook that
# allows what it cannot read is not a boundary — and empty stdin is unreadable
# too, since a real PreToolUse call always carries a payload.
if [ "$EXTRACT_RC" -ne 0 ]; then
  _vibestack_log freeze deny unparseable-payload ""
  _vibestack_analytics deny unparseable_payload
  vibe_hook_decision deny "[freeze] Could not parse the tool payload to check the freeze boundary. Blocked (fail closed). Freeze boundary: $FREEZE_DIR"
  _FREEZE_DECIDED=1
  exit 0
fi

# Parsed fine but no path field is present: the hook cannot tell what
# the edit touches, so it cannot vouch for the boundary — deny.
if [ -z "$FILE_PATH" ]; then
  _vibestack_log freeze deny no-file-path ""
  _vibestack_analytics deny no_file_path
  vibe_hook_decision deny "[freeze] The tool payload names no file_path, notebook_path or path, so the freeze boundary cannot be checked. Blocked (fail closed). Freeze boundary: $FREEZE_DIR"
  _FREEZE_DECIDED=1
  exit 0
fi
if [ "$_MIXED_PATHS" -eq 1 ]; then
  _vibestack_log freeze deny mixed-path-fields ""
  _vibestack_analytics deny mixed_path_fields
  vibe_hook_decision deny "[freeze] The tool payload names different paths in file_path, notebook_path and path, so the hook cannot tell which one the tool writes. Blocked (fail closed). Freeze boundary: $FREEZE_DIR"
  _FREEZE_DECIDED=1
  exit 0
fi

# _deny_path KEY REASON — deny a path whose shape cannot be checked.
_deny_path() {
  _vibestack_log freeze deny "$1" ""
  _vibestack_analytics deny "$1"
  vibe_hook_decision deny "[freeze] Blocked: $2 Freeze boundary: $FREEZE_DIR"
  _FREEZE_DECIDED=1
  exit 0
}
case "$FILE_PATH" in
  *$'\n'*|*$'\r'*)
    _deny_path control_char "the $PATH_FIELD contains a newline or carriage return, so it cannot be checked as one path." ;;
esac
if [ "${#FILE_PATH}" -gt 4096 ]; then
  _deny_path path_too_long "the $PATH_FIELD is longer than 4096 characters."
fi
# A drive-letter, UNC or backslash path is not absolute to this shell, so it
# would be judged as <cwd>/C:\... or <cwd>/..\x — inside the boundary whenever
# the session is, while Windows reads "\" as a separator and writes elsewhere.
case "$FILE_PATH" in
  [A-Za-z]:*|*'\'*)
    _deny_path windows_path "the $PATH_FIELD '$FILE_PATH' is a Windows drive, UNC or backslash path, which this hook cannot place against the boundary." ;;
esac
# Same trap for ~: left unexpanded, "~/.zshrc" would be judged as <cwd>/~/.zshrc.
# shellcheck disable=SC2088  # the literal ~ is what is matched
case "$FILE_PATH" in
  "~") FILE_PATH="$HOME" ;;
  "~/"*) FILE_PATH="$HOME/${FILE_PATH#\~/}" ;;
esac

# Resolve to absolute path
case "$FILE_PATH" in
  /*) ;;
  *) FILE_PATH="$(pwd)/$FILE_PATH" ;;
esac

# Normalize: remove double slashes and trailing slash
FILE_PATH=$(printf '%s' "$FILE_PATH" | sed -E 's|/+|/|g;s|/$||')

# Resolve symlinks and .. sequences (POSIX-portable, works on macOS).
# The FULL path is resolved, including the FINAL component: resolving only the
# parent directory let an in-boundary symlink pointing at an out-of-boundary
# target sail through the check while the actual write landed outside the
# boundary. A final component that is a symlink is followed (bounded,
# cycle-safe) so the TARGET gets checked; a final component that does not exist
# yet (new file) has nothing to follow and parent resolution is correct.
#
# _split sets _SD/_SB to the parent and last component without a dirname or
# basename process: macOS dirname fails on a parent over 1024 bytes (the walk
# then judged the cwd), and a fork per missing component let a long path outrun
# the hook timeout, which Copilot treats as allow.
_split() {
  case "$1" in
    */*) _SD="${1%/*}"; _SB="${1##*/}"; [ -n "$_SD" ] || _SD=/ ;;
    *) _SD=.; _SB="$1" ;;
  esac
}
_resolve_path() {
  local _p="$1" _dir _base _tgt _i=0 _SD _SB
  # The root directory is its own dirname and its own basename, so the generic
  # path below reassembles it as "//" — a boundary string nothing matches,
  # which turns a freeze on / into "deny every edit".
  [ "$_p" = "/" ] && { printf '/'; return; }
  while [ -L "$_p" ] && [ "$_i" -lt 40 ]; do
    _tgt=$(readlink "$_p" 2>/dev/null) || break
    case "$_tgt" in
      /*) _p="$_tgt" ;;
      *) _split "$_p"; _p="$_SD/$_tgt" ;;
    esac
    _i=$((_i + 1))
  done
  # A link target or a hand-written boundary may carry repeated or trailing
  # slashes, which the split below would read as empty components.
  _p=$(printf '%s' "$_p" | sed -E 's|/+|/|g;s|(.)/$|\1|')
  [ "$_p" = "/" ] && { printf '/'; return; }
  _split "$_p"
  _dir="$_SD"
  _base="$_SB"
  # Write creates missing parent directories, so the parent may not exist yet.
  # Resolve the nearest existing ancestor and append the missing components
  # verbatim. A "." or ".." among them, or a dangling symlink, cannot be
  # resolved without guessing what the write will create, so the whole path is
  # unresolvable (empty output) and the caller denies.
  local _tail="$_base" _c
  case "$_base" in .|..) return 1 ;; esac
  while [ ! -d "$_dir" ]; do
    [ -L "$_dir" ] && return 1
    _split "$_dir"
    _c="$_SB"
    case "$_c" in .|..) return 1 ;; esac
    _tail="$_c/$_tail"
    _dir="$_SD"
  done
  # -P: the kernel walks <symlink>/.. to the parent of the link's target; a
  # logical cd folds it into the link's own directory instead.
  _dir="$(cd -P -- "$_dir" 2>/dev/null && pwd -P)" || return 1
  if [ "$_dir" = "/" ]; then
    printf '/%s' "$_tail"
  else
    printf '%s/%s' "$_dir" "$_tail"
  fi
}
# _lexical_path ABS — drop "." and fold ".." textually, without touching the
# filesystem.
_lexical_path() {
  local _rest="${1#/}" _c _out=""
  while [ -n "$_rest" ]; do
    case "$_rest" in
      */*) _c="${_rest%%/*}"; _rest="${_rest#*/}" ;;
      *) _c="$_rest"; _rest="" ;;
    esac
    case "$_c" in
      ''|.) ;;
      ..) _out="${_out%/*}" ;;
      *) _out="$_out/$_c" ;;
    esac
  done
  printf '%s' "${_out:-/}"
}
# Two readings of the same path: the physical one the kernel follows, and the
# lexical one a tool gets when it normalises the path before writing. Both
# must be inside, because the hook cannot know which one the write uses.
_LEX_PATH=$(_resolve_path "$(_lexical_path "$FILE_PATH")") || _LEX_PATH=""
FILE_PATH=$(_resolve_path "$FILE_PATH") || FILE_PATH=""
FREEZE_DIR=$(_resolve_path "$FREEZE_DIR") || FREEZE_DIR=""
if [ -z "$FILE_PATH" ] || [ -z "$_LEX_PATH" ] || [ -z "$FREEZE_DIR" ]; then
  _vibestack_log freeze deny unresolvable-path "$FILE_PATH"
  _vibestack_analytics deny unresolvable_path
  vibe_hook_decision deny "[freeze] Blocked: the $PATH_FIELD (or the freeze boundary) runs through a directory that does not exist yet via '.', '..' or a dangling symlink, so it cannot be checked against the boundary. Use a plain path. Freeze boundary: $(sed -n '1p' "$FREEZE_FILE")"
  _FREEZE_DECIDED=1
  exit 0
fi

# A boundary of / contains every absolute path; matching "${FREEZE_DIR}/"*
# there would build the pattern "//"* and deny everything.
_inside() {
  [ "$FREEZE_DIR" = "/" ] && return 0
  case "$1" in
    "${FREEZE_DIR}/"*|"${FREEZE_DIR}") return 0 ;;
  esac
  return 1
}
_INSIDE=0
if _inside "$FILE_PATH"; then
  if _inside "$_LEX_PATH"; then
    _INSIDE=1
  else
    FILE_PATH="$_LEX_PATH"
  fi
fi

case "$_INSIDE" in
  1)
    _vibestack_log freeze allow inside-boundary "$FILE_PATH"
    echo '{}'
    _FREEZE_DECIDED=1
    ;;
  *)
    _vibestack_log freeze deny outside-boundary "$FILE_PATH (boundary=$FREEZE_DIR)"
    _vibestack_analytics deny boundary_deny
    # The reason is JSON-encoded by the shared helper. Never interpolate paths
    # into hand-built JSON: a path containing a quote or newline produces
    # malformed JSON, and the deny silently no-ops.
    vibe_hook_decision deny "[freeze] Blocked: $PATH_FIELD $FILE_PATH is outside the freeze boundary ($FREEZE_DIR). Only edits within the frozen directory are allowed; run /unfreeze to remove the boundary."
    _FREEZE_DECIDED=1
    ;;
esac
