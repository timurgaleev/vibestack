#!/usr/bin/env bash
# check-careful.sh — PreToolUse hook for /careful skill
# Reads JSON from stdin, checks a Bash or PowerShell command for destructive
# patterns.
# Two tiers:
#   HIGH   — a tiny set of catastrophic SIMPLE commands returns "deny"
#            (best-effort advisory hard-stop, not a policy boundary).
#   MEDIUM — the destructive families below return "ask" (always overridable).
# The decision MUST be nested under hookSpecificOutput — Claude Code ignores a
# top-level permissionDecision, which silently no-ops the warning.
# The same decision is also emitted flat at the top level, the form Copilot CLI
# documents; the inline fallback envelope below carries both copies too.
# No pipefail: the checks below pipe the command into `grep -q`, which exits on
# the first match. With pipefail the writer's SIGPIPE turns that match into a miss.
set -eu
# bash 5.2+ writes a heredoc or here-string under 64 KiB into a pipe and can hang
# on a small macOS pipe; compat 5.0 keeps the temp file (test/test-heredoc-compat.sh).
[ "${BASH_VERSINFO[0]}" -lt 5 ] || BASH_COMPAT=50

# Opt-in debug logging. No-op unless VIBESTACK_DEBUG=1.
# All side effects run in a subshell so errors never propagate back into the
# hook's decision flow (preserves set -eu safety).
# WARNING: when enabled, this records the full bash command being evaluated.
# Commands may contain secrets. Only enable on machines where ~/.vibestack/hook.log
# is acceptable as an audit trail.
_vibestack_log() {
  [ "${VIBESTACK_DEBUG:-0}" = "1" ] || return 0
  (
    set +e
    local hook="$1" decision="$2" reason="$3" payload="${4:-}"
    local log_dir="${VIBESTACK_HOME:-$HOME/.vibestack}"
    local log_file="$log_dir/hook.log"
    local lock_file="$log_dir/hook.log.lock"
    mkdir -p "$log_dir" 2>/dev/null
    # Rotate at >1MB via atomic rename (never truncate-in-place)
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

# Opt-in structured analytics event (same VIBESTACK_DEBUG gate as hook.log — no
# unconditional egress, honoring the no-telemetry-by-default policy). Records
# only skill/decision/pattern/ts/repo, never the command text.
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
    printf '{"event":"hook_fire","skill":"careful","decision":"%s","pattern":"%s","ts":"%s","repo":"%s"}\n' \
      "$decision" "$pattern" "$ts" "$repo" >> "$dir/skill-usage.jsonl" 2>/dev/null
  ) 2>/dev/null
  return 0
}

INPUT=$(cat)

# Shared JSON helpers (extractor + encoder) — one copy for careful AND freeze.
# See hook-extract.sh for the drift history that motivated the shared file.
_HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# bash treats `.` on a MISSING file as fatal non-interactively; a partial
# install must degrade to an ASK (this is the ask-tier hook), never silence.
_HOOK_HELPER="$_HOOK_DIR/hook-extract.sh"
# shellcheck source=/dev/null  # resolved at run time, beside this script
if [ ! -f "$_HOOK_HELPER" ] || ! . "$_HOOK_HELPER" 2>/dev/null; then
  if [ "${VIBESTACK_HOOK_HOST:-}" = codex ]; then
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"[careful] Hook helpers unavailable (broken install?) - cannot safety-check this command. Stop and ask the user whether to run it."}}\n'
    exit 0
  fi
  printf '{"permissionDecision":"ask","permissionDecisionReason":"[careful] Hook helpers unavailable (broken install?) - cannot safety-check this command. Approve only if you know what it does.","hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"[careful] Hook helpers unavailable (broken install?) - cannot safety-check this command. Approve only if you know what it does."}}\n'
  exit 0
fi

# Extract the "command" field value from tool_input with a real JSON parser.
#
# The previous extractor was
#   grep -o '"command"[[:space:]]*:[[:space:]]*"[^"]*"'
# whose [^"]* stops at the first escaped quote in the JSON string value. Any
# destructive command preceded by a quoted argument was therefore truncated
# away before the pattern checks ever ran:
#
#   git commit -m "wip" && rm -rf /   ->  CMD='git commit -m \'   -> allowed
#   bash -c "rm -rf /"                ->  CMD='bash -c \'         -> allowed
#   echo "x"; rm -rf ~                ->  CMD='echo \'            -> allowed
#
# The python fallback only ran when the grep result was EMPTY, so a truncated
# extraction was never repaired. Parse the payload properly instead, and fail
# CLOSED when it cannot be parsed at all — a hook that gates destructive
# commands must not allow-by-default on unreadable input.
set +e
CMD=$(vibe_hook_extract_field "$INPUT" command)
EXTRACT_RC=$?
set -e

# No parser available, or the payload is not parseable JSON. Fail closed.
# Empty stdin counts as unreadable too: a PreToolUse call always carries a
# payload, so nothing on stdin means something upstream broke — not that there
# is nothing to check.
if [ "$EXTRACT_RC" -ne 0 ]; then
  _vibestack_log careful ask unparseable-payload ""
  vibe_hook_decision ask "[careful] Could not parse the tool payload to safety-check this command. Approve only if you know what it does."
  exit 0
fi

# Parsed fine, but there is no command field: an Edit/Write payload, or nothing
# to check. An edit to a file that gates the build (lint, type, CI, migrations)
# asks — the cheap way past a failing check is to loosen the check.
if [ -z "$CMD" ]; then
  set +e
  _FILE_PATH=$(vibe_hook_extract_field "$INPUT" file_path)
  # Copilot CLI's edit and create tools name the file tool_input.path.
  [ -n "$_FILE_PATH" ] || _FILE_PATH=$(vibe_hook_extract_field "$INPUT" path)
  set -e
  # The basename is compared lower-cased: on a case-insensitive filesystem
  # ESLINT.CONFIG.JS is the same gate as eslint.config.js.
  _GATE_PATH="$_FILE_PATH"
  if [ -n "$_FILE_PATH" ]; then
    _GATE_BASE=$(printf '%s' "${_FILE_PATH##*/}" | tr '[:upper:]' '[:lower:]')
    case "$_FILE_PATH" in */*) _GATE_PATH="${_FILE_PATH%/*}/$_GATE_BASE" ;; *) _GATE_PATH="$_GATE_BASE" ;; esac
  fi
  _IS_GATE=0
  # An ignore file only ever exempts files from a check, so creating one asks
  # as well. Any other gate that does not exist yet is being added, not loosened.
  if [ -n "$_FILE_PATH" ] && printf '%s' "$_GATE_PATH" | grep -qE \
    '(^|/)(\.(eslint|stylelint|markdownlint|semgrep|gitleaks)ignore|\.gitleaks\.toml)$' 2>/dev/null; then
    _IS_GATE=1
  elif [ -n "$_FILE_PATH" ] && { [ -e "$_FILE_PATH" ] || [ -L "$_FILE_PATH" ]; } && printf '%s' "$_GATE_PATH" | grep -qE \
    -e '(^|/)(\.(eslint|stylelint|markdownlint)rc(\.[a-z0-9_-]+)*|eslint\.config\.[a-z]+|(eslint|prettier|stylelint|commitlint|oxlint)\.config(\.[a-z0-9_-]+)*\.(c|m)?(j|t)s|biome\.jsonc?|\.?ruff\.toml|\.pre-commit-config\.ya?ml|tsconfig(\.[a-z]+)?\.json|\.gitlab-ci\.ya?ml|jenkinsfile|codecov\.ya?ml|\.golangci\.ya?ml|pytest\.ini|\.flake8|mypy\.ini|\.?lefthook\.ya?ml)$' \
    -e '(^|/)\.github/workflows/.+\.ya?ml$' \
    -e '(^|/)(migrations|migrate|alembic/versions)/.+$' \
    -e '(^|/)(\.husky|\.git/hooks)/.+$' 2>/dev/null; then
    _IS_GATE=1
  fi
  if [ "$_IS_GATE" -eq 1 ]; then
    _vibestack_log careful ask gate-file "$_FILE_PATH"
    _vibestack_analytics ask gate_file
    vibe_hook_decision ask "[careful] Gate file: ${_FILE_PATH##*/}. Fix the code, not the gate — confirm this edit tightens or keeps the check rather than silencing a failure."
    exit 0
  fi
  _vibestack_log careful allow no-command ""
  echo '{}'
  exit 0
fi

CMD_LOWER=$(printf '%s' "$CMD" | tr '[:upper:]' '[:lower:]')

# --- Shell-obfuscation tripwire ---
# Every check below inspects the command as a STRING, but bash executes what the
# string MEANS after expansion. ${IFS} holds the default field separator and
# contains no literal whitespace, so
#
#   rm${IFS}-rf${IFS}/
#
# matches none of the `rm\s+` patterns while executing as a full recursive
# delete. The same holds for a command assembled by a base64 decode piped to a
# shell. Rather than try to out-parse bash, treat these splitting/decoding
# primitives as a reason to ask: they are vanishingly rare in commands a human
# actually means to run unattended.
if printf '%s' "$CMD" | grep -qE '\$\{IFS\}|\$IFS|\$\(echo[^)]*base64[^)]*\)|base64[[:space:]]+(-d|--decode)[^|]*\|[[:space:]]*(sh|bash)' 2>/dev/null; then
  _vibestack_log careful ask shell-obfuscation "$CMD"
  _vibestack_analytics ask shell_obfuscation
  vibe_hook_decision ask "[careful] Shell obfuscation detected (IFS word-splitting or base64-to-shell). Read the command carefully before approving."
  exit 0
fi

# Every check below reads the command with each commit message masked: a
# message that says "drop table" or "rm -rf ~/" describes a change, it does not
# run one. The masker hands back the command unchanged whenever it cannot be
# sure what is message and what is command. The obfuscation tripwire above
# keeps reading the raw text.
CMD_MEDIUM="$CMD"
case "$CMD" in
  *commit*)
    _MASKED=$(printf '%s' "$CMD" | awk -f "$_HOOK_DIR/mask-commit-message.awk" 2>/dev/null) \
      && [ -n "$_MASKED" ] && CMD_MEDIUM="$_MASKED"
    ;;
