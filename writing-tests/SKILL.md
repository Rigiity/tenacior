---
name: writing-tests
description: "How to write genuine correctness tests that verify real behavior, not just that code runs."
---

Tests exist to verify behavior: given valid input, the right output; given invalid input, the right error. A test that can't fail is worse than none, because it manufactures confidence while verifying nothing. Source material: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/testing.md

## Test types to cover

The suite covers all three types, each verifying at its own level:

- **Unit tests**: one unit in isolation, fast and numerous. The bulk of the suite.
- **Regression tests**: every fixed bug gets one that fails against the old code and passes against the new. A bug fixed without a regression test is a bug scheduled to return.
- **Integration tests**: the units working together through their real interfaces, catching what isolation hides: wiring, contracts, and data flow across boundaries.

## Before writing

- Identify the behavior contract: what does this unit promise callers? Test the promise, not the implementation. Tests coupled to internals break on every refactor and prove nothing about correctness.
- List the behaviors worth a test: happy path, each meaningful edge case, each error path. If a failure mode would confuse a user, it needs a test proving the failure is clear and descriptive instead.

## Writing the test

- One behavior per test. A test that asserts five things fails ambiguously and forces the reader to bisect it.
- Arrange/act/assert with real objects where practical. Mock at boundaries you don't own (network, clock, filesystem when inconvenient), never mock away the behavior under test.
- Assert precisely. Check the actual expected value or error, not "didn't throw" or "returned something." Compute expected numeric values with `math` instead of typing them from memory. Loose assertions are how rotten tests are born.
- Name tests for the behavior: what input, what condition, what outcome. A failing test name should already narrow the search.
- Make it deterministic, not timing dependent, and not flaky. No dependence on wall-clock time, no sleeps or timing races, no ordering of unordered structures, no ambient machine state. Network is fine when it's controlled: loopback/localhost is fair game. A test that sometimes fails gets ignored, and an ignored test is dead weight.

## Editing tests after a change

When a project change alters behavior, contracts, or error paths that existing tests cover, edit those tests to verify the new behavior. Do not weaken assertions, skip tests, or delete coverage just to make the suite green. Edited tests get the same scrutiny as new ones: scan them with `rotten-tests` and prove them with `mutation-checks` again before calling them done.

## Error and edge coverage

- Error paths get tested as seriously as happy paths: assert the error type and that the message helps a user act on it.
- Boundaries earn tests: empty inputs, single elements, maximums, zero and negative values, the values just inside and just outside a condition.

## The honesty bar

- Only write a test that can reliably verify the behavior. If the code genuinely resists testing (hardware paths, GUI behavior), say so and cover it with manual verification instead of a fake test.
- After writing or editing, sanity-check the test: would it fail if the code were broken in the obvious way? If you're not sure, break the code on purpose once and watch it fail. That's the cheap version of a mutation check, and the `mutation-checks` skill has the full procedure.

## Next in the chain

- Tests written or edited? Scan with `rotten-tests`, then prove they observe behavior with `mutation-checks`; repeat until clean.
- Need generated-input coverage for parsers, protocols, or untrusted input? `fuzzing`.
- A test exposed a real bug? That's `debugging` territory.
