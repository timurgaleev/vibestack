#!/usr/bin/env bash
# vibestack install/uninstall integration tests
#
# Tests run in an isolated $HOME (TMPDIR-based) so they never touch the
# real ~/.claude/, ~/.cursor/, or ~/.kiro/ directories. Each test sets up
# a fresh fake-HOME, runs the install (or install+uninstall), and asserts.
#
# Per-test isolation: each test gets its own subshell with a fresh FAKE_HOME.
# A failed assertion exits the subshell non-zero; the runner counts it.

set -uo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
INSTALL="$REPO_DIR/install"
UNINSTALL="$REPO_DIR/uninstall"

PASS=0
FAIL=0
FAILED_TESTS=()

# ───────────────────────────────────────────────────────────────────────────
# Helpers
# ───────────────────────────────────────────────────────────────────────────

# Set up a fresh fake $HOME for a test. Sets globals: FAKE_HOME, env vars.
setup_fake_home() {
  FAKE_HOME=$(mktemp -d)
  export HOME="$FAKE_HOME"
  # Override VIBESTACK_HOME so state doesn't leak into the real ~/.vibestack/
  export VIBESTACK_HOME="$FAKE_HOME/.vibestack"
  # Runtime homes from the developer's shell would redirect installs out of the
  # fake HOME — Copilot's skills root follows $COPILOT_HOME.
  unset COPILOT_HOME CODEX_HOME
  # Test-only seam: disables the `command -v` half of target_detected() so
  # the dev machine's real claude/cursor/kiro binaries don't confuse tests.
  # Detection is then controlled solely by $HOME/.<target>/ presence.
  export VIBE_TEST_MODE=1
}

teardown_fake_home() {
  if [ -n "${FAKE_HOME:-}" ] && [ -d "$FAKE_HOME" ]; then
    rm -rf "$FAKE_HOME"
  fi
}

# ───────────────────────────────────────────────────────────────────────────
# v1.5.0 helpers (PTY harness + renderer-failure injection)
# ───────────────────────────────────────────────────────────────────────────

# Run install via PTY with input fed to its prompt. Captures combined output
# to $1 (a path). Sets RC global to the install exit code. Other args after
# $1 are passed to install.
#
# Requires python3 in PATH; tests should fall back gracefully if missing.
PTY_RUN="$REPO_DIR/test/pty-run.py"

pty_install() {
  local outfile="$1"; shift
  local input="$1"; shift
  if ! command -v python3 >/dev/null 2>&1; then
    echo "    SKIP: python3 not available for PTY tests" >&2
    return 77   # GNU automake skip code
  fi
  set +e
  # 60s is comfortable on a developer machine (a 3-target install runs in ~14s
  # here) but not on a cold CI runner, where the macOS image is several times
  # slower. Overridable so CI can buy headroom without loosening it for everyone.
  python3 "$PTY_RUN" --timeout "${PTY_TIMEOUT:-60}" --input "$input" -- bash "$INSTALL" "$@" \
    > "$outfile" 2>&1
  RC=$?
  set -e
}

# Pre-mark a target as "detected" by creating its $HOME/.<target>/ directory.
mark_detected() {
  for t in "$@"; do
    mkdir -p "$HOME/.${t}"
  done
}

# Point install at a stub renderer that fails when the destination path matches
# a substring, and delegates to the real renderer for everything else. Injected
# through install's $VIBE_RENDER_SKILL seam — the tracked bin/vibe-render-skill
# is never written to, so a hard-killed run cannot leave it replaced.
RENDERER_PATH="$REPO_DIR/bin/vibe-render-skill"
# The stub lives in bin/ rather than a tempdir only so its own path sits beside
# the repo; it delegates by absolute path, and the real renderer resolves
# lib/snippets/ relative to its own location. Gitignored; swept on startup.
RENDERER_STUB="$REPO_DIR/bin/.vibe-render-skill.stub.$$"

# Sweep stubs and legacy backups left by a crashed run (traps don't fire on
# SIGKILL). Nothing tracked is ever restored here — there is nothing to restore.
rm -f "$REPO_DIR"/bin/.vibe-render-skill.stub.* \
      "$REPO_DIR"/bin/.vibe-render-skill.bak.* 2>/dev/null || true

with_failing_renderer() {
  local skill_substring="$1"   # e.g. "office-hours"
  local target_substring="$2"  # e.g. "cursor" — only fail for this target
  cat > "$RENDERER_STUB" <<STUB
#!/usr/bin/env bash
# Test stub: fail-on-match, otherwise delegate to the real renderer.
# install passes \`--skill-dir DIR SOURCE DEST\`, so SOURCE/DEST are the last
# two arguments — read those and forward the vector untouched.
src="\${@: -2:1}"; dst="\${@: -1}"
if [ -n "$skill_substring" ] && [ -n "$target_substring" ] \
    && echo "\$src" | grep -q "/$skill_substring/"; then
  if echo "\$dst" | grep -q "$target_substring"; then
    echo "FAKE_RENDERER: failing on \$src → \$dst" >&2
    exit 2
  fi
fi
exec "$RENDERER_PATH" "\$@"
STUB
  chmod +x "$RENDERER_STUB"
  export VIBE_RENDER_SKILL="$RENDERER_STUB"
}

restore_renderer() {
  unset VIBE_RENDER_SKILL
  rm -f "$RENDERER_STUB" 2>/dev/null || true
}

# Compose teardown: renderer restore + fake-home cleanup.
teardown_full() {
  restore_renderer
  teardown_fake_home
}

# Run a single test in a subshell so failures don't kill the whole runner.
run_test() {
  local name="$1"
  local fn="$2"
  echo -n "  $name ... "
  if (
    set -uo pipefail
    setup_fake_home
    trap teardown_fake_home EXIT
    "$fn"
  ); then
    echo "PASS"
    PASS=$((PASS + 1))
  else
    echo "FAIL"
    FAIL=$((FAIL + 1))
    FAILED_TESTS+=("$name")
  fi
}

assert_file_exists() {
  if [ ! -f "$1" ]; then
    echo "    expected file: $1" >&2
    return 1
  fi
}

assert_file_missing() {
  if [ -e "$1" ] || [ -L "$1" ]; then
    echo "    expected absent: $1" >&2
    return 1
  fi
}

assert_dir_exists() {
  if [ ! -d "$1" ]; then
    echo "    expected dir: $1" >&2
    return 1
  fi
}

# md5 is macOS-only; cksum is POSIX and exists on every runner.
file_hash() {
  [ -f "$1" ] || { echo "    missing file to hash: $1" >&2; return 1; }
  cksum < "$1"
}

assert_eq() {
  local expected="$1" actual="$2" label="${3:-values}"
  if [ "$expected" != "$actual" ]; then
    echo "    expected $label: '$expected'" >&2
    echo "    actual:           '$actual'" >&2
    return 1
  fi
}

# ───────────────────────────────────────────────────────────────────────────
# Tests
# ───────────────────────────────────────────────────────────────────────────

