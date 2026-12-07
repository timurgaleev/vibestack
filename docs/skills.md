# Skills Reference

Full reference for all vibestack skills. For a quick overview, see the README.

---

## Product & Planning

### `/office-hours`
Structured idea development through forcing questions.

Two modes:
- **Startup** — six forcing questions that stress-test demand, pain, urgency, and competitive moat. Synthesizes answers into a one-page brief with recommended next step.
- **Builder** — design thinking flow for exploring ideas freely without startup constraints.

Triggers: `startup mode`, `builder mode`, `office hours`

---

### `/plan-ceo-review`
Challenge a plan's scope and ambition from a product/business perspective.

Four modes: **expand** (too cautious?), **selective** (right scope?), **hold** (not ready?), **reduce** (too much?). Surfaces where the plan undersells, over-promises, or ignores real constraints. Ends with a single recommended next action.

Triggers: `ceo review`, `product review`, `challenge this plan`

---

### `/plan-eng-review`
Engineering review of a technical plan.

Covers: architecture decisions, data model, API contracts, scalability assumptions, operational concerns, and risk assessment. Flags blockers and recommends the next engineering action. When the plan splits into parallel lanes or will be executed by another agent, it writes a cold-start brief per lane that an executor can start from with no access to the conversation.

Triggers: `eng review`, `engineering review`, `review the technical plan`

---

### `/plan-design-review`
UX review of a design plan before implementation.

Covers: user flows, information architecture, interaction patterns, edge cases, accessibility, and consistency with existing patterns. Surfaces gaps between what's designed and what users will experience.

Triggers: `design review`, `ux review`, `review the design plan`

---

### `/plan-devex-review`
Developer experience review — APIs, CLIs, SDKs.

Three modes: **expand** (add features), **polish** (improve ergonomics), **triage** (cut to essentials). Reviews naming, discoverability, error messages, documentation, and onboarding friction.

Triggers: `devex review`, `api review`, `review developer experience`

---

### `/autoplan`
Run all four plan reviews (CEO, eng, design, devex) automatically.

Auto-decides which mode applies for each review based on the plan content. Surfaces only the calls that require a human judgment. Useful when you want a full review pass without choosing modes manually.

Triggers: `autoplan`, `run all reviews`, `full plan review`

---

### `/plan-tune`
Tune which questions the skills ask you — reduce confirmations with per-question preferences.

Reviews which questions the skills actually asked you — from a local question log — with counts and how often you took the recommendation. Set a per-question policy (never-ask, always-ask, ask-only-for-one-way): a never-ask two-way question is answered with the skill's recommendation instead of being asked. Inspect the dual-track profile: what you declared about your preferences versus what your choices suggest. The profile is advisory — no skill skips a question or changes a default because of it. A one-way door (anything destructive or irreversible) is always asked, whatever the policy says.

Triggers: `tune plan`, `reduce confirmations`, `terse mode`

---

## Code Quality & Shipping

### `/review`
Pre-landing PR code review.

Checks: correctness, security vulnerabilities, database safety (migrations, N+1s), test coverage, edge cases. Outputs a structured report with MUST-FIX and SHOULD-FIX items. Does not merge — review only.

Triggers: `review this PR`, `code review`, `pre-landing review`

---

### `/spec`
Turn vague intent into a precise, executable spec in five phases.

Phases: understand the why (+ optional dedupe), scope and boundaries, technical interrogation (mandatory code-reading first), draft review, file. Optional codex quality gate (0-10, fail-closed secret redaction before dispatch). Archives the spec under `~/.vibestack/projects/<slug>/specs/`. Plan-mode-aware: files the issue and loads it into the active plan file in plan mode; in execution mode (or with `--execute`) it files and spawns `claude -p` only inside a fresh worktree it has verified, and only from an interactive session in a repo set up for agent work (a `CLAUDE.md` or `.claude/`). The child reads an executor brief, runs with a fixed tool grant, no MCP servers, `git commit`/`git push`/`gh pr` denied, and stops at USD 5 or 200 turns (`VIBE_SPEC_EXECUTE_USD`, `VIBE_SPEC_EXECUTE_TURNS`); its output goes to a `.execute.log` beside the archive. `/ship` can close the source issue on merge. Each acceptance criterion gets an ID and its own verification step, and open points are marked `TBD`.

Jira is opt-in: `--jira <KEY>` (or a bare key such as `/spec PROJ-123`) reads the issue to seed the spec, and the only Jira write — one comment linking the filed issue — is asked for separately.

Triggers: `spec this out`, `file an issue`, `write up a ticket`, `turn this into a backlog item`

---

### `/ship`
Full ship workflow from working branch to merged PR.

Steps: establish merge base, run tests, code review, version bump if needed, create PR. Stops at each gate — does not proceed on failure. The ship command is a checklist, not a one-click deploy.

No tag or release is cut before the PR merges: the version tag goes on the merge commit, and the release follows, only once the PR is merged. Re-running `/ship` on a branch whose PR already merged opens no new PR and bumps nothing — it only tags and releases the merge.

With `--jira <KEY>`, `/ship` offers to comment on or transition the Jira issue after the PR exists. Each write is asked for on its own; a key in the branch name alone never authorizes one.

Triggers: `ship this`, `ship it`, `ready to ship`

---