esac
CMD_MEDIUM_LOWER=$(printf '%s' "$CMD_MEDIUM" | tr '[:upper:]' '[:lower:]')

# The scan below reads its statements through here-strings. Older bash backs
# those with a temp file; where none can be written (a sandbox), the loops
# would read nothing and the command would pass unread.
if ! { : <<< x; } 2>/dev/null; then
  vibe_hook_decision ask "[careful] Cannot safety-check this command here (no writable temp folder for the scan). Approve only if you know what it does."
  exit 0
fi

# --- Statement scan ---
# The command is cut into statements at ; & | ( ) backtick and newline, and
# each statement into words (up to two layers of quotes stripped, nothing
# expanded). Every rm, git push, cd, find, rsync, shred and unlink is read with
# its own arguments, wherever it sits: after sudo, xargs, env, bash -c '...'
# or a trap. Recursive deletes of scratch (/tmp, /var/tmp, a variable assigned
# once from mktemp, a cd into scratch chained with &&), regenerable caches and
# build output pass; any other recursive delete asks, and a recursive delete of
# /, the home folder, a system folder or a personal data folder is denied.
_NL=$'\n'
_BT='`'
_NS="[^;&|${_NL}]*"
_RX_VAR='^[$][{]?([A-Za-z_][A-Za-z0-9_]*)(:[?][^}]*)?[}]?(/.*)?$'
_RX_HOME='(~|[$]HOME|[$][{]HOME[}])'
_RX_TMP='^(/private)?(/tmp|/var/tmp)/[^[:space:]]+$'
_RX_CACHE="^${_RX_HOME}/(\.cache|\.npm|\.bun/install/cache|\.cargo/registry|\.local/share/uv|Library/Caches)(/|\$)"
_RX_ARTIFACT="^([^[:space:];&|#(${_BT}\$]*/)?(node_modules|\.next|dist|__pycache__|\.cache|build|\.turbo|coverage|\.pytest_cache|\.mypy_cache|\.ruff_cache|\.tox|\.nox|htmlcov|\.eggs|\.venv|venv|[^/[:space:]]+\.egg-info)(/|/\*)?\$"
_RX_ROOT="^(/+|/+\*|${_RX_HOME}(/+|/+\*)?|/(usr|etc|var|home|opt|bin|sbin|lib|lib64|boot|root|srv|System|Users|Library|Applications|private|mnt/c|c)(/+|/+\*)?|${_RX_HOME}/(Documents|Desktop|Downloads|Library|Pictures|Movies|Music|\.ssh|\.config|\.aws|\.gnupg|\.kube)(/+|/+\*)?)\$"
# A device node under /dev, and a system folder a cd can lead a relative delete into.
_RX_DEV_NODE='^/dev/(sd|nvme|hd|vd|xvd|mmcblk|loop|disk|rdisk|md|dm-|nbd|sr|mapper/|sg[0-9]|zram[0-9]|ram[0-9]|mtd|ubi)'
_RX_SYSDIR='^/(etc|usr|boot|bin|sbin|lib|lib32|lib64|root|opt|var/(lib|log|db|spool)|System|Library|private/etc)/'
_CAREFUL_CWD="${PWD%/}"
# A symlink the command itself makes (ln -s) does not exist yet when this hook
# looks for links on a scratch path, so with one in the command no folder below
# the scratch root counts as link-free.
_MKLINK=0
_RX_MKLINK="(^|[[:space:];&|(/])ln[[:space:]]+(${_NS}[[:space:]])?(-[A-Za-z]*s[A-Za-z]*|--symbolic)([[:space:]]|\$)"
[[ $CMD_MEDIUM =~ $_RX_MKLINK ]] && _MKLINK=1
# The user's own temp folder ($TMPDIR, /var/folders/.../T on macOS) is scratch
# too, unless it is relative, holds glob or space characters, is a protected
# folder, or is home or a folder above home.
_TMPROOT="${TMPDIR:-}"
_TMPROOT="${_TMPROOT%/}"
case "$_TMPROOT" in /?*) ;; *) _TMPROOT="" ;; esac
case "$_TMPROOT" in *[[:space:]*?\[]*) _TMPROOT="" ;; esac
if [ -n "$_TMPROOT" ]; then
  [[ $_TMPROOT =~ $_RX_ROOT ]] && _TMPROOT=""
  case "${HOME%/}/" in "$_TMPROOT"/*) _TMPROOT="" ;; esac
fi

_TMPVARS=" "
_SCRATCH=0
_CD_DIR=""
_CD_SET=0
_HI_RM_ROOT=0
_RM_UNSAFE=0
_OUTSIDE=0
_PUSH_DENY=""
_PUSH_FORCE=0
_CLOUD=0
_S=""
_R=""
_RISK=""
_D=""

# Up to two layers of quotes, any mix: trap 'rm -rf "$T"' leaves $T.
_Q="[\"']"
_careful_strip() { _S="${1#$_Q}"; _S="${_S#$_Q}"; _S="${_S%$_Q}"; _S="${_S%$_Q}"; }

# The rest of a NAME=$(mktemp ...) assignment, from just after "mktemp", is the
# substitution alone: mktemp is its only command (no ; & | or backtick at its
# own level, nested $(...) in the template allowed), and the value ends at its
# closing ) -- and the closing quote when Q is 1. Anything after that
# ($(mktemp)/.., "$(mktemp) ~", $(mktemp || echo /tmp)) makes the value more
# than a new folder.
_careful_mktemp_only() {
  local s="$1" q="$2" i c depth=1
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      '(') depth=$((depth + 1)) ;;
      ')') depth=$((depth - 1))
           if [ "$depth" -eq 0 ]; then
             s="${s:i+1}"
             if [ "$q" -eq 1 ]; then case "$s" in '"'*) s="${s#?}" ;; *) return 1 ;; esac; fi
             case "$s" in ''|[[:space:]\;\&\|\)]*) return 0 ;; esac
             return 1
           fi ;;
      ';'|'&'|'|'|"$_BT"|"$_NL") [ "$depth" -gt 1 ] || return 1 ;;
    esac
  done
  return 1
}

# Variables assigned from mktemp (NAME=$(mktemp ...)), never read with a path
# after them before that assignment ("$NAME/x" there means /x), never assigned
# again after it, assigned before it only to empty (NAME=""), and never written
# any other way (for NAME in, read NAME, unset NAME, ${NAME:=...}): anything
# else is not known to hold scratch when the rm runs.
_careful_find_tmpvars() {
  local s="$CMD_MEDIUM" re='(^|[[:space:];&|(])([A-Za-z_][A-Za-z0-9_]*)="?[$][(][[:space:]]*mktemp([^[:alnum:]_]|$)'
  case "$s" in *mktemp*) ;; *) return 0 ;; esac
  local name m before after ra re0 ru rb rd q
  while [[ $s =~ $re ]]; do
    name="${BASH_REMATCH[2]}"; m="${BASH_REMATCH[0]}"
    s="${s#*"$m"}"
    before="${CMD_MEDIUM%%"$m"*}"; after="${CMD_MEDIUM#*"$m"}"
    case "$m" in *'="$('*) q=1 ;; *) q=0 ;; esac
    _careful_mktemp_only "${m##*mktemp}$after" "$q" || continue
    rd="[\$][{]${name}:?="
    [[ $CMD_MEDIUM =~ $rd ]] && continue
    ra="(^|[[:space:];&|(])${name}[+]?="
    re0="(^|[[:space:];&|(])${name}=(\"\"|'')?([[:space:];&|)]|\$)"
    ru="[\$][{]?${name}[}]?[\"']?/"
    rb="(^|[^\$A-Za-z0-9_{])${name}([^A-Za-z0-9_=+:]|\$)"
    [[ $after =~ $ra ]] && continue
    [[ $before =~ $ru ]] && continue
    while [[ $before =~ $re0 ]]; do before="${before/"${BASH_REMATCH[0]}"/ }"; done
    [[ $before =~ $ra ]] && continue
    [[ $CMD_MEDIUM =~ $rb ]] || _TMPVARS="$_TMPVARS$name "
  done
  return 0
}
# ${NAME/pat/rep} and other expansions whose brace does not close right after
# the name (or a :? guard): _RX_VAR would read them as $NAME followed by a path.
_RX_BRACE_OK='^[$][{][A-Za-z_][A-Za-z0-9_]*(:[?][^}]*)?[}]'
_careful_badbrace() { case "$1" in '${'*) [[ $1 =~ $_RX_BRACE_OK ]] || return 0 ;; esac; return 1; }
# "$T.suffix": a sibling file named after a mktemp result (never a path below it).
_RX_TMP_SIB='^[$][{]?([A-Za-z_][A-Za-z0-9_]*)[}]?[.][A-Za-z0-9_-]+$'
_careful_is_tmpvar() { case "$_TMPVARS" in *" $1 "*) return 0 ;; esac; return 1; }

# A $VAR-led word: _R is the word with VAR's value from an assignment in the
# same command, or the word unchanged with _RISK guarded (${VAR:?}) or
# unguarded (an unset VAR turns "$VAR/" into "/"). A value that is itself
# "$OTHER..." is followed up to three steps; _R stops at a mktemp variable, and
# an unresolvable step leaves _R as far as it got, with _RISK set.
_RX_VAR_LEAD='^[$]([A-Za-z_][A-Za-z0-9_]*)([^A-Za-z0-9_].*)?$|^[$][{]([A-Za-z_][A-Za-z0-9_]*)[}](.*)$'
_careful_resolve() {
  _R="$1"; _RISK=""
  [[ $1 =~ $_RX_VAR ]] || return 0
  local name="${BASH_REMATCH[1]}" guard="${BASH_REMATCH[2]}" rest="${BASH_REMATCH[3]}" i re again
  for i in 1 2 3; do
    re="(^|[[:space:];&|(])${name}=(\"(/tmp/|/var/tmp/)[^\"${_BT}(]*\"|(/tmp/|/var/tmp/)[^[:space:];&|()\"'${_BT}]*|\"[^\"\$]*\"|\"[\$][{]?[A-Za-z_][A-Za-z0-9_]*[}]?[^\"\$${_BT}(]*\"|\"[\$][{]VIBESTACK_HOME:-[\$]HOME/[.]vibestack[}]\"|'[^']*'|[^[:space:];&|\$()\"'${_BT}]+)([[:space:];&|)]|\$)"
    if ! [[ $CMD_MEDIUM =~ $re ]]; then
      if [ -n "$guard" ]; then _RISK=guarded; else _RISK=unguarded; fi
      return 0
    fi
    _careful_strip "${BASH_REMATCH[2]}"
    again="(^|[[:space:];&|(])${name}=.*[[:space:];&|(]${name}="
    if [[ $CMD_MEDIUM =~ $again ]]; then _RISK=unguarded; return 0; fi
    _R="$_S$rest"
    [[ $_R =~ $_RX_VAR_LEAD ]] || return 0
    name="${BASH_REMATCH[1]}${BASH_REMATCH[3]}"; rest="${BASH_REMATCH[2]}${BASH_REMATCH[4]}"; guard=""
    _careful_is_tmpvar "$name" && return 0
  done
  return 0
}

# _D with . and .. folded the way cd reads an absolute path (logically).
_careful_fold() {
  case "$_D" in /*) ;; *) return 0 ;; esac
  local out="" part rest="${_D#/}"
  while [ -n "$rest" ]; do
    part="${rest%%/*}"
    case "$rest" in */*) rest="${rest#*/}" ;; *) rest="" ;; esac
    case "$part" in
      ''|.) ;;
      ..) out="${out%/*}" ;;
      *) out="$out/$part" ;;
    esac
  done
  _D="${out:-/}"
}

