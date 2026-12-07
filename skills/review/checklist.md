# Pre-Landing Review Checklist

## Instructions

Review the diff the caller produced against its detected base branch (`/review` Step 0, `/ship` Step 0) — never a hardcoded `origin/main`; a repo whose base is `develop` or `master` would get the wrong diff. Be specific — cite `file:line` and suggest fixes. Skip anything that's fine. Only flag real problems.

**Two-pass review:**
- **Pass 1 (CRITICAL):** Run SQL & Data Safety, Race Conditions, LLM Output Trust Boundary, Production Failure Modes, Gate Integrity, Shell Injection, and Enum Completeness first. Highest severity.
- **Pass 2 (INFORMATIONAL):** Run remaining categories below. Lower severity but still actioned. A verified concrete behavioral defect found here is still CRITICAL.
- **Specialist categories (handled by parallel subagents, NOT this checklist):** Test Gaps, Dead Code, Magic Numbers, Conditional Side Effects, Performance & Bundle Impact, Crypto & Entropy. See `review/specialists/` for these.

All findings get action via Fix-First Review: obvious mechanical fixes are applied automatically,
genuinely ambiguous issues are batched into a single user question. Every finding then gets the
Sideways sweep below.

**PR type first.** Name it (feature, fix, refactor, config, docs, test) and mark each category that
does not apply "Not applicable". "Not applicable" never counts as passed — it means unchecked.
Zero findings is a valid result: never invent one to show work.

**Output format:**

```
Pre-Landing Review: N issues (X critical, Y informational)
Gate edits: <N — file:line each, with its disposition> | none

**AUTO-FIXED:**
- [file:line] Problem → fix applied

**NEEDS INPUT:**
- [file:line] Problem description
  Recommended fix: suggested fix
```

If no issues found: `Pre-Landing Review: No issues found.`

Be terse. For each issue: one line describing the problem, one line with the fix. No preamble, no summaries, no "looks good overall."

---

## Review Categories

### Pass 1 — CRITICAL

#### SQL & Data Safety
- String interpolation in SQL (even if values are `.to_i`/`.to_f` — use parameterized queries (Rails: sanitize_sql_array/Arel; Node: prepared statements; Python: parameterized queries))
- TOCTOU races: check-then-set patterns that should be atomic `WHERE` + `update_all`
- Bypassing model validations for direct DB writes (Rails: update_column; Django: QuerySet.update(); Prisma: raw queries)
- N+1 queries: Missing eager loading (Rails: .includes(); SQLAlchemy: joinedload(); Prisma: include) for associations used in loops/views

#### Race Conditions & Concurrency
- Read-check-write without uniqueness constraint or catch duplicate key error and retry (e.g., `where(hash:).first` then `save!` without handling concurrent insert)
- find-or-create without unique DB index — concurrent calls can create duplicates
- Status transitions that don't use atomic `WHERE old_status = ? UPDATE SET new_status` — concurrent updates can skip or double-apply transitions
- Unsafe HTML rendering (Rails: .html_safe/raw(); React: dangerouslySetInnerHTML; Vue: v-html; Django: |safe/mark_safe) on user-controlled data (XSS)

