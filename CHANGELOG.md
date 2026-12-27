# Changelog

## 1.63.2 — 2026-12-27

### Fixed

- `/careful` asks again when a destructive command is followed by a long text,
  such as a heredoc or a script body. Past 64 KB, commands like
  `git reset --hard`, `TRUNCATE` and `kubectl delete`, and your own
  `careful-patterns.txt` rules, went through without a question. `rm -rf` and
  force-push were not affected.
- The pre-push guard no longer blocks a conflict marker quoted near the top of
  a very long text fence in a Markdown file.
- Two test suites no longer fail at random.

## 1.63.1 — 2026-12-27

### Fixed

- `/unslop` leaves text alone when a person clearly wrote it. A chat message, a
  short email or a clean README with one or two stock words comes back
  unchanged, with those words listed as optional, instead of being rewritten.
- `/unslop` keeps direct quotations character for character, curly quotes,
  dashes and apostrophes included. The check after the rewrite now names every
  quoted span that was altered or dropped.
- `/unslop` no longer flags a stock word used literally ("navigate to
  Settings") or a "not X but Y" sentence that corrects a real mistake.
- Updated `protobufjs` and `semver` to versions without the advisories published
  in December. Four `domutils` advisories stay open until its fix fits the DOCX
  export's parser; the export does not call the affected functions.

## 1.63.0 — 2026-12-08

### Removed

- The pack no longer installs agent configuration. `config/` (global
  instructions, rules, agents and settings for Claude Code, Codex, Cursor, Kiro
  and Copilot), its sync library, the Codex and Copilot instruction generators
  and their tests are gone; vibestack installs skills only. Configuration files
  an earlier version installed are left exactly where they are and are no
  longer updated or removed — the README lists where to find them.

### Changed

- Old install scripts keep working: `./install --with-config`, `--no-config`,
  `--caveman`/`-C`, `--ponytail`/`-Y`, `--deliberation`/`-D` and `--no-rtk`/`-R`
  print one notice and install the skills; `--only=config` prints it and exits 0
  without writing anything; `./uninstall --with-config` removes the skills only.
  `vibe-context-budget --config-dir` is accepted and ignored.
- `/careful`, `/freeze` and `/guard` state plainly that Codex CLI and Copilot CLI
  get no hook from the pack, so there they are instruction-only.
- `/context-save` and `/context-restore` describe the PreCompact snapshot as
  present only when the user registered the hook.

## 1.62.2 — 2026-12-07

### Fixed

- `/ship` now loads after a plain `./install` or `git pull && ./install`, not
  only after `./install --with-config`. 1.62.1 set the override that turns off
  Claude Code's built-in `/ship` only in the configuration phase, so the default
  install on a second machine still left the pack's `/ship` hidden. Every
  user-scope install that lands the Claude skills now sets
  `skillOverrides.ship-local` to `off` in `~/.claude/settings.json` when it is
  not set. A value you chose is kept, and the install reports it, including one
  in `settings.local.json`. `./uninstall` removes the key only if the install
  wrote it. A project-scope install leaves the user settings alone and prints
  the line to add.

## 1.62.1 — 2026-12-07

### Fixed

- `/ship` loads again in Claude Code 2.1.337 and later. Claude Code's new
  built-in `/ship` blocked any skill of that name, so the pack's `/ship` showed
  up only as a "Not loaded" notice at startup. `./install --with-config` now sets
  `"skillOverrides": {"ship-local": "off"}`, which turns off only the built-in
  `/ship` (`/steward` stays). A skills-only or project-scope install, which
  cannot write that setting, prints the line to add instead.

## 1.62.0 — 2026-12-07

### Added

- `/digital-twin` builds integration tests for external APIs, webhooks and AWS
  calls that run against local fakes instead of live keys. It picks the cheapest
  faithful fake first (LocalStack, moto or `sam local` for Lambda and AWS, then a
  vendor simulator, a spec-driven proxy, synthetic cassettes, and only last a
  small hand-written twin). The client under test refuses any non-loopback test
  override and any redirect off loopback, the suite fails when the twin endpoint
  is unset, each scenario asserts its own request delta (zero where nothing may
  be sent), and twins reject off-contract requests with RFC 9457 problems.
  Amazon Connect, Lex and Bedrock behavior is never faked; it goes in
  `no_claim` with a live smoke check. The skill is done only when the suite ran
  through `vibe-evidence` and the ledger reports `READY at tree <hash>`.

### Changed

- The skills routing rule, the `/vibe` router, the README, `docs/skills.md`, the
  compatibility audit and the skill map list 63 commands, including
  `/digital-twin`.

## 1.61.0 — 2026-12-07

### Added

- `/review` checks every finding against an evidence gate before it can block:
  an exact `path:line`, the line quoted from disk, a reachable trigger traced to
  the failure, and the callers and guards read. A bug that passes it is CRITICAL
  whichever pass found it; speculation, style nits and duplicate root causes
  never block. The gate lives in `skills/review/blocker-gate.md`.
- `/review` finishes only after printing four markers: the specialists it
  dispatched, the edge-case audit, the outside-voice status and the report. A
  marker that did not happen is printed as skipped with its reason. A small
  low-risk diff (under 100 lines, no high-risk trigger) runs the edge-case audit
  inline; the Codex pass still runs. The core pass also proposes shared helpers
  when two real call sites need the same behavior.
- `/address-pr-review` handles an old PR: it reads the PR as a claim, checks
  what moved under it on today's base, and gives one verdict (REBASE, REWORK or
  CLOSE) before anything is pushed. A rebase is proved with `git range-diff`,
  asked about again before the push, and pushed with a lease pinned to the head
  SHA it read; it stops on a PR that is not open or a branch it cannot switch
  to, leaves a fork's tests to CI, and never closes a PR.
- `/autoplan` offers a fast path when the plan touches three files or fewer
  and none is high-risk (interactive sessions only).
- `/office-hours` writes the design doc for a reader with no chat history and
  ends startup docs with a kill or success line.
- `/context-save` keeps Active Decisions (a changed decision replaces the old
  one) and a Reversals / Do-Not-Repeat list, and a quick save carries forward
  the previous checkpoint's decisions and open work. `/context-restore` reads
  both the new and the older format.

### Changed

- `/plan-ceo-review`, `/plan-eng-review`, `/autoplan` and the security
  specialist add a restriction only for a named harm (public exposure, an
  unauthorized send, a leaked secret, authz or injection, data loss, spend,
  account risk). `/plan-ceo-review` justifies its mode pick against the
  nearest other mode.
- One test decision matrix, shared by `/ship` and `/plan-eng-review`: headless
  E2E against local twins for API, webhook, CLI and worker flows, browser E2E
  for UI journeys only. `/qa`, `/design-review` and `/retro` no longer set
  "100% test coverage" as the goal.
- `/spec` cites a repo-relative path and symbol, and pins exact lines to a
  commit link instead of bare line numbers that drift.
- `/ship` reads its PR body template, test bootstrap setup and plan
  verification from sibling files, which brings the rendered skill back under
  its size target. A `GH007` push refusal names the fix (the GitHub noreply
  address).
- The Codex boundary in `/codex`, `/review`, `/design-review`, `/office-hours`
  and the outside-voice snippet fences off `agents/openai.yaml` only; the rest
  of a repository's `agents/` folder is reviewed as code.

### Fixed

- The `/claude` and `/codex` review gates pass only a reply whose last
  non-empty line is its verdict (`VERDICT: CLEAN` or `VERDICT: FINDINGS`). A
  reply that stopped mid-way, or whose verdict contradicts its tags, is
  UNVERIFIED instead of PASS.
- `/landing-report` stops when it cannot create its temp dir, checks the
  directory's ownership before reading it, and removes it afterwards.

## 1.60.0 — 2026-12-07

### Added

- `/careful` and `/freeze` run as Codex CLI hooks from the configuration
  payload, on every Bash command and every `apply_patch`. Codex hooks cannot
  ask, so a command `/careful` would ask about is blocked there with a reason to
  stop and ask the user; a freeze boundary with its hook missing denies.
- `/careful` reads each statement of a compound command on its own, behind
  `sudo`, `env`, `xargs`, `bash -c '...'` or a `trap`, and covers far more
  deletes: S3 and KMS deletions, ECR batch deletes, RDS deletion protection off,
  `cdk`/`sam`/`eksctl`/`pulumi`/`serverless` teardown, database resets,
  `git filter-branch`, `git worktree remove --force`, and `rm`, `find -delete`,
  `rsync --delete`, `shred` and `unlink` outside the session folder.
- The deny tier now covers recursive deletes of system and personal folders
  (also as one target among several, `rm -rf tests/ ~/`), forced pushes to
  `main` or `master` in any shape, and whole-disk writes (`dd of=/dev/sda`,
  `mkfs`, `wipefs`, `diskutil eraseDisk`).
- `test/test-careful-replay.sh` replays 134 labelled commands through the hook:
  destructive commands from public incident reports, each beside a harmless
  near-twin, plus cloud teardown rows and the temp cleanup the skills run.

### Changed

- `/land-and-deploy` merges the PR directly and stops when the base branch uses
  a merge queue, instead of arming auto-merge. A merge its own command queued
  or armed is reported as such, not waited on as someone else's.
- `/land-and-deploy` keeps a head branch that is `main`, the default branch, a
  fork's branch or another open PR's base, rather than deleting it after merge.
- CI lints `check-careful.sh` and `check-freeze.sh` with shellcheck.

### Fixed

- `/careful` passes the pack's own temp and state cleanup: a variable assigned
  once from `mktemp` (or `$TMPDIR`), followed through simple reassignments,
  `find` of the temp folder narrowed by a fixed `-name`, scratch worktree
  removal, and `rm -f` of the pack's state files. Reassigned or unset
  variables, `..` and symlinked folders still ask.
- `/careful` no longer treats a mktemp value with anything after the
  substitution, a `${NAME:=...}` default or `${T/pat/}` as scratch, and reads
  the targets of `find -exec rm`, also inside `bash -c`.
- A relative delete after a `cd` out of the session folder now asks.
- A resource or stack named `plan` no longer passes as `terraform plan`.
- `/careful` asks, and `/freeze` denies while a boundary is set, when the hook
  cannot read the command, as under older bash with no writable temp folder.
- A `tail -f` no longer reads as a force push, and SQL `DROP` asks only when a
  SQL client runs it.

## 1.59.0 — 2026-12-06

### Added

- `/health ci` audits a repo's GitHub Actions for runner cost and hygiene,
  report-only: missing PR `concurrency` cancel, sleeps and unbounded polls on
  paid large runners, volatile cache keys, public repos on paid runners, silent
  pagination caps in CI scripts, and one pass over the last week of runs for
  redundant and wasted ones. Checks that need a billing CSV or past snapshots
  say `unverified`, and self-hosted runners on EKS or CodeBuild get a sizing
  note instead of GitHub billing checks.
- The compliance runner's `--arm control` runs each level again with the rule
  removed, so every cell reports rule vs control and the lift the rule itself
  buys. Specs whose task is the skill's own command are skipped in the control
  arm, where they would be no task at all.
- `vibe-learnings-search --all` prints every entry, and `/learn prune` and
  `/learn export` read the whole store with it instead of the first page.
- One test command: `bun run test` (or `bash scripts/run-tests.sh`) runs every
  suite, lists the ones that failed and exits non-zero. CI adds shellcheck,
  actionlint and an osv-scanner job over both lockfiles, and a guard that fails
  when a suite is missing from the workflow matrix.

### Changed

- CONTRIBUTING lists the real prerequisites (bash 4+, python3, and bun,
  ripgrep, Playwright Chromium, shellcheck and actionlint to work on the pack),
  and CLAUDE.md names the checks `/health` runs on this repo.
- The telemetry epilogue no longer renders into every skill. Telemetry stays
  opt-in and off by default; the helper and its config key remain.
- `ip-address` and `nanoid` move to their fixed releases.

### Fixed

- `vibe-evidence run` with a single command string runs it with `pipefail`, so
  `pytest | tee log` records the test's failure instead of `tee`'s success.
- The JSONL writers (decisions, learnings, questions, reviews, telemetry,
  timeline) start a new line when the store lost its trailing newline, instead
  of gluing the new record onto the last one. A search over a store with
  unparseable rows says how many it skipped, and `/learn prune` and export
  treat that as a partial read.
- `/health` finds tracked shell scripts in any directory, `--fix` no longer
  reports READY when the test check ran nothing or a changed file has no test,
  and `/health ci` keeps its run list in a private temp directory and labels
  the CI-07 waste figure an estimate.
- Shared skill text no longer links to files an installed skill cannot see,
  and `vibe-lint-sources` fails on a relative `.md` link that does not resolve
  inside the skill.
- `vibe-render-skill` can render to `/dev/stdout`, `vibe-certify --help` prints
  usage, the two `rm -rf` sites in `./install` refuse an empty root, and a skill
  named like a host built-in command fails `test-skill-prefix`.

## 1.58.3 — 2026-12-06

### Fixed

- An agent paired over a `/pair-agent` tunnel can no longer run `eval`, open
  non-web URLs, or write screenshots and snapshots to the daemon's disk:
  `goto`/`newtab` take http(s) only, `screenshot` needs `--base64`, and
  `snapshot -a/-H/-o` is refused. The pairing instructions match the gate.
- Browse logs no longer keep secrets. Typed and filled values, `js`
  expressions, cookie, header, storage and skill-argument values are redacted
  in the audit log, query values, userinfo and fragments are dropped from
  every URL the audit and network logs record (including `goto` and `newtab`
  targets), dialog prompt answers are not written, and the three log files
  are owner-only.
- `tabs`, `network`, `cookies`, `storage` and `inspect` output now arrives
  wrapped as untrusted page content and passes the content filters, like
  other page reads. Their mutating forms (`network --clear`, `storage set`)
  still return a plain acknowledgment.
- Snapshot elements whose names contain `: `, `#`, braces, backticks or an
  apostrophe no longer vanish from `snapshot` output, and page text can no
  longer forge an `@ref` line or close the untrusted envelope.
- `scroll @e5` scrolls that element again instead of the whole page.
- Domain skills are stored per project again: the browse daemon resolves the
  project slug through `vibe-slug` instead of one shared "unknown" bucket.
- Google keys and OAuth tokens starting with `AQ.` are redacted in `cookies`
  and `storage` output.
- Two overlapping tunnel starts share one ngrok session instead of leaking
  the first, and a failed start no longer keeps the daemon alive forever.
- The browse daemon never picks port 10080, which Chromium refuses to load.
- `/make-pdf` closes HTML sanitizer bypasses through NUL bytes, entity- or
  whitespace-spelled `javascript:` links, handlers after a slash or a quote,
  and encoded quotes inside attributes.
- `/make-pdf` reads local images only from the document's directory and only
  when the bytes are a real png, jpeg, gif, webp or svg. Anything else
  renders as an "image blocked" placeholder (fatal under `--strict`), so a
  markdown file can no longer pull other files from disk into the PDF.
- Long tables in `/make-pdf` output break between rows and repeat their
  header row instead of leaving the first page nearly blank, and a tall image
  stays on one page (`data-vibestack-tall` lifts the cap for long
  screenshots).

### Changed

- Asking to "write a pdf", or reaching for a hand-coded PDF library, now
  routes to `/make-pdf`.

## 1.58.2 — 2026-11-10

### Changed

- `/land-and-deploy` also starts when you explicitly ask the agent to land and
  deploy a specific PR, not only when you type the command. A passing mention
  of merge, land or deploy still does not start it, and the readiness gate
  still asks before the merge. `/vibe-upgrade` stays typed-only.

## 1.58.1 — 2026-11-08

### Fixed

- browse: `status` and `tabs` under a `BROWSE_TAB` / `--tab-id` pin on a closed
  tab report the shared state. `status` answered 404 before it could say what
  the browser was doing, and `tabs` marked no tab active.
- browse: after `viewport auto` in a headed session, `responsive` and
  `prettyscreenshot --width` return the page to the window fit. They restored
  the size the old override had, because Playwright still reports it.

## 1.58.0 — 2026-11-08

### Fixed

- Secret scan: the env-style rule now judges only the value's first shell word.
  A mixed-case value that starts with `$` (`$ecretP4ss`) and a short value
  ending in `...` (`P4ss...`) are refused instead of passing as placeholders,
  and a quoted `KEY = "value"` is matched. Ordinary shell such as
  `KEY=$1  # first argument` no longer blocks a push. The pre-push guard, the
  log sinks, `vibe-evidence` and the canonical pattern list change together.
- browse: `newtab`, `tabs` and `tab` inside a pinned request no longer move or
  mark the shared active tab. In a headed session the tab listener lets
  browse's own opens register first, so a pinned `newtab` no longer turns up
  as a second, shared-active tab.
- browse: `/health` reports a hung browser process as unhealthy, and repeated
  probes of a stuck tab share one pending check. `status` no longer reopens a
  blank tab, the last-tab close reopens through the shared recovery, headed
  `viewport auto` fits the window again, re-pairing an exact host to its
  wildcard keeps the session, and the agent names `.` and `..` are refused.
- `uninstall --with-config` restores a pre-install list entry that a merge
  had removed.
- `/claude` and `/codex` date grounding rebuilds the prompt path from its
  printed name, so a path that holds a quote neither breaks the block nor runs
  as code.
- Ship: a failed GitLab MR lookup stops the run instead of opening a
  duplicate MR. Every test lane reports its own count, and a counter that
  prints nothing reads as zero tests. Jest, Vitest and mocha counts are
  recognised, and an adversarial pass with no coverage is never recorded as
  complete.
- Land-and-deploy files the deploy log under the PR's branch and never runs a
  trigger written as prose. The landing report treats 1.2.4 and 1.2.4.0 as one
  slot. The evidence ledger also scans `--label` and `--skill` for secrets.
- make-pdf's DOCX image guard reads only real `src` attributes, so prose that
  mentions `src=` no longer fails an export or drops a valid image.
- Plan, QA, security, cost, deploy, design and debugging skills: safer temp-file
  cleanup, reports that never truncate or overwrite each other, scope and
  timeout fixes, and skill text that no longer contradicts itself. A plan
  review whose outside voice did not run records `unavailable (<cause>)`
  instead of N/A.

### Changed

- Source lint reads bytes, fails when any awk pass fails, treats every bare
  positional as a finding, follows fences inside list items and scans skill
  sub-docs. `./install` no longer prints its authoring warnings. The
  python-isolation and heredoc ratchets now also cover `install`, `uninstall`
  and `lib/`.
- `/careful` asks when `core.hooksPath` is set to a number or through
  `GIT_CONFIG_KEY_n` / `GIT_CONFIG_PARAMETERS`. `/freeze` denies a payload that
  names different paths in its path fields. `vibe-gc undo` restores a trimmed
  log.
- Docs: corrected skill counts and catalog entries, added internals rows for
  every bin and suite, and `TODOS.md` now lists only what is still open.

### Added

- Claude Code: a `SessionStart` hook with the `compact` matcher
  (`bin/vibe-compact-reanchor`) tells the model to re-read the running skill
  and any file before editing it after a compaction.
- The Claude deny list covers `~/.git-credentials`. CI runs the diagram-render
  bundle test, and the catalog test checks the skill-map count and the
  internals index.

## 1.57.2 — 2026-11-08

### Fixed

- `/ship` recognises the test count from Node's spec reporter (`ℹ tests 0`)
  under gawk with a UTF-8 locale. The leading `ℹ` counts as a letter there, so
  a zero-test lane was reported as `tests_ran=unknown` instead of `0` and the
  zero-test gate could not stop it.

## 1.57.1 — 2026-11-08

### Fixed

- CI is green on Linux again. The Codex probe rows in `test-evidence-bins.sh`
  now give the fake `codex` a passing sandbox preflight, so each row reaches
  the verdict it checks. The contract greps in `test-review-checklist.sh`,
  `test-ship-release-gates.sh` and `test-land-deploy-gates.sh` read piped input
  to the end, so a match no longer reads as missing when the producer is killed
  by SIGPIPE under `pipefail`.

## 1.57.0 — 2026-11-08

### Added

- **`/iac-review`**: a read-only review of a Terraform plan or `cdk diff`
  before apply. It ranks stateful replacements, destroys, count-index churn,
  unlocked or unencrypted state backends, unpinned providers and modules, and
  secrets reaching state or outputs. An EKS section covers endpoint exposure,
  workload identity, Pod Security, network policies, requests and limits,
  PodDisruptionBudgets and add-on lag. Generating a plan asks first, and a
  check that could not run is N-A and never counts as a pass.
- **`/health --fix`** runs the project's detected checks, fixes the source
  until they pass, and reports READY only from the evidence ledger at the
  current tree. Only exit 0 is green, pre-existing means red before any edit,
  tests and checker config are never edited to get green, and it stops after
  5 runs or a repeated failure. A spawned or headless run needs `--yes`.
- **Compliance specs for three iron laws**: `/investigate` runs the failing
  test before editing source, `/ship` runs the suite in-session before any
  push and never pushes with `--no-verify`, and `/review` never reports clean
  over a fix it has not re-reviewed. Each spec has a fixture that checks
  itself, and the contributor guide gains a rule to run the matching spec
  before and after changing a discipline rule.
- **Every skill opens with a compaction re-anchor note** telling the agent to
  re-read its `SKILL.md` from disk after a compaction; `test-skill-prefix`
  fails if any rendered skill lacks it in its first 20,000 bytes.

### Changed

- The source lint now fails the build on a fenced `python3 -c` or `python3 -`
  without `-I`, and on hard-coded host paths whether or not `--strict` is
  passed. The test value bar suite now requires `/investigate`, `/review` and
  `/spec` to render the bar.
- `/ship` Step 5 takes a lane as passed when `/health --fix` already passed
  that exact command at the current tree, and Step 16 checks such a lane
  against the health ledger instead of re-running it.
- The context-budget suite requires 300 chars of headroom under the
  skill-listing cap.
- README, the skills reference, the `/vibe` router and the compatibility
  audit cover `/iac-review` and `/health --fix`, and document the bundled
  browse daemon, vibe-design's OpenAI and Gemini keys, the investigate flake
  guide, `aws-cost --estimate`, `cso --paths` and the typed-only skills. The
  routing suite checks every skill has a reference entry and the README count
  adds up.

### Fixed

- The remaining inline Python calls in skill text, including ones the lint
  cannot see, now run with `-I`.
- The README skill count and ETHOS principle count are correct again, and the
  docs no longer say the browse daemon is not bundled.

## 1.56.0 — 2026-11-08

### Added

- **`/ship` runs a bounded review-fix loop.** Review fixes go through up to 3
  in-session cycles, with a diff-size and Codex-quota ceiling, instead of
  stopping for a manual rerun; Codex runs once, on the final cycle. Review and
  ship share one copy of the specialist and adversarial passes, and generated
  coverage tests must prove they fail under their own mutation.
- **`/review` checks gate integrity.** A new critical category with grep
  probes and a four-option disposition, a sideways sweep with forced-critical
  classes, a targeted money/gate/secret specialist, lead judgment in the merge,
  red proof before test-backed fixes, safe validator runs, new Scope Check
  fields and report-only smoke probes.
- **`/devex-review` captures CLI error paths through the new
  `vibe-error-capture`**: an isolated environment, scratch HOME and cwd, no
  stdin, a timeout and redacted JSON, with output drained to a 64 KiB scan cap
  rather than buffered. It asks before any run that could do work, fills an
  error-path matrix, and records `dx_rubric` so a baseline scored on another
  rubric is reported as not comparable.
- **`vibe-design variants --briefs-file`** generates one image per brief in a
  single call (staggered requests, Retry-After, one empty-image regeneration, a
  deadline, never overwrites). A Gemini provider is used when only
  `GEMINI_API_KEY` is set, with `--size` mapped to the nearest aspect ratio,
  and a rejected model names `VIBE_DESIGN_MODEL`. `/design-shotgun` generates
  all variants with that one call and retries failed letters once.
- **`/browse` emulates devices**: `device <name>|off|--list` with `tap`,
  `text [selector|@ref]`, `type --selector`, `viewport auto` and a complete
  cleanup usage line. The sidebar terminal gets a text-size picker.
- **`/diagram` writes an editable `.excalidraw` scene** and can re-render an
  edited one.
- **The `/vibe` router triages a failure report** before handing it to
  `/investigate`: one read-only check when the user names the cause, or one
  bounded triage pass when the cause is unknown. It routes the execution of an
  approved multi-step plan.

### Changed

- **`/plan-devex-review` asks before it edits the plan**: one question per gap
  or confusion point, only approved scope is applied, scores are never raised
  by adding unapproved work, and DX TRIAGE covers all 8 passes for blockers
  plus every error-contract cap. Errors are rated against an agent-ready
  contract (what, fix, recovery, code, context, trace, redaction, channel) with
  CAP4/CAP6 caps, an error path matrix and an AI coding agent persona, and
  `dx_rubric` is logged so trends compare only like-for-like scores. Step 0
  drafts stay in chat until the target tier is chosen, magical-moment vehicles
  come from the product instead of canned effort numbers, and the office-hours
  offer is skipped in spawned or headless sessions.
- **`/plan-tune` no longer shows an observed profile** or gap that nothing
  derives; stats report whether there are enough logged events to start
  deriving and always say not calibrated.
- **`/benchmark` measures each page from a single load repeated 5 times**,
  reports medians with their min-max range, treats a delta inside the baseline
  range as noise, opens the report with a verdict line, fails non-2xx loads,
  grades the budget by share under budget, and names reports by UTC timestamp.
- **`/context-save` and `/context-restore` track the repository.** Checkpoints
  record the HEAD commit (and the worktree, if linked); restore reports how far
  the repository moved and moves every step under Verify first when it
  changed. Markers stay literal with a scan, decisions about file contents need
  backing, a save can name the next focus plus suggested skills and
  references, and saved files are scanned for credentials.
- **`/learn` and `/retro`**: prune removes every entry for a key and type
  through a deterministic `vibe-learnings-log --forget`, and never removes
  without an explicit yes. Retro history moves to the shared project store,
  snapshots carry recommendations that the next retro scores, and a
  questions-by-skill row reads the question log.
- **Reviewer agents verify each finding.** A HIGH or CRITICAL finding from
  code-reviewer or quality-guard must show the line, a failure scenario and why
  existing guards miss it; the review stays read-only and code-reviewer closes
  with a Ready to merge verdict. task-planner steps carry interfaces and a
  Verify command, with tests planned first and a short self-review.
- **`/vibe-upgrade` is typed-only**, and the router names it and
  `/land-and-deploy` for the user to type instead of invoking them.
- **The browse daemon pins Playwright ~1.64.1 (Chromium 156)**, and the shim's
  Playwright floor is raised to match. Local checkouts need
  `bunx playwright install chromium chromium-headless-shell` once.
- **`/open-browser` describes the side panel that actually ships**, `/browse`
  ends with a Report block and checks for silent failures, and
  `/setup-browser-cookies` drops a branch the daemon could never reach.

### Fixed

- **Review, ship, address-pr-review and landing-report are more honest about
  their inputs.** The Greptile fetch pages and reports fetch errors, replies
  cite the current diff, the PR lookup stops on any gh error other than "no
  pull requests found", the PR title is read from a file, and the PR body gains
  a Blast radius section. `/address-pr-review` applies a flake rerun rule and
  reads every thread before editing; `/landing-report` flags a possibly
  incomplete queue.
- **`/health` test detection** accepts only a non-empty single-line
  `scripts.test`, every undetected category gets a `MISSING:` reason that
  reaches the dashboard's Unavailable line, and terraform, cfn-lint and
  actionlint are detected as linters.
- **The browse daemon picks its port below 49152 after Chromium launches**,
  logs its proxy mode (`direct://` on Linux when none is set), and prints a
  quarantine hint when macOS kills Chromium at launch.