### `/address-pr-review`
Work a pull request's open review threads and failing CI checks to a close.

Reads every unresolved thread on the PR for the current branch, fixes what needs fixing or explains what does not, runs the tests, commits and pushes, then replies on each thread and resolves the ones that were addressed. Failing-check logs are pulled in the same pass, so review feedback and red CI are handled together. Use once a PR exists and reviewers or CI have come back with something.

For an old PR ("rebase this stale PR", "is this still worth landing"), it reads the PR as a claim against today's base and gives one verdict — REBASE, REWORK or CLOSE — before anything is pushed. A rebase is proved with `git range-diff`, asked about again before the push, and pushed with a lease pinned to the head it read. It never closes a PR itself.

Triggers: `address pr review`, `address review comments`, `fix review comments`, `resolve review threads`, `ci is failing on the pr`, `iterate on pr`

---

### `/investigate`
Systematic debugging with root cause analysis.

Iron Law: **never implement a fix until the root cause is confirmed.** Four phases: investigate (collect raw data), analyze (read the full call chain), hypothesize (rank hypotheses, ask why 5 times), implement (fix root cause, add regression test).

When the failing component is an LLM agent, it replays the same prompt, tools and memory state first, then triages layer by layer.

When the failure is intermittent or red only in CI, it follows the `flake.md` sub-doc: failure rates measured on base and branch, a forced probe before any cause is named, order-dependent failures and races, and never a loosened timeout, retry or skip.

If `/freeze` is active, edits are restricted to the frozen directory during investigation.

Triggers: `debug this`, `fix this bug`, `why is this broken`, `root cause analysis`, `investigate this error`

---

### `/cso`
Security audit — OWASP Top 10 + STRIDE threat model.

Covers: injection, authentication, authorization, cryptography, data exposure, configuration, dependencies, and — when AWS is detected — the live account posture via read-only calls (IAM, CloudTrail, S3 exposure, security groups). Outputs findings ranked by severity with recommended remediations.

`/cso --paths <p,q>` limits every phase to those paths (combinable with any flag except `--recheck`); the status is then at most `partial`, with a gap line naming the top-level directories it did not cover.

Triggers: `security audit`, `check for vulnerabilities`, `owasp review`, `audit my AWS account`, `cloud posture review`, `IAM review`

---

### `/pr-summary`
Analyze all PR changes and update the PR description with an accurate summary.

Reads the full diff across all commits in the PR (not just the latest), categorizes changes, and writes an accurate PR body with summary, changes, and test plan. Preserves existing author notes.

Triggers: `update pr description`, `pr summary`, `summarize pr`

---

### `/improve-arch`
Find deepening opportunities in an existing codebase — refactor shallow modules into deep ones (small interface, deep implementation) for testability and AI-navigability.

Glossary-first approach: uses precise terms (module, interface, depth, seam, adapter, leverage, locality) and avoids drifting into "component/service/boundary." Four steps: scope first (a named direction, or the files that change most in git history), explore (deletion test, friction notes), present numbered candidates rated Strong, Worth exploring or Speculative with one top recommendation, and a grilling loop on the chosen candidate (one open decision at a time, each with a recommended answer). A load-bearing decision is handed to `/document-generate --adr`. Optional integration with project `CONTEXT.md` domain glossary and `docs/adr/`. Sub-docs: `DEEPENING.md`, `INTERFACE-DESIGN.md`, `LANGUAGE.md`.

Triggers: `improve architecture`, `find refactoring opportunities`, `deepen modules`, `architecture review`, `make this more testable`

---

## QA & Testing

### `/qa`
Iterative test-fix-verify loop for a feature.

Tests the feature, finds bugs, fixes them, verifies the fix, and repeats until passing. Produces a test report with what was found, fixed, and verified. Use when you want QA with fixes, not just a report.

For each bug it writes the regression test and proves it red before fixing, and commits only fixes it verified. Each run is written to `.vibestack/qa-reports/run-<UTC>/` and compared against the newest earlier run; on a non-local target it looks but does not act until you answer one consent question.

Triggers: `qa this`, `test and fix`, `qa the feature`

---

### `/qa-only`
QA audit — finds bugs, does not fix them.

Same coverage as `/qa` but stops after reporting. Useful for a clean separation between QA and engineering, or when you want to decide which bugs to fix before touching code.

Each run is written to `.vibestack/qa-reports/run-<UTC>/` and its regressions are compared against the newest earlier run. On a non-local target it looks but does not act until you answer one consent question.

Manual accessibility checks are mandatory; axe is optional. When they did not run (every `--quick` run, for example), Accessibility is reported as `not run` and left out of the score, which is then labelled partial coverage.

Triggers: `qa report`, `qa only`, `find bugs`

---

### `/digital-twin`
Integration tests for external APIs, webhooks and AWS calls, run against contract-checked local fakes instead of live keys.

Picks the cheapest faithful fake first: LocalStack, moto or `sam local` for Lambda and AWS calls, then a vendor simulator, a spec-driven proxy, recorded synthetic cassettes, and only last a small hand-written twin. The client under test must refuse any non-loopback base URL, each twin rejects off-contract requests with RFC 9457 problems (422 or 501), and every scenario asserts the twin was actually reached. Amazon Connect, Lex and Bedrock behavior is never faked; it goes in `no_claim` with a live smoke check. Done only when the suite ran through `vibe-evidence` and the ledger reports `READY at tree <hash>`; the report names what the twins do not prove.

