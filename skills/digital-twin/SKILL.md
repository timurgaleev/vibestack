---
name: digital-twin
description: |
  Integration-test external APIs, webhooks and AWS calls without live keys, via contract-checked loopback fakes.
allowed-tools:
  - Bash
  - Read
  - Edit
  - Write
  - Grep
  - Glob
triggers:
  - digital twin
  - e2e test for api
  - tests without a live key
  - e2e test a webhook twin
  - end-to-end test a webhook fake
  - integration test a lambda without live keys
---

If this session was compacted, the copy of this skill in context may be cut off.
Read `${CLAUDE_SKILL_DIR}/SKILL.md` from disk and resume at the step you are on.

# /digital-twin — Contract-Backed Headless E2E & Local Service Fakes

Build deterministic headless E2E tests for external APIs, webhooks, OAuth, billing, email, queues, and workers using contract-checked local HTTP fakes ("digital twins").

**Required Completion Gate (Non-Optional):** Do NOT claim a digital-twin E2E task complete until the twin suite ran through `vibe-evidence` (Step 5) and the ledger check prints `READY at tree <hash>`. Report that line verbatim with the report in Step 6. Running `bun test`, `pytest`, `npm test`, or `go test` directly without `vibe-evidence` is incomplete.

## 1. Boundaries (What Stays Mandatory)

Use twins for **external-API, webhook, worker, and CLI boundaries** — never to replace unit tests or review:

- **Keep fast unit/invariant/security tests:** parsers, auth/privacy, path confinement, Unicode, concurrency, state machines, storage.
- **Assert observable external outcomes:** at-most-once debits, zero unauthorized sends, HMAC verification, retry idempotency.
- **Reject internal mock choreography:** never assert private helpers, call order, or debug logs.
- **Keep `/review` and thin live smoke:** twin runs supplement both and waive neither.

{{include lib/snippets/test-value-bar.md}}

## 2. Boundary Support Matrix

| Surface | Local Digital Twin Coverage | Still Needs Sandbox / Browser Check |
|---|---|---|
| REST/GraphQL wire requests & headers | Strong (status, auth, form/JSON, schema) | Upstream schema drift, live quotas |
| Signed webhooks, replay & idempotency | Strong (HMAC, duplicates, reordering) | Production TLS, live retry timing |
| Rate limits (`429`), `Retry-After`, retries | Strong (fault injection & backoff) | Real provider rate-limit tiers |
| Hosted OAuth UI, 3DS, redirects, TLS, fraud | Not covered (declare in `no_claim`) | Thin sandbox, browser, or live smoke |
| Amazon Connect contact flows, Lex intent matching, Bedrock model output | Not covered (declare in `no_claim`; do not fake their behavior) | Thin live smoke in a sandbox account |

## 3. Tool-Selection Router (Buy Before Build)

1. **Tier 1 — Official simulator:** LocalStack, moto (in-process `mock_aws` or `moto_server`) and `sam local invoke` / `sam local start-api` for Lambda handlers and AWS calls; `stripe-mock`, Supabase/Firebase emulators. Stripe CLI `trigger`/`listen` log in to a real test-mode account, so they belong in the live smoke, not here.
2. **Tier 2 — Spec-driven proxy:** Prism, WireMock, Microcks, or Pact with a pinned spec under `tests/contracts/<service>/`.
3. **Tier 3 — Synthetic cassettes:** MSW, Polly.js, or vcrpy for read-heavy APIs; synthetic keys only (refuse `sk_live_*`) with allowlist PII projection.
4. **Tier 4 — Lightweight local HTTP twin:** Minimal local server for stateful, HMAC webhook, or fault-injection gaps.

Amazon Connect, Lex and Bedrock have no simulator that reproduces their behavior. Stub them at your own client seam only to exercise wiring, and name them in `no_claim`; never present a hand-written Lex or Bedrock response as evidence that the bot or the model behaves that way.

Read on demand (do not preload both):
- Provider recipes, RFC 9457: `${CLAUDE_SKILL_DIR:-$HOME/.claude/skills/digital-twin}/references/tool-recipes.md`
- Offline `$ref` bundling, PII projection, `no_claim`, parity refresh: `${CLAUDE_SKILL_DIR:-$HOME/.claude/skills/digital-twin}/references/contract-honesty.md`

## 4. Mandatory Twin Engineering & Safety Rules

