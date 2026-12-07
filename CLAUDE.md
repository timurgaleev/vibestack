# CLAUDE.md — vibestack Development Guide

This file guides development of vibestack itself. Read it before editing skills or tooling.

## Skill structure

Every skill is a directory in `skills/` with a `SKILL.md` and an optional `bin/` directory:

```
skills/my-skill/
├── SKILL.md        # required — frontmatter + instruction body
└── bin/            # optional — hook scripts
    └── check-*.sh
```

### SKILL.md frontmatter

```yaml
---
name: my-skill               # slash command name — no spaces, matches directory name
description: |               # one sentence; drives auto-invoke matching
  The situation or trigger it is for, plus what it yields.
allowed-tools:               # list only what the skill actually uses
  - Bash
  - Read
  - Edit
  - Write
  - Grep
  - Glob
triggers:                    # phrases that auto-invoke the skill
  - phrase that triggers it
hooks:                       # optional: PreToolUse interceptors
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: "bash ${CLAUDE_SKILL_DIR}/bin/check.sh"
          statusMessage: "Checking..."
---
```

### Body style

- Write in natural language, not bash. The model follows prose instructions.
- Use `##` sections for phases or major steps.
- Embed an output template so Claude knows exactly how to format results.
- Keep it tight — remove anything the model doesn't need to act on.
- End each phase on a completion line the model can check (a file exists, a
  command exits 0, a printed `NAME:` line), not on "when done".
- State the behavior you want. Pair every hard prohibition with the positive
  target it protects, so the model knows what to do instead.
- Delete any sentence that would not change the model's behavior compared with
  its default.

### Editing a skill

- Fix it below the skill first. A wrong result from a `bin/` helper, a vague
  `--help` or an unclear error message is fixed there, not papered over with
  prose.
- A new rule earns its place with evidence: the session or test where its
  absence went wrong.
- Edit the step that is wrong; do not append a correction after it.
- Write one rule, not the story of how it was found.
- Any step that writes, sends data off the machine or spends money carries two
  or three inline safety lines at that step.
- For a skill over 120 KB rendered, measure before and after
  (`bin/vibe-render-skill <src> /dev/stdout | wc -c`) and record
  `Skill-Size: <before>→<after> bytes` in the PR body.

## Skill authoring conventions CI enforces

Each rule has a suite that fails the build; the suite holds the detail.

- **Every bash block runs in a fresh shell.** A block restates what it needs —
  re-derive it, or use a `'<NAME>'` placeholder the model fills from an earlier
  block's printed `NAME:` line. `lib/snippets/browse-detect.md` is the canonical
  example. (`test/test-fresh-shell-vars.sh`)
- **Untrusted text reaches a command only through a file.** Plans, diffs, user
  instructions, reviewer comments and page content are written with the Write
  tool; shell source carries the path, never the text — no heredoc slots,
  `--body-file`/stdin instead of `--body "<...>"`. (`test/test-untrusted-shell-text.sh`)
- **Every synchronous subagent dispatch states `run_in_background: false`.**
  Include `lib/snippets/foreground-dispatch.md`. (`test/test-dispatch-flags.sh`)
- **Gates fail closed.** A timeout, parse error, empty result or unverifiable tree
  is "unavailable", never a pass. (`test/test-codex-verdict.sh`,
  `test/test-review-tree-binding.sh`, `test/test-land-deploy-gates.sh`)
- **Tests meet the value bar.** A test earns its place with the four questions,
  and a regression test is proven red before the fix. Include
  `lib/snippets/test-value-bar.md` in any skill that writes or proposes tests.
  (`test/test-test-value-bar.sh`)
- **A discipline-rule edit runs its compliance spec before and after.** When a skill
  edit changes a rule with a spec in `test/evals/compliance/specs/`, run
  `bun run test:compliance --spec <id> --max-usd 1` on both sides of the edit; it spends
  tokens, so CI only validates the specs. (`test/test-compliance-runner.sh`)
- **Descriptions are a context budget.** Every session lists them; keep them
  short and run `bin/vibe-context-budget`. (`test/test-context-budget.sh`; CI reports it)
- **Brand audit.** `bin/vibe-brand-audit` on files, commits and PR text.
  (`test/test-brand-audit.sh`, CI)
- **Source lint.** Balanced fences, no nested includes — `bin/vibe-lint-sources`.
  (`test/test-source-lint.sh`)
- **No bare positionals in skill text.** The host replaces `$N` with the Nth
  invocation argument before the model reads a skill. Write `${N}` in shell,
  `$(N)` in awk, and money as `USD 310`. (`test/test-positional-literals.sh`)