Triggers: `digital twin`, `e2e test for api`, `tests without a live key`, `integration test a lambda without live keys`

---

### `/canary`
Canary deploy health check.

Monitors the deployed pages with the browse shim against a pre-deploy baseline — console error identity, load time, broken links and screenshots — and alerts only on a change confirmed across two consecutive checks. Writes a status report and appends each run to the project's `canary-history.jsonl`. It also checks that assets are served with the right content type, and `--sse <endpoint-url>` probes a server-sent events endpoint for its first event (a 401 or a redirect is reported as unknown, never as a failure).

Triggers: `canary check`, `check canary`, `canary health`

---

### `/land-and-deploy`
Merge a PR, monitor CI, verify production health after deploy.

Merges only when every check on the approved head is green (optional ones included) and every check suite on it has finished, pinned to that head so a late push cannot slip in; all-skipped checks count as no CI. If it stops while an auto-merge or merge-queue entry it armed is still live (the head or base moved, the queue timed out), it cancels the request and reads it back, and says loudly when it could not. Watches the deploy, queries error rates and latency, and surfaces any post-deploy regressions. A deploy counts only on evidence tied to the merge commit; without it the verdict says `MERGED (UNVERIFIED)` or `DEPLOYED (UNVERIFIED)` instead of claiming success. A revert takes out exactly what landed — the merge commit, the squash, or the whole rebased range — and stops at `ROLLBACK PENDING` when it cannot prove which (a single commit is reverted only when it is the PR's whole diff).

Right after the merge it tags the merge commit with the VERSION it carries and publishes the release with that version's CHANGELOG section (the same step `/ship` defers). An existing tag elsewhere is refused, never moved; a repo with no VERSION file is skipped.

It runs when you type `/land-and-deploy` or explicitly ask the agent to land and deploy a specific PR — never from a passing "merge" or "deploy" in conversation.

---

## Design

### `/design-consultation`
Structured design direction conversation before building UI.

Asks targeted questions about purpose, users, tone, constraints, and existing patterns. Synthesizes answers into a design brief you review before any implementation starts. Prevents building the wrong thing.

Triggers: `design consultation`, `before I build the UI`, `design direction`

---

### `/design-review`
Review implemented UI for visual quality.

Checks: hierarchy, typography, spacing, color, consistency, interaction affordances, and AI slop (Lorem ipsum, placeholder assets, generic layouts). Outputs a prioritized list of improvements.

Triggers: `design review`, `review the UI`, `visual review`

---

### `/design-html`
Generate a realistic single-file HTML mockup.

No Lorem ipsum. No placeholder content. Real copy, real data shapes, real interaction states. Outputs a self-contained HTML file you can open in a browser immediately.

Deck mode (`--deck`, or "deck"/"slides") builds a slide deck instead, and gates every slide on fitting the viewport (`scrollHeight <= clientHeight`).

Triggers: `design html`, `html mockup`, `build a mockup`

---

### `/design-shotgun`
Generate three distinct design variants side-by-side.

Produces three meaningfully different approaches (not color swaps) for the same feature. Useful for early-stage direction-finding when you're not sure which design pattern fits.

Image generation runs through `vibe-design`, which picks its provider from the environment: `OPENAI_API_KEY` selects OpenAI (`VIBE_DESIGN_MODEL`, default `gpt-image-1`); with no OpenAI key, `GEMINI_API_KEY` selects Gemini (`VIBE_DESIGN_GEMINI_MODEL`). With neither, it reports `DESIGN_NOT_AVAILABLE` and the design skills fall back to text. `vibe-design status` prints the provider in use.

Triggers: `design shotgun`, `three designs`, `design variants`

---

## Operations

### `/retro`
Weekly engineering retrospective.

Four sections: shipped (what landed), broke (incidents, regressions), blocked (what slowed the team), action items (concrete changes for next week). Pulls from git history and recent CI. Takes ~5 minutes. Each retro is saved to the shared project store (`~/.vibestack/projects/<slug>/retros/`) with its recommendations, and the next retro scores each one as addressed, partial or open.

Triggers: `retro`, `weekly retro`, `retrospective`

---

### `/learn`
Capture and persist project learnings.

Writes structured learnings to a project learnings file to prevent solving the same problem twice. Covers: what was the problem, what was tried, what worked, what to do next time. Plain `/learn` runs the full loop — show recorded learnings, capture new ones from the current session, then sync consent-gated copies into connected memory (memrain). `/learn sync` runs the sync step alone. `/learn distill` finds principles that keep recurring across learnings and proposes them as rules; nothing is applied until you pick which ones.

Triggers: `learn`, `save learning`, `capture this`

---

### `/document-release`
Post-ship documentation sweep.

Builds a Diataxis coverage map of what shipped vs what's documented (reference / how-to / tutorial / explanation), detects architecture-diagram drift, polishes the CHANGELOG entry against a 0-3 sell-test rubric, syncs the PR title to `v<VERSION>`, and surfaces "Documentation Debt" in the PR body when gaps are found. Auto-updates factual content; asks for narrative changes.

Triggers: `update docs after ship`, `document what changed`, `post-ship docs`

---

### `/unslop`
Rewrite machine-sounding prose in the author's own voice.

Scans English prose — README, release notes, CHANGELOG, PR bodies, articles, posts, chat replies — for the patterns that mark text as machine-written, then rewrites it in a specific human voice while keeping every fact, number, name and claim intact. Use when a draft reads like a bot wrote it and it should read like the author did.

Triggers: `unslop`, `humanize this text`, `de-ai this`, `remove ai writing patterns`, `make this sound human`, `clean up the prose`, `this reads like a bot`

---

### `/document-generate`
Generate complete documentation from scratch.

Uses the Diataxis framework to produce structured documentation for a feature, module, or entire project: tutorials (learning-oriented), how-tos (task-oriented), reference (information-oriented), and explanation (understanding-oriented). Researches the full codebase surface first, then writes — accuracy over elegance. Can be invoked standalone or by `/document-release` to fill coverage gaps.

ADR mode (`--adr`, "ADR this", "record this decision") writes an architecture decision record instead, in the location the repository already uses for ADRs.

Triggers: `write docs for this`, `generate documentation`, `document this feature`, `create a tutorial`, `write a how-to`, `explain this module`

---

### `/devex-review`
Developer experience review of the project setup.

Checks: first-run setup (clone → running in how many steps?), CI speed and reliability, tooling consistency, documentation accuracy, onboarding friction. Outputs a DX score with specific improvement recommendations.

Triggers: `devex review`, `dx review`, `review developer experience`

---

### `/health`
Code quality dashboard.

Reports: type errors, lint warnings, test count and pass rate, coverage percentage, known security advisories, and a composite health score. Use as a quick project health snapshot. The verdict is READY only when every category was actually checked; partial coverage is INCOMPLETE.

`/health --fix` runs the checks the dashboard detected and fixes the source until they pass. It asks before the first run in a repo with no health record, and in a spawned or headless session runs only as `/health --fix --yes`. Only exit 0 counts as green, a test, checker config or script is never edited to get there, and it stops after 5 runs or the same failure twice and hands off to `/investigate`. It finishes from the evidence ledger, not a fresh run: `READY at tree <hash>` or `NOT READY` with the checks still red. It writes no score.

`/health ci` audits GitHub Actions instead, report-only: missing PR `concurrency` cancel, sleeps and unbounded polls on paid large runners, volatile cache keys, public repos on paid runners, silent pagination caps in CI scripts, and one `gh run list` pass for redundant and wasted runs. Checks that need a billing CSV or past snapshots are reported `unverified`, and self-hosted runners on EKS or CodeBuild get a sizing note instead of GitHub billing checks.

`/health skills` reports on the installed skills instead: how often each was used (subagent transcripts included; a skill with no data is reported as unmeasured, not as zero) and how much of the description budget each takes.

Triggers: `health check`, `project health`, `code quality dashboard`

---

### `/benchmark`
Performance benchmarking.

Collects Navigation Timing, FCP/LCP and resource data for each page via `$B js` over 5 runs, and reports per-metric medians with their min-max range. `--baseline` captures a baseline; later runs compare against it, treat a median inside the baseline range as noise, and end with one `VERDICT:` line (faster, slower, no difference or inconclusive). `--quick` does a single run with no verdict. Reports and the immutable per-run metrics files are named by UTC timestamp under `.vibestack/benchmark-reports/`.

Triggers: `benchmark`, `performance check`, `measure performance`

---

### `/landing-report`
VERSION queue dashboard.

Lists which VERSION slots open PRs against the same base branch already claim (each read from the VERSION file at the PR's head), flags collisions, and shows the slot `/ship` would pick next at each bump level. Read-only.

Triggers: `landing report`, `version queue`, `ship queue`, `what version comes next`

---

## Session & Context

### `/context-save`
Save working context to resume later.

Captures: current branch and HEAD commit, uncommitted changes summary, decisions made, work remaining, open questions. Writes to a context file you can restore in a future session. `/context-save <title> -- <next focus>` records what the next session should start on as its Next Focus.

In Claude Code a PreCompact hook also writes a git-state snapshot before every compaction; `/context-restore` lists them. A snapshot is not a save — it holds git state and the transcript path only.

Triggers: `save context`, `context save`, `save my place`

---

### `/context-restore`
Restore saved context and pick up where you left off.

Reads the context file, summarizes the state, and picks up the active task. Use at the start of a session after `/context-save`. It compares the saved HEAD with the current one; when the branch moved or diverged since the save, it lists the commits and puts every remaining item under **Verify first**.

Triggers: `restore context`, `context restore`, `pick up where I left off`

---

## Safety & Scope Control

### `/careful`
Activate extra caution for risky operations.

Registers a PreToolUse hook on the Bash and PowerShell tools that intercepts commands matching destructive patterns: `rm -rf`, `DROP TABLE`, `TRUNCATE`, `git push --force`, `git reset --hard`, `git checkout .`, `git clean -f`, `git branch -D`, `git stash drop`/`clear`, `git reflog expire`, `git update-ref -d`, `git push --delete`/`--mirror`, `kubectl delete`, `docker rm -f`, plus infrastructure and release commands: `terraform`/`tofu destroy`, `apply -auto-approve`, AWS `delete-*`/`terminate-instances`/`deregister-*`, `helm uninstall`, `argocd app delete`, `sudo rm`, `chmod 777`, `curl`/`wget` piped into a shell, `--no-verify` on `git commit`/`git push` (and `git commit -n`), disabling hooks through `core.hooksPath` or `HUSKY=0`, and `npm`/`pnpm`/`yarn publish`. Global options before the subcommand (`git -C repo`, `git -c k=v`, `kubectl -n prod`) do not hide a match, and the text of a `git commit -m` message is read as prose, not as a command. Most matches prompt and are overridable. A small catastrophic set is blocked outright and cannot be overridden while the skill is active: recursive deletion of `/` or your home directory (also behind `sudo`, `doas`, `env`, `command` or `nice`), and a force-push to the repo's default branch. Only simple commands qualify for that tier — anything with `;`, `&&`, a pipe or a newline falls back to a prompt, and `--force-with-lease` never hard-denies. Safe build artifact deletions (`node_modules`, `.next`, `dist`, etc.) pass through silently.

The same hook runs on Edit and Write: an edit to a gate file — lint, format and type-check config, lint ignore files, git hook managers (`.husky/`, `lefthook.yml`, `.git/hooks/`), test and coverage config, CI workflows, migrations — asks you to confirm the edit tightens or keeps the check rather than loosening it. `/guard` runs this check too.

PowerShell (Claude Code's shell on Windows) and any `pwsh`/`powershell`/`cmd` launched from Bash get a trimmed Windows set: recursive or forced `Remove-Item` and its aliases, `Get-ChildItem -Recurse` piped into `Remove-Item`, cmd `rd /s` and `del /s`, `Format-Volume`/`Clear-Disk`, `[IO.Directory]::Delete`, `Start-Process` launching a shell, and `-EncodedCommand`/`Invoke-Expression`/the `&` call operator on an expression, which cannot be inspected. All of them prompt.

Active for the session until you end it. There is no `/uncareful`, and `/unfreeze` does not turn it off: start a new session. The hook runs in Claude Code, and in Copilot CLI once the configuration payload has installed `~/.copilot/hooks/vibestack.json` — there it is always on, not per session, and it covers gate-file edits as well as commands. In Cursor, Kiro, Codex and a skills-only Copilot install `/careful` is instruction-only.

**Your own patterns.** Add one POSIX ERE per line to
`~/.vibestack/careful-patterns.txt` (or, for one project only,
`~/.vibestack/projects/<slug>/careful-patterns.txt`); blank lines and `#`
comments are ignored. A match warns, naming the pattern that fired.

These are **additive only** — they are consulted after every built-in family, so
a file can add a warning but can never silence one. A guard a project can turn
off is not a guard. A pattern that will not compile is skipped rather than
taking the hook down with it, so a typo costs you that one rule, not the guard.

```
# ~/.vibestack/careful-patterns.txt
terraform[[:space:]]+destroy
flyctl[[:space:]]+apps[[:space:]]+destroy
```

Triggers: `careful mode`, `risky operation`, `be careful`, `extra caution`

---

### `/freeze`
Restrict file edits to a specific directory.

Records the directory in `~/.vibestack/freeze-dir.txt` through `freeze-state.sh`, which refuses a path that does not resolve and never stores `/`. A PreToolUse hook then blocks any Edit, Write or NotebookEdit targeting a file outside that path, and denies when the payload or the state file cannot be read. Prevents "fixing" unrelated code while debugging.

A tool path of `~` or `~/...` is expanded to your home directory before the check. A path counts as inside only when both readings of it are: the physical one (`<dir-symlink>/..` is the parent of the link's target) and the textual one (`..` folded as text). A Windows drive-letter (`C:\...`, `C:/...`), UNC (`\\server\share`) or other backslash path, a path containing a newline or carriage return, and a path longer than 4096 characters are denied outright, because the hook cannot place them against the boundary.

Read and Bash operations are unaffected.

The boundary lives in the state file, not in the session: it persists until `/unfreeze`, and any later session that loads the freeze hook (`/freeze`, `/guard`, `/investigate`) enforces it again. The hook runs in Claude Code, and in Copilot CLI once the configuration payload has installed `~/.copilot/hooks/vibestack.json`. In Cursor, Kiro, Codex and a skills-only Copilot install `/freeze` is instruction-only.

Triggers: `freeze edits to directory`, `lock editing scope`, `restrict file changes`, `only edit this folder`

---

### `/unfreeze`
Clear the freeze boundary.

Clears the boundary through `freeze-state.sh clear`. Edits are allowed everywhere again. A boundary that `/investigate` set for its own run is released by that run, without touching one you set yourself. The hook remains registered for the session but allows all paths since no state file exists.

Triggers: `unfreeze edits`, `unlock all directories`, `remove edit restrictions`, `allow all edits`

---

### `/guard`
Full safety mode: `/careful` + `/freeze` combined.

Activates the destructive-command guard (warnings, plus the non-overridable tier described under `/careful`) and edit-scope restriction in one command. Use when touching production systems or debugging live issues.

The edit boundary persists in `~/.vibestack/freeze-dir.txt` until `/unfreeze`, across sessions. Ending the session turns off the destructive-command guard only. The hooks run in Claude Code, and in Copilot CLI once the configuration payload has installed `~/.copilot/hooks/vibestack.json` (where the destructive-command guard is always on). In Cursor, Kiro, Codex and a skills-only Copilot install `/guard` is instruction-only.

Triggers: `full safety mode`, `guard against mistakes`, `maximum safety`, `guard mode`, `lock it down`

---

## Tooling & Integrations

### `/vibe`
Router for the suite — name the task, get pointed at the right skill. Mostly for Codex and other hosts with no slash-command picker, where a skill is referenced as `$vibe` inside an ordinary message; `agents/openai.yaml` names it as the pack's entry point. Routes on intent rather than listing every skill, and hands off to this file for the full index.

For a failure it makes one read-only check of the cause you named (or one triage pass over the evidence when the cause is unknown) and fixes it only when that alone proves the root cause; otherwise it hands off to `/investigate`. An approved multi-step plan goes to an installed plan-execution skill, or else to the `/plan-eng-review` cold-start briefs lane by lane, then `/review` and `/ship`. The typed-only skill (`/vibe-upgrade`) is named for you to type, never invoked; `/land-and-deploy` runs only on an explicit request to land a specific PR.

Triggers: `which vibestack skill`, `list vibestack skills`, `vibe help`

---

### `/codex`
Second-opinion code reviewer via OpenAI Codex CLI.

Three modes:
- **Review** — runs `codex review` against the current branch diff, applies a pass/fail gate on `[P1]` critical findings. Includes cross-model comparison if `/review` was already run in the session.
- **Challenge** — adversarial mode: Codex tries to find edge cases, race conditions, security holes, and failure modes that a normal review would miss.
- **Consult** — ask Codex anything about the codebase. Supports session continuity so follow-up questions preserve context.

Requires `codex` CLI (`npm install -g @openai/codex`) and an OpenAI API key.

Triggers: `codex review`, `second opinion`, `outside voice challenge`

---

### `/make-pdf`
Generate professional PDFs from markdown, code, or HTML.

Supports cover pages, tables of contents, watermarks, custom margins, and page sizes. Includes a preview mode to open a temporary PDF in the system viewer, and a setup mode to configure per-project defaults.

Requires the `make-pdf` binary at `<vibestack checkout>/make-pdf/dist/pdf`, or override via `$MAKE_PDF_BIN`.

Triggers: `make pdf`, `generate pdf`, `create pdf`, `export pdf`, `pdf preview`

---

### `/setup-deploy`
Configure deployment settings for `/land-and-deploy`.

Detects your deploy platform (Fly.io, Render, Vercel, Netlify, Heroku, GitHub Actions, custom), production URL, health check endpoints, and deploy status commands. Writes everything to the `## Deploy Configuration` section of `CLAUDE.md` so future deploys are automatic. Idempotent — safe to re-run if your setup changes.

Triggers: `configure deploy`, `setup deployment`, `set deploy platform`

---

### `/browse`
Fast headless browser for QA testing and site dogfooding.

Navigate any URL, interact with elements, verify page state, diff before/after actions, take annotated screenshots, check responsive layouts, test forms and uploads, handle dialogs, and assert element states. ~100ms per command. The browse daemon ships with vibestack under `browse/` and the launcher sits at `${CLAUDE_SKILL_DIR}/../browse/bin/vibe-browse`; `./install` prepares its dependencies and Chromium is fetched on first use. See [`external-tools.md`](external-tools.md#browse-daemon).

Triggers: `browse a page`, `headless browser`, `take page screenshot`

---

### `/claude`
Get an independent second opinion from a nested Claude instance.

Three modes: **Review** (brutally honest diff review via `claude -p`), **Challenge** (adversarial failure-mode analysis), **Consult** (read-only Q&A about the repo). All modes run nested Claude with `--disable-slash-commands`; review/challenge are tool-less, consult uses Read/Grep/Glob only. Session IDs saved for consult continuity.

Review gates like `/codex` — P1-P3 tagged findings or `NO_FINDINGS`, a `GATE` line, and an entry in the review log. The nested session runs with no MCP servers or hooks, and the skill warns when invoked inside Claude Code, since the second opinion then comes from the same model.

Triggers: `claude review`, `claude challenge`, `ask claude`

---

### `/open-browser`
Launch vibestack Browser — AI-controlled Chromium with sidebar extension.

Opens a visible browser window where every action is visible in real time. Guides you through Side Panel setup, runs a live demo, then hands over the sidebar terminal (Cleanup, Screenshot and Cookies buttons; Activity, Refs and Inspector tabs). Anti-bot stealth built in. The headed browser needs the full daemon, which runs on bun; when it cannot start, the skill names the cause the launcher printed. The browse daemon ships with vibestack under `browse/` and the launcher sits at `${CLAUDE_SKILL_DIR}/../browse/bin/vibe-browse`; `./install` prepares its dependencies and Chromium is fetched on first use. See [`external-tools.md`](external-tools.md#browse-daemon).

Triggers: `open browser`, `launch chromium`, `show me the browser`

---

### `/pair-agent`
Pair a remote AI agent with your browser session.

Generates a one-time setup key and instructions another agent can use to connect. Works with OpenClaw, Hermes, Codex, Cursor, or any agent that can make HTTP requests. Each paired agent gets its own tab. Default access is read + write + admin + meta — a paired agent can execute JavaScript and read cookies and storage; `--control` additionally allows stop/restart/disconnect, and `--restrict` is what narrows access. Supports same-machine (direct credential write) and remote (ngrok tunnel) modes.

Remote mode asks for consent once per machine before opening a tunnel — it exposes a browser that is already logged into your accounts, so the answer is recorded in `vibe-config` under `pair_agent` and stands until you set it back to `off`. Your ngrok authtoken never passes through the chat: you run `ngrok config add-authtoken` in your own terminal and the skill only verifies the result.

To revoke one agent, the daemon serves a root-only `DELETE /token/<clientId>`; there is no CLI wrapper for it yet, and `$B tunnel revoke` does not exist. To revoke everything at once, stop the browse daemon (`$B stop`) — scoped tokens live in daemon memory, so every issued token and pending setup key dies with it.

Triggers: `pair with agent`, `connect remote agent`, `share my browser`

---

### `/setup-browser-cookies`
Import cookies from your real Chromium browser into the headless browse session.

Opens an interactive picker UI where you select which cookie domains to import. Use before QA testing authenticated pages. Supports direct domain import without the UI. Checks CDP mode first — skips import if already connected to real browser.

Triggers: `import browser cookies`, `login to test site`, `setup authenticated session`

---

## Web & Tooling (added v1.17.x)

### `/scrape`
Pull structured data from a web page with the browse shim — navigate, extract by selector, return JSON. Read-only.

Triggers: `scrape this page`, `get data from`, `pull from`, `extract from`

---

### `/telegram`
Read chat history, transcribe voice notes with local whisper, and send text and files as the user's own Telegram account (Telethon/MTProto, one-time QR login). `send` requires an exact recipient and has a `--dry-run` that shows who it resolved to; the skill confirms with you before the real send. Incoming messages are treated as untrusted input.

Triggers: `read my telegram`, `listen to the voice message`, `transcribe the voice note`, `send it on telegram`

---

### `/skillify`
Turn a working browse/scrape flow into a reusable skill — write a new `SKILL.md` from the captured steps, render-validate, brand-check, and install. By default it installs into your own skills directory (or a project's); it writes into the pack checkout only when you ask for that explicitly. It searches for an existing skill that already covers the flow before writing a new one, and strips machine paths, accounts and secrets from the captured steps.

Triggers: `skillify this`, `make this a skill`, `save this flow as a skill`

---

### `/diagram`
Render a Mermaid diagram offline — the renderer is vendored in the repo, so nothing is fetched at render time or afterwards. Emits five artifacts: `.mmd` (the source to edit), `.svg` (vector), `.html` (the SVG inlined, opens anywhere), `.png` (for chat and READMEs), and `.excalidraw` (an editable scene for excalidraw.com or the VS Code extension; an edited scene can be rendered back to SVG).

Triggers: `draw a diagram`, `make a mermaid diagram`, `render this flowchart`

---

### `/connect-chrome`
Reuse your real Chrome's logged-in cookies in the browse daemon, so authenticated pages work without re-logging-in. With the full daemon it reads the installed browser's cookie store directly (`cookie-import-browser`, handed off to `/setup-browser-cookies`); under the stateless shim it falls back to `cookies import-cdp` from a Chrome started with `--remote-debugging-port`, which Chrome 136+ only opens on a separate `--user-data-dir` — so the user signs in once in that window first.

Triggers: `connect to chrome`, `use my chrome session`, `import chrome cookies`

---

### `/vibe-upgrade`
Update the installed vibestack pack to the latest release — pull the repo (ff-only, never forces), re-run install, and summarize the CHANGELOG delta.

Typed only: it runs when you type `/vibe-upgrade`, never from conversation (the `/vibe` router tells you to type it).

Triggers: `upgrade vibestack`, `update vibestack`, `pull latest skills`

---

### `/vibe-gc`
Audit what is installed around the agent and retire what the owner confirms. `vibe-gc scan` ranks at most 20 candidates across all five runtime roots: skill directories no `.vibestack-manifest` claims (missing or empty `SKILL.md`, duplicate names), hook scripts nothing in the user settings or another hook references, duplicate or `Bash(*)`-shadowed permission entries, configured MCP servers, and old caches. Pack-owned skills are never candidates, unmeasured usage never counts as unused, and a server that fails to connect is evidence, not a verdict. Each item is confirmed on its own; a confirmed item moves to `~/.vibestack/gc-trash/<date>/` with an undo line in `gc-log.md`, and `vibe-gc undo <date>` moves it back. Inside a repository, a log over 1 MB under its `.vibestack/` is a `repo` candidate: `vibe-gc trim` keeps the last 256 KB and keeps the original in the trash (undo puts the original back and keeps the records appended since the trim), and refuses while that repository's browse daemon may run. Settings, `~/.claude.json`, `.mcp.json` and transcripts are refused, and MCP, cron and launchd state is never changed. Headless runs audit only.

Triggers: `vibe gc`, `clean up skills`, `garbage collect config`, `prune unused skills`

---

## AWS & AI systems

### `/aws-cost`
Read-only cost review of the AWS account at hand.

Where the money went last month, what changed against the month before, and the three actions worth taking. Uses the AWS billing MCP tools when the session has them and falls back to the `aws` CLI (`ce`, `compute-optimizer`, `budgets`) otherwise. Covers waste, Savings Plans and RI coverage. Use when someone asks why the bill went up, wants a FinOps pass, or needs commitment coverage checked.

`/aws-cost --estimate <plan>` prices a change before it deploys: it reads what a Terraform plan JSON or a `cdk diff` adds or changes and prints a monthly delta table with its usage assumptions. A resource it cannot price is N-A, never zero.

Triggers: `aws cost`, `aws bill`, `why did aws cost go up`, `finops review`, `cost explorer`, `savings plans coverage`, `cloud spend review`

---

### `/ai-cost-guard`
Put a written dollar ceiling on every paid-inference call.

Finds the code paths that can run up a bill with no bound — loops, retries, fan-out, agent steps, queues — and requires a cap both in code and at the provider. Use before shipping anything that calls an LLM, speech, or image API, or after a bill came in larger than expected. It also flags a stable prompt prefix that is not cached, with the estimated saving.

Triggers: `ai cost guard`, `runaway api cost`, `cap llm spend`, `unbounded llm loop`, `token budget`, `bedrock spend limit`, `prevent surprise ai bill`

---

### `/bedrock-guardrails`
Audit the guardrail layer around Amazon Bedrock usage.

Covers region pinning and cross-region inference profiles, IAM scoping to model ARNs, Bedrock Guardrails configuration (PII, denied topics, content and word filters, grounding, versioning), invocation logging and KMS, per-tenant isolation, prompt-injection boundaries, quotas and cost controls. Read-only — produces a PASS/FAIL/N-A control table with Terraform remediation for every FAIL. Use before shipping an LLM feature on Bedrock, during a security or EU data residency review, or while designing the Terraform for a new workload.

Triggers: `bedrock guardrails`, `bedrock security review`, `bedrock region lock`, `pii in prompts`, `bedrock iam policy`, `tenant isolation bedrock`, `eu data residency llm`

---

### `/kb-review`
Read-only review of a retrieval-augmented setup.

Amazon Bedrock Knowledge Bases first, hand-built RAG pipelines second: sources, chunking, metadata and tenant filtering, embedding model, vector store, sync, retrieval quality and cost per query. Builds a golden question set, measures recall@5 and MRR against the live knowledge base, and leaves the eval set behind as JSONL. Use when someone asks whether the knowledge base is set up right, why answers miss the right document, or what a RAG pipeline costs to run.

Triggers: `knowledge base review`, `rag review`, `bedrock knowledge base`, `chunking strategy`, `retrieval quality`, `recall at k`, `vector store review`

---

### `/connect-review`
Review an Amazon Connect contact-center solution.

Contact flows, Lex bot design, Bedrock-backed conversational logic, Lambda integrations, prompts, latency budget, state handling, observability and cost per contact. Produces a severity-ranked findings report with a latency table, a cost estimate and three test calls to make next. Use when an IVR, voice bot or contact flow needs a review, or when a Connect solution feels slow, brittle or expensive.

Triggers: `review contact flow`, `amazon connect review`, `lex bot review`, `voice bot review`, `connect latency`, `ivr review`, `review the phone assistant`

---

### `/agent-eval`
Build an eval harness for an LLM agent, prompt template, or tool-using workflow — then run it.

Produces a task set, deterministic and judge-based scoring, per-tag metrics, and a regression gate. Use when a prompt or model change needs to be measured instead of eyeballed, or when a project ships LLM behavior with no eval set at all. Reports pass@k and pass^k; pass^k is counted from observed runs, and the summary states that agent runs are usually not independent.

Triggers: `agent eval`, `evaluate the agent`, `llm as judge`, `build an eval set`, `prompt regression test`, `measure prompt quality`, `eval harness`

---

### `/mcp-review`
Review an MCP server — Python FastMCP or the TypeScript SDK.

Covers tool design, scope, auth, input validation, error shape, transport and prompt-injection exposure. Produces a findings table with severities and proposed tool schema changes; never modifies the server or its credentials. Use before publishing a server, before wiring one into an agent, or when someone asks whether an MCP server is safe to run. It maps trust boundaries and checks containment: what a tool can reach and what limits a compromised call.

Triggers: `mcp review`, `review my mcp server`, `mcp tool schema`, `mcp auth`, `mcp security`, `is this mcp server safe`

---

### `/iac-review`
Read-only review of a Terraform plan or a `cdk diff` before it is applied.

Uses the plan you already have (`terraform show -json`, a binary plan file, or `cdk diff` output) and generates one only after asking, since planning runs the providers with your credentials. Ranks destroys and replacements, address churn from `count` indexing, stateful resources being replaced, state backend encryption and locking, unpinned providers and modules, and sensitive values reaching state. Static scanners (checkov, tfsec, trivy, tflint, kube-linter, kubeconform) run only when installed; their absence is reported. An `## EKS` section runs when the plan or the repo holds EKS resources, manifests or Helm values: endpoint exposure, IRSA or Pod Identity against node-role sprawl, Pod Security admission, NetworkPolicies, requests and limits, PDBs and add-on version lag, with read-only `kubectl` / `aws eks` calls only after one confirmation. A check that could not run is N-A and keeps the verdict at INCOMPLETE; the verdict is BLOCK, FIX FIRST, INCOMPLETE or OK. It never applies, deploys or moves state, and deletes a plan it generated. Points to `/aws-cost --estimate` for the cost of the change and `/cso` for wider security.

Triggers: `review the terraform plan`, `iac review`, `review the cdk diff`, `is this plan safe to apply`, `eks review`
