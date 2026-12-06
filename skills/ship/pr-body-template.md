# Ship PR/MR body template

Read by `/ship` Step 19 when it composes a new PR/MR body or rewrites an open one. Fill every section from this run's results; omit a section only where its own line says to.

```
## Summary
<Open with the problem in the user's words — what was broken or missing, one or two sentences. Then summarize ALL changes being shipped. Run `git log origin/<base>..HEAD --oneline` to enumerate
every commit. Exclude the VERSION/CHANGELOG metadata commit (that's this PR's bookkeeping,
not a substantive change). Group the remaining commits into logical sections (e.g.,
"**Performance**", "**Dead Code Removal**", "**Infrastructure**"). Every substantive commit
must appear in at least one section. If a commit's work isn't reflected in the summary,
you missed it.>

## Blast radius
<What else this touches beyond the changed files (callers, config, other users of the code) and the one fact that makes it safe, with its evidence rung: tested (name the test), read (file:line), or assumed (say so).>

## Test Coverage
<coverage diagram from Step 7, or "All new code paths have test coverage.">
<If Step 7 ran: "Tests: {before} → {after} (+{delta} new)" and "Test value: K added, E extended, R rejected by the value bar · coverage X% value-weighted (Y% including ★)">

## Pre-Landing Review
<findings from Steps 9-11, or "No issues found."; the Step 11.1 cycle count and any non-convergence line>

## Deferred findings
<Step 11.1's out-of-diff findings below CRITICAL, one line each; omit when none>

## Review notes
<Step 11.1's INFORMATIONAL nits; omit when none>

## Design Review
<If design review ran: "Design Review (lite): N findings — M auto-fixed, K skipped. AI Slop: clean/N issues.">
<If no frontend files changed: "No frontend files changed — design review skipped.">

## Eval Results
<If evals ran: suite names, pass/fail counts, cost output. If no prompt-related file changed: "No prompt-related files changed — evals skipped." If prompt files changed without a runnable eval suite: Step 6's named gap line, verbatim — never the "no prompt-related files" line.>

## Greptile Review
<If Greptile comments were found: bullet list with [FIXED] / [FALSE POSITIVE] / [ALREADY FIXED] tag + one-line summary per comment>
<Otherwise Step 10's line: "Review bot triage: none" or "Review bot triage: UNAVAILABLE (<reason>)">
<If no PR existed during Step 10: omit this section entirely>

## Scope Drift
<If scope drift ran: "Scope Check: CLEAN" or list of drift/creep findings>
<If no scope drift: omit this section>

## Plan Completion
<If a plan was bound: completion checklist summary from Step 8, with the line "Plan: <path>">
<If no plan was bound: Step 8's not-run line, verbatim>
<If plan items deferred: list deferred items>

## Linked Spec
<The newest `${VIBESTACK_HOME:-$HOME/.vibestack}/projects/<SLUG>/specs/*.md` archive (SLUG from
`vibe-slug`) whose frontmatter has `spec_branch: <current branch>`. No such archive, or no
`spec_issue_number:` in it → omit this section. Plan Completion (Step 8) fully complete →
`Closes #<N>` and "This PR delivers the spec at <archive path>. Spec filed: <spec_filed_at>."
Any NOT DONE or deferred item → "Linked to #<N> (partial delivery — not auto-closing).
Deferred items: <list>. Close #<N> manually after the follow-up lands." A partial PR never
closes the issue.>

## Verification Results
<If verification ran: summary from Step 8.1 (N PASS, M FAIL, K SKIPPED)>
<If skipped: reason (no plan, no server, no verification section)>
<If not applicable: omit this section>

## TODOS
<If items marked complete: bullet list of completed items with version>
<If no items completed: "No TODO items completed in this PR.">
<If TODOS.md created or reorganized: note that>
<If TODOS.md doesn't exist and user skipped: omit this section>

## Documentation
<Embed the `documentation_section` string returned by Step 14.5's subagent here, verbatim,
followed by its `decisions` and any blockers the user chose to continue past, one bullet each.>
<If Step 14.5 got no valid result, omit this section entirely.>

## Test plan
- [x] <lane label>: `<exact test command>` — exit 0 (tests_ran=N, or "count unavailable")
<One line per Step 5 lane, as it ran. A lane that did not exit 0, or ran 0 tests, is never ticked.
If Step 5 recorded the no-test-suite gap (option B), write
"- [ ] No test suite: <scope>" instead of a pass.>

<If SHIP_ATTRIBUTION is `on` (Step 15): the PR footer line your host's own
instructions prescribe. Otherwise nothing — no footer line at all.>
```