1. **Loopback-only `BASE_URL` (fail closed):** Wire twins via `BASE_URL` env vars (`AWS_ENDPOINT_URL` / `endpoint_url` for AWS SDKs) or injected transport; the production client fails closed unless the override is plain `http://` loopback (`127.0.0.1`, `localhost`, `[::1]`, no credentials). Scope the check to the override the tests use; a production setting for a regional or self-hosted endpoint is a separate variable with its own validation. Patching a module constant in the test is not a guard: a test that skips its setup then reaches the live host. Turn off automatic redirects in the client under test, or check each redirect target against the same rule. Add one test that a non-loopback override is rejected before any request, and make the suite fail before its first scenario when the twin endpoint variable is unset.
2. **Ephemeral `127.0.0.1:0` port & response-time clock:** Bind `127.0.0.1:0`, print `TWIN_READY service=<s> url=<u>`, set an idle-exit timer, and compute `Retry-After` **at response time**, as integer seconds or an HTTP-date rounded up to the next whole second (`new Date(Math.ceil((Date.now() + deltaMs) / 1000) * 1000).toUTCString()`; plain `toUTCString()` truncates and can advertise a retry that is already due).
3. **Strict contracts & RFC 9457:** Validate against `tests/contracts/<service>/`; return `422` (schema) or `501` (unknown route) as `application/problem+json` (`type`, `title`, `status`, `detail`, `pointer`, `fix`).
4. **Outbound isolation:** Synthetic credentials: a placeholder in the provider's test format (`sk_test_twin`) that no account issued; refuse `sk_live_*` and any real test-mode key. Plus runner-scoped outbound isolation (a network-less container, `unshare -n`, or a deny-all egress rule in CI); when the runner cannot block egress, `no_claim` says outbound calls were not blocked.
5. **Observed use:** Each twin counts the requests it served (or, for a twin that delivers webhooks, the deliveries it sent, with the app's receipt asserted at its boundary), and every scenario asserts its own delta (count before and after the scenario, never the running total): at least 1 for each service it claims, exactly 0 where the scenario proves nothing was sent. A suite that never reached the twin proves nothing about it.

Rules 2, 3 and 5 are written for a twin that listens on a port you run (Tier 2, a server-replayed cassette, Tier 4). A Tier 1 simulator keeps its own lifecycle and validation, and an in-process fake (moto `mock_aws`, `sam local invoke`, MSW, Polly.js, vcrpy) has no port or served count: each scenario asserts what the fake recorded or the state the call left behind (the matched interceptor requests, the S3 object, the queued message, the invocation result), and `no_claim` names what the simulator does not check against `tests/contracts/<service>/`.

## 5. Required Verification — Run the Suite Through `vibe-evidence`

Stage every new file the suite runs first (`git add` the twins, contracts, tests and any new source they import): the tree hash covers tracked files only, so a READY over untracked files proves nothing. Run the twin suite once through the evidence ledger, with the exact command as ONE single-quoted string (replace `<test command>` with `pytest tests/e2e`, `npm test`, `go test ./...`, etc.). Pipe neither the run line nor the test command: a piped run line leaves `$?` holding the last stage's status, and where bash is missing the ledger runs the command through `sh`, which may lack pipefail, so `pytest | tee log` can record a pass for a failing suite. Keep a log with a plain `> file` redirect inside the command instead.

```bash
_EV=${VIBESTACK_HOME:-$HOME/.vibestack}/bin/vibe-evidence
"$_EV" run --skill digital-twin --label twins -- '<test command>'
echo "TWINS_EXIT=$?"
```

If `vibe-evidence` itself was not found, stop and report it: this gate proves the result from the ledger, and without it there is nothing to prove. Only `TWINS_EXIT=0` is green. Then finish from the ledger, without re-running, using the same command string:

```bash
_EV=${VIBESTACK_HOME:-$HOME/.vibestack}/bin/vibe-evidence
TREE_NOW=$("${VIBESTACK_HOME:-$HOME/.vibestack}/bin/vibe-tree-hash" 2>/dev/null || echo unknown)
if "$_EV" check --skill digital-twin --label twins --expect-cmd '<test command>'; then echo "READY at tree $TREE_NOW"; else echo "NOT READY"; fi
```

An edit after the run makes it `NOT READY`: run the suite again rather than claiming it.

## 6. Report

```
DIGITAL TWIN REPORT
Services:  <service> — tier <1-4> (<tool>), contract <tests/contracts/... | none>, requests observed <n>
Scenarios: <id> pass|fail, one per line
Guard:     <file:line> rejects a non-loopback override (test: <name>)
no_claim:  <what the twins do not prove: schema drift, TLS, hosted UI, live quotas, Connect/Lex/Bedrock behavior>
Live smoke: <sandbox check that still has to run | none>
Evidence:  READY at tree <hash> | NOT READY
```

`no_claim` is never empty: a twin that claims to prove everything is unlabelled, and a reader will take it for the live service.
