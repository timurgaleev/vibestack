#!/bin/bash
# Tests the claude/settings.json merge that install.sh performs.
#
# The merge program is a python heredoc inside install.sh rather than a function
# in lib/sync.sh, so this suite extracts it and runs the shipped bytes. Copying
# the logic here instead would test a copy that can silently drift from the one
# users actually run.
#
# What matters: the repo is authoritative for the keys it ships, and everything
# the machine added on its own survives. A regression either way is invisible
# until someone loses their own plugins or a repo change never arrives.
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/config-helpers.sh"

INSTALL="$HERE/../lib/config-install.sh"
SRC="$HERE/../config/claude/settings.json"
SB="$(make_sandbox)"
MERGE="$SB/merge.py"

# Extract the merge program: everything between the `merged=$(python3 ...` line
# and its PYEOF terminator.
START=$(grep -n 'merged=\$(python3' "$INSTALL" | head -1 | cut -d: -f1)
END=$(awk -v s="$START" 'NR>s && /^PYEOF$/{print NR; exit}' "$INSTALL")
if [[ -z "$START" || -z "$END" ]]; then
  _fail "S0: could not locate the settings merge block in install.sh"
  echo "----"; echo "PASS=$PASS FAIL=$FAIL"; exit 1
fi
sed -n "$((START+1)),$((END-1))p" "$INSTALL" > "$MERGE"
[[ -s "$MERGE" ]] && _pass "S0: merge program extracted from install.sh" \
                  || _fail "S0: extracted merge program is empty"

# A destination that looks like a real machine: its own marketplace, its own
# plugin, its own permission, its own theme, and a key the repo never ships.
cat > "$SB/dst.json" <<'JSON'
{
  "extraKnownMarketplaces": {
    "somebody-else": { "source": { "source": "github", "repo": "someone/their-pack" } }
  },
  "enabledPlugins": { "their-plugin@somebody-else": true },
  "permissions": {
    "allow": ["Bash(their-own-tool:*)"],
    "deny": ["Bash(their-own-danger:*)", "Bash(curl * | bash:*)", "Bash(curl * | sh:*)", "Bash(chown -R * /:*)", {"not": "a string"}],
    "defaultMode": "acceptEdits"
  },
  "theme": "dark",
  "model": "some-local-model",
  "skillOverrides": { "their-skill": "off" },
  "hooks": {
    "PreToolUse": [{ "matcher": "Bash", "hooks": [{ "type": "command", "command": "rtk hook" }] }],
    "PreCompact": [
      { "hooks": [{ "type": "command", "command": "my-own-precompact" }] },
      { "hooks": [{ "type": "command", "command": "bash ~/.vibestack/bin/vibe-compact-snapshot --old-flag" }] }
    ]
  }
}
JSON

python3 "$MERGE" "$SRC" "$SB/dst.json" > "$SB/out.json" 2>"$SB/err.txt"
if [[ $? -ne 0 || ! -s "$SB/out.json" ]]; then
  _fail "S1: merge failed — $(head -1 "$SB/err.txt")"
  echo "----"; echo "PASS=$PASS FAIL=$FAIL"; exit 1
fi
_pass "S1: merge ran and produced output"

check() { # check <jq-ish python expr> <name>
  if python3 -c "
import json,sys
d=json.load(open('$SB/out.json'))
sys.exit(0 if ($1) else 1)
" 2>/dev/null; then _pass "$2"; else _fail "$2"; fi
}

# Destination-owned state survives.
check "'somebody-else' in d['extraKnownMarketplaces']"            "S2: a machine's own marketplace survives"
check "'their-plugin@somebody-else' in d['enabledPlugins']"        "S3: a machine's own plugin survives"
check "'Bash(their-own-tool:*)' in d['permissions']['allow']"      "S4: a machine's own allow entry survives"
check "'Bash(their-own-danger:*)' in d['permissions']['deny']"     "S5: a machine's own deny entry survives"
check "not {'Bash(curl * | bash:*)', 'Bash(curl * | sh:*)', 'Bash(chown -R * /:*)'} & {r for r in d['permissions']['deny'] if isinstance(r, str)}" "S5b: deny rules the pack withdrew are dropped"
check "{'not': 'a string'} in d['permissions']['deny']" "S5c: a non-string deny entry survives the retirement filter"
check "{'Read(~/.ssh/id_*)', 'Read(~/.ssh/*.pem)', 'Read(~/.aws/credentials)', 'Read(~/.netrc)', 'Read(~/.config/gh/hosts.yml)', 'Read(~/.docker/config.json)'} <= {r for r in d['permissions']['deny'] if isinstance(r, str)} and 'Bash(their-own-danger:*)' in d['permissions']['deny']" \
                                                                   "S5d: secret-path read denies arrive next to the machine's own denies"