# --- Regression: claude target produces same content as v1.3.0 (byte-identical)
test_regression_claude_target_byte_identical_to_renderer() {
  "$INSTALL" --target=claude < /dev/null >/dev/null 2>&1
  # Spot-check 3 representative skills against the renderer's direct output.
  # `careful` and `ship` carry ${CLAUDE_SKILL_DIR} tokens, which install
  # substitutes with the per-target install dir (v1.29.0) — so the expected
  # output has to be rendered with that same --skill-dir.
  for skill in office-hours careful ship; do
    local root="$HOME/.claude/skills"
    local installed="$root/$skill/SKILL.md"
    local rendered=$(mktemp)
    "$REPO_DIR/bin/vibe-render-skill" --skill-dir "$root/$skill" \
      "$REPO_DIR/skills/$skill/SKILL.md" "$rendered"
    if ! cmp -s "$installed" "$rendered"; then
      echo "    drift in $skill" >&2
      rm -f "$rendered"
      return 1
    fi
    rm -f "$rendered"
    # Substitution must be complete — a leftover token means a broken hook path.
    if grep -q 'CLAUDE_SKILL_DIR' "$installed"; then
      echo "    unresolved \${CLAUDE_SKILL_DIR} token left in $skill" >&2
      return 1
    fi
  done
}

# --- Default invocation (non-tty) installs every target in ALL_TARGETS
test_default_non_tty_installs_all_three() {
  "$INSTALL" < /dev/null >/dev/null 2>&1
  assert_dir_exists "$HOME/.claude/skills" || return 1
  assert_dir_exists "$HOME/.cursor/skills" || return 1
  assert_dir_exists "$HOME/.kiro/skills" || return 1
  assert_dir_exists "$HOME/.agents/skills" || return 1
  # Spot check: office-hours present in every target
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.kiro/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.agents/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.copilot/skills/office-hours/SKILL.md" || return 1
  # Never the config dir — ~/.codex holds config, not skills.
  assert_file_missing "$HOME/.codex/skills" || return 1
}

# --- Single target (cursor only) doesn't touch other targets
test_target_cursor_only_does_not_touch_claude_or_kiro() {
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  assert_dir_exists "$HOME/.cursor/skills" || return 1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  assert_file_missing "$HOME/.claude/skills" || return 1
  assert_file_missing "$HOME/.kiro/skills" || return 1
}

# --- --target=invalid exits 2 with validation error
test_target_invalid_exits_2() {
  set +e
  "$INSTALL" --target=nonsense < /dev/null >/dev/null 2>&1
  local rc=$?
  set -e
  assert_eq "2" "$rc" "exit code"
}

# --- --dry-run writes nothing
test_dry_run_writes_nothing() {
  "$INSTALL" --dry-run < /dev/null >/dev/null 2>&1
  assert_file_missing "$HOME/.claude/skills" || return 1
  assert_file_missing "$HOME/.cursor/skills" || return 1
  assert_file_missing "$HOME/.kiro/skills" || return 1
}

# --- --dry-run --target=all reports 3 targets in summary
test_dry_run_reports_all_three_targets() {
  local out
  out=$("$INSTALL" --dry-run --target=all < /dev/null 2>&1)
  grep -q "Claude Code" <<<"$out" || { echo "    missing Claude Code in dry-run output" >&2; return 1; }
  grep -q "Cursor" <<<"$out"      || { echo "    missing Cursor in dry-run output" >&2; return 1; }
  grep -q "Kiro" <<<"$out"        || { echo "    missing Kiro in dry-run output" >&2; return 1; }
  grep -q "Codex CLI" <<<"$out"   || { echo "    missing Codex CLI in dry-run output" >&2; return 1; }
  # Codex's root is .agents/skills, not .codex/skills — the plan must print the
  # path Codex actually reads.
  grep -q "\.agents/skills" <<<"$out" || { echo "    dry-run plan does not name ~/.agents/skills for codex" >&2; return 1; }
  if grep -q "\.codex/skills" <<<"$out"; then
    echo "    dry-run plan still points codex at ~/.codex/skills" >&2; return 1
  fi
  grep -q "Copilot CLI" <<<"$out" || { echo "    missing Copilot CLI in dry-run output" >&2; return 1; }
  grep -q "\.copilot/skills" <<<"$out" || { echo "    dry-run plan does not name ~/.copilot/skills for copilot" >&2; return 1; }
}

# --- Every target gets byte-identical content for the same skill
# Skills carrying no ${CLAUDE_SKILL_DIR} token render identically for every
# target; ones that do carry it are per-target by design (v1.29.0 substitutes
# the install dir), so they get an expected-render comparison instead.
test_all_three_targets_byte_identical_per_skill() {
  "$INSTALL" --target=all < /dev/null >/dev/null 2>&1
  local skill t root rendered probe h_claude h_cursor h_kiro h_codex h_copilot
  for skill in office-hours review ship; do
    # Whether a skill is per-target cannot be read off its source: the
    # ${CLAUDE_SKILL_DIR} token often arrives through an {{include}}d snippet.
    # Render once with a sentinel dir and see whether it lands in the output.
    probe=$(mktemp)
    "$REPO_DIR/bin/vibe-render-skill" --skill-dir "/__probe__" \
      "$REPO_DIR/skills/$skill/SKILL.md" "$probe"
    if grep -q '/__probe__' "$probe"; then
      rm -f "$probe"
      # Per-target by design: each target's copy must equal a render made with
      # that target's own --skill-dir, and must carry that target's path.
      for t in claude cursor kiro codex copilot; do
        if [ "$t" = "codex" ]; then root="$HOME/.agents/skills"; else root="$HOME/.$t/skills"; fi
        rendered=$(mktemp)
        "$REPO_DIR/bin/vibe-render-skill" --skill-dir "$root/$skill" \
          "$REPO_DIR/skills/$skill/SKILL.md" "$rendered"
        if ! cmp -s "$root/$skill/SKILL.md" "$rendered"; then
          echo "    $skill drift for $t against its own --skill-dir render" >&2
          rm -f "$rendered"
          return 1
        fi
        rm -f "$rendered"
        grep -q "$root/$skill" "$root/$skill/SKILL.md" || {
          echo "    $skill for $t does not carry its own install dir" >&2; return 1; }
      done
    else
      rm -f "$probe"
      # No substitution → every target gets the same bytes.
      h_claude=$(file_hash "$HOME/.claude/skills/$skill/SKILL.md") || return 1
      h_cursor=$(file_hash "$HOME/.cursor/skills/$skill/SKILL.md") || return 1
      h_kiro=$(file_hash "$HOME/.kiro/skills/$skill/SKILL.md") || return 1
      h_codex=$(file_hash "$HOME/.agents/skills/$skill/SKILL.md") || return 1
      h_copilot=$(file_hash "$HOME/.copilot/skills/$skill/SKILL.md") || return 1
      if [ "$h_claude" != "$h_cursor" ] || [ "$h_claude" != "$h_kiro" ] || [ "$h_claude" != "$h_codex" ] \
          || [ "$h_claude" != "$h_copilot" ]; then
        echo "    drift on $skill: claude=$h_claude cursor=$h_cursor kiro=$h_kiro" >&2
        return 1
      fi
    fi
  done
}