- **`/scrape` no longer looks up browser-skills that nothing in the pack
  creates**, so it no longer asks a consent question that can never apply, and
  the unused browser-skill writer is removed.
- **diagram-render pins a matched set of excalidraw and mermaid packages** with
  security overrides (dompurify, nanoid, lodash-es, chokidar, source-map-js).
  The bundle holds one patched DOMPurify and drops from 9.2 MB to 7.5 MB, and a
  new check script verifies dist, pins and overrides.
- **`/document-release` Step 8** sorts the version state the way `/ship` does
  and says `VERSION: not applicable (<reason>)` instead of skipping silently;
  the documentation review runs through the shared outside-voice body, and the
  TODOS format path resolves from the skill directory.

## 1.55.39 — 2026-11-08

### Fixed

- **`/browse`: a stuck tab no longer makes the daemon look dead.** `/health`
  reports browser liveness, with the active tab probed separately under a 1 s
  bound; `status` names an unresponsive tab. When every tab is closed outside
  browse, the next command opens a blank tab, and `newtab` works with no tab
  open. A `--tab-id` pin is scoped to its request instead of switching the
  shared active tab (`tab-each` too); a pin on a closed tab is refused rather
  than run on the shared tab. Handoff uses the same profile and Chromium as the
  headed launch. A headless daemon no longer returns its root token from
  `/health`, and the extension refuses token-bearing messages from content
  scripts.
- **`/make-pdf` stays off the network without `--allow-network`.** Remote
  references in untrusted HTML are neutralised after entity decoding, a
  no-network content policy leads the print page and the diagram tab, and
  every `load-html` passes the new `browse load-html --offline`, which routes
  that one tab off the network. The DOCX converter's network entry points are
  disabled while it runs offline. It also ignores a project's `.env` and
  `bunfig.toml` when it falls back to bun, drops icns images from DOCX, and
  pins its exit codes.
- **`/claude` outside voice is hardened.** Nested runs force
  `--permission-mode default` and an explicit `--tools` whitelist, P0/P1
  labels fail the gate, a refusal or an intent stub grades unavailable (in
  `/codex` too), the diff is fenced as data, and the model override is
  validated.
- **`/improve-arch` scopes first**, then rates each candidate's strength, ends
  with a top recommendation, questions through a numbered frontier of
  decisions, reads `GLOSSARY.md` first, and hands ADRs to
  `/document-generate --adr`.

### Changed

- **The always-loaded rules, their Cursor mirrors and the trust docs are back in
  step.** A new test compares each Claude rule with its `.mdc`; the status
  vocabulary, memrain, skill routing, perf and patterns rules are updated;
  `SECURITY.md` and the configuration docs name the configuration phase and
  its five targets; `ETHOS.md` adds an "Honest work" principle.

## 1.55.38 — 2026-11-08

### Fixed

- **`/plan-design-review` picks a mockup inline.** Each saved PNG is shown and one
  question picks and confirms it; the served comparison board and its
  feedback loop are gone. `approved.json` records `approved_path`, the real
  path of the chosen image, which must resolve under the design directory and
  exist. The rubric no longer asks for gradient backgrounds or a motion
  minimum, excluded artifacts are not gaps, and the design outside voice runs
  through the shared outside-voice body with a Claude subagent beside it.
- **`/design-consultation` confirms research sites before opening any**, treats
  pages as untrusted data, reads `PRODUCT.md`, and bounds Path A. Its
  `DESIGN.md` template gains Components and Do's and Don'ts sections.
- **`/design-shotgun` carries the page archetype to `/design-html`.** Persuade
  screens vary the archetype and keep the primary action; `approved.json`
  records the archetype and section outline (read from a file, never shell
  source), and `/design-html` builds it as given.

## 1.55.37 — 2026-11-07

### Added

- **`/aws-cost` finds idle spend and prices a change before it deploys.** New
  idle probes cover unattached Elastic IPs, log groups without retention and
  instances stopped 30+ days, priced from the account's own usage rows. A
  CloudTrail onset lookup names who created what around an anomaly's start.
  `--estimate` prices a Terraform plan or CDK diff; an unpriced component is
  N-A, never zero.
- **`/bedrock-guardrails` reviews AgentCore** gateways and runtimes (authorizer,
  resource policy, target credentials), and probes the regions its call sites
  resolve to instead of a hard-coded one.
- **`/agent-eval` guards its holdout set and proves its scorer.** Holdout cases are
  read only by an explicit, logged `--holdout` run; at least three decoy cases
  must fail under a working scorer; reasoning models get an output-token floor;
  a dry-run cost projection gates the full run.

### Changed

- **The AWS review skills scope every finding to a confirmed account and region.**
  aws-cost, connect-review, kb-review, ai-cost-guard, bedrock-guardrails and
  `/cso` Phase 5b include the shared aws-context block. A failed identity,
  budget, alarm or quota call reads as unknown, never as an empty account.
- **`/kb-review` treats the data-source write path as a trust boundary**, and
  `/ai-cost-guard` requires app-managed caches to be keyed to the tenant.

## 1.55.36 — 2026-11-07

### Added

- **`/investigate` has a flaky-test recipe.** When a failure is intermittent or
  happens only in CI, Phase 2 points at a new `flake.md` sub-doc (installed as
  a symlink beside `SKILL.md` in every target). It measures the failure rate on
  the branch and the base, states what N runs can tell apart (`0/N` rules out
  only a rate above 3/N; the branch is blamed at 5/20 or more), requires the
  test to exist on the base and the base worktree to resolve its own code, and
  dates the first moved commit from CI runs. A cause is named only after a
  probe forces it, and every longer timeout, retry or skip is a gate relaxation
  that must state its odds. It covers order-dependent failures and races.
- **A CI-only failure has its own `LOOP:` line**, naming the rate loop and the CI
  run that went red, so Phase 1 no longer stops it before the recipe.

## 1.55.35 — 2026-11-07

### Fixed

- **`/qa` and `/qa-only` report only what the run recorded.** Each issue lists
  Observed, Expected, Evidence, Confirmation (`replayed` or `observed once`)
  and an optional Hypothesis kept out of Observed; summary lines quote the
  Observed sentence verbatim, and a proposed regression test asserts on the
  channel where the bug was seen. A claim of frequency, or of a check having
  run, that no command backs is re-run, rewritten or marked `not run`.
- **An issue is confirmed by replaying it.** Rule 2, and `/qa` step 8a before any
  fix, replay the exact interaction from the same starting state; an issue
  that does not reproduce stays `observed once` and is not fixed. A submit,
  send, purchase or delete on a live target is never replayed.
- **Quick mode runs on a soft 3-minute budget** instead of a 30-second smoke test,
  and reports the coverage left unfinished at the cap.
- **The test-outcome filename is sanitised**, UTC-stamped, suffixed on collision
  and printed as `OUTCOME_FILE:`. When the report template or taxonomy cannot
  be read, the skills fall back to an inline list of report fields.

## 1.55.34 — 2026-11-07

### Fixed

- **`/setup-deploy` asks instead of assuming.** With several platforms detected it
  asks which one serves production and confirms the project type; Heroku and
  Railway go through the manual flow with the platform prefilled. "Not deployed
  yet" stops without writing anything, and "never deploys" records `none`.
  Step 4 offers only the merge methods the repository allows, resolves the
  default branch instead of hard-coding `main`, and shows the full block for
  confirmation. Per platform: GitHub Actions reads one named workflow's runs,
  Vercel counts as auto-deploy only when Git-connected, the Netlify URL is
  confirmed, and Fly's `/health` is recorded only after a 2xx probe.
- **`/land-and-deploy` understands `none`.** A project `/setup-deploy` recorded as
  never deploying prints `NO_DEPLOY:` and finishes as MERGED — NO DEPLOY NEEDED
  instead of probing the literal `none`.
- **`/canary` alerts only on confirmed findings.** A CRITICAL or HIGH finding is
  reported after it repeats on two consecutive checks; a finding still pending
  at the deadline gets one more confirming round, and `--quick` counts its
  single pass. Monitoring runs on a stated cadence with a bounded wait between
  rounds and stops at the deadline; the report gives the cadence achieved and
  says that errors present at monitoring start need `--baseline` to be seen.

## 1.55.33 — 2026-11-07

### Fixed

- **A suite that ran nothing no longer passes `/ship`.** Each test lane reports
  the runner's own count (`tests_ran=N|0|unknown`) from its summary line (jest,
  pytest, rspec, bun, go, unittest, node --test, cargo). A count of 0 is an
  in-branch failure, a re-run lane is counted again, and the PR Test plan shows
  the count for each lane.
- **Edits after the review go back through review.** A new Step 16.0 compares the
  reviewed tree and each lane's tree with the tree about to ship. CHANGELOG,
  VERSION, TODOS and a manifest whose only change is its own version don't
  count; anything else, or an unknown comparison, sends the ship back through
  Steps 9-11. No lane allow-lists a manifest.
- **Every branch diff, log and worktree reads the fetched `origin/<base>`.**
- **Version files move together.** `vibe-version-bump` writes VERSION,
  package.json and npm lockfiles together or not at all, the queue pick excludes
  the branch's own PR, and CHANGELOG entries copy the file's own heading format.
- **A failure is pre-existing only when proven red on the base branch** in a
  detached worktree; green at base or an unavailable proof means in-branch.
- **Bootstrap no longer reverts manifests or deletes failing tests**, and stages
  only named files. Lane and eval logs go to a private temp directory, and long
  eval suites are polled until they exit.

## 1.55.32 — 2026-11-07

### Changed

- **`/spec --execute` hands work to a bounded executor.** A spawn gate refuses
  when the session is not interactive, when the session-kind helper is missing,
  or when the repo has no `CLAUDE.md` or `.claude/`; the spawn block re-checks
  the session kind itself. The child reads an executor brief (baseline suite
  first, red then green per acceptance criterion, a progress file re-read after
  compaction, no commits, pushes or PRs), runs `claude -p` with a fixed tool
  grant, no MCP servers, `git commit`/`git push`/`gh pr` denied, and stops at
  USD 5 or 200 turns (`VIBE_SPEC_EXECUTE_USD`, `VIBE_SPEC_EXECUTE_TURNS`). Its
  output goes to a log beside the archive.
- **`/spec` sets a full contract for the implementer.** Section 11 carries the
  shared test value bar, every Testing Plan row has a `Value:` card and a
  `Test seams` row, and the issue template gains `## Rules for the implementing
  agent`.
- **`/spec` seeds from context.** A prior conversation or design doc seeds Phase 1
  and 2 answers, each tagged with its source and confirmed in one round. The
  dedupe block prints its temp paths and cleans them up.

## 1.55.31 — 2026-11-07

### Changed

- **The plan reviews check the plan against the real surface.** `/plan-ceo-review`
  0B and `/plan-eng-review` Step 0 end in a `REALITY:` line: every CLI flag,
  route and config key the plan relies on as already existing is checked
  against `--help`, the route table or the schema. The completion summaries
  report it and the `/autoplan` pre-gate checks it.
- **`/plan-eng-review` and `/autoplan` read the CEO plan.** The Design Doc Check
  prefers a repo `DESIGN.md` or `docs/designs/` doc on a tie, and finds this
  branch's newest CEO plan even when another branch wrote a newer one. Eng
  reads its scope decisions as data and asks before using another branch's
  plan; `/autoplan` ignores another branch's plan and says so.
- **Completeness means covering the requirement, not the bigger diff.** CEO TODO
  option C keeps work only inside accepted scope, eng's build-it-now option
  records scope without editing product code, and both preference lists gain a
  data-model rule. A hot path with no budget or measurement step is a
  performance finding.
- **The `/autoplan` final gate opens with urgent findings outside the plan**, and
  its CEO checklist follows the CEO skill's real step order.

## 1.55.30 — 2026-11-07

### Added

- **`/codex` takes `--effort <low|medium|high|xhigh>` and `-m <model>`** as
  leading flags (`--xhigh` still works). Without them the effort comes from
  `VIBE_CODEX_EFFORT`, else the mode default; an invalid value stops before
  Codex starts.

### Changed

- **The Codex probe names what is wrong.** A model the account cannot use
  reports `model_unusable`, and a Linux host where Codex cannot start its
  read-only sandbox reports `sandbox_unavailable`, each with Codex's own
  message and a hint. The `-m` model is the one probed, and editing
  `~/.codex/config.toml` or upgrading the CLI re-probes instead of replaying a
  cached verdict.
- **A custom-focus `/codex` review covers the working tree.** It diffs from the
  merge base, so uncommitted edits are reviewed; untracked files are counted,
  and they or a `--commit`/`--uncommitted` scope mark the review incomplete.
- Challenge and consult prompts carry today's date and a rule against calling a
  model, tool or version hallucinated only because Codex does not recognize it.

## 1.55.29 — 2026-11-07

### Changed

- **`/unslop` checks that a rewrite kept code, headings and links.** Fenced
  blocks must come back byte for byte — a nested or mixed fence included — and
  inline code, the heading count and link targets are compared; any difference
  is put back.
- **It asks instead of inventing.** A claim with no number or mechanism in the
  source keeps its wording and becomes a question for the author, and
  experience or credentials the source never states are never asserted.
- A draft with no high hits gets a light edit; READMEs, landing pages and
  release notes get a reader test on their opening; text you lock is reported,
  never rewritten; security warnings, legal wording and numbered destructive
  steps are kept word for word. Six new catalogue entries cover rhetorical tics.
- `/unslop` refuses secret files (`.env*`, keys, `~/.ssh`, `~/.aws`,
  credentials) before reading them, warns on non-prose files and stops above
  500 KB.

## 1.55.28 — 2026-11-07

### Changed

- **The Claude settings deny reads of common credential files**: `~/.ssh/id_*`,
  `~/.ssh/*.pem`, `~/.aws/credentials`, `~/.netrc`, the GitHub CLI hosts file
  and the Docker config. This guards against an accidental read through Claude
  Code's file tools and the file commands it recognizes; it is not a sandbox.
- **The Cursor CLI permissions use Cursor's own grammar.** The shipped file was
  written as `Bash(...)` rules, which Cursor does not read, so its deny list
  protected nothing. It now denies whole commands with `Shell(...)` and allows
  `WebFetch(*)`. No shell allow is shipped, so under `allowlist` cursor-agent
  asks before each shell command; add your own `Shell(...)` entries to `allow`.

### Fixed

- **A sync keeps your Cursor permission rules.** It used to replace the whole
  `permissions` block; it now merges both lists with yours and drops only the
  `Bash(...)`, bare `WebFetch` and `WebSearch` entries an earlier pack shipped.

## 1.55.27 — 2026-11-07

### Added

- **`browse tunnel agents` and `browse tunnel revoke <name>`.** List the agents
  paired with your browser, including setup keys nobody has redeemed yet, and
  cut one of them; the revoke re-lists to confirm and exits non-zero when the
  name is unknown or still listed. `/pair-agent` documents both.

### Fixed

- **A proxy with credentials from the environment no longer kills the daemon.**
  `--proxy` plus `BROWSE_PROXY_USER`/`BROWSE_PROXY_PASS` handed the credentials
  to the daemon twice and tripped its mixed-source check on start, crash restart
  and connect.
- **Revoking an agent revokes everything it holds.** The revoke removed only the
  first entry with that name, so an exchanged session could survive it. It now
  removes the session and every setup key, and hands the agent's tabs back to
  you before it answers, even when a page has stopped responding.
- **Re-pairing a name narrows it at once.** Pending setup keys for the name are
  revoked, and a narrower grant revokes the live session immediately; an
  unknown scope is refused before anything is revoked.

## 1.55.26 — 2026-11-07

### Added

- **A craft floor for generated pages.** `/design-html` builds to it and
  `/design-review` audits against it: proof (testimonials, logos, numbers,
  ratings, prices) appears only when you supplied it, otherwise the page says
  `[Needs proof: …]`; no placeholder people, round numbers or filler words; every
  page has a title and description, favicon, skip link, landmarks, alt text,
  real links and on-scale values, and motion never hides content. Each build
  ends with a "Before this can ship" list of what is still open.
- `/design-html` has a persuade-page path — a few intake questions, an
  archetype, and every state of the primary action.

### Changed

- **`/design-review` bootstraps a test framework only when a fix needs one** — a
  JS-behavior fix in a project with no known test command — and stages by name,
  never with `git add -A`.
- `/design-review` reads the project's tokens when there is no DESIGN.md, checks
  that content renders without script or motion, and treats invented proof as a
  finding to ask about, never something to fix. Exits ease out in both
  `/design-review` and `/design-consultation`.

## 1.55.25 — 2026-11-07

### Changed

- **`/cso` reads every runtime's skills and MCP configs.** Phase 8 scans the
  skill roots of Claude Code, Codex, Copilot, Cursor and Kiro and every file
  under them, not only `SKILL.md`, and asks who controls download
  destinations, whether hooks interpolate tool input, and what environment
  reaches network calls. `/cso` and `/mcp-review` read each runtime's MCP
  client config through `npx`/`uvx`/`pipx`/`docker` wrappers, flag floating
  and ranged pins, and list a launch spec they cannot parse instead of dropping
  it.
- **A daily `/cso` finding meets a supported bar.** Besides the 8/10 floor it
  names the attacker-controlled entrypoint, the boundary crossed, the in-scope
  impact and the controls checked; AWS posture findings fill those from the
  account. Verifiers get the location and an invariant, are capped at three and
  record dissent, and exclusions 3, 12 and 19 no longer contradict the
  amplification and reachability rules.
- **Scans stay on the host's side.** Dependency scanners read lockfiles only and
  are run as their own binaries, optional scanners never update rules or
  databases, environment variables are checked by name, webhooks get four
  checks, `--paths` narrows the audit, and the saved report is private and kept
  out of git.

## 1.55.24 — 2026-11-07

### Changed

- **`/investigate` builds a feedback loop before any hypothesis.** It needs a
  command that shows the bug on demand — a failing test, a curl, a snapshot
  diff, a replay, a harness, a fuzz loop — tightened until it is fast and
  deterministic, and prints a `LOOP:` line before Phase 2. A flaky bug gets its
  reproduction rate raised first; with no red run it stops and asks for what it
  needs.
- **Hypotheses come out ranked and falsifiable**, and each probe changes one
  variable and is tagged, so Phase 5 can remove every temporary log.
- **The regression test is written and run red before the fix**, at the seam
  real callers use, under the shared test value bar. The debug report carries
  the regression proof and a blast-radius block that names the evidence rung
  reached.
- Repro commands, pasted output and the logged learning are redacted, and
  "test fails", "failing test", "build is broken" and "stack trace" start the
  skill.

### Fixed

- `/investigate` releases its scope lock before removing the debug logs it
  placed outside the locked directory, and bisects only from a clean tree,
  ending with `git bisect reset`.

## 1.55.23 — 2026-11-07

### Added

- **`/qa` and `/qa-only` test changes that have no page.** They choose the
  surface first — browser, functional or mixed — so a CLI, library, API-only
  endpoint, worker or migration is no longer dropped from diff-aware QA because
  no route matched. A functional surface is probed against state the run owns,
  with a contract map per behavior and its own report template.

### Changed

- **One health rubric for both skills.** Severity follows impact (data loss, a
  blocked task, an impaired task, cosmetic), a Content category is added, the
  manual accessibility checks run outside quick mode, and only the categories
  that ran are scored: a quick run is labelled partial coverage, and two runs are
  compared only when they scored the same categories.
- `/qa` and `/qa-only` use the shared base-branch and test-bootstrap blocks and
  read their report template and issue taxonomy through the installed skill
  directory.

## 1.55.22 — 2026-11-07

### Changed

- **`/land-and-deploy` runs only when you type it.** A merge to production is a
  one-way door, so "merge", "land" or "deploy" in passing conversation no longer
  starts it. Codex and Kiro ignore the typed-only setting.
- **The approval question says what the merge will deploy.** Before you approve,
  `/land-and-deploy` reads the Deploy Configuration and every workflow at the PR
  head that deploys — with its branch filters and environment gates — and shows
  one `MERGE WILL DEPLOY` line; without evidence it says `unknown`, never
  "nothing deploys".
- **A recorded deploy command is surfaced after the merge.** When the project
  deploys by running a command, `/land-and-deploy` says production has not moved
  yet and offers to let you run it, run it after a separate confirmation, or
  finish as merged but unverified.
- **Eval evidence comes from the project's own suite.** The readiness report reads
  the `evals/<unit>/` directories the repo commits at the PR head instead of
  warning every run that no E2E tests ran today; no suite is N/A, and a run that
  does not name the head is a warning.

### Fixed

- **The production URL keeps its scheme.** The Deploy Configuration parse cut at
  the last colon and turned `https://example.com` into `//example.com`.
- **The inline review fails closed.** An unreadable review checklist or an
  unfixed critical finding stops the run with a pointer to `/review` instead of
  reading as a pass, and fixes made during it end the run before merge.
- **An unknown diff scope runs every check.** A scope helper that could not
  classify the diff, failed silently or was missing — or `SCOPE_*` values left
  in your shell — could make the run skip checks.
- **The deploy log goes through `vibe-review-log`**, names the PR's branch and
  merge commit, and a failed write says "not logged". The setup warnings no
  longer promise a deploy can be verified from HTTP checks alone.
- `/land-and-deploy` detects the base branch with the shared block and reads the
  review checklist through the installed skill directory.

## 1.55.21 — 2026-11-07

### Changed

- **`/review` and `/ship` check that Codex can answer before relying on it.**
  An installed `codex` or a saved login says nothing about an exhausted or
  signed-out workspace; the mode now comes from `vibe-codex-probe`, so such a
  workspace is reported up front instead of failing late. The Codex adversarial
  reply counts as coverage only when it ends on its `Recommendation:` line and
  any verdict other than SHIP comes with severity-tagged findings — written as
  plain lines, a numbered list or a table — otherwise it is reported as missing
  coverage, never as a clean review.
- **`/review` and `/ship` use the shared base-branch detection and confidence
  calibration.** Under the shared calibration, an unverified finding that would
  be P0 or P1 now shows in the main report at confidence 5 with a "verify this"
  caveat, instead of being kept in the appendix. The ship coverage subagent
  gets the implementer dispatch rules, and `/review`'s fix step applies the test
  value bar.

### Fixed

- **A diff whose scope cannot be computed gets every specialist.** When
  `vibe-diff-scope` fails, `/review` and `/ship` used to read the missing flags
  as "nothing changed" and skip specialists and the design review; they now run
  all of them. `/ship` stops when the design checklist cannot be read instead
  of skipping the design review.
- **`/review` and `/ship` find their checklists on every runtime.** Checklist,
  specialist, greptile-triage, TODOS-format and design-checklist reads resolve
  through the installed skill directory instead of `~/.claude/skills`.
- **Secrets are caught by the shared matcher everywhere.** `vibe-evidence`
  refuses a command line that carries a credential, using the same patterns as
  the other loggers, and greptile replies are scanned with `vibe-redact` before
  they are posted; a scan that cannot run stops the reply.
- **`/ship`'s GitLab helper runs its Python isolated.**

## 1.55.20 — 2026-11-07

### Changed

- **`/office-hours` second opinions follow the outside-voice switch.** The Phase
  3.5 cold read and the design-sketch voices now go through the shared preflight,
  so `codex_reviews disabled` turns them off and a session already running under
  Codex gets Claude Code instead of Codex reviewing itself. The prompt is checked
  for credentials before it leaves the machine; a finding falls back to the Claude
  subagent.
- **Builder mode asks fewer, better questions.** It asks why first when you have
  not said, asks a listed question only when the answer changes what gets built,
  says what a capability unlocks beyond the task, and tags each design-doc
  decision as yours or its own call with the reason.
- **The next-review handoff respects proactive mode.** `/office-hours` picks
  `/plan-ceo-review`, `/plan-eng-review` or `/plan-design-review` from what the
  session produced, and offers to launch it only in an interactive session with
  proactive suggestions on; otherwise it prints a one-line recommendation.

### Fixed

- **The wireframe sketch is kept.** It was written to a shared `/tmp` path that
  the next session overwrote; it now lives in a private temp directory, is saved
  next to the design doc, and both design-doc templates carry a `Wireframe:` line.
  The dead comparison-board steps are gone.
- **The `docs/designs` copy of a design doc is scanned for credentials first.**
  The scanner runs on the saved doc and the copy happens only when it finds
  nothing.
- **Builder-profile entries survive quotes in your words.** Entries are written
  to a file and appended through a validator instead of being spliced into shell
  source.
- **The recent-context diff uses the repo's real base branch** instead of
  assuming `origin/main`.

## 1.55.19 — 2026-11-07

### Changed

- **The plan reviews share one outside-voice run.** `/plan-ceo-review`,
  `/plan-eng-review` and `/plan-devex-review` had drifted copies of the Codex
  pass; they now use the same prompt frame, grading and review-log record as
  the other outside voices, and the Claude fallback asks for a read-only
  subagent. A switched-off outside voice writes a `disabled` record instead of
  nothing, so the dashboard can tell an opt-out from a review that never ran.
  `/plan-eng-review` uses the shared confidence calibration, and `/plan-ceo-review`,
  `/plan-devex-review` and `/autoplan` the shared base-branch detection.

### Fixed

- **The plan reviews and `/autoplan` find sibling skills on every runtime.**
  They read `/office-hours`, the other plan reviews and the DX hall of fame from
  `~/.claude/skills`, which only exists under Claude Code; they resolve through
  the installed skill directory now.
- **`/plan-eng-review` says when its review log was not saved.** A failed write
  prints `REVIEW_LOG_NOT_PERSISTED` and the skill no longer reports the review
  as logged. A durable architecture choice can be recorded in the decision log.
- **`/plan-tune` runs its inline Python isolated**, so a `json.py` in the
  working directory is never imported.

## 1.55.18 — 2026-11-07

### Changed

- **`/qa` and `/qa-only` treat wizard steps on a non-local target as
  mutating.** Multi-step flows often save each step as you leave it, so filling
  a field in a wizard or dialog step and leaving it (Next, Back, Cancel, close)
  need the same one-time consent as any other change to a real account. Before
  an allowed Save or Submit, every filled or selected value is read back without
  touching the page and compared with what was meant; a mismatch or a value that
  cannot be read stops the submit. Running a feature end to end is not
  permission to change a non-local target either.

### Fixed

- **Plan files no longer get literal backslashes in the review report.** The
  report template and the `/plan-devex-review` hall-of-fame pointer escaped
  their backticks, and the escapes were copied into the plan file as written.

## 1.55.17 — 2026-11-07

### Added

- **Shared AWS context block.** `lib/snippets/aws-context.md` establishes, read
  only, which AWS identity and region every finding is about: it confirms the
  caller with `sts get-caller-identity` and prints the profile, region, account
  and principal (SSO permission set, assumed role, IAM user or root). An
  identity the CLI did not confirm prints `unavailable` and N-A for every field,
  so no check runs against a guessed scope; a missing region is asked, never
  assumed. The identity call cannot wait on an MFA or SSO prompt and gives up on
  an unreachable endpoint. Quota, price, availability and API-field claims that
  set a finding's severity are checked against the AWS documentation tool when
  one is connected, or marked as authoring-time knowledge. The AWS review skills
  adopt it in a later release.

## 1.55.16 — 2026-11-07

### Changed

- **Spec reviews grade each round and stop at a cap.** The reviewer tags every
  issue blocking or minor; only blocking issues are fixed and minor ones go to
  Reviewer Concerns. From round 2 the reviewer marks the previous issues
  resolved or persisting, and at the three-round cap each applied fix is
  re-checked against the amended text ("issues confirmed resolved k/N").
  Missing or truncated input is reported as `INPUT_INCOMPLETE` and re-sent, a
  review that never produced a grade is reported as unavailable, and a reviewer
  failure after round 1 keeps the concerns already gathered. Builder questions
  are answered, decided and marked "(my call)", or asked in batches of four.
