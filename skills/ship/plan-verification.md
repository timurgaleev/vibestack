# /ship Step 8.1: Plan Verification

Read by /ship at Step 8.1. Runs only when Step 8 bound a plan file.

Automatically verify the plan's testing/verification steps using the `/qa-only` skill.

### 1. Check for verification section

Using the plan file already discovered in Step 8, look for a verification section. Match any of these headings: `## Verification`, `## Test plan`, `## Testing`, `## How to test`, `## Manual testing`, or any section with verification-flavored items (URLs to visit, things to check visually, interactions to test).

**If no verification section found:** Skip with "No verification steps found in plan — skipping auto-verification."
**If no plan file was found in Step 8:** Skip (already handled).

### 2. Check for running dev server

Before invoking browse-based verification, find the dev-server URL the way the project declares it — a hardcoded port list alone declares NO_SERVER on every project that runs somewhere else:

1. **`CLAUDE.md` first.** Grep it for a dev-server URL or port (`localhost:<port>`, `dev server`, `bun run dev`). A URL the project documents beats any probe.
2. **The plan file.** Its verification section usually names the URLs to visit — take the host and port from the first one.
3. **Fallback probe.** Only if neither names a port, walk the common ones and report the first that answers:

```bash
_DEV_URL=""
for _p in 3000 8080 5173 4000 4321 8000; do
  _code=$(curl -s -o /dev/null -m 2 -w '%{http_code}' "http://localhost:$_p" 2>/dev/null)
  case "$_code" in ""|000) continue ;; esac
  _DEV_URL="http://localhost:$_p"
  echo "DEV_SERVER: $_DEV_URL ($_code)"
  break
done
[ -n "$_DEV_URL" ] || echo "NO_SERVER"
```

Carry the resolved URL forward as the base URL for step 3 — the probe's job is to produce a URL, not just a yes/no.

**If NO_SERVER:** Skip with "No dev server detected — skipping plan verification. Run /qa separately after deploying."

### 3. Invoke /qa-only inline

Read the `/qa-only` skill from disk:

```bash
cat ${CLAUDE_SKILL_DIR:-$HOME/.claude/skills/ship}/../qa-only/SKILL.md
```

**If unreadable:** Skip with "Could not load /qa-only — skipping plan verification."

Follow the /qa-only workflow with these modifications:
- **Skip the preamble** (already handled by /ship)
- **Use the plan's verification section as the primary test input** — treat each verification item as a test case
- **Use the detected dev server URL** as the base URL
- **Skip the fix loop** — this is report-only verification during /ship
- **Cap at the verification items from the plan** — do not expand into general site QA

### 4. Gate logic

- **All verification items PASS:** Continue silently. "Plan verification: PASS."
- **Any FAIL:** Use AskUserQuestion:
  - Show the failures with screenshot evidence
  - RECOMMENDATION: Choose A if failures indicate broken functionality. Choose B if cosmetic only.
  - Options:
    A) Fix the failures before shipping (recommended for functional issues)
    B) Ship anyway — known issues (acceptable for cosmetic issues)
- **No verification section / no server / unreadable skill:** Skip (non-blocking).

### 5. Include in PR body

Add a `## Verification Results` section to the PR body (Step 19):
- If verification ran: summary of results (N PASS, M FAIL, K SKIPPED)
- If skipped: reason for skipping (no plan, no server, no verification section)