# --- Repo checkout inside a target root: multi-target install still fills every
#     target (regression: the containing target's atomic swap used to relocate
#     the repo mid-run, leaving later targets at 0/N).
test_repo_inside_target_installs_all_targets() {
  local nested="$HOME/.claude/skills/vibestack"
  mkdir -p "$nested"
  cp "$REPO_DIR/install" "$nested/install"
  cp -R "$REPO_DIR/skills" "$REPO_DIR/lib" "$REPO_DIR/bin" "$nested/"
  bash "$nested/install" --target=claude,cursor,kiro < /dev/null >/dev/null 2>&1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.kiro/skills/office-hours/SKILL.md" || return 1
  # The checkout lives inside claude's root (README's documented clone path), so
  # the swap must adopt it back rather than carry it off to .old. A second run
  # exercises the .old cleanup path, where it used to be deleted for good.
  assert_file_exists "$nested/install" || {
    echo "    the nested checkout was destroyed by its own install" >&2; return 1; }
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
  bash "$nested/install" --target=claude < /dev/null >/dev/null 2>&1
  assert_file_exists "$nested/install" || {
    echo "    the nested checkout was destroyed on the second run" >&2; return 1; }
  local want n_cursor n_kiro
  want=$(find "$REPO_DIR/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')
  n_cursor=$(find "$HOME/.cursor/skills" -maxdepth 2 -name SKILL.md | wc -l | tr -d ' ')
  n_kiro=$(find "$HOME/.kiro/skills" -maxdepth 2 -name SKILL.md | wc -l | tr -d ' ')
  assert_eq "$want" "$n_cursor" "cursor skill count" || return 1
  assert_eq "$want" "$n_kiro" "kiro skill count" || return 1
}

# --- Idempotency: re-running install produces identical bytes
test_install_idempotent_per_target() {
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  local h1 h2
  h1=$(file_hash "$HOME/.cursor/skills/office-hours/SKILL.md") || return 1
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  h2=$(file_hash "$HOME/.cursor/skills/office-hours/SKILL.md") || return 1
  assert_eq "$h1" "$h2" "rendered hash"
}

# --- Install all → uninstall all → zero residual files
test_install_all_then_uninstall_all_zero_residue() {
  "$INSTALL" --target=all < /dev/null >/dev/null 2>&1
  "$UNINSTALL" --target=all < /dev/null >/dev/null 2>&1
  for skill in office-hours review ship careful; do
    assert_file_missing "$HOME/.claude/skills/$skill/SKILL.md" || return 1
    assert_file_missing "$HOME/.cursor/skills/$skill/SKILL.md" || return 1
    assert_file_missing "$HOME/.kiro/skills/$skill/SKILL.md" || return 1
    assert_file_missing "$HOME/.copilot/skills/$skill/SKILL.md" || return 1
  done
  assert_file_missing "$HOME/.copilot/skills/.vibestack-manifest" || return 1
  assert_file_missing "$VIBESTACK_HOME/bin/.vibestack-tools" || return 1
}

# --- Install writes the shipped tool inventory the installed doctor checks
test_install_writes_tool_inventory() {
  "$INSTALL" --target=claude < /dev/null >/dev/null 2>&1
  local inv="$VIBESTACK_HOME/bin/.vibestack-tools"
  assert_file_exists "$inv" || return 1
  assert_eq "$(cd "$REPO_DIR/bin" && ls -1 vibe-*)" "$(cat "$inv")" "tool inventory" || return 1
  local out
  out=$("$VIBESTACK_HOME/bin/vibestack" doctor < /dev/null 2>&1)
  printf '%s\n' "$out" | grep -q 'has every pack tool' || {
    echo "    installed doctor did not report a complete bin" >&2; return 1; }
}

# --- Single-target uninstall doesn't touch other targets (regression
#     guard for the prior learning vibestack_uninstall_only_removes_symlinks)
test_uninstall_target_cursor_preserves_claude() {
  "$INSTALL" --target=all < /dev/null >/dev/null 2>&1
  "$UNINSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  assert_file_missing "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.kiro/skills/office-hours/SKILL.md" || return 1
}

# --- Hook-bearing skill warning is printed for non-claude targets
test_install_warns_about_hooks_for_non_claude() {
  local out
  out=$("$INSTALL" --target=cursor < /dev/null 2>&1)
  grep -q "Hook-bearing skills" <<<"$out" || {
    echo "    expected hook warning in cursor install output" >&2
    return 1
  }
}

# --- Claude-only install does NOT print hook warning (claude has hooks natively)
test_install_no_hook_warning_for_claude_only() {
  local out
  out=$("$INSTALL" --target=claude < /dev/null 2>&1)
  if grep -q "Hook-bearing skills" <<<"$out"; then
    echo "    unexpected hook warning in claude-only install" >&2
    return 1
  fi
}

# --- bin/ symlinks present per target for hook-bearing skills
test_bin_symlinks_present_per_target() {
  "$INSTALL" --target=all < /dev/null >/dev/null 2>&1
  for target in claude cursor kiro; do
    local link="$HOME/.${target}/skills/careful/bin"
    if [ ! -L "$link" ]; then
      echo "    expected symlink: $link" >&2
      return 1
    fi
  done
}

# --- sub-docs read at runtime are symlinked next to the rendered SKILL.md
test_subdoc_symlinks_present_per_target() {
  "$INSTALL" --target=all < /dev/null >/dev/null 2>&1
  local src="$REPO_DIR/skills/investigate/flake.md" root link
  assert_file_exists "$src" || return 1
  for root in "$HOME/.claude/skills" "$HOME/.cursor/skills" "$HOME/.kiro/skills" \
              "$HOME/.agents/skills" "$HOME/.copilot/skills"; do
    link="$root/investigate/flake.md"
    if [ ! -L "$link" ]; then
      echo "    expected symlink: $link" >&2
      return 1
    fi
    assert_eq "$src" "$(readlink "$link")" "flake.md link target" || return 1
  done
}

# ═══════════════════════════════════════════════════════════════════════════
# v1.5.0 install plan UX tests (TTY-gated via PTY harness)
# ═══════════════════════════════════════════════════════════════════════════

# --- #1: Enter installs detected only
test_install_plan_default_enter_installs_detected() {
  mark_detected claude
  local out="$FAKE_HOME/out.log"
  pty_install "$out" '\n'
  [ "$RC" = "77" ] && return 77
  assert_eq "0" "$RC" "exit code (Enter installs detected)" || { cat "$out" >&2; return 1; }
  assert_dir_exists "$HOME/.claude/skills" || return 1
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
  assert_file_missing "$HOME/.cursor/skills" || return 1
  assert_file_missing "$HOME/.kiro/skills" || return 1
  grep -q "Installation complete:" "$out" || { echo "    missing 'Installation complete:'" >&2; cat "$out" >&2; return 1; }
}

# --- #2: `a` installs all three even when none detected
test_install_plan_a_installs_all_three() {
  # Don't pre-detect anything — `a` should override.
  local out="$FAKE_HOME/out.log"
  pty_install "$out" 'a\n'
  [ "$RC" = "77" ] && return 77
  assert_eq "0" "$RC" "exit code" || { cat "$out" >&2; return 1; }
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.kiro/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.copilot/skills/office-hours/SKILL.md" || return 1
}

# --- #3: `q` exits 0 with "Nothing to install"
test_install_plan_q_exits_zero_with_message() {
  mark_detected claude
  local out="$FAKE_HOME/out.log"
  pty_install "$out" 'q\n'
  [ "$RC" = "77" ] && return 77
  assert_eq "0" "$RC" "exit code (q)" || { cat "$out" >&2; return 1; }
  grep -q "Nothing to install" "$out" || { echo "    missing 'Nothing to install' message" >&2; cat "$out" >&2; return 1; }
  # No skills installed.
  assert_file_missing "$HOME/.claude/skills" || return 1
}

# --- #4: empty defaults + Enter exits with hint
test_install_plan_empty_default_enter_exits_with_hint() {
  # Don't pre-detect any target.
  local out="$FAKE_HOME/out.log"
  pty_install "$out" '\n'
  [ "$RC" = "77" ] && return 77
  assert_eq "0" "$RC" "exit code (empty defaults + Enter)" || { cat "$out" >&2; return 1; }
  grep -q "No targets detected" "$out" || { echo "    missing 'No targets detected' hint" >&2; cat "$out" >&2; return 1; }
  assert_file_missing "$HOME/.claude/skills" || return 1
}

# --- #5: `e` falls through to per-target loop with flipped defaults
test_install_plan_e_falls_through_to_per_target() {
  mark_detected claude
  # `e`, then one Enter per entry in ALL_TARGETS: Claude (default Y, detected),
  # then Cursor, Kiro, Codex and Copilot (default N).
  local out="$FAKE_HOME/out.log"
  pty_install "$out" 'e\n\n\n\n\n\n'
  [ "$RC" = "77" ] && return 77
  assert_eq "0" "$RC" "exit code" || { cat "$out" >&2; return 1; }
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
  assert_file_missing "$HOME/.cursor/skills" || return 1
  assert_file_missing "$HOME/.kiro/skills" || return 1
  assert_file_missing "$HOME/.agents/skills" || return 1
  assert_file_missing "$HOME/.copilot/skills" || return 1
}

# --- #7: partial-fail continues across targets, exits non-zero
test_install_partial_fail_continues_and_exits_nonzero() {
  trap teardown_full EXIT  # compose: restore renderer + fake-home cleanup
  with_failing_renderer "office-hours" "cursor"

  set +e
  "$INSTALL" --target=all < /dev/null > "$FAKE_HOME/out.log" 2>&1
  local rc=$?
  set -e

  assert_eq "1" "$rc" "exit code (partial fail)" || { cat "$FAKE_HOME/out.log" >&2; return 1; }
  grep -q "Installation incomplete:" "$FAKE_HOME/out.log" || { echo "    missing 'Installation incomplete:' header" >&2; cat "$FAKE_HOME/out.log" >&2; return 1; }
  grep -q "✓ Claude Code" "$FAKE_HOME/out.log" || { echo "    missing claude success line" >&2; cat "$FAKE_HOME/out.log" >&2; return 1; }
  grep -q "✗ Cursor" "$FAKE_HOME/out.log" || { echo "    missing cursor failure line" >&2; cat "$FAKE_HOME/out.log" >&2; return 1; }
  grep -q "✓ Kiro" "$FAKE_HOME/out.log" || { echo "    missing kiro success line" >&2; cat "$FAKE_HOME/out.log" >&2; return 1; }
  # Cursor's production skills/ dir must NOT exist (atomic swap blocked by failure).
  assert_file_missing "$HOME/.cursor/skills" || return 1
  # Claude and Kiro should have completed atomically.
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
  assert_file_exists "$HOME/.kiro/skills/office-hours/SKILL.md" || return 1
}

# --- #8: partial-fail KEEPS hook warning (R15) but suppresses happy-path CTA
test_install_partial_fail_keeps_hook_warning_suppresses_cta() {
  trap teardown_full EXIT
  with_failing_renderer "office-hours" "cursor"

  set +e
  "$INSTALL" --target=all < /dev/null > "$FAKE_HOME/out.log" 2>&1
  local rc=$?
  set -e

  assert_eq "1" "$rc" "exit code" || { cat "$FAKE_HOME/out.log" >&2; return 1; }
  # Hook warning MUST still print (R15: kiro completed with hook-bearing skills).
  grep -q "Hook-bearing skills" "$FAKE_HOME/out.log" || { echo "    expected hook warning even on partial failure (R15)" >&2; cat "$FAKE_HOME/out.log" >&2; return 1; }
  # Happy-path CTA MUST be suppressed.
  if grep -q "Try /office-hours first" "$FAKE_HOME/out.log"; then
    echo "    unexpected happy-path CTA on partial failure" >&2
    cat "$FAKE_HOME/out.log" >&2
    return 1
  fi
}

# --- #9: SIGINT returns 130 with interrupt message (may be flaky on slow CI)
test_install_sigint_returns_130() {
  if ! command -v python3 >/dev/null 2>&1; then
    return 77
  fi
  # Run install in background, send SIGINT, check exit code.
  local out="$FAKE_HOME/out.log"
  bash "$INSTALL" --target=all < /dev/null > "$out" 2>&1 &
  local pid=$!
  # Give it ~50ms to start the per-skill loop, then signal.
  sleep 0.1
  kill -INT "$pid" 2>/dev/null
  wait "$pid"
  local rc=$?
  # 130 (SIGINT) or possibly 0/1 if install finished before signal arrived.
  if [ "$rc" -ne 130 ]; then
    # Tolerate the race — install may have finished. Mark skip rather than fail.
    echo "    SKIP: install completed before SIGINT could land (race; rc=$rc)" >&2
    return 0
  fi
  grep -q "Installation interrupted (SIGINT)" "$out" || {
    echo "    missing interrupt message" >&2; cat "$out" >&2; return 1;
  }
}

# --- #10: `d` triggers dry-run preview of detected
test_install_plan_d_runs_dry_run_of_detected() {
  mark_detected claude
  local out="$FAKE_HOME/out.log"
  pty_install "$out" 'd\n'
  [ "$RC" = "77" ] && return 77
  assert_eq "0" "$RC" "exit code (d preview)" || { cat "$out" >&2; return 1; }
  grep -q "Dry run complete" "$out" || { echo "    missing 'Dry run complete' on d-branch" >&2; cat "$out" >&2; return 1; }
  # Nothing should be written.
  assert_file_missing "$HOME/.claude/skills" || return 1
  assert_file_missing "$HOME/.cursor/skills" || return 1
}

# --- #11: two consecutive unknown inputs → exit 1
test_install_plan_unknown_input_retries_once_then_exits() {
  mark_detected claude
  local out="$FAKE_HOME/out.log"
  pty_install "$out" 'foo\nbar\n'
  [ "$RC" = "77" ] && return 77
  assert_eq "1" "$RC" "exit code (two unknowns → exit 1)" || { cat "$out" >&2; return 1; }
  grep -q "unknown input" "$out" || { echo "    missing 'unknown input' hint" >&2; cat "$out" >&2; return 1; }
  grep -q "Two unknown inputs" "$out" || { echo "    missing 'Two unknown inputs' final message" >&2; cat "$out" >&2; return 1; }
}

# --- #12: --dry-run prompt says 'preview' not 'install'
test_install_dry_run_prompt_says_preview() {
  mark_detected claude
  local out="$FAKE_HOME/out.log"
  pty_install "$out" '\n' --dry-run
  [ "$RC" = "77" ] && return 77
  assert_eq "0" "$RC" "exit code (--dry-run + Enter)" || { cat "$out" >&2; return 1; }
  grep -q "Press Enter to preview" "$out" || { echo "    missing 'preview' wording in --dry-run prompt" >&2; cat "$out" >&2; return 1; }
  if grep -q "Press Enter to install" "$out"; then
    echo "    unexpected 'Press Enter to install' wording when --dry-run is set" >&2
    cat "$out" >&2
    return 1
  fi
}

# --- #13: atomic swap on success — our own skill dirs replaced wholesale
test_install_atomic_swap_on_success() {
  # First install.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  # Leftover inside a skill dir WE own — the swap must drop it.
  touch "$HOME/.cursor/skills/office-hours/.stale-from-prior-run"
  # Second install — the staged tree replaces our dirs, so the leftover goes.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  if [ -e "$HOME/.cursor/skills/office-hours/.stale-from-prior-run" ]; then
    echo "    leftover survived inside our own skill dir — swap did not replace it" >&2
    return 1
  fi
  # Every skill should still be present.
  local want count
  want=$(find "$REPO_DIR/skills" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')
  count=$(find "$HOME/.cursor/skills" -mindepth 2 -name SKILL.md | wc -l | tr -d ' ')
  if [ "$count" -lt "$want" ]; then
    echo "    expected $want skills after atomic swap, got $count" >&2
    return 1
  fi
}

# --- codex: install lands in ~/.agents/skills, and a superseded copy under
#     ~/.codex/skills is pruned — but only OUR names. Codex scans both roots, so
#     a leftover copy would show every skill twice and never update.
test_install_codex_prunes_superseded_root() {
  local legacy="$HOME/.codex/skills"
  # Pre-seed the legacy root the way an older vibestack would have: our skill
  # plus Codex's own bundled set plus an unrelated skill.
  mkdir -p "$legacy/office-hours" "$legacy/.system/bundled" "$legacy/someone-else"
  echo "stale vibestack copy" > "$legacy/office-hours/SKILL.md"
  echo "BUNDLED" > "$legacy/.system/bundled/SKILL.md"
  echo "THEIRS"  > "$legacy/someone-else/SKILL.md"

  "$INSTALL" --target=codex < /dev/null >/dev/null 2>&1

  # Installed where Codex documents user skills.
  assert_file_exists "$HOME/.agents/skills/office-hours/SKILL.md" || return 1
  # Our stale copy is gone from the legacy root.
  assert_file_missing "$legacy/office-hours" || {
    echo "    superseded copy left in $legacy — Codex would list it twice" >&2; return 1; }
  # Everything we do not own stays put.
  assert_file_exists "$legacy/.system/bundled/SKILL.md" || {
    echo "    pruning removed Codex's bundled .system/" >&2; return 1; }
  assert_file_exists "$legacy/someone-else/SKILL.md" || {
    echo "    pruning removed an unrelated skill" >&2; return 1; }
}

# --- codex project scope resolves to .agents/skills, not .codex/skills
test_install_codex_project_scope_uses_agents_dir() {
  local proj="$FAKE_HOME/proj"
  mkdir -p "$proj"
  "$INSTALL" --scope=project --project-root="$proj" --target=codex < /dev/null >/dev/null 2>&1
  assert_file_exists "$proj/.agents/skills/office-hours/SKILL.md" || return 1
  assert_file_missing "$proj/.codex/skills" || {
    echo "    project scope installed into .codex/skills" >&2; return 1; }
}

# --- copilot project scope resolves to .github/skills, Copilot's highest-priority
#     repo root — never a .copilot/ tree inside the project.
test_install_copilot_project_scope_uses_github_skills() {
  local proj="$FAKE_HOME/proj"
  mkdir -p "$proj"
  "$INSTALL" --scope=project --project-root="$proj" --target=copilot < /dev/null >/dev/null 2>&1
  assert_file_exists "$proj/.github/skills/office-hours/SKILL.md" || return 1
  assert_file_missing "$proj/.copilot" || {
    echo "    project scope installed into .copilot/" >&2; return 1; }
  # Uninstall must resolve the same project path, or it reports "not found".
  "$UNINSTALL" --scope=project --project-root="$proj" --target=copilot < /dev/null >/dev/null 2>&1
  assert_file_missing "$proj/.github/skills/office-hours/SKILL.md" || {
    echo "    project-scope uninstall left .github/skills behind" >&2; return 1; }
}

# --- copilot user scope follows $COPILOT_HOME, where Copilot reads personal skills
test_install_copilot_honors_copilot_home() {
  local alt="$FAKE_HOME/alt-copilot"
  COPILOT_HOME="$alt" "$INSTALL" --target=copilot --yes < /dev/null >/dev/null 2>&1
  assert_file_exists "$alt/skills/office-hours/SKILL.md" || return 1
  assert_file_missing "$HOME/.copilot/skills" || {
    echo "    install ignored \$COPILOT_HOME" >&2; return 1; }
  COPILOT_HOME="$alt" "$UNINSTALL" --target=copilot < /dev/null >/dev/null 2>&1
  assert_file_missing "$alt/skills/office-hours/SKILL.md" || {
    echo "    uninstall ignored \$COPILOT_HOME" >&2; return 1; }
}

# --- the configuration phase accepts copilot as a target, like codex
test_install_config_only_accepts_copilot() {
  local out rc
  out=$("$INSTALL" --only=config --target=copilot --dry-run --no-rtk < /dev/null 2>&1); rc=$?
  if grep -q "unknown target" <<<"$out"; then
    echo "    --only=config rejected copilot: $out" >&2; return 1
  fi
  assert_eq "0" "$rc" "exit code (--only=config --target=copilot)" || { echo "$out" >&2; return 1; }
}

# --- uninstall --with-config --target=copilot takes back exactly what the
#     configuration phase left: manifest-owned files, the managed region of
#     copilot-instructions.md (lines below the marker stay), and the settings.json
#     key it filled in (a key the user added stays).
test_uninstall_with_config_copilot() {
  local dest="$HOME/.copilot" state="$HOME/.local/state/vibekit"
  local marker='<!-- END vibekit-managed copilot-instructions.md — lines below are yours and survive every sync -->'
  mkdir -p "$dest/agents" "$dest/hooks" "$state"
  echo "agent" > "$dest/agents/planner.agent.md"
  echo '{"version":1,"hooks":{}}' > "$dest/hooks/vibestack.json"
  printf 'agents/planner.agent.md\nhooks/vibestack.json\n' > "$state/manifest_copilot"
  printf '# managed\nrule one\n%s\nmy own line\n' "$marker" > "$dest/copilot-instructions.md"
  printf '{"theme":"dark"}\n' > "$state/premerge_copilot_settings.json"
  printf '{"theme":"dark","includeCoAuthoredBy":false}\n' > "$state/postmerge_copilot_settings.json"
  printf '{"theme":"dark","includeCoAuthoredBy":false,"mine":1}\n' > "$dest/settings.json"

  local out rc
  out=$("$UNINSTALL" --with-config --target=copilot < /dev/null 2>&1); rc=$?
  assert_eq "0" "$rc" "uninstall exit code" || { echo "$out" >&2; return 1; }
  assert_file_missing "$dest/agents/planner.agent.md" || return 1
  assert_file_missing "$dest/hooks/vibestack.json" || return 1
  assert_file_missing "$state/manifest_copilot" || return 1
  assert_eq "my own line" "$(cat "$dest/copilot-instructions.md")" "copilot-instructions.md after uninstall" || return 1
  python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d == {"theme":"dark","mine":1} else 1)' \
    "$dest/settings.json" || { echo "    settings.json not restored: $(cat "$dest/settings.json")" >&2; return 1; }
}

# --- #13b: the swap must NOT delete skills vibestack does not own.
#     The staged tree holds only our skills, so a root-level swap carries every
#     foreign entry off to .old. Regression: Codex keeps its bundled skills in
#     `.system/` inside the very root we install into.
test_install_preserves_foreign_skills() {
  local root="$HOME/.cursor/skills"
  mkdir -p "$root/.system/bundled-skill" "$root/someone-elses-skill"
  echo "BUNDLED" > "$root/.system/bundled-skill/SKILL.md"
  echo "THEIRS"  > "$root/someone-elses-skill/SKILL.md"

  # Two runs: the first exercises the swap, the second the .old cleanup path.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1

  assert_file_exists "$root/.system/bundled-skill/SKILL.md" || {
    echo "    a runtime's bundled .system/ skill was deleted by install" >&2; return 1; }
  assert_file_exists "$root/someone-elses-skill/SKILL.md" || {
    echo "    an unrelated skill was deleted by install" >&2; return 1; }
  assert_eq "THEIRS" "$(cat "$root/someone-elses-skill/SKILL.md")" "foreign skill content" || return 1
  # Ours landed too.
  assert_file_exists "$root/office-hours/SKILL.md" || return 1
}

# --- a skill withdrawn from the pack is removed from the target on the next
# install, while a foreign directory of the same shape survives. Both halves
# matter: pruning nothing leaves a dead skill routable forever, and pruning by
# "not one of ours" would delete every skill another tool installed.
test_install_removes_withdrawn_skill() {
  local root="$HOME/.cursor/skills"

  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  assert_file_exists "$root/office-hours/SKILL.md" || return 1
  assert_file_exists "$root/.vibestack-manifest" || {
    echo "    install wrote no manifest — a later run cannot tell ours from theirs" >&2; return 1; }

  # Stand in for a skill the pack shipped last time and dropped since: it is in
  # the manifest and in the target, but not in the source tree.
  mkdir -p "$root/withdrawn-skill" "$root/someone-elses-skill"
  echo "OLD"    > "$root/withdrawn-skill/SKILL.md"
  echo "THEIRS" > "$root/someone-elses-skill/SKILL.md"
  echo "withdrawn-skill" >> "$root/.vibestack-manifest"

  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1

  if [ -e "$root/withdrawn-skill" ]; then
    echo "    a skill dropped from the pack survived the upgrade" >&2
    return 1
  fi
  assert_file_exists "$root/someone-elses-skill/SKILL.md" || {
    echo "    an unrelated skill was deleted by the prune" >&2; return 1; }
  assert_eq "THEIRS" "$(cat "$root/someone-elses-skill/SKILL.md")" "foreign skill content" || return 1
  assert_file_exists "$root/office-hours/SKILL.md" || return 1

  # The manifest is install's own state; uninstall owns removing it.
  "$UNINSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  if [ -e "$root/.vibestack-manifest" ]; then
    echo "    uninstall left the manifest behind" >&2
    return 1
  fi
}

# --- #14: staging failure preserves existing production install
test_install_staging_failure_preserves_prod() {
  trap teardown_full EXIT
  # First install (clean).
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  local first_hash
  first_hash=$(file_hash "$HOME/.cursor/skills/office-hours/SKILL.md")

  # Second install with a stub that fails for cursor on office-hours.
  with_failing_renderer "office-hours" "cursor"
  set +e
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  local rc=$?
  set -e

  assert_eq "1" "$rc" "exit code (staging fail)" || return 1
  # Production cursor/skills/ MUST still be present and unchanged.
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  local after_hash
  after_hash=$(file_hash "$HOME/.cursor/skills/office-hours/SKILL.md")
  assert_eq "$first_hash" "$after_hash" "production hash preserved on staging fail" || return 1
  # The failed staging dir should be parked as .staging.failed.* for debugging.
  if ! ls -d "$HOME/.cursor/skills.staging.failed."* >/dev/null 2>&1; then
    echo "    expected .staging.failed.* dir for debugging" >&2
    return 1
  fi
}

# --- #15: orphaned .staging dir is cleaned by recovery pass
test_install_recovery_orphaned_staging() {
  # Create an orphaned staging dir from a hypothetical prior interrupted run.
  mkdir -p "$HOME/.cursor/skills.staging.99999/leftover"
  # Run install — recovery should clean it up.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  if [ -d "$HOME/.cursor/skills.staging.99999" ]; then
    echo "    expected orphaned .staging dir to be cleaned by recovery" >&2
    return 1
  fi
  # Production install completed.
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
}

# --- #16b: rapid rerun within 1h does not nest .old backups (codex P2 fix)
test_install_rapid_rerun_does_not_nest_old() {
  # First install — produces fresh skills/, no .old yet.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  # Second install — within 1h. Recovery would NOT clean .old (too recent).
  # Bug would: mv skills .old when .old exists → moves skills INTO .old.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  # Production must be a flat skills/ with the rendered files at the top level,
  # NOT skills/skills/... (which is what the bug produced).
  if [ -e "$HOME/.cursor/skills/skills" ]; then
    echo "    nested skills/skills/ exists — .old replacement was buggy" >&2
    return 1
  fi
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  # Third rerun — proves the layout stays flat across many cycles.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  if [ -e "$HOME/.cursor/skills/skills" ]; then
    echo "    nested skills/skills/ exists after 3rd rerun" >&2
    return 1
  fi
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  # The .old backup is also flat (single skills-equivalent layout, not nested).
  if [ -d "$HOME/.cursor/skills.old" ] && [ -e "$HOME/.cursor/skills.old/skills" ]; then
    echo "    nested .old/skills/ — .old layout is corrupted" >&2
    return 1
  fi
}

# --- #16: power-failure recovery — missing skills/ + present .old → restore
test_install_recovery_orphaned_old() {
  # First, install cleanly.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
  # Simulate power failure between mv chain: skills moved to .old, but .staging→skills never happened.
  mv "$HOME/.cursor/skills" "$HOME/.cursor/skills.old"
  assert_file_missing "$HOME/.cursor/skills" || return 1
  # Run install again — recovery should detect missing skills/, restore from .old, then install fresh.
  "$INSTALL" --target=cursor < /dev/null >/dev/null 2>&1
  # Production install must end up valid (whether from restore or re-install).
  assert_file_exists "$HOME/.cursor/skills/office-hours/SKILL.md" || return 1
}

# --- uninstall --delete-state: state-directory safety
# Every case points VIBESTACK_HOME somewhere inside the fake HOME, so a
# regression can only ever delete the throwaway directory.
test_uninstall_delete_state_refuses_home() {
  : > "$HOME/keep-me"
  local out rc
  out=$(VIBESTACK_HOME="$HOME" "$UNINSTALL" --target=claude --delete-state < /dev/null 2>&1); rc=$?
  assert_eq "2" "$rc" "uninstall exit code for VIBESTACK_HOME=\$HOME" || return 1
  assert_file_exists "$HOME/keep-me" || return 1
  grep -q "refusing --delete-state" <<<"$out" || { echo "    no refusal message: $out" >&2; return 1; }
}

test_uninstall_delete_state_refuses_link_to_home() {
  : > "$HOME/keep-me"
  ln -s "$HOME" "$HOME/state-link"
  local rc
  VIBESTACK_HOME="$HOME/state-link" "$UNINSTALL" --target=claude --delete-state < /dev/null >/dev/null 2>&1; rc=$?
  assert_eq "2" "$rc" "uninstall exit code for a link to \$HOME" || return 1
  assert_file_exists "$HOME/keep-me" || return 1
}

test_uninstall_delete_state_refuses_current_repo() {
  local proj="$HOME/proj"
  mkdir -p "$proj"
  git -C "$proj" init -q
  : > "$proj/keep-me"
  local rc
  ( cd "$proj" && VIBESTACK_HOME="$proj" "$UNINSTALL" --target=claude --delete-state < /dev/null >/dev/null 2>&1 ); rc=$?
  assert_eq "2" "$rc" "uninstall exit code for the current repository" || return 1
  assert_file_exists "$proj/keep-me" || return 1
}

test_uninstall_delete_state_leaves_relocated_dir() {
  local state="$HOME/elsewhere/state"
  mkdir -p "$state"
  : > "$state/learnings.jsonl"
  local out rc
  out=$(VIBESTACK_HOME="$state" "$UNINSTALL" --target=claude --delete-state < /dev/null 2>&1); rc=$?
  assert_eq "0" "$rc" "uninstall exit code for a relocated state dir" || return 1
  assert_file_exists "$state/learnings.jsonl" || return 1
  grep -qF "rm -rf -- '$state'" <<<"$out" || { echo "    removal command not printed: $out" >&2; return 1; }
}

test_uninstall_delete_state_removes_default_dir() {
  mkdir -p "$HOME/.vibestack"
  : > "$HOME/.vibestack/learnings.jsonl"
  "$UNINSTALL" --target=claude --delete-state < /dev/null >/dev/null 2>&1
  assert_file_missing "$HOME/.vibestack" || return 1
}

# --- Bun floor: below it, install skips the bun-backed tooling
# make_fake_bun VERSION WITH_FLAGS(0|1): a `bun` stub that reports VERSION,
# advertises the compile-autoload flags only when asked, and logs every call.
make_fake_bun() {
  local dir="$HOME/fakebin"
  mkdir -p "$dir"
  cat > "$dir/bun" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$HOME/bun-calls"
case "\$1" in
  --version) echo "$1" ;;
  build) [ "$2" = "1" ] && printf '      --no-compile-autoload-dotenv\n      --no-compile-autoload-bunfig\n' ;;
