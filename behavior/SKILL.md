---
name: behavior
description: "Report whether a change alters observable behavior and whether each change is a regression or intentional, and back the report with a final before/after regression pass."
---

Every change gets a behavior report: what does the system do differently now compared to before? The goal is zero functional regressions unless the change was explicitly intended. Silent behavior changes are how bugs ship disguised as refactors.

After each edit, the report says whether that edit changes observable behavior. Once all changes are complete, run the final regression pass below during the final diff review; it backs the final report with before/after evidence and catches unintended regressions the per-edit checks miss.

## What counts as a behavior change

- Anything an observer could notice: output, error cases, timing, ordering, defaults, edge-case handling, API responses, UI state, performance characteristics.
- "Refactors" that change nothing observable report as such explicitly; don't assume no regression just because the intent was pure.

## Final regression pass

Run this once all changes are done, during the final diff review before the commit is proposed and before the completion report. If any edit lands afterward, the pass is stale and runs again.

- **Analyze the complete diff first.** Trace every changed path, its callers, public contracts, error paths, and observable outputs (stdout, stderr, exit codes, generated files, API responses, UI state, ordering, timing characteristics). That list is the blast radius: the behavior the diff can affect. Unrelated behavior is out of scope.
- **Exercise what the analysis identifies as affected.** For each runnable behavior in the blast radius, exercise representative inputs, boundary values, and error paths against the pre-change and post-change code. Compare stdout, stderr, exit codes, generated artifacts, serialized data, API responses, and UI state (`cmp`, `diff`, checksums, golden tests). Run the project's test suite and one-command verification gate on the final state when the diff can affect what they cover; a documentation-only edit that cannot affect the build or tests needs only the checks that apply to it, not the suite (see `correctness`). Derive the cases from the diff's changed paths and boundaries, not from the whole input space; scale their number to the diff's risk and size. Measure timing and resource characteristics where the diff can affect them.
- **Capture the before side from the base.** The base is the state before the task's changes: the merge-base with the branch's target (or the commit the task started from) when the work has commits, or `HEAD` when the changes are only uncommitted. With both, use the merge-base and include the working tree in the after side. Use a temporary `git worktree` or a copy at the base commit; never stash, reset, or check out over the working tree.
- **Classify every difference.** A difference that matches the task's intent is the intended change; name it and why. Anything else is a regression, even if it looks harmless or improves things: mark it ❌ and fix it before closing, or get the user's explicit decision to accept it.
- **Do not trust green tests alone.** Tests prove only what they cover. If the diff changes behavior they do not exercise, exercise it directly; if coverage is missing for a path the diff can break, add a test that pins the behavior with `writing-tests`.
- **Be honest about what could not run.** If before/after execution is impossible or impractical for a path (docs-only change, the base cannot build, missing credentials or environment), say what was not exercised and why, and trace that path instead. Never claim a pass that did not run.
- **Clean up** temporary worktrees and copies after the pass.

For a refactor, the expected result is byte-identical behavior; `refactor`'s behavior-identity check is the stricter, per-edit form of this pass.

## The report format

For each behavior change found:

- ✅ **Intentional change**: describe what changed and why it's expected (it was the point of the task).
- ❌ **Regression**: describe what changed, who could notice, and the impact. These need fixing or an explicit decision to accept.

Every report leads with these markers as visual anchors: one glance shows the verdict before any detail gets read. The ✅ and ❌ markers are mandatory whenever the environment supports them; if it cannot render them (plain-ASCII output, log sinks that strip non-ASCII), fall back to explicit text labels such as [intentional] and [regression] so the anchor survives in some form.

The final report names the evidence behind its verdict: what was traced, what was exercised before and after (or why not), and what matched or differed. Keep it a summary; do not log every command. A verdict with no pass behind it is a guess.

When the report carries no ❌ marks, close it with a plain "No regressions" line so a developer who skips the details still gets the verdict at a glance. The details always stay in the report; the closing line summarizes, never replaces.

If there are no behavior changes, say so plainly rather than listing nothing.

## Judgment

- When intent is ambiguous, ask rather than guessing which side of the line a change falls on. An "intentional" label is a claim, not a convenience.
- Changes nobody requested (drive-by fixes, opportunistic cleanups) get flagged even if they're improvements, since they belong in the report either way.

## Next in the chain

- ❌ Regression found? Fix it before moving on: `debugging` for the cause, `clean-code` for the fix, then a fresh behavior report and regression pass.
- No regressions? The report carries into the completion report; `commits` when the work is ready to record.
