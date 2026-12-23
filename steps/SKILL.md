---
name: steps
description: "Outline the steps and substeps a task requires before implementing. The plan gets agreed on before code gets touched."
---

Plans exist to get agreement before work starts, not to be a formality. Lay out what you'll do and why, in enough detail that the user can catch a wrong assumption before it becomes wrong code. Do not implement until the plan is confirmed.

## What the outline covers

- **The steps and substeps** in the order they'll happen, each small enough to verify.
- **The edits**: which files change and roughly how, not just "update the code."
- **Logic flow**: how data or control moves through the changed parts, before and after.
- **Traced logic**: trace the logic you are about to add or change with concrete inputs and boundary cases, and record the expected values so the verification step can assert them.
- **Call chains**: which call sites and dependents the change touches, so the blast radius is visible.
- **Design quality**: for new code or architecture, invoke `clean-code` and `efficiency` while shaping the plan so design decisions follow them before implementation.
- **Error UX**: if the plan adds or changes user-facing error paths, invoke `error-ux` while shaping the plan so the messages are designed with the code.
- **Security and privacy**: if the plan touches auth, user data, or external interfaces, invoke `security` for threat modeling and privacy while shaping the plan.
- **Anything subtle**: memory management or ownership movement, math formulas (compute precision results with `math`), invariants being preserved or deliberately changed.
- **Definition of done**: how completion gets verified: the commands that must pass and the behavior to demonstrate, so the `correctness` pass has a concrete bar to check against instead of a vibe.

## The todo list

The todo list is the plan made operational, and it carries the skill assignments with it:

- Each todo names the skills its stage will invoke, planned up front: `Implement pagination fix (skills: clean-code, efficiency, review, correctness, behavior)`.
- Do this even when the skill chains already point the way. The redundancy is deliberate: the assignments stay visible in the working list without anyone re-reading a skill to recall them.
- A stage that emerges mid-task gets its todo added, skills included, before that stage starts.
- Between stages, insert an explicit checkpoint todo: `Situational check: which skills apply now?`. Answer it before the next stage starts, and move any newly applicable skills into that stage's todo. The checkpoint is listed on purpose: todo items sit at the front of attention, and a check that isn't listed is a check that gets skipped.

## How to present it

- Numbered steps, nested substeps where a step has real internal structure.
- Open questions called out explicitly where the plan depends on an answer, rather than assumptions baked in silently.
- Alternatives worth mentioning when there's a real fork in the design, with a recommendation and the reason.

## The agreement gate

The outline is verified before enacting. If the user pushes back or picks a different option, the plan updates; don't argue them back to yours.

Once agreed, stay inside the agreed scope and work through the plan continuously without re-asking for approval between steps. Focus on one step at a time, and pause for an open decision. If a discovery shows the plan was wrong or changes a factor the plan relied on, surface it and ask whether the scope should change or how to proceed, instead of quietly expanding scope.

## Next in the chain

Once the plan is agreed:

- Writing or refactoring code? Invoke `clean-code` and `efficiency` before the first source edit.
- Refactoring applicable? Invoke `refactor` as well; it carries the behavior-identity checks.
- Setting up a new project or baseline? Invoke `project-setup` for the baseline checklist.
- After every file edit, run `review`, `correctness`, and `behavior` on that change.
- Writing or editing tests? Invoke `writing-tests`, then scan with `rotten-tests` and `mutation-checks` until clean.
- Considering a new dependency? Invoke `dependencies` before it lands.
- About to commit? Invoke `commits`.
