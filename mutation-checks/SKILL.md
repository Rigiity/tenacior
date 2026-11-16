---
name: mutation-checks
description: "Verify a test suite actually observes behavior by deliberately breaking the code and checking whether tests fail."
---

Mutation testing attacks the tests: make small deliberate changes to the code (mutants) and check whether any test fails. A mutant that survives means no test observes that change: a gap in the suite or a rotten test in disguise. Canonical policy: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/testing.md

## Manual spot check (no tooling required)

1. Pick the highest-risk logic: boundary conditions, money/safety paths, authz checks, parsers, state machines.
2. Introduce one mutant at a time. Classic operators:
   - Flip a comparison (`<` to `<=`, `==` to `!=`)
   - Off-by-one (boundary +/- 1)
   - Negate a condition or remove a null check
   - Return early or return a constant
   - Delete a call (cache invalidation, notification, logging side effect)
   - Swap arguments or reorder a short-circuit
3. Run the suite. The mutant is **killed** if a test fails, **survived** if everything stays green.
4. Revert the mutant before the next one. Exactly one at a time, or you can't attribute the kill.

## Interpreting survivors

A surviving mutant is one of two things:

- **A real gap**: no test constrains that behavior. Write the test that should have killed it (see `writing-tests`), or check whether existing tests are rotten (`rotten-tests`).
- **An equivalent mutant**: the change cannot be observed by any correct program (e.g. swapping `a && b` to `b && a` with pure operands). These are dismissed, but the dismissal needs a stated reason, not a shrug.

## Tooled runs

Where the project's language has mutation tooling (see https://docs.rigiity.com/guides/tooling/overview.md), run it over the critical modules alongside the required test suite. Same rules apply: survivors get investigated individually, killed by stronger tests, or dismissed as equivalent with the reason recorded.

## Scope discipline

Mutation runs are expensive; aim them where they pay. Critical modules and recently changed code earn the check. Don't mutation-test the whole repo by default, and never report a raw kill percentage without listing which mutants survived and what was done about them.