- **Inline Python runs isolated.** Every `python3 -c` / `python3 -` in `bin/`,
  `lib/*.sh` and `skills/*/bin/` carries `-I`, so a `json.py` in the user's
  working directory is never imported, and values reach Python through argv,
  never spliced into its source. (`test/test-python-isolation.sh`)
- **Every suite is in the CI matrix.** A new `test/test-*.sh` is added to
  `.github/workflows/tests.yml` in the same change. (`test/test-ci-matrix.sh`)

## Health Stack

What `/health` runs on this repo. `bun run test` is the same runner, and the shell
line has the same scope and exclusions as the CI shellcheck job.

- lint: actionlint
- test: bash scripts/run-tests.sh
- shell: shellcheck -S warning lib/*.sh scripts/*.sh $(ls skills/*/bin/*.sh | grep -v -e careful/bin/check-careful.sh -e freeze/bin/check-freeze.sh) $(grep -lE '^#!.*(bash|/sh)' bin/*) && shellcheck -S warning -e SC2088,SC2034 install uninstall

## Hook scripts

Hook scripts live in `skills/<name>/bin/`. Rules:

- Read JSON from stdin (the tool call payload from Claude Code)
- Return `{}` to allow the tool call through silently
- To pause or block, return the decision **nested under `hookSpecificOutput`**:
  ```json
  {"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"..."}}
  ```
  `permissionDecision` is `"ask"` or `"deny"`; the human-readable text goes in
  `permissionDecisionReason`. **Claude Code ignores a top-level
  `permissionDecision`** — a hook that emits one runs, matches, prints, and
  changes nothing. The failure is silent, so it survives casual testing.
- Never hand-build that JSON with `printf`/`sed` interpolation. A path or
  message containing a quote or newline produces malformed JSON, and the whole
  decision is discarded. Source `skills/careful/bin/hook-extract.sh` and call
  `vibe_hook_decision <ask|deny> "<reason>"`.
- Parse the payload with `vibe_hook_extract_field "$INPUT" <field>` from the same
  file, never with `grep -o '"field"..."[^"]*"'` — that pattern truncates at
  the first escaped quote, so `git commit -m "wip" && rm -rf /` reaches the
  checks as `git commit -m \`.
- Decide the polarity for an unreadable payload deliberately, and say which you
  chose in a comment. Ask-tier hooks (`/careful`) ask; deny-tier boundary hooks
  (`/freeze`) deny. A boundary that fails open is not a boundary.
- Use `#!/usr/bin/env bash` with `set -euo pipefail`
- Use POSIX ERE patterns — `[[:space:]]` not `\s`, `(^|[^[:alnum:]_])x` not `\bx\b`
  (BSD grep and sed on macOS do not support the GNU escapes)
- Use `^` anchors in sed, not `.*pattern` greedy matches
- Be executable (`chmod +x`)

`${CLAUDE_SKILL_DIR}` points to the installed skill directory at runtime. Reference sibling skills:
```bash
bash "${CLAUDE_SKILL_DIR}/../other-skill/bin/script.sh"
```

### Testing hook scripts directly

```bash
# Safe exception — should return {}
echo '{"tool_input":{"command":"rm -rf node_modules"}}' \
  | bash skills/careful/bin/check-careful.sh

# Dangerous path — should return an "ask" decision under hookSpecificOutput
echo '{"tool_input":{"command":"rm -rf /var/important"}}' \
  | bash skills/careful/bin/check-careful.sh

# Catastrophic path — should return a "deny" decision
echo '{"tool_input":{"command":"rm -rf /"}}' \
  | bash skills/careful/bin/check-careful.sh

# Quoted argument ahead of a destructive tail — must NOT return {}
echo '{"tool_input":{"command":"git commit -m \"wip\" && rm -rf /"}}' \
  | bash skills/careful/bin/check-careful.sh

# A commit message is prose, not a command — should return {}
echo '{"tool_input":{"command":"git commit -m \"drop table on rollback\""}}' \
  | bash skills/careful/bin/check-careful.sh

# git's global options before the subcommand — should return an "ask" decision
echo '{"tool_input":{"command":"git -C repo reset --hard"}}' \
  | bash skills/careful/bin/check-careful.sh

# Unparseable payload — careful asks, freeze denies; neither returns {}
echo 'not json' | bash skills/careful/bin/check-careful.sh

# Freeze check with no state file — should return {}
echo '{"tool_input":{"file_path":"/tmp/test.txt"}}' \
  | bash skills/freeze/bin/check-freeze.sh
```

## Session state

Persistent state lives in `~/.vibestack/` (or `$VIBESTACK_HOME`):

```
~/.vibestack/
└── freeze-dir.txt    # written by /freeze, read by check-freeze.sh
```

Naming: descriptive flat files with a `.txt` extension. Always guard reads with `[ -f "$file" ]`. Provide a paired "off" skill to clean up.

## Using shared snippets

Skills can pull in shared markdown sections via include directives.
Put the canonical content in `lib/snippets/<name>.md`, then reference
it from any skill source file:

```
{{include lib/snippets/<name>.md}}
```

Rules for the include directive:

- The directive line must match the regex
  `^\{\{include lib/snippets/[A-Za-z0-9_-]+\.md\}\}$` exactly — no
  leading/trailing whitespace, no comment characters.
- Indented or fenced occurrences are treated as content (so you can
  document the directive inside a ```` ``` ```` code block without
  triggering it).
- Snippets must NOT contain other include directives — v1 supports
  one level only. The renderer detects nested includes and exits 2.
- One token substitution: `{SKILL_NAME}` in snippet content is
  replaced with the source skill's directory basename at render
  time. Use it when a snippet's content needs to embed the skill's
  own name (e.g., the JSON `"skill"` field in a logging command).

When `./install` runs, `bin/vibe-render-skill` expands directives
and writes the rendered file to `~/.claude/skills/<name>/SKILL.md`
as a regular file. A sidecar `.vibe-render.json` is also written
when expansion happened, listing the source path and included parts.

To check whether installed output has drifted from sources:

```bash
bin/vibe-render-skill --check skills/<name>/SKILL.md ~/.claude/skills/<name>/SKILL.md
# exit 0 = no drift; exit 1 = drift; the diff is printed to stderr.
```

## The configuration payload

`config/` holds what the pack deploys into the runtimes themselves, as opposed
to `skills/`, which holds what they load as slash commands:

```
config/claude/   CLAUDE.md, rules/, agents/, settings.json, statusline.py -> ~/.claude
config/cursor/   settings.json, cli-config.json, hooks.json, rules/*.mdc   -> ~/.cursor
config/kiro/     agents/default.json                                       -> ~/.kiro
config/codex/    AGENTS.md, config.toml, hooks.json, rules/default.rules   -> ~/.codex
config/copilot/  copilot-instructions.md, agents/*.agent.md,
                 hooks/vibestack.json, settings.json            -> ${COPILOT_HOME:-~/.copilot}
```

`lib/config-install.sh` deploys it and `lib/config-sync.sh` holds the merge
helpers. Both are libraries: `./install` sources them and calls
`config_phase_run()`, and neither writes anything at source time.

Three rules govern edits here:

- **`config/codex/AGENTS.md` is generated**, from `config/claude/CLAUDE.md` plus
  `config/claude/rules/` by `scripts/gen-codex-agents.py`. Edit the sources.
- **`config/copilot/copilot-instructions.md` and `config/copilot/agents/*.agent.md`
  are generated** — the first by `scripts/gen-codex-agents.py --target copilot`,
  the second from `config/claude/agents/*.md` by `scripts/gen-copilot-agents.py`.
  Edit the sources. Nothing ever writes `~/.copilot/config.json`: that is
  Copilot's own internal state.
- **The marker strings and the manifest directory are frozen.** They name state
  already written to installed machines (`~/.claude/CLAUDE.md` carries the end
  marker; `~/.local/state/vibekit/` holds the per-target manifests). Renaming
  either orphans that state and duplicates managed blocks on the next sync.
- **The manifest is the ownership record for whole files.** A file the install
  recorded may be pruned or uninstalled; anything else on disk belongs to the
  user.
- **The pre/post snapshots are the ownership record for merged keys.** A merged
  file is co-owned, so the install writes `premerge_<target>_<file>` (once, the
  state before the pack first arrived) and `postmerge_<target>_<file>` (every
  sync, what it left). A key still holding the post value, and differing from
  the pre value, is ours alone — `uninstall --with-config` restores the pre
  value or drops the key. Nothing in that comparison knows how any individual
  merge works, which is why one mechanism covers the repo-authoritative merges
  and the fill-missing ones alike. Codex's `config.toml` is excluded: its merge
  is line-based, not document-level.
- **Never rewrite the pre snapshot.** A later sync's "before" already contains
  our own keys, so overwriting it teaches uninstall that none of them are ours.
  `test-config-uninstall-keys.sh` covers exactly this.

`bash test/test-config-phase.sh` runs real installs into isolated HOMEs and is
the suite to run after touching any of this;
`bash test/test-config-uninstall-keys.sh` covers the round trip back out.

## Install and update

```bash
./install                          # interactive: asks per-target (claude, cursor, kiro, codex, copilot)
./install --with-config            # skills + the configuration payload
./install --only=config            # the configuration payload alone
./install --no-config              # skills only (the default)
./install --target=all             # all five, non-interactive
./install --target=claude          # claude only
./install --target=cursor,kiro     # cursor + kiro
./install --target=codex           # Codex CLI only
./install --target=copilot         # Copilot CLI only
./install --scope=project --project-root=<dir> --target=claude
                                   # project-local: pins the pack into <dir>/.claude/skills
./install --yes                    # all five, skip prompts (CI-friendly)
./install --dry-run --target=all   # preview, no writes

./uninstall                        # claude only (default for v1.3.x compat)
./uninstall --with-config          # also remove the deployed configuration
./uninstall --target=all           # remove from all five
./uninstall --target=cursor        # cursor only
```

vibestack supports five agent runtimes via the [Agent Skills open
standard](https://agentskills.io/specification): Claude Code
(`~/.claude/skills/`), Cursor (`~/.cursor/skills/`), Kiro
(`~/.kiro/skills/`), Codex CLI (`~/.agents/skills/`), and GitHub Copilot CLI
(`${COPILOT_HOME:-~/.copilot}/skills/`; `.github/skills` at project scope). The same rendered
`SKILL.md` is written to each target's directory — no format translation.
`bin/` and sub-doc symlinks are installed per target so the "edit source,
immediately reflected" workflow works in any chosen target.

**A target name is not a directory name.** Codex reads user skills from
`~/.agents/skills` and repo skills from `.agents/skills`, while its config lives
in `~/.codex` — so `install` keeps three maps: `TARGET_CONFIG_DIR` (detection
only), `TARGET_ROOT` (user scope) and `TARGET_PROJECT_REL` (project scope).
`TARGET_LEGACY_ROOT` names superseded roots; `prune_legacy_root` removes **our
own skill names** from them (never the root — Codex's bundled `.system/` lives
there). Adding a runtime is one row per map. The `agents/openai.yaml` manifest
registers the pack with Codex. Copilot honors `COPILOT_HOME` in every map, and
its project root is `.github/skills` — its highest-priority project location.
Copilot also reads `~/.agents/skills`, so a codex-only install is already
visible there (skills only, no hooks or instructions); when both targets are
installed, Copilot's own root wins by name and each skill lists once.

**Withdrawing a skill needs the install manifest.** `prune_removed_skills`
writes `.vibestack-manifest` — the names `vibestack_owned_names` emitted, one per
line — into each target root, and on the next run removes any name that file
claims which the pack no longer ships. Without it a withdrawn skill is
indistinguishable from a skill another tool installed, so `adopt_foreign_entries`
carries it back into the live root and it lives on forever. Remove a name only
when the manifest claims it *and* `$root/$name/SKILL.md` still exists; `uninstall`
deletes the manifest with the skills. Deleting `skills/<name>/` is therefore the
whole of a removal — the pruning follows from the name leaving
`vibestack_owned_names`.

Invocation differs per runtime. Claude Code, Cursor, Kiro and Copilot CLI expose
skills as `/name`. **Codex does not** — `/` there is reserved for its own commands, so `/office-hours`
completes to nothing. A Codex skill is referenced as `$name` inside an ordinary message
(`Use $office-hours to shape this idea`), or triggered implicitly from its `description`,
which its bundled `skill-creator` calls "the primary triggering mechanism". Verified
against codex-cli 0.147.0: `Use $office-hours` loads the skill body; there is no
`/skills` picker in that build.

Update flow: `git pull && ./install`. The install is idempotent — re-runs
produce identical bytes. No restart needed if your agent supports
hot-reload; otherwise start a new session.

## Multi-target output

When adding a new skill, remember it'll install into Claude Code, Cursor,
Kiro, Codex CLI and Copilot CLI by default. Three implications:

1. **Write skill bodies in tool-name terms that modern LLMs understand.**
   Claude Code tools like `AskUserQuestion`, `Agent`, `Read`, `Edit` are
   recognized by Cursor/Kiro's hosted LLMs and mapped to native equivalents.
   Don't worry about per-target tool-name translation in v1.

2. **Hook-bearing skills (`hooks:` frontmatter) get a tier disclosure.**
   Claude Code intercepts via `PreToolUse`. Cursor/Kiro behavior is
   verified manually per `docs/hook-verification.md`. Copilot hooks are
   user-level, not skill-scoped: `config/copilot/hooks/vibestack.json` wires
   `check-careful.sh` and `check-freeze.sh` for every session, installed only
   with the configuration payload — so under Copilot `/careful` is always on.
   The install prints a one-line warning when hook-bearing skills land in
   non-Claude targets.

3. **Run `bash test/test-install-integration.sh` after touching install/
   uninstall.** Covers regression (claude byte-identical), multi-target
   install, idempotency, dry-run, hook warnings, uninstall round-trip, and the
   withdrawn-skill prune — that a re-install removes a skill the manifest claims
   and the pack dropped, leaves an unrelated directory alone, and takes the
   manifest with it on uninstall.

## Naming and attribution

Everything this repo publishes goes out under its own name. Describe what the
code does and why — never where a behavior came from.

This applies to **commit messages, PR titles and bodies, and release notes** as
much as to the files themselves. A commit message is as public as the code, and
once merged it cannot be corrected without rewriting published history.

```bash
bin/vibe-brand-audit                      # tracked files
bin/vibe-brand-audit --commits main..HEAD # + this branch's commit messages
bin/vibe-brand-audit --text /tmp/pr.md    # + a PR body or release notes
```

CI runs all three on every PR. `bin/vibe-brand-audit --help` lists what it
looks for. Two deliberate carve-outs:

- Bare `upstream` is fine — it is git vocabulary ("the branch's upstream",
  "something upstream broke"). Only phrasings that assert another project is
  the source are rejected.
- Vendored third-party files (`extension/lib/`, `lib/diagram-render/dist/`) are
  skipped. Their headers carry licence text and author credit that must stay;
  crediting a dependency's authors is a different thing entirely.

## Commit discipline

- One logical change per commit
- Imperative mood: `fix:`, `feat:`, `docs:`, `chore:`
- Good: `fix: safe exception sed — replace \s with [[:space:]] for macOS BSD sed`
- Bad: `update check-careful.sh`

## Shipping (this repo)

When work in this repo is complete and verified (tests green, no drift, brand
audit clean), **proceed straight to `/ship` — do not pause to ask for commit or
PR permission.** This is a standing, repo-scoped authorization that overrides
the global "never commit/push without explicit permission" rule for vibestack
only. `/ship` branches off main, runs tests, reviews the diff, bumps `VERSION`,
updates `CHANGELOG.md`, commits, pushes, and opens the PR. If `VERSION` /
`CHANGELOG` were already bumped by hand for the change, reconcile rather than
double-bump.

## Adding a skill checklist

- [ ] `skills/<name>/SKILL.md` exists with valid frontmatter
- [ ] `name:` matches the directory name exactly
- [ ] `description:` is one sentence naming the situation or trigger plus a short
      noun phrase for what it yields — never an ordered step list
- [ ] `allowed-tools:` lists only what the skill uses
- [ ] If hooks: `bin/` scripts exist, are executable, use POSIX-safe patterns
- [ ] Hook scripts tested manually with `echo '{...}' | bash skills/.../check-*.sh`
- [ ] If using shared snippets: directive matches the grammar above; no nested includes
- [ ] New session confirms slash command works
- [ ] README skills table updated
- [ ] `docs/skills.md` entry added (the full per-skill reference)
- [ ] `skills/vibe/SKILL.md` router updated so the skill is reachable by name
- [ ] Routing row added in `config/claude/rules/skills.md` and the command count
      in `docs/assets/skill-map.svg` updated
- [ ] `./install` runs without errors
- [ ] `bash test/test-source-lint.sh`, `bash test/test-fresh-shell-vars.sh`,
      `bash test/test-untrusted-shell-text.sh`, `bash test/test-dispatch-flags.sh`
      and `bash test/test-positional-literals.sh` pass after any skill text change
- [ ] `bash test/test-render-skill.sh` passes if the renderer or any snippet was touched
- [ ] `bash test/test-install-integration.sh` passes if install/uninstall was touched
- [ ] `docs/agent-skills-compatibility-audit.md` updated if the new skill uses
      `${CLAUDE_SKILL_DIR}`, declares `hooks:`, or otherwise has Claude-Code-
      specific runtime dependencies (so the per-skill compatibility row is
      accurate for Cursor/Kiro users)