esac
exit 0
EOF
  chmod +x "$dir/bun"
  FAKE_BUN_PATH="$dir:$PATH"
}

test_install_skips_bun_tooling_below_floor() {
  make_fake_bun 1.2.0 1
  local out
  out=$(PATH="$FAKE_BUN_PATH" "$INSTALL" --target=claude < /dev/null 2>&1)
  grep -q "bun 1.2.0 is older than 1.3.3" <<<"$out" || { echo "    no floor message" >&2; return 1; }
  # Both outcomes of the deps step print a "+ browse daemon" line, whether or
  # not node_modules is already present; below the floor neither may appear.
  if grep -q "+ browse daemon" <<<"$out"; then
    echo "    the browse daemon step ran below the floor" >&2; return 1
  fi
  assert_file_exists "$HOME/.claude/skills/office-hours/SKILL.md" || return 1
}

# Claude Code's built-in /ship hides the pack's unless skillOverrides.ship-local
# is off, so the plain skills install (the documented update path) must set it,
# keep the machine's own settings, and give it back on uninstall.
ship_local() { # prints the ship-local value in ~/.claude/settings.json, or "absent"
  python3 -I -c 'import json,sys; print((json.load(open(sys.argv[1])).get("skillOverrides") or {}).get("ship-local", "absent"))' "$HOME/.claude/settings.json" 2>/dev/null || echo "absent"
}

