# vibestack

<p align="center">
  <img src="./docs/assets/hero.webp" alt="One ./install gives an assistant two things. On the left, commands you type — /office-hours, /review, /ship. On the right, standing behaviour that is always on — it plans first, reviews its work, and writes in your voice." width="100%">
</p>

<p align="center">
  <b>Your assistant already writes code. This teaches it how a senior engineer works.</b>
</p>

---

## What is vibestack?

Sixty-three commands for AI coding assistants, each one a file your agent reads and
exposes by name. You type `/review` instead of "check my code," and a written
process runs: read the diff, look for the things that actually break, report with
evidence. Same for planning, debugging, security, shipping.

Works in Claude Code, Cursor, Kiro, Codex CLI and GitHub Copilot CLI from one
source. MIT, no
telemetry, no account, no cloud service of its own. Some commands do reach out
by design — `/codex` sends your diff to a second model, `/telegram`
sends messages as you, `/pair-agent` opens a tunnel — and each says so before it
runs.

| What you get | Why it matters |
|---|---|
| A command per job, not a prompt per job | The process is written down once and runs the same way every time |
| A second pass before you ship | `/review` runs an adversarial pass in a fresh context, and a genuine second model when the Codex CLI is installed — it says which one it got |
| One source, five runtimes | Switch tools and keep the same commands — nothing is vendor-shaped |
| Plain bash, no daemon | `git pull && ./install` is the whole update story |
| Your machine by default | State lives in `~/.vibestack/`. Nothing phones home; the commands that call another model say so first |

---

## Install

