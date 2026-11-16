---
name: writing-tests
description: "How to write genuine correctness tests that verify real behavior, not just that code runs."
---

Tests exist to verify behavior: given valid input, the right output; given invalid input, the right error. A test that can't fail is worse than none, because it manufactures confidence while verifying nothing. Canonical policy: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/testing.md

## Before writing

- Identify the behavior contract: what does this unit promise callers? Test the promise, not the implementation. Tests coupled to internals break on every refactor and prove nothing about correctness.
- List the behaviors worth a test: happy path, each meaningful edge case, each error path. If a failure mode would confuse a user, it needs a test proving the failure is clear and descriptive instead.

## Writing the test

- One behavior per test. A test that asserts five things fails ambiguously and forces the reader to bisect it.
- Arrange/act/assert with real objects where practical. Mock at boundaries you don't own (network, clock, filesystem when inconvenient), never mock away the behavior under test.
- Assert precisely. Check the actual expected value or error, not "didn't throw" or "returned something." Loose assertions are how rotten tests are born.
- Name tests for the behavior: what input, what condition, what outcome. A failing test name should already narrow the search.
- Make it deterministic. No dependence on wall-clock time, ordering of unordered structures, network, or ambient machine state. Flaky tests get ignored, and ignored tests are dead weight.

## Error and edge coverage

- Error paths get tested as seriously as happy paths: assert the error type and that the message helps a user act on it.
- Boundaries earn tests: empty inputs, single elements, maximums, zero and negative values, the values just inside and just outside a condition.

## The honesty bar

- Only write a test that can reliably verify the behavior. If the code genuinely resists testing (hardware paths, GUI behavior), say so and cover it with manual verification instead of a fake test.
- After writing, sanity-check the test: would it fail if the code were broken in the obvious way? If you're not sure, break the code on purpose once and watch it fail. That's the cheap version of a mutation check, and the `mutation-checks` skill has the full procedure.
