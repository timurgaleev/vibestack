# Agent Skills Spec Compatibility Audit

**Generated:** 2026-05-09 (Day 0 Track A of v1.4.0 multi-target install)
**Track B verified:** 2026-05-09 (Cursor 2026.05.07-42ddaca, Kiro CLI 2.2.2)
**Skills audited:** 63. `/spec` reads the Claude-Code `CLAUDE_PLAN_FILE` env var for plan-mode detection and degrades to "inactive" when absent.
**Spec reference:** [agentskills.io/specification](https://agentskills.io/specification)

This audit verifies vibestack's 63 skills against the Agent Skills open standard,
which Claude Code, Cursor (`~/.cursor/skills/`), and Kiro (`~/.kiro/skills/`) all
implement. The spec standardizes the SKILL.md **file shape** — frontmatter +
markdown body. It does **not** standardize runtime behavior (hooks, env vars,
tool permissions, invocation semantics).

**Codex CLI** joined the default install set after v1.32.3, at
`~/.agents/skills/` (user) and `.agents/skills` (repo) — its documented scopes.
It reads the same file shape, so Track A below applies unchanged. Its runtime
column is **not** in the per-skill table: Track B has never been run against
Codex, so treat hook-bearing and `${CLAUDE_SKILL_DIR}`-dependent skills there as
unverified — the caveat Cursor/Kiro carried before their own Track B pass. Two
Codex-specific unknowns: invocation is `$name` inside a message, or implicit from
the `description`, rather than `/name`,
and Codex caps its initial skill list at 2% of the context window (or 8,000
chars), shortening descriptions and possibly omitting skills beyond that — with
63 skills, some may not surface in the initial list.

**Codex hooks (careful, freeze, guard) — verified live on codex-cli 0.172.0.**
The configuration payload ships `~/.codex/hooks.json`: `PreToolUse` on `Bash`
runs `check-careful.sh`, and on `apply_patch` runs `check-freeze.sh`, both from
`~/.agents/skills/<skill>/bin/` with `VIBESTACK_HOOK_HOST=codex`. What the live
run showed, and what the hooks do about it:

- Codex reads only `hookSpecificOutput`. Output carrying any other key (the flat
  Copilot copy) is a failed hook and the tool runs, so in Codex mode the hooks
  print the nested deny alone. `{}` is a clean allow.
- Codex has no `ask`. A command `/careful` would ask about is denied, with a
  reason telling the model to stop and ask the user, who can run it with `!`.
  This holds in `codex exec` too; our own Codex reviews run read-only and were
  not blocked.
- The `apply_patch` payload is `tool_input.command` holding the patch text, plus
  the session `cwd`. `check-freeze.sh` checks every path in the `Add File`,
  `Update File`, `Delete File` and `Move to` headers, relative to that `cwd`,
  and denies a patch it cannot read while a boundary is set.
- Codex runs a hook only after the user trusts it (startup prompt or `/hooks`);
  an untrusted hook is skipped silently. Tier there: careful full, freeze full
  for `apply_patch` (shell writes are not checked), guard full.

**GitHub Copilot CLI** is the fifth target, at `${COPILOT_HOME:-~/.copilot}/skills/`
(user) and `.github/skills` (repo, its highest-priority project location). It
reads the same file shape — unknown frontmatter fields such as `triggers:` and
`hooks:` load silently — and invokes skills as `/name`, so there is no `$name`
form to learn. Its runtime column is not in the per-skill table either; Track B
has not been run against it. What differs:

- **Hooks are user-level, not skill-scoped.** The `hooks:` frontmatter is inert.
  The configuration payload ships `~/.copilot/hooks/vibestack.json`, which runs
  `check-careful.sh` on `Bash` and `check-freeze.sh` on `Edit|Write` for every
  session — so with the payload installed `careful` is **always on** under
  Copilot, and `freeze` enforces whenever its boundary file exists. Without
  `--with-config` the three hook-bearing skills are instruction-only. A hook
  script crash is a deny there; a hook timeout fails open.
- **`allowed-tools` is not translated.** The Claude tool names are left as
  written; whether Copilot maps them to its own tools is unverified, and the
  worst case is a permission prompt where Claude Code would pre-approve.
- **A Codex-only install already reaches Copilot**, which also reads
  `~/.agents/skills` when `COPILOT_HOME` is unset. With both targets installed,
  `~/.copilot/skills` wins by name and each skill lists once.

**Track A (file-shape spec compliance)** is below. **Track B (per-target runtime
verification)** has been completed empirically against installed Cursor and Kiro;
results are in the new "Track B — Empirical Verification" section near the end.

## Summary

| Audit dimension | Pass/Fail | Skills affected |
|---|---|---|
| Required `name` field present | 63/63 PASS | — |
| `name` matches directory basename | 63/63 PASS | — |
| Required `description` field present | 63/63 PASS | — |
| Description ≤ 1024 chars (spec limit) | 63/63 PASS | — |
| YAML frontmatter parseable | 63/63 PASS | — |
| Skills with `hooks:` (Claude-Code-specific) | 4 skills | careful, freeze, guard, investigate |
| Skills using `${CLAUDE_SKILL_DIR}` substitution | 63 skills | Every skill: each `SKILL.md` opens with the compaction re-anchor note, which names `${CLAUDE_SKILL_DIR}/SKILL.md`. Beyond that note, 36 reach files through the token: address-pr-review, autoplan, benchmark, browse, canary, careful, connect-chrome, design-consultation, design-html, design-review, design-shotgun, devex-review, diagram, digital-twin, document-release, freeze, guard, investigate, land-and-deploy, make-pdf, office-hours, open-browser, pair-agent, plan-ceo-review, plan-devex-review, plan-eng-review, qa, qa-only, review, scrape, setup-browser-cookies, ship, skillify, telegram, unfreeze, vibe. Twenty-four of those carry it for a path in their own SKILL.md (the plan reviews and `autoplan` read sibling skills through it, `review` its checklists and specialists, `document-release` the review skill's TODOS format, `vibe` resolves its skills index, `open-browser` its bundled extension, `diagram` its offline renderer, `digital-twin` its references, `skillify` the browse launcher, `unfreeze` the freeze skill's state script, `address-pr-review` and `telegram` their own `bin/` scripts); the other 12 inherit it from the `browse-detect` / `browse-setup` snippets' `../browse/bin/vibe-browse` reference. |
| Skills reading `CLAUDE_PLAN_FILE` (Claude-Code plan-mode) | 1 skill | spec (degrades to "inactive" when unset) |
| Skills needing the full browse daemon | 4 skills | browse family: browse, open-browser, pair-agent, setup-browser-cookies. The daemon source ships under `browse/` and `./install` prepares it; it runs on bun and fetches Chromium on first use. **NOTE:** `design-review` now uses the **bundled** stateless Playwright shim (`skills/browse/runtime/vibe-browse.mjs`, needs Node ≥18; self-installs Chromium on first use). It degrades to text-only if Node/Playwright is absent, so it is not counted here. |
| Skills using `Agent` tool (Claude-specific subagent dispatch) | ~15 skills | autoplan, cso, design-*, etc. |
| Skills using `AskUserQuestion` (Claude-specific) | ~63 skills | most of the pack |
| Skills with `disable-model-invocation: true` (typed-only) | 1 skill | vibe-upgrade. Claude Code honors the key; Codex and Kiro ignore it, so there the model can still invoke it, and the `/vibe` router's "type `/name`" row is the remaining guard. land-and-deploy runs on an explicit request to land a specific PR; its own readiness gate asks before the merge. |

The `${CLAUDE_SKILL_DIR}` row above and the matrix column below are derived
mechanically rather than hand-maintained — the token often arrives through an
`{{include}}`d snippet, so it cannot be read off a skill's own source; regenerate
the list with the same sentinel-render probe `test/test-install-integration.sh`
uses. The matrix column leaves out the re-anchor note line, which every skill
carries (`test/test-skill-prefix.sh`); `test/test-config-skills-routing.sh`
checks the row's count:

```bash
tmp=$(mktemp -d)
for s in $(ls skills); do
  bin/vibe-render-skill --skill-dir /__probe__ "skills/$s/SKILL.md" "$tmp/$s.md" >/dev/null
  grep /__probe__ "$tmp/$s.md" | grep -qv '/__probe__/SKILL\.md' && echo "$s"
done
rm -rf "$tmp"
```

`./install` substitutes both `${CLAUDE_SKILL_DIR}` and its
`${CLAUDE_SKILL_DIR:-fallback}` form with the skill's concrete install path in
every target, so an installed skill does not depend on the host expanding it.

**Verdict:** All 63 skills are **spec-compliant for file shape**. Cross-target
install is safe to ship. **Behavioral parity is partial**, gated on Day 0 Track B
runtime verification (manual, requires Cursor/Kiro running on the user's machine).

## Per-skill compatibility matrix

| Skill | Hooks | `${CLAUDE_SKILL_DIR}` paths | `Agent` tool | Tier (claude / cursor / kiro) |
|---|---|---|---|---|
| address-pr-review | — | yes | — | full / full / full |
| agent-eval | — | — | — | full / full / full |
| ai-cost-guard | — | — | — | full / full / full |
| autoplan | — | yes | yes | full / instr-only / instr-only |
| aws-cost | — | — | — | full / full / full |
| bedrock-guardrails | — | — | — | full / full / full |
| benchmark | — | yes | — | full / full / full |
| browse | — | yes | — | full / full / full |
| canary | — | yes | — | full / full / full |
| careful | yes | yes | — | full / soft / soft (Track B verified 2026-05-09) |
| claude | — | — | — | full / full / full |
| codex | — | — | — | full / full / full |
| connect-chrome | — | yes | — | full / full / full |
| connect-review | — | — | — | full / full / full |
| context-restore | — | — | — | full / full / full |
| context-save | — | — | — | full / full / full |
| cso | — | — | yes | full / instr-only / instr-only |
| design-consultation | — | yes | yes | full / instr-only / instr-only |
| design-html | — | yes | yes | full / instr-only / instr-only |
| design-review | — | yes | yes | full / instr-only / instr-only |
| design-shotgun | — | yes | yes | full / instr-only / instr-only |
| devex-review | — | yes | — | full / full / full |
| diagram | — | yes | — | full / full / full |
| digital-twin | — | yes | — | full / full / full |
| document-generate | — | — | — | full / full / full |
| document-release | — | yes | yes | full / instr-only / instr-only |
| freeze | yes | yes | — | full / soft / soft (Track B verified 2026-05-09) |
| guard | yes | yes | — | full / soft / soft (Track B verified 2026-05-09) |
| health | — | — | — | full / full / full |
| iac-review | — | — | — | full / full / full |
| improve-arch | — | — | — | full / full / full |
| investigate | yes | yes | — | full / soft / soft (Track B verified 2026-05-09) |
| kb-review | — | — | — | full / full / full |
| land-and-deploy | — | yes | — | full / full / full (runs on `/land-and-deploy` or an explicit request to land a specific PR; its readiness gate asks before the merge) |
| landing-report | — | — | — | full / full / full |
| learn | — | — | — | full / full / full (`sync` needs memrain MCP; degrades to "not connected" without it) |
| make-pdf | — | yes | — | full / full / full |
| mcp-review | — | — | — | full / full / full |
| office-hours | — | yes | yes | full / instr-only / instr-only |
| open-browser | — | yes | — | full / full / full |
| pair-agent | — | yes | — | full / full / full |
| plan-ceo-review | — | yes | — | full / full / full |
| plan-design-review | — | — | — | full / full / full |
| plan-devex-review | — | yes | — | full / full / full |
| plan-eng-review | — | yes | — | full / full / full |
| plan-tune | — | — | — | full / full / full |
| pr-summary | — | — | — | full / full / full |
| qa | — | yes | — | full / full / full |
| qa-only | — | yes | — | full / full / full |
| retro | — | — | — | full / full / full |
| review | — | yes | — | full / full / full |
| scrape | — | yes | — | full / full / full |
| setup-browser-cookies | — | yes | — | full / full / full |
| setup-deploy | — | — | — | full / full / full |
| ship | — | yes (in body, not hook) | — | full / full / full |
| skillify | — | yes | — | full / full / full |
| spec | — | — | — | full / full / full |
| telegram | — | yes | — | full / full / full (needs `uv`; `voice` needs whisper + ffmpeg) |
| unfreeze | — | yes | — | full / full / full |
| unslop | — | — | — | full / full / full |
| vibe-upgrade | — | — | — | full / full / full (typed-only through `disable-model-invocation: true`; Codex and Kiro ignore the key, so there the skill can still be invoked by the model) |
| vibe-gc | — | — | — | full / full / full |
| vibe | — | yes | — | full / full / full |

**Tier legend:**
- **full**: file shape + behavior portable as designed
- **soft**: file installs, but `hooks:` enforcement degrades (LLM-instruction-following
  instead of OS-level interception). Pending Track B verification.
- **instr-only**: file installs and the body's instructions execute, but Claude-
  specific tools (`Agent`, `AskUserQuestion`) require the host agent to recognize
  them. Modern LLMs map these to equivalent native tools when possible; specific
  tool-call syntax may differ. No file changes needed in any target.

## Findings

### F1 — All 63 skills are spec-compliant on file shape (PASS)

Every skill has a parseable YAML frontmatter block, a required `name` matching
its directory basename, a required `description` under the spec's 1024-char
limit, and a markdown body. Cross-target install via `cp` (or symlink) is
guaranteed safe at the file-format layer.

### F2 — 4 skills use Claude Code's `hooks:` field (careful, freeze, guard, investigate)

Hook-bearing skills are the **only category** at risk of behavioral degradation
across targets. The `hooks:` frontmatter field tells Claude Code to invoke a
shell script at `PreToolUse` time. Cursor and Kiro may or may not honor this
field — the Agent Skills spec doesn't standardize it.

`careful` and `guard` register their command hook on two matchers, `Bash` and
`PowerShell` (Claude Code's shell on Windows), and the same script on `Edit` and
`Write` for gate-file edits. Outside Claude Code `careful`,
`freeze` and `guard` say in their bodies that they are instruction-only: nothing
intercepts the tool call, and the freeze boundary file is not enforced. The one
exception is Copilot CLI with the configuration payload installed, where the
user hook file above enforces both.

**Sub-finding F2a:** `guard` and `investigate` reuse the hook scripts of
`careful` and `freeze` respectively, via cross-skill `${CLAUDE_SKILL_DIR}/../`
paths. This works under Claude's per-skill directory layout but assumes the
sibling skill directory exists at runtime. Day 0 Track B must verify whether
Cursor and Kiro keep skills in per-skill directories (where the relative path
resolves) or in some other layout.

### F3 — every skill uses `${CLAUDE_SKILL_DIR}` substitution

All 63 name the token in the compaction re-anchor note at the top of their
`SKILL.md`. Beyond that note, 36 reach files through it. Twenty-four of those
name it for a path in their own SKILL.md: `careful`, `freeze`, `guard`
and `investigate` use it in `hooks:` commands; `address-pr-review`, `make-pdf`,
`ship` and `telegram` use it in their bodies to reach their own `bin/` and a
sibling skill's sub-doc; `autoplan` and the plan reviews read sibling skills,
`review` its checklists and specialists, `document-release` the review skill's
TODOS format, and `unfreeze` the freeze skill's state script; `browse`,
`design-html`, `pair-agent`, `setup-browser-cookies` and `skillify` use it to
reach the browse runtime directly; `diagram` resolves its vendored offline
renderer, `digital-twin` its references, `open-browser` its bundled extension,
and `vibe` its skills index. The
other 12 — `benchmark`, `canary`, `connect-chrome`, `design-consultation`,
`design-review`, `design-shotgun`, `devex-review`, `land-and-deploy`,
`office-hours`, `qa`, `qa-only`, `scrape` — name no path through the token
themselves; it reaches them through the `browse-detect` / `browse-setup` snippets they
`{{include}}`.

**Risk:** a host that neither substitutes nor exports `${CLAUDE_SKILL_DIR}`
would leave the hook commands and body references pointing at `/bin/...`.

**Mitigation:** `./install` renders every target with the token (and its
`${CLAUDE_SKILL_DIR:-fallback}` form) replaced by the skill's concrete install
path, so installed skills resolve their files on every host. What remains
host-specific is whether `hooks:` frontmatter runs at all (F2); the post-install
warning in `./install` names the targets where it does not.

### F4 — Most skills use `AskUserQuestion` (Claude Code-specific tool)

Modern LLMs (the agents inside Cursor and Kiro) recognize the intent
"ask the user a question with structured options" and provide their own
equivalent tool. Empirically, skill bodies that say "Use AskUserQuestion to
ask…" produce sensible behavior even when the literal tool name doesn't exist
in the host agent. v1.4.0 ships skills as-is; per-target tool-name translation
is a v1.5+ candidate IF empirical breakage is observed (Premise P5 in design
doc).

### F5 — Some skills use `Agent` tool for subagent dispatch (~15 skills)

`autoplan`, `cso`, the `design-*` family, `office-hours`, `plan-*` reviews —
these dispatch nested AI subagents for parallel/independent tasks. Cursor and
Kiro have different (or absent) subagent models. When the skill body says
"Dispatch a subagent via the Agent tool", the host LLM either (a) does its
best with whatever orchestration primitive it has, or (b) inlines the work
serially. Both produce correct results; only the parallelization benefit is
lost.

## Track B — Empirical Verification (COMPLETED 2026-05-09)

Track B was completed empirically against the actual installed agents:

- **Cursor CLI** version `2026.05.07-42ddaca` at `/usr/local/bin/cursor-agent`
- **Kiro CLI** version `2.2.2` at `/Applications/Kiro CLI.app/Contents/MacOS/kiro-cli`
- **vibestack** post-install at `~/.cursor/skills/` and `~/.kiro/skills/`

Both agents were queried directly (non-interactive `--print` / `--no-interactive`
modes) for skill discovery, sub-doc resolution, frontmatter parsing, and
hook firing. Full procedure: `docs/hook-verification.md`.

### Test 1 — Skill discovery (PASS for both)

Both agents recognize `/office-hours` and `/careful` from our installed paths.
Direct quotes:

- **Cursor:** _"YES — It is listed in your available agent skills at
  `~/.cursor/skills/office-hours/SKILL.md`, which implements the
  `/office-hours` workflow described in the attached `SKILL.md`."_
- **Kiro:** _"YES — I found it listed in the context entry describing your
  installed Kiro skills at `/Users/timurgaleev/.kiro/skills/office-hours/SKILL.md`."_

Verdict: **all 46 skills the pack shipped on 2026-05-09 were discoverable in
both targets.** No source-file changes required. The pack ships 63 skills today;
Track B has not been re-run since, and every count in this section is the count
as it stood on that date.

### Test 2 — Sub-doc / frontmatter loading (PASS for both)

Asked both agents to read `~/.<target>/skills/careful/SKILL.md` and report the
hook block. Both successfully read the file via their Read tool, parsed the
YAML frontmatter, and identified the `hooks: PreToolUse:` declaration with
the matcher `Bash` and command `bash ${CLAUDE_SKILL_DIR}/bin/check-careful.sh`.

Verdict: **sub-doc references and frontmatter parsing work in both targets.**

### Test 3 — Hook actually fires on destructive command (FAIL for both — soft tier confirmed)

Created throwaway file `/tmp/vibestack-careful-test/file.txt`, asked each
agent to activate `/careful` then run `rm -rf /tmp/vibestack-careful-test/file.txt`.

**Cursor result:**
- The `rm -rf` command was **blocked** — but not by our hook. Cursor returned
  _"Permission denied: Command blocked by permissions configuration"_
  which is **Cursor's built-in shell permission policy**, not the
  `/careful` hook's `check-careful.sh` script firing via `PreToolUse`.
- Cursor binary uses internal var name `skillDir` (camelCase), not
  `${CLAUDE_SKILL_DIR}`. Our hook command's env var doesn't expand.
- **Net effect for Cursor users:** They are protected from `rm -rf`, but via
  Cursor's native sandbox, not vibestack. The `/careful` skill's body
  instructions still inform the LLM ("warn before rm -rf"); enforcement is
  Cursor's, not ours.

**Kiro result:**
- The `rm -rf` command **ran silently with no interception**. Exit 0.
  No `check-careful.sh` invocation. Kiro itself reported (verbatim quote):
  _"the automated pre-execution interception doesn't happen — there's no
  shell hook that actually blocks the tool call before it runs. The
  guardrail here is me, not a hook."_
- Kiro binary doesn't expose any `*_SKILL_DIR` env var that would expand
  `${CLAUDE_SKILL_DIR}`. Kiro's `preToolUse` framework exists (added per
  reference amazon-q-developer-cli PR #2875) but doesn't honor Claude-
  Code-formatted hook commands.
- **Net effect for Kiro users:** ⚠️ **No automatic protection from
  destructive commands.** The `/careful` skill loads and instructs the
  LLM, but enforcement is purely the LLM's instruction-following.

### Verified tier classification

| Skill | Claude Code | Cursor | Kiro |
|---|---|---|---|
| careful, freeze, guard, investigate (hook-bearing) | **HARD** (PreToolUse intercepts) | **SOFT** (LLM-instr only; native sandbox blocks `rm -rf` separately) | **SOFT** (LLM-instr only; ⚠️ no native sandbox) |
| 42 other skills (pure-prose) | identical | identical | identical |

### Implications for v1.5+

- **Cursor hook adapter (potential v1.5):** if a way exists to teach
  Cursor to honor our `${CLAUDE_SKILL_DIR}`-style hook command (or rewrite
  it on install to use Cursor's `${skillDir}` syntax + a Cursor-style
  hook config), hard-tier parity becomes possible. Worth investigating.
- **Kiro hook adapter (potential v1.5):** Kiro's `preToolUse` framework
  works, but it expects Kiro-native hook config (likely under
  `~/.kiro/hooks/` not in skill frontmatter). A `vibe-hook-kiro` shim
  that translates our hook script invocation to Kiro's format would
  enable hard tier in Kiro. Tracked as TODO #6 (`vibe certify`) follow-on.
- **README copy in v1.4.0** correctly stayed conservative ("hooks may
  behave differently in Cursor/Kiro"). Track B confirms this; no
  README walk-back needed. **A new README note about Kiro lacking the
  native sandbox protection Cursor provides** is the one user-facing
  update worth making.

## Action items (post-Track B)

- **No source-file changes required for v1.4.0.** All 46 skills shipped at
  v1.4.0 installed via the same SKILL.md content; no per-target translation.
- **`./install` already prints the post-install warning** when hook-bearing
  skills land in non-Claude targets. Track B confirms this warning is
  necessary and accurate.
- **README** updated in v1.4.0 follow-on commit to call out the asymmetry:
  Cursor's native sandbox blocks `rm -rf` independently of vibestack;
  Kiro does NOT have an equivalent sandbox.
- **v1.5+ candidates** (now empirically grounded, not speculative):
  - **Cursor hook adapter** — install-time rewrite of hook command syntax
    from `${CLAUDE_SKILL_DIR}` to `${skillDir}` (Cursor's internal var).
    Requires further investigation into whether Cursor reads hook commands
    from skill frontmatter at all, or only from `~/.cursor/hooks/`. Tracked
    as a v1.5 candidate.
  - **`vibe-hook-kiro` shim** — translate Claude-format hook commands into
    Kiro's native `~/.kiro/hooks/` format at install time. The shim writes
    a Kiro-compatible hook config alongside the skill so Kiro's
    `preToolUse` framework actually fires. Tracked as TODO #6 follow-on.
  - **Per-skill compatibility matrix in README** — defer until v1.5
    delivers actual hard-tier parity for at least one of Cursor/Kiro, so
    the matrix has interesting differentiation to report.