Needs bash 4+ and python3 — [the full list](#requirements) says what happens
when one is missing. Clone anywhere
**outside** an agent's skills folder; a checkout inside one gets indexed twice
and every command shows up doubled.

```bash
git clone https://github.com/timurgaleev/vibestack ~/vibestack
~/vibestack/install
```

---

## What to type first

Three commands carry most of the value. Run them in this order on real work:

```
/office-hours        shape a vague idea into a design doc you can act on
/review              before you merge: correctness, security, tests
/ship                tests, review, version bump, CHANGELOG, PR
```

`/office-hours` opens by asking what you are actually trying to do:

```
Before we dig in — what's your goal with this?

  Building a startup (or thinking about it)
  Hackathon / demo — time-boxed, need to impress
  Open source / research — building for a community
  Learning — teaching yourself to code, leveling up
```

Pick a mode and it asks the questions that mode needs, then writes the doc you
can hand to `/plan-eng-review`.

In Codex CLI the same commands are `$office-hours`, `$review`, `$ship` — `/` is
reserved there for Codex's own commands. Copilot CLI uses `/name` like Claude Code,
reading the commands from `${COPILOT_HOME:-~/.copilot}/skills` (or `.github/skills`
in a project-scope install). A Codex-only install already shows up in Copilot
too, because Copilot also reads `~/.agents/skills`.

---

## Commands

🔥 daily · ⭐ reach for it often · · situational

| Command | What it does | |
|---|---|:-:|
| `/office-hours` | Turn an idea into a design doc, via the questions that fit your goal | 🔥 |
| `/review` | Pre-merge review: correctness, security, tests, scope drift | 🔥 |
| `/ship` | Merge base, test, review, bump, CHANGELOG, open the PR | 🔥 |
| `/investigate` | Systematic debugging — no fix without a confirmed root cause | 🔥 |
| `/plan-eng-review` | Pressure-test a plan: architecture, data flow, edge cases, risk | ⭐ |
| `/address-pr-review` | Work a PR's open threads and failing checks to a close | ⭐ |
| `/cso` | Security audit: OWASP Top 10, threat model, live cloud posture | ⭐ |
| `/spec` | Turn rough intent into an executable spec, then file it as an issue | ⭐ |
| `/qa` | Drive a running web app, find bugs, fix them, verify | ⭐ |
| `/learn` | Record what this session taught, so the next one starts ahead | ⭐ |
| `/health` | Code-quality dashboard; `--fix` drives the checks to green without touching a test | |
| `/unslop` | Find the AI tells in prose and rewrite it in the author's voice | |
| `/aws-cost` | Read-only bill review: month-over-month deltas, waste, commitments | |
| `/iac-review` | Read-only Terraform plan or `cdk diff` review: destroys, state safety, pins, EKS | |
| `/ai-cost-guard` | Cap runaway model spend — in code and at the provider | |
| `/bedrock-guardrails` | Audit Bedrock region pinning, IAM scope, guardrails, logging | |
| `/kb-review` | RAG and Knowledge Base review: chunking, tenant filters, recall@5 | |
| `/connect-review` | Review an Amazon Connect IVR: flows, Lex, latency, cost per contact | |
| `/agent-eval` | Build and run an eval harness for an agent or prompt, with a gate | |
| `/digital-twin` | Integration-test APIs, webhooks and AWS calls against contract-checked local fakes, no live keys | |
| `/mcp-review` | Audit an MCP server: tools, auth, validation, injection surface | |
| `/telegram` | Read, transcribe and send Telegram messages as your own account | |
| `/careful` `/freeze` `/guard` | Refuse destructive commands and edits outside a boundary | |
| `/vibe-gc` | Audit skills, hooks, permissions and caches across runtimes; soft-delete with undo | |

The other 37 cover design, docs, retros, context handoff, browser QA and
release. **[Every command, with what it does: `docs/skills.md`](docs/skills.md)**

<p align="center">
  <img src="./docs/assets/skill-map.svg" alt="The commands in six families: shape and plan, build and debug, review, AWS and AI, ship, and guard and drive." width="100%">
</p>

---

## Requirements

| | Needed for | If it is missing |
|---|---|---|
| One of Claude Code, Cursor, Kiro, Codex CLI, Copilot CLI | Anything at all | Undetected runtimes are skipped, not failed |
| bash 4+ | The installer's own arrays | It refuses and tells you `brew install bash` — the commands themselves run on 3.2 |
| python3 | Turning off Claude Code's built-in `/ship` in `~/.claude/settings.json`, so the pack's `/ship` loads | The setting is skipped with a note; the rest installs |
| `gh` | The 23 commands that touch pull requests or issues | Those commands say so and stop |

---

## More

```bash
./install --target=all             # Claude Code + Cursor + Kiro + Codex + Copilot, non-interactive
./install --scope=project --project-root=.   # pin the commands into this repo, for a team
./install --dry-run                # preview everything, write nothing
git pull && ./install              # update
./uninstall --target=all           # remove the commands from every runtime
vibestack doctor                   # what is installed, where, and whether it is current
```

Upgrading from a version that installed agent configuration (`--with-config`):
those files stay where they are and are no longer updated or removed by the
pack. Each file it wrote is listed in `~/.local/state/vibekit/manifest_<target>`;
delete them by hand if you no longer want them. If `/freeze` was on, remove
`~/.vibestack/freeze-dir.txt` too, or a leftover freeze hook keeps blocking edits.

- [`docs/skills.md`](docs/skills.md) — every command, in detail
- [`ETHOS.md`](ETHOS.md) — the six principles behind the design
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — add your own command in minutes
- [`docs/agent-skills-compatibility-audit.md`](docs/agent-skills-compatibility-audit.md) — what each runtime actually supports
- [`docs/internals.md`](docs/internals.md) — binaries, snippets, state paths, test suites
- [`docs/external-tools.md`](docs/external-tools.md) — tools expected but not bundled
- [`docs/aws-reviews-first-run.md`](docs/aws-reviews-first-run.md) · [`docs/llm-checks-first-run.md`](docs/llm-checks-first-run.md) — first run of the AWS and LLM reviews
- [`SECURITY.md`](SECURITY.md) · [`CHANGELOG.md`](CHANGELOG.md) · [`LICENSE`](LICENSE) (MIT)

> **Caveat worth knowing.** `/careful`, `/freeze` and `/guard` enforce hard blocks in
> Claude Code. In Cursor and Kiro they degrade to a soft nudge the model can talk
> itself past. On Codex CLI and Copilot CLI they are instruction-only: neither runs
> a skill's own hooks, and this pack wires no user-level hooks for them. Treat them as a seatbelt outside Claude Code, not a lock — the
> compatibility audit has the per-runtime detail.

<p align="center">
  <a href="https://github.com/timurgaleev/vibestack/releases"><img src="https://img.shields.io/github/v/release/timurgaleev/vibestack?style=flat-square&color=000" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-000?style=flat-square" alt="MIT"></a>
  <a href="https://agentskills.io/specification"><img src="https://img.shields.io/badge/agent--skills-spec-000?style=flat-square" alt="Agent Skills standard"></a>
  <a href="https://github.com/timurgaleev/vibestack/stargazers"><img src="https://img.shields.io/github/stars/timurgaleev/vibestack?style=flat-square&color=000" alt="Stars"></a>
</p>
