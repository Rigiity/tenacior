---
name: steps
description: "Outline the steps and substeps a task requires before implementing. The plan gets agreed on before code gets touched."
---

Plans exist to get agreement before work starts, not to be a formality. Lay out what you'll do and why, in enough detail that the user can catch a wrong assumption before it becomes wrong code. Do not implement until the plan is confirmed.

## What the outline covers

- **The steps and substeps** in the order they'll happen, each small enough to verify.
- **The edits**: which files change and roughly how, not just "update the code."
- **Logic flow**: how data or control moves through the changed parts, before and after.
- **Call chains**: which call sites and dependents the change touches, so the blast radius is visible.
- **Anything subtle**: memory management or ownership movement, math formulas, invariants being preserved or deliberately changed.
- **Definition of done**: how completion gets verified: the commands that must pass and the behavior to demonstrate, so the `correctness` pass has a concrete bar to check against instead of a vibe.

## How to present it

- Numbered steps, nested substeps where a step has real internal structure.
- Open questions called out explicitly where the plan depends on an answer, rather than assumptions baked in silently.
- Alternatives worth mentioning when there's a real fork in the design, with a recommendation and the reason.

## The agreement gate

The outline is verified before enacting. If the user pushes back or picks a different option, the plan updates; don't argue them back to yours. And once agreed, stay inside the agreed scope: if implementation reveals the plan was wrong, surface that instead of quietly expanding scope.
