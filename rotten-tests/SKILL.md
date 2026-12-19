---
name: rotten-tests
description: "Detect rotten green tests: tests that pass while proving nothing about correctness."
---

A rotten green test is one that would still pass if the code it claims to verify were broken. They grow quietly through copy-paste, over-mocking, and assertions too loose to fail. A suite full of them is worse than an empty one. Source material: https://docs.rigiity.com/handbook/tech-protocols/coding-standards/testing.md

## Detection procedure

For each suspect test, run it through these checks:

- **The break test**: mentally (or actually) break the code under test in the obvious way: flip a comparison, return early, return a wrong constant. Would this test fail? If no, it's rotten.
- **The assertion audit**: what does the assertion actually constrain? `assertNotNull`, "did not throw", `assertTrue(result.size() >= 0)`, or asserting on the mock's recorded call instead of the outcome are classic shapes of nothing.
- **The mock audit**: list what's mocked. If the behavior under test was mocked away, the test verifies your mocks, not the code. A test where every collaborator is mocked and the assertion checks mock interactions is usually rotten.
- **The tautology audit**: does the expected value come from the same logic as the implementation (computed expecteds, snapshot-of-whatever-it-did)? Then it can only fail on change, not on wrongness.
- **The coverage audit**: does the test exercise the path it claims to? Tests named for behavior X that never reach X are rotten by mislabeling.
- **The edit audit**: tests edited after a code change are rescanned like new tests. Loosened assertions, skipped cases, or expected values changed to match the implementation instead of the contract are common ways edits go rotten.
- **The determinism audit**: does the test depend on timing, sleeps, or wall-clock time, or produce different results from run to run (hash-order dependence on sets and maps, ambient machine state, uncontrolled network)? Timing dependence and flakiness are defects in their own right: they train everyone to rerun instead of investigate. Loopback/localhost network use is fine; anything nondeterministic is not.

## Judgment calls

- Rotten is about proving nothing, not about style. A short test on trivial code can be fine; a long test that verifies nothing is rotten regardless of effort.
- Snapshot and golden tests are a gray zone: they catch *changes*, which has value, but they don't verify *correctness*. Treat them as change detectors and say so, not as correctness tests.
- Flaky tests aren't rotten in the same sense, but they rot the suite's credibility. Flag them alongside.

## Disposition

Standing order: a confirmed rotten test is deleted or rewritten to genuinely verify behavior. When you report findings, group them as:

- **Rewrite**: the behavior matters and needs a real test (use the `writing-tests` skill).
- **Delete**: the test verifies nothing and the behavior is either trivial or covered elsewhere.
- **Reclassify**: it has value as a change detector or smoke check but is labeled/used as a correctness test.

## Next in the chain

- Rewrites go through `writing-tests`, and a rewritten test proves itself via `mutation-checks`.
- Tests edited after a code change? Rescan them here, then prove them with `mutation-checks`.
- Suite clean? Back to the task that prompted the scan.
