# Digital Twin Contract Honesty, PII Projection & Parity Refresh

Deferred reference for `/digital-twin`. Read when bundling OpenAPI contracts offline, projecting cassettes safely, writing `no_claim` scope limits, or configuring scheduled sandbox parity verification.

## 1. Bundling Offline Contracts (No Network `$ref`s)

- Commit every contract manifest under a repo-relative path such as `tests/contracts/<service>/`.
- Dereference external `$ref` URLs before committing so validation runs with zero network access.
- Keep contract files regular single-link files inside the repository root (no symlinks, no `..`, no backslashes).
- Editing a pinned contract changes the tree, so the `vibe-evidence` check reports `NOT READY`; rerun the suite so runtime wire behavior is re-tested against the updated contract.

## 2. Synthetic & Allowlist-Projected Cassettes (Zero PII, Zero Live Keys)

Never check in scrubbed production dumps — benign personal text (names, notes, ticket descriptions, emails) bypasses regex scrubbers.

1. **Generate only from synthetic/sandbox accounts:** Refuse any recording session whose credentials match live prefixes (`sk_live_`, `rk_live_`, `pk_live_`, production OAuth tokens).
2. **Pre-write allowlist projection:** Before writing any cassette to `tests/contracts/`, project responses through an explicit per-route field allowlist (keeping status, protocol headers, schema shape, and synthetic IDs; dropping free-text customer fields, emails, IPs, and auth headers).
3. **Verify zero secrets:** before committing a cassette, search it for the live prefixes above, `Authorization` and `Cookie` headers, and email addresses. Any hit means the projection is wrong: fix the allowlist and re-record; never hand-edit the hit out.

## 3. Semantic vs Shape `no_claim` Checklist

Every twin report requires a non-empty `no_claim` string naming what the local twin does **not** prove; an empty one means the report is unfinished. Check these four drift classes explicitly:

1. **Unannounced upstream schema or error-code changes** (new required parameters, renamed error reasons).
2. **Undocumented provider prose conventions** (for example client code parsing English error text instead of standard HTTP headers like `Retry-After`).
3. **Edge transport mechanics** (real TLS SNI/ALPN, HTTP/2 GOAWAY resets, corporate proxy timeouts, CDN chunking).
4. **Live account/provider policies** (3DS/Radar fraud scoring, hosted OAuth consent UI, per-org quota windows, production webhook retry timing, Amazon Connect contact flows, Lex intent matching, Bedrock model output and guardrails).

## 4. Separating `contract_parity` from `live_smoke`

- **`contract_parity`** proves wire-contract alignment for specific operations (e.g. `POST /v1/checkout/sessions`) and is established ONLY by:
  - `sandbox-refresh`: scheduled CI job running the contract suite against a provider sandbox account
  - `pact-broker`: Pact provider verification against the real service
  - `spec-diff`: automated diff against the provider published OpenAPI/JSON Schema release
- **`live_smoke`** (`canary` or `none`) records app-level health or user-flow smoke checks. It is tracked separately and NEVER counts as contract parity.
- Judge parity freshness from `checked_at` (stale after 14 days; a future timestamp is invalid) rather than trusting a self-claimed `status: "verified"`.

## 5. Scheduled Sandbox Contract-Refresh CI Pattern

Run a nightly or weekly scheduled workflow (never blocking offline PR loops) that:

1. Fetches or verifies pinned operations in `tests/contracts/<service>/` against a sandbox account or upstream OpenAPI release.
2. Emits a parity JSON file:
   ```json
   {
     "stripe": {
       "status": "verified",
       "operations_verified": ["POST /v1/checkout/sessions"],
       "upstream_api_version": "2026-10-28",
       "checked_at": "2026-12-02T18:00:00Z",
       "source": "sandbox-refresh",
       "evidence_sha256": "<sha256-of-sandbox-check-log>"
     }
   }
   ```
3. Stores the parity file as a CI artifact; the twin report quotes its `checked_at`.