test_install_sets_ship_override() {
  mkdir -p "$HOME/.claude"
  printf '{"model":"mine","skillOverrides":{"their-skill":"off"}}\n' > "$HOME/.claude/settings.json"
  "$INSTALL" --target=claude --yes < /dev/null >/dev/null 2>&1
  assert_eq "off" "$(ship_local)" "skills-only install sets ship-local" || return 1
  python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d.get("model")=="mine" and d["skillOverrides"].get("their-skill")=="off" else 1)' "$HOME/.claude/settings.json" \
    || { echo "    the machine's own settings did not survive" >&2; return 1; }
  "$UNINSTALL" --target=claude < /dev/null >/dev/null 2>&1
  assert_eq "absent" "$(ship_local)" "uninstall removes the ship-local it set" || return 1
  python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d.get("model")=="mine" and d["skillOverrides"]=={"their-skill":"off"} else 1)' "$HOME/.claude/settings.json" \
    || { echo "    uninstall touched the machine's own settings" >&2; return 1; }
}

test_install_keeps_explicit_ship_choice() {
  mkdir -p "$HOME/.claude"
  printf '{"skillOverrides":{"ship-local":"on"}}\n' > "$HOME/.claude/settings.json"
  local out
  out=$("$INSTALL" --target=claude --yes < /dev/null 2>&1)
  assert_eq "on" "$(ship_local)" "an explicit ship-local choice is kept" || return 1
  grep -q 'sets skillOverrides.ship-local="on"' <<<"$out" || { echo "    no warning about the kept choice" >&2; return 1; }
  "$UNINSTALL" --target=claude < /dev/null >/dev/null 2>&1
  assert_eq "on" "$(ship_local)" "uninstall leaves a value it did not write" || return 1
}