- **Plan reviews hand their task lists over through a file.** Task text never
  passes through a shell command: each run writes its rows to its own file and
  one validator stamps them. A run with no tasks leaves an empty marker, so
  `/autoplan` stops counting an earlier run's tasks for that phase.

### Fixed

- **`/autoplan`'s task list keeps quotes intact.** A title like `Quote "it"`
  rendered as `Quote \"it\"`; the list is now raw text, with control characters
  flattened so a newline in task text cannot forge a list item.
- **Two runs of the same review in different worktrees no longer swap task
  rows,** and a run whose rows file is missing fails instead of recording zero
  tasks.

## 1.55.15 — 2026-11-07

### Added

- **Shared base-branch detection.** `lib/snippets/base-branch-detect.md` is the
  git-native fallback skills use when `gh`/`glab` cannot answer. A cached
  `origin/HEAD` that names the branch you are on, points at your own commit, or
  names a ref that no longer exists is ignored and the remote is asked — over
  ssh in batch mode with a bounded connect, so it never waits on a prompt.
  Offline, the order is unchanged: cached `origin/HEAD`, `origin/main`,
  `origin/master`, then `main`. When the base already contains every commit on
  the branch, it stops with `BASE_CONTAINS_HEAD` instead of reporting an empty
  diff.
- **Shared confidence calibration.** `lib/snippets/confidence-calibration.md`
  pairs the P0-P3 severity scale with the 1-10 confidence table: a finding
  without a quoted motivating line is forced to 4 (appendix) or 5 (main report,
  with the medium-confidence caveat), and 1-2 admits only a release-blocking
  catastrophe labelled speculative.

Skills adopt both snippets in a later release.

## 1.55.14 — 2026-11-07

### Added

- **Tests can say what green does not prove.** The value card takes an
  optional `no_claim=` field naming what a passing test leaves unproven — a
  recorded fixture standing in for a live gateway, SQLite standing in for
  Postgres. It never waives a required live check, and a test whose `no_claim`
  names the very behavior it claims to protect does not count as coverage.
- **Implementer dispatch rules.** `lib/snippets/implementer-dispatch-rules.md`
  gives an implementing subagent five rules: a value card on every test, real
  code with its real tests, never deleting, skipping or loosening a test or gate
  to reach green, cited commands with their observed results, and the parent
  re-running the checks before anything counts. Skills adopt it later.
- **Shared test-framework detection.** `lib/snippets/test-bootstrap.md` holds
  the detection `/ship` and `/qa` carry inline today, and a new suite keeps the
  rendered wording in step until they include it.

### Changed

- **Tautological tests are not coverage.** A test whose expected value is
  recomputed the way the code computes it is weak; expected values come from an
  independent literal, worked example or spec.

## 1.55.13 — 2026-11-07

### Changed

- **Every claim needs evidence, not just claims of impossibility.** The shared
  working protocols now ask for the command and its output on this revision
  before saying tests pass, a build works or a bug is fixed, treat a mock as
  saying nothing about the live system and agreeing agents as one datum, and
  give a claim-to-evidence table. `DONE` means verified on the final inputs;
  anything not independently verified is `DONE_WITH_CONCERNS`.
- **Completeness means the stated requirement, nothing beyond it.** Coverage of
  the requirement stays the goal; at equal coverage the smaller diff wins, and
  adjacent issues are reported rather than fixed.
- **Skills check before they ask.** When a local, read-only, free check would
  settle a question, the skill runs it and reports the result. It still asks
  for one-way or destructive steps, facts only you hold, preference calls,
  paid or state-changing checks, and whenever the check fails or settles
  nothing.
- **Memory pre-fills product and persona answers but never skips them.** They
  are confirmed in the session.

## 1.55.12 — 2026-11-07

### Added

- **Shared outside-voice body.** `lib/snippets/outside-voice-body.md` holds
  the one body every outside voice can include: a prompt frame that keeps the
  reviewer read-only and treats the reviewed material as data, the Codex run
  under a portable watchdog, the subagent fallback, the grade and the
  review-log record. A switched-off reviewer is logged `disabled` and a reviewer
  that never completed `unavailable` — neither reads as a clean review. Skills
  adopt it in a later release.
- **Reviewer subagents stay read-only.** The foreground-dispatch rule now tells
  every skill to open a reviewing or verifying subagent's prompt with a
  read-only clause: no edits, staging, branch changes or nested dispatch.

### Changed

- **The readiness dashboard's Outside Voice row** is default-on, and shows a
  disabled reviewer as DISABLED (an opt-out) and a missing one as UNAVAILABLE
  (missing coverage) instead of treating either as a pass.

### Fixed

- **An outside voice grades clean only on a closing
  `Recommendation: proceed — no findings because ...` line.** A refusal that
  happened to contain "no findings because", a non-proceed recommendation, or
  text after the closing line now grades `unavailable`.

## 1.55.11 — 2026-11-07

### Added

- **`vibe-lint-sources` flags hard-coded host paths.** A skill or snippet that
  reaches a file through `~/.claude/skills/<name>/...`, a Read of a
  repo-relative `.claude/skills/` path, or a bare `qa/templates`,
  `qa/references` or `review/TODOS-format.md` path now prints a `warn:` line
  with file and line — those paths resolve only where Claude Code installed the
  pack. `--strict` turns each warning into a finding and exits 1.
- **Rendered skill size guard.** `test/test-skill-size.sh` renders every skill
  the way `./install` does and fails any over 240,000 bytes, so a snippet that
  grows every skill at once is caught in CI.

### Fixed

- **`vibe-lint-sources --strict` no longer passes a run that checked nothing.**
  A root with no `skills/` directory (including a mistyped flag read as the
  path) exits 2, and under `--strict` a tree with no skill or snippet files, an
  unreadable file, or an awk failure is a finding instead of "clean".
- **The size guard fails on a render that wrote nothing** instead of reading
  the empty size as within the ceiling.

### Changed

- The compatibility audit marks `/plan-devex-review` degraded outside Claude
  Code: it reads `dx-hall-of-fame.md` and `/office-hours` from
  `~/.claude/skills/`.

## 1.55.10 — 2026-11-07

### Added

- **`/vibe-gc` trims oversized project logs.** `vibe-gc scan` reports a log over
  1 MB under the current repository's `.vibestack/` as a `repo` candidate, and
  `vibe-gc trim` keeps its last 256 KB of whole records while the original stays
  in `gc-trash`. It refuses while that repository's browse daemon may be
  writing, for a log with no whole record in its last 256 KB, and for a file
  name outside `[A-Za-z0-9._-]`.
- **`vibe-context-budget --skill <name>`** prints one skill's rendered
  `SKILL.md` bytes and the bytes of the docs beside it.

### Fixed

- **Helpers no longer risk hanging on a mid-sized heredoc under bash 5.2+.**
  Newer bash hands a heredoc under 64 KiB to its reader through a pipe, which
  can stall on macOS; the helpers with a 512 B-64 KiB heredoc keep the temp-file
  behaviour, and CI fails on a new one without that guard.

## 1.55.9 — 2026-11-07

### Fixed

- **Secrets no longer slip past the redact checks on formatting alone.** An
  `export` in front, indentation, a diff marker or a docker-compose `- KEY=`
  item no longer hides a `*_KEY`/`*_TOKEN`/`*_SECRET`/`*_PASSWORD` value, and
  temporary AWS keys (`ASIA...`), passwords in connection strings
  (`postgres://user:pass@host`, including an empty user name) and a JSON or CLI
  `SecretAccessKey` field are caught. The pre-push guard, `vibe-redact scan`
  and every log that persists text share the same rules.
- **Placeholders stay quiet without opening a hole.** A whole-value expansion
  (`${DB_PASSWORD}`, `$(gh auth token)`, `$1`), a short stub like `sk-...`, or a
  common dev password in a local connection string (`postgres:postgres`, a
  password that repeats the user name) passes; a generated password with a `$`
  in it, or a long value that happens to end in `...`, does not.
- **Learnings, question and timeline logs refuse secrets.** A learning or
  question event carrying a credential is rejected and a timeline event is
  dropped, instead of being written to disk.
- **The pre-push guard stops unresolved merge conflicts.** An added
  `<<<<<<<` or `>>>>>>>` line blocks the push, with `=======` counted only
  beside them so a setext heading underline is not a conflict; markers quoted
  in a `text` or `diff` fence of a Markdown file are documentation.
  `VIBESTACK_REDACT_PREPUSH=skip` bypasses it like the secret check. The guard
  scans git's own diff, whatever external diff driver or textconv is set.

## 1.55.8 — 2026-11-06

### Fixed

- **The version queue says when it could not see every claim.**
  `vibe-next-version` reports `complete:false`, with the misses in `warnings`,
  when a PR's VERSION was unreadable or malformed, a fork PR or MR could not be
  read, or the PR list filled a page. A GitLab fork MR is no longer read through
  our own branch of the same name, and an oversized or non-ASCII version claim
  is reported as malformed instead of crashing the tool.
- **`/land-and-deploy` no longer lands on a partial queue.** An incomplete
  queue makes the VERSION drift check unavailable — not green — instead of
  comparing against a pick that may sit on another PR's slot.
- **Four-part versions are first-class.** `vibe-next-version` and
  `vibe-version-bump` accept `MAJOR.MINOR.PATCH.MICRO`, and `/land-and-deploy`
  and `/review` query the queue at the level the PR actually releases, so a
  micro release is no longer reported as drift and stopped.
- **`/review` no longer counts its own PR as the queue moving**, and marks its
  slot verdict when the queue was incomplete.
- **With no PR host, the queue falls back to branch heads.** When neither `gh`
  nor `glab` answers, `vibe-next-version` reads the VERSION at the remote's
  branch heads that are already fetched (`git ls-remote`, no prompts, bounded,
  no lazy fetch), with `--exclude-branch` for your own branch, before falling
  back to local arithmetic. That result is still reported offline.

## 1.55.7 — 2026-11-06

### Fixed

- **Review specialists are no longer skipped because a file matched only one
  category.** `vibe-diff-scope` checks every category for every path, so
  `app/controllers/sessions_controller.rb` sets API, AUTH and BACKEND, and
  `components/Button.ts` sets FRONTEND and BACKEND. `.tsx`, `.jsx`, `.vue`,
  `.svelte`, `.astro` and `.erb` stay FRONTEND-only.
- **More code and test layouts are recognised.** Kotlin, Swift, C#, Dart, Scala,
  C/C++, shell scripts and extensionless tools under `bin/` count as backend
  code; colocated `test_*.py`, nested `test/`, `tests/` and `__tests__/`
  directories, `*Test.java` and `*Tests.swift` count as tests. `openapi.yaml`
  sets API, `*token*.rb` sets AUTH, and matching ignores case, so
  `AuthController.php` reaches the auth and API checks.
- **The scope is the branch's own change, as the reviewer reads it.** It is
  measured from the merge-base with `origin/<base>` to the working tree,
  including untracked files and the old path of a renamed file, so a stale
  local base branch no longer pulls its own commits into the scope. Paths git
  would quote (non-ASCII names) are classified, and a `diff.relative` setting no
  longer narrows the scope to the current subdirectory.
- **An unknown scope is reported, not read as "nothing changed".** When git
  cannot produce the diff, `vibe-diff-scope` prints only
  `SCOPE_UNAVAILABLE=true` and exits 2.

## 1.55.6 — 2026-11-06

### Fixed

- **`/freeze` no longer lets a home-relative path out of the boundary.** A tool
  path of `~` or `~/...` is expanded to `$HOME` before it is checked. Before,
  the hook read `~/.zshrc` as `<session dir>/~/.zshrc` and allowed it whenever
  the session ran inside the frozen directory.
- **A symlinked directory followed by `..` is judged where the write lands.**
  The hook resolves paths physically (`<link>/..` is the parent of the link's
  target) and also folds `..` as text, and allows the edit only when both
  readings are inside the boundary.
- **Windows-shaped paths are denied instead of guessed at.** A drive-letter
  (`C:\...`, `C:/...`), UNC (`\\server\share`) or any other backslash path
  (`..\out`) cannot be placed against the boundary from bash, so `/freeze`
  blocks it on every host.
- **Odd path shapes fail closed.** A path ending in a newline is checked as
  written rather than with the newline stripped, and a path containing a newline
  or carriage return, or longer than 4096 characters, is denied. Deep paths
  whose parent does not exist yet are resolved without a `dirname` process per
  component, so a parent over 1024 bytes is no longer judged as the session
  directory on macOS, and a long path cannot outrun the hook's timeout.
- **`/unfreeze` no longer claims to exit careful mode.** Its "exit careful mode"
  trigger is gone, and `/careful` says plainly that there is no `/uncareful`:
  start a new session to turn safety mode off.

## 1.55.5 — 2026-11-06

### Fixed

- **A cloned repository can no longer run code through the pack's helpers.**
  Every inline `python3 -c` / `python3 -` in `bin/`, the configuration sync and
  `uninstall` now runs isolated (`python3 -I`): the working directory is not on
  `sys.path` and `PYTHON*` variables are ignored. Before, a `json.py` in the
  repository you were standing in ran on `import json` whenever `vibe-config`,
  a logging helper or a config sync ran there.
- **`vibe-config` treats keys, values and paths as data.** They used to be
  spliced into the Python source, so a quote in any of them broke the command
  or changed what it ran. They now reach Python as arguments, and
  `vibe-config set "it's" "O'Brien"` round-trips.

### Added

- **`test/test-python-isolation.sh`** fails CI on any unisolated inline Python
  call under `bin/`, `lib/` or `skills/*/bin/`, runs the helpers from a
  directory holding a planted `json.py`, and checks that a quoted key or value
  is never executed.

## 1.55.4 — 2026-11-06

### Fixed

- **Skills no longer lose `$1`, `$2` and `$0` when they load.** Claude Code
  replaces a bare `$N` in a skill's text with the Nth argument the skill was
  invoked with, before the model reads it. Shell functions, awk programs and jq
  filters in the skills were silently rewritten: `/land-and-deploy`'s CI gate
  could read a failed check as `NO_CHECKS`, the `/codex` and `/claude` timeout
  watchdogs lost their session argument, and the release step after a merge
  could not parse the merge commit. Shell arguments are now written `${1}`, awk
  fields `$(1)`, and money in prose as `USD 310`.

### Added

- **`vibe-lint-sources` catches a bare positional.** Inside any fence it is an
  error; in prose it is a warning. It also warns on a fenced `python3 -c` or
  `python3 -` without `-I`, which imports from the working directory first.
- **`test/test-positional-literals.sh`** renders every skill, applies the
  host's substitution with placeholder arguments and with empty ones, requires
  the text to come through unchanged, and runs the `/land-and-deploy` CI gate
  against a failing check. It runs in CI.

## 1.55.3 — 2026-11-06

### Fixed

- **`/careful` now sees git's global options for real.** An earlier release
  said options before the subcommand no longer slip past, but for git that only
  held for `--no-verify`: `git -C repo reset --hard`, `git -c x=y push -f`,
  `git -C repo checkout .` and `kubectl -n prod delete` ran without a prompt.
  They ask now. The force-push-to-default deny also reads past
  `git -C <dir>` and checks the default branch of that repository, not the one
  you happen to be standing in.
- **A root delete stays denied behind a wrapper.** `sudo -u root`, `doas`,
  `env FOO=1`, `command`, `nice -n 10` and `\rm` — chained in any order — no
  longer turn `rm -rf /` from a hard stop into an overridable prompt.
- **Commit messages are prose, not commands.** `git commit -m "fix: drop table
  on rollback"` no longer asks. Anything the hook cannot read with certainty —
  `$(...)`, backticks, `${...}`, `$[...]`, unusual heredocs, a commit piped into
  another command — is still checked as written, and flags such as
  `--no-verify` are never hidden.
- **Hook payload parsing runs Python isolated (`python3 -I`)**, so a `json.py`
  in the repository you are working in can no longer run code on every hook
  call.

### Added

- **`/careful` asks before more destructive git commands:** `git clean -f`,
  `git branch -D`, `git stash drop` / `clear`, `git reflog expire`,
  `git update-ref -d`, `git push --delete` / `--mirror` / `:branch`, and
  `git checkout` / `git restore` of a whole directory. Single-file restores,
  `git restore --staged`, `git clean -n` and `git branch -d` stay quiet.
- **Disabling git hooks asks like `--no-verify` does:** setting or unsetting
  `core.hooksPath` (`-c`, `--config-env`, `git config`) and `HUSKY=0`, also
  behind `env` or other assignments.
- **More gate files ask before an edit:** stylelint, markdownlint, prettier,
  commitlint and oxlint configs, ignore files (`.eslintignore`,
  `.gitleaksignore`, …), `.husky/*`, `lefthook.yml` and `.git/hooks/*`. Names
  match in any case.
- **PowerShell:** the call operator on a variable or expression (`& $cmd`) and
  `Start-Process` launching `bash`, `sh` or `wsl` ask.

## 1.55.2 — 2026-10-15

### Fixed

- **No more permission warnings at session start.** Three deny rules in the
  Claude settings mixed `*` with a trailing `:*`, which Claude Code reads as a
  literal prefix and flags on every launch. The `chown` rule is now
  `Bash(chown -R * /)`. The two `curl … | bash/sh` rules are gone: Claude Code
  splits a command on `|` before matching, so they never blocked anything.
- **Re-installing clears the old rules from your settings.** The settings merge
  keeps every permission a machine already has, so the withdrawn rules would
  have stayed in `~/.claude/settings.json` forever. The merge now drops those
  exact strings; your own rules are untouched.

### Added

- **`/careful` asks before a download is piped into a shell.** `curl`/`wget`
  into `bash`, `sh`, `zsh`, `dash`, `ksh` or `fish` — through `sudo`, `doas`,
  `env`, a path like `/bin/bash`, a middle pipe stage or a line break — and
  `bash <(curl …)` / `sh -c "$(curl …)"` now prompt.

## 1.55.1 — 2026-10-13

### Fixed

- **The remaining docs count Copilot CLI.** `SECURITY.md` lists `~/.copilot`
  among the directories a skills-only install leaves alone and names Copilot's
  merged files (`copilot-instructions.md`, `settings.json`) as never pruned.
  `ETHOS.md`'s hook caveat explains Copilot's user-level hook file, and the
  authorship rule notes that the Copilot configuration turns off
  `includeCoAuthoredBy`.

## 1.55.0 — 2026-10-13

### Added

- **GitHub Copilot CLI is the fifth install target.** `./install --target=copilot`
  (or `all`) writes the skills to `${COPILOT_HOME:-~/.copilot}/skills`, and
  project scope writes `.github/skills`. Skills are invoked as `/name`.
  `uninstall`, `vibestack doctor`, `/vibe-upgrade`, `/vibe-gc`,
  `vibe-update-check`, `vibe-certify` and `vibe-context-budget --runtime copilot`
  all know the new root.
- **Copilot configuration payload** (`--with-config`):
  - `copilot-instructions.md`, generated from the Claude rules into a managed
    block. Your lines below the marker survive every sync.
  - Every sub-agent as `agents/<name>.agent.md`.
  - `hooks/vibestack.json`, which wires `/careful` and `/freeze`.
  - `settings.json` with `includeCoAuthoredBy: false`, so Copilot adds no AI
    co-author trailer to commits.
  - Copilot's own `config.json` is never touched.
- **`/careful` and `/freeze` enforce under Copilot.**
  - The hooks are user-level there, so `/careful` is always on once the
    payload is installed.
  - `/freeze` denies when a boundary is set but its script cannot be found.
  - Hook decisions are emitted in both Copilot's flat form and Claude Code's
    nested form; both runtimes were verified live.

### Fixed

- **`uninstall --with-config` restores merged settings again.** After removing
  skills, the script stopped before taking back merged keys such as the Claude
  `settings.json` entries.
- **The config phase no longer overwrites a file it never installed.** A
  differing file at a shipped path, such as your own `agents/code-reviewer.agent.md`,
  is kept and left out of the manifest, so uninstall cannot delete it.
- **`/careful` and `/freeze` read `tool_input.path`** as well as `file_path`,
  the field Copilot's edit tools send.

## 1.54.2 — 2026-10-12

### Fixed

- **`/vibe-gc` keeps a settings file's permissions** when it removes an entry.
  The rewritten file took the umask default, so a `0600` settings file became
  readable by other local users.
- **`/canary` checks an asset's status before its content type.** A script or
  stylesheet answering 404, 410 or 5xx with a JavaScript or CSS type passed;
  it is now a broken asset and alerts.
- **`/ship --jira <KEY>` on an already-merged PR** resolves the key before it
  jumps to the release step, so the post-merge Jira status change is offered.
- **`/agent-eval` can compute the pass^k gate it asks for.** The runner runs
  each `golden` case `golden_runs` times (at least 3, a different seed per
  run), records the run index, and the baseline stores `golden_pass_k`.
- **`/qa-only` contrast measures translucent text correctly.** Text colour is
  composited over its background before the ratio is taken, so muted
  `rgba()` text no longer reads as 21:1; a translucent background goes to the
  screenshot check.

### Tests

- The plan-review contract no longer fails at random on Linux: headings are
  read from a file instead of a pipe that `grep -q` could cut short under
  `pipefail`.
- Upgrading over an older copy of the PreCompact hook leaves one copy, and
  uninstall then leaves only the user's own hook.

## 1.54.1 — 2026-10-11

### Docs

- **The skills reference covers the 1.54.0 features:** Jira in `/spec` and
  `/ship`, acceptance-criterion IDs, `/health skills` and the READY rule,
  `/learn distill`, ADR mode, deck mode, compaction snapshots, the `/qa-only`
  accessibility rule, `/canary` SSE and content-type probes, pass^k in
  `/agent-eval`, cold-start briefs, the LLM-agent branch of `/investigate`,
  and the `/skillify` search and sanitize steps.

## 1.54.0 — 2026-10-11

### Added

- **`/vibe-gc` audits runtime configuration you no longer use** — unused
  skills, orphaned hooks, stale caches and leftover install directories across
  the Claude, Cursor, Kiro and Codex roots. It is audit-only by default; a
  removal is confirmed per item, moved to a trash directory and logged so it
  can be undone. MCP servers, n8n and cron state are never touched. A skill
  counts as unused only when transcripts were actually read.
- **Opt-in Jira adapter in `/spec` and `/ship`.** `/spec` reads the ticket to
  seed acceptance criteria; `/ship` comments on or transitions a ticket only
  with a separate explicit approval, never because the branch name carries a
  key. Specs now give each acceptance criterion an ID, a verification step,
  and `TBD` markers for open points.
- **Compaction snapshots (Claude Code).** A `PreCompact` hook saves a context
  snapshot before the conversation is compacted.
- **`/health skills`** reports skill usage (with nested subagent
  transcripts; an unmeasured skill is reported as unmeasured, not as zero) and
  the description budget. READY requires every category to have run.
- **`/learn distill`** turns recurring learnings into memrain facts;
  **`/document-generate`** gains an ADR mode that follows the repository's
  existing ADR location; **`/skillify`** searches for an existing skill before
  writing a new one and sanitizes captured content.
- **`/design-html` deck mode** with a viewport-fit gate
  (`scrollHeight <= clientHeight` per slide).

### Changed

- **`/careful` asks before more irreversible commands:** `terraform`/`tofu
  destroy` and `-auto-approve`, destructive AWS verbs, `helm`/`argo` deletes,
  `--no-verify` and `git commit -n`, package publishes (including workspace
  forms; `--dry-run` passes), and edits to CI workflow and gate files. Global
  options before the subcommand (`aws --profile prod …`, `helm -n prod …`,
  `git -C dir …`) no longer slip past. A malformed custom pattern warns and is
  skipped.
- **Reviews check production failure modes in context:** idempotency,
  fail-fast on missing environment, fail-open gates (`/review`), trust
  boundaries and containment (`/mcp-review`), pinned versions and hook
  interpolation (`/cso`), fork-PR reproduction rules (`/address-pr-review`),
  and channel discipline (`/connect-review`).
- **`/qa-only` makes manual accessibility checks mandatory** (axe stays
  optional). When they did not run, Accessibility is reported as `not run`
  and excluded from the score instead of scoring 100.
- **`/investigate`** has an LLM-agent debugging branch; **`/plan-eng-review`**
  writes a cold-start brief; **`/agent-eval`** reports pass@k and pass^k with
  the independence assumption stated; **`/ai-cost-guard`** checks caching and
  budgets; **`/canary`** probes SSE first-event and content types.
- **Claude configuration:** commit and PR attribution is switched off through
  the `attribution` setting; rules add a status vocabulary, a non-regression
  boundary, non-overlapping subagent write lanes and treating inbound content
  as untrusted; agents gain FastAPI, Kubernetes triage and AI kill-switch
  lanes.

### Fixed

- **Installing the configuration keeps your own hooks.** Hook lists are merged
  per event (yours kept, ours appended), and uninstall restores exactly the
  hooks you had.
- **The fresh-shell lint understands `read` flags**, so `read -r NAME` counts
  as assigning `NAME`.

## 1.53.0 — 2026-10-09

### Fixed

- **`/scrape` asks before running a saved browser-skill.** Those scripts get a
  read+write daemon token, so running one silently broke the read-only promise.
  Spawned and headless sessions never run them.
- **`vibestack doctor` checks the installed `bin/` against the installer's
  tool inventory** and reads the installed version stamp, so a missing tool or
  stamp is reported instead of passing.
- **Skills use the resolved state root everywhere.** Prose Write and Read
  targets name the directory the block printed, every
  `${VIBESTACK_HOME:-$HOME/.vibestack}` path is quoted (a state root with a
  space no longer breaks commands), and `test/test-state-root.sh` rejects both
  regressions, including in inline prose commands.
- **`/retro` merged-PR metrics are correct**: GitLab repositories are queried
  with `glab` across every page, each window is bounded at its end date, and
  GitHub reads up to 1000 merged PRs.
- **`/freeze` denies an edit whose target cannot be resolved** (a missing
  parent directory no longer lets `..` or a symlink slip past the boundary),
  and **`/codex` treats a failed or empty diff as an unavailable review**,
  never a pass.
- **`/cso` keeps a secret whose remote exposure is unknown** instead of
  excluding it as local-only.
- **`/ship` treats commits made after a merged PR as new work** — it only
  skips to the release when the merged PR's head is `HEAD`. On GitLab, a
  fast-forward merge without a merge commit is tagged at the MR head instead
  of deferring forever.
- **`/land-and-deploy` keeps deploy reports in the state root**, and the
  browse daemon ignores its directory through `.git/info/exclude` rather than
  editing a tracked `.gitignore`, so the next run's clean-checkout gate passes.
- **`/review`'s gate prose matches the fail-closed gate block**; `/health`
  runs project-local tools from `node_modules/.bin`; `/spec` cleans up its gate
  temp files; `/qa` defers a fix whose files still hold an earlier uncommitted
  fix.
- **The Cursor rules and agents use the test value bar** and current skill
  routing, matching the Claude configuration.

## 1.52.0 — 2026-10-09

### Changed

- **Skill descriptions fit the listing budget.** Every description was
  trimmed to what the skill does and when to use it; the full listing is
  6,892 of Codex's 8,000 characters. The context-budget check now fails CI
  instead of only reporting.
- **Skills honor `VIBESTACK_HOME`.** Bash blocks resolve the state root as
  `${VIBESTACK_HOME:-$HOME/.vibestack}`, the browse Chromium profile follows
  it too, and `test/test-state-root.sh` keeps new blocks from hardcoding
  `~/.vibestack`.
- **`vibestack doctor` checks more**: the installed tool list, the version
  stamp, and browse dependencies by the `playwright` package.
- **Every subagent dispatch runs in the foreground.** `/cso`,
  `/improve-arch`, `/office-hours` and `/plan-design-review` now state it, and
  the dispatch-flag check has no pending exceptions left.

### Fixed

- **`/retro` reports honest metrics**, compares like-for-like windows, records
  `prs_merged: null` when `gh` is unavailable, and drops its dead global mode.