_careful_join_dir() {
  # shellcheck disable=SC2088  # the literal ~ is what is matched
  case "$2" in
    *'$'*|*'`'*) _D="" ;;
    /*) _D="$2" ;;
    '~'|'~/'*) _D="${HOME:-}${2#\~}" ;;
    *) if [ -n "$1" ]; then _D="$1/$2"; else _D=""; fi ;;
  esac
  _careful_fold
}

# A path under /tmp or /var/tmp with no .. and no symlinked folder on the way
# down (/tmp/link/x with link -> /etc deletes inside /etc). The last component
# may be a link, which rm removes without following, unless a trailing slash
# makes rm follow it. A first component of only glob characters (/tmp/*) is
# the whole scratch root, not one job's scratch.
_careful_tmp_ok() {
  local p="$1" root rest cur seg
  case "/$p/" in */../*) return 1 ;; esac
  if [[ $p =~ $_RX_TMP ]]; then
    case "$p" in
      /private/var/tmp/*) root=/private/var/tmp ;;
      /private/tmp/*) root=/private/tmp ;;
      /var/tmp/*) root=/var/tmp ;;
      *) root=/tmp ;;
    esac
  elif [ -n "$_TMPROOT" ]; then
    case "$p" in *[[:space:]]*) return 1 ;; "$_TMPROOT"/?*) root="$_TMPROOT" ;; *) return 1 ;; esac
  else
    return 1
  fi
  rest="${p#"$root"/}"
  cur="$root"
  case "${rest%%/*}" in ''|*[!.*?]*) ;; *) return 1 ;; esac
  while :; do
    case "$rest" in
      */*) seg="${rest%%/*}"; rest="${rest#*/}" ;;
      *) break ;;
    esac
    [ -n "$seg" ] || continue
    cur="$cur/$seg"
    [ "$_MKLINK" -eq 0 ] || return 1
    [ -L "$cur" ] && return 1
  done
  return 0
}

# A recursive-delete target that is the filesystem root, the home folder, a
# top-level system folder or a personal data folder, written any way: ~, $HOME
# or the spelled-out home path.
_careful_is_root() {
  local t="$1" h="${HOME:-}"
  [[ $t =~ $_RX_ROOT ]] && return 0
  h="${h%/}"
  [ -n "$h" ] || return 1
  # shellcheck disable=SC2088  # spelled-out home rewritten to the ~ form _RX_ROOT reads
  case "$t" in
    "$h"|"$h"/|"$h"/'*') return 0 ;;
    "$h"/*) [[ "~/${t#"$h"/}" =~ $_RX_ROOT ]] && return 0 ;;
  esac
  return 1
}

# Scratch a recursive delete may remove without asking: /tmp and /var/tmp,
# a mktemp variable, regenerable caches, build artifacts, and relative paths
# after a cd into scratch. Anything with a .. component is never scratch.
_careful_rm_safe() {
  local t="$1" rest
  case "/$t/" in */../*) return 1 ;; esac
  _careful_badbrace "$t" && return 1
  [[ $t =~ $_RX_TMP_SIB ]] && _careful_is_tmpvar "${BASH_REMATCH[1]}" && return 0
  if [[ $t =~ $_RX_VAR ]]; then
    rest="${BASH_REMATCH[3]}"
    if _careful_is_tmpvar "${BASH_REMATCH[1]}"; then
      # An empty mktemp result turns "$T/" or "$T/*" into the filesystem root.
      case "$rest" in ''|/[A-Za-z0-9._-]*) return 0 ;; esac
      return 1
    fi
    _careful_resolve "$t"
    [ -z "$_RISK" ] || return 1
    t="$_R"
    case "/$t/" in */../*) return 1 ;; esac
    if [[ $t =~ $_RX_VAR ]] && _careful_is_tmpvar "${BASH_REMATCH[1]}"; then
      case "${BASH_REMATCH[3]}" in ''|/[A-Za-z0-9._-]*) return 0 ;; esac
      return 1
    fi
  fi
  _careful_tmp_ok "$t" && return 0
  [[ $t =~ $_RX_CACHE ]] && return 0
  case "$t" in '$'*|'~'*) ;; *) [[ $t =~ $_RX_ARTIFACT ]] && return 0 ;; esac
  if [ "$_SCRATCH" -eq 1 ]; then
    case "$t" in /*|'~'*|'$'*|-*|*'`'*|*'('*|*'*'*) ;; *) return 0 ;; esac
  fi
  return 1
}

# The pack's own state folder, and the per-repo .vibestack/tmp: a single file
# there is the pack's to delete. Only non-recursive deletes read these.
_RX_PACK_STATE='^([$][{]VIBESTACK_HOME:-([$]HOME|[$][{]HOME[}]|~)/[.]vibestack[}]|(~|[$]HOME|[$][{]HOME[}])/[.]vibestack)/[^[:space:]]+$'
_RX_PACK_TMP='^[^[:space:]]*/[.]vibestack/tmp/[^/[:space:]]+$'