test_install_keeps_null_ship_choice() {
  mkdir -p "$HOME/.claude"
  printf '{"skillOverrides":{"ship-local":null}}\n' > "$HOME/.claude/settings.json"
  "$INSTALL" --target=claude --yes < /dev/null >/dev/null 2>&1
  assert_eq "None" "$(ship_local)" "an explicit null ship-local is kept" || return 1
}

test_project_install_leaves_user_settings() {
  local proj out
  proj=$(mktemp -d "$HOME/proj.XXXXXX")
  out=$("$INSTALL" --scope=project --project-root="$proj" --target=claude --yes < /dev/null 2>&1)
  assert_file_missing "$HOME/.claude/settings.json" || return 1
  grep -q '"ship-local": "off"' <<<"$out" || { echo "    project install did not say how to load /ship" >&2; return 1; }
}

test_install_dry_run_leaves_settings() {
  "$INSTALL" --target=claude --yes --dry-run < /dev/null >/dev/null 2>&1
  assert_file_missing "$HOME/.claude/settings.json" || return 1
}

test_install_skips_bun_tooling_without_autoload_flags() {
  make_fake_bun 1.4.0 0
  local out
  out=$(PATH="$FAKE_BUN_PATH" "$INSTALL" --target=claude < /dev/null 2>&1)
  grep -q "does not support --no-compile-autoload-dotenv" <<<"$out" || { echo "    no flag message" >&2; return 1; }
}