# Kept narrow on purpose: an Edit deny on ~/.ssh would block a user's own
# ssh-config edits, and a project .env deny breaks repos that template one.
check "not any(isinstance(r, str) and (r.startswith('Edit(') or '.env' in r) for r in json.load(open('$SRC'))['permissions']['deny'])" \
                                                                   "S5e: no Edit deny and no project .env deny is shipped"
check "d.get('model') == 'some-local-model'"                       "S6: a key the repo does not ship survives"

# Repo-shipped state arrives.
check "'caveman' in d['extraKnownMarketplaces'] and 'ponytail' in d['extraKnownMarketplaces']" \
                                                                   "S7: repo marketplaces are added"
check "d['enabledPlugins'].get('caveman@caveman') is True"         "S8: repo plugin arrives enabled"
check "d.get('tui') == 'fullscreen'"                               "S9: repo scalar arrives"
check "d.get('theme') == 'auto'"                                   "S10: repo wins on a scalar the machine also set"

# Guard the thing that makes shipping plugin state safe in the first place:
# every plugin the repo ships must still be there alongside the local one.
check "all(k in d['enabledPlugins'] for k in json.load(open('$SRC'))['enabledPlugins'])" \
                                                                   "S11: no repo plugin is dropped by the merge"

# deliberation is declared here but installed only with `install.sh -D`, so the
# declaration must arrive intact — plugin and marketplace together, or the
# plugin resolves to a marketplace the machine has never heard of.
check "d['enabledPlugins'].get('deliberation@antonbabenko') is True" \
                                                                   "S12: deliberation plugin arrives enabled"
check "d['extraKnownMarketplaces'].get('antonbabenko', {}).get('source', {}).get('repo') == 'antonbabenko/agent-plugins'" \
                                                                   "S13: deliberation marketplace arrives with its source"

# The harness reads `attribution` to decide whether it appends a co-author
# trailer or a PR footer itself; the deprecated boolean must not come back.
check "d.get('attribution') == {'commit': '', 'pr': '', 'sessionUrl': False}" \
                                                                   "S14: attribution setting arrives with empty commit/pr and no session URL"
check "'includeCoAuthoredBy' not in d"                             "S15: deprecated includeCoAuthoredBy is not shipped"

# Claude Code ships a built-in /ship and refuses to load a skill of that name
# while it is on, so the pack's /ship silently disappears. Turning off only the
# built-in (ship-local) keeps /steward and lets ours load.
check "d.get('skillOverrides', {}).get('ship-local') == 'off'"    "S15a: merged settings turn off the built-in /ship (ship-local)"
check "d.get('skillOverrides', {}).get('their-skill') == 'off'"   "S15b: a machine's own skillOverrides entry survives"

# hooks merge per event: a hook another tool registered survives next to ours.
check "d.get('hooks', {}).get('PreToolUse')"                       "S16: a machine's own PreToolUse hook survives"
check "any('vibe-compact-snapshot' in h.get('command', '') for e in d.get('hooks', {}).get('PreCompact', []) for h in e.get('hooks', []))" \
                                                                   "S17: repo PreCompact snapshot hook arrives"
# The same event the repo ships: the machine's own entry is kept, ours is
# appended, and a previous version of ours is replaced rather than left beside it.
check "any(h.get('command') == 'my-own-precompact' for e in d['hooks']['PreCompact'] for h in e.get('hooks', []))" \
                                                                   "S18: a machine's own PreCompact hook survives next to ours"
check "sum('vibe-compact-snapshot' in h.get('command', '') for e in d['hooks']['PreCompact'] for h in e.get('hooks', [])) == 1" \
                                                                   "S19: a previous version of our PreCompact hook is replaced, not duplicated"