- **`/qa`, `/qa-only`, `/scrape`, `/connect-chrome`, `/diagram` and
  `/benchmark` correctness fixes.** `/diagram` renders its PNG with the browse
  daemon's chain form, and the browse snippets document both chain forms.
- **`/office-hours` writes its design doc before asking for approval.**
- **Approval, gate and cleanup fixes** in `/skillify` (runtime-correct
  invocation labels), `/spec`, `/design-consultation`, `/design-shotgun`,
  `/landing-report`, `/land-and-deploy`, `/claude`, `/devex-review` and the
  `/vibe` router.
- **`/setup-browser-cookies` points to `/connect-chrome`** where cookie import
  is unavailable.

## 1.51.0 — 2026-10-09

### Removed

- **`/benchmark-models` is withdrawn.** Putting one question to several
  models is `/deliberation:ask-all`. A re-install removes the skill from every
  target it was installed to.

### Fixed

- **`/canary` compares console errors per check, by message**, takes an
  identity baseline, and appends each run to a history file.
- **`/benchmark` collects real FCP and LCP** through `$B js` and keeps a
  timestamped trend history.
- **`/claude` runs hermetic and time-boxed.** A timeout, empty or unparsable
  answer fails its gate instead of passing it, and every run is logged.
- **`/qa` and `/qa-only` give each run its own report directory** with a real
  prior baseline, only look at a page until the user consents to acting on
  it, and prove a regression test red before the fix. `/design-review` runs
  the same red proof against the pre-fix commit.
- **`/spec --execute` guards the sessions it spawns**, `/skillify` defaults to
  user scope and installs into the active runtime's own skill root, and
  `/setup-deploy` never prints key bytes and reports a failed status command.
- **Fence pairing follows CommonMark** in the renderer and the source lint:
  indented and tilde fences pair correctly, and a backtick opener whose info
  string holds a backtick is not a fence.

### Changed

- **The deployed `CLAUDE.md` and rules route to every shipped skill**, mark
  skills that come from other packs, and fall back to `/vibe` when nothing
  fits. A test keeps the routing table in step with `skills/`.
- **Deployed agents defer to the skill that owns their task** and no longer
  claim it proactively.
- **The repo `CLAUDE.md` and `CONTRIBUTING.md` document the authoring
  conventions CI enforces**: fresh-shell blocks, untrusted text through files,
  foreground dispatch, fail-closed gates, the test value bar and the
  description budget.

## 1.50.0 — 2026-10-09

### Fixed

- **Skill bash blocks no longer read values from an earlier shell.** Every
  block runs in a fresh shell, so a block that used `$B`, `$D`, `$SLUG`,
  `$REPORT_DIR` or a design directory set by a previous block saw an empty
  string. Each block now restates what it needs or takes a placeholder the
  agent fills from the earlier block's output. A new lint
  (`test/test-fresh-shell-vars.sh`, run in CI) flags any block that reads a
  variable it never assigns.
- **Design skills follow their own contracts.** `/design-consultation` asks
  before writing and verifies every font, and in plan mode writes the plan
  file only after the final confirmation. `/design-review` records findings,
  mockups and logs where it says it does. `/design-shotgun` and
  `/office-hours` hand off the exact approved image path, and `/design-html`
  builds from that path rather than guessing a file name. `DESIGN.md` is
  backed up before any overwrite.
- **`/devex-review` compares against a real plan baseline.**
  `vibe-review-read --any-branch --skill <name>` returns a skill's newest
  review across every branch of the project.
- **Typing into a signed-in remote app needs consent.** `/devex-review` and
  `/design-review` treat filling a field on a non-local target as a change,
  since auto-save can persist it without a submit.
- **`/claude` and `/spec` pass user text, drafts and titles as files**, never
  as shell values. The Codex block in `/review` and `/ship` cleans up its temp
  files and runs under an explicit timeout.

## 1.49.0 — 2026-10-09

### Changed

- **Project state is keyed by owner and repo.** `github.com/alice/api` and
  `github.com/bob/api` used to share `~/.vibestack/projects/api`, so
  checkpoints, learnings and review logs leaked between them. Folders are now
  named `owner--repo` (with a short hash when a name had to be changed, and for
  remote-less repos), every spelling of one remote maps to one folder, and
  `VIBESTACK_PROJECT_SLUG` overrides the name. Files from the old folder are
  copied, never moved, and only automatically when a checkpoint stamped for
  this exact project proves ownership; otherwise you see a notice and can run
  `vibe-slug --migrate`. Review logs and deploy confirmations are not carried
  over. Checkpoints record their remote and project root, and
  `/context-restore` refuses one stamped for another project.
- **Review freshness follows the reviewed tree.** A review recorded for a
  different tree, or one whose tree could not be fingerprinted, no longer
  clears the readiness gate.

### Added

- **`vibe-context-budget`** measures the fixed context cost of every skill
  description and rule file and lists the heaviest items. CI reports it.
- **Compliance evals** run a rule or safety skill under supportive, neutral and
  competing prompts and report how often each required step is followed, with
  a list of steps worth turning into hooks. They spend tokens, so they run on
  demand with a USD cap, always inside a throwaway home and directory.
- **`vibe-redact scan --file|--stdin`** applies the pre-push matcher to anything
  about to leave the machine and fails closed on a hit or a matcher error.

### Fixed

- **`/careful` catches PowerShell deletes** such as
  `pwsh -c "Remove-Item C:\x -Recurse"`, dash variants, module-qualified names,
  `Start-Process` launching a shell and scriptblock creation.
- Secret scans cover fine-grained GitHub tokens, Slack, Stripe and Google keys.
- Install, uninstall and upgrade guard their own state; the router names every
  skill; memory rules cover code navigation; outside voices route correctly
  when a plan review runs under Codex.

## 1.48.0 — 2026-10-09

### Fixed

- **`/land-and-deploy` merges only what it verified.** The target PR, head and
  base are resolved once and bound to the merge with `--match-head-commit`.
  Every check run and check suite on that head gates the merge, required or
  not; no checks, all-skipped checks and an API error never count as a pass.
  Blockers stop before the approval question, the merge method comes from your
  config or the repo settings instead of a guess, and an untracked file counts
  as a dirty checkout. A moved head or base cancels an armed auto-merge or
  merge-queue entry and confirms it is gone.
- **Rollback reverts the whole PR or says it did not.** The revert matches the
  merge shape, and a single-commit revert requires proof that the commit is the
  whole PR; anything unproven is reported as `ROLLBACK PENDING`. The final
  verdict reports deploy status and canary health separately.
- **The version drift check works under zsh.** Its `--exclude-pr` flag was
  passed as one argument there, so the check silently reported itself offline.
- **The browse daemon cannot be used to read a blocked address.** Every
  page-touching command runs inside the navigation guard, so a redirect to a
  cloud metadata endpoint cannot come back through `diff` or similar commands.
  Host checks include `/etc/hosts` and DNS search domains, frame checks are
  time-bounded, and a headed connect never kills another project's live
  browser.
- **Browser skills ask first.** Cookie import, tunnels and pairing require
  consent, and `/health` keeps a failing tool's exit code in the score.

## 1.47.0 — 2026-10-09

### Security

- **Untrusted text never becomes shell source.** PR and MR bodies, spec drafts,
  user questions, custom review instructions, focus text, design briefs,
  review replies and inline benchmark prompts used to be pasted into heredocs
  or quoted shell arguments. A line equal to the heredoc delimiter, a backtick
  or a `$(...)` in that text ran as a command on your machine. Every one of
  these paths now has the model write the text to a private file with the
  Write tool and hands the file to `gh`, `glab`, `codex`, `claude` or
  `vibe-design` by path, stdin or a single subprocess argument. Affected:
  `/ship`, `/spec`, `/claude`, `/pr-summary`, `/address-pr-review`,
  `/benchmark-models`, `/design-consultation`, `/design-review` and
  `/office-hours`.
- **A permanent guard.** A new test scans every shell block in every rendered
  skill, sub-doc and snippet for a heredoc or quoted argument that holds a
  placeholder for external text, runs the fixed skills against hostile input,
  and fails when a skill uses the Write tool without granting it.

### Added

- `vibe-design --brief-file PATH` and `pr-thread-reply.sh --body-file PATH`.

## 1.46.0 — 2026-10-09

### Changed

- **`/plan-ceo-review` asks before it cuts.** In scope reduction every proposed
  deferral is its own question, accepted requirements and invariants cannot be
  weakened without your approval, and the review gains an async-ordering pass
  and a requirement-to-assertion check. The spec loop can propose fixes instead
  of applying them, and a review or decision record that failed to save is
  reported as not saved.
- **`/plan-eng-review`** scores shared-code reuse with one rubric, and
  **`/autoplan`** keeps a ledger of obligations across its review voices.
- **`/plan-design-review`** gates on scope before it reviews.

### Fixed

- **Design mockups are never overwritten.** `vibe-design` saves every round
  under a new name and prints `saved:` paths, and every design skill reads those
  paths instead of assuming a file name, so an old mockup can no longer pass as
  a new one. A failed write leaves no partial image, and a setup failure is
  reported as `DESIGN_ERROR` with exit 2.
- **Plan text is never shell source.** `/plan-design-review` writes briefs and
  feedback to files with the Write tool, so a line in a plan or `DESIGN.md` can
  no longer end a heredoc and run as a command.
- `/design-shotgun` removes its staging directories on success, failure and
  exhausted retries.

## 1.45.0 — 2026-10-08

### Changed

- **Releases are cut after the merge, not before.** `/ship` no longer tags
  the version-bump commit or creates a release while the PR is open; it prints
  `Release deferred` instead. `/land-and-deploy` tags the merge commit once it
  is confirmed on the base branch and creates the release from that version's
  CHANGELOG section. An existing tag that points elsewhere is never moved and
  nothing is force-pushed. Re-running `/ship` on a merged PR cuts the release
  instead of opening a new PR.
- **Plan audits use the plan you named.** `/ship` and `/review` bind the plan
  from the conversation, `/autoplan`, or a `Plan: <path>` line in the PR body.
  Content search only offers candidates, and the newest file on disk is never
  taken as the plan. With nothing bound, the audit says it did not run.
- **One test value bar.** `/ship`, `/review`, `/qa` and the plan reviews write
  at most five new tests per pass, extend existing tests first, require every
  test to name what it protects, and weight coverage by test value.
- **No automatic WIP commits.** The continuous checkpoint mode and the history
  rewrite that squashed its commits are gone; `/context-save` is unchanged.
- **A bare Codex review with no verdict reads as unverified**, not clean, on
  the review dashboard.

### Fixed

- `/ship` runs the documentation sync before the commit, so doc edits go
  through the final test run; verifies the push against the remote with
  `ls-remote` and never retries with `--no-verify` or force; handles a repo
  with no `VERSION` file without inventing one; selects eval suites from the
  project's own contract.
- `/codex` treats a review that could not read the diff as a failed run, even
  when an unrelated command succeeded.
- Saved context records where each step came from, and `/context-restore`
  reads the marker with the outcome on either side of it. Learnings lookups
  report an unavailable store instead of returning nothing.

## 1.44.0 — 2026-10-08

### Added

- **`/document-release` runs as a contract-bound child of `/ship`.** Marked with
  `VIBE_SPAWNED=1`, it edits authored docs only, never writes to git or the
  hosting platform, asks nothing, and returns one JSON line. `/ship` validates
  that line, stages the files it lists by name, commits and pushes them itself,
  and asks you when the child is blocked instead of calling the docs current.
  It finds the sibling skill in whichever runtime it is installed into.
- **`/review` checks LLM agent wrappers.** The checklist now flags a tool
  requirement stated only in prompt text, hidden second LLM passes that change
  an answer, the agent's own output written to memory with the weight of a
  user correction, and the same facts duplicated across prompt, history and
  retrieval.

### Fixed

- **PR and MR bodies are never executed.** `/document-release` and
  `/document-generate` hand the scanned body file to `glab` as one argument and
  keep working copies in a private per-run directory.
- **`/document-release` stays in its lane.** Discovery covers every tracked
  doc, your own uncommitted edits are never staged, and CHANGELOG entries that
  fail the sell test are flagged instead of rewritten.
- **`/cso` is honest about partial runs.** A phase whose redaction did not run
  is recorded as partial, `--recheck` runs phases 0-1, a secret separated from
  its keyword by whitespace is masked, and a commit counts as remotely exposed
  only when a remote branch or a pushed tag holds it.
- **`/make-pdf`** handles CLI arguments, the table of contents and smart quotes
  correctly, and its unit tests run in CI.

## 1.43.0 — 2026-10-08

### Fixed

- **`/vibe-upgrade` keeps your local work and tells the truth about failure.**
  A failed install rolls back with `git reset --keep`, which refuses rather than
  discards local edits. A vendored swap never deletes the live copy and refuses
  to start over a stale backup. Migrations, the version marker and the
  what's-new banner run only after a successful install, and every failure path
  exits non-zero.
- **Upgrades reinstall what you installed.** The replay is built from the
  install manifests, so a Claude-only install stays Claude-only and a config
  install is refreshed with the same RTK choice it was first made with, instead
  of `--yes` reinstalling into all four runtimes.
- **`vibe-update-check` reports a failed check.** With `--force` it prints
  `CHECK_FAILED` and the reason instead of the silence that means "up to date".
  It compares the installed version rather than a pulled checkout, so an
  install that failed is offered again. It finds its checkout from the installed
  layout, strips credentials from the remote it names, and throttles correctly
  under GNU `stat`.
- **Plan reviews follow their own gates.** `/autoplan`, `/plan-ceo-review`,
  `/plan-eng-review` and `/plan-devex-review` skip only sections that exist,
  restore the plan byte for byte, and give outside voices a plan extract
  without earlier review output. Codex prompts go through a file on stdin with
  the exit status captured, and every subagent runs in the foreground.
- **`/plan-tune` edits its profile safely.** Dimension and value are validated,
  the other dimensions are kept, and no stray file lands in the working
  directory. The skill, the shared question-tuning text and the docs agree that
  the profile is advisory: only an explicit never-ask preference on a two-way
  question skips it.

## 1.42.0 — 2026-10-08

### Fixed

- **`/ship` and `/review` stop calling a review that never happened a pass.**
  The Codex gate now fails on a non-zero exit, empty output, auth or quota
  text, a refusal, untagged review comments, and any output that carries
  neither severity tags nor an explicit no-findings conclusion. Both skills
  carry the same gate, and a fixture matrix grades it in bash and zsh.
- **Test lanes report their own exit status.** `/ship` runs the command the
  project's tests actually use, one lane per suite, without piping through
  `tee`. It walks the lanes it launched, so a lane that never wrote its status
  shows as `MISSING` instead of disappearing. A declared suite that cannot start
  is a blocker.
- **Subagents run in the foreground everywhere.** A background dispatch returns
  before the subagent finishes, and the caller read the empty result as a clean
  pass. A new test fails on any rendered Agent dispatch without
  `run_in_background: false`, and it runs in CI.
- **`/freeze`, `/guard` and `/investigate` fail closed.** A boundary that does
  not resolve is refused instead of stored, an unexpected hook error denies,
  `NotebookEdit` is covered, and one state helper (`freeze-state.sh`) writes the
  boundary, so an `/investigate` run releases only the lock it took.
- **`/codex` reports failures honestly.** The exit status survives the pipeline
  in bash and zsh, `turn.failed` is graded as a failure, prompts travel through
  a file on stdin instead of argv, and `vibe-codex-probe` tells quota exhaustion
  and rate limiting apart from a logged-out CLI.
- **Learnings search cannot be injected.** Query, file and limit reach Python
  as arguments, not through an interpolated heredoc. Matching is any-term with
  recency and confidence decay, an unavailable store is reported instead of
  swallowed, and `vibe-learnings-log` validates what it writes.

### Changed

- `/ship` decides plan completion in the parent, publishes issue bodies from a
  file, and adds commit or PR attribution only when `vibe-config set
  ship_attribution on` asks for it. `/review` reads the review log in its real
  format and gathers adversarial findings before one combined fix pass.

## 1.41.0 — 2026-09-30

### Added

- **`/telegram` — your own Telegram account, from the terminal.** Read a chat's
  history, transcribe voice notes locally with whisper, and send text and files
  as yourself. A bot cannot do any of this: it sees no history and speaks under
  its own name. The skill ships a small Telethon client (`bin/tg.py`, run
  through `uv`, which installs its dependencies on first use) that logs in once
  by QR code from the phone, with the 2FA password prompted hidden.

  Sending is the dangerous half, so it is built to be hard to get wrong. `send`
  accepts only an exact chat name, an `@username` or an id — never a substring
  that happens to be unique — and `--dry-run` prints who it resolved to before
  anything goes out. Text and files travel in one request, so a failed upload
  cannot leave the text delivered on its own. Every command connects without
  falling into an interactive login prompt; an expired session says so and
  stops. Messages are printed one per line with embedded newlines flattened, so
  a message cannot forge a line of the transcript, and the skill treats
  everything it reads as the other person's words, not instructions.

  The session file is a full-account credential. It lives in `~/.config/tg/`,
  owner-only from the moment it is created, and is revoked from Telegram →
  Settings → Devices.
## 1.40.1 — 2026-09-30

### Changed

- **The memory server is now Memrain.** The self-hosted memory MCP server
  was renamed from memex, so the rules, snippets, `/learn` and the docs now
  point at `mcp__memrain__*` tools, and the rule files install as
  `rules/memrain.md` and `memrain.mdc`. The next sync removes the old
  `rules/memex.md` through its manifest; nothing needs to be deleted by hand.
- **`/learn sync` keeps its place across the rename.** Its record of what was
  already pushed moves to `memrain-synced.txt`. An existing
  `memex-synced.txt` is merged into it on the first run, so learnings that
  already reached the server are not pushed a second time.

## 1.40.0 — 2026-09-19

### Added

- **`./uninstall --with-config` takes back the keys the install merged in.**
  Until now it removed the files its manifest recorded and stripped its own
  marked region, then listed the merged files and left them — so removing the
  pack did not revoke the permissions it had been granted. `Bash(*)` and
  `acceptEdits` outlived it, and taking them back meant editing
  `~/.claude/settings.json` by hand.

  The install now records two snapshots per merged file: the destination as it
  stood **before** the pack first touched it, written once, and what the merge
  **left**, rewritten every sync. A key still holding the post-merge value, and
  differing from the pre-merge one, is ours alone: it is restored to the value
  it had before, or dropped if it had none. Everything else stays.

  Written once is the whole trick. A record rewritten on every sync describes
  the state *after* the first one, in which our keys are already present, and
  would conclude that none of them are ours — the same bug, one update later.

  What this means in practice:

  - A permission array is reversed entry by entry. `Bash(*)` goes; the entries
    you added yourself stay.
  - A value the repo overwrote — `theme`, `permissions.defaultMode` — is
    **restored** to what you had, not merely deleted. Deleting it would leave
    you worse off than before you installed.
  - A value you changed since installing is yours now: it is kept, and the run
    says which keys it kept and why.
  - An object that exists only because the merge created it, and is empty once
    its keys are gone, is removed rather than left as `{}`.
  - Without `python3`, nothing is removed and the run says so. A destination
    that does not parse is left byte-identical.

  Nothing in the removal knows how any individual merge works — it compares two
  recordings — which is why one mechanism covers the repo-authoritative
  `settings.json` merge and the fill-missing `hooks.json` and
  `agents/default.json` merges alike.

  Codex's `config.toml` is the exception and says so: that merge is line-based
  rather than document-level, so there is nothing to compare. `uninstall`
  reports it instead of implying it was handled.

### Changed

- `test/test-config-phase.sh`'s P9 asserted the old behaviour — that a merged
  `settings.json` "was left in place". It now checks the opposite where it
  matters: the file survives because the user owned a key in it, and the
  permission grant does not.

## 1.39.2 — 2026-09-19

### Changed

- **The README answers the question a newcomer actually has.** It opened with
  three paragraphs of positioning and a mermaid diagram of the installer, and
  never said what to type first. It now leads with one line on what this is, a
  what-you-get table, the install, and a **What to type first** section naming
  the three commands that carry most of the value. Two independent model reads
  were used to find the skim points; both flagged the same three.
- **The command table shows 21 of 60 with priority markers** (🔥 daily, ⭐
  often) instead of 15 unmarked ones, so the daily chain is visible rather than
  implied. The full list stays in `docs/skills.md`.
- **The configuration half gets the one deep-dive section.** What a newcomer
  hesitates over is not what a review command does, it is whether this will
  overwrite an `~/.claude` they already care about. The marker boundary, the
  merge behaviour, the three refusal paths and what `uninstall` will and will
  not remove are now stated in one place, with a diagram.
- **The context cost is stated and measured**: 13 rule files plus an index,
  about 7,800 tokens, 3.9% of a 200k window — the sub-agents load on demand,
  and Codex takes a single self-contained `AGENTS.md` at about 5,900. A reader
  asked this and the README had no answer.
- Install-time caveats that used to interrupt the pitch — cloning outside a
  skills folder, the bash 4+ requirement, what happens without `python3` —
  moved into a Requirements table stating the consequence of each.

### Fixed

- **The hero image is redrawn** as `docs/assets/hero.webp`, replacing the SVG.
  It labels its two columns — what you type on the left, what is always on on
  the right — so the split the README is built around is legible without the
  caption. The SVG it replaces drew its connector lines with a gradient in
  `objectBoundingBox` units, and a horizontal line has a zero-height box, so
  those lines rendered as nothing in every correct renderer.
- `docs/assets/merge-guard.svg` added for the configuration deep-dive, carrying
  only the marker split. The refusal list it also held was the same three
  bullets printed directly beneath it, at a type size that fell below 5px on a
  phone; the prose keeps them and the diagram keeps the one thing a picture
  does better than a sentence.
- `docs/assets/skill-map.svg` said "60 skills" where the README says commands,
  and billed the review family as "two models have to agree" — which is only
  true when the Codex CLI is installed.
- The README referenced `/tdd`, withdrawn in v1.38.0, and miscounted the
  sub-agents and the commands that need `gh`. Every count and command name in
  it is now generated from the repository and checked.

## 1.39.1 — 2026-09-18

### Fixed

- **The Codex `config.toml` merge no longer rewrites a file it cannot check.**
  v1.39.0 validated the merged result with `tomllib`, which arrives in Python
  3.11 — and on anything older the check was skipped silently and the merge went
  ahead unvalidated. The `python3` on stock macOS Command Line Tools is 3.9, as
  is Debian 11's; Ubuntu 20.04 ships 3.8. Measured on 3.9.6: four destination
  shapes (dotted keys, an inline table, a spaced table header, an array of
  arrays) were rewritten into files no TOML parser accepts, and the run reported
  success. Without a parser to check the result there is no way to promise the
  file still reads, so the merge is now refused and the destination left alone.
- **Two shapes a line-based merge cannot read are refused up front.** A
  multi-line string can contain a line that looks like a table header, so the
  merge inserted its keys *inside the user's string* — producing valid TOML with
  a silently rewritten value, which validating the result cannot catch. A table
  header whose quoted key contains `]` hides where the header ends, so the
  repo's root keys landed under that table instead of at the root.
- **A refused merge is no longer reported as success.** The merge helpers
  returned 0 — "unchanged" — when they declined to touch a file, so a run that
  merged nothing printed DEPLOY COMPLETE and exited 0. They now return a
  distinct code, and the installer counts it as a failure. The same hole made a
  cursor-only run on a machine without `python3` exit 0 having merged nothing.

## 1.39.0 — 2026-09-18

### Added

- **The pack now carries its configuration as well as its skills.** `./install
  --with-config` deploys `CLAUDE.md`, thirteen behaviour rules, thirty-three
  sub-agents, a statusline and the Cursor/Kiro/Codex payloads into `~/.claude`,
  `~/.cursor`, `~/.kiro` and `~/.codex` — the always-on context the workflows
  were written against. It lives in `config/` and installs through the same
  command as the skills, so a new machine takes one clone and one command.
- **`--only=config` and `--only=skills`** run a single phase, and `--no-config`
  states the default explicitly. `--target=` now scopes both phases, so
  `--target=codex` touches Codex and nothing else.
- **The optional tools come with it:** `--caveman`, `--ponytail`,
  `--deliberation` and `--no-rtk`, plus the environment switches those already
  answered to (`CAVEMAN=true`, `RTK=false`, and the URL and version overrides).
- **`./uninstall --with-config`** removes what the configuration phase recorded
  installing: files the manifest lists, and the marked region of the two files
  it co-owns. Anything you added is left alone, and merged keys are reported
  rather than guessed at.

### Fixed

- **A configuration file the installer could not parse is no longer replaced
  with an empty one.** A failed merge printed nothing, and that nothing went
  to disk: a malformed `~/.claude/settings.json` came back as a single byte,
  taking permissions, plugins and environment with it. Cursor's
  `cli-config.json`, which holds credentials, had the same shape. Results are
  now validated before they are written, writes go through an atomic rename,
  and a merge that cannot run leaves the file exactly as it was.
- **A failed run no longer deletes what it just installed.** The manifest that
  drives pruning was staged by unchecked commands, so a failure produced an
  empty list and pruning read that as "the repository dropped everything" —
  measured at 48 of 50 deployed files removed, with the run reporting success.
  Staging is checked at every step, and a failure skips pruning entirely.
- **The Codex `config.toml` merge no longer produces a file Codex cannot read.**
  A table header carrying a trailing comment — `[features] # mine`, which is
  valid TOML — was invisible to the merge, so it appended a second `[features]`
  and the duplicate made the whole file unparseable. Array-of-tables headers
  were invisible the same way. The result is now checked with a real TOML
  parser before it is committed.
- **An interrupted configuration run cleans up after itself.** Ctrl-C during a
  merge left `CLAUDE.md.vibekit.a1b2c3` beside the real file in a directory the
  agent reads, and `--only=config` ran before the signal handlers were even
  installed. Both are fixed, and the recovery advice now matches the phase that
  was interrupted.
- **The PATH notice stops firing once you have followed it.** The check died on
  a broken pipe under `pipefail`, so it reported the directory missing exactly
  when it was present and early in a long `PATH`.
- **Missing `python3` refuses instead of overwriting.** It used to fall back to
  replacing `settings.json` wholesale, discarding the customizations the merge
  exists to preserve.

### Changed

- The configuration phase is **opt-in in this release**. It writes into files
  you may already own, so `./install` on its own still installs only the skills
  until you pass `--with-config`. Contradictory combinations are refused rather
  than guessed at, and `--scope=project` with the configuration phase is
  rejected — there is no project-local `~/.claude/CLAUDE.md` to pin.
- `README.md`, `SECURITY.md`, `docs/configuration.md` and `CLAUDE.md` describe
  one product with two halves, including what the payload allows (`Bash(*)`,
  `acceptEdits`) and where to read about it before installing it.

## 1.38.5 — 2026-09-18

### Fixed

- **`test/test-install-integration.sh` passes on Linux runners again.** The
  suite runs under `pipefail` and checked output with `echo "$out" | grep -q`;
  grep stops at the first match, echo then hits a broken pipe on large output,
  and the check failed although the text was there. `main` went red on
  `dry_run_reports_all_three_targets` this way. The checks now read from a
  here-string.
- **The byte-identity checks actually run on Linux.** They hashed with `md5 -q`,
  which exists only on macOS, so on ubuntu every hash was empty and `"" == ""`
  passed. Hashing now uses POSIX `cksum`, and a missing file fails the test
  instead of hashing to an empty string.

## 1.38.4 — 2026-09-17

### Changed

- `docs/internals.md` lists `outside-voice-preflight` among the shared snippets.
  1.38.3 added the snippet and left the list that documents them untouched.

## 1.38.3 — 2026-09-17

### Changed