# A delete target outside this session's folder: an absolute or ~ path that is
# not scratch or a cache, a path climbing out with .., a device node, a
# relative path after a cd into a system folder, or a word led by a variable
# that may be unset.
_careful_outside() {
  local t="$1"
  [ -n "$t" ] || return 1
  case "/$t/" in */../*) return 0 ;; esac
  [[ $t =~ $_RX_PACK_STATE ]] && return 1
  [[ $t =~ $_RX_DEV_NODE ]] && return 0
  _careful_badbrace "$t" && return 0
  case "$t" in /dev/*|/proc/*|/tmp|/tmp/|/var/tmp|/var/tmp/|/private/tmp|/private/tmp/) return 1 ;; esac
  [[ $t =~ $_RX_TMP_SIB ]] && _careful_is_tmpvar "${BASH_REMATCH[1]}" && return 1
  if [[ $t =~ $_RX_VAR ]]; then
    _careful_is_tmpvar "${BASH_REMATCH[1]}" && return 1
    _careful_resolve "$t"
    case "/$_R/" in */../*) return 0 ;; esac
    [[ $_R =~ $_RX_PACK_STATE || $_R =~ $_RX_PACK_TMP ]] && return 1
    [[ $_R =~ $_RX_VAR_LEAD ]] && _careful_is_tmpvar "${BASH_REMATCH[1]}${BASH_REMATCH[3]}" && return 1
    [ "$_RISK" = unguarded ] && return 0
    [ "$_RISK" = guarded ] && return 1
    t="$_R"
  fi
  _careful_tmp_ok "$t" && return 1
  [[ $t =~ $_RX_CACHE ]] && return 1
  # shellcheck disable=SC2088  # the literal ~ is what is matched
  case "$t" in
    '~'|'~/'*) t="${HOME:-}${t#\~}" ;;
    '~'*|'$'*) return 0 ;;
    /*) ;;
    *)
      [ -n "$_CD_DIR" ] || return 1
      t="$_CD_DIR/$t"
      [[ $t =~ $_RX_DEV_NODE ]] && return 0
      [[ $t =~ $_RX_SYSDIR ]] && return 0
      _careful_tmp_ok "$t" && return 1
      [[ $t =~ $_RX_CACHE ]] && return 1 ;;
  esac
  t="${t%/}"
  [ -n "$t" ] || return 0
  case "$t" in "$_CAREFUL_CWD"|"$_CAREFUL_CWD"/*) return 1 ;; esac
  return 0
}

# cd DIR SEP: where later relative paths land, and whether that is scratch.
# A cd into scratch only counts while the commands after it are chained with
# && or a pipe: after ; or || a failed cd leaves them in the session folder.
_careful_cd() {
  local t="$1" sep="$2" scr=0
  case "$t" in
    '') _D="${HOME:-}" ;;
    -*) _D="" ;;
    *)
      _careful_badbrace "$t" && t='$'
      if [[ $t =~ $_RX_VAR ]] && _careful_is_tmpvar "${BASH_REMATCH[1]}"; then
        scr=1; _D=""
      else
        if [[ $t =~ $_RX_VAR ]]; then
          _careful_resolve "$t"
          if [ -z "$_RISK" ]; then t="$_R"; else t='$'; fi
        fi
        if [ "$_SCRATCH" -eq 1 ]; then
          case "$t" in /*|'~'*|'$'*|*'`'*|*'*'*) ;; *) case "/$t/" in */../*) ;; *) scr=1 ;; esac ;; esac
        fi
        _careful_join_dir "${_CD_DIR:-$_CAREFUL_CWD}" "$t"
        if [ -n "$_D" ] && _careful_tmp_ok "${_D%/}/x"; then
          case "/$t/" in */../*) ;; *) scr=1 ;; esac
        fi
      fi ;;
  esac
  _CD_DIR="$_D"
  _CD_SET=1
  _SCRATCH=0
  [ "$scr" -eq 1 ] && [ "$sep" = '&&' ] && _SCRATCH=1
  return 0
}

# A raw word whose quotes do not balance (one ' or " outside the other kind).
_careful_closes_quote() {
  local w="$1" i c sq=0 dq=0
  for ((i = 0; i < ${#w}; i++)); do
    c="${w:i:1}"
    case "$c" in
      "'") [ "$dq" -eq 0 ] && sq=$((1 - sq)) ;;
      '"') [ "$sq" -eq 0 ] && dq=$((1 - dq)) ;;
    esac
  done
  [ "$sq" -eq 1 ] || [ "$dq" -eq 1 ]
}

# rm from word K of the statement: flags anywhere, every other word a target.
_careful_rm() {
  local k="$1" t q="" rec=0 nt=0 skip=0
  local tg=()
  # rm opening a quoted string (trap 'rm -rf "$T"' EXIT) ends where it closes.
  case "${RW[$k]}" in \'*) q="'" ;; \"*) q='"' ;; esac
  k=$((k + 1))
  while [ "$k" -lt "$n" ]; do
    t="${T[$k]}"; k=$((k + 1))
    if [ -n "$q" ]; then case "${RW[$((k - 1))]}" in *"$q") k=$n ;; esac; fi
    if [ "$skip" -eq 1 ]; then skip=0; continue; fi
    [ -n "$t" ] || continue
    case "$t" in
      --recursive) rec=1 ;;
      --*) ;;
      -*) case "${t#-}" in *[!a-zA-Z]*|'') ;; *[rR]*) rec=1 ;; esac ;;
      '>'|'>>'|'<'|[0-9]'>'|[0-9]'>>') skip=1 ;;
      [0-9]'>'*|[0-9]'<'*|'>'*|'<'*) ;;
      *) tg[$nt]="$t"; nt=$((nt + 1))
         # trap 'echo; rm -rf "$T"' EXIT: a word that closes an outer quote, and
         # only signal names after it, ends rm's arguments.
         if _careful_closes_quote "${RW[$((k - 1))]}"; then
           local j="$k" sig=1
           while [ "$j" -lt "$n" ]; do
             case "${RW[$j]}" in EXIT|INT|TERM|HUP|QUIT|ERR|RETURN|DEBUG|[0-9]|SIG[A-Z]*) ;; *) sig=0; break ;; esac
             j=$((j + 1))
           done
           [ "$sig" -eq 1 ] && k=$n
         fi ;;
    esac
  done
  # xargs rm -rf: the targets arrive on stdin, unseen.
  if [ "$rec" -eq 1 ] && [ "$nt" -eq 0 ]; then _RM_UNSAFE=1; fi
  k=0
  while [ "$k" -lt "$nt" ]; do
    t="${tg[$k]}"; k=$((k + 1))
    if [ "$rec" -eq 1 ]; then
      _careful_is_root "$t" && _HI_RM_ROOT=1
      _careful_rm_safe "$t" || _RM_UNSAFE=1
    elif _careful_outside "$t"; then
      _OUTSIDE=1
    fi
  done
  return 0
}

# find -delete / -exec rm, rsync --delete, shred and unlink: what they delete
# outside this session's folder. find -exec rm -r asks unless every start
# path is scratch.
_careful_del() {
  local tool="$1" k="$2" t last="" del=0 dry=0 act=0 rrec=0 stop=0 lead=1 nf=0 named=0 wide=0 ne=0
  local starts=() extra=()
  while [ "$k" -lt "$n" ]; do
    t="${T[$k]}"; k=$((k + 1))
    [ -n "$t" ] || continue
    case "$tool" in
      shred|unlink)
        case "$t" in -*) ;; *) _careful_outside "$t" && _OUTSIDE=1 ;; esac ;;
      rsync)
        case "$t" in
          --delete*|--remove-source-files) del=1 ;;
          -n|--dry-run) dry=1 ;;
          --*) ;;
          -*) case "${t#-}" in *[!a-zA-Z]*) ;; *n*) dry=1 ;; esac ;;
          [0-9]'>'*|'>'*|'<'*) ;;
          *) last="$t" ;;
        esac ;;
      find)
        if [ "$lead" -eq 1 ]; then
          case "$t" in
            -H|-L|-P|-O*) continue ;;
            -D) k=$((k + 1)); continue ;;
          esac
          lead=0
        fi
        case "$t" in
          -delete) act=1; stop=1 ;;
          -exec|-execdir|-ok|-okdir)
            stop=1
            if [ "$k" -lt "$n" ]; then
              case "${T[$k]}" in
                rm|*/rm|'\rm')
                  act=1
                  # rm's own words up to the + or ; that ends -exec: flags, the
                  # found path {} (or a path below it), and any other target,
                  # which rm deletes as written for every match.
                  for t in "${T[@]:$((k + 1))}"; do
                    case "$t" in
                      '+'|'\'|'\;'|';') break ;;
                      '') ;;
                      --recursive) rrec=1 ;;
                      --*) ;;
                      -*) case "${t#-}" in *[!a-zA-Z]*|'') ;; *[rR]*) rrec=1 ;; esac ;;
                      '{}'|'{}'/[A-Za-z0-9_]*) case "/$t/" in */../*) extra[$ne]="$t"; ne=$((ne + 1)) ;; esac ;;
                      *) extra[$ne]="$t"; ne=$((ne + 1)) ;;
                    esac
                  done ;;
              esac
            fi ;;
          # An alternative or a negation widens the match past the -name prefix.
          -o|-or|-not|'!'|',') stop=1; wide=1 ;;
          -name) stop=1; [[ ${T[$k]:-} =~ ^[A-Za-z0-9_][A-Za-z0-9._-]+ ]] && named=1 ;;
          -*|'('|'\('|')') stop=1 ;;
          *) if [ "$stop" -eq 0 ]; then starts[$nf]="$t"; nf=$((nf + 1)); fi ;;
        esac ;;
    esac
  done
  case "$tool" in
    rsync)
      if [ "$del" -eq 1 ] && [ "$dry" -eq 0 ] && [ -n "$last" ] && _careful_outside "$last"; then _OUTSIDE=1; fi ;;
    find)
      [ "$act" -eq 1 ] || return 0
      k=0
      while [ "$k" -lt "$ne" ]; do
        t="${extra[$k]}"; k=$((k + 1))
        if [ "$rrec" -eq 1 ]; then
          _careful_is_root "$t" && _HI_RM_ROOT=1
          _careful_rm_safe "$t" || _RM_UNSAFE=1
        elif _careful_outside "$t"; then
          _OUTSIDE=1
        fi
      done
      [ "$nf" -gt 0 ] || { starts[0]="."; nf=1; }
      k=0
      while [ "$k" -lt "$nf" ]; do
        t="${starts[$k]}"; k=$((k + 1))
        # The temp root itself, narrowed by -name to one tool's own prefix.
        if [ "$named" -eq 1 ] && [ "$wide" -eq 0 ]; then
          case "${t%/}" in
            /tmp|/var/tmp|/private/tmp|/private/var/tmp|'$TMPDIR'|'${TMPDIR}'|'${TMPDIR:-/tmp}') continue ;;
          esac
          [ -n "$_TMPROOT" ] && [ "${t%/}" = "$_TMPROOT" ] && continue
        fi
        _careful_outside "$t" && _OUTSIDE=1
        if [ "$rrec" -eq 1 ]; then
          _careful_is_root "$t" && _HI_RM_ROOT=1
          _careful_rm_safe "$t" || _RM_UNSAFE=1
        fi
      done ;;
  esac
  return 0
}

_careful_default_branch() {
  local b
  b=$(git -C "$1" symbolic-ref refs/remotes/origin/HEAD 2>/dev/null || true)
  b="${b#refs/remotes/origin/}"
  if [ -z "$b" ]; then
    if git -C "$1" show-ref --verify -q refs/remotes/origin/main 2>/dev/null; then b=main
    elif git -C "$1" show-ref --verify -q refs/remotes/origin/master 2>/dev/null; then b=master
    fi
  fi
  printf '%s' "$b"
}

# A forced push (not --force-with-lease alone) that lands on main, master or
# the default branch, named or as the current branch.
_careful_push_default() {
  local j=0 r hit="" def cur="" bare=0
  [ "$nr" -gt 0 ] || bare=1
  while [ "$j" -lt "$nr" ]; do
    r="${refs[$j]}"; j=$((j + 1))
    case "$r" in main|master) hit="$r"; break ;; HEAD) bare=1 ;; esac
  done
  if [ -z "$hit" ] && [ -n "$dir" ] && [ -d "$dir" ]; then
    def=$(_careful_default_branch "$dir")
    if [ "$all" -eq 1 ]; then
      for r in main master $def; do
        if git -C "$dir" show-ref --verify -q "refs/heads/$r" 2>/dev/null; then hit="$r"; break; fi
      done
    fi
    j=0
    while [ -z "$hit" ] && [ -n "$def" ] && [ "$j" -lt "$nr" ]; do
      r="${refs[$j]}"; j=$((j + 1))
      if [ "$r" = "$def" ]; then hit="$r"; break; fi
    done
    if [ -z "$hit" ] && [ "$bare" -eq 1 ]; then
      cur=$(git -C "$dir" branch --show-current 2>/dev/null || true)
      if [ -n "$cur" ] && { [ "$cur" = main ] || [ "$cur" = master ] || [ "$cur" = "$def" ]; }; then hit="$cur"; fi
    fi
  fi
  [ -z "$hit" ] || _PUSH_DENY="$hit"
  return 0
}

# git push read from its own arguments (a tail -f elsewhere on the line is not
# a force). --dry-run, -n or a short group holding n never asks, unless a later
# --no-dry-run (any unambiguous prefix) turns it back off.
_careful_push_scan() {
  local j=0 t c r force=0 lease=0 dry=0 np=0 nr=0 repo=0 all=0 val=0
  local refs=()
  while [ "$j" -lt "$na" ]; do
    t="${a[$j]}"; j=$((j + 1))
    if [ "$val" -eq 1 ]; then val=0; continue; fi
    case "$t" in
      --force-with-lease*|--force-if-includes) lease=1 ;;
      -f|--force) force=1 ;;
      --mirror) force=1; all=1 ;;
      --all|--branches) all=1 ;;
      -n|--dry-run) dry=1 ;;
      --no-d|--no-dr|--no-dry|--no-dry-|--no-dry-r|--no-dry-ru|--no-dry-run) dry=0 ;;
      --push-option|--repo|--receive-pack|--exec) val=1; [ "$t" = --repo ] && repo=1 ;;
      --repo=*) repo=1 ;;
      --*) ;;
      -*)
        c="${t#-}"
        case "$c" in
          *o*) case "${c%%o*}" in *f*) force=1 ;; esac; case "${c%%o*}" in *n*) dry=1 ;; esac
               [ "${c%%o*}o" != "$c" ] || val=1 ;;
          *[!a-zA-Z0-9]*) ;;
          *) case "$c" in *f*) force=1 ;; esac; case "$c" in *n*) dry=1 ;; esac ;;
        esac ;;
      [0-9]'>'*|'>'*|'<'*) ;;
      *)
        np=$((np + 1))
        case "$t" in '+'*) force=1 ;; esac
        # With --repo the first operand may be a refspec too: read it as one.
        if [ "$np" -gt 1 ] || [ "$repo" -eq 1 ]; then
          r="${t#+}"; r="${r##*:}"; r="${r#refs/heads/}"
          refs[$nr]="$r"; nr=$((nr + 1))
        fi ;;
    esac
  done
  [ "$dry" -eq 0 ] || return 0
  if [ "$force" -eq 1 ] && [ -z "$_PUSH_DENY" ]; then _careful_push_default; fi
  if [ "$force" -eq 1 ] || [ "$lease" -eq 1 ]; then _PUSH_FORCE=1; fi
  return 0
}

# git from word K: global options (-C dir, -c k=v, --git-dir ...) are read,
# then the subcommand. Only push is scanned here; the other git families below
# match the masked text.
_careful_git() {
  # After a cd to a folder the text cannot name, the repository is unknown:
  # only a push naming main or master is still denied.
  local k=$(($1 + 1)) t dir="$_CD_DIR" sub=""
  [ -n "$dir" ] || [ "$_CD_SET" -eq 1 ] || dir="$_CAREFUL_CWD"
  while [ "$k" -lt "$n" ]; do
    t="${T[$k]}"; k=$((k + 1))
    case "$t" in
      -C) _careful_join_dir "${dir:-}" "${T[$k]:-}"; dir="$_D"; k=$((k + 1)) ;;
      -c|--git-dir|--work-tree|--namespace|--config-env|--super-prefix) k=$((k + 1)) ;;
      -*) ;;
      *) sub="$t"; break ;;
    esac
  done
  [ "$sub" = push ] || return 0
  local a=() na=0
  while [ "$k" -lt "$n" ]; do a[$na]="${T[$k]}"; na=$((na + 1)); k=$((k + 1)); done
  _careful_push_scan
}

_RX_CLOUD="terraform[[:space:]]+(destroy|apply[[:space:]]+${_NS}-destroy)|pulumi[[:space:]]+destroy|(^|[[:space:];&|(])aws[[:space:]]+${_NS}(s3[[:space:]]+(rm[[:space:]]+${_NS}--recursive|rb)|s3[[:space:]]+sync[[:space:]]+${_NS}--delete|[a-z0-9-]*[[:space:]]+(delete|terminate|remove|deregister)-[a-z0-9-]+)|(gcloud|az|doctl)[[:space:]]+${_NS}[[:space:]](delete|destroy)([^[:alnum:]_]|\$)|(flyctl|fly)[[:space:]]+${_NS}(destroy|apps[[:space:]]+destroy)([^[:alnum:]_]|\$)|heroku[[:space:]]+(apps:destroy|pg:reset)|helm[[:space:]]+(uninstall|delete)[[:space:]]|gh[[:space:]]+(repo|release)[[:space:]]+delete([^[:alnum:]_]|\$)|docker[[:space:]]+volume[[:space:]]+(rm|prune)([^[:alnum:]_]|\$)|docker[[:space:]]+system[[:space:]]+prune[[:space:]]+${_NS}--volumes"
# AWS and IaC teardown the family above does not name: EKS clusters, CDK and
# SAM stacks, Serverless services, KMS key deletion, batch image deletes,
# recursive S3 moves and dropping RDS deletion protection.
_RX_CLOUD_OWN="(^|[[:space:];&|(/])(eksctl[[:space:]]+${_NS}delete[[:space:]]|cdk[[:space:]]+${_NS}destroy([^[:alnum:]_-]|\$)|sam[[:space:]]+delete([^[:alnum:]_-]|\$)|(serverless|sls)[[:space:]]+remove([^[:alnum:]_-]|\$))|(^|[[:space:];&|(])aws[[:space:]]+${_NS}(s3[[:space:]]+mv[[:space:]]+${_NS}--recursive|kms[[:space:]]+schedule-key-deletion|[a-z0-9-]+[[:space:]]+batch-delete-[a-z0-9-]+|--no-deletion-protection)"
# plan counts only as the terraform/tofu subcommand: a resource named plan is
# still deleted.
_RX_CLOUD_DRY='--dryrun|--dry-run|(^|[[:space:]])(terraform|tofu)([[:space:]]+-[^[:space:]]+)*[[:space:]]+plan([[:space:]]|$)'

_careful_find_tmpvars

_STMTS=$(printf '%s\n' "$CMD_MEDIUM" | LC_ALL=C awk '{
  s = $0; cur = ""; n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1); d = substr(s, i + 1, 1); p = substr(s, i - 1, 1)
    if (c == "&" && (p == ">" || d == ">")) { cur = cur c; continue }
    if (c == "|" && p == ">") { cur = cur c; continue }
    if ((c == "&" || c == "|") && d == c) { print c c "\t" cur; cur = ""; i++; continue }
    if (index(";&|()`", c) > 0) { print c "\t" cur; cur = ""; continue }
    cur = cur c
  }
  print "nl\t" cur
}' 2>/dev/null) || _STMTS=""
if [ -z "$_STMTS" ]; then
  _vibestack_log careful ask unscannable "$CMD"
  vibe_hook_decision ask "[careful] Could not split this command into statements to safety-check it. Approve only if you know what it does."
  exit 0
fi

set -f
while IFS=$'\t' read -r _SEP _ST; do
  # Word splitting with globbing off (set -f above) is the tokenizer.
  # shellcheck disable=SC2206
  RW=($_ST)
  n=${#RW[@]}
  T=()
  _i=0
  while [ "$_i" -lt "$n" ]; do _careful_strip "${RW[$_i]}"; T[$_i]="$_S"; _i=$((_i + 1)); done
  # The command word: past assignments and wrappers (sudo, env, xargs, ...)
  # with their options; timeout also takes its duration.
  _c=0
  while [ "$_c" -lt "$n" ]; do
    case "${T[$_c]}" in
      [A-Za-z_]*=*|sudo|doas|env|command|exec|nice|nohup|time|xargs|then|do|else|'!'|'{') ;;
      timeout) _c=$((_c + 1)) ;;
      -*)
        [ "$_c" -gt 0 ] || break
        # sudo -u USER, xargs -n 1, nice -n 5: the option's value is not the command.
        case "${T[$_c]}" in
          -u|-g|-C|-p|-D|-r|-t|-T|-U|-n|-I|-L|-P|-s|-E|-d) _c=$((_c + 1)) ;;
        esac ;;
      *) break ;;
    esac
    _c=$((_c + 1))
  done
  case "${T[$_c]:-}" in
    cd|pushd) _careful_cd "${T[$((_c + 1))]:-}" "$_SEP" ;;
    find|rsync|shred|unlink|*/find|*/rsync|*/shred|*/unlink) _careful_del "${T[$_c]##*/}" "$((_c + 1))" ;;
  esac
  # rm and git anywhere in the statement: bash -c 'rm -rf ~/', trap '...' EXIT.
  _i=0
  while [ "$_i" -lt "$n" ]; do
    _W="${T[$_i]}"
    case "$_W" in
      rm|*/rm|'\rm')
        _PREV=""
        [ "$_i" -eq 0 ] || _PREV="${T[$((_i - 1))]}"
        case "$_PREV" in -exec|-execdir|-ok|-okdir) ;; *)
          _NEXT="${T[$((_i + 1))]:-}"
          if [ "$_i" -eq "$_c" ] || [ "${RW[$_i]}" != "$_W" ] || [ "$_W" != rm ] || [ "${_NEXT#-}" != "$_NEXT" ]; then
            _careful_rm "$_i"
          fi ;;
        esac ;;
      git|*/git) _careful_git "$_i" ;;
      find|*/find) [ "$_i" -eq "$_c" ] || _careful_del find "$((_i + 1))" ;;
    esac
    _i=$((_i + 1))
  done
  # Cloud and cluster teardown, judged per statement: a dry run counts only
  # inside the same statement as the delete.
  if [ "$_CLOUD" -eq 0 ] && { [[ $_ST =~ $_RX_CLOUD ]] || [[ $_ST =~ $_RX_CLOUD_OWN ]]; } && ! [[ $_ST =~ $_RX_CLOUD_DRY ]]; then
    _CLOUD=1
  fi
  case "$_SEP" in '&&'|'|') ;; *) _SCRATCH=0 ;; esac