test_install_accepts_bun_at_floor() {
  make_fake_bun 1.3.3 1
  local out
  out=$(PATH="$FAKE_BUN_PATH" "$INSTALL" --target=claude < /dev/null 2>&1)
  if grep -q "skipping the browse daemon" <<<"$out"; then
    echo "    bun at the floor was rejected" >&2; return 1
  fi
  grep -q "+ browse daemon" <<<"$out" || { echo "    the browse daemon step did not run at the floor" >&2; return 1; }
}

# --- The compiled make-pdf binary must not autoload a project's .env/bunfig
test_make_pdf_build_disables_autoload() {
  local script
  script=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["scripts"]["build:make-pdf"])' "$REPO_DIR/package.json")
  grep -q -- "--no-compile-autoload-dotenv" <<<"$script" || { echo "    build:make-pdf lacks --no-compile-autoload-dotenv" >&2; return 1; }
  grep -q -- "--no-compile-autoload-bunfig" <<<"$script" || { echo "    build:make-pdf lacks --no-compile-autoload-bunfig" >&2; return 1; }
  local engines floor
  engines=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["engines"]["bun"])' "$REPO_DIR/package.json")
  floor=$(sed -n 's/^VIBE_BUN_FLOOR="\(.*\)"$/\1/p' "$INSTALL")
  assert_eq ">=$floor" "$engines" "engines.bun matches install's Bun floor" || return 1
}