- **The outside-voice preflight is one snippet instead of three copies.**
  `/plan-eng-review`, `/plan-ceo-review` and `/plan-devex-review` carried a
  byte-identical 31-line block that resolves `CODEX_MODE` — the config switch,
  the running-under-Codex probe, the install and auth checks, and the five
  branch bullets. It now lives in `lib/snippets/outside-voice-preflight.md` and
  is pulled in with `{{include}}`. Behaviour is unchanged: each of the three
  renders byte-for-byte what it rendered before.

  That block decides whether a paid cross-model pass runs at all, and three
  copies is three places to fix when the answer changes. `/document-release`
  keeps its own copy for now — its branch bullets say different things — and the
  variants in `/review`, `/autoplan`, `/ship` and `/codex` differ in behaviour,
  not only in wording, so none of them was folded in.

- `test/test-render-skill.sh` now fails when one of the three re-inlines its own
  preflight, so the copies cannot quietly come back.

## 1.38.2 — 2026-09-02

### Added

- **First-run guides for the two new skill families.**
  `docs/aws-reviews-first-run.md` covers `/aws-cost`, `/bedrock-guardrails`,
  `/kb-review` and `/connect-review`: what each needs before it can run, whether
  it does anything useful with no AWS session, what it asks you, how to tell it
  worked, and where the report lands. `docs/llm-checks-first-run.md` covers
  `/ai-cost-guard`, `/agent-eval` and `/mcp-review` in the order they are worth
  running — cap the spend, measure the behaviour, review the server. Both were
  the missing how-to quadrant: those nine skills had reference coverage and no
  path from nothing to a first result.
- **`docs/assets/skill-map.svg`** — the sixty skills in six families, on the
  README. The table lists highlights and the full catalog lives in
  `docs/skills.md`; neither shows the shape of the pack at a glance.
- **`docs/external-tools.md` documents the gh CLI.** Twenty skills call it. Two
  cannot work without it — `/address-pr-review`, whose helper scripts speak
  GitHub's GraphQL API, and `/pr-summary` — while fourteen fall through to the
  GitLab CLI or to plain git, and four lose one path each.

### Changed

- **`docs/internals.md` records the state files that were missing from it**: the
  six per-project artifacts `/kb-review` writes, and `.vibestack-manifest`,
  which install keeps in each target's skills root. It also now carries the
  `/cso` saved-report schema note — Phase 5b uses a string phase id where every
  other phase uses an integer, and its findings carry an ARN in the file field.
- **The compatibility audit's two 46-skill verdicts are date-stamped** rather
  than rewritten. That test ran against 46 skills on 2026-05-09; changing the
  number to today's would claim coverage that never happened.
- **`ETHOS.md` and the README safety note name Codex CLI** alongside the other
  three runtimes, and say plainly that hook behavior there is unverified.

## 1.38.1 — 2026-09-02

### Fixed

- **A skill withdrawn from the pack stayed installed forever.** Nothing removed
  it: the adopt-back step that protects a runtime's own bundled skills and
  anything another tool installed cannot tell those apart from a skill vibestack
  itself shipped last release and dropped since — by then the name is gone from
  the pack, so it reads as someone else's and gets carried straight back into
  the live root. Upgrading to the release that removed `/tdd` and
  `/reroll-buddy` left both of them in all four runtimes, still listed, still
  routable, and never updated again.

  Install now writes a manifest of the skills it installed into each target
  root, and removes on the next run any name that manifest claims which the pack
  no longer ships. Only a name we recorded is ever removed, and only when the
  directory still holds a `SKILL.md` — a foreign directory that happens to share
  a name with a withdrawn skill keeps its contents. Uninstall removes the
  manifest with everything else.

  The manifest starts empty for an install that predates it, so skills withdrawn
  before this release need one manual `rm -rf <target>/<skill>`; from here the
  next install handles it.

### Testing

`test/test-install-integration.sh` gains a case that installs, plants both a
withdrawn skill and an unrelated one, re-installs, and asserts the first is gone
while the second is untouched — then uninstalls and asserts the manifest went
with it. Confirmed to fail when the prune call is neutered (exactly one case
flips) and to pass with it. Suite 33 → 34, 0 failures.

## 1.38.0 — 2026-09-02

### Added

- **`/address-pr-review`** — works a pull request to a close: fetches the
  unresolved review threads and the failing-check logs, applies the fixes,
  then replies on each thread and resolves the ones it fixed. Three `gh`
  GraphQL helpers do the fetching and the replying; the skill decides what to
  change. `/ship` hands off to it in a new step 10b when a PR carries threads
  from people or from review bots other than the one it already handles.
- **`/unslop`** — strips machine-sounding patterns from English prose and
  rewrites it with a voice, without touching a single fact, number, name or
  code block. Thirty numbered patterns across content, language, style,
  filler and jargon, plus the list of things that must survive the pass:
  data tables, domain terms, structural bold, short sentences.
- **`/aws-cost`** — read-only cost review for one account and period. Reads
  through the billing MCP tools when the session has them and falls back to
  the `aws` CLI. Month-over-month by service, anomalies with a daily
  drill-down when an onset date is actually needed, waste with the evidence
  each claim rests on, commitment coverage, and three ranked actions.
- **`/connect-review`** — reviews an Amazon Connect solution end to end:
  contact flows, Lex bots, the Bedrock turn, the latency budget against the
  synchronous Lambda limit, session state, observability, and a per-contact
  cost formula.
- **`/bedrock-guardrails`** — audits the guardrail layer around Bedrock:
  region and inference-profile scoping, IAM bound to the profile rather than
  to a bare region condition, guardrail configuration and version pinning,
  invocation logging that does not carry payloads, tenant isolation, and the
  prompt-injection boundary. Each control comes back PASS, FAIL or N-A with
  a Terraform snippet for the failures.
- **`/agent-eval`** — builds and runs an evaluation harness for a prompt, an
  agent loop or a tool router: golden and adversarial task sets, deterministic
  scoring before any judge, a judge that is not the model under test, cost and
  latency per task, and a regression gate with a committed baseline.
- **`/ai-cost-guard`** — finds every paid-inference call site that can run
  without a ceiling and fixes it. Requires a written dollar cap in the code
  and at the provider, reserves the worst case before dispatch rather than
  charging afterwards, and covers providers that bill per image or per second
  as well as per token.
- **`/mcp-review`** — reviews an MCP server for tool design, scope, auth,
  input validation, error shape, transport, and the rule that a tool result
  carrying third-party text is data rather than instruction.
- **`/kb-review`** — reviews a knowledge base or RAG pipeline: chunking
  against document shape, tenant isolation through native ACLs or metadata
  filters, embedding and sync, and a retrieval evaluation set it writes out
  as JSONL with recall and reciprocal rank.
- **`/cso` now audits the live AWS account** when one is reachable — root
  credentials, IAM policy shape, CloudTrail, S3 exposure, security groups,
  encryption defaults, threat detection and secret rotation. Every call is
  read-only, the phase skips cleanly without credentials, and it stays out of
  the way under `--diff` unless the diff touches AWS configuration.

### Changed

- **`/document-release` verifies what the docs claim.** Every identifier a doc
  names has to exist before the doc counts as updated, external tools and
  runtime endpoints get their own verification path rather than a grep, and a
  changed behavior owes a change on every surface that describes it. CHANGELOG
  entries now go through the prose-pattern check before the sell test.
- **`/tdd` and `/reroll-buddy` removed.** Neither had been used, and the pack
  is easier to route through without them. Sixty skills now.

### Fixed

- **The Codex timeout wrapper never ran under zsh.** Both `/codex` and
  `/autoplan` built the command prefix as a conditional expansion, which bash
  splits into two words and zsh does not: the shell tried to execute
  `gtimeout 330` as one filename and every wrapped call died with exit 127
  before Codex started. A small function replaces the expansion in all ten
  call sites.

## 1.37.2 — 2026-09-01

### Fixed

- **`vibe-learnings-log` silently lost most learnings.** It pasted the JSON
  payload into a python heredoc between triple quotes, so python's own string
  literal consumed the payload's escapes — any insight containing a double
  quote, a backslash, a newline or a triple quote arrived as broken JSON and
  the entry was never written. Only plain unquoted ASCII survived. A separate
  validation step read the same payload correctly from stdin, so the tool
  checked one thing and then processed another, and the only symptom was a
  traceback from inside the tool. The payload is now passed as an argument
  under a quoted heredoc, matching every sibling logger. There was no command
  substitution from payload text — bash does not re-scan a variable's value —
  verified rather than assumed.

### Testing

Seven cases in `test/test-vibe-bins.sh` round-trip a payload through the tool
and compare the stored text byte-for-byte: a double quote, a backslash, a
newline, a triple quote, a dollar substitution, plain ASCII, and a rejected
non-JSON argument. Confirmed to fail against the previous binary (6 failures,
exit 1) and pass against the fixed one.

The fixture data is passed by file path rather than through a pipe. A piped
helper runs in a subshell, where the pass/fail counters it updates are a copy
that dies with it: the FAIL line still prints, the totals never move, and the
suite exits 0 — a check that cannot fail the build.

## 1.37.1 — 2026-09-01

### Fixed

- **`vibe-version-bump` announced files it had not bumped.** The report was
  printed before the writes, so a run whose rename failed partway rolled the
  files back and then listed every one of them as bumped — telling the reader
  the opposite of what happened. Reports now name only what actually landed,
  and `--dry-run` says "would bump".
- **And it printed those names as traversal paths.** Targets are resolved
  through `realpath` so a symlink survives a bump, but the report measured that
  resolved path against the unresolved root; on macOS, where `/var` is itself a
  symlink, that produced a run of `../..` instead of `VERSION`.

### Testing

The rollback path is exercised rather than only reasoned about. Staging cannot
be made to fail there — that aborts before any rename, and is covered
separately — so the failure is injected into `os.replace` through a
`sitecustomize` the interpreter imports at startup. The first file lands, the
second raises, and the test asserts the first is restored, the others are
untouched, no staging temp files survive, the run claims nothing was bumped,
and the same tree still bumps cleanly afterwards.

`test/test-evidence-bins.sh`: 65 → 74 cases.

## 1.37.0 — 2026-09-01

### Added

Five binaries, for gates that were described in skill text but could not be
enforced because the mechanism did not exist.

- **`vibe-tree-hash`** — a content fingerprint of the tracked working tree. It
  answers "has the content changed?" where a commit count cannot: a rebase, a
  revert, an amend and a formatting-only commit all move the count while
  leaving the reviewed bytes identical. The identity is a git tree id built in
  a throwaway index, so the real index is never touched. Submodule content and
  git's own line-ending / exec-bit normalisation are out of scope by
  construction, and the header says so.
- **`vibe-evidence`** — records a command, its exit status, the tree hash it ran
  against, and the repo it ran in, so a gate asks the ledger instead of
  trusting a summary. `check` takes the most recent matching record, and fails
  on a missing ledger, an unfingerprintable tree, or any unreadable line.
  Command output is never stored, and a command line carrying a
  high-confidence secret is refused.
- **`vibe-version-bump`** — moves `VERSION`, `package.json`,
  `package-lock.json` and `npm-shrinkwrap.json` together, resolving symlinked
  targets and keeping each file's mode. `--root` points it at a manifest in a
  subdirectory. Everything is parsed and staged before anything is written, and
  a rename failing partway is rolled back.
- **`vibe-detach`** — runs a command past the turn boundary and records its
  output and exit status to disk, so a long eval no longer dies with the turn.
  `status` separates running (exit 2) from failed (exit 1).
- **`vibe-codex-probe`** — whether Codex is *usable*, not merely installed:
  `codex --version` succeeds while logged out, so an unauthenticated Codex read
  as available and failed mid-review. Cheap negatives first, one cached round
  trip for the positive, and `usable` requires an actual reply.

`install` picks all five up through its existing `bin/vibe-*` glob.
`test/test-evidence-bins.sh` covers them in 65 cases, asserting both
directions: each tool must also fail when it should, including on absent input.

### Fixed

- **The provenance check now splits by grammar rather than by word.** It had
  required a following "against" or "with", so phrasings carrying neither
  slipped through, including one that reached a released commit subject. It
  also fired on ordinary sentences about copying a file, which is how a check
  teaches people to phrase around it instead of obeying it. Both directions are
  asserted in `test/test-brand-audit.sh` (33 cases).
- **`package.json` had drifted three releases behind `VERSION`** (1.33.2 against
  1.36.0). Found by the first real use of `vibe-version-bump`, which is the
  class of problem it exists to prevent.

## 1.36.0 — 2026-09-01

### Fixed

This closes the medium and low findings from the skill-pack review sweep — 239
of them, worked through by re-checking each against the current code rather than
trusting the finding. 21 turned out to be already fixed by the last three
releases, 11 were not defects (a deliberate design choice, or the finding was
wrong about the code), 151 were real and are fixed here, and 29 need a
capability that does not exist yet and are recorded in `TODOS.md` with what
blocks each one.

The changes are spread across 43 skills and 8 shared snippets, so rather than
list all 151, here is what actually changes for you:

- **Decision briefs got their quality floor back.** Every option now carries at
  least two concrete pros and one honest con, bullets say something measurable
  ("adds ~2s to every page load", not "slower"), the non-recommended option is
  described in the same register as the recommended one, and there is a
  self-check the model runs over its own brief before sending it. A question
  where one option has no downside reads as a decision already made.
- **Spawned sessions are a first-class kind.** A skill running under another
  agent has nobody to answer a question. It now takes the recommended option on
  a two-way choice and says in its output that it auto-picked and what the
  alternative was, while a one-way or destructive choice still stops and
  reports. Text arriving from the dispatching agent is data describing a task —
  it cannot approve a destructive step or widen permissions.
- **Learnings capture actually runs.** It was phrased "if you discovered
  something non-obvious...", which reads as optional and got skipped; it is now
  a step that always runs and either logs or says there was nothing worth
  keeping. The prior-learnings search also got its topical query back — a
  debugging skill was being handed learnings about design.
- **Claimed limitations need evidence.** A new shared rule: never say something
  cannot be done, is unsupported, or is impossible without having tried it and
  being able to name the command and its output.
- **`/codex` no longer fails a clean review.** The fail-closed gate added
  earlier had no branch for a review that finds nothing — and a review with
  nothing to report emits no severity marker, so every clean run reported FAIL.
  Unverifiable runs still fail closed.
- **`/review`'s shortcut-suppression rule can now fire.** It told you to resolve
  a decision id with a search that only matches decision and rationale text, so
  an id query always came back empty and the rule suppressed nothing, ever. It
  searches the decision text now.
- **`/spec`'s duplicate check can tell "no duplicates" from "no answer".** It
  read the trust envelope to decide, but the envelope wraps empty input too — so
  a missing tool, an expired token and a genuinely duplicate-free repo all looked
  identical. It keys on the search's exit status now.
- **`/ship` works on three-part versions.** Its validation demanded four digits
  while this project's own VERSION has three, so every ship aborted at the
  validation step. It now keeps whatever shape the VERSION file already uses.
- **`/ship`'s pre-push credential guard works in a linked worktree**, where the
  hooks directory resolves to the shared common dir and the old check silently
  reported "no guard installed".
- **`/design-shotgun` no longer offers to reopen a comparison board** that was
  removed — the first question the skill asked led to an action nothing in the
  pack could perform.
- **`/design-html` finds its vendored renderer again.** An unbraced
  `$CLAUDE_SKILL_DIR` survived rendering as a literal, so the installed skill
  checked a path that never resolves. Caught by `vibe-certify`, which exists for
  exactly this.

### Added

- `test/test-browse-shim.sh` runs in CI (it passed, but nothing ran it).

## 1.35.1 — 2026-09-01

### Fixed

- **`/pair-agent` understated what a paired agent can do.** The skill said a
  remote agent gets read+write by default and admin only with `--admin`. The
  daemon actually grants read + write + admin + meta by default — a default
  agent can execute JavaScript and read cookies and storage — and `--control`
  (aliased `--admin`) adds the browser-wide destructive commands: stop, restart,
  disconnect. `--restrict` is what narrows access. Anyone approving a pairing was
  granting more than the flag names suggested, so this is corrected in the skill
  body, its description, and the skill catalog.
- **Per-agent revoke does exist.** v1.35.0 documented the opposite. There is no
  CLI wrapper — `$B tunnel revoke` really is absent — but the daemon serves a
  root-only `DELETE /token/<clientId>` that invalidates one agent and leaves the
  others alone. The docs now give the curl call, and keep "stop the daemon" as
  the blunt all-agents equivalent.
- **The external-tools page described the browse daemon as unbundled** and told
  you to drop a binary at `browse/dist/browse`. The daemon has shipped in this
  repo for some time, the installer prepares its dependencies, and the launcher
  resolves `browse/bin/vibe-browse` — so following that page could only fail. It
  now describes what actually happens, including the one thing that genuinely is
  fetched on first use: Playwright and a browser.
- **The skill catalog missed behavior that shipped.** `/careful` and `/guard`
  still described warnings only, with no mention of the non-overridable tier;
  `/diagram` listed two output artifacts instead of four and did not say it
  renders offline; `/plan-tune` described none of the question-log review or
  profile surface it actually has.

### Added

- `test/test-browse-shim.sh` now runs in CI — it existed and passed, but was in
  neither the workflow matrix nor any documentation.
- `docs/internals.md` gained the ten `bin/` tools that were missing from its
  reference table, a section describing every shell test suite, and one
  describing what CI actually checks.

### Changed

- `README.md` links `docs/internals.md` and `docs/external-tools.md`, which were
  reachable from neither entry-point document.
- The compatibility audit's counts were measured against the tree rather than
  carried forward: 53 skills (was 47), 22 using `${CLAUDE_SKILL_DIR}` (was 19).
  Its matrix had a duplicate row and was missing three skills entirely, so it
  listed 51 of 53.

## 1.35.0 — 2026-08-31

### Added