done <<< "$_STMTS"
set +f

# --- HIGH tier: hard deny (best-effort advisory hard-stop, NOT a policy boundary) ---
# In any command shape: a recursive delete of /, the home folder, a top-level
# system folder or a personal data folder; a forced push (not
# --force-with-lease) to main, master or the default branch; a raw write,
# format or wipe of a whole disk. This hook owns the deny tier for every host;
# Claude's permissions.deny prefix rules are a second, narrower layer.
_RX_DISK="(^|[[:space:];&|(])dd[[:space:]]+(${_NS}[[:space:]])?of=/dev/(sd|nvme|disk|rdisk|hd|vd|xvd|mmcblk)|(^|[[:space:];&|(])mkfs(\.[[:alnum:]_]+)?[[:space:]]+${_NS}/dev/(sd|nvme|disk|hd|vd|xvd|mmcblk)|>[[:space:]]*/dev/(sd|nvme|disk|hd|vd|xvd)[a-z0-9]*|diskutil[[:space:]]+(erase|zeroDisk|secureErase)"
# wipefs with -a in any spelling (-a, a short group holding a, --a, --al,
# --all), however its targets arrive: on the line, from xargs or from stdin.
_RX_WIPEFS="(^|[[:space:];&|(/'\"${_BT}\\])wipefs['\"]*([[:space:]]${_NS})?(-a|[[:space:]'\"]-[[:alnum:]]*a)"
if [[ $CMD_MEDIUM =~ $_RX_DISK ]] || [[ $CMD_MEDIUM =~ $_RX_WIPEFS ]]; then
  _vibestack_log careful deny high-disk "$CMD"
  _vibestack_analytics deny high_disk
  vibe_hook_decision deny "[careful][HIGH] Writing to, formatting or wiping a whole disk is blocked while /careful is active. If you truly mean it, end the /careful session first."
  exit 0
