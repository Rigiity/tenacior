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

If there are no behavior changes, say so plainly rather than listing nothing.

## Judgment

- When intent is ambiguous, ask rather than guessing which side of the line a change falls on. An "intentional" label is a claim, not a convenience.
- Changes nobody requested (drive-by fixes, opportunistic cleanups) get flagged even if they're improvements, since they belong in the report either way.