#### LLM Output Trust Boundary
- LLM-generated values (emails, URLs, names) written to DB or passed to mailers without format validation. Add lightweight guards (`EMAIL_REGEXP`, `URI.parse`, `.strip`) before persisting.
- Structured tool output (arrays, hashes) accepted without type/shape checks before database writes.
- LLM-generated URLs fetched without allowlist — SSRF risk if URL points to internal network (Python: `urllib.parse.urlparse` → check hostname against blocklist before `requests.get`/`httpx.get`)
- LLM output stored in knowledge bases or vector DBs without sanitization — stored prompt injection risk
- Tool use required only by prompt text ("always call `lookup_order` before answering") with nothing in code that checks a tool call happened — the model can answer from its own guess and the reply looks normal. Enforce it in the loop: reject or retry a final answer that arrives without the required `tool_use`, or force it with `tool_choice`. Probe: `rg -n 'must (call|use).*tool|always call|required.*tool' --glob '!*.lock'` then `rg -n 'tool_choice|tool_use|toolCall|tool_calls'` to see whether anything enforces it.
- Hidden second LLM pass — a repair, fallback, re-prompt or summarize call that rewrites the answer after the main turn and before delivery, with no contract on what it may change. The user sees text the reviewed prompt never produced. Each extra pass needs a named purpose, a bounded input and a log line; a silent fallback to a different model or prompt is a finding. Probe: `rg -n 'fallback|retry.*llm|repair.*prompt|re-?prompt|summari[sz]e.*(llm|model)' --type py --type ts` and every `messages.create`/`converse`/`invoke_model`/`chat.completions.create`/`llm.invoke` outside the main agent loop: `rg -n 'messages\.create|converse(_stream)?\(|invoke_model|chat\.completions\.create|\.invoke\(' --type py --type ts`.
- Memory poisoning — the agent's own output, reasoning or monologue admitted into persistent memory, a knowledge base or a facts store with the same weight as a user statement or correction. A wrong answer then persists and is retrieved as truth next session, and a later user correction loses to it. Admission must record the source (user / tool result / model) and rank model-authored entries below user corrections, or not store them at all. Probe: `rg -n 'memory.*(admit|add|save|store|write|upsert)|long.?term.*update|persist.*memory|add_fact|remember\(' --type py --type ts` and trace what text reaches each write.

#### Production Failure Modes
Contextual blockers: each one is a finding only when the code path the diff touches shows it, and the finding cites `file:line` for both the defect and the place the bad result is consumed. Migration rollback is not covered here (see `specialists/data-migration.md`).
- Webhook or payment handler not idempotent to duplicate or reordered delivery — providers retry and reorder events, so a handler with no event-id dedup (a processed-events table or a unique key on the event id) and no state guard on the transition (`UPDATE ... WHERE status = ?` from the expected prior state) double-charges, double-ships or moves an order backwards. Probe: `rg -n '@(app|router)\.post\(.*webhook|def \w*webhook|construct_?[eE]vent|webhooks?\.(on|handle)' --type py --type ts` then read each handler for the dedup and the guarded transition.
- A new required env var read lazily inside a request handler instead of validated at startup — the deploy goes green and the first real request fails. Required configuration should fail fast at startup (a settings object or an explicit check at boot). Probe: `rg -n 'os\.environ\[|os\.getenv\(|process\.env\.[A-Z_]+' --type py --type ts` and check whether the read sits inside a handler body.
- A retry wrapper around a write with no idempotency key — a timeout after the write landed retries into a duplicate charge, email or record. A retried create, send or charge passes an idempotency key the receiver dedups on, or the write is made idempotent. Probe: `rg -n '@retry|retry\(|tenacity|backoff\.on_exception|pRetry|withRetry' --type py --type ts` and read what each wrapped call writes.
- A gate where a timeout, parse error or empty result reads as pass — `|| true` on a check, `continue-on-error` on a required step, an empty findings list from a failed run treated as "no findings". A gate that could not run is "unavailable", never green. Probe: `rg -n '\|\| (true|:)( |$)|continue-on-error: *true' --glob '*.sh' --glob '*.yml' --glob '*.yaml'`.
- Loosened acceptance — a validator, schema, parser or status check widened so new inputs pass, while unchanged consumers still assume the old shape. Read each consumer of the widened value.
- Data repair that is implicit — a backfill or fixup must be an explicit command, preview-first (a dry run printing what will change), and unreachable from upgrade, migration or startup paths.
- A fallback default that hides a failure — `.catch(() => [])`, `except Exception: return {}`, `x or {}` — where the empty value is then consumed as a successful result (rendered as "no items", returned with `ok: true`, written back as the current state). Probe: `rg -n '\.catch\(\(\) => (\[\]|\{\}|null)\)|except (Exception|BaseException)?:|or \{\}' --type py --type ts` and follow the value to its consumer. An intentional empty contract is not a finding: when the empty value is documented as the answer for that failure, logged at the catch, or covered by a test asserting it, leave it alone.

#### Gate integrity
A change that makes a check easier to pass instead of making the code pass it. Run these over the
test, CI and config hunks of the diff (`git diff <base> -- <paths> | <probe>`); each hit is a
finding unless the diff states why. Covers removed or disabled tests (`.skip`/`.only`, `xit`,
`xdescribe`, `@pytest.mark.skip`, `t.Skip`, `#[ignore]`, `@Disabled`; deleted test files from
`git diff --diff-filter=D --name-only <base>`), lint silencing (`eslint-disable`, `@ts-ignore`,
`# noqa`, `nolint`), CI weakening (`continue-on-error`, `allow_failure`, `[skip ci]`,
`--no-verify`), a diff that raises a timing bound or adds a retry to make a flake pass, a lowered
threshold, a snapshot regenerated without its test changing, and an exception newly swallowed.
- Disabled tests: `grep -En '^\+.*(\.(skip|only)\(|(^|[^[:alnum:]_])(xit|xdescribe|fdescribe)\(|@pytest\.mark\.(skip|xfail)|t\.Skip\(|#\[ignore\]|@Disabled)'`
- Silenced linters: `grep -En '^\+.*(eslint-disable|@ts-(ignore|nocheck)|#[[:space:]]*noqa|//[[:space:]]*nolint|type:[[:space:]]*ignore)'`
- Weakened CI: `grep -En '^\+.*(continue-on-error:[[:space:]]*true|allow_failure:[[:space:]]*true|\[skip ci\]|--no-verify|\|\|[[:space:]]*true)'`
- Raised bounds, compare the `-` and `+` lines: `grep -En '^[-+].*(timeout|retries|retry|threshold|min_?score|coverage)[^=:]*[:=][[:space:]]*[0-9]'`
- Removed assertions: `grep -En '^-.*(expect\(|assert|should)'`

Gate integrity findings are always ASK, never AUTO-FIX, with four options: Restore the gate,
Keep-justified (the stated reason holds), Keep-other (the user's own reason, recorded), Leave open
(reported, unresolved). A spawned or headless run cannot ask: it reports them as Leave open.

#### Shell Injection (Python-specific)
- `subprocess.run()` / `subprocess.call()` / `subprocess.Popen()` with `shell=True` AND f-string/`.format()` interpolation in the command string — use argument arrays instead
- `os.system()` with variable interpolation — replace with `subprocess.run()` using argument arrays
- `eval()` / `exec()` on LLM-generated code without sandboxing

#### Enum & Value Completeness
When the diff introduces a new enum value, status string, tier name, or type constant:
- **Trace it through every consumer.** Read (don't just grep — READ) each file that switches on, filters by, or displays that value. If any consumer doesn't handle the new value, flag it. Common miss: adding a value to the frontend dropdown but the backend model/compute method doesn't persist it.
- **Check allowlists/filter arrays.** Search for arrays or `%w[]` lists containing sibling values (e.g., if adding "revise" to tiers, find every `%w[quick lfg mega]` and verify "revise" is included where needed).
- **Check `case`/`if-elsif` chains.** If existing code branches on the enum, does the new value fall through to a wrong default?
- **State machines:** build the kind × owner action matrix — each kind or state against each actor that can act on it — and check that every cell is handled and has a test.
To do this: use Grep to find all references to the sibling values (e.g., grep for "lfg" or "mega" to find all tier consumers). Read each match. This step requires reading code OUTSIDE the diff.

### Pass 2 — INFORMATIONAL

#### Async/Sync Mixing (Python-specific)
- Synchronous `subprocess.run()`, `open()`, `requests.get()` inside `async def` endpoints — blocks the event loop. Use `asyncio.to_thread()`, `aiofiles`, or `httpx.AsyncClient` instead.
- `time.sleep()` inside async functions — use `asyncio.sleep()`
- Sync DB calls in async context without `run_in_executor()` wrapping

#### Column/Field Name Safety
- Verify column names in ORM queries (`.select()`, `.eq()`, `.gte()`, `.order()`) against actual DB schema — wrong column names silently return empty results or throw swallowed errors
- Check `.get()` calls on query results use the column name that was actually selected
- Cross-reference with schema documentation when available

#### Dead Code & Consistency (version/changelog only — other items handled by maintainability specialist)
- Version mismatch between PR title and VERSION/CHANGELOG files
- CHANGELOG entries that describe changes inaccurately (e.g., "changed from X to Y" when X never existed)

#### LLM Prompt Issues
- 0-indexed lists in prompts (LLMs reliably return 1-indexed)
- Prompt text listing available tools/capabilities that don't match what's actually wired up in the `tool_classes`/`tools` array
- Word/token limits stated in multiple places that could drift
- The same facts fed to the model through more than one channel — system prompt, replayed history and retrieved memory — so a stale copy in one channel contradicts the corrected copy in another and the token bill grows every turn. Pick one source per fact. Probe: find where the system prompt, history and retrieval results are assembled (`rg -n 'system_prompt|SYSTEM_PROMPT|messages\s*=|retrieve' --type py --type ts`) and check the same block is not added twice.

#### Completeness Gaps
- Shortcut implementations where the complete version would cost <30 minutes CC time (e.g., partial enum handling, incomplete error paths, missing edge cases that are straightforward to add)
- Options presented with only human-team effort estimates — should show both human and Claude Code + vibestack time
- Test coverage gaps where adding the missing tests is a "lake" not an "ocean" (e.g., missing negative-path tests, missing edge case tests that mirror happy-path structure)
- Features implemented at 80-90% when 100% is achievable with modest additional code

#### Test Reliability
- Timing-dependent assertions (sleeps, tight waits, wall-clock comparisons) and keyboard-count loops (pressing Tab or an arrow key N times to reach an element) — wait on the condition, select by role or label

#### Repo Conventions & Platform Fit
- New code that ignores a convention the repo documents (CONTRIBUTING, CLAUDE.md, lint or formatter config) or adds a second pattern where the repo already has one
- Platform fit: GNU-only shell flags in a repo that runs on macOS, a dependency the platform already covers, paths that assume one OS

#### Time Window Safety
- Date-key lookups that assume "today" covers 24h — report at 8am PT only sees midnight→8am under today's key
- Mismatched time windows between related features — one uses hourly buckets, another uses daily keys for the same data

#### Type Coercion at Boundaries
- Values crossing Ruby→JSON→JS boundaries where type could change (numeric vs string) — hash/digest inputs must normalize types
- Hash/digest inputs that don't call `.to_s` or equivalent before serialization — `{ cores: 8 }` vs `{ cores: "8" }` produce different hashes

#### View/Frontend
- Inline `<style>` blocks in partials (re-parsed every render)
- O(n*m) lookups in views (`Array#find` in a loop instead of `index_by` hash)
- Ruby-side `.select{}` filtering on DB results that could be a `WHERE` clause (unless intentionally avoiding leading-wildcard `LIKE`)

#### Distribution & CI/CD Pipeline
- CI/CD workflow changes (`.github/workflows/`): verify build tool versions match project requirements, artifact names/paths are correct, secrets use `${{ secrets.X }}` not hardcoded values
- New artifact types (CLI binary, library, package): verify a publish/release workflow exists and targets correct platforms
- Cross-platform builds: verify CI matrix covers all target OS/arch combinations, or documents which are untested
- Version tag format consistency: `v1.2.3` vs `1.2.3` — must match across VERSION file, git tags, and publish scripts
- Publish step idempotency: re-running the publish workflow should not fail (e.g., `gh release delete` before `gh release create`)
- CI shell steps run in strict mode (`set -euo pipefail`); third-party actions are pinned to a tag, and to a commit SHA when the job holds secrets

**DO NOT flag:**
- Web services with existing auto-deploy pipelines (Docker build + K8s deploy)
- Internal tools not distributed outside the team
- Test-only CI changes (adding test steps, not publish steps)

---

## Sideways sweep (every finding)

For each finding, grep the same pattern at every other ingress, command and call site doing the
same job — sibling handlers, the other subcommands, the twin copy in another file — and rate the
finding on the worst sibling, listing the siblings checked in `evidence`.

Forced-CRITICAL classes are CRITICAL whatever pass found them, and a prior Skip never suppresses
them: data loss; trust-boundary bypass; uncapped spend (a paid call with no cap);
a cache in front of a guarded call (it serves results past the auth or limit check); a static→dynamic import that
loses registrations; a parity twin left unchanged (one copy fixed, its twin not); a pool query
inside a caller's transaction (it runs outside the transaction, or deadlocks).

---

## Severity Classification

The tree below sets where a category is checked, not the ceiling of its findings. A finding that passes the four-part evidence gate in `blocker-gate.md` (exact `path:line`, verbatim quote checked on disk, reachable trigger and trace, callers and guards read) is CRITICAL whichever pass found it: never downgrade a verified bug to INFORMATIONAL because its category sits in Pass 2. INFORMATIONAL is for non-defects only.

```
CRITICAL (highest severity):      INFORMATIONAL (main agent):      SPECIALIST (parallel subagents):
├─ SQL & Data Safety              ├─ Async/Sync Mixing             ├─ Testing specialist
├─ Race Conditions & Concurrency  ├─ Column/Field Name Safety      ├─ Maintainability specialist
├─ LLM Output Trust Boundary      ├─ Dead Code (version only)      ├─ Security specialist
├─ Production Failure Modes       ├─ LLM Prompt Issues             ├─ Performance specialist
├─ Gate Integrity                 ├─ Completeness Gaps             ├─ Data Migration specialist
├─ Shell Injection                ├─ Test Reliability              ├─ API Contract specialist
└─ Enum & Value Completeness      ├─ Repo Conventions & Platform   ├─ Targeted (money/gate/auth)
                                   ├─ Time Window Safety            └─ Red Team (conditional)
                                   ├─ Type Coercion at Boundaries
                                   ├─ View/Frontend
                                   └─ Distribution & CI/CD Pipeline

Severity glossary: blocker = must fix before merge (CRITICAL); should = fix in this PR
(INFORMATIONAL); nit = optional, reported as a note. When fixes grow, cut fix growth first:
a fix larger than the defect it closes is deferred, not expanded.

All findings are actioned via Fix-First Review. Severity determines
presentation order and classification of AUTO-FIX vs ASK — critical
findings lean toward ASK (they're riskier), informational findings
lean toward AUTO-FIX (they're more mechanical).
```

---

## Fix-First Heuristic

This heuristic is referenced by both `/review` and `/ship`. It determines whether
the agent auto-fixes a finding or asks the user.

```
AUTO-FIX (agent fixes without asking):     ASK (needs human judgment):
├─ Dead code / unused variables            ├─ Security (auth, XSS, injection)
├─ N+1 queries (missing eager loading)      ├─ Race conditions
├─ Stale comments contradicting code       ├─ Design decisions
├─ Magic numbers → named constants         ├─ Large fixes (>20 lines)
├─ Missing LLM output validation           ├─ Enum completeness
├─ Version/path mismatches                 ├─ Removing functionality
├─ Variables assigned but never read       └─ Anything changing user-visible
└─ Inline styles, O(n*m) view lookups        behavior
```

**Rule of thumb:** If the fix is mechanical and a senior engineer would apply it
without discussion, it's AUTO-FIX. If reasonable engineers could disagree about
the fix, it's ASK.

**Critical findings default toward ASK** (they're inherently riskier).
**Informational findings default toward AUTO-FIX** (they're more mechanical).

---

## Suppressions — DO NOT flag these

- "X is redundant with Y" when the redundancy is harmless and aids readability (e.g., `present?` redundant with `length > 20`)
- "Add a comment explaining why this threshold/constant was chosen" — thresholds change during tuning, comments rot
- "This assertion could be tighter" when the assertion already covers the behavior
- Suggesting consistency-only changes (wrapping a value in a conditional to match how another constant is guarded)
- "Regex doesn't handle edge case X" when the input is constrained and X never occurs in practice
- "Test exercises multiple guards simultaneously" — that's fine, tests don't need to isolate every guard
- Eval threshold changes (max_actionable, min scores) — code-quality comments on the tuned value (naming, "explain this number"); a lowered threshold is still a Gate integrity finding
- Error handling a framework owns (a route handler that lets the framework's error middleware respond)
- A long switch that is exhaustive over its enum — length is not a defect
- A null check the type system already narrowed away
- `Math.random` (or `random.random`) used for something that is not security-sensitive
- Harmless no-ops (e.g., `.reject` on an element that's never in the array)
- ANYTHING already addressed in the diff you're reviewing — read the FULL diff before commenting
- A gap the diff itself acknowledges as accepted debt and backs by a decision recorded in the ledger — that is a call someone made with a rationale, not a Completeness Gap. **Verify before honoring it:** search the ledger for the decision itself, not for an id — `"${VIBESTACK_HOME:-$HOME/.vibestack}/bin/vibe-decision-search" --query "<a distinctive phrase from the claimed decision>"` matches on decision and rationale text, and never on the id, so querying an id always comes back empty and would suppress nothing. Read the returned entries and judge whether one actually covers this gap. Nothing matching, or nothing on point, means the comment in the diff is a justification someone wrote rather than a decision anyone recorded — flag the gap normally and say so.