fi
if [ "$_HI_RM_ROOT" -eq 1 ]; then
  _vibestack_log careful deny high-rm-root "$CMD"
  _vibestack_analytics deny high_rm_root
  vibe_hook_decision deny "[careful][HIGH] Recursive delete of /, the home directory, or a top-level system or personal folder is blocked while /careful is active. If you truly mean it, end the /careful session first."
  exit 0
fi
if [ -n "$_PUSH_DENY" ]; then
  _vibestack_log careful deny high-force-push-default "$CMD"
  _vibestack_analytics deny high_force_push_default
  vibe_hook_decision deny "[careful][HIGH] Force-push to the default branch ($_PUSH_DENY) is blocked while /careful is active. Use --force-with-lease on a feature branch, or end the /careful session if you truly mean it."
  exit 0
fi

WARN=""

# --- PowerShell and cmd ---
# Scans the PowerShell tool's command (Claude Code's shell on Windows, which
# carries its text in the same tool_input.command field as Bash), and the part
# of any other command from a nested `powershell`/`pwsh`/`cmd` launcher onward
# (`pwsh -c "..."`, `cmd /c rd /s /q x`, Git Bash's `cmd //c`). A plain Bash
# command never reaches the table, so Bash keeps exactly its own families.
# Best-effort: PowerShell can assemble a command at runtime, so encoded and
# evaluated forms ask instead of being parsed.
_careful_tool_name() {
  # Only a payload that names the PowerShell tool pays for a second parse.
  case "$INPUT" in *'"PowerShell"'*) ;; *) return 0 ;; esac
  if command -v python3 >/dev/null 2>&1; then
    printf '%s' "$INPUT" | python3 -I -c 'import sys,json
d = json.loads(sys.stdin.read())
t = d.get("tool_name", "") if isinstance(d, dict) else ""
sys.stdout.write(t.strip() if isinstance(t, str) else "")' 2>/dev/null && return 0
  fi
  if command -v node >/dev/null 2>&1; then
    printf '%s' "$INPUT" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const t=(JSON.parse(s)||{}).tool_name;process.stdout.write(typeof t==="string"?t.trim():"")}catch(e){}})' 2>/dev/null
  fi
  return 0
}
_WIN_SCAN=""
[ "$(_careful_tool_name)" = "PowerShell" ] && _WIN_SCAN="$CMD_LOWER"
# A launcher run by quoted full path ("C:/Program Files/PowerShell/7/pwsh.exe")
# ends in its closing quote, not whitespace.
_WIN_LAUNCH_RE="(^|[^a-z0-9_.\$-])((powershell|pwsh|cmd)(\\.exe)?[\"']?([[:space:]].*)?)\$"
if [ -z "$_WIN_SCAN" ] && [[ $CMD_LOWER =~ $_WIN_LAUNCH_RE ]]; then
  _WIN_SCAN="${BASH_REMATCH[2]}"
fi
if [ -n "$_WIN_SCAN" ]; then
  # cmd escapes with ^ (r^d is rd) and PowerShell with a backtick
  # (Re`move-Item is Remove-Item); dropping both only joins characters.
  _WIN_SCAN="${_WIN_SCAN//^/}"
  _WIN_SCAN="${_WIN_SCAN//\`/}"
  # PowerShell takes an en dash, em dash or horizontal bar as a parameter
  # prefix (Remove-Item x –Recurse); fold them to the ASCII hyphen.
  _WIN_SCAN="${_WIN_SCAN//–/-}"
  _WIN_SCAN="${_WIN_SCAN//—/-}"
  _WIN_SCAN="${_WIN_SCAN//―/-}"
  _NL=$'\n'
  # Command position: start of text, a statement or pipeline separator, an
  # opening bracket or quote, or right after a shell launcher and its switches.
  # The same names elsewhere (ord, --del, /rd/) never match.
  _CP="(^|[;&|({}\"'${_NL}]|(powershell|pwsh|cmd)(\.exe)?([[:space:]]+(-|/+)[a-z]+([[:space:]:=]+[a-z0-9_.-]+)?)*)[[:space:]]*"
  _STMT="[^;|${_NL}]*"
  # One statement's arguments, where a quoted argument may hold ; or |
  # (Remove-Item 'C:\a;b' -Recurse is one statement, not two).
  _PS_STMT="([^;|'\"${_NL}]|'[^']*'|\"[^\"]*\")*"
  # A cmdlet may be module-qualified: Microsoft.PowerShell.Management\Remove-Item.
  _MOD="([a-z0-9_.]+\\\\)?"
  # A switch ends at anything that cannot continue its name: whitespace, the
  # :$true form, or the closing quote, brace, paren or ; of its statement.
  _SW_END="([^[:alnum:]_-]|$)"
  _CMD_STMT="[^;|&${_NL}]*"
  _WHY_DYNAMIC="/careful cannot see what encoded or evaluated PowerShell will run. Read it before approving."
  # Name, ERE, warning. Parameters match any prefix PowerShell accepts
  # (-r/-rec/-recurse, -fo/-forc/-force; -f alone is ambiguous with -Filter).
  _WIN_RULES=(
    ps_remove_item
    "${_CP}${_MOD}(remove-item|rm|ri|del|erase|rd|rmdir)[[:space:]](${_PS_STMT}[[:space:]])?-(r|re|rec|recu|recur|recurs|recurse|fo|for|forc|force)${_SW_END}"
    "Destructive: PowerShell Remove-Item (or rm/ri/del/erase/rd/rmdir) with -Recurse or -Force. This permanently removes files."
    ps_pipe_remove
    "${_CP}${_MOD}(gci|get-childitem|ls|dir)[[:space:]](${_PS_STMT}[[:space:]])?-(r|re|rec|recu|recur|recurs|recurse)([^[:alnum:]_|-]${_PS_STMT})?\\|[[:space:]]*((foreach-object|foreach|%)[[:space:]]*\\{[[:space:]]*)?${_MOD}(remove-item|rm|ri|del|erase|rd|rmdir)${_SW_END}"
    "Destructive: Get-ChildItem -Recurse piped into Remove-Item deletes every file it lists."
    ps_pipe_delete_method
    "${_CP}${_MOD}(gci|get-childitem|ls|dir)[[:space:]]${_PS_STMT}\\|[^;${_NL}]*\\\$(_|psitem)\\.delete[[:space:]]*\\("
    "Destructive: Get-ChildItem piped into a .Delete() call removes every item it lists."
    cmd_rd_s
    "${_CP}(rd|rmdir)[[:space:]]${_CMD_STMT}/s([[:space:]/]|$)"
    "Destructive: cmd rd/rmdir /s deletes a whole directory tree."
    cmd_del_s
    "${_CP}(del|erase)[[:space:]]${_CMD_STMT}/s([[:space:]/]|$)"
    "Destructive: cmd del/erase /s deletes matching files in every subdirectory."
    ps_format_volume
    "${_CP}(format-volume|clear-disk)([[:space:]]|$)"
    "Destructive: Format-Volume / Clear-Disk erases a whole volume or disk."
    ps_dotnet_delete
    '\[(system\.)?io\.(directory|file)\]::delete'
    "Destructive: [IO.Directory]::Delete / [IO.File]::Delete removes files without Remove-Item."
    ps_encoded_command
    "(^|[^a-z0-9_.\$-])(powershell|pwsh)(\\.exe)?[\"']?[[:space:]](${_STMT}[[:space:]])?-(e|ec|en|enc[a-z]*)([[:space:]:]|\$)"
    "PowerShell -EncodedCommand. ${_WHY_DYNAMIC}"
    ps_start_process_shell
    "${_CP}${_MOD}(start-process|saps|start)([[:space:]]${_STMT})?[[:space:]\"'\\\\/:=](cmd|powershell|pwsh|bash|sh|wsl)(\\.exe)?[\"']?([[:space:]]|$)"
    "Start-Process launching a shell (cmd, PowerShell, bash, sh, wsl). /careful cannot see what its -ArgumentList will run. Read it before approving."
    ps_scriptblock_create
    '\[(system\.management\.automation\.)?scriptblock\]::create'
    "PowerShell [scriptblock]::Create. ${_WHY_DYNAMIC}"
    ps_invoke_expression
    "${_CP}(invoke-expression|iex)([[:space:](]|$)"
    "PowerShell Invoke-Expression (iex). ${_WHY_DYNAMIC}"
    ps_call_operator
    '(^|[^&])&[[:space:]]*[$(]'
    "PowerShell call operator (&) on a variable or expression. ${_WHY_DYNAMIC}"
  )
  _WI=0
  while [ "$_WI" -lt "${#_WIN_RULES[@]}" ]; do
    _WRE="${_WIN_RULES[$((_WI + 1))]}"
    if [[ $_WIN_SCAN =~ $_WRE ]]; then
      WARN="${_WIN_RULES[$((_WI + 2))]}"
      break
    fi
    _WI=$((_WI + 3))
  done
