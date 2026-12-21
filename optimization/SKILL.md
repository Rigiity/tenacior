---
name: optimization
description: "Make code faster or leaner by measurement, not guesswork: baseline first, profile the real bottleneck, verify the win, and never trade correctness for speed."
---

Optimization done by intuition wastes time and damages code. The bottleneck lives where the profiler says, rarely where the eye says, and an "optimization" without numbers is unverifiable noise. This skill covers making working code faster, smaller, or more efficient when there is a measured problem or a stated performance requirement to meet. For the writing-time habit of avoiding waste, use `efficiency`.

## Measure first

- Establish a baseline before touching anything: same benchmark, same inputs, same machine state, numbers recorded.
- Profile to find where time or memory actually goes, and optimize the measured bottleneck rather than the guessable one.
- Check the layer before the line: an O(n²) algorithm, a redundant network round-trip, or an N+1 query dwarfs any loop-body tweak. Algorithmic wins come first, and the standard library or a trusted dependency often already implements them.
- Measure honestly: warm up, take several runs, report the spread, use realistic inputs and a release build, and keep the environment steady. Single runs lie, and optimizers can delete a benchmark that does nothing.

## Define the target

- "Faster" needs a bar: a frame budget, a latency ceiling, a memory cap, a startup time. State the target up front so "done" is checkable, and stop when it is met.
- No target in sight? Agree one with us before optimizing. Open-ended speed chasing has no finish line.

## Priority discipline

- Important work outranks speed polish. When a bigger issue needs resolving, resolving it comes first; chasing micro-optimizations past an unresolved major issue is wasted effort.
- Micro-optimizations are legitimate once the important work is handled. They are polish applied to code that is already correct and measured, never a way to dodge harder problems.

## Cost discipline

- Every optimization buys speed with complexity. The gain must be worth the readability paid: a marginal win that turns clear code into clever code is a loss.
- Keep the change as small as the win. Optimize the hot path and leave the rest readable.

## Verify and report

- Re-run the same measurement after the change and report before/after numbers. An unverified improvement is a rumor.
- Carry the baseline, after numbers, target, and spread into the completion report's Measurements; an unmet target is an Open item.
- Behavior stays identical unless the change is explicitly intentional, per the `behavior` skill. Correctness is never traded for speed.

Related: `correctness` for the bar the optimized code still has to meet, `behavior` for reporting what changed, `efficiency` for the writing-time habit of avoiding waste, `structure` for mapping before touching, `steps` for planning the work and its definition of done.

## Next in the chain

- Win verified with numbers? `behavior` confirms nothing unintentional changed, `correctness` confirms the bar still holds, then `commits` when it's ready to record.
