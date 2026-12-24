---
name: correctness
description: "Verify that a just-completed task was actually done correctly before calling it done."
---

A task isn't done because the code was written; it's done when it's verified. Run this pass after finishing work, before reporting completion. For reviewing someone else's diff, use `review` instead.

## What "correct" means

Correct is a judgment about the code's behavior and approach: it performs the task the way the task ought to be performed, by sound engineering judgment of the right way to do it. When we have specified our own "correct" way, even an unconventional one, that specification is the bar instead. A green compile or build is not correctness: it proves the code runs and nothing about whether it does the right thing. Verify the outcomes and the approach, then report the judgment, not just what ran.

## Scope the change

- Gather the full context of what was touched: call sites, call chains, dependent code, references, the build system and toolchain it lives in.
- Compare against what was asked. Does the implementation do what was requested, all of it, nothing extra? Scope creep counts as a defect here.
- Match verification to the change: a documentation-only edit that cannot affect the build or tests needs only the checks that apply to it (formatting, link checks, docs build), not the project test suite or build. Edits to code, config, build files, schemas, scripts, or docs with built or tested content still need the tests and build they can affect.

## Verify the logic

- Trace the call chains and call sites end to end. Does data flow correctly through the changed paths? Do callers get what they now expect?
- Check integration, not just the diff: does the change hold together with the code around it, or does it only make sense in isolation?
- Recompute numeric results, formulas, and constants with `math` rather than trusting arithmetic by eye.
- Actually verify where possible: run the build, the tests, the one-command gate if the project has one. "It should work" is not verification.

## Verify the quality bar

- Bug fixes must be proper fixes, not band-aids: correct the faulty logic or invariant where it broke, not the symptom where it surfaced (see `debugging`).
- No shortcuts: look for the hacky fix, the brittle special case, the symptom-site band-aid that leaves the faulty producer intact, the TODO left where the work should be, the edge case handled by hope.
- Error paths behave as well as happy paths and produce actionable messages (see `error-ux`).
- If tests were part of the task, confirm they're genuine correctness tests, not green decorations, and that edited tests were re-proven with `mutation-checks` (see `rotten-tests`).

## Report

State plainly: the verification gate and the targeted checks that prove the bar (what ran, what was traced), and anything that could not be verified and why. Summarize the evidence; a command belongs in the report when its result supports a verdict or changed a decision, not as a running log. Mutation results list survivors and dispositions rather than every mutant. For a bug fix, state the root cause, where the fault lived, and why it is a proper fix there rather than a symptom mask. If something's wrong, it's not a failed task to hide; report it and fix it or flag it.

## Next in the chain

- Something failed verification? Fix it: `debugging` for root-cause work, `clean-code` for the fix, then re-verify.
- All verified? The report carries into the completion report; `commits` when the work is ready to record.