fi

# Global options, each with an optional value in its own token (`--profile
# prod`, `-n prod`, `git -C repo`), may sit between a CLI and its subcommand.
# Prod commands usually carry them, so a rule that wants the subcommand right
# after the CLI misses exactly the commands it exists for.
_OPTS='([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*'
_GIT="git${_OPTS}[[:space:]]+"
# One argument of the same command: it may be quoted (a message can hold a `;`)
# but cannot cross a command separator.
_ARG="([^;&|[:space:]\"']|\"[^\"]*\"|'[^']*')+"
_END="([[:space:];&|]|\$)"

if [ -z "$WARN" ] && [ "$_RM_UNSAFE" -eq 1 ]; then
  WARN="Destructive: recursive delete (rm -r) of something other than scratch, caches or build output. This permanently removes files."
fi

# SQL DROP asks only when the command runs a SQL client or a database call;
# the words in a grep pattern, a note or a test file don't.
_RX_SQL_CLIENT="(^|[[:space:];&|(\"'/])(psql|mysql|mysqlsh|mariadb|sqlite3|pgcli|usql|wrangler[[:space:]]+d1[[:space:]]+execute|turso[[:space:]]+db[[:space:]]+shell|invoke-sqlcmd|clickhouse(-client)?|duckdb|sqlcmd|snowsql|bq[[:space:]]+query|cockroach[[:space:]]+sql|mongosh|cqlsh|supabase[[:space:]]+db|prisma[[:space:]]+db[[:space:]]+execute|rails[[:space:]]+(db|dbconsole)|manage\.py[[:space:]]+dbshell)([^[:alnum:]_/]|\$)|\.(execute(script|many)?|query|exec|raw)[[:space:]]*[(]|executeraw|\.sql[[:space:]]*[(]|(^|[^[:alnum:]_])(sqlalchemy|pymysql)([^[:alnum:]_]|\$)|(^|[^[:alnum:]_])psycopg|(^|[^[:alnum:]_])sqlite3\.connect"
_RX_DROP='drop[[:space:]]+(table|database)'
if [ -z "$WARN" ] && [[ $CMD_MEDIUM_LOWER =~ $_RX_DROP ]] && [[ $CMD_MEDIUM_LOWER =~ $_RX_SQL_CLIENT ]]; then
  WARN="Destructive: SQL DROP detected. This permanently deletes database objects."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM_LOWER" | grep -qE '(^|[^[:alnum:]_])truncate([^[:alnum:]_]|$)' 2>/dev/null; then
  WARN="Destructive: SQL TRUNCATE detected. This deletes all rows from a table."
fi

# Force is carried by -f/--force, a short group holding f (-fu), a leading +
# on the refspec (+main, +HEAD:refs/heads/main) or --force-with-lease, read
# from the push's own arguments by the statement scan; a dry run never asks.
if [ -z "$WARN" ] && [ "$_PUSH_FORCE" -eq 1 ]; then
  WARN="Destructive: git force-push rewrites remote history. Other contributors may lose work."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE "${_GIT}push([[:space:]]+${_ARG})*[[:space:]]+(--delete|-d|--mirror|:[^;&|[:space:]]+)${_END}" 2>/dev/null; then
  WARN="Destructive: git push --delete / --mirror / :ref deletes branches on the remote."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE "${_GIT}reset[[:space:]]+--hard" 2>/dev/null; then
  WARN="Destructive: git reset --hard discards all uncommitted changes."
fi

# A whole tree: `.`, `..`, `:/` (the repository root) or a directory written
# with its trailing slash, after any options or `--`. One named file stays
# quiet, and so does `restore --staged` alone, which only unstages.
_TREE='[[:space:]](\.|\.\.|\./|\.\./|:/|[^-[:space:]][^[:space:]]*/)([[:space:]]|$)'
_WIPES_TREE=0
if printf '%s' "$CMD_MEDIUM" | grep -qE "${_GIT}(checkout|restore)[[:space:]]+\\." 2>/dev/null; then
  _WIPES_TREE=1
else
  _COS=$(printf '%s' "$CMD_MEDIUM" | grep -oE "${_GIT}(checkout|restore)([[:space:]]+${_ARG})*" 2>/dev/null || true)
  while IFS= read -r _CO; do
    [ -n "$_CO" ] || continue
    # The targets follow the subcommand: `git -C . checkout f` names one file.
    printf '%s' "$_CO" | awk '{
        i = 2
        while (i <= NF && $i ~ /^-/) i += ($i ~ /^(-C|-c|--git-dir|--work-tree|--namespace|--config-env|--super-prefix)$/) ? 2 : 1
        out = ""; for (; i <= NF; i++) out = out " " $i
        print out " "
      }' | grep -qE "$_TREE" 2>/dev/null || continue
    case "$_CO" in
      *restore*)
        if printf '%s' "$_CO" | grep -qE '[[:space:]](--staged|-S)([[:space:]]|$)' 2>/dev/null \
          && ! printf '%s' "$_CO" | grep -qE '[[:space:]](--worktree|-W)([[:space:]]|$)' 2>/dev/null; then
          continue
        fi
        ;;
    esac
    _WIPES_TREE=1
  done <<< "$_COS"
fi
if [ -z "$WARN" ] && [ "$_WIPES_TREE" -eq 1 ]; then
  WARN="Destructive: discards all uncommitted changes in the working tree."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE "${_GIT}clean([[:space:]]+${_ARG})*[[:space:]]+(-[a-zA-Z]*f[a-zA-Z]*|--force)${_END}" 2>/dev/null; then
  WARN="Destructive: git clean -f deletes untracked files, which git cannot bring back."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE \
  -e "${_GIT}branch([[:space:]]+${_ARG})*[[:space:]]+-[a-zA-Z]*(D|d[a-zA-Z]*f|f[a-zA-Z]*d)[a-zA-Z]*${_END}" \
  -e "${_GIT}branch([[:space:]]+${_ARG})*[[:space:]]+(-d|--delete)([[:space:]]+${_ARG})*[[:space:]]+(-f|--force)${_END}" \
  -e "${_GIT}branch([[:space:]]+${_ARG})*[[:space:]]+(-f|--force)([[:space:]]+${_ARG})*[[:space:]]+(-d|--delete)${_END}" 2>/dev/null; then
  WARN="Destructive: git branch -D deletes a branch even when its commits are merged nowhere."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE "${_GIT}stash[[:space:]]+(drop|clear)${_END}" 2>/dev/null; then
  WARN="Destructive: git stash drop/clear discards stashed work."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE \
  -e "${_GIT}reflog[[:space:]]+(expire|delete)${_END}" \
  -e "${_GIT}update-ref([[:space:]]+${_ARG})*[[:space:]]+(-d|--delete)${_END}" 2>/dev/null; then
  WARN="Destructive: rewrites git's ref history (reflog expire/delete, update-ref -d); lost commits may not be recoverable."
fi

# History rewrites that remove the way back.
_RX_BFG='(^|[[:space:];&|(])(bfg|java[[:space:]]+-jar[[:space:]]+[^[:space:]]*bfg[^[:space:]]*\.jar)[[:space:]]'
if [ -z "$WARN" ] && { printf '%s' "$CMD_MEDIUM" | grep -qE "${_GIT}filter-(branch|repo)${_END}" 2>/dev/null || [[ $CMD_MEDIUM =~ $_RX_BFG ]]; }; then
  WARN="Destructive: rewrites git history (filter-branch, filter-repo, BFG), which removes the way back."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE "kubectl${_OPTS}[[:space:]]+delete" 2>/dev/null; then
  WARN="Destructive: kubectl delete removes Kubernetes resources. May impact production."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE 'docker[[:space:]]+(rm[[:space:]]+-f|system[[:space:]]+prune)' 2>/dev/null; then
  WARN="Destructive: Docker force-remove or prune. May delete running containers or cached images."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE '(terraform|tofu)([[:space:]]+-[^[:space:]]+)*[[:space:]]+destroy' 2>/dev/null; then
  WARN="Destructive: terraform destroy tears down every resource in the state."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE '(terraform|tofu)([[:space:]]+-[^[:space:]]+)*[[:space:]]+apply([[:space:]]+[^[:space:]]+)*[[:space:]]+--?auto-approve' 2>/dev/null; then
  WARN="Destructive: terraform apply -auto-approve changes infrastructure without showing the plan first."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE "aws${_OPTS}[[:space:]]+[a-z0-9-]+[[:space:]]+(delete-[a-z-]+|terminate-instances|deregister-[a-z-]+)" 2>/dev/null; then
  WARN="Destructive: AWS delete/terminate/deregister removes cloud resources. May impact production."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE "helm${_OPTS}[[:space:]]+(uninstall|delete)([[:space:]]|\$)" 2>/dev/null; then
  WARN="Destructive: helm uninstall removes a release and its Kubernetes resources."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE 'argocd[[:space:]]+app[[:space:]]+delete' 2>/dev/null; then
  WARN="Destructive: argocd app delete can cascade-delete the application's resources."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE 'sudo[[:space:]]+rm([[:space:]]|$)' 2>/dev/null; then
  WARN="Destructive: sudo rm deletes as root, past every file permission."
fi

if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE 'chmod[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*[0-7]?777' 2>/dev/null; then
  WARN="Destructive: chmod 777 makes files world-writable."
fi