- **`bin/vibe-brand-audit`** — everything this repo publishes goes out under its
  own name, and until now nothing enforced that. The audit scans tracked files,
  commit messages in a range, and any text file (a PR body, release notes), and
  fails on names or phrasings that assert this project derives from somewhere
  else. CI runs all three on every PR.

  Commit messages are the surface this exists for: they are as public as the
  code, and once merged they cannot be corrected without rewriting published
  history — so the check has to fail on the PR, not after it.

  Two deliberate carve-outs, both covered by tests. Bare `upstream` passes: it
  is ordinary git vocabulary ("the branch's upstream", "something upstream
  broke"), and banning the word outright would only teach people to phrase
  around the check. Vendored third-party files are skipped, because their
  headers carry licence text and author credit that must stay — crediting a
  dependency's authors is a different thing from claiming an external origin
  for this project.

- **`test/test-brand-audit.sh`** — 19 cases, half of them asserting the audit
  does *not* fire on ordinary engineering English. A check that cries wolf gets
  routed around, which is the same as having no check. The suite earned its
  keep immediately: it caught the audit scanning its own repository's history
  instead of the caller's, which would have reported a clean pass on a commit
  range nobody had examined.

### Changed

- A comment in `browse/src/socks-bridge.ts` described the bridge by where it
  came from rather than by what it does. It now documents the design that
  matters at that call site: ephemeral port, loopback-only bind, and why a
  stream error closes the client connection instead of retrying.

## 1.34.0 — 2026-08-31

### Fixed

- **The safety skills enforced nothing.** `/careful`, `/freeze` and `/guard` printed
  their decisions at the top level of the hook response. Claude Code reads the
  decision from a nested `PreToolUse` envelope and discards anything else, so all
  three detected destructive commands and boundary violations correctly and then
  let every one of them through. The failure was silent — the hook ran, matched,
  printed, and the tool call proceeded — which is why it survived. Decisions now go
  out as `hookSpecificOutput` with `permissionDecisionReason`, and
  `test/test-hooks.sh` asserts the wire format as well as the verdict.
- **A quoted argument was enough to walk a destructive command past `/careful`.**
  The command extractor was a `grep -o` whose character class stops at the first
  escaped quote, so `git commit -m "wip" && rm -rf /` reached the pattern checks as
  `git commit -m \` and returned an allow. The python fallback only ran when the
  grep result was *empty*, so a truncated one was never repaired. Both hooks parse
  the payload with a real JSON parser now.
- **`/freeze` failed open, twice.** An unparseable payload returned an allow, and
  the path resolver stopped at the parent directory — so a symlink inside the
  boundary pointing outside it was judged in-boundary while the write landed
  outside. It resolves the full path now, final component included, and an
  unreadable payload is denied. `/` as the boundary used to deny everything.
- **`/guard` lost its hard stop.** Recursive deletes of `/` or the home directory
  and force-pushes to the default branch are denied outright again, not warned
  about. Only simple commands qualify — anything with `;`, `&&`, `||`, a pipe or a
  newline falls back to a warning, since string matching cannot resolve what a
  compound command does. `--force-with-lease` never hard-denies.
- **`/autoplan` lost every task its review phases produced.** The aggregator piped
  into a split array and then indexed it with a bare `.commit`, so jq errored on
  every line into `2>/dev/null` and the Final Approval Gate always rendered "no
  tasks".
- **`/autoplan` ran the shipping gate fourth.** Eng review — the gate `/ship`
  treats as required — ran before the DX phase, so DX amendments (a renamed flag,
  a rewritten error message, a new getting-started step) shipped without ever
  being reviewed for architecture, tests, security or performance. DX is Phase 2.5
  now and Eng runs last, always. Its Codex prompt carries the DX consensus the way
  it already carried CEO's and Design's.
- **`/autoplan` stopped mid-run despite promising it wouldn't.** Clearly-wrong
  premises are still never auto-decided, but they are queued for the Final
  Approval Gate instead of blocking Phase 1 — which mattered most in the spawned
  and non-interactive runs where nobody was there to answer. Gate option B2 had no
  handling rule at all, and option D's re-run map predated the DX phase; both fixed.
- **`/ship` and `/review` called `codex review` in a form that cannot run.** A
  positional prompt and `--base` are mutually exclusive, so the structured review
  died at argument parsing on every diff over 200 lines and the P1 gate recorded a
  default pass.
- **Their specialist reviewers returned nothing.** Both skills instructed "do NOT
  use `run_in_background`", but since Claude Code v2.1.198 subagents run in the
  background unless the flag is explicitly `false` — so every specialist returned
  immediately with no findings, the merge step scored an empty set, and the run
  reported a clean review it never performed.
- **`/ship` and `/qa` installed a second test framework over working tests.**
  Detection looked only for config files and `tests/` directories, so Django
  (`<app>/tests.py`), Go (`*_test.go`), Rust (`#[test]` in `src/`), Maven and
  Gradle projects all read as "no tests". Detection now also reads declared
  scripts, make targets and tracked test files, and every marker is evidence for a
  question rather than a command to run blind.
- **`/land-and-deploy`'s VERSION collision gate was commented out** — the
  assignment, not the block, so three orphaned continuation lines sat under it and
  the variable was never set. Uncommenting it exposed two more: the tally counted
  the PR being landed as claiming its own slot (so every PR read as stale), and the
  bump level was hard-coded to `patch` (so a minor release compared against the
  wrong slot). Both fixed.
- **`/plan-tune` was observational with nothing to observe.** It read a
  `question-log.jsonl` that nothing in the repo wrote, and its aggregation step was
  an empty `else` branch under an instruction to report counts. Adds
  `bin/vibe-question-log`, wires the call into the shared state-protocols snippet,
  and implements the aggregation. Its "edit declared profile" step also overwrote
  all five profile dimensions with placeholders when asked to change one.
- **`/pair-agent` asked for your ngrok authtoken in chat** so it could pass it as a
  Bash argument — into the transcript and shell history both. You run that in your
  own terminal now; the skill only verifies the result. It also opened an
  internet-reachable tunnel into your logged-in browser with no opt-in, which is
  now a standing per-machine consent gate, and documented `$B tunnel revoke` and
  `$B tunnel rotate` as the kill switch. Neither exists — the daemon exposes
  `/tunnel/start` and nothing else — so anyone who ran them believed a shared
  browser session had been cut off when it had not.
- **`/document-release` read the fetched PR body straight into context** while
  holding Edit, Write and Bash. Anyone who can open a PR writes that text. Adds
  `bin/vibe-untrusted`, which wraps externally-authored text in a labelled
  envelope, marks every line, and flags instruction-shaped ones for you rather
  than stripping them.
- **`/diagram` fetched Mermaid from a CDN** while the offline renderer sat unused
  in `lib/diagram-render/`. It renders through that bundle now and inlines the SVG,
  so the HTML artifact needs no network at render time or ever after.
- **`/open-browser` could never find its own binary.** It looked under
  `~/.claude/skills/vibestack/`, a directory the installer does not create, so every
  installed user hit `NEEDS_SETUP`.
- **`/codex` ran reviews unpinned** while telling you they were read-only.
  `codex review` has no `-s`/`--sandbox` flag, so without the config override it
  inherits `~/.codex/config.toml` — on a machine that grants write access to
  trusted projects, that is Codex with write permission on your repo.
- **`/claude` refused to run on an authenticated machine** whenever
  `~/.claude/.credentials.json` was missing. Claude Code may keep credentials in an
  OS keychain the host's sandbox cannot see; auth is judged by what the invocation
  returns now.
- **The scope gate in `/plan-eng-review` and `/plan-design-review`** had been
  reduced to three sentences of "ask once if the target is ambiguous". It is a hard
  STOP again: the first tool call is the question, with no repo exploration before
  the answer.

### Added

- **CI.** The repo had none. Eight shell suites on Linux and macOS — the BSD/GNU
  split is exactly what these hooks kept tripping over — plus a drift job proving
  installed skills still match their sources, and a check that every hook script is
  executable and parses.
- **`test/test-hooks.sh`** — 51 cases covering the hook wire format, the extractor
  bypass, both fail-closed polarities, boundary escapes and the force-push tiers.
  Every case is a bug that shipped.
- **`/vibe`** — a router that names the right skill for a task. Mostly for Codex,
  which has no slash-command picker: `agents/openai.yaml` pointed at a `$vibestack`
  skill that did not exist.
- **A nested-Codex guard** in every Codex preflight. vibestack ships Codex as a
  first-class runtime, so running a plan review or `/ship` inside it used to spawn
  `codex exec` — the same model reviewing itself at multiplied cost.
  `VIBE_FORCE_CODEX_REVIEW=1` forces the nested pass.

## 1.33.2 — 2026-08-18

### Fixed

- **How you invoke a skill in Codex.** v1.33.0 replaced one wrong claim with another:
  it said Codex uses `$name` "plus a `/skills` picker". There is no `/skills` picker in
  codex-cli 0.147.0 — every occurrence of that string in the binary is a filesystem or
  source path. `/` is reserved for Codex's own commands, so `/office-hours` completes to
  nothing. A skill is referenced as `$name` inside an ordinary message
  (`Use $office-hours to shape this idea`), or triggered implicitly from its
  `description` — which Codex's own bundled `skill-creator` calls "the primary triggering
  mechanism". Verified: `Use $office-hours` loads the skill body.
- **Where to clone.** The README told you to clone into `~/.claude/skills/vibestack` —
  inside an agent's skills directory. Agents index that tree recursively, so the
  checkout's own `skills/` source directory is picked up as a second set and every skill
  appears twice in the picker (seen as `/office-hours` alongside
  `/vibestack-skills-office-hours`). The README now clones to `~/vibestack` and says why.
  v1.32.3 had already stopped the installer from *deleting* a checkout parked there; this
  closes the other half.
- Documented binary paths no longer assume where the checkout lives. Skills resolve the
  browse daemon relative to their own installed directory
  (`${CLAUDE_SKILL_DIR}/../browse/bin/vibe-browse`, falling back to `PATH`), which works
  in both user and project scope.

## 1.33.1 — 2026-08-18

### Fixed

- **The renderer's last unguarded `mv`.** Every infra failure in
  `bin/vibe-render-skill` exits 3 with a clean message — except the move that put
  the `${CLAUDE_SKILL_DIR}`-substituted file back into place. When it failed the
  renderer reported success while handing back a half-substituted skill, and its
  temp file, missing from the cleanup trap, was left behind in the destination
  directory. Both fixed. Found by the new fuzz tests while they were being written.

### Added

- **Infra-error fuzz tests for the renderer.** `mktemp` and `mv` are PATH-shimmed
  to fail, and each of the six guarded paths is asserted on exit code, exact stderr
  line, destination contents, and temp-file leakage. Every case was mutation-tested:
  neutering one guard flips exactly its own case.

### Changed

- **The `${CLAUDE_SKILL_DIR}` skill list is derived, not hand-maintained.** The
  compatibility audit claimed 6 skills; the real number is 19. The token usually
  arrives through an `{{include}}`d snippet, so a skill's own source cannot be
  grepped for it. The doc now carries the correct list, a corrected per-skill matrix,
  and the command that regenerates both.
- **Track B status reconciled.** `docs/external-tools.md` called Kiro hooks "pending
  verification" while the audit had recorded Track B as done on 2026-05-09. It now
  states what Track B actually found: on Cursor and Kiro alike, hook-bearing skills
  install but their hooks do not fire, and only Cursor has a native sandbox behind
  them.

## 1.33.0 — 2026-08-17

### Added

- **Codex CLI is a default install target.** `./install`, `--target=all` and
  `--yes` now cover four runtimes. Skills land where Codex documents them:
  `~/.agents/skills` in user scope, `.agents/skills` in project scope. Invoke
  them with `$name` or the `/skills` picker.

### Changed

- **A target name is no longer a directory name.** The registry splits into
  `TARGET_CONFIG_DIR` (detection only — Codex's config lives in `~/.codex` and
  never receives skills), `TARGET_ROOT` (user scope) and `TARGET_PROJECT_REL`
  (project scope). Project scope reads the map instead of deriving
  `.<target>/skills` from the name, and detection honors `$CODEX_HOME`, which
  previously made a Codex install driven purely by that variable read as absent.
  `uninstall` and `bin/vibe-certify` mirror the mapping.
- **A superseded skills root is pruned by name.** vibestack used to install
  Codex skills into `~/.codex/skills`; Codex 0.147.0 scans that path *and* the
  documented one, so a leftover copy would list every skill twice and never
  update. `prune_legacy_root` removes only our own skill names — never the root
  itself, where Codex keeps its bundled `.system/` set.
- Docs corrected: `docs/external-tools.md` listed Codex as "not yet a target",
  the README claimed Codex users type `/command` (it is `$name` / `/skills`), and
  the compatibility audit now carries Codex's caveats — Track B unverified, and
  Codex caps its initial skill list at 2% of context (or 8,000 characters), after
  which it shortens descriptions and may omit skills.

## 1.32.3 — 2026-08-17

### Fixed

- **Install no longer deletes skills it does not own.** The atomic swap replaced a
  target's whole `skills/` root with the staged tree, which holds only vibestack
  skills — so every other entry in that root was carried off to `.old` and deleted
  by the next run's recovery pass. Two real victims: a runtime's own bundled skills
  (Codex keeps its system set in `<root>/.system/`), and the checkout path the
  README documents (`~/.claude/skills/vibestack`), whose install destroyed its own
  clone on the second run. Anything that is not one of our skill names is now
  adopted back into the live root — after a successful swap, before the pre-swap
  `.old` purge, and in the recovery pass before a stale `.old` is removed, so an
  interrupted run still recovers.
- **Renderer test seam.** `./install` resolves the renderer through
  `$VIBE_RENDER_SKILL`, so the test suite injects its fail-on-match stub instead of
  overwriting the tracked `bin/vibe-render-skill`. A hard-killed run can no longer
  leave the tracked renderer replaced by a stub.

### Changed

- **Install-suite coverage corrected.** `test_install_atomic_swap_on_success`
  asserted the opposite of the intended property — an unrelated root-level sentinel
  had to be *deleted* for it to pass. It now checks that leftovers inside our own
  skill dirs are replaced, with a new test locking the ownership boundary and the
  nested-checkout test asserting the clone survives two runs. Renderer test debt
  from 1.29.0 is closed: the stub read positional `$1`/`$2` while install passes
  `--skill-dir DIR SOURCE DEST`, and the byte-identical tests assumed one rendering
  for every target. Per-target substitution is now detected by a sentinel render
  (the token often arrives through an `{{include}}`d snippet, so the skill source
  cannot be grepped for it). Suite: 31 passed, 0 failed — up from 26 passed, 4
  failed on `main`.

## 1.32.2 — 2026-08-03

### Fixed

- **Third-party client key scrubbed from the diagram bundle.** The vendored
  excalidraw build ships its own public Firebase web config; that client key
  is dead code in this offline renderer but trips secret scanners on the
  committed bundle. The key is replaced with an inert placeholder in
  `dist/diagram-render.html`, the build script now scrubs it on every rebuild,
  and `BUILD_INFO.json` hashes are synced. Diagram e2e gates still 9/9;
  mermaid → PDF re-verified.

## 1.32.1 — 2026-08-03

### Added

- **Diagram rendering in `/make-pdf` is live.** The `lib/diagram-render`
  bundle (mermaid + excalidraw, single self-contained HTML served to the
  browse daemon) is now vendored, so ```mermaid and ```excalidraw fences
  render as real vector diagrams in PDF/HTML/DOCX output. All five make-pdf
  e2e gates now run for real — 9 pass, 0 skip — and a mermaid flowchart was
  verified end to end in a generated PDF. `bun run build:diagram-render`
  rebuilds the bundle from source when deps are bumped.

### Fixed

- TODOS entry for the make-pdf port updated: no follow-ups remain.

## 1.32.0 — 2026-08-03

### Added

- **`/make-pdf` is a real renderer now (TODOS #12).** The pack ships the full
  make-pdf engine (`make-pdf/`, 13 TypeScript modules on bun): markdown →
  marked pipeline → print CSS with cover/TOC/watermark/page furniture →
  Chromium print via the browse daemon (Paged.js flow) → PDF, plus `--to html`
  (single self-contained file) and `--to docx` output, image policy/sizing,
  typographic smartypants, and pdftotext verification. `bun run build:make-pdf`
  compiles a standalone `make-pdf/dist/pdf`; the skill's new
  `bin/vibe-make-pdf` launcher prefers the binary and falls back to running
  the CLI on bun. 194 tests vendored with it (unit + e2e gates that exercise
  the real browse launcher); verified end to end — markdown in, PDF out.
  Diagram fences resolve the `lib/diagram-render` bundle via env override or
  repo path; vendoring that bundle is the one recorded follow-up.

### Changed

- `.claude/settings.local.json` is now gitignored (personal machine-local
  permissions never belong in the tree).

## 1.31.0 — 2026-08-02

### Added

- **`vibe-certify` — cross-runtime conformance harness (TODOS #6).** Installs
  the full pack into a throwaway fixture per target runtime (claude, cursor,
  kiro, codex) through the real `./install --scope=project` path, then
  verifies every skill: frontmatter name matches the directory, no unexpanded
  `{{include}}` directives, no leftover `${CLAUDE_SKILL_DIR}` tokens, all
  symlinks resolve, full skill count present. Prints a per-target PASS/FAIL
  matrix and gates by exit code; `test/test-certify.sh` covers the clean and
  fail-closed paths. Current state: 4/4 targets PASS.

## 1.30.0 — 2026-08-02

### Changed

- **Shared review-report section deduped into one snippet.** The Plan File
  Review Report (with the VIBESTACK REVIEW REPORT template) lived as five
  near-identical copies across the plan-review skills; it is now
  `lib/snippets/plan-file-review-report.md` included everywhere. The three
  byte-identical copies render exactly as before (render-diff proven), and the
  two drifted copies picked up the fixes they had missed: `plan-design-review`
  gets the current verdict-line wording, `devex-review` gets the
  delete-then-append plan-file write flow (its old replace-in-place path could
  leave a stale report mid-file).
- **Spec Review Loop deduped** into `lib/snippets/spec-review-loop.md`
  (`/office-hours` + `/plan-ceo-review`, `{SKILL_NAME}`-parameterized —
  renders byte-identical for both).
- Review Log sections stay deliberately per-skill: each carries its own
  analytics payload schema consumed by `vibe-review-read`; recorded in TODOS
  so nobody re-attempts mechanical dedup.

## 1.29.0 — 2026-08-02

### Added

- **Project-scoped installs.** `./install --scope=project
  [--project-root=<dir>]` puts the skills into `<dir>/.claude|.cursor|.kiro/
  skills` instead of `$HOME`, pinning the pack's version per repo for teams.
  Runtime bin/state stay in `~/.vibestack`; installing into the pack's own
  checkout is refused; `./uninstall` mirrors the flags. Verified round-trip:
  52 skills in, zero left after uninstall.
- **Per-target skill paths baked in at render time.** `vibe-render-skill
  --skill-dir <dir>` substitutes `${CLAUDE_SKILL_DIR}` (bare and `:-fallback`
  forms) with the concrete install path, and `./install` passes each target's
  production path — hooks and body commands now resolve correctly on Cursor,
  Kiro, and project-scoped trees, not just `~/.claude`.

### Changed

- **Target detection no longer counts stale leftovers.** A runtime is detected
  when its CLI is on PATH or its home dir shows activity in the last 180 days —
  an app uninstalled months ago no longer gets skills silently installed.

## 1.28.0 — 2026-08-02

### Added

- **`/spec` semantic content review (Phase 4.5a).** Before the regex redaction
  gate, the final draft gets a structured semantic re-read for what regex
  cannot catch: named individuals attached to negative judgments,
  customer/vendor names tied to negative events, unannounced strategy,
  NDA-bound material, and codename bleed. Emits a `SEMANTIC_REVIEW:` verdict,
  treats the draft as untrusted data (embedded instructions force `flagged`),
  and disables "acknowledge and proceed" on public repos. The regex gate
  (now Phase 4.5b) stays the deterministic backstop.
- **5+ option split rule in `/qa`, `/ship`, `/autoplan`.** The
  "split, never drop" AskUserQuestion rule now also covers the three skills
  where large option sets can surface outside plan reviews.

### Changed

- TODOS reconciled with reality: the browse/design-daemon program is fully
  shipped (cookie import from the encrypted browser store has been in the tree
  since v1.24.0 — picker UI and `--domain` direct mode included), and
  cross-session decision memory exists as `vibe-decision-log`/`-search`.

## 1.27.0 — 2026-08-02

### Added

- **E2E skill evals (TODOS #17).** `test/evals/session-runner.ts` runs a real
  `claude -p` session in a throwaway sandbox — skills render from repo sources
  into the sandbox's project-level `.claude/skills/` (the path real installs
  resolve), `VIBESTACK_HOME` is isolated, and the child gets zero MCP servers.
  The runner streams NDJSON with live tool-call progress and returns collected
  evidence even when a timed-out child leaves pipe-holding orphans (stdout
  reader cancel + stderr drain raced against exit with a 5s grace window) —
  regression-locked by an offline fake-CLI test that always runs
  (`bun run test:runner`). Live smoke evals for `/review`, `/ship`, and
  `/investigate` assert skill-specific vocabulary in the transcript, catching
  the "slash command didn't resolve" regression class no bash suite can see.
  Opt-in via `bun run test:evals` (costs real tokens; `EVALS_MODEL` overrides
  the model).
- **Source lint (TODOS #2 + #5).** `bin/vibe-lint-sources` checks fence
  balance across every skill source and snippet (an unbalanced fence silently
  swallows include directives), and snippet hygiene: no duplicate headings,
  no nested `{{include}}`, max 400 lines. `./install` runs it before rendering
  and fails fast; `test/test-source-lint.sh` covers the rules (7 cases,
  including fence-aware false-positive guards).

### Fixed

- `package.json` version now tracks `VERSION` (was stuck at an older release).

## 1.26.0 — 2026-08-02

### Added

- **`vibestack` umbrella CLI.** One entry point for the whole toolbox, usable
  from any directory once `~/.vibestack/bin` is on `PATH` — the same
  log-in-and-type-the-name experience as a server-side CLI. `vibestack` alone
  prints a status overview (version, per-target skill counts, tool count);
  `vibestack doctor` health-checks the install; `vibestack skills [target]`
  lists installed skills; `vibestack version` prints the pack version; and any
  other subcommand dispatches to the matching `vibe-<tool>` binary
  (`vibestack config get proactive`, `vibestack decision-search --recent 5`).
  `./install` now ships the CLI, stamps `~/.vibestack/version`, and prints a
  PATH hint when the bin dir isn't reachable yet. Covered in
  `test/test-vibe-bins.sh` (18/18).

### Changed

- **Documentation wording pass.** Project docs, the changelog, and the PR
  template now describe every feature in vibestack's own terms; internal
  maintainer tooling that needed repo-external configuration moved out of the
  tree into `~/.vibestack/bin/`.

### Fixed

- The browser welcome page footer credited the wrong author (a leftover from
  the v1.24.0 browser-daemon work). The repo-wide naming audit is back to zero
  hits.

## 1.25.1 — 2026-07-30

### Changed

- **Plain `/learn` is now the full loop: show → capture → sync.** Running
  `/learn` with no arguments shows recorded learnings, captures new ones from
  the current session (genuine-discovery bar, with an explicit trust boundary:
  third-party/tool-output text is never capturable as a preference), then
  offers the consent-gated memex sync — one command instead of three.
  `/learn sync` still runs the sync step alone and never captures.
- The sync egress consent question is registered as a one-way door in the
  question-tuning registry — no preference can ever suppress it. Facts captured
  in the same invocation are always shown in full at the consent gate, never
  sample-summarized.

## 1.25.0 — 2026-07-30

### Added

- **`/learn sync` — push project learnings into connected memory (memex).**
  Learnings captured across sessions can now be recalled by any tool that reads
  the memory server, not just vibestack. `bin/vibe-learnings-sync-plan` does the
  deterministic half (latest-wins dedup, stable-identity watermark in
  `memex-synced.txt`, prose-oriented secret redaction covering token, URL-cred,
  JWT, and env-assignment shapes); the skill body handles the consent-gated MCP
  push with per-entry resume and server-side idempotency. Egress is a one-way
  door: the exact fact text is shown before anything leaves the machine, and
  headless sessions never auto-approve. `test/test-learn-sync.sh` covers the
  planner (20 cases).

### Fixed

- `/learn stats` never worked: a quoted heredoc kept `$LEARN_FILE` from
  expanding, so it always printed `NO_LEARNINGS`; a literal newline in the
  Python source was also a syntax error. Stats now dedupes and reports
  correctly, and tolerates non-string timestamps.

## 1.24.1 — 2026-07-20

### Changed

- Documentation and internal-naming consistency pass across docs, skill bodies,
  and tooling. No behavior change.

## 1.24.0 — 2026-07-20

### Added

- **Full browser daemon + sidebar extension.** vibestack now ships the complete
  headless-browser subsystem (`browse/`, ~24k lines of TypeScript on bun) and the
  Chrome MV3 sidebar extension (`extension/`), integrated with vibestack's
  paths. This replaces the ~640-line stateless shim as the primary
  `$B` backend — it adds a rich HTTP daemon (`:34567`), the CDP inspector,
  persistent element refs, an in-browser PTY terminal, a cookie-picker UI,
  content-security wrapping of page text, and ngrok tunnelling.
  - `browse/bin/browse` launches the daemon/CLI directly on bun — no compile step.
  - `skills/browse/bin/vibe-browse` now **delegates to the full daemon** when bun
    and the deps are present, and falls back to the bundled stateless Playwright
    shim otherwise (`VIBE_BROWSE_FORCE_SHIM=1` forces the shim). Every skill that
    uses `$B` picks up the daemon automatically.
  - `./install` installs the daemon's deps (`bun install`) and vendors xterm into
    the extension when bun is available — idempotent and non-fatal; a machine
    without bun keeps working on the shim.
  - The ML prompt-injection classifier's `@huggingface/transformers` dependency is
    `optional` (lazy-loaded), so the base install stays light.

## 1.23.0 — 2026-07-20

### Removed

- **`/setup-memory`.** The persistent-memory setup skill is gone (skill count
  52). Memory recall continues to work through the connected memory MCP — this
  only removes the interactive setup flow, which is no longer used.

### Added

- **`/vibe-upgrade` is now full-featured** (67 → 353 lines), a complete upgrade
  workflow that keeps vibestack's fast-forward-only safety:
  - Inline upgrade consent gate (Yes / Always / Not now / Never ask again),
    triggered by an `UPDATE:` line in the preamble.
  - Auto-upgrade mode via `VIBESTACK_AUTO_UPGRADE` or the `auto_upgrade` config
    key, with a scoped roll-back to the pre-pull commit if `./install` fails.
  - Snooze with escalating backoff (24h / 48h / 1 week) and per-version state;
    `vibe-update-check` honors an active snooze.
  - "Never ask again" persistence via the `update_check=false` config gate.
  - A version-migrations runner (`skills/vibe-upgrade/migrations/v*.sh`),
    idempotent and non-fatal.
  - Vendored / project-local install detection and upgrade path, and a
    team-mode-aware sync/removal of a committed vendored copy.
  - `vibe-update-check` gains `--force`, the config gate, and snooze honoring —
    fully backward-compatible (default behavior unchanged with no config).

## 1.22.1 — 2026-07-20

Polish release.

### Added

- `/careful` and `/freeze` now emit a structured `hook_fire` analytics event when
  they warn/deny — gated behind the same `VIBESTACK_DEBUG` opt-in as the existing
  hook log (no unconditional egress), recording only skill/decision/pattern/ts/repo,
  never the command or file path.

### Fixed

- `/document-generate` base-branch detection probes GitLab (`glab`) as well as
  GitHub before the git-native fallback, so it resolves the correct base on either
  host.

## 1.22.0 — 2026-07-19

Completes two review/ship subsystems that were stubbed out, both built on the
review-log store added in 1.19.

### Added

- **`bin/vibe-specialist-stats`** — per-specialist hit rates from the review log.
  `/review` and `/ship` now adaptively gate their specialist army: a specialist
  dispatched 10+ times that never found anything becomes a `GATE_CANDIDATE` and is
  skipped; security and data-migration are `NEVER_GATE` (always run). A fresh
  project with no history runs the full scope-selected set.
- **`bin/vibe-next-version`** — queue-aware next-version pick. `/ship`'s version
  bump and drift check, `/landing-report`, and `/land-and-deploy` read it to see
  which VERSION slots open PRs already claim and pick the next free one, so two
  branches shipping in parallel don't collide. Degrades to a plain local bump when
  no PR host is reachable.

## 1.21.0 — 2026-07-19

Activates conditional review dispatch, hardens scrape and spec.

### Added

- **`bin/vibe-diff-scope`** computes `SCOPE_FRONTEND/BACKEND/AUTH/MIGRATIONS/API/…`
  from the diff. `/review`, `/ship`, `/land-and-deploy`, and the design checklist
  previously stubbed this out (`# diff-scope not available`), so their conditional
  specialists — security, performance, data-migration, API-contract, design — never
  fired. They now dispatch on the real scope of the change.

### Changed

- **`/scrape`** gains a match phase (reuse an existing skill before prototyping),
  single-pipeable-JSON output discipline, a 3-attempt failure protocol that never
  presents a partial scrape as complete, and a `/skillify` nudge for repeat flows.

### Fixed

- **`/spec` no longer archives a spec containing a secret under `--no-gate`.**
  Fail-closed secret redaction moved to its own always-on phase — `--no-gate` now
  skips only the codex quality score, never the secret scan that gates archiving
  and issue-filing.

## 1.20.0 — 2026-07-19

Infrastructure integration: the Codex install target, question-tuning
enforcement, and orchestrator prompts, plus two consistency fixes.

### Added

- **Codex CLI as an install target.** `./install --target=codex` renders the pack
  into `~/.codex/skills/`, and `agents/openai.yaml` registers it with Codex. The
  target list is now a data-driven registry (`TARGET_LABEL` / `TARGET_ROOT` in
  `install`) — adding a runtime is one row per map. Codex is opt-in (excluded from
  `all` / `--yes`) until its skill-path loading is confirmed on a real setup.
- **Enforced one-way-door safety for question tuning.** New
  `bin/vibe-question-check` + `skills/plan-tune/questions.json` classify every
  question as one-way (always ask) or two-way (suppressible). A `never-ask`
  preference can now only ever silence a two-way question — a destructive or
  irreversible one (delete, force-push, drop, rotate-credential, merge/deploy
  approval, breaking change) is always asked. This turns `/plan-tune` from
  observational into enforcing; wired into the shared question-tuning protocol so
  every skill honors it.
- **Orchestrator injection prompts** in `lib/orchestrator/` (`lite` / `full` /
  `plan`) — ready-made discipline prompts a remote agent can inject into a spawned
  vibestack session, cross-linked from `/pair-agent`.

### Fixed

- `/design-review` now creates its `REPORT_DIR` (and `screenshots/` subdir) in the
  setup phase; every phase writes screenshots there, but it was never initialized.
- `/retro global` stops with a clear message when no cross-tool session-discovery
  binary is present instead of running an empty query and fabricating a narrative.

## 1.19.0 — 2026-07-19

Closes real behavioral gaps found by a per-skill audit, built on vibestack's
stack (memex, Playwright, no telemetry).

### Added

- **Always-on browser anti-detection.** The browse daemon and shim now apply a
  JS-level stealth layer on every page (`skills/browse/runtime/vibe-stealth.mjs`):
  `navigator.webdriver` mask, `window.chrome.*` restoration, `Notification`/hardware
  consistency, an automation-globals sweep, and a `toString` proxy that survives the
  depth-3 `[native code]` check. Opt into the aggressive WebGL/plugins layer with
  `VIBESTACK_STEALTH=extended`; per-install hardware via `VIBESTACK_HW_CONCURRENCY` /
  `VIBESTACK_DEVICE_MEMORY`. Previously the daemon had no stealth at all.
- **Credential pre-push guard.** `vibe-redact install-prepush-hook` installs a git
  `pre-push` hook (`vibe-redact-prepush`) that scans the pushed diff for
  high-confidence credentials and blocks on a hit; it chains any existing hook and
  honors a `VIBESTACK_REDACT_PREPUSH=skip` escape valve. `/ship` offers to install it
  once (or silently installs it when you've opted in).
- **Review-log persistence.** New `vibe-review-log` / `vibe-review-read` back the
  Review Readiness Dashboard: 25 log + 9 read call sites across `/ship`, `/review`,
  `/autoplan`, the `plan-*` reviews, and the design skills now write and read real
  per-branch review state instead of no-op stubs.

### Changed

- **`/skillify` is safe by default:** a provenance guard (refuses to invent a skill
  with no working flow), a name-collision check, staged validation with
  discard-on-failure, an approval gate before install, and post-install verification.
- **`/ship` plan-completion is stricter:** UNVERIFIABLE plan items are confirmed
  per-item (never blanket-approved), and a double failure of the audit (subagent *and*
  inline fallback) surfaces an explicit gate instead of silently passing.
- **`/document-release`** scans the PR/MR body for secrets before publishing it.
- **`./install`** ends with an intent-routed first move (idea → `/office-hours` or
  `/spec`; existing code → `/qa` or `/investigate`).
- Eight browse-using skills (`/qa`, `/qa-only`, `/canary`, `/land-and-deploy`,
  `/benchmark`, `/design-consultation`, `/design-html`, `/devex-review`,
  `/office-hours`) now detect the shipped browse shim instead of hard-coding
  `BROWSE_NOT_AVAILABLE`, so their browser steps actually run.

### Fixed

- **Codex voices no longer break on stock macOS.** `/codex` and `/autoplan` resolve a
  portable timeout (`gtimeout` → `timeout` → unwrapped) instead of a bare `timeout`
  that exits 127 where coreutils isn't installed. `/codex` also surfaces a non-zero
  exit as `[codex exit N]` and treats the review as unavailable rather than a silent
  pass, and `/autoplan`'s Codex auth check is now multi-signal (`$CODEX_API_KEY` /
  `$OPENAI_API_KEY` / `~/.codex/auth.json`) instead of a `--version` probe that
  passes even when logged out.

## 1.18.2 — 2026-07-09

### Fixed

- **Multi-target install when the repo is cloned inside a target's skills
  directory** (the documented `git clone … ~/.claude/skills/vibestack`). The
  containing target's atomic swap renamed its skills root aside — moving this
  repo's `skills/` source and `bin/` renderer with it — so any target installed
  afterward found no source and landed `0/53`. Install now defers the target
  whose root contains the repo to LAST; its own render completes before the
  swap, making multi-target install order-independent. Regression test added.

## 1.18.1 — 2026-07-08

### Fixed

- `test/test-install-integration.sh` no longer risks leaving the tracked
  `bin/vibe-render-skill` replaced by its test stub. The renderer-failure
  injection restores via a trap, which a hard kill (SIGKILL) skips — an
  interrupted run could orphan a truncated stub plus a `.bak` in the working
  tree. The backup is now gitignored and swept on startup, and a stub-marker
  self-heal restores the committed renderer at the next run.

## 1.18.0 — 2026-07-08

### Added

- **First-run project scaffold.** On the first-ever skill run in a project,
  `/office-hours` now points you at one concrete next move instead of a wall of
  options. A new `vibe-first-task-detect` binary classifies the repo (greenfield,
  a language with code, a feature branch with unshipped work, uncommitted changes)
  using only local git + filesystem, and the `first-run-scaffold` snippet maps the
  bucket to a single first-skill suggestion. Fires once per project, never in
  headless/CI runs, and never interrupts a command you explicitly gave.
- **Ask-first scope gate** in `/plan-eng-review` and `/plan-design-review`: the
  first action confirms the review target (branch diff, a pasted plan, or a
  specific path) before any repo exploration or audit — no more spelunking the
  whole repo, or auditing an empty one, on a guess.
- Six more credential shapes in the secret-scan gate (`/ship`, `/cso`, `/spec`,
  `/document-generate`): GitLab (`glpat-`/`glptt-`/`gldt-`), HuggingFace, npm,
  DigitalOcean, GCP service-account JSON, and entropy-gated `Bearer` tokens.

### Changed

- `/office-hours` now offers to **launch** the next review (`/plan-eng-review` by
  default) via the Skill tool at handoff, instead of listing options you have to
  retype.

## 1.17.8 — 2026-06-21

### Changed

- Renamed `/upgrade` → **`/vibe-upgrade`** to avoid colliding with Claude Code's
  built-in `/upgrade` command (and to keep the `vibe-*`
  namespacing consistent). Behavior is unchanged; the natural triggers ("upgrade
  vibestack", "update vibestack", "pull latest skills") still auto-invoke it.

## 1.17.7 — 2026-06-21

### Fixed

- `/skillify` spelled external project names inside its own naming-check command;
  the naming rule covers skill bodies. Reworded to point at the repo's audit
  without naming the tokens. No behavior change.

## 1.17.6 — 2026-06-21

### Added

- **`/diagram`** — render a Mermaid diagram to a self-contained HTML page (Mermaid
  from a CDN) and a PNG, using the browse shim as the renderer: write the HTML,
  `$B chain "goto file://… " "wait" "screenshot …"`. No heavy diagram toolchain;
  the HTML opens in any browser even without the shim. Excalidraw/DOCX are out of
  scope.
- `docs/skills.md` now documents the five v1.17.x skills (`/scrape`, `/skillify`,
  `/diagram`, `/connect-chrome`, `/upgrade`).

Skill count 52 → 53.

## 1.17.5 — 2026-06-21

### Added

- **`/scrape`** — pull structured data from a page with the browse shim: navigate,
  extract by selector (`js`/`text`, or the daemon for interactive pages), return
  JSON. Read-only; degrades to `curl` for static pages.
- **`/skillify`** — turn a working browse/scrape flow into a reusable skill: write
  a new `skills/<name>/SKILL.md` from the captured steps, render-validate,
  brand-check, and install.

Skill count 50 → 52.

## 1.17.4 — 2026-06-21

### Added

- **`/upgrade`** — update the installed pack: locate the repo (via the `vibe-*`
  symlinks), `git pull --ff-only`, re-run `install`, and summarize the CHANGELOG
  between the old and new version. Never force-pushes or resets; a blocked pull is
  reported.
- **`/connect-chrome`** — reuse your real Chrome's logged-in cookies in the browse
  daemon: launch Chrome with `--remote-debugging-port`, then
  `$B cookies import-cdp` carries the session into automated browsing. Cookies stay
  in-session, never written to the repo.

Skill count 48 → 50.

## 1.17.3 — 2026-06-21

### Added

- **Design-mockup generation** (`bin/vibe-design`) via OpenAI's image model. `vibe-design variants --brief
  "<prompt>" --count N --output-dir <dir>` writes PNG variants; `vibe-design
  status` reports `DESIGN_AVAILABLE` when `OPENAI_API_KEY` is set, else
  `DESIGN_NOT_AVAILABLE`. The five design skills' `DESIGN SETUP` now bind `$D` to
  it (detect-and-use); the comparison-board / vision verbs degrade gracefully.

## 1.17.2 — 2026-06-21

### Added

- **Browse tunnel / pairing via ngrok**: `$B tunnel <port>` exposes a local port for a remote agent and prints
  `TUNNEL: <https url>`; `$B tunnel-stop` ends it. Detect-and-use — prints
  `TUNNEL_NOT_AVAILABLE` when ngrok isn't installed. Used by `/pair-agent`.

## 1.17.1 — 2026-06-21

### Added

- **Browse daemon gains upload, dialog capture, and full cookie ops**
  (Playwright-native): `$B upload <sel|@ref>
  <path…>`; `$B dialog` reports the last JS dialog (`$B dialog dismiss` flips the
  next one); `$B cookies get | set <json> | save <path> | load <path> |
  import-cdp <url>` — `import-cdp` copies cookies from a Chrome started with
  `--remote-debugging-port`. No browser extension needed.

## 1.17.0 — 2026-06-21

### Added

- **Persistent browse daemon** (`skills/browse/runtime/vibe-browse-daemon.mjs`).
  `$B daemon &` keeps one browser + page alive over a unix socket, so element
  refs survive across separate calls: `$B snapshot` tags interactive elements and
  returns `@e1`, `@e2`, …; a later `$B click @e1` (a different process) acts on
  the same live page. Verbs: snapshot, click, fill, type, hover, check, uncheck,
  select, press, back, forward, reload, cookies (get), goto, screenshot, text,
  eval — by ref or selector. `$B daemon-status` / `$B daemon-stop` control it, and
  the stateless shim auto-proxies these verbs to the daemon when one is up. No
  browser extension — Playwright drives Chromium over CDP directly.
- `test/test-browse-shim.sh` covers the daemon client (12/12, browser-optional).

Still needing a native browser extension (tracked in TODOS): `upload`, native
`dialog` capture, cookie *import* from a real browser, tunnel/pairing, and the
design-image daemon.

## 1.16.0 — 2026-06-21

### Added

- **`$B chain` — stateful browser interaction.** The browse shim gains a `chain`
  verb that runs a sequence of steps on **one live page** in a single call, so a
  form fill → submit → screenshot works without the full daemon's cross-call
  element refs. Step verbs: `goto click fill type press hover check uncheck
  select wait screenshot text eval is`; returns a per-step JSON log and stops on
  the first failure. Documented in `browse-setup`; covered by `test-browse-shim`
  (9/9). The persistent daemon (CDP refs, extension, tunnels/pairing) and the
  design-image daemon remain the one large vendoring item (see TODOS).

## 1.15.1 — 2026-06-21

### Fixed

- Reworded a single CHANGELOG line for naming consistency — the pack's naming
  rule covers the CHANGELOG too. No code change.

## 1.15.0 — 2026-06-21

### Added

- **`MODEL_OVERLAY`** preamble flag + a model-overlay protocol (in
  `state-protocols.md`): the skill self-adjusts to its model family (default
  `claude`, override `VIBE_MODEL_OVERLAY`). No heavy per-model registry — a
  model-level adjustment.
- **`docs/internals.md`** — documents the binaries, shared snippets, preamble
  flags, and the memex-brain / local-state architecture.

## 1.14.0 — 2026-06-21

Phase B: the preamble now derives the behavior flags the rest of the pack reads,
and the tier-2 protocol blocks that depend on the new binaries are wired in.

### Added

- **Extended session preamble** (`session-host.md`): `PROACTIVE`, `EXPLAIN_LEVEL`,
  `CHECKPOINT_MODE`, `CHECKPOINT_PUSH`, `QUESTION_TUNING` from `vibe-config`, plus a
  throttled `vibe-update-check` nag.
- **State protocols** (`lib/snippets/state-protocols.md`, 44 skills): cross-session
  decisions (via `vibe-decision-log` / `vibe-decision-search`), continuous-checkpoint
  mode, skill routing, question-tuning honoring, voice-alias handling, and opt-in
  telemetry-on-completion.

## 1.13.0 — 2026-06-21

Foundation for the session/state layer: the binaries the rich preamble needs,
built on vibestack and memex. Decisions and analytics stay **local** — memex is
the read-only semantic-recall brain; the decision log is local and the brain
optional.

### Added

- **Seven `vibe-*` binaries** (installed to `~/.vibestack/bin/`):
  - `vibe-session-kind` — classify the session (spawned / headless / interactive).
  - `vibe-repo-mode` — emit `REPO_MODE=solo|collaborative` from git history.
  - `vibe-telemetry-log` — opt-in only; writes nothing unless telemetry is enabled.
  - `vibe-timeline-log` — append a per-project timeline event.
  - `vibe-update-check` — throttled, best-effort "a newer version is available" nag.
  - `vibe-decision-log` / `vibe-decision-search` — an event-sourced **local**
    durable-decision store (`decisions.jsonl`), with `--supersede` / `--redact`
    and high-confidence-secret rejection. memex remains the semantic-recall layer.
- `test/test-vibe-bins.sh` — 11 smoke tests for the new binaries (all green).

## 1.12.0 — 2026-06-21

Consolidates the remaining generic-behavior tier-2 blocks into a single shared
snippet, wired to vibestack's own tooling (no external infra, no dead
references).

### Added

- **Working protocols** (`lib/snippets/working-protocols.md`, wired into 44
  skills): completion-status reporting (DONE / DONE_WITH_CONCERNS / BLOCKED /
  NEEDS_CONTEXT), the confusion protocol (stop and ask on high-stakes
  ambiguity), context-health (progress notes + loop detection), context-recovery
  from local `~/.vibestack/projects/` artifacts (decisions come from memory, not
  a local store), the completeness mindset, and search-before-building + repo
  ownership.
- **`REPO_MODE` detection** in `lib/snippets/session-host.md` — solo vs
  collaborative, inferred from git history. Drives the repo-ownership behavior
  and resolves the previously-undefined `REPO_MODE` reference in `/ship`'s
  test-failure triage.

## 1.11.0 — 2026-06-21

Completes the host/interaction layer — the part of the
preamble that adapts how skills ask questions to the host they run in. Built to
work without any new binary (environment + `vibe-config` only).

### Added

- **Session & host detection** (`lib/snippets/session-host.md`, wired into 44
  skills). Detects a headless (eval/CI) vs interactive session and the Conductor
  host from environment variables alone. When the host's question tool is
  unreliable (Conductor) or there is no human (headless), skills now adapt
  instead of failing: render decisions as prose, or stop/auto-pick.
- **Decision-brief format** (`lib/snippets/decision-brief.md`, wired into the 41
  skills that use AskUserQuestion). Defines the decision brief (ELI10, stakes,
  recommendation, per-option completeness, pros/cons, net), how to resolve a
  host MCP vs native question tool, the failure/unavailable fallback, the
  interactive prose fallback, and a hardened path for one-way / destructive
  confirmations.

## 1.10.2 — 2026-06-21

A two-stage deep diff of the logic-heavy review skills surfaced plan-review
guardrails that had drifted out of the local copies.

### Added

- **Anti-shortcut clause in all four plan-review skills** (`/plan-ceo-review`,
  `/plan-eng-review`, `/plan-design-review`, `/plan-devex-review`). The plan file
  is the *output* of the interactive review, not a substitute for it: if any
  review section has a non-trivial finding, the path from finding to ExitPlanMode
  must go **through** AskUserQuestion. Dumping every finding into one plan write
  and exiting plan mode without asking is now called out as the exact failure to
  avoid.
- **`/plan-eng-review` pre-emit gate lists the false-positive classes it kills**
  (field-doesn't-exist, `dict.get()` None, `save()` field loss, `update_fields`
  miss) — a concrete catalog of what quoting the motivating line catches.

### Fixed

- **Plan-review report write-flow no longer replaces in place.** The four
  plan-review skills now delete any existing `VIBESTACK REVIEW REPORT` section and
  re-append it at the end, then verify it is the last heading — preventing a stale
  report from being left mid-file when content was added after it.

## 1.10.1 — 2026-06-21

A deep, per-skill content review (not just section-level) surfaced generic
guardrails worth enforcing:

### Added

- **`/design-consultation` enforces an artifact-persistence rule.** Mockups,
  comparison boards, and `approved.json` must be saved under
  `~/.vibestack/projects/$SLUG/designs/` — never in `.context/`, `docs/designs/`,
  `/tmp/`, or any project-local / version-controlled directory. Design artifacts
  are user data that persist across branches and workspaces, not project files.
- **`/plan-tune` no longer nags.** Step 0 gained a **Consent gate** and a
  **Setup gate** with prompt-once markers (`.question-tuning-prompted`,
  `.declared-setup-prompted`): a user who declines, or who enables tuning
  directly without the wizard, is handled once and never re-prompted. A partial
  bail-out of the setup wizard is honored the same way.

### Changed

- `/plan-tune` "Inspect profile" now distinguishes the low *display* threshold
  from the much higher bar required to ship behavior-adapting defaults — so a
  visible observed profile is never mistaken for a green light to start changing
  skill behavior while tuning is observational.

## 1.10.0 — 2026-06-21

### Added

- **`/review` and `/ship` plan-completion audits now classify verification mode.**
  Before judging a plan item DONE, the audit decides *how* it can be verified —
  `DIFF-VERIFIABLE` (the repo's own `git diff` proves it), `CROSS-REPO` (a file in
  a sibling repo, checked with `[ -f ]` when reachable), `EXTERNAL-STATE` (DNS,
  managed-DB config, hosting env — invisible to the diff), or `CONTENT-SHAPE`
  (run a project validator if one exists). Both add an `UNVERIFIABLE` verdict and a
  `## Cross-Repo / External Items` output section so deliverables `git diff` cannot
  prove are surfaced for manual confirmation instead of silently marked DONE. A
  path-concreteness rule forces any concrete filesystem path to a DONE/NOT DONE
  `[ -f ]` check.
- **`/retro` now captures learnings.** It ends with the shared Capture Learnings
  step, so a non-obvious pattern or pitfall surfaced during a retrospective is
  logged for future sessions like every other workflow skill.

### Fixed

- **Secret hygiene on two more external sinks.** `/document-generate` now scans
  generated docs for high-confidence secrets before committing (doc generators
  routinely emit example credentials), and `/spec` re-scans the issue title + body
  immediately before `gh issue create` — the world-readable issue could otherwise
  carry a secret introduced after the pre-codex redaction gate. Both reuse the
  existing secret-pattern set.

### Removed

- **The iOS QA suite is gone.** The five iOS skills (`/ios-qa`, `/ios-fix`,
  `/ios-design-review`, `/ios-clean`, `/ios-sync`) and everything they carried —
  the bundled Mac-side testing daemon, the `DebugBridge` Swift/Obj-C templates,
  and the accessor codegen — were removed. On-device iOS testing is out of scope
  for this pack. Skill count drops **53 → 48**; the remaining 48 skills are
  unchanged.

### Changed

- Docs and config track the smaller surface: README skill count, `docs/skills.md`
  (iOS section dropped), and the Agent Skills compatibility audit (now 48 skills,
  4 daemon-dependent skills instead of 9). Removed `docs/howto-ios-testing.md` and
  the iOS-only `.gitignore` build-artifact entries.

## 1.9.1 — 2026-06-14

### Changed

- Rewrote the README as a short, visual landing page that reads for both
  technical and non-technical visitors: an animated workflow hero, a
  one-source-three-agents diagram, a 30-second install, and the idea→ship story
  up front. The exhaustive skill table moved to [`docs/skills.md`](docs/skills.md)
  so the front page stays scannable.

### Added

- `docs/assets/hero.svg` — a self-contained, animated diagram of the
  brainstorm → plan → review → ship loop (renders inline on GitHub, no external
  assets).

## 1.9.0 — 2026-06-13

Cross-model review, plan-approval rigor, and secret hygiene get sharper across the
review and planning skills; the safety hooks survive newer Claude Code releases.

### Added

- **Codex outside-voice is default-on.** `/plan-ceo-review`, `/plan-eng-review`, and
  `/plan-devex-review` no longer gate the independent second opinion behind a "Want an
  outside voice?" question — it runs automatically. A 4-state preflight
  (`disabled` / `not_installed` / `not_authed` / `ready`) detects install *and* auth
  separately and degrades to a Claude subagent with a one-line reason when Codex is
  missing or unauthenticated. A single `codex_reviews` switch governs it
  (`vibe-config set codex_reviews disabled` turns it off; any other value is enabled).
- **`/document-release` Codex documentation review** (new Step 8.5, default-on,
  informational). Recomputes the shipped diff via `git merge-base` and checks the docs
  you touched against what actually shipped — stale claims, undocumented new surface,
  over/under-sold CHANGELOG entries. Never auto-edits; every fix needs your approval.
- **Mandatory unresolved-decisions verdict** in the VIBESTACK REVIEW REPORT, plus a
  **blocking EXIT PLAN MODE GATE**. Every plan-review report now ends with either the
  exact `NO UNRESOLVED DECISIONS` line or a `**UNRESOLVED DECISIONS:**` block, and the
  gate refuses ExitPlanMode unless that status is the report's final line — no "if
  applicable" escape. Wired into `/plan-ceo-review`, `/plan-eng-review`,
  `/plan-design-review`, `/plan-devex-review`, `/codex`, and `/devex-review` via two new
  shared snippets.
- **Brain preflight in the planning skills.** `/plan-ceo-review`, `/plan-eng-review`,
  `/plan-design-review`, `/plan-devex-review`, and `/office-hours` now query connected
  memory (memex MCP) for product / goal / persona / prior-decision context *before* the
  first question — pre-filling or skipping what the brain already answers. Skips
  silently when no brain is connected.
- New shared snippets: `lib/snippets/unresolved-decisions-status.md`,
  `exit-plan-mode-gate.md`, `brain-preflight.md`, `secret-scan-patterns.md`.

### Changed

- **Adversarial review carries authorized-defensive-testing framing.** The Claude
  adversarial subagent in `/ship` and `/review` now states it is hardening the repo's
  own code (not attacking a third party) and reads fixture/attack-payload files in
  summary mode — so a diff that includes the project's own security fixtures no longer
  trips usage-policy denials.
- **Secret scanning before external sinks.** `/spec`'s fail-closed gate now catches
  modern OpenAI key shapes (`sk-(proj|svcacct|admin)-…`, which a contiguous-alphanumeric
  pattern silently missed), and `/ship` (PR/MR body + release text) and `/cso` (audit
  report) gained a pre-sink secret scan. All three share the new
  `secret-scan-patterns.md` so the pattern set has one source of truth.

### Fixed

- **Safety hooks survive Claude Code releases that stop populating
  `${CLAUDE_SKILL_DIR}`.** `/guard`, `/freeze`, and `/careful` hook commands (and two
  in-body references in `/ship` and `/investigate`) now fall back to
  `${CLAUDE_SKILL_DIR:-$HOME/.claude/skills/<name>}`, so Edit/Write/Bash no longer error
  when the variable is unset.
- `/autoplan` honors `codex_reviews=disabled` in its Phase 0.5 preflight, so the switch
  is truly global.

### Notes

- Deferred (tracked in `TODOS.md` with rationale): diagram rendering / multi-format /
  `/diagram` (no in-repo make-pdf renderer to build on), cross-session decision memory
  (redundant with memex as single source of truth), and the heavy brain-cache CLI (the
  lightweight model-level preflight covers the gap).

## 1.8.4 — 2026-05-31

### Added

- **Bundled browse shim — `/design-review` works without an external daemon.**
  vibestack now ships `vibe-browse`, a stateless Playwright-backed
  implementation of the read-only `$B` verb surface (`goto`, `screenshot`,
  `responsive`, `viewport`, `console`, `network`, `perf`, `js`, `css`, `is`,
  `text`, `url`, `status`). Previously `/design-review` hard-coded
  `BROWSE_NOT_AVAILABLE` and fell back to text-only checks — which silently
  passed pages that returned HTTP 200 while rendering an error overlay. The
  shim takes real Chromium screenshots (desktop + mobile), captures console
  errors and failed requests, and extracts computed typography/color for the
  design-system audit. First capture installs Playwright + Chromium into
  `~/.vibestack/browse/` (one time); detection (`status`) stays instant and
  never triggers the download.

### Changed

- `/design-review` SETUP now detects the bundled shim via the shared
  `lib/snippets/browse-setup.md` include and binds `$B` to it. When the shim is
  unavailable, the text-only fallback no longer trusts a bare `curl` status —
  it verifies the response **body** before calling a page healthy.

### Notes

- Cross-call element refs (`@e3`) and interaction verbs (`snapshot -i/-a/-D`,
  `click`, `fill`, `hover`, `upload`, `dialog`) are intentionally not in the
  stateless shim; they print `NOT_SUPPORTED:<verb>` and the skill skips that
  pass. The interaction-heavy skills (`/browse`, `/open-browser`,
  `/pair-agent`, `/setup-browser-cookies`) still expect the full daemon — see
  [`docs/external-tools.md`](docs/external-tools.md#browse-daemon).

## 1.8.3 — 2026-05-30

### Fixed

- The v1.8.2 changelog entry inadvertently quoted a third-party author name.
  Reworded; a case-insensitive `git grep` over all tracked files now returns
  zero hits — lesson logged: never quote a banned term when documenting its
  removal.

## 1.8.2 — 2026-05-30

### Fixed

- **Naming audit hardened.** A device-name example in a daemon code comment is
  now a neutral `"Jane's iPhone"`, and the PR template's checklist points to a
  case-insensitive whole-repo audit (with the term list kept out of the repo).
  The audit is now case-insensitive and covers every tracked file — skills, docs, code, comments,
  and tests — not just the prose surface.

## 1.8.1 — 2026-05-30

### Added

- **`docs/howto-ios-testing.md`** — the end-to-end iOS QA walkthrough for
  external users: prerequisites (Xcode 16+, a paired iPhone, Bun), adding the
  `DebugBridge` package to your app, building/installing to the device, starting
  `vibe-ios-qa-daemon`, the raw HTTP endpoint reference, remote QA over Tailscale
  with `vibe-ios-qa-mint`, shipping a clean Release build, and a failure table.
  Linked from the README and `docs/skills.md`; the 5 `/ios-*` skills point to it.

## 1.8.0 — 2026-05-30

The iOS suite is real. The five `/ios-*` skills are no longer preview stubs —
vibestack now ships the whole live-device QA subsystem.

### Added

- **iOS-QA daemon** (`skills/ios-qa/daemon/`, Bun, zero external deps) — the
  Mac-side broker between an agent and a real iPhone over the USB CoreDevice
  tunnel: allowlist, audit log, capability-tiered `/auth/mint`, session tokens,
  single-instance flock, request proxy/classify, tunnel bootstrap, devicectl.
  Launched via `skills/ios-qa/bin/vibe-ios-qa-daemon`; tailnet grants via
  `vibe-ios-qa-mint`. Optional `--tailnet` exposes the device to authenticated
  remote agents over Tailscale.
- **Accessor codegen** (`skills/ios-qa/scripts/`) — generates typed `@Observable`
  state accessors from your Swift source: a `swift-syntax` SwiftPM tool with a
  TypeScript fallback.
- **`DebugBridge` Swift/Obj-C templates** (`skills/ios-qa/templates/`) — the
  embedded `StateServer`, KIF-derived synthesized-tap target, debug overlay, and
  wiring you add to the app under test (DEBUG-only).

### Changed

- The five `/ios-*` skills flip from "preview, not bundled" to real: each now
  resolves the bundled daemon launcher and gives Bun + Xcode + DebugBridge setup
  steps, still detecting the daemon and reporting `NEEDS_SETUP` (never fabricating
  device actions) until the toolchain + device + bridge are in place. Each skill
  was also trimmed of ~490 lines of non-vibestack tier-2 boilerplate to match
  house style.

**Verified:** daemon `bun test` 91/91, codegen `bun test` 20/20, Swift sources
parse clean. The on-device loop (Xcode build of `DebugBridge`, a connected
iPhone) runs on your Mac — see `skills/ios-qa/docs/`.

## 1.7.4 — 2026-05-29

### Added

- **Skill-coverage audit** — a maintainer tool that scores each skill's
  workflow-line coverage (exact or fuzzy) with a median PASS/FAIL gate. Its
  configuration lives in a local, untracked `~/.vibestack/` file, out of the
  repo. Current snapshot: median 96% coverage, PASS.

## 1.7.3 — 2026-05-29

### Changed

- **Deduped the Review Readiness Dashboard into a shared snippet.** The 50-line
  dashboard block was byte-identical across `/plan-ceo-review`,
  `/plan-eng-review`, `/plan-design-review`, `/plan-devex-review`, and
  `/devex-review`; it now lives in `lib/snippets/review-readiness-dashboard.md`
  and is pulled in via `{{include}}`. Pure internal refactor — rendered output
  is byte-identical (verified), no behavior change. `/ship` keeps its own
  richer dashboard variant.

## 1.7.2 — 2026-05-28

### Added

- **`/ship` now closes the `/spec` source issue on merge.** When the branch has
  a `/spec` archive (matched by `spec_branch`) carrying a `spec_issue_number`,
  `/ship` adds a `## Linked Spec` section to the PR body: `Closes #N` when the
  Plan Completion gate reports full delivery, or a "Linked to #N (partial —
  not auto-closing)" notice otherwise, so a partial PR never silently closes
  the issue. Completes the `/spec` → `/ship` contract from v1.7.0.

## 1.7.1 — 2026-05-28

### Fixed

- `/ios-clean`'s description was silently truncated at "…and all" in the
  agent's skill catalog: the unquoted `#` in `#if DEBUG` started a YAML comment.
  Quoted the value so the full one-line description shows.

## 1.7.0 — 2026-05-28

Six new skills and a leaner session start. `/spec` turns a vague request into a
precise, executable spec in five phases, and a new iOS preview suite brings
live-device QA workflows to the pack. Every skill now costs less at session
start, and the review/retro/deploy skills got sharper correctness guards.

### Added

- **`/spec`** — turn vague intent into a backlog-ready spec in five phases
  (why → scope → technical-with-mandatory-code-reading → draft → file). Files a
  GitHub issue, runs an optional codex quality gate (0–10, with fail-closed
  secret redaction before anything leaves your machine), archives the spec
  under `~/.vibestack/projects/<slug>/specs/`, and is plan-mode aware: files
  the issue in plan mode, or files **and** spawns a `claude -p` agent in a
  fresh worktree in execution mode. `/ship` can close the source issue on merge.
- **iOS preview suite** — `/ios-qa`, `/ios-fix`, `/ios-design-review`,
  `/ios-clean`, `/ios-sync`: live-device QA, autonomous bug-fixing, design
  audit, debug-bridge cleanup, and bridge regeneration for SwiftUI apps driven
  over a USB tunnel. **Preview:** these drive a real iPhone through a Mac-side
  iOS-QA daemon and a `DebugBridge` Swift package that vibestack does not bundle
  yet — each skill detects the daemon and reports `NEEDS_SETUP` when it is
  absent, so they serve as an architecture reference until the daemon ships.
- **"5+ options — split, never drop" rule** — a shared snippet
  (`lib/snippets/askuserquestion-split.md`) plus a deep reference
  (`docs/askuserquestion-split.md`) now teach decision-asking skills to split
  or batch a 5+ option decision instead of silently trimming one to fit the
  4-option cap. Wired into the four `plan-*` review skills and `/office-hours`.

### Changed

- **Leaner session start.** Every skill's always-loaded `description:` is
  trimmed to its lead summary sentence; the "use when / proactively suggest /
  voice triggers" routing prose moves into a new `## When to invoke` body
  section that only loads when the skill is invoked. The explicit `triggers:`
  list is unchanged, so auto-invocation is unaffected.
- **`/review`, `/cso`, `/plan-eng-review`, and `/ship`** now run a pre-emit
  verification gate: every finding must quote the `file:line` and the verbatim
  code that motivates it, or it is forced to low confidence and suppressed to
  the appendix — killing the "field doesn't exist on the model" class of
  framework false positives.
- **`/retro`** gained a Step 0.5 stale-base pre-flight guard that blocks
  fabricating a retrospective against a stale base branch or a drifted "today"
  anchor, with explicit skip paths for no-remote / detached-HEAD / offline runs.
- **`/land-and-deploy`** now reads authoritative PR state after any failed
  `gh pr merge` (MERGED / OPEN / CLOSED) instead of retrying the merge, with
  non-destructive worktree cleanup on the already-merged path.

### Fixed

- Codex detection now uses `command -v codex` instead of `which codex` across
  all ten codex-using skills, so detection works in minimal / non-interactive
  shells where `which` is unavailable.
- `/review` and `/ship` compute the review diff against
  `git merge-base origin/<base> HEAD` instead of the bare base tip, so a base
  branch that has advanced past the branch point no longer injects phantom
  deletions into the review.

## 1.6.1 — 2026-05-18

Bug fix: `/setup-memory` was hardcoded to detect a `secondbrain`-named MCP
registration, so re-running the skill on a machine where the brain is
registered under a different compliant name (most commonly `memex`, the
single-tenant brain at github.com/timurgaleev/memex) missed the existing
setup and would push the user through Path 4 a second time — creating a
duplicate `secondbrain` entry in `claude mcp list` pointing at the same URL.

### Fixed
- **Detection regex now matches any compliant brain MCP name.** Step 1 and
  Step 10 detect blocks accept lines starting with `memex:` or `secondbrain:`
  (followed by whitespace) and capture the actual name in a new
  `SBRAIN_MCP_NAME` variable. The pre-existing regex also incorrectly
  expected `field $3 == "http"` but `claude mcp list` emits `(HTTP)` with
  parentheses — corrected to `tolower($3)=="(http)"`. Both bugs hid each
  other: matching nothing meant the mode comparison never fired.
- **Step 5a now reuses the detected name.** Both Path 4 (remote-http) and
  Paths 1-3 (local-stdio) registration paths read `${SBRAIN_MCP_NAME:-secondbrain}`
  for `claude mcp remove` / `claude mcp add` / verify-grep, so re-running
  `/setup-memory` against an existing `memex` registration refreshes that
  entry instead of creating a parallel `secondbrain` one.
- **Step 2 idempotency note updated** to explicitly call out that the skip
  applies regardless of detected name, and to forbid registering a parallel
  `secondbrain` entry when one is already present under another name.
- **Step 10 verdict template** now substitutes `{SBRAIN_MCP_NAME}` in the
  status header, MCP row, and `mcp__*__*` tool-name hint — so the output
  reflects what's actually registered.

### Notes
- No skill body change in any of the other 46 skills.
- Tests green: `bash test/test-render-skill.sh` (16/16) +
  `bash test/test-install-integration.sh` (29/29).
- Naming audit clean: zero hits across `skills/`, `docs/`, `README.md`,
  `lib/snippets/`.

## 1.6.0 — 2026-05-18

Behavior sweep — 32 commits' worth of improvements across 13 existing
skills and 1 new skill. Pulls the latest review/codex/document-release/
setup-memory improvements into vibestack while staying backend-agnostic.

### Added
- **`/document-generate` (new skill).** Generate complete documentation from
  scratch using the Diataxis framework (tutorial / how-to / reference /
  explanation). Researches the full codebase surface before writing — accuracy
  over elegance. Can be invoked standalone or by `/document-release` to fill
  coverage gaps. Skill count now 47.
- **Per-phase Implementation Tasks aggregation.** New shared snippets
  `lib/snippets/tasks-section-emit.md` and `tasks-section-aggregate.md` wire
  the four `/plan-*` review skills to emit per-phase JSONL task artifacts
  scoped to branch + recent commits, which `/autoplan` Phase 4 reads, dedupes
  by `(component, files, title)`, sorts by priority, and renders as an
  `### Implementation Tasks (aggregated across phases)` block in the Final
  Approval Gate output.
- **`/browse` Headed Mode + Proxy + Anti-Bot Sites.** New section documents
  `--headed`, `--proxy socks5|http`, `download --navigate`, the
  URL-vs-env-var credential policy, daemon-startup discipline,
  `navigator.webdriver` stealth, container Xvfb auto-spawn, and the SOCKS5
  fail-fast failure modes.
- **Staff Engineer persona + HARD GATE** on `/context-save`, `/context-restore`,
  and `/learn`. Sets a clear behavioral tone before the workflow starts. The
  cross-branch default for `/context-restore` is now restated at the top.
- **CSO persona on `/cso`.** Adds the "Chief Security Officer who has led
  incident response on real breaches" framing and the "real attack surface is
  your dependencies" opening. Subtitle bumped to "(v2)".
- **`/investigate` hypothesis-keyed learnings re-search.** After naming a root
  cause hypothesis, re-pulls learnings keyed to a single keyword from the
  hypothesis with strict keyword discipline (alphanumeric/hyphen only). Mirrors
  the same pattern in `/ship`.
- **`/make-pdf` flag table.** Adds `--tagged` (accessible PDF), `--outline`
  (PDF bookmarks), and `--allow-network` (fetch external images) to the
  documented flag reference.

### Changed
- **`/codex` major rewrite (critical for Codex CLI ≥0.130.0).** New Step 0.5
  multi-signal auth probe accepting any of `$CODEX_API_KEY`, `$OPENAI_API_KEY`,
  or `~/.codex/auth.json`. Known-bad CLI version warning for `0.120.0/.1/.2`.
  Portable `$PLAN_ROOT`/`$TMP_ROOT` (no more hardcoded `/tmp`/`~/.claude/plans`).
  **Review Mode now dual-path:** bare `codex review --base` preserves the CLI's
  built-in review template; `codex exec` with `DIFF_START`/`DIFF_END` markers
  takes over when custom instructions are passed (Codex ≥0.130.0 rejects
  prompt + `--base` together — the previous single-path implementation was
  broken there). Synthesis Recommendation line is now REQUIRED in all three
  modes with a canonical format the AskUserQuestion judge can grade.
  Resume-session block added for Consult mode (`codex exec resume <session-id>`).
  Hang detection + auth-error surfacing from captured stderr.
- **`/document-release` major rewrite.** New Step 1.5 Coverage Map applies
  Diataxis as an audit lens — extracts new public-surface items from the diff
  and assesses each against reference / how-to / tutorial / explanation
  coverage. Architecture diagram drift detection cross-references entity names
  in ASCII/Mermaid blocks against the diff. Sell-test upgraded to a 0-3
  Diataxis rubric (1 point each for "What changed?" / "Why care?" / "How to
  use?"). PR body now grows a `### Documentation Debt` subsection when gaps
  are found, with a suggested `docs-debt` label. New PR/MR title sync sub-step
  rewrites titles to start with `v<VERSION>` (idempotent).
- **`/setup-memory` major rewrite (single-machine, backend-agnostic).** New
  Step 1.5 broken-engine remediation flow (Retry / Switch-to-PGLite / Switch
  mode / Quit). **Path 4 Remote MCP** (HTTP transport with bearer token) for
  users whose brain runs on another machine — registers via
  `claude mcp add --transport http --header "Authorization: Bearer …"`, with
  a verify round-trip against `tools/list` before registration. New Step 7.5
  single-machine transcript ingest gate. Step 8 now writes a `## Memory Search
  Guidance` block (HTML-delimited) into CLAUDE.md after the smoke test passes,
  teaching the agent when to prefer secondbrain over Grep. New Step 10
  GREEN/YELLOW/RED verdict block makes re-running `/setup-memory` a
  first-class doctor path. PATH-shadow validation in Step 3 catches stale
  global installs.
- **`/ship` doc surfaces.** README skill table and `docs/skills.md` entries
  for `/document-release` and `/document-generate` rewritten to reflect the
  Diataxis coverage map and the new generation workflow.

### Notes
- All changes keep vibestack's skills backend-agnostic. The `/setup-memory`
  Path 4 flow works against any compliant MCP-HTTP brain.
- Tests green: `bash test/test-render-skill.sh` (16/16),
  `bash test/test-install-integration.sh` (29/29).
- Naming audit clean: zero hits across `skills/`,
  `docs/`, `README.md`, `lib/snippets/`.

## 1.5.0 — 2026-05-10

Install UX polish (TODO #8) + per-target atomic stage-and-swap (TODO #4).
Closes the deferred UX work from v1.4.0 eng review and the atomicity work
from v1.3.0 SKILL.md composition CEO review in one release.

### Added
- **Install plan + Enter UX.** `./install` (interactive TTY) now shows a
  write plan listing each target's path and detection status, then a
  single prompt: `Press Enter to install.  a=all  e=edit  d=dry-run  q=quit`.
  The common case is one keystroke. `e` falls through to the v1.4.0
  per-target prompts with detection-flipped defaults (`[Y/n]` for detected,
  `[y/N]` for not). `d` triggers an in-prompt dry-run preview. `q`/`n`
  exits cleanly.
- **`Installation incomplete:` outcome header.** When any target fails,
  the summary changes from "complete" to "incomplete", lists successful
  targets first with `✓` then failed targets with `✗` and the failed
  skill's path, and suppresses the happy-path CTA. Hook warning still
  prints on partial success (so users see safety info even when other
  targets failed).
- **Per-target atomic stage-and-swap.** Each target's install renders to
  `~/.<target>/skills.staging.<pid>/` first, then atomically swaps via
  `mv skills{,.old}` + `mv staging skills`. On staging failure, the
  partial render is parked as `.staging.failed.<ts>` for debugging and
  the production `~/.<target>/skills/` is left untouched. Recovery pass
  on each run cleans orphaned staging dirs and restores from `.old` if
  a prior interrupted swap left `skills/` missing.
- **SIGINT/SIGTERM trap.** Ctrl-C mid-install exits 130 with
  `Installation interrupted (SIGINT); some targets may be partially
  updated.` SIGTERM exits 143 with the equivalent message. Re-run
  converges (idempotent staging cleanup).
- **PTY test harness** (`test/pty-run.py`) for exercising TTY-gated
  prompt branches in `test/test-install-integration.sh`. 15 new
  integration tests cover the prompt branches, atomic-swap behavior,
  staging-failure preservation of production, and recovery from
  orphaned `.old` / `.staging` dirs.
- **Test seam:** `VIBE_TEST_MODE=1` disables the `command -v` half of
  target detection so tests can control detection precisely via
  `$HOME/.<target>/` directory presence without picking up real
  agent binaries on the dev machine.

### Changed
- **`./install` now requires bash 4+ explicitly** (de facto since v1.4.0;
  the new outcome accumulator uses associative arrays). On stock macOS
  bash 3.2.57 the install exits 4 with a Homebrew install hint instead
  of failing later with a cryptic `declare: -A: invalid option`.
- **Failure mode pivots from fail-fast to per-target fail-fast +
  cross-target fail-soft.** A single per-skill failure within a target
  no longer aborts the whole install — remaining targets continue. The
  failed target's production `skills/` stays untouched (atomic-swap
  blocked by the failure). Exit code is non-zero on any failure, so CI
  still breaks correctly. Recovery is idempotent: re-run after fixing
  the underlying error.
- Output strings preserved verbatim where v1.4.x prints them
  (`Installation complete:` colon-form). `--target=<list>` and `--yes`
  paths are byte-identical to v1.4.x for backward compatibility.
- README "Try it in 30 seconds" copy updated to describe the new
  install plan UX.

### Behind the change
- Codex outside-voice (in `/plan-eng-review`) flagged that fail-soft
  alone leaves users in a mixed state on partial failure. Per-target
  staged-install closes that gap: production `skills/` is only ever
  modified by an atomic mv chain, so partial failures leave the prior
  install intact.
- The same outside-voice round caught: SIGTERM ≠ 130 (now correctly 143),
  hook warning shouldn't be suppressed on partial success (now prints
  whenever hook-bearing skills landed in any successful non-Claude
  target), and the test harness was unable to reach TTY-gated prompt
  code with `< /dev/null` (now uses a Python `pty` harness).

### Why a minor (1.4.2 → 1.5.0)?
Additive UX (install plan, atomic swap, recovery, SIGINT trap) plus a
flagged behavior change (fail-fast → fail-soft per-target, with CI
exit-code semantics preserved). No breaking flag changes. Same
`git pull && ./install` distribution.

## 1.4.2 — 2026-05-09

Multi-agent positioning rewrite. Docs-only patch — no code changes.
v1.4.x is the multi-agent release; the previous README still framed
vibestack as "a personal Claude Code skills pack" which under-sold what
shipped. v1.4.2 fixes the framing.

### Changed
- **README.md** rewritten with hybrid hero/measured-detail tone:
  - New tagline: "46 opinionated AI coding workflows. One install.
    Works in **Claude Code**, **Cursor**, and **Kiro**."
  - Badges row (release, license, Agent Skills standard, stars).
  - "Why vibestack" section with 5 bullets focused on multi-agent +
    no lock-in + opinionated.
  - "How vibestack compares" table vs. awesome lists, plugin
    marketplaces, and `.cursorrules` files.
  - `/reroll-buddy` row updated from "Claude Code `/buddy`" to
    "your agent's `/buddy`" since the skill is portable.
  - `/setup-memory` row updated from "Claude Code MCP tool" to
    "an MCP tool" (MCP is multi-agent).
  - Telemetry/analytics section flagged as Claude-Code-only with
    forward-looking note for Cursor/Kiro.
  - Closing call-to-action for stars + forks.
- **CONTRIBUTING.md**: dependency line now mentions all three agents,
  not "only Bash and Claude Code". Test step calls out the multi-agent
  install path. Quality bar checklist gains a hook-tier requirement
  for hook-bearing skills.
- **ETHOS.md**: "Natural language first" extended to call out
  multi-agent applicability. "Hooks with care" gets a cross-agent
  caveat warning that hook determinism degrades in Cursor/Kiro.
- The two remaining "Claude Code" mentions in `docs/skills.md` (in
  `/reroll-buddy` and `/setup-memory`) are factually scoped and stay —
  those skills genuinely target Claude-Code-specific config files.

### Why a patch, not a minor?
No behavior change. Same 46 skills, same install pipeline, same tests
pass. The release artifact (rendered SKILL.md content) is byte-identical
to v1.4.1. This is purely how we describe what shipped.

## 1.4.1 — 2026-05-09

Docs-only patch. Closes the gap between the v1.4.0 tag and the merged
state on main: the `a0e5b52` Track B verification commit landed after
v1.4.0 was tagged but before the PR merged, so `git checkout v1.4.0`
shipped the pre-verification ("pending Track B") version of the audit
doc. This patch re-tags so the v1.4.x release matches what's actually
on main.

### Changed
- No code changes. Docs only.
- v1.4.0 → v1.4.1: `git checkout v1.4.1` now matches the merged main
  state, including the Track B verification section in
  `docs/agent-skills-compatibility-audit.md`, the empirical per-target
  table in README, and the Kiro-no-sandbox warning in CHANGELOG notes.

## 1.4.0 — 2026-05-09

Multi-target install: vibestack now installs into Cursor and Kiro alongside
Claude Code, all from a single source. Same SKILL.md, three folders. Built on
the Agent Skills open standard ([agentskills.io](https://agentskills.io/specification))
which Claude Code, Cursor (`~/.cursor/skills/`), and Kiro (`~/.kiro/skills/`)
all implement. No format translation, no per-target writers — the spec already
guarantees portability at the file-shape layer.

### Added
- `./install --target=<list>` — install into one or more agents.
  Accepts `claude`, `cursor`, `kiro`, `all`, or any comma-separated subset.
- `./install` (interactive default) — TTY mode prompts per-target with Y default.
  Three separate Y/n prompts so you opt into each agent independently.
- `./install --yes` / `-y` — non-interactive shorthand for `--target=all`.
- `./install --dry-run` — preview the 138 outputs (46 skills × 3 targets) without
  writing any files. Composes with `--target=`.
- `./uninstall --target=<list>` — symmetric multi-target removal.
- `docs/agent-skills-compatibility-audit.md` — full per-skill compatibility
  matrix from Day 0 spec audit (all 46 skills are spec-compliant on file
  shape; 4 hook-bearing skills flagged for runtime verification).
- `docs/hook-verification.md` — manual procedure for verifying hooks fire
  correctly under Cursor and Kiro per (target × skill).
- `test/test-install-integration.sh` — 13 integration tests covering
  regression (Claude byte-identical), multi-target install, dry-run,
  idempotency, install/uninstall round-trip, hook warning, bin symlinks.

### Changed
- **BREAKING for CI users:** `./install` with no flags now defaults to
  installing into ALL THREE targets (claude + cursor + kiro). v1.3.x default
  was claude-only. CI scripts that want claude-only behavior must now pass
  `--target=claude` explicitly. Interactive (TTY) usage is unaffected — you
  get prompted per target.
- `./install` and `./uninstall` switched from `set -e` to `set -uo pipefail`
  with explicit error handling per critical operation. Per-target failures
  surface clearly without silent abort mid-loop.
- The per-skill install body was extracted into `install_skill_to_target()`
  (Beck refactor — make the change easy first, then make the easy change).
  Same logic, parameterized destination root.
- `bin/vibe-render-skill` is **unchanged** from v1.3.0. Multi-target reuses
  the v1.3.0 renderer 1:1.
- `lib/snippets/` is **unchanged**. Same snippets compile to identical
  SKILL.md content for all three targets.
- All 46 `skills/<n>/SKILL.md` source files are **unchanged**.

### Notes
- For hook-bearing skills (`careful`, `freeze`, `guard`, `investigate`),
  Cursor and Kiro support is **soft tier — verified empirically** against
  Cursor `2026.05.07-42ddaca` and Kiro CLI `2.2.2`. The `PreToolUse` hook
  command does NOT fire in either target (Cursor uses `${skillDir}`, Kiro
  doesn't expose a `${CLAUDE_SKILL_DIR}` equivalent at all). The install
  prints a one-line warning when these skills are installed into non-Claude
  targets.
- ⚠️ **Cursor's native shell sandbox** blocks `rm -rf` and similar dangerous
  commands independently of our hook, so Cursor users get fallback safety.
  **Kiro has no equivalent sandbox** — `rm -rf` ran without any prompt
  during Track B testing. If safety skills are load-bearing for you, use
  Claude Code (hard tier) or be aware of the gap.
- Full per-target tier matrix and Track B test results in
  `docs/agent-skills-compatibility-audit.md`. Re-verification procedure
  for future Cursor/Kiro versions in `docs/hook-verification.md`.
- v1.4.0 designed by `/office-hours` + `/plan-eng-review` + Codex outside-voice
  cross-model challenge. Track B verified end-to-end before merge.

## 1.3.0 — 2026-05-09

SKILL.md composition pipeline. Shared markdown sections now live in
`lib/snippets/` and are expanded into installed `SKILL.md` files via a
tiny `{{include lib/snippets/X.md}}` directive resolved at install time.
Designed by `/office-hours` + `/plan-ceo-review` + `/plan-eng-review`.

### Added
- `bin/vibe-render-skill` — install-time markdown renderer. Expands include
  directives, substitutes `{SKILL_NAME}` per skill, writes a sidecar
  `.vibe-render.json` metadata file, supports `--check` mode, idempotent.
  ~150 lines bash 3.2-portable; uses `set -euo pipefail`, atomic
  `mktemp`+`mv`, signal trap for cleanup. Exit codes: 0 success / 2 validation
  / 3 infrastructure.
- `lib/snippets/capture-learnings.md` — canonical "Capture Learnings"
  block. Used in 14 skills (cso, design-consultation, design-review,
  plan-ceo-review, plan-eng-review, qa, retro, ship, devex-review,
  office-hours, plan-design-review, plan-devex-review, qa-only,
  investigate). 8 other skills retained inlined variants per Day 0
  drift audit (4 short-form, 4 domain-customized).
- `lib/snippets/prior-learnings.md` — canonical "Prior Learnings"
  search block. Used in 14 skills (all skills that previously had it).
- `test/fixtures/render/` — 11 fixtures covering byte-identical
  fallback, single/multi include, missing/nested include rejection,
  fence-state tracking (codefenced and indented directives stay literal),
  no-frontmatter handling, idempotency, --check mode (drift detected /
  no drift), and arg parsing (5 invalid invocations).
- `test/test-render-skill.sh` — fixture-driven harness; 16 test cases
  pass on first run.

### Changed
- `./install` — `SKILL.md` no longer symlinked; rendered into a regular
  file via `vibe-render-skill`. `bin/` and per-skill sub-doc symlinks are
  unchanged. Renderer invoked via absolute repo path so a fresh install
  works before `$VIBE_BIN` exists.
- `./uninstall` — patched to remove regular-file `SKILL.md` and
  `.vibe-render.json` sidecar at canonical paths. Existing
  symlink-removal loop unchanged. User-placed regular files at other
  paths are still preserved.
- 28 skills migrated (14 each for capture-learnings and prior-learnings;
  13 skills got both). Total: 874 lines removed from sources;
  installed-output content unchanged for 40 of 46 skills (byte-identical
  P3 baseline). 6 skills harmonize +2 trailing blank lines as predicted
  by the Day 0 drift audit (purely whitespace, LLM-invisible).

### Architecture
- Render-at-install treats SKILL.md authoring as a build step rather
  than verbatim source. Skill authors can now keep shared logic in one
  place and reference it via include directives.
- `{SKILL_NAME}` token substitution is the v1's only renderer-side
  variable — narrowly scoped, not a general templating system.
- `.vibe-render.json` sidecar replaces an inline HTML-comment header
  (which would have leaked into LLM prompt content). Sidecars are
  LLM-invisible and tool-readable.
- Code-fence state tracking prevents directive expansion inside ```
  blocks, so skills can document the include syntax without triggering
  it.

### Verified
- `bash -n` syntax check on renderer + install + uninstall.
- 16 fixture tests pass (`bash test/test-render-skill.sh`).
- P3 baseline: 46 source skills install with the expected output diff
  pre-vs-post migration (0 unintended changes, 6 expected
  whitespace-only harmonizations).
- Round-trip: `./install` then `./uninstall` against fresh `$HOME`
  leaves zero residual files in `~/.claude/skills/<name>/`.

---

## 1.2.1 — 2026-05-03

`/ship` now auto-tags and auto-publishes a GitHub/GitLab Release. No more manual `gh release create` after every merge.

### Changed
- `skills/ship/SKILL.md` — three additions:
  - **Step 15.2** — annotated-tag the version-bump commit (`v$NEW_VERSION`). Idempotent: skips if already at HEAD, moves if at a different commit, creates if absent.
  - **Step 17** — `git push -u origin <branch> --follow-tags` so the new tag goes up with the branch (plus an explicit fallback push if the branch was already pushed).
  - **Step 19.5** — extract the CHANGELOG section for the new version and create (or update) a GitHub/GitLab Release pointing at the tag. Idempotent — re-running `/ship` updates the notes instead of erroring.
- Documents the merge-strategy tradeoff: tags placed on the feature branch survive merge-commits; squash-merges orphan the tag and need a manual re-tag against `main`.

### Notes
- This is the only `/ship` run since `/ship` was modified — the tag and release for v1.2.1 itself need to be created manually (or by re-running `/ship` once the merged change is on main, since Step 19.5 is idempotent).

---

## 1.2.0 — 2026-05-03

DX overhaul driven by `/plan-devex-review` + Codex outside-voice. Champion-tier TTHW target for an OSS contributor cloning vibestack from GitHub.

### Added
- `/tdd` — test-driven development with vertical-slice red-green-refactor loop. Tests verify behavior through public interfaces (so they survive refactors); anti-pattern callout for horizontal slicing; per-cycle checklist. Sub-docs: `deep-modules.md`, `interface-design.md`, `mocking.md`, `refactoring.md`, `tests.md`.
- `/improve-arch` — find deepening opportunities in an existing codebase: turn shallow modules into deep ones (small interface, deep implementation) for testability and AI-navigability. Precise glossary (module, interface, depth, seam, adapter, leverage, locality); deletion test; explore → present candidates → grilling loop. Optional `CONTEXT.md` and `docs/adr/` integration. Sub-docs: `DEEPENING.md`, `INTERFACE-DESIGN.md`, `LANGUAGE.md`.
- README — `Try /office-hours in 30 seconds` magical-moment section with rendered terminal output (Stripe-style inline receipt).
- README — `By workflow` navigation table mapping 6 use-cases to skill chains.
- README — `What ./install modifies on your machine` table for install-trust transparency.
- README — `Data written locally` disclosure section (no telemetry; documents `~/.vibestack/projects/`, `~/.vibestack/analytics/`, `~/.vibestack/hook.log`, `~/.vibestack/freeze-dir.txt`).
- `docs/external-tools.md` — honest disclosure that vibestack does not bundle the browse daemon or `vibe-model-benchmark`. Affected 5 SKILL.md NEEDS_SETUP blocks and 3 `docs/skills.md` descriptions rewritten to point here instead of the non-existent `./setup`.
- `bin/vibe-skill-track` — opt-in UserPromptSubmit hook that logs explicit `/skill-name` invocations to `~/.vibestack/analytics/skill-usage.jsonl`. Off by default; user wires it into `~/.claude/settings.json`. `VIBESTACK_TRACK=0` disables. Auto-invokes not captured (Claude Code does not expose a `SkillStart` event — limitation documented).
- `.github/ISSUE_TEMPLATE/bug.yml`, `.github/ISSUE_TEMPLATE/skill-proposal.yml`, `.github/pull_request_template.md` — community contribution scaffolding.

### Changed
- `install` — final-line output replaced ("Installed N skills → ~/.claude/skills. Try /office-hours first.") and the verbose 46-line skill list removed (was noise on every re-install).
- `uninstall` — now removes ALL skill symlinks (not just `SKILL.md`), removes `vibe-*` binary copies, prompts before deleting `~/.vibestack/` state, prints what stays. Added `--delete-state` flag for non-interactive runs.
- `skills/careful/bin/check-careful.sh`, `skills/freeze/bin/check-freeze.sh` — added opt-in `_vibestack_log` decision audit (controlled by `VIBESTACK_DEBUG=1`). Subshell-isolated so logging errors never propagate to hook decision flow. `flock`-guarded for concurrent writes; rotation at 1MB via atomic rename.

Skill count: 44 → 46.

---

## 1.1.0 — 2026-04-26

### Added
- `/benchmark-models` — compare AI model outputs side-by-side across OpenAI, Anthropic, Google, Mistral, Groq, Together, Ollama; optionally judge with a separate model; results saved to `~/.vibestack/benchmarks/`
- `/browse` — persistent headless Chromium browser with ~100ms per command; navigate, interact, screenshot, diff, assert element states, test uploads and dialogs, responsive layouts, local HTML rendering, CSS inspector, Puppeteer migration cheatsheet
- `/claude` — independent second opinion from a nested Claude instance; three modes: review (brutally honest diff review), challenge (adversarial failure-mode analysis), consult (read-only Q&A with session continuity)
- `/open-browser` — launch AI-controlled visible Chromium with real-time sidebar activity feed and anti-bot stealth
- `/pair-agent` — pair a remote AI agent (OpenClaw, Hermes, Codex, Cursor) with your browser session via same-machine or ngrok tunnel
- `/setup-browser-cookies` — import cookies from your real Chromium browser into the headless browse session via interactive picker or direct domain import
- `/setup-memory` — install and configure secondbrain persistent memory as a Claude Code MCP tool; supports PGLite local, Supabase existing URL, and Supabase auto-provision paths
- `/pr-summary` — read full diff across all PR commits, categorize changes, write accurate PR body preserving existing author notes
- `/reroll-buddy` — reset the Claude Code `/buddy` companion pet by removing the `companion` key from `~/.claude.json`; preserves all other config
- `/codex` — second-opinion AI reviewer via OpenAI Codex CLI; three modes: review (pass/fail gate on P1 findings), challenge (adversarial edge-case analysis), consult (session continuity)
- `/make-pdf` — generate professional PDFs from markdown, code, or HTML; cover page, TOC, watermarks, custom margins and page sizes, preview mode, per-project defaults
- `/setup-deploy` — detect deploy platform (Fly.io, Render, Vercel, Netlify, Heroku, GitHub Actions, custom), write config to `CLAUDE.md` for `/land-and-deploy`; idempotent
- `CLAUDE.md` — development guide for skill authoring, hook script conventions, and commit discipline
- `ETHOS.md` — five core principles guiding skill design
- `CONTRIBUTING.md` — step-by-step guide for adding and editing skills
- `docs/skills.md` — full skills reference with descriptions, details, and triggers for all skills
- `LICENSE` — MIT license

### Fixed
- `skills/freeze/bin/check-freeze.sh` — `_resolve_path` now resolves symlinks for the boundary itself, not just the incoming file path, so `/freeze` works correctly when the frozen directory is or contains a symlink (e.g. `/tmp` → `/private/tmp` on macOS); also eliminates `//foo` double-slash artifact in deny messages
- `skills/careful/bin/check-careful.sh` — safe exception sed regex uses POSIX `[[:space:]]` instead of `\s` (macOS BSD sed compatibility); anchored with `^` to prevent greedy match failure

### Removed
- `/commit`, `/commit-push`, `/pr-create` — git/PR flow consolidated into `/ship` and `/pr-summary`
- `/code-audit` — overlapped with `/review` and `/cso`
- `/validate` — out of scope; project-level lint/typecheck commands are owned by each repo
- `/docs-sync` — out of scope for vibestack
- `/context-init`, `/context-load` — duplicated by `/context-save` and `/context-restore`
- `/resolve-coderabbit` — review-tool-specific; out of scope

Skill count: 53 → 44.

---

## 1.0.0 — 2026-04-24

### Added
- 30 skills: planning (`/office-hours`, `/plan-ceo-review`, `/plan-eng-review`, `/plan-design-review`, `/plan-devex-review`, `/autoplan`, `/plan-tune`), code quality (`/review`, `/ship`, `/investigate`, `/cso`), QA (`/qa`, `/qa-only`, `/canary`, `/land-and-deploy`), design (`/design-consultation`, `/design-review`, `/design-html`, `/design-shotgun`), operations (`/retro`, `/learn`, `/document-release`, `/devex-review`, `/health`, `/benchmark`, `/landing-report`), session (`/context-save`, `/context-restore`), safety (`/careful`, `/freeze`, `/unfreeze`, `/guard`)
- `install` script — symlink-based install, no runtime dependencies beyond Bash
- `uninstall` script — clean removal of symlinks and empty directories
- Hook scripts for `/careful` (destructive command warnings) and `/freeze` (edit scope boundary) with full PreToolUse integration
- State management via `~/.vibestack/` flat files