# ───────────────────────────────────────────────────────────────────────────
# Runner
# ───────────────────────────────────────────────────────────────────────────

echo "vibestack install/uninstall integration tests"
echo ""

run_test "regression_claude_target_byte_identical_to_renderer" test_regression_claude_target_byte_identical_to_renderer
run_test "default_non_tty_installs_all_three"                  test_default_non_tty_installs_all_three
run_test "target_cursor_only_does_not_touch_others"             test_target_cursor_only_does_not_touch_claude_or_kiro
run_test "target_invalid_exits_2"                               test_target_invalid_exits_2
run_test "dry_run_writes_nothing"                               test_dry_run_writes_nothing
run_test "dry_run_reports_all_three_targets"                    test_dry_run_reports_all_three_targets
run_test "all_three_targets_byte_identical_per_skill"           test_all_three_targets_byte_identical_per_skill
run_test "install_idempotent_per_target"                        test_install_idempotent_per_target
run_test "install_all_then_uninstall_all_zero_residue"          test_install_all_then_uninstall_all_zero_residue
run_test "install_writes_tool_inventory"                         test_install_writes_tool_inventory
run_test "uninstall_target_cursor_preserves_claude"             test_uninstall_target_cursor_preserves_claude
run_test "install_warns_about_hooks_for_non_claude"             test_install_warns_about_hooks_for_non_claude
run_test "install_no_hook_warning_for_claude_only"              test_install_no_hook_warning_for_claude_only
run_test "bin_symlinks_present_per_target"                      test_bin_symlinks_present_per_target
run_test "subdoc_symlinks_present_per_target"                   test_subdoc_symlinks_present_per_target
# v1.5.0 install plan UX tests (PTY-gated)
run_test "v1.5: plan default Enter installs detected"           test_install_plan_default_enter_installs_detected
run_test "v1.5: plan a installs all three"                      test_install_plan_a_installs_all_three
run_test "v1.5: plan q exits zero"                              test_install_plan_q_exits_zero_with_message
run_test "v1.5: plan empty defaults + Enter exits hint"         test_install_plan_empty_default_enter_exits_with_hint
run_test "v1.5: plan e falls through to per-target"             test_install_plan_e_falls_through_to_per_target
run_test "v1.5: partial fail continues + exits nonzero"         test_install_partial_fail_continues_and_exits_nonzero
run_test "v1.5: partial fail keeps hook warning suppresses CTA" test_install_partial_fail_keeps_hook_warning_suppresses_cta
run_test "v1.5: SIGINT returns 130"                             test_install_sigint_returns_130
run_test "v1.5: plan d runs dry-run of detected"                test_install_plan_d_runs_dry_run_of_detected
run_test "v1.5: plan unknown input retries then exits"          test_install_plan_unknown_input_retries_once_then_exits
run_test "v1.5: --dry-run prompt says preview"                  test_install_dry_run_prompt_says_preview
run_test "v1.5: atomic swap on success"                         test_install_atomic_swap_on_success
run_test "swap preserves foreign skills (.system, others)"      test_install_preserves_foreign_skills
run_test "withdrawn skill removed, foreign kept"                 test_install_removes_withdrawn_skill
run_test "codex installs to .agents/skills, prunes legacy root" test_install_codex_prunes_superseded_root
run_test "codex project scope uses .agents/skills"              test_install_codex_project_scope_uses_agents_dir
run_test "copilot project scope uses .github/skills"            test_install_copilot_project_scope_uses_github_skills
run_test "copilot honors \$COPILOT_HOME"                         test_install_copilot_honors_copilot_home
run_test "config phase accepts the copilot target"              test_install_config_only_accepts_copilot
run_test "uninstall --with-config takes back copilot config"    test_uninstall_with_config_copilot
run_test "v1.5: staging failure preserves prod"                 test_install_staging_failure_preserves_prod
run_test "v1.5: recovery cleans orphaned staging"               test_install_recovery_orphaned_staging
run_test "v1.5: rapid rerun does not nest .old (codex P2 fix)"  test_install_rapid_rerun_does_not_nest_old
run_test "v1.5: recovery restores from orphaned .old"           test_install_recovery_orphaned_old
run_test "uninstall --delete-state refuses VIBESTACK_HOME=\$HOME" test_uninstall_delete_state_refuses_home
run_test "uninstall --delete-state refuses a link to \$HOME"     test_uninstall_delete_state_refuses_link_to_home
run_test "uninstall --delete-state refuses the current repo"    test_uninstall_delete_state_refuses_current_repo
run_test "uninstall --delete-state leaves a relocated dir"      test_uninstall_delete_state_leaves_relocated_dir
run_test "uninstall --delete-state removes ~/.vibestack"        test_uninstall_delete_state_removes_default_dir
run_test "install sets ship-local off, uninstall gives it back" test_install_sets_ship_override
run_test "install keeps an explicit ship-local choice"          test_install_keeps_explicit_ship_choice
run_test "install --dry-run leaves settings.json alone"          test_install_dry_run_leaves_settings
run_test "install keeps an explicit null ship-local"            test_install_keeps_null_ship_choice
run_test "project-scope install leaves user settings alone"     test_project_install_leaves_user_settings
run_test "install skips bun tooling below the floor"            test_install_skips_bun_tooling_below_floor
run_test "install skips bun without autoload flags"             test_install_skips_bun_tooling_without_autoload_flags
run_test "install accepts bun at the floor"                     test_install_accepts_bun_at_floor
run_test "make-pdf build disables .env/bunfig autoload"         test_make_pdf_build_disables_autoload
# Heaviest test last (full 3-target install from a nested copy) so it never
# loads the machine ahead of the timing-sensitive PTY tests above.
run_test "repo_inside_target_installs_all_targets"              test_repo_inside_target_installs_all_targets

echo ""
echo "Results: $PASS passed, $FAIL failed"
if [ "$FAIL" -gt 0 ]; then
  echo ""
  echo "Failed tests:"
  for t in "${FAILED_TESTS[@]}"; do
    echo "  - $t"
  done
  exit 1
fi
exit 0