# A permission rule cannot catch this: Claude Code splits on | before matching,
# so no single rule sees the download and the shell together.
# Joined onto one line first: `curl x |` + newline + `bash` is the same pipeline.
# Any later stage counts (`curl x | tee f | sh`), as do a wrapper (sudo -E, doas,
# env), a path-qualified shell (/bin/bash) and process substitution.
_FETCH='(^|[^[:alnum:]_])(curl|wget)([[:space:]]|$)'
_SHNAME='(/[^[:space:]|;&]*/)?(ba|z|da|k|fi)?sh'
_WRAP='((sudo|doas)([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]|][^[:space:]|]*)?)*[[:space:]]+(--[[:space:]]+)?|env[[:space:]]+)?'
if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | tr '\n' ' ' | grep -qE \
  -e "${_FETCH}.*\\|&?[[:space:]]*(\\([[:space:]]*)?${_WRAP}${_SHNAME}([^[:alnum:]_-]|\$)" \
  -e "(^|[^[:alnum:]_])${_SHNAME}[[:space:]]+(-c[[:space:]]+)?[\"']?(<\\(|\\\$\\()[[:space:]]*(curl|wget)([[:space:]]|\$)" 2>/dev/null; then
  WARN="Destructive: piping a download into a shell runs code nobody has read."
fi

# The bypass flag has to belong to the commit or push itself, not to a command
# chained after it. `-n` is --no-verify on commit only; on push it is --dry-run.
if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | grep -qE \
  -e "${_GIT}(commit|push)([[:space:]]+${_ARG})*[[:space:]]+--no-verify${_END}" \
  -e "${_GIT}commit([[:space:]]+${_ARG})*[[:space:]]+-[aeiopqsvz]*n[a-zA-Z]*${_END}" 2>/dev/null; then
  WARN="Destructive: --no-verify skips the git hooks. A bypassed hook hides the failure it exists to catch."
fi

# Pointing core.hooksPath elsewhere (or dropping it), or HUSKY=0, skips the
# hooks as surely as --no-verify, and so does the same key handed over through
# the environment (GIT_CONFIG_KEY_<n>, GIT_CONFIG_PARAMETERS). Config keys are
# case-insensitive. Reading the key (`git config --get core.hooksPath`, or
# with only a redirect after it) passes; a value of digits is still a value.
if [ -z "$WARN" ] && { printf '%s' "$CMD_MEDIUM_LOWER" | grep -qE \
    -e "git${_OPTS}[[:space:]]+(-c[[:space:]]*|--config-env[=[:space:]])[\"']?core\\.hookspath=" \
    -e "${_GIT}config([[:space:]]+${_ARG})*[[:space:]]+[\"']?core\\.hookspath[\"']?[[:space:]]+([^;&|<>[:space:]0-9]|[0-9]+([^0-9<>]|\$))" \
    -e "git_config_key_[0-9]+=[\"']?core\\.hookspath" \
    -e "git_config_parameters=[^[:space:]]*core\\.hookspath=" \
    -e "${_GIT}config([[:space:]]+${_ARG})*[[:space:]]+(--unset(-all)?|unset)([[:space:]]+${_ARG})*[[:space:]]+[\"']?core\\.hookspath" 2>/dev/null \
  || printf '%s' "$CMD_MEDIUM" | grep -qE "(^|[;&|({])[[:space:]]*(export[[:space:]]+|env([[:space:]]+-[^[:space:]]+)*[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*=[^;&|[:space:]]*[[:space:]]+)*HUSKY=[\"']?0[\"']?${_END}" 2>/dev/null; }; then
  WARN="Destructive: disabling git hooks (core.hooksPath, HUSKY=0) skips the checks they run, the same as --no-verify."
fi

# Judged per command: `npm publish --dry-run` uploads nothing, but a dry run
# chained ahead of a real publish must not excuse it.
if [ -z "$WARN" ] && printf '%s' "$CMD_MEDIUM" | tr ';&|' '\n\n\n' \
  | grep -E "(npm|pnpm)${_OPTS}([[:space:]]+recursive)?[[:space:]]+publish([[:space:]]|\$)|yarn[[:space:]]+(npm[[:space:]]+)?publish" 2>/dev/null \
  | grep -qvE -- '--dry-run' 2>/dev/null; then
  WARN="Destructive: package publish is public and cannot be cleanly taken back."
fi

# A worktree in scratch (git worktree remove --force "$WT", WT under a mktemp
# folder) is the session's own; one remove per command, force before the path.
_WT_RX="worktree[[:space:]]+remove[[:space:]]+(-f|--force)[[:space:]]+([^[:space:];&|)]+)"
_WT_SCRATCH=0
if [[ $CMD_MEDIUM =~ $_WT_RX ]]; then
  _careful_strip "${BASH_REMATCH[2]}"
  _wt_rest="${CMD_MEDIUM#*"${BASH_REMATCH[0]}"}"
  [[ ${CMD_MEDIUM%%"${BASH_REMATCH[0]}"*}$_wt_rest =~ worktree[[:space:]]+remove ]] || { _careful_rm_safe "$_S" && _WT_SCRATCH=1; }
fi
if [ -z "$WARN" ] && [ "$_WT_SCRATCH" -eq 0 ] && printf '%s' "$CMD_MEDIUM" | grep -qE "${_GIT}worktree[[:space:]]+remove([[:space:]]+${_ARG})*[[:space:]]+(-f|--force)${_END}" 2>/dev/null; then
  WARN="Destructive: git worktree remove --force deletes the worktree with its uncommitted and untracked files."
fi

# Databases, cloud and cluster resources.
_RX_DB="prisma[[:space:]]+migrate[[:space:]]+reset|prisma[[:space:]]+db[[:space:]]+push[[:space:]]+${_NS}--(force-reset|accept-data-loss)|alembic[[:space:]]+downgrade[[:space:]]+(base|-[0-9])|supabase[[:space:]]+db[[:space:]]+reset|(rails|rake)[[:space:]]+db:(drop|reset|purge|schema:load)|manage\.py[[:space:]]+flush|(^|[[:space:];&|(])dropdb[[:space:]]|redis-cli([[:space:]]${_NS})?[^[:alnum:]_]flush(all|db)([^[:alnum:]_]|\$)|(^|[^[:alnum:]_])dropdatabase[[:space:]]*[(]|(^|[^[:alnum:]_])drop[[:space:]]+schema([^[:alnum:]_]|\$)|(^|[^[:alnum:]_])delete[[:space:]]+from[[:space:]]+[[:alnum:]_.\"${_BT}]+[[:space:]]*(;|\"|'|\$)"
if [ -z "$WARN" ] && [[ $CMD_MEDIUM_LOWER =~ $_RX_DB ]]; then
  WARN="Destructive: resets, drops or empties a database."
fi

if [ -z "$WARN" ] && [ "$_CLOUD" -eq 1 ]; then
  WARN="Destructive: deletes cloud or cluster resources (terraform/pulumi/cdk destroy, aws/gcloud/az delete, s3 rm/rb/sync --delete, helm uninstall, docker volume rm)."
fi

# Deletes outside this session's folder (rm with any flags, find -delete,
# find -exec rm, rsync --delete, shred, unlink), or through a variable that
# may be unset.
if [ -z "$WARN" ] && [ "$_OUTSIDE" -eq 1 ]; then
  WARN="Destructive: deletes files outside this session's folder, or through a variable that may be empty."
fi

# --- Project patterns (additive only) ---
# One POSIX ERE per line; blank lines and `#` comments are ignored. Consulted
# only after every built-in family above, so a config file can ADD a warning but
# can never suppress a baseline one — a guard a project can silence is not a
# guard. An unusable regex is skipped rather than aborting: a typo in a config
# file must not take the whole hook down.
_match_pattern_file() {
  local _pf="$1" _line _lineno=0 _rc
  [ -f "$_pf" ] || return 1
  while IFS= read -r _line || [ -n "$_line" ]; do
    _lineno=$((_lineno + 1))
    case "$_line" in ''|'#'*) continue ;; esac
    # grep exits 2 on a regex it cannot compile. Say so on stderr, so a typo
    # is visible instead of a rule that silently never fires.
    _rc=0
    printf '' | grep -qE -- "$_line" 2>/dev/null || _rc=$?
    if [ "$_rc" -eq 2 ]; then
      printf '[careful] skipped unusable pattern in %s:%s: %s\n' "$_pf" "$_lineno" "$_line" >&2
      continue
    fi
    # `--` first: a project pattern may legitimately start with a dash (say
    # `--destroy`), and without the terminator grep reads it as an option,
    # exits 2, and the discarded stderr makes the guard silently skip it.
    if printf '%s' "$CMD_MEDIUM" | grep -qE -- "$_line" 2>/dev/null; then
      printf '%s' "$_line"
      return 0
    fi
  done < "$_pf"
  return 1
}

if [ -z "$WARN" ]; then
  _CFG_DIR="${VIBESTACK_HOME:-$HOME/.vibestack}"
  _PAT=$(_match_pattern_file "$_CFG_DIR/careful-patterns.txt") || _PAT=""
  # The per-project file needs a slug, and resolving one costs a git call on
  # every command — only pay it when project state actually exists.
  if [ -z "$_PAT" ] && [ -d "$_CFG_DIR/projects" ] && [ -x "$HOME/.vibestack/bin/vibe-slug" ]; then
    SLUG=""
    eval "$(VIBESTACK_SLUG_NO_MIGRATE=1 "$HOME/.vibestack/bin/vibe-slug" 2>/dev/null || true)" 2>/dev/null || SLUG=""
    if [ -n "${SLUG:-}" ]; then
      _PAT=$(_match_pattern_file "$_CFG_DIR/projects/$SLUG/careful-patterns.txt") || _PAT=""
    fi
  fi
  if [ -n "$_PAT" ]; then
    WARN="Destructive (project rule): this command matches the configured pattern /$_PAT/."
  fi
fi

if [ -n "$WARN" ]; then
  _vibestack_log careful ask "$WARN" "$CMD"
  _vibestack_analytics ask "$(printf '%s' "$WARN" | cut -d: -f1)"
  vibe_hook_decision ask "[careful] $WARN"
else
  _vibestack_log careful allow no-pattern-match "$CMD"
  echo '{}'
fi
