# Security & Trust

`./install` copies the skills into the skills directory of each runtime you pick
— `~/.claude/skills/`, `~/.cursor/skills/`, `~/.kiro/skills/`,
`~/.agents/skills/` (Codex CLI) and `${COPILOT_HOME:-~/.copilot}/skills/` — and
its helper binaries into `~/.vibestack/bin/`. This document explains what it
writes and what it leaves alone, so you can make an informed choice before
installing.

## Reporting a vulnerability

Open a private security advisory on the GitHub repository, or contact the
maintainer directly. Please do not file public issues for sensitive reports.

## Trust model

### The install one-liner

```bash
git clone https://github.com/timurgaleev/vibestack.git
cd vibestack
less install                     # review
./install --dry-run              # preview every change, writes nothing
./install                        # apply
```

`--dry-run` (`-n`) writes nothing — use it first on any machine you care about.

### What the install writes outside the skills directories

- `~/.vibestack/` — helper binaries under `bin/`, the installed version, and the
  state the skills keep (learnings, analytics, the `/freeze` boundary).
- `~/.claude/settings.json` — one key, `"skillOverrides": {"ship-local": "off"}`,
  so Claude Code's built-in `/ship` does not hide the pack's. It is written only
  when the key is absent, and `./uninstall` removes it only when the install
  wrote it and the value is still `"off"`. A project-scope install writes
  nothing here and prints the line to add instead.

Nothing else in your runtime configuration is touched: no `CLAUDE.md`, rules,
permissions or user-level hooks are deployed, and configuration files an earlier
version installed are left as they are.

### Skill-scoped hooks

`/careful`, `/freeze` and `/guard` register `PreToolUse` hooks in their own
frontmatter. Claude Code runs them while the skill is active. Codex CLI and
Copilot CLI ignore skill-scoped hooks, and this pack wires no user-level hooks
for them, so there those skills are instruction-only. A hook is a best-effort
stop that reads the command as text, not a sandbox.

## What is NOT in this repo

- No secrets, tokens, or API keys are committed. Token references are
  environment-variable lookups or documentation placeholders.
- Personal infrastructure references are kept out of the public skills.
