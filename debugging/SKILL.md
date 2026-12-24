---
name: debugging
description: "Track down a bug's root cause and fix it properly. Reproduce, isolate, diagnose, then fix and prove it."
---

Bugs are fixed at the root cause or not at all. A proper fix corrects the faulty logic or invariant where it is broken. A band-aid compensates for the invalid state where it surfaces: it silences the symptom and leaves the bug in place, somewhere harder to find. Work through these phases in order; skipping ahead is how hours get wasted fixing the wrong thing.

## Phase 1: Reproduce it reliably

- Get a deterministic repro before touching code: exact inputs, environment, sequence. "It sometimes fails" means you don't have a repro yet; find the trigger first.
- Shrink the repro to the smallest case that still fails. Minimal repros isolate the fault and later become the regression test.
- If the bug appeared after a range of changes, bisect (`git bisect`) to the introducing commit rather than reading the whole diff and guessing.
- For numeric bugs, compute the failing inputs and expected values with `math` so the repro is exact and reproducible.

## Phase 2: Trace the path

- Follow the failing behavior backward through the code: where does the wrong value first appear? Read the call chain, not just the crash site. Where it dies is rarely where it went wrong.
- Check assumptions at each step: what does this function believe about its inputs, and is that belief actually true at this call site?
- When reading isn't enough, add targeted instrumentation at decision points: log the specific value or branch you suspect, not everything. Remove instrumentation when done unless it earns its place as real logging.

## Phase 3: Name the root cause

- Before writing any fix, state the root cause in one sentence: "X happens because Y assumption is violated at Z." Z is where the faulty assumption lives, not where the failure became visible. If you can't say it, you haven't found it yet.
- Distinguish cause from trigger. The trigger is the input that exposes it; the cause is why the code can't handle that input.

## Phase 4: Fix it properly and prove it

- Apply a proper fix where the cause lives. The edit belongs where the invalid state is created (the producer, the callee, the decision that allowed it), not where it becomes visible (the caller, the consumer, the display layer). If the state is legal at that boundary, fix the code that mishandled it instead.
- A proper fix makes the invalid state impossible, not invisible. A guard, clamp, retry, catch, default, or input-specific special case at the point of failure is a band-aid when the faulty code can still produce the invalid state.
- If the same flawed assumption exists at other call sites, check them too.
- Prove it: run the original repro, confirm it now behaves correctly, try variations of the failing input (not only the exact one), and confirm the fault is addressed at its source rather than merely masked at the point of failure. A patch that only satisfies the repro is overfitting the test; ask what held-out input would still break it.
- Write a regression test from your minimal repro that fails on the unfixed code. If it would pass on the broken version, it tests nothing.
- Report what the root cause was, where the fault lived, and why the fix corrects it there instead of masking the symptom, so the explanation can be checked.

## When you're stuck

- Form the hypothesis you'd test next anyway, and say what evidence would confirm or kill it. A wrong hypothesis with a test plan beats a silent stall.
- Rubber-duck it: write out what you believe the code does, step by step. The step where belief and reality diverge is the bug.

Related: the `writing-tests` skill for building the regression test properly, and `error-ux` if the fix surfaces a failure the user can hit.

## Next in the chain

- Fixed and proven? Regression test from the minimal repro via `writing-tests`, then the post-edit checks (`review`, `correctness`, `behavior`) on the fix.
