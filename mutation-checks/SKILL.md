---
name: mutation-checks
description: "Verify a test suite actually observes behavior by deliberately breaking the code and checking whether tests fail."
---

Mutation testing attacks the tests: make small deliberate changes to the code (mutants) and check whether any test fails. A mutant that survives means no test observes that change: a gap in the suite or a rotten test in disguise. Source material: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/testing.md

## Manual spot check (no tooling required)

1. Pick the highest-risk logic: boundary conditions, money/safety paths, authz checks, parsers, state machines.
2. Introduce one mutant at a time with the edit tool, using exact unique-match replacements. Never reach for sed or other stream editors: a loose pattern has overwritten matching text in unrelated files before, and a mutation run that silently damages neighbors proves nothing about the suite. Classic operators:
   - Flip a comparison (`<` to `<=`, `==` to `!=`)
   - Off-by-one (boundary +/- 1)
   - Negate a condition or remove a null check
   - Swap logical operators (`&&` to `||`) or reorder a short-circuit
   - Swap arithmetic and assignment operators (`+` to `-`, `*` to `/`, `+=` to `-=`)
   - Mutate constants and literals (`0` to `1`, `true` to `false`, `""` to `"x"`, tweak a format string)
   - Change what a function returns: a constant, a default (`null`, empty collection, zero), or an early return
   - Remove or reorder an assignment, or assign a different value
   - Delete a call (cache invalidation, notification, logging side effect)
   - Swap arguments between call sites
   - Change loop behavior: skip an iteration, invert the condition, `break` or `continue` early
   - Alter error handling: swallow an exception, rethrow a different one, remove a try/catch
   - Shift rounding or conversion: `floor` to `ceil`, truncate the other direction, wrong unit factor
   - Mutate boundary-adjacent configuration: timeout, retry count, batch size, limit

   Treat the list as a starting point: any change that would alter correct behavior is a fair mutant, and mutants specific to the code at hand (a skipped state transition, a swapped protocol step, a wrong unit conversion) are often the most valuable. The goal is finding behaviors no test observes. Choose mutants by judgment: apply the operators that could plausibly change behavior in the code and tests at hand, and skip the rest. Working every operator against every line is busywork that proves nothing extra.
3. Run the suite. The mutant is **killed** if a test fails, **survived** if everything stays green.
4. Revert the mutant with the edit tool, restoring the exact original text, before the next one. Exactly one at a time, or you can't attribute the kill.

## Interpreting survivors

A surviving mutant is one of two things:

- **A real gap**: no test constrains that behavior. Write the test that should have killed it (see `writing-tests`), or check whether existing tests are rotten (`rotten-tests`).
- **An equivalent mutant**: the change cannot be observed by any correct program (e.g. swapping `a && b` to `b && a` with pure operands). These are dismissed, but the dismissal needs a stated reason, not a shrug.

## Tooled runs

Where the project's language has mutation tooling (source material: https://docs.rigiity.com/guides/tooling/overview.md), run it over the critical modules alongside the required test suite. Same rules apply: survivors get investigated individually, killed by stronger tests, or dismissed as equivalent with the reason recorded.

## Scope discipline

Mutation runs are expensive; aim them where they pay. Critical modules and recently changed code earn the check, and tests edited after an applicable project change earn it again: rerun the mutation checks on the changed code and the edited tests. Don't mutation-test the whole repo by default, and never report a raw kill percentage without listing which mutants survived and what was done about them.

## Next in the chain

- Survivors? Kill them with a real test (`writing-tests`) or confirm the covering test isn't rotten (`rotten-tests`); equivalent mutants get dismissed with the reason stated.
- Tests edited after a code change? Rerun the checks on the edited tests before calling the suite proven.
- All killed or dismissed? The suite is proven; back to the task.