check "any('vibe-compact-reanchor' in h.get('command', '') for e in d.get('hooks', {}).get('SessionStart', []) if e.get('matcher') == 'compact' for h in e.get('hooks', []))" \
                                                                   "S19a: repo SessionStart compact re-anchor hook arrives"
# git's credential store holds plaintext tokens, the same class of file as
# ~/.netrc, which the deny list already names.
check "'Read(~/.git-credentials)' in d['permissions']['deny']"   "S19b: the deny list covers ~/.git-credentials"

# Re-running the merge on its own output changes nothing.
python3 "$MERGE" "$SRC" "$SB/out.json" > "$SB/out2.json" 2>/dev/null
if cmp -s "$SB/out.json" "$SB/out2.json"; then _pass "S20: the merge is idempotent"
else _fail "S20: a second merge changed the result"; fi

# --- Cursor cli-config.json --------------------------------------------------
# The file also holds the user's Cursor login and model choice, so the merge
# touches only the keys the pack ships, and permissions are a union: an entry
# the user added survives a sync, and an entry the pack withdrew is dropped.
CSRC="$HERE/../config/cursor/cli-config.json"
CMERGE="$SB/cursor-merge.py"
CSTART=$(grep -n 'merged=\$(python3 .*CURSOR_CLI_CONFIG_SRC' "$INSTALL" | head -1 | cut -d: -f1)
CEND=$(awk -v s="$CSTART" 'NR>s && /^PYEOF$/{print NR; exit}' "$INSTALL")
if [[ -z "$CSTART" || -z "$CEND" ]]; then
  _fail "C0: could not locate the cursor cli-config merge block"
else
  sed -n "$((CSTART+1)),$((CEND-1))p" "$INSTALL" > "$CMERGE"
  # A machine that synced an earlier pack: the old Bash(...) tokens are still
  # there, next to the user's own rules and personal keys.
  cat > "$SB/cdst.json" <<'JSON'
{
  "version": 1,
  "permissions": {
    "allow": ["Bash(*)", "WebFetch", "WebSearch", "Shell(my-own-tool)"],
    "deny": ["Bash(shutdown:*)", "Bash(chown -R * /:*)", "Bash(rm -rf /)", "Read(my-own-secret/**)"]
  },
  "authInfo": {"email": "someone@example.com"},
  "model": "their-model"
}
JSON
  if python3 "$CMERGE" "$CSRC" "$SB/cdst.json" > "$SB/cout.json" 2>"$SB/cerr.txt" && [[ -s "$SB/cout.json" ]]; then
    ccheck() {
      if python3 -c "
import json,sys
d=json.load(open('$SB/cout.json'))
s=json.load(open('$CSRC'))
sys.exit(0 if ($1) else 1)
" 2>/dev/null; then _pass "$2"; else _fail "$2"; fi
    }
    ccheck "'Shell(my-own-tool)' in d['permissions']['allow']"       "C1: a user's own Cursor allow entry survives a sync"
    ccheck "'Read(my-own-secret/**)' in d['permissions']['deny']"    "C2: a user's own Cursor deny entry survives a sync"
    ccheck "set(s['permissions']['deny']) <= set(d['permissions']['deny']) and set(s['permissions']['allow']) <= set(d['permissions']['allow'])" \
                                                                     "C3: every shipped Cursor rule arrives"
    ccheck "not any(r.startswith('Bash(') for k in ('allow', 'deny') for r in d['permissions'][k]) and not {'WebFetch', 'WebSearch'} & set(d['permissions']['allow'])" \
                                                                     "C4: the withdrawn Bash(...) and bare web tokens are dropped"
    ccheck "d.get('authInfo') == {'email': 'someone@example.com'} and d.get('model') == 'their-model'" \
                                                                     "C5: the user's login and model are untouched"
    python3 "$CMERGE" "$CSRC" "$SB/cout.json" > "$SB/cout2.json" 2>/dev/null
    cmp -s "$SB/cout.json" "$SB/cout2.json" && _pass "C6: the Cursor merge is idempotent" \
                                            || _fail "C6: a second Cursor merge changed the result"
  else
    _fail "C0: cursor merge failed — $(head -1 "$SB/cerr.txt")"
  fi
fi

echo "----"
echo "PASS=$PASS FAIL=$FAIL"
[[ "$FAIL" -eq 0 ]]
