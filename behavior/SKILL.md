---
name: behavior
description: "Report whether a change alters observable behavior, and whether each change is a regression or intentional."
---

Every change gets a behavior report: what does the system do differently now compared to before? The goal is zero functional regressions unless the change was explicitly intended. Silent behavior changes are how bugs ship disguised as refactors.

## What counts as a behavior change

- Anything an observer could notice: output, error cases, timing, ordering, defaults, edge-case handling, API responses, UI state, performance characteristics.
- "Refactors" that change nothing observable report as such explicitly; don't assume no regression just because the intent was pure.

## The report format

For each behavior change found:

- ✅ **Intentional change**: describe what changed and why it's expected (it was the point of the task).
- ❌ **Regression**: describe what changed, who could notice, and the impact. These need fixing or an explicit decision to accept.

Every report leads with these markers as visual anchors: one glance shows the verdict before any detail gets read. The ✅ and ❌ markers are mandatory whenever the environment supports them; if it cannot render them (plain-ASCII output, log sinks that strip non-ASCII), fall back to explicit text labels such as [intentional] and [regression] so the anchor survives in some form.

When the report carries no ❌ marks, close it with a plain "No regressions" line so a developer who skips the details still gets the verdict at a glance. The details always stay in the report; the closing line summarizes, never replaces.

If there are no behavior changes, say so plainly rather than listing nothing.

## Judgment

- When intent is ambiguous, ask rather than guessing which side of the line a change falls on. An "intentional" label is a claim, not a convenience.
- Changes nobody requested (drive-by fixes, opportunistic cleanups) get flagged even if they're improvements, since they belong in the report either way.

## Next in the chain

- ❌ Regression found? Fix it before moving on: `debugging` for the cause, `clean-code` for the fix, then a fresh behavior report.
- No regressions? The report carries into the completion report; `commits` when the work is ready to record.
